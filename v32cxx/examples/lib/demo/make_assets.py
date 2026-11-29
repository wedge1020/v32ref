#!/usr/bin/env python3
"""Generates the demo's assets (Python 3 standard library only).

    assets/sheet.png   160 x 32:  ship (an arrow pointing up) at x = 0, then four orb frames
                                  at x = 32, 64, 96, 128; every cell is 32 x 32
    assets/blip.wav    0.10 s square blip (4,410 samples)
    assets/theme.wav   2.00 s music: 0.5 s intro + 1.5 s body; loop points 22050 .. 88199
"""
import math, struct, wave, zlib

W, H = 160, 32
pix = [[(0, 0, 0, 0)] * W for _ in range(H)]


def put(x, y, c):
    if 0 <= x < W and 0 <= y < H:
        pix[y][x] = c


def disc(cx, cy, r, c):
    for y in range(int(cy - r - 1), int(cy + r + 2)):
        for x in range(int(cx - r - 1), int(cx + r + 2)):
            if (x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2 <= r * r:
                put(x, y, c)


def poly(points, c):
    ys = [p[1] for p in points]
    for y in range(int(min(ys)), int(max(ys)) + 1):
        yy, xs = y + 0.5, []
        for i in range(len(points)):
            (ax, ay), (bx, by) = points[i], points[(i + 1) % len(points)]
            if (ay <= yy < by) or (by <= yy < ay):
                xs.append(ax + (yy - ay) * (bx - ax) / (by - ay))
        xs.sort()
        for i in range(0, len(xs) - 1, 2):
            for x in range(int(math.ceil(xs[i] - 0.5)), int(math.floor(xs[i + 1] - 0.5)) + 1):
                put(x, y, c)


def write_png(path):
    raw = bytearray()
    for row in pix:
        raw.append(0)
        for px in row:
            raw += bytes(px)

    def chunk(tag, data):
        b = tag + data
        return struct.pack(">I", len(data)) + b + struct.pack(">I", zlib.crc32(b) & 0xFFFFFFFF)

    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", W, H, 8, 6, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b""))
    print("wrote", path)


poly([(16, 2), (29, 29), (16, 22), (3, 29)], (240, 240, 240, 255))
poly([(16, 9), (21, 22), (16, 20), (11, 22)], (220, 60, 60, 255))
for i, r in enumerate((8, 11, 14, 11)):
    cx, cy = 32 + i * 32 + 16, 16
    disc(cx, cy, r, (20, 60, 160, 255))
    disc(cx, cy, r - 1, (60, 140, 255, 255))
    disc(cx - 3, cy - 3, r / 2.5, (170, 220, 255, 255))
write_png("assets/sheet.png")

RATE = 44100


def write_wav(path, samples):
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<hh", int(max(-1, min(1, s)) * 30000),
                                            int(max(-1, min(1, s)) * 30000)) for s in samples))
    print("wrote", path, len(samples), "samples")


def tone(freq, seconds, kind="sine", attack=0.005, release=0.03, gain=0.6):
    out = []
    for i in range(int(RATE * seconds)):
        t = i / RATE
        ph = (t * freq) % 1.0
        s = (0.5 if ph < 0.5 else -0.5) if kind == "square" else math.sin(2 * math.pi * freq * t)
        out.append(s * max(0.0, min(1.0, t / attack, (seconds - t) / release)) * gain)
    return out


write_wav("assets/blip.wav", tone(880, 0.10, "square"))
theme = tone(262, 0.25, "sine", 0.01, 0.05) + tone(330, 0.25, "sine", 0.01, 0.05)
for f in (392, 330, 262, 330, 392, 440):
    theme += tone(f, 0.25, "sine", 0.01, 0.05)
write_wav("assets/theme.wav", theme)
assert len(theme) == 88200
