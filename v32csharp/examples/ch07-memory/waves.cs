// waves.cs: one program under --alloc=malloc, arena and gc (chapter 7)
//   v32csharp waves.cs --gc-threshold=20000 -o obj/waves.vbin --rom-xml=obj/waves.xml && ./Make.sh
// add --alloc=arena or --alloc=gc for the other modes, -DLEAK to free nothing
#title "waves"
using System;
using System.Collections.Generic;
using Vircon32;

class Enemy
{
    public string Name;
    public int Hp;
}

static class Program
{
    const int Waves = 100, PerWave = 50;

    static int Fight(int wave)
    {
        var enemies = new List<Enemy>();
        for (int i = 0; i < PerWave; i++)
            enemies.Add(new Enemy { Name = $"orc {wave}.{i}", Hp = 10 + i });

        int total = 0;
        foreach (Enemy e in enemies) total += e.Hp;

#if V32CSHARP_MALLOC && !LEAK
        foreach (Enemy e in enemies)
        {
            v32.Delete(e.Name);
            v32.Delete(e);
        }
        v32.Delete(enemies);
#endif
        return total;
    }

    static void Main()
    {
        int worst = 0, total = 0;
        Console.WriteLine("after wave    heap words");
        for (int wave = 1; wave <= Waves; wave++)
        {
            Time.EndFrame();
            int frame = Time.FrameCounter(), start = Time.CycleCounter();
#if V32CSHARP_ARENA && !LEAK
            int mark = v32.ArenaMark();
#endif
            total += Fight(wave);
#if V32CSHARP_ARENA && !LEAK
            v32.ArenaRelease(mark);
#endif
            int cycles = (Time.FrameCounter() - frame) * 250000 + Time.CycleCounter() - start;
            if (cycles > worst) worst = cycles;
            if (wave == 1 || wave % 20 == 0)
            {
                int words = v32.HeapUsed();
                Console.WriteLine($"{wave,10}{words,14}");
            }
        }
        Console.WriteLine($"total hp {total}, worst wave {worst} cycles, {v32.GCCount()} collections");
    }
}
