; define.asm: %define, %eval, %assign, %if (a demo for -E -P, not a cartridge)
%define SCREEN_W   640
%define PLAYER_W   16
%define MARGIN     8
%define MAX_X      %eval(SCREEN_W - PLAYER_W - MARGIN)
%define CENTER_X   %eval((SCREEN_W - PLAYER_W) / 2)
%define LO(x)      ((x) & 0xFFFF)
%define SQUARE(n)  %eval((n) * (n))

%assign next_id 10                 ; a counter that exists only while assembling
%assign next_id next_id + 1
%assign next_id next_id + 1

%ifdef DEBUG
%define SPEED 1
%else
%define SPEED 4
%endif

%if SPEED > 2 && defined(MAX_X)
%define FAST 1
%endif

_main:
    mov   R0, MAX_X                ; the right limit for the player's x
    mov   R1, CENTER_X
    mov   R2, SQUARE(12)
    mov   R3, next_id
    mov   R4, SPEED
    mov   R6, %eval(1.0 / 4)
    mov   R7, %eval(7 / 2)
    mov   R8, %eval(7 / 2.0)
%ifdef FAST
    iadd  R0, SPEED
%endif
