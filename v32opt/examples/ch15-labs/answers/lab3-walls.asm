; answers/lab3-walls.asm: chapter 15, lab 3, answered. Four loads that -O1 leaves in place. Why?
;
; Each function _a ... _d reads back a word it has just written. For three of them, you can change
; the function (keeping its results) so that -O1 no longer needs the load. One of them must keep it.
;   sh ../ch14-partner/lab.sh lab3-walls.asm -O1
;
; expect: 0 7 1 7 2 5 11 12 12
; goal: words 68

  call _a
  call _b
  call _c
  call _d
  hlt

_a:                             ; count 0x1000 down from 3 to 0
  mov R2, 3                     ; the count lives in R2 for the whole loop
_a_loop:
  isub R2, 1
  jt R2, _a_loop
  mov [0x1000], R2              ; and goes to memory once, at the end
  ret

_b:                             ; 7 to 0x1001, count a visit, copy the 7 to 0x1003
  mov R1, 7
  mov [0x1001], R1
  mov R2, [0x1001]              ; read back before the call
  call _visit
  mov [0x1003], R2
  ret

_visit:                         ; adds 1 to 0x1002
  mov R3, [0x1002]
  iadd R3, 1
  mov [0x1002], R3
  ret

_c:                             ; 2 to 0x1004, 5 to 0x1005, and 0x1004 again into R2
  mov R1, 2
  mov [0x1004], R1
  mov R3, 5
  mov [0x1005], R3              ; the address written out: -O1 can see it is another word
  mov R2, [0x1004]
  imul R2, R3
  iadd R2, 1
  mov [0x1006], R2
  ret

_d:                             ; 11 through one name of a word, 12 through another
  mov R1, 11
  mov [0x1007], R1
  mov R4, [0x1006]              ; 11
  mov R2, 0x0FFC
  iadd R2, R4                   ; an address worked out while running
  mov R3, 12
  mov [R2], R3
  mov R5, [0x1007]              ; <- this load
  mov [0x1008], R5
  ret
