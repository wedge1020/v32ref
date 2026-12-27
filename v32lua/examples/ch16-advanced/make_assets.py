#!/usr/bin/env python3
"""Make the two placeholder assets bios_demo.lua declares:

    assets/font.png   16x16 white texture (a BIOS build needs exactly one
                      --#texture; needs Pillow)
    assets/chime.wav  0.1 s of silence, 16-bit stereo 44100 Hz (v32lua
                      accepts a BIOS with at most one --#sound, but the
                      official packrom insists on exactly one of each)
"""
import os
import wave
from PIL import Image

here = os.path.dirname(os.path.abspath(__file__))
os.makedirs(os.path.join(here, "assets"), exist_ok=True)
Image.new("RGBA", (16, 16), (255, 255, 255, 255)).save(
    os.path.join(here, "assets", "font.png"))
print("wrote assets/font.png")

with wave.open(os.path.join(here, "assets", "chime.wav"), "wb") as w:
    w.setnchannels(2)
    w.setsampwidth(2)
    w.setframerate(44100)
    w.writeframes(bytes(4410 * 4))          # 4410 stereo frames of silence
print("wrote assets/chime.wav")
