// budget.cs: what things cost, in cycles of the 250000 a frame has (chapter 8)
//   v32csharp budget.cs -o obj/budget.vbin --rom-xml=obj/budget.xml && ./Make.sh
#title "Budget"
using System;
using Vircon32;

interface IMover { void Move(); }

class Mover : IMover
{
    public int X;
    public void Move() => X++;
    public virtual void Push() => X++;
}

static class Program
{
    const int Turns = 100;
    static int s_start, s_empty, s_count;
    static readonly string[] Names = new string[16];
    static readonly int[] Cycles = new int[16];

    static void Begin()
    {
        Time.EndFrame();                        // a fresh frame: the counter starts again at 0
        s_start = Time.CycleCounter();
    }

    // cycles of one turn, without the loop's own
    static void End(string name)
    {
        int cycles = (Time.CycleCounter() - s_start) / Turns;
        if (s_count == 0) s_empty = cycles;
        else cycles -= s_empty;
        Names[s_count] = name;
        Cycles[s_count++] = cycles;
    }

    static void Main()
    {
        var mover = new Mover();
        IMover face = mover;
        int sum = 0;
        float f = 1;

        Begin(); for (int i = 0; i < Turns; i++) { } End("an empty turn of a for loop");
        Begin(); for (int i = 0; i < Turns; i++) sum += i; End("int: sum += i");
        Begin(); for (int i = 0; i < Turns; i++) f = f * 1.01f + 1; End("float: f = f * 1.01f + 1");
        Begin(); for (int i = 0; i < Turns; i++) mover.Move(); End("a method call");
        Begin(); for (int i = 0; i < Turns; i++) mover.Push(); End("a virtual call");
        Begin(); for (int i = 0; i < Turns; i++) face.Move(); End("a call through an interface");
        Begin(); for (int i = 0; i < Turns; i++) Video.DrawRegionAt(i, 320); End("DrawRegionAt");
        Begin(); for (int i = 0; i < Turns; i++) Video.FillRect(i, 300, 16, 16, Color.Red); End("FillRect");
        Begin(); for (int i = 0; i < Turns; i++) Video.Print(i, 340, "SCORE 1234"); End("Print of 10 characters");
        Begin(); for (int i = 0; i < Turns; i++) Video.Print(i, 340, $"SCORE {i}"); End("Print of an interpolated string");

        Video.ClearScreen(Color.Black);
        for (int i = 0; i < s_count; i++)
            Video.Print(40, 30 + 24 * i, $"{Names[i],-34}{Cycles[i],6}");
        while (true) Time.EndFrame();
    }
}
