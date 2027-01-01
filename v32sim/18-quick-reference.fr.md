[English](18-quick-reference.md) | [Español](18-quick-reference.es.md) | **Français**

# 18. Aide-mémoire

Ce chapitre rassemble en quelques pages tout ce qu'enseigne la série : les commandes de session, les options de ligne de commande, les formats, l'environnement, les fichiers et les codes de sortie. Chaque ligne renvoie au chapitre qui l'explique. Il correspond à v32sim `20270101-release`. Pour la référence complète de l'outil lui-même, voyez `v32sim --help`, `help COMMAND` à l'invite, `man v32sim` et la page [USAGE](https://github.com/wedge1020/v32sim/blob/main/docs/USAGE.md).

## Sommaire

- [Lancer v32sim](#lancer-v32sim)
- [Commandes de session](#commandes-de-session)
- [Abréviations](#abréviations)
- [Emplacements, valeurs et formats](#emplacements-valeurs-et-formats)
- [Réglages](#réglages)
- [La manette](#la-manette)
- [Noms des statistiques](#noms-des-statistiques)
- [Options de ligne de commande](#options-de-ligne-de-commande)
- [Environnement](#environnement)
- [Fichiers](#fichiers)
- [Codes de sortie](#codes-de-sortie)
- [La boîte à outils](#la-boîte-à-outils)
- [Recettes](#recettes)

## Lancer v32sim

```text
v32sim [OPTION]... [CARTFILE.v32]
```

| Façon de travailler | Commande type | Chapitre |
|---|---|---|
| une session de débogage | `v32sim bin/game.v32` (s'arrête à la première instruction du BIOS) | 3 |
| exécuter, puis s'arrêter sur un point d'arrêt | `v32sim -r -b main bin/game.v32` | 5 |
| un script | `v32sim -q -C session.cmd bin/game.v32` ou `... < session.cmd` | 9 |
| une exécution sans affichage | `v32sim -r --fast --max-frames=600 -x bin/game.v32` | 9, 14 |
| un programme texte sur ce terminal | `v32sim --tty bin/shell.v32` (Ctrl-] pour le débogueur, Ctrl-\ pour la vitesse) | 10 |

Le BIOS est `-B FILE`, sinon `$V32BIOS`, sinon le StandardBios installé, sinon le StubBios fourni (chapitre 2). La première trame de la cartouche est la **trame 0 de la cartouche**, après que le BIOS a passé la main ; `--max-frames` et `run N` comptent depuis la mise sous tension (chapitre 1).

## Commandes de session

### Exécuter et arrêter

| Commande | Ce qu'elle fait | Chapitre |
|---|---|---|
| `step`, `next` | une instruction (`next` passe par-dessus un `CALL`) ; par ligne de source dans les modes source | 3, 7 |
| *(ligne vide)* | répète le dernier `step`, `next` ou `continue` | 3 |
| `continue` | reprend jusqu'à ce que quelque chose arrête l'exécution | 3 |
| `run N` (`wait N`) | reprend pendant N trames | 3 |
| `finish` | exécute jusqu'au retour de la fonction courante | 7 |
| `until [LINE \| FILE:LINE]` | exécute jusqu'à une ligne de source plus loin (sortie de boucle), ou jusqu'à cette ligne | 7 |
| `until "TEXT" [timeout N] [rows N]` | exécute jusqu'à ce que la console texte affiche TEXT (`^`, `$` l'ancrent à une ligne ; 3600 trames par défaut) | 5, 10 |
| `break [0xMEM \| LABEL \| FILE:LINE]` | pose un point d'arrêt, ou les liste | 5 |
| `tbreak ...` | un point d'arrêt à usage unique | 3 |
| `unbreak #` | supprime le point d'arrêt # | 5 |
| `watch[/d] LOC OP VALUE [LABEL]` | s'arrête quand la comparaison *devient* vraie (déclenchement sur front ; `/d` signé) | 5 |
| `watchlist`, `unwatch # \| LABEL` | liste ou supprime les points de surveillance | 5 |
| `ignore` | saute l'instruction courante (aussi lors d'un arrêt `-e`) | 6, 8 |
| Ctrl-C | arrête une session en cours d'exécution, à l'invite | 3 |
| `quit [N]` | quitte, avec le code de sortie N | 3, 9 |

### Observer

| Commande | Ce qu'elle fait | Chapitre |
|---|---|---|
| `print[/F] LOC` | affiche une valeur une fois | 4 |
| `x[/F] LOC [COUNT]` | COUNT mots à partir de LOC, un par ligne (`/D` décode les instructions ; un tableau C s'affiche en entier) | 4 |
| `display[/F] LOC [LABEL]`, `undisplay #` | affiche LOC à chaque arrêt | 4 |
| `label [0xMEM LABEL]`, `unlabel #` | liste ou ajoute des étiquettes | 4 |
| `backtrace` (`bt`) | les appels, avec les lignes de source quand elles sont connues | 7 |
| `frame \| up \| down [N]` | sélectionne un niveau de la pile | 7 |
| `locals [NAME]` | les variables locales du niveau sélectionné | 7 |
| `list [FILE:LINE \| FUNC]` | la source autour d'une ligne | 7 |
| `console [FILE]` | le texte en police du BIOS à l'écran, sous forme de texte | 4, 11 |
| `inventory` | RAM, BIOS, cartouche et carte mémoire, avec leurs textures et leurs sons | 4 |
| `mailbox [CHANNEL]` | la boîte aux lettres v32dev de la carte mémoire | 15 |
| `version`, `help [COMMAND]`, `?` | | 3 |

### Modifier

| Commande | Ce qu'elle fait | Chapitre |
|---|---|---|
| `set R3=5`, `set 0x20000010=-1`, `set GPU_ClearColor=0xFF000000` | un registre, un mot de la mémoire, un port (modifier `IP` est un saut) | 8 |
| `asm [@ADDR \| -x] INSTR` | assemble une instruction en mémoire, ou l'exécute une fois (`-x`) | 8 |
| `replace IP:X IR:Y IV:Z` | modifie un mot d'instruction | 8 |
| `save [FILE]`, `restore FILE` | l'état complet de la machine | 8 |
| `load cart\|memc:FILE`, `unload bios\|cart\|memc` | change un composant | 8, 15 |
| `gamepad [#] [COMMAND]` | voit les manettes ou appuie sur leurs boutons ([plus bas](#la-manette)) | 4, 10 |
| `kbd SUBCOMMAND`, `mouse SUBCOMMAND` | le clavier et la souris v32io | 10 |
| `dev SUBCOMMAND` | l'hôte v32dev natif : attach, detach, swap, format, info | 15 |
| `mark [NOTE]` | V32TRACE : découpe le rapport à cet endroit | 16 |

### Vérifier et mesurer

| Commande | Ce qu'elle fait | Chapitre |
|---|---|---|
| `expect[/d] LOC OP VALUE` | échoue (code de sortie 1 ; avec `-q`, l'exécution se termine) sauf si la condition est vraie | 9 |
| `expect console "TEXT" [rows N]` | échoue sauf si l'écran affiche TEXT à cet instant | 9, 11 |
| `expect stats NAME[.AGG] OP VALUE` | échoue sauf si une statistique de trame vérifie la condition | 13 |
| `stats [show]` | les compteurs de la dernière trame, avec moyenne, p95 et maximum | 13 |
| `stats regions [N]` | les régions auxquelles on a imputé le plus de pixels du GPU | 13 |
| `stats reset \| on \| off`, `stats save FILE [json]` | | 13 |
| `profile` | le profil des instructions (avec `-p` ou `set profile=true`) | 13 |
| `screenshot [FILE]` | l'écran sous forme de PNG | 11 |
| `screengrid [ARGS]`, `highlight [ARGS]`, `noextra [on\|off]` | la grille et les contours de régions par-dessus les captures d'écran | 11 |

Les lignes commençant par `#` sont des commentaires, dans une session comme dans un fichier de commandes.

## Abréviations

Tout début de commande non ambigu fonctionne ; quand plusieurs commandes partagent les premières lettres, la première du tableau de `help` l'emporte.

| Lettre | Commande | | Lettre | Commande |
|---|---|---|---|---|
| `b` | break | | `n` | next |
| `c` | continue | | `p` | print |
| `d` | display | | `q` | quit |
| `g` | gamepad | | `r` | **replace** (run est `ru`) |
| `h`, `?` | help | | `s` | step |
| `i` | ignore | | `w` | watch |
| `l` | label | | `x` | x |

Des abréviations plus longues : `se` set, `pro` profile, `in` inventory, `lo` load, `ru` run. Tapez le nom entier dans les scripts.

## Emplacements, valeurs et formats

| Emplacement | Signifie | Chapitre |
|---|---|---|
| `R0`–`R15`, `BP`, `SP`, `CR`, `SR`, `DR`, `IP`, `IR`, `IV` ; `reg` | registres (`reg` = R0–R15) | 4 |
| `0x500`, `GPU_ClearColor` | un port d'E/S : hexadécimal avec **3 chiffres au plus**, ou son nom | 4 |
| `0x20000010` | un mot de la mémoire : hexadécimal avec plus de chiffres ; `ram:0x75` pour un mot du bas de la RAM | 4 |
| `0xA-0xB` | une plage de mots | 4 |
| `[...]` | le mot à un emplacement ; `[[SYMBOL]]` le mot vers lequel pointe une variable pointeur | 4 |
| `SYMBOL[+N]`, `&SYMBOL` | une étiquette ou une globale C, son adresse | 4, 7 |
| `NAME.member.member` | un membre de structure (avec les types de débogage) | 7 |

Valeurs : `0xHEX`, `0bBINARY`, `0OCTAL`, `+/-SIGNED`, `UNSIGNED`, `F.LOAT`. Opérateurs de comparaison (`watch`, `expect`) : `=` `==` `!=` `<` `>` `<=` `>=` ; non signés sur 32 bits sauf avec `/d`.

| Format | Affiche | | Format | Affiche |
|---|---|---|---|---|
| `/X` | hexadécimal en majuscules (par défaut) | | `/d` | décimal signé |
| `/x` | hexadécimal en minuscules | | `/u` | décimal non signé |
| `/b` | binaire | | `/f` | flottant |
| `/o` | octal | | `/s` | chaîne |
| `/B` | booléen (TRUE/FALSE) | | `/D` | instruction décodée |

## Réglages

`set NAME=VALUE` (valeurs `true/false`, `on/off`, `yes/no`, `1/0`) ; `set` seul les liste.

| Réglage | Équivaut à l'option | Ce qu'il fait | Chapitre |
|---|---|---|---|
| `color` | `-c` | sortie en couleur | 3 |
| `deref` | `-d` | affiche l'adresse d'un déréférencement | 4 |
| `profile` | `-p` | compte les instructions pour `profile` | 13 |
| `errorchk` | `-e` | s'arrête *avant* une instruction qui déclencherait une erreur du CPU | 6 |
| `verbose` | `-v` | la trace des instructions | 6 |
| `source` | `--source` | affiche la ligne de source à chaque arrêt | 7 |
| `mode` | `-L` | `asm`, `src`, `C` ou `lua` : quelle source est affichée, et comment avancent `step` et `next` | 7, 16 |
| `debug` | `-D` | la sortie de débogage propre au simulateur | |

## La manette

| Commande | Effet |
|---|---|
| `gamepad` | affiche l'état de chaque manette |
| `gamepad 1` | sélectionne la manette 1 et l'affiche |
| `gamepad 0 connect`, `disconnect` | branche, débranche (**les manettes démarrent débranchées**) |
| `gamepad 0 start`, `up`, `A`, ... | **bascule** un bouton : une fois pour appuyer, une deuxième fois pour relâcher |

Un bouton appuyé se lit comme un nombre positif de trames de maintien, un bouton relâché comme un nombre négatif. Depuis la ligne de commande, `--input='START@0-3,UP@30-80'` maintient des boutons selon les trames de la cartouche et branche la manette de lui-même (chapitre 10).

## Noms des statistiques

Pour `expect stats`, `stats save` et le JSON de `--frame-stats` (chapitre 13) :

| Groupe | Noms |
|---|---|
| GPU | `gpu.draws` `gpu.dropped` `gpu.clears` `gpu.pixels` `gpu.tex_switches` `gpu.region_switches` `gpu.regions` `gpu.region_defs` `gpu.scaled_draws` `gpu.rotated_draws` `gpu.color_changes` `gpu.blend_changes` |
| SPU | `spu.cmds` `spu.plays` `spu.assignments` `spu.param_writes` `spu.channels_playing` |
| bus | `bus.movs_words` `bus.sets_words` `bus.gamepad_reads` `bus.memcard_accesses` |
| CPU | `cpu.instructions` `cpu.cycles` |

Agrégats (`NAME.AGG`) : `last` (par défaut), `mean`, `min`, `max`, `p50`, `p95`, `p99`, `total`. `gpu.pixels` compte aussi les effacements (115 200 pixels chacun).

## Options de ligne de commande

### La session

| Option | Effet | Chapitre |
|---|---|---|
| `-B FILE`, `--biosfile` | le BIOS | 2 |
| `-M FILE`, `--memcfile` | la carte mémoire | 15 |
| `-C FILE`, `--command-file` | des commandes lues dans un fichier | 9 |
| `-r`, `--run` | démarre en exécution, pas pas à pas | 5 |
| `-b SPEC`, `--break` | un point d'arrêt (répétable) : étiquette, adresse hexadécimale ou `FILE:LINE` | 5 |
| `-w OPCODE`, `--watch-for` | exécute jusqu'à ce mot d'instruction | 5 |
| `-E OFFSET`, `--entry-point` ; `-S` | où démarrer (`-S` : le début du BIOS, par défaut) | |
| `-e`, `-c`, `-d`, `-p`, `-v`, `-D` | voir [Réglages](#réglages) | |
| `-q`, `--batch`, `--quiet` | pour les scripts : pas d'invite, pas d'écho ; stdout ne contient que ce qu'affichent les commandes | 9 |
| `-x`, `--exit-status` | le code de sortie indique comment le programme s'est terminé | 9 |
| `-V`, `-h` | version, aide | 2 |

### Informations de débogage et langages

| Option | Effet | Chapitre |
|---|---|---|
| `-n`, `--no-debug` | ne lit aucun fichier de débogage | 7 |
| `--debug-dir=DIR` | cherche d'abord les fichiers de débogage dans DIR | 7 |
| `--cart-asm-debug`, `--cart-c-debug`, `--bios-asm-debug`, `--bios-c-debug` `=FILE` | désigne un fichier de débogage | 7 |
| `--symbol-file=FILE` | des symboles de données supplémentaires | 7 |
| `--source` ; `-L C\|lua\|src` | lignes de source à chaque arrêt ; le mode source | 7, 16 |
| `--heap[=PROG.asm]` | le tas de v32lua à chaque fin de trame | 16 |
| `--v32trace=PREFIX` (et `--v32trace-meta`, `--v32trace-labels`, `--v32trace-norestart`) | V32TRACE (spécification 2.5) pour une cartouche traduite | 16 |

### Exécution sans surveillance

| Option | Effet | Chapitre |
|---|---|---|
| `--max-frames=N` | s'arrête après N trames (depuis la mise sous tension) | 9 |
| `--dump=N[@ADDR]` | affiche N mots de la RAM après l'exécution (une étiquette fonctionne ; `NAME` essaie aussi `global_NAME` ; répétable) | 9 |
| `--expect-reach LABELS` | sort avec 0 quand l'une est atteinte, sinon `EXPECT MISSED` et 1 | 9, 12 |
| `--warn-halt`, `--halt-status=N` | le signale lors de HLT ; son code de sortie | 9 |
| `--fixed-clock[=Y,D,S]`, `--seed=N`, `--fixed-cycles` | date, générateur aléatoire et compteur de cycles reproductibles | 9 |
| `--fixed-rng[=N]` | comme `--seed=N` (1), et les graines du programme deviennent N | 9 |
| `--dirty-ram[=WORD\|random]` | remplit la RAM avec WORD (`0xFFFFFFFF`) au démarrage de la cartouche | 9 |
| `--host-math` | flottants et rotation tels que les fait cet ordinateur | 1, 17 |
| `--input=SCRIPT`, `--input2=SCRIPT`, `--input-port=N` | boutons selon les trames de la cartouche (`BUTTON[+BUTTON]@A-B,...` ou `@FILE`) | 10 |
| `--v32kbd[=PORT]`, `--kbd-input=SOURCE`, `--kbd-sync` | le clavier v32io (port 2 par défaut) | 10 |
| `--v32mouse[=PORT]` | la souris v32io (port 3 par défaut) | 10 |
| `--tty`, `--console-color=MODE`, `--cursor-color=COLOR` | mode texte plein écran | 10, 11 |
| `--console` | affiche l'écran texte à la fin | 11 |

### Captures d'écran

| Option | Effet | Chapitre |
|---|---|---|
| `--screenshot-at=FRAMES` | après ces trames de la cartouche (`N`, `A-B`, `A-B/STEP`, séparées par des virgules) | 11 |
| `--screenshot-file=PAT` | noms de fichiers, `%d` la trame (par défaut `v32sim-shot-%05d.png`) | 11 |
| `--screengrid[=SPEC]`, `--highlight=T:R[:COLOR]`, `--noextra` | grille et contours | 11 |

### Mesurer

| Option | Effet | Chapitre |
|---|---|---|
| `--frame-stats=FILE` (`--stats`) | une ligne CSV par trame et un résumé sur stderr | 13 |
| `--stats-format=json` | la même chose en JSON Lines | 13 |
| `--frame-stats-skip=N`, `--frame-stats-top=N` | exclut le logo du BIOS ; les régions dans le résumé | 13 |
| `--profile-top=N`, `--profile-by=function` | les adresses ou fonctions les plus chaudes sur stderr | 13 |
| `--profile-out=FILE`, `--profile-format=text\|bin` | le compte de chaque adresse | 13 |
| `--profile-event=KIND` | compte `instr`, `gpu-draw`, `gpu-portwrite`, `spu-write` ou `cycles` | 13 |
| `--gpu-trace=FILE`, `--spu-trace=FILE`, `--trace-dump=FILE` | enregistre et affiche des traces de ports | 16, 17 |
| `--audio=FILE` | le son de l'exécution dans un fichier WAV | 16 |
| `--time-breakdown`, `--frame-log=FILE` | où passe le temps propre de v32sim | 14 |

> [!TIP]
> Donnez leur fichier aux options de sortie avec `=` : `--frame-stats=out.csv`. Avec une espace, un nom de fichier oublié fait prendre à l'option l'argument suivant. Depuis `20261204-dev`, v32sim refuse d'écrire par-dessus un fichier Vircon32 et s'arrête avec le code de sortie 1 (chapitre 13).

### Vitesse

| Option | Effet | Chapitre |
|---|---|---|
| `--fast` (`--frame-us=0`) | pas de limitation au temps réel | 14 |
| `--frame-us=N` | microsecondes par trame (16666) | 14 |
| `--turbo[=report]` | `--fast` plus le saut des boucles d'attente et l'abandon d'une file GPU pleine | 14 |
| `--gpu-eager` | peint chaque commande GPU immédiatement | 14 |

### La carte mémoire et v32dev

| Option | Effet | Chapitre |
|---|---|---|
| `--v32dev-host=N=SPEC` | sert le canal N de la boîte aux lettres : `storage:FILE[,...]` ou `serial:stdio\|echo\|tcp=PORT[,...]` | 15 |
| `--v32dev-host-force` | formate par-dessus d'autres données | 15 |
| `--v32dev-doorbell[=MS]` | le protocole de sonnette (*doorbell*) | 15 |

## Environnement

| Variable | Sert à | Chapitre |
|---|---|---|
| `V32BIOS` | le BIOS quand `-B` n'est pas donné (les scripts d'outils la lisent aussi) | 2, 17 |
| `V32_INPUT`, `V32_INPUT2` | scripts de manette quand `--input`, `--input2` ne sont pas donnés | 10 |
| `V32DEV_SERVER`, `V32DEV_CH0`..`V32DEV_CH3` | le serveur v32dev intégré et ses canaux | 15 |
| `V32DEV_DISABLE` | pas de boîte aux lettres v32dev sur la carte | 15 |
| `NO_COLOR`, `COLORTERM`, `TERM` | ce que choisit `--console-color=auto` | 11 |
| `V32SIM`, `V32SIM_FLAGS`, `V32TC`, `V32SIM_HOME` | lues par les scripts de `tools/` | 17 |

## Fichiers

| Lus | |
|---|---|
| `NAME.vbin.debug`, `NAME.asm.debug` | étiquettes et table des lignes : à côté de la cartouche, dans `obj/`, `../obj/` ou `--debug-dir` |
| `NAME.asm.sym`, `NAME.vbin.sym`, `NAME.asm` | symboles de données |
| `NAME.vbin.vars` | variables locales pour `locals` |

| Écrits | |
|---|---|
| `v32sim.YYYYMMDD-HHMMSS.png`, `.sav` | noms par défaut pour `screenshot` et `save` |
| `v32sim-shot-NNNNN.png` | `--screenshot-at` |
| la carte mémoire | à la fin de chaque trame |
| `PREFIX.traps.txt`, `.blocks.txt`, `.trace.txt` | `--v32trace` |

## Codes de sortie

| Code | Signification | Chapitre |
|---|---|---|
| 0 | fin normale : HLT, `quit`, fin de l'entrée ; avec `-x`, la limite de trames après toutes les captures de `--screenshot-at` | 9 |
| 1 | une vérification a échoué (`expect`, `until` arrivé à expiration, `EXPECT MISSED`), ou un problème au démarrage : une option incorrecte, un fichier `-C` impossible à ouvrir, `--tty` sans terminal, une option de sortie désignant un fichier Vircon32 | 9, 13 |
| 2 | la limite de trames (`-x` seulement) | 9 |
| 3 | une erreur du CPU (`-x` seulement : l'exécution s'arrête au lieu d'entrer dans le gestionnaire du BIOS) | 6, 9 |
| 4 | `--batch` n'a pas pu analyser une commande, ou une commande `dev` a échoué | 9, 15 |
| 5 | `--dump` n'a pas pu afficher ce qui était demandé | 9 |
| 11, 12, 21 | au démarrage : un fichier de BIOS, de cartouche ou de carte ne peut pas être ouvert, ne peut pas être lu, n'est pas un fichier V32 | 2 |
| N | `quit N` ; `--halt-status=N` lors de HLT | 9 |

## La boîte à outils

Dans `tools/v32sim/` d'une version publiée (chapitre 17) :

| Script | Effet |
|---|---|
| `v32mkcart.sh [-o DIR] [-O LEVEL] [--cc-opt OPT] SRC` | compile une cartouche avec tous ses fichiers de débogage, quel que soit le langage |
| `v32sim-selfcheck.sh [--oracle] CART...` | exécute des cartouches qui se vérifient elles-mêmes (`test_errors`) |
| `v32sim-peek.sh [-F N] [-t] CART SYMBOL [COUNT]` | lit une globale après N trames |
| `v32sim-corpus.py [-F N] [-o CSV] [--shots DIR] CART...` | exécute beaucoup de cartouches : OK, HALT, CPU_ERROR, TRAP, TIMEOUT, SIM_ERROR |
| `v32sim-statdiff.py`, `v32sim-addrprof.py` | compare des statistiques de trames ; profil par fonction |
| `v32sim-statediff.py` | compare deux états sauvegardés |
| `vprof2cmd.py`, `v32io-script.py` | convertissent des scripts d'entrée |
| `v32sim-session.py`, `v32sim-golden.sh` | sessions tapées face à un programme texte, avec des écrans de référence |
| `oracle/build.sh COMPUTERSOFTWARE [OUT]` | compile les outils oracles : `v32orun`, `refrun`, `v32shot`, `v32gpureplay`, `v32peek`, `v32prof`, ... |

## Recettes

| Pour | Faites |
|---|---|
| trouver où s'est produite une erreur du CPU | `v32sim -r -x bin/game.v32`, puis `break 0xFAULT` donne la ligne (chapitre 6) |
| s'arrêter *avant* | `-e`, puis `ignore` pour la sauter (chapitre 6) |
| attraper une variable qui déraille | `watch/d [hp] < 0` (chapitre 5) |
| tester un jeu sans surveillance | `-q -C test.cmd` avec `gamepad`, `run`, `expect`, `quit` (chapitres 9, 12) |
| prouver qu'une étiquette est atteinte | `--expect-reach _game_over --max-frames=3000` (chapitre 12) |
| une image à la trame 120 de la cartouche | `--screenshot-at=120` (chapitre 11) |
| ce que coûte une trame | `--frame-stats=out.csv --frame-stats-skip=250` (chapitre 13) |
| une longue exécution, rapidement | `--turbo` (chapitre 14) |
| garder un meilleur score d'une exécution à l'autre | `-M card.memc` (chapitre 15) |
| vérifier v32sim face à la console | les outils oracles (chapitre 17) |

---

← [17. La boîte à outils et l'oracle](17-the-toolbox-and-the-oracle.fr.md) · [Index](README.fr.md)
