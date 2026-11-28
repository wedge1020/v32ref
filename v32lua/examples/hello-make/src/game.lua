--#title "Hello Make"
--#version "1.0"
--#texture ship "assets/ship.png"
--#sound   beep "sounds/beep.wav"

-- A project laid out as src/ (sources and assets), obj/ (intermediate
-- files) and bin/ (cartridges). Press A to beep.
local x, y = 304.0, 164.0

function init()
    ioports.gpu.texture = ship
    ioports.gpu.region  = 0
    ioports.gpu.minX    = 0
    ioports.gpu.minY    = 0
    ioports.gpu.maxX    = 31
    ioports.gpu.maxY    = 31
end

function game_loop()
    if btn(0) then x = x - 3 end
    if btn(1) then x = x + 3 end
    if btn(2) then y = y - 3 end
    if btn(3) then y = y + 3 end
    if btnp(5) then sfx.play(beep) end      -- 5 = the A button

    ioports.gpu.clear(0, 0, 48)
    spr(0, x, y)
    print(8, 8, "A: beep")
end
