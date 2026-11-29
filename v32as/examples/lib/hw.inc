; hw.inc: names and small macros for Vircon32 games written with v32as
;
;   %include "../lib/hw.inc"          (at the top: this file holds no code of its own)
;
; Nothing here emits a word until a macro is used, so it can be included before _main.
; Every macro that needs a scratch register says which one it uses.
; Needs the v32as preprocessor (not --standard).
%includeonce

; ---------------------------------------------------------------------------
; The screen and the BIOS font
; ---------------------------------------------------------------------------
%define SCREEN_W        640
%define SCREEN_H        360
%define BIOS_TEXTURE    -1          ; texture -1 is the BIOS texture: its font and a few extras
%define CHAR_W          10          ; every BIOS font character is 10 x 20 pixels
%define CHAR_H          20
%define REGION_PIXEL    256         ; BIOS region 256: one white pixel; zoom it to draw a filled rectangle

; ---------------------------------------------------------------------------
; Colours: 0xAABBGGRR (alpha in the top byte, red in the low byte)
; ---------------------------------------------------------------------------
%define COLOR_BLACK     0xFF000000
%define COLOR_WHITE     0xFFFFFFFF
%define COLOR_RED       0xFF0000FF
%define COLOR_GREEN     0xFF00FF00
%define COLOR_BLUE      0xFFFF0000
%define COLOR_YELLOW    0xFF00FFFF
%define COLOR_CYAN      0xFFFFFF00
%define COLOR_MAGENTA   0xFFFF00FF
%define COLOR_GRAY      0xFF808080
%define COLOR_DARKBLUE  0xFF400000

; ---------------------------------------------------------------------------
; GPU helpers
; ---------------------------------------------------------------------------

; DEFINE_REGION id, minx, miny, maxx, maxy, hotx, hoty
;   Defines region `id` of the SELECTED texture (select it first). Corners are inclusive;
;   the hotspot is the pixel that lands on the drawing point. Uses R0.
%macro DEFINE_REGION 7
    mov   R0, %1
    out   GPU_SelectedRegion, R0
    mov   R0, %2
    out   GPU_RegionMinX, R0
    mov   R0, %3
    out   GPU_RegionMinY, R0
    mov   R0, %4
    out   GPU_RegionMaxX, R0
    mov   R0, %5
    out   GPU_RegionMaxY, R0
    mov   R0, %6
    out   GPU_RegionHotspotX, R0
    mov   R0, %7
    out   GPU_RegionHotspotY, R0
%endmacro

; SELECT_TEXTURE n          select texture n (a number, or a %texture name). Uses R0.
%macro SELECT_TEXTURE 1
    mov   R0, %1
    out   GPU_SelectedTexture, R0
%endmacro

; SELECT_REGION n           select region n of the selected texture. Uses R0.
%macro SELECT_REGION 1
    mov   R0, %1
    out   GPU_SelectedRegion, R0
%endmacro

; DRAW x, y                 draw the selected region with its hotspot at (x, y).
;   x and y may be registers or numbers. Uses R0 only when one is a number.
%macro DRAW 2
  %ifreg %1
    out   GPU_DrawingPointX, %1
  %else
    mov   R0, %1
    out   GPU_DrawingPointX, R0
  %endif
  %ifreg %2
    out   GPU_DrawingPointY, %2
  %else
    mov   R0, %2
    out   GPU_DrawingPointY, R0
  %endif
    out   GPU_Command, GPUCommand_DrawRegion
%endmacro

; CLEAR color               clear the screen to a colour. Uses R0.
%macro CLEAR 1
    mov   R0, %1
    out   GPU_ClearColor, R0
    out   GPU_Command, GPUCommand_ClearScreen
%endmacro

; TINT color                set the multiply colour (COLOR_WHITE = no tint). Uses R0.
%macro TINT 1
    mov   R0, %1
    out   GPU_MultiplyColor, R0
%endmacro

; ---------------------------------------------------------------------------
; Gamepad helpers
; ---------------------------------------------------------------------------
; A gamepad input port reads as a signed frame count: > 0 while held (1 on the first
; frame), <= 0 while released (-1 on the frame it is let go, then -2, -3, ...; a pad never
; touched, or not connected, reads -3600).

; SELECT_PAD n              make gamepad n (0..3) the one the INP_Gamepad* ports read. Uses R0.
%macro SELECT_PAD 1
    mov   R0, %1
    out   INP_SelectedGamepad, R0
%endmacro

; HELD reg, port            reg = 1 if the button is held, else 0
%macro HELD 2
    in    %1, %2
    igt   %1, 0
%endmacro

; PRESSED reg, port         reg = 1 only on the first frame the button is down, else 0
%macro PRESSED 2
    in    %1, %2
    ieq   %1, 1
%endmacro
