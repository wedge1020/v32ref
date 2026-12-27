// Ship.cs: the player.
using System;
using Vircon32;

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
            Sfx.Shoot();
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
