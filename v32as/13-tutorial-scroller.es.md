[English](13-tutorial-scroller.md) | **Español** | [Français](13-tutorial-scroller.fr.md)

# 13. Tutorial: un scroller

Este es el tercer juego de la serie, el más grande, y el gemelo en ensamblador de **Starfall**: el juego de naves de
desplazamiento lateral (side-scroller) que construye cada serie de tutoriales de v32ref, en C++
([capítulo 15](../v32cxx/15-tutorial-scroller.es.md)), Lua ([capítulo 12](../v32lua/12-tutorial-scroller.es.md)), C
([capítulo 12](../v32cc/12-tutorial-scroller.es.md)) y aquí. Los cuatro están escritos en el estilo que sugiere cada
lenguaje, pero son **el mismo juego**: los mismos archivos de gráficos y sonido, las mismas cifras, reglas, pantallas y
oleadas, todo recogido en [starfall.md](../starfall.es.md). Una nave vuela sobre un terreno que se desplaza delante de dos
capas de parallax; los drones zigzaguean en ondas senoidales; **los tanques se apoyan en el suelo, siguen sus
pendientes y te disparan**; hay una pantalla de título, una pausa, dos sectores y una pantalla de YOU WIN / GAME OVER.

Lo que añade a [Pong](11-tutorial-pong.es.md) y a [Snake](12-tutorial-snake.es.md): un *mundo* más grande que la pantalla
con una *cámara*; posiciones en **floats**; dos texturas; **pools de objetos** dispuestos a mano en la RAM; un mapa de
tiles leído de un `datafile` binario (y recorrido para encontrar el suelo bajo un tanque); apuntar con un vector
normalizado; una **máquina de estados** dirigida por una tabla de rutinas; y música en su propio canal de la SPU que se
pausa con el juego. Necesitas los fundamentos del [capítulo 4](04-assembly-essentials.es.md), las herramientas de macros
del [capítulo 6](06-preprocessor-and-macros.es.md) y los capítulos de gráficos y sonido ([8](08-graphics.es.md),
[10](10-sound.es.md)). El juego terminado es [`examples/scroller/scroller.asm`](examples/scroller/scroller.asm) con sus
módulos, y cada paso de los que siguen es un programa completo en [`examples/scroller/steps/`](examples/scroller/steps/).

> [!NOTE]
> Todo lo de aquí se ensambló con v32as `20270101-release` sin avisos, se empaquetó con el `packrom` oficial y se
> ejecutó en v32sim `20270101-release` (`-r --fast`) con entrada guionizada; las capturas y las mediciones salen de
> esas ejecuciones. Cada fragmento de código lo recorta un script de los archivos fuente reales, así que es
> exactamente lo que se compila.

## Contenido

- [El plan](#el-plan)
- [¿Floats o coma fija?](#floats-o-coma-fija)
- [Memoria: pools en lugar de un montón](#memoria-pools-en-lugar-de-un-montón)
- [Paso 1: dos texturas, y regiones a partir de una tabla](#paso-1-dos-texturas-y-regiones-a-partir-de-una-tabla)
- [Paso 2: una cámara y capas de parallax](#paso-2-una-cámara-y-capas-de-parallax)
- [Paso 3: terreno a partir de un mapa de tiles](#paso-3-terreno-a-partir-de-un-mapa-de-tiles)
- [Paso 4: la nave](#paso-4-la-nave)
- [Paso 5: disparos, una estructura de arrays](#paso-5-disparos-una-estructura-de-arrays)
- [Paso 6: oleadas, drones y colisiones](#paso-6-oleadas-drones-y-colisiones)
- [Paso 7: tanques que se apoyan en el suelo y disparan](#paso-7-tanques-que-se-apoyan-en-el-suelo-y-disparan)
- [Paso 8: música y efectos de sonido](#paso-8-música-y-efectos-de-sonido)
- [Paso 9: estados, niveles, pantallas de título y de final](#paso-9-estados-niveles-pantallas-de-título-y-de-final)
- [Medir el presupuesto del fotograma](#medir-el-presupuesto-del-fotograma)
- [El listado completo](#el-listado-completo)
- [Compílalo](#compílalo)
- [Ideas para ampliarlo](#ideas-para-ampliarlo)

## El plan

**Coordenadas.** El mapa tiene 100 columnas de 40 píxeles (4.000 píxeles) por 9 filas (360): la pantalla muestra 640
de los 4.000. Hay dos sistemas de coordenadas:

```text
 x mundo:   0                                        camera_x          camera_x+640            4000
            |-----------------------------------------[=== pantalla ===]-----------------------|
 x pantalla:                                           0              640

            screen_x = world_x - camera_x
```

* **Las coordenadas del mundo** son donde *están* las cosas: la nave, los enemigos, los disparos, el mapa de tiles, la
  tabla de oleadas. Cada posición es el **centro** del objeto, un float.
* **La cámara** es la x del mundo del borde izquierdo de la pantalla, `VAR_CAMERA`. Crece cada fotograma según la
  velocidad de desplazamiento del nivel (1,5 píxeles en el sector 1, 2,0 en el sector 2) y se detiene en 3.360.
* **Las coordenadas de pantalla** son lo que quiere la GPU, como enteros. Solo el código de *dibujo* convierte, con
  `_to_screen`: una resta float y un `cfi`. No hay desplazamiento vertical, así que una `y` del mundo es una `y` de
  pantalla.

(La versión antigua de este programa mantenía la nave en coordenadas de pantalla. En Starfall la nave es un objeto
normal del mundo que resulta que viaja con la cámara: cada fotograma se mueve según la velocidad de desplazamiento
*más* la cruceta).

**Archivos.**

| Archivo | Qué es |
|---|---|
| `assets/sheet.png` | 256 x 256: tiles de terreno, nave (3 fotogramas), dron, tanque, disparos, explosión (5 fotogramas), icono de vida |
| `assets/backdrop.png` | 640 x 500: las estrellas y las montañas |
| `assets/theme.wav`, `shoot.wav`, `boom.wav`, `hurt.wav`, `clear.wav` | el sonido: byte a byte, los mismos archivos de las otras series |
| `assets/terrain1.bin`, `terrain2.bin` | los dos mapas de tiles: 9 filas por 100 columnas de palabras de 32 bits ([formato](14-data-tilemaps-and-saves.es.md#mapas-de-tiles)) |
| `assets/layout.inc`, `regions.inc`, `levels.inc` | código fuente de ensamblador generado: los números de región, las tablas de regiones, las tablas de oleadas |
| `make_assets.py` | regenera todo lo anterior (solo biblioteca estándar de Python 3) |
| `scroller.asm`, `defs.inc`, `game.asm`, `video.asm`, `screens.asm`, `ship.asm`, `shots.asm`, `enemies.asm`, `collide.asm`, `sound.asm`, `hud.asm`, `data.asm` | el juego, dividido en módulos con `%include` |
| `steps/step1-regions.asm` ... `steps/step8-sound.asm` | el programa tal como queda tras cada paso: un archivo por paso |
| `steps/make_steps.py`, `steps/src/` | los originales anotados y el script que escribe a partir de ellos los archivos de los pasos y los módulos |

El flujo del juego terminado es una **máquina de estados**:

```mermaid
stateDiagram-v2
    [*] --> Title
    Title --> Play: START o A
    Play --> Play: nivel superado (empieza el sector 2)
    Play --> End: último nivel superado (YOU WIN)
    Play --> End: última vida perdida (GAME OVER)
    End --> Title: START
    Play --> Play: START pausa y reanuda
```

y dentro del estado de juego un nivel tiene tres fases, `PHASE_PLAYING`, `PHASE_CLEARED` (la cámara llegó al final:
180 fotogramas después empieza el siguiente sector) y `PHASE_LOST` (no quedan vidas: 150 fotogramas después, GAME
OVER).

**Dónde se corta el programa.** El juego se construye en nueve pasos. Los pasos 1 a 8 son archivos únicos que van
creciendo; el paso 9 es el mismo código reorganizado en módulos con `%include` y ampliado con la máquina de estados,
las pantallas de título y de final y el segundo sector. `steps/make_steps.py` escribe los pasos 1 a 8 *y* los módulos
finales a partir de un único conjunto de fuentes anotadas, así que una rutina en un paso y la misma rutina en el juego
terminado no pueden discrepar.

## ¿Floats o coma fija?

La CPU tiene instrucciones de coma flotante (`fadd`, `fmul`, `flt`, `sin`, `cif`, `cfi`...) y cada posición de
Starfall es un float, así que el juego usa **floats para las posiciones, las velocidades y la cámara**. La otra opción
es la coma fija (un entero escalado por 256):

| | **Floats** | **Coma fija (8.8)** |
|---|---|---|
| sumar una velocidad | `fadd R0, R1` | `iadd R0, R1` |
| comparar | `flt`, `fgt`, `fge`...: un float no es un entero, `ilt` sobre él es incorrecto | comparaciones de enteros |
| a píxel (puertos de la GPU) | `cfi R0` (trunca hacia cero) | `idiv R0, 256` |
| ¿exacto? | 1,5 y 2,0 lo son; **1,2, 0,4 y 0,07 no** | 1,2 píxeles es 307,2: tampoco exacto |

La cámara, la nave y los disparos solo suman múltiplos de un medio, así que la coma fija sería *exactamente* igual para
ellos. Pero el dron se mueve 1,2 píxeles por fotograma, el tanque 0,4, y la fase del seno crece en 0,07, y ninguno es un
número entero de 1/256: tras unos cientos de fotogramas, un dron en coma fija estaría a un píxel del dron float de la
compilación de referencia. Hacer las mismas operaciones float en el mismo orden que la compilación de C++ da las mismas
cifras, así que eso es lo que hace el ensamblador, y además hace triviales `sin` y el apuntado (una raíz cuadrada y
divisiones). La regla es la de siempre: convertir en las fronteras (`cif` cuando un entero entra en un cálculo, `cfi`
cuando sale hacia la GPU o hacia un índice) y mantener cada cálculo en un solo dominio.

## Memoria: pools en lugar de un montón

Un programa en ensamblador no tiene montón (heap), así que la pregunta "¿dónde viven mis disparos y mis enemigos?" se
responde a mano: **todo vive en una dirección fija de la RAM que elegiste en tiempo de ensamblado.** La RAM son 4 M
palabras, puestas a 0 al encender; la pila crece hacia abajo desde arriba; las variables van abajo. Un *pool* es un
bloque de RAM lo bastante grande para el máximo de objetos que pueden existir a la vez, dispuesto con
`%define`/`%assign`. "Crear" un objeto es encontrar una casilla libre y rellenarla; "destruirlo" es borrar el indicador
`ON` de la casilla. No se reserva nada, no se libera nada, no puede haber fugas, y cuando un pool está lleno el objeto
simplemente no se crea (una oleada que no cabe pierde sus últimos enemigos, exactamente como dice starfall.md).

**Las direcciones cuentan palabras.** La dirección `n+1` es la palabra que sigue a la dirección `n`, y cada valor (un
entero, un float, un puntero) es una palabra. La forma `[reg+offset]` de la CPU admite un desplazamiento *constante*,
así que hay dos disposiciones naturales:

```text
 estructura de arrays (disparos del jugador)   array de registros (enemigos)
 ------------------------------------          --------------------------
 SHOT_ON : [ ][ ][ ][ ][ ] ... (24)            DRONES + 0*E_SIZE:  [ON][X][Y][HP][FLASH][ANIM][A][B]
 SHOT_X  : [ ][ ][ ][ ][ ] ... (24)            DRONES + 1*E_SIZE:  [ON][X][Y][HP][FLASH][ANIM][A][B]
 SHOT_Y  : [ ][ ][ ][ ][ ] ... (24)            ...
 R2 = i        -> mov R0, [R2+SHOT_X]          R5 = dirección del registro -> mov R0, [R5+E_X]
```

Un disparo es un *índice* y un campo es `[R2+SHOT_X]`; un enemigo es la *dirección* de su registro y un campo es
`[R5+E_X]`. Los registros te permiten pasar un solo registro de la CPU a una rutina ("golpea a este enemigo") y que dos
tipos compartan el mismo código. El juego usa estructuras de arrays para los disparos y registros para todo lo demás,
para que puedas compararlos.

**El mapa de la RAM.** Está entero en `defs.inc`, desde la dirección 0 hacia arriba. Las bases se encadenan con
`%assign` (que evalúa una expresión en tiempo de ensamblado: el ensamblador no tiene expresiones en los operandos,
[capítulo 6](06-preprocessor-and-macros.es.md#definiciones-y-expresiones)), así que cambiar el tamaño de un pool desplaza
todo lo que va detrás y nada puede solaparse:

```asm
%define VAR_STATE       0x00        ; el STATE_* actual
%define VAR_PENDING     0x01        ; el estado al que cambiar al inicio del siguiente fotograma, o STATE_NONE
%define VAR_FRAME       0x02        ; fotogramas desde que arrancó el programa
%define VAR_SCORE       0x03
%define VAR_LIVES       0x04
%define VAR_LEVEL       0x05        ; el nivel actual, desde 0
%define VAR_WON         0x06        ; para la pantalla final: 1 = YOU WIN, 0 = GAME OVER
%define LEVEL_RAM       0x10        ; ---- aquí empieza el bloque del nivel
%define VAR_CAMERA      0x10        ; float: x del mundo del borde izquierdo de la pantalla
%define VAR_SCROLL      0x11        ; float: velocidad de la cámara
%define VAR_PHASE       0x12
%define VAR_TIMER       0x13        ; fotogramas hasta el final de un nivel superado o perdido
%define VAR_PAUSED      0x14
%define VAR_MAP         0x15        ; dirección del mapa de tiles actual
%define VAR_LEVELPTR    0x16        ; dirección del descriptor del nivel actual
%define VAR_WAVEPTR     0x17        ; dirección de la siguiente oleada que no se ha lanzado
%define VAR_SHIP_X      0x18        ; float, coordenadas del mundo
%define VAR_SHIP_Y      0x19        ; float
%define VAR_SHIP_ALIVE  0x1A
%define VAR_SHIP_CD     0x1B        ; fotogramas hasta que el cañón esté listo
%define VAR_SHIP_PROT   0x1C        ; fotogramas de protección restantes
%define VAR_SHIP_ANIM   0x1D        ; contador de fotogramas de la llama
; Disparos: una estructura de arrays. El disparo i es SHOT_ON[i], SHOT_X[i], SHOT_Y[i].
%assign SHOT_ON         0x20
%assign SHOT_X          SHOT_ON + MAX_SHOTS
%assign SHOT_Y          SHOT_X + MAX_SHOTS
; Los enemigos: arrays de registros. Primero los tanques, luego los drones (el orden en que se actualizan y dibujan).
%assign TANKS           SHOT_Y + MAX_SHOTS
%assign TANKS_END       TANKS + MAX_TANKS * E_SIZE
%assign DRONES          TANKS_END
%assign DRONES_END      DRONES + MAX_DRONES * E_SIZE
%assign ESHOTS          DRONES_END
%assign ESHOTS_END      ESHOTS + MAX_ESHOTS * ES_SIZE
%assign BLASTS          ESHOTS_END
%assign BLASTS_END      BLASTS + MAX_BLASTS * BL_SIZE
%assign LEVEL_RAM_END   BLASTS_END
%assign LEVEL_RAM_LEN   LEVEL_RAM_END - LEVEL_RAM
```

**Por qué empezar un nivel es reinicializar la RAM.** Hay dos grupos de variables. El primero (estado, puntuación,
vidas, el número de nivel) vive tanto como el programa. El segundo, de `LEVEL_RAM` a `LEVEL_RAM_END`, es *todo lo que
pertenece a un nivel*: cámara, fase, temporizador, nave, todos los pools, el cursor de la tabla de oleadas. Para empezar
un nivel, borra ese bloque y vuelve a poner los pocos valores que no son cero. El bloque es contiguo, así que es un solo
`sets` (un `memset` por hardware), y como una casilla está libre cuando su palabra `ON` vale 0, borrar un pool lo
*vacía*. Sin recorridos, sin liberaciones, sin el error de "se me olvidó reiniciar una cosa", siempre que el nuevo
estado viva en el bloque.

## Paso 1: dos texturas, y regiones a partir de una tabla

Dos archivos PNG, dos directivas `%texture` ([capítulo 5](05-build-pipeline.es.md#las-directivas-de-cartucho)):

```asm
%include "../../lib/hw.inc"
%include <v32as.inc>
%title   "Starfall"
%version 1.0
%texture TEX_SHEET    "../assets/sheet.png"
%texture TEX_BACKDROP "../assets/backdrop.png"
```

(En `steps/` las rutas suben un nivel más; en el programa terminado son `../lib/hw.inc` y `assets/...`).
Un punto que importa para el resto del capítulo: **los números de región pertenecen a una textura**. La región 1 de
`TEX_SHEET` es el tile de hierba; la región 1 de `TEX_BACKDROP` es el campo de estrellas.

Los gráficos los genera `make_assets.py`, el mismo código de dibujo que la compilación de C++, así que los PNG son
idénticos. El script también escribe la *parte de ensamblador* de la disposición, para que las imágenes y el código no
puedan desincronizarse: `layout.inc` contiene los nombres de los números de región (`REG_GRASS` 1, `REG_SHIP0` 4,
`REG_TANK0` 9, `REG_SHOT` 11, `REG_ENEMYSHOT` 12, `REG_BOOM0` 13, `REG_LIFE` 18...) y `regions.inc` la tabla, siete
palabras por región: id, x, y, ancho, alto y el **punto de anclaje** (hotspot, relativo a la esquina de la región). Los
sprites tienen el punto de anclaje en el centro, así que dibujar en `(x, y)` pone ahí el *centro*; los tiles lo tienen
en la esquina superior izquierda:

```asm
_sheet_regions:
    integer  1,   0,   0,  40,  40,   0,   0    ; Grass
    integer  2,  40,   0,  40,  40,   0,   0    ; Dirt
    integer  3,  80,   0,  40,  40,   0,   0    ; Rock
    integer  4,   0,  40,  40,  24,  20,  12    ; Ship0
    integer  5,  40,  40,  40,  24,  20,  12    ; Ship1
    integer  6,  80,  40,  40,  24,  20,  12    ; Ship2
    integer  7,   0,  64,  28,  28,  14,  14    ; Drone0
    integer  8,  28,  64,  28,  28,  14,  14    ; Drone1
    integer  9,   0,  96,  40,  32,  20,  16    ; Tank0
    integer 10,  40,  96,  40,  32,  20,  16    ; Tank1
    integer 11, 128,  40,  12,   4,   6,   2    ; Shot
    integer 12, 128,  48,   8,   8,   4,   4    ; EnemyShot
    integer 13,   0, 128,  32,  32,  16,  16    ; Boom0
    integer 14,  32, 128,  32,  32,  16,  16    ; Boom1
    integer 15,  64, 128,  32,  32,  16,  16    ; Boom2
    integer 16,  96, 128,  32,  32,  16,  16    ; Boom3
    integer 17, 128, 128,  32,  32,  16,  16    ; Boom4
    integer 18, 160,  40,  20,  12,  10,   6    ; Life
    integer  0
```

Una sola rutina recorre una tabla:

```asm
; video.asm: regiones, el fondo con parallax, el suelo y las consultas al mapa de tiles
; ---------------------------------------------------------------------------
; _define_regions: define las regiones de la textura SELECCIONADA a partir de una tabla. R0 = la
; tabla: grupos de siete palabras (id, x, y, ancho, alto, punto de anclaje x, punto de anclaje y),
; terminados por un id 0. La tabla indica ancho y alto, como un artista; la GPU quiere la
; esquina incluida (x + ancho - 1) y un punto de anclaje en coordenadas de TEXTURA (la esquina
; más el desplazamiento de la tabla). Conserva todos los registros.
; ---------------------------------------------------------------------------
_define_regions:
    PUSHALL R0, R1, R2, R3, R4
.next:
    mov   R1, [R0]                  ; id: 0 termina la tabla
    jf    R1, .done
    out   GPU_SelectedRegion, R1
    mov   R2, [R0+1]                ; x
    mov   R3, [R0+2]                ; y
    out   GPU_RegionMinX, R2
    out   GPU_RegionMinY, R3
    mov   R1, [R0+3]
    iadd  R1, R2
    isub  R1, 1                     ; x máxima = x + ancho - 1
    out   GPU_RegionMaxX, R1
    mov   R1, [R0+4]
    iadd  R1, R3
    isub  R1, 1                     ; y máxima = y + alto - 1
    out   GPU_RegionMaxY, R1
    mov   R4, [R0+5]
    iadd  R2, R4
    out   GPU_RegionHotspotX, R2    ; punto de anclaje = esquina + desplazamiento
    mov   R4, [R0+6]
    iadd  R3, R4
    out   GPU_RegionHotspotY, R3
    iadd  R0, 7
    jmp   .next
.done:
    POPALL R0, R1, R2, R3, R4
    ret
```

`[R0+1]` ... `[R0+6]` leen los campos del grupo actual: el registro es la dirección y el desplazamiento es el campo. La
rutina dice qué recibe y que lo conserva todo, con `PUSHALL`/`POPALL` de `v32as.inc` (la
[convención de registros](04-assembly-essentials.es.md#una-convención-de-registros)); `.next` y `.done` son etiquetas *locales*.

```asm
; _init: define todas las regiones de ambas texturas; el mando 0 es el único que leemos.
_init:
    push  R0
    SELECT_TEXTURE TEX_SHEET
    mov   R0, _sheet_regions
    call  _define_regions
    SELECT_TEXTURE TEX_BACKDROP
    mov   R0, _backdrop_regions
    call  _define_regions
    SELECT_PAD 0
    pop   R0
    ret
```

El programa del paso 1 dibuja cada sprite una vez, para demostrar que la tabla es correcta:

```asm
; _draw_scene: unos cuantos sprites quietos, para demostrar que las regiones son correctas
_draw_scene:
    SELECT_TEXTURE TEX_BACKDROP
    SELECT_REGION REG_STARS
    DRAW  0, 0
    SELECT_REGION REG_MOUNTAINS
    DRAW  0, 220
    SELECT_TEXTURE TEX_SHEET
    SELECT_REGION REG_SHIP0
    DRAW  100, 150
    SELECT_REGION REG_DRONE0
    DRAW  400, 120
    SELECT_REGION REG_TANK0
    DRAW  480, 200
    SELECT_REGION REG_SHOT
    DRAW  200, 160
    SELECT_REGION REG_ENEMYSHOT
    DRAW  300, 100
    SELECT_REGION REG_BOOM2
    DRAW  520, 80
    SELECT_REGION REG_LIFE
    DRAW  100, 40
    ret
```

**Ahora deberías ver** un cielo estrellado con una luna, montañas, y una nave, un dron, un tanque, dos disparos, un
fotograma de explosión y un icono de vida, todos quietos.

```sh
$ cd examples/scroller/steps
$ v32as --build-scripts -o obj/step1-regions.vbin step1-regions.asm && ./Make.sh
$ v32sim -B StandardBios.v32 bin/step1-regions.v32
```

## Paso 2: una cámara y capas de parallax

El parallax es la ilusión de profundidad que se obtiene cuando las cosas lejanas se mueven más despacio que las
cercanas. Las estrellas se mueven a **0,1** de la cámara, las montañas a **0,35** y (a partir del paso 3) el suelo a
velocidad completa. La cámara es un float en RAM, `VAR_CAMERA`: una lectura es `mov R0, [VAR_CAMERA]` y una escritura
`mov [VAR_CAMERA], R0` (no existe "guardar un inmediato": hay que pasar por un registro). Cada capa es una imagen
exactamente tan ancha como la pantalla, dibujada en `-offset` y, cuando `offset > 0`, otra vez en `640 - offset`,
donde `offset = (int)(camera * factor) mod 640`:

```text
   pantalla: |<----- 640 ----->|
            [ copia A, desplazada -o ][ la copia B empieza en 640 - o ]
```

```asm
; ---------------------------------------------------------------------------
; _draw_layer: una capa de parallax. R0 = región, R1 = y (entero), R2 = factor (float):
; la capa se mueve a esa fracción de la velocidad de la cámara. Mide 640 de ancho y se repite: se
; dibuja en -offset y, cuando offset > 0, otra vez en 640 - offset, donde
; offset = (int)(camera * factor) mod 640. Conserva todos los registros.
; ---------------------------------------------------------------------------
_draw_layer:
    PUSHALL R3, R4
    out   GPU_SelectedRegion, R0
    mov   R3, [VAR_CAMERA]
    fmul  R3, R2
    cfi   R3                        ; el truncamiento de (int)(camera * factor)
    imod  R3, SCREEN_W              ; R3 = cuánto se ha deslizado esta capa
    mov   R4, R3
    NEG   R4
    DRAW  R4, R1                    ; la imagen, desplazada a la izquierda
    jf    R3, .done
    iadd  R4, SCREEN_W
    DRAW  R4, R1                    ; su repetición rellena el hueco de la derecha
.done:
    POPALL R3, R4
    ret
```

* `fmul R3, R2` multiplica la cámara por el factor float, `cfi` lo trunca (el `(int)` de la referencia) e `imod` lo
  reduce al rango de 0 a 639. Un dibujo que se sale en parte de la pantalla no es problema: la GPU lo recorta.
* `mov R2, 0.1` carga un *inmediato* float (un patrón de bits: `mov` no convierte).

```asm
; _draw_background: las estrellas (y superior = 0, 0.1 de la cámara), luego las montañas
; (y superior = 220, 0.35). Deja seleccionada la textura de la hoja. Conserva todos los registros.
_draw_background:
    PUSHALL R0, R1, R2
    SELECT_TEXTURE TEX_BACKDROP
    mov   R0, REG_STARS
    mov   R1, 0
    mov   R2, 0.1
    call  _draw_layer
    mov   R0, REG_MOUNTAINS
    mov   R1, 220
    mov   R2, 0.35
    call  _draw_layer
    SELECT_TEXTURE TEX_SHEET
    POPALL R0, R1, R2
    ret
```

La cámara se mueve en `_world_update`, que de momento son tres líneas:

```asm
_world_update:
    PUSHALL R0, R1
    mov   R0, [VAR_CAMERA]
    mov   R1, [VAR_SCROLL]
    fadd  R0, R1
    mov   [VAR_CAMERA], R0
.things:
    POPALL R0, R1
    ret
```

**Ahora deberías ver** las estrellas desplazándose despacio y las montañas más deprisa, sin fin.

> [!NOTE]
> No hay `CLEAR` en el estado de juego. La capa lejana es opaca y cubre toda la pantalla, así que cada píxel se
> sobrescribe de todos modos, y un borrado no es gratis: gasta media pantalla del presupuesto de píxeles de la GPU. (La
> pantalla final, que no tiene fondo, *sí* borra. Una compilación del juego terminado que borra al principio de cada
> fotograma de juego produce una captura idéntica byte a byte).

### Lo que cuesta una capa

La GPU puede dibujar el equivalente a 9 pantallas de píxeles por fotograma (2.073.600), y a cada dibujo se le cobra el
**tamaño de su región, recortado a la pantalla, sea visible o no**. Las estrellas miden 640 x 360 y se dibujan dos
veces (una cuando el desplazamiento es 0), las montañas 640 x 140: v32sim mide el paso 2 en un **30,9 % del
presupuesto de la GPU** y un 0,03 % de la CPU antes de dibujar un solo sprite
([Medir el presupuesto del fotograma](#medir-el-presupuesto-del-fotograma)). En Vircon32 el presupuesto que se agota es el de
píxeles de la GPU, no el de ciclos.

## Paso 3: terreno a partir de un mapa de tiles

El suelo y el techo de la cueva son tiles de 40 x 40. Un **mapa de tiles** es una cuadrícula de números, uno por
celda. El nuestro es un archivo binario por nivel, escrito por `make_assets.py` y leído con `datafile`: **palabras** de
32 bits en little-endian, por filas, **una palabra por tile**, sin cabecera
([capítulo 14](14-data-tilemaps-and-saves.es.md#mapas-de-tiles)). El número de tile es el **número de región**: 1 hierba, 2
tierra, 3 roca, y **0 significa que aquí no hay nada**. El archivo no dice qué tamaño tiene el mapa; lo dice
`defs.inc` (`MAP_COLS`, `MAP_ROWS`):

```asm
    jmp   _main

_terrain1:
    datafile "../assets/terrain1.bin"
```

La CPU empieza en la primera palabra del cartucho y el mapa son datos, así que primero va un `jmp _main`. `datafile`
pone las palabras del archivo en la ROM en esa etiqueta, y **la ROM se puede leer**: `mov R0, [R1]` con `R1` apuntando
dentro del mapa lee un tile (escribir provocaría `InvalidMemoryWrite`, y el mapa nunca cambia). El mismo mapa que ve el
generador, como caracteres (`.` vacío, `=` hierba, `#` tierra, `R` roca), es lo que [starfall.md](../starfall.es.md) llama
el terreno; las palabras son `0 1 2 3` en ese orden.

### Dibujar los tiles visibles

```asm
; ---------------------------------------------------------------------------
; _draw_ground: los tiles de las columnas en pantalla: primera = cámara / 40, y 17 columnas
; (16 llenan la pantalla, la última rellena el hueco cuando la cámara está a mitad de un tile),
; nunca más allá de la última columna. Una columna se recorre de arriba abajo sumando el ancho
; del mapa a un puntero; un tile vacío (0) no cuesta ningún comando de la GPU. Conserva todos los registros.
; ---------------------------------------------------------------------------
_draw_ground:
    PUSHALL R0, R1, R2, R3, R4, R5, R6
    mov   R6, [VAR_CAMERA]
    cfi   R6                        ; R6 = cámara en píxeles enteros
    mov   R0, R6
    idiv  R0, TILE                  ; R0 = primera columna
    mov   R1, R0
    imul  R1, TILE
    isub  R1, R6                    ; R1 = x en pantalla de esa columna (0 o algo menos)
    mov   R2, 17                    ; R2 = columnas que quedan por dibujar
    mov   R3, [VAR_MAP]
    iadd  R3, R0                    ; R3 = dirección de la fila 0 de esa columna
.column:
    mov   R4, R0
    ige   R4, MAP_COLS
    jt    R4, .done                 ; nunca leer más allá del borde derecho del mapa
    mov   R4, R3                    ; R4 recorre la columna hacia abajo
    mov   R5, 0                     ; R5 = y en pantalla
.tile:
    mov   R6, [R4]                  ; el número de tile es el número de región
    jf    R6, .empty
    out   GPU_SelectedRegion, R6
    out   GPU_DrawingPointX, R1
    out   GPU_DrawingPointY, R5
    out   GPU_Command, GPUCommand_DrawRegion
.empty:
    iadd  R4, MAP_COLS              ; la fila siguiente: un ancho de mapa más adelante
    iadd  R5, TILE
    mov   R6, R5
    ilt   R6, 360
    jt    R6, .tile
    iadd  R1, TILE
    iadd  R0, 1
    iadd  R3, 1
    isub  R2, 1
    jt    R2, .column
.done:
    POPALL R0, R1, R2, R3, R4, R5, R6
    ret
```

* `primera = cámara / 40` es la primera columna que está al menos en parte en pantalla, y `primera * 40 - cámara` es la
  x en pantalla de su borde izquierdo, entre -39 y 0: este desplazamiento da un desplazamiento suave, al píxel, sobre
  una cuadrícula gruesa.
* **17 columnas, no 16**: cuando la cámara está a mitad de un tile, una más rellena el hueco de la derecha.
* El bucle interior recorre la columna con un **puntero**: la celda de abajo está *un ancho de mapa más adelante*.
* `jf R6, .empty` se salta el tile 0: una celda vacía no cuesta ningún comando de la GPU.

La cámara ahora se detiene al final del mapa, en 3.360 (una constante float, `END_X`):

```asm
_world_update:
    PUSHALL R0, R1
    mov   R0, [VAR_CAMERA]
    mov   R1, R0
    flt   R1, END_X
    jf    R1, .at_end
    mov   R1, [VAR_SCROLL]
    fadd  R0, R1
    mov   [VAR_CAMERA], R0
    jmp   .things
.at_end:
    mov   R0, END_X
    mov   [VAR_CAMERA], R0            ; la cámara se detiene al final del mapa ...
.things:
    POPALL R0, R1
    ret
```

### Consultar un tile

El suelo, los disparos y la nave hacen todos la misma pregunta, "¿qué hay en esta posición del mundo?":

```asm
; ---------------------------------------------------------------------------
; _tile_at: R0 = columna, R1 = fila (enteros) -> R0 = el número de tile, 0 para una celda
; vacía y para cualquier cosa fuera del mapa. Conserva todos salvo R0.
; ---------------------------------------------------------------------------
_tile_at:
    push  R1
    push  R2
    mov   R2, R0
    ilt   R2, 0
    jt    R2, .none
    mov   R2, R0
    ige   R2, MAP_COLS
    jt    R2, .none
    mov   R2, R1
    ilt   R2, 0
    jt    R2, .none
    mov   R2, R1
    ige   R2, MAP_ROWS
    jt    R2, .none
    imul  R1, MAP_COLS              ; índice = fila * ancho + columna
    iadd  R1, R0
    mov   R2, [VAR_MAP]
    iadd  R1, R2
    mov   R0, [R1]                  ; la ROM se puede leer: esta es la consulta
    jmp   .finish
.none:
    mov   R0, 0
.finish:
    pop   R2
    pop   R1
    ret
```

```asm
; ---------------------------------------------------------------------------
; _solid_at: el tile en una posición del MUNDO. R0 = x, R1 = y (floats) -> R0 = el número
; de tile, 0 si está vacío o fuera del mapa. La celda es (int)x / 40 y (int)y / 40: la
; conversión y la división truncan ambas hacia cero, como en la compilación de C++.
; Conserva todos salvo R0.
; ---------------------------------------------------------------------------
_solid_at:
    push  R1
    cfi   R0
    idiv  R0, TILE
    cfi   R1
    idiv  R1, TILE
    call  _tile_at
    pop   R1
    ret
```

La celda es `(int)x / 40`, `(int)y / 40`: `cfi` trunca un float hacia cero, e `idiv` también trunca hacia cero, así que
son exactamente las operaciones de la compilación de C++ (una posición justo a la izquierda del mapa, `-5 / 40`, es la
columna 0, no la -1: la referencia hace lo mismo, y nada en el juego llega ahí).

**Ahora deberías ver** un suelo de hierba ondulado a lo largo de la parte inferior y un techo rocoso en algunos
tramos, desplazándose hasta el final del mapa y deteniéndose.

## Paso 4: la nave

Una nave que diriges, con una llama animada, que no puede salir de la pantalla y pierde una vida si toca el suelo. La
nave está en coordenadas del mundo, como floats, y **viaja con la cámara**: cada fotograma se mueve según la velocidad
de desplazamiento más 3 píxeles en la dirección de la cruceta, y luego se limita a `[camera + 24, camera + 616]` por
`[20, 340]`.

```asm
; ---------------------------------------------------------------------------
; _ship_update: mover, mantener dentro de la pantalla, animar la llama, disparar, descontar la
; protección. Conserva todos los registros.
; ---------------------------------------------------------------------------
_ship_update:
    PUSHALL R0, R1, R2, R3, R4
    mov   R0, [VAR_SHIP_ALIVE]
    jf    R0, .done
    HELD  R0, INP_GamepadRight      ; dx = derecha - izquierda: -1, 0 o 1
    HELD  R1, INP_GamepadLeft
    isub  R0, R1
    cif   R0
    fmul  R0, 3.0                   ; la velocidad propia de la nave: 3 píxeles por fotograma
    mov   R1, [VAR_SCROLL]
    fadd  R1, R0                    ; desplazamiento + dx * 3
    mov   R2, [VAR_SHIP_X]
    fadd  R2, R1
    HELD  R0, INP_GamepadDown       ; dy = abajo - arriba (la y crece hacia abajo)
    HELD  R1, INP_GamepadUp
    isub  R0, R1
    cif   R0
    fmul  R0, 3.0
    mov   R3, [VAR_SHIP_Y]
    fadd  R3, R0
    mov   R4, [VAR_CAMERA]          ; mantenerla en pantalla: x en [camera + 24, camera + 616]
    fadd  R4, 24.0
    fmax  R2, R4
    mov   R4, [VAR_CAMERA]
    fadd  R4, 640.0
    fsub  R4, 24.0
    fmin  R2, R4
    fmax  R3, 20.0                  ; e y en [20, 340]
    fmin  R3, 340.0
    mov   [VAR_SHIP_X], R2
    mov   [VAR_SHIP_Y], R3
    mov   R0, [VAR_SHIP_ANIM]       ; la llama: 3 fotogramas de 4 ticks, en bucle
    iadd  R0, 1
    mov   R1, R0
    ige   R1, 12
    jf    R1, .anim_ok
    mov   R0, 0
.anim_ok:
    mov   [VAR_SHIP_ANIM], R0
    mov   R0, [VAR_SHIP_CD]
    jf    R0, .cooled
    isub  R0, 1
    mov   [VAR_SHIP_CD], R0
.cooled:
    jt    R0, .protect              ; el cañón aún se está enfriando
    HELD  R0, INP_GamepadButtonA    ; mantenido, no pulsado: mantener A es disparo automático
    jf    R0, .protect
    mov   R0, R2                    ; el disparo sale del morro, 24 píxeles por delante
    fadd  R0, 24.0
    mov   R1, R3
    call  _fire_shot                ; (si el pool está lleno no hay disparo, pero ...)
    mov   R0, FIRE_DELAY
    mov   [VAR_SHIP_CD], R0
    SFX   SND_SHOOT, 0.35           ; ... el sonido y el enfriamiento ocurren igualmente
.protect:
    mov   R0, [VAR_SHIP_PROT]
    jf    R0, .done
    isub  R0, 1
    mov   [VAR_SHIP_PROT], R0
.done:
    POPALL R0, R1, R2, R3, R4
    ret
```

* `HELD R0, INP_GamepadRight` (de `hw.inc`) lee el botón y deja **0 o 1**; `derecha - izquierda` es -1, 0 o 1, `cif`
  lo convierte en float y `fmul` por 3.0 da el paso. Sin bifurcaciones.
* `fmax` y `fmin` son la limitación: `x = fmax(x, lo)` y luego `fmin(x, hi)`.
* La llama es un contador de 0 a 11: tres fotogramas de cuatro ticks, así que la región es `REG_SHIP0 + anim / 4`.
* El cañón: `HELD`, no `PRESSED`: mantener A es disparo automático, limitado por el enfriamiento (7 fotogramas).
  Cuando el pool de disparos está lleno no hay disparo, pero el enfriamiento y el sonido ocurren igualmente, como en
  la referencia.

**Protección.** Tras cada golpe la nave queda protegida durante 120 fotogramas y **parpadea**:

```asm
; ---------------------------------------------------------------------------
; _ship_draw: tres fotogramas de llama de 4 ticks. Mientras está protegida, la nave solo se dibuja
; cuando (protección / 4) es par: parpadea. Conserva todos los registros.
; ---------------------------------------------------------------------------
_ship_draw:
    PUSHALL R0, R1, R2
    mov   R0, [VAR_SHIP_ALIVE]
    jf    R0, .done
    mov   R0, [VAR_SHIP_PROT]
    idiv  R0, 4
    and   R0, 1
    jt    R0, .done                 ; un grupo impar de 4 fotogramas: oculta (0 siempre se muestra)
    mov   R0, [VAR_SHIP_ANIM]
    idiv  R0, 4
    iadd  R0, REG_SHIP0
    out   GPU_SelectedRegion, R0
    mov   R0, [VAR_SHIP_X]
    call  _to_screen
    mov   R1, [VAR_SHIP_Y]
    cfi   R1
    DRAW  R0, R1
.done:
    POPALL R0, R1, R2
    ret
```

`(protección / 4) and 1` vale 1 en uno de cada dos grupos de cuatro fotogramas: una comprobación de bit con el `and`
bit a bit.

**Colisión con el terreno.** La nave recibe un golpe cuando cualquiera de cinco puntos está en un tile sólido:
`(x+18, y)`, `(x-18, y-8)`, `(x-18, y+8)`, `(x, y+11)`, `(x, y-11)`:

```asm
; _ship_in_terrain: ¿está alguno de cinco puntos de la nave sobre un tile sólido? (x+18, y), (x-18, y-8),
; (x-18, y+8), (x, y+11), (x, y-11) -> R0 = 1 o 0. Conserva todos salvo R0.
_ship_in_terrain:
    PUSHALL R1, R2, R3
    mov   R2, [VAR_SHIP_X]
    mov   R3, [VAR_SHIP_Y]
    mov   R0, R2
    fadd  R0, 18.0
    mov   R1, R3
    call  _solid_at
    jt    R0, .hit
    mov   R0, R2
    fsub  R0, 18.0
    mov   R1, R3
    fsub  R1, 8.0
    call  _solid_at
    jt    R0, .hit
    mov   R0, R2
    fsub  R0, 18.0
    mov   R1, R3
    fadd  R1, 8.0
    call  _solid_at
    jt    R0, .hit
    mov   R0, R2
    mov   R1, R3
    fadd  R1, 11.0
    call  _solid_at
    jt    R0, .hit
    mov   R0, R2
    mov   R1, R3
    fsub  R1, 11.0
    call  _solid_at
    jt    R0, .hit
    mov   R0, 0
    jmp   .finish
.hit:
    mov   R0, 1
.finish:
    POPALL R1, R2, R3
    ret
```

```asm
; ---------------------------------------------------------------------------
; _ship_hit: no pasa nada si la nave está protegida o ya no está. Si no: una explosión en
; la nave, el sonido de daño, una vida menos. Sin vidas, la nave desaparece y el nivel
; se pierde (la pantalla final llega 150 fotogramas después); si no, la nave vuelve a empezar
; 100 píxeles por delante de la cámara, protegida. Conserva todos los registros.
; ---------------------------------------------------------------------------
_ship_hit:
    PUSHALL R0, R1
    mov   R0, [VAR_SHIP_ALIVE]
    jf    R0, .done
    mov   R0, [VAR_SHIP_PROT]
    jt    R0, .done
    mov   R0, [VAR_SHIP_X]
    mov   R1, [VAR_SHIP_Y]
    call  _explode
    SFX   SND_HURT, 0.8
    mov   R0, [VAR_LIVES]
    isub  R0, 1
    mov   [VAR_LIVES], R0
    igt   R0, 0
    jt    R0, .respawn
    mov   R0, 0
    mov   [VAR_SHIP_ALIVE], R0
    mov   R0, PHASE_LOST
    mov   [VAR_PHASE], R0
    mov   R0, LOST_TIME
    mov   [VAR_TIMER], R0
    jmp   .done
.respawn:
    call  _ship_spawn_start
.done:
    POPALL R0, R1
    ret
```

Un golpe no hace nada si la nave está protegida o ya no está. Si no, cuesta una vida; la última vida termina el nivel
(`PHASE_LOST`, un temporizador de 150 fotogramas); si no, la nave vuelve a empezar 100 píxeles por delante de la
cámara, protegida. (Desde el paso 6 hay también una explosión; desde el paso 8, el sonido de daño).

**Ahora deberías ver** tu nave animada volando sobre la escena en movimiento. Vuela contra el suelo y volverá
parpadeando a su posición inicial.

## Paso 5: disparos, una estructura de arrays

La nave dispara mientras se mantiene A, como mucho una vez cada 7 fotogramas. Un disparo necesita una posición y un
indicador de "en uso"; hay como mucho 24, como tres arrays paralelos (`SHOT_ON`, `SHOT_X`, `SHOT_Y`, la disposición
del [plan de memoria](#memoria-pools-en-lugar-de-un-montón)). Disparar es una búsqueda lineal de una casilla libre:

```asm
; _fire_shot: R0 = x, R1 = y (floats): ocupa una casilla libre. No hace nada si el pool está
; lleno. Conserva todos los registros.
_fire_shot:
    PUSHALL R2, R3
    mov   R2, 0                     ; R2 = índice de casilla
.search:
    mov   R3, [R2+SHOT_ON]
    jf    R3, .found                ; una casilla libre
    iadd  R2, 1
    mov   R3, R2
    ilt   R3, MAX_SHOTS
    jt    R3, .search
    jmp   .done                     ; el pool está lleno: no hay disparo
.found:
    mov   R3, 1
    mov   [R2+SHOT_ON], R3
    mov   [R2+SHOT_X], R0
    mov   [R2+SHOT_Y], R1
.done:
    POPALL R2, R3
    ret
```

El bucle tiene la forma que verás en todas las rutinas de pools: *índice, comprobación, incremento, comparación con el
tamaño, salto atrás*; `ilt R3, MAX_SHOTS` deja 1 o 0 para `jt`. Un disparo avanza `7 + desplazamiento` por fotograma
(así deja atrás la pantalla) y muere pasado el borde derecho o cuando su centro está en un tile sólido:

```asm
; _update_shots: un disparo avanza 7 + la velocidad de desplazamiento (así deja atrás la pantalla) y muere
; pasado el borde derecho (camera + 640 + 20) o cuando su centro está en un tile sólido.
; Conserva todos los registros.
_update_shots:
    PUSHALL R0, R1, R2, R3, R4
    mov   R3, [VAR_SCROLL]
    fadd  R3, 7.0                   ; 7 + desplazamiento: cuánto avanza un disparo cada fotograma
    mov   R4, [VAR_CAMERA]
    fadd  R4, 660.0                 ; el borde derecho más 20 (exacto en un float)
    mov   R2, 0
.next:
    mov   R0, [R2+SHOT_ON]
    jf    R0, .skip
    mov   R0, [R2+SHOT_X]
    fadd  R0, R3
    mov   [R2+SHOT_X], R0
    mov   R1, R0
    fgt   R1, R4
    jt    R1, .free
    mov   R1, [R2+SHOT_Y]
    call  _solid_at
    jf    R0, .skip
.free:
    mov   R0, 0
    mov   [R2+SHOT_ON], R0          ; liberar una casilla es borrar su indicador
.skip:
    iadd  R2, 1
    mov   R0, R2
    ilt   R0, MAX_SHOTS
    jt    R0, .next
    POPALL R0, R1, R2, R3, R4
    ret
```

**Liberar una casilla es borrar su palabra `ON`.** Nada más; los `X` e `Y` antiguos se ignoran hasta que la casilla se
vuelve a ocupar. El dibujo recorre el pool y solo le pide a la GPU lo que se puede ver; `_sees` es la comprobación,
"¿está en pantalla un objeto centrado en `x`, de `half` píxeles de ancho a cada lado?":

```asm
; ---------------------------------------------------------------------------
; _sees: ¿está en pantalla algo centrado en la x del mundo? R0 = x, R1 = la mitad de su ancho
; (floats) -> R0 = 1 o 0:  x + half > camera  y  x - half < camera + 640.
; Conserva todos salvo R0.
; ---------------------------------------------------------------------------
_sees:
    PUSHALL R1, R2, R3
    mov   R2, [VAR_CAMERA]
    mov   R3, R0
    fadd  R3, R1
    fgt   R3, R2
    fsub  R0, R1
    fadd  R2, 640.0
    flt   R0, R2
    and   R0, R3
    POPALL R1, R2, R3
    ret
```

**La GPU cobra los dibujos fuera de pantalla**, así que nunca pidas uno que puedas demostrar que es invisible: una
comparación y un salto salen más baratos que los píxeles.

```asm
; _draw_shots: dibuja los disparos vivos que están en pantalla. Conserva todos los registros.
_draw_shots:
    PUSHALL R0, R1, R2, R3
    SELECT_REGION REG_SHOT
    mov   R2, 0
.next:
    mov   R0, [R2+SHOT_ON]
    jf    R0, .skip
    mov   R0, [R2+SHOT_X]
    mov   R1, 10.0                  ; la mitad de su ancho (6) más 4
    call  _sees
    jf    R0, .skip
    mov   R0, [R2+SHOT_X]
    call  _to_screen
    mov   R1, [R2+SHOT_Y]
    cfi   R1
    DRAW  R0, R1
.skip:
    iadd  R2, 1
    mov   R0, R2
    ilt   R0, MAX_SHOTS
    jt    R0, .next
    POPALL R0, R1, R2, R3
    ret

; ---------------------------------------------------------------------------
; Disparos enemigos: un array de registros de ES_SIZE palabras (ES_ON, ES_X, ES_Y, ES_VX, ES_VY).
; Un disparo enemigo es la DIRECCIÓN de su registro y un campo es [R5+ES_X].
; ---------------------------------------------------------------------------
```

**Ahora deberías ver** un chorro de disparos amarillos saliendo de la nave mientras mantienes A, que desaparecen en el
borde derecho o en el terreno.

## Paso 6: oleadas, drones y colisiones

### Registros y tipos

Un dron tiene más campos que un disparo, y cada uno se usa junto con los demás, así que los enemigos son un array de
**registros** de `E_SIZE` palabras. Drones y tanques comparten el registro (un dron usa `E_A` para la altura alrededor
de la que zigzaguea, un tanque para su contador de recarga) y tienen un pool cada uno: primero los tanques, luego los
drones, que es el orden en que se actualizan y se dibujan. Lo que difiere *entre tipos* y necesita el código común es
un **descriptor** en ROM, uno por tipo: la mitad de la caja de colisión (floats), los puntos de vida, la puntuación,
la primera región de la animación, los ticks por fotograma y dónde está su pool:

```asm
_kind_drone:
    float   13.0, 12.0
    integer 2, 100, REG_DRONE0, DRONE_TICKS
    float   40.0
    integer DRONES, DRONES_END
_kind_tank:
    float   19.0, 15.0
    integer 5, 250, REG_TANK0, TANK_TICKS
    float   60.0
    integer TANKS, TANKS_END
```

Las rutinas de colisión reciben el *tipo* en un registro y a través de él encuentran todo lo demás (medias dimensiones,
puntos, límites del pool), igual que un objeto guarda un puntero a su clase.

### La tabla de oleadas

¿*Cuándo* aparece cada enemigo? Una **tabla de oleadas**: una lista ordenada por x de `(x, tipo, cantidad, y, separación)`,
escrita por `make_assets.py` como código fuente de ensamblador con una macro:

```asm
%macro WAVE 5
    integer %1, %2, %3, %4, %5
%endmacro
%macro WAVE_END 0
    integer -1, 0, 0, 0, 0
%endmacro
%include "assets/levels.inc"
```

```asm
_waves1:
    WAVE  700, KIND_DRONE, 4, 150,  50
    WAVE 1000, KIND_DRONE, 3, 120,  60
    WAVE 1150, KIND_TANK, 1,   0,   0
    ...
    WAVE_END
```

(`levels.inc` contiene también un *descriptor de nivel* por nivel: nombre, mapa, velocidad de desplazamiento como
directiva `float`, oleadas). La tabla está ordenada, así que solo se mira su siguiente entrada: `VAR_WAVEPTR`, una
**dirección** de la ROM, apunta a ella. Una oleada toca cuando `camera + 640 + 60 >= x`:

```asm
; ---------------------------------------------------------------------------
; _spawn_waves: lanza cada oleada a la que le toca. Una oleada es  x, tipo, cantidad, y, separación  y la
; tabla está ordenada por x, así que solo se mira la siguiente (VAR_WAVEPTR apunta a ella):
; le toca cuando camera + 640 + 60 >= x. Una x de -1 termina la tabla. Pueden lanzarse
; varias oleadas en un fotograma. Conserva todos los registros.
; ---------------------------------------------------------------------------
_spawn_waves:
    PUSHALL R0, R1, R5
    mov   R5, [VAR_WAVEPTR]
.next:
    mov   R0, [R5]                  ; x
    mov   R1, R0
    ilt   R1, 0
    jt    R1, .done                 ; el marcador de fin
    cif   R0
    mov   R1, [VAR_CAMERA]
    fadd  R1, 640.0
    fadd  R1, 60.0                  ; 60 píxeles más allá del borde derecho de la pantalla
    fge   R1, R0
    jf    R1, .done                 ; todavía no: ni nada de lo que viene detrás
    call  _launch_wave
    iadd  R5, WAVE_SIZE
    jmp   .next
.done:
    mov   [VAR_WAVEPTR], R5
    POPALL R0, R1, R5
    ret
```

```asm
; _launch_wave: R5 = la oleada. El primer enemigo está en x, los siguientes `gap` píxeles más
; a la derecha, todos a la altura y; si el pool no tiene casilla libre, se omite el resto de la oleada.
; Conserva todos los registros.
_launch_wave:
    PUSHALL R0, R1, R2, R3, R4, R6, R7
    mov   R6, DRONES
    mov   R7, DRONES_END
    mov   R4, [R5+1]                ; tipo
    ieq   R4, KIND_TANK
    jf    R4, .pool
    mov   R6, TANKS
    mov   R7, TANKS_END
.pool:
    mov   R3, 0                     ; R3 = i, el enemigo de la oleada que se está lanzando
.enemy:
    mov   R0, R3
    mov   R1, [R5+2]
    ige   R0, R1                    ; ¿se alcanzó la cantidad?
    jt    R0, .done
    call  _acquire
    jf    R0, .done                 ; ninguna casilla libre: el resto de la oleada se pierde
    mov   R1, [R5+4]                ; x = x de la oleada + i * separación  (enteros, luego un float)
    imul  R1, R3
    mov   R2, [R5]
    iadd  R1, R2
    cif   R1
    mov   R2, [R5+3]
    cif   R2                        ; y
    mov   R4, [R5+1]
    jt    R4, .tank
    call  _spawn_drone
    jmp   .launched
.tank:
    call  _spawn_tank
.launched:
    iadd  R3, 1
    jmp   .enemy
.done:
    POPALL R0, R1, R2, R3, R4, R6, R7
    ret
```

`x + i * gap` es aritmética entera y solo después se convierte en float, como en la referencia; cuando `_acquire` no
encuentra ningún registro libre, se omite el resto de la oleada.

### Drones: el SIN de la CPU

Un dron se mueve 1,2 píxeles a la izquierda cada fotograma y zigzaguea: `y = base + 32 * sin(phase)`, donde la fase
empieza en `x * 0.02` (los vecinos de una fila van desfasados) y crece en 0,07 cada fotograma **antes** de usarse:

```asm
; ---------------------------------------------------------------------------
; _update_drones: el tinte descuenta, la fase del seno crece en 0.07 ANTES de usarse,
;   x -= 1.2,   y = base + 32 * sin(phase)
; y muere sin ruido 40 píxeles a la izquierda de la cámara. Conserva todos los registros.
; ---------------------------------------------------------------------------
_update_drones:
    PUSHALL R0, R1, R2, R5
    mov   R5, DRONES
.next:
    mov   R0, [R5+E_ON]
    jf    R0, .skip
    mov   R0, [R5+E_FLASH]
    jf    R0, .no_flash
    isub  R0, 1
    mov   [R5+E_FLASH], R0
.no_flash:
    mov   R0, [R5+E_B]              ; fase += 0.07
    fadd  R0, 0.07
    mov   [R5+E_B], R0
    sin   R0                        ; el SIN de la CPU: una instrucción, en radianes
    fmul  R0, 32.0                  ; 32 píxeles de amplitud
    mov   R1, [R5+E_A]
    fadd  R1, R0
    mov   [R5+E_Y], R1
    mov   R0, [R5+E_X]
    fadd  R0, -1.2
    mov   [R5+E_X], R0
    mov   R1, [R5+E_ANIM]           ; 2 fotogramas de 12 ticks
    iadd  R1, 1
    mov   R2, R1
    ige   R2, DRONE_ANIM_LEN
    jf    R2, .anim_ok
    mov   R1, 0
.anim_ok:
    mov   [R5+E_ANIM], R1
    mov   R1, [VAR_CAMERA]
    fsub  R1, 40.0
    flt   R0, R1
    jf    R0, .skip
    mov   R0, 0
    mov   [R5+E_ON], R0
.skip:
    iadd  R5, E_SIZE
    mov   R0, R5
    ilt   R0, DRONES_END
    jt    R0, .next
    POPALL R0, R1, R2, R5
    ret
```

`sin R0` es una sola instrucción, con radianes de entrada y de salida. Esa es toda la onda. (Comprobado contra el
modelo en Python en un fotograma del sector 1: la `y` de los drones coincide con `base + 32*sin(phase)` en precisión
simple hasta la última cifra).

### Colisiones

Dos cajas se solapan cuando `|dx| < half_w_a + half_w_b` y `|dy| < half_h_a + half_h_b`, con centros float:

```asm
; _touches: caja A: R0 = x, R1 = y, R2 = medio ancho, R3 = medio alto; caja B: R4, R5, R6, R7
; lo mismo (todo floats) -> R0 = 1 o 0. Conserva todos salvo R0.
_touches:
    PUSHALL R1, R2, R3, R4, R5, R6, R7
    fsub  R0, R4
    fabs  R0
    fadd  R2, R6
    flt   R0, R2                    ; |dx| < half_w_a + half_w_b
    fsub  R1, R5
    fabs  R1
    fadd  R3, R7
    flt   R1, R3                    ; |dy| < half_h_a + half_h_b
    and   R0, R1                    ; las comparaciones dan 0 o 1, así que AND es "ambas"
    POPALL R1, R2, R3, R4, R5, R6, R7
    ret
```

La convención es el contrato: la caja A en R0 a R3, la caja B en R4 a R7, la respuesta en R0, y nada más se toca.
Disparos contra un pool:

```asm
; ---------------------------------------------------------------------------
; _shots_vs_pool: cada disparo vivo contra cada enemigo vivo del pool de un tipo (R10 = el
; descriptor del tipo, que dice dónde está su pool). Un impacto hace 1 de daño al enemigo y gasta
; el disparo, y un disparo alcanza como mucho a un enemigo: el primero que encuentra.
; Conserva todos los registros.
; ---------------------------------------------------------------------------
_shots_vs_pool:
    PUSHALL R0, R1, R2, R3, R4, R5, R6, R7, R8, R9
    mov   R8, 0                     ; R8 = índice del disparo
.shot:
    mov   R0, [R8+SHOT_ON]
    jf    R0, .next_shot
    mov   R9, [R10+K_POOL]          ; R9 = registro del enemigo
.enemy:
    mov   R0, [R9+E_ON]
    jf    R0, .next_enemy
    mov   R0, [R8+SHOT_X]           ; caja A: el disparo
    mov   R1, [R8+SHOT_Y]
    mov   R2, 6.0
    mov   R3, 2.0
    mov   R4, [R9+E_X]              ; caja B: el enemigo
    mov   R5, [R9+E_Y]
    mov   R6, [R10+K_HALFW]
    mov   R7, [R10+K_HALFH]
    call  _touches
    jf    R0, .next_enemy
    mov   R0, 0                     ; un impacto: el disparo se gasta ...
    mov   [R8+SHOT_ON], R0
    mov   R0, R9                    ; ... y el enemigo recibe 1 de daño
    mov   R1, 1
    call  _enemy_hit
    jmp   .next_shot                ; este disparo ya no está: no probar el resto
.next_enemy:
    iadd  R9, E_SIZE
    mov   R0, [R10+K_POOL_END]
    mov   R1, R9
    ilt   R1, R0
    jt    R1, .enemy
.next_shot:
    iadd  R8, 1
    mov   R0, R8
    ilt   R0, MAX_SHOTS
    jt    R0, .shot
    POPALL R0, R1, R2, R3, R4, R5, R6, R7, R8, R9
    ret
```

Un impacto quita un punto de vida al enemigo, inicia su destello rojo de 4 fotogramas, gasta el disparo, y **un
disparo alcanza como mucho a un enemigo**: el `jmp .next_shot`. Los drones se comprueban antes que los tanques. Con
cero puntos de vida, un enemigo muere en el acto:

```asm
; _enemy_hit: R0 = el registro del enemigo, R1 = daño, R10 = su tipo. Resta los puntos de vida,
; inicia el destello rojo y, con 0 o menos, libera el registro, lo hace explotar y suma puntos.
; Conserva todos los registros.
_enemy_hit:
    PUSHALL R0, R1, R2, R3, R4
    mov   R2, [R0+E_HP]
    isub  R2, R1
    mov   [R0+E_HP], R2
    mov   R3, FLASH_TIME
    mov   [R0+E_FLASH], R3
    igt   R2, 0
    jt    R2, .done
    mov   R3, 0
    mov   [R0+E_ON], R3
    mov   R2, R0
    mov   R0, [R2+E_X]
    mov   R1, [R2+E_Y]
    call  _explode
    mov   R3, [R10+K_POINTS]
    mov   R4, [VAR_SCORE]
    iadd  R4, R3
    mov   [VAR_SCORE], R4
.done:
    POPALL R0, R1, R2, R3, R4
    ret
```

El dron tiene 2 puntos de vida y el tanque 5. **La nave contra un enemigo** es la misma comprobación con la caja de la
nave (18 x 9): el otro objeto recibe *5 de daño*, así que muere, y la nave recibe un golpe (que no hace nada si está
protegida).

### Explosiones, el destello y el HUD

Una baja produce una **explosión**: un registro de cuatro palabras, `BL_AGE` cuenta de 0 a 19, la imagen es
`REG_BOOM0 + age / 4`, y al llegar a 20 la casilla se libera.

```asm
; _explode: R0 = x, R1 = y (floats): una explosión ahí, y su estruendo. Conserva todos los registros.
_explode:
    PUSHALL R2, R3
    mov   R2, BLASTS
.search:
    mov   R3, [R2+BL_ON]
    jf    R3, .found
    iadd  R2, BL_SIZE
    mov   R3, R2
    ilt   R3, BLASTS_END
    jt    R3, .search
    jmp   .sound                    ; ninguna casilla libre: sin imagen, pero con sonido
.found:
    mov   R3, 1
    mov   [R2+BL_ON], R3
    mov   [R2+BL_X], R0
    mov   [R2+BL_Y], R1
    mov   R3, 0
    mov   [R2+BL_AGE], R3
.sound:
    SFX   SND_BOOM, 0.6
    POPALL R2, R3
    ret
```

Un enemigo alcanzado se dibuja con un color multiplicador rojo durante 4 fotogramas. **El color multiplicador es un
estado de la GPU que persiste**, así que la rutina lo vuelve a poner en blanco tras el dibujo que lo necesitaba (y
`TINT` usa `R0` como registro auxiliar, así que el código guarda la x en `R2`):

```asm
; _draw_pool: R8 = primer registro, R9 = final, R10 = el descriptor del tipo. Conserva todos los registros.
_draw_pool:
    PUSHALL R0, R1, R2, R3, R8
.next:
    mov   R0, [R8+E_ON]
    jf    R0, .skip
    mov   R0, [R8+E_X]
    mov   R1, [R10+K_HALFW]
    fadd  R1, 4.0
    call  _sees
    jf    R0, .skip
    mov   R0, [R8+E_ANIM]           ; fotograma = región + anim / ticks por fotograma
    mov   R1, [R10+K_TICKS]
    idiv  R0, R1
    mov   R1, [R10+K_REGION]
    iadd  R0, R1
    out   GPU_SelectedRegion, R0
    mov   R0, [R8+E_X]
    call  _to_screen
    mov   R2, R0                    ; (TINT usa R0 como registro auxiliar)
    mov   R1, [R8+E_Y]
    cfi   R1
    mov   R3, [R8+E_FLASH]
    jf    R3, .draw
    TINT  FLASH_COLOR               ; el color multiplicador sigue puesto hasta que lo restablezcamos
.draw:
    DRAW  R2, R1
    jf    R3, .skip
    TINT  COLOR_WHITE
.skip:
    iadd  R8, E_SIZE
    mov   R0, R8
    ilt   R0, R9
    jt    R0, .next
    POPALL R0, R1, R2, R3, R8
    ret
```

El HUD es texto blanco sobre la acción: `SCORE` en (10, 6), la puntuación con seis dígitos en (70, 6), un icono de vida
por cada vida en `x = 300 + 26 * i` y el nombre del sector alineado a la derecha hasta x = 630. El texto usa la fuente
de la BIOS (textura -1, un glifo de 10 x 20 por carácter; el número de región *es* el código del carácter):

```asm
; ---------------------------------------------------------------------------
; _draw_text: R0 = x, R1 = y (arriba a la izquierda), R2 = cadena, R3 = escala (un número entero),
; R4 = color. La escala 1 usa el comando de dibujo normal, una mayor el comando con zoom
; (un dibujo con zoom cuesta un 15 % más de píxeles). Conserva todos los registros.
; ---------------------------------------------------------------------------
_draw_text:
    PUSHALL R0, R2, R5, R6, R7
    mov   R5, BIOS_TEXTURE
    out   GPU_SelectedTexture, R5
    out   GPU_MultiplyColor, R4
    mov   R5, R3
    cif   R5
    out   GPU_DrawingScaleX, R5     ; escala y color son estado de la GPU: se restablecen abajo
    out   GPU_DrawingScaleY, R5
    mov   R7, GPUCommand_DrawRegion
    mov   R5, R3
    ieq   R5, 1
    jt    R5, .plain
    mov   R7, GPUCommand_DrawRegionZoomed
.plain:
    mov   R5, R3
    imul  R5, CHAR_W                ; R5 = cuánto avanza cada carácter
    out   GPU_DrawingPointY, R1
.char:
    mov   R6, [R2]
    jf    R6, .done
    out   GPU_SelectedRegion, R6
    out   GPU_DrawingPointX, R0
    out   GPU_Command, R7
    iadd  R0, R5
    iadd  R2, 1
    jmp   .char
.done:
    mov   R5, COLOR_WHITE
    out   GPU_MultiplyColor, R5
    mov   R5, 1.0
    out   GPU_DrawingScaleX, R5
    out   GPU_DrawingScaleY, R5
    POPALL R0, R2, R5, R6, R7
    ret
```

```asm
; hud.asm: puntuación, vidas, el nombre del nivel (y una lectura opcional del presupuesto)
; ---------------------------------------------------------------------------
; _draw_hud: "SCORE" en (10, 6) y la puntuación con seis dígitos en (70, 6); un icono de vida
; (región REG_LIFE, centrada) por cada vida restante, en x = 300 + 26 * i, y = 16; el nombre del nivel
; alineado a la derecha para terminar en x = 630. El texto al final: la fuente de la BIOS es otra textura.
; Conserva todos los registros.
; ---------------------------------------------------------------------------
_draw_hud:
    PUSHALL R0, R1, R2, R3, R4
    SELECT_TEXTURE TEX_SHEET
    SELECT_REGION REG_LIFE
    mov   R3, [VAR_LIVES]
    mov   R1, 300                   ; x del primer icono
.life:
    mov   R0, R3
    ile   R0, 0                     ; ¿no queda ninguno por dibujar?
    jt    R0, .lives_done
    mov   R2, 16
    DRAW  R1, R2
    iadd  R1, 26
    isub  R3, 1
    jmp   .life
.lives_done:
    mov   R0, 10
    mov   R1, 6
    mov   R2, _str_score
    mov   R3, 1
    mov   R4, COLOR_WHITE
    call  _draw_text
    mov   R0, 70
    mov   R2, [VAR_SCORE]
    mov   R3, 6
    call  _draw_number
    mov   R2, [VAR_LEVELPTR]
    mov   R2, [R2+LV_NAME]
    mov   R3, 1
    call  _text_width
    mov   R1, 630
    isub  R1, R0
    mov   R0, R1
    mov   R1, 6
    mov   R4, COLOR_WHITE
    call  _draw_text
%ifdef SHOW_STATS
    in    R3, TIM_CycleCounter      ; leer ambos primero: imprimir también cuesta ciclos y píxeles
    in    R4, GPU_RemainingPixels
    isub  R4, 2073600
    NEG   R4                        ; píxeles gastados = presupuesto - restantes
    mov   R0, 10
    mov   R1, 30
    mov   R2, _str_cycles
    push  R3
    mov   R3, 1
    push  R4
    mov   R4, COLOR_WHITE
    call  _draw_text
    pop   R4
    pop   R3
    mov   R0, 80
    mov   R2, R3
    mov   R3, 6
    call  _draw_number
    mov   R0, 10
    mov   R1, 50
    mov   R2, _str_pixels
    mov   R3, 1
    push  R4
    mov   R4, COLOR_WHITE
    call  _draw_text
    pop   R4
    mov   R0, 80
    mov   R2, R4
    mov   R3, 7
    call  _draw_number
%endif
    POPALL R0, R1, R2, R3, R4
    ret
```

(Todo lo que va tras `%ifdef SHOW_STATS` es la lectura del presupuesto, que solo se ensambla con `-DSHOW_STATS`). Un
dibujo de texto deja seleccionada la textura de la BIOS, así que el HUD va al final; el primer dibujo del siguiente
fotograma selecciona su propia textura.

**Ahora deberías ver** drones que entran desde la derecha en oleadas y zigzaguean, cada uno necesita dos impactos y
destella en rojo; derribarlos sube la puntuación y muestra una explosión; tocar uno cuesta una vida.

## Paso 7: tanques que se apoyan en el suelo y disparan

Las lecciones nuevas del juego: la `y` de un tanque **nunca** está en la tabla de oleadas (la `y` de la oleada se
ignora). En cada fotograma le pregunta al *mapa* dónde está el suelo bajo él.

**La y del tanque a partir del mapa.** `ground_top(column)` es la `y` del borde superior del primer tile de hierba de
una columna del mapa, buscando desde arriba, o 360 cuando la columna no tiene hierba:

```asm
; ---------------------------------------------------------------------------
; _ground_top: R0 = columna -> R0 = la y (float) del borde superior del suelo ahí: la
; primera fila desde arriba cuyo tile es hierba (región 1) por 40, o 360.0 cuando la
; columna no tiene hierba. Es un recorrido hacia abajo de la columna del mapa de tiles. Conserva todos salvo R0.
; ---------------------------------------------------------------------------
_ground_top:
    PUSHALL R1, R2
    mov   R2, R0                    ; R2 = columna
    mov   R1, 0                     ; R1 = fila
.row:
    mov   R0, R2
    call  _tile_at                  ; (R1 se conserva)
    ieq   R0, REG_GRASS
    jt    R0, .found
    iadd  R1, 1
    mov   R0, R1
    ilt   R0, MAP_ROWS
    jt    R0, .row
    mov   R0, 360.0                 ; no hay hierba en esta columna
    jmp   .finish
.found:
    mov   R0, R1
    imul  R0, TILE
    cif   R0
.finish:
    POPALL R1, R2
    ret
```

Es el recorrido de una columna de un mapa de tiles: un bucle sobre las filas que llama a `_tile_at` hasta que el tile
es hierba (región 1). El medio alto del tanque es 15, así que su centro está en `ground_top - 15`, y como su columna es
`(int)x / 40`, *sigue las pendientes*:

```asm
; ---------------------------------------------------------------------------
; _update_tanks: x -= 0.4, y su y sale del MAPA en cada fotograma: se apoya en el
; suelo y lo sigue. Luego el cañón: la recarga cuenta hacia atrás hasta 0 y, cuando la nave está
; viva, más de 100 píxeles por delante del tanque y el tanque está en pantalla, dispara
; (_tank_fire) y recarga durante 100 fotogramas. Muere sin ruido 60 píxeles a la izquierda de la cámara.
; Conserva todos los registros.
; ---------------------------------------------------------------------------
_update_tanks:
    PUSHALL R0, R1, R2, R5
    mov   R5, TANKS
.next:
    mov   R0, [R5+E_ON]
    jf    R0, .skip
    mov   R0, [R5+E_FLASH]
    jf    R0, .no_flash
    isub  R0, 1
    mov   [R5+E_FLASH], R0
.no_flash:
    mov   R0, [R5+E_X]
    fadd  R0, -0.4
    mov   [R5+E_X], R0
    mov   R1, R0                    ; la columna que tiene debajo: (int)x / 40
    cfi   R1
    idiv  R1, TILE
    mov   R0, R1
    call  _ground_top               ; un recorrido hacia abajo de esa columna del mapa de tiles
    fsub  R0, 15.0                  ; su medio alto: se apoya SOBRE el suelo
    mov   [R5+E_Y], R0
    mov   R1, [R5+E_ANIM]           ; 2 fotogramas de 10 ticks
    iadd  R1, 1
    mov   R2, R1
    ige   R2, TANK_ANIM_LEN
    jf    R2, .anim_ok
    mov   R1, 0
.anim_ok:
    mov   [R5+E_ANIM], R1
    mov   R0, [R5+E_A]              ; el contador de recarga
    jf    R0, .reloaded
    isub  R0, 1
    mov   [R5+E_A], R0
.reloaded:
    jt    R0, .leave
    mov   R0, [VAR_SHIP_ALIVE]
    jf    R0, .leave
    mov   R0, [R5+E_X]
    mov   R1, [VAR_SHIP_X]
    fsub  R0, R1
    fgt   R0, 100.0                 ; más de 100 píxeles por delante de ella
    jf    R0, .leave
    mov   R0, [R5+E_X]
    mov   R1, 0.0
    call  _sees                     ; y en pantalla
    jf    R0, .leave
    call  _tank_fire
    mov   R0, 100
    mov   [R5+E_A], R0
.leave:
    mov   R0, [R5+E_X]
    mov   R1, [VAR_CAMERA]
    fsub  R1, 60.0
    flt   R0, R1
    jf    R0, .skip
    mov   R0, 0
    mov   [R5+E_ON], R0
.skip:
    iadd  R5, E_SIZE
    mov   R0, R5
    ilt   R0, TANKS_END
    jt    R0, .next
    POPALL R0, R1, R2, R5
    ret
```

El tanque avanza lentamente a 0,4 píxeles por fotograma. Su `reload` empieza en 60 y cuenta hacia atrás; al llegar a 0,
**si la nave está viva, el tanque está más de 100 píxeles por delante de la nave (`tank.x - ship.x > 100`) y en
pantalla**, dispara y recarga durante 100 fotogramas. (En la segunda mitad de la rutina el contador de recarga es
`E_A`, la misma palabra que un dron usa para su altura base: registros de dos tipos comparten disposición).

**Apuntar.** El disparo sale de 14 píxeles por encima del tanque hacia la nave, a 2,5 píxeles por fotograma. La
dirección es el vector del tanque a la nave **normalizado** a longitud 1: divide `(dx, dy)` entre su longitud
`sqrt(dx*dx + dy*dy)`. La CPU tiene `POW` y no tiene `SQRT`, así que una raíz cuadrada es una potencia de 0,5 (así
está escrita también la `sqrt` de la biblioteca de C):

```asm
; ---------------------------------------------------------------------------
; _tank_fire: R5 = el tanque. Apuntar a la nave: el vector del tanque a la nave es
; (dx, dy); dividido entre su longitud (una raíz cuadrada, calculada como potencia de 0.5 porque la
; CPU tiene POW y no SQRT) tiene longitud 1, y multiplicado por 2.5 es la velocidad del disparo en
; píxeles por fotograma. El disparo aparece 14 píxeles por encima del centro del tanque. Conserva todos los registros.
; ---------------------------------------------------------------------------
_tank_fire:
    PUSHALL R0, R1, R2, R3, R4
    mov   R2, [VAR_SHIP_X]
    mov   R3, [R5+E_X]
    fsub  R2, R3                    ; R2 = dx
    mov   R3, [VAR_SHIP_Y]
    mov   R4, [R5+E_Y]
    fsub  R3, R4                    ; R3 = dy
    mov   R0, R2
    fmul  R0, R2
    mov   R1, R3
    fmul  R1, R3
    fadd  R0, R1                    ; dx*dx + dy*dy
    mov   R1, 0.5
    pow   R0, R1                    ; la longitud
    fdiv  R2, R0                    ; el vector unitario ...
    fdiv  R3, R0
    fmul  R2, 2.5                   ; ... por la velocidad del disparo
    fmul  R3, 2.5
    mov   R0, [R5+E_X]
    mov   R1, R4
    fsub  R1, 14.0
    call  _fire_eshot
    POPALL R0, R1, R2, R3, R4
    ret
```

El disparo es un disparo enemigo: un registro de cinco palabras (activo, x, y, y una velocidad en x y en y: píxeles del
mundo por fotograma, sin gravedad), en un pool de 12. Muere cuando sale de la pantalla, por encima o por debajo del
mundo, o en un tile sólido; tocar la nave cuesta una vida:

```asm
; _update_eshots: moverse según la velocidad; morir al salir de la pantalla (8 píxeles de margen),
; por encima o por debajo del mundo, o en un tile sólido. Conserva todos los registros.
_update_eshots:
    PUSHALL R0, R1, R2, R3
    mov   R3, ESHOTS
.next:
    mov   R0, [R3+ES_ON]
    jf    R0, .skip
    mov   R0, [R3+ES_X]
    mov   R1, [R3+ES_VX]
    fadd  R0, R1
    mov   [R3+ES_X], R0
    mov   R1, [R3+ES_Y]
    mov   R2, [R3+ES_VY]
    fadd  R1, R2
    mov   [R3+ES_Y], R1
    mov   R1, 8.0
    call  _sees
    jf    R0, .free
    mov   R1, [R3+ES_Y]
    mov   R0, R1
    flt   R0, 0.0
    jt    R0, .free
    mov   R0, R1
    fgt   R0, 360.0
    jt    R0, .free
    mov   R0, [R3+ES_X]
    call  _solid_at
    jf    R0, .skip
.free:
    mov   R0, 0
    mov   [R3+ES_ON], R0
.skip:
    iadd  R3, ES_SIZE
    mov   R0, R3
    ilt   R0, ESHOTS_END
    jt    R0, .next
    POPALL R0, R1, R2, R3
    ret
```

**Ahora deberías ver** tanques apoyados en el suelo y siguiendo sus pendientes, con pequeños disparos rojos dirigidos a
tu nave desde los tanques que están más de 100 píxeles por delante de ella; cinco impactos (o una embestida) destruyen
un tanque.

![Sector 1: drones, un tanque en el suelo, un disparo enemigo y el HUD](images/scroller-play.png)

## Paso 8: música y efectos de sonido

Los sonidos son los mismos cinco archivos que en todas las series, estéreo de 16 bits a 44.100 Hz como pide el
[capítulo 10](10-sound.es.md#preparar-los-sonidos): los efectos (`shoot.wav`, `boom.wav`, `hurt.wav`, `clear.wav`) y un
**tema** (`theme.wav`), un bucle de 2,4 segundos en re menor: una línea de bajo a tiempo con un arpegio por encima. El
programa usa el canal 0 para la música, y un efecto toma el **primer canal detenido del 1 al 15** (y se descarta si
todos están ocupados), así que un efecto nunca puede cortar la música:

```asm
; _music_start: el tema desde el principio, en bucle. El sonido de un canal solo puede cambiar
; mientras está detenido, así que primero se detiene. Conserva todos los registros.
_music_start:
    out   SPU_SelectedChannel, 0
    out   SPU_Command, SPUCommand_StopSelectedChannel
    out   SPU_ChannelAssignedSound, SND_THEME
    out   SPU_ChannelVolume, 0.7
    out   SPU_ChannelSpeed, 1.0
    out   SPU_SelectedSound, SND_THEME
    out   SPU_SoundPlayWithLoop, 1                      ; se copia al canal cuando empieza
    out   SPU_Command, SPUCommand_PlaySelectedChannel
    ret
```

* **Detener antes de asignar**: `SPU_ChannelAssignedSound` solo puede cambiar mientras el canal está detenido.
* **El bucle es una propiedad del sonido**, `SPU_SoundPlayWithLoop`, que se copia al canal cuando este *empieza*. El
  volumen es un float del canal: 0,7 para la música.
* Iniciar el tema siempre lo inicia **desde el principio**, que es lo que necesita "cada nivel empieza con la música";
  detenerlo lo rebobina.

Pausar conserva la posición, y reanudar solo debe reproducir un canal que *esté* en pausa:

```asm
_music_resume:
    push  R0
    out   SPU_SelectedChannel, 0
    in    R0, SPU_ChannelState
    ieq   R0, SPUChannelState_Paused
    jf    R0, .done
    out   SPU_Command, SPUCommand_PlaySelectedChannel
.done:
    pop   R0
    ret
```

(`SPUCommand_PlaySelectedChannel` sobre un canal que está sonando lo volvería a disparar desde el principio). Un
efecto, con su propio volumen (disparo 0,35, explosión 0,6, daño 0,8, nivel superado 0,7):

```asm
; _play_sfx: R0 = número de sonido, R1 = volumen (float, 1.0 = tal como se grabó): lo reproduce una vez en
; el primer canal de efectos detenido. Conserva todos los registros.
_play_sfx:
    PUSHALL R2, R3
    mov   R2, 1
.try:
    out   SPU_SelectedChannel, R2
    in    R3, SPU_ChannelState
    ieq   R3, SPUChannelState_Stopped
    jt    R3, .found
    iadd  R2, 1
    mov   R3, R2
    ile   R3, 15
    jt    R3, .try
    jmp   .done                                         ; todos los canales están ocupados: se descarta
.found:
    out   SPU_ChannelAssignedSound, R0
    out   SPU_ChannelVolume, R1
    out   SPU_ChannelSpeed, 1.0
    out   SPU_SelectedSound, R0
    out   SPU_SoundPlayWithLoop, 0                      ; un efecto suena una vez
    out   SPU_Command, SPUCommand_PlaySelectedChannel
.done:
    POPALL R2, R3
    ret
```

Llamarla lleva unas cuantas líneas cada vez (guardar R0 y R1, cargarlos, llamar, restaurar), así que el programa tiene
una macro para ello; los pasos anteriores reciben una macro *vacía* con el mismo nombre, para que los archivos de los
pasos solo se diferencien en lo que añaden:

```asm
%macro SFX 2
    PUSHALL R0, R1
    mov   R0, %1
    mov   R1, %2
    call  _play_sfx
    POPALL R0, R1
%endmacro
```

**Ahora deberías oír** el tema en bucle, un pitido por cada disparo, una ráfaga de ruido por cada baja y un tono
descendente cuando la nave recibe un golpe. (En v32sim, el `spu.channels_playing` de las estadísticas por fotograma
muestra los canales: baja a los efectos del momento mientras el juego está en pausa, y la música se reanuda donde
estaba).

## Paso 9: estados, niveles, pantallas de título y de final

El último paso añade el **flujo del juego** del diagrama del principio del capítulo.

### Una máquina de estados dirigida por una tabla

Un fotograma consiste en: cambiar de estado si se ha pedido, actualizar el estado, dibujarlo y esperar. Un estado es
una *fila de cuatro direcciones de rutina*, `enter`, `leave`, `update` y `draw`:

```asm
; La tabla de estados: una fila de cuatro direcciones de rutina por estado
; ---------------------------------------------------------------------------
_states:
    pointer _title_enter, _nothing, _title_update, _title_draw
    pointer _play_enter,  _play_leave, _play_update, _play_draw
    pointer _end_enter,   _nothing, _end_update,  _end_draw
```

```asm
_main:
    call  _init
    mov   R0, STATE_NONE
    mov   [VAR_STATE], R0
    mov   R0, STATE_TITLE
    mov   [VAR_PENDING], R0
_frame:
    call  _switch_state
    mov   R0, ST_UPDATE
    call  _call_state
    mov   R0, ST_DRAW
    call  _call_state
    mov   R0, [VAR_FRAME]
    iadd  R0, 1
    mov   [VAR_FRAME], R0
    wait
    jmp   _frame
```

`VAR_STATE` es la fila; `_call_state` elige una columna y llama a la rutina a través de la tabla (`call R1` admite un
registro):

```asm
; _call_state: R0 = columna ST_*: llama a esa rutina de la fila del estado actual.
_call_state:
    PUSHALL R1, R2
    mov   R1, [VAR_STATE]
    imul  R1, STATE_SIZE
    iadd  R1, R0
    mov   R2, _states
    iadd  R1, R2
    mov   R1, [R1]                  ; la dirección de la rutina
    call  R1
    POPALL R1, R2
    ret
```

Cambiar de estado es **escribir el nuevo número en `VAR_PENDING`**, y el cambio se produce *al inicio del siguiente
fotograma*, así que un fotograma nunca es mitad de una pantalla y mitad de otra:

```asm
; _switch_state: si VAR_PENDING indica un estado, sale del actual y entra en ese.
; (Pedir el estado en el que ya estás sale de él y vuelve a entrar: así empieza el nivel 2).
_switch_state:
    PUSHALL R0, R1
    mov   R1, [VAR_PENDING]
    mov   R0, R1
    ilt   R0, 0
    jt    R0, .done                 ; STATE_NONE: no se ha pedido nada
    mov   R0, [VAR_STATE]
    ige   R0, 0
    jf    R0, .no_leave             ; el primerísimo fotograma no tiene estado del que salir
    mov   R0, ST_LEAVE
    call  _call_state
.no_leave:
    mov   [VAR_STATE], R1
    mov   R0, STATE_NONE
    mov   [VAR_PENDING], R0
    mov   R0, ST_ENTER
    call  _call_state
.done:
    POPALL R0, R1
    ret
```

Pedir el estado en el que ya estás sale de él y vuelve a entrar, y así es como empieza el sector 2: el `leave` del
estado de juego detiene la música y su `enter` inicia el siguiente nivel y la música desde el principio. Añadir una
pantalla son tres rutinas y una fila de la tabla.

### Empezar un nivel

```asm
; ---------------------------------------------------------------------------
; El estado de juego. Entrar en él inicia el nivel VAR_LEVEL con la puntuación y las vidas
; de VAR_SCORE y VAR_LIVES: viven fuera del bloque del nivel, así que se conservan.
; ---------------------------------------------------------------------------
; _play_enter: inicia el nivel. Todo el estado del nivel es el bloque de RAM
; LEVEL_RAM .. LEVEL_RAM_END, así que borrarlo es un solo SETS (un memset por hardware: CR palabras del
; valor SR empezando en DR); después se vuelven a poner los pocos valores que no son 0.
_play_enter:
    PUSHALL R0, R1, CR, SR, DR
    mov   DR, LEVEL_RAM
    mov   SR, 0
    mov   CR, LEVEL_RAM_LEN
    sets
    mov   R0, [VAR_LEVEL]
    mov   R1, _levels
    iadd  R1, R0
    mov   R1, [R1]                  ; _levels[level]: la dirección del descriptor de ese nivel
    mov   [VAR_LEVELPTR], R1
    mov   R0, [R1+LV_MAP]
    mov   [VAR_MAP], R0
    mov   R0, [R1+LV_SCROLL]
    mov   [VAR_SCROLL], R0
    mov   R0, [R1+LV_WAVES]
    mov   [VAR_WAVEPTR], R0
    call  _ship_spawn_start
    call  _music_start
    POPALL R0, R1, CR, SR, DR
    ret
```

* `sets` borra todo el bloque del nivel del mapa de la RAM: cámara, fase, nave, **todos los pools** (una casilla con
  `ON = 0` está libre, así que los pools quedan vacíos), el cursor de oleadas. Luego vuelven los valores distintos de
  cero: el descriptor del nivel actual (`_levels[level]`, una tabla de direcciones), su mapa, su velocidad de
  desplazamiento y su tabla de oleadas, la posición inicial de la nave, la música.
* Es **el mismo camino de código que el primerísimo arranque**, lo que pone a prueba el reinicio en cada ejecución. La
  puntuación y las vidas están *fuera* del bloque, así que pasan del sector 1 al sector 2.

> [!IMPORTANT]
> El reinicio es tan bueno como el mapa. Una variable que pertenece al nivel y *no* está en el bloque (un contador de
> "solo uno más" detrás de los pools) sobrevive al reinicio y pasa al siguiente nivel. Mantén juntas las variables del
> nivel, y lo que deba sobrevivir, fuera.

### El estado de juego, en orden

```asm
; _play_update: un fotograma de un nivel, en el orden de starfall.md: pausa, el temporizador y
; la cámara, las oleadas, la nave, los pools, las colisiones y luego el final del nivel.
_play_update:
    PUSHALL R0, R1
    in    R0, INP_GamepadButtonStart
    ieq   R0, 1
    jf    R0, .paused_check
    mov   R0, [VAR_PAUSED]
    xor   R0, 1
    mov   [VAR_PAUSED], R0
    jf    R0, .resume
    call  _music_pause
    jmp   .paused_check
.resume:
    call  _music_resume
.paused_check:
    mov   R0, [VAR_PAUSED]
    jt    R0, .done                 ; en pausa: nada se mueve
    call  _world_update
    mov   R0, [VAR_TIMER]
    igt   R0, 0
    jt    R0, .done                 ; el temporizador de una fase final sigue corriendo
    mov   R0, [VAR_PHASE]
    ieq   R0, PHASE_CLEARED
    jt    R0, .cleared
    mov   R0, [VAR_PHASE]
    ieq   R0, PHASE_LOST
    jf    R0, .done
    mov   R0, 0                     ; perdido: GAME OVER
    mov   [VAR_WON], R0
    mov   R0, STATE_END
    mov   [VAR_PENDING], R0
    jmp   .done
.cleared:
    mov   R1, [VAR_LEVEL]
    iadd  R1, 1
    mov   R0, R1
    ige   R0, NUM_LEVELS
    jt    R0, .win
    mov   [VAR_LEVEL], R1           ; el siguiente nivel: jugar otra vez, con el número siguiente
    mov   R0, STATE_PLAY
    mov   [VAR_PENDING], R0
    jmp   .done
.win:
    mov   R0, 1
    mov   [VAR_WON], R0
    mov   R0, STATE_END
    mov   [VAR_PENDING], R0
.done:
    POPALL R0, R1
    ret
```

```asm
; _world_update: la parte de un fotograma que solo se ejecuta cuando el juego no está en pausa
_world_update:
    PUSHALL R0, R1
    mov   R0, [VAR_PHASE]
    ine   R0, PHASE_PLAYING
    jf    R0, .camera                 ; jugando: sin temporizador
    mov   R0, [VAR_TIMER]             ; superado o perdido: el temporizador cuenta hacia atrás hasta 0
    jf    R0, .camera
    isub  R0, 1
    mov   [VAR_TIMER], R0
.camera:
    mov   R0, [VAR_CAMERA]
    mov   R1, R0
    flt   R1, END_X
    jf    R1, .at_end
    mov   R1, [VAR_SCROLL]
    fadd  R0, R1
    mov   [VAR_CAMERA], R0
    jmp   .things
.at_end:
    mov   R0, END_X
    mov   [VAR_CAMERA], R0            ; la cámara se detiene al final del mapa ...
    mov   R0, [VAR_PHASE]
    jt    R0, .things
    mov   R0, PHASE_CLEARED           ; ... la primera vez, eso supera el nivel
    mov   [VAR_PHASE], R0
    mov   R0, CLEAR_TIME
    mov   [VAR_TIMER], R0
    SFX   SND_CLEAR, 0.7
.things:
    call  _spawn_waves
    call  _ship_update
    call  _update_tanks
    call  _update_drones
    call  _update_shots
    call  _update_eshots
    call  _update_blasts
    call  _collide
    POPALL R0, R1
    ret
```

Este es el **orden de un fotograma** de starfall.md, y es el mismo en todos los fotogramas, lo que hace el
comportamiento determinista y los errores reproducibles: pausa; el temporizador de una fase final; la cámara (que se
detiene en 3.360, supera el nivel una vez, reproduce el sonido de nivel superado e inicia un temporizador de 180
fotogramas); las oleadas; la nave; los tanques, drones, disparos, disparos enemigos y explosiones; y después las
colisiones. Cuando el temporizador final se ha agotado, el estado pide la siguiente pantalla. Mientras está **en
pausa**, nada se mueve y la música está en pausa; volver a pulsar START reanuda ambas cosas.

### El título y el final

El título desplaza el fondo con una velocidad de cámara de 1,0 y hace parpadear `PRESS START` dos veces por segundo,
cuando `(frame / 30)` es par:

```asm
_title_update:
    push  R0
    mov   R0, [VAR_CAMERA]
    fadd  R0, 1.0
    mov   [VAR_CAMERA], R0
    in    R0, INP_GamepadButtonStart
    ieq   R0, 1
    jt    R0, .begin
    in    R0, INP_GamepadButtonA
    ieq   R0, 1
    jf    R0, .done
.begin:
    mov   R0, 0
    mov   [VAR_SCORE], R0
    mov   [VAR_LEVEL], R0
    mov   R0, START_LIVES
    mov   [VAR_LIVES], R0
    mov   R0, STATE_PLAY
    mov   [VAR_PENDING], R0         ; el cambio ocurre al inicio del siguiente fotograma
.done:
    pop   R0
    ret
```

```asm
_title_draw:
    PUSHALL R0, R1
    call  _draw_background
    CENTER_TEXT 110, _str_title, 4, COLOR_YELLOW
    CENTER_TEXT 200, _str_help, 1, COLOR_WHITE
    mov   R0, [VAR_FRAME]
    idiv  R0, 30
    and   R0, 1                     ; parpadea: se muestra mientras (frame / 30) es par
    jt    R0, .done
    CENTER_TEXT 260, _str_press, 1, COLOR_WHITE
.done:
    POPALL R0, R1
    ret
```

![La pantalla de título](images/scroller-title.png)

`CENTER_TEXT` es una pequeña macro de `defs.inc` que centra una cadena con una escala y un color (`STARFALL` va en
amarillo a escala 4). La pantalla final muestra `YOU WIN` o `GAME OVER` en amarillo a escala 3, la puntuación con seis
dígitos y `PRESS START`; es la única pantalla sin fondo, así que borra:

```asm
_end_draw:
    PUSHALL R0, R1, R2, R3, R4
    CLEAR COLOR_BLACK               ; aquí no dibuja nada más, así que esta pantalla necesita el borrado
    mov   R2, _str_over
    mov   R0, [VAR_WON]
    jf    R0, .headline
    mov   R2, _str_win
.headline:
    mov   R1, 110
    mov   R3, 3
    mov   R4, COLOR_YELLOW
    call  _draw_text_centered
    CENTER_TEXT 190, _str_score, 1, COLOR_WHITE
    mov   R0, 290                   ; (640 - 6 dígitos * 10) / 2
    mov   R1, 215
    mov   R2, [VAR_SCORE]
    mov   R3, 6
    call  _draw_number
    CENTER_TEXT 280, _str_press, 1, COLOR_WHITE
    POPALL R0, R1, R2, R3, R4
    ret
```

![La pantalla final tras ganar](images/scroller-end.png)

### Lo que se ejecutó

El juego terminado se jugó en v32sim con entrada guionizada, para comprobar cada punto de la lista de paridad de
starfall.md: los tanques se apoyan en el suelo y disparan (los disparos enemigos tienen una velocidad de 2,5 píxeles
por fotograma); los drones zigzaguean en una senoide de 32 píxeles; la música empieza con el nivel, se pausa y se
reanuda con START (una pausa de 40 fotogramas deja la cámara exactamente 60 píxeles por detrás); un disparo mata un
dron con 2 impactos y un tanque con 5; la cámara se detiene en 3.360, suena el sonido de nivel superado y 180
fotogramas después empieza el sector 2 con la puntuación y las vidas; tras el sector 2, `YOU WIN`, y sin vidas,
`GAME OVER`.

## Medir el presupuesto del fotograma

Todo se comprueba con la misma receta: ejecutar el cartucho en v32sim con entrada guionizada y leer `--frame-stats`.
Desde `examples/scroller/` (el guion pulsa START y luego mantiene A, así que la nave dispara sin parar):

```sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=1350 \
         --frame-stats=stats.csv --frame-stats-skip=250 --frame-stats-top=4 \
         --input='START@100-102,A@110-1350,START@600-601,START@700-701' bin/scroller.v32 </dev/null
[frame-stats] 1100 frames (first 250 skipped), csv stats.csv
[frame-stats] cpu: mean 3.01%  p95 4.07%  max 4.42%  frames at 100%: 0
[frame-stats] gpu: mean 34.65%  p95 36.17%  max 36.27%  frames at 100%: 0
[frame-stats] gpu.draws                84.27      83     105     106     107        92692
[frame-stats] gpu.dropped               0.00       0       0       0       0            0
[frame-stats] gpu.clears                0.00       0       0       0       0            0
```

(El logotipo de la BIOS ocupa los primeros ~250 fotogramas; la ejecución incluye una pausa del fotograma 600 al 700).

| Programa | CPU (media) | GPU (media) |
|---|---|---|
| Paso 2: solo el fondo | 0,03 % | 30,9 % |
| Paso 3: más el suelo (17 columnas) | 0,61 % | 34,3 % |
| Paso 8: todo salvo los estados (A mantenido) | 2,50 % | 34,7 % |
| El juego terminado (A mantenido, con una pausa) | 3,01 % | 34,7 % (máx. 36,3 %) |

* **CPU: alrededor del 3 % de media, 4,4 % en el peor fotograma**: unos 7.500 ciclos de 250.000. Las rutinas conservan
  todos los registros con `push`/`pop`, los floats pasan por `cif`/`cfi` sin miramientos, nada está optimizado, y aun
  así el juego usa *una trigésima parte* de la CPU.
* **GPU: 35 %, 36 % en el peor caso.** Unos 31 puntos son del fondo (dos copias de 640 x 360 y de 640 x 140). Todos
  los sprites, el suelo, el HUD y el texto juntos suman unos 4 puntos.
* **Ningún fotograma al 100 %** de ninguno de los dos, y no se descarta nada. En el estado de juego no se paga ningún
  borrado (`gpu.clears` 0).

Como la GPU cobra la región completa de cada dibujo, el juego descarta lo que no se ve: solo las 17 columnas visibles
del mapa, solo los tiles no vacíos, y `_sees` antes de cada sprite. Piensa en el presupuesto en *píxeles*, no en
ciclos.

> [!TIP]
> Para ver las cifras en pantalla, ensambla con `-DSHOW_STATS` (`v32as -DSHOW_STATS ...`): el HUD imprime entonces los
> ciclos de CPU y los píxeles de GPU usados *hasta ese momento en este fotograma* (leídos de `TIM_CycleCounter` y
> `GPU_RemainingPixels` justo antes de dibujar el texto, ya que dibujarlo también cuesta algo).

![El HUD con la lectura: unos 8.800 ciclos y 746.000 píxeles hasta ese momento](images/scroller-budget.png)

Si alguna vez un juego se pasa (`frames at 100%` por encima de 0), los dibujos posteriores al agotamiento del
presupuesto se descartan: dibuja primero lo que más importa.

## El listado completo

El programa final está dividido con `%include`; `scroller.asm` es el índice, en el orden del archivo:

```asm
%include "defs.inc"

%include "game.asm"

%include "video.asm"

%include "screens.asm"

%include "ship.asm"

%include "shots.asm"

%include "enemies.asm"

%include "collide.asm"

%include "sound.asm"

%include "hud.asm"

%include "data.asm"
```

| Archivo | Líneas | Contiene |
|---|---|---|
| [`scroller.asm`](examples/scroller/scroller.asm) | 52 | directivas, los mapas de tiles, el orden de los includes |
| [`defs.inc`](examples/scroller/defs.inc) | 154 | constantes, el mapa de la RAM, la disposición de los registros, macros pequeñas |
| [`game.asm`](examples/scroller/game.asm) | 199 | `_main`, la máquina de estados, el estado de juego, el orden de un fotograma |
| [`video.asm`](examples/scroller/video.asm) | 239 | regiones, las capas de parallax, el suelo, consultas de tiles, `_ground_top`, `_sees` |
| [`screens.asm`](examples/scroller/screens.asm) | 191 | utilidades de texto, la pantalla de título, la pantalla final |
| [`ship.asm`](examples/scroller/ship.asm) | 123 | la nave: aparición, actualización, dibujo |
| [`shots.asm`](examples/scroller/shots.asm) | 255 | los disparos del jugador, los disparos enemigos, las explosiones |
| [`enemies.asm`](examples/scroller/enemies.asm) | 339 | las oleadas, los drones, los tanques (seguir el suelo, apuntar), el dibujo |
| [`collide.asm`](examples/scroller/collide.asm) | 259 | cajas de colisión, daño, lo que le pasa a la nave |
| [`sound.asm`](examples/scroller/sound.asm) | 67 | el canal de música y los efectos |
| [`hud.asm`](examples/scroller/hud.asm) | 77 | puntuación, vidas, nombre del nivel, la lectura de `-DSHOW_STATS` |
| [`data.asm`](examples/scroller/data.asm) | 53 | descriptores de tipo, la tabla de estados, las cadenas, las tablas generadas |
| `assets/layout.inc`, `regions.inc`, `levels.inc` | | escritos por `make_assets.py` |

El listado no se repite aquí: cada rutina del programa final se mostró en el paso que la introdujo, recortada de los
archivos fuente, y los archivos de los pasos y los módulos finales los escribe `steps/make_steps.py` a partir de un
único conjunto de fuentes, así que no pueden discrepar sobre lo que hace una rutina.

## Compílalo

Desde `examples/scroller/`, con las DevTools de Vircon32 (`assemble` no hace falta: v32as lo sustituye; `packrom`,
`png2vircon` y `wav2vircon` sí) y `v32as` en tu `PATH` (consulta el [capítulo 2](02-installing.es.md)):

```sh
$ python3 make_assets.py        # opcional: los recursos están incluidos en el repositorio
assets written to .../examples/scroller/assets
$ v32as --build-scripts -o obj/scroller.vbin scroller.asm && ./Make.sh      # en Windows: Make.bat
...
BUILD SUCCESSFUL
$ v32sim -B StandardBios.v32 bin/scroller.v32
```

`v32as --build-scripts` ensambla el programa en `obj/` (con `scroller.xml`, la definición de la ROM a partir de las
líneas `%title`, `%version`, `%texture` y `%sound`) y escribe `Make.sh` y `Make.bat`; `Make.sh` convierte los dos PNG
y los cinco WAV, ejecuta el optimizador si `v32opt` está instalado (`bin/scrollerOpt.v32`) y empaqueta
`bin/scroller.v32` ([capítulo 5](05-build-pipeline.es.md#scripts-de-compilación-generados)). Los pasos se compilan del mismo modo
desde `examples/scroller/steps/`. Los resultados de la compilación no se incluyen en el repositorio
(`examples/.gitignore`).

Para regenerar los archivos de los pasos y los módulos tras editar un original en `steps/src/`, ejecuta
`python3 steps/make_steps.py`.

Ejecuciones guionizadas, como las usadas para las capturas y las mediciones (los fotogramas son fotogramas del
cartucho; `A` es la tecla X y `START` es Intro en la asignación por defecto del emulador de escritorio):

```sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=900 --screenshot-at=10,880 \
         --screenshot-file=shot-%d.png --input='START@100-102,A@110-900' bin/scroller.v32 </dev/null
# para ver una victoria: START@100-102,A@110-4800,UP@2530-2550,LEFT@2400-2420  (captura en el 4750)
```

## Ideas para ampliarlo

* **Sector 3.** Añade un mapa y una tabla de oleadas a `make_assets.py`, un puntero a `_levels` y aumenta `NUM_LEVELS`.
* **Un jefe** al final del sector 2, con una barra de vida (una región de un píxel de la textura de la BIOS con zoom,
  como muestra el [capítulo 8](08-graphics.es.md)).
* **Más tipos.** Un descriptor más en `data.asm`, un pool más en el mapa de la RAM; un dron que dispara, reutilizando
  `_tank_fire`.
* **Un fondo más barato.** La GPU cobra la región completa: dibujar cada capa en dos *trozos* (las columnas `o..639`
  y luego `0..o-1`, redefiniendo la región para cada uno) paga solo los píxeles visibles y reduce a la mitad el coste
  del fondo, con la misma imagen.
* **Más barato todavía, con coma fija.** La cámara, la nave y los disparos solo suman múltiplos de un medio: podrían
  ser enteros (el doble de los píxeles) y ahorrarse el ir y venir de `cif`/`cfi`. El dron, el tanque y el seno no
  podrían.
* **Guarda el récord** en la tarjeta de memoria, como en [Snake](12-tutorial-snake.es.md) y en el
  [capítulo 14](14-data-tilemaps-and-saves.es.md#la-tarjeta-de-memoria).

---

← [12. Tutorial: Snake](12-tutorial-snake.es.md) · [Índice](README.es.md) · [14. Datos, mapas de tiles y partidas guardadas](14-data-tilemaps-and-saves.es.md) →
