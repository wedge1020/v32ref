' data.bas -- chapter 13: data in the program (DATA, READ, RESTORE, '$INCLUDE) and on the memory card
' (SAVEDATA, LOADDATA). Walk through two mazes with the d-pad; the best time of each is kept on the card.
'$TITLE: 'Mazes'
'$VERSION: '1.0'
'$SAVEID: 'V32BASIC MAZES'
DEFINT A-Z

CONST MAZES = 2, ROWS = 9, COLS = 16, CELL = 40
CONST BESTFILE$ = "BEST1"           ' the file's name: a new layout of the file gets a new name
CONST NOTIME = 99999                ' a maze not yet walked
CONST BLEFT = 0, BRIGHT = 1, BUP = 2, BDOWN = 3, BSTART = 10

DIM SHARED wall(ROWS - 1, COLS - 1), mazeName$
DIM SHARED px, py, ex, ey, maze, clock, best(MAZES - 1), cardNote$
DIM SHARED colWall, colFloor, colExit, colPlayer
colWall = RGB(60, 70, 110): colFloor = RGB(20, 22, 32)
colExit = RGB(255, 200, 60): colPlayer = RGB(90, 220, 140)
COLOR , colFloor                    ' what CLS paints

LoadBest
maze = 0
LoadMaze maze
DO
    clock = clock + 1
    nx = px + PADPRESSED(BLEFT) - PADPRESSED(BRIGHT)     ' -1 on the frame a button goes down
    ny = py + PADPRESSED(BUP) - PADPRESSED(BDOWN)
    IF NOT wall(ny, nx) THEN px = nx: py = ny
    IF px = ex AND py = ey THEN
        IF clock < best(maze) THEN best(maze) = clock: SaveBest
        maze = (maze + 1) MOD MAZES
        LoadMaze maze
    END IF

    CLS
    FOR r = 0 TO ROWS - 1
        FOR c = 0 TO COLS - 1
            IF wall(r, c) THEN LINE (c * CELL, r * CELL)-(c * CELL + CELL - 1, r * CELL + CELL - 1), colWall, BF
        NEXT
    NEXT
    LINE (ex * CELL + 8, ey * CELL + 8)-(ex * CELL + 31, ey * CELL + 31), colExit, BF
    LINE (px * CELL + 10, py * CELL + 10)-(px * CELL + 29, py * CELL + 29), colPlayer, BF
    DRAWTEXT (8, 10), mazeName$ + "   TIME " + Seconds$(clock) + "   BEST " + Seconds$(best(maze)), 1
    DRAWTEXT (8, 330), cardNote$, 1, colExit
    VSYNC
LOOP

'$INCLUDE: 'mazes.bi'

' reads maze n from its DATA: RESTORE picks the label, and each READ takes the next item after it
SUB LoadMaze (n)
    IF n = 0 THEN RESTORE Maze1 ELSE RESTORE Maze2
    READ mazeName$
    FOR r = 0 TO ROWS - 1
        READ row$
        FOR c = 0 TO COLS - 1
            ch = ASC(row$, c + 1)               ' the character's code, without making a string
            wall(r, c) = ch = 35                ' "#": -1 for a wall, 0 for the rest
            IF ch = 83 THEN px = c: py = r      ' "S"
            IF ch = 69 THEN ex = c: ey = r      ' "E"
        NEXT
    NEXT
    clock = 0
END SUB

' frames as seconds with one decimal: 754 frames is "12.5"
FUNCTION Seconds$ (frames)
    IF frames >= NOTIME THEN Seconds$ = "--.-": EXIT FUNCTION
    tenths = frames \ 6
    Seconds$ = LTRIM$(STR$(tenths \ 10)) + "." + LTRIM$(STR$(tenths MOD 10))
END FUNCTION

' the best times from the card, if it has them; CARDSTATE says what kind of card is in the slot
SUB LoadBest
    FOR i = 0 TO MAZES - 1: best(i) = NOTIME: NEXT
    SELECT CASE CARDSTATE
    CASE 0
        cardNote$ = "NO MEMORY CARD: TIMES ARE NOT KEPT"
    CASE 1
        IF FILEEXISTS(BESTFILE$) THEN
            LOADDATA BESTFILE$, best()          ' a whole array, as it was saved
            cardNote$ = "BEST TIMES LOADED FROM THE CARD"
        ELSE
            cardNote$ = "THE CARD HAS NO TIMES YET"
        END IF
    CASE 2
        cardNote$ = "NEW CARD: TIMES WILL BE KEPT"
    CASE 3
        cardNote$ = "ANOTHER GAME'S CARD: TIMES ARE NOT KEPT"
    END SELECT
END SUB

' writes the times, when the card is ours or blank (a blank card becomes ours)
SUB SaveBest
    IF CARDSTATE = 1 OR CARDSTATE = 2 THEN
        SAVEDATA BESTFILE$, best()
        cardNote$ = "NEW BEST TIME SAVED ON THE CARD"
    END IF
END SUB
