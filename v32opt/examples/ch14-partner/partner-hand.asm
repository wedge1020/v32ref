; partner-hand.asm: partner.asm after the hand work of chapter 14. Seven readings are scaled, offset and added up.
;
; expect: 224 7
;
; The results: the total at 0x1000, the number of readings at 0x1001.

  %define total    0x1000
  %define howmany  0x1001
  %define readings 0x2000

  call __function_main
  hlt

__function_main:                ; no locals, no arguments: no frame
  call __function_fill
  call __function_total
  mov [total], R0
  ret

__function_fill:                ; readings[i] = i * 5 + 1, for i = 0..6
  mov R1, 1                     ; the value itself: 1, 6, 11, ...
  mov R2, readings
_fill_loop:
  mov [R2], R1
  iadd R2, 1
  iadd R1, 5                    ; an addition instead of a multiplication
  mov R0, R1
  ilt R0, 36                    ; 7 * 5 + 1
  jt R0, _fill_loop
  mov R0, 7
  mov [howmany], R0
  ret

__function_total:               ; the sum of 2*readings[i] over the seven
  mov R2, readings              ; a pointer that walks, and counts
  mov R0, 0
_total_loop:
  mov R3, [R2]
  iadd R0, R3
  iadd R2, 1
  mov R4, R2
  ilt R4, 0x2007                ; readings + 7
  jt R4, _total_loop
  iadd R0, R0                   ; double the sum once, not every reading
  ret
