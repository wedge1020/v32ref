**English** | [Español](06-classes-and-collections.es.md) | [Français](06-classes-and-collections.fr.md)

# 6. Classes and collections

This chapter covers the object-oriented half of the language and the collections of the library: classes and inheritance, interfaces, generics, delegates, lambdas and events, iterators, `List`, `Dictionary`, `Queue`, `Stack` and `StringBuilder`, and a generic object pool, the usual way a game reuses its bullets and sparks. They behave as in .NET, with a few limits noted where they come up. When each object is freed is the subject of [chapter 7](07-memory.md).

The programs are in [examples/ch06-classes/](examples/ch06-classes/). Some are built with `-Wno-alloc`, which silences the warnings about memory that a short program never frees.

## Contents

- [Classes and inheritance](#classes-and-inheritance)
- [Interfaces](#interfaces)
- [Generics](#generics)
- [Delegates and lambdas](#delegates-and-lambdas)
- [Events](#events)
- [Iterators](#iterators)
- [Collections](#collections)
  - [List](#list)
  - [Dictionary, Queue and Stack](#dictionary-queue-and-stack)
  - [StringBuilder](#stringbuilder)
- [A generic pool](#a-generic-pool)
- [What calls cost](#what-calls-cost)

## Classes and inheritance

Classes have single inheritance, constructors with `: base(...)` and `: this(...)`, `virtual`, `override`, `abstract`, `sealed` and `new`, static members and static constructors, `const` and `readonly` fields, and nested types. From [classes.cs](examples/ch06-classes/classes.cs):

```csharp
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

class Bat : Entity
{
    public Bat(int x) : base(x) { }
    public override string Name => "bat";
    public override void Update() => X -= 4;
    public override string ToString() => base.ToString() + " (flying)";
}
```

An array or `List` of `Entity` holds references, and each call of `Update` runs the method of the object's own class:

```text
slime at 299
bat at 496 (flying)
slime hit, health 2
as Bat: True   type: Slime   made: 2
Unhandled exception. System.InvalidCastException: Unable to cast object of type
'Slime' to type 'Bat'.
Press any key to continue
```

`is` and `as` test the class; a failed `as` gives `null` (the `True` above is `bat == null`), and a failed cast ends the program with the message on the last lines. `GetType().Name` and `typeof(T).Name` give a type's name, which is all the reflection there is.

## Interfaces

A class implements any number of interfaces, implicitly or explicitly (`int IHittable.Health => ...`), and interfaces can be generic. Methods with a body in an interface are not supported.

```csharp
interface IHittable
{
    int Health { get; }
    void Hit(int damage);
}
// ...
foreach (Entity e in entities)
    if (e is IHittable target)
    {
        target.Hit(1);
        Console.WriteLine($"{e.Name} hit, health {target.Health}");
    }
```

## Generics

Classes, structs, interfaces and methods can be generic, with the constraints `class`, `struct`, `new()`, an interface or a base class, and type arguments of methods are inferred. v32csharp writes separate code for each type a generic is used with, so `List<int>` and `List<string>` are two pieces of code. Each has its own static fields, as in .NET.

```csharp
static T Largest<T>(List<T> items) where T : IComparable<T>
{
    T best = items[0];
    foreach (T item in items)
        if (item.CompareTo(best) > 0) best = item;
    return best;
}
```

## Delegates and lambdas

Declared delegate types, `Action`, `Func`, `Predicate` and `Comparison` work, with static and instance method groups and lambdas that capture locals and parameters. A lambda captures the **variable**, not its value at that moment, exactly as in C#: a `for` loop shares one variable, while each turn of a `foreach` has its own. [events.cs](examples/ch06-classes/events.cs):

```csharp
int bonus = 100;
Func<int, int> add = score => score + bonus;
bonus = 500;
Console.WriteLine($"captured variable, not value: {add(1)}");

var later = new List<Func<int>>();
for (int i = 0; i < 3; i++) later.Add(() => i);
foreach (int n in new[] { 7, 8 }) later.Add(() => n);
foreach (Func<int> f in later) Console.Write($"{f()} ");
```

```text
method group: 42
captured variable, not value: 501
3 3 3 7 8
```

A delegate is a value, not an object: it cannot be stored in an `object` or passed to `v32.Delete`.

## Events

An `event` field takes `+=`, `-=` and `?.Invoke(...)`, and holds any number of handlers. To remove one later, keep it in a variable: a second lambda with the same text is a different delegate.

```csharp
class Door
{
    public event Action<string> Opened;
    public void Open(string who) => Opened?.Invoke(who);
}
// ...
Action<string> count = who => openings++;
door.Opened += count;
door.Opened += who => Console.WriteLine($"{who} opened the door");
door.Open("Ada");
door.Opened -= count;
door.Open("Grace");
```

```text
Ada opened the door
Grace opened the door
counted 1
```

Custom `add` and `remove` accessors are not supported. Adding or removing handlers allocates once there is more than one ([chapter 7](07-memory.md#what-allocates)), so subscribe when a scene starts, not every frame.

## Iterators

A method that returns `IEnumerator<T>` or `IEnumerable<T>` can use `yield return` and `yield break`, and `foreach` runs it, or you step it yourself with `MoveNext()` and `Current`. Its parameters and locals live in one object made at the call, and the steps allocate nothing.

```csharp
static IEnumerable<int> Squares(int count)
{
    for (int i = 1; i <= count; i++)
        yield return i * i;
}
// ...
foreach (int square in Squares(5)) Console.Write($"{square} ");   // 1 4 9 16 25
```

`yield` cannot be used inside `try` or `using`, in a struct's method, in a lambda or in a property, and an iterator has no `Dispose()` or `Reset()`. [Chapter 8](08-game-loop-and-scenes.md) uses iterators as scripts that wait a number of frames between steps.

## Collections

[collections.cs](examples/ch06-classes/collections.cs) uses them:

```text
apple:3 sword:50 shield:60
apple:3 shield:60 sword:50
largest shield:60   cheap: 1
coin=4 map=1
no gem (0); or: -1
red then blue; popped 2, 1 left
a List changed inside its foreach: 1,2,1,2
Unhandled exception. System.Collections.Generic.KeyNotFoundException: The given
key was not present in the dictionary.
Press any key to continue
```

### List

`List<T>` has `Add`, `AddRange`, `Insert`, `Remove`, `RemoveAt`, `RemoveAll`, `RemoveRange`, `Clear`, `Contains`, `IndexOf`, `Find`, `FindAll`, `FindIndex`, `FindLast`, `Exists`, `TrueForAll`, `ForEach`, `ConvertAll`, `Sort`, `Reverse`, `GetRange`, `ToArray` and collection initializers.

```csharp
var shop = new List<Item> { new Item("sword", 50), new Item("apple", 3) };
shop.Add(new Item("shield", 60));
shop.Sort();                                             // Item implements IComparable<Item>
shop.Sort((a, b) => string.Compare(a.Name, b.Name));     // or give a Comparison<T>
```

Two limits differ from .NET:

- A `List<T>` is not an `IEnumerable<T>`: `foreach` works on it, but it cannot be passed where an `IEnumerable<T>` is asked for. Where you need one, such as for your own method with an `IEnumerable<T>` parameter, pass an iterator. `string.Join` does take any `List<T>`.
- Changing a list inside its own `foreach` does not throw. The loop sees the new `Count` and goes on, which is how the example ends with `1,2,1,2`. Loop with an index, backwards when you remove.

### Dictionary, Queue and Stack

`Dictionary<TKey, TValue>` has the indexer, `Add`, `Remove`, `ContainsKey`, `TryGetValue`, `GetValueOrDefault`, `Keys`, `Values`, `foreach` over `KeyValuePair` and `["key"] = value` initializers. It enumerates in insertion order while nothing has been removed, and changing it inside its `foreach` throws, as in .NET. `Queue<T>` and `Stack<T>` have the usual methods, `TryDequeue` and `TryPop` included.

```csharp
var bag = new Dictionary<string, int> { ["coin"] = 3, ["key"] = 1 };
bag["coin"]++;
if (!bag.TryGetValue("gem", out int gems))
    Console.WriteLine($"no gem ({gems}); or: {bag.GetValueOrDefault("gem", -1)}");
```

### StringBuilder

`System.Text.StringBuilder` has `Append`, `AppendLine`, `Insert`, `Remove`, `Replace` (chars or strings), `Clear`, the indexer and `Length`. To build a string in many steps, use it rather than `+=`, which leaves every intermediate string behind ([chapter 7](07-memory.md#what-allocates)).

## A generic pool

A game that makes and drops objects every frame pays for each one. A pool makes them all while loading and hands them out again and again. This one, from [pool.cs](examples/ch06-classes/pool.cs), works for any class that has an `Alive` flag:

```csharp
interface IPoolable
{
    bool Alive { get; set; }
}

class Pool<T> where T : class, IPoolable, new()
{
    readonly T[] items;
    public int Used { get; private set; }

    public Pool(int size)
    {
        items = new T[size];
        for (int i = 0; i < size; i++) items[i] = new T();
    }

    public int Size => items.Length;
    public T this[int i] => items[i];

    public T Take()
    {
        foreach (T item in items)
            if (!item.Alive)
            {
                item.Alive = true;
                Used++;
                return item;
            }
        return null;
    }

    public void Return(T item)
    {
        item.Alive = false;
        Used--;
    }
}
```

The program fires two sparks a frame, moves the live ones and returns those that fall off the screen:

```csharp
for (int i = 0; i < sparks.Size; i++)
{
    Spark s = sparks[i];
    if (!s.Alive) continue;
    s.X += s.Dx;
    s.Y += s.Dy;
    s.Dy += 0.15f;
    if (s.Y > 360) sparks.Return(s);
    else Video.FillRect((int)s.X, (int)s.Y, 6, 6, s.Color);
}
```

![pool.cs: 118 of 120 sparks in use, and no words added to the heap](images/ch06-pool.png)

The second line on the screen is `v32.HeapUsed()` compared with its value at the second frame. It stays at 0 while the program runs. The cap is yours to choose: when the pool is empty `Take` returns `null`, and the game makes no spark that frame.

## What calls cost

A frame has 250,000 cycles, so calls are cheap, but not all equal. [calls.cs](examples/ch06-classes/calls.cs) calls a method that adds 1, a thousand times each way:

```text
static method      10 cycles
instance method    12 cycles
virtual method     15 cycles
interface method   67 cycles
delegate           13 cycles
```

A virtual call costs little more than a plain one. A call through an interface has to look up the class's table first, and costs several times more: fine for a scene's `Update`, worth avoiding in a loop over hundreds of particles, where an abstract base class does the same job.

---

← [5. C# on Vircon32](05-csharp-on-vircon32.md) · [Index](README.md) · [7. Memory](07-memory.md) →
