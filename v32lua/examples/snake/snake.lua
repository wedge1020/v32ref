--#title "Snake"
--#version "1.0"
--#texture SHEET "assets/snake.png"

-- Snake for Vircon32, written with v32lua (native API).
-- D-pad steers, START begins.  The best score is kept on the memory card.

------------------------------------------------------------------------
-- Constants
------------------------------------------------------------------------
SCREEN_W = 640
SCREEN_H = 360

CELL    = 20                      -- a grid cell is 20 x 20 pixels
GRID_W  = 32                      -- 32 columns ...
GRID_H  = 17                      -- ... and 17 rows below a 20 px HUD
FIELD_Y = 20                      -- screen y of the top of the grid
CAP     = GRID_W * GRID_H         -- most cells the snake could ever fill

-- Directions are numbered 0..3, clockwise from "right".  The head tile
-- for direction d is TILE_HEAD + d, and the opposite of d is (d + 2) % 4.
DIR_RIGHT = 0
DIR_DOWN  = 1
DIR_LEFT  = 2
DIR_UP    = 3
DX = { [0] =  1, 0, -1,  0 }
DY = { [0] =  0, 1,  0, -1 }
-- gamepad button id (0 Left, 1 Right, 2 Up, 3 Down) -> direction
BTN_DIR = { [0] = DIR_LEFT, DIR_RIGHT, DIR_UP, DIR_DOWN }

-- Sprite sheet: 7 tiles in a row.  Region number = tile number.
TILE_BODY = 0
TILE_FOOD = 1
TILE_HEAD = 2                     -- 2..5: right, down, left, up
TILE_DEAD = 6
NUM_TILES = 7

START_STEP = 10                   -- frames between moves at the start
MIN_STEP   = 4                    -- ... and at the fastest
FOODS_PER_SPEEDUP = 4
POINTS     = 10

STATE_TITLE = 0
STATE_PLAY  = 1
STATE_OVER  = 2

MAGIC = 5459531                   -- "SNK" (0x534E4B): marks our save data

------------------------------------------------------------------------
-- State.  Every table is created ONCE, in init(), and reused.
------------------------------------------------------------------------
state = STATE_TITLE
body_x = {}                       -- ring buffer: x of each body cell
body_y = {}                       -- ring buffer: y of each body cell
occ    = {}                       -- occ[cell] is true where the snake is
head   = 1                        -- ring index of the head
tail   = 1                        -- ring index of the tail
len    = 0
dir    = DIR_RIGHT
turn_q = { 0, 0 }                 -- buffered turns (at most two)
turn_n = 0

food_x = 0
food_y = 0
step_frames = START_STEP
step_timer  = 0
eaten  = 0
score  = 0
best   = 0
new_best = false
won      = false
hud_text = "SCORE 0   BEST 0"
UPDATE = {}                       -- filled in by init(): one function per state

------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------
-- Map a grid position to a slot of the occupancy table (1 .. CAP)
function cell(x, y)
    return y * GRID_W + x + 1
end

function print_centered(y, text)
    print((SCREEN_W - #text * 10) / 2, y, text)   -- BIOS font: 10 px wide
end

function refresh_hud()
    -- builds a new string: call it when the score changes, not every frame
    hud_text = "SCORE " .. score .. "   BEST " .. best
end

------------------------------------------------------------------------
-- Memory card
------------------------------------------------------------------------
function load_best()
    best = 0
    if ioports.mem.connected and memcard.load(0) == MAGIC then
        best = memcard.load(1)
    end
end

function save_best()
    if ioports.mem.connected then
        memcard.title("V32LUA SNAKE")
        memcard.save(MAGIC, 0)
        memcard.save(best, 1)
    end
end

------------------------------------------------------------------------
-- Snake
------------------------------------------------------------------------
-- Put a piece of food on a random cell that the snake does not cover.
-- Instead of guessing until we hit a free cell, count the free cells,
-- pick the k-th one, and walk the grid to find it.
function place_food()
    local k = math.random(1, CAP - len)
    for i = 1, CAP do
        if not occ[i] then
            k = k - 1
            if k == 0 then
                food_x = (i - 1) % GRID_W
                food_y = math.floor((i - 1) / GRID_W)
                return
            end
        end
    end
end

function new_game()
    for i = 1, CAP do occ[i] = false end

    -- a 3-cell snake in the middle of the field, heading right
    local y = math.floor(GRID_H / 2)
    for n = 1, 3 do
        body_x[n] = 8 + n
        body_y[n] = y
        occ[cell(8 + n, y)] = true
    end
    tail = 1
    head = 3
    len  = 3
    dir  = DIR_RIGHT
    turn_n = 0

    step_frames = START_STEP
    step_timer  = 0
    eaten = 0
    score = 0
    new_best = false
    won = false
    refresh_hud()
    place_food()
    state = STATE_PLAY
end

function game_over()
    if score > best then
        best = score
        new_best = true
        save_best()
        refresh_hud()
    end
    state = STATE_OVER
end

-- Try to queue a turn.  Every turn is checked against the direction the
-- snake WILL be heading when it gets to it: the last queued turn, or the
-- current direction if nothing is queued.
function try_turn(d)
    local last = dir
    if turn_n > 0 then last = turn_q[turn_n] end
    if d == last or d == (last + 2) % 4 then return end   -- same or reverse
    if turn_n < 2 then
        turn_n = turn_n + 1
        turn_q[turn_n] = d
    end
end

function read_input()
    for b = 0, 3 do
        if btnp(b, 0) then try_turn(BTN_DIR[b]) end
    end
end

-- One step of the game: take a turn from the queue, move the head one
-- cell, and either grow (ate food) or move the tail up behind it.
function move_snake()
    if turn_n > 0 then
        dir = turn_q[1]
        turn_q[1] = turn_q[2]
        turn_n = turn_n - 1
    end

    local nx = body_x[head] + DX[dir]
    local ny = body_y[head] + DY[dir]
    if nx < 0 or nx >= GRID_W or ny < 0 or ny >= GRID_H then
        game_over()                                       -- hit a wall
        return
    end

    local tx = body_x[tail]
    local ty = body_y[tail]
    local grows = (nx == food_x and ny == food_y)

    local hit = occ[cell(nx, ny)]
    -- moving into the cell the tail is about to leave is fine
    if hit and not grows and nx == tx and ny == ty then hit = false end
    if hit then
        game_over()                                       -- bit ourselves
        return
    end

    if not grows then
        occ[cell(tx, ty)] = false
        tail = tail % CAP + 1
    end
    head = head % CAP + 1
    body_x[head] = nx
    body_y[head] = ny
    occ[cell(nx, ny)] = true

    if grows then
        len = len + 1
        eaten = eaten + 1
        score = score + POINTS
        if eaten % FOODS_PER_SPEEDUP == 0 and step_frames > MIN_STEP then
            step_frames = step_frames - 1
        end
        refresh_hud()
        if len >= CAP then                                -- board is full
            won = true
            game_over()
        else
            place_food()
        end
    end
end

------------------------------------------------------------------------
-- One update function per state
------------------------------------------------------------------------
function update_title()
    if btnp(4, 0) then
        math.randomseed(system.frames())      -- vary the random numbers
        new_game()
    end
end

function update_play()
    read_input()
    step_timer = step_timer + 1
    if step_timer >= step_frames then
        step_timer = 0
        move_snake()
    end
end

function update_over()
    if btnp(4, 0) then state = STATE_TITLE end
end

function update()
    UPDATE[state]()
end

------------------------------------------------------------------------
-- Drawing
------------------------------------------------------------------------
function draw_tile(tile, x, y)
    spr(tile, x * CELL, FIELD_Y + y * CELL)
end

function draw_snake()
    local i = tail
    for n = 1, len - 1 do
        draw_tile(TILE_BODY, body_x[i], body_y[i])
        i = i % CAP + 1
    end
    local t = TILE_HEAD + dir
    if state == STATE_OVER and not won then t = TILE_DEAD end
    draw_tile(t, body_x[head], body_y[head])
end

function draw()
    ioports.gpu.clear(0xFF281818)
    if state == STATE_TITLE then
        print_centered(110, "S N A K E")
        print_centered(190, "PRESS START")
        print_centered(250, hud_text)
        return
    end

    rect(0, FIELD_Y - 1, SCREEN_W - 1, SCREEN_H - 1, 0xFF886644)
    print(8, 0, hud_text)
    draw_tile(TILE_FOOD, food_x, food_y)
    draw_snake()

    if state == STATE_OVER then
        if won then
            print_centered(130, "YOU FILLED THE BOARD!")
        else
            print_centered(130, "GAME OVER")
        end
        if new_best then print_centered(160, "NEW BEST SCORE!") end
        print_centered(200, "PRESS START")
    end
end

------------------------------------------------------------------------
-- Entry points
------------------------------------------------------------------------
function init()
    -- define one GPU region per tile of the sprite sheet
    ioports.gpu.texture = SHEET
    for i = 0, NUM_TILES - 1 do
        ioports.gpu.region = i
        ioports.gpu.minX = i * CELL
        ioports.gpu.minY = 0
        ioports.gpu.maxX = i * CELL + CELL - 1
        ioports.gpu.maxY = CELL - 1
        ioports.gpu.hotX = i * CELL            -- hotspot = top-left corner
        ioports.gpu.hotY = 0
    end

    -- allocate everything the game will ever need, once
    for i = 1, CAP do
        body_x[i] = 0
        body_y[i] = 0
        occ[i]    = false
    end

    UPDATE[STATE_TITLE] = update_title
    UPDATE[STATE_PLAY]  = update_play
    UPDATE[STATE_OVER]  = update_over

    load_best()
    refresh_hud()
end

function game_loop()
    update()
    draw()
end
