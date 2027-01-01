[English](README.md) | [Español](README.es.md) | **Français**

# Créer des jeux Vircon32 avec V32BASIC

Une série de tutoriels et de références pour écrire des jeux pour la console imaginaire (*fantasy console*) [Vircon32](http://www.vircon32.com/) en BASIC, avec **V32BASIC**, un traducteur qui transforme des programmes de style QBasic en C pour **v32cc**, lequel les transforme en langage d'assemblage Vircon32. Elle enseigne tout le parcours : installer les outils, compiler une première cartouche, comprendre la compilation, le dialecte BASIC tel qu'il fonctionne sur cette machine, les graphismes, les entrées et le son, trois jeux complets, les données et la carte mémoire, et la descente jusqu'à la mémoire et l'assembleur.

Cette série fait partie de **v32ref**, une référence plus large de documentation et de tutoriels pour les v32tools, dont **V32BASIC** est un composant.

Nous vous invitons à découvrir les autres documents en consultant le [README principal](../README.fr.md).

> [!TIP]
> **Essayez-la dans votre navigateur**, sans rien installer : [wedge1020.github.io/v32ref/V32BASIC](https://wedge1020.github.io/v32ref/V32BASIC/) affiche cette série à côté d'un éditeur, des outils et de l'émulateur, avec son premier programme prêt à exécuter. [Comment suivre les tutoriels](../v32emu-ide.fr.md).

## À qui elle s'adresse

Vous savez programmer, dans n'importe quel langage, et vous vous souvenez peut-être d'un peu de QBasic ou de GW-BASIC. Vous n'avez pas besoin de connaître Vircon32, le C, le langage d'assemblage ni le fonctionnement des compilateurs. L'objectif est que vous fassiez tourner une cartouche rapidement *et* que vous compreniez les rouages, pour savoir où chercher quand quelque chose ne va pas.

Ce n'est pas un cours de BASIC : elle enseigne le *BASIC sur Vircon32*, c'est-à-dire ce qui est identique à QBasic 1.1 et ce qui diffère. INTEGER fait 32 bits, DOUBLE est un flottant de 32 bits, il n'y a pas de ramasse-miettes, un jeu dessine une image complète à chaque trame et la termine par `VSYNC`, et les graphismes, les manettes, le son et les sauvegardes sont des instructions ajoutées pour la console (`SPRITE`, `PAD`, `PLAYSOUND`, `SAVEDATA` et consorts).

Les trois jeux sont les trois mêmes que ceux que construisent les séries [v32cc](../v32cc/README.fr.md), [v32c++](../v32cxx/README.fr.md) et [v32lua](../v32lua/README.fr.md) : Pong, Snake et Starfall. Les versions BASIC se jouent de la même façon, et le scroller correspond au pixel près à la version C, si bien que vous pouvez lire les chapitres en parallèle.

## Ordre de lecture

Lisez les quatre premiers chapitres dans l'ordre. Ensuite, les chapitres 5 à 9 constituent la boîte à outils et peuvent être lus selon vos besoins, les chapitres 10 à 12 sont des projets complets, et les chapitres 13 et 14 vont plus loin.

| # | Document | Contenu |
|---|---|---|
| 1 | [Introduction](01-introduction.fr.md) | Ce que sont Vircon32 et V32BASIC, pourquoi le BASIC est traduit en C, les rouages d'une compilation, le modèle mental d'une cartouche |
| 2 | [Installation](02-installing.fr.md) | Les outils dont V32BASIC a besoin, le compiler ou le décompresser sous Linux, macOS, Windows et BSD, `PATH`, une liste de vérification, le dépannage |
| 3 | [Hello, world](03-hello-world.fr.md) | Une première cartouche, d'un dossier vide jusqu'à l'exécution, le C qu'écrit V32BASIC, et un second programme qui bouge |
| 4 | [La chaîne de compilation](04-the-build-pipeline.fr.md) | Les métacommandes, `--rom-xml`, les `Make.sh` / `Make.bat` générés, textures et sons, `--no-build-scripts`, votre propre Makefile, les options |
| 5 | [Le BASIC sur Vircon32](05-basic-on-vircon32.fr.md) | Les types, les entiers de 32 bits, `\` et l'arrondi, les chaînes sans ramasse-miettes, les enregistrements, les procédures, et ce qui diffère de QBasic |
| 6 | [Boucle de jeu et temporisation](06-game-loop-and-timing.fr.md) | `VSYNC`, les trames, `FRAMES`, le budget de cycles, une machine à états, mesurer avec `v32sim` |
| 7 | [Graphismes](07-graphics.fr.md) | Les textures, `SPRITEDEF` et les points d'ancrage, `SPRITE` avec mise à l'échelle, miroir, rotation et teinte, les couleurs, `LINE`/`CIRCLE`, le texte avec `DRAWTEXT` |
| 8 | [Entrées](08-input.fr.md) | `PAD`, `PADPRESSED` et `PADHELD`, quatre manettes, la répétition des touches, le clavier |
| 9 | [Son](09-sound.fr.md) | `SOUNDFILE`, `PLAYSOUND`, les canaux, musique et effets, pause et volume, `SOUNDSTATE` |
| 10 | [Tutoriel : Pong](10-tutorial-pong.fr.md) | Un Pong complet pour un ou deux joueurs, avec un adversaire contrôlé par l'ordinateur |
| 11 | [Tutoriel : Snake](11-tutorial-snake.fr.md) | Un Snake complet : un tampon circulaire, la nourriture, un joueur contrôlé par l'ordinateur et les meilleurs scores sur la carte mémoire |
| 12 | [Tutoriel : un scroller](12-tutorial-scroller.fr.md) | Starfall, un jeu de tir à défilement horizontal : une caméra, la parallaxe, des cartes de tuiles tirées de `DATA`, des réserves d'enregistrements, des ennemis qui visent, de la musique et des écrans |
| 13 | [Données, inclusions et sauvegardes](13-data-includes-and-saves.fr.md) | `DATA`, `READ` et `RESTORE`, `'$INCLUDE`, les cartes Tiled avec `TILEMAP`, la carte mémoire en profondeur |
| 14 | [Mémoire et assembleur](14-memory-and-assembly.fr.md) | `VARPTR`, `PEEK`, `POKE`, `SADD`, les ports d'E/S, `ASM`, une `FUNCTION` écrite en assembleur, le débogage |
| | **Référence** | |
| | Utilisation et dialecte de V32BASIC (`docs/USAGE.md` et `man V32BASIC` dans le paquet V32BASIC) | Chaque instruction, fonction, option et différence avec QBasic, sur une seule page |
| | [examples/](examples/) | Le source complet de chaque programme des chapitres, avec les ressources et les scripts qui les génèrent |

## Comment lire les blocs de code

- **Les blocs `basic`** sont en V32BASIC. Un bloc comportant une ligne `'$TITLE` est normalement un *programme complet* qui se compile tel quel, et les chapitres conservent ces programmes dans [examples/](examples/). Un bloc sans cette ligne est un *fragment* : il n'utilise que de vraies instructions, mais il a besoin d'un programme autour de lui.

- **Les blocs `sh`** sont pour Linux et macOS (et le shell MSYS2 sous Windows). Une ligne qui commence par `$ ` est une commande que vous tapez, le texte qui suit étant la sortie ; quand il n'y a pas de `$`, le bloc est un script ou une liste de commandes.

- **Les blocs `bat`** sont les équivalents pour l'invite de commandes de Windows.

- **Les blocs `c` et `xml`** sont des fichiers écrits par les outils. Ce sont de vraies sorties, raccourcies là où c'est signalé par `...`.

- **Les blocs `text`** sont d'autres sorties, des arborescences de fichiers et des diagrammes.

- **Les blocs `mermaid`** sont des diagrammes, dessinés par GitHub quand vous consultez la page.

## Les versions décrites par cette série

V32BASIC 20270101-release, avec v32cc, v32as et v32sim de la même série. Chaque programme de [examples/](examples/) a été compilé et exécuté avec elles, et les images de [images/](images/) sont des captures d'écran de ces exécutions.
