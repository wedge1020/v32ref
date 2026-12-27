// graphics.cs: regions, hotspots, zoom, rotation, colors, blending and text on one screen (chapter 9)
//   v32csharp graphics.cs -o obj/graphics.vbin --rom-xml=obj/graphics.xml && ./Make.sh
#title "Graphics"
#texture Sheet "assets/snake.png"
using Vircon32;

static class Program
{
    // region numbers of Sheet: the program chooses them
    const int Head = 0, Body = 1, Tail = 2, Apple = 3, Corner = 4;

    static void DefineRegions()
    {
        Video.SelectTexture(Sheet);
        // four 20x20 pictures, 4 pixels apart, hotspot in the middle of each
        Video.DefineRegionMatrix(Head, 0, 0, 19, 19, 10, 10, 4, 1, 4);
        // the head again, with its hotspot in its top left corner
        Video.SelectRegion(Corner);
        Video.DefineRegionTopLeft(0, 0, 19, 19);
    }

    static void Zoomed(int region, int x, int y, float scaleX, float scaleY)
    {
        Video.SelectRegion(region);
        Video.SetDrawingScale(scaleX, scaleY);
        Video.DrawRegionZoomedAt(x, y);
    }

    static void Main()
    {
        DefineRegions();
        float angle = 0;

        while (true)
        {
            angle += 0.03f;                     // radians a frame
            Video.ClearScreen(Color.RGB(24, 28, 40));
            Video.SelectTexture(Sheet);

            // as it is, zoomed, stretched, mirrored
            Video.SelectRegion(Apple);
            Video.DrawRegionAt(60, 60);
            Zoomed(Apple, 140, 60, 3, 3);
            Zoomed(Apple, 250, 60, 4, 1.5f);
            Zoomed(Head, 360, 60, 3, 3);
            Zoomed(Head, 450, 60, -3, 3);

            // turned about the hotspot: the middle, then the corner
            Video.SetDrawingAngle(angle);
            Video.SelectRegion(Head);
            Video.SetDrawingScale(3, 3);
            Video.DrawRegionRotozoomedAt(80, 160);
            Video.SelectRegion(Corner);
            Video.DrawRegionRotozoomedAt(200, 160);
            Video.FillRect(198, 158, 4, 4, Color.Yellow);       // the hotspot
            Video.SelectRegion(Tail);
            Video.DrawRegionRotatedAt(280, 160);

            // the multiply color tints what is drawn after it
            for (int i = 0; i < 6; i++)
            {
                Video.SetMultiplyColor(Color.RGB(40 * i, 255 - 30 * i, 120 + 20 * i));
                Zoomed(Body, 350 + 34 * i, 160, 1.5f, 1.5f);
            }
            Video.SetMultiplyColor(Color.RGBA(255, 255, 255, 80));    // mostly see-through
            Zoomed(Head, 580, 160, 3, 3);
            Video.SetMultiplyColor(Color.White);

            // blending: what is drawn adds to the screen, or takes from it
            Video.SetBlendingMode(Blending.Add);
            Video.FillRect(40, 240, 70, 70, Color.RGB(200, 0, 0));
            Video.FillRect(75, 260, 70, 70, Color.RGB(0, 200, 0));
            Video.FillRect(110, 240, 70, 70, Color.RGB(0, 0, 200));
            Video.SetBlendingMode(Blending.Alpha);
            Video.FillRect(210, 240, 150, 90, Color.GrayLevel(200));
            Video.SetBlendingMode(Blending.Subtract);
            Video.FillRect(240, 260, 90, 50, Color.RGB(0, 90, 180));
            Video.SetBlendingMode(Blending.Alpha);

            Video.FillRect(400, 240, 200, 90, Color.RGBA(255, 80, 80, 128));
            Video.Print(420, 250, "Video.Print");
            Video.SetMultiplyColor(Color.Yellow);
            Video.Print(420, 280, "in yellow");
            Video.SetMultiplyColor(Color.White);

            Time.EndFrame();
        }
    }
}
