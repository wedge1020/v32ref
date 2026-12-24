**English** | [Español](10-tutorial-pong.es.md) | [Français](10-tutorial-pong.fr.md)

# 10. Tutorial: Pong

The first complete game: Pong for one or two players, with a computer that can be beaten, a title screen, a pause, sounds, and a flash and a shake when a point is scored. It is built in three programs, each a working cartridge: the court and two paddles, then a ball and the score, then the whole game.

The game is the same one that the [v32cc](../v32cc/10-tutorial-pong.md) and [v32lua](../v32lua/10-tutorial-pong.md) series build, with the same numbers, so its feel and its tuning are the same. The sources are in [examples/pong/](examples/pong/).

![PONG in big letters over the court, with the menu 1 PLAYER, 2 PLAYERS, DEMO and a line of help](images/ch10-title.png)

## Contents

- [How to read this chapter](#how-to-read-this-chapter)
- [The design](#the-design)
  - [The numbers that define the game](#the-numbers-that-define-the-game)
- [The assets](#the-assets)
- [Step 1: the court and two paddles](#step-1-the-court-and-two-paddles)
- [Step 2: a ball and the score](#step-2-a-ball-and-the-score)
  - [Serving](#serving)
  - [Walls](#walls)
  - [Hitting a paddle](#hitting-a-paddle)
  - [Why the ball cannot pass through a paddle](#why-the-ball-cannot-pass-through-a-paddle)
- [Step 3: the whole game](#step-3-the-whole-game)
  - [Records for the paddles and the ball](#records-for-the-paddles-and-the-ball)
  - [The states](#the-states)
  - [Who plays a paddle](#who-plays-a-paddle)
  - [The computer player](#the-computer-player)
  - [Scoring and winning](#scoring-and-winning)
  - [Sound](#sound)
  - [The feel of a point: a flash and a shake](#the-feel-of-a-point-a-flash-and-a-shake)
  - [Drawing from the state](#drawing-from-the-state)
- [Does it really play?](#does-it-really-play)
- [What it costs](#what-it-costs)
- [Build it and run it](#build-it-and-run-it)
- [Ideas to extend it](#ideas-to-extend-it)

## How to read this chapter

Each step is a complete program in [examples/pong/](examples/pong/): `pong1.bas`, `pong2.bas` and `pong.bas`. The chapter shows each step's new parts and explains them; open the file beside it to see the whole. Build any of them with:

```sh
$ V32BASIC pong1.bas -o obj/pong1.vbin --rom-xml=obj/pong1.xml && ./Make.sh
```

The first two steps are for two players (gamepads 1 and 2), since there is no computer yet.

## The design

A court of 640 x 360 with a wall at the top and bottom. A paddle at each side, moved up and down. A ball that bounces off the walls and the paddles, faster after every paddle hit and steeper the further from the paddle's middle it lands. A ball that leaves the court at a side is a point for the other side; the first to 7 wins.

Positions and speeds are SINGLE: a ball moving 5 pixels a frame at 20 degrees moves 4.7 across and 1.7 down, and the fractions add up. Everything else (scores, states, counters) is INTEGER.

### The numbers that define the game

```basic
CONST PADDLESPEED = 6               ' pixels per frame for a human
CONST SERVESPEED = 5                ' the ball's speed at the start of a rally
CONST BALLACCEL = .5                ' added to it by every paddle hit
CONST BALLMAX = 12                  ' and the most it can reach
CONST MAXANGLE = 1.0472             ' 60 degrees, in radians
CONST CPUSPEED = 4.4                ' the computer's top speed: slower than a human's
CONST CPUREACTION = 14              ' frames before it reacts to a ball coming at it
CONST WINSCORE = 7
```

These eight lines are the game's feel. They are the same numbers as in the C and Lua versions.

## The assets

`make_assets.py` writes `assets/pong.png`, a 320 x 128 sheet drawn all in white, and four short sounds:

| Picture | Where in the sheet | Hotspot |
|---|---|---|
| paddle, 12 x 72 | (0, 0)-(11, 71) | its centre, (6, 36) |
| ball, 16 x 16 | (16, 0)-(31, 15) | its centre, (8, 8) |
| a dash of the net, 4 x 16 | (40, 0)-(43, 15) | top left |
| digits 0 to 9, 32 x 48 each | a row at y = 80 | top left |

The paddles and the ball are placed by their centres, because the game thinks of them as centres; the net and the digits are placed on a grid, by their corners. Everything is white so that the tint colours it: the left side is blue and the right side orange, from one paddle and one set of digits ([chapter 7](07-graphics.md#white-pictures-coloured-by-the-tint)).

## Step 1: the court and two paddles

[pong1.bas](examples/pong/pong1.bas) draws the court and moves the two paddles:

```basic
CONST SHEET = TEXTURE("assets/pong.png")
CONST SPPADDLE = 0, SPNET = 2
SPRITEDEF SPPADDLE, SHEET, (0, 0)-(11, 71), (6, 36)     ' placed by its centre
SPRITEDEF SPNET, SHEET, (40, 0)-(43, 15)                ' placed by its top left corner

DIM SHARED leftY AS SINGLE, rightY AS SINGLE
leftY = MIDY: rightY = MIDY

COLOR , RGB(12, 16, 32)
DO
    ' update: read the pads and move the paddles
    leftY = MovePaddle!(leftY, 0)
    rightY = MovePaddle!(rightY, 1)

    ' draw: clear, then the court, then the paddles
    CLS
    LINE (0, 0)-(639, WALLH - 1), RGB(70, 90, 150), BF
    LINE (0, FIELDBOTTOM)-(639, 359), RGB(70, 90, 150), BF
    FOR y = FIELDTOP + 4 TO FIELDBOTTOM - 9 STEP 28
        SPRITE SPNET, (MIDX - 2, y), , , , RGB(60, 72, 110)
    NEXT
    SPRITE SPPADDLE, (PADDLEMARGIN + PADDLEW \ 2, leftY), , , , RGB(120, 210, 255)
    SPRITE SPPADDLE, (640 - PADDLEMARGIN - PADDLEW \ 2, rightY), , , , RGB(255, 170, 90)
    VSYNC
LOOP
```

The loop is the one from [chapter 6](06-game-loop-and-timing.md#the-frame-loop): update, draw, `VSYNC`. The walls are filled boxes, the net is a column of dashes, and the two paddles are the same sprite in two colours.

One function moves either paddle, given its height and its gamepad:

```basic
' the new height of a paddle at y, moved by the d-pad of gamepad g, kept between the walls
FUNCTION MovePaddle! (y!, g)
    ny! = y! + (PAD(BUP, g) - PAD(BDOWN, g)) * PADDLESPEED     ' PAD is -1 while held
    IF ny! < FIELDTOP + PADDLEH \ 2 THEN ny! = FIELDTOP + PADDLEH \ 2
    IF ny! > FIELDBOTTOM - PADDLEH \ 2 THEN ny! = FIELDBOTTOM - PADDLEH \ 2
    MovePaddle! = ny!
END FUNCTION
```

`PAD(BUP, g) - PAD(BDOWN, g)` is -1 with UP held (the paddle goes up the screen, to smaller y) and +1 with DOWN ([chapter 8](08-input.md#moving-with-the-d-pad)). The two limits keep the paddle's centre half a paddle away from the walls.

![The court: walls, the dashed net, a blue paddle at the top left and an orange one at the bottom right](images/ch10-step1.png)

## Step 2: a ball and the score

[pong2.bas](examples/pong/pong2.bas) adds the ball, a record for it, and the score drawn with the digit sprites:

```basic
TYPE BallT
    x AS SINGLE
    y AS SINGLE
    vx AS SINGLE
    vy AS SINGLE
    speed AS SINGLE
END TYPE

DIM SHARED paddleX(1) AS SINGLE, paddleY(1) AS SINGLE
DIM SHARED ball AS BallT
DIM SHARED score(1) AS INTEGER
DIM SHARED clock AS INTEGER             ' frames until the waiting ball is served
```

The paddles became arrays indexed by side, 0 left and 1 right, so one procedure moves either and a loop does both. The ball is a record: its position, its velocity in pixels per frame, and its speed, which is the length of the velocity and is kept apart because the hits change it.

### Serving

A ball waits in the middle for a moment, then goes towards one side at a slight random angle:

```basic
' puts the ball in the middle to wait; dir is the way it will go: +1 right, -1 left
SUB ServeFrom (dir)
    ball.x = MIDX: ball.y = MIDY
    ball.vx = dir: ball.vy = 0          ' only the sign of vx matters until Launch
    clock = SERVEFRAMES
END SUB

' sets the waiting ball going, at a slight random angle
SUB Launch
    angle! = (RND * 2 - 1) * .35
    ball.speed = SERVESPEED
    ball.vx = SGN(ball.vx) * ball.speed * COS(angle!)
    ball.vy = ball.speed * SIN(angle!)
END SUB
```

An angle and a speed make a velocity with `COS` and `SIN`: across is `speed * COS(angle)`, down is `speed * SIN(angle)`. 0.35 radians is about 20 degrees either way.

The main loop counts the wait down and, once the ball is moving, moves it, tries both paddles and checks the sides:

```basic
    IF clock > 0 THEN
        clock = clock - 1
        IF clock = 0 THEN Launch
    ELSE
        MoveBall
        FOR i = 0 TO 1
            HitPaddle i
        NEXT
        IF ball.x < -BALLR THEN score(1) = score(1) + 1: ServeFrom 1
        IF ball.x > 640 + BALLR THEN score(0) = score(0) + 1: ServeFrom -1
        IF score(0) > 9 OR score(1) > 9 THEN score(0) = 0: score(1) = 0
    END IF
```

Both statements after `THEN` belong to the `IF` ([chapter 5](05-basic-on-vircon32.md#control-flow)): the score and the serve happen together. The scores are drawn as digit sprites, one glyph each, which is why step 2 starts again at 10:

```basic
    SPRITE SPDIGIT + score(0), (MIDX - 106, FIELDTOP + 14), , , , RGB(120, 210, 255)
    SPRITE SPDIGIT + score(1), (MIDX + 74, FIELDTOP + 14), , , , RGB(255, 170, 90)
```

### Walls

```basic
' moves the ball one frame and bounces it off the top and bottom walls
SUB MoveBall
    ball.x = ball.x + ball.vx
    ball.y = ball.y + ball.vy
    IF ball.y - BALLR < FIELDTOP THEN
        ball.y = FIELDTOP + BALLR
        ball.vy = -ball.vy
    ELSEIF ball.y + BALLR > FIELDBOTTOM THEN
        ball.y = FIELDBOTTOM - BALLR
        ball.vy = -ball.vy
    END IF
END SUB
```

A bounce turns the vertical speed round. The ball is also put back inside the court: without that, a ball that went 3 pixels into the wall would still be in it on the next frame, turn round again, and stick.

### Hitting a paddle

```basic
' bounces the ball off paddle i if they meet: steeper the further from the middle, and faster
SUB HitPaddle (i)
    IF i = 0 THEN dir = 1 ELSE dir = -1
    halfW! = (PADDLEW + BALLSIZE) / 2
    halfH! = (PADDLEH + BALLSIZE) / 2
    IF ball.vx * dir >= 0 THEN EXIT SUB                     ' going away from it
    IF (ball.x - paddleX(i)) * dir < 0 THEN EXIT SUB        ' already behind it
    IF ABS(ball.x - paddleX(i)) > halfW! OR ABS(ball.y - paddleY(i)) > halfH! THEN EXIT SUB

    angle! = (ball.y - paddleY(i)) / halfH! * MAXANGLE
    ball.speed = ball.speed + BALLACCEL
    IF ball.speed > BALLMAX THEN ball.speed = BALLMAX
    ball.vx = dir * ball.speed * COS(angle!)
    ball.vy = ball.speed * SIN(angle!)
    ball.x = paddleX(i) + dir * halfW!
END SUB
```

Read it as three filters and a bounce:

1. **Only a ball coming at the paddle.** `dir` is the way the ball must leave: right for the left paddle. A ball already going that way has just been hit; leave it alone.
2. **Only a ball still in front of it.** A ball whose centre is behind the paddle's has been missed, and is on its way out.
3. **Only if they overlap.** Two rectangles placed by their centres overlap when the centres are closer, across, than half their widths added together, and closer, down, than half their heights added together. One `ABS` comparison each way.

The bounce does not simply reverse the ball. Where it lands decides the new angle: -1 at the paddle's top edge, 0 at its middle, +1 at its bottom edge, times 60 degrees. That gives the player control: hit the ball with the edge of the paddle to send it away steeply. Every hit also adds half a pixel per frame of speed, up to 12, so rallies get harder. Last, the ball is put on the paddle's face, so it cannot be inside the paddle on the next frame.

![The court with the scores 0 and 0 in blue and orange, and the white ball moving](images/ch10-step2.png)

### Why the ball cannot pass through a paddle

A test that runs once a frame sees the ball at points 12 pixels apart at full speed. Could the ball be in front of the paddle on one frame and behind it on the next, never overlapping? The overlap zone across is the paddle's width plus the ball's, 28 pixels, more than twice the ball's top speed, so at least one frame always finds the ball inside it. Raise `BALLMAX` past 28 and balls start to pass through.

## Step 3: the whole game

[pong.bas](examples/pong/pong.bas), about 500 lines, is the finished game. It keeps steps 1 and 2 and adds: a computer player, a title screen with a menu, a state machine, a pause, sounds, a win at 7, and a flash and shake when a point is scored.

![A match being played: the scores 0 and 0, the two paddles and the ball near the bottom left](images/ch10-play.png)

### Records for the paddles and the ball

A paddle now needs more than a height: which gamepad plays it, or, for the computer, what it is aiming at. So it becomes a record too, with the computer's memory in it:

```basic
TYPE PaddleT
    x AS SINGLE
    y AS SINGLE
    gamepad AS INTEGER      ' gamepad 0 or 1, or NOPAD
    delay AS INTEGER        ' computer: frames left before it reacts to the incoming ball
    think AS INTEGER        ' computer: frames until it aims again
    target AS SINGLE        ' computer: the y it is heading for
    blunder AS SINGLE       ' computer: how far off it has decided to be, this return
    incoming AS INTEGER     ' computer: was the ball coming at it last frame?
END TYPE

DIM SHARED paddle(1) AS PaddleT     ' 0 is the left paddle, 1 the right one
```

The whole state of the game is a list of `DIM SHARED` lines near the top of the program: the paddles, the ball, the scores, the state, the menu choice, the timers. Read that list and you know what the game remembers.

### The states

| State | What happens | Leaves for |
|---|---|---|
| `STTITLE` | the menu over the empty court | `STSERVE` on START |
| `STSERVE` | the ball blinks in the middle for 75 frames | `STPLAY`, or `STPAUSED` |
| `STPLAY` | the rally | `STPOINT` when the ball leaves, or `STPAUSED` |
| `STPOINT` | a flash, a shake and 90 frames of rest | `STSERVE`, or `STOVER` after a win |
| `STPAUSED` | nothing moves | the state it came from |
| `STOVER` | the winner and the longest rally | `STTITLE` on START |

As in [chapter 6](06-game-loop-and-timing.md#states), every change goes through `ChangeState`, which sets each state up in one place:

```basic
SUB ChangeState (nextState)
    SELECT CASE nextState
    CASE STTITLE
        PaddleInit 0, NOPAD
        PaddleInit 1, NOPAD
        score(0) = 0: score(1) = 0
        BallReset
    CASE STSERVE
        BallReset
        clock = SERVEFRAMES
    CASE STPLAY
        BallServe serveDir
    CASE STPOINT
        clock = POINTFRAMES
        flash = 10
        shake = 16
        Effect SNDPOINT, CHSCORE, .8, 0
    CASE STOVER
        Effect SNDOVER, CHSCORE, .8, 0
    END SELECT
    state = nextState
END SUB
```

and the frame's update is a `SELECT CASE` on the state:

```basic
SUB GameUpdate
    SELECT CASE state
    CASE STTITLE: UpdateTitle
    CASE STSERVE: UpdateServe
    CASE STPLAY: UpdatePlay
    CASE STPOINT: UpdatePoint
    CASE STPAUSED
        ' straight back, not through ChangeState: that would set the state up again (a new serve)
        IF StartPressed THEN state = pausedFrom
    CASE STOVER
        IF PADPRESSED(BSTART) THEN ChangeState STTITLE
    END SELECT
END SUB
```

The pause remembers where it came from (`pausedFrom`). Going back sets `state` directly instead of calling `ChangeState`, because `ChangeState STPLAY` serves a new ball: a rally paused at its eleventh hit would come back as a slow new serve. The ball carries on exactly where it stopped, and a paused serve keeps its clock. The title screen's menu reads its labels and player counts from `DATA`:

```basic
DIM SHARED menuLabel$(2), menuPlayers(2) AS INTEGER
FOR n = 0 TO 2
    READ menuLabel$(n), menuPlayers(n)
NEXT
DATA "1 PLAYER", 1, "2 PLAYERS", 2, "DEMO", 0
```

### Who plays a paddle

A paddle's `gamepad` field is 0 or 1 for a human, or `NOPAD` for the computer, set when a match starts from the menu's choice:

```basic
SUB NewMatch
    players = menuPlayers(menu)
    IF players >= 1 THEN PaddleInit 0, 0 ELSE PaddleInit 0, NOPAD
    IF players = 2 THEN PaddleInit 1, 1 ELSE PaddleInit 1, NOPAD
    ...
END SUB
```

and one procedure moves a paddle whoever plays it:

```basic
SUB PaddleUpdate (i)
    g = paddle(i).gamepad
    IF g = NOPAD THEN
        dy! = CpuSteer!(i)
    ELSE
        dy! = (PAD(BUP, g) - PAD(BDOWN, g)) * PADDLESPEED    ' PAD is -1 while held
    END IF
    paddle(i).y = Clamp!(paddle(i).y + dy!, FIELDTOP + PADDLEH \ 2, FIELDBOTTOM - PADDLEH \ 2)
END SUB
```

The rest of the game never asks who is playing. The demo is the same game with two `NOPAD`s.

### The computer player

A computer that moves its paddle to the ball's height every frame never misses. This one is made to play like a person, badly in the right ways:

- it **reacts late**: `CPUREACTION`, 14 frames, after the ball turns towards it;
- it **aims with an error** of up to 22 pixels, and only re-aims every 8 frames;
- one return in seven it **blunders**, aiming most of a paddle away;
- it is **slower** than a human: 4.4 pixels a frame against 6, so a steep fast ball can beat it.

```basic
FUNCTION CpuSteer! (i)
    IF ball.vx * Direction(i) >= 0 THEN
        ' the ball is going away: wait in the middle, and be slow to notice the next ball
        paddle(i).target = MIDY
        paddle(i).delay = CPUREACTION
        paddle(i).incoming = 0
    ELSE
        IF NOT paddle(i).incoming THEN
            ' the ball has just turned towards us: decide, for this return, whether to blunder
            paddle(i).blunder = 0
            IF RandomRange(0, CPUBLUNDER - 1) = 0 THEN
                paddle(i).blunder = (RandomRange(0, 1) * 2 - 1) * PADDLEH * .8
            END IF
            paddle(i).think = 0
        END IF
        paddle(i).incoming = -1

        IF paddle(i).delay > 0 THEN
            paddle(i).delay = paddle(i).delay - 1
        ELSE
            paddle(i).think = paddle(i).think - 1
            IF paddle(i).think <= 0 THEN
                ' aim again at the ball's height, with an error
                paddle(i).target = ball.y + paddle(i).blunder + RandomRange(-CPUAIMERROR, CPUAIMERROR)
                paddle(i).think = CPUTHINK
            END IF
        END IF
    END IF

    distance! = paddle(i).target - paddle(i).y
    IF ABS(distance!) < CPUDEADZONE THEN
        CpuSteer! = 0
    ELSE
        CpuSteer! = Clamp!(distance!, -CPUSPEED, CPUSPEED)
    END IF
END FUNCTION
```

The `incoming` flag notices the moment the ball turns towards the paddle, which is when the blunder is decided, once per return. The flag is stored as -1, so `NOT paddle(i).incoming` works ([chapter 5](05-basic-on-vircon32.md#true-false-and-the-logical-operators)). The dead zone stops the paddle trembling around its target. Each of the six constants turns the difficulty up or down.

### Scoring and winning

```basic
' a point for side `side`: the other side receives the next serve
SUB ScorePoint (side)
    score(side) = score(side) + 1
    serveDir = Direction(side)              ' towards the one who lost the point
    IF score(side) >= WINSCORE THEN winner = side
    ChangeState STPOINT
END SUB
```

The point state runs its 90 frames either way, and at its end goes to the serve or, if there is a winner, to the game over screen. The game over screen also shows the longest rally of the match, counted by `HitPaddle`.

### Sound

Four sounds, three channels: each kind of sound has its own channel, so a new hit cuts the last one off rather than piling up, and the point and game-over sounds share one ([chapter 9](09-sound.md#a-channel-of-its-own)):

```basic
CONST SNDHIT = SOUNDFILE("assets/hit.wav")   ' the ball meets a paddle
CONST SNDWALL = SOUNDFILE("assets/wall.wav") ' the ball meets a wall
CONST SNDPOINT = SOUNDFILE("assets/point.wav") ' a point is scored
CONST SNDOVER = SOUNDFILE("assets/over.wav") ' the match is over
CONST CHHIT = 0, CHWALL = 1, CHSCORE = 2

' plays a sound on its own channel, restarting it there, a little higher or lower each time
SUB Effect (snd, channel, volume!, spread!)
    PLAYSOUND snd, channel, volume!, 1 + spread! * RandomSigned!
END SUB
```

The ball's update reports what happened (a wall, out at a side, or nothing) instead of playing the sound itself, so the ball's code knows nothing about sound:

```basic
    ev = BallUpdate
    IF ev = EVWALL THEN Effect SNDWALL, CHWALL, .6, .04
```

### The feel of a point: a flash and a shake

A point should be felt. For ten frames the screen flashes white, fading, and for sixteen frames everything is drawn a few pixels off, by an amount that dies away. Both are counters set by `ChangeState STPOINT` and counted down by the point state, and both are only drawing:

```basic
    viewX = 0: viewY = 0
    IF shake > 0 THEN
        viewX = RandomRange(-shake, shake) \ 3
        viewY = RandomRange(-shake, shake) \ 3
    END IF
    ...
    IF flash > 0 THEN FillRect 0, 0, 640, 360, RGBA(255, 255, 255, flash * 8)
```

For the shake to move everything, everything is drawn through two small procedures that add the offset:

```basic
' a sprite with the view offset (the shake) added
SUB PutSprite (n, x!, y!, tint&)
    SPRITE n, (x! + viewX, y! + viewY), , , , tint&
END SUB

' a solid rectangle w x h, with the view offset added; the colour may be translucent
SUB FillRect (x, y, w, h, c&)
    LINE (x + viewX, y + viewY)-(x + viewX + w - 1, y + viewY + h - 1), c&, BF
END SUB
```

### Drawing from the state

`GameDraw` draws what the state says and changes nothing in the game. The court and the paddles are drawn in every state; the title adds the menu, play adds the ball (blinking while it waits to be served), and pause and game over draw a translucent black box over everything with their words on top:

```basic
    IF state = STPAUSED THEN
        FillRect 0, 0, 640, 360, RGBA(0, 0, 0, 140)
        TextCentered 150, "PAUSED", 4, colText
        TextCentered 220, "START to resume", 1, colText
    ELSEIF state = STOVER THEN
        ...
```

`TextCentered` is the helper of [chapter 7](07-graphics.md#text): `DRAWTEXT` at the width of the text, times its scale, from the middle.

## Does it really play?

`v32sim` plays a demo match without a human: UP on the title moves the menu to DEMO (it wraps round), and START begins. The computer plays both sides to the end, which takes a little over 7,000 frames, about two minutes:

```sh
$ v32sim -r -q --fast --max-frames=8000 --input='UP@20,START@40-41' \
      --frame-stats=fs.csv --screenshot-at=8000 --screenshot-file=pong-%d.png bin/pong.v32
```

![The game over screen: LEFT WINS! and LONGEST RALLY: 11, over the dimmed court with the score 7 to 6](images/ch10-over.png)

The match in this run ends 7 to 6, with a longest rally of 11 hits. Both sides miss, which is what the computer's handicaps are for: with them set to zero it would never miss, and the match would never end.

For two humans, `--input` and `--input2` script both gamepads.

## What it costs

From the frame statistics of that run (8,000 frames, a whole demo match):

| | CPU per frame |
|---|---|
| mean | 3.5% |
| 95% of frames under | 4.3% |
| worst, after the start | 5.3% |
| the start (frame 2) | 76% |

The start is the one heavy frame: it defines the sprites, sets up the menu and draws the first picture. After that, the frames are almost all waiting: the ball and two paddles are a few dozen lines of float arithmetic, and the picture is about twenty sprites and boxes.

## Build it and run it

```sh
$ cd examples/pong
$ python3 make_assets.py                                            # assets/ (already there)
$ V32BASIC pong.bas -o obj/pong.vbin --rom-xml=obj/pong.xml && ./Make.sh
$ Vircon32 bin/pong.v32
```

UP and DOWN choose on the title, START plays and pauses. Player 1 is gamepad 1 on the left, player 2 gamepad 2 on the right.

## Ideas to extend it

- **Difficulty levels.** Put the six computer constants in arrays and pick a row from a second menu.
- **Spin.** Add some of the paddle's own speed to the ball's vertical speed when it is hit.
- **Two-digit scores.** Draw a score of 10 or more as two digits, and play to 11.
- **A tunnelling test.** Raise `BALLMAX` past 28 and watch balls pass through paddles; then test the ball's path between two frames instead of its position.
- **Save the longest rally** on the memory card, as Snake saves its scores ([chapter 11](11-tutorial-snake.md#the-memory-card)).

---

← [9. Sound](09-sound.md) · [Index](README.md) · [11. Tutorial: Snake](11-tutorial-snake.md) →
