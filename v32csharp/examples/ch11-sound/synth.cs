// synth.cs: music and effects written as notes, played by V32SYNTH (chapter 11)
//   v32csharp synth.cs -o obj/synth.vbin --rom-xml=obj/synth.xml && ./Make.sh
#title "Synth"
#tone Music "tune.tone"
using Vircon32;

static class Program
{
    static int s_volume = 15, s_note = 60;
    static bool s_leadMuted;

    static void Update()
    {
        if (Gamepad.IsPressed(Button.Start))
        {
            if (Synth.IsMusicPlaying()) Synth.StopMusic();
            else Synth.Play(Music.theme);
        }
        if (Gamepad.IsPressed(Button.A)) Synth.Sfx(Music.coin);
        if (Gamepad.IsPressed(Button.B)) Synth.Sfx(Music.jump);
        if (Gamepad.IsPressed(Button.X))
        {
            s_leadMuted = !s_leadMuted;
            Synth.VolumeVoice(1, s_leadMuted ? 0 : 15);     // voice 1 is the tune
        }
        if (Gamepad.IsPressed(Button.Y))                    // one note from the program
        {
            Synth.Note(8, Music.chime, s_note, 20, 12);
            s_note = s_note < 72 ? s_note + 2 : 60;
        }
        if (Gamepad.IsPressed(Button.L) && s_volume > 0) Synth.VolumeMusic(--s_volume);
        if (Gamepad.IsPressed(Button.R) && s_volume < 15) Synth.VolumeMusic(++s_volume);
    }

    static void Main()
    {
        Synth.Play(Music.theme);
        while (true)
        {
            Update();

            Video.ClearScreen(Color.RGB(20, 22, 30));
            Video.Print(20, 20, "START music  A coin  B jump  X mute  Y note  L/R volume");
            Video.Print(20, 60, $"music: {(Synth.IsMusicPlaying() ? "playing" : "stopped")}");
            Video.Print(20, 90, $"music volume: {s_volume}");
            Video.Print(20, 120, $"tune voice: {(s_leadMuted ? "muted" : "on")}");
            Video.Print(20, 150, $"coin effect: {(Synth.IsPlaying(Music.coin) ? "playing" : "-")}");
            for (int channel = 0; channel < 16; channel++)
            {
                int x = 20 + channel * 38;
                Video.FillRect(x, 220, 32, 40,
                    Audio.IsPlaying(channel) ? Color.RGB(80, 200, 120) : Color.RGB(50, 55, 70));
                Video.Print(x + 6, 270, $"{channel,2}");
            }
            Time.EndFrame();                                // the synth moves on one frame here
        }
    }
}
