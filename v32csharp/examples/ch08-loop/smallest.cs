// smallest.cs: the smallest game loop (chapter 8)
//   v32csharp smallest.cs -o obj/smallest.vbin --rom-xml=obj/smallest.xml && ./Make.sh
#title "Smallest loop"
using Vircon32;

static class Smallest
{
    static void Main()
    {
        int x = 0;
        while (true)
        {
            x = (x + 4) % Video.ScreenWidth;                    // update
            Video.ClearScreen(Color.RGB(20, 24, 40));           // draw
            Video.FillRect(x, 168, 24, 24, Color.Yellow);
            Time.EndFrame();                                    // wait for the next frame
        }
    }
}
