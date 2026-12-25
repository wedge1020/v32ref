**English** | [Español](09-sound.es.md) | [Français](09-sound.fr.md)

# 9. Sound

The console's sound chip plays recorded sounds from the cartridge, up to 16 at once. V32BASIC names a WAV file with `SOUNDFILE`, plays it with `PLAYSOUND`, and controls the 16 channels with a handful of statements. Music and effects are WAV files, which is how most console games do it; QBasic's `PLAY` and `SOUND` are there too, as a single square wave on channel 3 (needs V32BASIC `20261221-dev` or later). The end of the chapter shows the other way, [music written as notes](#music-as-notes-v32synth) and played by V32SYNTH, for a small part of the cartridge space.

The example is [examples/ch09-sound/sound.bas](examples/ch09-sound/sound.bas): music on a channel of its own, effects on whatever channel is free, and the 16 channels drawn as boxes that light while they play. A second one, [examples/ch09-sound/synth/](examples/ch09-sound/synth/), plays the same tune as notes and as a recording.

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
- [Music as notes: V32SYNTH](#music-as-notes-v32synth)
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

## Music as notes: V32SYNTH

QBasic's `PLAY "o3 l8 c e g"` played music written as notes, in a little language called MML. V32BASIC's `PLAY` plays that too, on one voice; for instruments and several voices it has **V32SYNTH**, a small tone synth shared by all the v32 tools. You write the music in a text file, a `.tone` file, in the same kind of MML; V32BASIC turns it into a table of notes in the cartridge plus one short looped sound per waveform, and the synth plays the notes on channels 4 to 15 while your program runs. It matters because a recorded song costs a lot of cartridge (the last section has the numbers), and notes cost almost none.

The example is [examples/ch09-sound/synth/](examples/ch09-sound/synth/): one tune played two ways, as V32SYNTH notes and as a recording made from the same file, with A switching between them so that you can hear they match.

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

An **instrument** is a waveform (`sine`, `triangle`, `nestri`, `saw`, `square`, `pulse25`, `pulse12`, `noise`, `pnoise`, and from V32BASIC `20261219-dev` eight mellower ones, `epiano`, `organ`, `strings`, `reed`, `flute`, `brass`, `marimba` and `choir`), a volume and an envelope: `adsr=1,8,0.6,8` rises in 1 frame, falls in 8 to 60%, holds, and fades in 8 frames when the note ends. A **song** has up to eight channel lines played together, in MML as in `PLAY`: `c d e f g a b` are notes, `8` an eighth, `o5` an octave, `>` and `<` one up and down, `l8` the length of the notes that follow, `[ ... ]2` a repeat. A **sfx** is a short song that plays over the music. The whole format is in the V32SYNTH documents of the v32 tools (`docs/SYNTH.md` with v32cc).

### '$TONE and the SYNTH statements

```basic
'$TONE: 'tune.tone'
theme = TONE("theme")                   ' a song, effect or instrument, by name
SYNTHPLAY theme                         ' the song, on the music voices
DO
    IF PADPRESSED(BB) THEN SYNTHSFX TONE("coin")     ' an effect, over the music
    ' ... draw ...
    VSYNC                               ' the synth advances once a frame
LOOP
```

`'$TONE` reads the file when the program is translated (a mistake in it is an error that names the `.tone` file and the line) and writes the waveforms as WAV files beside it, which become cartridge sounds like any `SOUNDFILE`. `TONE("name")` gives a song, effect or instrument as a number. `SYNTHPLAY` starts a song (the one playing stops), `SYNTHSFX` an effect (several overlap), `SYNTHSTOP` stops the music, `SYNTHPLAYING` is -1 while it plays, `SYNTHVOLUME` sets the volume from 0 to 15 (`SYNTHVOLUME level, 1` for the music voices alone and `, 2` for the effects; `SYNTHVOICEVOLUME voice, level` for one voice), and `SYNTHNOTE voice, instrument, note` plays one note from the program. The synth moves on by one frame at every `VSYNC` (and `SLEEP`, `INPUT`, `END`): a loop without `VSYNC` holds the music still.

The synth uses **channels 4 to 15**. With a `'$TONE` in the program, `PLAYSOUND` with no channel picks from 0 to 3, and `STOPSOUND`, `PAUSESOUND` and `RESUMESOUND` with no channel act on those four, so your sounds and the synth's notes never meet. A sound you put on a channel yourself should be on 0 to 3 too: the example plays its recording on channel 0.

### The same tune, recorded

The recording comes from the same file. `MEDIAtoVIRCON`, the tool that converts pictures and WAV files for the cartridge, also plays `.tone` files, and what it writes is exactly what the synth plays:

```sh
$ MEDIAtoVIRCON -o obj/tune.wav tune.tone          # the first song, once round: 13.72 seconds
$ MEDIAtoVIRCON --song theme --loops 2 -o long.wav tune.tone
```

`synth.bas` names it with `SOUNDFILE("obj/tune.wav")` and plays it looped on channel 0. The folder has a `Makefile` that makes `obj/tune.wav` first and then translates and builds as usual: type `make` there. (Without `MEDIAtoVIRCON`, v32lua's `v32tone` makes the same file: `make MEDIA_WAV='v32tone render tune.tone theme obj/tune.wav'`.)

### What each costs

| | V32SYNTH | recorded |
|---|---|---|
| the song | about 3 KB of notes | 2,419,632 bytes (13.72 seconds) |
| the waveforms | 21,600 bytes | none |
| the cartridge, with one or the other | 64,240 bytes | about 2.45 MB |
| time a frame | about 2,100 cycles, 0.8% of a frame | none: the sound chip plays it |
| change the tempo or an instrument | edit the `.tone` | record it again |
| what it can sound like | the built-in waveforms: chiptune | anything |

The synth tune is about **40 times smaller**, and a longer song adds only its notes. Its price is a little time each frame and the sound itself: square waves and noise, not an orchestra. A game can have both: the synth for music and effects, a recording on channels 0 to 3 for a voice or a sound that must be real.

### From MIDI

Music made in a sequencer can come in as a MIDI file: `MEDIAtoVIRCON song.mid` writes `song.tone` (its song is called `main`), with the notes rounded to sixteenths (`--grid 32` for finer), the chords spread over channels, and a starting instrument for each part. Change the instruments to taste and `'$TONE` it.

## Making the WAV files

The console plays 16-bit sound at 44100 samples a second; `wav2vircon` takes WAV files in that format, mono or stereo. Any sound editor can export them. The examples generate theirs with a short Python script (`make_assets.py` in [examples/pong/](examples/pong/), [snake/](examples/snake/) and [scroller/](examples/scroller/)), which builds each sound from tones and noise, so that every sound can be changed by changing a number. The sounds of this chapter are the scroller's.

The cost of sound to the program is small: `PLAYSOUND` is a few writes to the sound chip, and the chip does the rest. The cost to the cartridge is size: the console keeps every sound as 16-bit stereo at 44100 samples a second, 176,400 bytes a second even when the WAV was mono, so a long piece of music is most of a cartridge. Short loops are the console's way, or [notes](#music-as-notes-v32synth): the 13.7-second song of the V32SYNTH example is 2,419,632 bytes recorded and about 3 KB as notes.

---

← [8. Input](08-input.md) · [Index](README.md) · [10. Tutorial: Pong](10-tutorial-pong.md) →
