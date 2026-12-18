[English](03-first-optimization.md) | **Español** | [Français](03-first-optimization.fr.md)

# 3. Una primera optimización

> **Itinerario:** todos. Solo necesitas v32opt ([capítulo 2](02-installing.es.md)): el ensamblador se proporciona, así que no hace falta ningún compilador, ensamblador ni simulador. Los recuadros marcados *para lectores de ensamblador* se pueden saltar.

Este capítulo ejecuta v32opt sobre un programa pequeño, en todos los niveles, y mira lo que hizo. Verás adónde va la salida, cómo preguntarle a v32opt qué cambió, cómo saber si el resultado es más pequeño y más rápido sin ejecutarlo, y por qué `-O3` hizo el programa *más grande*. El capítulo 4 hace lo mismo dentro de una compilación real, y termina con un cartucho al que puedes jugar.

## Contenido

- [El programa](#el-programa)
- [Su ensamblador](#su-ensamblador)
- [Ejecutar v32opt](#ejecutar-v32opt)
- [Preguntar qué hizo: `-v` y `-t`](#preguntar-qué-hizo--v-y--t)
- [Qué cambió](#qué-cambió)
- [Contar la ganancia](#contar-la-ganancia)
- [Todos los niveles](#todos-los-niveles)
- [Por qué -O3 es más grande](#por-qué--o3-es-más-grande)
- [La única regla, otra vez](#la-única-regla-otra-vez)
- [Resumen](#resumen)

## El programa

Los archivos están en [`examples/ch03-first/`](examples/ch03-first/README.es.md). [`loops.c`](examples/ch03-first/loops.c) son catorce líneas de C:

```c
/* bucles promovidos por sí solos (promote-loops): el contador y la suma viven en registros dentro del bucle */
int g;
__attribute__((noinline)) int f(int x) { return x + 1; }
int lp(int n)
{
    int i;
    int s;
    s = 0;
    for (i = 0; i < n; i++) { s += i; s += i * 3; }
    g = f(s);
    for (i = 0; i < n; i++) { int t = i * 2; s += t; s -= i; }
    return s + g;
}
void main(void) { g = lp(10); }
```

Si no lees C: `main` llama a `lp` con 10. `lp` tiene dos **bucles** (las líneas `for`), cada uno de los cuales ejecuta su cuerpo diez veces con `i` contando 0, 1, ..., 9, sumando números a una suma acumulada `s`; entre ellos llama a una función diminuta `f`, y al final devuelve la suma. El programa no dibuja nada ni contiene ningún juego; es el tipo de código en el que un juego pasa su tiempo (bucles sobre cosas), lo bastante pequeño como para leerlo entero.

No es un programa escrito para este tutorial. Es uno de los programas de prueba del propio v32opt (en su árbol de código fuente como `testing/vars/loops.c`), y [`loops.asm`](examples/ch03-first/loops.asm) es lo que el compilador **v32cc** escribió para él, sin cambios, con su información de depuración y sus pistas para el optimizador activadas, como hacen los scripts de compilación generados. Por eso puedes seguir este capítulo sin ningún compilador.

## Su ensamblador

Abre `loops.asm` en un editor de texto. Tiene 128 líneas, de cuatro tipos:

| Una línea como | Es | ¿Cuenta como parte del programa? |
|---|---|---|
| `  mov R0, [BP-1]` | una **instrucción**, con sangría | sí: esto es el código |
| `__function_lp:` o `.for_1_start:` | una **etiqueta**, un nombre para el lugar que sigue, en el borde izquierdo | no |
| `  %define global_g 1` | una **directiva** del ensamblador | no |
| `;@src loops.c:9` | un comentario; los que empiezan por `;@` son notas del compilador, para v32opt y el depurador | no |

Contando solo las instrucciones:

```sh
$ grep -cE '^[[:space:]]+[a-zA-Z]' loops.asm
76
```

(El patrón significa «líneas que empiezan con espacios y después una letra»: las instrucciones con sangría. Las líneas `%define` empiezan por `%`, así que no se cuentan). Las 76 instrucciones son el programa. Este es el principio de `lp`, el primer bucle, sin las líneas de comentario:

```asm
__function_lp:
  push BP
  mov BP, SP
  isub SP, 4
  mov R0, 0
  mov [BP-2], R0
  mov R0, 0
  mov [BP-1], R0
.for_1_start:
  mov R0, [BP-1]
  mov R1, [BP+2]
  ilt R0, R1
  jf R0, .for_1_end
  mov R0, [BP-2]
  mov R1, [BP-1]
  iadd R0, R1
  mov [BP-2], R0
  mov R0, [BP-2]
  mov R1, [BP-1]
  imul R1, 3
  iadd R0, R1
  mov [BP-2], R0
.for_1_continue:
  mov R0, [BP-1]
  mov R1, R0
  iadd R1, 1
  mov [BP-1], R1
  jmp .for_1_start
.for_1_end:
```

No necesitas leer cada línea para ver el patrón: las variables viven en memoria (`[BP-1]` es `i`, `[BP-2]` es `s`, `[BP+2]` es `n`), y casi cada paso carga una de la memoria en un registro, hace una cosa y la vuelve a almacenar.

> [!NOTE]
> **Para lectores de ensamblador.** `push BP / mov BP, SP / isub SP, 4` construye el marco de pila de la función: cuatro palabras de locales por debajo de `BP`, y el argumento `n` por encima, en `[BP+2]`. El bucle tiene la forma que escriben todos los compiladores de C: comprobación arriba (`ilt`, y después `jf` para salir del bucle cuando la comprobación es falsa), cuerpo, incremento bajo `.for_1_continue` y un `jmp` de vuelta arriba. `mov R0, [BP-2]` justo después de `mov [BP-2], R0` vuelve a cargar un valor que sigue en R0: el compilador traduce `s += i` y `s += i * 3` por separado y nunca mira atrás.

## Ejecutar v32opt

Dale el archivo y un nivel. Aquí `-O2`, el nivel con el que el capítulo 1 sugería empezar:

```sh
$ v32opt loops.asm -O2
$ echo $?
0
$ ls
loops.asm  loops.c  loopsOpt.asm
```

No imprimió nada. Como la mayoría de las herramientas de línea de comandos, v32opt **calla cuando todo va bien**; el código de salida 0 dice que así fue. Escribió el resultado junto a la entrada, con `Opt` añadido al nombre: `loopsOpt.asm`. Tu original nunca se modifica.

Para elegir el nombre y la carpeta, usa `-o`. Una carpeta que aún no existe se crea:

```sh
$ v32opt loops.asm -O2 -o obj/loopsO2.asm
$ ls obj
loopsO2.asm
```

El orden de los argumentos no importa: `v32opt -O2 -o obj/loopsO2.asm loops.asm` es el mismo comando. Lo único que v32opt rechaza es un segundo nombre de archivo de entrada, porque no sabría cuál optimizar.

## Preguntar qué hizo: `-v` y `-t`

El silencio es bueno para los scripts de compilación y malo para la curiosidad. `-v` («verbose», detallado) te dice lo que hizo:

```sh
$ v32opt loops.asm -O2 -v -o obj/loopsO2.asm
--- Configuration: Enabled Optimizations ---
  - peephole-algebra
  - peephole-compiler-myopia
  - peephole-dead-stores
  - peephole-forwarding
  - peephole-immediate-prop
  - peephole-immediates
  - peephole-jmp-chain
  - peephole-jumps
  - peephole-loads
  - peephole-movs
  - peephole-pairs
  - peephole-reduce
  - peephole-shifts
  - peephole-zero-test
  - peephole-dead-regs
  - peephole-copies
  - constant-folding
  - cse
  - dce
  - omit-frame-pointers
  - promote-leaf
  - promote-loops
  - promote-regs
  - peephole-lua-checks (only for Lua: -L lua)
  - lua-loop-var (only for Lua: -L lua)
  - peephole-abs
    (24 total enabled)
Compiler hints found (calling convention: caller-save).
Source markers found.
Resolved 0 operand(s) to numeric %define values.
--- Starting Optimization Phase 1: Local Passes ---
Pass 1 applied 54 optimizations:
  - peephole-dead-stores:    3
  - peephole-forwarding:     5
  - peephole-movs:           4
  - peephole-reduce:         1
  - peephole-dead-regs:      3
  - peephole-copies:         11
  - promote-regs:            27
Pass 2 applied 2 optimizations:
  - peephole-forwarding:     1
  - peephole-dead-regs:      1
--- Starting Optimization Phase 2: Global Data-Flow ---

Optimization complete: 56 total optimizations applied.
Trigger count: 31 transform(s) applied (no --trigger-max cap set).
```

Léelo desde arriba:

- **La configuración.** Las 24 pasadas que `-O2` activa para C. Las que se llaman `peephole-...` (dieciséis arriba, `peephole-abs` abajo del todo) son las pasadas de `-O1`; el resto son lo que añade `-O2`. Las dos pasadas de Lua aparecen en la lista pero no se ejecutan sobre C.
- **Lo que encontró en el archivo.** Las líneas `;@` le dijeron que este programa usa la convención de llamada de v32cc (`caller-save`: el capítulo 12 explica por qué importa) y que lleva marcadores de código fuente, que v32opt mantendrá junto al código que describen para que un depurador pueda seguir encontrando tus líneas de C ([capítulo 19](19-debugging-optimized-code.es.md)).
- **Las pasadas, ronda a ronda.** v32opt ejecuta cada pasada activada sobre todo el programa, y luego lo vuelve a hacer, porque un cambio a menudo hace posible otro. Se detiene cuando una ronda no encuentra nada más. Aquí la ronda 1 hizo 54 cambios y la ronda 2 encontró otros dos que la ronda 1 había hecho posibles; la siguiente ronda no encontró nada, así que se detuvo (una ronda sin cambios no se lista).
- **Los totales.** 56 optimizaciones. El *recuento de disparos* (*trigger count*), 31, cuenta el mismo trabajo de otra manera: una pasada que mueve una variable a un registro toma una decisión pero reescribe cada instrucción que la usaba, y `promote-regs` informa de las instrucciones (27) mientras que el recuento de disparos cuenta las decisiones. El recuento de disparos es el que importa cuando buscas un cambio defectuoso, en el capítulo 7.

(Los encabezados de fase son internos; con `-O2` la mayor parte del trabajo, `promote-regs` incluida, se hace en la «fase 1»).

Cuando solo quieres los números, `-t` da una línea por cada pasada que hizo algo, en una forma que un script puede leer:

```sh
$ v32opt loops.asm -O2 -t -o obj/loopsO2.asm
peephole-dead-stores:3
peephole-forwarding:6
peephole-movs:4
peephole-reduce:1
peephole-dead-regs:4
peephole-copies:11
promote-regs:27
total:56
```

## Qué cambió

Esta es la misma parte de `lp` en `obj/loopsO2.asm`, de nuevo sin las líneas de comentario:

```asm
__function_lp:
  push BP
  mov BP, SP
  isub SP, 4
    mov R2, 0
    mov R3, 0
.for_1_start:
    mov R0, R3
  mov R1, [BP+2]
  ilt R0, R1
  jf R0, .for_1_end
    mov R1, R3
    iadd R2, R3
  imul R1, 3
    iadd R2, R1
.for_1_continue:
    iadd R3, 1
  jmp .for_1_start
.for_1_end:
```

En esta salida, las líneas que v32opt reescribió van sangradas con cuatro espacios y las que conservó tal cual con dos. Pasaron tres cosas:

1. **Las variables se movieron a registros.** `s` vive ahora en R2 e `i` en R3 durante toda la función. v32opt pudo hacerlo porque vio que nada toma nunca la dirección de `s` ni de `i`, así que nada más que este código puede leerlas o cambiarlas. Todos los `mov ..., [BP-1]` y `mov [BP-2], ...` de ellas han desaparecido.
2. **Desaparecieron las copias a través de R0.** Con los valores en registros, `s += i` es una sola instrucción, `iadd R2, R3`, en lugar de cuatro.
3. **El paso del contador se redujo.** `i++` eran cuatro instrucciones (carga, copia, suma, almacenamiento); ahora es `iadd R3, 1`.

`n` se quedó en memoria (`mov R1, [BP+2]`): es un argumento, que el llamador puso en la pila, y cargarlo una vez por vuelta cuesta lo mismo que cualquier otra instrucción.

> [!NOTE]
> **Para lectores de ensamblador.** La sangría de cuatro espacios es una costumbre de esta salida, no algo en lo que debas confiar. Para ver cada cambio y la pasada responsable, añade `-d`: cada línea eliminada o sustituida se queda en la salida como comentario, `; [DEBUG promote-regs] mov R0, [BP-1]`, justo encima de lo que la sustituyó. Prueba `v32opt loops.asm -O2 -d -g0 -o obj/debug.asm` y lee `lp`: puedes seguir cómo `promote-regs` convierte `mov R0, [BP-2]` en `mov R0, R2` y cómo luego `peephole-copies` lo elimina. El capítulo 9 trata de cómo leer esto.

## Contar la ganancia

El capítulo 1 decía que en Vircon32 cada instrucción cuesta un ciclo, así que puedes predecir la velocidad de un bucle contando las instrucciones que ejecuta en cada vuelta. Para el primer bucle, desde `.for_1_start` hasta su `jmp`:

| | comprobación | cuerpo | `i++` | salto atrás | **por vuelta** |
|---|---|---|---|---|---|
| `loops.asm` (el compilador) | 4 | 9 | 4 | 1 | **18** |
| `-O2` | 4 | 4 | 1 | 1 | **10** |

y el segundo bucle, contado de la misma forma, pasó de 20 a 10. Cada bucle da diez vueltas, así que entre los dos bucles se pasó de unas 380 instrucciones a unas 200: casi la mitad. El archivo entero pasó de 76 instrucciones a 57.

> [!IMPORTANT]
> Estas cifras se **contaron a partir de los listados**, no se midieron: este capítulo no tiene ningún cartucho que ejecutar. Contar es exacto en esta máquina para código lineal y bucles con un número de vueltas conocido, pero una medición sigue siendo la prueba. El capítulo 6 ejecuta ambas compilaciones de un programa en v32sim y compara sus recuentos de ciclos y sus resultados; el capítulo 14 usa el mismo método para comprobar predicciones como esta.

## Todos los niveles

Ejecuta los cinco niveles hacia `obj/` y cuenta las instrucciones de cada resultado:

```sh
$ for L in O0 O1 O2 O3 Os; do v32opt loops.asm -$L -o obj/loops$L.asm; done
$ for L in O0 O1 O2 O3 Os; do printf "%s " $L; grep -cE '^[[:space:]]+[a-zA-Z]' obj/loops$L.asm; done
O0 76
O1 70
O2 57
O3 119
Os 57
```

Junto con los recuentos de los bucles (a partir de los listados, como antes):

| Nivel | Instrucciones en el archivo | Primer bucle, por vuelta | Segundo bucle, por vuelta |
|---|---|---|---|
| (compilador) | 76 | 18 | 20 |
| `-O0` | 76 | 18 | 20 |
| `-O1` | 70 | 15 | 18 |
| `-O2` | 57 | 10 | 10 |
| `-O3` | 119 | unas 6 | unas 6 |
| `-Os` | 57 | 10 | 10 |

- **`-O0`** no cambia ninguna instrucción. (Aun así, el archivo no es idéntico: unas pocas líneas de marcador `;@src` se mueven para quedar junto al código que describen).
- **`-O1`** elimina el desperdicio que puede ver unas pocas líneas cada vez, como volver a cargar un valor recién almacenado (`peephole-compiler-myopia`) y un almacenamiento que se sobrescribe antes de que nadie lo lea (`peephole-dead-stores`). No puede mover variables a registros: para eso hace falta ver la función entera.
- **`-O2`** es donde ocurre el gran cambio, aquí como en la mayoría de los programas compilados.
- **`-Os`** da el mismo resultado que `-O2` para este programa: lo que añade sobre `-O2` es la expansión en línea, y no valía la pena expandir en línea `lp` ni `f` (`f` incluso está marcada `noinline` en el código fuente en C).
- **`-O3`** consiguió los bucles más rápidos y el archivo más grande.

## Por qué -O3 es más grande

`-t` muestra las tres pasadas que `-O3` añadió aquí:

```sh
$ v32opt -O3 -t loops.asm -o obj/loopsO3.asm
peephole-dead-stores:3
peephole-forwarding:6
peephole-movs:4
peephole-reduce:1
peephole-dead-regs:4
peephole-copies:11
promote-regs:27
loop-invert:4
loop-unroll-partial:2
loop-hoist:2
total:64
```

`loop-unroll-partial` **copió el cuerpo de cada bucle cuatro veces**, para que la comprobación y el salto atrás se ejecuten una vez cada cuatro vueltas en lugar de en cada vuelta; `loop-invert` movió la comprobación de cada bucle al final, lo que ahorra el `jmp`; y `loop-hoist` movió el trabajo que da el mismo resultado en cada vuelta a la entrada del bucle: aquí `n - 3`, que ahora se calcula una sola vez, en R4. El corazón del primer bucle es ahora esto (de `obj/loopsO3.asm`):

```asm
.v32opt_loop_1:
    mov R1, R3
    iadd R2, R3
  imul R1, 3
    iadd R2, R1
.for_1_continue_p2:
    iadd R3, 1
    mov R1, R3
    iadd R2, R3
  imul R1, 3
    iadd R2, R1
.for_1_continue_p3:
    iadd R3, 1
    ...                                    (dos copias más)
    MOV R0, R4                     ; n - 3, calculado antes del bucle
    IGT R0, R3
    JT R0, .v32opt_loop_1
```

Veinte instrucciones de trabajo y tres de comprobación para cuatro vueltas: unas seis por vuelta en lugar de diez. Como diez no es múltiplo de cuatro, a continuación viene una segunda copia, normal, del bucle, para ejecutar las vueltas que sobran. De ahí salen las 62 instrucciones adicionales.

Este es el intercambio que describía el capítulo 1. En un juego cuyo fotograma es demasiado lento, las copias de `-O3` merecen la pena; en un cartucho demasiado grande, o en un bucle que se ejecuta una vez por nivel, no. El capítulo 5 trata de cómo elegir, y el [capítulo 18](18-tuning-profiles-and-benchmarks.es.md) de dejar que una medición de tu programa decida qué bucles se copian.

> [!NOTE]
> **Para lectores de ensamblador.** Fíjate en la comprobación del bucle: `MOV R0, R4` / `IGT R0, R3` / `JT`. La primera instrucción solo copia R4 para que la comparación tenga un registro que pueda destruir, y un bucle escrito a mano se organizaría para necesitar aquí dos instrucciones, no tres. Leer con ojo crítico la salida de un optimizador es una habilidad en sí misma: los laboratorios del capítulo 15 la practican, y el capítulo 17 muestra cómo escribir código que deje menos por encontrar.

## La única regla, otra vez

`loops.asm` no tiene nada a lo que jugar, así que este capítulo solo podía contar. Un programa real sigue hacia el ensamblador y `packrom`, y entonces se aplica la regla del capítulo 1: **juega al cartucho optimizado antes de publicarlo**, y conserva el normal. El capítulo siguiente construye ambos a partir de proyectos reales, con los scripts que generan las v32tools, y los capítulos 6 y 7 muestran cómo compararlos y qué hacer cuando difieren.

## Resumen

| Quieres | Escribe |
|---|---|
| optimizar, escribiendo `NAMEOpt.asm` junto a la entrada | `v32opt NAME.asm -O2` |
| elegir adónde va la salida (las carpetas se crean) | `-o obj/NAMEOpt.asm` |
| ver lo que hizo, pasada a pasada y ronda a ronda | `-v` |
| una línea `pass:count` por pasada, para scripts | `-t` |
| ver cada cambio en la salida, con la pasada que lo hizo | `-d` (capítulo 9) |
| contar las instrucciones de un archivo | `grep -cE '^[[:space:]]+[a-zA-Z]' FILE.asm` |
| los niveles | `-O0` (nada), `-O1`, `-O2` (empieza aquí), `-O3` (el más rápido, puede ser más grande), `-Os` |

Anterior: [Instalación](02-installing.es.md) · Arriba: [Índice](README.es.md) · Siguiente: [El gemelo optimizado](04-the-optimized-twin.es.md)
