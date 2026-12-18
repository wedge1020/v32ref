**English** | [Español](18-tuning-profiles-and-benchmarks.es.md) | [Français](18-tuning-profiles-and-benchmarks.fr.md)

# 18. Tuning, profiles and benchmarks

> **Track:** experienced. Read [chapter 13](13-inlining-and-loops.md) first, and [chapter 16](16-what-compilers-tell-the-optimizer.md) for the hints. You need v32cc, v32opt, v32as, `packrom`, v32sim and Python 3.

`-O3` is a set of fixed choices: how far to unroll, how long a body may be, which loops are worth the words. They are reasonable for a program v32opt knows nothing about. This chapter is about doing better for one program that you can measure: moving the limits, telling v32opt where the time goes, and letting a script search for you.

## Contents

- [The job](#the-job)
- [Where the levels stand](#where-the-levels-stand)
- [The loop limits](#the-loop-limits)
- [One pass at a time](#one-pass-at-a-time)
- [A profile](#a-profile)
- [bench.py](#benchpy)
- [Comparing compilers and languages](#comparing-compilers-and-languages)
- [A method](#a-method)

## The job

[`job.c`](examples/ch18-tuning/job.c) has the shape of many game programs: one loop does nearly all the work, and the rest runs once or hardly at all.

```c
// run 200 times: this is where the cycles go
int mix( int start, int count )
{
    int i;
    int sum = 0;
    for( i = 0; i < count; i++ )
        sum += samples[ start + i ] * 3;
    return clip( sum % 4096 );
}
```

Around it are `setup()`, which fills two arrays once, and `verify()`, which checks one of them once. The program ends by storing its answer where [`lab.sh`](examples/ch14-partner/lab.sh) looks for it, so every build is checked as well as measured.

It is compiled with `-O1`, so that v32cc writes the [hints](08-your-language.md#c-with-v32cc-and-its--o1):

```sh
v32cc -O1 job.c -o var/raw.asm --no-build-scripts
{ echo '; expect: 175163'; cat var/raw.asm; } > var/job.asm
```

[`check.sh`](examples/ch18-tuning/check.sh) does this, makes the profile used below, and compares every lab number of the chapter with [`expected.txt`](examples/ch18-tuning/expected.txt). The commands that follow are run in `var/`:

```sh
$ sh ../../ch14-partner/lab.sh job.asm -O3
job, -O3: results ok, 243556 cycles, 474 words
```

## Where the levels stand

| Build | cycles | against as written | words |
|---|---:|---:|---:|
| as written | 514287 | | 291 |
| `-O1` | 514022 | −0.1% | 285 |
| `-O2` | 355053 | −31% | 221 |
| `-O3` | 243556 | −53% | 474 |
| `-Os` | 355053 | −31% | 221 |

`-O1` does almost nothing here: the cost is in the locals kept in memory, and moving them into registers starts at `-O2`. `-O3` buys another third for more than twice the words. `-Os`, which leaves out the passes that grow code, ends up where `-O2` does.

The hints matter more than any setting in this chapter. Compiled without `-O1`, the same program has no `;@hints` header, v32opt must assume that a call may change any register, and `-O3` reaches only 484361 cycles. Saying which convention the code follows brings it back:

| Compiled without `-O1`, then | cycles | words |
|---|---:|---:|
| `v32opt -O3` | 484361 | 392 |
| `v32opt -O3 --abi=caller-save` | 243697 | 428 |

> [!IMPORTANT]
> `--abi=caller-save` is a promise about all the code in the file. It is true for what v32cc writes; hand-written assembly or an `asm` block that expects a register to survive a call makes it false ([chapter 7](07-when-something-breaks.md)). With v32cc, prefer `-O1`: it writes the convention down, and a good deal more.

## The loop limits

Most of what `-O3` adds on this program is partial unrolling: copying the body of a loop so that the test and the jump run less often. Its limits are settings, `-f<name>=N` ([quick reference](21-quick-reference.md#options)).

| `-O3` with | copies per round | cycles | words |
|---|---|---:|---:|
| `-fno-loop-unroll-partial` | 1 | 301509 | 234 |
| `-floop-unroll-partial-factor=2` | 2 | 262866 | 376 |
| nothing more | 4 | 243556 | 474 |
| `-floop-unroll-partial-factor=8` | 8 | 234904 | 670 |

Each doubling saves about half as much as the one before: 38643 cycles from 1 copy to 2 (for 142 words), 19310 from 2 to 4 (98 words), 8652 from 4 to 8 (196 words).

The limits of full unrolling move the other kind of loop. `setup()` and `verify()` have loops of 64 rounds, above the default of 16:

```text
job, -O3 -floop-unroll-max-trips=64 -floop-unroll-max-size=512: results ok, 243308 cycles, 789 words
```

315 words for 248 cycles, in code that runs once. A global limit cannot tell the two kinds of loop apart. `#pragma unroll` can, loop by loop, if you may change the source ([chapter 16](16-what-compilers-tell-the-optimizer.md#requests-loops)), and a profile can without that.

## One pass at a time

Switching one pass off shows what it is worth *here*, with all the others in place:

| `-O3` and | cycles | difference | words |
|---|---:|---:|---:|
| (nothing) | 243556 | | 474 |
| `-fno-loop-invert` | 250594 | +7038 | 446 |
| `-fno-loop-hoist` | 249840 | +6284 | 476 |
| `-fno-loop-strength` | 243872 | +316 | 478 |
| `-fno-loop-index` | 243622 | +66 | 487 |
| `-fno-inline` | 243556 | 0 | 474 |

The differences do not add up to the total gain, because passes prepare code for each other. `inline` found nothing to do in this program. On another one it is the most valuable pass there is ([chapter 13](13-inlining-and-loops.md#on-real-programs)).

## A profile

A profile is a count of how often each line of the assembly ran. `v32prof.py`, a script that comes with v32opt, makes one: it assembles the program with debug output, runs it headless in v32sim until it halts or for `--frames` frames (60 by default), and writes the counts.

```sh
$ v32prof.py job.asm -o job.prof
v32prof: 514287 instructions executed, 165 lines covered -> job.prof
$ sh ../../ch14-partner/lab.sh job.asm -O3 --profile job.prof
job, -O3 --profile job.prof: results ok, 235048 cycles, 522 words
```

> [!IMPORTANT]
> Give v32opt the same unoptimized file that was profiled. The profile is by line number: after the source or the compiler changes, make it again.

With a profile, the loop passes judge each loop by its share of all executed instructions. A **hot** loop (2% or more) is unrolled harder: the limits double and the partial factor becomes 8. A **cold** one (below 0.1%) is not inverted or unrolled at all. The rest are treated as usual. Here `mix()` runs 97% of all instructions, `setup()` 1% and `verify()` 0.25%. So the loop in `mix()` is unrolled eight times, which gets nearly all that factor 8 gave (235048 against 234904) in 148 fewer words, since the other loops keep their four copies.

The two thresholds are percentages, `-fprofile-hot=N` and `-fprofile-cold=N`. The default for cold is cautious. Raised to 5, it covers `setup()` and `verify()`:

| `-O3` with | cycles | words |
|---|---:|---:|
| (no profile) | 243556 | 474 |
| `--profile job.prof` | 235048 | 522 |
| `--profile job.prof -fprofile-cold=5` | 236803 | 327 |

The last build is faster than plain `-O3` *and* 147 words smaller. It gives up 1755 cycles against the profile with default thresholds, 0.7%, to save 195 words.

`-Os --profile job.prof` is the same 355053 cycles and 221 words as `-Os`: a profile steers the loop passes, and the ones it steers do not run at `-Os`.

> [!TIP]
> A profile describes one run, and `v32prof.py` runs the program without input. A program that waits for a button only profiles its waiting: for the profiling build, make it do its work by itself (a demo mode). A loop whose lines did not run at all is not called cold for that: it is treated as if there were no profile.

## bench.py

`testing/bench/bench.py`, in the v32opt project, automates the tables above for a whole directory, the *suite*: it builds every program in it with every toolchain that applies, at every level, runs each build in v32sim, and checks that each still computes the answer in `expect.txt`. A program for it leaves its answer in a global named `result` and halts; [`suite/`](examples/ch18-tuning/suite/) holds `job.c` in that form.

```sh
python3 testing/bench/bench.py path/to/suite --profile --tune
```

The `V32CC`, `V32OPT`, `V32AS`, `V32SIM` (and so on) environment variables name the tools if they are not found by themselves. `--profile` adds a `+prof` row beside each level. `--tune` starts at `-O3`, tries every pass switched off and every loop limit moved, keeps the one change that helps most, and repeats until nothing does. For v32cc's build of `job.c`:

```text
== job / v32cc
scenario  words  cycles  size vs -O0  cycles vs -O0  note
--------  -----  ------  -----------  -------------  ----
-O0         288  514282        +0.0%          +0.0%      
-O1         282  514017        -2.1%          -0.1%      
-O2         218  355048       -24.3%         -31.0%      
-O3         425  243692       +47.6%         -52.6%      
-Os         218  355048       -24.3%         -31.0%      
-O1+prof    282  514017        -2.1%          -0.1%      
-O2+prof    218  355048       -24.3%         -31.0%      
-O3+prof    473  235184       +64.2%         -54.3%      
-Os+prof    218  355048       -24.3%         -31.0%      
tuned       585  235064      +103.1%         -54.3%      
```

and what `tuned` stands for:

```text
job / v32cc: -O3 -floop-unroll-partial-factor=8
    -O3: 243692 cycles, 425 words  ->  tuned: 235064 cycles (-1.7%), 585 words (+37.6%)
      + -floop-unroll-partial-factor=8           235064 cycles, 585 words
```

Here `-O0` means no v32opt at all. The numbers differ a little from the lab's because bench.py compiles its own way (`v32cc --standard`, then `v32opt --abi=caller-save`, since that output has no hints) and adds a few instructions of its own to read the clock.

By default `--tune` looks only for fewer cycles. `--tune-metric product` weighs cycles times words, `--tune-metric size` looks for the smallest, and `--tune-growth 25` refuses a build more than 25% bigger than `-O0`. The flag line it prints is what goes into your build: for a v32cc game, in [`V32OPT_FLAGS`](04-the-optimized-twin.md).

> [!NOTE]
> The search is greedy: one change at a time. Two settings that only help together are not found. And it tunes for *this* run of *this* program: measure again when the program changes much.

## Comparing compilers and languages

The suite that comes with bench.py, `testing/bench/primes/`, is one program (count the primes up to 512 in eight ways) written in assembly twice, in C, in C++ and in Lua. This is each build at its fastest setting, from the run with `--profile --tune`:

```text
== all builds, each at its fastest scenario (against the baseline)
build               scenario  words   cycles  speed vs base  size vs base
------------------  --------  -----  -------  -------------  ------------
primes / v32cc      -O3+prof   1026   987179          1.74x       +172.9%
primes / stock      -O3+prof   1098   987265          1.74x       +192.0%
primes / v32c++     -O3+prof   1165   987298          1.74x       +209.8%
primes / asm             -O3    428  1505425          1.14x        +13.8%
primes_tuned / asm     tuned    428  1505425          1.14x        +13.8%
primes / v32lua        tuned  13264  2600873          0.66x      +3427.7%
```

and each without v32opt:

```text
== all builds unoptimized (-O0)
build               words   cycles  speed vs base  size vs base
------------------  -----  -------  -------------  ------------
primes_tuned / asm    392  1508573          1.14x         +4.3%
primes / asm          376  1716670          1.00x         +0.0%
primes / v32cc        826  2961477          0.58x       +119.7%
primes / stock        821  2961486          0.58x       +118.4%
primes / v32c++       907  2961529          0.58x       +141.2%
primes / v32lua     14123  4962318          0.35x      +3656.1%
```

The baseline is the plain assembly. Read such a table narrowly:

- Compiled C starts at about 1.7 times the cycles of the plain hand-written program and ends well below it. v32opt turns a compiler's plain output into unrolled loops; it leaves much of the hand-written program as it found it ([chapter 17](17-writing-assembly-for-the-optimizer.md)). That says nothing about what the assembly *could* be if its author unrolled it too.
- The three C and C++ builds end within 120 cycles of each other: for this program they are the same program by the time v32opt is done.
- The Lua build's size is mostly its runtime library, which is paid once, not per line of your program.
- It is one program of tight arithmetic loops with no drawing. A game that spends its frame in calls to the console behaves differently ([chapter 5](05-choosing-a-level.md#four-games-five-builds-each)).

## A method

1. **Measure first**, with a check that the answer is right: `lab.sh` for a program that halts, [`levels.sh`](05-choosing-a-level.md#a-script-that-measures-every-level) for a game.
2. **Give v32opt what the compiler knows**: with v32cc, `-O1`.
3. **Try the levels.** If `-O2` or `-Os` is nearly as fast as `-O3`, the extra words buy little.
4. **Profile**, and look at the share of the hot loop. Try `--profile` with the default thresholds, then with a higher `-fprofile-cold` if size matters.
5. **Search**, with `bench.py --tune`, if the program can be run as a suite.
6. **Keep only what pays**, write the flags into the build, and run the checks of [chapter 6](06-is-it-still-my-game.md) on the result.

And know when to stop. On this program `-O3` with the hints was worth 270,000 cycles, nearly all of which is lost without them, and everything else in this chapter under 9,000. A better loop in the source is often worth more than any flag.

---

Previous: [Writing assembly for the optimizer](17-writing-assembly-for-the-optimizer.md) · Up: [Index](README.md) · Next: [Debugging optimized code](19-debugging-optimized-code.md)
