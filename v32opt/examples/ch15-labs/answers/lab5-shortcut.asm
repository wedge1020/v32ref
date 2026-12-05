; answers/lab5-shortcut.asm: chapter 15, lab 5, answered. A shortcut that is wrong.
;
; _split stores R0 / 8 and R0 % 8 (as C's / and % give them) at [R1] and [R1+1]. Someone replaced
; the division by a shift and the remainder by a mask, "to make it faster". Run it:
;   sh ../ch14-partner/lab.sh lab5-shortcut.asm
; Find which of the four inputs go wrong, and why. Then repair _split.
;
; expect: 12 4 0 7 -12 -4 0 -7
; goal: cycles 43

  call __function_main
  hlt

__function_main:
  mov R0, 100
  mov R1, 0x1000
  call _split
  mov R0, 7
  mov R1, 0x1002
  call _split
  mov R0, -100
  mov R1, 0x1004
  call _split
  mov R0, -7
  mov R1, 0x1006
  call _split
  ret

_split:
  mov R2, R0
  idiv R2, 8                    ; one cycle, like the shift, and right for every R0
  mov [R1], R2
  mov R2, R0
  imod R2, 8                    ; one cycle, like the mask
  mov [R1+1], R2
  ret
