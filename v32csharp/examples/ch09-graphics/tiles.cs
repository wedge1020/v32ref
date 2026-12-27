// tiles.cs: a scrolling tile map drawn two ways, with what each costs (chapter 9)
//   v32csharp tiles.cs -o obj/tiles.vbin --rom-xml=obj/tiles.xml && ./Make.sh
#title "Tiles"
#texture Tiles "assets/room.png"
#tilemap Level "assets/level.tmx"
using System;
using Vircon32;

static class Program
{
    const int PlayerRegion = 3, Speed = 5;
    const int WorldWidth = Level_WIDTH * Level_TILE_WIDTH;
    const int WorldHeight = Level_HEIGHT * Level_TILE_HEIGHT;

    // the map as DrawTiles wants it: a region number per cell, -1 for nothing
    static readonly int[] Cells = new int[Level_WIDTH * Level_HEIGHT];

    static void CopyLevel()
    {
        for (int y = 0; y < Level_HEIGHT; y++)
            for (int x = 0; x < Level_WIDTH; x++)
                Cells[y * Level_WIDTH + x] = Level[y, x] != 0 ? Level[y, x] : -1;
    }

    static void DrawWithLoop(int cameraX, int cameraY)
    {
        int lastColumn = Math.Min((cameraX + Video.ScreenWidth - 1) / Level_TILE_WIDTH, Level_WIDTH - 1);
        int lastRow = Math.Min((cameraY + Video.ScreenHeight - 1) / Level_TILE_HEIGHT, Level_HEIGHT - 1);
        for (int y = cameraY / Level_TILE_HEIGHT; y <= lastRow; y++)
            for (int x = cameraX / Level_TILE_WIDTH; x <= lastColumn; x++)
            {
                int tile = Level[y, x];
                if (tile == 0) continue;
                Video.SelectRegion(tile);
                Video.DrawRegionAt(x * Level_TILE_WIDTH - cameraX, y * Level_TILE_HEIGHT - cameraY);
            }
    }

    static void Main()
    {
        Video.SelectTexture(Tiles);
        Video.DefineRegionMatrix(0, 0, 0, 31, 31, 0, 0, 4, 1, 0);     // tile n is region n
        CopyLevel();

        int playerX = 320, playerY = 340;
        bool useDrawTiles = false;

        while (true)
        {
            if (Gamepad.IsPressed(Button.A)) useDrawTiles = !useDrawTiles;
            if (Gamepad.IsHeld(Button.Left)) playerX -= Speed;
            if (Gamepad.IsHeld(Button.Right)) playerX += Speed;
            if (Gamepad.IsHeld(Button.Up)) playerY -= Speed;
            if (Gamepad.IsHeld(Button.Down)) playerY += Speed;
            playerX = Math.Clamp(playerX, 0, WorldWidth - 32);
            playerY = Math.Clamp(playerY, 0, WorldHeight - 32);

            // the camera: the player in the middle, without showing past the edges
            int cameraX = Math.Clamp(playerX + 16 - Video.ScreenWidth / 2, 0, WorldWidth - Video.ScreenWidth);
            int cameraY = Math.Clamp(playerY + 16 - Video.ScreenHeight / 2, 0, WorldHeight - Video.ScreenHeight);

            Video.ClearScreen(Color.RGB(30, 40, 70));
            Video.SelectTexture(Tiles);

            int start = Time.CycleCounter();
            if (useDrawTiles)
                Video.DrawTiles(Cells, Level_WIDTH, cameraX, cameraY, Level_TILE_WIDTH, Level_TILE_HEIGHT);
            else
                DrawWithLoop(cameraX, cameraY);
            int cycles = Time.CycleCounter() - start;

            Video.SelectRegion(PlayerRegion);
            Video.DrawRegionAt(playerX - cameraX, playerY - cameraY);

            Video.FillRect(0, 0, Video.ScreenWidth, 26, Color.RGBA(0, 0, 0, 200));
            Video.Print(10, 3, useDrawTiles ? "A: DrawTiles" : "A: a loop");
            Video.Print(200, 3, $"tiles: {cycles} cycles");
            Video.Print(460, 3, $"camera {cameraX},{cameraY}");
            Time.EndFrame();
        }
    }
}
