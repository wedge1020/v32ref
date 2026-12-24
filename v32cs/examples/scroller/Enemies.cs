// Enemies.cs: the things that have hit points and are worth points.
using System;
using Vircon32;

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
