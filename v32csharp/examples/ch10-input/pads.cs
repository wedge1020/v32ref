// pads.cs: the four gamepads, button by button (chapter 10)
//   v32csharp pads.cs -o obj/pads.vbin --rom-xml=obj/pads.xml && ./Make.sh
#title "Gamepads"
using Vircon32;

static class Program
{
    static readonly int[] Presses = new int[4];
    static readonly int[] Releases = new int[4];

    // the raw counter of a button: > 0 frames held, <= 0 frames since it was let go
    static int Counter(Button b) => b switch
    {
        Button.Left => Gamepad.Left(),
        Button.Right => Gamepad.Right(),
        Button.Up => Gamepad.Up(),
        Button.Down => Gamepad.Down(),
        Button.A => Gamepad.ButtonA(),
        Button.B => Gamepad.ButtonB(),
        Button.X => Gamepad.ButtonX(),
        Button.Y => Gamepad.ButtonY(),
        Button.L => Gamepad.ButtonL(),
        Button.R => Gamepad.ButtonR(),
        _ => Gamepad.ButtonStart()
    };

    static void DrawPad(int port, int top)
    {
        Gamepad.Select(port);                   // everything below reads this gamepad
        Video.Print(10, top, $"PAD {port + 1}");
        if (!Gamepad.IsConnected())
        {
            Video.Print(100, top, "not connected");
            return;
        }
        for (int i = 0; i <= (int)Button.Start; i++)
        {
            Button b = (Button)i;
            int x = 7 + 57 * i;
            Video.FillRect(x, top + 22, 55, 24, Gamepad.IsHeld(b) ? Color.RGB(40, 160, 90) : Color.RGB(50, 55, 70));
            Video.Print(x + 2, top + 24, b.ToString());
            int held = Counter(b);
            if (held > 0) Video.FillRect(x, top + 50, held % 56, 5, Color.Yellow);
            if (Gamepad.IsPressed(b)) Presses[port]++;
            if (Gamepad.IsReleased(b)) Releases[port]++;
        }
        Video.Print(100, top, $"pressed {Presses[port]}  released {Releases[port]}");
    }

    static void Main()
    {
        while (true)
        {
            Video.ClearScreen(Color.RGB(20, 22, 30));
            for (int port = 0; port < 4; port++)
                DrawPad(port, 20 + 84 * port);
            Time.EndFrame();
        }
    }
}
