; answers/lab7-unbeatable.asm: chapter 15, lab 7, answered. The loop the optimizer cannot improve.
;
; stripes fills the 64 words from 0x1000 with the 8 words of _row, over and over. Rewrite the
; program so that it takes no more than the goal's cycles AND v32opt -O3 finds nothing at all
; to change in the file.
;   sh ../ch14-partner/lab.sh -p lab7-unbeatable.asm
; Keep _row. Everything else is yours.
;
; expect: 3 1 4 1 5 9 2 6 3 1 4 1 5 9 2 6 3 1 4 1 5 9 2 6 3 1 4 1 5 9 2 6 3 1 4 1 5 9 2 6 3 1 4 1 5 9 2 6 3 1 4 1 5 9 2 6 3 1 4 1 5 9 2 6
; goal: cycles 90
; goal: unchanged

  call __function_main
  hlt

__function_main:                ; stripes, written where it is used: nothing left to inline
  mov SR, _row                  ; the first stripe, from the cartridge
  mov DR, 0x1000
  mov CR, 8
  movs
  mov SR, 0x1000                ; then copy what is already there:
  mov CR, 56                    ; DR is at 0x1008, and the source stays 8 words behind it,
  movs                          ; so every word is written before it is read
  ret

_row:
  integer 3, 1, 4, 1, 5, 9, 2, 6
