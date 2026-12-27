**English** | [Español](14-tutorial-scroller.es.md) | [Français](14-tutorial-scroller.fr.md)

# 14. Tutorial: a scroller

The third game is **Starfall**, a side-scrolling shooter: a world 4,000 pixels wide that slides past at its own speed, a ship that flies over it and fires, saucers that weave through the sky, tanks that drive along the ground and shoot back, explosions, two levels, music and a pause. It is the biggest program of the series, and the one that leans hardest on the language: an abstract class with subclasses, a generic pool, structs for hit boxes and animations, and scenes behind an interface. It does all that without allocating anything after it starts.

It is the same game as the [assembly](../v32as/13-tutorial-scroller.md), [C](../v32cc/12-tutorial-scroller.md), [C++](../v32cxx/15-tutorial-scroller.md), [Lua](../v32lua/12-tutorial-scroller.md) and [BASIC](../V32BASIC/12-tutorial-scroller.md) scrollers. Its rules, numbers, waves, art and sounds are agreed in [`starfall.md`](../starfall.md), and the C# version follows them so closely that, given the same buttons, it draws the same picture as the C++ build on every frame that was compared ([below](#checking-it-against-the-c-build)). The sources are in [examples/scroller/](examples/scroller/README.md).

![STARFALL in yellow over the starry backdrop, with the controls and PRESS START](images/ch14-title.png)

## Contents

- [How to read this chapter](#how-to-read-this-chapter)
- [The design](#the-design)
  - [The world and the camera](#the-world-and-the-camera)
  - [float and truncation](#float-and-truncation)
  - [Make everything once](#make-everything-once)
- [The assets](#the-assets)
- [Step 1: the camera, the backdrop and the ground](#step-1-the-camera-the-backdrop-and-the-ground)
  - [The tile map](#the-tile-map)
  - [Parallax](#parallax)
  - [Drawing only what is on the screen](#drawing-only-what-is-on-the-screen)
- [Step 2: the ship and its shots](#step-2-the-ship-and-its-shots)
  - [Actors](#actors)
  - [A generic pool](#a-generic-pool)
  - [A ship that rides the camera](#a-ship-that-rides-the-camera)
- [Step 3: waves, enemies and the rules](#step-3-waves-enemies-and-the-rules)
  - [Levels as data](#levels-as-data)
  - [Enemies, drones and tanks](#enemies-drones-and-tanks)
  - [Aiming a shot](#aiming-a-shot)
  - [Boxes that overlap](#boxes-that-overlap)
  - [Damage, lives and the end of a level](#damage-lives-and-the-end-of-a-level)
  - [The order of a frame](#the-order-of-a-frame)
- [Step 4: the whole game](#step-4-the-whole-game)
  - [Several files, one program](#several-files-one-program)
  - [Music and effects](#music-and-effects)
  - [Scenes and pause](#scenes-and-pause)
  - [Proving that nothing is allocated](#proving-that-nothing-is-allocated)
- [Checking it against the C++ build](#checking-it-against-the-c-build)
- [What it costs](#what-it-costs)
- [Build it and run it](#build-it-and-run-it)
- [Ideas to extend it](#ideas-to-extend-it)

## How to read this chapter

| File | What it is |
|---|---|
| [`steps/step1.cs`](examples/scroller/steps/step1.cs) | step 1: the camera, two parallax layers and the ground from the tile map |
| [`steps/step2.cs`](examples/scroller/steps/step2.cs) | step 2: actors, the pool, the ship and its shots |
| [`steps/step3.cs`](examples/scroller/steps/step3.cs) | step 3: waves, drones, tanks, enemy shots, explosions, damage, lives, score: the game on one level, without sound or screens |
| [`scroller.cs`](examples/scroller/scroller.cs) and eight more files | the finished game: music and effects, the title, the pause, level 2 and the end screen |
| `assets/` | the two textures and the five sounds |
| [`make_assets.py`](examples/scroller/make_assets.py) | writes the pictures, the sounds and `Terrain.cs` |

Each step is a complete program in one file. They are in a folder of their own because a `.cs` file without a `Main` belongs to every program of the folder it is in, and the finished game is several such files. Build a step from inside `steps/`:

```sh
cd examples/scroller/steps
v32csharp step2.cs -o obj/step2.vbin --rom-xml=obj/step2.xml && ./Make.sh
v32sim -r bin/step2.v32
```

## The design

### The world and the camera

The world is a map of 100 x 9 tiles of 40 x 40 pixels: 4,000 x 360. The screen shows 640 of it. Which 640 is one number, the **camera**: the world x of the screen's left edge.

```csharp
class Camera
{
    public float X;             // the world x of the screen's left edge
    public float Speed;         // world pixels per frame

    public void Update() => X += Speed;

    // Is something centered at worldX, "half" pixels to each side, on the screen?
    public bool Sees(float worldX, float half) => worldX + half > X && worldX - half < X + Video.ScreenWidth;
}
```

Everything in the game has a world position, the position of its centre, and is drawn at its world x minus the camera's. The camera moves right at the level's speed, 1.5 pixels a frame on level 1 and 2 on level 2, and stops at 3,360, where the screen shows the last 640 pixels. Nothing scrolls the screen itself: every frame is drawn from nothing, and moving the camera *is* the scroll.

### float and truncation

Positions, speeds and the camera are `float`, because things move by fractions of a pixel: 1.5 for the camera, 1.2 for a drone, 0.4 for a tank. A pixel or a tile number is an `int`, and the cast `(int)x` drops the fraction, as in any C#. On Vircon32 a `double` is a `float` too ([chapter 5](05-csharp-on-vircon32.md)), but the constants are still written `1.2f`, so that the source means the same to a .NET programmer.

### Make everything once

A console has no spare frame for a garbage collector, and Starfall does not ask for one. All the actors are made when the program starts, in fixed pools; so are the three scenes and the world. Starting a level again, or starting level 2, resets the objects instead of making new ones. The program is built with the default `--alloc=malloc` and never calls `v32.Delete`, because there is nothing to delete ([chapter 7](07-memory.md)).

## The assets

`make_assets.py` draws the pictures and writes the sounds, the same bytes as in the other Starfall builds:

- `assets/sheet.png`, 256 x 256: the three terrain tiles, the ship's three flame frames, two frames each of a drone and a tank, the two shots, five frames of an explosion and the life icon.
- `assets/backdrop.png`, 640 x 500: the starry sky (640 x 360) above a band of mountains (640 x 140).
- `theme.wav`, `shoot.wav`, `boom.wav`, `hurt.wav`, `clear.wav`.

It also writes [`Terrain.cs`](examples/scroller/Terrain.cs), the two maps. The pictures are cut into regions by number:

```csharp
static class Regions
{
    public const int Grass = 1, Dirt = 2, Rock = 3;
    public const int Ship = 4;          // 3 frames
    public const int Drone = 7;         // 2 frames
    public const int Tank = 9;          // 2 frames
    public const int Shot = 11, EnemyShot = 12;
    public const int Boom = 13;         // 5 frames
    public const int Life = 18;
    public const int Stars = 1, Mountains = 2;     // regions of the Backdrop texture
}
```

`Art.DefineRegions` gives each number its rectangle and hotspot once, at the start ([chapter 9](09-graphics.md)). Tiles have their hotspot at the top left corner; everything else at its centre:

```csharp
private static void Define(int region, int x, int y, int width, int height, int hotX, int hotY)
{
    Video.SelectRegion(region);
    Video.DefineRegion(x, y, x + width - 1, y + height - 1, x + hotX, y + hotY);
}
```

## Step 1: the camera, the backdrop and the ground

[step1.cs](examples/scroller/steps/step1.cs) moves the camera across level 1 and draws the backdrop and the ground:

![The night sky with a large purple moon, low mountains, grass at the bottom and a ceiling of grey rock](images/ch14-step1.png)

```csharp
static void Main()
{
    Art.DefineRegions();
    var level = new Level("SECTOR 1", 1.5f, Terrain.Level1);
    var camera = new Camera { Speed = level.Scroll };
    float end = level.Width - Video.ScreenWidth;
    while (true)
    {
        if (camera.X < end) camera.Update();
        else camera.X = end;

        Video.ClearScreen(Color.Black);
        Parallax.Backdrops(camera);
        level.DrawGround(camera);
        Time.EndFrame();
    }
}
```

`new Camera { Speed = level.Scroll }` is an ordinary object initializer. The loop is the shape of every game on the console: update, clear, draw, `Time.EndFrame()`.

### The tile map

A map is text, one string per row of tiles, one character per tile, so that it can be read and edited by eye. `.` is empty, `=` grass (the top of the ground), `#` dirt and `R` rock, the ceiling:

```csharp
public static readonly string[] Level1 =
{
    ".........................RRRRRRRRRRRRRRRRRRRRRRRRR.....RRRR.....RR.......RRRRRR.....................",
    "............................RR......................................................................",
    "....................................................................................................",
```

(Six more rows follow. A map drawn in Tiled can be used instead, with [`#tilemap`](09-graphics.md).) The strings are all the game needs: asking whether a point of the world is solid is finding its column and row and looking at one character.

```csharp
// Is the world point (x, y) inside a tile? Outside the map nothing is solid.
public bool Solid(float x, float y)
{
    int column = (int)x / Tile, row = (int)y / Tile;
    if (column < 0 || column >= Columns || row < 0 || row >= rows.Length) return false;
    return rows[row][column] != '.';
}
```

```csharp
// The y of the first grass tile of a column, from the top.
public float GroundTop(int column)
{
    if (column >= 0 && column < Columns)
        for (int row = 0; row < rows.Length; row++)
            if (rows[row][column] == '=') return row * Tile;
    return rows.Length * Tile;
}
```

`GroundTop` is the y of the highest grass of a column. Tanks will stand on it.

### Parallax

The backdrop is two pictures as wide as the screen: the stars, far away, and the mountains, nearer. Each slides left by a fraction of the camera's movement, and the difference in speed is what makes one look farther than the other:

```csharp
// A picture 640 wide that repeats, sliding at a fraction of the camera's speed.
static class Parallax
{
    public static void Draw(int region, int top, float factor, Camera camera)
    {
        int offset = (int)(camera.X * factor) % Video.ScreenWidth;
        Video.SelectTexture(Backdrop);
        Video.SelectRegion(region);
        Video.DrawRegionAt(-offset, top);
        if (offset > 0) Video.DrawRegionAt(Video.ScreenWidth - offset, top);
    }

    public static void Backdrops(Camera camera)
    {
        Draw(Regions.Stars, 0, 0.1f, camera);
        Draw(Regions.Mountains, 220, 0.35f, camera);
    }
}
```

Each picture repeats every 640 pixels. Shifted left by `offset`, it leaves a gap of `offset` pixels on the right, which a second copy fills. Two draws per layer, wherever the camera is.

### Drawing only what is on the screen

The map has 900 tiles; the screen shows 16 columns of them, 17 when the camera is between two columns. `DrawGround` draws those columns and skips the empty tiles:

```csharp
// Only the columns on the screen, and only the tiles that are not empty.
public void DrawGround(Camera camera)
{
    int cameraX = (int)camera.X;
    int first = cameraX / Tile;
    int last = first + Video.ScreenWidth / Tile;
    if (last >= Columns) last = Columns - 1;
    Video.SelectTexture(Sheet);
    for (int row = 0; row < rows.Length; row++)
    {
        string line = rows[row];
        for (int column = first; column <= last; column++)
        {
            char tile = line[column];
            if (tile == '.') continue;
            Video.SelectRegion(tile switch { '=' => Regions.Grass, '#' => Regions.Dirt, _ => Regions.Rock });
            Video.DrawRegionAt(column * Tile - cameraX, row * Tile);
        }
    }
}
```

The camera is turned into a whole number once, so every tile lands on a whole pixel and the tiles do not shimmer against each other. The switch expression picks the region from the character.

## Step 2: the ship and its shots

[step2.cs](examples/scroller/steps/step2.cs) adds the ship, flown with the d-pad, and its shots, fired while A is held.

![The ship near the rock ceiling, with shots ahead of it](images/ch14-step2.png)

### Actors

Everything that moves has a position, a hit box, a picture and an update of its own. That is an abstract class:

```csharp
abstract class Actor
{
    public bool Alive;
    public float X, Y;                  // the center, in world pixels
    protected float halfWidth = 8, halfHeight = 8;

    public Box Box => new Box(X, Y, halfWidth, halfHeight);

    protected abstract int Region { get; }
    protected virtual int Tint => Color.White;

    public virtual void Spawn(float x, float y)
    {
        X = x;
        Y = y;
        Alive = true;
    }

    // The state the actor had when the program started: a level begins with every slot like this.
    public virtual void Reset() => Alive = false;

    public abstract void Update(World world);

    public virtual void Hit(int damage, World world) => Alive = false;

    public void Draw(Camera camera)
    {
        if (!camera.Sees(X, halfWidth + 4)) return;
        Video.SelectTexture(Sheet);
        Video.SelectRegion(Region);
        if (Tint != Color.White) Video.SetMultiplyColor(Tint);
        Video.DrawRegionAt((int)(X - camera.X), (int)Y);
        if (Tint != Color.White) Video.SetMultiplyColor(Color.White);
    }
}
```

`Region` is abstract: each kind says which picture it shows now. `Tint` is virtual, for the red flash of a hit enemy. `Draw` is the same for everybody, and skips what is off the screen, so no drawing command is spent on a drone that is still 200 pixels away.

The player's shot is the smallest actor:

```csharp
// The player's bullet.
class Shot : Actor
{
    public Shot()
    {
        halfWidth = 6;
        halfHeight = 2;
    }

    protected override int Region => Regions.Shot;

    public override void Update(World world)
    {
        X += 7 + world.Camera.Speed;            // faster than the camera, so it leaves the screen
        if (X > world.Camera.X + Video.ScreenWidth + 20 || world.Level.Solid(X, Y)) Alive = false;
    }
}
```

### A generic pool

A shot appears, flies for a second and goes. There may be twenty at once, or none. The game keeps them in a **pool**: an array big enough for the most there can be, filled with objects when the game starts, each with an `Alive` flag. Firing brings a free one to life; a shot that leaves the screen only clears its flag.

```csharp
// A fixed set of actors of one kind, all made when the game starts.
class Pool<T> where T : Actor, new()
{
    private readonly T[] items;

    public Pool(int size)
    {
        items = new T[size];
        for (int i = 0; i < size; i++) items[i] = new T();
    }

    public int Size => items.Length;
    public T this[int i] => items[i];

    // Brings the first free slot to life. A full pool gives null, and the caller does without.
    public T Spawn(float x, float y)
    {
        foreach (T item in items)
        {
            if (item.Alive) continue;
            item.Spawn(x, y);
            return item;
        }
        return null;
    }

    public void Update(World world)
    {
        foreach (T item in items)
            if (item.Alive) item.Update(world);
    }

    public void Draw(Camera camera)
    {
        foreach (T item in items)
            if (item.Alive) item.Draw(camera);
    }

    public void Reset()
    {
        foreach (T item in items) item.Reset();
    }
}
```

The constraint `where T : Actor, new()` does two things, as in .NET: the pool may call `new T()`, and it may use whatever `Actor` has (`Alive`, `Spawn`, `Update`). The game has five pools, `Pool<Shot>` of 24, `Pool<Drone>` of 12, `Pool<Tank>` of 6, `Pool<EnemyShot>` of 12 and `Pool<Explosion>` of 12. v32csharp writes a copy of the class for each `T`, as C++ does with templates.

A full pool has a simple, visible meaning: the 25th shot is not fired. A `List<T>` with `Add` and `RemoveAt` would work too, but every new shot would be an object to make and, later, to free ([chapter 6](06-classes-and-collections.md)).

### A ship that rides the camera

The ship has a world position like everything else, but the player thinks of it as a position on the screen. So every frame it moves with the camera, then by the d-pad, and is then kept inside the screen:

```csharp
public override void Update(World world)
{
    Camera camera = world.Camera;
    int dx = Axis(Button.Left, Button.Right);
    int dy = Axis(Button.Up, Button.Down);
    X += camera.Speed + dx * 3;             // the ship rides the camera and moves on top of it
    Y += dy * 3;
    X = Math.Clamp(X, camera.X + 24, camera.X + Video.ScreenWidth - 24);
    Y = Math.Clamp(Y, 20f, 340f);

    flame.Update();

    if (cooldown > 0) cooldown--;
    if (Gamepad.IsHeld(Button.A) && cooldown == 0)
    {
        world.Fire(X + 24, Y);
        cooldown = 7;
        Sfx.Shoot();
    }
    if (protection > 0) protection--;
}
```

```csharp
private static int Axis(Button negative, Button positive) =>
    (Gamepad.IsHeld(positive) ? 1 : 0) - (Gamepad.IsHeld(negative) ? 1 : 0);
```

`IsHeld` is true while a button is down; `Axis` turns two buttons into -1, 0 or 1. A shot leaves every 7 frames while A is held: the cooldown is a counter, as every timer in the game is.

The flame of the ship is three pictures of four frames each. Which one shows is kept by a small struct:

```csharp
// Which picture of a looping animation is showing. A struct: each owner holds its own copy.
struct Animation
{
    private readonly int first, count, ticks;
    private int time;

    public Animation(int first, int count, int ticks)
    {
        this.first = first;
        this.count = count;
        this.ticks = ticks;
        time = 0;
    }

    public void Restart() => time = 0;

    public void Update()
    {
        time++;
        if (time >= count * ticks) time = 0;
    }

    public int Region => first + time / ticks;
}
```

A struct is a value: the ship's `flame` field *is* the animation, not a reference to one, and `flame.Update()` changes it in place, as in .NET. Each drone and tank carries its own the same way, with no object made for it.

## Step 3: waves, enemies and the rules

[step3.cs](examples/scroller/steps/step3.cs) is the game on one level, without sound or screens: waves of enemies, explosions, damage, three lives, a score and the HUD. A lost or cleared level starts again.

![The ship firing over two tanks on the ground, with enemy shots in the air and an explosion, the score 001400 and two lives](images/ch14-step3.png)

### Levels as data

A level is its name, its scroll speed, its map and a list of **waves**: at which x a wave appears, whether it is drones or tanks, how many, at which height and how far apart.

```csharp
// "When the right edge of the screen (plus 60) reaches X, launch Count enemies, the first at X
// and each next one Gap pixels further right, at height Y." A tank ignores Y: it stands on the ground.
struct Wave
{
    public readonly int X, Count, Y, Gap;
    public readonly Kind Kind;

    public Wave(int x, Kind kind, int count, int y, int gap)
    {
        X = x;
        Kind = kind;
        Count = count;
        Y = y;
        Gap = gap;
    }
}
```

```csharp
new Wave(700, Kind.Drone, 4, 150, 50),
new Wave(1000, Kind.Drone, 3, 120, 60),
new Wave(1150, Kind.Tank, 1, 0, 0),
new Wave(1400, Kind.Drone, 5, 180, 45),
```

These are the numbers of `starfall.md`, written down once, in an array for each level (`Level.All` in the finished game). Making the game harder is editing the table. The table is sorted by x, so only the next wave has to be watched. A wave is launched when the screen's right edge comes within 60 pixels of it, so its enemies fly in from outside:

```csharp
private void LaunchWaves()
{
    Wave[] waves = Level.Waves;
    while (nextWave < waves.Length && Camera.X + Video.ScreenWidth + 60 >= waves[nextWave].X)
        Launch(waves[nextWave++]);
}
```

```csharp
private void Launch(Wave wave)
{
    for (int i = 0; i < wave.Count; i++)
    {
        float x = wave.X + i * wave.Gap;
        Actor enemy;
        if (wave.Kind == Kind.Tank) enemy = tanks.Spawn(x, wave.Y);
        else enemy = drones.Spawn(x, wave.Y);
        if (enemy == null) break;               // no free slot: the rest of the wave is skipped
    }
}
```

### Enemies, drones and tanks

Drones and tanks have hit points, a score and a red flash in common. That goes in a second abstract class between them and `Actor`:

```csharp
abstract class Enemy : Actor
{
    private const int HitTint = unchecked((int)0xFF6060FF);     // 0xAABBGGRR: reddish

    protected int health;
    protected int points;
    private int flash;                  // frames of "just hit" tint left

    protected override int Tint => flash > 0 ? HitTint : Color.White;

    public override void Spawn(float x, float y)
    {
        base.Spawn(x, y);
        flash = 0;
    }

    public override void Update(World world)
    {
        if (flash > 0) flash--;
    }

    public override void Hit(int damage, World world)
    {
        health -= damage;
        flash = 4;
        if (health > 0) return;
        Alive = false;
        world.Explode(X, Y);
        world.Score += points;
    }
}
```

`override` methods call `base.Update(world)` and `base.Spawn(x, y)` to keep what the class above does. A drone adds the sine wave:

```csharp
// A saucer that weaves in a sine wave toward the left.
class Drone : Enemy
{
    private Animation animation;
    private float baseY, phase;

    public Drone()
    {
        halfWidth = 13;
        halfHeight = 12;
        points = 100;
        Reset();
    }

    protected override int Region => animation.Region;

    public override void Reset()
    {
        base.Reset();
        animation = new Animation(Regions.Drone, 2, 12);
    }

    public override void Spawn(float x, float y)
    {
        base.Spawn(x, y);
        health = 2;
        baseY = y;
        phase = x * 0.02f;              // neighbors in a line are out of step
    }

    public override void Update(World world)
    {
        base.Update(world);
        phase += 0.07f;
        X += -1.2f;
        Y = baseY + 32 * Math.Sin(phase);
        animation.Update();
        if (X < world.Camera.X - 40) Alive = false;
    }
}
```

The phase starts from the drone's x, so the drones of a wave, launched 50 pixels apart, are out of step and the wave looks like a snake rather than a marching line. A tank drives slowly left, and every frame takes its height from the ground under it, so it climbs and drops with the map:

```csharp
public override void Update(World world)
{
    base.Update(world);
    X += -0.4f;
    Y = world.Level.GroundTop((int)X / Level.Tile) - halfHeight;       // follow the ground
    animation.Update();
    if (reload > 0) reload--;
    Ship ship = world.Ship;
    if (reload == 0 && ship.Alive && X - ship.X > 100 && world.Camera.Sees(X, 0))
    {
        world.EnemyFire(X, Y - 14, ship.X - X, ship.Y - Y);
        reload = 100;
    }
    if (X < world.Camera.X - 60) Alive = false;
}
```

`World world` is passed to `Update` rather than kept in every actor: it is how a tank asks for the ground, the camera and the ship, and fires.

### Aiming a shot

A tank fires when it has reloaded, is on the screen and the ship is more than 100 pixels in front of it. The shot flies straight at where the ship was, at 2.5 pixels a frame however far that is. The direction is the difference between the two positions; dividing it by its length makes it 1 pixel long, and multiplying by the speed makes it the velocity:

```csharp
public void Aim(float dx, float dy, float speed)
{
    float length = Math.Sqrt(dx * dx + dy * dy);
    vx = 0;
    vy = 0;
    if (length == 0) return;
    vx = dx / length * speed;
    vy = dy / length * speed;
}
```

`Math.Sqrt` and `Math.Sin` work on `float` and use the console's own instructions.

### Boxes that overlap

Every hit in the game, except the ground's, is two boxes placed by their centres: they overlap when the centres are closer than the two half sizes added together, across and down.

```csharp
// A hit box: its center and half its size.
struct Box
{
    public float X, Y, HalfWidth, HalfHeight;

    public Box(float x, float y, float halfWidth, float halfHeight)
    {
        X = x;
        Y = y;
        HalfWidth = halfWidth;
        HalfHeight = halfHeight;
    }

    public bool Overlaps(Box other) =>
        Math.Abs(X - other.X) < HalfWidth + other.HalfWidth && Math.Abs(Y - other.Y) < HalfHeight + other.HalfHeight;
}
```

`Actor` has a property `Box => new Box(X, Y, halfWidth, halfHeight)`. For a struct, `new` allocates nothing: the value is built where it is used. A shot is tested against each live drone, then each tank, and the first it overlaps takes the damage:

```csharp
// Each bullet hits at most one enemy: the first it overlaps.
private void ShotsVersus<T>(Pool<T> enemies) where T : Enemy, new()
{
    for (int i = 0; i < shots.Size; i++)
    {
        Shot shot = shots[i];
        if (!shot.Alive) continue;
        for (int j = 0; j < enemies.Size; j++)
        {
            T enemy = enemies[j];
            if (!enemy.Alive || !shot.Box.Overlaps(enemy.Box)) continue;
            enemy.Hit(1, this);
            shot.Alive = false;
            break;
        }
    }
}
```

It is a generic method: the same code serves `Pool<Drone>` and `Pool<Tank>`, and the constraint `where T : Enemy` lets it call `Hit`. `ShotsVersus(drones)` needs no `<Drone>`; the type is inferred.

The ground is different. The ship is not a box for it but a dart, and five points of its outline are tested:

```csharp
public bool Touches(Level level) =>
    level.Solid(X + 18, Y) || level.Solid(X - 18, Y - 8) || level.Solid(X - 18, Y + 8)
    || level.Solid(X, Y + 11) || level.Solid(X, Y - 11);
```

### Damage, lives and the end of a level

A drone takes two hits and a tank five; `Enemy.Hit`, above, counts them. The ship running into an enemy does it five damage, which destroys either kind, and costs a life. A hit ship explodes and starts again protected for two seconds, unless that was its last life:

```csharp
private void HitShip()
{
    if (!Ship.Alive || Ship.Protected) return;
#if GODMODE
    return;                             // for testing: build with -DGODMODE
#endif
    Explode(Ship.X, Ship.Y);
    Sfx.Hurt();
    lives--;
    if (lives <= 0)
    {
        Ship.Alive = false;
        lost = true;
        cleared = false;
        timer = 150;
        return;
    }
    Ship.Spawn(Camera.X + 100, 180);
}
```

While it is protected the ship blinks: `World.Draw` skips it when `Blinked` is true, four frames out of every eight.

```csharp
public bool Protected => protection > 0;
public bool Blinked => (protection / 4) % 2 != 0;
```

A level is **cleared** when the camera reaches the end of the world, and **lost** with the last life. Either way it goes on for a few seconds, 3 after a clear and 2.5 after a loss, while the explosions finish, and only then does the game move on.

### The order of a frame

`starfall.md` says in which order things happen in a frame, because the order decides close calls. Every build follows it:

```csharp
public void Update()
{
    if ((cleared || lost) && timer > 0) timer--;
    Scroll();
    LaunchWaves();
    if (Ship.Alive) Ship.Update(this);
    tanks.Update(this);
    drones.Update(this);
    shots.Update(this);
    enemyShots.Update(this);
    explosions.Update(this);
    Collide();
}
```

and draws back to front: the backdrop, the ground, tanks, drones, shots, enemy shots, explosions, the ship and the HUD.

```csharp
public void Draw()
{
    Parallax.Backdrops(Camera);
    Level.DrawGround(Camera);
    tanks.Draw(Camera);
    drones.Draw(Camera);
    shots.Draw(Camera);
    enemyShots.Draw(Camera);
    explosions.Draw(Camera);
    if (Ship.Alive && !Ship.Blinked) Ship.Draw(Camera);
    DrawHud();
}
```

```csharp
private void DrawHud()
{
    Video.Print(10, 6, "SCORE");
    Video.Print(70, 6, $"{Score:D6}");
    Video.SelectTexture(Sheet);
    Video.SelectRegion(Regions.Life);
    for (int i = 0; i < lives; i++) Video.DrawRegionAt(300 + i * 26, 16);
    Video.Print(630 - Level.Name.Length * 10, 6, Level.Name);
#if SHOW_STATS
    Video.Print(10, 30, $"HEAP {v32.HeapUsed()}");
    Video.Print(10, 50, $"CYCLES {Time.CycleCounter()}");
#endif
}
```

`$"{Score:D6}"` formats the score with six digits. A string passed straight to `Video.Print` lives in scratch space, so making one every frame leaks nothing.

## Step 4: the whole game

The finished game adds sound, the title and end screens, the pause and the second level.

![Level 1 in play: drones, two of them red from a hit, a tank on the ground and the ship's shots](images/ch14-play.png)

### Several files, one program

| File | What is in it |
|---|---|
| [`scroller.cs`](examples/scroller/scroller.cs) | the cartridge lines and `Main` |
| [`Art.cs`](examples/scroller/Art.cs) | regions, text, the `Animation` struct, sounds |
| [`Level.cs`](examples/scroller/Level.cs) | `Wave`, `Camera`, `Parallax`, `Level` and its two tables |
| [`Terrain.cs`](examples/scroller/Terrain.cs) | the two maps (generated) |
| [`Actors.cs`](examples/scroller/Actors.cs) | `Box`, `Actor`, `Pool<T>`, shots and explosions |
| [`Ship.cs`](examples/scroller/Ship.cs) | the player |
| [`Enemies.cs`](examples/scroller/Enemies.cs) | `Enemy`, `Drone`, `Tank` |
| [`World.cs`](examples/scroller/World.cs) | a level being played |
| [`Scenes.cs`](examples/scroller/Scenes.cs) | `IScene`, the game loop, the three screens |

All nine go on the command line. The first one names the cartridge, and it is the one with the `#title`, `#texture` and `#sound` lines; the numbers they declare (`Sheet`, `Theme`) can be used in every file.

```sh
v32csharp scroller.cs Art.cs Level.cs Terrain.cs Actors.cs Ship.cs Enemies.cs World.cs Scenes.cs \
      -o obj/scroller.vbin --rom-xml=obj/scroller.xml && ./Make.sh
```

```csharp
static class Program
{
    static void Main()
    {
        Art.DefineRegions();
        var game = new Game();
        game.Run();
    }
}
```

### Music and effects

The music loops on channel 0, which it keeps to itself. An effect is played on whichever channel is free, and its volume is set on that channel afterwards; `PlaySound` returns the channel it took, or -1 when all are busy.

```csharp
// The sounds. The music keeps channel 0 to itself; an effect takes whichever channel is free.
static class Sfx
{
    private const int MusicChannel = 0;

    public static void Shoot() => Play(ShootFx, 0.35f);
    public static void Boom() => Play(BoomFx, 0.6f);
    public static void Hurt() => Play(HurtFx, 0.8f);
    public static void Clear() => Play(ClearFx, 0.7f);

    private static void Play(int sound, float volume)
    {
        int channel = Audio.PlaySound(sound);
        if (channel < 0) return;                    // all channels busy: the effect is dropped
        Audio.SelectChannel(channel);
        Audio.SetChannelVolume(volume);
    }

    public static void StartMusic()
    {
        Audio.StopChannel(MusicChannel);            // from the beginning, every time
        Audio.SelectSound(Theme);
        Audio.SetSoundLoop(true);
        Audio.PlaySoundInChannel(Theme, MusicChannel);
        Audio.SelectChannel(MusicChannel);
        Audio.SetChannelVolume(0.7f);
    }

    public static void PauseMusic() => Audio.PauseChannel(MusicChannel);
    public static void ResumeMusic() => Audio.ResumeChannel(MusicChannel);
    public static void StopMusic() => Audio.StopChannel(MusicChannel);
}
```

`Audio.StopChannel` before playing makes the music start from its first note at each level. `PauseChannel` keeps its place, where stopping would lose it ([chapter 11](11-sound.md)).

### Scenes and pause

The title, the level and the end screen are classes behind one interface ([chapter 8](08-game-loop-and-scenes.md)). `Update` returns the scene that takes over, or `null` to stay:

```csharp
interface IScene
{
    void Enter();                   // it has just become the current scene
    IScene Update();                // one step; returns the scene that takes over, or null to stay
    void Draw();
    void Leave();
}
```

```csharp
public void Run()
{
    IScene current = Title;
    current.Enter();
    IScene next = null;
    while (true)
    {
        if (next != null)
        {
            current.Leave();
            current = next;
            current.Enter();
        }
        next = current.Update();
        Video.ClearScreen(Color.Black);
        current.Draw();
        Time.EndFrame();
        Frame++;
    }
}
```

The change happens at the start of the next frame, after the old scene has drawn itself a last time. The three scenes exist from the start; `Prepare` hands one what it needs, and `Enter` does the rest. When level 1 is cleared, the play scene prepares level 2 and returns itself: it is left and entered again.

The play scene's `Update` is where the pause lives:

```csharp
public IScene Update()
{
    if (Gamepad.IsPressed(Button.Start))
    {
        paused = !paused;
        if (paused) Sfx.PauseMusic();
        else Sfx.ResumeMusic();
    }
    if (paused) return null;
    world.Update();
    if (world.Cleared && world.Number + 1 < Level.All.Length)
    {
        Prepare(world.Number + 1, world.Score, world.Lives);
        return this;                        // leave and enter again, with the next level
    }
    if (world.Cleared || world.Lost)
    {
        game.End.Prepare(world.Cleared, world.Score);
        return game.End;
    }
    return null;
}
```

A paused frame draws the world exactly as the frame before, so nothing moves. `IsPressed` is true only on the frame START goes down, so holding it does not flicker.

`Enter` calls `world.Start`, which puts every object back the way it was when the program began:

```csharp
public void Start(int levelNumber, int score, int startLives)
{
    number = levelNumber;
    Level = Level.All[levelNumber];
    Score = score;
    lives = startLives;
    nextWave = 0;
    cleared = false;
    lost = false;
    timer = 0;
    Camera.X = 0;
    Camera.Speed = Level.Scroll;
    shots.Reset();
    tanks.Reset();
    drones.Reset();
    enemyShots.Reset();
    explosions.Reset();
    Ship.Reset();
    Ship.Spawn(Camera.X + 100, 180);
}
```

`Reset` is more than clearing `Alive`: it also restarts each slot's animation. A drone slot that kept its old animation time would show the other picture of its lights in level 2, where the C++ build, which makes a new world, starts them over.

![SECTOR 2: a lower, bumpier ground, a line of drones, a tank flashing red](images/ch14-sector2.png)

### Proving that nothing is allocated

`v32.HeapUsed()` gives the words in use. Built with `-DSHOW_STATS`, the HUD shows it, with the cycles used so far in the frame:

```sh
v32csharp scroller.cs Art.cs Level.cs Terrain.cs Actors.cs Ship.cs Enemies.cs World.cs Scenes.cs \
      -DSHOW_STATS -DGODMODE -o obj/scroller.vbin --rom-xml=obj/scroller.xml && ./Make.sh
```

![The HUD in sector 2 with HEAP 17386 and CYCLES 76119 under the score](images/ch14-stats.png)

`HEAP 17386` is on the screen at the start of level 1, in level 2 and in a new game after the end screen. (`-DGODMODE` makes the ship impossible to hit, to reach the far end of a level while testing.)

## Checking it against the C++ build

Starfall has no random numbers, so two builds given the same buttons on the same frames must draw the same pictures. The C# cartridge and the [C++ one](../v32cxx/15-tutorial-scroller.md) were run on v32sim with the same scripted input and their screenshots compared:

```sh
v32sim -r -q --fast --max-frames=5700 \
    --input='START@30-31,A@60-9000,UP@200-230,DOWN@500-520,RIGHT@700-900,UP@1100-1140,START@4000-4001,A@4100-9000' \
    --screenshot-at=40-5400/10 --screenshot-file=cs-%d.png --audio=cs.wav bin/scroller.v32
```

Three such runs with different buttons, 537 pictures each, gave identical pictures, pixel for pixel, and identical sound. So did a run of 269 pictures of both games built with `-DGODMODE`, which goes through both levels, two pauses, `YOU WIN`, the title and a second game.

Comparing pictures is a strict test. It catches a wave launched a frame late, a tank one pixel low, a sum done in another order, and an animation that was not restarted.

## What it costs

A frame has 250,000 cycles ([chapter 8](08-game-loop-and-scenes.md)). These are the frames of play in a `-DGODMODE` run through both levels:

| Build | mean | worst frame |
|---|---|---|
| `v32csharp` | 42,097 (16.8%) | 93,704 (37%) |
| `v32csharp -O3` | 33,836 (13.5%) | 80,897 (32%) |
| `v32csharp -O3 --no-bounds-check` | 29,928 (12.0%) | 74,448 (30%) |
| the C++ build | 22,286 (8.9%) | 39,437 (16%) |

The game holds 60 frames a second in every build, with more than half of each frame to spare. It costs about twice what the C++ version does: C# checks array and string indexes, and this program builds a `Box` value for every collision test. [Chapter 16](16-debugging-and-performance.md) takes this game to the profiler and shows where the cycles go.

## Build it and run it

```sh
cd examples/scroller
python3 -I make_assets.py                                    # assets/ and Terrain.cs: already there
v32csharp scroller.cs Art.cs Level.cs Terrain.cs Actors.cs Ship.cs Enemies.cs World.cs Scenes.cs \
      -o obj/scroller.vbin --rom-xml=obj/scroller.xml && ./Make.sh
Vircon32 bin/scroller.v32
```

The d-pad flies, A fires, START pauses. When v32opt is installed, `Make.sh` also writes `bin/scrollerOpt.v32`.

## Ideas to extend it

- **A third level.** Add a map to `make_assets.py` and a third `Level` to `Level.All`. The scenes count the levels with `Level.All.Length`, so nothing else changes.
- **Power-ups.** A `PowerUp : Actor` in a pool of its own; touching one shortens the cooldown for a while.
- **A boss.** An `Enemy` with many hit points and an `Update` written with `yield`, one step of its attack pattern at a time ([chapter 8](08-game-loop-and-scenes.md)).
- **A best score.** Save it on the memory card, as in [chapter 15](15-saves-and-errors.md).

---

← [13. Tutorial: Snake](13-tutorial-snake.md) · [Index](README.md) · [15. Saves and errors](15-saves-and-errors.md) →
