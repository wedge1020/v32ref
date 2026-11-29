; scroller.asm: a side-scrolling shooter for Vircon32, written with v32as
;   The complete game: title screen, two levels, game over.
;   D-pad moves the ship, A fires (hold for autofire), START begins.
;   Hold L to see this frame's cycle and GPU pixel use.
;
; Tutorial: chapter 13 of the v32as series (13-tutorial-scroller.md).
%include "../lib/hw.inc"
%include <v32as.inc>
%title   "Scroller"
%version 1.0
%texture TEX_SPRITES  "assets/sprites.png"
%texture TEX_BACKDROP "assets/backdrop.png"
%sound   SND_MUSIC    "assets/music.wav"
%sound   SND_SHOOT    "assets/shoot.wav"
%sound   SND_BOOM     "assets/boom.wav"
%sound   SND_HURT     "assets/hurt.wav"
%sound   SND_CLEAR    "assets/clear.wav"

; ---------------------------------------------------------------------------
; The program starts here, so jump over the data. The tile map is a binary file
; (see make_assets.py): little-endian words, row-major, one per tile, no header.
; Its size is not in the file, so we say it here, beside the label.
; ---------------------------------------------------------------------------
    jmp   _main

%define TERRAIN_W       100         ; tiles per row
%define TERRAIN_H       9           ; rows
_terrain:
    datafile "assets/level.bin"

%include "defs.inc"

%include "game.asm"

%include "video.asm"

%include "ship.asm"

%include "bullets.asm"

%include "enemies.asm"

%include "sound.asm"

%include "hud.asm"

%include "data.asm"

; The shared routines come last: the CPU starts at the first word of the program.
%include "../lib/text.asm"
%include "../lib/draw.asm"
