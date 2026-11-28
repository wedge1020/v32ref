-- title:  TIC-80 style bounce
-- author: v32lua docs
-- script: lua
--#api "tic80"
-- No sprite or sound sections in this file, so the sprite sheet is empty
-- and sfx() uses the placeholder tone bank.  Compile: v32lua bounce.lua

local x, y = 120, 68
local best = 0

function BOOT()
  best = pmem(0)                       -- saved on the memory card
end

function TIC()
  if btn(2) then x = x - 1 end         -- left  (0 up, 1 down, 2 left, 3 right)
  if btn(3) then x = x + 1 end
  if btn(0) then y = y - 1 end
  if btn(1) then y = y + 1 end
  if btnp(4, 30, 6) then sfx(0) end    -- A, with autorepeat

  local t = time() // 1000             -- time() is in milliseconds
  if t > best then best = t pmem(0, best) end

  cls(0)
  rect(0, 128, 240, 8, 5)
  rectb(1, 1, 238, 134, 12)
  circ(x, y, 6, 9)
  circb(x, y, 8, 10)
  line(x, y, 120, 68, 2)
  print("t=" .. t .. " best=" .. best, 4, 4, 15)
end
