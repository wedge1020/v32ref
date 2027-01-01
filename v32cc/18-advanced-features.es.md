[English](18-advanced-features.md) | **Español** | [Français](18-advanced-features.fr.md)

# 18. Optimización y funciones avanzadas

v32cc no optimiza. Lo que escribes es lo que obtienes: cada variable vive en memoria, cada expresión pasa por R0 a R2, y un bucle que suma 64 números cuesta 15 instrucciones por pasada. Es un reparto deliberado del trabajo. El compilador sigue siendo pequeño y predecible, anota lo que sabe del programa como comentarios (**pistas**, *hints*), y una segunda herramienta, **`v32opt`**, lee el ensamblador, usa las pistas y lo reescribe. Este capítulo trata de esa herramienta y de las pistas, de lo que hace cada pasada y por qué compensa en **esta** CPU, y de cuándo no fiarse de ella. Después cubre las demás funciones que quedan por debajo del C: el ensamblador en línea, compilar una BIOS, `--yield-points` y el compilador como proceso por etapas. Termina con una lista de comprobación de rendimiento en la que cada afirmación es un par de funciones con **cuentas de instrucciones leídas del ensamblador** y, para los bucles, **cuentas de ciclos medidas en v32sim**.

Necesitas el [capítulo 4](04-the-build-pipeline.es.md) (el [gemelo optimizado](04-the-build-pipeline.es.md#el-gemelo-optimizado) es donde `Make.sh` ejecuta `v32opt`), el [capítulo 5](05-c-on-vircon32.es.md) y el [capítulo 6](06-game-loop-and-timing.es.md) (el fotograma de 250.000 ciclos, el contador de ciclos). El [capítulo 17](17-debugging.es.md) es su complemento: es cómo averiguas *qué* es lo lento. Los programas están en [`examples/ch18-advanced/`](examples/ch18-advanced/README.es.md); todos se compilaron con v32cc 20270101-release, v32as 20270101-release, v32opt 20270101-release y packrom, y **se ejecutaron en v32sim 20270101-release**. Los números llevan una etiqueta según su origen: *contados* (instrucciones en el ensamblador) o *medidos* (`get_cycle_counter()` en v32sim, mostrado en una captura de pantalla).

## Contenido

- [Cómo funciona el presupuesto de velocidad](#cómo-funciona-el-presupuesto-de-velocidad)
- [v32opt](#v32opt)
- [Las pistas](#las-pistas)
- [Compilar el gemelo optimizado](#compilar-el-gemelo-optimizado)
- [Cuándo no fiarse del optimizador](#cuándo-no-fiarse-del-optimizador)
- [Ensamblador en línea](#ensamblador-en-línea)
- [Compilaciones de BIOS](#compilaciones-de-bios)
- [--yield-points](#--yield-points)
- [El compilador como proceso por etapas](#el-compilador-como-proceso-por-etapas)
- [Una lista de comprobación de rendimiento](#una-lista-de-comprobación-de-rendimiento)
- [Errores comunes](#errores-comunes)
- [Referencia rápida](#referencia-rápida)

## Cómo funciona el presupuesto de velocidad

El coste de cada instrucción está en [la referencia del ensamblador](../asmref.es.md#cómo-se-ejecuta-un-fotograma): **cada instrucción tarda un ciclo** (y cada palabra que mueven `MOVS`, `SETS` o `CMPS` tarda uno), un fotograma son 250.000 ciclos, y `TIM_CycleCounter` los cuenta. No hay caché, ni *pipeline* que se atasque, ni instrucción más lenta que otra, así que **el coste del código es su número de instrucciones**. Eso hace que todo el tema sea sencillo y poco habitual:

- `idiv` cuesta lo mismo que `iadd`. En esta máquina no existe la regla de "evita la división" (pero mira [más abajo](#desplazamiento-frente-a-división) qué es lo que *sí* cuesta).
- Un operando en memoria cuesta lo mismo que un registro. Lo que te da un registro es **menos instrucciones**: `iadd R4, R1` frente a `mov R0, [BP-1]` / `iadd R0, R1` / `mov [BP-1], R0`.
- Un salto cuesta lo mismo que cualquier otra cosa, así que un bucle paga su prueba y su salto hacia atrás en cada pasada. **La medida es contar las instrucciones del cuerpo del bucle.**

Un juego que gasta 7.000 ciclos de 250.000 no necesita nada de esto. El optimizador es para los bucles que no caben: un mapa de tiles redibujado en cada fotograma, un sistema de partículas, un buscador de caminos, un mezclador de sonido por software.

## v32opt

`v32opt` lee un archivo de ensamblador y escribe otro: `v32opt -O3 obj/game.asm -o obj/gameOpt.asm`. Reconoce lo que emite v32cc (un marco `PUSH BP / MOV BP,SP / ISUB SP,N`, etiquetas `__function_*`, bucles de la forma `start: test / JF end / body / step / JMP start`), y funciona mejor con la salida del compilador; con ensamblador escrito a mano gana poco (su archivo `ISSUES` lo dice). Los niveles:

| Nivel | Pasadas | Qué hace |
|---|---|---|
| `-O0` | ninguna | copia el archivo |
| `-O1` | las pasadas de mirilla (peephole) | reescribe secuencias cortas |
| `-O2` | `-O1` y `cse`, `dce`, `constant-folding`, `omit-frame-pointers`, `promote-regs`, `promote-leaf`, `promote-loops` | elimina trabajo repetido; mantiene las variables en registros |
| `-O3` | `-O2` y `inline`, `loop-invert`, `loop-unroll`, `loop-index`, `loop-strength`, `loop-unroll-partial`, `loop-hoist`, `peephole-repeat-imm` | reestructura llamadas y bucles; el código crece |
| `-Os` | `-O3` sin las pasadas de bucles ni `peephole-repeat-imm` | |

`-v` muestra qué pasadas actuaron. Para `pairs.c` (el programa de la [lista de comprobación](#una-lista-de-comprobación-de-rendimiento)) a `-O3`:

```text
Pass 1 applied 253 optimizations:
  - peephole-algebra:        1
  - peephole-forwarding:     35
  - peephole-copies:         44
  - dce:                     19
  - omit-frame-pointers:     6
  - inline:                  20
  - promote-loops:           15
  - promote-regs:            60
  ...
--- Starting Optimization Phase 2: Global Data-Flow ---
  - Global constant folds: 5
  - Loop indexes folded: 3
  - Loops partially unrolled: 5
  - Loop-invariant chains hoisted: 5
  - Loops inverted: 15
  ...
Optimization complete: 335 total optimizations applied.
```

Totales de **instrucciones en el archivo** (contados; una medida de tamaño, no de velocidad, porque un bucle desenrollado se hace más largo y más rápido):

| `pairs.c` | sin optimizar | `-O1` | `-O2` | `-O3` |
|---|---|---|---|---|
| compilado con pistas (`v32cc -O1`) | 1039 | 1011 | 957 | 964 |
| compilado sin pistas | 1039 | 1012 | 982 | 970 |

Lo que hacen las pasadas, y por qué cada una ayuda en esta CPU. El ejemplo es el mismo bucle en todos los niveles: `b_sum_into_local`, que suma las 64 palabras de un array global (`pairs.c`).

**El código que escribe v32cc (-O0): 15 instrucciones por elemento.** La prueba, el cuerpo y el paso cargan y guardan a través de la memoria:

```asm
.for_65_start:
  mov R0, [BP-2]            ; i
  ilt R0, 64
  jf R0, .for_65_end
  mov R0, [BP-1]            ; sum
  mov R1, global_table
  mov R2, [BP-2]
  iadd R1, R2
  mov R1, [R1]              ; table[ i ]
  iadd R0, R1
  mov [BP-1], R0
.for_65_continue:
  mov R0, [BP-2]
  mov R1, R0
  iadd R1, 1
  mov [BP-2], R1
  jmp .for_65_start
```

- **Pasadas de mirilla** (`-O1`: `peephole-copies`, `-forwarding`, `-dead-stores`, `-jumps`, `-loads`, `-movs`, `-algebra`, `-zero-test`, `-reduce`, ...) trabajan sobre una ventana de unas pocas instrucciones: una copia que solo se lee una vez se reenvía, un almacenamiento que nadie lee se descarta, un salto a un salto se acorta, `imul R, 2` se convierte en `iadd R, R`. Son seguras y modestas: de 1039 a 1011 instrucciones en el archivo.
- **`promote-regs`, `promote-leaf`, `promote-loops`** (`-O2`) mueven una variable local de su hueco en el marco a un registro durante toda la función, o durante lo que dura un bucle. Esto es lo que convierte tres instrucciones de memoria en una: `i` y `sum` pasan a ser `R3` y `R4`. Los parámetros nunca se promueven. Una variable cuya dirección se toma (la pista `escapes=` dice a qué palabras del marco se puede llegar mediante un puntero) se queda en memoria.
- **`omit-frame-pointers`** (`-O2`) quita `PUSH BP / MOV BP,SP` y `MOV SP,BP / POP BP` (4 instrucciones por llamada) de las funciones que ya no usan BP.
- **`inline`** (`-O3`) sustituye una llamada a una función pequeña por su cuerpo: eso ahorra los almacenamientos de argumentos, el `call`, el prólogo, el epílogo y el `ret`, y permite que las pasadas vean a través de la llamada. Solo funciones pequeñas sin bucles ni saltos dentro, y nunca una marcada `noinline`.
- **`loop-invert`** (`-O3`) convierte "prueba arriba, salto hacia atrás" en "prueba abajo": un salto condicional por pasada en lugar de una prueba, un salto de salida y un salto hacia atrás.
- **`loop-index` y `loop-strength`** (`-O3`) incorporan la dirección base de `table[ i ]` al contador, o avanzan un registro puntero: el `mov R1, global_table / iadd R1, R3 / mov R1, [R1]` de cada elemento se convierte en `mov R1, [R3]`.
- **`loop-unroll`, `loop-unroll-partial`** (`-O3`) repiten el cuerpo (por completo si la cuenta es pequeña, de cuatro en cuatro en otro caso), de modo que la prueba y el salto se pagan una vez cada cuatro elementos.
- **`loop-hoist`** (`-O3`) calcula una sola vez, delante de un bucle, lo que sería igual en cada pasada: un parámetro leído del marco, un límite como `data + count`.

La misma función a `-O3` (leída del ensamblador que escribió `v32opt`):

```asm
b_sum_into_local:
    mov R4, 0
    MOV R3, 5                 ; el contador recorre las direcciones de table (está en la palabra 5)
.v32opt_unroll_4:
    MOV R0, R3
    ILT R0, 66
    JF R0, .for_65_start      ; quedan menos de 4: el bucle normal
.v32opt_loop_7:
    mov R1, [R3]              ; cuatro copias de: cargar, sumar
    iadd R4, R1
    iadd R3, 1
    mov R1, [R3]
    iadd R4, R1
    iadd R3, 1
    ...
    MOV R0, R3
    ILT R0, 66
    JT R0, .v32opt_loop_7     ; una prueba cada cuatro elementos
```

(`push BP` y `mov BP, SP` siguen estando delante.) Las 15 instrucciones por elemento pasaron a ser 15 por cada **cuatro**: `3 + 3 + 3 + 3` para las cargas, sumas y pasos del contador y `3` para la prueba, o unas 4 por elemento. La medición de la misma función, con el programa de la [lista de comprobación](#una-lista-de-comprobación-de-rendimiento) (`bench.c`, en v32sim): **984 ciclos a -O0, 258 a -O3**.

## Las pistas

Lo que v32opt necesita y v32cc sabe (qué palabras del marco escapan, qué funciones son hojas, qué convención de llamada) se escribe en el ensamblador como comentarios con `-O1` (o `--emit-hints`), y también lo que pides **tú**. [`hints.c`](examples/ch18-advanced/hints.c) las usa todas; `grep '^;@' obj/hints.asm` muestra lo que escribió el compilador:

```text
;@hints 1 abi=caller-save
;@fn __function_sq_s0 inline leaf escapes=none
;@fn __function_show_error noinline cold escapes=-16..-1
;@fn __function_spread escapes=none
;@loop unroll=full
```

| En el código fuente | Se escribe como | Efecto |
|---|---|---|
| `static inline int sq( int x )` | `inline` | el expansor en línea admite un cuerpo del doble de su límite habitual (como mucho 32 instrucciones) |
| `__attribute__((always_inline))` | `alwaysinline` | acepta el cuerpo sea cual sea su longitud (hasta 32) |
| `__attribute__((noinline))` | `noinline` | nunca se expande en línea; tiene prioridad sobre los dos anteriores |
| `__attribute__((hot))` / `__attribute__((cold))` | `hot` / `cold` | `hot`: como `inline` para el expansor en línea, y sus bucles se desenrollan más; `cold`: no se expande en línea y sus bucles no se desenrollan ni se invierten (`hot` y `cold` juntos significan `cold`) |
| `#pragma unroll` (o `unroll N`, `unroll full`) antes de un `for` | `;@loop unroll=full` (o `=N`) | desenrolla ese bucle (`full`: por completo, hasta el límite de tamaño del optimizador; `N`: N copias por vuelta) |
| `#pragma nounroll` | `;@loop nounroll` | deja este bucle como está |
| `#pragma v32cc loop hot unroll 8` | `;@loop hot unroll=8` | los atributos del bucle juntos |

Dos reglas de `hints.c`. Primera, **un bucle con una llamada en su cuerpo no se puede desenrollar** (`v32opt` se salta los bucles con un `CALL`: los registros tendrían que sobrevivir a la función llamada), y por eso `spread()` llama a una función `inline` `sq`: una vez expandida en línea ya no hay llamada. A `-O3`, `spread` pasó de 47 a 120 instrucciones: desenrollada por completo y con `sq` expandida en línea (contado). Segunda, **el pragma va delante del bucle**, dentro de la función, no delante de la función.

Las pistas son **solo comentarios**: un compilador que las ignore sigue siendo correcto, y v32opt sin ellas también. Pero importan más de lo que esperas. `bench.c` tiene dos bucles sobre las mismas 64 palabras, uno marcado `#pragma nounroll` y otro `#pragma unroll 4`. Compilado con `-O1` (con pistas escritas):

| suma, `data[ i ]` | `-O0` | `-O3` |
|---|---|---|
| `#pragma nounroll` | 1053 | 532 |
| `#pragma unroll 4` | 1053 | 393 |

Compilado **sin** `-O1`, el mismo optimizador da 399 para **los dos**: nunca vio el `nounroll`, y por defecto desenrolla. Y sin la cabecera `;@hints ... abi=caller-save`, v32opt debe suponer la convención del compilador oficial, en la que una función guarda los registros que usa; así que cada función promovida recibe `PUSH R4`, `PUSH R5`, ..., `POP R5`, `POP R4` (contado: 982 frente a 957 instrucciones a `-O2` en `pairs.c`; medido a `-O3` en `bench.c`: 262 frente a 258 ciclos para la suma local, 277 frente a 269 para el bucle `p < end`, 2387 frente a 2070 para el bucle que llama a `clamp()`, y un programa 36 bytes más grande). **Compila con `-O1` siempre que compiles el gemelo.**

## Compilar el gemelo optimizado

El [capítulo 4](04-the-build-pipeline.es.md#el-gemelo-optimizado) muestra los archivos del gemelo. Lo que importa aquí es la línea que ejecuta `Make.sh`, y que las opciones del compilador se recuerdan. Con `v32cc -O1 bench.c -o obj/bench.asm --rom-xml obj/bench.xml`, el `Make.sh` generado contiene:

```sh
"$V32CC" -O1 bench.c -o obj/bench.asm --rom-xml obj/bench.xml --no-build-scripts || abort_build
if [ "$HAVE_OPT" = 1 ]; then
    "$V32OPT" $V32OPT_FLAGS obj/bench.asm -o obj/benchOpt.asm || { echo "warning: v32opt failed -- skipping the optimized (Opt) build"; HAVE_OPT=0; }
fi
```

Es decir: `-O1` en el compilador (solo pistas, **el código generado es el mismo en todos los niveles**), `-O3` en `v32opt` (el valor por defecto de `V32OPT_FLAGS`), y el gemelo se compila siempre que `v32opt` esté en el PATH y `NO_OPT` no esté definido. Obtienes `bin/bench.v32` y `bin/benchOpt.v32`, y **ejecutas los dos**: el normal es el programa, el gemelo es el experimento. Las capturas son las de los dos cartuchos de `bench.c`:

| `bin/bench.v32` | `bin/benchOpt.v32` |
|---|---|
| ![bench sin optimizar: vacío 8, llamada a clamp 2458, macro CLAMP 1650, suma en una global 982, en una local 984, data[i] 1053, p < data+count 1055, p < end 929, unroll 4 1053](images/ch18-bench-plain.png) | ![bench optimizado: vacío 2, llamada a clamp 2070, macro CLAMP 827, global 385, local 258, data[i] 532, p < data+count 407, p < end 269, unroll 4 393](images/ch18-bench-opt.png) |

(`v32sim -r --fast --max-frames=20 --screenshot-at=5 bin/bench.v32`. Los números son ciclos entre dos lecturas del contador de ciclos; la fila "empty", el coste de las propias dos lecturas, es de 8 ciclos sin optimizar y 2 optimizado.)

Una compilación con `-g` también genera el gemelo (desde v32cc 20261203-dev; las versiones anteriores se detenían, mira el [capítulo 17](17-debugging.es.md#-g-y-los-archivos-de-depuración)), pero depura la compilación normal con `NO_OPT=1`: el optimizador mueve código y mantiene variables en registros.

## Cuándo no fiarse del optimizador

`-O3` dice "aggressive" en su propia ayuda, y lo es. Mantén los hábitos que lo hacen seguro:

- **Ejecuta el gemelo, no te limites a compilarlo.** El cartucho normal es la referencia; si el gemelo difiere en algo que no sea la velocidad, es un fallo del optimizador (o un fallo tuyo que la compilación normal oculta: las variables locales sin inicializar se comportan de otra forma cuando viven en registros). Compara las pantallas fotograma a fotograma con `--screenshot-at` y el mismo `--input`.
- **Declara `volatile` lo que cambia a espaldas del compilador.** v32cc marca los accesos a objetos volátiles (`;@v`) y el optimizador ni los elimina ni los reordena. Una palabra que escribe otra parte del sistema (el `v32_yield_deadline` de más abajo, un indicador de un planificador) lo necesita.
- **El ensamblador escrito a mano gana poco**, y un `asm` en línea que toque `BP` o `SP` hace que el compilador diga `escapes=all` para esa función: no se promueve nada en ella.
- **Las pasadas de bucles conocen una sola forma de bucle**: con contador, una salida, ningún `CALL` en el cuerpo, y límites inmediatos para `loop-index`. Un bucle de otra forma se deja como está; eso es correcto, solo que no es más rápido. Si un bucle caliente no se aceleró, lee su ensamblador en `obj/xOpt.asm` y busca lo que estorba (una llamada, un parámetro puntero que se recarga de memoria en cada pasada: mira [puntero frente a índice](#puntero-frente-a-índice)).
- **El código crece.** `-O3` desenrolla y expande en línea; la ROM y el número de instrucciones de una función aumentan (`spread`: de 47 a 120). Dile qué funciones son `cold`.
- **Mide.** "Debería ser más rápido" no es un resultado. `bench.c` es una plantilla: dos lecturas de `get_cycle_counter()` alrededor de la llamada, y una captura de pantalla.

## Ensamblador en línea

Cuando el C no puede expresar lo que quieres (la CPU tiene `IMIN`, `IMAX`, `LEA`, `MOVS`, y puertos para los que C no tiene sintaxis), un bloque `asm` pone instrucciones dentro de la función:

```c
asm
{
    "mov R0, {value}"
    "mov R1, {high}"
    "imin R0, R1"
}
```

Cada cadena es **una línea de ensamblador**, que se copia en la salida. Antes de copiarla, v32cc sustituye:

| Escrito | Se convierte en |
|---|---|
| `{x}` | el operando de la variable `x`: `[BP+2]` para un parámetro, `[BP-1]` para una local, `[global_x]` para una global |
| `{&x}` | la etiqueta de una global o de una función (así, `mov R0, {&hits}` es `mov R0, global_hits`); para una local o un parámetro la línea debe ser `mov Rn, {&local}`, que se convierte en `lea Rn, [BP+off]` |

Lo que guarda el compilador: **nada**. Un bloque `asm` es una sentencia, y entre sentencias v32cc no mantiene ningún valor en un registro (cada variable está en memoria, como mostró el listado de arriba), así que R0 a R13 son tuyos; debes dejar BP y SP como los encontraste. Una función cuyo cuerpo es solo un bloque `asm` **devuelve lo que contenga R0 al final**. Una función `naked` no recibe prólogo ni epílogo, así que el bloque es todo lo que hay, y el `ret` lo escribes tú.

[`asmdemo.c`](examples/ch18-advanced/asmdemo.c) tiene cinco usos. El primer par, el mismo *clamp* en C y con `IMIN` e `IMAX` de la CPU:

```c
int clamp_asm( int value, int low, int high )
{
    asm
    {
        "mov R0, {value}"       // {value} es el operando del parámetro: [BP+2]
        "mov R1, {high}"        // [BP+4]
        "imin R0, R1"           // R0 = min( value, high )
        "mov R1, {low}"         // [BP+3]
        "imax R0, R1"           // R0 = max( R0, low ): el resultado se queda en R0
    }
}
```

El compilador lo convierte en el cuerpo de la función, de cinco instrucciones entre las líneas del marco (el *clamp* en C es una prueba, un salto, otra prueba y otro salto; el par `IMIN`/`IMAX` no tiene saltos):

```asm
__function_clamp_asm:
  push BP
  mov BP, SP
  mov R0, [BP+2]
  mov R1, [BP+4]
  imin R0, R1
  mov R1, [BP+3]
  imax R0, R1
.return:
  mov SP, BP
  pop BP
  ret
```

Los demás: `swap_words` carga dos punteros e intercambia a través de ellos; `hits_address` devuelve `{&hits}` (`mov R0, global_hits`), la dirección de una global; y `cycles_so_far` lee un puerto de E/S en una local, `in R0, TIM_CycleCounter` y luego `mov {used}, R0` (`mov [BP-1], R0`), y el C sigue con `used`. El programa suma los resultados y los muestra: en v32sim la pantalla muestra 591 (200 de los dos *clamps* y de `*hits_address() = a + b`, más la cuenta de ciclos del fotograma en el momento de la lectura: el número es una cuenta de ciclos y cambia si cambias el código que va antes).

Úsalo con moderación: v32opt no puede ver dentro, un error en una línea de `asm` es un error de **v32as** y no de v32cc, y el resultado queda atado a esta CPU. Las razones habituales son un puerto que las cabeceras no envuelven, una instrucción que C no puede expresar (`IMIN`, `IMAX`, `SIN`, `ASIN`, ...), y un bucle interno ajustado a mano.

## Compilaciones de BIOS

La **BIOS** es el programa que la consola ejecuta primero (muestra el logotipo y luego salta al cartucho). `v32cc -b` compila un programa como BIOS: la imagen de la BIOS empieza con el **vector de error** (una llamada a la función `error_handler()`, luego `wait` y `hlt`) en `0x10000000`, y tu `main()` empieza en `0x10000004`, donde la consola lo arranca. Cuando la CPU produce un error, pone el código de error en R0 y la dirección siguiente a la instrucción que falló en R1 y salta al vector, así que `error_handler` los copia primero. [`minibios.c`](examples/ch18-advanced/minibios.c) es una BIOS: `main` pinta la pantalla de azul durante 60 fotogramas y luego ejecuta `asm { "jmp 0x20000000" }`, la primera palabra del cartucho:

```sh
$ v32cc -b minibios.c -o obj/minibios.asm --rom-xml obj/minibios.xml && ./Make.sh
```

`--rom-xml` escribe `<rom type="bios" ...>`, `v32as -b` lo ensambla como BIOS, y packrom exige **exactamente una textura y un sonido** en una BIOS: el ejemplo declara una imagen gris provisional de 16x16 y una décima de segundo de silencio (los escribe `make_assets.py`), donde una BIOS real tiene la textura de la fuente y el sonido de arranque. Ejecútala:

```sh
$ v32sim -B bin/minibios.v32 -r --fast --max-frames=200 --screenshot-at=30 ../ch17-debug/bin/bug_null.v32
```

![El cartucho bug_null ejecutado con minibios: las líneas de texto son filas de puntos, porque la textura de la BIOS no tiene fuente](images/ch18-minibios.png)

El cartucho se ejecuta, así que la BIOS le cedió el control: sus fotogramas azules van antes del fotograma 0 del cartucho, que es donde empiezan las capturas. Las líneas de texto del cartucho son filas de puntos: `print_at` dibuja con la **textura de la BIOS**, y esta es la gris provisional. Esa es la imagen de para qué sirve una BIOS: el texto del cartucho, sus colores y sus pantallas de error son cosas que aporta la BIOS. La mayoría de los programas nunca compilan una; es la base para una BIOS personalizada (una BIOS de depuración, un banco de pruebas) y para cualquier cosa que quiera adueñarse de la máquina.

## --yield-points

Un juego es dueño de la CPU entre dos `end_frame()`. Un **núcleo** (*kernel*) que reparte la máquina entre tareas (v32nix es uno) no puede contar con eso, y la consola no tiene interrupción de temporizador. `--yield-points` hace que el compilador inserte **comprobaciones de desalojo cooperativo**: a la entrada de cada función y en cada iteración de bucle lee el contador de ciclos, lo compara con un plazo límite y llama a una función si ya ha pasado. En [`yield.c`](examples/ch18-advanced/yield.c), compilado con `--yield-points`, el bucle de `crunch()`:

```asm
.for_9_continue:
  mov R0, [BP-2]
  mov R1, R0
  iadd R1, 1
  mov [BP-2], R1
  in R0, TIM_CycleCounter       ; la comprobación, 4 instrucciones por pasada...
  mov R1, [global_v32_yield_deadline]
  igt R0, R1
  jf R0, .yield_skip_4
  call __function_yield         ; ...y una llamada cuando ha pasado el plazo
.yield_skip_4:
  jmp .for_9_start
```

El programa define los dos símbolos que usan las comprobaciones, `void yield( void )` e `int v32_yield_deadline` (nombres fijados con `--yield-fn=` y `--yield-deadline=`). Aquí `yield` solo cuenta, y `main` reinicia el plazo a 100.000 ciclos al principio de cada fotograma; la pantalla muestra cuántas veces saltaron las comprobaciones:

![yields so far: 20](images/ch18-yield.png)

(Captura en el fotograma 40 del cartucho, sin entrada. Una pasada del bucle de `main` hace dos `crunch( 8000 )`, más de un fotograma de trabajo, así que tarda unos dos fotogramas y el plazo salta una vez en cada uno: 20 *yields* en el fotograma 40.) Opciones: `--yield-points=N` comprueba una de cada N veces, `--yield-points=loops` solo en las funciones que están en un ciclo de llamadas o que hacen llamadas indirectas, y en los saltos hacia atrás de los bucles. Las funciones marcadas `__attribute__((no_yield))` y los bloques `asm` no se instrumentan (úsalo para las funciones auxiliares de la función de *yield* y para las secciones críticas en tiempo), y la biblioteca se compila sin ello. El coste es el que muestra el listado, y por eso **un juego no lo usa**: es para programas que ejecuta un planificador, y el ejemplo está ahí para leerlo.

## El compilador como proceso por etapas

El trabajo que hace v32cc es una cadena de etapas, cada una con su propia entrada y salida, y unas pocas opciones detienen la cadena antes de tiempo y te muestran el resultado intermedio:

```mermaid
flowchart LR
    S["prog.c"] --> T["tokenizar"]
    T --> P["preprocesar<br/>(#include, #define)"]
    P --> A["analizar<br/>(tipos, comprobaciones, el árbol)"]
    A --> G["generar código<br/>(una función cada vez)"]
    G --> L["enlazar<br/>(objetos y bibliotecas)"]
    L --> I["escribir la imagen<br/>(.asm, .xml, Make.sh)"]
    P -. "-E" .-> E["C preprocesado"]
    G -. "-c" .-> O["prog.v32o"]
    I --> V["v32opt, v32as, packrom"]
```

- **Tokenizar y preprocesar**: `v32cc -E t.c` se detiene aquí y muestra el C después del preprocesador (con marcas de línea `# 2 "t.c"`). Con `#define LIMIT 10` en `t.h`, las últimas líneas de la salida son:

  ```c
  int twice( int x ) { return x * 2; }
  int main( void ) { return twice( 10 ); }
  ```
- **Analizar**: los tipos se asignan a medida que se construye el árbol, y la mayoría de los diagnósticos del [capítulo 17](17-debugging.es.md) salen de aquí.
- **Generar**: cada función se convierte por separado en texto de ensamblador. Aquí es donde se escriben las pistas `;@` y las marcas de `-g`.
- **`-c`** se detiene después de la generación de código y escribe un **objeto**, `t.v32o`, que es **texto**:

  ```text
  V32O 1
  func twice e 2 0 101 t.c
  Ftwice:
    push BP
    mov BP, SP
    mov R0, [BP+2]
    imul R0, 2
  .return:
    mov SP, BP
    pop BP
    ret

  func main e 3 1 127 t.c
  ref twice
  Fmain:
    ...
  ```

  un registro por función (nombre, exportada, tamaños) con su código y los nombres a los que hace referencia (`ref twice`). Como los objetos son texto, el **enlazado** es trabajo con texto: escoge las funciones alcanzables desde `main` y las une con las de la biblioteca. Los proyectos de varios archivos son el [capítulo 14](14-multi-file-projects.es.md).
- **Escribir la imagen**: el ensamblador del programa, la definición de la ROM (`--rom-xml`) y los scripts de compilación.

El árbol de código fuente también tiene las etapas como programas separados (un preprocesador, un compilador propiamente dicho y un enlazador); el `v32cc` que usa este libro es el programa único que las ejecuta en orden, y el único que se compiló para las ejecuciones que se muestran aquí.

## Una lista de comprobación de rendimiento

Todo lo de aquí sale de [`pairs.c`](examples/ch18-advanced/pairs.c) (pares de funciones escritas de las dos formas, para que el compilador no pueda simplificarlas) y de [`bench.c`](examples/ch18-advanced/bench.c) (los bucles, cronometrados). Las "instrucciones" se cuentan en el ensamblador que escribe v32cc, la función entera incluidas las líneas del marco (`push BP`, `mov BP, SP`, y tres al final). Los "ciclos" son el contador de ciclos entre dos lecturas en v32sim, con 64 elementos cada vez.

### Desplazamiento frente a división

| Función | Genera | Instrucciones |
|---|---|---|
| `a_div8( x )` `x / 8` con signo | `idiv R0, 8` | 7 |
| `b_shr8( x )` `x >> 3` con signo | una secuencia de seis instrucciones (abajo) | 12 |
| `c_ushr8( x )` `x >> 3` sin signo | `shl R0, -3` | 7 |
| `d_udiv8( x )` `x / 8` sin signo | `shl R0, -3` | 7 |
| `a_mul8( x )` / `b_shl8( x )` | `imul R0, 8` / `shl R0, 3` | 7 / 7 |
| `a_mod8( x )` / `b_and7( x )` | `imod R0, 8` / `and R0, 7` | 7 / 7 |
| `x / 10` y `x % 10` sin signo | `mov R1, 10` y luego `call __v32cc_udivmod` | 8, más unas 12 en la rutina |

```asm
  mov R0, [BP+2]
  mov R1, R0
  ilt R1, 0                 ; R1 = 1 si x es negativo
  imul R1, -1               ; ... 0 o -1, una máscara
  xor R0, R1                ; invierte si es negativo
  shl R0, -3                ; el desplazamiento a la derecha de la CPU es solo lógico
  xor R0, R1                ; vuelve a invertir
```

Aquí la división **no** es lenta, así que `x / 8` es una sola instrucción y la mejor opción para un valor con signo: un `>>` con signo cuesta seis, porque la CPU solo tiene el desplazamiento lógico y v32cc construye el aritmético (y de todas formas `x / 8` y `x >> 3` dan resultados distintos con números negativos: [capítulo 17](17-debugging.es.md#con-signo-frente-a-sin-signo-y-los-desplazamientos)). Escribe `>>` cuando el valor no tenga signo o quieras bits; escribe `/` cuando quieras un cociente. Una división **sin signo** por algo que no sea una potencia de dos es una llamada: la CPU divide números con signo, y v32cc llama a una rutina compartida de una docena de instrucciones que comprueba el bit alto (contadas en su código fuente). Usa `int` para las cantidades que divides.

### Float frente a int

| Función | Instrucciones |
|---|---|
| `a_half_int( int x )`: `x / 2` | 7 |
| `b_half_float( float x )`: `x * 0.5` | 8 |
| `a_mix( int x, float y )`: `x * y` | 9 |
| `b_mix( float x, float y )`: `x * y` | 8 |

Una operación de coma flotante es una instrucción como cualquier otra (`fmul`), pero necesita su constante en un registro (`mov R1, 0x3F000000` para 0.5), y una expresión mixta recibe un `cif` (convertir int a float) delante. En la tabla: la división entera es la más corta, la multiplicación toda en float es **una** instrucción más larga, y la mixta **dos** (el `cif` y la carga del parámetro float). Todo son ciclos de sobra; la lección es sobre precisión y truncamiento ([capítulo 17](17-debugging.es.md#float-frente-a-int)), no sobre velocidad: el código en coma flotante no es caro en esta CPU, así que elige float por lo que significa.

### Copias de structs

| Función | Instrucciones |
|---|---|
| `a_sum_by_value( Body b )` (4 palabras) en la función llamada | 12 |
| la llamada con un struct por valor | 8 instrucciones para copiar el argumento, luego `call` |
| `b_sum_by_pointer( Body* b )` en la función llamada | 16 |
| la llamada con un puntero | `lea`, `mov`, `call` |
| `a_copy_fieldwise` (4 campos) | 17 |
| `b_copy_whole` (`saved = *b`) | 16 |

Por valor, la función llamada es más corta (lee sus parámetros de `[BP+2]` a `[BP+5]`), pero quien llama copia cada palabra: 22 instrucciones para un struct de 4 palabras frente a 19 por puntero, y la diferencia crece en dos instrucciones por cada palabra que tenga el struct. **Pasa un struct por puntero salvo que tenga una o dos palabras.** La asignación `saved = *b` es una copia de las palabras con un par de `mov` cada vez (`mov R2, [R0+1]` / `mov [R1+1], R2`), algo más corta que escribir los campos, y sigue siendo correcta cuando añades un campo.

### Tablas de salto de switch

```asm
  mov R1, R0
  ilt R1, 0
  jt R1, .case_61           ; por debajo del primer caso: el default
  mov R1, R0
  igt R1, 5
  jt R1, .case_61           ; por encima del último caso: el default
  mov R1, .jtab_1
  iadd R1, R0
  mov R1, [R1]
  jmp R1                    ; una tabla de direcciones de código, una palabra por caso
```

Con cinco o más casos consecutivos, `switch` es una **tabla de saltos**: 11 instrucciones para llegar al caso, sea cual sea, y luego las 2 del propio caso (`b_switch`). La cadena de `if` (`a_if_chain`) cuesta **3** por cada prueba fallida (`mov R0, [BP+2]` / `ieq R0, k` / `jf`) y su último caso, `kind == 5`, 20 instrucciones hasta llegar a la respuesta. El punto de equilibrio está cerca del cuarto caso: para `kind` 0, 1 y 2 la cadena es más corta (5, 8 y 11 instrucciones frente a las 13 del switch), y a partir de `kind` 3 lo es el switch, que tarda lo mismo para todos los casos. Un switch de dos o tres casos, o con valores muy separados (recurre a una cadena de comparaciones), no aporta nada; una máquina de estados de una docena de estados ([capítulo 6](06-game-loop-and-timing.es.md#una-máquina-de-estados-para-título-partida-y-fin-de-partida)) sí.

### Bucles y llamadas en el bucle interno

`a_loop_calls` suma 64 números a través de `clamp( table[ i ], 0, 100 )`, una función; `b_loop_macro` lo hace con una macro. (Contado para un valor dentro de los límites.) La prueba y el paso del bucle cuestan 8 por pasada en los dos. La versión con llamada gasta 16 instrucciones en quien llama (el grueso son los almacenamientos de argumentos: `mov [SP], R1`, `mov R1, 0`, `mov [SP+1], R1`, ...) y **14** en el propio `clamp`, con su marco: 38 por elemento. La macro son 27, pero **evalúa `table[ i ]` tres veces**, que es también el peligro de la macro: si `v` fuera `next()`, se llamaría tres veces. Medido en v32sim:

| 64 elementos | ciclos `-O0` | ciclos `-O3` |
|---|---|---|
| llamada a `clamp()` | 2458 | 2070 |
| macro `CLAMP` | 1650 | 827 |

El optimizador **no elimina la llamada**: a `-O3` `clamp` sigue llamándose (lo que gana viene del bucle que rodea la llamada, cuyas variables pasaron a registros), porque su expansor en línea rechaza cualquier cuerpo con un salto, y un `?:` es un salto (así que `static inline` no cambiaría esto; sí lo cambia para `sq` de [las pistas](#las-pistas), que no tiene ninguno). En un bucle caliente, escribe la expresión dentro del bucle (una macro, teniendo en cuenta sus tres evaluaciones), o haz que la función no tenga saltos. Y no pongas una **llamada** en un bucle que quieras desenrollar.

### Global frente a local

| 64 elementos | ciclos `-O0` | ciclos `-O3` |
|---|---|---|
| `a_sum_into_global`: `total += table[ i ]` | 982 | 385 |
| `b_sum_into_local`: `sum += table[ i ]` | 984 | 258 |

A `-O0` son **iguales**: `mov R0, [global_total]` cuesta lo mismo que `mov R0, [BP-1]`. La diferencia está en lo que se le permite hacer al optimizador: una local a la que nada apunta puede vivir en un registro (la suma se queda en `R4`), mientras que la global se sigue cargando y guardando en cada elemento, incluso en el bucle desenrollado. Así que: **acumula en una local y guarda en la global una sola vez, después del bucle.** Aquí eso vale un tercio del tiempo: 258 ciclos frente a 385.

### Puntero frente a índice

| 64 elementos | ciclos `-O0` | ciclos `-O3` |
|---|---|---|
| `a_sum_indexed`: `data[ i ]`, `i < count` | 1053 | 393 (532 con `#pragma nounroll`) |
| `b_sum_pointer`: `p < data + count` | 1055 | 407 |
| `c_sum_pointer_end`: `p < end`, `end` calculado una vez | 929 | 269 |

Escritos con puntero o con índice, los bucles cuestan **lo mismo** a `-O0` (16 instrucciones por pasada, contadas: el puntero se ahorra el `iadd` de la dirección y lo devuelve en la prueba). Lo que importa es si algo se **vuelve a calcular**: `p < data + count` evalúa `data + count` en cada pasada (dos cargas y una suma). A `-O3`, `loop-hoist` lo calcula una vez delante del bucle, pero eso ocurre después de que las pasadas de desenrollado hayan mirado el bucle y lo hayan descartado, así que el bucle se queda normal (407). Calcular `end` tú mismo ahorra 2 instrucciones por pasada a `-O0` (14 frente a 16, contadas; 929 frente a 1055, medidos) y, como el bucle tiene entonces la forma que conoce el desenrollador, llega a 269 a `-O3`. **Saca el límite fuera del bucle.**

### Desenrollado de bucles

`#pragma unroll 4` (o el comportamiento por defecto del optimizador) repite el cuerpo cuatro veces por prueba. Para la suma de 64 elementos, la ganancia medida es de 532 a 393 ciclos (aquí `data` y `count` son parámetros: cuatro elementos cuestan 20 instrucciones más una prueba de tres, menos de 6 por elemento, frente a 8 en el bucle sin desenrollar); el desenrollado `full` de un bucle con una cuenta pequeña y conocida elimina el bucle por completo (`spread`, de 47 a 120 instrucciones); las dos cosas cuestan código. Desenrolla el bucle que sea caliente y de cuerpo corto, y nada más.

## Errores comunes

- **Optimizar antes de medir.** Pon en el juego el medidor de ciclos del [capítulo 17](17-debugging.es.md#la-caja-de-herramientas-dbgh), encuentra la función (`--profile-by=function`) y luego cámbiala.
- **Compilar el gemelo sin `-O1`.** Las pistas son lo que le dice a v32opt que los registros los guarda quien llama y que tu `nounroll` existe.
- **Un pragma delante de la función.** Va dentro de la función, delante del `for`.
- **Una llamada en un bucle que querías desenrollar.** Expande en línea la función llamada, o saca la llamada del bucle.
- **Contar con el optimizador para un acumulador global.** Usa una local.
- **Un `asm` que cambia BP o SP.** La función deja de optimizarse, y el marco de la siguiente función queda mal.
- **Distribuir solo el gemelo.** Prueba los dos. Cuando difieren, la compilación normal es la especificación.
- **Depurar el gemelo.** Depura la compilación normal (`NO_OPT=1`): las variables del gemelo viven en registros y sus líneas están fusionadas.
- **`--yield-points` en un juego.** Cuesta cuatro instrucciones por pasada de bucle, para darle una oportunidad a un planificador que no está ahí para aprovecharla.

## Referencia rápida

| Tarea | Cómo |
|---|---|
| pistas y el gemelo optimizado | `v32cc -O1 game.c ...` y luego `./Make.sh`; el gemelo es `bin/gameOpt.v32` |
| saltarse el gemelo | `NO_OPT=1 ./Make.sh` |
| ejecutar el optimizador a mano | `v32opt -O3 obj/game.asm -o obj/gameOpt.asm -v` |
| desactivar una pasada | `-fno-loop-unroll-partial`, etc. (`v32opt --help`) |
| qué pistas se escribieron | `grep '^;@' obj/game.asm` |
| expandir en línea / nunca | `static inline`, `__attribute__((noinline))` |
| desenrollar / no | `#pragma unroll [N\|full]` / `#pragma nounroll` delante del `for` |
| ensamblador en línea | `asm { "mov R0, {x}" }`; `{&x}` para una dirección |
| una BIOS | `v32cc -b`, exactamente una textura y un sonido |
| comprobaciones para un planificador | `--yield-points[=N\|loops]`, `no_yield` |
| las etapas | `-E` (C preprocesado), `-c` (un `.v32o` de texto) |
| cronometrar un trozo de código | dos lecturas de `get_cycle_counter()` a su alrededor, dentro de un fotograma |

---

← [17. Depuración](17-debugging.es.md) · [Índice](README.es.md)
