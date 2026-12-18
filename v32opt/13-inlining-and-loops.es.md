[English](13-inlining-and-loops.md) | **Español** | [Français](13-inlining-and-loops.fr.md)

# 13. Expansión en línea y bucles

> **Itinerario:** lector que conoce el ensamblador (y el estudiante y el programador con experiencia que lo siguen). Lee primero los [capítulos 11](11-whole-function-analysis.es.md) y [12](12-registers-instead-of-memory.es.md). Necesitas v32cc, v32opt, v32as, `packrom` y v32sim.

`-O3` es `-O2` más ocho pasadas. Una de ellas, `inline`, pega funciones pequeñas en los sitios que las llaman. Las otras siete trabajan sobre bucles: mueven la prueba al final, copian el cuerpo varias veces, sustituyen la aritmética de arrays por un puntero y sacan del bucle el trabajo que se repite. El capítulo 5 vio que `-O3` es el nivel más rápido para los juegos compilados, y a veces no el más pequeño. Este capítulo toma las ocho pasadas de una en una sobre un programa pequeño, muestra qué le hace cada una al código y qué cuesta o ahorra, y después mira cuáles importan en juegos reales.

## Contenido

- [El ejemplo](#el-ejemplo)
- [Expansión en línea: `inline`](#expansión-en-línea-inline)
- [Probar al final: `loop-invert`](#probar-al-final-loop-invert)
- [Ningún bucle: `loop-unroll` y `peephole-repeat-imm`](#ningún-bucle-loop-unroll-y-peephole-repeat-imm)
- [El contador es la dirección: `loop-index`](#el-contador-es-la-dirección-loop-index)
- [Un puntero en lugar de `base + i`: `loop-strength`](#un-puntero-en-lugar-de-base--i-loop-strength)
- [Cuatro vueltas cada vez: `loop-unroll-partial`](#cuatro-vueltas-cada-vez-loop-unroll-partial)
- [Trabajo hecho una vez: `loop-hoist`](#trabajo-hecho-una-vez-loop-hoist)
- [Las ocho juntas](#las-ocho-juntas)
- [Por qué `-O3` puede ser más grande](#por-qué--o3-puede-ser-más-grande)
- [En programas reales](#en-programas-reales)
- [Pedir más, o menos](#pedir-más-o-menos)
- [Resumen](#resumen)

## El ejemplo

[`examples/ch13-loops/loops.c`](examples/ch13-loops/loops.c) tiene cuatro funciones, cada una escrita para que se le apliquen una o dos de las pasadas:

```c
int twice( int x )                  // una función pequeña, llamada en un bucle: inline
{
    return x * 2;
}

void brighten( void )
{
    int i;
    for( i = 0; i < N; i++ )        // N vale 64
        copy[ i ] = twice( data[ i ] );
}

void clear16( void )                // dieciséis vueltas, conocidas al compilar: loop-unroll
{
    int i;
    for( i = 0; i < 16; i++ )
        table[ i ] = 0;
}

int sum64( void )                   // un límite constante demasiado grande para desenrollar: loop-index
{
    int i;
    int s = 0;
    for( i = 0; i < N; i++ )
        s += data[ i ];
    return s;
}

int sum_n( int n )                  // un límite que solo se conoce al ejecutar:
{                                   // loop-strength, loop-unroll-partial, loop-hoist
    int i;
    int s = 0;
    for( i = 0; i < n; i++ )
        s += data[ i ] + i;
    return s;
}
```

`main` llama a `sum_n( count )`, donde `count` es una variable global, así que el compilador no puede ver que el límite es 64. Como en el capítulo 12, `main` ejecuta una función por fotograma, con un fotograma inactivo entre rondas. [`build.sh`](examples/ch13-loops/build.sh) compila el programa con `v32cc -O1` (las pistas del [capítulo 8](08-your-language.es.md#lo-que-el-compilador-le-cuenta-al-optimizador)), lo optimiza con las opciones que le des y empaqueta un cartucho. [`cycles.sh`](examples/ch13-loops/cycles.sh) muestra lo que cada función añade al fotograma inactivo, en ciclos por llamada, y el tamaño del programa:

```sh
cd examples/ch13-loops
sh build.sh                         # sin opciones: sin v32opt -> bin/loops-plain.v32
sh build.sh -O2                     #                         -> bin/loops-O2.v32
sh build.sh -O3
sh build.sh -Os
sh cycles.sh bin/*.v32
```

| Compilación | `brighten` | `clear16` | `sum64` | `sum_n` | bytes de `.vbin` |
|---|---|---|---|---|---|
| sin optimizar | 1612 | 220 | 976 | 1171 | 1128 |
| `-O2` | 1293 | 154 | 589 | 720 | 820 |
| `-O3` | **514** | **19** | **256** | **391** | 1464 |
| `-Os` | 843 | 154 | 589 | 720 | **756** |

`-O3` es entre 1,8 y 8 veces más rápido que `-O2` en estas funciones, y es la compilación más grande de las cuatro, más incluso que la no optimizada. `-Os`, que es `-O3` sin las pasadas de bucle ni `peephole-repeat-imm`, es la más pequeña, y solo `brighten` es más rápida que en `-O2`. El resto del capítulo explica cada columna, una pasada cada vez. Cada sección parte de `-O2` y añade una pasada, para que veas lo que hace esa pasada sola (`sh build.sh -O2 -finline`, etc.). [Las ocho juntas](#las-ocho-juntas) muestra después cómo se combinan.

## Expansión en línea: `inline`

`brighten` en `-O2` (v32cc mantiene `i` en `R3`, gracias a la promoción del capítulo 12):

```
.for_9_start:
    mov R0, R3
  ilt R0, 64
  jf R0, .for_9_end
  mov R0, global_data
    iadd R0, R3
  mov R0, [R0]
  mov [SP], R0                     ; el argumento
  call __function_twice
  mov R1, global_copy
    iadd R1, R3
  mov [R1], R0
.for_9_continue:
    iadd R3, 1
  jmp .for_9_start
```

y `twice`, a la que llama cada vuelta:

```
__function_twice:
  push BP
  mov BP, SP
  mov R0, [BP+2]
  imul R0, 2
.return:
  mov SP, BP
  pop BP
  ret
```

`twice` hace dos instrucciones de trabajo, y una llamada a ella ejecuta ocho, contando el `call`. `inline` sustituye el `call` por esas dos instrucciones. Con `-d` ([capítulo 9](09-reading-the-output.es.md)), `sh build.sh -O2 -finline -d` muestra lo que pasó después:

```
  mov [SP], R0
; [DEBUG inline] Inlined CALL __function_twice (2 insns)
; [DEBUG peephole-compiler-myopia] mov R0, [SP+0]
; [DEBUG peephole-reduce] imul R0, 2
    IADD R0, R0
```

El `[BP+2]` del cuerpo se convirtió en `[SP+0]`: dentro de `twice`, `BP` habría sido `SP` menos dos (la dirección de retorno y el `BP` guardado), así que el argumento que el llamador guardó en `[SP]` es el `[BP+2]` de `twice`. Después tomaron el relevo las pasadas de mirilla del capítulo 10: `R0` ya contiene el valor que se acaba de guardar, así que la carga desapareció (`peephole-compiler-myopia`), e `imul R0, 2` se convirtió en `iadd R0, R0` (`peephole-reduce`). El bucle hace ahora en una instrucción lo que antes costaba ocho. De 1293 a 843 ciclos por llamada, unos siete por vuelta. Ya nada llama a `twice`, así que `dce` la elimina, y el programa también es más pequeño: de 820 a 756 bytes.

`mov [SP], R0` sigue ahí. Guarda el argumento que ahora nadie lee. v32opt no elimina guardados en memoria, porque no siempre puede saber que nadie los lee; el [capítulo 9](09-reading-the-output.es.md) encontró los mismos restos en el bucle de `calculation`, donde el argumento incluso se vuelve a cargar desde `[SP]`. Aquí `peephole-compiler-myopia` pudo eliminar la recarga, porque el guardado está justo antes.

Qué se puede expandir en línea:

- Una función **sin saltos ni llamadas** dentro (`-d` dice «target is non-leaf» para las demás). `clear16` y las otras funciones con bucles nunca se expanden en línea, porque un bucle es un salto.
- **Como mucho 8 instrucciones** de cuerpo, sin contar el prólogo ni el epílogo. `-finline-max=N` cambia el límite (hasta 32).
- Sin **variables locales**: el cuerpo puede leer sus argumentos (`[BP+N]`), pero no `[BP-N]`, y no debe cambiar `SP` ni `BP` por sí mismo.
- No **recursiva**, y no marcada como `noinline`.

`inline`, `__attribute__((always_inline))`, `hot` y `cold` de v32cc cambian el límite de tamaño para una función, y `noinline` lo desactiva ([capítulo 8](08-your-language.es.md#lo-que-el-compilador-le-cuenta-al-optimizador), `docs/HINTS.md` de v32cc y el [capítulo 16](16-what-compilers-tell-the-optimizer.es.md#peticiones-expansión-en-línea)).

`inline` es la única pasada de este capítulo que se ejecuta en las rondas ([capítulo 11](11-whole-function-analysis.es.md)), junto con las pasadas de promoción, así que un bucle cuya única llamada se expandió en línea se promueve después como cualquier otro bucle sin CALL. Eso es lo que le pasó a `sum_twice` en el [capítulo 12](12-registers-instead-of-memory.es.md#la-promoción-y--o3). Las otras siete se ejecutan una vez, después de las rondas, en el orden `loop-unroll`, `loop-index`, `loop-strength`, `loop-unroll-partial`, `loop-hoist`, `loop-invert`, y `peephole-repeat-imm` se vuelve a ejecutar en la limpieza posterior.

## Probar al final: `loop-invert`

Todo bucle que escribe v32cc hace la prueba al principio y salta hacia atrás al final. `sum64` en `-O2`:

```
.for_11_start:
    mov R0, R4
  ilt R0, 64
  jf R0, .for_11_end
  mov R1, global_data
    iadd R1, R4
  mov R1, [R1]
    iadd R3, R1
.for_11_continue:
    iadd R4, 1
  jmp .for_11_start
.for_11_end:
```

Cada vuelta ejecuta dos saltos: `jf` (no tomado) y `jmp`. `loop-invert` copia la prueba al final, donde salta hacia atrás solo mientras el bucle continúa:

```
.for_11_start:
    mov R0, R4
  ilt R0, 64
  jf R0, .for_11_end
.v32opt_loop_3:
  mov R1, global_data
    iadd R1, R4
  mov R1, [R1]
    iadd R3, R1
.for_11_continue:
    iadd R4, 1
    mov R0, R4
  ilt R0, 64
    JT R0, .v32opt_loop_3
.for_11_end:
```

La prueba del principio se sigue ejecutando una vez, por si el bucle no da ninguna vuelta. Después, cada vuelta ejecuta un salto en lugar de dos: un ciclo menos. 64 vueltas, 64 ciclos: de 589 a 525. Lo mismo para `brighten` y `sum_n` (64 cada una) y `clear16` (16). El precio es la copia de la prueba: aquí tres instrucciones, y `-floop-invert-max-test=N` la limita (8 por defecto). Las cuatro funciones crecen 64 bytes en total.

La prueba solo se puede copiar cuando es código simple de registros (sin etiquetas, llamadas ni saltos dentro), la arista de retroceso es un `jmp` hacia atrás y el comienzo del bucle no es la entrada de una función. Todos los bucles que un compilador escribe para `for` y `while` cumplen esto.

## Ningún bucle: `loop-unroll` y `peephole-repeat-imm`

`clear16` da exactamente 16 vueltas, y v32opt puede verlo: el contador empieza en una constante, avanza de una constante en una constante y se compara con una constante. En `-O2`, cada vuelta son nueve instrucciones:

```
    mov R3, 0
.for_10_start:
    mov R0, R3
  ilt R0, 16
  jf R0, .for_10_end
  mov R0, 0
  mov R1, global_table
    iadd R1, R3
  mov [R1], R0
.for_10_continue:
    iadd R3, 1
  jmp .for_10_start
```

`loop-unroll` escribe el cuerpo 16 veces, sin prueba ni salto. En cada copia el contador tiene un valor conocido, así que `global_table + i` es una dirección constante, y los incrementos del contador desaparecen cuando ya nada lo lee:

```
__function_clear16:
  mov R0, 0
    mov [global_table], R0
.for_10_continue:
  mov R0, 0
    mov [130], R0
.for_10_continue_u1:
  mov R0, 0
    mov [131], R0
...
```

(`global_table` es la dirección 129 en este programa: v32cc coloca las variables globales en direcciones fijas, con `%define global_table 129`). Dos instrucciones por vuelta: de 154 a 35 ciclos. El marco también desapareció: sin ninguna variable local en memoria, `omit-frame-pointers` del capítulo 11 quitó el `push BP` / `mov BP, SP` / `pop BP`.

`mov R0, 0` sigue escrito 16 veces. **`peephole-repeat-imm`** elimina un `mov` de un inmediato a un registro que ya contiene ese inmediato. Sigue cada registro hacia delante por el código lineal y por las etiquetas a las que nada salta (las etiquetas de las copias lo son). Así que 15 de las 16 desaparecen: de 35 a 19 ciclos, y de 1000 a 872 bytes. Las dos pasadas van juntas: `peephole-repeat-imm` solo está en `-O3`, para limpiar lo que deja `loop-unroll`.

Un bucle solo se desenrolla por completo si tiene **como mucho 16 vueltas y como mucho 96 instrucciones** una vez desenrollado (`-floop-unroll-max-trips=N`, `-floop-unroll-max-size=N`). Su cuerpo no debe llamar a nada ni escribir el contador salvo con su incremento, y nada de fuera del bucle puede saltar dentro de él. `sum64` y `brighten` tienen 64 vueltas, demasiadas. Pasan a las siguientes pasadas.

## El contador es la dirección: `loop-index`

En `sum64`, el contador `i` (`R4`) solo se usa para una cosa: formar la dirección `global_data + i`. `loop-index` suma la base al contador, una vez, antes del bucle, y cambia el límite en consecuencia:

```
    mov R3, 0
    MOV R4, 1                      ; 0 + global_data (dirección 1)
.for_11_start:
    mov R0, R4
    ilt R0, 65                     ; 64 + global_data
  jf R0, .for_11_end
    mov R1, [R4]                   ; el contador es la dirección
    iadd R3, R1
.for_11_continue:
    iadd R4, 1
  jmp .for_11_start
```

`mov R1, global_data` / `iadd R1, R4` / `mov R1, [R1]` se convirtió en `mov R1, [R4]`: dos instrucciones menos por vuelta, de 589 a 461 ciclos. El bucle de `clear16` recibe el mismo tratamiento en `-O2 -floop-index` (de 154 a 122), pero en `-O3` antes se desenrolla.

Las condiciones son estrictas, y eso es lo que hace tan barata la pasada: el límite debe ser una constante (se desplaza en la base al compilar), cada uso del contador en el cuerpo debe ser `base + i` con esa única base, el bucle no debe llamar a nada y el contador no debe leerse después del bucle. `brighten` usa dos arrays (`data` y `copy`), y `sum_n` suma el propio `i` a la suma, así que ninguna de las dos cumple los requisitos.

## Un puntero en lugar de `base + i`: `loop-strength`

`loop-strength` toma los bucles que deja `loop-index`. En lugar de mover el contador, lo mantiene y añade un segundo registro, un puntero, que recorre el array a la par. `sum_n` con `-O2 -floop-strength`:

```
    mov R3, 0
    mov R4, 0
    MOV R2, global_data            ; el puntero, inicializado una vez
    IADD R2, R4
.for_12_start:
    mov R0, R4
  mov R1, [BP+2]
  ilt R0, R1
  jf R0, .for_12_end
    mov R1, [R2]                   ; antes: mov R1, global_data / iadd R1, R4 / mov R1, [R1]
    iadd R1, R4                    ; el propio i sigue haciendo falta
    iadd R3, R1
.for_12_continue:
    IADD R2, 1                     ; el puntero avanza con el contador
    iadd R4, 1
  jmp .for_12_start
```

Sustituye tres instrucciones por una y añade una para el avance del puntero: un ciclo por vuelta, de 720 a 658. En `brighten`, una vez que `inline` ha eliminado la llamada (en `-O3`), toma dos punteros, uno para `data` y otro para `copy`. Un puntero solo se toma cuando ahorra al menos una instrucción por vuelta después de su propio avance, y un bucle recibe como mucho dos. También trata `base + K*i` (un array de structs o de parejas, avanzando de `K` en `K`), `base + i + c` (`a[i + 1]`) y arrays en el marco (`LEA Rt, [BP-N]`, con las pistas `escapes=` de v32cc). El `IADD R2, R4` sobrante, que suma un contador que todavía vale 0, cuesta un ciclo por llamada y ninguna pasada lo elimina.

## Cuatro vueltas cada vez: `loop-unroll-partial`

El límite de `sum_n` solo se conoce cuando el programa se ejecuta, así que el bucle no se puede desenrollar por completo. `loop-unroll-partial` construye delante un segundo bucle que da **cuatro vueltas cada vez**, tras una única prueba que comprueba que las cuatro van a ocurrir. El bucle original queda detrás y da las últimas 0 a 3 vueltas. Esta es `sum_n` en `-O3`, donde se han ejecutado todas las pasadas de bucle:

```
    MOV R5, [BP+2]                 ; n - 3, calculado una vez, delante
    ISUB R5, 3                     ; (eso es loop-hoist, la siguiente sección)
.v32opt_unroll_11:
    MOV R0, R5
    IGT R0, R4                     ; i < n - 3: las vueltas i, i+1, i+2, i+3 ocurren todas
    JF R0, .for_12_start           ; si no: el bucle original hace el resto
.v32opt_loop_5:
    mov R1, [R2]
    iadd R1, R4
    iadd R3, R1
.for_12_continue_p12:
    IADD R2, 1
    iadd R4, 1
    mov R1, [R2]
    iadd R1, R4
    iadd R3, R1
...                                ; cuatro copias del cuerpo en total
    IADD R2, 1
    iadd R4, 1
    MOV R0, R5                     ; la misma prueba, al final (loop-invert)
    IGT R0, R4
    JT R0, .v32opt_loop_5
.for_12_start:                     ; el bucle original, ahora el resto
    mov R0, R4
  mov R1, [BP+2]
  ilt R0, R1
  jf R0, .for_12_end
.v32opt_loop_6:
...
```

Cuatro vueltas cuestan ahora una prueba de tres instrucciones más cuatro cuerpos de cinco: menos de seis instrucciones por vuelta en lugar de las once de `-O2`. Por sí sola, partiendo de `-O2`, la pasada lleva `sum_n` de 720 a 484 ciclos y `sum64` de 589 a 400. Junto con las demás pasadas, como arriba, `sum_n` llega a 391 y `sum64` a 256.

`sum64` también se desenrolla así, aunque su límite es una constante: 64 vueltas son demasiadas para `loop-unroll`. Su bucle de resto nunca se ejecuta entonces (64 es múltiplo de 4), pero sigue ahí.

El factor es 4, o 2 para un cuerpo de más de 12 instrucciones, y un cuerpo de más de 24 instrucciones no se toca (`-floop-unroll-partial-factor=N` y las demás opciones `-floop-unroll-partial-*` de `v32opt --help`). La comparación debe ir en el mismo sentido que el avance (`i < n` contando hacia arriba, `i > n` contando hacia abajo), el límite no debe cambiar en el cuerpo y el cuerpo no debe llamar a nada.

La pasada también necesita que el registro que usa la prueba no se use cuando el bucle termina, porque la guarda lo escribe. `sum64` y `sum_n` escriben su resultado en `R0` después del bucle, lo que lo resuelve. `brighten` y `clear16` no devuelven nada, y v32opt no puede verlo en el código: `R0` es donde una función de C devuelve su valor, así que en un `ret` cuenta como todavía necesario. v32cc se lo dice, con `returns=0` en la línea `;@fn` de cada función `void` ([capítulo 8](08-your-language.es.md)), y entonces `R0` está libre en su `ret` y sus bucles también se pueden desenrollar. (El bucle de `clear16` se desenrolla por completo en `-O3`, antes de que esta pasada lo vea; `-O2 -floop-unroll-partial` muestra que esta pasada sola lo toma, de 154 a 109 ciclos). Sin la pista, con un v32cc más antiguo o con la pista eliminada, `brighten` cuesta 655 ciclos en `-O3` en lugar de 514.

## Trabajo hecho una vez: `loop-hoist`

Algunas instrucciones de un bucle dan la misma respuesta en cada vuelta. `sum_n` lee su límite de la pila cada vez que lo prueba, aunque `n` nunca cambia. `loop-hoist` hace ese trabajo una vez, delante del bucle. Con `-O2 -floop-hoist`:

```
    mov R3, 0
    mov R4, 0
    mov R2, [BP+2]                 ; n, leído una vez
.for_12_start:
    mov R0, R4
    ilt R0, R2                     ; antes: mov R1, [BP+2] / ilt R0, R1
  jf R0, .for_12_end
```

Una carga menos por vuelta: de 720 a 656 ciclos. En `-O3` la pasada se ejecuta después de `loop-unroll-partial`, y lo que encuentra es la guarda del bucle desenrollado, `MOV R0, [BP+2]` / `ISUB R0, 3`, al principio y otra vez al final. Las dos se convierten en una copia de `R5`, donde `n - 3` se calcula una vez, como muestra el listado de la sección anterior. `sum_n` pasa de 406 a 391 ciclos.

Lo que se puede mover es una **cadena**: un `MOV` o un `LEA` a un registro, seguido de aritmética sobre ese registro, donde todo lo que lee se mantiene igual durante todo el bucle. Eso significa constantes, registros que el bucle nunca escribe y una palabra del marco (`[BP+n]`) solo si el bucle no escribe nada en memoria. Un bucle que guarda en un array conserva sus cargas, porque v32opt no puede saber que el guardado nunca llega a esa palabra. Las instrucciones que podrían detener el programa (una división entre algo desconocido) nunca se mueven, ya que delante del bucle se ejecutarían incluso cuando el bucle no da ninguna vuelta.

El resultado necesita un registro que esté libre durante todo el bucle, y la pasada toma como mucho tres nuevos por bucle. Un bucle con un `call`, una instrucción de bloque (`movs`, `sets`, `cmps`) o una directiva `asm` dentro no se toca, y tampoco un bucle al que vuelve más de un salto o en el que se entra por el medio.

## Las ocho juntas

Cada pasada sola, partiendo de `-O2` (`sh build.sh -O2 -fNAME`), y cada pasada quitada de `-O3` (`sh build.sh -O3 -fno-NAME`):

| Compilación | `brighten` | `clear16` | `sum64` | `sum_n` | bytes |
|---|---|---|---|---|---|
| `-O2` | 1293 | 154 | 589 | 720 | 820 |
| `-O2 -finline` | **843** | 154 | 589 | 720 | 756 |
| `-O2 -floop-invert` | 1229 | 138 | 525 | 656 | 884 |
| `-O2 -floop-unroll` | 1293 | 34 | 589 | 720 | 992 |
| … también `-fpeephole-repeat-imm` | 1293 | **19** | 589 | 720 | 872 |
| `-O2 -floop-index` | 1293 | 122 | 461 | 720 | 796 |
| `-O2 -floop-strength` | 1293 | 140 | 527 | 658 | 852 |
| `-O2 -floop-unroll-partial` | 1293 | 109 | **400** | **484** | 1404 |
| `-O2 -floop-hoist` | 1293 | 154 | 589 | 656 | 820 |
| `-O3` | **514** | **19** | **256** | **391** | 1464 |
| `-O3 -fno-inline` | 1229 | 19 | 256 | 391 | 1312 |
| `-O3 -fno-loop-invert` | 530 | 19 | 272 | 407 | 1368 |
| `-O3 -fno-loop-unroll` | 514 | 61 | 256 | 391 | 1508 |
| `-O3 -fno-peephole-repeat-imm` | 514 | 34 | 256 | 391 | 1584 |
| `-O3 -fno-loop-index` | 514 | 19 | 322 | 391 | 1516 |
| `-O3 -fno-loop-strength` | 638 | 19 | 256 | 453 | 1496 |
| `-O3 -fno-loop-unroll-partial` | 655 | 19 | 397 | 530 | 872 |
| `-O3 -fno-loop-hoist` | 514 | 19 | 256 | 406 | 1472 |

Las pasadas se suman, y más que sumarse. Dos ejemplos de la tabla:

- **`brighten` sin `inline`** en `-O3` cuesta 1229 ciclos, lo mismo que `-O2 -floop-invert`. Con la llamada dentro del bucle, ninguna de las otras pasadas de bucle lo toma. La expansión en línea lo convierte en un bucle con el que pueden trabajar: con `inline` recibe dos punteros, la prueba invertida y cuatro copias de su cuerpo, y cuesta 514.
- **`clear16` sin `loop-unroll`** sigue bajando a 61: `loop-index` convierte el contador en la dirección, `loop-invert` mueve la prueba y `loop-unroll-partial` copia el cuerpo cuatro veces. Las pasadas que vienen después en el orden toman lo que dejan las anteriores.

## Por qué `-O3` puede ser más grande

Tres de las pasadas cambian tamaño por velocidad, y las demás ahorran tamaño:

| Pasada | Bytes que añade en `loops.c` (en `-O3`) | Por qué |
|---|---|---|
| `inline` | +152 | las llamadas, la preparación de argumentos y la propia `twice` desaparecen, pero el bucle de `brighten`, ahora sin llamada, se desenrolla en parte |
| `loop-index` | −52 | una instrucción menos por uso |
| `loop-strength` | −32 | una instrucción ahorrada por uso, y se añaden un puntero y su avance |
| `loop-invert` | +96 | una segunda copia de la prueba de cada bucle |
| `loop-unroll` | −44 | 16 copias del cuerpo de `clear16`, sin prueba ni salto: más pequeño que el bucle parcialmente desenrollado que recibiría si no |
| `peephole-repeat-imm` | −120 | los 15 `mov R0, 0` repetidos |
| `loop-unroll-partial` | +592 | cuatro copias de cada cuerpo, una guarda y el bucle original conservado para el resto |
| `loop-hoist` | −8 | la resta de una guarda escrita una vez delante, no al principio y otra vez al final |

(Cada cifra es el tamaño de `-O3` menos el tamaño de `-O3 -fno-NAME`). El desenrollado parcial es la mayor parte. Hace un bucle de N instrucciones unas cinco veces más grande, lo que es un buen trato para un bucle que da muchas vueltas y uno malo para un bucle que da pocas. Y las pasadas no pueden distinguir unos de otros, porque el límite no se conoce: son precisamente los bucles cuyo límite se desconoce los que esta pasada desenrolla. Un programa completo tiene muchos más bucles que se ejecutan unas pocas veces que bucles que se ejecutan miles, y ese es el tema de la siguiente sección.

## En programas reales

Los juegos del capítulo 5 en `-O3`, quitando cada pasada por turnos (`levels.sh`, las entradas del [capítulo 5](05-choosing-a-level.es.md#cuatro-juegos-cinco-compilaciones-cada-uno); ciclos por fotograma, media / máximo):

| Compilación | Pong de C, v32cc `-O1` | Scroller, v32cc `-O1` | Pong de Lua, v32lua |
|---|---|---|---|
| `-O2` | 17852 bytes, 2373 / 5074 | 26488 bytes, 10695 / 18091 | 66168 bytes, 4064 / 5053 |
| `-O3` | 17156, **1724 / 3575** | 26576, **8908 / 15658** | 67376, **4049 / 5003** |
| `-O3 -fno-inline` | 18016, 2357 / 4937 | 27492, 10263 / 17468 | 67180, 4049 / 5010 |
| `-O3 -fno-loop-invert` | 16992, 1740 / 3711 | 26160, 9310 / 16241 | 66532, 4064 / 5046 |
| `-O3 -fno-loop-strength` | 17156, 1724 / 3575 | 26576, 9020 / 15797 | 67376, 4049 / 5003 |
| `-O3 -fno-loop-unroll-partial` | 17156, 1724 / 3575 | 25976, 8926 / 15679 | 67184, 4049 / 5003 |
| `-O3 -fno-loop-hoist` | 17156, 1724 / 3576 | 26584, 8909 / 15666 | 67376, 4049 / 5003 |
| `-Os` | 16992, 1740 / 3712 | 25568, 9448 / 16418 | 66364, 4064 / 5046 |

(`-fno-loop-unroll`, `-fno-loop-index` y `-fno-peephole-repeat-imm` no cambiaron nada en el Pong de C ni en el scroller, y solo `-fno-peephole-repeat-imm` cambió el Pong de Lua, en 8 bytes. Todas las compilaciones dieron la firma de su juego).

- **`inline` es la mayor parte de `-O3`** en los juegos de C: sin ella, el fotograma del Pong de C cuesta 633 ciclos más (un 37 %) y el del scroller 1355 (un 15 %), y los dos programas son más grandes. Un juego en C llama a muchas funciones pequeñas, y cada llamada que deja de hacer ahorra el `call`, el `ret`, el marco y los guardados de argumentos. En el Pong de Lua hace el programa 196 bytes más grande, no ahorra nada en la media y ahorra 7 ciclos en el peor fotograma: el código de v32lua llama sobre todo a rutinas del entorno de ejecución, que rara vez son lo bastante pequeñas para expandirse en línea.
- **`loop-invert` es la segunda**: 16 ciclos por fotograma en el Pong de C, 402 en el scroller, 15 en el Pong de Lua. Todo bucle tiene una prueba, y la pasada solo cuesta una copia de la prueba.
- **Las otras pasadas de bucle hacen poco.** En el scroller, `loop-strength` ahorra 112 ciclos por fotograma y `loop-unroll-partial` 18, a cambio de 600 bytes. `loop-hoist` ahorra un ciclo o así y 8 bytes: los juegos tienen poco que se repita dentro de un bucle sin llamadas. En los dos Pong no ahorran nada, y `loop-unroll-partial` aun así le cuesta 192 bytes al Pong de Lua. Los bucles de un juego llaman a algo (dibujar, reproducir un sonido) en casi todas las vueltas, y ninguna de ellas toca un bucle con una llamada. `loop-unroll` y `loop-index` no encontraron nada que cambiar en los tres juegos.

Así que, para estos juegos, la velocidad de `-O3` es `inline` más `loop-invert`, y `-Os` conserva la primera y descarta la segunda. La compilación `-O3 -fno-loop-invert` del Pong de C es de hecho tan grande como su compilación `-Os`, byte a byte, y está a un ciclo de ella en velocidad. Las pasadas de bucle son para bucles del tipo del ejemplo de este capítulo, que dan muchas vueltas sin una llamada: borrar o copiar un búfer, una comprobación de colisiones sobre una lista de objetos, un mapa de tiles dibujado a mano. Si tu juego tiene un bucle así y es donde se va el tiempo, `-O3` lo encontrará. Si no, `-Os` es casi igual de rápido y más pequeño ([capítulo 5](05-choosing-a-level.es.md#qué-nivel)).

## Pedir más, o menos

Los límites anteriores son opciones:

| Opción | Por defecto | Qué limita |
|---|---|---|
| `-finline-max=N` | 8 | el cuerpo más largo que se expande en línea (0 a 32) |
| `-floop-unroll-max-trips=N` | 16 | el máximo de vueltas que se desenrollan por completo |
| `-floop-unroll-max-size=N` | 96 | el máximo de instrucciones de un bucle totalmente desenrollado |
| `-floop-unroll-partial-factor=N` | 0 (4, o 2 para un cuerpo grande) | las copias por vuelta de un bucle parcialmente desenrollado (2 a 8) |
| `-floop-unroll-partial-max-body=N` | 24 | el cuerpo más grande que se desenrolla en parte |
| `-floop-invert-max-test=N` | 8 | la prueba más larga que se copia |

Para un solo bucle o una sola función es mejor pedirlo en el código fuente: `#pragma unroll N`, `#pragma nounroll`, `#pragma v32cc loop hot`/`cold` de v32cc, e `inline`/`noinline` en una función. Llegan a v32opt como pistas `;@loop` y `;@fn`, y solo afectan a aquello sobre lo que están escritas. Un perfil (`--profile`) les dice a las pasadas de bucle qué bucles se ejecutan de verdad a menudo. Las dos cosas están en los capítulos [16](16-what-compilers-tell-the-optimizer.es.md) y [18](18-tuning-profiles-and-benchmarks.es.md).

## Resumen

- `inline` sustituye una llamada a una función pequeña (sin saltos, sin llamadas, sin variables locales, como mucho 8 instrucciones) por su cuerpo. Las pasadas de mirilla limpian después el paso de argumentos, y `dce` elimina la función cuando ya nada la llama. En C ahorra tanto tiempo como tamaño.
- `loop-invert` copia la prueba de un bucle al final: un salto menos por vuelta, a cambio de una copia de la prueba.
- `loop-unroll` escribe por completo un bucle de como mucho 16 vueltas constantes, y `peephole-repeat-imm` elimina los inmediatos que cada copia vuelve a asignar.
- `loop-index` integra `base + i` en el contador cuando el contador no se usa para nada más y el límite es una constante; `loop-strength` añade un puntero que recorre el array cuando no es así.
- `loop-unroll-partial` da cuatro vueltas por prueba y conserva el bucle original para las últimas 0 a 3. Es la pasada que hace grande `-O3`.
- `loop-hoist` calcula una vez, delante de un bucle, lo que daría la misma respuesta en cada vuelta: un parámetro leído de la pila, una dirección, la guarda de un bucle desenrollado.
- Ninguna de las pasadas de bucle toca un bucle que llama a algo. Por eso, en los juegos, la ganancia de `-O3` es sobre todo `inline` y `loop-invert`.

| Quieres | Haz |
|---|---|
| `-O3` sin una pasada | `-O3 -fno-NAME`, p. ej. `-fno-loop-unroll-partial` |
| una pasada encima de `-O2` | `-O2 -fNAME`, p. ej. `-O2 -floop-invert` |
| la expansión en línea de `-O3`, sin coste en tamaño | `-Os` |
| ver qué se expandió en línea, y qué no y por qué | `-d`, y después `grep 'DEBUG inline' OUT.asm` |
| más o menos desenrollado | `-floop-unroll-max-trips=N`, `-floop-unroll-partial-factor=N`, ... o `#pragma unroll N` en el bucle |
| el coste de cada función | un fotograma que la llama menos uno que no ([`cycles.sh`](examples/ch13-loops/cycles.sh)) |

Anterior: [Registros en lugar de memoria](12-registers-instead-of-memory.es.md) · Arriba: [Índice](README.es.md) · Siguiente: [El optimizador como compañero de laboratorio](14-the-optimizer-as-a-lab-partner.es.md)
