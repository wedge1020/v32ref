// World.cs: a level being played. Everything in it is made once; Start() puts it back to the beginning.
using Vircon32;

class World
{
    public readonly Camera Camera = new Camera();
    public readonly Ship Ship = new Ship();
    public Level Level;
    public int Score;

    private readonly Pool<Shot> shots = new Pool<Shot>(24);
    private readonly Pool<Tank> tanks = new Pool<Tank>(6);
    private readonly Pool<Drone> drones = new Pool<Drone>(12);
    private readonly Pool<EnemyShot> enemyShots = new Pool<EnemyShot>(12);
    private readonly Pool<Explosion> explosions = new Pool<Explosion>(12);

    private int number;                 // 0 or 1
    private int lives;
    private int nextWave;
    private bool cleared, lost;
    private int timer;                  // frames until the screen changes, once cleared or lost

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

    public int Number => number;
    public int Lives => lives;
    public bool Cleared => cleared && !lost && timer <= 0;
    public bool Lost => lost && timer <= 0;

    public void Fire(float x, float y) => shots.Spawn(x, y);

    public void EnemyFire(float x, float y, float dx, float dy)
    {
        EnemyShot shot = enemyShots.Spawn(x, y);
        if (shot != null) shot.Aim(dx, dy, 2.5f);
    }

    public void Explode(float x, float y)
    {
        explosions.Spawn(x, y);
        Sfx.Boom();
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
        Sfx.Clear();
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
