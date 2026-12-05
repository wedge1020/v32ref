; lab4-count.asm: chapter 15, lab 4. Count before you run.
;
; squares adds up i*i for i = 0 to 49, written the way a compiler writes it: both variables in the
; frame ([BP-1] is the sum, [BP-2] is i), the test at the top of the loop, a jump back at the
; bottom. Predict the cycles of the whole program as written and at -O1, -O2 and -O3; then
;   sh ../ch14-partner/lab.sh -p lab4-count.asm -O2
;
; expect: 40425

  call __function_main
  hlt

__function_main:
  push BP
  mov BP, SP
  call __function_squares
  mov [0x1000], R0
  mov SP, BP
  pop BP
  ret

__function_squares:
  push BP
  mov BP, SP
  isub SP, 2
  mov R0, 0
  mov [BP-1], R0
  mov R0, 0
  mov [BP-2], R0
__squares_start:
  mov R0, [BP-2]
  ilt R0, 50
  jf R0, __squares_end
  mov R0, [BP-2]
  mov R1, [BP-2]
  imul R0, R1
  mov R1, [BP-1]
  iadd R1, R0
  mov [BP-1], R1
  mov R0, [BP-2]
  iadd R0, 1
  mov [BP-2], R0
  jmp __squares_start
__squares_end:
  mov R0, [BP-1]
  mov SP, BP
  pop BP
  ret
