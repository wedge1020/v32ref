#!/usr/bin/env python3
"""Generate the three sound effects used by pong.lua.

Python standard library only.  Run it from anywhere:

    python3 make_assets.py

It writes assets/paddle.wav, assets/wall.wav and assets/score.wav.
Vircon32's wav2vircon wants 16-bit stereo at 44100 Hz, so that is what
we write.
"""
import math
import os
import struct
import wave

RATE = 44100
HERE = os.path.dirname(os.path.abspath(__file__))


def tone(freq_start, freq_end, seconds, volume=0.45, square=True):
    """A short beep whose pitch slides from freq_start to freq_end and
    whose volume fades out linearly.  Returns a list of float samples."""
    n = int(RATE * seconds)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / n
        freq = freq_start + (freq_end - freq_start) * t
        phase += freq / RATE
        s = math.sin(2 * math.pi * phase)
        if square:
            s = 1.0 if s >= 0 else -1.0
        out.append(s * volume * (1.0 - t))
    return out


def write_wav(name, samples):
    path = os.path.join(HERE, "assets", name)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, "wb") as w:
        w.setnchannels(2)          # stereo
        w.setsampwidth(2)          # 16 bit
        w.setframerate(RATE)       # 44100 Hz
        frames = bytearray()
        for s in samples:
            v = int(max(-1.0, min(1.0, s)) * 32767)
            frames += struct.pack("<hh", v, v)   # same sample left and right
        w.writeframes(bytes(frames))
    print("wrote", path, len(samples), "samples")


if __name__ == "__main__":
    write_wav("paddle.wav", tone(880, 880, 0.07))             # high blip
    write_wav("wall.wav", tone(440, 440, 0.05))               # lower blip
    write_wav("score.wav", tone(660, 165, 0.45, square=False))  # falling tone
