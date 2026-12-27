**English** | [Español](05-csharp-on-vircon32.es.md) | [Français](05-csharp-on-vircon32.fr.md)

# 5. C# on Vircon32

This chapter is the C# you need for the rest of the series, and the places where v32csharp differs from .NET because the program runs on a 32-bit console with no operating system and is compiled through C. If you know C# from Unity, MonoGame or a course, most of it is what you expect. Classes, generics, delegates and the collections are in [chapter 6](06-classes-and-collections.md), and memory is in [chapter 7](07-memory.md).

The programs are in [examples/ch05-language/](examples/ch05-language/). They print what they find on the console's text screen, and the outputs below are from those runs.

The full list of what works and what does not is `docs/SUBSET.md` in the v32csharp package.

## Contents

- [Programs and namespaces](#programs-and-namespaces)
- [Types](#types)
  - [Integers](#integers)
  - [Floating point](#floating-point)
- [Strings](#strings)
- [Enums](#enums)
- [Structs and boxing](#structs-and-boxing)
- [Properties](#properties)
- [Patterns and switch expressions](#patterns-and-switch-expressions)
- [Methods](#methods)
- [Arrays](#arrays)
- [The preprocessor](#the-preprocessor)
- [Run-time errors](#run-time-errors)
- [What is left out](#what-is-left-out)
- [Differences to keep in mind](#differences-to-keep-in-mind)

## Programs and namespaces

A program is one or more `.cs` files with a `static void Main()` or `static int Main()` in a class. Top-level statements are not accepted. `using`, `using static`, namespaces and nested namespaces work as in C#, and the files of a program are given together on the command line ([chapter 4](04-the-build-pipeline.md)). The library is in `System`, `System.Collections.Generic`, `System.Text` and `Vircon32`.

```csharp
using System;
using static System.Math;
using Game.Parts;

namespace Game.Parts
{
    static class Info { public static string Text = "from Game.Parts"; }
}
```

When `Main` returns, a program that used the text screen prints `Press any key to continue` and waits. A game does not return: it loops, drawing one frame at a time ([chapter 8](08-game-loop-and-scenes.md)).

## Types

The console has one size of memory cell, the 32-bit word, so every small type takes a whole one.

| C# | On Vircon32 |
|---|---|
| `int`, `uint` | one word, as in C# |
| `short`, `ushort`, `byte`, `sbyte`, `char` | one word each; values still wrap to the range of the type |
| `bool` | one word |
| `long`, `ulong` | 64 bits in two words, slower than `int` |
| `float` | one word |
| `double` | one word: **the same as `float`** |
| `decimal` | not there |
| `string`, `object`, arrays, classes | references, one word, to something on the heap |

`sizeof` counts words, not bytes: `sizeof(int)` and `sizeof(char)` are 1, `sizeof(long)` is 2.

### Integers

[types.cs](examples/ch05-language/types.cs) prints:

```text
int.MaxValue + 1 = -2147483648
(byte)300 = 44    (short)40000 = -25536
long: 9000000000
sizeof: char 1, int 1, long 2, double 1
1.0 / 3 = 0.33333334
0.1 + 0.2 = 0.3
16777217.0 = 16777216
7 / 2 = 3    -7 / 2 = -3    -7 % 3 = -1    7f / 2 = 3.5
(int)-2.7f = -2    Math.Round(2.5f) = 2
Math.Sqrt(-1) = NaN
Unhandled exception. System.DivideByZeroException: Attempted to divide by zero.
Press any key to continue
```

Arithmetic wraps, also inside `checked`, which is accepted and does nothing. Integer division by zero throws `DivideByZeroException`, as in .NET.

### Floating point

A `double` has 32 bits here, about 7 significant digits. Code that says `double` builds and runs, with the precision of `float`: `1.0 / 3` is `0.33333334`, and `16777217.0` cannot be told from `16777216`. Floats print as the shortest text that reads back as the same value.

For positions and speeds `float` is fine. For scores, counters and grid cells use `int`: it is exact.

> [!WARNING]
> Dividing a `float` by zero while the program runs does **not** give infinity. The console raises its division error, the program stops on the BIOS's error screen, and no `catch` sees it. Test the divisor when it can be zero, as when you normalize a vector of length 0. A constant such as `1f / 0`, worked out when the program is translated, is `Infinity` as in .NET.

## Strings

Strings are immutable references to UTF-16 code units, one word each, so a string of N characters takes about N words. The usual methods are there, `==` compares the text, and interpolation takes alignment and formats. [text.cs](examples/ch05-language/text.cs):

```csharp
string name = "Vircon32";
Console.WriteLine($"{name.Substring(0, 3)} {name[3]} {name.ToUpper()} {name.IndexOf("32")} {name.Length}");
Console.WriteLine($"same text: {name == "Vircon" + 32}");
// ...
Console.WriteLine($"[{42,6}][{-42,-6}]");
Console.WriteLine($"{255:X4}  {7:D3}  {3.14159f:F2}  {1234567:N0}  {0.25f:P0}");
Console.WriteLine("{0} + {1}", 1, 2);
```

```text
Vir c VIRCON32 6 8
same text: True
red | green | blue
[    42][-42   ]
00FF  007  3.14  1,234,567  25%
1 + 2
-5  5  C:\games
TryParse: False 0
> HP 100/100
Press any key to continue
```

`string.Format` and the `{0}` form of `Console.WriteLine` need a constant format string. `StringBuilder` is in `System.Text`. What a string costs, and when it has to be freed, is in [chapter 7](07-memory.md#what-allocates).

## Enums

Enums have explicit values and a base type if you ask. `ToString()` gives the name, a value with no name prints as its number, and `HasFlag` tests a flag. A combination of flags also prints as its number: .NET would write `Red, Blue` where v32csharp writes `3`.

```csharp
[Flags]
enum Keys : byte { None = 0, Red = 1, Blue = 2 }
// ...
Direction d = Direction.Down;
Console.WriteLine($"{d} {(int)d} {(Direction)7}");     // Down 2 7
Keys held = Keys.Red | Keys.Blue;
Console.WriteLine($"{held} {held.HasFlag(Keys.Blue)}"); // 3 True
```

## Structs and boxing

A `struct` is a value: assigning it or passing it copies its fields, an array of structs holds them one after another, and it costs no heap. Storing one in an `object`, or in an interface variable, boxes a copy on the heap. As in C#, the element of a `List` of structs is a copy, so `list[0].X = 7` is an error.

[values.cs](examples/ch05-language/values.cs):

```csharp
Vec a = new Vec(1, 2);
Vec copy = a;
copy.X = 9;
Console.WriteLine($"a {a}  copy {copy}  sum {a + copy}  length {a.Length:F3}");
object boxed = a;
a.X = 5;
Console.WriteLine($"boxed {boxed}  a {a}");
```

```text
a (1, 2)  copy (9, 2)  sum (10, 4)  length 2.236
boxed (1, 2)  a (5, 2)
```

Structs can have constructors, methods, properties and operators, and a struct without its own `Equals` and `GetHashCode` still works as a `Dictionary` key, compared by its contents.

## Properties

Auto-properties (`{ get; set; }`, `{ get; private set; }`, with initializers), expression-bodied ones, full `get`/`set` accessors and indexers work. An `init` accessor is accepted and behaves as `set`: v32csharp does not stop you from assigning it later. Object initializers work.

```csharp
public int Health
{
    get => health;
    set => health = Math.Clamp(value, 0, 100);
}
// ...
var hero = new Hero { Name = "Ada" };
hero.Health -= 130;
hero.Add(50);
Console.WriteLine($"{hero.Name}: health {hero.Health}, alive {hero.Alive}, score {hero.Score}");
```

```text
Ada: health 0, alive False, score 50
```

## Patterns and switch expressions

`is` and `switch` take type patterns, constants, `null`, `not`, `and`, `or`, relational patterns, `var`, discards and `when` guards. They work on an `object` too: a constant matches a value of its own type and value, and a type test that needs no variable is the name of the type alone, such as `Direction`:

```csharp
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
```

For `-3, 12, "key", Direction.Up, Direction.Left, null, 2.5f` it answers:

```text
a debt
the number 12
the text key
up
some other way
nothing
something else
```

A `switch` statement works on integers, enums, chars, strings and objects, with the same patterns (`case int n when n > 100:`) and with `goto case` and `goto default`.

## Methods

Overloading, `ref` and `out` parameters (`out var x`, `out _`), `params` arrays, optional parameters and named arguments work, and arguments are evaluated left to right. [methods.cs](examples/ch05-language/methods.cs):

```csharp
Extra.Swap(ref x, ref y);
Extra.Divide(17, 5, out int q, out var r);
Console.WriteLine($"sum {Extra.Sum(1, 2, 3)} {Extra.Sum()}   damage {Extra.Damage(10)} {Extra.Damage(10, bonus: 5)}");
```

```text
swap 2 1   17 / 5 = 3 rest 2
sum 6 0   damage 8 13
```

As in C#, a method, property or lambda that returns a value must return one on every path. For a method `Sign` with `if (x > 0) return 1; else if (x < 0) return -1;` and nothing after it, v32csharp (`20261224-dev` or later) says:

```text
r.cs:1: error: Sign: not every way through it returns a value (int)
```

There are no local functions yet: write a private static method, or a lambda held in a `Func`.

## Arrays

`T[]`, `T[,]` and jagged `T[][]` work, with `Length`, `Rank`, `GetLength(d)` and `GetUpperBound(d)`. `Array.Sort`, `Reverse`, `IndexOf`, `Fill`, `Resize`, `Copy`, `Find` and other `Array` methods are there. Three dimensions are not.

```csharp
var grid = new int[Rows, Columns];
for (int row = 0; row < grid.GetLength(0); row++)
    for (int col = 0; col < grid.GetLength(1); col++)
        grid[row, col] = row * 10 + col;
```

```text
12 cells, rank 2, last 23
3  3  True
17 33 52 80
```

Every index is checked. `times[times.Length]` ends the program like this:

```text
Unhandled exception. System.IndexOutOfRangeException: Index was outside the boun
ds of the array.
Press any key to continue
```

`--no-bounds-check` removes the checks once a game works ([chapter 16](16-debugging-and-performance.md)).

## The preprocessor

`#if`, `#elif`, `#else`, `#endif`, `#define`, `#undef`, `#region`, `#error` and `#warning` work, and `-DNAME` defines a symbol from the command line. v32csharp always defines `V32CSHARP` and `VIRCON32`, plus `V32CSHARP_MALLOC`, `V32CSHARP_ARENA` or `V32CSHARP_GC` for the memory mode, and `V32CSHARP_EXCEPTIONS` with `--exceptions`. That lets one file hold the parts that differ between the console and a PC:

```csharp
#if V32CSHARP
using Vircon32;
#endif
```

Lines such as `#title`, `#texture` and `#sound` are not C#: they describe the cartridge ([chapter 4](04-the-build-pipeline.md)).

## Run-time errors

Exceptions are off unless you build with `--exceptions` ([chapter 15](15-saves-and-errors.md)). Without it, a `throw`, or a failed check (index, null, integer division by zero, cast), stops the program and prints the message, as above. `finally` and `using` still run on the normal ways out of a block.

## What is left out

Each of these is an error when v32csharp translates the program. The syntax in the second table is not recognized, so the message is a syntax error at that line. [leftout.cs](examples/ch05-language/leftout.cs) is a file made to fail:

```sh
$ v32csharp leftout.cs -o obj/leftout.vbin
leftout.cs:6: error: System.Linq (LINQ) is not supported: use loops, or List's Find, FindAll, ConvertAll and Sort
leftout.cs:13: error: tuples are not supported: use a struct, or out parameters
leftout.cs:14: error: local functions are not supported yet: use a private static method, or a lambda (Func<...>)
```

It reports those three first; `int?`, `dynamic` and `decimal`, also in the file, are reported once these are gone.

| You wrote | v32csharp says | Write instead |
|---|---|---|
| `int? best` | `nullable value types (int?) are not supported: use a flag beside the value, or a class` | a `bool` beside the value, or a value that means "none" such as -1 |
| `var p = (3, "gold");` | `tuples are not supported: use a struct, or out parameters` | a `struct` |
| `using System.Linq;` | `System.Linq (LINQ) is not supported: use loops, or List's Find, FindAll, ConvertAll and Sort` | loops, `List` methods, an iterator |
| `numbers.Where(...)` | `int[] has no member named Where` | `Array.FindAll` |
| `from x in a select x` | `query expressions (LINQ) are not supported: use a loop, or List's Find, FindAll, ConvertAll and Sort` | a loop |
| `int Twice(int x) => x * 2;` inside a method | `local functions are not supported yet: use a private static method, or a lambda (Func<...>)` | a private static method |
| `async`, `await` | `async is not supported (Vircon32 has one thread: do the work a little each frame)` | a state machine or `yield` ([chapter 8](08-game-loop-and-scenes.md)) |
| `lock (x)` | `'lock' is not supported` | nothing: there is one thread |
| `dynamic d` | `dynamic is not supported (there is no run-time binding)` | the type, or an interface |
| `record R(int A);` | `records are not supported: use a class or a struct` | a class or struct |
| `class C(int a)` | `primary constructors are not supported` | a constructor |
| `new { X = 1 }` | `anonymous types (new { ... }) are not supported` | a class or struct |
| `decimal price` | `decimal is not supported: use float or double` | `int` cents, or `float` |
| `unsafe` | `'unsafe' is not supported` | `v32.Peek`, `v32.Poke`, `[Native]` ([chapter 16](16-debugging-and-performance.md)) |
| a method body in an interface | `default interface methods are not supported` | an abstract base class |
| `~C()` | `finalizers (~C) are not supported` | `Dispose()` and `v32.Delete` |
| `new int[2, 2, 2]` | `arrays of rank 3 are not supported` | one array and `z * w * h + y * w + x` |
| `event E { add {} remove {} }` | `custom event accessors are not supported` | a plain `event` field |
| `typeof(int).GetMethods()` | `System.Type has no member named GetMethods` | only `Name` and `FullName` exist |
| `try` / `catch` | `try/catch needs exceptions, which are off: compile with --exceptions` | `--exceptions` |
| statements outside a class | `top-level statements are not supported: put them in static void Main()` | `Main` |

| Syntax | Write instead |
|---|---|
| `List<int> l = new();` | `new List<int>()`, or `var l = new List<int>();` |
| `int[] a = [1, 2, 3];` | `int[] a = { 1, 2, 3 };` |
| `a[1..3]`, `a[^1]` | `Array.Copy`, `a[a.Length - 1]` |
| `s is { Length: 2 }`, `a is [1]` | `s != null && s.Length == 2` |
| `required`, raw strings `"""` | a constructor parameter; `@"..."` |
| `null!` | leave the `!` out (`string?` is accepted) |
| extension methods (`this int x`) | a static method called by its class: the declaration is accepted, but `3.Twice()` gives `int has no member named Twice` |

## Differences to keep in mind

| | .NET | v32csharp |
|---|---|---|
| `double` | 64 bits | 32 bits, the same as `float` |
| `float` division by zero at run time | infinity or NaN | the console stops with its error screen |
| Flags enum `ToString()` | `Red, Blue` | `3` |
| Freeing memory | a garbage collector | you choose: [chapter 7](07-memory.md) |
| Exceptions | always on | off unless `--exceptions` |
| `init` accessors | assignable only at construction | behave as `set` |
| `private`, `readonly` | enforced by the compiler | accepted, not checked: code that .NET rejects builds |
| A local read before it is assigned | a compile error | not checked |
| `char` | 2 bytes | one word |
| Text console | a terminal | an 80x24 screen drawn over the frame |
| `Console.ReadLine` | the keyboard | a v32kbd keyboard or an on-screen one ([chapter 10](10-input.md)) |

---

← [4. The build pipeline](04-the-build-pipeline.md) · [Index](README.md) · [6. Classes and collections](06-classes-and-collections.md) →
