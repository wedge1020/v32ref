[English](02-installing.md) | [Español](02-installing.es.md) | **Français**

# 2. Installation

Ce chapitre fait fonctionner v32csharp sur votre ordinateur. v32csharp repose sur la chaîne d'outils C, si bien que l'essentiel du travail consiste à installer ce qu'installe la [série v32cc](../v32cc/02-installing.fr.md), puis à ajouter une commande avec son environnement d'exécution et sa bibliothèque. Le chapitre se termine par une liste de vérification et un tableau des échecs que vous avez le plus de chances de rencontrer (chaque message y a été provoqué et recopié d'une exécution réelle).

Vous n'avez rien à installer pour essayer la série : l'IDE à l'adresse [wedge1020.github.io/v32ref/v32csharp](https://wedge1020.github.io/v32ref/v32csharp/) contient les outils, et [Suivre les tutoriels dans l'IDE de v32emu](../v32emu-ide.fr.md) dit ce qui change. Ce chapitre sert à compiler sur votre propre ordinateur.

## Sommaire

- [Ce qu'il vous faut](#ce-quil-vous-faut)
- [Étape 1 : les outils officiels et v32cc](#étape-1--les-outils-officiels-et-v32cc)
- [Étape 2 : v32csharp](#étape-2--v32csharp)
  - [Option A : un zip de version](#option-a--un-zip-de-version)
  - [Option B : compiler à partir des sources](#option-b--compiler-à-partir-des-sources)
  - [Où v32csharp trouve son environnement d'exécution et ses outils](#où-v32csharp-trouve-son-environnement-dexécution-et-ses-outils)
- [Étape 3 : tout mettre dans votre PATH](#étape-3--tout-mettre-dans-votre-path)
- [La page de manuel](#la-page-de-manuel)
- [Vérifiez votre installation](#vérifiez-votre-installation)
- [Dépannage](#dépannage)

## Ce qu'il vous faut

| Outil | Nécessaire pour | Obligatoire ? |
|---|---|---|
| **`v32csharp`** | traduire le C# en C ; exécuter v32cc et v32as ; écrire les scripts de compilation | oui |
| **l'environnement d'exécution et la bibliothèque** (`csrt.h`, `csrt.c`, trois fichiers `.cs`) | compilés dans les cartouches | oui, ils sont livrés avec v32csharp |
| **`v32cc`** (20261224-dev ou plus récent) | compiler le C avec `--hosted` ; écrire la définition de la cartouche | oui |
| **`v32as`** | assembler | oui |
| **`packrom`** | empaqueter la cartouche (DevTools officiels) | oui |
| **`png2vircon`**, **`wav2vircon`** | convertir les images et les sons (DevTools officiels) | si le programme a des lignes `#texture`, `#sound` ou `#tone` |
| **Un émulateur Vircon32** | jouer avec le `.v32` | oui, pour jouer ; `v32sim` peut le remplacer pour les tests |
| **`v32sim`** | un simulateur sans interface avec captures d'écran, statistiques de trames et un débogueur | facultatif, utilisé dans toute cette série |
| **`v32opt`** | l'optimiseur : les options `-O`, et un jumeau optimisé de chaque cartouche | facultatif |

v32csharp est lui-même écrit en C et n'a besoin pour être compilé que d'un compilateur C99 et de `make` : pas de .NET. Ses tests (`make check`) demandent en plus v32cc, v32as, v32sim et Python 3.

## Étape 1 : les outils officiels et v32cc

Suivez le [chapitre 2 de la série v32cc](../v32cc/02-installing.fr.md) jusqu'à sa liste de vérification : il installe les DevTools et l'émulateur officiels de Vircon32 ([Étape 1](../v32cc/02-installing.fr.md#étape-1--les-outils-officiels-de-vircon32-et-lémulateur)), v32cc ([Étape 2](../v32cc/02-installing.fr.md#étape-2--v32cc)), v32as ([Étape 3](../v32cc/02-installing.fr.md#étape-3--lassembleur)) et les outils facultatifs ([Étape 4](../v32cc/02-installing.fr.md#étape-4--les-outils-facultatifs)). Si la liste de vérification de v32cc passe, v32csharp dispose de tout ce sur quoi il s'appuie.

> [!NOTE]
> v32csharp utilise le mode **hosted** de v32cc (`--hosted`), qui lie la bibliothèque C de v32cc, et des fonctions de v32cc que les versions plus anciennes n'ont pas. Il lui faut v32cc 20261224-dev ou plus récent.

## Étape 2 : v32csharp

### Option A : un zip de version

Une version publiée de v32csharp est un zip nommé `v32csharp-VERSION-OS-ARCH.zip`, un par système. Le flux de publication du projet les produit, et `make dist` en produit un pour la machine sur laquelle vous compilez. Chacun se décompresse directement dans votre dossier `v32tools` :

```text
/usr/local/Vircon32/v32tools/          (C:\Program Files\Vircon32\v32tools on Windows)
├── v32csharp                              the translator (v32csharp.exe on Windows)
├── include/v32csharp/                     csrt.h, csrt.c, System.cs, Collections.cs, Vircon32.cs
├── LICENSE
└── docs/v32csharp/                        README.md, CHANGELOG.md, docs/, man/
```

```sh
$ sudo unzip v32csharp-VERSION-linux-x86_64.zip -d /usr/local/Vircon32/v32tools
$ /usr/local/Vircon32/v32tools/v32csharp --version
v32csharp 20270101-release
```

v32csharp trouve l'environnement d'exécution et la bibliothèque dans `include/v32csharp/`, à côté de lui : gardez les deux ensemble.

### Option B : compiler à partir des sources

Les sources sont fournies sous la forme `v32csharp-project-YYYYMMDD.zip`. Les parties qui comptent après la compilation :

```text
v32csharp/
├── bin/v32csharp                 the translator, after make
├── lib/v32csharp/                the run time (csrt.h, csrt.c) and the library (.cs)
├── man/man1/v32csharp.1          the manual page
├── docs/SUBSET.md            the language
├── docs/USAGE.md             the command and the workflow
├── samples/                  hello.cs, and catch.cs, a small game
└── tests/                    make check
```

Sous Linux, macOS et les BSD :

```sh
$ cd v32csharp
$ make
cc -O2 -g -Wall -Wextra -Wno-unused-parameter -Wno-sign-compare -Wno-missing-field-initializers -std=gnu99 -Iinc -c src/util.c -o build/util.o
...
$ bin/v32csharp --version
v32csharp 20270101-release
```

(Sous les BSD, utilisez `gmake`.) Pour l'installer avec son environnement d'exécution et sa page de manuel :

```sh
$ sudo make sysinstall      # /usr/local/bin/v32csharp, the run time in /usr/local/Vircon32/v32tools/include/v32csharp,
                            # the docs in /usr/local/Vircon32/v32tools/docs/v32csharp, the manual page in /usr/local/share/man
$ make install              # or into your home folder: ~/bin/v32csharp, ~/share/v32csharp/lib, ~/man, ~/share/doc/v32csharp
```

`make sysuninstall` et `make uninstall` les retirent. CMake fonctionne aussi, dans un dossier de compilation autre que `build/`, qu'utilise le Makefile :

```sh
cmake -S . -B build-cmake
cmake --build build-cmake
sudo cmake --install build-cmake      # the same layout as make sysinstall
```

Sous Windows, compilez dans le shell MinGW de MSYS2 comme le décrit le [chapitre v32cc](../v32cc/02-installing.fr.md#windows--compiler-avec-msys2-et-mingw) pour v32cc : `make` donne `bin/v32csharp.exe`. Laissez `lib\v32csharp\` et `bin\` à leur place, ou utilisez `make dist` et décompressez son zip comme dans l'option A.

Pour vérifier la compilation face à la console, lancez les tests. Ils construisent une cartouche avec chaque programme de test, l'exécutent dans v32sim et comparent l'écran texte à celui attendu :

```sh
$ make check
...
42 passed, 0 failed
```

### Où v32csharp trouve son environnement d'exécution et ses outils

`v32csharp` cherche son environnement d'exécution et sa bibliothèque :

1. dans le dossier que nomme `$V32CSHARP_LIB`, si elle est définie ;
2. à côté du programme `v32csharp`, dans le premier de `../lib/v32csharp/` (l'arbre des sources), `include/v32csharp/` (un zip de version), `../Vircon32/v32tools/include/v32csharp/` (`make sysinstall`) et `../share/v32csharp/lib/` (`make install`) qui les contient ;
3. dans le dossier pour l'installation duquel il a été compilé.

`v32csharp --print-runtime-dir` affiche le dossier qu'il utilise.

Quand il exécute v32cc, v32as ou v32opt, il utilise, dans l'ordre : `--cc=PATH`, `--as=PATH` ou `--opt=PATH` sur la ligne de commande ; `$V32CC`, `$V32AS` ou `$V32OPT` ; un programme de ce nom dans le même dossier que `v32csharp` ; et enfin `PATH`.

## Étape 3 : tout mettre dans votre PATH

Les scripts qu'écrit `v32csharp` appellent par leur nom `v32csharp`, `v32as`, `packrom`, `png2vircon`, `wav2vircon` et, s'il est là, `v32opt`. Ajoutez à votre `PATH` les dossiers qui les contiennent. Avec les emplacements habituels :

```sh
# ~/.bashrc, ~/.zshrc or ~/.profile
export PATH="/usr/local/Vircon32/DevTools:/usr/local/Vircon32/v32tools/bin:$PATH"
```

```bat
REM Windows: System Properties, Environment Variables, Path; or for this window only:
set PATH=C:\Program Files\Vircon32\DevTools;C:\Program Files\Vircon32\v32tools\bin;%PATH%
```

Un zip de version place `v32csharp` dans `v32tools` même : ajoutez donc aussi ce dossier (`/usr/local/Vircon32/v32tools`, ou `C:\Program Files\Vircon32\v32tools`). `make sysinstall` le place dans `/usr/local/bin` et `make install` dans `~/bin`.

## La page de manuel

```sh
$ man v32csharp                          # after make sysinstall (or make install, with ~/man on MANPATH)
$ man ./man/man1/v32csharp.1             # from the source folder
$ man docs/v32csharp/man/man1/v32csharp.1    # from the v32tools folder of a release zip
```

La page énumère les options et les lignes de cartouche. Le langage est décrit dans `docs/SUBSET.md`, et la façon de travailler dans `docs/USAGE.md`.

## Vérifiez votre installation

Exécutez chaque ligne ; le commentaire dit à quoi vous attendre.

```sh
$ v32csharp --version                    # v32csharp 20270101-release
$ v32csharp --print-runtime-dir          # the folder that holds csrt.h
$ v32cc --version                    # v32cc 20261224-dev or later
$ v32as --version                    # a version line
$ command -v packrom png2vircon wav2vircon    # three paths
$ v32sim --version                   # optional
```

Compilez ensuite le premier exemple du [chapitre 3](03-hello-world.fr.md) à partir des exemples de la série :

```sh
$ cd examples/hello
$ v32csharp hello.cs -o obj/hello.vbin --rom-xml=obj/hello.xml && ./Make.sh
...
BUILD SUCCESSFUL
$ ls bin
hello.v32  helloOpt.v32
```

(`helloOpt.v32` est présent quand `v32opt` est installé.) Ouvrez `bin/hello.v32` dans l'émulateur, ou exécutez-le sans interface avec v32sim et regardez l'écran texte :

```sh
$ v32sim -r -q --max-frames=10 --console bin/hello.v32
Hello, Vircon32!
1 x 7 = 7
2 x 7 = 14
3 x 7 = 21
Press any key to continue
```

## Dépannage

| Message | Cause | Solution |
|---|---|---|
| `v32csharp: command not found` | son dossier n'est pas dans le `PATH` | [Étape 3](#étape-3--tout-mettre-dans-votre-path) |
| `v32csharp: cannot find the library (lib/v32csharp/System.cs); set V32CSHARP_LIB` | `v32csharp` a été copié loin de son environnement d'exécution | installez-le avec `make sysinstall` ou `make install`, gardez ensemble le programme et son environnement d'exécution comme dans le zip ou l'arbre des sources, ou donnez à `V32CSHARP_LIB` le dossier qui contient `csrt.h` |
| `v32csharp: cannot run v32cc` | v32cc n'est pas dans le `PATH` (ou `--cc`/`$V32CC` nomment quelque chose qui n'existe pas) | installez v32cc, ou désignez-le avec `--cc=` |
| `v32csharp: cannot run v32as` | la même chose, pour v32as | installez v32as, ou désignez-le avec `--as=` |
| `ERROR: packrom is needed to build, but was not found in PATH` (de `Make.sh`) | les DevTools ne sont pas dans le `PATH` | [Étape 3](#étape-3--tout-mettre-dans-votre-path) |
| `png2vircon: error: cannot open input file "nothere.png"` (de `Make.sh`) | une ligne `#texture` nomme un fichier absent | corrigez le chemin ; il est relatif au dossier du fichier `.cs` |
| `v32csharp: error: the program has no static Main method` | aucun fichier de la ligne de commande n'en a | nommez le fichier qui contient `static void Main()` |
| `bounce.cs:17: error: 'Ball' is not defined here` | un fichier source manque sur la ligne de commande | nommez tous les fichiers : `v32csharp bounce.cs Ball.cs ...` |
| `tl.cs:2: error: expected a class, struct, interface, enum or delegate, found 'var' (top-level statements are not supported: put them in static void Main())` | des instructions hors d'une classe | placez-les dans `static void Main()`, dans une classe |
| `t.cs:2: error: try/catch needs exceptions, which are off: compile with --exceptions` | `try`/`catch` sans l'option | ajoutez `--exceptions` ([chapitre 15](15-saves-and-errors.fr.md)) |

Les erreurs de votre programme ont la forme `FICHIER:LIGNE: error: ...`, et rien n'est écrit tant qu'elles ne sont pas corrigées.

---

← [1. Introduction](01-introduction.fr.md) · [Index](README.fr.md) · [3. Hello, world](03-hello-world.fr.md) →
