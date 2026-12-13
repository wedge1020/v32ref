' loop.bas -- chapter 6: the frame loop, timers counted in frames, random numbers and a state machine.
'
'   title     START begins
'   play      catch the square with the d-pad before the 10-second clock runs out; START pauses
'   over      the score; START returns to the title
'$TITLE: 'Frame loop'
DEFINT A-Z

CONST FPS = 60                      ' the console draws 60 frames a second
CONST PLAYSECONDS = 10
CONST STTITLE = 0, STPLAY = 1, STPAUSED = 2, STOVER = 3
CONST BLEFT = 0, BRIGHT = 1, BUP = 2, BDOWN = 3, BSTART = 10
CONST SIZE = 24, SPEED = 4

DIM SHARED state, clock, score, frame
DIM SHARED px, py, tx, ty           ' the player and the target
DIM SHARED colPlayer, colTarget, colDim
colPlayer = RGB(90, 200, 255)
colTarget = RGB(255, 200, 60)
colDim = RGB(140, 140, 160)

RANDOMIZE TIMER                     ' a different game each time the cartridge starts
ChangeState STTITLE
DO
    Update                          ' everything that changes, and nothing that draws ...
    Draw                            ' ... then everything that draws, and nothing that changes
    VSYNC                           ' show the frame; wait for the next one
    frame = frame + 1
LOOP

' every change of state goes through here, so that each state is set up in one place
SUB ChangeState (nextState)
    IF nextState = STPLAY THEN
        clock = PLAYSECONDS * FPS   ' a timer is a number of frames that counts down
        score = 0
        px = 320: py = 180
        NewTarget
    END IF
    state = nextState
END SUB

' the target somewhere new: RND is 0 up to (not including) 1
SUB NewTarget
    tx = INT(RND * (640 - SIZE))
    ty = INT(RND * (360 - SIZE - 40)) + 40
END SUB

SUB Update
    SELECT CASE state
    CASE STTITLE
        IF PADPRESSED(BSTART) THEN ChangeState STPLAY
    CASE STPLAY
        IF PADPRESSED(BSTART) THEN state = STPAUSED: EXIT SUB
        px = px + SPEED * (PAD(BLEFT) - PAD(BRIGHT))    ' PAD is -1 while held
        py = py + SPEED * (PAD(BUP) - PAD(BDOWN))
        px = Clamp(px, 0, 640 - SIZE)
        py = Clamp(py, 40, 360 - SIZE)
        IF ABS(px - tx) < SIZE AND ABS(py - ty) < SIZE THEN score = score + 1: NewTarget
        clock = clock - 1
        IF clock = 0 THEN ChangeState STOVER
    CASE STPAUSED
        IF PADPRESSED(BSTART) THEN state = STPLAY
    CASE STOVER
        IF PADPRESSED(BSTART) THEN ChangeState STTITLE
    END SELECT
END SUB

FUNCTION Clamp (v, low, high)
    IF v < low THEN v = low
    IF v > high THEN v = high
    Clamp = v
END FUNCTION

SUB Centered (y, t$, scale, c)
    DRAWTEXT ((640 - LEN(t$) * 10 * scale) \ 2, y), t$, scale, c
END SUB

SUB Draw
    CLS
    SELECT CASE state
    CASE STTITLE
        Centered 120, "CATCH", 4, colTarget
        IF (frame \ 30) MOD 2 = 0 THEN Centered 220, "PRESS START", 1, colDim   ' blinks: 30 frames on, 30 off
    CASE STPLAY, STPAUSED
        LINE (tx, ty)-(tx + SIZE - 1, ty + SIZE - 1), colTarget, BF
        LINE (px, py)-(px + SIZE - 1, py + SIZE - 1), colPlayer, BF
        DRAWTEXT (10, 8), "SCORE" + STR$(score)
        DRAWTEXT (530, 8), "TIME" + STR$((clock + FPS - 1) \ FPS)   ' seconds left, rounded up
        IF state = STPAUSED THEN Centered 170, "PAUSED", 2, colDim
    CASE STOVER
        Centered 120, "TIME!", 4, colTarget
        Centered 200, "YOU CAUGHT" + STR$(score), 1, colPlayer
        Centered 240, "PRESS START", 1, colDim
    END SELECT
END SUB
