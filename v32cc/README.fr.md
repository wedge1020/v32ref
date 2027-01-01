[English](README.md) | [Español](README.es.md) | **Français**

# Créer des jeux Vircon32 avec v32cc

Une série de tutoriels et de références pour écrire des jeux pour la console imaginaire (fantasy console) [Vircon32](http://www.vircon32.com/) en **C**, avec **v32cc**, un compilateur C écrit pour la console qui remplace l'outil `compile` d'origine. Il lit le dialecte C de Vircon32 que lit le compilateur d'origine, sans modification et avec les en-têtes d'origine, et une grande partie du C standard au-delà : `static`, `unsigned`, `?:`, les tables de saut de `switch`, les structures passées et renvoyées par valeur, les initialiseurs désignés, les littéraux composés, les fonctions variadiques, `_Static_assert`, `_Generic`, et plus encore. Autour du langage, il ajoute ce dont un projet de jeu a besoin : des **indications de cartouche** dans le source (`#title`, `#texture`, `#sound`) à partir desquelles il écrit pour vous le **XML de définition de la ROM** et les **scripts de compilation**, la **compilation séparée** avec fichiers objets, archives et fichiers de dépendances, une **bibliothèque C** optionnelle (`printf`, `malloc`, fichiers sur la carte mémoire), des **informations de débogage** pour v32sim, et des **indications pour l'optimiseur v32opt**.

La série enseigne tout le parcours : obtenir et installer les outils, compiler une première cartouche à la main puis automatiquement, la chaîne de compilation, le C tel que v32cc le propose sur une machine à mots de 32 bits, la boucle de jeu, les graphismes, les entrées et le son, trois jeux complets, les données et la carte mémoire, les projets à plusieurs fichiers, la bibliothèque C, l'utilisation de v32cc comme remplaçant direct de `compile`, le débogage et l'optimisation.

Cette série fait partie de **v32ref**, une collection plus large de documentation et de tutoriels pour les v32tools : voir la [présentation générale](../README.fr.md). Le matériel et le jeu d'instructions sont documentés une seule fois, dans la [référence du langage d'assemblage](../asmref.fr.md), et les chapitres y renvoient.

> [!TIP]
> **Essayez-la dans votre navigateur**, sans rien installer : [wedge1020.github.io/v32ref/v32cc](https://wedge1020.github.io/v32ref/v32cc/) affiche cette série à côté d'un éditeur, des outils et de l'émulateur, avec son premier programme prêt à exécuter. [Comment suivre les tutoriels](../v32emu-ide.fr.md).

## À qui elle s'adresse

Vous savez programmer, et vous savez lire et écrire du C simple : variables, fonctions, `if` et boucles, tableaux, structures et pointeurs. Vous n'avez pas besoin de connaître Vircon32, son CPU, ni ses puces graphique et sonore. L'objectif est que vous fassiez tourner une cartouche rapidement *et* que vous compreniez les rouages : ce que fait la console à chaque trame, ce que fait chaque outil de la compilation et pourquoi, ce que devient votre C, et ce que votre programme doit faire lui-même parce que rien d'autre ne le fera. Quand quelque chose ne va pas, vous devriez savoir où regarder.

Ce n'est pas un cours de C. Elle enseigne *le C avec v32cc sur Vircon32* : le C dont un jeu a besoin, expliqué là où la machine le rend différent (chaque type fait un mot de 32 bits, `NULL` vaut -1, il n'y a pas de `malloc` sauf si vous demandez la bibliothèque), les en-têtes propres à la console, et les outils autour du compilateur. Si vous compilez déjà des jeux avec le `compile` d'origine, la série montre ce qui change quand v32cc prend sa place, et ce que vous y gagnez.

Les trois jeux (Pong, Snake et un jeu à défilement horizontal) sont conçus de la façon qui convient le mieux au C simple : des structures et des tableaux de structures, des fonctions qui travaillent dessus, des tables, et une machine à états dans la boucle principale. Ce ne sont pas des portages des versions en assembleur, en Lua ou en C++ ; les séries sœurs construisent les leurs : [v32as](../v32as/README.fr.md) (assembleur), [v32lua](../v32lua/README.fr.md) (Lua) et [v32cxx](../v32cxx/README.fr.md) (C++). La sortie de v32cc est le genre d'assembleur que la série v32as vous apprend à écrire à la main, et le C que génère v32cxx peut lui aussi être compilé par v32cc.

## Ordre de lecture

Lisez les quatre premiers chapitres dans l'ordre. Ensuite, les chapitres 5 et 6 traitent du langage et de la trame, les chapitres 7 à 9 forment la boîte à outils du jeu, les chapitres 10 à 12 sont des projets complets, et les autres vont plus loin.

| # | Document | Ce qu'il couvre |
|---|---|---|
| 1 | [Introduction](01-introduction.fr.md) | Vircon32 en bref, ce qu'est v32cc et son rapport avec le `compile` d'origine, la chaîne d'outils du `.c` au `.v32`, ce qu'il ajoute, les rouages |
| 2 | [Installation](02-installing.fr.md) | Les outils et l'émulateur officiels, v32cc depuis un zip de version ou depuis les sources (make, CMake, MSYS2), où il trouve ses en-têtes et ses bibliothèques, le choix de l'assembleur, les outils optionnels, une liste de vérification, le dépannage |
| 3 | [Hello, world](03-hello-world.fr.md) | Une première cartouche compilée à la main (compiler, assembler, écrire le XML, empaqueter), puis avec le XML et le script de compilation générés ; lire l'assembleur généré ; du texte qui bouge |
| 4 | [La chaîne de compilation](04-the-build-pipeline.fr.md) | Les indications de cartouche, la définition de ROM générée, `Make.sh` / `Make.bat` pas à pas, la jumelle optimisée, v32as ou l'`assemble` d'origine (`--standard`), les règles de chemins, l'organisation des projets, les autres formats de médias (MEDIAtoVIRCON), un Makefile généré ou écrit à la main |
| 5 | [Le C sur Vircon32](05-c-on-vircon32.fr.md) | La machine à mots : types et `sizeof`, `char` et chaînes, `NULL`, entiers, flottants et conversions, structures et tableaux, `const` et la ROM, ce que v32cc accepte au-delà du dialecte d'origine, les avertissements, les en-têtes d'origine |
| 6 | [Boucle de jeu et timing](06-game-loop-and-timing.fr.md) | Le modèle de trame, `end_frame`, le budget de cycles, compteurs de trames et minuteries, nombres aléatoires, une machine à états pour l'écran titre, la partie et le game over |
| 7 | [Graphismes](07-graphics.fr.md) | Textures, régions et points d'ancrage, tables de régions, dessin avec zoom et rotation, teinte et mélange, le texte et la police du BIOS, le budget de pixels |
| 8 | [Entrées](08-input.fr.md) | Le modèle de la manette, ce que renvoie une lecture, appuyé et maintenu, les fronts, deux joueurs |
| 9 | [Son](09-sound.fr.md) | Le modèle du SPU, sons et canaux, effets, musique et boucles, volume |
| 10 | [Tutoriel : Pong](10-tutorial-pong.fr.md) | Un Pong complet en C |
| 11 | [Tutoriel : Snake](11-tutorial-snake.fr.md) | Un Snake complet en C, avec un meilleur score sur la carte mémoire |
| 12 | [Tutoriel : un scroller](12-tutorial-scroller.fr.md) | Un jeu de tir à défilement horizontal : tables d'entités, une carte de tuiles, parallaxe, collisions et son |
| 13 | [Données, cartes de tuiles et carte mémoire](13-data-tilemaps-and-saves.fr.md) | Données constantes en ROM, `embedded` et `#embed`, cartes de tuiles, la carte mémoire avec `memcard.h` et avec les fichiers de `<v32card.h>` |
| 14 | [Projets à plusieurs fichiers et bibliothèques](14-multi-file-projects.fr.md) | Plusieurs sources, compilation séparée vers `.v32o`, archives (`.v32a`), fichiers de dépendances, l'édition de liens et la suppression du code mort, un Makefile de projet, une petite bibliothèque de jeu |
| 15 | [La bibliothèque C](15-the-c-library.fr.md) | `--hosted` : `printf` sur le terminal texte, `malloc`, chaînes et mathématiques, `<v32term.h>`, curses, fichiers sur la carte mémoire, `<v32arena.h>`, ce que cela coûte |
| 16 | [Remplacer le compilateur d'origine](16-replacing-the-stock-compiler.fr.md) | Le mode de remplacement direct (`compile` et `--stock-mode`), là où le dialecte d'origine et le C diffèrent, porter un projet d'origine, le faire évoluer au-delà du dialecte d'origine |
| 17 | [Débogage](17-debugging.fr.md) | Lire les diagnostics, les sortes d'avertissements, `-g` et les fichiers de débogage, v32sim au niveau du C, exécutions sans affichage, bogues courants |
| 18 | [Optimisation et fonctionnalités avancées](18-advanced-features.fr.md) | v32opt et les indications (`-O1`, `inline`, attributs, `#pragma unroll`), `asm` en ligne, compilations de BIOS, `--yield-points`, le compilateur vu comme une chaîne, les performances |
| | [examples/](examples/) | Le source complet et compilable de chaque programme des chapitres, avec les ressources et les scripts qui les génèrent |

```mermaid
flowchart LR
    c1[1 Introduction] --> c2[2 Installation] --> c3[3 Hello, world] --> c4[4 Chaîne de compilation]
    c4 --> base
    subgraph base [le langage et la trame]
        c5[5 Le C sur Vircon32] --> c6[6 Boucle de jeu]
    end
    base --> toolbox
    subgraph toolbox [la boîte à outils du jeu : à lire selon les besoins]
        c7[7 Graphismes]
        c8[8 Entrées]
        c9[9 Son]
    end
    toolbox --> games
    subgraph games [projets complets]
        c10[10 Pong] --> c11[11 Snake] --> c12[12 Scroller]
    end
    games --> deeper
    subgraph deeper [pour aller plus loin]
        c13[13 Données et sauvegardes]
        c14[14 Projets à plusieurs fichiers]
        c15[15 La bibliothèque C]
        c16[16 Remplacer compile]
        c17[17 Débogage]
        c18[18 Avancé]
    end
```

## Comment lire les blocs de code

- **Les blocs `c`** sont du C tel que l'accepte v32cc. Un bloc qui contient `main` est normalement un *programme complet* qui se compile tel quel, et les chapitres rangent ces programmes dans [examples/](examples/). Un bloc sans `main` est un *fragment* : il lui faut un programme autour.
- **Les blocs `asm`** sont de l'assembleur Vircon32, généralement ce qu'a écrit `v32cc` ; la [référence de l'assembleur](../asmref.fr.md) explique chaque instruction.
- **Les blocs `sh`** sont pour Linux et macOS (et le shell MSYS2 sous Windows). Une ligne qui commence par `$ ` est une commande que vous tapez, suivie du texte qu'elle affiche ; quand il n'y a pas de `$`, le bloc est un script ou une liste de commandes.
- **Les blocs `bat`** sont les équivalents pour l'invite de commandes de Windows.
- **Les blocs `xml`** sont des fichiers qu'écrivent les outils, copiés d'une sortie réelle.
- **Les blocs `text`** sont d'autres sorties : listings, arborescences de fichiers, sessions de débogage.
- **Les blocs `make`** sont des Makefiles ; **les blocs `mermaid`** sont des diagrammes, que GitHub dessine quand vous affichez la page.

Les remarques apparaissent dans des encadrés : *Remarque* pour quelque chose qu'il vaut la peine de savoir, *Astuce* pour une meilleure façon de faire, *Important* pour quelque chose qui peut causer des problèmes, *Attention* pour quelque chose qui peut faire perdre du travail.

Chaque chapitre se termine par une ligne de liens : chapitre précédent, cet index, chapitre suivant.

## Conventions

- **Versions.** La série décrit **v32cc `20270101-release`** et les outils de développement officiels **v26.11.05**, avec v32as `20270101-release`, v32opt `20270101-release` et v32sim `20270101-release`. Lancez `v32cc --version` pour voir ce que vous avez. Ce qui a changé d'une version à l'autre se trouve dans le fichier [CHANGES](https://github.com/wedge1020/v32cc/blob/main/CHANGES.md) du projet.
- **Source de vérité.** Ces chapitres enseignent ; les documents du projet lui-même font référence : le [README](https://github.com/wedge1020/v32cc/blob/main/README.md) de v32cc, le guide d'utilisation [USAGE](https://github.com/wedge1020/v32cc/blob/main/docs/USAGE.md), la [page de manuel](https://github.com/wedge1020/v32cc/blob/main/man/man1/v32cc.1) avec toutes les options, et [CONFORMANCE](https://github.com/wedge1020/v32cc/blob/main/docs/CONFORMANCE.md), qui liste ce que couvrent le langage et la bibliothèque et où ils s'écartent des normes C et des outils d'origine. Quand un détail ici semble contredire l'outil, faites confiance à l'outil et signalez-le.
- **Machine adressée par mots.** Vircon32 n'a pas d'octets : chaque adresse et chaque taille se comptent en **mots** de 32 bits, et `char`, `short`, `int`, `long long`, `float`, `double` et les pointeurs font chacun un mot (`sizeof` le confirme : [chapitre 5](05-c-on-vircon32.fr.md)).
- **Écran.** 640 x 360 pixels, origine en haut à gauche, x vers la droite, y vers le bas, 60 trames par seconde. Les couleurs s'écrivent `0xAABBGGRR`.
- **Style C.** Indentation de 4 espaces, accolades sur leur propre ligne comme dans les en-têtes et les exemples d'origine (`int main( void )` puis `{`), espaces à l'intérieur des parenthèses d'appel (`print_at( 10, 20, "text" )`). Fonctions et variables en `snake_case`, types en `PascalCase` ou `snake_case_t` selon le chapitre, constantes et macros en `UPPER_CASE`. Chaque fonction et chaque structure a un court commentaire qui dit à quoi elle sert.
- **Organisation de la compilation.** Les fichiers intermédiaires vont dans `obj/`, les cartouches dans `bin/`, donc nettoyer revient à `rm -rf bin obj` ; `Make.sh` et `Make.bat` sont générés et ne sont pas versionnés. Chaque programme se compile avec `v32cc NAME.c -o obj/NAME.asm --rom-xml obj/NAME.xml && ./Make.sh`.
- **Compilés et exécutés.** Chaque programme d'exemple a été compilé avec v32cc, assemblé avec v32as, empaqueté avec le `packrom` officiel, et exécuté sans affichage sur la logique de console d'origine (l'exécuteur de v32sim) avec des entrées de manette scriptées ; les captures d'écran proviennent de ces exécutions.

## Les outils en un coup d'œil

| Outil | Rôle | Nécessaire ? | Où |
|---|---|---|---|
| **v32cc** | le compilateur C : du C vers l'assembleur Vircon32, plus le XML de la cartouche et les scripts de compilation | oui | [github.com/wedge1020/v32cc](https://github.com/wedge1020/v32cc) |
| **v32as** | l'assembleur de la communauté (la cible par défaut de v32cc) | oui (ou `assemble`) | [github.com/wedge1020/v32as](https://github.com/wedge1020/v32as) |
| `assemble` | l'assembleur officiel (avec `v32cc --standard`) | à la place de v32as | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| `png2vircon`, `wav2vircon` | PNG vers `.vtex`, WAV vers `.vsnd` (officiels) | pour les textures et les sons | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| MEDIAtoVIRCON | autres formats d'image et de son vers `.vtex` / `.vsnd` (communauté) | seulement pour les formats autres que PNG et WAV | [github.com/wedge1020/MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON) |
| `packrom` | XML, `.vbin`, `.vtex`, `.vsnd` vers la cartouche `.v32` (officiel) | oui | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| Émulateur Vircon32 | exécute les cartouches `.v32` (officiel) | pour jouer | [Releases](https://github.com/vircon32/ComputerSoftware/releases) |
| **v32sim** | simulateur et débogueur en mode texte : points d'arrêt par ligne de C, exécutions sans affichage, captures d'écran | recommandé | [github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim) |
| **v32opt** | optimiseur : `Make.sh` compile une jumelle optimisée de votre cartouche quand il est installé | optionnel | [github.com/wedge1020/v32opt](https://github.com/wedge1020/v32opt) |
| `compile` | le compilateur C officiel, que v32cc remplace | non | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |

## Contribuer et signaler des corrections

Si vous trouvez ici un programme qui ne se compile pas, ou une explication qui ne correspond pas à ce que font les outils, ouvrez un ticket ou une pull request sur le dépôt [v32ref](https://github.com/wedge1020/v32ref). S'il s'agit d'un bogue du compilateur, une reproduction minimale est ce qu'il y a de plus utile à envoyer dans les [tickets de v32cc](https://github.com/wedge1020/v32cc/issues). Chaque programme complet des chapitres se trouve dans [examples/](examples/) ; veiller à ce qu'ils se compilent toujours avec le v32cc actuel est la meilleure vérification du texte.

Suivant : [Introduction](01-introduction.fr.md) · Niveau supérieur : [présentation générale de v32ref](../README.fr.md)
