#!/usr/bin/env python3
"""make_assets.py: write assets/ship.png and assets/beep.wav for the chapter 5 project.

Python 3 standard library only. Run it from this folder:  python3 make_assets.py
"""
import math
import struct
import wave
import zlib

PALETTE = {
    ".": (0, 0, 0, 0), "W": (240, 240, 240, 255), "B": (60, 120, 255, 255),
    "G": (140, 150, 170, 255), "R": (230, 50, 50, 255), "Y": (255, 220, 60, 255),
}
SHIP = [
    ".......WW.......", "......WWWW......", "......WBBW......", "......WBBW......",
    ".....WWBBWW.....", ".....WWWWWW.....", "....GWWWWWWG....", "...GGWWWWWWGG...",
    "..GGGWWWWWWGGG..", "..GGGGWWWWGGGG..", ".RGGG.WWWW.GGGR.", ".RR...GGGG...RR.",
    "......GGGG......", "................", "................", "................",
]
FLAME = {13: "......RYYR......", 14: ".......YY.......", 15: ".......RR......."}


def sprite(rows):
    """16 rows of 16 characters -> 32 rows of 32 RGBA pixels (each pixel doubled)."""
    out = []
    for row in rows:
        line = [PALETTE[c] for c in row for _ in (0, 1)]
        out += [line, line]
    return out


def write_png(path, pixels):
    height, width = len(pixels), len(pixels[0])
    raw = b"".join(b"\x00" + bytes(v for px in row for v in px) for row in pixels)

    def chunk(kind, data):
        body = kind + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)

    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def write_beep(path):
    """A 0.15 second, 880 Hz sine with a fading tail: 16-bit, 44100 Hz, mono."""
    rate, count = 44100, int(44100 * 0.15)
    frames = b"".join(
        struct.pack("<h", int(9000 * math.sin(2 * math.pi * 880 * i / rate) * (1 - i / count)))
        for i in range(count))
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(frames)


plain = sprite(SHIP)
lit = sprite([FLAME.get(i, r) for i, r in enumerate(SHIP)])
write_png("assets/ship.png", [a + b for a, b in zip(plain, lit)])
write_beep("assets/beep.wav")
print("wrote assets/ship.png and assets/beep.wav")
