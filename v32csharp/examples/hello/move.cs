// move.cs: text that the d-pad moves, drawn afresh every frame (chapter 3)
//   v32csharp move.cs -o obj/move.vbin --rom-xml=obj/move.xml && ./Make.sh
#title "Hello, mover"
using System;
using Vircon32;

static class Program
{
    const int Speed = 4;                    // pixels per frame
    const string Message = "HELLO, WORLD";

    static void Main()
    {
        int x = 260, y = 170;
        while (true)
        {
            if (Gamepad.IsHeld(Button.Left)) x -= Speed;
            if (Gamepad.IsHeld(Button.Right)) x += Speed;
            if (Gamepad.IsHeld(Button.Up)) y -= Speed;
            if (Gamepad.IsHeld(Button.Down)) y += Speed;

            // a letter of the console's font is 10 x 20 pixels
            x = Math.Clamp(x, 0, Video.ScreenWidth - Message.Length * 10);
            y = Math.Clamp(y, 0, Video.ScreenHeight - 20);

            Video.ClearScreen(Color.Black);
            Video.Print(x, y, Message);
            Time.EndFrame();                // show the picture, wait for the next frame
        }
    }
}
