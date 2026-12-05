; lab7-unbeatable.asm: chapter 15, lab 7. The loop the optimizer cannot improve.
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

__function_main:
  call __function_stripes
  ret

__function_stripes:             ; for i = 0 to 63: word[0x1000 + i] = row[i % 8]
  push BP
  mov BP, SP
  isub SP, 1
  mov R0, 0
  mov [BP-1], R0
__stripes_start:
  mov R0, [BP-1]
  ilt R0, 64
  jf R0, __stripes_end
  mov R0, [BP-1]
  imod R0, 8
  mov R1, _row
  iadd R1, R0
  mov R1, [R1]                  ; row[i % 8]
  mov R0, 0x1000
  mov R2, [BP-1]
  iadd R0, R2
  mov [R0], R1
  mov R0, [BP-1]
  iadd R0, 1
  mov [BP-1], R0
  jmp __stripes_start
__stripes_end:
  mov SP, BP
  pop BP
  ret

_row:
  integer 3, 1, 4, 1, 5, 9, 2, 6
