; answers/lab1-which.asm: chapter 15, lab 1, answered. Which instructions does -O1 take away?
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
  mov R3, 18                    ; 10 + 3 + 5
  mov [0x1000], R3
  mov [0x1001], R1
  mov [0x1002], R1              ; R1 still holds that word
_next:
  mov R5, 40
  mov [0x1003], R5              ; once
  ret
