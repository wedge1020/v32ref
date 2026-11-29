; log.asm: chapter 9 -- what do the gamepad ports read, frame after frame?
;
;   Records, for the first 24 frames the cartridge runs:
;       LOG_P0[f]  the Right port of pad 0       LOG_P1[f]  the Right port of pad 1
;       LOG_L0[f]  the Left port of pad 0
;   and, once, INP_GamepadConnected of the four pads (CONNECTED[0..3]).
;   Read them back with v32sim --dump (see the chapter).
;   Build:  v32as --build-scripts -o obj/log.vbin log.asm && ./Make.sh
%include "../lib/hw.inc"
%title   "Chapter 9: input log"
%version 1.0

%define FRAMES      24
%define LOG_P0      0x00                ; 24 words each
%define LOG_P1      0x20
%define LOG_L0      0x40
%define CONNECTED   0x60                ; 4 words

_main:
    ; which pads exist?  Select each, read the status (0 or 1)
    mov   R1, 0                         ; R1 = pad number
    mov   R2, CONNECTED
_conn:
    out   INP_SelectedGamepad, R1
    in    R0, INP_GamepadConnected
    mov   [R2], R0
    iadd  R2, 1
    iadd  R1, 1
    mov   R0, R1
    ilt   R0, 4
    jt    R0, _conn

    mov   R5, 0                         ; R5 = frame number, from 0
_frame:
    mov   R0, 0
    out   INP_SelectedGamepad, R0       ; pad 0
    in    R1, INP_GamepadRight
    in    R2, INP_GamepadLeft
    mov   R0, 1
    out   INP_SelectedGamepad, R0       ; pad 1
    in    R3, INP_GamepadRight
    mov   R4, R5                        ; R4 = address inside each log: base + frame
    iadd  R4, LOG_P0
    mov   [R4], R1
    mov   R4, R5
    iadd  R4, LOG_P1
    mov   [R4], R3
    mov   R4, R5
    iadd  R4, LOG_L0
    mov   [R4], R2
    iadd  R5, 1
    mov   R0, R5
    ilt   R0, FRAMES
    jf    R0, _done                     ; stop recording after FRAMES frames
    wait
    jmp   _frame
_done:
    wait
    jmp   _done
