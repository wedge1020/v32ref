#!/usr/bin/env python3
"""make_assets.py: the placeholders a BIOS definition needs (exactly one texture and one sound).

Writes assets/texture.png (16 x 16, opaque grey) and assets/silence.wav (0.1 s of silence,
16-bit 44100 Hz mono). Python 3, standard library only."""
import os, struct, wave, zlib

os.makedirs("assets", exist_ok=True)

def png(path, w, h, rgba):
    raw = b"".join(b"\x00" + bytes(rgba) * w for _ in range(h))
    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    data = (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))
    open(path, "wb").write(data)

png("assets/texture.png", 16, 16, (128, 128, 128, 255))
with wave.open("assets/silence.wav", "wb") as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(44100)
    w.writeframes(b"\x00\x00" * 4410)
print("wrote assets/texture.png and assets/silence.wav")
