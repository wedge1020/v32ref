**English** | [Español](README.es.md) | [Français](README.fr.md)

# ch09-sound: the programs of chapter 9

Companion to [chapter 9, Sound](../../09-sound.md).

```sh
$ python3 make_assets.py                                                    # assets/*.wav
$ v32cc soundtest.c -o obj/soundtest.asm --rom-xml obj/soundtest.xml && ./Make.sh   # bin/soundtest.v32
$ v32orun --bios StandardBios.v32 --cart bin/soundtest.v32 -f 400 -s        # the SPU port writes
```

| File | What it shows |
|---|---|
| `make_assets.py` | writes the four WAV files: a beep, an explosion (noise), a jump (sweep) and a short looping music phrase |
| `sounds.h` | the `#sound` hints, in one header |
| `sfx.h` | the sound manager: an effect table, `sfx_play`, music with loop start and fades |
| `hud.h` | text helpers and the row of 16 channel states |
| `beep.c` | the smallest program: A plays a beep, `play_sound`'s return value |
| `channels.c` | what `play_sound` does when channels run out |
| `held.c` | the bug of playing on every frame of a press, next to the fix |
| `soundtest.c` | the sound-test cartridge (uses `pad.h` of [ch08-input](../ch08-input/)) |
| `manager.c` | `sfx.h` at work: effects on their channels, music fading in and out between scenes |
| `synth/` | V32SYNTH: `tune.tone` played as notes (`#tone`) and as a recorded VSND made by `MEDIAtoVIRCON`, switched with A; build with `make` there |

Clean with `rm -rf bin obj Make.sh Make.bat` (in `synth/`, `make clean`).
