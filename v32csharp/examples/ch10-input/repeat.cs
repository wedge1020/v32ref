// repeat.cs: a menu with key repeat, and a shot charged by holding A (chapter 10)
//   v32csharp repeat.cs -o obj/repeat.vbin --rom-xml=obj/repeat.xml && ./Make.sh
#title "Key repeat"
using Vircon32;

static class Program
{
    static readonly string[] Items = { "Speed", "Lives", "Volume", "Level", "Enemies" };
    static readonly int[] Values = { 5, 3, 8, 1, 4 };

    // true when the button goes down, then again every `interval` frames after `delay`
    static bool Repeats(int held, int delay = 20, int interval = 6) =>
        held == 1 || (held >= delay && (held - delay) % interval == 0);

    static void Main()
    {
        int row = 0, charge = 0, shot = 0;

        while (true)
        {
            if (Repeats(Gamepad.Up())) row = (row + Items.Length - 1) % Items.Length;
            if (Repeats(Gamepad.Down())) row = (row + 1) % Items.Length;
            if (Repeats(Gamepad.Left()) && Values[row] > 0) Values[row]--;
            if (Repeats(Gamepad.Right()) && Values[row] < 99) Values[row]++;

            if (Gamepad.IsHeld(Button.A)) charge = Gamepad.ButtonA();
            if (Gamepad.IsReleased(Button.A)) shot = charge;      // the counter is -1 by now

            Video.ClearScreen(Color.RGB(20, 22, 30));
            for (int i = 0; i < Items.Length; i++)
            {
                if (i == row) Video.FillRect(190, 58 + 32 * i, 260, 24, Color.RGB(70, 90, 160));
                Video.Print(200, 60 + 32 * i, Items[i]);
                Video.Print(420, 60 + 32 * i, $"{Values[i],2}");
            }
            Video.Print(200, 250, "Hold A, then let go");
            if (Gamepad.IsHeld(Button.A)) Video.FillRect(200, 280, charge * 2, 12, Color.Yellow);
            if (shot > 0) Video.Print(200, 310, $"Last shot: {shot} frames");
            Time.EndFrame();
        }
    }
}
