[English](03-first-session.md) | [Español](03-first-session.es.md) | **Français**

# 3. Une première session

Ce chapitre construit une petite cartouche avec ses fichiers de débogage, lance v32sim dessus, et passe en revue les commandes que vous taperez à chaque session : s'arrêter sur une étiquette, avancer d'une instruction à la fois, passer par-dessus un appel, exécuter des trames entières, prendre une image de l'écran, et ressortir. À la fin, vous saurez piloter v32sim à la main ; le chapitre [4](04-looking-at-the-machine.fr.md) porte sur ce qu'il faut regarder une fois arrêté.

Il vous faut v32sim ([chapitre 2](02-installing.fr.md)) et, pour construire l'exemple, v32as et le `packrom` officiel (la [série v32as](../v32as/02-installing.fr.md) les installe). Le programme et toutes les sessions de ce chapitre sont dans [`examples/tally/`](examples/tally/).

## Sommaire

- [Le programme](#le-programme)
- [Le construire avec ses fichiers de débogage](#le-construire-avec-ses-fichiers-de-débogage)
- [Lancer v32sim](#lancer-v32sim)
- [Lire la ligne d'instruction](#lire-la-ligne-dinstruction)
- [Obtenir de l'aide](#obtenir-de-laide)
- [Jusqu'à la cartouche : break et continue](#jusquà-la-cartouche--break-et-continue)
- [Une instruction à la fois : step et next](#une-instruction-à-la-fois--step-et-next)
- [Les lignes du source à chaque arrêt](#les-lignes-du-source-à-chaque-arrêt)
- [Plus d'un point d'arrêt](#plus-dun-point-darrêt)
- [Des trames entières : run, tbreak et une capture d'écran](#des-trames-entières--run-tbreak-et-une-capture-décran)
- [Arrêter un programme en cours d'exécution](#arrêter-un-programme-en-cours-dexécution)
- [Quitter](#quitter)
- [Des commandes plus courtes](#des-commandes-plus-courtes)
- [Des sessions depuis un fichier](#des-sessions-depuis-un-fichier)
- [Et ensuite](#et-ensuite)

## Le programme

[`tally.asm`](examples/tally/tally.asm) compte. À chaque trame, il ajoute un à un compteur de trames ; toutes les 60 trames, il ajoute un à un compteur de secondes ; chaque fois que le bouton A de la manette 0 est enfoncé, il ajoute un à un compteur d'appuis ; et il affiche les secondes et les appuis avec la police du BIOS. Les trois compteurs occupent les trois premiers mots de la RAM :

```asm
; variables en RAM (adresses de mots)
%define VAR_FRAMES   0x00       ; trames depuis le démarrage de la cartouche
%define VAR_SECONDS  0x01       ; secondes entières (FPS trames chacune)
%define VAR_PRESSES  0x02       ; nombre d'appuis sur A

%define FPS          60

_main:
    mov   R0, 0
    mov   [VAR_FRAMES], R0
    mov   [VAR_SECONDS], R0
    mov   [VAR_PRESSES], R0
_frame:
    call  _count_time
    call  _count_presses
    CLEAR COLOR_DARKBLUE
    mov   R0, 20
    mov   R1, 20
    mov   R2, _text_time
    call  _print_string
    ...
    wait
    jmp   _frame

; _count_time : trames + 1 ; toutes les FPS trames, secondes + 1.   Écrase R0, R1.
_count_time:
    mov   R0, [VAR_FRAMES]
    iadd  R0, 1
    mov   [VAR_FRAMES], R0
    imod  R0, FPS
    jt    R0, _count_time_done      ; pas encore une seconde entière
    mov   R1, [VAR_SECONDS]
    iadd  R1, 1
    mov   [VAR_SECONDS], R1
_count_time_done:
    ret
```

`_count_presses` a la même forme pour le bouton, et les routines d'affichage viennent d'un petit fichier partagé, [`examples/lib/text.asm`](examples/lib/text.asm). Inutile de lire couramment l'assembleur pour suivre ce chapitre ; il suffit de savoir que `_main` s'exécute une fois, que `_frame` s'exécute une fois par trame et appelle deux routines, et que `wait` termine la trame. (Si vous voulez le lire couramment, la [série v32as](../v32as/04-assembly-essentials.fr.md) l'enseigne.)

C'est un programme volontairement ennuyeux : il a une boucle, des appels, des variables en RAM, des entrées et des sorties, et rien d'autre, pour que chaque commande de ce chapitre et du suivant ait de quoi agir.

## Le construire avec ses fichiers de débogage

L'option `-g` demande à v32as des fichiers de débogage, et `--build-scripts` écrit un `Make.sh` qui refait la compilation (le [chapitre 5](../v32as/05-build-pipeline.fr.md) de la série v32as l'explique) :

```sh
$ cd examples/tally
$ v32as -g --build-scripts -o obj/tally.vbin tally.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ ls obj bin
bin:
tally.v32

obj:
tally.vbin
tally.vbin.debug
tally.vbin.sym
tally.xml
tallyOpt.xml
```

`bin/tally.v32` est la cartouche. Les deux fichiers de débogage sont ce que lit v32sim pour connaître vos noms :

```sh
$ head -n 6 obj/tally.vbin.debug
0x20000000,tally.asm,15,_main
0x20000002,tally.asm,16
0x20000004,tally.asm,17
0x20000006,tally.asm,18
0x20000008,tally.asm,20,_frame
0x2000000A,tally.asm,21
$ head -n 5 obj/tally.vbin.sym
# v32as symbols v1: kind,name,address,words,cfile,cline
F,_main,0x20000000,8,tally.asm,15
F,_frame,0x20000008,36,tally.asm,20
F,_count_time,0x2000002C,16,tally.asm,40
F,_count_time_done,0x2000003C,1,tally.asm,49
```

`.vbin.debug` contient une ligne par instruction : son adresse, le fichier et la ligne d'où elle vient, et l'étiquette qui commence là. `.vbin.sym` contient une ligne par étiquette, avec son adresse et sa longueur. v32sim les trouve tous deux tout seul, parce qu'ils sont dans le dossier `obj/` à côté du dossier `bin/` de la cartouche ([les règles de recherche](01-introduction.fr.md#la-place-de-v32sim-dans-la-chaîne-doutils)).

> [!NOTE]
> Les cartouches de cette série sont empaquetées avec `packrom`. Si une exécution ultérieure de `Make.sh` affiche `note: v32opt not used -- skipping the optimized (Opt) build`, c'est normal quand v32opt n'est pas installé ; le jumeau optimisé n'est pas nécessaire ici.

## Lancer v32sim

Donnez-lui la cartouche et rien d'autre :

```text
$ v32sim bin/tally.v32
Vircon32 Simulator / Debugger  (v32sim 20261207-release)
=======================================
[ OFFSET ] [HEXVALUES] [OPC] [DST]
[10000004] 62 00 02 05 OUT   GPU_SelectedTexture, 0xFFFFFFFF
[10000005] FF FF FF FF
v32sim>
```

v32sim a chargé le BIOS et la cartouche, mis la machine sous tension, lu la première instruction, et s'est arrêté avant de l'exécuter. Cette première instruction n'est pas celle de votre programme : l'adresse est `0x10000004`, dans la page du BIOS. Le CPU démarre toujours dans le BIOS ([chapitre 1](01-introduction.fr.md#le-bios-et-les-deux-comptes-de-trames)), et le BIOS saute vers votre cartouche quand il a fini.

## Lire la ligne d'instruction

Chaque fois que v32sim s'arrête, il affiche l'instruction qu'il s'apprête à exécuter, une ligne par mot machine :

```text
[10000004] 62 00 02 05 OUT   GPU_SelectedTexture, 0xFFFFFFFF
[10000005] FF FF FF FF
```

| Partie | Signification |
|---|---|
| `[10000004]` | l'adresse du mot, en hexadécimal. Vircon32 adresse des mots, pas des octets : le mot suivant est donc `10000005` |
| `62 00 02 05` | le mot lui-même, sous forme de quatre octets en commençant par le plus significatif : ici, le mot d'instruction `0x62000205` |
| `OUT   GPU_SelectedTexture, 0xFFFFFFFF` | l'instruction décodée : `out` vers le port `GPU_SelectedTexture`, avec la valeur `0xFFFFFFFF` (c'est-à-dire -1, la texture du BIOS) |
| `[10000005] FF FF FF FF` | le second mot de l'instruction : sa valeur *immédiate*. Les instructions qui prennent un nombre, une adresse ou une étiquette en ont une ; les autres tiennent en un seul mot |

L'en-tête `[ OFFSET ] [HEXVALUES] [OPC] [DST]` nomme ces colonnes. Avec les fichiers de débogage, une adresse qui porte une étiquette est affichée par son nom : `CALL _count_time` plutôt que `CALL 0x2000002C`.

> [!IMPORTANT]
> La ligne montre l'instruction qui va s'exécuter **ensuite**, pas celle qui vient de s'exécuter. Après un `step`, la ligne que vous voyez est l'instruction suivante ; ce qu'a fait la précédente se trouve dans les registres et la mémoire.

## Obtenir de l'aide

`help` liste toutes les commandes avec une description d'une ligne, et `help COMMAND` en explique une. Les premières lignes de la liste :

```text
v32sim> help
v32sim commands           description
========================= ============================
  asm [@ADDR|-x] INSTR    assemble an instruction (patch memory or run once)
  break [0xMEM|LABEL|FILE:LINE]  set breakpoint (or list them)
  unbreak #               remove breakpoint #
  continue                resume execution
  run N                   resume for N frames (also: wait N)
  until "TEXT" [timeout N]  resume until the text console shows TEXT
  expect ...              check a value or the text console (exit status 1 if it fails)
  step | next             step to next instruction (next: skip subroutines); in the source
                          modes (set mode = src|C|lua) they go by source line instead
  ...
```

et ses dernières lignes, sur les abréviations, font l'objet de [Des commandes plus courtes](#des-commandes-plus-courtes) plus bas. `?` équivaut à `help`.

## Jusqu'à la cartouche : break et continue

Rien dans le BIOS ne vous appartient : la première chose à faire est donc de le dépasser. Un **point d'arrêt** est une adresse où v32sim s'arrête avant d'exécuter l'instruction qui s'y trouve ; `break` en pose un, et `continue` exécute jusqu'à en atteindre un. Le reste de cette section et la suivante forment une seule session, [`sessions/first.cmd`](examples/tally/sessions/first.cmd), capturée avec `v32sim bin/tally.v32 < sessions/first.cmd` ; comme les commandes venaient d'un fichier, chacune apparaît après l'invite qui l'a lue, exactement comme si vous l'aviez tapée. Une ligne qui commence par `#` est un commentaire.

```text
v32sim> # chapter 3: stop at the start of the cartridge and walk through it
[10000004] 62 00 02 05 OUT   GPU_SelectedTexture, 0xFFFFFFFF
[10000005] FF FF FF FF
v32sim> break _main
[10000004] 62 00 02 05 OUT   GPU_SelectedTexture, 0xFFFFFFFF
[10000005] FF FF FF FF
v32sim> continue
[breakpoint] triggered on 0x20000000 (tally.asm:15 in _main)
[20000000] 4E 00 00 00 MOV   R0,              0x00000000
[20000001] 00 00 00 00
```

`break _main` connaissait l'étiquette grâce à `tally.vbin.debug`. Après chaque commande qui ne fait pas avancer le CPU, v32sim réaffiche l'instruction courante : `break` est donc suivi de la même ligne du BIOS. `continue` a exécuté le BIOS (deux trames, avec StubBios) et s'est arrêté à `0x20000000`, le premier mot de la cartouche, et le message d'arrêt dit où cela se trouve dans votre source : ligne 15 de `tally.asm`, dans `_main`. L'instruction sur le point de s'exécuter est `mov R0, 0`.

## Une instruction à la fois : step et next

`step` exécute une instruction et s'arrête de nouveau. Appuyer sur Entrée sur une ligne vide **répète** le dernier `step`, `next` ou `continue` : c'est ainsi qu'on parcourt du code rapidement :

```text
v32sim> step
[20000002] 4E 01 40 00 MOV   [0x00000000],    R0
[20000003] 00 00 00 00
v32sim> step
[20000004] 4E 01 40 00 MOV   [0x00000001],    R0
[20000005] 00 00 00 01
v32sim>
[20000006] 4E 01 40 00 MOV   [0x00000002],    R0
[20000007] 00 00 00 02
```

Ce sont les lignes 16 à 18, qui rangent 0 dans les trois variables. Le source disait `mov [VAR_FRAMES], R0` ; le mot machine dit `MOV [0x00000000], R0`, parce que `VAR_FRAMES` était un `%define` que l'assembleur a remplacé par sa valeur. Les noms des constantes définies par `%define` ne survivent pas à l'assemblage ; le chapitre [4](04-looking-at-the-machine.fr.md#étiquettes-et-symboles) montre comment donner des noms à des mots de RAM dans v32sim.

`next` est un `step`, sauf sur un `call` : là, il exécute toute la routine appelée et s'arrête à l'instruction qui suit le `call`. `step` sur un `call` entre **dans** la routine.

```text
v32sim> next
[20000008] 0E 00 00 00 CALL  _count_time
[20000009] 20 00 00 2C
v32sim> next
[2000000A] 0E 00 00 00 CALL  _count_presses
[2000000B] 20 00 00 3D
v32sim> step
[2000003D] 4E 00 00 00 MOV   R0,              0x00000000
[2000003E] 00 00 00 00
```

Le premier `next` a exécuté le dernier `mov` de `_main` (pas un appel, il s'est donc comporté comme `step`) et s'est arrêté sur `call _count_time`. Le deuxième a exécuté tout `_count_time` et s'est arrêté sur le `call` suivant. Le `step` est entré dans `_count_presses` : l'instruction sur le point de s'exécuter est sa première, à `0x2000003D`.

`print` affiche un registre (ou un mot de mémoire, ou un port ; le chapitre 4 les présente tous). `_count_time` vient de s'exécuter, et il laisse le nombre de trames modulo 60 dans `R0` :

```text
v32sim> print R0
R0: 0x00000001
[2000003D] 4E 00 00 00 MOV   R0,              0x00000000
[2000003E] 00 00 00 00
v32sim> print/d R0
R0/d: 1
```

Le format par défaut est l'hexadécimal ; `/d` demande un décimal signé. Une trame a été comptée, et `1 mod 60` vaut 1.

## Les lignes du source à chaque arrêt

`--source` ajoute à chaque arrêt la ligne du source de l'instruction suivante. La même session, lancée avec `v32sim --source bin/tally.v32 < sessions/first.cmd`, affiche à partir de `_main` :

```text
v32sim> continue
[breakpoint] triggered on 0x20000000 (tally.asm:15 in _main)
  ASM tally.asm:15:     mov   R0, 0
[20000000] 4E 00 00 00 MOV   R0,              0x00000000
[20000001] 00 00 00 00
v32sim> step
  ASM tally.asm:16:     mov   [VAR_FRAMES], R0
[20000002] 4E 01 40 00 MOV   [0x00000000],    R0
[20000003] 00 00 00 00
...
v32sim> next
  ASM tally.asm:21:     call  _count_presses
[2000000A] 0E 00 00 00 CALL  _count_presses
[2000000B] 20 00 00 3D
v32sim> step
  ASM tally.asm:53:     SELECT_PAD 0
[2000003D] 4E 00 00 00 MOV   R0,              0x00000000
[2000003E] 00 00 00 00
```

Désormais, chaque arrêt montre ce que vous avez écrit (`SELECT_PAD 0`, une macro) au-dessus de ce qu'exécute la machine (`MOV R0, 0`, la première instruction issue de l'expansion de la macro). `ASM` indique que la ligne vient d'un fichier assembleur ; avec un programme C ou Lua, il affiche `C` ou `LUA`. Avant que la cartouche démarre, les lignes indiquent `ASM StubBios.asm:70: (source not found)` : le BIOS a des informations de débogage, mais son fichier source n'est pas installé à côté de lui.

Vous pouvez activer et désactiver cet affichage au cours d'une session avec `set source=true` et `set source=false`.

## Plus d'un point d'arrêt

`break` prend une étiquette, une adresse (`break 0x20000032`) ou une ligne du source (`break tally.asm:43`), et sans argument liste les points d'arrêt. `unbreak N` retire celui qui porte le numéro N. Voici [`sessions/breaks.cmd`](examples/tally/sessions/breaks.cmd), sans les lignes d'instruction du BIOS répétées :

```text
v32sim> break _frame
v32sim> break _count_presses
v32sim> break tally.asm:43
[break] 0x20000032 (tally.asm:43 in _count_time)
v32sim> break
[0] 0x20000008 (tally.asm:20)
[1] 0x2000003D (tally.asm:53)
[2] 0x20000032 (tally.asm:43)
v32sim> continue
[breakpoint] triggered on 0x20000008 (tally.asm:20 in _frame)
[20000008] 0E 00 00 00 CALL  _count_time
[20000009] 20 00 00 2C
v32sim> continue
[breakpoint] triggered on 0x20000032 (tally.asm:43 in _count_time)
[20000032] AA 00 00 00 IMOD  R0,              0x0000003C
[20000033] 00 00 00 3C
v32sim> continue
[breakpoint] triggered on 0x2000003D (tally.asm:53 in _count_presses)
[2000003D] 4E 00 00 00 MOV   R0,              0x00000000
[2000003E] 00 00 00 00
v32sim> unbreak 1
v32sim> break
[0] 0x20000008 (tally.asm:20)
[1] 0x20000032 (tally.asm:43)
v32sim> continue
[breakpoint] triggered on 0x20000008 (tally.asm:20 in _frame)
[20000008] 0E 00 00 00 CALL  _count_time
[20000009] 20 00 00 2C
```

Quelques points à remarquer :

- `break tally.asm:43` a trouvé l'adresse de la ligne 43 dans le fichier de débogage, et l'a affichée. `break _frame` s'est arrêté à la ligne 20, pas à la 19 : la ligne 19 est l'étiquette `_frame:` elle-même, qui ne contient aucune instruction ; l'adresse de l'étiquette est celle de la première instruction qui la suit.
- Les points d'arrêt sont atteints dans l'ordre où le programme y arrive, pas dans l'ordre où ils ont été posés : `_frame`, puis la ligne 43 dans `_count_time`, puis `_count_presses`.
- **Les numéros se décalent.** Après que `unbreak 1` a retiré `_count_presses`, le point d'arrêt de la ligne 43 est devenu le numéro 1. Listez-les avec `break` avant d'en retirer un autre.
- Le dernier `continue` a exécuté le reste de la trame, le `wait` et le début de la trame suivante, puis s'est de nouveau arrêté sur `_frame` : un point d'arrêt placé dans une boucle arrête l'exécution à chaque passage.

## Des trames entières : run, tbreak et une capture d'écran

Le pas à pas convient pour quelques instructions. Un jeu fait son travail par trames, et `run N` exécute N trames puis s'arrête à la fin de la dernière. `tbreak` pose un point d'arrêt *temporaire*, retiré dès qu'il est atteint. `screenshot FILE` écrit l'écran, tel que le programme l'a dessiné jusque-là, dans un PNG. Voici [`sessions/frames.cmd`](examples/tally/sessions/frames.cmd), depuis la mise sous tension :

```text
v32sim> run 90
[2000002A] 0A 00 00 00 JMP   _frame
[2000002B] 20 00 00 08
v32sim> print/d ram:0x0
0x00000000/d: 89
[2000002A] 0A 00 00 00 JMP   _frame
[2000002B] 20 00 00 08
v32sim> print/d ram:0x1
0x00000001/d: 1
[2000002A] 0A 00 00 00 JMP   _frame
[2000002B] 20 00 00 08
v32sim> tbreak _count_time
[2000002A] 0A 00 00 00 JMP   _frame
[2000002B] 20 00 00 08
v32sim> break
[0] 0x2000002C (tally.asm:40)
      (one-shot)
[2000002A] 0A 00 00 00 JMP   _frame
[2000002B] 20 00 00 08
v32sim> continue
[tbreak] triggered on 0x2000002C (tally.asm:40 in _count_time)
[2000002C] 4E 00 80 00 MOV   R0,              [0x00000000]
[2000002D] 00 00 00 00
v32sim> run 30
[2000002A] 0A 00 00 00 JMP   _frame
[2000002B] 20 00 00 08
v32sim> screenshot obj/tally.png
[screenshot] wrote obj/tally.png
```

`run 90` s'est arrêté sur `jmp _frame`, l'instruction juste après `wait` : c'est là qu'une trame se termine dans ce programme, c'est donc là que `run` aboutit. 90 trames après la mise sous tension, le programme en a compté 89 des siennes (`ram:0x0`, le compteur de trames ; le BIOS a eu les premières) et une seconde entière (`ram:0x1`). `ram:` fait du nombre une adresse de RAM ; le chapitre 4 explique pourquoi `print 0x0` seul ne conviendrait pas.

Le `tbreak` est listé comme `(one-shot)`, a arrêté le `continue` suivant au début de `_count_time`, puis a disparu, si bien que `run 30` a exécuté ses 30 trames sans interruption. La capture d'écran :

![tally après deux secondes](images/ch03-tally.png)

> [!NOTE]
> Un point d'arrêt arrête `run` comme `continue`. Si un `run 90` s'arrête après une trame avec une ligne `[breakpoint]`, c'est qu'un point d'arrêt se trouvait sur le chemin : `break` le liste, `unbreak` le retire.

## Arrêter un programme en cours d'exécution

Un jeu ne se termine jamais de lui-même : un `continue` sans point d'arrêt devant lui tourne donc indéfiniment. Deux choses sont bonnes à savoir :

- v32sim tourne en **temps réel** par défaut : 60 trames par seconde, comme la console. Rien n'apparaît pendant qu'il tourne (il n'y a pas de fenêtre), mais le programme s'exécute bien.
- **Ctrl-C** l'arrête et vous rend l'invite, où que soit le programme.

Trois secondes de `continue`, puis Ctrl-C (ici envoyé par la commande `timeout`, sous la forme `timeout -s INT 3 v32sim bin/tally.v32`, avec `continue`, `print/d ram:0x0` et `quit` sur l'entrée standard) :

```text
v32sim> continue
[signal] SIGINT encountered!
v32sim> [2000002A] 0A 00 00 00 JMP   _frame
[2000002B] 20 00 00 08
v32sim> print/d ram:0x0
0x00000000/d: 179
```

179 trames en trois secondes : du temps réel. (Quand les commandes arrivent par un tube, la ligne d'instruction tombe juste après l'invite suivante ; dans un terminal, elle vient en premier.) `--fast` désactive le temps réel et exécute les trames aussi vite que l'ordinateur le peut ; le chapitre 14 porte sur la vitesse.

`-r` (`--run`) lance l'exécution du programme au lieu de s'arrêter sur la première instruction, comme si vous aviez tapé `continue` tout de suite. Ctrl-C vous rend l'invite de la même façon.

## Quitter

`quit` termine la session. v32sim affiche les registres internes du CPU et `SYSTEM HALTED` :

```text
v32sim> quit
------------------------------------
IP: 0x2000003D
IR: 0x4E000000
IV: 0x00000000
------------------------------------
SYSTEM HALTED
```

`IP` est le pointeur d'instruction (l'adresse de la prochaine instruction), `IR` le mot d'instruction et `IV` sa valeur immédiate : les trois nombres de la ligne d'instruction. Quand la liste d'affichage du chapitre 4 contient des éléments, ils sont affichés ici aussi.

`quit N` sort avec le code de sortie N, pour les scripts (`printf 'quit 7\n' | v32sim bin/tally.v32` sort avec le code 7). La fin de l'entrée fait la même chose que `quit` : Ctrl-D à l'invite, ou la fin d'un fichier de commandes.

## Des commandes plus courtes

Chaque commande peut être abrégée en un préfixe, et les plus courantes en une seule lettre. Voici les lettres seules :

| Lettre | Commande | | Lettre | Commande |
|---|---|---|---|---|
| `b` | `break` | | `n` | `next` |
| `c` | `continue` | | `p` | `print` |
| `d` | `display` | | `q` | `quit` |
| `g` | `gamepad` | | `r` | **`replace`** |
| `h`, `?` | `help` | | `s` | `step` |
| `i` | `ignore` | | `w` | `watch` |
| `l` | **`label`** | | `x` | `x` |

Deux pièges : `r` est `replace` (qui modifie une instruction), pas `run`, qui demande au moins `ru` ; et `l` est `label`, pas `list`. Quand plusieurs commandes commencent par les mêmes lettres, c'est la première de la table des commandes de v32sim qui l'emporte. Dans un script, écrivez les commandes en entier ; à l'invite, utilisez ce qui convient à vos doigts :

```text
v32sim> b _frame
v32sim> c
[breakpoint] triggered on 0x20000008 (tally.asm:20 in _frame)
v32sim> n
v32sim> n
v32sim> p/d ram:0x0
0x00000000/d: 1
```

(C'est le mode batch du chapitre 9, qui n'affiche que les messages d'arrêt et les valeurs.)

## Des sessions depuis un fichier

Chaque session de ce chapitre était un fichier de commandes. Il y a deux façons d'en donner un à v32sim :

- **l'entrée standard**, comme ci-dessus : `v32sim bin/tally.v32 < sessions/first.cmd`. Les commandes sont lues à l'invite une par une, comme si elles étaient tapées.
- **`-C FILE`** (`--command-file`) : `v32sim -C sessions/breaks.cmd bin/tally.v32` fait la même chose, et laisse l'entrée standard libre.

Un fichier peut aussi préparer une session et vous laisser à l'invite : mettez les points d'arrêt et les éléments d'affichage que vous voulez toujours dans `setup.cmd`, terminez-le sans `quit`, et lancez `v32sim -C setup.cmd bin/tally.v32`. Une fois le fichier épuisé, vous êtes à l'invite, et c'est vous qui tapez.

C'est le germe de tout ce que contient la seconde moitié de cette série : une fois qu'une session peut être écrite, elle peut être rejouée, sans surveillance, comme un test.

## Et ensuite

Vous savez maintenant arrêter un programme n'importe où et vous y déplacer. Le chapitre [4](04-looking-at-the-machine.fr.md) porte sur ce que vous voyez une fois arrêté : les registres, la mémoire, les ports, la manette et l'écran, et la façon de donner des noms aux mots de RAM du programme.

---

← [2. Installation](02-installing.fr.md) · [Index](README.fr.md) · [4. Examiner la machine](04-looking-at-the-machine.fr.md) →
