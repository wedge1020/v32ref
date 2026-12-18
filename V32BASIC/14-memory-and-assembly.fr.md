[English](14-memory-and-assembly.md) | [Español](14-memory-and-assembly.es.md) | **Français**

# 14. Mémoire et assembleur

Sous le BASIC se trouve une machine à mots de 32 bits, et V32BASIC permet à un programme d'y accéder. `VARPTR` et `SADD` indiquent où se trouvent les choses, `PEEK` et `POKE` lisent et écrivent des mots, et `ASM` insère des instructions Vircon32 au milieu du programme. Ce chapitre montre à quoi ressemble un programme en mémoire, comment utiliser ces outils avec prudence, puis comment découvrir ce que fait un programme quand il se comporte mal : le débogueur et le profileur, au niveau des lignes BASIC.

L'exemple est [ch14-memory/memory.bas](examples/ch14-memory/memory.bas), qui affiche ce qu'il trouve :

```
n lives at &H19 and holds 1234
after POKE, n = 99
p.y is one word after p.x: 1  PEEK gives 8
table: 0  1  4  9
the characters of s$: 66  65  83 ... C
after POKE: bASIC
1.0 as bits: &H3F800000
37 + 5 in assembly = 42
37 squared = 1369
frame counter port: 3  FRAMES: 3
Twice(21) = 42
```

## Sommaire

- [Une machine à mots](#une-machine-à-mots)
  - [La carte de la mémoire](#la-carte-de-la-mémoire)
- [VARPTR, PEEK et POKE](#varptr-peek-et-poke)
  - [Enregistrements et tableaux en mémoire](#enregistrements-et-tableaux-en-mémoire)
  - [Les chaînes : SADD](#les-chaînes--sadd)
  - [Les bits d'un SINGLE](#les-bits-dun-single)
  - [Ce qu'il ne faut pas modifier avec POKE](#ce-quil-ne-faut-pas-modifier-avec-poke)
- [ASM](#asm)
  - [Nommer les variables](#nommer-les-variables)
  - [Ports d'E/S](#ports-des)
  - [Une FUNCTION en assembleur](#une-function-en-assembleur)
  - [Quand l'assembleur en vaut la peine](#quand-lassembleur-en-vaut-la-peine)
- [Débogage](#débogage)
  - [Compiler avec -g](#compiler-avec--g)
  - [Où une erreur d'exécution s'est produite](#où-une-erreur-dexécution-sest-produite)
  - [Les noms des variables](#les-noms-des-variables)
  - [Surveiller une variable](#surveiller-une-variable)
  - [Où passe le temps](#où-passe-le-temps)
- [Aide-mémoire](#aide-mémoire)

## Une machine à mots

Vircon32 n'a pas d'octets. Sa mémoire est une rangée de mots de 32 bits, et une adresse compte des mots : l'adresse 100 et l'adresse 101 sont deux mots entiers, côte à côte. Chaque INTEGER et chaque SINGLE occupe un mot, tout comme chaque caractère d'une chaîne et chaque champ d'un enregistrement.

C'est pourquoi `PEEK` et `POKE` déplacent ici un mot entier, là où ceux de QBasic déplacent un octet, et pourquoi il n'y a pas de `DEF SEG` : une seule adresse atteint toute la mémoire.

### La carte de la mémoire

| Adresses | Ce qui s'y trouve |
|---|---|
| `&H0` à `&H3FFFFF` | la RAM, 4M mots : les variables du programme, le tas où vivent les tableaux et les chaînes, la pile |
| `&H10000000` | le BIOS |
| `&H20000000` | le programme de la cartouche, en lecture seule |
| `&H30000000` | la carte mémoire |

La [référence de l'assembleur](../asmref.fr.md#carte-de-la-mémoire-de-vircon32) donne les détails.

## VARPTR, PEEK et POKE

`VARPTR(v)` est l'adresse d'une variable, d'un élément de tableau ou d'un champ d'enregistrement. `PEEK(address)` est le mot situé à une adresse, et `POKE address, value` en écrit un :

```basic
n = 1234
PRINT "n lives at &H"; HEX$(VARPTR(n)); " and holds"; PEEK(VARPTR(n))
POKE VARPTR(n), 99                  ' écrire le mot, c'est écrire la variable
PRINT "after POKE, n ="; n
```

```
n lives at &H19 and holds 1234
after POKE, n = 99
```

L'adresse est celle que la compilation a attribuée à la variable ; elle change quand le programme change, alors ne la notez jamais sous forme de nombre. Prenez-la à chaque fois avec `VARPTR`.

### Enregistrements et tableaux en mémoire

Les champs d'un enregistrement sont des mots dans l'ordre de son `TYPE`, et les éléments d'un tableau sont côte à côte :

```basic
TYPE PointT
    x AS INTEGER
    y AS INTEGER
END TYPE
DIM p AS PointT, table(3)

p.x = 7: p.y = 8
PRINT "p.y is one word after p.x:"; VARPTR(p.y) - VARPTR(p.x); " PEEK gives"; PEEK(VARPTR(p.x) + 1)
FOR i = 0 TO 3: POKE VARPTR(table(0)) + i, i * i: NEXT
PRINT "table:"; table(0); table(1); table(2); table(3)
```

```
p.y is one word after p.x: 1  PEEK gives 8
table: 0  1  4  9
```

Dans un tableau à deux dimensions, c'est le dernier indice qui varie le plus vite : `b(2, 3)` est suivi de `b(2, 4)`, comme en C. Un tableau vit sur le tas, et `ERASE` comme `REDIM` lui donnent une nouvelle mémoire, alors reprenez l'adresse après l'un ou l'autre.

### Les chaînes : SADD

`SADD(s$)` est l'adresse du premier caractère d'une chaîne. Chaque caractère est un mot qui contient son code :

```basic
s$ = "BASIC"
a = SADD(s$)
PRINT "the characters of s$:"; PEEK(a); PEEK(a + 1); PEEK(a + 2); "... "; CHR$(PEEK(a + 4))
POKE a, ASC("b")
PRINT "after POKE: "; s$
```

```
the characters of s$: 66  65  83 ... C
after POKE: bASIC
```

Une chaîne garde son tampon tant que les nouvelles valeurs y tiennent, et en reçoit un plus grand quand une valeur plus longue arrive, si bien que `SADD` peut changer quand la chaîne grandit. Reprenez-la après toute affectation. Ne faites jamais de `POKE` au-delà de la longueur de la chaîne : les mots qui suivent le dernier caractère appartiennent à autre chose.

### Les bits d'un SINGLE

`PEEK` d'un SINGLE donne ses 32 bits sous forme d'INTEGER, ce qui permet de voir les bits d'un nombre flottant :

```basic
f! = 1
PRINT "1.0 as bits: &H"; HEX$(PEEK(VARPTR(f!)))
```

```
1.0 as bits: &H3F800000
```

`POKE` dans un SINGLE écrit les bits de la même façon : `POKE VARPTR(f!), &H3F800000` donne à `f!` la valeur 1.0.

### Ce qu'il ne faut pas modifier avec POKE

`VARPTR` et `SADD` donnent des adresses où l'on peut écrire sans risque, tant que la variable ou la chaîne existe toujours. Rien d'autre ne l'est :

- Le tas et la pile contiennent la comptabilité des tableaux, des chaînes et des appels de procédure. Un `POKE` à cet endroit casse le programme ailleurs, plus tard, d'une manière difficile à remonter.
- Le BIOS et la cartouche ne peuvent pas être écrits : le processeur s'arrête avec `InvalidMemoryWrite` ([la référence de l'assembleur](../asmref.fr.md#codes-derreur-du-cpu)).
- La lecture est toujours sûre dans la RAM ; l'écriture n'est sûre qu'à une adresse que le programme vient d'obtenir.

La plupart des programmes n'ont besoin ni de l'un ni de l'autre. `PEEK` et `POKE` servent à observer le fonctionnement de la machine, à passer une adresse à un bloc `ASM`, et pour l'astuce occasionnelle qui ne peut pas s'écrire autrement.

## ASM

`ASM` insère des instructions Vircon32 à l'endroit où il se trouve, une instruction par chaîne entre guillemets :

```basic
x = 37
ASM "mov R0, {x}", "iadd R0, 5", "mov {y}, R0"
PRINT "37 + 5 in assembly ="; y
ASM "mov R0, {x}", "imul R0, R0", "mov {sq}, R0"
PRINT "37 squared ="; sq
```

```
37 + 5 in assembly = 42
37 squared = 1369
```

Les instructions sont celles de v32as, avec les noms et les formes d'opérandes de la [référence de l'assembleur](../asmref.fr.md#jeu-dinstructions-vircon32--vue-détaillée). V32BASIC écrit le bloc dans le C sous la forme d'un seul `asm { }` de v32cc, et v32as l'assemble avec le reste du programme, si bien qu'une erreur dans une instruction est signalée par v32as.

Les registres R0 à R10 peuvent être utilisés librement à l'intérieur d'une instruction `ASM`. Ils ne conservent pas leurs valeurs d'un `ASM` à l'autre, car le BASIC compilé entre les deux utilise les mêmes registres. Laissez la pile dans l'état où vous l'avez trouvée : chaque `push` exige son `pop` dans la même instruction.

### Nommer les variables

À l'intérieur d'une instruction :

| Écrit | Signifie |
|---|---|
| `{n}` | la variable numérique `n` (INTEGER ou SINGLE, avec son suffixe si elle en a un : `{n%}`, `{f!}`) |
| `{&n}` | l'adresse de la variable `n`, ou l'étiquette d'un `SUB` ou d'une `FUNCTION` |
| `{Name}` à l'intérieur de `FUNCTION Name` | le résultat de la fonction |

Seules les variables numériques simples peuvent être nommées. Les chaînes, les tableaux, les enregistrements, les constantes et les paramètres passés par référence ne le peuvent pas : copiez d'abord ce dont vous avez besoin dans une variable locale, ou passez-en le `VARPTR` dans une variable. Un paramètre `BYVAL` est une variable simple et peut être nommé.

### Ports d'E/S

Tout ce qui est hors du processeur, le GPU, la puce sonore, les manettes, la minuterie et la carte mémoire, s'atteint via des ports d'E/S avec les instructions `in` et `out`. Le port fait partie de l'instruction, c'est pourquoi les `INP` et `OUT` de QBasic ne sont pas fournis : lisez un port en `ASM`, par son nom :

```basic
ASM "in R0, TIM_FrameCounter", "mov {fc}, R0"          ' un port d'E/S, lu par son nom
PRINT "frame counter port:"; fc; " FRAMES:"; FRAMES
```

```
frame counter port: 3  FRAMES: 3
```

Les noms figurent dans la [référence de l'assembleur](../asmref.fr.md#disposition-des-ports-des-de-vircon32). Lire un port est sans danger ; en écrire un modifie l'état sur lequel reposent les instructions de V32BASIC lui-même : la texture sélectionnée, le point de dessin, la couleur, le canal sonore. Faites un `out` vers un port du GPU, et le `SPRITE` suivant risque de dessiner avec votre réglage, et non le sien. N'écrivez dans les ports que pour ce que V32BASIC ne couvre par aucune instruction, et rétablissez ce que vous avez changé.

### Une FUNCTION en assembleur

À l'intérieur d'une `FUNCTION`, `{Name}` est son résultat, si bien qu'une fonction entière peut être écrite en assembleur :

```basic
PRINT "Twice(21) ="; Twice(21)

' une FUNCTION en assembleur : {Twice} est son résultat
FUNCTION Twice (BYVAL v)
    ASM "mov R0, {v}", "shl R0, 1", "mov {Twice}, R0"
END FUNCTION
```

```
Twice(21) = 42
```

`BYVAL` fait de `v` une copie, une variable simple que `ASM` peut nommer. Sans lui, `v` serait une référence à la variable de l'appelant, que `ASM` ne peut pas nommer.

### Quand l'assembleur en vaut la peine

Rarement, et seulement après avoir mesuré. v32cc compile l'arithmétique du BASIC en les mêmes instructions que celles que vous écririez, donc `x + 5` en assembleur ne fait rien gagner. Ce que l'assembleur peut économiser, c'est le travail que le BASIC fait autour de l'arithmétique : une boucle sur un tableau sans vérification de bornes à chaque élément, une copie de bloc avec les instructions de chaîne du processeur, un calcul gardé dans les registres du début à la fin.

Trouvez d'abord où passe le temps ([ci-dessous](#où-passe-le-temps)). Dans le scroller, la chose la plus coûteuse prise isolément est la vérification de bornes à chaque accès à un tableau, et `--no-bounds-check` la supprime pour tout le programme sans une ligne d'assembleur ([chapitre 12](12-tutorial-scroller.fr.md#ce-que-ça-coûte)).

## Débogage

Une erreur d'exécution affiche le message de QBasic, `Subscript out of range` ou `Division by zero`, et s'arrête. Elle n'affiche pas la ligne, car la cartouche ne la connaît pas : elle ne connaît que l'adresse d'une instruction. L'outil qui la connaît est v32sim, quand la cartouche est compilée avec `-g`.

Le [tutoriel v32sim](../v32sim/README.fr.md) couvre le débogueur pour tous les langages ; [son chapitre 7](../v32sim/07-source-level-debugging.fr.md) traite du débogage au niveau du source. Cette section présente ce qui est propre à V32BASIC.

### Compiler avec -g

```sh
$ v32basic -g bug.bas -o obj/bug.vbin --rom-xml=obj/bug.xml && ./Make.sh
```

`-g` fait écrire à V32BASIC des marqueurs `#line` qui relient chaque ligne du C à une ligne du `.bas`, et transmet `-g` à v32cc et à v32as. À côté de `bug.vbin` apparaissent `bug.vbin.debug` (des adresses vers les lignes), `bug.vbin.sym` (les étiquettes) et `bug.vbin.vars` (les variables, leurs types et leur emplacement). v32sim les trouve à côté du `.vbin` de la cartouche dans `obj/`, ou à côté du `.v32`.

### Où une erreur d'exécution s'est produite

[ch14-memory/bug.bas](examples/ch14-memory/bug.bas) additionne un élément de trop :

```basic
' bug.bas -- un élément de trop (chapitre 14, Débogage : compiler avec -g, puis break bas_error, bt)
DEFINT A-Z
DIM SHARED heights(9)
FOR i = 0 TO 9: heights(i) = i * 3: NEXT
total = SumTo(10)
PRINT "total"; total

FUNCTION SumTo (n)
    s = 0
    FOR i = 0 TO n
        s = s + heights(i)
    NEXT
    SumTo = s
END FUNCTION
```

Il s'arrête avec `Subscript out of range`. Toutes les erreurs d'exécution passent par une seule fonction de l'environnement d'exécution, `bas_error`, donc un point d'arrêt à cet endroit s'arrête sur chaque erreur, et `bt` affiche la pile d'appels en lignes BASIC. Un fichier de commandes, `s.cmd` :

```
break bas_error
run 10
bt
frame 2
locals
quit
```

```sh
$ v32sim -q -L C --source --fast -C s.cmd bin/bug.v32
```

```
[breakpoint] triggered on 0x200000DD (basrt.c:13 in bas_error)
#0  bas_error (basrt.c:13)
#1  bas_ix1 (basrt.c:610)  [0x200001CD]
#2  proc_SUMTO_s0 (bug.bas:11)  [0x200004EB]
#3  main (bug.bas:5)  [0x2000056E]
...
#2  proc_SUMTO_s0 (bug.bas:11)  [0x200004EB]
11	        s = s + heights(i)
...
pN_i = 0x003FFFEB    (ptr, BP+2)
lS_i = 135    (int, BP-3)
lI_i = 10    (int, BP-4)
```

(Les variables globales de l'environnement d'exécution, que `locals` liste aussi, ont été omises.) Lisez à partir du bas : la ligne 5 a appelé `SumTo`, la ligne 11 de `SumTo` a indexé un tableau, et l'indice était hors limites. `frame 2` sélectionne le cadre de pile de `SumTo`, et ses variables locales disent pourquoi : `i` vaut 10, et `heights` va de 0 à 9. La correction est `FOR i = 0 TO n - 1`, ou `DIM SHARED heights(10)`.

`bas_ix1` est la vérification de bornes d'un tableau à une dimension ; `bas_ix2` et `bas_ixn` vérifient deux dimensions et plus. `bas_error` est atteinte depuis ces fonctions pour les indices, depuis la division pour `Division by zero`, et ainsi de suite, si bien que le cadre situé sous `bas_error` indique le type d'erreur, et le premier cadre avec une ligne `.bas` indique où elle s'est produite.

### Les noms des variables

Le C qu'écrit V32BASIC nomme chaque variable d'après son nom BASIC, si bien que le débogueur les connaît sous ces noms :

| BASIC | Nom en C |
|---|---|
| `score` au niveau du module (ou `SHARED`) | `gSCORE_i` : `g` pour globale, le nom en majuscules, `_i` pour INTEGER |
| `camera` déclarée `AS SINGLE` | `gCAMERA_s` : `_s` pour SINGLE |
| `name$` | `gNAME_S` : `_S` pour une chaîne |
| `s` locale à une procédure | `lS_i` : `l` pour locale |
| paramètre `n` | `pN_i` : `p` pour paramètre. Un paramètre passé par référence est un pointeur vers la variable de l'appelant : `x 0x003FFFEB` le lit |
| tableau `heights` | `gHEIGHTS_iA` : `A` pour un tableau, une structure dont le champ `data` pointe vers les éléments |
| enregistrement `ship AS ShipT` | `gSHIP_rSHIPT` ; son champ `x` est `f_X`, nommé avec un point : `gSHIP_rSHIPT.f_X` |
| `SUB DroneHit` | `proc_DRONEHIT` (`proc_DRONEHIT_s0` dans la pile) |

`print NAME` affiche le mot d'une variable en hexadécimal, donc un SINGLE s'affiche sous forme de ses bits ; `locals` l'affiche avec son type, sous forme de nombre.

### Surveiller une variable

Un point de surveillance (*watchpoint*) arrête le programme quand une condition sur une variable devient vraie. « Quand le score dépasse-t-il 1 000, et qu'est-ce qui a rapporté les points ? » dans le scroller :

```
watch gSCORE_i >= 1000 thousand
run 3000
bt
quit
```

```sh
$ v32sim -q -L C --source --fast --input='START@100-102,A@110-6000' -C w.cmd scroller.v32
```

```
Watchpoint set: [gSCORE_i] >= 0x000003E8 (thousand)
[wpoint] triggered: thousand [gSCORE_i] >= 0x000003E8 (current: 0x000003E8 vs 0x000003E8)
#0  proc_DRONEHIT_s0 (scroller.bas:458)
#1  proc_SHOTCOLLIDE_s0 (scroller.bas:610)  [0x20002600]
#2  proc_WORLDCOLLIDE_s0 (scroller.bas:666)  [0x200028EA]
#3  proc_WORLDUPDATE_s0 (scroller.bas:681)  [0x20002932]
#4  proc_UPDATEPLAY_s0 (scroller.bas:819)  [0x20003331]
#5  proc_GAMEUPDATE_s0 (scroller.bas:844)  [0x200033D0]
#6  main (scroller.bas:196)  [0x20003A76]
```

Un drone, touché par un tir, a rapporté les points qui ont fait atteindre 1 000. `--input` appuie sur les mêmes boutons aux mêmes trames à chaque exécution, donc l'arrêt se produit à la même trame à chaque fois.

### Où passe le temps

Le profileur de v32sim compte les instructions dépensées dans chaque fonction du programme, procédures comprises. Voici le scroller, compilé avec `-g`, sur ses 2 300 premières trames, écran titre et niveau 1 :

```sh
$ v32sim -r --fast --max-frames=2300 --input='START@100-102,A@110-6000' \
      --profile-by=function --profile-top=8 bin/scroller.v32
```

```
# 136499347 instructions executed; hottest functions:
    26877020  19.7%     19 addresses  bas_ix1  (from 0x2000023F)
    14245702  10.4%    209 addresses  proc_SHOTCOLLIDE_s0  (from 0x20002539)
    13909424  10.2%    968 addresses  bas_wait_end_s0  (from 0x2000420C)
    13471344   9.9%     36 addresses  bas_ix2  (from 0x20000263)
    12371923   9.1%    107 addresses  bas_sprite  (from 0x20000B0B)
    11216526   8.2%    126 addresses  proc_DRAWGROUND_s0  (from 0x20002A26)
     5467944   4.0%    543 addresses  proc_DRAWACTORS_s0  (from 0x20002BAB)
     4154918   3.0%     43 addresses  proc_OVERLAP_s0  (from 0x2000114A)
```

Les fonctions nommées `bas_` appartiennent à l'environnement d'exécution de V32BASIC, les `proc_` sont les procédures du programme. Lisez-la comme une liste de suspects : les vérifications de bornes, `bas_ix1` et `bas_ix2`, représentent près de 30 % du travail, plus que n'importe quelle procédure ; c'est le tiers du coût en jeu que supprime `--no-bounds-check` ([chapitre 12](12-tutorial-scroller.fr.md#ce-que-ça-coûte)). `ShotCollide` est la procédure la plus sollicitée : 24 tirs contre 12 drones et 6 chars, à chaque trame. `bas_wait_end` est la fin de chaque trame dans `VSYNC`.

Le profil indique où chercher, et les statistiques par trame du [chapitre 6](06-game-loop-and-timing.fr.md#mesurer) disent si une modification a aidé.

## Aide-mémoire

| | |
|---|---|
| `VARPTR(v)` | l'adresse d'une variable, d'un élément ou d'un champ |
| `SADD(s$)` | l'adresse du premier caractère d'une chaîne ; un caractère par mot |
| `PEEK(a)`, `POKE a, v` | lire, écrire le mot de 32 bits à l'adresse `a` |
| `ASM "instr", "instr", ...` | des instructions pour v32as ; `{n}` une variable numérique, `{&n}` une adresse ou l'étiquette d'une procédure, `{Name}` le résultat d'une fonction |
| `-g` | fichiers de débogage pour v32sim : lignes du `.bas`, variables |
| `break bas_error` | s'arrêter sur toute erreur d'exécution ; `bt` indique où |
| `--profile-by=function` | les instructions dépensées dans chaque procédure et fonction d'exécution |

---

← [13. Données, inclusions et sauvegardes](13-data-includes-and-saves.fr.md) · [Index](README.fr.md)
