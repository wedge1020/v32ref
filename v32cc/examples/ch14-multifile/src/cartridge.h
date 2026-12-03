// cartridge.h: the cartridge hints of Catch, in one header that every source of the game includes.
// The library (lib/) has no hints of its own: what a cartridge contains is the game's decision.
// Paths are relative to this file.
#ifndef CARTRIDGE_H
#define CARTRIDGE_H

#title   "Catch"
#version 1.0
#texture TEX_SHEET "../assets/sheet.png"     // 128 x 32: four cells of 32 x 32
#sound   SND_CATCH "../assets/catch.wav"

// the cells of the sheet
#define CELL_SHIP   0
#define CELL_STAR   1
#define CELL_LIFE   2
#define CELL_SOLID  3
#define SHEET_CELLS 4

#endif
