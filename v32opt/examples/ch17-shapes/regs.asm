; shapes.asm: chapter 17. total() adds up 64 words, written the way a compiler writes it.
; main stores 0..63 first.
;
; expect: 2016
  mov BP, 0x003FFFFF
  mov SP, 0x003FFFFF
  call __function_main
  hlt

__function_main:
  mov R1, 0
  mov R2, 0x2000
.fill_start:
  mov [R2], R1
  iadd R2, 1
  iadd R1, 1
  mov R0, R1
  ilt R0, 64
  jt R0, .fill_start
  call __function_total
  mov [0x1000], R0
  ret

__function_total:               ; no frame; everything in registers, the loop in the compiled shape
  mov R0, 0                     ; sum
  mov R1, 0x2000                ; pointer
  mov R3, 0                     ; counter
.sum_start:
  mov R2, R3
  ilt R2, 64
  jf R2, .sum_end
  mov R2, [R1]
  iadd R0, R2
  iadd R1, 1
  iadd R3, 1
  jmp .sum_start
.sum_end:
  ret
