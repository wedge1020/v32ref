[English](06-game-loop-and-timing.md) | **Español** | [Français](06-game-loop-and-timing.fr.md)

# 6. Bucle de juego y temporización

Un juego es un bucle que se ejecuta 60 veces por segundo. Este capítulo trata de ese bucle: qué hace `VSYNC`, cómo contar el tiempo en fotogramas, cuánto trabajo cabe en un fotograma, cómo organizar un juego en estados y cómo medir lo que cuesta un fotograma con `v32sim`. El ejemplo es un pequeño juego de atrapar, [examples/ch06-loop/loop.bas](examples/ch06-loop/loop.bas), cuya forma siguen todos los juegos de esta serie.

## Contenido

- [El bucle de fotogramas](#el-bucle-de-fotogramas)
- [Qué hace VSYNC](#qué-hace-vsync)
- [Cuándo se dibuja la pantalla sin VSYNC](#cuándo-se-dibuja-la-pantalla-sin-vsync)
- [El tiempo se cuenta en fotogramas](#el-tiempo-se-cuenta-en-fotogramas)
- [Números aleatorios](#números-aleatorios)
- [Primero actualizar, luego dibujar](#primero-actualizar-luego-dibujar)
- [Estados](#estados)
- [El ejemplo: Catch](#el-ejemplo-catch)
- [El presupuesto](#el-presupuesto)
- [Medir](#medir)
- [Abaratar un fotograma](#abaratar-un-fotograma)

## El bucle de fotogramas

```basic
DO
    Update                          ' todo lo que cambia, y nada que dibuje ...
    Draw                            ' ... luego todo lo que dibuja, y nada que cambie
    VSYNC                           ' mostrar el fotograma; esperar al siguiente
LOOP
```

Ese es todo el programa principal de cada juego de esta serie. El resto está en procedimientos.

## Qué hace VSYNC

`VSYNC` es la sentencia de V32BASIC para el final de un fotograma. Lo que hace:

1. dibuja la pantalla de texto sobre la imagen, allí donde haya texto (`PRINT`, `LOCATE`);
2. espera hasta que la consola empieza su siguiente fotograma, una sexagésima de segundo después de que empezara el anterior.

Así que un bucle con un `VSYNC` se ejecuta exactamente 60 veces por segundo, siempre que cada vuelta tarde menos de un fotograma. Si una vuelta tarda más, la consola espera al fotograma siguiente, y el juego va a 30 fotogramas por segundo durante esa vuelta: se ralentiza, pero no se rompe nada.

Entre un `VSYNC` y otro, toda sentencia de dibujo (`CLS`, `SPRITE`, `LINE`, `DRAWTEXT`) va directamente a la GPU, que dibuja en el fotograma que se está preparando. El orden de dibujo es el orden de las sentencias: lo que se dibuja después queda encima.

## Cuándo se dibuja la pantalla sin VSYNC

Los programas de texto no tienen un bucle propio y, aun así, muestran lo que imprimen. El entorno de ejecución dibuja la pantalla y espera al siguiente fotograma siempre que el programa espera: en `INPUT`, en `SLEEP` y al final del programa, después de cada sentencia `PRINT`, y cuando `INKEY$` no encuentra ninguna tecla esperando. Esto último significa que un bucle de sondeo al estilo de QBasic va a 60 Hz en lugar de quemar la CPU:

```basic
DO
    k$ = INKEY$                     ' si no hay ninguna tecla esperando, esto espera al siguiente fotograma
LOOP UNTIL k$ <> ""
```

Un juego que dibuja fotogramas completos debería usar `VSYNC` y reservar `PRINT` para depurar.

## El tiempo se cuenta en fotogramas

En un bucle de fotogramas no hay reloj de pared, ni hace falta: un fotograma dura 1/60 s, siempre. Los temporizadores son números de fotogramas:

```basic
CONST FPS = 60
clock = PLAYSECONDS * FPS           ' diez segundos: 600 fotogramas
...
clock = clock - 1                   ' en cada fotograma de juego
IF clock = 0 THEN ChangeState STOVER
...
DRAWTEXT (530, 8), "TIME" + STR$((clock + FPS - 1) \ FPS)   ' segundos restantes, redondeados hacia arriba
```

Todo lo que parpadea, espera o se anima sigue la misma idea:

```basic
IF (frame \ 30) MOD 2 = 0 THEN Centered 220, "PRESS START", 1, colDim   ' 30 fotogramas encendido, 30 apagado
```

La consola cuenta los fotogramas por sí misma, y **`FRAMES`** devuelve esa cuenta (60 por segundo desde el encendido). Los juegos la usan para inicializar los números aleatorios y para parpadeos que no necesitan su propio contador. `TIMER` también funciona, como el reloj de la consola al arrancar más `FRAMES / 60`, así que sirve para `RANDOMIZE TIMER` y para medir intervalos largos, y `SLEEP n` espera n segundos (n x 60 fotogramas).

## Números aleatorios

`RND` es un número desde 0 hasta 1, sin incluir el 1, del propio generador de QBasic. `INT(RND * n)` es un número entero de 0 a n - 1:

```basic
tx = INT(RND * (640 - SIZE))
```

Sin `RANDOMIZE`, cada ejecución da los mismos números, lo que resulta útil al hacer pruebas. Un juego inicializa el generador una vez al principio o, mejor aún, en el momento en que el jugador pulsa START, porque ese fotograma es distinto cada vez:

```basic
IF PADPRESSED(BSTART) THEN
    RANDOMIZE FRAMES                ' una partida distinta cada vez
    NewMatch
END IF
```

## Primero actualizar, luego dibujar

Mantén separadas las dos mitades de un fotograma:

- **Actualizar** lee los mandos, mueve cosas y decide qué ha pasado. No dibuja nada.
- **Dibujar** borra la pantalla y dibuja el estado tal como está. No cambia nada.

Separarlas da frutos enseguida. Una pausa es una actualización que no hace nada mientras el dibujo sigue. Una pantalla de fin de partida es el mismo dibujo con algo encima. Y cuando un fotograma va demasiado lento, sabes en qué mitad mirar.

## Estados

Un juego es una pantalla de título, luego la partida, luego quizá una pausa, luego el fin de la partida y luego otra vez el título. Cada uno de ellos es un **estado**, un número en una variable, y las dos mitades del fotograma empiezan con `SELECT CASE state`:

```basic
CONST STTITLE = 0, STPLAY = 1, STPAUSED = 2, STOVER = 3

SUB Update
    SELECT CASE state
    CASE STTITLE
        IF PADPRESSED(BSTART) THEN ChangeState STPLAY
    CASE STPLAY
        ...
    CASE STPAUSED
        IF PADPRESSED(BSTART) THEN state = STPLAY
    CASE STOVER
        IF PADPRESSED(BSTART) THEN ChangeState STTITLE
    END SELECT
END SUB
```

Los cambios de estado pasan por un único procedimiento, así que lo que haya que hacer al entrar en un estado (poner a cero la puntuación, arrancar un temporizador, reproducir un sonido) se hace en un solo sitio:

```basic
SUB ChangeState (nextState)
    IF nextState = STPLAY THEN
        clock = PLAYSECONDS * FPS   ' un temporizador es un número de fotogramas que cuenta hacia atrás
        score = 0
        px = 320: py = 180
        NewTarget
    END IF
    state = nextState
END SUB
```

La pausa esquiva `ChangeState` a propósito: volver a la partida desde una pausa no debe empezar una partida nueva.

## El ejemplo: Catch

[examples/ch06-loop/loop.bas](examples/ch06-loop/loop.bas) junta todo esto: un cuadrado amarillo que atrapar con uno azul, diez segundos para atrapar tantos como puedas, START para empezar, pausar y volver. Su actualización para el estado de juego:

```basic
    CASE STPLAY
        IF PADPRESSED(BSTART) THEN state = STPAUSED: EXIT SUB
        px = px + SPEED * (PAD(BLEFT) - PAD(BRIGHT))    ' PAD vale -1 mientras se mantiene pulsado
        py = py + SPEED * (PAD(BUP) - PAD(BDOWN))
        px = Clamp(px, 0, 640 - SIZE)
        py = Clamp(py, 40, 360 - SIZE)
        IF ABS(px - tx) < SIZE AND ABS(py - ty) < SIZE THEN score = score + 1: NewTarget
        clock = clock - 1
        IF clock = 0 THEN ChangeState STOVER
```

`PAD` vale -1 mientras se mantiene pulsado un botón, así que `PAD(BLEFT) - PAD(BRIGHT)` vale +1 cuando se mantiene RIGHT, -1 cuando se mantiene LEFT, y 0 con los dos o con ninguno: una sola línea mueve al jugador en ambos sentidos ([capítulo 8](08-input.es.md)). Dos cuadrados del mismo tamaño se solapan cuando sus esquinas están más cerca que el tamaño en ambas direcciones. El dibujo para el juego y para la pausa es la misma imagen, con una palabra encima cuando está en pausa:

```basic
    CASE STPLAY, STPAUSED
        LINE (tx, ty)-(tx + SIZE - 1, ty + SIZE - 1), colTarget, BF
        LINE (px, py)-(px + SIZE - 1, py + SIZE - 1), colPlayer, BF
        DRAWTEXT (10, 8), "SCORE" + STR$(score)
        DRAWTEXT (530, 8), "TIME" + STR$((clock + FPS - 1) \ FPS)
        IF state = STPAUSED THEN Centered 170, "PAUSED", 2, colDim
```

![SCORE 0 y TIME 6 arriba de una pantalla negra, PAUSED en el centro, un cuadrado amarillo y otro azul](images/ch06-loop.png)

## El presupuesto

En un fotograma la CPU tiene **250.000 ciclos** (15 millones por segundo, divididos entre 60), y la GPU tiene un presupuesto de píxeles que puede dibujar. Un fotograma que necesita más que cualquiera de los dos llega tarde.

Lo que cuestan las cosas en V32BASIC en esta consola, medido con un bucle que hace cada una cien veces por fotograma (el propio bucle cuesta unos 10 ciclos por vuelta):

| Trabajo | Ciclos, cada uno |
|---|---|
| un entero `x = x + i` | 4 |
| un flotante `f! = f! * 1.01 + 1` | 6 |
| una llamada a un `SUB` con tres argumentos | 22 |
| `SPRITE` | 150, más sus píxeles para la GPU |
| un `LINE ... , BF` relleno | 210, más sus píxeles |
| `DRAWTEXT` de diez letras | 570 |
| `s$ = "SCORE" + STR$(i)` | 520 |
| `CIRCLE` de radio 20 | 2.300: se dibuja punto a punto |

Así que un juego con cien sprites, unas cuantas líneas de texto y algo de aritmética por cada objeto usa una pequeña parte del fotograma. Los juegos de esta serie:

| Programa | CPU por fotograma, media | Peor fotograma |
|---|---|---|
| Catch (este capítulo) | 1,5% | 59%, el primerísimo fotograma (arranque) |
| Pong ([capítulo 10](10-tutorial-pong.es.md)) | 3,4% | 4,2% |
| Snake ([capítulo 11](11-tutorial-snake.es.md)) | 5,8% | 32% |
| Starfall ([capítulo 12](12-tutorial-scroller.es.md)) | 15% | 91%, el fotograma que carga un nivel |
| la demo de gráficos ([capítulo 7](07-graphics.es.md)) | 29% | sus muchos `CIRCLE` |

## Medir

`v32sim` ejecuta un cartucho sin ventana, más rápido que en tiempo real, y puede informar de cada fotograma. `--frame-stats=FILE` escribe una línea de números por fotograma en un archivo CSV e imprime un resumen:

```sh
$ v32sim -r -q --fast --max-frames=700 --input='START@30-31,RIGHT@40-200,DOWN@100-160' \
      --frame-stats=fs.csv bin/loop.v32
[frame-stats] 700 frames (first 0 skipped), csv fs.csv
[frame-stats] cpu: mean 1.48%  p95 1.51%  max 59.44%  frames at 100%: 0
[frame-stats] gpu: mean 5.88%  p95 6.66%  max 12.10%  frames at 100%: 0
[frame-stats] counter per frame         mean     p50     p95     p99     max        total
[frame-stats] gpu.draws                16.39      15      28      28      28        11472
...
[frame-stats] cpu.cycles             3697.06    3659    3771    3771  148606      2587942
```

- `--fast` ejecuta tan rápido como pueda la máquina anfitriona, y `--max-frames` detiene la ejecución.
- `--input` mantiene pulsados botones del mando en los fotogramas indicados: `START@30-31` pulsa START en los fotogramas 30 y 31, para que el guion pueda jugar. `--input2` hace lo mismo con el mando 2.
- El CSV tiene una fila por fotograma con, entre otras, `cycles`, `cpu_pct`, `gpu_pct` y `end`, que vale `w` cuando el fotograma terminó a tiempo y `b` cuando se pasó.
- `--screenshot-at=300 --screenshot-file=shot-%d.png` guarda la pantalla tras el fotograma 300.

La línea p95 importa más que la media: un juego que va bien de media pero va lento en uno de cada veinte fotogramas da tirones. El `max` también merece un vistazo; aquí es el primer fotograma, mientras el entorno de ejecución prepara la pantalla.

## Abaratar un fotograma

Cuando un fotograma va demasiado lento, mide primero, y luego:

1. **Haz menos por fotograma.** El trabajo que no cambia en cada fotograma (un mapa, una tabla, una cadena que mostrar) se puede hacer una vez, cuando cambia. El scroller convierte su mapa en números una vez por nivel, no una vez por fotograma.
2. **Dibuja menos.** Dibuja solo lo que está en pantalla; los bucles de `CIRCLE` y `PSET` son la forma cara de dibujar figuras, y un sprite con la misma figura es un solo dibujo.
3. **Usa enteros** donde no hagan falta fracciones (`DEFINT A-Z`).
4. **Evita trabajar con cadenas en los bucles**: `ASC(s$, n)` en lugar de `MID$`, y construye el texto una sola vez.
5. **Desactiva las comprobaciones** cuando el juego ya funcione bien: `--no-bounds-check` quita las comprobaciones de índices.
6. **Usa el gemelo optimizado** que crea el script de compilación con `v32opt`.

---

← [5. BASIC en Vircon32](05-basic-on-vircon32.es.md) · [Índice](README.es.md) · [7. Gráficos](07-graphics.es.md) →
