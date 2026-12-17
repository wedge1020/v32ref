#!/usr/bin/env python3
"""Writes the assets of the Pong tutorial (chapter 10) into assets/:

   pong.png   320 x 128  the one texture of the game, all white so that the multiply colour paints it:
                         (0, 0)    a paddle, 12 x 72, with a lighter core
                         (16, 0)   the ball, 16 x 16, a soft-edged disc
                         (40, 0)   a net segment, 4 x 16
                         (48, 0)   a 1 x 1 white pixel, stretched into rectangles (walls, flashes, dimming)
                         (n*32, 80) the digit n, 32 x 48, for n = 0 to 9: the score
   hit.wav    0.09 s  a short square-ish blip at 660 Hz: the ball meets a paddle
   wall.wav   0.08 s  a lower, duller blip at 330 Hz: the ball meets a wall
   point.wav  0.40 s  two falling tones: a point is scored
   over.wav   1.00 s  a falling arpeggio with a long tail: the match is over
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

sheet = Image.new("RGBA", (320, 128), (0, 0, 0, 0))
d = ImageDraw.Draw(sheet)

# the paddle: white, a little darker at the two long edges so that it reads as a bar with some depth
for x in range(12):
    shade = 255 if 2 <= x <= 9 else 205
    d.line([(x, 0), (x, 71)], fill=(shade, shade, shade, 255))
d.point([(0, 0), (11, 0), (0, 71), (11, 71)], fill=(0, 0, 0, 0))       # rounded corners

# the ball: a disc drawn at 8 times the size and shrunk, for a soft edge
big = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
ImageDraw.Draw(big).ellipse([8, 8, 119, 119], fill=(255, 255, 255, 255))
sheet.paste(big.resize((16, 16), Image.LANCZOS), (16, 0))

# a net segment and the one-pixel region
d.rectangle([40, 0, 43, 15], fill=(255, 255, 255, 255))
d.point([(48, 0)], fill=(255, 255, 255, 255))

# digits: seven segments of 6 pixels, in a cell of 32 x 48 (a, b, c, d, e, f, g as on a calculator)
SEGMENTS = {
    "a": (6, 0, 25, 5), "b": (26, 4, 31, 22), "c": (26, 25, 31, 43), "d": (6, 42, 25, 47),
    "e": (0, 25, 5, 43), "f": (0, 4, 5, 22), "g": (6, 21, 25, 26),
}
DIGITS = ["abcdef", "bc", "abged", "abgcd", "fgbc", "afgcd", "afgedc", "abc", "abcdefg", "abcdfg"]
for n, on in enumerate(DIGITS):
    for s in on:
        x0, y0, x1, y1 = SEGMENTS[s]
        d.rectangle([n * 32 + x0, 80 + y0, n * 32 + x1, 80 + y1], fill=(255, 255, 255, 255))
sheet.save(os.path.join(OUT, "pong.png"))
print("wrote assets/pong.png: 320 x 128")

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


t = t_axis(0.09)
write_wav("hit.wav", 0.35 * square(660, t, 0.3) * np.exp(-t * 28) * np.minimum(1, t / 0.002))

t = t_axis(0.08)
write_wav("wall.wav", 0.40 * np.sin(2 * math.pi * 330 * t) * np.exp(-t * 35) * np.minimum(1, t / 0.002))

t = t_axis(0.40)
tone = np.where(t < 0.18, square(440, t, 0.3), square(294, t, 0.3))
local = np.where(t < 0.18, t, t - 0.18)
write_wav("point.wav", 0.30 * tone * np.exp(-local * 9) * np.minimum(1, local / 0.003))

t = t_axis(1.00)
out = np.zeros_like(t)
for i, f in enumerate([523.25, 392.00, 329.63, 261.63]):       # C5 G4 E4 C4: falling
    start = i * 0.18
    local = np.clip(t - start, 0, None)
    env = np.where(t >= start, np.exp(-local * (6 if i < 3 else 3)) * np.minimum(1, local / 0.004), 0)
    out += env * square(f, t, 0.4)
out = 0.25 * out / max(1.0, np.max(np.abs(out)))
out[-500:] *= np.linspace(1, 0, 500)
write_wav("over.wav", out)
