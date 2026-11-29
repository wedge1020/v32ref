; local.asm: .local labels (a demo for -E -P)
_clear_row:                     ; R0 = first address, R1 = count, R2 = value
.loop:
    mov   [R0], R2
    iadd  R0, 1
    isub  R1, 1
    jt    R1, .loop
    ret

_clear_col:                     ; the same, down a column of 640 words
.loop:                          ; the same name again: it belongs to _clear_col
    mov   [R0], R2
    iadd  R0, 640
    isub  R1, 1
    jt    R1, .loop
    ret
