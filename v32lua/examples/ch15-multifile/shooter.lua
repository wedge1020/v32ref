--#title "Ch15: a multi-file project"
--#texture SPRITES "assets/sprites.png"

-- The entry file only wires things together.  Order matters: a file may
-- use only what an EARLIER include already defined at the top level
-- (functions may call later ones, but a table must exist before it is
-- indexed at load time).
--#include "video.lua"
--#include "src/config.lua"
--#include "src/entity.lua"
--#include "src/world.lua"

function init()
    ioports.gpu.texture = SPRITES
    -- video.lua's helper: four 16x16 regions in a row, ids 1..4
    define_region_matrix(1,   0, 0,  15, 15,  0, 0,  4, 1,  0)
    World.init()
end

function game_loop()
    World.update()
    World.draw()
end
