' scroller.bas -- Starfall in V32BASIC: the finished game of chapter 12, a side-scrolling shooter.
'
'   D-pad flies the ship, A fires, START pauses and resumes.
'   title -> SECTOR 1 -> SECTOR 2 -> YOU WIN; the last life lost is GAME OVER; START on the end screen is the title.
'
' The same game as the assembly, C, C++ and Lua scrollers (../../../starfall.md says exactly what it is).
' The pictures and the maps come from assets/, written by make_assets.py: layout.bi cuts the sprites,
' terrain1.bi and terrain2.bi are the maps. This file is the rules: a level being played, with every
' pool of things in it, and around it the screens of the game.
'$TITLE: 'Starfall'
'$VERSION: '1.0'
DEFINT A-Z                          ' whole numbers unless a name says otherwise: positions are SINGLE

'$INCLUDE: 'assets/layout.bi'

' ------------------------------------------------------------------------------------- constants

CONST WORLDW = MAPCOLS * TILE       ' 4000 pixels: the world is wider than the screen
CONST CAMERAEND = WORLDW - 640      ' 3360: the last position of the camera
CONST WAVELEAD = 60                 ' a wave launches when the screen's right edge is this near

CONST LAYERW = 640                  ' both backdrop pictures are as wide as the screen
CONST STARSTOP = 0, MOUNTAINSTOP = 220
CONST STARSFACTOR! = .1             ' of the camera's movement: far away
CONST MOUNTAINSFACTOR! = .35        ' nearer

CONST SHIPSPEED = 3                 ' pixels per frame, in each direction
CONST SHIPSTARTX = 100, SHIPSTARTY = 180    ' where it appears, from the camera's left edge
CONST SHIPMARGINX = 24              ' how close to the screen's sides it may fly
CONST SHIPMINY = 20, SHIPMAXY = 340
CONST SHIPHALFW = 18, SHIPHALFH = 9 ' half the hit box
CONST SHIPFRAMES = 3, SHIPFRAMETICKS = 4    ' the flame: three pictures of four frames each
CONST SHIPPROTECTION = 120          ' frames of protection after a start
CONST SHIPCOOLDOWN = 7              ' frames between two shots
CONST SHIPMUZZLEX = 24              ' a shot starts this far in front of the ship's centre
CONST STARTLIVES = 3

CONST MAXSHOTS = 24                 ' the pool of the player's shots
CONST SHOTSPEED = 7                 ' on top of the camera's, so that it outruns the screen
CONST SHOTHALFW = 6, SHOTHALFH = 2

CONST MAXDRONES = 12
CONST DRONESPEED! = 1.2             ' it flies left ...
CONST DRONEAMPLITUDE = 32           ' ... in a sine wave of this height ...
CONST DRONEPHASESTEP! = .07         ' ... that advances this many radians a frame
CONST DRONEPHASESKEW! = .02         ' radians per pixel of x: neighbours are out of step
CONST DRONEHALFW = 13, DRONEHALFH = 12
CONST DRONEFRAMES = 2, DRONEFRAMETICKS = 12
CONST DRONEHP = 2, DRONESCORE = 100

CONST MAXTANKS = 6
CONST TANKSPEED! = .4
CONST TANKHALFW = 19, TANKHALFH = 15        ' so a tank's centre is 15 above the top of the ground
CONST TANKFRAMES = 2, TANKFRAMETICKS = 10
CONST TANKHP = 5, TANKSCORE = 250
CONST TANKFIRSTRELOAD = 60          ' frames after it appears until it may fire
CONST TANKRELOAD = 100              ' frames between two shots
CONST TANKRANGE = 100               ' it fires only at a ship this far (or more) in front of it
CONST TANKMUZZLEY = 14              ' a shot starts this far above the tank's centre

CONST MAXENEMYSHOTS = 12
CONST ENEMYSHOTSPEED! = 2.5         ' world pixels per frame, whatever the direction
CONST ENEMYSHOTHALF = 4

CONST MAXBLASTS = 12                ' explosions
CONST BLASTFRAMES = 5, BLASTFRAMETICKS = 4  ' five pictures of four frames each

CONST HITFLASH = 4                  ' frames an enemy stays red after a hit
CONST SHIPDAMAGE = 5                ' what the ship does to what it runs into
CONST CLEARFRAMES = 180             ' from the end of the level to what follows it
CONST LOSTFRAMES = 150              ' from the last life to what follows it

CONST MAXWAVES = 20                 ' the longest wave table of a level
CONST LEVELCOUNT = 2
CONST KINDDRONE = 0, KINDTANK = 1   ' what a wave launches

CONST PHPLAYING = 0, PHCLEARED = 1, PHLOST = 2      ' what the level is doing
CONST STTITLE = 0, STPLAY = 1, STEND = 2            ' the screens of the game

CONST TITLESCROLL! = 1              ' how fast the title's backdrop slides
CONST BLINKFRAMES = 30              ' "PRESS START" is on for this many frames, then off

' the gamepad buttons, as PAD and PADPRESSED number them
CONST BLEFT = 0, BRIGHT = 1, BUP = 2, BDOWN = 3, BA = 4, BSTART = 10

' ------------------------------------------------------------------------------------- sound

CONST SNDTHEME = SOUNDFILE("assets/theme.wav")      ' the music, which loops
CONST SNDSHOOT = SOUNDFILE("assets/shoot.wav")
CONST SNDBOOM = SOUNDFILE("assets/boom.wav")
CONST SNDHURT = SOUNDFILE("assets/hurt.wav")
CONST SNDCLEAR = SOUNDFILE("assets/clear.wav")
CONST MUSICCHANNEL = 15             ' the music has a channel of its own; effects take any free one
CONST MUSICVOLUME! = .7
CONST FXSHOOT = 0, FXBOOM = 1, FXHURT = 2, FXCLEAR = 3

' ------------------------------------------------------------------------------------- types

' the player's ship: its centre in the world, and what it is doing
TYPE ShipT
    alive AS INTEGER                ' -1 while it flies
    x AS SINGLE
    y AS SINGLE
    cooldown AS INTEGER             ' frames until it may fire again
    protection AS INTEGER           ' frames of protection left: it cannot be hit, and it blinks
    anim AS INTEGER                 ' frame counter of the flame
END TYPE

' one of the player's shots: it flies right
TYPE ShotT
    alive AS INTEGER                ' a slot with 0 is free
    x AS SINGLE
    y AS SINGLE
END TYPE

' a drone: a saucer that flies left on a sine wave
TYPE DroneT
    alive AS INTEGER
    x AS SINGLE
    y AS SINGLE
    baseY AS SINGLE                 ' the middle of its wave
    phase AS SINGLE                 ' where it is in its wave, in radians
    hp AS INTEGER                   ' hit points left
    flash AS INTEGER                ' frames of red left after a hit
    anim AS INTEGER
END TYPE

' a tank: it drives left along the ground and shoots at the ship
TYPE TankT
    alive AS INTEGER
    x AS SINGLE
    y AS SINGLE
    hp AS INTEGER
    flash AS INTEGER
    reload AS INTEGER               ' frames until it may fire
    anim AS INTEGER
END TYPE

' a tank's shot: a straight line, in the direction it was aimed
TYPE EnemyShotT
    alive AS INTEGER
    x AS SINGLE
    y AS SINGLE
    vx AS SINGLE                    ' world pixels per frame
    vy AS SINGLE
END TYPE

' an explosion: it plays its five pictures and frees its slot
TYPE BlastT
    alive AS INTEGER
    x AS SINGLE
    y AS SINGLE
    age AS INTEGER                  ' frames since it began: 0 .. 19
END TYPE

' ------------------------------------------------------------------------------------- the level

' the map: a tile code for each row and column (0 empty, then the sprite of the tile: RGRASS, RDIRT,
' RROCK), and the top of the ground in each column
DIM SHARED tiles(MAPROWS - 1, MAPCOLS - 1), groundTop(MAPCOLS - 1)

' the level's name, its speed and its waves, sorted by x and ended by an x of -1
DIM SHARED levelName$, scroll AS SINGLE
DIM SHARED waveX(MAXWAVES) AS SINGLE, waveKind(MAXWAVES), waveCount(MAXWAVES)
DIM SHARED waveY(MAXWAVES) AS SINGLE, waveGap(MAXWAVES)
DIM SHARED nextWave                 ' the index of the next wave to launch

DIM SHARED camera AS SINGLE         ' the world x of the screen's left edge
DIM SHARED score, lives
DIM SHARED levelPhase               ' PHPLAYING, PHCLEARED or PHLOST
DIM SHARED endTimer                 ' frames left until the end of the level counts, once it is cleared or lost

DIM SHARED ship AS ShipT
DIM SHARED shots(MAXSHOTS - 1) AS ShotT
DIM SHARED drones(MAXDRONES - 1) AS DroneT
DIM SHARED tanks(MAXTANKS - 1) AS TankT
DIM SHARED eshots(MAXENEMYSHOTS - 1) AS EnemyShotT
DIM SHARED blasts(MAXBLASTS - 1) AS BlastT

' ------------------------------------------------------------------------------------- the game

DIM SHARED state                    ' STTITLE, STPLAY or STEND
DIM SHARED frame                    ' frames since the program began (the title's blink)
DIM SHARED titleCamera AS SINGLE    ' the title's backdrop slides on its own
DIM SHARED level                    ' the level being played: 1 or 2
DIM SHARED paused                   ' -1 while START has frozen the level
DIM SHARED won                      ' on the end screen: -1 for YOU WIN, 0 for GAME OVER

DIM SHARED colWhite, colYellow, colHit
colWhite = RGB(255, 255, 255)
colYellow = RGB(255, 255, 0)
colHit = RGB(255, 96, 96)           ' an enemy that has just been hit is drawn this red

ChangeState STTITLE
DO
    GameUpdate
    GameDraw
    VSYNC
    frame = frame + 1
LOOP

' ------------------------------------------------------------------------------------- level data

' each level: its name and scroll speed, then its waves as x, kind, count, y, gap (a tank's y is not
' used: it stands on the ground), then -1
Level1:
DATA "SECTOR 1", 1.5
DATA 700, 0, 4, 150, 50,    1000, 0, 3, 120, 60,    1150, 1, 1, 0, 0
DATA 1400, 0, 5, 180, 45,   1700, 1, 1, 0, 0,       1800, 0, 4, 130, 55
DATA 2050, 0, 4, 200, 55,   2250, 1, 2, 0, 140,     2600, 0, 6, 150, 40
DATA 2900, 1, 1, 0, 0,      3050, 0, 5, 120, 45,    3200, 0, 5, 200, 45
DATA 3400, 1, 2, 0, 160
DATA -1
Level2:
DATA "SECTOR 2", 2.0
DATA 700, 0, 5, 140, 40,    900, 1, 2, 0, 120,      1100, 0, 6, 190, 35
DATA 1350, 0, 6, 120, 35,   1500, 1, 2, 0, 100,     1800, 0, 7, 160, 35
DATA 2000, 1, 3, 0, 100,    2300, 0, 6, 130, 40,    2300, 0, 6, 200, 40
DATA 2700, 1, 3, 0, 110,    2900, 0, 8, 160, 30,    3150, 0, 6, 120, 35
DATA 3300, 0, 6, 210, 35,   3450, 1, 3, 0, 120
DATA -1

'$INCLUDE: 'assets/terrain1.bi'
'$INCLUDE: 'assets/terrain2.bi'

' ------------------------------------------------------------------------------------- the map

' reads level n: its name, speed and waves, and its map. The map's rows are strings of '.', '=', '#'
' and 'R', turned into tile codes once, here, and so is the top of the ground of every column, rather
' than every time a tank asks. ASC(line$, n) reads the nth character without making a string
SUB LoadLevel (n)
    IF n = 1 THEN RESTORE Level1 ELSE RESTORE Level2
    READ levelName$, scroll
    i = 0
    DO
        READ waveX(i)
        IF waveX(i) < 0 THEN EXIT DO
        READ waveKind(i), waveCount(i), waveY(i), waveGap(i)
        i = i + 1
    LOOP

    IF n = 1 THEN RESTORE Terrain1 ELSE RESTORE Terrain2
    FOR row = 0 TO MAPROWS - 1
        READ line$
        FOR col = 0 TO MAPCOLS - 1
            SELECT CASE ASC(line$, col + 1)
            CASE 61                         ' =
                tiles(row, col) = RGRASS
            CASE 35                         ' #
                tiles(row, col) = RDIRT
            CASE 82                         ' R
                tiles(row, col) = RROCK
            CASE ELSE
                tiles(row, col) = 0
            END SELECT
        NEXT
    NEXT
    FOR col = 0 TO MAPCOLS - 1
        groundTop(col) = MAPROWS * TILE         ' no grass: the bottom of the world
        FOR row = MAPROWS - 1 TO 0 STEP -1      ' the first grass from the top is the last one found
            IF tiles(row, col) = RGRASS THEN groundTop(col) = row * TILE
        NEXT
    NEXT
END SUB

' is the world point (x, y) inside a tile that is not empty? Outside the map nothing is solid. FIX
' truncates as C's (int) does; \ alone would round x first
FUNCTION Solid (x AS SINGLE, y AS SINGLE)
    col = FIX(x) \ TILE
    row = FIX(y) \ TILE
    IF col >= 0 AND col < MAPCOLS AND row >= 0 AND row < MAPROWS THEN Solid = tiles(row, col) <> 0
END FUNCTION

' the top of the ground under world x
FUNCTION GroundAt (x AS SINGLE)
    col = FIX(x) \ TILE
    IF col < 0 THEN col = 0
    IF col >= MAPCOLS THEN col = MAPCOLS - 1
    GroundAt = groundTop(col)
END FUNCTION

' is something centred at world x, half pixels wide on each side, on the screen?
FUNCTION OnScreen (x AS SINGLE, half)
    OnScreen = x + half > camera AND x - half < camera + 640
END FUNCTION

' do two hit boxes overlap? Two centres, and the sums of the two half sizes
FUNCTION Overlap (ax AS SINGLE, ay AS SINGLE, bx AS SINGLE, by AS SINGLE, halfW, halfH)
    Overlap = ABS(ax - bx) < halfW AND ABS(ay - by) < halfH
END FUNCTION

' ------------------------------------------------------------------------------------- sound

' an effect on the first free channel, at its volume; with every channel busy it is not heard
SUB Effect (fx)
    SELECT CASE fx
    CASE FXSHOOT
        PLAYSOUND SNDSHOOT, , .35
    CASE FXBOOM
        PLAYSOUND SNDBOOM, , .6
    CASE FXHURT
        PLAYSOUND SNDHURT, , .8
    CASE FXCLEAR
        PLAYSOUND SNDCLEAR, , .7
    END SELECT
END SUB

' ------------------------------------------------------------------------------------- starting things

' puts the ship at its starting place, relative to the camera, protected for a while
SUB ShipSpawn
    ship.alive = -1
    ship.x = camera + SHIPSTARTX
    ship.y = SHIPSTARTY
    ship.cooldown = 0
    ship.protection = SHIPPROTECTION
    ship.anim = 0
END SUB

' launches one of the player's shots from (x, y); with every slot alive it does nothing
SUB ShotFire (x AS SINGLE, y AS SINGLE)
    FOR i = 0 TO MAXSHOTS - 1
        IF NOT shots(i).alive THEN
            shots(i).alive = -1
            shots(i).x = x
            shots(i).y = y
            EXIT SUB
        END IF
    NEXT
END SUB

' launches a drone at (x, y). -1 if it did; 0, doing nothing, when every slot is alive
FUNCTION DroneSpawn (x AS SINGLE, y AS SINGLE)
    FOR i = 0 TO MAXDRONES - 1
        IF NOT drones(i).alive THEN
            drones(i).alive = -1
            drones(i).x = x
            drones(i).y = y
            drones(i).baseY = y
            drones(i).phase = x * DRONEPHASESKEW
            drones(i).hp = DRONEHP
            drones(i).flash = 0
            drones(i).anim = 0
            DroneSpawn = -1
            EXIT FUNCTION
        END IF
    NEXT
END FUNCTION

' launches a tank at world x. Its y is not asked for: its first update puts it on the ground
FUNCTION TankSpawn (x AS SINGLE)
    FOR i = 0 TO MAXTANKS - 1
        IF NOT tanks(i).alive THEN
            tanks(i).alive = -1
            tanks(i).x = x
            tanks(i).y = 0
            tanks(i).hp = TANKHP
            tanks(i).flash = 0
            tanks(i).reload = TANKFIRSTRELOAD
            tanks(i).anim = 0
            TankSpawn = -1
            EXIT FUNCTION
        END IF
    NEXT
END FUNCTION

' fires an enemy shot from (x, y) in the direction (dx, dy), which need not have length 1
SUB EnemyFire (x AS SINGLE, y AS SINGLE, dx AS SINGLE, dy AS SINGLE)
    length! = SQR(dx * dx + dy * dy)
    IF length! = 0 THEN EXIT SUB
    FOR i = 0 TO MAXENEMYSHOTS - 1
        IF NOT eshots(i).alive THEN
            eshots(i).alive = -1
            eshots(i).x = x
            eshots(i).y = y
            eshots(i).vx = dx / length! * ENEMYSHOTSPEED
            eshots(i).vy = dy / length! * ENEMYSHOTSPEED
            EXIT SUB
        END IF
    NEXT
END SUB

' starts an explosion at (x, y): the picture, if there is a slot, and the sound
SUB Explode (x AS SINGLE, y AS SINGLE)
    FOR i = 0 TO MAXBLASTS - 1
        IF NOT blasts(i).alive THEN
            blasts(i).alive = -1
            blasts(i).x = x
            blasts(i).y = y
            blasts(i).age = 0
            EXIT FOR
        END IF
    NEXT
    Effect FXBOOM
END SUB

' launches the enemies of wave w: count of them, gap pixels apart, the first at the wave's x. When a
' pool is full the rest of the wave is skipped
SUB Launch (w)
    FOR i = 0 TO waveCount(w) - 1
        x! = waveX(w) + i * waveGap(w)
        IF waveKind(w) = KINDTANK THEN
            ok = TankSpawn(x!)
        ELSE
            ok = DroneSpawn(x!, waveY(w))
        END IF
        IF NOT ok THEN EXIT FOR
    NEXT
END SUB

' puts the world at the start of level n, with the score and the lives the player brings, and starts
' the music from its first note
SUB LevelBegin (n, startScore, startLives)
    LoadLevel n
    level = n
    nextWave = 0
    camera = 0
    score = startScore
    lives = startLives
    levelPhase = PHPLAYING
    endTimer = 0
    FOR i = 0 TO MAXSHOTS - 1: shots(i).alive = 0: NEXT
    FOR i = 0 TO MAXDRONES - 1: drones(i).alive = 0: NEXT
    FOR i = 0 TO MAXTANKS - 1: tanks(i).alive = 0: NEXT
    FOR i = 0 TO MAXENEMYSHOTS - 1: eshots(i).alive = 0: NEXT
    FOR i = 0 TO MAXBLASTS - 1: blasts(i).alive = 0: NEXT
    ShipSpawn
    PLAYSOUND SNDTHEME, MUSICCHANNEL, MUSICVOLUME, 1, 1
END SUB

' ------------------------------------------------------------------------------------- damage

' the ship is hit: an explosion, one life less, and either the end or a new start. Nothing happens
' while the ship is protected, or already gone
SUB ShipHit
    IF NOT ship.alive OR ship.protection > 0 THEN EXIT SUB
    Explode ship.x, ship.y
    Effect FXHURT
    lives = lives - 1
    IF lives <= 0 THEN
        ship.alive = 0
        levelPhase = PHLOST
        endTimer = LOSTFRAMES
    ELSE
        ShipSpawn                           ' back to the start position, protected for a while
    END IF
END SUB

' drone i loses hit points and flashes; at none it explodes and its score is paid
SUB DroneHit (i, damage)
    drones(i).hp = drones(i).hp - damage
    drones(i).flash = HITFLASH
    IF drones(i).hp <= 0 THEN
        drones(i).alive = 0
        Explode drones(i).x, drones(i).y
        score = score + DRONESCORE
    END IF
END SUB

' the same for tank i
SUB TankHit (i, damage)
    tanks(i).hp = tanks(i).hp - damage
    tanks(i).flash = HITFLASH
    IF tanks(i).hp <= 0 THEN
        tanks(i).alive = 0
        Explode tanks(i).x, tanks(i).y
        score = score + TANKSCORE
    END IF
END SUB

' ------------------------------------------------------------------------------------- update

' flies the ship: the camera's speed plus the player's, kept inside the screen; it fires while A is held
SUB ShipUpdate
    dx = PAD(BLEFT) - PAD(BRIGHT)           ' PAD is -1 when a button is down: left gives -1, right 1
    dy = PAD(BUP) - PAD(BDOWN)
    ship.x = ship.x + scroll + dx * SHIPSPEED       ' it rides the camera, and moves on top of it
    ship.y = ship.y + dy * SHIPSPEED

    IF ship.x < camera + SHIPMARGINX THEN ship.x = camera + SHIPMARGINX
    IF ship.x > camera + 640 - SHIPMARGINX THEN ship.x = camera + 640 - SHIPMARGINX
    IF ship.y < SHIPMINY THEN ship.y = SHIPMINY
    IF ship.y > SHIPMAXY THEN ship.y = SHIPMAXY

    ship.anim = (ship.anim + 1) MOD (SHIPFRAMES * SHIPFRAMETICKS)

    IF ship.cooldown > 0 THEN ship.cooldown = ship.cooldown - 1
    IF PAD(BA) AND ship.cooldown = 0 THEN
        ShotFire ship.x + SHIPMUZZLEX, ship.y
        ship.cooldown = SHIPCOOLDOWN
        Effect FXSHOOT
    END IF

    IF ship.protection > 0 THEN ship.protection = ship.protection - 1
END SUB

' moves every shot; one that has left the screen on the right, or is inside the ground, is gone
SUB ShotsUpdate
    FOR i = 0 TO MAXSHOTS - 1
        IF shots(i).alive THEN
            shots(i).x = shots(i).x + SHOTSPEED + scroll
            IF shots(i).x > camera + 640 + 20 THEN
                shots(i).alive = 0
            ELSEIF Solid(shots(i).x, shots(i).y) THEN
                shots(i).alive = 0
            END IF
        END IF
    NEXT
END SUB

' moves every drone along its wave; one that has fallen behind the camera is gone
SUB DronesUpdate
    FOR i = 0 TO MAXDRONES - 1
        IF drones(i).alive THEN
            IF drones(i).flash > 0 THEN drones(i).flash = drones(i).flash - 1
            drones(i).phase = drones(i).phase + DRONEPHASESTEP     ' before it is used
            drones(i).x = drones(i).x - DRONESPEED
            drones(i).y = drones(i).baseY + DRONEAMPLITUDE * SIN(drones(i).phase)
            drones(i).anim = (drones(i).anim + 1) MOD (DRONEFRAMES * DRONEFRAMETICKS)
            IF drones(i).x < camera - 40 THEN drones(i).alive = 0
        END IF
    NEXT
END SUB

' moves every tank: it follows the ground, fires when it may, and is gone once it is behind the camera
SUB TanksUpdate
    FOR i = 0 TO MAXTANKS - 1
        IF tanks(i).alive THEN
            IF tanks(i).flash > 0 THEN tanks(i).flash = tanks(i).flash - 1
            tanks(i).x = tanks(i).x - TANKSPEED
            tanks(i).y = GroundAt(tanks(i).x) - TANKHALFH  ' on the ground, every frame
            tanks(i).anim = (tanks(i).anim + 1) MOD (TANKFRAMES * TANKFRAMETICKS)

            IF tanks(i).reload > 0 THEN tanks(i).reload = tanks(i).reload - 1
            IF tanks(i).reload = 0 AND ship.alive THEN
                IF tanks(i).x - ship.x > TANKRANGE AND tanks(i).x > camera AND tanks(i).x < camera + 640 THEN
                    EnemyFire tanks(i).x, tanks(i).y - TANKMUZZLEY, ship.x - tanks(i).x, ship.y - tanks(i).y
                    tanks(i).reload = TANKRELOAD
                END IF
            END IF
            IF tanks(i).x < camera - 60 THEN tanks(i).alive = 0
        END IF
    NEXT
END SUB

' moves every enemy shot; one that leaves the screen or the world, or enters the ground, is gone
SUB EnemyShotsUpdate
    FOR i = 0 TO MAXENEMYSHOTS - 1
        IF eshots(i).alive THEN
            eshots(i).x = eshots(i).x + eshots(i).vx
            eshots(i).y = eshots(i).y + eshots(i).vy
            IF NOT OnScreen(eshots(i).x, 8) OR eshots(i).y < 0 OR eshots(i).y > 360 THEN
                eshots(i).alive = 0
            ELSEIF Solid(eshots(i).x, eshots(i).y) THEN
                eshots(i).alive = 0
            END IF
        END IF
    NEXT
END SUB

' ages every explosion; at twenty frames its slot is free again
SUB BlastsUpdate
    FOR i = 0 TO MAXBLASTS - 1
        IF blasts(i).alive THEN
            blasts(i).age = blasts(i).age + 1
            IF blasts(i).age >= BLASTFRAMES * BLASTFRAMETICKS THEN blasts(i).alive = 0
        END IF
    NEXT
END SUB

' launches every wave that is due: the table is sorted, so only the next one needs asking
SUB WavesUpdate
    DO WHILE waveX(nextWave) >= 0
        IF camera + 640 + WAVELEAD < waveX(nextWave) THEN EXIT DO
        Launch nextWave
        nextWave = nextWave + 1
    LOOP
END SUB

' the camera moves right; at the end of the world it stops, and the level is cleared (once)
SUB CameraUpdate
    IF camera < CAMERAEND THEN
        camera = camera + scroll
        EXIT SUB
    END IF
    camera = CAMERAEND
    IF levelPhase = PHPLAYING THEN
        levelPhase = PHCLEARED
        endTimer = CLEARFRAMES
        Effect FXCLEAR
    END IF
END SUB

' ------------------------------------------------------------------------------------- collisions

' is any of five points of the ship's outline inside a solid tile?
FUNCTION ShipInTerrain
    x! = ship.x
    y! = ship.y
    ShipInTerrain = Solid(x! + 18, y!) OR Solid(x! - 18, y! - 8) OR Solid(x! - 18, y! + 8) OR Solid(x!, y! + 11) OR Solid(x!, y! - 11)
END FUNCTION

' shot s against the enemies: the first drone or tank it overlaps takes one damage, and the shot is spent
SUB ShotCollide (s)
    x! = shots(s).x
    y! = shots(s).y
    FOR i = 0 TO MAXDRONES - 1
        IF drones(i).alive THEN
            IF Overlap(x!, y!, drones(i).x, drones(i).y, SHOTHALFW + DRONEHALFW, SHOTHALFH + DRONEHALFH) THEN
                DroneHit i, 1
                shots(s).alive = 0
                EXIT SUB
            END IF
        END IF
    NEXT
    FOR i = 0 TO MAXTANKS - 1
        IF tanks(i).alive THEN
            IF Overlap(x!, y!, tanks(i).x, tanks(i).y, SHOTHALFW + TANKHALFW, SHOTHALFH + TANKHALFH) THEN
                TankHit i, 1
                shots(s).alive = 0
                EXIT SUB
            END IF
        END IF
    NEXT
END SUB

' the ship against drones, then tanks, then enemy shots: in each group the first thing it overlaps
' takes five damage (so it is destroyed), and the ship is hit
SUB ShipCollide
    FOR i = 0 TO MAXDRONES - 1
        IF drones(i).alive THEN
            IF Overlap(ship.x, ship.y, drones(i).x, drones(i).y, SHIPHALFW + DRONEHALFW, SHIPHALFH + DRONEHALFH) THEN
                DroneHit i, SHIPDAMAGE
                ShipHit
                EXIT FOR
            END IF
        END IF
    NEXT
    FOR i = 0 TO MAXTANKS - 1
        IF tanks(i).alive THEN
            IF Overlap(ship.x, ship.y, tanks(i).x, tanks(i).y, SHIPHALFW + TANKHALFW, SHIPHALFH + TANKHALFH) THEN
                TankHit i, SHIPDAMAGE
                ShipHit
                EXIT FOR
            END IF
        END IF
    NEXT
    FOR i = 0 TO MAXENEMYSHOTS - 1
        IF eshots(i).alive THEN
            IF Overlap(ship.x, ship.y, eshots(i).x, eshots(i).y, SHIPHALFW + ENEMYSHOTHALF, SHIPHALFH + ENEMYSHOTHALF) THEN
                eshots(i).alive = 0
                ShipHit
                EXIT FOR
            END IF
        END IF
    NEXT
END SUB

' all the collisions of a frame, in the order the rules give
SUB WorldCollide
    IF ship.alive THEN
        IF ShipInTerrain THEN ShipHit
    END IF
    FOR i = 0 TO MAXSHOTS - 1
        IF shots(i).alive THEN ShotCollide i
    NEXT
    IF ship.alive THEN ShipCollide
END SUB

' one frame of the level, in the order of the rules: timer, camera, waves, movers, collisions
SUB WorldUpdate
    IF levelPhase <> PHPLAYING AND endTimer > 0 THEN endTimer = endTimer - 1
    CameraUpdate
    WavesUpdate
    IF ship.alive THEN ShipUpdate
    TanksUpdate
    DronesUpdate
    ShotsUpdate
    EnemyShotsUpdate
    BlastsUpdate
    WorldCollide
END SUB

' ------------------------------------------------------------------------------------- draw

' one backdrop picture, shifted left by its share of the camera. The picture is 640 wide and repeats:
' when the shift is more than 0, a second copy fills the gap on the right
SUB DrawLayer (n, top, factor AS SINGLE, cam AS SINGLE)
    offset = FIX(cam * factor) MOD LAYERW       ' 0 .. 639
    SPRITE n, (-offset, top)
    IF offset > 0 THEN SPRITE n, (LAYERW - offset, top)
END SUB

' the two backdrop layers, the far one first
SUB DrawBackdrop (cam AS SINGLE)
    DrawLayer BSTARS, STARSTOP, STARSFACTOR, cam
    DrawLayer BMOUNTAINS, MOUNTAINSTOP, MOUNTAINSFACTOR, cam
END SUB

' the ground: only the columns that are on the screen, and only the tiles that are not empty
SUB DrawGround
    camX = FIX(camera)
    first = camX \ TILE
    last = first + 640 \ TILE                   ' 16 columns further: 17 cover the screen at any offset
    IF last >= MAPCOLS THEN last = MAPCOLS - 1
    FOR row = 0 TO MAPROWS - 1
        y = row * TILE
        FOR col = first TO last
            t = tiles(row, col)
            IF t THEN SPRITE t, (col * TILE - camX, y)      ' the tile code is its sprite
        NEXT
    NEXT
END SUB

' a sprite of the world, at world (x, y); an enemy is red while it flashes
SUB PutWorld (n, x AS SINGLE, y AS SINGLE, flash)
    IF flash > 0 THEN
        SPRITE n, (FIX(x - camera), FIX(y)), , , , colHit
    ELSE
        SPRITE n, (FIX(x - camera), FIX(y))
    END IF
END SUB

' everything of the world that is on the screen, back to front: tanks, drones, shots, enemy shots, explosions
SUB DrawActors
    FOR i = 0 TO MAXTANKS - 1
        IF tanks(i).alive THEN
            IF OnScreen(tanks(i).x, TANKHALFW + 4) THEN PutWorld RTANK0 + tanks(i).anim \ TANKFRAMETICKS, tanks(i).x, tanks(i).y, tanks(i).flash
        END IF
    NEXT
    FOR i = 0 TO MAXDRONES - 1
        IF drones(i).alive THEN
            IF OnScreen(drones(i).x, DRONEHALFW + 4) THEN PutWorld RDRONE0 + drones(i).anim \ DRONEFRAMETICKS, drones(i).x, drones(i).y, drones(i).flash
        END IF
    NEXT
    FOR i = 0 TO MAXSHOTS - 1
        IF shots(i).alive THEN
            IF OnScreen(shots(i).x, SHOTHALFW + 4) THEN PutWorld RSHOT, shots(i).x, shots(i).y, 0
        END IF
    NEXT
    FOR i = 0 TO MAXENEMYSHOTS - 1
        IF eshots(i).alive THEN
            IF OnScreen(eshots(i).x, ENEMYSHOTHALF + 4) THEN PutWorld RENEMYSHOT, eshots(i).x, eshots(i).y, 0
        END IF
    NEXT
    FOR i = 0 TO MAXBLASTS - 1
        IF blasts(i).alive THEN
            IF OnScreen(blasts(i).x, 12) THEN PutWorld RBOOM0 + blasts(i).age \ BLASTFRAMETICKS, blasts(i).x, blasts(i).y, 0
        END IF
    NEXT
END SUB

' the ship, with its flame; while it is protected it is drawn on every other group of four frames
SUB DrawShip
    IF (ship.protection \ 4) MOD 2 = 0 THEN PutWorld RSHIP0 + ship.anim \ SHIPFRAMETICKS, ship.x, ship.y, 0
END SUB

' a score as six digits, zeros first: 000420
FUNCTION Digits6$ (value)
    Digits6$ = RIGHT$("00000" + LTRIM$(STR$(value)), 6)
END FUNCTION

' text in the console's font, enlarged scale times, centred on the screen at height y
SUB TextCentered (y, t$, scale, c)
    DRAWTEXT ((640 - LEN(t$) * 10 * scale) \ 2, y), t$, scale, c
END SUB

' the heads-up display: the score, a life icon for each life left, and the name of the level
SUB DrawHud
    DRAWTEXT (10, 6), "SCORE", 1, colWhite
    DRAWTEXT (70, 6), Digits6$(score), 1, colWhite
    FOR i = 0 TO lives - 1
        SPRITE RLIFE, (300 + 26 * i, 16)
    NEXT
    DRAWTEXT (630 - LEN(levelName$) * 10, 6), levelName$, 1, colWhite
END SUB

' one frame of the level, back to front: backdrop, ground, enemies, shots, explosions, ship, HUD
SUB DrawWorld
    DrawBackdrop camera
    DrawGround
    DrawActors
    IF ship.alive THEN DrawShip
    DrawHud
END SUB

' ------------------------------------------------------------------------------------- the screens

' every change of screen goes through here, so entering one has a single place to set things up
SUB ChangeState (nextState)
    SELECT CASE nextState
    CASE STTITLE
        STOPSOUND MUSICCHANNEL
        titleCamera = 0
    CASE STPLAY                             ' a new game: level 1, no score, all lives
        paused = 0
        LevelBegin 1, 0, STARTLIVES
    CASE STEND
        STOPSOUND MUSICCHANNEL
    END SELECT
    state = nextState
END SUB

' the title: the backdrop slides; START or A begins a game
SUB UpdateTitle
    titleCamera = titleCamera + TITLESCROLL
    IF PADPRESSED(BSTART) OR PADPRESSED(BA) THEN ChangeState STPLAY
END SUB

' the level: START pauses it (the music with it) and resumes it; otherwise it runs, and what it ends
' with decides what comes next
SUB UpdatePlay
    IF PADPRESSED(BSTART) THEN
        paused = NOT paused
        IF paused THEN PAUSESOUND MUSICCHANNEL ELSE RESUMESOUND MUSICCHANNEL
    END IF
    IF paused THEN EXIT SUB

    WorldUpdate
    IF levelPhase = PHCLEARED AND endTimer <= 0 THEN
        IF level < LEVELCOUNT THEN
            LevelBegin level + 1, score, lives      ' the next level, with the score and the lives so far
        ELSE
            won = -1
            ChangeState STEND
        END IF
    ELSEIF levelPhase = PHLOST AND endTimer <= 0 THEN
        won = 0
        ChangeState STEND
    END IF
END SUB

' the end: START returns to the title
SUB UpdateEnd
    IF PADPRESSED(BSTART) THEN ChangeState STTITLE
END SUB

' one frame of the game: do what the current screen says (draws nothing)
SUB GameUpdate
    SELECT CASE state
    CASE STTITLE
        UpdateTitle
    CASE STPLAY
        UpdatePlay
    CASE STEND
        UpdateEnd
    END SELECT
END SUB

' the title: the sliding backdrop, the name, the controls, and a prompt that blinks twice a second
SUB DrawTitle
    DrawBackdrop titleCamera
    TextCentered 110, "STARFALL", 4, colYellow
    TextCentered 200, "D-PAD: FLY    A: FIRE    START: PAUSE", 1, colWhite
    IF (frame \ BLINKFRAMES) MOD 2 = 0 THEN TextCentered 260, "PRESS START", 1, colWhite
END SUB

' the end: how it ended, the score as six digits, and the way out
SUB DrawEnd
    IF won THEN TextCentered 110, "YOU WIN", 3, colYellow ELSE TextCentered 110, "GAME OVER", 3, colYellow
    TextCentered 190, "SCORE", 1, colWhite
    DRAWTEXT ((640 - 6 * 10) \ 2, 215), Digits6$(score), 1, colWhite
    TextCentered 280, "PRESS START", 1, colWhite
END SUB

' one frame of picture: clear, then draw what the current screen says (changes nothing)
SUB GameDraw
    CLS
    SELECT CASE state
    CASE STTITLE
        DrawTitle
    CASE STPLAY
        DrawWorld
    CASE STEND
        DrawEnd
    END SELECT
END SUB
