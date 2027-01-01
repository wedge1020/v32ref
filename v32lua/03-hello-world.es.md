[English](03-hello-world.md) | **Español** | [Français](03-hello-world.fr.md)

# 3. Hola, mundo: tu primer cartucho

En este capítulo construyes tres cartuchos pequeños, cada uno un poco más
completo que el anterior, y sigues cada uno a través de toda la cadena de
herramientas: un programa con `main()` que imprime texto, un programa con
`game_loop()` que mueve un cuadrado con la cruceta, y una versión que
dibuja un sprite a partir de una imagen PNG. Por el camino leerás cada
archivo que escribe el compilador.

Necesitas las herramientas del [capítulo 2](02-installing.es.md), con la
[lista de comprobación](02-installing.es.md#comprueba-tu-instalación) superada.

Las fuentes terminadas están en [examples/hello/](examples/hello/); los
listados de abajo son los programas completos.

## Contenido

- [Prepara una carpeta](#prepara-una-carpeta)
- [Un programa mínimo: main()](#un-programa-mínimo-main)
- [Compílalo](#compílalo)
- [Mira lo que escribió el compilador](#mira-lo-que-escribió-el-compilador)
- [Construye el cartucho](#construye-el-cartucho)
- [Ejecútalo](#ejecútalo)
- [main() frente a game_loop()](#main-frente-a-game_loop)
- [Añadir una textura](#añadir-una-textura)
- [Por dónde seguir](#siguientes-pasos)

## Prepara una carpeta

Crea una carpeta para el proyecto y trabaja dentro de ella. Todo lo de
este capítulo ocurre en esa única carpeta, lo que mantiene sencilla la
primera compilación. (El [capítulo 4](04-build-pipeline.es.md#estructuras-de-proyecto)
muestra estructuras más ordenadas para proyectos más grandes.)

```sh
mkdir hello
cd hello
```

## Un programa mínimo: main()

Crea `hello.lua`:

```lua
--#title "Hello Vircon32"
--#version "1.0"

-- El cartucho más sencillo: un main() que dibuja una línea de texto en
-- cada fotograma, para siempre.
function main()
    while true do
        ioports.gpu.clear("black")
        print(260, 170, "Hello, Vircon32!")
        system.wait()               -- fin del fotograma: espera al siguiente
    end
end
```

Veámoslo línea a línea.

- **`--#title "Hello Vircon32"`** y **`--#version "1.0"`** son
  *indicaciones*: para Lua son comentarios corrientes, pero v32lua las
  lee como ajustes del cartucho. El título y la versión van a la cabecera
  del cartucho. Las dos son opcionales: sin título, v32lua usa el nombre
  del archivo (`hello`) y la versión es `1.0` por defecto.
- **`function main()`** es el punto de entrada del programa. Cuando la
  consola arranca tu cartucho, el código de arranque del compilador
  prepara la memoria y después *llama a `main()`*. Cuando `main()`
  retorna, la CPU se detiene.
- **`while true do ... end`** es el bucle de juego, escrito a mano. Un
  programa que retornara de inmediato no mostraría nada.
- **`ioports.gpu.clear("black")`** borra la pantalla con un color. Es
  una función intrínseca: se compila en dos instrucciones que escriben
  en el puerto de color de borrado de la GPU y en su puerto de órdenes.
  Los nombres `"black"`, `"white"`, `"red"`, `"green"` y `"blue"` vienen
  incorporados, y existen otras formas (capítulo [7](07-graphics.es.md)).
- **`print(260, 170, "Hello, Vircon32!")`** dibuja texto en la posición
  de píxel x = 260, y = 170, con la fuente BIOS incorporada de la consola.
  Fíjate en el orden: la posición va **primero** y después el valor. Es
  distinto del `print` de Lua estándar (y del `print` de PICO-8, cuyo
  orden vuelve a ser otro). Se puede imprimir cualquier cosa: un número
  se convierte como lo haría `tostring`.
- **`system.wait()`** ejecuta la instrucción `WAIT` de la CPU: detenerse
  hasta que empiece el siguiente fotograma. La consola funciona a 60
  fotogramas por segundo, así que este bucle se ejecuta 60 veces por
  segundo: borrar, dibujar, esperar. Sin el `wait`, el bucle correría
  todo lo rápido que pudiera y el fotograma no se mostraría a un ritmo
  constante. v32lua incluso avisa si `main()` no contiene ningún `WAIT`.

> [!NOTE]
> La pantalla mide **640 x 360** píxeles, con el origen (0, 0) en
> la esquina superior izquierda; x crece hacia la derecha e y crece hacia
> abajo. El texto de arriba queda más o menos en el centro de la pantalla;
> ajusta los números a tu gusto.

## Compílalo

```sh
v32lua hello.lua
```

Sin `-o`, la salida va junto a la fuente con la extensión cambiada.
v32lua no imprime nada cuando todo va bien. (Añade `-v` para ver sus
cinco etapas: analizador léxico, preprocesador, analizador sintáctico,
analizador semántico, emisor.) Lista la carpeta:

```sh
ls
```

```text
Make.bat  Make.sh  hello.asm  hello.lua  hello.xml  helloOpt.xml
```

Han aparecido cinco archivos nuevos con una sola orden: el programa, la
definición del cartucho, su gemelo optimizado y dos scripts de
compilación. Veamos cada uno.

## Mira lo que escribió el compilador

### `hello.asm`: el programa

Es el programa en **lenguaje ensamblador** de Vircon32, un archivo de
texto con instrucciones. En el momento de escribir esto, este ocupa unas
**3.700 líneas y 120 KB** para un programa de tres líneas, lo que
sorprende a la gente. El motivo es que el compilador añade al final del
archivo, como texto en ensamblador, las partes de su *biblioteca de
ejecución* que usa el programa: el asignador del montón, la conversión de
números a texto, el manejo de cadenas, la maquinaria de `print`, etc.
Solo se conservan las rutinas a las que tu programa puede llegar, como
haría un enlazador (desde v32lua `20261213-dev`; antes, el mismo archivo
tenía 12.000 líneas). Tu propio código son unas pocas decenas de líneas
cerca del principio; el resto es la biblioteca de ejecución. El programa
ensamblado, `hello.vbin`, ocupa 16 KB.

No necesitas leerlo, pero echarle un vistazo una vez desmitifica el
compilador. El archivo empieza con definiciones (el mapa de memoria de tus
variables globales y los valores de etiqueta del NaN boxing), y después
el vector de entrada:

```text
__v32lua_layout_ok:
    CALL  __global_scope_initialization  ; Run top-level setups first
    CALL  __function_main ; Execute main execution cycle
    HLT   ; Safe-guard halt
```

y, más abajo, tu función `main()` traducida a instrucciones:

```text
__function_main:
    PUSH  BP
    MOV   BP, SP
    ISUB  SP, 14 ; Reserve stack for locals + spills
    ...
__main_while_start_0:
    ;; --- Intrinsic: ioports.gpu.clear() ---
    MOV   R2, 0xFF000000 ; Preset color 'black'
    OUT   GPU_ClearColor, R2
    OUT   GPU_Command, GPUCommand_ClearScreen
    ...
    ;; --- Intrinsic: print(x, y, value) ---
    MOV   R2, 0x43820000 ; 260
    CFI   R2 ; Convert X to hardware integer
    ...
    CALL  __builtin_print
    IADD  SP, 3 ; Clean up x, y, and string from the stack
    WAIT
    JMP   __main_while_start_0
```

Compáralo con el Lua. `clear("black")` son dos instrucciones `OUT`, y un
bucle `while true` es un salto de vuelta al principio. La constante
`0x43820000` es el número 260 guardado como `float32`: todo número de Lua
es un flotante, y `CFI` ("convertir flotante a entero") lo convierte en el
entero que quiere el puerto de la GPU. La referencia del hardware explica
el juego de instrucciones en [Juego de instrucciones de
Vircon32](../asmref.es.md#conjunto-de-instrucciones-de-vircon32-vista-por-categorías).

### `hello.xml`: la definición del cartucho

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Hello Vircon32" version="1.0" />
<binary path="hello.vbin" />
<textures />
<sounds />
</rom-definition>
```

Este es el archivo que lee `packrom`. Indica qué tipo de ROM es (un
`cartridge`; el otro tipo es una `bios`), el título y la versión de tus
indicaciones, el binario del programa que se incluye (`hello.vbin`, que
todavía no existe: lo crea el ensamblador) y las listas de texturas y
sonidos, aquí ambas vacías.

### `helloOpt.xml`: el gemelo del optimizador

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Hello Vircon32 [optimized]" version="1.0" />
<binary path="helloOpt.vbin" />
<textures />
<sounds />
</rom-definition>
```

Es igual, salvo que nombra `helloOpt.vbin` y su título termina en `
[optimized]`. Si tienes `v32opt`, la compilación crea un segundo cartucho,
más rápido, a partir del ensamblador optimizado, y este archivo lo
describe; el título distinto te permite distinguir los dos en una tarjeta
de memoria o en un menú. v32lua escribe siempre el gemelo, tengas o no el
optimizador. El [capítulo 4](04-build-pipeline.es.md#el-gemelo-optimizado) da
los detalles y explica cómo cambiar el título.

### `Make.sh` y `Make.bat`: los scripts de compilación

`Make.sh` es un script de shell para Linux y macOS; `Make.bat` es su
gemelo de Windows. Cada uno repite la compilación completa de este
proyecto:

```sh
#!/bin/bash
# Generated by v32lua 20270101-release for hello.lua.
# Edit freely: v32lua leaves a Make.sh it did not write alone, and
# --no-build-scripts stops it writing these.

# work from the folder this script is in
cd -- "$(dirname -- "${BASH_SOURCE[0]:-$0}")" || exit 1

...                      # abort_build and need_tool

V32LUA="${V32LUA:-v32lua}"
need_tool "$V32LUA"
ASSEMBLER="${ASSEMBLER:-assemble}"
need_tool "$ASSEMBLER"
PACKROM="${PACKROM:-packrom}"
need_tool "$PACKROM"

...                      # is v32opt there?  (HAVE_OPT)

# create the output folders, since the development tools will not
mkdir -p bin
# an optimized cartridge from an earlier build is not current: it is made again below, or not at all
rm -f bin/helloOpt.v32

echo
echo Compile the Lua code
echo --------------------------
"$V32LUA" --no-build-scripts -o hello.asm hello.lua || abort_build
if [ "$HAVE_OPT" = 1 ]; then
    "$V32OPT" -L lua $V32OPT_FLAGS -o helloOpt.asm hello.asm || { echo "warning: v32opt failed -- skipping the optimized (Opt) build"; HAVE_OPT=0; }
fi

echo
echo Assemble the ASM code
echo --------------------------
"$ASSEMBLER" hello.asm -o hello.vbin || abort_build
if [ "$HAVE_OPT" = 1 ]; then
    "$ASSEMBLER" helloOpt.asm -o helloOpt.vbin || { echo "warning: the optimized code did not assemble -- skipping the optimized (Opt) build"; HAVE_OPT=0; }
fi

echo
echo Pack the ROM
echo --------------------------
"$PACKROM" hello.xml -o bin/hello.v32 || abort_build
if [ "$HAVE_OPT" = 1 ]; then
    "$PACKROM" helloOpt.xml -o bin/helloOpt.v32 || { echo "warning: the optimized cartridge was not packed"; rm -f bin/helloOpt.v32; }
fi

echo
echo BUILD SUCCESSFUL
```

Las líneas que importan son las tres llamadas a herramientas: `v32lua`
otra vez (con `--no-build-scripts`, para que compilar desde el script
nunca reescriba el script), después `"$ASSEMBLER" hello.asm -o hello.vbin`
(el ensamblador es `assemble` salvo que [elijas otro](04-build-pipeline.es.md#elegir-el-ensamblador)),
y después `"$PACKROM" hello.xml
-o  bin/hello.v32`. Todo lo demás es mantenimiento: cambiar a la propia
carpeta del script (para que puedas ejecutarlo desde cualquier sitio),
comprobar que las herramientas están instaladas y crear la carpeta `bin/`,
ya que `packrom` no la crea. Cada una de las tres va seguida de
`|| abort_build`, de modo que un fallo detiene la compilación con
`BUILD FAILED`.

Las líneas bajo `if [ "$HAVE_OPT" = 1 ]` solo se ejecutan si `v32opt` está
instalado: optimizan `hello.asm` en `helloOpt.asm`, lo ensamblan y
empaquetan `helloOpt.xml` en `bin/helloOpt.v32`. Un fallo ahí es solo un
aviso, y el cartucho normal se construye igualmente. Sin `v32opt`, el
script dice `note: v32opt not used -- skipping the optimized (Opt) build`.
`NO_OPT=1
./Make.sh` omite el gemelo, y `V32OPT_FLAGS` cambia las opciones del
optimizador (`-O3` por defecto; `-L lua` se añade siempre): consulta el [capítulo
4](04-build-pipeline.es.md). Primero se borra un `bin/helloOpt.v32` antiguo,
así que un gemelo que esté ahí después de la compilación es siempre el
actual.

`Make.bat` hace lo mismo con sintaxis de Windows (`where` en lugar de `command
-v`, `|| goto  :failed` en lugar de `|| abort_build`, rutas con barra
invertida, finales de línea CR LF). El [capítulo 4](04-build-pipeline.es.md#scripts-de-compilación-generados)
trata los dos a fondo, incluido cómo conservar tus propias modificaciones.

## Construye el cartucho

Ejecuta el script:

```sh
./Make.sh            # Linux, macOS
```

```bat
Make.bat             :: Windows
```

(Si la shell dice permiso denegado, usa `bash  Make.sh` una vez.) Deberías
ver los encabezados de etapa que imprime el script, en este orden:

```text
Compile the Lua code
--------------------------

Assemble the ASM code
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
```

con los mensajes de cada herramienta entre medias. Cuando termina en
`BUILD  SUCCESSFUL`, tienes `hello.vbin` (el programa ensamblado) y
`bin/hello.v32` (el cartucho), además de `bin/helloOpt.v32` si se ejecutó
el optimizador.

Si un paso falla, el script se detiene en él e imprime `BUILD FAILED`; el
mensaje de la herramienta que falla está justo encima. Hay algunos casos
en [Solución de problemas](02-installing.es.md#solución-de-problemas).

También puedes hacer tú mismo los tres pasos, que es la forma de
entenderlos:

```sh
v32lua hello.lua                  # hello.asm, hello.xml, helloOpt.xml
assemble hello.asm -o hello.vbin  # el programa, como binario
packrom hello.xml -o hello.v32    # el cartucho
```

## Ejecútalo

Inicia el emulador de Vircon32 y carga `bin/hello.v32` con su orden de
*cargar cartucho* (los menús cambian entre versiones y plataformas;
consulta la documentación del propio emulador). La consola arranca
mostrando el logotipo de la BIOS y después empieza tu cartucho: una
pantalla negra con el texto "Hello, Vircon32!".

Si instalaste `v32sim`, la alternativa sin interfaz es:

```sh
v32sim -r bin/hello.v32
```

que ejecuta el cartucho en modo texto, sin ventana, hasta que pulses
Ctrl-C. Su documentación también describe una ejecución guionizada que se
detiene sola y guarda una captura de pantalla tras un fotograma dado, lo
que permite ver la salida sin el emulador:

```sh
v32sim -r -q --fast --max-frames=600 --screenshot-at=60 bin/hello.v32 </dev/null
```

(El logotipo de la BIOS dura unos 250 fotogramas, que `--max-frames`
también cuenta, y el fotograma de la captura se cuenta desde el momento en
que empieza tu cartucho; la imagen se escribe como
`v32sim-shot-00060.png`.) El capítulo
[16](16-advanced-features.es.md) muestra cómo usar `v32sim` para recorrer el
código paso a paso.

> [!NOTE]
> Los documentos describen v32lua, versión `20270101-release`; compruébalo
> con `v32lua --version`.

## main() frente a game_loop()

El primer programa usaba `main()` y su propio bucle `while`. v32lua tiene
una segunda forma de estructurar un programa, normalmente más cómoda.

```lua
--#title "Hello Loop"
--#version "1.0"

-- La misma idea con game_loop(): el compilador añade el bucle y el
-- WAIT. init() se ejecuta una vez antes del primer fotograma.
local x, y
local SPEED = 3

function init()
    x = 312
    y = 172
end

function game_loop()
    if btn(0) then x = x - SPEED end    -- 0 = izquierda
    if btn(1) then x = x + SPEED end    -- 1 = derecha
    if btn(2) then y = y - SPEED end    -- 2 = arriba
    if btn(3) then y = y + SPEED end    -- 3 = abajo

    ioports.gpu.clear(0, 0, 48)         -- azul oscuro, a partir de componentes
    rectfill(x, y, x + 15, y + 15, rgba(255, 200, 0))
    print(8, 8, "Use the D-pad.")
    print(8, 24, system.frames)         -- un número se imprime sin construir ninguna cadena
end
```

Guárdalo como `hello_loop.lua` y compílalo igual (`v32lua
hello_loop.lua`, y después `./Make.sh`). El script de compilación generado
siempre se llama `Make.sh`, así que compilar un segundo programa en la
misma carpeta lo reescribe para el programa nuevo, porque lleva la marca de
v32lua (consulta el
[capítulo 4](04-build-pipeline.es.md#reglas-de-regeneración)). Un programa por
carpeta evita la sorpresa.

Qué ha cambiado:

- **`game_loop()`** sustituye a `main()` y al `while`. El compilador
  escribe el bucle por ti: llama a tu función, ejecuta `WAIT` y vuelve
  atrás, para siempre. Puedes verlo en el ensamblador generado:

  ```text
  __start:
      CALL  __function_game_loop ; Execute game loop tick
      WAIT
      JMP   __start
  ```

  Escribes el trabajo de *un solo fotograma* y nunca llamas a
  `system.wait()`.
- **`init()`**, si la defines, se ejecuta exactamente **una vez**, antes
  del primer fotograma, después de preparar las variables globales. Es
  donde va la configuración que se hace una sola vez. También funciona con
  `main()`. (El capítulo
  [6](06-game-loop-and-timing.es.md) explica cuándo conviene cada una, y
  qué pasa si un fotograma tarda demasiado.)
- **El estado vive fuera de la función.** `x`, `y` y `SPEED` se declaran
  en el nivel superior del archivo con `local`. Un `local` de nivel
  superior se guarda como una global, en una palabra fija de la RAM, así
  que conserva su valor de un fotograma a otro; es el lugar normal para
  guardar el estado del juego.
- **`btn(id)`** es verdadero mientras se mantiene pulsado un botón:
  0 izquierda, 1 derecha, 2 arriba, 3 abajo. (La tabla completa, y
  `btnp()`, que se activa una vez por pulsación, están en el capítulo
  [8](08-input.es.md).) El emulador los asigna a tu teclado o a tu mando.
- **`rectfill(x1, y1, x2, y2, color)`** dibuja un rectángulo relleno. Las
  esquinas son inclusivas, así que este mide 16 x 16 píxeles.
  **`rgba(r, g, b)`** construye el color que quiere la GPU a partir de
  rojo, verde y azul entre 0 y 255.
- **`ioports.gpu.clear(0, 0, 48)`** es la otra forma de `clear`: rojo,
  verde y azul como componentes. La pantalla se borra en cada fotograma,
  porque la GPU dibuja encima de lo que ya hay.
- **`print(8, 24, system.frames)`** imprime el contador de fotogramas,
  que lleva el hardware. Un contador de fotogramas es una forma práctica
  de ver que el bucle se está ejecutando.

> [!TIP]
> El texto del marcador usa un segundo `print` en lugar de
> `"Frame " .. system.frames`. Unir cadenas con `..` crea una cadena
> nueva en el montón cada vez, y por defecto v32lua nunca libera memoria
> del montón. Imprimir un número sin más no reserva memoria. El capítulo
> [13](13-memory-and-arenas.es.md) explica esto y el remedio.

Nada mantiene el cuadrado dentro de la pantalla: mantén pulsada la
izquierda el tiempo suficiente y saldrá por el borde. Evitarlo es lo
primero que haces en el [tutorial de Pong](10-tutorial-pong.es.md).

## Añadir una textura

Los juegos de verdad dibujan imágenes. En Vircon32 una imagen es una **textura**: un archivo PNG
que se convierte al formato `.vtex` de la consola y se guarda en el cartucho. Lo que dibujas es
una **región** rectangular de una textura.

### Crea una imagen

Necesitas un PNG. La carpeta del ejemplo trae un generador, así que no tienes que dibujar uno:
[examples/hello/make_assets.py](examples/hello/make_assets.py)
escribe una nave amarilla de 32 x 32 sobre fondo transparente en
`assets/ship.png` (cópialo antes a tu carpeta). Necesita Python 3 y la biblioteca Pillow (`pip
install pillow`). O usa el PNG que quieras; las únicas reglas son que mida como mucho
1024 x 1024 píxeles, y que la transparencia del PNG se convierte en transparencia en pantalla.

```sh
python3 make_assets.py      # crea assets/ship.png; o copia ahí tu propio PNG
```

### El programa

```lua
--#title "Hello Sprite"
--#version "1.0"
--#texture ship "assets/ship.png"

-- La textura 0 es ship.png. Una región es un rectángulo de una textura;
-- aquí la región 0 es toda la imagen de 32x32.
local x, y = 304.0, 164.0

function init()
    ioports.gpu.texture = ship
    ioports.gpu.region  = 0
    ioports.gpu.minX    = 0
    ioports.gpu.minY    = 0
    ioports.gpu.maxX    = 31
    ioports.gpu.maxY    = 31
    -- minX/minY también ponen el punto de anclaje en (0, 0): spr()
    -- coloca la región por su esquina superior izquierda.
end

function game_loop()
    if btn(0) then x = x - 3 end
    if btn(1) then x = x + 3 end
    if btn(2) then y = y - 3 end
    if btn(3) then y = y + 3 end

    ioports.gpu.clear(0, 0, 48)
    spr(0, x, y)
    print(8, 8, "Hello, sprite")
end
```

Dos cosas nuevas:

**La indicación `--#texture`.** `--#texture ship "assets/ship.png"` le dice al compilador «este
cartucho tiene una textura, llamada `ship`, hecha a partir de este PNG». Tres consecuencias:

1. El compilador añade la textura al XML (más abajo).
2. `ship` se convierte en una **constante que contiene el número de la textura**. Las texturas
   se numeran 0, 1, 2, ... en el orden de sus indicaciones, así que `ship` es 0. Nunca escribes
   el número; usas el nombre.
3. El script de compilación aprende que `assets/ship.png` hay que convertirlo con `png2vircon`.

**Definir y dibujar una región.** Una textura es una imagen grande y un cartucho puede tener
cientos, así que antes de dibujar describes qué rectángulo quieres. En `init()`:

- `ioports.gpu.texture = ship` selecciona la textura con la que trabajar;
- `ioports.gpu.region = 0` selecciona la *ranura de región 0* de esa textura
  (cada textura tiene 4096 ranuras; las regiones no tienen contenido hasta que las defines, así
  que define siempre una región antes de dibujarla);
- `minX`, `minY` fijan la esquina superior izquierda de la región y `maxX`, `maxY` la inferior
  derecha, en píxeles de la *textura*, ambos incluidos (así que de 0 a 31 son 32 píxeles).

Fijar `minX`/`minY` también pone el *punto de anclaje* (hotspot) de la región (el punto de la
región que se coloca en la posición de dibujo) en esa misma esquina, así que la región se
posiciona por su esquina superior izquierda. Si quieres otro anclaje, como el centro, fija `hotX`
y `hotY` **después** de `minX` y `minY`.

En `game_loop()`, **`spr(0, x, y)`** dibuja la región 0 de la textura seleccionada con su punto
de anclaje en la posición de pantalla (x, y). Es un atajo para fijar la posición de dibujo y
lanzar la orden de dibujo, y además acepta argumentos opcionales de escala, rotación, tinte y
mezcla. La textura y la región seleccionadas se mantienen como estado de la GPU, y por eso
`init()` puede fijarlas una sola vez; `print()` y `rectfill()` usan temporalmente la textura de
la BIOS y después vuelven a poner tu selección.

El capítulo [7](07-graphics.es.md) trata a fondo las texturas, las regiones, los puntos de anclaje,
`spr()` y los modos de dibujo, y el presupuesto de píxeles de la GPU; la visión del hardware está en
[Texturas y regiones de la GPU](../asmref.es.md#texturas-y-regiones-de-la-gpu).

### Compila y mira los archivos nuevos

```sh
v32lua hello_sprite.lua
```

Ahora el XML incluye la textura:

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Hello Sprite" version="1.0" />
<binary path="hello_sprite.vbin" />
<textures>
    <texture path="ship.vtex" /> <!-- ship -->
</textures>
<sounds />
</rom-definition>
```

Fíjate en la ruta: **`ship.vtex`**, no `assets/ship.png`. El XML nombra el archivo *convertido*,
sin la carpeta, y `packrom` lo busca **junto al XML**. El comentario al final de la línea te
recuerda a qué indicación pertenece. El orden de las líneas `<texture>` es el orden de las
indicaciones, y es lo que hace que `ship` valga 0.

El script de compilación tiene un paso nuevo entre ensamblar y empaquetar:

```sh
echo
echo Convert the textures and sounds
echo --------------------------
"$TEXCONV" assets/ship.png -o ship.vtex || abort_build
```

`TEXCONV` es `png2vircon` (o [MEDIAtoVIRCON](04-build-pipeline.es.md#otros-formatos-de-recursos-mediatovircon),
si tienes ese y no `png2vircon`). `png2vircon` lee tu PNG y escribe `ship.vtex` junto al XML,
donde `packrom` lo espera. Ejecuta `./Make.sh` y toda la cadena produce
`bin/hello_sprite.v32`. Cárgalo: una pantalla azul oscuro con una pequeña nave que puedes mover
con la cruceta.

> [!TIP]
> Si cambias la imagen, vuelve a ejecutar `Make.sh`; convierte el PNG cada vez. En el
> [capítulo 4](04-build-pipeline.es.md#escribir-tu-propio-makefile) se muestra un Makefile que solo
> recompila lo que ha cambiado.

## Siguientes pasos

Ya has recorrido el ciclo completo: escribir Lua con indicaciones, compilar, convertir los
recursos, ensamblar, empaquetar, ejecutar. El resto de la serie completa cada parte.

- ¿Quieres entender cada indicación y cada detalle del script de compilación? Capítulo
  [4](04-build-pipeline.es.md).
- ¿Quieres saber exactamente qué Lua puedes escribir? Capítulo
  [5](05-lua-on-vircon32.es.md).
- ¿Quieres empezar a hacer un juego? Los capítulos [6](06-game-loop-and-timing.es.md)
  a [9](09-sound.es.md) enseñan las piezas, y el
  [10](10-tutorial-pong.es.md) las junta.

---

← [2. Instalación](02-installing.es.md) · [Índice](README.es.md) · [4. El proceso de compilación](04-build-pipeline.es.md) →
