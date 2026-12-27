// costs.cs: what each allocation costs in words and cycles (chapter 7)
//   v32csharp costs.cs -Wno-alloc -o obj/costs.vbin --rom-xml=obj/costs.xml && ./Make.sh
#title "costs"
using System;
using System.Collections.Generic;
using Vircon32;

class Bullet { public float X, Y, DX, DY; public bool Alive; }

class Scaler
{
    int factor = 3;
    public int Apply(int x) => x * factor;
    public Func<int, int> AsLambda() => x => x * factor;
}

class Bell
{
    public event Action Rang;
    public void Ring() => Rang?.Invoke();
}

static class Program
{
    const int Times = 100;
    static int usedBefore, cyclesBefore, loopCycles;

    static Bullet bullet;
    static int[] numbers;
    static string text, name = "slime";
    static object box;
    static Func<int, int> func;
    static int hp = 75;
    static Scaler scaler = new Scaler();
    static Bell bell = new Bell();

    static void Nothing() { }

    static void Begin()
    {
        Time.EndFrame();
        usedBefore = v32.HeapUsed();
        cyclesBefore = Time.CycleCounter();
    }

    static void End(string what)
    {
        int cycles = Time.CycleCounter() - cyclesBefore - loopCycles;
        int words = v32.HeapUsed() - usedBefore;
        Console.WriteLine($"{what,-28}{words / Times,5}{cycles / Times,8}");
    }

    static int Sum(params int[] values) => values.Length;

    static void Main()
    {
#if V32CSHARP_ARENA
        Console.WriteLine("--alloc=arena");
#elif V32CSHARP_GC
        Console.WriteLine("--alloc=gc");
#else
        Console.WriteLine("--alloc=malloc");
#endif
        Console.WriteLine("per operation               words  cycles");

        Time.EndFrame();
        int start = Time.CycleCounter();
        for (int i = 0; i < Times; i++) { }
        loopCycles = Time.CycleCounter() - start;

        Begin();
        for (int i = 0; i < Times; i++) bullet = new Bullet();
        End("new Bullet()");

        Begin();
        for (int i = 0; i < Times; i++) numbers = new int[16];
        End("new int[16]");

        Begin();
        for (int i = 0; i < Times; i++) text = "enemy: " + name;
        End("\"enemy: \" + name");

        Begin();
        for (int i = 0; i < Times; i++) text = $"HP {hp}";
        End("$\"HP {hp}\"");

        Begin();
        for (int i = 0; i < Times; i++) text = $"{name} HP {hp}/100";
        End("$\"{name} HP {hp}/100\"");

        Begin();
        for (int i = 0; i < Times; i++) box = hp;
        End("object box = hp");

        Begin();
        for (int i = 0; i < Times; i++) func = x => x + 1;
        End("lambda, captures nothing");

        Begin();
        for (int i = 0; i < Times; i++)
        {
            int bonus = i;
            func = x => x + bonus;
        }
        End("lambda, captures a local");

        Begin();
        for (int i = 0; i < Times; i++) func = scaler.Apply;
        End("method as a delegate");

        Begin();
        for (int i = 0; i < Times; i++) func = scaler.AsLambda();
        End("lambda that reads a field");

        bell.Rang += Nothing;
        Begin();
        for (int i = 0; i < Times; i++)
        {
            bell.Rang += Nothing;
            bell.Rang -= Nothing;
        }
        End("event: second += and -=");

        Begin();
        for (int i = 0; i < Times; i++) text = name.Substring(1);
        End("name.Substring(1)");

        Begin();
        for (int i = 0; i < Times; i++) hp = Sum(70, 3, 2) + 72;
        End("params call");

        Begin();
        for (int i = 0; i < Times; i++) Video.Print(0, 340, $"HP {hp}");
        End("Video.Print($\"HP {hp}\")");
    }
}
