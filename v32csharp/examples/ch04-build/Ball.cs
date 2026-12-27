// Ball.cs: the ball of bounce.cs (chapter 4)
//   v32csharp bounce.cs Ball.cs -o obj/bounce.vbin --rom-xml=obj/bounce.xml && ./Make.sh
using Vircon32;

class Ball
{
    public const int Size = 16;

    private int x, y, dx, dy;

    public Ball(int x, int y, int dx, int dy)
    {
        this.x = x;
        this.y = y;
        this.dx = dx;
        this.dy = dy;
    }

    /// Moves one frame; true when the ball hit an edge of the screen.
    public bool Move()
    {
        bool hitSide = x + dx < 0 || x + dx > Video.ScreenWidth - Size;
        bool hitEnd = y + dy < 0 || y + dy > Video.ScreenHeight - Size;
        if (hitSide) dx = -dx;
        if (hitEnd) dy = -dy;
        x += dx;
        y += dy;
        return hitSide || hitEnd;
    }

    public void Draw() => Video.DrawRegionAt(x, y);
}
