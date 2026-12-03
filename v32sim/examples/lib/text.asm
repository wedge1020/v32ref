; text.asm: print text and numbers with the BIOS font
;
;   %include "../lib/text.asm"       (AFTER your own code: this file holds routines,
;                                     and the CPU starts at the first word of the program)
;
; Strings are the `string` directive's kind: one character per word, ending in a 0 word.
; Every routine preserves every register except the ones it returns in, and leaves the
; GPU's selected texture as the BIOS texture (-1).
;
;   _print_string   R0 = x, R1 = y, R2 = address of the string   draws it; R0 = x after it
;   _print_int      R0 = x, R1 = y, R2 = signed integer           draws it; R0 = x after it
;   _print_centered R1 = y, R2 = address of the string            centred on the 640-pixel screen

; ---------------------------------------------------------------------------
; _print_string: draw the 0-terminated string at [R2], top-left corner at (R0, R1)
; returns R0 = the x just after the last character
; ---------------------------------------------------------------------------
_print_string:
    push  R2
    push  R3
    mov   R3, -1
    out   GPU_SelectedTexture, R3       ; the BIOS texture holds the font
    out   GPU_DrawingPointY, R1
_print_string_loop:
    mov   R3, [R2]                      ; the next character
    jf    R3, _print_string_done        ; 0 ends the string
    out   GPU_SelectedRegion, R3        ; BIOS font: region number = character code
    out   GPU_DrawingPointX, R0
    out   GPU_Command, GPUCommand_DrawRegion
    iadd  R0, 10                        ; each character is 10 pixels wide
    iadd  R2, 1                         ; next word = next character
    jmp   _print_string_loop
_print_string_done:
    pop   R3
    pop   R2
    ret

; ---------------------------------------------------------------------------
; _print_int: draw the signed integer R2, top-left corner at (R0, R1)
; returns R0 = the x just after the last digit
; ---------------------------------------------------------------------------
_print_int:
    push  R1
    push  R2
    push  R3
    push  R4
    mov   R3, -1
    out   GPU_SelectedTexture, R3
    out   GPU_DrawingPointY, R1
    mov   R4, R2
    ilt   R4, 0                         ; negative?
    jf    R4, _print_int_positive
    mov   R4, '-'
    out   GPU_SelectedRegion, R4
    out   GPU_DrawingPointX, R0
    out   GPU_Command, GPUCommand_DrawRegion
    iadd  R0, 10
    isgn  R2                            ; R2 = -R2
_print_int_positive:
    ; push the digits from last to first, then pop them in reading order
    mov   R4, 0                         ; R4 = how many digits are on the stack
_print_int_split:
    mov   R3, R2
    imod  R3, 10                        ; R3 = last digit
    iadd  R3, '0'
    push  R3
    iadd  R4, 1
    idiv  R2, 10
    jt    R2, _print_int_split          ; until nothing is left (0 still gives one digit)
_print_int_draw:
    pop   R3
    out   GPU_SelectedRegion, R3
    out   GPU_DrawingPointX, R0
    out   GPU_Command, GPUCommand_DrawRegion
    iadd  R0, 10
    isub  R4, 1
    jt    R4, _print_int_draw
    pop   R4
    pop   R3
    pop   R2
    pop   R1
    ret

; ---------------------------------------------------------------------------
; _print_centered: draw the string at [R2] centred horizontally, top at y = R1
; ---------------------------------------------------------------------------
_print_centered:
    push  R0
    push  R2
    push  R3
    mov   R0, 0                         ; R0 = length of the string
    mov   R3, R2
_print_centered_count:
    mov   R2, [R3]
    jf    R2, _print_centered_go
    iadd  R0, 1
    iadd  R3, 1
    jmp   _print_centered_count
_print_centered_go:
    imul  R0, -5                        ; x = 320 - length * 10 / 2
    iadd  R0, 320
    mov   R2, [SP+1]                    ; the string address we pushed
    call  _print_string
    pop   R3
    pop   R2
    pop   R0
    ret
