[English](17-the-toolbox-and-the-oracle.md) | **Español** | [Français](17-the-toolbox-and-the-oracle.fr.md)

# 17. La caja de herramientas y el oráculo

v32sim trae una carpeta de scripts auxiliares y las fuentes de un segundo conjunto de programas, las **herramientas oráculo**. Estas ejecutan tu cartucho sobre la propia lógica de consola del emulador de Vircon32, compilada sin cambios y sin ventana. Este capítulo cubre ambas cosas:

- **La caja de herramientas.** Scripts que compilan un cartucho con archivos de depuración, ejecutan un cartucho que se comprueba a sí mismo, leen una variable tras N fotogramas, ejecutan una carpeta entera de cartuchos y convierten scripts de entrada del formato de una herramienta al de otra.
- **El oráculo.** Compilar las herramientas, ejecutar un cartucho con ellas y comparar lo que dicen con lo que dice v32sim: RAM, capturas de pantalla y trazas de la GPU.
- **Cuando v32sim y el emulador no están de acuerdo.** Un procedimiento para decidir quién se equivoca.
- **Informar de un fallo**, usando como ejemplos los tres fallos de v32sim que se encontraron al escribir esta serie.

Los ejemplos están en [`examples/toolbox/`](examples/toolbox/): un cartucho en C que se comprueba a sí mismo (`selftest.c`), un programa en ensamblador con algunos desplazamientos poco habituales (`shift.asm`) y un script de entrada para Pong. [`build.sh`](examples/toolbox/build.sh) los compila (`make` allí hace lo mismo). También se usan el Pong, el Snake y el Starfall de la serie de v32as, compilados como en el capítulo 12.

> [!NOTE]
> Este capítulo necesita **v32sim `20261204-dev`** o posterior. Antes de esa versión, las herramientas oráculo no se podían compilar desde un v32sim instalado, y los scripts exigían un `StandardBios.v32` incluso cuando el propio v32sim tenía una BIOS. Ambas cosas se corrigieron mientras se escribía este capítulo ([más abajo](#informar-de-un-fallo)).

## Contenido

- [Dónde están las herramientas](#dónde-están-las-herramientas)
- [Compilar un cartucho con archivos de depuración: v32mkcart.sh](#compilar-un-cartucho-con-archivos-de-depuración-v32mkcartsh)
- [Cartuchos que se comprueban a sí mismos: v32sim-selfcheck.sh](#cartuchos-que-se-comprueban-a-sí-mismos-v32sim-selfchecksh)
- [Leer una variable: v32sim-peek.sh](#leer-una-variable-v32sim-peeksh)
- [Muchos cartuchos a la vez: v32sim-corpus.py](#muchos-cartuchos-a-la-vez-v32sim-corpuspy)
- [Los demás scripts](#los-demás-scripts)
- [El oráculo](#el-oráculo)
- [Compilar las herramientas oráculo](#compilar-las-herramientas-oráculo)
- [Ejecutar un cartucho en el oráculo: v32orun](#ejecutar-un-cartucho-en-el-oráculo-v32orun)
- [Comparar la RAM: refrun](#comparar-la-ram-refrun)
- [Comparar la pantalla: v32shot](#comparar-la-pantalla-v32shot)
- [Comparar la GPU: v32gpureplay](#comparar-la-gpu-v32gpureplay)
- [Cuando v32sim y el emulador no están de acuerdo](#cuando-v32sim-y-el-emulador-no-están-de-acuerdo)
- [Informar de un fallo](#informar-de-un-fallo)
- [Resumen](#resumen)

## Dónde están las herramientas

Los scripts están en la carpeta `tools/` de v32sim. Dónde acaba esa carpeta depende de cómo se instaló v32sim (capítulo 2):

| Instalado con | Las herramientas están en |
|---|---|
| un zip de versión descomprimido en `/usr/local/Vircon32/v32tools` | `/usr/local/Vircon32/v32tools/tools/v32sim/` |
| `make install` | `~/.local/lib/v32sim/tools/` |
| `make sysinstall` | `/usr/local/Vircon32/v32tools/v32sim/tools/` |
| nada (una copia de trabajo del código fuente) | `tools/` de la copia de trabajo |

Las sesiones de abajo usan la primera, a través de una variable:

```sh
T=/usr/local/Vircon32/v32tools/tools/v32sim
```

Los scripts encuentran `v32sim` mediante `$V32SIM` o el `PATH`, y la BIOS mediante `-B` o `$V32BIOS`. Sin ninguno de los dos, dejan que elija v32sim, como hace por su cuenta (capítulo 2). Son scripts de shell y de Python 3; no hay nada que compilar. El documento [TOOLS](https://github.com/wedge1020/v32sim/blob/main/docs/TOOLS.md) del proyecto tiene una tabla «I want to... / tool» que cubre todas las herramientas; este capítulo recorre las que es más probable que necesites.

## Compilar un cartucho con archivos de depuración: v32mkcart.sh

`v32mkcart.sh` compila un cartucho a partir de un único archivo fuente en cualquiera de los lenguajes, con todos los archivos de depuración que lee v32sim, usando la cadena de herramientas adecuada para el lenguaje:

| Fuente | Cadena |
|---|---|
| `.c` | `v32cc -g`, `v32as -g`, `packrom` |
| `.cpp` | `v32c++ -g`, `v32cc -g`, `v32as -g`, `packrom` |
| `.lua` | `v32lua -g`, `v32as -g`, `packrom` |
| `.asm` | `v32as -g`, `packrom` |

`-O LEVEL` ejecuta v32opt en medio, `--stock` usa en su lugar los `compile` y `assemble` oficiales, y `--cc-opt` pasa una opción al compilador. Todo va a una sola carpeta (`-o`), con los archivos de depuración junto al cartucho, donde v32sim los encuentra.

[`selftest.c`](examples/toolbox/selftest.c) es un cartucho de prueba. Hace siete comprobaciones de cosas en las que un programador de C podría equivocarse en Vircon32:

```c
    check(1, sum_to(100) == 5050);
    a = -7; b = 2;
    check(2, a / b == -3);              /* la división entera redondea hacia cero */
    check(3, a % b == -1);
    f = 2.75;
    check(4, (int)f == 2);              /* de float a int se trunca */
    f = -2.75;
    check(5, (int)f == -2);
    strcpy(result, "word machine");
    check(6, strlen(result) == 12);
    check(7, (1 << 4) == 16);
```

Compilado con `-DWRONG_EXPECTATION`, la comprobación 2 espera `-4` en su lugar, así que una de las copias del cartucho falla a propósito. `build.sh` crea las dos:

```sh
$ sh $T/v32mkcart.sh -o bin selftest.c
/home/user/v32ref/v32sim/examples/toolbox/bin/selftest.v32
$ sh $T/v32mkcart.sh -o bin/wrong --cc-opt -DWRONG_EXPECTATION selftest.c
/home/user/v32ref/v32sim/examples/toolbox/bin/wrong/selftest.v32
$ ls bin
selftest.asm  selftest.asm.debug  selftest.asm.sym  selftest.v32  selftest.vbin  selftest.vbin.debug
selftest.vbin.sym  selftest.vbin.vars  selftest.xml  ...
```

## Cartuchos que se comprueban a sí mismos: v32sim-selfcheck.sh

Una prueba que se ejecuta dentro del cartucho necesita una forma de informar. La convención que comparten v32cxx, v32nix y V32DOS, y que lee `v32sim-selfcheck.sh`:

- el cartucho declara `int test_errors = -1;`;
- cuando termina, pone en la global el número de comprobaciones fallidas;
- luego se detiene.

Como la global empieza en -1, un cuelgue, un bloqueo o un cartucho que nunca llega al final también fallan.

```text
$ $T/v32sim-selfcheck.sh bin/selftest.v32 bin/wrong/selftest.v32
pass selftest
FAIL selftest: v32sim status 0 (0 halted, 2 frame limit, 3 system error), test_errors = 1
2 cartridge(s), FAILED
$ echo $?
1
```

El script ejecuta cada cartucho en modo por lotes durante hasta 1200 fotogramas (`-F` lo cambia) y lee la global con `--dump` (capítulo 9). Pasa cuando el estado de salida de v32sim es 0 (detenido) y la global es 0. `-g NAME` lee otra global, y `-M` le da al cartucho una tarjeta de memoria en blanco. Un archivo `CART.input` junto a un cartucho se reproduce como su entrada (un script de entrada; consulta [vprof2cmd.py](#los-demás-scripts)).

Añade `--oracle` y la misma comprobación se ejecuta sobre la lógica de consola del emulador en lugar de sobre v32sim:

```text
$ $T/v32sim-selfcheck.sh --oracle bin/selftest.v32
pass selftest
1 cartridge(s), all passed
```

Eso necesita las herramientas oráculo, que se compilan [más abajo](#compilar-las-herramientas-oráculo). Cuando una prueba pasa en uno y falla en el otro, has encontrado una diferencia entre v32sim y la consola, que es el tema del final de este capítulo.

## Leer una variable: v32sim-peek.sh

`v32sim-peek.sh CART SYMBOL [COUNT]` ejecuta un cartucho durante 600 fotogramas (`-F` para cambiarlo) o hasta que se detenga, y luego imprime COUNT palabras de una global de C, una por línea. `-t` las imprime en cambio como texto:

```text
$ $T/v32sim-peek.sh bin/selftest.v32 checks_run
7
$ $T/v32sim-peek.sh bin/wrong/selftest.v32 last_failed
2
$ $T/v32sim-peek.sh -t bin/selftest.v32 result 12
word machine
```

Es `--dump` con las opciones de modo por lotes ya elegidas, para la pregunta «¿qué hay en esta variable tras N fotogramas?». `-s SCRIPT` reproduce antes un script de entrada, y `-M CARD` inserta una tarjeta de memoria, creada en blanco si el archivo no existe, para que una segunda ejecución vea lo que guardó la primera.

## Muchos cartuchos a la vez: v32sim-corpus.py

`v32sim-corpus.py` ejecuta cualquier número de cartuchos, cada uno durante el mismo número de fotogramas, y los clasifica según cómo terminaron:

| Estado | Significado |
|---|---|
| `OK` | ejecutó todos los fotogramas |
| `HALT` | se detuvo con HLT antes |
| `CPU_ERROR` | un error de hardware |
| `TRAP` | un cartucho traducido llegó a una trampa (capítulo 16) |
| `TIMEOUT` | la ejecución tardó más de `--timeout` segundos |
| `SIM_ERROR` | v32sim se detuvo por otro motivo |

Para los que se ejecutaron, añade la carga de la CPU y de la GPU. Aquí está con los tres juegos, dos de los programas que fallan del capítulo 6 y los dos cartuchos de prueba:

```text
$ python3 $T/v32sim-corpus.py -F 600 --warmup 2 --input fixed -o out/corpus.csv --shots out/shots \
      ../../../v32as/examples/pong/bin/pong.v32 ../../../v32as/examples/snake/bin/snake.v32 \
      ../../../v32as/examples/scroller/bin/scroller.v32 ../crash/bin/average.v32 ../crash/bin/deep.v32 \
      bin/selftest.v32 bin/wrong/selftest.v32
cart                     status    frames  cpu avg  cpu p95  cpu max  overrun  gpu avg  gpu max
pong                     OK           598     0.44     0.58     0.58        0     5.89     6.18
snake                    OK           598     0.20     0.28     0.99        0     5.86     6.02
scroller                 OK           598     0.89     1.78     1.88        0    32.76    33.29
average                  CPU_ERROR                                                             
deep                     CPU_ERROR     57   100.00   100.00   100.00       57     0.00     0.00
selftest                 HALT                                                                  
selftest                 HALT                                                                  
```

La ejecución tardó algo más de un segundo. Las opciones usadas:

- **`--warmup 2`** deja los dos primeros fotogramas fuera de las cifras de carga. El valor por defecto, 250, se salta el logotipo de la BIOS oficial; con la StubBios el cartucho empieza en el fotograma 2, así que aquí lo correcto es 2.
- **`--input fixed`** pulsa los mismos botones en todos los cartuchos (START en el fotograma 240 del cartucho, A en el 300, etcétera), para que las cargas se comparen con justicia: la carga de Starfall es la de un juego mientras se juega, no la de su pantalla de título.
- **`-o`** escribe la tabla como CSV, con los segundos que tardó cada ejecución y una columna `detail`.
- **`--shots`** guarda una captura de pantalla del último fotograma de cada cartucho.

`deep` (la recursión desbocada del capítulo 6) usó el 100 % de la CPU en cada fotograma que se ejecutó, 57 en total, antes de que la pila se desbordara.

El corpus no sabe qué significa un cartucho de prueba: los dos `selftest` son solo `HALT`. Úsalo para averiguar cuáles de entre muchos cartuchos fallan, se cuelgan o van demasiado lentos, por ejemplo todos los cartuchos a los que afecta un cambio en un compilador, y `v32sim-selfcheck.sh` para averiguar qué pruebas fallan.

## Los demás scripts

| Script | Qué hace | Visto en |
|---|---|---|
| `v32sim-statdiff.py` | compara las estadísticas de fotogramas de dos ejecuciones y falla por encima de un límite | capítulo 13 |
| `v32sim-addrprof.py` | el perfil por direcciones agrupado por función, a través de la BIOS, el cartucho y los módulos cargados | capítulo 13 |
| `v32sim-statediff.py` | compara dos estados de máquina guardados, sección a sección | capítulo 8 |
| `vprof2cmd.py` | convierte un script de entrada del oráculo (abajo) en órdenes de v32sim | este capítulo |
| `v32io-script.py` | convierte acciones de teclado y ratón en un script de entrada del oráculo, con los protocolos de v32io | |
| `v32sim-session.py`, `v32sim-golden.sh` | sesiones tecleadas contra un programa de texto (un shell, un monitor): teclea una orden, espera el prompt, compara la pantalla con un archivo de referencia | |
| `v32sim-check.sh` | todas las baterías de pruebas de v32sim desde una carpeta de la cadena de herramientas (`make check TC=DIR` en el código fuente) | |
| `build-nogen.sh` | compila v32sim sin flex ni bison | capítulo 2 |

### Scripts de entrada

Las herramientas oráculo toman su entrada de un **script**, un evento por línea. Los fotogramas se cuentan desde el encendido, incluido el logotipo de la BIOS:

```text
# pong.script: a v32prof-style input script (frames from power-on, the BIOS logo included)
0 connect 0 1
300 press 0 start
304 release 0 start
330 press 0 up
380 release 0 up
600 end
```

`vprof2cmd.py` lo convierte en las órdenes de una sesión de v32sim (capítulo 10), así que un mismo script maneja ambos:

```text
$ python3 $T/vprof2cmd.py pong.script --frames 600
gamepad 0 connect
run 300
gamepad 0 start
run 4
gamepad 0 start
run 26
gamepad 0 up
run 50
gamepad 0 up
run 220
quit
```

> [!IMPORTANT]
> Conserva la línea `0 connect 0 1`. Los mandos empiezan desenchufados en v32sim, `v32peek` y `v32prof`, pero `v32shot` enchufa el mando 0 por su cuenta. Sin la línea, un script pulsa START en `v32shot` y nada en los demás. `vprof2cmd.py` (`20261204-dev`) avisa de ello:
>
> ```text
> vprof2cmd: warning: pong.script presses gamepad 0 at frame 300 but never connects it before: in v32sim (and v32peek / v32prof) the presses do nothing; add '0 connect 0 1' (v32shot plugs in gamepad 0 by itself)
> ```

## El oráculo

El capítulo 1 explicó cómo se comprobó v32sim: contra la propia lógica de consola del DesktopEmulator, las clases de C++ (`V32Console`, `V32CPU`, `V32GPU`, ...) que ejecuta el emulador oficial, compiladas sin ventana, sin dispositivo de sonido y sin mando. Esos programas son el **oráculo**: lo que hagan es, por definición, lo que hace la consola, con sus rarezas incluidas. La política de v32sim es coincidir exactamente con ellos, rarezas incluidas ([V32SIMGAPS](https://github.com/wedge1020/v32sim/blob/main/docs/V32SIMGAPS.md), del proyecto, lista cada diferencia que se encontró y cómo se resolvió).

El oráculo es más lento de usar que v32sim: sin depurador, sin puntos de ruptura, sin líneas de código fuente. Responde a una sola pregunta, «¿qué haría la consola real?», y eso basta para zanjar un desacuerdo.

```mermaid
flowchart LR
    cart[tu cartucho] --> sim[v32sim]
    cart --> ora[herramientas oráculo<br/>la ConsoleLogic del emulador]
    sim --> a[RAM, pantalla,<br/>flujo de la GPU]
    ora --> b[RAM, pantalla,<br/>flujo de la GPU]
    a --> cmp{¿iguales?}
    b --> cmp
```

## Compilar las herramientas oráculo

El oráculo se compila a partir de las fuentes oficiales de [ComputerSoftware](https://github.com/vircon32/ComputerSoftware), que v32sim no incluye. Necesitas una copia de trabajo de ellas y un compilador de C++17; nada más (ni SDL, ni OpenGL, ni OpenAL):

```sh
$ git clone https://github.com/vircon32/ComputerSoftware ~/src/ComputerSoftware
$ sh $T/oracle/build.sh ~/src/ComputerSoftware
building compile...
building assemble...
building packrom...
skipping wav2vircon: needs SDL2 (only needed to pack sounds)
building v32orun...
building sysprof...
done: /usr/local/Vircon32/v32tools/tools/v32sim/oracle/bin
$ ls $T/oracle/bin
StandardBios.v32  assemble  compile  include  packrom  refrun  sysprof  v32gpureplay  v32orun  v32peek
v32prof  v32run  v32shot  vrun
```

Aquí tardó 43 segundos. Un segundo argumento pone las herramientas en otra carpeta; `ONLY="v32orun" sh build.sh ...` compila solo el ejecutor y sus envoltorios (8 segundos). Además de las herramientas oráculo, la carpeta recibe los `compile`, `assemble` y `packrom` oficiales, y el `StandardBios.v32` oficial, que las herramientas oráculo necesitan como BIOS.

Las herramientas, todas un mismo programa (`v32orun`) con varios nombres:

| Herramienta | Responde |
|---|---|
| `v32orun` | ejecuta un cartucho; el estado al final, registros de la GPU y la SPU, trampas, un perfil |
| `refrun` | los valores de palabras de RAM tras N fotogramas |
| `v32run` | ejecuta hasta HLT, una palabra de RAM (lo que usa `v32sim-selfcheck.sh --oracle`) |
| `v32shot` | capturas de pantalla en los fotogramas elegidos, con un script de entrada |
| `v32peek` | el estado de la CPU y palabras de RAM en un fotograma, con un script de entrada |
| `v32prof` | carga de la CPU y la GPU por fotograma y ciclos por función, con un script de entrada |
| `v32gpureplay` | una traza de la GPU y la SPU (capítulo 16) reproducida en la GPU y la SPU de la consola |
| `sysprof` | un perfil de todo el sistema para un sistema operativo: BIOS, núcleo y programas |

## Ejecutar un cartucho en el oráculo: v32orun

```text
$ O=$T/oracle/bin
$ $O/v32orun --bios $O/StandardBios.v32 --cart bin/shift.v32 -f 400 -m 0x100,6
MEM 00000100 = 00000010 2.24207754e-44
MEM 00000101 = 00000001 1.40129846e-45
MEM 00000102 = 00000002 2.80259693e-45
MEM 00000103 = 0FFFFFFF 2.52435475e-29
MEM 00000104 = 00000000 0
MEM 00000105 = 12345678 5.69045661e-28
STATUS HALT frames=250 cycles=36146 ip=20000027 overruns=0 gpu_dropped=0
REGS R0=12345678 R1=FFFFFFDF R2=000000FB R3=00000000 R4=00000000 R5=00000000 ...
```

`-f 400` ejecuta hasta 400 fotogramas y `-m 0x100,6` imprime al final seis palabras desde `0x100`, en hexadecimal y como floats. La línea `STATUS` dice cómo terminó la ejecución: `HALT` en el fotograma 250, que es el logotipo de la StandardBios (unos 248 fotogramas) más los dos fotogramas del programa. `REGS` es la CPU al final. Su cabecera ([`tools/oracle/orun.cpp`](https://github.com/wedge1020/v32sim/blob/main/tools/oracle/orun.cpp)) documenta todas las opciones.

En un programa que falla, el oráculo solo muestra dónde dejó la BIOS a la CPU:

```text
$ $O/v32orun --bios $O/StandardBios.v32 --cart ../crash/bin/average.v32 -f 400
STATUS HALT frames=253 cycles=47534 ip=10000004 overruns=0 gpu_dropped=0
```

El gestor de errores de la StandardBios dibujó su pantalla y se detuvo, en `0x10000004` dentro de la BIOS. v32sim dice mucho más sobre la misma ejecución (`[v32sim] system error 6 at IP=0x2000001A`, y después las herramientas del capítulo 6). Depura en v32sim, y consulta al oráculo solo cuando dudes de v32sim.

## Comparar la RAM: refrun

[`shift.asm`](examples/toolbox/shift.asm) desplaza en cantidades poco habituales y guarda los resultados en las palabras de RAM `0x100` a `0x105`:

```asm
    mov   R0, 1
    mov   R1, 32
    shl   R0, R1                ; indefinido en el C++ del emulador
    mov   [0x101], R0
```

El `SHL` de Vircon32 acepta cualquier cantidad; una negativa desplaza a la derecha. El emulador lo ejecuta como un desplazamiento de C++, y en C++ un desplazamiento de 32 o más es **indefinido**: el resultado depende del procesador en el que se ejecute el emulador. Un programa que dependa de ello no es portable entre emuladores, así que vale la pena saber qué dicen los dos.

`refrun BIOS CART FRAMES --dump N@HEXADDR` imprime N palabras como decimales con signo, una por línea, que es el mismo formato que el `--dump` de v32sim (capítulo 9). Por tanto, los dos se pueden comparar con `diff`:

```text
$ v32sim -r -q --fast --dump=6@0x100 bin/shift.v32 < /dev/null
16
1
2
268435455
0
305419896
$ $O/refrun $O/StandardBios.v32 bin/shift.v32 400 --dump 6@100
16
1
2
268435455
0
305419896
```

(`refrun` toma la dirección en hexadecimal sin `0x`.) Coinciden: `1 << 32` es 1 y `1 << 33` es 2, porque un procesador x86-64 solo usa los 5 bits bajos de la cantidad. v32sim hace lo mismo a propósito. En un ordenador ARM, el propio emulador podría dar 0: coincidir con el oráculo te dice lo que hace la consola *en este ordenador*, y en un comportamiento indefinido eso no es toda la historia. V32SIMGAPS registra estos casos (G12); las demás palabras son lo que da cualquier máquina.

Este tipo de comparación, muchos programas ejecutados en ambos y comparados palabra por palabra, es como se probó v32sim (sus `tests/run_gaps.sh`, `run_fuzz.sh` y `run_romcheck.sh`).

## Comparar la pantalla: v32shot

`v32shot BIOS CART SCRIPT PREFIX FRAME...` reproduce un script de entrada y guarda la pantalla en los fotogramas indicados, como archivos PPM. El mismo script, a través de `vprof2cmd.py`, maneja v32sim, con capturas de pantalla añadidas en los mismos momentos ([`pong-shots.cmd`](examples/toolbox/pong-shots.cmd)):

```text
$ $O/v32shot $O/StandardBios.v32 ../../../v32as/examples/pong/bin/pong.v32 pong.script out/oracle 290 420
frame 290 -> out/oracle290.ppm
frame 420 -> out/oracle420.ppm
$ v32sim -q --fast -B $O/StandardBios.v32 ../../../v32as/examples/pong/bin/pong.v32 < pong-shots.cmd
[screenshot] wrote out/sim290.png
[screenshot] wrote out/sim420.png
```

Las dos ejecuciones usan la StandardBios, así que los fotogramas se cuentan del mismo modo. Un pequeño script de Python que lee ambos formatos y cuenta los píxeles que difieren ([`imgdiff.py`](examples/toolbox/imgdiff.py)) dio:

```text
$ python3 imgdiff.py out/oracle290.ppm out/sim290.png
identical
$ python3 imgdiff.py out/oracle420.ppm out/sim420.png
184 differ, in x 582..615 y 0..75
```

La pantalla de título (fotograma 290) es idéntica. El fotograma 420, ya en el juego, difiere alrededor de la pala derecha y la pelota. Antes de sospechar de v32sim, comprueba que las dos imágenes muestran el mismo momento. No es así: `v32shot` numera los fotogramas desde 0, y el `run 420` de v32sim ha ejecutado 420 fotogramas, así que el fotograma 419 de `v32shot` es el 420 de v32sim:

```text
$ $O/v32shot $O/StandardBios.v32 ../../../v32as/examples/pong/bin/pong.v32 pong.script out/oracle 419
frame 419 -> out/oracle419.ppm
$ python3 imgdiff.py out/oracle419.ppm out/sim420.png
identical
```

Cada píxel de la pantalla de juego es igual en la GPU por software de v32sim que en la del emulador.

> [!TIP]
> Cuando dos herramientas no coinciden sobre una imagen en movimiento, compara antes que nada unos cuantos fotogramas a cada lado. Un error de uno en la numeración de fotogramas se parece exactamente a un fallo pequeño.

## Comparar la GPU: v32gpureplay

El capítulo 16 grabó 400 fotogramas de las trazas de la GPU y la SPU de Pong. `v32gpureplay` se las pasa a la propia lógica de GPU y SPU de la consola e informa de lo que esa lógica hizo con ellas:

```text
$ cd ../traces && ./record.sh
$ $O/v32gpureplay out/pong.gtr --spu out/pong.str
frames 401  gpu writes 187794  spu writes 26
gpu draws 8540 dropped 0 clears 400 pixels 1224118
replay time per frame (us, the console logic with empty host callbacks): mean 10.5  p95 14.2  max 116.4  over 16667 us: 0
```

Las estadísticas de fotogramas de v32sim para la misma ejecución (capítulo 13) coinciden:

- **Dibujos:** la columna `draws` suma los mismos 8540.
- **Dibujos descartados:** 0 en ambos.
- **Píxeles:** la columna `gpu_pixels` suma 47.304.118. Eso es 1.224.118 más los 400 borrados a 115.200 cada uno: v32sim carga un borrado al presupuesto de píxeles, y el `pixels` de la reproducción cuenta solo los dibujos.

Una traza no necesita cartucho ni CPU, así que es la forma más pequeña de mostrarle a alguien un problema de la GPU: «este flujo de órdenes dibuja X en la consola e Y en v32sim».

## Cuando v32sim y el emulador no están de acuerdo

Un programa funciona en el emulador y no en v32sim, o al revés. Sigue estos pasos en orden; la mayoría de los desacuerdos terminan antes del paso 4.

1. **Compara lo mismo.**
   - **La misma compilación:** el cartucho que ejecutas en el emulador es el que depuras, no una copia más antigua u optimizada.
   - **La misma BIOS:** ejecuta v32sim con `-B` y la StandardBios, como hace el emulador.
   - **El mismo momento:** los números de fotograma difieren entre herramientas, como se vio arriba, y el logotipo de la StandardBios lo desplaza todo unos 248 fotogramas (capítulo 1).
   - **La misma entrada:** un script de entrada, no tus manos.
2. **Elimina lo que cambia entre ejecuciones.** El generador aleatorio, el reloj y el contador de ciclos cambian de una ejecución a otra salvo que se fijen. Eso significa `--seed`, `--fixed-clock` y `--fixed-cycles` en v32sim (capítulo 9), y `--fixed-time` en las herramientas oráculo. Un programa que lee `RNG_CurrentValue` tampoco hará lo mismo dos veces en el emulador.
3. **Pregunta al oráculo.** Ejecuta el mismo cartucho, la misma BIOS y el mismo script en las herramientas oráculo y compara la RAM (`refrun`, `v32peek`), la pantalla (`v32shot`) o el flujo de la GPU (`--gpu-trace` y `v32gpureplay`).
   - Si el **oráculo coincide con v32sim**, el emulador que usaste difiere de la lógica de consola oficial. Puede ser una versión más antigua o un emulador distinto (el núcleo de libretro, una compilación web), o algo ajeno a la lógica de consola (controladores de vídeo, temporización en un equipo lento). También puede que el cartucho dependa de un comportamiento indefinido, como se vio arriba.
   - Si el **oráculo coincide con el emulador**, v32sim se equivoca. Ve al paso 4.
4. **Hazlo pequeño.** Recorta el programa hasta las mínimas instrucciones que sigan discrepando, como hace `shift.asm` con los desplazamientos. Consulta [V32SIMGAPS](https://github.com/wedge1020/v32sim/blob/main/docs/V32SIMGAPS.md) para ver si es una diferencia conocida. Si no lo es, infórmala.

Si los resultados en coma flotante difieren entre tu ordenador y otro, ejecuta v32sim con `--host-math` (capítulo 1) para compararlo con un oráculo compilado en tu ordenador. Para el sonido, `v32orun --audio=FILE` escribe la salida de la propia lógica de la consola como estéreo de 16 bits sin cabecera, 735 muestras por fotograma, para ponerla junto a las muestras del `--audio` de v32sim (capítulo 16).

El oráculo zanja la cuestión porque es el propio código del emulador. La única excepción es el renderizado: el emulador dibuja con OpenGL, que el oráculo deja fuera, y `v32shot` usa su propio rasterizador por software. Nunca se comprobó si los cuadriláteros rotados y escalados son idénticos a nivel de píxel (V32SIMGAPS G14); la comparación de Pong de arriba no usa ninguno de los dos. Si tienes dudas sobre un dibujo rotado o escalado, compara también con una captura de pantalla del emulador real.

## Informar de un fallo

Un informe es útil cuando quien mantiene el proyecto puede reproducirlo sin hacer preguntas. Para v32sim, abre una incidencia en [github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim/issues) con:

- **`v32sim --version`**, el sistema operativo y cómo se instaló v32sim (zip de versión, `make install`, código fuente);
- **la línea de órdenes y la sesión**: el archivo `.cmd`, o las órdenes tecleadas, y lo que imprimió v32sim;
- **lo que esperabas, y por qué**: lo que hace el oráculo o el emulador, con su salida;
- **el cartucho más pequeño que lo muestre**, con su código fuente. Un cartucho que se comprueba a sí mismo (`test_errors`) o una comparación con `refrun` convierte el informe en una prueba que puede quedarse en las baterías de v32sim;
- para un problema de dibujo o de sonido, **la traza de la GPU o de la SPU** (`--gpu-trace`, `--spu-trace`, capítulo 16), y para un problema que tarda en aparecer, **un estado guardado** (`save`, capítulo 8);
- para un cartucho traducido, **los archivos V32TRACE** (capítulo 16).

Escribir esta serie destapó tres problemas de v32sim, corregidos en `20261204-dev`. Cada uno muestra lo que debería decir un informe.

**Salida escrita encima de un cartucho.** El capítulo 13 midió Starfall con `--frame-stats` y, en un momento dado, omitió el nombre del archivo, en una orden de esta forma:

```text
$ v32sim -r -q --fast --max-frames=1200 --frame-stats bin/scroller.v32
```

La opción tomó `bin/scroller.v32` como su archivo de salida, v32sim ejecutó solo la BIOS (no quedaba ningún cartucho en la línea de órdenes) y escribió el CSV encima del cartucho. El informe dio la orden, el resultado (el cartucho sustituido por un archivo CSV) y lo esperado: una opción de salida nunca debería destruir un archivo de Vircon32. Ahora v32sim se niega antes de ejecutar:

```text
$ v32sim -r -q --fast --max-frames=10 --frame-stats bin/scroller.v32
[ERROR] --frame-stats 'bin/scroller.v32': that is a Vircon32 file (cartridge, BIOS, memory card, ROM, texture or sound), not an output file. Did you leave out the output file name? (--frame-stats=FILE)
```

La misma comprobación cubre ahora todos los demás archivos de salida que escribe v32sim: capturas de pantalla, `stats save`, trazas, estados guardados.

**El oráculo no se podía compilar desde un v32sim instalado.** El primer intento de [Compilar las herramientas oráculo](#compilar-las-herramientas-oráculo) para este capítulo terminó con:

```text
building v32orun...
/usr/local/Vircon32/v32tools/tools/v32sim/oracle/orun.cpp:110:10: fatal error: ../../inc/portable.h: No such file or directory
```

El informe dio el método de instalación (el zip de versión), la orden y el error. La causa era una cabecera que solo existe en el árbol de código fuente. La corrección pone una copia junto a `build.sh` en todas las disposiciones de instalación.

**Dos tipos de scripts de entrada.** Al principio, la comparación de Pong mostraba la pantalla de título de v32sim frente al juego del oráculo: las pulsaciones iban a un mando desenchufado en v32sim, porque solo `v32shot` enchufa el mando 0 por su cuenta. Esto era una diferencia entre herramientas, no un resultado erróneo. La corrección es el aviso de `vprof2cmd.py`, la nota de su ayuda y el [recuadro Importante](#scripts-de-entrada) de arriba.

## Resumen

| Para | Usa |
|---|---|
| compilar un cartucho con todos los archivos de depuración, en cualquier lenguaje | `v32mkcart.sh [-o DIR] [-O LEVEL] [--cc-opt OPT] SRC` |
| ejecutar cartuchos de prueba (`test_errors`) | `v32sim-selfcheck.sh CART...`, `--oracle` para la opinión de la consola |
| leer una global tras N fotogramas | `v32sim-peek.sh [-F N] [-t] CART SYMBOL [COUNT]` |
| ejecutar muchos cartuchos: fallos, cuelgues, carga | `v32sim-corpus.py [-F N] [--warmup N] [--input fixed] [-o CSV] [--shots DIR] CART...` |
| usar un script de entrada del oráculo en v32sim | `vprof2cmd.py SCRIPT > session.cmd` (empieza el script con `0 connect 0 1`) |
| compilar el oráculo | `sh oracle/build.sh COMPUTERSOFTWARE [OUTDIR]` |
| ejecutar un cartucho sobre la lógica de consola | `v32orun --bios B --cart C [-f N] [-m ADDR,N]` |
| comparar la RAM | `refrun BIOS CART FRAMES --dump N@HEX` frente a `v32sim --dump=N@ADDR` |
| comparar la pantalla | `v32shot BIOS CART SCRIPT PREFIX FRAME...` frente a `screenshot` (el fotograma F allí es F+1 en una sesión de v32sim) |
| comparar la GPU y la SPU | `v32gpureplay GPU.trace --spu SPU.trace` frente a `--frame-stats` |
| zanjar un desacuerdo | la misma compilación, BIOS, momento y entrada; RNG y reloj fijos; luego el oráculo; luego hazlo pequeño |

El capítulo 18 reúne en unas pocas páginas las órdenes, opciones, formatos y estados de salida de toda la serie.

---

← [16. Ayudas de lenguaje y trazas](16-language-aids-and-traces.es.md) · [Índice](README.es.md) · [18. Referencia rápida](18-quick-reference.es.md) →
