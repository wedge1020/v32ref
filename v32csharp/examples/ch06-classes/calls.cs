// calls.cs: what a static, virtual, interface and delegate call cost (chapter 6)
//   v32csharp calls.cs -o obj/calls.vbin --rom-xml=obj/calls.xml && ./Make.sh
#title "calls"
using System;
using Vircon32;

interface IStep { int Step(int x); }

class Stepper : IStep
{
    public int Plain(int x) => x + 1;
    public virtual int Virtual(int x) => x + 1;
    public int Step(int x) => x + 1;
}

static class Program
{
    const int Times = 1000;
    static int start, empty, total;

    static int Static(int x) => x + 1;

    static void Begin()
    {
        Time.EndFrame();
        start = Time.CycleCounter();
    }

    static void End(string what) =>
        Console.WriteLine($"{what,-18}{(Time.CycleCounter() - start - empty) / Times,3} cycles");

    static void Main()
    {
        var stepper = new Stepper();
        IStep step = stepper;
        Func<int, int> call = stepper.Plain;
        int n = 0;

        Begin();
        for (int i = 0; i < Times; i++) n = i;
        empty = Time.CycleCounter() - start;

        Begin();
        for (int i = 0; i < Times; i++) n = Static(i);
        End("static method");
        total += n;

        Begin();
        for (int i = 0; i < Times; i++) n = stepper.Plain(i);
        End("instance method");
        total += n;

        Begin();
        for (int i = 0; i < Times; i++) n = stepper.Virtual(i);
        End("virtual method");
        total += n;

        Begin();
        for (int i = 0; i < Times; i++) n = step.Step(i);
        End("interface method");
        total += n;

        Begin();
        for (int i = 0; i < Times; i++) n = call(i);
        End("delegate");
        total += n;
    }
}
