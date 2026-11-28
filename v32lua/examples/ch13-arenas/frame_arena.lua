--#title "Ch13: per-frame arena"
--#gc arena

-- The simplest use of an arena: everything a frame allocates (here, the
-- strings built for the HUD) is released at the end of that frame, so
-- the heap is the same size at the start of every frame.

score  = 0          -- numbers never allocate: safe to keep anywhere
frames = 0
base   = 0          -- heap in use before the first frame

function init()
    ioports.gpu.clear("black")
    base = arena.used()
end

function game_loop()
    local m = arena.mark()          -- open the frame's arena

    frames = frames + 1
    score  = score + 10

    ioports.gpu.clear("black")

    -- each ".." makes a new RAM string, tostring() of a number too
    print(8,  8, "SCORE " .. score)
    print(8, 24, "FRAME " .. frames .. "  TIME " .. tostring(system.frames()))
    print(8, 40, "HEAP IN USE " .. arena.used())     -- grows while the arena is open

    arena.release(m)                -- one step: all those strings are gone

    -- after the release the heap is back where it started the frame
    if arena.used() ~= base then
        print(8, 56, "LEAK")
    end
end
