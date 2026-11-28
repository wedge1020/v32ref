--#title "Ch16: --skip-fn and --hook-fn"
--#skip-fn expensive_effect
--#hook-fn draw_hud=my_hud_hook

hud_calls = 0

function expensive_effect(t)         -- compiled with an EMPTY body (returns nil)
    for i = 1, 100000 do t = t + i end
    return t
end

function my_hud_hook(label)          -- runs first, with draw_hud's arguments
    hud_calls = hud_calls + 1
    return label == "HIDE"           -- true: skip draw_hud's own body
end

function draw_hud(label)
    print(8, 8, label)
end

function game_loop()
    ioports.gpu.clear("black")
    local r = expensive_effect(1)    -- returns nil: the loop above never runs
    draw_hud("SCORE")
    draw_hud("HIDE")                 -- the hook returns true: nothing drawn
    print(8, 24, hud_calls)
end
