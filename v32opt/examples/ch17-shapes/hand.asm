; hand.asm: chapter 17. The same job as shapes.asm, written by hand: everything in registers,
; and the loop walks a pointer.
;
; expect: 2016
  mov R1, 0
  mov R2, 0x2000
_fill:
  mov [R2], R1
  iadd R2, 1
  iadd R1, 1
  mov R0, R1
  ilt R0, 64
  jt R0, _fill
  call _total
  mov [0x1000], R0
  hlt

_total:
  mov R0, 0                     ; sum
  mov R1, 0x2000                ; pointer
  mov R2, 64                    ; words to go
_add:
  mov R3, [R1]
  iadd R0, R3
  iadd R1, 1
  isub R2, 1
  jt R2, _add
  ret
