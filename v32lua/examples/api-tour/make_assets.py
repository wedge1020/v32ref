#!/usr/bin/env python3
"""Generate the tiny placeholder assets for api_tour.lua.

Needs Python 3 and Pillow.  Writes:
  assets/sheet.png   64x32 texture: three 16x16 tiles / sprites
  assets/blip.wav    short 44100 Hz 16-bit stereo beep
  assets/loop.wav    half a second of a quiet two-note loop
  assets/level.csv   a 20 x 12 tile map (0 = empty, 1/2 = region ids)
"""
import math
import struct
import wave
from pathlib import Path

from PIL import Image, ImageDraw

out = Path(__file__).parent / "assets"
out.mkdir(exist_ok=True)

# --- texture: region 0 = ship, 1 = wall, 2 = floor -----------------------
img = Image.new("RGBA", (64, 32), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
d.polygon([(8, 0), (15, 15), (8, 11), (0, 15)], fill=(255, 220, 64, 255))
d.rectangle([16, 0, 31, 15], fill=(90, 90, 140, 255), outline=(200, 200, 255, 255))
d.rectangle([32, 0, 47, 15], fill=(40, 70, 40, 255), outline=(70, 120, 70, 255))
img.save(out / "sheet.png")


# --- sounds: 44100 Hz, 16-bit, stereo (what wav2vircon expects) -----------
def write_wav(name, notes, seconds):
    rate = 44100
    with wave.open(str(out / name), "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(rate)
        frames = bytearray()
        total = int(rate * seconds)
        for i in range(total):
            freq = notes[int(i * len(notes) / total)]
            env = 1.0 - i / total
            v = int(9000 * env * math.sin(2 * math.pi * freq * i / rate))
            frames += struct.pack("<hh", v, v)
        w.writeframes(bytes(frames))


write_wav("blip.wav", [880], 0.12)
write_wav("loop.wav", [220, 330], 0.5)

# --- tile map: border of walls, floor inside ------------------------------
rows = []
for y in range(12):
    row = []
    for x in range(20):
        edge = x in (0, 19) or y in (0, 11)
        row.append(1 if edge else (2 if (x + y) % 5 == 0 else 0))
    rows.append(",".join(str(v) for v in row))
(out / "level.csv").write_text("\n".join(rows) + "\n")
