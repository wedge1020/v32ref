[English](11-whole-function-analysis.md) | **Español** | [Français](11-whole-function-analysis.fr.md)

# 11. Análisis de función completa

> **Itinerario:** lector que conoce el ensamblador (y el estudiante y el programador con experiencia que lo siguen). Lee primero el [capítulo 10](10-the-peephole-passes.es.md). Necesitas v32opt, v32as y v32cc; Graphviz (`dot`) para dibujar grafos; y, para las mediciones, las herramientas del [capítulo 8](08-your-language.es.md).

Las pasadas de mirilla del capítulo 10 se detienen en cada etiqueta, porque a ella puede llegar un salto desde otro sitio. `-O2` añade pasadas que no tienen que detenerse, porque saben de dónde vienen los saltos. Descomponen el programa en **bloques básicos**, tramos de código seguidos con una sola entrada y una sola salida, y conectan los bloques en un **grafo de flujo de control**. Este capítulo dibuja ese grafo y después recorre las cuatro pasadas de `-O2` que no tratan de registros: `cse`, `constant-folding`, `dce` y `omit-frame-pointers`. Las otras tres, las pasadas de promoción, son el tema del [capítulo 12](12-registers-instead-of-memory.es.md). Al final, las mediciones muestran cuál de las cuatro vale más, y por qué hace falta el capítulo 12.

## Contenido

- [Cómo se ejecuta `-O2`](#cómo-se-ejecuta--o2)
- [Bloques básicos y el grafo](#bloques-básicos-y-el-grafo)
- [`--dot`: dibujar el grafo](#--dot-dibujar-el-grafo)
- [El archivo de laboratorio](#el-archivo-de-laboratorio)
- [`cse`: el mismo cálculo dos veces](#cse-el-mismo-cálculo-dos-veces)
- [`constant-folding`: un registro conocido en todos los caminos](#constant-folding-un-registro-conocido-en-todos-los-caminos)
- [`dce`: funciones a las que nadie llama](#dce-funciones-a-las-que-nadie-llama)
- [`omit-frame-pointers`: marcos que nadie usa](#omit-frame-pointers-marcos-que-nadie-usa)
- [En programas reales](#en-programas-reales)
- [Resumen](#resumen)

## Cómo se ejecuta `-O2`

`-O2` es `-O1` más siete pasadas: `cse`, `dce`, `constant-folding`, `omit-frame-pointers` y las tres pasadas de promoción (`promote-regs`, `promote-leaf`, `promote-loops`; para Lua también `lua-loop-var`). No se ejecutan todas en el mismo momento. v32opt trabaja en tres fases:

1. **La ronda** del [capítulo 10](10-the-peephole-passes.es.md#cómo-se-ejecuta--o1), repetida hasta que una ronda no cambia nada. En `-O2`, las pasadas de promoción se ejecutan cerca del principio de cada ronda, antes de las de mirilla, y `cse`, `dce` y `omit-frame-pointers` se ejecutan al final, después de `peephole-jumps`.
2. **El grafo.** Una vez, después de las rondas: v32opt construye el grafo de flujo de control y ejecuta sobre él `constant-folding`. (En `-O3`, aquí se ejecutan también las pasadas de bucle: [capítulo 13](13-inlining-and-loops.es.md)).
3. **La ronda de limpieza.** Otra vez las pasadas de mirilla, sin `peephole-forwarding`, y `omit-frame-pointers`, repetidas hasta que nada cambia. `-v` la muestra como `Cleanup Pass applied N follow-up optimizations`.

Así que el grafo lo construye una sola pasada. Las demás necesitan menos: `cse` trabaja dentro de un bloque; `dce` mira qué nombres de función aparecen y dónde; `omit-frame-pointers` lee una función de arriba abajo. Y la pregunta de vida del capítulo 10 (¿se vuelve a leer este registro?) se responde siguiendo saltos y llamadas cuando hace falta, en todos los niveles a partir de `-O1`.

## Bloques básicos y el grafo

Un **bloque básico** es un tramo de instrucciones que siempre se ejecuta entero, de la primera a la última. El control solo puede entrar por arriba y solo puede salir por abajo. Así que un bloque empieza en una etiqueta (algo puede saltar ahí) y termina después de un salto, un `ret` o un `call`. Un **grafo de flujo de control** tiene un nodo por bloque y una flecha desde cada bloque a cada bloque que se puede ejecutar a continuación: el siguiente bloque del archivo (por caída, *fall through*), el destino de un salto, o ambos, en el caso de un `jt` o un `jf`.

Esta es `calculation` del [capítulo 9](09-reading-the-output.es.md#el-ejemplo), tal como la escribió v32cc, dibujada por v32opt:

![El grafo de flujo de control de calculation: seis bloques, la prueba del bucle con dos salidas y una flecha de vuelta desde el último bloque del bucle hasta la prueba](images/ch11-calculation-cfg.png)

Cómo leerlo:

- **El bloque 29** es la entrada de la función: el marco, e `i = 0`.
- **El bloque 30** es la prueba del bucle, `i < 3000`. Termina con `jf`, así que tiene dos flechas: al bloque 34 cuando la prueba falla (el salto) y al bloque 31 cuando se cumple (por caída).
- **El bloque 31** termina en el `call`. El control sale de la función ahí y vuelve a la instrucción siguiente, así que la flecha va al **bloque 32**, no dentro de `mix`. El grafo no muestra la llamada en sí; una pasada a la que le importan las llamadas las mira por separado.
- **El bloque 33** es `i++`, y su `jmp` es la flecha de vuelta a la prueba: la **arista de retroceso** (*back edge*) que hace de esto un bucle.
- **El bloque 34** tiene dos etiquetas, el final del bucle y el retorno de la función, porque no hay nada entre ellas.

v32opt escribe las etiquetas locales de v32cc (`.for_9_start`) con el ámbito de su función (`.__sc9__for_9_start`), para que dos funciones puedan tener cada una un `.for_9_start` en el grafo.

Con el grafo, una pregunta como «¿qué hay en `R2` cuando empieza el bloque 30?» tiene respuesta: lo que haya dejado ahí cada bloque con una flecha hacia el 30. Esa es la pregunta que las mirillas no podían hacerse, y la recarga de `[BP-1]` al principio del bloque 30 es un buen ejemplo. El valor se guardó al final de los dos bloques que llevan ahí (29 y 33), pero una mirilla solo ve la etiqueta.

## `--dot`: dibujar el grafo

`--dot FILE` escribe el grafo de la **salida** de v32opt en el formato de Graphviz. Con `-O0`, es la entrada sin cambios. El archivo contiene todos los bloques del programa, demasiado para leerlo salvo en un archivo pequeño, así que [`examples/ch11-wholefn/fngraph.sh`](examples/ch11-wholefn/fngraph.sh) se queda con una sola función:

```sh
v32cc -S work.c -o work.asm                       # el work.c del capítulo 9, sin -O1
sh fngraph.sh work.asm calculation                # escribe calculation.dot (y .svg, con Graphviz)
sh fngraph.sh work.asm calculation -O2            # la misma función después de -O2
dot -Tpng calculation.dot -o calculation.png      # la imagen de arriba
```

La segunda orden dibuja los mismos seis bloques: en `-O2`, esta `calculation` no cambia en absoluto, por el `call` del bucle. Compilada con `-O1`, sí cambia: v32cc dice entonces qué registros deja intactos `mix`, y `-O2` mantiene `i` en uno de ellos a través de la llamada ([capítulo 9](09-reading-the-output.es.md#comparar-dos-niveles-con-diff)). El capítulo 12 explica qué detiene una llamada y qué pasa a través de ella.

## El archivo de laboratorio

[`examples/ch11-wholefn/wholefn.asm`](examples/ch11-wholefn/wholefn.asm) tiene una pequeña función para cada una de las cuatro pasadas, escrita como v32cc nombra las cosas (`__function_NAME`), porque `dce` y `omit-frame-pointers` buscan esa forma. Como en el capítulo 10, ejecuta una pasada cada vez con `onepass.sh`, que acepta cualquier opción de v32opt en su primer argumento:

```sh
cd examples/ch11-wholefn
sh ../ch10-peephole/onepass.sh "-O0 -fcse" wholefn.asm
```

Dos de las pasadas, `constant-folding` y `dce`, no marcan su trabajo en la salida de `-d` ([capítulo 9](09-reading-the-output.es.md#lo-que--d-no-muestra)). Para ellas, compara la entrada con la salida:

```sh
v32opt wholefn.asm -O0 -fconstant-folding -o out.asm && diff wholefn.asm out.asm
```

## `cse`: el mismo cálculo dos veces

La **eliminación de subexpresiones comunes** encuentra un cálculo que se hace dos veces sobre los mismos valores y le da al segundo el resultado del primero:

```
__function_cse:         ; global_a * 42 en R1, y otra vez en R3
  mov R1, [global_a]
  imul R1, 42
  mov R3, [global_a]
; [DEBUG cse] imul R3, 42
    MOV R3, R1
  iadd R1, R3
  mov R0, R1
  ret
```

`R3` empieza igual que `R1` (`[global_a]`) y se le aplica la misma operación (`imul` por 42), así que termina igual. `mov R3, R1` sustituye al `imul`. Eso ahorra una palabra (el 42), pero no tiempo: una instrucción sigue siendo una instrucción. La pasada deja el resto a las de mirilla. Con `-O1` activado también, el ya inútil `mov R3, [global_a]` y la copia desaparecen los dos:

```
__function_cse:         ; global_a * 42 en R1, y otra vez en R3
  mov R1, [global_a]
  imul R1, 42
; [DEBUG peephole-dead-stores] mov R3, [global_a]
; [DEBUG cse] imul R3, 42
; [DEBUG peephole-copies] MOV R3, R1
; [DEBUG peephole-copies] iadd R1, R3
    iadd R1, R1
  mov R0, R1
  ret
```

Siete instrucciones y cuatro inmediatos se convirtieron en cinco y dos (`sh ../ch10-peephole/onepass.sh "-O1 -fcse" wholefn.asm`).

`cse` trabaja dentro de **un bloque**. La siguiente función del archivo de laboratorio, `__function_cse_label`, es el mismo código con una etiqueta entre los dos cálculos, y ninguna pasada la toca. También se rinde ante un `call`, y cuando algo en medio escribe uno de los registros implicados.

Un caso real, del Pong de C++ del capítulo 8 compilado con el compilador oficial. Su destructor de `Game` llama a `current->leave()`, un método virtual: el puntero al objeto `current` está en el desplazamiento 30 de `Game`. El compilador oficial calcula `this + 30` tres veces:

```
  mov R1, [BP+2]                          ; if (this->current != NULL)
  iadd R1, 30
  mov R0, [R1]
  ine R0, -1
  jf R0, __if_4980_end
  mov R4, [BP+2]                          ; el método, desde la tabla de current
  iadd R4, 30
  mov R3, [R4]
  mov R2, [R3]
  iadd R2, 2
  mov R1, [R2]
; [DEBUG peephole-dead-regs] mov R3, [BP+2]   ; current, como argumento
; [DEBUG cse] iadd R3, 30
    MOV R3, R4
; [DEBUG peephole-copies] mov R2, [R3]
    mov R2, [R4]
  mov [SP], R2
  call R1
```

(Los comentarios son añadidos. Esto es `-O2` con las pasadas de promoción desactivadas, que es como se generó cada ejemplo real de este capítulo: `-fno-promote-regs -fno-promote-leaf -fno-promote-loops`). El tercer `this + 30` toma el resultado del segundo. El primero está en un bloque anterior, que termina con el `jf`, así que no se usa. `MOV R3, R4` sobrevive, y la razón es la última línea. `call R1` llama a una función cuya dirección está en un registro. La pregunta de vida no puede seguirla hasta allí, así que `R3` cuenta como leído y la copia se queda. El Pong de C++ tenía cinco casos así, el Pong de Lua tres y el Pong de C (v32cc) ninguno.

## `constant-folding`: un registro conocido en todos los caminos

Esta es la pasada que usa el grafo. Calcula, para cada bloque, qué registros contienen una constante conocida cuando el bloque empieza. Un registro solo es conocido si todos los bloques con una flecha hacia este lo dejan con el mismo valor. Una copia de un registro conocido se convierte entonces en una carga de la constante:

```
__function_fold:        ; R2 vale 3 en los dos caminos que llegan a _skip
  mov R2, 3
  jf R0, __function_fold_skip
  mov R0, 0             ; el otro camino no cambia R2
__function_fold_skip:
  mov R1, R2            ; R2 vale 3 en los dos caminos que llegan a este bloque
  imul R0, R1
  ret
```

`v32opt wholefn.asm -O0 -fconstant-folding` cambia una línea:

```
<   mov R1, R2            ; R2 vale 3 en los dos caminos que llegan a este bloque
---
>     MOV R1, 3
```

La siguiente función tiene el mismo código, salvo que su segundo bloque es además una función a la que llama main: `__function_fold_entry_call`. Un llamador puede llegar ahí con cualquier cosa en `R2`, así que la pasada no la toca. El grafo solo tiene flechas para los saltos y las caídas. Un bloque al que también se puede llegar de otra forma empieza con todos los registros desconocidos, digan lo que digan sus flechas. Eso incluye la entrada de una función (el destino de un `call`), una etiqueta cuya dirección se toma (`mov R0, label`, o una directiva `pointer`), el primer bloque del programa y un bloque al que no llega ninguna flecha.

Fíjate en lo que el plegado hizo con el tamaño: `mov R1, R2` ocupaba una palabra, y `MOV R1, 3` ocupa dos. Por sí solo, el plegado de constantes hace un programa **más grande**. Solo compensa cuando una pasada posterior puede usar la constante. En este archivo de laboratorio, con `-O1` activado también, ni siquiera tiene la oportunidad: `peephole-copies` ya ha hecho que `imul` lea `R2` directamente, y no queda ninguna copia que plegar. Los programas reales muestran lo mismo. El plegado de constantes no cambió nada en el Pong de C ni en el Pong de C++. En el Pong de Lua hizo dos cambios (`MOV BP, SP` → `MOV BP, 4194303` después de `MOV SP, 0x003FFFFF`, y otro parecido), y el cartucho creció dos palabras.

La pasada existe para `-O3`. Un bucle cuyo contador empieza con una copia de un registro conocido (`mov R4, R2` / … / `ilt R4, 16`) no se puede desenrollar; el mismo bucle empezando con `mov R4, 0` sí. Por eso se ejecuta justo antes de las pasadas de bucle ([capítulo 13](13-inlining-and-loops.es.md)).

## `dce`: funciones a las que nadie llama

La **eliminación de código muerto** quita las funciones a las que el programa nunca llama. Empieza por las **raíces**, el código que se ejecuta pase lo que pase:

- el código anterior a la primera función (el código de arranque);
- `__function_main` (o `main`, `_start`, `start`, `__start`);
- los inicializadores globales (`__init_globals`, `__function_init`, el código global de v32lua);
- las etiquetas que contienen `ISR` o `interrupt`;
- las etiquetas de datos;
- toda función nombrada en una directiva `pointer`.

Después sigue cada nombre que usa el código al que ha llegado: un `call __function_x`, y también un `mov R0, __function_x` que toma la dirección de una función para llamarla más tarde. Una función (una etiqueta de la forma `__function_NAME`) a la que nunca se llega se elimina. En el archivo de laboratorio:

```
<   __function_unused:      ; nadie la llama y nadie toma su dirección
<     mov R0, 7
<     ret
<
```

A `__function_callback` tampoco se la llama nunca por su nombre, pero main toma su dirección (`mov R0, __function_callback`), así que se queda.

En el Pong de C++, `dce` eliminó 23 funciones. Algunas son métodos de C++ que la biblioteca de Pong define y que Pong nunca usa (`SpriteSheet::define`, `SpriteSheet::defineCentered`, `Vec2::length`). El resto son funciones del SDK que llegaron con sus cabeceras y a las que nada llama: `memcpy`, `memset`, `strcat`, `sqrt`, `srand`, `print_at`, `islower`, `isupper` y otras. El compilador oficial compila todas las funciones que recibe. La salida de v32cc para el Pong de C no contiene ninguna función sin usar, así que `dce` no encontró nada que eliminar ahí.

`dce` también elimina las **etiquetas** a las que ya no salta nada, y eso tiene un efecto propio. En el Pong de Lua eliminó 26 etiquetas, todas las `__NAME_skip` que v32lua pone después de cada función: una vez que `peephole-jmp-chain` ha mandado los saltos a otra parte, ya no tienen usuarios. Menos etiquetas significa bloques más largos. Sin ellas, `peephole-copies` encontró 157 copias que eliminar en lugar de 147 (`-O1` frente a `-O1 -fdce`).

## `omit-frame-pointers`: marcos que nadie usa

Una función al estilo del compilador oficial empieza preparando un **marco** (*frame*): `push BP` / `mov BP, SP` al entrar, y `mov SP, BP` / `pop BP` antes de `ret`. `BP` apunta entonces a los argumentos de la función (`[BP+2]`, `[BP+3]`, …) y a sus variables locales (`[BP-1]`, …). Una función que nunca usa `BP` no necesita el marco:

```
__function_frame:       ; prepara un marco y nunca lo usa
; [DEBUG omit-frame-pointers] push BP
; [DEBUG omit-frame-pointers] mov BP, SP
  in R0, RNG_CurrentValue
; [DEBUG omit-frame-pointers] mov SP, BP
; [DEBUG omit-frame-pointers] pop BP
  ret
```

Son cuatro instrucciones menos en cada llamada, y por tanto cuatro ciclos. La siguiente función, `__function_frame_used`, lee su argumento como `[BP+2]` y conserva su marco. El SDK tiene de los dos tipos, uno al lado del otro, en cada cartucho del Pong de C++:

```
__function_rand:                          __function_select_texture:
; [DEBUG omit-frame-pointers] push BP       push BP
; [DEBUG omit-frame-pointers] mov BP, SP    mov BP, SP
  in R0, RNG_CurrentValue                   mov R0, [BP+2]
__function_rand_return:                     out GPU_SelectedTexture, R0
; [DEBUG omit-frame-pointers] mov SP, BP  __function_select_texture_return:
; [DEBUG omit-frame-pointers] pop BP        mov SP, BP
  ret                                       pop BP
                                            ret
```

`rand()` solo lee un puerto. `select_texture(id)` lee su argumento a través de `BP`. (`-t` cuenta cuatro por función: `omit-frame-pointers:72` en el Pong de C++ y en el Pong de C son dieciocho funciones en cada uno).

La pasada es estricta con la forma. La función debe empezar y terminar exactamente así, sin saltos calculados ni saltos fuera de la función, y nada puede tomar la dirección de `BP` o de `SP` ni cambiar `SP` salvo `push`, `pop` y sumar o restar un número. Si no, no la toca.

Antes de buscar `BP`, la pasada también **encoge los marcos**. Elimina un `isub SP, N` que reserva espacio para variables locales cuando ya no queda ninguna local en memoria, y el `push`/`pop` de un registro que nada usa. En código compilado, las variables locales solo salen de la memoria cuando las pasadas de promoción las han movido a registros. Así que esta mitad de la pasada hace su trabajo después de las pasadas del capítulo 12, y es ese capítulo el que lo muestra.

## En programas reales

`-O2` con las pasadas de promoción desactivadas, entre `-O1` y el `-O2` completo, medido con `levels.sh` ([capítulo 5](05-choosing-a-level.es.md)) y las entradas de los capítulos 5 y 8:

| Juego | `-O1` | `-O2`, sin promoción | `-O2` |
|---|---|---|---|
| Pong de C++, `compile` oficial | 25268 bytes, 3581 / 4165 | 21968, 3459 / 4043 | 21740, 3459 / 4043 |
| Pong de C, v32cc `-O1` | 18320 bytes, 2499 / 5322 | 18032, 2398 / 5214 | 17852, 2373 / 5074 |
| Pong de Lua, v32lua | 66400 bytes, 4141 / 5135 | 66208, 4124 / 5113 | 66168, 4064 / 5053 |

(Ciclos por fotograma, media / máximo. Pong de C++: `A@10-12,Down@20-40`, fotogramas 261 a 2000. Pong de C: la demo, `Up@50-50,Start@60-60`, fotogramas 261 a 10655. Pong de Lua: `Start@20-21`, fotogramas 261 a 2025, y la compilación sin promoción también llevaba `-fno-lua-loop-var`. Todas las compilaciones dieron la firma de su juego).

Las cuatro pasadas de este capítulo, por juego:

| Juego | `cse` | `constant-folding` | `dce` | `omit-frame-pointers` |
|---|---|---|---|---|
| Pong de C++ | 5 | | 23 (funciones) | 72 (18 funciones) |
| Pong de C | | | | 72 (18 funciones) |
| Pong de Lua | 3 | 2 | 26 (etiquetas) | 25 |

Lo que dicen los números:

- **El tamaño** viene sobre todo de `dce`, cuando hay código muerto que eliminar. El Pong de C++ con el compilador oficial perdió 3300 bytes entre `-O1` y `-O2` sin promoción, y solo `-O1 -fdce` explica 2952 de ellos (738 palabras): sobre todo funciones del SDK sin usar. `omit-frame-pointers` por sí sola ahorra 304.
- **El tiempo** viene de `omit-frame-pointers`: cuatro ciclos menos en cada llamada a una función pequeña. La media del Pong de C bajó 101 ciclos por fotograma (un 4 %), y esa pasada es la única de las cuatro que hizo algo ahí.
- **Las pasadas de promoción** aportan poco en `-O2`: 228 bytes y ningún ciclo en el Pong de C++, 180 bytes y 25 ciclos (un 1 %) en el Pong de C. El Pong de Lua es la excepción, con 60 ciclos gracias a `lua-loop-var` y la promoción. Sin embargo, la memoria es donde el código compilado gasta la mayoría de sus instrucciones: cada `[BP-1]` de `calculation` es una carga o un guardado que un registro no necesitaría. El [capítulo 12](12-registers-instead-of-memory.es.md) trata de por qué las pasadas de promoción tan a menudo no pueden actuar, y de qué se lo permite.

## Resumen

- `-O2` se ejecuta en tres fases: las rondas (con `cse`, `dce`, `omit-frame-pointers` y las pasadas de promoción), el grafo (`constant-folding` y, en `-O3`, las pasadas de bucle) y una ronda de limpieza.
- Un **bloque básico** es un tramo seguido en el que se entra por arriba y se sale por abajo; el **grafo de flujo de control** conecta los bloques por saltos y caídas; un `call` termina un bloque, pero no tiene flecha hacia la función llamada.
- `--dot FILE` escribe el grafo de la salida; `fngraph.sh` se queda con una función.
- **`cse`**: la misma operación sobre los mismos valores, dos veces en un bloque; ahorra el inmediato, y las mirillas eliminan el resto.
- **`constant-folding`**: el valor de un registro conocido en todos los caminos que llegan a un bloque; por sí solo agranda el código, y está ahí para dar a las pasadas de bucle de `-O3` comienzos constantes.
- **`dce`**: funciones inalcanzables desde las raíces (cuentan las llamadas y las direcciones tomadas), y etiquetas sin usuarios.
- **`omit-frame-pointers`**: cuatro instrucciones por llamada a una función que nunca usa `BP`; y marcos encogidos una vez que las variables locales han salido de la memoria.

| Quieres | Haz |
|---|---|
| el grafo de una función | `sh fngraph.sh IN.asm NAME [OPTIONS]`, y después `dot -Tpng NAME.dot -o NAME.png` |
| el grafo de todo el programa | `v32opt IN.asm -O0 --dot all.dot -o /dev/null` |
| `-O2` sin promoción | `-O2 -fno-promote-regs -fno-promote-leaf -fno-promote-loops` |
| lo que hizo `constant-folding` o `dce` | un `diff` de la salida con y sin la pasada (`-fno-constant-folding`, `-fno-dce`) |
| las fases y la ronda de limpieza | `v32opt IN.asm -O2 -v -o /dev/null` |

Anterior: [Las pasadas de mirilla](10-the-peephole-passes.es.md) · Arriba: [Índice](README.es.md) · Siguiente: [Registros en lugar de memoria](12-registers-instead-of-memory.es.md)
