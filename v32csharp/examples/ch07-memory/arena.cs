// arena.cs: a mark per level and per frame, and the trap of a list that outlives one (chapter 7)
//   v32csharp arena.cs --alloc=arena -o obj/arena.vbin --rom-xml=obj/arena.xml && ./Make.sh
#title "arena"
using System;
using System.Collections.Generic;
using Vircon32;

class Particle { public int X, Y; }

static class Program
{
    static List<int> history = new List<int>();

    static void Frame(int frame)
    {
        int mark = v32.ArenaMark();
        var particles = new List<Particle>();
        for (int i = 0; i < 10; i++)
            particles.Add(new Particle { X = i, Y = frame });
        Console.WriteLine($"  frame {frame}: {v32.HeapUsed()} words in use");
        v32.ArenaRelease(mark);
    }

    static void Main()
    {
        int level = v32.ArenaMark();
        var map = new int[20, 15];
        Console.WriteLine($"level loaded: {v32.HeapUsed()} words in use");
        for (int frame = 1; frame <= 3; frame++) Frame(frame);
        Console.WriteLine($"between frames: {v32.HeapUsed()} words in use");
        v32.ArenaRelease(level);
        Console.WriteLine($"level over: {v32.HeapUsed()} words in use");

        int inside = v32.ArenaMark();
        for (int i = 0; i < 8; i++) history.Add(i);
        v32.ArenaRelease(inside);
        var other = new int[16];
        for (int i = 0; i < 16; i++) other[i] = 99;
        Console.WriteLine($"history holds {string.Join(",", history.ToArray())}");
    }
}
