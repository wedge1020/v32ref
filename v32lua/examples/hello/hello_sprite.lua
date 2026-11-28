--#title "Hello Sprite"
--#version "1.0"
--#texture ship "assets/ship.png"

-- Texture 0 is ship.png. A region is a rectangle of a texture; here
-- region 0 is the whole 32x32 image.
local x, y = 304.0, 164.0

function init()
    ioports.gpu.texture = ship
    ioports.gpu.region  = 0
    ioports.gpu.minX    = 0
    ioports.gpu.minY    = 0
    ioports.gpu.maxX    = 31
    ioports.gpu.maxY    = 31
    -- minX/minY also set the hotspot to (0, 0): spr() positions the
    -- region by its top-left corner.
end

function game_loop()
    if btn(0) then x = x - 3 end
    if btn(1) then x = x + 3 end
    if btn(2) then y = y - 3 end
    if btn(3) then y = y + 3 end

    ioports.gpu.clear(0, 0, 48)
    spr(0, x, y)
    print(8, 8, "Hello, sprite")
end
