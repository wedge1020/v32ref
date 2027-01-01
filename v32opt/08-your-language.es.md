[English](08-your-language.md) | **Español** | [Français](08-your-language.fr.md)

# 8. Tu lenguaje y v32opt

> **Itinerario:** creador de juegos. Necesitas las herramientas del [capítulo 4](04-the-optimized-twin.es.md) para tu lenguaje, y v32sim para medir. No hace falta leer ensamblador; los recuadros marcados *para lectores de ensamblador* se pueden saltar.

v32opt nunca ve tu C, tu C++ ni tu Lua. Lee el ensamblador que escribió tu compilador, y lo que puede hacer depende de lo que ese ensamblador le cuente. Algunos compiladores cuentan mucho: qué registros puede cambiar una llamada, qué funciones son pequeñas, qué cuenta cada bucle. Otros no dicen nada, y el optimizador tiene que suponer lo peor. Este capítulo recorre las formas de escribir un programa de Vircon32 (C con el compilador oficial o con v32cc, C++ con v32c++, Lua con v32lua, ensamblador a mano) y muestra, con mediciones, lo que cada una obtiene del optimizador y cómo darle más. Termina con el único tipo de programa con el que el optimizador no puede trabajar: un cartucho desmontado por un desensamblador.

## Contenido

- [Lo que el compilador le cuenta al optimizador](#lo-que-el-compilador-le-cuenta-al-optimizador)
- [C con el compilador oficial](#c-con-el-compilador-oficial)
- [C con v32cc, y su `-O1`](#c-con-v32cc-y-su--o1)
- [C++ con v32c++](#c-con-v32c)
- [Lua con v32lua](#lua-con-v32lua)
- [Ensamblador a mano](#ensamblador-a-mano)
- [Un cartucho desensamblado no](#un-cartucho-desensamblado-no)
- [Resumen](#resumen)

## Lo que el compilador le cuenta al optimizador

Todo compilador escribe ensamblador, y el ensamblador tiene comentarios. Los compiladores de las v32tools usan comentarios que empiezan por `;@`, llamados **pistas** (*hints*), para contarle a v32opt lo que saben de su propia salida. No necesitas leerlas; necesitas saber si tu compilación las tiene, porque deciden cuánto se le permite hacer al optimizador. La primera línea del ensamblador lo dice:

```sh
$ head -1 obj/game.asm
;@hints 1 abi=caller-save
```

La pista más importante es esa, la **convención de llamada** (`abi`): la regla sobre qué registros puede cambiar una función. Decide si el optimizador puede darles a las variables de una función un registro propio sin añadir instrucciones para guardarlo y restaurarlo.

| Tu compilación | Cabecera | Qué más dice | Qué supone v32opt |
|---|---|---|---|
| C, `compile` oficial | ninguna | nada | las reglas del compilador oficial: una función guarda cada registro que cambia |
| C, v32cc | ninguna | nada (sin `-O1`) | lo mismo |
| C, v32cc `-O1` | `;@hints 1 abi=caller-save` | de cada función: si llama a otras (`leaf`), si las direcciones de sus variables salen de ella (`escapes`), qué registros cambia una llamada a ella (`clobbers`), si no devuelve nada (`returns=0`), `inline`/`noinline`; los bucles marcados con `#pragma unroll` | una llamada puede cambiar cualquier registro |
| C++, v32c++ | lo que escriba su compilador de C | con `--compiler=v32cc --compiler-opt=-O1`, lo mismo que v32cc `-O1` ([más abajo](#c-con-v32c)) | como para ese compilador |
| Lua, v32lua | `;@hints 1 abi=caller-save lang=lua` | de cada función: escapes, cuántos valores devuelve, qué registros cambia cada rutina del entorno de ejecución (`clobbers`); los bucles `for` numéricos; el código que se ejecuta pocas veces (`;@cold`) | una llamada puede cambiar cualquier registro, y las pasadas de Lua están activadas |
| ensamblador, a mano | ninguna, salvo que la escribas tú | lo que escribas tú ([capítulo 16](16-what-compilers-tell-the-optimizer.es.md#escribir-pistas-a-mano)) | las reglas oficiales |
| v32cc (o v32c++ a través de él) con `-g` | | de dónde viene cada instrucción (`;@src FILE:LINE`) | se usa para depurar, no para la velocidad ([capítulo 19](19-debugging-optimized-code.es.md)) |

v32opt lee la cabecera por sí mismo (`--abi auto`, el valor por defecto, en su `--help`), y con `-v` dice lo que encontró: `Compiler hints found (calling convention: caller-save).`

El resto del capítulo mide lo que significa la tabla, con dos programas.

- [`examples/ch08-languages/work.c`](examples/ch08-languages/work.c) es el `busy.c` del capítulo 6 recortado para que también lo compile el compilador oficial: la O cruza la pantalla, y cada 30 fotogramas además ejecuta un cálculo de 3000 vueltas que llama a una función pequeña en cada vuelta. El fotograma con el cálculo es el más lento, así que el **mayor** número de ciclos por fotograma es el tiempo del cálculo. [`cycles.sh`](examples/ch08-languages/cycles.sh) ejecuta cartuchos durante 1200 fotogramas e imprime la media y el mayor número de ciclos por fotograma, con la firma del capítulo 5 (la misma firma significa los mismos fotogramas).
- Pong, en cada serie de lenguajes, medido con el `levels.sh` del [capítulo 5](05-choosing-a-level.es.md#un-script-que-mide-todos-los-niveles).

Cada compilación de este capítulo tuvo la misma firma que su cartucho normal.

## C con el compilador oficial

Las DevTools oficiales de Vircon32 compilan C con `compile`, y no hay ningún script generado con un gemelo dentro. Añadir el gemelo a tu propia compilación son cuatro comandos: optimizar el ensamblador, ensamblar el resultado y empaquetarlo con una copia de tu XML que nombre el programa optimizado. [`stockbuild.sh`](examples/ch08-languages/stockbuild.sh) lo hace para un programa de un solo archivo, ambos cartuchos, con las convenciones del capítulo 4 (`-O3` salvo que des otras opciones, `NO_OPT=1` para saltarse el gemelo, un gemelo fallido es solo un aviso):

```sh
$ cd examples/ch08-languages
$ sh stockbuild.sh work
$ sh cycles.sh bin/work.v32 bin/workOpt.v32
bin/work.v32           mean   2893   max  84134   sig 2983849045
bin/workOpt.v32        mean   2547   max  75085   sig 2983849045
```

El programa del gemelo ocupa 860 bytes en lugar de 1232, y el cálculo es un 11 % más rápido. Es lo mínimo que obtiene el optimizador de todas las compilaciones de C que siguen, y la razón es que la salida del compilador oficial no dice nada de sí misma, así que v32opt debe respetar sus reglas:

> [!NOTE]
> **Para lectores de ensamblador.** El compilador oficial guarda cada registro que usa una función, así que `mix()` empieza con `push R1` y termina con `pop R1`. `inline` no pega una función que apila y desapila (`-d` dice: `Skipped __function_mix: modifies SP/BP`), así que las 3000 vueltas la siguen llamando con `call`. Y el contador de bucle `i` se queda en memoria: las pasadas promote necesitarían un registro que la función ya guarda. Lo que hizo `-O3` aquí fue pegar unas pocas funciones de biblioteca diminutas (las que no apilan nada), borrar las que ya no se llamaban, simplificar movimientos y reescribir las comprobaciones de los bucles.

El compilador oficial tiene sus propias pequeñas incoherencias con sus reglas (el archivo `ISSUES` de v32opt describe una). v32opt nunca las empeora, pero no puede repararlas.

## C con v32cc, y su `-O1`

v32cc escribe código con menos instrucciones de entrada, y su script generado construye el gemelo. El mismo programa:

```sh
$ v32cc work.c -o obj/work.asm --rom-xml obj/work.xml
$ ./Make.sh
$ sh cycles.sh bin/work.v32 bin/workOpt.v32
bin/work.v32           mean   2492   max  72129   sig 2983849045
bin/workOpt.v32        mean   1752   max  51082   sig 2983849045
```

Ahora `mix()` se pega dentro del bucle, y el cálculo es un 29 % más rápido. Pero eso es v32cc sin pistas, así que v32opt sigue suponiendo las reglas oficiales. **`-O1` es la forma de contarle más.** No hace que v32cc optimice nada (de `-O0` a `-O3` todas dan el mismo código de v32cc); hace que v32cc escriba las pistas:

```sh
$ v32cc -O1 work.c -o obj/work.asm --rom-xml obj/work.xml
$ head -1 obj/work.asm
;@hints 1 abi=caller-save
$ ./Make.sh
$ sh cycles.sh bin/work.v32 bin/workOpt.v32
bin/work.v32           mean   2492   max  72129   sig 2983849045
bin/workOpt.v32        mean   1035   max  29334   sig 2983849045
```

El cartucho normal es el mismo programa que antes (las pistas son comentarios, que el ensamblador se salta). El gemelo hace el cálculo en el 41 % del tiempo: con la convención conocida, el contador del bucle vive en un registro, sin nada que guardar, y como v32cc también dice que `calculation` no devuelve nada (`returns=0`), su bucle se puede desenrollar de cuatro en cuatro vueltas ([capítulo 13](13-inlining-and-loops.es.md)). Por eso este gemelo es 4 bytes más grande que el programa normal. Las tres compilaciones de C lado a lado:

| `work.c` compilado con | programa normal | gemelo (`-O3`) | cálculo, normal | cálculo, gemelo | más rápido en |
|---|---|---|---|---|---|
| `compile` oficial | 1232 bytes | 860 bytes | 84.134 ciclos | 75.085 ciclos | 11 % |
| v32cc | 992 bytes | 780 bytes | 72.129 ciclos | 51.082 ciclos | 29 % |
| v32cc `-O1` | 992 bytes | 996 bytes | 72.129 ciclos | 29.334 ciclos | 59 % |

En un juego completo el efecto es menor, porque un juego no es un único bucle crítico. El Pong en C de la serie de v32cc, con la partida de demostración del capítulo 5:

| Pong en C | normal | gemelo `-O3` | gemelo `-Os` |
|---|---|---|---|
| v32cc | 18972 bytes, max 5361 | 17412 bytes, max 3827 | 17248 bytes, max 3975 |
| v32cc `-O1` | 18972 bytes, max 5361 | 17156 bytes, max 3575 | 16992 bytes, max 3712 |

(max: el mayor número de ciclos en un fotograma, fotogramas 261 a 10.655. Las medias apenas cambian, 1738 y 1724 con `-O3`: la mayoría de los fotogramas de Pong hacen demasiado poco para que se note).

Solo tienes que dar `-O1` una vez. El `Make.sh` generado repite el comando de compilación con el que se escribió, así que, una vez que has compilado con `-O1`, cada `./Make.sh` también lo hace.

Hay una condición, y de ella trata el [capítulo 7](07-when-something-breaks.es.md): la cabecera es la promesa de v32cc de que todo el programa sigue su convención. Si el programa tiene bloques `asm { }` tuyos, también deben seguirla, o el gemelo puede romperse donde el cartucho normal funciona por suerte.

## C++ con v32c++

v32c++ convierte C++ en C y se lo pasa a un compilador de C: el `compile` oficial por defecto, o v32cc con `--compiler=v32cc`. En ambos casos su script generado construye el gemelo. El Pong de la serie de v32c++, con un jugador que empieza una partida y se mueve (entrada `A@10-12,Down@20-40`, fotogramas 261 a 2000):

| Pong en C++, compilador de C | normal | `-O2` | `-O3` | `-Os` |
|---|---|---|---|---|
| `compile` oficial | 26400 bytes, 3706 / 4303 | 21740, 3459 / 4043 | 21264, 2402 / 2979 | 21164, 2439 / 3120 |
| v32cc (`--compiler=v32cc`) | 22024 bytes, 3451 / 3995 | 20632, 3281 / 3804 | 20300, 2246 / 2839 | 19980, 2282 / 2945 |

(Ciclos por fotograma, media / máximo). El C++ a través del compilador oficial gana mucho con el optimizador, una quinta parte de su tamaño y más de un tercio de su tiempo medio, porque el C que escribe v32c++ es regular y repetitivo, y el compilador oficial es el que más deja por limpiar. A través de v32cc ambas compilaciones son más pequeñas y más rápidas, y el gemelo sigue siendo el más rápido.

Por defecto v32c++ no le pide pistas a v32cc. `--compiler-opt` le da al compilador de C una opción más en los scripts generados (repítela para dar más), así que esto las pide:

```sh
v32c++ --compiler=v32cc --compiler-opt=-O1 -o obj/pong.c pong.cpp
```

La línea de compilación de su `Make.sh` es entonces `v32cc -S --target-compat=v32cxx -O1 obj/pong.c -o obj/pong.asm`, y `obj/pong.asm` empieza por `;@hints 1 abi=caller-save`. Para Pong eso dio un gemelo `-O3` de 19780 bytes (2211 / 2618) y un gemelo `-Os` de 19364 (2230 / 2637): más pequeños otra vez, un poco más rápidos de media y unos 220 ciclos más rápidos en el fotograma más cargado, con la misma firma. Probado solo con Pong; la condición del capítulo 7 sobre los bloques `asm` también se aplica al programa en C++. (`--compiler-opt` está en v32c++ 20261204-dev; `--assembler-opt` hace lo mismo para el ensamblador).

## Lua con v32lua

Un programa de v32lua lleva su entorno de ejecución: el código que implementa las tablas, las cadenas, las llamadas a funciones y la memoria. Eso es la mayor parte del cartucho, y es lo mismo en todos los juegos en Lua, así que las ganancias del optimizador en él son parecidas de un juego a otro. v32lua escribe más pistas que ningún otro compilador, y su cabecera dice además el lenguaje: `lang=lua`. Eso activa las dos pasadas que solo tienen sentido para su salida: `peephole-lua-checks`, que elimina comprobaciones de tipo que el programa ya ha hecho (¿es este valor un número?), y, a partir de `-O2`, `lua-loop-var`, para las variables de los bucles `for` numéricos.

Los scripts generados también pasan `-L lua`, la opción que dice lo mismo. Con la salida actual de v32lua no cambia nada, porque la cabecera ya lo dice; importa para la salida que no tiene cabecera. El Pong de la serie de v32lua (entrada `Start@20-21`, fotogramas 261 a 2025):

| Pong en Lua con `-O3` | gemelo | ciclos por fotograma, media / máximo |
|---|---|---|
| normal (sin optimizador) | 71380 bytes | 4406 / 5463 |
| tal como lo construye el script (cabecera y `-L lua`) | 67376 bytes | 4049 / 5003 |
| `-L c` (pasadas de Lua forzadas a desactivarse) | 67856 bytes | 4102 / 5072 |
| cabecera eliminada, sin `-L` | 67924 bytes | 4133 / 5102 |
| cabecera eliminada, `-L lua` | 67376 bytes | 4049 / 5003 |

Así que aquí las pasadas de Lua valen unos 500 bytes y un 1 % del tiempo, y `-L lua` las recupera incluso sin la cabecera. Las cinco compilaciones jugaron la misma partida.

El [capítulo 5](05-choosing-a-level.es.md#lo-que-dicen-las-cifras) vio que para Lua `-O2` ya consigue casi todo, y que `-O3` da el gemelo más grande. Es una propiedad del entorno de ejecución, así que vale para la mayoría de los juegos en Lua: prueba `V32OPT_FLAGS=-O2` (el script añade `-L lua` por su cuenta).

### Lua en modo entero (`--int`)

v32lua 20270101-release puede hacer que cada número sea un entero de 32 bits (`v32lua --int`, o `--#int` en el programa). Su cabecera termina entonces en `num=int`, y v32opt 20270101-release la lee. Cambian dos cosas para el optimizador:

- **La comprobación de número es otra prueba.** Antes de cada operación aritmética v32lua comprueba que el valor es un número, y convierte una cadena numérica en uno en un bloque que se ejecuta pocas veces (`;@cold`). En modo entero un número es cualquier palabra hasta `0x7EFFFFFF` (`math.maxinteger`), y los valores en caja (tablas, cadenas, `nil`) están por encima, en `0x7F000000`-`0x7FFFFFFF`. `peephole-lua-checks` sigue el rango de cada valor y elimina una comprobación cuando el rango demuestra que es un número: una constante pequeña, un valor comprobado justo antes, un contador de `for` con límites conocidos, o `x & 0xFF`.
- **La aritmética entera de la CPU da la vuelta.** `2130706431 + 1` ya no es un número: es la etiqueta de una función. Así que por defecto v32opt conserva la comprobación de un resultado que *podría* dar la vuelta hasta las etiquetas. En `for i = 1, 10 do g = i + 1 end` la comprobación de `g` desaparece; en `for i = 1, n do g = i + 1 end` se queda, porque nada dice lo grande que es `n`.

Si tu programa nunca sale de `math.mininteger`..`math.maxinteger` (ningún hash ni generador aleatorio que cuente con dar la vuelta), dilo con `-fint-assume-no-tag-wrap`; la opción está desactivada en todos los niveles, así que añádela tú: `V32OPT_FLAGS="-O3 -fint-assume-no-tag-wrap" ./Make.sh`. Para la demo Breakout en modo entero, el recuento que hace el propio v32opt de las comprobaciones de número en todo el cartucho (entorno de ejecución incluido) con `-O3`:

| Breakout `--int` con `-O3` | comprobaciones de número |
|---|---|
| v32opt 20261207 | 313 |
| v32opt 20270101-release | 303 |
| ... con `-fint-assume-no-tag-wrap` | 289 |

Estos recuentos salen del ensamblador; para este capítulo no se cronometraron los gemelos en la consola.

### Bucles sobre tablas globales (`-O3`)

Un juego en Lua guarda gran parte de su estado en tablas globales (`tiles`, `enemies`), y las recorre en bucles: `for i = 1, n do total = total + tiles[i] end`. v32lua comprueba, en cada `tiles[i]`, que `tiles` contiene una tabla y, en modo entero, que `i` está dentro de la parte de array de la tabla. En un bucle esa comprobación se ejecuta en cada vuelta, porque una llamada o un almacenamiento dentro del bucle podría haber puesto otra cosa en `tiles`.

Con `-O3`, v32opt 20270101-release añade `lua-loop-version`, que **copia** un bucle así. Delante de la copia comprueba una vez que las globales contienen tablas; en modo entero, para un bucle `for` contado indexado por su propia variable, comprueba también una vez que todo el rango `1..n` cabe en la parte de array. La copia se ejecuta sin esas comprobaciones, y si una prueba falla, se ejecuta en su lugar el bucle original. Donde el bucle podría cambiar una de las globales (una asignación a ella, o una llamada a una función que pueda asignar globales), la copia continúa en el bucle original desde ese punto, así que el resultado es siempre el mismo. `-d` marca cada bucle copiado (`; [DEBUG lua-loop-version] loop ... copied`), y `-fno-lua-loop-version` desactiva la pasada; `-Os` la deja fuera, porque la copia hace más grande el cartucho.

En el juego en modo entero ARCAVITA (en el simulador, una sesión de 4400 fotogramas, el mismo estado de juego con y sin la pasada) el uso de CPU pasó del 22,76 % al 21,75 % por fotograma, y en la escena más cargada del 34,12 % al 31,94 %; su código creció un 2,8 %. Breakout ejecutó un 3,6 % menos de ciclos en modo entero y un 3,8 % menos en modo float a lo largo de 3000 fotogramas. Así que, para un juego en Lua que recorre tablas globales, ahora vale la pena probar `-O3` frente a `-O2`.

## Ensamblador a mano

El optimizador gana poco con un ensamblador escrito a mano con cuidado: el gemelo del Pong en ensamblador es 4 bytes *más grande* con `-O3`, y su fotograma más cargado un 8 % más rápido ([capítulo 5](05-choosing-a-level.es.md#cuatro-juegos-cinco-compilaciones-cada-uno)). Hay dos razones, y ninguna es culpa tuya:

- Quien lo escribió ya hizo la mayor parte de lo que haría v32opt: ningún movimiento innecesario, valores mantenidos en registros, ninguna preparación de marco donde no hace falta.
- Muchas pasadas reconocen las formas que escribe un compilador: la preparación del marco de una función, los nombres `__function_`, la forma de un bucle compilado. El archivo `ISSUES` de v32opt le pone una cifra: para un programa de prueba, `-O3` gana un 12 % en la versión escrita a mano y un 62 % en la compilada.

Dos cosas que debes saber cuando sí lo ejecutes:

- **v32as optimiza el programa preprocesado.** Las macros, los archivos `%include` y los condicionales se expanden primero (`obj/NAMEPre.asm`), así que el gemelo se construye a partir de eso, y lo que lees en `NAMEOpt.asm` es el programa expandido ([capítulo 4](04-the-optimized-twin.es.md#de-qué-está-hecho-el-gemelo)).
- **Sin cabecera, v32opt supone las reglas oficiales**, que son la suposición segura para código del que no sabe nada. Puedes escribir pistas a mano, cabecera incluida; entonces tu código debe cumplir la promesa, como mostró el capítulo 7 para la de v32cc. El [capítulo 16](16-what-compilers-tell-the-optimizer.es.md) trata de las pistas, y el [capítulo 17](17-writing-assembly-for-the-optimizer.es.md) de las formas que le dan al optimizador algo con lo que trabajar.

## Un cartucho desensamblado no

Un cartucho que no construiste tú, desmontado en ensamblador por un desensamblador, parece un programa que v32opt podría mejorar. No lo es, y el optimizador lo romperá. En un programa construido desde el código fuente, cada lugar al que se refiere el programa (una función, una variable, una cadena, una tabla de datos) tiene un nombre, y el ensamblador calcula las direcciones al construir el cartucho; un programa más pequeño simplemente recibe direcciones nuevas. Un desensamblador no puede saber qué números del programa son direcciones y cuáles son solo números, así que las direcciones de los datos se quedan escritas como números. En cuanto el optimizador elimina una instrucción, todo lo que va detrás se desplaza, y cada uno de esos números apunta al lugar equivocado.

Las DevTools tienen las dos mitades, así que es fácil probarlo. Desmonta el `work.v32` de [más arriba](#c-con-el-compilador-oficial), optimízalo en el nivel más bajo y vuelve a montarlo:

```sh
$ unpackrom bin/work.v32 -o unpacked
$ cd unpacked
$ disassemble work.vbin -o work.asm
$ grep -n 'MOV R1, 0x2000' work.asm
217:  MOV R1, 0x2000012F
$ v32opt work.asm -O1 -o workO1.asm
$ assemble workO1.asm -o work.vbin
$ packrom work.xml -o workO1.v32
$ v32sim -q -r -x --fast workO1.v32 </dev/null
[v32sim] system error 0 at IP=0x2000006F
```

`0x2000012F` es la dirección de la cadena `"O"`, que el programa en C le pasaba a `print_at` por su nombre y que el desensamblador solo podía escribir como un número. `-O1` hizo ocho pequeños cambios y el código salió tres palabras más corto, así que la cadena subió a `0x2000012C`, y el programa sigue leyendo en la dirección antigua, que ahora está más allá del final del cartucho: error de sistema 0, `InvalidMemoryRead` ([códigos de error de la CPU](../asmref.es.md#códigos-de-error-de-la-cpu)). El programa se detiene en cuanto arranca el cartucho. Reensamblado *sin* v32opt, el mismo `work.asm` reconstruye exactamente el cartucho, y funciona como el original. (La línea de `v32sim` está acortada; también se dio la opción de BIOS `-B`. El archivo `ISSUES` de v32opt lista esta limitación).

Optimiza programas de los que tengas el código fuente, a partir del ensamblador que escribe su compilador.

## Resumen

- v32opt solo sabe lo que le cuenta el ensamblador. La primera línea dice si hay pistas: `;@hints 1 abi=...`. Sin ellas, supone las reglas del compilador oficial, lo cual es seguro y deja velocidad sin aprovechar.
- **`compile` oficial**: sin pistas, la ganancia más pequeña (un 11 % en el cálculo de `work.c`). `stockbuild.sh` añade un gemelo a una compilación oficial.
- **v32cc**: compila con **`-O1`** para que escriba las pistas. El cálculo de `work.c`: un 29 % más rápido sin ellas, un 59 % con ellas. El `Make.sh` generado conserva la opción. Tus bloques `asm` deben seguir la convención (capítulo 7).
- **v32c++**: las mayores ganancias a través del compilador oficial, las compilaciones más pequeñas y rápidas a través de `--compiler=v32cc`, y más pequeñas aún con `--compiler-opt=-O1`.
- **v32lua**: la cabecera activa las pasadas de Lua, y `-L lua` hace lo mismo para la salida que no la tiene. `-O2` suele ser el nivel.
- **Ensamblador**: poco que ganar con código cuidadoso. v32as optimiza el programa preprocesado.
- **Nunca** un cartucho desensamblado: sus direcciones son números que el optimizador no puede mover.

| Compilas con | Haz |
|---|---|
| el `compile` oficial | añade el gemelo a tu compilación (`stockbuild.sh` muestra los cuatro comandos) |
| v32cc | `v32cc -O1 ...` una vez; después `./Make.sh` |
| v32c++ | `--compiler=v32cc`, y para las pistas `--compiler-opt=-O1` |
| v32lua | el script tal cual; prueba `V32OPT_FLAGS=-O2` |
| v32as | el script tal cual; no esperes mucho |
| ver lo que se le contó al optimizador | `head -1 obj/NAME.asm`, o `v32opt -v` (`Compiler hints found ...`) |

Anterior: [Cuando algo se rompe](07-when-something-breaks.es.md) · Arriba: [Índice](README.es.md) · Siguiente: [Leer la salida](09-reading-the-output.es.md)
