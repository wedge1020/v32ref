; partner.asm: the program of chapter 14. Seven readings are scaled, offset and added up.
;
; expect: 224 7
;
; The results: the total at 0x1000, the number of readings at 0x1001.

  %define total    0x1000
  %define howmany  0x1001
  %define readings 0x2000

  call __function_main
  hlt

__function_main:
  push BP
  mov BP, SP
  call __function_fill
  call __function_total
  mov [total], R0
_main_end:
  mov SP, BP
  pop BP
  ret

__function_fill:                ; readings[i] = i * 5 + 1, for i = 0..6
  mov R1, 0
  mov R2, readings
_fill_loop:
  mov R3, R1
  imul R3, 5
  mov R4, R3
  iadd R4, 1
  mov [R2], R4
  iadd R2, 1
  iadd R1, 1
  mov R0, R1
  ilt R0, 7
  jt R0, _fill_loop
  mov [howmany], R1
  ret

__function_total:               ; the sum of 2*readings[i] over the seven
  mov R1, 0
  mov R0, 0
_total_loop:
  mov R2, readings
  iadd R2, R1
  mov R3, [R2]
  iadd R3, 0
  imul R3, 2
  iadd R0, R3
  iadd R1, 1
  mov R4, R1
  ieq R4, 7
  jf R4, _total_loop
  ret
