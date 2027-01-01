[English](11-tutorial-snake.md) | **Español** | [Français](11-tutorial-snake.fr.md)

# Tutorial: Snake

Snake es el ejercicio clásico de *lógica de cuadrícula*: todo ocurre en
una cuadrícula de celdas, el mundo avanza en pasos discretos y la
estructura de datos interesante es la propia serpiente, una cola que
crece por un extremo y se encoge por el otro. En este capítulo la
construyes en ocho pasos, con una pequeña hoja de sprites, un búfer
circular, entrada con búfer y la tarjeta de memoria para un récord que
sobrevive a un apagado. Por el camino miramos con detalle una cosa que
todo programador de Lua en Vircon32 debe conocer: **reservar memoria en
un montón sin recolector de basura.**

El juego terminado es
[`examples/snake/snake.lua`](examples/snake/snake.lua). Si no has
hecho [Pong](10-tutorial-pong.es.md), lee antes su primera sección sobre el
modelo de fotogramas; este capítulo da por sabidos `game_loop()` y
`rectfill()`.

> [!NOTE]
> Todo lo que sigue se comprobó compilando con v32lua `20270101-release`.

## Contenido

- [Diseño: la cuadrícula, el anillo y el reloj](#diseño-la-cuadrícula-el-anillo-y-el-reloj)
- [Paso 1: una hoja de sprites y sus regiones](#paso-1-una-hoja-de-sprites-y-sus-regiones)
- [Paso 2: la serpiente como búfer circular](#paso-2-la-serpiente-como-búfer-circular)
- [Paso 3: moverse con un paso fijo](#paso-3-moverse-con-un-paso-fijo)
- [Paso 4: girar, con un búfer de giros](#paso-4-girar-con-un-búfer-de-giros)
- [Paso 5: comida, crecimiento y colisiones](#paso-5-comida-crecimiento-y-colisiones)
- [Paso 6: estados y fin de partida](#paso-6-estados-y-fin-de-partida)
- [Paso 7: puntuación, velocidad y la cuestión de las reservas de memoria](#paso-7-puntuación-velocidad-y-la-cuestión-de-las-reservas-de-memoria)
- [Paso 8: un récord en la tarjeta de memoria](#paso-8-un-récord-en-la-tarjeta-de-memoria)
- [El listado completo](#el-listado-completo)
- [Compílalo](#compílalo)
- [Ideas para ampliarlo](#ideas-para-ampliarlo)

## Diseño: la cuadrícula, el anillo y el reloj

**La cuadrícula.** La pantalla mide 640 por 360 píxeles. Con celdas de
20 píxeles son 32 columnas, y 17 filas bajo una franja de 20 píxeles
arriba para la puntuación (la fuente de la BIOS mide 20 píxeles de
alto). Una posición en el juego es un par de enteros pequeños `(x, y)`
con `x` en 0..31 e `y` en 0..16; solo se convierte en píxeles al
dibujarla: `x * 20`, `20 + y * 20`.

**El anillo.** La serpiente es una lista de celdas de la cola a la
cabeza. Cada movimiento añade una celda en la cabeza y, salvo que la
serpiente acabe de comer, quita una de la cola. Eso es una *cola*. Una
tabla usada como cola tiene un problema clásico: si quitas por delante
con `table.remove(t, 1)`, todos los elementos se desplazan; si insertas
por delante, lo mismo. Un **búfer circular** evita mover nada: guarda un
array de tamaño fijo, un índice para la cabeza y otro para la cola, y
deja que ambos índices den la vuelta al llegar al final del array:

```text
  slot:   1   2   3   4   5   6   7   8        CAP = 8 (in the game: 544)
        +---+---+---+---+---+---+---+---+
        | . | T | o | o | H | . | . | . |      T = tail, H = head, o = body
        +---+---+---+---+---+---+---+---+
              ^               ^
            tail=2          head=5

  next slot after i:  i % CAP + 1      (8 -> 1, so the ring wraps)
```

Mover la serpiente una celda consiste en: avanzar `head` (escribir ahí
la nueva posición) y avanzar `tail`. No se crea ni se redimensiona
ninguna tabla. El array tiene el tamaño del peor caso: una serpiente que
llena todo el tablero, `32 * 17 = 544` celdas.

**El reloj.** El juego se ejecuta 60 veces por segundo, pero la
serpiente debería moverse quizá de 6 a 15 celdas por segundo. La
solución es un *paso fijo*: contar fotogramas y ejecutar la lógica de
movimiento solo cada N fotogramas. La entrada y el dibujo siguen
ocurriendo en cada fotograma.

```mermaid
flowchart LR
    A["game_loop: en cada fotograma"] --> B["leer la entrada (en cada fotograma)"]
    B --> C{"¿step_timer llegó a N?"}
    C -- "no" --> E["dibujar"]
    C -- "sí" --> D["move_snake (cada N fotogramas)"]
    D --> E
```

## Paso 1: una hoja de sprites y sus regiones

Pong lo dibujaba todo con rectángulos. Snake usa imágenes. Un cartucho
de Vircon32 contiene hasta 256 texturas, cada una de hasta 1024 por 1024
píxeles; la GPU dibuja **regiones** (rectángulos) recortadas de la
textura seleccionada en ese momento. Nuestra hoja es minúscula: siete
tiles de 20 píxeles en fila, 140 por 20 píxeles.

La hoja la genera un script, `make_assets.py`, con Pillow (instálalo
con `pip install pillow`). Dibuja un tile de cuerpo, un tile de comida,
una cabeza mirando a la derecha, y gira la cabeza para las otras tres
direcciones:

```python
tiles = [body(), food()]
h = head_right()
# Pillow gira en sentido antihorario; "abajo" es 90 grados en sentido horario.
tiles += [h, h.rotate(-90), h.rotate(180), h.rotate(90)]
tiles.append(head_right(dead=True))

sheet = Image.new("RGBA", (TILE * len(tiles), TILE), (0, 0, 0, 0))
for i, t in enumerate(tiles):
    sheet.paste(t, (i * TILE, 0))
```

(El script completo es
[`examples/snake/make_assets.py`](examples/snake/make_assets.py), y
`examples/snake/assets/snake.png` está en el repositorio, así que solo
necesitas ejecutarlo para cambiar los gráficos). Los tiles de cabeza se
guardan en el orden *derecha, abajo, izquierda, arriba*, lo que nos
permitirá elegir el correcto con `TILE_HEAD + dir`.

Ahora, a usarla. Una textura se declara con una indicación, que te da
una variable global con su número; las regiones se definen con los
puertos de la GPU. Este es un programa completo que muestra todos los
tiles:

```lua
--#title "Snake"
--#texture SHEET "assets/snake.png"

CELL      = 20                    -- una celda de la cuadrícula mide 20 x 20 píxeles
NUM_TILES = 7

function init()
    ioports.gpu.texture = SHEET
    for i = 0, NUM_TILES - 1 do
        ioports.gpu.region = i
        ioports.gpu.minX = i * CELL
        ioports.gpu.minY = 0
        ioports.gpu.maxX = i * CELL + CELL - 1
        ioports.gpu.maxY = CELL - 1
        ioports.gpu.hotX = i * CELL            -- punto de anclaje = esquina superior izquierda
        ioports.gpu.hotY = 0
    end
end

function game_loop()
    ioports.gpu.clear(0xFF281818)
    for i = 0, NUM_TILES - 1 do
        spr(i, 40 + i * 30, 100)
    end
end
```

* `--#texture SHEET "assets/snake.png"` añade el PNG al cartucho y hace
  que la global `SHEET` contenga su número de textura (aquí 0, porque es
  la primera). La compilación convierte el PNG por ti.
* **`init()`** se ejecuta una vez, antes del primer `game_loop()`. Es el
  sitio para definir regiones, porque las regiones son estado de la GPU
  que persiste.
* **Una región** se selecciona por número (`ioports.gpu.region`) y luego
  se describe escribiendo sus esquinas (`minX`, `minY`, `maxX`, `maxY`,
  todas inclusivas y en píxeles de la textura) y su **punto de anclaje**
  (`hotX`, `hotY`), el punto de la región que se coloca en la posición
  de dibujo. Poner el punto de anclaje en la esquina superior izquierda
  significa que `spr(i, x, y)` coloca la esquina superior izquierda del
  tile en `(x, y)`. (Escribir `minX`/`minY` también pone el punto de
  anclaje en esos mismos valores, pero escribirlo explícitamente es más
  claro, y debes fijar el punto de anclaje *después* del mínimo si
  quieres otra cosa).
* **Un bucle define las siete regiones.** Como los tiles forman una fila
  regular, la región `i` es simplemente el rectángulo que empieza en
  `i * 20`. Así los números de región son números de tile, lo que
  mantiene el código sencillo. [07-graphics.md](07-graphics.es.md) trata
  las regiones a fondo.
* `spr(region, x, y)` dibuja una región en una posición en píxeles.

**Ahora deberías ver** siete tiles en fila sobre un fondo oscuro: un
segmento de cuerpo verde, una manzana roja, cuatro cabezas verdes
mirando a la derecha, abajo, izquierda y arriba, y una cabeza con los
ojos tachados.

## Paso 2: la serpiente como búfer circular

Ahora, el modelo de datos. Nuevas globales (mostradas junto a sus
vecinas del paso 1; `init()` sigue definiendo las regiones, como antes):

```lua
GRID_W  = 32                      -- 32 columnas ...
GRID_H  = 17                      -- ... y 17 filas bajo un HUD de 20 px
FIELD_Y = 20                      -- y en pantalla de la parte superior de la cuadrícula
CAP     = GRID_W * GRID_H         -- máximo de celdas que la serpiente podría llenar

DIR_RIGHT = 0
DIR_DOWN  = 1
DIR_LEFT  = 2
DIR_UP    = 3

TILE_BODY = 0
TILE_FOOD = 1
TILE_HEAD = 2                     -- 2..5: derecha, abajo, izquierda, arriba
TILE_DEAD = 6

body_x = {}                       -- búfer circular: x de cada celda del cuerpo
body_y = {}                       -- búfer circular: y de cada celda del cuerpo
head   = 1                        -- índice de la cabeza en el anillo
tail   = 1                        -- índice de la cola en el anillo
len    = 0
dir    = DIR_RIGHT
```

Dos arrays paralelos, `body_x` y `body_y`, en lugar de una tabla de
registros `{x=..., y=...}`. Es una elección deliberada, y el motivo está
en el centro de este capítulo: los registros supondrían crear una tabla
por cada celda que la serpiente visite jamás (mira el paso 7). Los
arrays paralelos de números simples no necesitan nada más que los dos
arrays.

Las direcciones son números del 0 al 3, *en sentido horario desde la
derecha*. Ese orden abarata dos cosas: el sprite de la cabeza es
`TILE_HEAD + dir`, y la dirección opuesta es `(d + 2) % 4`.

Rellena los arrays una sola vez, en `init()`, y prepara una serpiente
inicial:

```lua
    -- en init(), después de las regiones: reserva todo una sola vez
    for i = 1, CAP do
        body_x[i] = 0
        body_y[i] = 0
    end

    new_game()
```

```lua
function new_game()
    -- una serpiente de 3 celdas en el centro del campo, hacia la derecha
    local y = math.floor(GRID_H / 2)
    for n = 1, 3 do
        body_x[n] = 8 + n
        body_y[n] = y
    end
    tail = 1
    head = 3
    len  = 3
    dir  = DIR_RIGHT
end
```

`math.floor` redondea hacia abajo; `GRID_H / 2` es 8,5 porque `/` es una
división de coma flotante. La serpiente ocupa las ranuras 1 a 3, la
cola primero.

Para dibujar, recorre el anillo desde la cola y dibuja la cabeza aparte
para que tenga su propia imagen:

```lua
function draw_tile(tile, x, y)
    spr(tile, x * CELL, FIELD_Y + y * CELL)
end

function draw_snake()
    local i = tail
    for n = 1, len - 1 do
        draw_tile(TILE_BODY, body_x[i], body_y[i])
        i = i % CAP + 1
    end
    draw_tile(TILE_HEAD + dir, body_x[head], body_y[head])
end

function game_loop()
    ioports.gpu.clear(0xFF281818)
    rect(0, FIELD_Y - 1, SCREEN_W - 1, SCREEN_H - 1, 0xFF886644)
    draw_snake()
end
```

`rect(x1, y1, x2, y2, color)` dibuja un contorno de 1 píxel; lo usamos
como borde del campo de juego.

**Ahora deberías ver** una serpiente de tres segmentos, mirando a la
derecha, en un campo enmarcado. Todavía no se mueve.

## Paso 3: moverse con un paso fijo

Mover la serpiente es el búfer circular en acción:

```lua
DX = { [0] =  1, 0, -1,  0 }
DY = { [0] =  0, 1,  0, -1 }

START_STEP = 10                   -- fotogramas entre movimientos
```

`DX` y `DY` son tablas de consulta que van de un número de dirección a
un paso. La sintaxis del constructor `{ [0] = 1, 0, -1, 0 }` pone 1 en
la clave 0 y luego 0, -1, 0 en las claves 1, 2, 3; así `DX[DIR_RIGHT]`
vale 1 y `DX[DIR_LEFT]` vale -1. Una consulta en tabla sustituye a un
`if` de cuatro ramas.

```lua
-- Un paso del juego: mueve la cabeza una celda y la cola tras ella.
function move_snake()
    local nx = body_x[head] + DX[dir]
    local ny = body_y[head] + DY[dir]
    if nx < 0 or nx >= GRID_W or ny < 0 or ny >= GRID_H then
        new_game()                                        -- choque con una pared: reinicio
        return
    end

    tail = tail % CAP + 1
    head = head % CAP + 1
    body_x[head] = nx
    body_y[head] = ny
end

function update()
    step_timer = step_timer + 1
    if step_timer >= START_STEP then
        step_timer = 0
        move_snake()
    end
end
```

(con una global `step_timer = 0`, que se reinicia en `new_game()`, y una
llamada a `update()` al principio de `game_loop()`). La nueva cabeza se
escribe en la ranura siguiente a la cabeza anterior, y la cola avanza
uno: la serpiente se desliza, y no se reserva, copia ni desplaza nada.
Por ahora, tocar una pared simplemente reinicia la partida.

A 60 fotogramas por segundo y con un paso de 10 fotogramas, la
serpiente avanza 6 celdas por segundo. El precio de este esquema es que
el movimiento va visiblemente a saltos a velocidades bajas, que es
justo la sensación propia del género. Una variante suave dibujaría la
cabeza a medio camino entre dos celdas usando `step_timer`, una
ampliación sencilla.

**Ahora deberías ver** la serpiente arrastrarse hacia la derecha, celda
a celda, hasta chocar con la pared y reiniciarse la partida.

## Paso 4: girar, con un búfer de giros

El código de entrada obvio se parece a esto:

```lua
-- tentador, y sutilmente incorrecto
if btn(2) and dir ~= DIR_DOWN then dir = DIR_UP end
```

y tiene dos errores, ambos causados por el desfase entre la entrada (60
veces por segundo) y el movimiento (6 veces por segundo):

* El jugador va hacia la derecha y pulsa Arriba y luego Izquierda,
  rápido, *dentro de un mismo paso*. Si cada pulsación se compara con la
  dirección del *último movimiento* (derecha), Arriba se acepta e
  Izquierda se rechaza por ser un giro de 180 grados: la segunda
  pulsación se pierde. Si en cambio cada pulsación se compara con la
  dirección *pedida más recientemente* y se aplica al instante, Arriba
  se acepta, después Izquierda se acepta (no es opuesta a Arriba), y el
  siguiente movimiento va a la izquierda, de vuelta a través del cuello:
  la serpiente se da la vuelta contra sí misma.
* Incluso sin darse la vuelta, una pulsación hecha entre dos pasos
  simplemente se pierde si solo miras los botones cuando la serpiente
  se mueve.

La solución es leer los botones en cada fotograma y mantener una pequeña
**cola de giros pendientes**. Cada giro nuevo se valida frente a la
dirección que la serpiente *llevará* cuando llegue a ese giro (el último
giro en cola, o la dirección actual si la cola está vacía), y cada paso
consume un giro del principio de la cola.

```mermaid
sequenceDiagram
    participant P as Jugador
    participant Q as cola de giros
    participant S as serpiente (se mueve cada 10 fotogramas)
    Note over S: hacia la derecha
    P->>Q: Arriba (válido frente a: derecha)
    P->>Q: Izquierda (válido frente a: arriba)
    S->>Q: el siguiente paso toma Arriba
    Note over S: hacia arriba
    S->>Q: el siguiente paso toma Izquierda
    Note over S: hacia la izquierda, sin darse la vuelta
```

```lua
-- id de botón del mando (0 Izquierda, 1 Derecha, 2 Arriba, 3 Abajo) -> dirección
BTN_DIR = { [0] = DIR_LEFT, DIR_RIGHT, DIR_UP, DIR_DOWN }

turn_q = { 0, 0 }                 -- giros en búfer (dos como máximo)
turn_n = 0

-- Intenta poner un giro en cola.  Cada giro se compara con la dirección que
-- la serpiente LLEVARÁ cuando llegue a él: el último giro en cola, o la
-- dirección actual si no hay nada en cola.
function try_turn(d)
    local last = dir
    if turn_n > 0 then last = turn_q[turn_n] end
    if d == last or d == (last + 2) % 4 then return end   -- igual u opuesta
    if turn_n < 2 then
        turn_n = turn_n + 1
        turn_q[turn_n] = d
    end
end

function read_input()
    for b = 0, 3 do
        if btnp(b, 0) then try_turn(BTN_DIR[b]) end
    end
end
```

`btnp(id, pad)` es verdadero en el fotograma en que se pulsa un botón,
así que un botón mantenido pone en cola un giro, no sesenta. La cola
guarda como máximo dos giros: con más, la serpiente seguiría girando
mucho después de que el jugador soltara el botón. `BTN_DIR` traduce los
id de botón del hardware (0 Izquierda, 1 Derecha, 2 Arriba, 3 Abajo) a
nuestros números de dirección, y el bucle `for b = 0, 3` comprueba los
cuatro botones de la cruceta.

`move_snake()` saca un giro de la cola al principio de cada paso:

```lua
    if turn_n > 0 then
        dir = turn_q[1]
        turn_q[1] = turn_q[2]
        turn_n = turn_n - 1
    end
```

(La cola tiene dos ranuras, así que "desplazar hacia abajo" es una sola
asignación). Por último, `read_input()` va al principio de `update()`,
*fuera* del temporizador de pasos, para que se ejecute en cada
fotograma.

**Ahora deberías ver** una serpiente que puedes dirigir con la cruceta.
Los giros rápidos en esquina (Arriba y luego Izquierda muy seguidos)
funcionan como dos giros en pasos consecutivos, y pulsar la dirección
opuesta a la que llevas no hace nada.

## Paso 5: comida, crecimiento y colisiones

Tres piezas nuevas: una **tabla de ocupación**, la colocación de la
comida y el crecimiento.

La serpiente necesita saber "¿esta celda es parte de mí?" por dos
motivos, ambos importantes: morir cuando te muerdes a ti misma, y
colocar la comida en una celda vacía. Buscar en el anillo sería lento;
en su lugar, mantén una segunda tabla, `occ`, con una entrada por
celda, `true` donde está la serpiente. Cada movimiento actualiza dos
entradas, así que la tabla siempre refleja la serpiente:

```lua
occ = {}                          -- occ[cell] es true donde está la serpiente

-- Traduce una posición de la cuadrícula a una ranura de la tabla de ocupación (1 .. CAP)
function cell(x, y)
    return y * GRID_W + x + 1
end
```

(`occ` se rellena con `false` en `init()` junto a `body_x`, y se vuelve
a vaciar al principio de cada partida).

**La colocación de la comida** debe evitar el cuerpo. El método fácil,
*elegir celdas al azar hasta que una esté libre*, funciona hasta que la
serpiente cubre la mayor parte del tablero, y a partir de ahí pierde
tiempo, sin límite en su tiempo de ejecución. Uno mejor usa exactamente
un número aleatorio: cuenta las celdas libres, elige la k-ésima y
recorre la cuadrícula hasta llegar a ella.

```lua
-- Pone una pieza de comida en una celda al azar que la serpiente no cubre.
-- En lugar de probar hasta dar con una celda libre, cuenta las celdas
-- libres, elige la k-ésima y recorre la cuadrícula para encontrarla.
function place_food()
    local k = math.random(1, CAP - len)
    for i = 1, CAP do
        if not occ[i] then
            k = k - 1
            if k == 0 then
                food_x = (i - 1) % GRID_W
                food_y = math.floor((i - 1) / GRID_W)
                return
            end
        end
    end
end
```

`CAP - len` es el número de celdas libres (la serpiente ocupa
exactamente `len` de ellas), y `math.random(m, n)` devuelve un entero de
`m` a `n`, ambos incluidos. El recorrido visita como mucho 544 celdas,
una vez por pieza de comida: despreciable.

**El crecimiento y las colisiones** se juntan en el movimiento. Piensa
en lo que pasa cuando la cabeza entra en una celda nueva `(nx, ny)`:

* es una pared (fuera de la cuadrícula): muere;
* está ocupada por la serpiente: muere, con una excepción, abajo;
* es la comida: crece, es decir, *no mueve la cola*;
* en otro caso: se mueve normalmente.

La excepción: cuando la serpiente no está creciendo, su cola abandona
una celda en el mismo momento en que su cabeza entra en otra, así que
la cabeza puede entrar legalmente en la celda que la cola está a punto
de dejar libre (una serpiente que persigue su propia cola en un bucle
cerrado). El código lo resuelve con un caso especial:

```lua
    local tx = body_x[tail]
    local ty = body_y[tail]
    local grows = (nx == food_x and ny == food_y)

    local hit = occ[cell(nx, ny)]
    -- entrar en la celda que la cola está a punto de dejar es válido
    if hit and not grows and nx == tx and ny == ty then hit = false end
    if hit then
        new_game()                                        -- nos hemos mordido: reinicio
        return
    end

    if not grows then
        occ[cell(tx, ty)] = false
        tail = tail % CAP + 1
    end
    head = head % CAP + 1
    body_x[head] = nx
    body_y[head] = ny
    occ[cell(nx, ny)] = true

    if grows then
        len = len + 1
        if len >= CAP then
            new_game()                                    -- el tablero está lleno
        else
            place_food()
        end
    end
```

El orden importa: la celda de la cola se libera *antes* de marcar la
celda de la cabeza; si no, una cabeza que entra en la antigua celda de
la cola se borraría de `occ` de inmediato. La comida nueva se coloca
*después* de registrar la cabeza, así que nunca puede caer bajo la
cabeza.

`new_game()` ahora también vacía `occ`, marca las tres celdas iniciales
y llama a `place_food()`; `game_loop()` dibuja la comida con
`draw_tile(TILE_FOOD, food_x, food_y)` justo antes de la serpiente.

**Ahora deberías ver** una manzana en un lugar al azar. Comerla alarga
la serpiente una celda (crece por el extremo de la cola, ya que la cola
se queda quieta durante un paso) y aparece una manzana nueva en algún
sitio libre. Chocar con la pared o con tu propio cuerpo reinicia la
partida.

## Paso 6: estados y fin de partida

Como Pong, el juego necesita estados: un título, la partida y una
pantalla de fin de partida que no se reinicie al instante.

```mermaid
stateDiagram-v2
    [*] --> Title
    Title --> Play: START
    Play --> Over: pared, propio cuerpo o tablero lleno
    Over --> Title: START
```

Esta vez el despachador es una **tabla de funciones**. Las funciones son
valores en Lua, así que una tabla indexada por estado puede guardar la
función de actualización de cada uno, y `update()` se convierte en una
única llamada:

```lua
STATE_TITLE = 0
STATE_PLAY  = 1
STATE_OVER  = 2

state = STATE_TITLE
UPDATE = {}                       -- la rellena init(): una función por estado
```

```lua
function update_title()
    if btnp(4, 0) then
        math.randomseed(system.frames())      -- varía los números aleatorios
        new_game()
    end
end

function update_play()
    read_input()
    step_timer = step_timer + 1
    if step_timer >= step_frames then
        step_timer = 0
        move_snake()
    end
end

function update_over()
    if btnp(4, 0) then state = STATE_TITLE end
end

function update()
    UPDATE[state]()
end
```

```lua
    -- en init():
    UPDATE[STATE_TITLE] = update_title
    UPDATE[STATE_PLAY]  = update_play
    UPDATE[STATE_OVER]  = update_over
```

La tabla se rellena en `init()` y no donde se declara, para que solo se
ejecute cuando ya existe cada una de las funciones de arriba.
`UPDATE[state]()` busca una función y la llama. START es el botón 4;
`new_game()` termina con `state = STATE_PLAY`.

En lugar de reiniciar, chocar con una pared o con el cuerpo (las
llamadas a `new_game()` dentro de `move_snake()`) ahora llama a una
función nueva, y el código de dibujo aprende a manejar los estados y la
cabeza muerta:

```lua
function game_over()
    state = STATE_OVER
end
```

```lua
function draw_snake()
    local i = tail
    for n = 1, len - 1 do
        draw_tile(TILE_BODY, body_x[i], body_y[i])
        i = i % CAP + 1
    end
    local t = TILE_HEAD + dir
    if state == STATE_OVER and not won then t = TILE_DEAD end
    draw_tile(t, body_x[head], body_y[head])
end
```

Un indicador `won` (una global, que se borra en `new_game()` y se activa
en `move_snake()` justo antes de llamar a `game_over()` cuando el
tablero está completamente lleno, la única forma de "ganar" en Snake)
elige entre "GAME OVER" y "YOU FILLED THE BOARD!". El `draw()` completo
está en el listado final; los textos del título y del fin de partida se
escriben con `print_centered(y, "...")`, la misma función auxiliar que
en Pong.

**Ahora deberías ver** una pantalla de título; START empieza una
partida; una colisión congela el tablero con la cabeza mostrando los
ojos tachados y un mensaje "GAME OVER", y START vuelve al título.

## Paso 7: puntuación, velocidad y la cuestión de las reservas de memoria

La puntuación es sencilla: 10 puntos por cada pieza de comida, y cada
cuarta pieza hace la serpiente un fotograma más rápida, hasta un límite
de 4 fotogramas por paso (15 celdas por segundo). En la rama de
crecimiento de `move_snake()`:

```lua
        len = len + 1
        eaten = eaten + 1
        score = score + POINTS
        if eaten % FOODS_PER_SPEEDUP == 0 and step_frames > MIN_STEP then
            step_frames = step_frames - 1
        end
        refresh_hud()
```

y `game_over()` actualiza la mejor puntuación (en memoria, por ahora):

```lua
function game_over()
    if score > best then
        best = score
        new_best = true
        refresh_hud()
    end
    state = STATE_OVER
end
```

Lo interesante es `refresh_hud()` y desde dónde se llama. La forma
obvia de dibujar la puntuación es una línea en `draw()`:

```lua
    print(8, 0, "SCORE " .. score)        -- una cadena nueva en cada fotograma
```

Este es el patrón del que tienes que aprender a desconfiar. `..`
construye una cadena nueva. En un entorno de ejecución de Lua
convencional, el recolector de basura la recuperaría un momento después.
**v32lua, por defecto, no tiene recolector de basura.** Su montón es un
*reservador por incremento de puntero* (*bump allocator*): cada reserva
toma las siguientes palabras libres y nunca se devuelve nada, salvo que
el entorno de ejecución sí reutiliza los bloques que una tabla abandona
cuando se le queda pequeño su almacenamiento. (Los detalles están en
[USAGE.md](https://github.com/wedge1020/v32lua/blob/main/doc/USAGE.md#7-heap-management---gc)
y [13-memory-and-arenas.md](13-memory-and-arenas.es.md)). Una cadena creada
en cada fotograma, 60 veces por segundo, es una fuga que crece hasta que
la consola muestra su pantalla roja de "out of memory"; cuánto tarda
depende del tamaño de la cadena y de cuánto más reserve el juego, pero
es inevitable, y ocurrirá en el peor momento, en una sesión larga.

Lo mismo vale para las tablas. Esta es una forma tentadora de escribir
el cuerpo de la serpiente, como una lista de registros:

```lua
body = {}
score = 0
function move_bad(nx, ny)
    local seg = { x = nx, y = ny }        -- una tabla nueva en cada movimiento
    table.insert(body, 1, seg)            -- la nueva cabeza al principio
    table.remove(body)                    -- se descarta la cola
end
```

(Compila, y en un Lua de escritorio estaría bien). Cada movimiento crea
una tabla nueva. `table.remove` descarta una *referencia* a la cola
antigua; nada recupera la memoria. Compáralo con lo que escribimos:

| | Reservas por fotograma / por movimiento | Comportamiento del montón |
|---|---|---|
| registros en una lista | una tabla por movimiento, una cadena por dibujo del HUD | crece sin límite |
| arrays paralelos, un anillo y cadenas en caché (este capítulo) | ninguna | plano después de `init()` |

Las reglas que sigue el juego final, y que vale la pena adoptar:

1. **Reserva todo al arrancar.** `body_x`, `body_y`, `occ`, `turn_q` y
   la tabla `UPDATE` se crean una vez. El bucle que las rellena en
   `init()` las hace crecer hasta su tamaño completo (el entorno de
   ejecución reutiliza los bloques que se les quedan pequeños, así que
   el coste de crecer es pequeño), y a partir de ahí solo se
   *escriben*, nunca se amplían.
2. **Reutiliza las tablas; sobrescribe en lugar de crear.** Mover la
   serpiente sobrescribe dos números y mueve dos índices.
3. **Guarda en caché las cadenas que cambian poco.** `refresh_hud()`
   construye el texto de la puntuación solo cuando la puntuación cambia
   (una vez por manzana, no 60 veces por segundo):

   ```lua
   function refresh_hud()
       -- construye una cadena nueva: llámala cuando cambie la puntuación, no en cada fotograma
       hud_text = "SCORE " .. score .. "   BEST " .. best
   end
   ```

   y `draw()` imprime el `hud_text` guardado. Los literales como
   `"GAME OVER"` no cuestan nada, porque los literales de cadena viven
   en la ROM del cartucho.
4. **Mide.** v32sim 20261124-dev y posteriores pueden vigilar el montón
   mientras se ejecuta un cartucho (`v32sim --heap=PROG.asm PROG.v32`;
   consulta el documento USAGE). Una cifra `used` que sube fotograma
   tras fotograma es una fuga.

También hay herramientas opcionales: compilar con `--gc arena` te da
`arena.mark()` y `arena.release(m)`, que liberan *todo* lo reservado
entre las dos llamadas de una vez, así que un juego podría construir
cadenas temporales libremente dentro de un fotograma y liberarlas al
final. Ese es el tema de
[13-memory-and-arenas.md](13-memory-and-arenas.es.md), y el capítulo del
scroller lo usa por nivel. Una tercera vía es `--gc marksweep`, un
[recolector
de basura](13-memory-and-arenas.es.md#el-recolector-de-basura---gc-marksweep):
con él hasta `move_bad` funciona indefinidamente, a cambio de una pausa
cada vez que recolecta. Una serpiente que no reserva nada no necesita
ninguno de los dos.

**Ahora deberías ver** la puntuación en la esquina subiendo a medida que
comes, y la serpiente cada vez más rápida.

## Paso 8: un récord en la tarjeta de memoria

La tarjeta de memoria de Vircon32 es un pequeño almacén persistente,
separado del cartucho y de la RAM: lo que escribes sobrevive a un
apagado. v32lua la expone como `memcard.*`:

| Llamada | Qué hace |
|---|---|
| `memcard.save(value, position)` | escribe una palabra en `position` |
| `memcard.load(position)` | lee una palabra |
| `memcard.title(string)` | fija el título/id de la tarjeta (20 palabras) |
| `ioports.mem.connected` | true si hay una tarjeta insertada |

Lo que hay que saber, según la
[referencia de la API](https://github.com/wedge1020/v32lua/blob/main/doc/API.md#memory-card-memcard):

* **Direccionamiento por palabras.** Una posición es un número de
  palabra, no de byte. La posición 0 es la primera palabra de la *región
  de datos*; el título de la tarjeta y unas pocas palabras de control
  están antes, en posiciones negativas a las que solo llegas a
  propósito.
* **Los números se recuperan intactos.** Un número guardado con una
  posición explícita vuelve como el mismo número, en cualquier sesión
  posterior. (Las cadenas y tablas guardadas así son punteros en bruto y
  **no** tienen sentido tras un reinicio; usa solo números para los
  guardados con posición explícita).
* **El título no es el título del cartucho.** `memcard.title("...")`
  da nombre a los *datos guardados*: una cadena de hasta 20 caracteres
  (si es más larga se trunca). Es independiente de `--#title`, que da
  nombre al cartucho. Un juego puede jugarse con muchas tarjetas, y una
  tarjeta en principio puede compartirse entre juegos, así que también
  escribimos una marca propia.
* **`memcard.title()` sin argumentos devuelve una tabla recién
  reservada** de 20 números. Eso es una reserva: llámala una vez, nunca
  en el bucle de juego. (Nosotros nunca la necesitamos).
* **Protégete con `ioports.mem.connected`**, un puerto booleano: sin
  tarjeta insertada no hay nada que leer ni escribir.

Nuestra disposición ocupa dos palabras:

| Posición | Contenido |
|---|---|
| 0 | `MAGIC`, el número 5459531 (`0x534E4B`, "SNK"), que significa "Snake escribió esta tarjeta" |
| 1 | la mejor puntuación |

Una tarjeta en blanco o de otro juego tiene otra cosa en la posición 0,
así que el juego la trata como si no tuviera récord. La marca es un
número menor que 2^24, así que un float la representa exactamente.

```lua
MAGIC = 5459531                   -- "SNK" (0x534E4B): marca nuestros datos guardados

function load_best()
    best = 0
    if ioports.mem.connected and memcard.load(0) == MAGIC then
        best = memcard.load(1)
    end
end

function save_best()
    if ioports.mem.connected then
        memcard.title("V32LUA SNAKE")
        memcard.save(MAGIC, 0)
        memcard.save(best, 1)
    end
end
```

`load_best()` se llama una vez desde `init()` (antes de
`refresh_hud()`, para que la primera pantalla de título lo muestre), y
`save_best()` desde `game_over()` solo cuando la puntuación supera el
récord anterior:

```lua
function game_over()
    if score > best then
        best = score
        new_best = true
        save_best()
        refresh_hud()
    end
    state = STATE_OVER
end
```

> [!NOTE]
> Si más adelante haces `--#include "memcard.lua"` de la biblioteca de
> v32lua (mira [15-libraries-and-structure.md](15-libraries-and-structure.es.md)),
> ten en cuenta que su convención de firma reserva las posiciones 0 a 19
> de la región de datos. En ese caso, empieza tus propios datos en la
> posición 20.

Las tarjetas de memoria se tratan con más detalle en
[14-tilemaps-and-saves.md](14-tilemaps-and-saves.es.md).

**Ahora deberías ver** la mejor puntuación en la pantalla de título,
conservada de una partida a otra y, si hay una tarjeta de memoria
conectada al emulador o a la consola, de una sesión a otra. Un récord
nuevo muestra "NEW BEST SCORE!" en la pantalla de fin de partida.

## El listado completo

<details>
<summary>examples/snake/snake.lua (final, 344 líneas)</summary>

```lua
--#title "Snake"
--#version "1.0"
--#texture SHEET "assets/snake.png"

-- Snake para Vircon32, escrito con v32lua (API nativa).
-- La cruceta dirige, START empieza.  La mejor puntuación se guarda en la tarjeta de memoria.

------------------------------------------------------------------------
-- Constantes
------------------------------------------------------------------------
SCREEN_W = 640
SCREEN_H = 360

CELL    = 20                      -- una celda de la cuadrícula mide 20 x 20 píxeles
GRID_W  = 32                      -- 32 columnas ...
GRID_H  = 17                      -- ... y 17 filas bajo un HUD de 20 px
FIELD_Y = 20                      -- y en pantalla de la parte superior de la cuadrícula
CAP     = GRID_W * GRID_H         -- máximo de celdas que la serpiente podría llenar

-- Las direcciones se numeran 0..3, en sentido horario desde "derecha".  El tile
-- de cabeza para la dirección d es TILE_HEAD + d, y la opuesta de d es (d + 2) % 4.
DIR_RIGHT = 0
DIR_DOWN  = 1
DIR_LEFT  = 2
DIR_UP    = 3
DX = { [0] =  1, 0, -1,  0 }
DY = { [0] =  0, 1,  0, -1 }
-- id de botón del mando (0 Izquierda, 1 Derecha, 2 Arriba, 3 Abajo) -> dirección
BTN_DIR = { [0] = DIR_LEFT, DIR_RIGHT, DIR_UP, DIR_DOWN }

-- Hoja de sprites: 7 tiles en fila.  Número de región = número de tile.
TILE_BODY = 0
TILE_FOOD = 1
TILE_HEAD = 2                     -- 2..5: derecha, abajo, izquierda, arriba
TILE_DEAD = 6
NUM_TILES = 7

START_STEP = 10                   -- fotogramas entre movimientos al principio
MIN_STEP   = 4                    -- ... y a la máxima velocidad
FOODS_PER_SPEEDUP = 4
POINTS     = 10

STATE_TITLE = 0
STATE_PLAY  = 1
STATE_OVER  = 2

MAGIC = 5459531                   -- "SNK" (0x534E4B): marca nuestros datos guardados

------------------------------------------------------------------------
-- Estado.  Cada tabla se crea UNA VEZ, en init(), y se reutiliza.
------------------------------------------------------------------------
state = STATE_TITLE
body_x = {}                       -- búfer circular: x de cada celda del cuerpo
body_y = {}                       -- búfer circular: y de cada celda del cuerpo
occ    = {}                       -- occ[cell] es true donde está la serpiente
head   = 1                        -- índice de la cabeza en el anillo
tail   = 1                        -- índice de la cola en el anillo
len    = 0
dir    = DIR_RIGHT
turn_q = { 0, 0 }                 -- giros en búfer (dos como máximo)
turn_n = 0

food_x = 0
food_y = 0
step_frames = START_STEP
step_timer  = 0
eaten  = 0
score  = 0
best   = 0
new_best = false
won      = false
hud_text = "SCORE 0   BEST 0"
UPDATE = {}                       -- la rellena init(): una función por estado

------------------------------------------------------------------------
-- Funciones auxiliares
------------------------------------------------------------------------
-- Traduce una posición de la cuadrícula a una ranura de la tabla de ocupación (1 .. CAP)
function cell(x, y)
    return y * GRID_W + x + 1
end

function print_centered(y, text)
    print((SCREEN_W - #text * 10) / 2, y, text)   -- fuente de la BIOS: 10 px de ancho
end

function refresh_hud()
    -- construye una cadena nueva: llámala cuando cambie la puntuación, no en cada fotograma
    hud_text = "SCORE " .. score .. "   BEST " .. best
end

------------------------------------------------------------------------
-- Tarjeta de memoria
------------------------------------------------------------------------
function load_best()
    best = 0
    if ioports.mem.connected and memcard.load(0) == MAGIC then
        best = memcard.load(1)
    end
end

function save_best()
    if ioports.mem.connected then
        memcard.title("V32LUA SNAKE")
        memcard.save(MAGIC, 0)
        memcard.save(best, 1)
    end
end

------------------------------------------------------------------------
-- Serpiente
------------------------------------------------------------------------
-- Pone una pieza de comida en una celda al azar que la serpiente no cubre.
-- En lugar de probar hasta dar con una celda libre, cuenta las celdas
-- libres, elige la k-ésima y recorre la cuadrícula para encontrarla.
function place_food()
    local k = math.random(1, CAP - len)
    for i = 1, CAP do
        if not occ[i] then
            k = k - 1
            if k == 0 then
                food_x = (i - 1) % GRID_W
                food_y = math.floor((i - 1) / GRID_W)
                return
            end
        end
    end
end

function new_game()
    for i = 1, CAP do occ[i] = false end

    -- una serpiente de 3 celdas en el centro del campo, hacia la derecha
    local y = math.floor(GRID_H / 2)
    for n = 1, 3 do
        body_x[n] = 8 + n
        body_y[n] = y
        occ[cell(8 + n, y)] = true
    end
    tail = 1
    head = 3
    len  = 3
    dir  = DIR_RIGHT
    turn_n = 0

    step_frames = START_STEP
    step_timer  = 0
    eaten = 0
    score = 0
    new_best = false
    won = false
    refresh_hud()
    place_food()
    state = STATE_PLAY
end

function game_over()
    if score > best then
        best = score
        new_best = true
        save_best()
        refresh_hud()
    end
    state = STATE_OVER
end

-- Intenta poner un giro en cola.  Cada giro se compara con la dirección que
-- la serpiente LLEVARÁ cuando llegue a él: el último giro en cola, o la
-- dirección actual si no hay nada en cola.
function try_turn(d)
    local last = dir
    if turn_n > 0 then last = turn_q[turn_n] end
    if d == last or d == (last + 2) % 4 then return end   -- igual u opuesta
    if turn_n < 2 then
        turn_n = turn_n + 1
        turn_q[turn_n] = d
    end
end

function read_input()
    for b = 0, 3 do
        if btnp(b, 0) then try_turn(BTN_DIR[b]) end
    end
end

-- Un paso del juego: toma un giro de la cola, mueve la cabeza una celda
-- y, o bien crece (comió), o bien mueve la cola tras ella.
function move_snake()
    if turn_n > 0 then
        dir = turn_q[1]
        turn_q[1] = turn_q[2]
        turn_n = turn_n - 1
    end

    local nx = body_x[head] + DX[dir]
    local ny = body_y[head] + DY[dir]
    if nx < 0 or nx >= GRID_W or ny < 0 or ny >= GRID_H then
        game_over()                                       -- choque con una pared
        return
    end

    local tx = body_x[tail]
    local ty = body_y[tail]
    local grows = (nx == food_x and ny == food_y)

    local hit = occ[cell(nx, ny)]
    -- entrar en la celda que la cola está a punto de dejar es válido
    if hit and not grows and nx == tx and ny == ty then hit = false end
    if hit then
        game_over()                                       -- nos hemos mordido
        return
    end

    if not grows then
        occ[cell(tx, ty)] = false
        tail = tail % CAP + 1
    end
    head = head % CAP + 1
    body_x[head] = nx
    body_y[head] = ny
    occ[cell(nx, ny)] = true

    if grows then
        len = len + 1
        eaten = eaten + 1
        score = score + POINTS
        if eaten % FOODS_PER_SPEEDUP == 0 and step_frames > MIN_STEP then
            step_frames = step_frames - 1
        end
        refresh_hud()
        if len >= CAP then                                -- el tablero está lleno
            won = true
            game_over()
        else
            place_food()
        end
    end
end

------------------------------------------------------------------------
-- Una función de actualización por estado
------------------------------------------------------------------------
function update_title()
    if btnp(4, 0) then
        math.randomseed(system.frames())      -- varía los números aleatorios
        new_game()
    end
end

function update_play()
    read_input()
    step_timer = step_timer + 1
    if step_timer >= step_frames then
        step_timer = 0
        move_snake()
    end
end

function update_over()
    if btnp(4, 0) then state = STATE_TITLE end
end

function update()
    UPDATE[state]()
end

------------------------------------------------------------------------
-- Dibujo
------------------------------------------------------------------------
function draw_tile(tile, x, y)
    spr(tile, x * CELL, FIELD_Y + y * CELL)
end

function draw_snake()
    local i = tail
    for n = 1, len - 1 do
        draw_tile(TILE_BODY, body_x[i], body_y[i])
        i = i % CAP + 1
    end
    local t = TILE_HEAD + dir
    if state == STATE_OVER and not won then t = TILE_DEAD end
    draw_tile(t, body_x[head], body_y[head])
end

function draw()
    ioports.gpu.clear(0xFF281818)
    if state == STATE_TITLE then
        print_centered(110, "S N A K E")
        print_centered(190, "PRESS START")
        print_centered(250, hud_text)
        return
    end

    rect(0, FIELD_Y - 1, SCREEN_W - 1, SCREEN_H - 1, 0xFF886644)
    print(8, 0, hud_text)
    draw_tile(TILE_FOOD, food_x, food_y)
    draw_snake()

    if state == STATE_OVER then
        if won then
            print_centered(130, "YOU FILLED THE BOARD!")
        else
            print_centered(130, "GAME OVER")
        end
        if new_best then print_centered(160, "NEW BEST SCORE!") end
        print_centered(200, "PRESS START")
    end
end

------------------------------------------------------------------------
-- Puntos de entrada
------------------------------------------------------------------------
function init()
    -- define una región de la GPU por cada tile de la hoja de sprites
    ioports.gpu.texture = SHEET
    for i = 0, NUM_TILES - 1 do
        ioports.gpu.region = i
        ioports.gpu.minX = i * CELL
        ioports.gpu.minY = 0
        ioports.gpu.maxX = i * CELL + CELL - 1
        ioports.gpu.maxY = CELL - 1
        ioports.gpu.hotX = i * CELL            -- punto de anclaje = esquina superior izquierda
        ioports.gpu.hotY = 0
    end

    -- reserva una sola vez todo lo que el juego va a necesitar
    for i = 1, CAP do
        body_x[i] = 0
        body_y[i] = 0
        occ[i]    = false
    end

    UPDATE[STATE_TITLE] = update_title
    UPDATE[STATE_PLAY]  = update_play
    UPDATE[STATE_OVER]  = update_over

    load_best()
    refresh_hud()
end

function game_loop()
    update()
    draw()
end
```

</details>

## Compílalo

Desde `examples/snake/`, con las DevTools de Vircon32 (`assemble`,
`packrom`, `png2vircon`) y `v32lua` en tu `PATH` (mira
[02-installing.md](02-installing.es.md)):

```sh
python3 make_assets.py       # opcional: necesita Pillow; snake.png está en el repositorio
v32lua -o obj/snake.asm snake.lua
./Make.sh                    # en Windows: Make.bat
```

La primera ejecución de `v32lua` escribe `obj/snake.asm`, `obj/snake.xml`
y los scripts de compilación `Make.sh` y `Make.bat` junto a `snake.lua`.
`Make.sh` repite la compilación, ensambla, convierte `assets/snake.png`
con `png2vircon` y empaqueta `bin/snake.v32`; con `v32opt` instalado
también construye `bin/snakeOpt.v32`. Ejecuta el resultado en el
emulador de Vircon32 o en
[v32sim](https://github.com/wedge1020/v32sim); para ver que el récord
persiste, ejecútalo con una tarjeta de memoria conectada al emulador.
Consulta [04-build-pipeline.md](04-build-pipeline.es.md) para saber qué hace
cada etapa. El compilador crea `obj/` y el script crea `bin/`; `rm -rf bin
obj` borra todo lo que generó la compilación.

## Ideas para ampliarlo

* **Suelo de tablero de ajedrez.** Añade dos tiles de suelo a la hoja y
  dibújalos. Piensa antes en el coste: 544 llamadas a `spr()` por
  fotograma son una buena parte del presupuesto de 250.000 ciclos del
  fotograma. Mídelo con `system.cycles()`, o dibuja el suelo una sola
  vez en un fondo del tamaño de una textura de alguna otra forma.
* **Movimiento suave.** Dibuja la cabeza a medio camino entre celdas
  usando `step_timer / step_frames`.
* **Sonido.** Un pitido al comer y un tono grave al morir, como en
  [Pong](10-tutorial-pong.es.md#paso-7-efectos-de-sonido).
* **Pausa.** Añade un `STATE_PAUSE` que se activa y desactiva con START
  durante la partida; es una entrada más en `UPDATE`.
* **Obstáculos.** Pon unas cuantas celdas de pared en `occ` al empezar
  una partida, y `place_food()` las evitará y `move_snake()` las hará
  mortales sin ningún otro cambio.
* **Modo con vuelta al otro lado.** Sustituye la comprobación de paredes
  por aritmética modular sobre `nx` y `ny`.
* **Una tabla de récords** con iniciales: aquí entran
  `memcard.save(a_table)` (la forma sin posición, que añade al final) y
  `memcard.load_table(position)`; mira
  [14-tilemaps-and-saves.md](14-tilemaps-and-saves.es.md).
* **Dos jugadores en los mandos 0 y 1**, cada uno con sus propios
  búferes circulares.

---

← [10. Tutorial: Pong](10-tutorial-pong.es.md) · [Índice](README.es.md) · [12. Tutorial: un scroller](12-tutorial-scroller.es.md) →
