; sum.asm: chapter 16. Written the way a compiler writes: a frame, locals on the stack.
; main adds up weigh(0) + ... + weigh(9) into 0x1000.
;
; expect: 285
  mov BP, 0x003FFFFF
  mov SP, 0x003FFFFF
  call __function_main
  hlt

__function_main:
  push BP
  mov BP, SP
  isub SP, 3                    ; [BP-1] total, [BP-2] i, SP[0] the argument
  mov R0, 0
  mov [BP-1], R0
  mov [BP-2], R0
.sum_start:
  mov R0, [BP-2]
  ilt R0, 10
  jf R0, .sum_end
  mov R0, [BP-2]
  mov [SP], R0
  call __function_weigh
  mov R1, [BP-1]
  iadd R1, R0
  mov [BP-1], R1
  mov R0, [BP-2]
  iadd R0, 1
  mov [BP-2], R0
  jmp .sum_start
.sum_end:
  mov R0, [BP-1]
  mov [0x1000], R0
  mov SP, BP
  pop BP
  ret

__function_weigh:               ; the square of its argument, counted up
  push BP
  mov BP, SP
  isub SP, 2                    ; [BP-1] n, [BP-2] result
  mov R0, 0
  mov [BP-2], R0
  mov R0, [BP+2]
  mov [BP-1], R0
.count_start:
  mov R0, [BP-1]
  igt R0, 0
  jf R0, .count_end
  mov R0, [BP-2]
  mov R1, [BP+2]
  iadd R0, R1
  mov [BP-2], R0
  mov R0, [BP-1]
  isub R0, 1
  mov [BP-1], R0
  jmp .count_start
.count_end:
  mov R0, [BP-2]
  mov SP, BP
  pop BP
  ret
