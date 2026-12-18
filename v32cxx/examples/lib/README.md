**English** | [Español](README.es.md) | [Français](README.fr.md)

# The game library (`examples/lib/`)

A small library of C++ classes for Vircon32 games, written for v32cxx and built up step by step in
[chapters 9 to 12](../../09-game-loop-and-scenes.md) of the tutorial. The three tutorial games
([Pong](../../13-tutorial-pong.md), [Snake](../../14-tutorial-snake.md) and
[the scroller](../../15-tutorial-scroller.md)) use it as it is. It is **header-only**: plain `.hpp` files that
v32c++ inlines into your program, so there is nothing to compile or link separately.

It is deliberately small and plain. It is written in the style the series teaches: value types
(`Vec2`, `Rect`, `Sprite`), objects that clean up after themselves, one abstract base class with virtual
functions (`Scene`), and no clever tricks. Read it; it is about 600 lines in all.

## Using it

```cpp
// game.cpp, in a folder that sits beside lib/
#include "../lib/gamelib.hpp"       // everything; or include only the headers you need
```

and build as always:

```sh
v32c++ -o obj/game.c game.cpp
./Make.sh
```

* **No `-I` is needed**: the library includes its own files relative to itself, and the only other things
  it includes are SDK headers (`video.h`, `input.h`, `audio.h`, `string.h`, `misc.h`, `math.h`, `time.h`),
  which v32c++ passes through to the C compiler and also reads for the names they define
  (`color_white`, `screen_width`, ...). If your own program includes a header of v32cxx
  (`<v32/memcard.hpp>`, `<v32/memory.hpp>`, ...), v32c++ finds it beside its own binary (an installed copy or
  a build tree); `-I` or `V32CXX_INCLUDE` is only for a copy somewhere else.
* **`--silence-unused-args`** is not needed for the library itself: an empty `virtual void enter() {}` no
  longer draws an `argument "this" is not used` warning. Add the flag when a parameter of *your* function is
  never read (a callback such as `void onHit(int damage) {}`), which the Vircon32 compiler still warns about;
  the flag is remembered in the generated `Make.sh`.
* It builds with the stock `compile` and with `--compiler=v32cc` alike.
* A program picks its textures and sounds with the usual `#texture` / `#sound` lines **in its own source
  file** (the hint names, such as `Sheet` and `Blip`, are the ids you pass to `SpriteSheet` and `Sound`).

[`demo/demo.cpp`](demo/demo.cpp) uses every class once: a title scene and a play scene, a ship you steer
with the d-pad, an animated orb, a sound effect on A and music on B. Build it with the two commands above
in `demo/`; `python3 make_assets.py` there regenerates its assets.

## What is in it

| Header | Classes and functions | What for |
|---|---|---|
| `vec2.hpp` | `Vec2`, `Rect` | 2D vectors and rectangles, with operators |
| `random.hpp` | `Random` | the hardware random number generator |
| `timer.hpp` | `Countdown` | a timer counted in frames |
| `sprite.hpp` | `SpriteSheet`, `Sprite`, `Animation` | textures, regions, drawing, animation |
| `draw.hpp` | `fillRect`, `fillBox`, `frameBox` | solid rectangles |
| `text.hpp` | `Text` | strings and numbers in the BIOS font |
| `gamepad.hpp` | `Btn`, `Gamepad` | held / pressed / released, auto-repeat |
| `sound.hpp` | `Sound`, `Music`, `findFreeChannel`, `startOnChannel` | effects and looping music |
| `scene.hpp` | `Scene`, `Game` | the frame loop and the screens of a game |
| `gamelib.hpp` | | includes all of the above |

The interface is summarised below; the chapters explain the hardware and the design of each part.

### `vec2.hpp`

```cpp
class Vec2 {                          // float x, y (y grows downward)
    Vec2(float px = 0, float py = 0);
    Vec2 operator+(const Vec2 &), operator-(const Vec2 &), operator*(float), operator/(float), operator-();
    void operator+=(const Vec2 &), operator-=(const Vec2 &), operator*=(float);
    bool operator==(const Vec2 &), operator!=(const Vec2 &);
    float dot(const Vec2 &), lengthSquared(), length();
    Vec2 normalized();
};
class Rect {                          // float x, y, w, h: top-left corner and size
    Rect(float x = 0, float y = 0, float w = 0, float h = 0);
    float right(), bottom();  Vec2 center();
    bool contains(const Vec2 &);  bool overlaps(const Rect &);
};
```

### `random.hpp`, `timer.hpp`

```cpp
class Random {   void seed(int);  int next();  int range(int lo, int hi);  float unit();  bool chance(int percent); };
class Countdown { int left;  Countdown(int frames = 0);  void start(int);  void tick();  bool done();  bool running(); };
```

### `sprite.hpp`, `draw.hpp`

```cpp
class SpriteSheet {                   // one texture and the regions defined on it
    int texture;
    SpriteSheet(int textureId = -1);
    void define(int region, int x, int y, int w, int h, int hotX, int hotY);
    void defineCentered(int region, int x, int y, int w, int h);
    int  defineGrid(int firstRegion, int x, int y, int cellW, int cellH, int cols, int rows);  // returns next free region
};
class Sprite {                        // a value type: copy it, keep arrays of it
    int texture, region;  Vec2 pos;  float scaleX, scaleY, angle;   // angle in radians, clockwise
    int tint;  int blend;  bool visible;                           // tint 0xAABBGGRR; blend: blending_alpha/add/subtract
    Sprite();  Sprite(const SpriteSheet &, int region);
    void setScale(float);  void flipX();
    void draw() const;                // picks the cheapest of the four GPU draw commands
    Rect bounds(float w, float h) const;
};
class Animation {                     // first, count, ticks, time
    Animation(int firstRegion = 0, int frameCount = 1, int ticksPerFrame = 1);
    void update();  void restart();  int region() const;
};
void fillRect(float x, float y, float w, float h, int color);
void fillBox(const Rect &, int color);
void frameBox(const Rect &, float thickness, int color);
```

Regions must be defined (once, at the start of `main`) before anything is drawn from them. The hotspot
argument of `define` is relative to the region's corner; the library converts it to the texture
coordinates the GPU wants.

### `text.hpp`

```cpp
class Text {                          // BIOS font, 10 x 20 pixels per character times scale
    int color;  int scale;            // multiply color, whole-number enlargement
    Text(int color = color_white, int scale = 1);
    int charWidth(), charHeight(), width(const char *s);
    void draw(int x, int y, const char *s);          // '\n' starts a new line
    void drawCentered(int y, const char *s);  void drawRight(int x, int y, const char *s);
    void number(int x, int y, int value);  void numberPadded(int x, int y, int value, int places);
};
```

### `gamepad.hpp`

```cpp
enum Btn { BtnLeft, BtnRight, BtnUp, BtnDown, BtnStart, BtnA, BtnB, BtnX, BtnY, BtnL, BtnR, BtnCount };
class Gamepad {
    Gamepad(int padId = 0);
    void update();                    // read the pad: once per frame (Game does it for pad1 and pad2)
    bool held(Btn), pressed(Btn), released(Btn);
    bool repeated(Btn, int delay, int interval);
    int  frames(Btn);                 // the raw signed frame count
    int  dx(), dy();                  // -1, 0, 1 from the d-pad
    bool isConnected;
};
```

### `sound.hpp`

```cpp
enum SoundLayout { MusicChannel = 0, FirstEffectChannel = 1, LastEffectChannel = 15 };
int  findFreeChannel(int first, int last);       // -1 when all are busy
class Sound {                         // an effect on the shared channels 1..15
    int id;  float volume, speed;
    Sound(int soundId = -1, float volume = 1.0);
    int play();  int playAtSpeed(float);           // the channel used, or -1
};
class Music {                         // a loop on channel 0
    Music(int soundId = -1, float volume = 1.0);
    void play();  void pause();  void resume();  void stop();  bool playing();
    void setVolume(float);  void setLoopPoints(int startSample, int endSample);
};
```

### `scene.hpp`

```cpp
class Scene {                         // derive from it; override update() and draw()
    Game *game;                       // set before enter()
    virtual ~Scene();
    virtual void enter();  virtual void leave();     // optional
    virtual void update() = 0;  virtual void draw() = 0;
};
class Game {
    Gamepad pad1, pad2;  Random random;
    int frame;  int cycles;  int background;         // frames run; CPU cycles of the previous frame; clear color
    void change(Scene *next, bool owned = true);     // switches at the start of the next frame
    void run(Scene *first, bool owned = true);       // the frame loop: never returns until quit()
    void quit();
};
```

Each frame `run()` does: switch scene if one was requested, read both pads, `update()`, clear the screen,
`draw()`, record the cycle count, `end_frame()`. A scene given with `owned == true` (a `new Scene`)
is deleted by the game when replaced.

## Conventions and things to know

* **Naming**: classes `PascalCase`, methods and fields `camelCase`, no prefixes, `this->` only where needed.
  Everything is in the global namespace. The names `Point`, `Channel`, `String`, `Date`, `Keyboard`, `Mouse` and
  `Stopwatch` are taken by classes of the `<v32/...>` headers (classes in a namespace keep their bare name
  in the generated C), so do not use them for your own classes if you include those headers.
* **Overloaded names and `int` arguments**: an `int` argument converts to `float` for an overloaded name too
  (an exact match wins, then a promotion, then an arithmetic conversion), so `Vec2(3, 4)` works whichever
  way the constructors are written. The library still has one constructor with default arguments for
  `Vec2`, `Rect` and `Sound`, and rectangles have `fillRect` (four numbers) and `fillBox` (a `Rect`).
* **No `static` members, nested classes or class-scope enums**: v32cxx does not have them, so constants are
  file-scope enums (`MusicChannel`, `BtnA`, ...).
* **By value or by reference**: `Vec2` and `Rect` can be passed and returned by value (v32c++ rewrites it
  into hidden pointers); code that runs per frame takes `const Vec2 &` to avoid copying.
* **Drawing state**: `Sprite::draw` and `Text::draw` restore the tint (and a sprite its blending mode), and every
  draw sets the scale and angle it needs, so nothing leaks from one draw to the next. They leave **the last
  texture selected**; select the texture you want before raw SDK draw calls.
* **Cost**: the whole library with the demo is a few thousand cycles per frame; the demo reports
  about 4,600 of the 250,000 each frame (`Game::cycles`).
