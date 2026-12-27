// blast.cs: a program with a bug, to find with the debugger (chapter 16)
//   v32csharp blast.cs -g -o obj/blast.vbin --rom-xml=obj/blast.xml && ./Make.sh
// The bomb should hurt every monster. One of them never notices.

#title "blast"

using System;

class Monster
{
    public string Name;
    public int Health;

    public Monster(string name, int health)
    {
        Name = name;
        Health = health;
    }

    public void Hurt(int damage)
    {
        Health -= damage;
    }
}

static class Program
{
    static int total;

    static void Blast(Monster[] monsters, int damage)
    {
        for (int i = 0; i < monsters.Length - 1; i++)
        {
            monsters[i].Hurt(damage);
            total += damage;
        }
    }

    static void Main()
    {
        var monsters = new[]
        {
            new Monster("bat", 12),
            new Monster("slime", 30),
            new Monster("ghost", 25),
        };
        Blast(monsters, 10);
        foreach (var m in monsters)
            Console.WriteLine($"{m.Name,-6}{m.Health,4}");
        Console.WriteLine($"damage done: {total}");
    }
}
