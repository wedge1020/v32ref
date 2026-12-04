; wholefn.asm: the -O2 passes that look at more than a few lines (chapter 11).
; Run one pass on top of -O1:   sh ../ch10-peephole/onepass.sh "-O1 -fcse" wholefn.asm
; The functions follow v32cc's naming (__function_NAME) so that dce knows what a function is.
; It assembles (v32as wholefn.asm -o wholefn.vbin), and does nothing useful when run.

  %define global_a 0x1000      ; a word of RAM, as v32cc names a global

  call __function_main
  hlt

__function_main:        ; the root: everything it calls, or takes the address of, is kept
  call __function_cse
  call __function_cse_label
  call __function_fold
  call __function_fold_entry
  call __function_fold_entry_call
  call __function_frame
  call __function_frame_used
  mov R0, __function_callback   ; an address taken: it may be called through R0 later
  ret

__function_unused:      ; nothing calls it and nothing takes its address
  mov R0, 7
  ret

__function_callback:    ; never called by name, but its address is taken in main
  mov R0, 8
  ret

; ---- cse: the same calculation twice in one block -------------------------------------------

__function_cse:         ; global_a * 42 into R1, then again into R3
  mov R1, [global_a]
  imul R1, 42
  mov R3, [global_a]
  imul R3, 42           ; R3 gets what R1 already holds
  iadd R1, R3
  mov R0, R1
  ret

__function_cse_label:   ; the same, with a label in between
  mov R1, [global_a]
  imul R1, 42
__function_cse_label_again:
  mov R3, [global_a]
  imul R3, 42           ; a jump may arrive at the label with other values: kept
  iadd R1, R3
  mov R0, R1
  ret

; ---- constant-folding: a register's value carried across blocks -----------------------------

__function_fold:        ; R2 is 3 on both paths into _skip
  mov R2, 3
  jf R0, __function_fold_skip
  mov R0, 0             ; the other path does not change R2
__function_fold_skip:
  mov R1, R2            ; R2 is 3 on both paths into this block
  imul R0, R1
  ret

__function_fold_entry:  ; the same, but the second block is also a function
  mov R2, 3
__function_fold_entry_call:   ; also a CALL target: a caller may arrive with any R2
  mov R1, R2
  imul R0, R1
  ret

; ---- omit-frame-pointers -------------------------------------------------------------------

__function_frame:       ; sets up a frame, and never uses it
  push BP
  mov BP, SP
  in R0, RNG_CurrentValue
  mov SP, BP
  pop BP
  ret

__function_frame_used:  ; reads its argument through BP: the frame stays
  push BP
  mov BP, SP
  mov R0, [BP+2]
  mov SP, BP
  pop BP
  ret
