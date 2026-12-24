--#title "Ch14: tilemap, camera, collision"
--#texture TILES "assets/tiles.png"
--#tilemap LEVEL "assets/level.csv"

-- A 64 x 11 tilemap, 32 px tiles, pixel-smooth scrolling with a camera,
-- tile collision, and coins picked up with tilemap.set().

TILE     = 32
MAP_W    = LEVEL_WIDTH   -- in tiles: --#tilemap LEVEL provides it (64)
MAP_H    = LEVEL_HEIGHT  -- (11)
VIEW_W   = 640
CAM_MAX  = MAP_W * TILE - VIEW_W      -- the camera never shows past the map

REGION_PLAYER = 4
PW, PH   = 20, 28        -- player hit box in pixels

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
    define_region(1,  0, 0, 32, 32)      -- grass
    define_region(2, 32, 0, 32, 32)      -- dirt
    define_region(3, 64, 0, 32, 32)      -- coin
    define_region(REGION_PLAYER, 96, 0, 20, 28)
end

-- Is the tile at column tx, row ty solid?  The map's edges count as
-- walls on the sides; above and below it is open (falling off is a pit).
function solid(tx, ty)
    local t = tilemap.get(LEVEL, tx, ty)
    if t == nil then
        return tx < 0 or tx >= MAP_W
    end
    return t == 1 or t == 2
end

-- Does a player box with its top-left corner at (x, y) overlap a solid tile?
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

-- Move one pixel at a time so a fast player can never skip over a wall.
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

-- Pick up every coin tile the player box touches.  The first tilemap.set()
-- copies the whole map from ROM to RAM (once); after that it is a store.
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

    vy = vy + 1                       -- gravity
    if vy > 12 then vy = 12 end

    move_x(vx)
    move_y(vy)
    collect_coins()

    if py > MAP_H * TILE + 64 then    -- fell down a pit: start again
        px, py, vy = START_X, START_Y, 0
    end

    -- camera: centre on the player, clamp to the map
    cam_x = px + PW // 2 - VIEW_W // 2
    if cam_x < 0 then cam_x = 0 end
    if cam_x > CAM_MAX then cam_x = CAM_MAX end
end

function draw()
    ioports.gpu.clear(100, 170, 255)

    -- Smooth scrolling: draw the 21 columns that can be on screen, shifted
    -- left by the sub-tile part of the camera position.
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
