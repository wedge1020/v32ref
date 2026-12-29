[English](14-tilemaps-and-saves.md) | **Español** | [Français](14-tilemaps-and-saves.fr.md)

# 14. Mapas de tiles y guardado

Dos funciones que la mayoría de los juegos necesitan tarde o temprano, y
que v32lua admite directamente: los **mapas de tiles** (disposiciones de
niveles guardadas en el cartucho y dibujadas tile a tile) y la
**tarjeta de memoria** (el dispositivo de guardado persistente de la
consola). Ambas se basan en palabras y ambas tienen algunas aristas que
es más fácil aprender aquí que en un informe de error.

Este capítulo tiene tres programas de ejemplo completos en
[`examples/ch14-tilemap-save/`](examples/ch14-tilemap-save/): un paseo
con desplazamiento lateral por un nivel de tiles con cámara y
colisiones, una sala de dos capas leída de un mapa de Tiled, y un
registro de partida guardada con una suma de comprobación.

## Contenido

- [Mapas de tiles](#mapas-de-tiles)
  - [Declarar un mapa de tiles](#declarar-un-mapa-de-tiles)
  - [El formato CSV y sus límites](#el-formato-csv-y-sus-límites)
  - [Mapas de Tiled (.tmx)](#mapas-de-tiled-tmx)
  - [Constantes de tamaño](#constantes-de-tamaño)
  - [tilemap.get, tilemap.set, tilemap.render](#tilemapget-tilemapset-tilemaprender)
  - [Primero en ROM, en RAM con la primera escritura](#primero-en-rom-en-ram-con-la-primera-escritura)
  - [Dos capas de un .tmx](#dos-capas-de-un-tmx)
  - [Dibujar un mapa con desplazamiento usando una cámara](#dibujar-un-mapa-con-desplazamiento-usando-una-cámara)
  - [Colisión con tiles](#colisión-con-tiles)
  - [El programa completo](#el-programa-completo)
- [La tarjeta de memoria](#la-tarjeta-de-memoria)
  - [El modelo del hardware](#el-modelo-del-hardware)
  - [La API memcard](#la-api-memcard)
  - [Sin tarjeta](#sin-tarjeta)
  - [Un formato de guardado robusto](#un-formato-de-guardado-robusto)
  - [Guardar tablas](#guardar-tablas)
  - [Probar los guardados](#probar-los-guardados)

## Mapas de tiles

Un mapa de tiles es una cuadrícula de números. v32lua no le da a la
cuadrícula ningún significado propio, pero el natural, y el que supone
`tilemap.render()`, es que cada número es un **id de región de la GPU**:
el id que le pasarías a `spr()` para dibujar ese tile.

Los mapas de tiles de v32lua son deliberadamente pequeños: una
cuadrícula plana por declaración, sin tiles animados, sin listas de
objetos. Las capas son varios mapas de tiles dibujados en
orden; todo lo demás es lógica de tu juego.

### Declarar un mapa de tiles

Como las texturas y los sonidos, un mapa de tiles se declara con una
indicación `--#` al principio del código fuente:

```lua
--#texture TILES "assets/tiles.png"
--#tilemap LEVEL "assets/level.csv"
```

`LEVEL` se convierte en un **nombre en tiempo de compilación**. No es un
valor de Lua: no puedes guardarlo en una variable, pasarlo a una función
ni calcularlo. Solo puede aparecer como primer argumento de
`tilemap.get`, `tilemap.set` y `tilemap.render`, y el compilador lo
resuelve al tamaño del mapa y a su posición en la ROM. Un segundo
`--#tilemap` con el mismo nombre es un error de compilación.

A diferencia de las texturas y los sonidos, un mapa de tiles **no** es
un recurso del cartucho: no se añade nada al XML, y `packrom` nunca lo
ve. Sus celdas se escriben directamente en el programa como constantes,
así que un mapa de tiles pasa a formar parte de la ROM de código del
cartucho. (Consulta [el proceso de compilación](04-build-pipeline.es.md)
para las demás indicaciones `--#`).

> [!NOTE]
> La ruta de un archivo `--#tilemap` se resuelve respecto a la carpeta
> del **archivo fuente que compilas**, como las rutas de texturas y
> sonidos (también cuando la indicación está en un archivo incluido con
> `--#include`), así que la compilación funciona desde cualquier
> directorio actual (`v32lua -o obj/game.asm
> examples/api-tour/api_tour.lua` desde la raíz del repositorio
> encuentra `examples/api-tour/assets/level.csv`). Una ruta absoluta se
> usa tal cual. Si no se encuentra el archivo, el mensaje dice dónde
> buscó el compilador:
>
> ```text
> [Semantic Error] on line 1: --#tilemap 'M': could not open 'sub/missing.csv' (a tilemap path is relative to the source file's folder, not to the current directory; tried 'a/sub/missing.csv')
> ```

### El formato CSV y sus límites

El archivo es texto plano, una fila del mapa por línea, con los id de
tile separados por comas:

```text
2,2,2,3,2,2
1,1,1,1,1,1
```

Las reglas, según el analizador:

* El **número de filas** es la altura; el número de valores de la
  **primera fila** es la anchura. Todas las demás filas deben tener
  exactamente ese número de valores, o la compilación se detiene con un
  error que nombra la fila.
* Las líneas en blanco se omiten, y se recortan un `\r` o espacios
  finales, así que un archivo creado en Windows funciona.
* Los valores se leen como enteros. Cualquier cosa que no sea un número
  se lee como 0 (no es un error). Se aceptan valores negativos.
* No hay cabecera, ni sintaxis de comentarios, ni comillas. Una capa
  exportada desde Tiled ("Export As... CSV") ya está en este formato.
* La extensión del archivo no importa: la demo que viene con v32lua usa
  `.map`, los ejemplos de aquí usan `.csv`.
* El mapa cuesta **una palabra de ROM por celda**. Un mapa de 64 x 11
  son 704 palabras. No hay un límite de tamaño estricto aparte del
  presupuesto de ROM del cartucho (el código y los datos constantes
  deben estar en los primeros 4M palabras, mira
  [NaN-boxing](16-advanced-features.es.md#nan-boxing-con-algo-de-detalle)).

El id de tile 0 es solo un número. Si lo usas para "vacío", dilo en tu
código: o bien lo omites tú mismo, o bien lo pasas como `skip_id` a
`tilemap.render()`.

### Mapas de Tiled (.tmx)

La misma indicación lee también un mapa guardado por
[Tiled](https://www.mapeditor.org), así que no hay paso de exportación
(hace falta v32lua `20261224-dev` o posterior). Una indicación es una
capa de tiles: la primera, o aquella cuyo nombre sigue a la ruta.

```lua
--#tilemap LEVEL "assets/level.tmx"          -- the map's first tile layer
--#tilemap WALLS "assets/level.tmx" "walls"  -- the layer called "walls"
```

Un `.tmx` se puede dibujar en Tiled o en el editor de mapas de tiles del
[IDE de v32emu](../v32emu-ide.es.md). Las reglas:

* Los números son los del `tiled2vircon` oficial: los tiles se cuentan
  desde 0, fila a fila, la de arriba primero, y **un hueco vacío también
  es 0**. Deja vacío el primer tile de la imagen del conjunto de tiles,
  para que 0 tenga un solo significado. Una exportación CSV de Tiled
  escribe -1 en los huecos, así que cambia `skip_id` o tus comprobaciones
  cuando un mapa pase de `.csv` a `.tmx`.
* Los tiles volteados o girados conservan solo su número, con un aviso.
* Los datos de capa pueden ser CSV, XML o Base64 (sin comprimir, zlib o
  gzip). No se leen mapas infinitos ni Zstandard.
* La ruta sigue las reglas de arriba. Una capa que no existe es un error
  que enumera las capas que hay:

```text
[Semantic Error] on line 1: --#tilemap 'M': "assets/level.tmx" has no layer "nope"; it has "scenery", "walls"
```

**Un `.vmap` en `--#tilemap`.** `--#tilemap` también admite un `.vmap`, con el ancho del mapa en tiles detrás del archivo y, si quieres, el alto (necesita v32lua `20261229-dev` o posterior): `--#tilemap WALLS "obj/walls.vmap" 20 11`. El archivo no contiene más que los números de los tiles, así que el ancho no se puede omitir; `WALLS_WIDTH` y `WALLS_HEIGHT` quedan definidas, pero no los dos tamaños del tile. Da también el alto: se comprueba, mientras que un ancho equivocado que resulte dividir el número de tiles pasa inadvertido y deforma el mapa. Si tienes el `.tmx`, nombrarlo es más sencillo. Un `tiled2vircon` publicado (hasta la v26.11.05) escribe un `.vmap` defectuoso cuando el Tile Layer Format del mapa es Base64: ponlo en CSV, o convierte con MEDIAtoVIRCON.

### Constantes de tamaño

Cada mapa de tiles viene con `NAME_WIDTH` y `NAME_HEIGHT`, su tamaño en
tiles, tanto desde un `.csv` como desde un `.tmx`. Un `.tmx` da además
`NAME_TILE_WIDTH` y `NAME_TILE_HEIGHT`, el tamaño de un tile en píxeles;
un `.csv` o un `.vmap` no lo registra. Son números fijados antes de que se ejecute tu
primera instrucción, así que el programa no necesita repetir lo que dice
el archivo:

```lua
MAP_W = LEVEL_WIDTH      -- instead of MAP_W = 64, "must match the file"
MAP_H = LEVEL_HEIGHT
```

Un nombre que tu programa asigna en el nivel superior, o declara como
función, sigue siendo tuyo y no recibe la constante.

### tilemap.get, tilemap.set, tilemap.render

```text
tilemap.get(NAME, x, y)        -> number, or nil when out of bounds
tilemap.set(NAME, x, y, v)     -> v   (out-of-bounds write: silent no-op)
tilemap.render(NAME, sx, sy, w, h, x, y, tile_w, tile_h [, skip_id])
```

| Llamada | Semántica |
| --- | --- |
| `tilemap.get(NAME, x, y)` | `x` es la columna e `y` la fila, ambas **empezando en 0** (a diferencia de las tablas de Lua). Fuera de rango en cualquier eje, en cualquier dirección, da `nil`. Leer de la ROM no cuesta RAM. |
| `tilemap.set(NAME, x, y, v)` | Guarda `v` (cualquier número, **no** limitado de 0 a 255; un id de región puede ser mayor). Las escrituras fuera de rango no hacen nada. La primera llamada sobre un mapa de tiles dado lo promueve a RAM (siguiente sección). |
| `tilemap.render(NAME, sx, sy, w, h, x, y, tile_w, tile_h [, skip_id])` | Dibuja en pantalla, en el píxel `(x, y)`, el bloque de `w` x `h` celdas que empieza en la celda `(sx, sy)`, con un `spr(tile_value, screen_x, screen_y)` por celda, y las celdas separadas `tile_w` y `tile_h` píxeles. Lee la copia promovida en RAM si existe, así que los cambios se ven. Nunca promueve. |

Detalles de `render` que importan:

* `sx` y `sy` se **limitan** a `0 .. max(0, dimension - w_or_h)`, así
  que puedes llevar una posición de desplazamiento más allá del borde
  sin dibujar basura. Mantén `w` y `h` no mayores que el mapa: una
  ventana más ancha que el mapa no se limita, y sus celdas sobrantes se
  leen del sitio equivocado (el índice sigue hacia la fila siguiente).
* `tile_w` y `tile_h` son obligatorios. Solo fijan la *separación*; cada
  región se dibuja a su propio tamaño nativo, así que una región más
  estrecha queda pegada al borde izquierdo de su celda.
* `skip_id` suprime la llamada a `spr()` en las celdas iguales a él (no
  se dibuja nada), que es la forma barata de dejar vacíos los mapas
  dispersos.
* Se desplaza en **celdas enteras**, no en píxeles. No hay
  desplazamiento fraccionario; mira [más abajo](#dibujar-un-mapa-con-desplazamiento-usando-una-cámara)
  cómo hacer a mano un desplazamiento suave al píxel.
* Cada celda dibujada es un dibujo de la GPU, así que el coste es el
  número de celdas por el coste habitual de `spr()` y del presupuesto de
  píxeles (mira [el presupuesto de píxeles de la GPU](../asmref.es.md#presupuesto-de-píxeles-de-la-gpu)).

Pasar números enteros para `x` e `y` es el hábito seguro; las
coordenadas fraccionarias se convierten a enteros mediante la
conversión del hardware, y no deberías depender de cómo.

### Primero en ROM, en RAM con la primera escritura

Un mapa de tiles empieza su vida **de solo lectura, en ROM**.
`tilemap.get` y `tilemap.render` lo leen directamente de ahí, sin coste
de RAM.

El *primer* `tilemap.set()` sobre un mapa de tiles dado lo promueve: el
entorno de ejecución reserva `width x height` palabras en el montón,
copia todas las celdas y, a partir de ahí, el mapa de tiles es un array
en RAM. Las escrituras posteriores van directamente. La promoción es por
mapa de tiles, así que editar un mapa no afecta a otro.

Consecuencias:

* **Calcula la RAM**: un mapa de 64 x 11 son 704 palabras una vez
  editado, un mapa de 256 x 64 son 16.384. Es una reserva única.
* La copia se hace **dentro de la arena que esté abierta en ese
  momento**, pero el entorno de ejecución la fija, así que una
  liberación de arena nunca la libera. Aun así, el hábito más limpio es
  hacer el primer `set` fuera de cualquier arena.
* Una copia **no se restablece** cuando el jugador muere o se reinicia
  un nivel. Si quieres el mapa original otra vez, tienes que volver a
  escribir las celdas tú mismo (o mantener una tabla aparte de "qué
  bloques siguen vivos", que es lo que hace la demo de Breakout
  incluida: el mapa de tiles es el diseño inmutable del nivel, y una
  tabla registra lo que se ha destruido).

### Dos capas de un .tmx

[`examples/ch14-tilemap-save/layers.lua`](examples/ch14-tilemap-save/layers.lua)
lee dos capas de
[`assets/level.tmx`](examples/ch14-tilemap-save/assets/level.tmx), una
sala de 20 x 11: `scenery`, que solo se dibuja, y `walls`, que se dibuja
y además detiene al jugador. El primer tile de `layers.png` está vacío,
así que `tilemap.render()` recibe 0 como `skip_id`, y el id de una región
es el número del tile. La cruceta mueve al jugador.

![Una sala con paredes de ladrillo, arbustos verdes y un pequeño jugador amarillo detenido contra una pared que cuelga del techo](images/ch14-layers.png)

<details>
<summary>layers.lua</summary>

```lua
--#title "Ch14: two layers from a .tmx"
--#texture TILES "assets/layers.png"
--#tilemap SCENERY "assets/level.tmx"            -- la primera capa de tiles
--#tilemap WALLS   "assets/level.tmx" "walls"    -- la capa llamada walls

PLAYER = 3               -- región del jugador (las paredes son el tile 2)
SIZE   = 24              -- el jugador mide 24 x 24 píxeles
px, py = 64, 64

function define_region(id, x, w, h)
    ioports.gpu.region = id
    ioports.gpu.minX = x
    ioports.gpu.minY = 0
    ioports.gpu.maxX = x + w - 1
    ioports.gpu.maxY = h - 1
    ioports.gpu.hotX = x
    ioports.gpu.hotY = 0
end

function init()
    ioports.gpu.texture = TILES
    define_region(1, 32, 32, 32)          -- la región n es el tile n: el arbusto
    define_region(2, 64, 32, 32)          -- el ladrillo
    define_region(PLAYER, 96, SIZE, SIZE)
end

-- ¿Hay una pared bajo el píxel (x, y)?  Fuera del mapa tilemap.get()
-- da nil, que tampoco es 0, así que el exterior también es sólido.
function wall_at(x, y)
    return tilemap.get(WALLS, x // WALLS_TILE_WIDTH, y // WALLS_TILE_HEIGHT) ~= 0
end

-- ¿puede estar la caja del jugador con la esquina superior izquierda en (x, y)?
function free(x, y)
    local r, b = x + SIZE - 1, y + SIZE - 1
    return not (wall_at(x, y) or wall_at(r, y) or wall_at(x, b) or wall_at(r, b))
end

function draw_layers()
    tilemap.render(SCENERY, 0, 0, SCENERY_WIDTH, SCENERY_HEIGHT, 0, 0,
                   SCENERY_TILE_WIDTH, SCENERY_TILE_HEIGHT, 0)    -- 0: omitir lo vacío
    tilemap.render(WALLS, 0, 0, WALLS_WIDTH, WALLS_HEIGHT, 0, 0,
                   WALLS_TILE_WIDTH, WALLS_TILE_HEIGHT, 0)
end

function game_loop()
    local dx, dy = 0, 0
    if btn(0) then dx = -2 end
    if btn(1) then dx = 2 end
    if btn(2) then dy = -2 end
    if btn(3) then dy = 2 end
    if free(px + dx, py) then px = px + dx end    -- un eje cada vez
    if free(px, py + dy) then py = py + dy end

    ioports.gpu.clear(rgba(100, 170, 255))
    draw_layers()
    spr(PLAYER, px, py)
end
```

</details>

```sh
cd examples/ch14-tilemap-save
v32lua -o obj/layers.asm layers.lua && ./Make.sh      # bin/layers.v32
```

Nada en el programa dice lo grandes que son el mapa o sus tiles. Cambia
el mapa, compila de nuevo, y los bucles y las colisiones lo siguen.

### Dibujar un mapa con desplazamiento usando una cámara

El scroller más sencillo es una sola llamada a `tilemap.render`:

```lua
-- 20 columnas x 6 filas de celdas de 32 píxeles, empezando en la columna "col"
tilemap.render(LEVEL, col, 0, 20, 6, 0, 0, 32, 32)
```

Cambiar `col` en uno mueve la imagen 32 píxeles. Eso está bien para un
juego de puzles o una mazmorra en cuadrícula (la
`demos/api_tilemap` incluida hace exactamente esto), pero en un juego de
plataformas quieres que el mundo se deslice píxel a píxel. Para eso,
dibuja las celdas tú mismo: la posición en píxeles de la cámara se
divide en una parte de tiles enteros y un resto dentro del tile.

```mermaid
flowchart LR
    C["x de la cámara en píxeles (cam_x)"] --> F["primera columna = cam_x // 32"]
    C --> R["desplazamiento = cam_x - first * 32 (de 0 a 31)"]
    F --> D["dibujar las columnas first .. first + 20"]
    R --> D
    D --> S["cada celda en i * 32 - shift"]
```

```lua
local first = cam_x // TILE                 -- primera columna visible
local shift = cam_x - first * TILE          -- cuántos píxeles queda recortada
for ty = 0, MAP_H - 1 do
    for i = 0, 20 do                        -- una columna extra, por el desplazamiento
        local t = tilemap.get(LEVEL, first + i, ty)
        if t ~= nil and t ~= 0 then
            spr(t, i * TILE - shift, ty * TILE)
        end
    end
end
```

Por qué funciona, paso a paso:

1. Una pantalla de 640 píxeles muestra 20 columnas enteras de 32
   píxeles, pero cuando la cámara no está en el límite de un tile
   necesitas ver también el borde derecho de una columna 21. Ese es el
   bucle `0 .. 20`.
2. `cam_x // TILE` es la columna bajo el borde izquierdo de la cámara, y
   `shift` es cuánto se ha adentrado el borde en esa columna. Cada celda
   se dibuja `shift` píxeles más a la izquierda que su posición en la
   cuadrícula.
3. `tilemap.get` devuelve `nil` cuando `first + i` pasa del extremo
   derecho del mapa, lo que resuelve la comprobación `t ~= nil`, así que
   el bucle no necesita limitar nada por su cuenta. (Lo que limitas es
   la cámara).
4. La cámara sigue al jugador y se limita al mapa:

   ```lua
   cam_x = px + PW // 2 - VIEW_W // 2        -- centrar en el jugador
   if cam_x < 0 then cam_x = 0 end
   if cam_x > CAM_MAX then cam_x = CAM_MAX end   -- CAM_MAX = anchura del mapa - pantalla
   ```
5. Lo que no son tiles (el jugador, los enemigos) se dibuja en
   `world_x - cam_x`. Toda la lógica del juego se mantiene en
   coordenadas del **mundo**; solo el dibujo resta la cámara.

El coste es de unos 21 x 11 = 231 pares `tilemap.get` + `spr` por
fotograma. Con estos tamaños cabe holgadamente en el fotograma de
250.000 ciclos; si llegas a tiles de 16 píxeles (unas 900 celdas), mide
con `system.cycles()` (mira el [capítulo 6](06-game-loop-and-timing.es.md))
y plantéate usar `skip_id` o dibujar solo las celdas no vacías. El
presupuesto de píxeles (mira el
[presupuesto de píxeles de la GPU](../asmref.es.md#presupuesto-de-píxeles-de-la-gpu)) rara
vez es el límite para los tiles: 231 celdas de 32 x 32 son unos 237.000
píxeles de un presupuesto de 2.073.600 por fotograma.

### Colisión con tiles

La colisión contra un mapa de tiles es una consulta, no una búsqueda.
Para preguntar "¿está el jugador dentro de una pared?", convierte las
esquinas de la caja del jugador a coordenadas de tile con `//` y
comprueba los tiles que tocan:

```lua
function solid(tx, ty)
    local t = tilemap.get(LEVEL, tx, ty)
    if t == nil then
        return tx < 0 or tx >= MAP_W      -- los bordes laterales del mapa son paredes
    end
    return t == 1 or t == 2               -- los id de tile 1 y 2 son sólidos
end

function hits_solid(x, y)                 -- caja con la esquina superior izquierda en (x, y)
    local x0 = x // TILE
    local x1 = (x + PW - 1) // TILE
    local y0 = y // TILE
    local y1 = (y + PH - 1) // TILE
    for ty = y0, y1 do
        for tx = x0, x1 do
            if solid(tx, ty) then return true end
        end
    end
    return false
end
```

Una caja de como mucho 32 x 32 píxeles toca como mucho cuatro tiles, así
que son unas pocas consultas. Dos detalles lo hacen robusto:

* **Mueve un eje cada vez, píxel a píxel**. Moverse en X, comprobar, y
  luego moverse en Y, comprobar, permite al jugador deslizarse a lo
  largo de las paredes en lugar de quedarse pegado, y los pasos de un
  píxel significan que un jugador rápido nunca puede saltarse una pared
  fina. Con velocidades de unos pocos píxeles por fotograma son unas
  pocas llamadas a `hits_solid`, y es barato. El bucle del ejemplo es:

  ```lua
  function move_x(dx)
      local step = 1
      if dx < 0 then step = -1 end
      for i = 1, math.abs(dx) do
          if hits_solid(px + step, py) then
              vx = 0
              return
          end
          px = px + step
      end
  end
  ```
* **Qué significa `nil`** es una decisión. Por encima y por debajo del
  mapa significa "ahí no hay nada" (así un foso es un espacio abierto, y
  el jugador puede caer fuera y reiniciarse). En los lados es una pared.
  Elige según el juego.

Las *propiedades* de los tiles distintas de "sólido" siguen la misma
idea: mantén una tabla indexada por id de tile (`SOLID[t]`, `DAMAGE[t]`)
o compara rangos (`t >= 10 and t < 20` significa "escalera"). Los id son
solo números.

Los objetos que se recogen cambian el mapa. El ejemplo quita una moneda
con `tilemap.set(LEVEL, tx, ty, 0)`, que es también el momento en que el
mapa se promueve a RAM.

### El programa completo

[`examples/ch14-tilemap-save/tilemap_walk.lua`](examples/ch14-tilemap-save/tilemap_walk.lua)
está completo. Sus recursos los genera
[`make_assets.py`](examples/ch14-tilemap-save/make_assets.py) (biblioteca
estándar de Python y Pillow): una hoja de 128 x 32 con tres tiles de
32 x 32 (hierba, tierra, moneda) y un jugador de 20 x 28, más un
`level.csv` de 64 x 11. El programa toma el tamaño del mapa de
`LEVEL_WIDTH` y `LEVEL_HEIGHT`. Controles: izquierda y derecha para
caminar, A para saltar.

<details>
<summary>tilemap_walk.lua</summary>

```lua
--#title "Ch14: tilemap, camera, collision"
--#texture TILES "assets/tiles.png"
--#tilemap LEVEL "assets/level.csv"

-- Un mapa de tiles de 64 x 11, tiles de 32 px, desplazamiento suave al píxel
-- con una cámara, colisión con tiles, y monedas recogidas con tilemap.set().

TILE     = 32
MAP_W    = LEVEL_WIDTH   -- en tiles: lo da --#tilemap LEVEL (64)
MAP_H    = LEVEL_HEIGHT  -- (11)
VIEW_W   = 640
CAM_MAX  = MAP_W * TILE - VIEW_W      -- la cámara nunca muestra más allá del mapa

REGION_PLAYER = 4
PW, PH   = 20, 28        -- caja de colisión del jugador en píxeles

START_X, START_Y = 64, 260

px, py   = START_X, START_Y
vx, vy   = 0, 0
on_floor = false
coins    = 0
cam_x    = 0

function define_region(id, x, y, w, h)
    ioports.gpu.region = id
    ioports.gpu.minX = x
    ioports.gpu.minY = y
    ioports.gpu.maxX = x + w - 1
    ioports.gpu.maxY = y + h - 1
    ioports.gpu.hotX = x
    ioports.gpu.hotY = y
end

function init()
    ioports.gpu.texture = TILES
    define_region(1,  0, 0, 32, 32)      -- hierba
    define_region(2, 32, 0, 32, 32)      -- tierra
    define_region(3, 64, 0, 32, 32)      -- moneda
    define_region(REGION_PLAYER, 96, 0, 20, 28)
end

-- ¿Es sólido el tile de la columna tx, fila ty?  Los bordes del mapa cuentan
-- como paredes en los lados; por encima y por debajo está abierto (caer es un foso).
function solid(tx, ty)
    local t = tilemap.get(LEVEL, tx, ty)
    if t == nil then
        return tx < 0 or tx >= MAP_W
    end
    return t == 1 or t == 2
end

-- ¿Se solapa con un tile sólido una caja del jugador con la esquina superior izquierda en (x, y)?
function hits_solid(x, y)
    local x0 = x // TILE
    local x1 = (x + PW - 1) // TILE
    local y0 = y // TILE
    local y1 = (y + PH - 1) // TILE
    for ty = y0, y1 do
        for tx = x0, x1 do
            if solid(tx, ty) then return true end
        end
    end
    return false
end

-- Moverse píxel a píxel para que un jugador rápido nunca se salte una pared.
function move_x(dx)
    local step = 1
    if dx < 0 then step = -1 end
    for i = 1, math.abs(dx) do
        if hits_solid(px + step, py) then
            vx = 0
            return
        end
        px = px + step
    end
end

function move_y(dy)
    local step = 1
    if dy < 0 then step = -1 end
    on_floor = false
    for i = 1, math.abs(dy) do
        if hits_solid(px, py + step) then
            if step > 0 then on_floor = true end
            vy = 0
            return
        end
        py = py + step
    end
end

-- Recoge cada tile de moneda que toca la caja del jugador.  El primer tilemap.set()
-- copia todo el mapa de la ROM a la RAM (una vez); después es un simple almacenamiento.
function collect_coins()
    local x0 = px // TILE
    local x1 = (px + PW - 1) // TILE
    local y0 = py // TILE
    local y1 = (py + PH - 1) // TILE
    for ty = y0, y1 do
        for tx = x0, x1 do
            if tilemap.get(LEVEL, tx, ty) == 3 then
                tilemap.set(LEVEL, tx, ty, 0)
                coins = coins + 1
            end
        end
    end
end

function update()
    vx = 0
    if btn(0) then vx = -3 end
    if btn(1) then vx = 3 end
    if btnp(5) and on_floor then vy = -14 end

    vy = vy + 1                       -- gravedad
    if vy > 12 then vy = 12 end

    move_x(vx)
    move_y(vy)
    collect_coins()

    if py > MAP_H * TILE + 64 then    -- ha caído por un foso: empezar de nuevo
        px, py, vy = START_X, START_Y, 0
    end

    -- cámara: centrar en el jugador, limitar al mapa
    cam_x = px + PW // 2 - VIEW_W // 2
    if cam_x < 0 then cam_x = 0 end
    if cam_x > CAM_MAX then cam_x = CAM_MAX end
end

function draw()
    ioports.gpu.clear(100, 170, 255)

    -- Desplazamiento suave: dibuja las 21 columnas que pueden estar en pantalla,
    -- desplazadas a la izquierda según la parte de la posición de la cámara dentro del tile.
    local first = cam_x // TILE
    local shift = cam_x - first * TILE
    for ty = 0, MAP_H - 1 do
        for i = 0, 20 do
            local t = tilemap.get(LEVEL, first + i, ty)
            if t ~= nil and t ~= 0 then
                spr(t, i * TILE - shift, ty * TILE)
            end
        end
    end

    spr(REGION_PLAYER, px - cam_x, py)

    print(8, 8, "COINS")
    print(64, 8, coins)
end

function game_loop()
    update()
    draw()
end
```

</details>

Compílalo desde la carpeta del ejemplo (para que se resuelva la ruta de
`--#tilemap`):

```sh
cd examples/ch14-tilemap-save
python3 make_assets.py            # solo hace falta para regenerar los recursos
v32lua --no-build-scripts -o /tmp/tilemap_walk.asm tilemap_walk.lua
```

Sin `--no-build-scripts`, `v32lua` también escribe un `Make.sh` que
convierte el PNG, ensambla y empaqueta el cartucho; mira el
[capítulo 4](04-build-pipeline.es.md).

Notas sobre el código:

* Las definiciones de regiones se hacen en `init()`. Cada región es un
  rectángulo en la hoja de la textura más un punto de anclaje; aquí el
  punto de anclaje es la esquina superior izquierda, así que
  `spr(id, x, y)` coloca la esquina en `(x, y)`. (Escribir `minX/minY`
  también fija el punto de anclaje, y el ejemplo lo vuelve a escribir
  para ser explícito).
* Los id de tile del mapa *son* los id de región (1 = hierba,
  2 = tierra, 3 = moneda), y por eso el bucle de dibujo puede pasar `t`
  directamente a `spr()`.
* La física del jugador usa solo números enteros (velocidades de 3,
  salto de 14, gravedad de 1), así que las posiciones se mantienen como
  enteros exactos en float32 y las consultas de tiles con `//` siempre
  son correctas.
* Nada en el fotograma reserva memoria: todos los valores son números y
  todas las cadenas son literales (mira el
  [capítulo 13](13-memory-and-arenas.es.md#qué-reserva-memoria-y-qué-no)).
  La única reserva es la copia de 704 palabras la primera vez que se
  recoge una moneda.

## La tarjeta de memoria

### El modelo del hardware

La tarjeta de memoria de Vircon32 es un periférico aparte, no forma
parte de la RAM ni de la ROM. Para la CPU es un bloque de **262.144
palabras** (256k palabras, 1 MB) que aparece en `0x30000000`, y cuyo
contenido **persiste** entre ejecuciones: el emulador vuelve a escribir
la tarjeta en su archivo al final de cada fotograma en el que cambió.
(El formato del archivo está en la
[referencia del hardware](../asmref.es.md#archivo-de-tarjeta-de-memoria)). Hay un puerto
de solo lectura, `MEM_Connected`, que indica si hay una tarjeta
insertada.

Por convención de la biblioteca oficial de Vircon32, las **primeras 20
palabras** de la tarjeta son una *firma* del juego (todo ceros significa
una tarjeta vacía), que sirve para que un programa distinga "mi tarjeta"
de la de otro juego. v32lua mantiene la misma idea con su propia
numeración:

```text
0x30000000  +--------------------------------------+  position -24
            |  title / id: 20 words                |
            |  (memcard.title() reads and writes)  |  position -5
            +--------------------------------------+
            |  reserved, 3 words                   |  positions -4 .. -2
            +--------------------------------------+
            |  auto-append cursor                  |  position -1
0x30000018  +--------------------------------------+  position 0
            |  your data                           |
            |  ...                                 |
0x3003FFFF  +--------------------------------------+  last word
```

Una `position` siempre es relativa al inicio de la **región de datos**
(`0x30000018`), así que tus datos guardados empiezan en la posición 0 y
hay 262.120 palabras de datos. Las posiciones negativas llegan hasta el
bloque del título y el cursor; evítalas salvo que lo hagas a propósito.

Como todo es una palabra, una tarjeta no guarda bytes, texto ni
objetos: guarda palabras de 32 bits. Un número de Lua es un float32, así
que un número se guarda como el patrón de bits de ese float y se lee de
vuelta sin cambios. Una cadena ocupa *una palabra por carácter*.

### La API memcard

```text
memcard.save(value, position)  -> value   raw write of exactly one word
memcard.load(position)         -> value   raw read of exactly one word
memcard[position] = value      same as memcard.save(value, position)
memcard[position]              same as memcard.load(position)

memcard.save(value)            -> value   auto-append at the on-card cursor
memcard.load()                 -> value   same as memcard.load(0)
memcard.load_table(position)   -> table or nil
memcard.title(str_or_table)    -> nil     set the 20-word title/id
memcard.title()                -> table   read the 20-word title/id (1..20)
```

**Las formas con posición explícita son las que hay que usar para las
partidas guardadas.** Ocupan exactamente una palabra, sin etiquetas ni
datos de control, y no cuestan casi nada (una posición constante se
compila a un único almacenamiento). Dos advertencias:

* Una posición calculada en tiempo de ejecución se **limita** al rango
  de la tarjeta en lugar de dar un error, así que un fallo en la
  aritmética de tus índices escribe en la primera o la última palabra de
  la tarjeta en vez de detener el programa. Comprueba tus índices.
* Guarda *números* (y booleanos, y `nil`). `memcard.save(a_string, pos)`
  o `memcard.save(a_table, pos)` con una posición explícita guarda un
  **puntero** en bruto a la RAM, que no tiene sentido tras el siguiente
  arranque. Para eso usa las formas etiquetadas de abajo.

**La forma de añadir al final** (`memcard.save(value)` sin posición)
mantiene un cursor *en la tarjeta* (posición -1, "cuántas palabras se han
añadido hasta ahora"), así que guardados repetidos amplían un registro a
lo largo de muchas sesiones. Tiene en cuenta el tipo:

| Valor | Se escribe | Palabras |
| --- | --- | --- |
| Una cadena | etiqueta `1`, longitud, y luego una palabra por carácter | 2 + longitud |
| Una tabla | etiqueta `2`, número de pares, y luego clave y valor de cada par | 2 + 2 x pares |
| Un número, booleano, `nil` o función | etiqueta `0`, la palabra en bruto | 2 |

`memcard.load()` sin posición **no** sigue ese cursor; lee la posición
0. Para leer un registro tienes que saber dónde empieza cada entrada (el
valor del cursor, `memcard.load(-1)`, te dice dónde iría la
*siguiente*). Para una partida guardada, casi nunca quieres la forma de
añadir al final.

**`memcard.title(...)`** fija o lee el título/id de 20 palabras de la
tarjeta. Una cadena se guarda con un carácter por palabra (truncada o
rellenada con ceros hasta 20), o puedes pasar una tabla de 20 números
para un id que no sea texto. Leerlo devuelve una tabla **nueva** de 20
números, índices 1 a 20 (aquí las tablas de Lua empiezan en 1),
reservada en el montón en cada llamada: léelo una sola vez. Cualquier
otra cosa (un número, `nil`, una tabla que contenga algo que no sea un
número) provoca un pánico en tiempo de ejecución, `RUNTIME ERROR:
memcard.title() MUST BE STRING OR INDEXED TABLE`. Es la etiqueta propia
de la tarjeta y es independiente del `--#title` de tu cartucho.

Los números pasan por float32, así que un entero guardado solo es exacto
hasta 2^24 = 16.777.216. Mantén las puntuaciones y los contadores en ese
rango, o divide un valor mayor en dos palabras.

`memcard.*` solo está disponible en la API nativa. Con `--#api pico8` y
`--#api tic80` es un error de compilación, porque esas capas tienen sus
propias funciones de guardado (`dget`/`dset`, `pmem`) que usan la misma
tarjeta con otra disposición; mezclarlas corrompería la que no
estuvieras usando.

### Sin tarjeta

Que haya una tarjeta insertada es una propiedad del hardware que puede
ser falsa: puede que el jugador no tenga ninguna configurada, o ninguna
conectada al emulador. En v32lua:

```lua
if ioports.mem.connected then
    -- se puede tocar la tarjeta sin riesgo
end
```

`ioports.mem.connected` es un booleano de verdad (true o false), no un
número.

La referencia del hardware dice que la página de la tarjeta de memoria
no es accesible cuando no hay tarjeta insertada. Un acceso a ella es
entonces un error de memoria de la propia consola, que la BIOS notifica
en su propia pantalla de fallo del sistema. v32lua no protege por ti
`memcard.load` y `memcard.save` con una comprobación de presencia. Así
que:

> [!IMPORTANT]
> Comprueba `ioports.mem.connected` antes de **cada** grupo de accesos a
> la tarjeta, incluido `memcard.title()`, y decide qué hace el juego sin
> tarjeta: normalmente, seguir jugando y simplemente no guardar.

Una buena estructura es envolver la tarjeta en dos funciones
(`load_game()` y `save_game()`), que empiecen cada una con la
comprobación, como hace el ejemplo de abajo, para que el resto del juego
nunca mencione la tarjeta.

### Un formato de guardado robusto

Un registro de guardado tiene que sobrevivir a tres cosas: una tarjeta
en blanco, los datos de otro en el mismo sitio, y una versión distinta
de tu propio juego. La defensa habitual es una pequeña cabecera y una
suma de comprobación:

| Posición | Contenido | Propósito |
| --- | --- | --- |
| 0 | `MAGIC` (un número pequeño e improbable) | "esta es una de mis partidas guardadas" |
| 1 | `VERSION` | la versión de la disposición; increméntala cuando cambie la disposición |
| 2... | la carga útil | tus datos |
| la última | suma de comprobación de todo lo anterior | detecta corrupción y escrituras a medias |

Reglas que hacen que funcione:

1. **Valida en orden**: tarjeta presente, número mágico, versión, suma
   de comprobación, y solo entonces usa la carga útil. Cualquier cosa
   que falle es un "no hay partida guardada" y el juego empieza de cero.
   Nunca te fíes de valores de la carga útil que no hayas comprobado.
2. **Escríbelo todo de una vez, la suma de comprobación al final.** El
   emulador guarda la tarjeta al final del fotograma, así que un
   registro escrito dentro de un fotograma se guarda entero o nada. Si
   un guardado se reparte en varios fotogramas, escribe la suma de
   comprobación al final, para que una secuencia a medio terminar falle
   la validación en lugar de parecer válida.
3. **Mantén cada palabra exacta en float32.** Los números hasta 2^24 son
   exactos; la suma de comprobación de abajo se mantiene por debajo de
   65.521, así que su aritmética nunca sale de ese rango.
4. **Reserva espacio.** Deja palabras sin usar, o deja tus registros
   bien separados, para que una versión posterior pueda añadir campos.
   Incrementa `VERSION` cuando lo hagas, y escribe una migración (o
   rechaza el formato antiguo).
5. **No guardes punteros ni objetos del montón.** Guarda los números
   necesarios para reconstruirlos.

```mermaid
flowchart TD
    A["load_game()"] --> B{"¿tarjeta conectada?"}
    B -- no --> N["empezar de cero, sin guardar"]
    B -- sí --> C{"¿palabra 0 = MAGIC?"}
    C -- no --> N2["tarjeta vacía o ajena: empezar de cero"]
    C -- sí --> D{"¿VERSION conocida?"}
    D -- no --> N3["formato antiguo: migrar o empezar de cero"]
    D -- sí --> E{"¿coincide la suma de comprobación?"}
    E -- no --> N4["corrupta: empezar de cero"]
    E -- sí --> OK["usar la carga útil"]
```

El ejemplo
[`save_game.lua`](examples/ch14-tilemap-save/save_game.lua) implementa
esto para un registro de cinco palabras (número mágico, versión, mejor
puntuación, número de partidas, suma de comprobación). Fija el título de
la tarjeta, carga al empezar, incrementa el número de partidas y guarda
cuando pulsas START:

<details>
<summary>save_game.lua</summary>

```lua
--#title "Ch14: a robust save record"

-- Un registro de guardado de cinco palabras al principio de la región de datos:
--
--   posición 0   MAGIC     identifica "una partida guardada de este juego"
--   posición 1   VERSION   versión de la disposición, se incrementa si cambia
--   posición 2   best      mejor puntuación
--   posición 3   plays     número de veces que se ha iniciado el juego
--   posición 4   checksum  de las posiciones 0..3
--
-- Cada valor se mantiene por debajo de 65521 para que la aritmética de la suma
-- de comprobación siga siendo exacta en float32 (mantisa de 24 bits).

MAGIC       = 0x5E3A            -- cualquier número pequeño e improbable
VERSION     = 1
SAVE_BASE   = 0
SAVE_WORDS  = 5
SCORE_MAX   = 60000

best        = 0
plays       = 0
score       = 0
status      = "NO SAVE"

-- suma ponderada por posición de las cuatro primeras palabras, módulo un primo
function save_checksum()
    local s = 0
    for i = 0, SAVE_WORDS - 2 do
        s = (s * 31 + memcard.load(SAVE_BASE + i) % 65521) % 65521
    end
    return s
end

-- devuelve true cuando se encontró un registro válido y se cargó en best/plays
function load_game()
    if not ioports.mem.connected then
        status = "NO CARD"
        return false
    end
    if memcard.load(SAVE_BASE) ~= MAGIC then
        status = "EMPTY CARD"          -- nunca se guardó (o son datos de otro)
        return false
    end
    if memcard.load(SAVE_BASE + 1) ~= VERSION then
        status = "OLD VERSION"         -- aquí iría una migración
        return false
    end
    if memcard.load(SAVE_BASE + 4) ~= save_checksum() then
        status = "CORRUPT"
        return false
    end
    best  = memcard.load(SAVE_BASE + 2)
    plays = memcard.load(SAVE_BASE + 3)
    status = "LOADED"
    return true
end

-- escribe el registro entero en un fotograma; la suma de comprobación va al final
function save_game()
    if not ioports.mem.connected then
        status = "NO CARD"
        return false
    end
    memcard.save(MAGIC,   SAVE_BASE)
    memcard.save(VERSION, SAVE_BASE + 1)
    memcard.save(best,    SAVE_BASE + 2)
    memcard.save(plays,   SAVE_BASE + 3)
    memcard.save(save_checksum(), SAVE_BASE + 4)
    status = "SAVED"
    return true
end

function init()
    if ioports.mem.connected then
        memcard.title("V32LUA SAVE DEMO")  -- la etiqueta propia de la tarjeta
    end
    if load_game() then
        plays = plays + 1
    else
        best, plays = 0, 1
    end
    save_game()
end

function game_loop()
    ioports.gpu.clear("black")

    if btn(5) then score = score + 7 end          -- mantén A para puntuar
    if score > SCORE_MAX then score = SCORE_MAX end
    if btnp(4) then                                -- START: guardar
        if score > best then best = score end
        save_game()
    end

    print(8, 8,  "SAVE STATUS")
    print(130, 8, status)
    print(8, 28, "PLAYS")
    print(130, 28, plays)
    print(8, 44, "BEST")
    print(130, 44, best)
    print(8, 60, "SCORE")
    print(130, 60, score)
    print(8, 90, "HOLD A TO SCORE, START TO SAVE")
end
```

</details>

Puntos que vale la pena observar:

* La suma de comprobación se calcula *a partir de la tarjeta*, no de las
  variables, así que cubre exactamente lo que leerá un `load_game()`
  posterior. `save_game()` escribe primero las cuatro palabras de datos
  y luego calcula y escribe la suma de comprobación.
* `status` solo contiene literales de cadena en ROM. `print` dibuja un
  número o una cadena con la misma llamada, y nada en el fotograma
  reserva memoria.
* `x % 65521` usa el módulo de Lua (siempre no negativo con un módulo
  positivo). El multiplicador mantiene todos los valores intermedios por
  debajo de 2^24 (65.520 x 31 + 65.520 son unos 2,1 millones), así que
  float32 no redondea.
* `memcard.load(...) ~= MAGIC` compara números. En una tarjeta en blanco
  todas las palabras son 0, así que una tarjeta en la que nunca se
  escribió falla la prueba del número mágico y cuenta como "vacía". Un
  número mágico `0x5E3A` es 24.122, holgadamente exacto.
* La escritura ocurre con START (y una vez al arrancar). Un juego real
  guardaría en puntos de control (final de nivel, fin de partida) y
  nunca en cada fotograma.

> [!NOTE]
> El `lib/memcard.lua` incluido (mira el [capítulo 15](15-libraries-and-structure.es.md#los-ports-de-la-biblioteca-estándar))
> ofrece funciones auxiliares al estilo de C (`card_is_connected`,
> `card_read_data`, `card_write_signature`, ...) para código portado de
> la biblioteca de C de Vircon32. Sus funciones de firma usan las
> posiciones de *datos* 0 a 19 en lugar de las palabras del título de la
> tarjeta, así que una tarjeta escrita de esa forma no es compatible byte
> a byte con una versión en C del mismo juego.

### Guardar tablas

`memcard.save(a_table)` (sin posición) escribe un volcado en bruto de
los pares clave/valor vivos de la tabla, y
`memcard.load_table(position)` reconstruye a partir de él una tabla
nueva. `position` es obligatorio, y `load_table` comprueba primero la
palabra de etiqueta: devuelve `nil` en lugar de leer mal algo que no es
un volcado de tabla.

```lua
local scores = { alice = 500, bob = 350, carol = 900 }
memcard.save(scores)                       -- en el cursor de añadido de la tarjeta
local copy = memcard.load_table(0)         -- si fue el primer registro
print(10, 10, copy.alice)                  -- 500
```

Los límites son los mismos que en todo `memcard`: las claves y valores
que son **números, booleanos o nil** sobreviven para siempre; una
cadena, tabla o función usada como clave o valor se guarda como su
puntero en bruto y no significa nada tras un reinicio (*no* se sigue ni
se copia). No hay serialización recursiva. Los pares se escriben en el
orden en que se recorre la tabla, así que no confíes en la posición.
Para un conjunto fijo de campos, el registro con posiciones explícitas
de arriba es más sencillo, más pequeño y más seguro; reserva el volcado
de tablas para tablas numéricas pequeñas.

> [!NOTE]
> La referencia original de la API explica el volcado de tablas diciendo
> que la parte de array de una tabla "aún no está implementada", así que
> todas las tablas viven en la parte hash. Ese texto está desactualizado:
> las tablas sí tienen una parte de array real, y el volcado recorre
> ambas partes (usa el mismo recorrido que `pairs`). El comportamiento
> que ves es el mismo en ambos casos: `load_table` te devuelve las
> mismas claves y valores.

Tanto `load_table` como `memcard.title()` reservan memoria. En modo
arena (mira el
[capítulo 13](13-memory-and-arenas.es.md#el-peligro-de-las-referencias-colgantes)),
una tabla que devuelven es un valor creado dentro de la arena abierta
como cualquier otro.

### Probar los guardados

* **v32sim** acepta un archivo de tarjeta con `-M file`
  (`--memcfile=file`) y escribe en él los cambios al final de cada
  fotograma. Un archivo de tarjeta es la firma de 8 bytes `V32-MEMC`
  seguida de 262.144 palabras en little-endian, 1.048.584 bytes en
  total. **El archivo debe existir**: si falta, v32sim se detiene con
  `Unable to open 'card.memc' for reading` (código de salida 11). Crea
  una tarjeta vacía una vez, por ejemplo
  `python3 -c "open('card.memc','wb').write(b'V32-MEMC'+bytes(262144*4))"`,
  y luego ejecuta `v32sim -r -q --fast --max-frames=400 -M card.memc
  bin/save_game.v32` (con `-B` para la BIOS si tienes una). Ejecútalo dos
  veces con la misma tarjeta para probar la persistencia (la pantalla de
  `save_game.lua` muestra `PLAYS 2` la segunda vez, comprobado); vuelve
  a crear el archivo para probar el caso de tarjeta vacía; edita un byte
  para probar la suma de comprobación.
* Para probar el caso **sin tarjeta**, simplemente ejecuta sin archivo
  de tarjeta o sin tarjeta insertada en el emulador.
* Para el emulador oficial, consulta su propia documentación sobre cómo
  se elige el archivo de tarjeta.

---

← [13. Memoria, arenas y el recolector de basura](13-memory-and-arenas.es.md) · [Índice](README.es.md) · [15. Bibliotecas y estructura del proyecto](15-libraries-and-structure.es.md) →
