' pong2.bas -- step 2 of chapter 10: a ball, the bounces and the score, for two players.
' Gamepad 1 moves the left paddle, gamepad 2 the right one.
'$TITLE: 'Pong step 2'

CONST WALLH = 12, FIELDTOP = 12, FIELDBOTTOM = 348
CONST MIDX = 320, MIDY = 180
CONST PADDLEW = 12, PADDLEH = 72, PADDLEMARGIN = 28, PADDLESPEED = 6
CONST BALLSIZE = 16, BALLR = 8
CONST SERVESPEED = 5, BALLACCEL = .5, BALLMAX = 12, MAXANGLE = 1.0472
CONST SERVEFRAMES = 75
CONST BUP = 2, BDOWN = 3

CONST SHEET = TEXTURE("assets/pong.png")
CONST SPPADDLE = 0, SPBALL = 1, SPNET = 2, SPDIGIT = 10
SPRITEDEF SPPADDLE, SHEET, (0, 0)-(11, 71), (6, 36)
SPRITEDEF SPBALL, SHEET, (16, 0)-(31, 15), (8, 8)
SPRITEDEF SPNET, SHEET, (40, 0)-(43, 15)
FOR n = 0 TO 9
    SPRITEDEF SPDIGIT + n, SHEET, (n * 32, 80)-(n * 32 + 31, 127)
NEXT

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

paddleX(0) = PADDLEMARGIN + PADDLEW \ 2
paddleX(1) = 640 - PADDLEMARGIN - PADDLEW \ 2
paddleY(0) = MIDY: paddleY(1) = MIDY
ServeFrom 1                             ' the first ball goes right

COLOR , RGB(12, 16, 32)
DO
    ' ---- update
    FOR i = 0 TO 1
        MovePaddle i
    NEXT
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

    ' ---- draw
    CLS
    LINE (0, 0)-(639, WALLH - 1), RGB(70, 90, 150), BF
    LINE (0, FIELDBOTTOM)-(639, 359), RGB(70, 90, 150), BF
    FOR y = FIELDTOP + 4 TO FIELDBOTTOM - 9 STEP 28
        SPRITE SPNET, (MIDX - 2, y), , , , RGB(60, 72, 110)
    NEXT
    SPRITE SPDIGIT + score(0), (MIDX - 106, FIELDTOP + 14), , , , RGB(120, 210, 255)
    SPRITE SPDIGIT + score(1), (MIDX + 74, FIELDTOP + 14), , , , RGB(255, 170, 90)
    SPRITE SPPADDLE, (paddleX(0), paddleY(0)), , , , RGB(120, 210, 255)
    SPRITE SPPADDLE, (paddleX(1), paddleY(1)), , , , RGB(255, 170, 90)
    SPRITE SPBALL, (ball.x, ball.y)
    VSYNC
LOOP

' moves paddle i by the d-pad of gamepad i, but never into the walls
SUB MovePaddle (i)
    y! = paddleY(i) + (PAD(BUP, i) - PAD(BDOWN, i)) * PADDLESPEED
    IF y! < FIELDTOP + PADDLEH \ 2 THEN y! = FIELDTOP + PADDLEH \ 2
    IF y! > FIELDBOTTOM - PADDLEH \ 2 THEN y! = FIELDBOTTOM - PADDLEH \ 2
    paddleY(i) = y!
END SUB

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
