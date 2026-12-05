; lab2-order.asm: chapter 15, lab 2. In which order does -O1 make these changes?
;
; Write down, before you run anything, the list of passes in the order of their changes, then
;   sh ../ch14-partner/steps.sh -q lab2-order.asm -O1
;
; expect: 14 14 6

  call __function_main
  hlt

__function_main:
  mov R1, 7
  iadd R1, 0                    ; A
  imul R1, 2                    ; B
  mov [0x1000], R1
  mov R2, [0x1000]              ; C
  mov [0x1001], R2
  mov R3, 1
  iadd R3, 2                    ; D
  iadd R3, 3                    ; E
  mov [0x1002], R3
  jmp _done                     ; F
_done:
  ret
