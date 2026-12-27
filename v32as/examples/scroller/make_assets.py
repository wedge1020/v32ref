#!/usr/bin/env python3
"""Generate every asset of the v32as scroller ("Starfall").  Python 3 standard library only.

    python3 make_assets.py

Writes into assets/:
    sheet.png     256 x 256: terrain tiles, ship, enemies, shots, explosion
    backdrop.png  640 x 500: the two parallax layers (stars, mountains)
    layout.inc    assembler: %define REG_* (region numbers; generated so that the pictures
                  and the code cannot drift apart)
    regions.inc   assembler: the region tables (id, x, y, w, h, hotspot x, hotspot y)
    terrain1.bin, terrain2.bin   the two tile maps: 9 rows x 100 columns of little-endian
                  32-bit words, row-major, no header: 0 empty, 1 grass, 2 dirt, 3 rock
                  (the tile number is the region number of sheet.png)
    levels.inc    assembler: the wave tables and the level descriptors
    theme.wav, shoot.wav, boom.wav, hurt.wav, clear.wav   (16-bit stereo, 44100 Hz)
Every random generator is seeded: the files are identical on every run.
"""
import math, os, random, struct, wave, zlib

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



# ---------------------------------------------------------------- sheet
# (name, x, y, w, h, hotspot): "c" = center, "tl" = top-left.  Region numbers follow the order.
SHEET = [
    ("Grass", 0, 0, 40, 40, "tl"), ("Dirt", 40, 0, 40, 40, "tl"), ("Rock", 80, 0, 40, 40, "tl"),
    ("Ship0", 0, 40, 40, 24, "c"), ("Ship1", 40, 40, 40, 24, "c"), ("Ship2", 80, 40, 40, 24, "c"),
    ("Drone0", 0, 64, 28, 28, "c"), ("Drone1", 28, 64, 28, 28, "c"),
    ("Tank0", 0, 96, 40, 32, "c"), ("Tank1", 40, 96, 40, 32, "c"),
    ("Shot", 128, 40, 12, 4, "c"), ("EnemyShot", 128, 48, 8, 8, "c"),
    ("Boom0", 0, 128, 32, 32, "c"), ("Boom1", 32, 128, 32, 32, "c"), ("Boom2", 64, 128, 32, 32, "c"),
    ("Boom3", 96, 128, 32, 32, "c"), ("Boom4", 128, 128, 32, 32, "c"),
    ("Life", 160, 40, 20, 12, "c"),
]
BACKDROP = [("Stars", 0, 0, 640, 360, "tl"), ("Mountains", 0, 360, 640, 140, "tl")]

def hot(r):
    return (r[3] // 2, r[4] // 2) if r[5] == "c" else (0, 0)

def make_sheet():
    im = Canvas(256, 256)
    im.rect(0, 0, 39, 39, (120, 80, 50, 255)); im.rect(0, 0, 39, 9, (70, 170, 80, 255))
    im.line(0, 10, 39, 10, (40, 110, 50, 255))
    im.rect(40, 0, 79, 39, (110, 72, 46, 255))
    for (x, y) in ((50, 8), (66, 22), (48, 30), (70, 5)):
        im.rect(x, y, x + 3, y + 2, (85, 55, 35, 255))
    im.rect(80, 0, 119, 39, (90, 90, 110, 255))
    im.polygon([(80, 30), (100, 39), (119, 30), (119, 39), (80, 39)], (60, 60, 80, 255))
    for (x, y) in ((88, 6), (104, 16), (92, 24)):
        im.rect(x, y, x + 5, y + 3, (120, 120, 140, 255))
    flames = [(255, 230, 80, 255), (255, 150, 40, 255), (255, 90, 30, 255)]
    for f, ln in enumerate((6, 9, 4)):
        ox, oy = f * 40, 40
        im.polygon([(ox+8, oy+12), (ox+2, oy+3), (ox+12, oy+3), (ox+22, oy+5), (ox+38, oy+12),
                    (ox+22, oy+19), (ox+12, oy+21), (ox+2, oy+21)], (190, 200, 225, 255), (60, 70, 110, 255))
        im.ellipse(ox+22, oy+8, ox+32, oy+15, (60, 180, 240, 255))
        im.polygon([(ox+8, oy+8), (ox+8-ln, oy+12), (ox+8, oy+16)], flames[f])
    for f in range(2):
        ox, oy = f * 28, 64
        im.ellipse(ox+2, oy+8, ox+25, oy+24, (200, 60, 80, 255), (90, 20, 40, 255))
        im.ellipse(ox+8, oy+2, ox+19, oy+14, (120, 200, 230, 255), (40, 80, 110, 255))
        light = (255, 255, 120, 255) if f == 0 else (120, 60, 20, 255)
        for lx in (7, 13, 19):
            im.rect(ox+lx, oy+17, ox+lx+1, oy+18, light)
    for f in range(2):
        ox, oy = f * 40, 96
        im.rounded(ox+2, oy+6, ox+37, oy+28, 6, (120, 130, 70, 255), (50, 60, 30, 255))
        im.rect(ox+14, oy+1, ox+26, oy+8, (150, 160, 90, 255), (50, 60, 30, 255))
        im.rect(ox+0, oy+15, ox+8, oy+18, (80, 85, 50, 255))
        for wx in (8, 18, 28):
            im.ellipse(ox+wx, oy+22+f, ox+wx+6, oy+29, (40, 40, 40, 255))
    im.rect(128, 40, 139, 43, (255, 240, 120, 255)); im.rect(134, 41, 139, 42, (255, 255, 255, 255))
    im.ellipse(128, 48, 135, 55, (255, 90, 90, 255), (255, 220, 200, 255))
    for i in range(5):                                   # explosion: grows, then fades
        ox = i * 32; r = (6, 11, 15, 15, 12)[i]
        col = [(255, 240, 150, 255), (255, 190, 60, 255), (255, 120, 40, 255),
               (200, 70, 30, 255), (110, 50, 40, 200)][i]
        im.ellipse(ox+16-r, 144-r, ox+15+r, 143+r, col)
        if i < 4:
            im.ellipse(ox+16-r//2, 144-r//2, ox+15+r//2, 143+r//2, (255, 255, 220, 255))
    im.polygon([(162, 46), (160, 41), (166, 41), (172, 43), (179, 46), (172, 49), (166, 51), (160, 51)],
               (190, 200, 225, 255), (60, 70, 110, 255))
    im.save(out("sheet.png"))

def make_backdrop():
    rng = random.Random(1)
    im = Canvas(640, 500)
    for y in range(360):
        t = y / 359
        im.line(0, y, 639, y, (int(8 + 20*t), int(8 + 14*t), int(30 + 40*t), 255))
    im.ellipse(380, 60, 470, 150, (60, 50, 110, 255)); im.ellipse(392, 72, 440, 120, (80, 70, 140, 255))
    for _ in range(110):
        x, y = rng.randrange(640), rng.randrange(360)
        v = rng.choice((120, 170, 220, 255))
        im.point(x, y, (v, v, min(255, v + 20), 255))
    for x in range(640):                                  # whole sine cycles: tiles seamlessly
        h = (50 + 24*math.sin(2*math.pi*2*x/640) + 14*math.sin(2*math.pi*5*x/640 + 1.0)
             + 6*math.sin(2*math.pi*11*x/640 + 2.0))
        top = 360 + 140 - int(h)
        im.line(x, top, x, 499, (40, 34, 70, 255))
    im.save(out("backdrop.png"))

def write_layout():
    L = ["; layout.inc: GENERATED by make_assets.py.  Region numbers of sheet.png and backdrop.png.",
         "; Do not edit; change make_assets.py.", ""]
    for table, prefix in ((SHEET, "REG_"), (BACKDROP, "REG_")):
        for i, r in enumerate(table):
            L.append("%%define %s%-12s %d" % (prefix, r[0].upper(), i + 1))
        L.append("")
    open(out("layout.inc"), "w").write("\n".join(L))
    R = ["; regions.inc: GENERATED by make_assets.py.  One line per region of a texture:",
         ";   id, x, y, width, height, hotspot x, hotspot y (the hotspot relative to the region's corner)",
         "; and an id of 0 ends the table.  Do not edit; change make_assets.py.", ""]
    for label, table in (("_sheet_regions", SHEET), ("_backdrop_regions", BACKDROP)):
        R.append(label + ":")
        for i, r in enumerate(table):
            hx, hy = hot(r)
            R.append("    integer %2d, %3d, %3d, %3d, %3d, %3d, %3d    ; %s" % (i + 1, r[1], r[2], r[3], r[4], hx, hy, r[0]))
        R += ["    integer  0", ""]
    open(out("regions.inc"), "w").write("\n".join(R))

# ---------------------------------------------------------------- terrain
def make_terrain(seed, cols=100, rows=9, wild=0.35):
    rng = random.Random(seed)
    grid = [["."] * cols for _ in range(rows)]
    ground, ceiling = 1, 0
    for c in range(cols):
        if c > 4 and rng.random() < wild:
            ground = max(1, min(3, ground + rng.choice((-1, 1))))
        if c > 12 and rng.random() < 0.12:
            ceiling = max(0, min(2, ceiling + rng.choice((-1, 1))))
        if c < 10 or c > cols - 22:
            ceiling = 0
        for r in range(rows - ground, rows):
            grid[r][c] = "=" if r == rows - ground else "#"
        for r in range(ceiling):
            grid[r][c] = "R"
    return ["".join(row) for row in grid]

# Both levels: (name, terrain seed, wildness, scroll speed, waves).  A wave is
# (x, kind, count, y, gap); a tank's y is ignored.  Sorted by x.  These are the tables of
# Starfall (starfall.md); the C++ build has them in levels.hpp.
D, T = "DRONE", "TANK"
LEVELS = [
    ("SECTOR 1", 7, 0.35, 1.5, [
        (700, D, 4, 150, 50), (1000, D, 3, 120, 60), (1150, T, 1, 0, 0), (1400, D, 5, 180, 45),
        (1700, T, 1, 0, 0), (1800, D, 4, 130, 55), (2050, D, 4, 200, 55), (2250, T, 2, 0, 140),
        (2600, D, 6, 150, 40), (2900, T, 1, 0, 0), (3050, D, 5, 120, 45), (3200, D, 5, 200, 45),
        (3400, T, 2, 0, 160)]),
    ("SECTOR 2", 21, 0.5, 2.0, [
        (700, D, 5, 140, 40), (900, T, 2, 0, 120), (1100, D, 6, 190, 35), (1350, D, 6, 120, 35),
        (1500, T, 2, 0, 100), (1800, D, 7, 160, 35), (2000, T, 3, 0, 100), (2300, D, 6, 130, 40),
        (2300, D, 6, 200, 40), (2700, T, 3, 0, 110), (2900, D, 8, 160, 30), (3150, D, 6, 120, 35),
        (3300, D, 6, 210, 35), (3450, T, 3, 0, 120)]),
]

def write_levels():
    """terrainN.bin (words: the tile map) and levels.inc (waves and level descriptors)."""
    L = ["; levels.inc: GENERATED by make_assets.py.  Do not edit; change make_assets.py.",
         "; WAVE x, kind, count, y, gap: when the right edge of the screen + 60 reaches x, launch",
         "; `count` enemies of that kind, `gap` pixels apart, at height y.  WAVE_END ends a table.",
         "; A level descriptor is LV_NAME, LV_MAP, LV_SCROLL, LV_WAVES (see defs.inc).", ""]
    for n, (name, seed, wild, scroll, waves) in enumerate(LEVELS, 1):
        rows = make_terrain(seed, wild=wild)
        code = {".": 0, "=": 1, "#": 2, "R": 3}
        with open(out("terrain%d.bin" % n), "wb") as f:
            for row in rows:
                for ch in row:
                    f.write(struct.pack("<I", code[ch]))
        L.append("_waves%d:" % n)
        for (x, k, c, y, g) in waves:
            L.append("    WAVE %4d, KIND_%s, %d, %3d, %3d" % (x, k, c, y, g))
        L += ["    WAVE_END", "",
              "_level%d:" % n,
              '    pointer _str_sector%d, _terrain%d' % (n, n),
              "    float   %s" % scroll,
              "    pointer _waves%d" % n, "",
              "_str_sector%d: string \"%s\"" % (n, name), ""]
    L.append("_levels:")
    L.append("    pointer " + ", ".join("_level%d" % n for n in range(1, len(LEVELS) + 1)))
    open(out("levels.inc"), "w").write("\n".join(L) + "\n")

# ----------------------------------------------------------------- sounds
def write_wav(name, samples):
    with wave.open(out(name), "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(RATE)
        fr = bytearray()
        for s in samples:
            v = int(max(-1.0, min(1.0, s)) * 32767)
            fr += struct.pack("<hh", v, v)
        w.writeframes(bytes(fr))

def square(p, duty=0.5):
    return 1.0 if (p % 1.0) < duty else -1.0

def blip(f0, f1, secs, vol=0.4):
    n = int(RATE * secs); ph = 0.0; o = []
    for i in range(n):
        t = i / n; ph += (f0 + (f1 - f0) * t) / RATE
        o.append(square(ph) * vol * (1 - t))
    return o

def noise(secs, vol=0.5, decay=2.0):
    rng = random.Random(3); n = int(RATE * secs); o = []; held = 0.0
    for i in range(n):
        if i % 6 == 0: held = rng.uniform(-1, 1)
        o.append(held * vol * (1 - i / n) ** decay)
    return o

def make_sounds():
    write_wav("shoot.wav", blip(1400, 400, 0.09, 0.3))
    write_wav("boom.wav", noise(0.35))
    write_wav("hurt.wav", blip(300, 60, 0.5, 0.5))
    c = []
    for f in (523, 659, 784): c += blip(f, f, 0.16, 0.35)
    write_wav("clear.wav", c)
    # theme: D minor, 16 steps of 0.15 s (2.4 s loop): bass on the beat, arpeggio on top.
    bass = [73, 73, 73, 73, 87, 87, 87, 87, 98, 98, 98, 98, 87, 87, 82, 82]
    arp = [293, 349, 440, 349, 349, 440, 523, 440, 392, 466, 587, 466, 349, 440, 392, 330]
    step = int(RATE * 0.15); m = []; pb = pa = 0.0
    for b, a in zip(bass, arp):
        for i in range(step):
            env = (1 - i / step) ** 1.3
            pb += b / RATE; pa += a / RATE
            m.append(0.30 * square(pb, 0.4) * (0.6 + 0.4 * env) + 0.11 * square(pa, 0.25) * env)
    write_wav("theme.wav", m)

if __name__ == "__main__":
    make_sheet(); make_backdrop(); write_layout(); write_levels(); make_sounds()
    print("assets written to", ASSETS)
