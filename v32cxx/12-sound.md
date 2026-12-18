**English** | [Español](12-sound.es.md) | [Français](12-sound.fr.md)

# 12. Sound

The Vircon32 sound chip (the SPU) has a simple model: **sounds** are data in the cartridge, **channels** play them,
and there are 16 channels. Everything a game does with sound is choosing a channel, giving it a sound, a volume and a
speed, and telling it to play. This chapter explains that model, then builds the library's **`Sound`** (an effect on a shared
pool of channels) and **`Music`** (a looping track on a channel of its own), and measures what a play really does on the chip.

You need [chapter 9](09-game-loop-and-scenes.md) (scenes) and [chapter 11](11-input.md) (the buttons that trigger the sounds). The
SPU in full is in [v32as chapter 10](../v32as/10-sound.md) and the [assembly reference](../asmref.md#spu). The programs are in
[`examples/ch12-sound/`](examples/ch12-sound/), with the four sounds made by `make_assets.py`. Build each with
`v32c++ -o obj/NAME.c NAME.cpp && ./Make.sh`.

## Contents

- [The SPU model](#the-spu-model)
- [A sound class](#a-sound-class)
- [Music and looping](#music-and-looping)
- [Music as notes: V32SYNTH](#music-as-notes-v32synth)
- [Putting it together](#putting-it-together)

## The SPU model

Three ideas.

**Sounds** are assets. You name a WAV file with a `#sound` hint (`#sound Blip "assets/blip.wav"`) and the build
script runs the official `wav2vircon`, which accepts **16-bit PCM, 44,100 Hz**, mono or stereo (a sound in another format goes to the community converter [MEDIAtoVIRCON](04-the-build-pipeline.md#other-media-formats-mediatovircon)). As with textures, the name becomes a
`#define` with the sound's number (0, 1, 2... in order). A cartridge holds up to 1,024 sounds; sound -1 is the BIOS's.

**Channels** play sounds. There are 16 (numbered 0 to 15); each is *stopped*, *playing* or *paused*, and has an assigned sound, a
**volume** (0 to 8, default 0.5), a **speed** (1.0 = normal pitch; 2.0 plays an octave higher and twice as fast; the speed changes the
duration too, since it is playback of the same samples), a position in samples and a loop flag. Playing a sound is:
assign it to a channel (**only possible while the channel is stopped**), set volume and speed, play. The final loudness is the channel's volume times the
global volume (0 to 2).

**Looping** is a property of the *sound*, copied to the channel when it starts to play: a sound has a loop flag and two **loop
points** (sample positions, inclusive). A loop shorter than the sound lets you play an intro once and then repeat a body.

Two more facts shape the code:

* Commands are not heard at once. The SPU produces a frame's audio at the **start** of the frame, from the state you left it
  in, so a sound you start in frame N is heard from frame N+1. At 735 samples per frame this is invisible.
* Many SDK functions work on **"the selected channel"** (`set_channel_volume`, `set_channel_speed`, ...) and some of the
  others select a channel as a side effect (`get_channel_state(c)`, `play_channel(c)`). The selection is global state, so a
  library should never depend on it. The SDK-based functions in `sound.hpp` always select what they need right before using it.

### What a play really writes

`sound.cpp` plays a blip with one press of A. The SPU trace of v32sim (`--spu-trace=FILE`, then `--trace-dump=FILE`) lists every
write to the SPU ports in the frame:

The output below is the output of the whole of [`sound.cpp`](examples/ch12-sound/sound.cpp), listed here in full so that nothing in it is unseen:

<details>
<summary>The whole program: <code>sound.cpp</code></summary>

```cpp
// sound.cpp: Sound effects on the shared channel pool.  A: blip, B: coin at a random pitch,
// X: a long sweep (it keeps its channel busy), Y: fifteen blips at once.  The sixteen channels
// are drawn as squares: grey stopped, green playing, yellow paused.

#title "Ch 12: sound effects"
#version 1.0
#sound Blip "assets/blip.wav"
#sound Coin "assets/coin.wav"
#sound Long "assets/long.wav"

#include "../lib/gamelib.hpp"

Sound blip(Blip, 1.0);
Sound coin(Coin, 0.8);
Sound sweep(Long, 0.7);

class SoundScene : public Scene {
public:
    Text t;
    int lastChannel;       // what the last play() returned
    int dropped;           // plays that found every channel busy

    SoundScene() : t(), lastChannel(-2), dropped(0) {}

    void note(int channel) {
        lastChannel = channel;
        if (channel < 0) dropped++;
    }

    void update() {
        Gamepad &pad = game->pad1;
        if (pad.pressed(BtnA)) note(blip.play());
        if (pad.pressed(BtnB)) note(coin.playAtSpeed(0.7 + game->random.unit() * 0.8));
        if (pad.pressed(BtnX)) note(sweep.play());
        if (pad.pressed(BtnY)) {
            for (int i = 0; i < 15; i++) note(sweep.play());
        }
    }

    void draw() {
        t.draw(20, 20, "A: BLIP   B: COIN (RANDOM PITCH)");
        t.draw(20, 44, "X: LONG SWEEP   Y: 15 SWEEPS");
        t.draw(20, 90, "CHANNELS (0 = MUSIC, 1..15 = EFFECTS)");
        for (int c = 0; c < 16; c++) {
            int state = get_channel_state(c);
            int color = color_darkgray;
            if (state == channel_playing) color = color_green;
            if (state == channel_paused)  color = color_yellow;
            fillRect(20 + c * 36, 120, 30, 30, color);
            t.number(24 + c * 36, 160, c);
        }
        t.draw(20, 220, "LAST PLAY RETURNED");  t.number(300, 220, lastChannel);
        t.draw(20, 246, "DROPPED (ALL BUSY)");  t.number(300, 246, dropped);
    }
};

void main() {
    Game game;
    game.run(new SoundScene());
}
```

</details>

```text
W 0x300 SPU_Command = 0x00000032 (50)            stop the channel (a no-op for a stopped one)
W 0x303 SPU_SelectedChannel = 0x00000001 (1)
W 0x309 SPU_ChannelAssignedSound = 0x00000000 (0)  give channel 1 sound 0
W 0x303 SPU_SelectedChannel = 0x00000001 (1)
W 0x30A SPU_ChannelVolume = 0x3F800000 (1065353216)  1.0 as a float's bits
W 0x30B SPU_ChannelSpeed = 0x3F800000 (1065353216)   1.0
W 0x302 SPU_SelectedSound = 0x00000000 (0)
W 0x305 SPU_SoundPlayWithLoop = 0x00000000 (0)       not looping
W 0x303 SPU_SelectedChannel = 0x00000001 (1)
W 0x300 SPU_Command = 0x00000030 (48)            play the selected channel
```

Nothing more: a sound effect is ten port writes. (After them the trace shows 16 `SPU_SelectedChannel` writes every frame:
that is the demo's own channel display calling `get_channel_state(c)` for each channel to color a square.)

## A sound class

Two small pieces. First, the channel allocator: the library splits the channels by role. **Channel 0 is the music**, **channels 1 to
15 are a pool shared by all effects**, and a new effect takes the first channel that is stopped:

```cpp
enum SoundLayout {
    MusicChannel = 0,
    FirstEffectChannel = 1,
    LastEffectChannel = 15
};

// The first stopped channel in first..last, or -1 when all are busy.
int findFreeChannel(int first, int last) {
    for (int c = first; c <= last; c++) {
        if (get_channel_state(c) == channel_stopped) return c;
    }
    return -1;
}

// Starts sound "id" on channel c, from the start, with the given volume, speed and looping.
// (Looping is a property of the SOUND that the channel copies when it starts to play.)
void startOnChannel(int c, int id, float volume, float speed, bool loop) {
    stop_channel(c);                 // a channel's sound can only change while it is stopped
    assign_channel_sound(c, id);
    select_channel(c);
    set_channel_volume(volume);
    set_channel_speed(speed);
    select_sound(id);
    set_sound_loop(loop);
    play_channel(c);
}
```

`startOnChannel` is the sequence from the trace: stop (so that the assignment is allowed), assign, select, volume and speed,
select the sound, set its loop flag, play. All of it is plain SDK calls; the class does not hide the SPU, it names the steps.

A **`Sound`** is then a tiny value: an id, a volume and a speed.

```cpp
class Sound {
public:
    int id;            // the number a "#sound" hint gave
    float volume;      // 0 to 8, 1.0 = as recorded
    float speed;       // 1.0 = normal pitch, 2.0 = an octave up (and twice as quick)

    Sound(int soundId = -1, float vol = 1.0) : id(soundId), volume(vol), speed(1.0) {}

    // Plays on the first free effect channel and returns it, or -1 when every channel is busy
    // (the sound is then dropped, which is what a game wants from an effect).
    int play() const { return playAtSpeed(speed); }

    // The same with another pitch for this one play (a small variation keeps repeats lively).
    int playAtSpeed(float s) const {
        int c = findFreeChannel(FirstEffectChannel, LastEffectChannel);
        if (c < 0) return -1;
        startOnChannel(c, id, volume, s, false);
        return c;
    }
};
```

`play()` returns the channel it used, or **-1 when all fifteen are busy**: the sound is *dropped*, which is what a game
wants from an effect (a missing footstep matters less than a stall). `playAtSpeed()` plays with another pitch for this one
play; a small random variation (`0.7 + random.unit() * 0.8`) stops repeated effects from sounding mechanical.
Notice that the class holds only the *description* of the sound, not a channel: a channel belongs to the sound only while it is playing.
Declare your sounds once at file scope (`Sound blip(Blip, 1.0);`) and call `blip.play()` from anywhere.

`sound.cpp` is a test bench. A plays the blip, B plays the coin at a random pitch, X plays a 1.5-second sweep (which occupies its
channel long enough to see), and Y plays fifteen sweeps at once. The sixteen squares are the channels (grey stopped, green playing):

```cpp
class SoundScene : public Scene {
public:
    Text t;
    int lastChannel;       // what the last play() returned
    int dropped;           // plays that found every channel busy

    SoundScene() : t(), lastChannel(-2), dropped(0) {}

    void note(int channel) {
        lastChannel = channel;
        if (channel < 0) dropped++;
    }

    void update() {
        Gamepad &pad = game->pad1;
        if (pad.pressed(BtnA)) note(blip.play());
        if (pad.pressed(BtnB)) note(coin.playAtSpeed(0.7 + game->random.unit() * 0.8));
        if (pad.pressed(BtnX)) note(sweep.play());
        if (pad.pressed(BtnY)) {
            for (int i = 0; i < 15; i++) note(sweep.play());
        }
    }

    void draw() {
        t.draw(20, 20, "A: BLIP   B: COIN (RANDOM PITCH)");
        t.draw(20, 44, "X: LONG SWEEP   Y: 15 SWEEPS");
        t.draw(20, 90, "CHANNELS (0 = MUSIC, 1..15 = EFFECTS)");
        for (int c = 0; c < 16; c++) {
            int state = get_channel_state(c);
            int color = color_darkgray;
            if (state == channel_playing) color = color_green;
            if (state == channel_paused)  color = color_yellow;
            fillRect(20 + c * 36, 120, 30, 30, color);
            t.number(24 + c * 36, 160, c);
        }
        t.draw(20, 220, "LAST PLAY RETURNED");  t.number(300, 220, lastChannel);
        t.draw(20, 246, "DROPPED (ALL BUSY)");  t.number(300, 246, dropped);
    }
};
```

![after Y: all fifteen effect channels play; the next X found none free and was dropped](images/ch12-sound.png)

In the picture the 15 sweeps fill channels 1 to 15 (channel 0, the music's, stays grey); a later X press returned -1 and was counted as
dropped. Fifteen sounds at once is rare in a real game; it is useful to know what happens at the limit, and that the answer is
"quietly nothing".

> [!TIP]
> Give each *kind* of sound a priority in your own head. If dropping a sound would matter (a game-over jingle), play it on a
> channel you reserved for it (`startOnChannel(14, ...)`) instead of the pool, or `stop_channel` the least important one first.

## Music and looping

`Music` is a looping sound on channel 0. Because the SPU copies the loop flag from the sound at the start of a play, the class sets it
every time:

```cpp
class Music {
public:
    int id;
    int channel;
    float volume;

    Music(int soundId = -1, float vol = 1.0) : id(soundId), channel(MusicChannel), volume(vol) {}

    // Loop between two sample positions (44100 samples = one second) instead of the whole sound.
    void setLoopPoints(int startSample, int endSample) {
        select_sound(id);
        set_sound_loop_start(startSample);
        set_sound_loop_end(endSample);
    }

    // Starts (or restarts) the track from the beginning, looping.
    void play() { startOnChannel(channel, id, volume, 1.0, true); }

    void pause()  { pause_channel(channel); }
    void resume() { if (get_channel_state(channel) == channel_paused) play_channel(channel); }
    void stop()   { stop_channel(channel); }
    bool playing() { return get_channel_state(channel) == channel_playing; }

    void setVolume(float v) {
        volume = v;
        select_channel(channel);
        set_channel_volume(v);
    }
};
```

`pause()` and `stop()` are different: a paused channel keeps its position and `resume()` continues (playing a *paused* channel resumes
it), a stopped channel returns to position 0. `setLoopPoints(start, end)` chooses the part that repeats, in samples (44,100 per second).
`theme.wav` is three seconds: a 0.5-second intro (22,050 samples) and a 2.5-second body. With loop points 22,050 and 132,299 the
intro is heard once and the body repeats forever.

```cpp
enum ThemeFacts { ThemeLength = 132300, LoopStart = 22050, LoopEnd = 132299 };

Music theme(Theme, 0.7);
```

`music.cpp` shows the channel position as a bar with a marker at the loop start:

```cpp
    void draw() {
        t.draw(20, 20, "A: PLAY  B: PAUSE/RESUME  X: STOP");
        t.draw(20, 44, "UP/DOWN: VOLUME  Y: LOOP EVERYTHING");

        int state = get_channel_state(MusicChannel);
        t.draw(20, 100, "STATE");
        if (state == channel_playing) t.draw(100, 100, "PLAYING");
        else if (state == channel_paused) t.draw(100, 100, "PAUSED");
        else t.draw(100, 100, "STOPPED");

        int position = get_channel_position(MusicChannel);
        t.draw(20, 130, "POSITION");  t.number(130, 130, position);
        t.draw(20, 156, "VOLUME x100");  t.number(170, 156, volume * 100.0);

        // the bar: 600 pixels for the whole sound; a marker where the loop starts
        fillRect(20, 220, 600, 20, color_darkgray);
        fillRect(20, 220, position * 600.0 / ThemeLength, 20, color_green);
        fillRect(20 + LoopStart * 600.0 / ThemeLength, 210, 2, 40, color_yellow);
        t.draw(20, 260, "YELLOW: LOOP START (22050)");
    }
};
```

The output below is the output of the whole of [`music.cpp`](examples/ch12-sound/music.cpp), listed here in full so that nothing in it is unseen:

<details>
<summary>The whole program: <code>music.cpp</code></summary>

```cpp
// music.cpp: looping music with loop points.  The track has a 0.5 s intro and a 2.5 s body: it
// plays the intro once, then loops the body.  The bar shows the channel's position; the marker
// is the loop start.  A: play from the start, B: pause / resume, X: stop,
// Up / Down: volume.  Y: loop the WHOLE sound instead (intro included).

#title "Ch 12: music"
#version 1.0
#sound Theme "assets/theme.wav"

#include "../lib/gamelib.hpp"

enum ThemeFacts { ThemeLength = 132300, LoopStart = 22050, LoopEnd = 132299 };

Music theme(Theme, 0.7);

class MusicScene : public Scene {
public:
    Text t;
    float volume;

    MusicScene() : t(), volume(0.7) {}

    void enter() { theme.setLoopPoints(LoopStart, LoopEnd); }

    void update() {
        Gamepad &pad = game->pad1;
        if (pad.pressed(BtnA)) theme.play();
        if (pad.pressed(BtnB)) {
            if (theme.playing()) theme.pause(); else theme.resume();
        }
        if (pad.pressed(BtnX)) theme.stop();
        if (pad.pressed(BtnY)) {
            theme.setLoopPoints(0, ThemeLength - 1);
            theme.play();
        }
        if (pad.repeated(BtnUp, 15, 4) && volume < 1.5)   { volume += 0.1; theme.setVolume(volume); }
        if (pad.repeated(BtnDown, 15, 4) && volume > 0.1) { volume -= 0.1; theme.setVolume(volume); }
    }

    void draw() {
        t.draw(20, 20, "A: PLAY  B: PAUSE/RESUME  X: STOP");
        t.draw(20, 44, "UP/DOWN: VOLUME  Y: LOOP EVERYTHING");

        int state = get_channel_state(MusicChannel);
        t.draw(20, 100, "STATE");
        if (state == channel_playing) t.draw(100, 100, "PLAYING");
        else if (state == channel_paused) t.draw(100, 100, "PAUSED");
        else t.draw(100, 100, "STOPPED");

        int position = get_channel_position(MusicChannel);
        t.draw(20, 130, "POSITION");  t.number(130, 130, position);
        t.draw(20, 156, "VOLUME x100");  t.number(170, 156, volume * 100.0);

        // the bar: 600 pixels for the whole sound; a marker where the loop starts
        fillRect(20, 220, 600, 20, color_darkgray);
        fillRect(20, 220, position * 600.0 / ThemeLength, 20, color_green);
        fillRect(20 + LoopStart * 600.0 / ThemeLength, 210, 2, 40, color_yellow);
        t.draw(20, 260, "YELLOW: LOOP START (22050)");
    }
};

void main() {
    Game game;
    game.run(new MusicScene());
}
```

</details>

![the position 36,750 samples in (past the intro) and 44,101 after the loop wrapped](images/ch12-music.png)

Left: 50 frames after A (50 x 735 = 36,750 samples) the position is inside the body. Right: the run continues past 132,300 samples, the position
has wrapped to the loop start and the bar is at 44,101: **the position never goes back to 0**, the intro is not heard again. Pressing Y sets
loop points to the whole sound, and then it does.

A few practical notes:

* **Where the loop points go.** Choose them where the waveform is quiet, or at a musical bar line, or you will hear a click. The test files here fade each note
  to silence so any note boundary works.
* **Volume.** `Music::setVolume` changes the channel's volume immediately (the demo's Up/Down show it: x100 70, 80...). Keep music below the effects:
  0.5 to 0.7 for the theme and 1.0 for the effects leaves the effects on top.
* **Scenes own the music.** A scene starts its track in `enter()` and stops it in `leave()` ([chapter 9](09-game-loop-and-scenes.md#scenes)): the library
  demo does this, and the music stops by itself when the game goes back to the title.
* **The global volume** (`set_global_volume`, 0 to 2) is the master control; v32cxx's `<v32/audio.hpp>` has typed wrappers (`v32::set_master_volume`,
  `v32::Channel`) for those who prefer them.

## Music as notes: V32SYNTH

A recording costs 176,400 bytes a second of cartridge, whatever it holds. Most game music is a few instruments playing
notes, and a note is a pitch, a length and an instrument. **V32SYNTH**, a small tone synth shared by every language of the
v32 tools, keeps music that way: a `.tone` text file holds instruments and songs in MML (the note language of old
computers), v32c++ turns it into a table of notes in ROM plus one short looped sound per waveform, and a player called
once a frame starts those sounds and bends their volume and speed on SPU channels 4 to 15. The SPU still does the
mixing; the synth only does what `startOnChannel` does, sixty times a second.

[`examples/ch12-sound/synth/`](examples/ch12-sound/synth/) plays one tune two ways, as V32SYNTH notes and as a
recording made from the same file; A switches between them, so you can hear that they match and compare the costs.

### The .tone file

`tune.tone` (shortened) has instruments, one looping song and two effects:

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

An instrument is a waveform (`sine`, `triangle`, `nestri`, `saw`, `square`, `pulse25`, `pulse12`, `noise`, `pnoise`),
a volume and an envelope (`adsr=1,8,0.6,8`: rise in 1 frame, fall in 8 to 60%, hold, fade in 8 after the note), with
`vibrato`, `slide` and a fixed `pitch` for drums. In a channel line, `c d e f g a b` are notes, `8` an eighth, `>` `<` an
octave up and down, `l8` the default length and `[ ... ]2` a repeat. The full format is in `docs/SYNTH.md` of the v32c++
project.

### #tone and the synth calls

```cpp
#tone tunes "tune.tone"

class SynthScene : public Scene {
    void enter()  { synth_play(tunes_theme); }          // the song, on the music voices
    void update() {
        Gamepad &pad = game->pad1;
        if (pad.pressed(BtnB)) synth_sfx(tunes_coin);    // an effect, over the music
        synth_update();                                  // advance every voice by one frame
    }
    // ...
};
```

The hint reads the file (an error names it and the line), writes the waveforms as `v32synth_<wave>.wav` beside it and
adds a `#sound` for each, puts the notes in a ROM table, brings in the player (`v32/synth.hpp`) and defines a name for
every song, effect and instrument: `tunes_theme`, `tunes_coin`, `tunes_lead`. The calls are plain C functions, outside
`namespace v32`: `synth_play`, `synth_sfx`, `synth_stop(cue)`, `synth_stop_music()`, `synth_playing(cue)`,
`synth_volume(0..15)`, `synth_note(voice, inst, note, frames, volume)`, and `synth_update()`, which must run once a frame
(the scene's `update()` is a good place); without it nothing moves after the first notes.

The synth owns **channels 4 to 15**. `Music` stays on channel 0. The library's `Sound` takes the first free channel of
1 to 15, so it uses 1 to 3 first, but when those are busy it takes an idle synth channel, and the synth's next note
there cuts the effect. In a game that uses both, play `Sound` effects through the synth or keep them to three at once.

### The same tune, recorded

`MEDIAtoVIRCON`, which converts images and WAVs for the cartridge, also plays `.tone` files, and its output is the
synth's own audio, sample for sample:

```sh
$ MEDIAtoVIRCON -o obj/tune.wav tune.tone          # the first song, one pass: 13.72 s
$ MEDIAtoVIRCON -o tune.vsnd tune.tone             # or straight to VSND
$ MEDIAtoVIRCON --song theme --loops 2 -o long.wav tune.tone
```

`synth.cpp` loads it with `#sound Tune "obj/tune.wav"` and plays it with `Music recording(Tune, 1.0)`: the whole sound
loops, and one pass of a looping song joins its own start cleanly. The folder's `Makefile` makes `obj/tune.wav`, then
runs `v32c++` and `./Make.sh` (`make`; without `MEDIAtoVIRCON`, `make MEDIA_WAV='v32tone render tune.tone theme
obj/tune.wav'`).

### What each costs

Measured with this example (CPU in `v32sim --frame-stats`, against the same program with the synth idle):

| | V32SYNTH | recorded |
|---|---|---|
| the song | 3,000 bytes of notes | 2,419,632 bytes (13.72 s) |
| the waveforms | 21,600 bytes (16,400 of it `noise`) | none |
| the cartridge, with one or the other | about 40 KB | about 2.43 MB |
| CPU a frame | about 1,400 cycles (0.6% of 250,000) | none: the SPU plays it |
| change tempo, instruments | edit the `.tone` | record it again |
| what it can sound like | chiptune: nine waveforms | anything |

The synth tune is about **60 times smaller**, and a longer song adds only its notes. Its price is a little CPU and the
sound itself: square waves and noise, not an orchestra. A game can have both, recordings for a voice or a jingle on
channels 0 to 3 and the synth for the rest.

### MIDI

```sh
$ MEDIAtoVIRCON song.mid                           # song.tone (song "main"), next to song.mid
$ MEDIAtoVIRCON --grid 32 --voices 6 song.mid      # finer grid, at most 6 channels
```

A Standard MIDI File becomes a `.tone` you can edit: notes rounded to the grid, chords spread over channels, a starting
instrument from each note's General MIDI program (the drum channel becomes kick, snare, hat and tom).

## Putting it together

| | Class | Channel(s) | Typical use |
|---|---|---|---|
| Effect | `Sound` | first free of 1..15 | `blip.play()` |
| Pitch-varied effect | `Sound` | first free of 1..15 | `coin.playAtSpeed(0.7 + random.unit() * 0.8)` |
| Music | `Music` | 0 | `theme.play()` in `enter()`, `theme.stop()` in `leave()` |
| Reserved effect | `startOnChannel` | your choice | a jingle that must never be dropped |
| Music as notes | V32SYNTH (`#tone`) | 4..15 | `synth_play(tunes_theme)`, `synth_update()` every frame |

You now have all the pieces: a loop and scenes ([chapter 9](09-game-loop-and-scenes.md)), sprites and text ([chapter 10](10-graphics.md)), input
([chapter 11](11-input.md)) and sound. The next three chapters use them to build [Pong](13-tutorial-pong.md), [Snake](14-tutorial-snake.md) and [a scroller](15-tutorial-scroller.md).

---

← [11. Input](11-input.md) · [Index](README.md) · [13. Tutorial: Pong](13-tutorial-pong.md) →
