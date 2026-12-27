// sound.cs: a looping theme with pause and volume, and effects on the channels (chapter 11)
//   v32csharp sound.cs -o obj/sound.vbin --rom-xml=obj/sound.xml && ./Make.sh
#title "Sound"
#sound Theme "assets/theme.wav"
#sound Shoot "assets/shoot.wav"
#sound Boom "assets/boom.wav"
using System;
using Vircon32;

static class Program
{
    const int MusicChannel = 15, BoomChannel = 14;

    static readonly Random Rng = new Random();
    static float s_volume = 0.6f;
    static bool s_paused, s_fading;

    static void StartMusic()
    {
        Audio.SelectSound(Theme);
        Audio.SetSoundLoop(true);                       // before the sound starts
        Audio.PlaySoundInChannel(Theme, MusicChannel);
        s_paused = s_fading = false;
        if (s_volume < 0.1f) s_volume = 0.6f;
        SetMusicVolume();
    }

    static void SetMusicVolume()
    {
        Audio.SelectChannel(MusicChannel);
        Audio.SetChannelVolume(s_volume);
    }

    // any free channel, a little faster or slower every time
    static void Effect(int sound)
    {
        int channel = Audio.PlaySound(sound);
        if (channel < 0) return;                        // all 16 are busy
        Audio.SelectChannel(channel);
        Audio.SetChannelVolume(0.5f);
        Audio.SetChannelSpeed(0.9f + 0.2f * Rng.NextSingle());
    }

    static void Update()
    {
        if (Gamepad.IsPressed(Button.A)) Effect(Shoot);
        if (Gamepad.IsPressed(Button.B))                // its own channel: it restarts
            Audio.PlaySoundInChannel(Boom, BoomChannel);

        if (Gamepad.IsPressed(Button.X))
        {
            s_paused = !s_paused;
            if (s_paused) Audio.PauseChannel(MusicChannel);
            else Audio.ResumeChannel(MusicChannel);
        }
        if (Gamepad.IsPressed(Button.L)) { s_volume = Math.Max(0, s_volume - 0.1f); SetMusicVolume(); }
        if (Gamepad.IsPressed(Button.R)) { s_volume = Math.Min(2, s_volume + 0.1f); SetMusicVolume(); }
        if (Gamepad.IsPressed(Button.Y)) s_fading = true;
        if (Gamepad.IsPressed(Button.Start)) StartMusic();

        if (s_fading)
        {
            s_volume -= 0.01f;                          // one step a frame
            if (s_volume <= 0)
            {
                s_volume = 0;
                s_fading = false;
                Audio.StopChannel(MusicChannel);
            }
            SetMusicVolume();
        }
    }

    static void Draw()
    {
        Video.ClearScreen(Color.RGB(20, 22, 30));
        Video.Print(20, 20, "A shoot  B boom  X pause  Y fade  L/R volume  START again");
        Video.Print(20, 60, $"music volume {s_volume:F1}{(s_paused ? "   paused" : "")}");
        for (int channel = 0; channel < 16; channel++)
        {
            int x = 20 + channel * 38;
            Video.FillRect(x, 120, 32, 40,
                Audio.IsPlaying(channel) ? Color.RGB(80, 200, 120) : Color.RGB(50, 55, 70));
            Video.Print(x + 6, 170, $"{channel,2}");
        }
    }

    static void Main()
    {
        StartMusic();
        while (true)
        {
            Update();
            Draw();
            Time.EndFrame();
        }
    }
}
