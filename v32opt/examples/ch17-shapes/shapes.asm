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

__function_total:
  push BP
  mov BP, SP
  isub SP, 2                    ; [BP-1] i, [BP-2] sum
  mov R0, 0
  mov [BP-1], R0
  mov [BP-2], R0
.sum_start:
  mov R0, [BP-1]
  ilt R0, 64
  jf R0, .sum_end
  mov R0, [BP-2]
  mov R1, 0x2000
  mov R2, [BP-1]
  iadd R1, R2
  mov R1, [R1]
  iadd R0, R1
  mov [BP-2], R0
  mov R0, [BP-1]
  iadd R0, 1
  mov [BP-1], R0
  jmp .sum_start
.sum_end:
  mov R0, [BP-2]
  mov SP, BP
  pop BP
  ret
