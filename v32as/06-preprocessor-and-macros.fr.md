[English](06-preprocessor-and-macros.md) | [Español](06-preprocessor-and-macros.es.md) | **Français**

# 6. Le préprocesseur et les macros

L'assembleur de Vircon32 n'a pas d'expressions : `mov R0, 640 - 16` est une erreur de
syntaxe, un `%define` ne sait pas additionner deux constantes, et chaque étiquette
dont vous avez besoin pour sauter par-dessus un bloc doit être inventée à la main.
Écrire un jeu entier en assembleur brut serait un long exercice de recopie de
nombres. v32as y remédie **avant** que l'assembleur proprement dit ne s'exécute : un
préprocesseur de texte à texte, avec des constantes capables de faire des calculs,
des conditions, des boucles à l'assemblage, des macros d'instructions qui vérifient
leurs opérandes, et des étiquettes privées. Ce chapitre l'enseigne à travers les
fonctionnalités dont un jeu se sert vraiment, montre la vraie sortie `-E -P` de
chacune, et se termine par une visite de la petite « bibliothèque de jeu »
(`examples/lib/hw.inc`, `text.asm`, `draw.asm`) sur laquelle s'appuie le reste de la
série.

Il vous faut les chapitres [4](04-assembly-essentials.fr.md) et [5](05-build-pipeline.fr.md). Les
programmes sont dans [`examples/ch06-macros/`](examples/ch06-macros/) : un programme
qui ressemble à un jeu (`macros.asm`) et un dossier `demos/` de petits fichiers qui
ne servent qu'à observer la sortie du préprocesseur. La référence est la
[section Preprocessor du README de v32as](https://github.com/wedge1020/v32as/blob/main/README.md#preprocessor)
(ainsi que `man v32as-language`, `man v32as-inc`, `man v32as-control`).

## Sommaire

- [Pourquoi un préprocesseur](#pourquoi-un-préprocesseur)
- [Voir ce que fait le préprocesseur : -E -P et -D](#voir-ce-que-fait-le-préprocesseur---e--p-et--d)
- [Définitions et expressions](#définitions-et-expressions)
- [Macros d'instructions](#macros-dinstructions)
- [Étiquettes locales](#étiquettes-locales)
- [Répétition](#répétition)
- [Les bibliothèques fournies](#les-bibliothèques-fournies)
- [Une bibliothèque de jeu](#une-bibliothèque-de-jeu)
- [Assembler le tout](#assembler-le-tout)

## Pourquoi un préprocesseur

Un jeu est plein de nombres dérivés d'autres nombres : la limite droite du joueur
est `SCREEN_W - PLAYER_W`, le milieu de l'écran est `SCREEN_W / 2`, une table a
`N` entrées donc une boucle s'arrête à `N`. L'assembleur lit des opérandes, pas des
expressions :

```sh
$ tail -n +2 demos/nomath.asm
%define A 4
%define B 5
_main:
    mov   R0, A+B
$ v32as demos/nomath.asm -o obj/x.vbin
demos/nomath.asm:5: error: syntax error, unexpected "'+'", expecting end of line
```

et aucune astuce avec `%define` ne permet d'y arriver, car un `%define` ne fait que
substituer du *texte* (`A+B` reste `4+5`). Le préprocesseur ajoute la pièce
manquante, `%eval(...)`, qui calcule un nombre et écrit le résultat dans le source.
Il vous donne aussi ce qui manque d'ordinaire à un assembleur pour écrire des
programmes lisibles :

| Vous voulez | Fonctionnalité | Section |
|---|---|---|
| des noms pour les nombres, y compris calculés | `%define`, `%eval(...)`, `%assign` | [Définitions et expressions](#définitions-et-expressions) |
| une variante du programme (débogage, une vitesse) | `%if`, `%ifdef`, `-D NAME=value` | idem |
| une séquence récurrente de 3 à 20 lignes, avec un nom | `%macro` | [Macros d'instructions](#macros-dinstructions) |
| des boucles qui s'exécutent une fois, avant le démarrage du programme | `%rep` | [Répétition](#répétition) |
| des blocs `if` / `while` sans inventer d'étiquettes | `IF` ... `ENDIF` de `control.inc` | [Les bibliothèques fournies](#les-bibliothèques-fournies) |

> [!NOTE]
> Tout ceci est une **extension de v32as**. L'`assemble` officiel a `%define`,
> `%ifdef`, `%include`, `%error` et `%warning`, et rien de plus. Un programme qui
> utilise les extensions ne peut pas être compilé avec `--standard` (voir le
> [chapitre 16](16-advanced-features.fr.md#compatibilité-stricte----standard)). Le
> préprocesseur étendu s'exécute sur chaque fichier ; il n'y a rien à activer.

Le préprocesseur travaille ligne par ligne. Une *directive* est une ligne dont le
premier caractère non blanc est `%` ; tout le reste est du code et subit
l'expansion des macros, sauf à l'intérieur des chaînes, des littéraux caractères,
des commentaires et des nombres. Les noms de directives ne sont pas sensibles à la
casse ; les noms que vous définissez le sont (`FAST` et `fast` sont différents).

## Voir ce que fait le préprocesseur : -E -P et -D

Deux options transforment le préprocesseur en quelque chose qu'on peut observer.
`-E` affiche le source prétraité au lieu de l'assembler ; `-P` (avec `-E`) omet les
marqueurs `# LINE "FILE"`. `-D NAME[=VALUE]` définit un nom depuis la ligne de
commande (la valeur par défaut est 1), `-U NAME` en supprime un. Chaque bloc de
sortie de ce chapitre est la vraie sortie de `v32as -E -P` (raccourcie avec `...`,
et sans les lignes de commentaires des bibliothèques incluses). Quand une macro ne
fait pas ce que vous vouliez, `-E -P` est la première chose à lancer : il montre les
instructions que l'assembleur verra réellement. (C'est aussi ce que le `Make.sh`
généré lance avant l'optimiseur ; voir le
[chapitre 5](05-build-pipeline.fr.md#scripts-de-compilation-générés) et le
[chapitre 15](15-debugging.fr.md#lire-les-diagnostics).)

## Définitions et expressions

`%define NAME tokens` donne un nom à un morceau de texte, utilisé partout où le nom
apparaît ensuite dans le code. L'expansion a lieu là où le nom est **utilisé**, pas
là où il est défini (« liaison tardive »), et `%undef NAME` l'oublie. Pour les
nombres qui dépendent d'autres nombres, enveloppez le calcul dans `%eval(...)` :

```asm
%define SCREEN_W   640
%define PLAYER_W   16
%define MARGIN     8
%define MAX_X      %eval(SCREEN_W - PLAYER_W - MARGIN)
%define CENTER_X   %eval((SCREEN_W - PLAYER_W) / 2)
%define SQUARE(n)  %eval((n) * (n))          ; une définition à la manière d'une fonction

%assign next_id 10                           ; un compteur qui n'existe que pendant l'assemblage
%assign next_id next_id + 1
%assign next_id next_id + 1

%ifdef DEBUG
%define SPEED 1
%else
%define SPEED 4
%endif

%if SPEED > 2 && defined(MAX_X)
%define FAST 1
%endif

_main:
    mov   R0, MAX_X
    mov   R1, CENTER_X
    mov   R2, SQUARE(12)
    mov   R3, next_id
    mov   R4, SPEED
    mov   R6, %eval(1.0 / 4)                 ; les flottants marchent aussi
    mov   R7, %eval(7 / 2)                   ; division entière
    mov   R8, %eval(7 / 2.0)                 ; un opérande flottant donne une opération flottante
%ifdef FAST
    iadd  R0, SPEED
%endif
```

(C'est `examples/ch06-macros/demos/define.asm`, légèrement raccourci.) L'assembleur
voit :

```sh
$ v32as -E -P demos/define.asm
...
_main:
    mov   R0, 616
    mov   R1, 312
    mov   R2, 144
    mov   R3, 12
    mov   R4, 4
    mov   R6, 0.25
    mov   R7, 3
    mov   R8, 3.5
    iadd  R0, 4
```

et quand la ligne de commande choisit l'autre branche :

```sh
$ v32as -E -P -DDEBUG demos/define.asm
...
    mov   R4, 1
...
```

(`R0` n'est plus suivi de `iadd R0, 4` : `SPEED` vaut 1, `FAST` n'est jamais défini.)

À savoir :

* **`%eval(...)` est remplacé par la valeur** partout où il apparaît dans une ligne :
  dans un opérande, à l'intérieur de `[...]`, ou dans le corps d'un autre `%define`.
  Les expressions sont des entiers 32 bits et des flottants 32 bits, avec les
  opérateurs et les priorités du C (`+ - * / % << >> & | ^ ~ ! && || ?:`,
  comparaisons), `defined(NAME)`, et les fonctions
  `int() float() abs() min() max() floor() ceil() round()`. Diviser deux entiers
  donne une division entière ; écrivez donc `7/2.0` pour un résultat flottant.
  `floor()`, `ceil()` et `round()` renvoient des **entiers** (`round` arrondit les
  demis en s'éloignant de zéro, et un argument entier est renvoyé inchangé) ;
  `integer %eval(round(2.5 * 10))` n'a donc pas besoin de `int()` ;
  `float(round(x))` donne la forme flottante.
* **`%assign NAME expr` calcule tout de suite** ; `%define NAME expr` stockerait le
  texte et le calculerait à chaque utilisation. `%assign` est le bon outil pour les
  compteurs qui changent pendant la lecture du fichier (`%assign i i + 1` dans un
  `%rep`, voir plus bas).
* **La liaison tardive en action** : dans `demos/late.asm`

  ```asm
  %define COUNT   3
  %define LIMIT   COUNT          ; stocké sous forme du texte « COUNT »
  %xdefine FROZEN COUNT          ; développé tout de suite : stocké sous forme de « 3 »
  %undef  COUNT
  %define COUNT   5
  _main:
      mov   R0, LIMIT            ; LIMIT -> COUNT -> 5
      mov   R1, FROZEN           ; toujours 3
  ```

  donne `mov R0, 5` et `mov R1, 3`. `%xdefine` développe au moment de la définition.
* **Un opérande mémoire accepte un nombre ou `label + integer`, jamais une
  expression** : `mov R0, [BASE + 3]`, avec `BASE` un nombre défini par `%define`,
  est une erreur de syntaxe, mais `mov R0, [%eval(BASE + 3)]` est correct. Il en va
  de même pour `iadd R0, 5 * 4` : utilisez `%eval`. Vous écrirez souvent `%eval` ;
  c'est le prix d'un assembleur sans expressions.
* `%if` a besoin d'un nom défini : `%if FAST` alors que `FAST` n'a jamais été défini
  donne l'erreur `unknown name 'FAST' in expression`. Utilisez `%ifdef FAST` ou
  `%if defined(FAST)`.
* Un nom donné avec `-D` provoque aussi un avertissement si le fichier le redéfinit
  avec `%define` (le fichier l'emporte) ; `-D!NAME=VALUE` donne la priorité à la
  ligne de commande. C'est ainsi que `macros.asm` vous laisse choisir la vitesse :
  `%ifndef START_SPEED` / `%define START_SPEED 2` / `%endif`, puis
  `v32as -DSTART_SPEED=4 ...` la remplace sans avertissement.

> [!TIP]
> Mettez chaque nombre réglable dans un `%define` en haut du fichier, en MAJUSCULES,
> et dérivez le reste avec `%eval`. Changer la taille du joueur change alors en même
> temps les limites, les tests de collision et les positions d'apparition.

## Macros d'instructions

Un `%define` représente un morceau d'opérande. Une **macro d'instructions**
représente des instructions entières : invoquée comme une instruction, elle se
développe en les lignes de son corps, avec ses paramètres remplacés par le texte
des arguments. `demos/macro.asm` :

```asm
%include <v32as.inc>

; Une valeur par défaut, et une macro qui écrit les mêmes instructions à chaque fois :
%macro BOUND reg, lo=0, hi=255
    imax  reg, lo
    imin  reg, hi
%endmacro

; Tests d'opérandes : une macro, deux formes, et un vrai message en cas d'appel erroné.
%macro SETX x
  %ifreg x
    out   GPU_DrawingPointX, x
  %elifnum x
    mov   R0, x
    out   GPU_DrawingPointX, R0
  %else
    %error "SETX wants a register or a number"
  %endif
%endmacro

_main:
    BOUND R3
    BOUND R3, 8, 600
    BOUND R3, , 100
    SETX  R1
    SETX  320
```

```sh
$ v32as -E -P demos/macro.asm
...
_main:
    imax  R3, 0
    imin  R3, 255
    imax  R3, 8
    imin  R3, 600
    imax  R3, 0
    imin  R3, 100
    out   GPU_DrawingPointX, R1
    mov   R0, 320
    out   GPU_DrawingPointX, R0
...
```

Ce qu'il faut en retenir :

* Les **paramètres** sont nommés (`reg`, `lo=0`) ; `%1`, `%2` ... et `%0` (le nombre
  d'arguments) fonctionnent aussi. Une valeur par défaut rend un paramètre
  facultatif, et un argument vide prend la valeur par défaut (`BOUND R3, , 100`).
  `%macro NAME 1-3` fixe seulement le nombre d'arguments ; un dernier paramètre
  `rest...` prend tous les arguments restants.
* Les **tests d'opérandes** décident de ce qui est émis : `%ifreg`, `%ifnum`,
  `%ifstr`, `%iflabel`, `%ifport`, `%ifidn a, b`, `%ifempty`, chacun avec une
  négation en `n` (`%ifnreg`) et une forme `%elif...`. C'est le véritable avantage
  d'une macro sur une routine : **un seul nom qui s'adapte à ce que vous passez**.
  `DRAW R1, R2` et `DRAW 320, 180` fonctionnent tous les deux, car la macro de
  `hw.inc` demande `%ifreg` pour chaque argument. Une routine ne pourrait pas faire
  cela.
* **Les erreurs sont signalées là où vous les avez faites.** Les macros des
  bibliothèques fournies vérifient leurs opérandes et utilisent `%error` :

  ```sh
  $ v32as -DBAD=1 demos/errors.asm          # la ligne est   INC 5
  errors.asm:21: error: INC: the first operand must be a register
  errors.asm:21: note: in expansion of macro 'INC' (defined at .../lib/v32as.inc:21)
  $ v32as -DBAD=2 demos/errors.asm          # SETX GPU_Command : un port n'est ni l'un ni l'autre
  errors.asm:23: error: SETX wants a register or a number
  errors.asm:23: note: in expansion of macro 'SETX' (defined at errors.asm:5)
  ```

  Sans la vérification, `INC 5` se développerait en `iadd 5, 1` et le message
  d'erreur parlerait d'une erreur de syntaxe quelque part au milieu d'une expansion.
* Les **listes d'arguments variables** utilisent `%rotate` :
  `%rep %0` / `push %1` / `%rotate 1` / `%endrep` parcourt les arguments. C'est
  `PUSHALL` dans `v32as.inc` :

  ```asm
  ; PUSHALL R1, R2, R3  et  POPALL R1, R2, R3  se développent en (d'après demos/macro.asm) :
      push  R1
      push  R2
      push  R3
      pop   R3
      pop   R2
      pop   R1
  ```

  (`POPALL` prend la même liste et dépile dans l'ordre inverse ; la paire correspond
  donc toujours.)
* **Un nom de macro l'emporte sur une instruction de même nom.** v32as avertit quand
  vous le faites (`%pragma shadow NAME` le fait taire) ; nommez donc les macros en
  MAJUSCULES, comme le fait cette série, et les instructions en minuscules restent
  sans ambiguïté. Les noms de macros sont sensibles à la casse ; `%imacro` en crée
  une qui ne l'est pas.
* **Une macro cache les registres qu'elle utilise.** `BOUND` ci-dessus travaille
  sur le registre que vous lui donnez, mais `SETX 320` écrase discrètement R0.
  Dites-le dans un commentaire, comme le font les macros de `hw.inc` (« Uses R0 ») :
  rien d'autre ne le dira au lecteur. Voir la
  [convention pour les registres](04-assembly-essentials.fr.md#une-convention-pour-les-registres).

### Étiquettes dans une macro : %%name

Une macro qui contient une boucle ou un saut a besoin d'étiquettes, et une
étiquette ne peut être définie qu'une seule fois. `%%name` est une étiquette privée
à **une seule expansion** :

```asm
; Une étiquette qui n'appartient qu'à une seule expansion :
%macro WAIT_N reg, count
    mov   reg, count
%%again:
    wait
    isub  reg, 1
    jt    reg, %%again
%endmacro

    WAIT_N R2, 10
    WAIT_N R2, 20
```

```sh
$ v32as -E -P demos/macro.asm
...
    mov   R2, 10
__M6_again:
    wait
    isub  R2, 1
    jt    R2, __M6_again
    mov   R2, 20
__M7_again:
    wait
    isub  R2, 1
    jt    R2, __M7_again
...
```

Chaque expansion reçoit un numéro de série (`__M6_`, `__M7_`) ; la même macro peut
donc être utilisée cent fois. (`WAIT_N` est un jouet ; la bibliothèque a
`WAIT_FRAMES n`.)

## Étiquettes locales

Les routines d'un jeu répètent les mêmes noms de boucles : chaque routine a une
« boucle », un « fini ». Les nommer `_clear_row_loop`, `_clear_col_loop` à la main
est fastidieux et source d'erreurs. Un nom qui commence par un point, écrit après
une étiquette globale, appartient à cette étiquette :

```asm
_clear_row:                     ; R0 = première adresse, R1 = nombre, R2 = valeur
.loop:
    mov   [R0], R2
    iadd  R0, 1
    isub  R1, 1
    jt    R1, .loop
    ret

_clear_col:                     ; la même chose, le long d'une colonne de 640 mots
.loop:                          ; encore le même nom : il appartient à _clear_col
    mov   [R0], R2
    iadd  R0, 640
    isub  R1, 1
    jt    R1, .loop
    ret
```

```sh
$ v32as -E -P demos/local.asm
; local.asm: étiquettes .local (une démo pour -E -P)
_clear_row:                     ; R0 = première adresse, R1 = nombre, R2 = valeur
_clear_row__loop:
    mov   [R0], R2
    iadd  R0, 1
    isub  R1, 1
    jt    R1, _clear_row__loop
    ret
...
```

`.loop` n'est rien d'autre que `<last global label>__loop` (la dernière étiquette globale, suivie de `__loop`).
(`v32as -E --keep-locals` laisse `.loop` tel qu'écrit ; cela sert à passer la sortie
à `v32opt`, [chapitre 5](05-build-pipeline.fr.md#scripts-de-compilation-générés).) Une
étiquette locale ne peut être désignée par son nom court que depuis sa routine ;
ailleurs, utilisez le nom long (`jmp _clear_row__loop`). Les flottants n'entrent pas
en conflit : un flottant a besoin de chiffres des deux côtés du point (`0.5`). Les
chapitres suivants utilisent des `.labels` dans les routines et des `_prefixed_names`
pour les étiquettes vers lesquelles saute d'autre code.

## Répétition

`%rep count` ... `%endrep` répète son corps au moment de l'assemblage (jusqu'à un
million de fois) ; `%@` est le numéro d'itération, **en comptant à partir de 1**, et
`%exitrep` sort plus tôt. Le corps peut contenir des instructions, des lignes de
données, des `%assign`, des `%if` et des appels de macros. `demos/rep.asm` :

```asm
; 1. répéter des instructions : mettre à zéro quatre variables consécutives sans boucle
_main:
    mov   R0, 0
%rep 4
    mov   [%@], R0              ; %@ est le numéro d'itération : 1, 2, 3, 4
%endrep

; 2. répéter des données : une table de carrés, calculée pendant l'assemblage
_squares:
%assign i 0
%rep 8
    integer %eval(i * i)
%assign i i + 1
%endrep

; 3. sortir plus tôt
%assign n 1
%rep 100
%if n * n > 50
    %exitrep
%endif
%assign n n + 1
%endrep
    mov   R0, n                 ; le premier n dont le carré dépasse 50

; 4. une étiquette privée (%%name) est nouvelle à chaque itération d'un %rep
%rep 2
    mov   R1, 3
%%spin:
    isub  R1, 1
    jt    R1, %%spin
%endrep
```

```sh
$ v32as -E -P demos/rep.asm
...
_main:
    mov   R0, 0
    mov   [1], R0              ; %@ est le numéro d'itération : 1, 2, 3, 4
    mov   [2], R0              ; ...
    mov   [3], R0
    mov   [4], R0
_squares:
    integer 0
    integer 1
    integer 4
    integer 9
    integer 16
    integer 25
    integer 36
    integer 49
    mov   R0, 8                 ; le premier n dont le carré dépasse 50
    mov   R1, 3
__M21_spin:
    isub  R1, 1
    jt    R1, __M21_spin
    mov   R1, 3
__M22_spin:
    isub  R1, 1
    jt    R1, __M22_spin
```

(Le commentaire des lignes `mov` déroulées est répété dans la vraie sortie ; il est
abrégé ici.)

Quand `%rep` est-il le bon outil ?

* Les **tables de correspondance** (sinus, carrés, une palette) : le programme
  contient les nombres, et la table ne coûte rien à l'exécution. Le
  [chapitre 14](14-data-tilemaps-and-saves.fr.md#des-tables-générées) construit une table
  de sinus de cette façon.
* Le **code déroulé**, là où une boucle aurait besoin d'un registre compteur et
  d'un pointeur : `macros.asm` dessine huit échantillons de couleur avec huit
  instructions `FILL` générées par un seul `%rep SWATCH_N`, chacune avec son propre
  x calculé. Le [chapitre 8](08-graphics.fr.md#définir-de-nombreuses-régions) définit une grille
  de régions de texture de la même manière.
* Pas pour de grandes quantités de code : `%rep 1000` d'un corps de 10 lignes, ce
  sont 10 000 instructions de ROM *et* 10 000 cycles à chaque exécution. Une vraie
  boucle est petite et tout aussi rapide par élément.

Une `%%label` dans un `%rep` qui se trouve *hors* de toute macro est nouvelle à
chaque itération, comme dans le cas 4. À l'intérieur d'une macro, elle appartient à
l'expansion de la macro ; une boucle dans une macro qui a besoin d'une étiquette par
itération écrit donc `%%name_%@`.

## Les bibliothèques fournies

v32as est livré avec deux bibliothèques de macros, trouvées par `%include <name>` sans option `-I` dans un
v32as installé ou décompressé (voir le [chapitre 2](02-installing.fr.md) ; depuis une copie des sources, ajoutez `-I lib`).
Les deux commencent par `%includeonce` ; en inclure une deux fois est donc sans danger.

**`v32as.inc`** (`man v32as-inc`) : `INC reg[, n]`, `DEC reg[, n]`, `ZERO reg, ...`,
`NEG reg`, `CLAMP reg, lo, hi`, `SWAP a, b` (utilise la pile), `PUSHALL r, ...`,
`POPALL r, ...` et `WAIT_FRAMES [n]`. Chacune vérifie que ses opérandes sont des registres.
Elles évitent de la frappe et rendent l'intention visible : `CLAMP R0, 0, 616` est plus clair que la
paire `imax`/`imin` en laquelle il se développe.

**`control.inc`** (`man v32as-control`) : `IF reg` / `ELSE` / `ENDIF` et `WHILE reg` / `ENDWHILE`.
La condition est un registre comparé à zéro ; une comparaison est d'abord calculée dans un registre
(`igt R0, 0` puis `IF R0`). Elles s'imbriquent. `demos/control.asm` :

```asm
%include <control.inc>

_main:
    mov   R1, 3
    WHILE R1
        in    R0, INP_GamepadLeft
        igt   R0, 0
        IF    R0
            isub  R2, 1
        ELSE
            IF    R3
                iadd  R2, 1
            ENDIF
        ENDIF
        isub  R1, 1
    ENDWHILE
    ret
```

```sh
$ v32as -E -P demos/control.asm
...
_main:
    mov   R1, 3
__C1_top:
    jf    R1, __C1_end
        in    R0, INP_GamepadLeft
        igt   R0, 0
    jf    R0, __C2_else
            isub  R2, 1
    jmp   __C2_end
__C2_else:
    jf    R3, __C3_else
                iadd  R2, 1
__C3_else:
__C2_end:
        isub  R1, 1
    jmp   __C1_top
__C1_end:
    ret
```

Rien de magique : des `jf`, des `jmp`, et des étiquettes différentes pour chaque bloc. Chaque `IF` /
`WHILE` ouvre un **contexte** (`%push if`), `ELSE` le renomme (`%repl else`) et `ENDIF` /
`ENDWHILE` le ferme (`%pop`). Un nom écrit `%$else` est privé au contexte le plus intérieur,
et c'est ainsi que `IF` et `ENDIF`, deux macros différentes, s'accordent sur une étiquette. C'est
tout le mécanisme ; vous pouvez écrire vos propres macros structurées (`REPEAT` / `UNTIL`,
`SWITCH`) de la même façon en lisant `control.inc`, qui fait 67 lignes. Un `ENDIF` mal apparié
ou manquant est signalé :

```sh
$ v32as -DBAD=3 demos/errors.asm          # ENDIF sans IF ouvert
demos/errors.asm:26: error: ENDIF without a matching IF
demos/errors.asm:26: note: in expansion of macro 'ENDIF' (defined at .../lib/control.inc:38)
$ v32as -DBAD=4 demos/errors.asm          # IF jamais fermé
demos/errors.asm:31: error: unterminated %push context 'if' (no matching %pop before end of file)
```

> [!NOTE]
> `IF` génère `jf` + des étiquettes, exactement ce que vous écririez. Il coûte les mêmes cycles que
> du code écrit à la main, sans rien perdre en lisibilité. Ce qu'il ne fait **pas**, c'est la comparaison :
> `IF R0` compare un registre à zéro. Pour la boucle de la section suivante, vous écrivez quand même
> `ilt R0, N` d'abord. C'est honnête, et cela garde visible le coût de chaque ligne.

## Une bibliothèque de jeu

Chaque programme des chapitres 6 à 14 commence par les trois mêmes lignes, et se termine par deux
autres :

```asm
%include "../lib/hw.inc"          ; en premier : noms et macros, pas de code
...
%include "../lib/text.asm"        ; en dernier : les routines
%include "../lib/draw.asm"
```

Les trois fichiers sont dans [`examples/lib/`](examples/lib/README.fr.md). Ils sont une réponse concrète à une
question de conception à laquelle tout programmeur en assembleur est confronté : **qu'est-ce qui va
dans une macro et qu'est-ce qui va dans une routine ?** Lisez-les en parallèle avec ce tableau.

| | Macro (`hw.inc`) | Routine (`text.asm`, `draw.asm`) |
|---|---|---|
| Taille du code | recopiée à chaque utilisation | une seule fois |
| Coût par utilisation | exactement le corps | le corps **plus** `call`, `ret` et les `push` / `pop` qui protègent les registres |
| Arguments | du texte : nombres, registres, noms, tout mélange ; vérifiés à l'assemblage | des registres, dans un ordre fixe |
| Accès | n'importe où, aucun registre nécessaire | `call _name`, à un endroit fixe de la ROM |
| Idéal pour | 2 à 15 instructions : écritures de ports, une comparaison | les boucles, tout ce qui dépasse ~20 instructions, tout ce qui est appelé depuis de nombreux endroits |

### hw.inc : des noms et de petites macros

`hw.inc` ne contient **aucun code**. Il commence par `%includeonce`, puis définit par `%define` les tailles
de l'écran et de la police (`SCREEN_W`, `CHAR_W`, `REGION_PIXEL`), les couleurs (`COLOR_RED` = `0xFF0000FF`,
`0xAABBGGRR`), et quelques macros qui sont chacune une courte séquence d'écritures de ports :

```asm
%macro DRAW 2
  %ifreg %1
    out   GPU_DrawingPointX, %1
  %else
    mov   R0, %1
    out   GPU_DrawingPointX, R0
  %endif
  ...                                      ; la même chose pour y
    out   GPU_Command, GPUCommand_DrawRegion
%endmacro
```

Pour un registre, la macro écrit directement sur le port ; pour un nombre, elle passe par R0 (c'est
pourquoi son en-tête dit « Uses R0 only when one is a number »). `out port, number` s'assemblerait aussi ;
c'est donc un choix de style de cette bibliothèque ; la technique à remarquer est `%ifreg` : une macro,
deux formes d'opérandes, choisies pendant l'assemblage. Ce que voit l'assembleur pour `demos/lib.asm` :

```asm
%include "../../lib/hw.inc"

_main:
    SELECT_TEXTURE BIOS_TEXTURE
    SELECT_REGION  'A'
    DRAW  R1, R2
    DRAW  320, 180
    HELD  R3, INP_GamepadLeft
    DEFINE_REGION 1, 0, 0, 31, 31, 16, 16
```

```sh
$ v32as -E -P demos/lib.asm
...
_main:
    mov   R0, -1
    out   GPU_SelectedTexture, R0
    mov   R0, 'A'
    out   GPU_SelectedRegion, R0
    out   GPU_DrawingPointX, R1
    out   GPU_DrawingPointY, R2
    out   GPU_Command, GPUCommand_DrawRegion
    mov   R0, 320
    out   GPU_DrawingPointX, R0
    mov   R0, 180
    out   GPU_DrawingPointY, R0
    out   GPU_Command, GPUCommand_DrawRegion
    in    R3, INP_GamepadLeft
    igt   R3, 0
    mov   R0, 1
    out   GPU_SelectedRegion, R0
    ...
```

Mesuré, avec le listing de l'assembleur lui-même (`-T`) et en comptant les mots : `DRAW R1, R2` fait
4 mots (3 instructions), `DRAW 320, 180` en fait 8, `SELECT_TEXTURE 0` et `HELD` 3 chacun,
`CLEAR COLOR_BLUE` 5, et `DEFINE_REGION` avec ses sept valeurs 21 mots
et 14 cycles. Une routine qui ferait la même chose pour sept arguments dépenserait un `mov` par argument
pour les mettre dans des registres, *plus* le `call` : davantage, pas moins. C'est l'argument en faveur des
macros : **pour une poignée d'écritures de ports, le surcoût de l'appel dépasse le corps**. Et la ROM ne
manque pas : le programme d'une cartouche peut faire 128 millions de mots.

Deux autres macros de ce fichier, `HELD` et `PRESSED` (chapitre [9](09-input.fr.md)), sont un `in` et une
comparaison qui laissent 0 ou 1 dans un registre :

```asm
%macro HELD 2
    in    %1, %2
    igt   %1, 0
%endmacro
```

### text.asm et draw.asm : des routines

`text.asm` affiche des chaînes et des entiers avec la police du BIOS ; `draw.asm` remplit des rectangles.
Ce sont des routines parce qu'elles contiennent des boucles et qu'elles sont grosses : `text.asm` s'assemble
en 106 mots (mesuré), `draw.asm` en 32. À 100 mots par utilisation sous forme de macro, dix utilisations
feraient un kilo-mot de ROM et, surtout, dix endroits où corriger un bogue. Chaque routine suit la
convention du chapitre 4 : arguments dans R0, R1, R2 ..., un résultat dans R0, **tous les autres registres
préservés** (chaque routine empile avec `push` ce qu'elle utilise et le dépile avec `pop` avant `ret`), et
un commentaire d'en-tête qui le dit :

```asm
; _print_string : dessine la chaîne terminée par 0 située à [R2], coin supérieur gauche en (R0, R1)
; renvoie R0 = le x juste après le dernier caractère
_print_string:
    push  R2
    push  R3
    mov   R3, -1
    out   GPU_SelectedTexture, R3       ; la texture du BIOS contient la police
    out   GPU_DrawingPointY, R1
_print_string_loop:
    mov   R3, [R2]                      ; le caractère suivant
    jf    R3, _print_string_done        ; 0 termine la chaîne
    out   GPU_SelectedRegion, R3        ; police du BIOS : numéro de région = code du caractère
    out   GPU_DrawingPointX, R0
    out   GPU_Command, GPUCommand_DrawRegion
    iadd  R0, 10                        ; chaque caractère fait 10 pixels de large
    iadd  R2, 1                         ; mot suivant = caractère suivant
    jmp   _print_string_loop
_print_string_done:
    pop   R3
    pop   R2
    ret
```

(`_print_int`, montré en entier dans le fichier, découpe un nombre en chiffres par des `idiv` / `imod`
répétés par 10, les empile, puis les dépile dans l'ordre de lecture : la pile les inverse gratuitement.)
La règle propre à la bibliothèque mérite d'être copiée : une routine dit ce qu'elle **laisse modifié**.
`text.asm` laisse la texture du BIOS sélectionnée, `draw.asm` laisse la texture du BIOS, une échelle de
1.0 et une couleur de multiplication blanche. Si l'appelant dépendait d'un autre état, il doit le
rétablir, et c'est exactement pourquoi `macros.asm` termine sa macro `FILL` sans s'en soucier et que
les programmes du chapitre 8 resélectionnent leur texture après chaque appel de texte.

`draw.asm` est aussi une jolie étude de cas du motif « macro devant une routine ». La
routine prend cinq registres ; la macro `FILL x, y, w, h, color` de `macros.asm` n'est rien
d'autre que cinq `mov` et un `call`, si bien que l'appel peut passer des nombres :

```asm
%macro FILL 5
    mov   R0, %1
    mov   R1, %2
    mov   R2, %3
    mov   R3, %4
    mov   R4, %5
    call  _fill_rect
%endmacro
```

Les arguments qui sont des registres ne doivent pas être R0 à R4 (ils sont chargés dans l'ordre, donc un
argument dans R0 est écrasé avant d'être utilisé) : encore une chose à mettre dans le commentaire.

### Inclure en haut, inclure à la fin

Le processeur démarre au **premier mot du programme**. `hw.inc` n'émet aucun mot ; il peut donc venir
en premier. `text.asm` est plein de code ; inclus avant `_main`, il vient en premier dans la ROM, et le
processeur commence à exécuter `_print_string` avec n'importe quoi dans les registres. `demos/top.asm`
fait exactement cela (l'inclusion est dans le mauvais ordre) ; `demos/end.asm` est le même programme avec
l'inclusion à la fin :

```sh
$ v32as --symbols top.sym demos/top.asm -o top.vbin && grep _main top.sym
0x20000065,_main,F
$ v32as --symbols end.sym demos/end.asm -o end.vbin && grep _main end.sym
0x20000000,_main,F
```

`_main` doit être à `0x20000000`, le premier mot de la cartouche. Dans `top.asm`, il se trouve
au mot 0x65, derrière la bibliothèque ; le programme exécute d'abord le code de la bibliothèque, n'atteint
jamais `_main`, et l'exécuteur officiel (`v32orun`) signale `STATUS HALT` à la trame 250 : la
cartouche s'est arrêtée et rien n'a été dessiné. Le remède n'est pas de s'en souvenir ; c'est une convention :

* **En haut** : les noms, les `%define` et les macros (ils n'émettent rien) : `hw.inc`, `v32as.inc`,
  `control.inc`.
* **À la fin** : les fichiers avec des étiquettes et des instructions : `text.asm`, `draw.asm`.
* Si une bibliothèque doit être incluse au milieu, commencez le programme par `jmp _main` (une seule
  instruction), pour que le premier mot soit un saut par-dessus.

`%include "file"` cherche d'abord dans le répertoire du fichier qui inclut ; `"../lib/hw.inc"` fonctionne
donc depuis `examples/ch06-macros/` sans option ; `%include <name>` cherche dans les répertoires `-I` et
dans le répertoire de bibliothèques installé. `%includeonce` en haut d'un fichier fait d'un second
`%include` de celui-ci une opération sans effet, ce qui compte quand deux de vos propres fichiers
incluent tous deux `hw.inc`.

## Assembler le tout

[`examples/ch06-macros/macros.asm`](examples/ch06-macros/macros.asm) est un petit programme interactif
construit à partir de ce chapitre. Déplacez le carré avec la croix directionnelle ; maintenez **A** pour
aller trois fois plus vite ; **Start** quitte la boucle.

```sh
$ cd examples/ch06-macros
$ v32as --build-scripts -o obj/macros.vbin macros.asm && ./Make.sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=700 --screenshot-at=150 \
         --screenshot-file=shot-%d.png --input='Right@10-60,Down@20-50,A@70-100,Right@70-100' \
         bin/macros.v32
```

![le carré, les huit échantillons de couleur et le compteur de trames](images/ch06-macros.png)

Ce qu'il illustre, dans l'ordre du chapitre :

* **Des constantes avec calcul** : `LIMIT_X` vaut `%eval(SCREEN_W - PLAYER_SIZE)`,
  `FAST_SPEED` vaut `%eval(START_SPEED * 3)`, et `START_SPEED` peut être fixé avec `-DSTART_SPEED=4`.
* **Une macro d'instructions, utilisée deux fois** : `AXIS var, minus_port, plus_port, limit` déplace une
  variable de la vitesse contenue dans R2 vers le bouton pressé, puis la borne. Son expansion pour l'axe x
  (la vraie sortie `-E -P`) :

  ```asm
      mov   R0, [0x00]
      in    R1, INP_GamepadLeft
      igt   R1, 0
      jf    R1, __C3_else
          isub  R0, R2
  __C3_else:
      in    R1, INP_GamepadRight
      igt   R1, 0
      jf    R1, __C4_else
          iadd  R0, R2
  __C4_else:
      imax  R0, 0
      imin  R0, 616
      mov   [0x00], R0
  ```

  Le corps de la macro utilisait `HELD`, `IF` / `ENDIF` et `CLAMP` ; le préprocesseur les a tous
  développés. `616` est `LIMIT_X` une fois calculé ; `[0x00]` est `PLAYER_X`.
* **`%rep` pour dérouler** : les huit échantillons sont un `%rep SWATCH_N` autour d'un seul `FILL`, avec
  `%eval((%@ - 1) * SWATCH_W + 4)` pour le x et `[_swatch_colors + %eval(%@ - 1)]`
  pour la couleur, ce qui devient huit blocs comme `mov R4, [_swatch_colors + 3]`.
* **Une boucle structurée** : la boucle de trame est `WHILE R10` ... `ENDWHILE`, et **Start** met R10 à
  zéro avec `ZERO R10`, ce qui termine la boucle et tombe sur l'écran « arrêté ».
* **L'organisation de la bibliothèque** : `hw.inc`, `v32as.inc` et `control.inc` en haut ; `text.asm` et
  `draw.asm` à la fin.

Lancé avec l'entrée ci-dessus : le carré se déplace vers la zone du bord droit, le compteur de trames
indique 151 à la trame 150 (la première trame exécutée par la cartouche est la trame 0), et Start à
la trame 170 affiche l'écran « arrêté ».

Quelques idées à essayer :

* Lancez `v32as -E -P macros.asm` et trouvez les étiquettes `__C1_top` ... `__C7_else` : le préprocesseur
  génère pour vous chaque branche des blocs `IF` / `WHILE`.
* Ajoutez une macro `BOUNCE` dans le style d'`AXIS`, qui inverse une vitesse contre un mur, en utilisant
  `%ifnreg` pour vérifier que son premier argument est un registre.
* Écrivez `REPEAT` / `UNTIL` dans le style de `control.inc` (un `%push repeat` qui définit `%$top`).

---

← [5. La chaîne de compilation](05-build-pipeline.fr.md) · [Index](README.fr.md) · [7. Boucle de jeu et gestion du temps](07-game-loop-and-timing.fr.md) →
