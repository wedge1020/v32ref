[English](README.md) | [Español](README.es.md) | **Français**

# Créer des jeux Vircon32 avec v32lua

Une série de tutoriels et de références pour écrire des jeux pour la console
imaginaire (fantasy console) [Vircon32](http://www.vircon32.com/) en Lua, avec
**v32lua**, un compilateur qui transforme les programmes Lua en langage
d'assemblage Vircon32. Elle enseigne tout le parcours : installer les outils,
construire une première cartouche, comprendre la compilation, le langage tel
qu'il fonctionne sur cette machine, les graphismes, les entrées et le son, trois
jeux complets, et les fonctionnalités avancées.

Cette série fait partie de **v32ref**, une référence plus large de
documentation et de tutoriels pour les v32tools, dont **v32lua** est un
composant.

Vous êtes invité à découvrir les autres documents en consultant (le [README
principal](../README.fr.md)).

> [!TIP]
> **Essayez-la dans votre navigateur**, sans rien installer : [wedge1020.github.io/v32ref/v32lua](https://wedge1020.github.io/v32ref/v32lua/) affiche cette série à côté d'un éditeur, des outils et de l'émulateur, avec son premier programme prêt à exécuter. [Comment suivre les tutoriels](../v32emu-ide.fr.md).

## À qui elle s'adresse

Vous savez programmer, dans n'importe quel langage, et vous connaissez peut-être
un peu Lua. Vous n'avez pas besoin de connaître Vircon32, le langage
d'assemblage ni le fonctionnement des compilateurs. Le but est que vous fassiez
tourner une cartouche rapidement *et* que vous compreniez les pièces en
mouvement, pour savoir où regarder quand quelque chose ne va pas. Ce n'est pas
un cours de Lua : la série enseigne *Lua sur Vircon32*, c'est-à-dire ce qui est
identique au Lua ordinaire et ce qui diffère (les nombres sont des flottants de
32 bits par défaut, le ramasse-miettes est optionnel, l'accès au matériel passe
par des intrinsèques, `pcall` et les coroutines sont absents, etc.).

## Ordre de lecture

Lisez les quatre premiers chapitres dans l'ordre. Ensuite, les chapitres 5 à 9
forment la boîte à outils et peuvent se lire au besoin, les chapitres 10 à 12
sont des projets complets, et les suivants vont plus loin.

| # | Document | Contenu |
|---|---|---|
| 1 | [Introduction](01-introduction.fr.md) | Ce que sont Vircon32 et v32lua, pourquoi un compilateur, le NaN-boxing en termes simples, les pièces en mouvement d'une compilation, les trois couches d'API, le modèle mental d'une cartouche |
| 2 | [Installation](02-installing.fr.md) | Obtenir les outils officiels, compiler ou décompresser v32lua sous Linux, macOS, Windows et BSD, les outils optionnels, `PATH`, une liste de vérification, le dépannage |
| 3 | [Bonjour, le monde](03-hello-world.fr.md) | Une première cartouche, du dossier vide à l'exécution : `main()`, `game_loop()`, une texture ; chaque fichier généré expliqué |
| 4 | [La chaîne de compilation](04-build-pipeline.fr.md) | Chaque indication `--#`, le XML de la cartouche et ses règles de chemins, les `Make.sh` / `Make.bat` / `Makefile` générés, les autres formats de médias (MEDIAtoVIRCON), l'organisation des projets, votre propre Makefile, options contre indications |
| 5 | [Lua sur Vircon32](05-lua-on-vircon32.fr.md) | Le Lua qu'il vous faut, et ce qui diffère sur cette machine |
| 6 | [Boucle de jeu et timing](06-game-loop-and-timing.fr.md) | `main()` contre `init()` / `game_loop()`, les trames, `WAIT`, les budgets de cycles et de pixels, `system.*` |
| 7 | [Graphisme](07-graphics.fr.md) | Textures, régions, points d'ancrage (hotspots), `spr()`, modes de dessin, couleurs, mélange, texte, rectangles |
| 8 | [Entrées](08-input.fr.md) | Les manettes avec `btn()` / `btnp()` et `ioports.inp`, plusieurs joueurs, le clavier et la souris via v32io |
| 9 | [Son](09-sound.fr.md) | `--#sound`, préparer des fichiers WAV, musique et effets, canaux, boucles, le SPU brut |
| 10 | [Tutoriel : Pong](10-tutorial-pong.fr.md) | Un Pong complet à deux joueurs |
| 11 | [Tutoriel : Snake](11-tutorial-snake.fr.md) | Un Snake complet |
| 12 | [Tutoriel : un jeu à défilement](12-tutorial-scroller.fr.md) | Starfall, un jeu de tir à défilement horizontal (side-scroller) : caméra, parallaxe, cartes de tuiles, réserves, ennemis qui visent, musique, écrans et arènes |
| 13 | [Mémoire, arènes et ramasse-miettes](13-memory-and-arenas.fr.md) | Le modèle du tas, l'allocateur linéaire, `--gc arena`, les motifs mark et release, `--gc-check`, `--gc marksweep` et ce que coûte un passage du ramasse-miettes |
| 14 | [Cartes de tuiles et sauvegardes](14-tilemaps-and-saves.fr.md) | `--#tilemap` (`.csv`, `.tmx` de Tiled ou `.vmap`) et `tilemap.*`, la carte mémoire et `memcard.*` |
| 15 | [Bibliothèques et structure de projet](15-libraries-and-structure.fr.md) | `--#include`, la bibliothèque `lib/*.lua`, les projets multi-fichiers, les motifs à base de métatables et d'objets |
| 16 | [Fonctionnalités avancées](16-advanced-features.fr.md) | Assembleur en ligne, débogage avec `-g` et `v32sim`, `v32opt`, le mode entier (`--int`), les compilations BIOS, `--skip-fn` et `--hook-fn`, l'interopérabilité C, la performance, le NaN-boxing, les limites |
| | **Référence** | |
| A | [API native](api/native-api.fr.md) | L'API native de Vircon32, fonction par fonction |
| B | [API PICO-8](api/pico8-api.fr.md) | La couche de compatibilité PICO-8 et un guide de portage |
| C | [API TIC-80](api/tic80-api.fr.md) | La couche de compatibilité TIC-80 et un guide de portage |
| | [examples/](examples/) | Le source complet, qui compile, de chaque programme des chapitres, avec les ressources et les scripts qui les génèrent |

## Comment lire les blocs de code

- **Les blocs `lua`** contiennent du Lua. Un bloc qui définit `main()` ou
  `game_loop()` est normalement un *programme complet* qui compile tel quel, et
  les chapitres gardent ces programmes dans [examples/](examples/). Un bloc sans
  l'une de ces fonctions est un *fragment* : il n'utilise que l'API réelle, mais
  il a besoin d'un programme autour de lui.

- **Les blocs `sh`** sont pour Linux et macOS (et le shell MSYS2 sous Windows).
  Une ligne qui commence par `$  ` est une commande que vous tapez, et le texte
  qui suit est sa sortie ; quand il n'y a pas de `$`, le bloc est un script ou
  une liste de commandes.

- **Les blocs `bat`** sont les équivalents pour l'invite de commandes Windows.

- **Les blocs `xml`** sont des fichiers que le compilateur écrit. Ce sont de
  vraies sorties du compilateur, raccourcies là où c'est marqué par `...`.

- **Les blocs `text`** sont d'autres sorties, des arborescences de fichiers et
  des schémas.

- **Les blocs `mermaid`** sont des diagrammes, dessinés par GitHub quand vous
  consultez la page.

Les remarques apparaissent dans des encadrés : *Remarque* pour quelque chose
qu'il vaut la peine de savoir, *Astuce* pour une meilleure façon de faire,
*Important* pour quelque chose qui peut poser problème, *Attention* pour
quelque chose qui peut faire perdre du travail.

Chaque chapitre se termine par une ligne de liens : chapitre précédent, cet
index, chapitre suivant.

## Conventions

- **Version.** La série décrit **v32lua `20270101-release`**.
  Là où le comportement risque de changer, elle précise « au moment de la
  rédaction ». Lancez `v32lua --version` pour voir ce que vous avez ; les
  différences entre les versions du projet se trouvent dans son
  [CHANGELOG](https://github.com/wedge1020/v32lua/blob/main/CHANGELOG.md)

- **Source de vérité.** Ces chapitres enseignent ; les documents du projet
  lui-même font référence. Quand un détail ici semble contredire
  [API](https://github.com/wedge1020/v32lua/blob/main/doc/API.md)
  ou [USAGE](https://github.com/wedge1020/v32lua/blob/main/doc/USAGE.md),
  vérifiez le comportement du compilateur et signalez-le.

- **Machine adressée par mots.** Vircon32 n'a pas d'octets : chaque adresse
  mémoire et chaque taille se comptent en **mots** de 32 bits (la RAM fait 4M
  mots, soit 16 Mo). Quand un chapitre donne une adresse ou une taille sans
  unité, il s'agit de mots.

- **Écran.** 640 x 360 pixels, origine en haut à gauche, x vers la droite, y
  vers le bas, 60 trames par seconde.

- **Sorties réelles.** Les sorties du compilateur montrées dans le texte sont
  copiées d'exécutions réelles ; ce qu'un programme fait à l'écran est décrit
  d'après la documentation de la console et du compilateur.

- **Style.** Les programmes suivent le style Lua ordinaire : `local` pour les
  variables et une indentation de quatre espaces.

## Les outils en un coup d'œil

Une cartouche est fabriquée par une chaîne de programmes. v32lua en est un
maillon ; les autres sont soit les outils officiels de Vircon32, soit des
outils communautaires qui s'articulent autour.

| Outil | Rôle | Nécessaire ? | Où |
|---|---|---|---|
| **v32lua** | De Lua vers l'assembleur Vircon32, plus le XML de la cartouche et les scripts de compilation | oui | [github.com/wedge1020/v32lua](https://github.com/wedge1020/v32lua) |
| `assemble` | de l'assembleur vers `.vbin` (officiel) | oui | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| **v32as** | assembleur, remplaçant direct d'`assemble` avec macros et sortie de débogage | optionnel | [github.com/wedge1020/v32as](https://github.com/wedge1020/v32as) |
| `png2vircon` | de PNG vers une texture `.vtex` (officiel) | pour les textures | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| `wav2vircon` | de WAV vers un son `.vsnd` (officiel) | pour les sons | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| MEDIAtoVIRCON | d'autres formats d'image et de son vers `.vtex` / `.vsnd` (communautaire) | seulement pour les formats autres que PNG et WAV | [github.com/wedge1020/MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON) |
| `packrom` | du XML, `.vbin`, `.vtex`, `.vsnd` vers la cartouche `.v32` (officiel) | oui | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| Émulateur Vircon32 | exécute les cartouches `.v32` (officiel) | pour jouer | [Releases](https://github.com/vircon32/ComputerSoftware/releases) |
| **v32opt** | optimise l'assembleur : un jumeau plus rapide de votre cartouche | optionnel | [github.com/wedge1020/v32opt](https://github.com/wedge1020/v32opt) |
| **v32sim** | simulateur et débogueur en mode texte ; exécute les cartouches sans affichage, prend des captures d'écran | optionnel | [github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim) |
| **v32cc** | compilateur C, remplaçant direct de `compile`, l'équivalent C de v32lua | pas pour Lua | [github.com/wedge1020/v32cc](https://github.com/wedge1020/v32cc) |
| **v32cxx** | transpileur C++ vers C pour le compilateur C officiel | pas pour Lua | [github.com/wedge1020/v32cxx](https://github.com/wedge1020/v32cxx) |

Les pages du projet Vircon32 lui-même se trouvent sur
[vircon32.com](http://www.vircon32.com/). La référence matérielle et
d'assembleur sur laquelle s'appuie cette série est la
[référence de l'assembleur](../asmref.fr.md), avec sa propre
[vue d'ensemble de la chaîne d'outils](../asmref.fr.md#chaîne-doutils).

> [!NOTE]
> Cette série couvre v32lua. Des séries compagnons pour les autres outils
> (v32opt, v32sim, v32as, v32cc et v32cxx) sont prévues et trouveront leur
> place à côté d'elle dans ce dépôt.

## Contributions et corrections

Si vous trouvez ici un programme qui ne compile pas, ou une explication qui ne
correspond pas à ce que font les outils, ouvrez une *issue* ou une *pull
request* sur le dépôt v32ref. Chaque programme complet des chapitres se trouve
dans [examples/](examples/) ; les garder compilables avec le v32lua actuel est
la meilleure vérification du texte.

Suivant : [Introduction](01-introduction.fr.md) · Haut : [vue d'ensemble de v32ref](../README.fr.md)
