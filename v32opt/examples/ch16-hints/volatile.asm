; volatile.asm: chapter 16. Two loads of one word, with and without ;@v.
;
; expect: 5 10 10
  mov R1, 5
  mov [0x1000], R1
  mov R2, [0x1000]              ; a plain load
  mov R3, [0x1000]              ; and another
  iadd R2, R3
  mov [0x1001], R2
  mov R2, [0x1000] ;@v
  mov R3, [0x1000] ;@v
  iadd R2, R3
  mov [0x1002], R2
  hlt
