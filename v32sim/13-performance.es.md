[English](13-performance.md) | **Español** | [Français](13-performance.fr.md)

# 13. Rendimiento

Un fotograma de Vircon32 tiene dos presupuestos. La CPU dispone de **250.000 ciclos** por fotograma; un programa que no ha llegado a `wait` para entonces queda cortado, y el fotograma termina sin él ([Cómo se ejecuta un fotograma](../asmref.es.md#cómo-se-ejecuta-un-fotograma)). La GPU dispone de **2.073.600 píxeles** por fotograma, nueve pantallas; un dibujo que no cabe en lo que queda se descarta ([Presupuesto de píxeles de la GPU](../asmref.es.md#presupuesto-de-píxeles-de-la-gpu)). Un juego que se mantiene dentro de los dos funciona a 60 fotogramas por segundo en cualquier emulador. Uno que no, da tirones o pierde sprites, y a menudo solo en el momento más intenso del nivel más intenso.

El emulador oficial no puede decirte lo cerca que está un juego de cualquiera de los dos límites. v32sim cuenta los dos, fotograma a fotograma, y puede decir a qué código fueron los ciclos de la CPU. Este capítulo mide **Starfall** (el scroller) de la serie de v32as y el scroller de la serie de v32cc, y compara una compilación normal con su gemelo de v32opt.

Las órdenes se ejecutan desde la carpeta del juego, `v32as/examples/scroller` (construido como en el capítulo 12, `bin/scroller.v32` y el optimizado `bin/scrollerOpt.v32`), y todas usan la misma entrada: START en el fotograma 30 y luego A, el cañón, mantenido desde el fotograma 60 hasta el 1190. La sesión y el script de comparación están en [`examples/perf/`](examples/perf/).

## Contenido

- [Estadísticas por fotograma](#estadísticas-por-fotograma)
- [Cómo leer el resumen](#cómo-leer-el-resumen)
- [En qué gasta la GPU sus píxeles](#en-qué-gasta-la-gpu-sus-píxeles)
- [El archivo CSV](#el-archivo-csv)
- [Los contadores en una sesión](#los-contadores-en-una-sesión)
- [Adónde van los ciclos: el perfilador](#adónde-van-los-ciclos-el-perfilador)
- [Contar otros sucesos](#contar-otros-sucesos)
- [Guardar un perfil](#guardar-un-perfil)
- [Comparar dos compilaciones](#comparar-dos-compilaciones)
- [Resumen](#resumen)

## Estadísticas por fotograma

`--frame-stats=FILE` cuenta lo que hizo cada fotograma, escribe una fila CSV por fotograma en FILE e imprime un resumen en stderr cuando termina la ejecución:

```sh
$ v32sim -r -q --fast --max-frames=1200 --input='START@30,A@60-1190' \
    --frame-stats=sf.csv bin/scroller.v32 </dev/null
```

`-r -q --fast --max-frames` es la ejecución desatendida del capítulo 9: sin prompt, sin esperar al tiempo real (capítulo 14), parar tras 1200 fotogramas.

> [!NOTE]
> `--frame-stats FILE` con un espacio también funciona, pero si omites el nombre del archivo, la opción toma el *siguiente argumento* como su archivo. Antes de v32sim `20261204-dev`, `--frame-stats bin/scroller.v32` escribía el CSV encima del cartucho y ejecutaba la BIOS sola. Ahora v32sim se niega a escribir ninguna salida encima de un archivo de Vircon32, y se detiene antes de ejecutar:
>
> ```text
> $ v32sim -r -q --fast --max-frames=10 --frame-stats bin/scroller.v32
> [ERROR] --frame-stats 'bin/scroller.v32': that is a Vircon32 file (cartridge, BIOS, memory card, ROM, texture or sound), not an output file. Did you leave out the output file name? (--frame-stats=FILE)
> $ echo $?
> 1
> ```
>
> Escribir `--frame-stats=FILE`, con el `=`, hace imposible cometer el error, y por eso los capítulos escriben así las opciones de salida.

## Cómo leer el resumen

```text
[frame-stats] 1200 frames (first 0 skipped), csv sf.csv
[frame-stats] cpu: mean 3.01%  p95 4.05%  max 4.52%  frames at 100%: 0
[frame-stats] gpu: mean 34.30%  p95 36.16%  max 36.27%  frames at 100%: 0
[frame-stats] counter per frame         mean     p50     p95     p99     max        total
[frame-stats] gpu.draws                81.07      81     105     107     108        97281
[frame-stats] gpu.dropped               0.00       0       0       0       0            0
[frame-stats] gpu.clears                0.00       0       0       0       1            1
[frame-stats] gpu.tex_switches          2.97       3       3       3       3         3566
[frame-stats] gpu.region_switches      55.12      57      76      77      78        66149
[frame-stats] gpu.regions              19.85      20      22      23      24        23824
[frame-stats] spu.cmds                  0.15       0       1       1       3          184
[frame-stats] spu.plays                 0.15       0       1       1       3          183
[frame-stats] gpu.scaled_draws          0.21       0       0       8       8          248
[frame-stats] gpu.rotated_draws         0.00       0       0       0       0            0
[frame-stats] gpu.region_defs         455.29     444     588     594    3186       546342
[frame-stats] gpu.color_changes         4.11       4       6       6       7         4927
[frame-stats] gpu.blend_changes         0.00       0       0       0       0            0
[frame-stats] spu.assignments           0.15       0       1       1       3          184
[frame-stats] spu.param_writes          0.30       0       2       2       6          366
[frame-stats] bus.movs_words            0.00       0       0       0       0            0
[frame-stats] bus.sets_words            0.28       0       0       0     340          340
[frame-stats] bus.gamepad_reads         5.08       5       6       6       6         6101
[frame-stats] cpu.instructions       7522.78    7660   10133   10709   11311      9027336
[frame-stats] bus.memcard_accesses      0.00       0       0       0       0            0
[frame-stats] spu.channels_playing      2.14       2       4       5       6         2563
[frame-stats] cpu.cycles             7522.78    7660   10133   10709   11311      9027336
[frame-stats] gpu.pixels           711230.38  713768  749752  751096  752120    853476456
[frame-stats] 47 distinct regions drawn; by pixels charged (of 853361256):
...
```

Las dos primeras líneas son la respuesta a "¿cabe?". La línea de la CPU es el número de ciclos del fotograma como fracción de 250.000, y la de la GPU sus píxeles como fracción de 2.073.600. Cada una da la **media**, el **percentil 95** (el 95 % de los fotogramas cuestan esto o menos) y el **máximo**, y luego cuántos fotogramas llegaron al 100 %. Starfall usa alrededor del 3 % de su CPU y un tercio de su GPU, e incluso su peor fotograma está lejos de los dos límites. En un juego que va justo, el máximo y los fotogramas al 100 % son los números que hay que vigilar: una media puede parecer sana mientras un fotograma de cada cien se pasa.

La tabla que sigue es cada contador, por fotograma: media, mediana (p50), p95, p99, máximo y el total de la ejecución. Los que más usarás:

| Contador | Qué cuenta |
|---|---|
| `cpu.cycles` | los ciclos que ejecutó la CPU en este fotograma. Toda instrucción de Vircon32 tarda un ciclo, así que siempre es igual a `cpu.instructions` |
| `gpu.pixels` | los píxeles cargados a los dibujos y borrados del fotograma (un dibujo cuesta el área de su región, un 15 % más ampliado, un 25 % más girado), frente a la capacidad de 9 pantallas |
| `gpu.draws` | órdenes `GPUCommand_DrawRegion` |
| `gpu.dropped` | dibujos que la GPU se saltó porque se había agotado el presupuesto de píxeles. Cualquier valor distinto de 0 es un error visible |
| `gpu.clears` | órdenes `GPUCommand_ClearScreen`. Starfall borra una vez y después, en cada fotograma, pinta su fondo encima de toda la pantalla en lugar de borrar |
| `gpu.region_defs` | escrituras en los puertos que definen una región (`GPU_RegionMinX` y los demás). El 3186 del primer fotograma es Starfall definiendo todas sus regiones al arrancar |
| `gpu.tex_switches`, `gpu.region_switches` | cambios de la textura y de la región seleccionadas |
| `gpu.scaled_draws`, `gpu.rotated_draws` | dibujos con ampliación o rotación activadas (los 8 dibujos escalados son texto grande, dibujado con la orden ampliada) |
| `spu.plays`, `spu.channels_playing` | sonidos iniciados en este fotograma, y canales que suenan al final de él |
| `bus.movs_words`, `bus.sets_words` | palabras copiadas por `movs` y rellenadas por `sets` (el 340 es el `sets` de `_play_enter` que borra la RAM del nivel cuando empieza una partida) |
| `bus.gamepad_reads`, `bus.memcard_accesses` | lecturas de los puertos del mando, y accesos a la tarjeta de memoria |

La lista completa, con las definiciones exactas, está en el documento [PROFILING](https://github.com/wedge1020/v32sim/blob/main/docs/PROFILING.md) del proyecto v32sim.

`--frame-stats-skip=N` deja fuera del resumen los N primeros fotogramas (el logotipo de StandardBios, unos 250 fotogramas, no forma parte de tu juego; StubBios no tiene ninguno, y por eso aquí no se salta nada). El archivo CSV sigue teniendo todos los fotogramas.

## En qué gasta la GPU sus píxeles

El resumen termina con las regiones a las que se cargaron más píxeles, ocho por defecto (`--frame-stats-top=N` para más, `0` para ninguna):

```text
[frame-stats] 47 distinct regions drawn; by pixels charged (of 853361256):
[frame-stats]   tex:region        draws         pixels   share  dropped
[frame-stats]       1:1            2383      549043200   64.3%        0
[frame-stats]       1:2            2395      214592000   25.1%        0
[frame-stats]       0:1           19856       31769600    3.7%        0
[frame-stats]       0:2           17320       27712000    3.2%        0
[frame-stats]       0:3           12003       19204800    2.3%        0
[frame-stats]      -1:48           5707        1141400    0.1%        0
[frame-stats]       0:8            1072         840448    0.1%        0
[frame-stats]       0:7            1048         821632    0.1%        0
```

Una región se nombra por su textura y su número (`-1` es la fuente de la BIOS). La región 1 de la textura 1 es el campo de estrellas de Starfall: 549.043.200 píxeles en 2383 dibujos son 230.400 cada uno, una pantalla entera de 640 × 360. La región 2 son las montañas, una franja de 640 × 140. Cada capa se desplaza y se repite, así que `_draw_layer` la dibuja dos veces, una al lado de otra, en la mayoría de los fotogramas. Juntas, las dos capas son el **89 %** de todo lo que hace la GPU, mientras que la nave, los enemigos, los disparos y los tiles del suelo (textura 0) se reparten el resto.

Ahí es donde hay que mirar si Starfall llega a necesitar margen de GPU: no en los sprites, sino en los dos fondos de ancho completo. Todos los píxeles de una región cuentan, transparentes o no, así que una capa con grandes partes transparentes cuesta su rectángulo entero cada vez que se dibuja.

## El archivo CSV

```text
$ head -3 sf.csv
frame,cycles,cpu_pct,gpu_pixels,gpu_pct,end,draws,dropped,clears,tex_switches,region_switches,regions,spu_cmds,spu_plays,scaled_draws,rotated_draws,region_defs,color_changes,blend_changes,spu_assigns,spu_params,movs_words,sets_words,gamepad_reads,instructions,memcard_accesses,spu_playing
1,4587,1.83,115200,5.56,w,0,0,1,0,0,0,0,0,0,0,3186,0,0,1,0,0,0,0,4587,0,0
2,1873,0.75,359040,17.31,w,58,0,0,2,50,17,0,0,8,0,636,7,0,0,0,0,0,2,1873,0,0
```

Una fila por fotograma: los ciclos y su fracción, los píxeles y su fracción, y `end`, que es `w` para un fotograma que el programa terminó con `wait` y `b` para uno en el que antes se **agotó el presupuesto**. Una `b` es la versión de la CPU de un dibujo descartado: el programa seguía trabajando cuando terminó el fotograma. Después vienen los contadores, con sus nombres cortos de CSV.

Cualquier hoja de cálculo o herramienta de gráficas lo lee, y unas pocas líneas de shell responden a la mayoría de las preguntas. Los tres fotogramas más caros, por ciclos:

```sh
$ tail -n +2 sf.csv | sort -t, -k2,2nr | head -3 | cut -d, -f1-7
932,11311,4.52,750072,36.17,w,105
938,11103,4.44,751032,36.22,w,106
945,11064,4.43,747832,36.06,w,104
```

`--stats-format=json` escribe en su lugar JSON Lines: un objeto por fotograma con los nombres con puntos del resumen (`gpu.draws`, `cpu.cycles`), y una última línea con `"type":"summary"`.

## Los contadores en una sesión

Los mismos contadores se llevan en una sesión, donde puedes mirarlos en cualquier momento. `stats` muestra el último fotograma y la ejecución hasta ahora; `stats regions N`, las regiones más costosas; `stats reset` vuelve a empezar a contar. [`perf/budget.cmd`](examples/perf/budget.cmd) ejecuta el título y el comienzo de una partida, mira, y luego cuenta 60 fotogramas solo de juego:

```sh
$ v32sim -q --fast -C ../../../v32sim/examples/perf/budget.cmd \
    --input='START@30,A@60-1190' bin/scroller.v32
```

```text
stats: 300 frames; the last frame's counters, then the run's mean, p95 and maximum
  gpu.draws                    69   mean     61.44   p95      67   max      69
  gpu.dropped                   0   mean      0.00   p95       0   max       0
  ...
  cpu.cycles                 7458   mean   5539.53   p95    7358   max    7458
  gpu.pixels               693160   mean 673610.85   p95  690840   max  693160
  total_pixels          201968056   (pixels charged to the draws that were rendered)
39 distinct regions drawn; by pixels charged (of 201968056):
  tex:region        draws         pixels   share  dropped
      1:1             583      134323200   66.5%        0
      1:2             595       53312000   26.4%        0
      0:1            4556        7289600    3.6%        0
```

Tras el reinicio de la cuenta, tres líneas `expect stats` comprueban los 60 fotogramas de juego: ningún dibujo descartado, el percentil 95 de los ciclos por debajo de 25.000 (una décima parte del presupuesto) y más de 60 dibujos por fotograma de media. `expect stats NAME.AGG OP VALUE` acepta cualquier contador, por su nombre con puntos o por su nombre de CSV, y un agregado: `last` (el valor por defecto), `mean`, `min`, `max`, `p50`, `p95`, `p99` o `total`. Una comprobación que no se cumple falla como cualquier `expect` (capítulo 9), con el valor que encontró:

```text
[expect] FAILED: stats gpu.draws.mean > 100 (is 68.8833)
```

Así es como la prueba de Starfall del capítulo 12 vigila el presupuesto, con `expect stats gpu.dropped.max == 0`. `stats save FILE` escribe como CSV los contadores por fotograma de la sesión (`stats save FILE json` como JSON Lines), el mismo archivo que escribe `--frame-stats`.

## Adónde van los ciclos: el perfilador

Los contadores dicen cuánto; el perfilador dice *dónde*. `--profile-top=N` cuenta cuántas veces se ejecutó cada dirección de instrucción e imprime las N más activas cuando termina la ejecución:

```sh
$ v32sim -r -q --fast --max-frames=1200 --input='START@30,A@60-1190' \
    --profile-top=8 bin/scroller.v32 </dev/null
```

```text
# 9027336 instructions executed; hottest addresses:
0x20000EEC     210516   2.3%  _shots_vs_pool__enemy
0x20000EED     210516   2.3%  _shots_vs_pool__enemy
0x20000F0D     210490   2.3%  _shots_vs_pool__next_enemy
0x20000F0F     210490   2.3%  _shots_vs_pool__next_enemy
0x20000F11     210490   2.3%  _shots_vs_pool__next_enemy
0x20000F12     210490   2.3%  _shots_vs_pool__next_enemy
0x20000F13     210490   2.3%  _shots_vs_pool__next_enemy
0x200008C9     178704   2.0%  _draw_ground__tile
```

Todas las instrucciones de un bucle se ejecutan el mismo número de veces, así que un bucle caliente aparece como una serie de direcciones con la misma cuenta. La etiqueta es la más cercana anterior a la dirección, según los archivos de depuración; v32as escribe una etiqueta local como `.enemy` dentro de `_shots_vs_pool` como `_shots_vs_pool__enemy`.

Una lista de direcciones es precisa pero difícil de leer. `--profile-by=function` suma las direcciones que comparten etiqueta:

```sh
$ v32sim -r -q --fast --max-frames=1200 --input='START@30,A@60-1190' \
    --profile-by=function --profile-top=10 bin/scroller.v32 </dev/null
```

```text
# 9027336 instructions executed; hottest functions:
     1121784  12.4%     24 addresses  _touches  (from 0x20000E9D)
     1052450  11.7%      5 addresses  _shots_vs_pool__next_enemy  (from 0x20000F0D)
      992800  11.0%     10 addresses  _draw_ground__empty  (from 0x200008D1)
      840888   9.3%     18 addresses  _shots_vs_pool__enemy  (from 0x20000EEC)
      554124   6.1%      6 addresses  _draw_ground__tile  (from 0x200008C9)
      540860   6.0%     20 addresses  _tile_at  (from 0x200008EC)
      262515   2.9%     15 addresses  _sees  (from 0x20000939)
      249952   2.8%     15 addresses  _shots_vs_pool__next_shot  (from 0x20000F15)
      182826   2.0%     13 addresses  _draw_shots__next  (from 0x20000BB0)
      162258   1.8%     11 addresses  _update_shots__next  (from 0x20000B83)
```

Dos trozos de código se llevan casi el 60 % de la CPU:

- **Las colisiones** (`collide.asm`): `_shots_vs_pool` comprueba cada disparo vivo contra cada enemigo vivo de un tipo, y `_touches` es la comprobación de cajas a la que llama para cada pareja. Con el cañón pulsado siempre hay disparos en el aire, así que las parejas se acumulan: juntas, las etiquetas de `_shots_vs_pool` y `_touches` suponen alrededor del 36 % de todas las instrucciones. Ordenar los enemigos por x, o comprobar cada disparo solo contra los enemigos cercanos, sería lo que más lo reduciría.
- **El suelo** (`video.asm`): `_draw_ground` recorre 17 columnas del mapa de tiles de arriba abajo, en cada fotograma. `__empty` es el paso para un tile vacío, que no cuesta ninguna orden de la GPU pero sí instrucciones; hay más de esos (11,0 %) que de tiles dibujados (`__tile`, 6,1 %). `_tile_at`, la consulta al mapa que usan el código de colisiones y los enemigos, añade un 6 %.

Las dos cosas están bien al 3 % del presupuesto. Aun así, merece la pena perfilar un juego que cabe: te dice qué código será el problema cuando un nivel se cargue más, antes de que lo sea.

Las funciones de aquí son las propias etiquetas de la serie de v32as. Un cartucho construido con v32cc, v32lua o v32c++ tiene los nombres de función del código fuente (`draw_ground`, `shot_collide` en el scroller de v32cc de más abajo); uno construido con las herramientas oficiales tiene las etiquetas que dé su archivo de depuración (capítulo 7).

## Contar otros sucesos

Por defecto, el perfilador cuenta instrucciones. `--profile-event=KIND` cuenta otra cosa y la carga a la instrucción que la provocó:

| KIND | Cuenta |
|---|---|
| `instr` | instrucciones ejecutadas (el valor por defecto) |
| `cycles` | ciclos de la CPU (los mismos números que `instr` en esta máquina) |
| `gpu-draw` | órdenes de dibujo de la GPU |
| `gpu-portwrite` | escrituras en cualquier puerto de la GPU |
| `spu-write` | escrituras en puertos de la SPU |

¿Qué código emite los dibujos?

```sh
$ v32sim -r -q --fast --max-frames=1200 --input='START@30,A@60-1190' \
    --profile-by=function --profile-event=gpu-draw --profile-top=6 bin/scroller.v32 </dev/null
```

```text
# 97281 gpu-draw; hottest functions:
       49179  50.6%      1 addresses  _draw_ground__tile  (from 0x200008CF)
       16909  17.4%      1 addresses  _draw_text__char  (from 0x20000983)
       11430  11.7%      1 addresses  _draw_shots__next  (from 0x20000BC5)
        7008   7.2%      1 addresses  _draw_number__draw  (from 0x200009BB)
        4778   4.9%      2 addresses  _draw_layer  (from 0x20000881)
        3014   3.1%      1 addresses  _draw_hud__life  (from 0x20001095)
```

La mitad de las órdenes de dibujo son tiles del suelo, y el texto y los números del HUD son otra cuarta parte. Ponlo al lado de la tabla de regiones: los dos dibujos de `_draw_layer` por fotograma son el 5 % de las órdenes y el 89 % de los píxeles. Las órdenes y los píxeles son costes distintos, y un juego puede quedarse sin cualquiera de los dos.

## Guardar un perfil

`--profile-out=FILE` escribe el perfil completo cuando termina la ejecución (no necesita `--profile-top`):

```sh
$ v32sim -r -q --fast --max-frames=1200 --input='START@30,A@60-1190' \
    --profile-out=prof.txt bin/scroller.v32 </dev/null
$ head -4 prof.txt
# v32sim address profile v1
# cycles 9027336 frames 1200
0x10000004 1 __boot
0x10000006 1 __boot
```

Una línea por cada dirección que se ejecutó (1573 aquí, BIOS incluida): la dirección, la cuenta y la etiqueta. `--profile-by=function` suma también en este archivo las líneas por etiqueta, y `--profile-format=bin` escribe en su lugar una forma binaria compacta (`V32PROF1`, y luego parejas de dirección y cuenta de 32 bits). Ordenado por la segunda columna, el archivo es la lista de `--profile-top` sin límite de longitud:

```sh
$ sort -k2,2nr prof.txt | head -3
0x20000EEC 210516 _shots_vs_pool__enemy
0x20000EED 210516 _shots_vs_pool__enemy
0x20000F0D 210490 _shots_vs_pool__next_enemy
```

Para un programa cuyo código no está todo en el cartucho, como un programa que carga módulos en la RAM o uno en el que importa la parte de la BIOS, el script auxiliar `v32sim-addrprof.py` (el capítulo 2 dice dónde se instalan los scripts) pone nombre a las direcciones de un perfil con varios archivos de depuración, uno por región de memoria. En una sesión, `-p` activa el perfilador y la orden `profile` lo muestra en cualquier momento (`help profile`).

## Comparar dos compilaciones

v32opt reescribe el ensamblador de un programa para que se ejecute en menos ciclos, y no debería cambiar nada más. Los contadores pueden comprobar las dos mitades de esa afirmación. Ejecuta cada compilación con la misma entrada y compara después los dos archivos CSV con `v32sim-statdiff.py`, otro de los scripts auxiliares:

```sh
$ v32sim -r -q --fast --max-frames=1200 --input='START@30,A@60-1190' \
    --frame-stats=sfo.csv --frame-stats-top=0 bin/scrollerOpt.v32 </dev/null
$ v32sim-statdiff.py sf.csv sfo.csv --columns cycles,cpu_pct,gpu_pixels,draws,region_defs
frames: before 1200, after 1200
                             before: mean p95 max        after: mean p95 max      mean
cycles                    7522.78   10133   11311    7173.59    9308   10325     -4.6%
cpu_pct                      3.01       4       5       2.87       4       4     -4.6%
gpu_pixels              711230.38  749752  752120  711230.38  749752  752120     +0.0%
draws                       81.07     105     108      81.07     105     108     +0.0%
region_defs                455.29     588    3186     455.29     588    3186     +0.0%
```

Un 4,6 % menos de ciclos, y los mismos dibujos, píxeles y definiciones de región hasta el último: el juego optimizado dibuja exactamente lo mismo que el normal. (Una diferencia ahí significaría que las dos compilaciones se comportan de forma distinta. Las pruebas del capítulo 12, ejecutadas sobre las dos compilaciones, son la comprobación para eso). Starfall es ensamblador escrito a mano, con poco que pueda encontrar un optimizador.

C le da a v32opt más con lo que trabajar. El scroller de la serie de v32cc, en `v32cc/examples/scroller`, con su propia entrada (START, luego A mantenido y algo de dirección) durante 1500 fotogramas:

```text
cycles                   10740.32   20185   20739    8773.79   17105   17604    -18.3%
draws                       62.36     101     105      62.36     101     105     +0.0%
gpu_pixels              636613.05  864754  866306  636613.05  864754  866306     +0.0%
```

Los perfiles por función de las dos compilaciones muestran de dónde salió el 18 %:

```text
plain build                                         optimized build
  3585792  22.3%  80 addresses  draw_ground           3321123  25.2%  83 addresses  draw_ground
  2312063  14.4%  91 addresses  shot_collide          2096566  15.9%  93 addresses  shot_collide
   988295   6.1%  50 addresses  text_at               1122490   8.5%  61 addresses  text_at
   717147   4.5%  35 addresses  overlap                668253   5.1%  33 addresses  overlap
   639772   4.0%   7 addresses  select_region          532141   4.0%  56 addresses  shots_update
   615771   3.8%  59 addresses  shots_update           503429   3.8%  49 addresses  shots_draw
   569150   3.5%  10 addresses  draw_region_at         454791   3.5% 130 addresses  ship_collide
   551045   3.4%  48 addresses  shots_draw             410145   3.1%  50 addresses  world_collide
```

(Las dos listas de `--profile-top=8`, una al lado de la otra). `select_region` y `draw_region_at`, funciones pequeñas a las que se llama en cada dibujo, han desaparecido de la lista optimizada: v32opt las expandió en línea dentro de sus llamadoras, y por eso `text_at` ganó direcciones y una fracción mayor. Además, todas las funciones salieron más baratas en términos absolutos; `draw_ground` pasó de 3,59 a 3,32 millones de instrucciones.

[`perf/compare.sh`](examples/perf/compare.sh) hace las dos ejecuciones y la comparación en una sola orden, y `--fail-over` convierte la comparación en una prueba: sale con el código 1 cuando la media de los ciclos ha subido más del porcentaje indicado. Ejecútalo con las compilaciones intercambiadas, como si la optimizada fuera la compilación antigua y la normal un cambio sobre ella:

```sh
$ ../../../v32sim/examples/perf/compare.sh bin/scrollerOpt.v32 bin/scroller.v32
frames: before 1200, after 1200
                             before: mean p95 max        after: mean p95 max      mean
cycles                    7173.59    9308   10325    7522.78   10133   11311     +4.9%
gpu_pixels              711230.38  749752  752120  711230.38  749752  752120     +0.0%
draws                       81.07     105     108      81.07     105     108     +0.0%
[statdiff] FAILED: mean cycles rose 4.9% (limit 2.0%)
$ echo $?
1
```

En un script de compilación, esa línea detiene un cambio que hace más lento el juego antes de que alguien tenga que notarlo jugando. Las ejecuciones son repetibles (capítulo 12), así que la misma compilación da siempre los mismos números, y cualquier diferencia se debe al cambio.

## Resumen

| Para... | Usa |
|---|---|
| medir cada fotograma | `--frame-stats=FILE`: CSV por fotograma, resumen en stderr |
| ver la carga de CPU y GPU | las líneas `cpu:` y `gpu:` del resumen (fracción de 250.000 ciclos y de 2.073.600 píxeles) |
| encontrar fotogramas que se pasan del presupuesto | `end` = `b` en el CSV; `frames at 100%`; `gpu.dropped` |
| encontrar las regiones costosas | la tabla de regiones del resumen, `--frame-stats-top=N`, `stats regions N` |
| dejar fuera el logotipo de la BIOS | `--frame-stats-skip=250` con StandardBios |
| comprobar el presupuesto en una prueba | `expect stats gpu.dropped.max == 0`, `expect stats cpu.cycles.p95 < N` |
| encontrar el código caliente | `--profile-top=N`, `--profile-by=function` |
| averiguar quién dibuja o reproduce sonidos | `--profile-event=gpu-draw`, `spu-write` |
| conservar un perfil | `--profile-out=FILE`, `sort -k2,2nr` |
| comparar dos compilaciones | `--frame-stats` para cada una, `v32sim-statdiff.py`, `--fail-over PCT` |

Todas estas ejecuciones usaban `--fast`. El capítulo 14 trata de la velocidad: lo deprisa que ejecuta v32sim un juego, y cómo acortar las ejecuciones largas sin cambiar lo que calculan.

---

← [12. Probar un juego](12-testing-a-game.es.md) · [Índice](README.es.md) · [14. Velocidad](14-speed.es.md) →
