#!/usr/bin/env python3
"""Writes the four sounds of the ch09-sound examples into assets/ (44100 Hz, 16 bit WAV):

   beep.wav       0.15 s, 880 Hz sine with a fade-out, mono: the "menu blip"
   explosion.wav  0.70 s, low-passed noise with a falling cutoff and a fast decay, mono
   jump.wav       0.25 s, a square-ish sweep rising from 300 Hz to 900 Hz, mono
   music.wav      a short stereo phrase made of notes: a one-beat intro (an arpeggio going up)
                  and a 3.2 s body that is meant to loop (bass on the left, melody on the right).
                  The body starts at sample INTRO_SAMPLES and every note has faded out by the
                  end, so that the join of the loop does not click.

The loop points the program needs are printed at the end."""
import math
import os
import wave

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "assets")
os.makedirs(OUT, exist_ok=True)

RATE = 44100


def write_wav(name, data):
    """data: float array in -1..1, shape (n,) for mono or (n, 2) for stereo"""
    data = np.asarray(data, dtype=np.float64)
    channels = 1 if data.ndim == 1 else 2
    pcm = np.clip(data, -1.0, 1.0)
    pcm = (pcm * 32767).astype("<i2")
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setnchannels(channels)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(pcm.tobytes())
    print("wrote assets/%s: %d samples, %d channel(s)" % (name, len(data), channels))


def t_axis(seconds):
    return np.arange(int(RATE * seconds)) / RATE


# ---------------------------------------------------------------- beep
t = t_axis(0.15)
beep = 0.40 * np.sin(2 * math.pi * 880 * t) * (1.0 - t / 0.15)
write_wav("beep.wav", beep)

# ---------------------------------------------------------------- explosion
rng = np.random.default_rng(32)          # a fixed seed: the same file every time
n = int(RATE * 0.70)
noise = rng.uniform(-1.0, 1.0, n)
out = np.zeros(n)
state = 0.0
for i in range(n):
    # a one-pole low-pass whose cutoff falls: bright at the start, a rumble at the end
    k = 0.60 * (1.0 - i / n) ** 2 + 0.02
    state += k * (noise[i] - state)
    out[i] = state
t = t_axis(0.70)
envelope = np.exp(-5.0 * t) * np.minimum(1.0, t / 0.004)      # 4 ms attack, then a fast decay
explosion = out * envelope
explosion = 0.9 * explosion / np.max(np.abs(explosion))
explosion[-400:] *= np.linspace(1.0, 0.0, 400)
write_wav("explosion.wav", explosion)

# ---------------------------------------------------------------- jump
t = t_axis(0.25)
freq = 300.0 + 600.0 * (t / 0.25) ** 1.5
phase = 2 * math.pi * np.cumsum(freq) / RATE
wave_ = np.sin(phase) + 0.35 * np.sin(3 * phase)                # a little of the 3rd harmonic
jump = 0.30 * wave_ * np.minimum(1.0, t / 0.01) * (1.0 - t / 0.25)
write_wav("jump.wav", jump)

# ---------------------------------------------------------------- music
NOTE = 0.40                                  # seconds per note (150 beats per minute)
FREQ = {"C3": 130.81, "G2": 98.00, "A2": 110.00, "F2": 87.31,
        "C4": 261.63, "D4": 293.66, "E4": 329.63, "F4": 349.23, "G4": 392.00,
        "A4": 440.00, "B4": 493.88, "C5": 523.25, "E5": 659.25}


def tone(freq, seconds, kind="sine", decay=3.0):
    t = t_axis(seconds)
    ph = 2 * math.pi * freq * t
    if kind == "sine":
        w = np.sin(ph) + 0.25 * np.sin(2 * ph)
    else:                                    # a soft square: odd harmonics
        w = np.sin(ph) + np.sin(3 * ph) / 3 + np.sin(5 * ph) / 5
    attack = np.minimum(1.0, t / 0.01)
    release = np.minimum(1.0, (seconds - t) / 0.03)           # to zero before the next note
    return w * attack * release * np.exp(-decay * t)


def place(buf, start_seconds, samples, gain_l, gain_r):
    i = int(RATE * start_seconds)
    buf[i:i + len(samples), 0] += gain_l * samples
    buf[i:i + len(samples), 1] += gain_r * samples


intro_notes = ["C4", "E4", "G4", "C5"]                       # one note per 0.1 s: an arpeggio going up
INTRO = 0.4
body_melody = ["E4", "G4", "A4", "G4", "E4", "D4", "C4", "D4"]
body_bass = ["C3", "C3", "F2", "F2", "A2", "A2", "G2", "G2"]
BODY = NOTE * len(body_melody)                               # 3.2 s

music = np.zeros((int(RATE * (INTRO + BODY)), 2))
for k, name in enumerate(intro_notes):
    place(music, 0.1 * k, tone(FREQ[name], 0.1, "sine", 2.0), 0.35, 0.35)
for k in range(len(body_melody)):
    start = INTRO + NOTE * k
    place(music, start, tone(FREQ[body_melody[k]], NOTE, "sine", 3.0), 0.12, 0.38)    # melody: right
    place(music, start, tone(FREQ[body_bass[k]], NOTE, "square", 1.5), 0.30, 0.10)    # bass: left
music = 0.8 * music / np.max(np.abs(music))
write_wav("music.wav", music)

intro_samples = int(RATE * INTRO)
total = len(music)
print()
print("music.wav: intro = %d samples, body = %d samples, total = %d" % (intro_samples, total - intro_samples, total))
print("loop start = %d, loop end = %d (the last sample)" % (intro_samples, total - 1))
