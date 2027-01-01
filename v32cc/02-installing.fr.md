[English](02-installing.md) | [Español](02-installing.es.md) | **Français**

# 2. Installation

Ce chapitre installe une chaîne d'outils opérationnelle sur votre ordinateur : les DevTools officiels de Vircon32 et l'émulateur, `v32cc` lui-même, l'assembleur pour lequel il écrit, et les compléments facultatifs. Il se termine par une liste de vérification qui prouve que tout est en place, et par un tableau de dépannage construit à partir des échecs que vous avez le plus de chances de rencontrer (chaque message qui y figure a été provoqué et copié depuis une exécution réelle).

Vous n'avez rien à installer pour essayer la série : l'IDE à l'adresse [wedge1020.github.io/v32ref/v32cc](https://wedge1020.github.io/v32ref/v32cc/) contient les outils, et [Suivre les tutoriels dans l'IDE de v32emu](../v32emu-ide.fr.md) dit ce qui change. Ce chapitre sert à compiler sur votre propre ordinateur.

Il vous faut un terminal et, pour compiler quoi que ce soit à partir des sources, un compilateur C et `make`. La partie sur les outils officiels est la même que dans la [série sur l'assembleur](../v32as/02-installing.fr.md#étape-1--les-outils-et-lémulateur-officiels-de-vircon32), avec laquelle ce chapitre reste cohérent.

## Sommaire

- [Ce qu'il vous faut](#ce-quil-vous-faut)
- [Étape 1 : les outils officiels de Vircon32 et l'émulateur](#étape-1--les-outils-officiels-de-vircon32-et-lémulateur)
- [Étape 2 : v32cc](#étape-2--v32cc)
  - [Option A : un zip de version](#option-a--un-zip-de-version)
  - [Option B : compiler à partir des sources avec make](#option-b--compiler-à-partir-des-sources-avec-make)
  - [Option C : compiler à partir des sources avec CMake](#option-c--compiler-à-partir-des-sources-avec-cmake)
  - [Windows : compiler avec MSYS2 et MinGW](#windows--compiler-avec-msys2-et-mingw)
  - [Où v32cc trouve ses en-têtes et ses bibliothèques](#où-v32cc-trouve-ses-en-têtes-et-ses-bibliothèques)
- [Étape 3 : l'assembleur](#étape-3--lassembleur)
- [Étape 4 : les outils facultatifs](#étape-4--les-outils-facultatifs)
  - [Le méta-projet v32tools](#le-méta-projet-v32tools)
- [Étape 5 : tout mettre dans votre PATH](#étape-5--tout-mettre-dans-votre-path)
- [Les pages de manuel](#les-pages-de-manuel)
- [Vérifiez votre installation](#vérifiez-votre-installation)
- [Dépannage](#dépannage)

## Ce qu'il vous faut

| Outil | Sert à | Obligatoire ? |
|---|---|---|
| **`v32cc`** | compiler et lier le C ; écrire le XML de la cartouche et les scripts de compilation | oui |
| **`v32as`** | l'assembleur pour lequel v32cc écrit par défaut | oui, ou `assemble` |
| **`assemble`** | l'assembleur officiel (DevTools), avec `v32cc --standard` | à la place de `v32as` |
| **`packrom`** | empaqueter la cartouche (DevTools) | oui |
| **`png2vircon`**, **`wav2vircon`** | convertir les images et les sons (DevTools) | si la cartouche a des textures ou des sons, donc en pratique oui |
| **Un émulateur Vircon32** | exécuter le `.v32` | oui, pour jouer ; `v32sim` peut le remplacer pour les tests |
| **`v32sim`** | simulateur en mode texte et débogueur, avec exécution sans affichage et captures d'écran | facultatif, très utile |
| **`v32opt`** | un jumeau optimisé de votre cartouche | facultatif |
| **`MEDIAtoVIRCON`** | convertir des images et des sons dans d'autres formats (communauté) | seulement pour les textures et les sons qui ne sont pas en PNG ou WAV |
| **`compile`** | le compilateur C officiel, que v32cc remplace | non |

Vous n'avez **pas** besoin du `compile` officiel, de `flex`, de `bison` ni de Python pour utiliser v32cc. Un compilateur C99 (`gcc`, `clang`) et `make` suffisent pour le compiler : son analyseur lexical et son analyseur syntaxique sont écrits à la main, et Python 3 ne sert qu'à sa suite de tests.

> [!NOTE]
> Les outils communautaires s'installent par convention dans un dossier nommé `v32tools`, à côté du dossier officiel `DevTools` : `/usr/local/Vircon32/v32tools` sous Linux et macOS, `C:\Program Files\Vircon32\v32tools` sous Windows. Ce chapitre suit cette convention, mais rien ne l'impose : v32cc trouve ses propres en-têtes à côté de lui-même, où que vous le placiez.

## Étape 1 : les outils officiels de Vircon32 et l'émulateur

Les logiciels officiels proviennent des [versions ComputerSoftware](https://github.com/vircon32/ComputerSoftware/releases) du projet Vircon32 ; la page d'accueil est [vircon32.com](http://www.vircon32.com/). La version actuelle des Dev Tools est la **v26.11.05** (étiquette `devtools-v26.11.05`). L'**émulateur** de bureau a ses propres versions.

Ce qu'est chaque élément officiel, et lesquels sont utilisés par une compilation v32cc :

| Programme | Ce qu'il fait | Dans une compilation v32cc |
|---|---|---|
| `packrom` | lit le XML de la cartouche et empaquette les `.vbin`, `.vtex` et `.vsnd` dans un `.v32` | toujours |
| `png2vircon` | image PNG vers texture `.vtex` | pour chaque `#texture` |
| `wav2vircon` | son WAV vers `.vsnd` | pour chaque `#sound` |
| `assemble` | assembleur vers `.vbin` | seulement si vous le préférez à `v32as` ([Étape 3](#étape-3--lassembleur)) |
| `compile` | le compilateur C d'origine | jamais : v32cc le remplace |
| `tiled2vircon`, `joinpngs`, les outils inverses (`disassemble`, `unpackrom`, `vircon2png`, `vircon2wav`) | aides pour les cartes et les images ; outils qui démontent une cartouche | non utilisés par la compilation |
| **Émulateur** | exécute une cartouche `.v32` dans une fenêtre, avec le son et les manettes | pour jouer à votre jeu |

Les fichiers des versions suivent le schéma `Vircon32-DevTools-26.11.05-<platform>` (Linux x86_64, arm64 et Raspberry Pi 4 en `.deb` ; macOS arm64 en `.tar.gz` ; Windows x86_64 et arm64 en `.zip`), et de même avec `Emulator` à la place de `DevTools`. Les noms changent d'une version à l'autre : si la page diffère, prenez le fichier correspondant à votre système sur la page. La [série sur l'assembleur](../v32as/02-installing.fr.md#étape-1--les-outils-et-lémulateur-officiels-de-vircon32) les liste en totalité.

Installez **d'abord l'émulateur** (il apporte les dépendances dont les Dev Tools ont aussi besoin), puis les Dev Tools :

- **Windows** : extrayez le ZIP dans un dossier quelconque ; les fichiers DLL nécessaires sont inclus.
- **Linux** (famille Debian) : `sudo dpkg -i <package>`, puis `sudo apt-get install -f` pour récupérer les dépendances.
- **macOS** : extrayez l'archive dans un dossier où vous pouvez écrire, puis `brew install SDL2 libpng`.
- **Raspberry Pi 4** : comme pour Linux.
- **Ailleurs** : le même dépôt contient les sources (C++, compilées avec CMake ; l'émulateur a besoin de SDL2, OpenGL et libpng, les Dev Tools seulement d'un compilateur C++). Le [projet v32tools](#le-méta-projet-v32tools) contient aussi un correctif qui compile les Dev Tools sans SDL2.

Les Dev Tools sont des programmes en ligne de commande et doivent être [dans votre `PATH`](#étape-5--tout-mettre-dans-votre-path). Les emplacements habituels sont `/usr/local/Vircon32/DevTools` et `/usr/local/Vircon32/Emulator` sous Linux et macOS, et `C:\Program Files\Vircon32\DevTools` et `...\Emulator` sous Windows. Le programme de l'émulateur s'appelle `Vircon32` et son paquet inclut le BIOS, `StandardBios.v32`.

**Lancer une cartouche.** Démarrez l'émulateur, choisissez *Cartridge, Load cartridge...* (Ctrl+L), puis *Console, Power ON* (Ctrl+P), ou passez le fichier sur la ligne de commande : `Vircon32 game.v32`. Par défaut, seule la manette 1 est configurée, sur le clavier : les flèches pour la croix directionnelle, Z et X pour B et A, A et S pour Y et X, Q et W pour L et R, Entrée pour Start.

## Étape 2 : v32cc

`v32cc` est hébergé sur [github.com/wedge1020/v32cc](https://github.com/wedge1020/v32cc). C'est un programme C sans dépendances, qui produit un seul programme, `v32cc`, plus les archives de la bibliothèque C que lie `--hosted` ([chapitre 15](15-the-c-library.fr.md)). Il y a trois façons de l'obtenir.

### Option A : un zip de version

Le processus de publication du projet produit un zip par système, nommé `v32cc-<version>-<os>-<arch>.zip` : Windows (x86_64, arm64), macOS (x86_64, arm64), Linux (x86_64, arm64, Raspberry Pi) et, quand ces compilations facultatives réussissent, OpenBSD et Haiku, avec un `SHA256SUMS.txt` pour les vérifier. Prenez le zip correspondant à votre système sur la [page des versions](https://github.com/wedge1020/v32cc/releases) ; si elle n'en propose encore aucun, utilisez l'option B ou C.

Chaque zip se décompresse directement dans votre dossier `v32tools`, celui qui contient les DevTools d'origine, et tout ce qu'il ajoute porte le nom de v32cc, de sorte qu'il cohabite avec les autres outils communautaires sans y toucher :

```text
v32tools/
    v32cc[.exe]
    include/v32cc/          headers: freestanding (stdint.h, ...), hosted/ (the C library), vircon32/ (the stock headers)
    library/v32cc/          libc.v32a  libc-std.v32a  libc-v32nix.v32a  libc-v32nix-std.v32a
    docs/v32cc/             the README, docs/*.md, and the man pages under man/man1 and man/man3
```

```sh
sudo mkdir -p /usr/local/Vircon32/v32tools
sudo unzip v32cc-<version>-linux-x86_64.zip -d /usr/local/Vircon32/v32tools
```

Sous Windows, décompressez dans `C:\Program Files\Vircon32\v32tools` (un shell avec élévation de privilèges, ou l'Explorateur, est nécessaire pour y écrire). Mettez ensuite le dossier dans votre `PATH` ([Étape 5](#étape-5--tout-mettre-dans-votre-path)). Sous macOS, un programme téléchargé peut être refusé la première fois ; `xattr -d com.apple.quarantine v32cc` supprime l'indicateur.

Les zips des autres outils communautaires (v32as, v32opt, v32lua, v32cxx) utilisent la même organisation, si bien qu'en les décompressant tous dans un même dossier `v32tools`, vous n'avez qu'un dossier à mettre dans votre `PATH`.

### Option B : compiler à partir des sources avec make

```sh
git clone https://github.com/wedge1020/v32cc
cd v32cc
make                  # bin/v32cc et la bibliothèque C, bin/lib/libc*.v32a
make check            # l'autotest rapide (nécessite python3 ; ni console ni outils d'origine)
bin/v32cc --version
```

La compilation de l'outil et de ses quatre archives de bibliothèque a pris environ cinq secondes sur la machine utilisée pour cette série. `make` affiche chaque commande qu'il exécute ; les dernières lignes sont les archives de la bibliothèque, compilées par le compilateur que vous venez de produire :

```text
$ make
...
cc -O2 -ffunction-sections -fdata-sections -std=c99 -Wall -Wextra ... -o bin/v32cc build/obj/util.o ...
bin/v32cc -c --hosted --null 0 -w libc/arena.c -o build/libc/enhanced/arena.v32o
...
bin/v32cc --archive -o bin/lib/libc-v32nix-std.v32a build/libc/standard/arena.v32o ...
$ bin/v32cc --version
v32cc 20270101-release
Vircon32 C compiler
```

`bin/v32cc` fonctionne là où il se trouve : il trouve `inc/` et `bin/lib/` à côté de lui ([plus bas](#où-v32cc-trouve-ses-en-têtes-et-ses-bibliothèques)), si bien que vous pouvez l'utiliser depuis l'arborescence des sources sans rien installer. `make check` lance l'autotest du compilateur (les étapes, les diagnostics de l'édition de liens, les indications pour l'optimiseur, les marqueurs de débogage, les vérifications de compatibilité avec l'outil d'origine et les pages de manuel) et se termine par :

```text
...
ok    const object, scalars and a const initialized from one: --stock-mode
ok    stock syntax (L b = {...}): --stock-mode
ok    the same, v32cc run as `compile`
ok    const object as an array size is an error (default)
ok    const object as an array size is an error (--stock-mode)
--- all passed
```

Les cibles qui comptent pour un utilisateur (le commentaire d'en-tête du `Makefile` liste les autres) :

| Commande | Ce qu'elle fait |
|---|---|
| `make` | compile `bin/v32cc` et la bibliothèque C (`bin/lib/libc*.v32a` : quatre archives, console nue et v32nix, chacune en syntaxe étendue et `--standard`) |
| `make compiler` / `make libc` | seulement le compilateur / seulement les archives de la bibliothèque |
| `make check` | l'autotest rapide : nécessite `python3`, ni console ni outils d'origine |
| `make install` | **par utilisateur** : l'arborescence dans `~/.local/lib/v32cc` (`bin/v32cc`, `bin/lib/`, `inc/`), un lien `~/bin/v32cc` vers elle, les pages de manuel dans `~/.local/share/man` |
| `sudo make sysinstall` | **pour tout le système** : `/usr/local/bin/v32cc`, les en-têtes dans `/usr/local/Vircon32/v32tools/include/v32cc`, les bibliothèques dans `/usr/local/Vircon32/v32tools/library/v32cc`, les documents dans `/usr/local/share/doc/v32cc`, les pages de manuel dans `/usr/local/share/man` |
| `make uninstall` / `make sysuninstall` | supprime ce qu'a mis en place l'installation correspondante |
| `make man-install` | seulement les pages de manuel |
| `make test`, `make realcheck` | les suites de tests complètes ; elles nécessitent l'`assemble` d'origine, le `vrun` de v32sim, et pour `realcheck` une copie de travail de ComputerSoftware (voir le README) |
| `make clean` | supprime `build/` et `bin/` |

Les variables qui changent l'emplacement des fichiers, pour `install` et `sysinstall` :

| Variable | Valeur par défaut | Signification |
|---|---|---|
| `PREFIX` | `/usr/local` | la racine d'une installation système : le compilateur va dans `$(PREFIX)/bin` |
| `VROOT` | `$(PREFIX)/Vircon32/v32tools` | où vont `include/v32cc/` et `library/v32cc/` |
| `MANDIR` | `$(PREFIX)/share/man` | où vont les pages de manuel (`make install` utilise `~/.local/share/man`) |
| `DESTDIR` | vide | une racine de préparation placée devant chaque chemin installé, pour l'empaquetage |
| `DEST_LANG` | `en` | `en`, `es` ou `fr` : la langue des documents installés et des pages de manuel de la section 1, sous leurs noms habituels ([pages de manuel](#les-pages-de-manuel)) |

`make -n sysinstall PREFIX=/opt/v DESTDIR=/tmp/stage` montre ce que fait une installation préparée sans l'effectuer (les étapes de compilation, puis) :

```text
install -d "/tmp/stage/opt/v/bin" "/tmp/stage/opt/v/Vircon32/v32tools/include/v32cc" "/tmp/stage/opt/v/Vircon32/v32tools/library/v32cc" ...
install -m 755 bin/v32cc "/tmp/stage/opt/v/bin/v32cc"
cp -R inc/. "/tmp/stage/opt/v/Vircon32/v32tools/include/v32cc/"
install -m 644 bin/lib/libc.v32a bin/lib/libc-std.v32a bin/lib/libc-v32nix.v32a bin/lib/libc-v32nix-std.v32a "/tmp/stage/opt/v/Vircon32/v32tools/library/v32cc/"
...
```

> [!NOTE]
> Les répertoires des en-têtes et des bibliothèques sont compilés dans `v32cc` comme solution de repli (`/usr/local/Vircon32/v32tools/include/v32cc` et `.../library/v32cc`). Si vous changez `PREFIX` ou `VROOT`, le `Makefile` s'en aperçoit et recompile le compilateur, pour que la copie installée sache où elle se trouve. Il cherche toujours d'abord à côté de son propre exécutable.

### Option C : compiler à partir des sources avec CMake

CMake 3.13 ou plus récent compile le même programme et installe la même organisation. Compilez dans un répertoire à vous, **pas** dans `./build`, que le `Makefile` utilise pour ses objets :

```sh
cmake -S . -B build-cmake
cmake --build build-cmake
sudo cmake --install build-cmake          # --prefix DIR ou -DCMAKE_INSTALL_PREFIX=DIR pour choisir l'emplacement
```

La configuration et la compilation prennent quelques secondes. Installé dans un préfixe temporaire (`cmake --install build-cmake --prefix /tmp/prefix`), cela donne cette arborescence (documents abrégés) :

```text
/tmp/prefix/bin/v32cc
/tmp/prefix/Vircon32/v32tools/include/v32cc/        float.h stdint.h ... hosted/ vircon32/  (video.h input.h audio.h ...)
/tmp/prefix/Vircon32/v32tools/library/v32cc/        libc.v32a libc-std.v32a libc-v32nix.v32a libc-v32nix-std.v32a
/tmp/prefix/share/man/man1/                         v32cc.1 v32cc1.1 v32cpp.1 v32ld.1
/tmp/prefix/share/man/man3/                         v32cc-libc.3 v32term.3 vircon32-video.3 ...
/tmp/prefix/share/man/es/man1/, fr/man1/            the Spanish and French pages
/tmp/prefix/share/doc/v32cc/                        README, USAGE (en, es, fr), design notes
```

C'est l'organisation de `make sysinstall`, à une différence près : CMake installe les pages de manuel espagnoles et françaises *à côté* des pages anglaises, dans `share/man/es` et `share/man/fr`, où `man` les choisit selon votre langue, tandis que `make sysinstall DEST_LANG=es` remplace les pages anglaises sous les noms habituels. `cmake --build build-cmake --target uninstall` supprime ce qui a été installé, et `ctest --test-dir build-cmake` lance les vérifications.

Le compilateur installé de cette façon trouve ses en-têtes tout seul ; `-MD` montre ceux qu'il a lus :

```sh
$ /tmp/prefix/bin/v32cc -MD t.c -o t.asm && cat t.d
t.asm: t.c /tmp/prefix/Vircon32/v32tools/include/v32cc/vircon32/video.h \
  /tmp/prefix/Vircon32/v32tools/include/v32cc/vircon32/time.h
```

### Windows : compiler avec MSYS2 et MinGW

Visual C++ n'est pas pris en charge : v32cc a besoin d'une chaîne d'outils de style GCC ou Clang avec `<unistd.h>`, et CMake s'arrête avec une erreur qui le dit. Compilez avec MinGW-w64 de [MSYS2](https://www.msys2.org/), l'environnement qu'utilisent les outils officiels et les autres outils communautaires. Dans un shell MSYS2 UCRT64 :

```sh
pacman -S --needed git make mingw-w64-ucrt-x86_64-gcc mingw-w64-ucrt-x86_64-cmake
git clone https://github.com/wedge1020/v32cc && cd v32cc
cmake -S . -B build-cmake -G "MSYS Makefiles"
cmake --build build-cmake
cmake --install build-cmake
```

La compilation CMake est celle qui est faite pour Windows : par défaut, elle installe `v32cc.exe` dans `C:\Program Files\Vircon32\v32tools`, avec `include\v32cc\`, `library\v32cc\` et `docs\v32cc\` en dessous, exactement l'organisation du zip de version ; et elle lie l'environnement d'exécution MinGW de façon statique, si bien que le `.exe` installé n'a besoin d'aucune DLL. Passez `-DCMAKE_INSTALL_PREFIX=...` pour installer ailleurs. Le chemin le plus simple sous Windows reste le zip de version ([option A](#option-a--un-zip-de-version)).

### Où v32cc trouve ses en-têtes et ses bibliothèques

v32cc n'a besoin d'aucune variable d'environnement ni d'aucune option pour trouver ses fichiers : il cherche à côté de son propre exécutable (après avoir suivi les liens symboliques), puis dans les répertoires compilés en dur lors de sa compilation. Par rapport au répertoire `<dir>` qui contient l'exécutable :

| Recherché | dans, dans cet ordre |
|---|---|
| les en-têtes | `<dir>/inc`, `<dir>/../inc`, le répertoire d'inclusion compilé en dur, `<dir>/../Vircon32/v32tools/include/v32cc`, `<dir>/include/v32cc` |
| la même chose, avec `--hosted` | chacun de ceux-ci suivi de `/hosted` (les en-têtes de la bibliothèque C, recherchés en premier) |
| la même chose, sauf avec `--freestanding` | chacun de ceux-ci suivi de `/vircon32` (les en-têtes d'origine) |
| les archives de bibliothèque (`--hosted`) | `<dir>/lib`, `<dir>/../lib`, le répertoire de bibliothèques compilé en dur, `<dir>/../Vircon32/v32tools/library/v32cc`, `<dir>/library/v32cc` |

Voici les organisations que produisent les trois façons d'installer, et toutes fonctionnent :

| Organisation | Compilateur | En-têtes | Bibliothèque |
|---|---|---|---|
| dans l'arborescence des sources (`make`) | `bin/v32cc` | `inc/` | `bin/lib/` |
| `make install` | `~/.local/lib/v32cc/bin/v32cc`, lié depuis `~/bin/v32cc` | `~/.local/lib/v32cc/inc/` | `~/.local/lib/v32cc/bin/lib/` |
| `make sysinstall`, `cmake --install` (Unix) | `/usr/local/bin/v32cc` | `/usr/local/Vircon32/v32tools/include/v32cc/` | `/usr/local/Vircon32/v32tools/library/v32cc/` |
| zip de version, installation CMake sous Windows | `v32tools/v32cc[.exe]` | `v32tools/include/v32cc/` | `v32tools/library/v32cc/` |

Sur la ligne de commande, `-I dir` ajoute un répertoire **en tête** du chemin des en-têtes, et `--nostdinc` supprime toute la liste (en-têtes d'origine compris, si bien qu'un programme qui inclut `video.h` ne compile plus). `--freestanding` n'écarte que les en-têtes d'origine `vircon32/` et ceux de la bibliothèque C. Les en-têtes d'origine sont dans le chemin par défaut, c'est pourquoi `#include "video.h"` fonctionne comme avec le compilateur d'origine.

Pour voir ce qui a effectivement été lu, demandez un fichier de dépendances : `-MD` écrit une règle Make qui liste chaque en-tête ouvert par la compilation (et `-MMD` omet ceux du compilateur lui-même) :

```sh
$ v32cc -MD game.c -o obj/game.asm && cat obj/game.d
obj/game.asm: game.c /usr/local/Vircon32/v32tools/include/v32cc/vircon32/video.h \
  /usr/local/Vircon32/v32tools/include/v32cc/vircon32/time.h
```

> [!NOTE]
> L'option `-v` se contente de nommer chaque fichier source au moment où il est compilé (`compiling game.c`) ; elle ne liste pas les répertoires d'en-têtes. Utilisez `-MD` pour cela.

Les fichiers doivent rester ensemble. Si vous ne copiez que le binaire `v32cc` ailleurs, il ne trouve plus rien :

```sh
$ cp bin/v32cc /tmp/moved/ && /tmp/moved/v32cc game.c -o game.asm
game.c:1:10: fatal error: cannot open include file "video.h"
v32cc: error: compilation terminated
```

Copiez plutôt le dossier entier (le binaire avec ses `inc/` et `lib/`, ou `include/v32cc/` et `library/v32cc/`), ou installez-le.

## Étape 3 : l'assembleur

`v32cc` écrit de l'assembleur, il vous faut donc un assembleur. Il y en a deux, et le choix se fait par une option, une fois pour toutes.

| | v32as (par défaut) | l'`assemble` d'origine |
|---|---|---|
| Provenance | communauté, [github.com/wedge1020/v32as](https://github.com/wedge1020/v32as) | les DevTools officiels |
| Option de v32cc | aucune | `--standard` |
| Syntaxe de l'assembleur | **étendue** : étiquettes `.local`, opérandes `label+N` | **standard** : uniquement ce que lit `assemble` |
| Résultat | le même programme : pour le même C, le `.vbin` des deux est identique octet pour octet | |

**v32as** (par défaut) est l'assembleur dont traite la [série v32as](../v32as/README.fr.md), et c'est celui qu'utilise cette série. Remplaçant direct d'`assemble`, il lit aussi ce qu'utilise la sortie par défaut de v32cc, et il peut écrire la table de débogage `-g` pour `v32sim`. Installez-le à partir de son zip de version, qui se décompresse dans le même dossier `v32tools`, ou compilez-le. C'est un programme C dont l'analyseur lexical et l'analyseur syntaxique sont générés par `flex` et `bison`, si bien qu'une compilation à partir des sources nécessite ces deux outils :

```sh
git clone https://github.com/wedge1020/v32as
cd v32as
make                  # bin/v32as et l'éditeur de liens bin/v32asld
make install          # ~/bin, les bibliothèques de macros dans ~/share/v32as/lib, les pages de manuel dans ~/man
# ou :  sudo make sysinstall    # comme make install PREFIX=/usr/local
```

`make install` accepte `PREFIX`, `DESTDIR` et `DEST_LANG` comme celui de v32cc, et `make uninstall` l'annule ; une compilation CMake fonctionne aussi. La [série sur l'assembleur](../v32as/02-installing.fr.md#étape-2--v32as) passe en revue les options, les paquets Linux et macOS nécessaires à la compilation et les étapes MSYS2 ; rien de tout cela n'est propre à v32cc.

**L'`assemble` d'origine** exige la syntaxe d'origine, qui est un langage plus restreint : sans `--standard`, il s'arrête à la première construction étendue. Demandez-la à v32cc :

```sh
v32cc --standard game.c -o game.asm        # ou --asm-syntax=standard
assemble game.asm -o game.vbin
```

Les scripts de compilation générés suivent la même règle, et c'est ici que le choix est fait pour eux. Le script lance `v32as` sauf indication contraire :

- **`--assembler=CMD`** nomme l'assembleur que lancent les scripts, tout comme la variable d'environnement **`V32CC_ASSEMBLER`** (l'option l'emporte). La valeur par défaut est `v32as`. Le nom est inscrit dans `Make.sh` et `Make.bat` comme programme à rechercher et à appeler.
- **`--standard`** est inscrit dans la ligne de compilation du script, et décide de la syntaxe dans laquelle l'assembleur est écrit. Avec l'assembleur par défaut, le script lance alors `v32as -c --standard`, si bien que `v32as` lui-même vérifie que seule la syntaxe d'origine est utilisée.

Les deux sont indépendantes, et il vous faut les deux pour utiliser l'assembleur d'origine : `--assembler=assemble --standard`. Avec `--assembler=assemble` seul, le script lancerait `assemble` sur de la syntaxe étendue et échouerait, c'est pourquoi v32cc avertit quand il écrit le script (`$V32CC_ASSEMBLER` réglé sur `assemble` fait de même) :

```text
v32cc: warning: the build scripts use the stock assembler 'assemble', which does not read the enhanced assembly syntax v32cc writes by default: add --standard (or use v32as) [-Wbuild-script]
```

Avec les deux options, il reste silencieux ([Dépannage](#dépannage)) :

```sh
$ v32cc --standard game.c -o obj/game.asm --rom-xml obj/game.xml --assembler=assemble
$ grep -n 'assemble\|game\.c' Make.sh
23:need_tool assemble
47:"$V32CC" --standard game.c -o obj/game.asm --rom-xml obj/game.xml --no-build-scripts || abort_build
55:assemble  obj/game.asm -o obj/game.vbin || abort_build
57:    assemble  obj/gameOpt.asm -o obj/gameOpt.vbin || { echo "warning: the optimized code did not assemble -- skipping the optimized (Opt) build"; HAVE_OPT=0; }
```

Le chapitre [4](04-the-build-pipeline.fr.md) parcourt `Make.sh` ligne par ligne, et explique ce que fait le jumeau optimisé avec chaque assembleur.

## Étape 4 : les outils facultatifs

**v32sim, le simulateur et débogueur** ([github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim)). Un modèle de la machine en mode texte qui exécute une cartouche sans fenêtre, peut avancer pas à pas, poser des points d'arrêt (sur des lignes C, quand vous compilez avec `-g`), appuyer sur des boutons depuis un script et prendre des **captures d'écran**. Toutes les captures d'écran de cette série ont été faites avec lui. Il s'exécute sans affichage (`-r -x --max-frames=N`) avec des entrées de manette scriptées et des captures d'écran, et c'est ainsi que cette série vérifie que ses programmes font ce que dit le texte. Compilez-le avec `make` et installez-le avec `make install` ou `sudo make sysinstall` ; la [série sur l'assembleur](../v32as/02-installing.fr.md#étape-3--outils-facultatifs) donne les détails. Pour le BIOS, sans option, il cherche dans `$V32BIOS`, puis dans `/usr/local/Vircon32/Emulator/Bios/StandardBios.v32` (là où le paquet officiel de l'émulateur le place), puis il utilise son propre BIOS minimal intégré.

**v32opt, l'optimiseur d'assembleur** ([github.com/wedge1020/v32opt](https://github.com/wedge1020/v32opt)). Le `Make.sh` généré l'utilise automatiquement quand il est dans votre `PATH`, en construisant un jumeau optimisé de la cartouche à côté de la version normale ; sans lui, une note le signale et seule la cartouche normale est construite :

```text
note: v32opt not used -- skipping the optimized (Opt) build
```

Compilez-le de la même façon (`make`, `make install`), ou prenez son zip de version. Le chapitre [18](18-advanced-features.fr.md) indique quand lui faire confiance.

**MEDIAtoVIRCON, le convertisseur de médias** ([github.com/wedge1020/MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON)). Un compagnon communautaire de `png2vircon` et `wav2vircon` pour d'autres formats : JPEG, GIF, BMP, TGA, WebP et d'autres vers `.vtex`, MP3, Ogg, FLAC et d'autres vers `.vsnd`. Les scripts de compilation générés l'appellent pour ces fichiers ([chapitre 4](04-the-build-pipeline.fr.md#autres-formats-de-médias--mediatovircon)). Il nécessite un compilateur C, `pkg-config` et FFmpeg 5.1 ou plus récent avec ses fichiers de développement ; sous Debian et Ubuntu : `sudo apt install build-essential pkg-config libavformat-dev libavcodec-dev libswscale-dev libswresample-dev libavutil-dev` (son README liste les paquets pour les autres systèmes, et une compilation CMake).

```sh
git clone https://github.com/wedge1020/MEDIAtoVIRCON
cd MEDIAtoVIRCON
make                        # écrit bin/MEDIAtoVIRCON (BSD : gmake)
make install                # ~/bin ;  ou :  sudo make sysinstall   (/usr/local)
```

Les ressources de cette série sont toutes en PNG et WAV, vous pouvez donc vous en passer.

Les autres outils de la famille sont [v32lua](../v32lua/README.fr.md) et [v32cxx](../v32cxx/README.fr.md) ; vous n'en avez pas besoin pour cette série, même si v32cxx écrit du C que v32cc compile.

### Le méta-projet v32tools

Compiler et installer sept ou huit outils un par un devient fastidieux. **v32tools** (`github.com/wedge1020/v32tools`) est un méta-dépôt qui fait tout cela ensemble. Il ne contient pas le code des outils : il **les récupère** dans `tools/` (sous forme de sous-modules git là où v32tools les enregistre, de simples clones sinon), et vous donne un seul endroit pour compiler, tester, installer et désinstaller n'importe quelle sélection d'entre eux, sous Linux, BSD, macOS et Windows (MSYS2/MinGW), via un `Makefile` ou CMake. Les outils qu'il connaît sont listés dans un manifeste unique, `tools.list`, dans l'ordre de compilation :

| Outil | Description | Nécessite, pour compiler |
|---|---|---|
| `v32as` | assembleur et éditeur de liens | compilateur C, flex, bison |
| `v32opt` | optimiseur d'assembleur | compilateur C |
| `v32sim` | débogueur et simulateur en mode texte | compilateur C, flex, bison, readline |
| `v32cc` | compilateur C et bibliothèque C | compilateur C |
| `v32lua` | traducteur pour un sous-ensemble de Lua | compilateur C |
| `v32cxx` | transpileur pour un sous-ensemble de C++ (`v32c++`, `v32c`) | compilateur C |
| `v32io` | les bibliothèques v32io / v32dev, manuels, démos | rien |
| `MEDIAtoVIRCON` | convertisseur de médias (images et sons vers `.vtex` / `.vsnd`) | compilateur C, pkg-config, FFmpeg |

Une session typique, tirée du README du projet :

```sh
git clone <the v32tools repository> v32tools && cd v32tools
make bootstrap            # récupère chaque outil de tools.list : git submodule init, ou git clone
make doctor               # que manque-t-il sur cette machine ?
make build                # tout compiler
make test                 # lancer les cibles de test propres aux outils
make install              # installation par utilisateur  (~/bin, ...)
sudo make sysinstall      # ou pour tout le système (/usr/local)
```

`make doctor` est la première étape utile : il indique quels programmes de l'hôte (`cc`, `make`, `cmake`, `git`, `bison`, `flex`, `m4`, `python3`, `unzip`) existent et, pour chaque outil, ce qui manque. Si votre machine n'a pas `flex`, v32tools compile la copie qu'il embarque (ce qui nécessite `m4`) sans toucher au système. Les outils se sélectionnent par leur nom :

```sh
make build TOOLS="v32as v32opt v32cc v32sim"      # seulement ceux-ci
make v32cc                                          # un seul outil
make v32cc-sysinstall                               # une seule étape d'un seul outil
make build SKIP=v32io                               # tous sauf un
cmake -S . -B build && cmake --build build --target v32t-build      # la même chose avec CMake
```

Les étapes sont `build`, `test`, `clean`, `install` (par utilisateur), `uninstall`, `sysinstall` (pour tout le système, `/usr/local` sauf si `PREFIX` dit autre chose) et `sysuninstall`. `PREFIX`, `DESTDIR`, `DEST_LANG` et consorts parviennent à chaque outil via l'environnement. Chaque outil garde son propre système de compilation ; v32tools se contente de les piloter, un par un, dans l'ordre de `tools.list`, en s'arrêtant au premier échec (`make -k` continue). Les documents propres au méta-projet font référence : `docs/USAGE.md` (chaque cible et chaque variable, et où s'installe chaque outil), `docs/PLATFORMS.md` (les prérequis par système) et `docs/DESIGN.md`.

Il contient aussi un correctif, `patches/devtools-no-sdl2.diff`, qui compile les DevTools officiels sans la dépendance à SDL2 (seul `wav2vircon` s'en servait réellement), si bien que chaque outil officiel se compile avec un compilateur C++17, CMake et libpng.

> [!TIP]
> Si vous voulez toute la chaîne d'outils avec le moins de tracas possible, c'est la voie à suivre : `make doctor`, `make build`, `sudo make sysinstall`, et la seule entrée de `PATH` dont vous avez ensuite besoin est celle des DevTools officiels.

## Étape 5 : tout mettre dans votre PATH

Un programme est trouvé quand son dossier est dans votre `PATH`. Il vous faut les dossiers qui contiennent `v32cc`, `v32as`, les Dev Tools (`packrom`, `png2vircon`, `wav2vircon`, et `assemble` si vous l'utilisez) et éventuellement le reste. Une installation système (`sysinstall`) place les programmes dans `/usr/local/bin`, qui est déjà dans le `PATH` ; un `make install` par utilisateur les lie depuis `~/bin`, que beaucoup de systèmes ajoutent au `PATH` quand le dossier existe.

**Linux et macOS.** Ajoutez une ligne au fichier de démarrage de votre shell (`~/.bashrc` ou `~/.profile` pour bash, `~/.zshrc` pour zsh, le shell par défaut sous macOS) et ouvrez un nouveau terminal :

```sh
export PATH="$PATH:/usr/local/Vircon32/DevTools:/usr/local/Vircon32/v32tools"
```

Utilisez les dossiers où vous avez réellement placé les choses.

**Windows.** *Démarrer*, recherchez *Modifier les variables d'environnement système*, *Variables d'environnement*, sélectionnez `Path` sous *Variables utilisateur*, *Modifier*, *Nouveau*, et ajoutez `C:\Program Files\Vircon32\DevTools` et `C:\Program Files\Vircon32\v32tools`. Ouvrez ensuite un **nouveau** terminal : les programmes en cours d'exécution ne voient pas le changement. Pour une seule session, dans l'invite de commandes : `set PATH=%PATH%;C:\Program Files\Vircon32\v32tools`.

> [!TIP]
> Préférez la boîte de dialogue à `setx PATH ...` : `setx` peut tronquer silencieusement un long `PATH`.

> [!NOTE]
> Une entrée de `PATH` manquante est la raison la plus fréquente de l'échec d'une première compilation. Les scripts de compilation vérifient chaque outil avant de commencer et disent lequel manque ([Dépannage](#dépannage)).

## Les pages de manuel

Chaque option de v32cc figure dans sa page de manuel, qui est la référence à partir de laquelle enseigne cette série. Les pages sont installées avec l'outil (`make install`, `make sysinstall`, `cmake --install`), et voici ce qui est installé :

| Pages | Section | Contenu |
|---|---|---|
| `v32cc`, `v32cpp`, `v32cc1`, `v32ld` | 1 | le compilateur, et ses trois étapes en tant que programmes séparés |
| `v32cc-libc`, `v32term`, `v32card`, `v32-stdio`, `v32-curses`, `v32-heap`, `v32-arena`, `v32-main`, `v32-yield` | 3 | la bibliothèque C |
| `vircon32-video`, `-audio`, `-input`, `-time`, `-memcard`, `-misc`, `-math`, `-string` | 3 | les en-têtes d'origine, fonction par fonction |

Pour en lire une sans installer, depuis l'arborescence des sources ou depuis un zip de version décompressé :

```sh
man -l man/man1/v32cc.1                       # dans l'arborescence des sources
man -l docs/v32cc/man/man1/v32cc.1            # dans un zip de version décompressé (sous v32tools/)
```

Pour les lire par leur nom, mettez le dossier dans votre `MANPATH` ; pour un zip, c'est le dossier qui contient `man1` et `man3` :

```sh
export MANPATH="$MANPATH:/usr/local/Vircon32/v32tools/docs/v32cc/man"
man v32cc
man vircon32-video            # select_texture, define_region, draw_region_at, print_at, ...
```

(Quand `MANPATH` est vide, `man` n'utilise que vos propres dossiers ; terminez-le par deux-points, `MANPATH="/your/folder:"`, pour conserver aussi les pages du système.)

**Espagnol et français.** Les pages de la section 1, le README et le guide de l'utilisateur (`docs/USAGE.md`) existent aussi en espagnol et en français, dans `man/es/man1` et `man/fr/man1` de l'arborescence des sources et dans les dossiers `es/` et `fr/` d'un zip de version. Lisez-en une avec `man -l man/fr/man1/v32cc.1`, ou installez-les sous les noms habituels avec `DEST_LANG` :

```sh
sudo make sysinstall DEST_LANG=es            # les pages et documents espagnols remplacent les anglais
sudo make sysinstall DEST_LANG=fr
```

Une installation CMake les place plutôt dans `share/man/es` et `share/man/fr`, à côté des pages anglaises. Les pages de la bibliothèque (section 3) et les documents de conception n'existent qu'en anglais, si bien que tout ce qui n'a pas de traduction est installé en anglais.

## Vérifiez votre installation

Lancez ces commandes dans un **nouveau** terminal. Chaque vérification doit réussir.

1. **v32cc fonctionne.**

   ```sh
   $ v32cc --version
   v32cc 20270101-release
   Vircon32 C compiler
   ```

   Votre version peut être plus récente que la `20261224-dev` décrite par cette série.

2. **L'assembleur fonctionne.**

   ```sh
   $ v32as --version
   v32as 20270101-release
   ```

   Avec l'assembleur d'origine à la place, `assemble --version` affiche `assemble v26.11.05`.

3. **L'empaqueteur et les convertisseurs sont dans le PATH.**

   ```sh
   # Linux, macOS
   for t in v32cc v32as packrom png2vircon wav2vircon assemble v32opt v32sim; do
       command -v $t >/dev/null && echo "ok       $t" || echo "MISSING  $t"
   done
   ```

   ```bat
   rem Windows
   where v32cc v32as packrom png2vircon wav2vircon
   ```

   ```text
   ok       v32cc
   ok       v32as
   ok       packrom
   ok       png2vircon
   ok       wav2vircon
   ok       assemble
   ok       v32opt
   ok       v32sim
   ```

   `v32cc`, `v32as` (ou `assemble`), `packrom`, `png2vircon` et `wav2vircon` sont obligatoires ; `v32opt` et `v32sim` sont facultatifs. Les outils officiels indiquent leur version :

   ```sh
   $ packrom --version
   packrom v26.11.05
   Vircon32 ROM packer by Javier Carracedo
   $ png2vircon --version
   png2vircon v26.11.05
   Vircon32 PNG file importer by Javier Carracedo
   ```

4. **Les en-têtes sont trouvés.** Dans un dossier de test vide, écrivez un programme de 10 lignes, `check.c` :

   ```c
   #include "video.h"
   #include "time.h"
   int main( void )
   {
       while( 1 ) {
           clear_screen( color_blue );
           print_at( 100, 100, "v32cc works" );
           end_frame();
       }
   }
   ```

   ```sh
   $ v32cc check.c -o obj/check.asm && echo compiled
   compiled
   ```

   `compiled`, et rien d'autre, quand tout va bien. `cannot open include file "video.h"` signifie que v32cc ne trouve pas ses en-têtes ([plus haut](#où-v32cc-trouve-ses-en-têtes-et-ses-bibliothèques)).

5. **Toute la chaîne fonctionne.** Ajoutez `--rom-xml`, qui écrit aussi les scripts de compilation, et lancez le script :

   ```sh
   $ v32cc check.c -o obj/check.asm --rom-xml obj/check.xml
   $ ls
   Make.bat  Make.sh  check.c  obj
   $ ./Make.sh

   Compile the C code
   --------------------------

   Assemble the ASM code
   --------------------------

   Pack the ROM
   --------------------------

   BUILD SUCCESSFUL
   $ ls -l bin
   -rw-r--r-- 1 me me 828 Dec  5 11:55 check.v32
   -rw-r--r-- 1 me me 636 Dec  5 11:55 checkOpt.v32
   ```

   `bin/check.v32` est la cartouche. `bin/checkOpt.v32` est son jumeau optimisé, qui n'apparaît que lorsque `v32opt` est dans le `PATH`. La définition de ROM à partir de laquelle le script a empaqueté, `obj/check.xml`, est celle qu'a écrite le compilateur (un programme sans `#texture` ni `#sound` a des listes vides, mais `packrom` exige qu'elles soient présentes) :

   ```xml
   <?xml version="1.0" encoding="UTF-8" standalone="no" ?>
   <rom-definition version="1.0">
       <rom type="cartridge" title="check" version="1.0" />
       <binary path="check.vbin" />
       <textures>
       </textures>
       <sounds>
       </sounds>
   </rom-definition>
   ```

6. **Elle s'exécute.** Chargez `bin/check.v32` dans l'émulateur (`Vircon32 bin/check.v32`) : après le logo du BIOS, un écran bleu avec le texte en haut à gauche. Sans fenêtre, v32sim l'exécute sans affichage et écrit une capture d'écran de la 30e trame de la cartouche (`--max-frames` compte depuis la mise sous tension, logo du BIOS compris, et `-B` désigne le BIOS) :

   ```sh
   $ BIOS=/usr/local/Vircon32/Emulator/Bios/StandardBios.v32
   $ v32sim -B $BIOS --fast -q -r -x --max-frames=400 --screenshot-at=30 --screenshot-file=shot-%d.png bin/check.v32 </dev/null
   [screenshot] frame 30: wrote shot-30.png
   ```

   ![La cartouche de test : un écran bleu avec le texte v32cc works près du coin supérieur gauche](images/ch02-verify.png)

Si les six vérifications réussissent, la chaîne d'outils est complète. C'est au chapitre [3](03-hello-world.fr.md) que vous construirez délibérément un premier programme, un outil à la fois.

## Dépannage

Chaque message ci-dessous a été provoqué exprès et copié depuis une exécution réelle.

| Symptôme | Cause et solution |
|---|---|
| `v32cc: command not found` | Le dossier qui le contient n'est pas dans le `PATH`, ou le terminal a été ouvert avant votre modification. Ouvrez un nouveau terminal ; vérifiez avec `echo $PATH` (`echo %PATH%` sous Windows). |
| `ERROR: v32as is needed to build, but was not found in PATH`, puis `BUILD FAILED` | `Make.sh` vérifie d'abord ses outils : `v32cc`, l'assembleur, `packrom`, et un convertisseur quand le programme a des textures ou des sons (`png2vircon` / `wav2vircon`, avec MEDIAtoVIRCON comme remplaçant). Celui qui est nommé manque ou n'est pas dans le `PATH` ([Étape 5](#étape-5--tout-mettre-dans-votre-path)). Le même message nomme `png2vircon` ou `packrom` quand ce sont eux qui manquent. |
| `ERROR: nosuchasm is needed to build, ...` | L'assembleur nommé par `--assembler` ou par `$V32CC_ASSEMBLER` n'est pas installé ([Étape 3](#étape-3--lassembleur)). Supprimez la variable pour revenir à `v32as`. |
| `note: v32opt not used -- skipping the optimized (Opt) build` | Ce n'est pas une erreur : `v32opt` est facultatif, et seul `bin/NAME.v32` est construit. Installez-le ([Étape 4](#étape-4--les-outils-facultatifs)) pour obtenir aussi `bin/NAMEOpt.v32`. |
| `obj/t.asm:12: lexer error: character '.' is not a valid identifier start`, `assemble: error: assembly terminated` | L'`assemble` d'origine a rencontré de la syntaxe étendue (une étiquette `.local`). Compilez avec `--standard`, ou assemblez avec `v32as` ([Étape 3](#étape-3--lassembleur)). |
| `warning: the build scripts use the stock assembler 'assemble', which does not read the enhanced assembly syntax ... [-Wbuild-script]`, et la même erreur d'analyse lexicale de `Make.sh` si vous l'ignorez | `--assembler` ne change que le programme que lance le script ; la syntaxe est un choix séparé. Donnez les deux : `--assembler=assemble --standard`. |
| `h.c:1:10: fatal error: cannot open include file "nothere.h"`, `v32cc: error: compilation terminated` | Le fichier inclus n'est pas dans le chemin de recherche. Pour vos propres en-têtes, ajoutez-y le dossier avec `-I dir` (ou incluez avec un chemin relatif au fichier, `"inc/mine.h"`). Sans `-I`, `"mine.h"` est cherché à côté du fichier qui l'inclut, puis dans les répertoires propres au compilateur. |
| le même message pour un en-tête d'origine (`video.h`) | v32cc ne trouve pas ses propres en-têtes. Soit `--nostdinc` ou `--freestanding` figure dans la commande, soit le binaire a été déplacé loin de son dossier `inc/` (ou `include/v32cc/`). Supprimez l'option, ou copiez le dossier entier, ou installez ([où v32cc trouve ses en-têtes](#où-v32cc-trouve-ses-en-têtes-et-ses-bibliothèques)). |
| `v32cc: error: --hosted needs libc.v32a in lib/ or library/v32cc/ next to the compiler (in the source tree: `make libc`)` | Les archives de la bibliothèque C manquent. Un simple `make` les construit ; une copie du seul binaire ne les a pas. Gardez `lib/` (ou `library/v32cc/`) à côté du compilateur. |
| `v32cc: error: cannot open input file "check.c"` depuis `Make.sh` | Le script a été lancé depuis un autre dossier. Lancez-le depuis son propre répertoire (faites d'abord un `cd`) : les chemins qu'il contient sont relatifs. |
| `png2vircon: error: cannot open input file "nofile.png"` | Le chemin d'un `#texture` est cherché par rapport au fichier qui le nomme, puis dans les répertoires `-I`, et l'image ne s'y trouve pas. Corrigez le chemin. v32cc ne vérifie l'image que lorsque le script lance le convertisseur. |
| `Permission denied` en lançant `./Make.sh` | Le bit d'exécution a été perdu (un zip, un autre système de fichiers). Lancez `chmod +x Make.sh`, ou `bash Make.sh`. |
| `ex.c:5:19: fatal error: character '?' is not a valid identifier start`, puis `compile: error: compilation terminated` | Le message est celui du `compile` **d'origine**, pas de v32cc : vous l'avez lancé, ou un script l'a fait, sur un programme qui utilise du C standard (ici `?:`). Utilisez `v32cc`, ou faites de v32cc le `compile` de votre `PATH` ([chapitre 16](16-replacing-the-stock-compiler.fr.md)). |
| `ex3.c:1:9: error: in this compiler, function "main" cannot return any value` | Même cause : le compilateur d'origine veut `void main`. v32cc accepte `int main`. |
| `warning: 'long long' is a 32-bit word on Vircon32 [-Wlong-long]` | Un avertissement, pas une erreur : `long long` fait 32 bits ici. Utilisez `int`, ou faites-le taire avec `-Wno-long-long` une fois que vous savez ce que vous faites ([chapitre 5](05-c-on-vircon32.fr.md)). |
| `make` échoue en compilant v32cc | Il vous faut un compilateur C99 et GNU `make` (sur les BSD, `gmake`). `flex` et `bison` ne sont pas nécessaires. |
| CMake s'arrête avec un message à propos de `<unistd.h>` ou de MSVC | Visual C++ n'est pas pris en charge : utilisez MinGW-w64 de MSYS2 ([plus haut](#windows--compiler-avec-msys2-et-mingw)). |
| L'émulateur ne parvient pas à charger la cartouche ou le BIOS | Passez un `.v32` (pas un `.vbin` ni un `.asm`), et vérifiez que le réglage du BIOS de l'émulateur pointe vers `StandardBios.v32`. |

Si vous rencontrez un problème que ce tableau ne couvre pas, relancez la commande en échec avec `-v` (qui nomme chaque fichier au moment où il est compilé), et ouvrez un ticket sur le [dépôt v32cc](https://github.com/wedge1020/v32cc/issues) avec la sortie et le plus petit programme qui reproduit le problème.

---

← [1. Introduction](01-introduction.fr.md) · [Index](README.fr.md) · [3. Hello, world](03-hello-world.fr.md) →
