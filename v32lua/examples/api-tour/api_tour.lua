-- api_tour.lua: one small program that touches most of the native API.
-- Assets come from make_assets.py (python3 make_assets.py).
--#title "Native API tour"
--#version "1.0"
--#texture SHEET "assets/sheet.png"
--#sound BLIP "assets/blip.wav"
--#sound LOOP "assets/loop.wav"
--#tilemap LEVEL "assets/level.csv"

local x     = 320
local y     = 180
local angle = 0

-- Regions are not made by the compiler: define each one with port writes.
local function region(id, x0, y0, x1, y1)
    ioports.gpu.region = id
    ioports.gpu.minX = x0       -- also sets hotX/hotY to the same value
    ioports.gpu.minY = y0
    ioports.gpu.maxX = x1
    ioports.gpu.maxY = y1
end

function init()
    ioports.gpu.texture = SHEET
    region(0, 0, 0, 15, 15)     -- ship
    region(1, 16, 0, 31, 15)    -- wall tile
    region(2, 32, 0, 47, 15)    -- floor tile
    music.play(LOOP, 0, true, 0.4)
end

function game_loop()
    ioports.gpu.clear(16, 16, 48)

    -- 20 x 12 cells, 32 px apart; each 16 x 16 region is drawn at its
    -- native size, flush with the top-left of its cell
    tilemap.render(LEVEL, 0, 0, 20, 12, 0, 0, 32, 32, 0)

    if btn(0) then x = x - 2 end            -- Left
    if btn(1) then x = x + 2 end            -- Right
    if btn(2) then y = y - 2 end            -- Up
    if btn(3) then y = y + 2 end            -- Down
    if btn(9)  then angle = angle - 3 end   -- L
    if btn(10) then angle = angle + 3 end   -- R
    if btnp(5) then sfx.play(BLIP) end      -- A

    spr(0, x, y, 2, 2, angle)               -- zoomed + rotated
    rectfill(8, 8, 8 + 100, 8 + 20, rgba(0, 0, 0, 160))
    print(12, 12, "x=" .. x .. " y=" .. y)

    if btnp(4) and ioports.mem.connected then   -- Start
        memcard.save(x, 0)
    end
end
