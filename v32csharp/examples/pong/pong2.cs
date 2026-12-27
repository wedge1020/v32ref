// pong2.cs: step 2 of Pong, a ball, the bounces and the score, for two players (chapter 12)
//   v32csharp pong2.cs -o obj/pong2.vbin --rom-xml=obj/pong2.xml && ./Make.sh
#title "Pong step 2"
#texture Sheet "assets/pong.png"
using System;
using Vircon32;

static class Court
{
    public const int WallHeight = 12, Top = 12, Bottom = 348;
    public const int MidX = 320, MidY = 180;
    const int PaddleRegion = 0, BallRegion = 1, NetRegion = 2, DigitRegion = 10;

    public static void Load()
    {
        Video.SelectTexture(Sheet);
        Video.SelectRegion(PaddleRegion);
        Video.DefineRegion(0, 0, 11, 71, 6, 36);
        Video.SelectRegion(BallRegion);
        Video.DefineRegion(16, 0, 31, 15, 24, 8);
        Video.SelectRegion(NetRegion);
        Video.DefineRegion(40, 0, 43, 15, 40, 0);
        for (int n = 0; n <= 9; n++)
        {
            Video.SelectRegion(DigitRegion + n);
            Video.DefineRegion(n * 32, 80, n * 32 + 31, 127, n * 32, 80);
        }
    }

    public static void Draw()
    {
        int wall = Color.RGB(70, 90, 150);
        Video.ClearScreen(Color.RGB(12, 16, 32));
        Video.FillRect(0, 0, 640, WallHeight, wall);
        Video.FillRect(0, Bottom, 640, WallHeight, wall);
        Video.SelectRegion(NetRegion);
        Video.SetMultiplyColor(Color.RGB(60, 72, 110));
        for (int y = Top + 4; y <= Bottom - 9; y += 28)
            Video.DrawRegionAt(MidX - 2, y);
    }

    static void Put(int region, float x, float y, int tint)
    {
        Video.SelectRegion(region);
        Video.SetMultiplyColor(tint);
        Video.DrawRegionAt((int)x, (int)y);
        Video.SetMultiplyColor(Color.White);
    }

    public static void DrawPaddle(Paddle p) => Put(PaddleRegion, p.X, p.Y, p.Tint);
    public static void DrawBall(Ball b) => Put(BallRegion, b.X, b.Y, Color.White);
    public static void DrawScore(int score, int x, int tint) => Put(DigitRegion + score, x, Top + 14, tint);
}

class Paddle
{
    public const int Width = 12, Height = 72, Margin = 28;
    const float Speed = 6;
    readonly int _port;

    public float X { get; }
    public float Y { get; private set; } = Court.MidY;
    public int Tint { get; }
    public int Facing { get; }      // the way the ball leaves it: +1 right, -1 left

    public Paddle(float x, int port, int facing, int tint)
    {
        X = x;
        _port = port;
        Facing = facing;
        Tint = tint;
    }

    public void Update()
    {
        Gamepad.Select(_port);
        if (Gamepad.IsHeld(Button.Up)) Y -= Speed;
        if (Gamepad.IsHeld(Button.Down)) Y += Speed;
        Y = Math.Clamp(Y, Court.Top + Height / 2, Court.Bottom - Height / 2);
    }
}

class Ball
{
    public const int Size = 16, Radius = 8;
    const float ServeSpeed = 5, Acceleration = 0.5f, MaxSpeed = 12;
    const float MaxAngle = 1.0472f;         // 60 degrees
    const float ServeSpread = 0.35f;        // about 20 degrees either way
    const int ServeFrames = 75;

    public float X, Y;
    float _vx, _vy, _speed;
    int _direction, _wait;

    // back to the middle, to wait and then go: +1 right, -1 left
    public void ServeTowards(int direction)
    {
        X = Court.MidX;
        Y = Court.MidY;
        _direction = direction;
        _wait = ServeFrames;
    }

    void Launch(Random random)
    {
        float angle = (random.NextSingle() * 2 - 1) * ServeSpread;
        _speed = ServeSpeed;
        _vx = _direction * _speed * Math.Cos(angle);
        _vy = _speed * Math.Sin(angle);
    }

    public void Update(Random random)
    {
        if (_wait > 0)
        {
            if (--_wait == 0) Launch(random);
            return;
        }
        X += _vx;
        Y += _vy;
        if (Y - Radius < Court.Top)
        {
            Y = Court.Top + Radius;
            _vy = -_vy;
        }
        else if (Y + Radius > Court.Bottom)
        {
            Y = Court.Bottom - Radius;
            _vy = -_vy;
        }
    }

    public void Bounce(Paddle paddle)
    {
        float halfWidth = (Paddle.Width + Size) / 2f;
        float halfHeight = (Paddle.Height + Size) / 2f;
        int facing = paddle.Facing;

        if (_wait > 0 || _vx * facing >= 0) return;          // going away from it
        if ((X - paddle.X) * facing < 0) return;             // already behind it
        if (Math.Abs(X - paddle.X) > halfWidth || Math.Abs(Y - paddle.Y) > halfHeight) return;

        float angle = (Y - paddle.Y) / halfHeight * MaxAngle;
        _speed = Math.Min(_speed + Acceleration, MaxSpeed);
        _vx = facing * _speed * Math.Cos(angle);
        _vy = _speed * Math.Sin(angle);
        X = paddle.X + facing * halfWidth;
    }
}

static class Program
{
    static void Main()
    {
        Court.Load();
        var random = new Random();
        var paddles = new[]
        {
            new Paddle(Paddle.Margin + Paddle.Width / 2, 0, 1, Color.RGB(120, 210, 255)),
            new Paddle(640 - Paddle.Margin - Paddle.Width / 2, 1, -1, Color.RGB(255, 170, 90))
        };
        var scores = new int[2];
        var ball = new Ball();
        ball.ServeTowards(1);

        while (true)
        {
            foreach (Paddle p in paddles) p.Update();
            ball.Update(random);
            foreach (Paddle p in paddles) ball.Bounce(p);

            if (ball.X < -Ball.Radius)
            {
                scores[1]++;
                ball.ServeTowards(1);
            }
            else if (ball.X > 640 + Ball.Radius)
            {
                scores[0]++;
                ball.ServeTowards(-1);
            }
            if (scores[0] > 9 || scores[1] > 9)
                scores[0] = scores[1] = 0;

            Court.Draw();
            Court.DrawScore(scores[0], Court.MidX - 106, paddles[0].Tint);
            Court.DrawScore(scores[1], Court.MidX + 74, paddles[1].Tint);
            foreach (Paddle p in paddles) Court.DrawPaddle(p);
            Court.DrawBall(ball);
            Time.EndFrame();
        }
    }
}
