#!/usr/bin/env python3
"""Generates the sounds of chapter 12 (Python 3 standard library only).

Every file is 16-bit PCM, stereo, 44100 Hz, the format wav2vircon takes:

    assets/blip.wav    0.10 s   a square-wave blip (4,410 samples): a short effect
    assets/coin.wav    0.25 s   two rising tones (11,025 samples): a pick-up effect
    assets/long.wav    1.50 s   a falling sweep (66,150 samples): an effect that occupies
                                its channel long enough to see the channel pool fill up
    assets/theme.wav   3.00 s   music: a 0.5 s intro, then a 2.5 s body meant to repeat
                                (132,300 samples).  Loop points: start 22050, end 132299.

Every note fades in and out, so files start, end and join at silence: no clicks.
"""
import math
import struct
import wave

RATE = 44100


def write_wav(path, samples):
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(RATE)
        frames = bytearray()
        for s in samples:
            v = int(max(-1.0, min(1.0, s)) * 30000)
            frames += struct.pack("<hh", v, v)
        w.writeframes(bytes(frames))
    print("wrote", path, len(samples), "samples")


def tone(freq, seconds, kind="sine", attack=0.005, release=0.03, gain=0.6):
    out = []
    for i in range(int(RATE * seconds)):
        t = i / RATE
        ph = (t * freq) % 1.0
        s = (0.5 if ph < 0.5 else -0.5) if kind == "square" else math.sin(2 * math.pi * freq * t)
        out.append(s * max(0.0, min(1.0, t / attack, (seconds - t) / release)) * gain)
    return out


def sweep(f0, f1, seconds, gain=0.5):
    out, phase, n = [], 0.0, int(RATE * seconds)
    for i in range(n):
        t = i / n
        phase += 2 * math.pi * (f0 + (f1 - f0) * t) / RATE
        out.append(math.sin(phase) * min(1.0, i / 200, (n - i) / 2000) * gain)
    return out


write_wav("assets/blip.wav", tone(880, 0.10, "square"))
write_wav("assets/coin.wav", tone(988, 0.07, "square") + tone(1319, 0.18, "square"))
write_wav("assets/long.wav", sweep(900, 200, 1.5))
intro = tone(262, 0.25, "sine", 0.01, 0.05) + tone(330, 0.25, "sine", 0.01, 0.05)
body = []
for f in (392, 330, 262, 330, 392, 440, 392, 330, 294, 330):
    body += tone(f, 0.25, "sine", 0.01, 0.05)
write_wav("assets/theme.wav", intro + body)
assert len(intro) == 22050 and len(intro + body) == 132300
