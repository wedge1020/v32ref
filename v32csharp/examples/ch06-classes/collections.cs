// collections.cs: List, Dictionary, Queue, Stack and a generic method (chapter 6)
//   v32csharp collections.cs -Wno-alloc -o obj/collections.vbin --rom-xml=obj/collections.xml && ./Make.sh
#title "collections"
using System;
using System.Collections.Generic;

class Item : IComparable<Item>
{
    public string Name;
    public int Price;
    public Item(string name, int price) { Name = name; Price = price; }
    public int CompareTo(Item other) => Price - other.Price;
    public override string ToString() => $"{Name}:{Price}";
}

static class Program
{
    static T Largest<T>(List<T> items) where T : IComparable<T>
    {
        T best = items[0];
        foreach (T item in items)
            if (item.CompareTo(best) > 0) best = item;
        return best;
    }

    static void Main()
    {
        var shop = new List<Item> { new Item("sword", 50), new Item("apple", 3) };
        shop.Add(new Item("shield", 60));
        shop.Sort();
        Console.WriteLine(string.Join(" ", shop));
        shop.Sort((a, b) => string.Compare(a.Name, b.Name));
        Console.WriteLine(string.Join(" ", shop));
        Console.WriteLine($"largest {Largest(shop)}   cheap: {shop.FindAll(i => i.Price < 45).Count}");

        var bag = new Dictionary<string, int> { ["coin"] = 3, ["key"] = 1 };
        bag["coin"]++;
        bag.Remove("key");
        bag["map"] = 1;
        foreach (KeyValuePair<string, int> entry in bag)
            Console.Write($"{entry.Key}={entry.Value} ");
        Console.WriteLine();
        if (!bag.TryGetValue("gem", out int gems))
            Console.WriteLine($"no gem ({gems}); or: {bag.GetValueOrDefault("gem", -1)}");

        var turns = new Queue<string>();
        turns.Enqueue("red");
        turns.Enqueue("blue");
        var undo = new Stack<int>();
        undo.Push(1);
        undo.Push(2);
        Console.WriteLine($"{turns.Dequeue()} then {turns.Peek()}; popped {undo.Pop()}, {undo.Count} left");

        var numbers = new List<int> { 1, 2 };
        foreach (int n in numbers)
            if (numbers.Count < 4) numbers.Add(n);
        Console.WriteLine($"a List changed inside its foreach: {string.Join(",", numbers)}");

        Console.WriteLine(bag["gem"]);
    }
}
