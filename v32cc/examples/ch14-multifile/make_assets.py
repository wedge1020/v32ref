#!/usr/bin/env python3
"""Writes the two assets of the Catch example (chapter 14) into assets/:

   sheet.png  128 x 32   four cells of 32 x 32:
                         cell 0  the ship (a small pointed craft)
                         cell 1  a star
                         cell 2  a life (a small ship, dimmer)
                         cell 3  a solid white square, stretched into rectangles by sprite_rect()
   catch.wav  0.12 s     a short rising blip: a star is caught
(44100 Hz, 16 bit, mono WAV.) The files are committed; run this script only to regenerate them."""
import math
import os
import struct
import wave

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "assets")
os.makedirs(OUT, exist_ok=True)

sheet = Image.new("RGBA", (128, 32), (0, 0, 0, 0))
d = ImageDraw.Draw(sheet)

# cell 0: the ship, pointing up
d.polygon([(16, 3), (28, 27), (16, 22), (4, 27)], fill=(90, 200, 255, 255), outline=(220, 245, 255, 255))
d.polygon([(16, 10), (20, 20), (16, 18), (12, 20)], fill=(20, 60, 120, 255))

# cell 1: a five-pointed star
cx, cy = 32 + 16, 16
pts = []
for k in range(10):
    r = 13 if k % 2 == 0 else 5.5
    a = -math.pi / 2 + k * math.pi / 5
    pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
d.polygon(pts, fill=(255, 220, 60, 255), outline=(255, 250, 190, 255))

# cell 2: a life, the ship again but small and dim
d.polygon([(64 + 16, 9), (64 + 24, 24), (64 + 16, 20), (64 + 8, 24)], fill=(60, 140, 190, 255))

# cell 3: solid white
d.rectangle([96, 0, 127, 31], fill=(255, 255, 255, 255))

sheet.save(os.path.join(OUT, "sheet.png"))
print("wrote assets/sheet.png: 128 x 32")

rate = 44100
frames = []
n = int(rate * 0.12)
for i in range(n):
    t = i / rate
    freq = 700 + 900 * t / 0.12
    env = 1.0 - i / n
    frames.append(int(14000 * env * math.sin(2 * math.pi * freq * t)))
with wave.open(os.path.join(OUT, "catch.wav"), "wb") as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(rate)
    w.writeframes(b"".join(struct.pack("<h", s) for s in frames))
print("wrote assets/catch.wav: 0.12 s")
