--#title "Ch16: integer mode"
--#int

-- With --#int (or v32lua --int) a number is a 32-bit integer.  A float
-- exists only where the program asks for one: here, two locals.

frames = 0                      -- a global: always an integer in this mode
seven, two, three = -7, 2, 3
word = 0xDEADBEEF               -- all 32 bits are kept

function main()
    local x    = 100.0          -- a float local keeps its fraction
    local step = 1.5

    while true do
        frames = frames + 1
        x = x + step
        if x > 500 or x < 100 then step = -step end

        ioports.gpu.clear("black")
        rectfill(x, 200, x + 15, 215, rgba(255, 200, 0))

        print(8,   8, "-7 / 2")          -- / truncates toward zero, as in C
        print(120, 8, seven / two)
        print(8,   28, "-7 // 2")        -- // floors
        print(120, 28, seven // two)
        print(8,   48, "-7 % 3")         -- % floors too
        print(120, 48, seven % three)
        print(8,   68, "LOW BITS")       -- 0xBEEF; float mode gives 48896
        print(120, 68, word & 0xFFFF)
        print(8,   88, "X")              -- printed with its fraction
        print(120, 88, x)
        print(8,   108, "FRAME")
        print(120, 108, frames)
        system.wait()
    end
end
