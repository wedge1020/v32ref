// bounce.cs: two source files, a picture, a sound and a save (chapter 4)
//   v32csharp bounce.cs Ball.cs -o obj/bounce.vbin --rom-xml=obj/bounce.xml && ./Make.sh
#title "Bounce"
#version "1.0"
#saveid "v32cs bounce"
#texture BallSheet "assets/ball.png"
#sound Blip "assets/blip.wav"
using System.Collections.Generic;
using Vircon32;

static class Program
{
    static void Main()
    {
        Video.SelectTexture(BallSheet);
        Video.SelectRegion(0);
        Video.DefineRegionTopLeft(0, 0, Ball.Size - 1, Ball.Size - 1);

        var balls = new List<Ball>
        {
            new Ball(100, 100, 3, 2),
            new Ball(300, 50, -2, 4),
        };

        // the total of all the bounces so far, kept on the memory card
        var save = new int[1];
        if (MemoryCard.State() == CardState.Ready && MemoryCard.Exists("bounces"))
        {
            int[] loaded = MemoryCard.Load("bounces");
            save[0] = loaded[0];
            v32.Delete(loaded);
        }
        string message = "START saves";

        while (true)
        {
            foreach (var ball in balls)
                if (ball.Move())
                {
                    save[0]++;
                    Audio.PlaySound(Blip);
                }
            if (Gamepad.IsPressed(Button.Start))
                message = MemoryCard.Save("bounces", save) ? "Saved" : "Not saved";

            Video.ClearScreen(Color.RGB(16, 24, 48));
            foreach (var ball in balls)
                ball.Draw();
            Video.Print(10, 10, $"Bounces: {save[0]}");
            Video.Print(10, 330, message);
            Time.EndFrame();
        }
    }
}
