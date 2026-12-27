**English** | [Español](08-game-loop-and-scenes.es.md) | [Français](08-game-loop-and-scenes.fr.md)

# 8. Game loop and scenes

A game is a loop that runs 60 times a second. In Unity or MonoGame the engine owns that loop and calls your `Update` and `Draw`; on Vircon32 the loop is yours, written in `Main`. This chapter covers the loop, how to split a game into scenes behind an interface, how to use an iterator as a script, how much work fits in a frame and how to measure it. The examples are in [examples/ch08-loop/](examples/ch08-loop/).

## Contents

- [The smallest loop](#the-smallest-loop)
- [What EndFrame does](#what-endframe-does)
- [Time is counted in frames](#time-is-counted-in-frames)
- [Update, then draw](#update-then-draw)
- [Scenes](#scenes)
- [Scripts with yield](#scripts-with-yield)
- [The cycle budget](#the-cycle-budget)
- [Measuring with v32sim](#measuring-with-v32sim)
- [Making a frame cheaper](#making-a-frame-cheaper)

## The smallest loop

[smallest.cs](examples/ch08-loop/smallest.cs) moves a square across the screen:

```csharp
using Vircon32;

static class Smallest
{
    static void Main()
    {
        int x = 0;
        while (true)
        {
            x = (x + 4) % Video.ScreenWidth;                    // update
            Video.ClearScreen(Color.RGB(20, 24, 40));           // draw
            Video.FillRect(x, 168, 24, 24, Color.Yellow);
            Time.EndFrame();                                    // wait for the next frame
        }
    }
}
```

`Main` never returns. A console game has no window to close: it runs until the machine is switched off or reset. If `Main` does return, the program is over (a program that used the text console then says "Press any key to continue" and waits).

## What EndFrame does

`Time.EndFrame()` marks the end of a frame. It waits until the console starts its next one, a sixtieth of a second after the last began. A loop with one `EndFrame` therefore runs exactly 60 times a second, as long as each turn fits in a frame. On the way it also shows the text of `Console.Write`, if the program uses it, and moves the [V32SYNTH](11-sound.md#music-as-notes-tone-and-synth) music on by one frame.

Between two calls, every drawing call goes straight to the GPU, which draws into the picture in the order of your statements: what is drawn later is on top.

A turn that takes more than a frame does not crash the game. The console shows whatever has been drawn when the sixtieth ends, the loop finishes in the next frame, and `EndFrame` waits for the one after. The game runs at 30 frames a second, and a half-drawn picture can flicker.

`Time.Wait(frames)` waits for several frames at once. It suits a title card or a test program; a game loop that calls it stops reading the gamepad and animating for that long.

## Time is counted in frames

There is no `deltaTime`: a frame is 1/60 s, always. Speeds are pixels per frame, and timers are numbers of frames:

```csharp
_framesLeft = Seconds * 60;
...
return --_framesLeft == 0 ? Scenes.Over : this;             // every frame of play
...
Video.Print(530, 8, $"TIME {(_framesLeft + 59) / 60}");     // seconds left, rounded up
```

Anything that blinks or animates is the same arithmetic. `_frames / 30 % 2 == 0` is true for half a second and false for the next. `Time.FrameCounter()` gives the number of frames since the console was switched on, for when you have no counter of your own.

Random numbers come from `System.Random`, as in .NET. `new Random()` starts from the console's clock and counters, so each run differs. `new Random(1)` gives the same numbers every time, which is what you want while testing.

## Update, then draw

Keep the two halves of a frame apart. **Update** reads the gamepads, moves things and decides what happened; it draws nothing. **Draw** clears the screen and draws the state as it is; it changes nothing. A pause is then an update that returns early while the draw goes on, and when a frame is too slow you know which half to look at.

## Scenes

A game is a title screen, then play, then a game over screen, then the title again. Give each its own class behind one interface. [scenes.cs](examples/ch08-loop/scenes.cs) is a small catching game built that way:

```csharp
interface IScene
{
    void Enter();
    IScene Update();        // returns the scene of the next frame
    void Draw();
}
```

`Enter` sets the scene up, `Update` returns the scene of the next frame (`this` to stay), and `Draw` draws. The whole main program is the loop that honours that contract:

```csharp
static void Main()
{
    IScene scene = Scenes.Title;
    scene.Enter();
    while (true)
    {
        IScene next = scene.Update();
        if (next != scene)
        {
            scene = next;
            scene.Enter();
        }
        scene.Draw();
        Time.EndFrame();
    }
}
```

The scenes are made once and kept:

```csharp
static class Scenes
{
    public static readonly TitleScene Title = new TitleScene();
    public static readonly PlayScene Play = new PlayScene();
    public static readonly OverScene Over = new OverScene();
}
```

`new PlayScene()` at every START would be normal in .NET, where the garbage collector picks up the old one. v32csharp collects nothing unless you ask ([chapter 7](07-memory.md)), so the example reuses three objects, and `Enter` resets what a new match needs. State that must outlive a match, like the best score, is simply a field that `Enter` does not reset.

The play scene's update shows the usual shape: pause first, then movement, then the rules, then the decision about the next scene.

```csharp
public IScene Update()
{
    if (Gamepad.IsPressed(Button.Start)) _paused = !_paused;
    if (_paused) return this;

    if (Gamepad.IsHeld(Button.Left)) _x -= Speed;
    if (Gamepad.IsHeld(Button.Right)) _x += Speed;
    if (Gamepad.IsHeld(Button.Up)) _y -= Speed;
    if (Gamepad.IsHeld(Button.Down)) _y += Speed;
    _x = Math.Clamp(_x, 0, Video.ScreenWidth - Size);
    _y = Math.Clamp(_y, 40, Video.ScreenHeight - Size);

    if (Math.Abs(_x - _targetX) < Size && Math.Abs(_y - _targetY) < Size)
    {
        Score++;
        MoveTarget();
    }
    return --_framesLeft == 0 ? Scenes.Over : this;
}
```

![A yellow square and a cyan one on black, SCORE 0 at the top left, TIME 9 at the top right and PAUSED in the middle](images/ch08-scenes.png)

The text built every frame with `$"SCORE {Score}"` costs no memory: an interpolated string passed straight to `Video.Print` lives in a scratch area. That holds for `Video.Print` itself, not for a method of your own: a string given to `Text.Center`, which centers a line, is an ordinary one that stays until it is freed. So the game over screen makes its two lines once, when it is entered:

```csharp
public void Enter()
{
    _best = Math.Max(_best, Scenes.Play.Score);
    v32.Delete(_scoreLine);
    v32.Delete(_bestLine);
    _scoreLine = $"SCORE {Scenes.Play.Score}";
    _bestLine = $"BEST {_best}";
}
```

## Scripts with yield

A cutscene is a list of things that happen one after another over many frames: walk there, wait, say a line, wait, jump twice. Written as a state machine that is a `switch` with a case for every step. Written as an iterator it reads from top to bottom, the way Unity coroutines do. [cutscene.cs](examples/ch08-loop/cutscene.cs) has this script:

```csharp
static IEnumerator<int> Meeting(Stage stage)
{
    Actor hero = stage.Hero, elder = stage.Elder;
    while (hero.X < 300)
    {
        hero.X += 2;
        yield return 1;
    }
    yield return 30;

    stage.Say(elder, "You took your time.");
    yield return 90;
    stage.Say(hero, "What happened?");
    yield return 90;
    foreach (string line in Warning)
    {
        stage.Say(elder, line);
        yield return 90;
    }

    stage.Say(null, "");
    for (int hop = 0; hop < 2; hop++)
    {
        hero.Y -= 16;
        yield return 8;
        hero.Y += 16;
        yield return 8;
    }
}
```

Each number is how many frames to wait before the next step. There is no engine to run it, so the program has a small runner:

```csharp
// runs an iterator: each number it yields is how many frames to wait
class Script
{
    private IEnumerator<int> _steps;
    private int _wait;

    public bool Running => _steps != null;

    public void Start(IEnumerator<int> steps)
    {
        Stop();
        _steps = steps;
        _wait = 1;
    }

    public void Update()
    {
        if (_steps == null || --_wait > 0) return;
        if (_steps.MoveNext()) _wait = _steps.Current;
        else Stop();
    }

    public void Skip()
    {
        if (_steps == null) return;
        while (_steps.MoveNext()) { }           // every step, with no waiting
        Stop();
    }

    private void Stop()
    {
        if (_steps != null) v32.Delete(_steps);
        _steps = null;
    }
}
```

The game loop goes on calling `Update` once a frame and drawing, so the rest of the game stays alive during the scene. `Skip` runs all the remaining steps at once: since the script moves the actors itself, skipping leaves them exactly where watching would have.

Calling `Meeting(stage)` allocates one object that holds the method's locals; the steps allocate nothing. Under the default `--alloc=malloc` the runner frees it with `v32.Delete`, and the number at the top of the screen shows that it works: the heap holds 16450 words while the script runs and 16438 after it. (Most of that is the scratch area for strings.)

`yield` cannot appear inside `try` or `using`, in a struct's method or in a lambda, and iterators have no `Dispose()` or `Reset()` of their own.

## The cycle budget

In one frame the CPU has **250,000 cycles** (15 million a second, divided by 60). The GPU has its own budget of pixels. A frame that needs more than either is late.

`Time.CycleCounter()` returns the cycles spent since the current frame began, so a difference of two readings is the cost of what is between them. [budget.cs](examples/ch08-loop/budget.cs) does each of several things 100 times and takes off the cost of the empty loop:

```csharp
static void Begin()
{
    Time.EndFrame();                        // a fresh frame: the counter starts again at 0
    s_start = Time.CycleCounter();
}

// cycles of one turn, without the loop's own
static void End(string name)
{
    int cycles = (Time.CycleCounter() - s_start) / Turns;
    if (s_count == 0) s_empty = cycles;
    else cycles -= s_empty;
    Names[s_count] = name;
    Cycles[s_count++] = cycles;
}
```

![A table of cycles: an empty loop turn 7, an int addition 4, a method call 14, an interface call 69, FillRect 154, Print of ten characters 508, Print of an interpolated string 1423](images/ch08-budget.png)

The results, for the plain cartridge and for its optimized twin:

| Work | Cycles, each | Optimized |
|---|---|---|
| an empty turn of a `for` loop | 7 | 5 |
| `sum += i` (`int`) | 4 | 4 |
| `f = f * 1.01f + 1` (`float`) | 6 | 4 |
| a method call | 14 | 6 |
| a virtual call | 17 | 17 |
| a call through an interface | 69 | 70 |
| `Video.DrawRegionAt` | 15 | 9 |
| `Video.FillRect` | 154 | 74 |
| `Video.Print` of 10 characters | 508 | 315 |
| `Video.Print` of `$"SCORE {i}"` | 1423 | 1228 |

Arithmetic and drawing a region are cheap, and floats cost about the same as integers. Building a string is the expensive thing in this list. A call through an interface costs more than a virtual call, which matters in a loop over thousands of objects and not at all for three scenes.

## Measuring with v32sim

`v32sim` runs a cartridge without a window, faster than real time, and reports every frame. `--frame-stats=FILE` writes one line per frame to a CSV file and prints a summary:

```sh
v32sim -r -q --fast --max-frames=900 --input='START@30-31,RIGHT@40-100' \
    --frame-stats=fs.csv --frame-stats-top=0 bin/scenes.v32
```

```text
[frame-stats] 900 frames (first 0 skipped), csv fs.csv
[frame-stats] cpu: mean 1.16%  p95 1.37%  max 3.14%  frames at 100%: 0
[frame-stats] gpu: mean 5.78%  p95 5.85%  max 5.85%  frames at 100%: 0
```

`--input` holds gamepad buttons on given frames, so the script plays the game ([chapter 10](10-input.md#testing-without-a-gamepad)). The line to watch is `frames at 100%`: each of those was late. In the CSV, the column `end` says `w` for a frame that finished in time and `b` for one that did not. To see which functions take the time, build with `v32csharp -g` and add `--profile-by=function --profile-top=10` ([chapter 16](16-debugging-and-performance.md)).

## Making a frame cheaper

Measure first, then:

1. **Do less per frame.** What does not change every frame (a table, a map turned into another form, a string to show) can be made once, when it changes.
2. **Draw less.** Draw only what is on the screen; for tile maps use [`Video.DrawTiles`](09-graphics.md#tile-maps).
3. **Use the optimized twin**, `bin/nameOpt.v32`, which the build script makes with v32opt.
4. **Turn off the array checks** once the game is right: `--no-bounds-check`.

---

← [7. Memory](07-memory.md) · [Index](README.md) · [9. Graphics](09-graphics.md) →
