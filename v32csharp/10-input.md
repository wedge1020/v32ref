**English** | [Español](10-input.es.md) | [Français](10-input.fr.md)

# 10. Input

The console has four gamepad ports. Each gamepad has a d-pad and seven buttons: A, B, X, Y, L, R and START. There is no mouse and no `Keyboard.GetState()`. This chapter covers reading the buttons, the counters behind them, several players, key repeat, testing without a gamepad and the keyboard. The examples are in [examples/ch10-input/](examples/ch10-input/).

![Two rows of eleven button boxes labelled Left to Start, with Up and A lit on gamepad 1 and L and Start on gamepad 2; gamepads 3 and 4 say not connected](images/ch10-pads.png)

## Contents

- [Held, pressed, released](#held-pressed-released)
- [The counters](#the-counters)
- [Several players](#several-players)
- [Key repeat](#key-repeat)
- [Charging a button](#charging-a-button)
- [Testing without a gamepad](#testing-without-a-gamepad)
- [The keyboard](#the-keyboard)

## Held, pressed, released

`Button` is an enum: `Left`, `Right`, `Up`, `Down`, `A`, `B`, `X`, `Y`, `L`, `R`, `Start`. Three methods of `Gamepad` answer three different questions about one:

| Method | True | Use it for |
|---|---|---|
| `IsHeld(b)` | every frame the button is down | moving, accelerating, holding fire |
| `IsPressed(b)` | only on the frame it goes down | jumping, pausing, choosing in a menu |
| `IsReleased(b)` | only on the frame it comes up | firing a charged shot, cutting a jump short |

```csharp
if (Gamepad.IsHeld(Button.Left)) x -= 4;
if (Gamepad.IsPressed(Button.Start)) paused = !paused;
```

With `IsHeld` in the second line, the game would pause and resume sixty times a second while START is down. You do not need to remember last frame's state as in MonoGame: the console counts for you, and each method can be called any number of times in a frame with the same answer. (A game that runs late can miss a press that lasts one frame; a human press lasts several.)

Directions are two buttons each, so movement is four `if`s. Holding a diagonal moves both ways at once, about 1.4 times as fast as a straight line; where that matters, multiply both steps by 0.7071.

## The counters

Behind the three methods the console keeps a number for each button. It is the frames the button has been down (1, 2, 3, ...) or, when it is up, minus the frames since it was let go. `Gamepad.Left()`, `Right()`, `Up()`, `Down()`, `ButtonA()`, `ButtonB()`, `ButtonX()`, `ButtonY()`, `ButtonL()`, `ButtonR()` and `ButtonStart()` return them. `IsHeld` is "greater than 0", `IsPressed` is "equals 1" and `IsReleased` is "equals -1".

[pads.cs](examples/ch10-input/pads.cs) draws a bar under each held button, as long as it has been held. There is no method that takes a `Button` and returns its counter, so it writes one with a switch expression:

```csharp
// the raw counter of a button: > 0 frames held, <= 0 frames since it was let go
static int Counter(Button b) => b switch
{
    Button.Left => Gamepad.Left(),
    Button.Right => Gamepad.Right(),
    Button.Up => Gamepad.Up(),
    Button.Down => Gamepad.Down(),
    Button.A => Gamepad.ButtonA(),
    Button.B => Gamepad.ButtonB(),
    Button.X => Gamepad.ButtonX(),
    Button.Y => Gamepad.ButtonY(),
    Button.L => Gamepad.ButtonL(),
    Button.R => Gamepad.ButtonR(),
    _ => Gamepad.ButtonStart()
};
```

It labels the boxes with `b.ToString()`, the name of the enum value. Passed straight to `Video.Print`, that text takes no memory ([chapter 7](07-memory.md)).

## Several players

`Gamepad.Select(port)` chooses the gamepad that every later call reads, 0 to 3. Gamepad 0 is selected at the start. The selection stays, so a game with two players selects before reading each one:

```csharp
Gamepad.Select(port);                   // everything below reads this gamepad
Video.Print(10, top, $"PAD {port + 1}");
if (!Gamepad.IsConnected())
{
    Video.Print(100, top, "not connected");
    return;
}
```

A plugged-in gamepad is not a player until the game says so. Decide which ports may pause, and which may join: a second pad lying on the floor should not pause a one-player game.

## Key repeat

A menu should move one line per press, and keep moving while the direction is held, as a keyboard repeats. The counter makes that one expression. [repeat.cs](examples/ch10-input/repeat.cs):

```csharp
// true when the button goes down, then again every `interval` frames after `delay`
static bool Repeats(int held, int delay = 20, int interval = 6) =>
    held == 1 || (held >= delay && (held - delay) % interval == 0);
```

```csharp
if (Repeats(Gamepad.Up())) row = (row + Items.Length - 1) % Items.Length;
if (Repeats(Gamepad.Down())) row = (row + 1) % Items.Length;
if (Repeats(Gamepad.Left()) && Values[row] > 0) Values[row]--;
if (Repeats(Gamepad.Right()) && Values[row] < 99) Values[row]++;
```

One step at the press, a pause of a third of a second, then ten steps a second.

## Charging a button

For a shot that is stronger the longer A is held, fire on release. On that frame the counter is already -1, so keep it while the button is down:

```csharp
if (Gamepad.IsHeld(Button.A)) charge = Gamepad.ButtonA();
if (Gamepad.IsReleased(Button.A)) shot = charge;      // the counter is -1 by now
```

## Testing without a gamepad

`v32sim` can hold buttons on chosen frames, so a command plays the game the same way every time. `--input` is gamepad 1 and `--input2` gamepad 2. A script is a list of `BUTTON@FIRST-LAST` (or `@FRAME` for one frame), with the names `LEFT RIGHT UP DOWN A B X Y L R START`, and `+` holds several at once:

```sh
v32sim -r -q --fast --max-frames=200 \
    --input='RIGHT@20-25,A+UP@60-199' --input2='B@40-41,START@90-199,L@100-130' \
    --screenshot-at=129 --screenshot-file=pads.png bin/pads.v32
```

That command made the picture at the top of this chapter. Two presses need a gap between them: `A@10-11,A@20-21` is two presses, `A@10-21` is one.

## The keyboard

`Console.ReadLine()` works, and waits for a line as in .NET. [keyboard.cs](examples/ch10-input/keyboard.cs):

```csharp
Console.Write("Your name? ");
string name = Console.ReadLine();
Console.WriteLine($"Hello, {name}.");

Console.Write("A number? ");
if (int.TryParse(Console.ReadLine(), out int number))
    Console.WriteLine($"Twice that is {number * 2}.");
else
    Console.WriteLine("That is not a number.");
```

The keys come from a **v32kbd keyboard**, which plugs into a gamepad port: port 2, the third gamepad, unless the program is built with `--kbd-port=N` (0 for no keyboard). Without one, gamepad 1 types on a keyboard drawn on the screen: the d-pad moves, A types, START is Enter. In v32sim, `--v32kbd` emulates the keyboard and `--kbd-input` gives it the text:

```sh
printf 'Ada\n21\n' > keys.txt
v32sim -r -q --fast --max-frames=300 --v32kbd --kbd-sync --kbd-input=keys.txt \
    --console bin/keyboard.v32
```

```text
Your name? Ada
Hello, Ada.
A number? 21
Twice that is 42.
Press any key to continue
```

`ReadLine` does not return until Enter, and nothing else of the program runs meanwhile. That suits a text program or a high score entry that is a screen of its own, not the middle of an action scene.

---

← [9. Graphics](09-graphics.md) · [Index](README.md) · [11. Sound](11-sound.md) →
