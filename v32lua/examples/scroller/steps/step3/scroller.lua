--#title "Starfall"
--#version "1.0"
--#texture SHEET    "../../assets/sheet.png"
--#texture BACKDROP "../../assets/backdrop.png"
--#tilemap TERRAIN1 "../../assets/terrain1.csv"
--#tilemap TERRAIN2 "../../assets/terrain2.csv"
--#include "../../assets/layout.lua"

-- Starfall, step 3 of the tutorial in ../../../../12-tutorial-scroller.md.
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

------------------------------------------------------------------------
-- State.  Numbers and booleans only, so none of it can point into an arena
------------------------------------------------------------------------
camera   = 0                      -- world x of the left edge of the screen
scroll   = 1.5                    -- camera speed
level_no = 1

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

function init()
    ioports.gpu.texture = SHEET
    define_regions(SHEET_REGIONS)
    ioports.gpu.texture = BACKDROP
    define_regions(BACKDROP_REGIONS)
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
-- One frame of a level (the update half)
------------------------------------------------------------------------
function update_level()
    if camera < END_X then
        camera = camera + scroll
    else
        camera = END_X
    end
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

-- The layers back to front, then the things, then the HUD.
function draw_level()
    draw_backdrop(camera)
    draw_ground()
end

------------------------------------------------------------------------
-- The frame
------------------------------------------------------------------------
function game_loop()
    update_level()
    ioports.gpu.clear(0xFF000000)
    draw_level()
end
