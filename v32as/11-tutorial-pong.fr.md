[English](11-tutorial-pong.md) | [Español](11-tutorial-pong.es.md) | **Français**

# 11. Tutoriel : Pong

Pong est le jeu complet le plus simple qui soit : deux raquettes, une balle, un
score. C'en fait un bon premier projet, parce que presque tout ce que vous
avez à apprendre porte sur *le fonctionnement de la console*, pas sur celui du jeu.
Ce chapitre construit la version en assembleur de Pong, en huit petites étapes :
deux raquettes, une balle qui accélère et change d'angle, un score, un adversaire
contrôlé par l'ordinateur et trois effets sonores, conçus selon ce qui est naturel
en assembleur. (Si vous avez lu la [version Lua](../v32lua/10-tutorial-pong.fr.md),
quelques comparaisons sont faites en chemin ; elles sont facultatives, et les deux
jeux n'ont pas à être identiques.) Après chaque étape, vous avez un programme qui
s'assemble, s'exécute et montre quelque chose de nouveau.

En chemin, vous rencontrerez les variables en RAM, la boucle de trame, les vitesses
en flottants face aux pixels entiers (`cif`, `cfi`, arithmétique et comparaisons
en flottants), les calculs de rebond avec le `sin` matériel, le bornage, une machine
à états pilotée par une table de sauts, un adversaire contrôlé par l'ordinateur, des
effets sonores sur le SPU, le dessin avec `_fill_rect` et le texte avec
`_print_int` / `_print_centered`, et ce que signifie « faire le ménage » quand rien
dans votre programme n'alloue de mémoire. Il vous faut les bases du
[chapitre 3](03-hello-world.fr.md) et du
[chapitre 4](04-assembly-essentials.fr.md) ; les macros sont expliquées au
[chapitre 6](06-preprocessor-and-macros.fr.md), le modèle de trame au
[chapitre 7](07-game-loop-and-timing.fr.md), mais chaque notion est rappelée là où
elle sert. Le jeu terminé est [`examples/pong/pong.asm`](examples/pong/pong.asm),
et chaque étape est un programme complet dans
[`examples/pong/steps/`](examples/pong/steps/).

> [!NOTE]
> Tout ce qui suit a été assemblé avec v32as `20270101-release`, empaqueté avec le
> `packrom` officiel, et exécuté dans v32sim avec une entrée scriptée sur les
> deux manettes ; les captures d'écran et les nombres (nombres de cycles, traces
> sonores) proviennent de ces exécutions.

## Sommaire

- [Comment lire ce chapitre](#comment-lire-ce-chapitre)
- [Le modèle de trame en deux minutes](#le-modèle-de-trame-en-deux-minutes)
- [Étape 1 : un terrain vide](#étape-1--un-terrain-vide)
- [Étape 2 : les raquettes et deux manettes](#étape-2--les-raquettes-et-deux-manettes)
- [Étape 3 : une balle qui rebondit sur les murs](#étape-3--une-balle-qui-rebondit-sur-les-murs)
- [Étape 4 : collisions avec les raquettes, angles et accélération](#étape-4--collisions-avec-les-raquettes-angles-et-accélération)
- [Étape 5 : états, service et score](#étape-5--états-service-et-score)
- [Étape 6 : un adversaire contrôlé par l'ordinateur](#étape-6--un-adversaire-contrôlé-par-lordinateur)
- [Étape 7 : les effets sonores](#étape-7--effets-sonores)
- [Étape 8 : le ménage, ou où vit chaque chose](#étape-8--lintendance-ou-où-vit-chaque-chose)
- [Le listing complet](#le-listing-complet)
- [Compilez-le](#compilez-le)
- [Assembleur contre Lua : ce qui était plus facile, ce qui était plus difficile](#lassembleur-face-à-lua--ce-qui-a-été-plus-facile-ce-qui-a-été-plus-difficile)
- [Idées pour aller plus loin](#idées-pour-aller-plus-loin)

## Comment lire ce chapitre

Chaque étape montre les routines *nouvelles ou modifiées*, tirées directement du
fichier de l'étape ; chaque listing du texte est donc du vrai code qui a été
assemblé. Les fichiers sont cumulatifs : `steps/step4.asm`, c'est `step3.asm` plus
ce que montre l'étape 4, avec les routines modifiées remplacées. Pour compiler et
lancer une étape :

```sh
$ cd v32as/examples/pong/steps
$ v32as --build-scripts -o obj/step1.vbin step1.asm
$ ./Make.sh
...
BUILD SUCCESSFUL
```

Chargez ensuite `bin/step1.v32` dans un émulateur, ou exécutez-le sans affichage
dans v32sim comme le montre [Compilez-le](#compilez-le). (`Make.bat` sous Windows. Les
scripts et ce qu'ils font sont le sujet du
[chapitre 5](05-build-pipeline.fr.md#scripts-de-compilation-générés) ; les étapes n'ont
besoin d'aucune texture, et les sons n'arrivent qu'à l'étape 7.) Les sous-produits
(`.vbin`, `.xml`, les fichiers de l'optimiseur) vont dans `obj/` et la cartouche
dans `bin/` ; `rm -rf bin obj` fait donc le ménage ; `Make.sh` est réécrit pour
chaque étape que vous compilez.

Quelques conventions sont utilisées partout, toutes tirées du
[chapitre 4](04-assembly-essentials.fr.md#une-convention-pour-les-registres) :

* **Les variables vivent en RAM à des adresses fixes** et sont nommées `V_...`
  avec un `%define` ; les constantes sont des `%define` en majuscules. Les
  étiquettes sont en `_snake_case`, et les étiquettes propres à une routine
  commencent par son nom (`_update_ball_done`), pour qu'elles ne puissent pas
  entrer en conflit.
* **Chaque routine préserve tous les registres, sauf celui dans lequel elle renvoie
  un résultat.** Les arguments arrivent dans `R0`, `R1`, `R2`... ; un résultat
  revient dans `R0`. Chaque routine commence par un commentaire qui le dit, et
  sauvegarde ce qu'elle utilise avec `push`/`pop` (les macros `PUSHALL` et `POPALL`
  de `<v32as.inc>` empilent et dépilent une liste de registres). Cela coûte
  quelques cycles et achète beaucoup de tranquillité : vous pouvez appeler
  n'importe quelle routine depuis n'importe où sans vous demander lesquels de vos
  registres elle détruit. (Ce n'est pas la convention des compilateurs décrite
  dans l'[asmref](../asmref.fr.md#convention-dappel), où rien ne survit à un appel.)
* `R11`, `R12` et `R13` sont les registres de chaînes, et `R14` / `R15` sont `BP`
  et `SP`. Ce programme reste dans `R0`..`R7`.
* L'assembleur n'a pas d'expressions. `A + 1` et `H / 2` sont des erreurs ; les
  nombres qui doivent être calculés le sont donc par le préprocesseur, avec
  `%assign` ou `%eval(...)` ([chapitre 6](06-preprocessor-and-macros.fr.md#définitions-et-expressions)).

## Le modèle de trame en deux minutes

Une Vircon32 dessine 60 trames par seconde. Le processeur exécute 15 millions de
cycles par seconde ; une trame représente donc **250 000 cycles** de travail (voir
l'[aide-mémoire du système](../asmref.fr.md#aide-mémoire-du-système)). Rien de ce que
vous dessinez ne reste à l'écran tout seul : le schéma habituel consiste à effacer
l'écran et à tout redessiner, à chaque trame.

La version Lua de Pong a une fonction `game_loop()` que le compilateur appelle pour
vous. En assembleur, rien de tel : la boucle est à vous, et elle tient en trois
lignes.

```mermaid
flowchart TD
    A["mise sous tension : le processeur démarre au premier mot du programme"] --> B["_main : call _init"]
    B --> C["_update : lire les manettes, déplacer les objets"]
    C --> D["_draw : effacer l'écran, tout dessiner"]
    D --> E["wait : dormir jusqu'au début de la trame suivante"]
    E --> C
```

L'instruction `wait` est ce qui maintient le jeu à 60 trames par seconde : votre
code fait son travail, puis le processeur reste inactif jusqu'à ce que la console
démarre la trame suivante. Si un tour demande plus de 250 000 cycles, la trame se
termine simplement au milieu de votre code et le jeu ralentit. Deux faits tirés de
[how a frame runs](../asmref.fr.md#déroulement-dune-trame) façonnent tout ce qui suit :

* **Le temps se compte en trames.** Une vitesse, ce sont des « pixels par trame »,
  un délai, des « trames à attendre ». Comme la console tourne toujours à 60 trames
  par seconde, c'est exact, et il n'y a pas de *delta time* par lequel multiplier.
* **L'entrée est verrouillée au début de la trame.** Lire une manette deux fois dans
  une même trame donne la même réponse, et les commandes de dessin que vous
  émettez apparaissent toutes ensemble à la fin de la trame.

## Étape 1 : un terrain vide

Le plus petit programme qui affiche quelque chose, `steps/step1.asm`, en entier :

```asm
; step1.asm : Pong, étape 1 : un terrain vide
%include "../../lib/hw.inc"
%include <v32as.inc>                ; PUSHALL / POPALL
%title   "Pong"
%version 1.0

; ---------------------------------------------------------------------------
; Constantes
; ---------------------------------------------------------------------------
%define COLOR_BG        0xFF281810  ; bleu foncé (0xAABBGGRR : le bleu vaut 0x28)
%define COLOR_DASH      0xFF606060  ; la ligne centrale en pointillés

; ---------------------------------------------------------------------------
; Le programme
; ---------------------------------------------------------------------------
_main:
_frame:
    call  _draw
    wait                            ; dormir jusqu'au début de la trame suivante
    jmp   _frame

; _draw : effacer l'écran et dessiner le terrain. Préserve tous les registres.
_draw:
    push  R0
    CLEAR COLOR_BG                  ; (utilise R0)
    call  _draw_court
    pop   R0
    ret

; _draw_court : une ligne centrale en pointillés, des tirets de 4 x 12 pixels tous les 24 pixels.
; Préserve tous les registres.
_draw_court:
    PUSHALL R0, R1, R2, R3, R4
    mov   R1, 0                     ; R1 = y du tiret
_draw_court_loop:
    mov   R0, 318                   ; x
    mov   R2, 4                     ; largeur
    mov   R3, 12                    ; hauteur
    mov   R4, COLOR_DASH
    call  _fill_rect                ; (préserve R1, donc y survit)
    iadd  R1, 24
    mov   R0, R1
    ilt   R0, SCREEN_H              ; encore à l'écran ?
    jt    R0, _draw_court_loop
    POPALL R0, R1, R2, R3, R4
    ret

%include "../../lib/draw.asm"
```

Ce qui se passe :

* `%include "../../lib/hw.inc"` apporte les noms et les macros partagés par tous
  les exemples ([chapitre 6](06-preprocessor-and-macros.fr.md#une-bibliothèque-de-jeu)) :
  `SCREEN_W`, `SCREEN_H`, `COLOR_WHITE`, et des macros comme `CLEAR`. Il est en
  haut parce qu'il ne contient pas de code. `%include <v32as.inc>` est l'une des
  bibliothèques livrées avec v32as ; elle fournit `PUSHALL` et `POPALL`.
  `%title` et `%version` vont dans la définition de la cartouche
  ([chapitre 5](05-build-pipeline.fr.md#les-directives-de-cartouche)).
* Les deux `%define` sont des couleurs. Ce sont des mots de 32 bits dans l'ordre
  `0xAABBGGRR` : alpha, bleu, vert, rouge. Le canal rouge est l'octet de poids
  *faible*, ce qui surprend ceux qui sont habitués à `#RRGGBB`. `0xFF281810` est
  opaque, avec un bleu de `0x28`, un vert de `0x18` et un rouge de `0x10` : un bleu
  foncé.
* **`_main` est le premier mot du programme.** Le processeur démarre au premier mot
  de la cartouche ; le point d'entrée doit donc venir en premier, et les fichiers
  qui ne contiennent que des routines (`draw.asm`, qui contient `_fill_rect`) sont
  inclus à la fin, après le code qui s'enchaîne depuis `_main`.
* `_frame` / `wait` / `jmp _frame`, c'est toute la boucle de trame. `call _draw`
  revient ici quand il a fini ; `wait` termine la trame.
* `CLEAR` est une macro qui écrit la couleur d'effacement dans `GPU_ClearColor` et
  la commande `ClearScreen` dans `GPU_Command` (il lui faut donc un registre de
  travail, `R0`, et c'est pourquoi `_draw` le sauvegarde).
* **`_fill_rect`** dessine un rectangle plein sans aucune texture à vous :
  `R0` = x, `R1` = y, `R2` = largeur, `R3` = hauteur, `R4` = couleur. Elle utilise
  l'astuce du [chapitre 8](08-graphics.fr.md#rectangles) : la texture du BIOS a une
  région blanche d'un pixel, et la dessiner agrandie à la taille demandée, teintée
  par la couleur, donne un rectangle. Comparez avec `rectfill(x1, y1, x2, y2)` dans
  la version Lua : là-bas les coins sont inclus, ici vous passez une largeur et une
  hauteur, ce qui est plus simple (un tiret de 4 x 12, c'est `4`, `12`).
* La ligne en pointillés est une boucle : `R1` est le y du prochain tiret et
  augmente de 24 jusqu'à sortir de l'écran. Comme `_fill_rect` préserve tous les
  registres, `R1` est toujours le même après l'appel, et la boucle n'a pas à le
  sauvegarder. C'est la première fois que la convention pour les registres porte
  ses fruits.
* `ilt R0, SCREEN_H` met `1` dans `R0` si `R0 < 360`, sinon `0` ; `jt` saute si
  c'est vrai. Il n'y a pas d'indicateurs : une comparaison écrit sa réponse dans
  son premier registre, et `jt`/`jf` testent un registre ([chapitre
  4](04-assembly-essentials.fr.md#décisions-et-boucles)).

**Vous devriez maintenant voir** un écran bleu foncé avec une ligne grise en
pointillés au milieu, et rien qui bouge. C'est le modèle de trame qui fonctionne :
le code s'exécute 60 fois par seconde et redessine à chaque fois la même image.

## Étape 2 : les raquettes et deux manettes

Découpez maintenant la trame en deux tâches, `_update` et `_draw`, et ajoutez les
raquettes. D'abord les nouvelles constantes :

```asm
%define PADDLE_W        10
%define PADDLE_H        64
%define PADDLE_SPEED    6           ; pixels par trame
%define MARGIN          24
%define LEFT_X          MARGIN
%assign RIGHT_X         SCREEN_W - MARGIN - PADDLE_W
%assign PADDLE_MAX_Y    SCREEN_H - PADDLE_H
%assign PADDLE_START_Y  (SCREEN_H - PADDLE_H) / 2
```

`%assign` calcule un nombre *tout de suite*, dans le préprocesseur, à partir
d'autres définitions : `RIGHT_X` devient `606`, `PADDLE_MAX_Y` devient `296`. Un
simple `%define RIGHT_X SCREEN_W - MARGIN - PADDLE_W` ne fonctionnerait pas, car il
ne fait que coller le texte `640 - 24 - 10` là où il est utilisé, et l'assembleur
ne fait pas de calculs. (Essayez : `mov R0, 640 - 24` est une erreur de syntaxe.)

### Variables en RAM

La version Lua a des variables globales (`paddle_y = { 148, 148 }`). En assembleur,
une variable est **un mot de RAM auquel vous avez donné un nom**. La RAM fait 4M
mots, à partir de l'adresse `0x00000000` ; la pile commence tout en haut, à
`0x003FFFFF`, et croît vers le bas ; une poignée de variables tout en bas ne risque
donc rien. Les adresses comptent des **mots**, pas des octets : l'adresse d'une
variable est le numéro du mot.

```asm
%define V_PADDLE_Y      0x00        ; [2] bord supérieur de chaque raquette, en pixels (indice = joueur 0 ou 1)
```

Un `%define` constitue toute la déclaration : il n'y a pas d'allocation, le nom
n'est que le nombre `0x00`. Vous le lisez et l'écrivez avec des crochets :

```asm
    mov   R0, [V_PADDLE_Y]          ; R0 = le mot à l'adresse 0
    mov   [V_PADDLE_Y], R0          ; le mot à l'adresse 0 = R0
```

`V_PADDLE_Y` contient deux mots, un par joueur ; c'est donc un **tableau**, sauf
de nom, et le second élément est à l'adresse 1. Deux façons d'atteindre un
élément :

* avec un **indice dans un registre** : `mov R3, [R0+V_PADDLE_Y]` lit l'élément
  `R0` (le simple nombre `V_PADDLE_Y` est le décalage, ce que `[reg+number]`
  permet) ;
* avec un **indice fixe** : l'adresse `V_PADDLE_Y + 1` doit être calculée par le
  préprocesseur ; écrivez donc `[%eval(V_PADDLE_Y + 1)]`. Écrire `[V_PADDLE_Y+1]`
  échoue, car après expansion l'assembleur voit `[0x00+1]` :
  `error: syntax error, unexpected "'+'", expecting "']'"`.

> [!IMPORTANT]
> Une variable n'a pas de valeur tant que votre code ne lui en donne pas. La
> cartouche contient un programme et ses données en ROM ; rien ne précharge la RAM
> à partir d'elle (il n'y a pas de section `.data` comme en C) ; un programme ne
> doit donc pas compter sur ce que contenait la RAM à son démarrage. `_init` fait
> ce travail, et **chaque variable que lit le jeu est écrite par `_init` (ou par
> quelque chose qu'appelle `_init`) avant d'être lue pour la première fois**. En
> Lua, les affectations globales en haut du fichier font le même travail, et le
> compilateur les transforme exactement en ce genre de code.

```asm
; _init : donner à chaque variable sa valeur de départ. Préserve tous les registres.
_init:
    push  R0
    mov   R0, PADDLE_START_Y
    mov   [V_PADDLE_Y], R0
    mov   [%eval(V_PADDLE_Y + 1)], R0   ; l'assembleur n'a pas de « V_PADDLE_Y + 1 » ; %eval fabrique le nombre
    pop   R0
    ret
```

### Lire la manette

Les boutons de chaque manette sont des ports d'E/S, lus avec `in`
([chapitre 9](09-input.fr.md#ce-que-renvoie-une-lecture)). Écrire le numéro de la manette
dans `INP_SelectedGamepad` choisit la manette que décrivent les autres ports, et un
port se lit comme un **nombre signé de trames** : positif tant que le bouton est
maintenu, nul ou négatif sinon. « Maintenu » signifie donc « supérieur à zéro »,
et c'est ce que fait la macro `HELD` de `hw.inc` : `HELD R1, INP_GamepadUp` lit le
port dans `R1` et le transforme en `1` ou `0`.

```asm
; _read_dir : R0 = numéro de manette (0 ou 1)  ->  R0 = -1 (Up), 0 ou +1 (Down)
_read_dir:
    push  R1
    out   INP_SelectedGamepad, R0
    mov   R0, 0
    HELD  R1, INP_GamepadUp         ; R1 = 1 tant que Up est maintenu
    isub  R0, R1
    HELD  R1, INP_GamepadDown
    iadd  R0, R1
    pop   R1
    ret
```

Voilà un endroit où l'assembleur est plus élégant que Lua : Up vaut `-1`, Down
vaut `+1`, donc la direction est `down - up` et aucun `if` n'est nécessaire. En
Lua, c'était deux fois `if btn(2, pad) then dir = dir - 1 end`. Une manette non
branchée se lit comme non pressée ; le joueur 2 ne bouge donc tout simplement pas
sans seconde manette. Notez que `INP_SelectedGamepad` est un état global :
quiconque lit une manette la sélectionne d'abord (`_read_dir` le fait ;
`_update_title` utilise `SELECT_PAD`), et ne présume jamais de la sélection d'une
trame précédente.

### Déplacer et borner

```asm
; _move_paddle : R0 = joueur (0 ou 1), R1 = direction (-1, 0, +1), R2 = vitesse.
; Déplace la raquette et la garde à l'écran. Préserve tous les registres.
_move_paddle:
    push  R3
    push  R4
    mov   R4, R1
    imul  R4, R2                    ; R4 = distance = direction * vitesse
    mov   R3, [R0+V_PADDLE_Y]       ; R3 = le y de la raquette ([reg+number] = élément de tableau)
    iadd  R3, R4
    imax  R3, 0                     ; bornage : pas au-dessus du haut ...
    imin  R3, PADDLE_MAX_Y          ; ... et pas en dessous du bas
    mov   [R0+V_PADDLE_Y], R3
    pop   R4
    pop   R3
    ret
```

Le nouveau `y` est l'ancien plus `direction * speed`, puis vient le **bornage** :
le `y` de la raquette est son bord supérieur ; la plus grande valeur sensée est donc
`SCREEN_H - PADDLE_H`. Lua avait besoin d'une fonction auxiliaire avec deux `if` ;
ici, c'est deux instructions, `imax` (pas moins de 0) et `imin` (pas plus de 296).
`[R0+V_PADDLE_Y]` est l'élément du tableau correspondant au joueur contenu dans
`R0`, en lecture comme en écriture.

### Mise à jour et dessin

```asm
; _update_paddles : les deux joueurs humains. Préserve tous les registres.
_update_paddles:
    PUSHALL R0, R1, R2
    mov   R0, 0                     ; joueur 0 = manette 0
    call  _read_dir
    mov   R1, R0
    mov   R0, 0
    mov   R2, PADDLE_SPEED
    call  _move_paddle
    mov   R0, 1                     ; joueur 1 = manette 1
    call  _read_dir
    mov   R1, R0
    mov   R0, 1
    mov   R2, PADDLE_SPEED
    call  _move_paddle
    POPALL R0, R1, R2
    ret
```

```asm
; _update : une trame de logique de jeu. Préserve tous les registres.
_update:
    call  _update_paddles
    ret
```

```asm
; _draw : effacer l'écran et tout dessiner. Préserve tous les registres.
_draw:
    push  R0
    CLEAR COLOR_BG                  ; (utilise R0)
    call  _draw_court
    call  _draw_paddles
    pop   R0
    ret
```

```asm
; _draw_paddles : deux barres blanches. Préserve tous les registres.
_draw_paddles:
    PUSHALL R0, R1, R2, R3, R4
    mov   R2, PADDLE_W
    mov   R3, PADDLE_H
    mov   R4, COLOR_WHITE
    mov   R0, LEFT_X
    mov   R1, [V_PADDLE_Y]
    call  _fill_rect                ; (préserve R2..R4, qui ne sont donc réglés qu'une fois)
    mov   R0, RIGHT_X
    mov   R1, [%eval(V_PADDLE_Y + 1)]
    call  _fill_rect
    POPALL R0, R1, R2, R3, R4
    ret
```

`_draw_paddles` règle `R2`, `R3` et `R4` une seule fois, car `_fill_rect` les rend
inchangés. Et, comme en Lua, une raquette en `y` couvre de `y` à `y + PADDLE_H - 1` ;
la forme largeur/hauteur de `_fill_rect` élimine l'erreur classique du « un pixel de
trop » des coins inclus.

**Vous devriez maintenant voir** deux barres blanches à gauche et à droite. Up et
Down sur la manette 0 déplacent celle de gauche ; sur la manette 1, celle de droite.
Elles s'arrêtent en haut et en bas de l'écran. (Testé : maintenir Up sur la manette 0
et Down sur la manette 1 pendant 11 trames a déplacé les raquettes de 148 à 82 et à
214 ; maintenue assez longtemps, celle de droite s'arrête à 296.)

## Étape 3 : une balle qui rebondit sur les murs

Ajoutez une balle avec une position et une vitesse en pixels par trame. C'est
l'étape où se rencontrent les deux sortes de nombres de la machine.

### Entiers et flottants

Un registre n'est que 32 bits ; il ne sait pas s'il contient un entier ou un
flottant. C'est **vous** qui choisissez, par l'instruction que vous utilisez :
`iadd` additionne deux entiers, `fadd` additionne deux flottants. Donnez un flottant
à `iadd` et il additionne les représentations binaires, ce qui est rarement ce que
vous vouliez, et l'assembleur ne peut pas vous prévenir. La seule aide qu'il apporte :
un *littéral* flottant est transformé en sa représentation binaire, et les
instructions entières le refusent :

```text
g.asm:2:15: error: an integer is required here, not a float
```

Pour `mov R0, 5.0`, l'assembleur écrit la représentation binaire du flottant dans
l'instruction (`v32as -T` le montre) :

```text
$ v32as -T f.asm            # mov R0, 5.0 ; mov R1, 5 ; fadd R0, 0.4
instruction: 0x4E000000
immediate:   0x40A00000
-----------------------
instruction: 0x4E200000
immediate:   0x00000005
-----------------------
instruction: 0xBE000000
immediate:   0x3ECCCCCD
...
```

`5.0` vaut `0x40A00000` et `5` vaut `0x00000005` : le même `mov`, deux nombres
différents. Les instructions flottantes (`fadd`, `fsub`, `fmul`, `fdiv`, `fmin`,
`fmax`, `fgt`, `flt`...) acceptent un simple nombre comme immédiat et le convertissent
(`fadd R0, 1` ajoute `1.0`), mais il n'y a qu'elles qui le font. Les instructions de
conversion sont `cif` (entier vers flottant) et `cfi` (flottant vers entier, **par
troncature**).

Voici donc la répartition qu'utilise ce jeu, et c'est une bonne règle pour n'importe
quel jeu :

| Quoi | Gardé sous forme de | Pourquoi |
|---|---|---|
| positions et vitesses des raquettes, scores, état, minuterie | entiers | ils se déplacent par pixels entiers ; le code entier est simple et exact |
| la position, la vitesse et la célérité de la balle | flottants | l'angle de rebond donne des fractions (`4.23` pixels par trame) |
| tout ce qui est donné au GPU (x, y, largeur, hauteur) | entiers, pixels entiers | `cfi` convertit la balle à la sortie |

La version Lua n'avait pas à y penser : tout nombre Lua est un flottant. Ici, le coût
est un peu d'attention, et le gain est que la moitié entière du jeu est de
l'arithmétique entière toute simple.

### La balle

Nouvelles constantes et variables :

```asm
%define BALL_SIZE       10
%define BALL_START_X    %eval((SCREEN_W - BALL_SIZE) / 2.0)   ; flottants : 315.0 ...
%define BALL_START_Y    %eval((SCREEN_H - BALL_SIZE) / 2.0)   ; ... et 175.0
%define BALL_MAX_X      %eval(float(SCREEN_W - BALL_SIZE))    ; 630.0 : le plus grand x qui tient
%define BALL_MAX_Y      %eval(float(SCREEN_H - BALL_SIZE))    ; 350.0
```

```asm
%define V_BALL_X        0x02        ; FLOTTANT : bord gauche de la balle, en pixels
%define V_BALL_Y        0x03        ; FLOTTANT : bord supérieur de la balle
%define V_BALL_VX       0x04        ; FLOTTANT : vitesse, en pixels par trame
%define V_BALL_VY       0x05        ; FLOTTANT
```

(Les nouvelles variables suivent les raquettes, un mot chacune, et elles sont
marquées FLOTTANT dans les commentaires parce que rien d'autre dans le texte du
programme ne le dit. La numérotation est simplement « le prochain mot libre » ;
l'ordre des variables n'a pas d'importance.) `_init` donne à la balle ses valeurs de
départ. Remarquez les littéraux flottants : `mov R0, BALL_START_X` range les bits de
`315.0`, parce que `BALL_START_X` a été calculé par `%eval` comme un flottant
(`%eval((SCREEN_W - BALL_SIZE) / 2.0)` ; avec `2` au lieu de `2.0`, ce serait une
division entière qui donnerait l'entier `315`, qui n'est *pas* le flottant `315.0`).

```asm
; _init : donner à chaque variable sa valeur de départ. Préserve tous les registres.
_init:
    push  R0
    mov   R0, PADDLE_START_Y
    mov   [V_PADDLE_Y], R0
    mov   [%eval(V_PADDLE_Y + 1)], R0   ; l'assembleur n'a pas de « V_PADDLE_Y + 1 » ; %eval fabrique le nombre
    mov   R0, BALL_START_X          ; un littéral flottant : l'assembleur range sa représentation binaire
    mov   [V_BALL_X], R0
    mov   R0, BALL_START_Y
    mov   [V_BALL_Y], R0
    mov   R0, 5.0
    mov   [V_BALL_VX], R0
    mov   R0, 2.0
    mov   [V_BALL_VY], R0
    pop   R0
    ret
```

Pour l'instant, la balle part de `(315, 175)` et se déplace de `(5, 2)` pixels par
trame.

### Déplacer la balle et la faire rebondir

```asm
; _update_ball : déplacer la balle ; pour l'instant, elle rebondit sur les quatre bords.
; Préserve tous les registres.
_update_ball:
    PUSHALL R0, R1, R2
    ; --- axe x : position += vitesse, puis rebond ---
    mov   R0, [V_BALL_X]
    mov   R1, [V_BALL_VX]
    fadd  R0, R1
    mov   R2, R0
    flt   R2, 0.0                   ; x < 0 ?
    jf    R2, _update_ball_not_left
    mov   R0, 0.0                   ; la remettre exactement sur le bord ...
    fsgn  R1                        ; ... et inverser la vitesse
    jmp   _update_ball_x_done
_update_ball_not_left:
    mov   R2, R0
    fgt   R2, BALL_MAX_X            ; x > 630 ?
    jf    R2, _update_ball_x_done
    mov   R0, BALL_MAX_X
    fsgn  R1
_update_ball_x_done:
    mov   [V_BALL_X], R0
    mov   [V_BALL_VX], R1
    ; --- axe y : pareil ---
    mov   R0, [V_BALL_Y]
    mov   R1, [V_BALL_VY]
    fadd  R0, R1
    mov   R2, R0
    flt   R2, 0.0
    jf    R2, _update_ball_not_top
    mov   R0, 0.0
    fsgn  R1
    jmp   _update_ball_y_done
_update_ball_not_top:
    mov   R2, R0
    fgt   R2, BALL_MAX_Y
    jf    R2, _update_ball_y_done
    mov   R0, BALL_MAX_Y
    fsgn  R1
_update_ball_y_done:
    mov   [V_BALL_Y], R0
    mov   [V_BALL_VY], R1
    POPALL R0, R1, R2
    ret
```

Lisez la partie de l'axe x comme le code Lua :

```text
ball_x = ball_x + ball_vx
if ball_x < 0 then ball_x = 0; ball_vx = -ball_vx
elseif ball_x > SCREEN_W - BALL_SIZE then ... end
```

* `fadd R0, R1`, c'est `R0 = R0 + R1` pour des flottants. `fsgn R1` inverse le signe
  d'un flottant (il n'y a pas de `fneg` ; `fsgn` signifie « inversion du signe d'un
  flottant »).
* Une comparaison de flottants, c'est `flt`, `fgt`, `fle`, `fge`, `feq`, `fne`. Comme
  les comparaisons entières, elle écrit `1` ou `0` dans son **premier** registre, en
  l'écrasant ; c'est pourquoi le code copie d'abord la position (`mov R2, R0`) et
  compare la copie. Un `if ball_y < 0` de Lua représente donc trois instructions
  (copie, comparaison, saut), ou deux quand vous n'avez plus besoin de la valeur
  ensuite.
* Quand la balle dépasse un bord, on fait deux choses : la remettre exactement sur le
  bord, et inverser la composante de la vitesse. Inverser sans repositionner peut
  laisser une balle rapide hors du mur pendant une trame, puis l'inverser une seconde
  fois.
* `mov R0, 0.0` équivaut à `mov R0, 0` : les bits de `0.0` sont tous à zéro. On écrit
  `0.0` pour qu'un lecteur voie qu'il s'agit d'un flottant.
* Il n'y a pas d'instructions `if`/`else` structurées en assembleur brut. Chaque
  décision est un test et un saut vers une étiquette : c'est la partie la plus
  verbeuse de l'assembleur, et les macros `IF`/`ELSE`/`ENDIF` de `control.inc`
  ([chapitre 6](06-preprocessor-and-macros.fr.md#macros-dinstructions)) sont la réponse
  quand cela vous gêne. Ce tutoriel écrit les sauts en toutes lettres, pour que vous
  voyiez ce que fait la machine.

### Dessiner la balle

```asm
; _draw_ball : la balle a une position flottante ; le GPU veut des pixels entiers, donc on convertit (cfi
; tronque vers zéro). Préserve tous les registres.
_draw_ball:
    PUSHALL R0, R1, R2, R3, R4
    mov   R0, [V_BALL_X]
    cfi   R0                        ; flottant -> entier
    mov   R1, [V_BALL_Y]
    cfi   R1
    mov   R2, BALL_SIZE
    mov   R3, BALL_SIZE
    mov   R4, COLOR_WHITE
    call  _fill_rect
    POPALL R0, R1, R2, R3, R4
    ret
```

`cfi` tronque vers zéro ; `306.9` est donc dessiné à `306`. `_draw` reçoit une ligne
de plus, `call _draw_ball`, après `call _draw_paddles`.

La position est le **coin supérieur gauche** de la balle, comme pour les raquettes.
Tous les calculs de collision ci-dessous utilisent la même convention, ce qui les
garde simples. La vitesse est ajoutée une fois par trame : 5 pixels par trame, c'est
300 pixels par seconde, de quoi traverser le terrain en un peu plus de deux secondes.

**Vous devriez maintenant voir** un carré blanc rebondir indéfiniment dans l'écran, en
passant devant les raquettes, sur les quatre bords. (Une exécution de cette étape a
relevé la position de la balle à cinq moments différents : toujours entre `0` et `630`
en x et entre `0` et `350` en y, avec `vx` et `vy` toujours à `+-5.0` et `+-2.0`.)

## Étape 4 : collisions avec les raquettes, angles et accélération

Place à la première vraie logique de jeu. Trois idées : un test de chevauchement de
boîtes, une règle pour l'angle sous lequel la balle repart, et une vitesse qui
augmente.

### Chevauchement, un axe à la fois

Deux boîtes se chevauchent exactement quand elles se chevauchent sur **les deux**
axes, et deux intervalles se chevauchent quand chacun commence avant que l'autre ne
finisse :

```text
        a        a+asize
        |---A----|
             |----B----|
             b        b+bsize        chevauchement :  a < b+bsize  et  b < a+asize
```

La version Lua a une fonction à huit arguments. L'assembleur n'a pas de listes de
paramètres nommés et seulement une poignée de registres ; on découpe donc le test par
axe : une routine qui répond à la question pour un axe, appelée deux fois.

```asm
; _overlap1d : les intervalles [a, a+asize) et [b, b+bsize) se chevauchent-ils ?
;   R0 = a, R1 = asize, R2 = b, R3 = bsize (entiers)   ->   R0 = 1 ou 0
; Préserve tous les autres registres.
_overlap1d:
    push  R4
    push  R5
    mov   R4, R2
    iadd  R4, R3                    ; R4 = b + bsize
    mov   R5, R0
    ilt   R5, R4                    ; R5 = (a < b + bsize)
    iadd  R0, R1                    ; R0 = a + asize
    mov   R4, R2
    ilt   R4, R0                    ; R4 = (b < a + asize)
    and   R5, R4                    ; les deux doivent être vrais
    mov   R0, R5
    pop   R5
    pop   R4
    ret
```

Elle a quatre arguments, dans `R0`..`R3`, et la réponse revient dans `R0` : un `1` ou
un `0`, comme le produit toute comparaison. `and` combine les deux réponses (le `and`
bit à bit de deux valeurs 0/1 est le *et* logique). Utiliser `<` et non `<=` signifie
que des boîtes qui ne font que se toucher ne comptent pas.

Ce test se fait en **pixels entiers**, avec des entiers : la position flottante de la
balle est d'abord convertie avec `cfi`. La raquette est déjà un entier.

### Le rebond

Nouvelles constantes :

```asm
%define BALL_SPEED_START 5.0        ; pixels par trame (flottants)
%define BALL_SPEED_MAX   11.0
%define SPEED_STEP       0.4        ; ajouté à chaque coup de raquette
%define MAX_BOUNCE       0.9        ; radians : environ 52 degrés par rapport à l'horizontale
%define HALF_PI          %eval(3.14159265358979 / 2)   ; cos(a) = sin(a + HALF_PI)

; où se place le bord gauche de la balle après un coup : juste à l'extérieur de la face de la raquette (flottants)
%define LEFT_FACE        %eval(float(LEFT_X + PADDLE_W))
%define RIGHT_FACE       %eval(float(RIGHT_X - BALL_SIZE))
; le centre de la balle peut être au plus à cette distance du centre de la raquette et la toucher encore
%define HIT_RANGE        %eval(PADDLE_H / 2.0 + BALL_SIZE / 2.0)
%define PADDLE_HALF      %eval(PADDLE_H / 2)          ; 32 (un entier)
%define BALL_HALF        %eval(BALL_SIZE / 2.0)       ; 5.0 (un flottant)
```

* `HALF_PI` est là à cause d'une instruction *manquante* : Vircon32 a `sin`, `acos` et
  `atan2`, mais pas de `cos`. L'identité `cos(a) = sin(a + pi/2)` comble le vide.
  `%eval(3.14159265358979 / 2)` est calculé par le préprocesseur et donne `1.5707964`.
* **Les unités de `sin` sont les radians**, comme le dit l'`asmref`
  ([`sin`](../asmref.fr.md#sin) : « will interpret its argument in radians ») ;
  `MAX_BOUNCE` vaut donc `0.9` radian, environ 52 degrés. Aucune conversion n'est
  nécessaire : la même constante que dans la version Lua, le même sens que
  `math.sin`/`math.cos`.
* `LEFT_FACE` et `RIGHT_FACE` sont les x où se retrouve le bord gauche de la balle
  après un coup, juste à l'extérieur de la raquette : `24 + 10 = 34.0` et
  `606 - 10 = 596.0`. Ce sont des flottants, car ils seront rangés dans la position
  flottante de la balle.

Et la routine elle-même :

```asm
; _bounce_off_paddle : R0 = joueur (0 = raquette gauche, 1 = raquette droite).
; Si la balle se dirige vers cette raquette et la touche, la renvoyer avec un angle
; qui dépend de l'endroit où elle a atterri, et l'accélérer. Préserve tous les registres.
_bounce_off_paddle:
    PUSHALL R0, R1, R2, R3, R4, R5, R6, R7
    mov   R4, LEFT_X                ; R4 = x de cette raquette
    mov   R5, 1.0                   ; R5 = direction dans laquelle la balle repart (flottant)
    mov   R6, LEFT_FACE             ; R6 = où va le x de la balle après le coup (flottant)
    jf    R0, _bounce_picked        ; joueur 0 : ces valeurs sont les bonnes
    mov   R4, RIGHT_X
    mov   R5, -1.0
    mov   R6, RIGHT_FACE
_bounce_picked:
    mov   R7, R0                    ; R7 = joueur (R0 sert maintenant aux arguments)
    ; seule une balle qui se dirige vers cette raquette peut la toucher
    mov   R1, [V_BALL_VX]
    fmul  R1, R5
    fgt   R1, 0.0                   ; vx * dir > 0 : elle s'éloigne déjà
    jt    R1, _bounce_done
    ; chevauchement en x ...
    mov   R0, [V_BALL_X]
    cfi   R0                        ; les collisions sont testées en pixels entiers
    mov   R1, BALL_SIZE
    mov   R2, R4
    mov   R3, PADDLE_W
    call  _overlap1d
    jf    R0, _bounce_done
    ; ... et en y
    mov   R0, [V_BALL_Y]
    cfi   R0
    mov   R1, BALL_SIZE
    mov   R2, [R7+V_PADDLE_Y]
    mov   R3, PADDLE_H
    call  _overlap1d
    jf    R0, _bounce_done
    ; --- touché. Où a-t-elle atterri ? -1.0 = bord supérieur de la raquette, +1.0 = bord inférieur ---
    mov   R0, [V_BALL_Y]
    fadd  R0, BALL_HALF             ; le y du centre de la balle
    mov   R1, [R7+V_PADDLE_Y]
    iadd  R1, PADDLE_HALF           ; le y du centre de la raquette, un entier ...
    cif   R1                        ; ... converti en flottant
    fsub  R0, R1
    fdiv  R0, HIT_RANGE
    fmax  R0, -1.0                  ; borner à -1.0 .. +1.0
    fmin  R0, 1.0
    fmul  R0, MAX_BOUNCE            ; R0 = l'angle, en radians
    ; --- plus vite ---
    mov   R1, [V_BALL_SPEED]
    fadd  R1, SPEED_STEP
    fmin  R1, BALL_SPEED_MAX
    mov   [V_BALL_SPEED], R1
    ; --- nouvelle vitesse : vy = célérité * sin(angle), vx = dir * célérité * cos(angle) ---
    mov   R2, R0
    sin   R2
    fmul  R2, R1
    mov   [V_BALL_VY], R2
    fadd  R0, HALF_PI               ; cos(a) = sin(a + pi/2) : il n'y a pas d'instruction cos
    sin   R0
    fmul  R0, R1
    fmul  R0, R5
    mov   [V_BALL_VX], R0
    mov   [V_BALL_X], R6            ; hors de la raquette, pour qu'elle ne puisse pas la toucher à nouveau
_bounce_done:
    POPALL R0, R1, R2, R3, R4, R5, R6, R7
    ret
```

Pourquoi c'est écrit ainsi :

* **Le budget de registres.** La routine a besoin : du joueur, du x de la raquette, de
  la direction, du x « après le coup », de quatre registres d'arguments pour
  `_overlap1d`, et de registres de travail. Cela fait huit registres, `R0`..`R7`, tous
  sauvegardés à l'entrée avec `PUSHALL` et restaurés à la sortie. C'est la principale
  différence entre l'assembleur et Lua : une fonction Lua a autant de variables
  locales nommées qu'elle veut ; ici, chaque valeur a soit un registre, soit une place
  en RAM, et c'est vous qui décidez. Chaque appel à `_overlap1d` se fait avec ses
  arguments chargés dans `R0`..`R3` ; les valeurs que l'on veut garder (`R4`, `R5`,
  `R6`, `R7`) sont donc dans des registres que `_overlap1d` ne touche pas.
* **Des constantes par joueur.** `R4`/`R5`/`R6` commencent par le x, la direction et la
  face de la raquette gauche ; `jf R0, _bounce_picked` (joueur 0 : `R0` est faux)
  saute par-dessus les trois lignes qui les remplacent par les valeurs de la raquette
  droite. Comparez avec le `if player == 2` de Lua.
* **Seulement à l'approche.** Une raquette ne peut toucher qu'une balle qui vient vers
  elle. `vx * dir > 0` signifie « la balle s'éloigne déjà » ; la routine saute donc à
  `_bounce_done` avant de tester quoi que ce soit. Cela empêche une balle qui chevauche
  encore la raquette pendant une trame de rebondir deux fois. `R5` vaut `+1.0` pour la
  raquette gauche et `-1.0` pour la droite ; `fmul R1, R5` transforme donc
  « s'éloigne » en un nombre positif dans les deux cas.
* **L'angle dépend du point d'impact.** `rel` est la distance entre le centre de la
  balle et le centre de la raquette, divisée par `HIT_RANGE` (`32 + 5 = 37`) pour que
  les bords extrêmes de la raquette donnent `-1.0` et `+1.0`, puis bornée avec
  `fmax`/`fmin` (les jumeaux flottants de `imax`/`imin`). L'angle de sortie vaut
  `rel * MAX_BOUNCE` : en plein centre, c'est un renvoi à plat ; les bords l'envoient
  à environ 52 degrés. C'est la décision de ressenti la plus importante de Pong ; c'est
  ce qui permet à un joueur de viser.
* **Célérité et direction sont séparées.** La célérité est un nombre dans
  `V_BALL_SPEED`, et la vitesse est reconstruite à partir d'elle avec l'angle :
  `vy = speed * sin(angle)` et `vx = dir * speed * cos(angle)`. La célérité totale est
  la même quel que soit l'angle, et l'accélération tient en une ligne (`fadd` puis
  `fmin`, plafonné).

  | `rel` | angle (rad) | `sin` | `cos` | à la célérité 5.4 : `vx`, `vy` |
  |---:|---:|---:|---:|---|
  | 0.0 (centre) | 0.00 | 0.000 | 1.000 | 5.40, 0.00 |
  | 0.5 | 0.45 | 0.435 | 0.900 | 4.86, 2.35 |
  | 1.0 (bord) | 0.90 | 0.783 | 0.622 | 3.36, 4.23 |

  (Une partie a mesuré exactement ce genre de résultat : après un coup avec une
  célérité de 5.4, la balle avait `vx = 3.656` et `vy = -3.974`, et
  `sqrt(3.656^2 + 3.974^2)` vaut 5.40.)
* **Le plafond sert contre l'effet tunnel.** Une balle qui se déplace en une trame de
  plus que l'épaisseur de ce qu'elle frappe peut sauter par-dessus. La balle et la
  raquette font chacune 10 pixels d'épaisseur ; le chevauchement a donc lieu n'importe
  où dans une fenêtre de 20 pixels ; avec une vitesse maximale de 11 pixels par trame,
  la balle ne peut pas la sauter. Si vous montez `BALL_SPEED_MAX` au-delà d'environ 19,
  il vous faut un test plus malin.
* **Repousser la balle.** Ranger `R6` (la face de la raquette) dans `V_BALL_X` place
  proprement la balle hors de la raquette, quelle que soit la profondeur qu'elle avait
  atteinte.

`_update_ball` l'appelle, après les tests de murs, pour les deux joueurs :

```asm
    ; --- raquettes ---
    mov   R0, 0
    call  _bounce_off_paddle
    mov   R0, 1
    call  _bounce_off_paddle
    POPALL R0, R1, R2
    ret
```

(La variable `V_BALL_SPEED` est nouvelle, et `_init` y range `BALL_SPEED_START`.)

**Vous devriez maintenant voir** la balle renvoyée par les deux raquettes, sous des
angles d'autant plus prononcés qu'elle atterrit loin du milieu, et de plus en plus vite
à chaque coup. Elle rebondit encore sur les bords gauche et droit (nous corrigeons cela
ensuite) ; une balle manquée revient donc simplement. (Vérifié dans v32sim en
maintenant les raquettes sur la trajectoire de la balle et en relisant `V_BALL_SPEED` :
elle est passée de 5.0 à 5.4 au premier coup et à 5.8 au deuxième.)

## Étape 5 : états, service et score

Un vrai jeu, c'est plus qu'une balle : il a un écran titre, une pause avant chaque
service, un moment pour voir le score, et une fin. La façon propre de gérer cela est
une **machine à états** : une variable indique ce que fait le jeu en ce moment, et
chaque état a son propre code de mise à jour
([chapitre 7](07-game-loop-and-timing.fr.md#machines-à-états)).

```mermaid
stateDiagram-v2
    [*] --> Title
    Title --> Serve: START
    Serve --> Play: après 60 trames
    Play --> Point: la balle sort du terrain
    Point --> Serve: après 60 trames
    Play --> Over: un joueur atteint 7
    Over --> Title: START
```

Les états sont des nombres avec des noms, et il y a trois nouvelles variables pour
l'état, la minuterie et le vainqueur :

```asm
%define WIN_SCORE       7
%define SERVE_DELAY     60          ; trames pendant lesquelles la balle attend au milieu
%define POINT_DELAY     60          ; trames pour regarder le score après un point

%define STATE_TITLE     0           ; ces numéros indexent _update_table ci-dessous : gardez-les synchronisés
%define STATE_SERVE     1
%define STATE_PLAY      2
%define STATE_POINT     3
%define STATE_OVER      4
```

```asm
%define V_STATE         0x07        ; STATE_TITLE ... STATE_OVER
%define V_TIMER         0x08        ; trames passées dans l'état courant
%define V_WINNER        0x09        ; 1 ou 2 une fois la partie terminée
%define V_SERVE_DIR     0x0A        ; +1 : service vers la droite, -1 : vers la gauche
%define V_SCORE         0x0B        ; [2] points de chaque joueur
```

`V_TIMER` compte les trames depuis le début de l'état. Une pause de deux secondes,
c'est `if timer >= 120` ; pas besoin d'horloge. Entrer dans un état la remet à zéro :

```asm
; _set_state : R0 = le nouvel état. Relance la minuterie de l'état. Préserve tous les registres.
_set_state:
    push  R1
    mov   [V_STATE], R0
    mov   R1, 0
    mov   [V_TIMER], R1
    pop   R1
    ret
```

### Une table de sauts au lieu d'une chaîne de `if`

La version Lua répartit avec `if state == STATE_TITLE then ... elseif ...`. Cela
fonctionne aussi en assembleur (comparer, sauter, comparer, sauter...), mais il existe
un outil plus élégant : une **table de sauts**. Une table en ROM contient les
*adresses* des cinq routines de mise à jour, dans l'ordre des numéros d'état ; le
numéro d'état est l'indice ; et `call R1` appelle l'adresse contenue dans un registre.

```asm
; _update : une trame de logique de jeu : compter la trame, puis exécuter la routine de
; l'état courant via une table de sauts. Préserve tous les registres.
_update:
    PUSHALL R0, R1
    mov   R0, [V_TIMER]
    iadd  R0, 1
    mov   [V_TIMER], R0
    mov   R0, [V_STATE]
    mov   R1, _update_table         ; adresse de la table
    iadd  R1, R0                    ; adresse de l'entrée de cet état
    mov   R1, [R1]                  ; l'entrée : l'adresse d'une routine
    call  R1
    POPALL R0, R1
    ret

; un mot par état, dans l'ordre des numéros STATE_
_update_table:
    pointer _update_title, _update_serve, _update_play, _update_point, _update_over
```

* `pointer` est la directive de données qui range, un mot par nom, l'adresse d'une
  étiquette. La table fait cinq mots en ROM.
* `mov R1, _update_table` charge l'*adresse* de la table (une étiquette utilisée comme
  valeur, c'est son adresse) ; `iadd R1, R0` se déplace jusqu'à l'entrée de cet état ;
  `mov R1, [R1]` lit l'entrée, qui est elle-même une adresse ; `call R1` l'appelle.
  Quatre instructions pour répartir, quel que soit le nombre d'états.
  (`iadd R1,
  _update_table` ne s'assemble pas : une étiquette est acceptée par `mov`
  et par les sauts, mais pas comme opérande de `iadd`.)
* Le prix : **rien ne vérifie le numéro**. Si `V_STATE` contenait un jour `7`, le
  processeur lirait ce qui suit la table et y sauterait. Le commentaire sur les
  définitions `STATE_` (*ces numéros indexent `_update_table` : gardez-les
  synchronisés*) est la seule protection. Une chaîne de `if` retombe sur un cas par
  défaut inoffensif ; une table saute dans l'inconnu ; ne modifiez donc la variable
  d'état que via `_set_state`.

Le code de dessin n'utilise pas de table : chaque état dessine le terrain, et la
plupart partagent les raquettes ; ce sont donc quelques comparaisons (voir plus bas).
Une table sert quand les états font des choses *différentes* ; une comparaison suffit
quand ils ne diffèrent qu'en un endroit.

### Le service

```asm
; _new_game : scores à 0, raquettes centrées, direction de service aléatoire, balle au milieu.
; Préserve tous les registres.
_new_game:
    push  R0
    mov   R0, 0
    mov   [V_SCORE], R0
    mov   [%eval(V_SCORE + 1)], R0
    mov   R0, PADDLE_START_Y
    mov   [V_PADDLE_Y], R0
    mov   [%eval(V_PADDLE_Y + 1)], R0
    in    R0, RNG_CurrentValue      ; un nombre pseudo-aléatoire positif
    imod  R0, 2                     ; 0 ou 1 ...
    imul  R0, 2
    isub  R0, 1                     ; ... -> -1 ou +1
    mov   [V_SERVE_DIR], R0
    call  _reset_ball
    mov   R0, STATE_SERVE
    call  _set_state
    pop   R0
    ret
```

`_new_game` remet les scores à zéro, centre les raquettes, choisit une direction de
service, place la balle au milieu et entre dans l'état Serve. `_init` l'appelle
désormais, puis passe à l'état titre :

```asm
; _init : donner à chaque variable sa valeur de départ. Préserve tous les registres.
_init:
    push  R0
    mov   R0, 0
    mov   [V_WINNER], R0
    call  _new_game                 ; scores, raquettes, balle, direction de service ...
    mov   R0, STATE_TITLE           ; ... puis afficher le titre au lieu de servir
    call  _set_state
    pop   R0
    ret
```

**Nombres aléatoires.** `RNG_CurrentValue` est un port d'E/S : une lecture donne un
nombre pseudo-aléatoire positif (de 1 à 2147483646) et fait avancer le générateur, et
une écriture l'initialise
([asmref](../asmref.fr.md#rng), [chapitre 7](07-game-loop-and-timing.fr.md#nombres-aléatoires)).
Les bits de poids faible de ce type de générateur sont faibles ; on utilise donc
`imod` par un petit nombre plutôt qu'un `and` avec un masque. Un nombre de `0` à `n-1`,
c'est `in R0, RNG_CurrentValue` puis `imod R0, n` ; `imod R0, 2`, `imul R0, 2`,
`isub R0, 1` transforme le 0/1 en -1/+1 ; `imod R0, 7` puis `isub R0, 3`, c'est le
`math.random(-3, 3)` de Lua.

Après une réinitialisation, le générateur part toujours de la même valeur (1) ; une
partie commencerait donc toujours de la même façon. L'écran titre l'initialise avec le
compteur de trames au moment où le joueur appuie sur START,
`in R0, TIM_FrameCounter` puis `out RNG_CurrentValue, R0`, ce qui varie suffisamment.
(Nos tests scriptés appuient sur START à une trame choisie ; ils sont donc
reproductibles.)

### Le score

Quand la balle est entièrement sortie d'un côté, c'est l'*autre* joueur qui marque le
point. Ceci remplace le rebond gauche/droite provisoire de l'étape 3 :

```asm
    ; --- entièrement sortie par le bord gauche ou droit : l'autre joueur marque ---
    mov   R0, [V_BALL_X]
    mov   R1, R0
    flt   R1, BALL_OFF_LEFT         ; x + BALL_SIZE < 0
    jf    R1, _update_ball_not_off_left
    mov   R0, 1
    call  _award_point
    jmp   _update_ball_done
_update_ball_not_off_left:
    fgt   R0, BALL_OFF_RIGHT        ; x > 640
    jf    R0, _update_ball_done
    mov   R0, 0
    call  _award_point
_update_ball_done:
    POPALL R0, R1, R2
    ret
```

Le test `x + BALL_SIZE < 0` équivaut à `x < -10` ; il n'y a donc pas d'addition : la
constante `BALL_OFF_LEFT` vaut `-10.0`, et `BALL_OFF_RIGHT` vaut `640.0`. Voici
maintenant la routine qui marque le point, et qui décide aussi qui sert ensuite (le
joueur qui a *perdu* le point) et si la partie est terminée :

```asm
; _award_point : R0 = le joueur qui a marqué (0 ou 1). Préserve tous les registres.
_award_point:
    PUSHALL R0, R1, R2
    mov   R1, [R0+V_SCORE]
    iadd  R1, 1
    mov   [R0+V_SCORE], R1          ; R1 = le nouveau score
    mov   R2, R0                    ; R2 = celui qui a marqué
    mov   R0, 1                     ; le perdant reçoit le service suivant : le joueur 0 a marqué,
    jf    R2, _award_dir_set        ; donc on sert vers la droite (+1) ...
    mov   R0, -1                    ; ... sinon vers la gauche
_award_dir_set:
    mov   [V_SERVE_DIR], R0
    ilt   R1, WIN_SCORE             ; R1 < 7 : la partie continue
    jt    R1, _award_next
    iadd  R2, 1                     ; à l'écran, les joueurs s'appellent 1 et 2
    mov   [V_WINNER], R2
    mov   R0, STATE_OVER
    call  _set_state
    jmp   _award_done
_award_next:
    mov   R0, STATE_POINT
    call  _set_state
_award_done:
    POPALL R0, R1, R2
    ret
```

`R0` est l'*indice* de celui qui a marqué, 0 ou 1 (`[R0+V_SCORE]` est l'élément du
tableau), alors que le vainqueur est rangé sous la forme 1 ou 2 pour le texte à
l'écran ; d'où le `iadd R2, 1`. Appeler `_set_state` depuis `_update_ball` ne pose pas
de problème : la variable d'état change, et le reste du code de la trame se termine
normalement ; la routine du nouvel état s'exécute à partir de la trame suivante.

Le lancement et la réinitialisation :

```asm
; _reset_ball : balle au milieu, immobile, célérité remise à sa valeur de départ.
; Préserve tous les registres.
_reset_ball:
    push  R0
    mov   R0, BALL_START_X
    mov   [V_BALL_X], R0
    mov   R0, BALL_START_Y
    mov   [V_BALL_Y], R0
    mov   R0, 0.0
    mov   [V_BALL_VX], R0
    mov   [V_BALL_VY], R0
    mov   R0, BALL_SPEED_START
    mov   [V_BALL_SPEED], R0
    pop   R0
    ret

; _launch_ball : vitesse = direction de service * célérité, et une composante verticale aléatoire de -3.0 à +3.0.
; Préserve tous les registres.
_launch_ball:
    PUSHALL R0, R1
    mov   R0, [V_SERVE_DIR]         ; un entier, -1 ou +1
    cif   R0                        ; ... converti en flottant
    mov   R1, [V_BALL_SPEED]
    fmul  R0, R1
    mov   [V_BALL_VX], R0
    in    R0, RNG_CurrentValue
    imod  R0, 7                     ; 0 .. 6
    isub  R0, 3                     ; -3 .. +3
    cif   R0
    mov   [V_BALL_VY], R0
    POPALL R0, R1
    ret
```

`V_SERVE_DIR` est un entier (`-1` ou `+1`), mais la vitesse est un flottant : `cif`
le convertit avant qu'il soit multiplié par la célérité. Mélanger les deux sortes sans
conversion, c'est le bogue à surveiller ; chaque `cif` de ce programme est l'endroit
où un entier entre dans le monde des flottants, et chaque `cfi` celui où il en sort.

### Une routine de mise à jour par état

```asm
; ---- une routine de mise à jour par état ; chacune préserve tous les registres ----

_update_title:
    push  R0
    SELECT_PAD 0
    PRESSED R0, INP_GamepadButtonStart  ; 1 seulement à la trame où START s'enfonce
    jf    R0, _update_title_done
    in    R0, TIM_FrameCounter      ; le moment de l'appui est une bonne graine aléatoire
    out   RNG_CurrentValue, R0
    call  _new_game
_update_title_done:
    pop   R0
    ret

_update_serve:
    push  R0
    call  _update_paddles           ; les raquettes bougent pendant que la balle attend
    mov   R0, [V_TIMER]
    ige   R0, SERVE_DELAY
    jf    R0, _update_serve_done
    call  _launch_ball
    mov   R0, STATE_PLAY
    call  _set_state
_update_serve_done:
    pop   R0
    ret

_update_play:
    call  _update_paddles
    call  _update_ball
    ret

_update_point:
    push  R0
    call  _update_paddles
    mov   R0, [V_TIMER]
    ige   R0, POINT_DELAY
    jf    R0, _update_point_done
    call  _reset_ball
    mov   R0, STATE_SERVE
    call  _set_state
_update_point_done:
    pop   R0
    ret

_update_over:
    push  R0
    SELECT_PAD 0
    PRESSED R0, INP_GamepadButtonStart
    jf    R0, _update_over_done
    mov   R0, STATE_TITLE
    call  _set_state
_update_over_done:
    pop   R0
    ret
```

Remarques :

* **Pressé, pas maintenu.** `PRESSED R0, INP_GamepadButtonStart` vaut `1` seulement à
  la première trame où le bouton est enfoncé (le port lit `1` à cette trame, `2` à la
  suivante...). Pour les menus et les écrans « appuyez sur start », c'est ce qu'il vous
  faut ; un bouton maintenu ferait défiler plusieurs écrans d'un coup. Le test
  « maintenu » utilisé pour les raquettes est `HELD`.
* Les raquettes continuent de bouger dans les états Serve et Point (`update_paddles`
  est appelé), ce qui est bien plus agréable que de les figer. Over ne l'appelle pas.
* `SELECT_PAD 0` fait de la manette 0 celle que décrivent les ports `INP_Gamepad...`.
  Seule la manette 0 contrôle les menus.
* Les routines d'état préservent *elles-mêmes* les registres, comme toutes les autres ;
  `_update` peut donc en appeler une sans se soucier de laquelle.

### Dessiner selon l'état

```asm
; _draw : effacer l'écran et dessiner ce dont l'état courant a besoin. Préserve tous les registres.
_draw:
    push  R0
    CLEAR COLOR_BG                  ; (utilise R0)
    call  _draw_court
    mov   R0, [V_STATE]
    ieq   R0, STATE_TITLE
    jf    R0, _draw_game
    call  _draw_title               ; l'écran titre n'affiche rien d'autre
    jmp   _draw_done
_draw_game:
    call  _draw_paddles
    call  _draw_scores
    mov   R0, [V_STATE]
    ieq   R0, STATE_OVER
    jt    R0, _draw_over_screen
    call  _draw_ball
    jmp   _draw_done
_draw_over_screen:
    call  _draw_over
_draw_done:
    pop   R0
    ret
```

```asm
; _draw_scores : les deux scores, près de la ligne centrale. Préserve tous les registres.
_draw_scores:
    PUSHALL R0, R1, R2
    mov   R0, 260                   ; x
    mov   R1, 16                    ; y
    mov   R2, [V_SCORE]
    call  _print_int                ; (les routines de texte sont dans lib/text.asm)
    mov   R0, 370
    mov   R2, [%eval(V_SCORE + 1)]
    call  _print_int
    POPALL R0, R1, R2
    ret

; _draw_title : préserve tous les registres.
_draw_title:
    PUSHALL R1, R2
    mov   R1, 100
    mov   R2, _str_title
    call  _print_centered
    mov   R1, 220
    mov   R2, _str_press_start
    call  _print_centered
    POPALL R1, R2
    ret

; _draw_over : qui a gagné, et comment continuer. Préserve tous les registres.
_draw_over:
    PUSHALL R0, R1, R2
    mov   R1, 150
    mov   R2, _str_p1_wins
    mov   R0, [V_WINNER]
    ieq   R0, 1
    jt    R0, _draw_over_text
    mov   R2, _str_p2_wins
_draw_over_text:
    call  _print_centered
    mov   R1, 200
    mov   R2, _str_press_start
    call  _print_centered
    POPALL R0, R1, R2
    ret

; ---------------------------------------------------------------------------
; Données : les chaînes ont un caractère par mot et se terminent par un mot à 0
; ---------------------------------------------------------------------------
_str_title:       string "P O N G"
_str_press_start: string "PRESS START"
_str_p1_wins:     string "PLAYER 1 WINS"
_str_p2_wins:     string "PLAYER 2 WINS"
```

* `_print_int` dessine un entier signé, `_print_centered` une chaîne centrée
  horizontalement (elles viennent de `lib/text.asm`, inclus après le code, comme
  `draw.asm` ; elles utilisent la police du BIOS, qui fait 10 x 20 pixels par
  caractère, voir [BIOS text](../asmref.fr.md#texte-du-bios) et
  le [chapitre 8](08-graphics.fr.md#texte)).
* Une chaîne est une donnée : `string "PRESS START"` écrit un mot par caractère et un
  mot à zéro à la fin, et l'étiquette en est l'adresse. Les routines prennent
  l'adresse dans `R2`.
* Il n'y a pas de `print(score[1])` qui convertirait quelque part un nombre en chaîne :
  `_print_int` prend l'entier et dessine elle-même ses chiffres, sans utiliser d'autre
  mémoire que la pile. Nous y reviendrons à l'étape 8.
* **L'ordre de dessin est l'ordre de peinture.** Le terrain est dessiné en premier, la
  balle en dernier ; les dessins ultérieurs recouvrent les précédents.

**Vous devriez maintenant voir** un écran titre. START (sur la manette 0) commence une
partie : la balle attend une seconde au milieu, puis part. Quand elle sort par un bord,
le score de l'autre joueur augmente, il y a une pause d'une seconde, et la balle est
servie de nouveau vers le joueur qui vient de perdre le point. À 7 points, le vainqueur
est affiché ; START ramène au titre. (Vérifié avec un START scripté à la trame 10 : les
scores montent d'un point à la fois et l'écran Over apparaît à 7.)

## Étape 6 : un adversaire contrôlé par l'ordinateur

Avec un seul humain, la raquette de droite a besoin d'un pilote. L'idée d'une IA
simple est de *jouer comme une personne aux compétences limitées*, pas de calculer le
coup parfait. Nouvelles constantes et nouvelle variable, `V_PLAYERS` (1 = contre
l'ordinateur, 2 = deux humains), que `_init` met à 1 :

```asm
%define AI_SPEED        4           ; l'ordinateur est un peu plus lent que vous
%define AI_DEADZONE     8           ; l'ordinateur ignore les écarts aussi petits (pas de tremblement)
```

Tout le cerveau de l'ordinateur tient en une routine qui répond à la même question que
`_read_dir` : « dans quel sens cette raquette doit-elle bouger ? », sous la forme
`-1`, `0` ou `+1` :

```asm
; _ai_dir : le choix de l'ordinateur pour la raquette de droite : R0 = -1, 0 ou +1, comme _read_dir.
; Elle suit la balle tant que la balle vient vers elle, sinon elle revient vers le milieu.
; Préserve tous les autres registres.
_ai_dir:
    push  R1
    push  R2
    mov   R1, %eval(SCREEN_H / 2)  ; cible : le milieu du terrain (un entier) ...
    mov   R2, [V_BALL_VX]
    fgt   R2, 0.0                   ; ... sauf si la balle se déplace vers la droite, vers nous
    jf    R2, _ai_have_target
    mov   R1, [V_BALL_Y]
    fadd  R1, BALL_HALF             ; le centre de la balle (un flottant) ...
    cfi   R1                        ; ... en pixels entiers
_ai_have_target:
    mov   R2, [%eval(V_PADDLE_Y + 1)]
    iadd  R2, PADDLE_HALF          ; R2 = le centre de notre raquette
    isub  R1, R2                    ; R1 = de combien la cible est en dessous (négatif : au-dessus)
    mov   R0, 0                     ; par défaut : rester
    mov   R2, R1
    igt   R2, AI_DEADZONE
    jf    R2, _ai_not_down
    mov   R0, 1
    jmp   _ai_done
_ai_not_down:
    ilt   R1, -AI_DEADZONE
    jf    R1, _ai_done
    mov   R0, -1
_ai_done:
    pop   R2
    pop   R1
    ret
```

* Elle suit la balle **tant que la balle vient vers elle** (`vx > 0`), sinon elle
  revient vers le milieu du terrain. La cible est le `y` du centre de la balle, un
  flottant, converti en pixels entiers avec `cfi` ; le reste de la routine est donc de
  l'arithmétique entière.
* La **zone morte** (`AI_DEADZONE` pixels) empêche la raquette de trembler : à moins
  de 8 pixels de la cible, elle reste immobile.
* Elle est battable pour trois raisons : sa vitesse (4) est inférieure à celle de la
  raquette (6) ; elle suit la position *actuelle* de la balle, pas l'endroit où elle
  arrivera ; et une balle très inclinée (une célérité proche de 11 sous un angle de 52
  degrés donne une vitesse verticale d'environ 8 pixels par trame) la distance. Réglez
  `AI_SPEED` et `AI_DEADZONE` à votre goût.

Comme `_ai_dir` renvoie le même genre de valeur que `_read_dir`, le code des raquettes
ne voit pas la différence ; `_update_paddles` choisit simplement d'où vient le nombre,
et quelle vitesse utiliser :

```asm
; _update_paddles : le joueur 0 est toujours un humain ; le joueur 1 est un humain ou l'ordinateur.
; Préserve tous les registres.
_update_paddles:
    PUSHALL R0, R1, R2
    mov   R0, 0                     ; joueur 0 = manette 0
    call  _read_dir
    mov   R1, R0
    mov   R0, 0
    mov   R2, PADDLE_SPEED
    call  _move_paddle
    mov   R0, [V_PLAYERS]
    ieq   R0, 2
    jf    R0, _update_paddles_ai
    mov   R0, 1                     ; deux joueurs : joueur 1 = manette 1
    call  _read_dir
    mov   R2, PADDLE_SPEED
    jmp   _update_paddles_move2
_update_paddles_ai:
    call  _ai_dir                   ; le même -1 / 0 / +1 que donne _read_dir
    mov   R2, AI_SPEED
_update_paddles_move2:
    mov   R1, R0
    mov   R0, 1
    call  _move_paddle
    POPALL R0, R1, R2
    ret
```

L'écran titre choisit le mode. Dans `_update_title`, Up ou Down le fait basculer :

```asm
_update_title:
    PUSHALL R0, R1
    SELECT_PAD 0
    PRESSED R0, INP_GamepadUp       ; Up ou Down choisit le mode
    PRESSED R1, INP_GamepadDown
    or    R0, R1
    jf    R0, _update_title_no_mode
    mov   R0, [V_PLAYERS]
    xor   R0, 3                     ; 1 <-> 2 (binaire 01 <-> 10)
    mov   [V_PLAYERS], R0
_update_title_no_mode:
    PRESSED R0, INP_GamepadButtonStart  ; 1 seulement à la trame où START s'enfonce
    jf    R0, _update_title_done
    in    R0, TIM_FrameCounter      ; le moment de l'appui est une bonne graine aléatoire
    out   RNG_CurrentValue, R0
    call  _new_game
_update_title_done:
    POPALL R0, R1
    ret
```

`xor R0, 3` échange `1` et `2` : `01` xor `11` donne `10`, et `10` xor `11` donne
`01`. C'est la forme en assembleur du `players = 3 - players` de Lua. `or R0, R1`
combine les deux réponses 0/1 (« Up ou Down »). L'écran titre dessine un repère à côté
du choix courant, et le texte de fin de partie dit qui a gagné :

```asm
; _draw_title : le menu des modes, avec un repère à côté du choix courant.
; Préserve tous les registres.
_draw_title:
    PUSHALL R0, R1, R2
    mov   R1, 100
    mov   R2, _str_title
    call  _print_centered
    mov   R0, [V_PLAYERS]
    ieq   R0, 1
    jf    R0, _draw_title_two
    mov   R1, 180
    mov   R2, _str_1p_on
    call  _print_centered
    mov   R1, 210
    mov   R2, _str_2p_off
    call  _print_centered
    jmp   _draw_title_help
_draw_title_two:
    mov   R1, 180
    mov   R2, _str_1p_off
    call  _print_centered
    mov   R1, 210
    mov   R2, _str_2p_on
    call  _print_centered
_draw_title_help:
    mov   R1, 280
    mov   R2, _str_help
    call  _print_centered
    POPALL R0, R1, R2
    ret

; _draw_over : qui a gagné, et comment continuer. Préserve tous les registres.
_draw_over:
    PUSHALL R0, R1, R2
    mov   R1, 150
    mov   R2, _str_p1_wins
    mov   R0, [V_WINNER]
    ieq   R0, 1
    jt    R0, _draw_over_text
    mov   R2, _str_computer_wins    ; le joueur 2 a gagné : l'ordinateur, ou un humain ?
    mov   R0, [V_PLAYERS]
    ieq   R0, 1
    jt    R0, _draw_over_text
    mov   R2, _str_p2_wins
_draw_over_text:
    call  _print_centered
    mov   R1, 200
    mov   R2, _str_press_start
    call  _print_centered
    POPALL R0, R1, R2
    ret

; ---------------------------------------------------------------------------
```

**Vous devriez maintenant voir** un menu des modes sur l'écran titre. En mode un
joueur, la raquette de droite bouge toute seule.

![L'écran titre](images/pong-title.png)

*(Vérifié dans v32sim. Un joueur, raquette humaine immobile : la raquette de droite a
bougé et l'ordinateur a gagné 7-0. Une exécution plus longue (START pressé à la trame
33 de la cartouche) a vu la balle renvoyée quinze fois, alternativement par les deux
raquettes, la célérité montant pas à pas jusqu'au plafond de 11.0 : l'ordinateur joue.
Deux joueurs, avec `Down` pressé sur l'écran titre et la manette 1 maintenant `Down` :
la raquette de droite est allée jusqu'à 296 et s'est arrêtée.)*

## Étape 7 : effets sonores

Le son a besoin de fichiers. Les trois effets sont générés par un court script qui n'utilise
que la bibliothèque standard de Python, `make_assets.py` (les mêmes sons que dans la version
Lua ; le script en est une copie). L'essentiel est le format : l'outil Vircon32
`wav2vircon` attend du **WAV 16 bits à 44100 Hz**, et le script écrit
de la stéréo avec le même échantillon dans les deux canaux.

```python
def tone(freq_start, freq_end, seconds, volume=0.45, square=True):
    """A short beep whose pitch slides from freq_start to freq_end and
    whose volume fades out linearly.  Returns a list of float samples."""
    ...

if __name__ == "__main__":
    write_wav("paddle.wav", tone(880, 880, 0.07))             # bip aigu
    write_wav("wall.wav", tone(440, 440, 0.05))               # bip plus grave
    write_wav("score.wav", tone(660, 165, 0.45, square=False))  # ton descendant
```

(Le script complet est
[`examples/pong/make_assets.py`](examples/pong/make_assets.py) ; les trois
fichiers générés sont versionnés dans `examples/pong/assets/`. Pour en savoir plus sur la
préparation des sons, voir le [chapitre 10](10-sound.fr.md#préparer-les-sons).) Dans le source, chaque son
est déclaré par une directive `%sound`, qui donne aussi un numéro au nom :

```asm
%sound   SND_PADDLE "../assets/paddle.wav"      ; les numéros de son 0, 1, 2 suivent cet ordre
%sound   SND_WALL   "../assets/wall.wav"
%sound   SND_SCORE  "../assets/score.wav"

; ---------------------------------------------------------------------------
; Constantes
; ---------------------------------------------------------------------------
```

Les numéros sont `0`, `1`, `2`, dans l'ordre d'apparition, et ce sont eux que l'on
donne au SPU. Les scripts de compilation convertissent chaque WAV avec `wav2vircon` et listent les
résultats dans le XML de la cartouche ; vous n'écrivez pas une seule ligne de XML.

### Comment le SPU joue un son

Le SPU possède des **sons** (les ressources audio de la cartouche) et **16
canaux** qui les jouent ; vous choisissez un canal, lui indiquez quel son il contient,
puis vous le démarrez ([chapitre 10](10-sound.fr.md#le-modèle-du-spu) ; les ports sont dans la
[section SPU d'asmref](../asmref.fr.md#spu)). `_sfx_play` s'en charge pour les effets de
Pong. Elle reçoit le numéro du son dans `R0` et le joue une fois sur le canal suivant parmi
les canaux 1 à 15 (le canal 0 est réservé à la musique), si bien que les effets peuvent se
chevaucher et ne coupent jamais la musique :

```asm
; _sfx_play : R0 = numéro du son. Le joue une fois sur le canal suivant parmi 1..15, pour
; que les effets puissent se chevaucher. Préserve tous les registres.
_sfx_play:
    PUSHALL R1, R2
    mov   R1, [V_SFX_CHAN]          ; 0 .. 14
    mov   R2, R1
    iadd  R2, 1                     ; canal 1 .. 15 (le canal 0 est réservé à la musique)
    out   SPU_SelectedChannel, R2
    out   SPU_Command, SPUCommand_StopSelectedChannel    ; il faut arrêter un canal pour changer son son
    out   SPU_ChannelAssignedSound, R0
    out   SPU_SelectedSound, R0
    out   SPU_SoundPlayWithLoop, 0  ; jouer une fois
    out   SPU_ChannelVolume, 1.0
    out   SPU_ChannelSpeed, 1.0     ; hauteur normale
    out   SPU_Command, SPUCommand_PlaySelectedChannel
    iadd  R1, 1
    imod  R1, 15                    ; 14 -> 0 : le son suivant prend le canal suivant
    mov   [V_SFX_CHAN], R1
    POPALL R1, R2
    ret
```

Pourquoi chaque ligne est là :

* `SPU_SelectedChannel` choisit le canal auquel se rapportent les ports
  `SPU_Channel...` et les commandes qui suivent.
* **D'abord arrêter.** Le son assigné à un canal ne peut être changé que lorsque le
  canal est *arrêté* ; sur un canal en cours de lecture, l'écriture est ignorée sans rien dire.
  Notre canal joue peut-être encore un ancien effet : on l'arrête, puis on assigne.
* `SPU_SelectedSound` et `SPU_SoundPlayWithLoop` configurent le *son* ; la boucle
  est une propriété du son, que le canal copie lorsque vous le jouez. Nous disons
  « pas de boucle » à chaque fois, pour qu'un canal qui contenait auparavant une musique en
  boucle ne puisse pas nous surprendre.
* Le volume et la vitesse sont des **flottants** (`1.0` est la valeur normale), écrits sous la
  forme du motif binaire d'un littéral flottant. Le volume par défaut est `0.5` ; les effets
  utilisent `1.0`.
* `SPUCommand_PlaySelectedChannel` démarre le son ; **on l'entend à partir de la trame
  suivante**, car le SPU produit le son une trame à la fois, au début de chaque trame.
* `imod R1, 15` fait passer le compteur de canaux par `0, 1, ... 14, 0, ...` : le
  `sfx.play()` de Lua tient la même comptabilité pour vous.

Ensuite une macro, pour que chaque événement tienne en une ligne qui ne peut perturber aucun
registre (la première macro de ce chapitre ; voir le
[chapitre 6](06-preprocessor-and-macros.fr.md#macros-dinstructions)) :

```asm
; PLAY son : joue un effet sonore sur le prochain canal libre. Préserve tous les registres.
%macro PLAY 1
    push  R0
    mov   R0, %1
    call  _sfx_play
    pop   R0
%endmacro
```

et un `PLAY` à chaque événement, aux quatre mêmes endroits que dans la version Lua :

```asm
_update_ball_not_top:
    mov   R2, R0
    fgt   R2, BALL_MAX_Y
    jf    R2, _update_ball_y_done
    mov   R0, BALL_MAX_Y
    fsgn  R1
    PLAY  SND_WALL
```

```asm
    mov   [V_BALL_X], R6            ; hors de la raquette, pour qu'elle ne puisse plus la toucher
    PLAY  SND_PADDLE
```

```asm
    mov   [R0+V_SCORE], R1          ; R1 = le nouveau score
    PLAY  SND_SCORE
```

(et `PLAY SND_WALL` aussi dans la branche du mur du haut.) Un effet sonore ne boucle jamais ;
une musique utiliserait `SPU_ChannelLoopEnabled` et des points de boucle, comme dans le chapitre
du scroller.

**Vous devriez maintenant entendre** un bip court et aigu quand une raquette frappe, un bip plus
grave quand la balle rebondit sur un mur, et un ton descendant quand un point est marqué. Une
exécution sans affichage (*headless*) n'a pas de son ; c'est donc la trace SPU de v32sim, qui
enregistre chaque écriture sur les ports du SPU, trame par trame, qui montre ce qui a été joué :

```sh
$ v32sim -B StandardBios.v32 -q -r -x --fast --seed=1 --fixed-clock --max-frames=1500 \
         --spu-trace=pong.spu --input='Start@20-21' bin/pong.v32
$ v32sim --trace-dump=pong.spu | awk '/^F /{f=$2} f==386'
F 386
W 0x303 SPU_SelectedChannel = 0x00000001 (1)
W 0x300 SPU_Command = 0x00000032 (50)
W 0x309 SPU_ChannelAssignedSound = 0x00000000 (0)
W 0x302 SPU_SelectedSound = 0x00000000 (0)
W 0x305 SPU_SoundPlayWithLoop = 0x00000000 (0)
W 0x30A SPU_ChannelVolume = 0x3F800000 (1065353216)
W 0x30B SPU_ChannelSpeed = 0x3F800000 (1065353216)
W 0x300 SPU_Command = 0x00000030 (48)
```

C'est un bip de raquette, sur le canal 1, à la 386e trame depuis la mise sous tension.
L'exécution entière :

```sh
$ v32sim --trace-dump=pong.spu | awk '/SPU_ChannelAssignedSound/ && $NF!="(-1)" {n[$NF]++} END {for (s in n) print "sound", s, "x", n[s]}' | sort
sound (0) x 5
sound (1) x 1
sound (2) x 4
```

Le son 0 (la raquette) cinq fois, le son 1 (le mur) une fois, le son 2 (le score)
quatre fois, et les canaux utilisés, dans l'ordre, ont été 1, 2, 3 ... 10 : chaque effet
sur le canal suivant. (Les écritures `-1` filtrées sont le propre son de démarrage
du BIOS.)

## Étape 8 : l'intendance, ou où vit chaque chose

Le programme est complet. Le chapitre Lua se termine par « pourquoi `print(score)` fuit un
peu » : le tas de Lua est un allocateur par incrément (*bump allocator*), `print(number)` crée
une chaîne, et chaque chaîne reste jusqu'à la réinitialisation. **En assembleur, il n'y a rien de
tel à raconter, et la raison mérite quelques paragraphes**, car c'est le revers de la même
médaille : l'environnement d'exécution du compilateur allouait des choses pour vous ; ici rien
n'alloue, vous devez donc savoir où se trouve chaque chose.

Il n'y a ni tas ni allocateur. Tout ce que possède le programme relève de l'une de ces catégories :

| Nature | Où | Dans Pong |
|---|---|---|
| variables | la RAM, aux adresses que *vous* leur avez données avec `%define` | les 15 mots `V_PADDLE_Y` ... `V_SFX_CHAN`, de `0x00000000` à `0x0000000E` |
| la pile | le haut de la RAM, `0x003FFFFF`, croissant vers le bas | les adresses de retour de `call`, les registres que vos routines `push`ent, les chiffres de `_print_int` |
| le code | la ROM de la cartouche, à partir de `0x20000000` ; en lecture seule | un peu plus de 1 100 mots |
| données constantes | la ROM de la cartouche, après le code ; en lecture seule | `_update_table`, les chaînes |
| textures et sons | pas du tout dans l'espace d'adressage du CPU : la console les charge dans la mémoire propre du GPU et du SPU, et on les utilise par leur numéro | les trois sons, `0`, `1`, `2` ; aucune texture (la police et le pixel blanc viennent du BIOS) |

Qu'advient-il alors des endroits où `print(score)` fuyait ?

* **Les chiffres du score.** `_print_int` découpe le nombre en chiffres avec `imod`
  et `idiv` et les `push`e, puis les `pop`e en les dessinant, si bien que la pile finit
  exactement là où elle avait commencé. Il n'y a aucune chaîne nulle part en RAM. Le correctif
  Lua (une table de littéraux de chiffres) n'est pas nécessaire parce que le problème n'a jamais
  existé ; le prix à payer a été d'écrire une fois la boucle des chiffres, dans `lib/text.asm`.
* **Les chaînes** (`"PRESS START"`) sont des données `string` en ROM : un mot par
  caractère, et rien à libérer. On ne peut pas non plus les modifier : **la ROM est en
  lecture seule**. Un programme qui y écrit échoue immédiatement, avec l'erreur CPU 1,
  `InvalidMemoryWrite` (un programme de test faisant `mov [R0], R1` avec `R0` pointant sur
  une chaîne s'est arrêté avec `[v32sim] system error 1 at IP=0x20000004` et
  le statut 3 sous `-x` ; voir [Erreurs CPU](15-debugging.fr.md#erreurs-cpu)).
  Tout ce qui change doit d'abord être copié en RAM ([chapitre 14](14-data-tilemaps-and-saves.fr.md#copier-en-ram)).
* **Les variables** ont exactement la taille que vous avez écrite. Rien ne grossit.

### Ce qui peut encore mal tourner

Pas des « fuites », mais la même famille de problèmes lents :

* **Un `push` non équilibré** au niveau de la boucle principale. Une routine qui empile
  plus qu'elle ne dépile plante à son `ret` (elle dépile le mauvais mot comme adresse de
  retour) et on la trouve tout de suite. Un `push` dans la boucle de `_main`, sans `pop`,
  ne planterait pas du tout : la pile descendrait simplement d'un mot à chaque trame,
  rampant vers les variables en bas de la RAM jusqu'à les piétiner (ou jusqu'à atteindre
  sa limite, `StackOverflow`). La vérification est simple, et elle vaut la peine d'être
  faite dans une session de débogage : le pointeur de pile doit être le même au début de
  chaque trame. Avec v32sim et le programme compilé avec `-g`, un fichier de commandes
  s'arrête sur `_frame` et affiche `SP` (`-g` fait écrire par l'assembleur le fichier
  `.sym` qui donne à v32sim les noms des étiquettes) :

  ```sh
  $ v32as -g --build-scripts -o obj/pong.vbin pong.asm && ./Make.sh
  ```

  `sp.cmd` :

  ```text
  break _frame
  continue
  print SP
  continue
  print SP
  continue
  print SP
  quit
  ```

  ```sh
  $ v32sim -B StandardBios.v32 --fast -q -r -x --seed=1 -C sp.cmd bin/pong.v32
  R15(SP):0x003FFFFF
  R15(SP):0x003FFFFF
  R15(SP):0x003FFFFF
  ```

  `0x003FFFFF` est la valeur de SP à la réinitialisation : rien ne reste sur la pile
  entre les trames. (Le [chapitre 15](15-debugging.fr.md#déboguer-avec-v32sim)
  présente cet outil.)
* **Une variable jamais initialisée** lit ce que contenait la RAM. Ici, chaque
  variable est écrite dans `_init`.
* **Deux variables à la même adresse** (une faute de frappe dans un `%define`) partagent un mot
  et se corrompent mutuellement sans bruit. Gardez le bloc de `%define` dans l'ordre, un mot
  chacun, comme le fait le programme.
* **Flottant et entier confondus.** Le bogue classique de l'assembleur, sans aucun
  diagnostic. Un `V_BALL_X` lu comme un entier et utilisé comme coordonnée est un
  nombre énorme. Le commentaire `FLOAT` sur la variable est votre seule note.

Voici ce que contient la RAM peu après le début d'une partie (v32sim `--dump=15` après 640
trames depuis la mise sous tension, START pressé à la trame 20 de la cartouche), décodé :

| Adresse | Variable | Mot (signé) | Signification |
|---|---|---:|---|
| `0x00` | `V_PADDLE_Y` [0] | `148` | haut de la raquette gauche |
| `0x01` | `V_PADDLE_Y` [1] | `140` | haut de la raquette droite (l'ordinateur l'a déplacée) |
| `0x02` | `V_BALL_X` | `1130758144` | le flottant `230.0` (`0x43660000`) |
| `0x03` | `V_BALL_Y` | `1129381888` | le flottant `209.0` |
| `0x04` | `V_BALL_VX` | `-1063256064` | le flottant `-5.0` (`0xC0A00000`) |
| `0x05` | `V_BALL_VY` | `1073741824` | le flottant `2.0` |
| `0x06` | `V_BALL_SPEED` | `1084227584` | le flottant `5.0` |
| `0x07` | `V_STATE` | `2` | `STATE_PLAY` |
| `0x08` | `V_TIMER` | `17` | 17 trames depuis le début de cet état |
| `0x09` | `V_WINNER` | `0` | personne pour l'instant |
| `0x0A` | `V_SERVE_DIR` | `-1` | le prochain service part à gauche |
| `0x0B`, `0x0C` | `V_SCORE` | `0`, `1` | le score |
| `0x0D` | `V_PLAYERS` | `1` | contre l'ordinateur |
| `0x0E` | `V_SFX_CHAN` | `3` | le prochain son utilise le canal 4 |

En RAM, les flottants ne sont que des motifs de 32 bits, c'est pourquoi ils s'affichent comme de
grands entiers : la machine ne sait absolument pas quels mots sont des flottants.

### Ce que coûte une trame

L'autre question d'intendance est le temps. `TIM_CycleCounter` compte les cycles CPU
utilisés jusqu'ici dans la trame en cours ([asmref](../asmref.fr.md#time)). Compiler
le jeu avec `-D SHOW_CYCLES` ajoute une surcouche de débogage (le bloc `%ifdef` de
`pong.asm`) qui l'affiche dans le coin inférieur gauche :

```sh
$ v32as --build-scripts -D SHOW_CYCLES -o obj/pong.vbin pong.asm && ./Make.sh
```

![La surcouche des cycles dans le coin inférieur gauche](images/pong-cycles.png)

L'écran titre indique environ 519 cycles et le jeu environ 688 (comptés jusqu'au
moment où le nombre est dessiné : la mise à jour et presque tout le dessin). Le
budget d'une trame est de 250 000, donc le jeu entier utilise bien moins de 1 % du CPU.
v32sim peut aussi donner les chiffres pour toute une exécution, avec `--frame-stats` :

```sh
$ v32sim -B StandardBios.v32 -q -r -x --fast --seed=1 --fixed-clock --max-frames=1500 \
         --frame-stats=fs.csv --frame-stats-skip=260 --input='Start@20-21' bin/pong.v32
[frame-stats] 1240 frames (first 260 skipped), csv /tmp/fs.csv
[frame-stats] cpu: mean 0.34%  p95 0.35%  max 0.58%  frames at 100%: 0
[frame-stats] gpu: mean 5.70%  p95 5.69%  max 6.18%  frames at 100%: 0
```

En moyenne, une trame a utilisé 0,34 % du budget CPU (environ 850 cycles ; la trame la plus
chargée en a utilisé 1 438), et le GPU 5,7 % de son budget de
pixels ([budget de pixels du GPU](../asmref.fr.md#budget-de-pixels-du-gpu)). Pong à 60 trames par
seconde est, comme prévu, loin des limites ; ces chiffres valent la peine d'être connus
car ils vous disent quelle marge aura le prochain jeu. Le chapitre 7 traite du
[budget de cycles](07-game-loop-and-timing.fr.md#le-budget-de-cycles).

## Le listing complet

<details>
<summary>examples/pong/pong.asm (version finale, 707 lignes)</summary>

```asm
; pong.asm : Pong pour Vircon32, écrit en assembleur v32as.
;
; La manette 0 contrôle la raquette gauche, la manette 1 la droite (ou bien c'est l'ordinateur).
; Haut/Bas déplacent ; sur l'écran titre, Haut/Bas choisissent le mode et START lance une partie.
; Compiler avec :   v32as --build-scripts -o obj/pong.vbin pong.asm && ./Make.sh
; Ajoutez  -D SHOW_CYCLES  pour afficher les cycles CPU utilisés par chaque trame en bas à gauche.
%include "../lib/hw.inc"
%include <v32as.inc>                ; PUSHALL / POPALL
%title   "Pong"
%version 1.0
%sound   SND_PADDLE "assets/paddle.wav"      ; les numéros de son 0, 1, 2 suivent cet ordre
%sound   SND_WALL   "assets/wall.wav"
%sound   SND_SCORE  "assets/score.wav"

; ---------------------------------------------------------------------------
; Constantes
; ---------------------------------------------------------------------------
%define COLOR_BG        0xFF281810  ; bleu foncé (0xAABBGGRR : le bleu vaut 0x28)
%define COLOR_DASH      0xFF606060  ; la ligne centrale en pointillés

%define PADDLE_W        10
%define PADDLE_H        64
%define PADDLE_SPEED    6           ; pixels par trame
%define AI_SPEED        4           ; l'ordinateur est un peu plus lent que vous
%define AI_DEADZONE     8           ; l'ordinateur ignore des écarts aussi petits (pas de tremblement)
%define MARGIN          24
%define LEFT_X          MARGIN
%assign RIGHT_X         SCREEN_W - MARGIN - PADDLE_W
%assign PADDLE_MAX_Y    SCREEN_H - PADDLE_H
%assign PADDLE_START_Y  (SCREEN_H - PADDLE_H) / 2

%define BALL_SIZE       10
%define BALL_START_X    %eval((SCREEN_W - BALL_SIZE) / 2.0)   ; flottants : 315.0 ...
%define BALL_START_Y    %eval((SCREEN_H - BALL_SIZE) / 2.0)   ; ... et 175.0
%define BALL_OFF_LEFT   %eval(float(-BALL_SIZE))              ; -10.0 : la balle est entièrement sortie à gauche
%define BALL_OFF_RIGHT  %eval(float(SCREEN_W))                 ; 640.0 : entièrement sortie à droite
%define BALL_MAX_Y      %eval(float(SCREEN_H - BALL_SIZE))    ; 350.0

%define BALL_SPEED_START 5.0        ; pixels par trame (flottants)
%define BALL_SPEED_MAX   11.0
%define SPEED_STEP       0.4        ; ajouté à chaque coup de raquette
%define MAX_BOUNCE       0.9        ; radians : environ 52 degrés par rapport à l'horizontale
%define HALF_PI          %eval(3.14159265358979 / 2)   ; cos(a) = sin(a + HALF_PI)

; où se place le bord gauche de la balle après un coup : juste devant la face de la raquette (flottants)
%define LEFT_FACE        %eval(float(LEFT_X + PADDLE_W))
%define RIGHT_FACE       %eval(float(RIGHT_X - BALL_SIZE))
; le centre de la balle peut être au plus à cette distance du centre de la raquette et la toucher encore
%define HIT_RANGE        %eval(PADDLE_H / 2.0 + BALL_SIZE / 2.0)
%define PADDLE_HALF      %eval(PADDLE_H / 2)          ; 32 (un entier)
%define BALL_HALF        %eval(BALL_SIZE / 2.0)       ; 5.0 (un flottant)

%define WIN_SCORE       7
%define SERVE_DELAY     60          ; trames pendant lesquelles la balle attend au milieu
%define POINT_DELAY     60          ; trames pour regarder le score après un point

%define STATE_TITLE     0           ; ces numéros indexent _update_table plus bas : gardez-les synchronisés
%define STATE_SERVE     1
%define STATE_PLAY      2
%define STATE_POINT     3
%define STATE_OVER      4

; ---------------------------------------------------------------------------
; Macros
; ---------------------------------------------------------------------------

; PLAY son : joue un effet sonore sur le prochain canal libre. Préserve tous les registres.
%macro PLAY 1
    push  R0
    mov   R0, %1
    call  _sfx_play
    pop   R0
%endmacro

; ---------------------------------------------------------------------------
; Variables en RAM (un mot chacune ; la pile vit en haut de la RAM, très loin)
; ---------------------------------------------------------------------------
%define V_PADDLE_Y      0x00        ; [2] bord supérieur de chaque raquette, en pixels (indice = joueur 0 ou 1)
%define V_BALL_X        0x02        ; FLOAT : bord gauche de la balle, en pixels
%define V_BALL_Y        0x03        ; FLOAT : bord supérieur de la balle
%define V_BALL_VX       0x04        ; FLOAT : vitesse, en pixels par trame
%define V_BALL_VY       0x05        ; FLOAT
%define V_BALL_SPEED    0x06        ; FLOAT : la vitesse du dernier lancer ou du dernier coup
%define V_STATE         0x07        ; STATE_TITLE ... STATE_OVER
%define V_TIMER         0x08        ; trames passées dans l'état courant
%define V_WINNER        0x09        ; 1 ou 2 une fois la partie terminée
%define V_SERVE_DIR     0x0A        ; +1 : service vers la droite, -1 : vers la gauche
%define V_SCORE         0x0B        ; [2] points de chaque joueur
%define V_PLAYERS       0x0D        ; 1 = contre l'ordinateur, 2 = deux humains
%define V_SFX_CHAN      0x0E        ; le canal SPU du prochain effet sonore, moins 1 (0 .. 14)

; ---------------------------------------------------------------------------
; Le programme
; ---------------------------------------------------------------------------
_main:
    call  _init
_frame:
    call  _update
    call  _draw
    wait                            ; dormir jusqu'au début de la trame suivante
    jmp   _frame

; _init : donne à chaque variable sa valeur de départ. Préserve tous les registres.
_init:
    push  R0
    mov   R0, 0
    mov   [V_WINNER], R0
    mov   R0, 1
    mov   [V_PLAYERS], R0           ; un joueur contre l'ordinateur, jusqu'à ce que le menu dise autre chose
    mov   R0, 0
    mov   [V_SFX_CHAN], R0
    call  _new_game                 ; scores, raquettes, balle, direction du service ...
    mov   R0, STATE_TITLE           ; ... puis afficher le titre au lieu de servir
    call  _set_state
    pop   R0
    ret

; _set_state : R0 = le nouvel état. Remet à zéro le minuteur d'état. Préserve tous les registres.
_set_state:
    push  R1
    mov   [V_STATE], R0
    mov   R1, 0
    mov   [V_TIMER], R1
    pop   R1
    ret

; _sfx_play : R0 = numéro du son. Le joue une fois sur le canal suivant parmi 1..15, pour
; que les effets puissent se chevaucher. Préserve tous les registres.
_sfx_play:
    PUSHALL R1, R2
    mov   R1, [V_SFX_CHAN]          ; 0 .. 14
    mov   R2, R1
    iadd  R2, 1                     ; canal 1 .. 15 (le canal 0 est réservé à la musique)
    out   SPU_SelectedChannel, R2
    out   SPU_Command, SPUCommand_StopSelectedChannel    ; il faut arrêter un canal pour changer son son
    out   SPU_ChannelAssignedSound, R0
    out   SPU_SelectedSound, R0
    out   SPU_SoundPlayWithLoop, 0  ; jouer une fois
    out   SPU_ChannelVolume, 1.0
    out   SPU_ChannelSpeed, 1.0     ; hauteur normale
    out   SPU_Command, SPUCommand_PlaySelectedChannel
    iadd  R1, 1
    imod  R1, 15                    ; 14 -> 0 : le son suivant prend le canal suivant
    mov   [V_SFX_CHAN], R1
    POPALL R1, R2
    ret

; _update : une trame de logique de jeu : compter la trame, puis exécuter la routine de
; l'état courant via une table de sauts. Préserve tous les registres.
_update:
    PUSHALL R0, R1
    mov   R0, [V_TIMER]
    iadd  R0, 1
    mov   [V_TIMER], R0
    mov   R0, [V_STATE]
    mov   R1, _update_table         ; adresse de la table
    iadd  R1, R0                    ; adresse de l'entrée de cet état
    mov   R1, [R1]                  ; l'entrée : l'adresse d'une routine
    call  R1
    POPALL R0, R1
    ret

; un mot par état, dans l'ordre des numéros STATE_
_update_table:
    pointer _update_title, _update_serve, _update_play, _update_point, _update_over

; _new_game : scores à 0, raquettes centrées, direction de service aléatoire, balle au milieu.
; Préserve tous les registres.
_new_game:
    push  R0
    mov   R0, 0
    mov   [V_SCORE], R0
    mov   [%eval(V_SCORE + 1)], R0
    mov   R0, PADDLE_START_Y
    mov   [V_PADDLE_Y], R0
    mov   [%eval(V_PADDLE_Y + 1)], R0
    in    R0, RNG_CurrentValue      ; un nombre pseudo-aléatoire positif
    imod  R0, 2                     ; 0 ou 1 ...
    imul  R0, 2
    isub  R0, 1                     ; ... -> -1 ou +1
    mov   [V_SERVE_DIR], R0
    call  _reset_ball
    mov   R0, STATE_SERVE
    call  _set_state
    pop   R0
    ret

; _reset_ball : balle au milieu, immobile, vitesse revenue à la valeur de départ.
; Préserve tous les registres.
_reset_ball:
    push  R0
    mov   R0, BALL_START_X
    mov   [V_BALL_X], R0
    mov   R0, BALL_START_Y
    mov   [V_BALL_Y], R0
    mov   R0, 0.0
    mov   [V_BALL_VX], R0
    mov   [V_BALL_VY], R0
    mov   R0, BALL_SPEED_START
    mov   [V_BALL_SPEED], R0
    pop   R0
    ret

; _launch_ball : vitesse = direction du service * vitesse, et une composante verticale aléatoire -3.0 .. +3.0.
; Préserve tous les registres.
_launch_ball:
    PUSHALL R0, R1
    mov   R0, [V_SERVE_DIR]         ; un entier, -1 ou +1
    cif   R0                        ; ... en flottant
    mov   R1, [V_BALL_SPEED]
    fmul  R0, R1
    mov   [V_BALL_VX], R0
    in    R0, RNG_CurrentValue
    imod  R0, 7                     ; 0 .. 6
    isub  R0, 3                     ; -3 .. +3
    cif   R0
    mov   [V_BALL_VY], R0
    POPALL R0, R1
    ret

; _award_point : R0 = le joueur qui a marqué (0 ou 1). Préserve tous les registres.
_award_point:
    PUSHALL R0, R1, R2
    mov   R1, [R0+V_SCORE]
    iadd  R1, 1
    mov   [R0+V_SCORE], R1          ; R1 = le nouveau score
    PLAY  SND_SCORE
    mov   R2, R0                    ; R2 = celui qui a marqué
    mov   R0, 1                     ; le perdant reçoit le service suivant : le joueur 0 a marqué,
    jf    R2, _award_dir_set        ; donc service vers la droite (+1) ...
    mov   R0, -1                    ; ... sinon vers la gauche
_award_dir_set:
    mov   [V_SERVE_DIR], R0
    ilt   R1, WIN_SCORE             ; R1 < 7 : la partie continue
    jt    R1, _award_next
    iadd  R2, 1                     ; à l'écran, les joueurs s'appellent 1 et 2
    mov   [V_WINNER], R2
    mov   R0, STATE_OVER
    call  _set_state
    jmp   _award_done
_award_next:
    mov   R0, STATE_POINT
    call  _set_state
_award_done:
    POPALL R0, R1, R2
    ret

; ---- une routine de mise à jour par état ; chacune préserve tous les registres ----

_update_title:
    PUSHALL R0, R1
    SELECT_PAD 0
    PRESSED R0, INP_GamepadUp       ; Haut ou Bas choisit le mode
    PRESSED R1, INP_GamepadDown
    or    R0, R1
    jf    R0, _update_title_no_mode
    mov   R0, [V_PLAYERS]
    xor   R0, 3                     ; 1 <-> 2 (binaire 01 <-> 10)
    mov   [V_PLAYERS], R0
_update_title_no_mode:
    PRESSED R0, INP_GamepadButtonStart  ; 1 seulement à la trame où START s'enfonce
    jf    R0, _update_title_done
    in    R0, TIM_FrameCounter      ; l'instant de l'appui est une bonne graine aléatoire
    out   RNG_CurrentValue, R0
    call  _new_game
_update_title_done:
    POPALL R0, R1
    ret

_update_serve:
    push  R0
    call  _update_paddles           ; les raquettes bougent pendant que la balle attend
    mov   R0, [V_TIMER]
    ige   R0, SERVE_DELAY
    jf    R0, _update_serve_done
    call  _launch_ball
    mov   R0, STATE_PLAY
    call  _set_state
_update_serve_done:
    pop   R0
    ret

_update_play:
    call  _update_paddles
    call  _update_ball
    ret

_update_point:
    push  R0
    call  _update_paddles
    mov   R0, [V_TIMER]
    ige   R0, POINT_DELAY
    jf    R0, _update_point_done
    call  _reset_ball
    mov   R0, STATE_SERVE
    call  _set_state
_update_point_done:
    pop   R0
    ret

_update_over:
    push  R0
    SELECT_PAD 0
    PRESSED R0, INP_GamepadButtonStart
    jf    R0, _update_over_done
    mov   R0, STATE_TITLE
    call  _set_state
_update_over_done:
    pop   R0
    ret

; _read_dir : R0 = numéro de manette (0 ou 1)  ->  R0 = -1 (Haut), 0 ou +1 (Bas)
_read_dir:
    push  R1
    out   INP_SelectedGamepad, R0
    mov   R0, 0
    HELD  R1, INP_GamepadUp         ; R1 = 1 tant que Haut est maintenu
    isub  R0, R1
    HELD  R1, INP_GamepadDown
    iadd  R0, R1
    pop   R1
    ret

; _move_paddle : R0 = joueur (0 ou 1), R1 = direction (-1, 0, +1), R2 = vitesse.
; Déplace la raquette et la garde à l'écran. Préserve tous les registres.
_move_paddle:
    push  R3
    push  R4
    mov   R4, R1
    imul  R4, R2                    ; R4 = distance = direction * vitesse
    mov   R3, [R0+V_PADDLE_Y]       ; R3 = le y de la raquette ([reg+nombre] = élément de tableau)
    iadd  R3, R4
    imax  R3, 0                     ; borner : pas au-dessus du haut ...
    imin  R3, PADDLE_MAX_Y          ; ... ni en dessous du bas
    mov   [R0+V_PADDLE_Y], R3
    pop   R4
    pop   R3
    ret

; _ai_dir : le choix de l'ordinateur pour la raquette droite : R0 = -1, 0 ou +1, comme _read_dir.
; Elle suit la balle quand la balle vient vers elle, sinon elle revient vers le milieu.
; Préserve tous les autres registres.
_ai_dir:
    push  R1
    push  R2
    mov   R1, %eval(SCREEN_H / 2)  ; cible : le milieu du terrain (un entier) ...
    mov   R2, [V_BALL_VX]
    fgt   R2, 0.0                   ; ... sauf si la balle va à droite, vers nous
    jf    R2, _ai_have_target
    mov   R1, [V_BALL_Y]
    fadd  R1, BALL_HALF             ; le centre de la balle (un flottant) ...
    cfi   R1                        ; ... en pixels entiers
_ai_have_target:
    mov   R2, [%eval(V_PADDLE_Y + 1)]
    iadd  R2, PADDLE_HALF          ; R2 = le centre de notre raquette
    isub  R1, R2                    ; R1 = de combien la cible est en dessous (négatif : au-dessus)
    mov   R0, 0                     ; par défaut : ne pas bouger
    mov   R2, R1
    igt   R2, AI_DEADZONE
    jf    R2, _ai_not_down
    mov   R0, 1
    jmp   _ai_done
_ai_not_down:
    ilt   R1, -AI_DEADZONE
    jf    R1, _ai_done
    mov   R0, -1
_ai_done:
    pop   R2
    pop   R1
    ret

; _update_paddles : le joueur 0 est toujours un humain ; le joueur 1 est un humain ou l'ordinateur.
; Préserve tous les registres.
_update_paddles:
    PUSHALL R0, R1, R2
    mov   R0, 0                     ; joueur 0 = manette 0
    call  _read_dir
    mov   R1, R0
    mov   R0, 0
    mov   R2, PADDLE_SPEED
    call  _move_paddle
    mov   R0, [V_PLAYERS]
    ieq   R0, 2
    jf    R0, _update_paddles_ai
    mov   R0, 1                     ; deux joueurs : joueur 1 = manette 1
    call  _read_dir
    mov   R2, PADDLE_SPEED
    jmp   _update_paddles_move2
_update_paddles_ai:
    call  _ai_dir                   ; les mêmes -1 / 0 / +1 que donne _read_dir
    mov   R2, AI_SPEED
_update_paddles_move2:
    mov   R1, R0
    mov   R0, 1
    call  _move_paddle
    POPALL R0, R1, R2
    ret

; _update_ball : déplace la balle, la fait rebondir sur les bords haut et bas et sur les raquettes,
; et accorde un point quand elle sort du terrain.
; Préserve tous les registres.
_update_ball:
    PUSHALL R0, R1, R2
    ; --- axe x : position += vitesse. Sortir du terrain donne un point, pas un rebond ---
    mov   R0, [V_BALL_X]
    mov   R1, [V_BALL_VX]
    fadd  R0, R1
    mov   [V_BALL_X], R0
    ; --- axe y : pareil ---
    mov   R0, [V_BALL_Y]
    mov   R1, [V_BALL_VY]
    fadd  R0, R1
    mov   R2, R0
    flt   R2, 0.0
    jf    R2, _update_ball_not_top
    mov   R0, 0.0
    fsgn  R1
    PLAY  SND_WALL
    jmp   _update_ball_y_done
_update_ball_not_top:
    mov   R2, R0
    fgt   R2, BALL_MAX_Y
    jf    R2, _update_ball_y_done
    mov   R0, BALL_MAX_Y
    fsgn  R1
    PLAY  SND_WALL
_update_ball_y_done:
    mov   [V_BALL_Y], R0
    mov   [V_BALL_VY], R1
    ; --- raquettes ---
    mov   R0, 0
    call  _bounce_off_paddle
    mov   R0, 1
    call  _bounce_off_paddle
    ; --- entièrement sortie par la gauche ou la droite : l'autre joueur marque ---
    mov   R0, [V_BALL_X]
    mov   R1, R0
    flt   R1, BALL_OFF_LEFT         ; x + BALL_SIZE < 0
    jf    R1, _update_ball_not_off_left
    mov   R0, 1
    call  _award_point
    jmp   _update_ball_done
_update_ball_not_off_left:
    fgt   R0, BALL_OFF_RIGHT        ; x > 640
    jf    R0, _update_ball_done
    mov   R0, 0
    call  _award_point
_update_ball_done:
    POPALL R0, R1, R2
    ret

; _overlap1d : les intervalles [a, a+asize) et [b, b+bsize) se chevauchent-ils ?
;   R0 = a, R1 = asize, R2 = b, R3 = bsize (entiers)   ->   R0 = 1 ou 0
; Préserve tous les autres registres.
_overlap1d:
    push  R4
    push  R5
    mov   R4, R2
    iadd  R4, R3                    ; R4 = b + bsize
    mov   R5, R0
    ilt   R5, R4                    ; R5 = (a < b + bsize)
    iadd  R0, R1                    ; R0 = a + asize
    mov   R4, R2
    ilt   R4, R0                    ; R4 = (b < a + asize)
    and   R5, R4                    ; les deux doivent être vrais
    mov   R0, R5
    pop   R5
    pop   R4
    ret

; _bounce_off_paddle : R0 = joueur (0 = raquette gauche, 1 = raquette droite).
; Si la balle se dirige vers cette raquette et la touche, la renvoyer avec un angle qui
; dépend de l'endroit de l'impact, et l'accélérer. Préserve tous les registres.
_bounce_off_paddle:
    PUSHALL R0, R1, R2, R3, R4, R5, R6, R7
    mov   R4, LEFT_X                ; R4 = x de cette raquette
    mov   R5, 1.0                   ; R5 = direction dans laquelle repart la balle (flottant)
    mov   R6, LEFT_FACE             ; R6 = où va le x de la balle après le coup (flottant)
    jf    R0, _bounce_picked        ; joueur 0 : ces valeurs sont les bonnes
    mov   R4, RIGHT_X
    mov   R5, -1.0
    mov   R6, RIGHT_FACE
_bounce_picked:
    mov   R7, R0                    ; R7 = joueur (R0 sert maintenant aux arguments)
    ; seule une balle qui se dirige vers cette raquette peut la toucher
    mov   R1, [V_BALL_VX]
    fmul  R1, R5
    fgt   R1, 0.0                   ; vx * dir > 0 : elle s'éloigne déjà
    jt    R1, _bounce_done
    ; chevauchement en x ...
    mov   R0, [V_BALL_X]
    cfi   R0                        ; les collisions se testent en pixels entiers
    mov   R1, BALL_SIZE
    mov   R2, R4
    mov   R3, PADDLE_W
    call  _overlap1d
    jf    R0, _bounce_done
    ; ... et en y
    mov   R0, [V_BALL_Y]
    cfi   R0
    mov   R1, BALL_SIZE
    mov   R2, [R7+V_PADDLE_Y]
    mov   R3, PADDLE_H
    call  _overlap1d
    jf    R0, _bounce_done
    ; --- touchée. Où ? -1.0 = bord supérieur de la raquette, +1.0 = bord inférieur ---
    mov   R0, [V_BALL_Y]
    fadd  R0, BALL_HALF             ; le y du centre de la balle
    mov   R1, [R7+V_PADDLE_Y]
    iadd  R1, PADDLE_HALF           ; le y du centre de la raquette, un entier ...
    cif   R1                        ; ... converti en flottant
    fsub  R0, R1
    fdiv  R0, HIT_RANGE
    fmax  R0, -1.0                  ; borner à -1.0 .. +1.0
    fmin  R0, 1.0
    fmul  R0, MAX_BOUNCE            ; R0 = l'angle, en radians
    ; --- plus vite ---
    mov   R1, [V_BALL_SPEED]
    fadd  R1, SPEED_STEP
    fmin  R1, BALL_SPEED_MAX
    mov   [V_BALL_SPEED], R1
    ; --- nouvelle vitesse : vy = vitesse * sin(angle), vx = dir * vitesse * cos(angle) ---
    mov   R2, R0
    sin   R2
    fmul  R2, R1
    mov   [V_BALL_VY], R2
    fadd  R0, HALF_PI               ; cos(a) = sin(a + pi/2) : il n'y a pas d'instruction cos
    sin   R0
    fmul  R0, R1
    fmul  R0, R5
    mov   [V_BALL_VX], R0
    mov   [V_BALL_X], R6            ; hors de la raquette, pour qu'elle ne puisse plus la toucher
    PLAY  SND_PADDLE
_bounce_done:
    POPALL R0, R1, R2, R3, R4, R5, R6, R7
    ret

; _draw : efface l'écran et dessine ce dont l'état courant a besoin. Préserve tous les registres.
_draw:
    push  R0
    CLEAR COLOR_BG                  ; (utilise R0)
    call  _draw_court
%ifdef SHOW_CYCLES
    call  _draw_cycles
%endif
    mov   R0, [V_STATE]
    ieq   R0, STATE_TITLE
    jf    R0, _draw_game
    call  _draw_title               ; l'écran titre n'affiche rien d'autre
    jmp   _draw_done
_draw_game:
    call  _draw_paddles
    call  _draw_scores
    mov   R0, [V_STATE]
    ieq   R0, STATE_OVER
    jt    R0, _draw_over_screen
    call  _draw_ball
    jmp   _draw_done
_draw_over_screen:
    call  _draw_over
_draw_done:
    pop   R0
    ret

; _draw_court : une ligne centrale en pointillés, des tirets de 4 x 12 pixels tous les 24 pixels.
; Préserve tous les registres.
_draw_court:
    PUSHALL R0, R1, R2, R3, R4
    mov   R1, 0                     ; R1 = y du tiret
_draw_court_loop:
    mov   R0, 318                   ; x
    mov   R2, 4                     ; largeur
    mov   R3, 12                    ; hauteur
    mov   R4, COLOR_DASH
    call  _fill_rect                ; (préserve R1, donc y survit)
    iadd  R1, 24
    mov   R0, R1
    ilt   R0, SCREEN_H              ; toujours à l'écran ?
    jt    R0, _draw_court_loop
    POPALL R0, R1, R2, R3, R4
    ret

; _draw_paddles : deux barres blanches. Préserve tous les registres.
_draw_paddles:
    PUSHALL R0, R1, R2, R3, R4
    mov   R2, PADDLE_W
    mov   R3, PADDLE_H
    mov   R4, COLOR_WHITE
    mov   R0, LEFT_X
    mov   R1, [V_PADDLE_Y]
    call  _fill_rect                ; (préserve R2..R4, on ne les règle donc qu'une fois)
    mov   R0, RIGHT_X
    mov   R1, [%eval(V_PADDLE_Y + 1)]
    call  _fill_rect
    POPALL R0, R1, R2, R3, R4
    ret

; _draw_ball : la position de la balle est flottante ; le GPU veut des pixels entiers, donc on
; convertit (cfi tronque vers zéro). Préserve tous les registres.
_draw_ball:
    PUSHALL R0, R1, R2, R3, R4
    mov   R0, [V_BALL_X]
    cfi   R0                        ; flottant -> entier
    mov   R1, [V_BALL_Y]
    cfi   R1
    mov   R2, BALL_SIZE
    mov   R3, BALL_SIZE
    mov   R4, COLOR_WHITE
    call  _fill_rect
    POPALL R0, R1, R2, R3, R4
    ret

; _draw_scores : les deux scores, près de la ligne centrale. Préserve tous les registres.
_draw_scores:
    PUSHALL R0, R1, R2
    mov   R0, 260                   ; x
    mov   R1, 16                    ; y
    mov   R2, [V_SCORE]
    call  _print_int                ; (les routines de texte sont dans lib/text.asm)
    mov   R0, 370
    mov   R2, [%eval(V_SCORE + 1)]
    call  _print_int
    POPALL R0, R1, R2
    ret

; _draw_title : le menu des modes, avec un repère à côté du choix courant.
; Préserve tous les registres.
_draw_title:
    PUSHALL R0, R1, R2
    mov   R1, 100
    mov   R2, _str_title
    call  _print_centered
    mov   R0, [V_PLAYERS]
    ieq   R0, 1
    jf    R0, _draw_title_two
    mov   R1, 180
    mov   R2, _str_1p_on
    call  _print_centered
    mov   R1, 210
    mov   R2, _str_2p_off
    call  _print_centered
    jmp   _draw_title_help
_draw_title_two:
    mov   R1, 180
    mov   R2, _str_1p_off
    call  _print_centered
    mov   R1, 210
    mov   R2, _str_2p_on
    call  _print_centered
_draw_title_help:
    mov   R1, 280
    mov   R2, _str_help
    call  _print_centered
    POPALL R0, R1, R2
    ret

; _draw_over : qui a gagné, et comment continuer. Préserve tous les registres.
_draw_over:
    PUSHALL R0, R1, R2
    mov   R1, 150
    mov   R2, _str_p1_wins
    mov   R0, [V_WINNER]
    ieq   R0, 1
    jt    R0, _draw_over_text
    mov   R2, _str_computer_wins    ; le joueur 2 a gagné : l'ordinateur, ou un humain ?
    mov   R0, [V_PLAYERS]
    ieq   R0, 1
    jt    R0, _draw_over_text
    mov   R2, _str_p2_wins
_draw_over_text:
    call  _print_centered
    mov   R1, 200
    mov   R2, _str_press_start
    call  _print_centered
    POPALL R0, R1, R2
    ret

%ifdef SHOW_CYCLES
; _draw_cycles : une surcouche de débogage, compilée seulement avec -D SHOW_CYCLES. TIM_CycleCounter
; compte les cycles CPU utilisés jusqu'ici dans cette trame (sur 250 000) : c'est donc ce que
; coûtent la mise à jour et le dessin qui précèdent ce point. Préserve tous les registres.
_draw_cycles:
    PUSHALL R0, R1, R2
    in    R2, TIM_CycleCounter
    mov   R0, 8                     ; x
    mov   R1, 336                   ; y
    call  _print_int
    POPALL R0, R1, R2
    ret
%endif

; ---------------------------------------------------------------------------
; Données : les chaînes ont un caractère par mot et se terminent par un mot à 0
; ---------------------------------------------------------------------------
_str_title:         string "P O N G"
_str_1p_on:         string "> 1 PLAYER <"
_str_1p_off:        string "  1 PLAYER  "
_str_2p_on:         string "> 2 PLAYERS <"
_str_2p_off:        string "  2 PLAYERS  "
_str_help:          string "UP/DOWN: MODE     START: PLAY"
_str_press_start:   string "PRESS START"
_str_p1_wins:       string "PLAYER 1 WINS"
_str_p2_wins:       string "PLAYER 2 WINS"
_str_computer_wins: string "THE COMPUTER WINS"

%include "../lib/text.asm"
%include "../lib/draw.asm"
```

</details>

## Compilez-le

Depuis `examples/pong/`, avec les DevTools de Vircon32 (`packrom`, `wav2vircon`)
et `v32as` dans votre `PATH` ([chapitre 2](02-installing.fr.md)) :

```sh
$ python3 make_assets.py       # facultatif : les WAV sont déjà là
$ v32as --build-scripts -o obj/pong.vbin pong.asm
$ ./Make.sh                    # sous Windows : Make.bat
Optimize the ASM code
--------------------------

Assemble the ASM code
--------------------------

Convert the textures and sounds
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
```

`v32as --build-scripts` écrit la définition de la cartouche `obj/pong.xml` (à partir de
`%title`, `%version` et des trois lignes `%sound`) et les deux scripts
`Make.sh` et `Make.bat`, puis `Make.sh` assemble, convertit chaque son avec
`wav2vircon`, et empaquette `bin/pong.v32` avec `packrom` (tout sauf la
cartouche atterrit dans `obj/`). Si `v32opt` est installé,
il construit aussi un `bin/pongOpt.v32` optimisé ; sur ce programme écrit à la main,
l'optimiseur n'a rien à gagner (le `obj/pongOpt.vbin` optimisé fait 4 octets, un mot,
*de plus*), et les deux cartouches se sont comportées de façon identique lors de la même
exécution scriptée ; utilisez donc `bin/pong.v32`. Les éléments de la chaîne de compilation
sont expliqués au [chapitre 5](05-build-pipeline.fr.md). Chargez `bin/pong.v32` dans l'émulateur
Vircon32 ou lancez-le dans [v32sim](https://github.com/wedge1020/v32sim) ; une exécution sans
affichage, avec des entrées scriptées et des captures d'écran, est ce qu'a utilisé ce chapitre :

```sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --seed=1 --fixed-clock --max-frames=2200 \
         --screenshot-at=1400 --screenshot-file=over-%d.png \
         --input='Start@10-11' bin/pong.v32
[screenshot] frame 1400: wrote over-1400.png
```

Avec `--input` et `--input2`, vous pouvez maintenir des boutons sur les manettes 0 et 1 trame
par trame (`Down@60-100` maintient Bas de la 60e trame de la cartouche à la 100e), si bien
qu'une partie peut être jouée par script. Cette exécution a donné l'écran de fin de partie :

![Fin de partie : l'ordinateur gagne 7-0](images/pong-over.png)

Et une trame au milieu d'une partie à un joueur, la raquette droite pilotée
par l'ordinateur :

![Une partie en cours](images/pong-play.png)

Aucun des fichiers générés n'est conservé dans le dépôt (`rm -rf bin obj
Make.sh Make.bat` les supprime tous) ; voir `examples/.gitignore`.

## L'assembleur face à Lua : ce qui a été plus facile, ce qui a été plus difficile

| | En assembleur |
|---|---|
| **Plus facile** | Borner une valeur, c'est `imax` puis `imin`. La direction d'une raquette est `down - up`, sans `if`. Basculer un mode 1/2, c'est `xor R0, 3`. L'aiguillage des états est une table de sauts de quatre instructions. `_print_int` affiche un score sans aucune allocation, donc pas de fuite et pas de table de chiffres. Le code entier (raquettes, scores, minuteurs) est exact et rapide. Vous voyez chaque coût : le jeu entier utilise moins de 1 % d'une trame. |
| **Plus difficile** | Pas d'expressions : les sommes et les moitiés de constantes demandent `%assign` ou `%eval`. Pas de `cos`. Pas de variables locales nommées : huit registres portent le rebond, et c'est vous qui décidez qui sauvegarde quoi. Une comparaison détruit son opérande, et un `if` est un test plus un saut. Une routine peut renvoyer une valeur ; deux, cela veut dire deux registres ou la RAM. Entiers et flottants sont votre problème : rien ne les vérifie. Les variables doivent être initialisées et adressées à la main. Environ deux fois plus de lignes (707 contre 339, commentaires compris). |
| **Semblable** | Le modèle par trames, la séparation mise à jour/dessin, les règles et les états dans leur ensemble, l'idée de l'IA, le genre de sons, la capture d'écran obtenue. (Les deux jeux n'avaient pas à être identiques, et certaines constantes ne sont partagées que parce que cela facilitait la comparaison.) |

## Idées pour aller plus loin

* **Des murs visibles et un plus joli terrain.** Dessinez une fine barre en haut et
  en bas avec `_fill_rect`, et une bordure.
* **Des chiffres plus grands.** Dessinez les scores avec des segments `_fill_rect`, ou avec une
  texture de chiffres (le [chapitre 8](08-graphics.fr.md#textures) et le chapitre Snake
  montrent comment construire une planche de sprites).
* **De l'effet.** Laissez le mouvement propre de la raquette s'ajouter à `V_BALL_VY` au moment
  du coup : vous avez déjà dans `R0` le `-1`/`0`/`+1` de `_read_dir`.
* **Une pause.** Ajoutez un `STATE_PAUSE` dans lequel on entre avec `PRESSED` sur START pendant
  le jeu, et une sixième entrée dans `_update_table`. Le diagramme montre combien cela coûte peu ;
  la table montre ce qu'il ne faut pas oublier.
* **Des niveaux de difficulté.** Faites de `AI_SPEED` et `AI_DEADZONE` des variables choisies sur
  l'écran titre, ou ne laissez l'IA réagir que lorsque la balle a passé la ligne
  médiane.
* **Détectez le second joueur** avec `INP_GamepadConnected` au lieu du menu
  ([chapitre 9](09-input.fr.md#deux-joueurs)).
* **Une variante à deux balles** : les variables de la balle font cinq mots ; faites-en un
  tableau de deux balles, indexé avec `[R0+...]` comme les raquettes, et mesurez ce que
  cela coûte avec la surcouche `SHOW_CYCLES`.
* **Des services variés.** Rendez aléatoire la hauteur du service, ou laissez le serveur viser
  avec Haut/Bas avant d'appuyer sur START.

---

← [10. Son](10-sound.fr.md) · [Index](README.fr.md) · [12. Tutoriel : Snake](12-tutorial-snake.fr.md) →
