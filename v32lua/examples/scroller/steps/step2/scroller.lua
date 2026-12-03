--#title "Starfall"
--#version "1.0"
--#texture SHEET    "../../assets/sheet.png"
--#texture BACKDROP "../../assets/backdrop.png"
--#include "../../assets/layout.lua"

-- Starfall, step 2 of the tutorial in ../../../../12-tutorial-scroller.md.
-- The rules and numbers of the finished game are in ../../../../../starfall.md.

------------------------------------------------------------------------
-- Constants
------------------------------------------------------------------------
SCREEN_W = 640

------------------------------------------------------------------------
-- State.  Numbers and booleans only, so none of it can point into an arena
------------------------------------------------------------------------
camera   = 0                      -- world x of the left edge of the screen
scroll   = 1.5                    -- camera speed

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
-- One frame of a level (the update half)
------------------------------------------------------------------------
function update_level()
    camera = camera + scroll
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

-- The layers back to front, then the things, then the HUD.
function draw_level()
    draw_backdrop(camera)
end

------------------------------------------------------------------------
-- The frame
------------------------------------------------------------------------
function game_loop()
    update_level()
    ioports.gpu.clear(0xFF000000)
    draw_level()
end
