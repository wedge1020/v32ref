[English](12-tutorial-snake.md) | **Español** | [Français](12-tutorial-snake.fr.md)

# 12. Tutorial: Snake

Snake es el ejercicio clásico de *lógica de cuadrícula*: todo ocurre en una cuadrícula de celdas, el mundo avanza en pasos discretos y la estructura de datos interesante es la propia serpiente, una cola que crece por un extremo y se encoge por el otro. En este capítulo lo construyes en ocho pasos: una pequeña hoja de sprites, un **búfer circular** (*ring buffer*) en RAM para el cuerpo, un segundo array que responde "¿está ocupada esta celda?" con una sola lectura, un reloj de paso fijo, giros con búfer, comida colocada con el generador de números aleatorios del hardware, una máquina de estados título / juego / fin de partida, una puntuación que hace el juego más rápido y un récord que sobrevive a un apagado en la **tarjeta de memoria**.

Necesitas los capítulos anteriores, sobre todo [4. Lo esencial del ensamblador](04-assembly-essentials.es.md) (registros, `[reg+offset]`, `jt`/`jf`, `call`/`ret`), [6. El preprocesador y las macros](06-preprocessor-and-macros.es.md) (usamos `%define`, `%assign`, `%eval`, `%macro` y `%rep`), [7. Bucle de juego y temporización](07-game-loop-and-timing.es.md) (el modelo de fotogramas, las tablas de saltos, el RNG) y [8. Gráficos](08-graphics.es.md) (texturas y regiones). El juego terminado es [`examples/snake/snake.asm`](examples/snake/snake.asm); todos los programas intermedios del capítulo están en [`examples/snake/steps/`](examples/snake/steps/) y se compilan y ejecutan.

Este es un Snake escrito *para* ensamblador, no traducido de [la versión de Lua](../v32lua/11-tutorial-snake.es.md). Dos cosas salen de otra manera, y las dos son un placer: no hay montón (heap) ni recolector de basura en los que pensar (cada variable tiene una dirección fija, así que no hay nada que reservar ni que perder), y el texto en pantalla se dibuja directamente a partir de cadenas en ROM y de números, sin construir cadenas.

> [!NOTE]
> Todo lo que sigue se ensambló con v32as `20270101-release` y se ejecutó en [v32sim](https://github.com/wedge1020/v32sim) con entrada guionizada y capturas de pantalla.

## Contenido

- [Diseño: la cuadrícula, el anillo y el reloj](#diseño-la-cuadrícula-el-anillo-y-el-reloj)
- [Paso 1: una hoja de sprites y sus regiones](#paso-1-una-hoja-de-sprites-y-sus-regiones)
- [Paso 2: la serpiente como búfer circular](#paso-2-la-serpiente-como-búfer-circular)
- [Paso 3: moverse con un paso fijo](#paso-3-moverse-con-un-paso-fijo)
- [Paso 4: dirección, con un búfer de giros](#paso-4-dirección-con-un-búfer-de-giros)
- [Paso 5: comida, crecimiento y colisiones](#paso-5-comida-crecimiento-y-colisiones)
- [Paso 6: estados y fin de partida](#paso-6-estados-y-fin-de-partida)
- [Paso 7: puntuación, velocidad y el HUD](#paso-7-puntuación-velocidad-y-el-hud)
- [Paso 8: un récord en la tarjeta de memoria](#paso-8-un-récord-en-la-tarjeta-de-memoria)
- [Compílalo y pruébalo](#compílalo-y-pruébalo)
- [Ideas para ampliarlo](#ideas-para-ampliarlo)

![Snake en juego: una serpiente de diez celdas, una manzana y la puntuación en la franja superior](images/snake-play.png)

## Diseño: la cuadrícula, el anillo y el reloj

**La cuadrícula.** La pantalla mide 640 por 360 píxeles. Con celdas de 20 píxeles son 32 columnas, y 17 filas bajo una franja de 20 píxeles en la parte superior para la puntuación (la fuente de la BIOS mide 20 píxeles de alto, consulta [8. Gráficos](08-graphics.es.md#texto)). Una posición es un par de enteros pequeños `(x, y)` con `x` en 0..31 e `y` en 0..16; solo se convierte en píxeles al dibujarla: `x * 20`, `20 + y * 20`. La cuadrícula tiene `32 * 17 = 544` celdas, cantidad que llamamos `CAP`.

**El anillo.** La serpiente es una lista de celdas de la cola a la cabeza. Cada movimiento añade una celda en la cabeza y, salvo que la serpiente acabe de comer, quita una en la cola: una *cola* (FIFO). La implementación obvia con un array tiene un coste: quitar del principio significa desplazar todos los demás elementos. Un **búfer circular** evita mover nada. Mantén un array de tamaño fijo, un índice para la cabeza y otro para la cola, y deja que ambos índices den la vuelta al llegar al final del array:

```text
  slot:   0   1   2   3   4   5   6   7        CAP = 8 en este dibujo (544 en el juego)
        +---+---+---+---+---+---+---+---+
        | . | T | o | o | H | . | . | . |      T = cola, H = cabeza, o = cuerpo
        +---+---+---+---+---+---+---+---+
              ^               ^
            tail=1          head=4

  posición siguiente a i:   (i + 1) mod CAP   (7 -> 0: el anillo da la vuelta)
```

Mover la serpiente una celda es "escribir la nueva posición en la casilla siguiente a la cabeza, avanzar el índice de la cabeza, avanzar el índice de la cola". No se copia nada. El array tiene el tamaño del peor caso, una serpiente que llena todo el tablero.

Vircon32 no tiene direccionamiento módulo específico, pero tiene `imod`, y la pareja `iadd R, 1` / `imod R, CAP` es todo el truco. (Un tamaño potencia de dos te permitiría usar `and R, mask` en su lugar, como hace la tabla de senos del [capítulo 14](14-data-tilemaps-and-saves.es.md#tablas-generadas); 544 no lo es, y de todos modos `imod` cuesta el mismo ciclo único).

**La cuadrícula de ocupación.** El juego pregunta constantemente "¿esta celda es parte de la serpiente?": para morir cuando te muerdes a ti mismo y para colocar la comida en una celda vacía. Buscar una celda en el anillo llevaría hasta 544 comparaciones. En su lugar, mantén un tercer array, `OCC`, con una palabra por celda de la cuadrícula, a 1 donde está la serpiente. Cada movimiento cambia como mucho dos entradas (la celda en la que entra la cabeza y la celda que deja la cola), así que el array siempre refleja la serpiente, y "¿está ocupada (x, y)?" es una lectura en `OCC + y * 32 + x`.

**Direccionamiento por palabras.** Cada dirección es una dirección de palabra ([asmref](../asmref.es.md#mapa-de-memoria-de-vircon32)): el elemento `i` de un array que empieza en `BASE` está en `BASE + i`, no en `BASE + 4 * i`. `mov R1, [R0 + BASE]` lo lee, con `BASE` un número sin más (una dirección de RAM que definimos con `%define`); esa forma no admite una *etiqueta* como desplazamiento, y por eso las tablas en ROM (`_dx`, `_dy`, la tabla de saltos) se leen con una pequeña macro que primero construye la dirección.

**El reloj.** El juego se ejecuta 60 veces por segundo, pero la serpiente debería moverse de 6 a 15 celdas por segundo. Así que el juego cuenta fotogramas y solo ejecuta el movimiento cada N fotogramas (un *paso fijo*). La entrada se sigue leyendo en cada fotograma, y el dibujo se hace en cada fotograma.

```mermaid
flowchart LR
    A["inicio del fotograma (wait regresa)"] --> B["leer la cruceta: cada fotograma"]
    B --> C{"¿el temporizador de paso llegó a N?"}
    C -- "no" --> E["dibujar"]
    C -- "sí" --> D["mover la serpiente: cada N fotogramas"]
    D --> E
    E --> F["wait"]
    F --> A
```

**Las variables.** Todo el estado del juego vive en RAM en direcciones fijas, cerca de 0 (la pila está en la parte alta de la RAM, así que están a salvo). Primero van los escalares y luego los tres arrays, cuyas direcciones se calculan con `%assign` para que cada array vaya a continuación del anterior:

| Nombre | Dirección | Significado |
|---|---|---|
| `V_HEAD`, `V_TAIL` | `0x00`, `0x01` | índices en el anillo de la cabeza y la cola |
| `V_LEN` | `0x02` | celdas que ocupa la serpiente |
| `V_DIR` | `0x03` | rumbo: 0 derecha, 1 abajo, 2 izquierda, 3 arriba |
| `V_STEP_TIMER` | `0x04` | fotogramas desde el último movimiento |
| `V_TURN_N`, `V_TURN_Q` | `0x05`, `0x06..0x07` | el búfer de giros: cuántos y cuáles |
| `V_FOOD_X`, `V_FOOD_Y` | `0x08`, `0x09` | dónde está la comida |
| `V_STATE` | `0x0A` | título, juego o fin de partida |
| `V_STEP_FRAMES` | `0x0B` | fotogramas entre movimientos en este momento |
| `V_EATEN`, `V_SCORE`, `V_BEST`, `V_NEW_BEST`, `V_WON` | `0x0C..0x10` | contabilidad de la puntuación |
| `BODY_X`, `BODY_Y`, `OCC` | `0x20`, y luego 544 palabras cada uno | el anillo (x e y) y la cuadrícula de ocupación |

Todo el juego usa 1.664 palabras de RAM (de 4 millones) y 990 palabras de ROM para el programa (más la hoja de sprites de 140 x 20).

## Paso 1: una hoja de sprites y sus regiones

Pong podía dibujar con rectángulos. Snake usa imágenes. Un cartucho admite hasta 256 texturas; la GPU dibuja **regiones** recortadas de la textura seleccionada (consulta [8. Gráficos](08-graphics.es.md#regiones-y-puntos-de-anclaje)). Nuestra hoja son siete tiles de 20 píxeles en fila, 140 por 20 píxeles: un segmento de cuerpo, una manzana, cuatro cabezas mirando a la derecha, abajo, izquierda y arriba, y una cabeza con los ojos tachados. Los tiles van en ese orden a propósito: el tile de cabeza para la dirección `d` es `TILE_HEAD + d`.

La hoja la genera [`make_assets.py`](examples/snake/make_assets.py) (Python 3, solo la biblioteca estándar: rasteriza los tiles por sí mismo y escribe el PNG con `zlib` y `struct`), y el PNG está incluido en el repositorio, así que solo necesitas ejecutarlo para cambiar los gráficos.

`%texture TEX_SHEET "assets/snake.png"` al principio del código fuente añade el PNG al cartucho y hace de `TEX_SHEET` el número de la textura ([5. El proceso de compilación](05-build-pipeline.es.md#las-directivas-de-cartucho)). Las regiones no forman parte del PNG: el programa las define con puertos de la GPU y, como los tiles forman una fila regular, lo hace un bucle. Este es el programa completo del paso 1, [`steps/step1.asm`](examples/snake/steps/step1.asm), que muestra todos los tiles:

```asm
; step1.asm: una hoja de sprites y sus regiones (capítulo 12, paso 1)
%include "../../lib/hw.inc"
%title   "Snake step 1"
%version 1.0
%texture TEX_SHEET "../assets/snake.png"

%define CELL        20              ; una celda de la cuadrícula mide 20 x 20 píxeles
%define NUM_TILES   7               ; la hoja son 7 tiles en fila

_main:
    call  _define_regions
_frame:
    CLEAR 0xFF281818
    SELECT_TEXTURE TEX_SHEET        ; la hoja, no la fuente de la BIOS
    mov   R1, 0                     ; R1 = número de tile
_show_tiles:
    out   GPU_SelectedRegion, R1    ; número de región = número de tile
    mov   R2, R1
    imul  R2, 30
    iadd  R2, 40                    ; x = 40 + tile * 30
    DRAW  R2, 100
    iadd  R1, 1
    mov   R2, R1
    ilt   R2, NUM_TILES             ; ¿quedan tiles por mostrar?
    jt    R2, _show_tiles
    wait
    jmp   _frame

; ---------------------------------------------------------------------------
; _define_regions: una región de la GPU por cada tile de la hoja; región i = tile i
; entradas: ninguna   salidas: ninguna   modifica: R0 (selecciona la textura de la hoja)
; ---------------------------------------------------------------------------
_define_regions:
    push  R1
    push  R2
    SELECT_TEXTURE TEX_SHEET
    mov   R1, 0                     ; R1 = número de región (y de tile)
_define_next:
    out   GPU_SelectedRegion, R1
    mov   R2, R1
    imul  R2, CELL                  ; R2 = borde izquierdo del tile
    out   GPU_RegionMinX, R2
    out   GPU_RegionHotspotX, R2    ; punto de anclaje = esquina superior izquierda (tras min)
    iadd  R2, %eval(CELL - 1)       ; R2 = borde derecho (incluido)
    out   GPU_RegionMaxX, R2
    out   GPU_RegionMinY, 0
    out   GPU_RegionHotspotY, 0
    out   GPU_RegionMaxY, %eval(CELL - 1)
    iadd  R1, 1
    mov   R2, R1
    ilt   R2, NUM_TILES
    jt    R2, _define_next
    pop   R2
    pop   R1
    ret
```

* `_define_regions` selecciona la textura y luego, para cada número de tile `R1`, selecciona la región `R1` y escribe sus esquinas (`GPU_RegionMinX` .. `GPU_RegionMaxY`, incluidas, en píxeles de la textura) y su **punto de anclaje** (hotspot), el punto de la región que cae sobre la posición de dibujo. El punto de anclaje es la esquina superior izquierda del tile, así que dibujar en `(x, y)` pone la esquina superior izquierda del tile en `(x, y)`.
* Número de región = número de tile. Eso mantiene sencillo el resto del programa: `out GPU_SelectedRegion, R0` con `R0` conteniendo un número de tile.
* `%eval(CELL - 1)` hace falta porque el ensamblador no tiene expresiones: `iadd R2, CELL - 1` sería un error de sintaxis ([6. El preprocesador](06-preprocessor-and-macros.es.md#definiciones-y-expresiones)).
* La textura debe volver a seleccionarse al dibujar: las rutinas de texto de `examples/lib/text.asm` seleccionan la textura de la fuente de la BIOS, así que cada rutina del juego que dibuja sprites empieza con `SELECT_TEXTURE TEX_SHEET`.

**Ahora deberías ver** siete tiles en fila sobre un fondo oscuro.

## Paso 2: la serpiente como búfer circular

Ahora el modelo de datos, [`steps/step2.asm`](examples/snake/steps/step2.asm). Primero van las constantes y las variables:

```asm
; Constantes
; ---------------------------------------------------------------------------
%define CELL        20              ; una celda de la cuadrícula mide 20 x 20 píxeles
%define GRID_W      32              ; 32 columnas ...
%define GRID_H      17              ; ... y 17 filas bajo una franja de HUD de 20 píxeles
%define FIELD_Y     20              ; y en pantalla del borde superior de la cuadrícula
%assign CAP         GRID_W * GRID_H ; el máximo de celdas que la serpiente podría llenar: 544

%define DIR_RIGHT   0               ; las direcciones van en sentido horario desde "derecha"
%define DIR_DOWN    1
%define DIR_LEFT    2
%define DIR_UP      3

%define TILE_BODY   0               ; la hoja de sprites: número de región = número de tile
%define TILE_FOOD   1
%define TILE_HEAD   2               ; 2..5: derecha, abajo, izquierda, arriba
%define TILE_DEAD   6
%define NUM_TILES   7

; ---------------------------------------------------------------------------
; Variables en RAM (una palabra cada una, direcciones desde 0)
; ---------------------------------------------------------------------------
%define V_HEAD      0x00            ; índice en el anillo de la cabeza
%define V_TAIL      0x01            ; índice en el anillo de la cola
%define V_LEN       0x02            ; número de celdas que ocupa la serpiente
%define V_DIR       0x03            ; rumbo, DIR_*
%assign BODY_X      0x20            ; búfer circular: x de cada celda del cuerpo   (CAP palabras)
%assign BODY_Y      BODY_X + CAP    ; búfer circular: y de cada celda del cuerpo   (CAP palabras)
```

Las direcciones van **en sentido horario desde la derecha**, de 0 a 3. Ese orden hace que el tile de la cabeza sea `TILE_HEAD + dir`, y que la opuesta de `d` sea `(d + 2) mod 4`.

`CAP` se define con `%assign` en lugar de `%define`: `%define` es texto que se sustituye más tarde, `%assign` calcula el número en ese momento, y `BODY_Y = BODY_X + CAP` necesita un número de verdad para convertirse en la dirección del siguiente array ([6. El preprocesador](06-preprocessor-and-macros.es.md#definiciones-y-expresiones)).

La serpiente empieza como tres celdas en mitad del campo. La RAM vale cero al arrancar, así que solo se escriben las palabras que importan:

```asm
; ---------------------------------------------------------------------------
; _new_game: una serpiente de 3 celdas en mitad del campo, mirando a la derecha
; entradas: ninguna   salidas: ninguna   modifica: nada
; ---------------------------------------------------------------------------
_new_game:
    push  R0
    push  R1
    mov   R0, 0                     ; R0 = número de casilla, de 0 (cola) a 2 (cabeza)
.cell:
    mov   R1, R0
    iadd  R1, 9
    mov   [R0 + BODY_X], R1         ; x = 9, 10, 11 ...
    mov   R1, 8
    mov   [R0 + BODY_Y], R1         ; ... todas en la fila 8
    iadd  R0, 1
    mov   R1, R0
    ilt   R1, 3
    jt    R1, .cell
    mov   R0, 0
    mov   [V_TAIL], R0
    mov   [V_DIR], R0               ; DIR_RIGHT
    mov   R0, 2
    mov   [V_HEAD], R0
    mov   R0, 3
    mov   [V_LEN], R0
    pop   R1
    pop   R0
    ret
```

El bucle escribe las casillas 0, 1 y 2 de ambos arrays; la casilla 0 es la cola y la 2 la cabeza, así que `V_TAIL = 0`, `V_HEAD = 2`.

El dibujo recorre el anillo desde la cola, y dibuja la cabeza por separado para que tenga su propia imagen:

```asm
; ---------------------------------------------------------------------------
; _draw_tile: dibuja el tile R0 en la celda (R1, R2) de la cuadrícula
; entradas: R0 = número de tile (región), R1 = x, R2 = y en celdas   salidas: ninguna
; modifica: nada (la textura de la hoja debe estar seleccionada)
; ---------------------------------------------------------------------------
_draw_tile:
    push  R1
    push  R2
    imul  R1, CELL                  ; celda -> píxeles
    imul  R2, CELL
    iadd  R2, FIELD_Y
    out   GPU_SelectedRegion, R0
    DRAW  R1, R2
    pop   R2
    pop   R1
    ret

; ---------------------------------------------------------------------------
; _draw_snake: recorre el anillo desde la cola; la cabeza tiene su propia imagen
; entradas: ninguna   salidas: ninguna   modifica: nada (selecciona la textura de la hoja)
; ---------------------------------------------------------------------------
_draw_snake:
    push  R0
    push  R1
    push  R2
    push  R3
    push  R4
    SELECT_TEXTURE TEX_SHEET
    mov   R3, [V_TAIL]              ; R3 = índice en el anillo de la celda que se dibuja
    mov   R4, [V_LEN]
    isub  R4, 1                     ; R4 = celdas del cuerpo, sin contar la cabeza
    jf    R4, .head
.body:
    mov   R0, TILE_BODY
    mov   R1, [R3 + BODY_X]
    mov   R2, [R3 + BODY_Y]
    call  _draw_tile
    iadd  R3, 1                     ; siguiente casilla ...
    imod  R3, CAP                   ; ... y 543 + 1 da la vuelta a 0
    isub  R4, 1
    jt    R4, .body
.head:
    mov   R0, [V_DIR]
    iadd  R0, TILE_HEAD             ; el tile de cabeza para esta dirección
    mov   R3, [V_HEAD]
    mov   R1, [R3 + BODY_X]
    mov   R2, [R3 + BODY_Y]
    call  _draw_tile
    pop   R4
    pop   R3
    pop   R2
    pop   R1
    pop   R0
    ret
```

La línea importante es `imod R3, CAP`: tras la casilla 543 vuelve a venir la casilla 0. `_draw_tile` convierte una celda de la cuadrícula en píxeles (`x * 20`, `20 + y * 20`) y dibuja la región indicada en `R0`; fíjate en que, como todas las rutinas de este capítulo que no digan lo contrario, conserva los registros que usa (`push` / `pop`), tal como pide la [convención de registros](04-assembly-essentials.es.md#una-convención-de-registros).

**Ahora deberías ver** una serpiente de tres segmentos mirando a la derecha, y una línea bajo la franja de la puntuación. Todavía no se mueve.

## Paso 3: moverse con un paso fijo

[`steps/step3.asm`](examples/snake/steps/step3.asm) añade el reloj y el movimiento. Primero, dos pequeñas tablas en ROM, el paso para cada dirección, y una macro para leerlas:

```asm
; LOOKUP dst, tabla, índice: dst = tabla[índice]  (entradas de una palabra, en ROM o en RAM)
; No se pueden sumar registros a una etiqueta dentro de [ ], así que primero se construye la dirección.
%macro LOOKUP 3
  %ifidn %1, %3
    %error "LOOKUP: the destination and the index must be different registers"
  %endif
    mov   %1, %2                    ; dirección de la tabla
    iadd  %1, %3                    ; ... de su palabra número índice
    mov   %1, [%1]                  ; ... y su contenido
%endmacro
```

```asm
; Datos: el paso para cada dirección (derecha, abajo, izquierda, arriba), en ROM
; ---------------------------------------------------------------------------
_dx:
    integer  1, 0, -1, 0
_dy:
    integer  0, 1, 0, -1
```

`LOOKUP R6, _dx, R5` es `R6 = _dx[R5]`: `_dx` es una etiqueta de ROM, y `[reg + offset]` no admite una etiqueta como desplazamiento, así que la macro carga la dirección de la tabla, le suma el índice y lee a través del resultado. (Rechaza `LOOKUP R3, _dx, R3` con un `%error`, porque el registro de destino se sobrescribe antes de usar el índice). Una consulta en tabla sustituye a una bifurcación de cuatro ramas según la dirección.

La actualización se ejecuta una vez por fotograma y cuenta hasta `START_STEP`; el movimiento es el búfer circular en acción:

```asm
; ---------------------------------------------------------------------------
; _update: se ejecuta una vez por fotograma; la serpiente solo se mueve cada START_STEP fotogramas
; entradas: ninguna   salidas: ninguna   modifica: R0-R3
; ---------------------------------------------------------------------------
_update:
    mov   R0, [V_STEP_TIMER]
    iadd  R0, 1
    mov   R1, R0
    ilt   R1, START_STEP            ; las comparaciones sobrescriben su primer operando,
    jt    R1, .store                ; así que comparamos una copia
    call  _move_snake
    mov   R0, 0                     ; empezar a contar de nuevo
.store:
    mov   [V_STEP_TIMER], R0
    ret

; ---------------------------------------------------------------------------
; _move_snake: un paso del juego. Mueve la cabeza una celda y la cola tras ella:
; el búfer circular se desliza y no se copia nada.
; entradas: ninguna   salidas: ninguna   modifica: R0-R3
; ---------------------------------------------------------------------------
_move_snake:
    mov   R2, [V_HEAD]
    mov   R0, [R2 + BODY_X]         ; R0 = x de la cabeza
    mov   R1, [R2 + BODY_Y]         ; R1 = y de la cabeza
    mov   R2, [V_DIR]
    LOOKUP R3, _dx, R2
    iadd  R0, R3                    ; R0 = nueva x de la cabeza
    LOOKUP R3, _dy, R2
    iadd  R1, R3                    ; R1 = nueva y de la cabeza
    mov   R3, R0
    ilt   R3, 0                     ; ¿fuera por el borde izquierdo?
    jt    R3, .wall
    mov   R3, R0
    ige   R3, GRID_W                ; ¿fuera por el borde derecho?
    jt    R3, .wall
    mov   R3, R1
    ilt   R3, 0                     ; ¿fuera por arriba?
    jt    R3, .wall
    mov   R3, R1
    ige   R3, GRID_H                ; ¿fuera por abajo?
    jt    R3, .wall
    mov   R2, [V_TAIL]
    iadd  R2, 1
    imod  R2, CAP
    mov   [V_TAIL], R2              ; la cola avanza ...
    mov   R2, [V_HEAD]
    iadd  R2, 1
    imod  R2, CAP
    mov   [V_HEAD], R2              ; ... y la cabeza ocupa la casilla siguiente
    mov   [R2 + BODY_X], R0
    mov   [R2 + BODY_Y], R1
    ret
.wall:
    call  _new_game                 ; de momento, una pared simplemente reinicia la partida
    ret
```

Lee `_move_snake` como tres fases. *Calcular* la nueva celda de la cabeza a partir de la anterior. *Comprobarla* contra las paredes (cuatro comparaciones; cada una copia antes el valor a un registro auxiliar, porque una comparación sobrescribe su primer operando: [asmref](../asmref.es.md#trampas-y-detalles-del-hardware)). *Confirmar*: avanzar el índice de la cola y el de la cabeza con `iadd` / `imod`, y escribir la nueva posición en la casilla de la cabeza. La serpiente se desliza y no se copia nada. De momento, una pared simplemente reinicia la partida.

Las cabeceras de las rutinas dicen `clobbers: R0-R3` (modifica R0-R3). La convención de esta serie es que una rutina conserva lo que no devuelve salvo que su cabecera diga lo contrario; las grandes rutinas de lógica del juego, llamadas una sola vez desde el bucle principal, lo indican y usan los registros libremente, lo que sale más barato que guardar diez registros alrededor de un código que nadie más está usando.

A 60 fotogramas por segundo y con un paso de 10 fotogramas, la serpiente avanza 6 celdas por segundo.

**Ahora deberías ver** la serpiente arrastrarse hacia la derecha, celda a celda, hasta que llega a la pared y la partida se reinicia.

## Paso 4: dirección, con un búfer de giros

El código de entrada obvio, "si se pulsa Arriba y el rumbo no es Abajo, pon el rumbo en Arriba", tiene dos errores, ambos causados por el desfase entre la entrada (60 veces por segundo) y el movimiento (6 veces por segundo):

* El jugador va hacia la derecha y pulsa Arriba y luego Izquierda rápidamente, *dentro de un mismo paso*. Si cada pulsación se compara con el rumbo del *último movimiento* (derecha), se acepta Arriba y se rechaza Izquierda como marcha atrás: la segunda pulsación se pierde. Si cada pulsación se compara con la *dirección pedida más reciente* y se aplica en el acto, se acepta Arriba, luego se acepta Izquierda (no es la opuesta de Arriba), y el siguiente movimiento va a la izquierda, directo de vuelta a través del cuello.
* Una pulsación hecha entre dos pasos se pierde si solo miras los botones cuando la serpiente se mueve.

La solución es leer los botones **en cada fotograma** y mantener una pequeña **cola de giros pendientes**. Cada giro nuevo se valida contra la dirección que *llevará* la serpiente cuando llegue a ese giro (la dirección encolada más reciente, o el rumbo actual si la cola está vacía), y cada movimiento consume un giro del principio de la cola.

```mermaid
sequenceDiagram
    participant P as Jugador
    participant Q as cola de giros
    participant S as serpiente (se mueve cada 10 fotogramas)
    Note over S: rumbo a la derecha
    P->>Q: Arriba (válido frente a: derecha)
    P->>Q: Izquierda (válido frente a: arriba)
    S->>Q: el siguiente paso toma Arriba
    Note over S: rumbo arriba
    S->>Q: el siguiente paso toma Izquierda
    Note over S: rumbo a la izquierda, sin marcha atrás
```

La cola guarda como mucho dos giros, dos palabras de RAM (`V_TURN_Q`, `V_TURN_Q + 1`) y un contador (`V_TURN_N`). Con más de dos, la serpiente seguiría girando mucho después de que el jugador soltara los botones. En [`steps/step4.asm`](examples/snake/steps/step4.asm):

```asm
; CHECK_BUTTON puerto, dir: si el botón se pulsó en este fotograma, encola un giro
%macro CHECK_BUTTON 2
    PRESSED R1, %1                  ; R1 = 1 solo en el primer fotograma en que está pulsado
    jf    R1, %%skip
    mov   R0, %2
    call  _try_turn
%%skip:
%endmacro
```

```asm
; ---------------------------------------------------------------------------
; _read_input: encola un giro por cada dirección de la cruceta pulsada en este fotograma
; entradas: ninguna   salidas: ninguna   modifica: R0, R1
; ---------------------------------------------------------------------------
_read_input:
    SELECT_PAD 0
    CHECK_BUTTON INP_GamepadLeft,  DIR_LEFT
    CHECK_BUTTON INP_GamepadRight, DIR_RIGHT
    CHECK_BUTTON INP_GamepadUp,    DIR_UP
    CHECK_BUTTON INP_GamepadDown,  DIR_DOWN
    ret

; ---------------------------------------------------------------------------
; _try_turn: encola un giro hacia la dirección R0. Se compara con la dirección que
; LLEVARÁ la serpiente cuando llegue ahí (el último giro encolado, o la dirección
; actual si la cola está vacía): una repetición o una marcha atrás se ignoran.
; entradas: R0 = DIR_*   salidas: ninguna   modifica: nada
; ---------------------------------------------------------------------------
_try_turn:
    push  R1
    push  R2
    push  R3
    mov   R1, [V_DIR]               ; R1 = el rumbo con el que comparar
    mov   R2, [V_TURN_N]            ; R2 = giros ya encolados
    jf    R2, .compare
    mov   R3, R2
    isub  R3, 1
    mov   R1, [R3 + V_TURN_Q]       ; ... o el giro encolado más reciente
.compare:
    mov   R3, R0
    ieq   R3, R1                    ; ¿otra vez la misma dirección?
    jt    R3, .done
    mov   R3, R1
    iadd  R3, 2
    imod  R3, 4                     ; (d + 2) % 4 es la dirección opuesta
    ieq   R3, R0
    jt    R3, .done
    mov   R3, R2
    ilt   R3, 2                     ; ¿cabe uno más?
    jf    R3, .done
    mov   [R2 + V_TURN_Q], R0       ; cola[n] = d
    iadd  R2, 1
    mov   [V_TURN_N], R2
.done:
    pop   R3
    pop   R2
    pop   R1
    ret
```

* Los cuatro botones son cuatro **nombres de puerto** distintos (`INP_GamepadLeft` ...), e `in` admite un nombre o número de puerto conocido en tiempo de ensamblado, no un registro. Así que una macro, `CHECK_BUTTON`, expande las mismas pocas líneas cuatro veces, con una etiqueta privada `%%skip` en cada expansión ([6. El preprocesador](06-preprocessor-and-macros.es.md#etiquetas-locales)). `PRESSED` (de `hw.inc`) lee el puerto y comprueba `== 1`: un puerto de mando devuelve cuántos fotogramas lleva pulsado el botón, así que 1 significa "se pulsó en este fotograma" y un botón mantenido encola un giro, no sesenta ([9. Entrada](09-input.es.md#mantenido-pulsado-y-soltado)).
* `_try_turn` carga el rumbo con el que comparar (`R1`), rechaza la misma dirección y la opuesta (`(d + 2) mod 4`), y añade el giro si hay sitio. El índice de la cola `R2` sirve también de contador: la casilla `n` está en `V_TURN_Q + n`.

El movimiento saca un giro del principio de la cola al comienzo de cada paso (la cola tiene dos casillas, así que "desplazar hacia abajo" es una sola copia):

```asm
_move_snake:
    mov   R0, [V_TURN_N]            ; tomar un giro del búfer, si lo hay
    jf    R0, .heading
    mov   R1, [V_TURN_Q]
    mov   [V_DIR], R1               ; se convierte en el rumbo
    mov   R1, [%eval(V_TURN_Q + 1)]
    mov   [V_TURN_Q], R1            ; el segundo giro pasa al principio
    isub  R0, 1
    mov   [V_TURN_N], R0
```

y `_update` llama a `_read_input` *antes* del temporizador de paso, así que se ejecuta en cada fotograma.

**Ahora deberías ver** una serpiente que puedes dirigir con la cruceta. Arriba y luego Izquierda en rápida sucesión se convierten en dos giros en dos pasos consecutivos, y pulsar la dirección opuesta a tu rumbo no hace nada.

## Paso 5: comida, crecimiento y colisiones

[`steps/step5.asm`](examples/snake/steps/step5.asm) añade la cuadrícula de ocupación, la comida y las reglas. Primero una macro, `CELL_OF dst, x, y`, que calcula `y * GRID_W + x`: la casilla de `OCC` correspondiente a una celda.

```asm
; CELL_OF dst, x, y: dst = y * GRID_W + x, la casilla de la tabla de ocupación para una celda
%macro CELL_OF 3
  %ifidn %1, %2
    %error "CELL_OF: the destination and x must be different registers"
  %endif
    mov   %1, %3
    imul  %1, GRID_W
    iadd  %1, %2
%endmacro
```

**Empezar una partida** borra toda la cuadrícula con `sets` (una instrucción: `SR` es el valor, `DR` la primera dirección y `CR` el número de palabras) y marca las tres celdas iniciales:

```asm
; ---------------------------------------------------------------------------
; _new_game: una serpiente de 3 celdas en mitad del campo, mirando a la derecha, y
; la primera pieza de comida
; entradas: ninguna   salidas: ninguna   modifica: R0-R4 (R11-R13 se guardan)
; ---------------------------------------------------------------------------
_new_game:
    push  CR
    push  SR
    push  DR
    mov   SR, 0                     ; SETS: el valor a guardar ...
    mov   DR, OCC                   ; ... dónde empezar ...
    mov   CR, CAP                   ; ... y cuántas palabras: borrar toda la tabla
    sets
    pop   DR
    pop   SR
    pop   CR
    mov   R0, 0                     ; R0 = número de casilla, de 0 (cola) a 2 (cabeza)
.cell:
    mov   R1, R0
    iadd  R1, 9
    mov   [R0 + BODY_X], R1         ; x = 9, 10, 11 ...
    mov   R2, 8
    mov   [R0 + BODY_Y], R2         ; ... todas en la fila 8
    CELL_OF R3, R1, R2
    mov   R4, 1
    mov   [R3 + OCC], R4            ; la serpiente ocupa estas celdas
    iadd  R0, 1
    mov   R1, R0
    ilt   R1, 3
    jt    R1, .cell
    mov   R0, 0
    mov   [V_TAIL], R0
    mov   [V_DIR], R0               ; DIR_RIGHT
    mov   [V_STEP_TIMER], R0
    mov   [V_TURN_N], R0            ; ningún giro encolado
    mov   R0, 2
    mov   [V_HEAD], R0
    mov   R0, 3
    mov   [V_LEN], R0
    call  _place_food
    ret
```

`CR`, `SR` y `DR` son los registros `R11` a `R13` ([asmref](../asmref.es.md#operaciones-de-cadena)); `sets` y `movs` los usan implícitamente, así que los guardamos y restauramos alrededor de la llamada. `sets` y `movs` siempre procesan al menos una palabra, incluso cuando el contador es 0, así que nunca deben usarse para una copia "vacía" sin una comprobación previa.

**Colocar la comida** debe evitar el cuerpo. El método fácil, *elegir celdas al azar hasta que una esté libre*, funciona hasta que la serpiente cubre la mayor parte del tablero y entonces pierde tiempo, sin límite en su tiempo de ejecución. Uno mejor usa exactamente un número aleatorio: cuenta las celdas libres, elige la k-ésima y recorre la cuadrícula de ocupación hasta llegar a ella:

```asm
; ---------------------------------------------------------------------------
; _place_food: pone comida en una celda aleatoria que la serpiente no ocupa. En vez de
; probar hasta dar con una celda libre, cuenta las celdas libres, elige la k-ésima
; con un único número aleatorio y recorre la tabla de ocupación para encontrarla.
; entradas: ninguna   salidas: ninguna   modifica: R0-R2
; ---------------------------------------------------------------------------
_place_food:
    in    R0, RNG_CurrentValue      ; un número de 1 a 2^31 - 2
    mov   R1, CAP
    mov   R2, [V_LEN]
    isub  R1, R2                    ; R1 = celdas libres (la serpiente ocupa LEN)
    imod  R0, R1                    ; 0 .. libres - 1
    iadd  R0, 1                     ; R0 = k, 1 .. libres
    mov   R1, 0                     ; R1 = la celda que se está mirando
.walk:
    mov   R2, [R1 + OCC]
    jt    R2, .next                 ; ocupada por la serpiente: no cuenta
    isub  R0, 1
    jf    R0, .found                ; esa era la k-ésima celda libre
.next:
    iadd  R1, 1
    jmp   .walk                     ; termina: siempre hay k celdas libres que encontrar
.found:
    mov   R2, R1
    imod  R2, GRID_W                ; x = celda % 32
    mov   [V_FOOD_X], R2
    idiv  R1, GRID_W                ; y = celda / 32
    mov   [V_FOOD_Y], R1
    ret
```

`RNG_CurrentValue` lee un número de 1 a 2.147.483.646 ([asmref](../asmref.es.md#rng)); `imod` por un número pequeño es la forma recomendada de convertirlo en un rango (los bits bajos de este generador son débiles, así que enmascarar con `and` sería peor). `CAP - len` es el número de celdas libres, `k` va de 1 a ese valor, y el recorrido visita como mucho 544 celdas, una vez por pieza de comida. Como dividimos entre `CAP - len`, nunca debe ser cero: el movimiento se asegura de ello, más abajo.

**El crecimiento y la colisión** van juntos en el movimiento. Cuando la cabeza entra en una nueva celda `(nx, ny)`:

* fuera de la cuadrícula: morir;
* ocupada por la serpiente: morir, con una excepción, más abajo;
* la comida: crecer, es decir, *no mover la cola*;
* en otro caso: moverse con normalidad.

La excepción: cuando la serpiente no está creciendo, su cola deja una celda en el mismo instante en que la cabeza entra en otra, así que la cabeza puede entrar en la celda que la cola está a punto de dejar libre (una serpiente que persigue su propia cola alrededor de un bloque de 2 x 2 es legal). La rutina, con los registros que usa explicados en los comentarios:

```asm
; ---------------------------------------------------------------------------
; _move_snake: un paso del juego. Toma un giro del búfer; mueve la cabeza una
; celda; luego, o crece (la cabeza está sobre la comida: la cola se queda quieta) o
; avanza la cola tras ella.
; entradas: ninguna   salidas: ninguna   modifica: R0-R6
; ---------------------------------------------------------------------------
_move_snake:
    mov   R0, [V_TURN_N]            ; tomar un giro del búfer, si lo hay
    jf    R0, .heading
    mov   R1, [V_TURN_Q]
    mov   [V_DIR], R1               ; se convierte en el rumbo
    mov   R1, [%eval(V_TURN_Q + 1)]
    mov   [V_TURN_Q], R1            ; el segundo giro pasa al principio
    isub  R0, 1
    mov   [V_TURN_N], R0
.heading:
    mov   R5, [V_HEAD]
    mov   R0, [R5 + BODY_X]         ; R0 = x de la cabeza
    mov   R1, [R5 + BODY_Y]         ; R1 = y de la cabeza
    mov   R5, [V_DIR]
    LOOKUP R6, _dx, R5
    iadd  R0, R6                    ; R0 = nueva x de la cabeza
    LOOKUP R6, _dy, R5
    iadd  R1, R6                    ; R1 = nueva y de la cabeza
    mov   R6, R0
    ilt   R6, 0                     ; ¿fuera por el borde izquierdo?
    jt    R6, .die
    mov   R6, R0
    ige   R6, GRID_W                ; ¿fuera por el borde derecho?
    jt    R6, .die
    mov   R6, R1
    ilt   R6, 0                     ; ¿fuera por arriba?
    jt    R6, .die
    mov   R6, R1
    ige   R6, GRID_H                ; ¿fuera por abajo?
    jt    R6, .die

    CELL_OF R2, R0, R1              ; R2 = la celda en la que entra la cabeza
    mov   R3, [V_FOOD_X]
    ieq   R3, R0
    mov   R6, [V_FOOD_Y]
    ieq   R6, R1
    and   R3, R6                    ; R3 = 1 si esa celda tiene la comida (crecemos)
    mov   R5, [V_TAIL]
    mov   R4, [R5 + BODY_Y]
    imul  R4, GRID_W
    mov   R6, [R5 + BODY_X]
    iadd  R4, R6                    ; R4 = la celda en la que está la cola

    mov   R5, [R2 + OCC]
    jf    R5, .free                 ; celda vacía: bien
    jt    R3, .die                  ; (nunca se pone comida sobre la serpiente, pero por si acaso)
    mov   R5, R2
    ine   R5, R4                    ; la única celda ocupada en la que podemos entrar es la de la cola:
    jt    R5, .die                  ; se está dejando libre en este mismo paso
.free:
    jt    R3, .head                 ; creciendo: la cola no se mueve
    mov   R5, 0
    mov   [R4 + OCC], R5            ; liberar la celda de la cola ANTES de marcar la de la cabeza
    mov   R5, [V_TAIL]
    iadd  R5, 1
    imod  R5, CAP
    mov   [V_TAIL], R5
.head:
    mov   R5, [V_HEAD]
    iadd  R5, 1
    imod  R5, CAP
    mov   [V_HEAD], R5
    mov   [R5 + BODY_X], R0
    mov   [R5 + BODY_Y], R1
    mov   R5, 1
    mov   [R2 + OCC], R5
    jf    R3, .done
    mov   R5, [V_LEN]               ; hemos comido: una celda más larga
    iadd  R5, 1
    mov   [V_LEN], R5
    ige   R5, CAP                   ; el tablero está lleno: no hay dónde poner comida
    jt    R5, .die
    call  _place_food               ; (después de registrar la cabeza, para que la comida
.done:                              ;  nunca pueda aparecer debajo de ella)
    ret
.die:
    call  _new_game                 ; de momento: empezar de nuevo
    ret
```

El orden de las tres escrituras importa: la celda de la cola se libera *antes* de marcar la celda de la cabeza; si no, una cabeza que entrara en la antigua celda de la cola se borraría de `OCC` en ese mismo instante. La comida nueva se coloca *después* de registrar la cabeza, así que nunca puede caer debajo de ella. Y cuando la serpiente ha crecido hasta llenar las 544 celdas no queda ninguna libre (`imod` entre cero es un error de CPU, [asmref](../asmref.es.md#códigos-de-error-de-la-cpu)), así que ese caso se detecta primero.

`_draw_food` es `_draw_snake` en miniatura; `_draw` la llama antes que a la serpiente.

**Ahora deberías ver** una manzana en un sitio aleatorio. Comerla hace la serpiente una celda más larga, y aparece una nueva manzana en algún sitio libre. Chocar con la pared o con tu propio cuerpo reinicia la partida. (Hasta que el paso 6 siembre el generador, la primera manzana sale siempre arriba a la izquierda: el primer valor que devuelve es 1, así que `k = 1 mod 541 + 1 = 2`, la segunda celda libre).

## Paso 6: estados y fin de partida

Como Pong, el juego necesita estados: un título, la partida y una pantalla de fin de partida que no se reinicie al instante.

```mermaid
stateDiagram-v2
    [*] --> Title
    Title --> Play: START
    Play --> Over: pared, el propio cuerpo o tablero lleno
    Over --> Title: START
```

El [capítulo 7](07-game-loop-and-timing.es.md#máquinas-de-estados) despacha según el estado con una tabla de saltos; esta es la misma idea. Una tabla de *punteros* en ROM contiene la rutina de actualización de cada estado, indexada por el número de estado, y `_update` es una consulta en la tabla y un salto ([`steps/step6.asm`](examples/snake/steps/step6.asm)):

```asm
; La rutina de actualización de cada estado, indexada por STATE_*: una tabla de saltos
_update_table:
    pointer  _update_title, _update_play, _update_over
```

```asm
; ---------------------------------------------------------------------------
; _update: se ejecuta una vez por fotograma: salta a la rutina de actualización del estado actual
; entradas: ninguna   salidas: ninguna   modifica: R0-R6 (lo que modifique la rutina)
; ---------------------------------------------------------------------------
_update:
    mov   R0, [V_STATE]
    LOOKUP R1, _update_table, R0    ; R1 = la dirección de la rutina de ese estado
    jmp   R1                        ; un salto, no una llamada: su ret vuelve a quien nos llamó

; ---------------------------------------------------------------------------
; _update_title: START empieza una partida
; ---------------------------------------------------------------------------
_update_title:
    SELECT_PAD 0
    PRESSED R0, INP_GamepadButtonStart
    jf    R0, .wait
    in    R0, TIM_FrameCounter      ; el tiempo de reacción del jugador es nuestra entropía:
    out   RNG_CurrentValue, R0      ; sembrar el generador, para que cada partida sea distinta
    call  _new_game
.wait:
    ret

; ---------------------------------------------------------------------------
; _update_play: lee la cruceta en cada fotograma, mueve la serpiente cada START_STEP
; ---------------------------------------------------------------------------
_update_play:
    call  _read_input               ; en cada fotograma: no debe perderse una pulsación corta
    mov   R0, [V_STEP_TIMER]
    iadd  R0, 1
    mov   R1, R0
    ilt   R1, START_STEP            ; las comparaciones sobrescriben su primer operando,
    jt    R1, .store                ; así que comparamos una copia
    call  _move_snake
    mov   R0, 0                     ; empezar a contar de nuevo
.store:
    mov   [V_STEP_TIMER], R0
    ret

; ---------------------------------------------------------------------------
; _update_over: START vuelve al título
; ---------------------------------------------------------------------------
_update_over:
    SELECT_PAD 0
    PRESSED R0, INP_GamepadButtonStart
    jf    R0, .wait
    mov   R0, STATE_TITLE
    mov   [V_STATE], R0
.wait:
    ret

; ---------------------------------------------------------------------------
; _game_over: la serpiente chocó con una pared o consigo misma, o llenó el tablero
; entradas: ninguna   salidas: ninguna   modifica: R0
; ---------------------------------------------------------------------------
_game_over:
    mov   R0, STATE_OVER
    mov   [V_STATE], R0
    ret
```

* `jmp R1` en lugar de `call R1`: un *salto final* (*tail jump*). La rutina del estado termina con `ret`, que vuelve directamente a quien llamó a `_update`. Una dirección de retorno menos en la pila y una instrucción menos.
* En la pantalla de título, START siembra el generador con `TIM_FrameCounter`. Nadie puede predecir cuántos fotogramas tardará el jugador en pulsar START, así que cada partida tiene manzanas distintas. (Al escribir una semilla en `RNG_CurrentValue` se ignora un 0 y se borra el bit de signo).
* `_new_game` termina ahora poniendo `V_STATE` a `STATE_PLAY`, y `_move_snake` llama a `_game_over` en lugar de a `_new_game` cuando la serpiente muere; llenar el tablero pone antes `V_WON` (la única forma de ganar al Snake).

El dibujo también aprende sobre los estados, con una comprobación `ieq` / `jt` de `V_STATE` y el mismo despacho por comparación para las tres pantallas; el texto es `PRINT_CENTERED y, string`, una macro que envuelve `_print_centered` de `text.asm`. La cabeza muerta se dibuja con los ojos tachados cuando el estado es "fin" y `V_WON` vale 0:

```asm
    mov   R0, [V_DIR]
    iadd  R0, TILE_HEAD             ; el tile de cabeza para esta dirección
    mov   R1, [V_STATE]
    ieq   R1, STATE_OVER
    mov   R2, [V_WON]
    bnot  R2                        ; R2 = 1 si NO hemos ganado
    and   R1, R2
    jf    R1, .alive
    mov   R0, TILE_DEAD             ; muerta: ojos tachados
.alive:
```

`bnot` es el "no" booleano (0 pasa a ser 1 y cualquier otro valor, 0).

**Ahora deberías ver** una pantalla de título; START empieza una partida; una colisión congela el tablero con la cabeza mostrando los ojos tachados y un mensaje "GAME OVER", y START vuelve al título.

## Paso 7: puntuación, velocidad y el HUD

La puntuación es sencilla: 10 puntos por cada pieza de comida, y cada cuarta pieza hace la serpiente un fotograma más rápida, hasta un límite de 4 fotogramas por paso (15 celdas por segundo). En [`steps/step7.asm`](examples/snake/steps/step7.asm) la rama de crecimiento de `_move_snake` gana:

```asm
    mov   R6, [V_SCORE]
    iadd  R6, POINTS
    mov   [V_SCORE], R6
    mov   R6, [V_EATEN]
    iadd  R6, 1
    mov   [V_EATEN], R6
    imod  R6, FOODS_PER_SPEEDUP     ; cada cuarta pieza de comida ...
    jt    R6, .speed_ok
    mov   R6, [V_STEP_FRAMES]
    mov   R4, R6
    igt   R4, MIN_STEP              ; ... si aún no estamos en el límite ...
    jf    R4, .speed_ok
    isub  R6, 1                     ; ... hace la serpiente un fotograma más rápida
    mov   [V_STEP_FRAMES], R6
```

`imod R6, FOODS_PER_SPEEDUP` deja 0 en cada cuarta pieza, `jt` se salta la aceleración en los demás casos, y `V_STEP_FRAMES` (con el que ahora compara `_update_play` en lugar de con la constante) disminuye en uno. `_game_over` guarda la mejor puntuación:

```asm
; ---------------------------------------------------------------------------
; _game_over: la serpiente chocó con una pared o consigo misma, o llenó el tablero
; entradas: ninguna   salidas: ninguna   modifica: R0, R1
; ---------------------------------------------------------------------------
_game_over:
    mov   R0, [V_SCORE]
    mov   R1, [V_BEST]
    igt   R0, R1                    ; ¿un nuevo récord?
    jf    R0, .over
    mov   R0, [V_SCORE]
    mov   [V_BEST], R0
    mov   R0, 1
    mov   [V_NEW_BEST], R0
.over:
    mov   R0, STATE_OVER
    mov   [V_STATE], R0
    ret
```

**El HUD.** Aquí el ensamblador tiene una ventaja discreta sobre un lenguaje con cadenas. Para dibujar "SCORE 120   BEST 340" no hay nada que construir: las palabras son cadenas en ROM y los números se convierten en dígitos *a medida que se dibujan*, con `_print_int` ([`examples/lib/text.asm`](examples/lib/text.asm)). Las dos rutinas de texto devuelven, en `R0`, la posición x justo después de lo que dibujaron, así que las piezas se encadenan:

```asm
; ---------------------------------------------------------------------------
; _draw_hud: "SCORE n   BEST n" en la franja sobre el campo. El texto viene
; de la ROM y los números se convierten en dígitos a medida que se dibujan.
; entradas: ninguna   salidas: ninguna   modifica: R0-R2
; ---------------------------------------------------------------------------
_draw_hud:
    mov   R0, 8
    mov   R1, 0
    mov   R2, _str_score
    call  _print_string             ; devuelve R0 = x tras el texto
    mov   R2, [V_SCORE]
    call  _print_int
    mov   R2, _str_hud_best
    call  _print_string
    mov   R2, [V_BEST]
    call  _print_int
    ret
```

No se reserva nada, así que no hay nada que perder: ningún fotograma del juego cuesta más memoria que otro, porque el juego no tiene asignador en absoluto.

**Ahora deberías ver** la puntuación en la esquina subiendo a medida que comes, la mejor puntuación a su lado y la serpiente cada vez más rápida. Un nuevo récord muestra "NEW BEST SCORE!" en la pantalla de fin de partida.

![Fin de partida tras un récord: la cabeza muerta, las tres líneas de texto y la franja de puntuación](images/snake-over.png)

## Paso 8: un récord en la tarjeta de memoria

La tarjeta de memoria de Vircon32 es un pequeño almacenamiento persistente, separado del cartucho y de la RAM: lo que escribes sobrevive a un apagado. No hay llamadas ni puertos para leerla o escribirla. **La tarjeta es memoria**: si hay una insertada, sus 256k palabras aparecen en `0x30000000` y las lees y escribes con los mismos `mov` y `movs` que la RAM; la consola vuelca los cambios a la tarjeta al final de cada fotograma ([asmref](../asmref.es.md#memcard)). Tres cosas que debes saber:

* **Comprueba primero `MEM_Connected`.** Sin tarjeta insertada, la página de memoria de la tarjeta no existe, y *leerla o escribirla es un error de CPU*, no un cero (el [capítulo 14](14-data-tilemaps-and-saves.es.md#la-tarjeta-de-memoria) muestra qué aspecto tiene). Cada acceso en este juego va detrás de `in R0, MEM_Connected` / `jf`.
* **La tarjeta la comparten todos los juegos.** Por la convención de la biblioteca de C estándar de la consola, sus primeras 20 palabras son una **firma** que indica qué juego es dueño de los datos, y todo ceros significa una tarjeta en blanco. Un juego comprueba la firma antes de fiarse de nada y escribe la suya al guardar.
* **Palabras, no bytes.** Una puntuación entera es una palabra.

Nuestro formato son 21 palabras: la firma de 20 palabras y luego la mejor puntuación en la palabra 20 (`CARD_BEST = 0x30000014`).

```asm
%define CARD        0x30000000      ; la tarjeta de memoria aparece aquí (si hay una insertada)
%define SIG_WORDS   20              ; sus primeras 20 palabras contienen la firma de un juego ...
%assign CARD_BEST   CARD + SIG_WORDS ; ... y nuestra mejor puntuación va justo después
```

La firma es el texto `V32AS SNAKE` rellenado con ceros hasta exactamente 20 palabras. `%strlen` cuenta el texto en tiempo de ensamblado y un `%rep` escribe los ceros, así que el relleno es correcto sea cual sea el texto:

```asm
; La firma de la tarjeta: exactamente SIG_WORDS palabras, primero el texto y después ceros.
; %strlen cuenta los caracteres en tiempo de ensamblado, así que el relleno es correcto
; sea cual sea el texto.
%strlen SIG_TEXT_LEN "V32AS SNAKE"
_signature:
    string   "V32AS SNAKE"
  %rep SIG_WORDS - SIG_TEXT_LEN - 1  ; (la palabra 0 propia de la cadena es la última que se cuenta)
    integer  0
  %endrep
```

La carga compara nuestra firma con la de la tarjeta con **`cmps`**, la comparación de memoria por hardware: `CR` palabras desde `[DR]` frente a `[SR]`, con el resultado en el registro que indiques, 0 cuando todas son iguales. Al guardar se copia la firma a la tarjeta con **`movs`**, 20 palabras en una instrucción:

```asm
; ---------------------------------------------------------------------------
; _load_best: si hay una tarjeta insertada y lleva nuestra firma, lee de ella la mejor
; puntuación. Una tarjeta en blanco o ajena, o ninguna tarjeta, dejan V_BEST a 0.
; entradas: ninguna   salidas: ninguna   modifica: R0 (CR, SR y DR se guardan)
; ---------------------------------------------------------------------------
_load_best:
    in    R0, MEM_Connected
    jf    R0, .done                 ; sin tarjeta: su página de memoria no está ahí para leerla
    push  CR
    push  SR
    push  DR
    mov   CR, SIG_WORDS
    mov   DR, _signature
    mov   SR, CARD
    cmps  R0                        ; comparar 20 palabras: R0 = 0 cuando todas son iguales
    pop   DR
    pop   SR
    pop   CR
    jt    R0, .done                 ; distintas: no es nuestra tarjeta
    mov   R0, [CARD_BEST]
    mov   [V_BEST], R0
.done:
    ret

; ---------------------------------------------------------------------------
; _save_best: escribe nuestra firma y la mejor puntuación en la tarjeta, si la hay
; entradas: ninguna   salidas: ninguna   modifica: R0 (CR, SR y DR se guardan)
; ---------------------------------------------------------------------------
_save_best:
    in    R0, MEM_Connected
    jf    R0, .done
    push  CR
    push  SR
    push  DR
    mov   SR, _signature            ; copiar la firma de la ROM a la tarjeta
    mov   DR, CARD
    mov   CR, SIG_WORDS
    movs
    pop   DR
    pop   SR
    pop   CR
    mov   R0, [V_BEST]
    mov   [CARD_BEST], R0           ; la copia de la mejor puntuación en la propia tarjeta
.done:
    ret
```

`_load_best` se llama una vez desde `_main` (antes del primer fotograma, para que la pantalla de título muestre el récord), y `_save_best` desde `_game_over`, solo cuando la puntuación supera el récord anterior. Una tarjeta en blanco no pasa la comprobación de la firma, así que la mejor puntuación empieza en 0; una tarjeta con datos de otro juego tampoco, y nuestro primer guardado los sobrescribirá. El [capítulo 14](14-data-tilemaps-and-saves.es.md#la-tarjeta-de-memoria) construye un formato más cuidadoso (una comprobación de tres casos que nunca sobrescribe los datos de otro juego, una versión y una suma de verificación).

**Ahora deberías ver** la mejor puntuación en la pantalla de título, conservada de una partida a otra y, si hay una tarjeta de memoria conectada al emulador, de una sesión a otra.

## Compílalo y pruébalo

Desde `examples/snake/`, con las DevTools (`packrom`, `png2vircon`) y `v32as` en tu `PATH` ([2. Instalación](02-installing.es.md)):

```sh
$ v32as --build-scripts -o obj/snake.vbin snake.asm
$ ./Make.sh
...
Assemble the ASM code
--------------------------

Convert the textures and sounds
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
```

`obj/` contiene los subproductos de la compilación y `bin/snake.v32` es el cartucho (con `v32opt` instalado, también `bin/snakeOpt.v32`; aquí ambos juegan de forma idéntica). Para limpiar, `rm -rf bin obj`. Un paso se compila del mismo modo desde `steps/`, por ejemplo `v32as --build-scripts -o obj/step5.vbin step5.asm && ./Make.sh`.

Para probar el récord necesitas un archivo de tarjeta de memoria. [`examples/ch14-data/make_card.py`](examples/ch14-data/make_card.py) crea uno en blanco, y v32sim lo recibe con `-M` (`--memcfile`) y lo vuelve a escribir al final de cada fotograma:

```sh
$ python3 ../ch14-data/make_card.py card.bin
wrote card.bin 1048584 bytes
$ v32sim -B StandardBios.v32 -M card.bin bin/snake.v32
```

Sin `-M` el juego se ejecuta sin tarjeta y simplemente nunca guarda.

**Probar sin teclado.** v32sim puede mantener pulsados botones por fotograma del cartucho (`--input='Start@5-6,Up@10-11,Left@90-91'`; el fotograma 0 es el primer fotograma del cartucho), tomar capturas de pantalla (`--screenshot-at=...`) e imprimir palabras de RAM al terminar la ejecución (`--dump=N@ADDR`), así que el juego se puede comprobar con un script. Esta ejecución pulsa START, va hacia arriba, luego a la izquierda por la fila superior, y vuelca las primeras 16 palabras de RAM, las variables escalares de la tabla de arriba (un valor por línea; aquí se muestran en una sola línea):

```sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=600 \
         --input='Start@5-6,Up@10-11,Left@90-91' --dump=16@0 bin/snake.v32
21 19 3 2 0 0 0 0 0 8 2 10 0 0 0 0
```

Léelas en orden: el índice de la cabeza es 21 y el de la cola 19 (una serpiente de longitud 3, la tercera palabra, acabó en las casillas 19 a 21 del anillo tras 19 movimientos), el rumbo es 2 (izquierda), la comida está en (0, 8) (palabras 8 y 9), el estado es 2 (fin de partida: la serpiente chocó con la pared izquierda), el paso sigue siendo de 10 fotogramas, no se comió nada y la puntuación es 0. En este repositorio el juego se probó con ejecuciones como esta: un largo recorrido por el perímetro que hace que el índice de la cabeza dé varias vueltas pasado el 543, una persecución de la cola alrededor de un bloque de 2 x 2, un automordisco, una manzana comida, el tablero lleno, la aceleración, y una tarjeta guardada y cargada en una segunda ejecución. Para depuración guionizada en profundidad, consulta [15. Depuración](15-debugging.es.md#depurar-con-v32sim).

El programa cuesta muy poco: `--frame-stats` de v32sim informa de una media del 0,23 % de los ciclos de CPU de un fotograma (el máximo, 1,02 %, es un fotograma que mueve la serpiente y coloca comida) y el 6 % del presupuesto de píxeles de la GPU.

## Ideas para ampliarlo

* **Suelo de tablero de ajedrez.** Dos tiles de suelo en la hoja y 544 dibujos extra por fotograma. Piensa primero en el coste: cada dibujo cuesta píxeles de la GPU ([8. Gráficos](08-graphics.es.md#el-presupuesto-de-píxeles)).
* **Movimiento suave.** Dibuja la cabeza a medio camino entre dos celdas usando `V_STEP_TIMER` y `V_STEP_FRAMES`: la celda mide 20 píxeles, así que el desplazamiento es `timer * 20 / frames`.
* **Sonido.** Un pitido al comer y un tono grave al morir ([10. Sonido](10-sound.es.md#reproducir-un-efecto-de-sonido)).
* **Pausa.** Un cuarto estado, que se activa y desactiva con START durante el juego: un puntero más en `_update_table`.
* **Obstáculos.** Pon unas cuantas celdas de pared en `OCC` al empezar una partida, y `_place_food` las evitará y serán mortales en `_move_snake`, sin ningún otro cambio. (Entonces `V_LEN` también debe contarlas, o `_place_food` calculará mal el número de celdas libres).
* **Modo de bordes envolventes.** Sustituye la comprobación de las paredes por aritmética modular sobre `nx` y `ny`: `iadd R0, GRID_W` y luego `imod R0, GRID_W`.
* **Dos jugadores** con los mandos 0 y 1, cada uno con su propio búfer circular y su propia cuadrícula de ocupación.

---

← [11. Tutorial: Pong](11-tutorial-pong.es.md) · [Índice](README.es.md) · [13. Tutorial: un scroller](13-tutorial-scroller.es.md) →
