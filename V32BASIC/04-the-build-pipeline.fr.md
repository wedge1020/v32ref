[English](04-the-build-pipeline.md) | [Español](04-the-build-pipeline.es.md) | **Français**

# 4. La chaîne de compilation

Le [chapitre 3](03-hello-world.fr.md) a construit une cartouche à la main, puis avec un script. Ce chapitre parcourt la compilation en détail : ce que le programme lui-même indique à la compilation, la définition de la cartouche et ses règles de chemins, les scripts de compilation ligne par ligne, les textures et les sons, et les options de `V32BASIC`. À la fin, vous saurez tenir votre propre script ou Makefile au lieu de ceux qui sont générés.

Les exemples utilisent [examples/pong/](examples/pong/README.fr.md), le jeu du [chapitre 10](10-tutorial-pong.fr.md), parce qu'il comporte une texture et quatre sons.

## Sommaire

- [Ce que le programme indique à la compilation](#ce-que-le-programme-indique-à-la-compilation)
  - [Métacommandes](#métacommandes)
  - [Fichiers nommés par le programme](#fichiers-nommés-par-le-programme)
- [La définition de la cartouche](#la-définition-de-la-cartouche)
- [Les scripts de compilation](#les-scripts-de-compilation)
  - [Make.sh, partie par partie](#makesh-partie-par-partie)
  - [Make.bat](#makebat)
  - [La jumelle optimisée](#la-jumelle-optimisée)
  - [Variables qui modifient les scripts](#variables-qui-modifient-les-scripts)
- [Organisation des projets](#organisation-des-projets)
- [Votre propre script ou Makefile](#votre-propre-script-ou-makefile)
- [Les options de V32BASIC](#les-options-de-v32basic)
- [Compiler pour les tests : mkcart.py](#compiler-pour-les-tests--mkcartpy)

## Ce que le programme indique à la compilation

### Métacommandes

Une **métacommande** est un commentaire qui commence par `$`, comme en QBasic. V32BASIC lit celles-ci :

| Métacommande | Effet |
|---|---|
| `'$TITLE: 'Pong'` | le titre de la cartouche, dans la définition et dans l'en-tête de la cartouche (par défaut : le nom du fichier) |
| `'$VERSION: '1.0'` | la version de la cartouche, `major.minor` (par défaut 1.0) |
| `'$SAVEID: 'V32BASIC SNAKE'` | le nom qui marque la carte mémoire comme appartenant à ce jeu ([chapitre 13](13-data-includes-and-saves.fr.md#à-qui-appartient-la-carte)) |
| `'$INCLUDE: 'file.bi'` | lit un autre fichier source à sa place ([chapitre 13](13-data-includes-and-saves.fr.md#fichiers-dinclusion)) |
| `'$PADKEYS: 'OFF'` | la manette 0 ne tape plus de touches dans `INKEY$` ([chapitre 8](08-input.fr.md#le-clavier)) |
| `'$ARROWKEYS: 'V32DOS'` | les flèches arrivent dans `INKEY$` sous forme d'un seul caractère, comme en V32DOS BASIC |

Elles fonctionnent aussi après `REM` (`REM $TITLE: 'Pong'`). Les autres métacommandes, comme le `'$DYNAMIC` de QBasic, sont lues puis ignorées : les anciens programmes n'ont donc pas besoin d'être modifiés.

### Fichiers nommés par le programme

Deux fonctions placent des fichiers dans la cartouche :

```basic
CONST SHEET = TEXTURE("assets/pong.png")       ' texture 0
CONST SNDHIT = SOUNDFILE("assets/hit.wav")     ' son 0
CONST SNDWALL = SOUNDFILE("assets/wall.wav")   ' son 1
```

Chacune est un nombre fixé au moment de la traduction du programme, dans l'ordre où les fichiers sont nommés pour la première fois : la première texture est 0, la suivante 1, et nommer de nouveau le même fichier donne le même nombre. C'est pourquoi elles peuvent être des `CONST`. Le chemin est une chaîne entre guillemets, relative au fichier `.bas` (y compris quand le `TEXTURE` se trouve dans un fichier d'inclusion situé dans un autre dossier), et `/` fonctionne sur tous les systèmes.

Le traducteur transmet la liste à v32cc, qui l'écrit dans la définition de la cartouche et dans les scripts de compilation. Ainsi, **le programme est la seule liste de ses fichiers** : il n'y a pas de fichier de ressources séparé à tenir à jour.

## La définition de la cartouche

`--rom-xml=FILE` demande la définition. Pour Pong :

```sh
$ V32BASIC pong.bas -o obj/pong.vbin --rom-xml=obj/pong.xml
$ cat obj/pong.xml
```

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Pong" version="1.0" />
    <binary path="pong.vbin" />
    <textures>
        <texture path="pong.vtex" />
    </textures>
    <sounds>
        <sound path="hit.vsnd" />
        <sound path="wall.vsnd" />
        <sound path="point.vsnd" />
        <sound path="over.vsnd" />
    </sounds>
</rom-definition>
```

Trois règles expliquent tout son contenu :

1. **Les chemins sont relatifs au dossier de la définition.** `packrom` lit `pong.vbin` dans `obj/`, parce que la définition se trouve dans `obj/`.
2. **Les textures et les sons sont désignés par leurs fichiers convertis**, `.vtex` et `.vsnd`, avec le nom du PNG ou du WAV et sans le dossier. La compilation convertit `assets/pong.png` en `obj/pong.vtex`. Deux fichiers de même nom dans des dossiers différents entreraient en collision : gardez des noms uniques.
3. **L'ordre est la numérotation.** Le premier `<texture>` est la texture 0, c'est-à-dire ce qu'a renvoyé `TEXTURE("assets/pong.png")`. Ne réordonnez jamais la liste à la main.

## Les scripts de compilation

Avec `--rom-xml`, `V32BASIC` écrit aussi `Make.sh` et `Make.bat` à côté du `.bas`. Ils sont réécrits à chaque exécution de ce type : ne les modifiez donc pas. Changez le programme, ou tenez votre propre script ([plus bas](#votre-propre-script-ou-makefile)).

### Make.sh, partie par partie

Il commence par se placer dans son propre dossier, pour fonctionner depuis n'importe où, et par vérifier que chaque outil dont il a besoin est dans le `PATH`, pour qu'un outil manquant échoue dès le départ en donnant son nom :

```sh
cd -- "$(dirname -- "${BASH_SOURCE[0]:-$0}")" || exit 1
...
V32BASIC="${V32BASIC:-V32BASIC}"
need_tool "$V32BASIC"
need_tool v32as
PACKROM="${PACKROM:-packrom}"
need_tool "$PACKROM"
```

Les convertisseurs sont choisis ensuite : les officiels `png2vircon` et `wav2vircon`, ou le `MEDIAtoVIRCON` communautaire quand ils manquent. Puis viennent les dossiers, puisque les outils officiels ne les créent pas :

```sh
mkdir -p bin
mkdir -p obj
```

Les quatre étapes suivent. La traduction et la compilation se font en un seul appel à `V32BASIC`, qui écrit l'assembleur ; `--no-build-scripts` l'empêche de réécrire le script en cours d'exécution :

```sh
echo Translate and compile the BASIC code
"$V32BASIC" pong.bas -o obj/pong.asm --rom-xml=obj/pong.xml --no-build-scripts || abort_build

echo Assemble the ASM code
v32as -c obj/pong.asm -o obj/pong.vbin || abort_build

echo Convert the textures and sounds
"$TEXCONV" assets/pong.png -o obj/pong.vtex || abort_build
"$SNDCONV" assets/hit.wav -o obj/hit.vsnd || abort_build
"$SNDCONV" assets/wall.wav -o obj/wall.vsnd || abort_build
"$SNDCONV" assets/point.wav -o obj/point.vsnd || abort_build
"$SNDCONV" assets/over.wav -o obj/over.vsnd || abort_build

echo Pack the ROM
"$PACKROM" obj/pong.xml -o bin/pong.v32 || abort_build
```

(`v32as -c` assemble pour une cartouche, dont le programme commence à l'adresse `0x20000000`.) La sortie est brève :

```sh
$ ./Make.sh
note: v32opt not used -- skipping the optimized (Opt) build

Translate and compile the BASIC code
--------------------------

Assemble the ASM code
--------------------------

Convert the textures and sounds
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
```

Tout ce qui échoue affiche son propre message, puis `BUILD FAILED`, et le script s'arrête avec le code de sortie 1.

### Make.bat

`Make.bat` effectue les mêmes étapes pour l'invite de commandes de Windows, avec les mêmes variables d'outils (`set PACKROM=...`). Lancez-le avec `Make.bat`, ou par un double-clic.

### La jumelle optimisée

Quand `v32opt` est dans le `PATH`, les scripts construisent une seconde cartouche à partir du même programme : `v32opt -O3` réécrit `obj/pong.asm` en `obj/pongOpt.asm`, qui est assemblé puis empaqueté à partir de `obj/pongOpt.xml` dans `bin/pongOpt.v32`. Les deux devraient se jouer de la même façon ; la jumelle utilise moins de cycles par trame. Si quelque chose échoue du côté optimisé, le script avertit et conserve la cartouche normale. `NO_OPT=1 ./Make.sh` saute la jumelle.

### Variables qui modifient les scripts

| Variable | Défaut | Ce qu'elle change |
|---|---|---|
| `V32BASIC` | `V32BASIC` | le traducteur à lancer |
| `PACKROM` | `packrom` | l'empaqueteur |
| `PNG2VIRCON`, `WAV2VIRCON` | `png2vircon`, `wav2vircon` | les convertisseurs |
| `MEDIACONV` | `MEDIAtoVIRCON` | le convertisseur utilisé quand les officiels manquent |
| `FORCE_MEDIACONV` | non définie | `1` : toujours utiliser `MEDIAtoVIRCON` |
| `V32OPT`, `V32OPT_FLAGS` | `v32opt`, `-O3` | l'optimiseur et ses options |
| `NO_OPT` | non définie | `1` : pas de jumelle optimisée |

v32cc et v32as sont trouvés par `V32BASIC` lui-même, grâce à `$V32CC` et `$V32AS` ([chapitre 2](02-installing.fr.md#où-v32basic-trouve-son-environnement-dexécution-et-ses-outils)).

## Organisation des projets

Les exemples de cette série suivent tous la même organisation :

```text
pong/
├── pong.bas            le programme (et les étapes, pong1.bas, pong2.bas)
├── make_assets.py      écrit assets/ : les images et les sons sont générés, on peut donc les modifier
├── assets/
│   ├── pong.png
│   └── hit.wav ...
├── Make.sh, Make.bat   écrits par V32BASIC
├── obj/                tout ce qui est produit en chemin
└── bin/                la cartouche
```

Le scroller du [chapitre 12](12-tutorial-scroller.fr.md) ajoute des fichiers d'inclusion sous `assets/` (`layout.bi`, `terrain1.bi`), écrits par son `make_assets.py` à côté des images qu'ils décrivent.

## Votre propre script ou Makefile

Un projet comportant plusieurs programmes (les dossiers d'exemples contiennent le jeu complet et ses étapes côte à côte) a besoin d'une compilation à lui. `--no-build-scripts` laisse les scripts générés tranquilles, et toute la compilation tient en quatre commandes :

```sh
V32BASIC pong.bas -o obj/pong.vbin --rom-xml=obj/pong.xml --no-build-scripts
png2vircon assets/pong.png -o obj/pong.vtex
for s in hit wall point over; do wav2vircon assets/$s.wav -o obj/$s.vsnd; done
packrom obj/pong.xml -o bin/pong.v32
```

Sous forme de Makefile, avec la cartouche qui dépend de tout ce qui la compose :

```make
SOUNDS = hit wall point over
VSND   = $(SOUNDS:%=obj/%.vsnd)

bin/pong.v32: obj/pong.vbin obj/pong.vtex $(VSND)
	@mkdir -p bin
	packrom obj/pong.xml -o $@

obj/pong.vbin: pong.bas
	@mkdir -p obj
	V32BASIC pong.bas -o $@ --rom-xml=obj/pong.xml --no-build-scripts

obj/%.vtex: assets/%.png
	@mkdir -p obj
	png2vircon $< -o $@

obj/%.vsnd: assets/%.wav
	@mkdir -p obj
	wav2vircon $< -o $@

clean:
	rm -rf obj bin
```

Si le programme inclut d'autres fichiers par `'$INCLUDE`, listez-les aussi comme prérequis de `obj/pong.vbin`.

## Les options de V32BASIC

Ce que demande l'extension du fichier de sortie :

| `-o` | Étapes exécutées | Remarques |
|---|---|---|
| `x.c` (ou pas de `-o` : `PROGRAM.c`) | traduire | les marqueurs `#line` sont actifs, si bien que les messages de v32cc renvoient au `.bas` |
| `x.asm` | traduire, compiler | le C est supprimé, sauf avec `--keep-c` |
| `x.vbin` | traduire, compiler, assembler | l'assembleur est conservé à côté |

Les options, selon leur usage :

| Option | Défaut | Signification |
|---|---|---|
| `--rom-xml=FILE` | | écrire la définition de la cartouche (et les scripts de compilation) |
| `--no-build-scripts` | | avec `--rom-xml` : ne pas écrire `Make.sh` et `Make.bat` |
| `-g` | désactivé | des marqueurs `#line` vers le `.bas`, et `-g` pour v32cc et v32as : v32sim indique alors `pong.bas:LINE` ([chapitre 14](14-memory-and-assembly.fr.md#débogage)) |
| `--no-line-markers` | | du C sans lignes `#line`, pour la lecture |
| `--keep-c` | | conserver le C quand la sortie est `.asm` ou `.vbin` |
| `--cc=PATH`, `--as=PATH` | `$V32CC`, `$V32AS`, à côté de V32BASIC, `PATH` | le compilateur et l'assembleur |
| `--cc-opt=OPT` | | une option de plus pour v32cc (à répéter pour en passer d'autres) |
| `--bounds-check` / `--no-bounds-check` | vérifiés | les indices de tableaux sont vérifiés (`Subscript out of range`) ou non ; sans vérification, c'est environ trois fois plus rapide dans les boucles qui manipulent beaucoup de tableaux |
| `--tmp-words=N` | 16384 | l'espace de travail des chaînes, en mots ([chapitre 5](05-basic-on-vircon32.fr.md#des-chaînes-sans-ramasse-miettes)) |
| `--gosub-depth=N` | 64 | la profondeur maximale d'imbrication des `GOSUB` dans une procédure |
| `--kbd-port=N` | `auto` | le port de manette d'un clavier v32kbd pour `INKEY$` et `INPUT`, de 1 à 3 ; `auto` le trouve sur n'importe lequel (0 : aucun) |
| `-Werror` | | les avertissements deviennent des erreurs |

Laissez `--bounds-check` activé pendant l'écriture d'un jeu : un indice décalé de un arrête alors le programme avec un message, au lieu d'écraser discrètement une autre variable. Ne le désactivez, avec `--cc-opt` et consorts, que lorsqu'une mesure montre que le temps compte ([chapitre 6](06-game-loop-and-timing.fr.md#mesurer)).

## Compiler pour les tests : mkcart.py

Le paquet V32BASIC fournit un petit empaqueteur pour ses tests, `tests/mkcart.py`. Il lit un `.vbin` ainsi que les fichiers PNG et WAV dans l'ordre du programme, les convertit lui-même (PNG 8 bits, et WAV 16 bits à 44100 Hz), et écrit une cartouche suffisante pour v32sim. C'est ainsi que les exemples de cette série ont été vérifiés sur une machine sans les DevTools :

```sh
$ V32BASIC pong.bas -o obj/pong.vbin --no-build-scripts
$ python3 .../V32BASIC/tests/mkcart.py obj/pong.vbin bin/pong.v32 \
      assets/pong.png assets/hit.wav assets/wall.wav assets/point.wav assets/over.wav
$ python3 .../V32BASIC/tests/mkcart.py --blank-card card.memc       # une carte mémoire vide pour v32sim -M
```

Utilisez `packrom` et les convertisseurs officiels pour les cartouches que vous distribuez.

---

← [3. Hello, world](03-hello-world.fr.md) · [Index](README.fr.md) · [5. Le BASIC sur Vircon32](05-basic-on-vircon32.fr.md) →
