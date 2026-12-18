[English](06-cpu-errors.md) | [Español](06-cpu-errors.es.md) | **Français**

# 6. Erreurs du CPU

Il y a des erreurs que le CPU de Vircon32 ne laisse pas passer : diviser par zéro, écrire là où rien ne peut être écrit, faire déborder la pile sous le bas de la RAM. Il arrête le programme et passe la main au BIOS, qui affiche un écran d'erreur et s'arrête. Sur la console, cet écran est tout ce que vous obtenez. Dans v32sim, vous obtenez en plus la machine telle qu'elle était, une invite pour l'examiner, un moyen de s'arrêter *avant* l'erreur, et un moyen pour les scripts de la remarquer.

Ce chapitre montre un programme qui plante, lit ce que le CPU laisse derrière lui, remonte de l'écran d'erreur jusqu'à une ligne du source, puis présente les trois options qui changent la façon dont v32sim traite les erreurs : `-e`, `-x` et `--console`. Les programmes sont dans [`examples/crash/`](examples/crash/), trois petites cartouches avec un bogue chacune, et leurs sessions dans [`examples/crash/sessions/`](examples/crash/sessions/). Construisez chacune comme d'habitude :

```sh
$ cd examples/crash
$ v32as -g --build-scripts -o obj/average.vbin average.asm && ./Make.sh | tail -n 1
BUILD SUCCESSFUL
```

et de même pour `deep.asm` et `poke.asm` (chaque compilation réécrit `Make.sh` pour son propre programme).

## Sommaire

- [Les onze erreurs](#les-onze-erreurs)
- [Ce qui se passe, étape par étape](#ce-qui-se-passe-étape-par-étape)
- [Une division par zéro](#une-division-par-zéro)
- [Lire R0 à R3](#lire-r0-à-r3)
- [Retour à la ligne du source](#retour-à-la-ligne-du-source)
- [L'écran d'erreur et la ligne V32ERR](#lécran-derreur-et-la-ligne-v32err)
- [La voir venir : -e](#la-voir-venir---e)
- [Un débordement de pile : l'attraper tôt](#un-débordement-de-pile--lattraper-tôt)
- [Une écriture dans la cartouche](#une-écriture-dans-la-cartouche)
- [Dans les scripts : -x et --console](#dans-les-scripts---x-et---console)
- [Résumé](#résumé)

## Les onze erreurs

Le CPU a onze erreurs, numérotées de 0 à 10. Le numéro est ce que vous verrez en premier :

| Code | Nom | Cause typique |
|---|---|---|
| 0 | lecture mémoire | lire une adresse hors de la RAM, du BIOS, de la cartouche et de la carte, ou au-delà de la fin de l'une d'elles ; **un saut vers une telle adresse** (le CPU y lit l'instruction) |
| 1 | écriture mémoire | écrire dans le BIOS ou la cartouche (tous deux en lecture seule), ou hors de la mémoire |
| 2 | lecture de port | `in` depuis un port qui ne peut qu'être écrit (`GPU_Command`, `SPU_Command`, ...) |
| 3 | écriture de port | `out` vers un port qui ne peut qu'être lu (`GPU_RemainingPixels`, les ports `INP_`, ...) |
| 4 | débordement de pile | un `push` ou un `call` alors que la pile est déjà au bas de la RAM : une récursion incontrôlée |
| 5 | sous-dépassement de pile | un `pop` ou un `ret` alors que la pile est vide : un `pop` en trop, un `ret` depuis du code atteint par un saut |
| 6 | division | `idiv`, `imod`, `fdiv` ou `fmod` par zéro : une division flottante par zéro est aussi une erreur, pas l'infini |
| 7 | arc cosinus | `acos` d'une valeur hors de l'intervalle -1 à 1 |
| 8 | arc tangente | `atan2` avec ses deux opérandes à 0 |
| 9 | logarithme | `log` de 0 ou d'un nombre négatif |
| 10 | puissance | `pow` d'une base négative avec un exposant non entier |

La [référence de l'assembleur](../asmref.fr.md#codes-derreur-du-cpu) donne la règle exacte de chacune. Un programme en C, C++ ou Lua échoue de la même façon : la sortie de son compilateur est du code Vircon32, et un pointeur nul, une division entière par zéro ou un débordement de pile y devient l'une de ces onze erreurs.

## Ce qui se passe, étape par étape

Quand une instruction échoue, le CPU :

1. laisse l'instruction inachevée : rien de ce qu'elle aurait écrit n'est écrit ;
2. place le code d'erreur dans **R0**, l'adresse de l'instruction qui suit celle qui a échoué dans **R1**, le mot de l'instruction fautive dans **R2** et la valeur immédiate dans **R3** ;
3. remet **SP** et **BP** au sommet de la RAM, `0x003FFFFF` : la pile est donc perdue ;
4. saute à l'adresse `0x10000000`, le gestionnaire d'erreurs du BIOS.

Le gestionnaire dessine ensuite l'écran d'erreur et s'arrête. R4 à R13 et toute la RAM (sauf ses quelques derniers mots) restent tels que le programme les a laissés.

## Une division par zéro

[`average.asm`](examples/crash/average.asm) affiche « trames par rebond » pour une balle qui n'a pas encore rebondi :

```asm
_show_average:
    CLEAR COLOR_DARKBLUE
    mov   R2, [VAR_FRAMES]
    mov   R1, [VAR_HITS]
    idiv  R2, R1                ; trames par rebond
```

`VAR_HITS` part de 0. Lancez une session et faites `continue` ([`sessions/average.cmd`](examples/crash/sessions/average.cmd) ; comme au chapitre 4, les lignes d'instruction répétées sont omises après le premier arrêt) :

```text
v32sim> continue
[10000000] 0A 00 00 00 JMP   __error_handler
[10000001] 10 00 00 FB
```

Aucun message. Le programme s'est arrêté de lui-même, et l'instruction suivante est le `jmp __error_handler` du BIOS, à `0x10000000` : **cette adresse est le signe d'une erreur du CPU.** v32sim s'y arrête pour que vous puissiez examiner la machine avant que le gestionnaire ne change quoi que ce soit. Un `continue` exécuterait le gestionnaire, qui se termine par `HLT`, et la session avec lui.

## Lire R0 à R3

```text
v32sim> print R0
R0: 0x00000006
v32sim> print R1
R1: 0x2000001B
v32sim> print R2
R2: 0xA4420000
v32sim> print/D R2
R2/D: IDIV R2, R1
v32sim> print R3
R3: 0x00000001
v32sim> print SP
R15(SP): 0x003FFFFF
```

- **R0 = 6** : une erreur de division, d'après le tableau.
- **R1 = `0x2000001B`** : l'adresse de l'instruction suivante. Celle qui a échoué se trouve juste avant : un mot avant si elle n'a pas de valeur immédiate, deux si elle en a une.
- **R2** est le mot de l'instruction, et `print/D` le décode : `IDIV R2, R1`. C'est aussi ainsi qu'on sait si elle a une valeur immédiate. `IDIV R2, R1` n'en a pas (le `0x00000001` de R3 est un reste d'une instruction précédente) : l'instruction fautive est donc à `0x2000001A`.
- **SP** a été remis à zéro : ce que contenait la pile est perdu. On ne peut pas obtenir de pile d'appels après une erreur. S'il vous faut les appels qui y ont mené, arrêtez-vous plus tôt ([plus bas](#un-débordement-de-pile--lattraper-tôt)).

Les registres qui contenaient les valeurs du programme sont R4 à R13. Les opérandes de la division elle-même étaient dans R1 et R2, que le CPU vient d'écraser. Pour les voir, arrêtez-vous *avant* l'erreur avec `-e` ([plus bas](#la-voir-venir---e)).

## Retour à la ligne du source

Une adresse n'est pas une ligne du source. `break` fait la traduction. Il pose un point d'arrêt, ce qui ne fait aucun mal, et dit où il se trouve :

```text
v32sim> break 0x2000001A
[break] 0x2000001A (average.asm:28 in _show_average)
```

Ligne 28 de `average.asm`, dans `_show_average` : le `idiv`. Cela fonctionne pour n'importe quelle adresse de n'importe quel écran d'erreur, y compris celui de la console, du moment que v32sim a les fichiers de débogage de la cartouche. (`break ADDRESS` indique la ligne depuis v32sim `20261203-dev`. Avec une version plus ancienne, posez le point d'arrêt puis listez les points d'arrêt avec `break`.)

## L'écran d'erreur et la ligne V32ERR

Le reste de la session exécute le gestionnaire et lit l'écran :

```text
v32sim> until "V32ERR"
[until] "V32ERR" appeared after 1 frames
[1000027F] 00 00 00 00 HLT
v32sim> console

  ERROR: DIVISION BY ZERO

  Program attempted to perform a division or
  modulus operation where the divisor was zero.

  Fault address       0x2000001A
  Next IP             0x2000001B
  Instruction         0xA4420000
  Immediate value     0x00000001

  R4  0x00000000                  R9  0x00000000
  R5  0x00000000                  R10 0x00000000
  R6  0x00000000                  R11 0x00000000
  R7  0x00000000                  R12 0x00000000
  R8  0x00000000                  R13 0x00000000

  V32ERR 0x00000006 0x2000001A 0xA4420000 0x00000001
```

`until` s'est arrêté à la fin de la trame dans laquelle le gestionnaire a dessiné l'écran, juste avant son `HLT`. L'écran est celui de StubBios, et il ressemble à ceci :

![L'écran d'erreur de StubBios pour la division par zéro](images/ch06-average-error.png)

Le titre et la description sont ceux du StandardBios de la console. StubBios ajoute l'**adresse fautive** (calculée à partir de R1 et de l'instruction, comme ci-dessus, pour que vous n'ayez pas à le faire), R4 à R13, et la dernière ligne, destinée aux scripts :

```text
V32ERR <code> <fault address> <instruction> <immediate>
```

Il écrit aussi les mêmes informations dans un enregistrement au sommet de la RAM, qui commence par le mot magique `0x45323356` (« V32E ») :

```text
v32sim> x/X 0x003FFFE0 6
0x003FFFE0/X: 0x45323356
0x003FFFE1/X: 0x00000006
0x003FFFE2/X: 0x2000001A
0x003FFFE3/X: 0x2000001B
0x003FFFE4/X: 0xA4420000
0x003FFFE5/X: 0x00000001
```

L'enregistrement continue avec R4 à R13, les compteurs de trames et de cycles au moment de l'erreur, et un nombre d'erreurs (une deuxième erreur dans le gestionnaire est une *double faute*). Sa disposition est décrite dans le [`bios/README.md`](https://github.com/wedge1020/v32sim/blob/main/bios/README.md) de v32sim. Seuls les mots de l'enregistrement, de `0x003FFFDF` à `0x003FFFFF`, sont écrits ; le reste de la RAM est tel que le programme l'a laissé.

Avec StandardBios (`-B` suivi de son chemin, ou installé là où v32sim le trouve), le gestionnaire est celui de la console : pas de ligne `V32ERR` ni d'enregistrement. Tout ce qui précède le gestionnaire (l'arrêt à `0x10000000`, R0 à R3, `-e`, `-x`) relève du CPU et fonctionne avec n'importe quel BIOS.

## La voir venir : -e

`-e` (`--errorcheck`, ou `set errorchk=true` dans une session) fait vérifier par v32sim chaque instruction *avant* qu'elle s'exécute, et l'arrête si elle allait échouer. Voici [`sessions/errorchk.cmd`](examples/crash/sessions/errorchk.cmd), lancé avec `v32sim -e bin/average.v32` :

```text
v32sim> continue
[errorchk] the next instruction would raise a CPU error
[2000001A] A4 42 00 00 IDIV  R2,              R1 [!]DIVISION[!]
v32sim> print/d R1
R1/d: 0
v32sim> step
[10000000] 0A 00 00 00 JMP   __error_handler
[10000001] 10 00 00 FB
```

L'arrêt a lieu sur le `idiv` lui-même, avec son erreur marquée `[!]DIVISION[!]`, et avec tous les registres dans leur état d'origine : le diviseur, dans R1, vaut 0. Le `step` ou le `continue` suivant exécute l'instruction, et l'erreur se produit comme avant.

Vérifier chaque instruction coûte un peu de vitesse. Activez-le quand vous traquez une erreur, et laissez-le désactivé le reste du temps.

> [!NOTE]
> Avant v32sim `20261203-dev`, `-e` ne s'arrêtait que pendant une trace d'instructions `-v`, et un simple `continue` tombait dans l'erreur. Si vous avez une version plus ancienne, mettez-la à jour.

## Un débordement de pile : l'attraper tôt

[`deep.asm`](examples/crash/deep.asm) additionne 1 + 2 + ... + 10 avec une routine récursive, et calcule *n - 1* dans le mauvais registre :

```asm
_sum:
    push  R0
    mov   R1, R0
    ieq   R1, 0                 ; n == 0 ?
    jt    R1, _sum_zero
    mov   R1, R0
    isub  R1, 1                 ; BOGUE : n - 1 va dans R1, mais _sum reçoit n dans R0
    call  _sum                  ; R1 = somme jusqu'à n - 1
```

Chaque appel reçoit de nouveau n = 10, et la récursion continue jusqu'à ce que la pile, de 4 millions de mots, ait rempli la RAM. Exécutez-le et vous obtenez l'erreur 4, `STACK OVERFLOW`, avec SP remis à zéro : les preuves ont disparu. Mieux vaut attraper un débordement de pile dès qu'il commence, avec le point de surveillance du [chapitre 5](05-stopping-where-you-want.fr.md#surveiller-un-port-ou-un-registre). Aucune version saine de ce programme n'utilise 256 mots de pile. Voici [`sessions/deep.cmd`](examples/crash/sessions/deep.cmd) :

```text
v32sim> watch SP < 0x003FFF00 deep
Watchpoint set: SP < 0x003FFF00 (deep)
v32sim> continue
[wpoint] triggered: deep SP < 0x003FFF00 (current: 0x003FFEFF vs 0x003FFF00)
[20000012] 54 00 00 00 PUSH  R0
v32sim> print/d R0
R0/d: 10
v32sim> print [SP]
[R15(SP)>0x003FFEFF]: 0x2000001D
v32sim> x/X 0x003FFEFF 6
0x003FFEFF/X: 0x2000001D
0x003FFF00/X: 0x0000000A
0x003FFF01/X: 0x2000001D
0x003FFF02/X: 0x0000000A
0x003FFF03/X: 0x2000001D
0x003FFF04/X: 0x0000000A
```

La pile raconte l'histoire : les deux mêmes mots, encore et encore. `0x2000001D` est l'adresse de retour du `call _sum` récursif, et `0x0000000A` le `R0` qu'a empilé chaque niveau, toujours 10. L'argument ne diminue jamais. Sans le point de surveillance :

```text
v32sim> unwatch deep
v32sim> continue
[10000000] 0A 00 00 00 JMP   __error_handler
v32sim> print/d R0
R0/d: 4
v32sim> print SP
R15(SP): 0x003FFFFF
```

Erreur 4, un débordement de pile, avec une pile vide pour seule preuve.

## Une écriture dans la cartouche

[`poke.asm`](examples/crash/poke.asm) garde un meilleur score dans la cartouche, sous forme de constante, et essaie de le mettre à jour :

```asm
    mov   [_best_score], R0      ; BOGUE : _best_score est dans la ROM de la cartouche
...
_best_score:
    integer 1000
```

La cartouche est en lecture seule : c'est donc l'erreur 1, écriture mémoire. `-e` et `-r` ensemble exécutent le programme jusqu'à juste avant l'erreur, sans rien taper ([`sessions/poke.cmd`](examples/crash/sessions/poke.cmd), `v32sim -e -r bin/poke.v32 < sessions/poke.cmd`) :

```text
[errorchk] the next instruction would raise a CPU error
[2000001C] 4E 01 40 00 MOV   [0x2000001F],    R0 [!]MEMORY WRITE[!]
[2000001D] 20 00 00 1F
v32sim> print/d R0
R0/d: 1200
v32sim> print/d _best_score
_best_score(0x2000001F)/d: 1000
v32sim> break 0x2000001C
[break] 0x2000001C (poke.asm:28 in _update_best)
```

L'adresse où il écrit, `0x2000001F`, commence par `2` : la page de la cartouche. Les variables ont leur place en RAM (`0x0...`), ou sur la carte mémoire si elles doivent survivre à l'extinction (chapitre 15).

## Dans les scripts : -x et --console

Un script qui exécute une cartouche veut savoir si elle a planté, pas se retrouver devant une invite. Deux moyens :

**`-x`** (`--exit-status`) fait indiquer par le **code de sortie** comment l'exécution s'est terminée, et s'arrête sur une erreur du CPU *avant* le gestionnaire du BIOS, avec une ligne sur stderr :

```text
$ v32sim -q -x -r --fast bin/average.v32 < /dev/null
[v32sim] system error 6 at IP=0x2000001A
$ echo $?
3
```

La ligne donne le code d'erreur et l'adresse de l'instruction fautive. Le code de sortie 3 signifie une erreur du CPU ; le chapitre 9 donne le tableau complet (0 pour `HLT`, 2 pour la limite de trames, etc.).

**`--console`** affiche l'écran texte à la fin de l'exécution. Laissez le gestionnaire s'exécuter (deux `continue` en mode batch : un jusqu'à l'arrêt sur l'erreur, un pour traverser le gestionnaire) et vous obtenez tout l'écran d'erreur sur la sortie standard, ligne `V32ERR` comprise :

```sh
v32sim -q --fast --max-frames=600 --console bin/average.v32 <<< $'continue\ncontinue'
```

Un script peut ensuite faire `grep '^ *V32ERR'` et passer l'adresse fautive à `v32sim ... <<< 'break 0x2000001A'` pour obtenir la ligne. Avec `-x`, le gestionnaire ne s'exécute jamais, il n'y a donc pas d'écran à afficher ; choisissez l'un ou l'autre.

## Résumé

| Vous voyez | Cela signifie | Faites |
|---|---|---|
| un arrêt sur `[10000000] JMP __error_handler` | une erreur du CPU vient de se produire | `print R0` (le code), `print/D R2` (l'instruction), `print R1` (l'adresse suivante) |
| une adresse fautive sur un écran d'erreur | l'instruction qui a échoué | `break ADDRESS` nomme la ligne du source |
| SP = `0x003FFFFF` après une erreur | la pile a été remise à zéro | arrêtez-vous plus tôt : `-e`, ou un point de surveillance sur SP |
| `[errorchk] ...` et `[!]NAME[!]` | `-e` s'est arrêté avant une erreur | examinez les opérandes, puis `step` |
| le code de sortie 3 avec `-x` | une erreur du CPU dans une exécution scriptée | la ligne sur stderr donne le code et l'adresse |

---

← [5. S'arrêter où vous voulez](05-stopping-where-you-want.fr.md) · [Index](README.fr.md) · [7. Débogage au niveau du source](07-source-level-debugging.fr.md) →
