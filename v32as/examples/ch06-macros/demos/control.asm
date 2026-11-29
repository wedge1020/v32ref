; control.asm: IF / ELSE / ENDIF and WHILE / ENDWHILE nest (a demo for -E -P)
%include <control.inc>

_main:
    mov   R1, 3
    WHILE R1
        in    R0, INP_GamepadLeft
        igt   R0, 0
        IF    R0
            isub  R2, 1
        ELSE
            IF    R3
                iadd  R2, 1
            ENDIF
        ENDIF
        isub  R1, 1
    ENDWHILE
    ret
