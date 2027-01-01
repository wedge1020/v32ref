[English](15-debugging.md) | **Español** | [Français](15-debugging.fr.md)

# 15. Depuración

Un programa en ensamblador no tiene red de seguridad. No hay excepciones con un mensaje, ni traza de
la pila, ni `printf`: una instrucción equivocada o bien hace algo plausible y erróneo, o bien la CPU
lanza uno de sus once errores de hardware y la BIOS pinta una pantalla. Este capítulo trata de
averiguar qué está pasando, en el orden en que lo necesitarás: primero lo que te dice el
**ensamblador** (diagnósticos, listados, la salida del preprocesador, el modo interactivo, los
archivos de depuración), después el **simulador** [v32sim](https://github.com/wedge1020/v32sim)
usado como depurador y como banco de pruebas para cartuchos en ensamblador, luego los errores propios
de la CPU y, por último, un catálogo de los fallos que de verdad escriben los programadores de
ensamblador, cada uno con su síntoma y la forma más rápida de encontrarlo.

Necesitas los capítulos [3](03-hello-world.es.md) a [5](05-build-pipeline.es.md) (escribir y compilar un
cartucho), y el capítulo [6](06-preprocessor-and-macros.es.md) para los ejemplos de macros. Todos los
programas están en [`examples/ch15-debugging/`](examples/ch15-debugging/). Todo se ejecutó con v32as
`20270101-release` y v32sim `20270101-release`, con la StandardBios (`$BIOS` es, más abajo, la ruta de
su `StandardBios.v32`); las sesiones son salida real, recortada con `head` o `...` donde se
indica.

> [!TIP]
> Este capítulo usa v32sim para encontrar fallos en ensamblador. El [tutorial de v32sim](../v32sim/README.es.md) trata la herramienta en sí: cada comando y opción, scripts por lotes y entrada programada, capturas de pantalla, conjuntos de pruebas (el [capítulo 12](../v32sim/12-testing-a-game.es.md) prueba el Pong, el Snake y el Starfall de esta serie), estadísticas por fotograma y el perfilador.

## Contenido

- [Leer los diagnósticos](#leer-los-diagnósticos)
- [Lo que ve el ensamblador: listados y el preprocesador](#lo-que-ve-el-ensamblador-listados-y-el-preprocesador)
- [El modo interactivo](#el-modo-interactivo)
- [Archivos de depuración: -g](#archivos-de-depuración--g)
- [Depurar con v32sim](#depurar-con-v32sim)
- [Errores de la CPU](#errores-de-cpu)
- [Fallos comunes](#errores-habituales)
- [Una lista de comprobación](#lista-de-comprobación)

## Leer los diagnósticos

Todos los mensajes de v32as tienen la forma `file:line[:column]: error|warning|note: text`, la forma
a la que los editores y `make` saben saltar. v32as no se detiene en el primer error: informa de lo
que puede y luego termina con estado 1 (los avisos por sí solos dejan el estado en 0).
[`diagnostics/typos.asm`](examples/ch15-debugging/diagnostics/typos.asm) es un archivo hecho de
errores:

```asm
; typos.asm: cinco errores comunes, uno por línea (este archivo está hecho para fallar)
_main:
    mov   R0, 5
    mov   R1, R16
    jmp   _nowhere
    mov   R2, R0, R1
main2:
    iadd  R0 1
    mov   R3, 0777
    hlt
```

```sh
$ v32as typos.asm; echo "exit status $?"
typos.asm:4:15: error: unknown identifier 'R16'
typos.asm:6:17: error: syntax error, unexpected "','", expecting end of line
typos.asm:7:1: error: label 'main2' must start with an underscore
typos.asm:8:14: error: syntax error, unexpected number, expecting "','"
typos.asm:9:15: warning: '0777' is octal here, but the official assembler reads it as decimal (use --standard for that, or drop the leading zero)
typos.asm:5:5: error: undefined label '_nowhere'
exit status 1
```

Léelo desde arriba. La línea 4 usa un registro que no existe (`R0` a `R15`; `CR`, `SR`, `DR`, `BP`
y `SP` son los nombres de `R11` a `R15`). La línea 6 tiene tres operandos, y la queja del analizador
se refiere a *lo primero que no puede usar*: la segunda coma. La línea 7 define una etiqueta sin el
guion bajo inicial que necesita toda etiqueta. En la línea 8 falta la coma. El literal octal de la
línea 9 es solo un aviso, pero consulta [la trampa del octal](16-advanced-features.es.md#compatibilidad-estricta---standard):
se ensambla como 511, no como 777.

El último error aparece fuera del orden de las líneas. Un salto a una etiqueta se resuelve cuando se
ha leído el archivo entero, ya que la etiqueta podría definirse más abajo; por eso `undefined label`
se notifica al final, con la línea del *uso*. Corrige primero los errores de sintaxis; un `undefined
label` es a menudo consecuencia de una etiqueta que fue rechazada ("must start with an
underscore").

### Macros e inclusiones: las notas

Un error dentro de una macro se notifica donde la *invocaste* (las líneas propias de la macro no son
lo que escribiste en esa línea), seguido de una `note` que dice de qué macro se trata y dónde está
definida. [`macros.asm`](examples/ch15-debugging/diagnostics/macros.asm) incluye
[`shapes.inc`](examples/ch15-debugging/diagnostics/shapes.inc), que define `PLOT` (dos argumentos)
y un `SWAP` que comprueba que su primer operando es un registro:

```asm
; macros.asm: errores dentro de macros y archivos incluidos (hecho para fallar)  ; v32ref: expect-fail
%include "shapes.inc"
_main:
    PLOT  10
    SWAP  5, R1
    PLOT  10, 20
    hlt
```

```sh
$ v32as macros.asm
macros.asm:4: error: macro 'PLOT' takes 2 arguments, but 1 given
macros.asm:5: error: SWAP: the first operand must be a register
macros.asm:5: note: in expansion of macro 'SWAP' (defined at shapes.inc:10)
```

El segundo error es el propio `%error` de la macro; la nota la nombra y da `shapes.inc:10`, la línea
del `%macro`. (El comentario `v32ref: expect-fail` de la primera línea de estos archivos de
demostración solo le dice al `make examples` de este repositorio que el archivo está hecho para
fallar). Los errores que encuentra el *preprocesador* llegan antes del ensamblado: no se ensambla
nada hasta que se corrigen. Sin embargo, las notas no son exclusivas del preprocesador: desde
`20261128-dev`, un error que solo puede ver el ensamblador (un registro que no existe, una coma que
falta, una etiqueta no definida) lleva las mismas notas cuando procede de la expansión de una macro,
de una inclusión o de una iteración de `%rep`.
[`inmacro.asm`](examples/ch15-debugging/diagnostics/inmacro.asm) llama a `BADREG`, una macro de
`shapes.inc` que se expande a `mov R1, R16`:

```sh
$ v32as inmacro.asm
inmacro.asm:4: error: unknown identifier 'R16'
inmacro.asm:4: note: in expansion of macro 'BADREG' (defined at shapes.inc:23)
```

y un problema en el código propio de un archivo incluido se notifica con el nombre y la línea de ese
archivo, seguido del lugar que lo incluyó:

```sh
$ v32as included.asm
broken.inc:3:21: error: syntax error, unexpected end of line, expecting "']'"
included.asm:2: note: included from here
```

Las notas forman una cadena cuando el problema está anidado: una inclusión dentro de otra, una macro
usada dentro de un `%rep`. Este es el preprocesador fallando dentro de una inclusión y de un `%rep`.
[`levels.inc`](examples/ch15-debugging/diagnostics/levels.inc) exige un ajuste `-DLEVEL=n` y avisa
dentro de un bucle `%rep`:

```sh
$ v32as levels.asm
levels.inc:3:3: error: levels.inc needs -DLEVEL=n (1 to 3)
levels.asm:2: note: included from here
levels.inc:6: error: unknown name 'LEVEL' in expression
levels.inc:9: note: in %rep, iteration 1
levels.asm:2: note: included from here
$ v32as -DLEVEL=2 levels.asm -o /dev/null
levels.inc:7: warning: this iteration is past the level
levels.inc:9: note: in %rep, iteration 2
levels.asm:2: note: included from here
levels.inc:7: warning: this iteration is past the level
levels.inc:9: note: in %rep, iteration 3
levels.asm:2: note: included from here
levels.inc:7: warning: this iteration is past the level
levels.inc:9: note: in %rep, iteration 4
levels.asm:2: note: included from here
```

`note: included from here` recorre hacia fuera los `%include`, `note: in %rep, iteration N` indica
qué pasada de un bucle y `note: in expansion of macro` indica qué macro. Juntas responden a "desde
cuál de los muchos sitios se llegó a esa línea".

> [!TIP]
> Si una macro se comporta mal y el mensaje no basta, no te quedes mirando la macro. Mira en qué se
> expandió: `v32as -E -P file.asm` (más abajo).

### Avisos que conviene mantener activados

No silencies los avisos con `-w` mientras desarrollas. Los que te encontrarás: el literal octal de
arriba; `IR`/`IV` modificados en modo cartucho (capítulo 16); un `%define` que cambia el valor de un
nombre existente (`-Wredefine`, activado por defecto, porque dos archivos que no coinciden sobre una
constante son un fallo); un nombre de `-D` que un `%define` del código fuente sobrescribe; un
`extern` que nada usa; un archivo de `%texture` que no se encuentra. Cada uno es barato de corregir y
caro de descubrir más tarde.

## Lo que ve el ensamblador: listados y el preprocesador

### `-T`: el listado

`-T` (`--text`) imprime la codificación de cada instrucción en lugar de escribir un VBIN. Dale una
base (`-c` para un cartucho) para ver direcciones. Un operando que es una etiqueta se muestra por su
nombre, ya que el listado se produce a medida que se lee el código fuente:

```sh
$ v32as -T -c sum.asm | head -16
OFFSET:      0x20000000
instruction: 0x4E000000
immediate:   0x0000000A
-----------------------
OFFSET:      0x20000002
instruction: 0x0E000000
immediate:   _sum_to
-----------------------
OFFSET:      0x20000004
instruction: 0x4E014000
immediate:   0x00000000
-----------------------
OFFSET:      0x20000006
instruction: 0x4E000000
immediate:   0xFF400000
-----------------------
```

Cada instrucción ocupa una o dos palabras: la palabra de instrucción y, si el operando es un inmediato
(un número, una etiqueta, un número de puerto), la palabra del inmediato. Así es como compruebas una
suposición del tipo "¿esta instrucción ocupa una palabra o dos?" (capítulo 4), o en qué se convirtió
realmente `mov IV, R1` (capítulo 16). `-v` va más allá e imprime en STDERR los campos de bits
decodificados de cada instrucción; `-n` es `-T` sin direcciones.

### `-E -P`: el código fuente después del preprocesador

Todo lo que enseña el capítulo 6 (`%define`, macros, `%rep`, `%if`) ha desaparecido cuando se
ensamblan las instrucciones. `-E` imprime el código fuente preprocesado con marcadores `# LINE "FILE"`
que dicen de dónde viene cada fragmento; `-P` omite los marcadores. En `sum.asm`, `CLEAR
COLOR_DARKBLUE` es una macro y `VAR_RESULT` un `%define`; esto es lo que recibe el ensamblador (aquí
`grep` ha quitado las líneas de comentario y las líneas en blanco):

```sh
$ v32as -E -P sum.asm | grep -v '^ *;' | grep -v '^$' | sed -n 1,16p
_main:
    mov   R0, 10
    call  _sum_to               ; R0 = 1 + 2 + ... + LIMIT
    mov   [0x00], R0
_show:
    mov   R0, 0xFF400000
    out   GPU_ClearColor, R0
    out   GPU_Command, GPUCommand_ClearScreen
    mov   R0, 20
    mov   R1, 20
    mov   R2, _text_sum
    call  _print_string
    mov   R2, [0x00]
    call  _print_int
    wait
    jmp   _show
```

`mov [0x00], R0` es la línea `mov [VAR_RESULT], R0`; la macro `CLEAR` se convirtió en `mov R0,
0xFF400000` y dos instrucciones `out`. Usa `-E -P` cuando una macro hace algo que no esperabas,
cuando un `%if` toma la rama equivocada (la rama no tomada simplemente no aparece) y cuando un `%rep`
no se repite tantas veces como pretendías. También es lo que recibe el optimizador (capítulo 16).

## El modo interactivo

`v32as -i` es un bucle de lectura, evaluación e impresión: cada línea que escribes se ensambla al
momento y se imprime su codificación. Es la forma más rápida de responder a "¿cómo se escribe
esto?" o "¿en qué se codifica esto?" sin crear un archivo. Es **interactivo**: lee de una terminal,
con edición de línea e historial cuando v32as se compiló con readline. La sesión de abajo se capturó
alimentando las mismas líneas desde un here-document, así que las líneas que habrías escrito
aparecen repetidas tras cada indicador:

```sh
$ v32as -i <<'EOF'
mov R0, 5
_x: iadd R0, 1
jmp _x
mov R1, R16
mov R2, [R1+2]
.labels
.dump
.quit
EOF
v32as 20270101-release interactive mode: .help for commands, Ctrl-D to quit
v32as> mov R0, 5
instruction: 0x4E000000
immediate:   0x00000005
-----------------------
v32as> _x: iadd R0, 1
label:       _x = 0x00000002
instruction: 0x9A000000
immediate:   0x00000001
-----------------------
v32as> jmp _x
instruction: 0x0A000000
immediate:   0x00000002
-----------------------
v32as> mov R1, R16
<stdin>:4:9: error: unknown identifier 'R16'
v32as> mov R2, [R1+2]
instruction: 0x4E430000
immediate:   0x00000002
-----------------------
v32as> .labels
0x00000002  _x
v32as> .dump
0x00000000  0x4E000000
0x00000001  0x00000005
0x00000002  0x9A000000
0x00000003  0x00000001
0x00000004  0x0A000000
0x00000005  0x00000002
0x00000006  0x4E430000
0x00000007  0x00000002
v32as> .quit
```

Un error se notifica y la sesión continúa. `.labels` lista lo que está definido, `.dump` cada palabra
ensamblada hasta el momento, `.reset` empieza de nuevo, `.help` lista los comandos, y un bloque
`%macro` o `%if` continúa en las líneas siguientes (indicador `...>`). Las direcciones empiezan en 0;
con `-c` el indicador muestra la dirección actual:

```sh
$ v32as -i -c <<'EOF'
mov R0, 1
out GPU_Command, GPUCommand_ClearScreen
.quit
EOF
v32as 20270101-release interactive mode: .help for commands, Ctrl-D to quit
[0x20000000] > mov R0, 1
OFFSET:      0x20000000
instruction: 0x4E000000
immediate:   0x00000001
-----------------------
[0x20000002] > out GPU_Command, GPUCommand_ClearScreen
OFFSET:      0x20000002
instruction: 0x62000200
immediate:   0x00000010
-----------------------
[0x20000004] > .quit
```

El modo interactivo no acepta archivos de entrada ni ninguna de las opciones que escriben archivos.

## Archivos de depuración: -g

`-g` hace que v32as escriba, junto al VBIN, los archivos que necesita un depurador. Con el script de
compilación (capítulo 5) la ejecución es `v32as -g --build-scripts -o obj/sum.vbin sum.asm`; el
script recuerda `-g`, así que cada `./Make.sh` posterior escribe también los archivos de
depuración:

```sh
$ v32as -g --build-scripts -o obj/sum.vbin sum.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ ls obj
sum.vbin
sum.vbin.debug
sum.vbin.sym
sum.xml
sumOpt.asm
sumOpt.vbin
sumOpt.vbin.debug
sumOpt.vbin.sym
sumOpt.xml
sumPre.asm
```

`obj/sum.vbin.debug` tiene una línea por instrucción: `address,file,line[,label]`. La dirección es la
dirección de palabra que ve la CPU; la línea es la línea **que tú escribiste** (las instrucciones de
una macro se atribuyen a la línea que la invocó; las de un archivo incluido, a sus propias líneas):

```sh
$ head -n 8 obj/sum.vbin.debug
0x20000000,sum.asm,13,_main
0x20000002,sum.asm,14
0x20000004,sum.asm,15
0x20000006,sum.asm,17,_show
0x20000008,sum.asm,17
0x20000009,sum.asm,17
0x2000000B,sum.asm,18
0x2000000D,sum.asm,19
```

`obj/sum.vbin.sym` lista los símbolos con sus direcciones finales, en el formato que usan las
herramientas de C: `F` para una etiqueta seguida de código, `R` para una seguida de datos, y después
la dirección, su longitud en palabras y dónde está definida:

```sh
$ head -n 8 obj/sum.vbin.sym
# v32as symbols v1: kind,name,address,words,cfile,cline
F,_main,0x20000000,6,sum.asm,13
F,_show,0x20000006,20,sum.asm,17
F,_sum_to,0x2000001A,6,sum.asm,29
F,_sum_loop,0x20000020,13,sum.asm,34
F,_print_string,0x20000034,6,../lib/text.asm,19
F,_print_string_loop,0x2000003A,13,../lib/text.asm,25
F,_print_string_done,0x20000047,3,../lib/text.asm,34
```

(El archivo `.sym` tiene una línea por cada etiqueta de nivel superior, incluidas las etiquetas de
bucle que en realidad son partes de una rutina: `_sum_loop` aparece como una `F` de 13 palabras. Te
dice dónde están las cosas, no qué es una función. Una `.label` local al archivo no tiene ninguna fila, tampoco en un programa enlazado desde `20261128-dev`; `--symbols-all` las lista como `function.local`). Un archivo `.vars` con variables locales solo se escribe cuando el código
fuente tiene líneas `;@var`, que escriben los compiladores y tú no. No te molestes con `-g vbin` ni
con `-g v32` para v32sim; lo que lee es `-g` a secas.

> [!NOTE]
> Las variables en RAM creadas con `%define VAR_X 0x00` son *números*, no etiquetas, así que no
> están en ninguno de los dos archivos. v32sim puede darles nombre si se lo indicas (el comando
> `label`, más abajo), o si las escribes como `%define global_NAME 0x00`, la forma que usa el
> compilador de C; v32sim también lee esas.

## Depurar con v32sim

[v32sim](https://github.com/wedge1020/v32sim) es un simulador en modo texto de toda la consola que
también hace de depurador. No tiene ventana ni reproduce sonido, pero modela la CPU, el presupuesto
de píxeles de la GPU, los temporizadores y los mandos con suficiente fidelidad como para probar un
cartucho, y puede ejecutarse desatendido desde un script. Sin `-r` se detiene en la primera
instrucción y te ofrece un indicador `v32sim>`.

### Arrancarlo

v32sim necesita una BIOS (`-B`) y un cartucho `.v32`. Encuentra los archivos de depuración por sí
solo: junto al cartucho, en su `obj/` y en `../obj/`, y en el directorio actual, y por eso la
estructura de compilación del capítulo 5 (`bin/` y `obj/`) funciona sin más. Compila el programa de
este capítulo con información de depuración y arráncalo mostrando el código fuente en cada parada
(`--source`):

```sh
$ v32sim -B $BIOS --fast --source bin/sum.v32 < sessions/tour.cmd 2>&1 | sed -n 1,5p
Vircon32 Simulator / Debugger  (v32sim 20270101-release)
=======================================
[ OFFSET ] [HEXVALUES] [OPC] [DST]
[10000004] 0E 00 00 00 CALL  0x10000009
[10000005] 10 00 00 09
```

El contador de programa empieza en la BIOS, en `0x10000004`: la BIOS se ejecuta primero, muestra su
logotipo durante unos 250 fotogramas y luego llama al cartucho. Por eso casi siempre pondrás un punto
de ruptura y harás `continue`, o pasarás `--fast` para que el logotipo no tarde cuatro segundos.

La sesión de [`sessions/tour.cmd`](examples/ch15-debugging/sessions/tour.cmd) es un script en la
entrada estándar; aquí está, con su salida:

```sh
$ cat sessions/tour.cmd
# a first tour: a label, a source line, stepping, registers and memory
label 0x00000000 result
label 0x00000001 count
break _sum_to
break sum.asm:35
continue
print/d R0
continue
print/d R1
print/d R2
x/d result 2
tbreak _show
unbreak 1
continue
print/d result
quit
$ v32sim -B $BIOS --fast --source bin/sum.v32 < sessions/tour.cmd 2>&1 | sed -n '/v32sim> continue/,$p' | grep -v '^\[[0-9A-F]\{8\}\] ' | head -40
v32sim> continue
[breakpoint] triggered on 0x2000001A (sum.asm:29 in _sum_to)
  ASM sum.asm:29:     push  R2
v32sim> print/d R0
R0/d: 10
  ASM sum.asm:29:     push  R2
v32sim> continue
[breakpoint] triggered on 0x20000021 (sum.asm:35 in _sum_loop)
  ASM sum.asm:35:     mov   [VAR_COUNT], R2
v32sim> print/d R1
R1/d: 1
  ASM sum.asm:35:     mov   [VAR_COUNT], R2
v32sim> print/d R2
R2/d: 1
  ASM sum.asm:35:     mov   [VAR_COUNT], R2
v32sim> x/d result 2
result(0x00000000)/d: 0
0x00000001/d: 0
  ASM sum.asm:35:     mov   [VAR_COUNT], R2
v32sim> tbreak _show
  ASM sum.asm:35:     mov   [VAR_COUNT], R2
v32sim> unbreak 1
  ASM sum.asm:35:     mov   [VAR_COUNT], R2
v32sim> continue
[tbreak] triggered on 0x20000006 (sum.asm:17 in _show)
  ASM sum.asm:17:     CLEAR COLOR_DARKBLUE
v32sim> print/d result
result(0x00000000)/d: 55
  ASM sum.asm:17:     CLEAR COLOR_DARKBLUE
v32sim> quit
------------------------------------
IP: 0x20000006
IR: 0x4E000000
IV: 0xFF400000
------------------------------------
SYSTEM HALTED
```

(Las líneas de instrucción `[20000021] 4E 05 40 00 MOV ...`, que v32sim imprime después de cada
comando, se han filtrado aquí; muestran la dirección, las palabras de máquina y la instrucción
decodificada).

Léelo como una historia. `label` puso nombre a dos palabras de la RAM. El primer `continue` se detuvo
en `_sum_to` con el argumento `R0 = 10`; el segundo, en la línea 35, dentro del bucle, en la primera
pasada (`R1`, el total acumulado, vale 1, y también el contador `R2`), cuando todavía no se ha
guardado nada. `tbreak _show` puso un punto de ruptura de un solo uso en el código de visualización y
`unbreak 1` quitó el punto de ruptura de la línea 35 (el segundo de la lista), así que el último
`continue` ejecutó el bucle entero y se detuvo en `_show`, donde `result` vale 55. Fíjate en que un
punto de ruptura se detiene *antes* de que se ejecute su instrucción: en la línea 35 todavía no se ha
producido el almacenamiento en `VAR_COUNT`.

### Los comandos que vas a usar

| Comando | Qué hace |
|---|---|
| `break LABEL`, `break FILE:LINE`, `break 0xADDR` | se detiene **antes** de que se ejecute esa instrucción. Una línea sin código pasa a la siguiente que tenga, y lo indica |
| `tbreak ...`, `unbreak N`, `break` | un punto de ruptura de un solo uso; quitar el punto de ruptura número N; listarlos |
| `continue` | ejecuta hasta un punto de ruptura, un punto de vigilancia, un error o `HLT` |
| `step`, `next` | una instrucción; `next` ejecuta un `call` hasta su retorno |
| `run N` | ejecuta durante N fotogramas (un punto de ruptura lo detiene antes) |
| `finish` | ejecuta hasta que la función actual retorna (necesita marcos de `BP`: ver más abajo) |
| `print/fmt X`, `x/fmt X [COUNT]` | muestra un registro, un puerto, una palabra, una etiqueta; `x` muestra COUNT palabras. Formatos: `/d` con signo, `/u`, `/x` `/X` hexadecimal, `/b`, `/o`, `/f` flotante, `/s` cadena, `/D` decodificar como instrucción |
| `display/fmt X` | vuelve a mostrar X en cada parada |
| `watch LOC OP VALUE` | se detiene en el momento en que una condición *pasa a ser* verdadera (registros, puertos, palabras de RAM); `watch/d` compara con signo |
| `label 0xADDR NAME` | da un nombre a una dirección (una variable en RAM, por ejemplo) |
| `set R1=5`, `set 0x00000010=7` | cambia un registro o una palabra |
| `asm [@ADDR] INSTR` | ensambla una instrucción y la parchea en su sitio (o `-x`: la ejecuta una vez) |
| `screenshot [FILE]` | guarda la pantalla como PNG |
| `list`, `bt`, `frame`, `up`, `down` | código fuente y pila de llamadas |
| `quit [N]` | sale, con código de salida N |

Algunos de ellos tienen reglas que debes conocer.

**Direcciones.** Un número de hasta tres dígitos hexadecimales es un número de *puerto* de E/S; uno
más largo es una dirección de memoria. Así que `print 0x1` es el puerto 1, `TIM_CurrentTime`, no la
palabra 1 de la RAM. Escribe `0x00000001`, `ram:0x1` o dale a la palabra un `label`:

```sh
$ printf 'label 0x00000001 count\nbreak _show\ncontinue\nprint/d 0x1\nprint/d ram:0x1\nprint/d count\nquit\n' | v32sim -B $BIOS --fast -q --fixed-clock bin/sum.v32 2>&1
[breakpoint] triggered on 0x20000006 (sum.asm:17 in _show)
0x001/d: 4 (TIM_CurrentTime)
0x00000001/d: 10
count(0x00000001)/d: 10
```

(`-q` es el modo por lotes, descrito más abajo. El primer valor es el reloj de la consola
*simulada*, y por eso no es 10; `--fixed-clock` hace que sea repetible).

**Los puntos de vigilancia** se disparan por flanco y se comprueban después de cada instrucción.
Son la respuesta a "¿quién cambia esto?". [`sessions/watch.cmd`](examples/ch15-debugging/sessions/watch.cmd)
se detiene en el momento en que la palabra de la dirección 1 pasa a valer 5, y muestra la
instrucción que sigue al almacenamiento:

```sh
$ cat sessions/watch.cmd
# a watchpoint: stop the moment the word at address 1 (VAR_COUNT) becomes 5
break _main
continue
watch 0x00000001 = 5
continue
print/d R1
print/d ram:0x1
quit
$ v32sim -B $BIOS --fast -q --source bin/sum.v32 < sessions/watch.cmd 2>&1
[breakpoint] triggered on 0x20000000 (sum.asm:13 in _main)
Watchpoint set: [0x00000001] == 0x00000005
[wpoint] triggered: [0x00000001] == 0x00000005 (current: 0x00000005 vs 0x00000005)
R1/d: 15
0x00000001/d: 5
```

**Decodificación.** `x/D _sum_loop 6` muestra seis instrucciones a partir de una etiqueta, tal como
v32sim entiende las palabras de máquina; `print/D R2` decodifica la palabra de instrucción que tienes
en un registro (un error de CPU deja la instrucción que falla en `R2`, como se muestra
[más abajo](#errores-de-cpu)):

```sh
$ printf 'x/D _sum_loop 6\nquit\n' | v32sim -B $BIOS --fast -q bin/sum.v32 2>&1
0x20000020/D: IADD R1, R2
0x20000021/D: MOV [0x00000001], R2
0x20000023/D: IADD R2, 0x00000001
0x20000025/D: MOV R3, R2
0x20000026/D: ILE R3, R0
0x20000027/D: JT R3, _sum_loop
```

### Avanzar paso a paso por el código fuente y pilas de llamadas

`--source` muestra la línea de código fuente en cada parada. `-L src` (o `set mode = src`) hace que
`step` y `next` avancen por línea de código fuente en lugar de por instrucción, que es lo que
quieres cuando una línea de código son varias instrucciones, como una macro. Para ensamblador
puro, el modo por instrucción suele ser más claro.

`bt`, `up`, `down` y `finish` siguen la cadena de marcos de `BP`, así que son útiles cuando tus
rutinas empiezan con `push BP` / `mov BP, SP` como el código compilado
([la convención de llamada](../asmref.es.md#convención-de-llamada)), y solo aproximados cuando no lo
hacen, como en `sum.asm`, donde la cadena no existe. En el capítulo 16, C y ensamblador comparten
marcos y `bt` muestra ambos lenguajes en una misma pila.

### Modo por lotes: scripts y pruebas

Una sesión de depuración es una buena forma de encontrar un error y una mala forma de *conservar*
lo aprendido. Los mismos comandos, pasados por la entrada estándar, forman un script. `-q`
(`--batch`) produce una salida que un script puede usar: sin prompt ni eco, sin línea de
instrucción tras cada parada, sin resumen de registros; lo que imprimen `print` y compañía va a
stdout, mientras que los avisos ("`[breakpoint] triggered ...`") van a stderr. El fin de la
entrada termina la ejecución.

```sh
$ printf 'break _sum_to\ncontinue\nprint/d R0\nquit\n' | v32sim -B $BIOS --fast -q bin/sum.v32
[breakpoint] triggered on 0x2000001A (sum.asm:29 in _sum_to)
R0/d: 10
$ printf 'break _sum_to\ncontinue\nprint/d R0\nquit\n' | v32sim -B $BIOS --fast -q bin/sum.v32 2>/dev/null
R0/d: 10
```

`expect` convierte un `print` en una comprobación: no dice nada cuando se cumple y, cuando no, termina
la ejecución con código de salida 1. Eso es lo que necesita una prueba:

```sh
$ printf 'break _show\ncontinue\nexpect ram:0x0 == 55\nquit\n' | v32sim -B $BIOS --fast -q bin/sum.v32; echo "exit status $?"
[breakpoint] triggered on 0x20000006 (sum.asm:17 in _show)
exit status 0
$ printf 'break _show\ncontinue\nexpect ram:0x0 == 56\nquit\n' | v32sim -B $BIOS --fast -q bin/sum.v32; echo "exit status $?"
[breakpoint] triggered on 0x20000006 (sum.asm:17 in _show)
[expect] FAILED: [0x00000000] == 0x00000038 (the two sides are 0x00000037 and 0x00000038)
exit status 1
```

`-b LABEL` en la línea de comandos pone un punto de ruptura antes del primer prompt. `-C FILE` lee
un archivo de comandos en lugar de la entrada estándar; con la `20261128-dev` de v32sim ejecuta
`continue` y `run N` igual que lo hace un script por la entrada estándar (las versiones anteriores
volvían a ejecutar el archivo entero desde el principio en el primer `continue`, así que los
comandos posteriores había que pasarlos por una tubería). Con `show.cmd` conteniendo `break _show`,
`continue`, `print/d ram:0x0` y `quit`:

```sh
$ v32sim -B $BIOS --fast -q -C show.cmd bin/sum.v32 </dev/null
[breakpoint] triggered on 0x20000006 (sum.asm:17 in _show)
0x00000000/d: 55
```

`-x` (`--exit-status`) hace que el código de salida indique cómo terminó una ejecución: 0 el programa
ejecutó `HLT`, 2 se alcanzó el límite de fotogramas `--max-frames`, 3 un error de CPU (la ejecución
se detiene ahí en lugar de entrar en el manejador de la BIOS), 1 una comprobación fallida. Con `-r`
(ejecutar, sin prompt) esto es una ejecución completa sin interfaz:

```sh
$ v32sim -B $BIOS --fast -q -r -x --max-frames=300 --dump=2@0 bin/sum.v32 </dev/null; echo "exit status $?"
55
10
exit status 2
```

`--dump=N@ADDR` imprime N palabras de RAM como enteros con signo al terminar la ejecución: aquí las
dos variables, la suma (55) y el último número sumado (10). `--seed` y `--fixed-clock` hacen que las
ejecuciones sean reproducibles.

### Mirar la pantalla

`--screenshot-at=FRAMES` guarda la pantalla tras esos fotogramas *del cartucho* (el fotograma 0 es
el primer fotograma del cartucho; el logotipo de la BIOS no cuenta, pero `--max-frames` sí lo
cuenta, así que da suficientes), y `--screenshot-file=PATTERN` les pone nombre (`%d` es el
fotograma). `--input='Start@60-62,Up@100-140'` mantiene pulsados botones del mando durante los
fotogramas indicados (`--input2` para el segundo mando); así es como una prueba pulsa botones. En
una sesión, `screenshot FILE` toma una imagen en la parada actual. El renderizador modela la GPU de
la consola, incluido su presupuesto de píxeles, así que la imagen muestra lo que mostraría la
máquina real.

```sh
$ v32sim -B $BIOS --fast -q -r -x --max-frames=300 --screenshot-at=30 --screenshot-file=obj/sum-%d.png bin/sum.v32 </dev/null
[screenshot] frame 30: wrote obj/sum-30.png
```

Dos ayudas para juzgar posiciones: `--screengrid=40x40` superpone una cuadrícula con etiquetas a las
capturas (`--noextra` la vuelve a quitar), y `--highlight=T:R` recuadra cada dibujo de la región R
de la textura T (`bios:R` para la textura de la BIOS).

### ¿Ha llegado hasta ahí? `--expect-reach`

`--expect-reach LABEL[,LABEL...]` indica qué código debe alcanzar una ejecución. Si la CPU llega a
una de las etiquetas, v32sim imprime `EXPECT REACHED`, se detiene y sale con 0; si la ejecución
termina de cualquier otra forma, imprime `EXPECT MISSED` y sale con 1. No necesita prompt, así que es
una prueba de una línea, y es lo primero que hay que probar con un programa que "no hace nada":

```sh
$ v32sim -B $BIOS --fast -q -r -x --max-frames=300 --expect-reach _show bin/sum.v32 </dev/null; echo "exit status $?"
EXPECT REACHED _show frame=251 ip=0x20000006
exit status 0
```

### ¿Cuánto pesa un fotograma? `--frame-stats`

`--frame-stats=FILE` escribe una fila CSV por fotograma (ciclos usados frente a los 250.000 de un
fotograma, píxeles de GPU frente al presupuesto, y si el fotograma terminó con `wait` (`w`) o por
agotar el presupuesto (`b`)) e imprime un resumen en stderr. `--frame-stats-skip=N` deja fuera del
resumen los N primeros fotogramas, el logotipo de la BIOS; `--frame-stats-top=0` oculta la lista de
regiones. Así es como respondes con un número a "¿esto va demasiado lento?" (el capítulo 7 explica
el presupuesto). Para `sum.asm`:

```sh
$ v32sim -B $BIOS --fast -q -r -x --max-frames=400 --frame-stats=obj/sum.csv --frame-stats-skip=260 --frame-stats-top=0 bin/sum.v32 </dev/null 2>&1 | grep 'frame-stats\] \(cpu\|gpu\):\|cpu.cycles\|gpu.pixels'
[frame-stats] cpu: mean 0.05%  p95 0.05%  max 0.05%  frames at 100%: 0
[frame-stats] gpu: mean 5.63%  p95 5.63%  max 5.63%  frames at 100%: 0
[frame-stats] cpu.cycles              113.00     113     113     113     113        15820
[frame-stats] gpu.pixels           116800.00  116800  116800  116800  116800     16352000
```

`--profile-top=N` (con `--profile-by=function`) lista dónde gastó la CPU sus instrucciones, lo que
encuentra el bucle en el que se ha quedado atascado un programa; hay un ejemplo en
[Errores habituales](#errores-habituales).

### `-e`: detenerse antes de un error

Con `-e` (`--errorcheck`), v32sim comprueba cada instrucción antes de ejecutarla y marca las que la
CPU va a rechazar, mientras avanzas paso a paso. Avanza hasta el `mov` que falla en el ejemplo de la
sección siguiente y la línea dice lo que está a punto de salir mal, en la propia instrucción y no en
la pantalla de la BIOS:

```sh
$ v32as -g -DERR=1 --build-scripts -o obj/cpu-errors.vbin cpu-errors.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ printf 'break _main\ncontinue\nstep\nstep\nstep\nstep\nstep\nstep\nstep\nquit\n' | v32sim -B $BIOS --fast -e --source bin/cpu-errors.v32 2>&1 | grep -A1 'cpu-errors.asm:21'
  ASM cpu-errors.asm:21:     mov   [_main], R1               ; 1 InvalidMemoryWrite: the cartridge is read-only
[2000000B] 4E 03 40 00 MOV   [0x20000000],    R1 [!]MEMORY WRITE[!]
```

## Errores de CPU

La CPU puede rechazar una instrucción de once maneras (la [tabla completa](../asmref.es.md#códigos-de-error-de-la-cpu)
las enumera). No es una excepción que puedas capturar: la CPU guarda el error en registros y salta a
la primera palabra de la BIOS, el **vector de error**, que dibuja una pantalla y detiene la máquina.

| Código | Nombre | Lo provoca | Ejemplo en `cpu-errors.asm` |
|---|---|---|---|
| 0 | InvalidMemoryRead | leer fuera de la RAM, la BIOS, el cartucho o la tarjeta | `mov R2, [R1]` con `R1 = 0x400000` |
| 1 | InvalidMemoryWrite | escribir fuera de la RAM o la tarjeta: **el cartucho y la BIOS son de solo lectura** | `mov [_main], R1` |
| 2 | InvalidPortRead | `in` desde un puerto de solo escritura | `in R1, GPU_Command` |
| 3 | InvalidPortWrite | `out` a un puerto de solo lectura | `out GPU_RemainingPixels, R1` |
| 4 | StackOverflow | `push`/`call` sin pila disponible (por debajo de la dirección 0 de la RAM) | una rutina que se llama a sí misma |
| 5 | StackUnderflow | `pop`/`ret` más allá del final de la RAM | `ret` con la pila vacía |
| 6 | DivisionError | `idiv`, `imod`, `fdiv`, `fmod` entre cero | `idiv R1, R2`, `R2 = 0` |
| 7 | ArcCosineError | `acos` fuera de -1.0 a 1.0 | `acos` de 2.0 |
| 8 | ArcTangent2Error | `atan2` de 0 y 0 | |
| 9 | LogarithmError | `log` de cero o de un número negativo | |
| 10 | PowerError | `pow` de una base negativa elevada a un exponente fraccionario | |

Ten en cuenta que **la división en coma flotante entre cero también es un error, no infinito**, y que
un salto a una dirección que no es código tiene éxito: el error llega en la siguiente lectura de
instrucción, un paso después de la causa.

[`cpu-errors.asm`](examples/ch15-debugging/cpu-errors.asm) provoca cualquiera de ellos: `-DERR=n`
elige uno con `%if`. Primero borra la pantalla a azul y pone valores reconocibles en `R5` y `R6`, para
que puedas saber que el programa arrancó y que los registros de abajo son obra de la CPU. Compila el
error 6:

```sh
$ v32as -g -DERR=6 --build-scripts -o obj/cpu-errors.vbin cpu-errors.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
```

### Lo que deja la CPU

Ejecútalo sin interfaz con `-x` y la ejecución se detiene en el error en lugar de entrar en la BIOS:

```sh
$ v32sim -B $BIOS --fast -r -x --max-frames=300 bin/cpu-errors.v32 </dev/null; echo "exit status $?"
[v32sim] system error 6 at IP=0x2000000D
------------------------------------
IP: 0x2000000D
IR: 0xA4240000
IV: 0x00000000
------------------------------------
SYSTEM HALTED
exit status 3
```

Sin `-x`, en una sesión, v32sim se detiene al principio del manejador de errores de la BIOS, con el
informe de la CPU en `R0` a `R3`: el código de error, la dirección *posterior* a la instrucción que
falla (incluida su palabra de inmediato), la palabra de la instrucción que falla y su inmediato.
[`sessions/error-screen.cmd`](examples/ch15-debugging/sessions/error-screen.cmd) los lee, deja que
el manejador dibuje y toma una captura:

```sh
$ cat sessions/error-screen.cmd
# a CPU error stops v32sim at the start of the BIOS error handler: read what the CPU left in R0-R3
continue
print R0
print R1
print R2
print R3
print/D R2
# the handler is CALL (2 words), WAIT, HLT: stop at the WAIT, when its screen is drawn
break 0x10000002
continue
screenshot obj/error-screen.png
quit
$ v32sim -B $BIOS --fast -q bin/cpu-errors.v32 < sessions/error-screen.cmd
R0: 0x00000006
R1: 0x2000000E
R2: 0xA4240000
R3: 0x00000000
R2/D: IDIV R1, R2
[breakpoint] triggered on 0x10000002
[screenshot] wrote obj/error-screen.png
```

`R0 = 6` es `DivisionError`. `R1 = 0x2000000E` es la dirección posterior al `idiv` (así que la
instrucción está en `0x2000000D`, una palabra: no tiene inmediato); búscala en el listado o con
`break`/`x/D`. `R2` se decodifica como `IDIV R1, R2`, y `R3` es su inmediato, cero en este caso.

![La pantalla de error de la BIOS para una división entre cero](images/ch15-error-division.png)

La pantalla de la BIOS muestra el nombre del error, una frase que lo describe y los mismos tres
números que acabas de leer en los registros: el puntero de instrucción (la dirección posterior a la
instrucción que falla), la palabra de instrucción y el inmediato. Cuando solo tienes la pantalla,
por ejemplo en el informe de un usuario, lo tienes todo: busca `Instruction Pointer - 1` (o - 2
cuando la instrucción tiene inmediato) en tu archivo `.debug` y estarás en la línea culpable:

```sh
$ grep -n '0x2000000D' obj/cpu-errors.vbin.debug
8:0x2000000D,cpu-errors.asm,35
```

La pantalla de error es la misma para todos los errores salvo el texto. Los títulos son:
`INVALID MEMORY READ` (0), `INVALID MEMORY WRITE` (1), `INVALID PORT READ` (2), `INVALID PORT WRITE` (3),
`STACK OVERFLOW` (4), `STACK UNDERFLOW` (5), `DIVISION BY ZERO` (6), `ARC COSINE OUT OF RANGE` (7),
`ARC TANGENT NOT DEFINED` (8), `LOGARITHM OUT OF RANGE` (9) y `POWER HAS NO REAL SOLUTION` (10).

### El mismo programa, todos los errores

Lo que contienen los registros en cada caso, con el mismo programa compilado con cada valor de
`-DERR` (probado con v32sim; el error 5 fija antes `SP`, porque la BIOS deja unas cuantas palabras
suyas en la pila):

| ERR | R0 | R1 (IP posterior) | R2 (instrucción) | R3 (inmediato) |
|---|---|---|---|---|
| 0 | `0x00000000` | `0x2000000C` | `0x4C42C000` | `0x00400000` |
| 1 | `0x00000001` | `0x2000000D` | `0x4E034000` | `0x20000000` |
| 2 | `0x00000002` | `0x2000000A` | `0x5C200200` | `0x00005678` |
| 3 | `0x00000003` | `0x2000000C` | `0x60020201` | `0x00000005` |
| 4 | `0x00000004` | `0x20000010` | `0x0E000000` | `0x2000000E` |
| 5 | `0x00000005` | `0x00000000` | `0x10000000` | `0x003FFFFF` |
| 6 | `0x00000006` | `0x2000000E` | `0xA4240000` | `0x00000000` |
| 7 | `0x00000007` | `0x2000000C` | `0xF0200000` | `0x40000000` |
| 8 | `0x00000008` | `0x2000000E` | `0xF4240000` | `0x00000000` |
| 9 | `0x00000009` | `0x2000000C` | `0xF8200000` | `0x00000000` |
| 10 | `0x0000000A` | `0x2000000E` | `0xFC240000` | `0x3F000000` |

Conviene conocer dos rarezas. En el error 2 el inmediato (`0x5678`) está **obsoleto**: `in` no tiene
inmediato, así que `R3` sigue conteniendo el de la instrucción anterior. Y en el error 4 el inmediato
es la dirección de la rutina que se llamó a sí misma, `_recurse`.

## Errores habituales

La mayoría de los errores en ensamblador son uno de unos pocos. Esta tabla es el mapa; los ejemplos
resueltos de más abajo son aquellos cuya detección no es evidente. Cada uno es un programa de
`examples/ch15-debugging/` que se compila con el error por defecto y corregido con `-DFIXED`, de modo
que la diferencia entre ambos es la corrección.

| Síntoma | Causa probable | Cómo encontrarlo |
|---|---|---|
| Parece que solo se ejecuta la primera iteración de un bucle | una rutina machaca un registro del llamador | `watch/d R1 > 5`; revisa la convención de registros |
| El programa se detiene (o se descontrola) al volver de una llamada | pila desequilibrada: un `ret` que encuentra datos | compara `SP` a la entrada y a la salida; `--warn-halt` |
| Pantalla congelada, sin error, el programa "no hace nada" | un bucle infinito que nunca llega a `wait` | `--expect-reach`, `--profile-top` |
| Animación demasiado rápida, parpadeo, GPU al "100%" | no hay `wait` en el bucle principal | `--frame-stats` muestra fotogramas `b` |
| Un número enorme (`5368709xx`) donde debería haber un valor | una dirección en lugar de su contenido (`mov R0, _tab` frente a `mov R0, [_tab]`) | lee la instrucción con `x/D` |
| Siempre 0 al leer una variable | `mov R0, VAR_X` carga la *dirección* de la variable (0) | igual |
| No se dibuja nada, o el tamaño es incorrecto | un entero escrito en un puerto de coma flotante (escala, ángulo), o un flotante en uno entero | `print/f`, `print/x` del registro |
| Un bucle que nunca acaba, o que acaba enseguida, tras una comparación | `ilt R2, 10` *sustituye* R2 por 0 o 1 | recorre el bucle paso a paso |
| `INVALID MEMORY WRITE` | escribir en una etiqueta de la ROM, o a través de un puntero incorrecto | los registros del error, y luego el listado |
| Un número desviado por un factor | `0777` es octal | el aviso que silenciaste |
| Funciona en el simulador, raro solo en el primer fotograma | se supone que una variable vale 0 al inicio: la RAM no se borra | inicializa en `_main` |

### Una rutina que destruye un registro

[`bug-clobber.asm`](examples/ch15-debugging/bug-clobber.asm) dibuja seis cuadrados en fila con un
bucle cuyo contador está en `R1`. La rutina a la que llama, `_draw_cell`, recibe el número de celda
en `R1` y, unas instrucciones después, usa `R1` como registro auxiliar para la coordenada *y*. El
resultado está a la izquierda de esta imagen, y la versión corregida a su derecha:

![Izquierda: solo un cuadrado. Derecha: seis](images/ch15-bug-symptoms.png)

(La figura recoge también los errores de coma flotante y de direcciones de más abajo; cada pareja es
"con error, luego corregido"). Como el contador del bucle pasa a valer 150, `iadd R1, 1` lo deja en
151, `151 < 6` es falso y el bucle termina sin hacer ruido tras la primera pasada: nada se cuelga.
En una sesión, cuenta las pasadas. La etiqueta del bucle se alcanza una vez por celda, así que `R1`
debería valer 0, 1, 2, ..., pero el segundo `continue` nunca se detiene en ella:

```sh
$ v32as -g --build-scripts -o obj/bug-clobber.vbin bug-clobber.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ cat sessions/clobber.cmd
# the loop label is reached once per cell: R1 should count 0, 1, 2 ...
break _cells
continue
print/d R1
run 3
print/d R1
print IP
quit
$ v32sim -B $BIOS --fast -q --source bin/bug-clobber.v32 < sessions/clobber.cmd 2>&1
[breakpoint] triggered on 0x20000007 (bug-clobber.asm:12 in _cells)
R1/d: 0
R1/d: 151
IP: 0x20000011
```

Una herramienta mejor es un punto de vigilancia, que encuentra la instrucción culpable sin saber
dónde mirar: "detente cuando `R1` pase de 5".

```sh
$ cat sessions/clobber-watch.cmd
# let the machine find the culprit: stop the moment R1 jumps above 5
break _main
continue
watch/d R1 > 5
continue
print/d R1
print IP
quit
$ v32sim -B $BIOS --fast -q --source bin/bug-clobber.v32 < sessions/clobber-watch.cmd 2>&1
[breakpoint] triggered on 0x20000000 (bug-clobber.asm:9 in _main)
Watchpoint set: R1 > 0x00000005 [signed]
[wpoint] triggered: R1 > 0x00000005 [signed] (current: 0x00000096 vs 0x00000005)
R1/d: 150
IP: 0x2000001A
```

Se detiene con `R1 = 150` e `IP = 0x2000001A`, justo después de la instrucción `mov R1, 150`
(`x/D 0x20000018 2`, o el archivo `.debug`, te dice qué línea es). La corrección es la convención
del capítulo 4: una rutina conserva todos los registros que no devuelve, así que apila lo que uses y
desapílalo (la rama `-DFIXED` del archivo). Un comentario al principio de la rutina con la lista de
lo que machaca también lo habría evitado.

```sh
$ v32as -g -DFIXED --build-scripts -o obj/bug-clobber.vbin bug-clobber.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ v32sim -B $BIOS --fast -q bin/bug-clobber.v32 < sessions/clobber.cmd 2>&1
[breakpoint] triggered on 0x20000007 (bug-clobber.asm:12 in _cells)
R1/d: 0
[breakpoint] triggered on 0x20000007 (bug-clobber.asm:12 in _cells)
R1/d: 1
IP: 0x20000007
```

Ahora el punto de ruptura se vuelve a alcanzar tras el primer `run`, y `R1` vale 1: el bucle cuenta.
(En la versión con el error, el mismo script ejecutaba tres fotogramas sin volver a detenerse nunca,
y terminaba con el contador a 151 en el bucle de espera).

### Una pila desequilibrada

[`bug-stack.asm`](examples/ch15-debugging/bug-stack.asm): `_find` apila dos registros, y una de sus
dos salidas (la temprana, cuando encuentra el valor) olvida desapilarlos. Entonces `ret` desapila
*el registro guardado* y salta a ese valor. Aquí era 0, una dirección de la RAM cuya primera palabra
es 0, que es el código de operación de `HLT`. El programa simplemente se para: ni siquiera aparece
la pantalla de error.

```sh
$ v32as -g --build-scripts -o obj/bug-stack.vbin bug-stack.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ v32sim -B $BIOS --fast -q -r -x --warn-halt --max-frames=400 bin/bug-stack.v32 </dev/null; echo "exit status $?"
[HLT] the program executed HLT at 0x00000000 after 250 frames: the emulator stops here
exit status 0
```

`--warn-halt` es la pista: el programa ejecutó `HLT` en `0x00000000`, en la RAM, y nadie escribió un
`hlt` ahí. Un `ret` que aterriza en la RAM es la firma de una pila desequilibrada. Para averiguar
dónde, vigila `SP`: debe ser el mismo al principio de `_main` y, tras una llamada, en la instrucción
que la sigue. La sesión se detiene al principio de `_main`, al principio de `_find` y en la salida
temprana:

```sh
$ cat sessions/stack.cmd
# what does SP look like at the start of main, inside the routine and at the way out?
break _main
break _find
break _find_found
continue
print SP
continue
print SP
continue
print SP
# step over "mov R0, R2": the next instruction is the early "ret"
step
print [SP]
step
print IP
quit
$ v32sim -B $BIOS --fast -q --source bin/bug-stack.v32 < sessions/stack.cmd 2>&1
[breakpoint] triggered on 0x20000000 (bug-stack.asm:12 in _main)
R15(SP): 0x003FFFF0
[breakpoint] triggered on 0x20000015 (bug-stack.asm:25 in _find)
R15(SP): 0x003FFFEF
[breakpoint] triggered on 0x2000002B (bug-stack.asm:41 in _find_found)
R15(SP): 0x003FFFED
[R15(SP)>0x003FFFED]: 0x00000000
IP: 0x00000000
```

En `_main`, `SP` vale `0x003FFFF0`. Un `call` apila la dirección de retorno (`0x...EF`) y `_find`
apila dos más (`0x...ED`), así que en la salida temprana aún quedan dos palabras en la pila: la
palabra que va a desapilar `ret` es `0` (el `R3` del llamador), y el siguiente paso aterriza en
`IP = 0x00000000`. La corrección es tener una sola salida, para que todos los caminos ejecuten los
mismos `pop` (la compilación `-DFIXED`). Reglas prácticas: cada `push` necesita su `pop` en *todos*
los caminos; no hagas `ret` desde la mitad de una rutina; haz que las salidas tempranas salten con
`jmp` al epílogo.

### Un bucle que nunca termina

[`bug-compare.asm`](examples/ch15-debugging/bug-compare.asm) es `sum.asm` con una línea cambiada: la
condición del bucle es `ile R2, R0` en lugar de copiar antes `R2`. Una comparación **escribe su
resultado en su primer operando**, así que `R2`, el contador, se sustituye por 0 o 1, la prueba
sigue siendo verdadera y el bucle se ejecuta para siempre sin llegar a `wait` ni al código que
imprime. La pantalla se queda en negro. El detector de "simplemente no hace nada" es
`--expect-reach` sobre la etiqueta a la que debería llegar, y el perfilador te dice dónde está:

```sh
$ v32as -g --build-scripts -o obj/bug-compare.vbin bug-compare.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ v32sim -B $BIOS --fast -q -r -x --max-frames=300 --expect-reach _show --profile-top=4 --profile-by=function bin/bug-compare.v32 </dev/null; echo "exit status $?"
EXPECT MISSED _show
# 12536059 instructions executed; hottest functions:
    12499931  99.7%      4 addresses  _sum_loop  (from 0x2000001E)
       36124   0.3%    629 addresses  (no label, BIOS)  (from 0x10000004)
           2   0.0%      2 addresses  _main  (from 0x20000000)
           2   0.0%      2 addresses  _sum_to  (from 0x2000001A)
exit status 1
```

`EXPECT MISSED _show` y el 99,7% de los 12,5 millones de instrucciones ejecutadas en `_sum_loop`: el
bucle no termina. (Lo que detuvo la ejecución fue el límite de fotogramas: el programa nunca espera,
así que el fotograma de la BIOS lo corta cada 250.000 ciclos y el siguiente fotograma reanuda el
mismo bucle). La corrección copia el registro antes de comparar, como hace `sum.asm`.

### Sin `wait` en el bucle principal

[`bug-nowait.asm`](examples/ch15-debugging/bug-nowait.asm) desplaza un cuadrado un píxel por cada
pasada del bucle, pero el bucle no tiene `wait`. Sin él, la CPU no devuelve el fotograma, así que el
bucle se ejecuta miles de veces por fotograma y el cuadrado sale disparado; la GPU también recibe
miles de dibujos por fotograma y se agota su presupuesto de píxeles. v32sim lo muestra en números (la
última columna del CSV, `b`, significa que el fotograma terminó por agotar los 250.000 ciclos en lugar
de con `wait`):

```sh
$ v32as -g --build-scripts -o obj/bug-nowait.vbin bug-nowait.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ v32sim -B $BIOS --fast -q -r -x --max-frames=400 --frame-stats=obj/nowait.csv --frame-stats-skip=260 --frame-stats-top=0 bin/bug-nowait.v32 </dev/null 2>&1 | grep 'frame-stats\] \(cpu\|gpu\):'
[frame-stats] cpu: mean 100.00%  p95 100.00%  max 100.00%  frames at 100%: 140
[frame-stats] gpu: mean 100.00%  p95 100.00%  max 100.00%  frames at 100%: 140
$ sed -n 290,291p obj/nowait.csv | cut -d, -f1-6
289,250000,100.00,2073600,100.00,b
290,250000,100.00,2073600,100.00,b
```

y corregido (`-DFIXED`: un `wait` en el bucle):

```sh
$ v32as -g -DFIXED --build-scripts -o obj/bug-nowait.vbin bug-nowait.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ v32sim -B $BIOS --fast -q -r -x --max-frames=400 --frame-stats=obj/nowait.csv --frame-stats-skip=260 --frame-stats-top=0 bin/bug-nowait.v32 </dev/null 2>&1 | grep 'frame-stats\] \(cpu\|gpu\):'
[frame-stats] cpu: mean 0.01%  p95 0.01%  max 0.01%  frames at 100%: 0
[frame-stats] gpu: mean 5.64%  p95 5.64%  max 5.64%  frames at 100%: 0
$ sed -n 290,291p obj/nowait.csv | cut -d, -f1-6
289,37,0.01,117040,5.64,w
290,37,0.01,117040,5.64,w
```

37 ciclos por fotograma frente a 250.000. Si un juego real muestra "frames at 100%" en el resumen
aunque tenga un `wait`, es demasiado lento para 60 fps: busca la rutina más pesada con
`--profile-top`.

### Un entero donde hace falta un flotante

Los puertos de escala y rotación de la GPU, y las instrucciones de coma flotante (`fadd`, `fmul`,
`cif`, ...), trabajan con flotantes IEEE-754. Un entero 300 guardado en un registro tiene el patrón de
bits `0x0000012C`, que leído como flotante vale unos 4,2e-43, así que un rectángulo ampliado por ese
factor no tiene tamaño. [`bug-float.asm`](examples/ch15-debugging/bug-float.asm) pide un rectángulo
de 300 x 100 y no dibuja nada (la pareja central de la figura de arriba). Las correcciones son una
constante flotante (`mov R0, 300.0`, que el ensamblador escribe como los bits del flotante) o
convertir un entero calculado con `cif`. Lo que lo delata es `print/f R0` y `print/x R0`, que
muestran la misma palabra como flotante y como bits:

```sh
$ v32as -g --build-scripts -o obj/bug-float.vbin bug-float.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ printf 'break _main\ncontinue\nbreak bug-float.asm:24\ncontinue\nprint/f R0\nprint/x R0\nquit\n' | v32sim -B $BIOS --fast -q bin/bug-float.v32 2>&1
[breakpoint] triggered on 0x20000000 (bug-float.asm:10 in _main)
[break] 0x20000012 (bug-float.asm:24 in _main)
[breakpoint] triggered on 0x20000012 (bug-float.asm:24 in _main)
R0/f: 0.0000
R0/x: 0x0000012c
```

Un 300 que se imprime como `0.0000` y `0x0000012c` no es un 300 flotante.

(Ten en cuenta que `fadd R0, 1` *sí* convierte el 1 a flotante por ti: las instrucciones de coma
flotante toman un inmediato decimal como flotante. Solo los puertos y un `mov` de un entero simple no
lo hacen). El error inverso, un flotante donde se espera un entero (un puerto de coordenadas), es
igual de invisible.

### Una dirección donde se espera un valor

[`bug-address.asm`](examples/ch15-debugging/bug-address.asm) muestra dos números. Imprime
`536870941` y `0` donde debería imprimir `20` y `7` (la pareja de abajo de la figura). En ensamblador
un nombre a secas es su valor, y los corchetes indican memoria: `mov R2, _table+1` carga la
**dirección** de la segunda entrada de la tabla, una dirección de ROM (`0x2000001D` es 536.870.941), y
`mov R2, VAR_SCORE` carga el **número** al que se definió `VAR_SCORE` con `%define`, 0. Las lecturas
son `mov R2, [_table+1]` y `mov R2, [VAR_SCORE]`. Mira la instrucción y no tu intención:

```sh
$ v32as -g --build-scripts -o obj/bug-address.vbin bug-address.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ printf 'x/D _show 8\nquit\n' | v32sim -B $BIOS --fast -q bin/bug-address.v32 2>&1
0x20000004/D: MOV R0, 0xFF400000
0x20000006/D: OUT GPU_ClearColor, R0
0x20000007/D: OUT GPU_Command, GPUCommand_ClearScreen
0x20000009/D: MOV R2, 0x2000001D
0x2000000B/D: MOV R0, 0x00000014
0x2000000D/D: MOV R1, 0x00000014
0x2000000F/D: CALL _print_int
0x20000011/D: MOV R2, 0x00000000
```

### Escribir en la ROM

El cartucho es de solo lectura. Todas las tablas `string`, `integer` y `pointer` viven en él, así que
almacenar en una etiqueta (`mov [_counter], R0`) falla con `INVALID MEMORY WRITE` (error 1; pruébalo
con `-DERR=1` más arriba). Las variables van en la RAM: un bloque de `%define` (capítulo 4), o una
copia de la tabla en la RAM con `movs` (capítulo 14). Lo mismo se aplica al código que se parchea a sí
mismo, que debe ejecutarse desde la RAM (capítulo 16).

### Más, en resumen

- **RAM sin inicializar.** No cuentes con que la RAM valga cero cuando arranca el cartucho (v32sim la
  arranca a cero, lo que oculta el error); da valor a todas las variables que lea tu primer
  fotograma. Un error que solo aparece en el primer fotograma, o solo tras un reinicio, es este.
- **Recursión descontrolada.** La pila crece hacia abajo desde `0x003FFFFF`; una rutina que se llama a
  sí misma sin fin la agota y termina en `STACK OVERFLOW` (error 4).
- **`jt`/`jf` sobre algo que no es booleano.** Comprueban cero o distinto de cero, así que funcionan
  tanto con el resultado de una comparación como con una cuenta simple; un puerto del mando devuelve
  un *número de fotogramas*, no 0 o 1: usa `igt R0, 0` para "mantenido" e `ieq R0, 1` para "pulsado
  en este fotograma" (capítulo 9).
- **Una macro evaluada más de una vez.** Una macro que expande su argumento dos veces repite los
  efectos secundarios; compruébalo con `-E -P`.
- **Octal.** `0100` es 64. Quita el cero, o escribe `0x40`.

## Lista de comprobación

1. Corrige primero el primer error del ensamblador, y lee las notas: la línea que se indica es donde
   se *invocó* la macro.
2. Si el programa se ensambla pero se porta mal, ejecútalo sin interfaz con `--expect-reach` sobre el
   punto al que debería llegar, `-x` y `--warn-halt`: eso distingue "atascado", "detenido" y
   "colgado" de una sola vez.
3. Un error de CPU: los números de la pantalla de la BIOS son `R1` a `R3`; resta 1 o 2 a la dirección
   y busca la línea en el archivo `.debug`.
4. Un valor incorrecto: `break` antes del código que lo produce, `print`/`x`, `step`; vigila la
   variable con `watch` si no sabes quién la escribe.
5. Un bloqueo o un fotograma lento: `--frame-stats` para el tamaño, `--profile-top` para el lugar.
6. Mira el código máquina, no tu intención: `x/D`, `-T`, `-E -P`.
7. Deja escrito lo que encontraste como un script en `sessions/` y un `expect`: el error seguirá
   corregido.

---

← [14. Datos, mapas de tiles y partidas guardadas](14-data-tilemaps-and-saves.es.md) · [Índice](README.es.md) · [16. Funciones avanzadas](16-advanced-features.es.md) →
