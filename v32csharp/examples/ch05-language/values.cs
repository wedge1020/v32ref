// values.cs: enums, structs, properties, patterns and switch expressions (chapter 5)
//   v32csharp values.cs -o obj/values.vbin --rom-xml=obj/values.xml && ./Make.sh
#title "values"
using System;

enum Direction { Up, Right, Down, Left }

[Flags]
enum Keys : byte { None = 0, Red = 1, Blue = 2 }

struct Vec
{
    public float X, Y;
    public Vec(float x, float y) { X = x; Y = y; }
    public float Length => Math.Sqrt(X * X + Y * Y);
    public static Vec operator +(Vec a, Vec b) => new Vec(a.X + b.X, a.Y + b.Y);
    public override string ToString() => $"({X}, {Y})";
}

class Hero
{
    int health = 100;
    public string Name { get; init; } = "nobody";
    public int Score { get; private set; }
    public bool Alive => health > 0;
    public int Health
    {
        get => health;
        set => health = Math.Clamp(value, 0, 100);
    }
    public void Add(int points) => Score += points;
}

static class Program
{
    static string Describe(object thing) => thing switch
    {
        int n when n < 0 => "a debt",
        int n => $"the number {n}",
        string s => $"the text {s}",
        Direction.Up => "up",
        Direction => "some other way",
        null => "nothing",
        _ => "something else"
    };

    static void Main()
    {
        Direction d = Direction.Down;
        Console.WriteLine($"{d} {(int)d} {(Direction)7}");
        Keys held = Keys.Red | Keys.Blue;
        Console.WriteLine($"{held} {held.HasFlag(Keys.Blue)}");

        Vec a = new Vec(1, 2);
        Vec copy = a;
        copy.X = 9;
        Console.WriteLine($"a {a}  copy {copy}  sum {a + copy}  length {a.Length:F3}");
        object boxed = a;
        a.X = 5;
        Console.WriteLine($"boxed {boxed}  a {a}");

        var hero = new Hero { Name = "Ada" };
        hero.Health -= 130;
        hero.Add(50);
        Console.WriteLine($"{hero.Name}: health {hero.Health}, alive {hero.Alive}, score {hero.Score}");

        object[] things = { -3, 12, "key", Direction.Up, Direction.Left, null, 2.5f };
        foreach (object thing in things)
            Console.WriteLine(Describe(thing));

        int level = 3;
        Console.WriteLine($"early: {level is > 0 and < 5}");
    }
}
