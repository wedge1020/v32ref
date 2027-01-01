[English](README.md) | [Español](README.es.md) | **Français**

# Créer des jeux Vircon32 en C# avec v32csharp

Une série de tutoriels et de références pour écrire des jeux pour la console imaginaire (*fantasy console*) [Vircon32](http://www.vircon32.com/) en C#, avec **v32csharp**, un traducteur qui transforme un programme C# en C pour **v32cc**, lequel le transforme en langage d'assemblage Vircon32. Elle enseigne tout le parcours : installer les outils, compiler une première cartouche, comprendre la compilation, le C# tel qu'il fonctionne sur cette machine, les classes, les collections et la mémoire, la boucle de jeu, les graphismes, les entrées et le son, trois jeux complets, les sauvegardes et les erreurs, et le débogage et la vitesse.

Cette série fait partie de **v32ref**, une référence plus large de documentation et de tutoriels pour les v32tools, dont **v32csharp** est un composant.

Nous vous invitons à découvrir les autres documents en consultant le [README principal](../README.fr.md).

> [!TIP]
> **Essayez-la dans votre navigateur**, sans rien installer : [wedge1020.github.io/v32ref/v32csharp](https://wedge1020.github.io/v32ref/v32csharp/) affiche cette série à côté d'un éditeur, des outils et de l'émulateur, avec son premier programme prêt à exécuter. [Comment suivre les tutoriels](../v32emu-ide.fr.md).

## À qui elle s'adresse

Vous savez programmer, et vous connaissez peut-être un peu de C# grâce à Unity, à MonoGame ou à vos études. Vous n'avez pas besoin de connaître Vircon32, le C, le langage d'assemblage ni le fonctionnement des compilateurs. L'objectif est que vous fassiez tourner une cartouche rapidement *et* que vous compreniez les rouages, pour savoir où chercher quand quelque chose ne va pas.

Ce n'est pas un cours de C# : elle enseigne le *C# sur Vircon32*, c'est-à-dire ce qui est identique à .NET et ce qui diffère. `double` est un flottant de 32 bits, il n'y a pas de ramasse-miettes sauf si vous en demandez un, les exceptions sont désactivées sauf si vous les demandez, un jeu dessine une image complète à chaque trame et la termine par `Time.EndFrame()`, et les graphismes, les manettes, le son et les sauvegardes viennent de l'espace de noms `Vircon32` (`Video`, `Gamepad`, `Audio`, `MemoryCard` et consorts).

Les trois jeux sont les trois mêmes que ceux que construisent les séries [v32cc](../v32cc/README.fr.md), [v32c++](../v32cxx/README.fr.md), [v32lua](../v32lua/README.fr.md) et [V32BASIC](../V32BASIC/README.fr.md) : Pong, Snake et Starfall. Vous pouvez lire les chapitres en parallèle avec ceux de ces séries.

## Ordre de lecture

Lisez les quatre premiers chapitres dans l'ordre. Ensuite, les chapitres 5 à 11 constituent la boîte à outils et peuvent être lus selon vos besoins, les chapitres 12 à 14 sont des projets complets, et les chapitres 15 et 16 vont plus loin.

| # | Document | Contenu |
|---|---|---|
| 1 | [Introduction](01-introduction.fr.md) | Ce que sont Vircon32 et v32csharp, pourquoi le C# est traduit en C, ce qui diffère de .NET, les rouages d'une compilation, le modèle mental d'une cartouche |
| 2 | [Installation](02-installing.fr.md) | Les outils dont v32csharp a besoin, le compiler ou le décompresser, `PATH`, une liste de vérification, le dépannage |
| 3 | [Hello, world](03-hello-world.fr.md) | Une première cartouche, d'un dossier vide jusqu'à l'exécution, le C qu'écrit v32csharp, et un second programme qui bouge |
| 4 | [La chaîne de compilation](04-the-build-pipeline.fr.md) | Les lignes de cartouche, `--rom-xml`, les `Make.sh` / `Make.bat` générés, plusieurs fichiers source, votre propre Makefile, l'optimiseur, les options |
| 5 | [Le C# sur Vircon32](05-csharp-on-vircon32.fr.md) | Les types, les chaînes, les énumérations, les structures, les propriétés, les expressions switch et les motifs, les méthodes, les tableaux, le préprocesseur, ce qui est laissé de côté |
| 6 | [Classes et collections](06-classes-and-collections.fr.md) | Les classes, les interfaces, les génériques, les délégués et les événements, les itérateurs, `List`, `Dictionary`, `Queue`, `Stack`, `StringBuilder`, les réserves d'objets |
| 7 | [Mémoire](07-memory.fr.md) | `--alloc=malloc`, `arena` et `gc`, `v32.Delete`, ce qui alloue, quel mode pour quel jeu |
| 8 | [Boucle de jeu et scènes](08-game-loop-and-scenes.fr.md) | `Time.EndFrame`, le budget de cycles, une machine à états, des scènes derrière une interface, des scripts avec `yield` |
| 9 | [Graphismes](09-graphics.fr.md) | Les textures, les régions et les points d'ancrage, le zoom et la rotation, les couleurs et le mélange, le texte, les cartes de tuiles, une caméra |
| 10 | [Entrées](10-input.fr.md) | Quatre manettes, enfoncé, maintenu et relâché, la répétition des touches, le clavier |
| 11 | [Son](11-sound.fr.md) | `#sound`, les canaux, le volume et la vitesse, la musique en boucle, `#tone` et `Synth` |
| 12 | [Tutoriel : Pong](12-tutorial-pong.fr.md) | Un Pong complet |
| 13 | [Tutoriel : Snake](13-tutorial-snake.fr.md) | Un Snake complet |
| 14 | [Tutoriel : un scroller](14-tutorial-scroller.fr.md) | Starfall, un jeu de tir à défilement horizontal |
| 15 | [Sauvegardes et erreurs](15-saves-and-errors.fr.md) | La carte mémoire, `throw`, les vérifications à l'exécution, `--exceptions`, `using` et `IDisposable` |
| 16 | [Débogage et performances](16-debugging-and-performance.fr.md) | Le débogueur de v32sim sur les lignes `.cs`, lire le C, profiler, l'optimiseur, `[Native]`, `v32.Peek` et `v32.Poke` |
| | **Référence** | |
| | Langage et utilisation de v32csharp (`docs/SUBSET.md`, `docs/USAGE.md` et `man v32csharp` dans le paquet v32csharp) | Quel C# fonctionne, ce qui diffère, ce qui est laissé de côté, et toutes les options |
| | [examples/](examples/) | Le code source complet de tous les programmes des chapitres, avec leurs ressources |

## Comment lire les blocs de code

- **Les blocs `csharp`** sont du C#. Un bloc avec une ligne `#title` est normalement un *programme complet* qui se compile tel quel, et les chapitres conservent ces programmes dans [examples/](examples/). Un bloc sans cette ligne est un *fragment* : il n'utilise que de vrais appels de la bibliothèque, mais il lui faut un programme autour.

- **Les blocs `sh`** sont pour Linux et macOS (et le shell MSYS2 sous Windows). Une ligne qui commence par `$ ` est une commande que vous tapez, suivie de sa sortie ; en l'absence de `$`, le bloc est un script ou une liste de commandes.

- **Les blocs `bat`** sont les équivalents pour l'Invite de commandes de Windows.

- **Les blocs `c` et `xml`** sont des fichiers qu'écrivent les outils. Ce sont de vraies sorties, raccourcies là où figure `...`.

- **Les blocs `text`** sont d'autres sorties, des arborescences de fichiers et des diagrammes.

- **Les blocs `mermaid`** sont des diagrammes, que GitHub dessine quand vous affichez la page.

## Les versions que décrit cette série

v32csharp 20270101-release, avec v32cc, v32as et v32sim de la même série. Les programmes de [examples/](examples/) ont été compilés et exécutés avec eux, et les images de [images/](images/) sont des captures d'écran de ces exécutions.
