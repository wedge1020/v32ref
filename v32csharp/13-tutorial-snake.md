**English** | [Español](13-tutorial-snake.es.md) | [Français](13-tutorial-snake.fr.md)

# 13. Tutorial: Snake

The second game: Snake on a grid, with apples that make the snake longer and faster, a computer that plays a demo, a pause, and a table of high scores with three initials, kept on the memory card. Pong was about movement in fractions of a pixel; Snake is about data: a queue for the body, a grid, a small value type for a cell and a table that has to survive the console being switched off.

The rules and numbers are those of the Snake in the [V32BASIC](../V32BASIC/11-tutorial-snake.md) and [v32cc](../v32cc/11-tutorial-snake.md) series. The sources are in [examples/snake/](examples/snake/README.md).

![SNAKE in big green letters, the menu PLAY and DEMO with an apple beside PLAY, a table of five high scores, and the line NO MEMORY CARD: SCORES WILL NOT BE SAVED](images/ch13-title.png)

## Contents

- [The design](#the-design)
- [The assets](#the-assets)
- [Step 1: a snake that steers](#step-1-a-snake-that-steers)
  - [A cell and a direction](#a-cell-and-a-direction)
  - [The body as a queue](#the-body-as-a-queue)
  - [A queue of turns](#a-queue-of-turns)
  - [Drawing the snake](#drawing-the-snake)
- [Step 2: apples, growth and speed](#step-2-apples-growth-and-speed)
  - [The occupancy grid](#the-occupancy-grid)
  - [Placing an apple fairly](#placing-an-apple-fairly)
- [Step 3: the whole game](#step-3-the-whole-game)
  - [The states](#the-states)
  - [The computer player](#the-computer-player)
  - [The high score table](#the-high-score-table)
  - [The name entry](#the-name-entry)
  - [The memory card](#the-memory-card)
- [Testing the card without a human](#testing-the-card-without-a-human)
- [What it allocates](#what-it-allocates)
- [What it costs](#what-it-costs)
- [Build it and run it](#build-it-and-run-it)
- [Ideas to extend it](#ideas-to-extend-it)

## The design

The board is 32 x 17 cells of 20 x 20 pixels: 640 x 340, under a 20-pixel strip for the score. The snake moves one cell at a time, every few frames; the d-pad turns it. An apple makes it 3 cells longer, adds 10 points plus the level and, every second apple, makes it a frame faster, from 12 frames a step (5 steps a second) down to 5 (12 a second). A wall or its own body kills it. A score that beats one in the table of five asks for three initials, and the table is saved on the memory card.

| Type | What it is |
|---|---|
| `Cell` | a `readonly struct`: a column and a row |
| `Dir`, `State`, `Ending`, `StepResult`, `CardStatus` | enums |
| `Board` | a static class: the size of the grid and the drawing |
| `Snake` | the body, the grid it covers and the turns waiting |
| `Bot` | the computer player |
| `HighScores`, `NameEntry` | the table with its file, and the three letters |
| `Game` | the state machine and the rules |

## The assets

`make_assets.py` writes `assets/snake.png`, 128 x 64, and four sounds. Every picture is one 20 x 20 cell, drawn in white (the multiply colour tints it), except the apple, which is red:

| Region | Where | What |
|---|---|---|
| head | (0, 0)-(19, 19) | facing right, with two eyes |
| body | (24, 0)-(43, 19) | a rounded square |
| tail | (48, 0)-(67, 19) | its point on the right |
| apple | (72, 0)-(91, 19) | in its own colours |
| dead head | (0, 24)-(19, 43) | with crossed eyes |

Each has its hotspot in its middle, so it is drawn at the centre of its cell and turns around that centre.

## Step 1: a snake that steers

[snake1.cs](examples/snake/snake1.cs) has a snake that moves, turns, and grows when A is pressed. A wall starts it again.

![The board with a short snake shading from dark green at its tail to light green at its head, and the line D-PAD STEERS A GROWS LENGTH 6](images/ch13-step1.png)

### A cell and a direction

The four directions are an enum whose order is used in arithmetic: clockwise from right, so that +1 is a right turn, +2 a reversal, and the head is turned one quarter for each.

```csharp
enum Dir { Right, Down, Left, Up }
```

A cell is two numbers that are copied, compared and returned, which makes it a struct:

```csharp
readonly struct Cell
{
    public readonly int X, Y;
    public Cell(int x, int y) { X = x; Y = y; }

    public bool Inside => X >= 0 && X < Board.Width && Y >= 0 && Y < Board.Height;

    // the next cell in a direction
    public Cell Toward(Dir d) => d switch
    {
        Dir.Right => new Cell(X + 1, Y),
        Dir.Down => new Cell(X, Y + 1),
        Dir.Left => new Cell(X - 1, Y),
        _ => new Cell(X, Y - 1)
    };
```

A struct lives where it is declared: `new Cell(…)` allocates nothing ([chapter 7](07-memory.md)). `Cell` also overloads `==` and `!=`.

### The body as a queue

A step adds a cell at the head and removes one at the tail. That is a queue, and `Queue<Cell>` is one: inside it, a ring buffer that moves no element when one is added or removed. The tail is `Peek()`. A queue does not show its newest element, so the snake keeps `Head` itself:

```csharp
    void Add(Cell c)
    {
        _body.Enqueue(c);
        Head = c;
    }
```

```csharp
        if (_grow > 0)
            _grow--;
        else
            _body.Dequeue();
        Add(next);
```

Growing is not an operation of its own: a step that does not dequeue leaves the snake one cell longer.

### A queue of turns

The snake moves every 12 frames, but a player can press two directions within those 12 frames: going right, DOWN then LEFT, to come back one row lower. If only the last press counted, LEFT would win, and LEFT is a reversal, so both would be lost. So turns wait in a second queue, at most two, and each new one is compared with the direction the snake *will* have:

```csharp
    public bool Turn(Dir d)
    {
        Dir last = _turns.Count > 0 ? _lastAsked : Heading;
        if (d == last || d == Back(last) || _turns.Count >= MaxTurns) return false;
        _turns.Enqueue(d);
        _lastAsked = d;
        return true;
    }
```

Each step takes the oldest turn: `if (_turns.Count > 0) Heading = _turns.Dequeue();`. The d-pad is read with `IsPressed`, so holding a direction asks for one turn ([chapter 10](10-input.md)).

### Drawing the snake

`foreach` over a queue goes from the oldest element to the newest, which is from the tail to the head:

```csharp
        foreach (Cell c in _body)
        {
            if (i == 1)
                // the tail points away from the cell in front of it
                Board.DrawTail(tail, Between(c, tail), Color.RGB(40, 150, 90));
            if (i > 0 && i < n - 1)
                Board.DrawBody(c, Color.RGB(40 + 130 * i / n, 150 + 105 * i / n, 90 + 30 * i / n));
            i++;
        }
        Board.DrawHead(Head, Heading, Color.RGB(170, 255, 120));
```

The colour goes from the tail's to the head's in whole numbers; multiplying before dividing keeps the precision. The head and the tail are turned: an angle is set, and the region is drawn rotated ([chapter 9](09-graphics.md)):

```csharp
        Video.SetDrawingAngle((int)facing * QuarterTurn);
        Video.DrawRegionRotatedAt(c.X * CellSize + CellSize / 2, Top + c.Y * CellSize + CellSize / 2);
```

## Step 2: apples, growth and speed

[snake2.cs](examples/snake/snake2.cs) adds a `Game` class with an apple, a score, a level and the speed-up, and makes the body solid. Dying still starts again.

![A snake of six cells going right after eating, a new apple above, and SCORE 11, LENGTH 6 and LEVEL 1 in the strip](images/ch13-step2.png)

The speed and the level both come from the number of apples eaten, so nothing else has to be kept in step with them:

```csharp
    int Level => _foods / FoodsPerLevel + 1;
    int StepFrames => Math.Max(StepStart - _foods / FoodsPerLevel, StepMin);
```

### The occupancy grid

Is the cell ahead part of the snake? The queue could answer by walking the whole body. A two-dimensional array answers at once:

```csharp
    readonly bool[,] _occupied = new bool[Board.Height, Board.Width];
```

`Add` sets the new head's element and a step that dequeues the tail clears the tail's. The queue knows the order of the cells, the grid knows which are taken. One case is subtle:

```csharp
    public bool CanEnter(Cell c)
    {
        if (!c.Inside) return false;
        return !_occupied[c.Y, c.X] || (_grow == 0 && c == _body.Peek());
    }
```

The cell the tail is on now is free by the time the head gets there, because the tail moves in the same step, unless the snake is growing. A snake chasing its own tail in a tight square is legal.

### Placing an apple fairly

Each free cell must be equally likely. Trying random cells until one is free takes longer and longer as the board fills. Instead, count the free cells, pick a number below that count, and walk the board to it:

```csharp
    bool PlaceFood()
    {
        int free = Board.Width * Board.Height - _snake.Length;
        if (free <= 0) return false;
        int n = _random.Next(free);
        for (int y = 0; y < Board.Height; y++)
        {
            for (int x = 0; x < Board.Width; x++)
            {
                if (!_snake.IsTaken(x, y) && n-- == 0)
                {
                    _food = new Cell(x, y);
                    return true;
                }
            }
        }
        return false;
    }
```

It returns `false` when the snake fills the board, which ends the game.

## Step 3: the whole game

[snake.cs](examples/snake/snake.cs) is the finished game. Steps 1 and 2 are in it nearly as they were; the rest is states, the computer player, sound, the high scores and the card.

![A snake of 54 cells winding across the board, with SCORE 259, LENGTH 54 and LEVEL 9](images/ch13-play.png)

### The states

| State | What happens | Leaves for |
|---|---|---|
| `Title` | the menu (PLAY, DEMO), the table and what the card holds | `Play` on START or A |
| `Play` | the game, by a human or by the computer | `Paused` on START, `Dying` on a crash |
| `Paused` | the board under a dark veil | `Play` on START |
| `Dying` | the dead snake blinks red for 75 frames | `Entry`, `GameOver`, or `Title` after a demo |
| `Entry` | three initials for a new high score | `GameOver` |
| `GameOver` | what happened, the score and the table | `Title` on START or A |

`ChangeState` sets each state up, and knows that coming back from a pause is not a new game:

```csharp
            case State.Play:
                if (_state != State.Paused) NewGame();      // a pause is not a new game
                break;
```

The d-pad's four buttons and the four directions are two arrays side by side, read only when a human plays:

```csharp
        if (!_demo)
            for (int i = 0; i < Buttons.Length; i++)
                if (Gamepad.IsPressed(Buttons[i]) && _snake.Turn(Directions[i]))
                    Sfx.Turn(_random);
```

### The computer player

The demo's computer looks one step ahead: of going straight, turning right and turning left, it takes the move that does not kill it and ends nearest the apple, counting cells across and down.

```csharp
        for (int i = 0; i < 3; i++)
        {
            Dir d = i switch
            {
                0 => snake.Heading,
                1 => Snake.Right(snake.Heading),
                _ => Snake.Left(snake.Heading)
            };
            Cell next = snake.Head.Toward(d);
            if (snake.CanEnter(next) && next.DistanceTo(food) < bestDistance)
            {
                bestDistance = next.DistanceTo(food);
                best = d;
            }
        }
```

The `<` makes straight on, tried first, win a tie. The computer's choice goes through the same `Turn` as a player's, so it can do nothing a player could not. Looking only one step ahead, it walks into dead ends sooner or later, which is what a demo wants: games that end.

### The high score table

An entry is a name and a score, and the table is an array of five structs, best first:

```csharp
struct ScoreEntry
{
    public string Name;
    public int Score;
}
```

A new score's place is the first entry it beats (a tie does not displace an older score). Putting it in moves the entries below down one, which copies the structs, and drops the last:

```csharp
    public void Insert(int place, char[] name, int score)
    {
        v32.Free(_entries[Count - 1].Name);         // the one that falls off the table
        for (int i = Count - 1; i > place; i--)
            _entries[i] = _entries[i - 1];
        _entries[place].Name = new string(name);
        _entries[place].Score = score;
    }
```

`new string(name)` allocates, so the name that leaves the table is freed. The five starting names are literals, which `v32.Free` leaves alone.

The table is printed with `Video.Print`. It reads its string and does not keep it, so these interpolated strings cost no memory that has to be freed. The format `,5` right-aligns the score in five columns:

```csharp
            Video.Print(264, line, entry.Name);
            Video.Print(366, line, $"{entry.Score,5}");     // right-aligned in 5 columns
```

### The name entry

![NEW HIGH SCORE in gold, SCORE 240 PLACE 1, and three big letters AAA with a gold bar under the first](images/ch13-entry.png)

The initials are a `char[]`, which arithmetic can step through. UP adds one and DOWN takes one away, both wrapping between A and Z:

```csharp
        Letters[_cursor] = (char)('A' + (Letters[_cursor] - 'A' + by + 26) % 26);
```

A letter keeps changing while UP or DOWN is held, after a short wait, like a keyboard's repeat. `IsPressed` and `IsHeld` cannot say how long a button has been down, but the raw counters can: `Gamepad.Up()` is the number of frames it has been held.

```csharp
    static bool Repeats(int framesHeld) =>
        framesHeld == 1 || (framesHeld >= 20 && (framesHeld - 20) % 6 == 0);
```

RIGHT and LEFT move between the letters, A goes on to the next one and finishes on the last, and START finishes at once.

### The memory card

The program names its save data at the top:

```csharp
#saveid "v32cs snake"
```

The table goes into one file, `SCORES1`, as an `int[]`: for each entry its score and three letters, and then a checksum, 21 words in all. If a later version stores the table differently, it uses a new file name and never misreads an old one. [Chapter 15](15-saves-and-errors.md) has the whole `MemoryCard` class.

At the start the game reads the card and decides what it is:

```csharp
        switch (MemoryCard.State())
        {
            case CardState.None: Status = CardStatus.None; return;
            case CardState.Blank: Status = CardStatus.Blank; return;
            case CardState.Foreign: Status = CardStatus.Foreign; return;
        }
        if (!MemoryCard.Exists(FileName))
        {
            Status = CardStatus.Blank;              // this game's card, with no table yet
            return;
        }

        Status = CardStatus.Damaged;
        int[] file = MemoryCard.Load(FileName);     // a new array: ours to delete
        if (file == null) return;
        if (file.Length == Words && file[Words - 1] == Checksum(file))
        {
            int k = 0;
            for (int i = 0; i < Count; i++)
            {
                _entries[i].Score = file[k++];
                for (int j = 0; j < NameLength; j++)
                    _letters[j] = (char)file[k++];
                v32.Free(_entries[i].Name);
                _entries[i].Name = new string(_letters);
            }
            Status = CardStatus.Loaded;
        }
        v32.Delete(file);
```

The title screen says which it was, with a switch expression from `CardStatus` to a sentence. Two rules are worth copying into any game that saves:

- **Check before you use.** The table replaces the defaults only when the file has the right length and its checksum agrees. A damaged card never leaves half a table in the game.
- **Never write to a card that is not yours.** `MemoryCard` itself refuses to write on another game's card, and `Save` returns `false` when the table did not get there, with the reason in `MemoryCard.Error()`.

```csharp
        if (MemoryCard.Save(FileName, _file))
        {
            Status = CardStatus.Loaded;
            return true;
        }
        if (MemoryCard.Error() == CardError.NoCard) Status = CardStatus.None;
        else if (MemoryCard.Error() == CardError.Foreign) Status = CardStatus.Foreign;
        return false;
```

The checksum is a number computed from the other twenty words. The `% 65521` at every step keeps `sum * 31` far from the 32-bit limit:

```csharp
        int sum = 23063;
        for (int i = 0; i < Words - 1; i++)
            sum = (sum * 31 + file[i]) % 65521;
        return sum;
```

## Testing the card without a human

The demo's games do not enter the table, since nobody played them. A preprocessor symbol changes that for testing:

```csharp
#if DEMOSAVES
    const bool DemoSaves = true;
#else
    const bool DemoSaves = false;
#endif
```

`-DDEMOSAVES` defines it, and `Make.sh` keeps the option. With an empty card (one that Vircon32 made, or `mkcart.py --blank-card` from v32csharp's `tests/`) and A pressed every 50 frames, demo follows demo, each good score is entered as AAA and saved:

```sh
$ v32csharp snake.cs -DDEMOSAVES -o obj/snaketest.vbin --rom-xml=obj/snaketest.xml && ./Make.sh
$ python3 -I .../v32csharp/tests/mkcart.py --blank-card card.memc
$ A=$(python3 -c "print(','.join('A@%d' % f for f in range(40, 20000, 50)))")
$ v32sim -r -q --fast --fixed-clock --max-frames=20000 -M card.memc --input="DOWN@20,$A" bin/snaketest.v32
```

DOWN on the title chooses DEMO. A then starts each demo, finishes each name entry and leaves each game over screen. After the run, the real game, started with the same card, loads the table:

```sh
$ v32sim -r -q --fast --max-frames=62 -M card.memc --screenshot-at=30 bin/snake.v32
```

![The title screen with five AAA scores from 320 down to 104, and SCORES LOADED FROM THE MEMORY CARD](images/ch13-loaded.png)

Change one byte of a score in `card.memc` and run it again: the checksum no longer agrees, and the game says so.

![The title screen with the made-up table ACE to EEL, and CARD DATA DAMAGED: STARTING A NEW TABLE in amber](images/ch13-damaged.png)

Without `-M` the slot is empty and the title says NO MEMORY CARD, as in the first picture of this chapter.

## What it allocates

The game is built with the default `--alloc=malloc`. The objects and arrays are made once. What happens later is bounded:

- The body's `Queue<Cell>` doubles its array when a snake is longer than ever before, and frees the old one. A new game calls `Clear`, which keeps the array.
- A new name in the table replaces one that is freed.
- The array from `MemoryCard.Load` is deleted as soon as it has been read.
- The strings for `Video.Print` are temporary.

With `v32.HeapUsed()` printed on screen, as in [chapter 12](12-tutorial-pong.md), a run of demo games with `-DDEMOSAVES` showed 17124 words at the title, 17407 after 20,000 frames, and 17407 at every check up to frame 100,000.

## What it costs

From the frame statistics of the 20,000-frame demo run above (`snaketest.v32` and `snaketestOpt.v32`, which play different games because the seed includes the cycle counter):

| CPU per frame | plain | `Opt` |
|---|---|---|
| mean | 5.2% | 5.1% |
| 95% of frames under | 9.6% | 9.6% |
| worst | 31.4% | 32.0% |

The worst frames are rare and fit easily in the budget of one frame. Among the ordinary ones, text is a large part: the title and game over screens draw about twenty lines of it.

## Build it and run it

```sh
$ cd examples/snake
$ v32csharp snake.cs -o obj/snake.vbin --rom-xml=obj/snake.xml && ./Make.sh
$ Vircon32 bin/snake.v32
```

Put a memory card in the console to keep the high scores.

## Ideas to extend it

- **Walls that wrap.** Make `Toward` wrap round the board, and teach `Between` to point the tail across the edge.
- **A smarter demo.** Have `Bot` count the free cells it could still reach after each move (a flood fill over the grid), and avoid moves that leave too few.
- **Obstacles.** Mark rocks as occupied at the start of each level; the snake, the apple and the computer respect them with no other change.
- **Two snakes.** `Snake` is a class: make two, one per gamepad.
- **A longer name.** `NameLength` is used everywhere the name is; change the file name too, since the old file no longer has the right length.

---

← [12. Tutorial: Pong](12-tutorial-pong.md) · [Index](README.md) · [14. Tutorial: Scroller](14-tutorial-scroller.md) →
