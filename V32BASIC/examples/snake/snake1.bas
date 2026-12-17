' snake1.bas -- step 1 of chapter 11: the grid, the snake as a ring buffer, and steering.
'
' The snake moves one cell every STEPFRAMES frames. The d-pad steers it (a turn is queued, a reversal
' is refused); A makes it grow by one cell, which is the only way to see it grow before there is food.
' A wall ends nothing yet: the snake simply starts again.
'$TITLE: 'snake1'
DEFINT A-Z

CONST CELL = 20                     ' a cell is 20 x 20 pixels
CONST GRIDW = 32, GRIDH = 17        ' 640 x 340 pixels, below a 20-pixel strip for the text
CONST BOARDX = 0, BOARDY = 20       ' where cell (0, 0) starts on the screen
CONST MAXLEN = GRIDW * GRIDH        ' the longest a snake can ever be: it fills the board
CONST QUEUELEN = 2                  ' turns that can wait for the next step
CONST STEPFRAMES = 10               ' frames per step, for now a constant
CONST HALFPI! = 1.5707963

CONST HEADR = 170, HEADG = 255, HEADB = 120
CONST TAILR = 40, TAILG = 150, TAILB = 90

CONST BLEFT = 0, BRIGHT = 1, BUP = 2, BDOWN = 3, BA = 4
CONST DRIGHT = 0, DDOWN = 1, DLEFT = 2, DUP = 3

CONST SHEET = TEXTURE("assets/snake.png")
CONST SPHEAD = 0, SPBODY = 1, SPTAIL = 2
SPRITEDEF SPHEAD, SHEET, (0, 0)-(19, 19), (10, 10)
SPRITEDEF SPBODY, SHEET, (24, 0)-(43, 19), (10, 10)
SPRITEDEF SPTAIL, SHEET, (48, 0)-(67, 19), (10, 10)

' the snake: a ring of cells, the direction it is going, the turns waiting and the growth it is owed
DIM SHARED cellX(MAXLEN - 1), cellY(MAXLEN - 1)
DIM SHARED head, snakeLen, heading, queue(QUEUELEN - 1), queued, grow
DIM SHARED clock

' the steps of the four directions, and the buttons that ask for them
DIM SHARED dirDX(3), dirDY(3), dirButton(3)
FOR d = 0 TO 3
    READ dirDX(d), dirDY(d), dirButton(d)
NEXT
DATA 1, 0, 1,   0, 1, 3,   -1, 0, 0,   0, -1, 2

DIM SHARED colBoard, colBorder, colHead
colBoard = RGB(22, 34, 26)
colBorder = RGB(70, 110, 80)
colHead = RGB(HEADR, HEADG, HEADB)

SnakeInit
DO
    Update
    CLS
    DrawBoard
    DrawSnake
    DRAWTEXT (8, 0), "D-PAD STEERS   A GROWS   LENGTH" + STR$(snakeLen)
    VSYNC
LOOP

' the index in the ring of the snake's i-th cell, counted from the tail: 0 is the tail
FUNCTION SnakeIndex (i)
    SnakeIndex = (head - snakeLen + 1 + i + MAXLEN) MOD MAXLEN
END FUNCTION

' a snake of three cells in the middle of the board, going right
SUB SnakeInit
    snakeLen = 3
    head = 2
    FOR i = 0 TO 2
        cellX(i) = GRIDW \ 2 - 2 + i
        cellY(i) = GRIDH \ 2
    NEXT
    heading = DRIGHT
    queued = 0
    grow = 0
END SUB

' asks for a turn: it is compared with the direction the snake will have when it gets there
SUB SnakeTurn (d)
    IF queued > 0 THEN last = queue(queued - 1) ELSE last = heading
    IF d = last OR d = (last + 2) MOD 4 THEN EXIT SUB   ' no change, or a reversal: both ignored
    IF queued < QUEUELEN THEN
        queue(queued) = d
        queued = queued + 1
    END IF
END SUB

' moves the snake one cell; 0 if a wall is in the way
FUNCTION SnakeStep
    IF queued > 0 THEN
        heading = queue(0)
        queue(0) = queue(1)
        queued = queued - 1
    END IF
    nx = cellX(head) + dirDX(heading)
    ny = cellY(head) + dirDY(heading)
    SnakeStep = 0
    IF nx < 0 OR nx >= GRIDW OR ny < 0 OR ny >= GRIDH THEN EXIT FUNCTION

    ' the head moves on one place in the ring; the tail's place is left behind ...
    head = (head + 1) MOD MAXLEN
    cellX(head) = nx
    cellY(head) = ny
    IF grow > 0 THEN                            ' ... unless the snake is growing: then it keeps it
        grow = grow - 1
        snakeLen = snakeLen + 1
    END IF
    SnakeStep = -1
END FUNCTION

SUB Update
    FOR d = 0 TO 3
        IF PADPRESSED(dirButton(d)) THEN SnakeTurn d
    NEXT
    IF PADPRESSED(BA) THEN grow = grow + 1

    clock = clock - 1
    IF clock <= 0 THEN
        clock = STEPFRAMES
        IF NOT SnakeStep THEN SnakeInit         ' into the wall: start again
    END IF
END SUB

' a sprite at the centre of a cell, turned by an angle, in a colour
SUB PutCell (n, x, y, angle!, c)
    SPRITE n, (BOARDX + x * CELL + CELL \ 2, BOARDY + y * CELL + CELL \ 2), , , angle!, c
END SUB

' the direction of the step from one cell to the next
FUNCTION StepDir (ax, ay, bx, by)
    FOR d = 0 TO 3
        IF dirDX(d) = bx - ax AND dirDY(d) = by - ay THEN StepDir = d
    NEXT
END FUNCTION

' the snake from the tail to the head, shading from the tail's colour to the head's
SUB DrawSnake
    n = snakeLen
    FOR i = 0 TO n - 1
        k = SnakeIndex(i)
        c = RGB(TAILR + (HEADR - TAILR) * i \ n, TAILG + (HEADG - TAILG) * i \ n, TAILB + (HEADB - TAILB) * i \ n)
        IF i = n - 1 THEN
            PutCell SPHEAD, cellX(k), cellY(k), heading * HALFPI!, colHead
        ELSEIF i = 0 THEN
            k1 = SnakeIndex(1)                  ' the tail points away from the cell in front of it
            PutCell SPTAIL, cellX(k), cellY(k), StepDir(cellX(k1), cellY(k1), cellX(k), cellY(k)) * HALFPI!, c
        ELSE
            PutCell SPBODY, cellX(k), cellY(k), 0, c
        END IF
    NEXT
END SUB

' the board: a frame and a dark field
SUB DrawBoard
    LINE (BOARDX - 2, BOARDY - 2)-(BOARDX + GRIDW * CELL + 1, BOARDY + GRIDH * CELL + 1), colBorder, BF
    LINE (BOARDX, BOARDY)-(BOARDX + GRIDW * CELL - 1, BOARDY + GRIDH * CELL - 1), colBoard, BF
END SUB
