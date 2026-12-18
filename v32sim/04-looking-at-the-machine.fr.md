[English](04-looking-at-the-machine.md) | [Español](04-looking-at-the-machine.es.md) | **Français**

# 4. Examiner la machine

Le [chapitre 3](03-first-session.fr.md) a montré comment arrêter un programme. Ce chapitre porte sur ce qu'il faut regarder une fois qu'il est arrêté : les registres du CPU, des mots de mémoire, les ports d'E/S, les manettes et l'écran. Il montre aussi comment donner des noms à des mots de RAM et comment faire afficher des valeurs à chaque arrêt. Les exemples utilisent la même cartouche [`tally`](examples/tally/), et chaque session est un fichier de [`examples/tally/sessions/`](examples/tally/sessions/).

Pour garder les transcriptions courtes, ce chapitre omet la ligne d'instruction que v32sim réaffiche après chaque commande qui ne fait pas avancer le CPU. Une vraie session l'affiche après chaque commande, comme au chapitre 3.

## Sommaire

- [Les registres](#les-registres)
- [Une valeur, plusieurs formats](#une-valeur-plusieurs-formats)
- [Mémoire et ports : qui est qui](#mémoire-et-ports--qui-est-qui)
- [Étiquettes et symboles](#étiquettes-et-symboles)
- [Plusieurs mots : x](#plusieurs-mots--x)
- [Chaînes](#chaînes)
- [Les ports d'E/S](#les-ports-des)
- [Ce qui est chargé : inventory](#ce-qui-est-chargé--inventory)
- [Des valeurs à chaque arrêt : display](#des-valeurs-à-chaque-arrêt--display)
- [Appuyer sur les boutons à la main](#appuyer-sur-les-boutons-à-la-main)
- [Le texte à l'écran](#le-texte-à-lécran)
- [Résumé](#résumé)

## Les registres

Le CPU de Vircon32 a seize registres de 32 bits, de R0 à R15. Les cinq derniers ont un second nom, correspondant au rôle que leur donnent les instructions : R11 est le registre de compte CR, R12 la source SR, R13 la destination DR (tous trois utilisés par les instructions de copie de chaînes), R14 le pointeur de base BP et R15 le pointeur de pile SP. `print reg` les affiche tous. [`sessions/registers.cmd`](examples/tally/sessions/registers.cmd) s'arrête sur `_count_presses` et regarde :

```text
v32sim> break _count_presses
v32sim> run 60
[breakpoint] triggered on 0x2000003D (tally.asm:53 in _count_presses)
[2000003D] 4E 00 00 00 MOV   R0,              0x00000000
[2000003E] 00 00 00 00
v32sim> print reg
R0: 0x00000001
R1: 0x00000000
R2: 0x000000FB
R3: 0x00000000
...
R10: 0x00000000
R11(CR): 0x00000000
R12(SR): 0x00000000
R13(DR): 0x00000000
R14(BP): 0x003FFFFD
R15(SP): 0x003FFFEF
v32sim> print SP
R15(SP): 0x003FFFEF
v32sim> print [SP]
[R15(SP)>0x003FFFEF]: 0x2000000C
```

Le `run 60` n'a pas exécuté 60 trames. Il s'est arrêté dans la première, sur le point d'arrêt, comme le chapitre 3 l'avait prévenu. `R0` vaut 1, le nombre de trames modulo 60 qu'a laissé `_count_time`. `R2` contient ce que le BIOS y a laissé.

La pile croît vers le bas à partir du haut de la RAM, `0x003FFFFF`. Les crochets signifient « le mot à l'adresse » : `print [SP]` lit le mot sur lequel pointe le pointeur de pile. Ce mot est `0x2000000C`, l'adresse de retour qu'a empilée `call _count_presses`. C'est l'instruction qui suit l'appel, celle où le `ret` à la fin de `_count_presses` reviendra. Le `backtrace` du chapitre 7 lit ces adresses de retour pour vous. Pour l'instant, il suffit de savoir que `[SP]`, sur la première instruction d'une routine, indique d'où elle a été appelée.

`IP`, `IR` et `IV` (les trois nombres de la ligne d'instruction) sont aussi des registres : `print IP` fonctionne.

## Une valeur, plusieurs formats

Un registre ou un mot, ce ne sont que 32 bits. Le format après la barre oblique décide de la façon dont ils sont affichés :

```text
v32sim> set R6=-5
v32sim> print R6
R6: 0xFFFFFFFB
v32sim> print/d R6
R6/d: -5
v32sim> print/u R6
R6/u: 4294967291
v32sim> set R5=0x3FC00000
v32sim> print/f R5
R5/f: 1.5000
v32sim> print/d R5
R5/d: 1069547520
```

`set R6=-5` place -5 dans un registre (le chapitre 8 traite de la modification de la machine). En hexadécimal, cela donne `0xFFFFFFFB`. En entier signé, c'est -5, et en entier non signé, un peu plus de quatre milliards. Les bits de `R5` sont le flottant 1,5, ce qui, lu comme un entier, ne veut rien dire d'utile. La machine ne sait pas ce que vous vouliez dire : c'est vous qui choisissez le format.

| Format | Affiche | Exemple (`R6` = -5) |
|---|---|---|
| `/X` | hexadécimal en majuscules : le format par défaut des registres et de la mémoire | `0xFFFFFFFB` |
| `/x` | hexadécimal en minuscules | `0xfffffffb` |
| `/d` | décimal signé | `-5` |
| `/u` | décimal non signé | `4294967291` |
| `/o` | octal | `037777777773` |
| `/b` | binaire, les 32 bits | `11111111111111111111111111111011` |
| `/f` | les bits lus comme un flottant de 32 bits | `-nan` pour ces bits ; `1.5000` pour `0x3FC00000` |
| `/B` | booléen : `FALSE` pour 0, `TRUE` sinon | `TRUE` |
| `/s` | la chaîne vers laquelle pointe la valeur ([Chaînes](#chaînes)) | |
| `/D` | le mot décodé comme une instruction ([x](#plusieurs-mots--x)) | |

Il n'y a pas de `/c`. Un format inconnu est une erreur, et dans un script lancé avec `-q`, il met fin à l'exécution avec le code de sortie 4 (chapitre 9).

## Mémoire et ports : qui est qui

`print` accepte une adresse mémoire aussi bien qu'un registre. La difficulté, c'est que Vircon32 a deux espaces d'adressage. La mémoire est adressée par des nombres de 32 bits (la RAM à partir de `0x00000000`, le BIOS à partir de `0x10000000`, la cartouche à partir de `0x20000000`). Les ports d'E/S, par lesquels le CPU parle au GPU, au minuteur, aux manettes et au reste, ont de petits numéros, de `0x000` jusqu'à environ `0x700`. v32sim les distingue par le **nombre de chiffres hexadécimaux** : jusqu'à trois chiffres, c'est un port ; au-delà, c'est une adresse mémoire. Voici [`sessions/memory.cmd`](examples/tally/sessions/memory.cmd), après `run 120` :

```text
v32sim> print 0x1
0x001: 0x0000B1FC (TIM_CurrentTime)
v32sim> print 0x00000001
0x00000001: 0x00000001
v32sim> print ram:0x1
0x00000001: 0x00000001
v32sim> print/d ram:0x1
0x00000001/d: 1
```

`print 0x1` est le port 1, `TIM_CurrentTime` (l'heure du jour en secondes, la vôtre sera donc différente), et v32sim ajoute le nom du port pour que ce soit clair. Pour lire le mot de RAM 1 (le compteur de secondes de `tally`), écrivez l'adresse avec assez de chiffres, ou faites-la précéder de `ram:`, ce qui est plus court et ne peut pas être mal interprété. C'est pour cette raison que le `print/d ram:0x0` du chapitre 3 l'utilisait.

## Étiquettes et symboles

Écrire `ram:0x1` pour dire « secondes » finit par lasser. Un programme en C, ou accompagné d'un fichier de symboles, a des noms pour ses variables, mais `tally` range ses compteurs à des adresses données par `%define`, et ces noms disparaissent après l'assemblage (chapitre 3). La commande `label` donne un nom à n'importe quelle adresse pour le reste de la session :

```text
v32sim> label 0x00000000 frames
v32sim> label 0x00000001 seconds
v32sim> label 0x00000002 presses
v32sim> print/d seconds
seconds(0x00000001)/d: 1
v32sim> print/d &presses
&presses/d: 2
```

Une étiquette peut s'utiliser partout où une adresse le peut. `print NAME` affiche le mot à l'étiquette, et `&NAME` est l'adresse elle-même. `label` sans argument liste toutes les étiquettes, y compris celles des fichiers de débogage, avec le numéro que prend `unlabel N` pour en retirer une. Placez les lignes `label` en tête d'un fichier de commandes (le `-C setup.cmd` du chapitre 3), et chaque session démarre avec vos noms.

Les noms issus des fichiers de débogage fonctionnent de la même façon : chaque étiquette de `.vbin.debug` et de `.vbin.sym` (`_main`, `_count_time`, `_text_time`) est un symbole qu'acceptent `print`, `x`, `break` et `display`. C'est aussi le cas des variables globales d'un programme C compilé avec `v32cc -g`, dont le fichier `.asm.sym` est lu de la même façon ; le chapitre 7 en traite. `SYMBOL+N` désigne le N-ième mot après le symbole : `print buf+2` affiche donc le troisième mot d'un tableau nommé `buf`.

## Plusieurs mots : x

`x` (« examine ») affiche plusieurs mots à la suite, à partir d'une adresse ou d'un symbole. La même session continue :

```text
v32sim> x/d frames 3
frames(0x00000000)/d: 119
0x00000001/d: 1
0x00000002/d: 0
v32sim> x/D _count_time 6
0x2000002C/D: MOV R0, [0x00000000]
0x2000002E/D: IADD R0, 0x00000001
0x20000030/D: MOV [0x00000000], R0
0x20000032/D: IMOD R0, 0x0000003C
0x20000034/D: JT R0, _count_time_done
0x20000036/D: MOV R1, [0x00000001]
v32sim> x/X _text_time 4
_text_time(0x2000004C)/X: 0x00000054
0x2000004D/X: 0x00000049
0x2000004E/X: 0x0000004D
0x2000004F/X: 0x00000045
```

Les trois compteurs ensemble : 119 trames, 1 seconde, 0 appui. `/D` fait de `x` un désassembleur. Il décode six *instructions*, et non six mots, en avançant de deux mots à la fois quand une instruction a une valeur immédiate, et montre `_count_time` tel que la machine le voit. `x/X _text_time` montre qu'une chaîne Vircon32 occupe un caractère par mot : `0x54` `T`, `0x49` `I`, `0x4D` `M`, `0x45` `E`, terminée par un mot nul.

## Chaînes

`/s` affiche une chaîne. Il traite la valeur comme l'**adresse** de la chaîne, ce que vous avez dans un registre pendant que le programme la manipule. [`sessions/strings.cmd`](examples/tally/sessions/strings.cmd) s'arrête sur `_print_string`, qui reçoit l'adresse de la chaîne dans `R2` :

```text
v32sim> break _print_string
v32sim> continue
[breakpoint] triggered on 0x2000005E (text.asm:19 in _print_string)
[2000005E] 54 40 00 00 PUSH  R2
v32sim> print R2
R2: 0x2000004C
v32sim> print/s R2
R2/s: "TIME    "
v32sim> print/s _text_time
_text_time(0x2000004C)/s: ""
v32sim> print/s &_text_time
&_text_time/s: "TIME    "
v32sim> continue
[breakpoint] triggered on 0x2000005E (text.asm:19 in _print_string)
[2000005E] 54 40 00 00 PUSH  R2
v32sim> print/s R2
R2/s: "PRESSES "
```

`R2` contient `0x2000004C`, l'adresse de `_text_time`, et `print/s R2` la suit jusqu'au texte. `print/s _text_time` n'affiche rien, car `print _text_time` est le mot *à* l'étiquette, `0x54` (le `T`), et `/s` lit alors une chaîne à l'adresse `0x54`, un mot de RAM vide. Pour voir la chaîne à une étiquette, donnez son adresse : `print/s &_text_time`. C'est la même règle que pour le `char *` du C : `/s` veut un pointeur, et une étiquette désigne le tableau, pas un pointeur vers lui.

(L'instruction `PUSH R2` n'a pas de valeur immédiate : sa ligne tient donc en un seul mot.)

## Les ports d'E/S

Les ports peuvent être désignés par leur nom aussi bien que par leur numéro. Chaque port de la spécification Vircon32 a son nom, comme dans le BIOS et dans le `hw.inc` des exemples. Voici [`sessions/ports.cmd`](examples/tally/sessions/ports.cmd), après `run 60` :

```text
v32sim> print TIM_FrameCounter
0x002/u: 61 (TIM_FrameCounter)
v32sim> print/d 0x002
0x002/d: 61 (TIM_FrameCounter)
v32sim> print GPU_ClearColor
0x202/X: 0xFF400000 (GPU_ClearColor)
v32sim> print/d GPU_SelectedTexture
0x205/d: -1 (GPU_SelectedTexture)
v32sim> print/d INP_GamepadConnected
0x401/d: 0 (INP_GamepadConnected)
```

Contrairement aux registres et à la mémoire, un port a un format par défaut qui lui convient. Le compteur de trames est affiché en décimal non signé, et la couleur d'effacement en hexadécimal, où `0xFF400000` se reconnaît facilement comme le `COLOR_DARKBLUE` de `hw.inc`. `TIM_FrameCounter` est le compteur de trames de la console : 61 après `run 60`, parce qu'avec StubBios la cartouche démarre à la trame 2 ([chapitre 1](01-introduction.fr.md#le-bios-et-les-deux-comptes-de-trames)). La texture -1 est la texture du BIOS, qui contient la police. `INP_GamepadConnected` vaut 0 : aucune manette n'est branchée sur le port sélectionné. Cela compte dans [Appuyer sur les boutons à la main](#appuyer-sur-les-boutons-à-la-main).

## Ce qui est chargé : inventory

`inventory` liste la mémoire dont dispose la machine et ce qui y est chargé :

```text
v32sim> inventory
v32sim system inventory
===================================
RAM:     4MiW
BIOS:    2kiW
  > VTEX #0 (480x328) at 0x10000956
CART:  195W
MEMC: NOT LOADED
```

4 mébimots de RAM (16 Mio, puisqu'un mot fait 4 octets). Le BIOS contient son programme et une texture, la police. La cartouche fait 195 mots de programme, sans texture ni son propres. Il n'y a pas de carte mémoire. Quand les textures ou les sons d'un jeu ne sont pas là où il les attend, `inventory` est la première chose à vérifier.

## Des valeurs à chaque arrêt : display

`print` affiche une valeur une fois. `display` l'ajoute à la **liste d'affichage**, que v32sim affiche après chaque arrêt : vous pouvez ainsi regarder des valeurs évoluer pendant que vous avancez pas à pas ou continuez. Il prend les mêmes arguments et formats que `print`, et `undisplay N` retire l'élément N. [`sessions/display.cmd`](examples/tally/sessions/display.cmd) surveille le compteur d'appuis et le bouton A :

```text
v32sim> label 0x00000002 presses
v32sim> display/d presses
[ 0] 0x00000002/d: 0 "presses"
v32sim> display/d INP_GamepadButtonA
[ 0] 0x00000002/d: 0 "presses"
[ 1]      0x407/d: -3600 (INP_GamepadButtonA)
v32sim> break _count_presses
v32sim> continue
[breakpoint] triggered on 0x2000003D (tally.asm:53 in _count_presses)
[2000003D] 4E 00 00 00 MOV   R0,              0x00000000
[2000003E] 00 00 00 00
[ 0] 0x00000002/d: 0 "presses"
[ 1]      0x407/d: -3600 (INP_GamepadButtonA)
```

La liste vient après la ligne d'instruction, numérotée à partir de 0. Contrairement aux étiquettes et aux points d'arrêt, les éléments d'affichage sont aussi affichés quand vous faites `quit`.

`INP_GamepadButtonA` vaut -3600. Sur Vircon32, un port de bouton ne contient pas « relâché » ou « enfoncé », mais un nombre de trames. Une valeur positive indique depuis combien de trames le bouton est maintenu, une valeur négative depuis combien de trames il a été relâché. -3600 est le minimum, « pas touché depuis une minute ou plus », ce que vaut un bouton qui n'a jamais été pressé.

## Appuyer sur les boutons à la main

La commande `gamepad` joue le rôle de la manette. `gamepad 0 a` bascule le bouton A de la manette 0 : elle l'enfonce s'il est relâché et le relâche s'il est enfoncé. La session continue :

```text
v32sim> gamepad 0 a
[ 0] 0x00000002/d: 0 "presses"
[ 1]      0x407/d: -3600 (INP_GamepadButtonA)
v32sim> continue
[breakpoint] triggered on 0x2000003D (tally.asm:53 in _count_presses)
[ 0] 0x00000002/d: 0 "presses"
[ 1]      0x407/d: -3600 (INP_GamepadButtonA)
```

Rien ne s'est passé. Comme l'a montré `INP_GamepadConnected`, **la manette 0 n'est pas connectée** au démarrage de v32sim, et une manette déconnectée ignore ses boutons, comme une vraie console ignore un port vide. Connectez-la d'abord :

```text
v32sim> gamepad 0 connect
v32sim> gamepad 0 a
[ 0] 0x00000002/d: 0 "presses"
[ 1]      0x407/d: 1 (INP_GamepadButtonA)
v32sim> continue
[breakpoint] triggered on 0x2000003D (tally.asm:53 in _count_presses)
[ 0] 0x00000002/d: 1 "presses"
[ 1]      0x407/d: 2 (INP_GamepadButtonA)
v32sim> continue
[ 0] 0x00000002/d: 1 "presses"
[ 1]      0x407/d: 3 (INP_GamepadButtonA)
v32sim> gamepad 0 a
[ 0] 0x00000002/d: 1 "presses"
[ 1]      0x407/d: -1 (INP_GamepadButtonA)
v32sim> continue
[ 0] 0x00000002/d: 1 "presses"
[ 1]      0x407/d: -2 (INP_GamepadButtonA)
```

(Chaque `continue` s'est de nouveau arrêté sur `_count_presses` ; les lignes du point d'arrêt sont omises.)

Enfoncé, le bouton vaut 1, « maintenu depuis une trame ». `_count_presses` compte un appui quand la valeur vaut exactement 1, ce que teste la macro `PRESSED` : le compteur est donc passé à 1 pendant cette trame. Les trames suivantes lisent 2 et 3, et le compteur reste à 1, car un bouton maintenu compte pour un seul appui. Relâché, il vaut -1, puis -2.

`gamepad` sans argument affiche tous les ports d'entrée de la manette sélectionnée, de `INP_GamepadConnected` à `INP_GamepadButtonR`. `gamepad 0 up`, `left`, `b`, `start` et les autres fonctionnent comme `a`. Le chapitre 10 pilote les manettes depuis un script, trame par trame, sans s'arrêter.

## Le texte à l'écran

Les dernières commandes de la session retirent le bouton de la liste d'affichage et demandent le texte à l'écran :

```text
v32sim> undisplay 1
[ 0] 0x00000002/d: 1 "presses"
v32sim> continue
[ 0] 0x00000002/d: 1 "presses"
v32sim> console

  TIME    0

  PRESSES 1
```

`console` relit, sous forme de texte, le texte dessiné avec la police du BIOS. Ce n'est pas de la reconnaissance de caractères : v32sim remarque chaque fois que le GPU dessine une région de la texture de la police du BIOS et note de quel caractère il s'agit. Une ligne de texte fait 20 pixels : les deux lignes à y = 20 et y = 60 sortent donc avec une ligne vide entre elles. C'est le moyen le plus rapide de vérifier ce qu'un programme a affiché sans prendre de capture d'écran, et le chapitre 11 montre comment les scripts l'attendent et le testent. Ici, il indique un appui et 0 seconde : la session n'a exécuté que quelques trames.

## Résumé

| Commande | Effet |
|---|---|
| `print reg` | les seize registres |
| `print[/F] X` | un registre, un mot de mémoire, un port ou un symbole, au format F |
| `print [X]` | le mot dont l'adresse est dans X |
| `print &NAME` | l'adresse d'un symbole |
| `x[/F] X N` | N mots (ou, avec `/D`, N instructions) à partir de X |
| `label ADDR NAME` | nomme une adresse ; `label` liste, `unlabel N` retire |
| `display[/F] X` | affiche X à chaque arrêt ; `undisplay N` retire |
| `inventory` | RAM, BIOS, cartouche et carte, avec leurs textures et leurs sons |
| `gamepad N connect`, `gamepad N BUTTON` | brancher une manette ; basculer un bouton |
| `console` | le texte à l'écran écrit avec la police du BIOS |

Adresses : jusqu'à 3 chiffres hexadécimaux, c'est un port ; au-delà, c'est de la mémoire ; `ram:0x..` est un mot de RAM. `set` (vu ici pour les registres) modifie des valeurs ; c'est le sujet du chapitre 8.

Le chapitre 5 porte sur l'arrêt quand quelque chose se produit plutôt qu'à un endroit donné : les points de surveillance sur les registres, les ports et la mémoire, `until`, et la façon dont les arrêts interagissent.

---

← [3. Une première session](03-first-session.fr.md) · [Index](README.fr.md) · [5. S'arrêter où vous voulez](05-stopping-where-you-want.fr.md) →
