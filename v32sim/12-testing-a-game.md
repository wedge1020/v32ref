**English** | [Español](12-testing-a-game.es.md) | [Français](12-testing-a-game.fr.md)

# 12. Testing a game

Chapters 9 to 11 gave the pieces: batch scripts that check and set an exit status, input by frame, screenshots and the text screen. This chapter puts them together into a test suite for three games of the v32as series, **Pong**, **Snake** and **Starfall** (the scroller). Then it adds a smoke test that runs every cartridge of the tutorials and checks how each one ends.

The suite is in [`examples/tests/`](examples/tests/):

| File | What |
|---|---|
| [`run-tests.sh`](examples/tests/run-tests.sh) | runs every test and prints `PASS` or `FAIL` for each; the exit status is the number of failures |
| `pong/*.cmd`, `snake/*.cmd`, `starfall/*.cmd` | the batch scripts: what to run, what to check |
| `golden/*.png` | the reference screenshots |
| [`smoke.sh`](examples/tests/smoke.sh), [`smoke-expect.txt`](examples/tests/smoke-expect.txt) | the smoke test, and the cartridges that are meant to crash |

The games must be built first, in their folders (`./Make.sh` after v32as, as in chapter 10, or `make examples` at the top of v32ref). `make test` at the top of v32ref runs the suite and then the smoke test.

## Contents

- [What to test](#what-to-test)
- [Making runs repeatable](#making-runs-repeatable)
- [A test is a script and an exit status](#a-test-is-a-script-and-an-exit-status)
- [Pong: the title, two players, a lost game](#pong-the-title-two-players-a-lost-game)
- [Snake: food, a wall, and the memory card](#snake-food-a-wall-and-the-memory-card)
- [Starfall: shooting, losing, and the GPU budget](#starfall-shooting-losing-and-the-gpu-budget)
- [Golden screenshots](#golden-screenshots)
- [The runner](#the-runner)
- [When a test fails](#when-a-test-fails)
- [The same tests on another build](#the-same-tests-on-another-build)
- [A smoke test for every cartridge](#a-smoke-test-for-every-cartridge)
- [Summary](#summary)

## What to test

A game is hard to test from the outside: the interesting parts need a player, and their result is a picture. v32sim can stand in for the player and read more than the picture. There are three kinds of check, from the cheapest to the most fragile:

1. **Did the program get there?** `--expect-reach LABEL` (chapter 9): a point was scored, the game ended. It needs only the labels and survives most changes to the game.
2. **Is the state right?** `expect` on RAM words: the score, the lives, which screen is shown. It needs the RAM layout, which the games' sources document.
3. **Does it look right?** A screenshot compared byte for byte with one known to be good. It catches what the first two cannot (a sprite drawn in the wrong place, a wrong colour), and fails on *any* change to the picture, wanted or not.

A good suite has many of the first two and a few of the third.

## Making runs repeatable

A test must give the same result every time. A v32sim run with the same cartridge, BIOS, options and input is the same run, to the last cycle and the last pixel, with one exception: what the program reads from the outside world. Chapter 9 listed those: the date and time (`--fixed-clock`), the cycle counter (`--fixed-cycles`), and a random generator that starts at 1 on every reset unless `--seed` says otherwise.

The three games are easy cases. Each seeds its random generator from `TIM_FrameCounter` when START is pressed, so the same input gives the same game. That is also why the tests use StubBios: with StandardBios the frame counter is about 250 frames further on at the press, the seed differs, and so do the food's place in Snake and Pong's serves. The input counts cartridge frames, so it does not change with the BIOS, but the game would. If a test must run on both BIOSes, check things that do not depend on the seed, or give the program the same seed with `--seed` and a game that does not reseed.

## A test is a script and an exit status

Every test of the suite is one v32sim command that ends with status 0 when all is well. Most are batch sessions (chapter 9): `-q`, the input on the command line (chapter 10), the commands in a `.cmd` file given with `-C`:

```sh
v32sim -q --fast --input='START@30,UP@40-80' -C pong/lose.cmd bin/pong.v32
```

The session runs, checks, and stops at its first failed check with status 1. When it reaches the end of the file, every check passed: status 0.

## Pong: the title, two players, a lost game

Pong's RAM, from the top of `pong.asm`: the paddles at 0 and 1, the ball from 2 to 5, then `V_STATE` at 7 (0 title, 1 serve, 2 play, 3 point, 4 over), `V_WINNER` at 9, the two scores at 0x0B and 0x0C, `V_PLAYERS` at 0x0D. `label` gives each word a name, so the checks read as sentences and a failure names the word.

[`pong/title.cmd`](examples/tests/pong/title.cmd) checks the title screen. It is the one place where Pong's text is on the font grid (chapter 11), and the test uses that:

```text
# Pong's title screen: one player is chosen, and nothing moves until START.
label 0x00000007 state
label 0x0000000D players
run 20
expect state == 0
expect players == 1
expect console "> 1 PLAYER <"
```

[`pong/two.cmd`](examples/tests/pong/two.cmd) is chapter 10's two-player run, made into checks. It runs with `--input='DOWN@10,START@20,UP@30-49' --input2='DOWN@30-49'`:

```text
label 0x00000000 left_y
label 0x00000001 right_y
label 0x00000007 state
label 0x0000000D players
run 60
expect players == 2
expect state == 1
expect left_y == 28
expect right_y == 268
```

At console frame 60 the game is still serving (state 1): the ball waits 60 frames in the middle.

[`pong/lose.cmd`](examples/tests/pong/lose.cmd) plays a whole game. With `--input='START@30,UP@40-80'` the left paddle goes to the top and stays there, and the computer wins 7 to 0. The game is over (state 4) before frame 2000:

```text
label 0x00000007 state
label 0x00000009 winner
label 0x0000000B score_left
label 0x0000000C score_right
run 2000
expect state == 4
expect winner == 2
expect score_left == 0
expect score_right == 7
```

This one test covers serving, scoring, the computer's paddle, the end of a game and the winner. A whole game takes about 0.1 seconds with `--fast`.

The fourth Pong test is chapter 9's one-liner, kept as it is: `--expect-reach _award_point` with the same input.

## Snake: food, a wall, and the memory card

Snake starts with its head on cell (11, 8), heading right, and moves a cell every 10 frames. With START at cartridge frame 10, the first piece of food lands on cell (12, 0): straight above the cell the head reaches at its first move. So `UP@22-24`, between the first move and the second, sends the snake up to the food, and then into the top wall. (That was found the way chapter 10 found Pong's input: by dumping the RAM, `--dump=17`, at a few frames.)

[`snake/eat.cmd`](examples/tests/snake/eat.cmd), run with `-M card.bin --input='START@10,UP@22-24'`:

```text
label 0x0000000A state
label 0x0000000C eaten
label 0x0000000D score
label 0x0000000E best
run 30
expect state == 1
run 100
expect eaten == 1
expect score == 10
expect best == 10
expect state == 2
```

Snake keeps its best score on the memory card. `-M FILE` inserts a card, and v32sim writes the card's changes back to the file. So a second run with the same card must start with the best score already known. [`snake/best.cmd`](examples/tests/snake/best.cmd), with `-M card.bin` and no input:

```text
label 0x0000000A state
label 0x0000000E best
run 5
expect state == 0
expect best == 10
```

The two tests depend on each other, and on a blank card to begin with: the runner makes a new one each time with the v32as series' `make_card.py`. A third test, `snake/wall`, is `--expect-reach _game_over` with START only: a snake that never turns hits the right-hand wall at console frame 222.

## Starfall: shooting, losing, and the GPU budget

Starfall's RAM starts with `VAR_STATE` (0 title, 1 play, 2 end), then the frame counter, the score at 3, the lives at 4, the level and `VAR_WON` at 6 (see `defs.inc`).

[`starfall/fire.cmd`](examples/tests/starfall/fire.cmd), with `--input='START@30,A@60-600'` (the gun fires while A is held):

```text
label 0x00000000 state
label 0x00000003 score
label 0x00000004 lives
run 400
expect state == 1
expect score > 0
expect lives == 3
expect stats gpu.dropped.max == 0
```

The last line is a performance test. `stats` counts what the GPU did each frame. `gpu.dropped` is the number of draws dropped because the frame's pixel budget was spent, and `.max` is its largest value over the run. A level that grows too busy for the console fails this test, though it looks fine in a screenshot of a quiet moment. The same goes for `cpu.cycles.max` and the CPU's budget of 250,000 cycles a frame.

The score is checked as `> 0` rather than an exact number: a test that checks only what it means ("shooting scores points") needs no change when a later version gives more points per enemy.

[`starfall/idle.cmd`](examples/tests/starfall/idle.cmd), with START only: an idle ship loses its three lives, and the end screen says GAME OVER (`VAR_WON` 0) before frame 1100.

## Golden screenshots

Four screens are kept in [`golden/`](examples/tests/golden/): Pong's title (cartridge frame 10) and a game (frame 120), Snake just after eating (frame 110), Starfall in play (frame 200). Each test takes the same screenshot again and compares the files with `cmp`:

```sh
v32sim -r -q -x --fast --max-frames=210 --noextra --screenshot-at=200 --screenshot-file=out/starfall-play.png \
    --input='START@30,A@60-600' bin/scroller.v32 < /dev/null
cmp -s out/starfall-play.png golden/starfall-play.png
```

![golden/starfall-play.png: Starfall at cartridge frame 200, firing](examples/tests/golden/starfall-play.png)

Comparing PNG files byte for byte works because v32sim writes the same bytes for the same pixels, on any host. `--noextra` makes sure that a grid or outlines turned on somewhere else (a `V32SIM` wrapper, say) do not end up in the picture.

`./run-tests.sh --golden` writes the reference screenshots again. Run it only after looking at the new pictures: it makes the current game the reference, bugs included.

## The runner

[`run-tests.sh`](examples/tests/run-tests.sh) is a plain shell script. Three functions do the work:

- `check NAME STATUS COMMAND...` runs a command with its output in `out/NAME.log`, and passes if the exit status is STATUS;
- `session NAME CART OPTIONS...` is `check` for `v32sim -q --fast OPTIONS -C NAME.cmd CART`;
- `shot NAME CART FRAME OPTIONS...` takes a screenshot and compares it with `golden/NAME.png`.

The tests themselves are one line each:

```sh
session pong/title "$PONG"
session pong/two   "$PONG" --input='DOWN@10,START@20,UP@30-49' --input2='DOWN@30-49'
session pong/lose  "$PONG" --input='START@30,UP@40-80'
check   pong/point 0 "$V32SIM" -r -q -x --fast --max-frames=600 --expect-reach _award_point \
                       --input='START@30,UP@40-80' "$PONG"
...
shot starfall-play "$STARFALL" 200 --input='START@30,A@60-600'
```

```text
$ ./run-tests.sh
PASS  pong/title
PASS  pong/two
PASS  pong/lose
PASS  pong/point
PASS  snake/wall
PASS  snake/eat
PASS  snake/best
PASS  starfall/fire
PASS  starfall/idle
PASS  shot-pong-title
PASS  shot-pong-play
PASS  shot-snake-eat
PASS  shot-starfall-play
13 passed, 0 failed
```

The whole suite takes about half a second. Its exit status is the number of failures, so `make`, a git hook or a CI job can run it as it is.

## When a test fails

A failed `expect` names the word, the value found and the value expected, on stderr, which the runner keeps in the log and shows. Here `snake/best.cmd` is changed to expect a best score of 20:

```text
FAIL  snake/best: exit status 1, expected 0
      [expect] FAILED: [0x0000000E] == 0x00000014 (the two sides are 0x0000000A and 0x00000014)
```

A screenshot that differs says which files to look at:

```text
FAIL  shot-pong-title: out/pong-title.png differs from golden/pong-title.png
      [screenshot] frame 10: wrote out/pong-title.png
```

To find out why, rerun the test's command by hand, without `-q`, and stop where it goes wrong: a breakpoint (chapter 5) at the routine that should have run, a watchpoint (chapter 5) on the word that holds the wrong value, `screengrid` and `highlight` (chapter 11) on the screenshot. The test gives the exact input and frame, which is most of what is needed.

## The same tests on another build

The tests use labels and RAM addresses, not code addresses. So they also pass on any build of the same source that keeps its variables where they are. `OPT=Opt` runs them on the optimized twins (`pongOpt.v32` and the others, from `make examples OPT=1`):

```text
$ OPT=Opt ./run-tests.sh | tail -n 1
13 passed, 0 failed
```

The screenshots are the same too: v32opt changed the code, not what it draws. This is a good use for a suite: when a new version of an assembler, compiler or optimizer comes out, the tests say whether the games still play the same. `GAMES=DIR` points the suite at games built elsewhere (with the same RAM layout), and `V32SIM=PATH` at another v32sim.

## A smoke test for every cartridge

The tutorials have hundreds of example cartridges, and most have nothing to check beyond "it runs". [`smoke.sh`](examples/tests/smoke.sh) runs every `bin/*.v32` under the v32as, v32cc and v32sim examples for 300 frames with no input, and looks at the exit status of `-x`: 0 (it halted) or 2 (still running) are fine; 3, a CPU error, is not.

The first run of it found 20 failures, and all of them were meant: v32sim's own crash examples from chapter 6, the v32as series' demos of CPU errors and of a missing memory card, preprocessor demos that are not programs and run off their end, and a BIOS of one's own, which is not a cartridge at all (status 21). A smoke test needs a list of such exceptions, or it is ignored after its first red run. [`smoke-expect.txt`](examples/tests/smoke-expect.txt) gives each one the status it must end with:

```text
# v32sim's crash examples (chapter 6): every one of them crashes on purpose
*/crash/bin/*.v32                       3
...
*/ch16-advanced/mybios/bin/bios.v32     21
```

This way a crash example that stops crashing is a failure too.

```text
$ ./smoke.sh
399 cartridges, 0 failed
```

A test that also runs with `--dirty-ram` ([chapter 9](09-scripts-and-batch-mode.md#runs-that-repeat)) catches a program that counts on RAM being zero.

It takes about 20 seconds. Give it folders to run only those (`./smoke.sh ../crash`), and `FRAMES=1000` for longer runs.

## Summary

| To... | Use |
|---|---|
| check that a part of the program runs | `--expect-reach LABEL` |
| check state | a `.cmd` with `label`, `run N` and `expect`, run with `-q --input=... -C FILE` |
| test a save on the memory card | two runs with the same `-M card.bin`, from a blank card |
| test the frame budget | `expect stats gpu.dropped.max == 0`, `expect stats cpu.cycles.max < N` |
| compare the screen with a reference | `--screenshot-at=N --noextra`, then `cmp` |
| keep runs repeatable | StubBios, scripted input, `--seed`, `--fixed-clock`, `--fixed-cycles` |
| run every cartridge | `smoke.sh`, with a list of expected crashes |

Chapter 13 will measure where a game's frame goes: frame statistics, GPU costs and the profiler.

---

← [11. Seeing the screen](11-seeing-the-screen.md) · [Index](README.md) · [13. Performance](13-performance.md) →
