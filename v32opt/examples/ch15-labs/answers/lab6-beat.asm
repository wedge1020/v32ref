; answers/lab6-beat.asm: chapter 15, lab 6, answered. Beat -O3.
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

__function_distance:            ; R0 sum, R1 and R2 walk the tables, R5 counts down
  mov R0, 0
  mov R1, _a
  mov R2, _b
  mov R5, 32
__distance_start:
  mov R3, [R1]
  mov R4, [R2]
  isub R3, R4
  iabs R3                       ; the console has an instruction for this
  iadd R0, R3
  iadd R1, 1
  iadd R2, 1
  isub R5, 1
  jt R5, __distance_start       ; one jump per round, and no compare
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
