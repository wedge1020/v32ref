// collect.cs: what one collection costs (chapter 7)
//   v32csharp collect.cs --alloc=gc -o obj/collect.vbin --rom-xml=obj/collect.xml && ./Make.sh
#title "collect"
using System;
using System.Collections.Generic;
using Vircon32;

class Node { public Node Next; public int Value; }
class Leaf { public int A, B; }

static class Program
{
    static Node chain;
    static Leaf[] leaves;
    static int[] table;

    static void Measure(string what)
    {
        v32.GCCollect();
        Time.EndFrame();
        int frame = Time.FrameCounter(), start = Time.CycleCounter();
        v32.GCCollect();
        int cycles = (Time.FrameCounter() - frame) * 250000 + Time.CycleCounter() - start;
        Console.WriteLine($"{what,-34}{v32.HeapUsed(),8}{cycles,10}");
    }

    static void Chain(int length)
    {
        chain = null;
        for (int i = 0; i < length; i++) chain = new Node { Next = chain, Value = i };
    }

    static void Main()
    {
        Console.WriteLine("live on the heap                     words    cycles");
        Measure("nothing");
        Chain(100);
        Measure("100 objects with a reference");
        Chain(1000);
        Measure("1000 objects with a reference");
        Chain(4000);
        Measure("4000 objects with a reference");
        chain = null;
        leaves = new Leaf[1000];
        for (int i = 0; i < leaves.Length; i++) leaves[i] = new Leaf();
        Measure("1000 objects with none, in array");
        leaves = null;
        table = new int[100000];
        Measure("one int[100000]");
        table = null;

        v32.GCCollect();
        Time.EndFrame();
        for (int i = 0; i < 1000; i++) chain = new Node();
        chain = null;
        int before = v32.HeapUsed();
        int frame = Time.FrameCounter(), start = Time.CycleCounter();
        v32.GCCollect();
        int cycles = (Time.FrameCounter() - frame) * 250000 + Time.CycleCounter() - start;
        Console.WriteLine($"1000 dead objects: {before} words -> {v32.HeapUsed()}, {cycles} cycles");
        Console.WriteLine($"collections: {v32.GCCount()}");
        Console.WriteLine($"GCIdle(20000) now: {v32.GCIdle(20000)}");
    }
}
