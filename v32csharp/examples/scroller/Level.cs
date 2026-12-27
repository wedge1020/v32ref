// Level.cs: what a level is, as data; the camera, the backdrop and the ground.
using Vircon32;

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

    public static readonly Level[] All =
    {
        new Level("SECTOR 1", 1.5f, Terrain.Level1, new Wave[]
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
        }),
        new Level("SECTOR 2", 2.0f, Terrain.Level2, new Wave[]
        {
            new Wave(700, Kind.Drone, 5, 140, 40),
            new Wave(900, Kind.Tank, 2, 0, 120),
            new Wave(1100, Kind.Drone, 6, 190, 35),
            new Wave(1350, Kind.Drone, 6, 120, 35),
            new Wave(1500, Kind.Tank, 2, 0, 100),
            new Wave(1800, Kind.Drone, 7, 160, 35),
            new Wave(2000, Kind.Tank, 3, 0, 100),
            new Wave(2300, Kind.Drone, 6, 130, 40),
            new Wave(2300, Kind.Drone, 6, 200, 40),
            new Wave(2700, Kind.Tank, 3, 0, 110),
            new Wave(2900, Kind.Drone, 8, 160, 30),
            new Wave(3150, Kind.Drone, 6, 120, 35),
            new Wave(3300, Kind.Drone, 6, 210, 35),
            new Wave(3450, Kind.Tank, 3, 0, 120),
        }),
    };
}
