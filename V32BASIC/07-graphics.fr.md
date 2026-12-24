[English](07-graphics.md) | [Español](07-graphics.es.md) | **Français**

# 7. Graphismes

La console dessine des images d'une seule manière : elle copie des rectangles pris dans des textures vers l'écran, en les mettant à l'échelle, en les faisant pivoter et en les teintant au passage. V32BASIC donne à cela une forme BASIC. Une **texture** est un PNG dans la cartouche, un **sprite** est un rectangle d'une texture avec un point par lequel le tenir, et `SPRITE` en dessine un n'importe où. Les formes de QBasic (`LINE`, `CIRCLE`, `PSET`) et le texte dans la police de la console (`DRAWTEXT`) complètent l'ensemble.

L'exemple est [examples/ch07-graphics/graphics.bas](examples/ch07-graphics/graphics.bas) : toutes les manières de dessiner sur un seul écran.

![Un cadre, un cadre plein translucide, une ligne, un cercle et une rangée de points à gauche ; des pommes normale, grande et large ; un visage normal, en miroir et tournant de deux façons ; six segments de corps teintés ; un grand visage qui s'estompe ; les mots DRAWTEXT, BIG et ANY COLOUR](images/ch07-graphics.png)

## Sommaire

- [L'écran](#lécran)
- [Textures](#textures)
- [Sprites](#sprites)
  - [Le point d'ancrage](#le-point-dancrage)
  - [Découper une planche avec une boucle](#découper-une-planche-avec-une-boucle)
- [Dessiner un sprite](#dessiner-un-sprite)
  - [Échelle et miroir](#échelle-et-miroir)
  - [Rotation](#rotation)
  - [Teinte et transparence](#teinte-et-transparence)
- [Couleurs](#couleurs)
- [Formes](#formes)
- [Texte](#texte)
- [Effacer l'écran et le fond](#effacer-lécran-et-le-fond)
- [Des images blanches, colorées par la teinte](#des-images-blanches-colorées-par-la-teinte)
- [Ce que coûte le dessin](#ce-que-coûte-le-dessin)

## L'écran

640 x 360 pixels, (0, 0) en haut à gauche, x vers la droite, y **vers le bas**. Tout ce qui est dessiné pendant une trame l'est dans l'ordre des instructions, ce qui vient après par-dessus ce qui vient avant, et l'écran texte passe au-dessus de tout au moment du `VSYNC`.

`SCREEN n` sélectionne les systèmes de coordonnées de QBasic pour les programmes écrits pour eux (`SCREEN 13` fait 320 x 200, agrandi 1,8 fois et centré). Les jeux gardent la valeur par défaut, `SCREEN 0`, où une coordonnée est un pixel.

## Textures

```basic
CONST SHEET = TEXTURE("assets/snake.png")   ' 128 x 64 : des formes blanches, et une pomme rouge
```

`TEXTURE("file.png")` place l'image dans la cartouche et vaut son numéro : 0 pour le premier fichier nommé, 1 pour le suivant. Une cartouche peut contenir 256 textures d'au plus 1024 x 1024 pixels. Le numéro est fixé au moment de la traduction du programme : c'est donc une `CONST`, et le fichier entre dans la compilation ([chapitre 4](04-the-build-pipeline.fr.md#fichiers-nommés-par-le-programme)).

Placez de nombreuses petites images dans une même texture, une **planche** (*sheet*), plutôt qu'une image par texture. Cela fait moins de fichiers, et le GPU dessine plus vite quand il ne change pas de texture.

## Sprites

```basic
SPRITEDEF SPHEAD, SHEET, (0, 0)-(19, 19), (10, 10)     ' le point d'ancrage au milieu : il pivote autour
SPRITEDEF SPAPPLE, SHEET, (72, 0)-(91, 19), (10, 10)
SPRITEDEF SPCORNER, SHEET, (0, 0)-(19, 19)             ' la même image, point d'ancrage (0, 0) : son coin supérieur gauche
```

`SPRITEDEF n, texture, (x1, y1)-(x2, y2)[, (hx, hy)]` crée le sprite `n` (0 à 4095) à partir des pixels x1 à x2 et y1 à y2 de la texture, **bornes comprises** : `(0, 0)-(19, 19)` fait 20 x 20. Vous choisissez les numéros ; donnez-leur des noms avec `CONST`. Un sprite peut être redéfini, ce qui le modifie à partir de ce moment.

### Le point d'ancrage

Le point d'ancrage (*hotspot*) est le point du sprite que `SPRITE` place à la position indiquée, compté à partir du coin supérieur gauche du rectangle. C'est aussi le point autour duquel le sprite pivote et à partir duquel il est mis à l'échelle. Choisissez-le selon l'usage du sprite :

| Usage | Point d'ancrage |
|---|---|
| une balle, un vaisseau, tout ce qui pivote ou se place par son milieu | le milieu : `(10, 10)` pour un sprite de 20 x 20 |
| une tuile d'une carte, un chiffre, tout ce qui se place sur une grille | le coin supérieur gauche : omettez-le |
| un personnage posé sur le sol | le milieu de ses pieds : `(w \ 2, h - 1)` |

Une carte de telles tuiles dessinée dans Tiled se lit avec [`TILEMAP`](13-data-includes-and-saves.fr.md#les-cartes-de-tuiles-de-tiled).

### Découper une planche avec une boucle

Une rangée d'images de même taille, c'est une boucle :

```basic
CONST SPDIGIT = 10
FOR n = 0 TO 9
    SPRITEDEF SPDIGIT + n, SHEET, (n * 32, 80)-(n * 32 + 31, 127)   ' dix chiffres de 32 x 48
NEXT
...
SPRITE SPDIGIT + score, (x, y)          ' le chiffre correspondant au score
```

C'est ainsi que Pong dessine ses scores ([chapitre 10](10-tutorial-pong.fr.md)). Pour les planches plus grandes, un script peut écrire les lignes `SPRITEDEF` à votre place : le `make_assets.py` du scroller dessine sa planche et écrit `layout.bi` avec une `CONST` et un `SPRITEDEF` pour chaque image ([chapitre 12](12-tutorial-scroller.fr.md#les-ressources)).

## Dessiner un sprite

`SPRITE n, (x, y)[, scalex][, scaley][, angle][, tint]`. Les quatre derniers peuvent être omis, ou laissés vides entre des virgules :

```basic
SPRITE SPAPPLE, (220, 50)                       ' tel quel
SPRITE SPAPPLE, (300, 50), 3                    ' trois fois plus grand, dans les deux sens
SPRITE SPHEAD, (220, 150), 2, , angle!          ' deux fois plus grand, pivoté
SPRITE SPBODY, (380, 150), , , , RGB(40, 255, 120)   ' tel quel, teinté
```

### Échelle et miroir

Une seule échelle s'applique dans les deux sens ; deux échelles agissent séparément en largeur et en hauteur (`3, 1` le rend trois fois plus large). Une **échelle négative fait un miroir** : `-2, 2` le rend deux fois plus grand, retourné de gauche à droite. Un vaisseau tourné vers la droite est le même sprite qu'un vaisseau tourné vers la gauche.

### Rotation

L'angle est en radians, comme pour `SIN` et `COS` : un quart de tour vaut 1.5707963, et un angle positif tourne dans le sens horaire à l'écran (y pointe vers le bas). Le sprite pivote autour de son point d'ancrage, ce que montre l'exemple avec la même image définie deux fois :

```basic
angle! = FRAMES * .03                            ' un tour complet toutes les 3,5 secondes
SPRITE SPHEAD, (220, 150), 2, , angle!           ' pivoté autour de son milieu
SPRITE SPCORNER, (300, 130), 2, , angle!         ' pivoté autour de son coin supérieur gauche
```

Snake fait pivoter sa tête selon la direction suivie, `heading * HALFPI!` : une seule image de tête tournée vers la droite sert donc pour les quatre directions.

### Teinte et transparence

La teinte multiplie la couleur de chaque pixel : rouge, vert, bleu et alpha. Le blanc multiplié par une couleur donne cette couleur : une image blanche peut donc être dessinée dans n'importe quelle couleur, et un alpha inférieur à 255 la rend translucide :

```basic
FOR i = 0 TO 5                                   ' une image blanche, six couleurs
    SPRITE SPBODY, (380 + i * 30, 150), 1.4, , , RGB(40 * i, 255 - 30 * i, 120 + 20 * i)
NEXT
SPRITE SPHEAD, (460, 230), 4, , , RGBA(255, 255, 255, 90 + 80 * SIN(angle!))   ' apparaît et disparaît en fondu
```

Une teinte ne rend jamais une image plus claire qu'elle ne l'est : sur la pomme rouge, une teinte blanche donne la pomme telle quelle, et toute autre teinte l'assombrit.

## Couleurs

| Fonction | Donne |
|---|---|
| `RGB(r, g, b)` | une couleur opaque ; chaque composante de 0 à 255 |
| `RGBA(r, g, b, a)` | une couleur avec alpha : 0 est invisible, 255 opaque |
| 0 à 15 | les 16 couleurs de QBasic (`15` est le blanc, `4` le rouge) |
| 16 à 255 | un cube de couleurs 3-3-2 fixe (pas la palette VGA) |

Toute instruction qui prend une couleur accepte n'importe laquelle de ces formes. Une couleur est une valeur LONG ; gardez les couleurs que vous utilisez souvent dans des variables (`colWall = RGB(70, 90, 150)`), pour que l'apparence du jeu soit définie en un seul endroit.

## Formes

Les instructions graphiques de QBasic dessinent avec le GPU :

```basic
LINE (20, 20)-(140, 80), sky, B                       ' un cadre
LINE (30, 30)-(130, 70), RGBA(255, 80, 80, 128), BF   ' un cadre plein, à moitié transparent
LINE (20, 100)-(140, 140), gold                       ' une ligne
CIRCLE (80, 200), 40, sky
PSET (20, 280), RGB(0, 255, 160)                      ' un pixel
```

Un cadre plein (`BF`) est un seul rectangle pour le GPU et coûte aussi peu qu'un sprite : les jeux s'en servent pour les murs, les barres, le plateau et l'assombrissement d'un jeu en pause. Une ligne, un cercle et `PSET` se dessinent point par point, ce qui convient pour quelques-uns et devient lent pour beaucoup ([plus bas](#ce-que-coûte-le-dessin)). `CIRCLE` dessine aussi des arcs, et `POINT`, `PAINT`, `GET`, `PUT` et `PALETTE` de QBasic sont là aussi (il faut V32BASIC `20261221-dev` ou plus récent) ; un programme qui les utilise garde une copie de l'écran en RAM, ce qui coûte du temps de CPU.

## Texte

Il y a deux manières de mettre du texte à l'écran.

**`DRAWTEXT (x, y), t$[, scale][, tint]`** dessine avec la police propre à la console, 10 x 20 pixels par caractère, à une position en pixels, comme partie de l'image :

```basic
DRAWTEXT (200, 280), "DRAWTEXT", 1
DRAWTEXT (300, 270), "BIG", 2, gold
DRAWTEXT (380, 300), "ANY COLOUR", 1, sky
```

L'échelle l'agrandit (2 donne 20 x 40 par caractère), et la teinte le colore (blanc par défaut). Les jeux dessinent tous leurs mots de cette façon. Pour centrer un texte, utilisez sa largeur, 10 pixels par caractère multipliés par l'échelle :

```basic
SUB TextCentered (y, t$, scale, c)
    DRAWTEXT ((640 - LEN(t$) * 10 * scale) \ 2, y), t$, scale, c
END SUB
```

**`PRINT` et `LOCATE`** écrivent sur l'écran texte de 80 x 24 caractères, de 8 x 15 pixels chacun, qui est dessiné par-dessus tout au moment du `VSYNC`. C'est une couche séparée qui conserve son contenu d'une trame à l'autre jusqu'à ce que `CLS` l'efface : pratique pour une ligne de débogage, moins pour les mots d'un jeu, qui font partie de l'image.

```basic
LOCATE 24, 2: PRINT "frame"; FRAMES;
```

## Effacer l'écran et le fond

`CLS` efface l'écran avec la couleur de fond, et l'écran texte avec. `COLOR , bg` définit le fond :

```basic
COLOR , RGB(24, 28, 40)             ' la couleur de fond que peint CLS
DO
    CLS
    ...
    VSYNC
LOOP
```

Une boucle de trames appelle `CLS` en premier, à chaque trame. Cela coûte un rectangle.

## Des images blanches, colorées par la teinte

Toutes les planches de cette série sont dessinées en blanc, à l'exception des quelques éléments qui ont leurs propres couleurs (la pomme, l'explosion). La couleur vient de la teinte au moment où le sprite est dessiné : les deux raquettes de Pong sont une même image en bleu et en orange, le corps du serpent est une même image dégradée de la queue à la tête, et un vaisseau touché clignote en rouge parce qu'on le dessine avec une teinte rouge. Une image blanche, c'est toute une famille d'images colorées.

## Ce que coûte le dessin

Mesuré sur cette console (cycles CPU sur les 250 000 d'une trame, [chapitre 6](06-game-loop-and-timing.fr.md#le-budget)) :

| Instruction | Cycles CPU | Travail du GPU |
|---|---|---|
| `SPRITE` | 150 | ses pixels |
| `LINE ... , BF` | 210 | ses pixels |
| `DRAWTEXT` de 10 caractères | 570 | un petit rectangle par caractère |
| `CIRCLE` de rayon 20 | 2 300 | un point par pixel du contour |
| `CLS` | faible | tout l'écran |

Le GPU dispose lui aussi d'un budget de pixels par trame : c'est en dessinant tout l'écran plusieurs fois (grands rectangles translucides, arrière-plan plein écran, sprite agrandi) qu'on l'épuise. `v32sim --frame-stats` rend compte des deux budgets. Cet exemple utilise 29 % du CPU, presque entièrement pour le cercle et la rangée de `PSET`, et les jeux, qui ne dessinent que des sprites, des cadres et du texte, en utilisent bien moins.

---

← [6. Boucle de jeu et timing](06-game-loop-and-timing.fr.md) · [Index](README.fr.md) · [8. Entrées](08-input.fr.md) →
