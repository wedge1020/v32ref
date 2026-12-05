; hand-unrolled.asm: chapter 17. hand.asm with the loop body written four times by hand.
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
  mov R2, 16                    ; groups of four to go
_add:
  mov R3, [R1]
  iadd R0, R3
  mov R3, [R1+1]
  iadd R0, R3
  mov R3, [R1+2]
  iadd R0, R3
  mov R3, [R1+3]
  iadd R0, R3
  iadd R1, 4
  isub R2, 1
  jt R2, _add
  ret
