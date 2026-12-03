--#title "Starfall"
--#version "1.0"
--#texture SHEET    "../../assets/sheet.png"
--#texture BACKDROP "../../assets/backdrop.png"
--#include "../../assets/layout.lua"

-- Starfall, step 1 of the tutorial in ../../../../12-tutorial-scroller.md.
-- The rules and numbers of the finished game are in ../../../../../starfall.md.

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
-- The frame
------------------------------------------------------------------------
function game_loop()
    ioports.gpu.clear(0xFF000000)
    ioports.gpu.texture = BACKDROP
    spr(REG_STARS, 0, 0)
    spr(REG_MOUNTAINS, 0, 220)
    ioports.gpu.texture = SHEET
    spr(REG_SHIP, 100, 150)
    spr(REG_DRONE, 400, 120)
    spr(REG_TANK, 480, 200)
    spr(REG_SHOT, 200, 160)
end
