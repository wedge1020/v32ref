// grow.cs: what a List that grows costs, next to one with its capacity set (chapter 7)
//   v32csharp grow.cs -o obj/grow.vbin --rom-xml=obj/grow.xml && ./Make.sh
#title "grow"
using System;
using System.Collections.Generic;
using Vircon32;

static class Program
{
    static void Fill(string what, List<int> list)
    {
        Time.EndFrame();
        int used = v32.HeapUsed(), start = Time.CycleCounter();
        int worst = 0, grows = 0;
        for (int i = 0; i < 200; i++)
        {
            int capacity = list.Capacity, before = Time.CycleCounter();
            list.Add(i);
            int cycles = Time.CycleCounter() - before;
            if (list.Capacity != capacity) grows++;
            if (cycles > worst) worst = cycles;
        }
        int total = Time.CycleCounter() - start;
        int words = v32.HeapUsed() - used;
        Console.WriteLine($"{what,-20}{grows,6}{words,7}{total,8}{worst,11}");
    }

    static void Main()
    {
        Console.WriteLine("200 Adds             grows  words  cycles  worst Add");
        var growing = new List<int>();
        Fill("new List<int>()", growing);
        var sized = new List<int>(200);
        Fill("new List<int>(200)", sized);
        v32.Delete(growing);
        v32.Delete(sized);
    }
}
