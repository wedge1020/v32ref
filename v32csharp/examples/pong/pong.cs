// pong.cs: the finished Pong, for one or two players or two computers (chapter 12)
//   v32csharp pong.cs -o obj/pong.vbin --rom-xml=obj/pong.xml && ./Make.sh
//
// Title: UP and DOWN choose 1 player, 2 players or a demo; START plays and pauses.
// The d-pad moves the paddle: gamepad 1 on the left, gamepad 2 on the right.
// The first side to 7 wins.
#title "Pong"
#version "1.0"
#texture Sheet "assets/pong.png"
#sound HitSound "assets/hit.wav"
#sound WallSound "assets/wall.wav"
#sound PointSound "assets/point.wav"
#sound OverSound "assets/over.wav"
using System;
using Vircon32;

enum State { Title, Serve, Play, Point, Paused, GameOver }

enum BallEvent { None, Wall, OutLeft, OutRight }

static class Court
{
    public const int WallHeight = 12, Top = 12, Bottom = 348;
    public const int MidX = 320, MidY = 180;
    const int PaddleRegion = 0, BallRegion = 1, NetRegion = 2, DigitRegion = 10;

    static readonly int WallColor = Color.RGB(70, 90, 150);
    public static readonly int NetColor = Color.RGB(60, 72, 110);

    // everything on the court is drawn this far off: the shake after a point
    public static int ShakeX, ShakeY;

    public static void Load()
    {
        Video.SelectTexture(Sheet);
        Video.SelectRegion(PaddleRegion);
        Video.DefineRegion(0, 0, 11, 71, 6, 36);       // placed by its centre
        Video.SelectRegion(BallRegion);
        Video.DefineRegion(16, 0, 31, 15, 24, 8);      // by its centre
        Video.SelectRegion(NetRegion);
        Video.DefineRegion(40, 0, 43, 15, 40, 0);      // by its top left corner
        for (int n = 0; n <= 9; n++)
        {
            Video.SelectRegion(DigitRegion + n);
            Video.DefineRegion(n * 32, 80, n * 32 + 31, 127, n * 32, 80);
        }
    }

    static void Put(int region, float x, float y, int tint)
    {
        Video.SelectRegion(region);
        Video.SetMultiplyColor(tint);
        Video.DrawRegionAt((int)x + ShakeX, (int)y + ShakeY);
        Video.SetMultiplyColor(Color.White);
    }

    public static void Fill(int x, int y, int width, int height, int color) =>
        Video.FillRect(x + ShakeX, y + ShakeY, width, height, color);

    public static void Draw()
    {
        Video.ClearScreen(Color.RGB(12, 16, 32));
        Fill(0, 0, 640, WallHeight, WallColor);
        Fill(0, Bottom, 640, WallHeight, WallColor);
        for (int y = Top + 4; y <= Bottom - 9; y += 28)
            Put(NetRegion, MidX - 2, y, NetColor);
    }

    public static void DrawPaddle(Paddle p) => Put(PaddleRegion, p.X, p.Y, p.Tint);
    public static void DrawBall(Ball b) => Put(BallRegion, b.X, b.Y, Color.White);
    public static void DrawScore(int score, int x, int tint) => Put(DigitRegion + score, x, Top + 14, tint);
}

// text in the BIOS font, enlarged: each character is a region of the BIOS texture, 10 x 20 pixels
static class Font
{
    public static void Draw(string text, int x, int y, int scale, int color)
    {
        Video.SelectTexture(Video.BiosTexture);
        Video.SetMultiplyColor(color);
        Video.SetDrawingScale(scale, scale);
        foreach (char c in text)
        {
            Video.SelectRegion(c);
            Video.DrawRegionZoomedAt(x, y);
            x += 10 * scale;
        }
        Video.SetDrawingScale(1, 1);
        Video.SetMultiplyColor(Color.White);
        Video.SelectTexture(Sheet);
    }

    public static void Centered(string text, int y, int scale, int color) =>
        Draw(text, (640 - text.Length * 10 * scale) / 2, y, scale, color);
}

static class Sfx
{
    const int HitChannel = 0, WallChannel = 1, ScoreChannel = 2;

    static void Start(int sound, int channel, float volume, float speed)
    {
        Audio.PlaySoundInChannel(sound, channel);
        Audio.SelectChannel(channel);
        Audio.SetChannelVolume(volume);
        Audio.SetChannelSpeed(speed);
    }

    // a little higher or lower each time
    static float Vary(Random random, float spread) => 1 + spread * (random.NextSingle() * 2 - 1);

    public static void Hit(Random r) => Start(HitSound, HitChannel, 0.7f, Vary(r, 0.06f));
    public static void Wall(Random r) => Start(WallSound, WallChannel, 0.6f, Vary(r, 0.04f));
    public static void Point() => Start(PointSound, ScoreChannel, 0.8f, 1);
    public static void Over() => Start(OverSound, ScoreChannel, 0.8f, 1);
}

// whoever plays a paddle: says how far to move it this frame
interface IController
{
    float Steer(Paddle paddle, Ball ball);
    void Reset();
}

class HumanController : IController
{
    const float Speed = 6;
    readonly int _port;

    public HumanController(int port) { _port = port; }

    public float Steer(Paddle paddle, Ball ball)
    {
        Gamepad.Select(_port);
        float dy = 0;
        if (Gamepad.IsHeld(Button.Up)) dy -= Speed;
        if (Gamepad.IsHeld(Button.Down)) dy += Speed;
        return dy;
    }

    public void Reset() { }
}

// slow on purpose: it reacts late, aims with an error, sometimes aims badly, and cannot
// outrun a fast steep ball
class CpuController : IController
{
    const float Speed = 4.4f;       // a human's is 6
    const int Reaction = 14;        // frames before it reacts to a ball coming at it
    const int Think = 8;            // frames between two changes of its aim
    const int AimError = 22;        // pixels
    const int Blunder = 7;          // 1 return in 7 it aims badly
    const float DeadZone = 4;       // close enough

    readonly Random _random;
    int _delay, _think;
    float _target, _blunder;
    bool _incoming;

    public CpuController(Random random)
    {
        _random = random;
        Reset();
    }

    public void Reset()
    {
        _delay = Reaction;
        _think = 0;
        _target = Court.MidY;
        _blunder = 0;
        _incoming = false;
    }

    public float Steer(Paddle paddle, Ball ball)
    {
        if (ball.Vx * paddle.Facing >= 0)
        {
            // going away: wait in the middle, and be slow to notice the next ball
            _target = Court.MidY;
            _delay = Reaction;
            _incoming = false;
        }
        else
        {
            if (!_incoming)
            {
                // it has just turned towards us: decide, for this return, whether to blunder
                _blunder = 0;
                if (_random.Next(Blunder) == 0)
                    _blunder = (_random.Next(2) * 2 - 1) * Paddle.Height * 0.8f;
                _think = 0;
                _incoming = true;
            }
            if (_delay > 0)
                _delay--;
            else if (--_think <= 0)
            {
                _target = ball.Y + _blunder + _random.Next(-AimError, AimError + 1);
                _think = Think;
            }
        }

        float distance = _target - paddle.Y;
        return Math.Abs(distance) < DeadZone ? 0 : Math.Clamp(distance, -Speed, Speed);
    }
}

class Paddle
{
    public const int Width = 12, Height = 72, Margin = 28;

    public float X { get; }
    public float Y { get; private set; }
    public int Facing { get; }          // the way the ball leaves it: +1 right, -1 left
    public int Tint { get; }
    public IController Controller { get; private set; }

    public Paddle(float x, int facing, int tint, IController controller)
    {
        X = x;
        Facing = facing;
        Tint = tint;
        Take(controller);
    }

    // back to the middle, with a new player
    public void Take(IController controller)
    {
        Controller = controller;
        controller.Reset();
        Y = Court.MidY;
    }

    public void Update(Ball ball) =>
        Y = Math.Clamp(Y + Controller.Steer(this, ball),
                       Court.Top + Height / 2, Court.Bottom - Height / 2);
}

class Ball
{
    public const int Size = 16, Radius = 8;
    const float ServeSpeed = 5, Acceleration = 0.5f, MaxSpeed = 12;
    const float MaxAngle = 1.0472f;         // 60 degrees
    const float ServeSpread = 0.35f;        // about 20 degrees either way

    public float X { get; private set; }
    public float Y { get; private set; }
    public float Vx { get; private set; }
    public float Vy { get; private set; }
    public int Hits { get; private set; }   // paddle hits in this rally
    float _speed;

    public void Reset()
    {
        X = Court.MidX;
        Y = Court.MidY;
        Vx = Vy = 0;
        Hits = 0;
    }

    public void Serve(int direction, Random random)
    {
        float angle = (random.NextSingle() * 2 - 1) * ServeSpread;
        _speed = ServeSpeed;
        Hits = 0;
        Vx = direction * _speed * Math.Cos(angle);
        Vy = _speed * Math.Sin(angle);
    }

    public BallEvent Move()
    {
        var result = BallEvent.None;
        X += Vx;
        Y += Vy;
        if (Y - Radius < Court.Top)
        {
            Y = Court.Top + Radius;         // back inside, so that it cannot stick in the wall
            Vy = -Vy;
            result = BallEvent.Wall;
        }
        else if (Y + Radius > Court.Bottom)
        {
            Y = Court.Bottom - Radius;
            Vy = -Vy;
            result = BallEvent.Wall;
        }
        if (X < -Radius) result = BallEvent.OutLeft;
        else if (X > 640 + Radius) result = BallEvent.OutRight;
        return result;
    }

    // if the ball meets the paddle: the further from its middle, the steeper it leaves, and faster
    public bool Bounce(Paddle paddle)
    {
        float halfWidth = (Paddle.Width + Size) / 2f;
        float halfHeight = (Paddle.Height + Size) / 2f;
        int facing = paddle.Facing;

        if (Vx * facing >= 0) return false;                 // going away from it
        if ((X - paddle.X) * facing < 0) return false;      // already behind it
        if (Math.Abs(X - paddle.X) > halfWidth || Math.Abs(Y - paddle.Y) > halfHeight) return false;

        float angle = (Y - paddle.Y) / halfHeight * MaxAngle;
        _speed = Math.Min(_speed + Acceleration, MaxSpeed);
        Vx = facing * _speed * Math.Cos(angle);
        Vy = _speed * Math.Sin(angle);
        X = paddle.X + facing * halfWidth;                  // out of the paddle, onto its face
        Hits++;
        return true;
    }
}

class Game
{
    const int WinScore = 7;                 // one digit: the score is drawn with one glyph
    const int ServeFrames = 75, PointFrames = 90;

    static readonly string[] MenuLabels = { "1 PLAYER", "2 PLAYERS", "DEMO" };
    static readonly int[] MenuHumans = { 1, 2, 0 };
    static readonly int LeftColor = Color.RGB(120, 210, 255);
    static readonly int RightColor = Color.RGB(255, 170, 90);
    static readonly int TextColor = Color.RGB(230, 235, 255);

    // everything the game needs is made once, here: nothing is allocated while it runs
    readonly Random _random = new Random();
    readonly Ball _ball = new Ball();
    readonly HumanController[] _humans = { new HumanController(0), new HumanController(1) };
    readonly CpuController[] _cpus;
    readonly Paddle[] _paddles;
    readonly int[] _score = new int[2];

    State _state, _pausedFrom;
    int _menu, _players, _clock, _serveDirection, _winner, _bestRally, _flash, _shake;
    string _headline = "", _rallyText = "";

    public Game()
    {
        _cpus = new[] { new CpuController(_random), new CpuController(_random) };
        _paddles = new[]
        {
            new Paddle(Paddle.Margin + Paddle.Width / 2, 1, LeftColor, _cpus[0]),
            new Paddle(640 - Paddle.Margin - Paddle.Width / 2, -1, RightColor, _cpus[1])
        };
        ChangeState(State.Title);
    }

    // every change of state goes through here, so entering a state is set up in one place
    void ChangeState(State next)
    {
        switch (next)
        {
            case State.Title:
                _paddles[0].Take(_cpus[0]);
                _paddles[1].Take(_cpus[1]);
                _score[0] = _score[1] = 0;
                _ball.Reset();
                break;
            case State.Serve:
                _ball.Reset();
                _clock = ServeFrames;
                break;
            case State.Play:
                _ball.Serve(_serveDirection, _random);
                break;
            case State.Point:
                _clock = PointFrames;
                _flash = 10;
                _shake = 16;
                Sfx.Point();
                break;
            case State.GameOver:
                _headline = _players == 1 ? (_winner == 0 ? "YOU WIN!" : "CPU WINS!")
                                          : (_winner == 0 ? "LEFT WINS!" : "RIGHT WINS!");
                v32.Free(_rallyText);       // the last match's (freeing a literal does nothing)
                _rallyText = $"LONGEST RALLY: {_bestRally}";
                Sfx.Over();
                break;
        }
        _state = next;
    }

    void NewMatch()
    {
        _players = MenuHumans[_menu];
        for (int i = 0; i < 2; i++)
        {
            IController controller = i < _players ? _humans[i] : _cpus[i];
            _paddles[i].Take(controller);
            _score[i] = 0;
        }
        _winner = -1;
        _bestRally = 0;
        _serveDirection = _random.Next(2) * 2 - 1;
        ChangeState(State.Serve);
    }

    // gamepad 1's START always pauses; gamepad 2's only with two players
    bool StartPressed()
    {
        Gamepad.Select(0);
        bool pressed = Gamepad.IsPressed(Button.Start);
        if (_players == 2)
        {
            Gamepad.Select(1);
            pressed |= Gamepad.IsPressed(Button.Start);
        }
        return pressed;
    }

    void MovePaddles()
    {
        foreach (Paddle p in _paddles) p.Update(_ball);
    }

    void Pause()
    {
        _pausedFrom = _state;
        _state = State.Paused;
    }

    void UpdateTitle()
    {
        Gamepad.Select(0);
        if (Gamepad.IsPressed(Button.Up)) _menu = (_menu + 2) % 3;
        if (Gamepad.IsPressed(Button.Down)) _menu = (_menu + 1) % 3;
        if (Gamepad.IsPressed(Button.Start) || Gamepad.IsPressed(Button.A)) NewMatch();
    }

    void UpdateServe()
    {
        MovePaddles();
        if (StartPressed()) Pause();
        else if (--_clock <= 0) ChangeState(State.Play);
    }

    void UpdatePlay()
    {
        MovePaddles();

        BallEvent moved = _ball.Move();
        if (moved == BallEvent.Wall) Sfx.Wall(_random);

        foreach (Paddle p in _paddles)
        {
            if (_ball.Bounce(p))
            {
                Sfx.Hit(_random);
                _bestRally = Math.Max(_bestRally, _ball.Hits);
            }
        }

        if (moved == BallEvent.OutLeft) ScorePoint(1);
        else if (moved == BallEvent.OutRight) ScorePoint(0);
        else if (StartPressed()) Pause();
    }

    void ScorePoint(int side)
    {
        _score[side]++;
        _serveDirection = _paddles[side].Facing;        // towards the one who lost the point
        if (_score[side] >= WinScore) _winner = side;
        ChangeState(State.Point);
    }

    void UpdatePoint()
    {
        MovePaddles();
        if (_flash > 0) _flash--;
        if (_shake > 0) _shake--;
        if (--_clock <= 0)
            ChangeState(_winner >= 0 ? State.GameOver : State.Serve);
    }

    public void Update()
    {
        switch (_state)
        {
            case State.Title: UpdateTitle(); break;
            case State.Serve: UpdateServe(); break;
            case State.Play: UpdatePlay(); break;
            case State.Point: UpdatePoint(); break;
            case State.Paused:
                // straight back, not through ChangeState: that would serve a new ball
                if (StartPressed()) _state = _pausedFrom;
                break;
            case State.GameOver:
                Gamepad.Select(0);
                if (Gamepad.IsPressed(Button.Start)) ChangeState(State.Title);
                break;
        }
    }

    public void Draw()
    {
        Court.ShakeX = _shake > 0 ? _random.Next(-_shake, _shake + 1) / 3 : 0;
        Court.ShakeY = _shake > 0 ? _random.Next(-_shake, _shake + 1) / 3 : 0;

        Court.Draw();
        if (_state != State.Title)
        {
            Court.DrawScore(_score[0], Court.MidX - 106, LeftColor);
            Court.DrawScore(_score[1], Court.MidX + 74, RightColor);
        }
        foreach (Paddle p in _paddles) Court.DrawPaddle(p);

        // the ball is hidden while a point is shown, and blinks while it waits to be served
        bool showBall = _state switch
        {
            State.Play or State.Paused => true,
            State.Serve => _clock / 8 % 2 == 0,
            _ => false
        };
        if (showBall) Court.DrawBall(_ball);

        if (_state == State.Title) DrawTitle();
        else if (_state == State.Paused) DrawPaused();
        else if (_state == State.GameOver) DrawGameOver();

        if (_flash > 0) Court.Fill(0, 0, 640, 360, Color.RGBA(255, 255, 255, _flash * 8));
    }

    void DrawTitle()
    {
        Font.Centered("PONG", 50, 6, TextColor);
        for (int i = 0; i < MenuLabels.Length; i++)
            Font.Centered(MenuLabels[i], 176 + i * 42, 2, i == _menu ? LeftColor : Court.NetColor);
        if (Time.FrameCounter() / 30 % 2 == 0)
            Font.Centered("UP / DOWN choose, START plays", 322, 1, TextColor);
    }

    void DrawPaused()
    {
        Court.Fill(0, 0, 640, 360, Color.RGBA(0, 0, 0, 140));
        Font.Centered("PAUSED", 150, 4, TextColor);
        Font.Centered("START to resume", 220, 1, TextColor);
    }

    void DrawGameOver()
    {
        Court.Fill(0, 0, 640, 360, Color.RGBA(0, 0, 0, 140));
        Font.Centered(_headline, 120, 4, TextColor);
        Font.Centered(_rallyText, 200, 2, TextColor);
        Font.Centered("START: title", 250, 1, TextColor);
    }
}

static class Program
{
    static void Main()
    {
        Court.Load();
        var game = new Game();
        while (true)
        {
            game.Update();
            game.Draw();
            Time.EndFrame();
        }
    }
}
