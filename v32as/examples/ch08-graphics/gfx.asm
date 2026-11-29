; gfx.asm: chapter 8 -- drawing modes, tint, blending, text, rectangles, the pixel budget
;
;   Start flips through four pages:
;     1  plain, zoomed, mirrored, rotated, rotozoomed; angles; a ship aimed with atan2 (d-pad)
;     2  multiply colour (tint, alpha) and the three blending modes
;     3  text, rectangles, draw order
;     4  what each kind of draw costs, and what happens when the budget runs out (Up / Down)
;   Build:  v32as --build-scripts -o obj/gfx.vbin gfx.asm && ./Make.sh
%include "../lib/hw.inc"
%include <v32as.inc>                   ; CLAMP
%title   "Chapter 8: drawing"
%version 1.0
%texture TEX_SHEET "assets/sheet.png"

; ---------------------------------------------------------------------------
; Regions of sheet.png (defined in _main; regions.asm shows other ways to do it)
; ---------------------------------------------------------------------------
%define R_SHIP      0                   ; points up; hotspot in the middle
%define R_GLOW      1                   ; white radial gradient, alpha falls to 0; hotspot in the middle
%define R_BLOCK     2                   ; white bevelled square; hotspot in the top-left corner
%define R_GEM       3

; RAM variables
%define PAGE        0x00
%define ANGLE       0x01                ; a float (radians), advances every frame
%define TX          0x02                ; the target of the aiming ship (integers)
%define TY          0x03
%define N_BLOCKS    0x04                ; how many blocks page 4 draws
%define LAST_LEFT   0x05                ; GPU_RemainingPixels at the end of the previous frame
%define COSTS       0x10                ; COSTS[i] = pixels spent by measured draw i
%define COST(n)     [%eval(COSTS + n)]  ; the memory operand of COSTS[n]

%define N_PAGES     4
%define HALF_PI     1.57079633
%define TWO_PI      6.28318531

; ---------------------------------------------------------------------------
; Macros
; ---------------------------------------------------------------------------

; DRAW_AS command, x, y     like DRAW, but with the draw command of your choice (zoomed,
;   rotated ...).  Scale and angle must be set before: they are separate ports.  Uses R0.
%macro DRAW_AS 3
    mov   R0, %2
    out   GPU_DrawingPointX, R0
    mov   R0, %3
    out   GPU_DrawingPointY, R0
    out   GPU_Command, %1
%endmacro

; SCALE sx, sy              the zoom, two floats (1.0 = natural size; negative mirrors).
%macro SCALE 2
    out   GPU_DrawingScaleX, %1
    out   GPU_DrawingScaleY, %2
%endmacro

; TEXT x, y, "string"       print a literal.  The characters are put right here in the code,
;   behind a jmp that skips them, under a label (%%str) that no other expansion can use.
;   Uses R0-R2; leaves the sheet texture selected (the BIOS font needs the BIOS texture).
%macro TEXT 3
    mov   R0, %1
    mov   R1, %2
    mov   R2, %%str
    call  _print_string
    SELECT_TEXTURE TEX_SHEET
    jmp   %%over
%%str:
    string %3
%%over:
%endmacro

; NUM x, y, value           print a signed integer (value: a number or a register other than R0, R1)
%macro NUM 3
    mov   R2, %3
    mov   R0, %1
    mov   R1, %2
    call  _print_int
    SELECT_TEXTURE TEX_SHEET
%endmacro

; RECT x, y, w, h, color    a filled rectangle (_fill_rect of lib/draw.asm), then the sheet
;   texture selected again.  Numbers, or registers other than R0..R4 (loaded in that order).
%macro RECT 5
    mov   R0, %1
    mov   R1, %2
    mov   R2, %3
    mov   R3, %4
    mov   R4, %5
    call  _fill_rect
    SELECT_TEXTURE TEX_SHEET
%endmacro

; COST_BEGIN / COST_END n   store in COSTS[n] the pixels spent between the two.
;   GPU_RemainingPixels is what is LEFT of the 2,073,600 of the frame, so the spend is a
;   difference.  Uses R9 and R10.
%macro COST_BEGIN 0
    in    R9, GPU_RemainingPixels
%endmacro
%macro COST_END 1
    in    R10, GPU_RemainingPixels
    isub  R9, R10
    mov   COST(%1), R9
%endmacro

; ---------------------------------------------------------------------------
_main:
    SELECT_TEXTURE TEX_SHEET
    DEFINE_REGION R_SHIP,   0,  0,  31, 31,  16, 16
    DEFINE_REGION R_GLOW,  32,  0,  63, 31,  48, 16
    DEFINE_REGION R_BLOCK, 64,  0,  95, 31,  64,  0
    DEFINE_REGION R_GEM,   96,  0, 127, 31, 112, 16
    mov   R0, 0
    mov   [PAGE], R0
    mov   [ANGLE], R0                   ; 0.0 is the all-zero bit pattern, like the integer 0
    mov   [N_BLOCKS], R0
    mov   [LAST_LEFT], R0
    mov   R0, 576
    mov   [TX], R0
    mov   R0, 150
    mov   [TY], R0

_frame:
    ; --- update: what every page shares, the page number and the spinning angle ------------
    PRESSED R0, INP_GamepadButtonStart
    jf    R0, _no_flip
    mov   R0, [PAGE]
    iadd  R0, 1
    imod  R0, N_PAGES
    mov   [PAGE], R0
_no_flip:
    mov   R0, [ANGLE]
    fadd  R0, 0.03                      ; radians per frame
    fmod  R0, TWO_PI                    ; keep it small: the port takes -1024..1024 only
    mov   [ANGLE], R0

    ; --- draw: clear (measured), then the current page through a jump table ----------------
    COST_BEGIN
    CLEAR COLOR_DARKBLUE
    COST_END 0
    SELECT_TEXTURE TEX_SHEET
    SCALE 1.0, 1.0
    out   GPU_DrawingAngle, 0.0
    mov   R0, [PAGE]
    mov   R1, _pages
    iadd  R0, R1
    mov   R0, [R0]
    call  R0
    wait
    jmp   _frame

_pages:
    pointer _page_transforms, _page_colors, _page_text, _page_budget

; ===========================================================================
; Page 1: the four draw commands
; ===========================================================================
_page_transforms:
    TEXT  10, 6, "PAGE 1/4  DRAW MODES   START: NEXT"
    ; plain: no scale, no angle (GPUCommand_DrawRegion)
    SELECT_REGION R_SHIP
    DRAW  64, 80
    TEXT  24, 116, "PLAIN"
    ; zoomed 2x (GPUCommand_DrawRegionZoomed)
    SELECT_REGION R_SHIP
    SCALE 2.0, 2.0
    DRAW_AS GPUCommand_DrawRegionZoomed, 192, 80
    TEXT  136, 116, "ZOOM 2X"
    ; a negative scale mirrors
    SELECT_REGION R_SHIP
    SCALE -1.0, 1.0
    DRAW_AS GPUCommand_DrawRegionZoomed, 320, 80
    SCALE 1.0, 1.0
    TEXT  272, 116, "SCALE X -1"
    ; rotated by the spinning angle (GPUCommand_DrawRegionRotated)
    SELECT_REGION R_SHIP
    mov   R3, [ANGLE]
    out   GPU_DrawingAngle, R3
    DRAW_AS GPUCommand_DrawRegionRotated, 448, 80
    TEXT  408, 116, "ROTATED"
    ; both (GPUCommand_DrawRegionRotozoomed)
    SELECT_REGION R_SHIP
    SCALE 1.5, 1.5
    DRAW_AS GPUCommand_DrawRegionRotozoomed, 576, 80
    SCALE 1.0, 1.0
    TEXT  520, 116, "ROTOZOOM"

    ; fixed angles: positive angles turn CLOCKWISE (y grows downwards)
    SELECT_REGION R_SHIP
    out   GPU_DrawingAngle, 0.0
    DRAW_AS GPUCommand_DrawRegionRotated, 48, 200
    out   GPU_DrawingAngle, 0.7854
    DRAW_AS GPUCommand_DrawRegionRotated, 144, 200
    out   GPU_DrawingAngle, 1.5708
    DRAW_AS GPUCommand_DrawRegionRotated, 240, 200
    out   GPU_DrawingAngle, 3.1416
    DRAW_AS GPUCommand_DrawRegionRotated, 336, 200
    TEXT  40,  236, "0"
    TEXT  104, 236, "0.7854"
    TEXT  200, 236, "1.5708"
    TEXT  296, 236, "3.1416"
    TEXT  10,  270, "ANGLES IN RADIANS, CLOCKWISE"

    ; aiming: the ship at (576, 220) turns towards a point the d-pad moves
    mov   R5, [TX]
    HELD  R1, INP_GamepadLeft
    jf    R1, _pt_nl
    isub  R5, 3
_pt_nl:
    HELD  R1, INP_GamepadRight
    jf    R1, _pt_nr
    iadd  R5, 3
_pt_nr:
    CLAMP R5, 440, 630
    mov   [TX], R5
    mov   R6, [TY]
    HELD  R1, INP_GamepadUp
    jf    R1, _pt_nu
    isub  R6, 3
_pt_nu:
    HELD  R1, INP_GamepadDown
    jf    R1, _pt_nd
    iadd  R6, 3
_pt_nd:
    CLAMP R6, 150, 340
    mov   [TY], R6
    mov   R0, R5
    isub  R0, 576                       ; R0 = dx, R1 = dy: the target seen from the ship
    mov   R1, R6
    isub  R1, 220
    mov   R2, R0
    or    R2, R1
    jf    R2, _aim_skip                 ; atan2(0, 0) is a CPU error: never give it a zero vector
    cif   R0
    cif   R1
    atan2 R1, R0                        ; y FIRST: R1 = angle from the +x axis, clockwise
    fadd  R1, HALF_PI                   ; the ship points UP at angle 0, not right
    out   GPU_DrawingAngle, R1
    SELECT_REGION R_SHIP
    DRAW_AS GPUCommand_DrawRegionRotated, 576, 220
_aim_skip:
    out   GPU_DrawingAngle, 0.0
    RECT  R5, R6, 5, 5, COLOR_RED       ; the target
    ret

; ===========================================================================
; Page 2: multiply colour and blending
; ===========================================================================
_page_colors:
    TEXT  10, 6, "PAGE 2/4  COLOR AND BLENDING"
    RECT  0, 50, 640, 70, 0xFF40C0E0    ; a yellow stripe, so that transparency shows
    SELECT_REGION R_BLOCK               ; the same white block, five multiply colours
    DRAW  40, 70
    TINT  COLOR_RED
    DRAW  160, 70
    TINT  COLOR_GREEN
    DRAW  280, 70
    TINT  COLOR_BLUE
    DRAW  400, 70
    TINT  0x80FFFFFF                    ; white, alpha 0x80: half transparent
    DRAW  520, 70
    TINT  COLOR_WHITE
    TEXT  40,  126, "NONE"
    TEXT  160, 126, "RED"
    TEXT  270, 126, "GREEN"
    TEXT  394, 126, "BLUE"
    TEXT  490, 126, "ALPHA 80"

    ; three blending modes: the same orange glow over the same grey panel
    RECT  20,  160, 180, 110, 0xFFA0A0A0
    RECT  230, 160, 180, 110, 0xFFA0A0A0
    RECT  440, 160, 180, 110, 0xFFA0A0A0
    SELECT_REGION R_GLOW
    SCALE 3.0, 3.0
    TINT  0xFF2080FF                    ; orange (0xAABBGGRR)
    out   GPU_ActiveBlending, GPUBlendingMode_Alpha
    DRAW_AS GPUCommand_DrawRegionZoomed, 110, 215
    out   GPU_ActiveBlending, GPUBlendingMode_Add
    DRAW_AS GPUCommand_DrawRegionZoomed, 320, 215
    out   GPU_ActiveBlending, GPUBlendingMode_Subtract
    DRAW_AS GPUCommand_DrawRegionZoomed, 530, 215
    out   GPU_ActiveBlending, GPUBlendingMode_Alpha     ; put the default back
    TINT  COLOR_WHITE
    SCALE 1.0, 1.0
    TEXT  70,  280, "ALPHA"
    TEXT  300, 280, "ADD"
    TEXT  486, 280, "SUBTRACT"
    ret

; ===========================================================================
; Page 3: text, rectangles, draw order
; ===========================================================================
_page_text:
    TEXT  10, 6, "PAGE 3/4  TEXT, RECTANGLES, ORDER"
    TINT  COLOR_YELLOW                  ; the font is white: the multiply colour tints it
    TEXT  10, 40, "THE FONT IS 10 X 20 PIXELS A CHARACTER"
    TINT  COLOR_WHITE
    ; rectangles: later draws cover earlier ones
    RECT  40,  100, 200, 100, COLOR_RED
    RECT  120, 140, 200, 100, COLOR_GREEN
    RECT  80,  180, 200, 60,  0x80FF0000    ; half transparent blue, over both
    TEXT  40, 250, "RED FIRST, GREEN SECOND, BLUE 50%"
    ; text drawn BEFORE a rectangle is covered by it, text drawn AFTER stays on top
    TEXT  400, 110, "HIDDEN"
    RECT  390, 100, 150, 40, 0xFF804020
    TEXT  392, 145, "TEXT, THEN RECT"
    RECT  390, 190, 150, 40, 0xFF804020
    TEXT  400, 200, "SHOWN"
    TEXT  392, 235, "RECT, THEN TEXT"
    ret

; ===========================================================================
; Page 4: the pixel budget
; ===========================================================================
_page_budget:
    ; N blocks of 64 x 64 (a 32 x 32 region at zoom 2): Up adds, Down removes
    mov   R5, [N_BLOCKS]
    HELD  R1, INP_GamepadUp
    jf    R1, _pb_nu
    iadd  R5, 4
_pb_nu:
    HELD  R1, INP_GamepadDown
    jf    R1, _pb_nd
    isub  R5, 4
_pb_nd:
    CLAMP R5, 0, 600
    mov   [N_BLOCKS], R5

    ; the cost of single draws, measured against GPU_RemainingPixels (drawn in the corner)
    COST_BEGIN
    SELECT_REGION R_SHIP
    DRAW  620, 340
    COST_END 1
    COST_BEGIN
    SCALE 2.0, 2.0
    DRAW_AS GPUCommand_DrawRegionZoomed, 620, 340
    COST_END 2
    COST_BEGIN
    SCALE 1.0, 1.0
    out   GPU_DrawingAngle, 0.5
    DRAW_AS GPUCommand_DrawRegionRotated, 620, 340
    COST_END 3
    COST_BEGIN
    SCALE 2.0, 2.0
    DRAW_AS GPUCommand_DrawRegionRotozoomed, 620, 340
    COST_END 4
    SCALE 1.0, 1.0
    out   GPU_DrawingAngle, 0.0
    COST_BEGIN
    RECT  600, 300, 100, 100, COLOR_DARKBLUE
    COST_END 5
    SELECT_REGION R_BLOCK

    ; the table, on the right (drawn before the blocks, so it cannot be dropped)
    TEXT  410, 6, "PAGE 4/4  BUDGET"
    TEXT  410, 40,  "CLEAR"
    NUM   570, 40,  COST(0)
    TEXT  410, 64,  "SHIP 32X32"
    NUM   570, 64,  COST(1)
    TEXT  410, 88,  "ZOOM 2X"
    NUM   570, 88,  COST(2)
    TEXT  410, 112, "ROTATED"
    NUM   570, 112, COST(3)
    TEXT  410, 136, "ROTOZOOM 2X"
    NUM   570, 136, COST(4)
    TEXT  410, 160, "RECT 100X100"
    NUM   570, 160, COST(5)
    TEXT  410, 200, "BLOCKS"
    NUM   570, 200, [N_BLOCKS]
    TEXT  410, 224, "LEFT, LAST FRAME"
    NUM   410, 248, [LAST_LEFT]

    ; the blocks, scattered on the left; every one costs 64 * 64 * 1.15 = 4710 pixels
    SELECT_REGION R_BLOCK
    SCALE 2.0, 2.0
    mov   R5, 0
    mov   R6, [N_BLOCKS]
    jf    R6, _pb_done
_pb_loop:
    mov   R7, R5
    imul  R7, 37
    imod  R7, 336                       ; x = i * 37 mod 336
    mov   R8, R5
    imul  R8, 53
    imod  R8, 296                       ; y = i * 53 mod 296
    DRAW_AS GPUCommand_DrawRegionZoomed, R7, R8
    iadd  R5, 1
    mov   R0, R5
    ilt   R0, R6
    jt    R0, _pb_loop
_pb_done:
    SCALE 1.0, 1.0
    in    R0, GPU_RemainingPixels       ; -1 once the budget is gone
    mov   [LAST_LEFT], R0
    RECT  10, 330, 24, 24, COLOR_YELLOW ; the LAST thing drawn: it disappears first
    ret

%include "../lib/text.asm"
%include "../lib/draw.asm"
