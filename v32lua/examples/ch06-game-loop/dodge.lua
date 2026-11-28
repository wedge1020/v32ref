--#title "Dodge (chapter 6)"
--#version "1.0"

-- A small game that exists to show the frame model: game_loop() runs once
-- per frame, time is counted in frames, state is a title/play/over state
-- machine, and a Y-button toggles a cycle/pixel meter.
-- No assets: everything is rectfill() and print().

local SW, SH   = 640, 360       -- screen size
local PLAYER_W = 32
local PLAYER_Y = 320
local NBLOCKS  = 12             -- pool size: tables are made once, in init()

local TITLE, PLAY, OVER = 1, 2, 3
local state = TITLE

local px              -- player x (left edge)
local blocks          -- pool of falling blocks
local frame           -- frames spent in PLAY
local spawn_every     -- frames between spawns, shrinks over time
local score, best = 0, 0
local show_meter = false
local cycles_used, pixels_used = 0, 0

function init()
    ioports.gpu.bgcolor = 0xFF201020
    blocks = {}
    for i = 1, NBLOCKS do
        blocks[i] = {active = false, x = 0, y = 0, w = 24, speed = 3}
    end
end

local function start_game()
    px = (SW - PLAYER_W) // 2
    frame = 0
    spawn_every = 40
    score = 0
    for i = 1, NBLOCKS do blocks[i].active = false end
    -- The RNG starts from the same value on every boot.  Seed it from the
    -- frame counter: it depends on how long the player sat on the title.
    math.randomseed(system.frames())
    state = PLAY
end

local function spawn()
    for i = 1, NBLOCKS do
        local b = blocks[i]
        if not b.active then
            b.active = true
            b.w = math.random(16, 48)
            b.x = math.random(0, SW - b.w)
            b.y = -20
            b.speed = 2 + math.random() * 3 + frame / 1200
            return
        end
    end
end

local function update_title()
    if btnp(4) or btnp(5) then start_game() end
end

local function update_play()
    -- movement: pixels per frame (there is no delta time)
    if btn(0) then px = px - 5 end
    if btn(1) then px = px + 5 end
    if px < 0 then px = 0 end
    if px > SW - PLAYER_W then px = SW - PLAYER_W end

    frame = frame + 1
    if frame % spawn_every == 0 then
        spawn()
        if spawn_every > 12 and frame % 300 == 0 then
            spawn_every = spawn_every - 4        -- ramp up every 5 seconds
        end
    end

    for i = 1, NBLOCKS do
        local b = blocks[i]
        if b.active then
            b.y = b.y + b.speed
            if b.y > SH then
                b.active = false
            elseif b.y + 20 > PLAYER_Y and b.y < PLAYER_Y + 16
                   and b.x < px + PLAYER_W and b.x + b.w > px then
                state = OVER
                score = frame // 60                  -- whole seconds survived
                if score > best then best = score end
            end
        end
    end
end

local function update_over()
    if btnp(4) or btnp(5) then state = TITLE end
end

local function draw_play()
    for i = 1, NBLOCKS do
        local b = blocks[i]
        if b.active then
            rectfill(b.x, b.y, b.x + b.w, b.y + 20, rgba(230, 90, 60))
        end
    end
    rectfill(px, PLAYER_Y, px + PLAYER_W, PLAYER_Y + 16, rgba(90, 220, 140))
end

function game_loop()
    ioports.gpu.clear()                              -- uses bgcolor

    if state == TITLE then
        update_title()
        print(250, 120, "D O D G E")
        print(190, 170, "Left/Right to move, Start to play")
        print(250, 220, "BEST")
        print(310, 220, best)
    elseif state == PLAY then
        update_play()
        draw_play()
        print(10, 10, "TIME")
        print(60, 10, frame // 60)
    else
        update_over()
        draw_play()
        print(240, 140, "GAME OVER")
        print(240, 170, "SURVIVED")
        print(330, 170, score)
        print(190, 220, "Start to return to the title")
    end

    -- Y toggles the performance meter.  It shows LAST frame's numbers,
    -- measured at the very end of game_loop().
    if btnp(8) then show_meter = not show_meter end
    if show_meter then
        print(10, 330, "CYC")
        print(60, 330, cycles_used)
        print(220, 330, "PIX")
        print(270, 330, pixels_used)
    end
    cycles_used = system.cycles()
    pixels_used = 2073600 - ioports.gpu.pixels
end
