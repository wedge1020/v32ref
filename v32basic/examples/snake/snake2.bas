' snake2.bas -- step 2 of chapter 11: step 1 plus an occupancy grid, food, growth, the score and speed.
'
' The snake eats the food (an apple on a free cell), grows, scores and speeds up. A wall or its own body
' ends nothing yet: the snake simply starts again.
'$TITLE: 'snake2'
DEFINT A-Z

CONST CELL = 20                     ' a cell is 20 x 20 pixels
CONST GRIDW = 32, GRIDH = 17        ' 640 x 340 pixels, below a 20-pixel strip for the text
CONST BOARDX = 0, BOARDY = 20       ' where cell (0, 0) starts on the screen
CONST MAXLEN = GRIDW * GRIDH        ' the longest a snake can ever be: it fills the board
CONST QUEUELEN = 2                  ' turns that can wait for the next step
CONST WRAPWALLS = 0                 ' 1: the board wraps round; 0: a wall kills
CONST STARTLENGTH = 3               ' cells of a new snake
CONST STEPSTART = 12                ' frames per step at the start: 5 steps a second
CONST STEPMIN = 5                   ' and the fewest it ever gets to: 12 steps a second
CONST FOODSPERLEVEL = 2             ' the snake gets a frame faster every this many apples
CONST GROWPERFOOD = 3               ' cells gained for each apple
CONST FOODPOINTS = 10               ' the score for an apple, plus the level
CONST HALFPI! = 1.5707963

CONST HEADR = 170, HEADG = 255, HEADB = 120
CONST TAILR = 40, TAILG = 150, TAILB = 90

CONST BLEFT = 0, BRIGHT = 1, BUP = 2, BDOWN = 3
CONST DRIGHT = 0, DDOWN = 1, DLEFT = 2, DUP = 3
CONST STEPMOVED = 0, STEPWALL = 1, STEPSELF = 2

CONST SHEET = TEXTURE("assets/snake.png")
CONST SPHEAD = 0, SPBODY = 1, SPTAIL = 2, SPFOOD = 3, SPDEAD = 4
SPRITEDEF SPHEAD, SHEET, (0, 0)-(19, 19), (10, 10)
SPRITEDEF SPBODY, SHEET, (24, 0)-(43, 19), (10, 10)
SPRITEDEF SPTAIL, SHEET, (48, 0)-(67, 19), (10, 10)
SPRITEDEF SPFOOD, SHEET, (72, 0)-(91, 19), (10, 10)
SPRITEDEF SPDEAD, SHEET, (0, 24)-(19, 43), (10, 10)    ' not used until the snake can die

' the snake: a ring of cells, the board as it covers it, the direction it is going, the turns waiting
' and the growth it is owed
DIM SHARED cellX(MAXLEN - 1), cellY(MAXLEN - 1)
DIM SHARED occupied(GRIDH - 1, GRIDW - 1)  ' 1 where a cell of the snake is
DIM SHARED head, snakeLen, heading, queue(QUEUELEN - 1), queued, grow
DIM SHARED foodX, foodY, score, foods, clock

DIM SHARED dirDX(3), dirDY(3), dirButton(3)
FOR d = 0 TO 3
    READ dirDX(d), dirDY(d), dirButton(d)
NEXT
DATA 1, 0, 1,   0, 1, 3,   -1, 0, 0,   0, -1, 2

DIM SHARED colBoard, colBorder, colHead, colTail, colDead, colWhite
colBoard = RGB(22, 34, 26)
colBorder = RGB(70, 110, 80)
colHead = RGB(HEADR, HEADG, HEADB)
colTail = RGB(TAILR, TAILG, TAILB)
colDead = RGB(230, 70, 60)
colWhite = RGB(255, 255, 255)

NewGame
DO
    Update
    CLS
    DrawBoard
    PutCell SPFOOD, foodX, foodY, 0, colWhite
    DrawSnake 0, 0
    DrawHud
    VSYNC
LOOP

' a new game: a short snake, a first apple, no score
SUB NewGame
    RANDOMIZE FRAMES
    SnakeInit
    placed = FoodPlace
    score = 0
    foods = 0
    clock = StepFrames(0)
END SUB

SUB Update
    FOR d = 0 TO 3
        IF PADPRESSED(dirButton(d)) THEN ok = SnakeTurn(d)
    NEXT

    clock = clock - 1
    IF clock > 0 THEN EXIT SUB
    clock = StepFrames(foods)

    IF SnakeStep <> STEPMOVED THEN
        NewGame                                 ' a wall or the body: start again
    ELSEIF cellX(head) = foodX AND cellY(head) = foodY THEN
        grow = grow + GROWPERFOOD
        foods = foods + 1
        score = score + FOODPOINTS + LevelOf(foods)
        IF NOT FoodPlace THEN NewGame           ' the board is full: the game is won; start again
    END IF
END SUB

' ------------------------------------------------------------------------------------- cells

' the cell one step from (x, y) in direction d, put in (nx, ny); wrapped round the board if it wraps
SUB CellAhead (x, y, d, nx, ny)
    nx = x + dirDX(d)
    ny = y + dirDY(d)
    IF WRAPWALLS THEN
        nx = (nx + GRIDW) MOD GRIDW
        ny = (ny + GRIDH) MOD GRIDH
    END IF
END SUB

' is the cell on the board?
FUNCTION Inside (x, y)
    Inside = x >= 0 AND x < GRIDW AND y >= 0 AND y < GRIDH
END FUNCTION

' ------------------------------------------------------------------------------------- the snake

' the index in the ring of the snake's i-th cell, counted from the tail: 0 is the tail, snakeLen - 1 the head
FUNCTION SnakeIndex (i)
    SnakeIndex = (head - snakeLen + 1 + i + MAXLEN) MOD MAXLEN
END FUNCTION

' puts a snake of STARTLENGTH cells in the middle of the board, going right
SUB SnakeInit
    FOR y = 0 TO GRIDH - 1
        FOR x = 0 TO GRIDW - 1
            occupied(y, x) = 0
        NEXT
    NEXT
    snakeLen = STARTLENGTH
    head = STARTLENGTH - 1
    FOR i = 0 TO STARTLENGTH - 1
        cellX(i) = GRIDW \ 2 - STARTLENGTH + 1 + i
        cellY(i) = GRIDH \ 2
        occupied(cellY(i), cellX(i)) = 1
    NEXT
    heading = DRIGHT
    queued = 0
    grow = 0
END SUB

' asks for a turn; -1 if it was queued. It is compared with the direction the snake will have when it
' gets there, which is the last queued turn if there is one: so two quick taps make two turns, and
' "down" then "left" while going right cannot reverse the snake onto itself.
FUNCTION SnakeTurn (d)
    SnakeTurn = 0
    IF queued > 0 THEN last = queue(queued - 1) ELSE last = heading
    IF d = last OR d = (last + 2) MOD 4 THEN EXIT FUNCTION     ' no change, or a reversal
    IF queued >= QUEUELEN THEN EXIT FUNCTION                    ' the queue is full
    queue(queued) = d
    queued = queued + 1
    SnakeTurn = -1
END FUNCTION

' can the head move into this cell on the next step? Not through a wall, and not into the body:
' except into the tail's own cell, when the tail is about to leave it.
FUNCTION CanEnter (x, y)
    CanEnter = 0
    IF NOT Inside(x, y) THEN EXIT FUNCTION
    IF occupied(y, x) = 0 THEN
        CanEnter = -1
    ELSEIF grow = 0 THEN
        t = SnakeIndex(0)
        IF x = cellX(t) AND y = cellY(t) THEN CanEnter = -1
    END IF
END FUNCTION

' moves the snake one cell and says how that went. A wall or its own body stops it where it is.
FUNCTION SnakeStep
    ' the oldest waiting turn becomes the direction
    IF queued > 0 THEN
        heading = queue(0)
        queue(0) = queue(1)
        queued = queued - 1
    END IF

    CellAhead cellX(head), cellY(head), heading, nx, ny
    IF NOT Inside(nx, ny) THEN
        SnakeStep = STEPWALL
        EXIT FUNCTION
    END IF
    IF NOT CanEnter(nx, ny) THEN
        SnakeStep = STEPSELF
        EXIT FUNCTION
    END IF

    ' the tail leaves its cell now, unless the snake is growing
    IF grow = 0 THEN
        t = SnakeIndex(0)
        occupied(cellY(t), cellX(t)) = 0
    ELSE
        grow = grow - 1
        snakeLen = snakeLen + 1
    END IF

    ' the head moves on one place in the ring
    head = (head + 1) MOD MAXLEN
    cellX(head) = nx
    cellY(head) = ny
    occupied(ny, nx) = 1
    SnakeStep = STEPMOVED
END FUNCTION

' ------------------------------------------------------------------------------------- food and speed

' puts the food on a free cell, chosen fairly: count the free cells, pick the n-th of them by chance
' and walk the board to find it. 0 if there is no free cell: the snake fills the board.
FUNCTION FoodPlace
    FoodPlace = 0
    freeCells = GRIDW * GRIDH - snakeLen
    IF freeCells <= 0 THEN EXIT FUNCTION
    n = INT(RND * freeCells)
    FOR y = 0 TO GRIDH - 1
        FOR x = 0 TO GRIDW - 1
            IF occupied(y, x) = 0 THEN
                IF n = 0 THEN
                    foodX = x
                    foodY = y
                    FoodPlace = -1
                    EXIT FUNCTION
                END IF
                n = n - 1
            END IF
        NEXT
    NEXT
END FUNCTION

' how fast the snake goes after `eaten` apples: frames per step
FUNCTION StepFrames (eaten)
    frames = STEPSTART - eaten \ FOODSPERLEVEL
    IF frames < STEPMIN THEN frames = STEPMIN
    StepFrames = frames
END FUNCTION

' the level shown to the player: 1 for the first two apples, then one more for every two
FUNCTION LevelOf (eaten)
    LevelOf = eaten \ FOODSPERLEVEL + 1
END FUNCTION

' ------------------------------------------------------------------------------------- drawing

' a solid rectangle w x h; the colour may be translucent
SUB FillRect (x, y, w, h, c)
    LINE (x, y)-(x + w - 1, y + h - 1), c, BF
END SUB

' a sprite at the centre of a cell, turned by an angle, in a colour
SUB PutCell (n, x, y, angle!, c)
    SPRITE n, (BOARDX + x * CELL + CELL \ 2, BOARDY + y * CELL + CELL \ 2), , , angle!, c
END SUB

' the direction of the step from cell (ax, ay) to the cell next to it, (bx, by), even across the wrap
FUNCTION StepDir (ax, ay, bx, by)
    dx = bx - ax
    dy = by - ay
    IF dx > 1 THEN dx = -1                      ' across the wrap
    IF dx < -1 THEN dx = 1
    IF dy > 1 THEN dy = -1
    IF dy < -1 THEN dy = 1
    FOR d = 0 TO 3
        IF dirDX(d) = dx AND dirDY(d) = dy THEN StepDir = d
    NEXT
END FUNCTION

' the snake, from the tail to the head, each cell a little lighter than the one before. A dead snake
' has crossed eyes, and blinks between its colours and red while it is dying.
SUB DrawSnake (dead, red)
    n = snakeLen
    index = SnakeIndex(0)
    FOR i = 1 TO n - 2                          ' the body: all but the tail (0) and the head (n - 1)
        index = index + 1
        IF index = MAXLEN THEN index = 0
        IF red THEN
            c = colDead
        ELSE
            c = RGB(TAILR + (HEADR - TAILR) * i \ n, TAILG + (HEADG - TAILG) * i \ n, TAILB + (HEADB - TAILB) * i \ n)
        END IF
        PutCell SPBODY, cellX(index), cellY(index), 0, c
    NEXT

    ' the tail points away from the cell in front of it, the head the way the snake is going
    t = SnakeIndex(0)
    t1 = SnakeIndex(1)
    IF red THEN c = colDead ELSE c = colTail
    PutCell SPTAIL, cellX(t), cellY(t), StepDir(cellX(t1), cellY(t1), cellX(t), cellY(t)) * HALFPI!, c
    IF red THEN c = colDead ELSE c = colHead
    IF dead THEN sp = SPDEAD ELSE sp = SPHEAD
    PutCell sp, cellX(head), cellY(head), heading * HALFPI!, c
END SUB

' the board: a frame and a dark field
SUB DrawBoard
    FillRect BOARDX - 2, BOARDY - 2, GRIDW * CELL + 4, GRIDH * CELL + 4, colBorder
    FillRect BOARDX, BOARDY, GRIDW * CELL, GRIDH * CELL, colBoard
END SUB

' the strip above the board: score, length and level
SUB DrawHud
    DRAWTEXT (8, 0), "SCORE" + STR$(score)
    DRAWTEXT (240, 0), "LENGTH" + STR$(snakeLen)
    DRAWTEXT (460, 0), "LEVEL" + STR$(LevelOf(foods))
END SUB
