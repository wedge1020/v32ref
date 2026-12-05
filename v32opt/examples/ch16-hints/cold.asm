;@hints 1 abi=caller-save
; cold.asm: chapter 16. A loop of 100 rounds with a call that only one round makes.
;
; expect: 4950 1
  mov BP, 0x003FFFFF
  mov SP, 0x003FFFFF
  call __function_main
  hlt

__function_main:
  push BP
  mov BP, SP
  isub SP, 2                    ; [BP-1] i, [BP-2] sum
  mov R0, 0
  mov [0x1001], R0
  mov [BP-1], R0
  mov [BP-2], R0
.sum_start:
  mov R0, [BP-1]
  ilt R0, 100
  jf R0, .sum_end
  mov R0, [BP-1]
  ieq R0, 50
  jf R0, .sum_add
  call __function_note          ; once in 100 rounds
.sum_add:
  mov R0, [BP-2]
  mov R1, [BP-1]
  iadd R0, R1
  mov [BP-2], R0
  mov R0, [BP-1]
  iadd R0, 1
  mov [BP-1], R0
  jmp .sum_start
.sum_end:
  mov R0, [BP-2]
  mov [0x1000], R0
  mov SP, BP
  pop BP
  ret

;@fn __function_note noinline
__function_note:                ; counts how often it was called, at 0x1001
  mov R1, [0x1001]
  iadd R1, 1
  mov [0x1001], R1
  ret
