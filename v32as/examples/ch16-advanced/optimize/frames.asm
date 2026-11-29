; frames.asm: the same job as checksum.asm, written the way a compiler writes it
;
; Locals live in a stack frame ([BP-1], [BP-2]) and every function is called __function_NAME,
; which is the shape v32opt's global passes recognise. Everything the program computes is
; shown on screen: the checksum and the CPU cycles the two functions took.
%include "../../lib/hw.inc"
%title   "Ch16: optimizer, compiler style"
%version 1.0

%define N           64                  ; words in the array
%define ARRAY       0x10                ; N words of RAM
%define VAR_SUM     0x00
%define VAR_CYCLES  0x01

; the start of the program, as the compilers write it: an unlabelled call to main, then a halt
    call  __function_main
    hlt

__function_main:
    in    R5, TIM_CycleCounter
    call  __function_fill
    call  __function_checksum
    in    R6, TIM_CycleCounter
    isub  R6, R5
    mov   [VAR_SUM], R0
    mov   [VAR_CYCLES], R6
_show:
    CLEAR COLOR_DARKBLUE
    mov   R0, 20
    mov   R1, 20
    mov   R2, _text_sum
    call  _print_string
    mov   R2, [VAR_SUM]
    call  _print_int
    mov   R0, 20
    mov   R1, 50
    mov   R2, _text_cycles
    call  _print_string
    mov   R2, [VAR_CYCLES]
    call  _print_int
    wait
    jmp   _show

_text_sum:
    string "SUM    = "
_text_cycles:
    string "CYCLES = "

%include "../../lib/text.asm"

; __function_fill: array[i] = 3 * i. Uses a frame: i is the local [BP-1].
__function_fill:
    push  BP
    mov   BP, SP
    isub  SP, 1
    mov   R0, 0
    mov   [BP-1], R0                    ; i = 0
.for_start:
    mov   R0, [BP-1]
    ilt   R0, N
    jf    R0, .for_end
    mov   R0, 3
    mov   R1, [BP-1]
    imul  R0, R1                        ; 3 * i
    mov   R1, ARRAY
    mov   R2, [BP-1]
    iadd  R1, R2                        ; &array[i]
    mov   [R1], R0
    mov   R0, [BP-1]
    mov   R1, R0
    iadd  R1, 1
    mov   [BP-1], R1                    ; i = i + 1
    jmp   .for_start
.for_end:
    mov   SP, BP
    pop   BP
    ret

; __function_checksum: returns the sum of the array. Locals: i = [BP-1], s = [BP-2].
__function_checksum:
    push  BP
    mov   BP, SP
    isub  SP, 2
    mov   R0, 0
    mov   [BP-2], R0                    ; s = 0
    mov   R0, 0
    mov   [BP-1], R0                    ; i = 0
.for_start:
    mov   R0, [BP-1]
    ilt   R0, N
    jf    R0, .for_end
    mov   R0, [BP-2]
    mov   R1, ARRAY
    mov   R2, [BP-1]
    iadd  R1, R2
    mov   R1, [R1]                      ; array[i]
    iadd  R0, R1
    mov   [BP-2], R0                    ; s = s + array[i]
    mov   R0, [BP-1]
    mov   R1, R0
    iadd  R1, 1
    mov   [BP-1], R1                    ; i = i + 1
    jmp   .for_start
.for_end:
    mov   R0, [BP-2]                    ; return s
    mov   SP, BP
    pop   BP
    ret
