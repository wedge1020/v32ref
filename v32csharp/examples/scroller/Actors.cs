// Actors.cs: what everything that moves has in common, the pool they live in, and the small ones.
using System;
using Vircon32;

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
