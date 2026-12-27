// classes.cs: inheritance, virtual methods, abstract classes and interfaces (chapter 6)
//   v32csharp classes.cs -Wno-alloc -o obj/classes.vbin --rom-xml=obj/classes.xml && ./Make.sh
#title "classes"
using System;
using System.Collections.Generic;

interface IHittable
{
    int Health { get; }
    void Hit(int damage);
}

abstract class Entity
{
    static int created;
    public static int Created => created;

    public int X { get; protected set; }

    protected Entity(int x)
    {
        X = x;
        created++;
    }

    public abstract string Name { get; }
    public virtual void Update() { }
    public override string ToString() => $"{Name} at {X}";
}

class Slime : Entity, IHittable
{
    public int Health { get; private set; } = 3;
    public Slime(int x) : base(x) { }
    public override string Name => "slime";
    public override void Update() => X -= 1;
    public void Hit(int damage) => Health -= damage;
}

class Bat : Entity
{
    public Bat(int x) : base(x) { }
    public override string Name => "bat";
    public override void Update() => X -= 4;
    public override string ToString() => base.ToString() + " (flying)";
}

static class Program
{
    static void Main()
    {
        var entities = new List<Entity> { new Slime(300), new Bat(500) };
        foreach (Entity e in entities)
        {
            e.Update();
            Console.WriteLine(e);
        }

        foreach (Entity e in entities)
            if (e is IHittable target)
            {
                target.Hit(1);
                Console.WriteLine($"{e.Name} hit, health {target.Health}");
            }

        Entity first = entities[0];
        var bat = first as Bat;
        Console.WriteLine($"as Bat: {bat == null}   type: {first.GetType().Name}   made: {Entity.Created}");

        var wrong = (Bat)first;
    }
}
