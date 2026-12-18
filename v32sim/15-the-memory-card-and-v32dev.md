**English** | [Español](15-the-memory-card-and-v32dev.es.md) | [Français](15-the-memory-card-and-v32dev.fr.md)

# 15. The memory card and v32dev

The memory card is the one part of a Vircon32 that outlives a power-off: 262,144 words that a game can read and write like RAM, at `0x30000000`, when a card is in. Games keep high scores and saved games there. The v32io project found a second use for it: **v32dev** turns the end of the card into a mailbox through which a cartridge talks to programs on the computer that runs the emulator, so it can read and write that computer's files and talk to a terminal.

This chapter covers both. The first half is the card itself: card files, the v32as series' **Snake**, which keeps its best score on the card, and what happens when the card changes under a running game. The second half is v32dev, with a small C cartridge, `visits`, and the v32dev host that is built into v32sim.

The programs:

- Snake, from the v32as series (`v32as/examples/snake`, built as in chapter 12). The sessions for it are in [`examples/card/`](examples/card/) and run from there.
- `visits`, in [`examples/visits/`](examples/visits/): a v32cc program that uses v32io's v32dev library. Its [`Makefile`](examples/visits/Makefile) builds it; see [Building visits](#building-visits).

## Contents

- [Card files](#card-files)
- [Snake's best score](#snakes-best-score)
- [Changing the card under a running game](#changing-the-card-under-a-running-game)
- [What v32dev is](#what-v32dev-is)
- [A cartridge that talks to its computer](#a-cartridge-that-talks-to-its-computer)
- [Building visits](#building-visits)
- [The native host: --v32dev-host](#the-native-host---v32dev-host)
- [Opening a channel](#opening-a-channel)
- [Looking at the mailbox: dev and mailbox](#looking-at-the-mailbox-dev-and-mailbox)
- [Leaving the card file alone: V32DEV_SERVER](#leaving-the-card-file-alone-v32dev_server)
- [Other hosts](#other-hosts)
- [Summary](#summary)

## Card files

A card is a file: the eight characters `V32-MEMC`, then the card's 262,144 words, four bytes each, least significant byte first. That is 1,048,584 bytes. A blank card is all zeros after the header. The v32as series' [`make_card.py`](../v32as/examples/ch14-data/make_card.py) writes one:

```sh
$ cd v32sim/examples/card
$ python3 ../../../v32as/examples/ch14-data/make_card.py best500.memc
wrote best500.memc 1048584 bytes
```

`-M FILE` (`--memcfile=FILE`) inserts it. v32sim checks the header and the size, and then keeps the file in step with the card as the emulator does: a write marks its 256-word page, and the marked pages are written to the file at the end of each frame. A run that crashes keeps everything up to its last complete frame. A read-only file is loaded with a warning and never written.

Without `-M` there is no card: `MEM_Connected` reads 0, and reading or writing the card's addresses is a CPU error (chapter 6). A game must check `MEM_Connected` before it touches the card.

## Snake's best score

Snake keeps two things on the card: a 20-word signature, the text `V32AS SNAKE` padded with zeros, so that it recognizes its own card, and its best score in the word after it, `0x30000014`. At start-up `_load_best` reads the best score from a card that carries the signature; when a game beats it, `_save_best` writes the signature and the new best.

Chapter 12's `snake/eat.cmd` plays one game that scores 10. Run it on the new card, then look at the card with [`best500.cmd`](examples/card/best500.cmd), which also gives it a better score to beat:

```sh
$ v32sim -q --fast -M best500.memc --input='START@10,UP@22-24' \
    -C ../tests/snake/eat.cmd ../../../v32as/examples/snake/bin/snake.v32 </dev/null
$ v32sim -q --fast -M best500.memc ../../../v32as/examples/snake/bin/snake.v32 < best500.cmd
```

```text
&card/s: "V32AS SNAKE"
card_best(0x30000014)/d: 10
card_best(0x30000014)/d: 500
```

The card's addresses are ordinary memory to v32sim's commands. `label` names them, `print` reads them and `set` writes them, and the change reaches the file at the end of the next frame, which is why the script runs one frame after the `set`. (`print/s` takes its value as the *address* of a string, as chapter 4 explained, so the string at the start of the card is `&card`, not `card`.)

The file can be read without v32sim too. The signature is the first word after the header; the best score is word 20, at byte 8 + 20 × 4 = 88:

```sh
$ od -A d -t d4 -j 8 -N 96 best500.memc
0000008          86          51          50          65
0000024          83          32          83          78
0000040          65          75          69           0
0000056           0           0           0           0
*
0000088         500           0           0           0
0000104
```

`86 51 50 65` is `V32A`, one character per word. A new run of Snake with this card starts with a best score of 500.

## Changing the card under a running game

Chapter 8 showed `load memc:FILE` and `unload memc`: take the card out, or put another in, while the game runs. On the console, a player can do the same between two games. It is worth testing, because a game that reads the card only once can be caught out.

[`swap.cmd`](examples/card/swap.cmd) starts Snake with no card, puts the card with the best score of 500 in at frame 5, after start-up, and plays the same game as before:

```sh
$ cp best500.memc swap.memc
$ v32sim -q --fast --input='START@10,UP@22-24' ../../../v32as/examples/snake/bin/snake.v32 < swap.cmd
```

```text
best(0x0000000E)/d: 0
&card/s: "V32AS SNAKE"
card_best(0x30000014)/d: 500
state(0x0000000A)/d: 2
score(0x0000000D)/d: 10
best(0x0000000E)/d: 10
card_best(0x30000014)/d: 10
```

The game is over with a score of 10, which Snake took for a new best, because the best it knew of was the 0 it read at start-up when there was no card. So it saved 10 to the card, over the 500 that was there. **A best score of 500 is lost.** Snake reads the card at start-up only, and trusts what it read from then on.

The fix is a small change to Snake: read the card again when a game starts (call `_load_best` from `_new_game`), or have `_save_best` compare with the score on the card before it writes. The test above, with `expect card_best == 500` at its end, is the check for that fix. This kind of bug never shows when the card is in from power-on to power-off, which is how most testing is done.

The opposite case, taking the card out, is safe in Snake: `_save_best` checks `MEM_Connected` first, and in v32sim `unload memc` makes it read false at once:

```text
v32sim> unload memc
v32sim> print MEM_Connected
0x600/B: FALSE (MEM_Connected)
```

## What v32dev is

The console has no files, no network and no terminal. v32dev, from the [v32io project](https://github.com/wedge1020/v32io), adds them without changing the console: it reserves the **last 16,384 words of the memory card** as a mailbox, and a program on the computer, the **host**, reads and writes the same words. The mailbox has a header and four **channels**. Each channel has a host part and a cartridge part, with two rings, one for each direction, and a few words that say what kind of device the host serves there (a storage device, a serial line, a network socket) and whether each side is present.

```mermaid
flowchart LR
    subgraph console [the cartridge]
        prog[program<br/>serial.h, storage.h]
    end
    subgraph card [memory card, last 16384 words]
        hdr[header] --- ch0[channel 0<br/>rings] --- ch1[channel 1<br/>rings] --- ch23[channels 2, 3]
    end
    subgraph host [the host]
        dev0[serial: a terminal,<br/>a file, a TCP port]
        dev1[storage: a file<br/>as a disk]
    end
    prog <--> ch0
    prog <--> ch1
    ch0 <--> dev0
    ch1 <--> dev1
```

The host can be one of three things: `v32dev.py serve`, a Python program of the v32io project that works on the card *file* while an emulator runs; a patched official emulator with a built-in server; or v32sim's own **native host**, which works on the card's memory directly. This chapter uses the last.

The cartridge side is a C library in v32io, `lib/v32dev/`: `v32dev.h` for the mailbox, `storage.h` for a block device (read and write sectors of the host's file) and `serial.h` for a stream of words (a terminal). The library's manual pages and `docs/v32dev/PROTOCOL.md` in v32io are the reference. This chapter uses v32io `20261105-dev`.

## A cartridge that talks to its computer

[`visits.c`](examples/visits/visits.c) uses two channels. On channel 1 it expects a storage device, in which word 0 of the host's file counts the visits: it reads it, adds one, and writes it back. On channel 0 it expects a serial device: it sends a greeting, then sends back every word it receives, in capitals, until the host hangs up. The screen shows the visit number and how many lines it echoed.

The storage part:

```c
    if (storage_wait_ready (&disk, 60))
    {
        count[0] = 0;
        storage_read_words  (&disk, 0, count, 1);
        count[0] = count[0] + 1;
        storage_write_words (&disk, 0, count, 1);
        storage_flush       (&disk);
        visits   = count[0];
    }
```

`storage_wait_ready` ends frames until the host has answered (at most 60 here). The reads and writes wait for their answers in the same way: each one is a request through the rings, and the host answers at the end of a frame. Then the serial part, once a frame:

```c
    while (true)
    {
        draw ();
        end_frame ();
        serial_probe  (&term);
        storage_probe (&disk);
        ...
        c = serial_getc (&term);
        while (c >= 0)
        {
            ...                          // capitals, count the lines
            serial_putc (&term, c);
            c = serial_getc (&term);
        }

        // the host hung up, and everything it sent has been read
        hung_up = serial_hup (&term);
    }
```

The library wants `serial_probe` (and `storage_probe`) called once in every frame: that is how it notices a host that comes or goes.

## Building visits

The headers must be on v32cc's include path. v32io's `make sysinstall COMPONENTS=v32dev` installs them in the DevTools' `include` folder, where the Makefile looks for them; with a copy of the v32io project instead, point `V32IO` at it:

```sh
$ cd v32sim/examples/visits
$ make V32IO=~/src/v32io
v32cc -g -I /home/you/src/v32io/lib/v32dev visits.c -o obj/visits.asm --rom-xml obj/visits.xml --no-build-scripts
v32as -g obj/visits.asm
packrom obj/visits.xml -o bin/visits.v32
```

(`make examples` at the top of v32ref builds it too, with `V32IO` in the environment if the headers are not installed.) Without a card, or with a card but no host, the program says so:

![visits with no devices: "no storage device on channel 1", "no serial device on channel 0"](images/ch15-visits-nodevices.png)

## The native host: --v32dev-host

`--v32dev-host=N=SPEC` serves channel N with a device of v32sim's own, from the first frame. It needs a card (`-M`) that it can turn into a mailbox: a blank one is formatted the first time, as `v32dev.py format` would. A card whose last 64 KiB hold other data is refused, unless `--v32dev-host-force` is given.

```sh
$ python3 ../../../v32as/examples/ch14-data/make_card.py card.memc
$ v32sim -r -q --fast --max-frames=300 -M card.memc \
    --v32dev-host=0=serial:stdio,in=typed.txt,hangup \
    --v32dev-host=1=storage:disk.bin,create=8 bin/visits.v32 </dev/null
hello from vircon32, visit 1
HELLO THERE
SECOND LINE
$ v32sim -r -q --fast --max-frames=300 -M card.memc \
    --v32dev-host=0=serial:stdio,in=typed.txt,hangup \
    --v32dev-host=1=storage:disk.bin,create=8 bin/visits.v32 </dev/null
hello from vircon32, visit 2
HELLO THERE
SECOND LINE
$ od -A d -t d4 -N 16 disk.bin
0000000           2           0           0           0
0000016
```

![visits after its third run: visit number 3, lines echoed 2, the host hung up](images/ch15-visits.png)

Channel 0 is a terminal: what the program writes goes to standard output (the low 8 bits of each word), and what it reads comes from [`typed.txt`](examples/visits/typed.txt); `hangup` hangs up once the file has been delivered, which ends the program's loop. Channel 1 is the file `disk.bin` as a disk: `create=8` makes it 8 sectors long if it does not exist yet, and the second run found the count of the first.

The devices:

| SPEC | Device |
|---|---|
| `storage:FILE` | the file as a block device: 128-word sectors, 4 bytes a word |
| `storage:FILE,bytes` | one byte of the file per word, 512-word sectors (for text files) |
| `...,ro` / `...,sector=N` / `...,create=S` | read-only; another sector size; create the file with S sectors |
| `serial:stdio` | standard output; input from standard input in an unattended run (`-r`), its end being a hang-up |
| `serial:echo[,hup=N]` | what the program writes comes back to it (hang up after N words) |
| `serial:tcp=PORT` | a TCP port on 127.0.0.1, for one client at a time (`nc 127.0.0.1 PORT`) |
| `...,in=FILE`, `...,out=FILE`, `...,hangup` | v32sim's additions: feed FILE to the program, copy its output to FILE, hang up when `in=` is delivered |

The native host answers at the end of every frame, with no clock involved, so a run with it is **repeatable**: the same card, file and input give the same result, byte for byte. That makes it the host for tests. `save` and `restore` (chapter 8) keep its state too, queues and counters included.

## Opening a channel

A channel has two ends, and either can come and go: the host can be restarted, the program can be reset. So the protocol starts every conversation clean. When the program **opens** a channel (in `serial_wait_ready`, the first time it sees the host ready), it throws away whatever was left in the rings, and tells the host by counting up its session number. The host, seeing the new session, throws away what it was still holding for the old one.

[`sessions/look.cmd`](examples/visits/sessions/look.cmd) shows this, on a new card. (In a session, standard input is the command file, so the terminal's input comes from `in=` only.)

```sh
$ v32sim -q --fast -M card.memc --v32dev-host=0=serial:stdio,in=typed.txt \
    --v32dev-host=1=storage:disk.bin,create=8 bin/visits.v32 < sessions/look.cmd
```

```text
channel 0: serial (char kind 1), host attached, program closed, session 838860801/0, h2c(head=24 tail=0) c2h(head=0 tail=0) [native]
channel 1: storage (block kind 1), host attached, program closed, session 838860802/0, h2c(head=0 tail=0) c2h(head=0 tail=0) [native]
...
hello from vircon32, visit 1
HELLO THERE
SECOND LINE
channel 0: serial (char kind 1), host attached, program open, session 838860801/1, h2c(head=48 tail=48) c2h(head=53 tail=53) [native]
channel 1: storage (block kind 1), host attached, program open, session 838860802/1, h2c(head=272 tail=272) c2h(head=146 tail=146) [native]
```

Before the first frame the host has already put the 24 characters of `typed.txt` in channel 0's ring toward the program (`h2c`, head 24, tail 0), but the program has not opened the channel. When it does, those 24 are thrown away, and `in=` is fed again for the new session: after ten frames the host has sent 48 words in all, and the program has read them all (head = tail = 48). From the program it received 53: the 29 of the greeting and 24 echoed.

Two consequences, both met while writing `visits`:

> [!IMPORTANT]
> **Input that arrives before the program opens the channel is lost.** `serial:stdio` reads standard input as soon as it can. Redirected from a file, the whole file arrives in the first frame, is thrown away when the program opens the channel, and the end of the file hangs up:
>
> ```text
> $ v32sim -r -q --fast --max-frames=300 -M card.memc --v32dev-host=0=serial:stdio \
>     --v32dev-host=1=storage:disk.bin bin/visits.v32 < typed.txt
> hello from vircon32, visit 2
> ```
>
> No lines come back. `v32dev.py serve` behaves the same way. Use `in=FILE`, which is fed again at every opening, or a person or program that sends its input later (`(sleep 1; cat typed.txt) | v32sim ...` works, in real time).

> [!IMPORTANT]
> **Check for a hang-up only after the host has seen the opening.** The host notices the program's new session at the end of the frame, so in the frame in which the program opens the channel it still sees the old conversation's status. A first version of `visits` called `serial_hup` straight after `serial_wait_ready`. In a run with `hangup` (where the old conversation had ended with a hang-up), it saw that stale hang-up and stopped before the host could send anything. The loop above calls `end_frame` before it reads or tests anything.

## Looking at the mailbox: dev and mailbox

`dev` (or `dev info`) lists the four channels, one line each: the device type, whether the host and the program are present, the two session numbers (host/program), and the ring indices. `mailbox N` shows one channel in detail:

```text
Memory card 'card.memc'
  file    : open, read-write
  saving  : up to date, 6 flushes, 1792 words written
  mailbox : LIVE  emulator heartbeat 11, host area read 11 times, host changed it 0 times
  ch1  block:storage (type 0x01000001)  host ALIVE (beat 12, quiet 0 frames, session 838860802)
      program: open (session 1)   status host [READY ] program [-]
      host->program  head 272 tail 272: 0 words waiting
      program->host  head 146 tail 146: 0 words waiting
      native host: storage 'disk.bin', sector 128 words, 8 sectors, read 2 write 1 flush 1 bad 0
      host descriptor: 80 8 0 F 0 0 0 0
      program request: 0 0 0 0 0 0 0 0
```

The native host's line counts the requests: two reads, one write, one flush. `storage_read_words` read sector 0; `storage_write_words`, which changes only one word of the sector, read it again so as to write the other 127 back unchanged. The host descriptor is the device's geometry, in hexadecimal: 0x80 = 128 words a sector, 8 sectors, no flags, 15 sectors at most per request. Words waiting in a ring are listed after these lines, and for a serial channel as text too, which is the quickest way to see what a program has sent but the other side has not read.

On a card that is not a mailbox, `mailbox` says so (`mailbox : none (no v32dev header on the card)`), and `dev` suggests `dev format`. The other forms change the host while the program runs:

| Command | Does |
|---|---|
| `dev format [force] [N=TYPE ...]` | make the card a mailbox now (`force` over other data), with channel types for an external host |
| `dev attach N SPEC` | serve channel N with a new device |
| `dev detach N` | take the device away: the program sees the host go |
| `dev swap N SPEC` | another device in its place: the program sees a new session, like a changed disk |

`dev detach` and `dev swap` are how to test that a program copes with a host that goes away, which on a real setup happens whenever someone stops `v32dev.py`.

## Leaving the card file alone: V32DEV_SERVER

`--v32dev-host` writes the mailbox into the card file, so the card is a v32dev card afterwards. The patched emulator of the v32io project has another way: a server that puts the mailbox in memory only, set up by environment variables. v32sim reads the same ones, so one setup serves both:

```sh
$ V32DEV_SERVER=1 V32DEV_CH0=serial:stdio,in=typed.txt,hangup V32DEV_CH1=storage:disk.bin \
    v32sim -r -q --fast --max-frames=200 -M plain.memc bin/visits.v32 </dev/null
hello from vircon32, visit 4
HELLO THERE
SECOND LINE
$ cmp plain.memc plain0.memc && echo "card file unchanged"
card file unchanged
```

(`plain0.memc` is a copy of the blank card from before the run.) With `V32DEV_SERVER` set, the program sees a live mailbox, but none of it ever reaches the file, and a game's own saves on the rest of the card are written as usual. `--v32dev-host` options still work and win over `V32DEV_CHN` for their channel. `V32DEV_DISABLE=1` does the opposite: the card stays an ordinary card, and no host starts.

## Other hosts

With an **external host**, `v32dev.py serve card.memc --ch1 storage:disk.bin` in another terminal, v32sim reads the host's part of the mailbox from the card file at the start of every frame. That host keeps a heartbeat by the wall clock, so run in real time (chapter 14), and expect a run not to be repeatable: when the host answers depends on the two programs' timing. `--v32dev-doorbell[=MS]` makes v32sim give the host a few milliseconds to answer each request at once, instead of at the next frame, for programs that make many small requests. The v32sim README's section *Memory Card and v32dev* has the details. For tests, prefer the native host.

## Summary

| To... | Use |
|---|---|
| make a blank card | `make_card.py FILE` (`V32-MEMC` + 262,144 zero words) |
| insert a card | `-M FILE`; changes reach the file at the end of each frame |
| read or change the card | `label`, `print`, `set` on `0x30000000` and up; `od -j 8` on the file |
| change cards while a game runs | `load memc:FILE`, `unload memc` |
| serve v32dev devices | `-M card --v32dev-host=N=storage:FILE` or `=serial:stdio\|echo\|tcp=PORT` |
| feed a serial channel | `in=FILE[,hangup]`, not a redirected standard input |
| see the mailbox | `dev`, `mailbox N` |
| change devices while running | `dev attach`, `dev detach`, `dev swap` |
| keep v32dev out of the card file | `V32DEV_SERVER=1`, `V32DEV_CH0`..`V32DEV_CH3` |

Chapter 16 is about language aids: what v32sim knows about cartridges written in Lua and C, the v32lua heap, and recording what a program sends to the GPU and the SPU.

---

← [14. Speed](14-speed.md) · [Index](README.md) · [16. Language aids and traces](16-language-aids-and-traces.md) →
