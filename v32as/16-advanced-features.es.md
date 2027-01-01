[English](16-advanced-features.md) | **Español** | [Français](16-advanced-features.fr.md)

# 16. Funciones avanzadas

Los primeros quince capítulos construyeron juegos a partir de un único archivo fuente, un único
cartucho y las instrucciones que conoce el ensamblador oficial. v32as puede hacer más que eso, y este
capítulo es un recorrido por el resto: dividir un programa en **archivos objeto** y enlazarlos, pedir
al ensamblador que sea exactamente igual de estricto que el oficial (**`--standard`**), **código que
se parchea a sí mismo** reescribiendo sus propias instrucciones, el **optimizador** `v32opt` aplicado a
código escrito a mano, **mezclar** tu ensamblador con lo que escribe un compilador (v32cc, v32lua),
los **archivos de direcciones** `-r` y `--symbols`, compilar una **BIOS** con `-b`, el formato
ejecutable `--v32x` en pocas líneas y, por último, el **rendimiento**: lo que cuesta una instrucción,
medido en lugar de supuesto.

Nada de esto es necesario para escribir un juego, y la mayor parte lo usarás pocas veces, pero cada
tema cubre un hueco que tarde o temprano aparece: el programa que ya no cabe en un archivo, el
cartucho que tiene que compilarse con las herramientas de serie, el bucle que va demasiado lento.
Necesitas los capítulos [5](05-build-pipeline.es.md) (la compilación) y
[6](06-preprocessor-and-macros.es.md) (macros e `%include`), y el [15](15-debugging.es.md) para las sesiones
del depurador. Todos los programas están en
[`examples/ch16-advanced/`](examples/ch16-advanced/), una carpeta por sección. Todo se ejecutó con
v32as y v32asld `20261229-dev`, v32opt `20270101-release` y v32sim `20270101-release` con la StandardBios (`$BIOS` es
la ruta de su `StandardBios.v32`); la salida que ves es real, recortada donde se indica.

## Contenido

- [Archivos objeto y el enlazador](#archivos-objeto-y-el-enlazador)
- [Compatibilidad estricta: --standard](#compatibilidad-estricta---standard)
- [Código que se parchea a sí mismo](#código-que-se-parchea-a-sí-mismo)
- [El optimizador](#el-optimizador)
- [Mezclar con la salida de un compilador](#mezclar-con-la-salida-de-un-compilador)
- [Archivos de direcciones: -r y --symbols](#archivos-de-direcciones--r-y---symbols)
- [Compilar una BIOS](#compilar-una-bios)
- [--v32x, en breve](#--v32x-en-breve)
- [Código máquina: --hex](#código-máquina---hex)
- [Rendimiento](#rendimiento)
- [Hacia dónde seguir](#hacia-dónde-seguir)

## Archivos objeto y el enlazador

Hasta ahora `v32as` leía **todo** el código fuente (un archivo más sus `%include`) y escribía el
programa terminado. Un **archivo objeto** es el camino contrario: `v32as -C` ensambla un archivo
fuente en un archivo `.v32ob` cuyas direcciones aún no son definitivas, y `v32asld` une varios
archivos objeto en el VBIN. Lo que ganas: un archivo solo se vuelve a ensamblar cuando ha cambiado,
dos archivos pueden usar los mismos nombres de etiqueta *locales*, y un grupo de rutinas ya listas se
puede guardar como **archivo de biblioteca** (*archive*).

Dos directivas indican lo que cruza la frontera entre archivos objeto. `global _name` hace visible una
etiqueta para los demás archivos objeto, y `extern _name` dice "esta etiqueta está definida en otro
archivo objeto". Toda etiqueta que **no** sea `global` queda privada en su propio archivo objeto. Es
lo contrario del mundo de `%include`, donde todos los archivos comparten un único espacio de nombres.

El ejemplo es [`examples/ch16-advanced/two-files/`](examples/ch16-advanced/two-files/): un programa
principal y tres archivos objeto pequeños. El programa principal nombra lo que necesita:

```asm
extern _draw_box                    ; definida en box.asm: R0 = x, R1 = y, R2 = ancho, R3 = alto, R4 = color
extern _show_number                 ; definida en number.asm: R0 = x, R1 = y, R2 = valor
global _main                        ; (no es obligatorio: el enlazador empieza en la primera palabra de todos modos)
```

`box.asm` y `number.asm` definen cada uno una rutina `global` e **incluyen su propia copia** de las
rutinas de biblioteca que usan (`draw.asm` para `_fill_rect`, `text.asm` para `_print_int`);
`unused.asm` contiene `_flash`, a la que nadie llama. Ensamblar es un comando por archivo; `-MD -MP`
escriben además un archivo `.d` con la lista de los includes de cada uno, para `make`
(capítulo [5](05-build-pipeline.es.md)):

```sh
$ v32as -C -MD -MP -o obj/main.v32ob main.asm
$ v32as -C -MD -MP -o obj/box.v32ob box.asm
$ v32as -C -MD -MP -o obj/number.v32ob number.asm
$ v32as -C -MD -MP -o obj/unused.v32ob unused.asm
$ ls obj
box.d
box.v32ob
main.d
main.v32ob
number.d
number.v32ob
unused.d
unused.v32ob
$ cat obj/box.d
obj/box.v32ob: \
  box.asm \
  ../../lib/hw.inc \
  ../../lib/draw.asm

../../lib/hw.inc:

../../lib/draw.asm:
```

Los tres archivos objeto de biblioteca van a un **archivo de biblioteca** con `-A`, y el programa se
enlaza a partir del archivo objeto principal y el archivo de biblioteca. `--entry _main` indica dónde
empieza la ejecución (enseguida hablamos de eso) y `-g` escribe los archivos de depuración, como en el
capítulo [15](15-debugging.es.md#archivos-de-depuración--g):

```sh
$ v32asld -A obj/libgfx.a obj/box.v32ob obj/number.v32ob obj/unused.v32ob
$ v32asld -g --entry _main -o obj/game.vbin obj/main.v32ob obj/libgfx.a
$ wc -c obj/game.vbin obj/game.vbin.sym
 812 obj/game.vbin
 825 obj/game.vbin.sym
1637 total
```

Un enlazador toma de un archivo de biblioteca **solo los miembros que definen un símbolo que aún
falta**. `unused.v32ob` no define nada que el programa necesite, así que no está en el programa: su
`_flash` no aparece en la tabla de símbolos (`grep -c` cuenta 0 líneas), mientras que las rutinas que
se usan sí:

```sh
$ grep -c _flash obj/game.vbin.sym
0
$ grep -E '_(main|draw_box|fill_rect|show_number|print_int),' obj/game.vbin.sym
F,_main,0x20000000,37,main.asm,12
F,_draw_box,0x20000029,26,box.asm,11
F,_fill_rect,0x20000043,27,../../lib/draw.asm,14
F,_show_number,0x2000005E,5,number.asm,10
F,_print_int,0x20000079,22,../../lib/text.asm,43
```

No hay ninguna ejecución de `v32as` que escriba la definición de ROM de un programa *enlazado*, así que
el XML para `packrom` se escribe a mano, en el Makefile del ejemplo, que hace todos los pasos
anteriores:

```sh
$ cat Makefile
# Makefile: a two-file project with a small archive, built with v32as -C and v32asld
# byproducts go to obj/, the cartridge to bin/ (v32as and v32asld create the folders)
V32AS    ?= v32as
V32ASLD  ?= v32asld

OBJS     := obj/main.v32ob
LIBOBJS  := obj/box.v32ob obj/number.v32ob obj/unused.v32ob

all: bin/game.v32

# every source becomes an object; -MD -MP also write obj/main.d etc: the files each one includes
obj/%.v32ob: %.asm
	$(V32AS) -C -MD -MP -o $@ $<

# the objects that other programs may want, bundled in an archive
obj/libgfx.a: $(LIBOBJS)
	$(V32ASLD) -A $@ $(LIBOBJS)

# link: the main program first, then the archive (only the members that are needed come in)
obj/game.vbin: $(OBJS) obj/libgfx.a
	$(V32ASLD) -g --entry _main -o $@ $(OBJS) obj/libgfx.a

# packrom wants a ROM definition; no v32as run writes one for a linked program, so write it here
obj/game.xml:
	mkdir -p obj
	printf '%s\n' '<?xml version="1.0" encoding="UTF-8" standalone="no" ?>' \
	  '<rom-definition version="1.0">' \
	  '    <rom type="cartridge" title="Ch16: two files" version="1.0" />' \
	  '    <binary path="game.vbin" />' \
	  '    <textures>' '    </textures>' '    <sounds>' '    </sounds>' \
	  '</rom-definition>' > $@

bin/game.v32: obj/game.xml obj/game.vbin
	mkdir -p bin
	packrom obj/game.xml -o $@

clean:
	rm -rf bin obj

-include $(wildcard obj/*.d)
```

`make` se salta lo que ya han compilado los comandos de arriba y hace el resto (el XML y el cartucho);
después, el cartucho se ejecuta como cualquier otro:

```sh
$ make
mkdir -p obj
printf '%s\n' '<?xml version="1.0" encoding="UTF-8" standalone="no" ?>' \
  '<rom-definition version="1.0">' \
  '    <rom type="cartridge" title="Ch16: two files" version="1.0" />' \
  '    <binary path="game.vbin" />' \
  '    <textures>' '    </textures>' '    <sounds>' '    </sounds>' \
  '</rom-definition>' > obj/game.xml
mkdir -p bin
packrom obj/game.xml -o bin/game.v32
$ v32sim -B $BIOS --fast -q -r -x --max-frames=300 --screenshot-at=30 --screenshot-file=obj/two-%d.png bin/game.v32 </dev/null
[screenshot] frame 30: wrote obj/two-30.png
```

![Dos recuadros enmarcados y el número 42, a partir de dos archivos objeto y un archivo de biblioteca](images/ch16-two-files.png)

### Punto de entrada y orden de enlazado

"Los archivos objeto se colocan en el orden de la línea de comandos; la primera palabra del primer
archivo objeto es el punto de entrada": el enlazador no busca `_main`. Un programa enlazado con otro
archivo objeto delante del principal empieza ejecutando *la primera instrucción de ese archivo
objeto*, sin avisar:

```sh
$ v32asld -o obj/first.vbin obj/box.v32ob obj/number.v32ob obj/main.v32ob; echo "exit status $?"
exit status 0
$ od -A d -t x4 -j 12 -N 8 obj/first.vbin
0000012 54000000 54200000
0000020
```

La primera palabra es `0x54000000`, un `push R0`: la primera instrucción de `_draw_box`, a la que
nadie llamó. El capítulo [15](15-debugging.es.md#errores-de-cpu) recoge los errores de CPU que resultan de
entrar en mitad de una rutina. `--entry` lo arregla: salvo que el símbolo ya sea la primera palabra,
el enlazador coloca un `jmp _main` de dos palabras delante del primer archivo objeto (la palabra
`0x0A000000` y la dirección que la sigue):

```sh
$ v32asld --entry _main -o obj/entry.vbin obj/box.v32ob obj/number.v32ob obj/main.v32ob; echo "exit status $?"
exit status 0
$ od -A d -t x4 -j 12 -N 8 obj/entry.vbin
0000012 0a000000 200000a1
0000020
$ v32asld --entry _nothing -o obj/bad.vbin obj/main.v32ob obj/libgfx.a; echo "exit status $?"
v32asld: error: entry symbol '_nothing' is not defined by any object
exit status 1
```

Los archivos de biblioteca se buscan **después** de todos los archivos objeto, estén donde estén en la
línea de comandos, y `-L DIR -l NAME` encuentra `NAME.v32a` o `libNAME.a` en `DIR` y lo trata de la
misma manera:

```sh
$ v32asld -g -L obj -l gfx --entry _main -o obj/viaL.vbin obj/main.v32ob; cmp obj/viaL.vbin obj/game.vbin && echo "same program"
same program
```

### De qué se queja el enlazador

Dos errores con los que te vas a encontrar: un símbolo que nadie define, y un símbolo definido dos
veces:

```sh
$ v32asld -o obj/bad.vbin obj/main.v32ob; echo "exit status $?"
v32asld: error: undefined reference to `_draw_box' (first used in obj/main.v32ob)
v32asld: error: undefined reference to `_show_number' (first used in obj/main.v32ob)
exit status 1
$ v32asld -o obj/bad.vbin obj/main.v32ob obj/box.v32ob obj/box.v32ob obj/number.v32ob; echo "exit status $?"
v32asld: error: '_draw_box' is defined in both obj/box.v32ob and obj/box.v32ob
exit status 1
```

El segundo error requiere nombrar dos veces el mismo archivo objeto. Un archivo objeto que además es
miembro de un archivo de biblioteca no es un conflicto: el archivo de biblioteca se busca después de
todos los archivos objeto y solo aporta lo que sigue sin definir, así que un miembro que nombraste tú
mismo no se vuelve a incorporar (las versiones antiguas de `v32asld`, anteriores a `20261128-dev`,
informaban en este caso de `'_draw_box' is defined in both box.v32ob and libgfx.a(box.v32ob)`):

```sh
$ v32asld --entry _main -o obj/both.vbin obj/main.v32ob obj/box.v32ob obj/number.v32ob obj/libgfx.a; echo "exit status $?"
exit status 0
```

Un `extern` que ningún código usa es solo un aviso (`-w` lo silencia). Y como solo se comparten las
etiquetas `global`, dos archivos objeto pueden tener cada uno su `_helper`:
[`two-files/local/`](examples/ch16-advanced/two-files/local/) tiene `a.asm` y `b.asm`, cada uno con un
`_helper` privado, y se enlazan sin conflicto (la tabla de símbolos muestra los dos):

```sh
$ v32as -C -o obj/a.v32ob a.asm && v32as -C -o obj/b.v32ob b.asm
$ v32asld -g -o obj/ab.vbin obj/b.v32ob obj/a.v32ob && cat obj/ab.vbin.sym
# v32as symbols v1: kind,name,address,words,cfile,cline
F,_main,0x20000000,5,b.asm,5
F,_helper,0x20000005,3,b.asm,10
F,_a,0x20000008,3,a.asm,5
F,_helper,0x2000000B,3,a.asm,9
```

> [!NOTE]
> Por eso `-C` e `%include` se combinan bien: `box.asm` incluye `draw.asm` al **final**, y la copia de
> `_fill_rect` que llega con él es privada del archivo objeto. Un programa que enlaza `box.v32ob` y un
> archivo objeto con su propio `_fill_rect` tiene dos rutinas con ese nombre, y cada archivo objeto
> llama a la suya.

### Unir archivos objeto: -R

`v32asld -R` no produce un programa: une archivos objeto en **un solo archivo objeto** que conserva sus
reubicaciones y sus `extern`, de modo que un grupo de archivos se puede distribuir, y enlazar más
tarde, como uno solo:

```sh
$ v32asld -R -o obj/gfx.v32ob obj/box.v32ob obj/number.v32ob; echo "exit status $?"
exit status 0
$ v32asld -g --entry _main -o obj/joined.vbin obj/gfx.v32ob obj/main.v32ob; echo "exit status $?"
exit status 0
```

Una ejecución con `-R` no admite ninguna de `-b`, `-c`, `-O`, `-g`, `-r`, `--symbols` ni `--entry`:
todavía no hay direcciones definitivas.

## Compatibilidad estricta: --standard

v32as es un superconjunto del ensamblador oficial: acepta todo lo que acepta `assemble`, con los
mismos bytes. `--standard` elimina las extensiones, así que puedes preguntarte "¿lo aceptaría la
herramienta oficial?" sin tenerla a mano, o escribir cartuchos que deban compilarse con las
herramientas de serie. Las principales diferencias:

| Área | En v32as | Con `--standard` |
|---|---|---|
| Números | `0b1010`, `2Ah`, `#42`; un cero inicial significa **octal** | todo errores; un cero inicial es decimal |
| Registros | `IP`, `IR`, `IV` se aceptan en `mov` | no existen |
| Operandos | `_table+2` (una etiqueta y una constante) | un error |
| Preprocesador | `%if`, `%assign`, `%eval`, `%rep`, macros con parámetros, `%macro` y etiquetas `.local` | solo `%define`, `%undef`, `%ifdef`, `%ifndef`, `%else`, `%endif`, `%include`, `%error`, `%warning` |
| `%include` | `<file>`, directorios `-I` | `"file"`, solo junto al archivo que incluye |
| `datafile` | la ruta de búsqueda de includes | la ruta tal como está escrita, desde la carpeta actual (y junto al fuente) |
| Datos | `zstring` | no disponible |
| Línea de comandos | varios archivos de entrada | uno |

(El README de v32as tiene la lista completa).
[`standard/standard.asm`](examples/ch16-advanced/standard/standard.asm) está escrito en el dialecto
oficial: `%define` con valores simples, sin macros, sin etiquetas locales, sin `label+N`. Debe dar los
mismos bytes de las tres maneras, cosa que comprueba `cmp`:

```sh
$ v32as --standard -o obj/std.vbin standard.asm
$ v32as -o obj/ext.vbin standard.asm
$ assemble standard.asm -o obj/official.vbin
$ cmp obj/std.vbin obj/official.vbin && cmp obj/ext.vbin obj/official.vbin && echo "all three files are identical"
all three files are identical
$ wc -c obj/official.vbin
448 obj/official.vbin
```

(El `assemble` de aquí es la herramienta oficial de la versión `v26.11.05` de las DevTools; no imprime nada cuando
funciona).

### La trampa del octal

El único punto en el que los dos ensambladores **discrepan sobre un programa que ambos aceptan** es un
número con un cero inicial. v32as lee `010` como octal (8), igual que C y muchos ensambladores; el
ensamblador oficial lo lee como decimal (10).
[`octal.asm`](examples/ch16-advanced/standard/octal.asm) contiene `010`, `0777` y `10`:

```sh
$ v32as -o obj/octal.vbin octal.asm
octal.asm:3:15: warning: '010' is octal here, but the official assembler reads it as decimal (use --standard for that, or drop the leading zero)
octal.asm:4:15: warning: '0777' is octal here, but the official assembler reads it as decimal (use --standard for that, or drop the leading zero)
$ v32as -T octal.asm 2>/dev/null | grep immediate
immediate:   0x00000008
immediate:   0x000001FF
immediate:   0x0000000A
$ v32as --standard -T octal.asm | grep immediate
immediate:   0x0000000A
immediate:   0x00000309
immediate:   0x0000000A
$ assemble octal.asm -o obj/octal-official.vbin && v32as --standard -o obj/octal-std.vbin octal.asm && cmp obj/octal-official.vbin obj/octal-std.vbin && echo "--standard = the official assembler"
--standard = the official assembler
```

El primer comando avisa de cada literal, que es para lo que está el aviso. Las dos listas de
inmediatos son distintas (`0x00000008` frente a `0x0000000A`, `0x000001FF` frente a `0x00000309`). Un
cartucho escrito con `0100` queriendo decir "cien" se compila sin errores, con el valor equivocado, y
nada más lo indica.

> [!WARNING]
> No escribas ceros iniciales. `100`, `0x64` y `0100` se parecen y significan 100, 100 y 64. Si tienes
> que mantener un programa que los usa, compílalo también con `--standard` y compara los bytes.

### Lo que rechaza `--standard`

[`extras.asm`](examples/ch16-advanced/standard/extras.asm) usa cinco extensiones, una por línea. v32as
sin opciones las acepta; `--standard` informa de cada una, y la herramienta oficial se detiene en la
primera y dice menos:

```sh
$ v32as -o obj/extras.vbin extras.asm; echo "exit status $?"
exit status 0
$ v32as --standard -o obj/extras.vbin extras.asm; echo "exit status $?"
extras.asm:3:15: error: binary literals ('0b1010') are not supported by the official assembler (--standard)
extras.asm:4:15: error: bad number '2Ah'
extras.asm:5:15: error: unexpected character '#'
extras.asm:6:15: error: 'label +/- integer' is not part of the official assembler's language
extras.asm:7:15: error: unknown identifier 'IP'
exit status 1
$ assemble extras.asm -o obj/extras-official.vbin; echo "exit status $?"
extras.asm:3: lexer error: bad floating point literal
assemble: error: assembly terminated
exit status 1
```

Usa `--standard` como comprobación, por ejemplo en las pruebas de un proyecto pensado para compilarse
con las herramientas de serie. Para compilar un juego normal solo te quita las macros.

## Código que se parchea a sí mismo

Una instrucción de Vircon32 ocupa una o dos palabras de 32 bits en memoria, y la RAM se puede
escribir. Así que un programa que se ejecuta **desde la RAM** puede sobrescribir una instrucción que
todavía no se ha ejecutado, sustituyendo una operación o una constante por algo calculado. v32as tiene
tres registros internos para ello
([asmref](../asmref.es.md#registros-internos-en-v32as-extensión)):

| Instrucción | Efecto |
|---|---|
| `mov Rn, IP` | carga la dirección de la siguiente instrucción: *¿dónde me estoy ejecutando?* |
| `mov IR, Rn` | **sustituye la palabra de la siguiente instrucción** por `Rn` |
| `mov IV, Rn` | **sustituye el inmediato** de la siguiente instrucción por `Rn` |

`IR` e `IV` no son registros: cada uno es un almacenamiento cuya dirección rellena v32as, la dirección
de la palabra que se va a parchear, de modo que `mov IV, R1` seguido de `mov R0, 0` convierte el `0`
en lo que contenga `R1`. Es un truco para código que *solo* puede funcionar en la RAM; en el cartucho
el almacenamiento cae en la ROM y falla.

[`selfpatch/walk.asm`](examples/ch16-advanced/selfpatch/walk.asm) es un módulo con rutinas de este
tipo. `_walk` suma o resta un paso, y la instrucción la elige quien la llama:

```asm
_walk:
    mov   IR, R2                    ; sobrescribe la PALABRA de la siguiente instrucción con R2 ...
    iadd  R0, R1                    ; ... así que esta es lo que diga R2: iadd o isub
    ret
```

y `_paint` parchea el inmediato de un `mov`:

```asm
_paint:
    push  R0
    mov   IV, R1                    ; sobrescribe el INMEDIATO de la siguiente instrucción con R1
    mov   R0, 0                     ; ... este 0 se convierte en el color
    out   GPU_MultiplyColor, R0
    pop   R0
    ret
```

El listado muestra lo que hizo v32as con ellas (`-O 0x2000` da las direcciones, ya que el módulo se
ensambla para la dirección de RAM en la que se ejecuta):

```sh
$ v32as -O 0x2000 -T walk.asm | grep -A3 -E 'OFFSET: +0x0000(2008|200A|2015|2017)'
OFFSET:      0x00002008
instruction: 0x4E054000
immediate:   0x0000200A
-----------------------
OFFSET:      0x0000200A
instruction: 0x98020000
-----------------------
OFFSET:      0x0000200B
--
OFFSET:      0x00002015
instruction: 0x4E034000
immediate:   0x00002018
-----------------------
OFFSET:      0x00002017
instruction: 0x4E000000
immediate:   0x00000000
-----------------------
```

En `0x2008`, el `mov IR, R2` es un `mov` a la dirección de memoria `0x0000200A`, donde está el
`iadd R0, R1` (una instrucción de una palabra, `0x98020000`). En `0x2015`, el `mov IV, R1` almacena en
`0x00002018`: la segunda palabra del `mov R0, 0` de `0x2017`.

Como tiene que ejecutarse desde la RAM, el módulo se **ensambla para la RAM**, como un paso aparte, y
el cartucho lleva una copia que traslada a la RAM al arrancar. `-O 0x2000` ensambla para esa
dirección, y `datafile` mete el binario en el cartucho
([`selfpatch.asm`](examples/ch16-advanced/selfpatch/selfpatch.asm)):

```asm
    mov   SR, _image+3              ; la cabecera VBIN ocupa 3 palabras: sáltala
    mov   DR, CODE_BASE             ; 0x2000
    mov   CR, [_image+2]            ; la longitud del programa, sacada de la cabecera
    movs                            ; cópialo en la RAM
...
; el módulo, tal como lo compila `v32as -O 0x2000 -o walk.bin walk.asm`
_image:
    datafile "walk.bin"
```

(`walk.bin` se guarda en la carpeta para que el ejemplo se compile con un solo comando; el Makefile
lo vuelve a generar cuando cambia `walk.asm`).

```sh
$ make
v32as -g --build-scripts -o obj/selfpatch.vbin selfpatch.asm
./Make.sh

Optimize the ASM code
--------------------------

Assemble the ASM code
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
$ v32sim -B $BIOS --fast -q -r -x --max-frames=300 --screenshot-at=40 --screenshot-file=obj/sp-%d.png bin/selfpatch.v32 </dev/null
[screenshot] frame 40: wrote obj/sp-40.png
```

![El cuadrado movido por el módulo en RAM, y la dirección que informó el módulo](images/ch16-selfpatch.png)

El texto de arriba es la respuesta de `_where`, `mov R0, IP`: el programa, ejecutándose desde la RAM,
informa de `8222` = `0x201E`, una dirección de la RAM y no de la página del cartucho `0x20000000`. En
v32sim el parche se ve: [`sessions/patched.cmd`](examples/ch16-advanced/selfpatch/sessions/patched.cmd)
se detiene una vez en un fotograma mientras el cuadrado va hacia la derecha, otra vez después de que
haya girado, y lee cada vez la palabra de `0x200A`:

```sh
$ cat sessions/patched.cmd
# _walk rewrites the word at 0x200A (its `iadd R0, R1`) before every use: look at it going right, then going left
break _draw
continue
x/D 0x0000200A 1
unbreak 0
watch 0x00000001 = 1
continue
tbreak _draw
continue
tbreak _draw
continue
x/D 0x0000200A 1
quit
$ v32sim -B $BIOS --fast -q --source bin/selfpatch.v32 < sessions/patched.cmd
[breakpoint] triggered on 0x20000037 (selfpatch.asm:62 in _draw)
0x0000200A/D: IADD R0, R1
Watchpoint set: [0x00000001] == 0x00000001
[wpoint] triggered: [0x00000001] == 0x00000001 (current: 0x00000001 vs 0x00000001)
[tbreak] triggered on 0x20000037 (selfpatch.asm:62 in _draw)
[tbreak] triggered on 0x20000037 (selfpatch.asm:62 in _draw)
0x0000200A/D: ISUB R0, R1
```

### Dejado en el cartucho

Si el módulo se queda en la ROM, el primer `mov IR` escribe en memoria de solo lectura.
[`selfpatch-rom.asm`](examples/ch16-advanced/selfpatch/selfpatch-rom.asm) incluye `walk.asm` con
`%include` dentro del cartucho. v32as lo ve venir y avisa en las dos líneas que parchean, y la
ejecución termina con un error de CPU, el número 1, `InvalidMemoryWrite`
(capítulo [15](15-debugging.es.md#errores-de-cpu)):

```sh
$ v32as -g --rom-xml obj/sp-rom.xml -o obj/sp-rom.vbin selfpatch-rom.asm
walk.asm:18:5: warning: IR is patched at run time: this code must execute from RAM, cartridge ROM is read-only
walk.asm:35:5: warning: IV is patched at run time: this code must execute from RAM, cartridge ROM is read-only
$ packrom obj/sp-rom.xml -o bin/sp-rom.v32
$ v32sim -B $BIOS --fast -q -r -x --max-frames=400 bin/sp-rom.v32 </dev/null; echo "exit status $?"
[v32sim] system error 1 at IP=0x20000015
exit status 3
```

> [!CAUTION]
> El código que se parchea a sí mismo es difícil de depurar, difícil de leer e **inseguro para el
> optimizador**: `v32opt` no tiene noción de `IR` ni de `IV`, así que no sabe que la siguiente
> instrucción va a cambiar. Mantén ese código en un módulo pequeño, comenta cada parche y déjalo fuera
> de lo que pasa por `v32opt`. En esta consola rara vez compensa: una tabla de saltos o unas cuantas
> rutinas generadas con `%rep` te dan la velocidad sin ninguno de los riesgos.

## El optimizador

`v32opt` reescribe un archivo de ensamblador en otro más rápido. El `Make.sh` generado lo ejecuta por
defecto y empaqueta el resultado como un segundo cartucho, `NAMEOpt.v32`, junto al normal
([capítulo 5](05-build-pipeline.es.md)). Se escribió para la **salida de un compilador**, así que con
código escrito a mano hace lo que es capaz de reconocer.

[`optimize/checksum.asm`](examples/ch16-advanced/optimize/checksum.asm) rellena un array y lo suma, tal
como se escribe la primera vez, y muestra la suma de comprobación y los **ciclos de CPU que tardaron
las dos rutinas** (leídos de `TIM_CycleCounter` antes y después). La versión Opt la genera el script
generado:

```sh
$ v32as -g --build-scripts -o obj/checksum.vbin checksum.asm
$ ./Make.sh | tail -n 3
--------------------------

BUILD SUCCESSFUL
$ ls bin
checksum.v32
checksumOpt.v32
```

Cada cartucho guarda sus dos resultados en la RAM, para que un comando pueda leerlos (`--dump=2@0`: dos
palabras a partir de la dirección 0):

```sh
$ for c in checksum checksumOpt; do echo -n "$c: "; v32sim -B $BIOS --fast -q -r --max-frames=300 --dump=2@0 bin/$c.v32 </dev/null | tr '\n' ' '; echo; done
checksum: 6048 1097
checksumOpt: 6048 1096
```

La suma es la misma (6048); los ciclos pasaron de 1097 a 1096: **uno**. El optimizador encontró el
`mov R0, 0` duplicado que dejé en `_checksum` ("por costumbre: lo vuelvo a fijar por si acaso") y lo
borró. La diferencia entre el ensamblador que recibió y el que produjo lo cuenta todo:

```sh
$ diff obj/checksumPre.asm obj/checksumOpt.asm
53d52
<
80,81d78
<
< ; _fill: array[i] = 3 * i for i = 0 .. N-1. Clobbers R1 to R4.
100d96
<     mov   R0, 0                         ; (a habit: set it again to be safe)
142a139
> __v32opt_loop_1:
148c145,146
<     jmp   _print_string_loop
---
>     mov   R3, [R2]                      ; the next character
>     JT R3, __v32opt_loop_1
211a210
> __v32opt_loop_2:
214c213,214
<     jmp   _print_centered_count
---
>     mov   R2, [R3]
>     JT R2, __v32opt_loop_2
```

Además de la línea borrada, el diff muestra bucles de la *biblioteca*, `_print_string` y
`_print_centered`, dados la vuelta (un bucle con la comprobación al final ahorra un `jmp` por vuelta),
lo que aquí no importa porque se ejecutan una vez. `v32opt -t` lista las transformaciones que aplicó:

```sh
$ v32opt -O3 -t obj/checksumPre.asm | tr '\n' ' '
peephole-jumps:2 peephole-movs:1 loop-invert:2 total:5
```

### Escribir para el optimizador

Las pasadas grandes del optimizador (promover variables locales a registros, desenrollar, eliminar
marcos) buscan las **formas del compilador**: una función `__function_NAME` con `push BP` /
`mov BP, SP`, variables locales en `[BP-1]` y por debajo, etiquetas de bucle `.local`.
[`optimize/frames.asm`](examples/ch16-advanced/optimize/frames.asm) es el mismo programa escrito así, a
mano. Empieza como un programa compilado, con un `call __function_main` y un `hlt` *sin etiqueta* (las
raíces desde las que el optimizador empieza a buscar código vivo):

```asm
    call  __function_main
    hlt

__function_main:
    in    R5, TIM_CycleCounter
    call  __function_fill
    call  __function_checksum
```

```sh
$ v32as -g --build-scripts -o obj/frames.vbin frames.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ for c in frames framesOpt; do echo -n "$c: "; v32sim -B $BIOS --fast -q -r --max-frames=300 --dump=2@0 bin/$c.v32 </dev/null | tr '\n' ' '; echo; done
frames: 6048 1948
framesOpt: 6048 788
$ v32opt -O3 -t obj/framesPre.asm | tr '\n' ' '
peephole-dead-stores:1 peephole-forwarding:5 peephole-immediate-prop:1 peephole-jumps:1 peephole-movs:1 peephole-dead-regs:4 peephole-copies:18 omit-frame-pointers:2 promote-regs:15 loop-invert:5 loop-index:1 loop-unroll-partial:1 loop-strength:1 total:56
```

1948 ciclos se convirtieron en 788 (un 60% menos, con el mismo resultado): las variables locales viven
en registros, los marcos han desaparecido, los bucles están dados la vuelta y desenrollados. Compara
con las 5 transformaciones y el único ciclo que dio arriba el mismo trabajo escrito de la forma
"natural": el optimizador no hace magia, es un reconocedor de patrones, y `frames.asm` está escrito con
la forma que conoce. La sección siguiente muestra lo mismo con la salida del propio compilador.

### Lo que hace v32opt con C

[`optimize/ck.c`](examples/ch16-advanced/optimize/ck.c) es el mismo trabajo en C. Tres compilaciones
suyas comparan lo que puede hacer el optimizador, generadas por el
[Makefile](examples/ch16-advanced/optimize/Makefile): sin `v32opt`, con `v32opt -O3` sobre el
ensamblador del propio compilador, y con `-O3` sobre el ensamblador *preprocesado*
(`v32as -E -P --keep-locals`), que es lo que le pasa el `Make.sh` generado para cada programa:

```sh
$ make
mkdir -p obj
v32cc -g --no-build-scripts --rom-xml obj/ck.xml -o obj/ck.asm ck.c
v32as -w obj/ck.asm -o obj/ck.vbin
mkdir -p bin
packrom obj/ck.xml -o bin/ck.v32
v32opt -O3 obj/ck.asm -o obj/ckOpt.asm
v32as -w obj/ckOpt.asm -o obj/ckOpt.vbin
sed 's/ck.vbin/ckOpt.vbin/' obj/ck.xml > obj/ckOpt.xml
mkdir -p bin
packrom obj/ckOpt.xml -o bin/ckOpt.v32
v32as -E -P --keep-locals obj/ck.asm -o obj/ckPre.asm
v32opt -O3 obj/ckPre.asm -o obj/ckPreOpt.asm
v32as -w obj/ckPreOpt.asm -o obj/ckPreOpt.vbin
sed 's/ck.vbin/ckPreOpt.vbin/' obj/ck.xml > obj/ckPreOpt.xml
mkdir -p bin
packrom obj/ckPreOpt.xml -o bin/ckPreOpt.v32
$ for c in ck ckOpt ckPreOpt; do echo -n "$c: "; v32sim -B $BIOS --fast -q -r -x --max-frames=400 --frame-stats=obj/$c.csv --frame-stats-skip=260 --frame-stats-top=0 bin/$c.v32 </dev/null 2>&1 | grep 'cpu.cycles' | cut -c1-60; done
ck: [frame-stats] cpu.cycles             1956.00    1956    1956
ckOpt: [frame-stats] cpu.cycles              790.00     790     790
ckPreOpt: [frame-stats] cpu.cycles              790.00     790     790
$ for f in ckPre ck; do echo -n "$f.asm: "; v32opt -O3 -t obj/$f.asm | tr '\n' ' '; echo; done
ckPre.asm: peephole-dead-stores:1 peephole-forwarding:5 peephole-immediate-prop:1 peephole-movs:1 peephole-dead-regs:4 peephole-copies:18 dce:1 omit-frame-pointers:2 inline:1 promote-regs:15 loop-invert:3 loop-index:1 loop-unroll-partial:1 loop-strength:1 total:55
ck.asm: peephole-dead-stores:1 peephole-forwarding:5 peephole-immediate-prop:1 peephole-movs:1 peephole-dead-regs:4 peephole-copies:18 dce:1 omit-frame-pointers:2 inline:1 promote-regs:15 loop-invert:3 loop-index:1 loop-unroll-partial:1 loop-strength:1 total:55
```

Un fotograma cuesta 1956 ciclos sin el optimizador y **790** con él, sobre el texto del compilador o
sobre el texto preprocesado: las mismas 55 transformaciones. No siempre fue así. El preprocesador
renombra una `.label` local de un archivo a `function__label` (`.for_6_start` bajo
`__function_checksum:` se convierte en `__function_checksum__for_6_start`), y `v32opt` toma cualquier
etiqueta que empiece por `__function_` como la entrada de una función, así que cada bucle se convertía
en una función propia y las pasadas que desenrollan, promueven y expanden en línea no encontraban nada
(1951 ciclos, 7 transformaciones, con el `-E -P` de entonces). `v32as -E --keep-locals`, nuevo en
`20261128-dev`, deja las `.labels` tal como están escritas; el `Make.sh` y el `Make.bat` generados usan
`v32as -E -P --keep-locals` para la compilación Opt, así que un programa compilado con ellos obtiene
el resultado del compilador. Si ejecutas `v32as -E -P` a mano para alimentar `v32opt`, añade
`--keep-locals`; lo otro que hace `-E` con el texto (los `%define` de números se convierten en
números) no importa, porque `v32opt` resuelve por sí mismo los `%define` enteros.

### Dos trampas

**Código muerto que no estaba muerto (corregido en `20261128-dev`).** La eliminación de código muerto
conserva lo que se puede alcanzar desde la entrada del programa y elimina las rutinas `__function_NAME`
a las que no llega nada. Las versiones antiguas de `v32opt` solo examinaban el código sin etiqueta del
principio del archivo y `__function_main`: si le dabas a tu programa una entrada con etiqueta
(`_start:`, `_main:`) y llamabas a tus rutinas desde ahí, no se alcanzaban, se **eliminaban**, y el
cartucho Opt llamaba a código que ya no estaba. El `v32opt` actual examina cada fragmento de código
tal como está escrito, con etiqueta o sin ella. Para verlo, aquí tienes `frames.asm` con su entrada
llamada `_main` y el inicio sin etiqueta etiquetado como `_start` (el `sed` hace la copia), compilado
con el script generado; los dos cartuchos dan la misma respuesta y no se pierde ninguna rutina:

```sh
$ sed -e 's/^    call  __function_main/_start:\n    call  __function_main/' -e 's/^__function_main:/_main:/' -e 's/call  __function_main/call  _main/' frames.asm > trap.asm
$ v32as --build-scripts -o obj/trap.vbin trap.asm && ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ for c in trap trapOpt; do echo -n "$c: "; v32sim -B $BIOS --fast -q -r --max-frames=300 --dump=2@0 bin/$c.v32 </dev/null | tr '\n' ' '; echo; done
trap: 6048 1948
trapOpt: 6048 788
$ grep -c '^__function_' obj/trapPre.asm obj/trapOpt.asm
obj/trapPre.asm:2
obj/trapOpt.asm:2
$ rm trap.asm
```

(`v32opt -t` sobre el mismo archivo ya no dice `dce:6`, como decía con `v32opt` `20270101-release`,
donde `__function_fill` y `__function_checksum` habían desaparecido de `trapOpt.asm`). Si tienes un
`v32opt` más antiguo, llama a tu entrada `__function_main` o déjala sin etiqueta. En cualquier caso,
cuando uses `v32opt` con ensamblador escrito a mano, **ejecuta el cartucho Opt** y compáralo con el
normal (como con la suma de comprobación de arriba) antes de fiarte. La segunda trampa es la de la
sección anterior: el código que se parchea a sí mismo.

> [!TIP]
> Trata el optimizador como una segunda opinión, no como un paso del que te fías: compila con él y sin
> él, ejecuta los dos y compara los números del programa (una suma de comprobación, el número de
> fotogramas). `NO_OPT=1 ./Make.sh` compila solo el cartucho normal, y `V32OPT_FLAGS=-O1 ./Make.sh`
> elige un nivel más prudente.

## Mezclar con la salida de un compilador

Los compiladores v32cc (C) y v32lua (Lua) escriben ensamblador que v32as puede leer, y el ensamblador
que escribes tú se puede enlazar con él. Los dos lados deben ponerse de acuerdo en la **convención de
llamada** ([asmref](../asmref.es.md#convención-de-llamada)); en resumen:

- Los argumentos van en la pila: quien llama reserva espacio (`isub SP, N`), guarda el argumento *i*
  en `[SP+i]` y llama; la función llamada, tras `push BP` / `mov BP, SP`, encuentra el argumento *i*
  en `[BP+2+i]`.
- El resultado vuelve en `R0`.
- **Ningún registro sobrevive a una llamada**: quien llama guarda lo que aún necesite. Una rutina
  llamada desde C no tiene que conservar nada, pero una que llama a C no debe esperar recuperar sus
  registros.
- Quien llama quita el espacio de los argumentos después de la llamada.
- Los compiladores nombran una función de C `NAME` con la etiqueta `__function_NAME`.

El ejemplo [`mixed/`](examples/ch16-advanced/mixed/) es un único cartucho hecho de las dos cosas.
`mixed.c` tiene `main` y `wave` y llama a `bar_height`, que está escrita en ensamblador
([`bars.asm`](examples/ch16-advanced/mixed/bars.asm)); `bar_height` vuelve a llamar a `wave` en C y
después a una función en ensamblador, `clamp`. Parte de `bars.asm`:

```asm
global __function_clamp
global __function_bar_height
extern __function_wave                ; escrita en C

; int bar_height( int i ) = clamp( wave( i * 10 ), 20, 180 )
__function_bar_height:
    push  BP
    mov   BP, SP
    isub  SP, 1                     ; espacio para el único argumento de wave()
    mov   R0, [BP+2]                ; i
    imul  R0, 10
    mov   [SP], R0
    call  __function_wave           ; una función escrita en C
    iadd  SP, 1                     ; quien llama quita el espacio de los argumentos
```

`v32cc --asm-objects` escribe las líneas `global` y `extern` de sus funciones, para que su ensamblador
también se pueda ensamblar con `-C`; `-g` añade los marcadores `;@src FILE:LINE`, que indican de qué
línea de C vino cada instrucción, y `--map` le dice a `v32as` que los use. El Makefile:

```sh
$ make
mkdir -p obj
v32cc -g --no-build-scripts --asm-objects --rom-xml obj/mixed.xml -o obj/mixed.asm mixed.c
v32as -C --map obj/mixed.asm.debug obj/mixed.asm -o obj/mixed.v32ob
v32as -C bars.asm -o obj/bars.v32ob
v32asld -g -o obj/mixed.vbin obj/mixed.v32ob obj/bars.v32ob
mkdir -p bin
packrom obj/mixed.xml -o bin/mixed.v32
```

Los marcadores están en el texto que escribió el compilador:

```sh
$ grep -n -A7 '^__function_wave:' obj/mixed.asm
1213:__function_wave:
1214-;@src mixed.c:15
1215-  push BP
1216-  mov BP, SP
1217-  isub SP, 1
1218-;@var n loc=BP+2 type=int
1219-;@var m loc=BP-1 type=int
1220-;@src mixed.c:17
```

El archivo de depuración del programa terminado (`-g` del enlazador) nombra las líneas de **ambos**
lenguajes: las líneas de C a través del mapa, y las de ensamblador tal cual:

```sh
$ grep -m2 'mixed.c' obj/mixed.vbin.debug; grep -m2 'bars.asm' obj/mixed.vbin.debug
0x200003E5,mixed.c,15,wave
0x200003E9,mixed.c,17
0x20000461,bars.asm,14,__function_clamp
0x20000462,bars.asm,15
```

Así que una sesión de v32sim ve a través de la frontera entre lenguajes.
[`sessions/bt.cmd`](examples/ch16-advanced/mixed/sessions/bt.cmd) se detiene en `clamp`, en
ensamblador, y pide una traza de la pila: muestra la función en ensamblador, la función en ensamblador
que la llamó y la función de C que llamó a esta:

```sh
$ v32sim -B $BIOS --fast -q --source bin/mixed.v32 < sessions/bt.cmd
[breakpoint] triggered on 0x20000461 (bars.asm:14 in __function_clamp)
#0  __function_clamp (bars.asm:14)
#1  __function_bar_height (bars.asm:41)  [0x20000488]
#2  main (mixed.c:36)  [0x20000425]
#3  ?? [0x20000002]
#4  ?? [0x10000008]
R0/d: 180
```

![Diez barras: alturas calculadas por ensamblador y C llamándose entre sí](images/ch16-mixed.png)

(`#3` y `#4`, con `??`, son el código de arranque del cartucho y la BIOS. Con v32sim anterior a
`20261128-dev`, `#2` mostraba la etiqueta de bucle del compilador, `__function_main__for_10_start`, y
no la función `main`; la misma sesión se puede ejecutar desde un archivo de comandos,
`v32sim ... -C sessions/bt.cmd bin/mixed.v32`, que desde esa versión también ejecuta `continue`).

La misma convención es la de v32lua: un programa en Lua puede contener ensamblador, consulta el
[capítulo 16 de la serie de v32lua](../v32lua/16-advanced-features.es.md#ensamblador-en-línea), y el
optimizador trata los dos compiladores de forma distinta (`v32opt --abi` y `-L lua`). Las funciones en
ensamblador de esta sección se probaron con C, no con Lua.

> [!NOTE]
> v32cc no crea carpetas (`obj/` la crea el Makefile). Sin `--asm-objects`, el ensamblador del
> compilador no tiene ningún `extern` para una función de otro archivo, y la llamada a `bar_height` se
> informaba como `undefined reference`. Si una llamada a través de la frontera no enlaza, comprueba que
> los dos lados escriben igual la etiqueta, con el prefijo `__function_`, y que es `global` en un lado
> y `extern` en el otro.

## Archivos de direcciones: -r y --symbols

Dos archivos pequeños dicen dónde acabó cada cosa en el programa. `-r FILE` (también en `v32asld`)
escribe `index,value` para **cada palabra que contiene una dirección**: el número de palabra en el
programa y la dirección que contiene. Un cargador que coloque el programa en un sitio distinto de aquel
para el que se ensambló necesita exactamente esa lista para sumar la diferencia. `--symbols FILE`
escribe la **tabla de etiquetas**: `address,name,kind`, donde `F` es una etiqueta en código y `D` una
en datos. Los dos se escriben *además del* VBIN, y son la forma legible por máquina de lo que muestra
`-g`:

```sh
$ v32as -r obj/standard.rel --symbols=obj/standard.sym -o obj/standard.vbin standard.asm
$ head -n 4 obj/standard.rel
12,0x2000002D
23,0x20000022
33,0x20000015
41,0x20000011
$ head -n 8 obj/standard.sym
0x20000000,_main,F
0x20000011,_row,F
0x20000015,_char,F
0x20000022,_row_done,F
0x2000002A,_idle,F
0x2000002D,_lines,D
0x20000030,_line_one,D
0x20000046,_line_two,D
```

`--symbols-all` (junto con `--symbols`) añade las etiquetas privadas de un archivo, como
`function.local`, y las del propio compilador. En el lado del enlazador
(`v32asld -r ... --symbols=...`) los archivos describen todo el programa enlazado, y desde
`20261128-dev` dicen lo mismo que los de un solo archivo: las `.labels` locales de un archivo quedan
fuera salvo que también se indique `v32asld --symbols-all` (`v32as -C` las marca en el archivo objeto,
para que el enlazador pueda distinguirlas), y las funciones de un archivo objeto escrito a mano
aparecen junto a las del compilador. En el ejemplo `mixed`:

```sh
$ v32asld --symbols=obj/m.sym -o obj/m.vbin obj/mixed.v32ob obj/bars.v32ob
$ v32asld --symbols=obj/m-all.sym --symbols-all -o obj/m.vbin obj/mixed.v32ob obj/bars.v32ob
$ wc -l obj/m.sym obj/m-all.sym
  49 obj/m.sym
 124 obj/m-all.sym
 173 total
$ grep -E 'clamp|bar_height' obj/m.sym
0x20000461,__function_clamp,F
0x2000046E,__function_bar_height,F
```

(Los archivos objeto creados por un `v32as` anterior a `20261128-dev` no llevan esa marca y listan sus
etiquetas locales con el nombre que les dio el ensamblador, como `_f__loop`).

## Compilar una BIOS

Todo lo anterior era un **cartucho**. La BIOS también es un programa, ensamblado para la dirección
`0x10000000` con `-b` (`-c`, la opción por defecto, es `0x20000000`, y `-O ADDR` cualquier otra). La
consola arranca la CPU en `0x10000004`; las cuatro primeras palabras son el **vector de error**, al que
salta la CPU cuando se produce un error de CPU, con los detalles en `R0` a `R3`
(capítulo [15](15-debugging.es.md#errores-de-cpu)). La BIOS llama a la primera palabra del cartucho. Una ROM
de BIOS necesita además una textura y un sonido ("exactly 1 texture and 1 sound", dice `packrom`),
que en la más pequeña son de relleno.
[`mybios/bios.asm`](examples/ch16-advanced/mybios/bios.asm) es una BIOS mínima que solo hace dos
cosas: mostrar una pantalla verde durante 30 fotogramas y arrancar el cartucho, o pintar la pantalla
de rojo cuando se produce un error (y dejar el código de error en la RAM). La parte que importa es el
principio:

```asm
%texture TEX_UNUSED "assets/texture.png"   ; una definición de BIOS debe contener exactamente una textura ...
%sound   SND_UNUSED "assets/silence.wav"      ; ... y exactamente un sonido
...
; --- 0x10000000: el vector de error (4 palabras) ---
    call  _error_handler
    wait                                ; el manejador dibuja; la pantalla lo muestra al final del fotograma
    hlt                                 ; no queda nada que hacer: la consola se detiene

; --- 0x10000004: donde la consola arranca la CPU ---
_start:
```

`--build-scripts` también escribe un `Make.sh` para una BIOS: convierte la textura y el sonido y
empaqueta la ROM. (Un sonido de BIOS en otro formato lo convierte
[MEDIAtoVIRCON](05-build-pipeline.es.md#otros-formatos-multimedia-mediatovircon), que el script ejecuta con
`--bios` para que se aplique el límite de sonido de la BIOS). El Makefile
([`mybios/Makefile`](examples/ch16-advanced/mybios/Makefile)) compila la BIOS de esta manera y los dos
cartuchos de prueba directamente:

```sh
$ make
v32as -b -g --build-scripts -o obj/bios.vbin bios.asm
NO_OPT=1 ./Make.sh
note: v32opt not used -- skipping the optimized (Opt) build

Assemble the ASM code
--------------------------

Convert the textures and sounds
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
v32as -g --rom-xml obj/cart.xml -o obj/cart.vbin cart.asm
mkdir -p bin
packrom obj/cart.xml -o bin/cart.v32
v32as -g -DFAIL --rom-xml obj/fail.xml -o obj/fail.vbin cart.asm
mkdir -p bin
packrom obj/fail.xml -o bin/fail.v32
$ ls bin
bios.v32
cart.v32
fail.v32
```

v32sim ejecuta una BIOS tuya con `-B`, en lugar de la StandardBios. El primer cartucho arranca
normalmente; el segundo es `cart.asm` compilado con `-DFAIL`, que divide entre cero:

```sh
$ v32sim -B bin/bios.v32 --fast -q -r -x --max-frames=100 --screenshot-at=60 --screenshot-file=obj/cart-%d.png bin/cart.v32 </dev/null; echo "exit status $?"
[screenshot] frame 60: wrote obj/cart-60.png
exit status 2
$ v32sim -B bin/bios.v32 --fast -q -r -x --max-frames=100 bin/fail.v32 </dev/null; echo "exit status $?"
[v32sim] system error 6 at IP=0x20000007
exit status 3
```

La segunda ejecución se detiene en el error de CPU, como en el capítulo 15. En una sesión se ejecutan
el vector de error y su manejador, y se puede leer lo que guardó la BIOS
([`fail.cmd`](examples/ch16-advanced/mybios/fail.cmd)):

```sh
$ cat fail.cmd
# a CPU error stops v32sim at the error vector; let the BIOS handler run to its WAIT, then look
continue
break 0x10000002
continue
print/d ram:0x0
print ram:0x1
screenshot obj/bios-fail.png
quit
$ v32sim -B bin/bios.v32 --fast -q --source bin/fail.v32 < fail.cmd
[breakpoint] triggered on 0x10000002 (bios.asm:16)
0x00000000/d: 6
0x00000001: 0x20000008
[screenshot] wrote obj/bios-fail.png
```

El error 6 (una división entre cero) y la dirección posterior al `idiv` que falló: el manejador de
`bios.asm` los escribió a partir de `R0` y `R1`.

![Las tres pantallas de la BIOS mínima: la suya, la del cartucho y la del manejador de errores](images/ch16-bios.png)

> [!WARNING]
> Una BIOS de este tipo es un **juguete**. No dibuja ningún logotipo, no prepara nada y su textura es
> de relleno, así que un cartucho que dibuje con la textura de la BIOS (como hacen los programas que
> incluyen `text.asm`) no muestra nada útil con ella. Úsala para aprender cómo arranca la máquina, no
> para ejecutar tus juegos.

## --v32x, en breve

`--v32x` escribe el formato **V32X** del sistema operativo v32nix en lugar de un VBIN: una cabecera de
8 palabras seguida del programa, para código que se ejecuta desde la RAM (por eso necesita `-O`). Las
palabras de la cabecera son `V32X`, la versión 1, el tamaño de la cabecera, el tamaño del programa,
las palabras de datos que siguen al programa (puestas a cero por `exec`), la entrada, la dirección base
y los indicadores:

```sh
$ v32as -O 0x100000 --v32x --v32x-data 0 -o obj/cart.v32x cart.asm
$ od -A d -t x4 obj/cart.v32x | head -n 3
0000000 58323356 00000001 00000008 00000008
0000016 00000000 00000000 00100000 00000000
0000032 4e000000 ff800000 60000202 62000200
```

(`0x58323356` son las letras `V32X` leídas como una palabra *little-endian*, seguidas de `1`, `8` por
las 8 palabras de la cabecera y `8` por el programa: las mismas ocho palabras que en `cart.vbin`, con
una cabecera propia, y luego la entrada `0` y la base `0x100000`). El enlazador tiene la misma opción,
`v32asld --v32x --data=N`. v32nix es un proyecto aparte; esto es todo lo que dice el capítulo sobre el
formato.

## Código máquina: --hex

`v32as --hex` lee palabras de 32 bits escritas en hexadecimal en lugar de ensamblador, comprueba que sean instrucciones y escribe el VBIN (necesita v32as `20261220-dev` o posterior). Un archivo cuyo nombre termina en `.hex` se lee así sin la opción. [`hex/clear.hex`](examples/ch16-advanced/hex/clear.hex) es un programa completo en siete palabras; `;` empieza un comentario:

```text
62000202 FF0080FF       ; out GPU_ClearColor, 0xFF0080FF
62000200 00000010       ; out GPU_Command, GPUCommand_ClearScreen
04000000                ; wait
0A000000 20000000       ; jmp 0x20000000
```

Cada palabra de instrucción se forma con los campos del [formato de instrucción](../asmref.es.md#formato-de-instrucción): el código de operación en los bits 31 a 26, el indicador de inmediato en el bit 25, los registros en los bits 24 a 17, el modo de `MOV` en los bits 16 a 14 y el número de puerto en los bits 13 a 0.

| Palabra | Código de operación | Indicador de inmediato | Puerto | Palabra siguiente |
|---|---|---|---|---|
| `62000202` | `0x18` `OUT` | 1 | `0x202` `GPU_ClearColor` | el color, naranja |
| `62000200` | `0x18` `OUT` | 1 | `0x200` `GPU_Command` | `0x10`, borrar la pantalla |
| `04000000` | `0x01` `WAIT` | 0 | | |
| `0A000000` | `0x02` `JMP` | 1 | | la primera dirección del cartucho |

Para `out`, `0x18 << 26` es `0x60000000`, el indicador de inmediato suma `0x02000000`, y el puerto se añade abajo: `0x62000202`. Con el indicador puesto, la palabra siguiente es el operando, así que estas cuatro instrucciones ocupan siete palabras.

`--hex` no puede escribir una definición de ROM ni combinarse con `--pack`, así que [`clear.xml`](examples/ch16-advanced/hex/clear.xml) está escrito a mano ([capítulo 3](03-hello-world.es.md#la-definición-de-rom-a-mano)):

```sh
$ v32as --hex clear.hex                     # writes clear.vbin
$ packrom clear.xml -o clear.v32
$ v32sim -B $BIOS clear.v32
```

La pantalla queda naranja. `-T` hace el camino inverso y escribe cada instrucción como comentario, una comprobación de tus cuentas:

```sh
$ v32as --hex -T -c clear.hex
OFFSET:      0x20000000
instruction: 0x62000202   ; out GPU_ClearColor, 0xFF0080FF
immediate:   0xFF0080FF
-----------------------
OFFSET:      0x20000002
instruction: 0x62000200   ; out GPU_Command, 16
immediate:   0x00000010
-----------------------
OFFSET:      0x20000004
instruction: 0x04000000   ; wait
-----------------------
OFFSET:      0x20000005
instruction: 0x0A000000   ; jmp 0x20000000
immediate:   0x20000000
-----------------------
```

Una palabra que el ensamblador nunca habría podido escribir es un error, y no se escribe nada. Un archivo cuya segunda línea es `72000000`, tras una instrucción correcta:

```text
bad.hex:2: error: 0x72000000: CIF takes no immediate word (the immediate bit is set)
bad.hex:2: error: the immediate word of 0x72000000 is missing: its immediate bit is set and the input ends
v32as: 2 errors: nothing written
```

Las palabras que son datos y no instrucciones se marcan con `data:` delante.

## Rendimiento

El ciclo es la unidad de una CPU de Vircon32: una **instrucción cuesta un ciclo**, sea cual sea (hay
250.000 por fotograma; el capítulo [7](07-game-loop-and-timing.es.md#el-presupuesto-de-ciclos) usa ese dato). La
excepción son `movs` y `sets`, que cuestan **un ciclo por palabra** que mueven o rellenan (la cuenta
de `CR`). Así que una multiplicación cuesta lo mismo que un `mov`, un desplazamiento no es más barato
que `imul`, y una lectura de la RAM cuesta lo mismo que una copia entre registros: lo que ahorras son
**instrucciones**, tantas como puedas sacar de un bucle. Y la forma de averiguarlo no es suponer sino
contar, con el contador que da el hardware: leer dos veces el puerto `TIM_CycleCounter` y restar.
[`perf/bench.asm`](examples/ch16-advanced/perf/bench.asm) lo hace para doce pequeños experimentos.
Este es el primero, con una pareja de macros que oculta la lectura y la resta (el `in` que lee el
contador la segunda vez no se carga a la prueba):

```asm
%macro TIMER_START 0
    in    R10, TIM_CycleCounter
%endmacro
%macro TIMER_STOP 1
    in    R9, TIM_CycleCounter
    isub  R9, R10
    isub  R9, 1
    mov   [%1], R9
%endmacro

    ; copia 256 palabras con un bucle: 6 instrucciones por palabra
    TIMER_START
    mov   R1, SRC
    mov   R2, DST
    mov   R3, N
.copy_loop:
    mov   R4, [R1]
    mov   [R2], R4
    iadd  R1, 1
    iadd  R2, 1
    isub  R3, 1
    jt    R3, .copy_loop
    TIMER_STOP T_COPY_LOOP
```

El programa muestra los resultados en pantalla y los guarda en la RAM. Compílalo y lee los 12
resultados (en el orden de la tabla de abajo):

```sh
$ v32as -g --build-scripts -o obj/bench.vbin bench.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ v32sim -B $BIOS --fast -q -r --max-frames=300 --dump=12@0 --screenshot-at=30 --screenshot-file=obj/bench-%d.png bin/bench.v32 </dev/null 2>&1 | tr '\n' ' '
[screenshot] frame 30: wrote obj/bench-30.png 0 1539 259 1027 259 502 302 227 101 101 100 100
```

![Los resultados de los doce experimentos, en ciclos](images/ch16-cycles.png)

Léelos junto al número de instrucciones:

| Prueba | Ciclos | Por qué |
|---|---|---|
| nada (la propia medición) | 0 | la macro resta su propio coste |
| copiar 256 palabras, bucle | 1539 | 6 instrucciones x 256 + 3 de preparación |
| copiar 256 palabras, `movs` | 259 | 3 movimientos de preparación + `movs` (1 ciclo por palabra) |
| rellenar 256 palabras, bucle | 1027 | 4 instrucciones x 256 + 3 |
| rellenar 256 palabras, `sets` | 259 | lo mismo que `movs` |
| sumar de 1 a 100, contando **hacia arriba** | 502 | 5 instrucciones por vuelta: sumar, incrementar, copiar, comparar, saltar |
| sumar de 100 a 1, contando **hacia abajo** | 302 | 3 por vuelta: el contador *es* la condición del bucle |
| lo mismo, desenrollado 4 veces | 227 | 9 instrucciones por cada 4 sumas: una comprobación cada cuatro |
| 100 x `imul R0, 3` | 101 | un ciclo cada una, más el `mov` que lo preparó |
| 100 x `shl R0, 1` | 101 | **lo mismo que `imul`**: un desplazamiento no gana nada |
| 100 x `mov R1, R2` | 100 | un ciclo |
| 100 x `mov R1, [SRC]` | 100 | **lo mismo que un movimiento entre registros**: la RAM no es más lenta |

De la tabla salen cuatro reglas, y son lo que buscaba el optimizador de la sección anterior:

1. **`movs` y `sets`** para bloques: seis veces más rápido en una copia y cuatro en un relleno en esta
   prueba, y la diferencia crece con el bloque (el bucle cuesta 6 y 4 ciclos por palabra, la
   instrucción 1).
2. **Cuenta hacia abajo hasta cero**: `jt R1, loop` comprueba el propio contador, mientras que un bucle
   hacia arriba gasta un `mov`, una comparación (`ile`) y el salto. 502 pasó a 302 cambiando la forma
   del bucle y nada más.
3. **Desenrolla** solo cuando el cuerpo del bucle es *pequeño*: dejar una cuarta parte de los
   saltos ahorró 75 ciclos de 302, y cuesta espacio de código (un fotograma solo tiene 250.000
   ciclos, y un cartucho también tiene límite).
4. **No sustituyas `imul` por desplazamientos** para ganar velocidad: no ahorra nada. Hazlo cuando el
   desplazamiento se lea mejor.

> [!TIP]
> `--frame-stats` de v32sim ([capítulo 15](15-debugging.es.md#cuánto-pesa-un-fotograma---frame-stats)) da el
> mismo tipo de número para el fotograma *entero* sin cambiar el programa: ciclos por fotograma frente
> a los 250.000. Usa el contador dentro del programa para una parte, y las estadísticas para el
> conjunto.

## Hacia dónde seguir

Este era el último capítulo. Las piezas que ya tienes: una compilación que produce cartuchos
(capítulo 5), macros y bibliotecas (6), el bucle, los gráficos, la entrada y el sonido (7 a 10), tres
juegos (11 a 13), datos y partidas guardadas (14), las herramientas para encontrar tus errores (15) y,
aquí, las herramientas para ir más allá de un solo archivo y un solo dialecto. La referencia de cada
instrucción es [asmref](../asmref.es.md), el manual de las herramientas es el
[README de v32as](https://github.com/wedge1020/v32as), y la serie hermana para los compiladores es
[v32lua](../v32lua/README.es.md).

---

← [15. Depuración](15-debugging.es.md) · [Índice](README.es.md)
