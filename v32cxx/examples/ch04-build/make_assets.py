#!/usr/bin/env python3
"""make_assets.py: write assets/ship.png and assets/beep.wav for chapter 4.

Python 3 standard library only. Run it from this folder:  python3 make_assets.py

ship.png is 32 x 32 pixels with a transparent background (drawn below as 16 x 16
"pixels", each doubled); beep.wav is a 0.15 s, 880 Hz tone, 16-bit, 44100 Hz, mono,
which is the format wav2vircon takes.
"""
import math
import struct
import wave
import zlib

PALETTE = {
    ".": (0, 0, 0, 0),            # fully transparent
    "W": (240, 240, 240, 255),    # hull
    "B": (60, 120, 255, 255),     # cockpit
    "G": (140, 150, 170, 255),    # wings
    "R": (230, 50, 50, 255),      # wing tips
}

SHIP = [
    ".......WW.......",
    "......WWWW......",
    "......WBBW......",
    "......WBBW......",
    ".....WWBBWW.....",
    ".....WWWWWW.....",
    "....GWWWWWWG....",
    "...GGWWWWWWGG...",
    "..GGGWWWWWWGGG..",
    "..GGGGWWWWGGGG..",
    ".RGGG.WWWW.GGGR.",
    ".RR...GGGG...RR.",
    "......GGGG......",
    "................",
    "................",
    "................",
]


def write_png(path, pixels):
    """pixels: rows of (r, g, b, a) tuples. Writes an 8-bit RGBA PNG."""
    height, width = len(pixels), len(pixels[0])
    raw = b"".join(b"\x00" + bytes(v for px in row for v in px) for row in pixels)

    def chunk(kind, data):
        body = kind + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 9))
    png += chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


pixels = []
for row in SHIP:
    line = [PALETTE[c] for c in row for _ in (0, 1)]   # double every pixel across...
    pixels.append(line)
    pixels.append(line)                                # ...and down
write_png("assets/ship.png", pixels)
print("wrote assets/ship.png (32 x 32)")

RATE = 44100
frames = int(RATE * 0.15)
with wave.open("assets/beep.wav", "wb") as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(RATE)
    data = bytearray()
    for i in range(frames):
        fade = 1.0 - i / frames                        # fade out so it does not click
        sample = int(12000 * fade * math.sin(2 * math.pi * 880 * i / RATE))
        data += struct.pack("<h", sample)
    w.writeframes(bytes(data))
print("wrote assets/beep.wav (%d samples)" % frames)
