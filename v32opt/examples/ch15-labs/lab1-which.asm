; lab1-which.asm: chapter 15, lab 1. Which instructions does -O1 take away?
;
; Edit this file: delete (or shorten) every instruction you think -O1 would, and nothing else.
; Then   sh ../ch14-partner/lab.sh lab1-which.asm
;
; expect: 18 5 5 40
; goal: words 18

  call __function_main
  hlt

__function_main:
  mov R1, 5
  mov R2, R1
  mov R1, R2
  iadd R1, 0
  mov R3, 10
  iadd R3, 3
  iadd R3, 5
  mov [0x1000], R3
  mov [0x1001], R1
  mov R4, [0x1001]
  mov [0x1002], R4
  push R4
  pop R4
  imul R4, 1
  jmp _next
_next:
  mov R5, 40
  mov [0x1003], R5
  mov [0x1003], R5
  ret
