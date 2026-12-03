; poke.asm: a high-score table, and a "new high score" that tries to write it.
; Its bug: the table is in the cartridge, which is read-only.
; (chapter 6 of the v32sim series: a memory write error)
%include "../lib/hw.inc"
%title   "v32sim: poke"
%version 1.0

%define VAR_SCORE    0x00

_main:
    mov   R0, 1200              ; the game's final score
    mov   [VAR_SCORE], R0
    call  _update_best
    CLEAR COLOR_DARKBLUE
    mov   R0, 20
    mov   R1, 20
    mov   R2, [_best_score]
    call  _print_int
    wait
    hlt

; _update_best: if VAR_SCORE beats _best_score, store it there.   Clobbers R0, R1.
_update_best:
    mov   R0, [VAR_SCORE]
    mov   R1, [_best_score]
    igt   R1, R0
    jt    R1, _update_best_done
    mov   [_best_score], R0      ; BUG: _best_score is in the cartridge ROM
_update_best_done:
    ret

_best_score:
    integer 1000

%include "../lib/text.asm"
