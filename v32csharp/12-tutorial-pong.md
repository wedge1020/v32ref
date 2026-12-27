**English** | [Español](12-tutorial-pong.es.md) | [Français](12-tutorial-pong.fr.md)

# 12. Tutorial: Pong

The first complete game: Pong for one or two players, with a computer that can be beaten, a title screen, a pause, sounds, and a flash and a shake when a point is scored. It is built in three programs, each a working cartridge: the court and two paddles, then a ball and the score, then the whole game. On the way the C# takes its usual shape: a class for each thing on the court, an interface for whoever plays a paddle, and an enum for the state of the game.

The rules and numbers are those of the Pong in the [V32BASIC](../V32BASIC/10-tutorial-pong.md) and [v32cc](../v32cc/10-tutorial-pong.md) series, so the game plays the same. The sources are in [examples/pong/](examples/pong/README.md).

![PONG in big letters over the court, with the menu 1 PLAYER, 2 PLAYERS, DEMO and a line of help](images/ch12-title.png)

## Contents

- [The design](#the-design)
- [The assets](#the-assets)
- [Step 1: the court and two paddles](#step-1-the-court-and-two-paddles)
- [Step 2: a ball and the score](#step-2-a-ball-and-the-score)
  - [Hitting a paddle](#hitting-a-paddle)
- [Step 3: the whole game](#step-3-the-whole-game)
  - [Who plays a paddle](#who-plays-a-paddle)
  - [The computer player](#the-computer-player)
  - [The states](#the-states)
  - [Sound](#sound)
  - [Text in large letters](#text-in-large-letters)
  - [The feel of a point](#the-feel-of-a-point)
- [Nothing allocated while it runs](#nothing-allocated-while-it-runs)
- [Does it really play?](#does-it-really-play)
- [What it costs](#what-it-costs)
- [Build it and run it](#build-it-and-run-it)
- [Ideas to extend it](#ideas-to-extend-it)

## The design

A court of 640 x 360 with a wall at the top and bottom. A paddle at each side, moved up and down. A ball that bounces off the walls and the paddles, faster after every paddle hit and steeper the further from the paddle's middle it lands. A ball that leaves the court at a side is a point for the other side; the first to 7 wins.

| Type | What it is |
|---|---|
| `Court` | a static class: the geometry, the sheet of pictures and the drawing |
| `Paddle` | a position, a colour and a controller |
| `IController` | whoever moves a paddle: `HumanController` or `CpuController` |
| `Ball` | a position and a velocity; it moves and bounces |
| `Game` | the state machine, the score and everything else |

Positions and speeds are `float`: a ball moving 5 pixels a frame at 20 degrees moves 4.7 across and 1.7 down, and the fractions add up. `double` would be the same thing here, because on Vircon32 it is a 32-bit `float` too ([chapter 5](05-csharp-on-vircon32.md)).

## The assets

`make_assets.py` writes `assets/pong.png`, a 320 x 128 sheet drawn all in white, and four short sounds:

| Picture | Where in the sheet | Hotspot |
|---|---|---|
| paddle, 12 x 72 | (0, 0)-(11, 71) | its centre |
| ball, 16 x 16 | (16, 0)-(31, 15) | its centre |
| a dash of the net, 4 x 16 | (40, 0)-(43, 15) | top left |
| digits 0 to 9, 32 x 48 each | a row at y = 80 | top left |

Everything is white so that the multiply colour tints it: one paddle and one set of digits serve for a blue side and an orange side ([chapter 9](09-graphics.md)). The `#texture` and `#sound` lines at the top of a program name the files; each defines an `int` constant with the asset's number:

```csharp
#title "Pong"
#version "1.0"
#texture Sheet "assets/pong.png"
#sound HitSound "assets/hit.wav"
#sound WallSound "assets/wall.wav"
#sound PointSound "assets/point.wav"
#sound OverSound "assets/over.wav"
```

## Step 1: the court and two paddles

[pong1.cs](examples/pong/pong1.cs) draws the court and moves two paddles. Before anything is drawn, the parts of the sheet become *regions*. The two last numbers of `DefineRegion` are the hotspot, the point of the picture that goes where you draw it, in the sheet's coordinates:

```csharp
    public static void Load()
    {
        Video.SelectTexture(Sheet);
        Video.SelectRegion(PaddleRegion);
        Video.DefineRegion(0, 0, 11, 71, 6, 36);       // placed by its centre
        Video.SelectRegion(NetRegion);
        Video.DefineRegion(40, 0, 43, 15, 40, 0);      // placed by its top left corner
    }
```

A paddle knows its gamepad. `Gamepad.Select` chooses which one the next questions are about:

```csharp
    public void Update()
    {
        Gamepad.Select(_port);
        if (Gamepad.IsHeld(Button.Up)) Y -= Speed;
        if (Gamepad.IsHeld(Button.Down)) Y += Speed;
        Y = Math.Clamp(Y, Court.Top + Height / 2, Court.Bottom - Height / 2);
    }
```

And `Main` is the frame loop of [chapter 8](08-game-loop-and-scenes.md): update, draw, wait for the next frame.

```csharp
        while (true)
        {
            left.Update();
            right.Update();

            Court.Draw();
            Court.DrawPaddle(left);
            Court.DrawPaddle(right);
            Time.EndFrame();
        }
```

![The court: walls, the dashed net, a blue paddle at the top left and an orange one at the bottom right](images/ch12-step1.png)

## Step 2: a ball and the score

[pong2.cs](examples/pong/pong2.cs) adds a `Ball` class, the score and the digit regions. A ball waits in the middle for 75 frames and then leaves at a slight random angle. An angle and a speed make a velocity with the cosine and the sine:

```csharp
    void Launch(Random random)
    {
        float angle = (random.NextSingle() * 2 - 1) * ServeSpread;
        _speed = ServeSpeed;
        _vx = _direction * _speed * Math.Cos(angle);
        _vy = _speed * Math.Sin(angle);
    }
```

In .NET `Math.Cos` takes and returns a `double`; here it takes and returns a `float`, so no cast is needed.

A wall turns the vertical speed round, and puts the ball back inside the court. Without the second line, a ball 3 pixels into the wall would still be in it on the next frame, turn round again, and stick:

```csharp
        if (Y - Radius < Court.Top)
        {
            Y = Court.Top + Radius;
            _vy = -_vy;
        }
```

### Hitting a paddle

```csharp
    public void Bounce(Paddle paddle)
    {
        float halfWidth = (Paddle.Width + Size) / 2f;
        float halfHeight = (Paddle.Height + Size) / 2f;
        int facing = paddle.Facing;

        if (_wait > 0 || _vx * facing >= 0) return;          // going away from it
        if ((X - paddle.X) * facing < 0) return;             // already behind it
        if (Math.Abs(X - paddle.X) > halfWidth || Math.Abs(Y - paddle.Y) > halfHeight) return;

        float angle = (Y - paddle.Y) / halfHeight * MaxAngle;
        _speed = Math.Min(_speed + Acceleration, MaxSpeed);
        _vx = facing * _speed * Math.Cos(angle);
        _vy = _speed * Math.Sin(angle);
        X = paddle.X + facing * halfWidth;
    }
```

Three filters and a bounce. `Facing` is the way the ball must leave: +1 from the left paddle, -1 from the right one. A ball already going that way has just been hit; a ball behind the paddle has been missed; and two rectangles placed by their centres overlap when the centres are closer than the half sizes added together, across and down.

The bounce does not reverse the ball. Where it lands decides the new angle: -60 degrees at the paddle's top edge, 0 in the middle, +60 at the bottom edge. That gives the player control. Every hit adds half a pixel per frame of speed, up to 12. Last, the ball is put on the paddle's face, so that it is not inside the paddle on the next frame.

The ball cannot jump over a paddle between two frames: the zone where the two overlap is 28 pixels wide, more than twice the ball's top speed.

![The court with the scores 0 and 0 in blue and orange, and the white ball moving](images/ch12-step2.png)

## Step 3: the whole game

[pong.cs](examples/pong/pong.cs) is the finished game. The ball is nearly as it was. Its `Move` now *returns* what happened, a `BallEvent`, so that the ball knows nothing about sounds or scores:

```csharp
enum BallEvent { None, Wall, OutLeft, OutRight }
```

### Who plays a paddle

A paddle does not read a gamepad any more. It asks its controller how far to move:

```csharp
// whoever plays a paddle: says how far to move it this frame
interface IController
{
    float Steer(Paddle paddle, Ball ball);
    void Reset();
}
```

```csharp
    public void Update(Ball ball) =>
        Y = Math.Clamp(Y + Controller.Steer(this, ball),
                       Court.Top + Height / 2, Court.Bottom - Height / 2);
```

`HumanController` is step 1's code behind that interface. The game never asks who is playing: one player, two players and the demo differ only in which controllers the paddles hold.

```csharp
        for (int i = 0; i < 2; i++)
        {
            IController controller = i < _players ? _humans[i] : _cpus[i];
            _paddles[i].Take(controller);
            _score[i] = 0;
        }
```

The four controllers are made once, when the game starts. A new match hands them out again, and `Take` calls `Reset` so that the computer forgets the last one. Making a `new CpuController()` for each match would work too, but then someone would have to delete the old one ([chapter 7](07-memory.md)).

### The computer player

A computer that moves its paddle to the ball's height every frame never misses. `CpuController` plays like a person, badly in the right ways:

- it **reacts late**: 14 frames after the ball turns towards it;
- it **aims with an error** of up to 22 pixels, and re-aims only every 8 frames;
- one return in seven it **blunders**, aiming most of a paddle away;
- it is **slower** than a human: 4.4 pixels a frame against 6.

```csharp
            if (!_incoming)
            {
                // it has just turned towards us: decide, for this return, whether to blunder
                _blunder = 0;
                if (_random.Next(Blunder) == 0)
                    _blunder = (_random.Next(2) * 2 - 1) * Paddle.Height * 0.8f;
                _think = 0;
                _incoming = true;
            }
            if (_delay > 0)
                _delay--;
            else if (--_think <= 0)
            {
                _target = ball.Y + _blunder + _random.Next(-AimError, AimError + 1);
                _think = Think;
            }
```

As in .NET, `Next(min, max)` never returns `max`, hence the `+ 1`. The last line of `Steer` moves towards the target, no faster than its speed, and not at all when it is within 4 pixels, which stops the paddle from trembling:

```csharp
        float distance = _target - paddle.Y;
        return Math.Abs(distance) < DeadZone ? 0 : Math.Clamp(distance, -Speed, Speed);
```

### The states

The game is a state machine on an enum ([chapter 8](08-game-loop-and-scenes.md) shows the other common shape, scenes behind an interface):

```csharp
enum State { Title, Serve, Play, Point, Paused, GameOver }
```

| State | What happens | Leaves for |
|---|---|---|
| `Title` | the menu over the empty court | `Serve` on START or A |
| `Serve` | the ball blinks in the middle for 75 frames | `Play`, or `Paused` |
| `Play` | the rally | `Point` when the ball leaves, or `Paused` |
| `Point` | a flash, a shake and 90 frames of rest | `Serve`, or `GameOver` after a win |
| `Paused` | nothing moves | the state it came from |
| `GameOver` | the winner and the longest rally | `Title` on START |

Every change goes through `ChangeState`, which sets each state up in one place. `Update` is a `switch` on the state, and the pause is the case worth reading:

```csharp
            case State.Paused:
                // straight back, not through ChangeState: that would serve a new ball
                if (StartPressed()) _state = _pausedFrom;
                break;
```

Entering `Play` serves a ball. A rally paused at its eleventh hit would come back as a slow new serve if it returned through `ChangeState`.

Drawing reads the state and changes nothing. A switch expression with an `or` pattern says when the ball shows:

```csharp
        bool showBall = _state switch
        {
            State.Play or State.Paused => true,
            State.Serve => _clock / 8 % 2 == 0,
            _ => false
        };
```

### Sound

Each kind of sound has its own channel, so that a new hit cuts the last one off and the others are left alone. The hit and the wall get a slightly different speed, and so pitch, each time ([chapter 11](11-sound.md)):

```csharp
    static void Start(int sound, int channel, float volume, float speed)
    {
        Audio.PlaySoundInChannel(sound, channel);
        Audio.SelectChannel(channel);
        Audio.SetChannelVolume(volume);
        Audio.SetChannelSpeed(speed);
    }
```

### Text in large letters

`Video.Print` writes in the console's font at one size, 10 x 20 pixels a character. The font is an ordinary texture, number -1, whose region `c` is the character `c`, so enlarged text is region drawing with a scale:

```csharp
    public static void Draw(string text, int x, int y, int scale, int color)
    {
        Video.SelectTexture(Video.BiosTexture);
        Video.SetMultiplyColor(color);
        Video.SetDrawingScale(scale, scale);
        foreach (char c in text)
        {
            Video.SelectRegion(c);
            Video.DrawRegionZoomedAt(x, y);
            x += 10 * scale;
        }
        Video.SetDrawingScale(1, 1);
        Video.SetMultiplyColor(Color.White);
        Video.SelectTexture(Sheet);
    }
```

It puts the scale, the colour and the texture back as the rest of the program expects them.

### The feel of a point

A point should be felt. For ten frames the screen flashes white, fading, and for sixteen frames everything on the court is drawn a few pixels off, by an amount that dies away:

```csharp
        Court.ShakeX = _shake > 0 ? _random.Next(-_shake, _shake + 1) / 3 : 0;
        Court.ShakeY = _shake > 0 ? _random.Next(-_shake, _shake + 1) / 3 : 0;
```

`Court` adds the two offsets in the two methods that everything on the court is drawn through, `Put` and `Fill`. The flash is a translucent white rectangle over the whole screen:

```csharp
        if (_flash > 0) Court.Fill(0, 0, 640, 360, Color.RGBA(255, 255, 255, _flash * 8));
```

![A match being played: the scores 6 and 2, the two paddles and the ball](images/ch12-play.png)

## Nothing allocated while it runs

The program is built with the default, `--alloc=malloc`, where nothing is freed unless you free it. A string or an object made every frame would pile up until the memory ran out. So the game creates its objects once, in field initializers and the constructor, and the menu and messages are literals, which live in the cartridge.

One message contains a number. It is made once, on entering `GameOver`, after freeing the one from the match before:

```csharp
                v32.Free(_rallyText);       // the last match's (freeing a literal does nothing)
                _rallyText = $"LONGEST RALLY: {_bestRally}";
```

An interpolated string passed straight to `Video.Print` needs no freeing, but `Font.Centered` is our own method, so a string built for it is an ordinary allocation.

To check, add this line after `game.Draw();` in a copy of the program and watch the number:

```csharp
            Video.Print(10, 330, $"HEAP {v32.HeapUsed()} F {Time.FrameCounter()}");
```

In a 23,000-frame run of demo matches it showed 16512 words while playing (16384 of them are the area where that line's own temporary string is built), 16533 from the first game over screen on, and no more in the matches that followed.

## Does it really play?

`v32sim` plays a demo match without a human: UP on the title moves the menu to DEMO (it wraps round), and START begins.

```sh
$ v32sim -r -q --fast --fixed-clock --max-frames=10000 --input='UP@20,START@40-41' \
      --frame-stats=fs.csv --screenshot-at=9500 --screenshot-file=pong-%d.png bin/pong.v32
```

`--fixed-clock` makes `new Random()` start from the same seed in every run, so the run repeats. In this one the match ends 7 to 2, with a longest rally of 8 hits:

![The game over screen: LEFT WINS! and LONGEST RALLY: 8, over the dimmed court with the score 7 to 2](images/ch12-over.png)

For two humans, `--input` and `--input2` script both gamepads.

## What it costs

From the frame statistics of that run, and of the same command with `bin/pongOpt.v32`, which plays a different match because the seed includes the cycle counter:

| CPU per frame | `bin/pong.v32` | `bin/pongOpt.v32` |
|---|---|---|
| mean | 1.4% | 0.8% |
| 95% of frames under | 2.2% | 1.7% |
| worst | 7.1% | 6.3% |

The worst frame is the second one, which defines the regions and builds the game. The frame budget is 250,000 cycles, and this game uses a few thousand. `Opt` is the same cartridge with its assembly passed through v32opt ([chapter 4](04-the-build-pipeline.md)).

## Build it and run it

```sh
$ cd examples/pong
$ v32csharp pong.cs -o obj/pong.vbin --rom-xml=obj/pong.xml && ./Make.sh
$ Vircon32 bin/pong.v32
```

UP and DOWN choose on the title, START plays and pauses. Player 1 is gamepad 1 on the left, player 2 gamepad 2 on the right. The steps build the same way, with `pong1` or `pong2` in place of `pong`.

## Ideas to extend it

- **Difficulty levels.** Make the computer's constants `readonly` fields set by the constructor, and offer three of them in a second menu.
- **A new player.** Write a third `IController`: one that plays perfectly, or one that uses the L and R buttons.
- **Spin.** Add some of the paddle's own movement to the ball's vertical speed when it is hit.
- **Two-digit scores.** Draw 10 and more as two digits, and play to 11.
- **Save the longest rally** on the memory card, as Snake saves its scores ([chapter 13](13-tutorial-snake.md)).

---

← [11. Sound](11-sound.md) · [Index](README.md) · [13. Tutorial: Snake](13-tutorial-snake.md) →
