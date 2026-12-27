**English** | [Español](11-sound.es.md) | [Français](11-sound.fr.md)

# 11. Sound

The console's sound chip plays recorded sounds from the cartridge, on 16 channels at once. Music and effects are usually WAV files. The other way is music written as notes and played by V32SYNTH, which takes a small part of the cartridge space. This chapter shows both, with the examples in [examples/ch11-sound/](examples/ch11-sound/).

![A line of controls, the music volume, and sixteen boxes numbered 0 to 15, with boxes 14 and 15 lit](images/ch11-sound.png)

## Contents

- [Sound files](#sound-files)
- [Playing a sound](#playing-a-sound)
- [Channels](#channels)
- [Music](#music)
- [Pause, volume and fading](#pause-volume-and-fading)
- [Volume and speed stay on a channel](#volume-and-speed-stay-on-a-channel)
- [Music as notes: tone and Synth](#music-as-notes-tone-and-synth)
- [Checking sound without listening](#checking-sound-without-listening)

## Sound files

```csharp
#sound Theme "assets/theme.wav"
#sound Shoot "assets/shoot.wav"
#sound Boom "assets/boom.wav"
```

`#sound Name "file.wav"` puts a sound in the cartridge, and `Name` is its number, an `int`: 0, 1, 2 in the order of the lines. The WAV must be 16-bit at 44100 samples a second, mono or stereo; the build converts it with `wav2vircon`. The console stores every sound as 16-bit stereo, 176,400 bytes a second, so keep recordings short.

## Playing a sound

The calls are in the `Audio` class:

| Call | Does |
|---|---|
| `PlaySound(sound)` | plays on the first stopped channel and returns its number, or -1 if all are busy |
| `PlaySoundInChannel(sound, channel)` | plays on that channel, from the start of the sound |
| `StopChannel(channel)`, `StopAll()` | stops one channel, or all |
| `PauseChannel(channel)`, `ResumeChannel(channel)` | holds a channel where it is, and goes on |
| `IsPlaying(channel)` | true while the channel plays |
| `SelectChannel(channel)` | chooses the channel for the next two calls |
| `SetChannelVolume(v)` | 0 silent, 1 as recorded, 2 twice as loud |
| `SetChannelSpeed(s)` | 2 is twice as fast and an octave higher, 0.5 an octave lower |
| `SetGlobalVolume(v)` | the volume of everything |
| `SelectSound(sound)`, `SetSoundLoop(true)` | make a sound loop |

Each returns at once: the sound plays while the game goes on.

## Channels

A channel plays one sound at a time. Which one to use depends on the sound:

- **Any free channel** (`PlaySound`) for short effects that may overlap, such as shots: two in quick succession play on two channels, both to the end.
- **A channel of its own** (`PlaySoundInChannel`) for an effect that should restart rather than pile up, and for music, which nothing else may interrupt.

[sound.cs](examples/ch11-sound/sound.cs) does both, and changes the speed of each shot a little so that twenty of them do not sound like one repeated:

```csharp
// any free channel, a little faster or slower every time
static void Effect(int sound)
{
    int channel = Audio.PlaySound(sound);
    if (channel < 0) return;                        // all 16 are busy
    Audio.SelectChannel(channel);
    Audio.SetChannelVolume(0.5f);
    Audio.SetChannelSpeed(0.9f + 0.2f * Rng.NextSingle());
}
```

```csharp
if (Gamepad.IsPressed(Button.A)) Effect(Shoot);
if (Gamepad.IsPressed(Button.B))                // its own channel: it restarts
    Audio.PlaySoundInChannel(Boom, BoomChannel);
```

## Music

Music is a sound that loops, on a channel kept for it. Looping is a property of the **sound**, which a channel takes when it starts, so set it before playing:

```csharp
static void StartMusic()
{
    Audio.SelectSound(Theme);
    Audio.SetSoundLoop(true);                       // before the sound starts
    Audio.PlaySoundInChannel(Theme, MusicChannel);
    s_paused = s_fading = false;
    if (s_volume < 0.1f) s_volume = 0.6f;
    SetMusicVolume();
}
```

`PlaySound` takes the first stopped channel counting from 0, so music on channel 15 stays out of its way. A loop starts again from the first sample: cut a music file so that its end flows into its start.

## Pause, volume and fading

A pause screen pauses the music instead of stopping it, so that it goes on from the same note. The program remembers which it is, since `IsPlaying` is false for a paused channel:

```csharp
if (Gamepad.IsPressed(Button.X))
{
    s_paused = !s_paused;
    if (s_paused) Audio.PauseChannel(MusicChannel);
    else Audio.ResumeChannel(MusicChannel);
}
```

Volume is set on the selected channel:

```csharp
static void SetMusicVolume()
{
    Audio.SelectChannel(MusicChannel);
    Audio.SetChannelVolume(s_volume);
}
```

A fade out lowers it a little every frame and stops the channel at the end:

```csharp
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
```

## Volume and speed stay on a channel

A channel keeps its volume and speed when its sound ends and when the next one starts. After an effect played at half speed for a low thud, the next sound that lands on that channel is at half speed too. With `PlaySound`, which picks the channel for you, set both every time, as `Effect` does; or give each special effect its own channel.

Keep effects below 1 so that several at once do not distort, and the music lower still.

## Music as notes: tone and Synth

**V32SYNTH** is a small synthesizer that the v32 tools share. You write the music in a text file, a `.tone` file, and name it in the program:

```csharp
#tone Music "tune.tone"
```

v32csharp turns the file into a table of notes in the cartridge and one short looped sound per waveform (it writes them as `v32synth_<wave>.wav` beside the `.tone` file and adds them to the cartridge itself; no Makefile is needed). Every instrument, song and effect in the file becomes a member of `Music`. This is part of [tune.tone](examples/ch11-sound/tune.tone):

```text
tempo 140

instrument lead  wave=pulse25  vol=0.40 adsr=1,8,0.6,8 vibrato=0.15,6,14
instrument bass  wave=nestri   vol=0.60 adsr=0,4,0.8,3
instrument kick  wave=sine     vol=0.70 adsr=0,10,0,0 slide=-1.6 pitch=c3

song theme loop
1: @lead o5 l8 e g >c4< b g e d | c d e g a4 g e | f a >c4< a f e d | d e f g b4 a g
3: @bass o2 l8 [[c c >c< c]2 [a a >a< a]2 [f f >f< f]2 [g g >g< g]2]2
4: @kick l4 [c r c r]8
end

sfx coin
1: @chime o6 l32 b >e8
end
```

An **instrument** is a waveform, a volume and an envelope (`adsr`: attack, decay, sustain level, release). A **song** has up to eight channel lines played together: `c d e f g a b` are notes, a number after one is its length (`8` an eighth), `o5` sets the octave, `>` and `<` go one up and down, `[ ... ]2` repeats. An **sfx** is a short song that plays over the music.

[synth.cs](examples/ch11-sound/synth.cs) drives it with the `Synth` class:

```csharp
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
```

| Call | Does |
|---|---|
| `Play(song)`, `StopMusic()`, `IsMusicPlaying()` | the music; a `loop` song repeats until stopped |
| `Sfx(effect)` | an effect over the music; several can overlap |
| `Stop(cue)`, `IsPlaying(cue)` | one song or effect |
| `Note(voice, instrument, note, frames, volume)` | one note on voice 1 to 12; `note` is a MIDI number (60 is middle C), volume 0 to 15 |
| `Volume(level)`, `VolumeMusic(level)`, `VolumeSfx(level)` | all, the music voices (1 to 8), the effect voices (9 to 12); 0 to 15 |
| `VolumeVoice(voice, level)` | one voice; 0 mutes it while its part goes on |

The synth advances one frame at each `Time.EndFrame()` (or `Time.Wait`), so a loop that does not call it holds the music still.

It uses **channels 4 to 15**. Play your own WAV files on channels 0 to 3, so that the synth's notes and your sounds do not cut each other: `PlaySound` takes the first stopped channel, which is one of those as long as no more than four of your sounds overlap.

In the cartridge the example's song is a few thousand bytes of notes and six tiny waveforms, and the whole cartridge is about 75 KB. The same 13.7 seconds recorded as a WAV would be 2.4 MB. The price is a little CPU time in each frame, and the sound of square waves, triangles and noise. A recording can sound like anything.

## Checking sound without listening

`v32sim --audio=FILE` writes everything the program plays to a WAV file, so a scripted run can be checked in a sound editor or by a script:

```sh
v32sim -r -q --fast --max-frames=900 \
    --input='A@120-121,A@125-126,B@200-201,X@300-301,X@420-421,L@480-481,L@490-491,L@500-501,Y@600-601,START@800-801' \
    --audio=sound.wav bin/sound.v32
```

In that run the music starts at once, the two shots and the boom add to it, it is silent while paused from frame 300 to 420, its level halves after three presses of L, it fades to nothing by about half a second after Y, and START brings it back.

---

← [10. Input](10-input.md) · [Index](README.md) · [12. Tutorial: Pong](12-tutorial-pong.md) →
