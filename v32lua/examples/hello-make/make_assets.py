#!/usr/bin/env python3
"""Writes src/assets/ship.png and src/sounds/beep.wav.

Python 3 standard library plus Pillow (pip install pillow). Run it from
this folder. The WAV is 44100 Hz, 16-bit, stereo: the format wav2vircon
expects.
"""
import math
import os
import struct
import wave

from PIL import Image, ImageDraw

os.makedirs("src/assets", exist_ok=True)
os.makedirs("src/sounds", exist_ok=True)

# --- a 32x32 ship on a transparent background ---------------------------
img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
d.polygon([(16, 1), (30, 30), (16, 23), (2, 30)],
          fill=(255, 200, 0, 255), outline=(255, 255, 255, 255))
d.ellipse([12, 14, 19, 21], fill=(0, 160, 255, 255))
img.save("src/assets/ship.png")

# --- a 0.15 second beep, 880 Hz, fading out -----------------------------
rate = 44100
frames = int(rate * 0.15)
with wave.open("src/sounds/beep.wav", "wb") as w:
    w.setnchannels(2)
    w.setsampwidth(2)
    w.setframerate(rate)
    data = bytearray()
    for i in range(frames):
        fade = 1.0 - i / frames
        s = int(12000 * fade * math.sin(2 * math.pi * 880 * i / rate))
        data += struct.pack("<hh", s, s)
    w.writeframes(bytes(data))

print("wrote src/assets/ship.png and src/sounds/beep.wav")
