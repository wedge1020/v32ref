' synth.bas -- chapter 9: one tune two ways, V32SYNTH notes and the same tune recorded as a sound.
'
' '$TONE reads tune.tone: the song "theme" and the effects "coin" and "jump" become notes in the
' cartridge, plus one short looped sound per waveform, and the synth plays them on channels 4 to 15,
' one frame at each VSYNC. The recorded twin, obj/tune.wav, is the same song played into a WAV by
' MEDIAtoVIRCON (see the Makefile): a 13.7 s track that loops on channel 0.
'
'   A  switch between the synth and the recording
'   B  coin effect     X  jump effect (both from the synth: they play over either one)
'$TITLE: 'Synth'
'$TONE: 'tune.tone'
DEFINT A-Z

CONST SNDTUNE = SOUNDFILE("obj/tune.wav")
CONST RECCH = 0                     ' the synth keeps to channels 4 to 15; 0 to 3 are ours
CONST BA = 4, BB = 5, BX = 6

theme = TONE("theme")
coin = TONE("coin")
jump = TONE("jump")
recorded = 0

SYNTHPLAY theme
DO
    IF PADPRESSED(BA) THEN
        recorded = NOT recorded
        IF recorded THEN
            SYNTHSTOP                           ' the music voices; effects play on
            PLAYSOUND SNDTUNE, RECCH, 1, 1, 1   ' loop: one pass of a looping song joins its start
        ELSE
            STOPSOUND RECCH
            SYNTHPLAY theme
        END IF
    END IF
    IF PADPRESSED(BB) THEN SYNTHSFX coin
    IF PADPRESSED(BX) THEN SYNTHSFX jump

    CLS
    IF recorded THEN
        DRAWTEXT (20, 20), "PLAYING: THE RECORDING (CHANNEL 0)", 1
    ELSE
        DRAWTEXT (20, 20), "PLAYING: V32SYNTH NOTES (CHANNELS 4-15)", 1
    END IF
    DRAWTEXT (20, 50), "A SWITCH   B COIN   X JUMP", 1
    DRAWTEXT (20, 90), "IN THE CARTRIDGE:", 1
    DRAWTEXT (20, 115), "  V32SYNTH SONG      ABOUT 3 KB OF NOTES", 1
    DRAWTEXT (20, 140), "  ITS 6 WAVE SOUNDS  ABOUT 22 KB", 1
    DRAWTEXT (20, 165), "  RECORDED SONG      2,419,632 BYTES", 1
    FOR ch = 0 TO 15
        IF SOUNDSTATE(ch) = 2 THEN c = RGB(80, 200, 120) ELSE c = RGB(50, 55, 70)
        LINE (20 + ch * 38, 210)-(20 + ch * 38 + 32, 250), c, BF
        DRAWTEXT (26 + ch * 38, 260), RIGHT$(STR$(ch), 2), 1
    NEXT
    VSYNC                                       ' the synth advances once a frame
LOOP
