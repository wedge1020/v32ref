--#title "Ch14: two layers from a .tmx"
--#texture TILES "assets/layers.png"
--#tilemap SCENERY "assets/level.tmx"            -- the first tile layer
--#tilemap WALLS   "assets/level.tmx" "walls"    -- the layer named walls

PLAYER = 3               -- region of the player (the walls are tile 2)
SIZE   = 24              -- the player is 24 x 24 pixels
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
    define_region(1, 32, 32, 32)          -- region n is tile n: the bush
    define_region(2, 64, 32, 32)          -- the brick
    define_region(PLAYER, 96, SIZE, SIZE)
end

-- Is there a wall under the pixel (x, y)?  Outside the map tilemap.get()
-- gives nil, which is not 0 either, so the outside is solid too.
function wall_at(x, y)
    return tilemap.get(WALLS, x // WALLS_TILE_WIDTH, y // WALLS_TILE_HEIGHT) ~= 0
end

-- can the player's box stand with its top-left corner at (x, y)?
function free(x, y)
    local r, b = x + SIZE - 1, y + SIZE - 1
    return not (wall_at(x, y) or wall_at(r, y) or wall_at(x, b) or wall_at(r, b))
end

function draw_layers()
    tilemap.render(SCENERY, 0, 0, SCENERY_WIDTH, SCENERY_HEIGHT, 0, 0,
                   SCENERY_TILE_WIDTH, SCENERY_TILE_HEIGHT, 0)    -- 0: skip empty
    tilemap.render(WALLS, 0, 0, WALLS_WIDTH, WALLS_HEIGHT, 0, 0,
                   WALLS_TILE_WIDTH, WALLS_TILE_HEIGHT, 0)
end

function game_loop()
    local dx, dy = 0, 0
    if btn(0) then dx = -2 end
    if btn(1) then dx = 2 end
    if btn(2) then dy = -2 end
    if btn(3) then dy = 2 end
    if free(px + dx, py) then px = px + dx end    -- one axis at a time
    if free(px, py + dy) then py = py + dy end

    ioports.gpu.clear(rgba(100, 170, 255))
    draw_layers()
    spr(PLAYER, px, py)
end
