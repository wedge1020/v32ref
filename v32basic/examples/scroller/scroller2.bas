' scroller2.bas -- step 2 of chapter 12: the ship and its shots.
'
' Step 1 plus the player. The d-pad flies the ship, which rides the camera and moves on top of it, is kept
' on the screen and shows its three flame frames. A fires a stream of shots, a pool of 24 that fly right
' until they leave the screen or hit the ground. The ground and the ceiling hit the ship: it starts again
' from its starting place, protected and blinking for two seconds. From here on the camera stops at the
' end of the world; the ship goes on flying in the last screen.
'$TITLE: 'scroller2'
DEFINT A-Z

'$INCLUDE: 'assets/layout.bi'

' ------------------------------------------------------------------------------------- constants

CONST WORLDW = MAPCOLS * TILE       ' 4000 pixels: the world is wider than the screen
CONST CAMERAEND = WORLDW - 640      ' 3360: the last position of the camera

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

CONST MAXSHOTS = 24                 ' the pool of the player's shots
CONST SHOTSPEED = 7                 ' on top of the camera's, so that it outruns the screen
CONST SHOTHALFW = 6, SHOTHALFH = 2

CONST SCROLLSPEED! = 1.5            ' world pixels per frame (level 1)

' the gamepad buttons, as PAD and PADPRESSED number them
CONST BLEFT = 0, BRIGHT = 1, BUP = 2, BDOWN = 3, BA = 4, BSTART = 10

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

' ------------------------------------------------------------------------------------- the world

DIM SHARED tiles(MAPROWS - 1, MAPCOLS - 1), groundTop(MAPCOLS - 1)
DIM SHARED camera AS SINGLE         ' the world x of the screen's left edge
DIM SHARED scroll AS SINGLE         ' how far it moves each frame
DIM SHARED ship AS ShipT
DIM SHARED shots(MAXSHOTS - 1) AS ShotT
DIM SHARED colHit                   ' (step 3 draws enemies that have been hit in this red)
colHit = RGB(255, 96, 96)

scroll = SCROLLSPEED
LoadMap
ShipSpawn
DO
    IF camera < CAMERAEND THEN camera = camera + scroll ELSE camera = CAMERAEND
    ShipUpdate
    ShotsUpdate
    IF ShipInTerrain AND ship.protection = 0 THEN ShipSpawn     ' the ground hits it: start again
    CLS
    DrawBackdrop camera
    DrawGround
    FOR i = 0 TO MAXSHOTS - 1
        IF shots(i).alive THEN
            IF OnScreen(shots(i).x, SHOTHALFW + 4) THEN PutWorld RSHOT, shots(i).x, shots(i).y, 0
        END IF
    NEXT
    DrawShip
    VSYNC
LOOP

'$INCLUDE: 'assets/terrain1.bi'

' ------------------------------------------------------------------------------------- the map

' reads the map of level 1. The map's rows are strings of '.', '=', '#'
' and 'R', turned into tile codes once, here, and so is the top of the ground of every column, rather
' than every time a tank asks. ASC(line$, n) reads the nth character without making a string
SUB LoadMap
    RESTORE Terrain1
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

' is something centred at world x, half pixels wide on each side, on the screen?
FUNCTION OnScreen (x AS SINGLE, half)
    OnScreen = x + half > camera AND x - half < camera + 640
END FUNCTION

' ------------------------------------------------------------------------------------- the ship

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

' ------------------------------------------------------------------------------------- collisions

' is any of five points of the ship's outline inside a solid tile?
FUNCTION ShipInTerrain
    x! = ship.x
    y! = ship.y
    ShipInTerrain = Solid(x! + 18, y!) OR Solid(x! - 18, y! - 8) OR Solid(x! - 18, y! + 8) OR Solid(x!, y! + 11) OR Solid(x!, y! - 11)
END FUNCTION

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

' the ship, with its flame; while it is protected it is drawn on every other group of four frames
SUB DrawShip
    IF (ship.protection \ 4) MOD 2 = 0 THEN PutWorld RSHIP0 + ship.anim \ SHIPFRAMETICKS, ship.x, ship.y, 0
END SUB
