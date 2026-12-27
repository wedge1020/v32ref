// snake1.cs: step 1 of Snake, a snake that steers: the d-pad turns it, A makes it grow
// (chapter 13)
//   v32csharp snake1.cs -o obj/snake1.vbin --rom-xml=obj/snake1.xml && ./Make.sh
#title "Snake step 1"
#texture Sheet "assets/snake.png"
using System;
using System.Collections.Generic;
using Vircon32;

// clockwise from "right": +1 turns right, +2 reverses, and a head is turned a quarter for each
enum Dir { Right, Down, Left, Up }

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

    const int HeadRegion = 0, BodyRegion = 1, TailRegion = 2;
    const float QuarterTurn = 1.5707963f;

    public static void Load()
    {
        Video.SelectTexture(Sheet);
        Define(HeadRegion, 0, 0);
        Define(BodyRegion, 24, 0);
        Define(TailRegion, 48, 0);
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

    public static void DrawBody(Cell c, int tint) => Put(BodyRegion, c, tint);
    public static void DrawTail(Cell c, Dir pointing, int tint) => PutTurned(TailRegion, c, pointing, tint);
    public static void DrawHead(Cell c, Dir facing, int tint) => PutTurned(HeadRegion, c, facing, tint);
}

class Snake
{
    const int StartLength = 3;
    const int MaxTurns = 2;             // turns that can wait for the next steps

    // the body, tail first: a step enqueues a head and dequeues the tail
    readonly Queue<Cell> _body = new Queue<Cell>();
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
        for (int i = 0; i < StartLength; i++)
            Add(new Cell(Board.Width / 2 - StartLength + 1 + i, Board.Height / 2));
        Heading = Dir.Right;
        _grow = 0;
    }

    void Add(Cell c)
    {
        _body.Enqueue(c);
        Head = c;
    }

    public void Grow(int cells) => _grow += cells;

    public static Dir Back(Dir d) => (Dir)(((int)d + 2) % 4);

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

    // false if the next cell is off the board
    public bool Step()
    {
        if (_turns.Count > 0) Heading = _turns.Dequeue();

        Cell next = Head.Toward(Heading);
        if (!next.Inside) return false;

        if (_grow > 0)
            _grow--;
        else
            _body.Dequeue();
        Add(next);
        return true;
    }

    // the direction of the step from a cell to its neighbour
    static Dir Between(Cell from, Cell to)
    {
        if (to.X > from.X) return Dir.Right;
        if (to.X < from.X) return Dir.Left;
        return to.Y > from.Y ? Dir.Down : Dir.Up;
    }

    // from the tail to the head, each cell a little lighter than the one before
    public void Draw()
    {
        int n = _body.Count, i = 0;
        Cell tail = _body.Peek();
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
    }
}

static class Program
{
    const int StepFrames = 12;          // 5 steps a second

    static void Main()
    {
        Board.Load();
        var snake = new Snake();
        snake.Reset();
        int clock = StepFrames;

        while (true)
        {
            if (Gamepad.IsPressed(Button.Left)) snake.Turn(Dir.Left);
            if (Gamepad.IsPressed(Button.Right)) snake.Turn(Dir.Right);
            if (Gamepad.IsPressed(Button.Up)) snake.Turn(Dir.Up);
            if (Gamepad.IsPressed(Button.Down)) snake.Turn(Dir.Down);
            if (Gamepad.IsPressed(Button.A)) snake.Grow(3);

            if (--clock == 0)
            {
                clock = StepFrames;
                if (!snake.Step()) snake.Reset();
            }

            Video.ClearScreen(Color.Black);
            Board.Draw();
            snake.Draw();
            Video.Print(8, 0, $"D-PAD STEERS   A GROWS   LENGTH {snake.Length}");
            Time.EndFrame();
        }
    }
}
