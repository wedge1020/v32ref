**English** | [Español](15-saves-and-errors.es.md) | [Français](15-saves-and-errors.fr.md)

# 15. Saves and errors

A game has two things to get right that do not show while everything goes well: keeping something when the console is switched off, and what happens when something goes wrong. This chapter covers the memory card with `#saveid` and `MemoryCard`, what `throw` and the run-time checks do by default, `try`, `catch` and `finally` with `--exceptions`, and `using` with `IDisposable`. The programs are in [examples/ch15-saves/](examples/ch15-saves/).

![The save program after one game: best 3, games 1, records saved](images/ch15-saved.png)

## Contents

- [The memory card](#the-memory-card)
  - [Whose card it is](#whose-card-it-is)
  - [Saving and loading](#saving-and-loading)
  - [When it fails](#when-it-fails)
  - [Designing a save file](#designing-a-save-file)
  - [Testing saves without a human](#testing-saves-without-a-human)
- [When something goes wrong](#when-something-goes-wrong)
  - [The run-time checks](#the-run-time-checks)
  - [null](#null)
  - [finally and using without exceptions](#finally-and-using-without-exceptions)
- [Exceptions](#exceptions)
  - [try, catch and finally](#try-catch-and-finally)
  - [What they cost](#what-they-cost)
  - [When to turn them on](#when-to-turn-them-on)
- [using and IDisposable](#using-and-idisposable)

## The memory card

A Vircon32 console has a slot for one memory card: 256K words that keep their contents. There is no file system to open with `FileStream`. The `Vircon32` namespace has a static class, `MemoryCard`, that keeps up to 16 named files on it, each an array of `int` or a piece of text.

### Whose card it is

A card belongs to one game. The game names its data with a cartridge line:

```csharp
#saveid "v32cs ch15 save"
```

Without a `#saveid` the `#title` is used, and without that the file name. Only the first 20 characters count. Give every game that saves a `#saveid`, and keep it from one version to the next: change it and each player's card becomes another game's card.

`MemoryCard.State()` says what is in the slot:

| `CardState` | The slot holds | `Save` | `Load` |
|---|---|---|---|
| `None` | no card | `false` | `null` |
| `Blank` | an empty card | writes, and the card becomes this game's | `null`: there are no files |
| `Ready` | a card of this game | writes | reads |
| `Foreign` | another game's card | `false`: it is never written | `null` |

### Saving and loading

| Member | Does |
|---|---|
| `Save(name, int[] data)` | writes a file, replacing one of the same name; `true` when it is on the card |
| `Load(name)` | a new `int[]` with the file's words, or `null` |
| `SaveText(name, string)`, `LoadText(name)` | the same for text |
| `Exists(name)`, `Delete(name)` | whether there is such a file; remove it |
| `FreeWords()` | the words still free |
| `State()`, `IsConnected()`, `Error()` | what is in the slot; why the last `Save` or `Load` failed |

A name has 1 to 24 characters. A file takes 3 words more than its data. `Save` reads the file back and compares it, so `true` means that the data is there.

Nothing in `MemoryCard` throws. A missing card or file is an ordinary answer, to be tested for.

[save.cs](examples/ch15-saves/save.cs) is a small program around a best score. What the game keeps is one class that knows how to read and write itself:

```csharp
// What the game keeps, and the file it keeps it in: the best score, the games played, a checksum.
class Records
{
    private const string FileName = "RECORDS1";
    private const int Words = 3;

    public int Best, Games;
    private readonly int[] file = new int[Words];

    // What to tell the player. The records change only when the whole file is good.
    public string Load()
    {
        switch (MemoryCard.State())
        {
            case CardState.None: return "No card: nothing will be kept";
            case CardState.Foreign: return "Another game's card: nothing will be kept";
            case CardState.Blank: return "A new card";
        }
        if (!MemoryCard.Exists(FileName)) return "No records yet";

        int[] data = MemoryCard.Load(FileName);         // a new array, ours to delete
        if (data == null) return Why(MemoryCard.Error());
        bool good = data.Length == Words && data[2] == Checksum(data[0], data[1]);
        if (good)
        {
            Best = data[0];
            Games = data[1];
        }
        v32.Delete(data);
        return good ? "Records loaded" : "The records are damaged: starting again";
    }

    public string Save()
    {
        file[0] = Best;
        file[1] = Games;
        file[2] = Checksum(Best, Games);
        return MemoryCard.Save(FileName, file) ? "Records saved" : Why(MemoryCard.Error());
    }

    private static int Checksum(int best, int games) => ((best * 31 + games) % 65521) ^ 0x5A5A;

    private static string Why(CardError error) => error switch
    {
        CardError.NoCard => "No card: nothing was kept",
        CardError.Foreign => "Another game's card: not written",
        CardError.Full => "The card is full",
        _ => "The card could not be used",
    };
}
```

The main loop saves when a game ends:

```csharp
static void Main()
{
    var records = new Records();
    string message = records.Load();
    int score = 0;

    while (true)
    {
        if (Gamepad.IsPressed(Button.A)) score++;
        if (Gamepad.IsPressed(Button.B))
        {
            records.Games++;
            if (score > records.Best) records.Best = score;
            score = 0;
            message = records.Save();           // once a game, not once a frame
        }

        Video.ClearScreen(Color.RGB(16, 24, 48));
        Video.Print(100, 80, $"Score   {score}");
        Video.Print(100, 120, $"Best    {records.Best}");
        Video.Print(100, 140, $"Games   {records.Games}");
        Video.Print(100, 200, message);
        Video.Print(100, 280, "A: score    B: end the game");
        Time.EndFrame();
    }
}
```

`Load` returns a new array, so under `--alloc=malloc` the program deletes it when it has taken the values out ([chapter 7](07-memory.md)). `Save` is handed the same `file` array every time, so saving allocates nothing that stays.

Save when something worth keeping has happened, a new best or the end of a level, not every frame.

### When it fails

After a `false` from `Save` or `SaveText`, or a `null` from `Load` or `LoadText`, `MemoryCard.Error()` says why:

| `CardError` | Meaning |
|---|---|
| `NoCard` | there is no card |
| `Foreign` | the card belongs to another game |
| `BadName` | the name is empty or longer than 24 characters |
| `Full` | no room on the card, or it already has 16 files |
| `NoMemory` | not enough RAM to build the file |
| `NotKept` | what was written was not there when read back |
| `NoFile` | `Load`: no such file, or not one of the kind asked for |

`Records` turns the reason into a sentence with a switch expression whose arms are string literals, so showing it allocates nothing:

```csharp
private static string Why(CardError error) => error switch
{
    CardError.NoCard => "No card: nothing was kept",
    CardError.Foreign => "Another game's card: not written",
    CardError.Full => "The card is full",
    _ => "The card could not be used",
};
```

### Designing a save file

- **Check before you use.** `Records.Load` changes `Best` and `Games` only when the file has the right length and its checksum agrees. A damaged card never leaves half a record in the game. A checksum also catches a score edited by hand.
- **Put the version in the name.** `RECORDS1` holds three words. If a later version keeps more, it writes `RECORDS2` and reads `RECORDS1` only to carry the old numbers over.
- **Check numbers that will index an array.** A loaded level number of 700 stops the game at its first use as a subscript.
- **Never insist.** A player with no card, or with another game's card, must still be able to play. Say that nothing will be kept, and go on.

### Testing saves without a human

v32sim takes a card with `-M` and writes it back when it stops. A blank card is the eight characters `V32-MEMC` and one megabyte of zeros:

```sh
{ printf 'V32-MEMC'; head -c 1048576 /dev/zero; } > card.memc
v32sim -r -q --fast --max-frames=200 -M card.memc --input='A@10,A@20,A@30,B@40' \
       --screenshot-at=90 --screenshot-file=first.png bin/save.v32
v32sim -r -q --fast --max-frames=80 -M card.memc \
       --screenshot-at=60 --screenshot-file=second.png bin/save.v32
```

The first run scores three points and ends the game, and shows `Records saved`. The second starts with `Records loaded` and a best of 3. A run without `-M` shows `No card: nothing will be kept`. Changing one word of the file in `card.memc` with a hex editor gives `The records are damaged: starting again`. With a card saved by another program the game starts with `Another game's card: nothing will be kept`, and says `Another game's card: not written` when a game ends.

## When something goes wrong

### The run-time checks

By default v32csharp has exceptions **off**. A `throw`, or a failed check, stops the program and prints what .NET would:

```text
Unhandled exception. System.IndexOutOfRangeException: Index was outside the boun
ds of the array.
Press any key to continue
```

The console screen is 80 characters wide, so long messages wrap. These are some of the messages, each from a real run:

| The mistake | The exception printed |
|---|---|
| `a[3]` in an array of 3 | `System.IndexOutOfRangeException: Index was outside the bounds of the array.` |
| `s.Length` with `s` a null string | `System.NullReferenceException: Object reference not set to an instance of an object.` |
| `5 / z` with `z` 0 | `System.DivideByZeroException: Attempted to divide by zero.` |
| `(int)o` with a string in `o` | `System.InvalidCastException: Unable to cast object of type 'System.String' to type 'System.Int32'.` |
| `queue.Dequeue()` on an empty queue | `System.InvalidOperationException: Queue empty.` |
| `dict[3]` with no such key | `System.Collections.Generic.KeyNotFoundException: The given key was not present in the dictionary.` |
| `list[0]` on an empty list | `System.ArgumentOutOfRangeException: Index was out of range. Must be non-negative and less than the size of the collection.` |
| `int.Parse("x")` | `System.FormatException: Input string was not in a correct format.` |
| `throw new InvalidOperationException("The door is locked")` | `System.InvalidOperationException: The door is locked` |

This is what a game wants while it is being written: it stops where the bug is. The message has no line number; [chapter 16](16-debugging-and-performance.md#finding-where-it-stopped) shows how to get the call chain from v32sim. `--no-bounds-check` removes the array checks, after which a wrong index reads or writes whatever is at that address.

### null

> [!WARNING]
> Not every use of `null` is caught unless you build with `--null-checks`. The console has ordinary memory at address 0, so the hardware does not stop a program that goes there.

Without the option, a null **string** and a call through a null **interface** are reported, but these go on in silence:

| With a null reference | Without `--null-checks` |
|---|---|
| reading or writing a field | reads or writes memory near address 0 |
| calling a method | runs it, with `this` null |
| calling a virtual method | may do nothing at all |
| `Length` of an array | gives 0 |
| calling a delegate | the program stops with no message |

With `--null-checks` each of these throws `NullReferenceException`. Build that way while developing; [chapter 16](16-debugging-and-performance.md#what-the-checks-cost) measures what it costs.

### finally and using without exceptions

`finally` blocks and `using` work in both modes on the normal ways out of a block: reaching its end, `return`, `break` and `continue`. Without `--exceptions`, a failed check ends the program where it is, and nothing is unwound. [errors.cs](examples/ch15-saves/errors.cs) shows both:

```csharp
static void Main()
{
    using (new Banner("intro"))
    {
        Console.WriteLine($"half is {Half(10)}");
    }

    using var level = new Banner("level");
    int[] lives = new int[3];
    for (int i = 0; i <= lives.Length; i++)     // one too far
    {
        lives[i] = 1;
        Console.WriteLine($"life {i}");
    }
    Console.WriteLine("not reached");
}
```

![The console screen: the finally and close lines, life 0 to 2, then the unhandled IndexOutOfRangeException in red](images/ch15-panic.png)

`close intro` is printed, and `finally: halved 10` before it. `close level` never is: the program stopped with `level` still open. On a console that does not matter, since nothing outlives the program except the memory card, and a save is complete when `Save` returns.

## Exceptions

`try` and `catch` need `--exceptions`. Without it they do not translate ([notry.cs](examples/ch15-saves/notry.cs)):

```text
notry.cs:13: error: try/catch needs exceptions, which are off: compile with --exceptions
notry.cs:13: note: without --exceptions, throw stops the program with its message; finally and using still work
```

### try, catch and finally

With the option they work as in C#: `catch` by type, `when` filters, `finally` on the way out, `throw;` to pass an exception on, and exception classes of your own. [exceptions.cs](examples/ch15-saves/exceptions.cs) reads the lines of a level, which can be wrong in several ways:

```sh
v32csharp exceptions.cs --exceptions --alloc=gc -o obj/exceptions.vbin --rom-xml=obj/exceptions.xml && ./Make.sh
```

```csharp
class LevelException : Exception
{
    public readonly int Line;

    public LevelException(int line, string message) : base(message) => Line = line;
}
```

```csharp
// Each line of a level is "kind,count": "drone,4".
static int Count(string[] level)
{
    using var loading = new Loading();
    int total = 0;
    for (int i = 0; i < level.Length; i++)
    {
        string[] parts = level[i].Split(',');
        if (parts[0] != "drone" && parts[0] != "tank")
            throw new LevelException(i + 1, $"unknown enemy '{parts[0]}'");
        total += int.Parse(parts[1]);
    }
    return total;
}
```

```csharp
static void Try(string name, string[] level)
{
    Console.WriteLine(name);
    try
    {
        Console.WriteLine($"  {Count(level)} enemies");
    }
    catch (LevelException e)
    {
        Console.WriteLine($"  line {e.Line}: {e.Message}");
    }
    catch (FormatException e)
    {
        Console.WriteLine($"  {e.Message}");
    }
    catch (IndexOutOfRangeException)
    {
        Console.WriteLine("  a line without a comma");
    }
    finally
    {
        Console.WriteLine($"  end of {name}");
    }
}
```

Its output for the second and last of the five levels:

```text
typo
  [loading
   done]
  line 1: unknown enemy 'drnoe'
  end of typo
comma
  [loading
   done]
  a line without a comma
  end of comma
```

`done]` comes before the message: `using` disposes of the `Loading` object as the exception leaves `Count`, before the `catch` runs. The program then logs an exception, passes it on with `throw;`, catches it again with a filter, and ends by throwing one that nobody catches:

```text
logged: LevelException
caught again: line 1
Unhandled exception. LevelException: nobody catches this one
Press any key to continue
```

An exception is an object, made by `new`, and so are the strings in its message. A game that throws and catches many times should be built with `--alloc=gc`, or delete the exception when it is done with it ([chapter 7](07-memory.md)).

### What they cost

[cost.cs](examples/ch15-saves/cost.cs) calls four one-line methods 100 times each and divides the cycles:

```text
a plain method           32 cycles a call
try ... finally          59 cycles a call
try ... catch            55 cycles a call
throw and catch         728 cycles a call
```

A `try` that catches nothing costs a few tens of cycles; a throw costs as much as many calls, most of it making and deleting the exception object. Without `--exceptions` the `finally` method takes 37 cycles. A frame has 250,000, so none of this matters in code that runs a few times a frame. It does in a loop over every tile.

### When to turn them on

Most games do not need them. A bug should stop the program so that you see it, and bad input is better tested for: `int.TryParse`, `dict.TryGetValue`, `MemoryCard.Exists`. Turn them on for code that really recovers from errors it cannot test for in advance, such as a reader of level text written by players, or a port of code that already uses them.

## using and IDisposable

A class that implements `IDisposable` can be used in a `using` statement or declaration, and `Dispose()` is called on the way out, with or without exceptions:

```csharp
class Banner : IDisposable
{
    private readonly string name;

    public Banner(string name)
    {
        this.name = name;
        Console.WriteLine($"open {name}");
    }

    public void Dispose() => Console.WriteLine($"close {name}");
}
```

`Dispose()` does not free the object's memory: that is `v32.Delete(obj)`, which calls `Dispose()` itself first ([chapter 7](07-memory.md)). `using` is for what must be undone: a sound channel to stop, a drawing colour to put back, a selection to restore.

---

← [14. Tutorial: a scroller](14-tutorial-scroller.md) · [Index](README.md) · [16. Debugging and performance](16-debugging-and-performance.md) →
