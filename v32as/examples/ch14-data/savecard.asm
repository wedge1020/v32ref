; savecard.asm: save and load on the memory card, with a signature and a checksum
;
; Layout of the card (word offsets from 0x30000000):
;
;      0 .. 19   signature: our text, zero padded (the stock C library's convention);
;                all zeros means "blank card"
;     20         layout version (SAVE_VERSION)
;     21         number of times the program was started
;     22         best score
;     23         checksum of words 20, 21 and 22
;
; At start-up the program checks, in this order: is a card inserted at all? does the
; signature say "ours"? are the version and checksum right? Only then it trusts the
; numbers. A blank card is formatted on the first save; a card that holds another game's
; data is never written to.
;
;   A: score + 10     START: save the best score     B: erase the save
%include "../lib/hw.inc"
%title   "Ch14: memory card"
%version 1.0

%define CARD          0x30000000    ; where the memory card appears in memory
%define SIG_WORDS     20
%assign CARD_VERSION  CARD + 20
%assign CARD_PLAYS    CARD + 21
%assign CARD_BEST     CARD + 22
%assign CARD_CHECK    CARD + 23
%define SAVE_VERSION  1
%define SAVE_WORDS    3             ; words covered by the checksum: version, plays, best
%assign WIPE_WORDS    SIG_WORDS + SAVE_WORDS + 1

%define STATUS_NO_CARD  0           ; the values of V_STATUS (they index _status_text)
%define STATUS_NEW_CARD 1
%define STATUS_LOADED   2
%define STATUS_CORRUPT  3
%define STATUS_FOREIGN  4

; RAM variables
%define V_STATUS      0x00          ; STATUS_*
%define V_CAN_SAVE    0x01          ; 1 if we may write to the card
%define V_PLAYS       0x02
%define V_BEST        0x03
%define V_SCORE       0x04
%define V_MESSAGE     0x05          ; a pointer to the string shown at the bottom

; PRINT_AT x, y, string: draw a string (a label) with its top-left corner at (x, y)
%macro PRINT_AT 3
    mov   R0, %1
    mov   R1, %2
    mov   R2, %3
    call  _print_string
%endmacro

_main:
    mov   R0, _msg_none
    mov   [V_MESSAGE], R0
    call  _load_game
    mov   R0, [V_PLAYS]
    iadd  R0, 1                     ; this run counts
    mov   [V_PLAYS], R0
    call  _save_game
_frame:
    SELECT_PAD 0
    PRESSED R0, INP_GamepadButtonA
    jf    R0, _no_a
    mov   R0, [V_SCORE]
    iadd  R0, 10
    mov   [V_SCORE], R0
_no_a:
    PRESSED R0, INP_GamepadButtonStart
    jf    R0, _no_start
    mov   R0, [V_SCORE]
    mov   R1, [V_BEST]
    igt   R1, R0                    ; keep the better of the two
    jt    R1, _keep_best
    mov   [V_BEST], R0
_keep_best:
    call  _save_game
_no_start:
    PRESSED R0, INP_GamepadButtonB
    jf    R0, _no_b
    call  _erase_save
_no_b:
    call  _draw
    wait
    jmp   _frame

; ---------------------------------------------------------------------------
; _load_game: find out what is on the card, and load the save if it is ours and sound
; inputs: none   outputs: none (V_STATUS, V_CAN_SAVE, V_PLAYS, V_BEST are set)
; clobbers: R0, R1 (CR, SR and DR are saved)
; ---------------------------------------------------------------------------
_load_game:
    mov   R0, 0
    mov   [V_CAN_SAVE], R0
    mov   [V_PLAYS], R0
    mov   [V_BEST], R0
    mov   R0, STATUS_NO_CARD
    mov   [V_STATUS], R0
    in    R0, MEM_Connected
    jf    R0, .done                 ; no card: its memory is not there at all. Stop.

    push  CR
    push  SR
    push  DR
    mov   CR, SIG_WORDS
    mov   DR, _signature
    mov   SR, CARD
    cmps  R0                        ; R0 = 0 if all 20 words are equal
    jf    R0, .ours
    mov   CR, SIG_WORDS             ; not ours: is it blank (all zeros)?
    mov   DR, _zeros
    mov   SR, CARD
    cmps  R0
    jf    R0, .blank
    mov   R0, STATUS_FOREIGN        ; someone else's data: look, but never touch
    jmp   .status
.blank:
    mov   R0, 1
    mov   [V_CAN_SAVE], R0          ; a blank card can be formatted
    mov   R0, STATUS_NEW_CARD
    jmp   .status
.ours:
    mov   R0, 1
    mov   [V_CAN_SAVE], R0          ; ours: we may overwrite it, sound or not
    mov   R0, [CARD_VERSION]
    ine   R0, SAVE_VERSION
    jt    R0, .corrupt              ; a layout we do not know
    mov   R0, CARD_VERSION
    mov   R1, SAVE_WORDS
    call  _checksum
    mov   R1, [CARD_CHECK]
    ine   R0, R1
    jt    R0, .corrupt              ; the numbers do not match their checksum
    mov   R0, [CARD_PLAYS]
    mov   [V_PLAYS], R0
    mov   R0, [CARD_BEST]
    mov   [V_BEST], R0
    mov   R0, STATUS_LOADED
    jmp   .status
.corrupt:
    mov   R0, STATUS_CORRUPT        ; start from zero (and overwrite it on the next save)
.status:
    mov   [V_STATUS], R0
    pop   DR
    pop   SR
    pop   CR
.done:
    ret

; ---------------------------------------------------------------------------
; _save_game: write the whole record, the checksum last
; inputs: none   outputs: none   clobbers: R0, R1 (CR, SR and DR are saved)
; ---------------------------------------------------------------------------
_save_game:
    mov   R0, [V_CAN_SAVE]
    jf    R0, .done                 ; no card, or not our card
    push  CR
    push  SR
    push  DR
    mov   SR, _signature            ; ROM -> card, 20 words in one instruction
    mov   DR, CARD
    mov   CR, SIG_WORDS
    movs
    pop   DR
    pop   SR
    pop   CR
    mov   R0, SAVE_VERSION
    mov   [CARD_VERSION], R0
    mov   R0, [V_PLAYS]
    mov   [CARD_PLAYS], R0
    mov   R0, [V_BEST]
    mov   [CARD_BEST], R0
    mov   R0, CARD_VERSION
    mov   R1, SAVE_WORDS
    call  _checksum
    mov   [CARD_CHECK], R0
    mov   R0, _msg_saved
    mov   [V_MESSAGE], R0
.done:
    ret

; ---------------------------------------------------------------------------
; _erase_save: back to a blank card (zeros over the signature and the record)
; inputs: none   outputs: none   clobbers: R0 (CR, SR and DR are saved)
; ---------------------------------------------------------------------------
_erase_save:
    mov   R0, [V_CAN_SAVE]
    jf    R0, .done
    push  CR
    push  SR
    push  DR
    mov   SR, 0                     ; SETS: the value ...
    mov   DR, CARD                  ; ... the first address ...
    mov   CR, WIPE_WORDS            ; ... and how many words
    sets
    pop   DR
    pop   SR
    pop   CR
    mov   R0, 0
    mov   [V_PLAYS], R0
    mov   [V_BEST], R0
    mov   R0, STATUS_NEW_CARD
    mov   [V_STATUS], R0
    mov   R0, _msg_erased
    mov   [V_MESSAGE], R0
.done:
    ret

; ---------------------------------------------------------------------------
; _checksum: a hash of R1 consecutive words starting at address R0: h = h * 31 + word
; inputs: R0 = address, R1 = count (at least 1)   outputs: R0 = hash   clobbers: nothing else
; ---------------------------------------------------------------------------
_checksum:
    push  R1
    push  R2
    push  R3
    mov   R2, R0                    ; R2 = address of the next word
    mov   R0, 0                     ; R0 = the hash so far
.word:
    mov   R3, [R2]
    imul  R0, 31
    iadd  R0, R3
    iadd  R2, 1
    isub  R1, 1
    jt    R1, .word
    pop   R3
    pop   R2
    pop   R1
    ret

; ---------------------------------------------------------------------------
; _draw: the status, the numbers and the keys
; ---------------------------------------------------------------------------
_draw:
    CLEAR 0xFF301810
    PRINT_AT 40, 30, _str_card
    mov   R2, _status_text          ; a table of pointers, indexed by the status
    mov   R3, [V_STATUS]
    iadd  R2, R3
    mov   R2, [R2]
    mov   R0, 160
    mov   R1, 30
    call  _print_string
    PRINT_AT 40, 80, _str_plays
    mov   R0, 160
    mov   R1, 80
    mov   R2, [V_PLAYS]
    call  _print_int
    PRINT_AT 40, 110, _str_best
    mov   R0, 160
    mov   R1, 110
    mov   R2, [V_BEST]
    call  _print_int
    PRINT_AT 40, 140, _str_score
    mov   R0, 160
    mov   R1, 140
    mov   R2, [V_SCORE]
    call  _print_int
    mov   R2, [V_MESSAGE]           ; a pointer kept in a RAM variable
    mov   R0, 40
    mov   R1, 220
    call  _print_string
    PRINT_AT 40, 300, _str_keys
    ret

; ---------------------------------------------------------------------------
; Data
; ---------------------------------------------------------------------------
%strlen SIG_TEXT_LEN "V32AS CH14 SAVE"
_signature:                         ; exactly SIG_WORDS words
    string   "V32AS CH14 SAVE"
  %rep SIG_WORDS - SIG_TEXT_LEN - 1
    integer  0
  %endrep

_zeros:                             ; SIG_WORDS zeros, to recognise a blank card
  %rep SIG_WORDS
    integer  0
  %endrep

_status_text:
    pointer  _st_no_card, _st_new_card, _st_loaded, _st_corrupt, _st_foreign

_st_no_card:
    string   "NO CARD"
_st_new_card:
    string   "BLANK CARD"
_st_loaded:
    string   "LOADED"
_st_corrupt:
    string   "DAMAGED SAVE: STARTING OVER"
_st_foreign:
    string   "ANOTHER GAME'S CARD: HANDS OFF"
_msg_none:
    string   " "
_msg_saved:
    string   "SAVED"
_msg_erased:
    string   "ERASED"
_str_card:
    string   "CARD:"
_str_plays:
    string   "PLAYS:"
_str_best:
    string   "BEST:"
_str_score:
    string   "SCORE:"
_str_keys:
    string   "A: +10   START: SAVE   B: ERASE"

%include "../lib/text.asm"
