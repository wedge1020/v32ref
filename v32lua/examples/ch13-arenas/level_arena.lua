--#title "Ch13: level + frame arenas"
--#gc arena

-- Two nested arenas.  play_level() opens the LEVEL arena: the enemy
-- table and every enemy in it live there.  Inside it each frame opens a
-- FRAME arena for the strings it builds.  Nothing made in either arena
-- is stored in a global: the enemy list is a local of play_level(), and
-- only plain numbers leave the function.

kills = 0                -- a number: safe to keep in a global

function play_level(n)
    local level_mark = arena.mark()

    local enemies = {}
    for i = 1, 8 + n * 4 do
        enemies[i] = { x = i * 20, y = 40 + (i % 5) * 30, alive = true }
    end
    local left = #enemies

    while left > 0 do
        local frame_mark = arena.mark()
        ioports.gpu.clear("black")

        for i = 1, #enemies do
            local e = enemies[i]
            if e.alive then
                e.x = e.x + 1
                if e.x > 600 then e.x = 0 end
                rectfill(e.x, e.y, e.x + 8, e.y + 8, rgba(255, 80, 80))
            end
        end

        if btnp(5) then                      -- A: remove one enemy
            enemies[left].alive = false
            left = left - 1
            kills = kills + 1
        end

        print(8,  8, "LEVEL " .. n .. "  LEFT " .. left)
        print(8, 24, "KILLS " .. kills .. "  HEAP " .. arena.used())

        arena.release(frame_mark)            -- the frame's strings
        system.wait()
    end

    arena.release(level_mark)                -- the whole level
    return n + 1                             -- a number
end

function main()
    local level = 1
    while true do
        -- title screen
        while not btnp(5) do
            ioports.gpu.clear("black")
            print(8, 8, "PRESS A TO PLAY LEVEL")
            system.wait()
        end
        level = play_level(level)
    end
end
