// pong1.cs: step 1 of Pong, the court and two paddles (chapter 12)
//   v32csharp pong1.cs -o obj/pong1.vbin --rom-xml=obj/pong1.xml && ./Make.sh
#title "Pong step 1"
#texture Sheet "assets/pong.png"
using System;
using Vircon32;

static class Court
{
    public const int WallHeight = 12, Top = 12, Bottom = 348;
    public const int MidX = 320, MidY = 180;
    const int PaddleRegion = 0, NetRegion = 2;

    public static void Load()
    {
        Video.SelectTexture(Sheet);
        Video.SelectRegion(PaddleRegion);
        Video.DefineRegion(0, 0, 11, 71, 6, 36);       // placed by its centre
        Video.SelectRegion(NetRegion);
        Video.DefineRegion(40, 0, 43, 15, 40, 0);      // placed by its top left corner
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

    public static void DrawPaddle(Paddle paddle)
    {
        Video.SelectRegion(PaddleRegion);
        Video.SetMultiplyColor(paddle.Tint);
        Video.DrawRegionAt((int)paddle.X, (int)paddle.Y);
        Video.SetMultiplyColor(Color.White);
    }
}

class Paddle
{
    public const int Width = 12, Height = 72, Margin = 28;
    const float Speed = 6;
    readonly int _port;

    public float X { get; }
    public float Y { get; private set; } = Court.MidY;
    public int Tint { get; }

    public Paddle(float x, int port, int tint)
    {
        X = x;
        _port = port;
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

static class Program
{
    static void Main()
    {
        Court.Load();
        var left = new Paddle(Paddle.Margin + Paddle.Width / 2, 0, Color.RGB(120, 210, 255));
        var right = new Paddle(640 - Paddle.Margin - Paddle.Width / 2, 1, Color.RGB(255, 170, 90));

        while (true)
        {
            left.Update();
            right.Update();

            Court.Draw();
            Court.DrawPaddle(left);
            Court.DrawPaddle(right);
            Time.EndFrame();
        }
    }
}
