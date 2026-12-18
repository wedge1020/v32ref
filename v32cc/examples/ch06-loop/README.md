**English** | [Español](README.es.md) | [Français](README.fr.md)

# ch06-loop: the programs of chapter 6

Companion to [chapter 6, Game loop and timing](../../06-game-loop-and-timing.md).

```sh
$ python3 make_assets.py                                                    # assets/sprites.png, for ball.c
$ v32cc ball.c -o obj/ball.asm --rom-xml obj/ball.xml && ./Make.sh          # bin/ball.v32
$ v32orun --bios StandardBios.v32 --cart bin/ball.v32 -f 600 -b             # cycles per frame
```

| File | What it shows |
|---|---|
| `hud.h` | two text helpers (`draw_int`, `draw_float`) |
| `loop.c` | the shape of a game loop: update, draw, `end_frame()` |
| `budget.c` | the cycle counter, and a workload you change with UP and DOWN |
| `overrun.c` | more work than a frame holds: two frames per pass |
| `timers.c` | frames and seconds, a countdown, blinking text, the date and time |
| `random.c` | `rand` and `srand`: the first values, seeds, ranges, a dice histogram |
| `states.c` | a title / play / game over state machine with an enum and switches |
| `states_table.c` | the same, with a table of function pointers |
| `ball.c`, `make_assets.py` | the complete demo: a bouncing ball with title, pause on START, a countdown and game over |
| `noendframe.c`, `afterframe.c`, `busywait.c` | the pitfalls: a missing `end_frame()`, drawing after it, a busy wait |

Clean with `rm -rf bin obj Make.sh Make.bat`.
