// cutscene.cs: an iterator as a script, one step every few frames (chapter 8)
//   v32csharp cutscene.cs -o obj/cutscene.vbin --rom-xml=obj/cutscene.xml && ./Make.sh
#title "Cutscene"
using System.Collections.Generic;
using Vircon32;

class Actor
{
    public int X, Y;
    public readonly int Tint;
    public Actor(int x, int y, int color) { X = x; Y = y; Tint = color; }
    public void Draw() => Video.FillRect(X, Y, 24, 40, Tint);
}

class Stage
{
    public Actor Hero, Elder;
    public string Line;
    public Actor Speaker;

    public void Reset()
    {
        Hero = Hero ?? new Actor(0, 220, Color.Cyan);
        Elder = Elder ?? new Actor(420, 220, Color.Orange);
        Hero.X = 40;
        Say(null, "");
    }

    public void Say(Actor who, string line) { Speaker = who; Line = line; }

    public void Draw()
    {
        Video.ClearScreen(Color.RGB(24, 32, 48));
        Video.FillRect(0, 260, 640, 100, Color.RGB(40, 90, 50));
        Hero.Draw();
        Elder.Draw();
        if (Speaker != null) Video.Print(Speaker.X - 100, 180, Line);
    }
}

// runs an iterator: each number it yields is how many frames to wait
class Script
{
    private IEnumerator<int> _steps;
    private int _wait;

    public bool Running => _steps != null;

    public void Start(IEnumerator<int> steps)
    {
        Stop();
        _steps = steps;
        _wait = 1;
    }

    public void Update()
    {
        if (_steps == null || --_wait > 0) return;
        if (_steps.MoveNext()) _wait = _steps.Current;
        else Stop();
    }

    public void Skip()
    {
        if (_steps == null) return;
        while (_steps.MoveNext()) { }           // every step, with no waiting
        Stop();
    }

    private void Stop()
    {
        if (_steps != null) v32.Delete(_steps);
        _steps = null;
    }
}

static class Program
{
    static readonly string[] Warning = { "The bridge is out.", "Take the north road." };

    static IEnumerator<int> Meeting(Stage stage)
    {
        Actor hero = stage.Hero, elder = stage.Elder;
        while (hero.X < 300)
        {
            hero.X += 2;
            yield return 1;
        }
        yield return 30;

        stage.Say(elder, "You took your time.");
        yield return 90;
        stage.Say(hero, "What happened?");
        yield return 90;
        foreach (string line in Warning)
        {
            stage.Say(elder, line);
            yield return 90;
        }

        stage.Say(null, "");
        for (int hop = 0; hop < 2; hop++)
        {
            hero.Y -= 16;
            yield return 8;
            hero.Y += 16;
            yield return 8;
        }
    }

    static void Main()
    {
        var stage = new Stage();
        var script = new Script();
        stage.Reset();
        script.Start(Meeting(stage));

        while (true)
        {
            if (script.Running)
            {
                if (Gamepad.IsPressed(Button.B)) script.Skip();
                script.Update();
            }
            else if (Gamepad.IsPressed(Button.A))
            {
                stage.Reset();
                script.Start(Meeting(stage));
            }

            stage.Draw();
            Video.Print(10, 8, script.Running ? "B: SKIP" : "A: AGAIN");
            Video.Print(440, 8, $"HEAP {v32.HeapUsed()}");
            Time.EndFrame();
        }
    }
}
