[English](05-basic-on-vircon32.md) | [Español](05-basic-on-vircon32.es.md) | **Français**

# 5. Le BASIC sur Vircon32

Ce chapitre présente le BASIC dont vous aurez besoin pour le reste de la série, ainsi que les points où V32BASIC diffère de QBasic 1.1 parce qu'il s'exécute sur une console 32 bits et qu'il est compilé en passant par le C. Si vous connaissez QBasic, lisez les sections signalées comme des différences et survolez le reste. Tout ce qui figure ici se trouve dans un seul programme, [examples/ch05-language/tour.bas](examples/ch05-language/tour.bas), qui affiche ce qu'il constate ; sa sortie est donnée à la [fin](#le-programme-de-visite).

La référence complète, instruction par instruction, est `docs/USAGE.md` dans le paquet V32BASIC.

## Sommaire

- [Les parties d'un programme](#les-parties-dun-programme)
- [Types](#types)
  - [Entiers 32 bits](#entiers-32-bits)
  - [Flottants](#flottants)
  - [Choisir les types : DEFINT et suffixes](#choisir-les-types--defint-et-suffixes)
  - [Constantes](#constantes)
- [Arithmétique et arrondi](#arithmétique-et-arrondi)
- [Vrai, faux et les opérateurs logiques](#vrai-faux-et-les-opérateurs-logiques)
- [Chaînes](#chaînes)
  - [Des chaînes sans ramasse-miettes](#des-chaînes-sans-ramasse-miettes)
- [Tableaux](#tableaux)
- [Enregistrements](#enregistrements)
- [Procédures](#procédures)
  - [Arguments par référence](#arguments-par-référence)
  - [Voir les variables de niveau module](#voir-les-variables-de-niveau-module)
- [Structures de contrôle](#structures-de-contrôle)
- [L'écran texte](#lécran-texte)
- [Erreurs d'exécution](#erreurs-dexécution)
- [Différences avec QBasic](#différences-avec-qbasic)
- [Le programme de visite](#le-programme-de-visite)

## Les parties d'un programme

- Le **code de niveau module** est tout ce qui se trouve hors d'un `SUB` ou d'une `FUNCTION`. Il s'exécute en premier, depuis le haut, et le programme se termine quand il atteint sa fin, `END`, `STOP` ou `SYSTEM`.
- Les **`SUB` et `FUNCTION`** peuvent être écrites n'importe où (l'éditeur de QBasic les déplaçait à la fin ; V32BASIC ne s'en soucie pas) et appelées avant ou après leur définition. Les lignes `DECLARE` sont acceptées et ignorées.
- Les **étiquettes** sont des numéros de ligne (`10 PRINT`) ou des noms suivis de deux-points en début de ligne (`Three:`). Les deux fonctionnent avec `GOTO`, `GOSUB` et `RESTORE`. Les étiquettes d'une procédure lui appartiennent.
- La **casse** ne compte ni pour les mots-clés ni pour les noms. `'` et `REM` commencent un commentaire, `:` sépare des instructions sur une même ligne, et `_` en fin de ligne la prolonge sur la suivante.
- **Les mots-clés d'instructions ne peuvent pas servir de noms.** La plupart sont ceux de QBasic, mais la console en ajoute : une variable ou un paramètre ne peut pas s'appeler `sprite`, puisque `SPRITE` est une instruction. Le traducteur affiche `expected a parameter name` ou un message similaire à la ligne concernée.

## Types

| Suffixe | `AS` | En V32BASIC | En QBasic |
|---|---|---|---|
| `%` | `INTEGER` | entier 32 bits | 16 bits |
| `&` | `LONG` | entier 32 bits | 32 bits |
| `!` | `SINGLE` | flottant 32 bits | 32 bits |
| `#` | `DOUBLE` | flottant 32 bits | 64 bits |
| `$` | `STRING` | longueur quelconque | jusqu'à 32767 |

### Entiers 32 bits

Les entiers de la console font 32 bits : INTEGER et LONG sont donc le même type, de -2147483648 à 2147483647. `32767 + 1` vaut `32768`, et non l'`Overflow` de QBasic. Rien ne signale jamais un dépassement : un résultat qui ne tient pas reboucle, comme en C. `300000 * 10000` affiche `-1294967296`.

Les programmes écrits pour QBasic qui comptent sur un INTEGER de 16 bits (masquage avec `&HFFFF`, ou dépassement attendu) demandent de l'attention ; pour tout le reste, il y a simplement plus de place.

### Flottants

SINGLE et DOUBLE sont tous deux le flottant 32 bits de la console, soit environ 7 chiffres significatifs. Un programme qui déclare `AS DOUBLE` se compile et s'exécute, en simple précision. Les nombres s'affichent avec 7 chiffres significatifs.

### Choisir les types : DEFINT et suffixes

Un nom sans suffixe est un SINGLE, sauf si une ligne `DEFtype` en décide autrement, comme en QBasic :

```basic
DEFINT A-Z                  ' tout nom sans suffixe est un INTEGER
DEFINT I-N                  ' seulement les noms qui commencent par I à N
DIM speed AS SINGLE         ' un nom déclaré garde son type déclaré
x! = 1.5                    ' un suffixe l'emporte toujours
```

Pour les jeux, les entiers sont le bon choix par défaut. Les positions sur un écran de 640 x 360 sont des nombres entiers, l'arithmétique entière coûte moins cher que l'arithmétique flottante sur ce CPU, et un entier n'accumule jamais d'erreurs d'arrondi. Le Snake du [chapitre 11](11-tutorial-snake.fr.md) est en `DEFINT A-Z` et ne contient pas une seule fraction. Pong et le scroller gardent leurs positions et leurs vitesses en SINGLE, parce qu'une balle qui se déplace en biais de 5 pixels par trame a besoin de fractions ; leurs compteurs de boucle et leurs indicateurs restent des entiers.

### Constantes

```basic
CONST SPEED = 4, MAXX = 520
CONST HALFPI! = 1.5707963           ' une constante flottante : donnez-lui le suffixe !
CONST SAVEFILE$ = "SCORES1"
CONST MAXLEN = GRIDW * GRIDH        ' des expressions d'autres constantes
CONST SHEET = TEXTURE("assets/pong.png")   ' les fonctions de la console fixées à la traduction sont aussi des constantes
```

Une `CONST` est visible partout, y compris dans les procédures, et ne coûte rien à l'exécution : elle est écrite dans le C sous forme de sa valeur.

## Arithmétique et arrondi

| Opérateur ou fonction | Résultat |
|---|---|
| `/` | toujours un flottant : `7 / 2` vaut `3.5` |
| `\` | division entière : `7 \ 2` vaut `3`. Ses opérandes sont d'abord **arrondis** à des entiers, comme en QBasic : `7.5 \ 2` vaut `8 \ 2`, soit `4` |
| `MOD` | le reste, avec le signe du membre de gauche : `-7 MOD 2` vaut `-1` |
| `^` | un flottant |
| `CINT(x)` | l'entier le plus proche, **les demis vers le pair** : `CINT(2.5)` vaut `2`, `CINT(3.5)` vaut `4` |
| `FIX(x)` | coupe la partie fractionnaire : `FIX(-2.7)` vaut `-2` |
| `INT(x)` | l'entier inférieur ou égal : `INT(-2.7)` vaut `-3` |

Stocker un flottant dans une variable entière l'arrondit comme le fait `CINT`, comme en QBasic. Deux conséquences surprennent les programmeurs C :

- `n = 2.5` stocke `2`, et `n = 3.5` stocke `4`.
- `x! \ TILE`, avec un flottant `x!`, arrondit d'abord `x!` : `39.6 \ 40` vaut `1`, et non `0`. Quand vous voulez la troncature du C, ce qui est le cas quand vous convertissez une position en case d'une carte, écrivez `FIX(x!) \ TILE`. Le scroller le fait partout où il consulte une tuile ([chapitre 12](12-tutorial-scroller.fr.md#la-carte-de-tuiles)).

## Vrai, faux et les opérateurs logiques

Une comparaison vaut **-1** quand elle est vraie et **0** quand elle est fausse. `IF` considère toute valeur non nulle comme vraie.

`AND`, `OR`, `XOR`, `NOT`, `EQV` et `IMP` agissent sur les bits des entiers : ce ne sont donc des opérateurs logiques que sur -1 et 0. `NOT 0` vaut `-1`, mais `NOT 1` vaut `-2`, qui est aussi « vrai ». Stockez les indicateurs sous la forme -1 et 0, jamais 1, et `NOT flag` fonctionnera toujours :

```basic
dead = -1                       ' et non 1
IF NOT dead THEN ...
bot = menu = 1                  ' une comparaison stockée comme indicateur : -1 ou 0
```

## Chaînes

Les chaînes ont une longueur quelconque (dans la limite de la mémoire). Les fonctions de QBasic sont là : `LEN`, `LEFT$`, `RIGHT$`, `MID$`, `INSTR`, `UCASE$`, `LCASE$`, `LTRIM$`, `RTRIM$`, `SPACE$`, `STRING$`, `STR$`, `VAL`, `CHR$`, `ASC`, `HEX$`, `OCT$` ; ainsi que l'instruction `MID$(s$, start, n) = t$`, qui écrase des caractères sur place.

Une fonction est étendue : **`ASC(s$, n)`** donne le code du n-ième caractère, sans créer d'abord une chaîne d'un caractère. `ASC(s$, n)` fait ce que fait `ASC(MID$(s$, n, 1))`, pour une fraction du coût, ce qui compte quand une boucle lit toute une carte caractère par caractère ([chapitre 12](12-tutorial-scroller.fr.md#charger-un-niveau)).

```basic
s$ = "Vircon32"
PRINT LEFT$(s$, 3); "|"; MID$(s$, 4, 3); "|"; RIGHT$(s$, 2); "|"; LEN(s$); ASC(s$, 2); INSTR(s$, "32")
' Vir|con|32| 8  105  7
```

### Des chaînes sans ramasse-miettes

QBasic déplace les chaînes et ramasse les miettes. La console n'a pas le temps pour cela, et V32BASIC s'en passe :

- **Chaque variable chaîne possède un tampon**, obtenu par le `malloc` de la bibliothèque C. Une nouvelle valeur qui tient va dans le même tampon ; une valeur plus longue reçoit un nouveau tampon et l'ancien est libéré aussitôt.
- **Les chaînes temporaires**, les morceaux que construit une expression comme `"SCORE" + STR$(score)`, vont dans une zone de travail vidée au début de chaque instruction qui l'utilise. Une boucle qui construit des chaînes à chaque trame ne fuit pas.

La zone de travail fait 16384 mots par défaut. Une instruction dont les morceaux ne tiennent pas arrête le programme avec `Out of string space` ; `--tmp-words=N` agrandit la zone.

Le modèle de coût est simple : une expression de chaîne coûte environ un mot copié par caractère, plus un appel par morceau. Dessiner `"SCORE" + STR$(score)` une fois par trame ne coûte rien. Construire une chaîne de 900 caractères à coups d'appels à `MID$` dans une boucle représente plusieurs milliers d'appels, soit une bonne partie d'une trame ; lisez plutôt les caractères avec `ASC(s$, n)`.

## Tableaux

```basic
DIM names$(2)                       ' 0 TO 2 : trois éléments
DIM grid(1 TO 3, 1 TO 3)            ' bornes quelconques, jusqu'à 8 dimensions
DIM SHARED cellX(MAXLEN - 1)        ' visible dans toutes les procédures
REDIM grid(1 TO 4, 1 TO 4)          ' nouvelle taille ; le contenu est effacé
ERASE names$                        ' le libère
PRINT LBOUND(grid, 2); UBOUND(grid, 2)
```

Un tableau utilisé sans `DIM` va de 0 (ou 1, après `OPTION BASE 1`) à 10 dans chaque dimension, comme en QBasic. Un nom et un tableau du même nom sont des choses différentes : `a` et `a()` peuvent coexister.

Les indices sont vérifiés par défaut : `a(11)` dans un tableau de 0 à 10 arrête le programme avec `Subscript out of range`. `--no-bounds-check` supprime les vérifications pour gagner en vitesse ([chapitre 4](04-the-build-pipeline.fr.md#les-options-de-v32basic)).

## Enregistrements

Un `TYPE` contient des nombres et d'autres enregistrements (pas de chaînes) :

```basic
TYPE BallT
    x AS SINGLE
    y AS SINGLE
    vx AS SINGLE
    vy AS SINGLE
    speed AS SINGLE
    hits AS INTEGER
END TYPE

DIM SHARED ball AS BallT
DIM SHARED drones(11) AS DroneT     ' un tableau d'enregistrements
ball.x = MIDX
drones(i).alive = -1
```

Chaque champ a besoin de son type `AS`. Les enregistrements sont la façon dont les jeux conservent leurs objets : une balle, deux raquettes, une réserve de douze drones ([chapitre 12](12-tutorial-scroller.fr.md#des-réserves-denregistrements)).

## Procédures

```basic
SUB MovePaddle (i)                          ' appelée par MovePaddle 0 ou CALL MovePaddle(0)
FUNCTION Clamp! (value!, low!, high!)       ' le résultat est affecté au nom de la fonction
    IF value! < low! THEN Clamp! = low! ELSE Clamp! = value!
END FUNCTION
SUB Explode (x AS SINGLE, y AS SINGLE)      ' AS dans une liste de paramètres
SUB Bump (arr(), BYVAL n)                   ' un tableau entier ; un paramètre passé par valeur
DEF FNsq (x) = x * x                        ' l'ancienne fonction sur une ligne
```

`EXIT SUB` et `EXIT FUNCTION` permettent de sortir plus tôt. Les variables créées dans une procédure sont locales et démarrent à 0 (ou "") à chaque appel, si bien que la récursion fonctionne :

```basic
FUNCTION Factorial& (n)             ' récursion : chaque appel a son propre n
    IF n <= 1 THEN Factorial& = 1 ELSE Factorial& = n * Factorial&(n - 1)
END FUNCTION
```

### Arguments par référence

Comme en QBasic, une variable passée à une procédure l'est **par référence** : si la procédure modifie son paramètre, la variable de l'appelant change. C'est ainsi qu'une procédure renvoie plus d'une valeur :

```basic
' la case située à un pas de (x, y) dans la direction d, placée dans (nx, ny)
SUB CellAhead (x, y, d, nx, ny)
    nx = x + dirDX(d)
    ny = y + dirDY(d)
END SUB

CellAhead cellX(head), cellY(head), heading, nx, ny
```

L'argument est une copie, et la valeur de l'appelant reste inchangée, quand :

- le paramètre est `BYVAL` ;
- l'argument est une expression, ou une variable entre parenthèses : `Inc (c)` ;
- **(une différence)** le type de l'argument diffère de celui du paramètre, par exemple une variable INTEGER passée à un paramètre SINGLE. QBasic s'arrête avec `Parameter type mismatch` ; V32BASIC passe une copie convertie.

### Voir les variables de niveau module

Une procédure ne voit une variable de niveau module que si celle-ci a été déclarée `DIM SHARED` au niveau module, ou si la procédure la nomme dans une instruction `SHARED`. Les `CONST` sont visibles partout. Les jeux déclarent leur état avec `DIM SHARED` près du début, ce qui se lit comme la liste de tout ce que conserve le jeu.

## Structures de contrôle

Toutes celles de QBasic : `IF ... THEN ... ELSE` sur une ligne, et le bloc `IF / ELSEIF / ELSE / END IF` ; `SELECT CASE` avec `CASE 1, 3 TO 5, IS > 9` et `CASE ELSE` ; `FOR ... NEXT` avec `STEP` ; `WHILE ... WEND` ; `DO ... LOOP` avec `WHILE` ou `UNTIL` à l'une ou l'autre extrémité ; `EXIT FOR` et `EXIT DO` ; `GOTO`, `GOSUB ... RETURN`, `ON n GOTO` et `ON n GOSUB`.

Dans un `IF` sur une ligne, toutes les instructions qui suivent `THEN` en font partie :

```basic
IF ball.x < -BALLR THEN score(1) = score(1) + 1: ServeFrom 1      ' les deux seulement quand la balle est sortie
```

## L'écran texte

`PRINT`, `PRINT USING`, `LOCATE`, `COLOR`, `CLS`, `INPUT` et `LINE INPUT` fonctionnent comme en QBasic sur un écran texte de **80 colonnes sur 24 lignes** (une ligne de moins que QBasic : `LOCATE 25` correspond à la ligne 24), à raison de 8 x 15 pixels par caractère. Le terminal de la console a une seule couleur de fond pour tout l'écran : `COLOR , bg` change donc le fond partout. L'écran texte est dessiné par-dessus les graphismes, c'est donc aussi un moyen rapide d'afficher une valeur de débogage dans un jeu : `LOCATE 1, 1: PRINT x`.

`INPUT` lit un clavier v32kbd sur n'importe quel port de manette sauf le premier et, en l'absence de clavier, ouvre un clavier à l'écran ([chapitre 8](08-input.fr.md#le-clavier)). `VIEW PRINT top TO bottom` limite les lignes que `PRINT` fait défiler (il faut V32BASIC `20261218-dev` ou plus récent).

## Erreurs d'exécution

Une erreur que le traducteur ne peut pas voir arrête le programme avec le message de QBasic : `Subscript out of range`, `Division by zero`, `Illegal function call`, `Out of DATA`, `RETURN without GOSUB`, `Out of string space`, `Out of memory`, ainsi que les erreurs de la carte mémoire ([chapitre 13](13-data-includes-and-saves.fr.md#erreurs)). Il n'y a pas d'`ON ERROR`. Compilez avec `-g`, et v32sim pourra vous indiquer la ligne ([chapitre 14](14-memory-and-assembly.fr.md#débogage)).

## Différences avec QBasic

| | QBasic 1.1 | V32BASIC |
|---|---|---|
| INTEGER | 16 bits, un dépassement est une erreur | 32 bits, reboucle silencieusement |
| DOUBLE | 64 bits | 32 bits |
| Affichage des nombres | les règles propres à QBasic pour passer à la forme `1E+10` | les règles du `%g` du C, avec 7 chiffres |
| `RANDOMIZE n` | initialise le générateur | l'initialise autrement, si bien que les suites après `RANDOMIZE n` diffèrent (la suite par défaut est celle de QBasic) |
| `TIMER` | secondes depuis minuit | l'horloge de la console au démarrage plus les trames écoulées depuis |
| L'écran texte | 25 lignes ; une couleur de fond par caractère | 24 lignes ; une seule couleur de fond |
| Un argument par référence d'un autre type | `Parameter type mismatch` | une copie convertie est passée |
| Chaînes | gérées par un ramasse-miettes | tampons possédés et zone de travail par instruction |
| `INKEY$` sans touche en attente | rend la main immédiatement | attend la trame suivante (une boucle d'interrogation tourne à 60 Hz) |
| `PEEK`, `POKE` | octets dans un segment (`DEF SEG`) | mots de 32 bits à une adresse ([chapitre 14](14-memory-and-assembly.fr.md)) |

Pas encore disponibles : les fichiers à accès direct et binaires (`FIELD`, `GET #`, `PUT #`, `LOF`, `SEEK`), `ON ERROR` et `RESUME`, `STATIC`, les chaînes de longueur fixe (`STRING * n` est accepté, avec un avertissement, comme une chaîne ordinaire), les champs de type chaîne dans `TYPE`, `DEF SEG`, `INP` et `OUT` (utilisez `ASM`), la forme graphique de `VIEW`, `WINDOW`, `DRAW`, `COMMON`, `CHAIN`, `SHELL`, `TIME$`, `DATE$`, `ENVIRON$`, `COMMAND$`.

Les fichiers texte séquentiels sur la carte mémoire (`OPEN`, `PRINT #`, `INPUT #`), `PLAY`, `SOUND`, `POINT`, `PAINT`, `GET`, `PUT`, `PALETTE` et les arcs de `CIRCLE` demandent V32BASIC `20261221-dev` ou plus récent. Leurs mots sont réservés, comme en QBasic : un ancien programme avec un `SUB` nommé `Put` doit donc le renommer.

## Le programme de visite

[examples/ch05-language/tour.bas](examples/ch05-language/tour.bas) passe en revue ce chapitre et affiche ce qu'il constate :

```sh
$ V32BASIC tour.bas -o obj/tour.vbin --rom-xml=obj/tour.xml && ./Make.sh
$ v32sim -r -q --max-frames=30 --console bin/tour.v32
integer 32768   long 2147483647   7 / 2 = 3.5   7 \ 2 = 3   7 MOD 2 = 1
rounding: CINT(2.5) = 2  CINT(3.5) = 4  FIX(-2.7) =-2  INT(-2.7) =-3
true is-1  false is 0  NOT 0 =-1
Vir|con|32|BASIC| 8  105  7
vircon32  42  7  FF *****
one two grid(2,3) = 6  bounds 1  3
corner 1 at (190.9, 215.1), perimeter  587.79
factorial(10) = 3628800   reversed: desserts
 1 , 2 ,fizz, 4 , 5 ,fizz, 7 , 8 ,fizz, 10 , 11 ,fizz,big,big,big
GOSUB at 3
count 5
Press any key to continue
```

Les nombres s'affichent comme en QBasic : une espace ou un signe moins devant, et une espace après.

---

← [4. La chaîne de compilation](04-the-build-pipeline.fr.md) · [Index](README.fr.md) · [6. Boucle de jeu et timing](06-game-loop-and-timing.fr.md) →
