; walk.asm: a module that runs from RAM, because it rewrites its own instructions.
;
; Assemble it for the RAM address it will be copied to:
;     v32as -O 0x2000 -o walk.bin walk.asm
; (a plain `v32as walk.asm` would assemble it for the cartridge and warn: ROM cannot be patched).
;
; The first four instructions are a jump table, so the program that copies this image needs to
; know only the base address: entry k is at base + 2k.

    jmp   _walk                     ; base + 0
    jmp   _direction                ; base + 2
    jmp   _paint                    ; base + 4
    jmp   _where                    ; base + 6

; _walk: R0 = x, R1 = step, R2 = the encoded instruction to run (see _direction).
; Returns R0 = x + step or x - step. Keeps every other register.
_walk:
    mov   IR, R2                    ; overwrite the WORD of the next instruction with R2 ...
    iadd  R0, R1                    ; ... so this one is whatever R2 says: iadd or isub
    ret

; _direction: R2 = 0 (right) or 1 (left). Returns R2 = the encoded instruction _walk needs.
_direction:
    jt    R2, _direction_left
    mov   R2, [_template_add]       ; the machine word of `iadd R0, R1`, read from RAM like data
    ret
_direction_left:
    mov   R2, [_template_sub]
    ret

; _paint: R1 = colour. Sets the GPU multiply colour to it by patching the immediate of the
; `mov R0, 0` below (the real work is only to show IV). Clobbers nothing.
_paint:
    push  R0
    mov   IV, R1                    ; overwrite the IMMEDIATE of the next instruction with R1
    mov   R0, 0                     ; ... this 0 becomes the colour
    out   GPU_MultiplyColor, R0
    pop   R0
    ret

; _where: returns R0 = the address of the instruction after the mov, i.e. where we are running.
_where:
    mov   R0, IP
    ret

; Instruction encodings to copy into _walk. They are never executed (every path above
; returns before reaching them).
_template_add:
    iadd  R0, R1
_template_sub:
    isub  R0, R1
