[English](12-registers-instead-of-memory.md) | **Español** | [Français](12-registers-instead-of-memory.fr.md)

# 12. Registros en lugar de memoria

> **Itinerario:** lector que conoce el ensamblador (y el estudiante y el programador con experiencia que lo siguen). Lee primero los [capítulos 10](10-the-peephole-passes.es.md) y [11](11-whole-function-analysis.es.md). Necesitas v32cc, el `compile` oficial, v32opt, v32as, `packrom` y v32sim.

Un compilador de C para Vircon32, tanto el oficial como v32cc, da a cada variable local una palabra en memoria, en el marco de la función (`[BP-1]`, `[BP-2]`, …), y pasa por un registro en cada uso: cargar, trabajar, guardar. La máquina tiene dieciséis registros y una función compilada rara vez usa más de tres. Las pasadas de **promoción** de `-O2` mueven una variable de su palabra de memoria a un registro libre mientras sea seguro hacerlo. Este capítulo muestra qué le hace eso a un bucle, qué registros puede tomar una pasada (eso depende de la convención de llamada), las cosas que mantienen una variable en memoria y lo que vale la promoción en los juegos.

## Contenido

- [El ejemplo](#el-ejemplo)
- [Qué hace la promoción](#qué-hace-la-promoción)
- [Las tres pasadas](#las-tres-pasadas)
- [¿De quién son los registros?](#de-quién-son-los-registros)
- [Qué mantiene una variable en memoria](#qué-mantiene-una-variable-en-memoria)
- [La promoción y `-O3`](#la-promoción-y--o3)
- [Tus variables en el depurador: `;@home`](#tus-variables-en-el-depurador-home)
- [En programas reales](#en-programas-reales)
- [Resumen](#resumen)

## El ejemplo

[`examples/ch12-registers/regs.c`](examples/ch12-registers/regs.c) suma 64 números tres veces, en tres funciones que solo se diferencian en qué más hacen:

```c
int sum( int n )                    // nada más: ninguna llamada
{
    int i;
    int s;
    s = 0;
    for( i = 0; i < n; i++ )
        s += data[ i ];
    return s;
}

int sum_twice( int n )              // una llamada dentro del bucle
...
        s += twice( data[ i ] );

int escapes( int n )                // después del bucle, la dirección de s sale de la función
...
    bump( &s );
```

`main` ejecuta una de ellas por fotograma, por turnos, con un fotograma inactivo entre rondas. [`build.sh`](examples/ch12-registers/build.sh) lo compila de una de tres formas (`stock`: el `compile` oficial; `v32cc`; `v32cc1`: v32cc con `-O1`, que escribe las pistas del [capítulo 8](08-your-language.es.md#lo-que-el-compilador-le-cuenta-al-optimizador)), lo optimiza y empaqueta un cartucho. [`cycles.sh`](examples/ch12-registers/cycles.sh) ejecuta cartuchos en v32sim y muestra lo que cada función añade al fotograma inactivo, en ciclos por llamada:

```sh
cd examples/ch12-registers
sh build.sh v32cc1                  # sin opciones: sin v32opt  -> bin/regs-v32cc1.v32
sh build.sh v32cc1 -O2              #                           -> bin/regs-v32cc1-O2.v32
TAG=v32cc1-O2np sh build.sh v32cc1 -O2 -fno-promote-regs -fno-promote-leaf -fno-promote-loops
sh cycles.sh bin/*.v32
```

Los resultados, para los tres compiladores:

| Compilación | `sum` | `sum_twice` | `escapes` | bytes de `.vbin` |
|---|---|---|---|---|
| oficial, sin optimizar | 1049 | 1759 | 1064 | 1828 |
| oficial, `-O1` | 1047 | 1629 | 1062 | 1772 |
| oficial, `-O2`, sin promoción | 1047 | 1629 | 1062 | 1120 |
| oficial, `-O2` | **663** | 1629 | 1062 | 1060 |
| v32cc, sin optimizar | 1043 | 1811 | 1056 | 1052 |
| v32cc, `-O2`, sin promoción | 1042 | 1810 | 1055 | 1000 |
| v32cc, `-O2` | **660** | 1810 | 1055 | 948 |
| v32cc `-O1`, sin optimizar | 1043 | 1811 | 1056 | 1052 |
| v32cc `-O1`, `-O2`, sin promoción | 1042 | 1810 | 1054 | 996 |
| v32cc `-O1`, `-O2` | **656** | **1493** | **798** | 840 |

(La compilación oficial es mucho más grande sin optimizar, y mucho más pequeña en `-O2`, porque el compilador oficial compila todas las funciones del SDK que traen las cabeceras, y `dce` las elimina: [capítulo 11](11-whole-function-analysis.es.md#dce-funciones-a-las-que-nadie-llama)).

Hay tres cosas que ver. La promoción lleva `sum` de unos 1045 ciclos a unos 660, con cualquier compilador, y nada más de `-O2` la cambia en absoluto. Solo con las pistas de v32cc ayuda a `sum_twice`, que llama a una función dentro de su bucle, y a `escapes`. El resto del capítulo explica cada una de estas cosas.

## Qué hace la promoción

`sum` tal como la escribió v32cc (la compilación con `-O1`: el código es el mismo que sin `-O1`, más las líneas de pistas):

```
__function_sum:
  push BP
  mov BP, SP
  isub SP, 2                ; i es [BP-1], s es [BP-2]
  mov R0, 0
  mov [BP-2], R0            ; s = 0
  mov R0, 0
  mov [BP-1], R0            ; i = 0
.for_9_start:
  mov R0, [BP-1]            ; ¿i < n?
  mov R1, [BP+2]
  ilt R0, R1
  jf R0, .for_9_end
  mov R0, [BP-2]            ; s += data[ i ]
  mov R1, global_data
  mov R2, [BP-1]
  iadd R1, R2
  mov R1, [R1]
  iadd R0, R1
  mov [BP-2], R0
.for_9_continue:
  mov R0, [BP-1]            ; i++
  mov R1, R0
  iadd R1, 1
  mov [BP-1], R1
  jmp .for_9_start
.for_9_end:
  mov R0, [BP-2]            ; return s
.return:
  mov SP, BP
  pop BP
  ret
```

(Los comentarios son añadidos). Dieciséis instrucciones por vuelta, seis de ellas cargas y guardados de `i` y `s`. Y `v32opt -O2 -d`:

```
__function_sum:
  push BP
  mov BP, SP
; [DEBUG omit-frame-pointers] isub SP, 2
; [DEBUG promote-regs] PROMOTE-REGS: [BP-1] lives in R4 (always written before read: no load)
; [DEBUG promote-regs] PROMOTE-REGS: [BP-2] lives in R3 (always written before read: no load)
; [DEBUG peephole-copies] mov R0, 0
; [DEBUG promote-regs] mov [BP-2], R0
; [DEBUG peephole-copies] mov R3, R0
    mov R3, 0
; [DEBUG peephole-movs] mov R0, 0
; [DEBUG promote-regs] mov [BP-1], R0
; [DEBUG peephole-copies] mov R4, R0
    mov R4, 0
.for_9_start:
; [DEBUG promote-regs] mov R0, [BP-1]
    mov R0, R4
  mov R1, [BP+2]
  ilt R0, R1
  jf R0, .for_9_end
; [DEBUG promote-regs] mov R0, [BP-2]
; [DEBUG peephole-copies] mov R0, R3
  mov R1, global_data
; [DEBUG promote-regs] mov R2, [BP-1]
; [DEBUG peephole-dead-regs] mov R2, R4
; [DEBUG peephole-forwarding] iadd R1, R2
    iadd R1, R4
  mov R1, [R1]
; [DEBUG peephole-copies] iadd R0, R1
    iadd R3, R1
; [DEBUG promote-regs] mov [BP-2], R0
; [DEBUG peephole-copies] mov R3, R0
.for_9_continue:
; [DEBUG promote-regs] mov R0, [BP-1]
; [DEBUG peephole-dead-regs] mov R0, R4
; [DEBUG peephole-forwarding] mov R1, R0
; [DEBUG peephole-copies] mov R1, R4
; [DEBUG peephole-copies] iadd R1, 1
    iadd R4, 1
; [DEBUG promote-regs] mov [BP-1], R1
; [DEBUG peephole-copies] mov R4, R1
  jmp .for_9_start
.for_9_end:
; [DEBUG promote-regs] mov R0, [BP-2]
    mov R0, R3
.return:
  mov SP, BP
  pop BP
  ret
```

Lee la historia de cada línea, como en el [capítulo 9](09-reading-the-output.es.md#-d-cada-cambio-y-quién-lo-hizo):

1. **La promoción.** `promote-regs` eligió `R4` para `i` y `R3` para `s`. Después reescribió cada uso de `[BP-1]` y `[BP-2]` con el registro: `mov R0, [BP-1]` se convirtió en `mov R0, R4`, `mov [BP-2], R0` en `mov R3, R0`, y así sucesivamente. No hizo falta una carga al principio: las dos variables se escriben antes de leerse («always written before read: no load»). Tampoco un guardado al final: cuando la función retorna, su marco desaparece.
2. **La limpieza.** Por sí sola, la promoción no ahorró nada: `mov R0, R4` tarda un ciclo, igual que `mov R0, [BP-1]`. Lo que hizo fue convertir el tráfico de memoria en copias entre registros, que es la forma que eliminan `peephole-copies` y `peephole-dead-regs` del [capítulo 10](10-the-peephole-passes.es.md#registros-muertos-y-copias). `s += data[i]` trabaja ahora directamente sobre `R3` (`iadd R3, R1`), e `i++` es una sola instrucción (`iadd R4, 1`).
3. **El marco.** Sin ninguna variable local en memoria, `isub SP, 2` reserva un espacio que nadie usa, y `omit-frame-pointers` lo elimina ([capítulo 11](11-whole-function-analysis.es.md#omit-frame-pointers-marcos-que-nadie-usa)). El marco en sí se queda: `n` se sigue leyendo como `[BP+2]`.

Diez instrucciones por vuelta en lugar de dieciséis. En 64 vueltas son 384 ciclos, y `cycles.sh` midió 1042 → 656 (386). `n` se quedó en memoria: las pasadas de promoción nunca tocan los parámetros (`[BP+N]`), porque un parámetro ya está en memoria cuando la función empieza, y una copia costaría una carga para ahorrar una.

## Las tres pasadas

Las tres hacen lo que se acaba de mostrar: eligen variables que se usan lo bastante en un tramo de código, las reescriben con registros libres y añaden una carga y un guardado en los bordes del tramo donde hacen falta. Se diferencian en el tramo.

| Pasada | El tramo | Carga | Guardado |
|---|---|---|---|
| `promote-regs` | cada **tramo sin CALL** de una función: antes del primer `call`, entre dos llamadas, después de la última, si el control solo entra por arriba y solo sale por abajo | al principio | antes del `call` que lo termina, si la variable se lee después de la llamada |
| `promote-leaf` | una **función hoja** entera (sin ningún `call`) | después del prólogo | ninguno |
| `promote-loops` | un **bucle sin `call`**, dentro de una función que sí tiene llamadas | antes de la primera etiqueta del bucle (se ejecuta una vez) | después de la salida del bucle (solo si algo lo lee después) |

Se ejecutan en ese orden, en cada ronda ([capítulo 11](11-whole-function-analysis.es.md#cómo-se-ejecuta--o2)), y la primera que toma una variable se queda con ella. Una función hoja es un único tramo sin CALL, así que normalmente `promote-regs` llega primero. En este ejemplo, `-t` muestra `promote-regs:14` y `promote-loops:5`. `promote-loops` tomó el bucle `for` de `main` que rellena `data[]`, porque `main` tiene llamadas. `promote-leaf` toma `sum` solo cuando `promote-regs` está desactivada (`-fno-promote-regs`: `promote-leaf:9`).

`-d` nombra la pasada y el registro de cada variable, y `--trigger-max` cuenta uno por variable promovida, así que una promoción sospechosa se puede encontrar con la bisección del [capítulo 7](07-when-something-breaks.es.md).

## ¿De quién son los registros?

Un registro solo está libre si nadie más necesita lo que contiene. Dentro de la función, la pasada lo comprueba por sí misma: el registro no debe aparecer en el tramo, y la pregunta de vida del capítulo 10 debe mostrar que nada lo lee antes de escribirlo. (`R11` a `R13` nunca se eligen: las instrucciones de cadenas los usan sin nombrarlos). Fuera de la función está el llamador. ¿Espera el llamador que el registro conserve el mismo valor después de la llamada? Esa es la **convención de llamada** del [capítulo 8](08-your-language.es.md#lo-que-el-compilador-le-cuenta-al-optimizador), y tiene dos respuestas:

- **Guarda el llamado** (*callee-save*; el compilador oficial): una función debe devolver intactos todos los registros que cambia. Las funciones del compilador oficial apilan los registros que usan al entrar y los desapilan antes de retornar, porque sus llamadores guardan valores en `R1`, `R2`, … a través de las llamadas. Un registro promovido debe guardarse de la misma forma.
- **Guarda el llamador** (*caller-save*; v32cc, v32lua): una llamada puede cambiar cualquier registro, y el llamador no conserva nada en ninguno a través de una llamada. Un registro promovido no necesita guardarse.

v32opt sabe cuál se aplica por la cabecera `;@hints`. Sin cabecera, supone *callee-save*, la opción segura: es cierta para el compilador oficial, y solo resulta costosa (nunca incorrecta) para un compilador que en realidad es *caller-save*. Esta es `sum` del compilador oficial en `-O2`:

```
__function_sum:
  push BP
  mov BP, SP
; [DEBUG omit-frame-pointers] isub SP, 2
  push R1
; [DEBUG omit-frame-pointers] push R2
    PUSH R4
    PUSH R5
; [DEBUG promote-regs] PROMOTE-REGS: [BP-1] lives in R5 (always written before read: no load)
; [DEBUG promote-regs] PROMOTE: R5 is promoted below, so the function now saves it (callee-save ABI)
; [DEBUG promote-regs] PROMOTE-REGS: [BP-2] lives in R4 (always written before read: no load)
; [DEBUG promote-regs] PROMOTE: R4 is promoted below, so the function now saves it (callee-save ABI)
...
__function_sum_return:
    POP R5
    POP R4
; [DEBUG omit-frame-pointers] pop R2
  pop R1
  mov SP, BP
  pop BP
  ret
```

El compilador oficial guardaba `R1` y `R2`, los dos registros que usaba. La pasada añadió `push R4` / `push R5` y los pop correspondientes: cuatro instrucciones más por llamada. Después, la limpieza de marcos de `omit-frame-pointers` vio que `R2` ya no se usa en ninguna parte de la función y eliminó su push y su pop, y el `isub`. Por eso la compilación oficial de `sum` cuesta 663 ciclos, la de v32cc sin pistas 660 (también recibe guardados que no necesita) y la de v32cc con pistas 656.

La pasada añade un guardado solo cuando la variable se usa lo bastante para compensar las dos instrucciones extra por llamada, y solo en `R4` a `R10`. No añade ninguno cuando las salidas de la función no son el simple `mov SP, BP` / `pop BP` / `ret`, ni cuando algo salta fuera de la función. Y no añade ninguno cuando un `[SP+k]` de la función puede llegar a la palabra que usaría el nuevo `push` ([más abajo](#spk-y-el-nuevo-guardado)).

## Qué mantiene una variable en memoria

### Una llamada

`sum_twice` es `sum` con una llamada dentro del bucle, y sin pistas ninguna pasada de promoción la toca: 1810 ciclos en `-O2`, igual que sin optimizar, con el compilador oficial y con v32cc sin pistas. El bucle no está libre de CALL, así que `promote-loops` no lo toma. `promote-regs` tendría que dividirlo en dos tramos en la llamada, pero en un tramo solo se puede entrar por arriba, y la arista de retroceso del bucle vuelve a entrar en la parte de arriba desde abajo. Así que las variables se quedan en memoria.

Así son la mayoría de los bucles de un juego, porque los bucles de un juego llaman al SDK (dibuja esto, reproduce aquello). Es también la razón por la que `calculation` del [capítulo 11](11-whole-function-analysis.es.md#--dot-dibujar-el-grafo) no cambió en `-O2`.

Hay una forma de pasar, si a v32opt se le dice **qué registros cambia la llamada**. Una línea `;@fn F clobbers=R0,R1` dice que la función `F` solo cambia esos registros, incluidos los de las funciones a las que llama. Una variable promovida en cualquier otro registro sobrevive entonces a la llamada, sin guardado ni recarga. v32lua escribe líneas así para sus rutinas del entorno de ejecución, y v32cc con `-O1` escribe una para cada función que puede (las calcula al enlazar el programa, a partir del código de cada función y de todo lo que llama):

```
;@fn __function_twice leaf escapes=none clobbers=R0
;@fn __function_sum_twice escapes=none clobbers=R0-R2
```

`twice` solo cambia `R0` (guarda y restaura `BP` por sí misma). Así que la compilación `-O2` de la tabla anterior da:

```
__function_sum_twice:
  push BP
  mov BP, SP
  isub SP, 4
  mov R0, 0
  mov [BP-2], R0
  mov [BP-1], R0
    MOV R3, 0
    MOV R5, 0
.for_10_start:
    mov R0, R3
  mov R1, [BP+2]
  ilt R0, R1
  jf R0, .for_10_end
    mov R4, R5
  mov R1, global_data
    iadd R1, R3
  mov R1, [R1]
  mov [SP], R1
  call __function_twice
  mov R1, R0
    mov R0, R4
  iadd R0, R1
    mov R5, R0
.for_10_continue:
    iadd R3, 1
  jmp .for_10_start
.for_10_end:
    MOV [BP-2], R5
    MOV R0, R5
.return:
  mov SP, BP
  pop BP
  ret
```

`promote-loops` (13 aciertos) puso `i` en `R3`, `s` en `R5` y la variable temporal del compilador `[BP-3]` en `R4`, todos ellos registros que `twice` deja intactos. La función pasó de 1810 a 1493 ciclos por llamada. Quedan dos guardados antes del bucle y uno después, que ya nada lee. Cuestan tres ciclos por llamada, no por vuelta, y ninguna pasada los elimina.

Ahora la propia `sum_twice` también cambia `R3` a `R5`, cosa que su lista no decía. v32opt lo comprueba al final de cada ejecución: compara lo que cambian en la salida cada función y las funciones a las que llama con la entrada, y amplía las listas que escribe (la salida dice `;@fn __function_sum_twice escapes=none clobbers=R0-R5`). Si un llamador hubiera mantenido uno de sus propios valores en `R3` a través de una llamada a `sum_twice`, fiándose de la lista antigua, ese valor quedaría destruido. En ese caso v32opt lo dice y vuelve a ejecutarse sin esa lista (`-v` lo muestra: `optimizing again with --clobbers-ignore=__function_sum_twice`). Aquí nadie llama a `sum_twice` de esa forma, así que no hay segunda ejecución. En el Pong de C en `-O3` sí la hay, y descarta las listas de 20 funciones. El juego sigue siendo más rápido que sin listas (ver más abajo).

> [!NOTE]
> Una lista `clobbers=` es una promesa, como toda pista. Una lista incorrecta hace incorrecto el cartucho optimizado. Las listas de v32cc están comprobadas por sus pruebas. Si escribes una a mano, para una rutina en ensamblador, escríbela solo para código que hayas leído, y vuelve a mirarla cuando ese código cambie. El [capítulo 16](16-what-compilers-tell-the-optimizer.es.md#escribir-pistas-a-mano) trata de escribir pistas a mano.

### Una dirección que sale de la función

`escapes` termina con `bump( &s )`. v32cc lo escribe como `lea R0, [BP-2]` y pasa `R0`. A partir de ahí, otra función puede leer y escribir `s` a través de un puntero, así que `s` tiene que estar en memoria siempre que eso pueda ocurrir. En general, v32opt no puede saber adónde va un puntero así. Cuando se toma la dirección de cualquier palabra del marco (`lea R, [BP-N]`, `mov R, BP`, `iadd R, BP`, o lo mismo con `SP`), mantiene en memoria **todas** las variables de la función. Por eso `escapes` no cambió en las compilaciones con el compilador oficial ni con v32cc sin pistas.

Las pistas de v32cc son más precisas. Con `-O1`, escribe qué palabras escapan:

```
;@fn __function_escapes escapes=-2 clobbers=R0-R2
```

Solo `[BP-2]`, que es `s`. Así que `i` se puede promover, en el tramo sin CALL anterior a la llamada:

```
.for_11_start:
; [DEBUG promote-regs] mov R0, [BP-1]
    mov R0, R3
  mov R1, [BP+2]
  ilt R0, R1
  jf R0, .for_11_end
  mov R0, [BP-2]
  mov R1, global_data
; [DEBUG promote-regs] mov R2, [BP-1]
; [DEBUG peephole-dead-regs] mov R2, R3
; [DEBUG peephole-forwarding] iadd R1, R2
    iadd R1, R3
  mov R1, [R1]
  iadd R0, R1
  mov [BP-2], R0
```

`s` se sigue cargando y guardando en cada vuelta; `i` no. De 1054 a 798 ciclos por llamada. (Las compilaciones con `-O1` de `escapes` cuestan un ciclo menos que las demás, con o sin promoción: v32cc dice que `bump` no devuelve nada, `returns=0`, así que la copia del resultado a `R0` al final se elimina por muerta).

### `[SP+k]` y el nuevo guardado

Cuando el compilador oficial pasa argumentos, reserva su espacio con un segundo `isub SP, N` justo antes de la llamada y los escribe como `[SP]`, `[SP+1]`. v32cc reserva las variables locales y los argumentos salientes con un solo `isub` al principio. Su `[SP]` es la palabra más baja de ese bloque, que es también exactamente donde un `push` añadido después del `isub` pondría el registro guardado. Y el `pop` del final le daría al llamador el argumento en lugar del valor guardado. Así que, en modo *callee-save*, una función con un `[SP+k]` que pueda llegar a esa palabra no recibe ningún guardado nuevo, y una variable que lo necesite se queda en memoria.

Esa combinación, la salida de v32cc sin la cabecera, leída como *callee-save*, es la que más pierde. `sum_twice` en `-O3`, donde `twice` se pega dentro del bucle y la llamada desaparece ([más abajo](#la-promoción-y--o3)), costaba 550 ciclos con el compilador oficial, 471 con v32cc con pistas y **1234** con v32cc sin ellas. El bucle con la función expandida en línea sigue escribiendo su argumento en `[SP]`, así que no se pudo añadir ningún guardado y no se promovió nada. Con la cabecera no hay nada que guardar, así que este límite nunca se aplica. Es la razón de más peso para compilar con el `-O1` de v32cc siempre que uses v32opt.

### El resto

- **Sin marco.** Una función sin `mov BP, SP` (escrita a mano, o `naked`) no tiene palabras de marco que promover.
- **Saltos que entran en el tramo o salen de él.** Un `goto` que entra en un bucle, o un salto desde dentro del tramo más allá del sitio donde iría el guardado, hace que el tramo no sea seguro, y se omite. Un bucle que no se puede promover no impide que se intenten los bucles que contiene.
- **Ningún registro libre.** Cada variable promovida necesita su propio registro durante todo el tramo. Cuando hay más candidatas que registros, ganan las variables de los bucles internos, porque sus usos se ponderan por anidamiento.
- **Parámetros.** Nunca: consulta [más arriba](#qué-hace-la-promoción).

## La promoción y `-O3`

`-O3` añade la expansión en línea, que pega una función pequeña dentro de su llamador ([capítulo 13](13-inlining-and-loops.es.md)). Un bucle cuya única llamada era a una función pequeña queda entonces libre de CALL, y las pasadas de promoción, que se vuelven a ejecutar en cada ronda, pueden tomarlo:

| Compilación | `sum` | `sum_twice` | `escapes` |
|---|---|---|---|
| oficial, `-O3` | 338 | 550 | 992 |
| v32cc, `-O3` | 335 | **1234** | 983 |
| v32cc `-O1`, `-O3` | 327 | 471 | 665 |

Las pasadas de bucle de `-O3` explican el resto de la ganancia en `sum` y `escapes`: eso es el [capítulo 13](13-inlining-and-loops.es.md). Lo que importa aquí es la columna del medio. La expansión en línea eliminó la llamada de `sum_twice` en las tres compilaciones. La promoción funcionó entonces donde se le permitía añadir guardados, o donde no los necesitaba: oficial 550, v32cc con pistas 471. No funcionó en la única compilación donde no podía añadirlos: 1234.

## Tus variables en el depurador: `;@home`

Cuando v32cc compila con `-g`, registra dónde vive cada variable (`;@var i loc=BP-1 type=int`), para que el depurador de v32sim pueda mostrarla. Una promoción mueve la variable, y v32opt mantiene el registro fiel: escribe una línea `;@home FROM TO` donde la variable se mueve y reescribe las líneas `;@var` intermedias:

```sh
v32cc -S -O1 -g regs.c -o g.asm
v32opt g.asm -O2 -o gO2.asm
```

```
__function_sum:
  push BP
  mov BP, SP
;@home BP-1 R4
;@home BP-2 R3
;@var n loc=BP+2 type=int
;@var i loc=R4 type=int
;@var s loc=R3 type=int
```

(Aquí se omiten las líneas `;@src`). `v32as` convierte estas líneas en los rangos de direcciones que lee el depurador. Una variable que vuelve a memoria antes de una llamada recibe ahí un `;@home R4 BP-1`, y una que desaparece por completo (el contador de un bucle totalmente desenrollado) se escribe como `optimized-out`. Depurar una compilación optimizada es el tema del [capítulo 19](19-debugging-optimized-code.es.md); `--check-vars` comprueba que los registros siguen concordando con el código.

## En programas reales

Los juegos de los capítulos anteriores, en `-O3` con y sin las pasadas de promoción (`levels.sh`, las mismas entradas que en el [capítulo 11](11-whole-function-analysis.es.md#en-programas-reales)):

| Juego | `-O3`, sin promoción | `-O3` |
|---|---|---|
| Pong de C, v32cc `-O1` | 17456 bytes, 1738 / 3826 | 17156, 1724 / **3575** |
| Pong de C++, `compile` oficial | 21528 bytes, 2402 / 2980 | 21264, 2402 / 2979 |
| Pong de Lua, v32lua | 67432 bytes, 4094 / 5048 | 67376, 4049 / 5003 |

(Ciclos por fotograma, media / máximo; la compilación de Lua sin promoción también llevaba `-fno-lua-loop-var`. Todas las compilaciones dieron la firma de su juego).

En la media, la promoción vale poco en estos juegos: 14 ciclos por fotograma en el Pong de C, ninguno en el Pong de C++, 45 (un 1 %) en el Pong de Lua. Un fotograma de Pong son sobre todo llamadas: para dibujar, para leer el mando, para reproducir un sonido. Los bucles que dan muchas vueltas sin una llamada, donde la promoción compensa como compensó en `sum`, son raros. La excepción es el **peor fotograma** del Pong de C, 251 ciclos (un 7 %) más rápido. Compáralo con el [capítulo 8](08-your-language.es.md#c-con-v32cc-y-su--o1): el Pong de C sin las pistas de v32cc tenía un peor fotograma de 3827 en `-O3`, a un ciclo de la cifra de aquí sin promoción. Sin la cabecera, la promoción que marca la diferencia en ese fotograma no ocurre.

Así que la promoción es la pasada en la que pensar cuando tu juego tiene un bucle propio que se ejecuta muchas veces por fotograma (un sistema de partículas, una comprobación de colisiones sobre muchos objetos, un mapa de tiles). Mantén las llamadas fuera de ese bucle, o deja que `-O3` expanda en línea las pequeñas. Compílalo con el `-O1` de v32cc. Después comprueba con `-d` que sus variables pasaron a registros.

## Resumen

- Una variable local vive en una palabra del marco. La promoción le da un registro durante un tramo de código. La limpieza de `-O1` elimina después las copias, y de ahí salen los ciclos: `sum` pasó de 16 a 10 instrucciones por vuelta.
- `promote-regs` trabaja sobre tramos sin CALL, `promote-leaf` sobre funciones hoja enteras, `promote-loops` sobre bucles sin CALL. Los parámetros nunca se promueven.
- ***Callee-save*** (el compilador oficial, y cualquier entrada sin cabecera): un registro promovido se guarda y se restaura, si los usos lo compensan, en `R4`–`R10`, y no donde un `[SP+k]` pueda llegar al guardado. ***Caller-save*** (v32cc `-O1`, v32lua): no hay nada que guardar.
- Qué mantiene una variable en memoria: una **llamada** en el bucle (salvo que `;@fn F clobbers=` diga qué registros sobreviven; v32cc `-O1` escribe estas listas y v32opt las mantiene fieles), una **dirección** de una palabra del marco que sale de la función (todo el marco, o solo las palabras que nombra `escapes=`), ningún registro libre, saltos que entran en el tramo o salen de él.
- La expansión en línea de `-O3` elimina llamadas, y las pasadas de promoción tienen otra oportunidad.
- Con `-g`, `;@home` y las líneas `;@var` reescritas mantienen correcta la vista que el depurador tiene de tus variables.

| Quieres | Haz |
|---|---|
| ver qué se promovió, y dónde | `v32opt IN.asm -O2 -d -o OUT.asm`, y después `grep PROMOTE OUT.asm` |
| `-O2` sin promoción | `-fno-promote-regs -fno-promote-leaf -fno-promote-loops` |
| bucles con llamadas mantenidos en memoria, incluso con `clobbers=` | `-fno-promote-loops-calls` |
| promoción sin guardados, desde v32cc | compila con `v32cc -O1` (la cabecera `;@hints`) |
| el coste por llamada de una función | un fotograma que la llama menos un fotograma que no (`cycles.sh`) |

Anterior: [Análisis de función completa](11-whole-function-analysis.es.md) · Arriba: [Índice](README.es.md) · Siguiente: [Expansión en línea y bucles](13-inlining-and-loops.es.md)
