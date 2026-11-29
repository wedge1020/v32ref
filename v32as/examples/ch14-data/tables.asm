; tables.asm: tables in ROM: integers, floats, pointers and strings
;
; A shop list. Each record is ITEM_SIZE words: a pointer to the name (a string), the
; price (an integer), a discount factor (a float) and a kind (an integer that indexes
; a second table, of strings). The program prints the list; the point is how the
; records are laid out and read.
%include "../lib/hw.inc"
%title   "Ch14: tables in ROM"
%version 1.0

%define ITEM_COUNT  4               ; records in _items
%define ITEM_SIZE   4               ; words per record
%define ITEM_NAME   0               ; offsets of the fields inside a record
%define ITEM_PRICE  1
%define ITEM_FACTOR 2
%define ITEM_KIND   3

%define POWER_COUNT 8               ; entries in _powers

; PRINT_AT x, y, string: draw a string (a label) with its top-left corner at (x, y)
%macro PRINT_AT 3
    mov   R0, %1
    mov   R1, %2
    mov   R2, %3
    call  _print_string
%endmacro

_main:
_frame:
    CLEAR 0xFF301810
    PRINT_AT 40,  20, _str_item
    PRINT_AT 240, 20, _str_price
    PRINT_AT 340, 20, _str_sale
    PRINT_AT 440, 20, _str_kind

    mov   R3, _items                ; R3 = address of the current record
    mov   R4, ITEM_COUNT            ; R4 = records left
    mov   R5, 60                    ; R5 = y of the current line
_row:
    mov   R0, 40
    mov   R1, R5
    mov   R2, [R3 + ITEM_NAME]      ; a pointer: the address of the name's characters
    call  _print_string

    mov   R0, 240
    mov   R1, R5
    mov   R2, [R3 + ITEM_PRICE]
    call  _print_int

    mov   R0, 340
    mov   R1, R5
    mov   R2, [R3 + ITEM_PRICE]
    cif   R2                        ; the factor is a float: convert, multiply, convert back
    mov   R6, [R3 + ITEM_FACTOR]
    fmul  R2, R6
    cfi   R2
    call  _print_int

    mov   R6, [R3 + ITEM_KIND]      ; a table of pointers, indexed by the kind number
    mov   R2, _kind_names
    iadd  R2, R6                    ; address of the pointer ...
    mov   R2, [R2]                  ; ... and the pointer itself
    mov   R0, 440
    mov   R1, R5
    call  _print_string

    iadd  R3, ITEM_SIZE             ; next record: one stride further
    iadd  R5, 30
    isub  R4, 1
    jt    R4, _row

    ; a plain table of integers: the powers of two
    PRINT_AT 40, 220, _str_powers
    mov   R3, _powers
    mov   R4, POWER_COUNT
    mov   R0, 40
_power:
    mov   R2, [R3]
    mov   R1, 250
    call  _print_int                ; returns R0 = x after the number
    iadd  R0, 20                    ; a gap
    iadd  R3, 1
    isub  R4, 1
    jt    R4, _power

    wait
    jmp   _frame

; ---------------------------------------------------------------------------
; Data
; ---------------------------------------------------------------------------
_items:                             ; name pointer, price, factor, kind
    pointer  _name_sword
    integer  120
    float    0.75
    integer  0
    pointer  _name_shield
    integer  200
    float    0.5
    integer  0
    pointer  _name_potion
    integer  60
    float    1.0
    integer  1
    pointer  _name_scroll
    integer  400
    float    0.25
    integer  2

_kind_names:                        ; a table of pointers: indexed by the kind
    pointer  _kind_weapon, _kind_potion, _kind_magic

_powers:
    integer  1, 2, 4, 8, 16, 32, 64, 128

_str_item:
    string   "ITEM"
_str_price:
    string   "PRICE"
_str_sale:
    string   "SALE"
_str_kind:
    string   "KIND"
_str_powers:
    string   "POWERS OF TWO:"
_name_sword:
    string   "SWORD"
_name_shield:
    string   "SHIELD"
_name_potion:
    string   "POTION"
_name_scroll:
    string   "SCROLL"
_kind_weapon:
    string   "WEAPON"
_kind_potion:
    string   "DRINK"
_kind_magic:
    string   "MAGIC"

%include "../lib/text.asm"
