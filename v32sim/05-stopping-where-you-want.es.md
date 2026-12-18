[English](05-stopping-where-you-want.md) | **Español** | [Français](05-stopping-where-you-want.fr.md)

# 5. Detenerse donde quieras

Un punto de ruptura detiene el programa en un *sitio*. Muchos errores son más fáciles de encontrar deteniéndose en un *suceso*: una variable pasa a tener un valor incorrecto, la pelota gira a la izquierda, el contador de fotogramas llega a 100, aparece cierto texto en la pantalla. Este capítulo cubre todas las formas de detener v32sim: las formas de punto de ruptura que aún no has visto, los puntos de ruptura desde la línea de órdenes, los puntos de vigilancia sobre memoria, registros y puertos, la vigilancia de una instrucción, `run` y `until`. Termina con cómo se comportan cuando se aplica más de una. Por el camino, encuentra con ellas un error real.

El programa es [`examples/bounce/bounce.asm`](examples/bounce/bounce.asm), y las sesiones están en [`examples/bounce/sessions/`](examples/bounce/sessions/). Constrúyelo como `tally` ([capítulo 3](03-first-session.es.md#constrúyelo-con-archivos-de-depuración)):

```sh
$ cd examples/bounce
$ v32as -g --build-scripts -o obj/bounce.vbin bounce.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
```

Como en el [capítulo 4](04-looking-at-the-machine.es.md), las transcripciones omiten la línea de instrucción que v32sim vuelve a imprimir tras una orden que no mueve la CPU.

## Contenido

- [El programa y su error](#el-programa-y-su-error)
- [Puntos de ruptura: el resto de las formas](#puntos-de-ruptura-el-resto-de-las-formas)
- [Por qué un punto de ruptura no encontrará este error](#por-qué-un-punto-de-ruptura-no-encontrará-este-error)
- [Puntos de vigilancia](#puntos-de-vigilancia)
- [Atrapar la escritura incorrecta](#atrapar-la-escritura-incorrecta)
- [Por flanco, y con signo](#por-flanco-y-con-signo)
- [Vigilar un puerto o un registro](#vigilar-un-puerto-o-un-registro)
- [Vigilar una instrucción: -w](#vigilar-una-instrucción--w)
- [Hasta que aparezca un texto](#hasta-que-aparezca-un-texto)
- [Cómo interactúan las paradas](#cómo-interactúan-las-paradas)
- [Resumen](#resumen)

## El programa y su error

`bounce` mueve una pelota amarilla por la pantalla. En cada borde da la vuelta y suma uno a un contador de rebotes, que imprime. También dibuja una estela de cuadrados grises en las ocho últimas posiciones de la pelota. Su RAM:

```asm
%define BALL_X       0x00       ; esquina superior izquierda de la pelota, en píxeles
%define BALL_Y       0x01
%define BALL_DX      0x02       ; píxeles por fotograma, con signo
%define BALL_DY      0x03
%define TRAIL        0x04       ; 8 entradas de {x, y}: las 8 últimas posiciones (0x04-0x13)
%define BOUNCES      0x14       ; cuántas veces ha tocado la pelota un borde
%define TRAIL_POS    0x15       ; la entrada de TRAIL que se escribe a continuación, 0-7
```

La pelota empieza en (100, 60) moviéndose 5 píxeles a la derecha y 3 hacia abajo por fotograma, así que no puede tocar ningún borde en su primer segundo. Un segundo después del arranque, esta es la pantalla:

![bounce un segundo después del arranque: BOUNCES 365](images/ch05-bounce.png)

365 rebotes, y la pelota no ha tocado nada. (La captura sale de `v32sim -r --fast --max-frames=400 --screenshot-at=60 bin/bounce.v32`; el capítulo 11 explica las opciones). El resto del capítulo averigua por qué.

## Puntos de ruptura: el resto de las formas

El [capítulo 3](03-first-session.es.md#más-de-un-punto-de-ruptura) usó `break LABEL`, `break 0xADDRESS` y `break FILE:LINE`. Hay dos formas más que resultan útiles:

```text
v32sim> break 62
[break] line 62 has no code; using line 63
[break] 0x10000000 (StubBios.asm:63)
v32sim> break bounce.asm:64
[break] 0x20000046 (bounce.asm:64 in _record_trail)
```

- Un número decimal a secas es una **línea del archivo en el que estás detenido**. Al encender, ese archivo es el de la BIOS, así que `break 62` puso un punto de ruptura en `StubBios.asm`, no en `bounce.asm`. Eso sorprende la primera vez. Nombra el archivo hasta que estés detenido en tu propio código. Un número hexadecimal (`0x...`) siempre es una dirección.
- Una línea sin instrucción (un comentario, una etiqueta sola, una línea en blanco) pasa a la siguiente línea que tenga una, y lo dice.

Una vez detenido dentro de `bounce.asm`, `break 64` significa `bounce.asm:64`. `break -a FILE:LINE` pone un punto de ruptura en cada dirección de una línea que tiene más de una, como una macro que se expande en varios trozos o la cabecera de un bucle en C.

**Desde la línea de órdenes.** `-b` (`--break`) pone un punto de ruptura antes de que empiece la sesión. Acepta todo lo que acepta `break`, y puedes darlo más de una vez:

```text
$ v32sim -b _count_bounce bin/bounce.v32
Vircon32 Simulator / Debugger  (v32sim 20261207-release)
=======================================
[ OFFSET ] [HEXVALUES] [OPC] [DST]
[10000004] 62 00 02 05 OUT   GPU_SelectedTexture, 0xFFFFFFFF
[10000005] FF FF FF FF
v32sim> continue
[breakpoint] triggered on 0x20000085 (bounce.asm:112 in _count_bounce)
[20000085] 4E 00 80 00 MOV   R0,              [0x00000014]
[20000086] 00 00 00 14
```

Con `-r` eso se convierte en "ejecuta hasta `_count_bounce`", sin escribir nada en absoluto.

## Por qué un punto de ruptura no encontrará este error

El sospechoso obvio es `_count_bounce`, la única rutina que se supone que cambia `BOUNCES`. [`sessions/notcalled.cmd`](examples/bounce/sessions/notcalled.cmd) pone ahí un punto de ruptura y ejecuta un segundo:

```text
v32sim> break _count_bounce
v32sim> run 60
[2000003A] 0A 00 00 00 JMP   _frame
[2000003B] 20 00 00 16
v32sim> print/d ram:0x14
0x00000014/d: 365
```

`run 60` ejecutó sus 60 fotogramas hasta el final, así que `_count_bounce` nunca se ejecutó, y aun así `BOUNCES` vale 365. Hay otra cosa que escribe en la dirección `0x14`. Un punto de ruptura solo ayuda cuando sabes *dónde* detenerte. Aquí sabes *qué* cambia, pero no dónde.

## Puntos de vigilancia

Un **punto de vigilancia** detiene el programa cuando una condición sobre un valor se hace verdadera. v32sim la comprueba después de cada instrucción:

```text
watch[/d] LOCATION OP VALUE [NAME]
```

| Parte | Puede ser |
|---|---|
| `LOCATION` | un registro (`R0`–`R15`, `SP`, `BP`, ..., `IP`), un puerto (nombre o 3 cifras hexadecimales), una palabra de memoria (hexadecimal con más cifras, `ram:0x..`) o un símbolo, incluidas tus propias [etiquetas](04-looking-at-the-machine.es.md#etiquetas-y-símbolos) |
| `OP` | `==` (o `=`), `!=`, `<`, `>`, `<=`, `>=` |
| `VALUE` | un número, u otra ubicación entre corchetes (`[0x00000010]`, `[R3]`, `[TIM_FrameCounter]`) para comparar dos valores |
| `NAME` | opcional; aparece en el mensaje de parada, y `unwatch NAME` lo quita |

`watch` sin argumentos lista los puntos de vigilancia, y `unwatch N` o `unwatch NAME` quita uno. La condición se comprueba tras cada instrucción, así que una sesión con puntos de vigilancia va más lenta. Con `bounce` no se nota.

## Atrapar la escritura incorrecta

`BOUNCES` empieza en 0 y debería seguir en 0 durante al menos un segundo. Así que: detente cuando no sea 0. [`sessions/watch.cmd`](examples/bounce/sessions/watch.cmd):

```text
v32sim> label 0x00000014 bounces
v32sim> watch bounces != 0 changed
Watchpoint set: [0x00000014] != 0x00000000 (changed)
v32sim> continue
[wpoint] triggered: changed [0x00000014] != 0x00000000 (current: 0x0000008C vs 0x00000000)
[20000046] 4E 00 80 00 MOV   R0,              [0x00000001]
[20000047] 00 00 00 01
```

El punto de vigilancia detuvo el programa con el culpable justo detrás. Un punto de vigilancia se detiene **después** de la instrucción que hizo verdadera la condición, así que la línea de instrucción muestra la *siguiente*: `0x20000046`, que es `bounce.asm:64` según el `break` de más arriba. La instrucción anterior, la línea 63, es el almacenamiento `mov [R2], R0` de `_record_trail`. Echa un vistazo:

```text
v32sim> print/d bounces
bounces(0x00000014)/d: 140
v32sim> print R2
R2: 0x00000014
v32sim> print/d ram:0x15
0x00000015/d: 8
v32sim> x/D _record_trail 6
0x2000003C/D: MOV R1, [0x00000015]
0x2000003E/D: MOV R2, R1
0x2000003F/D: IMUL R2, 0x00000002
0x20000041/D: IADD R2, 0x00000004
0x20000043/D: MOV R0, [0x00000000]
0x20000045/D: MOV [R2], R0
```

`R2`, la dirección que usó el almacenamiento, es `0x14`: `BOUNCES`. 140 es la x de la pelota en ese momento. `TRAIL_POS` vale 8, y `x/D` muestra cómo se calculó la dirección: `TRAIL + 2 * TRAIL_POS`, que es `4 + 16 = 0x14`. La estela tiene las entradas 0 a 7, así que la entrada 8 queda una más allá de su final, y las dos palabras de la entrada 8 son `BOUNCES` y `TRAIL_POS`. El error está en la comprobación de vuelta al principio de `_record_trail`:

```asm
    iadd  R1, 1
    mov   R0, R1
    ige   R0, 9                 ; ¿pasada la última entrada?
```

Debería comparar con 8 (`TRAIL_LEN`). Cada nueve fotogramas, la estela escribe su 9.ª entrada encima del contador. (También escribe encima de `TRAIL_POS`, pero la siguiente instrucción guarda ahí un 0). El [capítulo 8](08-changing-the-machine.es.md) corrige el error dentro de una sesión en marcha, sin recompilar, para comprobar que esa era toda la historia.

> [!TIP]
> "¿Quién escribe esto?" es justo para lo que sirven los puntos de vigilancia. Detente cuando el valor difiera de lo que debería ser, y luego mira la instrucción justo anterior a la que se muestra.

## Por flanco, y con signo

Hay dos cosas de los puntos de vigilancia que sorprenden a la gente. [`sessions/edge.cmd`](examples/bounce/sessions/edge.cmd) muestra las dos con la velocidad horizontal de la pelota, `BALL_DX`, que pasa de 5 a -5 cuando la pelota toca el borde derecho:

```text
v32sim> label 0x00000002 dx
v32sim> watch dx < 0 left
Watchpoint set: [0x00000002] < 0x00000000 (left)
v32sim> watch/d dx < 0 sleft
Watchpoint set: [0x00000002] < 0x00000000 [signed] (sleft)
v32sim> continue
[wpoint] triggered: sleft [0x00000002] < 0x00000000 [signed] (current: 0xFFFFFFFB vs 0x00000000)
v32sim> print/d TIM_FrameCounter
0x002/d: 106 (TIM_FrameCounter)
v32sim> continue
[wpoint] triggered: sleft [0x00000002] < 0x00000000 [signed] (current: 0xFFFFFFFB vs 0x00000000)
v32sim> print/d TIM_FrameCounter
0x002/d: 358 (TIM_FrameCounter)
v32sim> continue
[wpoint] triggered: sleft [0x00000002] < 0x00000000 [signed] (current: 0xFFFFFFFB vs 0x00000000)
v32sim> print/d TIM_FrameCounter
0x002/d: 610 (TIM_FrameCounter)
```

**Las comparaciones son sin signo a menos que escribas `/d`.** `left` nunca se disparó. Como número sin signo, -5 es `0xFFFFFFFB`, unos cuatro mil millones, y nada es menor que 0. `watch/d` compara números con signo, y `sleft` sí se disparó. Usa `/d` siempre que el valor pueda ser negativo: velocidades, desplazamientos, diferencias, `int`s de C.

**Un punto de vigilancia se dispara por flanco.** Se detiene cuando su condición *pasa a ser* verdadera, no mientras *es* verdadera. Tras la primera parada, `dx` siguió valiendo -5 durante unos 125 fotogramas mientras la pelota cruzaba la pantalla, y nada se detuvo. La siguiente parada llegó cuando pasó a positivo en el borde izquierdo y de nuevo a negativo en el derecho, 252 fotogramas después. Un punto de vigilancia por nivel se habría detenido tras cada instrucción durante esos 125 fotogramas, que nunca es lo que quieres.

La regla del flanco tiene una consecuencia: **una condición que ya es verdadera cuando la pones no detiene** hasta que haya sido falsa. [`sessions/already.cmd`](examples/bounce/sessions/already.cmd) pone `x > 200` cuando x ya vale 235:

```text
v32sim> run 28
v32sim> print/d ram:0x0
0x00000000/d: 235
v32sim> watch 0x00000000 > 200 past
Watchpoint set: [0x00000000] > 0x000000C8 (past)
v32sim> continue
[wpoint] triggered: past [0x00000000] > 0x000000C8 (current: 0xFFFFFFFB vs 0x000000C8)
v32sim> print/d ram:0x0
0x00000000/d: -5
v32sim> print/d TIM_FrameCounter
0x002/d: 232 (TIM_FrameCounter)
```

No pasó nada de camino al borde derecho, donde la condición fue verdadera todo el rato. La pelota volvió, x bajó de 200 y la condición se hizo falsa. Luego volvió a ser verdadera, y no donde podrías esperar. En el borde izquierdo, `_move_ball` deja que x valga -5 durante una instrucción antes de dar la vuelta a la pelota, y -5 comparado **sin signo** es `0xFFFFFFFB`, muchísimo más que 200. Las dos reglas en una sola parada: `watch/d` habría esperado a que la pelota pasara de 200 en su siguiente viaje hacia la derecha.

## Vigilar un puerto o un registro

Los puertos y los registros funcionan como la memoria. [`sessions/more.cmd`](examples/bounce/sessions/more.cmd) usa el contador de fotogramas:

```text
v32sim> watch TIM_FrameCounter == 100 f100
Watchpoint set: TIM_FrameCounter == 0x00000064 (f100)
v32sim> continue
[wpoint] triggered: f100 TIM_FrameCounter == 0x00000064 (current: 0x00000064 vs 0x00000064)
[20000016] 0E 00 00 00 CALL  _record_trail
[20000017] 20 00 00 3C
v32sim> print/d ram:0x0
0x00000000/d: 590
```

El contador de fotogramas sube cuando termina un fotograma, así que el programa se detuvo en la primera instrucción del fotograma 100, el `call _record_trail` de `_frame`, justo después del `wait` del fotograma 99. Esta es la forma de "ir al fotograma N" cuando conoces el número de fotograma de la consola (98 fotogramas del cartucho, a 5 píxeles cada uno, han llevado la pelota de x = 100 a 590). `run N`, en cambio, cuenta los fotogramas *desde ahora*.

Algunos registros que vale la pena vigilar:

| Punto de vigilancia | Se detiene cuando |
|---|---|
| `watch SP < 0x003FFF00 deep` | la pila crece más de 255 palabras: recursión desbocada, o un `push` sin `pop` dentro de un bucle |
| `watch/d R5 < 0` | un contador de bucle se vuelve negativo |
| `watch IP >= 0x20000100` | la ejecución llega más allá de una dirección, por ejemplo salta a datos |
| `watch R1 == [0x00000002]` | dos valores se igualan (un registro y una palabra de RAM) |

## Vigilar una instrucción: -w

`-w` (`--watch-for`) ejecuta el programa hasta que se ejecuta una **palabra de instrucción** concreta. Acepta la palabra completa de 32 bits en hexadecimal, tal como la muestra `x/X`, así que encuentra una instrucción exacta con sus registros. `bounce` da la vuelta a la pelota con `isgn R0`, cuya palabra es `0xAC000000`:

```text
$ v32sim -r -w 0xAC000000 bin/bounce.v32
[watchfor] trigger encountered (0xAC000000)
[20000080] 4E 01 40 00 MOV   [0x00000003],    R0
[20000081] 00 00 00 03
v32sim> set source=true
  ASM bounce.asm:105:     mov   [BALL_DY], R0
v32sim> print/d ram:0x1
0x00000001/d: 345
```

El primer `isgn R0` ejecutado fue el giro vertical en el borde inferior (y = 345). Como con un punto de vigilancia, la parada llega **después** de la instrucción. `-w` solo compara la palabra, no el valor inmediato que la sigue, y con varios `isgn R0` en el programa se detiene en el que se ejecute primero. Úsalo para encontrar "la primera vez que el programa divide", "el primer `HLT`" o el primer uso de una instrucción de la que sospechas. Para encontrar una palabra, `x/X LABEL N` muestra las palabras de tu código.

## Hasta que aparezca un texto

El [capítulo 4](04-looking-at-the-machine.es.md#el-texto-de-la-pantalla) mostró `console`, que lee el texto dibujado con la fuente de la BIOS. `until "TEXT"` ejecuta hasta que ese texto está en la pantalla. Mira una vez por fotograma, y solo después de que la pantalla haya cambiado desde la orden. [`sessions/until.cmd`](examples/bounce/sessions/until.cmd):

```text
v32sim> until "BOUNCES 1"
[until] "BOUNCES 1" appeared after 10 frames
v32sim> console

  BOUNCES 140
v32sim> until "BOUNCES 1$" timeout 600
[until] FAILED: "BOUNCES 1$" did not appear within 600 frames
v32sim> console

  BOUNCES 591
```

`TEXT` se busca **en cualquier parte de una fila**, así que `BOUNCES 1` se encontró dentro de `BOUNCES 140` (otra vez el error en acción) tras 10 fotogramas. Un `$` al final lo ancla al final de la fila, y un `^` al principio, a su comienzo. Con `$`, `BOUNCES 1` a secas nunca apareció. El primer rebote real ocurre en el fotograma 96, pero el contador que incrementa lleva sobrescrito con posiciones x desde el fotograma 8, así que nunca vale 1. Pasados `timeout` fotogramas (3600 por defecto, un minuto), `until` se rinde. En un script, ese fallo es lo que te dice que el programa está mal; el capítulo 9 se apoya en ello.

## Cómo interactúan las paradas

Todo lo de este capítulo puede estar activo a la vez. La regla es sencilla: **la primera condición que se cumple detiene el programa**, sea cual sea la orden que lo puso en marcha. [`sessions/interact.cmd`](examples/bounce/sessions/interact.cmd):

```text
v32sim> break _count_bounce
v32sim> watch TIM_FrameCounter == 50 f50
v32sim> run 200
[wpoint] triggered: f50 TIM_FrameCounter == 0x00000032 (current: 0x00000032 vs 0x00000032)
v32sim> unwatch f50
v32sim> run 200
[breakpoint] triggered on 0x20000085 (bounce.asm:112 in _count_bounce)
v32sim> print/d TIM_FrameCounter
0x002/d: 96 (TIM_FrameCounter)
```

`run 200` se convirtió en "ejecuta hasta el fotograma 50" porque el punto de vigilancia llegó antes. El segundo `run 200` se detuvo en el primer rebote, en el fotograma 96. Un `run N` interrumpido se da por terminado: no se reanuda al hacer `continue`. Lo mismo vale para `next`:

```text
v32sim> unbreak 0
v32sim> tbreak _frame
v32sim> continue
[tbreak] triggered on 0x20000016 (bounce.asm:36 in _frame)
v32sim> break _move_ball
v32sim> next
[20000018] 0E 00 00 00 CALL  _move_ball
[20000019] 20 00 00 56
v32sim> next
[breakpoint] triggered on 0x20000056 (bounce.asm:78 in _move_ball)
v32sim> continue
[breakpoint] triggered on 0x20000056 (bounce.asm:78 in _move_ball)
```

`next` sobre `call _move_ball` se detuvo *dentro* de `_move_ball`, en el punto de ruptura, en lugar de después de la llamada. Luego el `continue` ejecutó hasta el mismo punto de ruptura un fotograma más tarde, sin detenerse por el camino en la instrucción que sigue a la llamada: el `next` interrumpido queda olvidado. (En las versiones anteriores a `20261203-dev` no era así; consulta el [CHANGELOG](https://github.com/wedge1020/v32sim/blob/main/CHANGELOG.md)).

Los mensajes de parada te dicen qué condición detuvo el programa:

| Mensaje | Detenido por |
|---|---|
| `[breakpoint] triggered on ...` | `break` o `-b` |
| `[tbreak] triggered on ...` | `tbreak`; el punto de ruptura ya no existe |
| `[wpoint] triggered: NAME ...` | `watch`; se muestran los valores comparados |
| `[watchfor] trigger encountered (...)` | `-w` |
| `[until] "..." appeared after N frames` | `until` |
| `[signal] SIGINT encountered!` | Ctrl-C |
| *(ninguno: la línea de instrucción tras `wait`)* | `run N` llegó a su fin |

Hay dos más que detienen el programa sin que nadie lo pida: una instrucción `HLT` y un error de la CPU. El segundo es el tema del capítulo siguiente.

## Resumen

| Para detenerte... | Usa |
|---|---|
| en una etiqueta, una dirección o una línea | `break X`, `tbreak X`, `-b X` en la línea de órdenes |
| en una línea del archivo actual | `break LINE` (un número decimal a secas) |
| cuando un valor cambia o cruza un límite | `watch LOC OP VALUE`; `/d` para comparar con signo; se dispara por flanco |
| cuando se ejecuta una instrucción | `-w 0xWORD` |
| tras N fotogramas a partir de ahora | `run N` |
| en el fotograma N de la consola | `watch TIM_FrameCounter == N` |
| cuando aparece un texto en pantalla | `until "TEXT"` (`^`, `$`, `rows N`, `timeout N`) |

---

← [4. Observar la máquina](04-looking-at-the-machine.es.md) · [Índice](README.es.md) · [6. Errores de la CPU](06-cpu-errors.es.md) →
