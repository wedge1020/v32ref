--#title "HUD"
-- v32sim chapter 16: a score line, built anew every frame
score = 0
best  = { name = "ACE", points = 120 }

function game_loop()
    score = score + 1
    local text = "SCORE " .. score
    ioports.gpu.clear("black")
    print(8, 8, text)
    print(8, 32, "BEST " .. best.name)
end
