[English](02-installing.md) | [Español](02-installing.es.md) | **Français**

# 2. Installation

> **Parcours :** tout le monde.

Ce chapitre installe v32opt et vérifie qu'il fonctionne. v32opt est un petit programme unique sans dépendances, donc l'essentiel du chapitre porte sur des choix qu'on ne fait qu'une fois : un zip tout prêt ou une compilation depuis les sources, où le mettre, les deux scripts utilitaires qui l'accompagnent, le manuel en trois langues, et les suites de tests pour ceux qui veulent vérifier l'outil lui-même.

Les commandes de compilation, d'installation et de test ont été exécutées sous Linux, avec v32opt `20261207-release`. Les étapes pour macOS, Windows et BSD proviennent des fichiers de compilation et du flux de publication du projet, et sont marquées *non testé* là où je n'ai pas pu les exécuter.

## Sommaire

- [Ce qu'il vous faut](#ce-quil-vous-faut)
- [Option A : un zip de publication](#option-a--un-zip-de-publication)
- [Option B : compiler depuis les sources](#option-b--compiler-depuis-les-sources)
  - [Obtenir les sources](#obtenir-les-sources)
  - [Avec make](#avec-make)
  - [Installer ce que vous avez compilé](#installer-ce-que-vous-avez-compilé)
  - [Avec CMake](#avec-cmake)
  - [Avec rien d'autre qu'un compilateur C](#avec-rien-dautre-quun-compilateur-c)
- [Option C : le méta-projet v32tools](#option-c--le-méta-projet-v32tools)
- [Les scripts utilitaires](#les-scripts-utilitaires)
- [Mettez-le dans votre PATH](#mettez-le-dans-votre-path)
- [Le manuel](#le-manuel)
- [Les suites de tests](#les-suites-de-tests)
- [Vérifiez votre installation](#vérifiez-votre-installation)
- [Dépannage](#dépannage)

## Ce qu'il vous faut

| | Nécessaire pour | Obligatoire ? |
|---|---|---|
| **v32opt** | tout ce qui est dans cette série | oui |
| un compilateur C (`gcc` ou `clang`) et `make` | compiler depuis les sources | seulement pour l'option B |
| CMake 3.x | la compilation CMake et sa suite `ctest` | non : `make` suffit |
| Python 3 | les scripts utilitaires et les bancs d'essai et de test | seulement pour ceux-ci (chapitres 14, 18, 20) |
| un compilateur, un assembleur et `packrom` | transformer l'assembleur optimisé en cartouche | à partir du chapitre 4 ; le chapitre 3 n'en a pas besoin |
| v32sim | mesurer et comparer des compilations | à partir du chapitre 5 |

> [!NOTE]
> Par convention, les outils communautaires vivent dans un dossier nommé `v32tools` à côté des `DevTools` officiels : `/usr/local/Vircon32/v32tools` sous Linux et macOS, `C:\Program Files\Vircon32\v32tools` sous Windows. Les zips de publication de v32opt se décompressent selon cette organisation et son installation CMake sous Windows l'utilise ; rien d'autre ne l'exige.

## Option A : un zip de publication

Le projet v32opt produit un zip par système, nommé `v32opt-<version>-<os>-<arch>.zip` : Windows (`x86_64`, `arm64`), macOS (`x86_64` pour Intel, `arm64` pour Apple silicon), Linux (`x86_64`, `arm64`, et `armv7`, `armv8` pour le Raspberry Pi), ainsi qu'OpenBSD et Haiku quand ces compilations optionnelles réussissent. Un fichier `SHA256SUMS.txt` placé à côté vous permet de vérifier un téléchargement :

```sh
sha256sum -c --ignore-missing SHA256SUMS.txt      # Linux ; sous macOS : shasum -a 256 -c
```

Chaque zip se décompresse directement dans votre dossier `v32tools` :

```text
v32opt                 (v32opt.exe on Windows)
v32prof.py             the helper scripts (zips from 20261204-dev on)
v32srcmark.py
LICENSE
docs/v32opt/           README.md, README.es.md, README.fr.md, USAGE.md,
                       doc/*.md (the technical notes), v32opt.1, v32opt.es.1, v32opt.fr.1
```

Cherchez sur la [page des publications](https://github.com/wedge1020/v32opt/releases) la version que décrit cette série, `20261207-release`. S'il n'y a pas de zip pour votre système, utilisez l'option B : chaque version est aussi disponible en sources.

*Non testé ici :* télécharger et exécuter les zips. Sous macOS, un binaire téléchargé avec un navigateur peut être bloqué par Gatekeeper la première fois ; compiler depuis les sources évite ce problème.

## Option B : compiler depuis les sources

### Obtenir les sources

```sh
git clone https://github.com/wedge1020/v32opt
cd v32opt
git switch dev          # les versions -dev vivent sur la branche dev
```

(*Non exécuté ici* : ce chapitre a été construit à partir d'une copie des sources.) N'importe quel instantané de l'arborescence des sources fonctionne de la même façon, par exemple un zip de celle-ci.

### Avec make

`make` compile le binaire dans `bin/` :

```sh
$ make
make -C src
make[1]: Entering directory '.../v32opt/src'
gcc -Wall -Wextra -Wno-format-truncation -O2 -I. -I../inc -MMD -MP -c main.c -o main.o
...
gcc -Wall -Wextra -Wno-format-truncation -O2 -I. -I../inc -o ../bin/v32opt main.o args.o ... -lm
make[1]: Leaving directory '.../v32opt/src'
$ bin/v32opt --version
bin/v32opt 20261207-release
Assembly Optimizer targeting Vircon32 (v32opt) by Matthew Haas
  github: https://github.com/wedge1020/v32opt
```

(Raccourci : il y a une ligne `gcc` par fichier source, 40 en tout.) Cela prend quelques secondes et n'affiche aucun avertissement. Sous Windows, le binaire est `bin/v32opt.exe`, compilé depuis un shell MSYS2 MinGW (*non testé*). Sous les BSD, utilisez `gmake` (*non testé*).

### Installer ce que vous avez compilé

Il y a deux cibles d'installation, comme dans les autres v32tools.

**Pour vous-même :** `make install` copie le binaire dans votre propre `~/bin` (ou `~/bin/bin.<arch>` si vous y gardez un dossier par architecture), en créant `~/bin` s'il n'existe pas, et place les deux scripts utilitaires à côté :

```sh
$ make install
Installing v32opt to ~/bin/ (created)
  with the helper scripts: v32prof.py v32srcmark.py
```

`make uninstall` supprime à nouveau les trois fichiers.

**Pour tout le monde :** `sudo make sysinstall` installe dans `/usr/local/bin`, avec la page de manuel dans `/usr/local/share/man/man1`. `PREFIX=` change la racine et `DESTDIR=` prépare le tout pour un paquet ; `DEST_LANG=es` ou `DEST_LANG=fr` installe la page de manuel espagnole ou française sous le nom simple, pour que `man v32opt` l'affiche. Ici avec un autre préfixe, pour se passer de `sudo` :

```sh
$ make sysinstall PREFIX=/tmp/inst/usr
install -d /tmp/inst/usr/bin /tmp/inst/usr/share/man/man1
install -m 755 bin/v32opt /tmp/inst/usr/bin/v32opt
install -m 755 scripts/v32prof.py scripts/v32srcmark.py /tmp/inst/usr/bin/
install -m 644 man/v32opt.1 /tmp/inst/usr/share/man/man1/v32opt.1
Installed v32opt and v32prof.py v32srcmark.py to /tmp/inst/usr/bin and its manual page (en) to /tmp/inst/usr/share/man/man1
```

`sudo make sysuninstall` (avec le même `PREFIX`) les supprime.

> [!NOTE]
> L'installation des scripts utilitaires est une nouveauté de `20261204-dev`. Avec un v32opt plus ancien, ils restent dans l'arborescence des sources, sous `scripts/v32prof.py` et `scripts/v32srcmark.py` ; lancez-les depuis là.

### Avec CMake

CMake compile hors de l'arborescence des sources, dans un dossier à lui, et c'est la compilation à utiliser sous Windows. Un `cmake .` dans les sources est refusé, car il écraserait le Makefile écrit à la main :

```sh
$ cmake .
CMake Error at CMakeLists.txt:31 (message):
  v32opt: in-source CMake builds are not supported -- they would overwrite
  the base Makefile.  Build in a separate directory:

      mkdir build && cd build && cmake ..
```

En faisant comme il le dit, l'étape de configuration affiche un résumé de l'emplacement de chaque chose :

```sh
$ mkdir build && cd build && cmake ..
...
-- ******** v32opt ********
-- Version: 20261207-release
-- Target OS: linux 64bit
-- Compiler: /usr/bin/cc
-- Build type: Release
-- Install prefix: /usr/local
--  * executable  -> bin
--  * scripts     -> bin (v32prof.py, v32srcmark.py)
--  * manual page -> share/man/man1 (language: en)
-- Configuring done (0.5s)
-- Generating done (0.0s)
-- Build files have been written to: .../v32opt/build
$ cmake --build .
...
[100%] Built target v32opt
$ ctest
...
100% tests passed, 0 tests failed out of 216
$ sudo cmake --install .
```

`ctest` lance les tests rapides qui n'ont besoin d'aucun autre outil Vircon32 (environ une demi-minute). `cmake --install . --prefix DIR` installe ailleurs, et `cmake --build . --target uninstall` annule la dernière installation. Sous Windows, depuis un shell MSYS2 MinGW, le générateur est `-G "MSYS Makefiles"`, et l'installation va dans `<Program Files>\Vircon32\v32tools\v32opt.exe`, avec le README et la page de manuel sous `v32tools\docs\v32opt\` (*non testé*). Visual C++ ne peut pas compiler v32opt : il lui manque `getopt_long`.

### Avec rien d'autre qu'un compilateur C

Les sources sont du C pur sans étape de configuration, donc une seule commande les compile n'importe où :

```sh
gcc -O2 -Wall -Wextra -Wno-format-truncation -Iinc src/*.c src/peephole/*.c -o v32opt -lm
```

(Sans `-Wno-format-truncation`, gcc affiche dix avertissements sur les longueurs de `snprintf` ; ils sont inoffensifs, et les Makefiles les désactivent.)

## Option C : le méta-projet v32tools

Si vous utilisez plusieurs des outils communautaires, le projet [v32tools](https://github.com/wedge1020/v32tools) compile et installe n'importe quelle sélection d'entre eux en une fois, avec make ou CMake, sous Linux, les BSD, macOS et Windows :

```sh
make bootstrap TOOLS="v32as v32opt v32sim"      # récupérer les sources (sous-modules git)
make build TOOLS="v32as v32opt v32sim"          # les compiler
sudo make sysinstall TOOLS="v32as v32opt v32sim"
```

(*Non exécuté ici.*) Un `make` seul y affiche son aide. Sa propre documentation (`docs/USAGE.md`) donne les détails, dont `make import` pour un outil dont vous n'avez qu'une archive. Le résultat est le même v32opt qu'avec l'option B.

## Les scripts utilitaires

Deux scripts Python 3 accompagnent v32opt. Aucun n'est nécessaire pour optimiser ; tous deux n'ont besoin de rien en dehors de la bibliothèque standard de Python.

| Script | Ce qu'il fait | Chapitre |
|---|---|---|
| `v32prof.py` | assemble un programme, l'exécute dans v32sim avec le profileur activé, et écrit un *profil par ligne* (combien de fois chaque ligne du `.asm` s'est exécutée) pour `v32opt --profile` | 18 |
| `v32srcmark.py` | ajoute des marqueurs de lignes source à la sortie du compilateur d'origine, pour qu'une compilation C d'origine optimisée puisse encore être déboguée par ligne de C | 19 |

`v32prof.py` trouve v32as et v32sim grâce aux variables d'environnement `V32AS` et `V32SIM`, sinon dans les dossiers voisins de l'arborescence des sources de v32opt, sinon dans votre `PATH`.

L'arborescence des sources contient aussi `testing/bench/bench.py`, l'outil de banc d'essai (*benchmark*) du [chapitre 18](18-tuning-profiles-and-benchmarks.fr.md#benchpy). Il n'est pas installé : il travaille sur des dossiers de bancs d'essai qui vivent à côté de lui.

## Mettez-le dans votre PATH

Les scripts de compilation et les chapitres appellent `v32opt` par son nom. Vérifiez que votre shell trouve celui que vous avez installé :

```sh
$ command -v v32opt
/home/you/bin/v32opt
```

Si rien ne s'affiche, ajoutez le dossier d'installation au `PATH` dans le fichier de démarrage de votre shell (`~/.bashrc`, `~/.zshrc`, ...), par exemple `export PATH="$HOME/bin:$PATH"`, puis ouvrez un nouveau terminal. Sous Windows, ajoutez `C:\Program Files\Vircon32\v32tools` (ou l'endroit où vous avez décompressé le zip) à la variable d'environnement `Path`.

> [!TIP]
> Les scripts de compilation que génèrent v32as, v32cc, v32c++ et v32lua prennent l'optimiseur dans une variable, `V32OPT`, avant de le chercher dans le `PATH` ([chapitre 4](04-the-optimized-twin.fr.md)). C'est ainsi qu'on essaie un v32opt fraîchement compilé sans l'installer : `V32OPT=$HOME/src/v32opt/bin/v32opt ./Make.sh`, lancé dans le dossier de votre jeu.

## Le manuel

`man v32opt` est la référence complète : chaque option, chaque passe, les codes de sortie et des exemples. La page existe en anglais, en espagnol et en français (`man/v32opt.1`, `man/v32opt.es.1`, `man/v32opt.fr.1`), tout comme le README ; lisez une page sur place, sans l'installer, avec `man ./man/v32opt.es.1`. Les zips de publication contiennent les trois sous `docs/v32opt/`.

`v32opt --help` affiche un résumé de deux pages, de même que `v32opt` sans arguments (qui sort alors avec le code 1, comme pour toute autre erreur d'utilisation).

Les autres documents du projet méritent d'être connus tôt :

| Fichier | Ce que c'est |
|---|---|
| `README.md` | chaque passe, avec des exemples, et chaque option |
| `USAGE.md` | le guide de l'auteur en langage simple : niveaux, vérification, réglage, profilage, bancs d'essai |
| `doc/*.md` | notes techniques : le format des indications, les marqueurs de source, les passes sur les boucles, la vivacité |
| `ISSUES` | les limites connues et les problèmes ouverts |
| `CHANGES.md` | ce que chaque version a changé |

## Les suites de tests

Vous n'avez pas besoin de tester l'optimiseur pour l'utiliser. Si vous le compilez vous-même, ou le modifiez, il existe deux suites.

`ctest` (dans une compilation CMake) lance 247 tests rapides qui n'ont besoin que de v32opt. `make tests` lance la suite unitaire complète, dont une partie assemble et exécute des programmes et a donc besoin d'autres outils : les DevTools officiels (`assemble`, `packrom`) pour une partie, et v32as et v32sim pour une autre. Les parties dont les outils manquent sont sautées avec une remarque, et le reste s'exécute quand même :

```sh
$ make tests
...
testing: skipped (assemble and packrom of the stock Vircon32 DevTools are not in PATH)
...
PASS: long-lines
PASS: output-folders (10 checks)
PASS: promote
...
PASS: callee-save lint (249 runs)
PASS: trigger-max (632 runs)
testing: skipped 15 simulator tests (v32as and v32sim not found: set V32AS and V32SIM, build them next to this project, or put them on the PATH)
PASS: zero-test-comment (2 checks)
...
```

(Raccourci. Le saut des tests du simulateur est une nouveauté de `20261204-dev` ; avant, le premier de ces tests échouait et `make tests` s'arrêtait là. Les noms `make test` et `make check` pour la même chose sont nouveaux aussi ; c'est ce qu'appelle le `make test` du méta-projet v32tools.) La suite des marqueurs de source, vers la fin, prend plusieurs minutes. Le [chapitre 20](20-inside-v32opt.fr.md#les-tests) explique les types de tests.

## Vérifiez votre installation

| Vérification | Commande | Résultat attendu |
|---|---|---|
| il s'exécute | `v32opt --version` | `v32opt 20261207-release` (ou plus récent) sur la première ligne |
| c'est bien celui que vous croyez | `command -v v32opt` | le dossier où vous l'avez installé |
| il lit et écrit | `v32opt --help \| head -3` | la ligne d'utilisation |
| le manuel | `man v32opt` | la page, avec `v32opt 20261207-release` dans son pied de page |
| les scripts (optionnel) | `command -v v32prof.py` | à côté de `v32opt` |

Le vrai test est le chapitre suivant, qui n'a besoin de rien d'autre.

## Dépannage

| Symptôme | Cause | Solution |
|---|---|---|
| `v32opt: command not found` | le dossier d'installation n'est pas dans le `PATH` | [Mettez-le dans votre PATH](#mettez-le-dans-votre-path), ou lancez-le par son chemin complet |
| la version est plus ancienne que celle installée | une autre copie passe en premier dans le `PATH` | `command -v v32opt` indique laquelle ; supprimez-la ou changez l'ordre |
| `v32opt: cannot open input file 'game.asm': No such file or directory` (code 1) | mauvais dossier ou nom de fichier | lancez-le depuis le dossier du fichier, ou donnez le chemin |
| `cannot open output file 'obj/gameOpt.asm'` | un v32opt antérieur à `20261128-dev`, qui ne créait pas les dossiers manquants | `mkdir -p obj`, ou mettez à jour |
| `in-source CMake builds are not supported` | `cmake .` dans l'arborescence des sources | `mkdir build && cd build && cmake ..` |
| la compilation échoue sur `getopt_long` | Visual C++ | utilisez MSYS2 avec MinGW |
| `make tests` affiche `skipped` | les DevTools, ou v32as et v32sim, sont introuvables | normal sans eux ; définissez `V32AS` et `V32SIM` pour lancer ces tests |
| `v32prof.py: command not found` | un v32opt antérieur à `20261204-dev`, qui ne l'installait pas | lancez `scripts/v32prof.py` depuis l'arborescence des sources |
| `man v32opt` ne trouve rien | installé avec `make install` (qui n'installe aucune page de manuel) | `man ./man/v32opt.1` depuis les sources, ou `sysinstall` |

Précédent : [Introduction](01-introduction.fr.md) · Haut : [Index](README.fr.md) · Suivant : [Une première optimisation](03-first-optimization.fr.md)
