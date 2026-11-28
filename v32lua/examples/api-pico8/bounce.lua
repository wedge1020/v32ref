--#api "pico8"
--#title "PICO-8 style bounce"
-- No .p8 cart here, so there is no sprite sheet: everything is drawn with
-- the shape primitives.  Compile with:  v32lua bounce.lua

balls = {}
score = 0

function _init()
  for i = 1, 6 do
    add(balls, {x = 20 + i * 14, y = 20, dx = 0.5 + i * 0.2, dy = 0, c = 8 + i % 7})
  end
end

function _update()
  if (btnp(4)) sfx(0)                 -- O (A on Vircon32): a beep
  if (btn(0)) score -= 1              -- left
  if (btn(1)) score += 1              -- right
  for b in all(balls) do
    b.dy += 0.15                      -- gravity
    b.x += b.dx
    b.y += b.dy
    if (b.y > 120) b.y = 120 b.dy = -b.dy * 0.9
    if (b.x < 4 or b.x > 123) b.dx = -b.dx
  end
end

function _draw()
  cls(1)
  rectfill(0, 124, 127, 127, 5)
  for b in all(balls) do
    circfill(b.x, b.y, 3, b.c)
  end
  print("score "..score, 2, 2, 7)
  ?"d-pad left/right", 2, 10
end
