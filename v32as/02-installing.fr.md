[English](02-installing.md) | [Español](02-installing.es.md) | **Français**

# 2. Installation

Ce chapitre installe une chaîne d'outils fonctionnelle sur votre ordinateur : les Dev Tools et l'émulateur officiels de Vircon32, `v32as` lui-même, et les extras facultatifs (`v32opt`, `v32sim`). Il se termine par une liste de vérifications qui prouve que tout est en place, et par une section de dépannage.

Vous n'avez rien à installer pour essayer la série : l'IDE à l'adresse [wedge1020.github.io/v32ref/v32as](https://wedge1020.github.io/v32ref/v32as/) contient les outils, et [Suivre les tutoriels dans l'IDE de v32emu](../v32emu-ide.fr.md) dit ce qui change. Ce chapitre sert à compiler sur votre propre ordinateur.

L'installation est la partie la moins portable de tout tutoriel ; ce chapitre indique donc explicitement ce qui a été vérifié. Les pages de versions et les noms de paquets ont été vérifiés sur les pages web en ligne ; les commandes de `v32as`, `v32opt`, `v32sim` et les étapes de vérification ont été exécutées sous Linux. Là où je n'ai pas pu exécuter ou vérifier quelque chose (macOS, Windows, BSD, les installateurs officiels), le texte le dit avec des mots comme « non testé ». Considérez ces passages comme un point de départ, pas comme une promesse.

## Sommaire

- [Ce qu'il vous faut](#ce-quil-vous-faut)
- [Étape 1 : les outils et l'émulateur officiels de Vircon32](#étape-1--les-outils-et-lémulateur-officiels-de-vircon32)
- [Étape 2 : v32as](#étape-2--v32as)
  - [Option A : une archive zip publiée](#option-a--une-archive-zip-publiée)
  - [Option B : compiler depuis les sources avec make](#option-b--compiler-depuis-les-sources-avec-make)
  - [Option C : compiler depuis les sources avec CMake](#option-c--compiler-depuis-les-sources-avec-cmake)
  - [Linux : paquets pour la compilation](#linux--paquets-pour-la-compilation)
  - [macOS : flex et un bison plus récent](#macos--flex-et-un-bison-plus-récent)
  - [Windows : compiler avec MSYS2 et MinGW](#windows--compiler-avec-msys2-et-mingw)
  - [BSD et autres systèmes](#bsd-et-autres-systèmes)
  - [Où v32as trouve ses bibliothèques de macros](#où-v32as-trouve-ses-bibliothèques-de-macros)
- [Étape 3 : outils facultatifs](#étape-3--outils-facultatifs)
- [Étape 4 : tout mettre dans votre PATH](#étape-4--tout-mettre-dans-votre-path)
- [Vérifiez votre installation](#vérifiez-votre-installation)
- [Dépannage](#dépannage)

## Ce qu'il vous faut

| Outil | Sert à | Obligatoire ? |
|---|---|---|
| **`v32as`** | assembler vers `.vbin`, la définition de ROM et les scripts de compilation | oui |
| **`packrom`** | empaqueter la cartouche (Dev Tools officiels) | oui |
| **`png2vircon`**, **`wav2vircon`** | convertir les images et les sons (Dev Tools officiels) | si la cartouche a des textures ou des sons, donc en pratique oui |
| **Un émulateur Vircon32** | exécuter le `.v32` | oui, pour jouer ; `v32sim` peut le remplacer pour les tests |
| **`v32opt`** | un jumeau optimisé de votre cartouche | facultatif |
| **`MEDIAtoVIRCON`** | convertir des images et des sons dans d'autres formats (communauté) | seulement pour les textures et les sons qui ne sont ni en PNG ni en WAV |
| **`v32sim`** | débogueur en mode texte et exécution sans fenêtre avec captures d'écran | facultatif, très utile |
| **`assemble`** | l'assembleur officiel, que `v32as` remplace | non (pratique pour comparer) |

Vous n'avez **pas** besoin d'un compilateur C, de `flex` ni de `bison` pour *utiliser* `v32as` à partir d'une archive zip publiée. Vous n'en avez besoin que pour le compiler depuis les sources.

> [!NOTE]
> Les outils de la communauté (`v32as`, `v32opt`, `v32sim`, `v32lua`, ...) s'installent par convention dans un dossier nommé `v32tools`, à côté du dossier `DevTools` officiel : `/usr/local/Vircon32/v32tools` sous Linux et macOS, `C:\Program Files\Vircon32\v32tools` sous Windows. Ce chapitre suit cette convention, mais rien ne l'impose : chaque outil fonctionne aussi depuis n'importe quel dossier de votre `PATH`.

## Étape 1 : les outils et l'émulateur officiels de Vircon32

Les logiciels officiels proviennent des [versions publiées de ComputerSoftware](https://github.com/vircon32/ComputerSoftware/releases) du projet Vircon32. La page d'accueil du projet est [vircon32.com](http://www.vircon32.com/). La version actuelle des Dev Tools officiels est la **v26.11.05** (tag `devtools-v26.11.05`) : les outils de compilation en ligne de commande, parmi lesquels `assemble`, `compile`, `packrom`, `png2vircon`, `wav2vircon`, `tiled2vircon`, `joinpngs` et les outils « inverses » (`disassemble`, `unpackrom`, `vircon2png`, `vircon2wav`). L'**Emulator** de bureau a ses propres versions publiées et nécessite OpenGL Core 3.0 ou OpenGL ES 2/3.

> [!NOTE]
> Lorsque la liste des versions a été consultée pour cette série, elle affichait encore Dev Tools v26.04.24 comme entrée la plus récente et Emulator v26.2.18 comme émulateur le plus récent ; les mainteneurs confirment que la v26.11.05 est publiée (tags `devtools-v26.11.05` et `emulator-v26.11.05`), et les sources à partir desquelles j'ai compilé indiquent 26.11.05 pour les deux. Consultez vous-même la liste pour savoir ce qui est à jour.

Les fichiers des versions v26.11.05, tels que les pages des tags les listent (les Dev Tools et l'Emulator suivent le même schéma ; illustré ici avec les Dev Tools) :

| Plateforme | Fichier |
|---|---|
| Linux x86_64 | `Vircon32-DevTools-26.11.05-linux-x86_64.deb` |
| Linux arm64 | `Vircon32-DevTools-26.11.05-linux-arm64.deb` |
| Raspberry Pi 4 | `Vircon32-DevTools-26.11.05-raspberrypi4-linux-armhf.deb` |
| macOS arm64 | `Vircon32-DevTools-26.11.05-macos-arm64.tar.gz` |
| Windows x86_64 | `Vircon32-DevTools-26.11.05-windows-x86_64.zip` |
| Windows arm64 | `Vircon32-DevTools-26.11.05-windows-arm64.zip` |

(`Vircon32-Emulator-26.11.05-...` a les six mêmes terminaisons.) Les versions plus anciennes utilisaient d'autres noms (`Vircon32-DevTools-26.04.24-Linux-64bit-Debian-family.zip`, etc.), et les noms changent d'une version à l'autre ; si la page diffère de ce tableau, prenez le fichier correspondant à votre système sur la page. La [série Lua](../v32lua/02-installing.fr.md#étape-1--les-outils-officiels-de-vircon32-et-lémulateur) liste les mêmes noms.

Les notes de version (celles de la v26.04.24 le disent explicitement ; la page de la v26.11.05 n'a été que résumée) indiquent d'**installer d'abord l'émulateur** (il apporte les dépendances dont les Dev Tools ont aussi besoin), puis les Dev Tools.

Les étapes d'installation des notes sont les suivantes :

- **Windows** : extrayez le ZIP dans n'importe quel dossier ; les fichiers DLL nécessaires sont inclus.
- **Linux** : installez le paquet DEB (famille Debian) avec `sudo dpkg -i <package>`, puis `sudo apt-get install -f` pour récupérer les dépendances. Les notes mentionnent aussi un paquet RPM et `sudo yum localinstall <package>`, mais les fichiers de la v26.11.05 ci-dessus ne sont que des paquets DEB ; sur un système de la famille Red Hat, ou tout système sans DEB, compilez depuis les sources (voir plus bas). Non testé ici.
- **macOS** : extrayez l'archive dans un dossier où vous avez les droits d'écriture, puis installez les dépendances avec Homebrew : `brew install SDL2` et `brew install libpng` (les commandes sont celles des notes de version ; les noms des formules n'ont pas été vérifiés sur formulae.brew.sh pour cette série). Non testé sous macOS.
- **Raspberry Pi 4** : comme pour Linux, famille Debian (les notes des versions plus anciennes ajoutent que les Raspberry Pi antérieurs ne sont pas pris en charge).
- Les Dev Tools sont des outils en ligne de commande. **Ajoutez leur dossier à votre `PATH`**, pour que les scripts puissent trouver `assemble`, `packrom` et les autres ([Étape 4](#étape-4--tout-mettre-dans-votre-path)).

Les pages de versions ont été lues, mais les paquets n'ont été ni téléchargés ni installés pour cette série ; leur contenu n'est donc pas vérifié.

Les emplacements d'installation typiques, que les outils de la communauté recherchent aussi, sont `/usr/local/Vircon32/DevTools` et `/usr/local/Vircon32/Emulator` sous Linux et macOS, et `C:\Program Files\Vircon32\DevTools` et `...\Emulator` sous Windows. (Pour Linux, cela vient de la lecture du script CMake officiel, qui installe dans `Vircon32/DevTools` sous `/usr/local` ; je n'ai pas installé le `.deb`.) Le programme de l'émulateur s'appelle `Vircon32` (`Vircon32.exe` sous Windows), et le paquet de l'émulateur inclut le BIOS de Vircon32, `StandardBios.v32`.

**Compiler les outils officiels depuis les sources.** S'il n'existe pas de paquet pour votre système, le même dépôt contient les sources, une base de code C++ compilée avec CMake qui nécessite SDL2, OpenGL et libpng (pour l'émulateur) et, pour les Dev Tools, simplement un compilateur C++. Le [Readme](https://github.com/vircon32/ComputerSoftware) du dépôt donne la recette : créez un dossier de compilation, lancez `cmake ..` (sous Windows avec MSYS2 et MinGW : `cmake -G 'MSYS Makefiles' ..`), `make`, puis `cmake --install .`. Les outils utilisés pour écrire cette série ont été compilés ainsi à partir des sources de novembre 2026 (version 26.11.05, la version actuelle des Dev Tools). Je n'ai pas compilé l'émulateur, car il a besoin d'un affichage.

**Lancer une cartouche.** Démarrez l'émulateur, choisissez *Cartridge, Load cartridge...* (Ctrl+L), puis *Console, Power ON* (Ctrl+P). Passer la cartouche sur la ligne de commande (`Vircon32 game.v32`) la charge et allume la console. Par défaut, seule la manette 1 est configurée, sur le clavier : les touches fléchées sont la croix directionnelle, Z et X sont B et A, A et S sont Y et X, Q et W sont L et R, et Entrée est Start. (Ces informations viennent du texte d'aide intégré à l'émulateur, dans les sources ; je n'ai pas pu exécuter l'émulateur ici.)

> [!NOTE]
> Le chapitre [3](03-hello-world.fr.md#lexécuter) explique comment lancer la première cartouche à la fois dans l'émulateur officiel et, comme alternative qui ne nécessite aucune fenêtre, dans `v32sim`.

## Étape 2 : v32as

`v32as` est hébergé sur [github.com/wedge1020/v32as](https://github.com/wedge1020/v32as). C'est un programme C : l'analyseur lexical est généré par `flex` et l'analyseur syntaxique par `bison`, et le projet compile aussi `v32asld`, l'éditeur de liens (chapitre [16](16-advanced-features.fr.md#fichiers-objets-et-éditeur-de-liens)).

### Option A : une archive zip publiée

Le projet v32as est configuré pour produire une archive zip par système, nommée `v32as-<version>-<os>-<arch>.zip` : Windows (x86_64, arm64), macOS (x86_64, arm64), Linux (x86_64, arm64, Raspberry Pi armv7 et armv8), ainsi qu'OpenBSD et Haiku lorsque ces compilations réussissent. **Au moment où j'écris ces lignes, la [page Releases](https://github.com/wedge1020/v32as/releases) ne liste aucune version** ; si vous n'y trouvez rien, utilisez l'option B ou C. Quand il y en aura une, l'organisation de chaque zip reproduira celle de l'installation sous Windows :

```text
v32as  v32asld                  (v32as.exe, v32asld.exe on Windows)
include/v32as/v32as.inc         the %include libraries
include/v32as/control.inc
docs/v32as/README.md            with CHANGES.md, LICENSE, docs/*.md
docs/v32as/man/man1 man3 man7   the manual pages
```

Décompressez-la où vous voulez, **en gardant le programme et son dossier `include/` ensemble** : `v32as` cherche `include/v32as/` à côté de lui-même ([voir plus bas](#où-v32as-trouve-ses-bibliothèques-de-macros)). Le dossier partagé des outils est un bon emplacement :

```sh
sudo mkdir -p /usr/local/Vircon32/v32tools
sudo unzip v32as-<version>-linux-x86_64.zip -d /usr/local/Vircon32/v32tools
```

Sous Windows, décompressez dans `C:\Program Files\Vircon32\v32tools` (il faut un shell avec élévation de privilèges ou l'Explorateur pour y écrire), ou n'importe où ailleurs. Ajoutez ensuite le dossier à votre `PATH` ([Étape 4](#étape-4--tout-mettre-dans-votre-path)). Pour lire les pages de manuel depuis l'arborescence décompressée, faites pointer `MANPATH` sur `docs/v32as/man`.

> [!NOTE]
> Sous **macOS**, un programme téléchargé peut être refusé la première fois (« cannot be opened because the developer cannot be verified »). `xattr -d com.apple.quarantine v32as v32asld` supprime l'indicateur de quarantaine (ou approuvez-le dans Réglages Système, Confidentialité et sécurité). Non testé sous macOS.

### Option B : compiler depuis les sources avec make

Il vous faut un compilateur C (`gcc` ou `clang`), GNU `make`, **`flex` et `bison`**. GNU `readline` est utilisé pour l'édition de ligne dans le mode interactif (`-i`) lorsque ses fichiers de développement sont trouvés ; sans lui tout fonctionne, `-i` n'a simplement ni historique ni touches de curseur (`make READLINE=0` force ce comportement).

```sh
git clone https://github.com/wedge1020/v32as
cd v32as
make                  # écrit bin/v32as et bin/v32asld
make test             # facultatif : les tests de non-régression
bin/v32as --version
```

```text
v32as 20261225-dev
```

Installez-le avec l'une de ces commandes :

| Commande | Ce qu'elle fait |
|---|---|
| `make install` | installation dans le répertoire personnel : `v32as` et `v32asld` dans `~/bin`, les bibliothèques de macros dans `~/share/v32as/lib`, les pages de manuel et les documents sous votre répertoire personnel |
| `sudo make sysinstall` | équivaut à `make install PREFIX=/usr/local` |
| `make install PREFIX=/opt/vircon32` | tout autre préfixe : `PREFIX/bin`, `PREFIX/share/v32as/lib`, `PREFIX/share/man`, `PREFIX/share/doc/v32as` |
| `make install DESTDIR=/tmp/stage` | prépare l'arborescence ailleurs, pour l'empaquetage |
| `sudo make sysinstall DEST_LANG=es` | installe les documents et pages de manuel en espagnol (`es`) ou en français (`fr`) au lieu de l'anglais |
| `sudo make uninstall` | supprime ce qui a été installé (mêmes `PREFIX` et `DESTDIR`) |

J'ai lancé `make install PREFIX=/tmp/prefix` sur une copie des sources et obtenu exactement cette arborescence (l'analyseur lexical généré se trouvait déjà dans la copie, car `flex` n'est pas installé sur ma machine ; voir la remarque ci-dessous) :

```text
/tmp/prefix/bin/v32as
/tmp/prefix/bin/v32asld
/tmp/prefix/share/doc/v32as/...            (README.md, CHANGES.md, docs/*.md)
/tmp/prefix/share/man/man1/v32as.1, v32asld.1
/tmp/prefix/share/man/man3/v32as-control.3, v32as-inc.3
/tmp/prefix/share/man/man7/v32as-language.7
/tmp/prefix/share/v32as/lib/control.inc, v32as.inc
```

Le répertoire des bibliothèques de macros est compilé dans `v32as`, donc `%include <v32as.inc>` fonctionne où que vous l'installiez.

> [!NOTE]
> Aucune compilation complète avec `flex` n'a été faite pour ce chapitre, car `flex` n'est pas installé sur la machine utilisée pour l'écrire (bison 3.8.2 l'est). Les étapes de compilation et d'installation ci-dessus ont été exécutées sur une arborescence qui contenait déjà l'analyseur lexical généré.

### Option C : compiler depuis les sources avec CMake

CMake 3.13 ou plus récent compile les mêmes outils. Compilez dans un répertoire séparé, et **pas** dans `./build`, que le Makefile utilise pour ses propres objets. Une compilation CMake dans l'arborescence des sources est refusée, car elle écraserait le Makefile écrit à la main.

```sh
cmake -S . -B build-cmake        # Release par défaut
cmake --build build-cmake
ctest --test-dir build-cmake     # facultatif
sudo cmake --install build-cmake
```

Les emplacements d'installation par défaut sont `/usr/local/bin` pour les programmes, `/usr/local/share/v32as/lib` pour les bibliothèques de macros et `/usr/local/Vircon32/v32tools/docs/v32as` pour les documents sous Linux et macOS, et `C:\Program Files\Vircon32\v32tools` (programmes, `include\v32as\`, `docs\v32as\`) sous Windows. Changez la racine avec `-DCMAKE_INSTALL_PREFIX=...` lors de la *configuration*. `cmake --build build-cmake --target uninstall` supprime ce qui a été installé, et `cpack --config build-cmake/CPackConfig.cmake` produit un `.tar.gz` (plus un `.deb` et un `.rpm` là où les outils existent, ou un `.zip` sous Windows). Je n'ai pas lancé la compilation CMake.

### Linux : paquets pour la compilation

Noms de paquets standard (non testés ici, si ce n'est que `gcc`, `make` et `bison` sont installés) :

```sh
# Debian, Ubuntu et dérivées
sudo apt install build-essential flex bison libreadline-dev
# Fedora et famille Red Hat
sudo dnf install gcc make flex bison readline-devel
# Arch
sudo pacman -S base-devel flex bison readline
```

### macOS : flex et un bison plus récent

macOS fournit d'anciennes versions de `flex` et `bison` (le `bison` d'origine est en version 2.3). La grammaire de v32as utilise `%define api.pure full` et `%define api.location.type`, des options d'analyseur apparues avec Bison 2.7 et 3.0, et elle ne déclare aucune ligne `%require`, si bien que l'échec se manifeste par une erreur de `bison` sur l'option inconnue plutôt que par un message de version. **Le bison d'origine est trop ancien pour v32as** ; il vous faut Bison 3.0 ou plus récent (la version utilisée pour le développement est la 3.8.2). Installez les deux avec Homebrew, qui les tient à l'écart (« keg-only »), et placez-les en tête du `PATH` pour la compilation :

```sh
brew install bison flex
export PATH="$(brew --prefix bison)/bin:$(brew --prefix flex)/bin:$PATH"
bison --version                  # doit indiquer 3.x
make
```

Ou indiquez-les à `make` sans toucher au `PATH` : `make BISON=$(brew --prefix bison)/bin/bison FLEX=$(brew --prefix flex)/bin/flex` (le Makefile a des variables `BISON` et `FLEX`). **Non testé sous macOS.** (v32sim, en revanche, évite les directives de grammaire propres à une version, et son README indique que le bison et le flex d'origine conviennent.) Une archive zip précompilée évite tout cela.

### Windows : compiler avec MSYS2 et MinGW

Visual C++ n'est pas pris en charge : v32as utilise des en-têtes POSIX. Compilez avec MinGW-w64 depuis [MSYS2](https://www.msys2.org/). Le processus de publication du projet v32as compile les zips Windows dans un shell MSYS2 UCRT64 avec les paquets `mingw-w64-ucrt-x86_64-gcc` et `mingw-w64-ucrt-x86_64-make` et lance `mingw32-make`. Pour compiler vous-même à partir d'un clone tout neuf, il vous faut aussi `flex` et `bison`, que MSYS2 propose comme paquets MSYS ordinaires. Ouvrez le shell **MSYS2 UCRT64** et installez :

```sh
pacman -S --needed git bison flex mingw-w64-ucrt-x86_64-gcc mingw-w64-ucrt-x86_64-make
# facultatif, pour l'édition de ligne dans le mode interactif :
pacman -S --needed mingw-w64-ucrt-x86_64-readline
```

Dans un shell **MINGW64**, utilisez les mêmes noms avec `mingw-w64-x86_64-` à la place de `mingw-w64-ucrt-x86_64-` (par exemple `mingw-w64-x86_64-gcc`) ; `bison`, `flex`, `git` et `make` n'ont pas de préfixe car ce sont des programmes MSYS. J'ai vérifié sur packages.msys2.org que `mingw-w64-ucrt-x86_64-gcc`, `mingw-w64-ucrt-x86_64-make`, `mingw-w64-ucrt-x86_64-readline`, `mingw-w64-x86_64-gcc`, `mingw-w64-x86_64-readline`, `bison`, `flex` et `make` existent. Le paquet MinGW qui fournit GNU make est `mingw-w64-ucrt-x86_64-make`, dont le programme s'appelle `mingw32-make` ; lancez donc `mingw32-make`, ou installez le paquet MSYS `make` et utilisez-le. Ensuite :

```sh
git clone https://github.com/wedge1020/v32as
cd v32as
mingw32-make                 # écrit bin/v32as.exe et bin/v32asld.exe
```

ou la compilation CMake avec `-G "MSYS Makefiles"` (`pacman -S mingw-w64-ucrt-x86_64-cmake`). **Non testé sous Windows** ; les commandes ci-dessus sont celles qu'utilise le processus du projet, plus l'étape flex et bison qu'il effectue ailleurs. Installez en copiant `v32as.exe`, `v32asld.exe` et le dossier de bibliothèques `lib\` (en tant que `include\v32as\`) dans `C:\Program Files\Vircon32\v32tools`, ou avec `cmake --install` depuis un shell avec élévation de privilèges. Les zips Windows publiés vous épargneraient tout cela.

### BSD et autres systèmes

Il n'y a pas de paquet BSD. Le Makefile nécessite **GNU make** (sous OpenBSD, c'est le paquet `gmake` ; le `make` de base ne convient pas), plus `flex` et `bison`. Le processus du projet compile OpenBSD 7.9 et Haiku dans une machine virtuelle en compilant directement les sources, ce qui fonctionne aussi à la main une fois que `bison` et `flex` ont généré `build/parser.tab.c` et `build/lexer.c`. Voici les options qu'il utilise ; je ne l'ai pas exécuté sur un BSD :

```sh
mkdir -p build bin
bison -d -o build/parser.tab.c src/parser.y
flex -o build/lexer.c src/lexer.l
cc -O2 -Wall -Wextra -std=gnu11 -Wno-unused-parameter -Iinc -Ibuild \
   -Wno-sign-compare -Wno-unused-function \
   build/parser.tab.c build/lexer.c src/asm.c src/tables.c src/heapstat.c \
   src/pp.c src/ppexpr.c src/buildscript.c src/main.c -o bin/v32as -lm
cc -O2 -Wall -Wextra -std=gnu11 -Wno-unused-parameter -Iinc src/ld.c -o bin/v32asld
```

Les outils officiels n'ont pas non plus de paquet BSD ; les compiler à partir des sources de ComputerSoftware est la solution, et `v32sim` ([voir plus bas](#étape-3--outils-facultatifs)) peut exécuter des cartouches sans l'émulateur graphique.

### Où v32as trouve ses bibliothèques de macros

`%include <v32as.inc>` (chevrons) désigne un fichier de la bibliothèque de macros fournie, et la forme entre guillemets doubles `%include "file"` désigne un fichier à côté de votre propre source. Pour une inclusion entre chevrons, `v32as` cherche, dans l'ordre :

1. dans chaque répertoire donné avec **`-I DIR`**, dans l'ordre indiqué ;
2. dans le répertoire compilé lors de la construction (le `share/v32as/lib` de l'installation), s'il existe ;
3. aux emplacements voisins du programme : `lib`, `../lib`, `../share/v32as/lib`, `../Vircon32/v32tools/include/v32as` et `include/v32as`, relativement à l'emplacement réel de l'exécutable `v32as` ; seuls ceux qui existent sont utilisés. C'est ainsi qu'une archive zip décompressée, ou une installation sous un autre préfixe, trouve sa propre bibliothèque.

J'ai essayé : une copie de `v32as` avec `include/v32as/*.inc` à côté d'elle trouve `v32as.inc` sans option, et la même copie sans ce dossier s'arrête avec `error: cannot open include file "v32as.inc"`. (`--standard` n'a rien de tout cela : il ne connaît pas les inclusions `<...>`.) Les programmes de cette série utilisent peu la forme entre chevrons ; ils incluent les fichiers partagés de `examples/lib/` par un chemin relatif, `%include "../lib/hw.inc"`.

## Étape 3 : outils facultatifs

Aucun d'eux n'est nécessaire pour les chapitres 3 à 5. Chacun est un petit programme C compilé de la même manière que `v32as`.

**v32sim, le simulateur et débogueur** ([github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim)). Un modèle de la machine en mode texte qui exécute une cartouche sans fenêtre, peut avancer pas à pas, poser des points d'arrêt, appuyer sur des boutons depuis un script et prendre des **captures d'écran** (il ne joue pas de son et n'affiche pas de fenêtre). Toutes les captures d'écran de cette série ont été faites avec lui. Il nécessite un compilateur C et GNU readline ; `flex` et `bison` sont facultatifs car leur sortie est versionnée dans le dépôt (son README indique que la grammaire évite les directives propres à une version, donc le bison et le flex d'origine de macOS conviennent).

```sh
git clone https://github.com/wedge1020/v32sim
cd v32sim
make                        # écrit bin/v32sim
make install                # binaire dans ~/bin/, BIOS et outils sous ~/.local/lib/v32sim
# ou :  sudo make sysinstall # /usr/local/bin et /usr/local/Vircon32/v32tools/v32sim
```

Pour le BIOS, `v32sim` regarde (sans `--biosfile`) `$V32BIOS`, puis `/usr/local/Vircon32/Emulator/Bios/StandardBios.v32`, puis son propre `StubBios.v32` fourni. Ainsi, après l'installation de l'émulateur officiel, il trouve tout seul le vrai BIOS ; sinon il utilise le BIOS minimal, qui n'a pas de logo et passe la main à votre cartouche au bout de deux trames. Dans cette série, les scripts passent explicitement `-B /path/to/StandardBios.v32`, et la « trame 0 » d'une capture d'écran est la première trame de votre cartouche dans les deux cas.

**v32opt, l'optimiseur d'assembleur** ([github.com/wedge1020/v32opt](https://github.com/wedge1020/v32opt)). Il réécrit l'assembleur pour que le résultat soit éventuellement plus petit ou plus rapide. Les scripts de compilation qu'écrit `v32as` l'utilisent automatiquement lorsqu'il est dans votre `PATH` ; le chapitre [5](05-build-pipeline.fr.md#la-compilation-optimisée-opt) dit quand s'y fier.

```sh
git clone https://github.com/wedge1020/v32opt
cd v32opt
make                        # écrit bin/v32opt
make install                # ~/bin/bin.<arch>/ ou ~/bin/
# ou :  sudo make sysinstall # /usr/local/bin et la page de manuel
```

Une compilation CMake fonctionne aussi ; sous Windows (MSYS2 et MinGW, pas Visual C++), elle installe dans `C:\Program Files\Vircon32\v32tools\v32opt.exe`.

**MEDIAtoVIRCON, le convertisseur de médias** ([github.com/wedge1020/MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON)). Un compagnon communautaire de `png2vircon` et `wav2vircon` : il transforme des images JPEG, GIF, BMP, TGA, WebP et autres en `.vtex`, et des sons MP3, Ogg, FLAC et autres en `.vsnd`. Les scripts de compilation qu'écrit `v32as` l'appellent pour ces fichiers ([chapitre 5](05-build-pipeline.fr.md#autres-formats-de-médias--mediatovircon)). Il nécessite un compilateur C, `pkg-config` et FFmpeg 5.1 ou ultérieur avec ses fichiers de développement ; sous Debian et Ubuntu : `sudo apt install build-essential pkg-config libavformat-dev libavcodec-dev libswscale-dev libswresample-dev libavutil-dev` (son README liste les paquets pour les autres systèmes, ainsi qu'une compilation CMake).

```sh
git clone https://github.com/wedge1020/MEDIAtoVIRCON
cd MEDIAtoVIRCON
make                        # écrit bin/MEDIAtoVIRCON (BSD : gmake)
make install                # ~/bin ;  ou :  sudo make sysinstall   (/usr/local)
```

`MEDIAtoVIRCON --version` affiche sa version et celle de FFmpeg avec laquelle il a été compilé. Les ressources de cette série sont toutes en PNG et en WAV, vous pouvez donc vous en passer.

Les autres outils de la communauté (**v32lua**, **v32cc**, **v32cxx**) sont les autres frontaux de la même chaîne d'outils ; vous n'en avez pas besoin ici.

## Étape 4 : tout mettre dans votre PATH

Un programme est trouvé lorsque son dossier est dans votre `PATH`, la liste des dossiers où votre shell cherche les commandes. Il vous faut les dossiers contenant `v32as`, les Dev Tools (`packrom`, `png2vircon`, `wav2vircon`), l'émulateur si vous voulez le lancer depuis un shell, et éventuellement `v32opt` et `v32sim`.

**Linux et macOS.** Ajoutez une ligne au fichier de démarrage de votre shell (`~/.bashrc` ou `~/.profile` pour bash, `~/.zshrc` pour zsh, le shell par défaut sous macOS) et ouvrez un nouveau terminal :

```sh
export PATH="$PATH:/usr/local/Vircon32/DevTools:/usr/local/Vircon32/v32tools"
```

Utilisez les dossiers où vous avez réellement installé les outils. Les programmes installés avec `sysinstall` dans `/usr/local/bin` sont déjà trouvés.

**Windows.** Ouvrez *Start*, cherchez *Edit the system environment variables*, choisissez *Environment Variables*, sélectionnez `Path` sous *User variables*, appuyez sur *Edit*, puis sur *New*, et ajoutez chaque dossier, par exemple `C:\Program Files\Vircon32\DevTools` et `C:\Program Files\Vircon32\v32tools`. Ouvrez ensuite un **nouveau** terminal ; les programmes déjà lancés ne voient pas la modification. Pour essayer un dossier le temps d'une seule session, lancez dans l'invite de commandes `set PATH=%PATH%;C:\Program Files\Vircon32\v32tools`, ou dans PowerShell `$env:Path += ";C:\Program Files\Vircon32\v32tools"`.

> [!TIP]
> Préférez la boîte de dialogue à `setx PATH ...` : `setx` peut tronquer sans prévenir un `PATH` long, et remplace la valeur utilisateur par la valeur combinée.

> [!NOTE]
> Une entrée manquante dans le `PATH` est la raison la plus courante de l'échec d'une première compilation. Si un outil est « introuvable », vérifiez cela en premier.

## Vérifiez votre installation

Lancez ces commandes dans un **nouveau** terminal. Chaque vérification doit réussir.

1. **v32as s'exécute.**

   ```sh
   v32as --version
   ```

   ```text
   v32as 20261225-dev
   ```

   (Votre version peut être plus récente que celle que décrit cette série : `20261224-dev`.)

2. **Les outils de compilation sont dans le PATH.**

   ```sh
   # Linux, macOS
   for t in v32as v32asld assemble packrom png2vircon wav2vircon v32opt v32sim; do
       command -v $t >/dev/null && echo "ok       $t" || echo "MISSING  $t"
   done
   ```

   ```bat
   rem Windows
   where v32as packrom png2vircon wav2vircon
   ```

   Chaque nom que vous avez installé doit afficher `ok` (ou un chemin sous Windows). Sur ma machine, les huit le font. `assemble`, `v32opt` et `v32sim` sont facultatifs.

3. **La bibliothèque de macros est trouvée.** Dans un dossier de travail vide :

   ```sh
   printf '%s\n' '%include <v32as.inc>' '_main:' '    INC R0' '    hlt' > inc.asm
   v32as -E -P inc.asm | grep -v '^ *;' | grep -v '^$'
   ```

   ```text
   _main:
       iadd  R0, 1
       hlt
   ```

   `-E -P` affiche le source après le prétraitement ; `INC R0` est devenu `iadd R0, 1`. Une erreur qui dit `cannot open include file "v32as.inc"` signifie que la bibliothèque n'est pas là où `v32as` la cherche ([voir plus haut](#où-v32as-trouve-ses-bibliothèques-de-macros)).

4. **L'assembleur fonctionne.**

   ```sh
   printf '%s\n' '_main:' '    hlt' > t.asm
   v32as t.asm && ls -l t.vbin
   ```

   Il n'affiche rien quand tout va bien et laisse un `t.vbin` de 16 octets.

5. **L'émulateur démarre** et peut ouvrir un fichier `.v32`. Vous en aurez un dans quelques minutes. `v32sim --version` doit afficher sa version (la mienne : `v32sim 20261224-dev`).

6. **La chaîne complète fonctionne.** C'est le vrai test, et c'est la première chose que fait le chapitre [3](03-hello-world.fr.md).

## Dépannage

| Symptôme | Cause et solution |
|---|---|
| `v32as: command not found` (`'v32as' is not recognized...` sous Windows) | Le dossier qui le contient n'est pas dans le `PATH`, ou le terminal a été ouvert avant votre modification. Ouvrez un nouveau terminal ; vérifiez avec `echo $PATH` (`echo %PATH%` sous Windows). |
| `packrom: command not found`, `png2vircon: command not found` | Les Dev Tools officiels ne sont pas installés, ou leur dossier n'est pas dans le `PATH` ([Étape 1](#étape-1--les-outils-et-lémulateur-officiels-de-vircon32)). Un `Make.sh` généré affiche `ERROR: packrom is needed to build, but was not found in PATH`. |
| `error: cannot open include file "v32as.inc"` | La bibliothèque n'est ni à côté du programme ni à un emplacement où `v32as` cherche. Gardez `include/v32as/` à côté de l'exécutable, ou donnez `-I /path/to/lib` ([voir plus haut](#où-v32as-trouve-ses-bibliothèques-de-macros)). |
| `error: label 'main' must start with an underscore` | Ce n'est pas un problème d'installation : en assembleur Vircon32, toute étiquette commence par `_`. Écrivez `_main:`. |
| `v32as: cannot write 'obj/main.vbin': No such file or directory` | Un v32as plus ancien (avant 20261128-dev) ne crée pas les dossiers de sortie : faites d'abord `mkdir obj`, ou mettez à jour. Les outils officiels ne les créent jamais (`packrom -o bin/x.v32` exige que `bin/` existe) ; le `Make.sh` généré les crée. |
| `warning: ... exists and was not generated by v32as; leaving it alone` | Un avertissement, pas une erreur : un `Make.sh` sans la marque de v32as n'est jamais écrasé ([chapitre 5](05-build-pipeline.fr.md#règles-de-régénération)). Ajoutez `--no-build-scripts` pour le faire taire. |
| `Permission denied` en lançant `./Make.sh` | Le bit d'exécution a été perdu (un zip ou un autre système de fichiers). Lancez `chmod +x Make.sh`, ou `bash Make.sh`. |
| `v32as` semble bloqué | Sans nom de fichier, il lit son entrée standard lorsqu'elle est redirigée ou alimentée par un tube. Donnez-lui un nom de fichier ; appuyez sur Ctrl-D pour terminer l'entrée. (Tapé dans un terminal sans arguments, il affiche plutôt le texte d'utilisation.) |
| `make` échoue avec un message sur `flex` ou `bison` | Ils sont nécessaires pour compiler depuis les sources. Installez-les ([Linux](#linux--paquets-pour-la-compilation), [macOS](#macos--flex-et-un-bison-plus-récent), [Windows](#windows--compiler-avec-msys2-et-mingw)). |
| `bison` se plaint d'une variable `%define` inconnue ou de `api.pure full` | Votre bison est trop ancien (macOS fournit la 2.3). Installez Bison 3.x et placez-le en tête du `PATH`. |
| `cmake` indique que les compilations dans l'arborescence des sources ne sont pas prises en charge | Lancez `cmake -S . -B build-cmake` depuis la racine du projet. Supprimez le `CMakeCache.txt` et le `CMakeFiles/` qui viennent d'être créés à la racine. |
| `make` sous OpenBSD dit « don't know how to make » ou quelque chose de semblable | Le Makefile nécessite GNU make : installez `gmake` et lancez-le. |
| L'émulateur indique qu'il ne peut pas charger la cartouche ou le BIOS | Vérifiez que vous lui passez un `.v32` (et non un `.vbin` ou un `.asm`) et que le réglage du BIOS de l'émulateur pointe vers `StandardBios.v32` (le réglage par défaut est ce fichier à côté de l'émulateur). |
| La chaîne de version diffère de celle de cette série (`20261224-dev`) | Les documents décrivent cette version ; les compilations plus récentes peuvent différer sur de petits points. Voir les [CHANGES](https://github.com/wedge1020/v32as/blob/main/CHANGES.md). |

Si vous rencontrez quelque chose que ce tableau ne couvre pas, relancez la commande qui échoue avec `-v` (v32as trace alors l'encodage de chaque instruction) et ouvrez un ticket sur le [dépôt de v32as](https://github.com/wedge1020/v32as/issues) avec la sortie.

---

← [1. Introduction](01-introduction.fr.md) · [Index](README.fr.md) · [3. Bonjour, le monde](03-hello-world.fr.md) →
