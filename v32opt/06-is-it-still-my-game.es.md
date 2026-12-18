[English](06-is-it-still-my-game.md) | **Español** | [Français](06-is-it-still-my-game.fr.md)

# 6. ¿Sigue siendo mi juego?

> **Itinerario:** creador de juegos. Necesitas las herramientas del [capítulo 4](04-the-optimized-twin.es.md) y v32sim. No hace falta leer ensamblador.

La única regla de v32opt es que el programa optimizado hace lo que hacía el original ([capítulo 1](01-introduction.es.md)). Este capítulo trata de comprobarlo para tu propio juego, sin leer una sola línea de ensamblador: juega a ambos cartuchos, y después deja que v32sim los ejecute uno junto al otro con los mismos botones y el mismo reloj, y compara lo que hicieron, fotograma a fotograma. También muestra el único tipo de diferencia que es *esperable*: un gemelo lo bastante rápido para no quedarse atrás donde el cartucho normal pierde fotogramas.

## Contenido

- [Juega a ambos](#juega-a-ambos)
- [La misma ejecución, dos veces](#la-misma-ejecución-dos-veces)
- [Comparar lo que se dibujó y se reprodujo](#comparar-lo-que-se-dibujó-y-se-reprodujo)
- [Comparar capturas de pantalla](#comparar-capturas-de-pantalla)
- [La diferencia esperable: fotogramas perdidos](#la-diferencia-esperable-fotogramas-perdidos)
- [Entrada en un juego que pierde fotogramas](#entrada-en-un-juego-que-pierde-fotogramas)
- [Una diferencia real](#una-diferencia-real)
- [Resumen](#resumen)

## Juega a ambos

La prueba más sencilla es la que la compilación ya dejó preparada: `bin/NAME.v32` y `bin/NAMEOpt.v32` uno junto al otro. Carga cada uno en el emulador de Vircon32 y juega el mismo tramo del juego, con la barra de título diciéndote cuál es cuál (`... [optimized]`). Busca cualquier cosa que no sea igual: un sprite en un lugar equivocado, un sonido que no suena, una puntuación que cuenta de otra forma, un nivel que no termina.

Hazlo; así es como notarás las cosas que ningún contador mide, como un juego que *se siente* distinto. Pero tiene dos puntos débiles: no puedes pulsar los botones dos veces exactamente en los mismos momentos, y una diferencia que aparece una vez cada diez minutos es fácil de pasar por alto. El resto del capítulo elimina ambos. (Para este capítulo no se ejecutó el propio emulador; todo lo que sigue es v32sim).

## La misma ejecución, dos veces

v32sim ejecuta un cartucho sin ventana y puede hacer que cada ejecución sea idéntica:

| Opción | Hace que sea igual cada vez |
|---|---|
| `--input='Start@20-21,Left@100-160'` | los botones: mantenidos en estos fotogramas del cartucho (el fotograma 0 es el primero del cartucho, después de la BIOS) |
| `--seed=1` | el generador de números aleatorios de la consola |
| `--fixed-clock` | la fecha y la hora que lee el cartucho |
| `--fast` | nada, pero la ejecución ya no espera al tiempo real |

Ejecuta ambos cartuchos con las mismas opciones y recibirán exactamente las mismas entradas en exactamente los mismos fotogramas. Si el programa optimizado hace lo que hace el normal, todo lo que muestran y reproducen es igual. El [capítulo 5](05-choosing-a-level.es.md) ya usó esto: la columna `sig` de `levels.sh` era una suma de comprobación de lo que cada ejecución dibujó y reprodujo, y era la misma para cada nivel de cada juego.

## Comparar lo que se dibujó y se reprodujo

Una suma de comprobación dice *si* hay diferencias; para saber *dónde*, compara las ejecuciones fotograma a fotograma. [`examples/ch06-compare/compare.sh`](examples/ch06-compare/compare.sh) lo hace. Ejecuta ambos cartuchos con el `--frame-stats` de v32sim (una fila CSV por fotograma) y compara tres recuentos en cada fotograma: cosas dibujadas, píxeles dibujados, sonidos iniciados. Para la partida de demostración del Pong en C ([capítulo 5](05-choosing-a-level.es.md#cuatro-juegos-cinco-compilaciones-cada-uno)):

```text
$ sh compare.sh bin/pong.v32 bin/pongOpt.v32 10700 'Up@50-50,Start@60-60'
a: bin/pong.v32: 10700 frames, 0 out of cycles
b: bin/pongOpt.v32: 10700 frames, 0 out of cycles
frame by frame: the same in all 10700 frames
```

Tres minutos de una partida de ordenador contra ordenador, con 74 golpes de pala, 66 rebotes en las paredes y 11 puntos (el [capítulo 10 de v32cc](../v32cc/10-tutorial-pong.es.md#de-verdad-se-puede-jugar-un-partido-con-guion) los contó), y ni un solo fotograma difiere en lo que dibujó o reprodujo. Cualquier cambio en la trayectoria de la pelota cambiaría cuándo empiezan los sonidos y cuándo se dibuja la puntuación, así que es una comprobación más sólida de lo que parece.

Pero los recuentos no pueden ver *dónde* se dibujó algo: un sprite tres píxeles más a la izquierda tiene el mismo número de píxeles. Para eso, compara imágenes.

> [!TIP]
> Define `V32BIOS=/path/to/StandardBios.v32` antes de ejecutar `compare.sh` (o `levels.sh`) si tu v32sim necesita que le digan dónde está la BIOS. Ambos scripts la pasan como `-B`.

## Comparar capturas de pantalla

`--screenshot-at` guarda la pantalla en los fotogramas que indiques (contados desde el primero del cartucho, como `--input`). Dos ejecuciones, los mismos fotogramas, y `cmp` dice si los archivos son iguales:

```sh
$ v32sim -q -r --fast --seed=1 --fixed-clock --max-frames=1000 --input='Start@20-21' \
    --screenshot-at=100,300,500 --screenshot-file=plain-%d.png bin/pong.v32 </dev/null
$ v32sim -q -r --fast --seed=1 --fixed-clock --max-frames=1000 --input='Start@20-21' \
    --screenshot-at=100,300,500 --screenshot-file=opt-%d.png bin/pongOpt.v32 </dev/null
$ for f in 100 300 500; do cmp -s plain-$f.png opt-$f.png && echo "$f same" || echo "$f DIFFERENT"; done
100 same
300 same
500 same
```

(Ese era el Pong en ensamblador, una partida de un jugador con el jugador quieto).

v32sim escribe el mismo PNG para la misma pantalla, así que archivos idénticos significan imágenes idénticas. Elige fotogramas que muestren algo: la pelota en juego, un momento de mucha acción, la puntuación, el final del nivel. Cuando un fotograma difiera, mira las dos imágenes; la mayoría de los visores de imágenes pueden mostrar dos archivos uno al lado del otro, y la diferencia suele ser evidente cuando sabes en qué fotograma mirar.

## La diferencia esperable: fotogramas perdidos

Este es un programa cuyos dos cartuchos *no* coinciden fotograma a fotograma, y ambos son correctos. [`examples/ch06-compare/busy.c`](examples/ch06-compare/busy.c) mueve la letra O por la pantalla, 4 píxeles en cada vuelta de su bucle, y cada 30 vueltas además hace un cálculo grande:

```c
while( 1 )
{
    if( pass % 30 == 29 )
        big_calculation();

    clear_screen( color_black );
    print_at( x, 170, "O" );
    x = (x + 4) % 640;
    pass++;
    end_frame();
}
```

Compílalo con la receta habitual, en la carpeta del ejemplo:

```sh
$ v32cc busy.c -o obj/busy.asm --rom-xml obj/busy.xml && ./Make.sh
$ sh compare.sh bin/busy.v32 bin/busyOpt.v32 600
a: bin/busy.v32: 600 frames, 11 out of cycles
b: bin/busyOpt.v32: 600 frames, 0 out of cycles
frame by frame: first difference at frame 280
pass by pass:   the same (up to the shorter of the two): the same frames, shown at different times
```

El cartucho normal **se quedó sin ciclos** 11 veces en 600 fotogramas; el gemelo nunca. Las estadísticas de fotogramas muestran por qué (`v32sim ... --frame-stats=busy.csv bin/busy.v32`, y después las filas alrededor del fotograma 280):

```text
frame,cycles,cpu_pct,gpu_pixels,gpu_pct,end
279,117,0.05,115400,5.57,w
280,250000,100.00,0,0.00,b
281,38129,15.25,115400,5.57,w
```

En la compilación normal, la vuelta con el cálculo grande necesita 288.129 ciclos, más que los 250.000 de un fotograma. El fotograma 280 termina mientras el programa sigue calculando (`end` es `b`, se agotó el presupuesto, y no se dibujó nada), y la pantalla se dibuja en el fotograma 281. En el gemelo la misma vuelta necesita 204.082 ciclos, sobre todo porque `inline` pegó la pequeña función `mix` dentro del bucle que la llama 12.000 veces, y toda la vuelta cabe en el fotograma 280. A partir de ahí el cartucho normal va un fotograma por detrás, y uno más después de cada cálculo grande.

La segunda línea de `compare.sh` es la que te dice que esto no es un error. Además de comparar el fotograma 1 con el fotograma 1, alinea las *vueltas*: cada fotograma que el programa terminó, con el trabajo de un fotograma que se quedó sin ciclos sumado al fotograma que lo terminó. Vuelta a vuelta, ambos cartuchos dibujaron y reprodujeron lo mismo. Solo lo dibujaron en momentos distintos.

Las capturas de pantalla muestran lo mismo:

```text
$ v32sim -q -r --fast --fixed-clock --max-frames=500 --screenshot-at=150,155 \
    --screenshot-file=plain-%d.png bin/busy.v32 </dev/null
[screenshot] frame 150: wrote plain-150.png
[screenshot] frame 155: wrote plain-155.png
$ v32sim -q -r --fast --fixed-clock --max-frames=500 --screenshot-at=150 \
    --screenshot-file=opt-%d.png bin/busyOpt.v32 </dev/null
[screenshot] frame 150: wrote opt-150.png
$ cmp plain-150.png opt-150.png
plain-150.png opt-150.png differ: char 334169, line 4
$ cmp plain-155.png opt-150.png && echo identical
identical
```

En el fotograma 150 la O del cartucho normal está en x = 585, y la del gemelo en x = 601: cuatro vueltas por detrás. Cinco fotogramas después el cartucho normal llega exactamente a la imagen del gemelo.

Esto es el gemelo haciendo su trabajo. Un juego que se queda sin ciclos da tirones, y la compilación optimizada, que necesita menos ciclos, da menos tirones o ninguno. Dos cosas dicen que se trata de esto y no de un error:

- la ejecución normal tiene fotogramas que se quedaron sin ciclos (`out of cycles` arriba, `frames at 100%` en el resumen de v32sim, `b` en el CSV) donde la del gemelo no, y la primera diferencia está en uno de esos fotogramas;
- vuelta a vuelta, o comparando una captura con otra un poco posterior, las dos coinciden.

Un juego que nunca se queda sin ciclos en ninguna de las dos compilaciones, como todos los Pongs del [capítulo 5](05-choosing-a-level.es.md), no tiene esa excusa: sus dos ejecuciones deben coincidir fotograma a fotograma.

## Entrada en un juego que pierde fotogramas

La entrada guionizada se da por fotograma, y eso tiene una consecuencia para un juego como `busy.c`. Si el cartucho normal va cuatro fotogramas por detrás cuando `--input` pulsa un botón, la pulsación llega en un momento distinto del *juego* en las dos ejecuciones: el gemelo la ve durante una vuelta, el cartucho normal durante otra. A partir de ahí los dos juegos pueden ir por caminos realmente distintos (un salto que empezó antes, un disparo que acertó o falló), y ninguno está mal.

Así que, cuando el cartucho normal pierda fotogramas, compara las dos ejecuciones solo hasta el primer fotograma perdido, o compara sin entrada, o mide la comparación frente al *propio* comportamiento del cartucho normal en una segunda ejecución. (Esta consecuencia se deduce de cómo funciona `--input`; no se probó aquí con un juego, porque ninguno de los juegos de las series pierde fotogramas). Lo mismo ocurre cuando juegas a ambos en el emulador: un juego que da tirones en una compilación también se juega un poco distinto en tus manos.

## Una diferencia real

El aspecto de un error en la compilación optimizada es de otra naturaleza: no los mismos fotogramas con retraso, sino fotogramas que no son iguales en absoluto. Un sprite en otro lugar en la comparación vuelta a vuelta, un sonido que una compilación reproduce y la otra nunca, una pantalla que la compilación normal nunca muestra. En palabras de `compare.sh`, `pass by pass: first difference at finished frame N` (con los números de fotograma de ambas ejecuciones), y capturas de esos fotogramas que no coinciden con ningún fotograma cercano.

Cuando veas eso:

1. Quédate con el cartucho normal: publícalo, o compila con `NO_OPT=1`, hasta que sepas más.
2. Prueba un nivel más bajo (`V32OPT_FLAGS=-O2 ./Make.sh`, y después `-O1`) y vuelve a comparar. El nivel en el que aparece la diferencia reduce la búsqueda a sus pasadas.
3. Lee el [capítulo 7](07-when-something-breaks.es.md), que va de ese nivel a la pasada concreta, y de la pasada al cambio concreto, con `-fno-NAME`, `--trigger-max` y `-d`, y termina con un informe de error con el que el proyecto v32opt puede trabajar.

También merece la pena echar antes un vistazo a tu propio código. Una diferencia puede deberse a código que lee memoria que nunca escribió, o que depende de cuánto tarda algo: el optimizador puede cambiar ambas cosas, y la compilación normal solo funcionaba por suerte. El [capítulo 7](07-when-something-breaks.es.md) muestra cómo distinguir los dos casos.

## Resumen

- Juega a ambos cartuchos; después compáralos en v32sim, donde la entrada (`--input`), los números aleatorios (`--seed`) y el reloj (`--fixed-clock`) son los mismos en ambas ejecuciones.
- `compare.sh A.v32 B.v32 FRAMES 'INPUT'` compara lo que cada fotograma dibujó y reprodujo, y encuentra el primer fotograma que difiere. Los recuentos no ven posiciones: compara capturas (`--screenshot-at`, y después `cmp`) de los fotogramas que importan.
- Un juego que nunca se queda sin ciclos debe coincidir fotograma a fotograma. La partida de demostración de Pong lo hizo, durante 10.700 fotogramas.
- La diferencia esperable: la compilación normal se queda sin ciclos (fotogramas `b`) donde el gemelo no, y se queda atrás. Vuelta a vuelta, y comparando una captura con otra posterior, las dos siguen coincidiendo.
- Con fotogramas perdidos, la entrada guionizada llega a los dos juegos en momentos distintos, así que compara hasta el primer fotograma perdido.
- Una diferencia real son fotogramas que no coinciden en ningún momento. Quédate con la compilación normal, prueba niveles más bajos y ve al capítulo 7.

| Quieres | Haz |
|---|---|
| la misma ejecución dos veces | `v32sim -q -r --fast --seed=1 --fixed-clock --input='...' CART </dev/null` |
| comparar dos cartuchos, fotograma a fotograma y vuelta a vuelta | `sh compare.sh bin/NAME.v32 bin/NAMEOpt.v32 FRAMES 'INPUT'` |
| comparar imágenes | `--screenshot-at=100,300 --screenshot-file=a-%d.png`, y después `cmp` |
| encontrar fotogramas que se quedaron sin ciclos | `end` = `b` en el CSV de `--frame-stats`; `frames at 100%` en el resumen |

Anterior: [Elegir un nivel](05-choosing-a-level.es.md) · Arriba: [Índice](README.es.md) · Siguiente: [Cuando algo se rompe](07-when-something-breaks.es.md)
