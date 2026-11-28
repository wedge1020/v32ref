--#title "Ch13: object pool, no allocation per frame"

-- Default heap mode (--gc none): nothing is ever freed, so the game
-- allocates everything it needs ONCE, in init(), and reuses it.

MAX_BULLETS = 32
bullets  = {}         -- the pool: MAX_BULLETS tables made once, in init()
n_active = 0
score    = 0
cool     = 0

function init()
    for i = 1, MAX_BULLETS do
        bullets[i] = { x = 0, y = 0, dy = 0, on = false }
    end
    ioports.gpu.clear("black")
end

-- take a free slot; no table is created
function spawn(x, y)
    for i = 1, MAX_BULLETS do
        local b = bullets[i]
        if not b.on then
            b.x, b.y, b.dy, b.on = x, y, -4, true
            n_active = n_active + 1
            return
        end
    end                       -- pool full: the shot is simply dropped
end

function game_loop()
    ioports.gpu.clear("black")

    if cool > 0 then cool = cool - 1 end
    if btn(5) and cool == 0 then
        spawn(320, 340)
        cool = 6
    end

    for i = 1, MAX_BULLETS do
        local b = bullets[i]
        if b.on then
            b.y = b.y + b.dy
            if b.y < 0 then
                b.on = false              -- "free" it: just clear the flag
                n_active = n_active - 1
                score = score + 1
            else
                rectfill(b.x, b.y, b.x + 3, b.y + 8, rgba(255, 255, 0))
            end
        end
    end

    -- Two print() calls instead of "SCORE " .. score: print() draws a
    -- number through a shared buffer, while ".." builds a new string
    -- that would stay on the heap forever.
    print(8, 8, "SCORE")
    print(72, 8, score)
    print(8, 24, "BULLETS")
    print(72, 24, n_active)
end
