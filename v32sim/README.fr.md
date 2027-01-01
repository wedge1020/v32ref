[English](README.md) | [Español](README.es.md) | **Français**

# Déboguer et tester des programmes Vircon32 avec v32sim

Une série de tutoriels et de référence pour **v32sim**, le simulateur et
débogueur en mode texte pour la console imaginaire (fantasy console) [Vircon32](http://www.vircon32.com/).
Les autres séries de ce dépôt vous apprennent à *écrire* une cartouche, chacune
dans un langage ; celle-ci vous apprend à *regarder à l'intérieur* d'une cartouche
en cours d'exécution, quel que soit le langage dans lequel elle a été écrite :
l'arrêter, l'exécuter pas à pas, lire et modifier ses registres, sa mémoire et ses
ports, appuyer sur ses boutons depuis un script, prendre des photos de son écran,
mesurer ce que coûte une trame, et transformer tout cela en tests qui tournent
sans surveillance.

Cette série fait partie de **v32ref**, une collection plus large de documentation
et de tutoriels pour les v32tools : voir la [présentation générale](../README.fr.md).
Le matériel est documenté une seule fois, dans la [référence du langage d'assemblage](../asmref.fr.md),
et les chapitres y renvoient.

> [!NOTE]
> **État : terminé.** Les 18 chapitres sont écrits et correspondent à v32sim
> `20270101-release`.

> [!TIP]
> **Essayez-la dans votre navigateur**, sans rien installer : [wedge1020.github.io/v32ref/v32sim](https://wedge1020.github.io/v32ref/v32sim/) affiche cette série à côté d'un éditeur, de l'émulateur et de son débogueur, avec un premier programme à arrêter et à examiner. [Comment suivre les tutoriels](../v32emu-ide.fr.md).

## À qui elle s'adresse

Vous avez compilé au moins une cartouche Vircon32, ou êtes sur le point de le faire,
avec l'un des outils : l'assembleur avec [v32as](../v32as/README.fr.md), le C avec
[v32cc](../v32cc/README.fr.md), le C++ avec [v32cxx](../v32cxx/README.fr.md), Lua avec
[v32lua](../v32lua/README.fr.md), ou le compilateur et l'assembleur officiels. Vous voulez
savoir pourquoi elle fait ce qu'elle fait, ou prouver qu'elle fait ce qu'elle doit faire.

Vous n'avez pas besoin de connaître le langage d'assemblage pour commencer. Les premiers
chapitres travaillent au niveau de la machine (registres, mots, instructions), parce que
c'est ce que montre v32sim quand il ne sait rien d'autre, et ils utilisent un petit
programme en assembleur parce que c'est le moyen le plus court de montrer chaque partie
de la machine. Le chapitre 7 passe au débogage au niveau source en C, C++ et Lua, et à
partir de là, le langage dans lequel vous avez écrit est celui que vous voyez.

Si vous avez lu le [chapitre sur le débogage](../v32as/15-debugging.fr.md) de la série
v32as, vous avez déjà rencontré v32sim. Ce chapitre l'utilise pour trouver des bogues
en assembleur ; cette série porte sur l'outil lui-même, dans toutes ses parties, pour
tous les langages.

## Ordre de lecture

Lisez les chapitres 1 à 4 dans l'ordre : ils installent l'outil et enseignent la
session dont vous vous servirez pour tout le reste. Ensuite, les parties peuvent être
lues selon vos besoins.

| # | Document | Ce qu'il couvre |
|---|---|---|
| | **Premiers pas** | |
| 1 | [Introduction](01-introduction.fr.md) | Ce qu'est un simulateur et ce qu'il n'est pas, ce que v32sim modélise et ce qu'il laisse de côté, comment il a été vérifié par rapport à la vraie console, ses trois façons de travailler (une session de débogage, un script, une exécution sans affichage), le BIOS et les deux comptes de trames, sa place dans la chaîne d'outils |
| 2 | [Installation](02-installing.fr.md) | Un zip de version ou une compilation à partir des sources (avec ou sans flex et bison), `make install` et `sysinstall`, les pages de manuel, quel BIOS il charge et comment choisir, `PATH`, une liste de vérification, le dépannage |
| 3 | [Une première session](03-first-session.fr.md) | Compiler une petite cartouche avec ses fichiers de débogage, lancer v32sim, lire ses lignes, `break`, `continue`, `step`, `next`, la ligne vide, `run N`, `tbreak`, Ctrl-C, une capture d'écran, `quit`, les abréviations et `help` |
| 4 | [Examiner la machine](04-looking-at-the-machine.fr.md) | Les registres et leurs noms, les formats de nombres, les pages de la mémoire, les mots de la RAM et la règle des trois chiffres, étiquettes et symboles, `x` et les instructions décodées, les chaînes, les ports d'E/S, la liste d'affichage, la manette à la main, la console texte, `inventory` |
| | **Le débogueur** | |
| 5 | [S'arrêter où vous voulez](05-stopping-where-you-want.fr.md) | Points d'arrêt sur des étiquettes, des adresses et des lignes, `-b`, points de surveillance sur les registres, les ports et la mémoire (déclenchés sur front, signés), attendre un opcode, `run N`, `until "TEXT"`, comment les arrêts interagissent |
| 6 | [Erreurs du CPU](06-cpu-errors.fr.md) | Les onze erreurs matérielles, ce que le CPU laisse dans R0 à R3, le gestionnaire d'erreurs du BIOS (StandardBios et StubBios, la ligne `V32ERR`), `-e` pour voir venir une erreur, `-x` pour s'y arrêter, d'un écran d'erreur à une ligne de source |
| 7 | [Débogage au niveau du source](07-source-level-debugging.fr.md) | Les fichiers de débogage et qui les écrit (v32as, v32cc, v32lua, v32c++, les outils d'origine), `--source`, les modes source, `step`, `next`, `finish`, `until` par ligne, `list`, les niveaux de pile et `bt`, `locals`, les globales C et les membres de structures, le code optimisé après v32opt |
| 8 | [Modifier la machine](08-changing-the-machine.fr.md) | `set` sur les registres, la mémoire et les ports, l'assembleur en direct (`asm`), `replace`, `ignore`, `save` et `restore`, comparer deux états, changer de cartouche ou de carte mémoire |
| | **Exécution sans surveillance** | |
| 9 | [Scripts et mode batch](09-scripts-and-batch-mode.fr.md) | Fichiers de commandes et entrée standard, `-q`, ce qui va sur stdout et sur stderr, `expect`, `quit N`, `-x` et les codes de sortie, `--dump`, `--expect-reach`, exécutions reproductibles (`--fixed-clock`, `--seed`, `--fixed-cycles`) |
| 10 | [Des entrées depuis un script](10-input-from-a-script.fr.md) | La commande `gamepad`, `--input` et `--input2` par trame de la cartouche, deux joueurs, le clavier et la souris v32io, taper dans un programme texte, `--tty` |
| 11 | [Voir l'écran](11-seeing-the-screen.fr.md) | `screenshot` et `--screenshot-at`, les numéros de trame, la grille et les contours de régions, la console texte (`console`, `--console`, couleurs) et le texte qu'elle ne voit pas, ce que modélise le GPU logiciel |
| 12 | [Tester un jeu](12-testing-a-game.fr.md) | Une suite de tests pour Pong, Snake et Starfall de la série : atteindre une étiquette, jeu scripté, vérifier la RAM et l'écran, captures d'écran de référence, le lanceur et `make test`, les mêmes tests sur des compilations optimisées, un test de fumée de chaque cartouche |
| | **Mesurer** | |
| 13 | [Performances](13-performance.fr.md) | Le budget d'une trame en chiffres : `--frame-stats` et ses colonnes, `stats` dans une session, les dessins du GPU et le coût des régions, `--profile-top` par adresse et par fonction, `--profile-out`, comparer deux compilations |
| 14 | [Vitesse](14-speed.fr.md) | Le temps réel, `--fast`, `--frame-us`, `--turbo` et ce qu'il saute, `--gpu-eager`, `--time-breakdown` : raccourcir les longues exécutions sans changer ce qu'elles calculent |
| | **Périphériques et cas particuliers** | |
| 15 | [La carte mémoire et v32dev](15-the-memory-card-and-v32dev.fr.md) | Les fichiers de carte, le meilleur score de Snake d'une exécution à l'autre, la boîte aux lettres v32dev, l'hôte natif (`--v32dev-host`, `dev`), les périphériques de stockage et série |
| 16 | [Aides au langage et traces](16-language-aids-and-traces.fr.md) | Les valeurs Lua en mémoire (`-L lua`), le tas de v32lua (`--heap`), les symboles C, les traces du GPU et du SPU, le son dans un fichier WAV, V32TRACE pour les cartouches traduites |
| | **Au-delà du simulateur** | |
| 17 | [La boîte à outils et l'oracle](17-the-toolbox-and-the-oracle.fr.md) | Les scripts d'aide de `tools/`, les outils oracles construits sur la logique de console d'origine, que faire quand v32sim et l'émulateur ne sont pas d'accord, signaler un bogue |
| 18 | [Aide-mémoire](18-quick-reference.fr.md) | Chaque commande, option, format et code de sortie en quelques pages |
| | [examples/](examples/README.fr.md) | Les programmes et les scripts de session des chapitres |

```mermaid
flowchart LR
    c1[1 Introduction] --> c2[2 Installation] --> c3[3 Première session] --> c4[4 La machine]
    c4 --> dbg
    c4 --> auto
    subgraph dbg [le débogueur]
        c5[5 S'arrêter] --> c6[6 Erreurs du CPU]
        c5 --> c7[7 Niveau source]
        c5 --> c8[8 Modifier l'état]
    end
    subgraph auto [exécution sans surveillance]
        c9[9 Scripts] --> c10[10 Entrées] --> c11[11 Écran] --> c12[12 Tester un jeu]
    end
    auto --> meas
    subgraph meas [mesurer]
        c13[13 Performances] --> c14[14 Vitesse]
    end
    dbg --> special
    subgraph special [cas particuliers]
        c15[15 Carte mémoire]
        c16[16 Aides au langage]
        c17[17 Boîte à outils et oracle]
    end
```

## Comment lire les blocs de code

- **Les blocs `text`** sont des sessions v32sim et d'autres sorties. Une session a été
  capturée en fournissant les commandes sur l'entrée standard, si bien que chaque commande
  que vous taperiez apparaît après l'invite `v32sim>` qui l'a demandée. Quand un bloc est
  raccourci, le texte dit comment (`head`, `grep` ou `...`).
- **Les blocs `sh`** sont pour Linux et macOS (et le shell MSYS2 sous Windows). Une
  ligne qui commence par `$ ` est une commande que vous tapez, suivie de sa sortie ;
  quand il n'y a pas de `$`, le bloc est un script ou une liste de commandes.
- **Les blocs `asm`** sont de l'assembleur v32as, et les blocs `c`, `cpp` et `lua` les
  autres langages. Un programme complet se trouve toujours aussi dans [examples/](examples/README.fr.md).
- **Les blocs `mermaid`** sont des diagrammes, dessinés par GitHub quand vous consultez la page.

Les remarques apparaissent dans des encadrés : *Remarque* pour quelque chose qu'il est bon
de savoir, *Astuce* pour une meilleure façon de faire, *Important* pour quelque chose qui
peut causer des problèmes, *Attention* pour quelque chose qui peut faire perdre du travail.

Chaque chapitre se termine par une ligne de liens : chapitre précédent, cet index,
chapitre suivant.

## Conventions

- **Version.** La série décrit **v32sim `20270101-release`**, avec v32as
  `20270101-release` pour compiler les exemples en assembleur, v32cc
  `20270101-release` et v32opt `20270101-release` pour ceux en C, v32lua `20270101-release` pour ceux en Lua, et v32io
  `20261227-dev` pour la bibliothèque v32dev du chapitre 15. Lancez `v32sim --version` pour voir
  ce que vous avez ; ce qui a changé d'une version à l'autre est dans le
  [CHANGELOG](https://github.com/wedge1020/v32sim/blob/main/CHANGELOG.md) du projet.
- **Source de vérité.** Ces chapitres enseignent ; les documents du projet lui-même sont
  la référence : le [README](https://github.com/wedge1020/v32sim/blob/main/README.md)
  de v32sim décrit chaque commande, [USAGE](https://github.com/wedge1020/v32sim/blob/main/docs/USAGE.md)
  chaque option, variable d'environnement et code de sortie, et `man v32sim` contient la
  même chose. Quand un détail ici semble contredire l'outil, faites confiance à l'outil et
  signalez-le.
- **Le BIOS.** Toutes les sessions de cette série tournent sur le **StubBios** fourni
  avec v32sim, si bien que la cartouche démarre à la trame 2. Le chapitre 2
  [explique](02-installing.fr.md#quel-bios) comment v32sim choisit un BIOS et comment lui
  faire choisir celui-ci quand vous avez aussi le StandardBios officiel installé ;
  le chapitre 1 [explique](01-introduction.fr.md#le-bios-et-les-deux-comptes-de-trames)
  ce qui change avec l'autre.
- **Machine adressée par mots.** Vircon32 n'a pas d'octets : chaque adresse et chaque
  taille se compte en **mots** de 32 bits (la RAM fait 4M mots, soit 16 Mo).
- **Écran.** 640 x 360 pixels, origine en haut à gauche, 60 trames par seconde.
  Les couleurs sont au format `0xAABBGGRR`.
- **Sorties réelles.** Chaque session et chaque sortie de commande ont été produites par
  les outils nommés ci-dessus, sous Linux, à partir des fichiers de session de [examples/](examples/README.fr.md).
  Les étapes propres à une plateforme qui n'ont pas pu être exécutées sont signalées comme telles.

## Les outils en un coup d'œil

| Outil | Rôle | Nécessaire ? | Où |
|---|---|---|---|
| **v32sim** | le simulateur et débogueur | oui | [github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim) |
| un compilateur ou un assembleur avec sortie de débogage | compile les cartouches que vous déboguez : v32as `-g`, v32cc `-g`, v32lua `-g`, v32c++ `-g` | oui, l'un d'eux | les [v32tools](https://github.com/wedge1020/v32tools) |
| `packrom` (et `png2vircon`, `wav2vircon`) | empaquette la cartouche (officiel) | oui | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| `StandardBios.v32` | le BIOS officiel, avec le logo | non : v32sim apporte le sien | [Emulator](https://github.com/vircon32/ComputerSoftware/releases) |
| l'émulateur Vircon32 | pour voir et entendre la vraie console | non | [Emulator](https://github.com/vircon32/ComputerSoftware/releases) |
| Python 3 | certains scripts d'aide de v32sim (chapitre 17) | pour ceux-là seulement | votre système |

## Contributions et corrections

Si une session ici ne correspond pas à ce qu'affiche votre v32sim, ou si une explication
ne correspond pas à ce qu'il fait, merci d'ouvrir un ticket ou une pull request sur le dépôt
v32ref. Chaque session des chapitres est un fichier de [examples/](examples/README.fr.md), si bien
qu'elle peut être relancée avec un v32sim plus récent et comparée.

Suite : [Introduction](01-introduction.fr.md) · Niveau supérieur : [présentation générale de v32ref](../README.fr.md)
