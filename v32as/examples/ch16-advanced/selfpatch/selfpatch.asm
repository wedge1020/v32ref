; selfpatch.asm: a square bounces between the walls, moved by code that rewrites itself in RAM
;
; walk.asm is assembled separately for the RAM address CODE_BASE (see the Makefile), included
; here as a binary file, and copied to RAM at start-up. The cartridge then calls it there.
%include "../../lib/hw.inc"
%title   "Ch16: self-patching code"
%version 1.0

%define CODE_BASE   0x2000              ; RAM address of the copied module (walk.asm's -O value)
%define RAM_WALK    0x2000              ; its entry points: a jump table, 2 words each
%define RAM_DIR     0x2002
%define RAM_PAINT   0x2004
%define RAM_WHERE   0x2006

; RAM variables (all below CODE_BASE)
%define VAR_X       0x00                ; x of the square
%define VAR_DIR     0x01                ; 0 = moving right, 1 = moving left
%define VAR_COLOR   0x02                ; index into _colors
%define VAR_WHERE   0x03                ; where the module reported that it runs

%define SQUARE      40                  ; size of the square
%define STEP        3                   ; pixels per frame
%define RIGHT_WALL  600                 ; SCREEN_W - SQUARE

_main:
    ; copy the module to RAM: the image starts with the 3-word VBIN header (magic, magic,
    ; number of words), so the code is at _image+3 and its length is the word at _image+2
    mov   SR, _image+3
    mov   DR, CODE_BASE
    mov   CR, [_image+2]
    movs
    mov   R0, 0
    mov   [VAR_X], R0
    mov   [VAR_DIR], R0
    mov   [VAR_COLOR], R0
    call  RAM_WHERE
    mov   [VAR_WHERE], R0
_frame:
    ; --- update: ask the RAM module for the instruction that means "left" or "right", run it
    mov   R2, [VAR_DIR]
    call  RAM_DIR                       ; R2 = encoded iadd / isub
    mov   R0, [VAR_X]
    mov   R1, STEP
    call  RAM_WALK                      ; R0 = x +/- STEP, by the instruction R2 patched in
    mov   [VAR_X], R0
    ; bounce: turn at a wall and take the next colour
    mov   R1, R0
    ige   R1, RIGHT_WALL
    jf    R1, _check_left
    mov   R1, 1
    mov   [VAR_DIR], R1
    call  _next_color
    jmp   _draw
_check_left:
    mov   R1, R0
    ile   R1, 0
    jf    R1, _draw
    mov   R1, 0
    mov   [VAR_DIR], R1
    call  _next_color
_draw:
    CLEAR COLOR_DARKBLUE
    mov   R3, _colors
    mov   R4, [VAR_COLOR]
    iadd  R3, R4
    mov   R1, [R3]                      ; R1 = _colors[VAR_COLOR]
    call  RAM_PAINT                     ; the module sets the multiply colour
    mov   R0, BIOS_TEXTURE
    out   GPU_SelectedTexture, R0
    SELECT_REGION REGION_PIXEL
    mov   R0, 40.0
    out   GPU_DrawingScaleX, R0
    out   GPU_DrawingScaleY, R0
    mov   R0, [VAR_X]
    out   GPU_DrawingPointX, R0
    mov   R0, 160
    out   GPU_DrawingPointY, R0
    out   GPU_Command, GPUCommand_DrawRegionZoomed
    mov   R0, 1.0
    out   GPU_DrawingScaleX, R0
    out   GPU_DrawingScaleY, R0
    TINT  COLOR_WHITE
    mov   R0, 20
    mov   R1, 20
    mov   R2, _text_where
    call  _print_string
    mov   R2, [VAR_WHERE]
    call  _print_int
    wait
    jmp   _frame

; _next_color: advance VAR_COLOR through the three colours. Clobbers nothing.
_next_color:
    push  R0
    mov   R0, [VAR_COLOR]
    iadd  R0, 1
    imod  R0, 3
    mov   [VAR_COLOR], R0
    pop   R0
    ret

_colors:
    integer COLOR_YELLOW, COLOR_GREEN, COLOR_MAGENTA

_text_where:
    string "MODULE RUNS AT RAM ADDRESS "

; the module, as built by `v32as -O 0x2000 -o walk.bin walk.asm`
_image:
    datafile "walk.bin"

%include "../../lib/text.asm"
