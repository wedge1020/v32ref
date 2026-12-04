--#title "HUD (arena)"
--#gc arena
-- v32sim chapter 16: hud.lua with the frame's work inside an arena, so the
-- strings it builds are freed at the end of every frame
score = 0
best  = { name = "ACE", points = 120 }

function game_loop()
    local m = arena.mark()
    score = score + 1
    local text = "SCORE " .. score
    ioports.gpu.clear("black")
    print(8, 8, text)
    print(8, 32, "BEST " .. best.name)
    arena.release(m)
end
