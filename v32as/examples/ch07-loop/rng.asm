; rng.asm: chapter 7 -- what RNG_CurrentValue gives, before and after seeding
;   Build:  v32as --build-scripts -o obj/rng.vbin rng.asm && ./Make.sh
%include "../lib/hw.inc"
%title   "Chapter 7: random numbers"
%version 1.0

%define SEED_A   12345
%define ROWS     4

_main:
    CLEAR COLOR_DARKBLUE
    ; row 1: the first values after reset, then the same after seeding
    mov   R0, 10
    mov   R1, 10
    mov   R2, _str_boot
    call  _print_string
    mov   R5, 4
    mov   R0, 10
    mov   R1, 40
_boot_loop:
    in    R2, RNG_CurrentValue
    call  _print_int
    iadd  R0, 10                        ; a space between the numbers
    isub  R5, 1
    jt    R5, _boot_loop

    mov   R0, 10
    mov   R1, 80
    mov   R2, _str_seeded
    call  _print_string
    out   RNG_CurrentValue, SEED_A      ; seed: the next read is SEED_A itself
    mov   R5, 4
    mov   R0, 10
    mov   R1, 110
_seed_loop:
    in    R2, RNG_CurrentValue
    call  _print_int
    iadd  R0, 10
    isub  R5, 1
    jt    R5, _seed_loop

    ; a die: 1..6 with imod (never with `and`: the low bits of this generator are weak)
    mov   R0, 10
    mov   R1, 150
    mov   R2, _str_dice
    call  _print_string
    mov   R5, 12
    mov   R0, 10
    mov   R1, 180
_dice_loop:
    in    R2, RNG_CurrentValue
    imod  R2, 6
    iadd  R2, 1
    call  _print_int
    iadd  R0, 10
    isub  R5, 1
    jt    R5, _dice_loop

    ; the seed 0 is ignored: the generator goes on from where it was
    mov   R0, 10
    mov   R1, 220
    mov   R2, _str_zero
    call  _print_string
    out   RNG_CurrentValue, 0
    in    R2, RNG_CurrentValue
    mov   R0, 10
    mov   R1, 250
    call  _print_int
_end:
    wait
    jmp   _end

_str_boot:   string "FIRST FOUR VALUES AFTER RESET"
_str_seeded: string "AFTER OUT RNG_CurrentValue, 12345"
_str_dice:   string "TWELVE DICE (IMOD 6 + 1)"
_str_zero:   string "AFTER SEED 0 (IGNORED)"

%include "../lib/text.asm"
