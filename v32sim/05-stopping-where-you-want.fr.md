[English](05-stopping-where-you-want.md) | [Español](05-stopping-where-you-want.es.md) | **Français**

# 5. S'arrêter où vous voulez

Un point d'arrêt arrête le programme à un *endroit*. Beaucoup de bogues se trouvent plus facilement en s'arrêtant plutôt sur un *événement* : une variable prend une valeur fausse, la balle repart vers la gauche, le compteur de trames atteint 100, un texte apparaît à l'écran. Ce chapitre couvre toutes les façons d'arrêter v32sim : les formes de points d'arrêt pas encore vues, les points d'arrêt donnés sur la ligne de commande, les points de surveillance sur la mémoire, les registres et les ports, la surveillance d'une instruction, `run` et `until`. Il se termine par leur comportement quand plusieurs s'appliquent à la fois. Il s'en sert aussi pour trouver un vrai bogue.

Le programme est [`examples/bounce/bounce.asm`](examples/bounce/bounce.asm), et les sessions sont dans [`examples/bounce/sessions/`](examples/bounce/sessions/). Construisez-le comme `tally` ([chapitre 3](03-first-session.fr.md#le-construire-avec-ses-fichiers-de-débogage)) :

```sh
$ cd examples/bounce
$ v32as -g --build-scripts -o obj/bounce.vbin bounce.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
```

Comme au [chapitre 4](04-looking-at-the-machine.fr.md), les transcriptions omettent la ligne d'instruction que v32sim réaffiche après une commande qui ne fait pas avancer le CPU.

## Sommaire

- [Le programme et son bogue](#le-programme-et-son-bogue)
- [Points d'arrêt : les autres formes](#points-darrêt--les-autres-formes)
- [Pourquoi un point d'arrêt ne trouvera pas ce bogue](#pourquoi-un-point-darrêt-ne-trouvera-pas-ce-bogue)
- [Points de surveillance](#points-de-surveillance)
- [Attraper l'écriture fautive](#attraper-lécriture-fautive)
- [Déclenchés sur front, et signés](#déclenchés-sur-front-et-signés)
- [Surveiller un port ou un registre](#surveiller-un-port-ou-un-registre)
- [Surveiller une instruction : -w](#surveiller-une-instruction---w)
- [Jusqu'à ce qu'un texte apparaisse](#jusquà-ce-quun-texte-apparaisse)
- [Comment les arrêts interagissent](#comment-les-arrêts-interagissent)
- [Résumé](#résumé)

## Le programme et son bogue

`bounce` déplace une balle jaune sur l'écran. À chaque bord, elle fait demi-tour et ajoute un à un compteur de rebonds, que le programme affiche. Il dessine aussi une traînée de carrés gris aux huit dernières positions de la balle. Sa RAM :

```asm
%define BALL_X       0x00       ; coin supérieur gauche de la balle, en pixels
%define BALL_Y       0x01
%define BALL_DX      0x02       ; pixels par trame, signé
%define BALL_DY      0x03
%define TRAIL        0x04       ; 8 entrées {x, y} : les 8 dernières positions (0x04-0x13)
%define BOUNCES      0x14       ; nombre de fois où la balle a touché un bord
%define TRAIL_POS    0x15       ; l'entrée de TRAIL écrite ensuite, 0-7
```

La balle part de (100, 60) en se déplaçant de 5 pixels vers la droite et de 3 vers le bas par trame : elle ne peut donc toucher aucun bord pendant sa première seconde. Une seconde après le départ, voici l'écran :

![bounce une seconde après le départ : BOUNCES 365](images/ch05-bounce.png)

365 rebonds, et la balle n'a rien touché. (La capture d'écran vient de `v32sim -r --fast --max-frames=400 --screenshot-at=60 bin/bounce.v32` ; le chapitre 11 explique les options.) Le reste du chapitre découvre pourquoi.

## Points d'arrêt : les autres formes

Le [chapitre 3](03-first-session.fr.md#plus-dun-point-darrêt) a utilisé `break LABEL`, `break 0xADDRESS` et `break FILE:LINE`. Deux autres formes sont utiles :

```text
v32sim> break 62
[break] line 62 has no code; using line 63
[break] 0x10000000 (StubBios.asm:63)
v32sim> break bounce.asm:64
[break] 0x20000046 (bounce.asm:64 in _record_trail)
```

- Un simple nombre décimal est une **ligne du fichier dans lequel vous êtes arrêté**. À la mise sous tension, ce fichier est celui du BIOS : `break 62` a donc posé un point d'arrêt dans `StubBios.asm`, pas dans `bounce.asm`. C'est surprenant la première fois. Nommez le fichier tant que vous n'êtes pas arrêté dans votre propre code. Un nombre hexadécimal (`0x...`) est toujours une adresse.
- Une ligne sans instruction (un commentaire, une étiquette seule, une ligne vide) est remplacée par la ligne suivante qui en a une, et v32sim le signale.

Une fois arrêté dans `bounce.asm`, `break 64` signifie `bounce.asm:64`. `break -a FILE:LINE` pose un point d'arrêt à chaque adresse d'une ligne qui en a plusieurs, comme une macro qui s'étend en plusieurs morceaux ou l'en-tête d'une boucle C.

**Depuis la ligne de commande.** `-b` (`--break`) pose un point d'arrêt avant le début de la session. Il accepte tout ce qu'accepte `break`, et vous pouvez le donner plusieurs fois :

```text
$ v32sim -b _count_bounce bin/bounce.v32
Vircon32 Simulator / Debugger  (v32sim 20261207-release)
=======================================
[ OFFSET ] [HEXVALUES] [OPC] [DST]
[10000004] 62 00 02 05 OUT   GPU_SelectedTexture, 0xFFFFFFFF
[10000005] FF FF FF FF
v32sim> continue
[breakpoint] triggered on 0x20000085 (bounce.asm:112 in _count_bounce)
[20000085] 4E 00 80 00 MOV   R0,              [0x00000014]
[20000086] 00 00 00 14
```

Avec `-r`, cela devient « exécuter jusqu'à `_count_bounce` », sans rien taper du tout.

## Pourquoi un point d'arrêt ne trouvera pas ce bogue

Le suspect évident est `_count_bounce`, la seule routine censée modifier `BOUNCES`. [`sessions/notcalled.cmd`](examples/bounce/sessions/notcalled.cmd) y pose un point d'arrêt et exécute une seconde :

```text
v32sim> break _count_bounce
v32sim> run 60
[2000003A] 0A 00 00 00 JMP   _frame
[2000003B] 20 00 00 16
v32sim> print/d ram:0x14
0x00000014/d: 365
```

`run 60` a exécuté ses 60 trames jusqu'au bout : `_count_bounce` ne s'est donc jamais exécuté, et pourtant `BOUNCES` vaut 365. Quelque chose d'autre écrit à l'adresse `0x14`. Un point d'arrêt n'aide que si vous savez *où* vous arrêter. Ici, vous savez *ce qui* change, mais pas où.

## Points de surveillance

Un **point de surveillance** arrête le programme quand une condition sur une valeur devient vraie. v32sim la vérifie après chaque instruction :

```text
watch[/d] LOCATION OP VALUE [NAME]
```

| Partie | Peut être |
|---|---|
| `LOCATION` | un registre (`R0`–`R15`, `SP`, `BP`, ..., `IP`), un port (nom ou hexadécimal à 3 chiffres), un mot de mémoire (hexadécimal avec plus de chiffres, `ram:0x..`) ou un symbole, y compris vos propres [étiquettes](04-looking-at-the-machine.fr.md#étiquettes-et-symboles) |
| `OP` | `==` (ou `=`), `!=`, `<`, `>`, `<=`, `>=` |
| `VALUE` | un nombre, ou un autre emplacement entre crochets (`[0x00000010]`, `[R3]`, `[TIM_FrameCounter]`) pour comparer deux valeurs |
| `NAME` | facultatif ; il apparaît dans le message d'arrêt, et `unwatch NAME` le retire |

`watch` sans argument liste les points de surveillance, et `unwatch N` ou `unwatch NAME` en retire un. La condition est vérifiée après chaque instruction : une session avec des points de surveillance tourne donc plus lentement. Pour `bounce`, cela ne se remarque pas.

## Attraper l'écriture fautive

`BOUNCES` part de 0 et devrait rester à 0 pendant au moins une seconde. Donc : arrêtons-nous quand il ne vaut pas 0. Voici [`sessions/watch.cmd`](examples/bounce/sessions/watch.cmd) :

```text
v32sim> label 0x00000014 bounces
v32sim> watch bounces != 0 changed
Watchpoint set: [0x00000014] != 0x00000000 (changed)
v32sim> continue
[wpoint] triggered: changed [0x00000014] != 0x00000000 (current: 0x0000008C vs 0x00000000)
[20000046] 4E 00 80 00 MOV   R0,              [0x00000001]
[20000047] 00 00 00 01
```

Le point de surveillance a arrêté le programme juste après le coupable. Un point de surveillance s'arrête **après** l'instruction qui a rendu la condition vraie : la ligne d'instruction montre donc la *suivante*, `0x20000046`, qui est `bounce.asm:64` d'après le `break` ci-dessus. L'instruction qui la précède, ligne 63, est l'écriture `mov [R2], R0` de `_record_trail`. Regardons autour :

```text
v32sim> print/d bounces
bounces(0x00000014)/d: 140
v32sim> print R2
R2: 0x00000014
v32sim> print/d ram:0x15
0x00000015/d: 8
v32sim> x/D _record_trail 6
0x2000003C/D: MOV R1, [0x00000015]
0x2000003E/D: MOV R2, R1
0x2000003F/D: IMUL R2, 0x00000002
0x20000041/D: IADD R2, 0x00000004
0x20000043/D: MOV R0, [0x00000000]
0x20000045/D: MOV [R2], R0
```

`R2`, l'adresse qu'a utilisée l'écriture, vaut `0x14` : `BOUNCES`. 140 est le x de la balle à ce moment-là. `TRAIL_POS` vaut 8, et `x/D` montre comment l'adresse a été calculée : `TRAIL + 2 * TRAIL_POS`, soit `4 + 16 = 0x14`. La traînée a des entrées de 0 à 7 : l'entrée 8 est donc juste après sa fin, et ses deux mots sont `BOUNCES` et `TRAIL_POS`. Le bogue est le test de retour au début dans `_record_trail` :

```asm
    iadd  R1, 1
    mov   R0, R1
    ige   R0, 9                 ; au-delà de la dernière entrée ?
```

Il devrait comparer avec 8 (`TRAIL_LEN`). Toutes les neuf trames, la traînée écrit sa 9e entrée par-dessus le compteur. (Elle écrit aussi par-dessus `TRAIL_POS`, mais l'instruction suivante y range 0.) Le [chapitre 8](08-changing-the-machine.fr.md) corrige le bogue dans une session en cours, sans recompiler, pour vérifier que c'était bien toute l'histoire.

> [!TIP]
> « Qui écrit ici ? », c'est à cela que servent les points de surveillance. Arrêtez-vous quand la valeur diffère de ce qu'elle devrait être, puis regardez l'instruction juste avant celle qui est affichée.

## Déclenchés sur front, et signés

Deux choses à propos des points de surveillance surprennent. [`sessions/edge.cmd`](examples/bounce/sessions/edge.cmd) les montre toutes deux avec la vitesse horizontale de la balle, `BALL_DX`, qui passe de 5 à -5 quand la balle touche le bord droit :

```text
v32sim> label 0x00000002 dx
v32sim> watch dx < 0 left
Watchpoint set: [0x00000002] < 0x00000000 (left)
v32sim> watch/d dx < 0 sleft
Watchpoint set: [0x00000002] < 0x00000000 [signed] (sleft)
v32sim> continue
[wpoint] triggered: sleft [0x00000002] < 0x00000000 [signed] (current: 0xFFFFFFFB vs 0x00000000)
v32sim> print/d TIM_FrameCounter
0x002/d: 106 (TIM_FrameCounter)
v32sim> continue
[wpoint] triggered: sleft [0x00000002] < 0x00000000 [signed] (current: 0xFFFFFFFB vs 0x00000000)
v32sim> print/d TIM_FrameCounter
0x002/d: 358 (TIM_FrameCounter)
v32sim> continue
[wpoint] triggered: sleft [0x00000002] < 0x00000000 [signed] (current: 0xFFFFFFFB vs 0x00000000)
v32sim> print/d TIM_FrameCounter
0x002/d: 610 (TIM_FrameCounter)
```

**Les comparaisons sont non signées, sauf si vous écrivez `/d`.** `left` ne s'est jamais déclenché. En nombre non signé, -5 vaut `0xFFFFFFFB`, environ quatre milliards, et rien n'est inférieur à 0. `watch/d` compare des nombres signés, et `sleft` s'est déclenché. Utilisez `/d` chaque fois que la valeur peut être négative : vitesses, décalages, différences, `int` du C.

**Un point de surveillance se déclenche sur front.** Il s'arrête quand sa condition *devient* vraie, pas tant qu'elle *est* vraie. Après le premier arrêt, `dx` est resté à -5 pendant environ 125 trames, le temps que la balle traverse l'écran, et rien ne s'est arrêté. L'arrêt suivant est venu quand il est redevenu positif au bord gauche, puis négatif au bord droit, 252 trames plus tard. Un point de surveillance déclenché sur niveau se serait arrêté après chaque instruction pendant ces 125 trames, ce qui n'est jamais ce qu'on veut.

La règle du front a une conséquence : **une condition déjà vraie au moment où vous la posez ne s'arrête pas** tant qu'elle n'est pas d'abord devenue fausse. [`sessions/already.cmd`](examples/bounce/sessions/already.cmd) pose `x > 200` alors que x vaut déjà 235 :

```text
v32sim> run 28
v32sim> print/d ram:0x0
0x00000000/d: 235
v32sim> watch 0x00000000 > 200 past
Watchpoint set: [0x00000000] > 0x000000C8 (past)
v32sim> continue
[wpoint] triggered: past [0x00000000] > 0x000000C8 (current: 0xFFFFFFFB vs 0x000000C8)
v32sim> print/d ram:0x0
0x00000000/d: -5
v32sim> print/d TIM_FrameCounter
0x002/d: 232 (TIM_FrameCounter)
```

Rien ne s'est produit sur le chemin du bord droit, où la condition était vraie tout du long. La balle est revenue, x est passé sous 200 et la condition est devenue fausse. Puis elle est redevenue vraie, et pas là où on pourrait s'y attendre. Au bord gauche, `_move_ball` laisse x passer à -5 le temps d'une instruction avant de faire faire demi-tour à la balle, et -5 comparé en **non signé** vaut `0xFFFFFFFB`, bien plus que 200. Les deux règles en un seul arrêt : `watch/d` aurait attendu que la balle dépasse 200 lors de son trajet suivant vers la droite.

## Surveiller un port ou un registre

Les ports et les registres fonctionnent comme la mémoire. [`sessions/more.cmd`](examples/bounce/sessions/more.cmd) utilise le compteur de trames :

```text
v32sim> watch TIM_FrameCounter == 100 f100
Watchpoint set: TIM_FrameCounter == 0x00000064 (f100)
v32sim> continue
[wpoint] triggered: f100 TIM_FrameCounter == 0x00000064 (current: 0x00000064 vs 0x00000064)
[20000016] 0E 00 00 00 CALL  _record_trail
[20000017] 20 00 00 3C
v32sim> print/d ram:0x0
0x00000000/d: 590
```

Le compteur de trames augmente quand une trame se termine : le programme s'est donc arrêté sur la première instruction de la trame 100, le `call _record_trail` de `_frame`, juste après le `wait` de la trame 99. C'est la façon d'« aller à la trame N » quand vous connaissez le numéro de trame de la console (98 trames de la cartouche, à 5 pixels chacune, ont mené la balle de x = 100 à 590). `run N`, lui, compte les trames *à partir de maintenant*.

Quelques registres qui valent la peine d'être surveillés :

| Point de surveillance | S'arrête quand |
|---|---|
| `watch SP < 0x003FFF00 deep` | la pile dépasse 255 mots : récursion incontrôlée, ou un `push` sans `pop` dans une boucle |
| `watch/d R5 < 0` | un compteur de boucle devient négatif |
| `watch IP >= 0x20000100` | l'exécution dépasse une adresse, par exemple en sautant dans des données |
| `watch R1 == [0x00000002]` | deux valeurs deviennent égales (un registre et un mot de RAM) |

## Surveiller une instruction : -w

`-w` (`--watch-for`) exécute le programme jusqu'à ce qu'un **mot d'instruction** donné soit exécuté. Il prend le mot entier de 32 bits en hexadécimal, tel que l'affiche `x/X`, et trouve donc une instruction exacte avec ses registres. `bounce` fait faire demi-tour à la balle avec `isgn R0`, dont le mot est `0xAC000000` :

```text
$ v32sim -r -w 0xAC000000 bin/bounce.v32
[watchfor] trigger encountered (0xAC000000)
[20000080] 4E 01 40 00 MOV   [0x00000003],    R0
[20000081] 00 00 00 03
v32sim> set source=true
  ASM bounce.asm:105:     mov   [BALL_DY], R0
v32sim> print/d ram:0x1
0x00000001/d: 345
```

Le premier `isgn R0` exécuté était le demi-tour vertical au bord inférieur (y = 345). Comme pour un point de surveillance, l'arrêt vient **après** l'instruction. `-w` ne compare que le mot, pas la valeur immédiate qui le suit, et quand le programme contient plusieurs `isgn R0`, il s'arrête sur celui qui s'exécute en premier. Servez-vous-en pour trouver « la première fois que le programme fait une division », « le premier `HLT` », ou la première utilisation d'une instruction que vous soupçonnez. Pour trouver un mot, `x/X LABEL N` affiche les mots de votre code.

## Jusqu'à ce qu'un texte apparaisse

Le [chapitre 4](04-looking-at-the-machine.fr.md#le-texte-à-lécran) a montré `console`, qui lit le texte dessiné avec la police du BIOS. `until "TEXT"` exécute jusqu'à ce que ce texte soit à l'écran. Il regarde une fois par trame, et seulement si l'écran a changé depuis la commande. Voici [`sessions/until.cmd`](examples/bounce/sessions/until.cmd) :

```text
v32sim> until "BOUNCES 1"
[until] "BOUNCES 1" appeared after 10 frames
v32sim> console

  BOUNCES 140
v32sim> until "BOUNCES 1$" timeout 600
[until] FAILED: "BOUNCES 1$" did not appear within 600 frames
v32sim> console

  BOUNCES 591
```

`TEXT` est cherché **n'importe où dans une ligne** : `BOUNCES 1` a donc été trouvé dans `BOUNCES 140` (encore le bogue à l'œuvre) au bout de 10 trames. Un `$` à la fin l'ancre à la fin de la ligne, et un `^` au début l'ancre à son début. Avec `$`, `BOUNCES 1` seul n'est jamais apparu. Le vrai premier rebond a lieu à la trame 96, mais le compteur qu'il incrémente est écrasé par des positions x depuis la trame 8 : il ne vaut donc jamais 1. Au bout de `timeout` trames (3600 par défaut, une minute), `until` abandonne. Dans un script, c'est cet échec qui vous dit que le programme est faux ; le chapitre 9 s'appuie dessus.

## Comment les arrêts interagissent

Tout ce que présente ce chapitre peut être actif en même temps. La règle est simple : **la première condition remplie arrête le programme**, quelle que soit la commande qui l'a lancé. Voici [`sessions/interact.cmd`](examples/bounce/sessions/interact.cmd) :

```text
v32sim> break _count_bounce
v32sim> watch TIM_FrameCounter == 50 f50
v32sim> run 200
[wpoint] triggered: f50 TIM_FrameCounter == 0x00000032 (current: 0x00000032 vs 0x00000032)
v32sim> unwatch f50
v32sim> run 200
[breakpoint] triggered on 0x20000085 (bounce.asm:112 in _count_bounce)
v32sim> print/d TIM_FrameCounter
0x002/d: 96 (TIM_FrameCounter)
```

`run 200` est devenu « exécuter jusqu'à la trame 50 », parce que le point de surveillance est arrivé en premier. Le second `run 200` s'est arrêté au premier rebond, à la trame 96. Un `run N` interrompu est terminé : il ne reprend pas quand vous faites `continue`. Il en va de même pour `next` :

```text
v32sim> unbreak 0
v32sim> tbreak _frame
v32sim> continue
[tbreak] triggered on 0x20000016 (bounce.asm:36 in _frame)
v32sim> break _move_ball
v32sim> next
[20000018] 0E 00 00 00 CALL  _move_ball
[20000019] 20 00 00 56
v32sim> next
[breakpoint] triggered on 0x20000056 (bounce.asm:78 in _move_ball)
v32sim> continue
[breakpoint] triggered on 0x20000056 (bounce.asm:78 in _move_ball)
```

`next` sur `call _move_ball` s'est arrêté *dans* `_move_ball`, sur le point d'arrêt, plutôt qu'après l'appel. Le `continue` a ensuite exécuté jusqu'au même point d'arrêt une trame plus tard, sans s'arrêter en chemin sur l'instruction qui suit l'appel : le `next` interrompu est oublié. (Dans les versions antérieures à `20261203-dev`, il ne l'était pas ; voir le [CHANGELOG](https://github.com/wedge1020/v32sim/blob/main/CHANGELOG.md).)

Les messages d'arrêt vous disent quelle condition a arrêté le programme :

| Message | Arrêté par |
|---|---|
| `[breakpoint] triggered on ...` | `break` ou `-b` |
| `[tbreak] triggered on ...` | `tbreak` ; le point d'arrêt a maintenant disparu |
| `[wpoint] triggered: NAME ...` | `watch` ; les valeurs comparées sont affichées |
| `[watchfor] trigger encountered (...)` | `-w` |
| `[until] "..." appeared after N frames` | `until` |
| `[signal] SIGINT encountered!` | Ctrl-C |
| *(aucun : la ligne d'instruction après `wait`)* | `run N` est arrivé à son terme |

Deux autres arrêtent le programme sans qu'on le leur demande : une instruction `HLT`, et une erreur du CPU. La seconde est le sujet du chapitre suivant.

## Résumé

| Pour s'arrêter... | Utilisez |
|---|---|
| sur une étiquette, une adresse ou une ligne | `break X`, `tbreak X`, `-b X` sur la ligne de commande |
| sur une ligne du fichier courant | `break LINE` (un simple nombre décimal) |
| quand une valeur change ou franchit une limite | `watch LOC OP VALUE` ; `/d` pour du signé ; déclenché sur front |
| quand une instruction s'exécute | `-w 0xWORD` |
| après N trames à partir de maintenant | `run N` |
| à la trame N de la console | `watch TIM_FrameCounter == N` |
| quand un texte apparaît à l'écran | `until "TEXT"` (`^`, `$`, `rows N`, `timeout N`) |

---

← [4. Examiner la machine](04-looking-at-the-machine.fr.md) · [Index](README.fr.md) · [6. Erreurs du CPU](06-cpu-errors.fr.md) →
