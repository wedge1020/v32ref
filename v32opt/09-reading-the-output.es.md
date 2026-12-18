[English](09-reading-the-output.md) | **Español** | [Français](09-reading-the-output.fr.md)

# 9. Leer la salida

> **Itinerario:** lector que conoce el ensamblador (y los lectores estudiante y con experiencia que siguen). Deberías saber qué son un registro, una carga, un almacenamiento y un salto; basta con el [capítulo 4 de la serie de v32as](../v32as/04-assembly-essentials.es.md) o con la [referencia del ensamblador](../asmref.es.md). Necesitas v32cc, v32opt, v32as y v32sim.

La parte III trata de entender lo que hizo el optimizador, no solo si ayudó. Este capítulo te da las herramientas para ello, todas ellas opciones que v32opt ya tiene: el modelo de costes que te dice lo que vale un cambio, `-t` para los totales, `-d` para cada cambio y la pasada que lo hizo, las etiquetas y las líneas `;@` que escribe, y comparar dos niveles con diff. Después cuenta un bucle a mano en cada nivel, predice su tiempo al ciclo y comprueba la predicción en v32sim. Los cuatro capítulos siguientes usan estas herramientas con una familia de pasadas cada uno.

## Contenido

- [El modelo de costes](#el-modelo-de-costes)
- [El ejemplo](#el-ejemplo)
- [`-t`: qué pasadas hicieron algo](#-t-qué-pasadas-hicieron-algo)
- [`-d`: cada cambio, y quién lo hizo](#-d-cada-cambio-y-quién-lo-hizo)
- [Lo que `-d` no muestra](#lo-que--d-no-muestra)
- [Las etiquetas que crea v32opt](#las-etiquetas-que-crea-v32opt)
- [Las líneas `;@` de la salida](#las-líneas--de-la-salida)
- [Comparar dos niveles con diff](#comparar-dos-niveles-con-diff)
- [Contar un bucle a mano](#contar-un-bucle-a-mano)
- [Resumen](#resumen)

## El modelo de costes

Todo lo que hace v32opt se juzga por dos números, y en Vircon32 ambos se pueden contar a partir de un listado ([capítulo 1](01-introduction.es.md#qué-significa-más-rápido-en-esta-máquina)):

| | cuesta | se cuenta como |
|---|---|---|
| **tiempo** | un ciclo por instrucción ejecutada, sea cual sea la instrucción | instrucciones en el camino que sigue el programa |
| **tamaño** | una palabra por instrucción, más una por inmediato | instrucciones del archivo, más sus inmediatos |

Un **inmediato** es un valor que va dentro de la propia instrucción: una constante (`ilt R0, 3000`), una dirección o una etiqueta (`mov R0, [global_total]`, `jf R0, .for_9_end`), o un desplazamiento de memoria (`mov [SP+1], R2`). Cuesta una palabra de programa y nada de tiempo. Así que `mov R0, R2` y `mov R0, 3000` tardan los dos un ciclo, y el segundo ocupa el doble. `[SP+0]` es la misma instrucción que `[SP]`, una palabra ([tamaño de las instrucciones](../asmref.es.md#tamaño-de-las-instrucciones-y-formas-de-los-operandos)).

Las consecuencias aparecen por toda la parte III:

- Un cambio que elimina una instrucción de un bucle ahorra un ciclo por vuelta, por simple que fuera la instrucción.
- Un cambio puede hacer el programa más rápido y más grande a la vez: copiar la comprobación de un bucle a su final ([capítulo 13](13-inlining-and-loops.es.md#probar-al-final-loop-invert)) añade palabras y quita instrucciones ejecutadas.
- Sustituir un registro por una constante (plegado de constantes, capítulo 11) puede hacer el programa *más grande* sin ahorrar nada por ejecución, porque la constante necesita una palabra de inmediato; solo compensa cuando permite que le siga otro cambio.

El ensamblador puede contar por ti. `v32as -T` lista cada instrucción que codifica, con su inmediato si lo tiene, así que:

```sh
$ v32as -c -T obj/work.asm | grep -c '^instruction:'
157
$ v32as -c -T obj/work.asm | grep -c '^immediate:'
86
```

157 instrucciones y 86 inmediatos: con las 2 palabras de datos del programa (la cadena `"O"`) son 245 palabras, y el archivo `.vbin` son 12 bytes de cabecera más 245 × 4 bytes = 992 bytes. Con `-O3`: 150 + 94 + 2 = 246 palabras, 996 bytes, un poco *más* que el programa normal, porque `-O3` copia cuatro veces el cuerpo del bucle ([más abajo](#contar-un-bucle-a-mano)).

## El ejemplo

[`examples/ch09-reading/work.c`](examples/ch09-reading/work.c) es el programa del [capítulo 8](08-your-language.es.md): la letra O cruza la pantalla, y cada 30 fotogramas se ejecuta un cálculo de 3000 vueltas, cada una de las cuales llama a una función pequeña:

```c
int mix( int a, int b )
{
    return a * 3 + b;
}

void calculation( void )
{
    int i;
    for( i = 0; i < WORK; i++ )
        total = mix( total, i ) & 1023;
}
```

Compílalo con las pistas de v32cc (`-O1`, capítulo 8), y optimízalo en cada nivel en archivos que puedas leer:

```sh
$ cd examples/ch09-reading
$ v32cc -O1 work.c -o obj/work.asm --rom-xml obj/work.xml
$ for l in O1 O2 O3 Os; do v32opt obj/work.asm -$l -o obj/work$l.asm; done
```

Esto es lo que escribió v32cc para las dos funciones, sin las líneas `;@`:

```asm
__function_mix:
  push BP
  mov BP, SP
  mov R0, [BP+2]
  imul R0, 3
  mov R1, [BP+3]
  iadd R0, R1
.return:
  mov SP, BP
  pop BP
  ret

__function_calculation:
  push BP
  mov BP, SP
  isub SP, 3
  mov R0, 0
  mov [BP-1], R0
.for_9_start:
  mov R0, [BP-1]
  ilt R0, 3000
  jf R0, .for_9_end
  mov R0, [global_total]
  mov [SP], R0
  mov R0, [BP-1]
  mov [SP+1], R0
  call __function_mix
  and R0, 1023
  mov [global_total], R0
.for_9_continue:
  mov R0, [BP-1]
  mov R1, R0
  iadd R1, 1
  mov [BP-1], R1
  jmp .for_9_start
.for_9_end:
.return:
  mov SP, BP
  pop BP
  ret
```

`i` vive en el marco, en `[BP-1]`; `isub SP, 3` reserva esa palabra y dos más por debajo para los argumentos de `mix`, que el bucle almacena en `[SP]` y `[SP+1]` y que `mix` lee como `[BP+2]` y `[BP+3]` (por encima de su `BP` guardado y de la dirección de retorno). La sección [convención de llamada](../asmref.es.md#convención-de-llamada) de la referencia describe la disposición.

## `-t`: qué pasadas hicieron algo

El [capítulo 3](03-first-optimization.es.md#preguntar-qué-hizo--v-y--t) presentó `-v` y `-t`. Para leer, `-t` en dos niveles lado a lado es el primer vistazo más rápido:

```sh
$ v32opt obj/work.asm -O2 -t -o /dev/null
peephole-forwarding:2
peephole-movs:1
peephole-dead-regs:1
peephole-copies:3
constant-folding:1
omit-frame-pointers:8
promote-loops:4
total:20
$ v32opt obj/work.asm -O3 -t -o /dev/null
peephole-compiler-myopia:4
peephole-forwarding:3
peephole-movs:1
peephole-dead-regs:2
peephole-copies:7
dce:7
inline:8
promote-regs:7
loop-invert:3
loop-unroll-partial:1
total:43
```

Ya hay una historia. `-O2` eliminó la preparación del marco de dos pequeñas funciones de biblioteca (`end_frame` y `get_selected_texture`, cuatro instrucciones cada una), y movió una variable a un registro (`promote-loops`, cuatro líneas), aunque el bucle en el que está llama a una función; las pasadas de mirilla ordenaron después lo que quedaba. `-O3` pegó ocho llamadas (`inline`), borró siete funciones a las que ya no llamaba nadie (`dce`), y solo *entonces* movió una variable a un registro con otra pasada (`promote-regs`); después, dos pasadas de bucle tomaron un bucle que `-O2` deja en paz (`loop-invert`, `loop-unroll-partial`). Por qué los dos niveles promueven con pasadas distintas es una pregunta que este capítulo responde [más abajo](#comparar-dos-niveles-con-diff).

Los recuentos están en las unidades propias de cada pasada: instrucciones para la mayoría, llamadas para `inline`, funciones para `dce`, bucles para `loop-invert`. `-O3 -v` añade las rondas: aquí dos, y la segunda encontró tres cambios que la primera había hecho posibles. También muestra que ambos niveles se ejecutaron dos veces: `calculation` usa ahora `R2`, algo que su línea `;@fn ... clobbers=R0-R1` no permitía, mientras que `main` mantiene un valor en `R2` a través de la llamada, así que v32opt volvió a optimizar el programa sin fiarse de esa lista ([capítulo 12](12-registers-instead-of-memory.es.md)). `-t` solo cuenta la ejecución cuya salida se escribe.

## `-d`: cada cambio, y quién lo hizo

`-d` escribe la salida con cada cambio marcado. Una línea que una pasada eliminó o sustituyó se queda como comentario, `; [DEBUG pass] old line`, encima de lo que la sustituyó, y algunas pasadas añaden un comentario que explica una decisión. Las propias líneas optimizadas van sangradas con cuatro espacios, y las que no se tocaron con dos. Esta es `calculation` con `-O3`:

```sh
$ v32opt obj/work.asm -O3 -d -o obj/workO3d.asm
[DEBUG inline] Inlined 8 call(s) total
```

```asm
__function_calculation:
  push BP
  mov BP, SP
  isub SP, 3
; [DEBUG promote-regs] PROMOTE-REGS: [BP-1] lives in R2 (always written before read: no load)
; [DEBUG peephole-copies] mov R0, 0
; [DEBUG promote-regs] mov [BP-1], R0
; [DEBUG peephole-copies] mov R2, R0
    mov R2, 0
.v32opt_unroll_1:
    MOV R0, R2
    ILT R0, 2997
    JF R0, .for_9_start
.v32opt_loop_2:
  mov R0, [global_total]
  mov [SP], R0
    mov [SP+1], R2
    mov R0, [SP+0]
    imul R0, 3
    iadd R0, R2
  and R0, 1023
  mov [global_total], R0
.for_9_continue_p2:
    iadd R2, 1
  ...                              (cuerpo, .for_9_continue_p3, iadd; cuerpo, .for_9_continue_p4, iadd)
  mov R0, [global_total]
  mov [SP], R0
    mov [SP+1], R2
    mov R0, [SP+0]
    imul R0, 3
    iadd R0, R2
  and R0, 1023
  mov [global_total], R0
.for_9_continue_p5:
    iadd R2, 1
    MOV R0, R2
    ILT R0, 2997
    JT R0, .v32opt_loop_2
.for_9_start:
; [DEBUG promote-regs] mov R0, [BP-1]
    mov R0, R2
  ilt R0, 3000
  jf R0, .for_9_end
.v32opt_loop_3:
  mov R0, [global_total]
  mov [SP], R0
; [DEBUG promote-regs] mov R0, [BP-1]
; [DEBUG peephole-copies] mov R0, R2
; [DEBUG peephole-copies] mov [SP+1], R0
    mov [SP+1], R2
; [DEBUG inline] Inlined CALL __function_mix (4 insns)
    mov R0, [SP+0]
    imul R0, 3
; [DEBUG peephole-forwarding] mov R1, [SP+1]
; [DEBUG peephole-dead-regs] MOV R1, R2
; [DEBUG peephole-forwarding] iadd R0, R1
    iadd R0, R2
  and R0, 1023
  mov [global_total], R0
.for_9_continue:
; [DEBUG promote-regs] mov R0, [BP-1]
; [DEBUG peephole-dead-regs] mov R0, R2
; [DEBUG peephole-forwarding] mov R1, R0
; [DEBUG peephole-copies] mov R1, R2
; [DEBUG peephole-copies] iadd R1, 1
    iadd R2, 1
; [DEBUG promote-regs] mov [BP-1], R1
; [DEBUG peephole-copies] mov R2, R1
    mov R0, R2
  ilt R0, 3000
    JT R0, .v32opt_loop_3
.for_9_end:
.return:
  mov SP, BP
  pop BP
  ret
```

(`[DEBUG inline] Inlined 8 call(s) total` se imprime en la terminal, no se escribe en el archivo. La línea `...` es nuestra, para ahorrar espacio: el archivo tiene las cuatro copias).

Ahora hay dos bucles. El segundo, desde `.for_9_start` hacia abajo, es el bucle que escribió v32cc, con cada cambio marcado. El primero, desde `.v32opt_unroll_1`, es una copia que `loop-unroll-partial` puso delante: el cuerpo de cuatro vueltas, que se ejecuta mientras queden al menos cuatro vueltas (`i < 2997`), y después el bucle original hace lo que falta. Las copias no llevan comentarios `[DEBUG]` propios: se hicieron a partir del bucle tal como lo habían dejado las pasadas anteriores, así que su historia es la historia del original de abajo. El [capítulo 13](13-inlining-and-loops.es.md#cuatro-vueltas-cada-vez-loop-unroll-partial) explica la pasada.

La forma de leer una serie de comentarios `[DEBUG]` es **como la historia de las líneas que tiene debajo**. Cada línea que escribió v32cc y que tocó una pasada tiene sus propios comentarios, en orden: el primero muestra la línea tal como la escribió v32cc, cada uno de los siguientes la línea tal como la dejó la pasada anterior, y la historia termina con una línea sangrada (lo que queda) o con nada (la línea ha desaparecido). Toma el paso `i++` del bucle original, que v32cc escribió como cuatro instrucciones:

```asm
; [DEBUG promote-regs] mov R0, [BP-1]       línea 1: i está ahora en R2, así que la carga pasó a ser "mov R0, R2"...
; [DEBUG peephole-dead-regs] mov R0, R2     ...y después desapareció: ya nada necesitaba R0
; [DEBUG peephole-forwarding] mov R1, R0    línea 2: pasó a ser "mov R1, R2", leyendo R2 directamente...
; [DEBUG peephole-copies] mov R1, R2        ...y después desapareció: la suma puede trabajar sobre el propio R2
; [DEBUG peephole-copies] iadd R1, 1        línea 3: pasó a ser...
    iadd R2, 1                              ...esto, la única instrucción que queda
; [DEBUG promote-regs] mov [BP-1], R1       línea 4: el almacenamiento pasó a ser "mov R2, R1"...
; [DEBUG peephole-copies] mov R2, R1        ...y después desapareció: R2 ya contiene el resultado
```

Cuatro pasadas hicieron siete cambios en cuatro líneas, y queda una instrucción. El cuerpo del bucle se lee igual. `mov R1, [SP+1]` es el `mix` pegado leyendo su segundo argumento: forwarding vio que el bucle acababa de almacenar R2 ahí y lo convirtió en `MOV R1, R2`, dead-regs eliminó esa copia, y forwarding convirtió `iadd R0, R1` en `iadd R0, R2`. El valor se sigue almacenando en `[SP+1]`, pero ya nada lo vuelve a leer.

El primer comentario de la función es de otro tipo: una explicación. `promote-regs` dice qué palabra del marco movió a qué registro, y por qué no necesitó ninguna carga al principio (`always written before read`). Las pasadas que toman decisiones (`promote-*`, `inline`, las pasadas de bucle) escriben líneas así; las pasadas de mirilla solo registran las líneas que cambian.

> [!TIP]
> La salida de `-d` es un programa. Aquí se ensambla exactamente al mismo `.vbin` que la salida sin `-d` (`cmp` no encuentra ninguna diferencia), así que puedes construir y ejecutar el archivo anotado mientras lo lees.

## Lo que `-d` no muestra

No todos los cambios dejan un comentario donde ocurrieron:

- **Las funciones borradas** desaparecen. `dce:7` en `-t` significa que han desaparecido siete funciones del archivo, `mix` entre ellas (`inline` pegó su única llamada), y `-d` no tiene nada que decir de ellas. Compara las etiquetas de función de la entrada y de la salida para ver cuáles.
- **La inversión de bucles** solo se marca por lo que añade: una etiqueta nueva (`.v32opt_loop_2`, `.v32opt_loop_3`) y una comprobación al final del bucle. El `jmp .for_9_start` que sustituyó no tiene comentario.
- **El desenrollado parcial** solo se marca por sus etiquetas y su guarda, como arriba. Su guarda está escrita en mayúsculas (`MOV R0, R2`), como escribe v32opt las instrucciones que se inventa en lugar de copiar o cambiar (`MOV R2, 0` con `-O2`, `JT` al final de un bucle invertido), lo que hace que sean fáciles de localizar.
- **El total de `inline`** (`Inlined 8 call(s)`) va a la terminal, como arriba. Cada llamada pegada se marca en su sitio (`Inlined CALL __function_mix (4 insns)`).

Así que lee `-d` junto con `-t`: si `-t` lista una pasada que no encuentras en el archivo de `-d`, es una de estas.

## Las etiquetas que crea v32opt

v32opt solo añade etiquetas donde hace falta un nuevo destino de salto. Las crean dos pasadas:

| Etiqueta | La crea | Marca |
|---|---|---|
| `.v32opt_loop_N` (o `__v32opt_loop_N`) | `loop-invert` | el principio del cuerpo de un bucle, al que salta la comprobación copiada al final |
| `.v32opt_unroll_N` (o `__v32opt_unroll_N`) | `loop-unroll-partial` | la guarda delante de un bucle desenrollado parcialmente |
| la etiqueta propia del bucle más `_pN` (`.for_9_continue_p2`) | `loop-unroll-partial` | una etiqueta del cuerpo, en la copia N |
| la etiqueta propia del bucle más `_uN` | `loop-unroll` | una etiqueta del cuerpo, en la copia N de un bucle desenrollado por completo |

El prefijo sigue a las etiquetas del bucle que cambió: v32cc escribe etiquetas locales (`.for_9_start`), así que las de v32opt también son locales; v32lua escribe etiquetas `__`, y lo mismo hacen las de v32opt en su salida. Las etiquetas que escribió el compilador se quedan, aunque ya nada salte a ellas (`.for_9_continue` arriba): una etiqueta no cuesta ninguna palabra del programa. N va aumentando a lo largo del archivo.

## Las líneas `;@` de la salida

v32opt conserva en su salida las pistas del compilador, ajustadas a lo que hizo:

- La **cabecera** se queda: `;@hints 1 abi=caller-save` sigue siendo la primera línea.
- Las **líneas `;@fn`** de las funciones que borró se van con ellas: `work.asm` tiene 10, `workO3.asm` tiene 3, las siete que eliminó `dce` han desaparecido.
- Los **marcadores de código fuente** (`;@src FILE:LINE`, de la opción `-g` de v32cc) se mueven con el código que describen, que es lo que permite a un depurador mostrar tu línea de C en un programa optimizado ([capítulo 19](19-debugging-optimized-code.es.md)). También hacen que la salida sea más fácil de leer. Compilado con `-g` y optimizado con `-O3`, `calculation` queda así:

  ```asm
  .v32opt_loop_2:
  ;@src work.c:22
    mov R0, [global_total]
    mov [SP], R0
      mov [SP+1], R2
  ;@src work.c:15
      mov R0, [SP+0]
      imul R0, 3
      iadd R0, R2
  ;@src work.c:22
    and R0, 1023
    mov [global_total], R0
  ```

  La línea 15 es `return a * 3 + b;`, el cuerpo de `mix`, ahora dentro del bucle de la línea 22. Al principio de la función también se ha reescrito un **registro de variable**: `;@var i loc=R2 type=int` dice que `i` está ahora en R2. `-g0` elimina los marcadores de la salida; `--check-src` y `--check-vars` los comprueban.

## Comparar dos niveles con diff

Dos niveles difieren en un conjunto conocido de pasadas, así que un `diff` de sus salidas muestra lo que hicieron esas pasadas. Los archivos enteros difieren en muchos sitios en cuanto interviene `inline`; es más fácil ir función a función. Sin las líneas de comentario:

```sh
$ fn() { grep -v '^\s*;' "$1" | sed -n '/^__function_calculation:/,/^  ret/p'; }
$ diff <(fn obj/workOs.asm) <(fn obj/workO3.asm)
5a6,53
> .v32opt_unroll_1:
>     MOV R0, R2
>     ILT R0, 2997
>     JF R0, .for_9_start
> .v32opt_loop_2:
...                                (las cuatro copias del cuerpo)
>     MOV R0, R2
>     ILT R0, 2997
>     JT R0, .v32opt_loop_2
9a58
> .v32opt_loop_3:
20c69,71
<   jmp .for_9_start
---
>     mov R0, R2
>   ilt R0, 3000
>     JT R0, .v32opt_loop_3
```

`-Os` es `-O3` sin las pasadas de bucle, y en esta función la diferencia son exactamente dos de ellas. `loop-unroll-partial` añadió todo el primer bloque: la guarda, las cuatro copias y su comprobación. `loop-invert` hizo los tres últimos cambios: el salto de vuelta a la comprobación de arriba se convirtió en una copia de la comprobación al final, que solo salta atrás mientras el bucle continúa. Son tres instrucciones en lugar de una en el código del bucle, y (como cuenta la sección siguiente) una instrucción menos por vuelta.

El otro diff que importa aquí es el que hay entre el código de v32cc y `-O2`:

```sh
$ diff <(fn obj/work.asm) <(fn obj/workO2.asm)
6a7
>     MOV R2, 0
8c9
<   mov R0, [BP-1]
---
>     mov R0, R2
13,14c14
<   mov R0, [BP-1]
<   mov [SP+1], R0
---
>     mov [SP+1], R2
19,22c19
<   mov R0, [BP-1]
<   mov R1, R0
<   iadd R1, 1
<   mov [BP-1], R1
---
>     iadd R2, 1
```

Con `-O2`, `i` vive en `R2`, aunque el bucle sigue llamando a `mix`. Con la convención de llamada de v32cc (la cabecera dice `caller-save`) una llamada puede cambiar cualquier registro, así que normalmente un valor en un registro no sobrevive a ella. Pero v32cc también escribió lo que `mix` cambia de verdad, `;@fn __function_mix leaf escapes=none clobbers=R0-R1`, así que `R2` está a salvo a través de esa llamada, y `promote-loops` carga `i` en él una sola vez, antes del bucle (`MOV R2, 0`: `constant-folding` vio que el valor cargado es el 0 recién almacenado). El [capítulo 12](12-registers-instead-of-memory.es.md#una-llamada) tiene los detalles. Con `-O3`, `inline` elimina primero la llamada, y entonces `promote-regs` ya no tiene nada en su camino, para toda la función. Un bucle sin llamada es también lo que necesitan las pasadas de bucle, y `loop-unroll-partial` necesita una cosa más, que v32cc también dice: `calculation` no devuelve nada (`returns=0`), así que `R0`, que usa su guarda, está libre cuando termina el bucle. Ese es el patrón de la mayoría de las ganancias de `-O3`: una pasada quita el obstáculo de otra.

## Contar un bucle a mano

Ahora la predicción. Cuenta las instrucciones de una vuelta del bucle, desde la comprobación hasta el salto atrás, en cada nivel. Para el programa normal, la vuelta incluye la llamada y todo `mix`:

| | comprobación | cuerpo antes de la llamada | la llamada y `mix` | después de la llamada | `i++` | atrás | **por vuelta** |
|---|---|---|---|---|---|---|---|
| normal | 3 | 4 | 1 + 9 | 2 | 4 | 1 | **24** |
| `-O2` | 3 | 3 | 1 + 9 | 2 | 1 | 1 | **20** |
| `-Os` | 3 | 3 + 3 (`mix`, expandida en línea) | | 2 | 1 | 1 | **13** |
| `-O3`, cuatro vueltas | 3 (al final) | 4 × (3 + 3) | | 4 × 2 | 4 × 1 | | **39**, 9,75 por vuelta |

(Para `-O3` la comprobación al final *es* el salto atrás: `MOV R0, R2 / ILT R0, 2997 / JT R0, .v32opt_loop_2`, una vez cada cuatro vueltas. 3000 es múltiplo de cuatro, así que el bucle desenrollado hace las 3000 vueltas, y el bucle original de debajo solo ejecuta su comprobación una vez, para descubrir que no queda nada).

3000 vueltas a 24 instrucciones son 72.000 ciclos; a 20, 60.000; 750 veces cuatro vueltas a 39, 29.250. Alrededor del bucle hay unas pocas instrucciones que se ejecutan una vez por cálculo: el `call` y la preparación de la función, la última comprobación (la que termina el bucle) y el retorno. Para el programa normal son 6 + 3 + 3 = 12 (la llamada, cinco instrucciones de preparación; la comprobación que termina el bucle; el retorno). `-O2` añade una, `MOV R2, 0`: 13. `-Os` tiene 5 + 3 + 3 = 11: `mov R2, 0` sustituye dos instrucciones de la preparación, y el 3 del medio es la comprobación *antes* de la primera vuelta (la comprobación al final de la última vuelta, la que no salta atrás, es una de las 13 de esa vuelta). `-O3` tiene esas 11 y la guarda antes de las cuatro primeras vueltas, 3 más: 14. Coste previsto de un cálculo: 72.012 ciclos el normal, 60.013 con `-O2`, 39.011 con `-Os`, 29.264 con `-O3`.

[`extra.sh`](examples/ch09-reading/extra.sh) lo mide. Ejecuta un cartucho en v32sim y compara el fotograma más lento, el del cálculo, con el fotograma anterior, que hace todo lo demás igual:

```sh
$ ./Make.sh
$ sh extra.sh bin/work.v32 bin/workOpt.v32
bin/work.v32         frame 280: 72129 cycles, frame 279: 117 cycles, extra 72012
bin/workOpt.v32      frame 280: 29334 cycles, frame 279: 70 cycles, extra 29264
$ V32OPT_FLAGS=-O2 ./Make.sh
$ sh extra.sh bin/workOpt.v32
bin/workOpt.v32      frame 280: 60122 cycles, frame 279: 109 cycles, extra 60013
$ V32OPT_FLAGS=-Os ./Make.sh
$ sh extra.sh bin/workOpt.v32
bin/workOpt.v32      frame 280: 39082 cycles, frame 279: 71 cycles, extra 39011
```

Todas las predicciones, al ciclo. (El fotograma normal es más barato en cada gemelo, 117 → 109 → 70 ciclos, porque las funciones pequeñas a las que llama perdieron la preparación de sus marcos con `-O2` y se pegaron en `main` con `-O3`. Los ciclos adicionales no incluyen eso).

Este es el método del resto de la parte III: lee la salida, cuenta lo que debería ahorrar un cambio y deja que v32sim lo confirme. Dos observaciones más de la tabla, para llevarlas a los capítulos siguientes:

- **La inversión de bucles vale una instrucción por vuelta**, y le cuesta al programa tres palabras por bucle (dos de las instrucciones de la comprobación copiada llevan inmediatos; el `jmp` al que sustituye tenía uno). Tras el desenrollado parcial solo queda un salto atrás cada cuatro vueltas que ahorrar.
- **El desenrollado parcial vale aquí 3,25 instrucciones por vuelta** (13 → 9,75: desaparecen tres de cada cuatro comprobaciones y saltos), y cuesta 280 bytes: `-O3 -fno-loop-unroll-partial` da un programa de 716 bytes, `-O3` uno de 996.
- **El bucle de `-O3` sigue haciendo trabajo que se ve que sobra.** El `mix` expandido en línea lee su primer argumento de `[SP]`, donde el bucle acaba de almacenar R0 (`mov [SP], R0` y después `mov R0, [SP+0]`), y los almacenamientos en `[SP]` y `[SP+1]` que solo servían para pasarle argumentos a `mix` siguen ahí: tres de las nueve instrucciones de cada copia son restos de la llamada. El [capítulo 13](13-inlining-and-loops.es.md#expansión-en-línea-inline), sobre la expansión en línea, vuelve a lo que deja tras de sí una llamada pegada, y la [parte IV](15-labs.es.md) te propone superar al optimizador en bucles como este.

## Resumen

- **Modelo de costes**: el tiempo son instrucciones ejecutadas, un ciclo cada una; el tamaño son instrucciones más inmediatos, una palabra cada uno. `v32as -c -T` cuenta ambos.
- **`-t`** en dos niveles da los totales por pasada; léelo primero. Sus unidades son las propias de cada pasada (instrucciones, llamadas, funciones, bucles).
- **`-d`** conserva cada línea eliminada o sustituida como `; [DEBUG pass] line` encima de su sustituta, y algunas pasadas explican sus decisiones. Lee una serie de comentarios de arriba abajo, como la historia de una línea. El archivo de `-d` se ensambla al mismo programa.
- **Lo que no está en `-d`**: las funciones borradas, el salto sustituido por `loop-invert`, la historia de las copias que hace `loop-unroll-partial` y el total de `inline` (en la terminal).
- **Etiquetas**: `.v32opt_loop_N` (inversión de bucles), `.v32opt_unroll_N` y `_pN` (desenrollado parcial), `_uN` (desenrollado completo), locales o `__` como las del propio bucle.
- **Las líneas `;@`** se quedan con el código: la cabecera, las líneas `;@fn` de las funciones que sobreviven, los marcadores `;@src` y los registros `;@var` de `-g`, que además hacen que la salida sea más fácil de leer.
- **Compara con diff** una función cada vez entre dos niveles; las pasadas que difieren explican el diff, y un diff que no es lo que esperabas plantea una pregunta.
- **Cuenta un bucle** por vuelta, suma lo que se ejecuta una vez, y v32sim lo confirma al ciclo: 24 → 9,75 instrucciones por vuelta, 72.012 → 29.264 ciclos.

| Quieres | Haz |
|---|---|
| los totales por pasada | `v32opt IN.asm -O3 -t -o /dev/null` |
| cada cambio, marcado | `v32opt IN.asm -O3 -d -o OUT.asm` |
| tus líneas de C en la salida | compila con `-g`; `-g0` para quitarlas |
| instrucciones y palabras | `v32as -c -T FILE.asm \| grep -c '^instruction:'` (y `'^immediate:'`) |
| dos niveles, una función | `diff <(fn A.asm) <(fn B.asm)` con `fn` como arriba |
| los ciclos de un fragmento de código | el fotograma que lo ejecuta menos un fotograma que no lo hace (`extra.sh`) |

Anterior: [Tu lenguaje y v32opt](08-your-language.es.md) · Arriba: [Índice](README.es.md) · Siguiente: [Las pasadas de mirilla](10-the-peephole-passes.es.md)
