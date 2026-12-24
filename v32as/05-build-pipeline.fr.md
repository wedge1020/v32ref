[English](05-build-pipeline.md) | [Español](05-build-pipeline.es.md) | **Français**

# 5. La chaîne de compilation

Le chapitre [3](03-hello-world.fr.md) a construit une cartouche à la main, puis a laissé `v32as` s'occuper de la paperasse. Ce chapitre ouvre cette paperasse : les quatre **directives de cartouche** (`%title`, `%version`, `%texture`, `%sound`), la **définition de ROM** (le XML) qu'elles produisent et ses règles de chemins, les **scripts de compilation générés** `Make.sh`, `Make.bat` et `Makefile`, lus de près, les **textures et sons dans d'autres formats** (MEDIAtoVIRCON), la **compilation optimisée (Opt)**, l'organisation des projets, et comment reprendre la main avec **votre propre Makefile** qui ne recompile que ce qui a changé, grâce aux fichiers de dépendances de `-MD -MP`.

Il vous faut le chapitre [3](03-hello-world.fr.md) (et les outils du [chapitre 2](02-installing.fr.md)). Le projet de ce chapitre est [examples/ch05-build/](examples/ch05-build/) : un petit programme dans `src/`, des ressources dans `assets/`, compilé de deux façons, avec le script généré et avec un Makefile écrit à la main (la section sur [le Makefile généré](#le-makefile-généré) en montre une troisième). Toutes les commandes et sorties ci-dessous ont été exécutées, sous Linux ; `Make.bat` a été vérifié en le lisant, pas en l'exécutant sous Windows.

## Sommaire

- [Les pièces en mouvement, encore](#les-pièces-en-mouvement-encore)
- [Les directives de cartouche](#les-directives-de-cartouche)
- [La définition de ROM (XML)](#la-définition-de-rom-xml)
- [Scripts de compilation générés](#scripts-de-compilation-générés)
  - [Ce que fait chaque étape](#ce-que-fait-chaque-étape)
  - [Make.sh, ligne par ligne](#makesh-ligne-par-ligne)
  - [Make.bat](#makebat)
  - [La compilation optimisée (Opt)](#la-compilation-optimisée-opt)
  - [Variables d'environnement](#variables-denvironnement)
  - [Règles de régénération](#règles-de-régénération)
  - [Reprendre la main sur le script de compilation](#reprendre-la-main-sur-le-script-de-compilation)
  - [Sans script : --pack](#sans-script----pack)
- [Autres formats de médias : MEDIAtoVIRCON](#autres-formats-de-médias--mediatovircon)
- [Organisation des projets](#organisation-des-projets)
- [Le Makefile généré](#le-makefile-généré)
- [Écrire votre propre Makefile](#écrire-votre-propre-makefile)
- [Erreurs courantes](#erreurs-courantes)

## Les pièces en mouvement, encore

```mermaid
flowchart LR
    SRC["src/main.asm<br/>(+ fichiers inclus)"] --> V32AS["v32as"]
    V32AS --> VBIN["obj/main.vbin"]
    V32AS -- "--rom-xml" --> XML["obj/main.xml"]
    PNG["assets/*.png"] --> P2V["png2vircon"] --> VTEX["obj/*.vtex"]
    WAV["assets/*.wav"] --> W2V["wav2vircon"] --> VSND["obj/*.vsnd"]
    VBIN --> PACK["packrom"]
    VTEX --> PACK
    VSND --> PACK
    XML --> PACK
    PACK --> CART["bin/main.v32"]
```

`v32as` s'occupe de la première colonne ; les trois outils officiels font le reste (un convertisseur communautaire, [MEDIAtoVIRCON](#autres-formats-de-médias--mediatovircon), couvre les formats qu'ils ne lisent pas). Un script de compilation, ce n'est que ces cinq ou six commandes dans l'ordre, avec des vérifications. Un Makefile, ce sont les mêmes commandes avec des dépendances. Les deux doivent savoir les mêmes choses : quelles images et quels sons entrent, où se trouve chaque fichier, comment s'appelle la cartouche. Vous le dites une seule fois à `v32as`, dans le source, avec les directives.

## Les directives de cartouche

```asm
%title   "Build demo"                       ; le nom dans la cartouche
%version 1.0                                ; MAJEUR.MINEUR
%texture TEX_SHIP "../assets/ship.png"      ; texture 0
%sound   SND_BEEP "../assets/beep.wav"      ; son 0
```

C'est le fichier [examples/ch05-build/src/resources.inc](examples/ch05-build/src/resources.inc). Les quatre directives sont propres à `v32as` (l'assembleur officiel les rejette), ne changent rien au programme assemblé sauf les constantes décrites ci-dessous, et ne font leur travail que lorsque vous demandez une définition de ROM ou des scripts de compilation.

| Directive | Signification | Règles |
|---|---|---|
| `%title "text"` | le titre de la cartouche | au plus **63** caractères (au-delà, le titre est coupé, avec un avertissement) ; le dernier `%title` l'emporte. Sans directive, le titre est le nom du fichier de sortie |
| `%version M.N` | la version de la cartouche | exactement des chiffres, un point, des chiffres : `1.0`, `2.13`. `packrom` n'accepte rien d'autre, donc `%version 1.2.3` est une erreur à l'assemblage : `the version "1.2.3" is not of the form MAJOR.MINOR (digits, a dot, digits) that packrom accepts`. Sans directive : `1.0` |
| `%texture NAME "file.png"` | une texture dans la cartouche | `NAME` est facultatif |
| `%sound NAME "file.wav"` | un son dans la cartouche | `NAME` est facultatif |

**Ce qu'est `NAME`.** Pour `%texture TEX_SHIP "..."`, `TEX_SHIP` devient une macro (un nom remplacé par une valeur, comme avec `%define`) qui contient le **numéro** de cette texture ; elle fonctionne donc partout où un nombre fonctionne : `mov R0, TEX_SHIP`, `SELECT_TEXTURE TEX_SHIP`, et même dans un `%if`. La numérotation est celle que `packrom` donne aux entrées du XML, si bien que *le programme et la cartouche ne peuvent pas être en désaccord* :

- Les textures et les sons sont numérotés **séparément**, à partir de 0, dans l'ordre où leurs fichiers apparaissent pour la première fois.
- Nommer **à nouveau le même fichier** donne le même numéro (`%texture TEX_A2 "a/ship.png"` après `TEX_A` pour ce fichier vaut encore 0, et aucune seconde copie n'est empaquetée).
- Une directive sans nom prend quand même un numéro ; simplement, il n'a pas de nom.

**Où peuvent se trouver les directives.** N'importe où avant qu'on en ait besoin : elles peuvent être dans un fichier inclus, et un `resources.inc` partagé (comme ici) est un bon endroit pour elles. Une directive dans un bloc `%if` ignoré, ou dans une macro jamais développée, ne compte pour rien. Avec `-C` (assemblage séparé, chapitre [16](16-advanced-features.fr.md#fichiers-objets-et-éditeur-de-liens)), elles sont acceptées mais **pas enregistrées**, avec un avertissement : donnez-les dans le source de l'exécution finale.

**Quels formats.** PNG et WAV sont ce que lisent les convertisseurs de base, et ce qu'utilise cette série. Une texture ou un son peut aussi être un `.jpg`, `.gif`, `.mp3`, `.ogg`, etc. ; la compilation a alors besoin de [MEDIAtoVIRCON](#autres-formats-de-médias--mediatovircon).

**Où les fichiers sont cherchés.** Le nom de fichier est cherché *à côté du fichier source qui contient la directive*, puis dans les répertoires `-I` (la même recherche que celle de `datafile`). Le nom tel que vous l'avez écrit est conservé pour le XML. Si le fichier est introuvable, ce n'est qu'un **avertissement** (`cannot find the texture file "gone.png" (next to oops.asm or in the -I directories)`) et le nom tel qu'écrit est utilisé ; l'échec arrive alors plus tard, quand le script essaie de convertir le fichier.

## La définition de ROM (XML)

`--rom-xml FILE` écrit la définition après un assemblage réussi. Voici ce qu'il écrit pour le projet du chapitre, avec `v32as -o obj/main.vbin --rom-xml obj/main.xml src/main.asm` (ou, plus souvent, parce que le script de compilation passe l'option pour vous) :

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Build demo" version="1.0" />
    <binary path="main.vbin" />
    <textures>
        <texture path="ship.vtex" />
    </textures>
    <sounds>
        <sound path="beep.vsnd" />
    </sounds>
</rom-definition>
```

(Avec `-b`, pour assembler un BIOS, le type est `bios`.) Le texte est correctement échappé : un titre `Paths & <test>` s'écrit `Paths &amp; &lt;test&gt;`.

### Les règles de chemins

Le XML nomme les fichiers que `packrom` lira. `packrom` résout chaque chemin **par rapport au fichier XML**, donc tout y est écrit de cette façon :

1. **`<binary path>`** est le `.vbin` que vous avez nommé avec `-o`, relatif au XML. Quand les deux sont dans `obj/`, c'est simplement `main.vbin`.
2. **Une texture `.png`** (ou dans un autre format d'image) est nommée d'après le `.vtex` que le convertisseur en fera : **le dossier est supprimé, l'extension changée, et le fichier est attendu à côté du XML.** `%texture ... "../assets/ship.png"` devient `ship.vtex`. Un `.wav` (ou `.mp3`, ...) devient le `.vsnd`, de la même manière.
3. **Deux images de même nom de base** venant de dossiers différents entreraient en collision ; la deuxième reçoit donc `_2`, la troisième `_3`, et ainsi de suite. J'ai essayé avec `a/ship.png`, `b/ship.png` et `gfx/sub/font.png` :

   ```xml
        <texture path="ship.vtex" />
        <texture path="ship_2.vtex" />
        <texture path="font.vtex" />
   ```
   (Le script généré convertit chaque PNG vers le nom correspondant.)
4. **Tout autre fichier** (un `.vtex` ou un `.vsnd` que vous avez fabriqué vous-même, par exemple) est nommé *tel quel*, par son chemin **depuis le XML**. Avec le XML dans `out/` et un `gfx/ready.vtex` existant, l'entrée est `../gfx/ready.vtex`.
5. **L'ordre, c'est le numéro** : le premier `<texture>` est la texture 0.

Si vous écrivez le XML à la main, vous suivez les mêmes règles ; c'est ce qu'a fait le chapitre [3](03-hello-world.fr.md#la-définition-de-rom-à-la-main). Savoir l'écrire à la main est utile pour la seule chose que `v32as` ne sait pas faire : une ROM avec des fichiers pour lesquels il n'a pas de directive.

## Scripts de compilation générés

`v32as --build-scripts` écrit `Make.sh` (Linux et macOS, `#!/bin/bash`, rendu exécutable) et `Make.bat` (Windows, fins de ligne CR LF) à côté de votre source, et assemble comme d'habitude. Les deux scripts contiennent toute la compilation de **ce** programme, déduite des mêmes informations que le XML :

```sh
v32as --build-scripts -o obj/main.vbin src/main.asm
```

Rien n'est écrit si vous ne le demandez pas. `--build-scripts` seul signifie `sh,bat` ; une liste choisit ce que vous voulez parmi `sh`, `bat` et `make` (`--build-scripts=sh`, `--build-scripts=sh,bat,make`), où `make` est [un `Makefile` GNU](#le-makefile-généré). Les options de cette exécution sont mémorisées : `-b`/`-c`, `-D`, `-U`, `-I`, `-w`, `-W...`, `-g`, `--map`, `--title-opt` et `--no-diff-opt-title` sont reprises dans les lignes d'assemblage du script, pour que le script construise ce que votre commande construirait. (Je l'ai lancé avec `-DLEVEL=3 -g -I src` et la ligne d'assemblage est devenue `"$V32AS" -c -D LEVEL=3 -I src --debug=program src/main.asm -o obj/main.vbin --rom-xml obj/main.xml --rom-xml-opt obj/mainOpt.xml --no-build-scripts`.) Un script n'est jamais plus complet que la commande qui l'a écrit.

Ces options ont besoin d'un VBIN écrit dans un fichier : ce sont des erreurs avec `-C`, `-T`, `-n`, `-E`, `-O` et `--v32x`, avec une entrée depuis STDIN, et avec `--standard`.

### Ce que fait chaque étape

| # | Étape | Commande écrite (pour `src/main.asm` et `-o obj/main.vbin`) |
|---|---|---|
| 1 | en-tête, `cd` | `cd` vers le dossier du script lui-même, pour que chaque chemin soit relatif à celui-ci et que le script s'exécute depuis n'importe où ; exporte `V32AS_BUILD_SCRIPT=1` |
| 2 | outils | `V32AS`, `PACKROM`, les convertisseurs valent par défaut le simple nom de l'outil ; l'environnement peut les remplacer. Le script s'arrête avec `ERROR: ... is needed to build, but was not found in PATH` s'il en manque un (les convertisseurs ne sont cherchés que si le projet a des textures ou des sons) |
| 3 | vérification de l'optimiseur | signale que `v32opt` est ignoré s'il est introuvable ou si `NO_OPT` est défini |
| 4 | création des dossiers | `mkdir -p bin obj` (les outils officiels ne les créent pas) |
| 5 | **Optimize the ASM code** | `v32as -E -P --keep-locals -c src/main.asm -o obj/mainPre.asm`, puis `v32opt -O3 obj/mainPre.asm -o obj/mainOpt.asm` (seulement avec `v32opt` ; sans lui, l'étape et son titre sont omis) |
| 6 | **Assemble the ASM code** | `v32as -c src/main.asm -o obj/main.vbin --rom-xml obj/main.xml --rom-xml-opt obj/mainOpt.xml`, puis la même chose pour `obj/mainOpt.asm` |
| 7 | **Convert the textures and sounds** | `png2vircon assets/ship.png -o obj/ship.vtex`, `wav2vircon assets/beep.wav -o obj/beep.vsnd` |
| 8 | **Pack the ROM** | `packrom obj/main.xml -o bin/main.v32`, puis `packrom obj/mainOpt.xml -o bin/mainOpt.v32` |
| 9 | compte rendu | `BUILD SUCCESSFUL` (code de sortie 0) ou `BUILD FAILED` (code de sortie 1) |

Chaque commande qui doit réussir est suivie de `|| abort_build` ; les parties Opt ne produisent que des avertissements si elles échouent. Comme le XML est écrit par l'étape 6 à **chaque** compilation, il correspond toujours aux lignes `%title` et `%texture` du source ; il n'y a pas d'étape séparée « mettre à jour le XML » à oublier.

### Make.sh, ligne par ligne

Voici le `Make.sh` complet du projet de ce chapitre, `examples/ch05-build` :

```sh
#!/bin/bash
# Generated by v32as. Edit the sources (or delete this line and keep a hand-written script)
# rather than this file: it is rewritten by v32as --build-scripts.
# Set V32AS, V32OPT, PACKROM, PNG2VIRCON, WAV2VIRCON or MEDIACONV to use a tool that is not in the PATH,
# and V32OPT_FLAGS (default -O3) to change how v32opt optimizes.

# work from the folder this script is in
cd -- "$(dirname -- "${BASH_SOURCE[0]:-$0}")" || exit 1
```

La ligne marqueur (`Generated by v32as`) est ce qui permet à `v32as` de reconnaître le script comme le sien ([règles de régénération](#règles-de-régénération)). `cd` se place dans le dossier du script lui-même (`BASH_SOURCE` est le chemin du script) ; vous pouvez donc le lancer avec `./Make.sh`, `project/Make.sh` ou depuis un éditeur.

```sh
abort_build()
{
    echo
    echo BUILD FAILED
    exit 1
}

# les outils dont cette compilation a besoin
need_tool()
{
    command -v "$1" >/dev/null 2>&1 || { echo "ERROR: $1 is needed to build, but was not found in PATH"; abort_build; }
}

# indiquer à tout v32as lancé d'ici de ne pas réécrire les scripts en cours d'exécution
export V32AS_BUILD_SCRIPT=1
V32AS="${V32AS:-v32as}"
need_tool "$V32AS"
PACKROM="${PACKROM:-packrom}"
need_tool "$PACKROM"

# les convertisseurs (chaque variable nomme un autre programme) : les fichiers .png et .wav sont convertis par png2vircon et
# wav2vircon, ou par MEDIAtoVIRCON quand le convertisseur de base est introuvable (FORCE_MEDIACONV=1 : toujours) ;
# tout autre format a besoin de MEDIAtoVIRCON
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
```

Chaque outil est une variable (`${V32AS:-v32as}` signifie « la valeur de `V32AS`, ou `v32as` si elle n'est pas définie »), et c'est ainsi que fonctionnent les [variables d'environnement](#variables-denvironnement). `need_tool` vérifie que chacun existe avant de compiler quoi que ce soit. `V32AS_BUILD_SCRIPT=1` est une promesse faite à `v32as` : « tu es à l'intérieur d'une compilation » ; un `v32as` lancé par ce script ne réécrira jamais le script. Les lignes des convertisseurs n'apparaissent que parce que ce projet a une texture et un son (les programmes `hello` sans ressources n'en ont pas) : `pick_converter` prend le `png2vircon` ou le `wav2vircon` de base quand il est installé, et [MEDIAtoVIRCON](#autres-formats-de-médias--mediatovircon) sinon.

```sh
# l'optimiseur est facultatif : sans lui (ou avec NO_OPT défini), seule la compilation normale est faite ;
# V32OPT nomme un autre v32opt, V32OPT_FLAGS change ses options (par défaut -O3)
V32OPT="${V32OPT:-v32opt}"
V32OPT_FLAGS="${V32OPT_FLAGS:--O3}"
HAVE_OPT=0
if [ -z "$NO_OPT" ] && command -v "$V32OPT" >/dev/null 2>&1; then
    HAVE_OPT=1
else
    echo "note: v32opt not used -- skipping the optimized (Opt) build"
fi
OPT_OK=0

# créer les dossiers de sortie, puisque les outils de développement ne le feront pas
mkdir -p bin || abort_build
mkdir -p obj || abort_build
# une cartouche optimisée d'une compilation précédente n'est pas à jour : elle est refaite plus bas, ou pas du tout
rm -f bin/mainOpt.v32
```

```sh
if [ "$HAVE_OPT" = 1 ]; then
    echo
    echo Optimize the ASM code
    echo --------------------------
    if ! "$V32AS" -E -P --keep-locals -c src/main.asm -o obj/mainPre.asm --no-build-scripts; then
        echo "warning: the source did not preprocess -- skipping the optimized (Opt) build"
    elif "$V32OPT" $V32OPT_FLAGS obj/mainPre.asm -o obj/mainOpt.asm; then
        OPT_OK=1
    else
        echo "warning: v32opt failed -- skipping the optimized (Opt) build"
    fi
fi
```

Étape 5. L'optimiseur reçoit du source **prétraité** : `v32as -E -P --keep-locals` n'exécute que le préprocesseur (macros, inclusions, conditions développées ; `-P` omet les marqueurs `# LINE`) et écrit `obj/mainPre.asm`. L'optimiseur ne connaît ni `%macro`, ni `%if`, ni `%rep`, et lirait les deux branches d'un `%if` comme du code exécuté l'un après l'autre ; lui donner le résultat brut évite cela. (Le README de v32as relate un cas où il avait supprimé un `mov` que la branche `%else` « écrasait ».)

`--keep-locals` (nouveau dans `20261128-dev`) est là pour la sortie des compilateurs. Normalement, le préprocesseur renomme une étiquette `.label` locale au fichier en `function__label`, et `v32opt` prend chaque étiquette qui commence par `__function_` pour l'entrée d'une fonction ; chaque boucle d'un programme C ou Lua devenait donc une fonction à part entière et les passes de boucle de l'optimiseur ne voyaient rien : l'exemple C du [chapitre 16](16-advanced-features.fr.md#ce-que-v32opt-fait-au-c) tournait à 1951 cycles par trame dans la compilation Opt, contre 790 sur le texte du compilateur lui-même. Avec cette option, les `.labels` restent tels qu'écrits, et la compilation Opt de la sortie des compilateurs obtient les mêmes 790. Pour de l'assembleur écrit à la main, cela ne change rien de visible, car un fichier écrit à la main a rarement des étiquettes `.local` sous une étiquette `__function_`.

```sh
echo
echo Assemble the ASM code
echo --------------------------
"$V32AS" -c src/main.asm -o obj/main.vbin --rom-xml obj/main.xml --rom-xml-opt obj/mainOpt.xml --no-build-scripts || abort_build
if [ "$OPT_OK" = 1 ]; then
    "$V32AS" -c -I src obj/mainOpt.asm -o obj/mainOpt.vbin --no-build-scripts || { echo "warning: the optimized code did not assemble -- skipping the optimized (Opt) build"; OPT_OK=0; }
fi
```

Étape 6, l'étape centrale. `-c` signifie « pour une cartouche » (c'est la valeur par défaut ; elle est gardée pour qu'une compilation de BIOS avec `-b` soit elle aussi écrite en toutes lettres). `--rom-xml` et `--rom-xml-opt` écrivent les deux définitions. `--no-build-scripts` empêche ce `v32as` de réécrire le script qui l'exécute. Le source optimisé est assemblé avec `-I src`, pour que tout `datafile` ou toute inclusion qu'il nomme encore soit trouvé par rapport au dossier source d'origine.

```sh
echo
echo Convert the textures and sounds
echo --------------------------
"$TEXCONV" assets/ship.png -o obj/ship.vtex || abort_build
"$SNDCONV" assets/beep.wav -o obj/beep.vsnd || abort_build

echo
echo Pack the ROM
echo --------------------------
"$PACKROM" obj/main.xml -o bin/main.v32 || abort_build
if [ "$OPT_OK" = 1 ]; then
    "$PACKROM" obj/mainOpt.xml -o bin/mainOpt.v32 || { echo "warning: the optimized cartridge was not packed"; rm -f bin/mainOpt.v32; }
fi

echo
echo BUILD SUCCESSFUL
```

Étapes 7 à 9. Les conversions écrivent à côté du XML (c'est la règle 2 des règles de chemins) : `obj/ship.vtex` et `obj/beep.vsnd`. Les deux cartouches partagent les fichiers convertis. À l'exécution :

```sh
./Make.sh
```

```text

Optimize the ASM code
--------------------------

Assemble the ASM code
--------------------------

Convert the textures and sounds
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
```

et les dossiers contiennent :

```text
obj/  beep.vsnd  main.vbin  main.xml  mainOpt.asm  mainOpt.vbin  mainOpt.xml  mainPre.asm  ship.vtex
bin/  main.v32  mainOpt.v32
```

### Make.bat

`Make.bat` suit le même plan, en syntaxe batch. Les différences, relevées dans le fichier généré :

| Script shell | Fichier batch |
|---|---|
| `cd -- "$(dirname ...)"` | `cd /d "%~dp0"` (le lecteur et le dossier du script) |
| `need_tool "$TOOL"` (`command -v`) | `call :need_tool "%TOOL%"` (une sous-routine en fin de fichier : un fichier existant, ou `where`) |
| `VAR="${VAR:-default}"` | `if not defined VAR set "VAR=default"` |
| `pick_converter` | le même choix, écrit en toutes lettres pour `TEXCONV` et `SNDCONV` |
| `... \|\| abort_build` | `... \|\| goto :failed` |
| `mkdir -p bin` | `if not exist bin mkdir bin` |
| barres obliques | barres obliques inverses (`src\main.asm`, `obj\main.vbin`) |
| codes de sortie par `exit` | `:failed` affiche `BUILD FAILED` et fait `exit /b 1` ; `:succeeded` affiche `BUILD SUCCESSFUL` et fait `exit /b 0` |

La première ligne est `@echo off` et le marqueur est un commentaire `REM` (`REM Generated by v32as. ...`). `cmd.exe` lit un fichier batch *par position* pendant qu'il l'exécute ; c'est l'une des raisons pour lesquelles le script n'est jamais réécrit pendant son exécution, une règle que la section [plus bas](#règles-de-régénération) énonce.

### La compilation optimisée (Opt)

Quand `v32opt` est dans le `PATH` (ou que `V32OPT` le nomme) et que `NO_OPT` n'est pas défini, le script construit une **seconde cartouche**, `bin/mainOpt.v32`, à partir de la sortie de l'optimiseur, avec le titre `Build demo [optimized]` (le titre est coupé pour laisser de la place au suffixe dans la limite de 63 caractères). Avec plus d'un fichier source, il n'y a pas de compilation optimisée. Un optimiseur absent donne une remarque et une étape qui échoue un avertissement, avec la même formulation dans `Make.sh`, `Make.bat` et le Makefile, ainsi que dans les scripts des autres v32tools ([chapitre 4 de v32opt](../v32opt/04-the-optimized-twin.fr.md#quand-loptimiseur-manque-ou-échoue)). `--title-opt=TEXT` choisit le titre de la cartouche optimisée, et `--no-diff-opt-title` lui donne le même titre que la cartouche normale.

Que change l'optimiseur dans du code écrit à la main ? J'ai comparé `obj/mainPre.asm` avec `obj/mainOpt.asm` pour le projet de ce chapitre. La seule différence est qu'il a supprimé six instructions `mov R0, N` qui chargent une valeur que `R0` contient déjà : la macro `DEFINE_REGION` de `hw.inc` charge `R0` avant chaque écriture sur un port, et pour les zéros et les 16 et 31 répétés (`mov R0, 0` trois fois de suite), le rechargement est redondant. Cela fait 12 mots de moins : `bin/main.v32` fait 35 424 octets et `bin/mainOpt.v32` 35 376. Les deux cartouches ont dessiné des **images identiques** dans v32sim pour la même entrée scriptée (`cmp` sur les deux captures d'écran l'a confirmé).

**Quand lui faire confiance.** `v32opt` est conçu pour la *sortie des compilateurs* (étiquettes `__function_NAME:`, une disposition de pile connue). Sur du code écrit à la main, il fait surtout du travail de type lucarne (*peephole*) comme ci-dessus, et il a un niveau plus agressif (`-O3`, la valeur par défaut que passe le script) qui suppose que le code se comporte comme une sortie de compilateur. Le code qui fait quelque chose d'inhabituel, comme sauter à travers une table (`jmp R`), modifier ses propres instructions en RAM (chapitre [16](16-advanced-features.fr.md#code-auto-modifiant)), dépendre de la longueur exacte d'une routine ou de registres qui survivent à un `call` de façon peu orthodoxe, est précisément là où il peut se tromper. Considérez la cartouche Opt comme un **bonus à vérifier** :

1. compilez les deux et lancez les deux avec la même entrée (`--input=` et `--screenshot-at=` de v32sim en font une vérification d'une ligne ; comparez les captures d'écran, ou faites un `--dump` de quelques variables) ;
2. si elles diffèrent, c'est la cartouche normale qui fait foi ; regardez `diff obj/mainPre.asm obj/mainOpt.asm` et signalez le cas ;
3. utilisez `V32OPT_FLAGS=-O1` (ou `-O2`) pour en demander moins, et `NO_OPT=1` pour s'en passer complètement.

Pour un jeu qui tient déjà largement dans le budget d'une trame, s'en passer entièrement ne coûte rien. Le chapitre [16](16-advanced-features.fr.md#loptimiseur) va plus loin.

### Variables d'environnement

Le script les lit ; vous pouvez donc modifier une compilation sans le modifier :

| Variable | Effet |
|---|---|
| `V32AS`, `PACKROM`, `PNG2VIRCON`, `WAV2VIRCON`, `MEDIACONV`, `V32OPT` | le programme à lancer pour cet outil, s'il n'est pas dans votre `PATH` (`PACKROM=/opt/DevTools/packrom ./Make.sh`). `MEDIACONV` vaut par défaut `MEDIAtoVIRCON`. Si un outil est introuvable : `ERROR: /nonexistent/packrom is needed to build, but was not found in PATH`, `BUILD FAILED` |
| `FORCE_MEDIACONV=1` | convertir aussi les fichiers `.png` et `.wav` avec MEDIAtoVIRCON |
| `V32OPT_FLAGS` | les options de `v32opt` (par défaut `-O3`) |
| `NO_OPT=1` | sauter la compilation optimisée (`note: v32opt not used -- skipping the optimized (Opt) build`) |
| `V32AS_BUILD_SCRIPT=1` | lue par `v32as` (pas par le script) : « ne jamais écrire de scripts de compilation dans cette exécution », comme `--no-build-scripts`. Les scripts la définissent eux-mêmes |

Sous Windows, définissez-les d'abord (`set NO_OPT=1`) puis lancez `Make.bat`.

### Règles de régénération

Les scripts sont réécrits par *les exécutions de `v32as --build-scripts`*, jamais par les exécutions du script. Les règles, d'après `v32as` lui-même :

1. **Un script est à vous ou à v32as, et v32as le sait grâce à une ligne.** Si le fichier existe et ne contient **pas** le commentaire `Generated by v32as` (une ligne qui commence par `# ` dans un script shell ou par `REM ` dans un fichier batch), il n'y touche pas, avec un avertissement :

   ```text
   v32as: warning: /tmp/w5b/ch05-build/Make.sh exists and was not generated by v32as; leaving it alone (--no-build-scripts silences this)
   ```

   (Je l'ai testé : j'ai supprimé la ligne marqueur d'une copie, ajouté une ligne à moi, relancé `--build-scripts`, et le fichier a gardé ma ligne.) Cela couvre un script que vous avez écrit et un script écrit par `v32cc`.
2. **Un script qui porte le marqueur est remplacé** à la prochaine exécution de `--build-scripts` ; c'est ainsi qu'il suit les modifications de votre source (un nouveau `%texture`, une nouvelle option sur la ligne de commande). Si le nouveau texte est identique, le fichier n'est pas touché du tout. Sinon, il est écrit dans un fichier temporaire puis renommé par-dessus l'ancien, si bien qu'un shell qui exécute encore l'ancien `Make.sh` continue de lire l'ancien texte.
3. **Les commandes *à l'intérieur* d'un script généré ne le réécrivent jamais** : elles passent `--no-build-scripts` et définissent `V32AS_BUILD_SCRIPT=1`. Les modifications que vous faites à un script généré survivent donc tant que vous compilez *via* le script. Elles sont perdues la prochaine fois que vous lancez `v32as --build-scripts` à la main sur le source, à moins de retirer le marqueur.
4. `Make.sh`, `Make.bat` et `Makefile` sont jugés séparément : un `Makefile` sans le marqueur n'est jamais remplacé non plus.
5. **Un seul nom de script par dossier** : un second programme compilé avec `--build-scripts` dans le même dossier remplace le script du premier (les programmes du chapitre 3, qui partagent un dossier, sont compilés un par un pour cette raison).
6. Un simple `v32as -o ... file.asm` (sans `--build-scripts`) ne touche jamais aux scripts.

**Où sont-ils écrits ?** À côté du premier fichier source : pour `hello.asm`, c'est le dossier de `hello.asm`. Pour l'organisation `src/main.asm` + `obj/` (la sortie dans `obj/`, ou un dossier `obj/` à côté de `src/`), les scripts vont dans le dossier **parent** : le dossier du projet. `--build-script-dir=DIR` l'indique explicitement.

### Reprendre la main sur le script de compilation

Quand il vous faut plus que ce que le générateur offre (une étape de conversion supplémentaire, un outil de cartes de tuiles, une copie vers un dossier), gardez le script et modifiez-le :

1. Supprimez la ligne `Generated by v32as` en haut de `Make.sh` (et `REM Generated by v32as` de `Make.bat`).
2. Modifiez-le. `v32as` le laissera désormais tranquille, avec un avertissement d'une ligne à chaque fois que vous lancez `--build-scripts` ; utilisez `--no-build-scripts` (ou lancez simplement le script) pour le faire taire.

Retenez qu'après cela, un nouveau `%texture` n'est plus pris en compte tout seul : ajoutez la ligne de conversion à la main. C'est le prix de la reprise en main, et la raison de préférer le script généré tant qu'il fait l'affaire. La vraie alternative pour les projets qui le dépassent est un Makefile, juste après.

### Sans script : --pack

`--pack` fait toute la construction dans la seule commande `v32as` et n'écrit aucun script (il demande v32as `20261220-dev` ou plus récent) : il assemble, écrit la définition (`obj/main.xml`), convertit les textures et les sons, et lance `packrom` pour produire `bin/main.v32`, là où `Make.sh` le met. Il crée les dossiers. Dans le projet de ce chapitre :

```sh
$ v32as --pack -o obj/main.vbin src/main.asm
v32as: packed bin/main.v32
```

La cartouche est identique à celle que construit `Make.sh` avec `NO_OPT=1`. `--pack=ship.v32` donne un autre nom au fichier de sortie. S'il manque un fichier de texture ou de son, rien n'est converti ni empaqueté, `v32as` se termine avec le statut 2, et le VBIN et le XML restent. En retirant `beep.wav` :

```text
src/resources.inc:7:1: warning: cannot find the sound file "../assets/beep.wav" (next to src/resources.inc or in the -I directories)
src/main.asm:7: note: included from here
v32as: --pack: cannot find the sound file '../assets/beep.wav'
v32as: --pack: 1 file that the ROM definition names is missing: the cartridge is not packed (the VBIN and the definition are written)
```

Il ne construit que la cartouche normale, et convertit tout à chaque exécution ; la jumelle optimisée et la reconstruction de ce qui a seulement changé relèvent de `--build-scripts`. Les variables `PACKROM`, `PNG2VIRCON`, `WAV2VIRCON` et `MEDIACONV` désignent les programmes, comme pour les scripts.

## Autres formats de médias : MEDIAtoVIRCON

Les convertisseurs de base lisent PNG et WAV. [MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON) est un convertisseur communautaire qui transforme d'autres images (JPEG, GIF, BMP, TGA, WebP, ...) en `.vtex` et d'autres sons (MP3, Ogg, FLAC, AIFF, ...) en `.vsnd`, à l'aide de FFmpeg ([installation](02-installing.fr.md#étape-3--outils-facultatifs)). Les scripts et le Makefile générés l'appellent d'eux-mêmes :

- Les fichiers `.png` et `.wav` vont à `png2vircon` et `wav2vircon`, comme avant. MEDIAtoVIRCON prend le relais quand le convertisseur de base est introuvable, ou toujours avec `FORCE_MEDIACONV=1`.
- Tous les autres formats vont à MEDIAtoVIRCON (`MEDIACONV` nomme le programme). Un projet qui n'utilise que PNG et WAV n'en a pas besoin.
- Dans une compilation de BIOS (`-b`), les sons qu'il convertit reçoivent `--bios`, qui impose la limite de son du BIOS.

Avec un `ship.jpg` et un `music.mp3` à côté du PNG et du WAV du chapitre (faits avec `ffmpeg -i ship.png ship.jpg` et `ffmpeg -i beep.wav music.mp3`),

```asm
%title   "Media demo"
%texture TEX_SHIP  "assets/ship.png"
%texture TEX_PHOTO "assets/ship.jpg"
%sound   SND_BEEP  "assets/beep.wav"
%sound   SND_MUSIC "assets/music.mp3"
_start:
    hlt
```

`v32as --build-scripts -o obj/media.vbin media.asm` écrit ces lignes de conversion dans `Make.sh` :

```sh
"$TEXCONV" assets/ship.png -o obj/ship.vtex || abort_build
"$MEDIACONV" assets/ship.jpg -o obj/ship_2.vtex || abort_build
"$SNDCONV" assets/beep.wav -o obj/beep.vsnd || abort_build
"$MEDIACONV" assets/music.mp3 -o obj/music.vsnd || abort_build
```

(`ship.png` et `ship.jpg` donneraient tous deux `ship.vtex` ; le second devient donc `ship_2.vtex`, dans le XML et dans le script.) Quand MEDIAtoVIRCON est nécessaire et absent, le script s'arrête avant de construire quoi que ce soit : `ERROR: MEDIAtoVIRCON is needed to convert media other than PNG and WAV, but was not found in PATH`. Vous pouvez aussi le lancer à la main, par exemple `MEDIAtoVIRCON -v assets/ship.jpg -o ship.vtex` :

```text
"assets/ship.jpg": jpeg (by content)
wrote "ship.vtex": texture 32x32
```

## Organisation des projets

L'endroit où les fichiers aboutissent dépend de `-o` et de l'emplacement du source. L'organisation qu'utilise cette série, et celle à recommander, sépare **les sources et les ressources** de **tout ce qui est fabriqué** :

```text
hello/
  clear.asm  hello.asm  ...       les sources
  assets/ship.png                 les ressources (et make_assets.py)
  Make.sh  Make.bat               générés, à côté du source
  obj/                            sous-produits : .vbin  .xml  .vtex  .vsnd  *Pre.asm  *Opt.asm
  bin/                            les cartouches : NAME.v32  NAMEOpt.v32
```

compilé avec

```sh
v32as --build-scripts -o obj/hello.vbin hello.asm && ./Make.sh
```

Pourquoi cette organisation :

- **Le nettoyage tient en une commande qui ne peut pas faire de dégâts** : `rm -rf bin obj` supprime tous les produits de compilation et rien de ce que vous avez écrit (ajoutez `Make.sh Make.bat` si vous voulez les supprimer aussi ; ils sont générés, et un `.gitignore` de gestion de versions peut lister `bin/`, `obj/`, `Make.sh`, `Make.bat`).
- **Les sources restent lisibles.** Une compilation laisse une douzaine de fichiers (`.vbin`, `.xml`, `.vtex`, `*Pre.asm`, `*Opt.asm`, `.debug`, `.sym`). À côté du source, ils l'enterrent.
- **Le XML et les ressources converties se trouvent ensemble dans `obj/`**, de sorte que les noms simples dans le XML (`ship.vtex`) sont justes sans autre réflexion.
- `v32as` crée les dossiers de sortie manquants pour ses propres sorties (`-o`, `--rom-xml`, listings) ; il n'y a donc rien à créer avec `mkdir` avant la première compilation ; le script généré crée `bin/` et `obj/` pour les outils qui ne le font pas. (Les anciennes versions de `v32as`, avant 20261128-dev, s'arrêtent avec `cannot write 'obj/...': No such file or directory`. `mkdir obj` règle le problème.)

Pour tout ce qui dépasse deux ou trois fichiers, ajoutez un dossier `src/`, comme dans [examples/ch05-build](examples/ch05-build/) :

```text
ch05-build/
  src/  main.asm  ship.asm  defs.inc  resources.inc     les sources
  assets/  ship.png  beep.wav                           les ressources
  make_assets.py
  Make.sh  Make.bat                                     générés : dans le dossier du projet, pas dans src/
  Makefile                                              l'alternative écrite à la main
  obj/  main.vbin  main.xml  mainOpt.xml  ship.vtex  beep.vsnd  mainPre.asm  mainOpt.asm ...
  bin/  main.v32  mainOpt.v32
```

```sh
v32as --build-scripts -o obj/main.vbin src/main.asm && ./Make.sh
```

`v32as` voit que le source est dans un dossier nommé `src` et la sortie dans `obj`, et traite le **parent comme dossier du projet** : les scripts y vont, et tous les chemins qu'ils contiennent y sont relatifs (`src/main.asm`, `assets/ship.png`, `obj/main.vbin`). Les chemins dans `%include "defs.inc"` sont relatifs au fichier qui inclut (`src/`) ; les chemins des directives sont relatifs au fichier qui les contient (`../assets/ship.png` depuis `src/resources.inc`) ; la bibliothèque partagée est `%include "../../lib/hw.inc"` depuis `src/`.

L'organisation la plus simple de toutes, sans `-o`, laisse `hello.vbin`, `hello.xml` et les ressources converties à côté du source (et `Make.sh` écrit quand même la cartouche dans `bin/`). Elle fonctionne, et c'est ce que vous obtenez avec `v32as --build-scripts hello.asm` ; elle est simplement encombrée.

## Le Makefile généré

`--build-scripts=make` (seul ou avec les autres) écrit un `Makefile` GNU avec les étapes de `Make.sh` sous forme de règles, pour que `make` ne recompile que ce qui a changé :

```sh
v32as --build-scripts=sh,bat,make -o obj/main.vbin src/main.asm
```

Le dossier du chapitre contient déjà un `Makefile` écrit à la main, que `v32as` ne remplacera pas ; pour essayer, travaillez dans une copie du dossier (avec `examples/lib/` à côté) et mettez d'abord ce fichier de côté. Voici ce qui est écrit :

<details><summary>Le Makefile généré</summary>

```make
# Generated by v32as. Edit the sources (or delete this line and keep a hand-written Makefile)
# rather than this file: it is rewritten by v32as --build-scripts=make.

# tell any v32as started from here not to rewrite the build scripts
export V32AS_BUILD_SCRIPT = 1

V32AS ?= v32as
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
	rm -f obj/main.vbin obj/main.xml bin/main.v32 obj/main.d obj/mainPre.asm obj/mainOpt.asm obj/mainOpt.vbin obj/mainOpt.xml bin/mainOpt.v32 obj/main.d.made obj/ship.vtex obj/beep.vsnd

obj/main.xml obj/mainOpt.xml: obj/main.vbin

obj/main.vbin: src/main.asm
	$(call need,$(V32AS))
	@mkdir -p bin obj
	$(V32AS) -c src/main.asm -o obj/main.vbin --rom-xml obj/main.xml --rom-xml-opt obj/mainOpt.xml -MD -MP -MF obj/main.d -MT obj/main.vbin --no-build-scripts
	@touch obj/main.d.made

# the compile step writes the dependency file and then a stamp. If something else wrote its output last (the run
# that wrote this Makefile, Make.sh, a command typed by hand), make compiles again, to learn the includes
V32_HASH := \#
ifneq ($(shell test -f obj/main.d.made && ! test obj/main.vbin -nt obj/main.d.made && echo current),current)
obj/main.vbin: v32-compile-again
endif
.PHONY: v32-compile-again
v32-compile-again:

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
bin/mainOpt.v32: obj/main.vbin obj/mainOpt.xml obj/ship.vtex obj/beep.vsnd
	@mkdir -p bin obj
	@rm -f bin/mainOpt.v32
	@run() { echo "$$*"; "$$@"; }; \
	if ! run $(V32AS) -E -P --keep-locals -c src/main.asm -o obj/mainPre.asm --no-build-scripts; then echo "warning: the source did not preprocess -- skipping the optimized (Opt) build"; \
	elif ! run $(V32OPT) $(V32OPT_FLAGS) obj/mainPre.asm -o obj/mainOpt.asm; then echo "warning: v32opt failed -- skipping the optimized (Opt) build"; \
	elif ! run $(V32AS) -c -I src obj/mainOpt.asm -o obj/mainOpt.vbin --no-build-scripts; then echo "warning: the optimized code did not assemble -- skipping the optimized (Opt) build"; \
	elif ! run $(PACKROM) obj/mainOpt.xml -o bin/mainOpt.v32; then echo "warning: the optimized cartridge was not packed"; rm -f bin/mainOpt.v32; \
	fi

-include obj/main.d
```

</details>

Depuis une arborescence propre (`make clean` d'abord) :

```text
$ make
v32as -c src/main.asm -o obj/main.vbin --rom-xml obj/main.xml --rom-xml-opt obj/mainOpt.xml -MD -MP -MF obj/main.d -MT obj/main.vbin --no-build-scripts
png2vircon assets/ship.png -o obj/ship.vtex
wav2vircon assets/beep.wav -o obj/beep.vsnd
packrom obj/main.xml -o bin/main.v32
v32as -E -P --keep-locals -c src/main.asm -o obj/mainPre.asm --no-build-scripts
v32opt -O3 obj/mainPre.asm -o obj/mainOpt.asm
v32as -c -I src obj/mainOpt.asm -o obj/mainOpt.vbin --no-build-scripts
packrom obj/mainOpt.xml -o bin/mainOpt.v32
$ make
make: Nothing to be done for 'all'.
```

- Il lit les variables des scripts, depuis l'environnement ou la ligne de commande : `make NO_OPT=1`, `make V32OPT=...`, `make PACKROM=/opt/DevTools/packrom`, `make FORCE_MEDIACONV=1`.
- Une étape de la cartouche optimisée qui échoue donne un avertissement, comme dans `Make.sh` ; `make` réussit quand même avec la cartouche normale.
- `make clean` supprime ce que le Makefile construit.
- Un fichier inclus par `%include` est un prérequis grâce à `obj/main.d`, que l'étape d'assemblage du Makefile lui-même écrit (`-MD`).

## Écrire votre propre Makefile

Le script généré recompile *tout* à chaque fois, et les fichiers générés sont réécrits par la prochaine exécution de `--build-scripts` ; ils ne peuvent donc pas accueillir les étapes propres à votre projet. Un `Makefile` à vous ne recompile que ce qui a changé et c'est l'endroit naturel pour ajouter des étapes. Celui du projet de ce chapitre est [examples/ch05-build/Makefile](examples/ch05-build/Makefile) :

```make
V32AS      ?= v32as
PACKROM    ?= packrom
PNG2VIRCON ?= png2vircon
WAV2VIRCON ?= wav2vircon

NAME  := main
SRC   := src/$(NAME).asm
OBJ   := obj
BIN   := bin

# chaque PNG devient un .vtex et chaque WAV un .vsnd, à côté du XML
VTEXS := $(patsubst assets/%.png,$(OBJ)/%.vtex,$(wildcard assets/*.png))
VSNDS := $(patsubst assets/%.wav,$(OBJ)/%.vsnd,$(wildcard assets/*.wav))

.PHONY: all clean
all: $(BIN)/$(NAME).v32

# 3. empaqueter : le XML nomme le .vbin, les fichiers .vtex et .vsnd
$(BIN)/$(NAME).v32: $(OBJ)/$(NAME).vbin $(VTEXS) $(VSNDS) | $(BIN)
	$(PACKROM) $(OBJ)/$(NAME).xml -o $@

# 1. assembler : une seule exécution écrit le .vbin, le XML et (-MD) obj/main.d
$(OBJ)/$(NAME).vbin: $(SRC) | $(OBJ)
	$(V32AS) -MD -MP --rom-xml $(OBJ)/$(NAME).xml -o $@ $<

# le XML sort de la même commande : on le dit, sans rien de plus à faire
$(OBJ)/$(NAME).xml: $(OBJ)/$(NAME).vbin ;

# 2. convertir les ressources
$(OBJ)/%.vtex: assets/%.png | $(OBJ)
	$(PNG2VIRCON) $< -o $@

$(OBJ)/%.vsnd: assets/%.wav | $(OBJ)
	$(WAV2VIRCON) $< -o $@

# dossiers de sortie : les outils ne les créent pas
$(OBJ) $(BIN):
	mkdir -p $@

clean:
	rm -rf obj bin

# le fichier de dépendances écrit par -MD : chaque %include des sources
-include $(OBJ)/$(NAME).d
```

Lancez-le (sortie depuis une arborescence propre) :

```sh
make
```

```text
mkdir -p obj
v32as -MD -MP --rom-xml obj/main.xml -o obj/main.vbin src/main.asm
png2vircon assets/ship.png -o obj/ship.vtex
wav2vircon assets/beep.wav -o obj/beep.vsnd
mkdir -p bin
packrom obj/main.xml -o bin/main.v32
```

et une seconde fois :

```text
make: Nothing to be done for 'all'.
```

Modifiez la date d'un fichier inclus et seules les étapes qui en dépendent s'exécutent (`touch src/defs.inc; make`) :

```text
v32as -MD -MP --rom-xml obj/main.xml -o obj/main.vbin src/main.asm
packrom obj/main.xml -o bin/main.v32
```

Les textures ne sont pas reconverties : leurs PNG n'ont pas changé.

### Pourquoi `-MD -MP`

La partie difficile d'un Makefile pour l'assembleur est de savoir que `main.vbin` ne dépend pas seulement de `main.asm`, mais de **chaque fichier qu'il inclut par `%include`**, ce que `make` ne peut pas savoir. `-MD` fait en sorte que `v32as` le lui dise. Il écrit un *fichier de dépendances* à côté de la sortie, `obj/main.d` (le nom de la sortie avec `.d` ; `-MF FILE` lui donne un autre nom, `-MT TARGET` nomme la cible dans la règle) :

```make
obj/main.vbin: \
  src/main.asm \
  src/../../lib/hw.inc \
  src/resources.inc \
  src/defs.inc \
  src/ship.asm

src/../../lib/hw.inc:

src/resources.inc:

src/defs.inc:

src/ship.asm:
```

(Les fichiers inclus et les fichiers `datafile` sont listés. Les fichiers PNG et WAV ne le sont *pas* : ce sont les règles génériques des `.vtex` et `.vsnd` qui les suivent.) La ligne `-include obj/main.d` intègre cette règle au Makefile ; le `-` initial rend silencieuse la première compilation, quand il n'y a pas encore de `.d`. **`-MP`** ajoute les règles vides (les lignes qui se terminent par `:` sans rien après). Elles servent le jour où vous supprimez ou renommez un fichier inclus : sans elles, `make` s'arrêterait avec « No rule to make target `src/old.inc` » parce que l'ancien `.d` le nomme encore ; avec elles, `make` recompile simplement.

### Remarques sur le Makefile

- **`--rom-xml` dans la règle** garantit que le XML est toujours juste, comme avec le script. Comme une seule commande fabrique deux fichiers, la règle du XML a une recette vide (`;`) : « il est fabriqué par la règle ci-dessus ».
- **Les prérequis d'ordre seul** (`| $(OBJ)`, après la barre) créent les dossiers sans faire dépendre chaque fichier de la date du dossier.
- **Le Makefile ne construit que la cartouche normale.** Il ne lance pas `v32opt` ; ajoutez des règles si vous le voulez.
- **Vérifiez que les deux voies sont d'accord.** J'ai compilé le projet des deux façons et comparé les cartouches : `cmp bin/main.v32`, sur le fichier produit par `make` et sur celui de `Make.sh`, a confirmé qu'ils sont identiques.
- **Utilisez de vrais caractères de tabulation** dans les recettes (les lignes sous une règle), comme l'exige `make`.
- **Sous Windows**, utilisez `mingw32-make` ou le `make` de MSYS2 ([chapitre 2](02-installing.fr.md#windows--compiler-avec-msys2-et-mingw)) ; `rm -rf` et `mkdir -p` viennent aussi de MSYS2.
- Si vous gardez un `Makefile` *et* un `Make.sh` généré, ils construisent les mêmes fichiers dans `obj/` et `bin/` ; utilisez l'un ou l'autre. Pour empêcher `v32as --build-scripts` de réécrire `Make.sh` dans votre dos, n'utilisez simplement pas `--build-scripts` : le Makefile ne l'utilise pas.

## Erreurs courantes

| Symptôme | Cause et solution |
|---|---|
| `error: the version "1.2.3" is not of the form MAJOR.MINOR` | `%version` n'accepte que `digits.digits` (des chiffres, un point, des chiffres). |
| `ERROR: MEDIAtoVIRCON is needed to convert media other than PNG and WAV, but was not found in PATH` | Une texture ou un son est dans un autre format. [Installez MEDIAtoVIRCON](02-installing.fr.md#étape-3--outils-facultatifs), définissez `MEDIACONV`, ou convertissez vous-même le fichier en PNG ou en WAV. |
| `warning: cannot find the texture file "gone.png"`, puis `png2vircon: error: cannot open input file "gone.png"` et `BUILD FAILED` | Le chemin est relatif au fichier qui contient le `%texture`, pas au dossier de votre shell ; vérifiez l'orthographe et les `..`. L'assembleur ne fait qu'avertir ; l'échec arrive à l'étape de conversion. |
| le programme affiche la mauvaise image | Le numéro d'une texture est sa position parmi les lignes `%texture`. Utilisez le `NAME`, jamais un `0` ou un `1` littéral. Un nouveau `%texture` au milieu de la liste renumérote ceux qui le suivent ; recompilez donc tout. |
| `packrom: error: ...` à propos d'un `.vtex` manquant | Le `.vtex` doit être **à côté du XML**. Convertissez dans le même dossier que le XML (`png2vircon x.png -o obj/x.vtex` pour `obj/main.xml`). |
| `cannot write 'bin/main.v32'` de la part de `packrom` | `packrom` ne crée pas `bin/`. `mkdir -p bin`, ou utilisez le script généré. |
| `warning: ... exists and was not generated by v32as; leaving it alone` | Vous avez un `Make.sh` sans le marqueur. C'est attendu si vous en avez repris la main ; ajoutez `--no-build-scripts` pour masquer l'avertissement. |
| `Make.sh` recompile *un autre* programme | Un seul nom de script par dossier : le dernier `--build-scripts` l'emporte. Donnez à chaque programme son propre dossier, ou compilez avec vos propres scripts. |
| vous avez changé `%title`, mais la cartouche a toujours l'ancien titre | Vous avez lancé `packrom` sur un ancien XML. Le XML est réécrit par l'étape d'**assemblage** ; recompilez donc avec `Make.sh`, ou avec `make`, qui en dépend. |
| `BUILD FAILED` avec un message que vous ne voyez pas | Le message de l'outil en échec se trouve *au-dessus* de `BUILD FAILED`. Remontez. |
| la cartouche Opt se comporte différemment | Voir [la compilation optimisée](#la-compilation-optimisée-opt) : faites confiance à la cartouche normale, et comparez. |
| `Permission denied` sur `./Make.sh` | Le bit d'exécution a été perdu lors d'une copie ; `chmod +x Make.sh` ou `bash Make.sh`. |

Ensuite : le préprocesseur et les macros, qui ont raccourci les programmes des derniers chapitres : [chapitre 6](06-preprocessor-and-macros.fr.md).

---

← [4. L'essentiel de l'assembleur](04-assembly-essentials.fr.md) · [Index](README.fr.md) · [6. Le préprocesseur et les macros](06-preprocessor-and-macros.fr.md) →
