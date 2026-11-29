; standard.asm: written in the official assembler's own dialect, so that `assemble`
; and `v32as --standard` (and plain v32as) must all produce the very same bytes.
;
; Only stock features: %define without expressions, %include "file" (not used here),
; `string`/`integer`/`pointer` data, decimal and 0x hexadecimal numbers, no macros,
; no .local labels, no label+N, no IP/IR/IV.

%define COLOR_BACKGROUND  0xFF400000
%define COLOR_TEXT        0xFFFFFFFF
%define TEXT_X            20
%define TEXT_Y            20
%define LINE_HEIGHT       20
%define ROWS              3

_main:
    mov   R0, COLOR_BACKGROUND
    out   GPU_ClearColor, R0
    out   GPU_Command, GPUCommand_ClearScreen
    mov   R0, COLOR_TEXT
    out   GPU_MultiplyColor, R0
    mov   R0, -1
    out   GPU_SelectedTexture, R0     ; the BIOS texture: its regions are the font
    mov   R3, _lines                  ; R3 walks the table of pointers to strings
    mov   R4, TEXT_Y
    mov   R5, ROWS                    ; rows left to draw
_row:
    mov   R2, [R3]                    ; R2 = the address of this row's string
    mov   R1, TEXT_X
    out   GPU_DrawingPointY, R4
_char:
    mov   R0, [R2]
    jf    R0, _row_done               ; a 0 word ends the string
    out   GPU_SelectedRegion, R0      ; BIOS font: region number = character code
    out   GPU_DrawingPointX, R1
    out   GPU_Command, GPUCommand_DrawRegion
    iadd  R1, 10
    iadd  R2, 1
    jmp   _char
_row_done:
    iadd  R3, 1
    iadd  R4, LINE_HEIGHT
    isub  R5, 1
    jt    R5, _row
_idle:
    wait
    jmp   _idle

_lines:
    pointer _line_one
    pointer _line_two
    pointer _line_three
_line_one:
    string "Plain official syntax"
_line_two:
    string "assemble and v32as agree"
_line_three:
    string "byte for byte"
