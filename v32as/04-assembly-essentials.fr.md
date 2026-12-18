[English](04-assembly-essentials.md) | [Español](04-assembly-essentials.es.md) | **Français**

# 4. L'essentiel de l'assembleur

Ce chapitre, c'est « juste ce qu'il faut d'assembleur pour Vircon32 » : la poignée d'idées qu'utilise le reste de la série, chacune illustrée par un petit programme que vous pouvez exécuter et examiner. Ce n'est pas un cours complet d'assembleur, et il ne liste pas toutes les instructions. Chaque instruction a sa page dans la [référence de l'assembleur](../asmref.fr.md) (`#mov`, `#iadd`, `#jt`, ...), et les chapitres suivants enseignent le reste au fur et à mesure des besoins.

Il vous faut les outils du [chapitre 2](02-installing.fr.md) et, idéalement, avoir construit quelque chose au [chapitre 3](03-hello-world.fr.md). Les programmes de ce chapitre se trouvent dans [examples/ch04-essentials/](examples/ch04-essentials/) ; chacun dessine ses résultats à l'écran, car sur cette machine l'écran est la seule sortie dont vous disposez. Ils ont été testés dans `v32sim`.

## Sommaire

- [À quoi ressemble une ligne](#à-quoi-ressemble-une-ligne)
- [Registres](#registres)
- [Entiers et flottants](#entiers-et-flottants)
- [Mémoire : RAM, ROM et variables](#mémoire--ram-rom-et-variables)
- [Directives de données](#directives-de-données)
- [Ports : in et out](#ports--in-et-out)
- [Décisions et boucles](#décisions-et-boucles)
- [Sous-programmes et pile](#sous-routines-et-pile)
- [Une convention de registres](#une-convention-pour-les-registres)
- [Ce que ce chapitre a laissé de côté](#ce-que-ce-chapitre-a-laissé-de-côté)

Compilez n'importe quel programme de ce chapitre ainsi (la même recette qu'au chapitre 3), puis lancez `bin/NAME.v32` :

```sh
v32as --build-scripts -o obj/numbers.vbin numbers.asm && ./Make.sh
v32sim -B $BIOS --fast -q -r -x --max-frames=400 --screenshot-at=30 --screenshot-file=shot-%d.png bin/numbers.v32 </dev/null
```

## À quoi ressemble une ligne

```asm
_label:                         ; une étiquette, en colonne 0
    mov   R0, 0x10              ; MNÉMONIQUE  opérande, opérande   ; un commentaire
    out   GPU_Command, GPUCommand_ClearScreen
```

- Une ligne contient une **étiquette** facultative, une **instruction** ou une directive de données facultative, et un **commentaire** facultatif (de `;` jusqu'à la fin de la ligne).
- Les **étiquettes** commencent par un tiret bas (`_main`, `_draw_loop`) et se terminent par deux-points là où elles sont définies. Une étiquette représente une *adresse de mot* : l'adresse de ce qui suit. Vous pouvez utiliser une étiquette avant sa définition (un saut vers l'avant). L'assembleur refuse une étiquette sans tiret bas : `label 'main' must start with an underscore`.
- Les **mnémoniques** (`mov`, `iadd`) et les noms de registres ne sont pas sensibles à la casse. Cette série écrit les mnémoniques en minuscules et les registres en majuscules, alignés en colonnes.
- **Nombres** : décimaux (`42`, `-7`), hexadécimaux (`0x2A`), à virgule flottante (`3.14`) et littéraux caractères (`'A'`, qui est l'entier 65). **N'écrivez jamais de zéro en tête** : `0100` vaut 100 en décimal pour l'assembleur officiel et 64 en *octal* pour `v32as`, qui avertit pour chacun de ces nombres.
- Les **noms** que vous définissez avec `%define` sont remplacés par l'assembleur avant qu'il ne lise la ligne : `%define SPEED 4`, puis `isub R5, SPEED` équivaut à `isub R5, 4`. Par convention, les constantes sont en majuscules. Elles n'ont pas de type et n'occupent pas de mémoire.
- Une instruction occupe **un mot, ou deux** lorsqu'elle a une constante (un *immédiat*) : `mov R0, 5` fait deux mots, `mov R0, R1` en fait un. Une étiquette utilisée comme opérande est aussi une constante, l'adresse.

## Registres

Le CPU possède 16 registres généraux, de `R0` à `R15`, de 32 bits chacun. C'est le seul endroit où se fait l'arithmétique : aucune instruction n'additionne un nombre à une variable en mémoire. Le schéma de presque tout le code assembleur est *charger dans des registres, calculer, ranger*.

| Registre | Remarques |
|---|---|
| `R0` à `R10` | libres d'utilisation |
| `R11`, `R12`, `R13` (aussi `CR`, `SR`, `DR`) | les registres de *compte*, de *source* et de *destination* des instructions de chaîne `movs`, `sets` et `cmps`. Sinon ils peuvent contenir n'importe quoi, mais ces trois instructions les utilisent et les modifient |
| `R14` (`BP`) | le pointeur de base : une convention pour les cadres de pile ; aucune instruction n'y touche |
| `R15` (`SP`) | le **pointeur de pile**, utilisé par `push`, `pop`, `call` et `ret`. N'y gardez jamais votre propre valeur |

À la réinitialisation, chaque registre vaut 0, sauf `SP` et `BP`, qui pointent sur le haut de la RAM. Un registre n'a **pas de type** : la section suivante explique ce que cela signifie. Le tableau complet se trouve dans [Registres de Vircon32](../asmref.fr.md#registres-de-vircon32). En plus de ceux-ci, il existe trois registres internes (le pointeur d'instruction et deux autres) que vous ne pouvez pas nommer, sauf pour les astuces de code auto-modifiant du chapitre [16](16-advanced-features.fr.md#code-auto-modifiant).

Comme ils sont peu nombreux, savoir *quel registre contient quoi* est une préoccupation constante. Notez-le en commentaire, comme le font les programmes d'exemple (`R5 = x, R6 = y for the rest of the frame`).

## Entiers et flottants

Un registre fait 32 bits et n'a aucune idée de ce qu'ils signifient. C'est l'**instruction** qui décide :

| | Entiers | Flottants |
|---|---|---|
| addition, soustraction | `iadd`, `isub` | `fadd`, `fsub` |
| multiplication, division | `imul`, `idiv` | `fmul`, `fdiv` |
| reste | `imod` | `fmod` |
| comparaison | `ieq ine igt ige ilt ile` | `feq fne fgt fge flt fle` |
| min, max | `imin`, `imax` | `fmin`, `fmax` |
| opposé, valeur absolue | `isgn`, `iabs` | `fsgn`, `fabs` |
| conversion | `cif` (entier vers flottant) | `cfi` (flottant vers entier, **par troncature**) |

Les entiers sont signés sur 32 bits. Les flottants sont en simple précision IEEE 754. La plupart des instructions prennent un registre et soit un autre registre, soit une constante : `iadd R0, R1`, `iadd R0, 5`. Le premier registre est à la fois une entrée et le **résultat** : `iadd R0, R1` signifie `R0 = R0 + R1`.

Lancez `numbers.asm` ([source](examples/ch04-essentials/numbers.asm)) pour voir la différence :

![résultats entiers et flottants](images/ch04-numbers.png)

Ligne par ligne, ce que fait le programme et pourquoi l'écran affiche ce qu'il affiche :

```asm
    mov   R3, 7
    idiv  R3, 2                     ; division entière : 3, le reste est abandonné
    mov   R3, -7
    idiv  R3, 2                     ; arrondit vers zéro, pas vers le bas : -3
    mov   R3, 7
    imod  R3, 3                     ; le reste : 1

    mov   R3, 7.0                   ; l'assembleur écrit le motif de bits d'un flottant
    fdiv  R3, 2.0                   ; 3.5
    fmul  R3, 100.0                 ; 350.0
    cfi   R3                        ; conversion flottant vers entier : 350 (pour pouvoir l'afficher)

    mov   R3, 1.5                   ; R3 contient les bits 0x3FC00000 ...
    ...                             ; ... et _print_int les affiche comme un entier : 1069547520
    mov   R3, 3
    fadd  R3, 1.0                   ; addition flottante appliquée à l'entier 3 : 1065353216
```

Les règles à retenir :

- **Un flottant écrit dans le source est converti par l'assembleur** : `mov R3, 7.0` place le *motif de bits* de 7.0 dans `R3`. Un *immédiat* flottant dans une instruction flottante (`fdiv R3, 2.0`) est converti aussi ; un entier à cet endroit est converti en flottant (`fadd R0, 1` ajoute 1.0). Un nombre *hexadécimal* est toujours un motif de bits brut, jamais converti.
- **Les mélanges sont silencieux.** Le cas 1.5 a affiché 1069547520, l'entier qui a les mêmes 32 bits que 1.5. Le `fadd` sur l'entier 3 a affiché 1065353216, qui correspond aux bits de 1.0 : 3, vu comme un flottant, est si petit qu'ajouter 1.0 donne exactement 1.0. Rien ne s'est plaint. L'assembleur ne peut pas savoir ce que vous vouliez ; quand un nombre semble absurde, soupçonnez une confusion flottant/entier (chapitre [15](15-debugging.fr.md#bogues-courants)).
- **Convertissez délibérément** : `cif R0` transforme l'entier de `R0` en flottant de même valeur, `cfi R0` fait le chemin inverse et coupe la partie fractionnaire (10 en flottant multiplié par 0.25 donne 2.5, qui devient 2).
- **Les ports veulent le bon type.** Les couleurs, positions et numéros de région sont des entiers ; les ports d'échelle et d'angle du GPU et le volume du SPU sont des flottants (`out GPU_DrawingScaleX, 2.0`).
- **La division par zéro est une erreur, y compris pour les flottants** : il n'y a pas d'infini sur cette machine. Protégez vos diviseurs (le CPU lève `DivisionError`, voir [Codes d'erreur du CPU](../asmref.fr.md#codes-derreur-du-cpu)).

Dans un jeu, la position et la vitesse sont souvent en *virgule fixe* (un entier mis à l'échelle par un facteur) ou en flottants, selon le jeu ; le chapitre [7](07-game-loop-and-timing.fr.md) et le tutoriel Pong montrent les deux.

## Mémoire : RAM, ROM et variables

La mémoire est une longue liste de mots, chacun avec une adresse. Les adresses sont réparties en quatre plages (la [carte de la mémoire](../asmref.fr.md#carte-de-la-mémoire-de-vircon32)) :

| Plage | Contenu | Lecture | Écriture |
|---|---|---|---|
| `0x00000000`-`0x003FFFFF` | **RAM**, 4M mots | oui | oui |
| `0x10000000`... | le BIOS | oui | **non** |
| `0x20000000`... | **votre cartouche** : le programme, les chaînes, les tables | oui | **non** |
| `0x30000000`-`0x3003FFFF` | la carte mémoire | oui | oui |

Le `mov` du CPU copie une valeur entre un registre et la mémoire. L'opérande mémoire s'écrit entre **crochets**, sous quatre formes :

```asm
    mov   R0, [0x10]            ; R0 = le mot à l'adresse 0x10              ([Imm])
    mov   R0, [R4]              ; R0 = le mot à l'adresse contenue dans R4  ([Reg])
    mov   R0, [R4 + 2]          ; R0 = le mot en R4 + 2                     ([Reg+Imm])
    mov   [0x10], R0            ; stocke R0 à l'adresse 0x10
    mov   [R4], R0              ; stocke R0 à l'adresse contenue dans R4
    mov   [R4 + 2], R0          ; stocke R0 en R4 + 2
    mov   R0, 5                 ; sans crochets : R0 = 5 (la VALEUR, un immédiat)
    mov   R0, R1                ; R0 = R1
```

Sans crochets, l'opérande *est* la valeur ; avec des crochets, c'est *la mémoire à* cette adresse. Confondre les deux (`mov R0, _table` donne l'adresse de la table, `mov R0, [_table]` son premier mot) est l'erreur classique du débutant. Quelques restrictions, toutes dues au fait que l'instruction n'a de place que pour un seul opérande mémoire et une seule constante :

- `mov` ne peut pas copier de mémoire à mémoire ; passez par un registre, ou utilisez `movs` (voir plus bas).
- Il ne peut pas stocker une constante directement en mémoire : `mov [VAR_X], 5` n'est pas autorisé. Chargez d'abord la constante dans un registre.
- Le `+ offset` est un simple entier, pas une étiquette, et **un opérande constant ne peut pas être `NAME + 2`** : les noms définis par `%define` et les nombres ne s'additionnent pas entre crochets. Mettez la base dans un registre (`mov R4, VAR_COPY`) et utilisez `[R4 + 2]`.
- Un simple `[...]` ne désigne jamais un port d'E/S : les ports ont leurs propres instructions.

### Les variables résident en RAM

Une *variable* est un mot de RAM que vous avez décidé d'utiliser pour quelque chose. L'assembleur n'offre aucun moyen d'en déclarer une : vous donnez vous-même les adresses, dans un bloc de `%define` en haut du fichier, à partir de l'adresse 0 :

```asm
%define VAR_COUNTER     0x00        ; compte les trames, écrit à chaque trame
%define VAR_SUM         0x01        ; la somme de la table, calculée une fois
%define VAR_COPY        0x10        ; une copie en RAM de la table (TABLE_SIZE mots)
```

puis vous les utilisez avec des crochets : `mov R0, [VAR_COUNTER]`, `iadd R0, 1`, `mov [VAR_COUNTER], R0`. C'est ce que fait `memory.asm`. Les raisons de ce schéma : la RAM est remise à zéro à la mise sous tension, donc une variable commence à 0 ; la **pile réside en haut de la RAM** (`SP` démarre à `0x003FFFFF`) et croît *vers le bas*, donc les variables aux adresses basses ne la gênent jamais ; et un `%define` ne coûte rien à l'exécution. Mettez un commentaire par variable, et donnez aux tableaux une base et une taille, comme le font `VAR_COPY` et `TABLE_SIZE`.

### La ROM est en lecture seule

Le programme, et chaque étiquette qu'il contient, réside dans la cartouche. **On ne peut pas écrire dans la cartouche.** Une `string`, une table d'`integer` ou une table de `float` sont donc des *données constantes*. Essayer de les modifier est une erreur d'exécution :

```asm
_main:
    mov   R0, 99
    mov   [_value], R0          ; une étiquette du programme est en ROM : ce stockage est une erreur
    hlt
_value:
    integer 5
```

Assemblé et exécuté dans v32sim (avec `--console`, `-x`) :

```text
[v32sim] system error 1 at IP=0x20000002
```

(code de sortie 3). L'erreur 1 est `InvalidMemoryWrite` ; le CPU s'arrête, et sur une vraie console le BIOS affiche un écran d'erreur. L'assembleur n'a rien dit : pour lui, c'était une instruction parfaitement valide. Le chapitre [15](15-debugging.fr.md#erreurs-cpu) montre comment les lire.

Les données modifiables ont donc besoin de la RAM, et les *valeurs initiales* des variables en RAM proviennent soit du code (un `mov` d'une constante puis un stockage au démarrage, comme le font les exemples), soit d'une table en ROM que vous **copiez en RAM** avec `movs` (chapitre [14](14-data-tilemaps-and-saves.fr.md#copier-en-ram)) :

```asm
    mov   SR, _table                ; source : d'où copier
    mov   DR, VAR_COPY              ; destination
    mov   CR, TABLE_SIZE            ; combien de mots
    movs                            ; les copie tous
```

`movs` est une seule instruction qui copie `CR` mots depuis l'adresse contenue dans `SR` vers l'adresse contenue dans `DR` (et laisse les trois registres avancés et décomptés, donc rechargez-les avant de réutiliser). `sets` remplit plutôt la mémoire avec une valeur ; `cmps` compare. Un compte de 0 copie tout de même un mot, donc protégez les copies de longueur nulle.

L'écran de `memory.asm` :

![variables en RAM et données en ROM](images/ch04-memory.png)

`VAR_COUNTER` est le nombre de trames en RAM ; `VAR_SUM` vaut 10+20+30+40+50, calculé une fois par une boucle sur la table en ROM ; les deux lignes *table[2]* montrent l'élément 2 de la table en ROM (30) et celui de sa copie en RAM, que le programme a changé en 1000. La dernière ligne affiche l'*adresse* de `_table` : 536871011 vaut `0x20000063`, un mot situé 99 mots après le début de la cartouche, puisque le code vient d'abord et les données ensuite. Qu'une étiquette soit un simple nombre que l'on peut afficher et utiliser dans des calculs, et que les adresses comptent des mots, cela vaut la peine d'être vu une fois.

## Directives de données

Les directives qui placent des données dans le programme (toujours en lecture seule, et toujours un mot par élément sauf indication contraire) :

| Directive | Exemple | Émet |
|---|---|---|
| `integer` | `integer 10, 20, -1, 0x1F` | un mot par valeur |
| `float` | `float 1.5, -0.25, 3` | un mot par valeur (`3` devient 3.0) |
| `string` | `string "Hi\n"` | **un mot par caractère**, puis un mot 0 |
| `pointer` | `pointer _a, _b` | un mot par étiquette : son adresse |
| `datafile` | `datafile "map.bin"` | les mots d'un fichier binaire (chapitre [14](14-data-tilemaps-and-saves.fr.md#des-fichiers-binaires-avec-datafile)) |

Les chaînes ne sont pas des chaînes C : chaque caractère occupe un mot entier, et le 0 final permet à `_print_string` de savoir quand s'arrêter. Les séquences d'échappement `\n`, `\t`, `\\`, `\"` et `\xHH` fonctionnent. Il n'y a pas de directive `org`, d'alignement ni de « réservation d'espace ». **Le code et les données partagent un même flux**, et le CPU exécute ce qui vient ensuite, quoi que ce soit ; placez donc les données *après* le code et assurez-vous que l'exécution n'y tombe jamais (terminez les boucles par `jmp`, ou `hlt`). Le tableau complet se trouve dans [Directives de données de l'assembleur](../asmref.fr.md#directives-de-données-de-lassembleur) ; le chapitre [14](14-data-tilemaps-and-saves.fr.md#des-tables-en-rom) construit des tables et des cartes de tuiles.

## Ports : in et out

Le CPU ne dessine pas, ne joue pas de son et ne lit pas les boutons. D'autres puces s'en chargent, et le CPU communique avec elles par des **ports** : des prises numérotées, chacune appartenant à une puce.

| Puce | Les ports commencent à | Exemples |
|---|---|---|
| temps | `0x000` | `TIM_FrameCounter`, `TIM_CycleCounter` |
| nombres aléatoires | `0x100` | `RNG_CurrentValue` |
| GPU | `0x200` | `GPU_Command`, `GPU_ClearColor`, `GPU_DrawingPointX` |
| SPU | `0x300` | `SPU_Command`, `SPU_ChannelVolume` |
| entrées | `0x400` | `INP_SelectedGamepad`, `INP_GamepadLeft` |
| cartouche, carte mémoire | `0x500`, `0x600` | `CAR_Connected`, `MEM_Connected` |

Deux instructions les utilisent :

```asm
    out   GPU_DrawingPointX, R2     ; écrit R2 dans le port
    out   GPU_ClearColor, 0xFF400000   ; ... ou une constante
    in    R0, INP_GamepadButtonA    ; lit le port dans R0
```

Le port est un *nom de nombre* fixé dans le programme : il ne peut pas provenir d'un registre. Certains ports sont en écriture seule (`GPU_Command` : le lire lève `InvalidPortRead`), d'autres en lecture seule (`GPU_RemainingPixels`, `INP_Gamepad*` : y écrire lève `InvalidPortWrite`), d'autres les deux. La plupart fonctionnent selon le principe **état plus commande** : vous faites des `out` de valeurs dans plusieurs ports d'état, puis un `out` de la commande qui les utilise. Un dessin consiste à : sélectionner une texture et une région, fixer la position, envoyer la commande `GPUCommand_DrawRegion`. Écrire dans un port peut avoir des effets de bord. Lire aussi : `RNG_CurrentValue` produit un nouveau nombre aléatoire à chaque lecture.

`ports.asm` lit quelques ports et les affiche ; il change aussi la couleur d'effacement tant que A est maintenu (encore une écriture suivie d'une commande) :

![valeurs des ports avec A maintenu](images/ch04-ports.png)

Cette capture a été prise avec A maintenu pendant 21 trames (`--input='A@10-30,Left@40-49'`, capture à la trame 30) : `INP_GamepadButtonA` lit **21**, et non 1, un *nombre* de trames de maintien, tandis que `INP_GamepadLeft`, jamais touché, lit **-3600**. Une fois le bouton relâché, le nombre devient négatif : à la trame 50, A lit -20 et Left (relâché à la trame 50) -1. Un bouton appuyé est donc un nombre supérieur à 0 ; `igt R0, 0` le transforme en 0 ou 1. `INP_GamepadConnected` est un simple 0 ou 1. `TIM_FrameCounter` compte les trames depuis la mise sous tension (logo du BIOS compris, d'où 281). Le chapitre [9](09-input.fr.md#ce-que-renvoie-une-lecture) traite des entrées, et les [tableaux des ports d'E/S](../asmref.fr.md#disposition-des-ports-des-de-vircon32) listent tous les ports.

## Décisions et boucles

Il n'y a ni registre d'indicateurs (*flags*) ni `if`. Une décision tient en deux instructions : une **comparaison**, qui laisse 1 (vrai) ou 0 (faux) dans un registre, puis un **saut conditionnel** sur ce registre.

```asm
    mov   R0, R9
    igt   R0, R7                    ; R0 = 1 si R9 > R7, sinon 0
    jf    R0, _not_taller           ; saute quand la réponse est « non »
    mov   R7, R9                    ; (la partie « alors »)
_not_taller:
```

- Les comparaisons (`ieq ine igt ige ilt ile`, et `feq ...` pour les flottants) écrivent 1 ou 0 dans leur **premier registre**, en écrasant ce qu'il contenait. Si vous avez encore besoin de la valeur, copiez-la d'abord, comme le fait `mov R0, R9` ci-dessus.
- `jt reg, label` saute si le registre n'est pas nul (« vrai ») ; `jf reg, label` saute s'il est nul. `jmp label` saute toujours. Les sauts prennent une *adresse absolue*, pas un décalage.
- Un `if` sans `else`, c'est « tester, `jf` par-dessus le corps ». Un `if/else`, c'est « tester, `jf` vers la partie sinon ; partie alors ; `jmp` vers la fin ; partie sinon ; étiquette de fin ». Les compilateurs (et les macros `IF`/`ELSE` du chapitre [6](06-preprocessor-and-macros.fr.md)) génèrent exactement cela.
- Nommez vos étiquettes d'après ce qu'elles font (`_not_taller`, `_colour_chosen`) pour que le programme se lise comme de la prose. Toutes les étiquettes sont globales, donc réutiliser `_loop` dans deux routines est une erreur (« duplicate label ») ; le chapitre [6](06-preprocessor-and-macros.fr.md#étiquettes-locales) présente les étiquettes `.local`, et les exemples préfixent leurs étiquettes par le nom de leur routine.

Une **boucle**, c'est une étiquette, un corps, une condition et un saut en arrière :

```asm
    mov   R6, 0                     ; R6 = numéro de la barre
_bar_loop:
    ...                             ; le corps
    iadd  R6, 1                     ; suivante
    mov   R0, R6
    ilt   R0, BAR_COUNT             ; encore du travail ?
    jt    R0, _bar_loop             ; oui : on refait un tour
```

Deux formes courantes : compter en montant et comparer (ci-dessus), ou **décompter jusqu'à zéro** et tester directement le compteur, ce qui économise la comparaison (`isub R1, 1` puis `jt R1, _loop`, comme le fait la boucle qui additionne la table dans `memory.asm`). La même forme parcourt un tableau : gardez un pointeur dans un registre, `mov R3, [R0]` pour lire à travers lui, `iadd R0, 1` pour l'avancer d'un mot.

`decisions.asm` dessine un histogramme à partir d'une table de dix hauteurs, en utilisant à la fois un `if` (`igt`/`jf`) pour trouver la plus haute et pour colorer en rouge les barres qui dépassent une limite, et une boucle sur la table :

![un histogramme dessiné par une boucle](images/ch04-decisions.png)

Sa sortie indique aussi « tallest bar: 200 » et « bars taller than 100: 4 », ce que vous pouvez vérifier dans la table du source. (`imax R7, R9` fait le travail de « la plus haute » en une seule instruction ; la forme longue est là pour montrer le `if`.)

## Sous-routines et pile

`call _label` saute vers une routine et se souvient d'où il vient ; `ret` y retourne. Comment s'en souvient-il ? Grâce à la **pile** : une région de la RAM, qui croît vers le bas depuis le haut, et dans laquelle pointe `SP`.

- `push R3` décrémente `SP`, puis range `R3` à `[SP]`. `pop R3` charge `R3` depuis `[SP]`, puis incrémente `SP`.
- `call _label`, c'est « empiler l'adresse de l'instruction suivante, sauter ». `ret`, c'est « dépiler une adresse dans le pointeur d'instruction ».
- La pile doit donc être **équilibrée** : tout ce qu'une routine empile, elle le dépile, dans **l'ordre inverse**, avant d'exécuter `ret`. Sinon, `ret` dépile quelque chose qui n'est pas une adresse et le programme saute dans le vide. C'est le plantage le plus courant en assembleur écrit à la main.
- `push` ne prend qu'un registre ; pour empiler une constante, faites d'abord un `mov` vers un registre.

`routines.asm` montre tout cela à l'écran ([source](examples/ch04-essentials/routines.asm)) :

![call, ret et le pointeur de pile](images/ch04-routines.png)

`_square` (R0 en entrée, R0 en sortie) tient en une instruction et un `ret`. `_sum_of_squares` appelle `_square` deux fois ; il lui faut donc des registres de travail, et il emprunte `R1` et `R2` :

```asm
_sum_of_squares:
    push  R1                        ; on veut R1 et R2 comme registres de travail : on garde ceux de l'appelant
    push  R2
    mov   R1, R0                    ; R1 = n
    call  _square                   ; R0 = n*n
    mov   R2, R0                    ; R2 = n*n
    mov   R0, R1
    iadd  R0, 1                     ; R0 = n + 1
    call  _square                   ; R0 = (n+1)*(n+1)
    iadd  R0, R2
    pop   R2                        ; on dépile dans l'ordre inverse des push
    pop   R1
    ret
```

La troisième ligne de la capture d'écran montre `R5`, fixé une seule fois au démarrage, qui vaut toujours 77 après les deux appels : aucune routine ne l'a modifié. Les deux dernières lignes affichent `SP` lui-même : **4194288**, puis 4194285 après trois push. Le pointeur de pile est descendu de 3, un par push. (`4194288` vaut `0x3FFFF0`. La console remet `SP` à `0x003FFFFF`, le dernier mot de la RAM, mais StandardBios a utilisé un peu de la pile avant de passer la main à la cartouche ; le nombre que votre programme voit au départ est donc un peu plus bas de quelques mots ; ne comptez pas dessus.)

Cette imbrication fonctionne parce que chaque `call` empile sa propre adresse de retour par-dessus la précédente : `_sum_of_squares` retourne à la boucle principale *après* que `_square` lui est revenu, car la pile se souvient des deux dans le bon ordre.

## Une convention pour les registres

Les registres sont partagés par tout le programme ; chaque routine a donc besoin d'une règle sur ceux qu'elle a le droit de modifier. Cette règle est une *convention* que vous inventez et que vous respectez : le processeur ne s'en soucie pas. Cette série en utilise une, partout :

> **Les arguments dans `R0`, `R1`, `R2`, ... dans l'ordre. Un résultat dans `R0`. Une routine préserve, par `push`/`pop`, tout registre qu'elle ne renvoie pas, sauf si son commentaire d'en-tête dit le contraire.**

et chaque routine a un commentaire d'en-tête qui dit ce qu'elle prend et ce qu'elle rend :

```asm
; ---------------------------------------------------------------------------
; _sum_of_squares: n*n + (n+1)*(n+1)
;   entrée : R0 = n
;   sortie : R0 = la somme
;   modifie : rien d'autre (R1 et R2 sont sauvegardés puis restaurés)
; ---------------------------------------------------------------------------
```

Pourquoi cette convention ? Parce que l'alternative est pire. Si les routines peuvent modifier librement les registres, chaque appelant doit deviner, ou sauvegarder tout ce qui lui importe avant chaque appel ; si les routines préservent leurs registres, un appelant peut garder une valeur dans `R5` pendant toute la trame et appeler ce qu'il veut. Le coût, un `push` et un `pop` par registre emprunté, est payé par la routine qui emprunte, et une seule fois par appel. (Quand une routine est petite et critique pour la vitesse, dites-le dans l'en-tête et laissez-la écraser ce qu'elle veut : « sauf si son commentaire d'en-tête dit le contraire ».)

Remarques sur la convention :

- Une routine qui renvoie une valeur dans `R0` ne préserve évidemment pas `R0` ; une routine qui reçoit `R0` en argument est libre de le modifier, comme le fait `_square`.
- Les arguments au-delà de `R0`-`R2` fonctionnent de la même manière (`R3`, ...) : `_fill_rect` en prend cinq, de `R0` à `R4`.
- N'empilez pas et ne dépilez pas `SP`, et ne laissez rien sur la pile au moment du `ret`.
- **Les compilateurs C utilisent une autre convention** : les arguments sur la pile et *aucun registre ne survit à un appel* (voir [Convention d'appel](../asmref.fr.md#convention-dappel)). Elle convient mieux au code compilé et moins bien au code écrit à la main, et c'est pourquoi cette série a la sienne. Le chapitre [16](16-advanced-features.fr.md#mélanger-avec-la-sortie-dun-compilateur) montre comment appeler de l'une à l'autre.

Les fichiers partagés de `examples/lib/` suivent la convention : par exemple, `_print_string` est documenté comme « R0 = x, R1 = y, R2 = adresse ; la dessine ; R0 = x après elle » et préserve tout le reste.

## Ce que ce chapitre a laissé de côté

Assez pour lire et écrire les programmes des chapitres suivants. Pour le reste :

- chaque instruction, avec ses formes d'opérandes, dans le [jeu d'instructions](../asmref.fr.md#jeu-dinstructions-vircon32--vue-par-catégorie) et les pages par instruction (`#mov`, `#lea`, `#shl`, `#sin`, ...) ;
- les opérations sur les bits (`and`, `or`, `xor`, `not`, `shl`, `bnot`), la trigonométrie (`sin`, `acos`, `atan2`), `lea` (calculer une adresse sans lire la mémoire) et les convertisseurs booléens `cib`/`cfb` ;
- le reste du langage : étiquettes `.local`, `%macro`, `%if`, `%rep` et expressions constantes ([chapitre 6](06-preprocessor-and-macros.fr.md)) ; fichiers objets et édition de liens ([chapitre 16](16-advanced-features.fr.md#fichiers-objets-et-éditeur-de-liens)) ;
- la machine elle-même : la [carte de la mémoire](../asmref.fr.md#carte-de-la-mémoire-de-vircon32), le [modèle de trame](../asmref.fr.md#déroulement-dune-trame) et les [erreurs du processeur](../asmref.fr.md#codes-derreur-du-cpu).

Ensuite : comment les morceaux deviennent une cartouche, en détail : [la chaîne de compilation](05-build-pipeline.fr.md).

---

← [3. Bonjour, le monde](03-hello-world.fr.md) · [Index](README.fr.md) · [5. La chaîne de compilation](05-build-pipeline.fr.md) →
