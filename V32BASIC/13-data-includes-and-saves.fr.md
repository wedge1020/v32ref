[English](13-data-includes-and-saves.md) | [Español](13-data-includes-and-saves.es.md) | **Français**

# 13. Données, inclusions et sauvegardes

Un jeu, c'est surtout des données : des cartes, des niveaux, des vagues, des noms, des tables de nombres. Ce chapitre porte sur les trois endroits où ces données vivent dans un programme V32BASIC. `DATA` les garde à l'intérieur du programme, où le code peut les lire dans l'ordre. `'$INCLUDE` les garde dans un fichier à part, qu'un script peut écrire ou qu'une personne peut modifier sans toucher au code. Et la carte mémoire conserve ce que le joueur a produit, les meilleurs scores et les meilleurs temps, d'une exécution de la cartouche à la suivante.

Les cartes dessinées dans un éditeur de cartes n'ont besoin d'aucun `DATA` : voir [Les cartes de tuiles de Tiled](#les-cartes-de-tuiles-de-tiled).

L'exemple est un petit jeu de labyrinthe, [ch13-data/data.bas](examples/ch13-data/data.bas). Ses deux labyrinthes sont des `DATA` dans un fichier d'inclusion, et le meilleur temps de chacun est conservé sur la carte mémoire.

![FIRST STEPS, un labyrinthe de couloirs sombres entre des murs bleus, un carré vert au départ et un jaune à la sortie, TIME 0.3, BEST 3.8, et BEST TIMES LOADED FROM THE CARD en bas](images/ch13-mazes.png)

## Sommaire

- [DATA et READ](#data-et-read)
  - [Ce qu'est un élément](#ce-quest-un-élément)
  - [RESTORE et les étiquettes](#restore-et-les-étiquettes)
  - [Lire vite une table de chaînes](#lire-vite-une-table-de-chaînes)
  - [Où sont stockées les DATA](#où-sont-stockées-les-data)
- [Fichiers d'inclusion](#fichiers-dinclusion)
  - [Fichiers d'inclusion générés](#fichiers-dinclusion-générés)
- [Les cartes de tuiles de Tiled](#les-cartes-de-tuiles-de-tiled)
- [Le jeu de labyrinthe](#le-jeu-de-labyrinthe)
- [Sauvegardes sur la carte mémoire](#sauvegardes-sur-la-carte-mémoire)
  - [SAVEDATA et LOADDATA](#savedata-et-loaddata)
  - [À qui appartient la carte](#à-qui-appartient-la-carte)
  - [Concevoir le contenu d'un fichier](#concevoir-le-contenu-dun-fichier)
  - [Erreurs](#erreurs)
- [Tester les sauvegardes sans humain](#tester-les-sauvegardes-sans-humain)
- [Idées](#idées)

## DATA et READ

Les lignes `DATA` sont une liste d'éléments écrits dans le programme. `READ` prend le suivant, puis celui d'après au `READ` suivant, où que se trouvent les lignes `DATA` :

```basic
READ who$, score
PRINT who$; score
DATA "ADA", 900
```

Toutes les lignes `DATA` d'un programme, fichiers d'inclusion compris, forment une seule liste dans l'ordre où elles sont écrites, comme si elles étaient sur une seule longue ligne. Une ligne `DATA` à l'intérieur d'un `SUB` appartient tout autant à cette liste ; elle n'est pas exécutée, et son emplacement ne change rien d'autre que sa place dans la liste. Lire au-delà du dernier élément arrête le programme avec `Out of DATA`.

### Ce qu'est un élément

Les éléments sont séparés par des virgules. Un élément peut être :

| Élément | Lu dans une chaîne, donne | Lu dans un nombre, donne |
|---|---|---|
| `12.5`, `-4`, `3E2` | son texte, `"12.5"` | le nombre |
| `&HFF`, `&O17` | son texte | 255, 15 |
| `HELLO WORLD` (sans guillemets) | `"HELLO WORLD"`, sans les espaces qui l'entourent | `Syntax error` |
| `"A, B"` (avec guillemets) | `"A, B"` : les guillemets lui permettent de contenir des virgules et des espaces aux extrémités | `Syntax error` |
| rien, comme dans `1, , 3` | `""` | 0 |

C'est le comportement de QBasic, `Syntax error` compris : un mot là où l'on lit un nombre signifie presque toujours une ligne `DATA` décalée par rapport à ses `READ`, et s'arrêter là est plus charitable que de lire un zéro et de continuer. Le `tests/data_read.bas` du paquet V32BASIC essaie chaque ligne du tableau.

### RESTORE et les étiquettes

`RESTORE` seul revient au premier élément du programme. `RESTORE label` va au premier élément situé après l'étiquette, si bien qu'un programme peut garder plusieurs tables et lire n'importe laquelle, aussi souvent qu'il le veut, dans n'importe quel ordre :

```basic
Maze1:
DATA "FIRST STEPS"
DATA "################"
...
Maze2:
DATA "THE LONG WAY"
...

SUB LoadMaze (n)
    IF n = 0 THEN RESTORE Maze1 ELSE RESTORE Maze2
    READ mazeName$
    ...
END SUB
```

L'étiquette est une étiquette ordinaire, `name:` en début de ligne, ou un numéro de ligne. Elle n'a pas besoin de se trouver juste avant une ligne `DATA` : `RESTORE` va au premier élément écrit après elle. Une étiquette d'un fichier d'inclusion peut être utilisée n'importe où dans le programme.

Lisez une table via une étiquette chaque fois qu'elle est lue plus d'une fois. Snake lit ses cinq joueurs inventés chaque fois qu'un tableau est réinitialisé, et le scroller lit ses tables de niveau au début de chaque niveau ([chapitre 11](11-tutorial-snake.fr.md#le-tableau-des-meilleurs-scores), [chapitre 12](12-tutorial-scroller.fr.md#charger-un-niveau)) : avec un `RESTORE` devant chaque lecture, peu importe ce qui a été lu avant.

La table d'un niveau est souvent une liste dont le code ne devrait pas avoir à connaître la longueur. Terminez-la par un élément qui ne peut pas être réel, et lisez jusqu'à ce qu'il arrive :

```basic
Level1:
DATA "SECTOR 1", 1.5
DATA 700, 0, 4, 150, 50,    1000, 0, 3, 120, 60,    1150, 1, 1, 0, 0
...
DATA -1

    READ levelName$, scroll
    i = 0
    DO
        READ waveX(i)
        IF waveX(i) < 0 THEN EXIT DO
        READ waveKind(i), waveCount(i), waveY(i), waveGap(i)
        i = i + 1
    LOOP
```

### Lire vite une table de chaînes

Une carte écrite sous forme de chaînes, une par ligne et un caractère par case, est facile à dessiner à l'œil et à modifier. La transformer en nombres demande une boucle sur chaque caractère, et la façon habituelle d'examiner un caractère, `MID$(row$, c + 1, 1)`, construit à chaque fois une nouvelle chaîne d'un caractère. Sur un écran de 640 x 360 en tuiles de 40 pixels, cela fait 144 chaînes, ce qui n'est rien ; sur la carte de 900 tuiles du scroller, cela représente plus d'une trame de travail.

`ASC(s$, n)` est le code du `n`-ième caractère de `s$`, lu sur place, sans rien construire :

```basic
    FOR r = 0 TO ROWS - 1
        READ row$
        FOR c = 0 TO COLS - 1
            ch = ASC(row$, c + 1)               ' le code du caractère, sans créer de chaîne
            wall(r, c) = ch = 35                ' "#" : -1 pour un mur, 0 pour le reste
            IF ch = 83 THEN px = c: py = r      ' "S"
            IF ch = 69 THEN ex = c: ey = r      ' "E"
        NEXT
    NEXT
```

Les codes sont écrits sous forme de nombres, avec le caractère en commentaire, car comparer deux entiers est le test le moins cher qui soit. `wall(r, c) = ch = 35` stocke la comparaison elle-même : -1 quand elle est vraie, 0 sinon ([chapitre 5](05-basic-on-vircon32.fr.md#vrai-faux-et-les-opérateurs-logiques)).

### Où sont stockées les DATA

V32BASIC transforme toute la liste en une seule table constante dans le C qu'il écrit, chaque élément avec son texte, sa valeur numérique et l'indication s'il s'agit d'un nombre ou non :

```c
static const bas_datum bas_data_table[] = {
    {11, "FIRST STEPS", 0, 0},
    {16, "################", 0, 0},
    {16, "#S.....#.......#", 0, 0},
    ...
```

La table est construite au moment où le programme est traduit et va dans la cartouche avec le code. `READ` fait avancer une position le long de la table et `RESTORE` fixe cette position ; une étiquette n'est qu'un indice dans la table. Ainsi, `DATA` ne coûte rien au démarrage, un `READ` d'un nombre prend quelques instructions, et un `READ` dans une chaîne copie ses caractères, comme toute affectation de chaîne. Un programme peut contenir autant de `DATA` que la cartouche peut en contenir.

Les `DATA` ne peuvent pas changer pendant l'exécution du programme. Ce qui change va dans des tableaux, remplis une fois à partir de `DATA`, comme le sont les labyrinthes et les tuiles du scroller.

## Fichiers d'inclusion

`'$INCLUDE: 'file'` lit un autre fichier source à la place du commentaire, comme si ses lignes étaient écrites là :

```basic
'$INCLUDE: 'mazes.bi'
```

- C'est une métacommande, un commentaire que V32BASIC lit, donc elle fonctionne aussi après `REM` : `REM $INCLUDE: 'mazes.bi'`.
- Le chemin est relatif au fichier qui le nomme, si bien qu'un fichier d'inclusion peut inclure ses voisins par leur propre nom, où que se trouve le programme qui l'utilise.
- Un fichier d'inclusion peut contenir tout ce qu'un programme peut contenir : des `DATA` et des étiquettes, des `CONST`, des `TYPE`, des `DIM SHARED`, des `SUB` et des `FUNCTION`, et même du code qui s'exécute. `.bi`, pour *BASIC include*, est l'extension d'usage sous QBasic.
- Les fichiers peuvent inclure des fichiers, sur 16 niveaux. Un fichier qui s'inclut lui-même, directement ou par l'intermédiaire d'autres, est une erreur, tout comme un fichier qui ne peut pas être ouvert.
- Une erreur dans un fichier d'inclusion est signalée avec le nom et la ligne de ce fichier : `inc/bad.bi:2: error: ...`.

L'emplacement d'une inclusion compte d'une seule manière : ce qu'elle contient se trouve dans le programme à cet endroit. Les constantes et les `TYPE` doivent être définis avant d'être utilisés, donc leurs inclusions vont près du début ; les `DATA` et les procédures peuvent aller n'importe où, et le jeu de labyrinthe place ses labyrinthes à la fin, à l'écart.

Un `TEXTURE("file")` ou un `SOUNDFILE("file")` dans un fichier d'inclusion désigne son fichier par rapport au programme principal, et non à l'inclusion, car ces fichiers sont recherchés au moment où la cartouche est assemblée, depuis le dossier du programme principal.

### Fichiers d'inclusion générés

Les meilleurs fichiers d'inclusion sont ceux que personne n'écrit à la main. Le `make_assets.py` du scroller dessine la planche de sprites, et puisqu'il sait où se trouve chaque image, il écrit aussi `layout.bi` : un `CONST` pour chaque image et un `SPRITEDEF` avec son rectangle et son point d'ancrage. Il écrit aussi la carte de chaque niveau dans un `.bi` de lignes `DATA` ([chapitre 12](12-tutorial-scroller.fr.md#les-ressources)). Les nombres du programme ne peuvent alors pas contredire les images, et changer les graphismes revient à relancer le script.

N'importe quel outil capable d'écrire du texte peut le faire : un éditeur de niveaux qui enregistre des lignes `DATA`, un script qui transforme l'export d'un éditeur de tuiles en `.bi`, une feuille de calcul enregistrée en texte. Mettez en tête un commentaire qui indique que le fichier est généré, et par quoi, pour que personne ne le modifie à la main et ne perde ses changements à la prochaine génération.

## Les cartes de tuiles de Tiled

Un niveau dessiné dans un éditeur de cartes n'a pas à devenir d'abord des `DATA`. `TILEMAP` lit un calque d'une carte enregistrée par [Tiled](https://www.mapeditor.org) (il faut V32BASIC et v32cc `20261224-dev` ou plus récent) :

```basic
TILEMAP level, "maps/level.tmx"             ' the map's first tile layer
TILEMAP walls, "maps/level.tmx", "walls"    ' the layer called "walls"
```

Un `.tmx` peut se dessiner dans Tiled ou dans l'éditeur de cartes de tuiles de l'[IDE v32emu](../v32emu-ide.fr.md). Sans nom de calque, c'est le premier calque de tuiles. L'instruction donne au programme :

- `name(row, column)`, la tuile à cet endroit. Les lignes et les colonnes se comptent à partir de 0, la ligne du haut d'abord. C'est en lecture seule : la carte reste dans la ROM de la cartouche, et affecter une tuile est une erreur. Une carte qui change pendant la partie se copie dans un tableau à vous.
- Les constantes `name_WIDTH` et `name_HEIGHT` (la taille en tuiles) et `name_TILE_WIDTH` et `name_TILE_HEIGHT` (la taille d'une tuile en pixels). Elles servent dans `CONST` et comme bornes de tableaux : `DIM seen(level_HEIGHT - 1, level_WIDTH - 1)` suit donc la carte.

Les numéros sont ceux du `tiled2vircon` officiel : les tuiles se comptent à partir de 0, et **une case vide vaut aussi 0**. Laissez vide la première tuile de l'image du jeu de tuiles, pour que 0 n'ait qu'un sens. Une tuile retournée ou pivotée ne garde que son numéro, avec un avertissement. Les données d'un calque peuvent être en CSV, XML ou Base64 (brut, zlib ou gzip) ; les cartes infinies et Zstandard ne sont pas lus. Le chemin est relatif au dossier du programme, une ligne ou une colonne hors de la carte donne `Subscript out of range`, et un calque absent est une erreur qui énumère les calques présents :

```text
bad.bas:1: error: TILEMAP: "./assets/room.tmx" has no layer "nope"; it has "scenery", "walls"
```

**Un `.vmap` dans `TILEMAP`.** `TILEMAP` accepte aussi un `.vmap`, avec la largeur de la carte en tuiles après le fichier et, au choix, sa hauteur (demande V32BASIC et v32cc `20261229-dev` ou plus récents) : `TILEMAP walls, "maps/walls.vmap", 20, 11`. Le fichier ne contient que les numéros des tuiles : la largeur est donc obligatoire ; `walls_WIDTH` et `walls_HEIGHT` sont définies, mais pas les deux tailles d'une tuile. Donnez aussi la hauteur : elle est vérifiée, alors qu'une largeur fausse qui divise le nombre de tuiles passe inaperçue et déforme la carte. Si vous avez le `.tmx`, le nommer est plus simple. Un `tiled2vircon` publié (jusqu'à la v26.11.05) écrit un `.vmap` défectueux quand le Tile Layer Format de la carte est Base64 : mettez-le en CSV, ou convertissez avec MEDIAtoVIRCON.

[room.bas](examples/ch13-data/room.bas) lit deux calques de [assets/room.tmx](examples/ch13-data/assets/room.tmx), une salle de 20 x 11 : `scenery`, qui est seulement dessiné, et `walls`, qui arrête aussi le joueur. Comme le numéro d'une tuile est celui de son sprite, dessiner c'est `SPRITE t`. Les murs ferment la salle : le joueur n'interroge donc jamais une case hors de la carte.

![Une salle aux murs de briques, des buissons verts et un petit joueur jaune arrêté contre un mur qui pend du plafond](images/ch13-room.png)

```basic
' room.bas -- deux calques d'une carte Tiled : l'un seulement dessiné, l'autre dessiné et solide
'$TITLE: 'V32BASIC ROOM'
DEFINT A-Z

CONST SHEET = TEXTURE("assets/room.png")
CONST SPBUSH = 1, SPBRICK = 2, SPPLAYER = 3     ' le numéro d'une tuile est celui de son sprite
CONST SIZE = 24                                 ' le joueur fait 24 x 24 pixels
CONST BLEFT = 0, BRIGHT = 1, BUP = 2, BDOWN = 3

TILEMAP scenery, "assets/room.tmx"              ' le premier calque de tuiles de la carte
TILEMAP walls, "assets/room.tmx", "walls"       ' le calque nommé "walls"

SPRITEDEF SPBUSH, SHEET, (32, 0)-(63, 31)
SPRITEDEF SPBRICK, SHEET, (64, 0)-(95, 31)
SPRITEDEF SPPLAYER, SHEET, (96, 0)-(119, 23)

px = 64: py = 64
COLOR , RGB(100, 170, 255)
DO
    nx = px + 2 * (PAD(BLEFT) - PAD(BRIGHT))    ' PAD vaut -1 tant que le bouton est tenu
    ny = py + 2 * (PAD(BUP) - PAD(BDOWN))
    IF IsFree(nx, py) THEN px = nx              ' un axe à la fois
    IF IsFree(px, ny) THEN py = ny

    CLS
    FOR row = 0 TO scenery_HEIGHT - 1
        FOR column = 0 TO scenery_WIDTH - 1
            x = column * scenery_TILE_WIDTH
            y = row * scenery_TILE_HEIGHT
            t = scenery(row, column)
            IF t THEN SPRITE t, (x, y)          ' 0 est une case vide
            t = walls(row, column)
            IF t THEN SPRITE t, (x, y)
        NEXT
    NEXT
    SPRITE SPPLAYER, (px, py)
    VSYNC
LOOP

' le pixel (x, y) est-il dans un mur ?
FUNCTION WallAt (x, y)
    WallAt = walls(y \ walls_TILE_HEIGHT, x \ walls_TILE_WIDTH) <> 0
END FUNCTION

' le joueur peut-il avoir son coin supérieur gauche en (x, y) ?
FUNCTION IsFree (x, y)
    r = x + SIZE - 1
    b = y + SIZE - 1
    IsFree = NOT (WallAt(x, y) OR WallAt(r, y) OR WallAt(x, b) OR WallAt(r, b))
END FUNCTION
```

```sh
$ cd examples/ch13-data
$ V32BASIC room.bas -o obj/room.vbin --rom-xml=obj/room.xml && ./Make.sh        # bin/room.v32
```

## Le jeu de labyrinthe

[data.bas](examples/ch13-data/data.bas) parcourt deux labyrinthes, un pas par appui sur la croix directionnelle. Atteindre la sortie fait passer à l'autre labyrinthe, et un temps meilleur que le record est sauvegardé sur la carte.

Les labyrinthes sont dans [mazes.bi](examples/ch13-data/mazes.bi) : une étiquette, un nom et neuf lignes de seize caractères chacune :

```basic
' mazes.bi -- les labyrinthes de data.bas, qui les inclut par '$INCLUDE. Chaque labyrinthe est une
' étiquette, un nom, puis 9 lignes de 16 caractères : '#' mur, '.' sol, 'S' le départ, 'E' la sortie.
Maze1:
DATA "FIRST STEPS"
DATA "################"
DATA "#S.....#.......#"
DATA "#.####.#.#####.#"
...
```

Les déplacements utilisent `PADPRESSED`, qui ne vaut -1 qu'à la trame où un bouton est enfoncé, si bien qu'un appui égale un pas ([chapitre 8](08-input.fr.md)) :

```basic
DO
    clock = clock + 1
    nx = px + PADPRESSED(BLEFT) - PADPRESSED(BRIGHT)     ' -1 à la trame où un bouton est enfoncé
    ny = py + PADPRESSED(BUP) - PADPRESSED(BDOWN)
    IF NOT wall(ny, nx) THEN px = nx: py = ny
    IF px = ex AND py = ey THEN
        IF clock < best(maze) THEN best(maze) = clock: SaveBest
        maze = (maze + 1) MOD MAZES
        LoadMaze maze
    END IF
    ...
    VSYNC
LOOP
```

Chaque labyrinthe est fermé par des murs, donc `nx` et `ny` ne peuvent jamais sortir du tableau. Le temps est compté en trames, et affiché en secondes avec une décimale : `frames \ 6` dixièmes.

## Sauvegardes sur la carte mémoire

Une console Vircon32 a un emplacement pour une carte mémoire, et une carte appartient à un seul jeu. V32BASIC y conserve jusqu'à 16 petits fichiers pour le programme, chacun étant une liste de nombres et de chaînes portant un nom. Les fichiers texte écrits avec `OPEN`, `PRINT #` et `INPUT #` de QBasic vivent aussi sur la carte et comptent parmi les 16 (il faut V32BASIC `20261221-dev` ou plus récent). `CARDFILE$(n)` donne le nom du n-ième fichier de la carte et `CARDFREE` le nombre de mots encore libres.

### SAVEDATA et LOADDATA

`SAVEDATA` écrit un fichier ; `LOADDATA` le relit, dans le même ordre :

```basic
SAVEDATA "BEST1", best()                    ' un tableau entier
LOADDATA "BEST1", best()

SAVEDATA "OPTIONS", volume, difficulty, name$
LOADDATA "OPTIONS", volume, difficulty, name$
```

- Un élément est n'importe quelle expression pour `SAVEDATA`, et n'importe quelle variable, élément de tableau ou champ d'enregistrement pour `LOADDATA`. `name()` est un tableau entier, qui doit déjà être dimensionné par `DIM` à la taille sauvegardée. Une variable d'enregistrement est sauvegardée et chargée champ par champ.
- Sauvegarder à nouveau remplace le fichier. `KILL "BEST1"` le supprime, et `FILEEXISTS("BEST1")` demande s'il existe.
- Un nom de fichier compte de 1 à 23 caractères.
- `LOADDATA` vérifie tout le fichier avant de modifier quoi que ce soit : soit chaque variable reçoit sa valeur, soit, en cas d'erreur, aucune. Un nombre sauvegardé en INTEGER se charge dans un SINGLE et inversement ; une chaîne là où l'on lit un nombre donne `Type mismatch`. Un fichier peut contenir plus d'éléments que ceux qui sont lus, si bien qu'une version plus récente d'un jeu peut ajouter des éléments à la fin et qu'une version plus ancienne lit toujours sa partie.

Le jeu de labyrinthe conserve un tableau de meilleurs temps, une entrée par labyrinthe :

```basic
' les meilleurs temps de la carte, si elle en a ; CARDSTATE indique quel genre de carte est dans l'emplacement
SUB LoadBest
    FOR i = 0 TO MAZES - 1: best(i) = NOTIME: NEXT
    SELECT CASE CARDSTATE
    CASE 0
        cardNote$ = "NO MEMORY CARD: TIMES ARE NOT KEPT"
    CASE 1
        IF FILEEXISTS(BESTFILE$) THEN
            LOADDATA BESTFILE$, best()          ' un tableau entier, tel qu'il a été sauvegardé
            cardNote$ = "BEST TIMES LOADED FROM THE CARD"
        ELSE
            cardNote$ = "THE CARD HAS NO TIMES YET"
        END IF
    CASE 2
        cardNote$ = "NEW CARD: TIMES WILL BE KEPT"
    CASE 3
        cardNote$ = "ANOTHER GAME'S CARD: TIMES ARE NOT KEPT"
    END SELECT
END SUB

' écrit les temps, quand la carte est la nôtre ou vierge (une carte vierge devient la nôtre)
SUB SaveBest
    IF CARDSTATE = 1 OR CARDSTATE = 2 THEN
        SAVEDATA BESTFILE$, best()
        cardNote$ = "NEW BEST TIME SAVED ON THE CARD"
    END IF
END SUB
```

Sauvegardez quand quelque chose qui mérite d'être conservé s'est produit, un nouveau meilleur temps ou la fin d'une partie, et pas à chaque trame. Une sauvegarde est rapide, mais il n'y a rien à gagner à écrire les mêmes nombres soixante fois par seconde.

### À qui appartient la carte

`CARDSTATE` indique ce qu'il y a dans l'emplacement :

| `CARDSTATE` | L'emplacement contient | `SAVEDATA` | `LOADDATA` |
|---|---|---|---|
| 0 | aucune carte | `Device unavailable` | `Device unavailable` |
| 1 | la carte de ce programme | écrit | lit |
| 2 | une carte vierge | écrit, et la carte devient celle de ce programme | `File not found` : elle n'a aucun fichier |
| 3 | la carte d'un autre jeu | `Permission denied` | `File not found` : elle est lue comme vide |

Une carte est marquée comme appartenant à un jeu par son **identifiant de sauvegarde** (*save ID*), un nom écrit dessus lors de la première sauvegarde du jeu. L'identifiant de sauvegarde du programme est la métacommande `'$SAVEID` :

```basic
'$SAVEID: 'V32BASIC MAZES'
```

À défaut, c'est le `'$TITLE`, et à défaut de celui-ci, le nom de fichier du programme. Seuls les 20 premiers caractères comptent. Définissez un identifiant de sauvegarde dans chaque jeu qui sauvegarde, et gardez-le identique d'une version du jeu à l'autre : changez-le, et la carte de chaque joueur devient la carte d'un autre jeu, sur laquelle la nouvelle version n'écrira jamais.

V32BASIC n'écrit jamais sur la carte d'un autre jeu, même pour la remplacer : le joueur tient peut-être à ces sauvegardes. Un jeu qui en trouve une doit le signaler, comme le font le jeu de labyrinthe et Snake, et jouer sans sauvegarder.

### Concevoir le contenu d'un fichier

Quelques règles permettent aux sauvegardes de continuer à fonctionner à mesure qu'un jeu grandit :

- **Nommez un fichier d'après son contenu, et donnez-lui un nouveau nom quand celui-ci change.** Le jeu de labyrinthe sauvegarde ses temps dans `BEST1`. Si une version ultérieure stocke davantage par labyrinthe, un meilleur chemin en plus d'un meilleur temps, elle sauvegarde `BEST2` et ne lit `BEST1` que pour récupérer les anciens temps. Elle n'essaie jamais de lire un fichier dans une structure qu'elle n'attend pas.
- **Ajoutez à la fin.** Un nouvel élément à la fin d'un fichier ne gêne pas une version qui ne lit que les éléments précédents.
- **Vérifiez ce qui compte.** `LOADDATA` vérifie que le fichier est complet et que chaque élément est du type lu, mais pas ce que signifient les nombres : un score modifié sur la carte se charge comme n'importe quel autre. Snake sauvegarde une somme de contrôle de son tableau avec le tableau, et commence un nouveau tableau quand les deux ne concordent pas ([chapitre 11](11-tutorial-snake.fr.md#la-carte-mémoire)).
- **Vérifiez les nombres qui servent d'indices.** Un numéro de niveau chargé devient un indice. Avec les vérifications de bornes activées, une mauvaise valeur arrête le programme avec `Subscript out of range` dès sa première utilisation ; mieux vaut la vérifier après le chargement et revenir au niveau 1.

### Erreurs

Une instruction de carte qui ne peut pas faire ce qu'on lui demande arrête le programme avec le message de QBasic, comme toute erreur d'exécution ([chapitre 5](05-basic-on-vircon32.fr.md#erreurs-dexécution)) :

| Message | Cause |
|---|---|
| `Device unavailable` | aucune carte dans l'emplacement |
| `Permission denied` | `SAVEDATA` ou `KILL` sur la carte d'un autre jeu |
| `File not found` | `LOADDATA` ou `KILL` d'un fichier qui n'existe pas |
| `Disk full` | les 256K mots de la carte, ou ses 16 fichiers, sont épuisés |
| `Input past end of file` | `LOADDATA` demande plus d'éléments que le fichier n'en contient |
| `Type mismatch` | `LOADDATA` lit une chaîne dans un nombre, ou l'inverse |
| `Bad file name` | un nom vide ou de plus de 23 caractères |

Il n'y a pas de `ON ERROR` pour les intercepter. Demandez plutôt d'abord : `CARDSTATE` avant toute instruction de carte, `FILEEXISTS` avant `LOADDATA` et `KILL`, et le même nombre d'éléments dans un `LOADDATA` que dans le `SAVEDATA` qui a écrit le fichier. Le jeu de labyrinthe fait les trois, et l'absence de carte, une carte vierge ou la carte d'un autre jeu ne sont jamais des erreurs.

## Tester les sauvegardes sans humain

v32sim peut jouer au jeu de labyrinthe, carte comprise. `--blank-card` dans le `tests/mkcart.py` du paquet V32BASIC crée une carte vide, `-M` l'insère dans l'emplacement, et `--input` appuie sur les boutons aux trames indiquées. Un chemin à travers le premier labyrinthe, un appui toutes les 8 trames :

```sh
$ python3 .../V32BASIC/tests/mkcart.py --blank-card card.memc
$ v32sim -r -q --fast --max-frames=300 -M card.memc \
      --input='DOWN@20,DOWN@28,DOWN@36,DOWN@44,DOWN@52,DOWN@60,RIGHT@68,...,DOWN@228' \
      --screenshot-at=10,240 bin/data.v32
```

À la trame 10, le jeu affiche `NEW CARD: TIMES WILL BE KEPT` ; à la trame 240, il est dans le second labyrinthe, avec `NEW BEST TIME SAVED ON THE CARD`. v32sim réécrit la carte dans `card.memc` en s'arrêtant, si bien qu'une seconde exécution avec la même carte commence par `BEST TIMES LOADED FROM THE CARD` et le meilleur temps du premier labyrinthe, 3,8 secondes : l'image en haut du chapitre. Une exécution sans `-M` affiche la ligne « pas de carte », et les deux exécutions forment un test qu'on peut mettre dans un script.

## Idées

- **Un troisième labyrinthe.** Ajoutez `Maze3:` à `mazes.bi`, augmentez `MAZES`, et donnez à `LoadMaze` un troisième `RESTORE`. À partir de trois, un `SELECT CASE` se lit mieux que des `IF` imbriqués.
- **Des labyrinthes tirés d'un dessin.** Un petit script qui transforme un PNG noir et blanc en lignes `DATA`, un caractère par pixel, et écrit `mazes.bi`.
- **Le meilleur chemin.** Sauvegardez les mouvements de la meilleure partie sous forme de chaîne, et rejouez-la comme un fantôme. Donnez un nouveau nom au fichier, comme [plus haut](#concevoir-le-contenu-dun-fichier).
- **Des options sur la carte.** Le volume et un choix de couleurs, sauvegardés dans un fichier à part, pour que les temps et les options ne dépendent jamais les uns des autres.

---

← [12. Tutoriel : un scroller](12-tutorial-scroller.fr.md) · [Index](README.fr.md) · [14. Mémoire et assembleur](14-memory-and-assembly.fr.md) →
