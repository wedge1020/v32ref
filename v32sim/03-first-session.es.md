[English](03-first-session.md) | **Español** | [Français](03-first-session.fr.md)

# 3. Una primera sesión

Este capítulo construye un cartucho pequeño con archivos de depuración, arranca v32sim con él y recorre las órdenes que escribirás en cada sesión: detenerte en una etiqueta, avanzar instrucción a instrucción, saltar por encima de una llamada, ejecutar fotogramas completos, sacar una imagen de la pantalla y volver a salir. Al final sabrás manejar v32sim a mano; el capítulo [4](04-looking-at-the-machine.es.md) trata de qué mirar una vez detenido.

Necesitas v32sim ([capítulo 2](02-installing.es.md)) y, para construir el ejemplo, v32as y el `packrom` oficial (la [serie de v32as](../v32as/02-installing.es.md) los instala). El programa y todas las sesiones de este capítulo están en [`examples/tally/`](examples/tally/).

## Contenido

- [El programa](#el-programa)
- [Constrúyelo con archivos de depuración](#constrúyelo-con-archivos-de-depuración)
- [Arranca v32sim](#arranca-v32sim)
- [Cómo leer la línea de instrucción](#cómo-leer-la-línea-de-instrucción)
- [Obtener ayuda](#obtener-ayuda)
- [Hasta el cartucho: break y continue](#hasta-el-cartucho-break-y-continue)
- [Instrucción a instrucción: step y next](#instrucción-a-instrucción-step-y-next)
- [Líneas de código fuente en cada parada](#líneas-de-código-fuente-en-cada-parada)
- [Más de un punto de ruptura](#más-de-un-punto-de-ruptura)
- [Fotogramas completos: run, tbreak y una captura de pantalla](#fotogramas-completos-run-tbreak-y-una-captura-de-pantalla)
- [Detener un programa en ejecución](#detener-un-programa-en-ejecución)
- [Salir](#salir)
- [Órdenes más cortas](#órdenes-más-cortas)
- [Sesiones desde un archivo](#sesiones-desde-un-archivo)
- [Siguientes pasos](#siguientes-pasos)

## El programa

[`tally.asm`](examples/tally/tally.asm) cuenta. En cada fotograma suma uno a un contador de fotogramas; cada 60 fotogramas suma uno a un contador de segundos; cada vez que se pulsa el botón A del mando 0 suma uno a un contador de pulsaciones; e imprime los segundos y las pulsaciones con la fuente de la BIOS. Los tres contadores viven en las tres primeras palabras de la RAM:

```asm
; variables en RAM (direcciones de palabra)
%define VAR_FRAMES   0x00       ; fotogramas desde que arrancó el cartucho
%define VAR_SECONDS  0x01       ; segundos completos (FPS fotogramas cada uno)
%define VAR_PRESSES  0x02       ; cuántas veces se pulsó A

%define FPS          60

_main:
    mov   R0, 0
    mov   [VAR_FRAMES], R0
    mov   [VAR_SECONDS], R0
    mov   [VAR_PRESSES], R0
_frame:
    call  _count_time
    call  _count_presses
    CLEAR COLOR_DARKBLUE
    mov   R0, 20
    mov   R1, 20
    mov   R2, _text_time
    call  _print_string
    ...
    wait
    jmp   _frame

; _count_time: fotogramas + 1; cada FPS fotogramas, segundos + 1.   Modifica R0, R1.
_count_time:
    mov   R0, [VAR_FRAMES]
    iadd  R0, 1
    mov   [VAR_FRAMES], R0
    imod  R0, FPS
    jt    R0, _count_time_done      ; todavía no es un segundo completo
    mov   R1, [VAR_SECONDS]
    iadd  R1, 1
    mov   [VAR_SECONDS], R1
_count_time_done:
    ret
```

`_count_presses` tiene la misma forma para el botón, y las rutinas de impresión vienen de un pequeño archivo compartido, [`examples/lib/text.asm`](examples/lib/text.asm). No necesitas leer ensamblador con soltura para seguir este capítulo; basta con saber que `_main` se ejecuta una vez, `_frame` se ejecuta una vez por fotograma y llama a dos rutinas, y `wait` termina el fotograma. (Si quieres leerlo con soltura, la [serie de v32as](../v32as/04-assembly-essentials.es.md) lo enseña).

Es un programa aburrido a propósito: tiene un bucle, llamadas, variables en RAM, entrada y salida, y nada más, para que cada orden de este capítulo y del siguiente tenga algo sobre lo que actuar.

## Constrúyelo con archivos de depuración

La opción `-g` le pide a v32as archivos de depuración, y `--build-scripts` escribe un `Make.sh` que repite la compilación (el [capítulo 5](../v32as/05-build-pipeline.es.md) de la serie de v32as lo explica):

```sh
$ cd examples/tally
$ v32as -g --build-scripts -o obj/tally.vbin tally.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ ls obj bin
bin:
tally.v32

obj:
tally.vbin
tally.vbin.debug
tally.vbin.sym
tally.xml
tallyOpt.xml
```

`bin/tally.v32` es el cartucho. Los dos archivos de depuración son lo que lee v32sim para conocer tus nombres:

```sh
$ head -n 6 obj/tally.vbin.debug
0x20000000,tally.asm,15,_main
0x20000002,tally.asm,16
0x20000004,tally.asm,17
0x20000006,tally.asm,18
0x20000008,tally.asm,20,_frame
0x2000000A,tally.asm,21
$ head -n 5 obj/tally.vbin.sym
# v32as symbols v1: kind,name,address,words,cfile,cline
F,_main,0x20000000,8,tally.asm,15
F,_frame,0x20000008,36,tally.asm,20
F,_count_time,0x2000002C,16,tally.asm,40
F,_count_time_done,0x2000003C,1,tally.asm,49
```

`.vbin.debug` tiene una línea por instrucción: su dirección, el archivo y la línea de los que procede, y la etiqueta que empieza ahí. `.vbin.sym` tiene una línea por etiqueta con su dirección y su longitud. v32sim encuentra los dos por sí solo, porque están en la carpeta `obj/` junto a la carpeta `bin/` del cartucho ([las reglas de búsqueda](01-introduction.es.md#dónde-se-sitúa-v32sim-en-la-cadena-de-herramientas)).

> [!NOTE]
> Los cartuchos de esta serie se empaquetan con `packrom`. Si una ejecución posterior de `Make.sh` dice `note: v32opt not used -- skipping the optimized (Opt) build`, es lo esperado cuando v32opt no está instalado; aquí no hace falta el gemelo optimizado.

## Arranca v32sim

Pásale el cartucho y nada más:

```text
$ v32sim bin/tally.v32
Vircon32 Simulator / Debugger  (v32sim 20261207-release)
=======================================
[ OFFSET ] [HEXVALUES] [OPC] [DST]
[10000004] 62 00 02 05 OUT   GPU_SelectedTexture, 0xFFFFFFFF
[10000005] FF FF FF FF
v32sim>
```

v32sim ha cargado la BIOS y el cartucho, ha encendido la máquina, ha leído la primera instrucción y se ha detenido antes de ejecutarla. La primera instrucción no es de tu programa: la dirección es `0x10000004`, en la página de la BIOS. La CPU siempre arranca en la BIOS ([capítulo 1](01-introduction.es.md#la-bios-y-los-dos-recuentos-de-fotogramas)), y la BIOS salta a tu cartucho cuando termina.

## Cómo leer la línea de instrucción

Cada vez que v32sim se detiene imprime la instrucción que está a punto de ejecutar, una línea por palabra de máquina:

```text
[10000004] 62 00 02 05 OUT   GPU_SelectedTexture, 0xFFFFFFFF
[10000005] FF FF FF FF
```

| Parte | Significado |
|---|---|
| `[10000004]` | la dirección de palabra, en hexadecimal. Vircon32 direcciona palabras, no bytes, así que la palabra siguiente es `10000005` |
| `62 00 02 05` | la propia palabra, como cuatro bytes empezando por el más significativo: aquí la palabra de instrucción `0x62000205` |
| `OUT   GPU_SelectedTexture, 0xFFFFFFFF` | la instrucción decodificada: `out` al puerto `GPU_SelectedTexture`, con el valor `0xFFFFFFFF` (es decir, -1, la textura de la BIOS) |
| `[10000005] FF FF FF FF` | la segunda palabra de la instrucción: su valor *inmediato*. Las instrucciones que llevan un número, una dirección o una etiqueta tienen una; las demás ocupan una sola palabra |

La cabecera `[ OFFSET ] [HEXVALUES] [OPC] [DST]` nombra esas columnas. Con archivos de depuración, una dirección que tiene etiqueta se muestra por su nombre: `CALL _count_time` en lugar de `CALL 0x2000002C`.

> [!IMPORTANT]
> La línea muestra la instrucción que se ejecutará **a continuación**, no la que se acaba de ejecutar. Tras un `step`, la línea que ves es la instrucción siguiente; lo que hizo la anterior está en los registros y en la memoria.

## Obtener ayuda

`help` lista todas las órdenes con una descripción de una línea, y `help COMMAND` explica una. Las primeras líneas de la lista:

```text
v32sim> help
v32sim commands           description
========================= ============================
  asm [@ADDR|-x] INSTR    assemble an instruction (patch memory or run once)
  break [0xMEM|LABEL|FILE:LINE]  set breakpoint (or list them)
  unbreak #               remove breakpoint #
  continue                resume execution
  run N                   resume for N frames (also: wait N)
  until "TEXT" [timeout N]  resume until the text console shows TEXT
  expect ...              check a value or the text console (exit status 1 if it fails)
  step | next             step to next instruction (next: skip subroutines); in the source
                          modes (set mode = src|C|lua) they go by source line instead
  ...
```

y sus últimas líneas, sobre las abreviaturas, son el tema de [Órdenes más cortas](#órdenes-más-cortas), más abajo. `?` es lo mismo que `help`.

## Hasta el cartucho: break y continue

Nada de la BIOS es tuyo, así que lo primero es dejarla atrás. Un **punto de ruptura** es una dirección en la que v32sim se detiene antes de ejecutar la instrucción que hay ahí; `break` pone uno, y `continue` ejecuta hasta llegar a uno. El resto de esta sección y la siguiente es una sola sesión, [`sessions/first.cmd`](examples/tally/sessions/first.cmd), capturada con `v32sim bin/tally.v32 < sessions/first.cmd`; como las órdenes venían de un archivo, cada una aparece tras el prompt que la leyó, tal como la habrías escrito tú. Una línea que empieza por `#` es un comentario.

```text
v32sim> # chapter 3: stop at the start of the cartridge and walk through it
[10000004] 62 00 02 05 OUT   GPU_SelectedTexture, 0xFFFFFFFF
[10000005] FF FF FF FF
v32sim> break _main
[10000004] 62 00 02 05 OUT   GPU_SelectedTexture, 0xFFFFFFFF
[10000005] FF FF FF FF
v32sim> continue
[breakpoint] triggered on 0x20000000 (tally.asm:15 in _main)
[20000000] 4E 00 00 00 MOV   R0,              0x00000000
[20000001] 00 00 00 00
```

`break _main` conocía la etiqueta gracias a `tally.vbin.debug`. Después de cada orden que no mueve la CPU, v32sim vuelve a imprimir la instrucción actual, así que a `break` le sigue la misma línea de la BIOS. `continue` ejecutó la BIOS (dos fotogramas, con StubBios) y se detuvo en `0x20000000`, la primera palabra del cartucho, y el mensaje de parada dice dónde está eso en tu código fuente: la línea 15 de `tally.asm`, en `_main`. La instrucción que está a punto de ejecutarse es `mov R0, 0`.

## Instrucción a instrucción: step y next

`step` ejecuta una instrucción y vuelve a detenerse. Pulsar Return en una línea vacía **repite** el último `step`, `next` o `continue`, que es la forma de recorrer código deprisa:

```text
v32sim> step
[20000002] 4E 01 40 00 MOV   [0x00000000],    R0
[20000003] 00 00 00 00
v32sim> step
[20000004] 4E 01 40 00 MOV   [0x00000001],    R0
[20000005] 00 00 00 01
v32sim>
[20000006] 4E 01 40 00 MOV   [0x00000002],    R0
[20000007] 00 00 00 02
```

Son las líneas 16 a 18, que guardan 0 en las tres variables. El código fuente decía `mov [VAR_FRAMES], R0`; la palabra de máquina dice `MOV [0x00000000], R0`, porque `VAR_FRAMES` era un `%define` que el ensamblador sustituyó por su valor. Los nombres de las constantes definidas con `%define` no sobreviven al ensamblado; el capítulo [4](04-looking-at-the-machine.es.md#etiquetas-y-símbolos) muestra cómo dar nombres a palabras de RAM en v32sim.

`next` es `step`, salvo en un `call`: ahí ejecuta toda la rutina llamada y se detiene en la instrucción que sigue al `call`. `step` sobre un `call` entra **en** la rutina.

```text
v32sim> next
[20000008] 0E 00 00 00 CALL  _count_time
[20000009] 20 00 00 2C
v32sim> next
[2000000A] 0E 00 00 00 CALL  _count_presses
[2000000B] 20 00 00 3D
v32sim> step
[2000003D] 4E 00 00 00 MOV   R0,              0x00000000
[2000003E] 00 00 00 00
```

El primer `next` ejecutó el último `mov` de `_main` (que no es una llamada, así que se comportó como `step`) y se detuvo en `call _count_time`. El segundo ejecutó todo `_count_time` y se detuvo en el siguiente `call`. El `step` entró en `_count_presses`: la instrucción que está a punto de ejecutarse es la primera de esa rutina, en `0x2000003D`.

`print` muestra un registro (o una palabra de memoria, o un puerto; el capítulo 4 los trata todos). `_count_time` acaba de ejecutarse y deja en `R0` el número de fotogramas módulo 60:

```text
v32sim> print R0
R0: 0x00000001
[2000003D] 4E 00 00 00 MOV   R0,              0x00000000
[2000003E] 00 00 00 00
v32sim> print/d R0
R0/d: 1
```

El formato por defecto es hexadecimal; `/d` pide un decimal con signo. Se ha contado un fotograma, y `1 mod 60` es 1.

## Líneas de código fuente en cada parada

`--source` añade a cada parada la línea de código fuente de la siguiente instrucción. La misma sesión iniciada con `v32sim --source bin/tally.v32 < sessions/first.cmd` muestra, a partir de `_main`:

```text
v32sim> continue
[breakpoint] triggered on 0x20000000 (tally.asm:15 in _main)
  ASM tally.asm:15:     mov   R0, 0
[20000000] 4E 00 00 00 MOV   R0,              0x00000000
[20000001] 00 00 00 00
v32sim> step
  ASM tally.asm:16:     mov   [VAR_FRAMES], R0
[20000002] 4E 01 40 00 MOV   [0x00000000],    R0
[20000003] 00 00 00 00
...
v32sim> next
  ASM tally.asm:21:     call  _count_presses
[2000000A] 0E 00 00 00 CALL  _count_presses
[2000000B] 20 00 00 3D
v32sim> step
  ASM tally.asm:53:     SELECT_PAD 0
[2000003D] 4E 00 00 00 MOV   R0,              0x00000000
[2000003E] 00 00 00 00
```

Ahora cada parada muestra lo que escribiste (`SELECT_PAD 0`, una macro) encima de lo que ejecuta la máquina (`MOV R0, 0`, la primera instrucción en la que se expandió la macro). `ASM` indica que la línea viene de un archivo de ensamblador; con un programa en C o en Lua dice `C` o `LUA`. Antes de que arranque el cartucho, las líneas dicen `ASM StubBios.asm:70: (source not found)`: la BIOS tiene información de depuración, pero su archivo fuente no está instalado a su lado.

Puedes activarlo y desactivarlo dentro de una sesión con `set source=true` y `set source=false`.

## Más de un punto de ruptura

`break` acepta una etiqueta, una dirección (`break 0x20000032`) o una línea de código fuente (`break tally.asm:43`), y sin argumentos lista los puntos de ruptura. `unbreak N` quita el que tiene el número N. [`sessions/breaks.cmd`](examples/tally/sessions/breaks.cmd), sin las líneas repetidas de la instrucción de la BIOS:

```text
v32sim> break _frame
v32sim> break _count_presses
v32sim> break tally.asm:43
[break] 0x20000032 (tally.asm:43 in _count_time)
v32sim> break
[0] 0x20000008 (tally.asm:20)
[1] 0x2000003D (tally.asm:53)
[2] 0x20000032 (tally.asm:43)
v32sim> continue
[breakpoint] triggered on 0x20000008 (tally.asm:20 in _frame)
[20000008] 0E 00 00 00 CALL  _count_time
[20000009] 20 00 00 2C
v32sim> continue
[breakpoint] triggered on 0x20000032 (tally.asm:43 in _count_time)
[20000032] AA 00 00 00 IMOD  R0,              0x0000003C
[20000033] 00 00 00 3C
v32sim> continue
[breakpoint] triggered on 0x2000003D (tally.asm:53 in _count_presses)
[2000003D] 4E 00 00 00 MOV   R0,              0x00000000
[2000003E] 00 00 00 00
v32sim> unbreak 1
v32sim> break
[0] 0x20000008 (tally.asm:20)
[1] 0x20000032 (tally.asm:43)
v32sim> continue
[breakpoint] triggered on 0x20000008 (tally.asm:20 in _frame)
[20000008] 0E 00 00 00 CALL  _count_time
[20000009] 20 00 00 2C
```

Algunas cosas en las que fijarse:

- `break tally.asm:43` encontró la dirección de la línea 43 en el archivo de depuración y lo dijo. `break _frame` se detuvo en la línea 20, no en la 19: la línea 19 es la propia etiqueta `_frame:`, que no contiene ninguna instrucción; la dirección de la etiqueta es la de la primera instrucción que la sigue.
- Los puntos de ruptura se alcanzan en el orden en que el programa llega a ellos, no en el orden en que se pusieron: `_frame`, luego la línea 43 dentro de `_count_time`, luego `_count_presses`.
- **Los números se desplazan.** Después de que `unbreak 1` quitara `_count_presses`, el punto de ruptura de la línea 43 pasó a ser el número 1. Lista con `break` antes de quitar otro.
- El último `continue` ejecutó el resto del fotograma, el `wait` y el comienzo del fotograma siguiente, y volvió a detenerse en `_frame`: un punto de ruptura dentro de un bucle detiene en cada pasada.

## Fotogramas completos: run, tbreak y una captura de pantalla

Avanzar paso a paso sirve para unas pocas instrucciones. Un juego hace su trabajo por fotogramas, y `run N` ejecuta N fotogramas y se detiene al final del último. `tbreak` pone un punto de ruptura *temporal*, que se elimina cuando se alcanza. `screenshot FILE` escribe en un PNG la pantalla, tal como el programa la ha dibujado hasta ese momento. [`sessions/frames.cmd`](examples/tally/sessions/frames.cmd), desde el encendido:

```text
v32sim> run 90
[2000002A] 0A 00 00 00 JMP   _frame
[2000002B] 20 00 00 08
v32sim> print/d ram:0x0
0x00000000/d: 89
[2000002A] 0A 00 00 00 JMP   _frame
[2000002B] 20 00 00 08
v32sim> print/d ram:0x1
0x00000001/d: 1
[2000002A] 0A 00 00 00 JMP   _frame
[2000002B] 20 00 00 08
v32sim> tbreak _count_time
[2000002A] 0A 00 00 00 JMP   _frame
[2000002B] 20 00 00 08
v32sim> break
[0] 0x2000002C (tally.asm:40)
      (one-shot)
[2000002A] 0A 00 00 00 JMP   _frame
[2000002B] 20 00 00 08
v32sim> continue
[tbreak] triggered on 0x2000002C (tally.asm:40 in _count_time)
[2000002C] 4E 00 80 00 MOV   R0,              [0x00000000]
[2000002D] 00 00 00 00
v32sim> run 30
[2000002A] 0A 00 00 00 JMP   _frame
[2000002B] 20 00 00 08
v32sim> screenshot obj/tally.png
[screenshot] wrote obj/tally.png
```

`run 90` se detuvo en `jmp _frame`, la instrucción justo después de `wait`: ahí es donde termina un fotograma en este programa, así que ahí es donde aterriza `run`. A los 90 fotogramas del encendido, el programa ha contado 89 propios (`ram:0x0`, el contador de fotogramas; los primeros fotogramas fueron de la BIOS) y un segundo completo (`ram:0x1`). `ram:` convierte el número en una dirección de RAM; el capítulo 4 explica por qué `print 0x0` a secas no serviría.

El `tbreak` aparece listado como `(one-shot)`, detuvo el siguiente `continue` al comienzo de `_count_time` y después desapareció, así que `run 30` ejecutó sus 30 fotogramas sin interrupciones. La captura de pantalla:

![tally tras dos segundos](images/ch03-tally.png)

> [!NOTE]
> Un punto de ruptura detiene igual `run` que `continue`. Si un `run 90` se detiene tras un fotograma con una línea `[breakpoint]`, había un punto de ruptura en medio: `break` lo lista y `unbreak` lo quita.

## Detener un programa en ejecución

Un juego nunca termina por sí solo, así que un `continue` sin ningún punto de ruptura por delante se ejecuta para siempre. Conviene saber dos cosas:

- Por defecto, v32sim se ejecuta en **tiempo real**: 60 fotogramas por segundo, como la consola. No aparece nada mientras se ejecuta (no hay ventana), pero el programa está en marcha.
- **Ctrl-C** lo detiene y te devuelve el prompt, esté donde esté el programa.

Tres segundos de `continue` y luego Ctrl-C (aquí enviado por la orden `timeout`, como `timeout -s INT 3 v32sim bin/tally.v32`, con `continue`, `print/d ram:0x0` y `quit` en la entrada estándar):

```text
v32sim> continue
[signal] SIGINT encountered!
v32sim> [2000002A] 0A 00 00 00 JMP   _frame
[2000002B] 20 00 00 08
v32sim> print/d ram:0x0
0x00000000/d: 179
```

179 fotogramas en tres segundos: tiempo real. (Con las órdenes llegando por una tubería, la línea de instrucción cae justo después del siguiente prompt; en un terminal aparece antes). `--fast` desactiva el tiempo real y ejecuta los fotogramas tan deprisa como pueda el ordenador; el capítulo 14 trata de la velocidad.

`-r` (`--run`) arranca el programa en marcha en lugar de detenerse en la primera instrucción, como si hubieras escrito `continue` enseguida. Ctrl-C te devuelve el prompt de la misma forma.

## Salir

`quit` termina la sesión. v32sim imprime los registros internos de la CPU y `SYSTEM HALTED`:

```text
v32sim> quit
------------------------------------
IP: 0x2000003D
IR: 0x4E000000
IV: 0x00000000
------------------------------------
SYSTEM HALTED
```

`IP` es el puntero de instrucción (la dirección de la siguiente instrucción), `IR` la palabra de instrucción e `IV` su inmediato: los tres números de la línea de instrucción. Cuando la lista de visualización del capítulo 4 tiene elementos, también se imprimen aquí.

`quit N` sale con el código de salida N, para scripts (`printf 'quit 7\n' | v32sim bin/tally.v32` sale con el código 7). El final de la entrada hace lo mismo que `quit`: Ctrl-D en el prompt, o el final de un archivo de órdenes.

## Órdenes más cortas

Cualquier orden se puede abreviar a un prefijo, y las habituales a una sola letra. Estas son las de una letra:

| Letra | Orden | | Letra | Orden |
|---|---|---|---|---|
| `b` | `break` | | `n` | `next` |
| `c` | `continue` | | `p` | `print` |
| `d` | `display` | | `q` | `quit` |
| `g` | `gamepad` | | `r` | **`replace`** |
| `h`, `?` | `help` | | `s` | `step` |
| `i` | `ignore` | | `w` | `watch` |
| `l` | **`label`** | | `x` | `x` |

Dos trampas: `r` es `replace` (que parchea una instrucción), no `run`, que necesita al menos `ru`; y `l` es `label`, no `list`. Cuando varias órdenes empiezan por las mismas letras, gana la que aparece primero en la tabla de órdenes de v32sim. En un script, escribe las órdenes completas; en el prompt, usa lo que prefieran tus dedos:

```text
v32sim> b _frame
v32sim> c
[breakpoint] triggered on 0x20000008 (tally.asm:20 in _frame)
v32sim> n
v32sim> n
v32sim> p/d ram:0x0
0x00000000/d: 1
```

(Ese es el modo por lotes del capítulo 9, que solo imprime los mensajes de parada y los valores).

## Sesiones desde un archivo

Todas las sesiones de este capítulo eran un archivo de órdenes. Hay dos formas de dárselo a v32sim:

- **la entrada estándar**, como arriba: `v32sim bin/tally.v32 < sessions/first.cmd`. Las órdenes se leen en el prompt una a una, como si se escribieran.
- **`-C FILE`** (`--command-file`): `v32sim -C sessions/breaks.cmd bin/tally.v32` hace lo mismo y deja libre la entrada estándar.

Un archivo también puede preparar una sesión y dejarte en el prompt: pon los puntos de ruptura y los elementos de visualización que siempre quieres en `setup.cmd`, termínalo sin `quit` y ejecuta `v32sim -C setup.cmd bin/tally.v32`. Cuando el archivo se acaba, estás en el prompt, escribiendo.

Esa es la semilla de todo lo que viene en la segunda mitad de esta serie: en cuanto una sesión se puede escribir, se puede volver a ejecutar, sin nadie delante, como una prueba.

## Siguientes pasos

Ya puedes detener un programa en cualquier punto y moverte por él. El capítulo [4](04-looking-at-the-machine.es.md) trata de lo que ves cuando te detienes: los registros, la memoria, los puertos, el mando y la pantalla, y cómo dar nombres a las palabras de RAM del programa.

---

← [2. Instalación](02-installing.es.md) · [Índice](README.es.md) · [4. Observar la máquina](04-looking-at-the-machine.es.md) →
