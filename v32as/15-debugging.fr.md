[English](15-debugging.md) | [Español](15-debugging.es.md) | **Français**

# 15. Débogage

Un programme en assembleur n'a aucun filet de sécurité. Pas d'exception avec un message, pas de
trace de pile, pas de `printf` : une instruction erronée fait soit quelque chose de plausible mais
faux, soit déclenche l'une des onze erreurs matérielles du processeur, et le BIOS affiche un écran.
Ce chapitre explique comment comprendre ce qui se passe, dans l'ordre où vous en aurez besoin :
d'abord ce que vous dit l'**assembleur** (diagnostics, listings, sortie du préprocesseur, mode
interactif, fichiers de débogage), puis le **simulateur** [v32sim](https://github.com/wedge1020/v32sim)
utilisé comme débogueur et comme banc d'essai pour les cartouches en assembleur, puis les erreurs du
processeur lui-même, et enfin un catalogue des bogues qu'écrivent réellement les programmeurs en
assembleur, chacun avec son symptôme et le moyen le plus rapide de le trouver.

Il vous faut les chapitres [3](03-hello-world.fr.md) à [5](05-build-pipeline.fr.md) (écrire et compiler
une cartouche), et le chapitre [6](06-preprocessor-and-macros.fr.md) pour les exemples de macros. Tous
les programmes se trouvent dans [`examples/ch15-debugging/`](examples/ch15-debugging/). Tout a été
exécuté avec v32as `20270101-release` et v32sim `20270101-release`, avec le StandardBios (`$BIOS`
ci-dessous est le chemin de son `StandardBios.v32`) ; les sessions sont de vraies sorties,
raccourcies avec `head` ou `...` là où c'est indiqué.

> [!TIP]
> Ce chapitre utilise v32sim pour trouver des bogues en assembleur. Le [tutoriel v32sim](../v32sim/README.fr.md) couvre l'outil lui-même : chaque commande et option, les scripts batch et les entrées scriptées, les captures d'écran, les suites de tests (le [chapitre 12](../v32sim/12-testing-a-game.fr.md) teste le Pong, le Snake et le Starfall de cette série), les statistiques par trame et le profileur.

## Sommaire

- [Lire les diagnostics](#lire-les-diagnostics)
- [Ce que voit l'assembleur : listings et préprocesseur](#ce-que-voit-lassembleur--listings-et-préprocesseur)
- [Le mode interactif](#le-mode-interactif)
- [Fichiers de débogage : -g](#fichiers-de-débogage---g)
- [Déboguer avec v32sim](#déboguer-avec-v32sim)
- [Erreurs du processeur](#erreurs-cpu)
- [Bogues courants](#bogues-courants)
- [Une liste de vérification](#liste-de-vérification)

## Lire les diagnostics

Chaque message de v32as a la forme `file:line[:column]: error|warning|note: text`, la forme vers
laquelle les éditeurs et `make` savent sauter. v32as ne s'arrête pas à la première erreur : il
signale ce qu'il peut, puis se termine avec le code de sortie 1 (des avertissements seuls laissent
le code à 0).
[`diagnostics/typos.asm`](examples/ch15-debugging/diagnostics/typos.asm) est un fichier fait
d'erreurs :

```asm
; typos.asm : cinq erreurs courantes, une par ligne (ce fichier est fait pour échouer)
_main:
    mov   R0, 5
    mov   R1, R16
    jmp   _nowhere
    mov   R2, R0, R1
main2:
    iadd  R0 1
    mov   R3, 0777
    hlt
```

```sh
$ v32as typos.asm; echo "exit status $?"
typos.asm:4:15: error: unknown identifier 'R16'
typos.asm:6:17: error: syntax error, unexpected "','", expecting end of line
typos.asm:7:1: error: label 'main2' must start with an underscore
typos.asm:8:14: error: syntax error, unexpected number, expecting "','"
typos.asm:9:15: warning: '0777' is octal here, but the official assembler reads it as decimal (use --standard for that, or drop the leading zero)
typos.asm:5:5: error: undefined label '_nowhere'
exit status 1
```

Lisez de haut en bas. La ligne 4 utilise un registre qui n'existe pas (`R0` à `R15` ; `CR`, `SR`,
`DR`, `BP` et `SP` sont les noms de `R11` à `R15`). La ligne 6 a trois opérandes, et la plainte de
l'analyseur porte sur la *première chose qu'il ne peut pas utiliser* : la deuxième virgule. La
ligne 7 définit une étiquette sans le tiret bas initial dont toute étiquette a besoin. À la
ligne 8, la virgule manque. Le littéral octal de la ligne 9 n'est qu'un avertissement, mais voyez
[le piège de l'octal](16-advanced-features.fr.md#compatibilité-stricte----standard) :
il s'assemble en 511, pas en 777.

La dernière erreur est signalée hors de l'ordre des lignes. Un saut vers une étiquette est résolu
une fois le fichier entier lu, puisque l'étiquette pourrait être définie plus bas ; `undefined label`
est donc signalé à la fin, avec la ligne de l'*utilisation*. Corrigez d'abord les erreurs de
syntaxe ; un `undefined label` est souvent la conséquence d'une étiquette qui a été refusée
(« must start with an underscore »).

### Macros et inclusions : les notes

Une erreur à l'intérieur d'une macro est signalée là où vous l'avez *invoquée* (les lignes propres
à la macro ne sont pas ce que vous avez écrit sur cette ligne), suivie d'une `note` qui indique
quelle macro et où elle est définie.
[`macros.asm`](examples/ch15-debugging/diagnostics/macros.asm) inclut
[`shapes.inc`](examples/ch15-debugging/diagnostics/shapes.inc), qui définit `PLOT` (deux
arguments) et un `SWAP` qui vérifie que son premier opérande est un registre :

```asm
; macros.asm : erreurs dans des macros et des fichiers inclus (fait pour échouer)  ; v32ref: expect-fail
%include "shapes.inc"
_main:
    PLOT  10
    SWAP  5, R1
    PLOT  10, 20
    hlt
```

```sh
$ v32as macros.asm
macros.asm:4: error: macro 'PLOT' takes 2 arguments, but 1 given
macros.asm:5: error: SWAP: the first operand must be a register
macros.asm:5: note: in expansion of macro 'SWAP' (defined at shapes.inc:10)
```

La deuxième erreur est le `%error` de la macro elle-même ; la note la nomme et donne
`shapes.inc:10`, la ligne du `%macro`. (Le commentaire `v32ref: expect-fail` sur la première ligne
de ces fichiers de démonstration indique seulement au `make examples` de ce dépôt que le fichier
est fait pour échouer.) Les erreurs trouvées par le *préprocesseur* viennent avant l'assemblage :
rien n'est assemblé tant qu'elles ne sont pas corrigées. Les notes ne sont cependant pas réservées
au préprocesseur : depuis `20261128-dev`, une erreur que seul l'assembleur peut voir (un registre
qui n'existe pas, une virgule manquante, une étiquette non définie) porte les mêmes notes
lorsqu'elle provient de l'expansion d'une macro, d'une inclusion ou d'une itération de `%rep`.
[`inmacro.asm`](examples/ch15-debugging/diagnostics/inmacro.asm) appelle `BADREG`, une macro de
`shapes.inc` qui s'étend en `mov R1, R16` :

```sh
$ v32as inmacro.asm
inmacro.asm:4: error: unknown identifier 'R16'
inmacro.asm:4: note: in expansion of macro 'BADREG' (defined at shapes.inc:23)
```

et un problème dans le code propre d'un fichier inclus est signalé avec le nom et la ligne de ce
fichier, suivis de l'endroit qui l'a inclus :

```sh
$ v32as included.asm
broken.inc:3:21: error: syntax error, unexpected end of line, expecting "']'"
included.asm:2: note: included from here
```

Les notes forment une chaîne lorsque le problème est imbriqué : une inclusion dans une inclusion,
une macro utilisée dans un `%rep`. Celui-ci est le préprocesseur qui échoue à l'intérieur d'une
inclusion et d'un `%rep`.
[`levels.inc`](examples/ch15-debugging/diagnostics/levels.inc) exige un réglage `-DLEVEL=n`
et émet un avertissement dans une boucle `%rep` :

```sh
$ v32as levels.asm
levels.inc:3:3: error: levels.inc needs -DLEVEL=n (1 to 3)
levels.asm:2: note: included from here
levels.inc:6: error: unknown name 'LEVEL' in expression
levels.inc:9: note: in %rep, iteration 1
levels.asm:2: note: included from here
$ v32as -DLEVEL=2 levels.asm -o /dev/null
levels.inc:7: warning: this iteration is past the level
levels.inc:9: note: in %rep, iteration 2
levels.asm:2: note: included from here
levels.inc:7: warning: this iteration is past the level
levels.inc:9: note: in %rep, iteration 3
levels.asm:2: note: included from here
levels.inc:7: warning: this iteration is past the level
levels.inc:9: note: in %rep, iteration 4
levels.asm:2: note: included from here
```

`note: included from here` remonte vers l'extérieur à travers les `%include`, `note: in %rep, iteration N`
indique quel passage d'une boucle, et `note: in expansion of macro` indique quelle macro. Ensemble,
elles répondent à la question « depuis lequel des nombreux endroits possibles cette ligne a-t-elle
été atteinte ».

> [!TIP]
> Si une macro se comporte mal et que le message ne suffit pas, ne restez pas à fixer la macro.
> Regardez ce en quoi elle s'est étendue : `v32as -E -P file.asm` (ci-dessous).

### Les avertissements à garder activés

Ne faites pas taire les avertissements avec `-w` pendant le développement. Ceux que vous
rencontrerez : le littéral octal ci-dessus ; `IR`/`IV` modifiés en mode cartouche (chapitre 16) ;
un `%define` qui change la valeur d'un nom existant (`-Wredefine`, activé par défaut, car deux
fichiers en désaccord sur une constante, c'est un bogue) ; un nom `-D` qu'un `%define` du source
remplace ; un `extern` que rien n'utilise ; un fichier `%texture` introuvable. Chacun est peu
coûteux à corriger et coûteux à découvrir plus tard.

## Ce que voit l'assembleur : listings et préprocesseur

### `-T` : le listing

`-T` (`--text`) affiche l'encodage de chaque instruction au lieu d'écrire un VBIN. Donnez-lui une
base (`-c` pour une cartouche) pour voir les adresses. Un opérande étiquette est affiché par son
nom, puisque le listing est produit au fil de la lecture du source :

```sh
$ v32as -T -c sum.asm | head -16
OFFSET:      0x20000000
instruction: 0x4E000000
immediate:   0x0000000A
-----------------------
OFFSET:      0x20000002
instruction: 0x0E000000
immediate:   _sum_to
-----------------------
OFFSET:      0x20000004
instruction: 0x4E014000
immediate:   0x00000000
-----------------------
OFFSET:      0x20000006
instruction: 0x4E000000
immediate:   0xFF400000
-----------------------
```

Chaque instruction fait un ou deux mots : le mot d'instruction et, si l'opérande est un immédiat
(un nombre, une étiquette, un numéro de port), le mot immédiat. C'est ainsi que vous vérifiez une
hypothèse comme « cette instruction fait-elle un ou deux mots ? » (chapitre 4), ou ce que
`mov IV, R1` est réellement devenu (chapitre 16). `-v` va plus loin et affiche sur STDERR les
champs de bits décodés de chaque instruction ; `-n` est `-T` sans les adresses.

### `-E -P` : le source après le préprocesseur

Tout ce qu'enseigne le chapitre 6 (`%define`, macros, `%rep`, `%if`) a disparu au moment où les
instructions sont assemblées. `-E` affiche le source prétraité avec des marqueurs `# LINE "FILE"`
indiquant d'où vient chaque morceau ; `-P` omet les marqueurs. Dans `sum.asm`,
`CLEAR COLOR_DARKBLUE` est une macro et `VAR_RESULT` un `%define` ; voici ce que reçoit
l'assembleur (lignes de commentaire et lignes vides retirées ici par `grep`) :

```sh
$ v32as -E -P sum.asm | grep -v '^ *;' | grep -v '^$' | sed -n 1,16p
_main:
    mov   R0, 10
    call  _sum_to               ; R0 = 1 + 2 + ... + LIMIT
    mov   [0x00], R0
_show:
    mov   R0, 0xFF400000
    out   GPU_ClearColor, R0
    out   GPU_Command, GPUCommand_ClearScreen
    mov   R0, 20
    mov   R1, 20
    mov   R2, _text_sum
    call  _print_string
    mov   R2, [0x00]
    call  _print_int
    wait
    jmp   _show
```

`mov [0x00], R0` est la ligne `mov [VAR_RESULT], R0` ; la macro `CLEAR` est devenue
`mov R0, 0xFF400000` et deux instructions `out`. Utilisez `-E -P` quand une macro fait quelque
chose d'inattendu, quand un `%if` prend la mauvaise branche (la branche non prise est simplement
absente), et quand un `%rep` ne se répète pas autant de fois que prévu. C'est aussi ce que reçoit
l'optimiseur (chapitre 16).

## Le mode interactif

`v32as -i` est une boucle lecture-évaluation-affichage : chaque ligne que vous tapez est assemblée
aussitôt et son encodage est affiché. C'est le moyen le plus rapide de répondre à « comment
s'écrit ceci ? » ou « en quoi ceci s'encode-t-il ? » sans créer de fichier. Il est **interactif** :
il lit un terminal, avec édition de ligne et historique quand v32as a été compilé avec readline.
La session ci-dessous a été capturée en fournissant les mêmes lignes par un here-document, si bien
que les lignes que vous auriez tapées sont répétées après chaque invite :

```sh
$ v32as -i <<'EOF'
mov R0, 5
_x: iadd R0, 1
jmp _x
mov R1, R16
mov R2, [R1+2]
.labels
.dump
.quit
EOF
v32as 20270101-release interactive mode: .help for commands, Ctrl-D to quit
v32as> mov R0, 5
instruction: 0x4E000000
immediate:   0x00000005
-----------------------
v32as> _x: iadd R0, 1
label:       _x = 0x00000002
instruction: 0x9A000000
immediate:   0x00000001
-----------------------
v32as> jmp _x
instruction: 0x0A000000
immediate:   0x00000002
-----------------------
v32as> mov R1, R16
<stdin>:4:9: error: unknown identifier 'R16'
v32as> mov R2, [R1+2]
instruction: 0x4E430000
immediate:   0x00000002
-----------------------
v32as> .labels
0x00000002  _x
v32as> .dump
0x00000000  0x4E000000
0x00000001  0x00000005
0x00000002  0x9A000000
0x00000003  0x00000001
0x00000004  0x0A000000
0x00000005  0x00000002
0x00000006  0x4E430000
0x00000007  0x00000002
v32as> .quit
```

Une erreur est signalée et la session continue. `.labels` liste ce qui est défini, `.dump` chaque
mot assemblé jusqu'ici, `.reset` recommence à zéro, `.help` liste les commandes, et un bloc
`%macro` ou `%if` se poursuit sur les lignes suivantes (invite `...>`). Les adresses commencent
à 0 ; avec `-c`, l'invite affiche l'adresse courante :

```sh
$ v32as -i -c <<'EOF'
mov R0, 1
out GPU_Command, GPUCommand_ClearScreen
.quit
EOF
v32as 20270101-release interactive mode: .help for commands, Ctrl-D to quit
[0x20000000] > mov R0, 1
OFFSET:      0x20000000
instruction: 0x4E000000
immediate:   0x00000001
-----------------------
[0x20000002] > out GPU_Command, GPUCommand_ClearScreen
OFFSET:      0x20000002
instruction: 0x62000200
immediate:   0x00000010
-----------------------
[0x20000004] > .quit
```

Le mode interactif ne prend aucun fichier d'entrée ni aucune des options qui écrivent des fichiers.

## Fichiers de débogage : -g

`-g` fait écrire par v32as, à côté du VBIN, les fichiers dont un débogueur a besoin. Avec le script
de compilation (chapitre 5), la commande est `v32as -g --build-scripts -o obj/sum.vbin sum.asm` ;
le script retient `-g`, donc chaque `./Make.sh` ultérieur écrit aussi les fichiers de débogage :

```sh
$ v32as -g --build-scripts -o obj/sum.vbin sum.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ ls obj
sum.vbin
sum.vbin.debug
sum.vbin.sym
sum.xml
sumOpt.asm
sumOpt.vbin
sumOpt.vbin.debug
sumOpt.vbin.sym
sumOpt.xml
sumPre.asm
```

`obj/sum.vbin.debug` contient une ligne par instruction : `address,file,line[,label]`. L'adresse
est l'adresse de mot que voit le processeur ; la ligne est celle **que vous avez écrite** (les
instructions d'une macro sont attribuées à la ligne qui l'a invoquée ; celles d'un fichier inclus,
à ses propres lignes) :

```sh
$ head -n 8 obj/sum.vbin.debug
0x20000000,sum.asm,13,_main
0x20000002,sum.asm,14
0x20000004,sum.asm,15
0x20000006,sum.asm,17,_show
0x20000008,sum.asm,17
0x20000009,sum.asm,17
0x2000000B,sum.asm,18
0x2000000D,sum.asm,19
```

`obj/sum.vbin.sym` liste les symboles avec leurs adresses finales, dans le format utilisé par les
outils C : `F` pour une étiquette suivie de code, `R` pour une étiquette suivie de données, puis
l'adresse, sa longueur en mots et l'endroit où elle est définie :

```sh
$ head -n 8 obj/sum.vbin.sym
# v32as symbols v1: kind,name,address,words,cfile,cline
F,_main,0x20000000,6,sum.asm,13
F,_show,0x20000006,20,sum.asm,17
F,_sum_to,0x2000001A,6,sum.asm,29
F,_sum_loop,0x20000020,13,sum.asm,34
F,_print_string,0x20000034,6,../lib/text.asm,19
F,_print_string_loop,0x2000003A,13,../lib/text.asm,25
F,_print_string_done,0x20000047,3,../lib/text.asm,34
```

(Le fichier `.sym` a une ligne pour chaque étiquette de premier niveau, y compris les étiquettes de
boucle qui font en réalité partie d'une routine : `_sum_loop` est listée comme un `F` de 13 mots.
Il vous dit où se trouvent les choses, pas ce qui est une fonction. Une étiquette `.label` locale
au fichier n'a aucune ligne, dans un programme lié aussi depuis `20261128-dev` ; `--symbols-all`
les liste sous la forme `function.local`.) Un fichier `.vars` avec les variables locales n'est
écrit que si le source contient des lignes `;@var`, que les compilateurs écrivent et vous non. Ne
vous embêtez pas avec `-g vbin` ou `-g v32` pour v32sim ; c'est le simple `-g` qu'il lit.

> [!NOTE]
> Les variables en RAM créées avec `%define VAR_X 0x00` sont des *nombres*, pas des étiquettes,
> elles ne figurent donc dans aucun des deux fichiers. v32sim peut les nommer si vous le lui dites
> (la commande `label` ci-dessous), ou si vous les écrivez sous la forme
> `%define global_NAME 0x00`, celle qu'utilise le compilateur C ; v32sim lit aussi celles-là.

## Déboguer avec v32sim

[v32sim](https://github.com/wedge1020/v32sim) est un simulateur en mode texte de toute la console
qui sert aussi de débogueur. Il n'a pas de fenêtre et ne joue aucun son, mais il modélise le
processeur, le budget de pixels du GPU, les minuteries et les manettes d'assez près pour tester une
cartouche, et il peut tourner sans surveillance à partir d'un script. Sans `-r`, il s'arrête à la
première instruction et vous donne une invite `v32sim>`.

### Le lancer

v32sim a besoin d'un BIOS (`-B`) et d'une cartouche `.v32`. Il trouve tout seul les fichiers de
débogage : à côté de la cartouche, dans son `obj/` et son `../obj/`, et dans le répertoire courant,
ce qui explique pourquoi l'organisation de compilation du chapitre 5 (`bin/` et `obj/`) fonctionne
directement. Compilez le programme de ce chapitre avec les informations de débogage et lancez-le
avec le source affiché à chaque arrêt (`--source`) :

```sh
$ v32sim -B $BIOS --fast --source bin/sum.v32 < sessions/tour.cmd 2>&1 | sed -n 1,5p
Vircon32 Simulator / Debugger  (v32sim 20270101-release)
=======================================
[ OFFSET ] [HEXVALUES] [OPC] [DST]
[10000004] 0E 00 00 00 CALL  0x10000009
[10000005] 10 00 00 09
```

Le compteur ordinal démarre dans le BIOS, à `0x10000004` : le BIOS s'exécute d'abord, affiche son
logo pendant environ 250 trames, puis appelle la cartouche. C'est pourquoi vous poserez presque
toujours un point d'arrêt suivi de `continue`, ou passerez `--fast` pour que le logo ne prenne pas
quatre secondes.

La session de [`sessions/tour.cmd`](examples/ch15-debugging/sessions/tour.cmd) est un script lu
sur l'entrée standard ; le voici, avec sa sortie :

```sh
$ cat sessions/tour.cmd
# a first tour: a label, a source line, stepping, registers and memory
label 0x00000000 result
label 0x00000001 count
break _sum_to
break sum.asm:35
continue
print/d R0
continue
print/d R1
print/d R2
x/d result 2
tbreak _show
unbreak 1
continue
print/d result
quit
$ v32sim -B $BIOS --fast --source bin/sum.v32 < sessions/tour.cmd 2>&1 | sed -n '/v32sim> continue/,$p' | grep -v '^\[[0-9A-F]\{8\}\] ' | head -40
v32sim> continue
[breakpoint] triggered on 0x2000001A (sum.asm:29 in _sum_to)
  ASM sum.asm:29:     push  R2
v32sim> print/d R0
R0/d: 10
  ASM sum.asm:29:     push  R2
v32sim> continue
[breakpoint] triggered on 0x20000021 (sum.asm:35 in _sum_loop)
  ASM sum.asm:35:     mov   [VAR_COUNT], R2
v32sim> print/d R1
R1/d: 1
  ASM sum.asm:35:     mov   [VAR_COUNT], R2
v32sim> print/d R2
R2/d: 1
  ASM sum.asm:35:     mov   [VAR_COUNT], R2
v32sim> x/d result 2
result(0x00000000)/d: 0
0x00000001/d: 0
  ASM sum.asm:35:     mov   [VAR_COUNT], R2
v32sim> tbreak _show
  ASM sum.asm:35:     mov   [VAR_COUNT], R2
v32sim> unbreak 1
  ASM sum.asm:35:     mov   [VAR_COUNT], R2
v32sim> continue
[tbreak] triggered on 0x20000006 (sum.asm:17 in _show)
  ASM sum.asm:17:     CLEAR COLOR_DARKBLUE
v32sim> print/d result
result(0x00000000)/d: 55
  ASM sum.asm:17:     CLEAR COLOR_DARKBLUE
v32sim> quit
------------------------------------
IP: 0x20000006
IR: 0x4E000000
IV: 0xFF400000
------------------------------------
SYSTEM HALTED
```

(Les lignes d'instruction `[20000021] 4E 05 40 00 MOV ...`, que v32sim affiche après chaque
commande, ont été filtrées ici ; elles montrent l'adresse, les mots machine et l'instruction
décodée.)

Lisez-la comme une histoire. `label` a nommé deux mots de RAM. Le premier `continue` s'est arrêté
à `_sum_to` avec l'argument `R0 = 10` ; le deuxième à la ligne 35, dans la boucle, au premier
passage (`R1`, le total cumulé, vaut 1, tout comme le compteur `R2`), alors que rien n'a encore été
stocké. `tbreak _show` a posé un point d'arrêt à usage unique sur le code d'affichage et
`unbreak 1` a supprimé le point d'arrêt de la ligne 35 (le deuxième de la liste), si bien que le
dernier `continue` a exécuté toute la boucle et s'est arrêté à `_show`, où `result` vaut 55.
Notez qu'un point d'arrêt s'arrête *avant* l'exécution de son instruction : à la ligne 35, le
stockage dans `VAR_COUNT` n'a pas encore eu lieu.

### Les commandes que vous utiliserez

| Commande | Ce qu'elle fait |
|---|---|
| `break LABEL`, `break FILE:LINE`, `break 0xADDR` | s'arrête **avant** l'exécution de cette instruction. Une ligne qui ne contient pas de code est reportée sur la suivante qui en contient, et la commande le signale |
| `tbreak ...`, `unbreak N`, `break` | un point d'arrêt à usage unique ; supprimer le point d'arrêt numéro N ; les lister |
| `continue` | exécute jusqu'à un point d'arrêt, un point de surveillance, une erreur ou `HLT` |
| `step`, `next` | une instruction ; `next` exécute un `call` jusqu'à son retour |
| `run N` | exécute pendant N trames (un point d'arrêt l'interrompt plus tôt) |
| `finish` | exécute jusqu'au retour de la fonction en cours (nécessite des cadres `BP` : voir plus bas) |
| `print/fmt X`, `x/fmt X [COUNT]` | affiche un registre, un port, un mot, une étiquette ; `x` affiche COUNT mots. Formats : `/d` signé, `/u`, `/x` `/X` hexadécimal, `/b`, `/o`, `/f` flottant, `/s` chaîne, `/D` décodé comme instruction |
| `display/fmt X` | réaffiche X à chaque arrêt |
| `watch LOC OP VALUE` | s'arrête dès qu'une condition *devient* vraie (registres, ports, mots de RAM) ; `watch/d` compare en signé |
| `label 0xADDR NAME` | donne un nom à une adresse (une variable en RAM, par exemple) |
| `set R1=5`, `set 0x00000010=7` | modifie un registre ou un mot |
| `asm [@ADDR] INSTR` | assemble une instruction et la met en place (ou `-x` : l'exécute une fois) |
| `screenshot [FILE]` | enregistre l'écran au format PNG |
| `list`, `bt`, `frame`, `up`, `down` | source et pile d'appels |
| `quit [N]` | quitte, avec le code de sortie N |

Certaines de ces commandes obéissent à des règles qu'il faut connaître.

**Adresses.** Un nombre d'au plus trois chiffres hexadécimaux est un numéro de *port* d'E/S ; au-delà,
c'est une adresse mémoire. Ainsi `print 0x1` désigne le port 1, `TIM_CurrentTime`, et non le mot 1 de
la RAM. Écrivez `0x00000001`, `ram:0x1` ou donnez au mot un nom avec `label` :

```sh
$ printf 'label 0x00000001 count\nbreak _show\ncontinue\nprint/d 0x1\nprint/d ram:0x1\nprint/d count\nquit\n' | v32sim -B $BIOS --fast -q --fixed-clock bin/sum.v32 2>&1
[breakpoint] triggered on 0x20000006 (sum.asm:17 in _show)
0x001/d: 4 (TIM_CurrentTime)
0x00000001/d: 10
count(0x00000001)/d: 10
```

(`-q` est le mode batch, décrit plus bas. La première valeur est l'horloge de la console *simulée*,
c'est pourquoi elle ne vaut pas 10 ; `--fixed-clock` la rend reproductible.)

Les **points de surveillance** se déclenchent sur front (au changement) et sont vérifiés après chaque
instruction. Ils répondent à la question « qui modifie ceci ? ».
[`sessions/watch.cmd`](examples/ch15-debugging/sessions/watch.cmd) s'arrête dès que le mot à
l'adresse 1 devient 5, et affiche l'instruction qui suit l'écriture :

```sh
$ cat sessions/watch.cmd
# a watchpoint: stop the moment the word at address 1 (VAR_COUNT) becomes 5
break _main
continue
watch 0x00000001 = 5
continue
print/d R1
print/d ram:0x1
quit
$ v32sim -B $BIOS --fast -q --source bin/sum.v32 < sessions/watch.cmd 2>&1
[breakpoint] triggered on 0x20000000 (sum.asm:13 in _main)
Watchpoint set: [0x00000001] == 0x00000005
[wpoint] triggered: [0x00000001] == 0x00000005 (current: 0x00000005 vs 0x00000005)
R1/d: 15
0x00000001/d: 5
```

**Décodage.** `x/D _sum_loop 6` affiche six instructions à partir d'une étiquette, telles que v32sim
comprend les mots machine ; `print/D R2` décode le mot d'instruction contenu dans un registre (une
erreur CPU laisse l'instruction fautive dans `R2`, comme le montre la [suite](#erreurs-cpu)) :

```sh
$ printf 'x/D _sum_loop 6\nquit\n' | v32sim -B $BIOS --fast -q bin/sum.v32 2>&1
0x20000020/D: IADD R1, R2
0x20000021/D: MOV [0x00000001], R2
0x20000023/D: IADD R2, 0x00000001
0x20000025/D: MOV R3, R2
0x20000026/D: ILE R3, R0
0x20000027/D: JT R3, _sum_loop
```

### Pas à pas au niveau du source et piles d'appels

`--source` affiche la ligne de source à chaque arrêt. `-L src` (ou `set mode = src`) fait avancer
`step` et `next` par ligne de source plutôt que par instruction, ce qui est utile quand une ligne de
source correspond à plusieurs instructions, comme une macro. Pour de l'assembleur simple, le mode
instruction est en général plus clair.

`bt`, `up`, `down` et `finish` suivent la chaîne des cadres `BP` : ils sont donc utiles quand vos
routines commencent par `push BP` / `mov BP, SP` comme le code compilé
([la convention d'appel](../asmref.fr.md#convention-dappel)), et seulement approximatifs dans le cas
contraire, comme dans `sum.asm`, où cette chaîne n'existe pas. Au chapitre 16, C et assembleur
partagent les cadres et `bt` affiche les deux langages dans une même pile.

### Mode batch : scripts et tests

Une session de débogage est un bon moyen de trouver un bogue, mais un mauvais moyen d'en *conserver*
la connaissance. Les mêmes commandes, fournies sur l'entrée standard, forment un script. `-q`
(`--batch`) produit une sortie exploitable par un script : pas d'invite ni d'écho, pas de ligne
d'instruction après chaque arrêt, pas de résumé des registres ; ce qu'affichent `print` et ses
semblables va sur stdout, tandis que les accusés de réception (« `[breakpoint] triggered ...` »)
vont sur stderr. La fin de l'entrée termine l'exécution.

```sh
$ printf 'break _sum_to\ncontinue\nprint/d R0\nquit\n' | v32sim -B $BIOS --fast -q bin/sum.v32
[breakpoint] triggered on 0x2000001A (sum.asm:29 in _sum_to)
R0/d: 10
$ printf 'break _sum_to\ncontinue\nprint/d R0\nquit\n' | v32sim -B $BIOS --fast -q bin/sum.v32 2>/dev/null
R0/d: 10
```

`expect` transforme un `print` en vérification : il ne dit rien quand la condition est vraie et,
quand elle est fausse, termine l'exécution avec le code de sortie 1. C'est exactement ce qu'il faut
pour un test :

```sh
$ printf 'break _show\ncontinue\nexpect ram:0x0 == 55\nquit\n' | v32sim -B $BIOS --fast -q bin/sum.v32; echo "exit status $?"
[breakpoint] triggered on 0x20000006 (sum.asm:17 in _show)
exit status 0
$ printf 'break _show\ncontinue\nexpect ram:0x0 == 56\nquit\n' | v32sim -B $BIOS --fast -q bin/sum.v32; echo "exit status $?"
[breakpoint] triggered on 0x20000006 (sum.asm:17 in _show)
[expect] FAILED: [0x00000000] == 0x00000038 (the two sides are 0x00000037 and 0x00000038)
exit status 1
```

`-b LABEL` sur la ligne de commande pose un point d'arrêt avant la première invite. `-C FILE` lit un
fichier de commandes au lieu de l'entrée standard ; avec la version `20261128-dev` de v32sim, il
exécute `continue` et `run N` comme le fait un script sur l'entrée standard (les versions antérieures
relançaient tout le fichier depuis le début au premier `continue`, si bien qu'il fallait envoyer les
commandes suivantes par un tube). Avec un `show.cmd` contenant `break _show`, `continue`,
`print/d ram:0x0` et `quit` :

```sh
$ v32sim -B $BIOS --fast -q -C show.cmd bin/sum.v32 </dev/null
[breakpoint] triggered on 0x20000006 (sum.asm:17 in _show)
0x00000000/d: 55
```

`-x` (`--exit-status`) fait indiquer par le code de sortie comment l'exécution s'est terminée : 0 le
programme a exécuté `HLT`, 2 la limite de trames `--max-frames` a été atteinte, 3 une erreur CPU
(l'exécution s'arrête là au lieu d'entrer dans le gestionnaire du BIOS), 1 une vérification a
échoué. Avec `-r` (exécuter, sans invite), on obtient une exécution complète sans affichage :

```sh
$ v32sim -B $BIOS --fast -q -r -x --max-frames=300 --dump=2@0 bin/sum.v32 </dev/null; echo "exit status $?"
55
10
exit status 2
```

`--dump=N@ADDR` affiche N mots de RAM sous forme d'entiers signés à la fin de l'exécution : ici les
deux variables, la somme (55) et le dernier nombre ajouté (10). `--seed` et `--fixed-clock` rendent
les exécutions reproductibles.

### Regarder l'écran

`--screenshot-at=FRAMES` enregistre l'écran après ces trames *de la cartouche* (la trame 0 est la
première trame de la cartouche ; le logo du BIOS ne compte pas, mais `--max-frames` le compte, alors
prévoyez assez de marge), et `--screenshot-file=PATTERN` leur donne un nom (`%d` est la trame).
`--input='Start@60-62,Up@100-140'` maintient des boutons de la manette pendant les trames indiquées
(`--input2` pour la seconde manette) ; c'est ainsi qu'un test appuie sur des boutons. Dans une
session, `screenshot FILE` prend une image à l'arrêt en cours. Le moteur de rendu modélise le GPU de
la console, y compris son budget de pixels, si bien que l'image montre ce que montrerait la vraie
machine.

```sh
$ v32sim -B $BIOS --fast -q -r -x --max-frames=300 --screenshot-at=30 --screenshot-file=obj/sum-%d.png bin/sum.v32 </dev/null
[screenshot] frame 30: wrote obj/sum-30.png
```

Deux aides pour juger des positions : `--screengrid=40x40` superpose une grille annotée aux captures
d'écran (`--noextra` la retire), et `--highlight=T:R` entoure chaque dessin de la région R de la
texture T (`bios:R` pour la texture du BIOS).

### Est-on arrivé jusque-là ? `--expect-reach`

`--expect-reach LABEL[,LABEL...]` indique quel code une exécution doit atteindre. Si le CPU arrive à
l'une des étiquettes, v32sim affiche `EXPECT REACHED`, s'arrête et sort avec 0 ; si l'exécution se
termine autrement, il affiche `EXPECT MISSED` et sort avec 1. Cela ne demande aucune invite : c'est
donc un test en une ligne, et la première chose à essayer sur un programme qui « ne fait rien » :

```sh
$ v32sim -B $BIOS --fast -q -r -x --max-frames=300 --expect-reach _show bin/sum.v32 </dev/null; echo "exit status $?"
EXPECT REACHED _show frame=251 ip=0x20000006
exit status 0
```

### Quel est le poids d'une trame ? `--frame-stats`

`--frame-stats=FILE` écrit une ligne CSV par trame (cycles utilisés sur les 250 000 d'une trame,
pixels GPU par rapport au budget, et si la trame s'est terminée par `wait` (`w`) ou par épuisement
du budget (`b`)) et affiche un résumé sur stderr. `--frame-stats-skip=N` exclut du résumé les N
premières trames, celles du logo du BIOS ; `--frame-stats-top=0` masque la liste des régions. C'est
ainsi que l'on répond à « est-ce trop lent ? » avec un chiffre (le chapitre 7 explique le budget).
Pour `sum.asm` :

```sh
$ v32sim -B $BIOS --fast -q -r -x --max-frames=400 --frame-stats=obj/sum.csv --frame-stats-skip=260 --frame-stats-top=0 bin/sum.v32 </dev/null 2>&1 | grep 'frame-stats\] \(cpu\|gpu\):\|cpu.cycles\|gpu.pixels'
[frame-stats] cpu: mean 0.05%  p95 0.05%  max 0.05%  frames at 100%: 0
[frame-stats] gpu: mean 5.63%  p95 5.63%  max 5.63%  frames at 100%: 0
[frame-stats] cpu.cycles              113.00     113     113     113     113        15820
[frame-stats] gpu.pixels           116800.00  116800  116800  116800  116800     16352000
```

`--profile-top=N` (avec `--profile-by=function`) indique où le CPU a dépensé ses instructions, ce
qui permet de trouver la boucle dans laquelle un programme est coincé ; un exemple figure dans
[Bogues courants](#bogues-courants).

### `-e` : s'arrêter avant une erreur

Avec `-e` (`--errorcheck`), v32sim vérifie chaque instruction avant son exécution et signale celles
que le CPU refusera, pendant que vous avancez pas à pas. Avancez jusqu'au `mov` fautif de l'exemple
de la section suivante : la ligne indique ce qui est sur le point de mal tourner, au niveau de
l'instruction elle-même plutôt qu'à l'écran du BIOS :

```sh
$ v32as -g -DERR=1 --build-scripts -o obj/cpu-errors.vbin cpu-errors.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ printf 'break _main\ncontinue\nstep\nstep\nstep\nstep\nstep\nstep\nstep\nquit\n' | v32sim -B $BIOS --fast -e --source bin/cpu-errors.v32 2>&1 | grep -A1 'cpu-errors.asm:21'
  ASM cpu-errors.asm:21:     mov   [_main], R1               ; 1 InvalidMemoryWrite: the cartridge is read-only
[2000000B] 4E 03 40 00 MOV   [0x20000000],    R1 [!]MEMORY WRITE[!]
```

## Erreurs CPU

Le CPU peut refuser une instruction de onze façons (le [tableau complet](../asmref.fr.md#codes-derreur-du-cpu)
les énumère). Ce n'est pas une exception que l'on peut intercepter : le CPU enregistre l'erreur dans
des registres et saute au premier mot du BIOS, le **vecteur d'erreur**, qui dessine un écran et
s'arrête.

| Code | Nom | Déclenchée par | Exemple dans `cpu-errors.asm` |
|---|---|---|---|
| 0 | InvalidMemoryRead | lecture hors de la RAM, du BIOS, de la cartouche ou de la carte | `mov R2, [R1]` avec `R1 = 0x400000` |
| 1 | InvalidMemoryWrite | écriture hors de la RAM ou de la carte : **la cartouche et le BIOS sont en lecture seule** | `mov [_main], R1` |
| 2 | InvalidPortRead | `in` depuis un port en écriture seule | `in R1, GPU_Command` |
| 3 | InvalidPortWrite | `out` vers un port en lecture seule | `out GPU_RemainingPixels, R1` |
| 4 | StackOverflow | `push`/`call` sans place restante sur la pile (sous l'adresse 0 de la RAM) | une routine qui s'appelle elle-même |
| 5 | StackUnderflow | `pop`/`ret` au-delà de la fin de la RAM | `ret` avec une pile vide |
| 6 | DivisionError | `idiv`, `imod`, `fdiv`, `fmod` par zéro | `idiv R1, R2`, `R2 = 0` |
| 7 | ArcCosineError | `acos` hors de -1.0 à 1.0 | `acos` de 2.0 |
| 8 | ArcTangent2Error | `atan2` de 0 et 0 | |
| 9 | LogarithmError | `log` de zéro ou d'un nombre négatif | |
| 10 | PowerError | `pow` d'une base négative à un exposant fractionnaire | |

Notez que **la division flottante par zéro est elle aussi une erreur, et ne donne pas l'infini**, et
qu'un saut vers une adresse qui n'est pas du code réussit : l'erreur survient à la lecture de
l'instruction suivante, un pas après la cause.

[`cpu-errors.asm`](examples/ch15-debugging/cpu-errors.asm) peut provoquer chacune d'elles : `-DERR=n`
en choisit une avec `%if`. Il commence par effacer l'écran en bleu et place des valeurs
reconnaissables dans `R5` et `R6`, pour que vous puissiez constater que le programme a démarré et
que les registres ci-dessous sont l'œuvre du CPU. Compilez l'erreur 6 :

```sh
$ v32as -g -DERR=6 --build-scripts -o obj/cpu-errors.vbin cpu-errors.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
```

### Ce que le CPU laisse derrière lui

Lancez-le sans affichage avec `-x` : l'exécution s'arrête à l'erreur au lieu d'entrer dans le BIOS :

```sh
$ v32sim -B $BIOS --fast -r -x --max-frames=300 bin/cpu-errors.v32 </dev/null; echo "exit status $?"
[v32sim] system error 6 at IP=0x2000000D
------------------------------------
IP: 0x2000000D
IR: 0xA4240000
IV: 0x00000000
------------------------------------
SYSTEM HALTED
exit status 3
```

Sans `-x`, dans une session, v32sim s'arrête au début du gestionnaire d'erreur du BIOS, avec le
rapport du CPU dans `R0` à `R3` : le code d'erreur, l'adresse *suivant* l'instruction fautive (mot
immédiat compris), le mot d'instruction fautif et son immédiat.
[`sessions/error-screen.cmd`](examples/ch15-debugging/sessions/error-screen.cmd) les lit, laisse le
gestionnaire dessiner, et prend une capture d'écran :

```sh
$ cat sessions/error-screen.cmd
# a CPU error stops v32sim at the start of the BIOS error handler: read what the CPU left in R0-R3
continue
print R0
print R1
print R2
print R3
print/D R2
# the handler is CALL (2 words), WAIT, HLT: stop at the WAIT, when its screen is drawn
break 0x10000002
continue
screenshot obj/error-screen.png
quit
$ v32sim -B $BIOS --fast -q bin/cpu-errors.v32 < sessions/error-screen.cmd
R0: 0x00000006
R1: 0x2000000E
R2: 0xA4240000
R3: 0x00000000
R2/D: IDIV R1, R2
[breakpoint] triggered on 0x10000002
[screenshot] wrote obj/error-screen.png
```

`R0 = 6` correspond à `DivisionError`. `R1 = 0x2000000E` est l'adresse qui suit l'`idiv` (l'instruction
se trouve donc à `0x2000000D`, sur un mot : elle n'a pas d'immédiat) ; cherchez-la dans le listing ou
avec `break`/`x/D`. `R2` se décode en `IDIV R1, R2`, et `R3` est son immédiat, nul ici.

![L'écran d'erreur du BIOS pour une division par zéro](images/ch15-error-division.png)

L'écran du BIOS affiche le nom de l'erreur, une phrase qui la décrit, et les trois nombres que vous
venez de lire dans les registres : le pointeur d'instruction (l'adresse qui suit l'instruction
fautive), le mot d'instruction et l'immédiat. Si vous ne disposez que de l'écran, par exemple dans le
rapport d'un utilisateur, vous avez tout ce qu'il faut : cherchez `Instruction Pointer - 1` (ou - 2
quand l'instruction a un immédiat) dans votre fichier `.debug` et vous tombez sur la ligne fautive :

```sh
$ grep -n '0x2000000D' obj/cpu-errors.vbin.debug
8:0x2000000D,cpu-errors.asm,35
```

L'écran d'erreur est le même pour toutes les erreurs, à part le texte. Les titres sont :
`INVALID MEMORY READ` (0), `INVALID MEMORY WRITE` (1), `INVALID PORT READ` (2), `INVALID PORT WRITE` (3),
`STACK OVERFLOW` (4), `STACK UNDERFLOW` (5), `DIVISION BY ZERO` (6), `ARC COSINE OUT OF RANGE` (7),
`ARC TANGENT NOT DEFINED` (8), `LOGARITHM OUT OF RANGE` (9) et `POWER HAS NO REAL SOLUTION` (10).

### Le même programme, toutes les erreurs

Le contenu des registres pour chacune d'elles, avec le même programme compilé pour chaque valeur de
`-DERR` (testé avec v32sim ; l'erreur 5 règle d'abord `SP`, car le BIOS laisse quelques mots à lui
sur la pile) :

| ERR | R0 | R1 (IP suivant) | R2 (instruction) | R3 (immédiat) |
|---|---|---|---|---|
| 0 | `0x00000000` | `0x2000000C` | `0x4C42C000` | `0x00400000` |
| 1 | `0x00000001` | `0x2000000D` | `0x4E034000` | `0x20000000` |
| 2 | `0x00000002` | `0x2000000A` | `0x5C200200` | `0x00005678` |
| 3 | `0x00000003` | `0x2000000C` | `0x60020201` | `0x00000005` |
| 4 | `0x00000004` | `0x20000010` | `0x0E000000` | `0x2000000E` |
| 5 | `0x00000005` | `0x00000000` | `0x10000000` | `0x003FFFFF` |
| 6 | `0x00000006` | `0x2000000E` | `0xA4240000` | `0x00000000` |
| 7 | `0x00000007` | `0x2000000C` | `0xF0200000` | `0x40000000` |
| 8 | `0x00000008` | `0x2000000E` | `0xF4240000` | `0x00000000` |
| 9 | `0x00000009` | `0x2000000C` | `0xF8200000` | `0x00000000` |
| 10 | `0x0000000A` | `0x2000000E` | `0xFC240000` | `0x3F000000` |

Deux particularités méritent d'être connues. Pour l'erreur 2, l'immédiat (`0x5678`) est **périmé** :
`in` n'a pas d'immédiat, donc `R3` contient encore celui de l'instruction précédente. Et pour
l'erreur 4, l'immédiat est l'adresse de la routine qui s'appelait elle-même, `_recurse`.

## Bogues courants

La plupart des bogues en assembleur appartiennent à une poignée de familles. Ce tableau en est la
carte ; les exemples détaillés ci-dessous sont ceux dont la détection n'est pas évidente. Chacun est
un programme de `examples/ch15-debugging/` qui se compile bogué par défaut et corrigé avec
`-DFIXED`, si bien que la différence entre les deux est la correction.

| Symptôme | Cause probable | Comment la trouver |
|---|---|---|
| Seule la première itération d'une boucle semble s'exécuter | une routine écrase un registre de l'appelant | `watch/d R1 > 5` ; vérifiez la convention sur les registres |
| Le programme s'arrête (ou part dans le décor) au retour d'un appel | pile déséquilibrée : un `ret` qui tombe sur des données | comparez `SP` à l'entrée et à la sortie ; `--warn-halt` |
| Écran figé, aucune erreur, le programme « ne fait rien » | une boucle infinie qui n'atteint jamais `wait` | `--expect-reach`, `--profile-top` |
| Animation bien trop rapide, scintillement, GPU à « 100 % » | pas de `wait` dans la boucle principale | `--frame-stats` affiche des trames `b` |
| Un nombre énorme (`5368709xx`) à la place d'une valeur | une adresse au lieu de son contenu (`mov R0, _tab` contre `mov R0, [_tab]`) | lisez l'instruction avec `x/D` |
| Toujours 0 en lisant une variable | `mov R0, VAR_X` charge l'*adresse* de la variable (0) | idem |
| Rien n'est dessiné, ou la taille est fausse | un entier écrit dans un port flottant (échelle, angle), ou un flottant dans un port entier | `print/f`, `print/x` du registre |
| Une boucle qui ne finit jamais, ou finit tout de suite, après une comparaison | `ilt R2, 10` *remplace* R2 par 0 ou 1 | parcourez la boucle pas à pas |
| `INVALID MEMORY WRITE` | écriture vers une étiquette en ROM, ou via un pointeur erroné | les registres d'erreur, puis le listing |
| Nombre faux d'un facteur | `0777` est en octal | l'avertissement que vous avez fait taire |
| Fonctionne dans le simulateur, bizarre à la première trame seulement | une variable supposée valoir 0 au démarrage : la RAM n'est pas effacée | initialisez-la dans `_main` |

### Une routine qui détruit un registre

[`bug-clobber.asm`](examples/ch15-debugging/bug-clobber.asm) dessine six carrés alignés avec une
boucle dont le compteur est dans `R1`. La routine qu'elle appelle, `_draw_cell`, reçoit le numéro de
la case dans `R1` et, quelques instructions plus loin, utilise `R1` comme registre de travail pour
la coordonnée *y*. Le résultat est à gauche de cette image, la version corrigée à droite :

![À gauche : un seul carré. À droite : six](images/ch15-bug-symptoms.png)

(La figure contient aussi les bogues de flottant et d'adresse ci-dessous ; chaque paire montre
« bogue, puis corrigé ».) Comme le compteur de boucle devient 150, `iadd R1, 1` le porte à 151,
`151 < 6` est faux, et la boucle se termine discrètement après le premier passage : rien ne plante.
Dans une session, comptez les passages. L'étiquette de la boucle est atteinte une fois par case,
donc `R1` devrait valoir 0, 1, 2, ... mais le second `continue` ne s'y arrête jamais :

```sh
$ v32as -g --build-scripts -o obj/bug-clobber.vbin bug-clobber.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ cat sessions/clobber.cmd
# the loop label is reached once per cell: R1 should count 0, 1, 2 ...
break _cells
continue
print/d R1
run 3
print/d R1
print IP
quit
$ v32sim -B $BIOS --fast -q --source bin/bug-clobber.v32 < sessions/clobber.cmd 2>&1
[breakpoint] triggered on 0x20000007 (bug-clobber.asm:12 in _cells)
R1/d: 0
R1/d: 151
IP: 0x20000011
```

Un meilleur outil est le point de surveillance, qui trouve l'instruction coupable sans qu'il faille
savoir où chercher : « arrête-toi quand `R1` dépasse 5 ».

```sh
$ cat sessions/clobber-watch.cmd
# let the machine find the culprit: stop the moment R1 jumps above 5
break _main
continue
watch/d R1 > 5
continue
print/d R1
print IP
quit
$ v32sim -B $BIOS --fast -q --source bin/bug-clobber.v32 < sessions/clobber-watch.cmd 2>&1
[breakpoint] triggered on 0x20000000 (bug-clobber.asm:9 in _main)
Watchpoint set: R1 > 0x00000005 [signed]
[wpoint] triggered: R1 > 0x00000005 [signed] (current: 0x00000096 vs 0x00000005)
R1/d: 150
IP: 0x2000001A
```

Il s'arrête avec `R1 = 150` et `IP = 0x2000001A`, juste après l'instruction `mov R1, 150`
(`x/D 0x20000018 2`, ou le fichier `.debug`, indique de quelle ligne il s'agit). La correction est
la convention du chapitre 4 : une routine préserve tous les registres qu'elle ne renvoie pas, donc
empilez ce que vous utilisez et dépilez-le ensuite (la branche `-DFIXED` du fichier). Un commentaire
en tête de la routine listant ce qu'elle écrase aurait aussi évité le problème.

```sh
$ v32as -g -DFIXED --build-scripts -o obj/bug-clobber.vbin bug-clobber.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ v32sim -B $BIOS --fast -q bin/bug-clobber.v32 < sessions/clobber.cmd 2>&1
[breakpoint] triggered on 0x20000007 (bug-clobber.asm:12 in _cells)
R1/d: 0
[breakpoint] triggered on 0x20000007 (bug-clobber.asm:12 in _cells)
R1/d: 1
IP: 0x20000007
```

Cette fois, le point d'arrêt est de nouveau atteint après le premier `run`, et `R1` vaut 1 : la
boucle compte. (Dans la version boguée, le même script exécutait trois trames sans jamais s'arrêter
de nouveau, et finissait avec le compteur à 151 dans la boucle d'attente.)

### Une pile déséquilibrée

[`bug-stack.asm`](examples/ch15-debugging/bug-stack.asm) : `_find` empile deux registres, et l'une de
ses deux sorties (la sortie anticipée, quand la valeur est trouvée) oublie de les dépiler. `ret`
dépile alors *le registre sauvegardé* et saute à cette valeur. Ici, elle valait 0, une adresse en
RAM dont le premier mot est 0, c'est-à-dire l'opcode de `HLT`. Le programme s'arrête tout
simplement : aucun écran d'erreur.

```sh
$ v32as -g --build-scripts -o obj/bug-stack.vbin bug-stack.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ v32sim -B $BIOS --fast -q -r -x --warn-halt --max-frames=400 bin/bug-stack.v32 </dev/null; echo "exit status $?"
[HLT] the program executed HLT at 0x00000000 after 250 frames: the emulator stops here
exit status 0
```

`--warn-halt` donne l'indice : le programme a exécuté `HLT` à `0x00000000`, en RAM, et personne n'a
écrit de `hlt` à cet endroit. Un `ret` qui atterrit en RAM est la signature d'une pile déséquilibrée.
Pour trouver où, surveillez `SP` : il doit être identique au début de `_main` et, après un appel, à
l'instruction qui suit cet appel. La session s'arrête au début de `_main`, au début de `_find` et à
la sortie anticipée :

```sh
$ cat sessions/stack.cmd
# what does SP look like at the start of main, inside the routine and at the way out?
break _main
break _find
break _find_found
continue
print SP
continue
print SP
continue
print SP
# step over "mov R0, R2": the next instruction is the early "ret"
step
print [SP]
step
print IP
quit
$ v32sim -B $BIOS --fast -q --source bin/bug-stack.v32 < sessions/stack.cmd 2>&1
[breakpoint] triggered on 0x20000000 (bug-stack.asm:12 in _main)
R15(SP): 0x003FFFF0
[breakpoint] triggered on 0x20000015 (bug-stack.asm:25 in _find)
R15(SP): 0x003FFFEF
[breakpoint] triggered on 0x2000002B (bug-stack.asm:41 in _find_found)
R15(SP): 0x003FFFED
[R15(SP)>0x003FFFED]: 0x00000000
IP: 0x00000000
```

Dans `_main`, `SP` vaut `0x003FFFF0`. Un `call` empile l'adresse de retour (`0x...EF`) et `_find` en
empile deux de plus (`0x...ED`) : à la sortie anticipée, deux mots sont donc encore sur la pile. Le
mot que `ret` va dépiler est `0` (le `R3` de l'appelant), et le pas suivant atterrit à
`IP = 0x00000000`. La correction consiste à n'avoir qu'une seule sortie, pour que tous les chemins
exécutent les mêmes dépilements (la compilation `-DFIXED`). Règles empiriques : chaque `push` a
besoin de son `pop` sur *tous* les chemins ; ne faites pas de `ret` au milieu d'une routine ; faites
des sorties anticipées un `jmp` vers l'épilogue.

### Une boucle qui ne finit jamais

[`bug-compare.asm`](examples/ch15-debugging/bug-compare.asm) est `sum.asm` avec une seule ligne
modifiée : la condition de boucle est `ile R2, R0` au lieu de copier `R2` d'abord. Une comparaison
**écrit son résultat dans son premier opérande**, donc `R2`, le compteur, est remplacé par 0 ou 1,
le test reste vrai et la boucle tourne indéfiniment sans atteindre `wait` ni le code qui affiche.
L'écran reste noir. Le détecteur pour « il ne fait rien » est `--expect-reach` sur l'étiquette que
le programme devrait atteindre, et le profileur vous dit où il se trouve :

```sh
$ v32as -g --build-scripts -o obj/bug-compare.vbin bug-compare.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ v32sim -B $BIOS --fast -q -r -x --max-frames=300 --expect-reach _show --profile-top=4 --profile-by=function bin/bug-compare.v32 </dev/null; echo "exit status $?"
EXPECT MISSED _show
# 12536059 instructions executed; hottest functions:
    12499931  99.7%      4 addresses  _sum_loop  (from 0x2000001E)
       36124   0.3%    629 addresses  (no label, BIOS)  (from 0x10000004)
           2   0.0%      2 addresses  _main  (from 0x20000000)
           2   0.0%      2 addresses  _sum_to  (from 0x2000001A)
exit status 1
```

`EXPECT MISSED _show`, et 99,7 % des 12,5 millions d'instructions exécutées dans `_sum_loop` : la
boucle ne se termine pas. (C'est la limite de trames qui a arrêté l'exécution : le programme
n'attend jamais, donc la trame du BIOS l'interrompt tous les 250 000 cycles et la trame suivante
reprend la même boucle.) La correction copie le registre avant de comparer, comme le fait `sum.asm`.

### Pas de `wait` dans la boucle principale

[`bug-nowait.asm`](examples/ch15-debugging/bug-nowait.asm) fait glisser un carré d'un pixel à chaque
passage de boucle, mais la boucle n'a pas de `wait`. Sans lui, le CPU ne rend pas la main en fin de
trame : la boucle s'exécute des milliers de fois par trame et le carré file à toute allure ; le GPU
reçoit lui aussi des milliers de dessins par trame et son budget de pixels s'épuise. v32sim le
montre en chiffres (la dernière colonne du CSV, `b`, signifie que la trame s'est terminée en
épuisant les 250 000 cycles au lieu de passer par `wait`) :

```sh
$ v32as -g --build-scripts -o obj/bug-nowait.vbin bug-nowait.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ v32sim -B $BIOS --fast -q -r -x --max-frames=400 --frame-stats=obj/nowait.csv --frame-stats-skip=260 --frame-stats-top=0 bin/bug-nowait.v32 </dev/null 2>&1 | grep 'frame-stats\] \(cpu\|gpu\):'
[frame-stats] cpu: mean 100.00%  p95 100.00%  max 100.00%  frames at 100%: 140
[frame-stats] gpu: mean 100.00%  p95 100.00%  max 100.00%  frames at 100%: 140
$ sed -n 290,291p obj/nowait.csv | cut -d, -f1-6
289,250000,100.00,2073600,100.00,b
290,250000,100.00,2073600,100.00,b
```

et corrigé (`-DFIXED` : un `wait` dans la boucle) :

```sh
$ v32as -g -DFIXED --build-scripts -o obj/bug-nowait.vbin bug-nowait.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ v32sim -B $BIOS --fast -q -r -x --max-frames=400 --frame-stats=obj/nowait.csv --frame-stats-skip=260 --frame-stats-top=0 bin/bug-nowait.v32 </dev/null 2>&1 | grep 'frame-stats\] \(cpu\|gpu\):'
[frame-stats] cpu: mean 0.01%  p95 0.01%  max 0.01%  frames at 100%: 0
[frame-stats] gpu: mean 5.64%  p95 5.64%  max 5.64%  frames at 100%: 0
$ sed -n 290,291p obj/nowait.csv | cut -d, -f1-6
289,37,0.01,117040,5.64,w
290,37,0.01,117040,5.64,w
```

37 cycles par trame sur 250 000. Si un vrai jeu affiche « frames at 100% » dans le résumé alors
qu'il a un `wait`, il est trop lent pour tenir 60 images par seconde : examinez la routine la plus
lourde avec `--profile-top`.

### Un entier là où il faut un flottant

Les ports d'échelle et de rotation du GPU, ainsi que les instructions flottantes (`fadd`, `fmul`,
`cif`, ...), prennent des flottants IEEE-754. Un entier 300 stocké dans un registre a pour motif
binaire `0x0000012C`, qui, lu comme un flottant, vaut environ 4,2e-43 : un rectangle agrandi de ce
facteur n'a aucune taille. [`bug-float.asm`](examples/ch15-debugging/bug-float.asm) demande un
rectangle de 300 x 100 et ne dessine rien (la paire du milieu de la figure ci-dessus). Les
corrections sont une constante flottante (`mov R0, 300.0`, que l'assembleur écrit sous forme de bits
du flottant) ou la conversion d'un entier calculé avec `cif`. Ce qui trahit le problème, ce sont
`print/f R0` et `print/x R0`, qui montrent le même mot en tant que flottant et en tant que bits :

```sh
$ v32as -g --build-scripts -o obj/bug-float.vbin bug-float.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ printf 'break _main\ncontinue\nbreak bug-float.asm:24\ncontinue\nprint/f R0\nprint/x R0\nquit\n' | v32sim -B $BIOS --fast -q bin/bug-float.v32 2>&1
[breakpoint] triggered on 0x20000000 (bug-float.asm:10 in _main)
[break] 0x20000012 (bug-float.asm:24 in _main)
[breakpoint] triggered on 0x20000012 (bug-float.asm:24 in _main)
R0/f: 0.0000
R0/x: 0x0000012c
```

Un 300 qui s'affiche `0.0000` et `0x0000012c` n'est pas un flottant 300.

(Notez que `fadd R0, 1` convertit *bien* le 1 en flottant pour vous : les instructions flottantes
prennent un immédiat décimal comme un flottant. Seuls les ports et un `mov` d'un entier simple ne le
font pas.) L'erreur inverse, un flottant là où il faut un entier (un port de coordonnée), est tout
aussi invisible.

### Une adresse là où il faut une valeur

[`bug-address.asm`](examples/ch15-debugging/bug-address.asm) affiche deux nombres. Il affiche
`536870941` et `0` alors qu'il devrait afficher `20` et `7` (la paire du bas de la figure). En
assembleur, un nom seul est sa valeur et les crochets désignent la mémoire : `mov R2, _table+1`
charge l'**adresse** de la deuxième entrée de la table, une adresse en ROM (`0x2000001D` vaut
536 870 941), et `mov R2, VAR_SCORE` charge le **nombre** auquel `VAR_SCORE` a été défini par
`%define`, soit 0. Les lectures correctes sont `mov R2, [_table+1]` et `mov R2, [VAR_SCORE]`.
Regardez l'instruction plutôt que votre intention :

```sh
$ v32as -g --build-scripts -o obj/bug-address.vbin bug-address.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ printf 'x/D _show 8\nquit\n' | v32sim -B $BIOS --fast -q bin/bug-address.v32 2>&1
0x20000004/D: MOV R0, 0xFF400000
0x20000006/D: OUT GPU_ClearColor, R0
0x20000007/D: OUT GPU_Command, GPUCommand_ClearScreen
0x20000009/D: MOV R2, 0x2000001D
0x2000000B/D: MOV R0, 0x00000014
0x2000000D/D: MOV R1, 0x00000014
0x2000000F/D: CALL _print_int
0x20000011/D: MOV R2, 0x00000000
```

### Écrire dans la ROM

La cartouche est en lecture seule. Toutes les tables `string`, `integer` et `pointer` y résident :
une écriture vers une étiquette (`mov [_counter], R0`) échoue donc avec `INVALID MEMORY WRITE`
(erreur 1 ; essayez avec `-DERR=1` ci-dessus). Les variables ont leur place en RAM : un bloc de
`%define` (chapitre 4), ou une copie de la table en RAM avec `movs` (chapitre 14). Il en va de même
pour le code qui se modifie lui-même, qui doit s'exécuter depuis la RAM (chapitre 16).

### En bref, d'autres encore

- **RAM non initialisée.** Ne comptez pas sur une RAM à zéro au démarrage de la cartouche (v32sim la
  démarre à zéro, ce qui masque le bogue) ; donnez une valeur à chaque variable que lit votre
  première trame. Un bogue qui n'apparaît qu'à la première trame, ou seulement après une
  réinitialisation, c'est celui-là.
- **Récursion incontrôlée.** La pile croît vers le bas depuis `0x003FFFFF` ; une routine qui
  s'appelle elle-même sans fin la consomme entièrement et se termine en `STACK OVERFLOW` (erreur 4).
- **`jt`/`jf` sur une valeur non booléenne.** Ils testent zéro ou non zéro, donc un résultat de
  comparaison comme un simple compteur conviennent ; un port de manette renvoie un *nombre de
  trames*, pas 0 ou 1 : utilisez `igt R0, 0` pour « maintenu » et `ieq R0, 1` pour « appuyé à cette
  trame » (chapitre 9).
- **Une macro évaluée plusieurs fois.** Une macro qui développe son argument deux fois répète les
  effets de bord ; vérifiez-le avec `-E -P`.
- **Octal.** `0100` vaut 64. Supprimez le zéro, ou écrivez `0x40`.

## Liste de vérification

1. Corrigez d'abord la première erreur de l'assembleur, et lisez les notes : la ligne signalée est
   celle où la macro a été *invoquée*.
2. Si le programme s'assemble mais se comporte mal, lancez-le sans affichage avec `--expect-reach`
   sur l'endroit qu'il devrait atteindre, `-x` et `--warn-halt` : cela distingue d'un coup « bloqué »,
   « arrêté » et « planté ».
3. Une erreur CPU : les nombres de l'écran du BIOS sont `R1` à `R3` ; soustrayez 1 ou 2 de l'adresse
   et cherchez la ligne dans le fichier `.debug`.
4. Une valeur fausse : `break` avant le code qui la produit, `print`/`x`, `step` ; `watch` sur la
   variable si vous ne savez pas qui l'écrit.
5. Un blocage ou une trame lente : `--frame-stats` pour l'ampleur, `--profile-top` pour l'endroit.
6. Regardez le code machine, pas votre intention : `x/D`, `-T`, `-E -P`.
7. Consignez la découverte sous forme de script dans `sessions/` avec un `expect` : le bogue reste
   corrigé.

---

← [14. Données, cartes de tuiles et sauvegardes](14-data-tilemaps-and-saves.fr.md) · [Index](README.fr.md) · [16. Fonctionnalités avancées](16-advanced-features.fr.md) →
