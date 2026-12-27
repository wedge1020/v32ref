**English** | [Español](16-debugging-and-performance.es.md) | [Français](16-debugging-and-performance.fr.md)

# 16. Debugging and performance

A program that stops with a message, one that gives a wrong answer and one that misses frames need different tools, and v32sim has one for each. This chapter finds the call chain behind an exception, follows a bug through the `.cs` source in the debugger, reads the C that v32csharp writes, profiles the scroller of [chapter 14](14-tutorial-scroller.md), measures the optimizer and the checks, and ends with the two doors to what is under C#: `[Native]` and `v32.Peek`/`v32.Poke`. The programs and command files are in [examples/ch16-debugging/](examples/ch16-debugging/).

## Contents

- [Finding where it stopped](#finding-where-it-stopped)
- [Debugging with v32sim](#debugging-with-v32sim)
  - [Building for the debugger](#building-for-the-debugger)
  - [A wrong answer](#a-wrong-answer)
  - [Inside a method](#inside-a-method)
- [Reading the generated C](#reading-the-generated-c)
- [Finding where the time goes](#finding-where-the-time-goes)
  - [Frame by frame](#frame-by-frame)
  - [Function by function](#function-by-function)
  - [Trying a change](#trying-a-change)
- [The optimizer](#the-optimizer)
- [What the checks cost](#what-the-checks-cost)
- [Calling C](#calling-c)
- [Reading and writing memory](#reading-and-writing-memory)

## Finding where it stopped

The message of an unhandled exception names the error and not the line. [where.cs](examples/ch16-debugging/where.cs) opens four doors to a room, and the second room runs off the end of the array:

```csharp
static class Program
{
    static int[] doors = new int[4];

    static void Open(int door) => doors[door] = 1;

    static void Enter(int room)
    {
        for (int side = 0; side < 4; side++)
            Open(room + side);
    }

    static void Main()
    {
        Enter(0);
        Console.WriteLine("first room");
        Enter(1);
        Console.WriteLine("second room");
    }
}
```

```text
first room
Unhandled exception. System.IndexOutOfRangeException: Index was outside the boun
ds of the array.
Press any key to continue
```

Every exception that nothing catches, whether from a `throw` or from a run-time check, is printed by one function of the run time, `cs_panic_s0`. A breakpoint there stops the program with all its callers still on the stack. Build with `-g`, and give v32sim the commands from a file with `-C`:

```sh
v32csharp where.cs -g -o obj/where.vbin --rom-xml=obj/where.xml && ./Make.sh
v32sim -q --fast -L src --source --max-frames=200 -C sessions/where.cmd bin/where.v32
```

[sessions/where.cmd](examples/ch16-debugging/sessions/where.cmd) asks for the backtrace and then looks at the variables of two frames:

```text
# stop where the program is about to print its exception, and look at the callers
break cs_panic_s0
continue
bt
frame 3
locals l_door
up
locals l_side
locals l_room
quit
```

```text
[breakpoint] triggered on 0x20000526 (csrt.c:3175 in cs_panic_s0)
#0  cs_panic_s0 (csrt.c:3175)
#1  cs_fail_s0 (csrt.c:2188)  [0x200005DA]
#2  cs_ck (csrt.c:1189)  [0x2000029E]
#3  Program_Open_s0 (where.cs:12)  [0x2000041E]
#4  Program_Enter_s0 (where.cs:17)  [0x2000043E]
#5  Program_Main_s0 (where.cs:24)  [0x2000045C]
#6  main (where.cs:25)  [0x2000051F]
#7  ?? [0x2000000B]
#8  __boot (StubBios.asm:71)  [0x10000008]
#3  Program_Open_s0 (where.cs:12)  [0x2000041E]
12	    static void Open(int door) => doors[door] = 1;
l_door = 4    (int, BP+2)
#4  Program_Enter_s0 (where.cs:17)  [0x2000043E]
17	            Open(room + side);
l_side = 3    (int, BP-1)
l_room = 1    (int, BP+2)
```

Read the backtrace from the top down to the first line of your own: `cs_ck` is the array index check, and `where.cs:12` is the access that failed. Door 4 was asked for, by room 1, side 3.

The names are those of the C functions. A method `Open` of the class `Program` is `Program_Open`, and the debugger's label for it ends in `_s0`. In the same way, a local or a parameter `door` is `l_door`, a field `Health` is `f_Health`, and a static field `total` of `Program` is `Program_s_total`.

## Debugging with v32sim

### Building for the debugger

`-g` records which `.cs` line each instruction came from, and where each variable lives:

```sh
v32csharp blast.cs -g -o obj/blast.vbin --rom-xml=obj/blast.xml && ./Make.sh
```

The `Make.sh` it writes also builds an optimized twin, `bin/blastOpt.v32`. Debug the plain one: the optimizer moves and removes code and variables.

v32sim reads commands from the keyboard at its prompt, from a file with `-C`, or from standard input. `-q` drops the banner and the echo, `-L src` makes it step by source line, `--source` shows the line at each step, and `--max-frames` ends a session whose program would run for ever. The commands used here:

| Command | Does |
|---|---|
| `break FILE:LINE`, `break LABEL` | stop at a source line, or at a function |
| `unbreak N` | remove breakpoint N |
| `continue` | run to the next stop |
| `next`, `step` | run one source line, over or into calls |
| `finish` | run until the current function returns |
| `bt` | the chain of callers |
| `frame N`, `up`, `down` | choose a caller to look at |
| `locals NAME` | a local or a parameter of that frame |
| `print/d NAME` | a variable; `/d` for decimal |
| `x/d ADDRESS COUNT` | words of memory |
| `watch NAME != VALUE` | stop when a global changes |
| `quit` | leave |

### A wrong answer

[blast.cs](examples/ch16-debugging/blast.cs) sets off a bomb that should take 10 points from each of three monsters:

```csharp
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
```

```csharp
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
```

![The console screen: bat 2, slime 20, ghost 25, damage done 20](images/ch16-blast.png)

The ghost keeps its 25. Either `Hurt` is not called for it, or it is called and does nothing. A breakpoint in the loop of `Blast` tells which. `--break=FILE:LINE` sets it from the command line:

```sh
v32sim -q --fast -L src --source --max-frames=200 --break=blast.cs:35 -C sessions/loop.cmd bin/blast.v32
```

```text
# how often does the body of Blast's loop run?
# (the breakpoint is on the command line: --break=blast.cs:35)
continue
bt
locals l_i
continue
locals l_i
continue
```

```text
[break] 0x2000051B (blast.cs:35 in Program_Blast_s0)
[breakpoint] triggered on 0x2000051B (blast.cs:35 in Program_Blast_s0)
#0  Program_Blast_s0 (blast.cs:35)
#1  Program_Main_s0 (blast.cs:47)  [0x20000570]
#2  main (System.cs:237)  [0x200006A8]
#3  ?? [0x2000000B]
#4  __boot (StubBios.asm:71)  [0x10000008]
l_i = 0    (int, BP-1)
[breakpoint] triggered on 0x2000051B (blast.cs:35 in Program_Blast_s0)
l_i = 1    (int, BP-1)
```

The third `continue` never stops again. The body ran for `i` 0 and 1 and not for 2: the condition says `monsters.Length - 1`, and should say `monsters.Length`.

### Inside a method

The same program shows the rest of the commands. [sessions/hurt.cmd](examples/ch16-debugging/sessions/hurt.cmd) stops in `Hurt`, reads the object, returns to the caller and then waits for `total` to change:

```sh
v32sim -q --fast -L src --source --max-frames=200 -C sessions/hurt.cmd bin/blast.v32
```

```text
# one call of Hurt, by the method's C name: step, look at the object, go back
break Monster_Hurt_s0
continue
next
locals l_damage
locals self
x/d 0x0010000D 3
finish
next
print/d Program_s_total
unbreak 0
watch Program_s_total != 10
continue
bt
quit
```

```text
[breakpoint] triggered on 0x200004D9 (blast.cs:22 in Monster_Hurt_s0)
[next] blast.cs:23 in Monster_Hurt_s0:     }
l_damage = 10    (int, BP+3)
self = 0x0010000D    (ptr, BP+2)
0x0010000D/d: 21
0x0010000E/d: 32
0x0010000F/d: 2
[finish] running until Monster_Hurt_s0 (blast.cs:23) returns
[finish] blast.cs:35 in Program_Blast_s0:             total += damage;
[next] blast.cs:34 in Program_Blast_s0:             monsters[i].Hurt(damage);
Program_s_total(0x0000001F)/d: 10
Watchpoint set: [Program_s_total] != 0x0000000A
[wpoint] triggered: [Program_s_total] != 0x0000000A (current: 0x00000014 vs 0x0000000A)
#0  Program_Blast_s0 (blast.cs:35)
#1  Program_Main_s0 (blast.cs:47)  [0x20000570]
#2  main (System.cs:237)  [0x200006A8]
#3  ?? [0x2000000B]
#4  __boot (StubBios.asm:71)  [0x10000008]
```

`self` is C#'s `this`, the address of the object. Its three words are the object's type, a reference to the name and `Health`, 2: the bat, after the blow. The address is the same on every run of this program, and another program puts its objects elsewhere, so print `self` first.

## Reading the generated C

`--keep-c` keeps the C that v32csharp wrote beside the `.vbin`:

```sh
v32csharp blast.cs -g --keep-c -o obj/blast.vbin      # obj/blast.c stays
```

`-o obj/blast.c` writes the C and goes no further. These are the class and two of the methods:

```c
struct Monster {
    const cs_type *t;
    cs_string * f_Name;
    int f_Health;
};
```

```c
static void Monster_Hurt(Monster * self, int l_damage)
{
#line 22 "blast.cs"
    (self->f_Health = (self->f_Health - l_damage));
}

static void Program_Blast(cs_array * l_monsters, int l_damage)
{
#line 32 "blast.cs"
    {
        int l_i = 0;
        for (; (l_i < (l_monsters->length - 1)); ++l_i) {
#line 34 "blast.cs"
            Monster_Hurt(((Monster * *)(l_monsters + 1))[cs_ck(l_monsters, l_i)], l_damage);
#line 35 "blast.cs"
            (Program_s_total = (Program_s_total + l_damage));
        }
    }
}
```

A class is a `struct` whose first word points to its type, which is what `is` and virtual calls read. A method is a plain function that takes the object as `self`. An array is a header followed by its elements, and `cs_ck` checks the index on the way to one of them. The `#line` lines come from `-g`.

The C shows what a line of C# costs: a hidden call, a copy of a struct, an object made where none was expected.

## Finding where the time goes

A frame has 250,000 cycles ([chapter 8](08-game-loop-and-scenes.md)). Measure before changing anything. The scroller is the subject here, built with `-g` and with `-DGODMODE`, so that the ship survives a long scripted game:

```sh
cd ../scroller
v32csharp scroller.cs Art.cs Level.cs Terrain.cs Actors.cs Ship.cs Enemies.cs World.cs Scenes.cs \
    -g -DGODMODE -o obj/scroller.vbin --rom-xml=obj/scroller.xml && ./Make.sh
```

The script of button presses is in [play.txt](examples/ch16-debugging/play.txt). It plays through both levels.

### Frame by frame

`--frame-stats=FILE` writes a row for every frame, and prints a summary at the end:

```sh
v32sim -r -q --fast --max-frames=4700 --input=@../ch16-debugging/play.txt \
    --frame-stats=frames.csv bin/scroller.v32
```

```text
[frame-stats] 4700 frames (first 0 skipped), csv frames.csv
[frame-stats] cpu: mean 15.74%  p95 28.59%  max 37.48%  frames at 100%: 0
[frame-stats] gpu: mean 37.70%  p95 41.43%  max 41.77%  frames at 100%: 0
```

`frames at 100%` is the figure that matters: each of those was late. The CSV says which frames were the expensive ones, and `--input` with `--screenshot-at` shows what was on the screen then.

### Function by function

```sh
v32sim -r -q --fast --max-frames=4700 --input=@../ch16-debugging/play.txt \
    --profile-by=function --profile-top=12 bin/scroller.v32
```

```text
# 184970081 instructions executed; hottest functions:
    17058091   9.2%    110 addresses  Level_DrawGround_s0  (from 0x200010E9)
    17036602   9.2%     22 addresses  cs_str_at  (from 0x200008B7)
    14569888   7.9%     16 addresses  cs_ck  (from 0x20000851)
    12459615   6.7%    119 addresses  World_ShotsVersus_Drone_s0  (from 0x20002B9C)
    10326260   5.6%     35 addresses  Box_ctor_new_s0  (from 0x200011CC)
     9736188   5.3%     33 addresses  Actor_get_Box_s0  (from 0x2000123A)
     7546932   4.1%      9 addresses  cs_nz_s0  (from 0x200036A6)
     7225370   3.9%    119 addresses  World_ShotsVersus_Tank_s0  (from 0x20002C72)
     6951268   3.8%    443 addresses  cs_wait_end_s0  (from 0x2000420B)
     6348132   3.4%     21 addresses  Pool_Drone_get_Item_s0  (from 0x20002709)
     5015612   2.7%     17 addresses  Box_ctor_s0  (from 0x200011B0)
     4316256   2.3%     21 addresses  Pool_Shot_get_Item_s0  (from 0x200023C7)
```

Three things stand out:

- **Drawing the ground.** `Level_DrawGround` reads one character of a string for every tile on the screen, and each read is a call to `cs_str_at`, which checks the reference (`cs_nz`) and the index.
- **Hit boxes.** `Actor_get_Box`, `Box_ctor_new` and `Box_ctor` add up to 13.6%. The loop that tests shots against enemies asks for `shot.Box` again for every enemy.
- **Index checks.** `cs_ck` alone is 7.9%.

A generic method or class appears once for each type it is used with: `ShotsVersus<T>` is `ShotsVersus_Drone` and `ShotsVersus_Tank`. The C library has no labels of its own, so its instructions are counted under the label before it, which here is `cs_wait_end_s0`.

### Trying a change

The profile suggests two changes. In `World.ShotsVersus`, build the shot's box once, outside the inner loop. The shot does not move while the enemies are tried:

```csharp
Box box = shot.Box;
for (int j = 0; j < enemies.Size; j++)
{
    T enemy = enemies[j];
    if (!enemy.Alive || !box.Overlaps(enemy.Box)) continue;
```

In `Level`, keep the rows as `char[][]`, so that reading a tile is an array access and not a call:

```csharp
private readonly char[][] rows;

// in the constructor
this.rows = new char[rows.Length][];
for (int i = 0; i < rows.Length; i++) this.rows[i] = rows[i].ToCharArray();

// in DrawGround
char[] line = rows[row];
```

Each was measured on a copy of the game, over the frames of play (60 to 4400):

| Scroller | mean cycles | 95th percentile | worst frame |
|---|---|---|---|
| as in chapter 14 | 42,097 | 72,066 | 93,704 (37%) |
| box built once | 40,000 | 63,717 | 78,202 (31%) |
| box once and `char[][]` | 38,304 | 61,730 | 76,252 (31%) |
| the same, with `-O3` | 27,913 | 47,619 | 61,438 (25%) |

The first change is one line and takes 15,000 cycles off the worst frame. The second gains much less than its place in the profile promised, because an array index is checked too. Measure each change on its own. The game in the examples keeps the simpler code of chapter 14: it has room to spare.

## The optimizer

`-O1`, `-O2`, `-O3` and `-Os` pass the assembly through v32opt. The scroller, built each way:

| Options | mean cycles | 95th percentile | worst frame | program, words |
|---|---|---|---|---|
| none | 42,097 | 72,066 | 93,704 | 22,884 |
| `-O1` | 40,554 | 69,741 | 90,748 | 22,075 |
| `-O2` | 37,129 | 65,043 | 85,772 | 21,577 |
| `-O3` | 33,836 | 60,256 | 80,897 | 22,059 |
| `-Os` | 36,716 | 64,894 | 85,495 | 20,976 |

`-O3` takes 20% off the average and 14% off the worst frame, and is the one to use for a game. `-Os` gives the smallest program.

The `bin/scrollerOpt.v32` that `Make.sh` builds is not the same thing as `-O3`: it runs v32opt on the finished assembly and averages 37,020 cycles. `-O2` and `-O3` given to v32csharp also write the array index check into the code in place of the call to `cs_ck`. To ship the faster one, build with `v32csharp -O3` and pack `bin/scroller.v32`.

## What the checks cost

`--no-bounds-check` leaves out the array index checks. `--null-checks` adds a test to every member access, where the default leaves some to chance ([chapter 15](15-saves-and-errors.md)).

| Options | mean cycles | worst frame | program, words |
|---|---|---|---|
| none | 42,097 | 93,704 | 22,884 |
| `--no-bounds-check` | 36,810 | 85,078 | 22,553 |
| `-O3` | 33,836 | 80,897 | 22,059 |
| `-O3 --no-bounds-check` | 29,928 | 74,448 | 21,493 |
| `--null-checks` | 75,597 | 163,435 | 27,103 |
| `-O3 --null-checks` | 64,350 | 145,914 | 25,458 |

Dropping the bounds checks saves about an eighth. A wrong index then reads or overwrites whatever lies there and the program carries on, so do it only for a game that has been played through with the checks in, and only if the frames need it.

`--null-checks` costs far more: this game goes from 37% of a frame at worst to 65%. Develop with it while the frames allow, and release without.

## Calling C

A `static extern` method marked `[Native("name")]` calls the C function of that name. The function must be part of the C that v32cc compiles, which in practice means the Vircon32 C library and the run time:

```csharp
static class Clock
{
    [Native("get_time")] public static extern int SecondsToday();
}
```

`int`, `float` and structs are passed as their C types, and a reference as a pointer to the object as the run time lays it out.

## Reading and writing memory

Vircon32 has one address space of 32-bit words: RAM from 0, the cartridge's program from `0x20000000`. `v32.Peek(address)` reads a word and `v32.Poke(address, value)` writes one:

```csharp
static class Program
{
    static void Main()
    {
        int t = Clock.SecondsToday();
        Console.WriteLine($"time     {t / 3600:D2}:{t / 60 % 60:D2}:{t % 60:D2}");

        const int ProgramRom = 0x20000000;          // where the cartridge's program starts
        Console.WriteLine($"rom      {v32.Peek(ProgramRom):X8}");

        const int Spare = 0x00300000;               // high in RAM: nothing here reaches it
        v32.Poke(Spare, 1234);
        Console.WriteLine($"ram      {v32.Peek(Spare)}");
    }
}
```

```sh
v32csharp native.cs -o obj/native.vbin --rom-xml=obj/native.xml && ./Make.sh
v32sim -r -q --fast --fixed-clock=2026,0,45296 --max-frames=62 bin/native.v32
```

`--fixed-clock` sets the console's date and time, so that the run can be repeated:

```text
time     12:34:56
rom      4F600000
ram      1234
Press any key to continue
```

Nothing checks the address. RAM holds the program's variables from the bottom, the heap above them and the stack at the top, so a `Poke` at a made-up address can change any of them. Neither method reaches the I/O ports: the `Vircon32` classes are the way to the hardware.

← [15. Saves and errors](15-saves-and-errors.md) · [Index](README.md)
