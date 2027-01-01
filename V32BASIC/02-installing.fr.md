[English](02-installing.md) | [Español](02-installing.es.md) | **Français**

# 2. Installation

Ce chapitre fait fonctionner V32BASIC sur votre ordinateur. V32BASIC repose sur la chaîne d'outils C : l'essentiel du travail consiste donc à installer ce qu'installe la [série v32cc](../v32cc/02-installing.fr.md), puis à ajouter une commande et sa bibliothèque d'exécution. Le chapitre se termine par une liste de vérification et un tableau des échecs que vous risquez le plus de rencontrer (chaque message qui y figure a été provoqué et copié depuis une exécution réelle).

Vous n'avez rien à installer pour essayer la série : l'IDE à l'adresse [wedge1020.github.io/v32ref/V32BASIC](https://wedge1020.github.io/v32ref/V32BASIC/) contient les outils, et [Suivre les tutoriels dans l'IDE de v32emu](../v32emu-ide.fr.md) dit ce qui change. Ce chapitre sert à compiler sur votre propre ordinateur.

## Sommaire

- [Ce qu'il vous faut](#ce-quil-vous-faut)
- [Étape 1 : les outils officiels et v32cc](#étape-1--les-outils-officiels-et-v32cc)
- [Étape 2 : V32BASIC](#étape-2--v32basic)
  - [Option A : un zip de version](#option-a--un-zip-de-version)
  - [Option B : compiler depuis les sources](#option-b--compiler-depuis-les-sources)
  - [Où V32BASIC trouve son environnement d'exécution et ses outils](#où-v32basic-trouve-son-environnement-dexécution-et-ses-outils)
- [Étape 3 : tout mettre dans votre PATH](#étape-3--tout-mettre-dans-votre-path)
- [La page de manuel](#la-page-de-manuel)
- [Vérifiez votre installation](#vérifiez-votre-installation)
- [Dépannage](#dépannage)

## Ce qu'il vous faut

| Outil | Sert à | Obligatoire ? |
|---|---|---|
| **`V32BASIC`** | traduire le BASIC en C ; lancer v32cc et v32as ; écrire les scripts de compilation | oui |
| **l'environnement d'exécution** (`basrt.h`, `basrt.c`) | l'environnement d'exécution BASIC, compilé dans chaque cartouche | oui, il est fourni avec V32BASIC |
| **`v32cc`** (20261208 ou plus récent) | compiler le C avec `--hosted` ; écrire la définition de la cartouche | oui |
| **`v32as`** | assembler | oui |
| **`packrom`** | empaqueter la cartouche (DevTools officiels) | oui |
| **`png2vircon`**, **`wav2vircon`** | convertir les images et les sons (DevTools officiels) | si le programme utilise `TEXTURE` ou `SOUNDFILE` |
| **Un émulateur Vircon32** | jouer au `.v32` | oui, pour jouer ; `v32sim` peut le remplacer pour les tests |
| **`v32sim`** | un simulateur sans affichage avec captures d'écran, statistiques de trames et débogueur | facultatif, utilisé tout au long de cette série |
| **`v32opt`** | une jumelle optimisée de chaque cartouche, produite par le script de compilation | facultatif |

V32BASIC est lui-même écrit en C (`-std=gnu99`) et n'a besoin que d'un compilateur C et de `make` pour être compilé. Ses tests (`make check`) nécessitent aussi v32cc, v32as et v32sim, ainsi que Python 3.

## Étape 1 : les outils officiels et v32cc

Suivez le [chapitre 2 de la série v32cc](../v32cc/02-installing.fr.md) jusqu'à sa liste de vérification : il installe les DevTools officiels et l'émulateur Vircon32 ([Étape 1](../v32cc/02-installing.fr.md#étape-1--les-outils-officiels-de-vircon32-et-lémulateur)), v32cc ([Étape 2](../v32cc/02-installing.fr.md#étape-2--v32cc)), v32as ([Étape 3](../v32cc/02-installing.fr.md#étape-3--lassembleur)) et les outils facultatifs ([Étape 4](../v32cc/02-installing.fr.md#étape-4--les-outils-facultatifs)). Si la liste de vérification de v32cc passe, V32BASIC dispose de tout ce sur quoi il repose.

> [!NOTE]
> V32BASIC utilise le mode **hébergé** de v32cc (`--hosted`), qui lie la bibliothèque C de v32cc : `malloc` et `free` gèrent les chaînes et les tableaux du BASIC, et `<v32card.h>` gère la carte mémoire. Tout v32cc à partir de 20261208 dispose des deux.

## Étape 2 : V32BASIC

### Option A : un zip de version

Une version compilée de V32BASIC est un zip nommé `V32BASIC-VERSION-OS-ARCH.zip` (par exemple `V32BASIC-20270101-release-linux-x86_64.zip`), un par système : Windows, macOS, Linux, Raspberry Pi et, quand leurs compilations réussissent, OpenBSD et Haiku. Le processus de publication du projet les produit, et `make dist` en produit un pour la machine sur laquelle vous compilez. Chacun se décompresse directement dans votre dossier `v32tools` :

```text
/usr/local/Vircon32/v32tools/          (C:\Program Files\Vircon32\v32tools sous Windows)
├── V32BASIC                           le traducteur (V32BASIC.exe sous Windows)
├── include/V32BASIC/basrt.h           l'environnement d'exécution, compilé dans chaque cartouche
├── include/V32BASIC/basrt.c
├── LICENSE
└── docs/V32BASIC/                     README.md, CHANGELOG.md, docs/USAGE.md, man/man1/V32BASIC.1
```

```sh
$ sudo unzip V32BASIC-20270101-release-linux-x86_64.zip -d /usr/local/Vircon32/v32tools
$ /usr/local/Vircon32/v32tools/V32BASIC --version
V32BASIC 20270101-release
```

V32BASIC trouve l'environnement d'exécution dans `include/V32BASIC/`, à côté de lui-même : gardez donc les deux ensemble.

### Option B : compiler depuis les sources

Les sources sont fournies sous la forme `V32BASIC-project-YYYYMMDD.zip`. Les parties qui comptent après la compilation :

```text
V32BASIC/
├── bin/V32BASIC              le traducteur, après make
├── lib/V32BASIC/basrt.h      l'environnement d'exécution, compilé dans chaque cartouche
├── lib/V32BASIC/basrt.c
├── man/man1/V32BASIC.1       la page de manuel
├── docs/USAGE.md             le dialecte, sur une seule page
├── samples/                  petits programmes : classic.bas, guess.bas, shapes.bas, sprites.bas, catch.bas
└── tests/                    make check, et mkcart.py (un petit empaqueteur de cartouches pour les tests)
```

Sous Linux, macOS et les BSD :

```sh
$ cd V32BASIC
$ make
cc -O2 -g -Wall -Wextra -Wno-unused-parameter -Wno-sign-compare -std=gnu99 -Iinc -c src/util.c -o build/util.o
...
$ bin/V32BASIC --version
V32BASIC 20270101-release
```

(Sous FreeBSD et OpenBSD, utilisez `gmake`.) Pour l'installer avec son environnement d'exécution et sa page de manuel :

```sh
$ sudo make sysinstall      # /usr/local/bin/V32BASIC, l'environnement d'exécution dans /usr/local/Vircon32/v32tools/include/V32BASIC,
                            # les documents dans /usr/local/Vircon32/v32tools/docs/V32BASIC, la page de manuel dans /usr/local/share/man
$ make install              # ou dans votre dossier personnel : ~/bin/V32BASIC, ~/share/V32BASIC/lib, ~/man
```

`make sysuninstall` et `make uninstall` les retirent. CMake fonctionne aussi (`cmake -S . -B build && cmake --build build && sudo cmake --install build`, avec la même organisation que `make sysinstall`).

Sous Windows, compilez dans le shell MSYS2 MinGW comme le décrit le [chapitre de v32cc](../v32cc/02-installing.fr.md#windows--compiler-avec-msys2-et-mingw) pour v32cc : `make` produit `bin/V32BASIC.exe`. Gardez `lib\V32BASIC\` à côté de `bin\`, ou utilisez `make dist` et décompressez son zip comme dans l'option A.

Pour vérifier la compilation sur la console, lancez les tests. Ils compilent chaque programme de test en une cartouche, l'exécutent dans v32sim et comparent l'écran texte avec ce qui est attendu :

```sh
$ make check
...
34 passed, 0 failed
```

> [!NOTE]
> Avant 20261217, la commande s'appelait `v32basic`, en minuscules. Les scripts qu'elle écrivait (`Make.sh`, `Make.bat`) sont toujours reconnus et réécrits par `--rom-xml` ; un script ou un Makefile à vous qui lance `v32basic` doit être modifié pour lancer `V32BASIC`.

### Où V32BASIC trouve son environnement d'exécution et ses outils

`V32BASIC` cherche `basrt.h` et `basrt.c` :

1. dans le dossier désigné par `$V32BASIC_LIB`, si cette variable est définie ;
2. à côté du programme `V32BASIC`, dans le premier de `../lib/V32BASIC/` (l'arborescence des sources), `include/V32BASIC/` (un zip de version), `../Vircon32/v32tools/include/V32BASIC/` (`make sysinstall`) et `../share/V32BASIC/lib/` (`make install`) qui les contient ;
3. dans le dossier où il a été installé.

`V32BASIC --print-runtime-dir` affiche le dossier qu'il utilise.

Quand il lance v32cc et v32as (pour `-o x.asm` ou `-o x.vbin`), il utilise, dans l'ordre : `--cc=PATH` et `--as=PATH` sur la ligne de commande ; `$V32CC` et `$V32AS` ; un `v32cc` et un `v32as` situés dans le même dossier que `V32BASIC` ; et enfin `PATH`.

## Étape 3 : tout mettre dans votre PATH

Les scripts qu'écrit `V32BASIC` appellent par leur nom `V32BASIC`, `v32as`, `packrom`, `png2vircon`, `wav2vircon` et, s'il est présent, `v32opt`. Mettez les dossiers qui les contiennent dans votre `PATH`. Avec les emplacements habituels :

```sh
# ~/.bashrc, ~/.zshrc ou ~/.profile
export PATH="/usr/local/Vircon32/DevTools:/usr/local/Vircon32/v32tools/bin:$PATH"
```

```bat
REM Windows : Propriétés système, Variables d'environnement, Path ; ou pour cette fenêtre seulement :
set PATH=C:\Program Files\Vircon32\DevTools;C:\Program Files\Vircon32\v32tools\bin;%PATH%
```

Un zip de version place `V32BASIC` dans `v32tools` même : ajoutez donc aussi ce dossier (`/usr/local/Vircon32/v32tools`, ou `C:\Program Files\Vircon32\v32tools`). `make sysinstall` le place dans `/usr/local/bin` et `make install` dans `~/bin` ; si vous installez V32BASIC ailleurs, ajoutez son dossier `bin`.

## La page de manuel

```sh
$ man V32BASIC                       # après make sysinstall (ou make install, avec ~/man dans MANPATH)
$ man ./man/man1/V32BASIC.1          # depuis le dossier des sources
$ man docs/V32BASIC/man/man1/V32BASIC.1   # depuis le dossier v32tools d'un zip de version
```

La page liste les options. Le dialecte complet, instruction par instruction, se trouve dans `docs/USAGE.md`.

## Vérifiez votre installation

Lancez chaque ligne ; le commentaire indique ce qu'il faut attendre.

```sh
$ V32BASIC --version                 # V32BASIC 20270101-release
$ v32cc --version                    # v32cc 20261208-dev ou plus récent
$ v32as --version                    # v32as 20261207-release ou plus récent
$ command -v packrom png2vircon wav2vircon    # trois chemins
$ v32sim --version                   # facultatif : v32sim 20261212-dev ou plus récent
```

Compilez ensuite le premier exemple du [chapitre 3](03-hello-world.fr.md) à partir des exemples de la série :

```sh
$ cd examples/hello
$ V32BASIC hello.bas -o obj/hello.vbin --rom-xml=obj/hello.xml && ./Make.sh
...
BUILD SUCCESSFUL
$ ls bin
hello.v32
```

Ouvrez `bin/hello.v32` dans l'émulateur : il affiche « Hello, world! » puis, au bout d'un moment, « Press any key to continue ». Ou lancez-le sans affichage avec v32sim et regardez l'écran texte :

```sh
$ v32sim -r -q --max-frames=10 --console bin/hello.v32
Hello, world!
Press any key to continue
```

## Dépannage

| Message | Cause | Solution |
|---|---|---|
| `V32BASIC: command not found` | son dossier `bin` n'est pas dans le `PATH` | [Étape 3](#étape-3--tout-mettre-dans-votre-path) |
| `V32BASIC: cannot find the run-time library (basrt.h); set V32BASIC_LIB` | `V32BASIC` a été copié loin de son environnement d'exécution | installez-le avec `make sysinstall` ou `make install`, gardez le programme et son environnement d'exécution ensemble comme le zip ou l'arborescence des sources les organise, ou faites pointer `V32BASIC_LIB` vers le dossier qui contient `basrt.h` |
| `V32BASIC: cannot run v32cc` | v32cc n'est pas dans le `PATH` (ou `--cc`/`$V32CC` désignent quelque chose qui n'existe pas) | installez v32cc, ou indiquez-le avec `--cc=` |
| `V32BASIC: cannot run v32as` | la même chose, pour v32as | installez v32as, ou indiquez-le avec `--as=` |
| `ERROR: packrom is needed to build, but was not found in PATH` (venant de `Make.sh`) | les DevTools ne sont pas dans le `PATH` | [Étape 3](#étape-3--tout-mettre-dans-votre-path) |
| `hello.bas:1: error: string without its closing quote` | une erreur dans le programme | les erreurs ont la forme `FILE:LINE: error: ...` ; rien n'est écrit tant qu'elles ne sont pas corrigées |
| l'émulateur n'affiche rien | le `.vbin` a été empaqueté sans sa définition, ou une ancienne cartouche a été ouverte | recompilez avec `./Make.sh` et ouvrez `bin/NAME.v32` |

---

← [1. Introduction](01-introduction.fr.md) · [Index](README.fr.md) · [3. Hello, world](03-hello-world.fr.md) →
