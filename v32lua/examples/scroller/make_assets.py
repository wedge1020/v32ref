#!/usr/bin/env python3
"""Generate every asset of scroller.lua.  Pillow + standard library only.

    python3 make_assets.py

Writes into assets/:
    sprites.png   ship, enemies, bullet and the three terrain tiles
    backdrop.png  the two parallax layers (far stars, near mountains)
    level.csv     the terrain tile map (9 rows x 100 columns)
    music.wav     a 1.6 second chiptune loop
    shoot.wav, boom.wav, hurt.wav, clear.wav   sound effects

All sounds are 16-bit stereo at 44100 Hz, which is what wav2vircon wants.
The random generator is seeded, so the files are identical on every run.
The layout of sprites.png (which rectangle is which region) is repeated
in scroller.lua, in the SPRITE_REGIONS table: keep the two in step.
"""
import math
import os
import random
import struct
import wave

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.join(HERE, "assets")
RATE = 44100


def out(name):
    os.makedirs(ASSETS, exist_ok=True)
    return os.path.join(ASSETS, name)


# ---------------------------------------------------------------- sprites
def make_sprites():
    im = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    # Terrain tiles, 40 x 40 (regions 1, 2, 3)
    d.rectangle((0, 0, 39, 39), fill=(120, 80, 50, 255))            # grass top
    d.rectangle((0, 0, 39, 9), fill=(70, 170, 80, 255))
    d.line((0, 10, 39, 10), fill=(40, 110, 50, 255))
    d.rectangle((40, 0, 79, 39), fill=(110, 72, 46, 255))           # dirt
    for (x, y) in ((50, 8), (66, 22), (48, 30), (70, 5)):
        d.rectangle((x, y, x + 3, y + 2), fill=(85, 55, 35, 255))
    d.rectangle((80, 0, 119, 39), fill=(90, 90, 110, 255))          # rock
    d.polygon([(80, 30), (100, 39), (119, 30), (119, 39), (80, 39)],
              fill=(60, 60, 80, 255))
    for (x, y) in ((88, 6), (104, 16), (92, 24)):
        d.rectangle((x, y, x + 5, y + 3), fill=(120, 120, 140, 255))

    # Player ship, 3 animation frames of 40 x 24 (regions 4, 5, 6).
    # Only the flame changes from frame to frame.
    flames = [(255, 230, 80, 255), (255, 150, 40, 255), (255, 90, 30, 255)]
    lengths = [6, 9, 4]
    for f in range(3):
        ox, oy = f * 40, 40
        d.polygon([(ox + 8, oy + 12), (ox + 2, oy + 3), (ox + 12, oy + 3),
                   (ox + 22, oy + 5), (ox + 38, oy + 12), (ox + 22, oy + 19),
                   (ox + 12, oy + 21), (ox + 2, oy + 21)],
                  fill=(190, 200, 225, 255), outline=(60, 70, 110, 255))
        d.ellipse((ox + 22, oy + 8, ox + 32, oy + 15), fill=(60, 180, 240, 255))
        d.polygon([(ox + 8, oy + 8), (ox + 8 - lengths[f], oy + 12),
                   (ox + 8, oy + 16)], fill=flames[f])

    # Drone, 2 frames of 28 x 28 (regions 7, 8): a saucer with a blinking light
    for f in range(2):
        ox, oy = f * 28, 64
        d.ellipse((ox + 2, oy + 8, ox + 25, oy + 24), fill=(200, 60, 80, 255),
                  outline=(90, 20, 40, 255))
        d.ellipse((ox + 8, oy + 2, ox + 19, oy + 14), fill=(120, 200, 230, 255),
                  outline=(40, 80, 110, 255))
        light = (255, 255, 120, 255) if f == 0 else (120, 60, 20, 255)
        for lx in (7, 13, 19):
            d.rectangle((ox + lx, oy + 17, ox + lx + 1, oy + 18), fill=light)

    # Bullet, 12 x 4 (region 11)
    d.rectangle((60, 64, 71, 67), fill=(255, 240, 120, 255))
    d.rectangle((66, 65, 71, 66), fill=(255, 255, 255, 255))

    # Tank, 2 frames of 40 x 32 (regions 9, 10): tougher, slower
    for f in range(2):
        ox, oy = f * 40, 96
        d.rounded_rectangle((ox + 2, oy + 6, ox + 37, oy + 28), radius=6,
                            fill=(120, 130, 70, 255), outline=(50, 60, 30, 255))
        d.rectangle((ox + 14, oy + 1, ox + 26, oy + 8), fill=(150, 160, 90, 255),
                    outline=(50, 60, 30, 255))
        d.rectangle((ox + 0, oy + 15, ox + 8, oy + 18), fill=(80, 85, 50, 255))
        wheel = 0 if f == 0 else 2
        for wx in (8, 18, 28):
            d.ellipse((ox + wx, oy + 22 + wheel // 2, ox + wx + 6, oy + 29),
                      fill=(40, 40, 40, 255))
    im.save(out("sprites.png"))


# --------------------------------------------------------------- backdrop
def make_backdrop():
    rng = random.Random(1)
    im = Image.new("RGBA", (640, 480), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    # far layer, region 1: (0,0)-(639,359), a vertical gradient with stars
    for y in range(360):
        t = y / 359
        d.line((0, y, 639, y), fill=(int(8 + 20 * t), int(8 + 14 * t),
                                     int(30 + 40 * t), 255))
    # a faint planet, kept away from the left and right edges so the layer
    # still tiles seamlessly
    d.ellipse((380, 60, 470, 150), fill=(60, 50, 110, 255))
    d.ellipse((392, 72, 440, 120), fill=(80, 70, 140, 255))
    for _ in range(110):
        x, y = rng.randrange(640), rng.randrange(360)
        v = rng.choice((120, 170, 220, 255))
        d.point((x, y), fill=(v, v, min(255, v + 20), 255))
        if rng.random() < 0.08:
            d.point(((x + 1) % 640, y), fill=(v, v, v, 255))

    # near layer, region 2: (0,360)-(639,479), transparent sky, mountains.
    # Whole numbers of sine cycles across 640 pixels make it tile seamlessly.
    for x in range(640):
        h = (50 + 24 * math.sin(2 * math.pi * 2 * x / 640)
             + 14 * math.sin(2 * math.pi * 5 * x / 640 + 1.0)
             + 6 * math.sin(2 * math.pi * 11 * x / 640 + 2.0))
        top = 360 + 120 - int(h)
        d.line((x, top, x, 479), fill=(40, 34, 70, 255))
    im.save(out("backdrop.png"))


# ---------------------------------------------------------------- terrain
def make_level():
    """9 rows x 100 columns.  Tile ids are GPU region numbers in
    sprites.png: 0 empty, 1 grass top, 2 dirt, 3 rock (ceiling)."""
    rng = random.Random(7)
    rows, cols = 9, 100
    grid = [[0] * cols for _ in range(rows)]
    ground = 1
    ceiling = 0
    for c in range(cols):
        if c > 4 and rng.random() < 0.35:
            ground = max(1, min(3, ground + rng.choice((-1, 1))))
        if c > 12 and rng.random() < 0.12:
            ceiling = max(0, min(2, ceiling + rng.choice((-1, 1))))
        if c < 10 or c > cols - 25:        # calm start; flat ground at the end
            ceiling = 0
        for r in range(rows - ground, rows):
            grid[r][c] = 1 if r == rows - ground else 2
        for r in range(ceiling):
            grid[r][c] = 3
    with open(out("level.csv"), "w") as f:
        for row in grid:
            f.write(",".join(str(v) for v in row) + "\n")


# ----------------------------------------------------------------- sounds
def write_wav(name, samples):
    with wave.open(out(name), "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(RATE)
        frames = bytearray()
        for s in samples:
            v = int(max(-1.0, min(1.0, s)) * 32767)
            frames += struct.pack("<hh", v, v)
        w.writeframes(bytes(frames))


def square(phase):
    return 1.0 if (phase % 1.0) < 0.5 else -1.0


def blip(f0, f1, seconds, volume=0.4):
    n = int(RATE * seconds)
    ph, out_ = 0.0, []
    for i in range(n):
        t = i / n
        ph += (f0 + (f1 - f0) * t) / RATE
        out_.append(square(ph) * volume * (1 - t))
    return out_


def noise(seconds, volume=0.5, decay=2.0):
    rng = random.Random(3)
    n = int(RATE * seconds)
    out_, held = [], 0.0
    for i in range(n):
        if i % 6 == 0:                      # a little low-pass: hold samples
            held = rng.uniform(-1, 1)
        out_.append(held * volume * (1 - i / n) ** decay)
    return out_


def make_sounds():
    write_wav("shoot.wav", blip(1400, 400, 0.09, 0.3))
    write_wav("boom.wav", noise(0.35))
    write_wav("hurt.wav", blip(300, 60, 0.5, 0.5))
    # level clear: three rising notes
    clear = []
    for f in (523, 659, 784):
        clear += blip(f, f, 0.16, 0.35)
    write_wav("clear.wav", clear)

    # Music: an 8-note bass riff with a lead on top, 0.2 s per note.
    # Every note decays to silence, so the loop point is click-free.
    bass = [110, 110, 165, 110, 131, 131, 196, 131]
    lead = [440, 0, 523, 440, 494, 0, 587, 494]
    note = int(RATE * 0.2)
    music = []
    pb = pl = 0.0
    for b, l in zip(bass, lead):
        for i in range(note):
            env = (1 - i / note) ** 1.5
            pb += b / RATE
            s = 0.28 * square(pb) * env
            if l:
                pl += l / RATE
                s += 0.12 * square(pl) * env
            music.append(s)
    write_wav("music.wav", music)


if __name__ == "__main__":
    make_sprites()
    make_backdrop()
    make_level()
    make_sounds()
    print("assets written to", ASSETS)
