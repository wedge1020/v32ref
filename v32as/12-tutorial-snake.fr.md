[English](12-tutorial-snake.md) | [Español](12-tutorial-snake.es.md) | **Français**

# 12. Tutoriel : Snake

Snake est l'exercice classique de *logique de grille* : tout se passe sur une grille de cases, le monde avance par pas discrets, et la structure de données intéressante est le serpent lui-même, une file qui grandit par un bout et rétrécit par l'autre. Dans ce chapitre, vous le construisez en huit étapes : une petite planche de sprites, un **tampon circulaire** (*ring buffer*) en RAM pour le corps, un second tableau qui répond à « cette case est-elle occupée ? » en une seule lecture, une horloge à pas fixe, une direction mise en tampon, de la nourriture placée avec le générateur de nombres aléatoires matériel, une machine à états titre / jeu / fin de partie, un score qui accélère le jeu, et un meilleur score qui survit à l'extinction de la console sur la **carte mémoire**.

Il vous faut les chapitres précédents, surtout [4. L'essentiel de l'assembleur](04-assembly-essentials.fr.md) (registres, `[reg+offset]`, `jt`/`jf`, `call`/`ret`), [6. Le préprocesseur et les macros](06-preprocessor-and-macros.fr.md) (nous utilisons `%define`, `%assign`, `%eval`, `%macro` et `%rep`), [7. Boucle de jeu et gestion du temps](07-game-loop-and-timing.fr.md) (le modèle par trames, les tables de sauts, le RNG) et [8. Graphismes](08-graphics.fr.md) (textures et régions). Le jeu terminé est [`examples/snake/snake.asm`](examples/snake/snake.asm) ; chaque programme intermédiaire du chapitre se trouve dans [`examples/snake/steps/`](examples/snake/steps/), et chacun se compile et s'exécute.

Il s'agit d'un Snake écrit *pour* l'assembleur, pas traduit depuis [la version Lua](../v32lua/11-tutorial-snake.fr.md). Deux choses se passent différemment, et toutes deux sont un plaisir : il n'y a ni tas ni ramasse-miettes auxquels penser (chaque variable a une adresse fixe, il n'y a donc rien à allouer ni rien qui puisse fuir), et le texte à l'écran est dessiné directement à partir de chaînes en ROM et de nombres, sans construire de chaînes.

> [!NOTE]
> Tout ce qui suit a été assemblé avec v32as `20270101-release` et exécuté dans [v32sim](https://github.com/wedge1020/v32sim) avec des entrées scriptées et des captures d'écran.

## Sommaire

- [Conception : la grille, l'anneau et l'horloge](#conception--la-grille-lanneau-et-lhorloge)
- [Étape 1 : une planche de sprites et ses régions](#étape-1--une-planche-de-sprites-et-ses-régions)
- [Étape 2 : le serpent comme tampon circulaire](#étape-2--le-serpent-comme-tampon-circulaire)
- [Étape 3 : avancer à pas fixe](#étape-3--avancer-à-pas-fixe)
- [Étape 4 : diriger, avec un tampon de virages](#étape-4--diriger-avec-un-tampon-de-virages)
- [Étape 5 : nourriture, croissance et collisions](#étape-5--nourriture-croissance-et-collisions)
- [Étape 6 : états et fin de partie](#étape-6--états-et-fin-de-partie)
- [Étape 7 : score, vitesse et HUD](#étape-7--score-vitesse-et-hud)
- [Étape 8 : un meilleur score sur la carte mémoire](#étape-8--un-meilleur-score-sur-la-carte-mémoire)
- [Compilez et testez](#compilez-et-testez)
- [Idées pour aller plus loin](#idées-pour-aller-plus-loin)

![Snake en cours de partie : un serpent de dix cases, une pomme, le score dans la bande du haut](images/snake-play.png)

## Conception : la grille, l'anneau et l'horloge

**La grille.** L'écran fait 640 sur 360 pixels. Avec des cases de 20 pixels, cela donne 32 colonnes, et 17 rangées sous une bande de 20 pixels en haut pour le score (la police du BIOS fait 20 pixels de haut, voir [8. Graphismes](08-graphics.fr.md#texte)). Une position est une paire de petits entiers `(x, y)` avec `x` dans 0..31 et `y` dans 0..16 ; elle ne devient des pixels qu'au moment du dessin : `x * 20`, `20 + y * 20`. La grille a `32 * 17 = 544` cases, nombre que nous appelons `CAP`.

**L'anneau.** Le serpent est une liste de cases de la queue à la tête. Chaque déplacement ajoute une case à la tête et, sauf si le serpent vient de manger, en retire une à la queue : c'est une *file*. L'implémentation évidente par tableau a un coût : retirer au début oblige à décaler tous les autres éléments. Un **tampon circulaire** évite de déplacer quoi que ce soit. On garde un tableau de taille fixe, un indice pour la tête et un indice pour la queue, et on laisse les deux indices faire le tour de la fin du tableau :

```text
  slot:   0   1   2   3   4   5   6   7        CAP = 8 sur ce dessin (544 dans le jeu)
        +---+---+---+---+---+---+---+---+
        | . | T | o | o | H | . | . | . |      T = queue, H = tête, o = corps
        +---+---+---+---+---+---+---+---+
              ^               ^
            tail=1          head=4

  emplacement après i :   (i + 1) mod CAP        (7 -> 0 : l'anneau boucle)
```

Avancer le serpent d'une case, c'est « écrire la nouvelle position dans l'emplacement qui suit la tête, avancer l'indice de tête, avancer l'indice de queue ». Rien n'est copié. Le tableau est dimensionné pour le pire cas, un serpent qui remplit tout le plateau.

Vircon32 n'a pas d'adressage modulo dédié, mais il a `imod`, et la paire `iadd R, 1` / `imod R, CAP` constitue tout l'idiome. (Une taille puissance de deux permettrait d'utiliser `and R, mask` à la place, comme le fait la table des sinus du [chapitre 14](14-data-tilemaps-and-saves.fr.md#des-tables-générées) ; 544 n'en est pas une, et `imod` coûte de toute façon le même cycle unique.)

**La grille d'occupation.** Le jeu demande sans arrêt « cette case fait-elle partie du serpent ? » : pour mourir quand on se mord soi-même, et pour placer la nourriture sur une case vide. Chercher une case dans l'anneau demanderait jusqu'à 544 comparaisons. On garde plutôt un troisième tableau, `OCC`, avec un mot par case de la grille, à 1 là où se trouve le serpent. Chaque déplacement modifie au plus deux entrées (la case où entre la tête, et la case que quitte la queue), si bien que le tableau reflète toujours le serpent, et « (x, y) est-elle occupée ? » se résume à une lecture en `OCC + y * 32 + x`.

**Adressage par mots.** Toute adresse est une adresse de mot ([asmref](../asmref.fr.md#carte-de-la-mémoire-de-vircon32)) : l'élément `i` d'un tableau qui commence en `BASE` se trouve en `BASE + i`, pas en `BASE + 4 * i`. `mov R1, [R0 + BASE]` le lit, `BASE` étant un simple nombre (une adresse RAM que nous définissons par `%define`) ; cette forme ne peut pas prendre une *étiquette* comme décalage, c'est pourquoi les tables en ROM (`_dx`, `_dy`, la table de sauts) sont lues avec une petite macro qui construit d'abord l'adresse.

**L'horloge.** Le jeu tourne 60 fois par seconde, mais le serpent doit avancer de 6 à 15 cases par seconde. Le jeu compte donc les trames et n'exécute le déplacement qu'une trame sur N (un *pas fixe*). Les entrées sont tout de même lues à chaque trame, et le dessin a lieu à chaque trame.

```mermaid
flowchart LR
    A["début de trame (wait rend la main)"] --> B["lire la croix directionnelle : à chaque trame"]
    B --> C{"minuteur de pas arrivé à N ?"}
    C -- "non" --> E["dessiner"]
    C -- "oui" --> D["déplacer le serpent : toutes les N trames"]
    D --> E
    E --> F["wait"]
    F --> A
```

**Les variables.** Tout l'état du jeu vit en RAM à des adresses fixes, près de 0 (la pile est en haut de la RAM, elles ne risquent donc rien). Les scalaires viennent d'abord, puis les trois tableaux, dont les adresses sont calculées avec `%assign` pour que chaque tableau suive le précédent :

| Nom | Adresse | Signification |
|---|---|---|
| `V_HEAD`, `V_TAIL` | `0x00`, `0x01` | indices dans l'anneau de la tête et de la queue |
| `V_LEN` | `0x02` | cases couvertes par le serpent |
| `V_DIR` | `0x03` | direction : 0 droite, 1 bas, 2 gauche, 3 haut |
| `V_STEP_TIMER` | `0x04` | trames depuis le dernier déplacement |
| `V_TURN_N`, `V_TURN_Q` | `0x05`, `0x06..0x07` | le tampon de virages : combien, et lesquels |
| `V_FOOD_X`, `V_FOOD_Y` | `0x08`, `0x09` | où se trouve la nourriture |
| `V_STATE` | `0x0A` | titre, jeu ou fin de partie |
| `V_STEP_FRAMES` | `0x0B` | trames entre deux déplacements en ce moment |
| `V_EATEN`, `V_SCORE`, `V_BEST`, `V_NEW_BEST`, `V_WON` | `0x0C..0x10` | comptabilité du score |
| `BODY_X`, `BODY_Y`, `OCC` | `0x20`, puis 544 mots chacun | l'anneau (x et y) et la grille d'occupation |

Le jeu entier utilise 1 664 mots de RAM (sur 4 millions) et 990 mots de ROM pour le programme (plus la planche de sprites de 140 x 20).

## Étape 1 : une planche de sprites et ses régions

Pong pouvait dessiner avec des rectangles. Snake utilise des images. Une cartouche contient jusqu'à 256 textures ; le GPU dessine des **régions** découpées dans la texture sélectionnée (voir [8. Graphismes](08-graphics.fr.md#régions-et-points-dancrage)). Notre planche compte sept tuiles de 20 pixels sur une rangée, soit 140 sur 20 pixels : un segment de corps, une pomme, quatre têtes regardant à droite, en bas, à gauche et en haut, et une tête aux yeux barrés. Les tuiles sont dans cet ordre exprès : la tuile de tête pour la direction `d` est `TILE_HEAD + d`.

La planche est produite par [`make_assets.py`](examples/snake/make_assets.py) (Python 3, bibliothèque standard uniquement : il rastérise lui-même les tuiles et écrit le PNG avec `zlib` et `struct`), et le PNG est versionné, vous n'avez donc besoin de lancer le script que pour changer les graphismes.

`%texture TEX_SHEET "assets/snake.png"` en haut du source ajoute le PNG à la cartouche et fait de `TEX_SHEET` le numéro de la texture ([5. La chaîne de compilation](05-build-pipeline.fr.md#les-directives-de-cartouche)). Les régions ne font pas partie du PNG : le programme les définit avec des ports du GPU, et comme les tuiles forment une rangée régulière, une boucle s'en charge. Voici le programme complet de l'étape 1, [`steps/step1.asm`](examples/snake/steps/step1.asm), qui affiche toutes les tuiles :

```asm
; step1.asm : une planche de sprites et ses régions (chapitre 12, étape 1)
%include "../../lib/hw.inc"
%title   "Snake step 1"
%version 1.0
%texture TEX_SHEET "../assets/snake.png"

%define CELL        20              ; une case de la grille fait 20 x 20 pixels
%define NUM_TILES   7               ; la planche compte 7 tuiles sur une rangée

_main:
    call  _define_regions
_frame:
    CLEAR 0xFF281818
    SELECT_TEXTURE TEX_SHEET        ; la planche, pas la police du BIOS
    mov   R1, 0                     ; R1 = numéro de tuile
_show_tiles:
    out   GPU_SelectedRegion, R1    ; numéro de région = numéro de tuile
    mov   R2, R1
    imul  R2, 30
    iadd  R2, 40                    ; x = 40 + tuile * 30
    DRAW  R2, 100
    iadd  R1, 1
    mov   R2, R1
    ilt   R2, NUM_TILES             ; encore des tuiles à afficher ?
    jt    R2, _show_tiles
    wait
    jmp   _frame

; ---------------------------------------------------------------------------
; _define_regions : une région GPU par tuile de la planche ; région i = tuile i
; entrées : aucune   sorties : aucune   écrase : R0 (sélectionne la texture de la planche)
; ---------------------------------------------------------------------------
_define_regions:
    push  R1
    push  R2
    SELECT_TEXTURE TEX_SHEET
    mov   R1, 0                     ; R1 = numéro de région (et de tuile)
_define_next:
    out   GPU_SelectedRegion, R1
    mov   R2, R1
    imul  R2, CELL                  ; R2 = bord gauche de la tuile
    out   GPU_RegionMinX, R2
    out   GPU_RegionHotspotX, R2    ; point d'ancrage = coin supérieur gauche (réglé après min)
    iadd  R2, %eval(CELL - 1)       ; R2 = bord droit (inclus)
    out   GPU_RegionMaxX, R2
    out   GPU_RegionMinY, 0
    out   GPU_RegionHotspotY, 0
    out   GPU_RegionMaxY, %eval(CELL - 1)
    iadd  R1, 1
    mov   R2, R1
    ilt   R2, NUM_TILES
    jt    R2, _define_next
    pop   R2
    pop   R1
    ret
```

* `_define_regions` sélectionne la texture, puis pour chaque numéro de tuile `R1` sélectionne la région `R1` et écrit ses coins (`GPU_RegionMinX` .. `GPU_RegionMaxY`, bornes incluses, en pixels de texture) et son **point d'ancrage** (*hotspot*), le point de la région qui tombe sur la position de dessin. Le point d'ancrage est le coin supérieur gauche de la tuile, donc dessiner en `(x, y)` place le coin supérieur gauche de la tuile en `(x, y)`.
* Numéro de région = numéro de tuile. Cela garde le reste du programme simple : `out GPU_SelectedRegion, R0` avec `R0` contenant un numéro de tuile.
* `%eval(CELL - 1)` est nécessaire parce que l'assembleur n'a pas d'expressions : `iadd R2, CELL - 1` serait une erreur de syntaxe ([6. Le préprocesseur](06-preprocessor-and-macros.fr.md#définitions-et-expressions)).
* Il faut resélectionner la texture au moment de dessiner : les routines de texte de `examples/lib/text.asm` sélectionnent la texture de la police du BIOS, si bien que chaque routine de dessin du jeu qui dessine des sprites commence par `SELECT_TEXTURE TEX_SHEET`.

**Vous devriez maintenant voir** sept tuiles alignées sur un fond sombre.

## Étape 2 : le serpent comme tampon circulaire

Passons au modèle de données, [`steps/step2.asm`](examples/snake/steps/step2.asm). Les constantes et les variables viennent en premier :

```asm
; Constantes
; ---------------------------------------------------------------------------
%define CELL        20              ; une case de la grille fait 20 x 20 pixels
%define GRID_W      32              ; 32 colonnes ...
%define GRID_H      17              ; ... et 17 rangées sous une bande HUD de 20 pixels
%define FIELD_Y     20              ; y à l'écran du haut de la grille
%assign CAP         GRID_W * GRID_H ; le plus de cases que le serpent pourra jamais remplir : 544

%define DIR_RIGHT   0               ; les directions tournent dans le sens horaire à partir de « droite »
%define DIR_DOWN    1
%define DIR_LEFT    2
%define DIR_UP      3

%define TILE_BODY   0               ; la planche de sprites : numéro de région = numéro de tuile
%define TILE_FOOD   1
%define TILE_HEAD   2               ; 2..5 : droite, bas, gauche, haut
%define TILE_DEAD   6
%define NUM_TILES   7

; ---------------------------------------------------------------------------
; Variables en RAM (un mot chacune, adresses à partir de 0)
; ---------------------------------------------------------------------------
%define V_HEAD      0x00            ; indice de la tête dans l'anneau
%define V_TAIL      0x01            ; indice de la queue dans l'anneau
%define V_LEN       0x02            ; nombre de cases couvertes par le serpent
%define V_DIR       0x03            ; direction, DIR_*
%assign BODY_X      0x20            ; tampon circulaire : x de chaque case du corps   (CAP mots)
%assign BODY_Y      BODY_X + CAP    ; tampon circulaire : y de chaque case du corps   (CAP mots)
```

Les directions tournent **dans le sens horaire à partir de la droite**, de 0 à 3. Cet ordre fait de la tuile de tête `TILE_HEAD + dir`, et l'opposé de `d` est `(d + 2) mod 4`.

`CAP` est défini par `%assign` plutôt que par `%define` : `%define` est du texte lié tardivement, `%assign` calcule le nombre tout de suite, et `BODY_Y = BODY_X + CAP` a besoin d'un vrai nombre pour devenir l'adresse du tableau suivant ([6. Le préprocesseur](06-preprocessor-and-macros.fr.md#définitions-et-expressions)).

Le serpent démarre sous la forme de trois cases au milieu du terrain. La RAM est à zéro au démarrage, on ne règle donc que les mots intéressants :

```asm
; ---------------------------------------------------------------------------
; _new_game : un serpent de 3 cases au milieu du terrain, orienté vers la droite
; entrées : aucune   sorties : aucune   écrase : rien
; ---------------------------------------------------------------------------
_new_game:
    push  R0
    push  R1
    mov   R0, 0                     ; R0 = numéro d'emplacement, de 0 (queue) à 2 (tête)
.cell:
    mov   R1, R0
    iadd  R1, 9
    mov   [R0 + BODY_X], R1         ; x = 9, 10, 11 ...
    mov   R1, 8
    mov   [R0 + BODY_Y], R1         ; ... tous sur la rangée 8
    iadd  R0, 1
    mov   R1, R0
    ilt   R1, 3
    jt    R1, .cell
    mov   R0, 0
    mov   [V_TAIL], R0
    mov   [V_DIR], R0               ; DIR_RIGHT
    mov   R0, 2
    mov   [V_HEAD], R0
    mov   R0, 3
    mov   [V_LEN], R0
    pop   R1
    pop   R0
    ret
```

La boucle écrit les emplacements 0, 1 et 2 des deux tableaux ; l'emplacement 0 est la queue et l'emplacement 2 la tête, d'où `V_TAIL = 0`, `V_HEAD = 2`.

Le dessin parcourt l'anneau depuis la queue, et dessine la tête à part pour qu'elle ait sa propre image :

```asm
; ---------------------------------------------------------------------------
; _draw_tile : dessine la tuile R0 à la case de grille (R1, R2)
; entrées : R0 = numéro de tuile (région), R1 = x, R2 = y en cases   sorties : aucune
; écrase : rien (la texture de la planche doit être sélectionnée)
; ---------------------------------------------------------------------------
_draw_tile:
    push  R1
    push  R2
    imul  R1, CELL                  ; case -> pixels
    imul  R2, CELL
    iadd  R2, FIELD_Y
    out   GPU_SelectedRegion, R0
    DRAW  R1, R2
    pop   R2
    pop   R1
    ret

; ---------------------------------------------------------------------------
; _draw_snake : parcourt l'anneau depuis la queue ; la tête a sa propre image
; entrées : aucune   sorties : aucune   écrase : rien (sélectionne la texture de la planche)
; ---------------------------------------------------------------------------
_draw_snake:
    push  R0
    push  R1
    push  R2
    push  R3
    push  R4
    SELECT_TEXTURE TEX_SHEET
    mov   R3, [V_TAIL]              ; R3 = indice dans l'anneau de la case dessinée
    mov   R4, [V_LEN]
    isub  R4, 1                     ; R4 = cases du corps, sans compter la tête
    jf    R4, .head
.body:
    mov   R0, TILE_BODY
    mov   R1, [R3 + BODY_X]
    mov   R2, [R3 + BODY_Y]
    call  _draw_tile
    iadd  R3, 1                     ; emplacement suivant ...
    imod  R3, CAP                   ; ... et 543 + 1 revient à 0
    isub  R4, 1
    jt    R4, .body
.head:
    mov   R0, [V_DIR]
    iadd  R0, TILE_HEAD             ; la tuile de tête pour cette direction
    mov   R3, [V_HEAD]
    mov   R1, [R3 + BODY_X]
    mov   R2, [R3 + BODY_Y]
    call  _draw_tile
    pop   R4
    pop   R3
    pop   R2
    pop   R1
    pop   R0
    ret
```

La ligne importante est `imod R3, CAP` : après l'emplacement 543 revient l'emplacement 0. `_draw_tile` convertit une case de la grille en pixels (`x * 20`, `20 + y * 20`) et dessine la région contenue dans `R0` ; remarquez que, comme toutes les routines de ce chapitre qui ne disent pas le contraire, elle préserve les registres qu'elle utilise (`push` / `pop`), comme le demande la [convention de registres](04-assembly-essentials.fr.md#une-convention-pour-les-registres).

**Vous devriez maintenant voir** un serpent de trois segments tourné vers la droite, et une ligne sous la bande du score. Il ne bouge pas encore.

## Étape 3 : avancer à pas fixe

[`steps/step3.asm`](examples/snake/steps/step3.asm) ajoute l'horloge et le déplacement. D'abord deux petites tables en ROM, le pas pour chaque direction, et une macro pour les lire :

```asm
; LOOKUP dst, table, index : dst = table[index]  (entrées d'un mot, en ROM ou en RAM)
; On ne peut pas ajouter un registre à une étiquette entre [ ], donc on construit d'abord l'adresse.
%macro LOOKUP 3
  %ifidn %1, %3
    %error "LOOKUP: the destination and the index must be different registers"
  %endif
    mov   %1, %2                    ; adresse de la table
    iadd  %1, %3                    ; ... de son index-ième mot
    mov   %1, [%1]                  ; ... et son contenu
%endmacro
```

```asm
; Données : le pas pour chaque direction (droite, bas, gauche, haut), en ROM
; ---------------------------------------------------------------------------
_dx:
    integer  1, 0, -1, 0
_dy:
    integer  0, 1, 0, -1
```

`LOOKUP R6, _dx, R5` signifie `R6 = _dx[R5]` : `_dx` est une étiquette en ROM, et `[reg + offset]` ne peut pas prendre une étiquette comme décalage ; la macro charge donc l'adresse de la table, ajoute l'indice, et lit à l'adresse obtenue. (Elle refuse `LOOKUP R3, _dx, R3` avec un `%error`, car le registre de destination est écrasé avant que l'indice ne soit utilisé.) Une consultation de table remplace un branchement à quatre voies sur la direction.

La mise à jour s'exécute une fois par trame et compte jusqu'à `START_STEP` ; le déplacement, c'est le tampon circulaire à l'œuvre :

```asm
; ---------------------------------------------------------------------------
; _update : exécutée une fois par trame ; le serpent ne bouge que toutes les START_STEP trames
; entrées : aucune   sorties : aucune   écrase : R0-R3
; ---------------------------------------------------------------------------
_update:
    mov   R0, [V_STEP_TIMER]
    iadd  R0, 1
    mov   R1, R0
    ilt   R1, START_STEP            ; les comparaisons écrasent leur premier opérande,
    jt    R1, .store                ; nous avons donc comparé une copie
    call  _move_snake
    mov   R0, 0                     ; recommencer à compter
.store:
    mov   [V_STEP_TIMER], R0
    ret

; ---------------------------------------------------------------------------
; _move_snake : un pas du jeu. Avance la tête d'une case et fait suivre la queue
; derrière elle : le tampon circulaire glisse et rien n'est copié.
; entrées : aucune   sorties : aucune   écrase : R0-R3
; ---------------------------------------------------------------------------
_move_snake:
    mov   R2, [V_HEAD]
    mov   R0, [R2 + BODY_X]         ; R0 = x de la tête
    mov   R1, [R2 + BODY_Y]         ; R1 = y de la tête
    mov   R2, [V_DIR]
    LOOKUP R3, _dx, R2
    iadd  R0, R3                    ; R0 = nouveau x de la tête
    LOOKUP R3, _dy, R2
    iadd  R1, R3                    ; R1 = nouveau y de la tête
    mov   R3, R0
    ilt   R3, 0                     ; sorti par la gauche ?
    jt    R3, .wall
    mov   R3, R0
    ige   R3, GRID_W                ; sorti par la droite ?
    jt    R3, .wall
    mov   R3, R1
    ilt   R3, 0                     ; sorti par le haut ?
    jt    R3, .wall
    mov   R3, R1
    ige   R3, GRID_H                ; sorti par le bas ?
    jt    R3, .wall
    mov   R2, [V_TAIL]
    iadd  R2, 1
    imod  R2, CAP
    mov   [V_TAIL], R2              ; la queue avance ...
    mov   R2, [V_HEAD]
    iadd  R2, 1
    imod  R2, CAP
    mov   [V_HEAD], R2              ; ... et la tête prend l'emplacement suivant
    mov   [R2 + BODY_X], R0
    mov   [R2 + BODY_Y], R1
    ret
.wall:
    call  _new_game                 ; pour l'instant, un mur relance simplement la partie
    ret
```

Lisez `_move_snake` en trois phases. *Calculer* la nouvelle case de la tête à partir de l'ancienne. La *tester* contre les murs (quatre comparaisons ; chacune copie d'abord la valeur dans un registre de travail, car une comparaison écrase son premier opérande : [asmref](../asmref.fr.md#pièges-et-détails-matériels)). *Valider* : avancer l'indice de queue et l'indice de tête avec `iadd` / `imod`, et écrire la nouvelle position dans l'emplacement de la tête. Le serpent glisse et rien n'est copié. Pour l'instant, un mur relance simplement la partie.

Les en-têtes des routines indiquent `clobbers: R0-R3`. La convention de cette série est qu'une routine préserve ce qu'elle ne renvoie pas, sauf si son en-tête dit le contraire ; les grosses routines de logique de jeu appelées une seule fois depuis la boucle principale le disent et utilisent librement les registres, ce qui coûte moins cher que de sauvegarder dix registres autour d'un code que personne d'autre n'utilise.

À 60 trames par seconde et avec un pas de 10 trames, le serpent avance de 6 cases par seconde.

**Vous devriez maintenant voir** le serpent ramper vers la droite, une case à la fois, jusqu'à atteindre le mur ; la partie recommence alors.

## Étape 4 : diriger, avec un tampon de virages

Le code d'entrée évident, « si Haut est pressé et que la direction n'est pas Bas, mettre la direction à Haut », a deux bogues, tous deux causés par l'écart entre les entrées (60 fois par seconde) et le déplacement (6 fois par seconde) :

* Le joueur se dirige vers la droite et tape rapidement Haut puis Gauche, *dans un même pas*. Si chaque appui est vérifié par rapport à la direction du *dernier déplacement* (droite), Haut est accepté et Gauche est rejeté comme demi-tour : le second appui est perdu. Si chaque appui est vérifié par rapport à la *dernière direction demandée* et appliqué immédiatement, Haut est accepté, puis Gauche est accepté (ce n'est pas l'opposé de Haut), et le déplacement suivant part à gauche, droit dans le cou.
* Un appui fait entre deux pas est perdu si l'on ne regarde les boutons qu'au moment où le serpent bouge.

Le remède consiste à lire les boutons **à chaque trame** et à garder une petite **file de virages en attente**. Chaque nouveau virage est validé par rapport à la direction que le serpent *aura* quand il arrivera à ce virage (la dernière direction en file, ou la direction actuelle si la file est vide), et chaque déplacement consomme un virage en tête de file.

```mermaid
sequenceDiagram
    participant P as Joueur
    participant Q as file de virages
    participant S as serpent (bouge toutes les 10 trames)
    Note over S: direction droite
    P->>Q: Haut (valide par rapport à : droite)
    P->>Q: Gauche (valide par rapport à : haut)
    S->>Q: le pas suivant prend Haut
    Note over S: direction haut
    S->>Q: le pas suivant prend Gauche
    Note over S: direction gauche, pas de demi-tour
```

La file contient au plus deux virages, deux mots de RAM (`V_TURN_Q`, `V_TURN_Q + 1`) et un compteur (`V_TURN_N`). Au-delà de deux, le serpent continuerait à tourner bien après que le joueur a lâché. Dans [`steps/step4.asm`](examples/snake/steps/step4.asm) :

```asm
; CHECK_BUTTON port, dir : si le bouton a été pressé à cette trame, mettre un virage en file
%macro CHECK_BUTTON 2
    PRESSED R1, %1                  ; R1 = 1 seulement à la première trame où il est enfoncé
    jf    R1, %%skip
    mov   R0, %2
    call  _try_turn
%%skip:
%endmacro
```

```asm
; ---------------------------------------------------------------------------
; _read_input : met en file un virage pour chaque direction de la croix pressée à cette trame
; entrées : aucune   sorties : aucune   écrase : R0, R1
; ---------------------------------------------------------------------------
_read_input:
    SELECT_PAD 0
    CHECK_BUTTON INP_GamepadLeft,  DIR_LEFT
    CHECK_BUTTON INP_GamepadRight, DIR_RIGHT
    CHECK_BUTTON INP_GamepadUp,    DIR_UP
    CHECK_BUTTON INP_GamepadDown,  DIR_DOWN
    ret

; ---------------------------------------------------------------------------
; _try_turn : met en file un virage vers la direction R0. Il est vérifié par rapport à
; la direction que le serpent AURA en y arrivant (le dernier virage en file, ou la
; direction actuelle si la file est vide) : une répétition ou un demi-tour est ignoré.
; entrées : R0 = DIR_*   sorties : aucune   écrase : rien
; ---------------------------------------------------------------------------
_try_turn:
    push  R1
    push  R2
    push  R3
    mov   R1, [V_DIR]               ; R1 = la direction à comparer
    mov   R2, [V_TURN_N]            ; R2 = virages déjà en file
    jf    R2, .compare
    mov   R3, R2
    isub  R3, 1
    mov   R1, [R3 + V_TURN_Q]       ; ... ou le dernier virage en file
.compare:
    mov   R3, R0
    ieq   R3, R1                    ; encore la même direction ?
    jt    R3, .done
    mov   R3, R1
    iadd  R3, 2
    imod  R3, 4                     ; (d + 2) % 4 est la direction opposée
    ieq   R3, R0
    jt    R3, .done
    mov   R3, R2
    ilt   R3, 2                     ; de la place pour un de plus ?
    jf    R3, .done
    mov   [R2 + V_TURN_Q], R0       ; file[n] = d
    iadd  R2, 1
    mov   [V_TURN_N], R2
.done:
    pop   R3
    pop   R2
    pop   R1
    ret
```

* Les quatre boutons sont quatre **noms de port** différents (`INP_GamepadLeft` ...), et `in` prend un nom ou un numéro de port connu à l'assemblage, pas un registre. Une macro, `CHECK_BUTTON`, développe donc les mêmes quelques lignes quatre fois, avec une étiquette privée `%%skip` dans chaque expansion ([6. Le préprocesseur](06-preprocessor-and-macros.fr.md#étiquettes-locales)). `PRESSED` (de `hw.inc`) lit le port et teste `== 1` : un port de manette renvoie depuis combien de trames le bouton est maintenu, donc 1 veut dire « enfoncé à cette trame », et un bouton maintenu met un seul virage en file, pas soixante ([9. Entrées](09-input.fr.md#maintenu-pressé-et-relâché)).
* `_try_turn` charge la direction de référence (`R1`), rejette la même direction et la direction opposée (`(d + 2) mod 4`), et ajoute le virage s'il y a de la place. L'indice de file `R2` sert aussi de compteur : l'emplacement `n` est en `V_TURN_Q + n`.

Le déplacement retire un virage en tête de file au début de chaque pas (la file a deux emplacements, donc « décaler vers le bas » se résume à une copie) :

```asm
_move_snake:
    mov   R0, [V_TURN_N]            ; prendre un virage en attente, s'il y en a un
    jf    R0, .heading
    mov   R1, [V_TURN_Q]
    mov   [V_DIR], R1               ; il devient la direction
    mov   R1, [%eval(V_TURN_Q + 1)]
    mov   [V_TURN_Q], R1            ; le second virage passe en tête
    isub  R0, 1
    mov   [V_TURN_N], R0
```

et `_update` appelle `_read_input` *avant* le minuteur de pas, pour qu'elle s'exécute à chaque trame.

**Vous devriez maintenant voir** un serpent que vous pouvez diriger avec la croix directionnelle. Haut puis Gauche en succession rapide deviennent deux virages sur deux pas consécutifs, et presser la direction opposée à la vôtre ne fait rien.

## Étape 5 : nourriture, croissance et collisions

[`steps/step5.asm`](examples/snake/steps/step5.asm) ajoute la grille d'occupation, la nourriture et les règles. D'abord une macro, `CELL_OF dst, x, y`, qui calcule `y * GRID_W + x` : l'emplacement de `OCC` correspondant à une case.

```asm
; CELL_OF dst, x, y : dst = y * GRID_W + x, l'emplacement de la table d'occupation pour une case
%macro CELL_OF 3
  %ifidn %1, %2
    %error "CELL_OF: the destination and x must be different registers"
  %endif
    mov   %1, %3
    imul  %1, GRID_W
    iadd  %1, %2
%endmacro
```

**Commencer une partie** efface toute la grille avec `sets` (une seule instruction : `SR` est la valeur, `DR` la première adresse, `CR` le nombre de mots) et marque les trois cases de départ :

```asm
; ---------------------------------------------------------------------------
; _new_game : un serpent de 3 cases au milieu du terrain, orienté vers la droite, et
; le premier morceau de nourriture
; entrées : aucune   sorties : aucune   écrase : R0-R4 (R11-R13 sont sauvegardés)
; ---------------------------------------------------------------------------
_new_game:
    push  CR
    push  SR
    push  DR
    mov   SR, 0                     ; SETS : la valeur à écrire ...
    mov   DR, OCC                   ; ... où commencer ...
    mov   CR, CAP                   ; ... et combien de mots : effacer toute la table
    sets
    pop   DR
    pop   SR
    pop   CR
    mov   R0, 0                     ; R0 = numéro d'emplacement, de 0 (queue) à 2 (tête)
.cell:
    mov   R1, R0
    iadd  R1, 9
    mov   [R0 + BODY_X], R1         ; x = 9, 10, 11 ...
    mov   R2, 8
    mov   [R0 + BODY_Y], R2         ; ... tous sur la rangée 8
    CELL_OF R3, R1, R2
    mov   R4, 1
    mov   [R3 + OCC], R4            ; le serpent couvre ces cases
    iadd  R0, 1
    mov   R1, R0
    ilt   R1, 3
    jt    R1, .cell
    mov   R0, 0
    mov   [V_TAIL], R0
    mov   [V_DIR], R0               ; DIR_RIGHT
    mov   [V_STEP_TIMER], R0
    mov   [V_TURN_N], R0            ; aucun virage en file
    mov   R0, 2
    mov   [V_HEAD], R0
    mov   R0, 3
    mov   [V_LEN], R0
    call  _place_food
    ret
```

`CR`, `SR` et `DR` sont les registres `R11` à `R13` ([asmref](../asmref.fr.md#opérations-sur-les-chaînes)) ; `sets` et `movs` les utilisent implicitement, nous les sauvegardons donc et les restaurons autour de l'appel. `sets` et `movs` traitent toujours au moins un mot, même lorsque le compteur vaut 0 : il ne faut donc jamais les utiliser pour une copie « vide » sans garde.

**Placer la nourriture** doit éviter le corps. L'approche facile, *tirer des cases au hasard jusqu'à en trouver une libre*, marche jusqu'à ce que le serpent couvre la majeure partie du plateau, puis perd du temps, sans borne sur son temps d'exécution. Une meilleure approche utilise exactement un nombre aléatoire : compter les cases libres, choisir la k-ième, et parcourir la grille d'occupation jusqu'à l'atteindre :

```asm
; ---------------------------------------------------------------------------
; _place_food : met de la nourriture sur une case aléatoire que le serpent ne couvre pas. Au lieu
; de deviner jusqu'à tomber sur une case libre, on compte les cases libres, on choisit la k-ième
; avec un seul nombre aléatoire, et on parcourt la table d'occupation pour la trouver.
; entrées : aucune   sorties : aucune   écrase : R0-R2
; ---------------------------------------------------------------------------
_place_food:
    in    R0, RNG_CurrentValue      ; un nombre de 1 à 2^31 - 2
    mov   R1, CAP
    mov   R2, [V_LEN]
    isub  R1, R2                    ; R1 = cases libres (le serpent en couvre LEN)
    imod  R0, R1                    ; 0 .. libres - 1
    iadd  R0, 1                     ; R0 = k, 1 .. libres
    mov   R1, 0                     ; R1 = la case examinée
.walk:
    mov   R2, [R1 + OCC]
    jt    R2, .next                 ; couverte par le serpent : non comptée
    isub  R0, 1
    jf    R0, .found                ; c'était la k-ième case libre
.next:
    iadd  R1, 1
    jmp   .walk                     ; se termine : il y a toujours k cases libres à trouver
.found:
    mov   R2, R1
    imod  R2, GRID_W                ; x = case % 32
    mov   [V_FOOD_X], R2
    idiv  R1, GRID_W                ; y = case / 32
    mov   [V_FOOD_Y], R1
    ret
```

`RNG_CurrentValue` lit un nombre de 1 à 2 147 483 646 ([asmref](../asmref.fr.md#rng)) ; `imod` par un petit nombre est la manière recommandée de le ramener à un intervalle (les bits de poids faible de ce générateur sont faibles, un masquage avec `and` serait donc pire). `CAP - len` est le nombre de cases libres, `k` va de 1 à ce nombre, et le parcours visite au plus 544 cases, une fois par morceau de nourriture. Comme nous divisons par `CAP - len`, ce nombre ne doit jamais être nul : le déplacement s'en assure, plus bas.

**La croissance et les collisions** se traitent ensemble dans le déplacement. Quand la tête entre dans une nouvelle case `(nx, ny)` :

* hors de la grille : mourir ;
* occupée par le serpent : mourir, avec une exception, ci-dessous ;
* la nourriture : grandir, c'est-à-dire *ne pas déplacer la queue* ;
* sinon : se déplacer normalement.

L'exception : quand le serpent ne grandit pas, sa queue quitte une case à l'instant même où sa tête en entre dans une, la tête peut donc entrer dans la case que la queue s'apprête à libérer (un serpent qui court après sa propre queue autour d'un bloc de 2 x 2 est légal). La routine, avec les registres qu'elle utilise détaillés dans les commentaires :

```asm
; ---------------------------------------------------------------------------
; _move_snake : un pas du jeu. Prend un virage en attente ; avance la tête d'une
; case ; puis soit grandit (la tête est sur la nourriture : la queue ne bouge pas),
; soit fait suivre la queue derrière elle.
; entrées : aucune   sorties : aucune   écrase : R0-R6
; ---------------------------------------------------------------------------
_move_snake:
    mov   R0, [V_TURN_N]            ; prendre un virage en attente, s'il y en a un
    jf    R0, .heading
    mov   R1, [V_TURN_Q]
    mov   [V_DIR], R1               ; il devient la direction
    mov   R1, [%eval(V_TURN_Q + 1)]
    mov   [V_TURN_Q], R1            ; le second virage passe en tête
    isub  R0, 1
    mov   [V_TURN_N], R0
.heading:
    mov   R5, [V_HEAD]
    mov   R0, [R5 + BODY_X]         ; R0 = x de la tête
    mov   R1, [R5 + BODY_Y]         ; R1 = y de la tête
    mov   R5, [V_DIR]
    LOOKUP R6, _dx, R5
    iadd  R0, R6                    ; R0 = nouveau x de la tête
    LOOKUP R6, _dy, R5
    iadd  R1, R6                    ; R1 = nouveau y de la tête
    mov   R6, R0
    ilt   R6, 0                     ; sorti par la gauche ?
    jt    R6, .die
    mov   R6, R0
    ige   R6, GRID_W                ; sorti par la droite ?
    jt    R6, .die
    mov   R6, R1
    ilt   R6, 0                     ; sorti par le haut ?
    jt    R6, .die
    mov   R6, R1
    ige   R6, GRID_H                ; sorti par le bas ?
    jt    R6, .die

    CELL_OF R2, R0, R1              ; R2 = la case où entre la tête
    mov   R3, [V_FOOD_X]
    ieq   R3, R0
    mov   R6, [V_FOOD_Y]
    ieq   R6, R1
    and   R3, R6                    ; R3 = 1 si cette case contient la nourriture (on grandit)
    mov   R5, [V_TAIL]
    mov   R4, [R5 + BODY_Y]
    imul  R4, GRID_W
    mov   R6, [R5 + BODY_X]
    iadd  R4, R6                    ; R4 = la case où se trouve la queue

    mov   R5, [R2 + OCC]
    jf    R5, .free                 ; case vide : très bien
    jt    R3, .die                  ; (la nourriture n'est jamais sur le serpent, mais prudence)
    mov   R5, R2
    ine   R5, R4                    ; la seule case occupée où l'on peut entrer est celle de la queue :
    jt    R5, .die                  ; elle est libérée à ce pas même
.free:
    jt    R3, .head                 ; on grandit : la queue ne bouge pas
    mov   R5, 0
    mov   [R4 + OCC], R5            ; libérer la case de la queue AVANT de marquer celle de la tête
    mov   R5, [V_TAIL]
    iadd  R5, 1
    imod  R5, CAP
    mov   [V_TAIL], R5
.head:
    mov   R5, [V_HEAD]
    iadd  R5, 1
    imod  R5, CAP
    mov   [V_HEAD], R5
    mov   [R5 + BODY_X], R0
    mov   [R5 + BODY_Y], R1
    mov   R5, 1
    mov   [R2 + OCC], R5
    jf    R3, .done
    mov   R5, [V_LEN]               ; on a mangé : une case de plus
    iadd  R5, 1
    mov   [V_LEN], R5
    ige   R5, CAP                   ; le plateau est plein : nulle part où mettre la nourriture
    jt    R5, .die
    call  _place_food               ; (après l'enregistrement de la tête, pour que la nourriture
.done:                              ;  ne puisse jamais apparaître dessous)
    ret
.die:
    call  _new_game                 ; pour l'instant : on recommence
    ret
```

L'ordre des trois écritures compte : la case de la queue est libérée *avant* que celle de la tête ne soit marquée, sinon une tête entrant dans l'ancienne case de la queue serait effacée de `OCC` au même instant. La nouvelle nourriture est placée *après* l'enregistrement de la tête, pour qu'elle ne puisse jamais tomber sous la tête. Et lorsque le serpent a grandi jusqu'à remplir les 544 cases, il ne reste aucune case libre (`imod` par zéro est une erreur CPU, [asmref](../asmref.fr.md#codes-derreur-du-cpu)) : ce cas est donc détecté d'abord.

`_draw_food` est un `_draw_snake` en miniature ; `_draw` l'appelle avant le serpent.

**Vous devriez maintenant voir** une pomme à un endroit aléatoire. La manger allonge le serpent d'une case, et une nouvelle pomme apparaît sur une case libre. Foncer dans le mur ou dans votre propre corps relance la partie. (Tant que l'étape 6 n'a pas initialisé le générateur, la première pomme est toujours en haut à gauche : la première valeur qu'il renvoie est 1, donc `k = 1 mod 541 + 1 = 2`, la deuxième case libre.)

## Étape 6 : états et fin de partie

Comme Pong, le jeu a besoin d'états : un titre, le jeu, et un écran de fin de partie qui ne relance pas tout de suite.

```mermaid
stateDiagram-v2
    [*] --> Title
    Title --> Play: START
    Play --> Over: mur, son propre corps ou plateau plein
    Over --> Title: START
```

Le [chapitre 7](07-game-loop-and-timing.fr.md#machines-à-états) aiguille selon l'état avec une table de sauts ; c'est la même idée. Une table de *pointeurs* en ROM contient la routine de mise à jour de chaque état, indexée par le numéro d'état, et `_update` se résume à une consultation de table et un saut ([`steps/step6.asm`](examples/snake/steps/step6.asm)) :

```asm
; La routine de mise à jour de chaque état, indexée par STATE_* : une table de sauts
_update_table:
    pointer  _update_title, _update_play, _update_over
```

```asm
; ---------------------------------------------------------------------------
; _update : exécutée une fois par trame : saute à la routine de mise à jour de l'état courant
; entrées : aucune   sorties : aucune   écrase : R0-R6 (ce qu'écrase la routine)
; ---------------------------------------------------------------------------
_update:
    mov   R0, [V_STATE]
    LOOKUP R1, _update_table, R0    ; R1 = l'adresse de la routine de cet état
    jmp   R1                        ; un saut, pas un appel : son ret revient à notre appelant

; ---------------------------------------------------------------------------
; _update_title : START lance une partie
; ---------------------------------------------------------------------------
_update_title:
    SELECT_PAD 0
    PRESSED R0, INP_GamepadButtonStart
    jf    R0, .wait
    in    R0, TIM_FrameCounter      ; le temps de réaction du joueur est notre entropie :
    out   RNG_CurrentValue, R0      ; initialiser le générateur, pour que chaque partie diffère
    call  _new_game
.wait:
    ret

; ---------------------------------------------------------------------------
; _update_play : lit la croix à chaque trame, déplace le serpent toutes les START_STEP
; ---------------------------------------------------------------------------
_update_play:
    call  _read_input               ; à chaque trame : un appui bref ne doit pas se perdre
    mov   R0, [V_STEP_TIMER]
    iadd  R0, 1
    mov   R1, R0
    ilt   R1, START_STEP            ; les comparaisons écrasent leur premier opérande,
    jt    R1, .store                ; nous avons donc comparé une copie
    call  _move_snake
    mov   R0, 0                     ; recommencer à compter
.store:
    mov   [V_STEP_TIMER], R0
    ret

; ---------------------------------------------------------------------------
; _update_over : START revient au titre
; ---------------------------------------------------------------------------
_update_over:
    SELECT_PAD 0
    PRESSED R0, INP_GamepadButtonStart
    jf    R0, .wait
    mov   R0, STATE_TITLE
    mov   [V_STATE], R0
.wait:
    ret

; ---------------------------------------------------------------------------
; _game_over : le serpent a heurté un mur ou lui-même, ou a rempli le plateau
; entrées : aucune   sorties : aucune   écrase : R0
; ---------------------------------------------------------------------------
_game_over:
    mov   R0, STATE_OVER
    mov   [V_STATE], R0
    ret
```

* `jmp R1` au lieu de `call R1` : un *saut terminal* (*tail jump*). La routine de l'état se termine par `ret`, qui revient directement à celui qui a appelé `_update`. Une adresse de retour de moins sur la pile, une instruction de moins.
* Sur l'écran titre, START initialise le générateur avec `TIM_FrameCounter`. Personne ne peut prédire combien de trames le joueur mettra à presser START, donc chaque partie a des pommes différentes. (Écrire une graine dans `RNG_CurrentValue` ignore un 0 et efface le bit de signe.)
* `_new_game` se termine désormais en mettant `V_STATE` à `STATE_PLAY`, et `_move_snake` appelle `_game_over` au lieu de `_new_game` quand le serpent meurt ; remplir le plateau met d'abord `V_WON` à 1 (la seule manière de gagner à Snake).

Le dessin apprend lui aussi à connaître les états, avec un test `ieq` / `jt` sur `V_STATE` et le même aiguillage par comparaison pour les trois écrans ; le texte passe par `PRINT_CENTERED y, string`, une macro autour du `_print_centered` de `text.asm`. La tête morte est dessinée avec les yeux barrés quand l'état est « fin de partie » et que `V_WON` vaut 0 :

```asm
    mov   R0, [V_DIR]
    iadd  R0, TILE_HEAD             ; la tuile de tête pour cette direction
    mov   R1, [V_STATE]
    ieq   R1, STATE_OVER
    mov   R2, [V_WON]
    bnot  R2                        ; R2 = 1 si nous n'avons PAS gagné
    and   R1, R2
    jf    R1, .alive
    mov   R0, TILE_DEAD             ; mort : yeux barrés
.alive:
```

`bnot` est le non booléen (0 devient 1, tout le reste 0).

**Vous devriez maintenant voir** un écran titre ; START lance une partie ; une collision fige le plateau, la tête affichant des yeux barrés et un message « GAME OVER », et START revient au titre.

## Étape 7 : score, vitesse et HUD

Le score est simple : 10 points par morceau de nourriture, et chaque quatrième morceau rend le serpent plus rapide d'une trame, jusqu'à une limite de 4 trames par pas (15 cases par seconde). Dans [`steps/step7.asm`](examples/snake/steps/step7.asm), la branche de croissance de `_move_snake` gagne :

```asm
    mov   R6, [V_SCORE]
    iadd  R6, POINTS
    mov   [V_SCORE], R6
    mov   R6, [V_EATEN]
    iadd  R6, 1
    mov   [V_EATEN], R6
    imod  R6, FOODS_PER_SPEEDUP     ; chaque 4e morceau de nourriture ...
    jt    R6, .speed_ok
    mov   R6, [V_STEP_FRAMES]
    mov   R4, R6
    igt   R4, MIN_STEP              ; ... si nous ne sommes pas encore à la limite ...
    jf    R4, .speed_ok
    isub  R6, 1                     ; ... rend le serpent plus rapide d'une trame
    mov   [V_STEP_FRAMES], R6
```

`imod R6, FOODS_PER_SPEEDUP` laisse 0 à chaque quatrième morceau, `jt` saute l'accélération sinon, et `V_STEP_FRAMES` (auquel `_update_play` se compare désormais au lieu de la constante) diminue de un. `_game_over` conserve le meilleur score :

```asm
; ---------------------------------------------------------------------------
; _game_over : le serpent a heurté un mur ou lui-même, ou a rempli le plateau
; entrées : aucune   sorties : aucune   écrase : R0, R1
; ---------------------------------------------------------------------------
_game_over:
    mov   R0, [V_SCORE]
    mov   R1, [V_BEST]
    igt   R0, R1                    ; un nouveau record ?
    jf    R0, .over
    mov   R0, [V_SCORE]
    mov   [V_BEST], R0
    mov   R0, 1
    mov   [V_NEW_BEST], R0
.over:
    mov   R0, STATE_OVER
    mov   [V_STATE], R0
    ret
```

**Le HUD.** Ici, l'assembleur a un avantage discret sur un langage doté de chaînes. Pour dessiner « SCORE 120   BEST 340 », il n'y a rien à construire : les mots sont des chaînes en ROM et les nombres sont convertis en chiffres *au moment où on les dessine*, par `_print_int` ([`examples/lib/text.asm`](examples/lib/text.asm)). Les deux routines de texte renvoient, dans `R0`, la position x juste après ce qu'elles ont dessiné, si bien que les morceaux s'enchaînent :

```asm
; ---------------------------------------------------------------------------
; _draw_hud : « SCORE n   BEST n » dans la bande au-dessus du terrain. Le texte vient
; de la ROM et les nombres sont convertis en chiffres au moment où on les dessine.
; entrées : aucune   sorties : aucune   écrase : R0-R2
; ---------------------------------------------------------------------------
_draw_hud:
    mov   R0, 8
    mov   R1, 0
    mov   R2, _str_score
    call  _print_string             ; renvoie R0 = x après le texte
    mov   R2, [V_SCORE]
    call  _print_int
    mov   R2, _str_hud_best
    call  _print_string
    mov   R2, [V_BEST]
    call  _print_int
    ret
```

Rien n'est alloué, donc rien ne peut fuir : aucune trame du jeu ne coûte plus de mémoire qu'une autre, parce que le jeu n'a aucun allocateur.

**Vous devriez maintenant voir** le score dans le coin augmenter à mesure que vous mangez, le meilleur score à côté, et le serpent accélérer régulièrement. Un nouveau record affiche « NEW BEST SCORE! » sur l'écran de fin de partie.

![Fin de partie après un record : la tête morte, les trois lignes de texte, la bande du score](images/snake-over.png)

## Étape 8 : un meilleur score sur la carte mémoire

La carte mémoire de Vircon32 est un petit stockage persistant, distinct de la cartouche et de la RAM : ce que vous y écrivez survit à l'extinction de la console. Il n'y a ni appel ni port pour la lire ou l'écrire. **La carte est de la mémoire** : si une carte est insérée, ses 256k mots apparaissent en `0x30000000` et vous les lisez et écrivez avec les mêmes `mov` et `movs` que la RAM ; la console réécrit les modifications sur la carte à la fin de chaque trame ([asmref](../asmref.fr.md#memcard)). Trois choses à savoir :

* **Vérifiez d'abord `MEM_Connected`.** Sans carte insérée, la page de la carte mémoire n'existe pas, et *la lire ou l'écrire est une erreur CPU*, pas un zéro (le [chapitre 14](14-data-tilemaps-and-saves.fr.md#la-carte-mémoire) montre à quoi cela ressemble). Chaque accès de ce jeu est protégé par `in R0, MEM_Connected` / `jf`.
* **La carte est partagée par tous les jeux.** Selon la convention de la bibliothèque C standard de la console, ses 20 premiers mots sont une **signature** qui indique à quel jeu appartiennent les données, et une carte entièrement à zéro est vierge. Un jeu vérifie la signature avant de faire confiance à quoi que ce soit, et écrit la sienne quand il sauvegarde.
* **Des mots, pas des octets.** Un score entier occupe un mot.

Notre format fait 21 mots : la signature de 20 mots, puis le meilleur score au mot 20 (`CARD_BEST = 0x30000014`).

```asm
%define CARD        0x30000000      ; la carte mémoire apparaît ici (si une carte est insérée)
%define SIG_WORDS   20              ; ses 20 premiers mots contiennent une signature de jeu ...
%assign CARD_BEST   CARD + SIG_WORDS ; ... et notre meilleur score vient juste après
```

La signature est le texte `V32AS SNAKE` complété par des zéros jusqu'à exactement 20 mots. `%strlen` compte le texte à l'assemblage et un `%rep` écrit les zéros, si bien que le remplissage est juste quel que soit le texte :

```asm
; La signature de la carte : exactement SIG_WORDS mots, le texte d'abord, des zéros ensuite.
; %strlen compte les caractères à l'assemblage, donc le remplissage est juste
; quel que soit le texte.
%strlen SIG_TEXT_LEN "V32AS SNAKE"
_signature:
    string   "V32AS SNAKE"
  %rep SIG_WORDS - SIG_TEXT_LEN - 1  ; (le mot 0 propre à la chaîne est le dernier compté)
    integer  0
  %endrep
```

Le chargement compare notre signature à celle de la carte avec **`cmps`**, la comparaison de mémoire matérielle : `CR` mots de `[DR]` contre `[SR]`, résultat dans le registre que vous nommez, 0 quand tous sont égaux. La sauvegarde copie la signature sur la carte avec **`movs`**, 20 mots en une seule instruction :

```asm
; ---------------------------------------------------------------------------
; _load_best : si une carte est insérée et porte notre signature, y lire le meilleur
; score. Une carte vierge ou étrangère, ou l'absence de carte, laisse V_BEST à 0.
; entrées : aucune   sorties : aucune   écrase : R0 (CR, SR et DR sont sauvegardés)
; ---------------------------------------------------------------------------
_load_best:
    in    R0, MEM_Connected
    jf    R0, .done                 ; pas de carte : sa page mémoire n'existe pas
    push  CR
    push  SR
    push  DR
    mov   CR, SIG_WORDS
    mov   DR, _signature
    mov   SR, CARD
    cmps  R0                        ; comparer 20 mots : R0 = 0 quand tous sont égaux
    pop   DR
    pop   SR
    pop   CR
    jt    R0, .done                 ; différente : ce n'est pas notre carte
    mov   R0, [CARD_BEST]
    mov   [V_BEST], R0
.done:
    ret

; ---------------------------------------------------------------------------
; _save_best : écrit notre signature et le meilleur score sur la carte, si elle est présente
; entrées : aucune   sorties : aucune   écrase : R0 (CR, SR et DR sont sauvegardés)
; ---------------------------------------------------------------------------
_save_best:
    in    R0, MEM_Connected
    jf    R0, .done
    push  CR
    push  SR
    push  DR
    mov   SR, _signature            ; copier la signature de la ROM vers la carte
    mov   DR, CARD
    mov   CR, SIG_WORDS
    movs
    pop   DR
    pop   SR
    pop   CR
    mov   R0, [V_BEST]
    mov   [CARD_BEST], R0           ; la copie du meilleur score propre à la carte
.done:
    ret
```

`_load_best` est appelée une fois depuis `_main` (avant la première trame, pour que l'écran titre affiche le record), et `_save_best` depuis `_game_over`, seulement quand le score a battu l'ancien record. Une carte vierge échoue au test de signature, le meilleur score commence donc à 0 ; il en va de même d'une carte contenant les données d'un autre jeu, et notre première sauvegarde les écrasera. Le [chapitre 14](14-data-tilemaps-and-saves.fr.md#la-carte-mémoire) construit un format plus soigné (une vérification à trois issues qui n'écrase jamais les données d'un autre jeu, une version et une somme de contrôle).

**Vous devriez maintenant voir** le meilleur score sur l'écran titre, conservé d'une partie à l'autre et, si une carte mémoire est branchée sur l'émulateur, d'une session à l'autre.

## Compilez et testez

Depuis `examples/snake/`, avec les DevTools (`packrom`, `png2vircon`) et `v32as` dans votre `PATH` ([2. Installation](02-installing.fr.md)) :

```sh
$ v32as --build-scripts -o obj/snake.vbin snake.asm
$ ./Make.sh
...
Assemble the ASM code
--------------------------

Convert the textures and sounds
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
```

`obj/` contient les sous-produits de la compilation et `bin/snake.v32` est la cartouche (si `v32opt` est installé, `bin/snakeOpt.v32` aussi ; les deux jouent ici de façon identique). Pour faire le ménage, `rm -rf bin obj`. Une étape se compile de la même manière depuis `steps/`, par exemple `v32as --build-scripts -o obj/step5.vbin step5.asm && ./Make.sh`.

Pour essayer le meilleur score, il vous faut un fichier de carte mémoire. [`examples/ch14-data/make_card.py`](examples/ch14-data/make_card.py) en crée un vierge, et v32sim le prend avec `-M` (`--memcfile`) et le réécrit à la fin de chaque trame :

```sh
$ python3 ../ch14-data/make_card.py card.bin
wrote card.bin 1048584 bytes
$ v32sim -B StandardBios.v32 -M card.bin bin/snake.v32
```

Sans `-M`, le jeu tourne sans carte et ne sauvegarde tout simplement jamais.

**Tester sans clavier.** v32sim peut maintenir des boutons selon la trame de la cartouche (`--input='Start@5-6,Up@10-11,Left@90-91'` ; la trame 0 est la première trame de la cartouche), prendre des captures d'écran (`--screenshot-at=...`) et afficher des mots de RAM à la fin de l'exécution (`--dump=N@ADDR`), si bien que le jeu peut être vérifié par un script. Cette exécution appuie sur START, monte, puis va à gauche le long de la rangée du haut, et affiche les 16 premiers mots de la RAM, les variables scalaires du tableau plus haut (une valeur par ligne ; montrées ici sur une seule ligne) :

```sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=600 \
         --input='Start@5-6,Up@10-11,Left@90-91' --dump=16@0 bin/snake.v32
21 19 3 2 0 0 0 0 0 8 2 10 0 0 0 0
```

Lisez-les dans l'ordre : l'indice de tête vaut 21 et l'indice de queue 19 (un serpent de longueur 3, le troisième mot, a fini dans les emplacements 19 à 21 de l'anneau après 19 déplacements), la direction vaut 2 (gauche), la nourriture est en (0, 8) (mots 8 et 9), l'état vaut 2 (fin de partie : le serpent a foncé dans le mur de gauche), le pas est toujours de 10 trames, rien n'a été mangé et le score est 0. Dans ce dépôt, le jeu a été testé avec des exécutions comme celle-ci : un long tour du périmètre qui fait repasser l'indice de tête au-delà de 543 plusieurs fois, une poursuite de la queue autour d'un bloc de 2 x 2, une morsure de soi-même, une pomme mangée, le plateau rempli, l'accélération, une carte sauvegardée puis rechargée lors d'une seconde exécution. Pour le débogage scripté en profondeur, voir [15. Débogage](15-debugging.fr.md#déboguer-avec-v32sim).

Le programme coûte très peu : le `--frame-stats` de v32sim indique une moyenne de 0,23 % des cycles CPU d'une trame (le maximum, 1,02 %, est une trame qui déplace le serpent et place de la nourriture) et 6 % du budget de pixels du GPU.

## Idées pour aller plus loin

* **Sol en damier.** Deux tuiles de sol dans la planche, et 544 dessins supplémentaires par trame. Pensez d'abord au coût : chaque dessin coûte des pixels GPU ([8. Graphismes](08-graphics.fr.md#le-budget-de-pixels)).
* **Mouvement fluide.** Dessinez la tête à mi-chemin entre deux cases à l'aide de `V_STEP_TIMER` et `V_STEP_FRAMES` : la case fait 20 pixels, le décalage est donc `timer * 20 / frames`.
* **Son.** Un bip en mangeant et un ton grave à la mort ([10. Son](10-sound.fr.md#jouer-un-effet-sonore)).
* **Pause.** Un quatrième état, basculé avec START pendant le jeu : un pointeur de plus dans `_update_table`.
* **Obstacles.** Mettez quelques cases de mur dans `OCC` au début d'une partie : `_place_food` les évite et `_move_snake` les rend mortelles, sans aucun autre changement. (`V_LEN` doit alors les compter aussi, sinon `_place_food` calculera un mauvais nombre de cases libres.)
* **Mode sans bords.** Remplacez le test des murs par de l'arithmétique modulaire sur `nx` et `ny` : `iadd R0, GRID_W` puis `imod R0, GRID_W`.
* **Deux joueurs** sur les manettes 0 et 1, chacun avec son propre tampon circulaire et sa propre grille d'occupation.

---

← [11. Tutoriel : Pong](11-tutorial-pong.fr.md) · [Index](README.fr.md) · [13. Tutoriel : un scroller](13-tutorial-scroller.fr.md) →
