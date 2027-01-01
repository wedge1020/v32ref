[English](13-tutorial-scroller.md) | [Español](13-tutorial-scroller.es.md) | **Français**

# 13. Tutoriel : un scroller

Voici le troisième jeu de la série, et le plus grand, le jumeau en assembleur de **Starfall** : le jeu de tir à
défilement horizontal que construit chaque série de tutoriels de v32ref, en C++
([chapitre 15](../v32cxx/15-tutorial-scroller.fr.md)), en Lua ([chapitre 12](../v32lua/12-tutorial-scroller.fr.md)), en C
([chapitre 12](../v32cc/12-tutorial-scroller.fr.md)) et ici. Les quatre sont écrits dans le style que suggère chaque langage,
mais ce sont **le même jeu** : les mêmes fichiers graphiques et sonores, les mêmes nombres, règles, écrans et
vagues, tous consignés dans [starfall.md](../starfall.fr.md). Un vaisseau survole un terrain qui défile devant deux
couches de parallaxe ; des drones ondulent en vagues sinusoïdales ; **des tanks se tiennent au sol, en suivent les pentes et
vous tirent dessus** ; il y a un écran titre, une pause, deux secteurs et un écran YOU WIN / GAME OVER.

Ce qu'il ajoute à [Pong](11-tutorial-pong.fr.md) et à [Snake](12-tutorial-snake.fr.md) : un *monde* plus grand que l'écran
avec une *caméra* ; des positions en **flottants** ; deux textures ; des **réserves d'objets** (*pools*) disposées à la
main en RAM ; une carte de tuiles lue dans un `datafile` binaire (et parcourue pour trouver le sol sous un tank) ;
la visée avec un vecteur normalisé ; une **machine à états** pilotée par une table de routines ; et une musique sur son
propre canal SPU qui se met en pause avec le jeu. Il vous faut les bases du [chapitre 4](04-assembly-essentials.fr.md),
les outils de macros du [chapitre 6](06-preprocessor-and-macros.fr.md) et les chapitres sur les graphismes et le son
([8](08-graphics.fr.md), [10](10-sound.fr.md)). Le jeu terminé est [`examples/scroller/scroller.asm`](examples/scroller/scroller.asm)
avec ses modules, et chaque étape ci-dessous est un programme complet dans [`examples/scroller/steps/`](examples/scroller/steps/).

> [!NOTE]
> Tout ce qui suit a été assemblé avec v32as `20270101-release` sans avertissement, empaqueté avec le `packrom` officiel, et
> exécuté dans v32sim `20270101-release` (`-r --fast`) avec des entrées scriptées ; les captures d'écran et les mesures
> proviennent de ces exécutions. Chaque extrait de code est découpé dans les vrais fichiers source par un script : c'est
> donc exactement ce qui est compilé.

## Sommaire

- [Le plan](#le-plan)
- [Flottants ou virgule fixe ?](#flottants-ou-virgule-fixe-)
- [Mémoire : des réserves plutôt qu'un tas](#mémoire--des-réserves-plutôt-quun-tas)
- [Étape 1 : deux textures, et des régions tirées d'une table](#étape-1--deux-textures-et-des-régions-tirées-dune-table)
- [Étape 2 : une caméra et des couches de parallaxe](#étape-2--une-caméra-et-des-couches-de-parallaxe)
- [Étape 3 : le terrain à partir d'une carte de tuiles](#étape-3--le-terrain-à-partir-dune-carte-de-tuiles)
- [Étape 4 : le vaisseau](#étape-4--le-vaisseau)
- [Étape 5 : les tirs, une structure de tableaux](#étape-5--les-tirs-une-structure-de-tableaux)
- [Étape 6 : vagues, drones et collisions](#étape-6--vagues-drones-et-collisions)
- [Étape 7 : des tanks qui se tiennent au sol et qui tirent](#étape-7--des-tanks-qui-se-tiennent-au-sol-et-qui-tirent)
- [Étape 8 : musique et effets sonores](#étape-8--musique-et-effets-sonores)
- [Étape 9 : états, niveaux, écrans de titre et de fin](#étape-9--états-niveaux-écrans-de-titre-et-de-fin)
- [Mesurer le budget d'une trame](#mesurer-le-budget-dune-trame)
- [Le listing complet](#le-listing-complet)
- [Compilez-le](#compilez-le)
- [Idées pour aller plus loin](#idées-pour-aller-plus-loin)

## Le plan

**Coordonnées.** La carte fait 100 colonnes de 40 pixels (4 000 pixels) sur 9 rangées (360) : l'écran en montre 640 sur
les 4 000. Il y a deux systèmes de coordonnées :

```text
 world x:   0                                        camera_x          camera_x+640            4000
            |-----------------------------------------[=== screen ===]-------------------------|
 screen x:                                             0              640

            screen_x = world_x - camera_x
```

* Les **coordonnées du monde** sont l'endroit où les choses *sont* : le vaisseau, les ennemis, les tirs, la carte de
  tuiles, la table des vagues. Chaque position est le **centre** de la chose, un flottant.
* **La caméra** est le x, dans le monde, du bord gauche de l'écran, `VAR_CAMERA`. Elle augmente de la vitesse de
  défilement du niveau à chaque trame (1,5 pixel dans le secteur 1, 2,0 dans le secteur 2) et s'arrête à 3 360.
* Les **coordonnées écran** sont ce que veut le GPU, en entiers. Seul le code de *dessin* convertit, avec `_to_screen` :
  une soustraction flottante et un `cfi`. Il n'y a pas de défilement vertical, donc un `y` du monde est un `y` écran.

(L'ancienne version de ce programme gardait le vaisseau en coordonnées écran. Dans Starfall, le vaisseau est un objet
ordinaire du monde qui se trouve suivre la caméra : à chaque trame, il se déplace de la vitesse de défilement *plus*
la croix directionnelle.)

**Fichiers.**

| Fichier | Ce que c'est |
|---|---|
| `assets/sheet.png` | 256 x 256 : tuiles de terrain, vaisseau (3 images), drone, tank, tirs, explosion (5 images), icône de vie |
| `assets/backdrop.png` | 640 x 500 : les étoiles et les montagnes |
| `assets/theme.wav`, `shoot.wav`, `boom.wav`, `hurt.wav`, `clear.wav` | le son : les fichiers des autres séries, à l'octet près |
| `assets/terrain1.bin`, `terrain2.bin` | les deux cartes de tuiles : 9 rangées sur 100 colonnes de mots de 32 bits ([format](14-data-tilemaps-and-saves.fr.md#cartes-de-tuiles)) |
| `assets/layout.inc`, `regions.inc`, `levels.inc` | source assembleur généré : les numéros de région, les tables de régions, les tables de vagues |
| `make_assets.py` | régénère tout ce qui précède (bibliothèque standard de Python 3 uniquement) |
| `scroller.asm`, `defs.inc`, `game.asm`, `video.asm`, `screens.asm`, `ship.asm`, `shots.asm`, `enemies.asm`, `collide.asm`, `sound.asm`, `hud.asm`, `data.asm` | le jeu, découpé en modules par `%include` |
| `steps/step1-regions.asm` ... `steps/step8-sound.asm` | le programme tel qu'il est après chaque étape : un fichier par étape |
| `steps/make_steps.py`, `steps/src/` | les sources maîtres annotés, et le script qui en tire les fichiers d'étape et les modules |

Le déroulement du jeu terminé est une **machine à états** :

```mermaid
stateDiagram-v2
    [*] --> Title
    Title --> Play: START ou A
    Play --> Play: niveau terminé (le secteur 2 commence)
    Play --> End: dernier niveau terminé (YOU WIN)
    Play --> End: dernière vie perdue (GAME OVER)
    End --> Title: START
    Play --> Play: START met en pause et reprend
```

et, dans l'état de jeu, un niveau a trois phases, `PHASE_PLAYING`, `PHASE_CLEARED` (la caméra a atteint la fin :
180 trames plus tard, le secteur suivant commence) et `PHASE_LOST` (plus de vies : 150 trames plus tard, GAME OVER).

**Où le programme est découpé.** Le jeu est construit en neuf étapes. Les étapes 1 à 8 sont des fichiers uniques qui
grandissent ; l'étape 9 est le même code réorganisé en modules par `%include` et complété par la machine à états, les
écrans de titre et de fin et le second secteur. `steps/make_steps.py` écrit les étapes 1 à 8 *et* les modules finaux à
partir d'un seul jeu de sources annotés, si bien qu'une routine dans une étape et la même routine dans le jeu terminé ne
peuvent pas diverger.

## Flottants ou virgule fixe ?

Le CPU a des instructions flottantes (`fadd`, `fmul`, `flt`, `sin`, `cif`, `cfi`...) et chaque position de Starfall est
un flottant, le jeu utilise donc **des flottants pour les positions, les vitesses et la caméra**. L'autre choix est la
virgule fixe (un entier mis à l'échelle par 256) :

| | **Flottants** | **Virgule fixe (8.8)** |
|---|---|---|
| ajouter une vitesse | `fadd R0, R1` | `iadd R0, R1` |
| comparer | `flt`, `fgt`, `fge`... : un flottant n'est pas un entier, `ilt` dessus est faux | comparaisons entières |
| vers un pixel (ports du GPU) | `cfi R0` (tronque vers zéro) | `idiv R0, 256` |
| exact ? | 1.5 et 2.0 le sont ; **1.2, 0.4 et 0.07 ne le sont pas** | 1,2 pixel donne 307,2 : pas exact non plus |

La caméra, le vaisseau et les tirs n'ajoutent jamais que des multiples d'un demi, la virgule fixe serait donc
*exactement* équivalente pour eux. Mais le drone avance de 1,2 pixel par trame, le tank de 0,4, et la phase du sinus
augmente de 0,07, dont aucun n'est un nombre entier de 256e : après quelques centaines de trames, un drone en virgule
fixe serait à un pixel du drone flottant de la version de référence. Faire les mêmes opérations flottantes dans le même
ordre que la version C++ donne les mêmes nombres ; c'est donc ce que fait l'assembleur, et cela rend `sin` et la visée
(une racine carrée et des divisions) triviaux. La règle est la règle habituelle : convertir aux frontières (`cif` quand
un entier entre dans un calcul, `cfi` quand il en sort vers le GPU ou un indice) et garder chaque calcul dans un seul
domaine.

## Mémoire : des réserves plutôt qu'un tas

Un programme en assembleur n'a pas de tas, donc la question « où vivent mes tirs et mes ennemis ? » se règle à la main :
**tout vit à une adresse fixe en RAM que vous avez choisie à l'assemblage.** La RAM fait 4 M mots, mis à 0 à la mise
sous tension ; la pile descend depuis le haut ; les variables vont en bas. Une *réserve* (*pool*) est un bloc de RAM assez
grand pour le plus grand nombre de choses pouvant exister à la fois, disposé par `%define`/`%assign`. « Créer » une
chose, c'est trouver un emplacement libre et le remplir ; la « détruire », c'est effacer le drapeau `ON` de
l'emplacement. Rien n'est alloué, rien n'est libéré, rien ne peut fuir, et quand une réserve est pleine, la chose n'est
tout simplement pas créée (une vague qui ne rentre pas perd ses derniers ennemis, exactement comme le dit starfall.md).

**Les adresses comptent des mots.** L'adresse `n+1` est le mot qui suit l'adresse `n`, et chaque valeur (un entier, un
flottant, un pointeur) occupe un mot. La forme `[reg+offset]` du CPU prend un décalage *constant*, d'où deux
dispositions naturelles :

```text
 structure de tableaux (tirs du joueur)        tableau d'enregistrements (ennemis)
 ------------------------------------          --------------------------
 SHOT_ON : [ ][ ][ ][ ][ ] ... (24)            DRONES + 0*E_SIZE:  [ON][X][Y][HP][FLASH][ANIM][A][B]
 SHOT_X  : [ ][ ][ ][ ][ ] ... (24)            DRONES + 1*E_SIZE:  [ON][X][Y][HP][FLASH][ANIM][A][B]
 SHOT_Y  : [ ][ ][ ][ ][ ] ... (24)            ...
 R2 = i        -> mov R0, [R2+SHOT_X]          R5 = adresse de l'enregistrement -> mov R0, [R5+E_X]
```

Un tir est un *indice* et un champ s'écrit `[R2+SHOT_X]` ; un ennemi est l'*adresse* de son enregistrement et un champ
s'écrit `[R5+E_X]`. Les enregistrements permettent de passer un seul registre à une routine (« touche cet ennemi ») et
de faire partager le même code à deux sortes d'objets. Le jeu utilise des structures de tableaux pour les tirs et des
enregistrements pour tout le reste, pour que vous puissiez comparer.

**La carte de la RAM.** Tout est dans `defs.inc`, à partir de l'adresse 0. Les bases sont chaînées avec `%assign` (qui
évalue une expression à l'assemblage : l'assembleur n'a pas d'expressions dans les opérandes,
[chapitre 6](06-preprocessor-and-macros.fr.md#définitions-et-expressions)), si bien que changer la taille d'une réserve
déplace tout ce qui suit, et que rien ne peut se chevaucher :

```asm
%define VAR_STATE       0x00        ; le STATE_* courant
%define VAR_PENDING     0x01        ; l'état vers lequel basculer au début de la trame suivante, ou STATE_NONE
%define VAR_FRAME       0x02        ; trames depuis le démarrage du programme
%define VAR_SCORE       0x03
%define VAR_LIVES       0x04
%define VAR_LEVEL       0x05        ; le niveau courant, à partir de 0
%define VAR_WON         0x06        ; pour l'écran de fin : 1 = YOU WIN, 0 = GAME OVER
%define LEVEL_RAM       0x10        ; ---- le bloc du niveau commence ici
%define VAR_CAMERA      0x10        ; flottant : x dans le monde du bord gauche de l'écran
%define VAR_SCROLL      0x11        ; flottant : vitesse de la caméra
%define VAR_PHASE       0x12
%define VAR_TIMER       0x13        ; trames avant la fin d'un niveau terminé ou perdu
%define VAR_PAUSED      0x14
%define VAR_MAP         0x15        ; adresse de la carte de tuiles courante
%define VAR_LEVELPTR    0x16        ; adresse du descripteur du niveau courant
%define VAR_WAVEPTR     0x17        ; adresse de la prochaine vague pas encore lancée
%define VAR_SHIP_X      0x18        ; flottant, coordonnées du monde
%define VAR_SHIP_Y      0x19        ; flottant
%define VAR_SHIP_ALIVE  0x1A
%define VAR_SHIP_CD     0x1B        ; trames avant que le canon soit prêt
%define VAR_SHIP_PROT   0x1C        ; trames de protection restantes
%define VAR_SHIP_ANIM   0x1D        ; compteur d'images de la flamme
; Tirs : une structure de tableaux. Le tir i est SHOT_ON[i], SHOT_X[i], SHOT_Y[i].
%assign SHOT_ON         0x20
%assign SHOT_X          SHOT_ON + MAX_SHOTS
%assign SHOT_Y          SHOT_X + MAX_SHOTS
; Les ennemis : des tableaux d'enregistrements. Les tanks d'abord, puis les drones (l'ordre de mise à jour et de dessin).
%assign TANKS           SHOT_Y + MAX_SHOTS
%assign TANKS_END       TANKS + MAX_TANKS * E_SIZE
%assign DRONES          TANKS_END
%assign DRONES_END      DRONES + MAX_DRONES * E_SIZE
%assign ESHOTS          DRONES_END
%assign ESHOTS_END      ESHOTS + MAX_ESHOTS * ES_SIZE
%assign BLASTS          ESHOTS_END
%assign BLASTS_END      BLASTS + MAX_BLASTS * BL_SIZE
%assign LEVEL_RAM_END   BLASTS_END
%assign LEVEL_RAM_LEN   LEVEL_RAM_END - LEVEL_RAM
```

**Pourquoi commencer un niveau revient à réinitialiser la RAM.** Il y a deux groupes de variables. Le premier (état,
score, vies, numéro de niveau) vit aussi longtemps que le programme. Le second, de `LEVEL_RAM` à `LEVEL_RAM_END`, est
*tout ce que possède un niveau* : caméra, phase, minuteur, vaisseau, toutes les réserves, le curseur dans la table des
vagues. Pour commencer un niveau, on efface ce bloc et on remet les quelques valeurs qui ne sont pas nulles. Le bloc est
contigu, c'est donc un seul `sets` (un `memset` matériel), et comme un emplacement est libre quand son mot `ON` vaut 0,
effacer une réserve la *vide*. Pas de parcours, pas de libération, pas de bogue du genre « oublié de réinitialiser un
truc » tant que le nouvel état vit dans le bloc.

## Étape 1 : deux textures, et des régions tirées d'une table

Deux fichiers PNG, deux directives `%texture` ([chapitre 5](05-build-pipeline.fr.md#les-directives-de-cartouche)) :

```asm
%include "../../lib/hw.inc"
%include <v32as.inc>
%title   "Starfall"
%version 1.0
%texture TEX_SHEET    "../assets/sheet.png"
%texture TEX_BACKDROP "../assets/backdrop.png"
```

(Dans `steps/`, les chemins remontent d'un niveau de plus ; dans le programme terminé, ce sont `../lib/hw.inc` et
`assets/...`.) Un point qui compte pour la suite du chapitre : **les numéros de région appartiennent à une texture**. La
région 1 de `TEX_SHEET` est la tuile d'herbe ; la région 1 de `TEX_BACKDROP` est le champ d'étoiles.

Les graphismes sont générés par `make_assets.py`, avec le même code de dessin que la version C++, les PNG sont donc
identiques. Le script écrit aussi le *côté assembleur* de la disposition, pour que les images et le code ne puissent pas
diverger : `layout.inc` contient les noms des numéros de région (`REG_GRASS` 1, `REG_SHIP0` 4, `REG_TANK0` 9,
`REG_SHOT` 11, `REG_ENEMYSHOT` 12, `REG_BOOM0` 13, `REG_LIFE` 18...) et `regions.inc` la table, sept mots par région :
id, x, y, largeur, hauteur et le **point d'ancrage** (relatif au coin de la région). Les sprites ont leur point
d'ancrage au centre, donc un dessin en `(x, y)` y place le *centre* ; les tuiles l'ont au coin supérieur gauche :

```asm
_sheet_regions:
    integer  1,   0,   0,  40,  40,   0,   0    ; Grass
    integer  2,  40,   0,  40,  40,   0,   0    ; Dirt
    integer  3,  80,   0,  40,  40,   0,   0    ; Rock
    integer  4,   0,  40,  40,  24,  20,  12    ; Ship0
    integer  5,  40,  40,  40,  24,  20,  12    ; Ship1
    integer  6,  80,  40,  40,  24,  20,  12    ; Ship2
    integer  7,   0,  64,  28,  28,  14,  14    ; Drone0
    integer  8,  28,  64,  28,  28,  14,  14    ; Drone1
    integer  9,   0,  96,  40,  32,  20,  16    ; Tank0
    integer 10,  40,  96,  40,  32,  20,  16    ; Tank1
    integer 11, 128,  40,  12,   4,   6,   2    ; Shot
    integer 12, 128,  48,   8,   8,   4,   4    ; EnemyShot
    integer 13,   0, 128,  32,  32,  16,  16    ; Boom0
    integer 14,  32, 128,  32,  32,  16,  16    ; Boom1
    integer 15,  64, 128,  32,  32,  16,  16    ; Boom2
    integer 16,  96, 128,  32,  32,  16,  16    ; Boom3
    integer 17, 128, 128,  32,  32,  16,  16    ; Boom4
    integer 18, 160,  40,  20,  12,  10,   6    ; Life
    integer  0
```

Une seule routine parcourt une table :

```asm
; video.asm : régions, fond en parallaxe, sol et consultations de la carte de tuiles
; ---------------------------------------------------------------------------
; _define_regions : définit les régions de la texture SÉLECTIONNÉE à partir d'une table. R0 = la
; table : des groupes de sept mots (id, x, y, largeur, hauteur, ancrage x, ancrage y), terminés par
; un id à 0. La table donne largeur et hauteur, comme un graphiste ; le GPU veut le coin
; inclus (x + largeur - 1) et un point d'ancrage en coordonnées de TEXTURE (le coin
; plus le décalage de la table). Préserve tous les registres.
; ---------------------------------------------------------------------------
_define_regions:
    PUSHALL R0, R1, R2, R3, R4
.next:
    mov   R1, [R0]                  ; id : 0 termine la table
    jf    R1, .done
    out   GPU_SelectedRegion, R1
    mov   R2, [R0+1]                ; x
    mov   R3, [R0+2]                ; y
    out   GPU_RegionMinX, R2
    out   GPU_RegionMinY, R3
    mov   R1, [R0+3]
    iadd  R1, R2
    isub  R1, 1                     ; max x = x + largeur - 1
    out   GPU_RegionMaxX, R1
    mov   R1, [R0+4]
    iadd  R1, R3
    isub  R1, 1                     ; max y = y + hauteur - 1
    out   GPU_RegionMaxY, R1
    mov   R4, [R0+5]
    iadd  R2, R4
    out   GPU_RegionHotspotX, R2    ; ancrage = coin + décalage
    mov   R4, [R0+6]
    iadd  R3, R4
    out   GPU_RegionHotspotY, R3
    iadd  R0, 7
    jmp   .next
.done:
    POPALL R0, R1, R2, R3, R4
    ret
```

`[R0+1]` ... `[R0+6]` lisent les champs du groupe courant : le registre est l'adresse, le décalage est le champ. La
routine dit ce qu'elle reçoit et qu'elle préserve tout, avec `PUSHALL`/`POPALL` de `v32as.inc` (la
[convention de registres](04-assembly-essentials.fr.md#une-convention-pour-les-registres)) ; `.next` et `.done` sont des étiquettes
*locales*.

```asm
; _init : définit toutes les régions des deux textures ; la manette 0 est la seule que nous lisons.
_init:
    push  R0
    SELECT_TEXTURE TEX_SHEET
    mov   R0, _sheet_regions
    call  _define_regions
    SELECT_TEXTURE TEX_BACKDROP
    mov   R0, _backdrop_regions
    call  _define_regions
    SELECT_PAD 0
    pop   R0
    ret
```

Le programme de l'étape 1 dessine chaque sprite une fois, pour prouver que la table est juste :

```asm
; _draw_scene : quelques sprites immobiles, pour prouver que les régions sont justes
_draw_scene:
    SELECT_TEXTURE TEX_BACKDROP
    SELECT_REGION REG_STARS
    DRAW  0, 0
    SELECT_REGION REG_MOUNTAINS
    DRAW  0, 220
    SELECT_TEXTURE TEX_SHEET
    SELECT_REGION REG_SHIP0
    DRAW  100, 150
    SELECT_REGION REG_DRONE0
    DRAW  400, 120
    SELECT_REGION REG_TANK0
    DRAW  480, 200
    SELECT_REGION REG_SHOT
    DRAW  200, 160
    SELECT_REGION REG_ENEMYSHOT
    DRAW  300, 100
    SELECT_REGION REG_BOOM2
    DRAW  520, 80
    SELECT_REGION REG_LIFE
    DRAW  100, 40
    ret
```

**Vous devriez maintenant voir** un ciel étoilé avec une lune, des montagnes, et un vaisseau, un drone, un tank, deux
tirs, une image d'explosion et une icône de vie, immobiles.

```sh
$ cd examples/scroller/steps
$ v32as --build-scripts -o obj/step1-regions.vbin step1-regions.asm && ./Make.sh
$ v32sim -B StandardBios.v32 bin/step1-regions.v32
```

## Étape 2 : une caméra et des couches de parallaxe

La parallaxe est l'illusion de profondeur que l'on obtient quand les choses lointaines bougent plus lentement que les
choses proches. Les étoiles se déplacent à **0,1** fois la vitesse de la caméra, les montagnes à **0,35**, et (à partir
de l'étape 3) le sol à pleine vitesse. La caméra est un flottant en RAM, `VAR_CAMERA` : une lecture s'écrit
`mov R0, [VAR_CAMERA]`, une écriture `mov [VAR_CAMERA], R0` (il n'y a pas de « stocker un immédiat » : passez par un
registre). Chaque couche est une image exactement aussi large que l'écran, dessinée en `-offset` et, quand
`offset > 0`, à nouveau en `640 - offset`, où `offset = (int)(camera * factor) mod 640` :

```text
   écran :  |<----- 640 ----->|
            [ copie A, décalée de -o ][ la copie B commence en 640 - o ]
```

```asm
; ---------------------------------------------------------------------------
; _draw_layer : une couche de parallaxe. R0 = région, R1 = y (entier), R2 = facteur (flottant) :
; la couche se déplace à cette fraction de la vitesse de la caméra. Elle fait 640 de large et se
; répète : dessinée en -offset et, quand offset > 0, à nouveau en 640 - offset, où
; offset = (int)(camera * factor) mod 640. Préserve tous les registres.
; ---------------------------------------------------------------------------
_draw_layer:
    PUSHALL R3, R4
    out   GPU_SelectedRegion, R0
    mov   R3, [VAR_CAMERA]
    fmul  R3, R2
    cfi   R3                        ; la troncature de (int)(camera * factor)
    imod  R3, SCREEN_W              ; R3 = de combien cette couche a glissé
    mov   R4, R3
    NEG   R4
    DRAW  R4, R1                    ; l'image, décalée vers la gauche
    jf    R3, .done
    iadd  R4, SCREEN_W
    DRAW  R4, R1                    ; sa répétition comble le trou à droite
.done:
    POPALL R3, R4
    ret
```

* `fmul R3, R2` multiplie la caméra par le facteur flottant, `cfi` tronque le résultat (le `(int)` de la référence), et
  `imod` le ramène entre 0 et 639. Un dessin en partie hors de l'écran ne pose pas de problème, le GPU le découpe.
* `mov R2, 0.1` charge un *immédiat* flottant (un motif binaire : `mov` ne convertit pas).

```asm
; _draw_background : les étoiles (y du haut = 0, 0,1 de la caméra), puis les montagnes
; (y du haut = 220, 0,35). Laisse la texture de la planche sélectionnée. Préserve tous les registres.
_draw_background:
    PUSHALL R0, R1, R2
    SELECT_TEXTURE TEX_BACKDROP
    mov   R0, REG_STARS
    mov   R1, 0
    mov   R2, 0.1
    call  _draw_layer
    mov   R0, REG_MOUNTAINS
    mov   R1, 220
    mov   R2, 0.35
    call  _draw_layer
    SELECT_TEXTURE TEX_SHEET
    POPALL R0, R1, R2
    ret
```

La caméra se déplace dans `_world_update`, qui pour l'instant tient en trois lignes :

```asm
_world_update:
    PUSHALL R0, R1
    mov   R0, [VAR_CAMERA]
    mov   R1, [VAR_SCROLL]
    fadd  R0, R1
    mov   [VAR_CAMERA], R0
.things:
    POPALL R0, R1
    ret
```

**Vous devriez maintenant voir** les étoiles dériver lentement et les montagnes plus vite, sans fin.

> [!NOTE]
> Il n'y a pas de `CLEAR` dans l'état de jeu. La couche du fond est opaque et couvre tout l'écran, chaque pixel est donc
> réécrit de toute façon, et un effacement n'est pas gratuit : il consomme la moitié d'un écran du budget de pixels du
> GPU. (L'écran de fin, qui n'a pas de fond, efface *bien*. Une version du jeu terminé qui efface au début de chaque
> trame de jeu produit une capture d'écran identique à l'octet près.)

### Ce que coûte une couche

Le GPU peut dessiner l'équivalent de 9 écrans de pixels par trame (2 073 600), et un dessin est facturé à la **taille de
sa région, bornée à l'écran, qu'il soit visible ou non**. Les étoiles font 640 x 360 et sont dessinées deux fois (une
seule quand le décalage vaut 0), les montagnes 640 x 140 : v32sim mesure l'étape 2 à **30,9 % du budget GPU** et 0,03 %
du CPU avant qu'un seul sprite ne soit dessiné ([Mesurer le budget d'une trame](#mesurer-le-budget-dune-trame)). Sur
Vircon32, c'est le budget de pixels du GPU qui s'épuise, pas les cycles.

## Étape 3 : le terrain à partir d'une carte de tuiles

Le sol et le plafond de la caverne sont des tuiles de 40 x 40. Une **carte de tuiles** est une grille de nombres, un par
case. La nôtre est un fichier binaire par niveau, écrit par `make_assets.py` et lu par `datafile` : des **mots** de
32 bits petit-boutistes, rangée par rangée, **un mot par tuile**, sans en-tête
([chapitre 14](14-data-tilemaps-and-saves.fr.md#cartes-de-tuiles)). Le numéro de tuile est le **numéro de région** : 1 herbe,
2 terre, 3 roche, et **0 veut dire rien ici**. Le fichier ne dit pas quelle est la taille de la carte ; c'est
`defs.inc` qui le dit (`MAP_COLS`, `MAP_ROWS`) :

```asm
    jmp   _main

_terrain1:
    datafile "../assets/terrain1.bin"
```

Le CPU démarre au premier mot de la cartouche et la carte est une donnée, d'où le `jmp _main` en premier. `datafile`
place les mots du fichier dans la ROM à cette étiquette, et **la ROM est lisible** : `mov R0, [R1]` avec `R1` pointant
dans la carte lit une tuile (y écrire déclencherait `InvalidMemoryWrite`, et la carte ne change jamais). La même carte
telle que la voit le générateur, en caractères (`.` vide, `=` herbe, `#` terre, `R` roche), est ce que
[starfall.md](../starfall.fr.md) appelle le terrain ; les mots sont `0 1 2 3` dans cet ordre.

### Dessiner les tuiles visibles

```asm
; ---------------------------------------------------------------------------
; _draw_ground : les tuiles des colonnes à l'écran : première = caméra / 40, et 17 colonnes
; (16 remplissent l'écran, la dernière comble le trou quand la caméra est au milieu d'une tuile),
; jamais au-delà de la dernière colonne. Une colonne se parcourt de haut en bas en ajoutant la
; largeur de la carte à un pointeur ; une tuile vide (0) ne coûte aucune commande GPU.
; Préserve tous les registres.
; ---------------------------------------------------------------------------
_draw_ground:
    PUSHALL R0, R1, R2, R3, R4, R5, R6
    mov   R6, [VAR_CAMERA]
    cfi   R6                        ; R6 = caméra en pixels entiers
    mov   R0, R6
    idiv  R0, TILE                  ; R0 = première colonne
    mov   R1, R0
    imul  R1, TILE
    isub  R1, R6                    ; R1 = x écran de cette colonne (0 ou un peu moins)
    mov   R2, 17                    ; R2 = colonnes restant à dessiner
    mov   R3, [VAR_MAP]
    iadd  R3, R0                    ; R3 = adresse de la rangée 0 de cette colonne
.column:
    mov   R4, R0
    ige   R4, MAP_COLS
    jt    R4, .done                 ; ne jamais lire au-delà du bord droit de la carte
    mov   R4, R3                    ; R4 descend le long de la colonne
    mov   R5, 0                     ; R5 = y écran
.tile:
    mov   R6, [R4]                  ; le numéro de tuile est le numéro de région
    jf    R6, .empty
    out   GPU_SelectedRegion, R6
    out   GPU_DrawingPointX, R1
    out   GPU_DrawingPointY, R5
    out   GPU_Command, GPUCommand_DrawRegion
.empty:
    iadd  R4, MAP_COLS              ; la rangée suivante : une largeur de carte plus loin
    iadd  R5, TILE
    mov   R6, R5
    ilt   R6, 360
    jt    R6, .tile
    iadd  R1, TILE
    iadd  R0, 1
    iadd  R3, 1
    isub  R2, 1
    jt    R2, .column
.done:
    POPALL R0, R1, R2, R3, R4, R5, R6
    ret
```

* `first = camera / 40` est la première colonne au moins en partie à l'écran, et `first * 40 - camera` est le x écran
  de son bord gauche, entre -39 et 0 : ce décalage donne un défilement au pixel près sur une grille grossière.
* **17 colonnes, pas 16** : quand la caméra est au milieu d'une tuile, une de plus comble le trou à droite.
* La boucle interne fait descendre un **pointeur** le long de la colonne : la case du dessous est *une largeur de carte
  plus loin*.
* `jf R6, .empty` saute la tuile 0 : une case vide ne coûte aucune commande GPU.

La caméra s'arrête désormais à la fin de la carte, à 3 360 (une constante flottante, `END_X`) :

```asm
_world_update:
    PUSHALL R0, R1
    mov   R0, [VAR_CAMERA]
    mov   R1, R0
    flt   R1, END_X
    jf    R1, .at_end
    mov   R1, [VAR_SCROLL]
    fadd  R0, R1
    mov   [VAR_CAMERA], R0
    jmp   .things
.at_end:
    mov   R0, END_X
    mov   [VAR_CAMERA], R0            ; la caméra s'arrête à la fin de la carte ...
.things:
    POPALL R0, R1
    ret
```

### Consulter une tuile

Le sol, les tirs et le vaisseau posent tous la même question, « qu'y a-t-il à cette position du monde ? » :

```asm
; ---------------------------------------------------------------------------
; _tile_at : R0 = colonne, R1 = rangée (entiers) -> R0 = le numéro de tuile, 0 pour une case
; vide et pour tout ce qui est hors de la carte. Préserve tout sauf R0.
; ---------------------------------------------------------------------------
_tile_at:
    push  R1
    push  R2
    mov   R2, R0
    ilt   R2, 0
    jt    R2, .none
    mov   R2, R0
    ige   R2, MAP_COLS
    jt    R2, .none
    mov   R2, R1
    ilt   R2, 0
    jt    R2, .none
    mov   R2, R1
    ige   R2, MAP_ROWS
    jt    R2, .none
    imul  R1, MAP_COLS              ; indice = rangée * largeur + colonne
    iadd  R1, R0
    mov   R2, [VAR_MAP]
    iadd  R1, R2
    mov   R0, [R1]                  ; la ROM est lisible : voilà la consultation
    jmp   .finish
.none:
    mov   R0, 0
.finish:
    pop   R2
    pop   R1
    ret
```

```asm
; ---------------------------------------------------------------------------
; _solid_at : la tuile à une position du MONDE. R0 = x, R1 = y (flottants) -> R0 = le numéro
; de tuile, 0 si vide ou hors de la carte. La case est (int)x / 40 et (int)y / 40 : la
; conversion et la division tronquent toutes deux vers zéro, comme dans la version C++.
; Préserve tout sauf R0.
; ---------------------------------------------------------------------------
_solid_at:
    push  R1
    cfi   R0
    idiv  R0, TILE
    cfi   R1
    idiv  R1, TILE
    call  _tile_at
    pop   R1
    ret
```

La case est `(int)x / 40`, `(int)y / 40` : `cfi` tronque un flottant vers zéro, et `idiv` tronque aussi vers zéro, ce
sont donc exactement les opérations de la version C++ (une position juste à gauche de la carte, `-5 / 40`, est la
colonne 0, pas -1 : la référence fait de même, et rien dans le jeu n'y arrive).

**Vous devriez maintenant voir** un sol herbeux défiler en bas et un plafond rocheux sur certaines portions, défilant
jusqu'à la fin de la carte puis s'arrêtant.

## Étape 4 : le vaisseau

Un vaisseau que vous dirigez, avec une flamme animée, qui ne peut pas quitter l'écran et perd une vie s'il touche le
sol. Le vaisseau est en coordonnées du monde, en flottants, et il **suit la caméra** : à chaque trame, il se déplace de
la vitesse de défilement plus 3 pixels dans la direction de la croix, puis il est borné à `[camera + 24, camera + 616]`
sur `[20, 340]`.

```asm
; ---------------------------------------------------------------------------
; _ship_update : se déplacer, rester dans l'écran, animer la flamme, tirer, décompter la
; protection. Préserve tous les registres.
; ---------------------------------------------------------------------------
_ship_update:
    PUSHALL R0, R1, R2, R3, R4
    mov   R0, [VAR_SHIP_ALIVE]
    jf    R0, .done
    HELD  R0, INP_GamepadRight      ; dx = droite - gauche : -1, 0 ou 1
    HELD  R1, INP_GamepadLeft
    isub  R0, R1
    cif   R0
    fmul  R0, 3.0                   ; la vitesse propre du vaisseau : 3 pixels par trame
    mov   R1, [VAR_SCROLL]
    fadd  R1, R0                    ; défilement + dx * 3
    mov   R2, [VAR_SHIP_X]
    fadd  R2, R1
    HELD  R0, INP_GamepadDown       ; dy = bas - haut (y croît vers le bas)
    HELD  R1, INP_GamepadUp
    isub  R0, R1
    cif   R0
    fmul  R0, 3.0
    mov   R3, [VAR_SHIP_Y]
    fadd  R3, R0
    mov   R4, [VAR_CAMERA]          ; le garder à l'écran : x dans [camera + 24, camera + 616]
    fadd  R4, 24.0
    fmax  R2, R4
    mov   R4, [VAR_CAMERA]
    fadd  R4, 640.0
    fsub  R4, 24.0
    fmin  R2, R4
    fmax  R3, 20.0                  ; et y dans [20, 340]
    fmin  R3, 340.0
    mov   [VAR_SHIP_X], R2
    mov   [VAR_SHIP_Y], R3
    mov   R0, [VAR_SHIP_ANIM]       ; la flamme : 3 images de 4 tics, en boucle
    iadd  R0, 1
    mov   R1, R0
    ige   R1, 12
    jf    R1, .anim_ok
    mov   R0, 0
.anim_ok:
    mov   [VAR_SHIP_ANIM], R0
    mov   R0, [VAR_SHIP_CD]
    jf    R0, .cooled
    isub  R0, 1
    mov   [VAR_SHIP_CD], R0
.cooled:
    jt    R0, .protect              ; le canon refroidit encore
    HELD  R0, INP_GamepadButtonA    ; maintenu, pas pressé : maintenir A, c'est le tir automatique
    jf    R0, .protect
    mov   R0, R2                    ; le tir part du nez, 24 pixels devant
    fadd  R0, 24.0
    mov   R1, R3
    call  _fire_shot                ; (quand la réserve est pleine, pas de tir, mais ...)
    mov   R0, FIRE_DELAY
    mov   [VAR_SHIP_CD], R0
    SFX   SND_SHOOT, 0.35           ; ... le son et le temps de recharge ont lieu quand même
.protect:
    mov   R0, [VAR_SHIP_PROT]
    jf    R0, .done
    isub  R0, 1
    mov   [VAR_SHIP_PROT], R0
.done:
    POPALL R0, R1, R2, R3, R4
    ret
```

* `HELD R0, INP_GamepadRight` (de `hw.inc`) lit le bouton et laisse **0 ou 1** ; `right - left` vaut -1, 0 ou 1, `cif`
  en fait un flottant, et `fmul` par 3.0 donne le pas. Aucun branchement.
* `fmax` et `fmin` font le bornage : `x = fmax(x, lo)` puis `fmin(x, hi)`.
* La flamme est un compteur de 0 à 11 : trois images de quatre tics, la région est donc `REG_SHIP0 + anim / 4`.
* Le canon : `HELD`, pas `PRESSED` : maintenir A donne le tir automatique, limité par le temps de recharge (7 trames).
  Quand la réserve de tirs est pleine, il n'y a pas de tir, mais le temps de recharge et le son ont quand même lieu,
  comme dans la référence.

**Protection.** Après chaque coup reçu, le vaisseau est protégé pendant 120 trames et **clignote** :

```asm
; ---------------------------------------------------------------------------
; _ship_draw : trois images de flamme de 4 tics. Pendant la protection, le vaisseau n'est dessiné
; que quand (protection / 4) est pair : il clignote. Préserve tous les registres.
; ---------------------------------------------------------------------------
_ship_draw:
    PUSHALL R0, R1, R2
    mov   R0, [VAR_SHIP_ALIVE]
    jf    R0, .done
    mov   R0, [VAR_SHIP_PROT]
    idiv  R0, 4
    and   R0, 1
    jt    R0, .done                 ; un groupe impair de 4 trames : caché (0 est toujours affiché)
    mov   R0, [VAR_SHIP_ANIM]
    idiv  R0, 4
    iadd  R0, REG_SHIP0
    out   GPU_SelectedRegion, R0
    mov   R0, [VAR_SHIP_X]
    call  _to_screen
    mov   R1, [VAR_SHIP_Y]
    cfi   R1
    DRAW  R0, R1
.done:
    POPALL R0, R1, R2
    ret
```

`(protection / 4) and 1` vaut 1 un groupe de quatre trames sur deux : un test de bit avec le `and` bit à bit.

**Collision avec le terrain.** Le vaisseau est touché quand l'un de cinq points se trouve dans une tuile solide :
`(x+18, y)`, `(x-18, y-8)`, `(x-18, y+8)`, `(x, y+11)`, `(x, y-11)` :

```asm
; _ship_in_terrain : l'un des cinq points du vaisseau est-il sur une tuile solide ? (x+18, y), (x-18, y-8),
; (x-18, y+8), (x, y+11), (x, y-11) -> R0 = 1 ou 0. Préserve tout sauf R0.
_ship_in_terrain:
    PUSHALL R1, R2, R3
    mov   R2, [VAR_SHIP_X]
    mov   R3, [VAR_SHIP_Y]
    mov   R0, R2
    fadd  R0, 18.0
    mov   R1, R3
    call  _solid_at
    jt    R0, .hit
    mov   R0, R2
    fsub  R0, 18.0
    mov   R1, R3
    fsub  R1, 8.0
    call  _solid_at
    jt    R0, .hit
    mov   R0, R2
    fsub  R0, 18.0
    mov   R1, R3
    fadd  R1, 8.0
    call  _solid_at
    jt    R0, .hit
    mov   R0, R2
    mov   R1, R3
    fadd  R1, 11.0
    call  _solid_at
    jt    R0, .hit
    mov   R0, R2
    mov   R1, R3
    fsub  R1, 11.0
    call  _solid_at
    jt    R0, .hit
    mov   R0, 0
    jmp   .finish
.hit:
    mov   R0, 1
.finish:
    POPALL R1, R2, R3
    ret
```

```asm
; ---------------------------------------------------------------------------
; _ship_hit : rien ne se passe si le vaisseau est protégé ou disparu. Sinon : une explosion sur
; le vaisseau, le son de dégât, une vie de moins. S'il n'en reste plus, le vaisseau disparaît et le
; niveau est perdu (l'écran de fin suit au bout de 150 trames) ; sinon le vaisseau repart
; 100 pixels après la caméra, protégé. Préserve tous les registres.
; ---------------------------------------------------------------------------
_ship_hit:
    PUSHALL R0, R1
    mov   R0, [VAR_SHIP_ALIVE]
    jf    R0, .done
    mov   R0, [VAR_SHIP_PROT]
    jt    R0, .done
    mov   R0, [VAR_SHIP_X]
    mov   R1, [VAR_SHIP_Y]
    call  _explode
    SFX   SND_HURT, 0.8
    mov   R0, [VAR_LIVES]
    isub  R0, 1
    mov   [VAR_LIVES], R0
    igt   R0, 0
    jt    R0, .respawn
    mov   R0, 0
    mov   [VAR_SHIP_ALIVE], R0
    mov   R0, PHASE_LOST
    mov   [VAR_PHASE], R0
    mov   R0, LOST_TIME
    mov   [VAR_TIMER], R0
    jmp   .done
.respawn:
    call  _ship_spawn_start
.done:
    POPALL R0, R1
    ret
```

Un coup ne fait rien si le vaisseau est protégé ou disparu. Sinon, il coûte une vie ; la dernière vie termine le niveau
(`PHASE_LOST`, un minuteur de 150 trames) ; sinon, le vaisseau repart 100 pixels après la caméra, protégé. (À partir de
l'étape 6, il y a aussi une explosion ; à partir de l'étape 8, le son de dégât.)

**Vous devriez maintenant voir** votre vaisseau animé voler au-dessus de la scène qui défile. Foncez dans le sol : il
réapparaît en clignotant à son point de départ.

## Étape 5 : les tirs, une structure de tableaux

Le vaisseau tire quand A est maintenu, au plus une fois toutes les 7 trames. Un tir a besoin d'une position et d'un
drapeau « utilisé » ; il y en a au plus 24, sous la forme de trois tableaux parallèles (`SHOT_ON`, `SHOT_X`, `SHOT_Y`,
la disposition du [plan mémoire](#mémoire--des-réserves-plutôt-quun-tas)). Tirer, c'est chercher linéairement un emplacement
libre :

```asm
; _fire_shot : R0 = x, R1 = y (flottants) : prend un emplacement libre. Ne fait rien quand la
; réserve est pleine. Préserve tous les registres.
_fire_shot:
    PUSHALL R2, R3
    mov   R2, 0                     ; R2 = indice d'emplacement
.search:
    mov   R3, [R2+SHOT_ON]
    jf    R3, .found                ; un emplacement libre
    iadd  R2, 1
    mov   R3, R2
    ilt   R3, MAX_SHOTS
    jt    R3, .search
    jmp   .done                     ; la réserve est pleine : pas de tir
.found:
    mov   R3, 1
    mov   [R2+SHOT_ON], R3
    mov   [R2+SHOT_X], R0
    mov   [R2+SHOT_Y], R1
.done:
    POPALL R2, R3
    ret
```

La boucle a la forme que vous verrez dans toutes les routines de réserve : *indice, test, incrément, comparaison à la
taille, retour en arrière* ; `ilt R3, MAX_SHOTS` laisse 1 ou 0 pour `jt`. Un tir avance de `7 + scroll` par trame (il
va donc plus vite que l'écran) et meurt au-delà du bord droit ou quand son centre est dans une tuile solide :

```asm
; _update_shots : un tir avance de 7 + la vitesse de défilement (il va donc plus vite que l'écran) et
; meurt au-delà du bord droit (caméra + 640 + 20) ou quand son centre est dans une tuile solide.
; Préserve tous les registres.
_update_shots:
    PUSHALL R0, R1, R2, R3, R4
    mov   R3, [VAR_SCROLL]
    fadd  R3, 7.0                   ; 7 + défilement : la distance parcourue par un tir à chaque trame
    mov   R4, [VAR_CAMERA]
    fadd  R4, 660.0                 ; le bord droit plus 20 (exact en flottant)
    mov   R2, 0
.next:
    mov   R0, [R2+SHOT_ON]
    jf    R0, .skip
    mov   R0, [R2+SHOT_X]
    fadd  R0, R3
    mov   [R2+SHOT_X], R0
    mov   R1, R0
    fgt   R1, R4
    jt    R1, .free
    mov   R1, [R2+SHOT_Y]
    call  _solid_at
    jf    R0, .skip
.free:
    mov   R0, 0
    mov   [R2+SHOT_ON], R0          ; libérer un emplacement, c'est effacer son drapeau
.skip:
    iadd  R2, 1
    mov   R0, R2
    ilt   R0, MAX_SHOTS
    jt    R0, .next
    POPALL R0, R1, R2, R3, R4
    ret
```

**Libérer un emplacement, c'est effacer son mot `ON`.** Rien d'autre ; les vieux `X` et `Y` sont ignorés jusqu'à ce que
l'emplacement soit repris. Le dessin parcourt la réserve et ne demande au GPU que ce qui peut être vu ; `_sees` est le
test « une chose centrée en `x`, de `half` pixels de large de chaque côté, est-elle à l'écran ? » :

```asm
; ---------------------------------------------------------------------------
; _sees : quelque chose centré au x monde est-il à l'écran ? R0 = x, R1 = la moitié de sa largeur
; (flottants) -> R0 = 1 ou 0 :  x + half > camera  et  x - half < camera + 640.
; Préserve tout sauf R0.
; ---------------------------------------------------------------------------
_sees:
    PUSHALL R1, R2, R3
    mov   R2, [VAR_CAMERA]
    mov   R3, R0
    fadd  R3, R1
    fgt   R3, R2
    fsub  R0, R1
    fadd  R2, 640.0
    flt   R0, R2
    and   R0, R3
    POPALL R1, R2, R3
    ret
```

**Le GPU facture les dessins hors de l'écran**, ne lui en demandez donc jamais un dont vous pouvez prouver qu'il est
invisible : une comparaison et un saut coûtent moins cher que les pixels.

```asm
; _draw_shots : dessine les tirs actifs qui sont à l'écran. Préserve tous les registres.
_draw_shots:
    PUSHALL R0, R1, R2, R3
    SELECT_REGION REG_SHOT
    mov   R2, 0
.next:
    mov   R0, [R2+SHOT_ON]
    jf    R0, .skip
    mov   R0, [R2+SHOT_X]
    mov   R1, 10.0                  ; la moitié de sa largeur (6) plus 4
    call  _sees
    jf    R0, .skip
    mov   R0, [R2+SHOT_X]
    call  _to_screen
    mov   R1, [R2+SHOT_Y]
    cfi   R1
    DRAW  R0, R1
.skip:
    iadd  R2, 1
    mov   R0, R2
    ilt   R0, MAX_SHOTS
    jt    R0, .next
    POPALL R0, R1, R2, R3
    ret

; ---------------------------------------------------------------------------
; Tirs ennemis : un tableau d'enregistrements de ES_SIZE mots (ES_ON, ES_X, ES_Y, ES_VX, ES_VY).
; Un tir ennemi est l'ADRESSE de son enregistrement et un champ s'écrit [R5+ES_X].
; ---------------------------------------------------------------------------
```

**Vous devriez maintenant voir** un flot de tirs jaunes quitter le vaisseau tant que A est maintenu, et disparaître au
bord droit ou dans le terrain.

## Étape 6 : vagues, drones et collisions

### Enregistrements et sortes

Un drone a plus de champs qu'un tir, chacun manipulé avec les autres, donc les ennemis forment un tableau
d'**enregistrements** de `E_SIZE` mots. Drones et tanks partagent l'enregistrement (un drone utilise `E_A` pour la
hauteur autour de laquelle il ondule, un tank pour son compteur de rechargement) et ont chacun leur réserve : les tanks
d'abord, puis les drones, ce qui est l'ordre de mise à jour et de dessin. Ce qui diffère *d'une sorte à l'autre* et dont
le code commun a besoin est un **descripteur** en ROM, un par sorte : la moitié de la boîte de collision (flottants),
les points de vie, le score, la première région d'animation, les tics par image, et l'emplacement de sa réserve :

```asm
_kind_drone:
    float   13.0, 12.0
    integer 2, 100, REG_DRONE0, DRONE_TICKS
    float   40.0
    integer DRONES, DRONES_END
_kind_tank:
    float   19.0, 15.0
    integer 5, 250, REG_TANK0, TANK_TICKS
    float   60.0
    integer TANKS, TANKS_END
```

Les routines de collision reçoivent la *sorte* dans un registre et trouvent tout le reste (demi-tailles, points,
bornes de la réserve) à travers elle, comme un objet garde un pointeur vers sa classe.

### La table des vagues

*Quand* chaque ennemi apparaît-il ? Une **table de vagues** : une liste triée par x de `(x, kind, count, y, gap)`, écrite
par `make_assets.py` sous forme de source assembleur avec une macro :

```asm
%macro WAVE 5
    integer %1, %2, %3, %4, %5
%endmacro
%macro WAVE_END 0
    integer -1, 0, 0, 0, 0
%endmacro
%include "assets/levels.inc"
```

```asm
_waves1:
    WAVE  700, KIND_DRONE, 4, 150,  50
    WAVE 1000, KIND_DRONE, 3, 120,  60
    WAVE 1150, KIND_TANK, 1,   0,   0
    ...
    WAVE_END
```

(`levels.inc` contient aussi un *descripteur de niveau* par niveau : nom, carte, vitesse de défilement sous forme de
directive `float`, vagues.) La table est triée, on ne regarde donc jamais que sa prochaine entrée : `VAR_WAVEPTR`, une
**adresse** dans la ROM, pointe dessus. Une vague est due quand `camera + 640 + 60 >= x` :

```asm
; ---------------------------------------------------------------------------
; _spawn_waves : lance toutes les vagues dues. Une vague est  x, kind, count, y, gap  et la
; table est triée par x, on ne regarde donc jamais que la suivante (VAR_WAVEPTR pointe dessus) :
; elle est due quand camera + 640 + 60 >= x. Un x à -1 termine la table. Plusieurs vagues
; peuvent partir dans la même trame. Préserve tous les registres.
; ---------------------------------------------------------------------------
_spawn_waves:
    PUSHALL R0, R1, R5
    mov   R5, [VAR_WAVEPTR]
.next:
    mov   R0, [R5]                  ; x
    mov   R1, R0
    ilt   R1, 0
    jt    R1, .done                 ; le marqueur de fin
    cif   R0
    mov   R1, [VAR_CAMERA]
    fadd  R1, 640.0
    fadd  R1, 60.0                  ; 60 pixels au-delà du bord droit de l'écran
    fge   R1, R0
    jf    R1, .done                 ; pas encore : ni rien de ce qui suit
    call  _launch_wave
    iadd  R5, WAVE_SIZE
    jmp   .next
.done:
    mov   [VAR_WAVEPTR], R5
    POPALL R0, R1, R5
    ret
```

```asm
; _launch_wave : R5 = la vague. Le premier ennemi est en x, les suivants `gap` pixels plus loin
; à droite, tous à la hauteur y ; quand la réserve n'a plus d'emplacement libre, le reste de la vague
; est sauté. Préserve tous les registres.
_launch_wave:
    PUSHALL R0, R1, R2, R3, R4, R6, R7
    mov   R6, DRONES
    mov   R7, DRONES_END
    mov   R4, [R5+1]                ; sorte
    ieq   R4, KIND_TANK
    jf    R4, .pool
    mov   R6, TANKS
    mov   R7, TANKS_END
.pool:
    mov   R3, 0                     ; R3 = i, l'ennemi de la vague en cours de lancement
.enemy:
    mov   R0, R3
    mov   R1, [R5+2]
    ige   R0, R1                    ; nombre atteint ?
    jt    R0, .done
    call  _acquire
    jf    R0, .done                 ; pas d'emplacement libre : le reste de la vague est perdu
    mov   R1, [R5+4]                ; x = x de la vague + i * gap  (entiers, puis un flottant)
    imul  R1, R3
    mov   R2, [R5]
    iadd  R1, R2
    cif   R1
    mov   R2, [R5+3]
    cif   R2                        ; y
    mov   R4, [R5+1]
    jt    R4, .tank
    call  _spawn_drone
    jmp   .launched
.tank:
    call  _spawn_tank
.launched:
    iadd  R3, 1
    jmp   .enemy
.done:
    POPALL R0, R1, R2, R3, R4, R6, R7
    ret
```

`x + i * gap` est de l'arithmétique entière, convertie en flottant seulement ensuite, comme dans la référence ; quand
`_acquire` ne trouve pas d'enregistrement libre, le reste de la vague est sauté.

### Les drones : le SIN du CPU

Un drone se déplace de 1,2 pixel vers la gauche à chaque trame et ondule : `y = base + 32 * sin(phase)`, où la phase
commence à `x * 0.02` (des voisins en ligne sont décalés) et augmente de 0,07 à chaque trame **avant** d'être utilisée :

```asm
; ---------------------------------------------------------------------------
; _update_drones : la teinte décompte, la phase du sinus augmente de 0,07 AVANT d'être utilisée,
;   x -= 1.2,   y = base + 32 * sin(phase)
; et le drone meurt sans bruit 40 pixels à gauche de la caméra. Préserve tous les registres.
; ---------------------------------------------------------------------------
_update_drones:
    PUSHALL R0, R1, R2, R5
    mov   R5, DRONES
.next:
    mov   R0, [R5+E_ON]
    jf    R0, .skip
    mov   R0, [R5+E_FLASH]
    jf    R0, .no_flash
    isub  R0, 1
    mov   [R5+E_FLASH], R0
.no_flash:
    mov   R0, [R5+E_B]              ; phase += 0.07
    fadd  R0, 0.07
    mov   [R5+E_B], R0
    sin   R0                        ; le SIN du CPU : une instruction, en radians
    fmul  R0, 32.0                  ; 32 pixels d'amplitude
    mov   R1, [R5+E_A]
    fadd  R1, R0
    mov   [R5+E_Y], R1
    mov   R0, [R5+E_X]
    fadd  R0, -1.2
    mov   [R5+E_X], R0
    mov   R1, [R5+E_ANIM]           ; 2 images de 12 tics
    iadd  R1, 1
    mov   R2, R1
    ige   R2, DRONE_ANIM_LEN
    jf    R2, .anim_ok
    mov   R1, 0
.anim_ok:
    mov   [R5+E_ANIM], R1
    mov   R1, [VAR_CAMERA]
    fsub  R1, 40.0
    flt   R0, R1
    jf    R0, .skip
    mov   R0, 0
    mov   [R5+E_ON], R0
.skip:
    iadd  R5, E_SIZE
    mov   R0, R5
    ilt   R0, DRONES_END
    jt    R0, .next
    POPALL R0, R1, R2, R5
    ret
```

`sin R0` est une seule instruction, radians en entrée comme en sortie. C'est toute la vague. (Vérifié contre le modèle
en Python à une trame du secteur 1 : le `y` des drones concorde avec `base + 32*sin(phase)` en simple précision jusqu'au
dernier chiffre.)

### Collisions

Deux boîtes se chevauchent quand `|dx| < half_w_a + half_w_b` et `|dy| < half_h_a + half_h_b`, avec des centres
flottants :

```asm
; _touches : boîte A : R0 = x, R1 = y, R2 = demi-largeur, R3 = demi-hauteur ; boîte B : R4, R5, R6, R7
; pareil (tous flottants) -> R0 = 1 ou 0. Préserve tout sauf R0.
_touches:
    PUSHALL R1, R2, R3, R4, R5, R6, R7
    fsub  R0, R4
    fabs  R0
    fadd  R2, R6
    flt   R0, R2                    ; |dx| < half_w_a + half_w_b
    fsub  R1, R5
    fabs  R1
    fadd  R3, R7
    flt   R1, R3                    ; |dy| < half_h_a + half_h_b
    and   R0, R1                    ; les comparaisons donnent 0 ou 1, donc AND veut dire « les deux »
    POPALL R1, R2, R3, R4, R5, R6, R7
    ret
```

La convention est le contrat : la boîte A dans R0 à R3, la boîte B dans R4 à R7, la réponse dans R0, rien d'autre de
touché. Les tirs contre une réserve :

```asm
; ---------------------------------------------------------------------------
; _shots_vs_pool : chaque tir actif contre chaque ennemi actif de la réserve d'une sorte (R10 = le
; descripteur de la sorte, qui dit où se trouve sa réserve). Un coup inflige 1 dégât à l'ennemi et
; consomme le tir, et un tir touche au plus un ennemi : le premier trouvé.
; Préserve tous les registres.
; ---------------------------------------------------------------------------
_shots_vs_pool:
    PUSHALL R0, R1, R2, R3, R4, R5, R6, R7, R8, R9
    mov   R8, 0                     ; R8 = indice du tir
.shot:
    mov   R0, [R8+SHOT_ON]
    jf    R0, .next_shot
    mov   R9, [R10+K_POOL]          ; R9 = enregistrement de l'ennemi
.enemy:
    mov   R0, [R9+E_ON]
    jf    R0, .next_enemy
    mov   R0, [R8+SHOT_X]           ; boîte A : le tir
    mov   R1, [R8+SHOT_Y]
    mov   R2, 6.0
    mov   R3, 2.0
    mov   R4, [R9+E_X]              ; boîte B : l'ennemi
    mov   R5, [R9+E_Y]
    mov   R6, [R10+K_HALFW]
    mov   R7, [R10+K_HALFH]
    call  _touches
    jf    R0, .next_enemy
    mov   R0, 0                     ; touché : le tir est consommé ...
    mov   [R8+SHOT_ON], R0
    mov   R0, R9                    ; ... et l'ennemi subit 1 dégât
    mov   R1, 1
    call  _enemy_hit
    jmp   .next_shot                ; ce tir n'existe plus : ne pas tester le reste
.next_enemy:
    iadd  R9, E_SIZE
    mov   R0, [R10+K_POOL_END]
    mov   R1, R9
    ilt   R1, R0
    jt    R1, .enemy
.next_shot:
    iadd  R8, 1
    mov   R0, R8
    ilt   R0, MAX_SHOTS
    jt    R0, .shot
    POPALL R0, R1, R2, R3, R4, R5, R6, R7, R8, R9
    ret
```

Un coup retire un point de vie à l'ennemi, déclenche son clignotement rouge de 4 trames, consomme le tir, et **un tir
touche au plus un ennemi** : c'est le `jmp .next_shot`. Les drones sont testés avant les tanks. À zéro point de vie, un
ennemi meurt aussitôt :

```asm
; _enemy_hit : R0 = l'enregistrement de l'ennemi, R1 = dégâts, R10 = sa sorte. Retire les points de vie,
; déclenche le clignotement rouge et, à 0 ou moins, libère l'enregistrement, le fait exploser et marque.
; Préserve tous les registres.
_enemy_hit:
    PUSHALL R0, R1, R2, R3, R4
    mov   R2, [R0+E_HP]
    isub  R2, R1
    mov   [R0+E_HP], R2
    mov   R3, FLASH_TIME
    mov   [R0+E_FLASH], R3
    igt   R2, 0
    jt    R2, .done
    mov   R3, 0
    mov   [R0+E_ON], R3
    mov   R2, R0
    mov   R0, [R2+E_X]
    mov   R1, [R2+E_Y]
    call  _explode
    mov   R3, [R10+K_POINTS]
    mov   R4, [VAR_SCORE]
    iadd  R4, R3
    mov   [VAR_SCORE], R4
.done:
    POPALL R0, R1, R2, R3, R4
    ret
```

Le drone a 2 points de vie et le tank 5. **Le vaisseau contre un ennemi** est le même test avec la boîte du vaisseau
(18 x 9) : l'autre objet subit *5 dégâts*, il meurt donc, et le vaisseau est touché (ce qui ne fait rien s'il est
protégé).

### Explosions, clignotement et HUD

Un ennemi abattu produit une **explosion** : un enregistrement de quatre mots, `BL_AGE` compte de 0 à 19, l'image est
`REG_BOOM0 + age / 4`, et à 20 l'emplacement est libéré.

```asm
; _explode : R0 = x, R1 = y (flottants) : une explosion à cet endroit, et le boum. Préserve tous les registres.
_explode:
    PUSHALL R2, R3
    mov   R2, BLASTS
.search:
    mov   R3, [R2+BL_ON]
    jf    R3, .found
    iadd  R2, BL_SIZE
    mov   R3, R2
    ilt   R3, BLASTS_END
    jt    R3, .search
    jmp   .sound                    ; pas d'emplacement libre : pas d'image, mais le son
.found:
    mov   R3, 1
    mov   [R2+BL_ON], R3
    mov   [R2+BL_X], R0
    mov   [R2+BL_Y], R1
    mov   R3, 0
    mov   [R2+BL_AGE], R3
.sound:
    SFX   SND_BOOM, 0.6
    POPALL R2, R3
    ret
```

Un ennemi touché est dessiné avec une couleur de multiplication rouge pendant 4 trames. **La couleur de multiplication
est un état du GPU qui persiste**, la routine la remet donc à blanc après le dessin qui en avait besoin (et `TINT`
utilise `R0` comme registre de travail, le code garde donc le x dans `R2`) :

```asm
; _draw_pool : R8 = premier enregistrement, R9 = fin, R10 = le descripteur de sorte. Préserve tous les registres.
_draw_pool:
    PUSHALL R0, R1, R2, R3, R8
.next:
    mov   R0, [R8+E_ON]
    jf    R0, .skip
    mov   R0, [R8+E_X]
    mov   R1, [R10+K_HALFW]
    fadd  R1, 4.0
    call  _sees
    jf    R0, .skip
    mov   R0, [R8+E_ANIM]           ; image = région + anim / tics par image
    mov   R1, [R10+K_TICKS]
    idiv  R0, R1
    mov   R1, [R10+K_REGION]
    iadd  R0, R1
    out   GPU_SelectedRegion, R0
    mov   R0, [R8+E_X]
    call  _to_screen
    mov   R2, R0                    ; (TINT utilise R0 comme registre de travail)
    mov   R1, [R8+E_Y]
    cfi   R1
    mov   R3, [R8+E_FLASH]
    jf    R3, .draw
    TINT  FLASH_COLOR               ; la couleur de multiplication reste en place jusqu'à ce qu'on la remette
.draw:
    DRAW  R2, R1
    jf    R3, .skip
    TINT  COLOR_WHITE
.skip:
    iadd  R8, E_SIZE
    mov   R0, R8
    ilt   R0, R9
    jt    R0, .next
    POPALL R0, R1, R2, R3, R8
    ret
```

Le HUD est du texte blanc par-dessus l'action : `SCORE` en (10, 6), le score sur six chiffres en (70, 6), une icône de
vie par vie en `x = 300 + 26 * i` et le nom du secteur aligné à droite sur x = 630. Le texte utilise la police du BIOS
(texture -1, un glyphe de 10 x 20 par caractère, le numéro de région *est* le code du caractère) :

```asm
; ---------------------------------------------------------------------------
; _draw_text : R0 = x, R1 = y (coin supérieur gauche), R2 = chaîne, R3 = échelle (un nombre entier),
; R4 = couleur. L'échelle 1 utilise la commande de dessin simple, une plus grande la commande avec zoom
; (un dessin avec zoom coûte 15 % de pixels en plus). Préserve tous les registres.
; ---------------------------------------------------------------------------
_draw_text:
    PUSHALL R0, R2, R5, R6, R7
    mov   R5, BIOS_TEXTURE
    out   GPU_SelectedTexture, R5
    out   GPU_MultiplyColor, R4
    mov   R5, R3
    cif   R5
    out   GPU_DrawingScaleX, R5     ; échelle et couleur sont des états du GPU : remis plus bas
    out   GPU_DrawingScaleY, R5
    mov   R7, GPUCommand_DrawRegion
    mov   R5, R3
    ieq   R5, 1
    jt    R5, .plain
    mov   R7, GPUCommand_DrawRegionZoomed
.plain:
    mov   R5, R3
    imul  R5, CHAR_W                ; R5 = de combien avance chaque caractère
    out   GPU_DrawingPointY, R1
.char:
    mov   R6, [R2]
    jf    R6, .done
    out   GPU_SelectedRegion, R6
    out   GPU_DrawingPointX, R0
    out   GPU_Command, R7
    iadd  R0, R5
    iadd  R2, 1
    jmp   .char
.done:
    mov   R5, COLOR_WHITE
    out   GPU_MultiplyColor, R5
    mov   R5, 1.0
    out   GPU_DrawingScaleX, R5
    out   GPU_DrawingScaleY, R5
    POPALL R0, R2, R5, R6, R7
    ret
```

```asm
; hud.asm : score, vies, nom du niveau (et un affichage facultatif du budget)
; ---------------------------------------------------------------------------
; _draw_hud : « SCORE » en (10, 6) et le score sur six chiffres en (70, 6) ; une icône de vie
; (région REG_LIFE, centrée) par vie restante, en x = 300 + 26 * i, y = 16 ; le nom du niveau
; aligné à droite pour finir en x = 630. Le texte en dernier : la police du BIOS est une autre texture.
; Préserve tous les registres.
; ---------------------------------------------------------------------------
_draw_hud:
    PUSHALL R0, R1, R2, R3, R4
    SELECT_TEXTURE TEX_SHEET
    SELECT_REGION REG_LIFE
    mov   R3, [VAR_LIVES]
    mov   R1, 300                   ; x de la première icône
.life:
    mov   R0, R3
    ile   R0, 0                     ; plus rien à dessiner ?
    jt    R0, .lives_done
    mov   R2, 16
    DRAW  R1, R2
    iadd  R1, 26
    isub  R3, 1
    jmp   .life
.lives_done:
    mov   R0, 10
    mov   R1, 6
    mov   R2, _str_score
    mov   R3, 1
    mov   R4, COLOR_WHITE
    call  _draw_text
    mov   R0, 70
    mov   R2, [VAR_SCORE]
    mov   R3, 6
    call  _draw_number
    mov   R2, [VAR_LEVELPTR]
    mov   R2, [R2+LV_NAME]
    mov   R3, 1
    call  _text_width
    mov   R1, 630
    isub  R1, R0
    mov   R0, R1
    mov   R1, 6
    mov   R4, COLOR_WHITE
    call  _draw_text
%ifdef SHOW_STATS
    in    R3, TIM_CycleCounter      ; lire les deux d'abord : afficher coûte aussi des cycles et des pixels
    in    R4, GPU_RemainingPixels
    isub  R4, 2073600
    NEG   R4                        ; pixels dépensés = budget - restants
    mov   R0, 10
    mov   R1, 30
    mov   R2, _str_cycles
    push  R3
    mov   R3, 1
    push  R4
    mov   R4, COLOR_WHITE
    call  _draw_text
    pop   R4
    pop   R3
    mov   R0, 80
    mov   R2, R3
    mov   R3, 6
    call  _draw_number
    mov   R0, 10
    mov   R1, 50
    mov   R2, _str_pixels
    mov   R3, 1
    push  R4
    mov   R4, COLOR_WHITE
    call  _draw_text
    pop   R4
    mov   R0, 80
    mov   R2, R4
    mov   R3, 7
    call  _draw_number
%endif
    POPALL R0, R1, R2, R3, R4
    ret
```

(Tout ce qui suit `%ifdef SHOW_STATS` est l'affichage du budget, assemblé seulement avec `-DSHOW_STATS`.) Un dessin de
texte laisse la texture du BIOS sélectionnée, c'est pourquoi le HUD vient en dernier ; le premier dessin de la trame
suivante sélectionne sa propre texture.

**Vous devriez maintenant voir** des drones arriver de la droite par vagues en ondulant, chacun demandant deux coups et
clignotant en rouge ; les abattre fait monter le score et affiche une explosion ; en toucher un coûte une vie.

## Étape 7 : des tanks qui se tiennent au sol et qui tirent

Les nouvelles leçons du jeu : le `y` d'un tank n'est **jamais** dans la table des vagues (le `y` de la vague est
ignoré). À chaque trame, il demande à la *carte* où se trouve le sol sous lui.

**Le y du tank d'après la carte.** `ground_top(column)` est le `y` du haut de la première tuile d'herbe d'une colonne de
la carte, en parcourant depuis le haut, ou 360 quand la colonne n'a pas d'herbe :

```asm
; ---------------------------------------------------------------------------
; _ground_top : R0 = colonne -> R0 = le y (flottant) du haut du sol à cet endroit : la
; première rangée depuis le haut dont la tuile est de l'herbe (région 1), multipliée par 40, ou
; 360.0 quand la colonne n'a pas d'herbe. C'est un parcours vers le bas de la colonne de la
; carte de tuiles. Préserve tout sauf R0.
; ---------------------------------------------------------------------------
_ground_top:
    PUSHALL R1, R2
    mov   R2, R0                    ; R2 = colonne
    mov   R1, 0                     ; R1 = rangée
.row:
    mov   R0, R2
    call  _tile_at                  ; (R1 est préservé)
    ieq   R0, REG_GRASS
    jt    R0, .found
    iadd  R1, 1
    mov   R0, R1
    ilt   R0, MAP_ROWS
    jt    R0, .row
    mov   R0, 360.0                 ; pas d'herbe dans cette colonne
    jmp   .finish
.found:
    mov   R0, R1
    imul  R0, TILE
    cif   R0
.finish:
    POPALL R1, R2
    ret
```

C'est le parcours d'une colonne de carte de tuiles : une boucle sur les rangées qui appelle `_tile_at` jusqu'à ce que la
tuile soit de l'herbe (région 1). La demi-hauteur du tank est 15, son centre est donc en `ground_top - 15`, et comme sa
colonne est `(int)x / 40`, il *suit les pentes* :

```asm
; ---------------------------------------------------------------------------
; _update_tanks : x -= 0.4, et son y vient de la CARTE à chaque trame : il se tient sur le
; sol et le suit. Ensuite le canon : le rechargement décompte jusqu'à 0 et, quand le vaisseau
; est vivant, plus de 100 pixels devant le tank et que le tank est à l'écran, il tire
; (_tank_fire) et recharge pendant 100 trames. Meurt sans bruit 60 pixels à gauche de la caméra.
; Préserve tous les registres.
; ---------------------------------------------------------------------------
_update_tanks:
    PUSHALL R0, R1, R2, R5
    mov   R5, TANKS
.next:
    mov   R0, [R5+E_ON]
    jf    R0, .skip
    mov   R0, [R5+E_FLASH]
    jf    R0, .no_flash
    isub  R0, 1
    mov   [R5+E_FLASH], R0
.no_flash:
    mov   R0, [R5+E_X]
    fadd  R0, -0.4
    mov   [R5+E_X], R0
    mov   R1, R0                    ; la colonne sous lui : (int)x / 40
    cfi   R1
    idiv  R1, TILE
    mov   R0, R1
    call  _ground_top               ; un parcours vers le bas de cette colonne de la carte
    fsub  R0, 15.0                  ; sa demi-hauteur : il se tient SUR le sol
    mov   [R5+E_Y], R0
    mov   R1, [R5+E_ANIM]           ; 2 images de 10 tics
    iadd  R1, 1
    mov   R2, R1
    ige   R2, TANK_ANIM_LEN
    jf    R2, .anim_ok
    mov   R1, 0
.anim_ok:
    mov   [R5+E_ANIM], R1
    mov   R0, [R5+E_A]              ; le compteur de rechargement
    jf    R0, .reloaded
    isub  R0, 1
    mov   [R5+E_A], R0
.reloaded:
    jt    R0, .leave
    mov   R0, [VAR_SHIP_ALIVE]
    jf    R0, .leave
    mov   R0, [R5+E_X]
    mov   R1, [VAR_SHIP_X]
    fsub  R0, R1
    fgt   R0, 100.0                 ; plus de 100 pixels devant lui
    jf    R0, .leave
    mov   R0, [R5+E_X]
    mov   R1, 0.0
    call  _sees                     ; et à l'écran
    jf    R0, .leave
    call  _tank_fire
    mov   R0, 100
    mov   [R5+E_A], R0
.leave:
    mov   R0, [R5+E_X]
    mov   R1, [VAR_CAMERA]
    fsub  R1, 60.0
    flt   R0, R1
    jf    R0, .skip
    mov   R0, 0
    mov   [R5+E_ON], R0
.skip:
    iadd  R5, E_SIZE
    mov   R0, R5
    ilt   R0, TANKS_END
    jt    R0, .next
    POPALL R0, R1, R2, R5
    ret
```

Le tank avance lentement, de 0,4 pixel par trame. Son `reload` commence à 60 et décompte ; à 0, **si le vaisseau est
vivant, que le tank est à plus de 100 pixels devant le vaisseau (`tank.x - ship.x > 100`) et à l'écran**, il tire et
recharge pendant 100 trames. (Dans la seconde moitié de la routine, le compteur de rechargement est `E_A`, le même mot
qu'un drone utilise pour sa hauteur de base : les enregistrements de deux sortes partagent une disposition.)

**Viser.** Le tir part de 14 pixels au-dessus du tank vers le vaisseau, à 2,5 pixels par trame. La direction est le
vecteur du tank au vaisseau **normalisé** à une longueur de 1 : on divise `(dx, dy)` par sa longueur
`sqrt(dx*dx + dy*dy)`. Le CPU a `POW` et pas de `SQRT`, donc une racine carrée est une puissance 0,5 (c'est aussi ainsi
qu'est écrit le `sqrt` de la bibliothèque C) :

```asm
; ---------------------------------------------------------------------------
; _tank_fire : R5 = le tank. Viser le vaisseau : le vecteur du tank au vaisseau est
; (dx, dy) ; divisé par sa longueur (une racine carrée, calculée comme une puissance 0,5 car le
; CPU a POW et pas de SQRT), il a une longueur de 1, et multiplié par 2,5 c'est la vitesse du tir en
; pixels par trame. Le tir apparaît 14 pixels au-dessus du centre du tank. Préserve tous les registres.
; ---------------------------------------------------------------------------
_tank_fire:
    PUSHALL R0, R1, R2, R3, R4
    mov   R2, [VAR_SHIP_X]
    mov   R3, [R5+E_X]
    fsub  R2, R3                    ; R2 = dx
    mov   R3, [VAR_SHIP_Y]
    mov   R4, [R5+E_Y]
    fsub  R3, R4                    ; R3 = dy
    mov   R0, R2
    fmul  R0, R2
    mov   R1, R3
    fmul  R1, R3
    fadd  R0, R1                    ; dx*dx + dy*dy
    mov   R1, 0.5
    pow   R0, R1                    ; la longueur
    fdiv  R2, R0                    ; le vecteur unitaire ...
    fdiv  R3, R0
    fmul  R2, 2.5                   ; ... fois la vitesse du tir
    fmul  R3, 2.5
    mov   R0, [R5+E_X]
    mov   R1, R4
    fsub  R1, 14.0
    call  _fire_eshot
    POPALL R0, R1, R2, R3, R4
    ret
```

Le tir est un tir ennemi : un enregistrement de cinq mots (on, x, y, et une vitesse en x et en y : pixels du monde par
trame, sans gravité), dans une réserve de 12. Il meurt quand il sort de l'écran, au-dessus ou au-dessous du monde, ou
dans une tuile solide ; toucher le vaisseau coûte une vie :

```asm
; _update_eshots : se déplacer selon la vitesse ; mourir hors de l'écran (8 pixels de marge),
; au-dessus ou au-dessous du monde, ou dans une tuile solide. Préserve tous les registres.
_update_eshots:
    PUSHALL R0, R1, R2, R3
    mov   R3, ESHOTS
.next:
    mov   R0, [R3+ES_ON]
    jf    R0, .skip
    mov   R0, [R3+ES_X]
    mov   R1, [R3+ES_VX]
    fadd  R0, R1
    mov   [R3+ES_X], R0
    mov   R1, [R3+ES_Y]
    mov   R2, [R3+ES_VY]
    fadd  R1, R2
    mov   [R3+ES_Y], R1
    mov   R1, 8.0
    call  _sees
    jf    R0, .free
    mov   R1, [R3+ES_Y]
    mov   R0, R1
    flt   R0, 0.0
    jt    R0, .free
    mov   R0, R1
    fgt   R0, 360.0
    jt    R0, .free
    mov   R0, [R3+ES_X]
    call  _solid_at
    jf    R0, .skip
.free:
    mov   R0, 0
    mov   [R3+ES_ON], R0
.skip:
    iadd  R3, ES_SIZE
    mov   R0, R3
    ilt   R0, ESHOTS_END
    jt    R0, .next
    POPALL R0, R1, R2, R3
    ret
```

**Vous devriez maintenant voir** des tanks posés au sol qui en suivent les pentes, et de petits tirs rouges filer vers
votre vaisseau depuis les tanks qui se trouvent à plus de 100 pixels devant lui ; cinq coups (ou un éperonnage) détruisent
un tank.

![Secteur 1 : des drones, un tank au sol, un tir ennemi, le HUD](images/scroller-play.png)

## Étape 8 : musique et effets sonores

Les sons sont les cinq mêmes fichiers que dans toutes les séries, en stéréo 16 bits à 44 100 Hz comme l'exige le
[chapitre 10](10-sound.fr.md#préparer-les-sons) : les effets (`shoot.wav`, `boom.wav`, `hurt.wav`, `clear.wav`) et un
**thème** (`theme.wav`), une boucle de 2,4 secondes en ré mineur : une ligne de basse sur le temps avec un arpège
par-dessus. Le programme utilise le canal 0 pour la musique, et un effet prend le **premier canal arrêté parmi 1 à 15**
(il est abandonné s'ils sont tous occupés), si bien qu'un effet ne peut jamais couper la musique :

```asm
; _music_start : le thème depuis son début, en boucle. Le son d'un canal ne peut changer
; que lorsqu'il est arrêté, donc on arrête d'abord. Préserve tous les registres.
_music_start:
    out   SPU_SelectedChannel, 0
    out   SPU_Command, SPUCommand_StopSelectedChannel
    out   SPU_ChannelAssignedSound, SND_THEME
    out   SPU_ChannelVolume, 0.7
    out   SPU_ChannelSpeed, 1.0
    out   SPU_SelectedSound, SND_THEME
    out   SPU_SoundPlayWithLoop, 1                      ; copié dans le canal quand il démarre
    out   SPU_Command, SPUCommand_PlaySelectedChannel
    ret
```

* **Arrêter avant d'assigner** : `SPU_ChannelAssignedSound` ne peut changer que lorsque le canal est arrêté.
* **La boucle est une propriété du son**, `SPU_SoundPlayWithLoop`, copiée dans le canal quand il *démarre*. Le volume
  est un flottant sur le canal : 0.7 pour la musique.
* Démarrer le thème le démarre toujours **depuis le début**, ce qu'exige « chaque niveau commence avec la musique » ;
  l'arrêter le rembobine.

La pause conserve la position, et la reprise ne doit jouer qu'un canal qui *est* en pause :

```asm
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
```

(`SPUCommand_PlaySelectedChannel` sur un canal en cours de lecture le relancerait.) Un effet, avec son propre volume
(tir 0.35, explosion 0.6, dégât 0.8, niveau terminé 0.7) :

```asm
; _play_sfx : R0 = numéro du son, R1 = volume (flottant, 1.0 = tel qu'enregistré) : le joue une fois sur
; le premier canal d'effets arrêté. Préserve tous les registres.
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
    jmp   .done                                         ; tous les canaux sont occupés : on l'abandonne
.found:
    out   SPU_ChannelAssignedSound, R0
    out   SPU_ChannelVolume, R1
    out   SPU_ChannelSpeed, 1.0
    out   SPU_SelectedSound, R0
    out   SPU_SoundPlayWithLoop, 0                      ; un effet se joue une fois
    out   SPU_Command, SPUCommand_PlaySelectedChannel
.done:
    POPALL R2, R3
    ret
```

L'appeler demande quelques lignes à chaque fois (sauvegarder R0 et R1, les charger, appeler, restaurer), le programme a
donc une macro pour cela ; les étapes précédentes reçoivent une macro *vide* du même nom, si bien que les fichiers
d'étape ne diffèrent que par ce qu'ils ajoutent :

```asm
%macro SFX 2
    PUSHALL R0, R1
    mov   R0, %1
    mov   R1, %2
    call  _play_sfx
    POPALL R0, R1
%endmacro
```

**Vous devriez maintenant entendre** le thème en boucle, un bip à chaque tir, une salve de bruit à chaque ennemi abattu
et un ton descendant quand le vaisseau est touché. (Dans v32sim, le `spu.channels_playing` des statistiques de trame
montre les canaux : il tombe aux effets du moment pendant que le jeu est en pause, et la musique reprend là où elle en
était.)

## Étape 9 : états, niveaux, écrans de titre et de fin

La dernière étape ajoute le **déroulement du jeu** du diagramme en tête de chapitre.

### Une machine à états pilotée par une table

Une trame, c'est : changer d'état si on l'a demandé, mettre à jour l'état, le dessiner, attendre. Un état est une
*rangée de quatre adresses de routines*, `enter`, `leave`, `update` et `draw` :

```asm
; La table des états : une rangée de quatre adresses de routines par état
; ---------------------------------------------------------------------------
_states:
    pointer _title_enter, _nothing, _title_update, _title_draw
    pointer _play_enter,  _play_leave, _play_update, _play_draw
    pointer _end_enter,   _nothing, _end_update,  _end_draw
```

```asm
_main:
    call  _init
    mov   R0, STATE_NONE
    mov   [VAR_STATE], R0
    mov   R0, STATE_TITLE
    mov   [VAR_PENDING], R0
_frame:
    call  _switch_state
    mov   R0, ST_UPDATE
    call  _call_state
    mov   R0, ST_DRAW
    call  _call_state
    mov   R0, [VAR_FRAME]
    iadd  R0, 1
    mov   [VAR_FRAME], R0
    wait
    jmp   _frame
```

`VAR_STATE` est la rangée ; `_call_state` choisit une colonne et appelle la routine à travers la table (`call R1` prend
un registre) :

```asm
; _call_state : R0 = colonne ST_* : appelle cette routine de la rangée de l'état courant.
_call_state:
    PUSHALL R1, R2
    mov   R1, [VAR_STATE]
    imul  R1, STATE_SIZE
    iadd  R1, R0
    mov   R2, _states
    iadd  R1, R2
    mov   R1, [R1]                  ; l'adresse de la routine
    call  R1
    POPALL R1, R2
    ret
```

Changer d'état, c'est **écrire le nouveau numéro dans `VAR_PENDING`**, et le changement a lieu *au début de la trame
suivante*, si bien qu'une trame n'est jamais à moitié un écran et à moitié un autre :

```asm
; _switch_state : si VAR_PENDING désigne un état, quitter l'état courant et entrer dans celui-là.
; (Demander l'état dans lequel on est le quitte puis y entre à nouveau : c'est ainsi que commence le niveau 2.)
_switch_state:
    PUSHALL R0, R1
    mov   R1, [VAR_PENDING]
    mov   R0, R1
    ilt   R0, 0
    jt    R0, .done                 ; STATE_NONE : rien de demandé
    mov   R0, [VAR_STATE]
    ige   R0, 0
    jf    R0, .no_leave             ; la toute première trame n'a pas d'état à quitter
    mov   R0, ST_LEAVE
    call  _call_state
.no_leave:
    mov   [VAR_STATE], R1
    mov   R0, STATE_NONE
    mov   [VAR_PENDING], R0
    mov   R0, ST_ENTER
    call  _call_state
.done:
    POPALL R0, R1
    ret
```

Demander l'état dans lequel on se trouve le quitte puis y entre à nouveau, et c'est ainsi que commence le secteur 2 :
le `leave` de l'état de jeu arrête la musique et son `enter` démarre le niveau suivant et la musique depuis le début.
Ajouter un écran, c'est trois routines et une rangée de la table.

### Commencer un niveau

```asm
; ---------------------------------------------------------------------------
; L'état de jeu. Y entrer démarre le niveau VAR_LEVEL avec le score et les vies
; de VAR_SCORE et VAR_LIVES : ils vivent hors du bloc du niveau, donc ils se conservent.
; ---------------------------------------------------------------------------
; _play_enter : démarre le niveau. Tout l'état du niveau est le bloc de RAM
; LEVEL_RAM .. LEVEL_RAM_END, l'effacer est donc un seul SETS (un memset matériel : CR mots de
; la valeur SR à partir de DR) ; ensuite on remet les quelques valeurs qui ne sont pas 0.
_play_enter:
    PUSHALL R0, R1, CR, SR, DR
    mov   DR, LEVEL_RAM
    mov   SR, 0
    mov   CR, LEVEL_RAM_LEN
    sets
    mov   R0, [VAR_LEVEL]
    mov   R1, _levels
    iadd  R1, R0
    mov   R1, [R1]                  ; _levels[level] : l'adresse du descripteur de ce niveau
    mov   [VAR_LEVELPTR], R1
    mov   R0, [R1+LV_MAP]
    mov   [VAR_MAP], R0
    mov   R0, [R1+LV_SCROLL]
    mov   [VAR_SCROLL], R0
    mov   R0, [R1+LV_WAVES]
    mov   [VAR_WAVEPTR], R0
    call  _ship_spawn_start
    call  _music_start
    POPALL R0, R1, CR, SR, DR
    ret
```

* `sets` efface tout le bloc du niveau de la carte de la RAM : caméra, phase, vaisseau, **toutes les réserves** (un
  emplacement avec `ON = 0` est libre, les réserves sont donc vides), le curseur des vagues. Ensuite, les valeurs non
  nulles reviennent : le descripteur du niveau courant (`_levels[level]`, une table d'adresses), sa carte, sa vitesse
  de défilement et sa table de vagues, le départ du vaisseau, la musique.
* C'est **le même chemin de code que le tout premier démarrage**, ce qui teste la réinitialisation à chaque exécution.
  Le score et les vies sont *hors* du bloc, ils se conservent donc du secteur 1 au secteur 2.

> [!IMPORTANT]
> La réinitialisation ne vaut que ce que vaut la carte. Une variable qui appartient au niveau et qui n'est *pas* dans le
> bloc (un compteur « juste un de plus » ajouté après les réserves) survit à la réinitialisation et passe dans le niveau
> suivant. Gardez les variables du niveau ensemble, et gardez à l'extérieur ce qui doit survivre.

### L'état de jeu, dans l'ordre

```asm
; _play_update : une trame d'un niveau, dans l'ordre de starfall.md : pause, le minuteur et
; la caméra, les vagues, le vaisseau, les réserves, les collisions, puis la fin du niveau.
_play_update:
    PUSHALL R0, R1
    in    R0, INP_GamepadButtonStart
    ieq   R0, 1
    jf    R0, .paused_check
    mov   R0, [VAR_PAUSED]
    xor   R0, 1
    mov   [VAR_PAUSED], R0
    jf    R0, .resume
    call  _music_pause
    jmp   .paused_check
.resume:
    call  _music_resume
.paused_check:
    mov   R0, [VAR_PAUSED]
    jt    R0, .done                 ; en pause : rien ne bouge
    call  _world_update
    mov   R0, [VAR_TIMER]
    igt   R0, 0
    jt    R0, .done                 ; le minuteur d'une phase de fin tourne encore
    mov   R0, [VAR_PHASE]
    ieq   R0, PHASE_CLEARED
    jt    R0, .cleared
    mov   R0, [VAR_PHASE]
    ieq   R0, PHASE_LOST
    jf    R0, .done
    mov   R0, 0                     ; perdu : GAME OVER
    mov   [VAR_WON], R0
    mov   R0, STATE_END
    mov   [VAR_PENDING], R0
    jmp   .done
.cleared:
    mov   R1, [VAR_LEVEL]
    iadd  R1, 1
    mov   R0, R1
    ige   R0, NUM_LEVELS
    jt    R0, .win
    mov   [VAR_LEVEL], R1           ; le niveau suivant : rejouer, avec le numéro suivant
    mov   R0, STATE_PLAY
    mov   [VAR_PENDING], R0
    jmp   .done
.win:
    mov   R0, 1
    mov   [VAR_WON], R0
    mov   R0, STATE_END
    mov   [VAR_PENDING], R0
.done:
    POPALL R0, R1
    ret
```

```asm
; _world_update : la partie d'une trame qui ne s'exécute que lorsque le jeu n'est pas en pause
_world_update:
    PUSHALL R0, R1
    mov   R0, [VAR_PHASE]
    ine   R0, PHASE_PLAYING
    jf    R0, .camera                 ; en jeu : pas de minuteur
    mov   R0, [VAR_TIMER]             ; terminé ou perdu : le minuteur décompte jusqu'à 0
    jf    R0, .camera
    isub  R0, 1
    mov   [VAR_TIMER], R0
.camera:
    mov   R0, [VAR_CAMERA]
    mov   R1, R0
    flt   R1, END_X
    jf    R1, .at_end
    mov   R1, [VAR_SCROLL]
    fadd  R0, R1
    mov   [VAR_CAMERA], R0
    jmp   .things
.at_end:
    mov   R0, END_X
    mov   [VAR_CAMERA], R0            ; la caméra s'arrête à la fin de la carte ...
    mov   R0, [VAR_PHASE]
    jt    R0, .things
    mov   R0, PHASE_CLEARED           ; ... la première fois, cela termine le niveau
    mov   [VAR_PHASE], R0
    mov   R0, CLEAR_TIME
    mov   [VAR_TIMER], R0
    SFX   SND_CLEAR, 0.7
.things:
    call  _spawn_waves
    call  _ship_update
    call  _update_tanks
    call  _update_drones
    call  _update_shots
    call  _update_eshots
    call  _update_blasts
    call  _collide
    POPALL R0, R1
    ret
```

C'est l'**ordre d'une trame** de starfall.md, et il est le même à chaque trame, ce qui rend le comportement
déterministe et les bogues reproductibles : pause ; le minuteur d'une phase de fin ; la caméra (qui s'arrête à 3 360,
termine le niveau une seule fois, joue le son de fin de niveau et lance un minuteur de 180 trames) ; les vagues ; le
vaisseau ; les tanks, les drones, les tirs, les tirs ennemis et les explosions ; puis les collisions. Quand le minuteur
de fin est écoulé, l'état demande l'écran suivant. En **pause**, rien ne bouge et la musique est en pause ; un nouvel
appui sur START reprend les deux.

### Le titre et la fin

Le titre fait défiler le fond à une vitesse de caméra de 1.0 et fait clignoter `PRESS START` deux fois par seconde,
quand `(frame / 30)` est pair :

```asm
_title_update:
    push  R0
    mov   R0, [VAR_CAMERA]
    fadd  R0, 1.0
    mov   [VAR_CAMERA], R0
    in    R0, INP_GamepadButtonStart
    ieq   R0, 1
    jt    R0, .begin
    in    R0, INP_GamepadButtonA
    ieq   R0, 1
    jf    R0, .done
.begin:
    mov   R0, 0
    mov   [VAR_SCORE], R0
    mov   [VAR_LEVEL], R0
    mov   R0, START_LIVES
    mov   [VAR_LIVES], R0
    mov   R0, STATE_PLAY
    mov   [VAR_PENDING], R0         ; le changement a lieu au début de la trame suivante
.done:
    pop   R0
    ret
```

```asm
_title_draw:
    PUSHALL R0, R1
    call  _draw_background
    CENTER_TEXT 110, _str_title, 4, COLOR_YELLOW
    CENTER_TEXT 200, _str_help, 1, COLOR_WHITE
    mov   R0, [VAR_FRAME]
    idiv  R0, 30
    and   R0, 1                     ; il clignote : affiché tant que (frame / 30) est pair
    jt    R0, .done
    CENTER_TEXT 260, _str_press, 1, COLOR_WHITE
.done:
    POPALL R0, R1
    ret
```

![L'écran titre](images/scroller-title.png)

`CENTER_TEXT` est une petite macro de `defs.inc` qui centre une chaîne à une échelle et dans une couleur données
(`STARFALL` est en jaune à l'échelle 4). L'écran de fin affiche `YOU WIN` ou `GAME OVER` en jaune à l'échelle 3, le
score sur six chiffres et `PRESS START` ; c'est le seul écran sans fond, il efface donc l'écran :

```asm
_end_draw:
    PUSHALL R0, R1, R2, R3, R4
    CLEAR COLOR_BLACK               ; rien d'autre ne dessine ici, cet écran a donc besoin de l'effacement
    mov   R2, _str_over
    mov   R0, [VAR_WON]
    jf    R0, .headline
    mov   R2, _str_win
.headline:
    mov   R1, 110
    mov   R3, 3
    mov   R4, COLOR_YELLOW
    call  _draw_text_centered
    CENTER_TEXT 190, _str_score, 1, COLOR_WHITE
    mov   R0, 290                   ; (640 - 6 chiffres * 10) / 2
    mov   R1, 215
    mov   R2, [VAR_SCORE]
    mov   R3, 6
    call  _draw_number
    CENTER_TEXT 280, _str_press, 1, COLOR_WHITE
    POPALL R0, R1, R2, R3, R4
    ret
```

![L'écran de fin après une victoire](images/scroller-end.png)

### Ce qui a été exécuté

Le jeu terminé a été joué dans v32sim avec des entrées scriptées, pour vérifier chaque point de la liste de parité de
starfall.md : les tanks se tiennent au sol et tirent (les tirs ennemis ont une vitesse de 2,5 pixels par trame) ; les
drones ondulent selon un sinus de 32 pixels ; la musique démarre avec le niveau, se met en pause et reprend avec START
(une pause de 40 trames laisse la caméra exactement 60 pixels en arrière) ; un tir tue un drone en 2 coups et un tank
en 5 ; la caméra s'arrête à 3 360, le son de fin de niveau est joué et, 180 trames plus tard, le secteur 2 commence avec
le score et les vies ; après le secteur 2, `YOU WIN`, et sans vies restantes, `GAME OVER`.

## Mesurer le budget d'une trame

Tout est vérifié avec la même recette : exécuter la cartouche dans v32sim avec des entrées scriptées et lire
`--frame-stats`. Depuis `examples/scroller/` (le script appuie sur START, puis maintient A, si bien que le vaisseau tire
en continu) :

```sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=1350 \
         --frame-stats=stats.csv --frame-stats-skip=250 --frame-stats-top=4 \
         --input='START@100-102,A@110-1350,START@600-601,START@700-701' bin/scroller.v32 </dev/null
[frame-stats] 1100 frames (first 250 skipped), csv stats.csv
[frame-stats] cpu: mean 3.01%  p95 4.07%  max 4.42%  frames at 100%: 0
[frame-stats] gpu: mean 34.65%  p95 36.17%  max 36.27%  frames at 100%: 0
[frame-stats] gpu.draws                84.27      83     105     106     107        92692
[frame-stats] gpu.dropped               0.00       0       0       0       0            0
[frame-stats] gpu.clears                0.00       0       0       0       0            0
```

(Le logo du BIOS prend les ~250 premières trames ; l'exécution comprend une pause de la trame 600 à la trame 700.)

| Programme | CPU (moyenne) | GPU (moyenne) |
|---|---|---|
| Étape 2 : le fond seul | 0,03 % | 30,9 % |
| Étape 3 : plus le sol (17 colonnes) | 0,61 % | 34,3 % |
| Étape 8 : tout sauf les états (A maintenu) | 2,50 % | 34,7 % |
| Le jeu terminé (A maintenu, avec une pause) | 3,01 % | 34,7 % (max 36,3 %) |

* **CPU : environ 3 % en moyenne, 4,4 % pour la pire trame** : à peu près 7 500 cycles sur 250 000. Les routines
  préservent chaque registre avec `push`/`pop`, les flottants passent librement par `cif`/`cfi`, rien n'est optimisé, et
  le jeu n'utilise pourtant qu'un *trentième* du CPU.
* **GPU : 35 %, 36 % au pire.** Environ 31 points viennent du fond (deux copies de 640 x 360 et de 640 x 140). Tous les
  sprites, le sol, le HUD et le texte réunis représentent environ 4 points.
* **Aucune trame à 100 %** ni pour l'un ni pour l'autre, et rien n'est abandonné. Aucun effacement n'est payé dans l'état
  de jeu (`gpu.clears` à 0).

Comme le GPU facture la région entière de chaque dessin, le jeu élimine ce qui ne se voit pas : seulement les
17 colonnes visibles de la carte, seulement les tuiles non vides, et `_sees` avant chaque sprite. Pensez le budget en
*pixels*, pas en cycles.

> [!TIP]
> Pour voir les chiffres à l'écran, assemblez avec `-DSHOW_STATS` (`v32as -DSHOW_STATS ...`) : le HUD affiche alors les
> cycles CPU et les pixels GPU utilisés *jusqu'ici dans la trame* (lus dans `TIM_CycleCounter` et `GPU_RemainingPixels`
> juste avant que le texte ne soit dessiné, puisque dessiner le texte coûte aussi quelque chose).

![Le HUD avec l'affichage : environ 8 800 cycles et 746 000 pixels jusqu'ici](images/scroller-budget.png)

Si un jeu dépasse un jour le budget (`frames at 100%` supérieur à 0), les dessins effectués une fois le budget épuisé
sont abandonnés : dessinez d'abord ce qui compte le plus.

## Le listing complet

Le programme final est découpé par `%include` ; `scroller.asm` en est la table des matières, dans l'ordre du fichier :

```asm
%include "defs.inc"

%include "game.asm"

%include "video.asm"

%include "screens.asm"

%include "ship.asm"

%include "shots.asm"

%include "enemies.asm"

%include "collide.asm"

%include "sound.asm"

%include "hud.asm"

%include "data.asm"
```

| Fichier | Lignes | Contenu |
|---|---|---|
| [`scroller.asm`](examples/scroller/scroller.asm) | 52 | directives, cartes de tuiles, ordre des inclusions |
| [`defs.inc`](examples/scroller/defs.inc) | 154 | constantes, carte de la RAM, dispositions des enregistrements, petites macros |
| [`game.asm`](examples/scroller/game.asm) | 199 | `_main`, la machine à états, l'état de jeu, l'ordre d'une trame |
| [`video.asm`](examples/scroller/video.asm) | 239 | régions, couches de parallaxe, sol, consultations de tuiles, `_ground_top`, `_sees` |
| [`screens.asm`](examples/scroller/screens.asm) | 191 | utilitaires de texte, écran titre, écran de fin |
| [`ship.asm`](examples/scroller/ship.asm) | 123 | le vaisseau : apparition, mise à jour, dessin |
| [`shots.asm`](examples/scroller/shots.asm) | 255 | les tirs du joueur, les tirs ennemis, les explosions |
| [`enemies.asm`](examples/scroller/enemies.asm) | 339 | les vagues, les drones, les tanks (suivi du sol, visée), le dessin |
| [`collide.asm`](examples/scroller/collide.asm) | 259 | boîtes de collision, dégâts, ce qui arrive au vaisseau |
| [`sound.asm`](examples/scroller/sound.asm) | 67 | le canal de la musique et les effets |
| [`hud.asm`](examples/scroller/hud.asm) | 77 | score, vies, nom du niveau, l'affichage `-DSHOW_STATS` |
| [`data.asm`](examples/scroller/data.asm) | 53 | descripteurs de sortes, table des états, chaînes, tables générées |
| `assets/layout.inc`, `regions.inc`, `levels.inc` | | écrits par `make_assets.py` |

Le listing n'est pas répété ici : chaque routine du programme final a été montrée dans l'étape qui l'a introduite,
découpée dans les fichiers source, et les fichiers d'étape comme les modules finaux sont écrits par
`steps/make_steps.py` à partir d'un seul jeu de sources : ils ne peuvent donc pas être en désaccord sur ce que fait une
routine.

## Compilez-le

Depuis `examples/scroller/`, avec les DevTools de Vircon32 (`assemble` n'est pas nécessaire : v32as le remplace ;
`packrom`, `png2vircon` et `wav2vircon` le sont) et `v32as` dans votre `PATH` (voir le [chapitre 2](02-installing.fr.md)) :

```sh
$ python3 make_assets.py        # facultatif : les ressources sont versionnées
assets written to .../examples/scroller/assets
$ v32as --build-scripts -o obj/scroller.vbin scroller.asm && ./Make.sh      # sous Windows : Make.bat
...
BUILD SUCCESSFUL
$ v32sim -B StandardBios.v32 bin/scroller.v32
```

`v32as --build-scripts` assemble le programme dans `obj/` (avec `scroller.xml`, la définition de la ROM tirée des lignes
`%title`, `%version`, `%texture` et `%sound`) et écrit `Make.sh` et `Make.bat` ; `Make.sh` convertit les deux PNG et les
cinq WAV, lance l'optimiseur si `v32opt` est installé (`bin/scrollerOpt.v32`) et empaquette `bin/scroller.v32`
([chapitre 5](05-build-pipeline.fr.md#scripts-de-compilation-générés)). Les étapes se compilent de la même manière depuis
`examples/scroller/steps/`. Les produits de la compilation ne sont pas versionnés (`examples/.gitignore`).

Pour régénérer les fichiers d'étape et les modules après avoir modifié un source maître dans `steps/src/`, lancez
`python3 steps/make_steps.py`.

Des exécutions scriptées, comme celles utilisées pour les captures d'écran et les mesures (les trames sont des trames de
la cartouche ; `A` est la touche X et `START` la touche Entrée dans l'affectation par défaut de l'émulateur de bureau) :

```sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=900 --screenshot-at=10,880 \
         --screenshot-file=shot-%d.png --input='START@100-102,A@110-900' bin/scroller.v32 </dev/null
# pour voir une victoire : START@100-102,A@110-4800,UP@2530-2550,LEFT@2400-2420  (capture à 4750)
```

## Idées pour aller plus loin

* **Secteur 3.** Ajoutez une carte et une table de vagues à `make_assets.py`, un pointeur à `_levels` et augmentez
  `NUM_LEVELS`.
* **Un boss** à la fin du secteur 2, avec une barre de vie (une région d'un pixel de la texture du BIOS, agrandie, comme
  le montre le [chapitre 8](08-graphics.fr.md)).
* **Plus de sortes d'ennemis.** Un descripteur de plus dans `data.asm`, une réserve de plus dans la carte de la RAM ; un
  drone qui tire, en réutilisant `_tank_fire`.
* **Un fond moins cher.** Le GPU facture la région entière : dessiner chaque couche en deux *morceaux* (colonnes
  `o..639`, puis `0..o-1`, en redéfinissant la région pour chacun) ne paie que les pixels visibles et divise par deux le
  coût du fond, pour la même image.
* **Moins cher encore, en virgule fixe.** La caméra, le vaisseau et les tirs n'ajoutent que des multiples d'un demi : ils
  pourraient être des entiers (le double des pixels) et éviter le va-et-vient de `cif`/`cfi`. Le drone, le tank et le
  sinus ne le pourraient pas.
* **Sauvegardez le meilleur score** sur la carte mémoire, comme dans [Snake](12-tutorial-snake.fr.md) et au
  [chapitre 14](14-data-tilemaps-and-saves.fr.md#la-carte-mémoire).

---

← [12. Tutoriel : Snake](12-tutorial-snake.fr.md) · [Index](README.fr.md) · [14. Données, cartes de tuiles et sauvegardes](14-data-tilemaps-and-saves.fr.md) →
