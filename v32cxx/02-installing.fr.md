[English](02-installing.md) | [Español](02-installing.es.md) | **Français**

# 2. Installation

Ce chapitre installe une chaîne d'outils fonctionnelle sur votre ordinateur : les Dev Tools et l'émulateur officiels de Vircon32, `v32cxx` lui-même (`v32c++` et `v32c`), et les compléments optionnels. Il se termine par une liste de vérification qui prouve que tout est en place, et par une section de dépannage.

Vous n'avez rien à installer pour essayer la série : l'IDE à l'adresse [wedge1020.github.io/v32ref/v32cxx](https://wedge1020.github.io/v32ref/v32cxx/) contient les outils, et [Suivre les tutoriels dans l'IDE de v32emu](../v32emu-ide.fr.md) dit ce qui change. Ce chapitre sert à compiler sur votre propre ordinateur.

L'installation est la partie la moins portable de tout tutoriel, ce chapitre dit donc explicitement ce qui a été vérifié. Les commandes de compilation et d'installation de `v32cxx`, la recherche des en-têtes, les étapes de vérification et les messages d'erreur ci-dessous ont été exécutés sous Linux. Là où quelque chose n'a pas été exécuté (macOS, Windows, BSD, les installeurs officiels, un zip de version), le texte indique « non testé ». La partie sur les outils officiels est la même que dans la [série sur l'assembleur](../v32as/02-installing.fr.md#étape-1--les-outils-et-lémulateur-officiels-de-vircon32), avec laquelle ce chapitre reste cohérent.

## Sommaire

- [Ce qu'il vous faut](#ce-quil-vous-faut)
- [Étape 1 : les outils et l'émulateur officiels de Vircon32](#étape-1--les-outils-et-lémulateur-officiels-de-vircon32)
- [Étape 2 : v32cxx](#étape-2--v32cxx)
  - [Option A : un zip de version](#option-a--un-zip-de-version)
  - [Option B : compiler depuis les sources avec make](#option-b--compiler-depuis-les-sources-avec-make)
  - [Option C : compiler depuis les sources avec CMake](#option-c--compiler-depuis-les-sources-avec-cmake)
  - [Windows : compiler avec MSYS2 et MinGW](#windows--compiler-avec-msys2-et-mingw)
  - [Où v32cxx trouve ses en-têtes](#où-v32cxx-trouve-ses-en-têtes)
  - [Où v32cxx trouve les en-têtes du SDK](#où-v32cxx-trouve-les-en-têtes-du-sdk)
- [Étape 3 : choisir le compilateur C](#étape-3--choisir-le-compilateur-c)
- [Étape 4 : outils optionnels](#étape-4--outils-optionnels)
- [Étape 5 : tout mettre dans votre PATH](#étape-5--tout-mettre-dans-votre-path)
- [Vérifiez votre installation](#vérifiez-votre-installation)
- [Dépannage](#dépannage)

## Ce qu'il vous faut

| Outil | Sert à | Obligatoire ? |
|---|---|---|
| **`v32c++`** (et `v32c`) | transpiler du C++ ou du C en C Vircon32, écrire le XML de la cartouche et les scripts de compilation | oui |
| **`compile`** | le compilateur C officiel (Dev Tools) | oui, ou `v32cc` à la place |
| **`assemble`** | l'assembleur officiel (Dev Tools) | oui, ou `v32as` à la place |
| **`packrom`** | empaqueter la cartouche (Dev Tools) | oui |
| **`png2vircon`**, **`wav2vircon`** | convertir les images et les sons (Dev Tools) | si la cartouche a des textures ou des sons, donc en pratique oui |
| **Un émulateur Vircon32** | exécuter le `.v32` | oui, pour jouer ; `v32sim` peut le remplacer pour les tests |
| **`v32sim`** | débogueur en mode texte et exécuteur sans affichage avec captures d'écran | optionnel, très utile |
| **`v32opt`** | une jumelle optimisée de votre cartouche | optionnel |
| **`MEDIAtoVIRCON`** | convertir des images et des sons dans d'autres formats (communauté) | seulement pour les textures et les sons qui ne sont ni PNG ni WAV |
| **`v32cc`**, **`v32as`** | un compilateur C plus complet et son assembleur | optionnel |

Vous n'avez **pas** besoin de `flex` ni de `bison` pour compiler `v32cxx` : l'analyseur syntaxique et l'analyseur lexical générés sont dans l'arborescence des sources. Un compilateur C (`gcc` ou `clang`) et `make` suffisent.

> [!NOTE]
> Par convention, les outils de la communauté s'installent dans un dossier nommé `v32tools`, à côté du dossier officiel `DevTools` : `/usr/local/Vircon32/v32tools` sous Linux et macOS, `C:\Program Files\Vircon32\v32tools` sous Windows. Ce chapitre suit cette convention, mais rien ne l'impose.

## Étape 1 : les outils et l'émulateur officiels de Vircon32

Les logiciels officiels proviennent des [versions ComputerSoftware](https://github.com/vircon32/ComputerSoftware/releases) du projet Vircon32 ; la page d'accueil est [vircon32.com](http://www.vircon32.com/). La version actuelle des Dev Tools est la **v26.11.05** (étiquette `devtools-v26.11.05`) : les outils en ligne de commande `compile`, `assemble`, `packrom`, `png2vircon`, `wav2vircon` et d'autres. L'**Emulator** de bureau a ses propres versions.

Les fichiers suivent le schéma `Vircon32-DevTools-26.11.05-<platform>` (Linux x86_64 et arm64 et Raspberry Pi 4 en `.deb`, macOS arm64 en `.tar.gz`, Windows x86_64 et arm64 en `.zip`), et de même avec `Emulator` à la place de `DevTools`. Les noms changent d'une version à l'autre : si la page est différente, prenez sur la page le fichier correspondant à votre système. La [série sur l'assembleur](../v32as/02-installing.fr.md#étape-1--les-outils-et-lémulateur-officiels-de-vircon32) les liste en entier et donne les étapes d'installation par plateforme (installez d'abord l'émulateur, puis les Dev Tools ; `sudo dpkg -i` sous les Linux de la famille Debian ; `SDL2` et `libpng` via Homebrew sous macOS). Les paquets n'ont pas été téléchargés pour cette série, leur contenu n'est donc pas vérifié ici.

Emplacements habituels : `/usr/local/Vircon32/DevTools` et `/usr/local/Vircon32/Emulator` sous Linux et macOS, `C:\Program Files\Vircon32\DevTools` et `...\Emulator` sous Windows. Le paquet de l'émulateur inclut le BIOS, `StandardBios.v32`.

**Les en-têtes du SDK comptent pour v32cxx.** Les Dev Tools sont livrés avec un dossier `include/` (`video.h`, `input.h`, `audio.h`, `time.h`, `math.h`, `misc.h`, `string.h`, `memcard.h`) à côté du compilateur. `compile` en a besoin, et `v32c++` le lit aussi ([plus bas](#où-v32cxx-trouve-les-en-têtes-du-sdk)).

**Lancer une cartouche.** Démarrez l'émulateur, choisissez *Cartridge, Load cartridge...* (Ctrl+L), puis *Console, Power ON* (Ctrl+P), ou passez le fichier en argument : `Vircon32 game.v32`. Par défaut, seule la manette 1 est configurée, au clavier : les touches fléchées pour la croix directionnelle, Z et X pour B et A, A et S pour Y et X, Q et W pour L et R, Entrée pour Start. Tout dans cette série a été exécuté dans `v32sim`, pas dans l'émulateur officiel.

## Étape 2 : v32cxx

`v32cxx` est hébergé sur [github.com/wedge1020/v32cxx](https://github.com/wedge1020/v32cxx). C'est un programme C (une partie frontale flex/bison, sources générées incluses) qui produit deux programmes, `v32c++` et `v32c`.

### Option A : un zip de version

Le processus de publication du projet produit un zip par système, nommé `v32c++-<version>-<os>-<arch>.zip` : Windows (x86_64, arm64), macOS (x86_64, arm64), Linux (x86_64, arm64, Raspberry Pi), ainsi qu'OpenBSD et Haiku quand ces compilations optionnelles réussissent, avec un `SHA256SUMS.txt`. Nous n'avons pas vérifié si une version est publiée au moment où vous lisez ceci : consultez la [page des versions](https://github.com/wedge1020/v32cxx/releases), et si elle n'en liste aucune, utilisez l'option B ou C. Chaque zip se décompresse directement dans votre dossier `v32tools` :

```text
v32c++  v32c                      (v32c++.exe, v32c.exe sous Windows)
include/v32c++/v32/*.hpp          les en-têtes C++ de l'API Vircon32
include/v32c++/libc/              la petite bibliothèque C pour l'entrée en C
docs/v32c++/                      documents, pages de manuel man1/ et man3/
```

```sh
sudo mkdir -p /usr/local/Vircon32/v32tools
sudo unzip v32c++-<version>-linux-x86_64.zip -d /usr/local/Vircon32/v32tools
```

Sous Windows, décompressez dans `C:\Program Files\Vircon32\v32tools` (il faut un shell avec élévation de privilèges ou l'Explorateur), puis ajoutez le dossier à votre `PATH` ([Étape 5](#étape-5--tout-mettre-dans-votre-path)). Sous macOS, un programme téléchargé peut être refusé la première fois ; `xattr -d com.apple.quarantine v32c++ v32c` retire l'indicateur. Non testé.

### Option B : compiler depuis les sources avec make

```sh
git clone https://github.com/wedge1020/v32cxx v32c++
cd v32c++
make                  # écrit bin/v32c++ et bin/v32c
bin/v32c++ --version
```

```text
v32c++ 20261224-dev
```

(Cela a été exécuté sur une copie des sources : la compilation a pris environ trois secondes. La série décrit v32cxx `20270101-release`.) `make test` transpile chaque exemple de `tests/` ; `make realcheck` va plus loin et fait passer la sortie par la vraie chaîne d'outils Vircon32.

Installez-le avec l'une de ces commandes :

| Commande | Ce qu'elle fait |
|---|---|
| `make install` | copie seulement le binaire dans `~/bin` |
| `sudo make sysinstall` | pour tout le système, sous `/usr/local` |
| `make sysinstall PREFIX=/opt/vircon32` | sous un autre préfixe |
| `make sysinstall DESTDIR=/tmp/stage` | prépare l'arborescence ailleurs, pour l'empaquetage |
| `sudo make sysuninstall` | supprime ce qui a été installé |

J'ai lancé `make sysinstall PREFIX=/tmp/prefix` et obtenu cette arborescence (documents et pages de manuel omis) :

```text
/tmp/prefix/bin/v32c++, v32c
/tmp/prefix/Vircon32/v32tools/include/v32c++/v32/*.hpp   (audio, input, keyboard, math, memcard, memory, misc, mouse, string, time, v32io, video)
/tmp/prefix/Vircon32/v32tools/include/v32c++/libc/
/tmp/prefix/Vircon32/v32tools/docs/v32c++/
/tmp/prefix/share/man/man1, man3
```

### Option C : compiler depuis les sources avec CMake

CMake 3.10 ou plus récent compile le même programme ; le Makefile reste la méthode de compilation principale.

```sh
cmake -S . -B build
cmake --build build              # build/v32c++
ctest --test-dir build           # optionnel
sudo cmake --install build       # /usr/local, ou C:/Program Files/Vircon32 sous Windows
```

Choisissez un autre emplacement à la configuration avec `-DCMAKE_INSTALL_PREFIX=...` ; le transpileur cherche alors ses en-têtes à cet endroit. `cmake --build build --target uninstall` supprime ce qui a été installé. La compilation CMake n'a pas été exécutée pour ce chapitre.

### Windows : compiler avec MSYS2 et MinGW

Visual C++ n'est pas pris en charge (les sources utilisent `getopt_long` et `<unistd.h>`). Compilez avec MinGW-w64 depuis [MSYS2](https://www.msys2.org/) : dans un shell MSYS2 UCRT64, `pacman -S --needed git make mingw-w64-ucrt-x86_64-gcc`, puis `make` (ou la compilation CMake avec `-G "MinGW Makefiles"`). Les quelques appels POSIX dont le source a besoin ont des branches Windows dans `src/compat.c`. Le processus de publication compile les zips Windows et leur fait passer un test de fumée, mais les commandes ci-dessus n'ont pas été exécutées sous Windows. Ajoutez `C:\Program Files\Vircon32\v32tools` à votre `PATH`.

### Où v32cxx trouve ses en-têtes

Vos propres fichiers `.hpp` et `.cpp` sont trouvés comme vous vous y attendez : `#include "x.hpp"` cherche à côté du fichier qui l'inclut, puis dans chaque répertoire `-I`, puis dans le répertoire courant. `#include <v32/video.hpp>` (chevrons) cherche dans les répertoires `-I`, puis aux endroits suivants :

1. le dossier indiqué par la variable d'environnement **`V32CXX_INCLUDE`** ;
2. les en-têtes installés, `/usr/local/Vircon32/v32tools/include/v32c++` par défaut (inscrit à la compilation ; avec `make sysinstall PREFIX=...`, c'est `PREFIX/Vircon32/v32tools/include/v32c++`, trouvé relativement au binaire) ;
3. à côté du binaire : `<folder of the binary>/../v32`, là où ils se trouvent dans une arborescence de compilation (le dossier `v32/` est au sommet de l'arborescence des sources, à côté de `bin/`). `v32c` cherche aussi dans `../libc`.

Ainsi, un v32cxx installé comme une copie du dépôt compilée avec `make` trouvent tous deux les en-têtes `<v32/...>` d'eux-mêmes, depuis n'importe quel répertoire, sans `-I` :

```sh
$ v32c++ -o obj/t.c t.cpp                                    # fonctionne : les en-têtes sont trouvés à côté du binaire
```

`-I` et `V32CXX_INCLUDE` restent utiles pour une copie des en-têtes située ailleurs (un binaire que vous avez sorti de son arborescence). Un `-I` ou un `V32CXX_INCLUDE` que vous fournissez est répété dans le `Make.sh` généré, pour que le script trouve les mêmes en-têtes.

### Où v32cxx trouve les en-têtes du SDK

`#include "video.h"` est une autre affaire : les en-têtes C du SDK lui-même sont **transmis** au C généré, où `compile` les résout. Mais `v32c++` les *lit* aussi quand il le peut, pour que les macros du SDK comme `screen_width` ou `color_red` fonctionnent dans les tailles de tableaux et dans `#if`, et que les noms de structures du SDK soient connus. Il cherche, dans l'ordre, dans `$V32CXX_SDK_INCLUDE`, dans le dossier `include/` à côté du `compile` trouvé dans votre `PATH`, et dans `/usr/local/Vircon32/DevTools/include`. `-v` liste ces emplacements :

```sh
$ v32c++ -v -o obj/t.c t.cpp
SDK header search: /home/claude/oracle/include
SDK header search: /usr/local/Vircon32/DevTools/include
stage 1: running lexer/parser
...
```

S'il n'en trouve aucun, il fonctionne quand même, mais avertit qu'une déclaration comme `malloc_block *b;` risque d'être mal lue comme une expression :

```text
t.cpp:2: warning: SDK header "time.h" not found: v32c++ cannot see its types and macros, ... [-Wsdk-header-missing]
```

La solution est de mettre les Dev Tools dans votre `PATH` (pour que `compile` et son `include/` soient trouvés) ou de définir `V32CXX_SDK_INCLUDE`.

## Étape 3 : choisir le compilateur C

Par défaut, les scripts de compilation appellent les **`compile`** et **`assemble`** officiels, qui sont la référence et ce sur quoi le projet se vérifie. `--compiler=v32cc` sélectionne à la place le compilateur C de la communauté (le chapitre [4](04-the-build-pipeline.fr.md#choisir-le-compilateur-c) montre comment, ainsi que la seule contrainte : il lui faut l'assembleur de la communauté, `v32as`). Les valeurs par défaut peuvent être modifiées pour votre shell avec `V32CXX_COMPILER` et `V32CXX_ASSEMBLER`. Pour cette série, installez les outils officiels ; `v32cc` et `v32as` sont optionnels.

## Étape 4 : outils optionnels

**v32sim, le simulateur et débogueur** ([github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim)). Un modèle de la machine en mode texte qui exécute une cartouche sans fenêtre, peut avancer pas à pas, poser des points d'arrêt, appuyer sur des boutons depuis un script et prendre des **captures d'écran**. Chaque capture d'écran de cette série a été faite avec lui.

```sh
git clone https://github.com/wedge1020/v32sim
cd v32sim
make                        # écrit bin/v32sim
sudo make sysinstall        # /usr/local/bin et /usr/local/Vircon32/v32tools/v32sim
```

Pour le BIOS, `v32sim` regarde (sans `-B`) `$V32BIOS`, puis `/usr/local/Vircon32/Emulator/Bios/StandardBios.v32`, puis son propre BIOS minimal intégré. Les scripts de la série passent `-B /path/to/StandardBios.v32`.

**v32opt, l'optimiseur d'assembleur** ([github.com/wedge1020/v32opt](https://github.com/wedge1020/v32opt)). Le `Make.sh` généré l'utilise automatiquement quand il est dans votre `PATH`, pour compiler une jumelle optimisée de la cartouche ; sans lui, une note le signale et seule la cartouche brute est compilée (chapitre [4](04-the-build-pipeline.fr.md#la-compilation-optimisée)). Compilez-le de la même façon (`make`, `sudo make sysinstall`).

**MEDIAtoVIRCON, le convertisseur de médias** ([github.com/wedge1020/MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON)). Un compagnon communautaire de `png2vircon` et `wav2vircon` pour d'autres formats : JPEG, GIF, BMP, TGA, WebP et d'autres vers `.vtex`, MP3, Ogg, FLAC et d'autres vers `.vsnd`. Les scripts de compilation générés l'appellent pour ces fichiers (chapitre [4](04-the-build-pipeline.fr.md#autres-formats-de-médias--mediatovircon)). Il lui faut un compilateur C, `pkg-config` et FFmpeg 5.1 ou plus récent avec ses fichiers de développement ; sous Debian et Ubuntu : `sudo apt install build-essential pkg-config libavformat-dev libavcodec-dev libswscale-dev libswresample-dev libavutil-dev` (son README liste les paquets pour d'autres systèmes, ainsi qu'une compilation CMake). Les ressources de cette série sont toutes en PNG et WAV, vous pouvez donc vous en passer.

```sh
git clone https://github.com/wedge1020/MEDIAtoVIRCON
cd MEDIAtoVIRCON
make                        # écrit bin/MEDIAtoVIRCON (BSD : gmake)
make install                # ~/bin ;  ou :  sudo make sysinstall   (/usr/local)
```

**v32cc et v32as** ([v32cc](https://github.com/wedge1020/v32cc), [v32as](https://github.com/wedge1020/v32as)) sont le compilateur C et l'assembleur de la communauté. Ils ne vous sont nécessaires que pour `--compiler=v32cc` et pour le débogage au niveau source par ligne de C++ (chapitre [17](17-debugging.fr.md#déboguer-avec-v32sim)).

## Étape 5 : tout mettre dans votre PATH

Un programme est trouvé quand son dossier est dans votre `PATH`. Il vous faut les dossiers contenant `v32c++`, les Dev Tools (`compile`, `assemble`, `packrom`, `png2vircon`, `wav2vircon`) et, éventuellement, le reste.

**Linux et macOS.** Ajoutez une ligne au fichier de démarrage de votre shell et ouvrez un nouveau terminal (les programmes installés avec `sysinstall` dans `/usr/local/bin` sont déjà trouvés) :

```sh
export PATH="$PATH:/usr/local/Vircon32/DevTools:/usr/local/Vircon32/v32tools"
```

**Windows.** *Démarrer*, cherchez *Modifier les variables d'environnement système*, *Variables d'environnement*, sélectionnez `Path` sous *Variables utilisateur*, *Modifier*, *Nouveau*, et ajoutez `C:\Program Files\Vircon32\DevTools` et `C:\Program Files\Vircon32\v32tools`. Ouvrez ensuite un **nouveau** terminal. Pour une seule session : `set PATH=%PATH%;C:\Program Files\Vircon32\v32tools`.

> [!TIP]
> Préférez la boîte de dialogue à `setx PATH ...` : `setx` peut tronquer sans prévenir un `PATH` long.

> [!NOTE]
> Une entrée manquante dans le `PATH` est la raison la plus fréquente de l'échec d'une première compilation. Si un outil est « introuvable », vérifiez cela en premier.

## Vérifiez votre installation

Lancez ces commandes dans un **nouveau** terminal. Chaque vérification doit réussir.

1. **v32c++ se lance.**

   ```sh
   $ v32c++ --version
   v32c++ 20261224-dev
   C/C++ Transpiler for Vircon32 (v32cxx) by Matthew Haas
     github: https://github.com/wedge1020/v32cxx
   ```

   Votre version peut être plus récente que la `20261224-dev` que décrit cette série.

2. **Les outils sont dans le PATH.**

   ```sh
   # Linux, macOS
   for t in v32c++ v32c compile assemble packrom png2vircon wav2vircon v32cc v32as v32opt v32sim; do
       command -v $t >/dev/null && echo "ok       $t" || echo "MISSING  $t"
   done
   ```

   ```bat
   rem Windows
   where v32c++ compile assemble packrom png2vircon wav2vircon
   ```

   ```text
   ok       v32c++
   ok       v32c
   ok       compile
   ok       assemble
   ok       packrom
   ok       png2vircon
   ok       wav2vircon
   ok       v32cc
   ok       v32as
   ok       v32opt
   ok       v32sim
   ```

   Sur ma machine, les onze sont trouvés ; `v32cc`, `v32as`, `v32opt` et `v32sim` sont optionnels. Les outils officiels indiquent leur version avec `--version` ; la série a été exécutée avec la `v26.11.05` :

   ```sh
   $ compile --version
   compile v26.11.05
   Vircon32 C compiler by Javier Carracedo
   ```

3. **Les en-têtes C++ sont trouvés.** Dans un dossier de travail vide :

   ```sh
   printf '%s\n' '#include <v32/video.hpp>' '#include "time.h"' 'void main() {' \
       '    while( true ) { v32::clear_screen_rgb( 0, 0, 255 ); end_frame(); }' '}' > t.cpp
   v32c++ -x -o obj/t.c t.cpp && echo found
   ```

   Cela affiche `found`. `cannot find #include <v32/video.hpp>` signifie que les en-têtes ne sont pas là où `v32c++` les cherche ([plus haut](#où-v32cxx-trouve-ses-en-têtes)) : cela arrive quand le binaire a été éloigné de son dossier `v32/` ; ajoutez `-I` ou définissez `V32CXX_INCLUDE`. (`-x` n'écrit ni XML ni script de compilation, le dossier reste donc propre.)

4. **Le compilateur C fonctionne.**

   ```sh
   printf '%s\n' 'void main( void )' '{' '}' > e.c
   v32c++ -x -o obj/e.c e.c && compile obj/e.c -o obj/e.asm && echo compiled
   ```

   `compiled`, et rien d'autre, quand tout va bien. Un message à propos d'un include manquant signifie que `compile` ne trouve pas les en-têtes du SDK.

5. **L'émulateur démarre** et peut ouvrir un fichier `.v32` (vous en aurez un dans quelques minutes). `v32sim --version` doit afficher sa version.

6. **La chaîne complète fonctionne.** C'est le vrai test, et c'est la première chose que fait le chapitre [3](03-hello-world.fr.md).

## Dépannage

| Symptôme | Cause et solution |
|---|---|
| `v32c++: command not found` | Le dossier qui le contient n'est pas dans le `PATH`, ou le terminal a été ouvert avant que vous ne le modifiiez. Ouvrez un nouveau terminal ; vérifiez avec `echo $PATH` (`echo %PATH%` sous Windows). |
| `ERROR: compile is needed to build, but was not found in PATH`, puis `BUILD FAILED` | `Make.sh` vérifie d'abord ses outils (`v32c++`, `compile`, `assemble`, `packrom`, et un convertisseur quand le programme a des textures ou des sons : `png2vircon` / `wav2vircon`, avec MEDIAtoVIRCON comme remplaçant). Les Dev Tools manquent ou ne sont pas dans le `PATH` ([Étape 1](#étape-1--les-outils-et-lémulateur-officiels-de-vircon32), [Étape 5](#étape-5--tout-mettre-dans-votre-path)). |
| `---- error: cannot find #include <v32/video.hpp> (from t.cpp:1) ----` | `v32c++` ne trouve pas ses en-têtes : installez-les (`make sysinstall`), ou donnez `-I dir` (le dossier qui contient `v32/`), ou définissez `V32CXX_INCLUDE` ([plus haut](#où-v32cxx-trouve-ses-en-têtes)). |
| `warning: SDK header "video.h" not found ... [-Wsdk-header-missing]` | `v32c++` ne peut pas lire les en-têtes du SDK ([plus haut](#où-v32cxx-trouve-les-en-têtes-du-sdk)) : mettez le `compile` des Dev Tools dans le `PATH`, ou définissez `V32CXX_SDK_INCLUDE`. |
| `obj/e3.c:1:10: fatal error: cannot open include file "nothere.h"` | Un `#include "x.h"` d'un fichier qui n'est ni un en-tête du SDK ni l'un des vôtres : les inclusions `.h` sont transmises au compilateur C, qui ne le trouve pas. Corrigez le nom, ou utilisez un fichier `.hpp`, que `v32c++` trouve lui-même. |
| `---- error: no 'main' function found in nm.cpp ----` | Le programme n'a pas de `main`. Un fragment de bibliothèque se compile avec `-c` (chapitre [18](18-advanced-features.fr.md#bibliothèques)). |
| `---- warning: Make.sh exists and was not generated by v32c++; leaving it alone ... [-Wbuild-script]` | Un avertissement, pas une erreur : un `Make.sh` que `v32c++` n'a pas écrit n'est jamais écrasé ([chapitre 4](04-the-build-pipeline.fr.md#scripts-de-compilation-générés)). Ajoutez `--no-build-scripts` pour le faire taire. |
| `Permission denied` en lançant `./Make.sh` | Le bit d'exécution a été perdu (un zip, un autre système de fichiers). Lancez `chmod +x Make.sh`, ou `bash Make.sh`. |
| `png2vircon: error: cannot open input file "assets/ship.png"` | Le chemin de `#texture` est relatif au dossier du fichier source qui le nomme, et le fichier n'y est pas ([chapitre 4](04-the-build-pipeline.fr.md#les-directives-de-cartouche)). |
| `obj/x.asm:15: lexer error: character '.' is not a valid identifier start` | L'assembleur vient de `v32cc` mais a été assemblé par l'`assemble` officiel. `--compiler=v32cc` implique désormais `--assembler=v32as`, donc cela n'arrive que si vous désignez un autre assembleur (`--assembler=assemble`, ou `$V32CXX_ASSEMBLER`) ([chapitre 4](04-the-build-pipeline.fr.md#choisir-le-compilateur-c)). |
| `error: ... has been declared but not fully defined` | Vous n'avez donné à `v32c++` qu'une partie de vos fichiers `.cpp` : passez-les tous en une seule exécution ([chapitre 4](04-the-build-pipeline.fr.md#organisation-des-projets)). |
| `make` échoue en compilant v32cxx | Il vous faut un compilateur C et GNU `make` (sous OpenBSD, `gmake`). `flex` et `bison` ne sont pas nécessaires. |
| `cmake` se plaint de MSVC | Visual C++ n'est pas pris en charge : utilisez MinGW-w64 de MSYS2. |
| L'émulateur ne peut pas charger la cartouche ou le BIOS | Passez un `.v32` (pas un `.vbin` ni un `.c`) et vérifiez que le réglage BIOS de l'émulateur pointe vers `StandardBios.v32`. |

Si vous tombez sur un problème que ce tableau ne couvre pas, relancez la commande `v32c++` qui échoue avec `-v`, et ouvrez un ticket sur le [dépôt v32cxx](https://github.com/wedge1020/v32cxx/issues) avec la sortie.

---

← [1. Introduction](01-introduction.fr.md) · [Index](README.fr.md) · [3. Hello, world](03-hello-world.fr.md) →
