; probe.asm: chapter 10 -- what do the SPU ports report while sounds play?
;
;   Frame 0 starts four channels; every frame the state of channels 0..3 and the positions
;   of channels 0 and 1 go to RAM (read them back with --dump):
;     ch 0  blip, not looping                    -> plays its 4,410 samples, then stops itself
;     ch 1  theme, loop flag set on the SOUND (SPU_SoundPlayWithLoop) before Play,
;           loop points 0..2939 (four frames' worth) so that the wrap is easy to see
;     ch 2  blip, loop flag written on the CHANNEL after Play (SPU_ChannelLoopEnabled)
;     ch 3  blip, loop flag written on the channel BEFORE Play: Play overwrites it
;   Build:  v32as --build-scripts -o obj/probe.vbin probe.asm && ./Make.sh
%include "../lib/hw.inc"
%title   "Chapter 10: SPU probe"
%version 1.0
%sound   SND_BLIP  "assets/blip.wav"
%sound   SND_THEME "assets/theme.wav"

%define FRAMES      32
%define LOG_STATE   0x00                ; LOG_STATE + 0x20 * channel + frame, channels 0..3
%define LOG_POS0    0x80                ; position of channel 0, per frame
%define LOG_POS1    0xA0                ; position of channel 1, per frame

_main:
    mov   R5, 0                         ; R5 = frame number

_frame:
    ; --- log the state of channels 0..3 ------------------------------------------------
    mov   R1, 0                         ; R1 = channel
_log:
    out   SPU_SelectedChannel, R1
    in    R2, SPU_ChannelState
    mov   R3, R1
    imul  R3, 0x20
    iadd  R3, R5
    mov   [R3], R2
    iadd  R1, 1
    mov   R0, R1
    ilt   R0, 4
    jt    R0, _log
    ; --- and the positions of channels 0 and 1 ------------------------------------------
    out   SPU_SelectedChannel, 0
    in    R2, SPU_ChannelPosition
    mov   R3, R5
    iadd  R3, LOG_POS0
    mov   [R3], R2
    out   SPU_SelectedChannel, 1
    in    R2, SPU_ChannelPosition
    mov   R3, R5
    iadd  R3, LOG_POS1
    mov   [R3], R2

    ; --- frame 0: start everything ------------------------------------------------------
    jt    R5, _after_start
    ; channel 0: plain
    out   SPU_SelectedChannel,      0
    out   SPU_ChannelAssignedSound, SND_BLIP
    out   SPU_Command, SPUCommand_PlaySelectedChannel
    ; channel 1: the loop flag and the loop points belong to the SOUND; Play copies the flag
    out   SPU_SelectedSound,        SND_THEME
    out   SPU_SoundLoopStart,       0
    out   SPU_SoundLoopEnd,         2939
    out   SPU_SoundPlayWithLoop,    1
    out   SPU_SelectedChannel,      1
    out   SPU_ChannelAssignedSound, SND_THEME
    out   SPU_Command, SPUCommand_PlaySelectedChannel
    ; channel 2: set the channel's own flag AFTER Play
    out   SPU_SelectedChannel,      2
    out   SPU_ChannelAssignedSound, SND_BLIP
    out   SPU_Command, SPUCommand_PlaySelectedChannel
    out   SPU_ChannelLoopEnabled,   1
    ; channel 3: the same flag BEFORE Play is overwritten with the sound's (blip: 0)
    out   SPU_SelectedChannel,      3
    out   SPU_ChannelAssignedSound, SND_BLIP
    out   SPU_ChannelLoopEnabled,   1
    out   SPU_Command, SPUCommand_PlaySelectedChannel
_after_start:
    iadd  R5, 1
    mov   R0, R5
    ilt   R0, FRAMES
    jf    R0, _done
    wait
    jmp   _frame
_done:
    wait
    jmp   _done
