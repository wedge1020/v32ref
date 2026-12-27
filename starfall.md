**English** | [Español](starfall.es.md) | [Français](starfall.fr.md)

# Starfall: the scroller every series builds

The scroller tutorials of the v32ref series ([v32cxx](v32cxx/15-tutorial-scroller.md),
[v32lua](v32lua/12-tutorial-scroller.md), [v32cc](v32cc/12-tutorial-scroller.md),
[V32BASIC](V32BASIC/12-tutorial-scroller.md), [v32csharp](v32csharp/14-tutorial-scroller.md) and [v32as](v32as/13-tutorial-scroller.md)) are written in different languages and in the style each language
suggests: classes, parallel arrays, structs of arrays, arrays of records, hand-laid pools. They are meant to be **the same
game**. This page is the agreement they are held to: the numbers, the rules and the screens. If you can
tell two builds apart by playing them, one of them has a bug, and this page says which.

The reference implementation is the C++ one, [`v32cxx/examples/scroller`](v32cxx/examples/scroller/).
Where this page and that code ever disagree, the code wins and this page is wrong.

> [!NOTE]
> Everything below is in **world pixels** and **frames** (60 per second), with the origin at the top-left,
> x to the right and y downward. Positions of things are their **centers**; a sprite's hotspot is its
> center too. Frame counts are "per frame" unless stated.

## Contents

- [Shared assets](#shared-assets)
- [Screens](#screens)
- [The world](#the-world)
- [The player](#the-player)
- [Enemies](#enemies)
- [Collisions and damage](#collisions-and-damage)
- [Waves](#waves)
- [Order of play within a frame](#order-of-play-within-a-frame)
- [Sound and music](#sound-and-music)
- [The heads-up display](#the-heads-up-display)
- [A parity checklist](#a-parity-checklist)

## Shared assets

All builds use the **same art and sound files**, produced by the same `make_assets.py` logic as the C++
build, so that they look and sound alike by construction:

| File | What it is |
|---|---|
| `sheet.png` | 18 regions: 3 terrain tiles (grass 1, dirt 2, rock 3), the ship (3 frames, 4-6), the drone (2 frames, 7-8), the tank (2 frames, 9-10), the player's shot (11), the enemy shot (12), the explosion (5 frames, 13-17), the life icon (18) |
| `backdrop.png` | two regions: the stars (1, 640 x 360) and the mountains (2, 640 x 140) |
| `theme.wav` | the music loop |
| `shoot.wav`, `boom.wav`, `hurt.wav`, `clear.wav` | the effects |
| terrain 1 and 2 | two maps of 9 rows x 100 columns of 40 x 40 tiles: `.` empty, `=` grass, `#` dirt, `R` rock |

The region rectangles and hotspots are in
[`v32cxx/examples/scroller/assets/layout.hpp`](v32cxx/examples/scroller/assets/layout.hpp). Every sprite's
hotspot is its center. The terrain tiles' hotspots are their top-left corners.

## Screens

```mermaid
stateDiagram-v2
    [*] --> Title
    Title --> Play1: START or A
    Play1 --> Play2: level cleared
    Play2 --> End: level cleared (YOU WIN)
    Play1 --> End: last life lost (GAME OVER)
    Play2 --> End: last life lost (GAME OVER)
    End --> Title: START
    Play1 --> Play1: START pauses and resumes
    Play2 --> Play2: START pauses and resumes
```

**Title.** The stars and the mountains scroll slowly (camera speed 1.0). `STARFALL` in yellow at scale 4,
centered, top at y = 110. `D-PAD: FLY    A: FIRE    START: PAUSE` in white at scale 1, centered, y = 200
(four spaces between the groups). `PRESS START` in white at scale 1, centered, y = 260, shown while
`(frame / 30) % 2 == 0` (it blinks twice a second). START or A begins level 1 with score 0 and 3 lives.

**Play.** The level, below. START pauses: the game freezes (nothing moves, nothing is drawn differently)
and the music pauses; START again resumes both.

**End.** `YOU WIN` or `GAME OVER` in yellow at scale 3, centered, y = 110. `SCORE` in white scale 1,
centered, y = 190. The score as six zero-padded digits at x = 290, y = 215. `PRESS START` in white scale 1,
centered, y = 280 (not blinking). START returns to the title.

Text is the BIOS font (10 x 20 pixel glyphs at scale 1; scale n multiplies both). "Yellow" is the stock
header's `color_yellow`, `0xFF00FFFF` (the `0xAABBGGRR` order: red and green full, blue zero).

## The world

- The map is 100 columns of 40 pixels: **4000 pixels** wide, 9 rows: 360 pixels high. There is no vertical
  scrolling.
- The camera is the world x of the screen's left edge. It starts at 0 and moves right by the level's
  **scroll speed** every frame: **1.5** in level 1 ("SECTOR 1") and **2.0** in level 2 ("SECTOR 2"). It
  stops at `4000 - 640 = 3360`.
- **Backdrop layers**, drawn first, back to front: the stars (region 1, top y = 0, moves at **0.1** of the
  camera) and the mountains (region 2, top y = 220, moves at **0.35** of the camera). Each is 640 wide and
  repeats: drawn at `-offset` and, when `offset > 0`, again at `640 - offset`, where
  `offset = (int)(camera * factor) % 640`.
- **The ground**: only the tiles of the columns on screen; empty tiles are skipped.
  `first = (int)camera / 40`, `last = first + 16`, clamped to the last column.
- **solid(x, y)**: the tile at column `(int)x / 40`, row `(int)y / 40` is not `.`; outside the map it is
  not solid.
- **ground_top(column)**: `row * 40` for the first row from the top whose tile in that column is grass
  (`=`); `360` when the column has no grass.
- The level is **cleared** when the camera reaches 3360. That frame the camera is clamped there, the clear
  sound plays and a 180-frame timer starts; when it runs out the next level (or the end screen) begins.
  Spawning and play continue meanwhile.

## The player

| | |
|---|---|
| Start | center at (camera + 100, 180); at the start of a level and after every hit |
| Move | every frame `x += scroll + dx * 3`, `y += dy * 3`, where dx and dy are -1, 0 or 1 from the D-pad. The ship rides the camera and moves on top of it |
| Limits | `x` in `[camera + 24, camera + 616]`, `y` in `[20, 340]` |
| Hit box | half-size 18 x 9 |
| Sprite | the ship's 3 flame frames, 4 frames each, looping |
| Fire | while A is held and the cooldown is 0: a shot at (x + 24, y), cooldown 7, shoot sound |
| Protection | 120 frames after each spawn. While `protection > 0` it is decremented first, and the ship is drawn only when `(protection / 4) % 2 == 0` (it blinks); at 0 it is always drawn |
| Lives | 3. Score and lives carry from level 1 to level 2 |

**Shots** move `7 + scroll` per frame (so they outrun the screen), have a half-size of 6 x 2, and die when
`x > camera + 640 + 20` or when their center is in a solid tile. At most **24** are alive.

## Enemies

All are drawn with their sprite centered on `(x - camera, y)`, and only when
`x + half + 4 > camera and x - half - 4 < camera + 640`. When an enemy is hit it gets a **red tint**
(`0xFF6060FF`) for 4 frames.

| | Drone | Tank |
|---|---|---|
| Pool | 12 | 6 |
| Hit points | 2 | 5 |
| Score | 100 | 250 |
| Half-size | 13 x 12 | 19 x 15 |
| Motion | `x -= 1.2` per frame; `y = base_y + 32 * sin(phase)`, where `phase` starts at `spawn_x * 0.02` and grows by 0.07 each frame **before** it is used | `x -= 0.4` per frame; **`y = ground_top((int)x / 40) - 15` every frame**, so it stands on the ground and follows it |
| Animation | 2 frames, 12 frames each | 2 frames, 10 frames each |
| Leaves | dies silently when `x < camera - 40` | dies silently when `x < camera - 60` |
| Shoots | no | `reload` starts at 60; counts down to 0; then, if the ship is alive, `tank.x - ship.x > 100` and the tank is on the screen (`camera < x < camera + 640`), it fires an **enemy shot** from `(x, y - 14)` aimed at the ship and sets `reload = 100` |

The **y of a tank in the wave table is ignored**: a tank is always on the ground.

**Enemy shots**: pool of 12, half-size 4 x 4, velocity = the unit vector toward the ship at the moment of
firing times **2.5** (world pixels per frame), no gravity. They die when off the screen (`camera - 8 < x <
camera + 640 + 8` fails), when `y < 0` or `y > 360`, or in a solid tile.

**Explosions**: pool of 12, 5 frames of 4 ticks (20 frames), then the slot is freed.

## Collisions and damage

Boxes overlap when `|dx| < half_w_a + half_w_b` and `|dy| < half_h_a + half_h_b`.

| Pair | Result |
|---|---|
| Ship vs terrain | the ship is hit when any of these points is solid: `(x+18, y)`, `(x-18, y-8)`, `(x-18, y+8)`, `(x, y+11)`, `(x, y-11)` |
| Shot vs drone, shot vs tank | the enemy takes 1 damage, the shot dies, and a shot hits at most one enemy (the first one found, drones before tanks) |
| Ship vs drone, tank, enemy shot | the other thing takes 5 damage (so it dies), and the ship is hit; the check runs as three separate passes (drones, then tanks, then enemy shots), and each pass stops at the first overlapping thing, so one frame can destroy at most one of each kind. The enemy is destroyed even while the ship is protected (only the life loss is skipped), and the whole step is skipped when the ship is dead |

An enemy that reaches 0 hit points dies at once: an explosion at its position (with the boom sound) and its
score is added. An enemy shot that takes damage just dies.

**The ship is hit** (and nothing happens if it is protected or already dead): an explosion at the ship, the
hurt sound, one life less. With no lives left the ship is gone, the level is **lost**, and after 150 frames
the end screen shows `GAME OVER`. Otherwise it respawns at (camera + 100, 180), protected for 120 frames.

## Waves

A level is its map, its scroll speed and a list of waves sorted by x. A wave is
`(x, kind, count, y, gap)`: when the **right edge of the screen plus 60** reaches `x`
(`camera + 640 + 60 >= x`), launch `count` enemies of that kind, the first at world x = `x`, the next ones
`gap` pixels further right, all at height `y` (tanks ignore it). When a pool has no free slot, the rest of
the wave is skipped. Several waves can launch in one frame.

**Level 1** (SECTOR 1, scroll 1.5):

| x | kind | count | y | gap |
|---|---|---|---|---|
| 700 | drone | 4 | 150 | 50 |
| 1000 | drone | 3 | 120 | 60 |
| 1150 | tank | 1 | - | - |
| 1400 | drone | 5 | 180 | 45 |
| 1700 | tank | 1 | - | - |
| 1800 | drone | 4 | 130 | 55 |
| 2050 | drone | 4 | 200 | 55 |
| 2250 | tank | 2 | - | 140 |
| 2600 | drone | 6 | 150 | 40 |
| 2900 | tank | 1 | - | - |
| 3050 | drone | 5 | 120 | 45 |
| 3200 | drone | 5 | 200 | 45 |
| 3400 | tank | 2 | - | 160 |

**Level 2** (SECTOR 2, scroll 2.0):

| x | kind | count | y | gap |
|---|---|---|---|---|
| 700 | drone | 5 | 140 | 40 |
| 900 | tank | 2 | - | 120 |
| 1100 | drone | 6 | 190 | 35 |
| 1350 | drone | 6 | 120 | 35 |
| 1500 | tank | 2 | - | 100 |
| 1800 | drone | 7 | 160 | 35 |
| 2000 | tank | 3 | - | 100 |
| 2300 | drone | 6 | 130 | 40 |
| 2300 | drone | 6 | 200 | 40 |
| 2700 | tank | 3 | - | 110 |
| 2900 | drone | 8 | 160 | 30 |
| 3150 | drone | 6 | 120 | 35 |
| 3300 | drone | 6 | 210 | 35 |
| 3450 | tank | 3 | - | 120 |

## Order of play within a frame

1. Read the pads.
2. Play scene `update`: if START was pressed, toggle pause; when paused, stop here.
3. If the level is cleared or lost, tick its timer. Move the camera (or, at the end, clamp it, and start the
   clear timer and sound once).
4. Launch the waves that are due.
5. Update the ship (if alive), then the tanks, drones, shots, enemy shots and explosions, in that order.
6. Collide: ship vs terrain; shots vs drones; shots vs tanks; then, if the ship is alive, ship vs drones,
   tanks and enemy shots.
7. When the end timer has run out, change screens.
8. Clear the screen to black and draw: stars, mountains, ground, tanks, drones, shots, enemy shots,
   explosions, the ship (if alive), the HUD.

## Sound and music

- The music is `theme.wav`, looping, on its own channel at volume **0.7**. It **starts from the beginning
  each time a level begins**, stops when a level ends, pauses with the game and resumes where it was.
- Effects: shoot **0.35**, boom **0.6**, hurt **0.8**, clear **0.7** (1.0 is as recorded). An effect takes
  a free effect channel and is dropped when all are busy.
- The title and end screens are silent.

## The heads-up display

White text at scale 1, over the action: `SCORE` at (10, 6); the score as six zero-padded digits at
(70, 6); one **life icon** (region 18, centered) per remaining life at x = `300 + 26 * i`, y = 16; the
level name (`SECTOR 1`, `SECTOR 2`) right-aligned to end at x = 630, y = 6.

## A parity checklist

When you write or change a build, play the first level and check:

- [ ] Tanks **stand on the ground**, follow slopes, and fire at you when you are more than 100 pixels in
      front of them.
- [ ] Drones weave in a sine of 32 pixels, neighbours out of step.
- [ ] The music starts with the level and pauses with START.
- [ ] A shot kills a drone in 2 hits and a tank in 5; collision kills them at once.
- [ ] Hits give a red flash; your ship blinks for two seconds after a hit.
- [ ] The camera stops at the end of the map, the clear sound plays, and three seconds later level 2
      starts with your score and lives (after level 2: `YOU WIN`).
- [ ] Both levels use the same art; level 2 is faster and busier.

---

[v32ref overview](README.md) · the tutorial series: [v32as](v32as/README.md), [v32cc](v32cc/README.md), [v32cxx](v32cxx/README.md), [v32csharp](v32csharp/README.md), [v32lua](v32lua/README.md), [V32BASIC](V32BASIC/README.md), [v32sim](v32sim/README.md)
