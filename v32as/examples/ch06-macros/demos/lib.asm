; lib.asm: the macros of hw.inc as the assembler sees them (a demo for -E -P and -T)
%include "../../lib/hw.inc"

_main:
    SELECT_TEXTURE BIOS_TEXTURE
    SELECT_REGION  'A'
    DRAW  R1, R2
    DRAW  320, 180
    HELD  R3, INP_GamepadLeft
    DEFINE_REGION 1, 0, 0, 31, 31, 16, 16
