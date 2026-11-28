--#title "Pong"
--#version "1.0"
--#sound SND_PADDLE "assets/paddle.wav"
--#sound SND_WALL   "assets/wall.wav"
--#sound SND_SCORE  "assets/score.wav"

-- Pong for Vircon32, written with v32lua (native API).
-- Gamepad 0 controls the left paddle, gamepad 1 the right one.
-- Up/Down move, START begins a game.

------------------------------------------------------------------------
-- Constants
------------------------------------------------------------------------
SCREEN_W = 640
SCREEN_H = 360

PADDLE_W     = 10
PADDLE_H     = 64
PADDLE_SPEED = 6
AI_SPEED     = 4          -- the computer is a little slower than you
MARGIN       = 24
LEFT_X       = MARGIN
RIGHT_X      = SCREEN_W - MARGIN - PADDLE_W

BALL_SIZE        = 10
BALL_SPEED_START = 5      -- pixels per frame
BALL_SPEED_MAX   = 11
SPEED_STEP       = 0.4    -- added at every paddle hit
MAX_BOUNCE       = 0.9    -- radians: about 52 degrees off horizontal

WIN_SCORE   = 7
SERVE_DELAY = 60          -- frames the ball waits in the middle
POINT_DELAY = 60          -- frames to look at the score after a point

STATE_TITLE = 0
STATE_SERVE = 1
STATE_PLAY  = 2
STATE_POINT = 3
STATE_OVER  = 4

-- Score digits as string literals: they live in ROM, so printing them
-- allocates nothing (see "Housekeeping" in the tutorial).
DIGITS = { [0] = "0", "1", "2", "3", "4", "5", "6", "7", "8", "9" }

------------------------------------------------------------------------
-- Game state
------------------------------------------------------------------------
state   = STATE_TITLE
timer   = 0               -- frames spent in the current state
players = 1               -- 1 = against the computer, 2 = two humans
winner  = 0

paddle_y = { 148, 148 }   -- top edge of each paddle (index = player)
score    = { 0, 0 }

ball_x     = 315          -- top-left corner of the ball
ball_y     = 175
ball_vx    = 0            -- velocity in pixels per frame
ball_vy    = 0
ball_speed = BALL_SPEED_START
serve_dir  = 1            -- +1: serve to the right, -1: to the left

------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------
function set_state(s)
    state = s
    timer = 0
end

function print_centered(y, text)
    print((SCREEN_W - #text * 10) / 2, y, text)   -- BIOS font: 10 px wide
end

-- Do the boxes (ax, ay, aw, ah) and (bx, by, bw, bh) overlap?
function overlap(ax, ay, aw, ah, bx, by, bw, bh)
    return ax < bx + bw and bx < ax + aw
       and ay < by + bh and by < ay + ah
end

function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

------------------------------------------------------------------------
-- Paddles
------------------------------------------------------------------------
function move_paddle(player, dir, speed)
    paddle_y[player] = clamp(paddle_y[player] + dir * speed,
                             0, SCREEN_H - PADDLE_H)
end

-- Up/Down on this player's gamepad: -1, 0 or +1
function read_dir(player)
    local pad = player - 1                  -- player 1 -> gamepad 0
    local dir = 0
    if btn(2, pad) then dir = dir - 1 end   -- Up
    if btn(3, pad) then dir = dir + 1 end   -- Down
    return dir
end

-- The computer: follow the ball while it comes our way, otherwise
-- drift back to the middle.  The dead zone keeps it from jittering.
function ai_dir()
    local target = SCREEN_H / 2
    if ball_vx > 0 then target = ball_y + BALL_SIZE / 2 end
    local diff = target - (paddle_y[2] + PADDLE_H / 2)
    if diff > 8 then return 1 end
    if diff < -8 then return -1 end
    return 0
end

function update_paddles()
    move_paddle(1, read_dir(1), PADDLE_SPEED)
    if players == 2 then
        move_paddle(2, read_dir(2), PADDLE_SPEED)
    else
        move_paddle(2, ai_dir(), AI_SPEED)
    end
end

------------------------------------------------------------------------
-- Ball
------------------------------------------------------------------------
function reset_ball()
    ball_x     = (SCREEN_W - BALL_SIZE) / 2
    ball_y     = (SCREEN_H - BALL_SIZE) / 2
    ball_vx    = 0
    ball_vy    = 0
    ball_speed = BALL_SPEED_START
end

function launch_ball()
    ball_vx = serve_dir * ball_speed
    ball_vy = math.random(-3, 3)
end

function bounce_off_paddle(player)
    local px = LEFT_X
    local dir = 1                           -- direction the ball leaves in
    if player == 2 then
        px  = RIGHT_X
        dir = -1
    end

    -- only a ball that is moving toward this paddle can hit it
    if ball_vx * dir > 0 then return end

    if not overlap(ball_x, ball_y, BALL_SIZE, BALL_SIZE,
                   px, paddle_y[player], PADDLE_W, PADDLE_H) then
        return
    end

    -- where did it land?  -1 = top edge of the paddle, +1 = bottom edge
    local rel = (ball_y + BALL_SIZE / 2) - (paddle_y[player] + PADDLE_H / 2)
    rel = clamp(rel / (PADDLE_H / 2 + BALL_SIZE / 2), -1, 1)

    local angle = rel * MAX_BOUNCE
    ball_speed = math.min(ball_speed + SPEED_STEP, BALL_SPEED_MAX)
    ball_vx = dir * ball_speed * math.cos(angle)
    ball_vy = ball_speed * math.sin(angle)

    -- move the ball out of the paddle so it cannot hit it again
    if player == 1 then
        ball_x = LEFT_X + PADDLE_W
    else
        ball_x = RIGHT_X - BALL_SIZE
    end
    sfx.play(SND_PADDLE)
end

function award_point(player)
    score[player] = score[player] + 1
    sfx.play(SND_SCORE)
    if player == 1 then serve_dir = 1 else serve_dir = -1 end
    if score[player] >= WIN_SCORE then
        winner = player
        set_state(STATE_OVER)
    else
        set_state(STATE_POINT)
    end
end

function update_ball()
    ball_x = ball_x + ball_vx
    ball_y = ball_y + ball_vy

    if ball_y < 0 then
        ball_y  = 0
        ball_vy = -ball_vy
        sfx.play(SND_WALL)
    elseif ball_y > SCREEN_H - BALL_SIZE then
        ball_y  = SCREEN_H - BALL_SIZE
        ball_vy = -ball_vy
        sfx.play(SND_WALL)
    end

    bounce_off_paddle(1)
    bounce_off_paddle(2)

    -- fully off the left or right edge: the other player scores
    if ball_x + BALL_SIZE < 0 then
        award_point(2)
    elseif ball_x > SCREEN_W then
        award_point(1)
    end
end

------------------------------------------------------------------------
-- One update function per state
------------------------------------------------------------------------
function new_game()
    score[1] = 0
    score[2] = 0
    paddle_y[1] = (SCREEN_H - PADDLE_H) / 2
    paddle_y[2] = (SCREEN_H - PADDLE_H) / 2
    serve_dir = 1
    if math.random(0, 1) == 0 then serve_dir = -1 end
    reset_ball()
    set_state(STATE_SERVE)
end

function update_title()
    if btnp(2, 0) or btnp(3, 0) then        -- Up or Down: pick a mode
        players = 3 - players               -- 1 <-> 2
    end
    if btnp(4, 0) then                      -- START
        -- the player's reaction time is a fine random seed
        math.randomseed(system.frames())
        new_game()
    end
end

function update_serve()
    update_paddles()
    if timer >= SERVE_DELAY then
        launch_ball()
        set_state(STATE_PLAY)
    end
end

function update_play()
    update_paddles()
    update_ball()
end

function update_point()
    update_paddles()
    if timer >= POINT_DELAY then
        reset_ball()
        set_state(STATE_SERVE)
    end
end

function update_over()
    if btnp(4, 0) then set_state(STATE_TITLE) end
end

function update()
    timer = timer + 1
    if state == STATE_TITLE then
        update_title()
    elseif state == STATE_SERVE then
        update_serve()
    elseif state == STATE_PLAY then
        update_play()
    elseif state == STATE_POINT then
        update_point()
    else
        update_over()
    end
end

------------------------------------------------------------------------
-- Drawing
------------------------------------------------------------------------
function draw_court()
    for y = 0, SCREEN_H - 1, 24 do
        rectfill(318, y, 321, y + 11, 0xFF606060)
    end
end

function draw_paddles()
    rectfill(LEFT_X,  paddle_y[1], LEFT_X  + PADDLE_W - 1, paddle_y[1] + PADDLE_H - 1)
    rectfill(RIGHT_X, paddle_y[2], RIGHT_X + PADDLE_W - 1, paddle_y[2] + PADDLE_H - 1)
end

function draw_ball()
    rectfill(ball_x, ball_y, ball_x + BALL_SIZE - 1, ball_y + BALL_SIZE - 1)
end

function draw_scores()
    print(260, 16, DIGITS[score[1]])
    print(370, 16, DIGITS[score[2]])
end

function draw()
    ioports.gpu.clear(0xFF281810)
    draw_court()

    if state == STATE_TITLE then
        print_centered(100, "P O N G")
        if players == 1 then
            print_centered(180, "> 1 PLAYER <")
            print_centered(210, "  2 PLAYERS  ")
        else
            print_centered(180, "  1 PLAYER  ")
            print_centered(210, "> 2 PLAYERS <")
        end
        print_centered(280, "UP/DOWN: MODE     START: PLAY")
        return
    end

    draw_paddles()
    draw_scores()

    if state == STATE_OVER then
        if winner == 1 then
            print_centered(150, "PLAYER 1 WINS")
        elseif players == 1 then
            print_centered(150, "THE COMPUTER WINS")
        else
            print_centered(150, "PLAYER 2 WINS")
        end
        print_centered(200, "PRESS START")
    else
        draw_ball()
    end
end

------------------------------------------------------------------------
-- Entry point: called once per frame, followed by an automatic WAIT
------------------------------------------------------------------------
function game_loop()
    update()
    draw()
end
