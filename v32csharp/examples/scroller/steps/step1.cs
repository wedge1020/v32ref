// step1.cs: the camera, the parallax backdrop and the ground (chapter 14)
//   v32csharp step1.cs -o obj/step1.vbin --rom-xml=obj/step1.xml && ./Make.sh

#title "Starfall, step 1"
#texture Sheet "../assets/sheet.png"
#texture Backdrop "../assets/backdrop.png"

using Vircon32;

static class Program
{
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
