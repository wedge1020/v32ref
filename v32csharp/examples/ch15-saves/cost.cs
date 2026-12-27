// cost.cs: what try, finally and throw cost in cycles (chapter 15)
//   v32csharp cost.cs --exceptions -o obj/cost.vbin --rom-xml=obj/cost.xml && ./Make.sh

#title "cost"

using System;
using Vircon32;

static class Program
{
    static int Plain(int n) => n + 1;

    static int Finally(int n)
    {
        try { return n + 1; }
        finally { n = 0; }
    }

    static int Caught(int n)
    {
        try { return n + 1; }
        catch (Exception) { return 0; }
    }

    static int Thrown(int n)
    {
        try { throw new InvalidOperationException("no"); }
        catch (InvalidOperationException e)
        {
            v32.Delete(e);
            return n + 1;
        }
    }

    static void Report(string what, Func<int, int> method)
    {
        Time.EndFrame();                    // start of a frame: the cycle counter is near 0
        int before = Time.CycleCounter();
        int n = 0;
        for (int i = 0; i < 100; i++) n = method(n);
        int cycles = Time.CycleCounter() - before;
        Console.WriteLine($"{what,-22}{cycles / 100,5} cycles a call");
    }

    static void Main()
    {
        Report("a plain method", Plain);
        Report("try ... finally", Finally);
        Report("try ... catch", Caught);
        Report("throw and catch", Thrown);
    }
}
