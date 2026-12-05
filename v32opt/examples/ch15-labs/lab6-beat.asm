; lab6-beat.asm: chapter 15, lab 6. Beat -O3.
;
; distance adds up |a[i] - b[i]| over two tables of 32 values in the cartridge, written as a
; compiler writes it. Run it as written and at -O3. Then rewrite __function_distance by hand
; until the whole program, as you wrote it, takes no more than the goal:
;   sh ../ch14-partner/lab.sh -p lab6-beat.asm
; Keep the tables and __function_main.
;
; expect: 1905
; goal: cycles 310

  call __function_main
  hlt

__function_main:
  call __function_distance
  mov [0x1000], R0
  ret

__function_distance:            ; [BP-1] sum, [BP-2] i, [BP-3] d
  push BP
  mov BP, SP
  isub SP, 3
  mov R0, 0
  mov [BP-1], R0
  mov R0, 0
  mov [BP-2], R0
__distance_start:
  mov R0, [BP-2]
  ilt R0, 32
  jf R0, __distance_end
  mov R0, _a
  mov R1, [BP-2]
  iadd R0, R1
  mov R0, [R0]                  ; a[i]
  mov R1, _b
  mov R2, [BP-2]
  iadd R1, R2
  mov R1, [R1]                  ; b[i]
  isub R0, R1
  mov [BP-3], R0                ; d = a[i] - b[i]
  mov R0, [BP-3]
  ilt R0, 0
  jf R0, __distance_positive
  mov R0, [BP-3]
  isgn R0
  mov [BP-3], R0                ; d = -d
__distance_positive:
  mov R0, [BP-1]
  mov R1, [BP-3]
  iadd R0, R1
  mov [BP-1], R0                ; sum += d
  mov R0, [BP-2]
  iadd R0, 1
  mov [BP-2], R0                ; i++
  jmp __distance_start
__distance_end:
  mov R0, [BP-1]
  mov SP, BP
  pop BP
  ret

_a:
  integer 32, -12, 51, -38, -32, 87, -26, 43
  integer 99, -36, 79, 4, -41, -28, 61, 57
  integer -33, 11, -27, 91, 58, -35, 94, -19
  integer 7, 99, -35, 97, 99, 51, -38, 6
_b:
  integer -39, 92, -16, 24, 57, -14, 88, -20
  integer 96, 28, 93, -4, -24, 98, 96, -2
  integer 45, -26, 90, -34, 94, -35, 2, 77
  integer 86, 59, 30, 69, 99, 66, 42, 26
