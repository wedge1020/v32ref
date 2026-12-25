**English** | [Español](10-sound.es.md) | [Français](10-sound.fr.md)

# 10. Sound

Vircon32 sound is as simple as its graphics and follows the same pattern: a **sound** is an asset in the
cartridge (plain samples, like a texture is plain pixels), and a **channel** is a player that you point at a sound and
start, with a volume, a speed and an optional loop. There are 16 channels, so up to 16 sounds can overlap, and the
whole of the audio programming is a handful of port writes. This chapter covers the model, how to prepare sounds, how to play an effect, how to loop
music with an intro, how to share the 16 channels between music and effects, and how V32SYNTH plays music written as notes
for a small part of the cartridge space.

The Lua version is [v32lua chapter 9](../v32lua/09-sound.md); the ports are in the
[assembly reference](../asmref.md#spu). The programs are in
[`examples/ch10-sound/`](examples/ch10-sound/): `sound.asm` (a jukebox: music on one channel, effects on the others),
`probe.asm` (logs what the SPU ports report while sounds play), `make_assets.py` (writes the three WAV files) and
`synth/` (one tune played as V32SYNTH notes and as a recording).

> [!NOTE]
> **How the claims were checked.** Every claim in this chapter was checked in v32sim by reading **state** (`SPU_ChannelState`, `SPU_ChannelPosition`)
> frame by frame, and by screenshots of the jukebox's channel display. What a sound is like to the ear (a comfortable volume, a pleasant pitch) is for you to judge in your own game.

## Contents

- [The SPU model](#the-spu-model)
- [Preparing sounds](#preparing-sounds)
- [Playing a sound effect](#playing-a-sound-effect)
- [Music and looping](#music-and-looping)
- [Channels](#channels)
- [Music as notes: V32SYNTH](#music-as-notes-v32synth)
- [Putting it together](#putting-it-together)

## The SPU model

The sound chip (SPU) has two kinds of object, each with its own ports and its own *selected* one, as the GPU has a selected texture and
a selected region:

| | Sounds | Channels |
|---|---|---|
| How many | up to **1024** in the cartridge (plus the BIOS's, number -1) | **16**, numbered 0 to 15 |
| What they are | the audio data and its loop settings | a player: it plays one sound at a time |
| Selected by | `SPU_SelectedSound` | `SPU_SelectedChannel` |
| Ports | `SPU_SoundLength` (read-only), `SPU_SoundPlayWithLoop`, `SPU_SoundLoopStart`, `SPU_SoundLoopEnd` | `SPU_ChannelState` (read-only), `SPU_ChannelAssignedSound`, `SPU_ChannelVolume`, `SPU_ChannelSpeed`, `SPU_ChannelLoopEnabled`, `SPU_ChannelPosition` |

Plus `SPU_GlobalVolume` (0 to 2, default 1) and `SPU_Command`. Samples are 16-bit **stereo** at 44,100 Hz, so a frame at 60 fps is 735 samples and one second of
sound is 176,400 bytes in the cartridge. All lengths and positions are counted in **samples**, as integers.

A **channel** is always in one of three states, read from `SPU_ChannelState`: **stopped** (`SPUChannelState_Stopped`, 0x40), **paused** (0x41, remembering its position)
or **playing** (0x42). The commands are `SPUCommand_PlaySelectedChannel`, `PauseSelectedChannel`, `StopSelectedChannel`, and for all channels at
once `PauseAllChannels`, `ResumeAllChannels` and `StopAllChannels` ([SPU commands](../asmref.md#spu-commands)). Play on a *paused* channel resumes it; Play on a stopped or playing one starts from the beginning. A non-looping
channel stops itself at the end of its sound.

The port rules to know (all checked against the official logic):

* **Out-of-range values never fail.** A volume above 8 is clamped to 8 (below 0 to 0), a speed above 128 to 128, positions to the sound's length;
  a number outside the valid range for `SPU_SelectedSound`, `SPU_SelectedChannel` or `SPU_ChannelAssignedSound` is ignored (the old value stays).
* **The final volume is `SPU_GlobalVolume * SPU_ChannelVolume`.** The **default channel volume is 0.5**, not 1.0: a program that never sets it plays at half
  amplitude.
* **Volume and speed are floats**: `out SPU_ChannelVolume, 0.8`. Speed 1.0 is the original pitch and tempo, 2.0 an octave higher and twice as fast, 0.5 an octave lower and half as fast:
  the sound is resampled, there is no separate "pitch".
* **`SPU_ChannelAssignedSound` only changes while the channel is stopped.** Writing it to a playing or paused channel does nothing.
* **Looping is a property of the *sound*, copied to the channel by Play** (see [Music and looping](#music-and-looping)), which has a classic pitfall.

## Preparing sounds

A cartridge sound is a `.vsnd` file made by the official **wav2vircon** from a WAV file. You never run it by hand
([chapter 5](05-build-pipeline.md#generated-build-scripts)); you name the WAV in the source, as with textures:

```asm
%sound   SND_BLIP  "assets/blip.wav"
%sound   SND_COIN  "assets/coin.wav"
%sound   SND_THEME "assets/theme.wav"
```

`SND_BLIP` and the others are constants holding the sound numbers (0, 1, 2 in the order of the directives). The generated build script runs
`wav2vircon assets/blip.wav -o obj/blip.vsnd` for each one. (A sound in another format, such as MP3 or Ogg, is converted by the community converter [MEDIAtoVIRCON](05-build-pipeline.md#other-media-formats-mediatovircon); what follows is about WAV and the stock tool.)

What the official wav2vircon (DevTools v26.11.05, by Javier Carracedo) does: it loads the WAV with SDL and **converts it to 16-bit signed stereo at 44,100 Hz**,
whatever the original (mono is duplicated to both channels; other rates are resampled), and writes the samples with a small header. Its options are `-o file` and `-r rate`
(the output sample rate; the default is the console's native 44,100; `-r 0` keeps the input's). So any WAV that SDL understands will do, but for the
best result deliver what the console uses: 44.1 kHz, 16-bit.

Three points of asset practice:

* **Size.** Four bytes per sample: the 3-second theme of this chapter (132,300 samples) is 529,244 bytes, the 0.1-second blip 17,684. A cartridge can hold up to 256 MiB of samples,
  but a download is a download: keep music short and **use looping** for length.
* **Clicks.** A sound that starts or ends at a non-zero sample clicks. The generator `make_assets.py` fades every note in and out, so that each file starts and ends at silence, and the loop
  join below is silent too. Edit sounds in an audio editor with a zero-crossing fade, not with a cut.
* **Mono is wasted.** The format is stereo; a mono source is stored twice.

`make_assets.py` (standard library only: `wave`, `struct`, `math`) writes `assets/blip.wav` (0.1 s square wave, 4,410 samples), `assets/coin.wav` (0.25 s, two rising tones, 11,025 samples) and
`assets/theme.wav` (3 s: a 0.5 s intro and a 2.5 s body meant to repeat, 132,300 samples). The three are committed, so you do not need to run it.

## Playing a sound effect

Playing a sound is: select a channel, assign the sound, set volume and speed if the defaults are not what you want, and send Play.

```asm
    out   SPU_SelectedChannel,      1               ; pick channel 1
    out   SPU_ChannelAssignedSound, SND_COIN        ; it will play this sound (channel must be stopped)
    out   SPU_ChannelVolume,        1.0
    out   SPU_ChannelSpeed,         1.0
    out   SPU_Command, SPUCommand_PlaySelectedChannel
```

The channel keeps its settings, so an effect that always plays on the same channel needs the assignment once. The sound plays **in the background**: the call returns at once and the audio is mixed while your game goes on,
735 samples per frame. Nothing in the code waits for it.

`SPU_ChannelPosition` is the read-out. **`probe.asm`** starts four channels in frame 0 and logs the state and the position of the first channels in every frame. Channel 0 plays the 4,410-sample blip once:

```sh
$ v32as --build-scripts -o obj/probe.vbin probe.asm && ./Make.sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=330 --dump=200 bin/probe.v32
```

(`--dump=200` prints 200 RAM words, one per line; the program writes states at 0x00 + 0x20 per channel + frame, and positions at 0x80 and 0xA0.) Reading them back, channel 0:

| Frame | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
|---|---|---|---|---|---|---|---|---|
| state | 0x40 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | 0x40 | 0x40 |
| position | 0 | 735 | 1470 | 2205 | 2940 | 3675 | 0 | 0 |

The state is *stopped* in frame 0 (the log is taken before the Play), then *playing* for five frames, advancing exactly **735 samples a frame**, and when the sound's 4,410 samples are used up in frame 6 the channel
**stops itself** and the position returns to 0. The same numbers came from the official console logic (`v32orun`). An effect needs no cleanup.

Because this is a state machine with a fixed rate, you can also **ask whether an effect is still playing** (`in R0, SPU_ChannelState`, compare with `SPUChannelState_Playing`), for instance to wait for a
jingle to end before starting the next screen.

> [!NOTE]
> `hw.inc` has no SPU macros (a suggestion for the library, since every program that makes sound writes these). `sound.asm` defines three small local ones: `SELECT_CHANNEL n`, `SPU_DO command` and `CHANNEL_STATE reg`, so
> the code reads `SPU_DO SPUCommand_PlaySelectedChannel` rather than a bare `out`.

## Music and looping

Music is a long sound that plays **in a loop**. A loop is defined on the **sound** by three ports:

```asm
    out   SPU_SelectedSound,     SND_THEME
    out   SPU_SoundLoopStart,    22050          ; sample where the repetition begins
    out   SPU_SoundLoopEnd,      132299         ; the last sample of the loop (inclusive); the default is length - 1
    out   SPU_SoundPlayWithLoop, 1              ; every Play of this sound loops
```

The theme is a 0.5-second intro (22,050 samples) followed by a 2.5-second body. With `LoopStart = 22050` the intro plays **once** and, when the playback reaches the end, it jumps back to
22,050 and plays the body again, forever. With the defaults (start 0), the whole file repeats, intro included. The loop points are not reset when the sound stops, so set them once, at start-up (`sound.asm` does, in `_main`).

> [!WARNING]
> **The loop flag is copied from the sound to the channel by Play.** `SPU_ChannelLoopEnabled` is the channel's *copy*, and **every Play overwrites it** with the sound's `SPU_SoundPlayWithLoop`.
> So writing `SPU_ChannelLoopEnabled` **before** Play does nothing (the flag you wrote is replaced), and a sound whose flag is 0 never loops. Either set `SPU_SoundPlayWithLoop` on the sound (best for music), or write
> `SPU_ChannelLoopEnabled` **after** Play, on the playing channel.

`probe.asm` tests all three variants at once with a 4-frame-long loop (positions 0..2939 of the theme: 2,940 samples is exactly four frames) so that the wrap is visible. Channel 1 has the flag on the sound; channel 2 writes the channel flag after Play;
channel 3 writes it **before** Play:

| Frame | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | ... | 31 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| ch 1 position (flag on the sound) | 0 | 735 | 1470 | 2205 | **1** | 736 | 1471 | 2206 | 2 | 737 | ... | 2212 |
| ch 1 state | 0x40 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | ... | 0x42 |
| ch 2 state (flag set after Play) | 0x40 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | ... | 0x42 |
| ch 3 state (flag set before Play) | 0x40 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | **0x40** | 0x40 | 0x40 | 0x40 | ... | 0x40 |

Channels 1 and 2 are still playing in frame 31, long after the 4,410-sample blip of channel 2 would have ended; channel 3, whose flag was overwritten, **stopped in frame 6 like the plain blip**. Channel 1's position
wraps at frame 4 (after 2,940 samples) and reads 1, 2, 3 ... at the same point of each lap: the position moves ahead by one sample at every wrap (the official logic gives the same numbers: `1`, `2`, `3`, `4`, `5`, `6`, `7` at
frames 4, 8, 12, ...), so the loop is one sample longer than its two points suggest. That is invisible at 44.1 kHz, and relevant only to a program that synchronises with the
loop. (A hardware detail rather than a feature; do not build on it.)

`sound.asm` is the application: a jukebox with music on **channel 0** and the loop set once. Start it, pause it, change its volume and speed:

```asm
_start_music:
    out   SPU_ChannelAssignedSound, SND_THEME   ; only accepted while the channel is stopped
    mov   R0, [MUSIC_VOL]
    out   SPU_ChannelVolume, R0
    mov   R0, [MUSIC_SPEED]
    out   SPU_ChannelSpeed, R0
    SPU_DO SPUCommand_PlaySelectedChannel       ; copies the sound's loop flag to the channel
    ret
```

The controls, in the update part of the frame: **X** starts the music if the channel is stopped and stops it otherwise; **Y** pauses a playing channel and resumes a paused one (Play on a paused channel resumes it, from where it was);
**Up/Down** step the channel volume by 0.01 per frame while held (clamped with `fmax`/`fmin` to 0..2); **Left/Right** step the speed (0.25..4, the music gets slower and lower, faster and higher).
Volume and speed are written to the channel every frame, and they work *while it plays*; `SPU_GlobalVolume` is the master control for all channels at once (a "mute" or a volume option of a settings screen).

Two useful facts: **Pause** keeps the position, **Stop** loses it (the next Play starts from 0, or from the beginning of the intro), and **StopAllChannels** is what a game does when it
leaves a level or presses Start on a pause screen. Pausing the music when the game is paused is `PauseAllChannels` / `ResumeAllChannels`, but then effects pause with it, which is what a pause usually wants.

## Channels

Sixteen channels are a pool. A game with music and a dozen effects needs a policy, and the simplest one that works is:

1. **Reserve channels for long sounds.** Music gets a fixed channel (here 0) that effects never touch, so a burst of explosions can not cut it.
2. **Effects take any free channel**: scan the others for one that is *stopped* (the SPU tells you: a one-shot effect stops itself), play on the first one found.
3. **When all are busy, steal**: pick one (the oldest, the quietest, or just in rotation) and replace its sound. A stolen channel is **stopped first**, because its assignment only changes while it is stopped.

That is `_alloc_channel` and `_play_fx` of `sound.asm`:

```asm
; _alloc_channel: out R0 = a stopped channel in 1..15 if there is one; else the next in a rotation
_alloc_channel:
    mov   R0, FIRST_FX
.scan:
    out   SPU_SelectedChannel, R0
    in    R1, SPU_ChannelState
    ieq   R1, SPUChannelState_Stopped
    jt    R1, .found                    ; a free one: it is also left selected
    iadd  R0, 1
    mov   R1, R0
    ilt   R1, 16
    jt    R1, .scan
    mov   R0, [NEXT_STEAL]              ; all 15 busy: steal in turn
    mov   R1, R0
    iadd  R1, 1
    imod  R1, 15
    mov   [NEXT_STEAL], R1
    iadd  R0, FIRST_FX
    out   SPU_SelectedChannel, R0
.found:
    ret

; _play_fx: R1 = sound, R2 = speed (float).  Plays it once on a free channel.
_play_fx:
    call  _alloc_channel
    SPU_DO SPUCommand_StopSelectedChannel       ; a stolen channel must stop before it takes a new sound
    out   SPU_ChannelAssignedSound, R1
    out   SPU_ChannelVolume, 1.0
    out   SPU_ChannelSpeed, R2
    SPU_DO SPUCommand_PlaySelectedChannel
    ...
```

The effect keys are **A**, a blip whose speed comes from the RNG ([chapter 7](07-game-loop-and-timing.md#random-numbers)) in the range 0.8 to 1.4, so repeated sounds do not all sound the same, and **B**, the coin. The row of sixteen squares at the bottom is the live
state of the channels, drawn by the loop that reads `SPU_ChannelState` for each (grey stopped, yellow paused, green playing). Press X to start the music, then tap A quickly: the squares of the blips appear and disappear
one after the other, the first square (the music) stays green.

![the jukebox: music state and position, volume and speed, and the sixteen channel squares](images/ch10-sound.png)

```sh
$ v32as --build-scripts -o obj/sound.vbin sound.asm && ./Make.sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=700 --screenshot-at=60 --screenshot-file=shot-%d.png \
         --input='X@5-7,A@20-22,A@24-26,B@28-30,Up@35-45' bin/sound.v32
```

Things to remember about the SPU in a real game:

* **Each frame the sound advances by itself**; nothing needs to be "updated" from the main loop. A game that stalls (a very long frame) still has its sound play the 735 samples of the frame.
* **Do not play a sound on every frame**: Play on a playing channel *retriggers* it from the start, so a held button that plays a footstep every frame sounds like a buzz. Play on the press, or when a timer
  ([chapter 7](07-game-loop-and-timing.md#timers-and-the-frame-counter)) allows.
* **Many of one sound** need many channels, or a deliberate cut: the allocation above gives the effect that overlaps instead of one that stutters.
* **Check the state, do not keep a "playing" flag**: the channel is the truth (it stops by itself), a flag in RAM goes out of date.
* **Reset on a game restart**: `StopAllChannels`, and the volume and speed of every channel you changed (they persist like every SPU setting).

## Music as notes: V32SYNTH

Every sound so far is samples, and samples cost 176,400 bytes a second of cartridge (16-bit stereo at 44.1 kHz, whatever
the WAV was). Most game music is a few instruments playing notes. **V32SYNTH**, a tone synth shared by all the v32 tools,
keeps it that way: a `.tone` text file holds instruments and songs written in MML, `%tone` turns it into a bank of notes
(2 words a note) plus one short looped sound per waveform, and a player of about 800 words, called once a frame, starts
those sounds on channels 4 to 15 and writes their volume (the envelope) and speed (the pitch, with vibrato and slides)
every frame. It uses nothing but the ports of this chapter: a note is Stop, assign the wave, Play, position, speed, volume.

[`examples/ch10-sound/synth/`](examples/ch10-sound/synth/) plays one tune two ways, as V32SYNTH notes and as a recording
made from the same file, and A switches between them.

### The .tone file

`tune.tone` (shortened):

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

An instrument is a waveform (`sine`, `triangle`, `nestri`, `saw`, `square`, `pulse25`, `pulse12`, `noise`, `pnoise`, or one of the soft, mellow waves `epiano`, `organ`, `strings`, `reed`, `flute`, `brass`, `marimba` and `choir`, which need v32as `20261219-dev` or later),
a volume and an envelope (`adsr=1,8,0.6,8`: up in 1 frame, down in 8 to 60%, hold, fade in 8). A channel line is MML:
`c d e f g a b` notes, `8` an eighth, `>` `<` an octave up and down, `l8` the default length, `[ ... ]2` a repeat. Each
waveform is one sound of P + 1 samples looped from 0 to P (P = 256 for the tones), so the loop period is exactly P (the
[loop length rule](#music-and-looping) again), and a note's pitch is just `SPU_ChannelSpeed`. The full format is v32as's
`docs/SYNTH.md`.

### %tone and the calls

```asm
%sound   SND_TUNE "obj/tune.wav"        ; sound 0: the waves of %tone are numbered after it

_main:
    mov   R0, _tunes_theme              ; a song: a label of the bank
    call  _synth_play
_frame:
    PRESSED R0, INP_GamepadButtonB
    jf    R0, _no_b
    mov   R0, _tunes_coin               ; an effect, over the music
    call  _synth_sfx
_no_b:
    call  _synth_update                 ; advance every voice by one frame, before the wait
    ; ... draw ...
    wait
    jmp   _frame

%include "../../lib/text.asm"
%tone tunes "tune.tone"                 ; the bank and the player: after the code, like the libraries
```

`%tone` reads the file (an error names it and the line), writes the waves as `v32synth_<wave>.wav` beside it and adds
them to the cartridge's sounds as `%sound` would, places the player and the bank where the line stands, and gives each
song, effect and instrument a label: `_tunes_theme`, `_tunes_coin`, `_tunes_lead`. The calls keep every register but R0:
`_synth_play` and `_synth_sfx` (R0 = a song or effect), `_synth_stop` (R0 = a cue, or 0 for the music),
`_synth_playing`, `_synth_volume` (R0 = 0..15) and `_synth_note` (R0 voice, R1 instrument, R2 MIDI note, R3 frames,
R4 volume). `_synth_volume_music` and `_synth_volume_sfx` (R0 = 0..15) set the two groups apart, and `_synth_volume_voice` (R0 voice 1..12, R1 0..15; needs v32as `20261220-dev` or later) one voice alone. The player keeps 247 words of RAM at 0x3F0000 (`%define V32SYNTH_RAM` before the `%tone` moves it), clear at
power-on, so there is nothing to set up.

The synth owns **channels 4 to 15**, and it selects channels as it goes: after any `_synth_*` call, select your channel
again before you touch a `SPU_Channel*` port. Keep your own sounds on channels 0 to 3; the jukebox's `_alloc_channel`,
which hands out 1 to 15, would need its range cut to 1 to 3 in a program with a `%tone`.

### The same tune, recorded

`MEDIAtoVIRCON`, which converts images and WAVs for the cartridge, also plays `.tone` files; its output is exactly what
the player makes, sample for sample:

```sh
$ MEDIAtoVIRCON -o obj/tune.wav tune.tone          # the first song, one pass: 13.72 s
$ MEDIAtoVIRCON -o tune.vsnd tune.tone             # or straight to VSND
$ MEDIAtoVIRCON --song theme --loops 2 -o long.wav tune.tone
```

`synth.asm` loops it on channel 0 with `SPU_SoundLoopStart` 0 (one pass of a looping song joins its own start). The
folder's `Makefile` makes `obj/tune.wav`, then runs `v32as --build-scripts` and `./Make.sh` (`make`; without
`MEDIAtoVIRCON`, `make MEDIA_WAV='v32tone render tune.tone theme obj/tune.wav'`).

Checked in v32sim (`--spu-trace`, rendered to audio): the cartridge's output is the same, sample for sample, whether the
synth plays or the recording does, and the same as the v32cc, v32c++, v32lua and V32BASIC versions of the example.

### What each costs

| | V32SYNTH | recorded |
|---|---|---|
| the song | 3,000 bytes of notes | 2,419,632 bytes (13.72 s) |
| the waveforms | 21,600 bytes (16,400 of it `noise`) | none |
| the cartridge, with one or the other | 32,348 bytes | about 2.42 MB |
| CPU a frame (`v32sim --frame-stats`) | about 930 cycles (0.4% of 250,000) | none: the SPU plays it |
| change tempo, instruments | edit the `.tone` | record it again |
| what it can sound like | chiptune and soft tones: the built-in waveforms | anything |

About **75 times smaller**, and a longer song adds only its notes. The price is about 900 cycles a frame and the sound
itself; a game can keep recordings for what must sound real, on channels 0 to 3.

### MIDI

`MEDIAtoVIRCON song.mid` writes `song.tone` (song `main`) from a Standard MIDI File: notes rounded to a grid (`--grid`,
16 = sixteenths), chords spread over channels (`--voices`, at most 8), and a starting instrument from each note's General
MIDI program, the drum channel as kick, snare, hat and tom. Edit it, then `%tone` it.

## Putting it together

From `examples/ch10-sound`:

```sh
$ python3 make_assets.py                  # optional: the three WAVs are committed
$ v32as --build-scripts -o obj/sound.vbin sound.asm && ./Make.sh
$ v32sim -B StandardBios.v32 bin/sound.v32
```

In a headless run, as here, the channel squares and the position counter are what you have; run it in a window with audio to hear it. Things to try:

* Move `LOOP_START` to 0 and see (and hear) the intro repeat; or give the loop an end before the last sample with `SPU_SoundLoopEnd`.
* Make effects **priority-aware**: steal the channel with the highest position (the oldest sound) rather than in rotation.
* Add a **fade-out**: lower `SPU_ChannelVolume` by a small step per frame, then Stop at 0 (the same pattern as `FADE_TO` in chapter 8).
* Play a footstep on **timer**, every 20 frames while Right is held (chapter 9 and the timers in chapter 7 together).

The sound chapter ends the *engine* half of the series. [Chapter 11](11-tutorial-pong.md) builds the first complete game with the loop, graphics, input and sound
you now have.

---

← [9. Input](09-input.md) · [Index](README.md) · [11. Tutorial: Pong](11-tutorial-pong.md) →
