[English](02-installing.md) | [Español](02-installing.es.md) | **Français**

# 2. Installation

Ce chapitre fait fonctionner V32BASIC sur votre ordinateur. V32BASIC repose sur la chaîne d'outils C : l'essentiel du travail consiste donc à installer ce qu'installe la [série v32cc](../v32cc/02-installing.fr.md), puis à ajouter une commande et sa bibliothèque d'exécution. Le chapitre se termine par une liste de vérification et un tableau des échecs que vous risquez le plus de rencontrer (chaque message qui y figure a été provoqué et copié depuis une exécution réelle).

## Sommaire

- [Ce qu'il vous faut](#ce-quil-vous-faut)
- [Étape 1 : les outils officiels et v32cc](#étape-1--les-outils-officiels-et-v32cc)
- [Étape 2 : V32BASIC](#étape-2--v32basic)
  - [Option A : un zip de version](#option-a--un-zip-de-version)
  - [Option B : compiler depuis les sources](#option-b--compiler-depuis-les-sources)
  - [Où v32basic trouve son environnement d'exécution et ses outils](#où-v32basic-trouve-son-environnement-dexécution-et-ses-outils)
- [Étape 3 : tout mettre dans votre PATH](#étape-3--tout-mettre-dans-votre-path)
- [La page de manuel](#la-page-de-manuel)
- [Vérifiez votre installation](#vérifiez-votre-installation)
- [Dépannage](#dépannage)

## Ce qu'il vous faut

| Outil | Sert à | Obligatoire ? |
|---|---|---|
| **`v32basic`** | traduire le BASIC en C ; lancer v32cc et v32as ; écrire les scripts de compilation | oui |
| **`lib/v32basic/`** (`basrt.h`, `basrt.c`) | l'environnement d'exécution BASIC, compilé dans chaque cartouche | oui, il est fourni avec v32basic |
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

Une version de V32BASIC est un zip nommé `v32basic-project-YYYYMMDD.zip`. Il contient les sources ; compilez-les comme dans l'option B. Les parties qui comptent après la compilation :

```text
v32basic/
├── bin/v32basic              le traducteur, après make
├── lib/v32basic/basrt.h      l'environnement d'exécution, compilé dans chaque cartouche
├── lib/v32basic/basrt.c
├── man/man1/v32basic.1       la page de manuel
├── docs/USAGE.md             le dialecte, sur une seule page
├── samples/                  petits programmes : classic.bas, guess.bas, shapes.bas, sprites.bas, catch.bas
└── tests/                    make check, et mkcart.py (un petit empaqueteur de cartouches pour les tests)
```

### Option B : compiler depuis les sources

Sous Linux, macOS et les BSD :

```sh
$ cd v32basic
$ make
cc -O2 -g -Wall -Wextra -Wno-unused-parameter -Wno-sign-compare -std=gnu99 -Iinc -c src/util.c -o build/util.o
...
$ bin/v32basic --version
V32BASIC 20261217-dev
```

(Sous FreeBSD et OpenBSD, utilisez `gmake`.) Pour l'installer avec son environnement d'exécution et sa page de manuel :

```sh
$ sudo make install                         # /usr/local/bin, /usr/local/lib/v32basic, /usr/local/share/man
$ make install PREFIX=$HOME/.local          # ou dans votre dossier personnel
```

Sous Windows, compilez dans le shell MSYS2 MinGW comme le décrit le [chapitre de v32cc](../v32cc/02-installing.fr.md#windows--compiler-avec-msys2-et-mingw) pour v32cc : `make` produit `bin/v32basic.exe`. Gardez `lib\v32basic\` à côté de `bin\` (voir la section suivante).

Pour vérifier la compilation sur la console, lancez les tests. Ils compilent chaque programme de test en une cartouche, l'exécutent dans v32sim et comparent l'écran texte avec ce qui est attendu :

```sh
$ make check
...
26 passed, 0 failed
```

### Où v32basic trouve son environnement d'exécution et ses outils

`v32basic` cherche `basrt.h` et `basrt.c` :

1. dans le dossier désigné par `$V32BASIC_LIB`, si cette variable est définie ;
2. dans `../lib/v32basic/` à côté du programme `v32basic` (donc les `bin/` et `lib/` de l'arborescence des sources, ou `/usr/local/bin` et `/usr/local/lib/v32basic` après `make install`).

Quand il lance v32cc et v32as (pour `-o x.asm` ou `-o x.vbin`), il utilise, dans l'ordre : `--cc=PATH` et `--as=PATH` sur la ligne de commande ; `$V32CC` et `$V32AS` ; un `v32cc` et un `v32as` situés dans le même dossier que `v32basic` ; et enfin `PATH`.

## Étape 3 : tout mettre dans votre PATH

Les scripts qu'écrit `v32basic` appellent par leur nom `v32basic`, `v32as`, `packrom`, `png2vircon`, `wav2vircon` et, s'il est présent, `v32opt`. Mettez les dossiers qui les contiennent dans votre `PATH`. Avec les emplacements habituels :

```sh
# ~/.bashrc, ~/.zshrc ou ~/.profile
export PATH="/usr/local/Vircon32/DevTools:/usr/local/Vircon32/v32tools/bin:$PATH"
```

```bat
REM Windows : Propriétés système, Variables d'environnement, Path ; ou pour cette fenêtre seulement :
set PATH=C:\Program Files\Vircon32\DevTools;C:\Program Files\Vircon32\v32tools\bin;%PATH%
```

Si vous installez V32BASIC ailleurs, ajoutez aussi son dossier `bin`.

## La page de manuel

```sh
$ man v32basic                       # après make install
$ man ./man/man1/v32basic.1          # depuis le dossier des sources
```

La page liste les options. Le dialecte complet, instruction par instruction, se trouve dans `docs/USAGE.md`.

## Vérifiez votre installation

Lancez chaque ligne ; le commentaire indique ce qu'il faut attendre.

```sh
$ v32basic --version                 # V32BASIC 20261217-dev
$ v32cc --version                    # v32cc 20261208-dev ou plus récent
$ v32as --version                    # v32as 20261207-release ou plus récent
$ command -v packrom png2vircon wav2vircon    # trois chemins
$ v32sim --version                   # facultatif : v32sim 20261212-dev ou plus récent
```

Compilez ensuite le premier exemple du [chapitre 3](03-hello-world.fr.md) à partir des exemples de la série :

```sh
$ cd examples/hello
$ v32basic hello.bas -o obj/hello.vbin --rom-xml=obj/hello.xml && ./Make.sh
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
| `v32basic: command not found` | son dossier `bin` n'est pas dans le `PATH` | [Étape 3](#étape-3--tout-mettre-dans-votre-path) |
| `v32basic: cannot find the run-time library (basrt.h); set V32BASIC_LIB` | `v32basic` a été copié loin de son `lib/v32basic/` | installez-le avec `make install`, gardez `bin/` et `lib/` ensemble, ou faites pointer `V32BASIC_LIB` vers le dossier qui contient `basrt.h` |
| `v32basic: cannot run v32cc` | v32cc n'est pas dans le `PATH` (ou `--cc`/`$V32CC` désignent quelque chose qui n'existe pas) | installez v32cc, ou indiquez-le avec `--cc=` |
| `v32basic: cannot run v32as` | la même chose, pour v32as | installez v32as, ou indiquez-le avec `--as=` |
| `ERROR: packrom is needed to build, but was not found in PATH` (venant de `Make.sh`) | les DevTools ne sont pas dans le `PATH` | [Étape 3](#étape-3--tout-mettre-dans-votre-path) |
| `hello.bas:1: error: string without its closing quote` | une erreur dans le programme | les erreurs ont la forme `FILE:LINE: error: ...` ; rien n'est écrit tant qu'elles ne sont pas corrigées |
| l'émulateur n'affiche rien | le `.vbin` a été empaqueté sans sa définition, ou une ancienne cartouche a été ouverte | recompilez avec `./Make.sh` et ouvrez `bin/NAME.v32` |

---

← [1. Introduction](01-introduction.fr.md) · [Index](README.fr.md) · [3. Hello, world](03-hello-world.fr.md) →
