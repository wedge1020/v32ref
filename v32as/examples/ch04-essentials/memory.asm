; memory.asm: RAM variables, a table in ROM, and a copy of it in RAM
%include "../lib/hw.inc"
%title   "Memory"
%version 1.0

; RAM variables: one word each, from address 0 upward (the stack lives at the top of RAM)
%define VAR_COUNTER     0x00        ; counts frames, written every frame
%define VAR_SUM         0x01        ; the sum of the table, computed once
%define VAR_COPY        0x10        ; a RAM copy of the table (TABLE_SIZE words)

%define TABLE_SIZE      5

_main:
    ; --- sum the ROM table with a loop ---
    mov   R0, _table                ; R0 = the ADDRESS of the table (a label is a number)
    mov   R1, TABLE_SIZE            ; R1 = how many words are left
    mov   R2, 0                     ; R2 = running sum
_sum_loop:
    mov   R3, [R0]                  ; R3 = the word R0 points at
    iadd  R2, R3
    iadd  R0, 1                     ; next word (an address counts words, not bytes)
    isub  R1, 1
    jt    R1, _sum_loop             ; repeat while R1 is not zero
    mov   [VAR_SUM], R2             ; store to a fixed RAM address

    ; --- copy the table from ROM to RAM with movs ---
    mov   SR, _table                ; source
    mov   DR, VAR_COPY              ; destination
    mov   CR, TABLE_SIZE            ; how many words
    movs

    ; --- change the RAM copy: allowed. (Writing to _table would be an error.) ---
    mov   R4, VAR_COPY              ; R4 = address of the copy
    mov   R0, 1000
    mov   [R4 + 2], R0              ; register + constant: element number 2 of the copy

_frame:
    ; a counter in RAM: read, change, write back
    mov   R0, [VAR_COUNTER]
    iadd  R0, 1
    mov   [VAR_COUNTER], R0

    CLEAR COLOR_DARKBLUE

    mov   R1, 40
    mov   R2, _text_counter
    mov   R3, [VAR_COUNTER]
    call  _show

    mov   R1, 70
    mov   R2, _text_sum
    mov   R3, [VAR_SUM]
    call  _show

    mov   R1, 100
    mov   R2, _text_rom
    mov   R4, _table
    mov   R3, [R4 + 2]              ; register + constant: element number 2 of the table
    call  _show

    mov   R1, 130
    mov   R2, _text_ram
    mov   R4, VAR_COPY
    mov   R3, [R4 + 2]
    call  _show

    mov   R1, 180
    mov   R2, _text_where
    mov   R3, _table                ; where the table lives
    call  _show

    wait
    jmp   _frame

; _show: draw "label value" at x = 40. In: R1 = y, R2 = label string, R3 = integer.
; Preserves every register.
_show:
    push  R0
    push  R2
    mov   R0, 40
    call  _print_string
    mov   R2, R3
    call  _print_int
    pop   R2
    pop   R0
    ret

; ---- read-only data: it lives in the cartridge ----
_table:
    integer 10, 20, 30, 40, 50
_text_counter:  string "VAR_COUNTER (RAM, changes) = "
_text_sum:      string "VAR_SUM, 10+20+30+40+50 = "
_text_rom:      string "table[2] in ROM = "
_text_ram:      string "copy[2] in RAM, changed = "
_text_where:    string "address of _table (decimal) = "

%include "../lib/text.asm"
