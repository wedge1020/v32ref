[English](14-data-tilemaps-and-saves.md) | [Español](14-data-tilemaps-and-saves.es.md) | **Français**

# 14. Données, cartes de tuiles et sauvegardes

Un jeu, c'est du code et des *données* : dispositions de niveaux, tables de consultation, rectangles de sprites, meilleurs scores. Ce chapitre traite des données. Vous verrez comment écrire et lire des tables en v32as (`integer`, `float`, `pointer` et `string`), comment intégrer à la cartouche un fichier binaire produit par un script (`datafile`), comment faire *calculer* une table par l'assembleur avec `%rep` et `%eval` (une table de sinus), un format de **carte de tuiles** avec une caméra qui ne dessine que ce qui est à l'écran, comment copier des données de la ROM vers la RAM avec `movs` quand vous devez les modifier, et comment conserver une sauvegarde sur la **carte mémoire** en toute sécurité.

Il vous faut [4. L'essentiel de l'assembleur](04-assembly-essentials.fr.md), [6. Le préprocesseur et les macros](06-preprocessor-and-macros.fr.md) et [8. Graphismes](08-graphics.fr.md) ; [12. Tutoriel : Snake](12-tutorial-snake.fr.md) utilise une première forme, simple, de la carte mémoire. Les programmes sont dans [`examples/ch14-data/`](examples/ch14-data/README.fr.md), qui contient aussi un [README](examples/ch14-data/README.fr.md) décrivant le format de carte de tuiles. La version Lua de ce chapitre est [14. Cartes de tuiles et sauvegardes](../v32lua/14-tilemaps-and-saves.fr.md) ; là-bas, le compilateur cache la plus grande partie de la mémoire ; ici, vous la voyez tout entière.

> [!NOTE]
> Tout ce qui suit a été assemblé avec v32as `20270101-release` et exécuté dans [v32sim](https://github.com/wedge1020/v32sim) avec des entrées scriptées ; chaque bloc de sortie est réel. Compilez n'importe quel programme du chapitre depuis `examples/ch14-data/` avec `v32as --build-scripts -o obj/NAME.vbin NAME.asm && ./Make.sh`.

## Sommaire

- [Des tables en ROM](#des-tables-en-rom)
- [Des fichiers binaires avec datafile](#des-fichiers-binaires-avec-datafile)
- [Des tables générées](#des-tables-générées)
- [Cartes de tuiles](#cartes-de-tuiles)
- [Copier en RAM](#copier-en-ram)
- [La carte mémoire](#la-carte-mémoire)
- [Tester et compiler](#tester-et-compiler)

## Des tables en ROM

Les directives de données (`integer`, `float`, `pointer`, `string`, `datafile`) écrivent des mots **dans le programme**, à l'endroit où se trouve la directive, et une étiquette placée devant donne l'adresse du premier mot ([asmref](../asmref.fr.md#directives-de-données-de-lassembleur)). Quatre choses à retenir à leur sujet :

| Directive | Mots écrits | Remarques |
|---|---|---|
| `integer 1, -2, 0x10` | un par valeur | |
| `float 0.75, 3` | un par valeur | `3` devient `3.0` ; le mot est le motif binaire du flottant |
| `pointer _a, _b` | un par étiquette | l'*adresse* de chaque étiquette |
| `string "ab"` | un **par caractère**, puis un mot à 0 | pas une chaîne d'octets à la C : chaque caractère occupe un mot entier. (`zstring`, un ajout de v32as, en range quatre par mot.) |

* **C'est de la ROM.** Le programme s'exécute depuis la cartouche, qui est en lecture seule : une table étiquetée peut être lue mais pas écrite. Une écriture à une adresse de ROM est une erreur CPU (`InvalidMemoryWrite`, [asmref](../asmref.fr.md#codes-derreur-du-cpu)). Les données que vous voulez modifier ont leur place en RAM ([Copier en RAM](#copier-en-ram) plus bas).
* **Tout est un mot.** L'élément `i` d'une table en `_t` se trouve à l'adresse `_t + i`, jamais `_t + 4 * i`. Un enregistrement de `N` mots est en `_t + N * i` : son *pas* (*stride*) est `N`.
* **C'est vous qui choisissez le type ; la table ne le connaît pas.** `integer 5` et `float 7.0e-45` peuvent être le même mot ; ce qui décide, c'est l'instruction avec laquelle vous le lisez (`iadd` ou `fadd`, `cif` / `cfi` pour convertir). Gardez sur chaque table un commentaire qui dit ce que sont ses mots.
* **Le CPU ne doit pas tomber dessus.** Données et code partagent un même flux, les tables vont donc après la dernière instruction qui peut s'exécuter (après le `jmp` final de la boucle principale), ou après des `ret`, jamais au milieu d'une suite linéaire de code.

Pour lire une table, mettez son adresse dans un registre et utilisez `[reg]` ou `[reg + offset]`. Le décalage doit être un simple entier, donc un champ d'enregistrement s'écrit `[R3 + ITEM_PRICE]` avec `ITEM_PRICE` défini à 1 par `%define`, mais **jamais une étiquette** : `mov R1, [R0 + _table]` n'existe pas ([asmref](../asmref.fr.md#taille-des-instructions-et-formes-dopérandes)). L'élément `i` d'une table désignée par une étiquette demande donc trois instructions, la macro `LOOKUP` de Snake :

```asm
%macro LOOKUP 3
  %ifidn %1, %3
    %error "LOOKUP: the destination and the index must be different registers"
  %endif
    mov   %1, %2                    ; adresse de la table
    iadd  %1, %3                    ; ... de son index-ième mot
    mov   %1, [%1]                  ; ... et son contenu
%endmacro
```

### Enregistrements et tables de pointeurs

[`tables.asm`](examples/ch14-data/tables.asm) est une liste de boutique. Chaque enregistrement fait quatre mots : un **pointeur** vers le nom (une chaîne ailleurs en ROM), le prix (un entier), un facteur de remise (un flottant) et une catégorie (un entier qui sert d'indice dans une *table de pointeurs vers des chaînes*) :

```asm
_items:                             ; pointeur de nom, prix, facteur, catégorie
    pointer  _name_sword
    integer  120
    float    0.75
    integer  0
    pointer  _name_shield
    integer  200
    float    0.5
    integer  0
    pointer  _name_potion
    integer  60
    float    1.0
    integer  1
    pointer  _name_scroll
    integer  400
    float    0.25
    integer  2

_kind_names:                        ; une table de pointeurs : indexée par la catégorie
    pointer  _kind_weapon, _kind_potion, _kind_magic

_powers:
    integer  1, 2, 4, 8, 16, 32, 64, 128
```

Un pointeur permet aux enregistrements d'avoir la même taille quel que soit leur texte. Le programme boucle sur les enregistrements avec un pas, en lisant chaque champ à un décalage fixe depuis l'adresse de l'enregistrement :

```asm
    mov   R3, _items                ; R3 = adresse de l'enregistrement courant
    mov   R4, ITEM_COUNT            ; R4 = enregistrements restants
    mov   R5, 60                    ; R5 = y de la ligne courante
_row:
    mov   R0, 40
    mov   R1, R5
    mov   R2, [R3 + ITEM_NAME]      ; un pointeur : l'adresse des caractères du nom
    call  _print_string

    mov   R0, 240
    mov   R1, R5
    mov   R2, [R3 + ITEM_PRICE]
    call  _print_int

    mov   R0, 340
    mov   R1, R5
    mov   R2, [R3 + ITEM_PRICE]
    cif   R2                        ; le facteur est un flottant : convertir, multiplier, reconvertir
    mov   R6, [R3 + ITEM_FACTOR]
    fmul  R2, R6
    cfi   R2
    call  _print_int

    mov   R6, [R3 + ITEM_KIND]      ; une table de pointeurs, indexée par le numéro de catégorie
    mov   R2, _kind_names
    iadd  R2, R6                    ; adresse du pointeur ...
    mov   R2, [R2]                  ; ... et le pointeur lui-même
    mov   R0, 440
    mov   R1, R5
    call  _print_string

    iadd  R3, ITEM_SIZE             ; enregistrement suivant : un pas plus loin
    iadd  R5, 30
    isub  R4, 1
    jt    R4, _row
```

Trois choses arrivent ici au prix. Il est affiché tel quel (un entier). Il est multiplié par la remise, ce qui demande les instructions flottantes : `cif` convertit l'entier en flottant, `fmul` multiplie, `cfi` reconvertit ([4. L'essentiel de l'assembleur](04-assembly-essentials.fr.md#entiers-et-flottants)). Et le mot de *catégorie* n'est pas affiché mais utilisé comme indice dans `_kind_names`, dont les mots sont des pointeurs : lire `[R2]` donne un pointeur, et un pointeur est exactement ce que `_print_string` attend dans `R2`. (Les facteurs 0.75, 0.5 et 0.25 ont été choisis parce qu'ils sont exacts en binaire ; avec 0.8, le produit pourrait donner 199.99999 et `cfi` pourrait le tronquer.)

### Une table de régions

La planche de sprites de [Snake](12-tutorial-snake.fr.md#étape-1--une-planche-de-sprites-et-ses-régions) est une rangée régulière, une formule définit donc ses régions. Quand les images ont des tailles différentes, il n'y a pas de formule, et les rectangles sont des *données* : [`regions.asm`](examples/ch14-data/regions.asm) a une table avec une rangée de sept mots par région, et une boucle qui copie chaque rangée dans les ports du GPU ([8. Graphismes](08-graphics.fr.md#définir-de-nombreuses-régions)) :

```asm
_define_regions:
    push  R1
    push  R2
    SELECT_TEXTURE TEX_ICONS
    mov   R1, _regions              ; R1 = la rangée en cours de lecture
    mov   R2, ICON_COUNT            ; R2 = rangées restantes
_define_row:
    mov   R0, [R1]
    out   GPU_SelectedRegion, R0
    mov   R0, [R1 + 1]
    out   GPU_RegionMinX, R0
    mov   R0, [R1 + 2]
    out   GPU_RegionMinY, R0
    mov   R0, [R1 + 3]
    out   GPU_RegionMaxX, R0
    mov   R0, [R1 + 4]
    out   GPU_RegionMaxY, R0
    mov   R0, [R1 + 5]
    out   GPU_RegionHotspotX, R0
    mov   R0, [R1 + 6]
    out   GPU_RegionHotspotY, R0
    iadd  R1, REGION_SIZE           ; rangée suivante
    isub  R2, 1
    jt    R2, _define_row
    pop   R2
    pop   R1
    ret

; ---------------------------------------------------------------------------
; La table des régions : id, min x, min y, max x, max y, ancrage x, ancrage y
; ---------------------------------------------------------------------------
_regions:
    integer  0,   0,  0,  15, 15,   8,  8      ; pièce  16 x 16, ancrage au milieu
    integer  1,  20,  0,  43, 19,  32, 10      ; cœur   24 x 20, ancrage au milieu
    integer  2,  50,  0,  81, 11,  66,  6      ; clé    32 x 12, ancrage au milieu
    integer  3,   0, 24,  39, 63,  20, 44      ; étoile 40 x 40, ancrage au milieu
```

La même routine définit deux régions ou deux cents ; pour ajouter une icône, vous ajoutez une rangée et incrémentez `ICON_COUNT`. Ce motif, une table pour le *quoi* et une petite boucle pour le *comment*, est le cœur du code piloté par les données, et la raison pour laquelle le scroller du [chapitre 13](13-tutorial-scroller.fr.md) garde ses ennemis et ses niveaux dans des tables.

## Des fichiers binaires avec datafile

Écrire une grosse table à la main est fastidieux et source d'erreurs. `datafile "path"` inclut un **fichier binaire** sous forme de mots, à l'étiquette placée devant, ce qui veut dire qu'un script (ou n'importe quel outil) peut produire les données et que l'assembleur les intègre. Les règles ([README](https://github.com/wedge1020/v32as/blob/main/README.md#the-language)) :

* Le fichier est lu comme des **mots de 32 bits petit-boutistes**, quel que soit l'ordre des octets de la machine hôte. Sa taille doit être un **multiple de 4 octets**.
* Où il est cherché : un chemin absolu ; le répertoire du fichier qui contient la directive ; chaque répertoire `-I` ; le répertoire courant. `--standard` (le comportement de l'assembleur officiel) ne connaît que le répertoire du fichier et le répertoire courant.
* Les fichiers lus sont listés par `-MD` comme dépendances, si bien qu'un Makefile recompile quand les données changent.

L'exemple lit `assets/scores.bin`, qu'écrit [`make_assets.py`](examples/ch14-data/make_assets.py) : d'abord le nombre d'enregistrements, puis, par enregistrement, un entier (un score) et un flottant (un facteur de vitesse) :

```python
SCORES = [(12000, 0.50), (9500, 0.75), (7200, 1.00), (4100, 1.25), (800, 2.00)]

def write_scores():
    data = struct.pack("<i", len(SCORES))
    for score, speed in SCORES:
        data += struct.pack("<i", score) + struct.pack("<f", speed)
    write("scores.bin", data)
```

`"<i"` et `"<f"` sont l'entier et le flottant 32 bits petit-boutistes de Python : les mêmes dispositions que celles de la Vircon32. `od` montre le fichier sous la forme des mots que verra le programme :

```sh
$ od -A d -t d4 assets/scores.bin
0000000           5       12000  1056964608        9500
0000016  1061158912        7200  1065353216        4100
0000032  1067450368         800  1073741824
0000044
$ od -A d -t x4 assets/scores.bin | head -3
0000000 00000005 00002ee0 3f000000 0000251c
0000016 3f400000 00001c20 3f800000 00001004
0000032 3fa00000 00000320 40000000
```

44 octets, 11 mots. Les entiers se relisent tels quels ; les flottants sont des motifs binaires (`0x3F000000` vaut 0.5, `0x3F800000` vaut 1.0), exactement ce qu'aurait écrit une directive `float`. Le listing de l'assembleur lui-même concorde :

```sh
$ v32as -T -n datafile.asm | grep -A3 'data:        0x00000005'
data:        0x00000005
data:        0x00002EE0
data:        0x3F000000
data:        0x0000251C
```

et [`datafile.asm`](examples/ch14-data/datafile.asm) place le fichier à une étiquette et le lit :

```asm
_scores:
    datafile "assets/scores.bin"
_scores_end:
```

```asm
    mov   R3, _scores
    mov   R4, [R3]                  ; mot 0 du fichier : combien d'enregistrements suivent
    iadd  R3, 1                     ; R3 = le premier enregistrement
    mov   R5, 70                    ; R5 = y de la ligne
    mov   R6, 1                     ; R6 = rang
_record:
    mov   R0, 40
    mov   R1, R5
    mov   R2, R6
    call  _print_int
    mov   R0, 100
    mov   R1, R5
    mov   R2, [R3]                  ; le score : un entier
    call  _print_int
    mov   R2, [R3 + 1]              ; la vitesse : un mot lu cette fois comme un flottant
    mov   R7, 100.0
    fmul  R2, R7
    cfi   R2                        ; un pourcentage
    mov   R0, 220
    mov   R1, R5
    call  _print_int
    PRINT_AT 255, R5, _str_percent  ; (la macro met R5 dans R1)
    iadd  R3, RECORD_SIZE
    iadd  R5, 30
    iadd  R6, 1
    isub  R4, 1
    jt    R4, _record
```

Il lit le premier mot comme le nombre d'enregistrements, le saute, puis parcourt les enregistrements avec un pas de 2. Le même mot est un entier pour le score et un flottant pour la vitesse : `fmul` et `cfi` transforment 0.75 en 75 (pour cent).

**Quelle est la longueur du fichier ?** L'assembleur ne peut pas vous la donner dans une expression. Les adresses ne sont connues qu'après l'assemblage, ceci est donc une erreur :

```sh
$ v32as d3.asm -o o.vbin        # _start: integer 1, 2, 3  _end: integer %eval(_end - _start)
d3.asm:4: error: %eval: label '_end' has no value yet (addresses are only known after assembly)
```

Deux façons de contourner le problème : mettre le nombre dans les données (un mot d'en-tête, comme le fait `scores.bin`, ou un nombre défini par `%define` à côté du fichier, comme le fait la carte de tuiles plus bas), ou calculer la longueur **à l'exécution**, car là une étiquette n'est qu'un nombre. `datafile.asm` affiche `_scores_end - _scores` de cette manière, avec `isub`, et obtient 11.

Les deux erreurs que vous rencontrerez :

```sh
$ v32as d1.asm -o o.vbin        # un fichier de 9 octets
d1.asm:2:14: error: data file "bad.bin" size must be a multiple of 4 bytes
$ v32as d2.asm -o o.vbin        # un fichier qui n'existe pas
d2.asm:2:14: error: cannot open data file "assets/none.bin" (looked in .)
```

et la liste des dépendances :

```sh
$ v32as -MD -MF datafile.d -o datafile.vbin datafile.asm
$ cat datafile.d
datafile.vbin: \
  datafile.asm \
  ../lib/hw.inc \
  ../lib/text.asm \
  assets/scores.bin
```

> [!TIP]
> Écrivez les données binaires depuis un script avec un format petit-boutiste explicite (`struct.pack("<...")`, jamais `array` natif ni `tobytes()`) pour que le fichier soit le même sur toutes les machines, et gardez le script à côté du fichier : la carte de tuiles de la section suivante se régénère en modifiant une liste de chaînes, pas en retouchant des octets à la main.

## Des tables générées

Une table de consultation remplace un calcul par une lecture : un sinus pour une vague ou un angle, un carré, une courbe d'accélération. D'où viennent les nombres ? Vous pourriez lancer Python et coller le résultat. Mais l'assembleur a un préprocesseur doté d'une **arithmétique flottante** (dans `%assign` et `%eval`) et de **`%rep`** pour répéter des lignes, et à eux deux ils écrivent les tables pour vous, si bien que le *source* contient la formule et la cartouche les nombres ([6. Le préprocesseur](06-preprocessor-and-macros.fr.md#répétition)). Il n'y a pas de `sin()` dans le préprocesseur, mais il existe bien des façons d'en obtenir un. [`sine.asm`](examples/ch14-data/sine.asm) construit trois tables.

**Une table de sinus.** L'approximation rationnelle du sinus de Bhaskara sur [0, pi] est `sin(x) = 16 x (pi - x) / (5 pi^2 - 4 x (pi - x))`, et la seconde moitié du tour est la même courbe, de signe opposé. Son erreur est inférieure à 0,0017, bien en dessous de l'arrondi à un nombre entier que fait la table :

```asm
%assign i 0
_sine:
%rep SINE_N
  %assign x  i * (2.0 * PI / SINE_N)
  %if x < PI
    %assign s  16 * x * (PI - x) / (5 * PI * PI - 4 * x * (PI - x))
  %else
    %assign y  x - PI
    %assign s  -16 * y * (PI - y) / (5 * PI * PI - 4 * y * (PI - y))
  %endif
    integer  %eval(round(s * 100))
  %assign i i + 1
%endrep
```

Comment le lire, ligne par ligne :

* `%assign i 0` crée un compteur dans le préprocesseur. `%rep SINE_N ... %endrep` répète 64 fois les lignes qui se trouvent entre eux.
* `%assign x i * (2.0 * PI / SINE_N)` calcule l'angle de l'entrée `i` *tout de suite*, en arithmétique flottante (un seul opérande flottant rend toute l'opération flottante) ; `%if x < PI` choisit la moitié du tour.
* `integer %eval(round(s * 100))` évalue l'expression et la remplace par le nombre : `round()` arrondit à l'entier le plus proche (les demis s'éloignant de zéro) et donne un entier, ce dont la directive `integer` a besoin. `floor()` et `ceil()` fonctionnent de la même façon ; `float(round(x))` donnerait la forme flottante.
* `%assign i i + 1` fait avancer le compteur.

`-E -P` montre ce que l'assembleur voit réellement :

```sh
$ v32as -E -P sine.asm | sed -n '/^_sine:/,+6p'
_sine:
    integer  0
    integer  10
    integer  20
    integer  29
    integer  38
    integer  47
```

Les 64 valeurs sont égales à `round(100 * sin(2 * pi * i / 64))` calculé par le `math.sin` de Python (plus grand écart avec le vrai sinus : 0,49, ce qui n'est que l'arrondi). Les valeurs vont de -100 à 100, la table n'a donc besoin que d'un `iadd R1, 170` pour devenir une hauteur à l'écran ; une table en *virgule fixe* (ici le facteur est 100 ; les puissances de deux comme 256 sont plus rapides à remettre à l'échelle) est la manière habituelle d'obtenir des fractions sans flottants.

**Les carrés** à partir d'une somme courante, sans aucune multiplication : `(n + 1)^2 = n^2 + 2n + 1` :

```asm
; Les carrés, à partir de l'identité (n + 1)^2 = n^2 + 2n + 1 : une somme courante.
%assign sq 0
%assign n  0
_squares:
%rep SQUARE_COUNT
    integer  sq
  %assign sq sq + 2 * n + 1
  %assign n  n + 1
%endrep
```

**Une table de flottants**, la courbe d'accélération `t * t * (3 - 2 t)` échantillonnée en 17 points. Une table de flottants est réécrite sous la forme la plus courte qui se relit comme le même flottant :

```asm
; smoothstep(t) = t * t * (3 - 2t) pour t = 0, 1/16, ... 1 : lent, rapide, lent
%assign i 0
_ease:
%rep EASE_STEPS + 1
  %assign t  i / float(EASE_STEPS)
    float    %eval(t * t * (3 - 2 * t))
  %assign i i + 1
%endrep
```

```sh
$ v32as -E -P sine.asm | sed -n '/^_ease:/,+4p'
_ease:
    float    0.0
    float    0.011230469
    float    0.04296875
    float    0.092285156
```

**Les utiliser.** La table des sinus a 64 entrées, une puissance de deux, donc une phase qui croît sans limite revient au début avec `and R7, 63`, sans division : les six bits de poids faible sont la position dans la table. Un quart de tour plus loin (16 entrées), la même table donne le cosinus. La table d'accélération se lit avec `LOOKUP`, est mise à l'échelle par une constante flottante et reconvertie en pixels :

```asm
_wave:
    mov   R7, R5
    imul  R7, 3                     ; la phase avance de 3 entrées de table par colonne ...
    iadd  R7, R6                    ; ... et de 1 par trame
    and   R7, SINE_MASK             ; index & 63 fait boucler la table, sans division
    LOOKUP R1, _sine, R7            ; R1 = -100 .. 100
    iadd  R1, 170                   ; la ligne médiane de la vague
    mov   R0, R5
    imul  R0, 8
    mov   R2, 8
    mov   R3, 8
    mov   R4, COLOR_CYAN
    call  _fill_rect
    iadd  R7, 16                    ; un quart de tour plus loin : le cosinus
    and   R7, SINE_MASK
    LOOKUP R1, _sine, R7
    iadd  R1, 170
    mov   R0, R5
    imul  R0, 8
    mov   R2, 4
    mov   R3, 4
    mov   R4, COLOR_YELLOW
    call  _fill_rect
```

```asm
    ; une boîte qui traverse le haut de l'écran avec accélération : la table de flottants met une distance à l'échelle
    mov   R0, R6
    idiv  R0, 3                     ; une horloge plus lente
    imod  R0, 32                    ; 0 .. 31
    mov   R1, R0
    ilt   R1, 17
    jt    R1, _going
    mov   R1, 32
    isub  R1, R0                    ; 17 .. 31 -> 15 .. 1 : le retour
    mov   R0, R1
_going:                             ; R0 = 0 .. 16 .. 1
    LOOKUP R1, _ease, R0            ; R1 = un flottant, 0.0 .. 1.0
    fmul  R1, 560.0                 ; la distance, en flottant
    cfi   R1                        ; en nombre entier de pixels
    iadd  R1, 40
    mov   R0, R1
    mov   R1, 30
    mov   R2, 20
    mov   R3, 20
    mov   R4, COLOR_WHITE
    call  _fill_rect
```

![Les tables générées à l'œuvre : une sinusoïde en cyan, son cosinus en jaune, des barres aussi hautes que les carrés, et la boîte blanche avec accélération en haut](images/ch14-sine.png)

> [!NOTE]
> Les boucles du préprocesseur coûtent du temps d'assemblage, pas d'exécution, et un programme s'exécute depuis une ROM qui fait au plus 128 millions de mots ; une table de 4 096 entrées n'est rien. Les seules limites sont celles du préprocesseur : 1 000 000 de répétitions par `%rep`, et environ 4 millions de lignes rejouées au total.

## Cartes de tuiles

Une **carte de tuiles** (*tilemap*) est une grille de nombres, chacun désignant une image, qui dessine un niveau à partir de quelques tuiles répétées : au lieu de l'image de 1 280 x 768 pixels du niveau, une table de 40 x 24 mots et une planche de six petites tuiles. C'est ainsi que presque tous les jeux 2D stockent leur monde. Une carte de tuiles n'a pas de signification prédéfinie sur Vircon32 ; ce chapitre en définit une, et le scroller du [chapitre 13](13-tutorial-scroller.fr.md) la respecte. Une carte dessinée dans un éditeur de cartes peut aussi entrer directement, avec [`%tilemap`](#une-carte-faite-avec-tiled).

### Le format de carte de tuiles

> [!IMPORTANT]
> C'est le format utilisé par les exemples (et par le scroller). Il est aussi décrit dans [`examples/ch14-data/README.md`](examples/ch14-data/README.fr.md).

* Une carte de tuiles est un **fichier binaire** inclus avec `datafile` : des **mots de 32 bits petit-boutistes**, sans en-tête ni remplissage. Sa taille en octets est `4 * width * height`.
* Les mots sont **rangée par rangée** : la rangée 0 (celle du haut) de gauche à droite, puis la rangée 1, et ainsi de suite. Le mot de la colonne `x` de la rangée `y` est le mot numéro `y * width + x`.
* Un mot par tuile : **0 veut dire vide** (rien n'est dessiné) et **n > 0 veut dire « dessiner la région n »** de la texture des tuiles. Les numéros de tuile *sont* des numéros de région, donc la région 0 n'est jamais dessinée ; laissez inutilisée la case 0 de la planche de tuiles.
* Le fichier ne contient pas sa taille. `%define MAP_W` et `%define MAP_H` se placent à côté de la ligne `datafile` et doivent correspondre au script qui a écrit le fichier.
* Dans le programme, la carte est une donnée ordinaire en ROM : une étiquette, puis la ligne `datafile`. La tuile de la colonne `x`, rangée `y`, est à l'adresse `_map + y * MAP_W + x`.

```asm
%define MAP_W       40              ; la taille du fichier de carte de tuiles ci-dessous :
%define MAP_H       24              ; gardez-les synchronisées avec make_assets.py
...
_map:
    datafile "assets/map.bin"       ; MAP_W * MAP_H mots
```

[`make_assets.py`](examples/ch14-data/make_assets.py) écrit le fichier à partir d'une liste de chaînes et d'une légende, pour que vous conceviez le niveau sous forme de texte :

```python
LEGEND = {".": 0, "#": 1, "T": 2, ",": 3, "*": 4, "~": 5}   # caractère -> numéro de tuile

MAP = [
    "TTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTT",
    "T......................................T",
    "T...................*..............**..T",
    "T.,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,T",
    ...
]

def write_map():
    height, width = len(MAP), len(MAP[0])
    assert all(len(row) == width for row in MAP), "every row must have the same length"
    words = [LEGEND[ch] for row in MAP for ch in row]
    write("map.bin", struct.pack("<%di" % len(words), *words))
```

Il affiche `map.bin: 40 x 24 tiles = 960 words  (%define MAP_W 40, %define MAP_H 24)` : les deux lignes à coller dans le source. La planche de tuiles, `assets/tiles.png`, compte sept cases de 32 x 32 sur une rangée : la case 0 est vide exprès, les cases 1 à 5 sont le terrain (mur, arbre, chemin, fleur, eau) et la case 6 est le joueur, qui ne fait partie d'aucune carte. La région `n` est la case `n`, définie par une boucle comme celle de Snake.

Les règles du jeu concernant les tuiles forment une autre table, indexée par le numéro de tuile : celles qui bloquent le joueur.

```asm
_solid_table:
    integer  0, 1, 1, 0, 0, 1, 0
```

> [!TIP]
> Les *propriétés* des tuiles (solide, dangereuse, glissante) sont des tables indexées par le numéro de tuile, ou des plages de numéros (toutes les tuiles de 10 à 19 sont des échelles). Ne semez pas des comparaisons `ieq R0, 4` dans tout le code : une table, c'est un seul endroit où regarder et un seul endroit à modifier.

### Consulter une tuile

La tuile de la colonne `R0`, rangée `R1`, c'est une multiplication, une addition et une lecture, après avoir vérifié que la position est sur la carte. La carte est lue à travers le pointeur `V_MAP` (une variable en RAM contenant l'adresse du premier mot), ce qui deviendra important deux sections plus loin :

```asm
; ---------------------------------------------------------------------------
; _tile_at : la tuile en (colonne R0, rangée R1) ; -1 hors de la carte
; entrées : R0 = colonne, R1 = rangée   sorties : R0 = tuile   écrase : rien d'autre
; ---------------------------------------------------------------------------
_tile_at:
    push  R1
    push  R2
    mov   R2, R0
    ilt   R2, 0
    jt    R2, .outside              ; au-delà du bord gauche
    mov   R2, R0
    ige   R2, MAP_W
    jt    R2, .outside              ; au-delà du bord droit
    mov   R2, R1
    ilt   R2, 0
    jt    R2, .outside              ; au-dessus de la carte
    mov   R2, R1
    ige   R2, MAP_H
    jt    R2, .outside              ; au-dessous de la carte
    imul  R1, MAP_W                 ; indice = rangée * MAP_W + colonne
    iadd  R0, R1
    mov   R2, [V_MAP]
    iadd  R2, R0                    ; adresse de ce mot, en ROM ou en RAM
    mov   R0, [R2]
    jmp   .done
.outside:
    mov   R0, -1
.done:
    pop   R2
    pop   R1
    ret
```

Demander une position hors de la carte renvoie -1 au lieu de lire ce qui se trouve par hasard avant ou après la table.

### Dessiner une carte avec une caméra

La carte fait 1 280 x 768 pixels et l'écran 640 x 360, le jeu en montre donc une fenêtre. La **caméra** est la position dans le monde du coin supérieur gauche de l'écran. Toute la logique du jeu reste en coordonnées du *monde* (le joueur en `(px, py)`, en pixels depuis le coin de la carte) ; seul le dessin soustrait la caméra.

```mermaid
flowchart LR
    C["x de la caméra en pixels"] --> F["première colonne = x / 32"]
    C --> R["décalage = x mod 32  (0 à 31)"]
    F --> D["dessiner les colonnes première .. première + 20"]
    R --> D
    D --> S["colonne c au x écran = c * 32 - décalage"]
```

La caméra suit le joueur, de sorte que le milieu du joueur soit au milieu de l'écran, *bornée* pour ne jamais montrer l'extérieur de la carte :

```asm
; ---------------------------------------------------------------------------
; _update_camera : centrer sur le joueur, puis garder l'écran dans la carte
; entrées : aucune   sorties : aucune   écrase : R0
; ---------------------------------------------------------------------------
_update_camera:
    mov   R0, [V_PX]
    iadd  R0, %eval(TILE / 2)       ; le milieu du sprite
    isub  R0, %eval(SCREEN_W / 2)   ; ... va au milieu de l'écran
    imax  R0, 0                     ; borner : 0 <= x <= CAM_MAX_X
    imin  R0, CAM_MAX_X
    mov   [V_CAM_X], R0
    mov   R0, [V_PY]
    iadd  R0, %eval(TILE / 2)
    isub  R0, %eval(SCREEN_H / 2)
    imax  R0, 0
    imin  R0, CAM_MAX_Y
    mov   [V_CAM_Y], R0
    ret
```

`CAM_MAX_X` et `CAM_MAX_Y` sont définis par `%assign` dans `maplib.inc` à partir de la taille de la carte (`MAP_W * TILE - SCREEN_W` : 640, et 408 pour la hauteur).

**Élimination des tuiles invisibles.** Dessiner les 960 tuiles à chaque trame gaspillerait la plupart des dessins : seules environ 20 x 11 sont à l'écran. La routine découpe la position de la caméra en un nombre entier de tuiles (la *première colonne et la première rangée visibles*) et un reste (combien de pixels de cette première colonne sont coupés par le bord de l'écran), et ne dessine que les tuiles visibles : 21 colonnes (20 entières plus celle qui est en partie visible) et 12 rangées. Cette coupure est la raison pour laquelle la boucle parcourt une colonne et une rangée de plus que ne le donne une division de la taille de l'écran. Elle s'arrête plus tôt aux bords droit et inférieur de la carte, et saute la tuile 0 :

```asm
; ---------------------------------------------------------------------------
; _draw_map : dessine les tuiles qui sont à l'écran, et seulement celles-là. La position de la
; caméra se découpe en un nombre entier de tuiles (la première colonne et la première rangée
; visibles) et un reste (de combien cette colonne et cette rangée sont coupées par le bord de l'écran).
; entrées : aucune   sorties : aucune   écrase : rien
; ---------------------------------------------------------------------------
_draw_map:
    push  R0
    push  R1
    push  R2
    push  R3
    push  R4
    push  R5
    push  R6
    push  R7
    push  R8
    push  R9
    push  R10
    SELECT_TEXTURE TEX_TILES
    mov   R3, [V_CAM_X]
    mov   R5, R3
    imod  R5, TILE                  ; R5 = pixels de la première colonne hors de l'écran
    idiv  R3, TILE                  ; R3 = première colonne visible
    mov   R4, [V_CAM_Y]
    mov   R6, R4
    imod  R6, TILE                  ; R6 = pixels de la première rangée hors de l'écran
    idiv  R4, TILE                  ; R4 = première rangée visible
    mov   R10, MAP_W
    isub  R10, R3                   ; colonnes restantes dans la carte ...
    imin  R10, VIEW_COLS            ; ... ou autant qu'il en tient à l'écran
    mov   R2, 0                     ; R2 = rangée à l'écran, 0 ..
_map_row:
    mov   R7, R4
    iadd  R7, R2                    ; R7 = rangée dans la carte
    mov   R0, R7
    ige   R0, MAP_H
    jt    R0, _map_done             ; la carte se termine avant l'écran
    imul  R7, MAP_W
    iadd  R7, R3                    ; indice de la première tuile visible de la rangée
    mov   R0, [V_MAP]
    iadd  R7, R0                    ; R7 = son adresse
    mov   R9, R2
    imul  R9, TILE
    isub  R9, R6                    ; R9 = y écran de cette rangée
    mov   R8, 0
    isub  R8, R5                    ; R8 = x écran de la première tuile (<= 0)
    mov   R1, R10                   ; R1 = tuiles restantes dans cette rangée
_map_tile:
    mov   R0, [R7]
    jf    R0, _map_empty            ; 0 : rien à dessiner
    out   GPU_SelectedRegion, R0    ; le numéro de tuile est le numéro de région
    DRAW  R8, R9
_map_empty:
    iadd  R7, 1                     ; tuile suivante de la rangée ...
    iadd  R8, TILE                  ; ... une tuile plus à droite
    isub  R1, 1
    jt    R1, _map_tile
    iadd  R2, 1
    mov   R0, R2
    ilt   R0, VIEW_ROWS
    jt    R0, _map_row
_map_done:
    pop   R10
    pop   R9
    pop   R8
    pop   R7
    pop   R6
    pop   R5
    pop   R4
    pop   R3
    pop   R2
    pop   R1
    pop   R0
    ret
```

Le pointeur `R7` avance le long d'une rangée de la carte ; il n'y a aucune multiplication dans la boucle interne, et `R8` se décale de 32 pixels vers la droite à chaque tuile. La même routine fonctionne pour n'importe quelle taille de carte, parce que `MAP_W` et `MAP_H` sont définis par `%define`.

[`tilemap.asm`](examples/ch14-data/tilemap.asm) l'utilise, avec la carte laissée en ROM, et affiche `TIM_CycleCounter` comme coût de la trame : **environ 2 800 cycles sur les 250 000** qu'offre une trame (2 728 à la première trame et 2 832 sur la capture ci-dessous), pour une boucle portant sur 252 tuiles. Le budget de pixels est plus limitant que les cycles : 252 tuiles de 32 x 32 pixels font environ 258 000 des 2 073 600 pixels qu'autorise une trame ([8. Graphismes](08-graphics.fr.md#le-budget-de-pixels)).

```asm
_main:
    call  _define_tile_regions
    mov   R0, _map                  ; la carte est lue depuis la ROM
    mov   [V_MAP], R0
    mov   R0, START_X
    mov   [V_PX], R0
    mov   R0, START_Y
    mov   [V_PY], R0
_frame:
    call  _walk
    call  _update_camera
    CLEAR GRASS_COLOR
    call  _draw_map
    call  _draw_player
    in    R0, TIM_CycleCounter      ; quelle part de la trame est consommée ?
    mov   [V_CYCLES], R0
    PRINT_AT 8, 4, _str_cycles
    mov   R2, [V_CYCLES]
    call  _print_int                ; R0 = x après le texte
    wait
    jmp   _frame

; ---------------------------------------------------------------------------
```

![Promenade dans la carte de tuiles : arbres, murs, un étang, un chemin et des fleurs ; le joueur au milieu, le nombre de cycles en haut](images/ch14-tilemap.png)

### Collisions avec les tuiles

La collision avec une carte de tuiles est une consultation, pas une recherche : convertir les coins du joueur en coordonnées de tuiles et interroger la table des tuiles solides pour chacun. Le joueur est un sprite de 32 x 32 avec une boîte de collision plus petite, de 24 x 24, à l'intérieur (pixels 4 à 27), si bien que le joueur peut passer entre deux arbres séparés d'une tuile. Une boîte aussi petite touche au plus quatre tuiles, et tester ses quatre coins détecte tout chevauchement :

```asm
; ---------------------------------------------------------------------------
; _is_solid : le joueur ne peut-il pas entrer dans la tuile en (colonne R0, rangée R1) ? L'extérieur
; de la carte compte comme solide.
; entrées : R0 = colonne, R1 = rangée   sorties : R0 = 1 (solide) ou 0   écrase : rien d'autre
; ---------------------------------------------------------------------------
_is_solid:
    push  R1
    call  _tile_at
    mov   R1, R0
    ilt   R1, 0
    jt    R1, .solid                ; -1 : hors de la carte
    mov   R1, _solid_table
    iadd  R1, R0
    mov   R0, [R1]                  ; la table le dit, un mot par numéro de tuile
    jmp   .done
.solid:
    mov   R0, 1
.done:
    pop   R1
    ret

; ---------------------------------------------------------------------------
; _box_blocked : la boîte de collision de 24 x 24 du joueur chevaucherait-elle une tuile solide si
; le coin supérieur gauche du sprite était au pixel (R0, R1) ? Teste les quatre coins de la boîte.
; Pixel -> tuile est une division par TILE. IDIV tronque vers zéro, ce n'est donc juste que
; pour des coordonnées non négatives : la bordure solide de la carte le garantit.
; entrées : R0 = x, R1 = y   sorties : R0 = 1 (bloqué) ou 0   écrase : rien d'autre
; ---------------------------------------------------------------------------
%macro CORNER 2                     ; teste le coin en (x + %1, y + %2)
    mov   R2, R4
    iadd  R2, %1
    idiv  R2, TILE                  ; colonne de la tuile
    mov   R3, R5
    iadd  R3, %2
    idiv  R3, TILE                  ; rangée de la tuile
    mov   R0, R2
    mov   R1, R3
    call  _is_solid
    jt    R0, .blocked
%endmacro

_box_blocked:
    push  R1
    push  R2
    push  R3
    push  R4
    push  R5
    mov   R4, R0                    ; R4 = x
    mov   R5, R1                    ; R5 = y
    CORNER BOX_FIRST, BOX_FIRST
    CORNER BOX_LAST,  BOX_FIRST
    CORNER BOX_FIRST, BOX_LAST
    CORNER BOX_LAST,  BOX_LAST
    mov   R0, 0
.blocked:                           ; (R0 vaut déjà 1 quand on saute ici)
    pop   R5
    pop   R4
    pop   R3
    pop   R2
    pop   R1
    ret
```

Passer du pixel à la tuile est une division par 32 (`idiv`, qui tronque **vers zéro** : -1 / 32 vaut 0, pas -1 ; ce n'est donc juste que pour des coordonnées non négatives, ce que garantit la bordure solide d'arbres en ne laissant jamais sortir le joueur). La macro `CORNER` développe les mêmes six lignes quatre fois ; chaque expansion saute à l'étiquette `.blocked` de la routine avec `R0 = 1` en cas de contact.

Le déplacement suit alors deux règles qui le rendent robuste : **bouger un axe à la fois**, et **n'effectuer un déplacement que si la nouvelle position est libre**. Bouger en x, tester, puis bouger en y, tester, permet au joueur de glisser le long des murs au lieu de s'y coller, et à 2 pixels par trame, un mur fin ne peut jamais être sauté :

```asm
; ---------------------------------------------------------------------------
; _walk : déplace le joueur avec la croix. X et Y sont déplacés l'un après l'autre, et
; chaque déplacement n'est effectué que si la nouvelle position est libre : le joueur glisse le long des murs.
; entrées : aucune   sorties : aucune   écrase : R0, R1, R4-R7
; ---------------------------------------------------------------------------
_walk:
    SELECT_PAD 0
    in    R4, INP_GamepadLeft
    igt   R4, 0                     ; 1 tant qu'il est maintenu
    in    R5, INP_GamepadRight
    igt   R5, 0
    isub  R5, R4                    ; -1, 0 ou +1
    imul  R5, PLAYER_SPEED
    mov   R6, [V_PX]
    iadd  R6, R5                    ; R6 = où serait x
    mov   R0, R6
    mov   R1, [V_PY]
    call  _box_blocked
    jt    R0, .vertical
    mov   [V_PX], R6
.vertical:
    in    R4, INP_GamepadUp
    igt   R4, 0
    in    R5, INP_GamepadDown
    igt   R5, 0
    isub  R5, R4
    imul  R5, PLAYER_SPEED
    mov   R7, [V_PY]
    iadd  R7, R5                    ; R7 = où serait y
    mov   R0, [V_PX]
    mov   R1, R7
    call  _box_blocked
    jt    R0, .done
    mov   [V_PY], R7
.done:
    ret
```

Gauche et droite sont `INP_GamepadLeft` et `INP_GamepadRight` lus comme maintenus (`igt R, 0`), puis soustraits : `right - left` vaut -1, 0 ou +1 sans branchement, et aussi 0 si les deux sont maintenus.

### Une carte faite avec Tiled

Un niveau peut aussi être dessiné dans un éditeur de cartes et entrer tel quel dans le programme : dans [Tiled](https://www.mapeditor.org), ou dans l'éditeur de cartes de tuiles du [v32emu IDE](../v32emu-ide.fr.md). La directive `%tilemap _NAME "level.tmx" "Layer"` lit un calque du fichier `.tmx` au moment de l'assemblage, sans étape de conversion (elle demande v32as `20261224-dev` ou plus récent). Là où se trouve la ligne, elle place l'étiquette `_NAME` puis les tuiles, un mot `integer` chacune, ligne par ligne depuis le haut, si bien que `_NAME + y * largeur + x` est la tuile de la colonne `x`, ligne `y`, comme dans le [format ci-dessus](#le-format-de-carte-de-tuiles). Sans nom de calque, elle prend le premier calque de tuiles. Elle définit aussi quatre constantes : `_NAME_WIDTH` et `_NAME_HEIGHT` (la taille de la carte en tuiles), `_NAME_TILE_WIDTH` et `_NAME_TILE_HEIGHT` (la taille d'une tuile en pixels).

[`tiled.asm`](examples/ch14-data/tiled.asm) se promène sur [`assets/level.tmx`](examples/ch14-data/assets/level.tmx), une carte de 24 x 14 tuiles sur le même `tiles.png`, à deux calques : `Ground` (chemins et fleurs) est seulement dessiné, et `Walls` (arbres, murs de pierre, eau) est dessiné par-dessus et bloque le joueur.

```asm
    jmp   _main                     ; the maps are data: jump over them

%tilemap _ground "assets/level.tmx" "Ground"
%tilemap _walls  "assets/level.tmx" "Walls"

%define MAP_W       _walls_WIDTH    ; 24 and 14, from the map: known only from here on
%define MAP_H       _walls_HEIGHT
%include "maplib.inc"

_main:
```

```asm
_frame:
    mov   R0, _walls                ; collision looks the tiles up in this layer
    mov   [V_MAP], R0
    call  _walk
    call  _update_camera
    CLEAR GRASS_COLOR
    mov   R0, _ground               ; draw the lower layer ...
    mov   [V_MAP], R0
    call  _draw_map
    mov   R0, _walls                ; ... and the upper one over it
    mov   [V_MAP], R0
    call  _draw_map
    call  _draw_player
    wait
    jmp   _frame
```

Les routines de `maplib.asm` sont inchangées : `V_MAP` pointe sur le calque à dessiner ou à tester, et comme `_draw_map` saute la tuile 0, les cases vides du calque du dessus laissent voir celui du dessous. La collision, c'est `_walk` avec `V_MAP` sur `_walls`, avec la même `_solid_table`.

![tiled.asm : les deux calques de la carte Tiled, chemins et fleurs dessous, arbres, murs et eau dessus](images/ch14-tiled.png)

Construisez-le comme les autres, ou avec `v32as --pack -o obj/tiled.vbin tiled.asm` ([chapitre 5](05-build-pipeline.fr.md#sans-script----pack)). `-MD` cite le `.tmx` parmi les dépendances : un Makefile, ou le `Makefile` généré, réassemble donc quand la carte change.

**Où placer la ligne.** Les tuiles sont des données : le processeur ne doit pas les exécuter. Les constantes sont des defines, connues seulement à partir de la ligne `%tilemap`. Un programme qui les utilise a donc la directive **au-dessus de ce code**, derrière un `jmp` qui la saute, comme ici. Un programme qui n'utilise que l'étiquette peut la mettre à la fin, avec les autres données.

**Les numéros.** Le numéro d'une tuile est sa place dans le jeu de tuiles, comptée à partir de 0, c'est-à-dire le numéro qu'écrit `tiled2vircon` ; une case vide vaut **aussi 0**. Laissez donc vide la première image du jeu de tuiles, comme l'est la case 0 de `tiles.png` : 0 veut alors dire « rien » dans les deux sens, et la tuile `n` est la région `n`. Les tuiles retournées ou pivotées ne gardent que leur numéro, avec un avertissement. Les données d'un calque peuvent être en CSV, en XML ou en Base64 (non compressé, zlib ou gzip) ; les cartes infinies et la compression Zstandard sont refusées. `%tilemap` est une extension de v32as, une erreur avec `--standard`.

Les erreurs sont signalées à la ligne de la directive, ou à la ligne qui a utilisé une constante trop tôt :

```text
e1.asm:2:1: error: "assets/level.tmx" has no layer "Water"; it has "Ground", "Walls"
e2.asm:2:5: error: undefined label '_walls_WIDTH'
e3.asm:3:1: error: cannot find the map file "assets/none.tmx" (next to e3.asm, in the -I directories or in the current directory)
e4.asm:2:1: error: "inf.tmx": the map is infinite: turn off Infinite in Tiled's map properties
e5.asm:2:1: warning: "flip.tmx": flip marks dropped; 1 tile(s) are flipped or turned
```

**La manière officielle.** Les DevTools officiels convertissent d'abord la carte : `tiled2vircon` écrit un fichier `.vmap` par calque, au nom du calque, dans un dossier existant, et `datafile` intègre chacun :

```sh
$ mkdir -p obj/maps
$ tiled2vircon assets/level.tmx -o obj/maps
Saving layer "obj/maps/Ground.vmap"
Saving layer "obj/maps/Walls.vmap"
```

```asm
_ground:
    datafile "obj/maps/Ground.vmap"
_walls:
    datafile "obj/maps/Walls.vmap"
```

Les mots sont les mêmes : pour cette carte, un programme avec ces deux lignes `datafile` et un autre avec les deux lignes `%tilemap` s'assemblent en binaires identiques. Avec `datafile`, vous écrivez les tailles vous-même (`%define MAP_W 24`), et vous relancez `tiled2vircon` quand la carte change (les scripts générés ne le font pas). [MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON) écrit les mêmes fichiers `.vmap`.

**Un `.vmap` dans `%tilemap`.** `%tilemap` accepte aussi un `.vmap`, avec la largeur de la carte en tuiles après le fichier et, au choix, sa hauteur (demande v32as `20261229-dev` ou plus récent) : `%tilemap _walls "obj/maps/Walls.vmap" 24 14`. Le fichier ne contient que les numéros des tuiles : la largeur est donc obligatoire ; `_walls_WIDTH` et `_walls_HEIGHT` sont définies, mais pas les deux tailles d'une tuile. Donnez aussi la hauteur : elle est vérifiée, alors qu'une largeur fausse qui divise le nombre de tuiles passe inaperçue et déforme la carte. Si vous avez le `.tmx`, le nommer est plus simple. Un `tiled2vircon` publié (jusqu'à la v26.11.05) écrit un `.vmap` défectueux quand le Tile Layer Format de la carte est Base64 : mettez-le en CSV, ou convertissez avec MEDIAtoVIRCON.

## Copier en RAM

Tout ce qui précède lisait la carte depuis la ROM, ce qui est gratuit : cela ne coûte aucune RAM. Mais la ROM ne peut pas changer. Un jeu qui laisse le joueur cueillir une fleur, casser un bloc ou ouvrir une porte a besoin d'une carte modifiable. La réponse consiste à **copier la carte en RAM au début d'un niveau** (et à nouveau pour le recommencer), puis à lire et écrire la copie.

La copie tient en une instruction, `movs` ([asmref](../asmref.fr.md#movs)) : elle copie des mots depuis l'adresse contenue dans `SR` vers l'adresse contenue dans `DR`, au nombre de `CR`, à raison d'un cycle par mot. Ce sont les registres `R12`, `R13` et `R11`, que l'instruction utilise implicitement ; sauvegardez-les donc si vous vous en servez pour autre chose. Ses cousines sont `sets` (remplir `CR` mots en `DR` avec la valeur contenue dans `SR`) et `cmps` (comparer, avec le résultat dans un registre que vous nommez : 0 quand tous les mots sont égaux). Deux avertissements : **elles traitent toujours au moins un mot**, même avec `CR = 0` ; et elles laissent les trois registres modifiés, rechargez-les donc avant l'utilisation suivante.

[`flowers.asm`](examples/ch14-data/flowers.asm) est `tilemap.asm` avec deux différences. Au début, il copie le niveau en RAM et fait pointer `V_MAP` sur la copie ; comme chaque routine lit la carte *à travers le pointeur*, rien ne change dans le code de dessin ni dans celui des collisions :

```asm
; ---------------------------------------------------------------------------
; _reset_level : copie le niveau de la ROM vers la RAM, place le joueur au départ
; entrées : aucune   sorties : aucune   écrase : R0 (CR, SR et DR sont sauvegardés)
; ---------------------------------------------------------------------------
_reset_level:
    push  CR
    push  SR
    push  DR
    mov   SR, _map                  ; MOVS copie CR mots de [SR] vers [DR] ...
    mov   DR, MAP_RAM
    mov   CR, MAP_SIZE              ; ... en une instruction (un cycle par mot)
    movs
    pop   DR
    pop   SR
    pop   CR
    mov   R0, START_X
    mov   [V_PX], R0
    mov   R0, START_Y
    mov   [V_PY], R0
    mov   R0, 0
    mov   [V_FLOWERS], R0
    ret
```

et marcher sur une fleur (tuile 4) écrit 0 dans la copie :

```asm
; ---------------------------------------------------------------------------
; _pick_up : si la tuile sous le milieu du joueur est une fleur, l'enlever
; entrées : aucune   sorties : aucune   écrase : R0-R2
; ---------------------------------------------------------------------------
_pick_up:
    mov   R0, [V_PX]
    iadd  R0, %eval(TILE / 2)
    idiv  R0, TILE                  ; colonne sous le milieu du joueur
    mov   R1, [V_PY]
    iadd  R1, %eval(TILE / 2)
    idiv  R1, TILE                  ; rangée
    imul  R1, MAP_W
    iadd  R1, R0                    ; indice dans la carte
    mov   R2, MAP_RAM
    iadd  R2, R1                    ; adresse dans la copie en RAM : modifiable, contrairement à la ROM
    mov   R0, [R2]
    ine   R0, TILE_FLOWER
    jt    R0, .done
    mov   R0, 0
    mov   [R2], R0                  ; la fleur a disparu
    mov   R0, [V_FLOWERS]
    iadd  R0, 1
    mov   [V_FLOWERS], R0
.done:
    ret
```

START rappelle `_reset_level` : la carte intacte est toujours en ROM, recommencer n'est donc qu'une copie de plus. (C'est la même raison pour laquelle un jeu garde ses valeurs *initiales* dans des tables en ROM et les copie dans les variables : une table en ROM est la seule chose qu'un bogue ne peut jamais modifier.) Le coût de la copie en RAM : 960 mots ici, sur quatre millions.

`movs` en vaut-il la peine ? [`copycost.asm`](examples/ch14-data/copycost.asm) copie les 960 mots deux fois, avec `movs` et avec la boucle évidente (charger, stocker, deux pas de pointeur, un compteur, un branchement), lit `TIM_CycleCounter` autour de chacune, et compare les résultats avec `cmps`. Il affiche :

```text
COPYING 960 WORDS (CYCLES)

MOVS:              964
LOOP:              5764

CMPS (0 = EQUAL):  0
```

La boucle fait six instructions par mot, elle est donc six fois plus lente (5 764 = 6 x 960 + 4) ; `movs` coûte un cycle par mot (964 = 960 + 4 pour le chargement de `SR`, `DR`, `CR` et le `in`). Pour tout ce qui est une simple copie ou un remplissage (effacer un écran de tuiles, réinitialiser un tableau, copier un niveau), `movs` et `sets` sont le bon outil.

## La carte mémoire

La carte mémoire de Vircon32 est un petit stockage amovible, distinct de la cartouche et de la RAM. Elle contient 256k mots (1 Mio), et ce que vous y écrivez survit à l'extinction de la console.

**Le modèle.** Il n'y a ni instruction ni port pour la lire et l'écrire. La carte est de la *mémoire* : si une carte est insérée, ses mots apparaissent aux adresses **`0x30000000` à `0x3003FFFF`** ([asmref](../asmref.fr.md#carte-de-la-mémoire-de-vircon32)), et vous utilisez les mêmes `mov` et `movs` que pour la RAM. Un seul port, `MEM_Connected`, indique si une carte est insérée (1) ou non (0). La console réécrit une carte modifiée à la fin de chaque trame ([asmref](../asmref.fr.md#déroulement-dune-trame)), si bien qu'un enregistrement écrit au cours d'une même trame est stocké en entier ou pas du tout.

**Sans carte.** La page de la carte mémoire *n'existe pas*, et y toucher est une erreur, pas un zéro. Ce programme, sans carte fournie au simulateur, lit le premier mot de la carte sans vérification :

```asm
    mov   R0, [0x30000000]          ; lire le premier mot de la carte, sans vérification
```

```sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=400 bin/nocard.v32
[v32sim] system error 0 at IP=0x20000001
```

L'erreur 0 est `InvalidMemoryRead` ([codes d'erreur CPU](../asmref.fr.md#codes-derreur-du-cpu)) ; sur une console, l'écran d'erreur du BIOS apparaîtrait et arrêterait le jeu. La règle est donc absolue :

> [!IMPORTANT]
> Vérifiez `MEM_Connected` avant **chaque** accès à la carte, et décidez de ce que fait le jeu sans carte (en général : continuer à jouer et ne pas sauvegarder).

**Donner une carte à v32sim.** `-M FILE` (`--memcfile=FILE`) charge un fichier de carte et y réécrit les modifications à la fin de chaque trame ; v32sim ne crée pas un fichier manquant (`-M missing.bin` s'arrête avec « Unable to open »). Un fichier de carte, ce sont les 8 octets `V32-MEMC` suivis des 262 144 mots petit-boutistes de la carte, 1 048 584 octets en tout ([asmref](../asmref.fr.md#fichier-de-carte-mémoire)). [`make_card.py`](examples/ch14-data/make_card.py) en écrit un vierge (tous les mots à zéro), ou, avec `--foreign`, un qui contient les données d'un autre jeu :

```sh
$ python3 make_card.py card.bin
wrote card.bin 1048584 bytes
```

`od` lit le fichier de carte : le mot `n` de la carte se trouve à l'octet `8 + 4 n` du fichier, donc le premier mot de notre enregistrement, le mot 20, est à l'octet 88.

**Un format robuste.** Comme une carte peut être vierge, contenir les données *d'un autre jeu*, contenir les nôtres écrites par une version plus ancienne du jeu, ou être endommagée, une sauvegarde a besoin de plus que les nombres. La convention de la bibliothèque C standard de la console est que les **20 premiers mots sont une signature** qui identifie le propriétaire (tout à zéro signifiant vierge). [`savecard.asm`](examples/ch14-data/savecard.asm) ajoute une version et une somme de contrôle :

| Mots | Contenu | Pourquoi |
|---|---|---|
| 0 à 19 | signature : `V32AS CH14 SAVE`, complétée par des zéros | « celle-ci est à moi » ; tout à zéro = vierge |
| 20 | version du format (1) | pour qu'un format ultérieur puisse être reconnu |
| 21 | nombre de parties | contenu utile |
| 22 | meilleur score | contenu utile |
| 23 | somme de contrôle des mots 20 à 22 | un enregistrement endommagé ou à moitié écrit est détecté |

Le chargement valide dans l'ordre, et ne fait confiance aux nombres qu'ensuite :

```mermaid
flowchart TD
    A["chargement"] --> B{"MEM_Connected ?"}
    B -- non --> N["NO CARD : continuer à jouer, ne jamais sauvegarder"]
    B -- oui --> C{"signature égale à la nôtre ?"}
    C -- oui --> D{"version et somme de contrôle correctes ?"}
    D -- oui --> OK["LOADED : utiliser les nombres"]
    D -- non --> BAD["DAMAGED : repartir de zéro, réécriture permise"]
    C -- non --> E{"tout à zéro ?"}
    E -- oui --> NEW["BLANK : repartir de zéro, formatage permis"]
    E -- non --> F["FOREIGN : regarder, ne jamais écrire"]
```

Les deux comparaisons sont des `cmps` (notre signature en ROM contre la carte, puis un bloc de 20 zéros en ROM contre la carte). La signature est construite comme celle de Snake, avec `%strlen` et `%rep` qui la complètent jusqu'à exactement 20 mots, et le chargeur est une transcription directe du diagramme :

```asm
; ---------------------------------------------------------------------------
; _load_game : découvre ce qu'il y a sur la carte, et charge la sauvegarde si elle est à nous et saine
; entrées : aucune   sorties : aucune (V_STATUS, V_CAN_SAVE, V_PLAYS, V_BEST sont renseignés)
; écrase : R0, R1 (CR, SR et DR sont sauvegardés)
; ---------------------------------------------------------------------------
_load_game:
    mov   R0, 0
    mov   [V_CAN_SAVE], R0
    mov   [V_PLAYS], R0
    mov   [V_BEST], R0
    mov   R0, STATUS_NO_CARD
    mov   [V_STATUS], R0
    in    R0, MEM_Connected
    jf    R0, .done                 ; pas de carte : sa mémoire n'existe pas du tout. Stop.

    push  CR
    push  SR
    push  DR
    mov   CR, SIG_WORDS
    mov   DR, _signature
    mov   SR, CARD
    cmps  R0                        ; R0 = 0 si les 20 mots sont tous égaux
    jf    R0, .ours
    mov   CR, SIG_WORDS             ; pas à nous : est-elle vierge (tout à zéro) ?
    mov   DR, _zeros
    mov   SR, CARD
    cmps  R0
    jf    R0, .blank
    mov   R0, STATUS_FOREIGN        ; les données de quelqu'un d'autre : regarder, mais ne jamais toucher
    jmp   .status
.blank:
    mov   R0, 1
    mov   [V_CAN_SAVE], R0          ; une carte vierge peut être formatée
    mov   R0, STATUS_NEW_CARD
    jmp   .status
.ours:
    mov   R0, 1
    mov   [V_CAN_SAVE], R0          ; à nous : on peut la réécrire, saine ou non
    mov   R0, [CARD_VERSION]
    ine   R0, SAVE_VERSION
    jt    R0, .corrupt              ; un format que nous ne connaissons pas
    mov   R0, CARD_VERSION
    mov   R1, SAVE_WORDS
    call  _checksum
    mov   R1, [CARD_CHECK]
    ine   R0, R1
    jt    R0, .corrupt              ; les nombres ne correspondent pas à leur somme de contrôle
    mov   R0, [CARD_PLAYS]
    mov   [V_PLAYS], R0
    mov   R0, [CARD_BEST]
    mov   [V_BEST], R0
    mov   R0, STATUS_LOADED
    jmp   .status
.corrupt:
    mov   R0, STATUS_CORRUPT        ; repartir de zéro (et la réécrire à la prochaine sauvegarde)
.status:
    mov   [V_STATUS], R0
    pop   DR
    pop   SR
    pop   CR
.done:
    ret
```

La sauvegarde écrit **tout, la somme de contrôle en dernier** : si une sauvegarde pouvait être interrompue entre deux mots (c'est impossible au sein d'une trame, mais un jeu pourrait en étaler une sur plusieurs), un enregistrement à moitié écrit échouerait à la somme de contrôle au lieu de paraître valide. `movs` copie la signature depuis la ROM ; la somme de contrôle est un hachage simple, `h = h * 31 + word`, calculé sur les mots tels qu'ils sont *sur la carte*, de sorte qu'elle couvre exactement ce que lira un chargement ultérieur :

```asm
; ---------------------------------------------------------------------------
; _save_game : écrit l'enregistrement entier, la somme de contrôle en dernier
; entrées : aucune   sorties : aucune   écrase : R0, R1 (CR, SR et DR sont sauvegardés)
; ---------------------------------------------------------------------------
_save_game:
    mov   R0, [V_CAN_SAVE]
    jf    R0, .done                 ; pas de carte, ou pas notre carte
    push  CR
    push  SR
    push  DR
    mov   SR, _signature            ; ROM -> carte, 20 mots en une instruction
    mov   DR, CARD
    mov   CR, SIG_WORDS
    movs
    pop   DR
    pop   SR
    pop   CR
    mov   R0, SAVE_VERSION
    mov   [CARD_VERSION], R0
    mov   R0, [V_PLAYS]
    mov   [CARD_PLAYS], R0
    mov   R0, [V_BEST]
    mov   [CARD_BEST], R0
    mov   R0, CARD_VERSION
    mov   R1, SAVE_WORDS
    call  _checksum
    mov   [CARD_CHECK], R0
    mov   R0, _msg_saved
    mov   [V_MESSAGE], R0
.done:
    ret

; ---------------------------------------------------------------------------
; _erase_save : retour à une carte vierge (des zéros sur la signature et l'enregistrement)
; entrées : aucune   sorties : aucune   écrase : R0 (CR, SR et DR sont sauvegardés)
; ---------------------------------------------------------------------------
_erase_save:
    mov   R0, [V_CAN_SAVE]
    jf    R0, .done
    push  CR
    push  SR
    push  DR
    mov   SR, 0                     ; SETS : la valeur ...
    mov   DR, CARD                  ; ... la première adresse ...
    mov   CR, WIPE_WORDS            ; ... et combien de mots
    sets
    pop   DR
    pop   SR
    pop   CR
    mov   R0, 0
    mov   [V_PLAYS], R0
    mov   [V_BEST], R0
    mov   R0, STATUS_NEW_CARD
    mov   [V_STATUS], R0
    mov   R0, _msg_erased
    mov   [V_MESSAGE], R0
.done:
    ret

; ---------------------------------------------------------------------------
; _checksum : un hachage de R1 mots consécutifs à partir de l'adresse R0 : h = h * 31 + mot
; entrées : R0 = adresse, R1 = nombre (au moins 1)   sorties : R0 = hachage   écrase : rien d'autre
; ---------------------------------------------------------------------------
_checksum:
    push  R1
    push  R2
    push  R3
    mov   R2, R0                    ; R2 = adresse du mot suivant
    mov   R0, 0                     ; R0 = le hachage jusqu'ici
.word:
    mov   R3, [R2]
    imul  R0, 31
    iadd  R0, R3
    iadd  R2, 1
    isub  R1, 1
    jt    R1, .word
    pop   R3
    pop   R2
    pop   R1
    ret
```

Remarquez ce que `_save_game` et `_erase_save` ne font pas : elles vérifient `V_CAN_SAVE`, qui ne vaut 1 que pour une carte vierge ou une carte qui est à nous. Une carte étrangère n'est jamais écrite, et une carte absente n'est jamais touchée.

**Deux exécutions sur une même carte.** Le programme affiche le statut, le nombre de parties, le meilleur score et le score courant ; A ajoute 10 au score, START sauvegarde, B efface. La première exécution, sur une carte vierge, appuie deux fois sur A puis sur START ; la seconde ne fait rien :

```sh
$ python3 make_card.py card.bin
wrote card.bin 1048584 bytes
$ od -A d -t d4 -j 88 -N 16 card.bin
0000088           0           0           0           0
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=420 -M card.bin \
         --input='A@10-11,A@15-16,Start@20-21' bin/savecard.v32
$ od -A d -t d4 -j 88 -N 16 card.bin
0000088           1           1          20        1012
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=420 -M card.bin bin/savecard.v32
$ od -A d -t d4 -j 88 -N 16 card.bin
0000088           1           2          20        1043
```

Après la première exécution, l'enregistrement contient la version 1, une partie, un meilleur score de 20, et la somme de contrôle `(1 * 31 + 1) * 31 + 20 = 1012` ; après la seconde, le nombre de parties est 2 et la somme de contrôle `(1 * 31 + 2) * 31 + 20 = 1043`. La seconde exécution a lu la sauvegarde de la première : l'écran affiche `LOADED`, `PLAYS: 2`, `BEST: 20`.

![La seconde exécution : la carte indique LOADED, 2 parties, un meilleur score de 20 venant de la première exécution](images/ch14-savecard.png)

**Les trois autres chemins**, exécutés eux aussi :

* *Pas de carte* (pas de `-M`) : la ligne de statut indique `NO CARD`, le jeu tourne, et rien n'est sauvegardé.
* *Une sauvegarde endommagée* : modifiez le nombre de parties de la carte de la seconde exécution sans corriger la somme de contrôle, puis relancez :

  ```sh
  $ printf '\143' | dd of=card.bin bs=1 seek=92 conv=notrunc 2>/dev/null
  $ od -A d -t d4 -j 88 -N 16 card.bin
  0000088           1          99          20        1043
  $ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=420 -M card.bin bin/savecard.v32
  $ od -A d -t d4 -j 88 -N 16 card.bin
  0000088           1           1           0         992
  ```

  L'écran a affiché `DAMAGED SAVE: STARTING OVER` ; le jeu est reparti de zéro puis a sauvegardé un enregistrement sain (1 partie, meilleur score 0, somme de contrôle 992).
* *La carte d'un autre jeu* (`make_card.py foreign.bin --foreign`) : l'écran indique `ANOTHER GAME'S CARD: HANDS OFF`, et START et B ne font rien. La carte est identique bit pour bit à ce qu'elle était (la signature `OTHER GAME 1.0` et le mot 20, 12345) :

  ```sh
  $ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=420 -M foreign.bin \
           --input='Start@10-11,B@12-13' bin/savecard.v32
  $ od -A d -t d4 -j 8 -N 16 foreign.bin
  0000008          79          84          72          69
  $ od -A d -t d4 -j 88 -N 16 foreign.bin
  0000088       12345           0           0           0
  ```

**Conseils pratiques.** Sauvegardez à des moments naturels (fin de partie, point de contrôle, fin de niveau), pas à chaque trame ; gardez un mot de version pour pouvoir changer le format ; tenez vos données à l'écart des mots de la signature ; ne sauvegardez jamais d'*adresses* (un pointeur vers la ROM ou la RAM ne signifie rien dans une autre session ou une autre compilation) ; et sauvegardez des entiers, qui sont exacts (contrairement à la partie fractionnaire d'un flottant, un compteur ne dérive pas).

## Tester et compiler

Tout s'exécute sans affichage. Pour les programmes de données de ce chapitre, une exécution, c'est une compilation et une capture d'écran :

```sh
$ v32as --build-scripts -o obj/tilemap.vbin tilemap.asm
$ ./Make.sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=500 \
         --input='Right@2-100,Down@5-80' --screenshot-at=200 \
         --screenshot-file=shot-%d.png bin/tilemap.v32
```

(`--max-frames` compte aussi les quelque 250 trames du logo du BIOS ; `--screenshot-at` compte les trames de la cartouche à partir de 0. Pour l'ensemble des options de v32sim, voir [15. Débogage](15-debugging.fr.md#déboguer-avec-v32sim).) Les murs ont été testés en maintenant Droite pendant 400 trames depuis la tuile (4, 4) : le joueur s'est arrêté à x = 516, là où la boîte rencontre l'arbre de la colonne 17 (`516 + 27 = 543`, un pixel avant sa première colonne, 544). `--dump=N@ADDR` affiche des mots de RAM, et c'est ainsi que cela a été lu.

`rm -rf bin obj` supprime les produits de la compilation.

---

← [13. Tutoriel : un scroller](13-tutorial-scroller.fr.md) · [Index](README.fr.md) · [15. Débogage](15-debugging.fr.md) →
