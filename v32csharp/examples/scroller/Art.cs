// Art.cs: the regions of the two textures, and what the whole game uses to draw and to make noise.
using Vircon32;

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

// Text in the BIOS font (10 x 20 per character), in a color and a whole-number size.
static class Text
{
    public static void Draw(int x, int y, string text, int color, int scale)
    {
        Video.SelectTexture(Video.BiosTexture);
        Video.SetMultiplyColor(color);
        Video.SetDrawingScale(scale, scale);
        foreach (char c in text)
        {
            Video.SelectRegion(c);      // the BIOS font's region numbers are the character codes
            Video.DrawRegionZoomedAt(x, y);
            x += 10 * scale;
        }
        Video.SetMultiplyColor(Color.White);
    }

    public static void Centered(int y, string text, int color, int scale) =>
        Draw((Video.ScreenWidth - text.Length * 10 * scale) / 2, y, text, color, scale);
}

// Which picture of a looping animation is showing. A struct: each owner holds its own copy.
struct Animation
{
    private readonly int first, count, ticks;
    private int time;

    public Animation(int first, int count, int ticks)
    {
        this.first = first;
        this.count = count;
        this.ticks = ticks;
        time = 0;
    }

    public void Restart() => time = 0;

    public void Update()
    {
        time++;
        if (time >= count * ticks) time = 0;
    }

    public int Region => first + time / ticks;
}

// The sounds. The music keeps channel 0 to itself; an effect takes whichever channel is free.
static class Sfx
{
    private const int MusicChannel = 0;

    public static void Shoot() => Play(ShootFx, 0.35f);
    public static void Boom() => Play(BoomFx, 0.6f);
    public static void Hurt() => Play(HurtFx, 0.8f);
    public static void Clear() => Play(ClearFx, 0.7f);

    private static void Play(int sound, float volume)
    {
        int channel = Audio.PlaySound(sound);
        if (channel < 0) return;                    // all channels busy: the effect is dropped
        Audio.SelectChannel(channel);
        Audio.SetChannelVolume(volume);
    }

    public static void StartMusic()
    {
        Audio.StopChannel(MusicChannel);            // from the beginning, every time
        Audio.SelectSound(Theme);
        Audio.SetSoundLoop(true);
        Audio.PlaySoundInChannel(Theme, MusicChannel);
        Audio.SelectChannel(MusicChannel);
        Audio.SetChannelVolume(0.7f);
    }

    public static void PauseMusic() => Audio.PauseChannel(MusicChannel);
    public static void ResumeMusic() => Audio.ResumeChannel(MusicChannel);
    public static void StopMusic() => Audio.StopChannel(MusicChannel);
}
