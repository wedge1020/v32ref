--#title "Graphics tour (chapter 7)"
--#version "1.0"
--#texture SHEET "assets/sheet.png"

-- Region ids on SHEET (see make_assets.py for the layout of the sheet).
local ORB   = 1      -- 1..4  four animation frames, 32 x 32
local SHIP  = 5      -- 5 ship, 6 glow, 7 block, 8 gem, 32 x 32
local GLOW  = 6
local GEM   = 8
local TILE0 = 16     -- 16..23 eight 16 x 16 tiles

-- Define a grid of equally sized regions with consecutive ids, starting at
-- first_id.  (x0, y0) is the top-left corner of the first cell, w x h the
-- cell size.  The hotspot is the cell's own top-left corner plus
-- (hot_dx, hot_dy).  Returns the next free id.
local function grid_regions(first_id, x0, y0, w, h, cols, rows, hot_dx, hot_dy)
    local id = first_id
    for row = 0, rows - 1 do
        for col = 0, cols - 1 do
            local x = x0 + col * w
            local y = y0 + row * h
            ioports.gpu.region = id
            ioports.gpu.minX = x                 -- (this also sets hotX ...)
            ioports.gpu.minY = y
            ioports.gpu.maxX = x + w - 1         -- maxima are inclusive
            ioports.gpu.maxY = y + h - 1
            ioports.gpu.hotX = x + hot_dx        -- ... so set hot AFTER min
            ioports.gpu.hotY = y + hot_dy
            id = id + 1
        end
    end
    return id
end

local ship_x, ship_y = 320, 200
local ship_angle, ship_zoom = 0, 1
local spent = 0                  -- pixels spent last frame

function init()
    ioports.gpu.bgcolor = 0xFF182030
    ioports.gpu.texture = SHEET
    grid_regions(ORB,   0,  0, 32, 32, 4, 1, 16, 16)   -- orbs, centered
    grid_regions(SHIP,  0, 32, 32, 32, 4, 1, 16, 16)   -- ship, glow, block, gem
    grid_regions(TILE0, 0, 64, 16, 16, 8, 1,  0,  0)   -- tiles, top-left hotspot
end

function game_loop()
    local t = system.frames()

    -- controls ---------------------------------------------------------------
    if btn(0) then ship_x = ship_x - 3 end
    if btn(1) then ship_x = ship_x + 3 end
    if btn(2) then ship_y = ship_y - 3 end
    if btn(3) then ship_y = ship_y + 3 end
    if btn(9)  then ship_angle = ship_angle - 3 end     -- L
    if btn(10) then ship_angle = ship_angle + 3 end     -- R
    if btn(5) and ship_zoom < 4   then ship_zoom = ship_zoom + 0.05 end   -- A
    if btn(6) and ship_zoom > 0.5 then ship_zoom = ship_zoom - 0.05 end   -- B
    ship_angle = ship_angle % 360

    -- drawing: painter's algorithm, back to front ----------------------------
    ioports.gpu.clear()                                  -- 0.5 screen of pixels

    -- tiles along the bottom: plain draws, hotspot at the top-left
    for i = 0, 39 do
        spr(TILE0 + i % 8,       i * 16, 344)
        spr(TILE0 + (i + 3) % 8, i * 16, 328)
    end

    -- a bright band, then the same orb frame six ways on top of it
    rectfill(0, 36, 639, 100, rgba(200, 160, 40))
    local f = ORB + (t // 8) % 4                         -- animation frame 1..4
    spr(f,  50, 68)                                      -- plain
    spr(f, 130, 68, 2, 2)                                -- zoom
    spr(f, 210, 68, 1, 1, 0, rgba(255, 90, 90))          -- red tint
    spr(f, 290, 68, 1, 1, 0, rgba(255, 255, 255, 110))   -- 43% opaque
    spr(f, 370, 68, 1, 1, 0, nil, "add")                 -- additive blend
    spr(f, 450, 68, 1, 1, 0, nil, "subtract")            -- subtractive blend

    -- glow under the ship (additive, pulsing alpha), then the ship itself
    local pulse = 128 + 100 * math.sin(t * 0.08)
    spr(GLOW, ship_x, ship_y, 3, 3, 0, rgba(255, 180, 60, pulse), "add")
    spr(SHIP, ship_x, ship_y, ship_zoom, ship_zoom, ship_angle)

    -- the same thing through the raw ports: a gem spinning in radians
    ioports.gpu.region = GEM
    ioports.gpu.x = 560
    ioports.gpu.y = 200
    ioports.gpu.angle = t * 0.05
    ioports.gpu.draw("rotate")

    -- big text: the BIOS font is texture -1, region = character code
    ioports.gpu.texture = -1
    spr(86, 40, 130, 4, 4)                               -- V
    spr(51, 80, 130, 4, 4)                               -- 3
    spr(50, 120, 130, 4, 4)                              -- 2
    ioports.gpu.texture = SHEET                          -- back to our sheet

    -- HUD last, so it covers everything: translucent panel, then text
    rectfill(0, 0, 639, 27, rgba(0, 0, 0, 160))
    ioports.gpu.multiply = rgba(255, 220, 0)             -- tint the text
    print(10, 4, "ANGLE")
    ioports.gpu.multiply = 0xFFFFFFFF                    -- and put it back
    print(80, 4, ship_angle)
    print(200, 4, "PIXELS")
    print(280, 4, spent)

    spent = 2073600 - ioports.gpu.pixels                 -- shown next frame
end
