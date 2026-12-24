[English](12-tutorial-scroller.md) | [Español](12-tutorial-scroller.es.md) | **Français**

# 12. Tutoriel : Scroller

Le troisième jeu est **Starfall**, un jeu de tir à défilement horizontal (*side-scroller*) : un monde de 4 000 pixels de large qui défile à sa propre vitesse, un vaisseau qui le survole et tire, des soucoupes qui zigzaguent dans le ciel, des chars qui roulent au sol et ripostent, des explosions, deux niveaux, de la musique et une pause. C'est le plus gros programme de la série, et celui où l'organisation des données compte le plus : un monde plus large que l'écran, des cartes lues depuis `DATA`, et des réserves d'enregistrements pour tout ce qui apparaît et disparaît.

C'est le même jeu que les scrollers en [assembleur](../v32as/13-tutorial-scroller.fr.md), en [C](../v32cc/12-tutorial-scroller.fr.md), en [C++](../v32cxx/15-tutorial-scroller.fr.md) et en [Lua](../v32lua/12-tutorial-scroller.fr.md). Ses règles, ses nombres, ses vagues, ses graphismes et ses sons sont fixés dans [`starfall.md`](../starfall.fr.md), et la version V32BASIC les suit de si près qu'avec les mêmes boutons, elle dessine la même image que la version C sur chacune des trames comparées ([plus bas](#le-comparer-à-la-version-c)). Les sources se trouvent dans [examples/scroller/](examples/scroller/README.fr.md).

![STARFALL en jaune sur le fond étoilé, avec les commandes et PRESS START](images/ch12-title.png)

## Sommaire

- [Comment lire ce chapitre](#comment-lire-ce-chapitre)
- [La conception](#la-conception)
  - [Le monde et la caméra](#le-monde-et-la-caméra)
  - [Nombres entiers et SINGLE](#nombres-entiers-et-single)
- [Les ressources](#les-ressources)
- [Étape 1 : la caméra, le fond et le sol](#étape-1--la-caméra-le-fond-et-le-sol)
  - [La carte de tuiles](#la-carte-de-tuiles)
  - [La parallaxe](#la-parallaxe)
  - [Ne dessiner que ce qui est à l'écran](#ne-dessiner-que-ce-qui-est-à-lécran)
- [Étape 2 : le vaisseau et ses tirs](#étape-2--le-vaisseau-et-ses-tirs)
  - [Un vaisseau qui suit la caméra](#un-vaisseau-qui-suit-la-caméra)
  - [Des réserves d'enregistrements](#des-réserves-denregistrements)
  - [Toucher le sol](#toucher-le-sol)
- [Étape 3 : les vagues, les ennemis et les règles](#étape-3--les-vagues-les-ennemis-et-les-règles)
  - [Les niveaux en DATA](#les-niveaux-en-data)
  - [Charger un niveau](#charger-un-niveau)
  - [Des drones sur une sinusoïde](#des-drones-sur-une-sinusoïde)
  - [Des chars au sol](#des-chars-au-sol)
  - [Viser un tir](#viser-un-tir)
  - [Des boîtes qui se chevauchent](#des-boîtes-qui-se-chevauchent)
  - [Dégâts, vies et fin de niveau](#dégâts-vies-et-fin-de-niveau)
  - [L'ordre d'une trame](#lordre-dune-trame)
- [Étape 4 : le jeu complet](#étape-4--le-jeu-complet)
  - [Musique et effets](#musique-et-effets)
  - [Écrans et pause](#écrans-et-pause)
  - [Deux niveaux](#deux-niveaux)
- [Le comparer à la version C](#le-comparer-à-la-version-c)
- [Ce que ça coûte](#ce-que-ça-coûte)
- [Compilez et lancez](#compilez-et-lancez)
- [Idées pour aller plus loin](#idées-pour-aller-plus-loin)

## Comment lire ce chapitre

| Fichier | Ce que c'est |
|---|---|
| `scroller1.bas` | étape 1 : la caméra, deux couches de parallaxe et le sol tiré de la carte de tuiles |
| `scroller2.bas` | étape 2 : le vaisseau, ses tirs, et le sol qui le percute |
| `scroller3.bas` | étape 3 : vagues, drones, chars, tirs ennemis, explosions, dégâts, vies, score : le jeu sur un niveau, sans son ni écrans |
| `scroller.bas` | le jeu terminé : musique et effets, l'écran titre, la pause, le niveau 2 et l'écran de fin |
| `assets/layout.bi` | écrit par `make_assets.py` : la taille de la carte, les deux textures et un sprite par image |
| `assets/terrain1.bi`, `terrain2.bi` | écrits par `make_assets.py` : les deux cartes, sous forme de `DATA` |
| `make_assets.py` | écrit les images, les sons et les trois fichiers `.bi` |

Les étapes sont découpées dans le programme terminé, procédure par procédure, si bien qu'une procédure se lit de la même façon dans toutes les étapes qui la contiennent. Compilez une étape comme n'importe quel autre programme :

```sh
$ cd examples/scroller
$ V32BASIC scroller2.bas -o obj/scroller2.vbin --rom-xml=obj/scroller2.xml && ./Make.sh
```

## La conception

### Le monde et la caméra

Le monde est une carte de 100 x 9 tuiles de 40 x 40 pixels : 4 000 x 360. L'écran en montre 640. Lesquels, c'est un seul nombre qui le dit, la **caméra** : le x, dans le monde, du bord gauche de l'écran. Tout dans le jeu a une position dans le monde, et se dessine à son x dans le monde moins la caméra :

```basic
' un sprite du monde, à la position (x, y) du monde ; un ennemi est rouge tant qu'il clignote
SUB PutWorld (n, x AS SINGLE, y AS SINGLE, flash)
    IF flash > 0 THEN
        SPRITE n, (FIX(x - camera), FIX(y)), , , , colHit
    ELSE
        SPRITE n, (FIX(x - camera), FIX(y))
    END IF
END SUB
```

La caméra avance vers la droite à la vitesse du niveau, 1,5 pixel par trame au niveau 1 et 2 au niveau 2, et s'arrête à 3 360, où l'écran montre les 640 derniers pixels du monde. L'écran lui-même ne défile pas : déplacer la caméra, *c'est* le défilement.

### Nombres entiers et SINGLE

Le programme commence par `DEFINT A-Z` comme Snake, donc les compteurs, les indices, les minuteries et la carte sont des entiers. Tout ce qui se déplace par fractions de pixel est déclaré `AS SINGLE` : la caméra, les positions et les vitesses dans les enregistrements, et les paramètres qui les reçoivent. Là où une position devient un pixel ou une tuile, elle passe par `FIX`, qui supprime la partie fractionnaire comme le fait le `(int)` du C. `x \ TILE` seul commencerait par *arrondir* x à l'entier, et un point à 39,6 tomberait dans la tuile suivante ([chapitre 5](05-basic-on-vircon32.fr.md#arithmétique-et-arrondi)). C'est ce seul détail qui décide si un tir touche le sol à la même trame que dans les autres versions.

## Les ressources

`make_assets.py` dessine les images et écrit les sons, et écrit aussi trois fichiers d'inclusion, pour que le BASIC n'ait jamais à savoir où se trouve une image dans sa planche :

- `assets/sheet.png`, 256 x 160 : les trois tuiles de terrain, les trois images de la flamme du vaisseau, deux images chacun pour un drone et un char, les deux tirs, cinq images d'explosion et l'icône de vie.
- `assets/backdrop.png`, 640 x 500 : le ciel étoilé (640 x 360) au-dessus d'une bande de montagnes (640 x 140).
- `theme.wav`, `shoot.wav`, `boom.wav`, `hurt.wav`, `clear.wav`.
- `assets/layout.bi` : la taille de la carte, les textures et un `SPRITEDEF` pour chaque image.
- `assets/terrain1.bi` et `terrain2.bi` : les cartes.

`layout.bi` commence ainsi :

```basic
CONST MAPROWS = 9, MAPCOLS = 100     ' chaque carte : lignes et colonnes de tuiles
CONST TILE = 40                       ' une tuile fait 40 x 40 pixels

CONST SHEET = TEXTURE("assets/sheet.png")         ' tuiles de terrain, vaisseau, ennemis, tirs, explosion
CONST BACKDROP = TEXTURE("assets/backdrop.png")   ' les étoiles (640 x 360) au-dessus des montagnes (640 x 140)

CONST RGRASS = 1
CONST RDIRT = 2
CONST RROCK = 3
CONST RSHIP0 = 4
...
SPRITEDEF RGRASS, SHEET, (0, 0)-(39, 39), (0, 0)
SPRITEDEF RDIRT, SHEET, (40, 0)-(79, 39), (0, 0)
SPRITEDEF RROCK, SHEET, (80, 0)-(119, 39), (0, 0)
SPRITEDEF RSHIP0, SHEET, (0, 40)-(39, 63), (20, 12)
...
SPRITEDEF BSTARS, BACKDROP, (0, 0)-(639, 359), (0, 0)
SPRITEDEF BMOUNTAINS, BACKDROP, (0, 360)-(639, 499), (0, 0)
```

Les numéros de sprite 1 à 18 sont les numéros de région des autres versions, si bien qu'un numéro désigne la même image dans tous les langages. Les tuiles sont placées par leur coin supérieur gauche ; tout le reste par son centre. Chaque programme l'inclut près du début :

```basic
'$INCLUDE: 'assets/layout.bi'
```

`'$INCLUDE` colle un fichier à l'endroit où il se trouve ([chapitre 13](13-data-includes-and-saves.fr.md#fichiers-dinclusion)). Son chemin est relatif au fichier qui l'inclut, et les chemins de `TEXTURE` qu'il contient sont relatifs au programme principal, qui se trouve ici dans le même dossier. Un fichier généré a deux avantages sur des nombres écrits à la main : ils ne peuvent pas contredire l'image, et changer les graphismes revient à relancer le script.

## Étape 1 : la caméra, le fond et le sol

[scroller1.bas](examples/scroller/scroller1.bas) fait avancer la caméra sur le niveau 1 et dessine le fond et le sol ; au bout du monde, il recommence.

![Le ciel nocturne avec une grande lune violette, des montagnes basses à l'horizon, de l'herbe en bas, un plafond de roche grise en haut à droite, et CAMERA 0675 dans le coin](images/ch12-step1.png)

```basic
LoadMap
DO
    camera = camera + SCROLLSPEED
    IF camera >= CAMERAEND THEN camera = 0
    CLS
    DrawBackdrop camera
    DrawGround
    DRAWTEXT (10, 6), "CAMERA " + RIGHT$("000" + LTRIM$(STR$(FIX(camera))), 4)
    VSYNC
LOOP
```

### La carte de tuiles

(Une carte dessinée dans Tiled peut aussi se lire directement, avec [`TILEMAP`](13-data-includes-and-saves.fr.md#les-cartes-de-tuiles-de-tiled).) Une carte s'écrit sous forme de texte, une chaîne par ligne de tuiles, un caractère par tuile, pour pouvoir la lire et la modifier à l'œil. `terrain1.bi` la contient sous forme de `DATA` sous une étiquette :

```basic
Terrain1:
DATA ".........................RRRRRRRRRRRRRRRRRRRRRRRRR.....RRRR.....RR.......RRRRRR....................."
DATA "............................RR......................................................................"
...
DATA "............=..=.....................============..................................................."
DATA "..........==#==#=............========############=.............================.......=......==....."
...
```

`.` est vide, `=` de l'herbe (le dessus du sol), `#` de la terre et `R` de la roche, le plafond. Le jeu ne lit pas ces chaînes pendant la partie : il les transforme une fois pour toutes en une grille de codes de tuiles, `tiles(row, col)`. Le code d'une tuile est le numéro de son sprite, `RGRASS`, `RDIRT` ou `RROCK`, et 0 pour le vide ; dessiner une tuile revient donc à `SPRITE tiles(row, col)`, et demander si une tuile est solide revient à demander si son code n'est pas 0 :

```basic
' le point du monde (x, y) est-il dans une tuile non vide ? Hors de la carte, rien n'est solide. FIX
' tronque comme le (int) du C ; \ seul arrondirait d'abord x
FUNCTION Solid (x AS SINGLE, y AS SINGLE)
    col = FIX(x) \ TILE
    row = FIX(y) \ TILE
    IF col >= 0 AND col < MAPCOLS AND row >= 0 AND row < MAPROWS THEN Solid = tiles(row, col) <> 0
END FUNCTION
```

Le même passage calcule aussi le haut du sol dans chaque colonne, `groundTop(col)`, dont les chars ont besoin à chaque trame. La façon dont les chaînes deviennent la grille est décrite dans [Charger un niveau](#charger-un-niveau).

### La parallaxe

Le fond se compose de deux images aussi larges que l'écran : les étoiles, lointaines, et les montagnes, plus proches. Chacune glisse vers la gauche d'une fraction du déplacement de la caméra, les étoiles d'un dixième et les montagnes d'un peu plus d'un tiers, et c'est cette différence de vitesse qui les fait paraître lointaines :

```basic
CONST STARSFACTOR! = .1             ' du déplacement de la caméra : lointain
CONST MOUNTAINSFACTOR! = .35        ' plus proche

' une image du fond, décalée vers la gauche de sa part de la caméra. L'image fait 640 de large et se
' répète : quand le décalage dépasse 0, une seconde copie comble le vide à droite
SUB DrawLayer (n, top, factor AS SINGLE, cam AS SINGLE)
    offset = FIX(cam * factor) MOD LAYERW       ' 0 .. 639
    SPRITE n, (-offset, top)
    IF offset > 0 THEN SPRITE n, (LAYERW - offset, top)
END SUB
```

Chaque couche se répète tous les 640 pixels. Décalée vers la gauche de `offset`, l'image laisse à droite un vide de `offset` pixels, que comble une seconde copie. Deux dessins par couche, quelle que soit la caméra.

### Ne dessiner que ce qui est à l'écran

La carte compte 900 tuiles ; l'écran en montre 16 colonnes, 17 quand la caméra est entre deux colonnes. `DrawGround` calcule de quelles colonnes il s'agit et ne dessine qu'elles, en sautant les tuiles vides :

```basic
SUB DrawGround
    camX = FIX(camera)
    first = camX \ TILE
    last = first + 640 \ TILE                   ' 16 colonnes plus loin : 17 couvrent l'écran à tout décalage
    IF last >= MAPCOLS THEN last = MAPCOLS - 1
    FOR row = 0 TO MAPROWS - 1
        y = row * TILE
        FOR col = first TO last
            t = tiles(row, col)
            IF t THEN SPRITE t, (col * TILE - camX, y)      ' le code de la tuile est son sprite
        NEXT
    NEXT
END SUB
```

La caméra est convertie en entier une seule fois, si bien que chaque tuile est dessinée sur un pixel entier et que les tuiles ne scintillent jamais les unes par rapport aux autres.

## Étape 2 : le vaisseau et ses tirs

[scroller2.bas](examples/scroller/scroller2.bas) ajoute le vaisseau, piloté à la croix directionnelle, et ses tirs, lancés tant que A est maintenu. Le sol et le plafond le renvoient à son point de départ.

![Le vaisseau à basse altitude au-dessus de l'herbe, tirant un flot de projectiles jaunes ; le flot s'incurve vers le haut là où le vaisseau est monté en tirant](images/ch12-step2.png)

### Un vaisseau qui suit la caméra

Le vaisseau a une position dans le monde comme tout le reste, mais le joueur le pense comme une position à l'écran. Ainsi, à chaque trame, il se déplace d'abord avec la caméra, puis selon la croix directionnelle, et il est ensuite maintenu dans l'écran :

```basic
SUB ShipUpdate
    dx = PAD(BLEFT) - PAD(BRIGHT)           ' PAD vaut -1 quand un bouton est enfoncé : gauche donne -1, droite 1
    dy = PAD(BUP) - PAD(BDOWN)
    ship.x = ship.x + scroll + dx * SHIPSPEED       ' il suit la caméra, et se déplace par-dessus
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
```

`dx` et `dy` sont des entiers, -1, 0 ou 1, et `ship.x` est en SINGLE, donc la somme se calcule en SINGLE. Un tir toutes les 7 trames tant que A est maintenu : le temps de recharge est un compteur, comme toutes les minuteries du jeu. `anim` parcourt en boucle les douze trames de la flamme, trois images de quatre trames chacune ; l'image est `RSHIP0 + ship.anim \ SHIPFRAMETICKS`.

### Des réserves d'enregistrements

Un tir apparaît, vole pendant une seconde et disparaît. Il peut y en avoir vingt à la fois, ou aucun. La façon dont un jeu gère ce genre de choses sur une petite machine est une **réserve** (*pool*) : un tableau d'enregistrements, assez grand pour le maximum possible, chacun avec un indicateur `alive`. Tirer cherche un emplacement libre ; un tir qui sort de l'écran libère le sien :

```basic
' un des tirs du joueur : il file vers la droite
TYPE ShotT
    alive AS INTEGER                ' un emplacement à 0 est libre
    x AS SINGLE
    y AS SINGLE
END TYPE

DIM SHARED shots(MAXSHOTS - 1) AS ShotT

' lance un des tirs du joueur depuis (x, y) ; si tous les emplacements sont occupés, ne fait rien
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

' déplace chaque tir ; un tir sorti de l'écran par la droite, ou entré dans le sol, disparaît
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
```

Pourquoi ne pas les créer et les détruire ? Parce qu'il n'y a rien à y gagner et beaucoup à y perdre. La mémoire d'une réserve est là dès le départ, donc rien ne peut venir à manquer au milieu d'un niveau ; rien n'est jamais libéré, donc rien ne se fragmente jamais ; et une réserve pleine a un sens simple et visible : le 25e tir n'est pas tiré. V32BASIC n'a pas de ramasse-miettes pour faire le ménage derrière les objets à courte durée de vie ([chapitre 5](05-basic-on-vircon32.fr.md#des-chaînes-sans-ramasse-miettes)), et avec des réserves, le jeu n'en a jamais besoin. Chaque type d'objet de Starfall est une réserve : 24 tirs, 12 drones, 6 chars, 12 tirs ennemis, 12 explosions.

On accède aux champs d'un enregistrement avec un point, `shots(i).x`, et un tableau entier d'enregistrements se déclare avec `AS` ([chapitre 5](05-basic-on-vircon32.fr.md#enregistrements)). Chaque type a son propre `TYPE`, si bien qu'un char a un `reload` et un drone un `phase`, et aucun ne porte celui de l'autre.

### Toucher le sol

Pour le sol, le vaisseau n'est pas une boîte : c'est une fléchette. Cinq points de son contour sont testés : le nez, les deux coins arrière, et le milieu de son dessus et de son dessous :

```basic
FUNCTION ShipInTerrain
    x! = ship.x
    y! = ship.y
    ShipInTerrain = Solid(x! + 18, y!) OR Solid(x! - 18, y! - 8) OR Solid(x! - 18, y! + 8) OR Solid(x!, y! + 11) OR Solid(x!, y! - 11)
END FUNCTION
```

À l'étape 2, une collision se contente de remettre le vaisseau au départ, protégé pendant deux secondes et clignotant : `DrawShip` saute un groupe de quatre trames sur deux tant que `protection` décompte.

## Étape 3 : les vagues, les ennemis et les règles

[scroller3.bas](examples/scroller/scroller3.bas) est le jeu sur un niveau, sans son ni écrans : des vagues d'ennemis, des explosions, des dégâts, trois vies, un score et l'affichage tête haute (HUD). Un niveau perdu ou terminé recommence.

![Le vaisseau tirant un flot de projectiles, une explosion à la place d'un drone, deux chars au sol, le score 002100 et une icône de vie](images/ch12-step3.png)

### Les niveaux en DATA

Un niveau, c'est son nom, sa vitesse de défilement et une table de **vagues** : à quel x une vague apparaît, s'il s'agit de drones ou de chars, combien, à quelle hauteur (pour les drones seulement : un char est posé au sol) et à quel espacement. Tout est en `DATA`, une vague par groupe de cinq nombres, terminé par -1 :

```basic
' chaque niveau : son nom et sa vitesse de défilement, puis ses vagues sous la forme x, type, nombre,
' y, espacement (le y d'un char n'est pas utilisé : il est posé au sol), puis -1
Level1:
DATA "SECTOR 1", 1.5
DATA 700, 0, 4, 150, 50,    1000, 0, 3, 120, 60,    1150, 1, 1, 0, 0
DATA 1400, 0, 5, 180, 45,   1700, 1, 1, 0, 0,       1800, 0, 4, 130, 55
...
DATA 3400, 1, 2, 0, 160
DATA -1
```

Ce sont les nombres de `starfall.md`, écrits une seule fois. Rendre le jeu plus difficile revient à modifier cette table ; rien dans le code ne sait combien il y a de vagues.

La table est triée par x, si bien que pour lancer les vagues il suffit de surveiller la suivante. Une vague est lancée quand le bord droit de l'écran arrive à moins de 60 pixels d'elle, de sorte que ses ennemis arrivent depuis l'extérieur de l'écran :

```basic
' lance toutes les vagues dont c'est le moment : la table est triée, il suffit d'interroger la suivante
SUB WavesUpdate
    DO WHILE waveX(nextWave) >= 0
        IF camera + 640 + WAVELEAD < waveX(nextWave) THEN EXIT DO
        Launch nextWave
        nextWave = nextWave + 1
    LOOP
END SUB
```

### Charger un niveau

`LoadLevel` lit la table d'un niveau et sa carte. `RESTORE` suivi d'une étiquette place le pointeur de `DATA` sur cette étiquette, si bien que l'ordre dans lequel les niveaux et les cartes ont été écrits n'a pas d'importance :

```basic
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
        groundTop(col) = MAPROWS * TILE         ' pas d'herbe : le bas du monde
        FOR row = MAPROWS - 1 TO 0 STEP -1      ' la première herbe en partant du haut est la dernière trouvée
            IF tiles(row, col) = RGRASS THEN groundTop(col) = row * TILE
        NEXT
    NEXT
END SUB
```

`ASC(line$, col + 1)` lit le code d'un caractère de la ligne. La façon habituelle, `ASC(MID$(line$, col + 1, 1))`, crée une nouvelle chaîne d'un caractère pour chaque tuile puis la lit ; 900 tuiles de ce régime coûtent environ 395 000 cycles, plus qu'une trame entière (250 000), et le jeu aurait un à-coup d'une trame au début d'un niveau. `ASC` avec une position lit le caractère sur place, et le chargement tient dans la trame ([Ce que ça coûte](#ce-que-ça-coûte)). Les codes sont écrits sous forme de nombres parce que `SELECT CASE` compare les entiers plus vite que tout ; le commentaire indique de quel caractère il s'agit.

`groundTop` est calculé de bas en haut, si bien que la valeur restante est l'herbe la plus haute de la colonne.

### Des drones sur une sinusoïde

Un drone vole vers la gauche à 1,2 pixel par trame, et monte et descend selon une sinusoïde autour de la hauteur à laquelle il a été lancé :

```basic
SUB DronesUpdate
    FOR i = 0 TO MAXDRONES - 1
        IF drones(i).alive THEN
            IF drones(i).flash > 0 THEN drones(i).flash = drones(i).flash - 1
            drones(i).phase = drones(i).phase + DRONEPHASESTEP     ' avant d'être utilisée
            drones(i).x = drones(i).x - DRONESPEED
            drones(i).y = drones(i).baseY + DRONEAMPLITUDE * SIN(drones(i).phase)
            drones(i).anim = (drones(i).anim + 1) MOD (DRONEFRAMES * DRONEFRAMETICKS)
            IF drones(i).x < camera - 40 THEN drones(i).alive = 0
        END IF
    NEXT
END SUB
```

La phase part du x du drone (`x * DRONEPHASESKEW` dans `DroneSpawn`), si bien que les drones d'une vague, lancés à 50 pixels d'écart, sont déphasés les uns par rapport aux autres et que la vague ressemble à un serpent plutôt qu'à une rangée au pas.

### Des chars au sol

Un char roule lentement vers la gauche, et à chaque trame sa hauteur est fixée d'après le sol qui se trouve sous lui, si bien qu'il monte et descend avec la carte :

```basic
            tanks(i).x = tanks(i).x - TANKSPEED
            tanks(i).y = GroundAt(tanks(i).x) - TANKHALFH  ' au sol, à chaque trame
```

C'est à cela que sert `groundTop` : une seule lecture de tableau par char et par trame, au lieu d'une recherche le long de la colonne.

### Viser un tir

Un char tire sur le vaisseau quand il a rechargé, qu'il est à l'écran et que le vaisseau est au moins 100 pixels devant lui. Le tir file tout droit vers l'endroit où se trouvait le vaisseau, à 2,5 pixels par trame quelle que soit la distance. La direction est la différence entre les deux positions ; la diviser par sa longueur lui donne une longueur de 1 pixel, et la multiplier par la vitesse en fait la vélocité :

```basic
' lance un tir ennemi depuis (x, y) dans la direction (dx, dy), qui n'a pas besoin d'être de longueur 1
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
```

### Des boîtes qui se chevauchent

Toutes les collisions du jeu, sauf celle avec le sol, opposent deux boîtes placées par leur centre, comme dans Pong : elles se chevauchent quand les centres sont plus proches que la somme des deux demi-tailles, horizontalement et verticalement.

```basic
' deux boîtes de collision se chevauchent-elles ? Deux centres, et les sommes des deux demi-tailles
FUNCTION Overlap (ax AS SINGLE, ay AS SINGLE, bx AS SINGLE, by AS SINGLE, halfW, halfH)
    Overlap = ABS(ax - bx) < halfW AND ABS(ay - by) < halfH
END FUNCTION
```

Un tir est testé contre chaque drone et chaque char vivants ; le premier qu'il chevauche subit un point de dégâts et le tir est consommé :

```basic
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
    ...
END SUB
```

Les deux `IF` sont imbriqués exprès. `Overlap` lit la position du drone, et lire celle d'un emplacement libre ne sert à rien ; le `IF` extérieur évite l'appel pour chaque emplacement libre, c'est-à-dire la plupart.

### Dégâts, vies et fin de niveau

Un drone encaisse deux coups et un char cinq. Un coup fait virer l'ennemi au rouge pendant quatre trames ; le dernier libère son emplacement, déclenche une explosion et rapporte ses points :

```basic
SUB DroneHit (i, damage)
    drones(i).hp = drones(i).hp - damage
    drones(i).flash = HITFLASH
    IF drones(i).hp <= 0 THEN
        drones(i).alive = 0
        Explode drones(i).x, drones(i).y
        score = score + DRONESCORE
    END IF
END SUB
```

Le vaisseau qui percute un ennemi lui inflige cinq points de dégâts, ce qui détruit l'un comme l'autre type, et cela coûte une vie au vaisseau. Un vaisseau touché explose et repart protégé, sauf s'il s'agissait de sa dernière vie :

```basic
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
        ShipSpawn                           ' retour à la position de départ, protégé un moment
    END IF
END SUB
```

Un niveau est **terminé** quand la caméra atteint le bout du monde, et **perdu** avec la dernière vie. Dans les deux cas, il continue quelques secondes, 3 après une réussite et 2,5 après un échec, le temps que les explosions s'achèvent, et c'est seulement ensuite que le jeu passe à la suite. `levelPhase` indique lequel des deux, et `endTimer` compte les secondes.

### L'ordre d'une trame

Les règles de `starfall.md` fixent l'ordre dans lequel les choses se produisent au cours d'une trame, car c'est l'ordre qui tranche les cas limites : un tir qui atteint un drone à la même trame que celle où le drone quitte l'écran le touche-t-il ? Toutes les versions procèdent dans cet ordre :

```basic
' une trame du niveau, dans l'ordre des règles : minuterie, caméra, vagues, objets mobiles, collisions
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
```

et dessinent de l'arrière vers l'avant : le fond, le sol, les chars, les drones, les tirs, les tirs ennemis, les explosions, le vaisseau et le HUD.

## Étape 4 : le jeu complet

[scroller.bas](examples/scroller/scroller.bas), environ 880 lignes, ajoute le son, les écrans titre et de fin, la pause et le second niveau.

![Le niveau 1 en cours de partie : un drone qui explose, un drone et un char, de la roche qui pend du plafond, le score 000600 et deux vies](images/ch12-play.png)

### Musique et effets

La musique tourne en boucle sur le canal 15, un canal rien qu'à elle, pour que les effets ne la coupent jamais ; les effets prennent n'importe quel canal libre, et ne s'entendent tout simplement pas quand tous les autres sont occupés ([chapitre 9](09-sound.fr.md#les-effets-sur-nimporte-quel-canal-libre)) :

```basic
CONST MUSICCHANNEL = 15             ' la musique a son propre canal ; les effets prennent n'importe quel canal libre

' un effet sur le premier canal libre, à son volume ; si tous les canaux sont occupés, il ne s'entend pas
SUB Effect (fx)
    SELECT CASE fx
    CASE FXSHOOT
        PLAYSOUND SNDSHOOT, , .35
    CASE FXBOOM
        PLAYSOUND SNDBOOM, , .6
    ...
    END SELECT
END SUB
```

La musique repart de sa première note au début de chaque niveau, en boucle :

```basic
    PLAYSOUND SNDTHEME, MUSICCHANNEL, MUSICVOLUME, 1, 1
```

### Écrans et pause

Trois écrans, `STTITLE`, `STPLAY` et `STEND`, avec un `ChangeState` comme dans les autres jeux. La pause n'est pas un écran à part entière, mais un indicateur de l'écran de jeu : START fige le monde et met la musique en pause, et un nouvel appui sur START reprend les deux :

```basic
SUB UpdatePlay
    IF PADPRESSED(BSTART) THEN
        paused = NOT paused
        IF paused THEN PAUSESOUND MUSICCHANNEL ELSE RESUMESOUND MUSICCHANNEL
    END IF
    IF paused THEN EXIT SUB

    WorldUpdate
    IF levelPhase = PHCLEARED AND endTimer <= 0 THEN
        IF level < LEVELCOUNT THEN
            LevelBegin level + 1, score, lives      ' le niveau suivant, avec le score et les vies acquis
        ELSE
            won = -1
            ChangeState STEND
        END IF
    ELSEIF levelPhase = PHLOST AND endTimer <= 0 THEN
        won = 0
        ChangeState STEND
    END IF
END SUB
```

Une trame en pause dessine le monde exactement comme la trame précédente, donc rien ne bouge : dans l'exécution [ci-dessous](#le-comparer-à-la-version-c), les trames 702 à 759 sont la même image, au pixel près. `PAUSESOUND` garde la position de la musique, là où `STOPSOUND` la perdrait ([chapitre 9](09-sound.fr.md#pause-reprise-arrêt)).

![Le jeu figé par la pause à la trame 705 : le vaisseau avec une rangée de tirs devant lui, un tir ennemi en l'air et un char au sol, le tout immobile, le score 000900 et trois vies](images/ch12-paused.png)

### Deux niveaux

Le niveau 2 reprend les mêmes graphismes avec une autre carte, un défilement plus rapide et des vagues plus chargées. `LevelBegin` charge un niveau, vide toutes les réserves, et reprend le score et les vies que le joueur apporte du niveau précédent :

```basic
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
    ...
    ShipSpawn
    PLAYSOUND SNDTHEME, MUSICCHANNEL, MUSICVOLUME, 1, 1
END SUB
```

![SECTOR 2 : un sol plus bas et plus accidenté fait de courtes colonnes d'herbe, trois tirs en l'air, le score 002600 et une seule vie restante](images/ch12-sector2.png)

## Le comparer à la version C

Starfall n'utilise aucun nombre aléatoire, donc deux versions qui reçoivent les mêmes boutons aux mêmes trames doivent dessiner les mêmes images. La cartouche V32BASIC et la cartouche C de [la série C](../v32cc/12-tutorial-scroller.fr.md) ont été exécutées sur v32sim avec la même entrée scriptée : START sur l'écran titre à la trame 100, A maintenu de la trame 110 jusqu'à la fin, et une pause de la trame 700 à la trame 760 :

```sh
$ v32sim -r -q --fast --max-frames=6000 \
      --input='START@100-102,A@110-6000,START@700-701,START@760-761' \
      --screenshot-at=100-5900/50,705,740 --screenshot-file=bas-%d.png bin/scroller.v32
```

et de même pour la cartouche C. Les 119 paires de captures d'écran, de l'écran titre jusqu'à l'écran de fin de partie (avec 4300 points), en passant par le niveau 1, la pause et le niveau 2 (atteint à la trame 2583 avec 2600 points), sont identiques au pixel près. Toutes les règles sont ainsi vérifiées : chaque vague à sa trame, chaque coup, la hauteur de chaque char, chaque score.

## Ce que ça coûte

D'après les statistiques par trame de la même exécution de 6 000 trames :

| | V32BASIC | V32BASIC, `--no-bounds-check` | C (v32cc) |
|---|---|---|---|
| CPU par trame en jeu, moyenne | 24,5 % | 15,7 % | 7,3 % |
| 95 % des trames de jeu sous | 31,4 % | 20,6 % | 8,9 % |
| la trame qui charge le niveau 1 | 74 % | 40 % | moins de 11 % |
| la trame qui charge le niveau 2 | 81 % | 44 % | moins de 11 % |

Le jeu ne perd jamais de trame. Une trame de jeu représente environ un quart du CPU, contre un peu plus de 7 % pour la version C du même jeu, ce qui laisse une large marge dans les deux cas. Les trames lourdes sont les deux qui chargent un niveau : 900 caractères transformés en tuiles, puis les 900 tuiles parcourues pour trouver le sol.

L'écart avec le C tient surtout aux tableaux. V32BASIC vérifie chaque indice, comme QBasic, pour que `a(i)` avec un mauvais `i` s'arrête sur `Subscript out of range` au lieu d'écraser autre chose ; dans Starfall, presque chaque ligne lit un enregistrement dans une réserve. `--no-bounds-check` supprime ces vérifications, et avec elles un tiers du coût en jeu et la moitié de celui du chargement. Développez avec les vérifications, et ne les retirez que pour un jeu qui a été joué jusqu'au bout, puisqu'un mauvais indice passe alors inaperçu ([chapitre 6](06-game-loop-and-timing.fr.md#rendre-une-trame-moins-coûteuse)).

## Compilez et lancez

```sh
$ cd examples/scroller
$ python3 make_assets.py                                     # assets/ : déjà présents
$ V32BASIC scroller.bas -o obj/scroller.vbin --rom-xml=obj/scroller.xml && ./Make.sh
$ Vircon32 bin/scroller.v32
```

La croix directionnelle pilote, A tire, START met en pause.

## Idées pour aller plus loin

- **Un troisième niveau.** Dessinez une carte dans `make_assets.py` (ou écrivez `terrain3.bi` à la main), ajoutez une table `Level3:`, et augmentez `LEVELCOUNT`. Seuls les deux `IF` de `LoadLevel` ont besoin d'un troisième cas.
- **Des bonus.** Une nouvelle réserve d'enregistrements qui dérivent vers la gauche ; en toucher un raccourcit `SHIPCOOLDOWN` pendant un moment.
- **Un boss.** Un enregistrement à lui avec beaucoup de points de vie, lancé par un nouveau type de vague à la fin du niveau 2.
- **Les meilleurs scores sur la carte,** comme au [chapitre 11](11-tutorial-snake.fr.md#la-carte-mémoire).
- **Stocker les cartes sous forme de codes de tuiles.** `make_assets.py` pourrait écrire les cartes avec des nombres au lieu de caractères ; `LoadLevel` ferait alors un `READ` de chaque code directement dans `tiles()`. Mesurez la trame de chargement avant et après.

---

← [11. Tutoriel : Snake](11-tutorial-snake.fr.md) · [Index](README.fr.md) · [13. Données, inclusions et sauvegardes](13-data-includes-and-saves.fr.md) →
