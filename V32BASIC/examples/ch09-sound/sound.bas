' sound.bas -- chapter 9: music on a channel of its own, effects on any free channel, pause, resume,
' volume and speed, and the state of the 16 channels drawn as a row of boxes.
'
'   A      an effect (shoot) on the first free channel
'   B      another (boom), a little higher or lower each time
'   X      pauses or resumes the music
'   START  starts the music again from its first note
'   L / R  the volume of everything down / up
'$TITLE: 'Sound'
DEFINT A-Z

CONST SNDTHEME = SOUNDFILE("assets/theme.wav")      ' sounds are numbered in the order they are named:
CONST SNDSHOOT = SOUNDFILE("assets/shoot.wav")      ' 0, 1, 2
CONST SNDBOOM = SOUNDFILE("assets/boom.wav")
CONST MUSIC = 15                    ' the music's own channel: effects never take it while it plays
CONST BA = 4, BB = 5, BX = 6, BL = 8, BR = 9, BSTART = 10

DIM SHARED colStopped, colPaused, colPlaying
colStopped = RGB(50, 55, 70)
colPaused = RGB(240, 170, 60)
colPlaying = RGB(80, 200, 120)

volume! = 1
PLAYSOUND SNDTHEME, MUSIC, .7, 1, 1             ' channel 15, volume 0.7, speed 1, loop
DO
    IF PADPRESSED(BA) THEN PLAYSOUND SNDSHOOT, , .4  ' no channel: the first stopped one
    IF PADPRESSED(BB) THEN PLAYSOUND SNDBOOM, , .6, .8 + RND * .4
    IF PADPRESSED(BX) THEN
        IF SOUNDSTATE(MUSIC) = 2 THEN PAUSESOUND MUSIC ELSE RESUMESOUND MUSIC
    END IF
    IF PADPRESSED(BSTART) THEN PLAYSOUND SNDTHEME, MUSIC, .7, 1, 1
    IF PADPRESSED(BL) AND volume! > .1 THEN volume! = volume! - .1: SOUNDVOLUME volume!
    IF PADPRESSED(BR) AND volume! < 2 THEN volume! = volume! + .1: SOUNDVOLUME volume!

    CLS
    DRAWTEXT (20, 20), "A SHOOT   B BOOM   X PAUSE MUSIC   START RESTART MUSIC", 1
    DRAWTEXT (20, 50), "L / R VOLUME" + STR$(CINT(volume! * 10) * 10) + "%", 1
    FOR ch = 0 TO 15
        SELECT CASE SOUNDSTATE(ch)          ' 0 stopped, 1 paused, 2 playing
        CASE 0: c = colStopped
        CASE 1: c = colPaused
        CASE ELSE: c = colPlaying
        END SELECT
        LINE (20 + ch * 38, 120)-(20 + ch * 38 + 32, 160), c, BF
        DRAWTEXT (26 + ch * 38, 170), RIGHT$(STR$(ch), 2), 1
    NEXT
    DRAWTEXT (20, 220), "CHANNEL 15 IS THE MUSIC", 1, colPlaying
    VSYNC
LOOP
