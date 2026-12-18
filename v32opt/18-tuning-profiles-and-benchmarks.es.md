[English](18-tuning-profiles-and-benchmarks.md) | **Español** | [Français](18-tuning-profiles-and-benchmarks.fr.md)

# 18. Ajuste, perfiles y pruebas de rendimiento

> **Itinerario:** programador con experiencia. Lee primero el [capítulo 13](13-inlining-and-loops.es.md), y el [capítulo 16](16-what-compilers-tell-the-optimizer.es.md) para las pistas. Necesitas v32cc, v32opt, v32as, `packrom`, v32sim y Python 3.

`-O3` es un conjunto de decisiones fijas: cuánto desenrollar, qué longitud puede tener un cuerpo, qué bucles merecen las palabras. Son razonables para un programa del que v32opt no sabe nada. Este capítulo trata de hacerlo mejor para un programa concreto que puedes medir: mover los límites, decirle a v32opt dónde se va el tiempo y dejar que un script busque por ti.

## Contenido

- [El trabajo](#el-trabajo)
- [Dónde quedan los niveles](#dónde-quedan-los-niveles)
- [Los límites de los bucles](#los-límites-de-los-bucles)
- [Una pasada cada vez](#una-pasada-cada-vez)
- [Un perfil](#un-perfil)
- [bench.py](#benchpy)
- [Comparar compiladores y lenguajes](#comparar-compiladores-y-lenguajes)
- [Un método](#un-método)

## El trabajo

[`job.c`](examples/ch18-tuning/job.c) tiene la forma de muchos programas de juegos: un bucle hace casi todo el trabajo, y el resto se ejecuta una vez o casi nunca.

```c
// se ejecuta 200 veces: aquí es donde se van los ciclos
int mix( int start, int count )
{
    int i;
    int sum = 0;
    for( i = 0; i < count; i++ )
        sum += samples[ start + i ] * 3;
    return clip( sum % 4096 );
}
```

Alrededor están `setup()`, que rellena dos arrays una vez, y `verify()`, que comprueba uno de ellos una vez. El programa termina guardando su respuesta donde [`lab.sh`](examples/ch14-partner/lab.sh) la busca, así que cada compilación se comprueba además de medirse.

Se compila con `-O1`, para que v32cc escriba las [pistas](08-your-language.es.md#c-con-v32cc-y-su--o1):

```sh
v32cc -O1 job.c -o var/raw.asm --no-build-scripts
{ echo '; expect: 175163'; cat var/raw.asm; } > var/job.asm
```

[`check.sh`](examples/ch18-tuning/check.sh) hace esto, genera el perfil que se usa más abajo y compara todos los números de laboratorio del capítulo con [`expected.txt`](examples/ch18-tuning/expected.txt). Las órdenes que siguen se ejecutan en `var/`:

```sh
$ sh ../../ch14-partner/lab.sh job.asm -O3
job, -O3: results ok, 243556 cycles, 474 words
```

## Dónde quedan los niveles

| Compilación | ciclos | frente a lo escrito | palabras |
|---|---:|---:|---:|
| tal como está escrito | 514287 | | 291 |
| `-O1` | 514022 | −0,1 % | 285 |
| `-O2` | 355053 | −31 % | 221 |
| `-O3` | 243556 | −53 % | 474 |
| `-Os` | 355053 | −31 % | 221 |

`-O1` casi no hace nada aquí: el coste está en las variables locales que se mantienen en memoria, y moverlas a registros empieza en `-O2`. `-O3` gana otro tercio a cambio de más del doble de palabras. `-Os`, que deja fuera las pasadas que hacen crecer el código, acaba donde `-O2`.

Las pistas importan más que cualquier ajuste de este capítulo. Compilado sin `-O1`, el mismo programa no tiene cabecera `;@hints`, v32opt tiene que suponer que una llamada puede cambiar cualquier registro, y `-O3` solo llega a 484361 ciclos. Decir qué convención sigue el código lo recupera:

| Compilado sin `-O1`, y después | ciclos | palabras |
|---|---:|---:|
| `v32opt -O3` | 484361 | 392 |
| `v32opt -O3 --abi=caller-save` | 243697 | 428 |

> [!IMPORTANT]
> `--abi=caller-save` es una promesa sobre todo el código del archivo. Es cierta para lo que escribe v32cc; un ensamblador escrito a mano o un bloque `asm` que espera que un registro sobreviva a una llamada la vuelve falsa ([capítulo 7](07-when-something-breaks.es.md)). Con v32cc, mejor `-O1`: deja escrita la convención, y bastante más.

## Los límites de los bucles

La mayor parte de lo que añade `-O3` en este programa es el desenrollado parcial: copiar el cuerpo de un bucle para que la prueba y el salto se ejecuten menos a menudo. Sus límites son ajustes, `-f<name>=N` ([referencia rápida](21-quick-reference.es.md#opciones)).

| `-O3` con | copias por vuelta | ciclos | palabras |
|---|---|---:|---:|
| `-fno-loop-unroll-partial` | 1 | 301509 | 234 |
| `-floop-unroll-partial-factor=2` | 2 | 262866 | 376 |
| nada más | 4 | 243556 | 474 |
| `-floop-unroll-partial-factor=8` | 8 | 234904 | 670 |

Cada duplicación ahorra aproximadamente la mitad que la anterior: 38.643 ciclos de 1 copia a 2 (por 142 palabras), 19.310 de 2 a 4 (98 palabras), 8.652 de 4 a 8 (196 palabras).

Los límites del desenrollado completo mueven el otro tipo de bucle. `setup()` y `verify()` tienen bucles de 64 vueltas, por encima del valor por defecto de 16:

```text
job, -O3 -floop-unroll-max-trips=64 -floop-unroll-max-size=512: results ok, 243308 cycles, 789 words
```

315 palabras por 248 ciclos, en código que se ejecuta una vez. Un límite global no puede distinguir los dos tipos de bucle. `#pragma unroll` sí puede, bucle a bucle, si puedes cambiar el código fuente ([capítulo 16](16-what-compilers-tell-the-optimizer.es.md#peticiones-bucles)), y un perfil puede sin eso.

## Una pasada cada vez

Desactivar una pasada muestra lo que vale *aquí*, con todas las demás en su sitio:

| `-O3` y | ciclos | diferencia | palabras |
|---|---:|---:|---:|
| (nada) | 243556 | | 474 |
| `-fno-loop-invert` | 250594 | +7038 | 446 |
| `-fno-loop-hoist` | 249840 | +6284 | 476 |
| `-fno-loop-strength` | 243872 | +316 | 478 |
| `-fno-loop-index` | 243622 | +66 | 487 |
| `-fno-inline` | 243556 | 0 | 474 |

Las diferencias no suman la ganancia total, porque las pasadas preparan código unas para otras. `inline` no encontró nada que hacer en este programa. En otro es la pasada más valiosa que hay ([capítulo 13](13-inlining-and-loops.es.md#en-programas-reales)).

## Un perfil

Un perfil es un recuento de cuántas veces se ejecutó cada línea del ensamblador. `v32prof.py`, un script que viene con v32opt, genera uno: ensambla el programa con salida de depuración, lo ejecuta sin interfaz en v32sim hasta que se detiene o durante `--frames` fotogramas (60 por defecto) y escribe los recuentos.

```sh
$ v32prof.py job.asm -o job.prof
v32prof: 514287 instructions executed, 165 lines covered -> job.prof
$ sh ../../ch14-partner/lab.sh job.asm -O3 --profile job.prof
job, -O3 --profile job.prof: results ok, 235048 cycles, 522 words
```

> [!IMPORTANT]
> Pásale a v32opt el mismo archivo sin optimizar que se perfiló. El perfil va por número de línea: después de que cambien el código fuente o el compilador, vuelve a generarlo.

Con un perfil, las pasadas de bucle juzgan cada bucle por su parte del total de instrucciones ejecutadas. Un bucle **caliente** (un 2 % o más) se desenrolla con más fuerza: los límites se duplican y el factor parcial pasa a ser 8. Uno **frío** (por debajo del 0,1 %) no se invierte ni se desenrolla en absoluto. El resto se trata como siempre. Aquí `mix()` ejecuta el 97 % de todas las instrucciones, `setup()` el 1 % y `verify()` el 0,25 %. Así que el bucle de `mix()` se desenrolla ocho veces, lo que consigue casi todo lo que daba el factor 8 (235048 frente a 234904) con 148 palabras menos, ya que los otros bucles conservan sus cuatro copias.

Los dos umbrales son porcentajes, `-fprofile-hot=N` y `-fprofile-cold=N`. El valor por defecto del frío es prudente. Subido a 5, abarca `setup()` y `verify()`:

| `-O3` con | ciclos | palabras |
|---|---:|---:|
| (sin perfil) | 243556 | 474 |
| `--profile job.prof` | 235048 | 522 |
| `--profile job.prof -fprofile-cold=5` | 236803 | 327 |

La última compilación es más rápida que `-O3` a secas *y* 147 palabras más pequeña. Cede 1755 ciclos frente al perfil con los umbrales por defecto, un 0,7 %, para ahorrar 195 palabras.

`-Os --profile job.prof` da los mismos 355053 ciclos y 221 palabras que `-Os`: un perfil orienta las pasadas de bucle, y las que orienta no se ejecutan en `-Os`.

> [!TIP]
> Un perfil describe una ejecución, y `v32prof.py` ejecuta el programa sin entrada. Un programa que espera a que se pulse un botón solo perfila su espera: para la compilación de perfilado, haz que haga su trabajo por sí solo (un modo demo). Un bucle cuyas líneas no se ejecutaron en absoluto no se considera frío por ello: se trata como si no hubiera perfil.

## bench.py

`testing/bench/bench.py`, en el proyecto v32opt, automatiza las tablas anteriores para todo un directorio, la *batería*: compila cada programa que contiene con cada cadena de herramientas que se le aplique, en cada nivel, ejecuta cada compilación en v32sim y comprueba que cada una sigue calculando la respuesta de `expect.txt`. Un programa para él deja su respuesta en una variable global llamada `result` y se detiene; [`suite/`](examples/ch18-tuning/suite/) contiene `job.c` en esa forma.

```sh
python3 testing/bench/bench.py path/to/suite --profile --tune
```

Las variables de entorno `V32CC`, `V32OPT`, `V32AS`, `V32SIM` (y demás) indican las herramientas si no se encuentran solas. `--profile` añade una fila `+prof` junto a cada nivel. `--tune` empieza en `-O3`, prueba a desactivar cada pasada y a mover cada límite de bucle, se queda con el cambio que más ayuda y repite hasta que ninguno ayuda. Para la compilación de `job.c` con v32cc:

```text
== job / v32cc
scenario  words  cycles  size vs -O0  cycles vs -O0  note
--------  -----  ------  -----------  -------------  ----
-O0         288  514282        +0.0%          +0.0%      
-O1         282  514017        -2.1%          -0.1%      
-O2         218  355048       -24.3%         -31.0%      
-O3         425  243692       +47.6%         -52.6%      
-Os         218  355048       -24.3%         -31.0%      
-O1+prof    282  514017        -2.1%          -0.1%      
-O2+prof    218  355048       -24.3%         -31.0%      
-O3+prof    473  235184       +64.2%         -54.3%      
-Os+prof    218  355048       -24.3%         -31.0%      
tuned       585  235064      +103.1%         -54.3%      
```

y lo que significa `tuned`:

```text
job / v32cc: -O3 -floop-unroll-partial-factor=8
    -O3: 243692 cycles, 425 words  ->  tuned: 235064 cycles (-1.7%), 585 words (+37.6%)
      + -floop-unroll-partial-factor=8           235064 cycles, 585 words
```

Aquí `-O0` significa sin v32opt en absoluto. Los números difieren un poco de los del laboratorio porque bench.py compila a su manera (`v32cc --standard`, y después `v32opt --abi=caller-save`, ya que esa salida no tiene pistas) y añade unas cuantas instrucciones propias para leer el reloj.

Por defecto, `--tune` solo busca menos ciclos. `--tune-metric product` pondera ciclos por palabras, `--tune-metric size` busca lo más pequeño y `--tune-growth 25` rechaza una compilación más de un 25 % mayor que `-O0`. La línea de opciones que muestra es lo que va en tu compilación: para un juego de v32cc, en [`V32OPT_FLAGS`](04-the-optimized-twin.es.md).

> [!NOTE]
> La búsqueda es voraz (*greedy*): un cambio cada vez. Dos ajustes que solo ayudan juntos no se encuentran. Y ajusta para *esta* ejecución de *este* programa: vuelve a medir cuando el programa cambie mucho.

## Comparar compiladores y lenguajes

La batería que viene con bench.py, `testing/bench/primes/`, es un programa (contar los primos hasta 512 de ocho formas) escrito dos veces en ensamblador, en C, en C++ y en Lua. Esta es cada compilación en su ajuste más rápido, de la ejecución con `--profile --tune`:

```text
== all builds, each at its fastest scenario (against the baseline)
build               scenario  words   cycles  speed vs base  size vs base
------------------  --------  -----  -------  -------------  ------------
primes / v32cc      -O3+prof   1026   987179          1.74x       +172.9%
primes / stock      -O3+prof   1098   987265          1.74x       +192.0%
primes / v32c++     -O3+prof   1165   987298          1.74x       +209.8%
primes / asm             -O3    428  1505425          1.14x        +13.8%
primes_tuned / asm     tuned    428  1505425          1.14x        +13.8%
primes / v32lua        tuned  13264  2600873          0.66x      +3427.7%
```

y cada una sin v32opt:

```text
== all builds unoptimized (-O0)
build               words   cycles  speed vs base  size vs base
------------------  -----  -------  -------------  ------------
primes_tuned / asm    392  1508573          1.14x         +4.3%
primes / asm          376  1716670          1.00x         +0.0%
primes / v32cc        826  2961477          0.58x       +119.7%
primes / stock        821  2961486          0.58x       +118.4%
primes / v32c++       907  2961529          0.58x       +141.2%
primes / v32lua     14123  4962318          0.35x      +3656.1%
```

La referencia es el ensamblador sin optimizar. Lee una tabla así con cautela:

- El C compilado empieza en aproximadamente 1,7 veces los ciclos del programa escrito a mano sin optimizar y termina bastante por debajo. v32opt convierte la salida sencilla de un compilador en bucles desenrollados; deja gran parte del programa escrito a mano tal como lo encontró ([capítulo 17](17-writing-assembly-for-the-optimizer.es.md)). Eso no dice nada de lo que *podría* ser el ensamblador si su autor también lo desenrollara.
- Las tres compilaciones de C y C++ terminan a menos de 120 ciclos unas de otras: para este programa, son el mismo programa cuando v32opt acaba.
- El tamaño de la compilación de Lua es sobre todo su biblioteca del entorno de ejecución, que se paga una vez, no por cada línea de tu programa.
- Es un programa de bucles aritméticos compactos sin dibujo. Un juego que pasa su fotograma en llamadas a la consola se comporta de otra forma ([capítulo 5](05-choosing-a-level.es.md#cuatro-juegos-cinco-compilaciones-cada-uno)).

## Un método

1. **Mide primero**, comprobando que la respuesta es correcta: `lab.sh` para un programa que se detiene, [`levels.sh`](05-choosing-a-level.es.md#un-script-que-mide-todos-los-niveles) para un juego.
2. **Dale a v32opt lo que sabe el compilador**: con v32cc, `-O1`.
3. **Prueba los niveles.** Si `-O2` o `-Os` son casi tan rápidos como `-O3`, las palabras extra compran poco.
4. **Perfila**, y mira la parte que se lleva el bucle caliente. Prueba `--profile` con los umbrales por defecto, y después con un `-fprofile-cold` más alto si el tamaño importa.
5. **Busca**, con `bench.py --tune`, si el programa se puede ejecutar como batería.
6. **Quédate solo con lo que compensa**, escribe las opciones en la compilación y ejecuta sobre el resultado las comprobaciones del [capítulo 6](06-is-it-still-my-game.es.md).

Y sabe cuándo parar. En este programa, `-O3` con las pistas valió 270.000 ciclos, casi todos los cuales se pierden sin ellas, y todo lo demás de este capítulo menos de 9.000. Un bucle mejor en el código fuente suele valer más que cualquier opción.

---

Anterior: [Escribir ensamblador para el optimizador](17-writing-assembly-for-the-optimizer.es.md) · Arriba: [Índice](README.es.md) · Siguiente: [Depurar código optimizado](19-debugging-optimized-code.es.md)
