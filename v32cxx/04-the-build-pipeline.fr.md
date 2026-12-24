[English](04-the-build-pipeline.md) | [Español](04-the-build-pipeline.es.md) | **Français**

# 4. La chaîne de compilation

Le chapitre 3 a construit des cartouches avec une recette que vous tapiez. Ce chapitre ouvre la recette : les **directives de cartouche** (`#title`, `#titleopt`, `#version`, `#texture`, `#sound`) qui remplacent la paperasse, la définition de cartouche (XML) qu'elles produisent, les **scripts de compilation générés** `Make.sh` et `Make.bat` pas à pas (et le `Makefile` généré), la compilation optimisée, le **choix du compilateur C** (le `compile` officiel ou le `v32cc` de la communauté), les options du préprocesseur `-I` et `-D`, l'**organisation des projets** (à plat, ou avec `src/` et `obj/`, avec plusieurs fichiers sources), l'écriture de **votre propre Makefile**, et la sortie portable `--target=standard`.

Il vous faut le chapitre [3](03-hello-world.fr.md). L'exemple de ce chapitre est [examples/ch04-build/](examples/ch04-build/) : un sprite de vaisseau tiré d'un PNG, que vous déplacez avec la croix directionnelle et qui émet un bip sur A, réparti en trois fichiers sources, avec une texture et un son, pour que chaque partie de la chaîne ait quelque chose à faire. Compilez-le comme l'a enseigné le chapitre 3 :

```sh
cd examples/ch04-build
python3 make_assets.py            # seulement si assets/ manque : écrit assets/ship.png et assets/beep.wav
v32c++ -o obj/main.c src/main.cpp src/ship.cpp && ./Make.sh
```

## Sommaire

- [Les rouages, encore](#les-rouages-encore)
- [Les directives de cartouche](#les-directives-de-cartouche)
  - [La définition de la cartouche (XML)](#la-définition-de-la-cartouche-xml)
  - [Les règles de chemins](#les-règles-de-chemins)
- [Scripts de compilation générés](#scripts-de-compilation-générés)
  - [Make.sh, pas à pas](#makesh-pas-à-pas)
  - [Make.bat](#makebat)
  - [La compilation optimisée](#la-compilation-optimisée)
  - [Règles de régénération](#règles-de-régénération)
- [Autres formats de médias : MEDIAtoVIRCON](#autres-formats-de-médias--mediatovircon)
- [Le Makefile généré](#le-makefile-généré)
- [Choisir le compilateur C](#choisir-le-compilateur-c)
- [Options du préprocesseur : -I, -D et -U](#options-du-préprocesseur---i--d-et--u)
- [Organisation des projets](#organisation-des-projets)
  - [Plusieurs fichiers sources](#plusieurs-fichiers-sources)
- [Écrire votre propre Makefile](#écrire-votre-propre-makefile)
- [C portable : --target=standard](#c-portable----targetstandard)
- [Erreurs courantes](#erreurs-courantes)

## Les rouages, encore

Sept programmes interviennent. Seul le premier est v32cxx ; les autres sont les outils du [chapitre 1](01-introduction.fr.md#les-rouages) :

| Étape | Programme | Lit | Écrit |
|---|---|---|---|
| 1 | `v32c++` | vos fichiers `.cpp` / `.c` / `.hpp` | `obj/NAME.c`, `obj/NAME.xml`, `obj/NAMEOpt.xml`, `Make.sh`, `Make.bat` |
| 2 | `compile` (ou `v32cc`) | `obj/NAME.c` | `obj/NAME.asm` |
| 3 | `v32opt` (optionnel) | `obj/NAME.asm` | `obj/NAMEOpt.asm` |
| 4 | `assemble` (ou `v32as`) | `.asm` | `obj/NAME.vbin`, `obj/NAMEOpt.vbin` |
| 5 | `png2vircon` | chaque PNG de `#texture` | `obj/X.vtex` |
| 6 | `wav2vircon` | chaque WAV de `#sound` | `obj/X.vsnd` |
| 5, 6 | `MEDIAtoVIRCON` (optionnel) | [d'autres formats d'image et de son](#autres-formats-de-médias--mediatovircon) | les mêmes |
| 7 | `packrom` | le XML et les fichiers qu'il nomme | `bin/NAME.v32`, `bin/NAMEOpt.v32` |

`v32c++` écrit le XML à l'étape 1 pour que l'étape 7 n'ait besoin d'aucun fichier écrit à la main.

## Les directives de cartouche

Les directives sont des lignes de votre source qui commencent par `#` mais ne sont pas du C : `v32c++` les retire, enregistre ce qu'elles disent, et en tire la définition de la cartouche et le script de compilation. Vous avez rencontré `#title` au chapitre 3. Voici le début du `main.cpp` de l'exemple :

```cpp
// main.cpp : l'exemple du chapitre 4. Un sprite de vaisseau que vous déplacez avec la croix
// directionnelle ; A joue un bip. Les directives de cartouche sont les cinq lignes ci-dessous ; les
// noms qu'elles définissent (ShipTexture, BeepSound) fonctionnent dans tous les fichiers du programme.
#title    "Build demo"
#titleopt "Build demo (optimized)"
#version  1.0
#texture  ShipTexture "../assets/ship.png"
#sound    BeepSound   "../assets/beep.wav"

```

| Directive | Signification | Valeur par défaut |
|---|---|---|
| `#title "Text"` | le titre de la cartouche (`<rom title>`) | `Vircon32 Program` |
| `#titleopt "Text"` | le titre de la cartouche *optimisée* | le titre suivi de ` [optimized]` |
| `#version 1.0` | la version de la cartouche (`<rom version>`) | `1.0` |
| `#texture Name "path.png"` | ajoute une texture | aucune |
| `#sound Name "path.wav"` | ajoute un son | aucun |

- **Les noms sont des numéros.** Chaque nom de `#texture` et de `#sound` devient un `#define` de son **identifiant** : 0, 1, 2... dans l'ordre d'apparition des directives, textures et sons étant comptés séparément. C'est pourquoi le programme écrit `select_texture( ShipTexture )` et `play_sound( BeepSound )` : la cartouche n'a pas de noms, seulement des numéros, et la compilation garde vos constantes en phase avec l'ordre du XML. (Dans le C généré, vous trouverez `#define ShipTexture 0`.)
- **Un nom ne peut servir qu'une fois.** Deux directives portant le même nom, même une texture et un son, sont une erreur qui nomme les deux lignes : `the cart hint name 'Beep' is already used: #sound here, and #sound at dup.cpp:1 (...)`.
- **La position n'a pas d'importance.** Les définitions sont remontées en tête du C, donc un en-tête inclus *avant* la directive peut lui aussi utiliser le nom. Par habitude, placez les directives en tête.
- **Les textures et les sons sont convertis par le script de compilation**, pas par `v32c++` : `png2vircon` pour chaque texture PNG (jusqu'à 1024 x 1024 pixels) et `wav2vircon` pour chaque son WAV (16 bits, 44100 Hz mono ou stéréo) ; les [autres formats](#autres-formats-de-médias--mediatovircon) vont à MEDIAtoVIRCON. Le script Python `make_assets.py` de l'exemple fabrique les deux fichiers avec rien d'autre que la bibliothèque standard de Python : c'est une convention de tous les exemples de cette série.

### La définition de la cartouche (XML)

`obj/main.xml` est ce que lit `packrom` :

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Build demo" version="1.0" />
<binary path="main.vbin" />
<textures>
    <texture path="ship.vtex" /> <!-- ShipTexture -->
</textures>
<sounds>
    <sound path="beep.vsnd" /> <!-- BeepSound -->
</sounds>
</rom-definition>
```

Les commentaires nomment la directive dont provient chaque ligne. `obj/mainOpt.xml` est le même fichier pour la jumelle optimisée : son titre est `Build demo (optimized)` (venant de `#titleopt`) et son binaire est `mainOpt.vbin`. Sans `#titleopt`, le titre serait `Build demo [optimized]` ; les options `--title-opt=TEXT` (qui l'emporte sur la directive) et `--no-diff-opt-title` (même titre pour les deux) changent cela.

### Les règles de chemins

`packrom` lit chaque chemin du XML **relativement au XML lui-même**, donc par défaut `v32c++` écrit des noms de fichiers nus et s'attend à trouver les fichiers `.vbin`, `.vtex` et `.vsnd` à côté du XML. Par défaut, ils vivent donc tous dans `obj/` (le dossier de `-o`), là où `Make.sh` les écrit. Deux règles couvrent le reste :

- **Un chemin de `#texture` ou de `#sound` est relatif au fichier source qui le nomme**, comme un `#include "x.hpp"`. Dans l'exemple, le source est `src/main.cpp` et le PNG est dans `ch04-build/assets/`, donc la directive écrit `"../assets/ship.png"`. v32c++ réécrit le chemin pour le script de compilation, qui s'exécute dans le dossier du projet : la ligne du script est `"$TEXCONV" assets/ship.png -o obj/ship.vtex`. (Un source situé dans le dossier de `Make.sh`, comme les programmes du chapitre 3, n'a pas besoin de `../` : les deux dossiers sont le même.) Un chemin qui ne mène à aucun fichier échoue à l'étape de conversion : `png2vircon: error: cannot open input file "src/assets/ship.png"` (le chemin tel que le voit le script).
- **Deux ressources qui deviendraient le même fichier** (`textures/ship.png` et `textures/extra/ship.png`) ne peuvent pas être toutes deux `ship.vtex` dans un même dossier : la première garde ce nom, et la suivante garde juste assez de ses répertoires pour se distinguer (`extra/ship.vtex`, dans `obj/extra/`, que le script crée). Quand les répertoires ne permettent pas de les distinguer (`ship.png` et `ship.jpg` côte à côte), la suivante reçoit `_2` (`ship_2.vtex`), avec un avertissement `[-Wcart-name]`.

`--xml-preserve-paths` conserve au contraire chaque chemin tel qu'il est écrit dans le XML (`textures/ship.vtex`) et écrit le XML dans le dossier du source (ou dans son parent, comme pour les scripts) ; utilisez-le si vous gardez les ressources converties à côté des sources. Tout dans cette série utilise le comportement par défaut.

## Scripts de compilation générés

Chaque fois que `v32c++` écrit le XML, il écrit aussi `Make.sh` (bash, pour Linux et macOS) et `Make.bat` (Windows), à partir des mêmes informations : votre source, vos directives et les options que vous avez données. Ce sont de vrais scripts que vous pouvez lire, lancer et reprendre à votre compte. Ces options changent ce qui est écrit :

| Option | Signification |
|---|---|
| `--build-scripts[=sh,bat,make]` | lesquels écrire ; la valeur par défaut est `sh,bat`, et `make` ajoute [un `Makefile`](#le-makefile-généré) |
| `--no-build-scripts` | n'en écrire aucun |
| `--build-script-dir=DIR` | les écrire dans `DIR` |
| `-MD`, `-MF FILE` | écrire un fichier de dépendances pour make (les sources et les en-têtes), par défaut la sortie avec `.d` |
| `--title-opt=TEXT`, `--no-diff-opt-title` | le titre de [la cartouche optimisée](#la-définition-de-la-cartouche-xml) |

### Make.sh, pas à pas

Voici le `Make.sh` qu'a écrit `v32c++ -o obj/main.c src/main.cpp src/ship.cpp` pour l'exemple, en entier :

<details><summary>Make.sh (103 lignes)</summary>

```sh
#!/bin/bash
# Generated by v32c++ from the source's own cart hints and command line. Edit
# the source (or use --no-build-scripts and keep a hand-written script)
# rather than this file: it is rewritten on every v32c++ run.

# work from the folder this script is in
cd -- "$(dirname -- "${BASH_SOURCE[0]:-$0}")" || exit 1

abort_build()
{
    echo
    echo BUILD FAILED
    exit 1
}

# the tools this build needs
need_tool()
{
    command -v "$1" >/dev/null 2>&1 || { echo "ERROR: $1 is needed to build, but was not found in PATH"; abort_build; }
}

V32CXX="${V32CXX:-v32c++}"
need_tool "$V32CXX"
need_tool compile
need_tool assemble
PACKROM="${PACKROM:-packrom}"
need_tool "$PACKROM"

# the converters (each variable names another program): .png and .wav files are converted by png2vircon and
# wav2vircon, or by MEDIAtoVIRCON when the stock converter is not found (FORCE_MEDIACONV=1: always);
# every other format needs MEDIAtoVIRCON
PNG2VIRCON="${PNG2VIRCON:-png2vircon}"
WAV2VIRCON="${WAV2VIRCON:-wav2vircon}"
MEDIACONV="${MEDIACONV:-MEDIAtoVIRCON}"
pick_converter()
{
    if [ -z "$FORCE_MEDIACONV" ] && command -v "$1" >/dev/null 2>&1; then
        echo "$1"
    elif [ -n "$FORCE_MEDIACONV" ] || command -v "$MEDIACONV" >/dev/null 2>&1; then
        echo "$MEDIACONV"
    else
        echo "$1"
    fi
}
TEXCONV="$(pick_converter "$PNG2VIRCON")"
need_tool "$TEXCONV"
SNDCONV="$(pick_converter "$WAV2VIRCON")"
need_tool "$SNDCONV"

# the optimizer is optional: without it (or with NO_OPT set) only the regular build is made;
# V32OPT names another v32opt, V32OPT_FLAGS changes its options (default -O3)
V32OPT="${V32OPT:-v32opt}"
V32OPT_FLAGS="${V32OPT_FLAGS:--O3}"
HAVE_OPT=0
if [ -z "$NO_OPT" ] && command -v "$V32OPT" >/dev/null 2>&1; then
    HAVE_OPT=1
else
    echo "note: v32opt not used -- skipping the optimized (Opt) build"
fi

# create the output folders, since the development tools will not
mkdir -p bin
mkdir -p obj
# an optimized cartridge from an earlier build is not current: it is made again below, or not at all
rm -f bin/mainOpt.v32

echo
echo Transpile to Vircon32 C
echo --------------------------
"$V32CXX" src/ship.cpp --no-build-scripts -o obj/main.c src/main.cpp || abort_build

echo
echo Compile the C code
echo --------------------------
compile obj/main.c -o obj/main.asm || abort_build
if [ "$HAVE_OPT" = 1 ]; then
    "$V32OPT" $V32OPT_FLAGS obj/main.asm -o obj/mainOpt.asm || { echo "warning: v32opt failed -- skipping the optimized (Opt) build"; HAVE_OPT=0; }
fi

echo
echo Assemble the ASM code
echo --------------------------
assemble obj/main.asm -o obj/main.vbin || abort_build
if [ "$HAVE_OPT" = 1 ]; then
    assemble obj/mainOpt.asm -o obj/mainOpt.vbin || { echo "warning: the optimized code did not assemble -- skipping the optimized (Opt) build"; HAVE_OPT=0; }
fi

echo
echo Convert the textures and sounds
echo --------------------------
"$TEXCONV" assets/ship.png -o obj/ship.vtex || abort_build
"$SNDCONV" assets/beep.wav -o obj/beep.vsnd || abort_build

echo
echo Pack the ROM
echo --------------------------
"$PACKROM" obj/main.xml -o bin/main.v32 || abort_build
if [ "$HAVE_OPT" = 1 ]; then
    "$PACKROM" obj/mainOpt.xml -o bin/mainOpt.v32 || { echo "warning: the optimized cartridge was not packed"; rm -f bin/mainOpt.v32; }
fi

echo
echo BUILD SUCCESSFUL
```

</details>

Ce que fait chaque partie :

- **Son propre dossier.** Le script commence par un `cd` vers le dossier où il se trouve, il peut donc être lancé de n'importe où.
- **La vérification des outils.** `need_tool` arrête la compilation tôt avec `ERROR: compile is needed to build, but was not found in PATH`, puis `BUILD FAILED`, si un outil manque. Il vérifie `v32c++`, le compilateur C, l'assembleur, `packrom`, et un convertisseur seulement quand le programme a des textures / des sons. `V32CXX`, `PACKROM`, `PNG2VIRCON`, `WAV2VIRCON` et `MEDIACONV` désignent d'autres programmes. `TEXCONV` et `SNDCONV` sont les `png2vircon` et `wav2vircon` d'origine quand ils sont installés, avec [MEDIAtoVIRCON](#autres-formats-de-médias--mediatovircon) comme remplaçant.
- **L'interrupteur de l'optimiseur.** `v32opt` est optionnel : quand il manque, ou que `NO_OPT` est défini (`NO_OPT=1 ./Make.sh`), le script affiche `note: v32opt not used -- skipping the optimized (Opt) build` et `HAVE_OPT` reste à 0. `V32OPT` désigne un autre optimiseur et `V32OPT_FLAGS` remplace ses options (`-O3` par défaut), comme dans les scripts de v32as, v32cc et v32lua ; la [série v32opt](../v32opt/04-the-optimized-twin.fr.md) explique comment les choisir.
- **`mkdir -p bin` et `obj`.** Les outils officiels ne créent jamais de dossiers, c'est donc le script qui le fait. Il supprime aussi `bin/mainOpt.v32` : une cartouche optimisée issue d'une compilation précédente n'est pas à jour, et elle est refaite plus bas, ou pas du tout.
- **Transpiler.** `"$V32CXX" src/ship.cpp --no-build-scripts -o obj/main.c src/main.cpp` : la même commande que la vôtre (le premier fichier source passe devant les options, ce qui ne change rien), avec `--no-build-scripts` ajouté pour que lancer le script ne le réécrive pas. Chaque `-I`, `-D`, `-U`, `-g`, `--alloc` et autre option que vous avez donnée est répété ici, ainsi que *tous* les fichiers sources que vous avez nommés.
- **Compiler.** Le `compile obj/main.c -o obj/main.asm` officiel. Les avertissements du compilateur (et il ne devrait y en avoir aucun : voir les [erreurs courantes](#erreurs-courantes)) apparaissent ici.
- **Optimiser**, si `v32opt` est installé : `v32opt -O3 obj/main.asm -o obj/mainOpt.asm` (avec les valeurs par défaut de `V32OPT` et `V32OPT_FLAGS`).
- **Assembler** les deux : `assemble obj/main.asm -o obj/main.vbin`, et de même pour le fichier Opt.
- **Convertir** : `"$TEXCONV" assets/ship.png -o obj/ship.vtex`, `"$SNDCONV" assets/beep.wav -o obj/beep.vsnd`, une ligne par directive.
- **Empaqueter** : `"$PACKROM" obj/main.xml -o bin/main.v32`, et de même pour `obj/mainOpt.xml`.
- Chaque étape se termine par `|| abort_build` : le script s'arrête au premier échec et affiche `BUILD FAILED`, avec le message de l'outil fautif juste au-dessus. Il se termine par `BUILD SUCCESSFUL`. Les étapes optimisées sont l'exception : si l'une d'elles échoue, le script affiche un avertissement (`warning: v32opt failed -- skipping the optimized (Opt) build`), passe `HAVE_OPT` à 0 et compile quand même la cartouche normale.

Les chemins du script sont tous relatifs à son dossier : `obj/...`, `bin/...`, `assets/...`.

### Make.bat

`Make.bat` est le jumeau pour Windows : les mêmes étapes dans le même ordre, vérifiées avec `where tool >nul 2>nul` au lieu de `command -v`, avec `if errorlevel 1 goto :failed` après chacune. Il commence par le même en-tête « généré, réécrit à chaque exécution ». Il lit les mêmes variables (`set NAME=value` avant de le lancer), affiche les mêmes messages, supprime de la même façon un ancien `bin\mainOpt.v32`, et traite l'échec d'une étape optimisée comme un avertissement, pas comme une erreur. Il a été généré et lu pour ce chapitre, mais pas exécuté sous Windows.

### La compilation optimisée

Si `v32opt` est dans votre `PATH`, le script compile une seconde cartouche, `bin/mainOpt.v32`, à partir de l'assembleur optimisé. Les deux doivent se comporter de façon identique (les captures d'écran de l'exemple à la même trame avec les mêmes entrées sont identiques octet pour octet) ; l'optimisée est plus petite ou plus rapide :

| | brute | optimisée |
|---|---|---|
| `main.v32`, `compile` d'origine | 33144 octets | 32164 octets |
| `main.v32`, `v32cc` | 32516 octets | 32084 octets |

(L'essentiel de chaque cartouche est la texture, à laquelle l'optimiseur ne peut pas toucher ; les programmes font quelques Ko.) La version optimisée est celle à livrer une fois qu'elle a passé les mêmes tests que la version brute ; gardez la version brute pour le débogage, car l'optimiseur réécrit le code que vous suivriez pas à pas. Le [chapitre 18](18-advanced-features.fr.md#performances) revient sur les performances.

### Règles de régénération

- **`v32c++` réécrit les scripts qu'il a générés à chaque exécution qui les écrit**, à partir de la ligne de commande actuelle. C'est la dernière exécution qui décide de ce que compile le script. Dans un dossier contenant plusieurs programmes (comme `examples/hello/`), le script compile le programme que vous avez transpilé en dernier : un programme par dossier évite les surprises.
- **Il n'écrase jamais un script (ou un `Makefile`) qu'il n'a pas écrit.** Un `Make.sh` sans l'en-tête « Generated by v32c++ » est laissé tel quel : `---- warning: Make.sh exists and was not generated by v32c++; leaving it alone (--no-build-scripts silences this) ---- [-Wbuild-script]`. C'est ainsi que vous en reprenez le contrôle : supprimez l'en-tête (ou le fichier) et gardez le vôtre.
- **`--no-build-scripts`** écrit le XML mais aucun script, et **`-x` (`--no-xml`)** n'écrit ni l'un ni les autres.
- **Où ils vont.** À côté du fichier source, ou dans son **parent** quand le source est dans un dossier `src/` et que ce parent a (ou reçoit, à cause de `-o`) un `obj/`. Chaque chemin à l'intérieur est relatif à ce dossier, et les scripts s'y placent avant de commencer : [organisation des projets](#organisation-des-projets).

## Autres formats de médias : MEDIAtoVIRCON

Les convertisseurs d'origine lisent le PNG et le WAV. [MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON) est un convertisseur de la communauté qui transforme d'autres images (JPEG, GIF, BMP, TGA, WebP, ...) en `.vtex` et d'autres sons (MP3, Ogg, FLAC, ...) en `.vsnd`, à l'aide de FFmpeg ([l'installer](02-installing.fr.md#étape-4--outils-optionnels)). Une directive peut nommer un tel fichier, et les scripts et le Makefile générés font le reste :

- Les fichiers `.png` et `.wav` vont à `png2vircon` et `wav2vircon`, comme avant. MEDIAtoVIRCON les remplace quand le convertisseur d'origine est introuvable, ou toujours avec `FORCE_MEDIACONV=1`.
- Tous les autres formats vont à MEDIAtoVIRCON (`MEDIACONV` désigne le programme). Un projet qui n'utilise que du PNG et du WAV n'en a pas besoin.
- Dans une compilation de BIOS (`-b`), les sons qu'il convertit reçoivent `--bios`, qui impose la limite de son du BIOS.

Avec un `ship.jpg`, un second `ship.png` dans `assets/extra/` et un `music.mp3` ajoutés aux ressources de l'exemple, ces directives dans un `media.cpp`

```cpp
#title   "Media demo"
#texture Ship  "assets/ship.png"
#texture Photo "assets/ship.jpg"
#texture Extra "assets/extra/ship.png"
#sound   Beep  "assets/beep.wav"
#sound   Music "assets/music.mp3"
int main( void )
{
    return 0;
}
```

font afficher à `v32c++ -o obj/media.c media.cpp`

```text
---- warning: texture 'Ship' and 'Photo' would both be 'ship.vtex' in the XML: 'Photo' is written as 'ship_2.vtex' ---- [-Wcart-name]
```

et écrire ces lignes de conversion dans `Make.sh` :

```sh
"$TEXCONV" assets/ship.png -o obj/ship.vtex || abort_build
"$MEDIACONV" assets/ship.jpg -o obj/ship_2.vtex || abort_build
"$TEXCONV" assets/extra/ship.png -o obj/extra/ship.vtex || abort_build
"$SNDCONV" assets/beep.wav -o obj/beep.vsnd || abort_build
"$MEDIACONV" assets/music.mp3 -o obj/music.vsnd || abort_build
```

Quand MEDIAtoVIRCON est nécessaire et absent, le script s'arrête avant de compiler quoi que ce soit : `ERROR: MEDIAtoVIRCON is needed to convert media other than PNG and WAV, but was not found in PATH`. (Avant `20261205-dev`, v32c++ confiait un `.jpg` à `png2vircon`, qui ne sait pas le lire.)

## Le Makefile généré

`--build-scripts=sh,bat,make` (ou simplement `--build-scripts=make`) écrit un `Makefile` avec les mêmes étapes que `Make.sh`, sous forme de règles make, pour que make ne recompile que ce qui a changé. (v32as, v32cc et v32lua écrivent le même genre de Makefile.) Le dossier de l'exemple contient déjà un `Makefile` écrit à la main ([plus bas](#écrire-votre-propre-makefile)), que `v32c++` ne remplacera pas ; pour essayer, mettez-le de côté dans une copie du dossier :

```sh
v32c++ -o obj/main.c src/main.cpp src/ship.cpp --build-scripts=sh,bat,make
```

<details><summary>Makefile</summary>

```make
# Generated by v32c++ from the source's own cart hints and command line. Edit
# the source (or use --no-build-scripts and keep a hand-written Makefile)
# rather than this file: it is rewritten on every v32c++ run that writes the build scripts.

V32CXX ?= v32c++
PACKROM ?= packrom
# stop with a message when a program is missing
need = @command -v $(1) >/dev/null 2>&1 || { echo "ERROR: $(1) is needed to build, but was not found in PATH"; exit 1; }

# the converters: .png and .wav files are converted by png2vircon and wav2vircon, or by MEDIAtoVIRCON when the
# stock converter is not found (FORCE_MEDIACONV=1: always); every other format needs MEDIAtoVIRCON
PNG2VIRCON ?= png2vircon
WAV2VIRCON ?= wav2vircon
MEDIACONV ?= MEDIAtoVIRCON
have = $(shell command -v $(1) >/dev/null 2>&1 && echo 1)
pick_converter = $(if $(FORCE_MEDIACONV),$(MEDIACONV),$(if $(call have,$(1)),$(1),$(if $(call have,$(MEDIACONV)),$(MEDIACONV),$(1))))
TEXCONV = $(call pick_converter,$(PNG2VIRCON))
SNDCONV = $(call pick_converter,$(WAV2VIRCON))

# the optimizer is optional: without v32opt in the PATH (or with NO_OPT set) only the regular cartridge is built;
# V32OPT names another v32opt, V32OPT_FLAGS changes its options (default -O3)
V32OPT ?= v32opt
V32OPT_FLAGS ?= -O3
ifeq ($(NO_OPT),)
HAVE_OPT := $(shell command -v $(V32OPT) >/dev/null 2>&1 && echo 1)
endif
ifneq ($(HAVE_OPT),1)
$(info note: v32opt not used -- skipping the optimized (Opt) build)
endif

.DELETE_ON_ERROR:
.PHONY: all clean

all: bin/main.v32
ifeq ($(HAVE_OPT),1)
all: bin/mainOpt.v32
else
all: drop-stale-opt
.PHONY: drop-stale-opt
drop-stale-opt:
	@rm -f bin/mainOpt.v32
endif

clean:
	rm -f obj/main.c obj/main.asm obj/main.vbin obj/main.xml bin/main.v32 obj/main.d obj/mainOpt.asm obj/mainOpt.vbin obj/mainOpt.xml bin/mainOpt.v32 obj/main.d.made obj/ship.vtex obj/beep.vsnd

obj/main.xml obj/mainOpt.xml: obj/main.c

obj/main.c: src/main.cpp src/ship.cpp
	$(call need,$(V32CXX))
	@mkdir -p bin obj
	$(V32CXX) src/ship.cpp -MD -MF obj/main.d --no-build-scripts -o obj/main.c src/main.cpp
	@touch obj/main.d.made

# the compile step writes the dependency file and then a stamp. If something else wrote its output last (the run
# that wrote this Makefile, Make.sh, a command typed by hand), make compiles again, to learn the includes
V32_HASH := \#
ifneq ($(shell test -f obj/main.d.made && ! test obj/main.c -nt obj/main.d.made && echo current),current)
obj/main.c: v32-compile-again
endif
.PHONY: v32-compile-again
v32-compile-again:

obj/main.asm: obj/main.c
	$(call need,compile)
	compile obj/main.c -o obj/main.asm

obj/main.vbin: obj/main.asm
	$(call need,assemble)
	assemble obj/main.asm -o obj/main.vbin

obj/ship.vtex: assets/ship.png
	$(call need,$(TEXCONV))
	@mkdir -p obj
	$(TEXCONV) assets/ship.png -o obj/ship.vtex

obj/beep.vsnd: assets/beep.wav
	$(call need,$(SNDCONV))
	@mkdir -p obj
	$(SNDCONV) assets/beep.wav -o obj/beep.vsnd

bin/main.v32: obj/main.vbin obj/main.xml obj/ship.vtex obj/beep.vsnd
	$(call need,$(PACKROM))
	@mkdir -p bin
	$(PACKROM) obj/main.xml -o bin/main.v32

# the optimized cartridge: a step that fails is a warning, as in Make.sh, and make goes on
bin/mainOpt.v32: obj/main.asm obj/mainOpt.xml obj/ship.vtex obj/beep.vsnd
	@mkdir -p bin obj
	@rm -f bin/mainOpt.v32
	@run() { echo "$$*"; "$$@"; }; \
	if ! run $(V32OPT) $(V32OPT_FLAGS) obj/main.asm -o obj/mainOpt.asm; then echo "warning: v32opt failed -- skipping the optimized (Opt) build"; \
	elif ! run assemble obj/mainOpt.asm -o obj/mainOpt.vbin; then echo "warning: the optimized code did not assemble -- skipping the optimized (Opt) build"; \
	elif ! run $(PACKROM) obj/mainOpt.xml -o bin/mainOpt.v32; then echo "warning: the optimized cartridge was not packed"; rm -f bin/mainOpt.v32; \
	fi

# the files the sources include
-include obj/main.d
```

</details>

`bin/main.v32` a besoin du programme, du XML et des ressources converties, et chacun a sa propre règle, donc toucher `ship.png` reconvertit la texture et réempaquette sans retranspiler. La règle de transpilation liste les fichiers `.cpp` ; les en-têtes viennent de `-include obj/main.d`, le fichier de dépendances écrit par `-MD -MF obj/main.d`. La cartouche optimisée est une seule recette dont les étapes s'exécutent dans un même shell : un échec y affiche l'avertissement qu'afficherait `Make.sh`, et `make` réussit quand même avec la cartouche normale. Sans la jumelle, `all` lance aussi `drop-stale-opt`, qui supprime un ancien `bin/mainOpt.v32`. `make clean` supprime les fichiers que compile le Makefile, et rien d'autre.

Après `make clean` :

```text
$ make
v32c++ src/ship.cpp -MD -MF obj/main.d --no-build-scripts -o obj/main.c src/main.cpp
compile obj/main.c -o obj/main.asm
assemble obj/main.asm -o obj/main.vbin
png2vircon assets/ship.png -o obj/ship.vtex
wav2vircon assets/beep.wav -o obj/beep.vsnd
packrom obj/main.xml -o bin/main.v32
v32opt -O3 obj/main.asm -o obj/mainOpt.asm
assemble obj/mainOpt.asm -o obj/mainOpt.vbin
packrom obj/mainOpt.xml -o bin/mainOpt.v32
```

`make NO_OPT=1` ne compile que la cartouche normale. `make V32OPT_FLAGS=-Os` choisit un autre niveau ; make ne remarque pas que seules les options ont changé, faites donc d'abord `make clean`.

## Choisir le compilateur C

Par défaut, c'est le `compile` officiel, et la sortie de `v32c++` est vérifiée avec lui. `--compiler=CMD` change ce qu'appelle le script :

```sh
v32c++ --compiler=v32cc -o obj/main.c src/main.cpp src/ship.cpp && ./Make.sh
```

| | d'origine (par défaut) | `--compiler=v32cc` |
|---|---|---|
| étape du compilateur C | `compile obj/main.c -o obj/main.asm` | `v32cc -S --target-compat=v32cxx obj/main.c -o obj/main.asm` |
| étape de l'assembleur | `assemble obj/main.asm -o obj/main.vbin` | `v32as -B -c obj/main.asm -o obj/main.vbin` |
| `main.v32` de l'exemple | 33144 octets | 32516 octets |

Un nom qui commence par `v32cc` est lancé avec `-S --target-compat=v32cxx` (et aussi avec `-g` quand vous transpilez avec `-g`) ; `--compiler-style=stock|v32cc` impose le style pour un autre nom. Il en va de même pour `--assembler=CMD` et `--assembler-style=stock|v32as` : un nom qui commence par `v32as` est piloté avec `-B -c`. Les variables d'environnement `V32CXX_COMPILER` et `V32CXX_ASSEMBLER` fixent vos valeurs par défaut. Pour donner au compilateur ou à l'assembleur une option qui lui est propre, ajoutez `--compiler-opt=OPT` ou `--assembler-opt=OPT` (une option à chaque fois, répétable) : `--compiler=v32cc --compiler-opt=-O1` place `-O1` sur la ligne de compilation du script, ce qui fait écrire à v32cc des indications pour l'optimiseur ([chapitre 8 de v32opt](../v32opt/08-your-language.fr.md#le-c-avec-v32c)).

> [!NOTE]
> `--compiler=v32cc` **implique l'assembleur `v32as`** : `v32cc` écrit un assembleur qui utilise des extensions de `v32as` (des étiquettes locales comme `.return:`), que l'`assemble` officiel rejette, donc le script généré appelle `v32as -B -c` pour vous (vous pouvez y voir `need_tool v32as`). Désignez un autre assembleur avec `--assembler=CMD` ou `$V32CXX_ASSEMBLER`, et vous êtes livré à vous-même : la compilation s'arrête alors à l'assembleur avec `lexer error: character '.' is not a valid identifier start`. (Les versions plus anciennes de v32cxx exigeaient aussi `--assembler=v32as`.)

Pourquoi choisir `v32cc` ? C'est un compilateur C plus complet, il a produit ici la cartouche la plus petite, et avec `-g` toute la chaîne peut transmettre au débogueur le fichier et la ligne C++ (chapitre [17](17-debugging.fr.md#déboguer-avec-v32sim)). Pourquoi pas ? Les outils officiels sont la référence : si un programme se comporte mal, compilez-le d'abord avec la chaîne d'origine. Le comportement de l'exemple a été identique dans les deux compilations (le sprite se trouvait au même endroit après les mêmes entrées).

## Options du préprocesseur : -I, -D et -U

`v32c++` a son propre préprocesseur, exécuté avant l'analyse (le chapitre 2 vous a indiqué où sont trouvés les en-têtes `<v32/...>`) :

- **`-I dir`** ajoute un dossier au chemin de recherche des `#include` : `#include "x.hpp"` cherche à côté du fichier qui l'inclut, puis dans chaque dossier `-I`, puis dans le dossier courant ; `#include <x>` uniquement dans les dossiers `-I` et dans les en-têtes installés.
- **`-D name[=value]`** définit une macro comme si `#define name value` commençait le fichier (la valeur vaut 1 par défaut) ; `-U name` en supprime une. Elles s'appliquent dans l'ordre de la ligne de commande et sont visibles par `#if` / `#ifdef`. Le `ship.hpp` de l'exemple contient `#ifndef SPEED / #define SPEED 4 / #endif`, donc :

  ```sh
  v32c++ -DSPEED=8 -o obj/main.c src/main.cpp src/ship.cpp && ./Make.sh
  ```

  compile un vaisseau deux fois plus rapide (Droite maintenue pendant 21 trames, le centre du sprite est passé à x = 488 = 320 + 21 x 8 dans `v32sim`). Le `-D` est répété dans le `Make.sh` généré, et les `#define` de constantes nommées sont transmis au C généré (`#define SPEED 8` se trouve vers le début de `obj/main.c`).
- **Un `#include` de fichiers `.hpp` ou `.cpp` est intégré** dans le texte, récursivement, avec `#pragma once` ; un include de `.h` est **transmis** au compilateur C (et lu aussi pour ses macros quand `v32c++` le trouve).
- `__V32CXX__`, `__FILE__` et `__LINE__` sont prédéfinis. Les erreurs nomment le fichier et la ligne d'origine, même à l'intérieur des fichiers inclus.

## Organisation des projets

**À plat.** L'organisation la plus simple, utilisée par `examples/hello/` : les sources dans un dossier, `obj/` et `bin/` à côté, `Make.sh` et `Make.bat` à côté des sources :

```text
hello/
├── hello.c            les sources
├── Make.sh            généré, à côté du source
├── obj/               C généré, assembleur, .vbin, .xml
└── bin/               hello.v32, helloOpt.v32
```

**`src/` et `obj/`.** Un vrai jeu demande plus d'ordre : les sources dans `src/`, les ressources dans `assets/`, les fichiers intermédiaires dans `obj/`, les cartouches dans `bin/`. Voici `ch04-build/` :

```text
ch04-build/
├── Makefile           votre propre compilation (plus bas) ; optionnel
├── make_assets.py     écrit assets/ avec la bibliothèque standard de Python
├── assets/            ship.png, beep.wav
├── src/               main.cpp, ship.hpp, ship.cpp
├── portable/          un programme pour --target=standard (plus bas)
├── Make.sh, Make.bat  générés, dans le PARENT de src/
├── obj/               main.c, main.xml, mainOpt.xml, main.asm, main.vbin, ship.vtex, beep.vsnd ...
└── bin/               main.v32, mainOpt.v32
```

Le script est allé dans `ch04-build/`, pas dans `src/`, parce que le source est dans un dossier `src/` et que le parent reçoit un `obj/` via `-o obj/main.c`. Cela rend chacun de ses chemins court et relatif à la racine du projet (`obj/main.c`, `assets/ship.png`) ; les chemins de `#texture` dans `src/main.cpp` sont écrits relativement à `src/`, d'où le `../`. Nettoyer revient à `rm -rf bin obj Make.sh Make.bat`.

### Plusieurs fichiers sources

Il y a deux façons de découper un programme, et l'exemple contient les deux.

**Des en-têtes avec leur code (`.hpp`).** `#include "ship.hpp"` intègre le fichier dans le programme ; un en-tête peut contenir des classes entières, comme le font les en-têtes C++ qui enveloppent le SDK. C'est le style « unity build » : il n'y a au final qu'une seule unité de traduction, et un en-tête peut définir des fonctions.

**Plusieurs fichiers `.cpp`, nommés sur la ligne de commande.** `ship.hpp` ne fait que *déclarer* `Ship` ; `ship.cpp` définit ses méthodes ; `main.cpp` inclut `ship.hpp` et l'utilise. Donnez tous les fichiers `.cpp` à une même exécution :

```sh
v32c++ -o obj/main.c src/main.cpp src/ship.cpp
```

`v32c++` les fusionne en un seul programme et un seul fichier de sortie ; un `#texture` dans n'importe quel fichier compte. Le programme entier passe par le compilateur C comme un seul fichier, il n'y a donc ici ni compilation séparée ni éditeur de liens (pour le C, il existe aussi un mécanisme de bibliothèques : chapitre [18](18-advanced-features.fr.md#bibliothèques) ; avec `--target=v32cc` ou `standard`, les fichiers peuvent aussi être transpilés un par un avec `-c` puis liés, ce qui nécessite v32cxx 20261222-dev ou plus récent : [C_INPUT.fr.md](https://github.com/wedge1020/v32cxx/blob/main/docs/C_INPUT.fr.md)). Une conséquence à connaître : si vous oubliez un fichier, **`v32c++` ne s'en aperçoit pas** (la vérification des références non définies ne concerne que l'entrée en C), et l'erreur vient du compilateur C, une étape plus tard :

```text
obj/m2.c:8:15: error: function 'twice__int' has been declared but not fully defined
compile: error: analyzer finished with errors
```

(C'était `twice` déclarée dans `util.hpp`, définie dans `util.cpp`, et `v32c++ -o obj/m2.c main.cpp` lancé sans `util.cpp`.) La solution est de nommer chaque `.cpp` dans la commande, et dans le Makefile.

Nommer les fichiers dans l'autre ordre (`src/ship.cpp src/main.cpp`) a aussi transpilé sans problème.

## Écrire votre propre Makefile

Le script généré recompile tout à chaque fois. Un `Makefile` ne recompile que ce qui a changé, et [`v32c++` peut en écrire un](#le-makefile-généré) ; écrire le vôtre sert à un projet qui a besoin de plus (des cibles comme `make run`, des règles pour des ressources qu'aucune directive ne nomme), et cela montre comment les pièces s'emboîtent. L'exemple en a un, [examples/ch04-build/Makefile](examples/ch04-build/Makefile) :

```make
# Makefile : compile la démo du chapitre 4 sans le Make.sh généré
#
#   make              compile bin/main.v32 (et bin/mainOpt.v32 quand v32opt est installé)
#   make CXXFLAGS=-DSPEED=8   passe des options à v32c++
#   make clean        supprime obj/ et bin/
#
# Organisation :  src/ sources   assets/ PNG et WAV   obj/ fichiers intermédiaires   bin/ les cartouches
# Outils absents de votre PATH :  make V32CXX=~/v32cxx/bin/v32c++ PACKROM=/opt/DevTools/packrom

V32CXX     ?= v32c++
COMPILE    ?= compile
ASSEMBLE   ?= assemble
V32OPT     ?= v32opt
V32OPT_FLAGS ?= -O3
PACKROM    ?= packrom
PNG2VIRCON ?= png2vircon
WAV2VIRCON ?= wav2vircon
CXXFLAGS   ?=

NAME    := main
SRCS    := src/main.cpp src/ship.cpp
HEADERS := $(wildcard src/*.hpp)
OBJ     := obj
BIN     := bin

# chaque PNG devient un .vtex et chaque WAV un .vsnd, à côté du XML
VTEXS := $(patsubst assets/%.png,$(OBJ)/%.vtex,$(wildcard assets/*.png))
VSNDS := $(patsubst assets/%.wav,$(OBJ)/%.vsnd,$(wildcard assets/*.wav))

# la jumelle optimisée, seulement quand l'optimiseur est installé et que NO_OPT n'est pas défini
CARTS := $(BIN)/$(NAME).v32
ifeq ($(NO_OPT),)
ifneq ($(shell command -v $(V32OPT) 2>/dev/null),)
CARTS += $(BIN)/$(NAME)Opt.v32
endif
endif

.PHONY: all clean
# garder les fichiers intermédiaires (make supprimerait les .asm, .vbin, .vtex et .vsnd qu'il a produits)
.SECONDARY:

all: $(CARTS)

# empaqueter : chaque XML nomme son .vbin, ainsi que les fichiers .vtex et .vsnd
$(BIN)/%.v32: $(OBJ)/%.vbin $(OBJ)/%.xml $(VTEXS) $(VSNDS) | $(BIN)
	$(PACKROM) $(OBJ)/$*.xml -o $@

# assembler
$(OBJ)/%.vbin: $(OBJ)/%.asm
	$(ASSEMBLE) $< -o $@

# optimiser (la jumelle Opt seulement)
$(OBJ)/$(NAME)Opt.asm: $(OBJ)/$(NAME).asm
	$(V32OPT) $(V32OPT_FLAGS) $< -o $@

# compiler le C généré
$(OBJ)/%.asm: $(OBJ)/%.c
	$(COMPILE) $< -o $@

# transpiler : une seule exécution écrit le C et les deux fichiers XML (obj/main.xml, obj/mainOpt.xml)
$(OBJ)/$(NAME).c: $(SRCS) $(HEADERS) | $(OBJ)
	$(V32CXX) --no-build-scripts $(CXXFLAGS) -o $@ $(SRCS)

# les fichiers XML sortent de la même commande : le dire, sans rien de plus à faire
$(OBJ)/$(NAME).xml $(OBJ)/$(NAME)Opt.xml: $(OBJ)/$(NAME).c ;

# convertir les ressources
$(OBJ)/%.vtex: assets/%.png | $(OBJ)
	$(PNG2VIRCON) $< -o $@

$(OBJ)/%.vsnd: assets/%.wav | $(OBJ)
	$(WAV2VIRCON) $< -o $@

# dossiers de sortie : les outils ne les créent pas
$(OBJ) $(BIN):
	mkdir -p $@

clean:
	rm -rf $(OBJ) $(BIN)
```

```sh
$ make
```

```text
mkdir -p obj
v32c++ --no-build-scripts  -o obj/main.c src/main.cpp src/ship.cpp
compile obj/main.c -o obj/main.asm
assemble obj/main.asm -o obj/main.vbin
png2vircon assets/ship.png -o obj/ship.vtex
wav2vircon assets/beep.wav -o obj/beep.vsnd
mkdir -p bin
packrom obj/main.xml -o bin/main.v32
v32opt -O3 obj/main.asm -o obj/mainOpt.asm
assemble obj/mainOpt.asm -o obj/mainOpt.vbin
packrom obj/mainOpt.xml -o bin/mainOpt.v32
```

Ce qu'il faut remarquer :

- **Une seule transpilation pour toutes les sorties.** Le `.c`, `main.xml` et `mainOpt.xml` sortent tous d'une même exécution de `v32c++` : la règle du `.c` la nomme, et les fichiers XML ont une recette vide (`;`) qui signifie « produits par la même commande ».
- **`--no-build-scripts`**, pour que `make` ne génère pas de scripts que vous n'utilisez pas. (Le XML est toujours écrit.)
- **Les dépendances sur `src/*.hpp` et la liste des sources.** Le Makefile liste les sources (`SRCS`) et prend chaque `src/*.hpp` via un joker : un en-tête modifié recompile le programme, un nouveau `.cpp` doit être ajouté à `SRCS`. (Depuis `20261205-dev`, `v32c++ -MD -MF obj/main.d` peut lister les en-têtes pour vous, comme le fait le Makefile généré.)
- **`.SECONDARY:`** conserve les fichiers intermédiaires (`.asm`, `.vbin`, `.vtex`, `.vsnd`), que `make` supprimerait sinon après avoir compilé la cartouche.
- **La jumelle Opt est optionnelle** : elle n'est ajoutée aux cibles que si `v32opt` est dans le `PATH`.
- **Passez les options par une variable** : `make CXXFLAGS=-DSPEED=8` atteint `v32c++`. Les outils hors du `PATH` sont aussi des variables : `make V32CXX=~/v32cxx/bin/v32c++ PACKROM=/opt/DevTools/packrom`.
- **Les dossiers sont des prérequis d'ordre uniquement** (`| obj`, `| bin`), parce que les outils ne les créent pas.

`make` et `Make.sh` compilent les mêmes cartouches. Gardez l'un des deux comme méthode de compilation, pas les deux.

## C portable : --target=standard

`--target=vircon32` (par défaut) écrit du C Vircon32. **`--target=standard`** écrit à la place du **C standard portable**, sans XML, sans table de débogage ni scripts de compilation, et `main` garde le type de retour déclaré. Utilisez-le quand vous voulez tester une classe sur votre propre ordinateur avec un compilateur C ordinaire, ou vérifier ce que fait `v32c++` sans les réécritures liées aux particularités. Un programme sans aucune API Vircon32, [examples/ch04-build/portable/portable.cpp](examples/ch04-build/portable/portable.cpp) :

```cpp
// portable.cpp : aucune API Vircon32. Traduisez-le avec --target=standard et
// n'importe quel compilateur C pourra le compiler, pour tester une classe sur votre ordinateur.
#include <stdio.h>

// Une forme capable d'indiquer son aire.
class Shape {
public:
    virtual int area() { return 0; }
};

class Rect : public Shape {
public:
    Rect( int w0, int h0 ) : w( w0 ), h( h0 ) {}
    virtual int area() { return w * h; }
private:
    int w;
    int h;
};

int main() {
    Rect r( 6, 7 );
    Shape* s = &r;
    printf( "area = %d\n", s->area() );
    return 0;
}
```

```sh
$ cd portable
$ v32c++ --target=standard -o obj/portable.c portable.cpp
$ gcc -w -o portable obj/portable.c && ./portable
area = 42
```

Une classe avec une fonction `virtual` est devenue une structure avec un pointeur vers une table (`struct Shape_VTable *vtable;`), une instance globale de la table par classe, et un appel `s->vtable->Shape__area__void(s)` : le chapitre [7](07-inheritance-and-virtual.fr.md) l'examine. (Les programmes qui incluent des en-têtes du SDK ne peuvent pas être compilés ainsi : `gcc` n'a pas `video.h`.)

## Erreurs courantes

| Erreur | Ce que vous voyez | Solution |
|---|---|---|
| Un chemin de texture qui n'est pas relatif au fichier source | `png2vircon: error: cannot open input file "src/assets/ship.png"` | Écrivez-le relativement au fichier source qui le nomme ([règles de chemins](#les-règles-de-chemins)) |
| `--compiler=v32cc` avec un autre assembleur | `lexer error: character '.' is not a valid identifier start` | Ne touchez pas à l'assembleur : `v32as` est implicite ([plus haut](#choisir-le-compilateur-c)) |
| Un fichier `.cpp` oublié sur la ligne de commande | `function '...' has been declared but not fully defined` venant de `compile` | Nommez chaque `.cpp` ; gardez la liste dans votre Makefile |
| Un de vos paramètres que rien ne lit | `obj/main.c:95:31: warning: argument "n" is not used` venant de `compile` | Utilisez-le, ou transpilez avec `--silence-unused-args` (qui commence chacune de ces fonctions par un `name;` nu que le compilateur compte comme une utilisation, au prix d'un peu de code par paramètre). Seuls les dix premiers sont signalés |
| Même nom pour deux directives | `the cart hint name 'Beep' is already used ...` | Renommez-en une |
| Lancer `./Make.sh` après avoir transpilé un autre programme | compile la mauvaise cartouche | Un programme par dossier, ou relancez d'abord `v32c++` |
| Un `Make.sh` écrit à la main | `warning: ... Make.sh exists and was not generated by v32c++; leaving it alone` | Ajoutez `--no-build-scripts` |
| Une texture ou un son qui n'est ni PNG ni WAV, sans MEDIAtoVIRCON | `ERROR: MEDIAtoVIRCON is needed to convert media other than PNG and WAV, but was not found in PATH`, `BUILD FAILED` | [installez-le](02-installing.fr.md#étape-4--outils-optionnels) ou définissez `MEDIACONV` |
| `bin/` absent quand vous appelez `packrom` vous-même | `packrom` échoue ; il ne crée jamais de dossiers | `mkdir -p bin` (le script généré le fait) |
| Modifier `Make.sh` puis transpiler de nouveau | votre modification a disparu | Utilisez `--no-build-scripts` et votre propre script ou Makefile |
| Inclure `"x.h"` pour un de vos propres fichiers | `fatal error: cannot open include file "x.h"` venant du compilateur C | `.h` va au compilateur C ; utilisez `.hpp` pour vos en-têtes |

> [!NOTE]
> L'avertissement sur les arguments inutilisés est le `argument "n" is not used` du compilateur Vircon32, émis pour chaque paramètre qu'une fonction ne lit jamais, et il cesse de compter à dix. Le `this` caché d'une méthode qui ne touche à aucun membre était autrefois celui que l'on rencontrait le plus ; depuis v32cxx `20261204-dev`, il est réduit au silence (la méthode commence par un `this;` nu), donc seuls vos propres paramètres peuvent encore le déclencher. La compilation de l'exemple n'affiche aucun avertissement.

Suite : chapitre [5, Le C++ sur Vircon32](05-cpp-on-vircon32.fr.md), le langage tel que le propose v32cxx.

---

← [3. Hello, world](03-hello-world.fr.md) · [Index](README.fr.md) · [5. Le C++ sur Vircon32](05-cpp-on-vircon32.fr.md) →
