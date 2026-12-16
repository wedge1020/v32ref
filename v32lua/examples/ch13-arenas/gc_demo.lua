--#title "Ch13: the garbage collector"
--#gc marksweep

-- Per-frame garbage, as in frame_arena.lua, but with no arena.mark() and
-- arena.release(): the collector finds the dead strings and tables by
-- itself and frees them at the end of some frame.

frames  = 0
trail   = {}            -- live data: reachable from a global, so it is kept
last_kb = 0
runs    = 0             -- collections seen so far

function init()
    for i = 1, 60 do trail[i] = { x = 0, y = 0 } end
end

function game_loop()
    frames = frames + 1
    ioports.gpu.clear("black")

    -- garbage on purpose: a new table every frame replaces an old one ...
    trail[frames % 60 + 1] = { x = frames * 3 % 640, y = 120 + frames % 100 }
    for i = 1, #trail do
        local p = trail[i]
        rectfill(p.x, p.y, p.x + 4, p.y + 4, rgba(255, 200, 80))
    end

    -- ... and every ".." makes a new string
    local kb = collectgarbage("count")           -- heap in use, in KB
    if kb < last_kb then runs = runs + 1 end     -- it shrank: the collector ran
    last_kb = kb
    print(8,  8, "FRAME " .. frames)
    print(8, 28, "HEAP KB " .. math.floor(kb))
    print(8, 48, "COLLECTIONS " .. runs)
end
