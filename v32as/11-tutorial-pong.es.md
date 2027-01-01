[English](11-tutorial-pong.md) | **Español** | [Français](11-tutorial-pong.fr.md)

# 11. Tutorial: Pong

Pong es el juego completo más sencillo que existe: dos palas, una pelota y
una puntuación. Eso lo convierte en un buen primer proyecto, porque casi todo
lo que necesitas aprender es *cómo funciona la consola*, no cómo funciona el
juego. Este capítulo construye la versión en ensamblador de Pong en ocho pasos
pequeños: dos palas, una pelota que acelera y cambia de ángulo, una
puntuación, un rival controlado por el ordenador y tres efectos de sonido,
diseñado según lo que resulta natural en ensamblador. (Si has leído la
[versión en Lua](../v32lua/10-tutorial-pong.es.md), por el camino se hacen
algunas comparaciones; son opcionales, y los dos juegos no tienen por qué
coincidir). Tras cada paso tienes un programa que se ensambla, se ejecuta y
muestra algo nuevo.

Por el camino te encontrarás con las variables en RAM, el bucle de
fotogramas, las velocidades flotantes frente a los píxeles enteros (`cif`,
`cfi`, aritmética y comparaciones flotantes), las matemáticas del rebote con
el `sin` del hardware, la limitación de valores, una máquina de estados
dirigida por una tabla de saltos, un rival controlado por el ordenador, efectos
de sonido en la SPU, el dibujo con `_fill_rect` y el texto con `_print_int` /
`_print_centered`, y lo que significa "mantenimiento" cuando nada en tu
programa reserva memoria. Necesitas lo básico del
[capítulo 3](03-hello-world.es.md) y del
[capítulo 4](04-assembly-essentials.es.md); las macros se explican en el
[capítulo 6](06-preprocessor-and-macros.es.md) y el modelo de fotograma en el
[capítulo 7](07-game-loop-and-timing.es.md), pero cada cosa se recuerda donde se
usa. El juego terminado es [`examples/pong/pong.asm`](examples/pong/pong.asm),
y cada paso es un programa completo en
[`examples/pong/steps/`](examples/pong/steps/).

> [!NOTE]
> Todo lo que sigue se ensambló con v32as `20270101-release`, se empaquetó con el
> `packrom` oficial y se ejecutó en v32sim con entrada guionizada en ambos
> mandos; las capturas y los números (recuentos de ciclos, trazas de sonido)
> salen de esas ejecuciones.

## Contenido

- [Cómo leer este capítulo](#cómo-leer-este-capítulo)
- [El modelo de fotograma en dos minutos](#el-modelo-de-fotograma-en-dos-minutos)
- [Paso 1: una pista vacía](#paso-1-una-pista-vacía)
- [Paso 2: las palas y dos mandos](#paso-2-las-palas-y-dos-mandos)
- [Paso 3: una pelota que rebota en las paredes](#paso-3-una-pelota-que-rebota-en-las-paredes)
- [Paso 4: colisiones con las palas, ángulos y aceleración](#paso-4-colisiones-con-las-palas-ángulos-y-aceleración)
- [Paso 5: estados, saque y puntuación](#paso-5-estados-saque-y-puntuación)
- [Paso 6: un rival controlado por el ordenador](#paso-6-un-rival-controlado-por-el-ordenador)
- [Paso 7: efectos de sonido](#paso-7-efectos-de-sonido)
- [Paso 8: mantenimiento, o dónde vive cada cosa](#paso-8-mantenimiento-o-dónde-vive-cada-cosa)
- [El listado completo](#el-listado-completo)
- [Compílalo](#compílalo)
- [Ensamblador frente a Lua: qué fue más fácil y qué más difícil](#ensamblador-frente-a-lua-qué-fue-más-fácil-y-qué-más-difícil)
- [Ideas para ampliarlo](#ideas-para-ampliarlo)

## Cómo leer este capítulo

Cada paso muestra las rutinas *nuevas o modificadas*, sacadas directamente del
archivo del paso, así que cada listado del texto es código real que se
ensambló. Los archivos son acumulativos: `steps/step4.asm` es `step3.asm` más
lo que muestra el paso 4, con las rutinas modificadas sustituidas. Para
compilar y ejecutar un paso:

```sh
$ cd v32as/examples/pong/steps
$ v32as --build-scripts -o obj/step1.vbin step1.asm
$ ./Make.sh
...
BUILD SUCCESSFUL
```

Después carga `bin/step1.v32` en un emulador, o ejecútalo sin ventana en
v32sim como se muestra en [Compílalo](#compílalo). (`Make.bat` en Windows. Los
scripts y lo que hacen son el tema del
[capítulo 5](05-build-pipeline.es.md#scripts-de-compilación-generados); los pasos no
necesitan ninguna textura, y los sonidos no llegan hasta el paso 7). Los
subproductos (`.vbin`, `.xml`, los archivos del optimizador) van a `obj/` y el
cartucho a `bin/`, así que `rm -rf bin obj` lo limpia todo; `Make.sh` se
reescribe con cada paso que compilas.

Se usan unas cuantas convenciones en todo el capítulo, todas del
[capítulo 4](04-assembly-essentials.es.md#una-convención-de-registros):

* **Las variables viven en RAM en direcciones fijas** y se llaman `V_...` con
  un `%define`; las constantes son `%define` en mayúsculas. Las etiquetas van
  en `_snake_case`, y las etiquetas propias de una rutina empiezan por su
  nombre (`_update_ball_done`), para que no puedan chocar.
* **Cada rutina conserva todos los registros salvo aquel en el que devuelve un
  resultado.** Los argumentos llegan en `R0`, `R1`, `R2`...; el resultado
  vuelve en `R0`. Cada rutina empieza con un comentario que lo dice, y guarda
  lo que usa con `push`/`pop` (las macros `PUSHALL` y `POPALL` de
  `<v32as.inc>` apilan y desapilan una lista de registros). Esto cuesta unos
  pocos ciclos y da mucha tranquilidad: puedes llamar a cualquier rutina desde
  cualquier sitio sin preguntarte cuál de tus registros destruye. (No es la
  convención de los compiladores de [asmref](../asmref.es.md#convención-de-llamada),
  en la que nada sobrevive a una llamada).
* `R11`, `R12` y `R13` son los registros de cadenas, y `R14` / `R15` son `BP`
  y `SP`. Este programa se queda en `R0`..`R7`.
* El ensamblador no tiene expresiones. `A + 1` y `H / 2` son errores, así que
  los números que hay que calcular los genera el preprocesador, con `%assign` o
  `%eval(...)` ([capítulo 6](06-preprocessor-and-macros.es.md#definiciones-y-expresiones)).

## El modelo de fotograma en dos minutos

Una Vircon32 dibuja 60 fotogramas por segundo. La CPU ejecuta 15 millones de
ciclos por segundo, así que un fotograma son **250.000 ciclos** de trabajo
(consulta la [referencia rápida del sistema](../asmref.es.md#referencia-rápida-del-sistema)).
Nada de lo que dibujas se queda en pantalla por sí solo: lo habitual es borrar
la pantalla y volver a dibujarlo todo, en cada fotograma.

La versión en Lua de Pong tiene una función `game_loop()` a la que el
compilador llama por ti. En ensamblador no existe tal cosa: el bucle es tuyo,
y son tres líneas.

```mermaid
flowchart TD
    A["encendido: la CPU empieza en la primera palabra del programa"] --> B["_main: call _init"]
    B --> C["_update: leer los mandos, mover cosas"]
    C --> D["_draw: borrar la pantalla, dibujarlo todo"]
    D --> E["wait: dormir hasta que empiece el siguiente fotograma"]
    E --> C
```

La instrucción `wait` es lo que mantiene el juego a 60 fotogramas por segundo:
tu código hace su trabajo y luego la CPU queda inactiva hasta que la consola
empieza el siguiente fotograma. Si una pasada necesita más de 250.000 ciclos,
el fotograma simplemente termina en mitad de tu código y el juego se
ralentiza. Dos hechos de [cómo se ejecuta un fotograma](../asmref.es.md#cómo-se-ejecuta-un-fotograma)
condicionan todo lo que hay aquí:

* **El tiempo se cuenta en fotogramas.** Una velocidad es "píxeles por
  fotograma", un retardo es "fotogramas que esperar". Como la consola siempre
  va a 60 fotogramas por segundo, esto es exacto, y no hay delta time por el
  que multiplicar.
* **La entrada se captura al empezar el fotograma.** Leer un mando dos veces en
  un mismo fotograma da la misma respuesta, y las órdenes de dibujo que das
  aparecen todas juntas al final del fotograma.

## Paso 1: una pista vacía

El programa más pequeño que muestra algo, `steps/step1.asm`, completo:

```asm
; step1.asm: Pong, paso 1: una pista vacía
%include "../../lib/hw.inc"
%include <v32as.inc>                ; PUSHALL / POPALL
%title   "Pong"
%version 1.0

; ---------------------------------------------------------------------------
; Constantes
; ---------------------------------------------------------------------------
%define COLOR_BG        0xFF281810  ; azul oscuro (0xAABBGGRR: el azul es 0x28)
%define COLOR_DASH      0xFF606060  ; la línea central discontinua

; ---------------------------------------------------------------------------
; El programa
; ---------------------------------------------------------------------------
_main:
_frame:
    call  _draw
    wait                            ; dormir hasta que empiece el siguiente fotograma
    jmp   _frame

; _draw: borra la pantalla y dibuja la pista. Conserva todos los registros.
_draw:
    push  R0
    CLEAR COLOR_BG                  ; (usa R0)
    call  _draw_court
    pop   R0
    ret

; _draw_court: una línea central discontinua, trazos de 4 x 12 píxeles cada 24 píxeles.
; Conserva todos los registros.
_draw_court:
    PUSHALL R0, R1, R2, R3, R4
    mov   R1, 0                     ; R1 = y del trazo
_draw_court_loop:
    mov   R0, 318                   ; x
    mov   R2, 4                     ; ancho
    mov   R3, 12                    ; alto
    mov   R4, COLOR_DASH
    call  _fill_rect                ; (conserva R1, así que la y sobrevive)
    iadd  R1, 24
    mov   R0, R1
    ilt   R0, SCREEN_H              ; ¿sigue en la pantalla?
    jt    R0, _draw_court_loop
    POPALL R0, R1, R2, R3, R4
    ret

%include "../../lib/draw.asm"
```

Qué está pasando:

* `%include "../../lib/hw.inc"` trae los nombres y las macros que comparten
  todos los ejemplos ([capítulo 6](06-preprocessor-and-macros.es.md#una-biblioteca-de-juego)):
  `SCREEN_W`, `SCREEN_H`, `COLOR_WHITE` y macros como `CLEAR`. Va al principio
  porque no contiene código. `%include <v32as.inc>` es una de las bibliotecas
  que vienen con v32as; aporta `PUSHALL` y `POPALL`. `%title` y `%version` van a
  la definición del cartucho
  ([capítulo 5](05-build-pipeline.es.md#las-directivas-de-cartucho)).
* Los dos `%define` son colores. Son palabras de 32 bits en el orden
  `0xAABBGGRR`: alfa, azul, verde, rojo. El canal rojo es el byte *bajo*, lo
  que sorprende a quien está acostumbrado a `#RRGGBB`. `0xFF281810` es opaco,
  con azul `0x28`, verde `0x18` y rojo `0x10`: un azul oscuro.
* **`_main` es la primera palabra del programa.** La CPU empieza en la primera
  palabra del cartucho, así que el punto de entrada tiene que ir primero, y los
  archivos que solo contienen rutinas (`draw.asm`, que contiene `_fill_rect`)
  se incluyen al final, después del código que se ejecuta a continuación de
  `_main`.
* `_frame` / `wait` / `jmp _frame` es todo el bucle de fotogramas.
  `call _draw` vuelve aquí cuando termina; `wait` termina el fotograma.
* `CLEAR` es una macro que escribe el color de borrado en `GPU_ClearColor` y la
  orden `ClearScreen` en `GPU_Command` (así que necesita un registro auxiliar,
  `R0`, y por eso `_draw` lo guarda).
* **`_fill_rect`** dibuja un rectángulo relleno sin ninguna textura propia:
  `R0` = x, `R1` = y, `R2` = ancho, `R3` = alto, `R4` = color. Usa el truco
  del [capítulo 8](08-graphics.es.md#rectángulos): la textura de la BIOS tiene una
  región blanca de un píxel, y dibujarla con zoom al tamaño que pides, tintada
  con el color, da un rectángulo. Compáralo con `rectfill(x1, y1, x2, y2)` de la
  versión en Lua: allí las esquinas son inclusivas, aquí pasas un ancho y un
  alto, que es más sencillo (un trazo de 4 x 12 es `4`, `12`).
* La línea discontinua es un bucle: `R1` es la y del siguiente trazo y aumenta
  de 24 en 24 hasta que sale de la pantalla. Como `_fill_rect` conserva todos
  los registros, `R1` sigue igual después de la llamada, y el bucle no tiene
  que guardarlo. Es la primera vez que la convención de registros da sus
  frutos.
* `ilt R0, SCREEN_H` pone `1` en `R0` si `R0 < 360`, y `0` si no; `jt` salta si
  eso es verdadero. No hay indicadores: una comparación escribe su respuesta en
  su primer registro, y `jt`/`jf` comprueban un registro ([capítulo
  4](04-assembly-essentials.es.md#decisiones-y-bucles)).

**Ahora deberías ver** una pantalla azul oscuro con una línea gris discontinua
en el centro y nada en movimiento. Es el modelo de fotograma funcionando: el
código se ejecuta 60 veces por segundo y redibuja la misma imagen cada vez.

## Paso 2: las palas y dos mandos

Ahora divide el fotograma en dos tareas, `_update` y `_draw`, y añade las
palas. Primero, las constantes nuevas:

```asm
%define PADDLE_W        10
%define PADDLE_H        64
%define PADDLE_SPEED    6           ; píxeles por fotograma
%define MARGIN          24
%define LEFT_X          MARGIN
%assign RIGHT_X         SCREEN_W - MARGIN - PADDLE_W
%assign PADDLE_MAX_Y    SCREEN_H - PADDLE_H
%assign PADDLE_START_Y  (SCREEN_H - PADDLE_H) / 2
```

`%assign` calcula un número *en ese momento*, en el preprocesador, a partir de
otras definiciones: `RIGHT_X` pasa a ser `606`, `PADDLE_MAX_Y` pasa a ser `296`.
Un simple `%define RIGHT_X SCREEN_W - MARGIN - PADDLE_W` no funcionaría,
porque solo pega el texto `640 - 24 - 10` allí donde se usa, y el ensamblador
no hace aritmética. (Pruébalo: `mov R0, 640 - 24` es un error de sintaxis).

### Variables en RAM

La versión en Lua tiene variables globales (`paddle_y = { 148, 148 }`). En
ensamblador, una variable es **una palabra de RAM a la que has dado un
nombre**. La RAM son 4M palabras a partir de la dirección `0x00000000`; la pila
empieza en lo más alto, `0x003FFFFF`, y crece hacia abajo, así que un puñado de
variables en la parte baja están a salvo. Las direcciones cuentan **palabras**,
no bytes: la dirección de una variable es el número de la palabra.

```asm
%define V_PADDLE_Y      0x00        ; [2] borde superior de cada pala, en píxeles (índice = jugador 0 o 1)
```

Un `%define` es toda la declaración: no hay reserva de memoria, el nombre es
simplemente el número `0x00`. Se lee y se escribe con corchetes:

```asm
    mov   R0, [V_PADDLE_Y]          ; R0 = la palabra de la dirección 0
    mov   [V_PADDLE_Y], R0          ; la palabra de la dirección 0 = R0
```

`V_PADDLE_Y` contiene dos palabras, una por jugador, así que es un **array** a
todos los efectos salvo el nombre, y el segundo elemento está en la dirección
1. Dos formas de llegar a un elemento:

* con un **índice en registro**: `mov R3, [R0+V_PADDLE_Y]` lee el elemento `R0`
  (el número `V_PADDLE_Y` a secas es el desplazamiento, cosa que
  `[reg+number]` permite);
* con un **índice fijo**: la dirección `V_PADDLE_Y + 1` la tiene que calcular el
  preprocesador, así que escribe `[%eval(V_PADDLE_Y + 1)]`. Escribir
  `[V_PADDLE_Y+1]` falla, porque tras la expansión el ensamblador ve
  `[0x00+1]`: `error: syntax error, unexpected "'+'", expecting "']'"`.

> [!IMPORTANT]
> Una variable no tiene valor hasta que tu código se lo da. El cartucho es un
> programa y sus datos en ROM; nada precarga la RAM a partir de él (no hay una
> sección `.data` como en C), así que un programa no debe depender de lo que
> contenía la RAM cuando empezó. `_init` se encarga de eso, y **toda variable
> que lee el juego la escribe `_init` (o algo a lo que llama `_init`) antes de
> leerla por primera vez**. En Lua, las asignaciones globales del principio del
> archivo hacen ese mismo trabajo, y el compilador las convierte justo en este
> tipo de código.

```asm
; _init: da a cada variable su valor inicial. Conserva todos los registros.
_init:
    push  R0
    mov   R0, PADDLE_START_Y
    mov   [V_PADDLE_Y], R0
    mov   [%eval(V_PADDLE_Y + 1)], R0   ; el ensamblador no tiene "V_PADDLE_Y + 1"; %eval genera el número
    pop   R0
    ret
```

### Leer el mando

Los botones de cada mando son puertos de E/S, que se leen con `in`
([capítulo 9](09-input.es.md#qué-devuelve-una-lectura)). Escribir el número de mando en
`INP_SelectedGamepad` elige qué mando describen los demás puertos, y un puerto
se lee como un **número de fotogramas con signo**: positivo mientras el botón
está mantenido, cero o negativo en otro caso. Así que "mantenido" es "mayor que
cero", que es lo que hace la macro `HELD` de `hw.inc`:
`HELD R1, INP_GamepadUp` lee el puerto en `R1` y lo convierte en `1` o `0`.

```asm
; _read_dir: R0 = número de mando (0 o 1)  ->  R0 = -1 (Up), 0 o +1 (Down)
_read_dir:
    push  R1
    out   INP_SelectedGamepad, R0
    mov   R0, 0
    HELD  R1, INP_GamepadUp         ; R1 = 1 mientras Up está mantenido
    isub  R0, R1
    HELD  R1, INP_GamepadDown
    iadd  R0, R1
    pop   R1
    ret
```

Este es un caso en el que el ensamblador es más limpio que Lua: Up es `-1` y
Down es `+1`, así que la dirección es `down - up` y no hace falta ningún `if`.
En Lua era `if btn(2, pad) then dir = dir - 1 end` dos veces. Un mando que no
está conectado se lee como no pulsado, así que el jugador 2 simplemente no se
mueve si no hay un segundo mando. Ten en cuenta que `INP_SelectedGamepad` es
estado global: quien lee un mando lo selecciona antes (`_read_dir` lo hace;
`_update_title` usa `SELECT_PAD`), y nunca da por buena la selección de un
fotograma anterior.

### Mover y limitar

```asm
; _move_paddle: R0 = jugador (0 o 1), R1 = dirección (-1, 0, +1), R2 = velocidad.
; Mueve la pala y la mantiene en la pantalla. Conserva todos los registros.
_move_paddle:
    push  R3
    push  R4
    mov   R4, R1
    imul  R4, R2                    ; R4 = distancia = dirección * velocidad
    mov   R3, [R0+V_PADDLE_Y]       ; R3 = la y de la pala ([reg+number] = elemento del array)
    iadd  R3, R4
    imax  R3, 0                     ; limitar: no por encima del borde superior ...
    imin  R3, PADDLE_MAX_Y          ; ... ni por debajo del inferior
    mov   [R0+V_PADDLE_Y], R3
    pop   R4
    pop   R3
    ret
```

La nueva `y` es la antigua más `dirección * velocidad`, y luego viene la
**limitación**: la `y` de la pala es su borde superior, así que el mayor valor
razonable es `SCREEN_H - PADDLE_H`. Lua necesitaba una función auxiliar con dos
`if`; aquí son dos instrucciones, `imax` (no menor que 0) e `imin` (no mayor que
296). `[R0+V_PADDLE_Y]` es el elemento del array correspondiente al jugador de
`R0`, tanto para leer como para escribir.

### Actualizar y dibujar

```asm
; _update_paddles: los dos jugadores humanos. Conserva todos los registros.
_update_paddles:
    PUSHALL R0, R1, R2
    mov   R0, 0                     ; jugador 0 = mando 0
    call  _read_dir
    mov   R1, R0
    mov   R0, 0
    mov   R2, PADDLE_SPEED
    call  _move_paddle
    mov   R0, 1                     ; jugador 1 = mando 1
    call  _read_dir
    mov   R1, R0
    mov   R0, 1
    mov   R2, PADDLE_SPEED
    call  _move_paddle
    POPALL R0, R1, R2
    ret
```

```asm
; _update: un fotograma de lógica de juego. Conserva todos los registros.
_update:
    call  _update_paddles
    ret
```

```asm
; _draw: borra la pantalla y lo dibuja todo. Conserva todos los registros.
_draw:
    push  R0
    CLEAR COLOR_BG                  ; (usa R0)
    call  _draw_court
    call  _draw_paddles
    pop   R0
    ret
```

```asm
; _draw_paddles: dos barras blancas. Conserva todos los registros.
_draw_paddles:
    PUSHALL R0, R1, R2, R3, R4
    mov   R2, PADDLE_W
    mov   R3, PADDLE_H
    mov   R4, COLOR_WHITE
    mov   R0, LEFT_X
    mov   R1, [V_PADDLE_Y]
    call  _fill_rect                ; (conserva R2..R4, así que se fijan una sola vez)
    mov   R0, RIGHT_X
    mov   R1, [%eval(V_PADDLE_Y + 1)]
    call  _fill_rect
    POPALL R0, R1, R2, R3, R4
    ret
```

`_draw_paddles` fija `R2`, `R3` y `R4` una sola vez, porque `_fill_rect` los
devuelve sin cambios. Y, como en Lua, una pala en `y` cubre de `y` a
`y + PADDLE_H - 1`; la forma ancho/alto de `_fill_rect` elimina el error clásico
de "un píxel de más" de las esquinas inclusivas.

**Ahora deberías ver** dos barras blancas a la izquierda y a la derecha. Up y
Down en el mando 0 mueven la izquierda; en el mando 1, la derecha. Se detienen
en los bordes superior e inferior de la pantalla. (Probado: mantener Up en el
mando 0 y Down en el mando 1 durante 11 fotogramas movió las palas de 148 a 82
y a 214; si se mantiene lo suficiente, la derecha se detiene en 296).

## Paso 3: una pelota que rebota en las paredes

Añade una pelota con una posición y una velocidad en píxeles por fotograma. En
este paso se encuentran los dos tipos de número de la máquina.

### Enteros y flotantes

Un registro no son más que 32 bits; no sabe si contiene un entero o un
flotante. **Tú** decides, con la instrucción que usas: `iadd` suma dos enteros,
`fadd` suma dos flotantes. Pásale un flotante a `iadd` y sumará los patrones de
bits, que rara vez es lo que querías, y el ensamblador no puede avisarte. La
única ayuda que da: un *literal* flotante se convierte en su patrón de bits, y
las instrucciones enteras lo rechazan:

```text
g.asm:2:15: error: an integer is required here, not a float
```

Para `mov R0, 5.0` el ensamblador escribe el patrón de bits del flotante en la
instrucción (`v32as -T` lo muestra):

```text
$ v32as -T f.asm            # mov R0, 5.0 ; mov R1, 5 ; fadd R0, 0.4
instruction: 0x4E000000
immediate:   0x40A00000
-----------------------
instruction: 0x4E200000
immediate:   0x00000005
-----------------------
instruction: 0xBE000000
immediate:   0x3ECCCCCD
...
```

`5.0` es `0x40A00000` y `5` es `0x00000005`: el mismo `mov`, dos números
distintos. Las instrucciones flotantes (`fadd`, `fsub`, `fmul`, `fdiv`, `fmin`,
`fmax`, `fgt`, `flt`...) aceptan un número entero como inmediato y lo
convierten (`fadd R0, 1` suma `1.0`), pero solo ellas. Las instrucciones de
conversión son `cif` (de entero a flotante) y `cfi` (de flotante a entero,
**truncando**).

Así que este es el reparto que usa este juego, y es una buena regla para
cualquier juego:

| Qué | Se guarda como | Por qué |
|---|---|---|
| posiciones y velocidades de las palas, puntuaciones, estado, temporizador | enteros | se mueven en píxeles enteros; el código entero es sencillo y exacto |
| la posición, la velocidad y la rapidez de la pelota | flotantes | el ángulo de rebote produce fracciones (`4.23` píxeles por fotograma) |
| todo lo que se le da a la GPU (x, y, ancho, alto) | enteros, píxeles enteros | `cfi` convierte la pelota a la salida |

La versión en Lua no tenía que pensar en esto: todo número de Lua es un
flotante. Aquí el coste es un poco de cuidado, y la ganancia es que la mitad
entera del juego es aritmética entera sin más.

### La pelota

Constantes y variables nuevas:

```asm
%define BALL_SIZE       10
%define BALL_START_X    %eval((SCREEN_W - BALL_SIZE) / 2.0)   ; flotantes: 315.0 ...
%define BALL_START_Y    %eval((SCREEN_H - BALL_SIZE) / 2.0)   ; ... y 175.0
%define BALL_MAX_X      %eval(float(SCREEN_W - BALL_SIZE))    ; 630.0: la mayor x que cabe
%define BALL_MAX_Y      %eval(float(SCREEN_H - BALL_SIZE))    ; 350.0
```

```asm
%define V_BALL_X        0x02        ; FLOAT: borde izquierdo de la pelota, en píxeles
%define V_BALL_Y        0x03        ; FLOAT: borde superior de la pelota
%define V_BALL_VX       0x04        ; FLOAT: velocidad, en píxeles por fotograma
%define V_BALL_VY       0x05        ; FLOAT
```

(Las variables nuevas siguen a las palas, una palabra cada una, y se marcan
como FLOAT en los comentarios porque nada más en el texto del programa lo dice.
La numeración es simplemente "la siguiente palabra libre"; no importa en qué
orden estén las variables). `_init` da a la pelota sus valores iniciales. Fíjate
en los literales flotantes: `mov R0, BALL_START_X` guarda los bits de `315.0`,
porque `BALL_START_X` lo calculó `%eval` como flotante
(`%eval((SCREEN_W - BALL_SIZE) / 2.0)`; con `2` en lugar de `2.0` sería una
división entera y daría un entero `315`, que *no* es el flotante `315.0`).

```asm
; _init: da a cada variable su valor inicial. Conserva todos los registros.
_init:
    push  R0
    mov   R0, PADDLE_START_Y
    mov   [V_PADDLE_Y], R0
    mov   [%eval(V_PADDLE_Y + 1)], R0   ; el ensamblador no tiene "V_PADDLE_Y + 1"; %eval genera el número
    mov   R0, BALL_START_X          ; un literal flotante: el ensamblador guarda su patrón de bits
    mov   [V_BALL_X], R0
    mov   R0, BALL_START_Y
    mov   [V_BALL_Y], R0
    mov   R0, 5.0
    mov   [V_BALL_VX], R0
    mov   R0, 2.0
    mov   [V_BALL_VY], R0
    pop   R0
    ret
```

De momento la pelota empieza en `(315, 175)` y se mueve `(5, 2)` píxeles por
fotograma.

### Mover la pelota y hacerla rebotar

```asm
; _update_ball: mueve la pelota; de momento rebota en los cuatro bordes.
; Conserva todos los registros.
_update_ball:
    PUSHALL R0, R1, R2
    ; --- eje x: posición += velocidad, y luego rebote ---
    mov   R0, [V_BALL_X]
    mov   R1, [V_BALL_VX]
    fadd  R0, R1
    mov   R2, R0
    flt   R2, 0.0                   ; ¿x < 0?
    jf    R2, _update_ball_not_left
    mov   R0, 0.0                   ; vuelve a colocarla exactamente en el borde ...
    fsgn  R1                        ; ... e invierte la velocidad
    jmp   _update_ball_x_done
_update_ball_not_left:
    mov   R2, R0
    fgt   R2, BALL_MAX_X            ; ¿x > 630?
    jf    R2, _update_ball_x_done
    mov   R0, BALL_MAX_X
    fsgn  R1
_update_ball_x_done:
    mov   [V_BALL_X], R0
    mov   [V_BALL_VX], R1
    ; --- eje y: lo mismo ---
    mov   R0, [V_BALL_Y]
    mov   R1, [V_BALL_VY]
    fadd  R0, R1
    mov   R2, R0
    flt   R2, 0.0
    jf    R2, _update_ball_not_top
    mov   R0, 0.0
    fsgn  R1
    jmp   _update_ball_y_done
_update_ball_not_top:
    mov   R2, R0
    fgt   R2, BALL_MAX_Y
    jf    R2, _update_ball_y_done
    mov   R0, BALL_MAX_Y
    fsgn  R1
_update_ball_y_done:
    mov   [V_BALL_Y], R0
    mov   [V_BALL_VY], R1
    POPALL R0, R1, R2
    ret
```

Lee la parte del eje x como el código de Lua:

```text
ball_x = ball_x + ball_vx
if ball_x < 0 then ball_x = 0; ball_vx = -ball_vx
elseif ball_x > SCREEN_W - BALL_SIZE then ... end
```

* `fadd R0, R1` es `R0 = R0 + R1` para flotantes. `fsgn R1` cambia el signo de un
  flotante (no hay `fneg`; `fsgn` es "invertir el signo de un flotante").
* Una comparación flotante es `flt`, `fgt`, `fle`, `fge`, `feq`, `fne`. Como las
  enteras, escribe `1` o `0` en su **primer** registro, destruyéndolo, y por eso
  el código copia primero la posición (`mov R2, R0`) y compara la copia. Un
  `if ball_y < 0` de Lua son, por tanto, tres instrucciones (copiar, comparar,
  saltar), o dos cuando no necesitas el valor después.
* Cuando la pelota pasa de un borde hacemos dos cosas: volver a colocarla
  exactamente en el borde e invertir la componente de la velocidad. Invertirla
  sin recolocarla puede dejar una pelota rápida fuera de la pared durante un
  fotograma, y luego invertirla una segunda vez.
* `mov R0, 0.0` es lo mismo que `mov R0, 0`: los bits de `0.0` son todos cero.
  Se escribe `0.0` para que quien lo lea vea que es un flotante.
* En ensamblador puro no hay sentencias `if`/`else` estructuradas. Cada decisión
  es una comprobación y un salto a una etiqueta: es la parte más farragosa del
  ensamblador, y las macros `IF`/`ELSE`/`ENDIF` de `control.inc`
  ([capítulo 6](06-preprocessor-and-macros.es.md#macros-de-sentencia)) son la solución
  cuando te molesta. Este tutorial escribe los saltos explícitamente, para que
  veas lo que hace la máquina.

### Dibujar la pelota

```asm
; _draw_ball: la pelota tiene una posición flotante; la GPU quiere píxeles enteros, así que
; se convierte (cfi trunca hacia cero). Conserva todos los registros.
_draw_ball:
    PUSHALL R0, R1, R2, R3, R4
    mov   R0, [V_BALL_X]
    cfi   R0                        ; flotante -> entero
    mov   R1, [V_BALL_Y]
    cfi   R1
    mov   R2, BALL_SIZE
    mov   R3, BALL_SIZE
    mov   R4, COLOR_WHITE
    call  _fill_rect
    POPALL R0, R1, R2, R3, R4
    ret
```

`cfi` trunca hacia cero, así que `306.9` se dibuja en `306`. `_draw` recibe una
línea más, `call _draw_ball`, después de `call _draw_paddles`.

La posición es la **esquina superior izquierda** de la pelota, como la de las
palas. Todos los cálculos de colisión de abajo usan la misma convención, lo que
los mantiene sencillos. La velocidad se suma una vez por fotograma: 5 píxeles
por fotograma son 300 píxeles por segundo, y cruza la pista en algo más de dos
segundos.

**Ahora deberías ver** un cuadrado blanco rebotando por la pantalla sin fin,
pasando por delante de las palas y rebotando en los cuatro bordes. (Una
ejecución de este paso muestreó la posición de la pelota en cinco momentos
distintos: siempre entre `0` y `630` en x y entre `0` y `350` en y, con `vx` y
`vy` siempre `+-5.0` y `+-2.0`).

## Paso 4: colisiones con las palas, ángulos y aceleración

Ha llegado el momento de la primera lógica de juego de verdad. Tres ideas: una
prueba de solapamiento de cajas, una regla para el ángulo con el que sale la
pelota y una velocidad que crece.

### Solapamiento, eje a eje

Dos cajas se solapan exactamente cuando se solapan en **los dos** ejes, y dos
intervalos se solapan cuando cada uno empieza antes de que termine el otro:

```text
        a        a+asize
        |---A----|
             |----B----|
             b        b+bsize        se solapan:  a < b+bsize  y  b < a+asize
```

La versión en Lua tiene una función con ocho argumentos. El ensamblador no
tiene listas de parámetros con nombre y solo un puñado de registros, así que
dividimos la prueba por ejes: una rutina que responde a la pregunta para un
eje, llamada dos veces.

```asm
; _overlap1d: ¿se solapan los intervalos [a, a+asize) y [b, b+bsize)?
;   R0 = a, R1 = asize, R2 = b, R3 = bsize (enteros)   ->   R0 = 1 o 0
; Conserva todos los demás registros.
_overlap1d:
    push  R4
    push  R5
    mov   R4, R2
    iadd  R4, R3                    ; R4 = b + bsize
    mov   R5, R0
    ilt   R5, R4                    ; R5 = (a < b + bsize)
    iadd  R0, R1                    ; R0 = a + asize
    mov   R4, R2
    ilt   R4, R0                    ; R4 = (b < a + asize)
    and   R5, R4                    ; se tienen que cumplir las dos
    mov   R0, R5
    pop   R5
    pop   R4
    ret
```

Tiene cuatro argumentos, en `R0`..`R3`, y la respuesta vuelve en `R0`: un `1` o
un `0`, como produce cualquier comparación. `and` combina las dos respuestas
(el `and` bit a bit de dos valores 0/1 es el *y* lógico). Usar `<` y no `<=`
significa que las cajas que solo se tocan no cuentan.

Esta prueba se hace en **píxeles enteros**, con enteros: la posición flotante
de la pelota se convierte antes con `cfi`. La pala ya es un entero.

### El rebote

Constantes nuevas:

```asm
%define BALL_SPEED_START 5.0        ; píxeles por fotograma (flotantes)
%define BALL_SPEED_MAX   11.0
%define SPEED_STEP       0.4        ; se suma en cada golpe de pala
%define MAX_BOUNCE       0.9        ; radianes: unos 52 grados respecto a la horizontal
%define HALF_PI          %eval(3.14159265358979 / 2)   ; cos(a) = sin(a + HALF_PI)

; dónde queda el borde izquierdo de la pelota tras un golpe: justo fuera de la cara de la pala (flotantes)
%define LEFT_FACE        %eval(float(LEFT_X + PADDLE_W))
%define RIGHT_FACE       %eval(float(RIGHT_X - BALL_SIZE))
; el centro de la pelota puede estar como mucho a esta distancia del centro de la pala y aún tocarla
%define HIT_RANGE        %eval(PADDLE_H / 2.0 + BALL_SIZE / 2.0)
%define PADDLE_HALF      %eval(PADDLE_H / 2)          ; 32 (un entero)
%define BALL_HALF        %eval(BALL_SIZE / 2.0)       ; 5.0 (un flotante)
```

* `HALF_PI` está ahí por una instrucción que *falta*: Vircon32 tiene `sin`,
  `acos` y `atan2`, pero no `cos`. La identidad `cos(a) = sin(a + pi/2)` cubre
  el hueco. `%eval(3.14159265358979 / 2)` lo calcula el preprocesador y da
  `1.5707964`.
* **Las unidades de `sin` son radianes**, como dice `asmref`
  ([`sin`](../asmref.es.md#sin): "will interpret its argument in radians"), así
  que `MAX_BOUNCE` son `0.9` radianes, unos 52 grados. No hace falta ninguna
  conversión: la misma constante que en la versión en Lua, el mismo
  significado que `math.sin`/`math.cos`.
* `LEFT_FACE` y `RIGHT_FACE` son la x donde acaba el borde izquierdo de la
  pelota tras un golpe, justo fuera de la pala: `24 + 10 = 34.0` y
  `606 - 10 = 596.0`. Son flotantes, porque se guardarán en la posición
  flotante de la pelota.

Y la rutina en sí:

```asm
; _bounce_off_paddle: R0 = jugador (0 = pala izquierda, 1 = pala derecha).
; Si la pelota va hacia esa pala y la toca, la devuelve con un ángulo que depende de
; dónde ha caído, y la acelera. Conserva todos los registros.
_bounce_off_paddle:
    PUSHALL R0, R1, R2, R3, R4, R5, R6, R7
    mov   R4, LEFT_X                ; R4 = x de esta pala
    mov   R5, 1.0                   ; R5 = dirección en la que sale la pelota (flotante)
    mov   R6, LEFT_FACE             ; R6 = adónde va la x de la pelota tras el golpe (flotante)
    jf    R0, _bounce_picked        ; jugador 0: estos son los correctos
    mov   R4, RIGHT_X
    mov   R5, -1.0
    mov   R6, RIGHT_FACE
_bounce_picked:
    mov   R7, R0                    ; R7 = jugador (R0 hace falta ahora para los argumentos)
    ; solo una pelota que va hacia esta pala puede golpearla
    mov   R1, [V_BALL_VX]
    fmul  R1, R5
    fgt   R1, 0.0                   ; vx * dir > 0: ya se está alejando
    jt    R1, _bounce_done
    ; solapamiento en x ...
    mov   R0, [V_BALL_X]
    cfi   R0                        ; las colisiones se prueban en píxeles enteros
    mov   R1, BALL_SIZE
    mov   R2, R4
    mov   R3, PADDLE_W
    call  _overlap1d
    jf    R0, _bounce_done
    ; ... y en y
    mov   R0, [V_BALL_Y]
    cfi   R0
    mov   R1, BALL_SIZE
    mov   R2, [R7+V_PADDLE_Y]
    mov   R3, PADDLE_H
    call  _overlap1d
    jf    R0, _bounce_done
    ; --- un golpe. ¿Dónde ha caído? -1.0 = borde superior de la pala, +1.0 = borde inferior ---
    mov   R0, [V_BALL_Y]
    fadd  R0, BALL_HALF             ; la y del centro de la pelota
    mov   R1, [R7+V_PADDLE_Y]
    iadd  R1, PADDLE_HALF           ; la y del centro de la pala, un entero ...
    cif   R1                        ; ... convertido en flotante
    fsub  R0, R1
    fdiv  R0, HIT_RANGE
    fmax  R0, -1.0                  ; limitar a -1.0 .. +1.0
    fmin  R0, 1.0
    fmul  R0, MAX_BOUNCE            ; R0 = el ángulo, en radianes
    ; --- más rápido ---
    mov   R1, [V_BALL_SPEED]
    fadd  R1, SPEED_STEP
    fmin  R1, BALL_SPEED_MAX
    mov   [V_BALL_SPEED], R1
    ; --- nueva velocidad: vy = rapidez * sin(ángulo), vx = dir * rapidez * cos(ángulo) ---
    mov   R2, R0
    sin   R2
    fmul  R2, R1
    mov   [V_BALL_VY], R2
    fadd  R0, HALF_PI               ; cos(a) = sin(a + pi/2): no hay instrucción cos
    sin   R0
    fmul  R0, R1
    fmul  R0, R5
    mov   [V_BALL_VX], R0
    mov   [V_BALL_X], R6            ; fuera de la pala, para que no pueda golpearla otra vez
_bounce_done:
    POPALL R0, R1, R2, R3, R4, R5, R6, R7
    ret
```

Por qué está escrita así:

* **Presupuesto de registros.** La rutina necesita: el jugador, la x de la pala,
  la dirección, la x "tras el golpe", cuatro registros de argumentos para
  `_overlap1d` y registros auxiliares. Son ocho registros, `R0`..`R7`, y todos se
  guardan al entrar con `PUSHALL` y se restauran al salir. Esta es la principal
  diferencia entre el ensamblador y Lua: una función de Lua tiene tantas
  variables locales con nombre como quiera; aquí cada valor tiene un registro o
  vive en RAM, y tú decides cuál. Cada llamada a `_overlap1d` se hace con sus
  argumentos cargados en `R0`..`R3`, así que los valores que queremos conservar
  (`R4`, `R5`, `R6`, `R7`) están en registros que `_overlap1d` no toca.
* **Constantes por jugador.** `R4`/`R5`/`R6` empiezan como la x, la dirección y
  la cara de la pala izquierda; `jf R0, _bounce_picked` (jugador 0: `R0` es
  falso) salta por encima de las tres líneas que los sobrescriben con los
  valores de la pala derecha. Compáralo con el `if player == 2` de Lua.
* **Solo cuando se acerca.** Una pala solo puede golpear una pelota que viaja
  hacia ella. `vx * dir > 0` significa "la pelota ya se está alejando", así que
  la rutina salta a `_bounce_done` antes de comprobar nada. Esto evita que una
  pelota que sigue solapada con la pala durante un fotograma rebote dos veces.
  `R5` vale `+1.0` para la pala izquierda y `-1.0` para la derecha, así que
  `fmul R1, R5` convierte "alejándose" en un número positivo para ambas.
* **El ángulo según dónde cae.** `rel` es la distancia del centro de la pelota
  al centro de la pala, dividida por `HIT_RANGE` (`32 + 5 = 37`) para que los
  extremos de la pala den `-1.0` y `+1.0`, y luego limitada con `fmax`/`fmin`
  (los gemelos flotantes de `imax`/`imin`). El ángulo de salida es
  `rel * MAX_BOUNCE`: justo en el centro es una devolución plana, los extremos la
  mandan a unos 52 grados. Es la decisión de sensación de juego más importante
  de Pong; es lo que permite al jugador apuntar.
* **La rapidez y la dirección van por separado.** La rapidez es un número en
  `V_BALL_SPEED`, y la velocidad se reconstruye a partir de ella con el ángulo:
  `vy = speed * sin(angle)` y `vx = dir * speed * cos(angle)`. La rapidez total
  es la misma para cualquier ángulo, y la aceleración es una línea (`fadd` y
  luego `fmin`, con tope).

  | `rel` | ángulo (rad) | `sin` | `cos` | a rapidez 5.4: `vx`, `vy` |
  |---:|---:|---:|---:|---|
  | 0.0 (centro) | 0.00 | 0.000 | 1.000 | 5.40, 0.00 |
  | 0.5 | 0.45 | 0.435 | 0.900 | 4.86, 2.35 |
  | 1.0 (borde) | 0.90 | 0.783 | 0.622 | 3.36, 4.23 |

  (Una partida midió exactamente este tipo de resultado: tras un golpe con la
  rapidez en 5.4, la pelota tenía `vx = 3.656` y `vy = -3.974`, y
  `sqrt(3.656^2 + 3.974^2)` es 5.40).
* **El tope evita el efecto túnel.** Una pelota que se mueve en un fotograma más
  que el grosor de aquello con lo que choca puede saltárselo. La pelota y la
  pala tienen 10 píxeles de grosor cada una, así que el solapamiento ocurre en
  cualquier punto de una ventana de 20 píxeles; con una rapidez máxima de 11
  píxeles por fotograma, la pelota no puede saltársela. Si subes
  `BALL_SPEED_MAX` por encima de 19, más o menos, necesitas una prueba más
  inteligente.
* **Sacar la pelota.** Guardar `R6` (la cara de la pala) en `V_BALL_X` deja la
  pelota limpiamente fuera de la pala, fuera cual fuera la profundidad a la que
  hubiera llegado.

`_update_ball` la llama, después de las pruebas de las paredes, para los dos
jugadores:

```asm
    ; --- palas ---
    mov   R0, 0
    call  _bounce_off_paddle
    mov   R0, 1
    call  _bounce_off_paddle
    POPALL R0, R1, R2
    ret
```

(La variable `V_BALL_SPEED` es nueva, y `_init` guarda en ella
`BALL_SPEED_START`).

**Ahora deberías ver** la pelota devuelta por las dos palas, con ángulos más
pronunciados cuanto más lejos del centro cae, y cada vez más rápida con cada
golpe. Todavía rebota en los bordes izquierdo y derecho (eso lo arreglamos a
continuación), así que una pelota fallada simplemente vuelve. (Comprobado en
v32sim manteniendo las palas en la trayectoria de la pelota y leyendo
`V_BALL_SPEED`: pasó de 5.0 a 5.4 en el primer golpe y a 5.8 en el segundo).

## Paso 5: estados, saque y puntuación

Un juego de verdad es más que una pelota: tiene una pantalla de título, una
pausa antes de cada saque, un momento para ver la puntuación y un final. La
forma limpia de gestionarlo es una **máquina de estados**: una variable dice
qué está haciendo el juego ahora, y cada estado tiene su propio código de
actualización ([capítulo 7](07-game-loop-and-timing.es.md#máquinas-de-estados)).

```mermaid
stateDiagram-v2
    [*] --> Title
    Title --> Serve: START
    Serve --> Play: tras 60 fotogramas
    Play --> Point: la pelota sale de la pista
    Point --> Serve: tras 60 fotogramas
    Play --> Over: un jugador llega a 7
    Over --> Title: START
```

Los estados son números con nombre, y hay tres variables nuevas para el
estado, el temporizador y el ganador:

```asm
%define WIN_SCORE       7
%define SERVE_DELAY     60          ; fotogramas que la pelota espera en el centro
%define POINT_DELAY     60          ; fotogramas para ver la puntuación tras un punto

%define STATE_TITLE     0           ; estos números indexan _update_table de abajo: mantenlos sincronizados
%define STATE_SERVE     1
%define STATE_PLAY      2
%define STATE_POINT     3
%define STATE_OVER      4
```

```asm
%define V_STATE         0x07        ; STATE_TITLE ... STATE_OVER
%define V_TIMER         0x08        ; fotogramas transcurridos en el estado actual
%define V_WINNER        0x09        ; 1 o 2 una vez terminada la partida
%define V_SERVE_DIR     0x0A        ; +1: saque a la derecha, -1: a la izquierda
%define V_SCORE         0x0B        ; [2] puntos de cada jugador
```

`V_TIMER` cuenta los fotogramas desde que empezó el estado. Una pausa de dos
segundos es `if timer >= 120`; no hace falta ningún reloj. Entrar en un estado
lo reinicia:

```asm
; _set_state: R0 = el nuevo estado. Reinicia el temporizador del estado. Conserva todos los registros.
_set_state:
    push  R1
    mov   [V_STATE], R0
    mov   R1, 0
    mov   [V_TIMER], R1
    pop   R1
    ret
```

### Una tabla de saltos en lugar de una cadena de `if`

La versión en Lua despacha con `if state == STATE_TITLE then ... elseif ...`.
Eso también funciona en ensamblador (comparar, saltar, comparar, saltar...),
pero hay una herramienta más limpia: una **tabla de saltos**. Una tabla en ROM
contiene las *direcciones* de las cinco rutinas de actualización, en el orden de
los números de estado; el número de estado es el índice; y `call R1` llama a la
dirección contenida en un registro.

```asm
; _update: un fotograma de lógica de juego: cuenta el fotograma y luego ejecuta la rutina
; del estado actual a través de una tabla de saltos. Conserva todos los registros.
_update:
    PUSHALL R0, R1
    mov   R0, [V_TIMER]
    iadd  R0, 1
    mov   [V_TIMER], R0
    mov   R0, [V_STATE]
    mov   R1, _update_table         ; dirección de la tabla
    iadd  R1, R0                    ; dirección de la entrada de este estado
    mov   R1, [R1]                  ; la entrada: la dirección de una rutina
    call  R1
    POPALL R0, R1
    ret

; una palabra por estado, en el orden de los números STATE_
_update_table:
    pointer _update_title, _update_serve, _update_play, _update_point, _update_over
```

* `pointer` es la directiva de datos que guarda, una palabra por nombre, la
  dirección de una etiqueta. La tabla son cinco palabras en ROM.
* `mov R1, _update_table` carga la *dirección* de la tabla (una etiqueta usada
  como valor es su dirección); `iadd R1, R0` avanza hasta la entrada de este
  estado; `mov R1, [R1]` lee la entrada, que es a su vez una dirección;
  `call R1` la llama. Cuatro instrucciones para despachar, sea cual sea el número
  de estados. (`iadd R1, _update_table` no se ensambla: una etiqueta la aceptan
  `mov` y los saltos, pero no como operando de `iadd`).
* El precio: **nada comprueba el número**. Si `V_STATE` llegara a valer `7`, la
  CPU leería lo que haya después de la tabla y saltaría allí. El comentario de los
  `%define` de `STATE_` (*estos números indexan `_update_table`: mantenlos
  sincronizados*) es la única protección. Una cadena de `if` cae en un caso por
  defecto inofensivo; una tabla salta a lo desconocido, así que cambia la
  variable de estado solo a través de `_set_state`.

El código de dibujo no usa una tabla: todos los estados dibujan la pista, y la
mayoría comparten las palas, así que son unas pocas comparaciones (ver más
abajo). Una tabla es para cuando los estados hacen cosas *distintas*; una
comparación sirve cuando difieren en un solo sitio.

### El saque

```asm
; _new_game: puntuaciones a 0, palas centradas, dirección de saque aleatoria, pelota en el centro.
; Conserva todos los registros.
_new_game:
    push  R0
    mov   R0, 0
    mov   [V_SCORE], R0
    mov   [%eval(V_SCORE + 1)], R0
    mov   R0, PADDLE_START_Y
    mov   [V_PADDLE_Y], R0
    mov   [%eval(V_PADDLE_Y + 1)], R0
    in    R0, RNG_CurrentValue      ; un número pseudoaleatorio positivo
    imod  R0, 2                     ; 0 o 1 ...
    imul  R0, 2
    isub  R0, 1                     ; ... -> -1 o +1
    mov   [V_SERVE_DIR], R0
    call  _reset_ball
    mov   R0, STATE_SERVE
    call  _set_state
    pop   R0
    ret
```

`_new_game` pone a cero las puntuaciones, centra las palas, elige una dirección
de saque, coloca la pelota en el centro y entra en el estado Serve. Ahora
`_init` la llama y luego fija el estado de título:

```asm
; _init: da a cada variable su valor inicial. Conserva todos los registros.
_init:
    push  R0
    mov   R0, 0
    mov   [V_WINNER], R0
    call  _new_game                 ; puntuaciones, palas, pelota, dirección de saque ...
    mov   R0, STATE_TITLE           ; ... y luego muestra el título en lugar de sacar
    call  _set_state
    pop   R0
    ret
```

**Números aleatorios.** `RNG_CurrentValue` es un puerto de E/S: una lectura da
un número pseudoaleatorio positivo (de 1 a 2147483646) y hace avanzar el
generador, y una escritura lo siembra
([asmref](../asmref.es.md#rng), [capítulo 7](07-game-loop-and-timing.es.md#números-aleatorios)).
Los bits bajos de este tipo de generador son débiles, así que se usa `imod` por
un número pequeño en lugar de `and` con una máscara. Un número de `0` a `n-1` es
`in R0, RNG_CurrentValue` y luego `imod R0, n`; `imod R0, 2`, `imul R0, 2`,
`isub R0, 1` convierte el 0/1 en -1/+1; `imod R0, 7` y luego `isub R0, 3` es el
`math.random(-3, 3)` de Lua.

Tras un reinicio el generador siempre empieza en el mismo valor (1), así que una
partida empezaría siempre igual. La pantalla de título lo siembra con el
contador de fotogramas en el momento en que el jugador pulsa START,
`in R0, TIM_FrameCounter` y luego `out RNG_CurrentValue, R0`, que varía lo
suficiente. (Nuestras pruebas guionizadas pulsan START en un fotograma elegido,
así que son reproducibles).

### La puntuación

Cuando la pelota sale del todo por un lado, el punto es para el *otro*
jugador. Esto sustituye al rebote provisional en los bordes izquierdo y derecho
del paso 3:

```asm
    ; --- totalmente fuera por el borde izquierdo o derecho: puntúa el otro jugador ---
    mov   R0, [V_BALL_X]
    mov   R1, R0
    flt   R1, BALL_OFF_LEFT         ; x + BALL_SIZE < 0
    jf    R1, _update_ball_not_off_left
    mov   R0, 1
    call  _award_point
    jmp   _update_ball_done
_update_ball_not_off_left:
    fgt   R0, BALL_OFF_RIGHT        ; x > 640
    jf    R0, _update_ball_done
    mov   R0, 0
    call  _award_point
_update_ball_done:
    POPALL R0, R1, R2
    ret
```

La prueba `x + BALL_SIZE < 0` es lo mismo que `x < -10`, así que no hay suma:
la constante `BALL_OFF_LEFT` vale `-10.0`, y `BALL_OFF_RIGHT` vale `640.0`.
Ahora, la rutina que puntúa, que también decide quién saca a continuación (el
jugador que *perdió* el punto) y si la partida ha terminado:

```asm
; _award_point: R0 = el jugador que ha puntuado (0 o 1). Conserva todos los registros.
_award_point:
    PUSHALL R0, R1, R2
    mov   R1, [R0+V_SCORE]
    iadd  R1, 1
    mov   [R0+V_SCORE], R1          ; R1 = la nueva puntuación
    mov   R2, R0                    ; R2 = quien ha puntuado
    mov   R0, 1                     ; el perdedor recibe el siguiente saque: ha puntuado el jugador 0,
    jf    R2, _award_dir_set        ; así que se saca hacia la derecha (+1) ...
    mov   R0, -1                    ; ... y si no, hacia la izquierda
_award_dir_set:
    mov   [V_SERVE_DIR], R0
    ilt   R1, WIN_SCORE             ; R1 < 7: la partida sigue
    jt    R1, _award_next
    iadd  R2, 1                     ; en pantalla los jugadores se llaman 1 y 2
    mov   [V_WINNER], R2
    mov   R0, STATE_OVER
    call  _set_state
    jmp   _award_done
_award_next:
    mov   R0, STATE_POINT
    call  _set_state
_award_done:
    POPALL R0, R1, R2
    ret
```

`R0` es el *índice* de quien ha puntuado, 0 o 1 (`[R0+V_SCORE]` es el elemento
del array), mientras que el ganador se guarda como 1 o 2 para el texto en
pantalla; de ahí el `iadd R2, 1`. Llamar a `_set_state` desde dentro de
`_update_ball` es seguro: la variable de estado cambia y el resto del código del
fotograma termina con normalidad; la rutina del nuevo estado se ejecuta a partir
del siguiente fotograma.

El lanzamiento y el reinicio:

```asm
; _reset_ball: pelota en el centro, quieta, con la rapidez de vuelta al valor inicial.
; Conserva todos los registros.
_reset_ball:
    push  R0
    mov   R0, BALL_START_X
    mov   [V_BALL_X], R0
    mov   R0, BALL_START_Y
    mov   [V_BALL_Y], R0
    mov   R0, 0.0
    mov   [V_BALL_VX], R0
    mov   [V_BALL_VY], R0
    mov   R0, BALL_SPEED_START
    mov   [V_BALL_SPEED], R0
    pop   R0
    ret

; _launch_ball: velocidad = dirección de saque * rapidez, y una parte vertical aleatoria de -3.0 a +3.0.
; Conserva todos los registros.
_launch_ball:
    PUSHALL R0, R1
    mov   R0, [V_SERVE_DIR]         ; un entero, -1 o +1
    cif   R0                        ; ... como flotante
    mov   R1, [V_BALL_SPEED]
    fmul  R0, R1
    mov   [V_BALL_VX], R0
    in    R0, RNG_CurrentValue
    imod  R0, 7                     ; 0 .. 6
    isub  R0, 3                     ; -3 .. +3
    cif   R0
    mov   [V_BALL_VY], R0
    POPALL R0, R1
    ret
```

`V_SERVE_DIR` es un entero (`-1` o `+1`), pero la velocidad es un flotante:
`cif` lo convierte antes de multiplicarlo por la rapidez. Mezclar los dos tipos
sin convertir es el fallo que hay que vigilar; cada `cif` de este programa es el
punto donde un entero entra en el mundo de los flotantes, y cada `cfi` es donde
sale.

### Una rutina de actualización por estado

```asm
; ---- una rutina de actualización por estado; cada una conserva todos los registros ----

_update_title:
    push  R0
    SELECT_PAD 0
    PRESSED R0, INP_GamepadButtonStart  ; 1 solo en el fotograma en que baja START
    jf    R0, _update_title_done
    in    R0, TIM_FrameCounter      ; el momento de la pulsación es una buena semilla aleatoria
    out   RNG_CurrentValue, R0
    call  _new_game
_update_title_done:
    pop   R0
    ret

_update_serve:
    push  R0
    call  _update_paddles           ; las palas se mueven mientras la pelota espera
    mov   R0, [V_TIMER]
    ige   R0, SERVE_DELAY
    jf    R0, _update_serve_done
    call  _launch_ball
    mov   R0, STATE_PLAY
    call  _set_state
_update_serve_done:
    pop   R0
    ret

_update_play:
    call  _update_paddles
    call  _update_ball
    ret

_update_point:
    push  R0
    call  _update_paddles
    mov   R0, [V_TIMER]
    ige   R0, POINT_DELAY
    jf    R0, _update_point_done
    call  _reset_ball
    mov   R0, STATE_SERVE
    call  _set_state
_update_point_done:
    pop   R0
    ret

_update_over:
    push  R0
    SELECT_PAD 0
    PRESSED R0, INP_GamepadButtonStart
    jf    R0, _update_over_done
    mov   R0, STATE_TITLE
    call  _set_state
_update_over_done:
    pop   R0
    ret
```

Notas:

* **Pulsado, no mantenido.** `PRESSED R0, INP_GamepadButtonStart` vale `1` solo
  en el primer fotograma en que el botón está pulsado (el puerto lee `1` en ese
  fotograma, `2` en el siguiente...). Para menús y pantallas de "pulsa start" es
  lo que quieres; un botón mantenido pasaría a toda prisa por varias pantallas.
  La prueba de "mantenido" que se usa para las palas es `HELD`.
* Las palas siguen moviéndose en los estados Serve y Point (se llama a
  `update_paddles`), lo que se siente mucho mejor que congelarlas. Over no la
  llama.
* `SELECT_PAD 0` hace que el mando 0 sea el que describen los puertos
  `INP_Gamepad...`. Solo el mando 0 controla los menús.
* Las rutinas de estado conservan *ellas mismas* los registros, como todas las
  demás, así que `_update` puede llamar a cualquiera sin preocuparse de cuál.

### Dibujar según el estado

```asm
; _draw: borra la pantalla y dibuja lo que necesita el estado actual. Conserva todos los registros.
_draw:
    push  R0
    CLEAR COLOR_BG                  ; (usa R0)
    call  _draw_court
    mov   R0, [V_STATE]
    ieq   R0, STATE_TITLE
    jf    R0, _draw_game
    call  _draw_title               ; la pantalla de título no muestra nada más
    jmp   _draw_done
_draw_game:
    call  _draw_paddles
    call  _draw_scores
    mov   R0, [V_STATE]
    ieq   R0, STATE_OVER
    jt    R0, _draw_over_screen
    call  _draw_ball
    jmp   _draw_done
_draw_over_screen:
    call  _draw_over
_draw_done:
    pop   R0
    ret
```

```asm
; _draw_scores: las dos puntuaciones, cerca de la línea central. Conserva todos los registros.
_draw_scores:
    PUSHALL R0, R1, R2
    mov   R0, 260                   ; x
    mov   R1, 16                    ; y
    mov   R2, [V_SCORE]
    call  _print_int                ; (las rutinas de texto están en lib/text.asm)
    mov   R0, 370
    mov   R2, [%eval(V_SCORE + 1)]
    call  _print_int
    POPALL R0, R1, R2
    ret

; _draw_title: conserva todos los registros.
_draw_title:
    PUSHALL R1, R2
    mov   R1, 100
    mov   R2, _str_title
    call  _print_centered
    mov   R1, 220
    mov   R2, _str_press_start
    call  _print_centered
    POPALL R1, R2
    ret

; _draw_over: quién ha ganado y cómo continuar. Conserva todos los registros.
_draw_over:
    PUSHALL R0, R1, R2
    mov   R1, 150
    mov   R2, _str_p1_wins
    mov   R0, [V_WINNER]
    ieq   R0, 1
    jt    R0, _draw_over_text
    mov   R2, _str_p2_wins
_draw_over_text:
    call  _print_centered
    mov   R1, 200
    mov   R2, _str_press_start
    call  _print_centered
    POPALL R0, R1, R2
    ret

; ---------------------------------------------------------------------------
; Datos: las cadenas tienen un carácter por palabra y terminan en una palabra 0
; ---------------------------------------------------------------------------
_str_title:       string "P O N G"
_str_press_start: string "PRESS START"
_str_p1_wins:     string "PLAYER 1 WINS"
_str_p2_wins:     string "PLAYER 2 WINS"
```

* `_print_int` dibuja un entero con signo, `_print_centered` una cadena centrada
  en horizontal (vienen de `lib/text.asm`, incluido después del código, como
  `draw.asm`; usan la fuente de la BIOS, de 10 x 20 píxeles por carácter,
  consulta [texto de la BIOS](../asmref.es.md#texto-de-la-bios) y el
  [capítulo 8](08-graphics.es.md#texto)).
* Una cadena son datos: `string "PRESS START"` escribe una palabra por carácter
  y una palabra cero al final, y la etiqueta es la dirección. Las rutinas reciben
  la dirección en `R2`.
* No hay ningún `print(score[1])` que convierta un número en una cadena en algún
  sitio: `_print_int` recibe el entero y dibuja sus dígitos él mismo, sin usar
  más memoria que la pila. Volveremos sobre esto en el paso 8.
* **El orden de dibujo es el orden de pintura.** La pista se dibuja primero y la
  pelota la última; los dibujos posteriores tapan a los anteriores.

**Ahora deberías ver** una pantalla de título. START (en el mando 0) empieza una
partida: la pelota espera un segundo en el centro y luego sale. Cuando sale por
un borde, sube la puntuación del otro jugador, hay una pausa de un segundo y la
pelota vuelve a sacarse hacia el jugador que acaba de perder el punto. A los 7
puntos se muestra el ganador; START vuelve al título. (Comprobado con un START
guionizado en el fotograma 10: las puntuaciones suben de punto en punto y la
pantalla de Over aparece al llegar a 7).

## Paso 6: un rival controlado por el ordenador

Con un solo humano, la pala derecha necesita a alguien que la maneje. La idea
de una IA sencilla es *jugar como una persona de habilidad limitada*, no
calcular el movimiento perfecto. Constantes nuevas y una variable nueva,
`V_PLAYERS` (1 = contra el ordenador, 2 = dos humanos), que `_init` pone a 1:

```asm
%define AI_SPEED        4           ; el ordenador es un poco más lento que tú
%define AI_DEADZONE     8           ; el ordenador ignora errores así de pequeños (sin temblores)
```

Todo el cerebro del ordenador es una rutina que responde a la misma pregunta que
`_read_dir`: "¿hacia dónde debería moverse esta pala?", como `-1`, `0` o `+1`:

```asm
; _ai_dir: la elección del ordenador para la pala derecha: R0 = -1, 0 o +1, como _read_dir.
; Sigue a la pelota mientras viene hacia él; si no, vuelve poco a poco al centro.
; Conserva todos los demás registros.
_ai_dir:
    push  R1
    push  R2
    mov   R1, %eval(SCREEN_H / 2)  ; objetivo: el centro de la pista (un entero) ...
    mov   R2, [V_BALL_VX]
    fgt   R2, 0.0                   ; ... salvo que la pelota se mueva a la derecha, hacia nosotros
    jf    R2, _ai_have_target
    mov   R1, [V_BALL_Y]
    fadd  R1, BALL_HALF             ; el centro de la pelota (un flotante) ...
    cfi   R1                        ; ... en píxeles enteros
_ai_have_target:
    mov   R2, [%eval(V_PADDLE_Y + 1)]
    iadd  R2, PADDLE_HALF          ; R2 = el centro de nuestra pala
    isub  R1, R2                    ; R1 = cuánto está el objetivo por debajo (negativo: por encima)
    mov   R0, 0                     ; por defecto: quedarse quieta
    mov   R2, R1
    igt   R2, AI_DEADZONE
    jf    R2, _ai_not_down
    mov   R0, 1
    jmp   _ai_done
_ai_not_down:
    ilt   R1, -AI_DEADZONE
    jf    R1, _ai_done
    mov   R0, -1
_ai_done:
    pop   R2
    pop   R1
    ret
```

* Sigue a la pelota **mientras viene hacia él** (`vx > 0`); si no, vuelve poco a
  poco al centro de la pista. El objetivo es la `y` del centro de la pelota, un
  flotante, convertido con `cfi` a píxeles enteros, de modo que el resto de la
  rutina es aritmética entera.
* La **zona muerta** (`AI_DEADZONE` píxeles) evita que la pala tiemble: a menos
  de 8 píxeles del objetivo se queda quieta.
* Se le puede ganar por tres motivos: su velocidad (4) es menor que la de la pala
  (6); sigue la posición *actual* de la pelota, no a dónde llegará; y una pelota
  con mucho ángulo (rapideces cercanas a 11 con un ángulo de 52 grados dan una
  velocidad vertical de unos 8 píxeles por fotograma) es más rápida que ella.
  Ajusta `AI_SPEED` y `AI_DEADZONE` a tu gusto.

Como `_ai_dir` devuelve el mismo valor que `_read_dir`, el código de la pala no
nota la diferencia; `_update_paddles` solo elige de dónde sale el número y qué
velocidad usar:

```asm
; _update_paddles: el jugador 0 es siempre humano; el jugador 1 es humano o el ordenador.
; Conserva todos los registros.
_update_paddles:
    PUSHALL R0, R1, R2
    mov   R0, 0                     ; jugador 0 = mando 0
    call  _read_dir
    mov   R1, R0
    mov   R0, 0
    mov   R2, PADDLE_SPEED
    call  _move_paddle
    mov   R0, [V_PLAYERS]
    ieq   R0, 2
    jf    R0, _update_paddles_ai
    mov   R0, 1                     ; dos jugadores: jugador 1 = mando 1
    call  _read_dir
    mov   R2, PADDLE_SPEED
    jmp   _update_paddles_move2
_update_paddles_ai:
    call  _ai_dir                   ; el mismo -1 / 0 / +1 que da _read_dir
    mov   R2, AI_SPEED
_update_paddles_move2:
    mov   R1, R0
    mov   R0, 1
    call  _move_paddle
    POPALL R0, R1, R2
    ret
```

La pantalla de título elige el modo. En `_update_title`, Up o Down lo
alternan:

```asm
_update_title:
    PUSHALL R0, R1
    SELECT_PAD 0
    PRESSED R0, INP_GamepadUp       ; Up o Down eligen el modo
    PRESSED R1, INP_GamepadDown
    or    R0, R1
    jf    R0, _update_title_no_mode
    mov   R0, [V_PLAYERS]
    xor   R0, 3                     ; 1 <-> 2 (en binario 01 <-> 10)
    mov   [V_PLAYERS], R0
_update_title_no_mode:
    PRESSED R0, INP_GamepadButtonStart  ; 1 solo en el fotograma en que baja START
    jf    R0, _update_title_done
    in    R0, TIM_FrameCounter      ; el momento de la pulsación es una buena semilla aleatoria
    out   RNG_CurrentValue, R0
    call  _new_game
_update_title_done:
    POPALL R0, R1
    ret
```

`xor R0, 3` convierte `1` y `2` el uno en el otro: `01` xor `11` es `10`, y
`10` xor `11` es `01`. Es la forma en ensamblador del `players = 3 - players`
de Lua. `or R0, R1` combina las dos respuestas 0/1 ("Up o Down"). La pantalla
de título dibuja un marcador junto a la opción actual, y el texto de fin de
partida dice quién ha ganado:

```asm
; _draw_title: el menú de modo, con un marcador junto a la opción actual.
; Conserva todos los registros.
_draw_title:
    PUSHALL R0, R1, R2
    mov   R1, 100
    mov   R2, _str_title
    call  _print_centered
    mov   R0, [V_PLAYERS]
    ieq   R0, 1
    jf    R0, _draw_title_two
    mov   R1, 180
    mov   R2, _str_1p_on
    call  _print_centered
    mov   R1, 210
    mov   R2, _str_2p_off
    call  _print_centered
    jmp   _draw_title_help
_draw_title_two:
    mov   R1, 180
    mov   R2, _str_1p_off
    call  _print_centered
    mov   R1, 210
    mov   R2, _str_2p_on
    call  _print_centered
_draw_title_help:
    mov   R1, 280
    mov   R2, _str_help
    call  _print_centered
    POPALL R0, R1, R2
    ret

; _draw_over: quién ha ganado y cómo continuar. Conserva todos los registros.
_draw_over:
    PUSHALL R0, R1, R2
    mov   R1, 150
    mov   R2, _str_p1_wins
    mov   R0, [V_WINNER]
    ieq   R0, 1
    jt    R0, _draw_over_text
    mov   R2, _str_computer_wins    ; ha ganado el jugador 2: ¿el ordenador o un humano?
    mov   R0, [V_PLAYERS]
    ieq   R0, 1
    jt    R0, _draw_over_text
    mov   R2, _str_p2_wins
_draw_over_text:
    call  _print_centered
    mov   R1, 200
    mov   R2, _str_press_start
    call  _print_centered
    POPALL R0, R1, R2
    ret

; ---------------------------------------------------------------------------
```

**Ahora deberías ver** un menú de modo en la pantalla de título. En el modo de
un jugador, la pala derecha se mueve sola.

![La pantalla de título](images/pong-title.png)

*(Comprobado en v32sim. Un jugador, con la pala humana quieta: la pala derecha
se movió y el ordenador ganó 7-0. En una ejecución más larga (START pulsado en
el fotograma 33 del cartucho) la pelota se devolvió quince veces, alternando
entre las dos palas, con la rapidez subiendo paso a paso hasta el tope de 11.0:
el ordenador juega. Dos jugadores, con `Down` pulsado en la pantalla de título y
el mando 1 manteniendo `Down`: la pala derecha fue hasta 296 y se detuvo).*

## Paso 7: efectos de sonido

El sonido necesita archivos. Los tres efectos los genera un pequeño script que usa
solo la biblioteca estándar de Python, `make_assets.py` (los mismos sonidos que la
versión de Lua; el script es una copia). Lo importante es el formato: la herramienta
de Vircon32 `wav2vircon` espera **WAV de 16 bits a 44100 Hz**, y el script escribe
estéreo con la misma muestra en ambos canales.

```python
def tone(freq_start, freq_end, seconds, volume=0.45, square=True):
    """A short beep whose pitch slides from freq_start to freq_end and
    whose volume fades out linearly.  Returns a list of float samples."""
    ...

if __name__ == "__main__":
    write_wav("paddle.wav", tone(880, 880, 0.07))             # pitido agudo
    write_wav("wall.wav", tone(440, 440, 0.05))               # pitido más grave
    write_wav("score.wav", tone(660, 165, 0.45, square=False))  # tono descendente
```

(El script completo es
[`examples/pong/make_assets.py`](examples/pong/make_assets.py); los tres
archivos generados están incluidos en el repositorio en `examples/pong/assets/`. Hay más
sobre cómo preparar sonidos en el [capítulo 10](10-sound.es.md#preparar-los-sonidos).) En el
código fuente, cada sonido se declara con una directiva `%sound`, que además le da un
número al nombre:

```asm
%sound   SND_PADDLE "../assets/paddle.wav"      ; los números de sonido 0, 1, 2 van en este orden
%sound   SND_WALL   "../assets/wall.wav"
%sound   SND_SCORE  "../assets/score.wav"

; ---------------------------------------------------------------------------
; Constantes
; ---------------------------------------------------------------------------
```

Los números son `0`, `1`, `2`, en orden de aparición, y son lo que se le pasa a la
SPU. Los scripts de compilación convierten cada WAV con `wav2vircon` y enumeran los
resultados en el XML del cartucho; no escribes ni una línea de XML.

### Cómo reproduce un sonido la SPU

La SPU tiene **sonidos** (los recursos de audio del cartucho) y **16
canales** que los reproducen; eliges un canal, le dices qué sonido contiene
y lo pones en marcha ([capítulo 10](10-sound.es.md#el-modelo-de-la-spu); los puertos están en
la [sección SPU de asmref](../asmref.es.md#spu)). `_sfx_play` lo hace para los efectos
de Pong. Recibe el número de sonido en `R0` y lo reproduce una vez en el siguiente de
los canales 1 a 15 (el canal 0 se reserva para la música), de modo que los efectos
pueden solaparse y nunca cortan la música:

```asm
; _sfx_play: R0 = número de sonido. Lo reproduce una vez en el siguiente de los canales 1..15,
; así los efectos pueden solaparse. Conserva todos los registros.
_sfx_play:
    PUSHALL R1, R2
    mov   R1, [V_SFX_CHAN]          ; 0 .. 14
    mov   R2, R1
    iadd  R2, 1                     ; canal 1 .. 15 (el canal 0 se reserva para la música)
    out   SPU_SelectedChannel, R2
    out   SPU_Command, SPUCommand_StopSelectedChannel    ; hay que detener un canal para cambiar su sonido
    out   SPU_ChannelAssignedSound, R0
    out   SPU_SelectedSound, R0
    out   SPU_SoundPlayWithLoop, 0  ; reproducir una vez
    out   SPU_ChannelVolume, 1.0
    out   SPU_ChannelSpeed, 1.0     ; tono normal
    out   SPU_Command, SPUCommand_PlaySelectedChannel
    iadd  R1, 1
    imod  R1, 15                    ; 14 -> 0: el siguiente sonido usa el siguiente canal
    mov   [V_SFX_CHAN], R1
    POPALL R1, R2
    ret
```

Por qué está cada línea:

* `SPU_SelectedChannel` elige el canal al que se refieren los puertos `SPU_Channel...`
  y los comandos que siguen.
* **Primero, detener.** El sonido asignado a un canal solo se puede cambiar mientras el
  canal está *detenido*; en un canal que está sonando, la escritura se ignora sin aviso.
  Nuestro canal puede seguir reproduciendo un efecto anterior, así que lo detenemos y
  luego asignamos.
* `SPU_SelectedSound` y `SPU_SoundPlayWithLoop` configuran el *sonido*; la repetición
  en bucle es una propiedad del sonido que el canal copia al reproducirlo. Decimos
  "sin bucle" cada vez, para que un canal que antes tuvo música en bucle no nos
  dé sorpresas.
* El volumen y la velocidad son **floats** (`1.0` es lo normal), escritos como el patrón
  de bits de un literal float. El volumen por defecto es `0.5`; los efectos usan `1.0`.
* `SPUCommand_PlaySelectedChannel` pone en marcha el sonido; **se oye a partir del
  siguiente fotograma**, porque la SPU produce el sonido de fotograma en fotograma, al
  comienzo de cada uno.
* `imod R1, 15` hace que el contador de canales vaya `0, 1, ... 14, 0, ...`: el
  `sfx.play()` de Lua lleva esa misma cuenta por ti.

Después, una macro, para que cada evento sea una sola línea que no puede alterar ningún
registro (la primera macro de este capítulo; consulta el
[capítulo 6](06-preprocessor-and-macros.es.md#macros-de-sentencia)):

```asm
; PLAY sonido: reproduce un efecto de sonido en el siguiente canal libre. Conserva todos los registros.
%macro PLAY 1
    push  R0
    mov   R0, %1
    call  _sfx_play
    pop   R0
%endmacro
```

y un `PLAY` en cada evento, en los mismos cuatro sitios que en la versión de Lua:

```asm
_update_ball_not_top:
    mov   R2, R0
    fgt   R2, BALL_MAX_Y
    jf    R2, _update_ball_y_done
    mov   R0, BALL_MAX_Y
    fsgn  R1
    PLAY  SND_WALL
```

```asm
    mov   [V_BALL_X], R6            ; fuera de la pala, para que no pueda volver a golpearla
    PLAY  SND_PADDLE
```

```asm
    mov   [R0+V_SCORE], R1          ; R1 = la nueva puntuación
    PLAY  SND_SCORE
```

(y `PLAY SND_WALL` también en la rama de la pared superior). Un efecto de sonido nunca
se repite en bucle; la música usaría `SPU_ChannelLoopEnabled` y puntos de bucle, como
en el capítulo del scroller.

**Ahora deberías oír** un pitido agudo y corto al golpear una pala, un pitido más grave
al rebotar en una pared y un tono descendente al marcar un punto. Una ejecución sin
interfaz (*headless*) no tiene audio, así que la traza de la SPU de v32sim, que registra
cada escritura en los puertos de la SPU por fotograma, muestra lo que se reprodujo:

```sh
$ v32sim -B StandardBios.v32 -q -r -x --fast --seed=1 --fixed-clock --max-frames=1500 \
         --spu-trace=pong.spu --input='Start@20-21' bin/pong.v32
$ v32sim --trace-dump=pong.spu | awk '/^F /{f=$2} f==386'
F 386
W 0x303 SPU_SelectedChannel = 0x00000001 (1)
W 0x300 SPU_Command = 0x00000032 (50)
W 0x309 SPU_ChannelAssignedSound = 0x00000000 (0)
W 0x302 SPU_SelectedSound = 0x00000000 (0)
W 0x305 SPU_SoundPlayWithLoop = 0x00000000 (0)
W 0x30A SPU_ChannelVolume = 0x3F800000 (1065353216)
W 0x30B SPU_ChannelSpeed = 0x3F800000 (1065353216)
W 0x300 SPU_Command = 0x00000030 (48)
```

Eso es un pitido de pala, en el canal 1, en el fotograma 386 desde el encendido. La
ejecución completa:

```sh
$ v32sim --trace-dump=pong.spu | awk '/SPU_ChannelAssignedSound/ && $NF!="(-1)" {n[$NF]++} END {for (s in n) print "sound", s, "x", n[s]}' | sort
sound (0) x 5
sound (1) x 1
sound (2) x 4
```

El sonido 0 (la pala) cinco veces, el sonido 1 (la pared) una vez, el sonido 2 (el
punto) cuatro veces, y los canales usados, en orden, fueron 1, 2, 3 ... 10: cada efecto
en el canal siguiente. (Las escrituras de `-1` que se filtraron son el propio sonido
de arranque de la BIOS).

## Paso 8: mantenimiento, o dónde vive cada cosa

El programa está completo. El capítulo de Lua termina con "por qué `print(score)` pierde
un poco de memoria": el montón (heap) de Lua es un asignador lineal (*bump allocator*),
`print(number)` crea una cadena y cada cadena permanece hasta el reinicio. **En
ensamblador no hay nada parecido de lo que hablar, y la razón merece unos cuantos
párrafos**, porque es la otra cara de la misma moneda: el runtime del compilador
reservaba cosas por ti; aquí nada reserva memoria, así que debes saber dónde está
todo.

No hay montón ni asignador. Todo lo que tiene el programa es una de estas cosas:

| Tipo | Dónde | En Pong |
|---|---|---|
| variables | RAM, en las direcciones que *tú* les diste con `%define` | las 15 palabras `V_PADDLE_Y` ... `V_SFX_CHAN`, de `0x00000000` a `0x0000000E` |
| la pila | la parte alta de la RAM, `0x003FFFFF`, creciendo hacia abajo | direcciones de retorno de `call`, los registros que tus rutinas guardan con `push`, los dígitos de `_print_int` |
| código | ROM del cartucho, desde `0x20000000`; solo lectura | algo más de 1.100 palabras |
| datos constantes | ROM del cartucho, tras el código; solo lectura | `_update_table`, las cadenas |
| texturas y sonidos | fuera del espacio de direcciones de la CPU: la consola los carga en la memoria propia de la GPU y la SPU, y se usan por número | los tres sonidos, `0`, `1`, `2`; ninguna textura (la fuente y el píxel blanco vienen de la BIOS) |

Entonces, ¿qué pasa con los sitios donde `print(score)` perdía memoria?

* **Los dígitos de la puntuación.** `_print_int` separa el número en dígitos con `imod`
  e `idiv` y los guarda con `push`, luego los saca con `pop` mientras dibuja, así que la
  pila termina exactamente donde empezó. No hay ninguna cadena en la RAM. El arreglo de
  Lua (una tabla de literales de dígitos) no hace falta porque el problema nunca
  existió; el precio fue escribir el bucle de dígitos una vez, en `lib/text.asm`.
* **Las cadenas** (`"PRESS START"`) son datos `string` en ROM: una palabra por
  carácter, y nada que liberar. Tampoco se pueden modificar: **la ROM es de solo
  lectura**. Un programa que escribe en una falla en el acto, con el error de CPU 1,
  `InvalidMemoryWrite` (un programa de prueba que hacía `mov [R0], R1` con `R0`
  apuntando a una cadena se detuvo con `[v32sim] system error 1 at IP=0x20000004` y
  estado 3 con `-x`; consulta [Errores de CPU](15-debugging.es.md#errores-de-cpu)).
  Todo lo que cambie debe copiarse antes a la RAM ([capítulo 14](14-data-tilemaps-and-saves.es.md#copiar-a-la-ram)).
* **Las variables** miden exactamente lo que escribiste. Nada crece.

### Lo que todavía puede salir mal

No son "fugas", pero sí la misma familia de problemas lentos:

* **Un `push` desequilibrado** al nivel del bucle principal. Una rutina que apila
  más de lo que desapila se cuelga en su `ret` (saca la palabra equivocada como
  dirección de retorno) y se detecta enseguida. Un `push` en el bucle de `_main`, sin
  `pop`, no se colgaría en absoluto: la pila simplemente quedaría una palabra más abajo
  en cada fotograma, bajando poco a poco hacia las variables del fondo de la RAM hasta
  pisarlas (o llegar a su límite, `StackOverflow`). La comprobación es sencilla y vale
  la pena tenerla en una sesión de depuración: el puntero de pila debe ser el mismo al
  principio de cada fotograma. Con v32sim y el programa compilado con `-g`, un archivo
  de comandos se detiene en `_frame` e imprime `SP` (`-g` hace que el ensamblador
  escriba el archivo `.sym` que le da a v32sim los nombres de las etiquetas):

  ```sh
  $ v32as -g --build-scripts -o obj/pong.vbin pong.asm && ./Make.sh
  ```

  `sp.cmd`:

  ```text
  break _frame
  continue
  print SP
  continue
  print SP
  continue
  print SP
  quit
  ```

  ```sh
  $ v32sim -B StandardBios.v32 --fast -q -r -x --seed=1 -C sp.cmd bin/pong.v32
  R15(SP):0x003FFFFF
  R15(SP):0x003FFFFF
  R15(SP):0x003FFFFF
  ```

  `0x003FFFFF` es el valor que tiene SP tras el reinicio: no queda nada en la pila
  entre fotogramas. (El [capítulo 15](15-debugging.es.md#depurar-con-v32sim)
  trata esta herramienta).
* **Una variable que nunca se inicializa** lee lo que hubiera en la RAM. Aquí todas
  las variables se escriben en `_init`.
* **Dos variables en la misma dirección** (una errata en un `%define`) comparten una
  palabra y se corrompen entre sí sin avisar. Mantén el bloque de `%define` en orden,
  una palabra cada uno, como hace el programa.
* **Confundir float y entero.** El error clásico del ensamblador, sin ningún
  diagnóstico. Un `V_BALL_X` leído como entero y usado como coordenada es un número
  enorme. El comentario `FLOAT` junto a la variable es tu única pista.

Esto es lo que contiene la RAM poco después de empezar una partida (v32sim `--dump=15`
tras 640 fotogramas desde el encendido, con START pulsado en el fotograma 20 del
cartucho), decodificado:

| Dirección | Variable | Palabra (con signo) | Significado |
|---|---|---:|---|
| `0x00` | `V_PADDLE_Y` [0] | `148` | borde superior de la pala izquierda |
| `0x01` | `V_PADDLE_Y` [1] | `140` | borde superior de la pala derecha (la movió el ordenador) |
| `0x02` | `V_BALL_X` | `1130758144` | el float `230.0` (`0x43660000`) |
| `0x03` | `V_BALL_Y` | `1129381888` | el float `209.0` |
| `0x04` | `V_BALL_VX` | `-1063256064` | el float `-5.0` (`0xC0A00000`) |
| `0x05` | `V_BALL_VY` | `1073741824` | el float `2.0` |
| `0x06` | `V_BALL_SPEED` | `1084227584` | el float `5.0` |
| `0x07` | `V_STATE` | `2` | `STATE_PLAY` |
| `0x08` | `V_TIMER` | `17` | 17 fotogramas desde que empezó este estado |
| `0x09` | `V_WINNER` | `0` | nadie todavía |
| `0x0A` | `V_SERVE_DIR` | `-1` | el siguiente saque va a la izquierda |
| `0x0B`, `0x0C` | `V_SCORE` | `0`, `1` | la puntuación |
| `0x0D` | `V_PLAYERS` | `1` | contra el ordenador |
| `0x0E` | `V_SFX_CHAN` | `3` | el siguiente sonido usa el canal 4 |

Los floats en la RAM no son más que patrones de 32 bits, por eso se imprimen como
enteros grandes: la máquina no tiene ni idea de qué palabras son floats.

### Lo que cuesta un fotograma

La otra cuestión de mantenimiento es el tiempo. `TIM_CycleCounter` cuenta los ciclos
de CPU usados hasta el momento en el fotograma actual ([asmref](../asmref.es.md#time)).
Compilar el juego con `-D SHOW_CYCLES` añade una superposición de depuración (el bloque
`%ifdef` de `pong.asm`) que lo imprime en la esquina inferior izquierda:

```sh
$ v32as --build-scripts -D SHOW_CYCLES -o obj/pong.vbin pong.asm && ./Make.sh
```

![La superposición de ciclos en la esquina inferior izquierda](images/pong-cycles.png)

La pantalla de título marca unos 519 ciclos y el juego unos 688 (contados hasta el
punto en que se dibuja el número: la actualización y casi todo el dibujo). El
presupuesto por fotograma es de 250.000, así que todo el juego usa bastante menos del
1 % de la CPU. v32sim también puede dar las cifras de una ejecución completa, con
`--frame-stats`:

```sh
$ v32sim -B StandardBios.v32 -q -r -x --fast --seed=1 --fixed-clock --max-frames=1500 \
         --frame-stats=fs.csv --frame-stats-skip=260 --input='Start@20-21' bin/pong.v32
[frame-stats] 1240 frames (first 260 skipped), csv /tmp/fs.csv
[frame-stats] cpu: mean 0.34%  p95 0.35%  max 0.58%  frames at 100%: 0
[frame-stats] gpu: mean 5.70%  p95 5.69%  max 6.18%  frames at 100%: 0
```

De media, un fotograma usó el 0,34 % del presupuesto de CPU (unos 850 ciclos; el
fotograma más cargado usó 1.438), y la GPU el 5,7 % de su presupuesto de
píxeles ([presupuesto de píxeles de la GPU](../asmref.es.md#presupuesto-de-píxeles-de-la-gpu)). Pong a 60
fotogramas por segundo está, como era de esperar, lejísimos de los límites; merece la
pena conocer las cifras porque te dicen cuánto margen tiene el próximo juego. El
capítulo 7 trata el [presupuesto de ciclos](07-game-loop-and-timing.es.md#el-presupuesto-de-ciclos).

## El listado completo

<details>
<summary>examples/pong/pong.asm (final, 707 líneas)</summary>

```asm
; pong.asm: Pong para Vircon32, escrito en ensamblador de v32as.
;
; El mando 0 controla la pala izquierda y el mando 1 la derecha (o lo hace el ordenador).
; Arriba/Abajo mueven; en la pantalla de título Arriba/Abajo eligen el modo y START empieza una partida.
; Compila con:  v32as --build-scripts -o obj/pong.vbin pong.asm && ./Make.sh
; Añade  -D SHOW_CYCLES  para dibujar los ciclos de CPU usados en cada fotograma en la esquina inferior izquierda.
%include "../lib/hw.inc"
%include <v32as.inc>                ; PUSHALL / POPALL
%title   "Pong"
%version 1.0
%sound   SND_PADDLE "assets/paddle.wav"      ; los números de sonido 0, 1, 2 van en este orden
%sound   SND_WALL   "assets/wall.wav"
%sound   SND_SCORE  "assets/score.wav"

; ---------------------------------------------------------------------------
; Constantes
; ---------------------------------------------------------------------------
%define COLOR_BG        0xFF281810  ; azul oscuro (0xAABBGGRR: el azul es 0x28)
%define COLOR_DASH      0xFF606060  ; la línea central discontinua

%define PADDLE_W        10
%define PADDLE_H        64
%define PADDLE_SPEED    6           ; píxeles por fotograma
%define AI_SPEED        4           ; el ordenador es un poco más lento que tú
%define AI_DEADZONE     8           ; el ordenador ignora errores así de pequeños (sin temblores)
%define MARGIN          24
%define LEFT_X          MARGIN
%assign RIGHT_X         SCREEN_W - MARGIN - PADDLE_W
%assign PADDLE_MAX_Y    SCREEN_H - PADDLE_H
%assign PADDLE_START_Y  (SCREEN_H - PADDLE_H) / 2

%define BALL_SIZE       10
%define BALL_START_X    %eval((SCREEN_W - BALL_SIZE) / 2.0)   ; floats: 315.0 ...
%define BALL_START_Y    %eval((SCREEN_H - BALL_SIZE) / 2.0)   ; ... y 175.0
%define BALL_OFF_LEFT   %eval(float(-BALL_SIZE))              ; -10.0: la bola está totalmente fuera por la izquierda
%define BALL_OFF_RIGHT  %eval(float(SCREEN_W))                 ; 640.0: totalmente fuera por la derecha
%define BALL_MAX_Y      %eval(float(SCREEN_H - BALL_SIZE))    ; 350.0

%define BALL_SPEED_START 5.0        ; píxeles por fotograma (floats)
%define BALL_SPEED_MAX   11.0
%define SPEED_STEP       0.4        ; se suma en cada golpe de pala
%define MAX_BOUNCE       0.9        ; radianes: unos 52 grados respecto a la horizontal
%define HALF_PI          %eval(3.14159265358979 / 2)   ; cos(a) = sin(a + HALF_PI)

; dónde queda el borde izquierdo de la bola tras un golpe: justo fuera de la cara de la pala (floats)
%define LEFT_FACE        %eval(float(LEFT_X + PADDLE_W))
%define RIGHT_FACE       %eval(float(RIGHT_X - BALL_SIZE))
; el centro de la bola puede estar como mucho a esta distancia del centro de la pala y aún tocarla
%define HIT_RANGE        %eval(PADDLE_H / 2.0 + BALL_SIZE / 2.0)
%define PADDLE_HALF      %eval(PADDLE_H / 2)          ; 32 (un entero)
%define BALL_HALF        %eval(BALL_SIZE / 2.0)       ; 5.0 (un float)

%define WIN_SCORE       7
%define SERVE_DELAY     60          ; fotogramas que la bola espera en el centro
%define POINT_DELAY     60          ; fotogramas para ver la puntuación tras un punto

%define STATE_TITLE     0           ; estos números indexan _update_table, más abajo: mantenlos sincronizados
%define STATE_SERVE     1
%define STATE_PLAY      2
%define STATE_POINT     3
%define STATE_OVER      4

; ---------------------------------------------------------------------------
; Macros
; ---------------------------------------------------------------------------

; PLAY sonido: reproduce un efecto de sonido en el siguiente canal libre. Conserva todos los registros.
%macro PLAY 1
    push  R0
    mov   R0, %1
    call  _sfx_play
    pop   R0
%endmacro

; ---------------------------------------------------------------------------
; Variables en RAM (una palabra cada una; la pila vive en la parte alta de la RAM, muy lejos)
; ---------------------------------------------------------------------------
%define V_PADDLE_Y      0x00        ; [2] borde superior de cada pala, en píxeles (índice = jugador 0 o 1)
%define V_BALL_X        0x02        ; FLOAT: borde izquierdo de la bola, en píxeles
%define V_BALL_Y        0x03        ; FLOAT: borde superior de la bola
%define V_BALL_VX       0x04        ; FLOAT: velocidad, en píxeles por fotograma
%define V_BALL_VY       0x05        ; FLOAT
%define V_BALL_SPEED    0x06        ; FLOAT: la velocidad con que la bola se lanzó o golpeó por última vez
%define V_STATE         0x07        ; STATE_TITLE ... STATE_OVER
%define V_TIMER         0x08        ; fotogramas pasados en el estado actual
%define V_WINNER        0x09        ; 1 o 2 cuando la partida ha terminado
%define V_SERVE_DIR     0x0A        ; +1: saque a la derecha, -1: a la izquierda
%define V_SCORE         0x0B        ; [2] puntos de cada jugador
%define V_PLAYERS       0x0D        ; 1 = contra el ordenador, 2 = dos humanos
%define V_SFX_CHAN      0x0E        ; el canal de la SPU que usa el siguiente efecto, menos 1 (0 .. 14)

; ---------------------------------------------------------------------------
; El programa
; ---------------------------------------------------------------------------
_main:
    call  _init
_frame:
    call  _update
    call  _draw
    wait                            ; dormir hasta que empiece el siguiente fotograma
    jmp   _frame

; _init: da a cada variable su valor inicial. Conserva todos los registros.
_init:
    push  R0
    mov   R0, 0
    mov   [V_WINNER], R0
    mov   R0, 1
    mov   [V_PLAYERS], R0           ; un jugador contra el ordenador, hasta que el menú diga otra cosa
    mov   R0, 0
    mov   [V_SFX_CHAN], R0
    call  _new_game                 ; puntuaciones, palas, bola, dirección del saque ...
    mov   R0, STATE_TITLE           ; ... y después mostrar el título en lugar de sacar
    call  _set_state
    pop   R0
    ret

; _set_state: R0 = el nuevo estado. Reinicia el temporizador del estado. Conserva todos los registros.
_set_state:
    push  R1
    mov   [V_STATE], R0
    mov   R1, 0
    mov   [V_TIMER], R1
    pop   R1
    ret

; _sfx_play: R0 = número de sonido. Lo reproduce una vez en el siguiente de los canales 1..15,
; así los efectos pueden solaparse. Conserva todos los registros.
_sfx_play:
    PUSHALL R1, R2
    mov   R1, [V_SFX_CHAN]          ; 0 .. 14
    mov   R2, R1
    iadd  R2, 1                     ; canal 1 .. 15 (el canal 0 se reserva para la música)
    out   SPU_SelectedChannel, R2
    out   SPU_Command, SPUCommand_StopSelectedChannel    ; hay que detener un canal para cambiar su sonido
    out   SPU_ChannelAssignedSound, R0
    out   SPU_SelectedSound, R0
    out   SPU_SoundPlayWithLoop, 0  ; reproducir una vez
    out   SPU_ChannelVolume, 1.0
    out   SPU_ChannelSpeed, 1.0     ; tono normal
    out   SPU_Command, SPUCommand_PlaySelectedChannel
    iadd  R1, 1
    imod  R1, 15                    ; 14 -> 0: el siguiente sonido usa el siguiente canal
    mov   [V_SFX_CHAN], R1
    POPALL R1, R2
    ret

; _update: un fotograma de lógica del juego: cuenta el fotograma y luego ejecuta la rutina
; del estado actual mediante una tabla de saltos. Conserva todos los registros.
_update:
    PUSHALL R0, R1
    mov   R0, [V_TIMER]
    iadd  R0, 1
    mov   [V_TIMER], R0
    mov   R0, [V_STATE]
    mov   R1, _update_table         ; dirección de la tabla
    iadd  R1, R0                    ; dirección de la entrada de este estado
    mov   R1, [R1]                  ; la entrada: la dirección de una rutina
    call  R1
    POPALL R0, R1
    ret

; una palabra por estado, en el orden de los números STATE_
_update_table:
    pointer _update_title, _update_serve, _update_play, _update_point, _update_over

; _new_game: puntuaciones a 0, palas centradas, dirección de saque aleatoria, bola en el centro.
; Conserva todos los registros.
_new_game:
    push  R0
    mov   R0, 0
    mov   [V_SCORE], R0
    mov   [%eval(V_SCORE + 1)], R0
    mov   R0, PADDLE_START_Y
    mov   [V_PADDLE_Y], R0
    mov   [%eval(V_PADDLE_Y + 1)], R0
    in    R0, RNG_CurrentValue      ; un número pseudoaleatorio positivo
    imod  R0, 2                     ; 0 o 1 ...
    imul  R0, 2
    isub  R0, 1                     ; ... -> -1 o +1
    mov   [V_SERVE_DIR], R0
    call  _reset_ball
    mov   R0, STATE_SERVE
    call  _set_state
    pop   R0
    ret

; _reset_ball: bola en el centro, quieta, velocidad de vuelta al valor inicial.
; Conserva todos los registros.
_reset_ball:
    push  R0
    mov   R0, BALL_START_X
    mov   [V_BALL_X], R0
    mov   R0, BALL_START_Y
    mov   [V_BALL_Y], R0
    mov   R0, 0.0
    mov   [V_BALL_VX], R0
    mov   [V_BALL_VY], R0
    mov   R0, BALL_SPEED_START
    mov   [V_BALL_SPEED], R0
    pop   R0
    ret

; _launch_ball: velocidad = dirección del saque * rapidez, y una componente vertical aleatoria -3.0 .. +3.0.
; Conserva todos los registros.
_launch_ball:
    PUSHALL R0, R1
    mov   R0, [V_SERVE_DIR]         ; un entero, -1 o +1
    cif   R0                        ; ... como float
    mov   R1, [V_BALL_SPEED]
    fmul  R0, R1
    mov   [V_BALL_VX], R0
    in    R0, RNG_CurrentValue
    imod  R0, 7                     ; 0 .. 6
    isub  R0, 3                     ; -3 .. +3
    cif   R0
    mov   [V_BALL_VY], R0
    POPALL R0, R1
    ret

; _award_point: R0 = el jugador que ha marcado (0 o 1). Conserva todos los registros.
_award_point:
    PUSHALL R0, R1, R2
    mov   R1, [R0+V_SCORE]
    iadd  R1, 1
    mov   [R0+V_SCORE], R1          ; R1 = la nueva puntuación
    PLAY  SND_SCORE
    mov   R2, R0                    ; R2 = quien marcó
    mov   R0, 1                     ; el que pierde recibe el siguiente saque: marcó el jugador 0,
    jf    R2, _award_dir_set        ; así que se saca a la derecha (+1) ...
    mov   R0, -1                    ; ... si no, a la izquierda
_award_dir_set:
    mov   [V_SERVE_DIR], R0
    ilt   R1, WIN_SCORE             ; R1 < 7: la partida sigue
    jt    R1, _award_next
    iadd  R2, 1                     ; en pantalla los jugadores se llaman 1 y 2
    mov   [V_WINNER], R2
    mov   R0, STATE_OVER
    call  _set_state
    jmp   _award_done
_award_next:
    mov   R0, STATE_POINT
    call  _set_state
_award_done:
    POPALL R0, R1, R2
    ret

; ---- una rutina de actualización por estado; cada una conserva todos los registros ----

_update_title:
    PUSHALL R0, R1
    SELECT_PAD 0
    PRESSED R0, INP_GamepadUp       ; Arriba o Abajo eligen el modo
    PRESSED R1, INP_GamepadDown
    or    R0, R1
    jf    R0, _update_title_no_mode
    mov   R0, [V_PLAYERS]
    xor   R0, 3                     ; 1 <-> 2 (binario 01 <-> 10)
    mov   [V_PLAYERS], R0
_update_title_no_mode:
    PRESSED R0, INP_GamepadButtonStart  ; 1 solo en el fotograma en que se pulsa START
    jf    R0, _update_title_done
    in    R0, TIM_FrameCounter      ; el momento de la pulsación es una buena semilla aleatoria
    out   RNG_CurrentValue, R0
    call  _new_game
_update_title_done:
    POPALL R0, R1
    ret

_update_serve:
    push  R0
    call  _update_paddles           ; las palas se mueven mientras la bola espera
    mov   R0, [V_TIMER]
    ige   R0, SERVE_DELAY
    jf    R0, _update_serve_done
    call  _launch_ball
    mov   R0, STATE_PLAY
    call  _set_state
_update_serve_done:
    pop   R0
    ret

_update_play:
    call  _update_paddles
    call  _update_ball
    ret

_update_point:
    push  R0
    call  _update_paddles
    mov   R0, [V_TIMER]
    ige   R0, POINT_DELAY
    jf    R0, _update_point_done
    call  _reset_ball
    mov   R0, STATE_SERVE
    call  _set_state
_update_point_done:
    pop   R0
    ret

_update_over:
    push  R0
    SELECT_PAD 0
    PRESSED R0, INP_GamepadButtonStart
    jf    R0, _update_over_done
    mov   R0, STATE_TITLE
    call  _set_state
_update_over_done:
    pop   R0
    ret

; _read_dir: R0 = número de mando (0 o 1)  ->  R0 = -1 (Arriba), 0 o +1 (Abajo)
_read_dir:
    push  R1
    out   INP_SelectedGamepad, R0
    mov   R0, 0
    HELD  R1, INP_GamepadUp         ; R1 = 1 mientras se mantiene Arriba
    isub  R0, R1
    HELD  R1, INP_GamepadDown
    iadd  R0, R1
    pop   R1
    ret

; _move_paddle: R0 = jugador (0 o 1), R1 = dirección (-1, 0, +1), R2 = velocidad.
; Mueve la pala y la mantiene dentro de la pantalla. Conserva todos los registros.
_move_paddle:
    push  R3
    push  R4
    mov   R4, R1
    imul  R4, R2                    ; R4 = distancia = dirección * velocidad
    mov   R3, [R0+V_PADDLE_Y]       ; R3 = la y de la pala ([reg+número] = elemento del array)
    iadd  R3, R4
    imax  R3, 0                     ; limitar: no por encima del borde superior ...
    imin  R3, PADDLE_MAX_Y          ; ... ni por debajo del inferior
    mov   [R0+V_PADDLE_Y], R3
    pop   R4
    pop   R3
    ret

; _ai_dir: la elección del ordenador para la pala derecha: R0 = -1, 0 o +1, como _read_dir.
; Sigue a la bola mientras viene hacia ella; si no, vuelve poco a poco al centro.
; Conserva todos los demás registros.
_ai_dir:
    push  R1
    push  R2
    mov   R1, %eval(SCREEN_H / 2)  ; objetivo: el centro de la pista (un entero) ...
    mov   R2, [V_BALL_VX]
    fgt   R2, 0.0                   ; ... salvo que la bola se mueva a la derecha, hacia nosotros
    jf    R2, _ai_have_target
    mov   R1, [V_BALL_Y]
    fadd  R1, BALL_HALF             ; el centro de la bola (un float) ...
    cfi   R1                        ; ... en píxeles enteros
_ai_have_target:
    mov   R2, [%eval(V_PADDLE_Y + 1)]
    iadd  R2, PADDLE_HALF          ; R2 = el centro de nuestra pala
    isub  R1, R2                    ; R1 = cuánto está el objetivo por debajo (negativo: por encima)
    mov   R0, 0                     ; por defecto: quedarse quieta
    mov   R2, R1
    igt   R2, AI_DEADZONE
    jf    R2, _ai_not_down
    mov   R0, 1
    jmp   _ai_done
_ai_not_down:
    ilt   R1, -AI_DEADZONE
    jf    R1, _ai_done
    mov   R0, -1
_ai_done:
    pop   R2
    pop   R1
    ret

; _update_paddles: el jugador 0 siempre es humano; el jugador 1 es humano o el ordenador.
; Conserva todos los registros.
_update_paddles:
    PUSHALL R0, R1, R2
    mov   R0, 0                     ; jugador 0 = mando 0
    call  _read_dir
    mov   R1, R0
    mov   R0, 0
    mov   R2, PADDLE_SPEED
    call  _move_paddle
    mov   R0, [V_PLAYERS]
    ieq   R0, 2
    jf    R0, _update_paddles_ai
    mov   R0, 1                     ; dos jugadores: jugador 1 = mando 1
    call  _read_dir
    mov   R2, PADDLE_SPEED
    jmp   _update_paddles_move2
_update_paddles_ai:
    call  _ai_dir                   ; el mismo -1 / 0 / +1 que da _read_dir
    mov   R2, AI_SPEED
_update_paddles_move2:
    mov   R1, R0
    mov   R0, 1
    call  _move_paddle
    POPALL R0, R1, R2
    ret

; _update_ball: mueve la bola, la hace rebotar en los bordes superior e inferior y en las palas,
; y concede un punto cuando sale de la pista.
; Conserva todos los registros.
_update_ball:
    PUSHALL R0, R1, R2
    ; --- eje x: posición += velocidad. Salir de la pista es un punto, no un rebote ---
    mov   R0, [V_BALL_X]
    mov   R1, [V_BALL_VX]
    fadd  R0, R1
    mov   [V_BALL_X], R0
    ; --- eje y: lo mismo ---
    mov   R0, [V_BALL_Y]
    mov   R1, [V_BALL_VY]
    fadd  R0, R1
    mov   R2, R0
    flt   R2, 0.0
    jf    R2, _update_ball_not_top
    mov   R0, 0.0
    fsgn  R1
    PLAY  SND_WALL
    jmp   _update_ball_y_done
_update_ball_not_top:
    mov   R2, R0
    fgt   R2, BALL_MAX_Y
    jf    R2, _update_ball_y_done
    mov   R0, BALL_MAX_Y
    fsgn  R1
    PLAY  SND_WALL
_update_ball_y_done:
    mov   [V_BALL_Y], R0
    mov   [V_BALL_VY], R1
    ; --- palas ---
    mov   R0, 0
    call  _bounce_off_paddle
    mov   R0, 1
    call  _bounce_off_paddle
    ; --- totalmente fuera por el borde izquierdo o derecho: marca el otro jugador ---
    mov   R0, [V_BALL_X]
    mov   R1, R0
    flt   R1, BALL_OFF_LEFT         ; x + BALL_SIZE < 0
    jf    R1, _update_ball_not_off_left
    mov   R0, 1
    call  _award_point
    jmp   _update_ball_done
_update_ball_not_off_left:
    fgt   R0, BALL_OFF_RIGHT        ; x > 640
    jf    R0, _update_ball_done
    mov   R0, 0
    call  _award_point
_update_ball_done:
    POPALL R0, R1, R2
    ret

; _overlap1d: ¿se solapan los intervalos [a, a+asize) y [b, b+bsize)?
;   R0 = a, R1 = asize, R2 = b, R3 = bsize (enteros)   ->   R0 = 1 o 0
; Conserva todos los demás registros.
_overlap1d:
    push  R4
    push  R5
    mov   R4, R2
    iadd  R4, R3                    ; R4 = b + bsize
    mov   R5, R0
    ilt   R5, R4                    ; R5 = (a < b + bsize)
    iadd  R0, R1                    ; R0 = a + asize
    mov   R4, R2
    ilt   R4, R0                    ; R4 = (b < a + asize)
    and   R5, R4                    ; deben cumplirse ambas
    mov   R0, R5
    pop   R5
    pop   R4
    ret

; _bounce_off_paddle: R0 = jugador (0 = pala izquierda, 1 = pala derecha).
; Si la bola se mueve hacia esa pala y la toca, la devuelve con un ángulo que depende de
; dónde golpeó, y la acelera. Conserva todos los registros.
_bounce_off_paddle:
    PUSHALL R0, R1, R2, R3, R4, R5, R6, R7
    mov   R4, LEFT_X                ; R4 = x de esta pala
    mov   R5, 1.0                   ; R5 = dirección en que sale la bola (float)
    mov   R6, LEFT_FACE             ; R6 = dónde queda la x de la bola tras el golpe (float)
    jf    R0, _bounce_picked        ; jugador 0: estos valores son los correctos
    mov   R4, RIGHT_X
    mov   R5, -1.0
    mov   R6, RIGHT_FACE
_bounce_picked:
    mov   R7, R0                    ; R7 = jugador (ahora R0 hace falta para los argumentos)
    ; solo una bola que se mueve hacia esta pala puede golpearla
    mov   R1, [V_BALL_VX]
    fmul  R1, R5
    fgt   R1, 0.0                   ; vx * dir > 0: ya se está alejando
    jt    R1, _bounce_done
    ; solapamiento en x ...
    mov   R0, [V_BALL_X]
    cfi   R0                        ; las colisiones se comprueban en píxeles enteros
    mov   R1, BALL_SIZE
    mov   R2, R4
    mov   R3, PADDLE_W
    call  _overlap1d
    jf    R0, _bounce_done
    ; ... y en y
    mov   R0, [V_BALL_Y]
    cfi   R0
    mov   R1, BALL_SIZE
    mov   R2, [R7+V_PADDLE_Y]
    mov   R3, PADDLE_H
    call  _overlap1d
    jf    R0, _bounce_done
    ; --- un golpe. ¿Dónde dio? -1.0 = borde superior de la pala, +1.0 = borde inferior ---
    mov   R0, [V_BALL_Y]
    fadd  R0, BALL_HALF             ; la y del centro de la bola
    mov   R1, [R7+V_PADDLE_Y]
    iadd  R1, PADDLE_HALF           ; la y del centro de la pala, un entero ...
    cif   R1                        ; ... convertido en float
    fsub  R0, R1
    fdiv  R0, HIT_RANGE
    fmax  R0, -1.0                  ; limitar a -1.0 .. +1.0
    fmin  R0, 1.0
    fmul  R0, MAX_BOUNCE            ; R0 = el ángulo, en radianes
    ; --- más rápido ---
    mov   R1, [V_BALL_SPEED]
    fadd  R1, SPEED_STEP
    fmin  R1, BALL_SPEED_MAX
    mov   [V_BALL_SPEED], R1
    ; --- nueva velocidad: vy = rapidez * sin(ángulo), vx = dir * rapidez * cos(ángulo) ---
    mov   R2, R0
    sin   R2
    fmul  R2, R1
    mov   [V_BALL_VY], R2
    fadd  R0, HALF_PI               ; cos(a) = sin(a + pi/2): no hay instrucción cos
    sin   R0
    fmul  R0, R1
    fmul  R0, R5
    mov   [V_BALL_VX], R0
    mov   [V_BALL_X], R6            ; fuera de la pala, para que no pueda volver a golpearla
    PLAY  SND_PADDLE
_bounce_done:
    POPALL R0, R1, R2, R3, R4, R5, R6, R7
    ret

; _draw: borra la pantalla y dibuja lo que necesita el estado actual. Conserva todos los registros.
_draw:
    push  R0
    CLEAR COLOR_BG                  ; (usa R0)
    call  _draw_court
%ifdef SHOW_CYCLES
    call  _draw_cycles
%endif
    mov   R0, [V_STATE]
    ieq   R0, STATE_TITLE
    jf    R0, _draw_game
    call  _draw_title               ; la pantalla de título no muestra nada más
    jmp   _draw_done
_draw_game:
    call  _draw_paddles
    call  _draw_scores
    mov   R0, [V_STATE]
    ieq   R0, STATE_OVER
    jt    R0, _draw_over_screen
    call  _draw_ball
    jmp   _draw_done
_draw_over_screen:
    call  _draw_over
_draw_done:
    pop   R0
    ret

; _draw_court: una línea central discontinua, trazos de 4 x 12 píxeles cada 24 píxeles.
; Conserva todos los registros.
_draw_court:
    PUSHALL R0, R1, R2, R3, R4
    mov   R1, 0                     ; R1 = y del trazo
_draw_court_loop:
    mov   R0, 318                   ; x
    mov   R2, 4                     ; ancho
    mov   R3, 12                    ; alto
    mov   R4, COLOR_DASH
    call  _fill_rect                ; (conserva R1, así que la y sobrevive)
    iadd  R1, 24
    mov   R0, R1
    ilt   R0, SCREEN_H              ; ¿sigue dentro de la pantalla?
    jt    R0, _draw_court_loop
    POPALL R0, R1, R2, R3, R4
    ret

; _draw_paddles: dos barras blancas. Conserva todos los registros.
_draw_paddles:
    PUSHALL R0, R1, R2, R3, R4
    mov   R2, PADDLE_W
    mov   R3, PADDLE_H
    mov   R4, COLOR_WHITE
    mov   R0, LEFT_X
    mov   R1, [V_PADDLE_Y]
    call  _fill_rect                ; (conserva R2..R4, así que se fijan una sola vez)
    mov   R0, RIGHT_X
    mov   R1, [%eval(V_PADDLE_Y + 1)]
    call  _fill_rect
    POPALL R0, R1, R2, R3, R4
    ret

; _draw_ball: la posición de la bola es float; la GPU quiere píxeles enteros, así que se convierte
; (cfi trunca hacia cero). Conserva todos los registros.
_draw_ball:
    PUSHALL R0, R1, R2, R3, R4
    mov   R0, [V_BALL_X]
    cfi   R0                        ; float -> entero
    mov   R1, [V_BALL_Y]
    cfi   R1
    mov   R2, BALL_SIZE
    mov   R3, BALL_SIZE
    mov   R4, COLOR_WHITE
    call  _fill_rect
    POPALL R0, R1, R2, R3, R4
    ret

; _draw_scores: ambas puntuaciones, cerca de la línea central. Conserva todos los registros.
_draw_scores:
    PUSHALL R0, R1, R2
    mov   R0, 260                   ; x
    mov   R1, 16                    ; y
    mov   R2, [V_SCORE]
    call  _print_int                ; (las rutinas de texto están en lib/text.asm)
    mov   R0, 370
    mov   R2, [%eval(V_SCORE + 1)]
    call  _print_int
    POPALL R0, R1, R2
    ret

; _draw_title: el menú de modo, con un marcador junto a la opción actual.
; Conserva todos los registros.
_draw_title:
    PUSHALL R0, R1, R2
    mov   R1, 100
    mov   R2, _str_title
    call  _print_centered
    mov   R0, [V_PLAYERS]
    ieq   R0, 1
    jf    R0, _draw_title_two
    mov   R1, 180
    mov   R2, _str_1p_on
    call  _print_centered
    mov   R1, 210
    mov   R2, _str_2p_off
    call  _print_centered
    jmp   _draw_title_help
_draw_title_two:
    mov   R1, 180
    mov   R2, _str_1p_off
    call  _print_centered
    mov   R1, 210
    mov   R2, _str_2p_on
    call  _print_centered
_draw_title_help:
    mov   R1, 280
    mov   R2, _str_help
    call  _print_centered
    POPALL R0, R1, R2
    ret

; _draw_over: quién ganó y cómo continuar. Conserva todos los registros.
_draw_over:
    PUSHALL R0, R1, R2
    mov   R1, 150
    mov   R2, _str_p1_wins
    mov   R0, [V_WINNER]
    ieq   R0, 1
    jt    R0, _draw_over_text
    mov   R2, _str_computer_wins    ; ganó el jugador 2: ¿el ordenador o un humano?
    mov   R0, [V_PLAYERS]
    ieq   R0, 1
    jt    R0, _draw_over_text
    mov   R2, _str_p2_wins
_draw_over_text:
    call  _print_centered
    mov   R1, 200
    mov   R2, _str_press_start
    call  _print_centered
    POPALL R0, R1, R2
    ret

%ifdef SHOW_CYCLES
; _draw_cycles: una superposición de depuración, solo se compila con -D SHOW_CYCLES. TIM_CycleCounter
; cuenta los ciclos de CPU usados hasta ahora en este fotograma (de 250.000), así que esto es lo que
; cuestan la actualización y el dibujo previos a este punto. Conserva todos los registros.
_draw_cycles:
    PUSHALL R0, R1, R2
    in    R2, TIM_CycleCounter
    mov   R0, 8                     ; x
    mov   R1, 336                   ; y
    call  _print_int
    POPALL R0, R1, R2
    ret
%endif

; ---------------------------------------------------------------------------
; Datos: las cadenas son un carácter por palabra y terminan en una palabra 0
; ---------------------------------------------------------------------------
_str_title:         string "P O N G"
_str_1p_on:         string "> 1 PLAYER <"
_str_1p_off:        string "  1 PLAYER  "
_str_2p_on:         string "> 2 PLAYERS <"
_str_2p_off:        string "  2 PLAYERS  "
_str_help:          string "UP/DOWN: MODE     START: PLAY"
_str_press_start:   string "PRESS START"
_str_p1_wins:       string "PLAYER 1 WINS"
_str_p2_wins:       string "PLAYER 2 WINS"
_str_computer_wins: string "THE COMPUTER WINS"

%include "../lib/text.asm"
%include "../lib/draw.asm"
```


</details>

## Compílalo

Desde `examples/pong/`, con las DevTools de Vircon32 (`packrom`, `wav2vircon`)
y `v32as` en tu `PATH` ([capítulo 2](02-installing.es.md)):

```sh
$ python3 make_assets.py       # opcional: los WAV ya están ahí
$ v32as --build-scripts -o obj/pong.vbin pong.asm
$ ./Make.sh                    # en Windows: Make.bat
Optimize the ASM code
--------------------------

Assemble the ASM code
--------------------------

Convert the textures and sounds
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
```

`v32as --build-scripts` escribe la definición del cartucho `obj/pong.xml` (a partir de
`%title`, `%version` y las tres líneas `%sound`) y los dos scripts
`Make.sh` y `Make.bat`; luego `Make.sh` ensambla, convierte cada sonido con
`wav2vircon` y empaqueta `bin/pong.v32` con `packrom` (todo salvo el
cartucho acaba en `obj/`). Si `v32opt` está instalado,
también construye un `bin/pongOpt.v32` optimizado; en este programa escrito a mano el
optimizador no tiene nada que ganar (el `obj/pongOpt.vbin` optimizado es 4 bytes, una
palabra, *más grande*), y los dos cartuchos se comportaron de forma idéntica en la
misma ejecución guionizada, así que usa `bin/pong.v32`. Las piezas del proceso de
compilación se explican en el [capítulo 5](05-build-pipeline.es.md). Carga `bin/pong.v32`
en el emulador de Vircon32 o ejecútalo en [v32sim](https://github.com/wedge1020/v32sim);
una ejecución sin interfaz con entrada guionizada y capturas de pantalla es lo que usó
este capítulo:

```sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --seed=1 --fixed-clock --max-frames=2200 \
         --screenshot-at=1400 --screenshot-file=over-%d.png \
         --input='Start@10-11' bin/pong.v32
[screenshot] frame 1400: wrote over-1400.png
```

Con `--input` y `--input2` puedes mantener pulsados botones de los mandos 0 y 1 por
fotograma (`Down@60-100` mantiene Abajo desde el fotograma 60 del cartucho hasta el
100), así que se puede jugar una partida mediante un guion. Esta ejecución dio la
pantalla de fin de partida:

![Fin de la partida: el ordenador gana 7-0](images/pong-over.png)

Y un fotograma de mitad de una partida de un jugador, con la pala derecha controlada
por el ordenador:

![Una partida en curso](images/pong-play.png)

Ninguno de los archivos generados se guarda en el repositorio (`rm -rf bin obj
Make.sh Make.bat` los elimina todos); consulta `examples/.gitignore`.

## Ensamblador frente a Lua: qué fue más fácil y qué más difícil

| | En ensamblador |
|---|---|
| **Más fácil** | Limitar un valor es `imax` y luego `imin`. La dirección de una pala es `down - up` sin ningún `if`. Alternar un modo 1/2 es `xor R0, 3`. El despacho por estados es una tabla de saltos de cuatro instrucciones. `_print_int` imprime una puntuación sin reservar memoria, así que no hay fuga ni tabla de dígitos. El código entero (palas, puntuaciones, temporizadores) es exacto y rápido. Ves cada coste: todo el juego usa menos del 1 % de un fotograma. |
| **Más difícil** | No hay expresiones: las sumas y mitades de constantes necesitan `%assign` o `%eval`. No hay `cos`. No hay variables locales con nombre: ocho registros llevan el rebote, y tú decides quién guarda qué. Una comparación destruye su operando, y un `if` es una comprobación más un salto. Una rutina puede devolver un valor; dos significan dos registros o RAM. Los enteros y los floats son problema tuyo: nada los comprueba. Las variables hay que inicializarlas y direccionarlas a mano. Aproximadamente el doble de líneas (707 frente a 339, comentarios incluidos). |
| **Parecido** | El modelo de fotogramas, la separación entre actualizar y dibujar, las reglas generales y los estados, la idea de la IA, el tipo de sonidos, la captura de pantalla que obtienes. (No se exigía que los dos juegos coincidieran, y algunas constantes se comparten solo porque facilitaba la comparación). |

## Ideas para ampliarlo

* **Paredes visibles y una pista más bonita.** Dibuja una barra fina a lo largo de los
  bordes superior e inferior con `_fill_rect`, y un borde.
* **Dígitos más grandes.** Dibuja las puntuaciones con segmentos de `_fill_rect`, o con
  una textura de dígitos (el [capítulo 8](08-graphics.es.md#texturas) y el capítulo de Snake
  muestran cómo construir una hoja de sprites).
* **Efecto.** Deja que el propio movimiento de la pala se sume a `V_BALL_VY` en el
  momento del golpe: ya tienes el `-1`/`0`/`+1` de `_read_dir` en `R0`.
* **Una pausa.** Añade un `STATE_PAUSE` al que se entre con `PRESSED` sobre START durante
  el juego, y una sexta entrada en `_update_table`. El diagrama muestra lo poco que cuesta;
  la tabla muestra lo que no debes olvidar.
* **Niveles de dificultad.** Convierte `AI_SPEED` y `AI_DEADZONE` en variables que se
  elijan en la pantalla de título, o haz que la IA solo reaccione cuando la bola haya
  pasado la línea central.
* **Detecta el segundo jugador** con `INP_GamepadConnected` en lugar del menú
  ([capítulo 9](09-input.es.md#dos-jugadores)).
* **Una variante con dos bolas**: las variables de la bola son cinco palabras; conviértelas
  en un array de dos bolas, indexado con `[R0+...]` como las palas, y mide lo que cuesta
  con la superposición `SHOW_CYCLES`.
* **Variedad en el saque.** Haz aleatoria la altura del saque, o deja que quien saca
  apunte con Arriba/Abajo antes de pulsar START.

---

← [10. Sonido](10-sound.es.md) · [Índice](README.es.md) · [12. Tutorial: Snake](12-tutorial-snake.es.md) →
