#!/usr/bin/env python3
"""Writes the two assets of the ch04-build example into assets/:
   ship.png (a 32 x 32 ship on a transparent background) and
   beep.wav (a short 880 Hz beep, 44100 Hz, 16 bit, mono)."""
import math
import os
import struct
import wave

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "assets")
os.makedirs(OUT, exist_ok=True)

# a 32 x 32 ship pointing up: transparent background, so the texture's alpha is used
ship = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
d = ImageDraw.Draw(ship)
d.polygon([(16, 1), (30, 30), (16, 23), (2, 30)], fill=(255, 220, 40, 255), outline=(255, 255, 255, 255))
d.ellipse([12, 14, 20, 22], fill=(40, 120, 255, 255))
ship.save(os.path.join(OUT, "ship.png"))

# a 0.15 second beep with a short fade-out, so that it does not click
RATE = 44100
N = int(RATE * 0.15)
with wave.open(os.path.join(OUT, "beep.wav"), "wb") as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(RATE)
    frames = bytearray()
    for i in range(N):
        fade = 1.0 - i / N
        frames += struct.pack("<h", int(12000 * fade * math.sin(2 * math.pi * 880 * i / RATE)))
    w.writeframes(bytes(frames))
print("wrote", os.path.join(OUT, "ship.png"), "and", os.path.join(OUT, "beep.wav"))
