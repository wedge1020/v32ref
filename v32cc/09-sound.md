**English** | [Español](09-sound.es.md) | [Français](09-sound.fr.md)

# 9. Sound

Vircon32 has a sound chip, the **SPU**, that does one job: it mixes up to sixteen **channels**, each playing one **sound** from the cartridge, into a stereo stream at 44,100 samples per second. A program never produces samples. It chooses a sound, sets a channel's volume and speed, and says *play*; the SPU does the rest, frame after frame, with no further help. This chapter explains that model and the functions of `audio.h` that drive it, then builds on it: one-shot effects with a little pitch variation, a channel for each kind of effect so that they do not cut each other, music that loops and fades between scenes, a **sound-test cartridge**, and a small **sound manager** in C that the games later in the series use. It ends with what sound costs in ROM and the mistakes that everyone makes once.

You need [chapter 4](04-the-build-pipeline.md) (the `#sound` hint and the build) and [chapter 6](06-game-loop-and-timing.md) (the frame). The input here uses the `Pad` of [chapter 8](08-input.md). The hardware side is in the [assembly reference](../asmref.md#spu). The programs are in [`examples/ch09-sound/`](examples/ch09-sound/); build each with `v32cc NAME.c -o obj/NAME.asm --rom-xml obj/NAME.xml && ./Make.sh`. Where this chapter shows **SPU log** lines, they come from `v32orun --bios $V32_BIOS --cart bin/NAME.v32 -f 400 -s`, which prints every write a program makes to the SPU's ports ([chapter 17](17-debugging.md) covers the runners).

## Contents

- [The SPU model](#the-spu-model)
  - [Sounds, channels and the selected ones](#sounds-channels-and-the-selected-ones)
  - [What belongs to the sound and what to the channel](#what-belongs-to-the-sound-and-what-to-the-channel)
  - [Sound happens at the frame boundary](#sound-happens-at-the-frame-boundary)
- [Getting sounds into the cartridge](#getting-sounds-into-the-cartridge)
  - [The WAV files](#the-wav-files)
  - [Mono, stereo and rates](#mono-stereo-and-rates)
- [Playing a sound](#playing-a-sound)
  - [play_sound and the channel it picks](#play_sound-and-the-channel-it-picks)
  - [When there is no free channel](#when-there-is-no-free-channel)
  - [play_sound_in_channel](#play_sound_in_channel)
  - [A channel keeps what you gave it](#a-channel-keeps-what-you-gave-it)
- [Parameters](#parameters)
  - [Volume](#volume)
  - [Speed is pitch](#speed-is-pitch)
  - [Looping and loop points](#looping-and-loop-points)
  - [Position](#position)
- [Stopping, pausing and resuming](#stopping-pausing-and-resuming)
- [Asking a channel: get_channel_state](#asking-a-channel-get_channel_state)
- [A sound-test cartridge](#a-sound-test-cartridge)
- [Effects](#effects)
  - [One-shot effects](#one-shot-effects)
  - [Pitch variation](#pitch-variation)
  - [A channel for each kind of effect](#a-channel-for-each-kind-of-effect)
- [Music](#music)
  - [Looping a track](#looping-a-track)
  - [Scene changes and fades](#scene-changes-and-fades)
- [A sound manager](#a-sound-manager)
- [What sound costs: ROM](#what-sound-costs-rom)
- [Music with V32SYNTH](#music-with-v32synth)
  - [The .tone file](#the-tone-file)
  - [#tone and the player](#tone-and-the-player)
  - [The same tune, recorded](#the-same-tune-recorded)
  - [What each costs](#what-each-costs)
  - [MIDI](#midi)
- [Common mistakes](#common-mistakes)
- [Summary](#summary)

## The SPU model

```mermaid
flowchart LR
    subgraph cart [Cartridge]
        s0["sound 0"]
        s1["sound 1"]
        s2["sound 2 ..."]
    end
    bios["BIOS sound -1<br/>(the startup jingle)"]
    subgraph spu [SPU]
        c0["channel 0"]
        c1["channel 1"]
        c15["channel 15"]
    end
    cart --> spu
    bios --> spu
    c0 --> mix(("mix"))
    c1 --> mix
    c15 --> mix
    mix --> gv["x global volume"] --> out(["stereo, 44,100 Hz"])
```

### Sounds, channels and the selected ones

A **sound** is an asset in the cartridge: a run of stereo 16-bit samples at 44,100 Hz, numbered 0, 1, 2 in the order of the `#sound` hints ([chapter 4](04-the-build-pipeline.md)). A cartridge may carry up to 1024 of them. There is also one sound that is not yours: **sound -1 is the BIOS's own sound**, the jingle of the startup logo, which is what the BIOS plays on channel 0 (the first line of every SPU log below is the BIOS starting it, at frame 30).

A **channel** is a player: it is assigned a sound, has a volume and a speed, and has a state (stopped, paused, playing) and a position in its sound. There are **16** of them, numbered 0 to 15 (`sound_channels` in `audio.h`), and a sound that plays on a channel does not affect the others, so up to sixteen sounds can sound at once.

The SPU's configuration ports work on a *selected* sound or a *selected* channel, as the GPU's work on the selected texture and region. `select_sound( n )` chooses which sound the `set_sound_*` functions change; `select_channel( c )` chooses which channel the `set_channel_*` functions, and the play and stop commands, change. Nearly every function in `audio.h` selects for you; the exceptions are the setters, which use whatever is selected.

### What belongs to the sound and what to the channel

This is the part of the model that surprises people:

| Property | Belongs to | Set with | Default |
|---|---|---|---|
| loop on or off *at the start of playback* | the **sound** | `set_sound_loop` | off |
| loop start, loop end (in samples) | the **sound** | `set_sound_loop_start`, `set_sound_loop_end` | 0 and last sample |
| volume | the **channel** | `set_channel_volume` | **0.5** (range 0.0 to 8.0) |
| speed | the **channel** | `set_channel_speed` | 1.0 (range 0.0 to 128.0) |
| position | the **channel** | `set_channel_position` | 0 |
| loop on or off *now* | the **channel** | `set_channel_loop` | copied from the sound on play |
| the master volume | the **SPU** | `set_global_volume` | 1.0 (range 0.0 to 2.0) |

What you hear is `global volume x channel volume x the samples`. A new channel is at **half volume** (0.5), not full, and an effect that you set to 1.0 is twice as loud as one you left alone. Values outside a range are clamped, and nonsense (a channel number of 40) is ignored without an error, as everywhere in the SPU ([bad values](../asmref.md#spu)).

### Sound happens at the frame boundary

The SPU makes a frame's worth of audio, 735 samples, **when the frame begins**, and moves every playing channel on by that much. What the program does during a frame is heard from the next frame, as one batch, in whatever order it was issued. Two consequences: a command takes effect at most one frame (16.7 ms) late, which nobody hears, and two commands in the same frame are applied together, which is why "stop, then play" in one frame is a restart.

## Getting sounds into the cartridge

### The WAV files

The cartridge hint is `#sound NAME "path.wav"` ([chapter 4](04-the-build-pipeline.md#the-four-cartridge-hints)): it gives `NAME` the number of the sound and puts the file in the XML, and the generated build converts it with the official `wav2vircon` into a `.vsnd` (MP3, Ogg, FLAC and other formats go to the community converter [MEDIAtoVIRCON](04-the-build-pipeline.md#other-media-formats-mediatovircon)). Put the hints in one header that every program includes. [`sounds.h`](examples/ch09-sound/sounds.h):

```c
#sound SND_BEEP      "assets/beep.wav"
#sound SND_EXPLOSION "assets/explosion.wav"
#sound SND_JUMP      "assets/jump.wav"
#sound SND_MUSIC     "assets/music.wav"

#define SOUND_COUNT 4
```

The four WAV files are written by [`make_assets.py`](examples/ch09-sound/make_assets.py) (Python with `numpy` and the standard `wave` module), so you can see exactly how each is made, and change it:

```text
$ python3 make_assets.py
wrote assets/beep.wav: 6615 samples, 1 channel(s)
wrote assets/explosion.wav: 30869 samples, 1 channel(s)
wrote assets/jump.wav: 11025 samples, 1 channel(s)
wrote assets/music.wav: 158760 samples, 2 channel(s)

music.wav: intro = 17640 samples, body = 141120 samples, total = 158760
loop start = 17640, loop end = 158759 (the last sample)
```

| File | How it is made | Length |
|---|---|---|
| `beep.wav` | a 880 Hz sine with a fade-out | 0.15 s |
| `explosion.wav` | white noise through a low-pass filter whose cutoff falls, with a fast decay | 0.70 s |
| `jump.wav` | a sine sweeping from 300 to 900 Hz, with a little third harmonic | 0.25 s |
| `music.wav` | a one-beat arpeggio (the intro) then an eight-note body with bass on the left and melody on the right; every note fades to zero before the next | 3.6 s |

### Mono, stereo and rates

The series uses the official `wav2vircon` interface: `wav2vircon in.wav -o out.vsnd`, with `-r RATE` for the output rate (1000 to 100000 Hz; **the default is 44100, the console's own rate**, and `-r 0` keeps the input's rate) and `-v` for details. It reads WAV files through SDL, and the safe input is plain PCM, 16-bit.

- **Mono or stereo: it does not matter to the cartridge.** A `.vsnd` is *always* stereo 16-bit; `wav2vircon` turns a mono file into stereo by giving both ears the same signal. A mono file is half the size on disk and in the WAV, and exactly the same in the ROM. Use stereo only when the two sides differ, as the music here does.
- **Keep the source at 44,100 Hz.** The SPU takes 44,100 samples per second whatever the file was. A sound converted at another rate and kept at that rate (`-r 0`) would play at the wrong speed, so let the tool resample to 44,100 and, if you need a deeper or higher sound, change the **channel speed** instead.
- **Every sample costs 4 bytes in the cartridge**, the size of a stereo 16-bit frame. [Below](#what-sound-costs-rom) has the real sizes.

## Playing a sound

### play_sound and the channel it picks

`int play_sound( int sound_id )` is the function most programs want. It looks through the channels from 0 up for one whose state is *stopped*, assigns the sound to it, starts it, and **returns the number of the channel** it chose. [`beep.c`](examples/ch09-sound/beep.c) is the whole program:

```c
int last_channel = -2;       // -2: nothing played yet

int main( void )
{
    while( 1 )
    {
        select_gamepad( 0 );

        // a value of 1 is the first frame of a press: one beep per press, however long A is held
        if( gamepad_button_a() == 1 )
            last_channel = play_sound( SND_BEEP );

        // ... draw the count and last_channel ...
        end_frame();
    }
}
```

The log of one press of A:

```text
F30 SPU SelectedChannel = 0 (0x0)
F30 SPU ChannelAssignedSound = -1 (0xFFFFFFFF)
F30 SPU Command = 48 (0x30)
F301 SPU SelectedChannel = 0 (0x0)
F301 SPU ChannelAssignedSound = 0 (0x0)
F301 SPU Command = 48 (0x30)
```

The first three lines are the BIOS: channel 0, sound -1, command `0x30` (`SPUCommand_PlaySelectedChannel`, [commands](../asmref.md#spu-commands)). The last three are `play_sound`: it selected channel 0 (free, because the logo's sound ended long ago), assigned sound 0, and played. Those three writes are *all* that playing a sound is. The channel's volume and speed were not written, so the sound played at the defaults.

Because `play_sound` takes the first stopped channel, the number it returns depends on what else is playing. Two explosions three frames apart (each lasts 42 frames) use channels 0 and 1:

```text
F301 SPU SelectedChannel = 0 (0x0)
F301 SPU ChannelAssignedSound = 1 (0x1)
F301 SPU Command = 48 (0x30)
F304 SPU SelectedChannel = 1 (0x1)
F304 SPU ChannelAssignedSound = 1 (0x1)
F304 SPU Command = 48 (0x30)
```

(That is `channels.c`, playing the explosion twice.) The program learns which channel it got from the return value, and can keep it to stop or change that sound later.

### When there is no free channel

If all sixteen channels are busy, `play_sound` **plays nothing and returns -1**. There is no error and no sound. [`channels.c`](examples/ch09-sound/channels.c) makes it visible: tap A eighteen times, two frames apart, with the 42-frame explosion:

![The screen of channels.c: 18 presses, the last play_sound returned -1, 2 refused, all 16 channels playing](images/ch09-channels-full.png)

The first sixteen presses took channels 0 to 15, and the last two found none. A game that plays a sound it cannot afford to lose (the game-over jingle) must not leave it to chance: see [a channel for each kind of effect](#a-channel-for-each-kind-of-effect).

> [!NOTE]
> `play_sound` finds a channel by looking at the state *stopped*. A **paused** channel is not free, and a **looping** sound never stops by itself, so a looping sound started with `play_sound` holds some channel (whichever was first) until you stop it. For music, use a channel of your own.

### play_sound_in_channel

`void play_sound_in_channel( int sound_id, int channel_id )` is the same without the search: you say which channel. It selects the channel, assigns the sound, and plays. It returns nothing, and it has a catch that deserves its own warning.

> [!WARNING]
> **A channel's sound can only be changed while the channel is stopped.** If the channel is playing (or paused), the assignment is silently ignored, and the play command **restarts the old sound** from the beginning. `play_sound_in_channel( SND_JUMP, 3 )` on a channel that is playing the explosion restarts the *explosion*.

The log shows both halves of it. This program plays the explosion on channel 3 at frame 5 and the jump on the same channel at frame 10, while the explosion is still sounding. Reading the channel's state back each frame:

| frame | what the program did | state | assigned sound | position |
|---|---|---|---|---|
| 5 | `play_sound_in_channel( SND_EXPLOSION, 3 )` | stopped | -1 | 0 |
| 6 to 9 | | playing | 1 (explosion) | 735, 1470, ... |
| 10 | `play_sound_in_channel( SND_JUMP, 3 )` | playing | 1 | 3675 |
| 11 | | playing | **1, still the explosion** | **735: restarted** |

The fix is to stop the channel first (`stop_channel( c )`, then `play_sound_in_channel`), which takes effect within the frame in the order of the commands, or to give each sound its own channel. The sound manager [below](#a-sound-manager) does the first, and the table of effects the second.

### A channel keeps what you gave it

Volume, speed and the assigned sound **belong to the channel and stay** after the sound ends and after a stop. Stopping rewinds the position to 0 and nothing else. A program that set channel 3 to volume 2.0 and speed 1.5 for a jump will find the next sound on channel 3 at volume 2.0 and speed 1.5. Reading the channel back after a stop and a new play, from the same run as above:

| frame | what the program did | volume | speed | state | position |
|---|---|---|---|---|---|
| 20 | | 0.5 | 1.0 | playing | 7350 |
| 20 | `set_channel_volume( 2.0 )`, `set_channel_speed( 1.5 )` | | | | |
| 21 | | 2.0 | 1.5 | playing | 8452 (735 x 1.5 more) |
| 30 | `stop_channel( 3 )` | 2.0 | 1.5 | playing | 18375 |
| 31 | | 2.0 | 1.5 | stopped | 0 |
| 32 | `play_sound_in_channel( SND_JUMP, 3 )` | 2.0 | 1.5 | stopped | 0 |
| 33 | | 2.0 | 1.5 | **playing** | 1102 |

So set the volume and the speed **every time you play**, unless the channel has only ever had one use.

## Parameters

### Volume

`set_channel_volume( float )` sets a channel's volume, 0.0 (silent) to 8.0 (eight times the file's level, which clips for any file recorded loud). The default is 0.5. `set_global_volume( float )` scales *everything*, 0.0 to 2.0, and is for an options screen; `get_global_volume()` reads it. A channel's volume can be changed while it plays, which is how a fade works ([below](#scene-changes-and-fades)).

> [!TIP]
> Choose the levels of your effects once, in a table, with the loudest at about 1.0, and leave the global volume at 1.0. Balancing by ear, one `set_channel_volume` buried in a function at a time, is how a game ends up with a beep that is louder than its explosion.

### Speed is pitch

`set_channel_speed( float )` says how many samples of the sound the channel consumes per output sample. **1.0 is the file as recorded, 2.0 plays it twice as fast and an octave higher (and half as long), 0.5 an octave lower and twice as long.** It is a tape-speed control: pitch and length move together. The range is 0.0 to 128.0. In the [sound test](#a-sound-test-cartridge) you can hear it: set the speed with LEFT and RIGHT and press A.

The channel's position advances by `735 x speed` samples per frame; at 1.5 that is the 1102 above. `get_channel_speed( c )` reads it back.

### Looping and loop points

Looping is where the model's split between sound and channel matters. The loop is set **on the sound**, before playing:

```c
select_sound( SND_MUSIC );
set_sound_loop( true );               // play with loop...
set_sound_loop_start( 17640 );        // ...jumping back to this sample (default 0)
// set_sound_loop_end( n );           // ...from this one (default: the last sample)
play_sound_in_channel( SND_MUSIC, CH_MUSIC );
```

and `Play` **copies the sound's loop flag to the channel** (overwriting the channel's own). That is why forgetting `set_sound_loop` gives a sound that plays once, and why setting it *after* the sound has started changes nothing for this playing. The channel's own flag, `set_channel_loop( bool )`, can be changed while it plays: `set_channel_loop( false )` on a looping channel makes it play to the end and stop, a gentle way to end a loop.

Loop points are **sample numbers** counted from the start of the sound, both inclusive, with the start before the end (a loop needs `loop_end > loop_start`). The point of a start other than 0 is an intro that plays once and a body that repeats: `music.wav` has 17,640 samples (0.4 s) of arpeggio, and then its 3.2 s body. Reading the channel's position, frame by frame, as the music runs off the end of its sound:

```text
frame   232    233    234    235
pos  158025  17641  18376  19111
```

The position went from the end of the sound back to the loop start, and not to 0: the intro is not heard again. What you hear at the join is the last sample of the body followed by the first of the body, so a loop sounds clean only if the sound itself is made to join: `make_assets.py` ends every note of the body at zero, and a recording of music needs the same care at the cut.

### Position

`set_channel_position( n )` and `get_channel_position( c )` move and read where a channel is, in samples (an integer, even when the speed is fractional). Positions are for effects like "start the engine sound at the right place" or a progress bar. A stopped channel is at 0.

## Stopping, pausing and resuming

| Function | What it does |
|---|---|
| `stop_channel( c )` | the channel is stopped; position back to 0 |
| `pause_channel( c )` | the channel is paused where it is (no effect on a stopped channel) |
| `play_channel( c )` | plays the channel's assigned sound; **resumes** a paused channel; restarts a playing one |
| `stop_all_channels()` | stop every channel |
| `pause_all_channels()` | pause every channel (which is playing) |
| `resume_all_channels()` | resume every paused channel |

The real states, from the run that paused channel 5 at frame 150, resumed it at 160, and paused and resumed all channels at 170 and 175 (the music, playing the whole time):

```text
frame      150    151    160    161    170    171    175    176
state     0x42   0x41   0x41   0x42   0x42   0x41   0x41   0x42
position 108780 108780 108780 109515 116130 116130 116130 116865
```

The position stands still while paused and goes on from the same place. Pausing the game, then, is `pause_all_channels()` on the way into the pause screen and `resume_all_channels()` on the way out. A game-over or a scene change calls `stop_all_channels()` (the sound manager's `sfx_init` does it at the start).

## Asking a channel: get_channel_state

`int get_channel_state( int channel_id )` returns one of three values, defined in `audio.h`:

| Constant | Value | Meaning |
|---|---|---|
| `channel_stopped` | `0x40` | not playing: free, or its sound has ended |
| `channel_paused` | `0x41` | paused, will resume where it was |
| `channel_playing` | `0x42` | playing |

A non-looping sound that reaches its end leaves the channel *stopped* on its own, so "is my explosion still going?" is `get_channel_state( CH_WORLD ) == channel_playing`. A looping sound never does.

> [!IMPORTANT]
> `get_channel_state`, `get_channel_speed` and `get_channel_position` **select the channel they are asked about**, as a side effect (look at their source in `audio.h`). If you read the state of channel 7 and then call `set_channel_volume( 0.8 )` meaning channel 2, it is channel 7 that changes. Always `select_channel( c )` right before the setters, as `sfx.h` does, and never trust the selection to have survived a call.

## A sound-test cartridge

A sound-test is the first program to write for any game: it makes every sound audible without playing the game, with the exact volume and pitch the game will use. [`soundtest.c`](examples/ch09-sound/soundtest.c) lets you pick a sound, shape it, play it, and watch the sixteen channels:

| Control | Does |
|---|---|
| UP / DOWN | pick the sound |
| LEFT / RIGHT | speed down / up by 0.1 (with auto-repeat) |
| L / R | volume down / up by 0.1 |
| A | play it, on the first free channel, with that speed and volume |
| B | stop all channels |
| X | pause all, or resume all |
| Y | the loop flag of the picked sound on or off |
| START | back to speed 1.0 and volume 0.5 |

The pad is read once into the `Pad` of [chapter 8](08-input.md#an-input-struct-read-once-per-frame) (`pad_pressed` for the single-shot controls, `pad_repeat` for the keys you want to hold). Playing is the three steps the model asks for. It looks for a free channel itself (this is what `play_sound` does), **so that the volume and speed can be set on that channel before the sound starts**:

```c
// the first channel whose state is stopped, or -1
int free_channel( void )
{
    for( int c = 0; c < sound_channels; c++ )
        if( get_channel_state( c ) == channel_stopped )
            return c;
    return -1;
}

...
    if( pad_pressed( &pad, PAD_A ) )
    {
        int c = free_channel();
        if( c >= 0 )
        {
            // volume and speed first (they belong to the channel), then assign and play
            select_channel( c );
            set_channel_volume( volume );
            set_channel_speed( speed );
            play_sound_in_channel( picked, c );
        }
    }
```

The main loop sets up the music's loop once (`select_sound( SND_MUSIC )`, loop start at 17,640, loop on), and the screen reads everything back from the SPU: the length of the picked sound (the port `SPU_SoundLength`, which `audio.h` has no function for, so `sfx.h` has a two-line one), the speed and volume that the next A will use, and for each channel its state, its assigned sound and its position.

Here the explosion was started at speed 1.2, then the music (sound 3) and a second explosion at speed 1.0, a few frames apart:

![The sound test with the music on channel 0 and an explosion on channel 1, both playing, with their positions](images/ch09-soundtest-playing.png)

and ten frames later, after X (the same two channels, `=` for paused, positions frozen):

![The sound test with both channels paused](images/ch09-soundtest-paused.png)

The same screen shows the "stopped" state as a dot, and the channel taken by a sound that loops (the music) stays `>` until you press B.

## Effects

### One-shot effects

An effect (a jump, a coin, a shot) is a short sound that plays once when something happens. The pattern is: **detect the event, and play the sound on that frame**. The event, not the state, is the trigger: "the player *pressed* jump" (`== 1`, [chapter 8](08-input.md#held-pressed-released)) or "the ball *hit* the paddle", not "the button is down" or "the ball is touching the paddle". A sound started every frame is the most common bug in this subject: see [the mistakes](#common-mistakes) and `held.c`.

### Pitch variation

Hearing the same sample thirty times in a minute is tiring, and it is the cheapest thing to fix: **play it at a slightly different speed each time**. A spread of 5 to 15 percent is enough to make an explosion or a footstep feel alive without turning it into a different sound. The random numbers are `rand()` of [chapter 6](06-game-loop-and-timing.md#random-numbers), turned into a float from -1.0 to 1.0:

```c
// a random number from -1.0 to 1.0
float random_signed( void )
{
    return ( rand() % 2001 - 1000 ) / 1000.0;
}

    set_channel_speed( 1.0 + e->pitch_spread * random_signed() );
```

With a spread of 0.10, speeds fall between 0.90 and 1.10. Speed changes length as well as pitch, so a 10 percent speed-up shortens the sound by about 9 percent, which is harmless for an effect. (A beep that is part of a user interface should have a spread of 0: a blip that changes pitch sounds like an error.)

### A channel for each kind of effect

If every effect goes through `play_sound`, they share a pool of sixteen channels and nobody knows which one a sound gets, or whether one is left. The way to make sound **predictable** is to give each *kind* of sound a channel of its own, by a plan that you write down:

| Channel | For | Why |
|---|---|---|
| 0 | the user interface (blips) | must always be heard; never interrupted by gameplay |
| 1 | the player (jumps, shots) | one at a time: a new jump replaces the last |
| 2 | the world (explosions) | loud and long; must not cut a jump |
| 15 | the music | always the last, so that effects can grow from 0 up |

What this buys:

- **Effects of different kinds never cut each other.** An explosion on channel 2 cannot interrupt a jump on channel 1, because it is not on channel 1.
- **Effects of the same kind replace each other, which is what you want.** Two jumps in quick succession should not be two overlapping voices; a new one restarts the channel. A sound that must overlap (rapid explosions) needs two channels, which means the table gets a second channel for it and the manager alternates; this chapter's table keeps one.
- **It cannot run out.** The effects use a fixed handful of channels, so `play_sound`'s "no free channel, no sound" cannot happen to the game-over jingle, and the music never competes with them.
- **You can pause and mix by kind.** Stopping the world's sounds is one `stop_channel`.

The cost is a little planning, and that you must **stop the channel before playing a different sound on it**, as [shown above](#play_sound_in_channel). The sound manager does that for you.

## Music

### Looping a track

Music is a long sound with its loop flag on, played on a channel that nothing else uses. `music.wav` is 3.6 s and uses [loop points](#looping-and-loop-points) to skip its intro on the repeat. A real game's track is longer (30 to 90 seconds) and its length is the cost: it is the biggest thing in the cartridge ([below](#what-sound-costs-rom)).

Starting music, as the log shows (`music_start` in the manager, from `manager.c`, frame 301):

```text
F301 SPU SelectedSound = 3 (0x3)
F301 SPU SoundPlayWithLoop = 1 (0x1)
F301 SPU SoundLoopStart = 17640 (0x44E8)
F301 SPU SelectedChannel = 15 (0xF)
F301 SPU Command = 50 (0x32)
F301 SPU SelectedChannel = 15 (0xF)
F301 SPU ChannelVolume = 0
F301 SPU ChannelSpeed = 1
F301 SPU SelectedChannel = 15 (0xF)
F301 SPU ChannelAssignedSound = 3 (0x3)
F301 SPU Command = 48 (0x30)
```

In order: the **sound's** loop is configured (selected sound 3, loop on, loop start); the channel is **stopped** (command `0x32`, so that the assignment will take); its volume is set to 0 and speed to 1; the sound is assigned and played (`0x30`). The volume is 0 because the music fades in.

### Scene changes and fades

Music belongs to **scenes**, and the scene change ([chapter 6's state machine](06-game-loop-and-timing.md#a-state-machine-for-title-play-and-game-over)) is the one place that starts and stops it. A hard start or stop is a pop; a fade is a short ramp of the channel's volume, one step per frame, so it needs a little state: where the volume is, where it is going, and how fast. `music_update()` moves it along once per frame:

```c
// changes the volume to target over the given number of frames
void music_fade_to( float target, int frames )
{
    music_target = target;
    music_step = ( target - music_volume ) / frames;
}

// once per frame: moves a fade along
void music_update( void )
{
    if( music_volume == music_target )
        return;

    music_volume += music_step;

    // arrived (or passed it)
    if( ( music_step > 0.0 && music_volume >= music_target ) ||
        ( music_step < 0.0 && music_volume <= music_target ) )
    {
        music_volume = music_target;
        if( music_stop_at_zero && music_volume == 0.0 )
            music_stop();
    }

    select_channel( CH_MUSIC );
    set_channel_volume( music_volume );
}
```

`manager.c` fades the music in over 60 frames (one second) when the play scene begins, and out over 45 frames when it ends, `music_fade_out` stopping the channel when the volume reaches zero. The SPU log of the fade-in is one `ChannelVolume` write per frame:

```text
F301 SPU ChannelVolume = 0.01
F302 SPU ChannelVolume = 0.02
F303 SPU ChannelVolume = 0.03
...
F340 SPU ChannelVolume = 0.4
```

and the end of the fade-out, which reaches zero (to within the rounding of a float) and then stops the channel:

```text
F444 SPU ChannelVolume = 0.0133337
F445 SPU ChannelVolume = 3.18512e-07
F446 SPU Command = 50 (0x32)
```

> [!NOTE]
> A step of `target - volume` divided by the number of frames lands within rounding of the target, never exactly on it; that is why `music_update` tests "reached or passed" rather than "equal", and then sets the target exactly.

The same screen with the effects firing over the music:

![manager.c in the play scene: music fading in (47 percent), a jump at speed 90 percent and an explosion at 89 percent, each on its own channel](images/ch09-manager.png)

The speeds, 90 and 89 percent, are the pitch variation; the music is on channel 15, effects on 1 and 2.

## A sound manager

The pieces above are one small module, [`sfx.h`](examples/ch09-sound/sfx.h), which the games of chapters [10](10-tutorial-pong.md) to [12](12-tutorial-scroller.md) include so that the game code never mentions a channel number or a volume. Its core is a **table of effects**:

```c
// every kind of sound has its own channel, so that one never cuts another
#define CH_UI         0       // menu blips
#define CH_PLAYER     1       // jumps, shots
#define CH_WORLD      2       // explosions
#define CH_MUSIC      15      // the music, always the last channel

// the effects of the game: the index into the table below
enum { FX_BLIP, FX_JUMP, FX_EXPLODE, FX_COUNT };

// one effect: what to play and how
typedef struct
{
    int   sound;           // SND_... from sounds.h
    int   channel;         // CH_...: where it plays
    float volume;          // channel volume, 0.0 to 8.0 (the SPU's default is 0.5)
    float pitch_spread;    // the speed varies by up to this much either way (0.0 = always the same)
} Effect;

const Effect effects[ FX_COUNT ] =
{
    [ FX_BLIP    ] = { SND_BEEP,      CH_UI,     0.6, 0.00 },
    [ FX_JUMP    ] = { SND_JUMP,      CH_PLAYER, 0.5, 0.10 },
    [ FX_EXPLODE ] = { SND_EXPLOSION, CH_WORLD,  1.0, 0.15 },
};
```

(A designated-initializer table in ROM: [chapter 5](05-c-on-vircon32.md).) One function plays any of them:

```c
// plays an effect on its channel, restarting it if it is already playing
void sfx_play( int effect )
{
    const Effect* e = &effects[ effect ];

    // stop first: a channel's sound can only be changed while the channel is stopped,
    // and two effects may share a channel
    stop_channel( e->channel );

    // volume and speed belong to the channel and stay set from the last time, so set both every time
    set_channel_volume( e->volume * sfx_volume );
    set_channel_speed( 1.0 + e->pitch_spread * random_signed() );

    play_sound_in_channel( e->sound, e->channel );
}
```

The game says `sfx_play( FX_JUMP )` at the moment of the event, and everything about *how* a jump sounds lives in one line of the table: re-balancing a game is editing numbers there. The SPU log of one `sfx_play( FX_JUMP )` (frame 341 of `manager.c`):

```text
F341 SPU SelectedChannel = 1 (0x1)
F341 SPU Command = 50 (0x32)
F341 SPU ChannelVolume = 0.5
F341 SPU ChannelSpeed = 0.9001
F341 SPU SelectedChannel = 1 (0x1)
F341 SPU ChannelAssignedSound = 2 (0x2)
F341 SPU Command = 48 (0x30)
```

Stop; volume 0.5; speed 0.9001 (this time's pitch); assign sound 2; play. The table-driven design leaves four things for a game to add as it grows: a `FX_COUNT` that tracks the effects, a master volume (`sfx_volume`) for an options screen, `music_start`/`music_fade_*` at its scene changes, and `pause_all_channels()` at its pause screen. The manager is a header of plain functions here; [chapter 14](14-multi-file-projects.md) shows how to make it a library.

## What sound costs: ROM

Sound is the largest part of a cartridge's size. A `.vsnd` is a 12-byte header and **4 bytes per sample** (16-bit left and right), at 44,100 samples a second: **176,400 bytes per second of sound**, mono or stereo. The four sounds of this chapter, from the build's `obj/`:

| File | Samples | Seconds | `.vsnd` bytes |
|---|---|---|---|
| `beep.vsnd` | 6,615 | 0.15 | 26,472 |
| `jump.vsnd` | 11,025 | 0.25 | 44,112 |
| `explosion.vsnd` | 30,869 | 0.70 | 123,488 |
| `music.vsnd` | 158,760 | 3.60 | 635,052 |
| total | | | 829,124 |

and the cartridge of `beep.c`, which plays only the beep, is 832,352 bytes (`bin/beep.v32`), of which the program is 3,100 bytes (`obj/beep.vbin`): the cartridge is the sounds. Two lessons. First, **every `#sound` goes into the ROM, used or not**: `beep.c` includes `sounds.h`, so it carries the music it never plays; keep a program's hints to the sounds it uses. Second, **a minute of music is 10.6 MB**. A cartridge may hold up to 256 million samples (about 97 minutes), so the limit is not the console's but your download size, and the usual levers are short loops, repeating a short phrase instead of recording a long one, effects kept to a fraction of a second, and one sound reused at several speeds (a low-speed explosion and a high-speed one are one asset).

## Music with V32SYNTH

The last section ended on the cost of recorded music: 176,400 bytes a second. Most game music is a few instruments playing notes, and a note is a pitch, a length and an instrument: a handful of bytes, not a second of samples. **V32SYNTH** is a small tone synth, shared by every language of the v32 tools, that plays music that way. You write the music in a text file, a **`.tone`** file; the compiler turns it into a table of notes in ROM plus one short looped sound per waveform; and a player of about 3 KB, called once a frame, plays the notes on SPU channels. The SPU still does all the mixing: the synth only starts sounds and sets their volume and speed, like the programs of this chapter, but sixty times a second.

The example is in [`examples/ch09-sound/synth/`](examples/ch09-sound/synth/): `tune.tone`, `synth.c` and a `Makefile`. It plays one tune two ways, as V32SYNTH notes and as a recorded `.vsnd` made from the same file, and switches between them with A, so you can hear that they are the same and see what each costs.

### The .tone file

`tune.tone` has seven instruments, one looping song of eight bars and two sound effects:

```
tempo 140

instrument lead  wave=pulse25  vol=0.40 adsr=1,8,0.6,8 vibrato=0.15,6,14
instrument bass  wave=nestri   vol=0.60 adsr=0,4,0.8,3
instrument kick  wave=sine     vol=0.70 adsr=0,10,0,0 slide=-1.6 pitch=c3
instrument hat   wave=noise    vol=0.15 adsr=0,3,0,0 pitch=c8
...

song theme loop
1: @lead o5 l8 e g >c4< b g e d | c d e g a4 g e | f a >c4< a f e d | d e f g b4 a g
2: @harm o4 l4 [c e c e a >c< a >c< f a f a g b g b]2
3: @bass o2 l8 [[c c >c< c]2 [a a >a< a]2 [f f >f< f]2 [g g >g< g]2]2
4: @kick l4 [c r c r]8
...
end

sfx coin
1: @chime o6 l32 b >e8
end
```

An **instrument** is a waveform (sine, triangle, the NES-style 4-bit triangle `nestri`, saw, square, two narrow pulses and two noises, and eight soft, mellower ones: `epiano`, `organ`, `strings`, `reed`, `flute`, `brass`, `marimba`, `choir`) with a volume and an envelope: `adsr=1,8,0.6,8` rises in 1 frame, falls in 8 to 60%, holds while the note lasts and fades in 8 frames after it. `vibrato`, `slide` (the kick drum is a sine that slides down fast) and `pitch` (every note of the hi-hat plays at `c8`, so a drum line is just a rhythm) shape it further. A **song** is up to eight channel lines in **MML**, the note language of old computers: `c d e f g a b` are notes, `8` an eighth, `>` and `<` an octave up and down, `l8` sets the default length, `[ ... ]2` repeats, `|` is only for reading. A **sfx** is the same, played on its own voices over the music. The whole format, every key and MML command, is in `docs/SYNTH.md` of the v32cc project.

### #tone and the player

One hint brings the file in:

```c
#tone tunes "tune.tone"
```

The compiler reads `tune.tone` (an error names the file and line), writes the waveforms it uses as `v32synth_<wave>.wav` next to it and adds a `#sound` for each, puts the notes in a table in ROM, includes `<v32synth.h>`, and defines a name for each song, effect and instrument: `tunes_theme`, `tunes_coin`, `tunes_jump`, `tunes_lead` and so on. Then:

```c
int main( void )
{
    synth_play( tunes_theme );               // start the song on the music voices
    while( 1 )
    {
        select_gamepad( 0 );
        if( gamepad_button_b() == 1 ) synth_sfx( tunes_coin );   // an effect, over the music
        if( gamepad_button_x() == 1 ) synth_sfx( tunes_jump );
        synth_update();                      // advance every voice by one frame
        // ... draw ...
        end_frame();
    }
}
```

`synth_update()` is the player: once a frame it moves each voice on by one frame, starts the notes that begin, and writes the envelope's volume and the pitch (with vibrato and slides) to its channel. Forget it and nothing plays after the first note. The other calls are `synth_stop(cue)`, `synth_stop_music()`, `synth_playing(cue)` and `synth_music_playing()` for state, `synth_volume(0..15)` for an options screen, with `synth_volume_music`, `synth_volume_sfx` and `synth_volume_voice(voice, v)` for the music, the effects or one voice alone (these and the soft waves need v32cc `20261220-dev` or later), and `synth_note(voice, instrument, note, frames, volume)` to play one note from code.

The player owns **channels 4 to 15**: eight voices for music, four for effects (an effect takes the next of the four, so effects overlap like those of a [channel for each kind of effect](#a-channel-for-each-kind-of-effect)). Channels 0 to 3 are yours, so keep `play_sound_in_channel` on them; `play_sound` takes the first stopped channel, so it uses 0 to 3 first, but when those are busy it takes an idle synth channel, and the synth's next note there stops your sound. In a program that uses both, give every recorded sound a channel of 0 to 3.

### The same tune, recorded

The recorded twin is made from the same file. `MEDIAtoVIRCON`, which converts images and WAVs for the cartridge, also plays `.tone` files (and imports MIDI, below):

```sh
$ MEDIAtoVIRCON -o obj/tune.wav tune.tone        # the first song, one pass: 13.72 s
$ MEDIAtoVIRCON -o tune.vsnd tune.tone           # or straight to the cartridge format
$ MEDIAtoVIRCON --song theme --loops 2 -o long.wav tune.tone
```

The output is the synth's own audio, sample for sample: the WAV is what the player would make on the console. `synth.c` loads it with `#sound SND_TUNE "obj/tune.wav"` and loops it on channel 0 with loop start 0, since one pass of a looping song joins its own start cleanly. The `Makefile` makes `obj/tune.wav` first, then builds as usual:

```sh
$ cd examples/ch09-sound/synth && make          # obj/tune.wav, then v32cc and ./Make.sh: bin/synth.v32
```

(Without `MEDIAtoVIRCON`, v32lua's `v32tone` makes the same file: `make MEDIA_WAV='v32tone render tune.tone theme obj/tune.wav'`.)

### What each costs

Measured on this example: the cartridge with only the synth tune, with only the recording, and the CPU time per frame in `v32sim` (`--frame-stats`):

| | V32SYNTH | recorded `.vsnd` |
|---|---|---|
| the song in ROM | 3,000 bytes of notes | 2,419,632 bytes (13.72 s) |
| the waveforms | 21,600 bytes (16,400 of it the noise wave) | none |
| the cartridge (`synth.c` with one or the other) | 34,392 bytes | about 2.42 MB |
| CPU a frame | about 1,000 cycles (0.4% of 250,000) | none: the SPU plays it |
| change tempo, volume, instruments | in the `.tone`, or at run time | record it again |
| what it can sound like | chiptune and soft tones: the synth's fixed waveforms | anything: voices, real instruments |

The synth tune is about **70 times smaller**, and a longer song costs only its notes: twice the music is a few more KB, against another 2.4 MB recorded. Its price is the 1,000 cycles a frame (the text on the example's screen costs more than ten times as much) and the sound: square waves and noise, not an orchestra. A game can have both: the synth for music and effects, a recording for a voice or a jingle that must sound real, on channels 0 to 3.

### MIDI

Music written in a sequencer can come in as a Standard MIDI File. `MEDIAtoVIRCON` turns it into a `.tone` you can edit:

```sh
$ MEDIAtoVIRCON song.mid                         # song.tone, song "main", next to song.mid
$ MEDIAtoVIRCON --grid 32 --voices 6 song.mid    # finer note grid, at most 6 channels
```

Notes are rounded to the grid (16 = sixteenths), chords are spread over channels (one note at a time each), and each note gets a starting instrument guessed from its General MIDI program (the drum channel becomes kick, snare, hat and tom); open the `.tone`, pick better waves and envelopes, and `#tone` it like any other. `MEDIAtoVIRCON song.mid -o song.wav` previews it.

## Common mistakes

**Playing on every frame a button is down.** The gamepad reports the *number of frames* the button has been down ([chapter 8](08-input.md#what-a-read-returns)), so `if( gamepad_button_a() > 0 )` is true for the whole press. `held.c` does it on purpose, in a mode you can switch with B. Hold A for twenty frames in the wrong mode:

![held.c in the wrong mode: 20 calls to play_sound, the last returned -1, all 16 channels playing](images/ch09-held-wrong.png)

Twenty calls, sixteen channels taken by the same explosion, and the next call (and any other sound, from anywhere else in the game) gets -1 until the first ones end. In the right mode (`== 1`) the same hold is one call and one channel:

![held.c in the right mode: one call, one channel playing](images/ch09-held-right.png)

For a sound that *should* repeat while held (a machine gun), count frames and play every n-th, or use `pad_repeat`.

**Forgetting the loop flag.** The music plays once and stops. Looping is `set_sound_loop( true )` on the sound **before** the play (`Play` copies it to the channel); `select_sound` first, or you set the loop of whatever sound was selected last.

**Assuming a free channel.** `play_sound` returns -1 when there is none, and a game that ignores the return value loses sounds silently. Give important sounds their own channels, and use `play_sound` only for the minor ones whose loss does not matter.

**Playing a different sound on a busy channel.** `play_sound_in_channel` on a playing channel restarts the old sound; stop the channel first ([above](#play_sound_in_channel)).

**Trusting the selected channel.** The getters of `audio.h` change it ([above](#asking-a-channel-get_channel_state)); select before every setter.

**Leaving the volume and speed from the last time.** They belong to the channel and stay ([above](#a-channel-keeps-what-you-gave-it)), so a pitch-varied effect followed by a fixed one on the same channel inherits the variation, unless it sets the speed again.

**Starting music in a loop of the main loop.** `music_start` in `update` restarts the track every frame; it belongs in the scene change. The same goes for any one-time sound: start it from the *event*, not from the *state*.

**Sound while paused.** The SPU keeps going when your game stops updating. Call `pause_all_channels()` when pausing and `resume_all_channels()` when resuming.

**Clipping.** Volume 8.0 on a loud sample, or sixteen channels at 1.0 at once, goes beyond the range of a 16-bit sample and distorts. Balance the effects below 1.0 and the music lower than the effects, and use the global volume only for the player's setting.

## Summary

- The SPU has **16 channels** that play **sounds** from the cartridge, at 44,100 Hz, 16-bit stereo; sound -1 is the BIOS's own. Sound is made at the start of each frame, so commands are heard from the next frame.
- A sound is added to the cartridge with `#sound NAME "file.wav"`, converted by `wav2vircon` to **4 bytes per sample** whether the WAV was mono or stereo; every `#sound` goes in the ROM.
- `play_sound( id )` takes the first stopped channel and **returns it, or -1** when all are busy. `play_sound_in_channel( id, c )` plays on a channel you name, but a **busy channel keeps its old sound**: `stop_channel` first.
- **Volume (default 0.5), speed (pitch, default 1.0) and position belong to the channel** and persist; **the loop flag and loop points belong to the sound** and are copied to the channel on play. The result is `global x channel` volume.
- `stop_channel`, `pause_channel`, `play_channel` (resumes), and the three `_all_channels` functions control playback; `get_channel_state` returns `0x40` stopped, `0x41` paused or `0x42` playing, and **selects the channel as a side effect**.
- Effects: trigger on the **event**, vary the pitch a little with `rand`, and give each **kind** of effect a channel, set in a table. Music: a looping sound on its own channel, started and faded at scene changes.
- A `sfx.h` of an effect table, `sfx_play` and music functions keeps channels and levels out of game code. Sound costs 176,400 bytes per second of ROM.
- **V32SYNTH** plays music as notes: `#tone NAME "file.tone"`, `synth_play`/`synth_sfx`, and `synth_update()` once a frame, on channels 4 to 15. A 13.7 s song is 3 KB of notes plus 22 KB of waveforms instead of 2.4 MB, for about 1,000 cycles a frame. `MEDIAtoVIRCON` records a `.tone` to a WAV or VSND and imports MIDI.

Next: three complete games. [Chapter 10](10-tutorial-pong.md) builds Pong, with a bounce, a score jingle and a pause, on this chapter's manager.

---

← [8. Input](08-input.md) · [Index](README.md) · [10. Tutorial: Pong](10-tutorial-pong.md) →
