' snake.bas -- Snake in V32BASIC: the finished game of chapter 11.
'
'   title      UP / DOWN choose PLAY or DEMO (the computer plays); START begins; the high scores are shown
'   play       the d-pad steers; apples make the snake grow, score and speed up; START pauses
'   paused     START resumes
'   dying      the snake is frozen for a moment, blinking, after a wall or its own body
'   entry      a score that makes the table of five asks for three initials (UP / DOWN letter, LEFT / RIGHT place)
'   game over  the score, what killed the snake and the table; START returns to the title
'
' The table is loaded from the memory card when the game starts and saved to it after each new entry.
' Set DEMOSAVES to 1 to let the demo's games enter the table too: that is how the card is tested
' without a human.
'$TITLE: 'Snake'
'$VERSION: '1.0'
'$SAVEID: 'V32BASIC SNAKE'
DEFINT A-Z                          ' names without a suffix are whole numbers: Snake has no fractions

' ------------------------------------------------------------------------------------- constants

CONST CELL = 20                     ' a cell is 20 x 20 pixels
CONST GRIDW = 32                    ' 32 cells across: 640 pixels
CONST GRIDH = 17                    ' 17 cells down: 340 pixels, below a 20-pixel strip for the text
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
CONST DYINGFRAMES = 75              ' how long the dead snake blinks
CONST HALFPI! = 1.5707963           ' a quarter turn, in radians

CONST SCORECOUNT = 5                ' the table keeps the best five
CONST NAMELEN = 3                   ' initials
CONST SAVEFILE$ = "SCORES1"         ' the table's file on the card: a new layout gets a new name
CONST DEMOSAVES = 0                 ' 1: games the computer plays enter the high scores (for tests)

' the snake shades from the tail's colour to the head's
CONST HEADR = 170, HEADG = 255, HEADB = 120
CONST TAILR = 40, TAILG = 150, TAILB = 90

' the gamepad buttons, as PAD and PADPRESSED number them
CONST BLEFT = 0, BRIGHT = 1, BUP = 2, BDOWN = 3, BA = 4, BB = 5, BSTART = 10

' the four directions, clockwise from "right": +1 turns right, +2 reverses, and the angle is a quarter
' turn for each
CONST DRIGHT = 0, DDOWN = 1, DLEFT = 2, DUP = 3

' the states of the game
CONST STTITLE = 0, STPLAY = 1, STPAUSED = 2, STDYING = 3, STENTRY = 4, STOVER = 5

' what ended the game, to say so on the game over screen
CONST ENDNONE = 0, ENDWALL = 1, ENDSELF = 2, ENDFULL = 3

' what a step of the snake came to
CONST STEPMOVED = 0, STEPWALL = 1, STEPSELF = 2

' what the card turned out to be when it was read
CONST CSNONE = 0, CSBLANK = 1, CSOK = 2, CSDAMAGED = 3, CSFOREIGN = 4

' the effects
CONST FXEAT = 0, FXTURN = 1, FXDIE = 2, FXHISCORE = 3

' ------------------------------------------------------------------------------------- assets

CONST SHEET = TEXTURE("assets/snake.png")    ' 128 x 64: white shapes (the tint paints them) and a red apple
CONST SNDEAT = SOUNDFILE("assets/eat.wav")   ' the snake eats
CONST SNDTURN = SOUNDFILE("assets/turn.wav") ' a turn, or a letter changing on the name screen
CONST SNDDIE = SOUNDFILE("assets/die.wav")   ' the snake dies
CONST SNDHISCORE = SOUNDFILE("assets/hiscore.wav") ' the score is on the table

' every sprite is one 20 x 20 cell with its hotspot in the middle, so it is placed by the centre of
' its cell and turned around that centre
CONST SPHEAD = 0, SPBODY = 1, SPTAIL = 2, SPFOOD = 3, SPDEAD = 4
SPRITEDEF SPHEAD, SHEET, (0, 0)-(19, 19), (10, 10)      ' facing right: angle 0
SPRITEDEF SPBODY, SHEET, (24, 0)-(43, 19), (10, 10)
SPRITEDEF SPTAIL, SHEET, (48, 0)-(67, 19), (10, 10)     ' its point is on the right
SPRITEDEF SPFOOD, SHEET, (72, 0)-(91, 19), (10, 10)
SPRITEDEF SPDEAD, SHEET, (0, 24)-(19, 43), (10, 10)     ' the head of a snake that has died

' each kind of effect has its own channel; dying and a high score share one
CONST CHEAT = 0, CHTURN = 1, CHEVENT = 2

' ------------------------------------------------------------------------------------- the game

' the snake: a ring of cells (only the indexes move), the board as it covers it, the direction it is
' going, the turns waiting and the growth it is owed
DIM SHARED cellX(MAXLEN - 1), cellY(MAXLEN - 1)
DIM SHARED occupied(GRIDH - 1, GRIDW - 1)  ' 1 where a cell of the snake is
DIM SHARED head                     ' the index in the ring of the head
DIM SHARED snakeLen                 ' how many cells of the ring are the snake: the head and the ones before it
DIM SHARED heading                  ' the direction of the last step
DIM SHARED queue(QUEUELEN - 1), queued     ' turns that wait for the next steps, oldest first
DIM SHARED grow                     ' cells the snake still has to grow

DIM SHARED state, ending
DIM SHARED foodX, foodY
DIM SHARED score, foods             ' the score, and the apples eaten in this game
DIM SHARED clock                    ' frames to the next step; while dying, frames left of the blink
DIM SHARED menu                     ' the title screen's choice: 0 is PLAY, 1 is DEMO
DIM SHARED bot                      ' -1 while the computer steers

' the high scores, and what the card was like
DIM SHARED hiScore(SCORECOUNT - 1), hiName$(SCORECOUNT - 1)
DIM SHARED cardStatus
DIM SHARED rank                     ' the place this game's score takes in the table (SCORECOUNT: none)
DIM SHARED entryName(NAMELEN - 1)   ' the initials being entered, as character codes
DIM SHARED cursor                   ' which of them
DIM SHARED saved                    ' -1 if the table was written to the card after this game

' the steps of the four directions, the buttons that ask for them, and the turns the computer
' considers (straight on, right, left)
DIM SHARED dirDX(3), dirDY(3), dirButton(3), botTurn(2)
FOR d = 0 TO 3
    READ dirDX(d), dirDY(d), dirButton(d)
NEXT
DATA 1, 0, 1,   0, 1, 3,   -1, 0, 0,   0, -1, 2
FOR i = 0 TO 2
    READ botTurn(i)
NEXT
DATA 0, 1, 3

DIM SHARED menuLabel$(1), endingText$(3), cardText$(4)
FOR i = 0 TO 1: READ menuLabel$(i): NEXT
DATA "PLAY", "DEMO"
FOR i = 0 TO 3: READ endingText$(i): NEXT
DATA "", "YOU HIT THE WALL", "YOU ATE YOURSELF", "YOU FILLED THE BOARD"
FOR i = 0 TO 4: READ cardText$(i): NEXT
DATA "NO MEMORY CARD: SCORES WILL NOT BE SAVED", "NEW MEMORY CARD: SCORES WILL BE SAVED"
DATA "SCORES LOADED FROM THE MEMORY CARD", "CARD DATA DAMAGED: STARTING A NEW TABLE"
DATA "CARD IS ANOTHER GAME'S: NOT USED"
DefaultNames:                       ' the initials of the table on a new card (ScoresDefault reads them)
DATA "ACE", "BOB", "CAT", "DOT", "EEL"

' the colours
DIM SHARED colBoard, colBorder, colHead, colTail, colDead, colTitle, colDim, colShade, colGold, colWarn, colWhite
colBoard = RGB(22, 34, 26)
colBorder = RGB(70, 110, 80)
colHead = RGB(HEADR, HEADG, HEADB)
colTail = RGB(TAILR, TAILG, TAILB)
colDead = RGB(230, 70, 60)
colTitle = RGB(150, 240, 110)
colDim = RGB(150, 170, 150)
colShade = RGBA(0, 0, 0, 190)
colGold = RGB(255, 214, 80)
colWarn = RGB(240, 170, 70)
colWhite = RGB(255, 255, 255)

CardLoad
ChangeState STTITLE
DO
    GameUpdate
    GameDraw
    VSYNC
LOOP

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

' ------------------------------------------------------------------------------------- the computer

' the computer's choice of direction: of going straight and turning either way, the ones that do not
' kill it, and of those the one that ends nearest the food (counting cells, ignoring the body). It
' does not look ahead, so it traps itself sooner or later: which is what the demo wants.
FUNCTION BotChoose
    best = heading
    bestDistance = 30000
    FOR i = 0 TO 2
        d = (heading + botTurn(i)) MOD 4
        CellAhead cellX(head), cellY(head), d, x, y
        IF CanEnter(x, y) THEN
            distance = ABS(x - foodX) + ABS(y - foodY)
            IF distance < bestDistance THEN     ' `<`, so that on a tie straight on (tried first) wins
                bestDistance = distance
                best = d
            END IF
        END IF
    NEXT
    BotChoose = best
END FUNCTION

' ------------------------------------------------------------------------------------- sound

' a random number from -1 to 1
FUNCTION RandomSigned!
    RandomSigned! = RND * 2 - 1
END FUNCTION

' plays an effect on its channel, restarting it there, with its volume and a little random pitch
SUB Effect (fx)
    SELECT CASE fx
    CASE FXEAT
        PLAYSOUND SNDEAT, CHEAT, .7, 1 + .05 * RandomSigned!
    CASE FXTURN
        PLAYSOUND SNDTURN, CHTURN, .5, 1 + .08 * RandomSigned!
    CASE FXDIE
        PLAYSOUND SNDDIE, CHEVENT, .8
    CASE FXHISCORE
        PLAYSOUND SNDHISCORE, CHEVENT, .8
    END SELECT
END SUB

' ------------------------------------------------------------------------------------- the gamepad

' -1 when a button has just gone down, and again every `interval` frames once it has been held for
' `delay`: the way a menu scrolls while a direction is held
FUNCTION PadRepeat (b, delay, interval)
    held = PADHELD(b)
    PadRepeat = held = 1 OR (held >= delay AND (held - delay) MOD interval = 0)
END FUNCTION

' ------------------------------------------------------------------------------------- high scores

' a table with five plausible scores, for a card that has none
SUB ScoresDefault
    RESTORE DefaultNames
    FOR i = 0 TO SCORECOUNT - 1
        hiScore(i) = (SCORECOUNT - i) * 20      ' 100, 80, 60, 40, 20
        READ hiName$(i)
    NEXT
END SUB

' where a score would enter the table: 0 for the first place ... SCORECOUNT - 1 for the last, or
' SCORECOUNT if it does not make the table. It must beat an entry, not tie it.
FUNCTION ScoresRank (s)
    FOR i = 0 TO SCORECOUNT - 1
        IF s > hiScore(i) THEN
            ScoresRank = i
            EXIT FUNCTION
        END IF
    NEXT
    ScoresRank = SCORECOUNT
END FUNCTION

' puts a score in at place r: the entries from there down move one place, the last one falls off
SUB ScoresInsert (r, s)
    FOR i = SCORECOUNT - 1 TO r + 1 STEP -1
        hiScore(i) = hiScore(i - 1)
        hiName$(i) = hiName$(i - 1)
    NEXT
    hiScore(r) = s
    hiName$(r) = ""
    FOR j = 0 TO NAMELEN - 1
        hiName$(r) = hiName$(r) + CHR$(entryName(j))
    NEXT
END SUB

' a checksum of the table: it changes if any score or letter changes (or almost any change, which is
' all a checksum promises). MOD keeps it small, so the arithmetic never overflows.
FUNCTION Checksum (scores(), names$())
    sum = 23063
    FOR i = 0 TO SCORECOUNT - 1
        sum = (sum * 31 + scores(i)) MOD 65521
        FOR j = 1 TO LEN(names$(i))
            sum = (sum * 31 + ASC(MID$(names$(i), j, 1))) MOD 65521
        NEXT
    NEXT
    Checksum = sum
END FUNCTION

' reads the table from the card, or keeps the defaults, and says which case it was. A table is
' only used if its checksum agrees and every name is the right length.
SUB CardLoad
    DIM s(SCORECOUNT - 1), n$(SCORECOUNT - 1)

    ScoresDefault
    SELECT CASE CARDSTATE
    CASE 0
        cardStatus = CSNONE
    CASE 2
        cardStatus = CSBLANK
    CASE 3
        cardStatus = CSFOREIGN
    CASE ELSE                                   ' the card is this game's
        IF NOT FILEEXISTS(SAVEFILE$) THEN
            cardStatus = CSBLANK                ' but it holds no table yet
            EXIT SUB
        END IF
        LOADDATA SAVEFILE$, s(), n$(), sum
        cardStatus = CSDAMAGED
        IF sum <> Checksum(s(), n$()) THEN EXIT SUB
        FOR i = 0 TO SCORECOUNT - 1
            IF LEN(n$(i)) <> NAMELEN THEN EXIT SUB
        NEXT
        FOR i = 0 TO SCORECOUNT - 1
            hiScore(i) = s(i)
            hiName$(i) = n$(i)
        NEXT
        cardStatus = CSOK
    END SELECT
END SUB

' writes the table to the card; -1 if it was written. It is refused when there was no card to read
' and when the card is another game's; and the card is checked again, since it may have been changed.
FUNCTION CardSave
    CardSave = 0
    IF cardStatus = CSNONE OR cardStatus = CSFOREIGN THEN EXIT FUNCTION
    SELECT CASE CARDSTATE
    CASE 0
        cardStatus = CSNONE
    CASE 3
        cardStatus = CSFOREIGN                  ' another card was put in since the load
    CASE ELSE
        SAVEDATA SAVEFILE$, hiScore(), hiName$(), Checksum(hiScore(), hiName$())
        cardStatus = CSOK
        CardSave = -1
    END SELECT
END FUNCTION

' ------------------------------------------------------------------------------------- the states

' starts a new game: a short snake, a first apple, no score; the random numbers are seeded from the
' frame on which the player started, which is not the same twice
SUB GameReset
    RANDOMIZE FRAMES
    SnakeInit
    placed = FoodPlace
    score = 0
    foods = 0
    ending = ENDNONE
    rank = SCORECOUNT
    saved = 0
    clock = StepFrames(0)
END SUB

' every change of state goes through here, so entering a state has one place to set things up
SUB ChangeState (nextState)
    SELECT CASE nextState
    CASE STPLAY
        IF state <> STPAUSED THEN GameReset     ' coming back from a pause is not a new game
    CASE STDYING
        clock = DYINGFRAMES
        Effect FXDIE
    CASE STENTRY
        FOR i = 0 TO NAMELEN - 1
            entryName(i) = ASC("A")
        NEXT
        cursor = 0
        clock = 0
        Effect FXHISCORE
    END SELECT
    state = nextState
END SUB

' the turns the player pressed this frame, queued
SUB ReadSteering
    FOR d = 0 TO 3
        IF PADPRESSED(dirButton(d)) THEN
            IF SnakeTurn(d) THEN Effect FXTURN
        END IF
    NEXT
END SUB

' where the game goes when it is over: a score that makes the table asks for initials; the demo's
' games do not count (unless DEMOSAVES says so) and go back to the title
SUB EndOfGame
    IF bot AND DEMOSAVES = 0 THEN
        ChangeState STTITLE
        EXIT SUB
    END IF
    rank = ScoresRank(score)
    IF rank < SCORECOUNT THEN ChangeState STENTRY ELSE ChangeState STOVER
END SUB

' the snake has reached the apple: it grows, the score rises, there is a new apple
SUB EatFood
    grow = grow + GROWPERFOOD
    foods = foods + 1
    score = score + FOODPOINTS + LevelOf(foods)
    Effect FXEAT
    IF NOT FoodPlace THEN
        ending = ENDFULL                        ' no free cell for an apple: the board is full
        EndOfGame
    END IF
END SUB

SUB UpdateTitle
    IF PADPRESSED(BUP) OR PADPRESSED(BDOWN) THEN
        menu = 1 - menu
        Effect FXTURN
    END IF
    IF PADPRESSED(BSTART) OR PADPRESSED(BA) THEN
        bot = menu = 1
        ChangeState STPLAY
    END IF
END SUB

SUB UpdatePlay
    IF PADPRESSED(BSTART) THEN
        ChangeState STPAUSED
        EXIT SUB
    END IF

    IF NOT bot THEN ReadSteering

    clock = clock - 1
    IF clock > 0 THEN EXIT SUB                  ' not a step frame
    clock = StepFrames(foods)

    IF bot THEN ok = SnakeTurn(BotChoose)

    result = SnakeStep
    IF result <> STEPMOVED THEN
        IF result = STEPWALL THEN ending = ENDWALL ELSE ending = ENDSELF
        ChangeState STDYING
    ELSEIF cellX(head) = foodX AND cellY(head) = foodY THEN
        EatFood
    END IF
END SUB

SUB UpdatePaused
    IF PADPRESSED(BSTART) THEN ChangeState STPLAY
END SUB

SUB UpdateDying
    clock = clock - 1
    IF clock <= 0 THEN EndOfGame
END SUB

' the initials are done: the score enters the table and the table goes to the card
SUB FinishEntry
    ScoresInsert rank, score
    saved = CardSave
    ChangeState STOVER
END SUB

' UP and DOWN change the letter (and repeat while held), LEFT / RIGHT / A / B move between the three,
' A on the last one and START finish
SUB UpdateEntry
    clock = clock + 1                           ' for the blinking of the cursor
    IF PadRepeat(BUP, 20, 6) THEN
        entryName(cursor) = entryName(cursor) + 1
        IF entryName(cursor) > ASC("Z") THEN entryName(cursor) = ASC("A")
        Effect FXTURN
    END IF
    IF PadRepeat(BDOWN, 20, 6) THEN
        entryName(cursor) = entryName(cursor) - 1
        IF entryName(cursor) < ASC("A") THEN entryName(cursor) = ASC("Z")
        Effect FXTURN
    END IF

    IF PADPRESSED(BRIGHT) AND cursor < NAMELEN - 1 THEN cursor = cursor + 1
    IF (PADPRESSED(BLEFT) OR PADPRESSED(BB)) AND cursor > 0 THEN cursor = cursor - 1

    IF PADPRESSED(BA) THEN
        IF cursor < NAMELEN - 1 THEN cursor = cursor + 1 ELSE FinishEntry
    ELSEIF PADPRESSED(BSTART) THEN
        FinishEntry
    END IF
END SUB

SUB UpdateOver
    IF PADPRESSED(BSTART) OR PADPRESSED(BA) THEN ChangeState STTITLE
END SUB

' one frame of the game: do what the current state says (draws nothing)
SUB GameUpdate
    SELECT CASE state
    CASE STTITLE
        UpdateTitle
    CASE STPLAY
        UpdatePlay
    CASE STPAUSED
        UpdatePaused
    CASE STDYING
        UpdateDying
    CASE STENTRY
        UpdateEntry
    CASE STOVER
        UpdateOver
    END SELECT
END SUB

' ------------------------------------------------------------------------------------- drawing

' a solid rectangle w x h; the colour may be translucent
SUB FillRect (x, y, w, h, c)
    LINE (x, y)-(x + w - 1, y + h - 1), c, BF
END SUB

' text in the console's font, enlarged scale times, centred on the screen at height y
SUB TextCentered (y, t$, scale, c)
    DRAWTEXT ((640 - LEN(t$) * 10 * scale) \ 2, y), t$, scale, c
END SUB

' a number as text, right-aligned so that its last digit ends at xRight
SUB NumberRight (xRight, y, value, c)
    t$ = LTRIM$(STR$(value))
    DRAWTEXT (xRight - LEN(t$) * 10, y), t$, , c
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

' the table of high scores: a heading and five lines (place, initials, score), one of them highlighted
SUB DrawScores (y, highlight)
    TextCentered y, "HIGH SCORES", 1, colTitle
    FOR i = 0 TO SCORECOUNT - 1
        IF i = highlight THEN c = colGold ELSE c = colWhite
        lineY = y + 26 + i * 20
        DRAWTEXT (224, lineY), LTRIM$(STR$(i + 1)) + ".", , c
        DRAWTEXT (264, lineY), hiName$(i), , c
        NumberRight 416, lineY, hiScore(i), c
    NEXT
END SUB

' the line about the card: dim if all is well, amber if scores will not be kept
SUB DrawCardStatus (y)
    IF cardStatus = CSOK OR cardStatus = CSBLANK THEN c = colDim ELSE c = colWarn
    TextCentered y, cardText$(cardStatus), 1, c
END SUB

SUB DrawTitle
    TextCentered 10, "SNAKE", 4, colTitle
    FOR i = 0 TO 1
        y = 104 + i * 24
        IF i = menu THEN c = colWhite ELSE c = colDim
        TextCentered y, menuLabel$(i), 1, c
        IF i = menu THEN SPRITE SPFOOD, (320 - 5 * LEN(menuLabel$(i)) - 24, y + 10)
    NEXT
    DrawScores 170, -1
    DrawCardStatus 306
    TextCentered 336, "D-PAD CHOOSES  START BEGINS", 1, colDim
END SUB

' the name entry screen: three big letters, the one being changed underlined
SUB DrawEntry
    TextCentered 24, "NEW HIGH SCORE", 4, colGold
    TextCentered 124, "SCORE" + STR$(score) + "   PLACE" + STR$(rank + 1), 1, colWhite
    FOR i = 0 TO NAMELEN - 1
        x = 200 + i * 80
        DRAWTEXT (x, 170), CHR$(entryName(i)), 6
        IF i = cursor AND (clock \ 20) MOD 2 = 0 THEN FillRect x, 300, 60, 6, colGold
    NEXT
    TextCentered 336, "UP/DOWN LETTER  LEFT/RIGHT MOVE  START OK", 1, colDim
END SUB

' a dimmed board with a heading and a line below it
SUB DrawOverlay (heading$, line$)
    FillRect 0, 0, 640, 360, colShade
    TextCentered 120, heading$, 3, colWhite
    TextCentered 200, line$, 1, colWhite
END SUB

' the game over screen: what happened, the score, and the table with this game's entry highlighted
SUB DrawOver
    FillRect 0, 0, 640, 360, colShade
    TextCentered 20, "GAME OVER", 3, colWhite
    TextCentered 96, endingText$(ending), 1, colWhite
    TextCentered 122, "SCORE" + STR$(score), 1, colTitle
    DrawScores 166, rank
    IF saved THEN
        TextCentered 306, "SCORE SAVED TO THE MEMORY CARD", 1, colDim
    ELSE
        DrawCardStatus 306
    END IF
    TextCentered 336, "PRESS START", 1, colDim
END SUB

' the picture of the game (changes nothing in it)
SUB GameDraw
    CLS
    IF state = STTITLE THEN
        DrawTitle
    ELSEIF state = STENTRY THEN
        DrawEntry
    ELSE
        dying = state = STDYING
        DrawBoard
        PutCell SPFOOD, foodX, foodY, 0, colWhite
        DrawSnake dying OR state = STOVER, dying AND (clock \ 8) MOD 2 = 0
        DrawHud
        IF state = STPAUSED THEN
            DrawOverlay "PAUSED", "START TO CONTINUE"
        ELSEIF state = STOVER THEN
            DrawOver
        END IF
    END IF
END SUB
