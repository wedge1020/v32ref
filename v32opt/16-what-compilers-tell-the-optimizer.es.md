[English](16-what-compilers-tell-the-optimizer.md) | **Español** | [Français](16-what-compilers-tell-the-optimizer.fr.md)

# 16. Lo que los compiladores le dicen al optimizador

> **Itinerario:** programador con experiencia (y el lector que conoce el ensamblador). Lee primero los [capítulos 11](11-whole-function-analysis.es.md), [12](12-registers-instead-of-memory.es.md) y [13](13-inlining-and-loops.es.md). Necesitas v32opt, v32as, `packrom` y v32sim; v32cc para una sección.

v32opt ve ensamblador, y el ensamblador dice menos que el programa del que salió. Si una palabra del marco se puede alcanzar a través de un puntero, qué registros cambia una llamada, si una carga se puede omitir: el compilador lo sabía, y las instrucciones no lo dicen. Una **pista** es un comentario, que empieza por `;@`, que lo dice. Este capítulo recorre las pistas de una en una, cada una sobre un programa pequeño, con lo que aporta y lo que pasa cuando está mal. El formato completo está en `doc/hints.md` de v32opt.

## Contenido

- [Tres reglas](#tres-reglas)
- [Los programas](#los-programas)
- [Lo que escribe un compilador](#lo-que-escribe-un-compilador)
- [La convención de llamada](#la-convención-de-llamada)
- [Qué registros cambia una llamada](#qué-registros-cambia-una-llamada)
- [Una lista que está mal](#una-lista-que-está-mal)
- [Qué palabras del marco escapan](#qué-palabras-del-marco-escapan)
- [Accesos volátiles](#accesos-volátiles)
- [Peticiones: expansión en línea](#peticiones-expansión-en-línea)
- [Peticiones: bucles](#peticiones-bucles)
- [Código que rara vez se ejecuta](#código-que-rara-vez-se-ejecuta)
- [Escribir pistas a mano](#escribir-pistas-a-mano)
- [Resumen](#resumen)

## Tres reglas

- **Una pista es un comentario.** Un archivo con pistas se ensambla exactamente en el mismo cartucho que el archivo sin ellas. Solo v32opt las lee.
- **Una pista que falta es segura.** Sin ella, v32opt supone lo peor, y un atributo o una palabra clave `;@` que no conoce se ignora.
- **Un hecho erróneo es un programa erróneo.** v32opt comprueba lo que puede comprobar de forma barata y se cree el resto.

La última regla solo se aplica a uno de los dos tipos de pista:

| Tipo | Pistas | Qué son | Si están mal |
|---|---|---|---|
| **hechos** | `abi=`, `clobbers=`, `escapes=`, `returns=`, `;@v` | cosas que quien escribe *sabe* del código | el programa optimizado puede comportarse de otra forma |
| **peticiones** | `inline`, `alwaysinline`, `noinline`, `hot`, `cold`, `;@loop`, `;@cold` | cosas que quien escribe *pide* | el programa es más lento o más grande de lo que podría ser; v32opt sigue comprobando que cada cambio está permitido |

## Los programas

Los programas están en [`examples/ch16-hints/`](examples/ch16-hints/). Son programas de laboratorio, como los del [capítulo 14](14-the-optimizer-as-a-lab-partner.es.md#el-banco-de-pruebas): cada uno guarda sus resultados en la RAM y se detiene, y [`lab.sh`](examples/ch14-partner/lab.sh) lo compila, lo ejecuta en v32sim, comprueba los resultados y cuenta las instrucciones ejecutadas y las palabras de programa. Están escritos como escribe un compilador (funciones llamadas `__function_*`, un marco, variables locales en la pila).

[`variants.sh`](examples/ch16-hints/variants.sh) escribe en `var/` cada variante que se usa más abajo: uno de los programas con una o dos líneas de pista añadidas, de modo que la diferencia entre dos archivos sea la pista.

```sh
$ sh variants.sh
$ sh ../ch14-partner/lab.sh var/sum-hinted.asm -O2
sum-hinted, -O2: results ok, 583 cycles, 71 words
```

[`check.sh`](examples/ch16-hints/check.sh) vuelve a compilar todas las variantes y compara todos los números de este capítulo con los de [`expected.txt`](examples/ch16-hints/expected.txt).

## Lo que escribe un compilador

[`facts.c`](examples/ch16-hints/facts.c) tiene una de cada cosa para la que v32cc tiene una pista:

```c
volatile int flag;
int table[ 16 ];

static inline int half( int x ) { return x / 2; }

__attribute__(( noinline )) void note( int* counter ) { *counter += 1; }

void main()
{
    int hits = 0;
    int sum = 0;
    flag = 1;
    note( &hits );
    #pragma unroll 4
    for( int i = 0; i < 16; i++ )
        sum += half( table[ i ] ) + flag;
    table[ 0 ] = sum + hits;
}
```

```sh
$ v32cc -O1 facts.c -o obj/facts.asm
$ grep ';@' obj/facts.asm | grep -v ';@src'
;@hints 1 abi=caller-save
;@fn __function_half_s0 inline leaf escapes=none clobbers=R0
;@fn __function_note noinline leaf returns=0 escapes=none clobbers=R0-R1
;@fn __function_main returns=0 escapes=-1 clobbers=R0-R2
  mov [global_flag], R0  ;@v
;@loop unroll=4
  mov R2, [global_flag]  ;@v
```

Léelo línea a línea: la convención de llamada; para cada función, lo que se pidió (`inline`, `noinline`) y lo que se sabe de ella (no llama a nada, no devuelve nada, qué palabras de su marco tienen su dirección tomada, qué registros cambia una llamada a ella); los dos accesos a la variable `volatile`; y el bucle que tiene un `#pragma`. `main` tiene `escapes=-1` porque `&hits` se pasa a `note`.

En `-O3` las peticiones se cumplen: `half` se expande en línea, el bucle recibe cuatro copias de su cuerpo por vuelta, `note` sigue siendo una llamada y cada copia del cuerpo sigue cargando `flag`.

Sin `-O1`, v32cc no escribe ninguna de estas líneas. El `compile` oficial tampoco escribe ninguna, y no acepta `#pragma`. v32lua escribe su propio conjunto, descrito en el [capítulo 8](08-your-language.es.md#lo-que-el-compilador-le-cuenta-al-optimizador).

## La convención de llamada

```
;@hints 1 abi=caller-save
```

[`sum.asm`](examples/ch16-hints/sum.asm) suma `weigh(0)` a `weigh(9)`, donde `weigh` calcula un cuadrado por sumas repetidas. Nada en él dice qué convención sigue, así que v32opt supone la del compilador oficial: **una función guarda cada registro que cambia**. Cuando `-O2` mueve dos variables locales de `weigh` a registros, tiene que guardarlos:

```
__function_weigh:               ; el cuadrado de su argumento, calculado sumando
  push BP
  mov BP, SP
    PUSH R4
    PUSH R5
    mov R4, 0
```

Con la línea de cabecera añadida, una llamada puede cambiar cualquier registro, así que no hay nada que guardar:

| | tal como está escrito | `-O2` | `-O3` |
|---|---|---|---|
| `sum.asm` | 783 ciclos, 86 palabras | 623, 75 | 494, 103 |
| `var/sum-hinted.asm` | 783 ciclos, 86 palabras | 583, 71 | 454, 99 |

Los 40 ciclos son dos `PUSH` y dos `POP` en cada una de diez llamadas.

La cabecera es una promesa sobre **todas** las funciones del archivo, incluidas las escritas a mano. Una función que cuenta con que un registro conserve su valor a través de una llamada, o que devuelve un segundo resultado en un registro a un llamador que la alcanza mediante `CALL R0`, rompe esa promesa. No pongas la cabecera en un archivo así.

Una llamada a través de un registro (`call R0`, como con un puntero a función) oculta qué función se ejecuta, así que v32opt tiene que suponer que puede leer cualquier registro. v32cc 20261219-dev o posterior marca sus propias llamadas y prólogos con `;@stackargs`, una promesa de que los argumentos están en la pila:

```
  push BP  ;@stackargs
  call R0  ;@stackargs
```

Con la marca, v32opt 20261219-dev o posterior puede mantener valores en registros en los bucles que están por encima de una llamada así. Esas mismas versiones ven además que no se lee nada después de una llamada a una función `noreturn` (una comprobación en tiempo de ejecución que falla y detiene el programa), y siguen la tabla de saltos de un `switch`. Escribe la marca a mano solo en una función que no lea ningún registro puesto por quien la llama.

## Qué registros cambia una llamada

```
;@fn __function_weigh clobbers=R0-R3
```

La cabecera ayuda dentro de `weigh`. En `main`, el bucle sigue manteniendo sus dos variables en memoria, porque el bucle contiene una llamada, y por lo que sabe v32opt la llamada cambia todos los registros. Una lista `clobbers=` dice cuáles puede cambiar (incluidas las funciones a las que llama), y v32opt puede mantener una variable en cualquier otro a través de la llamada ([capítulo 12](12-registers-instead-of-memory.es.md#una-llamada)).

Tal como está escrita, `weigh` solo escribe `R0` y `R1`, así que la lista cierta más ajustada es `R0-R1`. No aporta nada:

```sh
$ v32opt var/sum-tight.asm -O2 -v -o obj/out.asm | grep 'clobber'
clobbers: __function_weigh may now also change R2 R3
clobbers: R2 is live across a call of __function_weigh (input line 24), which may now change it
clobbers: R3 is live across a call of __function_weigh (input line 24), which may now change it
v32opt: a ';@fn clobbers=' list a caller relied on was broken; optimizing again with --clobbers-ignore=__function_weigh
```

v32opt promovió las variables de `main` a `R2` y `R3`, que la lista dejaba libres, y después promovió las propias variables de `weigh` a esos mismos dos registros. Al final comparó lo que escribe ahora cada función con lo que escribía antes, vio que `main` contaba con una lista que ya no era cierta y **volvió a ejecutarse sin esa lista**. El resultado es el mismo que sin ninguna lista.

Una lista con sitio para las promociones propias de la función, `R0-R3`, sigue siendo cierta para el código tal como está escrito, y lo sigue siendo después:

```
__function_main:
  push BP
  mov BP, SP
  isub SP, 3                    ; [BP-1] total, [BP-2] i, SP[0] el argumento
  mov R0, 0
  mov [BP-1], R0
  mov [BP-2], R0
    MOV R4, 0
    MOV R5, 0
.sum_start:
    mov R0, R4
  ilt R0, 10
  jf R0, .sum_end
    mov [SP], R4
  call __function_weigh
    iadd R5, R0
    iadd R4, 1
  jmp .sum_start
.sum_end:
```

| | `-O2` | `-O3` |
|---|---|---|
| solo la cabecera | 583 ciclos, 71 palabras | 454, 99 |
| `clobbers=R0-R1` (se repite la ejecución) | 583 ciclos, 71 palabras | 454, 99 |
| `clobbers=R0-R3` | 536 ciclos, 65 palabras | 417, 94 |

Así que, para una rutina escrita a mano: enumera lo que escribe y, si quieres que también se optimice, unos cuantos registros más. `-fclobbers-strict` es la otra salida: las promociones propias de cada función quedan entonces limitadas a los registros que nombra su lista.

> [!NOTE]
> `promote-loops` solo toma una etiqueta como cabecera de un bucle si su nombre termina en `_start`, `_for` o `_while`, con o sin un número detrás (`.sum_start`, `__for_3_start`). Un bucle llamado `_main_loop` mantiene sus variables en memoria cuando la función hace llamadas. El [capítulo 17](17-writing-assembly-for-the-optimizer.es.md#la-forma-de-un-bucle) trata de estas formas.

## Una lista que está mal

`var/sum-lie.asm` tiene la misma lista, `R0-R3`, y una línea más al final de `weigh`:

```asm
  mov R5, 0                     ; temporal: R5 no está en la lista
```

Tal como está escrito, el programa sigue siendo correcto (793 ciclos, resultado 285), porque `main` no usa `R5`. El optimizador lee la lista, ve `R5` libre a través de la llamada y guarda ahí el total:

```sh
$ sh ../ch14-partner/lab.sh var/sum-lie.asm -O2
sum-lie, -O2: WRONG RESULTS, 546 cycles, 67 words
  expected: 285
  got:      81
$ sh ../ch14-partner/lab.sh var/sum-lie.asm -O2 -fno-clobbers-hints
sum-lie, -O2 -fno-clobbers-hints: results ok, 583 cycles, 71 words
```

81 es `weigh(9)`, el resultado de la última llamada: cada llamada borraba el total antes. Nada avisa, porque la comprobación al final de una ejecución busca lo que **v32opt** añadió a una función, no una lista que ya estaba mal desde el principio.

`-fno-clobbers-hints` es lo primero que hay que probar cuando un programa optimizado se comporta distinto y su ensamblador tiene pistas. Si hace desaparecer la diferencia, una de las listas está mal, y `--clobbers-ignore=F` para una función cada vez encuentra cuál.

## Qué palabras del marco escapan

```
;@fn __function_main escapes=-1
```

`main` en [`escapes.asm`](examples/ch16-hints/escapes.asm) tiene una semilla en `[BP-1]` cuya dirección pasa a una función, y un contador y una suma que solo nombra `main`. Como la función forma una dirección dentro de su marco, v32opt mantiene **todas** sus variables locales en memoria: no puede saber hasta dónde se avanzará un puntero. `escapes=` enumera las palabras que un puntero puede alcanzar de verdad (`-3`, `-5..-3,-1`, `none`, `all`):

| | `-O2` | `-O3` |
|---|---|---|
| sin `escapes=` | 292 ciclos, 66 palabras | 246, 60 |
| `escapes=-1` (cierta, y ajustada) | 191 ciclos, 53 palabras | 104, 76 |
| `escapes=-2..-1` (cierta, pero incluye también el contador) | 252 ciclos, 61 palabras | 206, 55 |
| `escapes=none` (falsa) | 292 ciclos, 66 palabras | 246, 60 |

El bucle con la lista ajustada:

```
.sum_start:
    mov R0, R3
  ilt R0, 20
  jf R0, .sum_end
  mov R1, [BP-1]
    iadd R2, R1
    iadd R2, R3
    iadd R3, 1
  jmp .sum_start
```

La semilla se sigue cargando en cada vuelta, como debe ser.

La lista falsa no hizo daño: la función contiene `lea R0, [BP-1]`, `-1` no está en la lista, así que v32opt ignora todo el atributo para esta función. Una copia de `BP` o `SP` a otro registro se trata igual. Esta comprobación atrapa el error habitual. No es una demostración: la promesa sigue siendo tuya.

## Accesos volátiles

```
        mov R2, [0x1000] ;@v
```

`;@v` después de una instrucción marca su carga o su guardado como **volátil**: hazlo, hazlo una vez y no lo sustituyas por un valor que ya tengas a mano. [`volatile.asm`](examples/ch16-hints/volatile.asm) guarda 5 y lo carga dos veces sin la marca, y después dos veces con ella. Después de `-O1`:

```
  mov R1, 5
  mov [0x1000], R1
    MOV R2, R1
    MOV R3, R1
    iadd R2, R1
  mov [0x1001], R2
  mov R2, [0x1000] ;@v
  mov R3, [0x1000] ;@v
  iadd R2, R3
  mov [0x1002], R2
  hlt
```

Un acceso marcado es además un muro más allá del cual no mira ninguna pasada de ventana, una posición de pila marcada nunca se mueve a un registro y una pasada que copia código (desenrollado, expansión en línea) copia el acceso con él. Ponlo en cargas y guardados de memoria que puede cambiar por su cuenta o que otra cosa vigila, y en nada más: en una instrucción sin operando de memoria, v32opt lo indica como mal colocado.

## Peticiones: expansión en línea

[`requests.asm`](examples/ch16-hints/requests.asm) llama a `mix` dieciséis veces en un bucle y después suma los números de 0 a 39 en otro. `mix` tiene diez instrucciones de cuerpo, y el límite de la expansión en línea es ocho ([capítulo 13](13-inlining-and-loops.es.md#expansión-en-línea-inline)):

| En `-O3` | ciclos | palabras |
|---|---|---|
| tal como está escrito | 559 | 124 |
| `;@fn __function_mix inline` (hasta el doble del límite) | 363 | 135 |
| sin pista, `-finline-max=16` (un límite para todas las funciones) | 363 | 135 |
| `;@fn __function_mix noinline` con `-finline-max=16` | 559 | 124 |
| sin pista, `-finline-max=0` | 559 | 124 |
| `;@fn __function_mix alwaysinline` con `-finline-max=0` | 363 | 135 |

`inline` y `hot` duplican el límite para una función, `alwaysinline` lo ignora (hasta 32 instrucciones), `cold` deja fuera la función salvo que también esté `alwaysinline`, y `noinline` gana a todas. Ninguna consigue que se expanda en línea un cuerpo con un salto, una llamada o una variable local propia.

## Peticiones: bucles

```
;@loop unroll=full
.forty_start:
```

Una línea `;@loop` va antes de la etiqueta de inicio del bucle. El segundo bucle de `requests.asm` da cuarenta vueltas, más de las que `-O3` desenrolla por completo por sí solo, así que por defecto recibe cuatro copias por vuelta:

| En `-O3`, el segundo bucle | ciclos | palabras |
|---|---|---|
| sin pista (cuatro copias por vuelta) | 559 | 124 |
| `;@loop unroll=8` | 544 | 136 |
| `;@loop unroll=full` | 443 | 89 |
| `;@loop nounroll` | 646 | 102 |

`unroll=full` gana aquí por partida doble. Con las cuarenta vueltas escritas, las demás pasadas pueden seguir la aritmética hasta el final, y todo el bucle se convierte en dos instrucciones:

```
;@loop unroll=full
    MOV R2, 40
    MOV R3, 780
.forty_end:
```

Eso es una propiedad de este bucle, que solo suma su propio contador. Un bucle que guarda cuarenta palabras conserva cuarenta guardados, y crece en consecuencia.

`hot` permite el doble de crecimiento y ocho copias, `cold` mantiene alejadas las dos pasadas de desenrollado y `loop-invert`. Un perfil medido ([capítulo 18](18-tuning-profiles-and-benchmarks.es.md#un-perfil)) tiene prioridad sobre `hot` y `cold`.

## Código que rara vez se ejecuta

```
  ;@cold {
  call __function_note          ; una vez cada 100 vueltas
  ;@cold }
```

El bucle de [`cold.asm`](examples/ch16-hints/cold.asm) da 100 vueltas y llama a una función en una de ellas. Esa única llamada basta para mantener en memoria las variables del bucle. Marcar la llamada como **fría** (*cold*) permite a v32opt mantenerlas en registros de todos modos, y pagarlo solo donde está la llamada: las guarda antes de la llamada y las carga después.

```
  jf R0, .sum_add
  ;@cold {
    MOV [BP-1], R2
    MOV [BP-2], R3
  call __function_note          ; una vez cada 100 vueltas
    MOV R3, [BP-2]
    MOV R2, [BP-1]
  ;@cold }
.sum_add:
    iadd R3, R2
    iadd R2, 1
  jmp .sum_start
```

Una lista `clobbers=` cierta en la función llamada consigue lo mismo sin los guardados ni las cargas, cuando deja suficientes registros libres:

| | tal como está escrito | `-O2` | `-O3` |
|---|---|---|---|
| sin pista | 1424 ciclos | 1424 | 1224 |
| `;@cold { ... }` | 1424 ciclos | 928 | 828 |
| `;@fn __function_note noinline clobbers=R1` | 1424 ciclos | 927 | 827 |

(`note` está marcada como `noinline` en los tres casos, para que `-O3` no elimine sin más la llamada). `;@cold` es una petición, no un hecho: puede equivocarse sobre la frecuencia con que se ejecuta el código, y el programa sigue siendo correcto. Además de las llaves, una línea `;@cold` simple antes de una etiqueta marca el bloque desde ahí hasta su primer `JMP`, `RET` o `HLT`. Una etiqueta o un salto terminan una región entre llaves.

## Escribir pistas a mano

Para un archivo que hayas escrito tú, en este orden:

1. **La cabecera**, si todas las funciones del archivo siguen la convención *caller-save*. Si alguna no, detente aquí.
2. **`;@v`** en cada acceso que deba ocurrir tal como está escrito. Esta no tiene que ver con la velocidad.
3. Mide. Después, para las funciones que importan, **`escapes=`** donde una función toma la dirección de algunas variables locales y no de otras.
4. **`clobbers=`** en las rutinas a las que llaman los bucles críticos. Lee antes la rutina entera y todo lo que llama. Enumera lo que se escribe, más unos cuantos registros si la rutina tiene un bucle propio.
5. **Peticiones** al final, de una en una, quedándote con las que el recuento de ciclos premia.

Prueba el programa por sus resultados, no por su velocidad, después de cada paso, y en más de un nivel. Cada pista que escribes es un comentario que el siguiente cambio en el código puede volver falso sin avisar; `clobbers=` es la que antes se queda obsoleta. Las listas de v32cc son más seguras que las tuyas porque se vuelven a calcular en cada compilación.

Cuando un programa optimizado se porta mal y la entrada tiene pistas:

| Prueba | Si la diferencia desaparece |
|---|---|
| `-fno-clobbers-hints` | una lista `clobbers=` está mal |
| `--abi=stock` | el código no sigue la convención *caller-save* |
| borrar las demás líneas `;@`, la mitad cada vez | la última que quitaste |
| ninguna de estas | sigue el [capítulo 7](07-when-something-breaks.es.md) |

## Resumen

- Una pista es un comentario. Los hechos (`abi=`, `clobbers=`, `escapes=`, `;@v`) deben ser ciertos; las peticiones (`inline`, `;@loop`, `;@cold`) solo orientan.
- La cabecera *caller-save* elimina los guardados que, si no, añadiría la promoción: de 623 a 583 ciclos en `sum.asm`.
- `clobbers=` permite que las variables vivan en registros a través de una llamada: 536. v32opt vuelve a ejecutarse sin una lista que su propio trabajo volvió falsa, y no puede detectar una que era falsa desde el principio.
- `escapes=` libera las variables locales que ningún puntero alcanza: de 292 a 191 ciclos.
- `;@v` conserva un acceso. `;@cold` traslada el coste de una llamada poco frecuente al camino poco frecuente.
- `inline`, `noinline`, `alwaysinline` y `;@loop` anulan los límites de tamaño de `-O3`, no sus comprobaciones de seguridad.

---

Anterior: [Laboratorios](15-labs.es.md) · Arriba: [Índice](README.es.md) · Siguiente: [Escribir ensamblador para el optimizador](17-writing-assembly-for-the-optimizer.es.md)
