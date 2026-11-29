; sound.asm: chapter 10 -- a small jukebox: looping music on channel 0, effects on free channels
;
;   X  start / stop the music         Y  pause / resume it
;   Up / Down  music volume           Left / Right  music speed (pitch and tempo)
;   A  a blip at a random pitch       B  the coin sound        Start  stop every channel
;   The row of 16 squares is the state of the 16 channels: grey stopped, yellow paused, green playing.
;   Build:  v32as --build-scripts -o obj/sound.vbin sound.asm && ./Make.sh
%include "../lib/hw.inc"
%include <v32as.inc>
%title   "Chapter 10: sound"
%version 1.0
%sound   SND_BLIP  "assets/blip.wav"
%sound   SND_COIN  "assets/coin.wav"
%sound   SND_THEME "assets/theme.wav"

%define MUSIC_CHANNEL  0                ; fixed: the music always lives on channel 0
%define FIRST_FX       1                ; effects use channels 1..15
%define LOOP_START     22050            ; the intro (0.5 s) plays once, the body repeats

; RAM variables
%define MUSIC_VOL      0x00             ; floats
%define MUSIC_SPEED    0x01
%define NEXT_STEAL     0x02             ; which effect channel to cut when all are busy
%define FX_COUNT       0x03

; ---------------------------------------------------------------------------
; Macros: the SPU sequences, so that the intent shows in the code
; ---------------------------------------------------------------------------

; SELECT_CHANNEL n          the SPU_Channel* ports now refer to channel n (a number or a register)
%macro SELECT_CHANNEL 1
    out   SPU_SelectedChannel, %1
%endmacro

; SPU_DO command            Play / Pause / Stop on the selected channel
%macro SPU_DO 1
    out   SPU_Command, %1
%endmacro

; CHANNEL_STATE reg         reg = the state of the selected channel (0x40 stopped, 0x41 paused, 0x42 playing)
%macro CHANNEL_STATE 1
    in    %1, SPU_ChannelState
%endmacro

; TEXT x, y, "string"       (as in chapter 8)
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
    mov   R0, 1.0
    mov   [MUSIC_VOL], R0
    mov   [MUSIC_SPEED], R0
    mov   R0, 0
    mov   [NEXT_STEAL], R0
    mov   [FX_COUNT], R0
    ; the loop points belong to the SOUND and stay until changed: set them once.
    ; LoopEnd already defaults to the last sample (length - 1).
    out   SPU_SelectedSound,  SND_THEME
    out   SPU_SoundLoopStart, LOOP_START
    out   SPU_SoundPlayWithLoop, 1      ; every Play of this sound loops (Play copies this flag)

_frame:
    ; ===== update ===================================================================
    SELECT_CHANNEL MUSIC_CHANNEL
    PRESSED R0, INP_GamepadButtonX      ; X: start if stopped, else stop
    jf    R0, _no_x
    CHANNEL_STATE R1
    ieq   R1, SPUChannelState_Stopped
    jf    R1, _x_stop
    call  _start_music
    jmp   _no_x
_x_stop:
    SPU_DO SPUCommand_StopSelectedChannel
_no_x:
    PRESSED R0, INP_GamepadButtonY      ; Y: pause if playing, resume if paused
    jf    R0, _no_y
    CHANNEL_STATE R1
    ieq   R1, SPUChannelState_Playing
    jf    R1, _y_resume
    SPU_DO SPUCommand_PauseSelectedChannel
    jmp   _no_y
_y_resume:
    CHANNEL_STATE R1
    ieq   R1, SPUChannelState_Paused
    jf    R1, _no_y
    SPU_DO SPUCommand_PlaySelectedChannel   ; Play on a PAUSED channel resumes it
_no_y:
    ; volume and speed: floats, stepped while the button is held
    mov   R2, [MUSIC_VOL]
    HELD  R0, INP_GamepadUp
    jf    R0, _no_up
    fadd  R2, 0.01
_no_up:
    HELD  R0, INP_GamepadDown
    jf    R0, _no_down
    fsub  R2, 0.01
_no_down:
    fmax  R2, 0.0
    fmin  R2, 2.0
    mov   [MUSIC_VOL], R2
    out   SPU_ChannelVolume, R2         ; (channel 0 is still the selected one)
    mov   R2, [MUSIC_SPEED]
    HELD  R0, INP_GamepadRight
    jf    R0, _no_right
    fadd  R2, 0.01
_no_right:
    HELD  R0, INP_GamepadLeft
    jf    R0, _no_left
    fsub  R2, 0.01
_no_left:
    fmax  R2, 0.25
    fmin  R2, 4.0
    mov   [MUSIC_SPEED], R2
    out   SPU_ChannelSpeed, R2
    ; effects
    PRESSED R0, INP_GamepadButtonA      ; A: the blip at a random pitch, 0.8 .. 1.4
    jf    R0, _no_a
    in    R2, RNG_CurrentValue
    imod  R2, 7
    cif   R2
    fmul  R2, 0.1
    fadd  R2, 0.8
    mov   R1, SND_BLIP
    call  _play_fx
_no_a:
    PRESSED R0, INP_GamepadButtonB      ; B: the coin
    jf    R0, _no_b
    mov   R1, SND_COIN
    mov   R2, 1.0
    call  _play_fx
_no_b:
    PRESSED R0, INP_GamepadButtonStart  ; Start: everything off
    jf    R0, _no_start
    SPU_DO SPUCommand_StopAllChannels
_no_start:

    ; ===== draw =====================================================================
    CLEAR COLOR_DARKBLUE
    TEXT  10, 6, "SOUND: X MUSIC  Y PAUSE  A BLIP  B COIN"
    TEXT  10, 40, "MUSIC"
    SELECT_CHANNEL MUSIC_CHANNEL
    CHANNEL_STATE R2
    isub  R2, SPUChannelState_Stopped   ; 0, 1 or 2
    mov   R3, _state_names
    iadd  R2, R3
    mov   R2, [R2]
    mov   R0, 90
    mov   R1, 40
    call  _print_string
    TEXT  10, 64, "POSITION"
    in    R2, SPU_ChannelPosition
    mov   R0, 120
    mov   R1, 64
    call  _print_int
    TEXT  250, 64, "OF"
    out   SPU_SelectedSound, SND_THEME
    in    R2, SPU_SoundLength           ; (after the TEXT: it uses R2)
    mov   R0, 290
    mov   R1, 64
    call  _print_int
    TEXT  10, 88, "VOLUME %"
    mov   R2, [MUSIC_VOL]
    fmul  R2, 100.0
    round R2
    cfi   R2
    mov   R0, 120
    mov   R1, 88
    call  _print_int
    TEXT  10, 112, "SPEED %"
    mov   R2, [MUSIC_SPEED]
    fmul  R2, 100.0
    round R2
    cfi   R2
    mov   R0, 120
    mov   R1, 112
    call  _print_int
    TEXT  10, 136, "EFFECTS PLAYED"
    mov   R2, [FX_COUNT]
    mov   R0, 160
    mov   R1, 136
    call  _print_int
    TEXT  10, 220, "THE 16 CHANNELS (0 = MUSIC)"
    mov   R5, 0                         ; R5 = channel
_cell:
    SELECT_CHANNEL R5
    CHANNEL_STATE R6
    mov   R4, COLOR_GRAY                ; stopped
    ieq   R6, SPUChannelState_Playing
    jf    R6, _not_playing
    mov   R4, COLOR_GREEN
_not_playing:
    SELECT_CHANNEL R5
    CHANNEL_STATE R6
    ieq   R6, SPUChannelState_Paused
    jf    R6, _not_paused
    mov   R4, COLOR_YELLOW
_not_paused:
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

; ---------------------------------------------------------------------------
; _start_music: play the theme on the music channel with the current volume and speed
;   in: nothing.  The music channel must be selected and stopped.  Clobbers: R0
; ---------------------------------------------------------------------------
_start_music:
    out   SPU_ChannelAssignedSound, SND_THEME   ; only accepted while the channel is stopped
    mov   R0, [MUSIC_VOL]
    out   SPU_ChannelVolume, R0
    mov   R0, [MUSIC_SPEED]
    out   SPU_ChannelSpeed, R0
    SPU_DO SPUCommand_PlaySelectedChannel       ; copies the sound's loop flag to the channel
    ret

; ---------------------------------------------------------------------------
; _alloc_channel: pick a channel for an effect
;   out: R0 = a stopped channel in 1..15 if there is one; else the next one in a rotation
;        (that one is playing and will be cut).  Leaves that channel selected.  Clobbers: R1
; ---------------------------------------------------------------------------
_alloc_channel:
    mov   R0, FIRST_FX
.scan:
    out   SPU_SelectedChannel, R0
    in    R1, SPU_ChannelState
    ieq   R1, SPUChannelState_Stopped
    jt    R1, .found
    iadd  R0, 1
    mov   R1, R0
    ilt   R1, 16
    jt    R1, .scan
    mov   R0, [NEXT_STEAL]              ; all 15 busy: steal in turn
    mov   R1, R0
    iadd  R1, 1
    imod  R1, 15
    mov   [NEXT_STEAL], R1
    iadd  R0, FIRST_FX
    out   SPU_SelectedChannel, R0
.found:
    ret

; ---------------------------------------------------------------------------
; _play_fx: play a sound effect once on a free channel
;   in:  R1 = sound number, R2 = speed (float; 1.0 = normal pitch)
;   out: nothing.  Clobbers: R0, R1
; ---------------------------------------------------------------------------
_play_fx:
    call  _alloc_channel
    SPU_DO SPUCommand_StopSelectedChannel       ; a stolen channel must be stopped before it takes a new sound
    out   SPU_ChannelAssignedSound, R1
    out   SPU_ChannelVolume, 1.0
    out   SPU_ChannelSpeed, R2
    SPU_DO SPUCommand_PlaySelectedChannel
    mov   R0, [FX_COUNT]
    INC   R0
    mov   [FX_COUNT], R0
    ret

_state_names:
    pointer _str_stopped, _str_paused, _str_playing
_str_stopped: string "STOPPED"
_str_paused:  string "PAUSED"
_str_playing: string "PLAYING"

%include "../lib/text.asm"
%include "../lib/draw.asm"
