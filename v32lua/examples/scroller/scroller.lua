--#title "Starfall"
--#version "1.0"
--#gc arena
--#texture SHEET    "assets/sheet.png"
--#texture BACKDROP "assets/backdrop.png"
--#tilemap TERRAIN1 "assets/terrain1.csv"
--#tilemap TERRAIN2 "assets/terrain2.csv"
--#sound THEME     "assets/theme.wav"
--#sound SHOOT_FX  "assets/shoot.wav"
--#sound BOOM_FX   "assets/boom.wav"
--#sound HURT_FX   "assets/hurt.wav"
--#sound CLEAR_FX  "assets/clear.wav"
--#include "assets/layout.lua"

-- Starfall: a side-scrolling shooter for Vircon32, written with v32lua.
-- D-pad flies the ship, A fires (hold it), START begins and pauses.
--
-- It is the same game as the C++, C and assembly scrollers of this
-- repository: the rules and numbers are in ../../../starfall.md.
--
-- Compile with --gc arena (the hint above does it).  While developing,
-- add --gc-check on the command line to catch arena mistakes.

------------------------------------------------------------------------
-- Constants
------------------------------------------------------------------------
SCREEN_W = 640
SCREEN_H = 360

-- the maps: 9 rows x 100 columns of 40 x 40 pixel tiles
TILE     = 40
MAP_ROWS = 9
MAP_COLS = 100
MAP_W    = MAP_COLS * TILE        -- 4000 pixels
END_X    = MAP_W - SCREEN_W       -- the camera stops here: 3360

-- how many of each thing can exist at once
SHOT_COUNT  = 24
DRONE_COUNT = 12
TANK_COUNT  = 6
ESHOT_COUNT = 12
BLAST_COUNT = 12

KIND_DRONE = 1
KIND_TANK  = 2

-- the screens, and the phases of a level
STATE_TITLE = 1
STATE_PLAY  = 2
STATE_END   = 3

PHASE_PLAYING = 1
PHASE_CLEARED = 2
PHASE_LOST    = 3

-- the camera speed of each level, in pixels per frame
LEVEL_SCROLL = { 1.5, 2.0 }

------------------------------------------------------------------------
-- State.  Numbers and booleans only, so none of it can point into an arena
------------------------------------------------------------------------
frame    = 0                      -- frames since the program started
camera   = 0                      -- world x of the left edge of the screen
scroll   = 1.5                    -- camera speed
level_no = 1
phase    = PHASE_PLAYING
timer    = 0                      -- frames until a cleared or lost level ends
next_wave = 1                     -- the next wave of the level to launch
score    = 0
lives    = 3
won      = false                  -- how the game ended

-- the ship: one of it, so plain variables.  Its x and y are WORLD coordinates
ship_x     = 100
ship_y     = 180
ship_alive = true
ship_cool  = 0                    -- frames until it may fire again
ship_prot  = 0                    -- frames of protection left
ship_anim  = 0                    -- engine flame animation, 0..11

-- the pad, read once per frame by read_pad()
pad_dx      = 0
pad_dy      = 0
pad_fire    = false
pad_a_press = false
pad_start   = false

-- the pools: arrays of records, allocated once in init()
shots  = {}
drones = {}
tanks  = {}
eshots = {}
blasts = {}

------------------------------------------------------------------------
-- Setup (runs once, before main): regions and pools.  Everything made
-- here lives for the whole run, outside any arena.
------------------------------------------------------------------------
-- Define GPU regions of the selected texture from a list of groups of
-- seven numbers: id, x, y, width, height, hotspot x, hotspot y.
function define_regions(list)
    for i = 1, #list, 7 do
        local x = list[i + 1]
        local y = list[i + 2]
        ioports.gpu.region = list[i]
        ioports.gpu.minX = x
        ioports.gpu.minY = y
        ioports.gpu.maxX = x + list[i + 3] - 1
        ioports.gpu.maxY = y + list[i + 4] - 1
        ioports.gpu.hotX = x + list[i + 5]      -- a point of the texture
        ioports.gpu.hotY = y + list[i + 6]
    end
end

function make_pools()
    for i = 1, SHOT_COUNT do
        shots[i] = { on = false, x = 0, y = 0 }
    end
    for i = 1, DRONE_COUNT do
        drones[i] = { on = false, x = 0, y = 0, base_y = 0, phase = 0,
                      hp = 0, flash = 0, anim = 0 }
    end
    for i = 1, TANK_COUNT do
        tanks[i] = { on = false, x = 0, y = 0, hp = 0, flash = 0,
                     anim = 0, reload = 0 }
    end
    for i = 1, ESHOT_COUNT do
        eshots[i] = { on = false, x = 0, y = 0, vx = 0, vy = 0 }
    end
    for i = 1, BLAST_COUNT do
        blasts[i] = { on = false, x = 0, y = 0, t = 0 }
    end
end

function init()
    ioports.gpu.texture = SHEET
    define_regions(SHEET_REGIONS)
    ioports.gpu.texture = BACKDROP
    define_regions(BACKDROP_REGIONS)
    make_pools()
end

------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------
-- The first free record of a pool, or nil when it is full.
function acquire(pool)
    for i = 1, #pool do
        local e = pool[i]
        if not e.on then return e end
    end
    return nil
end

function clear_pool(pool)
    for i = 1, #pool do
        local e = pool[i]
        e.on = false
        if e.anim ~= nil then e.anim = 0 end
    end
end

-- Do two boxes, given by center and half sizes, overlap?
function touches(ax, ay, aw, ah, bx, by, bw, bh)
    return math.abs(ax - bx) < aw + bw and math.abs(ay - by) < ah + bh
end

-- Is something centered at world x, "half" pixels wide on each side, on
-- the screen?
function sees(x, half)
    return x + half > camera and x - half < camera + SCREEN_W
end

-- The pad, once per frame: what is held, and what went down this frame.
function read_pad()
    pad_dx = 0
    pad_dy = 0
    if btn(1, 0) then pad_dx = pad_dx + 1 end
    if btn(0, 0) then pad_dx = pad_dx - 1 end
    if btn(3, 0) then pad_dy = pad_dy + 1 end
    if btn(2, 0) then pad_dy = pad_dy - 1 end
    pad_fire    = btn(5, 0)
    pad_a_press = btnp(5, 0)
    pad_start   = btnp(4, 0)
end

-- The end of every frame of every screen.
function end_frame()
    frame = frame + 1
    system.wait()
end

------------------------------------------------------------------------
-- The terrain: two tile maps, found by name at compile time
------------------------------------------------------------------------
-- The tile at a column and row of the current level's map: a region
-- number (1 grass, 2 dirt, 3 rock), 0 for empty, nil outside the map.
function tile_at(col, row)
    if level_no == 1 then
        return tilemap.get(TERRAIN1, col, row)
    end
    return tilemap.get(TERRAIN2, col, row)
end

-- Is the world point (x, y) inside a solid tile?
function solid(x, y)
    local t = tile_at(math.floor(x / TILE), math.floor(y / TILE))
    return t ~= nil and t ~= 0
end

-- The y of the top of the ground in a column: the first grass tile from
-- the top, or the bottom of the map when the column has no grass.
function ground_top(col)
    for row = 0, MAP_ROWS - 1 do
        if tile_at(col, row) == REG_GRASS then
            return row * TILE
        end
    end
    return MAP_ROWS * TILE
end

------------------------------------------------------------------------
-- Level data
------------------------------------------------------------------------
-- A wave: "when the right edge of the screen (plus 60) reaches x, launch
-- count enemies of this kind, the first at x and the others gap pixels
-- further right, at height y".  A tank ignores y: it stands on the ground.
function wave(x, kind, count, y, gap)
    return { x = x, kind = kind, count = count, y = y, gap = gap }
end

-- The waves of level 1, sorted by x.  The table and every record in it
-- are made when this function is called.
function level1_waves()
    return {
        wave( 700, KIND_DRONE, 4, 150,  50),
        wave(1000, KIND_DRONE, 3, 120,  60),
        wave(1150, KIND_TANK,  1,   0,   0),
        wave(1400, KIND_DRONE, 5, 180,  45),
        wave(1700, KIND_TANK,  1,   0,   0),
        wave(1800, KIND_DRONE, 4, 130,  55),
        wave(2050, KIND_DRONE, 4, 200,  55),
        wave(2250, KIND_TANK,  2,   0, 140),
        wave(2600, KIND_DRONE, 6, 150,  40),
        wave(2900, KIND_TANK,  1,   0,   0),
        wave(3050, KIND_DRONE, 5, 120,  45),
        wave(3200, KIND_DRONE, 5, 200,  45),
        wave(3400, KIND_TANK,  2,   0, 160),
    }
end

-- The waves of level 2.
function level2_waves()
    return {
        wave( 700, KIND_DRONE, 5, 140,  40),
        wave( 900, KIND_TANK,  2,   0, 120),
        wave(1100, KIND_DRONE, 6, 190,  35),
        wave(1350, KIND_DRONE, 6, 120,  35),
        wave(1500, KIND_TANK,  2,   0, 100),
        wave(1800, KIND_DRONE, 7, 160,  35),
        wave(2000, KIND_TANK,  3,   0, 100),
        wave(2300, KIND_DRONE, 6, 130,  40),
        wave(2300, KIND_DRONE, 6, 200,  40),
        wave(2700, KIND_TANK,  3,   0, 110),
        wave(2900, KIND_DRONE, 8, 160,  30),
        wave(3150, KIND_DRONE, 6, 120,  35),
        wave(3300, KIND_DRONE, 6, 210,  35),
        wave(3450, KIND_TANK,  3,   0, 120),
    }
end

-- Level n's waves, built now: they belong to whatever arena is open.
function build_waves(n)
    if n == 1 then return level1_waves() end
    return level2_waves()
end

------------------------------------------------------------------------
-- Spawning
------------------------------------------------------------------------
function fire_shot(x, y)
    local s = acquire(shots)
    if s == nil then return end                -- no free slot: no shot
    s.on = true
    s.x = x
    s.y = y
end

-- A shot of a tank, flying from (x, y) with velocity (vx, vy).
function enemy_fire(x, y, vx, vy)
    local s = acquire(eshots)
    if s == nil then return end
    s.on = true
    s.x = x
    s.y = y
    s.vx = vx
    s.vy = vy
end

function explode(x, y)
    local b = acquire(blasts)
    if b ~= nil then
        b.on = true
        b.x = x
        b.y = y
        b.t = 0
    end
    sfx.play(BOOM_FX, nil, 0.6)
end

function spawn_drone(x, y)
    local d = acquire(drones)
    if d == nil then return false end
    d.on = true
    d.x = x
    d.y = y
    d.base_y = y
    d.phase = x * 0.02                         -- neighbours are out of step
    d.hp = 2
    d.flash = 0
    return true
end

function spawn_tank(x)
    local t = acquire(tanks)
    if t == nil then return false end
    t.on = true
    t.x = x
    t.y = 0                                    -- the first update sets it
    t.hp = 5
    t.flash = 0
    t.reload = 60
    return true
end

-- Launch the enemies of a wave.  When a pool is full the rest is skipped.
function launch(w)
    for i = 0, w.count - 1 do
        local x = w.x + i * w.gap
        if w.kind == KIND_TANK then
            if not spawn_tank(x) then return end
        else
            if not spawn_drone(x, w.y) then return end
        end
    end
end

-- Launch every wave that is due: several can be, in one frame.
function spawn_waves(waves)
    while next_wave <= #waves
          and camera + SCREEN_W + 60 >= waves[next_wave].x do
        launch(waves[next_wave])
        next_wave = next_wave + 1
    end
end

------------------------------------------------------------------------
-- The ship
------------------------------------------------------------------------
-- Put the ship at its start position, protected for two seconds.
function spawn_ship()
    ship_x = camera + 100
    ship_y = 180
    ship_alive = true
    ship_cool = 0
    ship_prot = 120
end

function update_ship()
    -- the ship rides the camera, and moves on top of it
    ship_x = ship_x + scroll + pad_dx * 3
    ship_y = ship_y + pad_dy * 3
    ship_x = math.max(camera + 24, math.min(camera + SCREEN_W - 24, ship_x))
    ship_y = math.max(20, math.min(340, ship_y))

    ship_anim = ship_anim + 1
    if ship_anim >= 12 then ship_anim = 0 end

    if ship_cool > 0 then ship_cool = ship_cool - 1 end
    if pad_fire and ship_cool == 0 then
        fire_shot(ship_x + 24, ship_y)
        ship_cool = 7
        sfx.play(SHOOT_FX, nil, 0.35)
    end
    if ship_prot > 0 then ship_prot = ship_prot - 1 end
end

-- Is any of five points around the ship inside the ground?
function ship_in_terrain()
    return solid(ship_x + 18, ship_y)
        or solid(ship_x - 18, ship_y - 8)
        or solid(ship_x - 18, ship_y + 8)
        or solid(ship_x, ship_y + 11)
        or solid(ship_x, ship_y - 11)
end

function ship_hit()
    if not ship_alive or ship_prot > 0 then return end
    explode(ship_x, ship_y)
    sfx.play(HURT_FX, nil, 0.8)
    lives = lives - 1
    if lives <= 0 then
        ship_alive = false
        phase = PHASE_LOST
        timer = 150
        return
    end
    spawn_ship()                               -- back to the start, protected
end

------------------------------------------------------------------------
-- Updating the things that move
------------------------------------------------------------------------
function update_shots()
    for i = 1, SHOT_COUNT do
        local s = shots[i]
        if s.on then
            s.x = s.x + 7 + scroll             -- faster than the camera
            if s.x > camera + SCREEN_W + 20 or solid(s.x, s.y) then
                s.on = false
            end
        end
    end
end

function update_drones()
    for i = 1, DRONE_COUNT do
        local d = drones[i]
        if d.on then
            if d.flash > 0 then d.flash = d.flash - 1 end
            d.phase = d.phase + 0.07
            d.x = d.x - 1.2
            d.y = d.base_y + 32 * math.sin(d.phase)
            d.anim = d.anim + 1
            if d.anim >= 24 then d.anim = 0 end
            if d.x < camera - 40 then d.on = false end
        end
    end
end

function update_tanks()
    for i = 1, TANK_COUNT do
        local t = tanks[i]
        if t.on then
            if t.flash > 0 then t.flash = t.flash - 1 end
            t.x = t.x - 0.4
            -- the y of a tank comes from the map, every frame
            t.y = ground_top(math.floor(t.x / TILE)) - 15
            t.anim = t.anim + 1
            if t.anim >= 20 then t.anim = 0 end
            if t.reload > 0 then t.reload = t.reload - 1 end
            if t.reload == 0 and ship_alive and t.x - ship_x > 100
               and t.x > camera and t.x < camera + SCREEN_W then
                -- aim: a vector to the ship, made 2.5 pixels long
                local dx = ship_x - t.x
                local dy = ship_y - t.y
                local len = math.sqrt(dx * dx + dy * dy)
                enemy_fire(t.x, t.y - 14, dx / len * 2.5, dy / len * 2.5)
                t.reload = 100
            end
            if t.x < camera - 60 then t.on = false end
        end
    end
end

function update_eshots()
    for i = 1, ESHOT_COUNT do
        local s = eshots[i]
        if s.on then
            s.x = s.x + s.vx
            s.y = s.y + s.vy
            if not sees(s.x, 8) or s.y < 0 or s.y > SCREEN_H
               or solid(s.x, s.y) then
                s.on = false
            end
        end
    end
end

function update_blasts()
    for i = 1, BLAST_COUNT do
        local b = blasts[i]
        if b.on then
            b.t = b.t + 1
            if b.t >= 20 then b.on = false end
        end
    end
end

------------------------------------------------------------------------
-- Collisions
------------------------------------------------------------------------
-- An enemy takes damage; at 0 hit points it dies and scores.
function hit_enemy(e, damage, points)
    e.hp = e.hp - damage
    e.flash = 4
    if e.hp <= 0 then
        e.on = false
        explode(e.x, e.y)
        score = score + points
    end
end

-- Every shot against every enemy of a pool (half sizes hw, hh).  A shot
-- hits at most one enemy, and is used up.
function shots_versus(pool, hw, hh, points)
    for i = 1, SHOT_COUNT do
        local s = shots[i]
        if s.on then
            for j = 1, #pool do
                local e = pool[j]
                if e.on and touches(s.x, s.y, 6, 2, e.x, e.y, hw, hh) then
                    hit_enemy(e, 1, points)
                    s.on = false
                    break
                end
            end
        end
    end
end

-- The ship against the enemies of a pool: the first one it touches takes
-- 5 damage (so it dies) and the ship is hit.
function ship_versus(pool, hw, hh, points)
    for j = 1, #pool do
        local e = pool[j]
        if e.on and touches(ship_x, ship_y, 18, 9, e.x, e.y, hw, hh) then
            hit_enemy(e, 5, points)
            ship_hit()
            return
        end
    end
end

function ship_versus_eshots()
    for j = 1, ESHOT_COUNT do
        local s = eshots[j]
        if s.on and touches(ship_x, ship_y, 18, 9, s.x, s.y, 4, 4) then
            s.on = false
            ship_hit()
            return
        end
    end
end

function collide()
    if ship_alive and ship_in_terrain() then ship_hit() end
    shots_versus(drones, 13, 12, 100)
    shots_versus(tanks, 19, 15, 250)
    if ship_alive then
        ship_versus(drones, 13, 12, 100)
        ship_versus(tanks, 19, 15, 250)
        ship_versus_eshots()
    end
end

------------------------------------------------------------------------
-- One frame of a level (the update half)
------------------------------------------------------------------------
-- Moves everything one frame.  The level's waves come in as a parameter.
function update_level(waves)
    if phase ~= PHASE_PLAYING and timer > 0 then timer = timer - 1 end
    if camera < END_X then
        camera = camera + scroll
    else
        camera = END_X
        if phase == PHASE_PLAYING then         -- the end of the map: cleared
            phase = PHASE_CLEARED
            timer = 180
            sfx.play(CLEAR_FX, nil, 0.7)
        end
    end
    spawn_waves(waves)
    if ship_alive then update_ship() end
    update_tanks()
    update_drones()
    update_shots()
    update_eshots()
    update_blasts()
    collide()
end

-- Is the level over (cleared, or the last life lost, and the timer is out)?
function level_over()
    return phase ~= PHASE_PLAYING and timer <= 0
end

-- Begin a level: the camera, the ship and empty pools.
function start_level(n)
    level_no = n
    camera = 0
    scroll = LEVEL_SCROLL[n]
    next_wave = 1
    phase = PHASE_PLAYING
    timer = 0
    clear_pool(shots)
    clear_pool(drones)
    clear_pool(tanks)
    clear_pool(eshots)
    clear_pool(blasts)
    ship_anim = 0
    spawn_ship()
end

------------------------------------------------------------------------
-- Drawing
------------------------------------------------------------------------
-- One parallax layer: 640 pixels wide, so it is drawn at -offset and,
-- when that leaves a gap on the right, a second time after the first.
function draw_layer(region, top, cam, factor)
    local offset = math.floor(cam * factor) % SCREEN_W
    spr(region, -offset, top)
    if offset > 0 then spr(region, SCREEN_W - offset, top) end
end

function draw_backdrop(cam)
    ioports.gpu.texture = BACKDROP
    draw_layer(REG_STARS, 0, cam, 0.1)
    draw_layer(REG_MOUNTAINS, 220, cam, 0.35)
end

-- Only the columns on screen: 17 of them when the camera is part-way
-- through a tile, fewer at the end of the map (see the chapter).
function draw_ground()
    ioports.gpu.texture = SHEET
    local cam = math.floor(camera)
    local first = cam // TILE
    local count = math.min(17, MAP_COLS - first)
    if level_no == 1 then
        tilemap.render(TERRAIN1, first, 0, count, MAP_ROWS,
                       -(cam % TILE), 0, TILE, TILE, 0)
    else
        tilemap.render(TERRAIN2, first, 0, count, MAP_ROWS,
                       -(cam % TILE), 0, TILE, TILE, 0)
    end
end

function draw_tanks()
    for i = 1, TANK_COUNT do
        local t = tanks[i]
        if t.on and sees(t.x, 23) then
            local region = REG_TANK + t.anim // 10
            if t.flash > 0 then
                spr(region, t.x - camera, t.y, nil, nil, nil, 0xFF6060FF)
            else
                spr(region, t.x - camera, t.y)
            end
        end
    end
end

function draw_drones()
    for i = 1, DRONE_COUNT do
        local d = drones[i]
        if d.on and sees(d.x, 17) then
            local region = REG_DRONE + d.anim // 12
            if d.flash > 0 then
                spr(region, d.x - camera, d.y, nil, nil, nil, 0xFF6060FF)
            else
                spr(region, d.x - camera, d.y)
            end
        end
    end
end

function draw_shots()
    for i = 1, SHOT_COUNT do
        local s = shots[i]
        if s.on and sees(s.x, 10) then spr(REG_SHOT, s.x - camera, s.y) end
    end
    for i = 1, ESHOT_COUNT do
        local s = eshots[i]
        if s.on and sees(s.x, 8) then
            spr(REG_ENEMY_SHOT, s.x - camera, s.y)
        end
    end
end

function draw_blasts()
    for i = 1, BLAST_COUNT do
        local b = blasts[i]
        if b.on and sees(b.x, 12) then
            spr(REG_BOOM + b.t // 4, b.x - camera, b.y)
        end
    end
end

function draw_ship()
    if not ship_alive then return end
    -- while protected it blinks: shown for 4 frames, hidden for 4
    if ship_prot == 0 or (ship_prot // 4) % 2 == 0 then
        spr(REG_SHIP + ship_anim // 4, ship_x - camera, ship_y)
    end
end

-- Text in the BIOS font.  print() draws white (or whatever tint is set),
-- at scale 1; the title screens use big yellow letters, drawn glyph by
-- glyph: in the BIOS texture (-1) the region number IS the character.
function print_centered(s, y)
    ioports.gpu.multiply = 0xFFFFFFFF
    print((SCREEN_W - #s * 10) // 2, y, s)
end

function draw_big(s, y, scale)
    local x = (SCREEN_W - #s * 10 * scale) // 2
    ioports.gpu.texture = -1
    for i = 1, #s do
        spr(string.byte(s, i), x + (i - 1) * 10 * scale, y,
            scale, scale, nil, 0xFF00FFFF)     -- yellow, 0xAABBGGRR
    end
    ioports.gpu.multiply = 0xFFFFFFFF
end

function draw_hud(name)
    ioports.gpu.multiply = 0xFFFFFFFF
    print(10, 6, "SCORE")
    print(70, 6, string.format("%06d", score)) -- a new string every frame!
    ioports.gpu.texture = SHEET
    for i = 0, lives - 1 do
        spr(REG_LIFE, 300 + 26 * i, 16)
    end
    ioports.gpu.multiply = 0xFFFFFFFF
    print(SCREEN_W - 10 - #name * 10, 6, name)
end

-- The layers back to front, then the things, then the HUD.
function draw_level(name)
    draw_backdrop(camera)
    draw_ground()
    draw_tanks()
    draw_drones()
    draw_shots()
    draw_blasts()
    draw_ship()
    draw_hud(name)
end

------------------------------------------------------------------------
-- The screens.  Each one runs its own frame loop and returns the next one
------------------------------------------------------------------------
function run_title()
    local cam = 0
    local go = false
    while not go do
        read_pad()
        cam = cam + 1                          -- the backdrop drifts
        go = pad_start or pad_a_press
        ioports.gpu.clear(0xFF000000)
        draw_backdrop(cam)
        draw_big("STARFALL", 110, 4)
        print_centered("D-PAD: FLY    A: FIRE    START: PAUSE", 200)
        if (frame // 30) % 2 == 0 then print_centered("PRESS START", 260) end
        end_frame()
    end
    return STATE_PLAY
end

-- One level, from its first frame to its end.  Returns how it ended
-- (PHASE_CLEARED or PHASE_LOST).  What this function allocates (the
-- waves, the name) is freed by the caller's arena.release.
function play_level(n)
    start_level(n)
    local waves = build_waves(n)
    local name = "SECTOR " .. n
    local paused = false
    music.play(THEME, 0, true, 0.7)            -- from the start, looping
    local over = false
    while not over do
        local fm = arena.mark()                -- the frame's own arena
        read_pad()
        if pad_start then
            paused = not paused
            if paused then music.pause(0) else music.resume(0) end
        end
        if not paused then
            update_level(waves)
            over = level_over()
        end
        ioports.gpu.clear(0xFF000000)
        draw_level(name)
        arena.release(fm)                      -- frees the score string
        end_frame()
    end
    music.stop(0)
    return phase
end

-- The game: level 1, then level 2, with score and lives carried over.
function run_game()
    score = 0
    lives = 3
    local result = PHASE_PLAYING
    for n = 1, 2 do
        local m = arena.mark()                 -- the level starts: open an arena
        result = play_level(n)
        arena.release(m)                       -- the level ends: free it all
        if result == PHASE_LOST then break end
    end
    won = (result == PHASE_CLEARED)
    return STATE_END
end

function run_end()
    local m = arena.mark()
    local digits = string.format("%06d", score)
    local headline = "GAME OVER"
    if won then headline = "YOU WIN" end
    local go = false
    while not go do
        read_pad()
        go = pad_start
        ioports.gpu.clear(0xFF000000)
        draw_big(headline, 110, 3)
        print_centered("SCORE", 190)
        print(290, 215, digits)
        print_centered("PRESS START", 280)
        end_frame()
    end
    arena.release(m)
    return STATE_TITLE
end

function main()
    local state = STATE_TITLE
    while true do
        if state == STATE_TITLE then
            state = run_title()
        elseif state == STATE_PLAY then
            state = run_game()
        else
            state = run_end()
        end
    end
end
