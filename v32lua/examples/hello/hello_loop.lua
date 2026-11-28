--#title "Hello Loop"
--#version "1.0"

-- The same idea with game_loop(): the compiler adds the loop and the
-- WAIT. init() runs once before the first frame.
local x, y
local SPEED = 3

function init()
    x = 312
    y = 172
end

function game_loop()
    if btn(0) then x = x - SPEED end    -- 0 = left
    if btn(1) then x = x + SPEED end    -- 1 = right
    if btn(2) then y = y - SPEED end    -- 2 = up
    if btn(3) then y = y + SPEED end    -- 3 = down

    ioports.gpu.clear(0, 0, 48)         -- dark blue, from components
    rectfill(x, y, x + 15, y + 15, rgba(255, 200, 0))
    print(8, 8, "Use the D-pad.")
    print(8, 24, system.frames)         -- a number prints without any string building
end
