;@hints 1 abi=caller-save
; escapes.asm: chapter 16. main has one local whose address leaves it (seed, at [BP-1])
; and two that only main ever names (i and sum).
;
; expect: 470
  mov BP, 0x003FFFFF
  mov SP, 0x003FFFFF
  call __function_main
  hlt

__function_main:
  push BP
  mov BP, SP
  isub SP, 4                    ; [BP-1] seed, [BP-2] i, [BP-3] sum, SP[0] the argument
  mov R0, 7
  mov [BP-1], R0
  lea R0, [BP-1]                ; &seed
  mov [SP], R0
  call __function_double        ; seed becomes 14
  mov R0, 0
  mov [BP-2], R0
  mov [BP-3], R0
.sum_start:
  mov R0, [BP-2]
  ilt R0, 20
  jf R0, .sum_end
  mov R0, [BP-3]
  mov R1, [BP-1]
  iadd R0, R1
  mov R1, [BP-2]
  iadd R0, R1
  mov [BP-3], R0
  mov R0, [BP-2]
  iadd R0, 1
  mov [BP-2], R0
  jmp .sum_start
.sum_end:
  mov R0, [BP-3]
  mov [0x1000], R0
  mov SP, BP
  pop BP
  ret

__function_double:              ; doubles the word its argument points to
  push BP
  mov BP, SP
  mov R1, [BP+2]
  mov R0, [R1]
  iadd R0, R0
  mov [R1], R0
  mov SP, BP
  pop BP
  ret
