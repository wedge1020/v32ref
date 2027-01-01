**English** | [Español](10-tutorial-pong.es.md) | [Français](10-tutorial-pong.fr.md)

# Tutorial: Pong

Pong is the gentlest complete game there is: two paddles, one ball, a
score. That makes it a good first project, because almost everything you
need to learn is *how the console works*, not how the game works. In this
chapter you build it in eight small steps, and after most of them you
have a program that compiles and shows something new on screen.

You will meet the frame model (`game_loop()`), drawing without any
texture (`rectfill()` and `print()`), reading two gamepads, a small state
machine, box-against-box collision, a computer opponent, and sound
effects. The finished game is in
[`examples/pong/pong.lua`](examples/pong/pong.lua).

> [!NOTE]
> Everything below was checked by compiling with v32lua `20270101-release`.

## Contents

- [The frame model in two minutes](#the-frame-model-in-two-minutes)
- [Step 1: an empty court](#step-1-an-empty-court)
- [Step 2: paddles and two gamepads](#step-2-paddles-and-two-gamepads)
- [Step 3: a ball that bounces off the walls](#step-3-a-ball-that-bounces-off-the-walls)
- [Step 4: paddle collisions, angles and speed-up](#step-4-paddle-collisions-angles-and-speed-up)
- [Step 5: states, serving and scoring](#step-5-states-serving-and-scoring)
- [Step 6: a computer opponent](#step-6-a-computer-opponent)
- [Step 7: sound effects](#step-7-sound-effects)
- [Step 8: housekeeping, or what a score costs](#step-8-housekeeping-or-what-a-score-costs)
- [The complete listing](#the-complete-listing)
- [Build it](#build-it)
- [Ideas to extend](#ideas-to-extend)

## The frame model in two minutes

A Vircon32 draws 60 frames per second. The CPU runs 15 million cycles a
second, so one frame is **250,000 cycles** of work, and the GPU can fill
about nine screens' worth of pixels in that time (the figures are in the
[system quick reference](../asmref.md#system-quick-reference)). Nothing
you draw stays on screen by itself: the usual pattern is to clear the
screen and draw everything again, every frame.

v32lua gives you two ways to organise that. In this tutorial we use the
simpler one: define a function called `game_loop()`, and the compiler
supplies the loop around it.

```mermaid
flowchart TD
    A["power on"] --> B["global variables are initialised"]
    B --> C["init() runs once, if you wrote it"]
    C --> D["game_loop()"]
    D --> E["WAIT: sleep until the next frame starts"]
    E --> D
```

The `WAIT` is what holds the game at 60 frames per second: your function
does its work, then the CPU idles until the console starts the next
frame. If your function ever needs more than 250,000 cycles, the `WAIT`
is simply late, and the game slows down. (The alternative is to write
`main()` and your own `while true do ... system.wait() end`; see
[06-game-loop-and-timing.md](06-game-loop-and-timing.md) for both, and
for how to measure your cycle use with `system.cycles()`.)

Two consequences shape all the code in this chapter:

* **Time is counted in frames.** There is no clock to multiply by. A
  speed is "pixels per frame", a delay is "frames to wait". Because the
  console always runs at 60 frames per second, this is exact, and much
  simpler than the delta-time code of other platforms.
* **One call, one frame.** `game_loop()` should *update* the game and
  then *draw* it, quickly, and return. Never loop inside it waiting for
  something to happen; the screen would not be redrawn.

## Step 1: an empty court

Start with the smallest program that shows something:

```lua
--#title "Pong"

SCREEN_W = 640
SCREEN_H = 360

function game_loop()
    ioports.gpu.clear(0xFF281810)           -- dark blue background (0xAABBGGRR: blue is 0x28)

    -- dashed centre line: 12 px dashes every 24 px
    for y = 0, SCREEN_H - 1, 24 do
        rectfill(318, y, 321, y + 11, 0xFF606060)
    end
end
```

What is going on:

* `--#title "Pong"` is a **hint**: a Lua comment that v32lua reads as
  cartridge metadata. It becomes the title in the cartridge XML. (More
  hints appear later; they are all in
  [04-build-pipeline.md](04-build-pipeline.md).)
* `SCREEN_W` and `SCREEN_H` are ordinary global variables. Lua has no
  constants; writing them in capitals is only a convention. The
  Vircon32 screen is 640 by 360 pixels.
* `ioports.gpu.clear(color)` sets the clear color and wipes the screen.
  Colors are 32-bit words in the order `0xAABBGGRR`: alpha, blue,
  green, red. The red channel is the *low* byte, which surprises people
  used to `#RRGGBB`. So `0xFF281810` is opaque, with blue `0x28`, green
  `0x18` and red `0x10`: a dark blue.
* `rectfill(x1, y1, x2, y2, color)` fills a rectangle between two
  corners, **both inclusive**. `rectfill(318, y, 321, y + 11)` is 4
  pixels wide (318, 319, 320, 321) and 12 tall. With no color argument,
  the rectangle is opaque white. No texture is needed: `rectfill()`
  borrows a white pixel from the BIOS and stretches it.
* The `for y = 0, SCREEN_H - 1, 24` loop is a normal numeric `for` with
  a step.

**You should now see** a dark blue screen with a dashed grey line down
the middle, and nothing moving. That is the frame model working: the
function runs 60 times a second and redraws the same picture each time.

> [!TIP]
> Literal colors such as `0xFF606060` are written straight into the
> call. A color kept in a *variable* is trickier, because Lua numbers
> are 32-bit floats and cannot hold every 32-bit color word exactly. When
> you need a computed color, use `rgba(r, g, b)`; see
> [07-graphics.md](07-graphics.md). Pong gets by with literals.

## Step 2: paddles and two gamepads

Now split the frame into two jobs, `update()` and `draw()`, and add the
paddles.

```lua
PADDLE_W     = 10
PADDLE_H     = 64
PADDLE_SPEED = 6
MARGIN       = 24
LEFT_X       = MARGIN
RIGHT_X      = SCREEN_W - MARGIN - PADDLE_W

paddle_y = { 148, 148 }       -- top edge of each paddle (index = player)

function move_paddle(player, dir)
    local y = paddle_y[player] + dir * PADDLE_SPEED
    if y < 0 then y = 0 end
    if y > SCREEN_H - PADDLE_H then y = SCREEN_H - PADDLE_H end
    paddle_y[player] = y
end

function read_dir(player)
    local pad = player - 1                  -- player 1 -> gamepad 0
    local dir = 0
    if btn(2, pad) then dir = dir - 1 end   -- Up
    if btn(3, pad) then dir = dir + 1 end   -- Down
    return dir
end

function update()
    move_paddle(1, read_dir(1))
    move_paddle(2, read_dir(2))
end

function draw()
    ioports.gpu.clear(0xFF281810)
    for y = 0, SCREEN_H - 1, 24 do
        rectfill(318, y, 321, y + 11, 0xFF606060)
    end
    rectfill(LEFT_X,  paddle_y[1], LEFT_X  + PADDLE_W - 1, paddle_y[1] + PADDLE_H - 1)
    rectfill(RIGHT_X, paddle_y[2], RIGHT_X + PADDLE_W - 1, paddle_y[2] + PADDLE_H - 1)
end

function game_loop()
    update()
    draw()
end
```

(The constants `SCREEN_W` and `SCREEN_H` from step 1 stay as they were.)

* **Why `update()` and `draw()` are separate.** `game_loop()` is just
  the glue. Keeping logic and drawing apart means you can change what
  something looks like without touching how it behaves, and, as we will
  see in step 5, the drawing can depend on the state while the logic
  stays tidy.
* **Tables start at 1.** `paddle_y = { 148, 148 }` makes a table whose
  elements are `paddle_y[1]` and `paddle_y[2]`, so a player number can
  index it directly. (Index 0 also works as an ordinary key if you ever
  need it.)
* **`btn(id, pad)`** is true while a button is held. The ids are the
  hardware order: 0 Left, 1 Right, 2 Up, 3 Down, 4 Start, 5 A, 6 B, 7 X,
  8 Y, 9 L, 10 R. The second argument picks one of the four gamepads
  (0 to 3), so player 1 is gamepad 0 and player 2 is gamepad 1. Reading
  a gamepad that is not plugged in should simply read as "not pressed".
  More on input in
  [08-input.md](08-input.md).
* **Clamping.** The paddle's `y` is its top edge, so the largest
  sensible value is `SCREEN_H - PADDLE_H`. Clamping the new position
  after moving is simpler and safer than checking before.
* **Drawing at inclusive corners again.** A paddle at `y` covers rows
  `y` to `y + PADDLE_H - 1`. Forgetting the `- 1` draws every box one
  pixel too big; it is the classic `rectfill()` mistake.

**You should now see** two white bars at the left and right. Up and
Down on gamepad 0 move the left one; on gamepad 1 the right one. They
stop at the top and bottom of the screen.

## Step 3: a ball that bounces off the walls

Add a ball with a position and a velocity in pixels per frame. These are
the new globals, the new function, and the two lines that hook it into
`update()` and `draw()`:

```lua
BALL_SIZE    = 10

ball_x  = 315                 -- top-left corner of the ball
ball_y  = 175
ball_vx = 5                   -- velocity, in pixels per frame
ball_vy = 2
```

```lua
function update_ball()
    ball_x = ball_x + ball_vx
    ball_y = ball_y + ball_vy

    if ball_y < 0 then
        ball_y  = 0
        ball_vy = -ball_vy
    elseif ball_y > SCREEN_H - BALL_SIZE then
        ball_y  = SCREEN_H - BALL_SIZE
        ball_vy = -ball_vy
    end

    -- for now the left and right edges bounce too
    if ball_x < 0 then
        ball_x  = 0
        ball_vx = -ball_vx
    elseif ball_x > SCREEN_W - BALL_SIZE then
        ball_x  = SCREEN_W - BALL_SIZE
        ball_vx = -ball_vx
    end
end
```

```lua
-- in update():
    update_ball()

-- in draw(), after the paddles:
    rectfill(ball_x, ball_y, ball_x + BALL_SIZE - 1, ball_y + BALL_SIZE - 1)
```

Notes:

* The position is the ball's **top-left corner**, like the paddles'.
  Every collision calculation below uses the same convention, which is
  what keeps them simple.
* Velocity is added once per frame: 5 pixels per frame is 300 pixels per
  second, crossing the court in just over two seconds. There is no
  time-step to scale it by.
* When the ball goes past an edge we do two things: put it back exactly
  on the edge, and flip the velocity component. Flipping without
  repositioning can leave a fast ball outside the wall for a frame, and
  then flip it a second time.
* Numbers are 32-bit floats, so `ball_x` may hold a fraction (later it
  will, after we multiply by a cosine). `rectfill()` floors the
  coordinates, so a fractional position is fine.

**You should now see** a white square bouncing around the screen
forever, passing in front of the paddles, off all four edges.

## Step 4: paddle collisions, angles and speed-up

Time for the first real game logic. Three ideas: a box overlap test, a
rule for the angle at which the ball leaves, and a speed that grows.

### Axis-aligned boxes

A box is a left edge, a top edge, a width and a height. Two boxes
overlap exactly when they overlap on **both** axes, and two intervals
overlap when each starts before the other ends:

```text
        ax        ax+aw
         |---A----|
              |----B----|
             bx        bx+bw        overlap in x:  ax < bx+bw  and  bx < ax+aw
```

```lua
-- Do the boxes (ax, ay, aw, ah) and (bx, by, bw, bh) overlap?
function overlap(ax, ay, aw, ah, bx, by, bw, bh)
    return ax < bx + bw and bx < ax + aw
       and ay < by + bh and by < ay + ah
end
```

(Using `<` and not `<=` means boxes that merely touch do not count.)

### The bounce

```lua
BALL_SPEED_START = 5          -- pixels per frame
BALL_SPEED_MAX   = 11
SPEED_STEP       = 0.4        -- added at every paddle hit
MAX_BOUNCE       = 0.9        -- radians: about 52 degrees off horizontal

ball_speed = BALL_SPEED_START
```

```lua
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
    rel = rel / (PADDLE_H / 2 + BALL_SIZE / 2)
    if rel < -1 then rel = -1 end
    if rel >  1 then rel =  1 end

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
end
```

Call it from `update_ball()`, after the wall tests:

```lua
    bounce_off_paddle(1)
    bounce_off_paddle(2)
```

Why it is written this way:

* **Only when approaching.** A paddle can only hit a ball that is
  travelling toward it. `ball_vx * dir > 0` means "the ball is already
  leaving"; the function returns before testing anything. This stops a
  ball that is still overlapping the paddle for a frame from being
  bounced twice.
* **Angle from where it landed.** `rel` is the distance of the ball's
  centre from the paddle's centre, scaled so that the very edges of the
  paddle give -1 and +1. The outgoing angle is `rel * MAX_BOUNCE`:
  dead centre is a flat return, the edges send it off at about 52
  degrees. This is the single most important feel decision in Pong; it
  is what lets a player aim.
* **Speed and direction are separate.** We keep `ball_speed` as a number
  and rebuild the velocity from it: `vx = dir * speed * cos(angle)` and
  `vy = speed * sin(angle)`. The total speed stays constant for any
  angle, and the speed-up is one line (`ball_speed + SPEED_STEP`),
  capped by `math.min`.
* **The cap is about tunnelling.** A ball that moves farther in one
  frame than the thickness of what it hits can jump over it. The ball
  and paddle are each 10 pixels thick, so overlap happens anywhere in a
  20-pixel window; with a maximum speed of 11 pixels per frame the ball
  cannot skip it. If you raise `BALL_SPEED_MAX` past about 19, you need
  a smarter test (move in smaller steps, or test the path).
* **Pushing the ball out.** Setting `ball_x` to the paddle's face puts
  the ball cleanly outside it, whatever depth it had reached.
* `math.min`, `math.cos` and `math.sin` are compiled in; `math.cos` and
  `math.sin` take radians.

**You should now see** the ball returned by both paddles, at steeper
angles the farther from the middle it lands, and getting faster with
each hit. It still bounces off the left and right edges (we fix that
next), so a missed ball just bounces back.

## Step 5: states, serving and scoring

A real game is more than a ball: it has a title screen, a pause before
each serve, a moment to see the score, and an end. The clean way to
handle that is a **state machine**: one variable says what the game is
doing now, and each state has its own update code.

```mermaid
stateDiagram-v2
    [*] --> Title
    Title --> Serve: START
    Serve --> Play: after 60 frames
    Play --> Point: ball leaves the court
    Point --> Serve: after 60 frames
    Play --> Over: a player reaches 7
    Over --> Title: START
```

States are just numbers, with names:

```lua
WIN_SCORE   = 7
SERVE_DELAY = 60          -- frames the ball waits in the middle
POINT_DELAY = 60          -- frames to look at the score after a point

STATE_TITLE = 0
STATE_SERVE = 1
STATE_PLAY  = 2
STATE_POINT = 3
STATE_OVER  = 4

state   = STATE_TITLE
timer   = 0               -- frames spent in the current state
winner  = 0
score   = { 0, 0 }
serve_dir = 1             -- +1: serve to the right, -1: to the left

function set_state(s)
    state = s
    timer = 0
end
```

`timer` counts frames since the state began. A two-second pause is
`if timer >= 120`; no clock needed.

The ball now has a neutral position, and a launch:

```lua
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
```

`math.random(m, n)` returns an integer from `m` to `n` inclusive. In
`update_ball()` the temporary edge-bounce is replaced by scoring: when
the ball is completely off one side, the *other* player gets the point.

```lua
function award_point(player)
    score[player] = score[player] + 1
    if player == 1 then serve_dir = 1 else serve_dir = -1 end
    if score[player] >= WIN_SCORE then
        winner = player
        set_state(STATE_OVER)
    else
        set_state(STATE_POINT)
    end
end
```

```lua
    -- at the end of update_ball(), replacing the left/right bounce:
    if ball_x + BALL_SIZE < 0 then
        award_point(2)
    elseif ball_x > SCREEN_W then
        award_point(1)
    end
```

Then one small update function per state, and a dispatcher:

```lua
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
```

`update_paddles()` is the paddle code from step 2 moved into its own
function, so every state can reuse it: the paddles still move while the
ball waits, which feels much better than freezing them. While we are
here, `move_paddle` gains a `speed` parameter (step 6 needs it) and a
small `clamp` helper does the range check:

```lua
function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

function move_paddle(player, dir, speed)
    paddle_y[player] = clamp(paddle_y[player] + dir * speed,
                             0, SCREEN_H - PADDLE_H)
end

function update_paddles()
    move_paddle(1, read_dir(1), PADDLE_SPEED)
    move_paddle(2, read_dir(2), PADDLE_SPEED)
end
```

A few details:

* **`btnp()` versus `btn()`.** `btnp(id, pad)` is true only on the frame
  a button goes down. For menus and "press start" screens that is what
  you want; `btn()` is true on every frame the button is held, so one
  long press of START would rush through several screens.
* **The random seed.** `math.random` reads the console's hardware
  random number generator. Do not count on it starting differently on
  every run: seed it with something that varies. The frame counter at
  the moment the player presses START is varied enough
  (`system.frames()` counts frames since power on).
* **Dispatch with `if/elseif`.** Lua has no `switch`. A chain of
  comparisons against numbers is fast and perfectly readable.

And drawing, which also depends on the state:

```lua
function draw_scores()
    print(260, 16, score[1])
    print(370, 16, score[2])
end

function draw()
    ioports.gpu.clear(0xFF281810)
    draw_court()

    if state == STATE_TITLE then
        print_centered(120, "P O N G")
        print_centered(220, "PRESS START")
        return
    end

    draw_paddles()
    draw_scores()

    if state == STATE_OVER then
        if winner == 1 then
            print_centered(150, "PLAYER 1 WINS")
        else
            print_centered(150, "PLAYER 2 WINS")
        end
        print_centered(200, "PRESS START")
    else
        draw_ball()
    end
end
```

`draw_court()`, `draw_paddles()` and `draw_ball()` are the `rectfill()`
code from steps 1 to 3 moved into functions.

* **`print(x, y, value)`** draws text with the BIOS font; note that **x
  and y come first**, then the value, which can be a string or a number
  (numbers are converted for you). Each character is 10 pixels wide and
  20 tall (see [BIOS text](../asmref.md#bios-text)), which the helper
  uses to centre a string:

  ```lua
  function print_centered(y, text)
      print((SCREEN_W - #text * 10) / 2, y, text)   -- BIOS font: 10 px wide
  end
  ```

  `#text` is the string's length.
* **Draw order is paint order.** The court is drawn first, the ball last;
  later draws cover earlier ones.

Step 5, assembled, is a complete two-player game.

**You should now see** a title screen. START (on gamepad 0) begins a
game: the ball waits a second in the middle, then launches. When it
goes off an edge, the other player's score goes up, there is a one
second pause, and the ball serves again toward the player who just
lost the point. At 7 points the winner is shown; START returns to the
title.

## Step 6: a computer opponent

With one human the right-hand paddle needs a driver. The idea behind a
simple AI is to *play like a person with limited skill*, not to compute
the perfect move:

```lua
AI_SPEED = 4              -- the computer is a little slower than you
players  = 1              -- 1 = against the computer, 2 = two humans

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
```

`ai_dir()` returns the same -1, 0 or +1 that `read_dir()` does, so the
rest of the game cannot tell the difference. It is beatable for three
reasons: its speed (4) is lower than the paddle's (6); it tracks the
ball's *current* position, not where it will arrive; and a steep ball
(speeds near 11 at a 52-degree angle give a vertical velocity of
about 8 pixels per frame) outruns it. Tune `AI_SPEED` and the dead zone
(8) to taste.

`update_paddles()` now chooses:

```lua
function update_paddles()
    move_paddle(1, read_dir(1), PADDLE_SPEED)
    if players == 2 then
        move_paddle(2, read_dir(2), PADDLE_SPEED)
    else
        move_paddle(2, ai_dir(), AI_SPEED)
    end
end
```

(`move_paddle` already takes a speed, so the AI can use a different
one.)

The title screen picks the mode. In `update_title()`:

```lua
    if btnp(2, 0) or btnp(3, 0) then        -- Up or Down: pick a mode
        players = 3 - players               -- 1 <-> 2
    end
```

`3 - players` flips 1 to 2 and 2 to 1. And the title screen draws a
marker next to the current choice:

```lua
        print_centered(100, "P O N G")
        if players == 1 then
            print_centered(180, "> 1 PLAYER <")
            print_centered(210, "  2 PLAYERS  ")
        else
            print_centered(180, "  1 PLAYER  ")
            print_centered(210, "> 2 PLAYERS <")
        end
        print_centered(280, "UP/DOWN: MODE     START: PLAY")
```

Finally, the game over text can say who won:

```lua
        if winner == 1 then
            print_centered(150, "PLAYER 1 WINS")
        elseif players == 1 then
            print_centered(150, "THE COMPUTER WINS")
        else
            print_centered(150, "PLAYER 2 WINS")
        end
```

**You should now see** a mode menu on the title screen. In the
one-player mode the right paddle moves by itself.

> [!NOTE]
> A neat extension is to detect a second gamepad instead of asking:
> select it with `ioports.inp.gamepad = 1` and read `ioports.inp.status`,
> which is true when that gamepad is connected. This chapter uses an
> explicit menu because it also works when you test with one controller.

## Step 7: sound effects

Sound needs files. The three effects are generated by a short script
using only Python's standard library, `make_assets.py`:

```python
RATE = 44100

def tone(freq_start, freq_end, seconds, volume=0.45, square=True):
    """A short beep whose pitch slides from freq_start to freq_end and
    whose volume fades out linearly.  Returns a list of float samples."""
    n = int(RATE * seconds)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / n
        freq = freq_start + (freq_end - freq_start) * t
        phase += freq / RATE
        s = math.sin(2 * math.pi * phase)
        if square:
            s = 1.0 if s >= 0 else -1.0
        out.append(s * volume * (1.0 - t))
    return out

def write_wav(name, samples):
    ...
    with wave.open(path, "wb") as w:
        w.setnchannels(2)          # stereo
        w.setsampwidth(2)          # 16 bit
        w.setframerate(RATE)       # 44100 Hz
        ...
```

(The complete script is
[`examples/pong/make_assets.py`](examples/pong/make_assets.py); the three
generated files are already committed in `examples/pong/assets/`.) The
important part is the format: the Vircon32 tool `wav2vircon` expects
**16-bit stereo WAV at 44100 Hz**, so the script writes exactly that,
with the same sample in both channels. More about preparing sound in
[09-sound.md](09-sound.md).

In the Lua source, each sound is declared with a hint and gets a global
name holding its number:

```lua
--#sound SND_PADDLE "assets/paddle.wav"
--#sound SND_WALL   "assets/wall.wav"
--#sound SND_SCORE  "assets/score.wav"
```

and played with `sfx.play(sound)`. Add one call at each event:

```lua
    -- in bounce_off_paddle(), after the ball is pushed out:
    sfx.play(SND_PADDLE)

    -- in award_point(), first line after the score changes:
    sfx.play(SND_SCORE)

    -- in update_ball(), in both wall branches:
    sfx.play(SND_WALL)
```

`sfx.play()` picks the next of the 15 effect channels (1 to 15) for
you, so overlapping effects play together and never cut off music, which
lives on channel 0. A sound effect never loops. (`music.play(snd, ch,
true)` is for looping sounds; we use it in the scroller.)

**You should now see**, and hear, a short high blip on a paddle hit, a
lower blip on a wall bounce, and a falling tone when a point is scored.

## Step 8: housekeeping, or what a score costs

The program is complete and correct, but there is one thing worth
knowing about. By default v32lua's heap is a *bump allocator with no
garbage collector*: every string or table you create stays until the
console is reset. Look at the score drawing:

```lua
    print(260, 16, score[1])
```

This line is safe. `print()` turns a number into text in a small buffer
that it reuses, so nothing is added to the heap, however long the game
runs. The tempting variant is the one that leaks:

```lua
    print(260, 16, "P1 " .. score[1])     -- a new string every frame
```

Every `..` makes a new string, one word per character plus one, and at 60
frames a second the old ones add up until the red "out of memory" screen
appears. The string literals we print elsewhere (`"PRESS START"`) live in
the cartridge ROM and cost nothing.

What `print(number)` does cost is time: the conversion runs every frame. A
Pong score has one digit, so we can skip it and print a literal that
already exists, about 135 CPU cycles instead of 225. That is a
drop in a budget of 250,000, but the idea, *look it up instead of making
it*, is worth seeing once. A table of the digit strings is enough:

```lua
-- Score digits as string literals: they live in ROM, so printing them
-- allocates nothing (see "Housekeeping" in the tutorial).
DIGITS = { [0] = "0", "1", "2", "3", "4", "5", "6", "7", "8", "9" }
```

```lua
function draw_scores()
    print(260, 16, DIGITS[score[1]])
    print(370, 16, DIGITS[score[2]])
end
```

Nothing is allocated per frame, here or anywhere else in the game. This is
the main habit to take from this chapter into the next two: **on a no-GC heap, do your allocating
once, at startup, and keep the per-frame path free of `..`,
`tostring()`, `{}` and closures.** Snake shows the same idea with
tables, and [13-memory-and-arenas.md](13-memory-and-arenas.md) covers
the whole memory model and the two modes that do free memory, `--gc arena`
and the garbage collector of `--gc marksweep`.

## The complete listing

<details>
<summary>examples/pong/pong.lua (final, 339 lines)</summary>

```lua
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
```

</details>

## Build it

From `examples/pong/`, with the Vircon32 DevTools (`assemble`,
`packrom`, `wav2vircon`) and `v32lua` in your `PATH` (see
[02-installing.md](02-installing.md)):

```sh
python3 make_assets.py       # optional: the WAVs are already there
v32lua -o obj/pong.asm pong.lua
./Make.sh                    # on Windows: Make.bat
```

The first `v32lua` run writes `obj/pong.asm`, `obj/pong.xml` and the two
build scripts `Make.sh` and `Make.bat` beside `pong.lua`. (The compiler
creates `obj/` if it is not there, and the script creates `bin/`.) `Make.sh` repeats the compile, then
assembles with `assemble`, converts each sound with `wav2vircon`, and
packs with `packrom` into `bin/pong.v32`; if `v32opt` is installed it
also builds an optimized `bin/pongOpt.v32`. Load `bin/pong.v32` in the
Vircon32 emulator or in [v32sim](https://github.com/wedge1020/v32sim).
The pieces of that pipeline are explained in
[04-build-pipeline.md](04-build-pipeline.md).

None of the generated files (`.asm`, `.xml`, `.vsnd`, `.vbin`, `.v32`,
`Make.sh`, `Make.bat`) are kept in the repository; see
`examples/.gitignore`. Everything the build makes is in `obj/` and
`bin/`, so `rm -rf bin obj` cleans up.

## Ideas to extend

* **Visible walls and a nicer court.** Draw a thin bar along the top and
  bottom, and a border.
* **Bigger digits.** Draw the scores with `rectfill()` segments or with
  a texture of digits (Snake shows how to build a sprite sheet).
* **Spin.** Let the paddle's own movement add to the ball's `ball_vy`
  at the moment of the hit.
* **A pause.** Add a `STATE_PAUSE` entered with `btnp(4)` during play;
  the mermaid diagram shows how little it costs.
* **Difficulty levels.** Make `AI_SPEED`, the dead zone and the AI's
  reaction (track only when the ball is past the middle line) a menu
  choice.
* **Auto-detect the second player** with `ioports.inp.status` (see the
  note in step 6).
* **A two-ball variant**, using two sets of `ball_*` variables, or one
  table per ball. Measure what it costs with `system.cycles()`.
* **Serve variety.** Randomise the serve height, or let the server aim
  with Up/Down before pressing A.

---

← [9. Sound](09-sound.md) · [Index](README.md) · [11. Tutorial: Snake](11-tutorial-snake.md) →
