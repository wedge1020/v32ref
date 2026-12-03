; sound.asm: the music channel and the sound effects
; ---------------------------------------------------------------------------
; Channel 0 plays the music (looping, volume 0.7); an effect takes the first stopped channel of
; 1..15 and is dropped when all are busy, so an effect can never cut the music off.
; ---------------------------------------------------------------------------

; _music_start: the theme from its beginning, looping. A channel's sound can only change
; while it is stopped, so stop first. Preserves all registers.
_music_start:
    out   SPU_SelectedChannel, 0
    out   SPU_Command, SPUCommand_StopSelectedChannel
    out   SPU_ChannelAssignedSound, SND_THEME
    out   SPU_ChannelVolume, 0.7
    out   SPU_ChannelSpeed, 1.0
    out   SPU_SelectedSound, SND_THEME
    out   SPU_SoundPlayWithLoop, 1                      ; copied to the channel when it starts
    out   SPU_Command, SPUCommand_PlaySelectedChannel
    ret

_music_stop:
    out   SPU_SelectedChannel, 0
    out   SPU_Command, SPUCommand_StopSelectedChannel
    ret

; Pause keeps the position; resume plays on from it (only if it IS paused: the play command
; on a playing channel would start it again).
_music_pause:
    out   SPU_SelectedChannel, 0
    out   SPU_Command, SPUCommand_PauseSelectedChannel
    ret

_music_resume:
    push  R0
    out   SPU_SelectedChannel, 0
    in    R0, SPU_ChannelState
    ieq   R0, SPUChannelState_Paused
    jf    R0, .done
    out   SPU_Command, SPUCommand_PlaySelectedChannel
.done:
    pop   R0
    ret

; _play_sfx: R0 = sound number, R1 = volume (float, 1.0 = as recorded): play it once on
; the first stopped effect channel. Preserves all registers.
_play_sfx:
    PUSHALL R2, R3
    mov   R2, 1
.try:
    out   SPU_SelectedChannel, R2
    in    R3, SPU_ChannelState
    ieq   R3, SPUChannelState_Stopped
    jt    R3, .found
    iadd  R2, 1
    mov   R3, R2
    ile   R3, 15
    jt    R3, .try
    jmp   .done                                         ; every channel is busy: drop it
.found:
    out   SPU_ChannelAssignedSound, R0
    out   SPU_ChannelVolume, R1
    out   SPU_ChannelSpeed, 1.0
    out   SPU_SelectedSound, R0
    out   SPU_SoundPlayWithLoop, 0                      ; an effect plays once
    out   SPU_Command, SPUCommand_PlaySelectedChannel
.done:
    POPALL R2, R3
    ret
