// step2.cs: the ship, its shots and a pool (chapter 14)
//   v32csharp step2.cs -o obj/step2.vbin --rom-xml=obj/step2.xml && ./Make.sh

#title "Starfall, step 2"
#texture Sheet "../assets/sheet.png"
#texture Backdrop "../assets/backdrop.png"

using System;
using Vircon32;

static class Program
{
    static void Main()
    {
        Art.DefineRegions();
        var world = new World();
        while (true)
        {
            world.Update();
            Video.ClearScreen(Color.Black);
            world.Draw();
            Time.EndFrame();
        }
    }
}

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

static class Art
{
    public static void DefineRegions()
    {
        Video.SelectTexture(Sheet);
        Define(Regions.Grass, 0, 0, 40, 40, 0, 0);
        Define(Regions.Dirt, 40, 0, 40, 40, 0, 0);
        Define(Regions.Rock, 80, 0, 40, 40, 0, 0);
        for (int i = 0; i < 3; i++) Define(Regions.Ship + i, i * 40, 40, 40, 24, 20, 12);
        for (int i = 0; i < 2; i++) Define(Regions.Drone + i, i * 28, 64, 28, 28, 14, 14);
        for (int i = 0; i < 2; i++) Define(Regions.Tank + i, i * 40, 96, 40, 32, 20, 16);
        Define(Regions.Shot, 128, 40, 12, 4, 6, 2);
        Define(Regions.EnemyShot, 128, 48, 8, 8, 4, 4);
        for (int i = 0; i < 5; i++) Define(Regions.Boom + i, i * 32, 128, 32, 32, 16, 16);
        Define(Regions.Life, 160, 40, 20, 12, 10, 6);

        Video.SelectTexture(Backdrop);
        Define(Regions.Stars, 0, 0, 640, 360, 0, 0);
        Define(Regions.Mountains, 0, 360, 640, 140, 0, 0);
    }

    private static void Define(int region, int x, int y, int width, int height, int hotX, int hotY)
    {
        Video.SelectRegion(region);
        Video.DefineRegion(x, y, x + width - 1, y + height - 1, x + hotX, y + hotY);
    }
}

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

class Camera
{
    public float X;             // the world x of the screen's left edge
    public float Speed;         // world pixels per frame

    public void Update() => X += Speed;

    // Is something centered at worldX, "half" pixels to each side, on the screen?
    public bool Sees(float worldX, float half) => worldX + half > X && worldX - half < X + Video.ScreenWidth;
}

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

class Level
{
    public const int Tile = 40;

    public readonly string Name;
    public readonly float Scroll;
    private readonly string[] rows;

    public Level(string name, float scroll, string[] rows)
    {
        Name = name;
        Scroll = scroll;
        this.rows = rows;
    }

    private int Columns => rows[0].Length;
    public float Width => Columns * Tile;

    // Is the world point (x, y) inside a tile? Outside the map nothing is solid.
    public bool Solid(float x, float y)
    {
        int column = (int)x / Tile, row = (int)y / Tile;
        if (column < 0 || column >= Columns || row < 0 || row >= rows.Length) return false;
        return rows[row][column] != '.';
    }

    // The y of the first grass tile of a column, from the top.
    public float GroundTop(int column)
    {
        if (column >= 0 && column < Columns)
            for (int row = 0; row < rows.Length; row++)
                if (rows[row][column] == '=') return row * Tile;
        return rows.Length * Tile;
    }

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
}

// What the things in it need to know about, and the order they are handled in.
class World
{
    public readonly Camera Camera = new Camera();
    public readonly Ship Ship = new Ship();
    public readonly Level Level = new Level("SECTOR 1", 1.5f, Terrain.Level1);
    private readonly Pool<Shot> shots = new Pool<Shot>(24);

    public World()
    {
        Camera.Speed = Level.Scroll;
        Ship.Spawn(100, 180);
    }

    public void Fire(float x, float y) => shots.Spawn(x, y);

    public void Update()
    {
        float end = Level.Width - Video.ScreenWidth;
        if (Camera.X < end) Camera.Update();
        else Camera.X = end;
        Ship.Update(this);
        shots.Update(this);
    }

    public void Draw()
    {
        Parallax.Backdrops(Camera);
        Level.DrawGround(Camera);
        shots.Draw(Camera);
        if (!Ship.Blinked) Ship.Draw(Camera);
    }
}

abstract class Actor
{
    public bool Alive;
    public float X, Y;                  // the center, in world pixels
    protected float halfWidth = 8, halfHeight = 8;

    protected abstract int Region { get; }

    public virtual void Spawn(float x, float y)
    {
        X = x;
        Y = y;
        Alive = true;
    }

    // The state the actor had when the program started: a level begins with every slot like this.
    public virtual void Reset() => Alive = false;

    public abstract void Update(World world);

    public void Draw(Camera camera)
    {
        if (!camera.Sees(X, halfWidth + 4)) return;
        Video.SelectTexture(Sheet);
        Video.SelectRegion(Region);
        Video.DrawRegionAt((int)(X - camera.X), (int)Y);
    }
}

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

class Ship : Actor
{
    private Animation flame;
    private int cooldown;           // frames until it may fire again
    private int protection;         // frames left in which a hit does nothing

    public Ship()
    {
        halfWidth = 18;
        halfHeight = 9;
        Reset();
    }

    protected override int Region => flame.Region;

    public bool Blinked => (protection / 4) % 2 != 0;

    public override void Reset()
    {
        base.Reset();
        flame = new Animation(Regions.Ship, 3, 4);
    }

    public override void Spawn(float x, float y)
    {
        base.Spawn(x, y);
        cooldown = 0;
        protection = 120;
    }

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
        }
        if (protection > 0) protection--;
    }

    private static int Axis(Button negative, Button positive) =>
        (Gamepad.IsHeld(positive) ? 1 : 0) - (Gamepad.IsHeld(negative) ? 1 : 0);

    // Do any of five points of the ship touch the ground or the ceiling?
    public bool Touches(Level level) =>
        level.Solid(X + 18, Y) || level.Solid(X - 18, Y - 8) || level.Solid(X - 18, Y + 8)
        || level.Solid(X, Y + 11) || level.Solid(X, Y - 11);
}

// The map of level 1, one string per row.
static class Terrain
{
    public static readonly string[] Level1 =
    {
        ".........................RRRRRRRRRRRRRRRRRRRRRRRRR.....RRRR.....RR.......RRRRRR.....................",
        "............................RR......................................................................",
        "....................................................................................................",
        "....................................................................................................",
        "....................................................................................................",
        "....................................................................................................",
        "............=..=.....................============...................................................",
        "..........==#==#=............========############=.............================.......=......==.....",
        "==========#######============#####################=============################=======#======##=====",
    };
}
