; exact.asm: chapter 17. Code under a plain label is not a function, and the peepholes still apply.
;
; expect: 40
_start:
  mov R1, 5
  mov R1, R1
  imul R1, 8
  iadd R1, 0
  mov [0x1000], R1
  hlt
