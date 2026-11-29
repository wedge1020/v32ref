; bars.asm: assembly functions for mixed.c, following the compiler's calling convention
;
; Arguments are on the stack, argument i at [BP+2+i] after the usual prologue. The result comes
; back in R0. No register survives a call: whoever calls saves what it still needs.
; The names are what the compiler gives its functions: __function_NAME. global and extern say
; which of them cross the boundary between this object and the compiled one.

global __function_clamp
global __function_bar_height
extern __function_wave                ; written in C

; int clamp( int value, int lo, int hi )
__function_clamp:
    push  BP
    mov   BP, SP
    mov   R0, [BP+2]                ; value
    mov   R1, [BP+3]                ; lo
    mov   R2, [BP+4]                ; hi
    imax  R0, R1
    imin  R0, R2
    mov   SP, BP
    pop   BP
    ret

; int bar_height( int i ) = clamp( wave( i * 10 ), 20, 180 )
__function_bar_height:
    push  BP
    mov   BP, SP
    isub  SP, 1                     ; room for the one argument of wave()
    mov   R0, [BP+2]                ; i
    imul  R0, 10
    mov   [SP], R0
    call  __function_wave           ; a function written in C
    iadd  SP, 1                     ; the caller removes the argument space
    isub  SP, 3                     ; the three arguments of clamp()
    mov   [SP], R0                  ; wave's result
    mov   R0, 20
    mov   [SP+1], R0
    mov   R0, 180
    mov   [SP+2], R0
    call  __function_clamp
    iadd  SP, 3
    mov   SP, BP
    pop   BP
    ret
