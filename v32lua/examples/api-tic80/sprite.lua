-- title:  TIC-80 sprite demo
-- script: lua

local x = 116

function TIC()
  if btn(2) then x = x - 1 end
  if btn(3) then x = x + 1 end
  cls(13)
  spr(1, x, 64, 0)            -- tile 1, colour 0 transparent
  spr(1, 30, 30, 0, 2, 1)     -- 2x scale, flipped horizontally
  map(0, 0, 30, 17)
  print("TIC-80 layer", 84, 4)
end

-- <TILES>
-- 001:0000cc000000cc00000cccc000cccccc0cccccccc0cccc0c0c0cc0c00c0000c0
-- </TILES>

-- <MAP>
-- 000:010101010101010101010101010101010101010101010101010101010101
-- </MAP>

-- <PALETTE>
-- 000:1a1c2c5d275db13e53ef7d57ffcd75a7f07038b76425717929366f3b5dc941a6f673eff7f4f4f494b0c2566c86333c57
-- </PALETTE>
