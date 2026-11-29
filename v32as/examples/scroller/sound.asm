; sound.asm: the music channel and the sound effects
; ---------------------------------------------------------------------------
; Channel 0 plays the music (looping); the effects take the channels 1..15 in turn, so
; an effect can never cut the music off.
; ---------------------------------------------------------------------------
_music_start:
    out   SPU_SelectedChannel, 0
    out   SPU_Command, SPUCommand_StopSelectedChannel   ; a channel's sound can only change while stopped
    out   SPU_ChannelAssignedSound, SND_MUSIC
    out   SPU_ChannelVolume, 0.5
    out   SPU_SelectedSound, SND_MUSIC
    out   SPU_SoundPlayWithLoop, 1                      ; copied to the channel when it starts
    out   SPU_Command, SPUCommand_PlaySelectedChannel
    ret

_music_stop:
    out   SPU_SelectedChannel, 0
    out   SPU_Command, SPUCommand_StopSelectedChannel
    ret

; _play_sfx: R0 = sound number: play it once on the next effect channel (1..15).
; Preserves all registers.
_play_sfx:
    PUSHALL R1, R2
    mov   R1, [VAR_SFX_CHAN]        ; 0..14
    mov   R2, R1
    iadd  R2, 1
    imod  R2, 15
    mov   [VAR_SFX_CHAN], R2        ; the next time: the next channel
    iadd  R1, 1                     ; this time: channel 1..15
    out   SPU_SelectedChannel, R1
    out   SPU_Command, SPUCommand_StopSelectedChannel
    out   SPU_ChannelAssignedSound, R0
    out   SPU_ChannelVolume, 0.8
    out   SPU_SelectedSound, R0
    out   SPU_SoundPlayWithLoop, 0                      ; an effect plays once
    out   SPU_Command, SPUCommand_PlaySelectedChannel
    POPALL R1, R2
    ret
