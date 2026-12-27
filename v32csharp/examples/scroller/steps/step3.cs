// step3.cs: enemies, waves and collisions (chapter 14)
//   v32csharp step3.cs -o obj/step3.vbin --rom-xml=obj/step3.xml && ./Make.sh

#title "Starfall, step 3"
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
            if (world.Over) world.Start();      // cleared or lost: once more from the beginning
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

enum Kind { Drone, Tank }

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

class Level
{
    public const int Tile = 40;

    public readonly string Name;
    public readonly float Scroll;
    public readonly Wave[] Waves;
    private readonly string[] rows;

    public Level(string name, float scroll, string[] rows, Wave[] waves)
    {
        Name = name;
        Scroll = scroll;
        this.rows = rows;
        Waves = waves;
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

// A level being played. Everything in it is made once; Start() puts it back to the beginning.
class World
{
    public readonly Camera Camera = new Camera();
    public readonly Ship Ship = new Ship();
    private static readonly Wave[] waves1 = new Wave[]
    {
        new Wave(700, Kind.Drone, 4, 150, 50),
        new Wave(1000, Kind.Drone, 3, 120, 60),
        new Wave(1150, Kind.Tank, 1, 0, 0),
        new Wave(1400, Kind.Drone, 5, 180, 45),
        new Wave(1700, Kind.Tank, 1, 0, 0),
        new Wave(1800, Kind.Drone, 4, 130, 55),
        new Wave(2050, Kind.Drone, 4, 200, 55),
        new Wave(2250, Kind.Tank, 2, 0, 140),
        new Wave(2600, Kind.Drone, 6, 150, 40),
        new Wave(2900, Kind.Tank, 1, 0, 0),
        new Wave(3050, Kind.Drone, 5, 120, 45),
        new Wave(3200, Kind.Drone, 5, 200, 45),
        new Wave(3400, Kind.Tank, 2, 0, 160),
    };

    public readonly Level Level;
    public int Score;

    private readonly Pool<Shot> shots = new Pool<Shot>(24);
    private readonly Pool<Tank> tanks = new Pool<Tank>(6);
    private readonly Pool<Drone> drones = new Pool<Drone>(12);
    private readonly Pool<EnemyShot> enemyShots = new Pool<EnemyShot>(12);
    private readonly Pool<Explosion> explosions = new Pool<Explosion>(12);

    private int lives;
    private int nextWave;
    private bool cleared, lost;
    private int timer;                  // frames until the screen changes, once cleared or lost

    public World()
    {
        Level = new Level("SECTOR 1", 1.5f, Terrain.Level1, waves1);
        Start();
    }

    public void Start()
    {
        Score = 0;
        lives = 3;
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

    public bool Over => (cleared || lost) && timer <= 0;

    public void Fire(float x, float y) => shots.Spawn(x, y);

    public void EnemyFire(float x, float y, float dx, float dy)
    {
        EnemyShot shot = enemyShots.Spawn(x, y);
        if (shot != null) shot.Aim(dx, dy, 2.5f);
    }

    public void Explode(float x, float y)
    {
        explosions.Spawn(x, y);
    }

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

    private void Scroll()
    {
        float end = Level.Width - Video.ScreenWidth;
        if (Camera.X < end)
        {
            Camera.Update();
            return;
        }
        Camera.X = end;
        if (cleared || lost) return;
        cleared = true;
        timer = 180;
    }

    private void LaunchWaves()
    {
        Wave[] waves = Level.Waves;
        while (nextWave < waves.Length && Camera.X + Video.ScreenWidth + 60 >= waves[nextWave].X)
            Launch(waves[nextWave++]);
    }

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

    private void Collide()
    {
        if (Ship.Alive && Ship.Touches(Level)) HitShip();
        ShotsVersus(drones);
        ShotsVersus(tanks);
        if (!Ship.Alive) return;
        ShipVersus(drones);
        ShipVersus(tanks);
        ShipVersus(enemyShots);
    }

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

    // The first thing of a pool that touches the ship is destroyed, and the ship is hit.
    private void ShipVersus<T>(Pool<T> others) where T : Actor, new()
    {
        for (int i = 0; i < others.Size; i++)
        {
            T other = others[i];
            if (!other.Alive || !Ship.Box.Overlaps(other.Box)) continue;
            other.Hit(5, this);
            HitShip();
            return;
        }
    }

    private void HitShip()
    {
        if (!Ship.Alive || Ship.Protected) return;
#if GODMODE
        return;                             // for testing: build with -DGODMODE
#endif
        Explode(Ship.X, Ship.Y);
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
}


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

// A tank's bullet, with a velocity in world pixels per frame.
class EnemyShot : Actor
{
    private float vx, vy;

    public EnemyShot()
    {
        halfWidth = 4;
        halfHeight = 4;
    }

    protected override int Region => Regions.EnemyShot;

    public void Aim(float dx, float dy, float speed)
    {
        float length = Math.Sqrt(dx * dx + dy * dy);
        vx = 0;
        vy = 0;
        if (length == 0) return;
        vx = dx / length * speed;
        vy = dy / length * speed;
    }

    public override void Update(World world)
    {
        X += vx;
        Y += vy;
        if (!world.Camera.Sees(X, 8) || Y < 0 || Y > 360 || world.Level.Solid(X, Y)) Alive = false;
    }
}

// Five pictures of four frames each, and the slot is free again.
class Explosion : Actor
{
    private Animation animation = new Animation(Regions.Boom, 5, 4);
    private int life;

    protected override int Region => animation.Region;

    public override void Spawn(float x, float y)
    {
        base.Spawn(x, y);
        animation.Restart();
        life = 20;
    }

    public override void Update(World world)
    {
        animation.Update();
        life--;
        if (life <= 0) Alive = false;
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

    public bool Protected => protection > 0;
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

// A tank that rides the ground and shoots at the ship.
class Tank : Enemy
{
    private Animation animation;
    private int reload;

    public Tank()
    {
        halfWidth = 19;
        halfHeight = 15;
        points = 250;
        Reset();
    }

    protected override int Region => animation.Region;

    public override void Reset()
    {
        base.Reset();
        animation = new Animation(Regions.Tank, 2, 10);
    }

    public override void Spawn(float x, float y)
    {
        base.Spawn(x, y);
        health = 5;
        reload = 60;
    }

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
