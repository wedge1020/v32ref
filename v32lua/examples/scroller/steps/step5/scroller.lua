--#title "Starfall"
--#version "1.0"
--#texture SHEET    "../../assets/sheet.png"
--#texture BACKDROP "../../assets/backdrop.png"
--#tilemap TERRAIN1 "../../assets/terrain1.csv"
--#tilemap TERRAIN2 "../../assets/terrain2.csv"
--#include "../../assets/layout.lua"

-- Starfall, step 5 of the tutorial in ../../../../12-tutorial-scroller.md.
-- The rules and numbers of the finished game are in ../../../../../starfall.md.

------------------------------------------------------------------------
-- Constants
------------------------------------------------------------------------
SCREEN_W = 640

-- the maps: 9 rows x 100 columns of 40 x 40 pixel tiles
TILE     = 40
MAP_ROWS = 9
MAP_COLS = 100
MAP_W    = MAP_COLS * TILE        -- 4000 pixels
END_X    = MAP_W - SCREEN_W       -- the camera stops here: 3360

-- how many of each thing can exist at once
SHOT_COUNT  = 24

------------------------------------------------------------------------
-- State.  Numbers and booleans only, so none of it can point into an arena
------------------------------------------------------------------------
camera   = 0                      -- world x of the left edge of the screen
scroll   = 1.5                    -- camera speed
level_no = 1
lives    = 3

-- the ship: one of it, so plain variables.  Its x and y are WORLD coordinates
ship_x     = 100
ship_y     = 180
ship_alive = true
ship_cool  = 0                    -- frames until it may fire again
ship_prot  = 0                    -- frames of protection left
ship_anim  = 0                    -- engine flame animation, 0..11

-- the pad, read once per frame by read_pad()
pad_dx      = 0
pad_dy      = 0
pad_fire    = false
pad_a_press = false
pad_start   = false

-- the pools: arrays of records, allocated once in init()
shots  = {}

------------------------------------------------------------------------
-- Setup (runs once, before main): regions and pools.  Everything made
-- here lives for the whole run, outside any arena.
------------------------------------------------------------------------
-- Define GPU regions of the selected texture from a list of groups of
-- seven numbers: id, x, y, width, height, hotspot x, hotspot y.
function define_regions(list)
    for i = 1, #list, 7 do
        local x = list[i + 1]
        local y = list[i + 2]
        ioports.gpu.region = list[i]
        ioports.gpu.minX = x
        ioports.gpu.minY = y
        ioports.gpu.maxX = x + list[i + 3] - 1
        ioports.gpu.maxY = y + list[i + 4] - 1
        ioports.gpu.hotX = x + list[i + 5]      -- a point of the texture
        ioports.gpu.hotY = y + list[i + 6]
    end
end

function make_pools()
    for i = 1, SHOT_COUNT do
        shots[i] = { on = false, x = 0, y = 0 }
    end
end

function init()
    ioports.gpu.texture = SHEET
    define_regions(SHEET_REGIONS)
    ioports.gpu.texture = BACKDROP
    define_regions(BACKDROP_REGIONS)
    make_pools()
    spawn_ship()
end

------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------
-- The first free record of a pool, or nil when it is full.
function acquire(pool)
    for i = 1, #pool do
        local e = pool[i]
        if not e.on then return e end
    end
    return nil
end

-- Is something centered at world x, "half" pixels wide on each side, on
-- the screen?
function sees(x, half)
    return x + half > camera and x - half < camera + SCREEN_W
end

-- The pad, once per frame: what is held, and what went down this frame.
function read_pad()
    pad_dx = 0
    pad_dy = 0
    if btn(1, 0) then pad_dx = pad_dx + 1 end
    if btn(0, 0) then pad_dx = pad_dx - 1 end
    if btn(3, 0) then pad_dy = pad_dy + 1 end
    if btn(2, 0) then pad_dy = pad_dy - 1 end
    pad_fire    = btn(5, 0)
    pad_a_press = btnp(5, 0)
    pad_start   = btnp(4, 0)
end

------------------------------------------------------------------------
-- The terrain: two tile maps, found by name at compile time
------------------------------------------------------------------------
-- The tile at a column and row of the current level's map: a region
-- number (1 grass, 2 dirt, 3 rock), 0 for empty, nil outside the map.
function tile_at(col, row)
    if level_no == 1 then
        return tilemap.get(TERRAIN1, col, row)
    end
    return tilemap.get(TERRAIN2, col, row)
end

-- Is the world point (x, y) inside a solid tile?
function solid(x, y)
    local t = tile_at(math.floor(x / TILE), math.floor(y / TILE))
    return t ~= nil and t ~= 0
end

------------------------------------------------------------------------
-- Spawning
------------------------------------------------------------------------
function fire_shot(x, y)
    local s = acquire(shots)
    if s == nil then return end                -- no free slot: no shot
    s.on = true
    s.x = x
    s.y = y
end

------------------------------------------------------------------------
-- The ship
------------------------------------------------------------------------
-- Put the ship at its start position, protected for two seconds.
function spawn_ship()
    ship_x = camera + 100
    ship_y = 180
    ship_alive = true
    ship_cool = 0
    ship_prot = 120
end

function update_ship()
    -- the ship rides the camera, and moves on top of it
    ship_x = ship_x + scroll + pad_dx * 3
    ship_y = ship_y + pad_dy * 3
    ship_x = math.max(camera + 24, math.min(camera + SCREEN_W - 24, ship_x))
    ship_y = math.max(20, math.min(340, ship_y))

    ship_anim = ship_anim + 1
    if ship_anim >= 12 then ship_anim = 0 end

    if ship_cool > 0 then ship_cool = ship_cool - 1 end
    if pad_fire and ship_cool == 0 then
        fire_shot(ship_x + 24, ship_y)
        ship_cool = 7
    end
    if ship_prot > 0 then ship_prot = ship_prot - 1 end
end

-- Is any of five points around the ship inside the ground?
function ship_in_terrain()
    return solid(ship_x + 18, ship_y)
        or solid(ship_x - 18, ship_y - 8)
        or solid(ship_x - 18, ship_y + 8)
        or solid(ship_x, ship_y + 11)
        or solid(ship_x, ship_y - 11)
end

function ship_hit()
    if not ship_alive or ship_prot > 0 then return end
    lives = lives - 1
    if lives <= 0 then
        ship_alive = false
        return
    end
    spawn_ship()                               -- back to the start, protected
end

------------------------------------------------------------------------
-- Updating the things that move
------------------------------------------------------------------------
function update_shots()
    for i = 1, SHOT_COUNT do
        local s = shots[i]
        if s.on then
            s.x = s.x + 7 + scroll             -- faster than the camera
            if s.x > camera + SCREEN_W + 20 or solid(s.x, s.y) then
                s.on = false
            end
        end
    end
end

function collide()
    if ship_alive and ship_in_terrain() then ship_hit() end
end

------------------------------------------------------------------------
-- One frame of a level (the update half)
------------------------------------------------------------------------
function update_level()
    if camera < END_X then
        camera = camera + scroll
    else
        camera = END_X
    end
    if ship_alive then update_ship() end
    update_shots()
    collide()
end

------------------------------------------------------------------------
-- Drawing
------------------------------------------------------------------------
-- One parallax layer: 640 pixels wide, so it is drawn at -offset and,
-- when that leaves a gap on the right, a second time after the first.
function draw_layer(region, top, cam, factor)
    local offset = math.floor(cam * factor) % SCREEN_W
    spr(region, -offset, top)
    if offset > 0 then spr(region, SCREEN_W - offset, top) end
end

function draw_backdrop(cam)
    ioports.gpu.texture = BACKDROP
    draw_layer(REG_STARS, 0, cam, 0.1)
    draw_layer(REG_MOUNTAINS, 220, cam, 0.35)
end

-- Only the columns on screen: 17 of them when the camera is part-way
-- through a tile, fewer at the end of the map (see the chapter).
function draw_ground()
    ioports.gpu.texture = SHEET
    local cam = math.floor(camera)
    local first = cam // TILE
    local count = math.min(17, MAP_COLS - first)
    if level_no == 1 then
        tilemap.render(TERRAIN1, first, 0, count, MAP_ROWS,
                       -(cam % TILE), 0, TILE, TILE, 0)
    else
        tilemap.render(TERRAIN2, first, 0, count, MAP_ROWS,
                       -(cam % TILE), 0, TILE, TILE, 0)
    end
end

function draw_shots()
    for i = 1, SHOT_COUNT do
        local s = shots[i]
        if s.on and sees(s.x, 10) then spr(REG_SHOT, s.x - camera, s.y) end
    end
end

function draw_ship()
    if not ship_alive then return end
    -- while protected it blinks: shown for 4 frames, hidden for 4
    if ship_prot == 0 or (ship_prot // 4) % 2 == 0 then
        spr(REG_SHIP + ship_anim // 4, ship_x - camera, ship_y)
    end
end

-- The layers back to front, then the things, then the HUD.
function draw_level()
    draw_backdrop(camera)
    draw_ground()
    draw_shots()
    draw_ship()
end

------------------------------------------------------------------------
-- The frame
------------------------------------------------------------------------
function game_loop()
    read_pad()
    update_level()
    ioports.gpu.clear(0xFF000000)
    draw_level()
end
