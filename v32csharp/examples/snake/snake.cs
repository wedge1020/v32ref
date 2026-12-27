// snake.cs: the finished Snake, with a computer player and saved high scores (chapter 13)
//   v32csharp snake.cs -o obj/snake.vbin --rom-xml=obj/snake.xml && ./Make.sh
//
// Title: UP and DOWN choose PLAY or DEMO (the computer plays); START or A begins.
// The d-pad steers, START pauses. A score that makes the table of five asks for three
// initials: UP and DOWN change the letter, LEFT and RIGHT move, A or START accept.
// Add -DDEMOSAVES to let the demo's games into the table: that tests the memory card.
#title "Snake"
#version "1.0"
#saveid "v32cs snake"
#texture Sheet "assets/snake.png"
#sound EatSound "assets/eat.wav"
#sound TurnSound "assets/turn.wav"
#sound DieSound "assets/die.wav"
#sound HighScoreSound "assets/hiscore.wav"
using System;
using System.Collections.Generic;
using Vircon32;

// clockwise from "right": +1 turns right, +2 reverses, and a head is turned a quarter for each
enum Dir { Right, Down, Left, Up }

enum State { Title, Play, Paused, Dying, Entry, GameOver }

enum Ending { None, Wall, Self, Full }

enum StepResult { Moved, Wall, Self }

enum CardStatus { None, Blank, Loaded, Damaged, Foreign }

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

    public int DistanceTo(Cell other) => Math.Abs(X - other.X) + Math.Abs(Y - other.Y);

    public static bool operator ==(Cell a, Cell b) => a.X == b.X && a.Y == b.Y;
    public static bool operator !=(Cell a, Cell b) => !(a == b);
}

static class Board
{
    public const int Width = 32, Height = 17;       // cells
    public const int CellSize = 20;                 // pixels
    public const int Top = 20;                      // below a strip for the score

    const int HeadRegion = 0, BodyRegion = 1, TailRegion = 2, FoodRegion = 3, DeadRegion = 4;
    const float QuarterTurn = 1.5707963f;

    public static void Load()
    {
        Video.SelectTexture(Sheet);
        Define(HeadRegion, 0, 0);
        Define(BodyRegion, 24, 0);
        Define(TailRegion, 48, 0);
        Define(FoodRegion, 72, 0);
        Define(DeadRegion, 0, 24);
    }

    // every picture is one cell, placed by its middle, so that it turns around its middle
    static void Define(int region, int x, int y)
    {
        Video.SelectRegion(region);
        Video.DefineRegion(x, y, x + 19, y + 19, x + 10, y + 10);
    }

    static void Put(int region, Cell c, int tint)
    {
        Video.SelectRegion(region);
        Video.SetMultiplyColor(tint);
        Video.DrawRegionAt(c.X * CellSize + CellSize / 2, Top + c.Y * CellSize + CellSize / 2);
        Video.SetMultiplyColor(Color.White);
    }

    static void PutTurned(int region, Cell c, Dir facing, int tint)
    {
        Video.SelectRegion(region);
        Video.SetMultiplyColor(tint);
        Video.SetDrawingAngle((int)facing * QuarterTurn);
        Video.DrawRegionRotatedAt(c.X * CellSize + CellSize / 2, Top + c.Y * CellSize + CellSize / 2);
        Video.SetMultiplyColor(Color.White);
    }

    public static void Draw()
    {
        Video.FillRect(0, Top - 2, Width * CellSize, Height * CellSize + 4, Color.RGB(70, 110, 80));
        Video.FillRect(0, Top, Width * CellSize, Height * CellSize, Color.RGB(22, 34, 26));
    }

    public static void DrawFood(Cell c) => Put(FoodRegion, c, Color.White);
    public static void DrawFoodAt(int x, int y)
    {
        Video.SelectRegion(FoodRegion);
        Video.DrawRegionAt(x, y);
    }
    public static void DrawBody(Cell c, int tint) => Put(BodyRegion, c, tint);
    public static void DrawTail(Cell c, Dir pointing, int tint) => PutTurned(TailRegion, c, pointing, tint);
    public static void DrawHead(Cell c, Dir facing, bool dead, int tint) =>
        PutTurned(dead ? DeadRegion : HeadRegion, c, facing, tint);
}

class Snake
{
    const int StartLength = 3;
    const int MaxTurns = 2;             // turns that can wait for the next steps

    // the body, tail first: a step enqueues a head and dequeues the tail. The grid says the
    // same thing the other way round: which cells are taken.
    readonly Queue<Cell> _body = new Queue<Cell>();
    readonly bool[,] _occupied = new bool[Board.Height, Board.Width];
    readonly Queue<Dir> _turns = new Queue<Dir>();
    Dir _lastAsked;                     // the newest turn in the queue
    int _grow;                          // cells still to grow

    public Cell Head { get; private set; }
    public Dir Heading { get; private set; }
    public int Length => _body.Count;

    public void Reset()
    {
        _body.Clear();
        _turns.Clear();
        for (int y = 0; y < Board.Height; y++)
            for (int x = 0; x < Board.Width; x++)
                _occupied[y, x] = false;

        for (int i = 0; i < StartLength; i++)
            Add(new Cell(Board.Width / 2 - StartLength + 1 + i, Board.Height / 2));
        Heading = Dir.Right;
        _grow = 0;
    }

    void Add(Cell c)
    {
        _body.Enqueue(c);
        _occupied[c.Y, c.X] = true;
        Head = c;
    }

    public bool IsTaken(int x, int y) => _occupied[y, x];

    public void Grow(int cells) => _grow += cells;

    public static Dir Right(Dir d) => (Dir)(((int)d + 1) % 4);
    public static Dir Back(Dir d) => (Dir)(((int)d + 2) % 4);
    public static Dir Left(Dir d) => (Dir)(((int)d + 3) % 4);

    // asks for a turn; true if it was queued. It is compared with the direction the snake
    // will have when it gets there.
    public bool Turn(Dir d)
    {
        Dir last = _turns.Count > 0 ? _lastAsked : Heading;
        if (d == last || d == Back(last) || _turns.Count >= MaxTurns) return false;
        _turns.Enqueue(d);
        _lastAsked = d;
        return true;
    }

    // not through a wall, and not into the body: except into the tail's cell as it leaves
    public bool CanEnter(Cell c)
    {
        if (!c.Inside) return false;
        return !_occupied[c.Y, c.X] || (_grow == 0 && c == _body.Peek());
    }

    public StepResult Step()
    {
        if (_turns.Count > 0) Heading = _turns.Dequeue();

        Cell next = Head.Toward(Heading);
        if (!next.Inside) return StepResult.Wall;
        if (!CanEnter(next)) return StepResult.Self;

        if (_grow > 0)
            _grow--;
        else
        {
            Cell tail = _body.Dequeue();
            _occupied[tail.Y, tail.X] = false;
        }
        Add(next);
        return StepResult.Moved;
    }

    // the direction of the step from a cell to its neighbour
    static Dir Between(Cell from, Cell to)
    {
        if (to.X > from.X) return Dir.Right;
        if (to.X < from.X) return Dir.Left;
        return to.Y > from.Y ? Dir.Down : Dir.Up;
    }

    // from the tail to the head, each cell a little lighter than the one before
    public void Draw(bool dead, bool red)
    {
        int deadColor = Color.RGB(230, 70, 60);
        int n = _body.Count, i = 0;
        Cell tail = _body.Peek();
        foreach (Cell c in _body)
        {
            int color = red ? deadColor
                            : Color.RGB(40 + 130 * i / n, 150 + 105 * i / n, 90 + 30 * i / n);
            if (i == 1)
                // the tail points away from the cell in front of it
                Board.DrawTail(tail, Between(c, tail), red ? deadColor : Color.RGB(40, 150, 90));
            if (i > 0 && i < n - 1)
                Board.DrawBody(c, color);
            i++;
        }
        Board.DrawHead(Head, Heading, dead, red ? deadColor : Color.RGB(170, 255, 120));
    }
}

// the computer player: it looks one step ahead, so it traps itself sooner or later
static class Bot
{
    // straight on, right or left: the one that does not kill and ends nearest the apple
    public static Dir Choose(Snake snake, Cell food)
    {
        Dir best = snake.Heading;
        int bestDistance = int.MaxValue;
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
        return best;
    }
}

struct ScoreEntry
{
    public string Name;
    public int Score;
}

// the best five, and their file on the memory card
class HighScores
{
    public const int Count = 5, NameLength = 3;
    const string FileName = "SCORES1";      // a new layout gets a new name
    const int Words = Count * (1 + NameLength) + 1;

    static readonly string[] DefaultNames = { "ACE", "BOB", "CAT", "DOT", "EEL" };

    readonly ScoreEntry[] _entries = new ScoreEntry[Count];
    readonly int[] _file = new int[Words];          // the file as it is saved
    readonly char[] _letters = new char[NameLength];

    public CardStatus Status { get; private set; }
    public ScoreEntry this[int place] => _entries[place];

    public HighScores()
    {
        for (int i = 0; i < Count; i++)
        {
            _entries[i].Name = DefaultNames[i];
            _entries[i].Score = (Count - i) * 20;
        }
    }

    // where a score would go: 0 to 4, or Count if it does not make the table
    public int Rank(int score)
    {
        for (int i = 0; i < Count; i++)
            if (score > _entries[i].Score) return i;
        return Count;
    }

    public void Insert(int place, char[] name, int score)
    {
        v32.Free(_entries[Count - 1].Name);         // the one that falls off the table
        for (int i = Count - 1; i > place; i--)
            _entries[i] = _entries[i - 1];
        _entries[place].Name = new string(name);
        _entries[place].Score = score;
    }

    // a number that changes when a score or a letter in the file changes
    int Checksum(int[] file)
    {
        int sum = 23063;
        for (int i = 0; i < Words - 1; i++)
            sum = (sum * 31 + file[i]) % 65521;
        return sum;
    }

    public void Load()
    {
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
    }

    // true if the table is now on the card
    public bool Save()
    {
        if (Status == CardStatus.None || Status == CardStatus.Foreign) return false;

        int k = 0;
        for (int i = 0; i < Count; i++)
        {
            _file[k++] = _entries[i].Score;
            foreach (char c in _entries[i].Name)
                _file[k++] = c;
        }
        _file[k] = Checksum(_file);

        if (MemoryCard.Save(FileName, _file))
        {
            Status = CardStatus.Loaded;
            return true;
        }
        if (MemoryCard.Error() == CardError.NoCard) Status = CardStatus.None;
        else if (MemoryCard.Error() == CardError.Foreign) Status = CardStatus.Foreign;
        return false;
    }
}

// text in the BIOS font, enlarged: each character is a region of the BIOS texture, 10 x 20 pixels
static class Font
{
    public static void Char(char c, int x, int y, int scale, int color)
    {
        Video.SelectTexture(Video.BiosTexture);
        Video.SelectRegion(c);
        Video.SetMultiplyColor(color);
        Video.SetDrawingScale(scale, scale);
        Video.DrawRegionZoomedAt(x, y);
        Video.SetDrawingScale(1, 1);
        Video.SetMultiplyColor(Color.White);
        Video.SelectTexture(Sheet);
    }

    public static void Centered(string text, int y, int scale, int color)
    {
        int x = (640 - text.Length * 10 * scale) / 2;
        foreach (char c in text)
        {
            Char(c, x, y, scale, color);
            x += 10 * scale;
        }
    }
}

static class Sfx
{
    const int EatChannel = 0, TurnChannel = 1, EventChannel = 2;

    static void Start(int sound, int channel, float volume, float speed)
    {
        Audio.PlaySoundInChannel(sound, channel);
        Audio.SelectChannel(channel);
        Audio.SetChannelVolume(volume);
        Audio.SetChannelSpeed(speed);
    }

    static float Vary(Random random, float spread) => 1 + spread * (random.NextSingle() * 2 - 1);

    public static void Eat(Random r) => Start(EatSound, EatChannel, 0.7f, Vary(r, 0.05f));
    public static void Turn(Random r) => Start(TurnSound, TurnChannel, 0.5f, Vary(r, 0.08f));
    public static void Die() => Start(DieSound, EventChannel, 0.8f, 1);
    public static void HighScore() => Start(HighScoreSound, EventChannel, 0.8f, 1);
}

// the three initials of a new high score
class NameEntry
{
    public readonly char[] Letters = new char[HighScores.NameLength];
    int _cursor, _clock;

    public void Reset()
    {
        for (int i = 0; i < Letters.Length; i++) Letters[i] = 'A';
        _cursor = 0;
        _clock = 0;
    }

    // true on the frame a button goes down, and again while it stays down, after a wait
    static bool Repeats(int framesHeld) =>
        framesHeld == 1 || (framesHeld >= 20 && (framesHeld - 20) % 6 == 0);

    void Step(int by, Random random)
    {
        Letters[_cursor] = (char)('A' + (Letters[_cursor] - 'A' + by + 26) % 26);
        Sfx.Turn(random);
    }

    // true when the name is finished
    public bool Update(Random random)
    {
        _clock++;                                   // for the blinking of the cursor
        if (Repeats(Gamepad.Up())) Step(1, random);
        if (Repeats(Gamepad.Down())) Step(-1, random);
        if (Gamepad.IsPressed(Button.Right) && _cursor < Letters.Length - 1) _cursor++;
        if ((Gamepad.IsPressed(Button.Left) || Gamepad.IsPressed(Button.B)) && _cursor > 0) _cursor--;

        if (Gamepad.IsPressed(Button.A))
        {
            if (_cursor == Letters.Length - 1) return true;
            _cursor++;
            return false;
        }
        return Gamepad.IsPressed(Button.Start);
    }

    public void Draw()
    {
        for (int i = 0; i < Letters.Length; i++)
        {
            int x = 200 + i * 80;
            Font.Char(Letters[i], x, 170, 6, Color.White);
            if (i == _cursor && _clock / 20 % 2 == 0)
                Video.FillRect(x, 300, 60, 6, Color.RGB(255, 214, 80));
        }
    }
}

class Game
{
    const int StepStart = 12, StepMin = 5;          // frames per step: at first, and at the fastest
    const int FoodsPerLevel = 2, GrowPerFood = 3, FoodPoints = 10;
    const int DyingFrames = 75;
#if DEMOSAVES
    const bool DemoSaves = true;
#else
    const bool DemoSaves = false;
#endif

    static readonly int TitleColor = Color.RGB(150, 240, 110);
    static readonly int DimColor = Color.RGB(150, 170, 150);
    static readonly int GoldColor = Color.RGB(255, 214, 80);
    static readonly int WarnColor = Color.RGB(240, 170, 70);
    static readonly string[] MenuLabels = { "PLAY", "DEMO" };
    static readonly Dir[] Directions = { Dir.Left, Dir.Right, Dir.Up, Dir.Down };
    static readonly Button[] Buttons = { Button.Left, Button.Right, Button.Up, Button.Down };

    // everything is made once, here
    readonly Random _random = new Random();
    readonly Snake _snake = new Snake();
    readonly HighScores _scores = new HighScores();
    readonly NameEntry _entry = new NameEntry();

    State _state;
    Ending _ending;
    Cell _food;
    int _score, _foods, _clock, _menu, _rank;
    bool _demo, _saved;

    public Game()
    {
        _scores.Load();
        ChangeState(State.Title);
    }

    int Level => _foods / FoodsPerLevel + 1;
    int StepFrames => Math.Max(StepStart - _foods / FoodsPerLevel, StepMin);

    void ChangeState(State next)
    {
        switch (next)
        {
            case State.Play:
                if (_state != State.Paused) NewGame();      // a pause is not a new game
                break;
            case State.Dying:
                _clock = DyingFrames;
                Sfx.Die();
                break;
            case State.Entry:
                _entry.Reset();
                Sfx.HighScore();
                break;
        }
        _state = next;
    }

    void NewGame()
    {
        _snake.Reset();
        PlaceFood();
        _score = 0;
        _foods = 0;
        _ending = Ending.None;
        _rank = HighScores.Count;
        _saved = false;
        _clock = StepStart;
    }

    // on a free cell, each as likely as the others: pick the n-th free one. False if none.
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

    void Eat()
    {
        _snake.Grow(GrowPerFood);
        _foods++;
        _score += FoodPoints + Level;
        Sfx.Eat(_random);
        if (!PlaceFood())
        {
            _ending = Ending.Full;
            EndGame();
        }
    }

    // a score that makes the table asks for initials; the demo's games do not count
    void EndGame()
    {
        if (_demo && !DemoSaves)
        {
            ChangeState(State.Title);
            return;
        }
        _rank = _scores.Rank(_score);
        ChangeState(_rank < HighScores.Count ? State.Entry : State.GameOver);
    }

    void UpdateTitle()
    {
        if (Gamepad.IsPressed(Button.Up) || Gamepad.IsPressed(Button.Down))
        {
            _menu = 1 - _menu;
            Sfx.Turn(_random);
        }
        if (Gamepad.IsPressed(Button.Start) || Gamepad.IsPressed(Button.A))
        {
            _demo = _menu == 1;
            ChangeState(State.Play);
        }
    }

    void UpdatePlay()
    {
        if (Gamepad.IsPressed(Button.Start))
        {
            ChangeState(State.Paused);
            return;
        }

        if (!_demo)
            for (int i = 0; i < Buttons.Length; i++)
                if (Gamepad.IsPressed(Buttons[i]) && _snake.Turn(Directions[i]))
                    Sfx.Turn(_random);

        if (--_clock > 0) return;                   // not a step frame
        _clock = StepFrames;

        if (_demo) _snake.Turn(Bot.Choose(_snake, _food));

        StepResult result = _snake.Step();
        if (result != StepResult.Moved)
        {
            _ending = result == StepResult.Wall ? Ending.Wall : Ending.Self;
            ChangeState(State.Dying);
        }
        else if (_snake.Head == _food)
            Eat();
    }

    public void Update()
    {
        switch (_state)
        {
            case State.Title: UpdateTitle(); break;
            case State.Play: UpdatePlay(); break;
            case State.Paused:
                if (Gamepad.IsPressed(Button.Start)) ChangeState(State.Play);
                break;
            case State.Dying:
                if (--_clock <= 0) EndGame();
                break;
            case State.Entry:
                if (_entry.Update(_random))
                {
                    _scores.Insert(_rank, _entry.Letters, _score);
                    _saved = _scores.Save();
                    ChangeState(State.GameOver);
                }
                break;
            case State.GameOver:
                if (Gamepad.IsPressed(Button.Start) || Gamepad.IsPressed(Button.A))
                    ChangeState(State.Title);
                break;
        }
    }

    public void Draw()
    {
        Video.ClearScreen(Color.Black);
        switch (_state)
        {
            case State.Title: DrawTitle(); return;
            case State.Entry: DrawEntry(); return;
        }

        bool dead = _state == State.Dying || _state == State.GameOver;
        Board.Draw();
        Board.DrawFood(_food);
        _snake.Draw(dead, _state == State.Dying && _clock / 8 % 2 == 0);
        Video.Print(8, 0, $"SCORE {_score}");
        Video.Print(240, 0, $"LENGTH {_snake.Length}");
        Video.Print(460, 0, $"LEVEL {Level}");

        if (_state == State.Paused)
        {
            Shade();
            Font.Centered("PAUSED", 120, 3, Color.White);
            Font.Centered("START TO CONTINUE", 200, 1, Color.White);
        }
        else if (_state == State.GameOver)
            DrawGameOver();
    }

    static void Shade() => Video.FillRect(0, 0, 640, 360, Color.RGBA(0, 0, 0, 190));

    void DrawScores(int y, int highlight)
    {
        Font.Centered("HIGH SCORES", y, 1, TitleColor);
        for (int i = 0; i < HighScores.Count; i++)
        {
            ScoreEntry entry = _scores[i];
            int line = y + 26 + i * 20;
            Video.SetMultiplyColor(i == highlight ? GoldColor : Color.White);
            Video.Print(224, line, $"{i + 1}.");
            Video.Print(264, line, entry.Name);
            Video.Print(366, line, $"{entry.Score,5}");     // right-aligned in 5 columns
        }
        Video.SetMultiplyColor(Color.White);
    }

    void DrawCardStatus(int y)
    {
        string text = _scores.Status switch
        {
            CardStatus.None => "NO MEMORY CARD: SCORES WILL NOT BE SAVED",
            CardStatus.Blank => "NEW MEMORY CARD: SCORES WILL BE SAVED",
            CardStatus.Loaded => "SCORES LOADED FROM THE MEMORY CARD",
            CardStatus.Damaged => "CARD DATA DAMAGED: STARTING A NEW TABLE",
            _ => "CARD IS ANOTHER GAME'S: NOT USED"
        };
        bool fine = _scores.Status is CardStatus.Loaded or CardStatus.Blank;
        Font.Centered(text, y, 1, fine ? DimColor : WarnColor);
    }

    void DrawTitle()
    {
        Font.Centered("SNAKE", 10, 4, TitleColor);
        for (int i = 0; i < MenuLabels.Length; i++)
        {
            int y = 104 + i * 24;
            Font.Centered(MenuLabels[i], y, 1, i == _menu ? Color.White : DimColor);
            if (i == _menu) Board.DrawFoodAt(320 - 5 * MenuLabels[i].Length - 24, y + 10);
        }
        DrawScores(170, -1);
        DrawCardStatus(306);
        Font.Centered("D-PAD CHOOSES  START BEGINS", 336, 1, DimColor);
    }

    void DrawEntry()
    {
        Font.Centered("NEW HIGH SCORE", 24, 4, GoldColor);
        Video.Print(220, 124, $"SCORE {_score}   PLACE {_rank + 1}");
        _entry.Draw();
        Font.Centered("UP/DOWN LETTER  LEFT/RIGHT MOVE  START OK", 336, 1, DimColor);
    }

    void DrawGameOver()
    {
        Shade();
        Font.Centered("GAME OVER", 20, 3, Color.White);
        Font.Centered(_ending switch
        {
            Ending.Wall => "YOU HIT THE WALL",
            Ending.Self => "YOU ATE YOURSELF",
            Ending.Full => "YOU FILLED THE BOARD",
            _ => ""
        }, 96, 1, Color.White);
        Video.SetMultiplyColor(TitleColor);
        Video.Print(270, 122, $"SCORE {_score}");
        Video.SetMultiplyColor(Color.White);
        DrawScores(166, _rank);
        if (_saved)
            Font.Centered("SCORE SAVED TO THE MEMORY CARD", 306, 1, DimColor);
        else
            DrawCardStatus(306);
        Font.Centered("PRESS START", 336, 1, DimColor);
    }
}

static class Program
{
    static void Main()
    {
        Board.Load();
        var game = new Game();
        while (true)
        {
            game.Update();
            game.Draw();
            Time.EndFrame();
        }
    }
}
