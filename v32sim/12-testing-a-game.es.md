[English](12-testing-a-game.md) | **Español** | [Français](12-testing-a-game.fr.md)

# 12. Probar un juego

Los capítulos 9 a 11 dieron las piezas: scripts por lotes que comprueban y fijan un código de salida, entrada por fotograma, capturas de pantalla y la pantalla de texto. Este capítulo las junta en una batería de pruebas para tres juegos de la serie de v32as, **Pong**, **Snake** y **Starfall** (el scroller). Después añade una prueba de humo que ejecuta todos los cartuchos de los tutoriales y comprueba cómo termina cada uno.

La batería está en [`examples/tests/`](examples/tests/):

| Archivo | Qué es |
|---|---|
| [`run-tests.sh`](examples/tests/run-tests.sh) | ejecuta todas las pruebas e imprime `PASS` o `FAIL` para cada una; el código de salida es el número de fallos |
| `pong/*.cmd`, `snake/*.cmd`, `starfall/*.cmd` | los scripts por lotes: qué ejecutar, qué comprobar |
| `golden/*.png` | las capturas de referencia |
| [`smoke.sh`](examples/tests/smoke.sh), [`smoke-expect.txt`](examples/tests/smoke-expect.txt) | la prueba de humo, y los cartuchos que deben fallar |

Primero hay que construir los juegos, en sus carpetas (`./Make.sh` tras v32as, como en el capítulo 10, o `make examples` en la raíz de v32ref). `make test` en la raíz de v32ref ejecuta la batería y luego la prueba de humo.

## Contenido

- [Qué probar](#qué-probar)
- [Hacer que las ejecuciones sean repetibles](#hacer-que-las-ejecuciones-sean-repetibles)
- [Una prueba es un script y un código de salida](#una-prueba-es-un-script-y-un-código-de-salida)
- [Pong: el título, dos jugadores, una partida perdida](#pong-el-título-dos-jugadores-una-partida-perdida)
- [Snake: comida, una pared y la tarjeta de memoria](#snake-comida-una-pared-y-la-tarjeta-de-memoria)
- [Starfall: disparar, perder y el presupuesto de la GPU](#starfall-disparar-perder-y-el-presupuesto-de-la-gpu)
- [Capturas de referencia](#capturas-de-referencia)
- [El ejecutor](#el-ejecutor)
- [Cuando una prueba falla](#cuando-una-prueba-falla)
- [Las mismas pruebas con otra compilación](#las-mismas-pruebas-con-otra-compilación)
- [Una prueba de humo para cada cartucho](#una-prueba-de-humo-para-cada-cartucho)
- [Resumen](#resumen)

## Qué probar

Un juego es difícil de probar desde fuera: las partes interesantes necesitan un jugador, y su resultado es una imagen. v32sim puede hacer de jugador y leer más que la imagen. Hay tres clases de comprobación, de la más barata a la más frágil:

1. **¿Llegó ahí el programa?** `--expect-reach LABEL` (capítulo 9): se marcó un punto, terminó la partida. Solo necesita las etiquetas y sobrevive a la mayoría de los cambios del juego.
2. **¿Es correcto el estado?** `expect` sobre palabras de RAM: la puntuación, las vidas, qué pantalla se muestra. Necesita la disposición de la RAM, que documentan los fuentes de los juegos.
3. **¿Se ve bien?** Una captura comparada byte a byte con otra que se sabe correcta. Detecta lo que las dos primeras no pueden (un sprite dibujado en el sitio equivocado, un color incorrecto), y falla ante *cualquier* cambio de la imagen, buscado o no.

Una buena batería tiene muchas de las dos primeras y unas pocas de la tercera.

## Hacer que las ejecuciones sean repetibles

Una prueba debe dar el mismo resultado cada vez. Una ejecución de v32sim con el mismo cartucho, la misma BIOS, las mismas opciones y la misma entrada es la misma ejecución, hasta el último ciclo y el último píxel, con una excepción: lo que el programa lee del mundo exterior. El capítulo 9 lo enumeró: la fecha y la hora (`--fixed-clock`), el contador de ciclos (`--fixed-cycles`) y un generador aleatorio que empieza en 1 en cada reinicio salvo que `--seed` diga otra cosa.

Los tres juegos son casos fáciles. Cada uno inicializa su generador aleatorio con `TIM_FrameCounter` al pulsar START, así que la misma entrada da la misma partida. Por eso también las pruebas usan StubBios: con StandardBios el contador de fotogramas va unos 250 fotogramas por delante en el momento de pulsar, la semilla es otra, y también lo son el sitio de la comida en Snake y los saques de Pong. La entrada cuenta fotogramas de cartucho, así que no cambia con la BIOS, pero la partida sí. Si una prueba tiene que funcionar con las dos BIOS, comprueba cosas que no dependan de la semilla, o dale al programa la misma semilla con `--seed` y un juego que no la vuelva a inicializar.

## Una prueba es un script y un código de salida

Cada prueba de la batería es una orden de v32sim que termina con el código 0 cuando todo va bien. La mayoría son sesiones por lotes (capítulo 9): `-q`, la entrada en la línea de órdenes (capítulo 10) y las órdenes en un archivo `.cmd` pasado con `-C`:

```sh
v32sim -q --fast --input='START@30,UP@40-80' -C pong/lose.cmd bin/pong.v32
```

La sesión se ejecuta, comprueba y se detiene en su primera comprobación fallida con el código 1. Cuando llega al final del archivo, se han superado todas las comprobaciones: código 0.

## Pong: el título, dos jugadores, una partida perdida

La RAM de Pong, según el principio de `pong.asm`: las palas en 0 y 1, la pelota de 2 a 5, luego `V_STATE` en 7 (0 título, 1 saque, 2 juego, 3 punto, 4 fin), `V_WINNER` en 9, las dos puntuaciones en 0x0B y 0x0C, `V_PLAYERS` en 0x0D. `label` da un nombre a cada palabra, así que las comprobaciones se leen como frases y un fallo nombra la palabra.

[`pong/title.cmd`](examples/tests/pong/title.cmd) comprueba la pantalla de título. Es el único sitio donde el texto de Pong está en la cuadrícula de la fuente (capítulo 11), y la prueba lo aprovecha:

```text
# Pong's title screen: one player is chosen, and nothing moves until START.
label 0x00000007 state
label 0x0000000D players
run 20
expect state == 0
expect players == 1
expect console "> 1 PLAYER <"
```

[`pong/two.cmd`](examples/tests/pong/two.cmd) es la ejecución a dos jugadores del capítulo 10, convertida en comprobaciones. Se ejecuta con `--input='DOWN@10,START@20,UP@30-49' --input2='DOWN@30-49'`:

```text
label 0x00000000 left_y
label 0x00000001 right_y
label 0x00000007 state
label 0x0000000D players
run 60
expect players == 2
expect state == 1
expect left_y == 28
expect right_y == 268
```

En el fotograma de consola 60, la partida todavía está en el saque (estado 1): la pelota espera 60 fotogramas en el centro.

[`pong/lose.cmd`](examples/tests/pong/lose.cmd) juega una partida entera. Con `--input='START@30,UP@40-80'`, la pala izquierda sube hasta arriba y se queda ahí, y el ordenador gana 7 a 0. La partida ha terminado (estado 4) antes del fotograma 2000:

```text
label 0x00000007 state
label 0x00000009 winner
label 0x0000000B score_left
label 0x0000000C score_right
run 2000
expect state == 4
expect winner == 2
expect score_left == 0
expect score_right == 7
```

Esta única prueba cubre el saque, la puntuación, la pala del ordenador, el final de una partida y el ganador. Una partida entera tarda unos 0,1 segundos con `--fast`.

La cuarta prueba de Pong es la línea única del capítulo 9, tal cual: `--expect-reach _award_point` con la misma entrada.

## Snake: comida, una pared y la tarjeta de memoria

Snake empieza con la cabeza en la casilla (11, 8), en dirección a la derecha, y avanza una casilla cada 10 fotogramas. Con START en el fotograma de cartucho 10, la primera comida aparece en la casilla (12, 0): justo encima de la casilla a la que llega la cabeza en su primer movimiento. Así que `UP@22-24`, entre el primer movimiento y el segundo, manda a la serpiente hacia arriba, hasta la comida, y luego contra la pared superior. (Se averiguó igual que el capítulo 10 averiguó la entrada de Pong: volcando la RAM, `--dump=17`, en unos cuantos fotogramas).

[`snake/eat.cmd`](examples/tests/snake/eat.cmd), ejecutado con `-M card.bin --input='START@10,UP@22-24'`:

```text
label 0x0000000A state
label 0x0000000C eaten
label 0x0000000D score
label 0x0000000E best
run 30
expect state == 1
run 100
expect eaten == 1
expect score == 10
expect best == 10
expect state == 2
```

Snake guarda su mejor puntuación en la tarjeta de memoria. `-M FILE` inserta una tarjeta, y v32sim vuelve a escribir en el archivo los cambios de la tarjeta. Así que una segunda ejecución con la misma tarjeta debe empezar con la mejor puntuación ya conocida. [`snake/best.cmd`](examples/tests/snake/best.cmd), con `-M card.bin` y sin entrada:

```text
label 0x0000000A state
label 0x0000000E best
run 5
expect state == 0
expect best == 10
```

Las dos pruebas dependen la una de la otra, y de partir de una tarjeta en blanco: el ejecutor crea una nueva cada vez con el `make_card.py` de la serie de v32as. Una tercera prueba, `snake/wall`, es `--expect-reach _game_over` solo con START: una serpiente que nunca gira choca con la pared derecha en el fotograma de consola 222.

## Starfall: disparar, perder y el presupuesto de la GPU

La RAM de Starfall empieza con `VAR_STATE` (0 título, 1 juego, 2 final), luego el contador de fotogramas, la puntuación en 3, las vidas en 4, el nivel y `VAR_WON` en 6 (consulta `defs.inc`).

[`starfall/fire.cmd`](examples/tests/starfall/fire.cmd), con `--input='START@30,A@60-600'` (el cañón dispara mientras se mantiene A):

```text
label 0x00000000 state
label 0x00000003 score
label 0x00000004 lives
run 400
expect state == 1
expect score > 0
expect lives == 3
expect stats gpu.dropped.max == 0
```

La última línea es una prueba de rendimiento. `stats` cuenta lo que hizo la GPU en cada fotograma. `gpu.dropped` es el número de dibujos descartados porque se agotó el presupuesto de píxeles del fotograma, y `.max` es su valor más alto en toda la ejecución. Un nivel que se vuelve demasiado cargado para la consola suspende esta prueba, aunque se vea bien en una captura de un momento tranquilo. Lo mismo vale para `cpu.cycles.max` y el presupuesto de la CPU de 250.000 ciclos por fotograma.

La puntuación se comprueba como `> 0` en lugar de un número exacto: una prueba que comprueba solo lo que quiere decir ("disparar suma puntos") no necesita cambios cuando una versión posterior da más puntos por enemigo.

[`starfall/idle.cmd`](examples/tests/starfall/idle.cmd), solo con START: una nave quieta pierde sus tres vidas, y la pantalla final dice GAME OVER (`VAR_WON` 0) antes del fotograma 1100.

## Capturas de referencia

En [`golden/`](examples/tests/golden/) se guardan cuatro pantallas: el título de Pong (fotograma de cartucho 10) y una partida (fotograma 120), Snake justo después de comer (fotograma 110) y Starfall en juego (fotograma 200). Cada prueba vuelve a tomar la misma captura y compara los archivos con `cmp`:

```sh
v32sim -r -q -x --fast --max-frames=210 --noextra --screenshot-at=200 --screenshot-file=out/starfall-play.png \
    --input='START@30,A@60-600' bin/scroller.v32 < /dev/null
cmp -s out/starfall-play.png golden/starfall-play.png
```

![golden/starfall-play.png: Starfall en el fotograma de cartucho 200, disparando](examples/tests/golden/starfall-play.png)

Comparar archivos PNG byte a byte funciona porque v32sim escribe los mismos bytes para los mismos píxeles, en cualquier host. `--noextra` se asegura de que una cuadrícula o unos contornos activados en otro sitio (un envoltorio de `V32SIM`, por ejemplo) no acaben en la imagen.

`./run-tests.sh --golden` vuelve a escribir las capturas de referencia. Ejecútalo solo después de mirar las imágenes nuevas: convierte el juego actual en la referencia, errores incluidos.

## El ejecutor

[`run-tests.sh`](examples/tests/run-tests.sh) es un script de shell corriente. Tres funciones hacen el trabajo:

- `check NAME STATUS COMMAND...` ejecuta una orden con su salida en `out/NAME.log`, y se supera si el código de salida es STATUS;
- `session NAME CART OPTIONS...` es `check` para `v32sim -q --fast OPTIONS -C NAME.cmd CART`;
- `shot NAME CART FRAME OPTIONS...` toma una captura y la compara con `golden/NAME.png`.

Las propias pruebas ocupan una línea cada una:

```sh
session pong/title "$PONG"
session pong/two   "$PONG" --input='DOWN@10,START@20,UP@30-49' --input2='DOWN@30-49'
session pong/lose  "$PONG" --input='START@30,UP@40-80'
check   pong/point 0 "$V32SIM" -r -q -x --fast --max-frames=600 --expect-reach _award_point \
                       --input='START@30,UP@40-80' "$PONG"
...
shot starfall-play "$STARFALL" 200 --input='START@30,A@60-600'
```

```text
$ ./run-tests.sh
PASS  pong/title
PASS  pong/two
PASS  pong/lose
PASS  pong/point
PASS  snake/wall
PASS  snake/eat
PASS  snake/best
PASS  starfall/fire
PASS  starfall/idle
PASS  shot-pong-title
PASS  shot-pong-play
PASS  shot-snake-eat
PASS  shot-starfall-play
13 passed, 0 failed
```

Toda la batería tarda alrededor de medio segundo. Su código de salida es el número de fallos, así que `make`, un gancho de git o un trabajo de integración continua pueden ejecutarla tal cual.

## Cuando una prueba falla

Un `expect` fallido nombra la palabra, el valor encontrado y el valor esperado, en stderr, que el ejecutor guarda en el registro y muestra. Aquí se ha cambiado `snake/best.cmd` para que espere una mejor puntuación de 20:

```text
FAIL  snake/best: exit status 1, expected 0
      [expect] FAILED: [0x0000000E] == 0x00000014 (the two sides are 0x0000000A and 0x00000014)
```

Una captura que difiere dice qué archivos hay que mirar:

```text
FAIL  shot-pong-title: out/pong-title.png differs from golden/pong-title.png
      [screenshot] frame 10: wrote out/pong-title.png
```

Para averiguar por qué, vuelve a ejecutar a mano la orden de la prueba, sin `-q`, y detente donde algo sale mal: un punto de ruptura (capítulo 5) en la rutina que debería haberse ejecutado, un punto de vigilancia (capítulo 5) sobre la palabra que tiene el valor incorrecto, `screengrid` y `highlight` (capítulo 11) sobre la captura. La prueba da la entrada y el fotograma exactos, que es casi todo lo que hace falta.

## Las mismas pruebas con otra compilación

Las pruebas usan etiquetas y direcciones de RAM, no direcciones de código. Así que también se superan con cualquier compilación del mismo código fuente que mantenga sus variables donde están. `OPT=Opt` las ejecuta sobre los gemelos optimizados (`pongOpt.v32` y los demás, de `make examples OPT=1`):

```text
$ OPT=Opt ./run-tests.sh | tail -n 1
13 passed, 0 failed
```

Las capturas también son iguales: v32opt cambió el código, no lo que dibuja. Este es un buen uso para una batería: cuando sale una versión nueva de un ensamblador, de un compilador o de un optimizador, las pruebas dicen si los juegos siguen jugando igual. `GAMES=DIR` dirige la batería a juegos construidos en otro sitio (con la misma disposición de RAM), y `V32SIM=PATH` a otro v32sim.

## Una prueba de humo para cada cartucho

Los tutoriales tienen cientos de cartuchos de ejemplo, y la mayoría no tiene nada que comprobar más allá de "se ejecuta". [`smoke.sh`](examples/tests/smoke.sh) ejecuta cada `bin/*.v32` de los ejemplos de v32as, v32cc y v32sim durante 300 fotogramas sin entrada, y mira el código de salida de `-x`: 0 (se detuvo) o 2 (seguía en marcha) están bien; 3, un error de la CPU, no.

Su primera ejecución encontró 20 fallos, y todos eran intencionados: los ejemplos de fallos del propio v32sim del capítulo 6, las demostraciones de la serie de v32as de errores de la CPU y de una tarjeta de memoria ausente, demostraciones del preprocesador que no son programas y se salen por su final, y una BIOS propia, que no es un cartucho en absoluto (código 21). Una prueba de humo necesita una lista de excepciones así, o se la ignora tras su primera ejecución en rojo. [`smoke-expect.txt`](examples/tests/smoke-expect.txt) da a cada una el código con el que debe terminar:

```text
# v32sim's crash examples (chapter 6): every one of them crashes on purpose
*/crash/bin/*.v32                       3
...
*/ch16-advanced/mybios/bin/bios.v32     21
```

Así, un ejemplo de fallo que deja de fallar también es un fallo.

```text
$ ./smoke.sh
399 cartridges, 0 failed
```

Una prueba que además se ejecuta con `--dirty-ram` ([capítulo 9](09-scripts-and-batch-mode.es.md#ejecuciones-que-se-repiten)) detecta un programa que cuenta con que la RAM esté a cero.

Tarda unos 20 segundos. Pásale carpetas para ejecutar solo esas (`./smoke.sh ../crash`), y `FRAMES=1000` para ejecuciones más largas.

## Resumen

| Para... | Usa |
|---|---|
| comprobar que se ejecuta una parte del programa | `--expect-reach LABEL` |
| comprobar el estado | un `.cmd` con `label`, `run N` y `expect`, ejecutado con `-q --input=... -C FILE` |
| probar una partida guardada en la tarjeta de memoria | dos ejecuciones con la misma `-M card.bin`, partiendo de una tarjeta en blanco |
| probar el presupuesto del fotograma | `expect stats gpu.dropped.max == 0`, `expect stats cpu.cycles.max < N` |
| comparar la pantalla con una referencia | `--screenshot-at=N --noextra` y luego `cmp` |
| mantener las ejecuciones repetibles | StubBios, entrada por script, `--seed`, `--fixed-clock`, `--fixed-cycles` |
| ejecutar todos los cartuchos | `smoke.sh`, con una lista de fallos esperados |

El capítulo 13 medirá en qué se va el fotograma de un juego: estadísticas por fotograma, costes de la GPU y el perfilador.

---

← [11. Ver la pantalla](11-seeing-the-screen.es.md) · [Índice](README.es.md) · [13. Rendimiento](13-performance.es.md) →
