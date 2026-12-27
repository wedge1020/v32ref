// events.cs: delegates, lambdas, events and a first iterator (chapter 6)
//   v32csharp events.cs -Wno-alloc -o obj/events.vbin --rom-xml=obj/events.xml && ./Make.sh
#title "events"
using System;
using System.Collections.Generic;

delegate int Rule(int score);

class Door
{
    public event Action<string> Opened;
    public void Open(string who) => Opened?.Invoke(who);
}

static class Program
{
    static int Double(int score) => score * 2;

    static IEnumerable<int> Squares(int count)
    {
        for (int i = 1; i <= count; i++)
            yield return i * i;
    }

    static void Main()
    {
        Rule rule = Double;
        Console.WriteLine($"method group: {rule(21)}");

        int bonus = 100;
        Func<int, int> add = score => score + bonus;
        bonus = 500;
        Console.WriteLine($"captured variable, not value: {add(1)}");

        var later = new List<Func<int>>();
        for (int i = 0; i < 3; i++) later.Add(() => i);
        foreach (int n in new[] { 7, 8 }) later.Add(() => n);
        foreach (Func<int> f in later) Console.Write($"{f()} ");
        Console.WriteLine();

        var door = new Door();
        int openings = 0;
        Action<string> count = who => openings++;
        door.Opened += count;
        door.Opened += who => Console.WriteLine($"{who} opened the door");
        door.Open("Ada");
        door.Opened -= count;
        door.Open("Grace");
        Console.WriteLine($"counted {openings}");

        foreach (int square in Squares(5)) Console.Write($"{square} ");
        Console.WriteLine();
    }
}
