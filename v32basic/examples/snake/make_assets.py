#!/usr/bin/env python3
"""Writes the assets of the Snake tutorial (chapter 11) into assets/:

   snake.png  128 x 64  the one texture of the game. Most of it is white, so that the multiply colour paints it:
                        (0, 0)   the head, 20 x 20, facing right, with two dark eyes
                        (24, 0)  a body segment, 20 x 20, a rounded square
                        (48, 0)  the tail, 20 x 20, wide at the left and tapering to a point at the right
                        (72, 0)  the food, 20 x 20: a red apple with a green leaf (coloured: draw it with white)
                        (96, 0)  one white pixel, stretched into rectangles
                        (0, 24)  the head of a dead snake, 20 x 20, with crossed eyes
   eat.wav     0.13 s   two rising blips: the snake eats
   turn.wav    0.03 s   a tiny tick: a turn (and a letter changing on the name screen)
   die.wav     0.70 s   a falling growl: the snake dies
   hiscore.wav 0.90 s   a rising arpeggio with a bright tail: a new high score
(44100 Hz, 16 bit, mono WAV.) The files are committed; run this script only to regenerate them."""
import math
import os
import wave

import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "assets")
os.makedirs(OUT, exist_ok=True)
RATE = 44100

# ---------------------------------------------------------------------------------------- the texture

W = (255, 255, 255, 255)
sheet = Image.new("RGBA", (128, 64), (0, 0, 0, 0))
d = ImageDraw.Draw(sheet)


def rounded(x0, y0, size, inset, radius, fill):
    d.rounded_rectangle([x0 + inset, y0 + inset, x0 + size - 1 - inset, y0 + size - 1 - inset], radius=radius, fill=fill)


# the head: a rounded square, white, with two dark eyes on the right (it faces right)
rounded(0, 0, 20, 0, 6, W)
for ey in (4, 13):
    d.rectangle([12, ey, 15, ey + 3], fill=(20, 20, 20, 255))
    d.point([(15, ey + 1)], fill=(255, 255, 255, 255))                   # a glint

# a body segment: a rounded square, a little smaller than the cell so that segments read as a chain,
# with a lighter core
rounded(24, 0, 20, 1, 5, (215, 215, 215, 255))
rounded(24, 0, 20, 4, 3, W)

# the tail: wide at the left (where it joins the body) and a point at the right
d.polygon([(48, 1), (59, 1), (68 - 1, 9), (68 - 1, 10), (59, 18), (48, 18)], fill=(215, 215, 215, 255))
d.polygon([(48, 5), (58, 5), (64, 9), (64, 10), (58, 14), (48, 14)], fill=W)

# the food: a red apple with a green leaf and a highlight
d.ellipse([74, 5, 89, 19], fill=(214, 40, 40, 255))
d.ellipse([77, 7, 80, 10], fill=(255, 150, 140, 255))
d.polygon([(82, 5), (88, 1), (89, 4), (84, 6)], fill=(60, 170, 60, 255))
d.line([(81, 5), (82, 2)], fill=(110, 70, 30, 255), width=1)

# one white pixel
d.point([(96, 0)], fill=W)

# the dead head: as the head, with crossed eyes
rounded(0, 24, 20, 0, 6, W)
for ey in (4, 13):
    d.line([(12, 24 + ey), (16, 24 + ey + 4)], fill=(20, 20, 20, 255))
    d.line([(16, 24 + ey), (12, 24 + ey + 4)], fill=(20, 20, 20, 255))

sheet.save(os.path.join(OUT, "snake.png"))
print("wrote assets/snake.png: 128 x 64")

# ---------------------------------------------------------------------------------------- the sounds


def write_wav(name, data):
    pcm = (np.clip(np.asarray(data, dtype=np.float64), -1.0, 1.0) * 32767).astype("<i2")
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(pcm.tobytes())
    print("wrote assets/%s: %d samples" % (name, len(pcm)))


def t_axis(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def square(freq, t, soft=0.0):
    """A square wave, softened by mixing in a sine (soft = 0 pure square, 1 pure sine)."""
    s = np.sign(np.sin(2 * math.pi * freq * t))
    return (1 - soft) * s + soft * np.sin(2 * math.pi * freq * t)


# eat: two blips, the second a fifth higher
t = t_axis(0.13)
tone = np.where(t < 0.06, square(520, t, 0.4), square(780, t, 0.4))
local = np.where(t < 0.06, t, t - 0.06)
write_wav("eat.wav", 0.32 * tone * np.exp(-local * 22) * np.minimum(1, local / 0.002))

# turn: a very short tick
t = t_axis(0.03)
write_wav("turn.wav", 0.22 * np.sin(2 * math.pi * 900 * t) * np.exp(-t * 90) * np.minimum(1, t / 0.001))

# die: a sawtooth sliding down from 420 Hz to 70 Hz, decaying
t = t_axis(0.70)
freq = 420 * np.exp(-t * 2.6)
phase = 2 * math.pi * np.cumsum(freq) / RATE
saw = 2 * ((phase / (2 * math.pi)) % 1.0) - 1
write_wav("die.wav", 0.34 * (0.7 * saw + 0.3 * np.sin(phase)) * np.exp(-t * 3.2) * np.minimum(1, t / 0.004))

# hiscore: C5 E5 G5 C6, rising, the last one held
t = t_axis(0.90)
out = np.zeros_like(t)
for i, f in enumerate([523.25, 659.25, 783.99, 1046.50]):
    start = i * 0.11
    local = np.clip(t - start, 0, None)
    env = np.where(t >= start, np.exp(-local * (7 if i < 3 else 3.5)) * np.minimum(1, local / 0.004), 0)
    out += env * square(f, t, 0.5)
out = 0.28 * out / max(1.0, np.max(np.abs(out)))
out[-500:] *= np.linspace(1, 0, 500)
write_wav("hiscore.wav", out)
