--#title "Lua tour"
--#version "1.0"

-- A tour of the Lua features that behave differently (or need care) on
-- Vircon32.  Everything is printed with the BIOS font; there are no assets.
-- See chapter 5 (05-lua-on-vircon32.md).

-- numbers ----------------------------------------------------------------
local function numbers()
    local a = 7 // 2          --  3  floor division
    local b = -7 // 2         -- -4  rounds toward minus infinity
    local c = -7 % 3          --  2  the result takes the sign of the divisor
    local d = 5 / 0           -- a huge finite number, not an error
    local e = 5 % 0           --  0
    local big = 16777216 + 1  -- 16777216: float32 cannot hold 2^24 + 1
    return a, b, c, d, e, big
end

-- tables -----------------------------------------------------------------
local function tables()
    local list = {10, 20, 30}
    list[#list + 1] = 40              -- append
    local sum = 0
    for i, v in ipairs(list) do sum = sum + v end
    local pos = {x = 3, y = 4}
    local n = 0
    for k, v in pairs(pos) do n = n + 1 end
    return sum, n, #list
end

-- closures and upvalues ---------------------------------------------------
local function counter()
    local n = 0
    return function()
        n = n + 1
        return n
    end
end

-- metatables: a tiny class -------------------------------------------------
Vec = {}
Vec.__index = Vec
function Vec.new(x, y) return setmetatable({x = x, y = y}, Vec) end
function Vec:len2() return self.x * self.x + self.y * self.y end

-- varargs without select() --------------------------------------------------
local function sum_all(...)
    local t = {...}
    local s = 0
    for i = 1, #t do s = s + t[i] end
    return s
end

function main()
    local a, b, c, d, e, big = numbers()
    local s, n, len = tables()
    local next_id = counter()
    next_id()
    next_id()
    local v = Vec.new(3, 4)

    -- Build every line of text ONCE.  Concatenation allocates a new string
    -- each time it runs, and nothing is ever freed (chapter 13), so doing
    -- this inside the frame loop would eat RAM at 60 strings per second.
    local lines = {}
    local function row(text) lines[#lines + 1] = text end
    row("7 // 2 = " .. a .. ", -7 // 2 = " .. b .. ", -7 % 3 = " .. c)
    row("5 / 0 = " .. d)
    row("5 % 0 = " .. e .. ", 2^24 + 1 = " .. big)
    row("sum " .. s .. ", pairs " .. n .. ", # " .. len)
    row("counter " .. next_id() .. ", len2 " .. v:len2())
    row("sum_all " .. sum_all(1, 2, 3, 4))
    row(string.format("%5.2f|%04d|%s|%x", 3.14159, 42, "hi", 255))

    while true do
        ioports.gpu.clear(0, 0, 48)
        for i = 1, #lines do
            print(10, i * 20 - 10, lines[i])   -- drawing a ready string is free
        end
        system.wait()
    end
end
