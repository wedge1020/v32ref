[English](08-graphics.md) | [Español](08-graphics.es.md) | **Français**

# 8. Graphismes

Le GPU de Vircon32 est simple et strict : il dessine des **rectangles de textures** sur un écran de 640 x 360,
rien d'autre, et il a un budget fixe de pixels par trame. Ce chapitre explique le modèle en partant de la base
(une texture n'est que des pixels ; une *région* en est un rectangle que **votre programme définit à
l'exécution** ; dessiner, c'est sélectionner une région et écrire sa position), montre quatre façons de définir
de nombreuses régions sans écrire cent lignes (une macro par région, une boucle sur une grille, un `%rep` à
l'assemblage, une table en ROM lue par une boucle) plus l'éditeur officiel Texture Region Editor, puis traite du
zoom, de la rotation, de la teinte, du mélange (*blending*), du texte, des rectangles, de l'ordre de dessin et du
budget de pixels, avec les vrais chiffres.

Il vous faut le [chapitre 6](06-preprocessor-and-macros.fr.md) (les macros de `hw.inc` sont utilisées partout) et le
[chapitre 7](07-game-loop-and-timing.fr.md) (la boucle de trame). La version Lua de ce chapitre est le
[chapitre 7 de v32lua](../v32lua/07-graphics.fr.md). Les programmes sont dans
[`examples/ch08-graphics/`](examples/ch08-graphics/) : `regions.asm` (définir des régions) et
`gfx.asm` (dessiner), tous deux utilisant `assets/sheet.png`, produit par `make_assets.py`.

## Sommaire

- [Textures](#textures)
- [Régions et points d'ancrage](#régions-et-points-dancrage)
- [Définir de nombreuses régions](#définir-de-nombreuses-régions)
- [Dessiner](#dessiner)
- [Couleurs et teinte](#couleurs-et-teinte)
- [Mélange](#mélange)
- [Texte](#texte)
- [Rectangles](#rectangles)
- [Ordre de dessin](#ordre-de-dessin)
- [Le budget de pixels](#le-budget-de-pixels)
- [Assembler le tout](#assembler-le-tout)

## Textures

Une **texture** est une image d'au plus 1024 x 1024 pixels qui vit dans le GPU, pas dans la RAM. Une cartouche
peut en contenir jusqu'à 256. Les textures sont fabriquées à partir de fichiers PNG avec l'outil officiel `png2vircon`
(`png2vircon sheet.png -o sheet.vtex`), qui lit les images à palette, en niveaux de gris et RVB aussi bien que RVBA
(une image sans canal alpha devient entièrement opaque) et refuse tout ce qui dépasse 1024 dans l'une ou l'autre
direction. Vous ne le lancez jamais à la main : vous nommez le PNG dans le source et le script de compilation généré
l'appelle ([chapitre 5](05-build-pipeline.fr.md#les-directives-de-cartouche)) ; pour un JPEG, un GIF ou un autre format, il
appelle à la place le convertisseur communautaire [MEDIAtoVIRCON](05-build-pipeline.fr.md#autres-formats-de-médias--mediatovircon) :

```asm
%texture TEX_SHEET "assets/sheet.png"
```

`TEX_SHEET` devient une constante qui contient le numéro de la texture (0 pour le premier `%texture`, 1 pour le
suivant, dans l'ordre d'apparition). La **texture sélectionnée** est un port du GPU, et les commandes de région et de
dessin agissent sur celle qui est sélectionnée à ce moment-là :

```asm
    out   GPU_SelectedTexture, TEX_SHEET        ; ou  SELECT_TEXTURE TEX_SHEET  (hw.inc)
```

La texture **-1** est la texture du BIOS : la police de la console elle-même et quelques images en plus, toujours
présentes (voir [Texte](#texte) et [Rectangles](#rectangles)).

La texture n'est *que des pixels*. Le GPU ne sait pas que votre planche a un vaisseau en haut à gauche ; **rien ne
peut en être dessiné tant que le programme n'a pas défini de régions**, et une région d'une texture de cartouche n'a
pas de contenu défini au démarrage. Les pixels d'alpha 0 sont ignorés, et un alpha partiel se mélange
([Mélange](#mélange)). L'échantillonnage se fait au plus proche voisin ; le pixel art agrandi reste donc net.

Changer de texture ne coûte qu'une écriture de port, mais chaque texture a ses propres régions ; un jeu avec deux
planches sélectionne donc la bonne avant d'y dessiner. Regroupez les sprites apparentés sur une seule planche, sur
une grille régulière quand c'est possible : la définition des régions devient alors une boucle.

La planche utilisée dans ce chapitre fait 256 x 128 (`make_assets.py` la dessine avec la seule bibliothèque standard) :

| Où | Quoi |
|---|---|
| y 0..31, x 0..127 | vaisseau (pointe vers le haut), halo (blanc, alpha décroissant jusqu'à 0), bloc (blanc), gemme ; 32 x 32 chacun |
| y 0..31, x 128..255 | quatre images d'un orbe qui pulse, 32 x 32 chacune |
| y 32..47 | huit tuiles de 16 x 16 |
| y 64..111 | une bannière de 44 x 24, un cœur de 16 x 16, une tour de 24 x 48, une flèche de 32 x 16 |

## Régions et points d'ancrage

Une **région** est un rectangle d'une texture plus un **point d'ancrage** (*hotspot*). Chaque texture a ses propres
4096 régions (numéros 0 à 4095) et chacune garde ses réglages quand vous changez de texture puis revenez. Vous
définissez une région en sélectionnant la texture et le numéro de région, puis en écrivant le rectangle et le point
d'ancrage sur six ports ([GPU textures and regions](../asmref.fr.md#textures-et-régions-du-gpu)) :

```asm
    out   GPU_SelectedTexture, TEX_SHEET
    out   GPU_SelectedRegion,  0           ; région 0 de cette texture
    out   GPU_RegionMinX,      0           ; le rectangle, bornes incluses
    out   GPU_RegionMinY,      0
    out   GPU_RegionMaxX,      31
    out   GPU_RegionMaxY,      31
    out   GPU_RegionHotspotX,  16          ; le point de la région qui tombe sur le
    out   GPU_RegionHotspotY,  16          ; point de dessin : ici, son centre
```

Quatorze instructions de ce genre, c'est ce qu'écrit la macro `DEFINE_REGION` de `hw.inc` (mesuré au chapitre 7 :
14 cycles) :

```asm
    DEFINE_REGION 0,  0, 0, 31, 31,  16, 16     ; id, minx, miny, maxx, maxy, hotx, hoty
```

Les faits qui comptent, tous vérifiés dans la référence matérielle **et** exécutés sur la logique officielle de la
console :

* **Les bornes sont incluses.** `MinX = 0`, `MaxX = 31` fait 32 pixels de large : la largeur vaut `Max - Min + 1`.
* **Toutes les coordonnées sont en pixels de texture**, depuis le coin supérieur gauche de la texture (0, 0), *point
  d'ancrage compris*. Pour une région dont le coin est (64, 32), le centre est le point d'ancrage (64 + 16, 32 + 16),
  pas (16, 16). Se tromper dessine le sprite loin de l'endroit demandé, voire hors de l'écran.
* **`Min > Max` donne un miroir** de l'image sur cet axe (une échelle négative aussi).
* **Les écritures n'échouent jamais.** Les valeurs hors limites sont bornées (min/max à 0..1023, le point d'ancrage à
  -1024..2047) ou ignorées (un numéro de région hors de 0..4095) ; aucune erreur n'est levée.
* **Le point d'ancrage commence à (0, 0) et est indépendant du coin.** Écrire `MinX` ne le déplace **pas**. Une région
  en (96, 0) dont vous avez oublié d'écrire le point d'ancrage se dessine avec le pixel de texture (0, 0) sur le point de
  dessin, c'est-à-dire 96 pixels à droite de l'endroit attendu. (Nous l'avons testé dans v32sim et sur la logique
  officielle de la console, avec le même résultat.) Écrivez toujours les six valeurs.

Le **point d'ancrage** est le pivot de tout : le point de la région placé exactement sur la position de dessin, et le
centre de toute mise à l'échelle et de toute rotation. Le bon choix dépend du sprite :

| Sprite | Point d'ancrage | Pourquoi |
|---|---|---|
| vaisseau, balle, tout ce qui tourne ou zoome | son centre | il tourne et change d'échelle sur place |
| un personnage debout sur le sol | en bas au centre, entre les pieds | `y` est la ligne du sol ; un miroir le retourne autour des pieds |
| tuile, élément d'interface (HUD) | en haut à gauche | les positions sont des coordonnées de mise en page |
| une tour qui grandit vers le haut à partir d'un point | en bas au centre | le point de dessin est l'endroit où elle se dresse |
| une flèche ou un laser | la pointe | le point de dessin est la cible |

`regions.asm` dessine chaque région avec son point d'ancrage sur une petite croix rouge ; vous pouvez ainsi voir les
choix :

![vingt régions, chacune dessinée avec son point d'ancrage sur une croix rouge ; la planche entière en dessous](images/ch08-regions.png)

Les régions 2 (le bloc) et 4 (la bannière) ont leur point d'ancrage en haut à gauche, 6 (la tour) en bas au
centre, 7 (la flèche) à la pointe, les autres au centre. v32sim sait entourer les régions dans ses captures d'écran,
ce qui est le moyen le plus rapide de vérifier une définition : `--highlight=TEXTURE:REGION[,...]`, ici avec les
vingt :

```sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=400 \
         --highlight=0:0,0:1,0:2,...,0:19 --screenshot-at=30 --screenshot-file=shot-%d.png bin/regions.v32
```

![le même écran avec les rectangles des régions entourés de rouge](images/ch08-highlight.png)

(`0:2`, `0:4`, etc. signifient *texture 0, région n* ; utilisez `bios:N` pour la texture du BIOS. Le contour est le
rectangle où la région est dessinée, point d'ancrage compris.)

## Définir de nombreuses régions

Un vrai jeu a des dizaines de régions. Écrire 14 lignes de `DEFINE_REGION` pour chacune est possible (le vaisseau,
le halo, le bloc et la gemme de `regions.asm` font exactement cela), mais la plupart des planches sont *régulières*,
et il existe de meilleures façons de faire. Chacune a sa place ; `regions.asm` en utilise une pour chaque groupe de
régions de la même planche et aboutit à la même image que ci-dessus.

### 1. Une macro par région

```asm
    SELECT_TEXTURE TEX_SHEET            ; d'abord : les régions ci-dessous sont pour cette texture
    DEFINE_REGION 0,   0,  0,  31, 31,  16, 16       ; vaisseau : point d'ancrage au milieu
    DEFINE_REGION 1,  32,  0,  63, 31,  48, 16       ; halo : pareil
    DEFINE_REGION 2,  64,  0,  95, 31,  64,  0       ; bloc : point d'ancrage = son coin supérieur gauche
    DEFINE_REGION 3,  96,  0, 127, 31, 112, 16       ; gemme
```

Idéal pour les sprites irréguliers et pour une poignée de régions. Donnez des noms aux numéros de région avec
`%define R_SHIP 0` pour que le code de dessin se lise `SELECT_REGION R_SHIP`. (`gfx.asm` le fait.)

### 2. Une table en ROM, lue par une boucle

Quand les nombres sont des données, gardez-les sous forme de données. Une ligne de sept mots `integer` par région, et
une routine qui lit les lignes jusqu'à rencontrer un terminateur :

```asm
; Données : id, minx, miny, maxx, maxy, point d'ancrage x, point d'ancrage y   (coins inclus, pixels de texture)
_region_table:
    integer 4,    0, 64,  43, 87,    0,  64        ; bannière : point d'ancrage en haut à gauche
    integer 5,   64, 64,  79, 79,   72,  72        ; cœur : centre
    integer 6,   96, 64, 119, 111, 108, 111        ; tour : en bas au centre
    integer 7,  128, 64, 159, 79,  159,  72        ; flèche : la pointe
    integer -1                                      ; fin de la table

; _define_from_table : R2 = adresse de la table.  Définit des régions de la texture sélectionnée.
_define_from_table:
    push  R0
    push  R1
.row:
    mov   R0, [R2]                      ; l'id ...
    mov   R1, R0
    ilt   R1, 0
    jt    R1, .done                     ; ... -1 termine la table
    out   GPU_SelectedRegion, R0
    mov   R0, [R2 + 1]
    out   GPU_RegionMinX, R0
    mov   R0, [R2 + 2]
    out   GPU_RegionMinY, R0
    mov   R0, [R2 + 3]
    out   GPU_RegionMaxX, R0
    mov   R0, [R2 + 4]
    out   GPU_RegionMaxY, R0
    mov   R0, [R2 + 5]
    out   GPU_RegionHotspotX, R0
    mov   R0, [R2 + 6]
    out   GPU_RegionHotspotY, R0
    iadd  R2, 7                         ; ligne suivante
    jmp   .row
.done:
    pop   R1
    pop   R0
    ret
```

appelée par `mov R2, _region_table` / `call _define_from_table`. La routine fait 30 instructions quel que soit le
nombre de régions ; la table est une donnée que vous pouvez générer depuis un script ou un tableur. Un opérande
mémoire `[R2 + 3]` est de la forme `[register + integer]`, la seule qui permet d'indexer. C'est la meilleure méthode
pour les **planches irrégulières avec beaucoup de régions**, et celle vers laquelle se tourner quand un outil produit
les nombres.

### 3. Une grille définie par une boucle

Une planche de sprites est généralement une grille de cellules égales. `_define_grid` prend le premier id, le coin
supérieur gauche de la première cellule, la taille d'une cellule, le nombre de colonnes et de lignes, et la position du
point d'ancrage dans une cellule :

```asm
    mov   R0, 8                         ; premier id
    mov   R1, 128                       ; x0
    mov   R2, 0                         ; y0
    mov   R3, 32                        ; largeur d'une cellule
    mov   R4, 32                        ; hauteur d'une cellule
    mov   R5, 4                         ; colonnes
    mov   R6, 1                         ; lignes
    mov   R7, 16                        ; décalage du point d'ancrage dans la cellule : x
    mov   R8, 16                        ;                                              y
    call  _define_grid                  ; renvoie R0 = le prochain id libre
```

La routine (voir `regions.asm`) calcule le bord gauche de chaque cellule comme `x0 + column * width`, écrit `Min`,
puis le point d'ancrage comme `left + offset`, puis `Max = left + width - 1` (bornes incluses !), et pareil pour y,
une ligne à la fois. Des id consécutifs font que choisir une image d'animation est un simple calcul : l'image `f` de
l'orbe est la région `8 + f`. Idéal pour les **images d'animation et les jeux de tuiles**.

### 4. Une grille déroulée à l'assemblage, avec `%rep`

Comme `DEFINE_REGION` est une macro, le préprocesseur peut écrire la grille pour vous
([chapitre 6](06-preprocessor-and-macros.fr.md#répétition)) :

```asm
    ; ids 12..19 : huit tuiles de 16 x 16 ; %@ compte 1, 2, 3 ...
%rep 8
    DEFINE_REGION %eval(11 + %@), %eval((%@ - 1) * 16), 32, %eval((%@ - 1) * 16 + 15), 47, %eval((%@ - 1) * 16), 32
%endrep
```

Cela se développe en huit lignes `DEFINE_REGION` avec les nombres calculés (`DEFINE_REGION 12, 0, 32, 15, 47, 0, 32`,
puis `13, 16, ...`), 14 instructions chacune, **sans boucle ni registres à l'exécution**. Cela coûte de la ROM (ici
8 x 14 instructions, contre 40 pour la routine à boucle) et des cycles au démarrage seulement. Idéal quand la grille
est petite, ou quand vous voulez voir les nombres dans la sortie `-E -P` ; la boucle est préférable quand la grille est
grande (`%rep 4000` serait absurde).

### 5. L'éditeur officiel Texture Region Editor

Le projet Vircon32 fournit un outil graphique pour cela, **TextureRegionEditor**, dans le dépôt
[ComputerSoftware](https://github.com/vircon32/ComputerSoftware) (dossier `TextureRegionEditor` ; un programme
Windows Forms écrit en Visual Basic, licence BSD à 3 clauses). Vous chargez un PNG (**Load PNG texture**), vous
marquez des rectangles sur l'image à la souris (les outils : *Pan view*, *Top-left*, *Bott-right*, *Hotspot*,
*Move all*) ou vous tapez les nombres, et vous les organisez en **Single regions** et **Region matrices** (une
première région répétée `Columns` x `Rows` fois avec une `Separation` : exactement le cas de la grille ci-dessus).
Ensuite, il peut :

* **Save project XML** / Load project XML : `<texture-regions>` avec des éléments `<texture name path>`,
  `<region name left top right bottom hotspot-x hotspot-y>` et `<matrix columns rows separation>`. C'est *votre*
  source : gardez-le avec les graphismes. [`editor/sheet.regions.xml`](examples/ch08-graphics/editor/sheet.regions.xml)
  est le projet de notre planche.
* **Export C header** : pour le compilateur C (une fonction `define_regions_NAME()`).
* **Export ASM header** : un fichier en assembleur pour le public de ce chapitre. Il attribue **les numéros de région
  automatiquement, d'abord les régions simples puis les matrices, dans l'ordre de la liste**, et écrit (d'après
  `FileExports.vb`, `ExportASMHeader`) :

  ```asm
  %include "DefineRegionMatrix.asm"            ; seulement s'il y a des matrices

  %define RegionShip  0                        ; un nom par région simple
  ...
  %define FirstRegionOrb1  8                   ; un par matrice : l'id de sa première région
  %define FirstRegionTile1  12

  _define_regions_sheet:                       ; « votre code d'initialisation doit appeler cette sous-routine »
    out GPU_SelectedTexture, sheet             ; le nom vient du nom de fichier du PNG
    out GPU_SelectedRegion, RegionShip         ; régions simples : six écritures de ports chacune
    out GPU_RegionMinX, 0
    ...
    out GPU_SelectedRegion, FirstRegionOrb1    ; matrices : neuf arguments empilés et un call
    mov R0, 128
    push R0
    ...                                        ; gauche, haut, droite, bas, point d'ancrage x, point d'ancrage y,
    call _define_region_matrix                 ; colonnes, lignes, séparation
    ret
  ```

  Le fichier est entouré d'une garde d'inclusion (`%ifndef TEXTUREREGIONS_SHEET`). `DefineRegionMatrix.asm` est la
  routine propre à l'éditeur pour les matrices (copiée à côté de l'export ; le dépôt de l'éditeur la contient, et
  `examples/ch08-graphics/editor/` en a une copie à l'identique, sous licence BSD : copyright 2022-24 Carra). Elle prend
  les neuf valeurs sur la pile, relit le premier id depuis `GPU_SelectedRegion`, et boucle sur les lignes et les
  colonnes exactement comme `_define_grid`. Elle **écrase R0 à R7**.

Utiliser l'export depuis v32as demande trois petites étapes, toutes visibles dans `regions.asm` compilé avec
`-DUSE_EDITOR` :

```sh
$ v32as -DUSE_EDITOR --build-scripts -o obj/regions.vbin regions.asm && ./Make.sh
```

1. **Incluez-le après votre code**, comme tout fichier de routines (il contient du code) :
   `%include "editor/sheet_regions.asm"` à la fin du programme. Son propre `%include "DefineRegionMatrix.asm"` est
   trouvé par rapport à *son* répertoire.
2. **Nommez la texture** : l'export sélectionne la texture sous le nom que l'éditeur a tiré du nom de fichier
   (`sheet`), et v32as définit le nom que vous avez donné à `%texture`. Donc, soit vous appelez la texture `sheet` dans
   `%texture`, soit vous ajoutez `%define sheet TEX_SHEET` avant l'inclusion, comme le fait `regions.asm`.
3. **Appelez `_define_regions_sheet` une fois**, au démarrage.

> [!NOTE]
> L'éditeur est un programme Windows et n'a pas pu être lancé pendant la rédaction de ce chapitre. Les fichiers de
> `examples/ch08-graphics/editor/` sont écrits par `make_assets.py` en suivant `FileExports.vb` instruction par
> instruction (la même liste de régions produit le XML, l'export ASM et les nombres utilisés dans ce chapitre) ; ce
> que l'éditeur écrit pour ce XML a donc cette forme. Ce qui *a* été testé, c'est la partie qui compte pour vous :
> l'export s'assemble avec v32as, et `regions.asm -DUSE_EDITOR` produit une capture d'écran **identique à l'octet
> près** à celle des définitions écrites à la main.

Laquelle choisir ? Un petit guide de décision :

| Votre planche | Utilisez |
|---|---|
| quelques sprites, irréguliers | des lignes `DEFINE_REGION` (1) |
| images d'animation, jeux de tuiles (réguliers) | une grille : boucle (3) ou `%rep` (4) |
| beaucoup de régions irrégulières, ou des données issues d'un outil | une table en ROM (2) |
| vous aimez dessiner les rectangles à l'écran | l'éditeur (5), pour n'importe lequel des cas ci-dessus |

Pour un jeu à carte de tuiles ([chapitre 14](14-data-tilemaps-and-saves.fr.md#cartes-de-tuiles)), les numéros de région sont
simplement des numéros de tuiles ; c'est donc le cas de la grille que vous utiliserez le plus.

## Dessiner

Dessiner une région, c'est : sélectionner la texture et la région, fixer la position, lancer une commande. Le point d'ancrage
tombe sur la position (**en pixels d'écran depuis le coin supérieur gauche, y croissant vers le bas** ; l'écran fait
640 x 360 ; les coordonnées sont bornées à -1000..1640 et -1000..1360 et les parties hors de l'écran sont découpées ; les
sprites partiellement hors de l'écran ne posent donc aucun problème) :

```asm
    SELECT_REGION R_SHIP
    DRAW  64, 80                        ; out GPU_DrawingPointX, ... GPU_DrawingPointY, ... GPUCommand_DrawRegion
```

Il y a quatre commandes de dessin. L'échelle et l'angle sont des **ports séparés** que la commande utilise ou non :

| Commande | Valeur | Utilise |
|---|---|---|
| `GPUCommand_DrawRegion` | 0x11 | la position seule |
| `GPUCommand_DrawRegionZoomed` | 0x12 | + `GPU_DrawingScaleX`, `GPU_DrawingScaleY` |
| `GPUCommand_DrawRegionRotated` | 0x13 | + `GPU_DrawingAngle` |
| `GPUCommand_DrawRegionRotozoomed` | 0x14 | + les deux |

Les ports d'échelle et le port d'angle sont des **flottants** (écrivez la représentation binaire : `out GPU_DrawingScaleX, 2.0`
le fait ; pour utiliser un entier, faites d'abord un `cif`). Une échelle de 1.0 est la taille naturelle, 2.0 deux fois plus
grand sur cet axe, et une **échelle négative fait un miroir** (une échelle de -1.0 en x retourne horizontalement ; combinée à
un point d'ancrage aux pieds, un personnage fait demi-tour sur place). La mise à l'échelle se fait autour du point d'ancrage,
puis la rotation autour du point d'ancrage. Les valeurs persistent : **remettez-les** (1.0 et 0.0), sinon le prochain dessin
agrandi ou tourné utilisera les anciennes. Les valeurs sont bornées à -1024..1024 et un NaN ou un infini est ignoré.

**L'angle est en radians, et un angle positif tourne dans le sens des aiguilles d'une montre**, parce que y croît vers le bas
(l'émulateur tourne avec `x' = x cos a - y sin a`, `y' = x sin a + y cos a` sur les coordonnées d'écran). La page 1 de
`gfx.asm` dessine un vaisseau dont l'image pointe *vers le haut* aux angles 0, 0.7854, 1.5708 et 3.1416 :

![vaisseaux normal, agrandi, en miroir, tourné et rotozoomé ; angles fixes ; un vaisseau qui vise](images/ch08-modes.png)

Haut, haut-droite, droite, bas : le sens des aiguilles d'une montre. Retenez-le quand vous calculez des angles : `atan2`
([référence](../asmref.fr.md#atan2)) renvoie l'angle depuis l'axe +x vers +y, ce qui à l'écran est aussi le sens des aiguilles
d'une montre ; un sprite dessiné pointant **vers la droite** à l'angle 0 vise donc une cible avec `angle = atan2(dy, dx)`, et
un sprite dessiné pointant **vers le haut** (comme ce vaisseau) a besoin de `+ pi/2` :

```asm
    mov   R0, R5
    isub  R0, 576                       ; R0 = dx, R1 = dy : la cible vue depuis le vaisseau
    mov   R1, R6
    isub  R1, 220
    mov   R2, R0
    or    R2, R1
    jf    R2, _aim_skip                 ; atan2(0, 0) est une erreur du processeur : ne lui donnez jamais un vecteur nul
    cif   R0
    cif   R1
    atan2 R1, R0                        ; y EN PREMIER : R1 = angle depuis l'axe +x, sens horaire
    fadd  R1, HALF_PI                   ; le vaisseau pointe VERS LE HAUT à l'angle 0, pas vers la droite
    out   GPU_DrawingAngle, R1
    SELECT_REGION R_SHIP
    DRAW_AS GPUCommand_DrawRegionRotated, 576, 220
_aim_skip:
```

(`DRAW_AS command, x, y` est une macro de quatre lignes de `gfx.asm` : `DRAW` avec la commande de votre choix.) Un angle qui
tourne est un flottant en RAM : `fadd R0, 0.03` à chaque trame, puis `fmod R0, 6.28318531` pour le garder petit (le port borne
à +-1024 radians, environ neuf minutes à cette vitesse). Le coût des commandes agrandies et tournées est dans
[Le budget de pixels](#le-budget-de-pixels).

## Couleurs et teinte

Une couleur est un mot de 32 bits **`0xAABBGGRR`** : l'alpha dans l'octet de poids fort, puis le bleu, le vert, le rouge (le
rouge dans l'octet de poids *faible* ; la notation RGBA habituelle est inversée parce que les mots sont en petit-boutiste).
`COLOR_RED` vaut `0xFF0000FF`, `COLOR_BLUE` `0xFFFF0000`. Deux ports prennent des couleurs :

* `GPU_ClearColor` (noir opaque au départ) est la couleur de `GPUCommand_ClearScreen`. `CLEAR COLOR_DARKBLUE` de `hw.inc`
  l'écrit et lance la commande.
* **`GPU_MultiplyColor`** (`0xFFFFFFFF` au départ, « blanc », neutre) multiplie chaque composante de chaque pixel dessiné,
  **alpha compris**. C'est l'effet le moins cher dont dispose le GPU : **teinter** un sprite blanc de n'importe quelle couleur,
  le **faire disparaître en fondu** avec l'octet alpha (`0x80FFFFFF` dessine à moitié transparent), faire clignoter un sprite en
  blanc pendant une trame quand il est touché. Elle persiste jusqu'à ce que vous la changiez :

```asm
    SELECT_REGION R_BLOCK               ; le même bloc blanc, cinq couleurs de multiplication
    DRAW  40, 70
    TINT  COLOR_RED
    DRAW  160, 70
    ...
    TINT  0x80FFFFFF                    ; blanc, alpha 0x80 : à moitié transparent
    DRAW  520, 70
    TINT  COLOR_WHITE                   ; et retour au neutre
```

Un sprite destiné à être teinté doit être dessiné en **blanc** (ou en gris) dans la texture, car la multiplication ne peut
qu'assombrir : teinter en vert un sprite rouge donne du noir. La page 2 de `gfx.asm` (sous la démo de mélange) montre le bloc,
en blanc, rouge, vert, bleu et à moitié transparent, sur une bande jaune.

> [!NOTE]
> Un effacement avec une couleur translucide n'efface pas : un effacement est un rectangle plein écran dessiné avec le mode de
> mélange actif ; `0x40000000` mélange donc du noir par-dessus l'ancienne trame, un flou de mouvement bon marché. Il coûte
> autant que n'importe quel effacement.

## Mélange

La façon dont un pixel dessiné *S* (couleur de la texture multipliée par `GPU_MultiplyColor`) est combiné avec le pixel de
l'écran *D* est le **mode de mélange**, port `GPU_ActiveBlending` ([référence](../asmref.fr.md#mélange)) :

| Mode | Valeur | Résultat par composante | Usage |
|---|---|---|---|
| `GPUBlendingMode_Alpha` | 0x20 (par défaut) | `S * A + D * (1 - A)` | sprites ordinaires |
| `GPUBlendingMode_Add` | 0x21 | `D + S * A` | lumière, feu, halo, explosions |
| `GPUBlendingMode_Subtract` | 0x22 | `D - S * A` | ombres, obscurité |

Les résultats sont bornés à 0..255. Le mode persiste : `out GPU_ActiveBlending, GPUBlendingMode_Alpha` une fois que vous avez
fini. Le même halo orange sur un panneau gris, dans les trois modes (page 2 de `gfx.asm`) :

![mélange alpha, additif et soustractif d'un même sprite de halo](images/ch08-blend.png)

Alpha pose une tache orange douce sur le gris ; Add éclaircit vers le blanc là où la lumière est la plus forte ; Subtract retire
l'orange et laisse une ombre bleu foncé. **Notez que l'effacement respecte lui aussi le mode** : avec Add ou Subtract actif, un
« effacement » ajoute à la trame précédente ou lui soustrait au lieu de la remplacer. Dessinez vos effets, puis rétablissez
Alpha avant l'effacement de la trame suivante.

## Texte

La texture du BIOS (-1) contient une police dont le **numéro de région est le code du caractère** (voir
[BIOS font](../asmref.fr.md#police-du-bios)) : `'A'` est la région 65, une espace la région 32. Chaque caractère fait 10 x 20 pixels,
en blanc (`GPU_MultiplyColor` le colore donc). Afficher une chaîne est donc une boucle qui sélectionne la texture du BIOS, puis
pour chaque caractère sélectionne la région égale au code, la dessine à x et avance x de 10 : c'est `_print_string` dans
`text.asm` ([chapitre 6](06-preprocessor-and-macros.fr.md#textasm-et-drawasm--des-routines)), qui dessine chaque caractère, espaces
compris, et s'arrête au mot 0. Les retours à la ligne sont votre affaire.

```asm
    mov   R0, 10                        ; x
    mov   R1, 40                        ; y du haut des caractères
    mov   R2, _str_hello                ; adresse de la chaîne
    call  _print_string                 ; R0 = x après le dernier caractère
    ...
_str_hello: string "HELLO"
```

`_print_int` affiche un entier signé, `_print_centered` centre une chaîne à l'écran. `gfx.asm` ajoute une macro
`TEXT x, y, "literal"` qui place les caractères directement dans le code derrière un `jmp` et une étiquette privée
(`%%str`) ; un libellé n'est ainsi qu'une ligne du programme. À retenir :

* Les routines sélectionnent **la texture du BIOS**. Si vous dessinez ensuite depuis votre propre planche, resélectionnez-la :
  `TEXT` le fait.
* Le **point d'ancrage des régions de la police est en haut à gauche** ; `y` est donc le haut du caractère.
* Chaque caractère coûte 10 x 20 = **200 pixels du budget**, espaces comprises. Un HUD de 60 caractères, c'est 12 000 pixels
  (0,6 % d'une trame).
* Une **couleur de multiplication** teinte le texte : `TINT COLOR_YELLOW` avant `_print_string`. `_fill_rect` la remet à blanc ;
  teintez donc après chaque rectangle.
* La texture du BIOS contient aussi d'autres images (le logo du BIOS et quelques symboles) ; c'est un bon endroit où chercher
  quand vous voulez un symbole rapide sans graphismes à vous.

## Rectangles

Il n'existe pas de commande « remplir un rectangle », mais la texture du BIOS a une région **256** : **un seul pixel blanc**.
Dessinez-la agrandie de (w, h) et elle couvre exactement un rectangle de w x h, que la couleur de multiplication peint. C'est
tout ce que fait `_fill_rect` dans `draw.asm` :

```asm
_fill_rect:                             ; R0 = x, R1 = y, R2 = largeur, R3 = hauteur, R4 = couleur
    push  R5
    mov   R5, -1
    out   GPU_SelectedTexture, R5       ; texture du BIOS
    mov   R5, 256
    out   GPU_SelectedRegion, R5        ; sa région d'un pixel
    out   GPU_MultiplyColor, R4         ; blanc * couleur = couleur
    mov   R5, R2
    cif   R5                            ; les ports d'échelle prennent des flottants
    out   GPU_DrawingScaleX, R5
    mov   R5, R3
    cif   R5
    out   GPU_DrawingScaleY, R5
    out   GPU_DrawingPointX, R0
    out   GPU_DrawingPointY, R1
    out   GPU_Command, GPUCommand_DrawRegionZoomed
    mov   R5, 1.0                       ; remettre en place l'état partagé du GPU
    ...
```

Le point d'ancrage de la région 256 est son coin supérieur gauche ; (x, y) est donc le coin du rectangle. L'alpha de la
couleur fonctionne ; `0x80FF0000` donne donc un panneau bleu à moitié transparent. (Son coût : un dessin agrandi, voir plus
bas : un rectangle de 100 x 100, c'est 11 500 pixels.) La page 3 de `gfx.asm` dessine des rectangles qui se chevauchent et un
rectangle translucide.

## Ordre de dessin

Il n'y a ni tampon de profondeur ni couches : **l'ordre de dessin est le seul ordre**. Ce que vous dessinez plus tard recouvre
ce que vous avez dessiné avant ; dessinez donc d'abord les arrière-plans, puis le monde, puis le HUD, puis le texte. La page 3
montre les deux conséquences : rouge, puis vert, puis un bleu translucide ; et un texte dessiné avant un rectangle est caché par
lui, tandis qu'un texte dessiné après reste au-dessus.

![texte, rectangles et ordre de dessin](images/ch08-text.png)

L'ordre compte aussi pour le budget : quand le budget de pixels est épuisé, **ce sont les dessins de la fin de la trame qui sont
abandonnés** ; mieux vaut donc dessiner l'essentiel (généralement le joueur et le HUD) *avant* le facultatif (particules,
décoration d'arrière-plan), ou garder le budget confortable.

## Le budget de pixels

À chaque trame, le GPU peut peindre `9 x 640 x 360 = 2,073,600` pixels, neuf écrans complets. `GPU_RemainingPixels` commence
chaque trame à cette valeur et chaque commande y puise ([référence](../asmref.fr.md#budget-de-pixels-du-gpu)) :

* un dessin coûte **largeur x hauteur** de la région (bornée à la taille de l'*écran*, pas à ce qui est visible : un sprite hors
  de l'écran paie quand même), multiplié par `1 + 0.15` s'il est agrandi (la taille est d'abord multipliée par l'échelle)
  `+ 0.25` s'il est tourné ;
* un **effacement** coûte un demi-écran : 115 200 ;
* une fois le budget épuisé, le port lit **-1** et toutes les commandes suivantes de cette trame ne dessinent **rien** ; il se
  recharge à la trame suivante.

La page 4 de `gfx.asm` mesure le coût de dessins isolés en lisant `GPU_RemainingPixels` avant et après (macros `COST_BEGIN` et
`COST_END n` : la différence est ce que le dessin a dépensé), puis dessine N blocs de 64 x 64 :

![le tableau des coûts et 244 blocs](images/ch08-budget.png)

| Opération | Pixels | Vérification |
|---|---|---|
| l'effacement | 115 200 | la moitié de 640 x 360 |
| un vaisseau de 32 x 32, simple | 1 024 | 32 x 32 |
| le même, zoom 2 | 4 710 | 64 x 64 x 1.15 |
| le même, tourné | 1 280 | 32 x 32 x 1.25 |
| rotozoom 2 | 5 734 | 64 x 64 x 1.40 |
| un rectangle de 100 x 100 | 11 500 | 100 x 100 x 1.15 (un dessin agrandi) |

Les nombres du tableau sont ce que le programme lit sur le port ; nous avons exécuté la même cartouche **à la fois** sur v32sim
et sur la logique officielle de la console (`v32orun`), et les mots de RAM qui les contiennent sont identiques
(`0x1C200 0x400 0x1266 0x500 0x1666 0x2CEC`). Une page 4 vide dépense 165 110 pixels par trame (`--frame-stats` de v32sim :
7,96 % du budget), dont 115 200 pour l'effacement et environ 25 000 pour 125 caractères de texte. Avec 244 blocs à l'écran
(comme sur la capture), le repère jaune dessiné en dernier, en bas à gauche, est toujours là ; au-delà d'environ 460 blocs
(1 908 490 / 4 096), le budget est épuisé, le port lit **-1** et le repère disparaît.

Comment vivre avec :

* **Comptez en écrans.** 2 073 600, c'est neuf écrans : un arrière-plan plein écran coûte un écran (230 400) ; une poignée de
  couches plein écran est donc abordable, une centaine de surcouches translucides ne l'est pas.
* **Un sprite de 32 x 32 fait 1 024 pixels ; une trame en contient donc environ 2 000.** Le zoom coûte 15 % de plus, la
  rotation 25 % de plus.
* **Les rectangles agrandis sont bon marché par appel, pas par pixel** : remplir l'écran avec eux coûte un écran. Utilisez une
  région de texture (un arrière-plan dessiné) plutôt que 100 rectangles quand vous le pouvez.
* **N'effacez pas pour ensuite redessiner un arrière-plan plein écran** : l'arrière-plan couvre déjà l'écran ; sautez
  l'effacement et économisez 115 200 pixels. (Gardez-le si des parties de l'écran ne sont pas couvertes.)
* **Mesurez.** `v32sim --frame-stats=FILE` écrit une ligne par trame avec les pixels dépensés (`gpu_pct`) et les cycles, et
  affiche les régions qui ont coûté le plus (`--frame-stats-top=N`) ; un coup d'œil vous dit si le goulot d'étranglement est le
  processeur ou le GPU. Dans le jeu, lisez `GPU_RemainingPixels` à la fin de la trame et affichez `2073600 - value`.
* Quand des sprites disparaissent à la **fin** de votre ordre de dessin, c'est le budget.

## Assembler le tout

`regions.asm` et `gfx.asm` sont les deux programmes de ce chapitre. Compilez-les et lancez-les ainsi (depuis
`examples/ch08-graphics`) :

```sh
$ v32as --build-scripts -o obj/regions.vbin regions.asm && ./Make.sh
$ v32as --build-scripts -o obj/gfx.vbin gfx.asm && ./Make.sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=700 --screenshot-at=100 --screenshot-file=shot-%d.png \
         --input='Start@5-7,Start@10-12,Start@15-17,Up@30-90' bin/gfx.v32
```

`gfx.asm` : **Start** fait défiler quatre pages (modes de dessin, couleur et mélange, texte et rectangles, le budget) ; sur la
page 1, la croix directionnelle déplace la cible que vise le vaisseau de droite ; sur la page 4, **Up** et **Down** changent le
nombre de blocs. Il montre les techniques du chapitre telles qu'un jeu les écrirait : une table de sauts pour les pages
(chapitre 7), des macros locales `DRAW_AS`, `SCALE`, `TEXT`, `NUM`, `RECT` qui font que le code de dessin se lit comme un
script, et le compteur de coût. Lancez-le dans v32sim avec une entrée scriptée et des captures d'écran de chaque page.

Quelques idées à essayer :

* Définissez la région de la **tour** avec son point d'ancrage en haut à gauche, dessinez-la et regardez où elle atterrit ;
  puis en bas au centre.
* Faites accepter à `_define_grid` un **espacement** entre les cellules (la `Separation` de l'éditeur).
* Dessinez 600 blocs et utilisez `--frame-stats-top=5` pour voir quelle région coûte le plus.
* Écrivez un effet `FADE_TO color, frames` avec `GPU_MultiplyColor` et un compteur en RAM.

---

← [7. Boucle de jeu et gestion du temps](07-game-loop-and-timing.fr.md) · [Index](README.fr.md) · [9. Entrées](09-input.fr.md) →
