[English](README.md) | [Español](README.es.md) | **Français**

# Créer des jeux Vircon32 avec v32cxx

Une série de tutoriels et de références pour écrire des jeux pour la console imaginaire (fantasy console) [Vircon32](http://www.vircon32.com/) en **C++** (et en C), avec **v32cxx**, un transpileur qui transforme un sous-ensemble pratique du C++ en ce C que la chaîne d'outils de Vircon32 sait déjà compiler. La série porte sur la **programmation orientée objet** que v32cxx rend possible : classes, constructeurs, destructeurs et RAII, références, surcharge d'opérateurs, héritage et `virtual`, espaces de noms, chaînes et conteneurs, `new` et `delete` et les allocateurs. Elle explique ce que coûte chaque fonctionnalité sur une machine à mots de 32 bits, montre le C qu'elle devient, et dit quand un jeu devrait l'utiliser. Elle montre aussi que **le C standard pur fonctionne également** : v32cxx accepte le C, et le code C++ peut le mélanger librement.

Elle enseigne tout le parcours : obtenir et installer les outils, compiler une première cartouche à la main puis automatiquement, le langage tel que v32cxx le fournit, les classes et l'héritage pour les jeux, la mémoire, la boucle de jeu et les scènes, les graphismes, les entrées et le son, trois jeux complets, les conteneurs et les génériques, le débogage, et les fonctionnalités avancées.

Cette série fait partie de **v32ref**, une collection plus large de documentation et de tutoriels pour les v32tools : voir la [vue d'ensemble](../README.fr.md). Le matériel et le jeu d'instructions sont documentés une seule fois, dans la [référence du langage d'assemblage](../asmref.fr.md), et les chapitres y renvoient.

> [!TIP]
> **Essayez-la dans votre navigateur**, sans rien installer : [wedge1020.github.io/v32ref/v32cxx](https://wedge1020.github.io/v32ref/v32cxx/) affiche cette série à côté d'un éditeur, des outils et de l'émulateur, avec son premier programme prêt à exécuter. [Comment suivre les tutoriels](../v32emu-ide.fr.md).

## À qui elle s'adresse

Vous savez programmer, et vous avez déjà croisé les classes du C++. Vous n'avez pas besoin de connaître Vircon32, son CPU, ni ses puces graphique et sonore. Le but est que vous fassiez tourner une cartouche rapidement *et* que vous compreniez les pièces en mouvement : ce que fait la console à chaque trame, ce que fait chaque outil de la compilation, ce que devient une classe en C, et ce que votre programme doit faire lui-même parce que rien d'autre ne le fera. Quand quelque chose ne va pas, vous devriez savoir où regarder.

Ce n'est pas un cours de C++ en général. La série enseigne *le C++ avec v32cxx sur Vircon32* : le sous-ensemble que l'outil prend en charge (pas de templates, d'exceptions, de RTTI ni d'héritage multiple, et quelques lacunes plus petites, toutes listées honnêtement), les idiomes dont un jeu a besoin, la machine sur laquelle ils tournent, et les outils qui les entourent. Vircon32 est une cible accueillante pour cela : un CPU 32 bits sans octets (tout est un mot de 32 bits), une arithmétique entière *et* flottante en matériel, et un GPU et une puce sonore que l'on pilote à travers une petite bibliothèque C.

Les trois jeux (Pong, Snake et un jeu à défilement horizontal) sont conçus de la façon qui convient le mieux au C++ : hiérarchies de classes, types valeur, RAII et scènes. Ce ne sont pas des portages des versions en assembleur ou en Lua ; les séries sœurs construisent les leurs : [v32as](../v32as/README.fr.md) (assembleur), [v32lua](../v32lua/README.fr.md) (Lua) et [v32csharp](../v32csharp/README.fr.md) (C#). La sortie du compilateur C++ est du C, que le compilateur C de Vircon32 transforme en un assembleur du genre de celui que la série v32as vous apprend à écrire à la main.

## Ordre de lecture

Lisez les quatre premiers chapitres dans l'ordre. Ensuite, les chapitres 5 à 8 traitent du langage et de sa mécanique, les chapitres 9 à 12 forment la boîte à outils du jeu, les chapitres 13 à 15 sont des projets complets, et les suivants vont plus loin.

| # | Document | Contenu |
|---|---|---|
| 1 | [Introduction](01-introduction.fr.md) | Vircon32 en bref, ce qu'est v32cxx (du C++ au C puis à la cartouche), pourquoi la programmation orientée objet sur une machine à mots, le sous-ensemble, le C pur, les pièces en mouvement |
| 2 | [Installation](02-installing.fr.md) | Les outils et l'émulateur officiels, v32cxx depuis un zip de version ou depuis les sources (make, CMake, MSYS2), où il trouve ses en-têtes, le choix du compilateur C, les outils optionnels, une liste de vérification, le dépannage |
| 3 | [Hello, world](03-hello-world.fr.md) | D'abord un programme C, puis le même sous forme de classe C++ ; compilé à la main, puis avec le script de compilation généré ; lire le C généré ; une bannière qui bouge |
| 4 | [La chaîne de compilation](04-the-build-pipeline.fr.md) | Les directives de cartouche, le XML, `Make.sh` / `Make.bat` pas à pas, la compilation optimisée, le choix du compilateur C, `-I` et `-D`, l'organisation des projets, plusieurs fichiers sources, les autres formats de médias (MEDIAtoVIRCON), un Makefile généré ou le vôtre, `--target=standard` |
| 5 | [Le C++ sur Vircon32](05-cpp-on-vircon32.fr.md) | Les types et la machine à mots, les références, la surcharge, les espaces de noms, `const`, les chaînes et les tableaux, ce que devient chaque construction, C et C++ ensemble, les bizarreries et les limites |
| 6 | [Classes et objets](06-classes-and-objects.fr.md) | L'encapsulation, les constructeurs, les destructeurs et le RAII, les types valeur avec surcharge d'opérateurs, les opérateurs de conversion, les membres `static`, le coût de `this` |
| 7 | [Héritage et fonctions virtuelles](07-inheritance-and-virtual.fr.md) | L'héritage simple, `virtual`, les fonctions virtuelles pures, `override`, `final`, les vtables et ce que coûte un appel, une hiérarchie d'entités |
| 8 | [Mémoire](08-memory.fr.md) | Où vivent les objets, `new` et `delete`, les allocateurs (`malloc`, arène, ramasse-miettes), les réserves d'objets |
| 9 | [Boucle de jeu et scènes](09-game-loop-and-scenes.fr.md) | Le modèle de la trame, une conception `Game` / `Scene`, le changement de scène, le budget de cycles, les nombres aléatoires |
| 10 | [Graphismes](10-graphics.fr.md) | Textures, régions et points d'ancrage (hotspots), une classe de sprite, le dessin (zoom, rotation), la teinte, le mélange, le texte, le budget de pixels |
| 11 | [Entrées](11-input.fr.md) | Le modèle de la manette, ce que renvoie une lecture, une classe de manette, deux joueurs |
| 12 | [Son](12-sound.fr.md) | Le modèle du SPU, une classe de son, les effets, la musique et les boucles |
| 13 | [Tutoriel : Pong](13-tutorial-pong.fr.md) | Un Pong complet en C++ |
| 14 | [Tutoriel : Snake](14-tutorial-snake.fr.md) | Un Snake complet en C++, avec un meilleur score sur la carte mémoire |
| 15 | [Tutoriel : un scroller](15-tutorial-scroller.fr.md) | Un jeu de tir à défilement horizontal avec des entités, des réserves, une carte de tuiles, de la parallaxe et du son |
| 16 | [Conteneurs, chaînes et génériques](16-containers-strings-and-generics.fr.md) | `std::string`, `std::array`, `std::vector` et les conteneurs génériques que v32cxx fournit à la place des templates, leurs coûts, quand utiliser des tableaux fixes |
| 17 | [Débogage](17-debugging.fr.md) | Lire les diagnostics, `-vv` et `-vvv`, les cartes de débogage, v32sim sur des cartouches C++, les pièges courants |
| 18 | [Fonctionnalités avancées](18-advanced-features.fr.md) | L'entrée en C et le mélange de C et de C++, les bibliothèques, les types `native`, l'assembleur en ligne, les points de cession (*yield points*), la compilation d'un BIOS, le clavier et la souris, le backend v32cc, les performances |
| | [examples/](examples/) | Le source complet, qui compile, de chaque programme des chapitres, avec les ressources et les scripts qui les génèrent ; [examples/lib/](examples/lib/README.fr.md) contient la petite bibliothèque de jeu que partagent les programmes |

```mermaid
flowchart LR
    c1[1 Introduction] --> c2[2 Installation] --> c3[3 Hello, world] --> c4[4 Chaîne de compilation]
    c4 --> language
    subgraph language [le langage : à lire dans l'ordre]
        c5[5 Le C++ sur Vircon32] --> c6[6 Classes] --> c7[7 Héritage] --> c8[8 Mémoire]
    end
    language --> toolbox
    subgraph toolbox [la boîte à outils du jeu : à lire au besoin]
        c9[9 Boucle et scènes]
        c10[10 Graphismes]
        c11[11 Entrées]
        c12[12 Son]
    end
    toolbox --> games
    subgraph games [projets complets]
        c13[13 Pong] --> c14[14 Snake] --> c15[15 Scroller]
    end
    games --> deeper
    subgraph deeper [pour aller plus loin]
        c16[16 Conteneurs]
        c17[17 Débogage]
        c18[18 Avancé]
    end
```

## Comment lire les blocs de code

- **Les blocs `cpp`** contiennent du C++ dans le sous-ensemble qu'accepte v32cxx. Un bloc qui contient `main` est normalement un *programme complet* qui compile tel quel, et les chapitres gardent ces programmes dans [examples/](examples/). Un bloc sans `main` est un *fragment* : il a besoin d'un programme autour de lui.
- **Les blocs `c`** contiennent soit du C pur que vous écrivez (v32cxx le lit), soit le **C généré** qu'a écrit `v32c++` ; le texte précise lequel.
- **Les blocs `sh`** sont pour Linux et macOS (et le shell MSYS2 sous Windows). Une ligne qui commence par `$ ` est une commande que vous tapez, et le texte qui suit est sa sortie ; quand il n'y a pas de `$`, le bloc est un script ou une liste de commandes.
- **Les blocs `bat`** sont les équivalents pour l'invite de commandes Windows.
- **Les blocs `xml`** sont des fichiers que les outils écrivent, copiés de sorties réelles.
- **Les blocs `text`** sont d'autres sorties : listings, arborescences de fichiers, sessions de débogage.
- **Les blocs `make`** sont des Makefiles ; **les blocs `mermaid`** sont des diagrammes, dessinés par GitHub quand vous consultez la page.

Les remarques apparaissent dans des encadrés : *Remarque* pour quelque chose qu'il vaut la peine de savoir, *Astuce* pour une meilleure façon de faire, *Important* pour quelque chose qui peut poser problème, *Attention* pour quelque chose qui peut faire perdre du travail.

Chaque chapitre se termine par une ligne de liens : chapitre précédent, cet index, chapitre suivant.

## Conventions

- **Versions.** La série décrit **v32cxx `20270101-release`** et les outils de développement officiels **v26.11.05**, avec v32cc, v32as et v32sim en `20261224-dev` et v32opt en `20261219-dev`. Lancez `v32c++ --version` pour voir ce que vous avez. Ce qui a changé d'une version à l'autre se trouve dans le fichier [CHANGES](https://github.com/wedge1020/v32cxx/blob/main/CHANGES.md) du projet.
- **Source de vérité.** Ces chapitres enseignent ; les documents du projet lui-même font référence : le [README](https://github.com/wedge1020/v32cxx/blob/main/README.md) de v32cxx liste chaque option et, honnêtement, les limitations connues ; la [page de manuel](https://github.com/wedge1020/v32cxx/blob/main/man/man1/v32c++.1) décrit chaque option en détail ; et [VIRCON32_QUIRKS](https://github.com/wedge1020/v32cxx/blob/main/docs/VIRCON32_QUIRKS.md) liste chaque différence entre le C de Vircon32 et le C standard, et la façon dont chacune est traitée. Quand un détail ici semble contredire l'outil, faites confiance à l'outil et signalez-le.
- **Machine adressée par mots.** Vircon32 n'a pas d'octets : chaque adresse et chaque taille se comptent en **mots** de 32 bits, et `char`, `bool`, `int`, `float` et les pointeurs font un mot chacun (`sizeof` le confirme : [chapitre 1](01-introduction.fr.md#ce-quest-vircon32)).
- **Écran.** 640 x 360 pixels, origine en haut à gauche, x vers la droite, y vers le bas, 60 trames par seconde. Les couleurs s'écrivent `0xAABBGGRR`.
- **Style C++.** Indentation de 4 espaces, accolades K&R (`void f() {`). Les classes en `PascalCase`, les méthodes et les variables en `camelCase` ; les fonctions propres au SDK gardent leurs noms en `snake_case` (`print_at`, `end_frame`). Les membres de classe n'ont **ni préfixe ni suffixe** (`x`, pas `x_` ni `mX`), et `this->` n'apparaît que là où un paramètre porte le même nom qu'un membre. Les constantes sont des `const int kName` (ou `#define NAME` là où une macro est nécessaire). Chaque classe a un court commentaire qui dit à quoi elle sert.
- **Organisation des compilations.** Les fichiers intermédiaires vont dans `obj/`, les cartouches dans `bin/`, si bien que le ménage se fait avec `rm -rf bin obj` ; `Make.sh` et `Make.bat` sont générés et ne sont pas versionnés. Chaque programme se compile avec `v32c++ -o obj/NAME.c NAME.cpp && ./Make.sh`.
- **Compilés et exécutés.** Chaque programme d'exemple a été transpilé avec v32cxx, compilé avec les `compile`, `assemble` et `packrom` officiels, et exécuté dans le simulateur [v32sim](https://github.com/wedge1020/v32sim) avec des entrées de manette scriptées ; les captures d'écran viennent de ces exécutions.

## Les outils en un coup d'œil

| Outil | Rôle | Nécessaire ? | Où |
|---|---|---|---|
| **v32c++** / **v32c** | le transpileur : du C++ (ou du C) vers le C de Vircon32, plus le XML de la cartouche et les scripts de compilation | oui | [github.com/wedge1020/v32cxx](https://github.com/wedge1020/v32cxx) |
| `compile` | le compilateur C officiel : du C de Vircon32 vers l'assembleur | oui (ou v32cc) | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| `assemble` | l'assembleur officiel | oui (ou v32as) | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| `png2vircon`, `wav2vircon` | PNG vers `.vtex`, WAV vers `.vsnd` (officiels) | pour les textures et les sons | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| MEDIAtoVIRCON | autres formats d'image et de son vers `.vtex` / `.vsnd` (communauté) | seulement pour les formats autres que PNG et WAV | [github.com/wedge1020/MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON) |
| `packrom` | XML, `.vbin`, `.vtex`, `.vsnd` vers la cartouche `.v32` (officiel) | oui | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| Émulateur Vircon32 | exécute les cartouches `.v32` (officiel) | pour jouer | [Releases](https://github.com/vircon32/ComputerSoftware/releases) |
| **v32sim** | simulateur et débogueur en mode texte : points d'arrêt, exécutions sans affichage, captures d'écran | recommandé | [github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim) |
| **v32opt** | optimiseur : `Make.sh` construit un jumeau optimisé de votre cartouche quand il est installé | optionnel | [github.com/wedge1020/v32opt](https://github.com/wedge1020/v32opt) |
| **v32cc**, **v32as** | le compilateur C et l'assembleur de la communauté, utilisables à la place de `compile` et `assemble` | optionnels | [github.com/wedge1020/v32cc](https://github.com/wedge1020/v32cc), [github.com/wedge1020/v32as](https://github.com/wedge1020/v32as) |

## Contributions et corrections

Si vous trouvez ici un programme qui ne compile pas, ou une explication qui ne correspond pas à ce que font les outils, ouvrez une *issue* ou une *pull request* sur le dépôt [v32ref](https://github.com/wedge1020/v32ref). S'il s'agit d'un bogue du transpileur, une reproduction minimale est la chose la plus utile à envoyer aux [issues de v32cxx](https://github.com/wedge1020/v32cxx/issues). Chaque programme complet des chapitres se trouve dans [examples/](examples/) ; les garder compilables avec la version actuelle de v32cxx est la meilleure vérification du texte.

Suite : [Introduction](01-introduction.fr.md) · Niveau supérieur : [vue d'ensemble de v32ref](../README.fr.md)
