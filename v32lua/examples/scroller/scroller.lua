--#title "Scroller"
--#version "1.0"
--#gc arena
--#texture SPRITES  "assets/sprites.png"
--#texture BACKDROP "assets/backdrop.png"
--#tilemap TERRAIN  "assets/level.csv"
--#sound MUSIC "assets/music.wav"
--#sound SND_SHOOT "assets/shoot.wav"
--#sound SND_BOOM  "assets/boom.wav"
--#sound SND_HURT  "assets/hurt.wav"
--#sound SND_CLEAR "assets/clear.wav"

-- A small horizontal shooter for Vircon32, written with v32lua.
-- D-pad moves the ship, A fires (hold for autofire), START begins.
-- Hold L to see the heap use (arena.used()) on screen.
--
-- Compile with --gc arena (the hint above does it).  While developing,
-- add --gc-check on the command line to catch arena mistakes.

------------------------------------------------------------------------
-- Constants
------------------------------------------------------------------------
SCREEN_W = 640
SCREEN_H = 360

-- terrain tile map: 9 rows x 100 columns of 40 x 40 pixel tiles
TILE     = 40
MAP_ROWS = 9
MAP_COLS = 100
VIEW_COLS = 16                    -- 640 / 40 columns fit on screen
LEVEL_LEN = (MAP_COLS - VIEW_COLS - 1) * TILE   -- camera x at the end

NUM_LEVELS = 2

-- GPU regions in the SPRITES texture (see SPRITE_REGIONS below)
REG_GRASS  = 1                    -- 1..3 are the terrain tiles; the tile
REG_SHIP   = 4                    -- ids in level.csv are these numbers
REG_DRONE  = 7
REG_TANK   = 9
REG_BULLET = 11
-- GPU regions in the BACKDROP texture
REG_FAR    = 1
REG_MID    = 2

-- region tables: groups of five numbers  id, x, y, width, height
SPRITE_REGIONS = {
     1,   0,   0, 40, 40,         -- grass-topped ground
     2,  40,   0, 40, 40,         -- dirt
     3,  80,   0, 40, 40,         -- rock (ceiling)
     4,   0,  40, 40, 24,         -- ship, 3 frames
     5,  40,  40, 40, 24,
     6,  80,  40, 40, 24,
     7,   0,  64, 28, 28,         -- drone, 2 frames
     8,  28,  64, 28, 28,
     9,   0,  96, 40, 32,         -- tank, 2 frames
    10,  40,  96, 40, 32,
    11,  60,  64, 12,  4,         -- bullet
}
BACKDROP_REGIONS = {
     1,   0,   0, 640, 360,       -- far layer: stars
     2,   0, 360, 640, 120,       -- near layer: mountains
}

SHIP_SPEED   = 4
SHIP_W       = 36                 -- hit box (a little smaller than the art)
SHIP_H       = 16
FIRE_DELAY   = 8                  -- frames between shots
BULLET_SPEED = 12
START_LIVES  = 3
INVULN_TIME  = 120

-- pool sizes
MAX_BULLETS = 8
MAX_ENEMIES = 10

-- enemy kinds, as indexes into these arrays
KIND_DRONE = 1
KIND_TANK  = 2
E_W   = { 28, 40 }
E_H   = { 28, 32 }
E_HP  = { 1, 3 }
E_PTS = { 100, 300 }
E_REG = { REG_DRONE, REG_TANK }

-- level phases and results
PHASE_PLAY  = 0
PHASE_CLEAR = 1
PHASE_DEAD  = 2
RUNNING = 0
CLEARED = 1
FAILED  = 2

------------------------------------------------------------------------
-- Game state: all of it is allocated here, once
------------------------------------------------------------------------
tick     = 0                      -- frames since the level started
camera_x = 0                      -- world x of the left edge of the screen
scroll   = 2                      -- camera speed, pixels per frame
phase    = PHASE_PLAY
phase_t  = 0
spawn_i  = 1                      -- next unspawned entry of the level table
spawn_n  = 0                      -- how many numbers the level table holds

score  = 0
lives  = START_LIVES
ship_x = 60                       -- the ship lives in SCREEN coordinates
ship_y = 168
fire_cd = 0
invuln  = 0

-- (the arrays are filled with starting values in init(), below)
-- bullet pool: parallel arrays, a slot is free when b_on[i] is false
b_on = {}
b_x  = {}                         -- bullets live in WORLD coordinates
b_y  = {}
-- enemy pool
e_on    = {}
e_x     = {}                      -- WORLD coordinates
e_y     = {}
e_y0    = {}                      -- the height an enemy hovers around
e_kind  = {}
e_hp    = {}
e_age   = {}
e_flash = {}                      -- frames left of the "I was hit" tint

------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------
function print_centered(y, text)
    print((SCREEN_W - #text * 10) / 2, y, text)   -- BIOS font: 10 px wide
end

function overlap(ax, ay, aw, ah, bx, by, bw, bh)
    return ax < bx + bw and bx < ax + aw
       and ay < by + bh and by < ay + ah
end

-- Define GPU regions of the currently selected texture from a list of
-- groups of five numbers: id, x, y, width, height.
function define_regions(list)
    for i = 1, #list, 5 do
        ioports.gpu.region = list[i]
        ioports.gpu.minX = list[i + 1]
        ioports.gpu.minY = list[i + 2]
        ioports.gpu.maxX = list[i + 1] + list[i + 3] - 1
        ioports.gpu.maxY = list[i + 2] + list[i + 4] - 1
        ioports.gpu.hotX = list[i + 1]         -- hotspot = top-left corner
        ioports.gpu.hotY = list[i + 2]
    end
end

-- Is the terrain solid at world position (wx, wy)?
function solid(wx, wy)
    local t = tilemap.get(TERRAIN, math.floor(wx / TILE), math.floor(wy / TILE))
    return t ~= nil and t ~= 0
end

-- First free slot of a pool, or 0 when it is full
function free_slot(on, count)
    for i = 1, count do
        if not on[i] then return i end
    end
    return 0
end

------------------------------------------------------------------------
-- Level data.  This is the part that lives in the per-level arena.
------------------------------------------------------------------------
function add_spawn(lv, x, y, kind)
    local n = #lv
    lv[n + 1] = x
    lv[n + 2] = y
    lv[n + 3] = kind
end

-- A level is a flat table of triples  x, y, kind  sorted by x: "when the
-- camera reaches x - 640 (the enemy is just off the right edge), create
-- an enemy of this kind at height y".
function build_level(n)
    local lv = {}
    local x = 500
    local count = 0
    while x < LEVEL_LEN - 100 do
        count = count + 1
        x = x + math.random(160, 260) - 30 * n
        if count % 5 == 0 then
            add_spawn(lv, x, math.random(60, 200), KIND_TANK)
        elseif count % 3 == 0 then
            -- a line of four drones
            local y = math.random(50, 220)
            for k = 0, 3 do
                add_spawn(lv, x + k * 50, y, KIND_DRONE)
            end
            x = x + 150
        else
            add_spawn(lv, x, math.random(50, 220), KIND_DRONE)
        end
    end
    return lv
end

------------------------------------------------------------------------
-- Pools: bullets and enemies
------------------------------------------------------------------------
function fire_bullet()
    local i = free_slot(b_on, MAX_BULLETS)
    if i == 0 then return end                  -- pool is full: no shot
    b_on[i] = true
    b_x[i]  = camera_x + ship_x + 36
    b_y[i]  = ship_y + 10
    sfx.play(SND_SHOOT)
end

function spawn_enemy(x, y, kind)
    local i = free_slot(e_on, MAX_ENEMIES)
    if i == 0 then return end                  -- pool is full: skip it
    e_on[i]    = true
    e_x[i]     = x
    e_y[i]     = y
    e_y0[i]    = y
    e_kind[i]  = kind
    e_hp[i]    = E_HP[kind]
    e_age[i]   = 0
    e_flash[i] = 0
end

function spawn_from_level(level)
    while spawn_i <= spawn_n and level[spawn_i] <= camera_x + SCREEN_W + 40 do
        spawn_enemy(level[spawn_i], level[spawn_i + 1], level[spawn_i + 2])
        spawn_i = spawn_i + 3
    end
end

function update_bullets()
    for i = 1, MAX_BULLETS do
        if b_on[i] then
            b_x[i] = b_x[i] + BULLET_SPEED
            if b_x[i] - camera_x > SCREEN_W or solid(b_x[i] + 12, b_y[i]) then
                b_on[i] = false
            end
        end
    end
end

function update_enemies()
    for i = 1, MAX_ENEMIES do
        if e_on[i] then
            e_age[i] = e_age[i] + 1
            if e_flash[i] > 0 then e_flash[i] = e_flash[i] - 1 end
            if e_kind[i] == KIND_DRONE then
                e_x[i] = e_x[i] - 1.5
                e_y[i] = e_y0[i] + math.sin(e_age[i] * 0.06) * 40
            else
                e_x[i] = e_x[i] - 0.5
            end
            if e_x[i] + E_W[e_kind[i]] < camera_x - 20 then
                e_on[i] = false                -- left the screen for good
            end
        end
    end
end

function kill_enemy(i)
    e_on[i] = false
    score = score + E_PTS[e_kind[i]]
    sfx.play(SND_BOOM)
end

function collide_bullets_with_enemies()
    for b = 1, MAX_BULLETS do
        if b_on[b] then
            for i = 1, MAX_ENEMIES do
                if e_on[i] and overlap(b_x[b], b_y[b], 12, 4,
                                       e_x[i], e_y[i],
                                       E_W[e_kind[i]], E_H[e_kind[i]]) then
                    b_on[b] = false
                    e_hp[i] = e_hp[i] - 1
                    e_flash[i] = 6
                    if e_hp[i] <= 0 then kill_enemy(i) end
                    break                      -- this bullet is used up
                end
            end
        end
    end
end

------------------------------------------------------------------------
-- The ship
------------------------------------------------------------------------
function hurt_ship()
    if invuln > 0 then return end
    lives = lives - 1
    invuln = INVULN_TIME
    sfx.play(SND_HURT)
    ship_x = 60
    ship_y = 168
end

function update_ship()
    if btn(0, 0) then ship_x = ship_x - SHIP_SPEED end
    if btn(1, 0) then ship_x = ship_x + SHIP_SPEED end
    if btn(2, 0) then ship_y = ship_y - SHIP_SPEED end
    if btn(3, 0) then ship_y = ship_y + SHIP_SPEED end
    ship_x = math.max(0, math.min(SCREEN_W - 40, ship_x))
    ship_y = math.max(0, math.min(SCREEN_H - 24, ship_y))

    if fire_cd > 0 then fire_cd = fire_cd - 1 end
    if btn(5, 0) and fire_cd == 0 then
        fire_bullet()
        fire_cd = FIRE_DELAY
    end
    if invuln > 0 then invuln = invuln - 1 end

    -- hit box, in world coordinates
    local hx = camera_x + ship_x + 2
    local hy = ship_y + 4
    if solid(hx, hy) or solid(hx + SHIP_W, hy)
       or solid(hx, hy + SHIP_H) or solid(hx + SHIP_W, hy + SHIP_H) then
        hurt_ship()
    end
    for i = 1, MAX_ENEMIES do
        if e_on[i] and overlap(hx, hy, SHIP_W, SHIP_H,
                               e_x[i], e_y[i],
                               E_W[e_kind[i]], E_H[e_kind[i]]) then
            hurt_ship()
        end
    end
end

------------------------------------------------------------------------
-- Drawing
------------------------------------------------------------------------
-- One parallax layer: the region is as wide as the screen, so it is drawn
-- twice, side by side, shifted left by (camera * factor) modulo its width.
function draw_layer(region, y, cam, factor)
    local o = math.floor(cam * factor) % SCREEN_W
    spr(region, -o, y)
    spr(region, SCREEN_W - o, y)
end

function draw_background(cam)
    ioports.gpu.texture = BACKDROP
    draw_layer(REG_FAR, 0, cam, 0.25)          -- far: slow
    draw_layer(REG_MID, 240, cam, 0.5)         -- near: faster
    ioports.gpu.texture = SPRITES
end

function draw_terrain()
    -- whole tiles, plus one extra column: the pixel remainder of the
    -- camera shifts the whole block to the left
    local col = math.floor(camera_x / TILE)
    local off = camera_x % TILE
    tilemap.render(TERRAIN, col, 0, VIEW_COLS + 1, MAP_ROWS,
                   -off, 0, TILE, TILE, 0)
end

function draw_entities()
    for i = 1, MAX_ENEMIES do
        if e_on[i] then
            local k = e_kind[i]
            local frame = math.floor((tick + i * 3) / 8) % 2
            if e_flash[i] > 0 then
                spr(E_REG[k] + frame, e_x[i] - camera_x, e_y[i],
                    nil, nil, nil, 0xFF8080FF)     -- tinted red
            else
                spr(E_REG[k] + frame, e_x[i] - camera_x, e_y[i])
            end
        end
    end
    for i = 1, MAX_BULLETS do
        if b_on[i] then spr(REG_BULLET, b_x[i] - camera_x, b_y[i]) end
    end
    -- blink while invulnerable
    if invuln == 0 or math.floor(invuln / 4) % 2 == 0 then
        spr(REG_SHIP + math.floor(tick / 4) % 3, ship_x, ship_y)
    end
end

function draw_hud()
    ioports.gpu.multiply = 0xFFFFFFFF          -- undo the tint, for the text
    print(8, 4, "SCORE " .. score)             -- a new string every frame!
    for i = 1, lives do
        spr(REG_SHIP, SCREEN_W - 8 - i * 24, 8, 0.5, 0.5)
    end
    -- progress bar along the top
    rectfill(0, 0, SCREEN_W * camera_x / LEVEL_LEN, 2, 0xFF60C0FF)
    if btn(9, 0) then
        print(8, 28, "HEAP " .. arena.used() .. " WORDS")
    end
end

------------------------------------------------------------------------
-- One frame of a level
------------------------------------------------------------------------
function step_level(level, banner)
    tick = tick + 1

    if phase == PHASE_PLAY then
        camera_x = camera_x + scroll
        spawn_from_level(level)
        update_ship()
        update_bullets()
        update_enemies()
        collide_bullets_with_enemies()
        if lives <= 0 then
            phase = PHASE_DEAD
            phase_t = 0
            music.stop(0)
        elseif camera_x >= LEVEL_LEN then
            phase = PHASE_CLEAR
            phase_t = 0
            sfx.play(SND_CLEAR)
        end
    else
        phase_t = phase_t + 1
    end

    ioports.gpu.clear(0xFF000000)
    draw_background(camera_x)
    draw_terrain()
    draw_entities()
    draw_hud()

    if tick < 90 then print_centered(150, banner) end
    if phase == PHASE_CLEAR then print_centered(150, "LEVEL CLEAR") end
    if phase == PHASE_DEAD then print_centered(150, "GAME OVER") end

    if phase ~= PHASE_PLAY and phase_t >= 120 then
        if phase == PHASE_CLEAR then return CLEARED end
        return FAILED
    end
    return RUNNING
end

------------------------------------------------------------------------
-- Level and game flow
------------------------------------------------------------------------
function reset_level(n)
    tick = 0
    camera_x = 0
    scroll = n + 1
    phase = PHASE_PLAY
    phase_t = 0
    spawn_i = 1
    ship_x = 60
    ship_y = 168
    invuln = 0
    fire_cd = 0
    for i = 1, MAX_BULLETS do b_on[i] = false end
    for i = 1, MAX_ENEMIES do e_on[i] = false end
end

-- Runs one level to its end.  Everything this function allocates (the
-- level table, the banner text) is freed by the caller's arena.release.
function run_level(n)
    reset_level(n)
    local level  = build_level(n)
    spawn_n = #level
    local banner = "LEVEL " .. n
    local result = RUNNING
    while result == RUNNING do
        local fm = arena.mark()                -- a second, per-frame arena
        result = step_level(level, banner)
        arena.release(fm)                      -- frees the HUD strings
        system.wait()
    end
    return result
end

function title_screen()
    local cam = 0
    while not btnp(4, 0) do
        cam = cam + 1
        ioports.gpu.clear(0xFF000000)
        draw_background(cam)
        print_centered(110, "S C R O L L E R")
        print_centered(190, "PRESS START")
        system.wait()
    end
    math.randomseed(system.frames())
end

function play_game()
    score = 0
    lives = START_LIVES
    music.play(MUSIC, 0, true)                 -- channel 0, looping
    for n = 1, NUM_LEVELS do
        local m = arena.mark()                 -- level starts: open an arena
        local result = run_level(n)
        arena.release(m)                       -- level ends: free it all
        if result == FAILED then
            music.stop(0)
            return
        end
    end
    music.stop(0)
end

-- Runs once, before main(): define the regions and allocate the pools.
-- Everything made here lives for the whole run, outside any arena.
function init()
    ioports.gpu.texture = SPRITES
    define_regions(SPRITE_REGIONS)
    ioports.gpu.texture = BACKDROP
    define_regions(BACKDROP_REGIONS)
    ioports.gpu.texture = SPRITES

    for i = 1, MAX_BULLETS do
        b_on[i] = false
        b_x[i]  = 0
        b_y[i]  = 0
    end
    for i = 1, MAX_ENEMIES do
        e_on[i]    = false
        e_x[i]     = 0
        e_y[i]     = 0
        e_y0[i]    = 0
        e_kind[i]  = 1
        e_hp[i]    = 0
        e_age[i]   = 0
        e_flash[i] = 0
    end
end

function main()
    while true do
        title_screen()
        play_game()
        system.wait()              -- one idle frame between games
    end
end
