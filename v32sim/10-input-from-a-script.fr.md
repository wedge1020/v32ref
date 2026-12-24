[English](10-input-from-a-script.md) | [Español](10-input-from-a-script.es.md) | **Français**

# 10. Des entrées depuis un script

Un jeu auquel personne ne joue reste sur son écran titre. Pour le tester, ou pour atteindre le bogue qui se manifeste au niveau 2, le script doit jouer : appuyer sur START, diriger, tirer, taper. Ce chapitre présente les trois façons dont v32sim fournit des entrées à une cartouche : la commande `gamepad`, les options `--input` qui maintiennent des boutons selon le numéro de trame, et le clavier et la souris v32io, qui ressemblent à des manettes pour le programme.

Les programmes sont `tally` (chapitre 3), le **Pong** à deux joueurs de la série v32as, et un nouveau, `typer`, dans [`examples/typer/`](examples/typer/), qui lit le clavier v32io. Construisez `typer` comme les autres ; Pong se construit dans son propre dossier de la série v32as :

```sh
$ cd examples/typer
$ v32as -g --build-scripts -o obj/typer.vbin typer.asm && ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ cd ../../../v32as/examples/pong
$ v32as -g --build-scripts -o obj/pong.vbin pong.asm && ./Make.sh | tail -n 1
BUILD SUCCESSFUL
```

## Sommaire

- [La commande gamepad dans un script](#la-commande-gamepad-dans-un-script)
- [Maintenir des boutons par trame : --input](#maintenir-des-boutons-par-trame----input)
- [Appuis, maintiens et intervalles](#appuis-maintiens-et-intervalles)
- [Lancer une partie](#lancer-une-partie)
- [Deux joueurs : --input2](#deux-joueurs----input2)
- [Des scripts venus d'ailleurs](#des-scripts-venus-dailleurs)
- [Le clavier v32io](#le-clavier-v32io)
- [Taper dans un programme](#taper-dans-un-programme)
- [Les touches perdues](#les-touches-perdues)
- [Des touches depuis un fichier ou un tube](#des-touches-depuis-un-fichier-ou-un-tube)
- [Votre propre terminal : --tty](#votre-propre-terminal----tty)
- [La souris v32io](#la-souris-v32io)
- [Résumé](#résumé)

## La commande gamepad dans un script

Le [chapitre 4](04-looking-at-the-machine.fr.md#appuyer-sur-les-boutons-à-la-main) a appuyé sur A à la main : `gamepad 0 connect`, puis `gamepad 0 a` pour appuyer et de nouveau `gamepad 0 a` pour relâcher, car la commande *bascule* un bouton. Dans un script, avec un `run` entre les bascules, on obtient un appui d'une durée choisie. [`sessions/tap.cmd`](examples/tally/sessions/tap.cmd) appuie deux fois sur A, pendant trois trames puis pendant une :

```text
label 0x00000002 presses
gamepad 0 connect
run 10
gamepad 0 a
run 3
gamepad 0 a
run 10
gamepad 0 a
run 1
gamepad 0 a
run 10
print/d presses
expect presses == 2
```

```text
$ v32sim -q --fast bin/tally.v32 < sessions/tap.cmd
presses(0x00000002)/d: 2
```

Cela fonctionne, et c'est le bon outil quand l'entrée dépend de ce que le script a vu (appuyer sur A *quand* `until` trouve l'invite). Il a deux faiblesses : une bascule envoyée deux fois par erreur laisse le bouton enfoncé pour le reste de l'exécution, et la temporisation est en trames de la console, comptées à partir de l'endroit où se trouve le script à ce moment-là.

## Maintenir des boutons par trame : --input

`--input` décrit toutes les entrées d'une exécution en une seule chaîne : quels boutons sont maintenus pendant quelles **trames de la cartouche**. Le [chapitre 1](01-introduction.fr.md#trois-façons-de-lutiliser) s'en est servi :

```text
$ v32sim -r -q -x --fast --max-frames=60 --input='A@10-12,A@20' --dump=3 bin/tally.v32 < /dev/null
59
0
2
```

`A@10-12` maintient A pendant les trames 10, 11 et 12 de la cartouche ; `A@20` le maintient pendant la seule trame 20. Chaque partie est de la forme `BUTTONS@FRAMES`, et les parties sont séparées par des virgules :

- les boutons sont `LEFT`, `RIGHT`, `UP`, `DOWN`, `START`, `A`, `B`, `X`, `Y`, `L`, `R` (et `SELECT`, autre nom de `X`), reliés par `+` pour en maintenir plusieurs : `A+RIGHT@100-160` ;
- les trames sont un nombre (`@20`) ou un intervalle (`@10-12`) ; la trame 0 est la première trame de la cartouche, si bien que le même script fonctionne avec StubBios et StandardBios (chapitre 1) ;
- la manette est connectée pour vous.

Un bouton est maintenu pendant toute la trame, depuis son début : un programme qui lit la manette à la trame 10 voit A maintenu depuis 1 trame, à la trame 11 depuis 2, et à la trame 13 relâché depuis 1. C'est ainsi que la vraie console signale un bouton : la valeur de `INP_GamepadButtonA` est le nombre de trames depuis lesquelles il est enfoncé (positif) ou relâché (négatif), comme l'a montré le chapitre 4.

`--input-port=N` envoie le script à la manette N au lieu de la manette 0.

## Appuis, maintiens et intervalles

Ce qui compte comme un appui dépend du programme. `tally` compte la trame où A s'enfonce (sa macro `PRESSED` teste la valeur 1) : un maintien compte donc pour un appui, quelle que soit sa durée, et deux appuis demandent au moins une trame de relâchement entre eux :

```text
$ v32sim -r -q -x --fast --max-frames=60 --input='A@10-12,A@13-15' --dump=3 bin/tally.v32 < /dev/null | tail -n 1
1
$ v32sim -r -q -x --fast --max-frames=60 --input='A@10-12,A@14-15' --dump=3 bin/tally.v32 < /dev/null | tail -n 1
2
```

`A@10-12,A@13-15` est un seul maintien de six trames. Avec la trame 13 libre, ce sont deux appuis. Quand un script semble « perdre » un appui, cherchez deux intervalles qui se touchent.

Certains programmes ne réagissent à un appui que lorsqu'ils sont prêts à le recevoir : un menu qui ignore les premières trames, un jeu qui ne lit START que sur son écran titre. Un appui qui arrive pendant que le programme ne regarde pas ce bouton est perdu, comme sur la console. Laissez du temps au programme, ou vérifiez avec `until` qu'il est prêt, avant d'appuyer.

## Lancer une partie

L'écran titre de Pong attend START, et Haut ou Bas choisissent un ou deux joueurs :

```asm
_update_title:
    ...
    PRESSED R0, INP_GamepadUp       ; Haut ou Bas choisit le mode
    PRESSED R1, INP_GamepadDown
    ...
    PRESSED R0, INP_GamepadButtonStart  ; 1 seulement à la trame où START s'enfonce
    jf    R0, _update_title_done
    in    R0, TIM_FrameCounter      ; l'instant de l'appui fait une très bonne graine aléatoire
    out   RNG_CurrentValue, R0
    call  _new_game
```

Le chapitre 9 a vérifié avec `--expect-reach` qu'un point est marqué. Voici pourquoi le script a besoin de plus que START. Avec START seul, la partie démarre, mais personne ne marque en 600 trames :

```text
$ cd ../../../v32as/examples/pong
$ v32sim -r -q -x --fast --max-frames=600 --expect-reach _award_point --input='START@30' bin/pong.v32 < /dev/null
EXPECT MISSED _award_point
```

Pong garde les raquettes et la balle dans ses premiers mots de RAM (`V_PADDLE_Y` en 0 et 1, la position et la vitesse de la balle sous forme de flottants de 2 à 5). Un vidage après 400 trames montre la vitesse verticale de la balle, le mot 5, à 0 : Pong sert la première balle tout droit par le milieu, et les deux raquettes y attendent, si bien que la balle fait des allers-retours indéfiniment. Écartez la raquette gauche, et l'ordinateur marque :

```text
$ v32sim -r -q -x --fast --max-frames=600 --expect-reach _award_point --input='START@30,UP@40-80' bin/pong.v32 < /dev/null
EXPECT REACHED _award_point frame=158 ip=0x200000A3
```

C'est typique du jeu scripté : l'entrée qui mène à une partie d'un jeu doit être déduite de ce que fait le jeu, et il vaut la peine d'écrire pourquoi, à côté du script.

## Deux joueurs : --input2

La raquette droite de Pong est l'ordinateur dans une partie à un joueur et la manette 1 dans une partie à deux joueurs. `--input2` est le `--input` de la manette 1 (port 1). Choisissez deux joueurs avec Bas, lancez la partie, et déplacez les raquettes dans des directions opposées pendant 20 trames :

```text
$ v32sim -r -q -x --fast --max-frames=60 --input='DOWN@10,START@20,UP@30-49' --input2='DOWN@30-49' \
      --dump=2 bin/pong.v32 < /dev/null
28
268
```

Les deux raquettes partent de y = 148 et se déplacent de 6 pixels par trame : 20 trames vers le haut donnent 28, 20 trames vers le bas 268. La même entrée dans une partie à un joueur (sans `DOWN@10`) donne `28` et `148` : la manette 1 est ignorée, et l'ordinateur garde sa raquette au milieu tant que la balle attend d'être servie.

Deux scripts `--input`, c'est tout ce dont la plupart des tests ont besoin. Pour les manettes 2 et 3, utilisez la commande `gamepad` dans un script (`gamepad 2 connect`, `gamepad 2 start`, ...).

## Des scripts venus d'ailleurs

La syntaxe de `--input` est partagée avec d'autres outils de v32tools : les enregistreurs V32TRACE et les profileurs des traducteurs l'écrivent sous forme de ligne `V32_INPUT=` dans leurs rapports. Ainsi :

- `--input=@FILE` lit le script dans la ligne `V32_INPUT=` de FILE (et `--input2=@FILE` dans `V32_INPUT2=`) : une exécution enregistrée ailleurs peut donc être rejouée dans v32sim ;
- `V32_INPUT` et `V32_INPUT2` dans l'environnement sont utilisés quand les options ne sont pas données, ce qui permet à un Makefile de passer des entrées à une ligne de commande qu'il ne construit pas lui-même. v32sim le signale sur stderr (`[input] using V32_INPUT from the environment`), pour qu'une variable oubliée ne passe pas inaperçue.

```text
$ V32_INPUT='A@10,A@20,A@30' v32sim -r -q -x --fast --max-frames=60 --dump=3 bin/tally.v32 < /dev/null | tail -n 1
[input] using V32_INPUT from the environment
3
```

## Le clavier v32io

Le projet v32io ajoute un clavier et une souris à Vircon32 sans modifier la console : ils se branchent sur un port de manette et communiquent par les boutons de la manette. Un programme les lit comme il lit une manette, avec `in` depuis les ports `INP_`, et décode ce qu'il lit.

Le clavier, **v32kbd**, envoie un *événement de touche* par trame. Chaque événement est un code de touche accompagné de « enfoncée » ou « relâchée » :

- **Gauche et Droite forment un signal de bascule (*strobe*).** Chaque nouvel événement le fait passer de l'autre côté. Un programme qui voit le signal d'un autre côté qu'à la trame précédente sait qu'un nouvel événement est arrivé.
- **Haut maintenu signifie enfoncée, Bas maintenu signifie relâchée.**
- **Start, A, B, X, Y, L, R portent le code de touche sur 7 bits**, du bit 0 sur Start au bit 6 sur R. Une lettre est son code ASCII en minuscule, Maj est une touche à part entière (codes 6 et 7), Entrée vaut 13, Retour arrière 8.

[`typer.asm`](examples/typer/typer.asm) le décode en quelques courtes routines : `_read_key` regarde le signal de bascule, `_key_code` additionne les sept bits, `_key_event` tient compte de Maj et édite une ligne de texte. Il affiche la ligne en cours de frappe, la dernière ligne validée, et le nombre de lignes et d'appuis de touche qu'il a vus.

`--v32kbd` place un clavier émulé sur la manette 2, la troisième (on compte à partir de 0 ; nécessite v32sim 20261224-dev ou plus récent, auparavant c'était la manette 0). `--v32kbd=N` le place sur la manette N, comme `kbd attach N` dans un script. `typer` lit la manette 2. Dès lors, v32sim transforme du texte en événements de touche comme le ferait un clavier américain : une lettre majuscule donne Maj enfoncée, la lettre, Maj relâchée.

## Taper dans un programme

`kbd type "TEXT"` met en file un texte à taper, avec les échappements du C (`\n` pour Entrée, `\t` pour Tab, `\b` pour Retour arrière, `\e` pour Échap). `kbd key KEY` envoie une touche par son nom (`kbd key f1`, `kbd key ctrl+c`, `kbd key shift+tab`), et `kbd key KEY down` ou `up` la maintient ou la relâche. `kbd` seul affiche l'état du clavier :

```text
$ printf 'run 10\nkbd type "Hello, v32sim\\n"\nrun 60\nconsole\nkbd\n' | v32sim -q --fast --v32kbd bin/typer.v32

  TYPE A LINE AND PRESS ENTER

  > _

  LAST: Hello, v32sim

  LINES 1
  KEYS  14
v32kbd: on gamepad 2 (connected)
  events waiting: 0 of 256   text waiting: 0 bytes   modifiers held: none
  delivered: 30 events   dropped: 0   characters typed: 14   not in the BIOS font: 0
  replaced before the program read them: 0   sync: off (0 frames held)
  host input: none
```

Quatorze caractères (avec l'Entrée) sont devenus 30 événements : un appui et un relâchement pour chacun, plus Maj enfoncée et relâchée autour du `H`. À un événement par trame, la frappe est lente, environ 30 caractères par seconde. `run 60` lui a laissé le temps de finir.

## Les touches perdues

Le clavier ne garde que le dernier événement, comme le vrai. Si le programme ne lit pas la manette pendant une trame, l'événement de cette trame est remplacé par le suivant, et perdu. `typer` le provoque exprès : après chaque Entrée, il est « occupé » pendant 30 trames et ne lit pas le clavier. [`sessions/lost.cmd`](examples/typer/sessions/lost.cmd) tape deux lignes d'un coup :

```text
run 10
kbd type "one\ntwo\n"
run 120
console
kbd
```

```text
$ v32sim -q --fast --v32kbd bin/typer.v32 < sessions/lost.cmd

  TYPE A LINE AND PRESS ENTER

  > _

  LAST: one

  LINES 1
  KEYS  4
v32kbd: on gamepad 2 (connected)
  events waiting: 0 of 256   text waiting: 0 bytes   modifiers held: none
  delivered: 16 events   dropped: 0   characters typed: 8   not in the BIOS font: 0
  replaced before the program read them: 8   sync: off (0 frames held)
  host input: none
```

La seconde ligne n'est jamais arrivée. Les 16 événements ont tous été délivrés, mais 8 d'entre eux ont été **remplacés avant que le programme ne les lise** : l'état de `kbd` les compte, pour qu'un test puisse distinguer une touche perdue d'une faute de frappe. Deux façons de corriger le script :

**Attendre que le programme soit prêt**, comme le ferait une personne. Voici [`sessions/wait.cmd`](examples/typer/sessions/wait.cmd) :

```text
run 10
kbd type "one\n"
until "LAST: one$"
until "_$"
kbd type "two\n"
until "LAST: two$"
console
```

```text
$ v32sim -q --fast --v32kbd bin/typer.v32 < sessions/wait.cmd
[until] "LAST: one$" appeared after 8 frames
[until] "_$" appeared after 30 frames
[until] "LAST: two$" appeared after 8 frames

  TYPE A LINE AND PRESS ENTER

  >

  LAST: two

  LINES 2
  KEYS  8

  BUSY
```

Le curseur `_` revient quand `typer` lit de nouveau le clavier : `until "_$"` attend donc exactement cela. (Les lignes `[until]` sont sur stderr.)

**Ou retenir chaque événement jusqu'à ce que le programme ait lu le précédent** : `kbd sync on` dans le script, ou `--kbd-sync` sur la ligne de commande. [`sessions/sync.cmd`](examples/typer/sessions/sync.cmd) est `lost.cmd` précédé de `kbd sync on`, et donne `LAST: two`, `LINES 2`, `replaced before the program read them: 0` et `sync: on (30 frames held)` : les événements ont attendu 30 trames pendant que `typer` était occupé.

Servez-vous de la synchronisation pour savoir si les touches perdues sont le problème, et dans les scripts qui veulent seulement que le texte passe. Ne vous en servez pas pour tester la façon dont un programme gère une frappe rapide : le vrai clavier n'attend pas, et un programme qui ne le lit pas à chaque trame perd des touches sur la console.

## Des touches depuis un fichier ou un tube

`--kbd-input=SOURCE` tape tout ce qui arrive de SOURCE : un fichier, une FIFO, `stdin`, ou `fd:N` pour un descripteur de fichier ouvert. Il implique `--v32kbd`.

```text
$ printf 'from a file\n' > sessions/keys.txt
$ v32sim -r -q -x --fast --max-frames=120 --kbd-input=sessions/keys.txt --console bin/typer.v32 < /dev/null

  TYPE A LINE AND PRESS ENTER

  > _

  LAST: from a file

  LINES 1
  KEYS  12
$ printf 'from a pipe\n' | v32sim -r -q -x --fast --max-frames=120 --kbd-input=stdin --console bin/typer.v32
...
  LAST: from a pipe
```

Avec `--kbd-input=stdin`, l'entrée standard est le clavier : un script de commandes doit donc venir de `-C FILE`. Une FIFO reste ouverte : un autre programme peut y écrire pendant que v32sim tourne, ce qui permet à un banc de test de piloter un programme texte de façon interactive.

## Votre propre terminal : --tty

`--tty` donne votre terminal à un programme texte : v32sim affiche la console texte en plein écran, la redessine quand elle change, et envoie vos touches à un v32kbd sur la manette 2 (`--v32kbd=N` pour une autre).

```sh
v32sim --tty bin/typer.v32
```

Les flèches, Suppr, F1 à F12 et les combinaisons avec Ctrl et Alt sont traduites. **Ctrl-]** revient à l'invite du débogueur (le terminal vous est rendu), et `continue` revient au programme. **Ctrl-\** bascule entre le temps réel et la vitesse maximale (nécessite v32sim 20261220-dev ou plus récent) : pratique quand le programme a un long travail à faire. `--tty` demande un vrai terminal sur l'entrée et la sortie standard : il est donc destiné aux personnes, pas aux scripts. Il ne fonctionne qu'avec des programmes qui lisent un v32kbd. Un programme dont le texte n'est pas sur la grille de la police du BIOS (chapitre 11) s'affiche vide.

## La souris v32io

La souris, **v32mouse**, se compose de deux compteurs à 12 positions pour les deux axes et de trois boutons, elle aussi sur un port de manette. La décoder est plus compliqué que pour le clavier (voir le `lib/v32io/mouse.h` du projet v32io). `--v32mouse` en place une sur la manette 3, la quatrième (`--v32mouse=N` pour un autre port, ou `mouse attach N`), et la commande `mouse` la pilote :

```text
mouse move 12 -3        déplacer de 12 pas vers la droite et de 3 vers le haut
mouse click             bouton gauche : enfoncé, deux trames, relâché (aussi right, middle)
mouse down right        maintenir un bouton ; mouse up right le relâche
mouse wait 10           laisser passer 10 trames avant l'action suivante
mouse                   l'état : compteurs, boutons, actions en attente
```

Le périphérique envoie au plus 5 pas par axe et par trame : un long déplacement prend donc plusieurs trames. Les actions se mettent en file et sont délivrées une par trame, dans l'ordre, et `mouse` indique combien sont encore en attente :

```text
v32mouse: on gamepad 3 (connected)
  counters: x 1   y 10   buttons: left
  actions waiting: 2 of 4096   delivered: 5 frames   steps: x 12 y -3   dropped: 0
```

## Résumé

| Pour... | Utilisez |
|---|---|
| appuyer sur un bouton depuis un script | `gamepad N connect`, puis `gamepad N BUTTON` pour appuyer et de nouveau pour relâcher |
| maintenir des boutons pendant des trames de cartouche choisies | `--input='A@10-12,START+A@30'` (manette 0, ou `--input-port=N`) |
| jouer avec une deuxième manette | `--input2='...'` (manette 1) |
| rejouer des entrées enregistrées | `--input=@FILE`, `V32_INPUT=...` |
| brancher un clavier | `--v32kbd[=N]`, `kbd attach [N]` |
| taper | `kbd type "text\n"`, `kbd key NAME [down\|up]`, `--kbd-input=FILE\|stdin\|fd:N` |
| voir les touches perdues, ou les éviter | `kbd` (replaced before the program read them), `kbd sync on`, `--kbd-sync` |
| taper dans votre propre terminal | `--tty` (Ctrl-] pour l'invite, Ctrl-\ pour la vitesse) |
| brancher une souris | `--v32mouse[=N]`, `mouse move DX DY`, `mouse click` |

Jusqu'ici, l'écran était lu sous forme de texte. Le chapitre 11 s'intéresse aux pixels.

---

← [9. Scripts et mode batch](09-scripts-and-batch-mode.fr.md) · [Index](README.fr.md) · [11. Voir l'écran](11-seeing-the-screen.fr.md) →
