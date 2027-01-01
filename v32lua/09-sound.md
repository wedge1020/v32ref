**English** | [Español](09-sound.es.md) | [Français](09-sound.fr.md)

# 9. Sound

Vircon32 plays sampled audio: you give it recordings (WAV files), and a
sound chip, the **SPU**, mixes up to 16 of them at once, each on its own
channel, with its own volume and playback speed. There is no synthesizer
and no tracker; music is just a long recording, usually looped. v32lua
wraps the chip in two small namespaces, `music.*` and `sfx.*`, and also
exposes the raw ports for when you need full control.

This chapter covers the SPU model, how to prepare and register sounds,
the `music`/`sfx` API and its channel conventions, looping and loop
points, volume and pitch, the raw port interface including the write
order rules that make it easy to get wrong, and V32SYNTH, a small tone
synth in software that plays music written as notes for a fraction of
the cartridge space of a recording.

This document describes v32lua `20270101-release`.

## Contents

- [The SPU model](#the-spu-model)
- [Registering sounds: --#sound](#registering-sounds---sound)
- [Preparing WAV files](#preparing-wav-files)
- [music.* and sfx.*](#music-and-sfx)
- [Channels and who owns them](#channels-and-who-owns-them)
- [Looping and loop points](#looping-and-loop-points)
- [Volume and speed](#volume-and-speed)
- [Pause, stop and play state](#pause-stop-and-play-state)
- [The raw SPU ports](#the-raw-spu-ports)
- [The audio helper library](#the-audio-helper-library)
- [Music with V32SYNTH](#music-with-v32synth)
- [Putting it together](#putting-it-together)

## The SPU model

(Hardware details: [SPU](../asmref.md#spu) in the reference.)

* **Sounds** are the assets: up to 1024 per cartridge, each a sequence of
  **samples** (16-bit, stereo, 44,100 samples per second). Sounds live in
  the cartridge, not in RAM.
* **Channels** are the players: there are **16**. A channel is assigned
  one sound at a time and has its own volume, speed, loop flag and
  position. All active channels are mixed together.
* **Global volume** (`ioports.spu.volume`, 0 to 2) scales the final mix.
  A channel's loudness is its own volume (0 to 8) times the global volume.
* Lengths and positions are counted in **samples**, so a 44,100-sample
  sound lasts one second and a frame is 735 samples.
* **Sound is produced a frame at a time**, as each frame begins.
  Commands you issue during a frame are heard from the next one. There is
  never a need to time them to the sample.
* A non-looping sound that reaches its end leaves the channel **stopped**,
  at position 0, ready to be reused.

```mermaid
flowchart LR
    A["laser.wav<br/>(16-bit stereo, 44.1 kHz)"] -->|wav2vircon| B["laser.vsnd"]
    B -->|"packrom, from the XML"| C["sound N<br/>in the cartridge"]
    C -->|"sfx.play(LASER)<br/>music.play(THEME, 0, true)"| D["channel 0..15"]
    D --> E["mix x global volume"]
```

## Registering sounds: --#sound

```lua
--#sound BLIP  "assets/blip.wav"
--#sound THEME "assets/theme.wav"
```

Each `--#sound NAME "path"` adds the sound to the cartridge XML and
creates the global `NAME` holding its sound number (0 for the first, 1 for
the next, in source order). The build scripts convert the WAV to the
`.vsnd` file the XML names with `wav2vircon` (chapter 4); by hand:

```sh
wav2vircon assets/blip.wav -o obj/blip.vsnd
```

A sound in another format (MP3, Ogg, FLAC, ...) can be named directly:
the build scripts convert it with the community converter
[MEDIAtoVIRCON](04-build-pipeline.md#other-media-formats-mediatovircon).

The names are compile-time constants as far as the compiler is
concerned: `music.play(THEME, 0)` with a literal channel compiles to a
straight-line `OUT` sequence with no run-time lookup. (Do not reassign a
sound name, or use it as a loop variable or parameter; the compiler then
falls back to the slower dynamic path.)

## Preparing WAV files

The safe target, and what v32lua's documentation says `wav2vircon`
expects, is **16-bit PCM, stereo, 44,100 Hz**. Other formats may be
accepted by the converter (one of v32lua's demos feeds it 48 kHz
audio), and a mismatched rate that is
not resampled plays at the wrong pitch and speed, so prefer to convert
properly.

With `ffmpeg`:

```sh
ffmpeg -i music.mp3 -ar 44100 -ac 2 -c:a pcm_s16le theme.wav
```

or in Audacity (set the project rate to 44100 Hz, then File > Export >
WAV, signed 16-bit PCM).

Practical notes:

* **Size adds up.** One minute of 44.1 kHz stereo 16-bit audio is about
  10 MB. The cartridge limits are generous (up to 1024 sounds, about 268 million
  samples in total), but long music makes a big ROM. Trim silence, and
  consider shorter loops.
* **Start and end at zero.** A sound that begins or ends away from the
  zero line clicks. Fade the first and last few milliseconds, and make
  loops start and end at silence or at matching waveform points.
* **Sound effects should be short** (0.1 to 1 s) and normalized, so you
  adjust loudness with volume, not by re-exporting.
* **Mono** sources: to be safe, export them as 2-channel files with the
  same signal on both sides, as the converter is documented for stereo.

### A test sound with only the standard library

Handy for checking the pipeline before you have real audio. This writes a
0.125 second 880 Hz beep:

```python
import math, struct, wave

RATE = 44100
n = RATE // 8                                   # 0.125 s of samples
with wave.open("beep.wav", "wb") as w:
    w.setnchannels(2)                           # stereo
    w.setsampwidth(2)                           # 16-bit
    w.setframerate(RATE)
    frames = bytearray()
    for i in range(n):
        env = min(1.0, i / 200, (n - i) / 800)  # short fade in/out: no clicks
        s = int(12000 * env * math.sin(2 * math.pi * 880 * i / RATE))
        frames += struct.pack("<hh", s, s)      # left, right
    w.writeframes(bytes(frames))
```

The example for this chapter has a fuller generator
([`make_assets.py`](examples/ch09-sound/make_assets.py)) that writes a
beep, a two-tone "coin" and a one-second looping arpeggio.

## music.* and sfx.*

Two namespaces cover nearly all game audio. The difference is a
*convention* about channels, not anything in the hardware: music gets
channel 0 and loops; effects share channels 1 to 15 and never loop.

```text
music.play(SOUND [, CHANNEL [, LOOP [, VOL [, START]]]])  -> channel used
music.pause  ([CHANNEL])
music.resume ([CHANNEL])
music.stop   ([CHANNEL])
music.playing([CHANNEL])                                  -> boolean
music.volume (VOL [, CHANNEL])

sfx.play(SOUND [, CHANNEL [, VOL [, SPEED]]])             -> channel used
sfx.stop([CHANNEL])
sfx.volume(VOL [, CHANNEL])
```

| Argument | Default | Meaning |
|---|---|---|
| `SOUND` | required | A `--#sound` name (or a sound number) |
| `CHANNEL` | `music`: 0. `sfx`: next of 1 to 15 | 0 to 15 |
| `LOOP` | false | `music.play` only: repeat when the end is reached |
| `VOL` | 1.0 | Channel volume, 0 to 8 (1.0 = the recording's own level) |
| `START` | beginning | `music.play` only: start position, in samples |
| `SPEED` | 1.0 | `sfx.play` only: playback speed (pitch), see below |

Examples:

```lua
music.play(THEME, 0, true)               -- looped music on channel 0
music.play(THEME, 0, true, 0.6)          -- ... at 60% volume
music.play(THEME, 0, true, 1.0, 44100)   -- ... starting 1 s into the sound

sfx.play(BLIP)                           -- an effect on the next free channel
sfx.play(HIT, nil, 0.8)                  -- at 80% volume (nil = default channel)
sfx.play(HIT, nil, 1.0, 1.5)             -- ... a fifth higher (speed 1.5)
```

Details:

* `music.play` and `sfx.play` return the channel they used.
* `sfx.play()` with no channel cycles **round-robin through channels 1 to
  15**, so an effect never cuts the music off. The cursor advances every
  time rather than searching for an idle channel, which keeps the call
  cheap; if more than 15 effects overlap, the oldest is the one replaced.
  For effects that must not be interrupted, give them a fixed channel.
* `sfx` never loops. A sustained effect (an engine hum) is
  `music.play(ENGINE, 3, true)` on a channel you own.
* `sfx.stop()` with no argument stops channels 1 to 15 only; it does not
  silence the music. To stop everything, use `ioports.spu.cmd("stopall")`.
* `music.resume()` with no argument resumes **every** paused channel. With a
  channel number it acts only if that channel is *paused* (it never
  restarts a stopped one and never rewinds a playing one).
* `music.playing(ch)` asks the hardware, returning a real boolean.
* If every argument is known at compile time, the call becomes a short
  fixed sequence of port writes. With a variable argument it calls a small
  runtime routine, which is fine; the result is the same.

**Aliases.** If you prefer short names, `play = music.play` declares a
compile-time alias: later `play(...)` calls compile exactly like
`music.play(...)`, with no run-time cost. An alias is a *name*, not a
value (you cannot put it in a table or pass it to a function), and it
applies to the whole program. The aliasable calls are `music.play`,
`.pause`, `.resume`, `.stop`, `.playing`, `.volume` and `sfx.play`,
`.stop`, `.volume`.

## Channels and who owns them

The hardware has 16 identical channels. `music` and `sfx` keep a record of
which channels each one last played on (a 16-bit mask each), and nothing
else; it only matters for the volume calls without a channel:

```lua
music.play(THEME, 0, true)     -- channel 0 is now "music's"
sfx.play(BLIP)                 -- some channel 1..15 is now "sfx's"

sfx.volume(0.3)                -- ducks only the channels sfx has used
music.volume(0.5)              -- changes only music's channels
music.volume(1.0, 0)           -- channel 0 specifically
sfx.volume(0.0, -1)            -- -1 = the global volume: mutes everything
```

| Call | Meaning |
|---|---|
| `music.volume(v)` | Every channel *music* has played on |
| `music.volume(v, n)` | Channel `n` (0 to 15) only |
| `music.volume(v, -1)` | The global volume (`ioports.spu.volume`, clamped 0 to 2) |

`sfx.volume` behaves the same against sfx's own channels. Playing on a
channel claims it for that namespace (and releases it from the other).
Until something has played, `music.volume(v)` with no channel does nothing.

A sensible plan for a game: music on channel 0, effects through
`sfx.play`, one or two special channels (an engine, a charging whine) given
fixed numbers 1 to 15 via `music.play(SND, n, true)` and kept clear of the
round-robin by convention.

## Looping and loop points

A sound loops if the channel's loop flag is set. `music.play(S, ch, true)`
does that for you. By default the loop covers the **whole sound** (loop
start 0, loop end the last sample), which is right for a recording made to
loop.

For a track with an intro that plays once and a body that repeats, set the
**loop points** on the sound, in samples, before you play it:

```lua
ioports.spu.sound = THEME                       -- select the SOUND to configure
ioports.spu.loopstart = 88200                   -- 2 s of intro, then repeat from here
ioports.spu.loopend = ioports.spu.length - 1    -- ... up to the final sample
music.play(THEME, 0, true)
```

The loop points belong to the sound, not the channel, and persist until you
change them. They are inclusive sample indexes, and a loop needs
`loopend > loopstart` to take effect. `ioports.spu.length` is the selected
sound's length in samples.

Why a Lua helper is sometimes better than raw ports: the hardware's `Play`
command **overwrites the channel's loop flag** with the sound's own
`soundloop` property (false unless you set `ioports.spu.soundloop = true`
for that sound) and resets the position, so a flag you write *before*
`Play` is lost. `music.play` handles that by writing the loop flag *after*
the play command. If you drive the chip yourself you must do the same (see
[the raw ports](#the-raw-spu-ports)).

## Volume and speed

* **Volume.** `VOL` in `music.play` / `sfx.play`, `music.volume`,
  `sfx.volume`. 1.0 is the recording as recorded; values above 1 amplify
  (up to 8 per channel), below 1 attenuate, and 0 mutes. The global
  `ioports.spu.volume` multiplies everything and ranges from 0 to 2.
* **Speed.** `sfx.play(..., SPEED)` or `ioports.spu.chanspeed`. The
  playback speed multiplies both the rate and the **pitch**: 2.0 plays an
  octave higher and twice as fast (half as long), 0.5 an octave lower and
  half as fast. The range is 0 to 128. Because a semitone is a ratio of
  2^(1/12), a pitch helper is one line:

```lua
local function pitch(semitones) return 2 ^ (semitones / 12) end

sfx.play(HIT, nil, 1.0, pitch(7))        -- a perfect fifth up
sfx.play(HIT, nil, 1.0, pitch(-12))      -- an octave down
```

Varying the speed slightly on each play (`0.95 + math.random() * 0.1`)
removes the machine-gun sameness of a repeated effect for free.

`music.play` has no speed argument. To change a playing channel's speed,
or slow music down at game over, write the port directly:

```lua
ioports.spu.channel = 0
ioports.spu.chanspeed = 0.5
```

A **fade-out** is a volume you step down each frame:

```lua
local fade = 1.0
function game_loop()
    if fade > 0 then
        fade = fade - 0.01                 -- about 1.7 s from 1.0 to 0
        if fade < 0 then fade = 0; music.stop() end
        music.volume(fade, 0)
    end
end
```

## Pause, stop and play state

| Want | Call |
|---|---|
| Pause one channel | `music.pause(ch)` |
| Resume one channel | `music.resume(ch)` (only if paused) |
| Pause everything, e.g. a pause screen | `ioports.spu.cmd("pauseall")` |
| Resume everything | `ioports.spu.cmd("resumeall")` |
| Stop one channel (rewinds) | `music.stop(ch)` |
| Stop all effects, leave the music | `sfx.stop()` |
| Stop every channel | `ioports.spu.cmd("stopall")` |
| Is channel 0 playing? | `music.playing(0)` |

A channel's state is `0x40` stopped, `0x41` paused, `0x42` playing, read
with `ioports.spu.channel = n` then `ioports.spu.state`.

> [!TIP]
> **Ask the hardware, not a flag.** A pause button built on your own
> `paused = not paused` variable drifts out of sync the moment a sound ends
> by itself. Toggle on `music.playing(0)` instead:
>
> ```lua
> if btnp(4) then
>     if music.playing(0) then music.pause(0) else music.resume(0) end
> end
> ```

A subtlety worth knowing: pausing a channel that has already finished
leaves it "paused" at position 0, and a later resume would then *play it
from the start*. If you pause by channel on a sound that may have ended,
check `music.playing(ch)` first. And if something you "resumed" restarts
from the beginning, the channel was stopped, not paused: typically a
sound that ran out because its loop flag was lost.

## The raw SPU ports

All of these are intrinsics (single `IN`/`OUT`), described in the
[upstream API](https://github.com/wedge1020/v32lua/blob/main/doc/API.md#ioportsspucmd--the-raw-escape-hatch)
and [api/native-api.md](api/native-api.md):

| Port | Access | Type | Meaning |
|---|---|---|---|
| `ioports.spu.volume` | R/W | float | Global volume, 0 to 2 |
| `ioports.spu.channel` | R/W | int | Selected channel, 0 to 15 (what the `chan*` ports and `cmd()` act on) |
| `ioports.spu.sound` | R/W | int | Selected sound (what the sound ports act on) |
| `ioports.spu.length` | R | int | Selected sound's length, in samples |
| `ioports.spu.soundloop` | R/W | bool | The selected sound's default loop flag |
| `ioports.spu.loopstart`, `loopend` | R/W | int | Loop points of the selected sound |
| `ioports.spu.state` | R | int | Selected channel: 0x40, 0x41 or 0x42 |
| `ioports.spu.chansound` | R/W | int | Sound assigned to the selected channel |
| `ioports.spu.chanvolume` | R/W | float | Channel volume, 0 to 8 |
| `ioports.spu.chanspeed` | R/W | float | Channel speed, 0 to 128 |
| `ioports.spu.chanloop` | R/W | bool | Channel loop flag |
| `ioports.spu.chanpos` | R/W | int | Channel position, in samples |
| `ioports.spu.cmd(mode)` | call | | `"play"`, `"pause"`, `"stop"` act on the selected channel; `"pauseall"`, `"resumeall"` (also spelled `"resume"`) and `"stopall"` (also `"allstop"`) act on every channel. No mode means `"play"`. |

Two kinds of selection exist: `channel` for channel ports, `sound` for
sound ports. Forgetting which you selected is the classic mistake.

**The write-order rule.** Three behaviours of the hardware, all silent when
violated, define the correct order to start a sound on a channel:

1. A sound can only be **assigned to a stopped channel**; an assignment to
   a playing or paused channel is silently ignored.
2. The **`play` command overwrites the channel's loop flag and position**
   (with the sound's loop flag and 0). Anything written before it is lost.
3. So the loop flag and a start position are written **after** `play`.

```lua
local function raw_play(ch, snd, vol, speed, loop)
    ioports.spu.channel = ch
    ioports.spu.cmd("stop")              -- 1: make sure it is stopped...
    ioports.spu.chansound = snd          -- ...then assign
    ioports.spu.chanvolume = vol
    ioports.spu.chanspeed = speed
    ioports.spu.cmd("play")
    ioports.spu.chanloop = loop          -- 3: AFTER play (write it even if false)
    -- ioports.spu.chanpos = 44100       -- 3: a seek goes after play too
end
```

This is exactly the sequence `music.play` and `sfx.play` generate for
you, which is the main reason to use them. Reach for the raw ports for
things they do not cover: crossfades, sample-accurate seeking, per-channel
loop points, reading the position for a visualizer.

There is also no hardware "resume" command for a single channel:
`resume` is `play` applied to a *paused* channel (it continues without
disturbing position or loop), which is why `music.resume(ch)` first checks
the state. On a playing channel, `play` is a retrigger from the start.

## The audio helper library

[`lib/audio.lua`](https://github.com/wedge1020/v32lua/blob/main/lib/audio.lua)
(`--#include "audio.lua"`) is a port of the Vircon32 C library's `audio.h`.
It is a thin "select, then act" wrapper over the raw ports, for people
coming from C code, and it does **not** do the channel bookkeeping that
`music`/`sfx` do. Handy pieces:

| Function | Does |
|---|---|
| `select_sound(id)`, `select_channel(id)` | Write the selection ports |
| `set_sound_loop(bool)`, `set_sound_loop_start(n)`, `set_sound_loop_end(n)` | Selected sound's loop settings |
| `set_channel_volume(v)`, `set_channel_speed(s)`, `set_channel_position(n)`, `set_channel_loop(bool)` | Selected channel's settings (position and loop **after** `play_channel`) |
| `assign_channel_sound(ch, snd)` | Select channel, assign sound (stopped channels only) |
| `play_channel(ch)`, `pause_channel(ch)`, `stop_channel(ch)` | Single-channel commands |
| `pause_all_channels()`, `resume_all_channels()`, `stop_all_channels()` | All channels |
| `play_sound_in_channel(snd, ch)` | Select, assign and play |
| `play_sound(snd)` | Find the first *stopped* channel (0 to 15), play there, return the channel, or -1 if all are busy |
| `get_channel_state(ch)`, `get_channel_position(ch)`, `get_channel_speed(ch)` | Queries |
| `set_global_volume(v)`, `get_global_volume()` | `ioports.spu.volume` |

It also defines `sound_channels` (16) and the three state constants
`channel_stopped`, `channel_paused`, `channel_playing`. Note that
`play_sound()` will happily use channel 0; if you also use `music.play`,
keep channel 0 for music yourself. For game code, `sfx.play()` is the
cheaper choice on a hot path.

## Music with V32SYNTH

This chapter began by saying the SPU has no synthesizer: music is a long
recording, and a recording costs 176,400 bytes a second of cartridge.
**V32SYNTH** changes the second half of that. It is a small tone synth,
shared by every language of the v32 tools, that keeps music as *notes*: you
write a `.tone` text file (instruments, and songs in MML, the note language
of old computers), the compiler turns it into a table of notes plus one
short looped sound per waveform, and a player in the runtime starts and
bends those sounds on SPU channels 4 to 15, a frame at a time. The SPU
still does the mixing; the synth only does what `sfx.play` and
`ioports.spu.chanspeed` do, sixty times a second.

[`examples/ch09-sound/synth/`](examples/ch09-sound/synth/) plays one tune
two ways, as V32SYNTH notes and as a recording made from the same file,
and A switches between them, so you can hear that they match and see what
each costs.

### The .tone file

`tune.tone` has seven instruments, one looping song of eight bars and two
effects (shortened here):

```text
tempo 140

instrument lead  wave=pulse25  vol=0.40 adsr=1,8,0.6,8 vibrato=0.15,6,14
instrument bass  wave=nestri   vol=0.60 adsr=0,4,0.8,3
instrument kick  wave=sine     vol=0.70 adsr=0,10,0,0 slide=-1.6 pitch=c3
instrument hat   wave=noise    vol=0.15 adsr=0,3,0,0 pitch=c8

song theme loop
1: @lead o5 l8 e g >c4< b g e d | c d e g a4 g e | f a >c4< a f e d | d e f g b4 a g
3: @bass o2 l8 [[c c >c< c]2 [a a >a< a]2 [f f >f< f]2 [g g >g< g]2]2
4: @kick l4 [c r c r]8
end

sfx coin
1: @chime o6 l32 b >e8
end
```

An instrument is a waveform (`sine`, `triangle`, the NES-style `nestri`,
`saw`, `square`, `pulse25`, `pulse12`, `noise`, `pnoise`, and eight
mellower ones, `epiano`, `organ`, `strings`, `reed`, `flute`, `brass`,
`marimba` and `choir`, which need v32lua `20261219-dev` or later), a volume
and an envelope: `adsr=1,8,0.6,8` rises in 1 frame, falls in 8 to 60%, holds, and
fades in 8 frames when the note ends. `vibrato`, `slide` (the kick is a
sine that slides down) and `pitch` (every hi-hat note is a `c8`) shape it.
A channel line is MML: `c d e f g a b` are notes, `8` an eighth, `>` `<` an
octave up and down, `l8` the default length, `[ ... ]2` a repeat, `|` only
for reading. The full format is v32lua's `doc/V32SYNTH.md`;
`v32tone check tune.tone` checks a file and `v32tone render tune.tone
theme theme.wav` plays it without a cartridge.

### --#tone and synth.*

```lua
--#tone tunes "tune.tone"

function init()
    synth.play(tunes.theme)                 -- the song, on the music voices
end

function game_loop()
    if btnp(6) then synth.sfx(tunes.coin) end   -- an effect, over the music
    if btnp(7) then synth.sfx(tunes.jump) end
    -- ... draw ...
end
```

The hint reads the file (an error names the file and line), writes the
waveforms as `.vsnd` files next to the XML and lists them in it (no
`wav2vircon` step), and gives every song, effect and instrument a name:
`tunes.theme`, `tunes.coin`, `tunes.lead`. They are numbers the compiler
fills in; there is no `tunes` table at run time. The player advances by
itself at the end of each `game_loop()` (or at each `system.wait()`), so
there is no update call to forget. The rest of the API is
`synth.stop([cue])`, `synth.playing([cue])`, `synth.volume(0..15)` and
`synth.note(voice, tunes.lead, note [, frames [, vol]])` for one note from
code. `synth.volume(level, "music")` and `synth.volume(level, "sfx")` turn
down the song or the effects alone, and `synth.voicevolume(voice, level)`
one voice (needs v32lua `20261221-dev` or later).

The synth owns **channels 4 to 15**. With `--#tone` in the program,
`music.play` still defaults to channel 0 and `sfx.play()` without a channel
goes round robin over **1 to 3** only, so the two never meet; a channel you
name yourself should be one of 0 to 3.

### The same tune, recorded

The recording comes from the same file. `MEDIAtoVIRCON`, which converts
images and WAVs for the cartridge, also plays `.tone` files, and its output
is the synth's own audio, sample for sample:

```sh
$ MEDIAtoVIRCON -o obj/tune.wav tune.tone          # the first song, one pass: 13.72 s
$ MEDIAtoVIRCON -o tune.vsnd tune.tone             # or straight to VSND
$ MEDIAtoVIRCON --song theme --loops 2 -o long.wav tune.tone
```

`synth.lua` loads it with `--#sound TUNE "obj/tune.wav"` and plays it with
`music.play(TUNE, 0, true)`: one pass of a looping song joins its own start
cleanly. The folder's `Makefile` makes `obj/tune.wav` and then builds as
usual (`make`; without `MEDIAtoVIRCON`, `make MEDIA_WAV='v32tone render
tune.tone theme obj/tune.wav'`).

### What each costs

Measured with this example: the cartridge built with only one of the two,
and the CPU time a frame in `v32sim` (`--frame-stats`), against the same
program with no synth at all:

| | V32SYNTH | recorded |
|---|---|---|
| the song | notes and player: 9,392 bytes of program | 2,419,632 bytes (13.72 s) |
| the waveforms | 21,600 bytes (16,400 of it `noise`) | none |
| the cartridge | 50,176 bytes | 2,438,816 bytes |
| CPU a frame | about 1,060 cycles (0.42% of 250,000) | none: the SPU plays it |
| change tempo, instruments | edit the `.tone` | record it again |
| what it can sound like | chiptune: seventeen waveforms | anything |

The synth tune is about **50 times smaller**, and a longer song adds only
its notes. Its price is about 1,000 cycles a frame and the sound itself:
square waves and noise. Both can live in one game: the synth for music and
effects, recordings for a voice or a jingle, on channels 0 to 3.

### MIDI

Music written in a sequencer can come in as a Standard MIDI File:

```sh
$ MEDIAtoVIRCON song.mid                           # song.tone (song "main"), next to song.mid
$ MEDIAtoVIRCON --grid 32 --voices 6 song.mid      # finer grid, at most 6 channels
```

Notes are rounded to the grid, chords spread over channels, and each note
gets a starting instrument from its General MIDI program (the drum channel
becomes kick, snare, hat and tom). Edit the `.tone` to taste and
`--#tone` it. `v32tone midi song.mid` does the same.

## Putting it together

[`examples/ch09-sound/`](examples/ch09-sound/) is a small sound test with
generated audio:

* [`make_assets.py`](examples/ch09-sound/make_assets.py), standard library
  only, writes three 16-bit stereo 44.1 kHz WAVs into `assets/` (the
  generated files are committed): `beep.wav` (0.12 s), `coin.wav` (0.25 s)
  and `loop.wav`, a one-second four-note arpeggio built to loop with no
  click.
* [`soundtest.lua`](examples/ch09-sound/soundtest.lua) registers them with
  `--#sound`, starts `loop.wav` as looped music on channel 0 in `init()`,
  and responds to the pad:

| Button | Does |
|---|---|
| A | `sfx.play(BEEP)` |
| B | `sfx.play(COIN, nil, 1.0, 1.5)`: the coin a fifth higher |
| X | `sfx.play(BEEP, nil, 1.0, 0.5)`: the beep an octave lower |
| Start | Pause or resume the music (toggled by `music.playing(0)`) |
| Y | Stop and restart the music |
| Up / Down | Music volume (`music.volume(v, 0)`) |
| L / R | Music speed, through `ioports.spu.chanspeed` |

On screen it shows the volume and speed, whether channel 0 is
`PLAYING`/`PAUSED`/`STOPPED` (read from `ioports.spu.state`), a position
bar for the music (`ioports.spu.chanpos` over `ioports.spu.length`), and a
row of 16 squares, one per channel, green when playing and yellow when
paused. Press A repeatedly and watch the effects walk across channels 1 to
15 while channel 0 keeps the music.

Build as usual (chapter 4), or just compile to check:

```sh
cd examples/ch09-sound
v32lua --no-build-scripts -o obj/soundtest.asm soundtest.lua
wav2vircon assets/beep.wav -o obj/beep.vsnd      # and coin, loop
```

<details>
<summary>Listing: soundtest.lua</summary>

```lua
--#title "Sound test (chapter 9)"
--#version "1.0"
--#sound BEEP "assets/beep.wav"
--#sound COIN "assets/coin.wav"
--#sound LOOP "assets/loop.wav"

local music_vol   = 0.6
local music_speed = 1.0

local function start_music()
    music.play(LOOP, 0, true, music_vol)        -- channel 0, looping
    ioports.spu.channel = 0
    ioports.spu.chanspeed = music_speed         -- music.play() has no speed argument
end

function init()
    ioports.gpu.bgcolor = 0xFF101830
    start_music()
end

function game_loop()
    ioports.gpu.clear()

    -- effects: sfx.play(sound [, channel [, volume [, speed]]])
    if btnp(5) then sfx.play(BEEP) end
    if btnp(6) then sfx.play(COIN, nil, 1.0, 1.5) end
    if btnp(7) then sfx.play(BEEP, nil, 1.0, 0.5) end

    -- music transport
    if btnp(4) then
        if music.playing(0) then music.pause(0) else music.resume(0) end
    end
    if btnp(8) then
        music.stop(0)
        start_music()
    end

    -- volume and speed, repeating while held (frame counters, chapter 8)
    local changed = false
    if ioports.inp.up   > 0 and music_vol   < 2.0 then music_vol   = music_vol   + 0.02; changed = true end
    if ioports.inp.down > 0 and music_vol   > 0   then music_vol   = music_vol   - 0.02; changed = true end
    if ioports.inp.R    > 0 and music_speed < 2.0 then music_speed = music_speed + 0.01; changed = true end
    if ioports.inp.L    > 0 and music_speed > 0.5 then music_speed = music_speed - 0.01; changed = true end
    if changed then
        music.volume(music_vol, 0)
        ioports.spu.channel = 0
        ioports.spu.chanspeed = music_speed
    end

    -- status
    print(10, 10, "VOLUME")
    print(100, 10, music_vol)
    print(10, 30, "SPEED")
    print(100, 30, music_speed)

    ioports.spu.channel = 0
    local st = ioports.spu.state                -- 0x40 stopped, 0x41 paused, 0x42 playing
    if st == 0x42 then
        print(10, 50, "PLAYING")
    elseif st == 0x41 then
        print(10, 50, "PAUSED")
    else
        print(10, 50, "STOPPED")
    end

    -- position bar for the music (samples)
    ioports.spu.sound = LOOP
    local len = ioports.spu.length
    local pos = ioports.spu.chanpos
    rectfill(10, 90, 330, 100, rgba(50, 50, 70))
    rectfill(10, 90, 10 + 320 * pos / len, 100, rgba(90, 200, 255))

    -- channel map: one square per channel, lit when playing
    for ch = 0, 15 do
        ioports.spu.channel = ch
        local s = ioports.spu.state
        local x = 10 + ch * 24
        if s == 0x42 then
            rectfill(x, 130, x + 18, 148, rgba(90, 230, 130))
        elseif s == 0x41 then
            rectfill(x, 130, x + 18, 148, rgba(230, 200, 60))
        else
            rectfill(x, 130, x + 18, 148, rgba(60, 60, 80))
        end
    end
    print(10, 156, "CHANNELS 0..15")
end
```

</details>

Expected behaviour: a soft four-note arpeggio loops from the start; A, B and X
play short effects over it; Start pauses it (the status switches to
`PAUSED` and the position bar freezes) and resumes it; Y restarts it from
the beginning.

Things to try: give `loop.wav` an intro by setting `loopstart` as in the
looping section; replace `sfx.play(BEEP)` with `sfx.play(BEEP, 5)` and
watch effect after effect land on the same channel; change `chanspeed` to
see pitch and tempo move together.

---

← [8. Input](08-input.md) · [Index](README.md) · [10. Tutorial: Pong](10-tutorial-pong.md) →
