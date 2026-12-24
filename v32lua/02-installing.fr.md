[English](02-installing.md) | [Español](02-installing.es.md) | **Français**

# 2. Installation des outils

Ce chapitre met en place une chaîne d'outils fonctionnelle sur votre ordinateur : les DevTools
officiels de Vircon32 et l'émulateur, v32lua lui-même, et les compléments optionnels
(`v32opt`, `v32sim`, `v32as`). Il se termine par une liste de vérification qui prouve
que tout est en place, et par une section de dépannage.

Vous n'avez rien à installer pour essayer la série : l'IDE à l'adresse
[wedge1020.github.io/v32ref/v32lua](https://wedge1020.github.io/v32ref/v32lua/)
contient les outils, et [Suivre les tutoriels dans l'IDE de
v32emu](../v32emu-ide.fr.md) dit ce qui change. Ce chapitre sert à
compiler sur votre propre ordinateur.

## Sommaire

- [Ce qu'il vous faut](#ce-quil-vous-faut)
- [Étape 1 : les outils officiels de Vircon32 et l'émulateur](#étape-1--les-outils-officiels-de-vircon32-et-lémulateur)
- [Étape 2 : v32lua](#étape-2--v32lua)
  - [Option A : un zip de version](#option-a--un-zip-de-version)
  - [Option B : compiler depuis les sources avec make](#option-b--compiler-depuis-les-sources-avec-make)
  - [Option C : compiler depuis les sources avec CMake](#option-c--compiler-depuis-les-sources-avec-cmake)
  - [Windows : compiler avec MSYS2 et MinGW](#windows--compiler-avec-msys2-et-mingw)
  - [Où v32lua trouve sa bibliothèque d'inclusion](#où-v32lua-trouve-sa-bibliothèque-dinclusion)
  - [Choisir la langue de la documentation](#choisir-la-langue-de-la-documentation)
- [Étape 3 : les outils optionnels](#étape-3--les-outils-optionnels)
- [Étape 4 : tout mettre dans votre PATH](#étape-4--tout-mettre-dans-votre-path)
- [Vérifiez votre installation](#vérifiez-votre-installation)
- [Dépannage](#dépannage)

## Ce qu'il vous faut

| Outil | Sert à | Obligatoire ? |
|---|---|---|
| **v32lua** | compiler le Lua en assembleur | oui |
| **`assemble`** | de l'assembleur vers `.vbin` (DevTools officiels) | oui (ou `v32as`) |
| **`packrom`** | empaqueter la cartouche (DevTools officiels) | oui |
| **`png2vircon`**, **`wav2vircon`** | convertir les images et les sons (DevTools officiels) | si la cartouche a des textures ou des sons, donc en pratique oui |
| **Un émulateur Vircon32** | exécuter le `.v32` | oui, pour jouer ; `v32sim` peut le remplacer pour les tests |
| **`v32opt`** | un code potentiellement plus rapide : un jumeau optimisé de votre cartouche | optionnel |
| **`v32sim`** | débogueur en mode texte et exécution sans affichage | optionnel |
| **`v32as`** | assembleur alternatif, qui remplace directement `assemble` | optionnel |
| **`MEDIAtoVIRCON`** | convertir des images et des sons dans d'autres formats (communauté) | seulement pour les textures et les sons qui ne sont pas en PNG ou WAV |

Vous n'avez **pas** besoin d'avoir Lua installé, ni un compilateur C (sauf si vous compilez depuis
les sources), ni `flex` ou `bison`. v32lua est un exécutable autonome.

> [!NOTE]
> Les ExtendedDevTools/v32tools de cette liste (v32lua, v32opt,
> v32as, v32cc, v32cxx, v32sim) s'installent dans un dossier nommé `v32tools`,
> à côté du dossier officiel `DevTools`, pour qu'on les trouve facilement
> ensemble : `/usr/local/Vircon32/v32tools` sous Linux et macOS,
> `C:\Program Files\Vircon32\v32tools` sous Windows. Ce chapitre suit
> cette convention, mais rien ne l'impose : chaque outil fonctionne aussi depuis
> n'importe quel dossier de votre `PATH`.

## Étape 1 : les outils officiels de Vircon32 et l'émulateur

Les outils officiels viennent des [versions de
ComputerSoftware](https://github.com/vircon32/ComputerSoftware/releases) du projet Vircon32. La
page d'accueil du projet est [vircon32.com](http://www.vircon32.com/). Deux
choses y sont publiées, chacune avec sa propre étiquette : les **Dev Tools** (les
outils de compilation en ligne de commande : `compile`, `assemble`, `packrom`, `png2vircon`,
`wav2vircon`, `tiled2vircon`, `joinpngs` et les outils « inverses »
`disassemble`, `unpackrom`, `vircon2png` et `vircon2wav`) et l'**émulateur**
de bureau. L'émulateur a besoin d'OpenGL Core 3.0 ou d'OpenGL ES 2/3. La
version actuelle des Dev Tools est la **v26.11.05** (étiquette `devtools-v26.11.05`) ;
l'émulateur a une version portant le même numéro (étiquette `emulator-v26.11.05`).

> [!NOTE]
> Quand la liste des versions a été récupérée pour cette série, elle montrait encore les Dev
> Tools v26.04.24 comme entrée la plus récente et l'émulateur v26.2.18 comme émulateur
> le plus récent ; le mainteneur confirme que la v26.11.05 est publiée, et ses
> propres pages de version existent (toutes deux datées du 8 novembre). Consultez vous-même la liste
> pour savoir ce qui est à jour.

Les fichiers des versions v26.11.05, tels que les pages de version les listent (les
Dev Tools et l'émulateur suivent le même schéma, montré ici avec les Dev
Tools) :

| Plateforme | Fichier |
|---|---|
| Linux x86_64 | `Vircon32-DevTools-26.11.05-linux-x86_64.deb` |
| Linux arm64 | `Vircon32-DevTools-26.11.05-linux-arm64.deb` |
| Raspberry Pi 4 | `Vircon32-DevTools-26.11.05-raspberrypi4-linux-armhf.deb` |
| macOS arm64 | `Vircon32-DevTools-26.11.05-macos-arm64.tar.gz` |
| Windows x86_64 | `Vircon32-DevTools-26.11.05-windows-x86_64.zip` |
| Windows arm64 | `Vircon32-DevTools-26.11.05-windows-arm64.zip` |

(`Vircon32-Emulator-26.11.05-...` a les six mêmes terminaisons.) Les anciennes
versions utilisaient d'autres noms (`Vircon32-DevTools-26.04.24-Linux-64bit-Debian-family.zip`
et ainsi de suite), et les noms changent d'une version à l'autre : si la page diffère
de ce tableau, prenez sur la page le fichier pour votre système : le zip, l'archive ou le paquet
des Dev Tools pour votre système, et de même pour
l'émulateur.

Les notes de version (celles de la v26.04.24 le disent explicitement ; la page de la v26.11.05
n'a été que résumée) vous disent d'**installer d'abord l'émulateur**, car
il apporte les dépendances dont les Dev Tools ont aussi besoin, puis les Dev Tools,
et donnent ces étapes :

- **Windows :** extrayez le ZIP dans n'importe quel dossier ; les fichiers DLL nécessaires sont
  inclus.
- **Linux :** installez le paquet DEB (famille Debian) avec `sudo dpkg -i
  <package>`, puis `sudo apt-get install -f` pour récupérer les dépendances.
  Les notes mentionnent aussi un paquet RPM et `sudo yum localinstall
  <package>`, mais les fichiers de la v26.11.05 listés ci-dessus sont uniquement des paquets
  DEB ; sur un système de la famille Red Hat, ou tout système sans DEB, compilez
  depuis les sources (ci-dessous). Non testé ici.
- **macOS :** extrayez l'archive dans un dossier où vous avez le droit
  d'écrire, puis installez les dépendances avec Homebrew : `brew install SDL2`
  et `brew install libpng` (les commandes sont celles des notes de version ; les noms
des formules n'ont pas été vérifiés sur formulae.brew.sh pour cette série).
Non testé sous macOS.
- **Raspberry Pi 4 :** comme pour Linux, famille Debian (les notes des
  anciennes versions ajoutent que les Raspberry Pi antérieurs ne sont pas pris en charge).
- Les Dev Tools sont des outils en ligne de commande. **Ajoutez leur dossier à votre
  `PATH`**, pour que les scripts puissent trouver `assemble`, `packrom` et le reste
  ([Étape 4](#étape-4--tout-mettre-dans-votre-path)).

Les pages de version ont été lues, mais les paquets n'ont été ni téléchargés ni
installés pour cette série : leur contenu n'est donc pas vérifié. Les emplacements
d'installation habituels, que d'autres outils de la communauté cherchent aussi, sont
`/usr/local/Vircon32/DevTools` et `/usr/local/Vircon32/Emulator` sous
Linux et macOS, et `C:\Program Files\Vircon32\DevTools` et
`...\Emulator` sous Windows. (Pour Linux, cela vient du script CMake officiel,
qui empaquette avec le préfixe d'installation `/usr/local` et place les
outils sous `Vircon32/DevTools`.) Le programme de l'émulateur s'appelle
`Vircon32` (`Vircon32.exe` sous Windows), et le paquet de l'émulateur inclut
le BIOS de Vircon32 (`StandardBios.v32`).

S'il n'y a pas de paquet pour votre système, le même dépôt contient les
sources (une base de code C++ compilée avec CMake). Sur **les BSD et autres systèmes**,
compiler ces sources est le moyen d'obtenir les DevTools et l'émulateur ;
suivez les notes de compilation de son README. Les DevTools seuls suffisent pour
compiler des cartouches, et `v32sim` (ci-dessous) peut les exécuter sans l'émulateur
graphique.

> [!NOTE]
> **Clavier et souris.** L'émulateur d'origine ne lit que les manettes.
> Si vous voulez un programme qui utilise `key()` ou `mouse()`, il vous faut aussi un
> adaptateur v32io ou une version modifiée de l'émulateur. Laissez cela de côté pour l'instant ; le chapitre
> [8](08-input.fr.md) l'explique. Tout ce qui se trouve dans les premiers chapitres fonctionne
> avec l'émulateur d'origine.

## Étape 2 : v32lua

v32lua est hébergé sur
[github.com/wedge1020/v32lua](https://github.com/wedge1020/v32lua). Le
plus simple est une version précompilée ; compiler depuis les sources est
simple aussi, car v32lua n'a besoin que d'un compilateur C.

### Option A : un zip de version

La page [Releases](https://github.com/wedge1020/v32lua/releases) propose
des zips nommés `v32lua-<version>-<os>-<arch>.zip`. Au moment de la rédaction, les
versions compilées sont :

| Système | Architectures |
|---|---|
| Windows | x86_64, arm64 |
| macOS | x86_64, arm64 (Apple Silicon) |
| Linux | x86_64, arm64, Raspberry Pi (armv7, armv8) |
| OpenBSD, Haiku | publiées quand ces compilations réussissent |

Chaque zip a la même organisation, qui reproduit un v32lua installé :

```text
v32lua              (v32lua.exe on Windows)
include/v32lua/     the --#include library (lib/*.lua)
docs/v32lua/        README, doc/*.md and the man page, in every language
```

**Linux et macOS.** Décompressez le zip où vous voulez, en gardant le binaire
et son dossier `include/` ensemble. Un bon emplacement est le dossier partagé des
outils :

```sh
sudo mkdir -p /usr/local/Vircon32/v32tools
sudo unzip v32lua-20261224-dev-linux-x86_64.zip -d /usr/local/Vircon32/v32tools
```

> [!IMPORTANT]
> Le ramasse-miettes (`--gc marksweep`), le mode entier (`--int`) et
> `--assembler` sont arrivés après `20261207-release`. Si la version la plus récente que vous
> trouvez est celle-là, [compilez v32lua depuis les sources](#option-b--compiler-depuis-les-sources-avec-make)
> pour les utiliser.

Ensuite, mettez `v32tools` dans votre `PATH` ([Étape
4](#étape-4--tout-mettre-dans-votre-path)), ou faites un lien vers le binaire depuis un
dossier qui y est déjà :

```sh
sudo ln -s /usr/local/Vircon32/v32tools/v32lua /usr/local/bin/v32lua
```

> [!TIP]
> v32lua trouve `include/v32lua` *à côté de l'exécutable réel*.
> Sous Linux, le compilateur demande au système le chemin réel du
> programme en cours d'exécution, si bien qu'un lien symbolique dans `/usr/local/bin` continue
> de fonctionner. Si vous *copiez* seulement le binaire vers un autre dossier,
> copiez `include/` avec lui (ou définissez `V32LUA_INCLUDE`, voir
> [plus bas](#où-v32lua-trouve-sa-bibliothèque-dinclusion)).

> [!NOTE]
> Sous **macOS**, un binaire que vous avez téléchargé peut être bloqué la première
> fois (« cannot be opened because the developer cannot be verified »).
> Retirez une fois l'attribut de quarantaine avec `xattr -d com.apple.quarantine
> v32lua` (ou autorisez-le dans Réglages Système, Confidentialité et sécurité). Non
> testé sous macOS.

**Windows.** Décompressez le zip dans `C:\Program Files\Vircon32\v32tools`.
Écrire à cet endroit demande les droits d'administrateur : extrayez depuis un
Explorateur de fichiers ou un shell élevé, ou décompressez ailleurs et copiez le
contenu. Vous devez obtenir `...\v32tools\v32lua.exe`
et `...\v32tools\include\v32lua\*.lua`. Ajoutez ensuite `C:\Program
Files\Vircon32\v32tools` à votre `PATH`.

**BSD et autres.** Les compilations pour OpenBSD sont une cible fréquente : sauf
circonstances particulières, elles seront donc disponibles avec les autres
versions binaires. De ce fait, utiliser ces outils sur d'autres BSD devrait
se résumer à compiler depuis les sources (ci-dessous).

### Option B : compiler depuis les sources avec make

Il vous faut un compilateur C (`gcc` ou `clang`) et `make`. `flex` et `bison`
ne sont **pas** nécessaires : l'analyseur lexical et l'analyseur syntaxique générés sont dans le dépôt,
et ne sont régénérés que si vous modifiez la grammaire.

```sh
git clone https://github.com/wedge1020/v32lua
cd v32lua
make                 # écrit bin/v32lua
bin/v32lua --version
```

Installez-le avec l'une de ces commandes :

| Commande | Effet |
|---|---|
| `make install` | copie seulement le binaire dans `~/bin/bin.<arch>/` si ce dossier existe, sinon dans `~/bin/` |
| `sudo make sysinstall` | pour tout le système : le binaire dans `/usr/local/bin/`, la page de manuel dans `/usr/local/share/man/man1/`, la bibliothèque d'inclusion dans `/usr/local/Vircon32/v32tools/include/v32lua/`, les documents dans `/usr/local/Vircon32/v32tools/docs/v32lua/` |
| `sudo make sysinstall PREFIX=/opt/vircon32` | la même chose sous un autre préfixe. Le binaire va dans `/opt/vircon32/bin`, la bibliothèque dans `/opt/vircon32/Vircon32/v32tools/include/v32lua` ; le compilateur l'y trouve sans recompilation (voir plus bas) |
| `make sysinstall DESTDIR=/tmp/stage` | préparer l'arborescence ailleurs, pour l'empaquetage |
| `sudo make sysinstall DEST_LANG=es` | installer les documents en espagnol (`es`) ou en français (`fr`) au lieu de toutes les langues |
| `sudo make sysuninstall` | supprimer ce que `sysinstall` a installé |

D'autres cibles que vous pouvez rencontrer : `make tests` (compiler, assembler, empaqueter et exécuter
chaque test sur `v32sim` ; demande les DevTools et v32sim), `make demos` et
`make clean`. Sous macOS et Linux, il ne faut rien de plus.

> [!IMPORTANT]
> `make install` (l'installation dans le répertoire personnel) ne copie **que
> le binaire**. Si vous utilisez `--#include` avec la bibliothèque standard
> (`--#include "string.lua"`), utilisez `sysinstall`, ou indiquez au
> compilateur où se trouve la bibliothèque avec la variable d'environnement `V32LUA_INCLUDE` :
> `export V32LUA_INCLUDE=$HOME/src/v32lua/lib`.

### Option C : compiler depuis les sources avec CMake

CMake 3.13 ou plus récent compile le même compilateur. Compilez dans un
répertoire séparé ; une compilation dans l'arborescence des sources est refusée, car elle écraserait le
Makefile écrit à la main.

```sh
git clone https://github.com/wedge1020/v32lua
cd v32lua
cmake -S . -B build              # Release par défaut
cmake --build build              # écrit build/v32lua
ctest --test-dir build           # optionnel : compiler chaque programme de test
sudo cmake --install build       # installer, voir ci-dessous
```

Les emplacements d'installation sont :

| | Linux / macOS | Windows |
|---|---|---|
| compilateur | `/usr/local/bin/v32lua` | `C:\Program Files\Vircon32\v32tools\v32lua.exe` |
| page de manuel | `/usr/local/share/man/man1/v32lua.1.gz` | `...\v32tools\docs\v32lua\v32lua.1` |
| bibliothèque `--#include` | `/usr/local/Vircon32/v32tools/include/v32lua` | `...\v32tools\include\v32lua` |
| documents | `/usr/local/Vircon32/v32tools/docs/v32lua` | `...\v32tools\docs\v32lua` |

Pour installer ailleurs, indiquez-le à la *configuration*, car
l'emplacement de la bibliothèque est compilé dans le programme :

```sh
cmake -S . -B build -DCMAKE_INSTALL_PREFIX=/opt/vircon32
```

`-DV32LUA_INSTALL_INCLUDEDIR=...` (et `BINDIR`, `MANDIR`, `DOCDIR`) déplacent
une seule partie. `sudo cmake --build build --target uninstall` supprime ce qui
a été installé. `cpack --config build/CPackConfig.cmake` produit un `.tar.gz`
(plus `.deb` et `.rpm` là où les outils existent), ou un `.zip` sous Windows.

### Windows : compiler avec MSYS2 et MinGW

Visual C++ n'est pas pris en charge : v32lua utilise des en-têtes POSIX et la syntaxe de
l'assembleur GNU. Compilez avec MinGW-w64 64 bits, comme sont compilés les
DevTools officiels.

1. Installez [MSYS2](https://www.msys2.org/).
2. Ouvrez un shell **MSYS2 UCRT64** (celui qu'utilisent les compilations des versions) et
   installez les outils :
   `pacman -S --needed git make mingw-w64-ucrt-x86_64-gcc mingw-w64-ucrt-x86_64-cmake`.
   Dans un shell **MINGW64**, utilisez les mêmes noms avec `mingw-w64-x86_64-` à la
   place de `mingw-w64-ucrt-x86_64-`. Sur packages.msys2.org, j'ai vérifié que
   `mingw-w64-ucrt-x86_64-gcc`, `mingw-w64-ucrt-x86_64-cmake`,
   `mingw-w64-x86_64-gcc` et `mingw-w64-x86_64-cmake` existent ; `git` et
   `make` sont de simples paquets MSYS (sans préfixe), et `make` a été vérifié par
   la [série v32as](../v32as/02-installing.fr.md#windows--compiler-avec-msys2-et-mingw),
   alors que `git` n'a pas été recherché. Le paquet MinGW qui fournit GNU make
   est `mingw-w64-ucrt-x86_64-make`, dont le programme s'appelle
   `mingw32-make` ; c'est celui qu'installe le processus de publication. Non testé sous
   Windows.
3. Compilez avec `make`, qui écrit `bin/v32lua.exe`, ou avec CMake :

   ```sh
   cmake -S . -B build -G "MSYS Makefiles"
   cmake --build build
   ```

4. Installez depuis un shell élevé (`cmake --install build`), ou copiez
   `v32lua.exe` et `lib/` sous le nom `include/v32lua/` dans
   `C:\Program Files\Vircon32\v32tools`.

Les zips de version pour Windows sont compilés de la même façon (MSYS2 avec UCRT64
pour x86_64, CLANGARM64 pour arm64 ; le processus de publication installe
`mingw-w64-ucrt-x86_64-gcc` et `mingw-w64-ucrt-x86_64-make`, et lance
`mingw32-make`) : préférez donc une version publiée, sauf si vous voulez modifier le
compilateur.

### Où v32lua trouve sa bibliothèque d'inclusion

`--#include "file.lua"` colle un autre fichier Lua dans votre programme au
moment de la compilation (chapitre [15](15-libraries-and-structure.fr.md)). Les portages de la
bibliothèque standard dans `lib/` (`string.lua`, `math.lua`, `time.lua`, ...) sont
trouvés sans chemin. Pour un nom d'inclusion donné, le compilateur cherche, dans
l'ordre :

1. le répertoire du fichier qui contient le `--#include` ;
2. le répertoire de travail courant du compilateur ;
3. chaque entrée de la variable d'environnement **`V32LUA_INCLUDE`**, si elle est définie
   (séparées par `:`, ou `;` sous Windows) ;
4. la **valeur intégrée par défaut** : `/usr/local/Vircon32/v32tools/include/v32lua`
   (sous Windows, `C:/Program Files/Vircon32/v32tools/include/v32lua`) ;
5. `include/v32lua` et `../Vircon32/v32tools/include/v32lua`, chacun
   *relatif à l'exécutable v32lua* : c'est ainsi qu'un zip de version décompressé,
   ou une installation sous un autre préfixe, trouve sa propre bibliothèque.

Un chemin absolu est utilisé tel quel. Si rien ne correspond, l'erreur liste
chaque endroit où il a cherché.

### Choisir la langue de la documentation

Les documents propres à v32lua existent en anglais, en espagnol et en français. Une
installation par défaut inclut les trois. `DEST_LANG=es` ou `DEST_LANG=fr` (pour `make
sysinstall`) ou `-DDEST_LANG=es` (pour CMake) installe à la place le
README, le guide de l'API et le guide d'utilisation de cette langue sous les noms simples, ainsi que sa
page de manuel. `DEST_LANG=en` n'installe que l'anglais.

## Étape 3 : les outils optionnels

Aucun d'eux n'est nécessaire pour les premiers chapitres. Chacun est un petit programme C
compilé de la même façon que v32lua.

**v32opt, l'optimiseur d'assembleur**
([github.com/wedge1020/v32opt](https://github.com/wedge1020/v32opt)). Il
réécrit l'assembleur du compilateur en créant des occasions pour que le code
obtenu s'exécute potentiellement plus vite, ou prenne moins de place ; les scripts de compilation
qu'écrit v32lua l'utilisent automatiquement quand il est dans votre `PATH`.

```sh
git clone https://github.com/wedge1020/v32opt
cd v32opt
make
make install                # ~/bin/bin.<arch>/ ou ~/bin/
# ou :  sudo make sysinstall # /usr/local/bin et la page de manuel
```

Une compilation CMake (`mkdir build && cd build && cmake .. && cmake
--build .`) fonctionne aussi ; sous Windows, elle installe dans `C:\Program
Files\Vircon32\v32tools\v32opt.exe`. Compilez-le là-bas avec MSYS2 et MinGW.
Le chapitre [16](16-advanced-features.fr.md) explique comment l'utiliser.

**MEDIAtoVIRCON, le convertisseur de médias** ([github.com/wedge1020/MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON)). Un compagnon communautaire de `png2vircon` et `wav2vircon` pour les autres formats : JPEG, GIF, BMP, TGA, WebP et d'autres vers `.vtex`, MP3, Ogg, FLAC et d'autres vers `.vsnd`. Les scripts de compilation qu'écrit v32lua l'appellent pour ces fichiers ([chapitre 4](04-build-pipeline.fr.md#autres-formats-de-médias--mediatovircon)). Il lui faut un compilateur C, `pkg-config` et FFmpeg 5.1 ou plus récent avec ses fichiers de développement ; sous Debian et Ubuntu : `sudo apt install build-essential pkg-config libavformat-dev libavcodec-dev libswscale-dev libswresample-dev libavutil-dev` (son README liste les paquets pour les autres systèmes, ainsi qu'une compilation CMake). Les ressources de cette série sont toutes en PNG et WAV : vous pouvez donc vous en passer.

```sh
git clone https://github.com/wedge1020/MEDIAtoVIRCON
cd MEDIAtoVIRCON
make                        # écrit bin/MEDIAtoVIRCON (BSD : gmake)
make install                # ~/bin ;  ou :  sudo make sysinstall   (/usr/local)
```

**v32sim, le simulateur et débogueur**
([github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim)). Un
modèle de la machine en mode texte pour exécuter une cartouche sans fenêtre,
avancer pas à pas, poser des points d'arrêt, prendre des captures d'écran et tester
automatiquement. Il ne joue pas de son et n'ouvre pas de fenêtre. Il lui faut un compilateur
C et GNU readline ; `flex` et `bison` sont optionnels car leur
sortie est versionnée.

```sh
git clone https://github.com/wedge1020/v32sim
cd v32sim
make                        # écrit bin/v32sim
make install                # le binaire dans ~/bin/, les outils d'aide sous ~/.local/lib/v32sim/tools
# ou :  sudo make sysinstall # /usr/local/bin et /usr/local/Vircon32/v32tools/v32sim
```

v32sim cherche un BIOS dans `$V32BIOS`, puis dans
`/usr/local/Vircon32/Emulator/Bios/StandardBios.v32`, puis dans son propre
`StubBios.v32` intégré, si bien qu'il fonctionne normalement dès qu'il est installé.
Essayez-le avec `v32sim -r game.v32`.

**v32as, l'assembleur**
([github.com/wedge1020/v32as](https://github.com/wedge1020/v32as)). Il
lit le même assembleur que l'`assemble` officiel et écrit les mêmes
octets (`--standard` désactive ses extensions pour correspondre exactement), et ajoute
des macros, un éditeur de liens et une sortie de débogage plus riche. Il lui faut `flex` et `bison` pour
être compilé.

```sh
git clone https://github.com/wedge1020/v32as
cd v32as
make
make install PREFIX=$HOME/.local    # ou : sudo make sysinstall
```

Le `Make.sh` généré appelle `assemble`. Pour utiliser `v32as` à sa place, passez
`--v32as` à la compilation, ou mettez `--#assembler "v32as"` dans la source, ou
lancez `ASSEMBLER=v32as ./Make.sh` (chapitre
[4](04-build-pipeline.fr.md#choisir-lassembleur)).

Les compilateurs C, **v32cc** et **v32cxx**, ne sont pas nécessaires pour compiler du Lua ;
ce sont les autres interfaces vers la même chaîne d'outils.

## Étape 4 : tout mettre dans votre PATH

Un programme est trouvé quand son dossier est dans votre `PATH`, la liste des dossiers
dans lesquels votre shell cherche les commandes. Il vous faut les dossiers qui contiennent `v32lua`,
les DevTools (`assemble`, `packrom`, `png2vircon`, `wav2vircon`), l'émulateur
si vous voulez le lancer depuis un shell, et en option `v32opt`
et `v32sim`.

**Linux et macOS.** Ajoutez une ligne au fichier de démarrage de votre shell
(`~/.bashrc` ou `~/.profile` pour bash, `~/.zshrc` pour zsh, qui est le
shell par défaut sous macOS) et ouvrez un nouveau terminal :

```sh
export PATH="$PATH:/usr/local/Vircon32/DevTools:/usr/local/Vircon32/v32tools"
```

Utilisez les dossiers où vous avez réellement installé les outils. Les programmes installés
avec `sysinstall` dans `/usr/local/bin` sont déjà trouvés.

**Windows.** Ouvrez *Start*, cherchez *Edit the system environment
variables*, choisissez *Environment Variables*, sélectionnez `Path` sous
*User variables* (ou *System variables* pour tout le monde), appuyez sur
*Edit*, puis sur *New*, et ajoutez chaque dossier, par exemple `C:\Program
Files\Vircon32\DevTools` et `C:\Program Files\Vircon32\v32tools`. Ouvrez
ensuite un **nouveau** terminal ; les programmes déjà lancés ne voient pas la
modification. Pour essayer un dossier le temps d'une seule session, lancez dans l'invite de commandes
`set PATH=%PATH%;C:\Program Files\Vircon32\v32tools`, ou dans PowerShell
`$env:Path += ";C:\Program Files\Vircon32\v32tools"`.

> [!TIP]
> Préférez la boîte de dialogue à `setx PATH ...` : `setx` peut tronquer sans rien dire
> un long `PATH` et remplace la valeur de l'utilisateur par la valeur combinée.

> [!NOTE]
> D'après l'expérience du dépannage d'installations, le réglage du
> PATH est souvent le problème le plus négligé et le plus bloquant quand
> on essaie de démarrer.

## Vérifiez votre installation

Lancez ces commandes dans un **nouveau** terminal. Chaque vérification doit réussir.

1. **v32lua se lance.**

   ```sh
   v32lua --version
   ```

   ```text
   v32lua 20261224-dev
   Lua Compiler for Vircon32 (v32lua) by Matthew Haas
     github: https://github.com/wedge1020/v32lua
   ```

   (La première ligne montre le nom de la commande que vous avez tapée, suivi de
   la version. Votre version peut être plus récente que celle que décrit cette
   série.)

2. **Les outils de compilation sont dans le PATH.**

   ```sh
   # Linux, macOS
   for t in v32lua assemble packrom png2vircon wav2vircon; do
       command -v $t >/dev/null && echo "ok       $t" || echo "MISSING  $t"
   done
   ```

   ```bat
   rem Windows
   where v32lua assemble packrom png2vircon wav2vircon
   ```

   Chaque nom doit afficher `ok` (ou un chemin sous Windows). En option : recommencez
   pour `v32opt` et `v32sim`.

3. **La bibliothèque d'inclusion est trouvée.** Dans un dossier de brouillon vide :

   ```sh
   printf '%s\n' '--#include "string.lua"' 'function main() end' > inc.lua
   v32lua --no-build-scripts inc.lua
   ```

   Un avertissement indiquant que `main()` n'a pas de `WAIT` est normal. Une erreur qui commence par
   `--#include: could not find 'string.lua'` signifie que la bibliothèque n'est pas
   là où le compilateur cherche ([plus bas](#dépannage)).

4. **L'émulateur démarre** et peut ouvrir un fichier `.v32`. Vous en aurez
   un dans quelques minutes.

5. **La chaîne complète fonctionne.** C'est le vrai test, et c'est la
   première chose que fait le chapitre [3](03-hello-world.fr.md).

## Dépannage

| Symptôme | Cause et remède |
|---|---|
| `v32lua: command not found` (`'v32lua' is not recognized...` sous Windows) | Le dossier qui le contient n'est pas dans le `PATH`, ou le terminal a été ouvert avant que vous ne le modifiiez. Ouvrez un nouveau terminal ; vérifiez avec `echo $PATH` (`echo %PATH%` sous Windows). |
| `Make.sh` s'arrête avec `ERROR: v32lua is needed to build, but was not found in PATH` | La même chose, vue depuis le script généré : il vérifie d'abord la présence de `v32lua`. |
| `assemble: command not found`, `packrom: command not found` | Les DevTools officiels ne sont pas installés, ou leur dossier n'est pas dans le `PATH` ([Étape 1](#étape-1--les-outils-officiels-de-vircon32-et-lémulateur)). |
| `--#include: could not find 'x.lua' ...` suivi d'une liste d'endroits | Le fichier ne se trouve dans aucun des endroits listés dans [Où v32lua trouve sa bibliothèque d'inclusion](#où-v32lua-trouve-sa-bibliothèque-dinclusion). Pour la bibliothèque standard, lancez `sudo make sysinstall`, décompressez un zip de version avec `include/` à côté du binaire, ou faites pointer `V32LUA_INCLUDE` vers le dossier `lib/`. |
| `Could not create the output folder 'obj' (for 'obj/game.asm'): ...` ou `Could not open output file ... for writing` | Le compilateur crée les dossiers de sortie manquants pour `-o`, donc ce message signifie qu'il n'a pas pu : pas de permission, un fichier portant ce nom, ou un disque en lecture seule. La raison suit les deux-points. (Les autres outils, `png2vircon`, `wav2vircon`, `assemble` et `packrom`, ne créent pas de dossiers ; le `Make.sh` généré les crée d'abord.) |
| `Make.sh exists and was not generated by v32lua; leaving it alone` | Un avertissement, pas une erreur : un `Make.sh` sans la marque de v32lua n'est jamais écrasé ([chapitre 4](04-build-pipeline.fr.md#règles-de-régénération)). Ajoutez `--no-build-scripts` pour le faire taire. |
| `Permission denied` en lançant `./Make.sh` | Le bit d'exécution a été perdu (un zip ou un autre système de fichiers). Lancez `chmod +x Make.sh`, ou `bash Make.sh`. |
| `make` échoue avec un message à propos de `flex` ou de `bison` | L'analyseur lexical et l'analyseur syntaxique versionnés ont été vus comme plus anciens que leurs sources (dates de fichier perdues lors d'une copie ou d'un archivage). Lancez `touch src/parser.c inc/parser.h`, attendez une seconde, puis `touch src/lexer.c`, et relancez `make` ; ou installez `flex` et `bison`. |
| `cmake` dit que les compilations dans l'arborescence des sources ne sont pas prises en charge | Lancez `cmake -S . -B build` depuis la racine du projet. Supprimez le `CMakeCache.txt` et le `CMakeFiles/` qui viennent d'être créés à la racine. |
| CMake se plaint du compilateur sous Windows | MSVC n'est pas pris en charge. Utilisez un shell MSYS2 MINGW64 et `-G "MSYS Makefiles"` ([plus haut](#windows--compiler-avec-msys2-et-mingw)). |
| Après `cmake --install --prefix X`, `--#include` cherche encore dans `/usr/local/...` | Le chemin de la bibliothèque est fixé à la *configuration*. Relancez `cmake` avec `-DCMAKE_INSTALL_PREFIX=X`. |
| L'émulateur signale qu'il ne peut pas charger la cartouche ou le BIOS | Vérifiez que vous lui passez un `.v32` (pas un `.vbin` ni un `.asm`), et que le chemin du BIOS de l'émulateur est réglé ; voir sa propre documentation. |
| La chaîne de version diffère de celle de cette série (`20261216-dev`) | Les documents décrivent cette version ; les compilations plus récentes peuvent différer sur de petits points. Le [CHANGELOG](https://github.com/wedge1020/v32lua/blob/main/CHANGELOG.md) liste ce qui a changé. |

Si vous rencontrez quelque chose que ce tableau ne couvre pas, relancez la commande qui échoue
avec `-v` (v32lua affiche chaque étape au fur et à mesure) et ouvrez une *issue* sur le
[dépôt v32lua](https://github.com/wedge1020/v32lua/issues) avec la
sortie.

---

← [1. Introduction](01-introduction.fr.md) · [Index](README.fr.md) · [3. Bonjour, le monde](03-hello-world.fr.md) →
