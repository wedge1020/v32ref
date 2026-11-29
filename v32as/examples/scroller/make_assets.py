#!/usr/bin/env python3
"""Generate every asset of the scroller example.  Python 3 standard library only.

    python3 make_assets.py

Writes into assets/:
    sprites.png   ship, enemies, bullet and the three terrain tiles (128 x 128)
    backdrop.png  the two parallax layers: far stars and near mountains (640 x 480)
    level.bin     the terrain tile map: 9 rows x 100 columns of 32-bit
                  little-endian words, row-major, no header (the tilemap
                  format of chapter 14); a tile is the number of a region of
                  sprites.png, 0 is empty
    levels.inc    the two enemy spawn tables, as assembly source (SPAWN lines)
    music.wav     a 1.6 second chiptune loop
    shoot.wav, boom.wav, hurt.wav, clear.wav   sound effects

The sounds are 16-bit stereo at 44100 Hz, which is what wav2vircon wants.  Every
random generator is seeded, so the files are identical on every run.  The layout
of sprites.png (which rectangle is which region) is repeated in scroller.asm, in
the _sprite_regions table: keep the two in step.
"""
import math
import os
import random
import struct
import wave
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.join(HERE, "assets")
RATE = 44100


def out(name):
    os.makedirs(ASSETS, exist_ok=True)
    return os.path.join(ASSETS, name)


# ------------------------------------------------------------ tiny painter
class Canvas:
    """An RGBA picture with just enough drawing to make the sprites.
    Rectangle and ellipse corners are inclusive, as in most paint programs."""

    def __init__(self, w, h):
        self.w, self.h = w, h
        self.px = [(0, 0, 0, 0)] * (w * h)

    def point(self, x, y, c):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[y * self.w + x] = c

    def rect(self, x0, y0, x1, y1, fill, outline=None):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                edge = x in (x0, x1) or y in (y0, y1)
                self.point(x, y, outline if (outline and edge) else fill)

    def line(self, x0, y0, x1, y1, c):
        dx, dy = abs(x1 - x0), -abs(y1 - y0)
        sx = 1 if x0 < x1 else -1
        sy = 1 if y0 < y1 else -1
        err = dx + dy
        while True:
            self.point(x0, y0, c)
            if x0 == x1 and y0 == y1:
                return
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x0 += sx
            if e2 <= dx:
                err += dx
                y0 += sy

    def polygon(self, pts, fill, outline=None):
        ys = [p[1] for p in pts]
        for y in range(min(ys), max(ys) + 1):
            sy = y + 0.5
            xs = []
            for i in range(len(pts)):
                (ax, ay), (bx, by) = pts[i], pts[(i + 1) % len(pts)]
                if (ay <= sy < by) or (by <= sy < ay):
                    xs.append(ax + (sy - ay) * (bx - ax) / (by - ay))
            xs.sort()
            for i in range(0, len(xs) - 1, 2):
                for x in range(math.ceil(xs[i] - 0.5), math.floor(xs[i + 1] - 0.5) + 1):
                    self.point(x, y, fill)
        if outline:
            for i in range(len(pts)):
                a, b = pts[i], pts[(i + 1) % len(pts)]
                self.line(a[0], a[1], b[0], b[1], outline)

    def _inside(self, x, y, x0, y0, x1, y1, shrink=0):
        cx, cy = (x0 + x1 + 1) / 2, (y0 + y1 + 1) / 2
        rx, ry = (x1 - x0 + 1) / 2 - shrink, (y1 - y0 + 1) / 2 - shrink
        if rx <= 0 or ry <= 0:
            return False
        return ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1

    def ellipse(self, x0, y0, x1, y1, fill, outline=None):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if self._inside(x, y, x0, y0, x1, y1):
                    inner = self._inside(x, y, x0, y0, x1, y1, shrink=1)
                    self.point(x, y, outline if (outline and not inner) else fill)

    def rounded(self, x0, y0, x1, y1, radius, fill, outline=None):
        def inside(x, y, r):
            cx = min(max(x + 0.5, x0 + r), x1 + 1 - r)
            cy = min(max(y + 0.5, y0 + r), y1 + 1 - r)
            return (x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2 <= r * r
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if inside(x, y, radius):
                    edge = not inside(x, y, radius - 1) or x in (x0, x1) or y in (y0, y1)
                    self.point(x, y, outline if (outline and edge) else fill)

    def save(self, path):
        raw = bytearray()
        for y in range(self.h):
            raw.append(0)                               # filter type: none
            for x in range(self.w):
                raw += bytes(self.px[y * self.w + x])

        def chunk(tag, data):
            body = tag + data
            return (struct.pack(">I", len(data)) + body
                    + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF))
        png = (b"\x89PNG\r\n\x1a\n"
               + chunk(b"IHDR", struct.pack(">IIBBBBB", self.w, self.h, 8, 6, 0, 0, 0))
               + chunk(b"IDAT", zlib.compress(bytes(raw), 9))
               + chunk(b"IEND", b""))
        with open(path, "wb") as f:
            f.write(png)


# ---------------------------------------------------------------- sprites
def make_sprites():
    im = Canvas(128, 128)

    # Terrain tiles, 40 x 40 (regions 1, 2, 3)
    im.rect(0, 0, 39, 39, (120, 80, 50, 255))                   # grass top
    im.rect(0, 0, 39, 9, (70, 170, 80, 255))
    im.line(0, 10, 39, 10, (40, 110, 50, 255))
    im.rect(40, 0, 79, 39, (110, 72, 46, 255))                  # dirt
    for (x, y) in ((50, 8), (66, 22), (48, 30), (70, 5)):
        im.rect(x, y, x + 3, y + 2, (85, 55, 35, 255))
    im.rect(80, 0, 119, 39, (90, 90, 110, 255))                 # rock
    im.polygon([(80, 30), (100, 39), (119, 30), (119, 39), (80, 39)], (60, 60, 80, 255))
    for (x, y) in ((88, 6), (104, 16), (92, 24)):
        im.rect(x, y, x + 5, y + 3, (120, 120, 140, 255))

    # Player ship, 3 animation frames of 40 x 24 (regions 4, 5, 6).
    # Only the flame changes from frame to frame.
    flames = [(255, 230, 80, 255), (255, 150, 40, 255), (255, 90, 30, 255)]
    lengths = [6, 9, 4]
    for f in range(3):
        ox, oy = f * 40, 40
        im.polygon([(ox + 8, oy + 12), (ox + 2, oy + 3), (ox + 12, oy + 3),
                    (ox + 22, oy + 5), (ox + 38, oy + 12), (ox + 22, oy + 19),
                    (ox + 12, oy + 21), (ox + 2, oy + 21)],
                   (190, 200, 225, 255), (60, 70, 110, 255))
        im.ellipse(ox + 22, oy + 8, ox + 32, oy + 15, (60, 180, 240, 255))
        im.polygon([(ox + 8, oy + 8), (ox + 8 - lengths[f], oy + 12), (ox + 8, oy + 16)],
                   flames[f])

    # Drone, 2 frames of 28 x 28 (regions 7, 8): a saucer with a blinking light
    for f in range(2):
        ox, oy = f * 28, 64
        im.ellipse(ox + 2, oy + 8, ox + 25, oy + 24, (200, 60, 80, 255), (90, 20, 40, 255))
        im.ellipse(ox + 8, oy + 2, ox + 19, oy + 14, (120, 200, 230, 255), (40, 80, 110, 255))
        light = (255, 255, 120, 255) if f == 0 else (120, 60, 20, 255)
        for lx in (7, 13, 19):
            im.rect(ox + lx, oy + 17, ox + lx + 1, oy + 18, light)

    # Bullet, 12 x 4 (region 11)
    im.rect(60, 64, 71, 67, (255, 240, 120, 255))
    im.rect(66, 65, 71, 66, (255, 255, 255, 255))

    # Tank, 2 frames of 40 x 32 (regions 9, 10): tougher, slower
    for f in range(2):
        ox, oy = f * 40, 96
        im.rounded(ox + 2, oy + 6, ox + 37, oy + 28, 6, (120, 130, 70, 255), (50, 60, 30, 255))
        im.rect(ox + 14, oy + 1, ox + 26, oy + 8, (150, 160, 90, 255), (50, 60, 30, 255))
        im.rect(ox + 0, oy + 15, ox + 8, oy + 18, (80, 85, 50, 255))
        wheel = 0 if f == 0 else 2
        for wx in (8, 18, 28):
            im.ellipse(ox + wx, oy + 22 + wheel // 2, ox + wx + 6, oy + 29, (40, 40, 40, 255))
    im.save(out("sprites.png"))


# --------------------------------------------------------------- backdrop
def make_backdrop():
    rng = random.Random(1)
    im = Canvas(640, 480)

    # far layer, region 1: (0,0)-(639,359), a vertical gradient with stars
    for y in range(360):
        t = y / 359
        im.line(0, y, 639, y, (int(8 + 20 * t), int(8 + 14 * t), int(30 + 40 * t), 255))
    # a faint planet, kept away from the left and right edges so the layer
    # still tiles seamlessly
    im.ellipse(380, 60, 470, 150, (60, 50, 110, 255))
    im.ellipse(392, 72, 440, 120, (80, 70, 140, 255))
    for _ in range(110):
        x, y = rng.randrange(640), rng.randrange(360)
        v = rng.choice((120, 170, 220, 255))
        im.point(x, y, (v, v, min(255, v + 20), 255))
        if rng.random() < 0.08:
            im.point((x + 1) % 640, y, (v, v, v, 255))

    # near layer, region 2: (0,360)-(639,479), transparent sky, mountains.
    # Whole numbers of sine cycles across 640 pixels make it tile seamlessly.
    for x in range(640):
        h = (50 + 24 * math.sin(2 * math.pi * 2 * x / 640)
             + 14 * math.sin(2 * math.pi * 5 * x / 640 + 1.0)
             + 6 * math.sin(2 * math.pi * 11 * x / 640 + 2.0))
        top = 360 + 120 - int(h)
        im.line(x, top, x, 479, (40, 34, 70, 255))
    im.save(out("backdrop.png"))


# ---------------------------------------------------------------- terrain
def make_level():
    """9 rows x 100 columns.  Tile numbers are GPU region numbers of
    sprites.png: 0 empty, 1 grass top, 2 dirt, 3 rock (ceiling).
    Returned as a list of strings, one per row, one digit per tile."""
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
    return ["".join(str(v) for v in row) for row in grid]


def write_tilemap(rows):
    """The chapter 14 tilemap format: little-endian 32-bit words, row-major,
    one word per tile, no header.  The width and height are NOT in the file:
    the assembly source %defines them (TERRAIN_W, TERRAIN_H)."""
    words = [int(ch) for row in rows for ch in row]
    with open(out("level.bin"), "wb") as f:
        f.write(struct.pack("<%di" % len(words), *words))
    return len(rows[0]), len(rows)


# ----------------------------------------------------------- spawn tables
def make_levels(level_len):
    """The enemy tables.  An entry is  SPAWN x, y, kind  and tables are
    sorted by x; a lone -1 word ends a table (see _spawn_from_level)."""
    text = ["; levels.inc: enemy spawn tables, written by make_assets.py",
            "; SPAWN x, y, kind: when the camera gets within 40 pixels of x, create the",
            "; enemy there.  The tables are sorted by x and end with SPAWN_END.", ""]
    for n in (1, 2):
        rng = random.Random(100 + n)
        text.append("_level%d:" % n)
        x, count = 500, 0
        while x < level_len - 100:
            count += 1
            x += rng.randint(160, 260) - 30 * n
            if count % 5 == 0:
                text.append("    SPAWN  %4d, %3d, KIND_TANK" % (x, rng.randint(60, 200)))
            elif count % 3 == 0:                  # a line of four drones
                y = rng.randint(50, 220)
                for k in range(4):
                    text.append("    SPAWN  %4d, %3d, KIND_DRONE" % (x + k * 50, y))
                x += 150
            else:
                text.append("    SPAWN  %4d, %3d, KIND_DRONE" % (x, rng.randint(50, 220)))
        text.append("    SPAWN_END")
        text.append("")
    with open(out("levels.inc"), "w") as f:
        f.write("\n".join(text))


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
    clear = []                              # level clear: three rising notes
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
    rows = make_level()
    width, height = write_tilemap(rows)
    make_levels((width - 16 - 1) * 40)      # LEVEL_LEN: the camera's last position
    make_sounds()
    print("assets written to", ASSETS)
