[English](08-changing-the-machine.md) | [Español](08-changing-the-machine.es.md) | **Français**

# 8. Modifier la machine

Les chapitres précédents se contentaient de regarder. Celui-ci modifie les choses : un registre, un mot de RAM, un port, une instruction de la cartouche, tout l'état de la machine d'un coup. On fait cela pour tester une idée sans recompiler (« si ceci comparait avec 8, le bogue disparaîtrait-il ? »), pour pousser le programme dans un cas long à atteindre en jouant, pour passer outre un plantage et voir ce qui vient ensuite, ou pour revenir en arrière et réessayer.

Rien ici ne modifie un fichier. La cartouche sur le disque reste telle que vous l'avez construite ; chaque modification vit dans la session et disparaît quand vous quittez. La seule exception est `save`, qui écrit l'état dans un fichier à part.

Le programme est `bounce`, du [chapitre 5](05-stopping-where-you-want.fr.md), avec son bogue de traînée toujours présent, et `average`, du [chapitre 6](06-cpu-errors.fr.md). Les sessions sont dans [`examples/bounce/sessions/`](examples/bounce/sessions/) et [`examples/crash/sessions/`](examples/crash/sessions/). Les sessions de `bounce` se lancent avec `v32sim --fast bin/bounce.v32 < sessions/NAME.cmd` depuis `examples/bounce`. Comme précédemment, les lignes d'instruction répétées après chaque commande sont omises des transcriptions.

## Sommaire

- [Registres, mémoire et ports : set](#registres-mémoire-et-ports--set)
- [Exécuter une seule instruction : asm -x](#exécuter-une-seule-instruction--asm--x)
- [Modifier la cartouche : asm](#modifier-la-cartouche--asm)
- [La même modification sous forme de mots : replace](#la-même-modification-sous-forme-de-mots--replace)
- [Sauter une instruction : ignore](#sauter-une-instruction--ignore)
- [Revenir en arrière : save et restore](#revenir-en-arrière--save-et-restore)
- [Comparer deux états](#comparer-deux-états)
- [Charger et décharger cartouches et cartes](#charger-et-décharger-cartouches-et-cartes)
- [Résumé](#résumé)

## Registres, mémoire et ports : set

`set` donne une nouvelle valeur à un registre, à un mot de RAM ou à un port. [`sessions/set.cmd`](examples/bounce/sessions/set.cmd) exécute une demi-seconde et déplace la balle :

```text
v32sim> run 30
v32sim> x/d 0x00000000 4
0x00000000/d: 245
0x00000001/d: 147
0x00000002/d: 5
0x00000003/d: 3
v32sim> set 0x00000000=500
v32sim> set 0x00000002=-5
v32sim> x/d 0x00000000 4
0x00000000/d: 500
0x00000001/d: 147
0x00000002/d: -5
0x00000003/d: 3
v32sim> run 1
v32sim> x/d 0x00000000 2
0x00000000/d: 495
0x00000001/d: 150
```

Les quatre mots sont `BALL_X`, `BALL_Y`, `BALL_DX` et `BALL_DY`. La balle est maintenant à x 500 et se déplace vers la gauche, et une trame plus tard le programme a continué à partir de là : x 495, y 150. C'est le moyen le plus rapide d'atteindre un cas qui demanderait longtemps à atteindre en jouant : une balle à un pixel du bord, un score à un point du record, un minuteur sur le point d'expirer.

La valeur peut s'écrire dans n'importe lequel des formats du [chapitre 4](04-looking-at-the-machine.fr.md#une-valeur-plusieurs-formats) : décimal avec ou sans signe, hexadécimal `0x`, binaire `0b`, ou un flottant comme `1.5`, rangé sous la forme de ses bits. **Il n'y a pas d'espace autour du `=`.** L'adresse suit la règle des trois chiffres du chapitre 4 : `0x00000000` est de la RAM, un nombre court comme `0x202` est un port.

Les registres fonctionnent de la même façon :

```text
v32sim> set R4=0x00000007
v32sim> print R4
R4: 0x00000007
```

Les noms sont ceux de `print` : `R0` à `R15`, `SP`, `BP`, `CR`, `SR`, `DR`, ainsi que `IP`, `IR` et `IV` (on revient sur `IP` à la fin de cette section).

### Les ports, et une valeur qui ne dure pas

Un port se modifie par son nom :

```text
v32sim> print GPU_ClearColor
0x202/X: 0xFF400000 (GPU_ClearColor)
v32sim> set GPU_ClearColor=0xFF0000FF
v32sim> print GPU_ClearColor
0x202/X: 0xFF0000FF (GPU_ClearColor)
v32sim> run 1
v32sim> print GPU_ClearColor
0x202/X: 0xFF400000 (GPU_ClearColor)
```

La couleur d'effacement a été rouge pendant moins d'une trame. `bounce`, comme la plupart des programmes, écrit lui-même `GPU_ClearColor` avant chaque effacement : la trame suivante a donc remis sa propre valeur. **Une modification dure jusqu'à ce que le programme écrive de nouveau au même endroit.** C'est vrai aussi des registres et de la RAM : modifier une variable que le programme recalcule à chaque trame n'a aucun effet visible. Trouvez d'où vient la valeur et modifiez cela, ou modifiez le code qui l'écrit ([plus bas](#modifier-la-cartouche--asm)).

`set` n'obéit pas aux règles de la machine : il écrit dans un port que le CPU ne pourrait que lire, et dans un mot de RAM sans aucune des vérifications du chapitre 6. Une valeur que le matériel ne pourrait jamais contenir peut faire faire au simulateur quelque chose que la console ne ferait jamais : tenez-vous-en à des valeurs que le programme aurait pu y mettre lui-même.

### set IP est un saut

```text
v32sim> set IP=0x20000000
[20000000] 4E 00 00 00 MOV   R0,              0x00000064
[20000001] 00 00 00 64
```

L'instruction suivante est maintenant la première de la cartouche. L'exécution reprend à partir de là avec les registres, la RAM et les ports tels qu'ils sont : ce n'est pas une réinitialisation. Le code de démarrage du programme s'exécute de nouveau sur l'état qu'il a laissé, ce qui est parfois ce que vous voulez (relancer l'initialisation après avoir modifié une constante qu'elle lit) et parfois non (la pile contient toujours ce qui s'y trouvait). Pour vraiment repartir de zéro, quittez et relancez.

`set` sans argument liste les réglages propres à v32sim (`errorchk`, `source`, `mode` et les autres de `help set`). Ils se modifient de la même façon : `set errorchk=true` active la vérification `-e` du chapitre 6 au milieu d'une session.

## Exécuter une seule instruction : asm -x

`asm -x` assemble une instruction et l'exécute une fois, comme si c'était la suivante. La mémoire n'est pas touchée, et IP ne bouge pas :

```text
v32sim> asm -x iadd R4, 3
[asm] executed 0x9A800000 0x00000003
v32sim> print/d R4
R4/d: 10
v32sim> asm -x mov R5, [0x00000000]
[asm] executed 0x4EA08000 0x00000000
v32sim> print/d R5
R5/d: 495
```

L'instruction s'écrit comme dans un fichier assembleur : registres, nombres, étiquettes des fichiers de débogage, noms de ports et constantes du GPU et du SPU, si bien que `asm -x out GPU_Command, GPUCommand_ClearScreen` efface l'écran. Ce qui suit `executed` est le code machine, le mot d'instruction et sa valeur immédiate.

`set` est plus simple pour une seule valeur. `asm -x` sert à ce que `set` ne sait pas exprimer : un `out` avec ses effets de bord (un `GPU_Command` dessine, un `SPU_Command` joue un son), une opération dans l'arithmétique propre au CPU (`fdiv`, `sqrt`, `cif`), ou un `push` qui déplace SP comme le ferait le programme.

## Modifier la cartouche : asm

Le [chapitre 5](05-stopping-where-you-want.fr.md#attraper-lécriture-fautive) a trouvé le bogue de `_record_trail` :

```asm
    iadd  R1, 1
    mov   R0, R1
    ige   R0, 9                 ; au-delà de la dernière entrée ?
```

Il devrait comparer avec 8, et la traînée écrit sa 9e entrée par-dessus le compteur de rebonds. La correction évidente est de changer 9 en 8 et de recompiler. Avant de recompiler, vous pouvez faire la même modification dans la cartouche en cours d'exécution et vérifier que c'est bien toute l'histoire. Sans adresse, `asm INSTRUCTION` remplace l'instruction à IP ; avec `@ADDRESS`, celle qui se trouve à cette adresse. [`sessions/fix.cmd`](examples/bounce/sessions/fix.cmd) applique la modification à la mise sous tension, avant que la cartouche ait commencé à s'exécuter :

```text
v32sim> x/D 0x2000004D 1
0x2000004D/D: IGE R0, 0x00000009
v32sim> asm @0x2000004D ige R0, 8
[asm] 0x2000004D <- 0x2A000000 0x00000008
v32sim> x/D 0x2000004D 1
0x2000004D/D: IGE R0, 0x00000008
```

La cartouche est en lecture seule pour le programme (y écrire est l'erreur du CPU 1, chapitre 6), mais pas pour v32sim. Reprenez maintenant le point de surveillance du chapitre 5, qui avait surpris la traînée en train d'écraser le compteur dès les premières trames :

```text
v32sim> label 0x00000014 bounces
v32sim> watch bounces != 0 changed
Watchpoint set: [0x00000014] != 0x00000000 (changed)
v32sim> continue
[wpoint] triggered: changed [0x00000014] != 0x00000000 (current: 0x00000001 vs 0x00000000)
[2000008B] 10 00 00 00 RET
v32sim> print/d TIM_FrameCounter
0x002/d: 96 (TIM_FrameCounter)
v32sim> print/d bounces
bounces(0x00000014)/d: 1
v32sim> until "BOUNCES 1$"
[until] "BOUNCES 1$" appeared after 1 frames
v32sim> console

  BOUNCES 1
```

Le compteur change maintenant pour la première fois à la trame 96, dans `_count_bounce` (le `RET` à `0x2000008B` est sa dernière instruction), quand la balle touche vraiment le bord droit, et il passe à 1. C'est ce qu'attendait le chapitre 5. La modification était toute la correction, et il vaut maintenant la peine de modifier le source.

Pour trouver l'adresse d'une ligne du source, `break FILE:LINE` (ou `break LINE` dans le fichier courant) l'affiche, et `x/D` autour d'une étiquette aussi : ici, `break bounce.asm:68` donne `0x2000004D`.

Deux règles pour les modifications avec `asm` :

- **La nouvelle instruction ne peut pas être plus longue que l'ancienne.** Une instruction avec une valeur immédiate prend deux mots, une instruction sans en prend un. Une instruction d'un mot ne peut pas devenir une instruction de deux mots : elle écraserait l'instruction suivante. Un remplacement plus court est complété par `MOV R0, R0`, qui ne fait rien.
- **La modification n'existe qu'en mémoire.** Le fichier sur le disque n'est pas modifié, et la modification disparaît à la fin de la session. Une modification à l'IP courant prend effet immédiatement : le `step` suivant exécute la nouvelle instruction.

## La même modification sous forme de mots : replace

`replace` est la forme de bas niveau de la même opération : il écrit les mots eux-mêmes, comme le faisait une cartouche de triche sur une vieille console. `IP:` choisit l'adresse de l'instruction (l'IP courant s'il est omis), `IR:` écrit le mot d'instruction et `IV:` le mot immédiat qui le suit. [`sessions/replace.cmd`](examples/bounce/sessions/replace.cmd) ne change que la valeur immédiate :

```text
v32sim> x/X 0x2000004D 2
0x2000004D/X: 0x2A000000
0x2000004E/X: 0x00000009
v32sim> replace IP:0x2000004D IV:0x00000008
v32sim> x/X 0x2000004D 2
0x2000004D/X: 0x2A000000
0x2000004E/X: 0x00000008
v32sim> x/D 0x2000004D 1
0x2000004D/D: IGE R0, 0x00000008
```

`IP:` est l'adresse du **mot d'instruction**, `0x2000004D`, même quand seule la valeur immédiate change : `IV:` écrit le mot qui le suit. `replace` ne répond rien : vérifiez avec `x`. Utilisez `asm` quand vous connaissez l'instruction que vous voulez ; utilisez `replace` quand vous avez déjà les mots, tirés d'un listing, d'une autre compilation ou d'une modification calculée par un script.

## Sauter une instruction : ignore

`ignore` saute l'instruction sur le point de s'exécuter, puis continue, comme le ferait `continue`. Son usage principal est l'instruction devant laquelle `-e` vient de s'arrêter (chapitre 6) : vous savez qu'elle va échouer, et vous voulez voir ce que fait le programme après. [`sessions/ignore.cmd`](examples/crash/sessions/ignore.cmd) exécute `average` avec `-e` :

```sh
$ cd examples/crash
$ v32sim -e --fast bin/average.v32 < sessions/ignore.cmd
```

```text
v32sim> continue
[errorchk] the next instruction would raise a CPU error
[2000001A] A4 42 00 00 IDIV  R2,              R1 [!]DIVISION[!]
v32sim> ignore
[errorchk] the next instruction would raise a CPU error
[2000001A] A4 42 00 00 IDIV  R2,              R1 [!]DIVISION[!]
```

Le `idiv` a été sauté, le programme a continué, et la fois suivante où il est revenu dans `_show_average`, à la trame suivante, il s'est arrêté devant la même division. `ignore` ne saute qu'une fois. Quand l'instruction fautive est dans une boucle, modifiez plutôt ce qui la fait échouer :

```text
v32sim> print/d R1
R1/d: 0
v32sim> set R1=3
v32sim> step
[2000001B] 4E 00 00 00 MOV   R0,              0x00000014
[2000001C] 00 00 00 14
v32sim> print/d R2
R2/d: 0
```

Avec un diviseur de 3, le `idiv` s'exécute et le programme continue. (La marque `[!]DIVISION[!]` reste sur l'invite après le `set` : elle a été calculée quand l'invite a été affichée, avant que le diviseur change.) R2 vaut 0 parce qu'aucune trame par rebond n'avait encore été comptée : 0 divisé par 3.

Une instruction sautée laisse son travail inachevé. Un `idiv` sauté laisse le dividende dans R2, un `pop` sauté laisse la pile un mot trop profonde, un `call` sauté n'appelle jamais rien. Le programme qui suit un `ignore` est un programme que la console n'exécuterait jamais : lisez ce qu'il fait comme un indice, pas comme un fait. (Avant v32sim `20261203-dev`, `ignore` sur un arrêt `-e` partait quand même dans le gestionnaire d'erreurs ; voir le [CHANGELOG](https://github.com/wedge1020/v32sim/blob/main/CHANGELOG.md).)

## Revenir en arrière : save et restore

`save FILE` écrit tout l'état de la machine dans un fichier : les registres, la RAM, les ports, le GPU (y compris le tampon d'image et les réglages des textures), le SPU, les minuteurs et les manettes. `restore FILE` remet tout en place. Voici [`sessions/save.cmd`](examples/bounce/sessions/save.cmd) :

```text
v32sim> run 30
v32sim> x/d 0x00000000 4
0x00000000/d: 245
0x00000001/d: 147
0x00000002/d: 5
0x00000003/d: 3
v32sim> save at30.sav
[save] wrote at30.sav
v32sim> run 60
v32sim> x/d 0x00000000 4
0x00000000/d: 545
0x00000001/d: 327
0x00000002/d: 5
0x00000003/d: 3
v32sim> save at90.sav
[save] wrote at90.sav
v32sim> restore at30.sav
[restore] state restored from at30.sav
v32sim> x/d 0x00000000 4
0x00000000/d: 245
0x00000001/d: 147
0x00000002/d: 5
0x00000003/d: 3
v32sim> print/d TIM_FrameCounter
0x002/d: 31 (TIM_FrameCounter)
```

Après `restore`, la balle est revenue là où elle était à la trame 31, et tout le reste aussi. Sans nom, `save` en choisit un qui contient la date et l'heure (`v32sim.DATESTAMP.sav`).

Deux façons de s'en servir :

- **Essayer, revenir en arrière, réessayer.** Sauvegardez juste avant le moment intéressant, puis expérimentez : un `set`, une modification, un autre bouton. Quand l'expérience a gâché l'état, faites `restore` et essayez la suivante, sans réexécuter les minutes qu'il a fallu pour en arriver là.
- **Garder un moment pour plus tard.** Un fichier d'état peut être restauré dans une autre session : un bogue atteint une fois, au prix d'une longue exécution ou à la main, peut ainsi être confié à un script, ou à quelqu'un d'autre, sous forme de fichier.

**Restaurez un état avec le même BIOS et la même cartouche chargés** qu'au moment de la sauvegarde (et la même carte mémoire, s'il y en a une). Un état sauvegardé avant une recompilation ne correspond pas à la nouvelle cartouche, car les adresses ont bougé. Les points d'arrêt, les points de surveillance, les étiquettes et les réglages appartiennent à la session, pas à la machine, et ne sont pas non plus dans le fichier.

## Comparer deux états

Le script `tools/v32sim-statediff.py` (installé avec v32sim, voir le [chapitre 2](02-installing.fr.md#option-b--compiler-depuis-les-sources) ; Python 3) compare deux fichiers d'état et liste ce qui diffère :

```text
$ python3 v32sim-statediff.py at30.sav at90.sav
REG R2: 0x000000E6 != 0x000001F4
PORT TIM_CurrentTime: 0x0000B8AF != 0x0000B8B0 (47279 != 47280)
PORT TIM_FrameCounter: 0x0000001F != 0x0000005B (31 != 91)
RAM 0x00000000..0x00000001 (2 words): 000000F5,00000093 != 00000221,00000147
RAM 0x00000004..0x00000015 (18 words): 000000EB,0000008D,000000F0,00000090,... != 000001F9,0000012F,000001FE,00000132,...
RAM 0x003FFFE8..0x003FFFE9 (2 words): 00000032,00000033 != 00000035,00000030
RAM 0x003FFFED: 0x000000E6 != 0x000001F4
FRAMEBUFFER 1321 of 230400 pixels differ
8 difference(s)
```

Soixante trames ont changé la position de la balle, la traînée (`0x04` à `0x13`), le compteur de rebonds et la position dans la traînée qui le suivent, un registre, le compteur de trames et l'horloge, quelques mots de pile au sommet de la RAM, et 1321 pixels. Les suites de mots de RAM modifiés sont regroupées, avec les premières valeurs de chaque côté.

Les options permettent de cibler :

```text
$ python3 v32sim-statediff.py --ignore framebuffer \
      --ignore-port TIM_CurrentTime,TIM_FrameCounter --ram-range 0-15 at30.sav at90.sav
REG R2: 0x000000E6 != 0x000001F4
RAM 0x00000000..0x00000001 (2 words): 000000F5,00000093 != 00000221,00000147
RAM 0x00000004..0x00000015 (18 words): 000000EB,0000008D,000000F0,00000090,... != 000001F9,0000012F,000001FE,00000132,...
3 difference(s)
```

`--ignore` omet des sections entières (`header`, `reg`, `port`, `ram`, `card`, `gpu-regions`, `framebuffer`, `spu`, `gamepad`, `devhost`), `--ignore-port` des ports isolés, et `--ram-range LO-HI` (en hexadécimal) ne compare qu'une partie de la RAM. Le code de sortie vaut 0 quand les états sont identiques et 1 quand ils diffèrent, et `--quiet` n'affiche rien : un script peut donc s'en servir comme d'un test. Deux compilations censées se comporter de la même façon, exécutées jusqu'à la même trame et sauvegardées, ne devraient donner aucune différence. Le chapitre 12 met cela en pratique.

## Charger et décharger cartouches et cartes

`load` remplace le contenu d'une des pages de mémoire par un fichier, et `unload` la vide :

```text
load cart:FILE.v32      unload cart
load memc:FILE.memc     unload memc
load bios:FILE.v32      unload bios
```

Les registres et la RAM ne sont pas touchés, et l'exécution continue là où se trouve IP.

**La carte mémoire** en est l'usage principal : retirer la carte et en insérer une autre pendant que le jeu tourne, pour vérifier qu'il s'en aperçoit, ou pour lui donner une carte contenant une partie sauvegardée lors d'une autre exécution. Le [chapitre 15](15-the-memory-card-and-v32dev.fr.md#changer-la-carte-sous-un-jeu-en-cours-dexécution) le fait avec le meilleur score de Snake.

**La cartouche** peut être rechargée pour annuler des modifications. Voici [`sessions/reload.cmd`](examples/bounce/sessions/reload.cmd) :

```text
v32sim> asm @0x2000004D ige R0, 8
[asm] 0x2000004D <- 0x2A000000 0x00000008
v32sim> x/D 0x2000004D 1
0x2000004D/D: IGE R0, 0x00000008
v32sim> load cart:bin/bounce.v32
v32sim> x/D 0x2000004D 1
0x2000004D/D: IGE R0, 0x00000009
```

Charger une cartouche *différente* sous un programme en cours est possible aussi, après une recompilation par exemple, mais l'état du programme appartient à l'ancienne. À moins que la nouvelle compilation n'ait changé que du code sans rien déplacer, faites-la suivre de `set IP=0x20000000`, ou mieux, lancez une nouvelle session. Le BIOS peut être échangé de la même façon ; il y a rarement une raison de le faire.

## Résumé

| Pour modifier... | Utilisez |
|---|---|
| un registre | `set R4=7` (aussi `SP`, `BP`, `CR`, `SR`, `DR`) |
| un mot de RAM | `set 0x00000014=0` |
| un port | `set GPU_ClearColor=0xFF0000FF` (dure jusqu'à ce que le programme l'écrive) |
| l'endroit où va ensuite le programme | `set IP=ADDRESS` (un saut, pas une réinitialisation) |
| un réglage de v32sim | `set errorchk=true` ; `set` seul les liste |
| tout ce qu'une instruction peut faire | `asm -x INSTRUCTION` (l'exécute une fois, mémoire inchangée) |
| une instruction de la cartouche | `asm INSTRUCTION` à IP, `asm @ADDRESS INSTRUCTION` (pas plus longue que l'ancienne) |
| des mots d'instruction | `replace IP:ADDRESS IR:WORD IV:WORD` (IP est l'adresse de l'instruction) |
| pour dépasser une instruction | `ignore` (la saute une fois, puis continue) |
| pour revenir à un moment antérieur | `save FILE`, puis `restore FILE` (même cartouche, même BIOS et même carte) |
| ce qui diffère entre deux moments | `v32sim-statediff.py A.sav B.sav` |
| la cartouche ou la carte | `load cart:FILE`, `load memc:FILE`, `unload ...` |

Chaque modification de ce chapitre vit dans la session. Quand une expérience fonctionne, faites la même modification dans le source et recompilez.

---

← [7. Débogage au niveau du source](07-source-level-debugging.fr.md) · [Index](README.fr.md) · [9. Scripts et mode batch](09-scripts-and-batch-mode.fr.md) →
