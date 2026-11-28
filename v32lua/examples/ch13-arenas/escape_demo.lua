--#title "Ch13: --gc-check demo"
--#gc arena

-- Build with  --gc-check  to see the panic screen at the marked line.
-- Without it the bug is silent until the freed words are reused.

last_message = ""         -- a global that outlives every frame's arena
good_copy    = 0

function init()
    ioports.gpu.clear("black")
end

function game_loop()
    local m = arena.mark()
    ioports.gpu.clear("black")

    local msg = "FRAME " .. system.frames()   -- a RAM string, made in the arena

    last_message = msg                        -- BUG: a global now points at it
    good_copy = system.frames()               -- GOOD: keep the number instead

    print(8, 8, msg)
    arena.release(m)

    print(8, 24, last_message)                -- reads freed memory
end
