// scenes.cs: a title, a play scene and a game over screen behind one interface (chapter 8)
//   v32csharp scenes.cs -o obj/scenes.vbin --rom-xml=obj/scenes.xml && ./Make.sh
#title "Scenes"
using System;
using Vircon32;

interface IScene
{
    void Enter();
    IScene Update();        // returns the scene of the next frame
    void Draw();
}

static class Scenes
{
    public static readonly TitleScene Title = new TitleScene();
    public static readonly PlayScene Play = new PlayScene();
    public static readonly OverScene Over = new OverScene();
}

static class Text
{
    public static void Center(int y, string text) =>
        Video.Print((Video.ScreenWidth - 10 * text.Length) / 2, y, text);
}

class TitleScene : IScene
{
    private int _frames;

    public void Enter() => _frames = 0;

    public IScene Update()
    {
        _frames++;
        return Gamepad.IsPressed(Button.Start) ? Scenes.Play : this;
    }

    public void Draw()
    {
        Video.ClearScreen(Color.RGB(20, 24, 40));
        Text.Center(130, "CATCH THE SQUARE");
        if (_frames / 30 % 2 == 0) Text.Center(210, "PRESS START");
    }
}

class PlayScene : IScene
{
    private const int Size = 24, Speed = 6, Seconds = 10;
    private readonly Random _random = new Random(1);
    private int _x, _y, _targetX, _targetY, _framesLeft;
    private bool _paused;

    public int Score { get; private set; }

    public void Enter()
    {
        Score = 0;
        _x = 308;
        _y = 180;
        _framesLeft = Seconds * 60;
        _paused = false;
        MoveTarget();
    }

    private void MoveTarget()
    {
        _targetX = _random.Next(Video.ScreenWidth - Size);
        _targetY = _random.Next(40, Video.ScreenHeight - Size);
    }

    public IScene Update()
    {
        if (Gamepad.IsPressed(Button.Start)) _paused = !_paused;
        if (_paused) return this;

        if (Gamepad.IsHeld(Button.Left)) _x -= Speed;
        if (Gamepad.IsHeld(Button.Right)) _x += Speed;
        if (Gamepad.IsHeld(Button.Up)) _y -= Speed;
        if (Gamepad.IsHeld(Button.Down)) _y += Speed;
        _x = Math.Clamp(_x, 0, Video.ScreenWidth - Size);
        _y = Math.Clamp(_y, 40, Video.ScreenHeight - Size);

        if (Math.Abs(_x - _targetX) < Size && Math.Abs(_y - _targetY) < Size)
        {
            Score++;
            MoveTarget();
        }
        return --_framesLeft == 0 ? Scenes.Over : this;
    }

    public void Draw()
    {
        Video.ClearScreen(Color.Black);
        Video.FillRect(_targetX, _targetY, Size, Size, Color.Yellow);
        Video.FillRect(_x, _y, Size, Size, Color.Cyan);
        Video.Print(10, 8, $"SCORE {Score}");
        Video.Print(530, 8, $"TIME {(_framesLeft + 59) / 60}");
        if (_paused) Text.Center(170, "PAUSED");
    }
}

class OverScene : IScene
{
    private int _best;
    private string _scoreLine, _bestLine;

    // Center is our own method, so what it gets is an ordinary string: made once, freed here
    public void Enter()
    {
        _best = Math.Max(_best, Scenes.Play.Score);
        v32.Delete(_scoreLine);
        v32.Delete(_bestLine);
        _scoreLine = $"SCORE {Scenes.Play.Score}";
        _bestLine = $"BEST {_best}";
    }

    public IScene Update() => Gamepad.IsPressed(Button.Start) ? Scenes.Title : this;

    public void Draw()
    {
        Video.ClearScreen(Color.RGB(60, 16, 16));
        Text.Center(100, "TIME UP");
        Text.Center(170, _scoreLine);
        Text.Center(200, _bestLine);
        Text.Center(260, "PRESS START");
    }
}

static class Program
{
    static void Main()
    {
        IScene scene = Scenes.Title;
        scene.Enter();
        while (true)
        {
            IScene next = scene.Update();
            if (next != scene)
            {
                scene = next;
                scene.Enter();
            }
            scene.Draw();
            Time.EndFrame();
        }
    }
}
