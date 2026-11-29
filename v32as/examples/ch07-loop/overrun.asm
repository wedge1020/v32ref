; overrun.asm: chapter 7 -- a frame with more work than the 250,000-cycle budget
;   Each pass of the loop is 150,000 x 2 instructions = 300,000 cycles, then WAIT.
;   Build:  v32as --build-scripts -o obj/overrun.vbin overrun.asm && ./Make.sh
;   Run:    v32sim ... --frame-stats=stats.csv --frame-stats-skip=250 bin/overrun.v32
%include "../lib/hw.inc"
%title   "Chapter 7: an overrun"
%version 1.0

%define WORK  150000                    ; loop passes of 2 instructions each

_main:
_frame:
    mov   R1, WORK
_work:
    isub  R1, 1
    jt    R1, _work
    wait
    jmp   _frame
