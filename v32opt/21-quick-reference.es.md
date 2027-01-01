[English](21-quick-reference.md) | **Español** | [Français](21-quick-reference.fr.md)

# 21. Referencia rápida

> **Itinerario:** todos. No hace falta leer nada antes; cada línea apunta al capítulo que la explica. Escrita para v32opt `20270101-release`: `v32opt --help` y `man v32opt` tienen la última palabra para la versión que tengas.

## Contenido

- [Ejecutarlo](#ejecutarlo)
- [Niveles](#niveles)
- [Pasadas](#pasadas)
- [Opciones](#opciones)
- [Los scripts de compilación generados](#los-scripts-de-compilación-generados)
- [Pistas](#pistas)
- [Estado de salida](#estado-de-salida)
- [Los scripts de esta serie](#los-scripts-de-esta-serie)

## Ejecutarlo

```sh
v32opt IN.asm [-o OUT.asm] [OPTIONS]
```

Sin `-o`, la salida es `INOpt.asm` junto a la entrada. Sin un nivel, no se optimiza nada (`-O0`): la salida es la entrada, traducida. [Capítulo 3](03-first-optimization.es.md).

v32opt lee ese único archivo. No expande macros ni abre archivos `%include`: desde `20261218-dev`, una llamada a una macro es código desconocido que puede leer y cambiar cualquier registro. Expande antes el archivo (`v32as -E -P --keep-locals -c IN.asm -o INPre.asm`) para que vea su interior ([capítulo 17](17-writing-assembly-for-the-optimizer.es.md#macros-y-archivos-de-inclusión)).

## Niveles

| Nivel | Añade | Capítulo |
|---|---|---|
| `-O0` | nada (el valor por defecto) | [3](03-first-optimization.es.md) |
| `-O1` | las diecisiete pasadas de mirilla, una ronda cada vez hasta que nada cambia | [10](10-the-peephole-passes.es.md) |
| `-O2` | `-O1` + `cse`, `dce`, `constant-folding`, `omit-frame-pointers`, `promote-regs`, `promote-leaf`, `promote-loops` (y `lua-loop-var` con `-L lua`) | [11](11-whole-function-analysis.es.md), [12](12-registers-instead-of-memory.es.md) |
| `-O3` | `-O2` + `inline`, `loop-invert`, `loop-unroll`, `loop-index`, `loop-strength`, `loop-unroll-partial`, `loop-hoist`, `peephole-repeat-imm` (y `lua-loop-version` con `-L lua`) | [13](13-inlining-and-loops.es.md), [8](08-your-language.es.md) |
| `-Os` | `-O3` sin las pasadas de bucle, `lua-loop-version` ni `peephole-repeat-imm` | [5](05-choosing-a-level.es.md), [13](13-inlining-and-loops.es.md) |

Cuál usar: [capítulo 5](05-choosing-a-level.es.md#qué-nivel). En resumen, `-O3` para juegos compilados en C y C++, `-O2` para Lua, `-Os` cuando importa el tamaño, y mide tu propio juego.

## Pasadas

Cualquier pasada se puede activar (`-fNAME`) o desactivar (`-fno-NAME`) encima de un nivel, así que `-O3 -fno-inline` es `-O3` sin expansión en línea. El recuento de una pasada en `-t` va en su propia unidad: instrucciones para la mayoría, llamadas para `inline`, funciones para `dce`, bucles para las pasadas de bucle.

| Pasada | Nivel | Qué hace, en una línea | Capítulo |
|---|---|---|---|
| `peephole-pairs` | `-O1` | elimina una instrucción que una vecina hace inútil | [10](10-the-peephole-passes.es.md) |
| `peephole-algebra` | `-O1` | elimina instrucciones que no hacen nada; una multiplicación por 2 se convierte en una suma | [10](10-the-peephole-passes.es.md) |
| `peephole-reduce` | `-O1` | multiplicaciones y divisiones por 0, 1 y 2 | [10](10-the-peephole-passes.es.md) |
| `peephole-shifts` | `-O1` | lo mismo para los desplazamientos | [10](10-the-peephole-passes.es.md) |
| `peephole-immediates` | `-O1` | combina sumas y restas de constantes sobre el mismo registro | [10](10-the-peephole-passes.es.md) |
| `peephole-immediate-prop` | `-O1` | integra un `mov` de una constante en la aritmética que le sigue | [10](10-the-peephole-passes.es.md) |
| `peephole-movs` | `-O1` | elimina un movimiento cuyo resultado ya contiene el destino | [10](10-the-peephole-passes.es.md) |
| `peephole-loads` | `-O1` | trata dos cargas de la misma palabra | [10](10-the-peephole-passes.es.md) |
| `peephole-forwarding` | `-O1` | sustituye una carga de una palabra recién guardada por una copia del registro que la guardó | [10](10-the-peephole-passes.es.md) |
| `peephole-dead-stores` | `-O1` | elimina un guardado que se sobrescribe antes de que nada lo lea | [10](10-the-peephole-passes.es.md) |
| `peephole-compiler-myopia` | `-O1` | elimina una carga así cuando vuelve al registro que guardó la palabra | [10](10-the-peephole-passes.es.md) |
| `peephole-jumps` | `-O1` | cuatro limpiezas de saltos, como un salto a la línea siguiente | [10](10-the-peephole-passes.es.md) |
| `peephole-jmp-chain` | `-O1` | manda un salto a un salto directamente al destino final | [10](10-the-peephole-passes.es.md) |
| `peephole-zero-test` | `-O1` | quita una comparación con 0 antes de `jt`/`jf`, que ya comparan con cero | [10](10-the-peephole-passes.es.md) |
| `peephole-dead-regs` | `-O1` | elimina una escritura en un registro que nunca se vuelve a leer | [10](10-the-peephole-passes.es.md) |
| `peephole-copies` | `-O1` | elimina una copia entre registros usando en su lugar el registro original | [10](10-the-peephole-passes.es.md) |
| `peephole-abs` | `-O1` | un valor absoluto escrito como comparación, salto y negación se convierte en `iabs` | [10](10-the-peephole-passes.es.md) |
| `peephole-lua-checks` | `-O1`, `-L lua` | elimina comprobaciones de tipo que el código de v32lua ya ha hecho | [8](08-your-language.es.md) |
| `cse` | `-O2` | da a un cálculo hecho dos veces sobre los mismos valores el resultado del primero | [11](11-whole-function-analysis.es.md) |
| `dce` | `-O2` | elimina el código al que nada llega y las funciones a las que nadie llama | [11](11-whole-function-analysis.es.md) |
| `constant-folding` | `-O2` | calcula valores conocidos al optimizar, a lo largo de toda una función | [11](11-whole-function-analysis.es.md) |
| `omit-frame-pointers` | `-O2` | elimina la preparación de `BP` de las funciones que no la necesitan, y encoge los marcos | [11](11-whole-function-analysis.es.md) |
| `promote-regs` | `-O2` | mantiene una palabra del marco en un registro durante un tramo sin llamadas | [12](12-registers-instead-of-memory.es.md) |
| `promote-leaf` | `-O2` | lo mismo para una función entera que no llama a nada | [12](12-registers-instead-of-memory.es.md) |
| `promote-loops` | `-O2` | lo mismo para un bucle: una carga antes, un guardado después | [12](12-registers-instead-of-memory.es.md) |
| `promote-loops-calls` | con `promote-loops` | permite a `promote-loops` tomar bucles con llamadas cuando las listas `clobbers=` dicen qué registros sobreviven | [12](12-registers-instead-of-memory.es.md) |
| `lua-loop-var` | `-O2`, `-L lua` | mantiene en registros las variables de los `for` numéricos de v32lua | [8](08-your-language.es.md) |
| `lua-loop-version` | `-O3`, `-L lua` | copia un bucle sobre tablas globales: sus comprobaciones de tabla (y, con `--int`, la prueba de límites de un bucle con contador) se hacen una vez, antes de él | [8](08-your-language.es.md) |
| `inline` | `-O3` | pega una función pequeña en los sitios que la llaman | [13](13-inlining-and-loops.es.md) |
| `loop-invert` | `-O3` | copia la prueba de un bucle al final: un salto menos por vuelta | [13](13-inlining-and-loops.es.md) |
| `loop-unroll` | `-O3` | elimina un bucle de pocas vueltas conocidas copiando su cuerpo | [13](13-inlining-and-loops.es.md) |
| `loop-index` | `-O3` | convierte el contador en la dirección cuando el cuerpo usa `base + i` | [13](13-inlining-and-loops.es.md) |
| `loop-strength` | `-O3` | un puntero y su avance en lugar de `base + i` | [13](13-inlining-and-loops.es.md) |
| `loop-unroll-partial` | `-O3` | ejecuta un bucle de longitud desconocida de cuatro en cuatro vueltas, y el resto en el bucle original | [13](13-inlining-and-loops.es.md) |
| `loop-hoist` | `-O3` | calcula una vez, delante de un bucle, lo que es igual en cada vuelta | [13](13-inlining-and-loops.es.md) |
| `peephole-repeat-imm` | `-O3` | elimina un `mov` de una constante a un registro que ya la contiene | [13](13-inlining-and-loops.es.md) |

Hay dos interruptores más que parecen pasadas pero controlan cómo se usan las pistas `clobbers=`: `clobbers-hints` (activado: leer las listas) y `clobbers-strict` (desactivado; activado con `-L lua`: las promociones de una función se quedan dentro de su propia lista). Consulta [Pistas](#pistas).

## Opciones

**Salida y lenguaje**

| Opción | Hace | Capítulo |
|---|---|---|
| `-o FILE` | el archivo de salida (por defecto `INOpt.asm`) | [3](03-first-optimization.es.md) |
| `-L c`, `-L lua` (`--langmode`) | el lenguaje de la entrada; `lua` añade las pasadas para el entorno de ejecución de v32lua (los scripts generados la añaden, y una cabecera `lang=lua` dice lo mismo) | [8](08-your-language.es.md) |
| `--abi auto\|stock\|caller-save` | la convención de llamada; `auto` (el valor por defecto) toma la cabecera `;@hints` de la entrada o, si no la hay, la del compilador oficial | [8](08-your-language.es.md) |
| `-V`, `--version` | la versión | [2](02-installing.es.md) |
| `-h`, `--help` | las opciones | [2](02-installing.es.md) |

**Ver lo que hizo**

| Opción | Hace | Capítulo |
|---|---|---|
| `-v` | estadísticas por ronda y por pasada, la comprobación de *clobbers*, el total | [3](03-first-optimization.es.md), [9](09-reading-the-output.es.md) |
| `-t` | solo líneas `pass:count` y `total:N` (de la ejecución cuya salida se escribe) | [9](09-reading-the-output.es.md) |
| `-d` | cada cambio en la salida como `; [DEBUG pass] old line`; se ensambla en el mismo programa | [9](09-reading-the-output.es.md) |
| `--dot FILE` | el grafo de flujo de control, para Graphviz | [11](11-whole-function-analysis.es.md) |
| `--trigger-max=N` | hacer solo los N primeros cambios, en el orden en que se hacen (pasada tras pasada); para bisecar | [7](07-when-something-breaks.es.md) |

**Información de depuración**

| Opción | Hace |
|---|---|
| `-g` | conservar los marcadores `;@src FILE:LINE`, movidos con su código (el valor por defecto cuando la entrada tiene alguno) |
| `-g0`, `--strip-src` | eliminarlos |
| `--check-src` | comprobar los marcadores al final; estado de salida 3 si hay un problema |
| `--check-vars` | comprobar los registros `;@var` al final; estado de salida 3 si hay un problema |

**Límites** (`-fNAME=N`; valores por defecto entre corchetes)

| Opción | Limita | Capítulo |
|---|---|---|
| `-finline-max=N` | [8] el cuerpo más largo que se expande en línea, de 0 a 32 | [13](13-inlining-and-loops.es.md) |
| `-finline-call-limit=N` | [-1, ninguno] cuántas llamadas se expanden en línea, en el orden del archivo | [13](13-inlining-and-loops.es.md) |
| `-finline-exclude=F,G` | funciones (etiquetas) que nunca se expanden en línea | [7](07-when-something-breaks.es.md) |
| `-floop-unroll-max-trips=N` | [16] el máximo de vueltas que se desenrollan por completo | [13](13-inlining-and-loops.es.md) |
| `-floop-unroll-max-size=N` | [96] el máximo de instrucciones de un bucle totalmente desenrollado | [13](13-inlining-and-loops.es.md) |
| `-floop-unroll-partial-factor=N` | [0: 4, o 2 para un cuerpo grande] copias por vuelta, de 2 a 8 | [13](13-inlining-and-loops.es.md) |
| `-floop-unroll-partial-max-body=N` | [24] el cuerpo más grande que se desenrolla en parte | [13](13-inlining-and-loops.es.md) |
| `-floop-unroll-partial-big-body=N` | [12] por encima de esto, el factor automático es 2 | [13](13-inlining-and-loops.es.md) |
| `-floop-unroll-partial-min-body=N` | [1] el cuerpo más pequeño que se desenrolla en parte | [13](13-inlining-and-loops.es.md) |
| `-floop-invert-max-test=N` | [8] la prueba más larga que se copia | [13](13-inlining-and-loops.es.md) |
| `-fmax-passes=N` | [1000] rondas antes de que v32opt deje de buscar | [10](10-the-peephole-passes.es.md) |
| `-fno-resolve-defines` | tratar los nombres de `%define` como desconocidos en lugar de por su valor | |

**Perfiles y pistas**

| Opción | Hace |
|---|---|
| `--profile FILE` | un perfil por líneas (`scripts/v32prof.py`): los bucles calientes se desenrollan más, los fríos nada |
| `-fprofile-hot=PCT`, `-fprofile-cold=PCT` | dónde empiezan lo caliente y lo frío |
| `-fno-clobbers-hints` | ignorar todas las listas `clobbers=` |
| `-fclobbers-strict` | las promociones se quedan dentro de la propia lista de cada función |
| `--clobbers-ignore=F,G` | ignorar las listas de estas funciones (lo que añade v32opt cuando vuelve a ejecutarse) |
| `-fint-assume-no-tag-wrap` | (`-L lua`, salida de `v32lua --int`; desactivada en todos los niveles) la aritmética entera nunca desborda hacia los valores encapsulados, así que desaparecen más comprobaciones de números ([8](08-your-language.es.md#lua-en-modo-entero---int)) |

## Los scripts de compilación generados

Los `Make.sh`, `Make.bat` y (con `--build-scripts=make`) `Makefile` que escriben v32as, v32cc, v32lua y v32c++ construyen el cartucho sin optimizar `bin/NAME.v32` y el gemelo optimizado `bin/NAMEOpt.v32`. Tres variables de entorno controlan el gemelo ([capítulo 4](04-the-optimized-twin.es.md); un Makefile también las acepta en la línea de órdenes de `make`):

| Variable | Por defecto | Hace |
|---|---|---|
| `V32OPT_FLAGS` | `-O3` | las opciones de v32opt; sustituye al valor por defecto, así que indica también el nivel (los scripts de v32lua siempre añaden `-L lua`) |
| `V32OPT` | `v32opt` | qué v32opt ejecutar |
| `NO_OPT` | sin definir | definida: sin gemelo |

```sh
V32OPT_FLAGS="-O3 -fno-inline" ./Make.sh
```

Un optimizador que falta o que falla nunca le cuesta el cartucho sin optimizar; los mensajes son los mismos en todas partes:

```text
note: v32opt not used -- skipping the optimized (Opt) build
warning: the source did not preprocess -- skipping the optimized (Opt) build      (v32as only)
warning: v32opt failed -- skipping the optimized (Opt) build
warning: the optimized code did not assemble -- skipping the optimized (Opt) build
warning: the optimized cartridge was not packed
```

Los archivos generados se vuelven a escribir en cada compilación (v32as: en cada ejecución con `--build-scripts`), así que guarda un ajuste en un script o un Makefile propio ([capítulo 7](07-when-something-breaks.es.md#mantener-una-pasada-desactivada-en-tu-compilación)).

## Pistas

Los comentarios que empiezan por `;@` le dicen a v32opt lo que sabe el compilador. El ensamblador se los salta. La lista completa, con lo que permite cada una, está en `doc/hints.md` de v32opt; el [capítulo 8](08-your-language.es.md) dice qué compilador escribe cuál.

| Pista | Dice | La escribe |
|---|---|---|
| `;@hints 1 abi=caller-save` | la primera línea: ningún registro sobrevive a una llamada (la convención de v32cc y v32lua) | v32cc `-O1`, v32lua |
| `;@hints 1 ... lang=lua` | el archivo es salida de v32lua (como `-L lua`) | v32lua |
| `;@hints 1 ... num=int` | los números son enteros de 32 bits (`v32lua --int`): comprobaciones de números enteros y constantes de bucle | v32lua 20270101-release |
| `;@fn F leaf` | `F` no llama a nada (se registra; ninguna pasada lo usa todavía) | v32cc `-O1` |
| `;@fn F escapes=none\|-2,+3..+4\|all` | qué palabras del marco puede alcanzar un puntero | v32cc `-O1`, v32lua |
| `;@fn F clobbers=R0-R2` | los registros que puede cambiar una llamada a `F`, incluidos los de las funciones a las que llama; v32opt mantiene ciertas las listas | v32cc `-O1`, v32lua |
| `;@fn F returns=N` | `F` devuelve como mucho N valores; `returns=0`: nada en `R0` | v32cc `-O1` (`void`), v32lua |
| `;@fn F inline\|alwaysinline\|noinline` | el límite de la expansión en línea para `F`, o nunca | v32cc (`inline`, atributos) |
| `;@fn F hot\|cold` | expandir más en línea, o nunca; cada bucle de `F` cuenta como caliente o frío | v32cc (atributos) |
| `;@fn F nonzero` | `R0` nunca vale 0 después de una llamada (con `-L lua`) | v32lua |
| `;@stackargs` | en un `call Rn` o en el `push BP` de una función: argumentos en la pila, no se lee ningún registro de quien llama | v32cc 20270101-release |
| `;@loop unroll=N\|unroll=full\|nounroll\|hot\|cold` | antes de un bucle: cómo lo tratan las pasadas de bucle | v32cc `#pragma unroll`, `#pragma v32cc loop` |
| `;@loop kind=for ...` | un bucle `for` numérico, su contador, su límite y su paso | v32lua |
| `;@cold` | antes de una etiqueta: código que rara vez se ejecuta; la promoción puede funcionar a través de sus llamadas | v32lua |
| `;@v` | después de una instrucción: un acceso `volatile`, que no se toca | v32cc |
| `;@src FILE:LINE`, `;@var`, `;@scope` | líneas de código fuente y variables para los depuradores (`-g`) | v32cc `-g`, v32lua `-g` |

Una pista es una promesa: una incorrecta hace incorrecto el gemelo. Escribe una a mano solo para código que hayas leído ([capítulo 12](12-registers-instead-of-memory.es.md)).

## Estado de salida

| Estado | Significa |
|---|---|
| 0 | se escribió la salida |
| 1 | un problema de uso: ninguna entrada o más de una, una opción desconocida o mal formada, una entrada que no se puede leer o una salida que no se puede escribir |
| 3 | `--check-src` o `--check-vars` encontraron un problema; la salida se escribió |
| 4 | error interno: el código o los datos de v32lua posteriores a su etiqueta final se habrían movido; no se escribe ninguna salida |

## Los scripts de esta serie

| Script | Hace | Capítulo |
|---|---|---|
| [`levels.sh`](examples/ch05-levels/levels.sh) `NAME 'INPUT' LAST [LEVELS]` | compila y mide cada nivel de un juego: bytes, media y máximo de ciclos, firma | [5](05-choosing-a-level.es.md) |
| [`compare.sh`](examples/ch06-compare/compare.sh) `PLAIN.v32 TWIN.v32 FRAMES` | ¿dibujan dos cartuchos los mismos fotogramas? | [6](06-is-it-still-my-game.es.md) |
| [`try.sh`](examples/ch07-breaks/try.sh) `NAME 'OPTIONS'` | construye un gemelo y lo compara con el cartucho sin optimizar | [7](07-when-something-breaks.es.md) |
| [`findpass.sh`](examples/ch07-breaks/findpass.sh) `NAME LEVEL` | qué pasada, o familia de pasadas, marca la diferencia | [7](07-when-something-breaks.es.md) |
| [`findstep.sh`](examples/ch07-breaks/findstep.sh) `NAME 'OPTIONS'` | qué cambio concreto marca la diferencia (biseca `--trigger-max`) | [7](07-when-something-breaks.es.md) |
| [`extra.sh`](examples/ch09-reading/extra.sh) `CART.v32...` | los ciclos del fotograma más cargado menos el fotograma anterior | [9](09-reading-the-output.es.md) |
| [`fngraph.sh`](examples/ch11-wholefn/fngraph.sh) `IN.asm FUNCTION [OPTIONS]` | el grafo de flujo de control de una función | [11](11-whole-function-analysis.es.md) |
| [`lab.sh`](examples/ch14-partner/lab.sh) `[-p] FILE.asm [OPTIONS]` | compila un programa de laboratorio, comprueba sus resultados y objetivos, cuenta ciclos y palabras (`-p`: por línea) | [14](14-the-optimizer-as-a-lab-partner.es.md) |
| [`steps.sh`](examples/ch14-partner/steps.sh) `[-q] FILE.asm OPTIONS` | los cambios de v32opt de uno en uno, con `--trigger-max` | [14](14-the-optimizer-as-a-lab-partner.es.md) |
| [`check.sh`](examples/ch15-labs/check.sh) | ejecuta todos los laboratorios y respuestas del capítulo 15 | [15](15-labs.es.md) |
| [`check.sh`](examples/ch16-hints/check.sh) | compila las variantes de pistas y las compara con los números del capítulo 16 | [16](16-what-compilers-tell-the-optimizer.es.md) |
| [`check.sh`](examples/ch17-shapes/check.sh) | lo mismo para el capítulo 17, incluido el cartucho mixto | [17](17-writing-assembly-for-the-optimizer.es.md) |
| [`mixed.sh`](examples/ch17-shapes/mixed.sh) | un cartucho de C y ensamblador, optimizado archivo objeto a archivo objeto, medido y comparado | [17](17-writing-assembly-for-the-optimizer.es.md#mezclar-con-código-compilado) |
| [`check.sh`](examples/ch18-tuning/check.sh) | lo mismo para el capítulo 18 | [18](18-tuning-profiles-and-benchmarks.es.md) |
| [`check.sh`](examples/ch19-debug/check.sh) | lo mismo para el capítulo 19, incluidas las sesiones del depurador | [19](19-debugging-optimized-code.es.md) |
| [`bisect.sh`](examples/ch20-inside/bisect.sh) `PROGRAM.c [LEVEL]` | el primer cambio que hace fallar un programa del banco de pruebas diferencial | [20](20-inside-v32opt.es.md#a-la-caza-de-una-compilación-errónea) |
| [`hunt.sh`](examples/ch20-inside/hunt.sh) | la caza de la compilación errónea del capítulo 20, de un error plantado a una línea (`check.sh` lo verifica) | [20](20-inside-v32opt.es.md#a-la-caza-de-una-compilación-errónea) |

Define primero `V32BIOS=/path/to/StandardBios.v32` si tu v32sim necesita que le digan dónde está la BIOS.

Anterior: [Dentro de v32opt](20-inside-v32opt.es.md) · Arriba: [Índice](README.es.md)
