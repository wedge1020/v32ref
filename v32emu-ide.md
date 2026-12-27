**English** | [Español](v32emu-ide.es.md) | [Français](v32emu-ide.fr.md)

# Following along in the v32emu IDE

[v32emu](https://github.com/wedge1020/v32emu) is a Vircon32 emulator for the desktop and the web browser. Its web version comes with an **IDE**: an editor, the v32tools (v32cc, v32c++, v32csharp, V32BASIC, v32lua, v32as and v32opt), editors for pictures, tile maps, music and sounds, and the emulator with v32sim's debugger, all in one web page. Nothing has to be installed, so it is the shortest way to try what these tutorials teach.

The IDE can also show the tutorials themselves. They open in a pane beside your program, and the examples open as projects that you can run and change.

## Contents

- [Getting the IDE](#getting-the-ide)
- [Reading and running](#reading-and-running)
- [Building: the commands and the button](#building-the-commands-and-the-button)
- [Pictures, maps and sounds](#pictures-maps-and-sounds)
- [Debugging](#debugging)
- [What stays on the command line](#what-stays-on-the-command-line)
- [For teachers](#for-teachers)

## Getting the IDE

There are three ways, from least to most work:

- **On the web.** [wedge1020.github.io/v32ref](https://wedge1020.github.io/v32ref/) has a page for each series, with its language only, the series open and its first program loaded. Your projects are kept in your browser, on your computer; export what matters. A school or a club can host the same pages itself.
- **From a release.** The zip `v32emu-VERSION-web.zip` of [v32emu's releases](https://github.com/wedge1020/v32emu/releases) has everything in one folder, these tutorials included. Put the folder on a web server, or serve it on your own computer: `python3 -m http.server` in that folder, then open `http://localhost:8000/ide.html`. The file `v32ide.html` in it is the whole IDE in one page, and opens from the disk with a double-click.
- **From the sources.** `make web ide V32REF=../v32ref` in v32emu, as its [IDE document](https://github.com/wedge1020/v32emu/blob/main/docs/IDE.md) describes.

> [!NOTE]
> A page that was opened from the disk may not read the files beside it. In `v32ide.html` the tutorials therefore come from GitHub, or from a `.zip` file that you choose: the pane asks. `make library-zip` in v32ref makes that file, and the browser keeps it.

## Reading and running

1. Press **Tutorials**, at the top left. The pane lists the series; the one for your project's language is open.
2. Choose a chapter. Its examples are listed under its title, and each link to a program in the text begins with a ▶.
3. Click an example. It becomes a project of its own, with the files it needs. Press **Run** (Ctrl+Enter, on a Mac Cmd+Enter).
4. Change it. The project is yours; the tutorial's own copy stays as it is. When you open the same example again, the IDE asks whether to go on with your copy or to begin anew.

Listings have two buttons: **Copy**, and **Insert**, which puts the listing into your program where the cursor is. **F1** in the editor looks up the word at the cursor: an instruction or an I/O port in the [assembly reference](asmref.md), or a function of the Lua libraries. The border of the pane can be dragged, and the IDE remembers the page and the place where you stopped.

Some examples exist to show an error message. They do not build, and the IDE says so when it opens one.

## Building: the commands and the button

The chapters build with commands, and it is worth knowing them. **Build** and **Run** do the same steps. This is what a chapter does, and what happens in the IDE:

| In the chapters | In the IDE |
| --- | --- |
| `v32cc game.c -o obj/game.asm --rom-xml obj/game.xml`, `v32lua`, `v32c++`, `v32csharp`, `V32BASIC` | **Build**. The Output pane shows each command with its options |
| `./Make.sh`: assemble, convert the pictures and sounds, `packrom` | also **Build** |
| `--hosted`, `--int`, `--alloc=gc`, `-Wextra` and other options | **Options…**, a line for each tool |
| the optimized twin, `gameOpt.v32` | **Options…**, *Optimize with v32opt*, with the level |
| start the emulator with `bin/game.v32` | **Run** |
| look at `obj/game.asm` | not shown; build on the command line to read it |
| the cartridge, `bin/game.v32` | **Get .v32** saves it as a file |

Error messages are the tools' own. They are listed in the Output pane, where a click goes to the line. The tools are the same programs, compiled for the browser, and they make the same assembly and the same cartridges.

`Make.sh`, `Make.bat` and Makefiles are not run. The IDE only reads a few facts from them, such as the folders given with `-I`. To take a project to the command line, use **Export**; to bring one from there, **Import** or **Open folder**.

## Pictures, maps and sounds

A click on a file opens the editor for its kind:

- `.png`: the texture editor. It also marks regions and hotspots, and writes them as constants for your language, so they need not be counted by hand as in the graphics chapters.
- `.tmx`: the tile map editor. At the bottom stands the line that brings the layer into the program: `#tilemap`, `--#tilemap`, `TILEMAP` or `%tilemap`. The data chapters of the series explain it, for example [v32cc's](v32cc/13-data-tilemaps-and-saves.md).
- `.tone`: the music editor, for the V32SYNTH songs of the sound chapters.
- `.wav` and other sounds: the sound editor, which finds the numbers for loop points.

**+** beside the list of files makes a new one of any of these kinds.

## Debugging

A click to the left of a line number sets a breakpoint. **Run** then stops there and opens the debugger below the picture. It is v32sim's: what the [v32sim series](v32sim/README.md) says about `break`, `print`, `watch`, `step`, `backtrace` and the others holds here, typed into the debugger's line. F9 stops and goes on, F10 is `next`, Shift+F10 `step`, Ctrl+F10 `finish`.

The options of v32sim's command line, such as `--screenshot-at`, `--frame-stats` or scripted input, have no counterpart in the IDE. For tests that run by themselves, install v32sim.

## What stays on the command line

- The [v32opt series](v32opt/README.md) and most of the v32sim series are about running those tools yourself. Their pages can be read in the IDE; their programs are not offered as projects.
- A few examples of the language series are not offered either: those that teach a Makefile or a library (`.v32a`), that join objects by hand, that build a BIOS, or that need options such as `-D`. The IDE offers 425 programs, and the others are in the `examples/` folders.
- v32io's network devices do not exist in a browser. Keyboard, mouse, disks and a terminal do.

## For teachers

One copy of the IDE on a web server is enough for many pages. A page of your own decides what it offers: the languages, a project to begin with, files that cannot be changed, and the chapter that is open. This one is for a lab about graphics in C:

```html
<!DOCTYPE html>
<meta charset="utf-8">
<title>Lab 4</title>
<body style="margin:0">
<div data-v32ide data-languages="c" data-project="lab4" data-files="main.c,ship.png"
     data-library="/v32emu/library/" data-read="v32cc/07-graphics.md"></div>
<script src="/v32emu/ide.js"></script>
```

A course's own pages can stand in the pane too, as Markdown files with examples of their own. v32emu's [IDE document](https://github.com/wedge1020/v32emu/blob/main/docs/IDE.md) lists all the attributes and describes the file that a library needs, `library.json`. In v32ref, `make library` writes it.

Next: choose a series in the [overview](README.md#where-to-start)
