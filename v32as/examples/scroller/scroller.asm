; scroller.asm: Starfall, a side-scrolling shooter for Vircon32, written with v32as
;   The same game as the C++, C and Lua scrollers of v32ref (the rules and numbers are in
;   starfall.md): a title screen, two sectors, a pause, and a YOU WIN / GAME OVER screen.
;   D-pad flies the ship, A fires (hold it), START begins and pauses.
;   Assemble with -DSHOW_STATS to print the CPU cycles and GPU pixels used so far this frame.
;
; Tutorial: chapter 13 of the v32as series (13-tutorial-scroller.md).
%include "../lib/hw.inc"
%include <v32as.inc>
%title   "Starfall"
%version 1.0
%texture TEX_SHEET    "assets/sheet.png"
%texture TEX_BACKDROP "assets/backdrop.png"
%sound   SND_THEME    "assets/theme.wav"
%sound   SND_SHOOT    "assets/shoot.wav"
%sound   SND_BOOM     "assets/boom.wav"
%sound   SND_HURT     "assets/hurt.wav"
%sound   SND_CLEAR    "assets/clear.wav"

; ---------------------------------------------------------------------------
; The program starts here, so jump over the data. A tile map is a binary file (see
; make_assets.py): little-endian words, row-major, one per tile, no header. 0 is empty
; and 1, 2, 3 are the region numbers of the grass, dirt and rock tiles.
; ---------------------------------------------------------------------------
    jmp   _main

_terrain1:
    datafile "assets/terrain1.bin"
_terrain2:
    datafile "assets/terrain2.bin"

%include "defs.inc"

%include "game.asm"

%include "video.asm"

%include "screens.asm"

%include "ship.asm"

%include "shots.asm"

%include "enemies.asm"

%include "collide.asm"

%include "sound.asm"

%include "hud.asm"

%include "data.asm"
