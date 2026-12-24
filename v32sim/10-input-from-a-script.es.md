[English](10-input-from-a-script.md) | **Español** | [Français](10-input-from-a-script.fr.md)

# 10. Entrada desde un script

Un juego al que nadie juega se queda en su pantalla de título. Para probarlo, o para llegar al error que aparece en el nivel 2, el script tiene que jugar: pulsar START, dirigir, disparar, escribir. Este capítulo cubre las tres formas en que v32sim proporciona entrada a un cartucho: la orden `gamepad`, las opciones `--input` que mantienen pulsados botones según el número de fotograma, y el teclado y el ratón de v32io, que para el programa parecen mandos.

Los programas son `tally` (capítulo 3), el **Pong** para dos jugadores de la serie de v32as y uno nuevo, `typer`, en [`examples/typer/`](examples/typer/), que lee el teclado de v32io. Construye `typer` como los demás; Pong se construye en su propia carpeta de la serie de v32as:

```sh
$ cd examples/typer
$ v32as -g --build-scripts -o obj/typer.vbin typer.asm && ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ cd ../../../v32as/examples/pong
$ v32as -g --build-scripts -o obj/pong.vbin pong.asm && ./Make.sh | tail -n 1
BUILD SUCCESSFUL
```

## Contenido

- [La orden gamepad en un script](#la-orden-gamepad-en-un-script)
- [Mantener botones por fotograma: --input](#mantener-botones-por-fotograma---input)
- [Pulsaciones, mantenimientos y huecos](#pulsaciones-mantenimientos-y-huecos)
- [Empezar una partida](#empezar-una-partida)
- [Dos jugadores: --input2](#dos-jugadores---input2)
- [Scripts de otras procedencias](#scripts-de-otras-procedencias)
- [El teclado de v32io](#el-teclado-de-v32io)
- [Escribir en un programa](#escribir-en-un-programa)
- [Teclas perdidas](#teclas-perdidas)
- [Teclas desde un archivo o una tubería](#teclas-desde-un-archivo-o-una-tubería)
- [Tu propio terminal: --tty](#tu-propio-terminal---tty)
- [El ratón de v32io](#el-ratón-de-v32io)
- [Resumen](#resumen)

## La orden gamepad en un script

El [capítulo 4](04-looking-at-the-machine.es.md#pulsar-botones-a-mano) pulsó A a mano: `gamepad 0 connect`, luego `gamepad 0 a` para pulsar y otra vez `gamepad 0 a` para soltar, porque la orden *conmuta* un botón. En un script, con `run` entre las conmutaciones, eso es una pulsación de la duración que elijas. [`sessions/tap.cmd`](examples/tally/sessions/tap.cmd) pulsa A dos veces, durante tres fotogramas y durante uno:

```text
label 0x00000002 presses
gamepad 0 connect
run 10
gamepad 0 a
run 3
gamepad 0 a
run 10
gamepad 0 a
run 1
gamepad 0 a
run 10
print/d presses
expect presses == 2
```

```text
$ v32sim -q --fast bin/tally.v32 < sessions/tap.cmd
presses(0x00000002)/d: 2
```

Esto funciona, y es la herramienta adecuada cuando la entrada depende de lo que ha visto el script (pulsar A *cuando* `until` encuentra la pregunta). Tiene dos puntos débiles: una conmutación enviada dos veces por error deja el botón pulsado durante el resto de la ejecución, y la temporización va en fotogramas de consola contados desde dondequiera que esté el script.

## Mantener botones por fotograma: --input

`--input` describe toda la entrada de una ejecución en una cadena: qué botones se mantienen pulsados en qué **fotogramas de cartucho**. El [capítulo 1](01-introduction.es.md#tres-formas-de-usarlo) lo usó:

```text
$ v32sim -r -q -x --fast --max-frames=60 --input='A@10-12,A@20' --dump=3 bin/tally.v32 < /dev/null
59
0
2
```

`A@10-12` mantiene A en los fotogramas de cartucho 10, 11 y 12; `A@20` lo mantiene solo en el fotograma 20. Cada parte es `BUTTONS@FRAMES`, y las partes se separan con comas:

- los botones son `LEFT`, `RIGHT`, `UP`, `DOWN`, `START`, `A`, `B`, `X`, `Y`, `L`, `R` (y `SELECT`, otro nombre de `X`), unidos con `+` para mantener varios: `A+RIGHT@100-160`;
- los fotogramas son un número (`@20`) o un intervalo (`@10-12`); el fotograma 0 es el primer fotograma del cartucho, así que el mismo script funciona con StubBios y con StandardBios (capítulo 1);
- el mando se conecta por ti.

Un botón se mantiene durante todo el fotograma, desde su comienzo: un programa que lee el mando en el fotograma 10 ve A pulsado durante 1 fotograma, en el 11 durante 2, y en el 13 suelto desde hace 1. Así es como informa de un botón la consola real: el valor de `INP_GamepadButtonA` es cuántos fotogramas lleva abajo (positivo) o arriba (negativo), como mostró el capítulo 4.

`--input-port=N` envía el script al mando N en lugar del mando 0.

## Pulsaciones, mantenimientos y huecos

Qué cuenta como pulsación lo decide el programa. `tally` cuenta el fotograma en el que A baja (su macro `PRESSED` comprueba el valor 1), así que mantenerlo es una sola pulsación por mucho que dure, y dos pulsaciones necesitan al menos un fotograma suelto entre ellas:

```text
$ v32sim -r -q -x --fast --max-frames=60 --input='A@10-12,A@13-15' --dump=3 bin/tally.v32 < /dev/null | tail -n 1
1
$ v32sim -r -q -x --fast --max-frames=60 --input='A@10-12,A@14-15' --dump=3 bin/tally.v32 < /dev/null | tail -n 1
2
```

`A@10-12,A@13-15` es un único mantenimiento de seis fotogramas. Con el fotograma 13 libre, son dos pulsaciones. Cuando un script parezca "perder" una pulsación, busca dos intervalos que se toquen.

Algunos programas solo reaccionan a una pulsación cuando están preparados para ella: un menú que ignora los primeros fotogramas, un juego que solo lee START en su pantalla de título. Una pulsación que llega mientras el programa no está mirando ese botón se pierde, igual que en la consola. Dale tiempo al programa, o comprueba con `until` que está preparado, antes de pulsar.

## Empezar una partida

La pantalla de título de Pong espera a START, y Arriba o Abajo eligen uno o dos jugadores:

```asm
_update_title:
    ...
    PRESSED R0, INP_GamepadUp       ; Arriba o Abajo elige el modo
    PRESSED R1, INP_GamepadDown
    ...
    PRESSED R0, INP_GamepadButtonStart  ; 1 solo en el fotograma en que START baja
    jf    R0, _update_title_done
    in    R0, TIM_FrameCounter      ; el momento de la pulsación es una buena semilla aleatoria
    out   RNG_CurrentValue, R0
    call  _new_game
```

El capítulo 9 comprobó con `--expect-reach` que se marca un punto. Esta es la razón por la que el script necesita algo más que START. Solo con START, la partida empieza, pero nadie marca en 600 fotogramas:

```text
$ cd ../../../v32as/examples/pong
$ v32sim -r -q -x --fast --max-frames=600 --expect-reach _award_point --input='START@30' bin/pong.v32 < /dev/null
EXPECT MISSED _award_point
```

Pong guarda las palas y la pelota en sus primeras palabras de RAM (`V_PADDLE_Y` en 0 y 1, la posición y la velocidad de la pelota como floats de 2 a 5). Un volcado tras 400 fotogramas muestra la velocidad vertical de la pelota, la palabra 5, a 0: Pong saca la primera pelota en línea recta por el centro, y las dos palas esperan ahí, así que la pelota va y viene para siempre. Aparta la pala izquierda y el ordenador marca:

```text
$ v32sim -r -q -x --fast --max-frames=600 --expect-reach _award_point --input='START@30,UP@40-80' bin/pong.v32 < /dev/null
EXPECT REACHED _award_point frame=158 ip=0x200000A3
```

Esto es típico del juego mediante scripts: la entrada que lleva a una parte de un juego hay que deducirla de lo que hace el juego, y vale la pena dejar escrito el porqué, junto al script.

## Dos jugadores: --input2

La pala derecha de Pong es el ordenador en una partida de un jugador y el mando 1 en una de dos. `--input2` es `--input` para el mando 1 (el puerto 1). Elige dos jugadores con Abajo, empieza y mueve las palas en sentidos opuestos durante 20 fotogramas:

```text
$ v32sim -r -q -x --fast --max-frames=60 --input='DOWN@10,START@20,UP@30-49' --input2='DOWN@30-49' \
      --dump=2 bin/pong.v32 < /dev/null
28
268
```

Las dos palas empezaron en y = 148 y se mueven 6 píxeles por fotograma: 20 fotogramas hacia arriba son 28, 20 hacia abajo son 268. La misma entrada en una partida de un jugador (sin `DOWN@10`) da `28` y `148`: el mando 1 se ignora, y el ordenador mantiene su pala en el centro mientras la pelota espera el saque.

Dos scripts `--input` son todos los que necesitan la mayoría de las pruebas. Para los mandos 2 y 3, usa la orden `gamepad` en un script (`gamepad 2 connect`, `gamepad 2 start`, ...).

## Scripts de otras procedencias

La sintaxis de `--input` se comparte con otras herramientas de v32tools: los grabadores de V32TRACE y los perfiladores de los traductores la escriben como una línea `V32_INPUT=` en sus informes. Así que:

- `--input=@FILE` lee el script de la línea `V32_INPUT=` de FILE (y `--input2=@FILE` de `V32_INPUT2=`), de modo que una ejecución grabada en otro sitio se puede reproducir en v32sim;
- `V32_INPUT` y `V32_INPUT2` del entorno se usan cuando no se dan las opciones, lo que permite a un Makefile pasar entrada a una línea de órdenes que no construye él mismo. v32sim lo dice en stderr (`[input] using V32_INPUT from the environment`), para que una variable olvidada no pase desapercibida.

```text
$ V32_INPUT='A@10,A@20,A@30' v32sim -r -q -x --fast --max-frames=60 --dump=3 bin/tally.v32 < /dev/null | tail -n 1
[input] using V32_INPUT from the environment
3
```

## El teclado de v32io

El proyecto v32io añade un teclado y un ratón a Vircon32 sin cambiar la consola: se conectan a un puerto de mando y se comunican a través de los botones del mando. Un programa los lee como lee un mando, con `in` desde los puertos `INP_`, y decodifica lo que lee.

El teclado, **v32kbd**, envía un *evento de tecla* por fotograma. Cada evento es un código de tecla y "pulsada" o "soltada":

- **Izquierda y Derecha son un pulso de sincronía (strobe).** Cada evento nuevo lo mueve al otro lado. Un programa que ve el pulso en un lado distinto del fotograma anterior sabe que ha llegado un evento nuevo.
- **Arriba mantenido significa pulsada; Abajo mantenido significa soltada.**
- **Start, A, B, X, Y, L, R llevan el código de tecla de 7 bits**, del bit 0 en Start al bit 6 en R. Una letra es su código ASCII en minúscula, Shift es una tecla propia (códigos 6 y 7), Intro es 13 y Retroceso 8.

[`typer.asm`](examples/typer/typer.asm) lo decodifica en unas pocas rutinas cortas: `_read_key` mira el pulso, `_key_code` suma los siete bits y `_key_event` lleva la cuenta de Shift y edita una línea de texto. Muestra la línea que se está escribiendo, la última línea introducida y cuántas líneas y pulsaciones de tecla ha visto.

`--v32kbd` pone un teclado emulado en el mando 2, el tercero (se cuentan desde 0; requiere v32sim 20261224-dev o posterior, antes era el mando 0). `--v32kbd=N` lo pone en el mando N, igual que `kbd attach N` en un script. `typer` lee el mando 2. A partir de ahí, v32sim convierte el texto en eventos de tecla como lo haría un teclado estadounidense: una letra mayúscula es Shift pulsada, la letra, Shift soltada.

## Escribir en un programa

`kbd type "TEXT"` pone en cola texto que escribir, con secuencias de escape de C (`\n` es Intro, `\t` Tabulador, `\b` Retroceso, `\e` Escape). `kbd key KEY` envía una tecla por su nombre (`kbd key f1`, `kbd key ctrl+c`, `kbd key shift+tab`), y `kbd key KEY down` o `up` la mantiene pulsada o la suelta. `kbd` a secas muestra el estado del teclado:

```text
$ printf 'run 10\nkbd type "Hello, v32sim\\n"\nrun 60\nconsole\nkbd\n' | v32sim -q --fast --v32kbd bin/typer.v32

  TYPE A LINE AND PRESS ENTER

  > _

  LAST: Hello, v32sim

  LINES 1
  KEYS  14
v32kbd: on gamepad 2 (connected)
  events waiting: 0 of 256   text waiting: 0 bytes   modifiers held: none
  delivered: 30 events   dropped: 0   characters typed: 14   not in the BIOS font: 0
  replaced before the program read them: 0   sync: off (0 frames held)
  host input: none
```

Catorce caracteres (con el Intro) se convirtieron en 30 eventos: una pulsación y una liberación para cada uno, más Shift abajo y arriba alrededor de la `H`. A un evento por fotograma, escribir es lento, unos 30 caracteres por segundo. `run 60` le dio tiempo a terminar.

## Teclas perdidas

El teclado solo guarda el último evento, igual que el real. Si el programa no lee el mando en un fotograma, el evento de ese fotograma queda sustituido por el siguiente, y se pierde. `typer` lo provoca a propósito: tras cada Intro está "ocupado" durante 30 fotogramas y no lee el teclado. [`sessions/lost.cmd`](examples/typer/sessions/lost.cmd) escribe dos líneas de golpe:

```text
run 10
kbd type "one\ntwo\n"
run 120
console
kbd
```

```text
$ v32sim -q --fast --v32kbd bin/typer.v32 < sessions/lost.cmd

  TYPE A LINE AND PRESS ENTER

  > _

  LAST: one

  LINES 1
  KEYS  4
v32kbd: on gamepad 2 (connected)
  events waiting: 0 of 256   text waiting: 0 bytes   modifiers held: none
  delivered: 16 events   dropped: 0   characters typed: 8   not in the BIOS font: 0
  replaced before the program read them: 8   sync: off (0 frames held)
  host input: none
```

La segunda línea nunca llegó. Se entregaron los 16 eventos, pero 8 de ellos fueron **sustituidos antes de que el programa los leyera**: el estado de `kbd` los cuenta, así que una prueba puede distinguir una tecla perdida de un error al escribir. Dos formas de arreglar el script:

**Esperar hasta que el programa esté preparado**, como haría una persona. [`sessions/wait.cmd`](examples/typer/sessions/wait.cmd):

```text
run 10
kbd type "one\n"
until "LAST: one$"
until "_$"
kbd type "two\n"
until "LAST: two$"
console
```

```text
$ v32sim -q --fast --v32kbd bin/typer.v32 < sessions/wait.cmd
[until] "LAST: one$" appeared after 8 frames
[until] "_$" appeared after 30 frames
[until] "LAST: two$" appeared after 8 frames

  TYPE A LINE AND PRESS ENTER

  >

  LAST: two

  LINES 2
  KEYS  8

  BUSY
```

El cursor `_` vuelve cuando `typer` vuelve a leer el teclado, así que `until "_$"` espera exactamente a eso. (Las líneas `[until]` van a stderr).

**O retener cada evento hasta que el programa haya leído el anterior**: `kbd sync on` en el script, o `--kbd-sync` en la línea de órdenes. [`sessions/sync.cmd`](examples/typer/sessions/sync.cmd) es `lost.cmd` con `kbd sync on` al principio, y da `LAST: two`, `LINES 2`, `replaced before the program read them: 0` y `sync: on (30 frames held)`: los eventos esperaron 30 fotogramas mientras `typer` estaba ocupado.

Usa la sincronización para averiguar si el problema son las teclas perdidas, y en scripts que solo quieren que el texto llegue. No la uses para probar cómo maneja un programa la escritura rápida: el teclado real no espera, y un programa que no lo lee en cada fotograma pierde teclas en la consola.

## Teclas desde un archivo o una tubería

`--kbd-input=SOURCE` escribe todo lo que llega desde SOURCE: un archivo, una FIFO, `stdin` o `fd:N` para un descriptor de archivo abierto. Implica `--v32kbd`.

```text
$ printf 'from a file\n' > sessions/keys.txt
$ v32sim -r -q -x --fast --max-frames=120 --kbd-input=sessions/keys.txt --console bin/typer.v32 < /dev/null

  TYPE A LINE AND PRESS ENTER

  > _

  LAST: from a file

  LINES 1
  KEYS  12
$ printf 'from a pipe\n' | v32sim -r -q -x --fast --max-frames=120 --kbd-input=stdin --console bin/typer.v32
...
  LAST: from a pipe
```

Con `--kbd-input=stdin`, la entrada estándar es el teclado, así que un script de órdenes tiene que venir de `-C FILE`. Una FIFO se queda abierta: otro programa puede escribir en ella mientras se ejecuta v32sim, que es como un banco de pruebas puede manejar un programa de texto de forma interactiva.

## Tu propio terminal: --tty

`--tty` le da tu terminal a un programa de texto: v32sim muestra la consola de texto a pantalla completa, la vuelve a pintar cuando cambia y envía tus teclas a un v32kbd en el mando 2 (`--v32kbd=N` para otro).

```sh
v32sim --tty bin/typer.v32
```

Se traducen las flechas, Supr, de F1 a F12 y las combinaciones con Ctrl y Alt. **Ctrl-]** vuelve al prompt del depurador (se te devuelve el terminal), y `continue` vuelve al programa. **Ctrl-\** alterna entre tiempo real y lo más rápido posible (requiere v32sim 20261220-dev o posterior): útil cuando el programa tiene un trabajo largo por hacer. `--tty` necesita un terminal de verdad en la entrada y la salida estándar, así que es para personas, no para scripts. Solo funciona con programas que leen un v32kbd. Un programa cuyo texto no está en la cuadrícula de la fuente de la BIOS (capítulo 11) se ve en blanco.

## El ratón de v32io

El ratón, **v32mouse**, son dos contadores de 12 posiciones para los dos ejes y tres botones, también en un puerto de mando. Decodificarlo es más complicado que el teclado (consulta `lib/v32io/mouse.h` del proyecto v32io). `--v32mouse` pone uno en el mando 3, el cuarto (`--v32mouse=N` para otro puerto, o `mouse attach N`), y la orden `mouse` lo maneja:

```text
mouse move 12 -3        move by 12 steps right and 3 up
mouse click             left button: down, two frames, up (also right, middle)
mouse down right        hold a button; mouse up right releases it
mouse wait 10           let 10 frames pass before the next action
mouse                   the state: counters, buttons, actions waiting
```

El dispositivo envía como mucho 5 pasos por eje y por fotograma, así que un movimiento largo lleva varios fotogramas. Las acciones se ponen en cola y se entregan una por fotograma, en orden, y `mouse` muestra cuántas siguen esperando:

```text
v32mouse: on gamepad 3 (connected)
  counters: x 1   y 10   buttons: left
  actions waiting: 2 of 4096   delivered: 5 frames   steps: x 12 y -3   dropped: 0
```

## Resumen

| Para... | Usa |
|---|---|
| pulsar un botón desde un script | `gamepad N connect`, y luego `gamepad N BUTTON` para pulsar y otra vez para soltar |
| mantener botones en fotogramas de cartucho elegidos | `--input='A@10-12,START+A@30'` (mando 0, o `--input-port=N`) |
| jugar con un segundo mando | `--input2='...'` (mando 1) |
| reproducir entrada grabada | `--input=@FILE`, `V32_INPUT=...` |
| conectar un teclado | `--v32kbd[=N]`, `kbd attach [N]` |
| escribir | `kbd type "text\n"`, `kbd key NAME [down\|up]`, `--kbd-input=FILE\|stdin\|fd:N` |
| ver las teclas perdidas, o evitarlas | `kbd` (replaced before the program read them), `kbd sync on`, `--kbd-sync` |
| escribir en tu propio terminal | `--tty` (Ctrl-] para el prompt, Ctrl-\ para la velocidad) |
| conectar un ratón | `--v32mouse[=N]`, `mouse move DX DY`, `mouse click` |

Hasta ahora, la pantalla se ha leído como texto. El capítulo 11 mira los píxeles.

---

← [9. Scripts y modo por lotes](09-scripts-and-batch-mode.es.md) · [Índice](README.es.md) · [11. Ver la pantalla](11-seeing-the-screen.es.md) →
