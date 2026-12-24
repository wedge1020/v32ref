' pong.bas -- Pong in V32BASIC: the finished game of chapter 10.
'
'   title      UP / DOWN choose 1 player, 2 players or a demo (computer against computer); START plays
'   serve      the ball waits in the middle for a moment, then goes to the side that lost the last point
'   play       the d-pad moves the paddle; where the ball meets it decides the angle; every hit speeds it up
'   point      a short freeze with a flash and a shake; the score changes
'   paused     START pauses and resumes
'   game over  the first side to WINSCORE wins; START returns to the title
'
' Player 1 plays the left paddle with gamepad 1, player 2 the right paddle with gamepad 2. Any paddle
' without a human is played by the computer.
'$TITLE: 'Pong'
'$VERSION: '1.0'

' ------------------------------------------------------------------------------------- constants

CONST WALLH = 12                    ' thickness of the top and bottom walls
CONST FIELDTOP = 12                 ' the ball bounces between these two lines
CONST FIELDBOTTOM = 348
CONST MIDX = 320, MIDY = 180        ' the middle of the court

CONST PADDLEW = 12, PADDLEH = 72
CONST PADDLEMARGIN = 28             ' from the screen's edge to the paddle's face
CONST PADDLESPEED = 6               ' pixels per frame for a human
CONST BALLSIZE = 16, BALLR = 8

CONST SERVESPEED = 5                ' the ball's speed at the start of a rally
CONST BALLACCEL = .5                ' added to it by every paddle hit
CONST BALLMAX = 12                  ' and the most it can reach
CONST MAXANGLE = 1.0472             ' 60 degrees, in radians

CONST CPUSPEED = 4.4                ' the computer's top speed: slower than a human's
CONST CPUREACTION = 14              ' frames before it reacts to a ball coming at it
CONST CPUTHINK = 8                  ' frames between two changes of its aim
CONST CPUAIMERROR = 22              ' its aim is off by up to this many pixels
CONST CPUBLUNDER = 7                ' 1 in 7 returns it aims badly on purpose
CONST CPUDEADZONE = 4               ' close enough: it stops chasing

CONST WINSCORE = 7                  ' a single digit: the score is drawn with one glyph
CONST SERVEFRAMES = 75, POINTFRAMES = 90
CONST NOPAD = -1                    ' the gamepad of a paddle the computer plays

' the gamepad buttons, as PAD and PADPRESSED number them
CONST BUP = 2, BDOWN = 3, BA = 4, BSTART = 10

' the states of the game
CONST STTITLE = 0, STSERVE = 1, STPLAY = 2, STPOINT = 3, STPAUSED = 4, STOVER = 5

' what happened to the ball in one update
CONST EVNONE = 0, EVWALL = 1, EVOUTLEFT = 2, EVOUTRIGHT = 3

' ------------------------------------------------------------------------------------- assets

CONST SHEET = TEXTURE("assets/pong.png")     ' 320 x 128, all white: the tint paints it
CONST SNDHIT = SOUNDFILE("assets/hit.wav")   ' the ball meets a paddle
CONST SNDWALL = SOUNDFILE("assets/wall.wav") ' the ball meets a wall
CONST SNDPOINT = SOUNDFILE("assets/point.wav") ' a point is scored
CONST SNDOVER = SOUNDFILE("assets/over.wav") ' the match is over

' the sprites: a paddle and the ball are placed by their centres, the rest by their top left corners
CONST SPPADDLE = 0, SPBALL = 1, SPNET = 2, SPDIGIT = 10
SPRITEDEF SPPADDLE, SHEET, (0, 0)-(11, 71), (6, 36)
SPRITEDEF SPBALL, SHEET, (16, 0)-(31, 15), (8, 8)
SPRITEDEF SPNET, SHEET, (40, 0)-(43, 15)
FOR n = 0 TO 9
    SPRITEDEF SPDIGIT + n, SHEET, (n * 32, 80)-(n * 32 + 31, 127)
NEXT

' every kind of sound has its own channel, so that one never cuts another
CONST CHHIT = 0, CHWALL = 1, CHSCORE = 2

' ------------------------------------------------------------------------------------- types

' a paddle: its centre, the gamepad that steers it, and the computer's memory when there is none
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

' the ball: centre, velocity in pixels per frame, and how fast it is meant to go
TYPE BallT
    x AS SINGLE
    y AS SINGLE
    vx AS SINGLE
    vy AS SINGLE
    speed AS SINGLE         ' the length of (vx, vy)
    hits AS INTEGER         ' paddle hits in this rally
END TYPE

' ------------------------------------------------------------------------------------- the game

DIM SHARED paddle(1) AS PaddleT     ' 0 is the left paddle, 1 the right one
DIM SHARED ball AS BallT
DIM SHARED score(1) AS INTEGER
DIM SHARED state AS INTEGER, pausedFrom AS INTEGER
DIM SHARED players AS INTEGER       ' humans in this match: 0 (a demo), 1 or 2
DIM SHARED menu AS INTEGER          ' the title screen's choice
DIM SHARED clock AS INTEGER         ' frames left of a serve or a point
DIM SHARED serveDir AS INTEGER      ' +1: the next ball goes right, -1: left
DIM SHARED winner AS INTEGER        ' 0 or 1 once the match is decided, -1 before
DIM SHARED bestRally AS INTEGER     ' the longest rally of the match, in hits
DIM SHARED flash AS INTEGER         ' frames left of the white flash after a point
DIM SHARED shake AS INTEGER         ' frames left of the shake after a point
DIM SHARED viewX AS INTEGER, viewY AS INTEGER   ' everything drawn is moved by this much

' the choices of the title screen: the label and how many humans each means
DIM SHARED menuLabel$(2), menuPlayers(2) AS INTEGER
FOR n = 0 TO 2
    READ menuLabel$(n), menuPlayers(n)
NEXT
DATA "1 PLAYER", 1, "2 PLAYERS", 2, "DEMO", 0

' the colours
DIM SHARED colWall AS LONG, colNet AS LONG, colLeft AS LONG, colRight AS LONG, colText AS LONG
colWall = RGB(70, 90, 150)
colNet = RGB(60, 72, 110)
colLeft = RGB(120, 210, 255)
colRight = RGB(255, 170, 90)
colText = RGB(230, 235, 255)
COLOR , RGB(12, 16, 32)             ' the background: CLS clears to it

ChangeState STTITLE
DO
    GameUpdate
    GameDraw
    VSYNC
LOOP

' ------------------------------------------------------------------------------------- helpers

' a random whole number from low to high, both included
FUNCTION RandomRange (low, high)
    RandomRange = low + INT(RND * (high - low + 1))
END FUNCTION

' a random number from -1 to 1
FUNCTION RandomSigned!
    RandomSigned! = RND * 2 - 1
END FUNCTION

FUNCTION Clamp! (value!, low!, high!)
    IF value! < low! THEN
        Clamp! = low!
    ELSEIF value! > high! THEN
        Clamp! = high!
    ELSE
        Clamp! = value!
    END IF
END FUNCTION

' plays a sound on its own channel, restarting it there, a little higher or lower each time
SUB Effect (snd, channel, volume!, spread!)
    PLAYSOUND snd, channel, volume!, 1 + spread! * RandomSigned!
END SUB

' ------------------------------------------------------------------------------------- paddles

' puts paddle i on its side of the court, in the middle; gamepad is its gamepad or NOPAD
SUB PaddleInit (i, gamepad)
    IF i = 0 THEN
        paddle(i).x = PADDLEMARGIN + PADDLEW \ 2
    ELSE
        paddle(i).x = 640 - PADDLEMARGIN - PADDLEW \ 2
    END IF
    paddle(i).y = MIDY
    paddle(i).gamepad = gamepad
    paddle(i).delay = CPUREACTION
    paddle(i).think = 0
    paddle(i).target = MIDY
    paddle(i).blunder = 0
    paddle(i).incoming = 0
END SUB

' which way the ball must leave paddle i: +1 for the left one (to the right), -1 for the right one
FUNCTION Direction (i)
    IF i = 0 THEN Direction = 1 ELSE Direction = -1
END FUNCTION

' how far the computer wants paddle i to move this frame
' It is slow on purpose: it reacts late, aims with an error, sometimes aims badly, and cannot outrun
' a fast steep ball, because its speed is capped.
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

' moves paddle i for one frame, by whoever plays it, but never into the walls
SUB PaddleUpdate (i)
    g = paddle(i).gamepad
    IF g = NOPAD THEN
        dy! = CpuSteer!(i)
    ELSE
        dy! = (PAD(BUP, g) - PAD(BDOWN, g)) * PADDLESPEED    ' PAD is -1 while held
    END IF
    paddle(i).y = Clamp!(paddle(i).y + dy!, FIELDTOP + PADDLEH \ 2, FIELDBOTTOM - PADDLEH \ 2)
END SUB

' ------------------------------------------------------------------------------------- the ball

' puts the ball in the middle, still, ready for a serve
SUB BallReset
    ball.x = MIDX: ball.y = MIDY
    ball.vx = 0: ball.vy = 0
    ball.speed = SERVESPEED
    ball.hits = 0
END SUB

' sets the ball going, towards dir (+1 right, -1 left), at a slight random angle
SUB BallServe (dir)
    angle! = RandomSigned! * .35            ' about 20 degrees either way
    ball.speed = SERVESPEED
    ball.hits = 0
    ball.vx = dir * ball.speed * COS(angle!)
    ball.vy = ball.speed * SIN(angle!)
END SUB

' moves the ball one frame and bounces it off the top and bottom walls; says what happened
FUNCTION BallUpdate
    ev = EVNONE
    ball.x = ball.x + ball.vx
    ball.y = ball.y + ball.vy

    IF ball.y - BALLR < FIELDTOP THEN
        ball.y = FIELDTOP + BALLR           ' back inside, so that it cannot stick in the wall
        ball.vy = -ball.vy
        ev = EVWALL
    ELSEIF ball.y + BALLR > FIELDBOTTOM THEN
        ball.y = FIELDBOTTOM - BALLR
        ball.vy = -ball.vy
        ev = EVWALL
    END IF

    IF ball.x < -BALLR THEN
        ev = EVOUTLEFT
    ELSEIF ball.x > 640 + BALLR THEN
        ev = EVOUTRIGHT
    END IF
    BallUpdate = ev
END FUNCTION

' does the ball meet paddle i? If so, bounces it: the further from the paddle's middle it lands,
' the steeper it leaves; and it is faster than before. -1 on a hit.
FUNCTION HitPaddle (i)
    HitPaddle = 0
    dir = Direction(i)
    halfW! = (PADDLEW + BALLSIZE) / 2       ' centres closer than this overlap sideways
    halfH! = (PADDLEH + BALLSIZE) / 2       ' and than this overlap up and down

    ' only a ball that is coming at the paddle, and whose centre is still in front of it
    IF ball.vx * dir >= 0 THEN EXIT FUNCTION
    IF (ball.x - paddle(i).x) * dir < 0 THEN EXIT FUNCTION

    ' the two rectangles overlap if the centres are closer than the half sizes added together
    IF ABS(ball.x - paddle(i).x) > halfW! OR ABS(ball.y - paddle(i).y) > halfH! THEN EXIT FUNCTION

    ' where on the paddle: -1 at the top edge, 0 in the middle, +1 at the bottom edge
    offset! = (ball.y - paddle(i).y) / halfH!
    angle! = offset! * MAXANGLE

    ball.speed = ball.speed + BALLACCEL
    IF ball.speed > BALLMAX THEN ball.speed = BALLMAX
    ball.vx = dir * ball.speed * COS(angle!)
    ball.vy = ball.speed * SIN(angle!)
    ball.x = paddle(i).x + dir * halfW!     ' out of the paddle, onto its face
    ball.hits = ball.hits + 1
    HitPaddle = -1
END FUNCTION

' ------------------------------------------------------------------------------------- states

' every change of state goes through here, so entering a state has one place to set things up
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

' starts a match with the humans the title screen chose
SUB NewMatch
    players = menuPlayers(menu)
    IF players >= 1 THEN PaddleInit 0, 0 ELSE PaddleInit 0, NOPAD
    IF players = 2 THEN PaddleInit 1, 1 ELSE PaddleInit 1, NOPAD
    score(0) = 0: score(1) = 0
    winner = -1
    bestRally = 0
    serveDir = RandomRange(0, 1) * 2 - 1
    ChangeState STSERVE
END SUB

' a point for side `side`: the other side receives the next serve
SUB ScorePoint (side)
    score(side) = score(side) + 1
    serveDir = Direction(side)              ' towards the one who lost the point
    IF score(side) >= WINSCORE THEN winner = side
    ChangeState STPOINT
END SUB

' did a human ask for the pause? Gamepad 1's START always does; gamepad 2's only with two players.
FUNCTION StartPressed
    StartPressed = PADPRESSED(BSTART, 0) OR (players = 2 AND PADPRESSED(BSTART, 1))
END FUNCTION

SUB UpdateTitle
    IF PADPRESSED(BUP) THEN menu = (menu + 2) MOD 3
    IF PADPRESSED(BDOWN) THEN menu = (menu + 1) MOD 3
    IF PADPRESSED(BSTART) OR PADPRESSED(BA) THEN
        RANDOMIZE FRAMES                    ' a different match each time
        NewMatch
    END IF
END SUB

SUB UpdateServe
    PaddleUpdate 0: PaddleUpdate 1
    IF StartPressed THEN
        pausedFrom = STSERVE
        ChangeState STPAUSED
    ELSE
        clock = clock - 1
        IF clock <= 0 THEN ChangeState STPLAY
    END IF
END SUB

SUB UpdatePlay
    PaddleUpdate 0: PaddleUpdate 1

    ev = BallUpdate
    IF ev = EVWALL THEN Effect SNDWALL, CHWALL, .6, .04

    FOR i = 0 TO 1
        IF HitPaddle(i) THEN
            Effect SNDHIT, CHHIT, .7, .06
            IF ball.hits > bestRally THEN bestRally = ball.hits
        END IF
    NEXT

    IF ev = EVOUTLEFT THEN
        ScorePoint 1
    ELSEIF ev = EVOUTRIGHT THEN
        ScorePoint 0
    ELSEIF StartPressed THEN
        pausedFrom = STPLAY
        ChangeState STPAUSED
    END IF
END SUB

SUB UpdatePoint
    ' the paddles still move, so that the court does not freeze under the player's hands
    PaddleUpdate 0: PaddleUpdate 1
    IF flash > 0 THEN flash = flash - 1
    IF shake > 0 THEN shake = shake - 1
    clock = clock - 1
    IF clock <= 0 THEN
        IF winner >= 0 THEN ChangeState STOVER ELSE ChangeState STSERVE
    END IF
END SUB

' one frame of the game: do what the current state says (draws nothing)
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

' ------------------------------------------------------------------------------------- drawing

' a sprite with the view offset (the shake) added
SUB PutSprite (n, x!, y!, tint&)
    SPRITE n, (x! + viewX, y! + viewY), , , , tint&
END SUB

' a solid rectangle w x h, with the view offset added; the colour may be translucent
SUB FillRect (x, y, w, h, c&)
    LINE (x + viewX, y + viewY)-(x + viewX + w - 1, y + viewY + h - 1), c&, BF
END SUB

' text in the console's font, enlarged scale times, centred on the screen at height y
SUB TextCentered (y, t$, scale, c&)
    DRAWTEXT ((640 - LEN(t$) * 10 * scale) \ 2, y), t$, scale, c&
END SUB

' the walls and the dashed net
SUB DrawCourt
    FillRect 0, 0, 640, WALLH, colWall
    FillRect 0, FIELDBOTTOM, 640, WALLH, colWall
    FOR y = FIELDTOP + 4 TO FIELDBOTTOM - 9 STEP 28
        PutSprite SPNET, MIDX - 2, y, colNet
    NEXT
END SUB

' the court, the paddles and the scores: what every state but the title shows
SUB DrawField
    DrawCourt
    PutSprite SPDIGIT + score(0), MIDX - 90 - 16, FIELDTOP + 14, colLeft
    PutSprite SPDIGIT + score(1), MIDX + 90 - 16, FIELDTOP + 14, colRight
    PutSprite SPPADDLE, paddle(0).x, paddle(0).y, colLeft
    PutSprite SPPADDLE, paddle(1).x, paddle(1).y, colRight
END SUB

' the name of a side in the messages
FUNCTION SideName$ (side)
    IF players = 1 THEN
        IF side = 0 THEN SideName$ = "YOU" ELSE SideName$ = "CPU"
    ELSE
        IF side = 0 THEN SideName$ = "LEFT" ELSE SideName$ = "RIGHT"
    END IF
END FUNCTION

' the whole picture of the current state (changes nothing in the game)
SUB GameDraw
    ' the shake: while it lasts, everything is drawn a few pixels off, by an amount that dies away
    viewX = 0: viewY = 0
    IF shake > 0 THEN
        viewX = RandomRange(-shake, shake) \ 3
        viewY = RandomRange(-shake, shake) \ 3
    END IF

    CLS
    IF state = STTITLE THEN
        DrawCourt
        PutSprite SPPADDLE, paddle(0).x, paddle(0).y, colLeft
        PutSprite SPPADDLE, paddle(1).x, paddle(1).y, colRight
        TextCentered 50, "PONG", 6, colText
        FOR i = 0 TO 2
            IF i = menu THEN c& = colLeft ELSE c& = colNet
            TextCentered 176 + i * 42, menuLabel$(i), 2, c&
        NEXT
        IF (FRAMES \ 30) MOD 2 = 0 THEN TextCentered 322, "UP / DOWN choose, START plays", 1, colText
    ELSE
        DrawField
        ' the ball is hidden while a point is shown, and blinks while it waits to be served
        IF state = STPLAY OR state = STPAUSED OR (state = STSERVE AND (clock \ 8) MOD 2 = 0) THEN
            PutSprite SPBALL, ball.x, ball.y, RGB(255, 255, 255)
        END IF
    END IF

    IF state = STPAUSED THEN
        FillRect 0, 0, 640, 360, RGBA(0, 0, 0, 140)
        TextCentered 150, "PAUSED", 4, colText
        TextCentered 220, "START to resume", 1, colText
    ELSEIF state = STOVER THEN
        FillRect 0, 0, 640, 360, RGBA(0, 0, 0, 140)
        IF players = 1 AND winner = 0 THEN
            t$ = "YOU WIN!"
        ELSE
            t$ = SideName$(winner) + " WINS!"
        END IF
        TextCentered 120, t$, 4, colText
        TextCentered 200, "LONGEST RALLY:" + STR$(bestRally), 2, colText
        TextCentered 250, "START: title", 1, colText
    END IF

    ' the flash after a point: white, fading over its ten frames
    IF flash > 0 THEN FillRect 0, 0, 640, 360, RGBA(255, 255, 255, flash * 8)
END SUB
