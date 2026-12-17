; synth.asm: chapter 10 -- one tune two ways, V32SYNTH notes and the same tune recorded as a sound
;
;   %tone reads tune.tone: the song "theme" and the effects "coin" and "jump" become a bank of notes,
;   plus one short looped sound per waveform, and _synth_update, called once a frame, plays them on
;   SPU channels 4 to 15. The recorded twin, obj/tune.wav, is the same song played into a WAV by
;   MEDIAtoVIRCON (see the Makefile): a 13.7 s track that loops on channel 0.
;
;   A  switch between the synth and the recording
;   B  coin effect     X  jump effect (both from the synth: they play over either one)
;   Build:  make    (obj/tune.wav first, then v32as --build-scripts and ./Make.sh)
%include "../../lib/hw.inc"
%include <v32as.inc>
%title   "Chapter 10: synth"
%version 1.0
%sound   SND_TUNE "obj/tune.wav"        ; sound 0: the waves of %tone are numbered after it

%define REC_CHANNEL  0                  ; the synth keeps to channels 4..15; 0..3 are ours
%define RECORDED     0x00               ; RAM: 1 while the recording plays (the synth's RAM is at 0x3F0000)

%macro TEXT 3
    mov   R0, %1
    mov   R1, %2
    mov   R2, %%str
    call  _print_string
    jmp   %%over
%%str:
    string %3
%%over:
%endmacro

; ---------------------------------------------------------------------------
_main:
    mov   R0, 0
    mov   [RECORDED], R0
    out   SPU_SelectedSound, SND_TUNE   ; the whole sound loops: one pass of a looping song joins its start
    out   SPU_SoundLoopStart, 0
    out   SPU_SoundPlayWithLoop, 1
    mov   R0, _tunes_theme
    call  _synth_play

_frame:
    ; ===== update ===================================================================
    PRESSED R0, INP_GamepadButtonA      ; A: switch
    jf    R0, _no_a
    mov   R0, [RECORDED]
    jt    R0, _to_synth
    mov   R0, 0
    call  _synth_stop                   ; R0 = 0: the music voices (effects play on)
    out   SPU_SelectedChannel, REC_CHANNEL
    out   SPU_ChannelAssignedSound, SND_TUNE
    out   SPU_ChannelVolume, 1.0
    out   SPU_ChannelSpeed, 1.0
    out   SPU_Command, SPUCommand_PlaySelectedChannel
    mov   R0, 1
    mov   [RECORDED], R0
    jmp   _no_a
_to_synth:
    out   SPU_SelectedChannel, REC_CHANNEL
    out   SPU_Command, SPUCommand_StopSelectedChannel
    mov   R0, _tunes_theme
    call  _synth_play
    mov   R0, 0
    mov   [RECORDED], R0
_no_a:
    PRESSED R0, INP_GamepadButtonB      ; B: coin
    jf    R0, _no_b
    mov   R0, _tunes_coin
    call  _synth_sfx
_no_b:
    PRESSED R0, INP_GamepadButtonX      ; X: jump
    jf    R0, _no_x
    mov   R0, _tunes_jump
    call  _synth_sfx
_no_x:
    call  _synth_update                 ; advance every voice by one frame

    ; ===== draw =====================================================================
    CLEAR COLOR_DARKBLUE
    mov   R0, [RECORDED]
    jf    R0, _say_synth
    TEXT  10, 6, "PLAYING: THE RECORDING (CHANNEL 0)"
    jmp   _said
_say_synth:
    TEXT  10, 6, "PLAYING: V32SYNTH NOTES (CHANNELS 4-15)"
_said:
    TEXT  10, 30, "A SWITCH   B COIN   X JUMP"
    TEXT  10, 70, "IN THE CARTRIDGE:"
    TEXT  10, 94, "  V32SYNTH SONG      ABOUT 3 KB OF NOTES"
    TEXT  10, 118, "  ITS 6 WAVE SOUNDS  ABOUT 22 KB"
    TEXT  10, 142, "  RECORDED SONG      2419632 BYTES"
    TEXT  10, 220, "THE 16 CHANNELS"
    mov   R5, 0                         ; R5 = channel
_cell:
    out   SPU_SelectedChannel, R5
    in    R6, SPU_ChannelState
    mov   R4, COLOR_GRAY
    ieq   R6, SPUChannelState_Playing
    jf    R6, _not_playing
    mov   R4, COLOR_GREEN
_not_playing:
    mov   R0, R5
    imul  R0, 38
    iadd  R0, 20
    mov   R1, 250
    mov   R2, 32
    mov   R3, 32
    call  _fill_rect
    iadd  R5, 1
    mov   R0, R5
    ilt   R0, 16
    jt    R0, _cell
    wait
    jmp   _frame

%include "../../lib/text.asm"
%include "../../lib/draw.asm"
%tone tunes "tune.tone"                 ; the bank and the player: code and data, so after the code
