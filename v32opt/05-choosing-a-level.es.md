[English](05-choosing-a-level.md) | **Español** | [Français](05-choosing-a-level.fr.md)

# 5. Elegir un nivel

> **Itinerario:** creador de juegos. Necesitas las herramientas del [capítulo 4](04-the-optimized-twin.es.md) y v32sim (basta con los capítulos 1 a 3 de la [serie de v32sim](../v32sim/README.es.md)). No hace falta leer ensamblador; los recuadros marcados *para lectores de ensamblador* se pueden saltar.

Los scripts generados optimizan con `-O3` a menos que digas otra cosa, y el [capítulo 4](04-the-optimized-twin.es.md) mostró que `-O3` no siempre da el gemelo más pequeño. Este capítulo mide lo que cada nivel les hace a cuatro juegos, en tamaño y en tiempo, y termina con una tabla que te dice qué nivel probar primero. También te da un script que hace las mismas mediciones para tu propio juego, para que dejes de adivinar.

## Contenido

- [Los niveles en una tabla](#los-niveles-en-una-tabla)
- [Dos cosas que medir](#dos-cosas-que-medir)
- [Un script que mide todos los niveles](#un-script-que-mide-todos-los-niveles)
- [Cuatro juegos, cinco compilaciones cada uno](#cuatro-juegos-cinco-compilaciones-cada-uno)
- [Lo que dicen las cifras](#lo-que-dicen-las-cifras)
- [El fotograma medio y el peor fotograma](#el-fotograma-medio-y-el-peor-fotograma)
- [¿Importa el tamaño?](#importa-el-tamaño)
- [¿Qué nivel?](#qué-nivel)
- [Resumen](#resumen)

## Los niveles en una tabla

Cada nivel hace todo lo que hace el anterior, y más (el [capítulo 1](01-introduction.es.md) tiene la versión de una frase de cada uno; la parte III muestra las pasadas en acción):

| Nivel | Qué añade | En una frase |
|---|---|---|
| `-O0` | nada | el valor por defecto del propio v32opt: no se optimiza nada |
| `-O1` | 17 pasadas de mirilla (peephole): pequeñas reescrituras locales de unas pocas instrucciones vecinas | seguro y rápido |
| `-O2` | análisis de funciones completas: valores comunes calculados una vez, código muerto eliminado, constantes plegadas, punteros de marco omitidos, variables mantenidas en registros | la elección habitual para la salida de un compilador |
| `-O3` | expansión en línea (inlining) de funciones pequeñas y transformaciones de bucles (inversión, desenrollado, reducción de fuerza, sacar el trabajo repetido) | el más rápido, y puede ser más grande |
| `-Os` | `-O3` sin las pasadas de bucle ni `peephole-repeat-imm` | lo más pequeño posible, casi igual de rápido |

`-L lua` añade las pasadas que conocen el entorno de ejecución de v32lua; no es un nivel, y los scripts de v32lua siempre lo añaden.

## Dos cosas que medir

El **tamaño** es el programa, el archivo `.vbin` que carga la consola. Es fácil de medir (`ls -l obj/*.vbin`) y es lo que comparó el [capítulo 4](04-the-optimized-twin.es.md).

El **tiempo** en Vircon32 son ciclos. La CPU ejecuta una instrucción por ciclo y tiene 250.000 ciclos para cada fotograma, sesenta fotogramas por segundo. Un juego que necesita más que eso en un fotograma se lo pierde, y el jugador ve un tirón. v32sim cuenta exactamente los ciclos de cada fotograma, así que el tiempo que tarda una compilación no es una estimación:

```sh
$ v32sim -q -r --fast --seed=1 --fixed-clock --max-frames=2026 \
    --frame-stats=fs.csv --input='Start@20-21' bin/pong.v32 </dev/null
```

`--frame-stats` escribe una fila CSV por fotograma, con los ciclos en la segunda columna. `--input` pulsa los botones, por fotograma, para que el juego se juegue de verdad (aquí START en el fotograma 20 del cartucho, que empieza una partida de un jugador sin que nadie toque la pala); `--seed` y `--fixed-clock` hacen que la ejecución sea siempre igual. Sin entrada estarías midiendo la pantalla de título.

Del CSV salen dos números: la **media** de ciclos por fotograma, que dice cuánto trabajo hace el juego en general, y el **máximo**, el fotograma más cargado, que dice cuánto se acerca alguna vez al límite de 250.000.

## Un script que mide todos los niveles

[`examples/ch05-levels/levels.sh`](examples/ch05-levels/levels.sh) hace todo eso para un juego: construye el cartucho normal y el gemelo en cada nivel (`V32OPT_FLAGS=LEVEL ./Make.sh`), ejecuta cada compilación en v32sim con la misma entrada e imprime una línea por compilación. Ejecútalo en la carpeta del juego, después de que el compilador haya escrito `Make.sh`:

```text
$ cd pong-cc                                           # a copy of ../v32cc/examples/pong
$ v32cc pong.c -o obj/pong.asm --rom-xml obj/pong.xml
$ sh ../levels.sh pong 'Up@50-50,Start@60-60' 10655
plain      18972 bytes   mean   2538   max   5361   sig 3364446670
-O1        18320 bytes   mean   2499   max   5322   sig 3364446670
-O2        17988 bytes   mean   2398   max   5214   sig 3364446670
-O3        17412 bytes   mean   1738   max   3827   sig 3364446670
-Os        17248 bytes   mean   1766   max   3975   sig 3364446670
```

Los tres argumentos son el nombre del cartucho, la entrada (aquí: UP en el fotograma 50 cambia el menú del título a DEMO, START en el fotograma 60 empieza una partida entre dos jugadores controlados por el ordenador) y el último fotograma que medir, contado desde el encendido (esta partida de demostración termina hacia el fotograma 10.655). Los primeros 260 fotogramas, el logotipo de la BIOS, se dejan fuera de las medias. Si tu v32sim necesita que le digan dónde está la BIOS, define antes `V32BIOS=/path/to/StandardBios.v32`.

La última columna, `sig`, es una suma de comprobación de lo que hizo cada ejecución, fotograma a fotograma: cuántas cosas dibujó, cuántos píxeles, cuántos sonidos inició. Las cinco son iguales, así que las cinco compilaciones jugaron la misma partida. El [capítulo 6](06-is-it-still-my-game.es.md) trata de esa columna; por ahora basta con saber que una firma distinta en algún nivel es una razón para mirar más de cerca antes de usar ese nivel.

## Cuatro juegos, cinco compilaciones cada uno

Los tres Pongs de las series de lenguajes, y el scroller de la serie de v32cc, un juego más grande con capas con desplazamiento, enemigos y disparos. Cada uno se midió con `levels.sh` y una entrada que juega una partida o un nivel entero:

| Juego | Entrada | Fotogramas |
|---|---|---|
| Pong en ensamblador ([v32as](../v32as/examples/pong/)) | `Start@20-21`: un jugador, que nunca se mueve; el ordenador gana 7–0 | 261–2025 |
| Pong en Lua ([v32lua](../v32lua/examples/pong/)) | lo mismo | 261–2025 |
| Pong en C ([v32cc](../v32cc/examples/pong/README.es.md)) | `Up@50-50,Start@60-60`: la demo, ordenador contra ordenador | 261–10655 |
| Scroller en C ([v32cc](../v32cc/examples/scroller/README.es.md)) | `START@100-102,A@110-1500,RIGHT@150-400,UP@420-470,DOWN@500-540`: disparar todo el rato, moverse | 261–1500 |

**Tamaño** (bytes del `.vbin`):

| Juego | normal | `-O1` | `-O2` | `-O3` | `-Os` |
|---|---|---|---|---|---|
| Pong, ensamblador | 4464 | 4460 | 4460 | 4468 | 4460 |
| Pong, Lua | 71380 | 66400 | 66168 | **67376** | 66364 |
| Pong, C | 18972 | 18320 | 17988 | 17412 | **17248** |
| Scroller, C | 28680 | 27976 | 27652 | 27320 | **26848** |

**Tiempo** (ciclos por fotograma, media / máximo):

| Juego | normal | `-O1` | `-O2` | `-O3` | `-Os` |
|---|---|---|---|---|---|
| Pong, ensamblador | 834 / 1438 | 834 / 1438 | 834 / 1438 | 833 / 1316 | 834 / 1438 |
| Pong, Lua | 4406 / 5463 | 4141 / 5135 | 4064 / 5053 | 4049 / 5003 | 4064 / 5046 |
| Pong, C | 2538 / 5361 | 2499 / 5322 | 2398 / 5214 | **1738 / 3827** | 1766 / 3975 |
| Scroller, C | 12509 / 20739 | 11933 / 19839 | 11852 / 19741 | **10281 / 17604** | 10690 / 18200 |

Cada compilación de cada juego tuvo la misma firma que su cartucho normal. (El Pong en ensamblador y el de Lua también tienen la misma firma entre sí: son adaptaciones de un mismo diseño y dibujan los mismos fotogramas).

Todo esto se ejecutó con v32opt `20270101-release`, v32as `20270101-release`, v32cc `20270101-release`, v32lua `20270101-release` y v32sim `20270101-release`.

## Lo que dicen las cifras

**Para C, el nivel que cuenta es `-O3`.** `-O1` y `-O2` quitan entre un 1 % y un 6 % de los ciclos. `-O3` quita un 31 % en Pong y un 18 % en el scroller. La diferencia es una pasada más que ninguna otra, `inline`, que pega las funciones pequeñas en los lugares que las llaman. Un juego en C llama a muchas funciones pequeñas (dibuja esto, lee ese mando, limita este valor), y en Vircon32 cada llamada cuesta un `call`, un `ret` y el trabajo de montar y desmontar un marco. Puedes ver las pasadas en acción con `-t`, que imprime cuántos cambios hizo cada pasada; para el Pong en C:

```text
$ v32opt -O2 -t obj/pong.asm -o /tmp/p.asm | tail -1
total:209
$ v32opt -O3 -t obj/pong.asm -o /tmp/p.asm | grep -E 'inline|loop|total'
inline:82
loop-invert:12
total:333
```

**`-Os` es casi igual de rápido, y el más pequeño.** Conserva la expansión en línea y prescinde de las pasadas de bucle, y en estos juegos los bucles no eran donde se iba el tiempo: `-Os` necesita alrededor de un 2 % (Pong) a un 4 % (scroller) más de ciclos que `-O3` y es la compilación más pequeña de todas.

**Para Lua, `-O2` ya consigue casi todo.** Los tres niveles superiores están a menos de un 0,4 % entre sí en ciclos, y `-O3` es el gemelo *más grande*, 1,2 KB más que `-O2`. La mayor parte de un programa de v32lua es su entorno de ejecución (tablas, cadenas, el asignador de memoria), y la mayoría de los cambios adicionales de `-O3` son en los bucles del entorno de ejecución (`loop-invert:71` en su `-t`, que cuenta instrucciones reescritas), bucles que Pong apenas ejecuta. Un juego en Lua que sí los ejecute mucho, por ejemplo ordenando una tabla grande en cada fotograma, puede sacar más de `-O3`; mídelo.

**Para el ensamblador escrito a mano, el nivel apenas importa.** El Pong en ensamblador se escribió teniendo en cuenta los costes, y v32opt encuentra poco. El único cambio de `-O3` que se nota está en el fotograma más cargado (1438 → 1316 ciclos), por el bucle que reescribió ([capítulo 4](04-the-optimized-twin.es.md#pong-de-tres-maneras)). Es el resultado habitual para un ensamblador escrito a mano con cuidado, y el [capítulo 17](17-writing-assembly-for-the-optimizer.es.md) trata de escribir ensamblador con el que v32opt *sí* pueda ayudar.

> [!NOTE]
> **Para lectores de ensamblador.** `inline` sustituye un `call` a una función lo bastante corta (y no recursiva) por el cuerpo de la función. Lo que hace que compense tanto aquí es lo que viene después: una vez que el cuerpo está en el llamador, la preparación del marco del llamado desaparece, `omit-frame-pointers` y las pasadas de mirilla limpian los movimientos de argumentos, y `dce` elimina las funciones a las que ya nadie llama. Por eso los totales de `-O3` y `-Os` saltan más que el recuento de `inline`. El [capítulo 13](13-inlining-and-loops.es.md#expansión-en-línea-inline) desmonta una llamada antes y después.

## El fotograma medio y el peor fotograma

La media dice cuánto trabajo hace el juego; el máximo dice si cabe. Un juego cuya media es de 120.000 ciclos pero cuyo fotograma más cargado es de 260.000 pierde un fotograma de vez en cuando, cada vez que llega ese momento de mucha carga: una explosión, una pantalla llena de enemigos, la carga de un nivel.

El optimizador suele quitar una parte parecida de ambos, como en las filas de C de arriba (Pong: −31 % la media, −29 % el máximo). Pero mira los dos, y cuando un juego está cerca del límite, mira primero el máximo: es el fotograma que notará el jugador. `--frame-stats` imprime en su resumen un recuento `frames at 100%`, los fotogramas que se quedaron sin ciclos ([capítulo 13 de v32sim](../v32sim/13-performance.es.md)); si un gemelo deja ese recuento en cero, ese nivel arregló un tirón.

Ninguno de los cuatro juegos de aquí está ni de lejos cerca del límite: el fotograma más cargado del scroller usa el 8 % del presupuesto, y el de Pong el 2 %. Para ellos la respuesta honesta es que cualquier nivel vale, y también merece la pena saberlo. El nivel empieza a importar cuando la columna `max` de tu propio juego se acerca a 250.000.

## ¿Importa el tamaño?

Menos de lo que podrías pensar, en esta consola. Vircon32 no tiene caché ni memoria lenta: una instrucción cuesta un ciclo esté donde esté, así que un programa más grande no es más lento por ser más grande, y la ROM del programa tiene sitio para mucho más que cualquiera de estos juegos. Un gemelo `-O3` más grande que ejecuta menos ciclos es sencillamente el más rápido.

Vale la pena vigilar el tamaño en dos casos. El primero es cuando estás midiendo y los niveles empatan en ciclos, como pasa con los de Lua: entonces la compilación más pequeña es la mejor, porque no gana nada con sus bytes de más. El segundo es cuando el tamaño cambia mucho, y el [capítulo 9](09-reading-the-output.es.md) muestra cómo investigarlo: un `-O3` inesperadamente grande suele significar bucles desenrollados, y una compilación inesperadamente pequeña en cualquier nivel puede significar que v32opt eliminó código que creía inalcanzable, lo que merece una prueba en v32sim ([capítulo 7](07-when-something-breaks.es.md)).

## ¿Qué nivel?

| Tu juego es | Prueba primero | Después |
|---|---|---|
| C, compilado por v32cc o por el `compile` oficial | `-O3` (el valor por defecto) | `-Os` si lo quieres más pequeño y los ciclos apenas cambian |
| Lua, compilado por v32lua | `-O2` (`V32OPT_FLAGS=-O2`) | `-O3` solo si `levels.sh` muestra que ahorra ciclos en *tu* juego |
| ensamblador escrito a mano | `-O1` o ninguno | mide: las ganancias son pequeñas, y el riesgo con los trucos escritos a mano es mayor ([capítulo 7](07-when-something-breaks.es.md)) |
| cualquiera, y algo parece ir mal en el gemelo | `-O1` | luego los niveles superiores, de uno en uno ([capítulo 7](07-when-something-breaks.es.md)) |
| cualquiera, y solo quieres el cartucho más pequeño | `-Os` | |

Y la regla que acompaña a cada línea de la tabla: **mide tu propio juego.** Estos cuatro juegos son pequeños y no se escribieron para poner a prueba el optimizador. `levels.sh` con un script de entrada que juegue a tu juego durante un minuto tarda menos en ejecutarse que en leerse este capítulo, y te habla del programa que vas a publicar.

> [!TIP]
> Para que `levels.sh` signifique algo, la entrada tiene que llegar a la parte del juego que más trabaja: empezar la partida, llegar al nivel cargado, disparar. La opción `--screenshot-at` de v32sim ([la serie de v32sim](../v32sim/README.es.md)) te permite comprobar que el script llegó adonde querías.

## Resumen

- Un nivel es un conjunto de pasadas: `-O1` mirilla, `-O2` añade el análisis de funciones completas, `-O3` añade la expansión en línea y las pasadas de bucle, `-Os` es `-O3` sin las pasadas de bucle.
- Mide el tamaño con el `.vbin` y el tiempo con el `--frame-stats` de v32sim y una `--input` guionizada: la media de ciclos por fotograma, y el fotograma más cargado.
- `levels.sh` construye y mide todos los niveles con un solo comando; la columna `sig` muestra si todas las compilaciones hicieron lo mismo.
- En estos juegos: para C, `-O3` ahorró entre el 18 y el 31 % de los ciclos y `-Os` casi lo mismo con el tamaño más pequeño; para Lua, `-O2` consiguió casi todo y `-O3` solo añadió tamaño; para el ensamblador escrito a mano, no cambió gran cosa.
- En Vircon32 un programa más grande no es un programa más lento; elige por ciclos, y por tamaño solo cuando los ciclos empaten.

| Quieres | Haz |
|---|---|
| construir y medir todos los niveles | `sh levels.sh NAME 'INPUT' LASTFRAME` en la carpeta del juego |
| un nivel, una ejecución | `V32OPT_FLAGS=-O2 ./Make.sh`, y después `v32sim -q -r --fast --frame-stats=fs.csv --input='...' bin/NAMEOpt.v32` |
| cuántos cambios hizo cada pasada | `v32opt -O3 -t obj/NAME.asm -o /tmp/x.asm` |
| fotogramas que se quedaron sin ciclos | `frames at 100%` en el resumen de `--frame-stats` |

Anterior: [El gemelo optimizado](04-the-optimized-twin.es.md) · Arriba: [Índice](README.es.md) · Siguiente: [¿Sigue siendo mi juego?](06-is-it-still-my-game.es.md)
