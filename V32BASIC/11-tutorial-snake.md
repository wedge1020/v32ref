**English** | [Español](11-tutorial-snake.es.md) | [Français](11-tutorial-snake.fr.md)

# 11. Tutorial: Snake

The second game: Snake on a grid, with apples that make the snake longer and faster, a computer that plays a demo, a pause, and a table of high scores with three initials, kept on the memory card. Pong was about movement in fractions of a pixel; Snake is about data: a grid, a ring buffer, a queue and a table that has to survive the console being switched off.

It is the same game as in the [v32cc](../v32cc/11-tutorial-snake.md) and [v32lua](../v32lua/11-tutorial-snake.md) series, with the same rules and numbers. The sources are in [examples/snake/](examples/snake/).

![SNAKE in big green letters, the menu PLAY and DEMO with an apple beside PLAY, a table of five high scores, and the line NO MEMORY CARD: SCORES WILL NOT BE SAVED](images/ch11-title.png)

## Contents

- [The design](#the-design)
  - [Whole numbers only: DEFINT A-Z](#whole-numbers-only-defint-a-z)
- [The assets](#the-assets)
- [Step 1: a snake that steers](#step-1-a-snake-that-steers)
  - [The snake as a ring buffer](#the-snake-as-a-ring-buffer)
  - [Directions as numbers](#directions-as-numbers)
  - [A queue of turns](#a-queue-of-turns)
  - [Drawing the snake](#drawing-the-snake)
- [Step 2: apples, growth and speed](#step-2-apples-growth-and-speed)
  - [The occupancy grid](#the-occupancy-grid)
  - [Moving into the tail's cell](#moving-into-the-tails-cell)
  - [Placing an apple fairly](#placing-an-apple-fairly)
  - [Speed and score](#speed-and-score)
- [Step 3: the whole game](#step-3-the-whole-game)
  - [The states](#the-states)
  - [The computer player](#the-computer-player)
  - [Dying](#dying)
  - [The high score table](#the-high-score-table)
  - [The name entry](#the-name-entry)
  - [The memory card](#the-memory-card)
  - [Sound](#sound)
- [Testing the card without a human](#testing-the-card-without-a-human)
- [What it costs](#what-it-costs)
- [Build it and run it](#build-it-and-run-it)
- [Ideas to extend it](#ideas-to-extend-it)

## The design

The board is 32 x 17 cells of 20 x 20 pixels: 640 x 340, under a 20-pixel strip for the score. The snake moves one cell at a time, every few frames; the d-pad turns it. An apple makes it 3 cells longer, adds to the score and, every second apple, makes it a frame faster, from 12 frames a step (5 steps a second) down to 5 (12 a second). A wall or its own body kills it. A score that beats one in the table of five asks for three initials, and the table is saved on the memory card.

```basic
CONST CELL = 20                     ' a cell is 20 x 20 pixels
CONST GRIDW = 32                    ' 32 cells across: 640 pixels
CONST GRIDH = 17                    ' 17 cells down: 340 pixels, below a 20-pixel strip for the text
CONST MAXLEN = GRIDW * GRIDH        ' the longest a snake can ever be: it fills the board
CONST STEPSTART = 12                ' frames per step at the start: 5 steps a second
CONST STEPMIN = 5                   ' and the fewest it ever gets to: 12 steps a second
CONST FOODSPERLEVEL = 2             ' the snake gets a frame faster every this many apples
CONST GROWPERFOOD = 3               ' cells gained for each apple
CONST FOODPOINTS = 10               ' the score for an apple, plus the level
```

### Whole numbers only: DEFINT A-Z

Snake has no fractions. Every position is a cell, every time is a count of frames. So all three programs start with

```basic
DEFINT A-Z                          ' names without a suffix are whole numbers: Snake has no fractions
```

which makes every name without a suffix INTEGER ([chapter 5](05-basic-on-vircon32.md#choosing-types-defint-and-suffixes)). The only SINGLE in the game is the angle of a sprite, written with its `!`. The colours fit too: an INTEGER is 32 bits, and so is an `RGB` colour.

## The assets

`make_assets.py` writes `assets/snake.png`, 128 x 64, and four sounds. Every picture is one 20 x 20 cell, drawn in white (the tint paints it), except the apple, which is red:

| Sprite | Where | What |
|---|---|---|
| `SPHEAD` | (0, 0)-(19, 19) | the head, facing right, with two eyes |
| `SPBODY` | (24, 0)-(43, 19) | a rounded square |
| `SPTAIL` | (48, 0)-(67, 19) | the tail, its point on the right |
| `SPFOOD` | (72, 0)-(91, 19) | the apple, in its own colours |
| `SPDEAD` | (0, 24)-(19, 43) | the head with crossed eyes |

Each has its hotspot in its middle, (10, 10), so a sprite is placed at the centre of its cell and turns around that centre. The head and the tail face right at angle 0; a quarter turn points them down, two left, three up.

## Step 1: a snake that steers

[snake1.bas](examples/snake/snake1.bas) has a snake that moves, turns and grows when A is pressed. A wall just starts it again.

![The board with a short snake shading from dark green at its tail to light green at its head, and the line D-PAD STEERS A GROWS LENGTH 5](images/ch11-step1.png)

### The snake as a ring buffer

The obvious way to keep a snake is a list of cells from tail to head, where each step adds a cell at the head and removes one at the tail. Removing the first element of an array means moving every other element down one: for a snake of 400 cells, 400 moves every step.

A **ring buffer** moves nothing. The cells are in two arrays big enough for the longest snake, and two numbers say where the snake is in them:

```basic
' the snake: a ring of cells, the direction it is going, the turns waiting and the growth it is owed
DIM SHARED cellX(MAXLEN - 1), cellY(MAXLEN - 1)
DIM SHARED head, snakeLen, heading, queue(QUEUELEN - 1), queued, grow
```

`head` is the index of the head; the snake is the `snakeLen` cells that end there, going backwards and wrapping from 0 round to `MAXLEN - 1`. A step writes the new head in the next place and leaves the tail's place behind; the cells in between are never touched:

```basic
    ' the head moves on one place in the ring; the tail's place is left behind ...
    head = (head + 1) MOD MAXLEN
    cellX(head) = nx
    cellY(head) = ny
    IF grow > 0 THEN                            ' ... unless the snake is growing: then it keeps it
        grow = grow - 1
        snakeLen = snakeLen + 1
    END IF
```

Growing is not even a separate operation: the length goes up by one, so the old tail stays part of the snake. To find the snake's i-th cell, counting from the tail:

```basic
' the index in the ring of the snake's i-th cell, counted from the tail: 0 is the tail
FUNCTION SnakeIndex (i)
    SnakeIndex = (head - snakeLen + 1 + i + MAXLEN) MOD MAXLEN
END FUNCTION
```

The `+ MAXLEN` keeps the number positive before the `MOD`, because `MOD` of a negative number is negative in BASIC, as in C ([chapter 5](05-basic-on-vircon32.md#arithmetic-and-rounding)).

### Directions as numbers

The four directions are numbered clockwise from right: 0 right, 1 down, 2 left, 3 up. With that order, a turn to the right is +1, a reversal is +2, and the angle of the head is a quarter turn per number. Three small tables, read from `DATA`, give each direction's step and the button that asks for it:

```basic
CONST DRIGHT = 0, DDOWN = 1, DLEFT = 2, DUP = 3

DIM SHARED dirDX(3), dirDY(3), dirButton(3)
FOR d = 0 TO 3
    READ dirDX(d), dirDY(d), dirButton(d)
NEXT
DATA 1, 0, 1,   0, 1, 3,   -1, 0, 0,   0, -1, 2
```

### A queue of turns

The snake moves every 12 frames, but a player can press two directions within those 12 frames: going right, DOWN then LEFT, to turn back on themselves one row lower. If only the last press counted, the LEFT would win, and LEFT is a reversal, so the turn would be lost. So turns wait in a queue of two, and each new one is compared with the direction the snake *will* have, the last one queued:

```basic
' asks for a turn: it is compared with the direction the snake will have when it gets there
SUB SnakeTurn (d)
    IF queued > 0 THEN last = queue(queued - 1) ELSE last = heading
    IF d = last OR d = (last + 2) MOD 4 THEN EXIT SUB   ' no change, or a reversal: both ignored
    IF queued < QUEUELEN THEN
        queue(queued) = d
        queued = queued + 1
    END IF
END SUB
```

Each step takes the oldest turn off the front of the queue. The update reads the d-pad with `PADPRESSED`, so holding a direction asks for one turn, not one per frame ([chapter 8](08-input.md#padpressed-just-pressed)):

```basic
    FOR d = 0 TO 3
        IF PADPRESSED(dirButton(d)) THEN SnakeTurn d
    NEXT
```

### Drawing the snake

The snake is drawn from the tail to the head, each cell a shade lighter, the head turned by its heading and the tail by the direction from the cell in front of it:

```basic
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
```

The shading mixes the two colours in whole numbers: `(HEADR - TAILR) * i \ n` is the share of the difference for cell i. Multiplying before dividing keeps the precision.

## Step 2: apples, growth and speed

[snake2.bas](examples/snake/snake2.bas) adds an apple, a score, a level and the speed-up, and makes the body solid. Dying still just starts again.

![A snake of six cells going left with an apple just ahead of it, and SCORE 11, LENGTH 6 and LEVEL 1 in the strip above](images/ch11-step2.png)

### The occupancy grid

Is the cell ahead part of the snake? The ring buffer could answer by walking all of the snake, every step. A second picture of the same snake answers at once: a grid with a 1 wherever the snake is.

```basic
DIM SHARED occupied(GRIDH - 1, GRIDW - 1)  ' 1 where a cell of the snake is
```

Every step keeps it true with two writes: the tail's cell goes to 0 (unless the snake grows) and the head's goes to 1. The ring knows the order of the cells, the grid knows which cells are taken; each answers its own question in one look.

### Moving into the tail's cell

A step checks the cell ahead and says what happened:

```basic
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
```

The second case is the subtle one. The cell the tail is on now is free by the time the head gets there, because the tail moves in the same step, unless the snake is growing, when the tail stays. A snake chasing its own tail in a tight square is legal; without this test it would die.

### Placing an apple fairly

The apple goes on a free cell, each free cell equally likely. Throwing random cells until one is free works on an empty board, and takes longer and longer as the snake fills it. Instead, count the free cells, pick a number below that count, and walk the board to the free cell with that number:

```basic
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
```

It always takes at most one walk of the 544 cells, and it says 0 when there is no free cell at all: the snake has filled the board, which is a win.

### Speed and score

```basic
FUNCTION StepFrames (eaten)
    frames = STEPSTART - eaten \ FOODSPERLEVEL
    IF frames < STEPMIN THEN frames = STEPMIN
    StepFrames = frames
END FUNCTION

FUNCTION LevelOf (eaten)
    LevelOf = eaten \ FOODSPERLEVEL + 1
END FUNCTION
```

The speed and the level both come from the number of apples eaten, so nothing else has to be kept in step with them. An apple is worth 10 points plus the level, so later apples are worth more.

## Step 3: the whole game

[snake.bas](examples/snake/snake.bas) is the finished game, about 780 lines. Steps 1 and 2 are in it nearly as they were; the rest is states, the computer player, the high scores and the card.

![A long snake turning back on itself, its head next to the apple, with SCORE 89, LENGTH 24 and LEVEL 4](images/ch11-play.png)

### The states

| State | What happens | Leaves for |
|---|---|---|
| `STTITLE` | the menu (PLAY, DEMO), the table and what the card holds | `STPLAY` on START or A |
| `STPLAY` | the game, by a human or by the computer | `STPAUSED` on START, `STDYING` on a crash |
| `STPAUSED` | the board under a dark veil | `STPLAY` on START |
| `STDYING` | the dead snake blinks red for 75 frames | `STENTRY`, `STOVER`, or `STTITLE` after a demo |
| `STENTRY` | three initials for a new high score | `STOVER` |
| `STOVER` | what happened, the score and the table | `STTITLE` on START or A |

`ChangeState` sets each state up, and knows that coming back from a pause is not a new game:

```basic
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
```

The play state is steps 1 and 2 with the steering moved behind a check of who plays:

```basic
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
```

### The computer player

The demo's computer looks one step ahead: of going straight, turning right and turning left, it takes the move that does not kill it and ends nearest the apple, counting cells across and down.

```basic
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
```

`botTurn` holds 0, 1 and 3: straight, a right turn and, since three right turns make a left one, a left turn. `CellAhead` returns two values through its last two parameters, which are passed by reference ([chapter 5](05-basic-on-vircon32.md#arguments-by-reference)). Looking only one step ahead, the computer walks into dead ends sooner or later, which is what a demo wants: games that end.

The computer's turn goes through the same `SnakeTurn` as a human's, so it can never do anything a player could not.

### Dying

A crash freezes the snake for 75 frames. `DrawSnake` takes two flags: `dead` draws the head with crossed eyes, and `red` draws the whole snake red, which the dying state turns on and off every 8 frames:

```basic
        dying = state = STDYING
        DrawSnake dying OR state = STOVER, dying AND (clock \ 8) MOD 2 = 0
```

`dying = state = STDYING` is an assignment of a comparison: the first `=` assigns, the second compares, and `dying` becomes -1 or 0.

### The high score table

The table is two arrays, five scores and five names, best first. A new score's place is the first entry it beats (a tie does not displace an older score), and putting it in moves the entries below it down one, dropping the last:

```basic
FUNCTION ScoresRank (s)
    FOR i = 0 TO SCORECOUNT - 1
        IF s > hiScore(i) THEN
            ScoresRank = i
            EXIT FUNCTION
        END IF
    NEXT
    ScoresRank = SCORECOUNT
END FUNCTION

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
```

A table that has never been saved is filled from `DATA` with five made-up players, so a new player has something to beat. `RESTORE` with a label lets `ScoresDefault` read those names however many times it is called, whatever has been read before ([chapter 13](13-data-includes-and-saves.md#data-and-read)):

```basic
DefaultNames:                       ' the initials of the table on a new card (ScoresDefault reads them)
DATA "ACE", "BOB", "CAT", "DOT", "EEL"

SUB ScoresDefault
    RESTORE DefaultNames
    FOR i = 0 TO SCORECOUNT - 1
        hiScore(i) = (SCORECOUNT - i) * 20      ' 100, 80, 60, 40, 20
        READ hiName$(i)
    NEXT
END SUB
```

### The name entry

![NEW HIGH SCORE in gold, SCORE 279 PLACE 1, and three big letters AAA with a gold bar under the third](images/ch11-entry.png)

The initials are kept as three character codes, which are easy to step through: UP adds one, DOWN takes one away, and both wrap between A and Z. A letter keeps changing while UP or DOWN is held, after a short wait, like a keyboard's repeat. `PADHELD` makes that a one-line function ([chapter 8](08-input.md#repeating-while-held)):

```basic
' -1 when a button has just gone down, and again every `interval` frames once it has been held for
' `delay`: the way a menu scrolls while a direction is held
FUNCTION PadRepeat (b, delay, interval)
    held = PADHELD(b)
    PadRepeat = held = 1 OR (held >= delay AND (held - delay) MOD interval = 0)
END FUNCTION

SUB UpdateEntry
    clock = clock + 1                           ' for the blinking of the cursor
    IF PadRepeat(BUP, 20, 6) THEN
        entryName(cursor) = entryName(cursor) + 1
        IF entryName(cursor) > ASC("Z") THEN entryName(cursor) = ASC("A")
        Effect FXTURN
    END IF
    ...
    IF PADPRESSED(BRIGHT) AND cursor < NAMELEN - 1 THEN cursor = cursor + 1
    IF (PADPRESSED(BLEFT) OR PADPRESSED(BB)) AND cursor > 0 THEN cursor = cursor - 1

    IF PADPRESSED(BA) THEN
        IF cursor < NAMELEN - 1 THEN cursor = cursor + 1 ELSE FinishEntry
    ELSEIF PADPRESSED(BSTART) THEN
        FinishEntry
    END IF
END SUB
```

A moves to the next letter and, on the last, finishes; START finishes at once. Finishing puts the score in the table and saves it.

### The memory card

The game names its save area once, at the top:

```basic
'$SAVEID: 'V32BASIC SNAKE'
CONST SAVEFILE$ = "SCORES1"         ' the table's file on the card: a new layout gets a new name
```

The save ID marks the card as this game's; the file name is the table's name on it. If a later version stores the table differently, it uses a new file name, and never misreads an old one. [Chapter 13](13-data-includes-and-saves.md#saves-on-the-memory-card) explains both.

At the start the game reads the card, and decides what it is:

```basic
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
```

Five cases, each shown on the title screen in its own words:

| `CARDSTATE` | What it means | `cardStatus` | The title says |
|---|---|---|---|
| 0 | no card in the slot | `CSNONE` | NO MEMORY CARD: SCORES WILL NOT BE SAVED |
| 2 | a card that no game has used | `CSBLANK` | NEW MEMORY CARD: SCORES WILL BE SAVED |
| 3 | another game's card | `CSFOREIGN` | CARD IS ANOTHER GAME'S: NOT USED |
| 1 | this game's card, the table reads back right | `CSOK` | SCORES LOADED FROM THE MEMORY CARD |
| 1 | this game's card, but the table does not check | `CSDAMAGED` | CARD DATA DAMAGED: STARTING A NEW TABLE |

Two rules are worth copying into any game that saves:

- **Read into temporary arrays, check, then copy.** `LOADDATA` fills `s()` and `n$()`, local to `CardLoad`. Only when the checksum agrees and every name has three letters does the table replace the defaults. A damaged card never leaves half a table in the game.
- **Never write to a card that is not yours.** Another game's card is left alone, and so is the slot when it was empty at the start. `CardSave` asks `CARDSTATE` again before writing, because a card can be swapped while the game runs:

```basic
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
```

`SAVEDATA` writes the two arrays and a number in one record, and `LOADDATA` reads them back in the same order. The checksum is a number computed from every score and every letter, saved with them; a card whose numbers have changed gives a different checksum when it is read back:

```basic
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
```

The `MOD 65521` after every step keeps `sum` below 65521, so `sum * 31` stays far below the 32-bit limit and nothing overflows. Arrays are passed to it whole, with `()` ([chapter 5](05-basic-on-vircon32.md#arrays)).

### Sound

Four effects on three channels: eating, turning, and one channel shared by dying and a new high score, which never happen at once. Eating and turning get a slightly random pitch each time, so a run of apples does not sound like a machine:

```basic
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
```

## Testing the card without a human

The demo's games do not enter the table, since nobody played them. For testing, `CONST DEMOSAVES = 1` lets them in, and A finishes a name entry one letter at a time. So a copy of the game with `DEMOSAVES = 1`, an empty card and A pressed every 50 frames plays demo after demo, enters each good score as AAA and saves the table:

```sh
$ sed 's/^CONST DEMOSAVES = 0 /CONST DEMOSAVES = 1 /' snake.bas > snaketest.bas
$ V32BASIC snaketest.bas -o obj/snaketest.vbin --rom-xml=obj/snaketest.xml && ./Make.sh
$ python3 .../V32BASIC/tests/mkcart.py --blank-card card.memc   # or a card made by Vircon32
$ v32sim -r -q --fast --max-frames=20000 -M card.memc \
      --input="DOWN@20,$(python3 -c "print(','.join('A@%d' % f for f in range(40, 20000, 50)))")" \
      bin/snaketest.v32
```

DOWN on the title chooses DEMO. A then starts each demo, finishes each entry and leaves each game over screen. After the run, the real game, started with the same card, loads the table:

```sh
$ v32sim -r -q --fast --max-frames=12 -M card.memc --screenshot-at=10 bin/snake.v32
```

![The title screen with five AAA scores from 871 down to 104, and SCORES LOADED FROM THE MEMORY CARD](images/ch11-loaded.png)

Change one byte of a score in `card.memc` and run it again: the checksum no longer agrees, and the game says so and starts from the made-up table.

![The title screen with the made-up table ACE to EEL, and CARD DATA DAMAGED: STARTING A NEW TABLE in amber](images/ch11-damaged.png)

Without `-M`, the slot is empty and the title says NO MEMORY CARD, as in the first picture of this chapter.

## What it costs

From the frame statistics of the 20,000-frame demo run above:

| | CPU per frame |
|---|---|
| mean | 6.9% |
| 95% of frames under | 12.7% |
| worst, after the start | 34% |
| the start (frame 2) | 73% |

The worst frames are the ones that walk the whole board: the first frame of a game, which clears the 544 cells of the grid and places the first apple, and the frames that place an apple behind a long snake. They are rare and fit easily. The title and game over screens are the costliest of the ordinary frames, because text is the most expensive thing to draw ([chapter 6](06-game-loop-and-timing.md#the-budget)): about twenty lines of `DRAWTEXT`.

## Build it and run it

```sh
$ cd examples/snake
$ V32BASIC snake.bas -o obj/snake.vbin --rom-xml=obj/snake.xml && ./Make.sh
$ Vircon32 bin/snake.v32
```

Put a memory card in the console (or let Vircon32 make one) to keep the high scores.

## Ideas to extend it

- **Walls that wrap.** Set `WRAPWALLS` to 1: the board wraps round, and `StepDir` already knows how to point the tail across the edge.
- **A smarter demo.** Have `BotChoose` count the free cells it could still reach after each move (a flood fill over `occupied`), and avoid moves that leave too few.
- **Obstacles.** Add rocks to `occupied` at the start of each level; the snake, the apple and the computer all respect them with no other change.
- **Two snakes.** Put the snake's variables in a record and keep two of them, one per gamepad.
- **A longer name.** `NAMELEN` is used everywhere the name is; change the file name too, since the old table's names no longer pass the length check.

---

← [10. Tutorial: Pong](10-tutorial-pong.md) · [Index](README.md) · [12. Tutorial: Scroller](12-tutorial-scroller.md) →
