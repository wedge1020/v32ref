# 9. Sound

The console's sound chip plays recorded sounds from the cartridge, up to 16 at once. V32BASIC names a WAV file with `SOUNDFILE`, plays it with `PLAYSOUND`, and controls the 16 channels with a handful of statements. QBasic's `PLAY` and `SOUND` are not there: music and effects are WAV files, which is how every console game does it.

The example is [examples/ch09-sound/sound.bas](examples/ch09-sound/sound.bas): music on a channel of its own, effects on whatever channel is free, and the 16 channels drawn as boxes that light while they play.

![A line of controls, the volume at 100%, and sixteen boxes numbered 0 to 15: box 0 green (an effect playing), box 15 amber (the music, paused)](images/ch09-sound.png)

## Contents

- [Sound files](#sound-files)
- [Playing a sound](#playing-a-sound)
- [Channels](#channels)
  - [Effects on any free channel](#effects-on-any-free-channel)
  - [A channel of its own](#a-channel-of-its-own)
- [Music](#music)
- [Pause, resume, stop](#pause-resume-stop)
- [Volume and speed](#volume-and-speed)
- [What a channel is doing](#what-a-channel-is-doing)
- [Small touches](#small-touches)
- [Making the WAV files](#making-the-wav-files)

## Sound files

```basic
CONST SNDTHEME = SOUNDFILE("assets/theme.wav")      ' sounds are numbered in the order they are named:
CONST SNDSHOOT = SOUNDFILE("assets/shoot.wav")      ' 0, 1, 2
CONST SNDBOOM = SOUNDFILE("assets/boom.wav")
```

`SOUNDFILE("file.wav")` puts the sound into the cartridge and is its number, fixed when the program is translated, like `TEXTURE`: the first file named is 0. A cartridge can carry 1024 sounds. The build converts each WAV into a `.vsnd` ([chapter 4](04-the-build-pipeline.md#the-cartridge-definition)). The number -1 is the console's own beep, which `BEEP` plays.

## Playing a sound

`PLAYSOUND snd[, channel][, volume][, speed][, loop]` starts a sound from its beginning. Everything after the sound can be left out, or left empty between commas:

```basic
PLAYSOUND SNDSHOOT                          ' on a free channel, as recorded
PLAYSOUND SNDSHOOT, , .4                    ' a free channel, at 40% volume
PLAYSOUND SNDTHEME, MUSIC, .7, 1, 1         ' channel 15, 70% volume, normal speed, looping
```

| Argument | Default | Meaning |
|---|---|---|
| `channel` | the first stopped channel | 0 to 15; -1 is the same as leaving it out |
| `volume` | 1 | 0 is silent, 1 as recorded, 2 twice as loud |
| `speed` | 1 | 2 is twice as fast and an octave higher, 0.5 half as fast and an octave lower |
| `loop` | 0 | non-zero: start again at the end, until stopped |

`PLAYSOUND` returns at once; the sound plays while the game goes on.

## Channels

A channel plays one sound at a time. There are 16, numbered 0 to 15.

### Effects on any free channel

With no channel, `PLAYSOUND` takes the first channel that is stopped. Short effects that may overlap (shots, explosions) work this way: two shots in quick succession play on two channels, both heard to the end. If all 16 are busy, the sound is not played, which in practice means a noisy moment loses one effect that nobody would have heard.

### A channel of its own

With a channel, the sound plays there, and whatever was playing on it stops first. That is the right choice for:

- **Music**, which should never be cut by an effect: give it a channel and keep effects off it.
- **Effects that should restart rather than pile up**: a paddle hit in Pong, played on its own channel, cuts the previous hit off. Twenty hits in a long rally are then one sound at a time, not twenty.

Pong gives each kind of effect a channel; Snake gives "eat", "turn" and the two events each one:

```basic
CONST CHHIT = 0, CHWALL = 1, CHSCORE = 2
...
PLAYSOUND SNDHIT, CHHIT, .7, 1 + .06 * RandomSigned!
```

## Music

Music is a WAV that loops, on a channel of its own:

```basic
CONST MUSIC = 15                    ' the music's own channel: effects never take it while it plays
PLAYSOUND SNDTHEME, MUSIC, .7, 1, 1             ' channel 15, volume 0.7, speed 1, loop
```

Effects without a channel take the first *stopped* channel, counting from 0, so the music's channel is safe from them while it plays or is paused. Using the last channel keeps the music out of their way even then. A loop starts again from the first sample, so a music file should be cut so that its end flows into its start.

## Pause, resume, stop

| Statement | One channel | No channel: all 16 |
|---|---|---|
| `PAUSESOUND [ch]` | holds it where it is | holds everything |
| `RESUMESOUND [ch]` | goes on from there | resumes everything paused |
| `STOPSOUND [ch]` | stops it; it is free again | silence |

A game's pause screen pauses the music and resumes it, rather than stopping it, so that it goes on from the same note:

```basic
IF PADPRESSED(BX) THEN
    IF SOUNDSTATE(MUSIC) = 2 THEN PAUSESOUND MUSIC ELSE RESUMESOUND MUSIC
END IF
```

## Volume and speed

- `SOUNDVOLUME v` sets the volume of everything, 0 to 2 (a game's volume setting). `SOUNDVOLUME v, ch` sets one channel's, which is how music fades out: lower it a little every frame.
- `SOUNDSPEED s, ch` changes a channel's speed while it plays: an engine that rises with the speed of a car, or music that speeds up in the last ten seconds.

The example's L and R buttons change the volume of everything in steps of 10%:

```basic
IF PADPRESSED(BL) AND volume! > .1 THEN volume! = volume! - .1: SOUNDVOLUME volume!
IF PADPRESSED(BR) AND volume! < 2 THEN volume! = volume! + .1: SOUNDVOLUME volume!
```

## What a channel is doing

`SOUNDSTATE(ch)` is 0 when the channel is stopped, 1 when paused, 2 when playing. A sound that has finished (and does not loop) is stopped. The example draws the 16 states as boxes:

```basic
FOR ch = 0 TO 15
    SELECT CASE SOUNDSTATE(ch)          ' 0 stopped, 1 paused, 2 playing
    CASE 0: c = colStopped
    CASE 1: c = colPaused
    CASE ELSE: c = colPlaying
    END SELECT
    LINE (20 + ch * 38, 120)-(20 + ch * 38 + 32, 160), c, BF
NEXT
```

A game uses it to wait for a sound ("the fanfare has finished: show the menu") or to avoid starting the same thing twice.

## Small touches

The same effect heard twenty times sounds mechanical. Playing it a little faster or slower each time, by a few percent, makes it sound like twenty different hits:

```basic
' a random number from -1 to 1
FUNCTION RandomSigned!
    RandomSigned! = RND * 2 - 1
END FUNCTION

PLAYSOUND SNDBOOM, , .6, .8 + RND * .4              ' 80% to 120% speed
PLAYSOUND SNDHIT, CHHIT, .7, 1 + .06 * RandomSigned!  ' within 6%
```

Keep effects quieter than 1 (most of the games use 0.4 to 0.8), so that several at once do not clip, and the music a little quieter still.

## Making the WAV files

The console plays 16-bit sound at 44100 samples a second; `wav2vircon` takes WAV files in that format, mono or stereo. Any sound editor can export them. The examples generate theirs with a short Python script (`make_assets.py` in [examples/pong/](examples/pong/), [snake/](examples/snake/) and [scroller/](examples/scroller/)), which builds each sound from tones and noise, so that every sound can be changed by changing a number. The sounds of this chapter are the scroller's.

The cost of sound to the program is small: `PLAYSOUND` is a few writes to the sound chip, and the chip does the rest. The cost to the cartridge is size: a second of 16-bit sound at 44100 Hz is 88 KB in mono, so a long piece of music is most of a cartridge. Short loops are the console's way.

---

← [8. Input](08-input.md) · [Index](README.md) · [10. Tutorial: Pong](10-tutorial-pong.md) →
