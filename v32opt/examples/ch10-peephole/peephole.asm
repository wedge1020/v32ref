; peephole.asm: one small function for each -O1 pass of v32opt (chapter 10).
; Each function holds the shape its pass looks for, and nothing else is meant to change.
; Try one pass at a time:   sh onepass.sh peephole-pairs
; or all of -O1:            v32opt -O1 -d peephole.asm -o peepholeO1.asm
; The program assembles (v32as peephole.asm -o peephole.vbin) but does nothing useful.

  call _pairs
  call _movs
  call _algebra
  call _forwarding
  call _myopia
  call _loads
  call _dead_stores
  call _immediates
  call _immediate_prop
  call _reduce
  call _shifts
  call _abs
  call _jumps
  call _jmp_chain
  call _zero_test
  call _dead_regs
  call _copies
  call _label_between
  hlt

; ---- pairs and moves ----------------------------------------------------

_pairs:                  ; peephole-pairs
  ieq R0, R1
  cib R0                ; IEQ already left 0 or 1
  bnot R2
  bnot R2               ; two NOTs are none
  push R3
  pop R3                ; the stack is back where it was
  ret

_movs:                   ; peephole-movs
  mov R1, 100
  mov R1, 100           ; R1 already holds 100
  mov R2, R3
  mov R3, R2            ; R3 already holds what R2 holds
  mov R0, R2
  ret

_algebra:                ; peephole-algebra
  mov R1, R1            ; a register copied to itself
  iadd R0, 0            ; adding nothing
  imul R0, 2            ; x * 2 is x + x
  ret

; ---- memory ---------------------------------------------------------------

_forwarding:             ; peephole-forwarding
  mov [BP-1], R1
  mov R2, [BP-1]        ; R1 still holds that word
  mov R0, R2
  ret

_myopia:                 ; peephole-compiler-myopia
  mov [BP-2], R0
  mov R0, [BP-2]        ; R0 still holds that word
  ret

_loads:                  ; peephole-loads
  mov R1, [BP+2]
  mov R2, [BP+2]        ; R1 has just read the same word
  iadd R1, R2
  mov R0, R1
  ret

_dead_stores:            ; peephole-dead-stores
  mov [BP-3], R1        ; overwritten before anything reads it
  mov [BP-3], R2
  ret

; ---- arithmetic -------------------------------------------------------------

_immediates:             ; peephole-immediates
  iadd R0, 5
  isub R0, 3            ; +5 -3 is +2
  iadd R1, 10
  isub R1, 10           ; +10 -10 is nothing
  ret

_immediate_prop:         ; peephole-immediate-prop
  mov R0, 10
  iadd R0, 5            ; 10 + 5 is known now
  ret

_reduce:                 ; peephole-reduce
  imul R1, 0            ; x * 0 is 0
  imul R2, 1            ; x * 1 is x
  idiv R3, 1            ; x / 1 is x
  iadd R0, R1
  ret

_shifts:                 ; peephole-shifts
  shl R0, 0             ; a shift by nothing
  shl R1, 1             ; x << 1 is x + x
  iadd R0, R1
  ret

_abs:                    ; peephole-abs
  mov R0, R1
  ilt R0, 0             ; is x below zero?
  jf R0, _abs_done
  isgn R1               ; then negate it
_abs_done:
  mov R0, R1
  ret

; ---- jumps ---------------------------------------------------------------------

_jumps:                  ; peephole-jumps
  jt R0, _jumps_test     ; a conditional jump over a jump
  jmp _jumps_end
_jumps_test:
  mov R0, 1
  jmp _jumps_end         ; to the very next line
  mov R0, 2             ; nothing can reach this
_jumps_end:
  ret

_jmp_chain:              ; peephole-jmp-chain
  jt R0, _chain_1        ; _chain_1 only jumps on
  mov R0, 0
  ret
_chain_1:
  jmp _chain_2
_chain_2:
  jmp _chain_end
_chain_end:
  mov R0, 1
  ret

_zero_test:              ; peephole-zero-test
  mov R1, R0
  ieq R1, 0             ; "is it zero?" when JT/JF already ask that
  jt R1, _zero_test_is_zero
  mov R0, 1
  ret
_zero_test_is_zero:
  mov R0, 2
  ret

; ---- dead registers and copies --------------------------------------------------

_dead_regs:              ; peephole-dead-regs
  mov R1, R0            ; R1 is never read
  mov R2, 7             ; R2 is written again before it is read
  mov R2, R0
  iadd R0, R2
  ret

_copies:                 ; peephole-copies
  mov R1, R0            ; copy in,
  iadd R1, 1            ; work on the copy,
  mov R0, R1            ; copy back
  mov R2, 5
  imul R0, R2           ; R2 is only ever 5 here
  ret

; ---- what a peephole pass cannot see past ---------------------------------------

_label_between:         ; the shape of _myopia, with a label in the middle
  mov [BP-2], R0
_label_between_again:   ; a jump from anywhere may arrive here
  mov R0, [BP-2]        ; so this reload stays
  isub R0, 1
  mov [BP-2], R0
  jt R0, _label_between_again
  ret
