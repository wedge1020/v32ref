;@hints 1 abi=caller-save
; requests.asm: chapter 16. A function that is a little too long to be inlined, and a loop
; of forty rounds, too long to be unrolled completely.
;
; expect: 1824 780
  mov BP, 0x003FFFFF
  mov SP, 0x003FFFFF
  call __function_main
  hlt

__function_main:
  push BP
  mov BP, SP
  isub SP, 3                    ; [BP-1] i, [BP-2] sum, SP[0] the argument
  mov R0, 0
  mov [BP-2], R0
  mov R0, 0
  mov [BP-1], R0
.mix_start:                     ; sum += mix(i), for i = 0..15
  mov R0, [BP-1]
  ilt R0, 16
  jf R0, .mix_end
  mov R0, [BP-1]
  mov [SP], R0
  call __function_mix
  mov R1, [BP-2]
  iadd R1, R0
  mov [BP-2], R1
  mov R0, [BP-1]
  iadd R0, 1
  mov [BP-1], R0
  jmp .mix_start
.mix_end:
  mov R0, [BP-2]
  mov [0x1000], R0
  mov R0, 0
  mov [BP-2], R0
  mov R0, 0
  mov [BP-1], R0
.forty_start:                  ; sum = 0 + 1 + ... + 39
  mov R0, [BP-1]
  ilt R0, 40
  jf R0, .forty_end
  mov R0, [BP-2]
  mov R1, [BP-1]
  iadd R0, R1
  mov [BP-2], R0
  mov R0, [BP-1]
  iadd R0, 1
  mov [BP-1], R0
  jmp .forty_start
.forty_end:
  mov R0, [BP-2]
  mov [0x1001], R0
  mov SP, BP
  pop BP
  ret

__function_mix:                 ; ten instructions of arithmetic on the argument
  push BP
  mov BP, SP
  mov R0, [BP+2]
  imul R0, 7
  iadd R0, 3
  mov R1, [BP+2]
  imul R1, R1
  iadd R0, R1
  mov R1, [BP+2]
  shl R1, 2
  isub R0, R1
  iadd R0, 11
  mov SP, BP
  pop BP
  ret
