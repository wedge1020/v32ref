#!/usr/bin/env python3
"""Generates the three test sounds used by soundtest.lua.

Only the Python 3 standard library is needed.  Every file is a 16-bit
PCM, stereo, 44100 Hz WAV, the format wav2vircon expects:

    assets/beep.wav   0.12 s  short square-ish blip (a sound effect)
    assets/coin.wav   0.25 s  two rising tones (a pickup effect)
    assets/loop.wav   1.00 s  a four-note arpeggio that loops cleanly
"""
import math
import struct
import wave

RATE = 44100


def write_wav(path, samples):
    """samples: list of floats in -1.0 .. 1.0 (mono); written as stereo."""
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(RATE)
        frames = bytearray()
        for s in samples:
            v = int(max(-1.0, min(1.0, s)) * 32000)
            frames += struct.pack("<hh", v, v)      # left, right
        w.writeframes(bytes(frames))
    print("wrote", path, len(samples), "frames")


def tone(freq, seconds, kind="sine", attack=0.005, release=0.03):
    n = int(RATE * seconds)
    out = []
    for i in range(n):
        t = i / RATE
        ph = (t * freq) % 1.0
        if kind == "square":
            s = 1.0 if ph < 0.5 else -1.0
            s *= 0.5
        else:
            s = math.sin(2 * math.pi * freq * t)
        # fade in and out so the sound starts and ends at zero (no clicks)
        env = min(1.0, t / attack, (seconds - t) / release)
        out.append(s * max(0.0, env) * 0.6)
    return out


# short blip
write_wav("assets/beep.wav", tone(880, 0.12, "square"))

# coin: two tones one after the other
write_wav("assets/coin.wav", tone(988, 0.07, "square") + tone(1319, 0.18, "square"))

# loop: four notes of 0.25 s each = exactly 1 s.  Each note starts and ends
# at zero amplitude, so the loop point is silent and does not click.
notes = [262, 330, 392, 330]
loop = []
for f in notes:
    loop += tone(f, 0.25, "sine", attack=0.01, release=0.05)
write_wav("assets/loop.wav", loop)
