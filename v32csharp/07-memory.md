**English** | [Español](07-memory.es.md) | [Français](07-memory.fr.md)

# 7. Memory

In .NET you allocate and the garbage collector does the rest. On Vircon32 you have 4 million words of RAM, 250,000 cycles a frame and no operating system, and you choose, when v32csharp builds the program, how objects are freed: by hand, in bulk, or with a collector. This chapter describes the three modes, shows what allocates without looking like it, and measures what each thing costs. The unit is the word of 32 bits.

The programs are in [examples/ch07-memory/](examples/ch07-memory/). They measure with `v32.HeapUsed()`, the words in use on the heap, and `Time.CycleCounter()`, the cycles spent since the frame began. The numbers come from the build without the optimizer; with it the cycle counts are somewhat lower.

## Contents

- [The three modes](#the-three-modes)
- [What allocates](#what-allocates)
  - [A List that grows](#a-list-that-grows)
- [malloc: free it yourself](#malloc-free-it-yourself)
  - [What Delete frees](#what-delete-frees)
  - [What Delete costs](#what-delete-costs)
- [arena: free in bulk](#arena-free-in-bulk)
- [gc: a collector](#gc-a-collector)
  - [What a collection costs](#what-a-collection-costs)
- [One program, three modes](#one-program-three-modes)
- [Running out](#running-out)
- [Which mode for which game](#which-mode-for-which-game)

## The three modes

| Option | Objects are freed | `v32.Delete` | Heap |
|---|---|---|---|
| `--alloc=malloc` (default) | when you call `v32.Delete` | frees | the C library's |
| `--alloc=arena` | all those made since a mark, on `v32.ArenaRelease` | does not free (it still calls `Dispose`) | one block |
| `--alloc=gc` | when nothing refers to them | frees at once | one block, with a collector |

`--heap-words=N` sets the size of the arena or of the collector's heap; by default it is all the free memory but 131,072 words kept for the C library. The mode is also a preprocessor symbol, `V32CSHARP_MALLOC`, `V32CSHARP_ARENA` or `V32CSHARP_GC`, so one source can do the right thing in each.

Static fields and locals of value types are not on the heap: an `int` or a `struct` there costs nothing to "free".

## What allocates

`new` allocates, and so do several things that do not say `new`: joining strings, interpolation, boxing a value into `object`, a lambda that captures a local, `params`, a second handler on an event. [costs.cs](examples/ch07-memory/costs.cs) does each 100 times and divides.

| Operation | Words: malloc | arena | gc | Cycles: malloc | arena | gc |
|---|---|---|---|---|---|---|
| `new Bullet()` (4 floats, 1 bool) | 6 | 6 | 8 | 257 | 81 | 160 |
| `new int[16]` | 20 | 20 | 22 | 315 | 120 | 199 |
| `"enemy: " + name` | 17 | 17 | 19 | 384 | 189 | 268 |
| `$"HP {hp}"` | 10 | 10 | 12 | 1084 | 1055 | 1134 |
| `$"{name} HP {hp}/100"` | 20 | 20 | 22 | 1628 | 1599 | 1678 |
| `name.Substring(1)` | 9 | 9 | 11 | 376 | 181 | 260 |
| `object box = hp` | 2 | 2 | 4 | 251 | 74 | 153 |
| lambda that captures nothing | 0 | 0 | 0 | 11 | 11 | 11 |
| lambda that captures a local | 4 | 3 | 7 | 475 | 121 | 288 |
| method as a delegate (`scaler.Apply`) | 0 | 0 | 0 | 11 | 11 | 11 |
| lambda that reads only a field of `this` | 0 | 0 | 0 | 30 | 30 | 30 |
| second `+=` on an event, then `-=` | 5 | 5 | 7 | 1203 | 1359 | 1447 |
| call with `params` (3 values) | 7 | 7 | 9 | 326 | 131 | 210 |
| `Video.Print(0, 340, $"HP {hp}")` | 0 | 0 | 0 | 1352 | 1356 | 1356 |

![costs.cs under --alloc=malloc](images/ch07-costs.png)

- An object takes one word for its type plus one for each field. An array has 4 words in front of its elements, and a string has 5 words besides its characters. The collector adds 2 words to every block. Under malloc the C library also keeps a header for each block, which `HeapUsed` does not count.
- **Text passed straight to `Video.Print` or `Console.Write` costs no heap**: an interpolated string, also with `+ "x"` after it, and the `ToString()` of a number or an enum value. It is built in a scratch area that is reused, so drawing `$"Score: {score}"` every frame is safe in every mode. Store the same string in a field and it is a heap object. The scratch area (16,384 words) is taken from the C library the first time it is needed.
- Interpolation is the expensive one in time: 1,000 to 1,700 cycles. Build a HUD string when the value changes, or print it directly.
- A lambda is free unless it captures a **local** or a parameter. The delegate it makes is not an object, so under malloc what it captured cannot be freed: make such lambdas once, not every frame.
- `foreach` over an array, `List` or `Dictionary` allocates nothing. Calling an iterator allocates once (10 words for a very small one), and its steps allocate nothing.

`s += "ab"` ten times leaves 153 words behind: every step makes a new, longer string and keeps the old ones. v32csharp warns when a string made in a loop is never freed:

```text
warn.cs:2: warning: this string is allocated in a loop and never freed (-Wno-alloc)
warn.cs:2: note: with --alloc=malloc (the default) nothing frees it: pass it straight to Console.Write or Video.Print (which use scratch space), free it with v32.Delete, or use --alloc=gc or --alloc=arena
```

> [!NOTE]
> Read `v32.HeapUsed()` into a variable before you put it in an interpolated string. While the text is being built, its buffer can be on the heap too.

### A List that grows

A `List<T>` starts with room for 4 and doubles when it is full, copying everything. [grow.cs](examples/ch07-memory/grow.cs) adds 200 numbers to a new list and to one made with `new List<int>(200)`:

```text
200 Adds             grows  words  cycles  worst Add
new List<int>()          6    252   44206       9703
new List<int>(200)       0      0   22819         65
```

That is under malloc. The arena cannot give the old buffers back, so the growing list used 528 words there. The list with its capacity set takes half the time, and no `Add` of it costs more than 65 cycles. Give a list the capacity it will need.

## malloc: free it yourself

In the default mode every object lives until you call `v32.Delete`, or until the console is turned off.

### What Delete frees

`v32.Delete(x)` calls `Dispose()` if `x` is `IDisposable`, then frees `x`. `v32.Free(x)` only frees.

| You delete | What is freed | What is not |
|---|---|---|
| an object | the object | what its fields refer to |
| an array | the array | the objects in it |
| a `List`, `Dictionary`, `Queue`, `Stack` | the collection and its storage | the items |
| a `StringBuilder` | the builder and its buffer | |
| a string | the string | (a literal is left alone) |

`using var sb = new StringBuilder();` calls only `Dispose()`: the buffer goes, and the 3 words of the builder stay.

Three mistakes to avoid, which the console will not report: using an object after deleting it (the words will be handed out again), deleting it twice, and deleting a string that something else still holds. A string method that changes nothing returns the **same** string, as in .NET: after `var t = s.Substring(0);`, `t` and `s` are one object, and deleting `t` deletes `s`.

### What Delete costs

`v32.Delete` costs about 300 cycles, about as much as `new`, however many objects are on the heap. [delete.cs](examples/ch07-memory/delete.cs) makes and deletes one small object while others are alive:

```text
live objects     new    Delete
           0     262       455
         100     281       295
         500     281       295
        1000     281       295
        2000     281       295
```

The first delete of a program costs a little more, once. A hundred objects made and deleted in one frame take about a quarter of it, so freeing things as they die during play is fine. A [pool](06-classes-and-collections.md#a-generic-pool) costs less still, since it neither allocates nor frees.

## arena: free in bulk

With `--alloc=arena` everything comes from one block, one object after another, which is the fastest way to allocate. Nothing is freed singly. `v32.ArenaMark()` remembers where the arena is, and `v32.ArenaRelease(mark)` frees everything allocated since, in one step, however many objects that is. [arena.cs](examples/ch07-memory/arena.cs):

```csharp
static void Frame(int frame)
{
    int mark = v32.ArenaMark();
    var particles = new List<Particle>();
    for (int i = 0; i < 10; i++)
        particles.Add(new Particle { X = i, Y = frame });
    Console.WriteLine($"  frame {frame}: {v32.HeapUsed()} words in use");
    v32.ArenaRelease(mark);
}
```

```text
level loaded: 315 words in use
  frame 1: 388 words in use
  frame 2: 388 words in use
  frame 3: 388 words in use
between frames: 315 words in use
level over: 11 words in use
history holds 99,99,99,99,99,99,99,99
```

One mark at the start of a level and one at the start of a frame cover most games. A release does not call `Dispose()`.

> [!WARNING]
> Release frees everything newer than the mark, also what an **older** object got hold of after it. The last line above is that mistake: `history` is a list made before the mark, it grew after it, and its new storage was released and then reused.
>
> ```csharp
> int inside = v32.ArenaMark();
> for (int i = 0; i < 8; i++) history.Add(i);       // the list grows: new storage
> v32.ArenaRelease(inside);                          // and it is gone
> var other = new int[16];
> for (int i = 0; i < 16; i++) other[i] = 99;        // the same words
> ```
>
> Give long-lived collections their capacity before the first mark, and do not store new strings or objects in long-lived fields between a mark and its release.

## gc: a collector

With `--alloc=gc` a mark-and-sweep collector frees what nothing refers to: you write C# as usual. It runs inside an allocation, when the words allocated since the last run pass `--gc-threshold` (a quarter of the heap by default) or when the heap has no room, and when you call `v32.GCCollect()`. It looks for references in the static fields, on the stack and in the registers, and it is conservative: a number that happens to look like the address of an object keeps that object alive. It does not call `Dispose()`.

### What a collection costs

[collect.cs](examples/ch07-memory/collect.cs) times a collection with different things alive:

```text
live on the heap                     words    cycles
nothing                                  0      2209
100 objects with a reference           500     12274
1000 objects with a reference         5005    102423
4000 objects with a reference        20005    402423
1000 objects with none, in array      6011     66587
one int[100000]                     100016      2519
1000 dead objects: 5010 words -> 10, 59315 cycles
```

- Count about **100 cycles for each live object** that holds references. 1,000 of them are under half a frame; 4,000 are more than one and a half.
- Strings, arrays of numbers and objects without reference fields are kept but never read, so a big map or table costs almost nothing.
- Dead objects cost too, when they are swept: about 60 cycles each here.

A collection that does not fit in what is left of the frame is a dropped frame. `v32.GCIdle(words)` collects only if at least that many words were allocated since the last time, and says whether it did: call it where a pause cannot be seen, on a fade, a menu or a change of level, and the automatic collection will seldom come.

```csharp
v32.GCIdle(20000);      // at the end of a level
```

`v32.GCCount()` counts the collections so far.

## One program, three modes

[waves.cs](examples/ch07-memory/waves.cs) fights 100 waves. Each wave makes a list of 50 enemies with names, adds up their hit points and drops it. One source serves the three modes:

```csharp
#if V32CSHARP_ARENA && !LEAK
            int mark = v32.ArenaMark();
#endif
            total += Fight(wave);
#if V32CSHARP_ARENA && !LEAK
            v32.ArenaRelease(mark);
#endif
```

and, at the end of `Fight`:

```csharp
#if V32CSHARP_MALLOC && !LEAK
        foreach (Enemy e in enemies)
        {
            v32.Delete(e.Name);
            v32.Delete(e);
        }
        v32.Delete(enemies);
#endif
```

`-DLEAK` leaves the freeing out. The gc build uses `--gc-threshold=20000` so that collections happen during the run.

```sh
$ v32csharp waves.cs --gc-threshold=20000 -o obj/waves.vbin --rom-xml=obj/waves.xml && ./Make.sh
$ v32csharp waves.cs --alloc=arena -o obj/waves.vbin --rom-xml=obj/waves.xml && ./Make.sh
$ v32csharp waves.cs --alloc=gc --gc-threshold=20000 -o obj/waves.vbin --rom-xml=obj/waves.xml && ./Make.sh
```

| Build | Heap after wave 100 (words) | Cycles for a wave, typical | Worst wave | Collections |
|---|---|---|---|---|
| malloc, with deletes | 16,384 (the scratch area) | about 135,000 | 153,795 | |
| malloc, `-DLEAK` | 108,608 and growing | grows from 106,000 | 299,130 | |
| arena, with releases | 0 | about 80,000 | 86,492 | |
| arena, `-DLEAK` | 98,300 and growing | about 80,000 | 86,467 | |
| gc | rises and falls, about 20,000 at most | 90,000 to 135,000 | 232,293 | 5 |

The arena is the fastest and the simplest to get right here, because nothing outlives its wave. Deleting one by one costs more than half as much again per wave but stays the same from wave to wave, and well inside a frame. The collector needs no code and pays with an uneven wave now and then. Forgetting to delete is the worst: the heap grows without stopping, and the same wave takes longer and longer, until it no longer fits in a frame.

## Running out

With no memory left, the program stops:

```sh
$ v32csharp waves.cs --alloc=arena --heap-words=4096 -DLEAK -o obj/waves.vbin --rom-xml=obj/waves.xml && ./Make.sh
```

```text
after wave    heap words
         1           937
Out of memory
Press any key to continue
```

`--heap-words` accepts 1,024 to 3,000,000. To watch for a leak while you develop, draw `v32.HeapUsed()` in a corner of the screen: in a game that is in order it comes back to the same value every time you return to the same place.

## Which mode for which game

| Your game | Mode | How |
|---|---|---|
| Fixed cast: Pong, Snake, a puzzle | malloc (default) | create everything while loading; print the HUD directly; delete nothing |
| Many short-lived things: a shooter | malloc | pools for bullets, enemies and sparks; `v32.Delete` what else you drop, when you drop it |
| Levels or scenes that are thrown away whole | arena | a mark when a level starts, a release when it ends; a second mark for each frame if you need scratch objects |
| Lots of strings and objects with mixed lifetimes: an RPG, a text adventure | gc | keep few live objects with references; `GCIdle` on fades and menus |
| A tool or a test program | gc | no code for memory at all |

Whatever the mode, a game that allocates nothing during play has no memory trouble at all.

---

← [6. Classes and collections](06-classes-and-collections.md) · [Index](README.md) · [8. Game loop and scenes](08-game-loop-and-scenes.md) →
