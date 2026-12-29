[English](04-the-build-pipeline.md) | [Español](04-the-build-pipeline.es.md) | **Français**

# 4. La chaîne de compilation

Le [chapitre 3](03-hello-world.fr.md) a construit une cartouche à la main, puis avec un script. Ce chapitre parcourt la compilation comme il faut : ce que le programme lui-même indique à la compilation, la définition de la cartouche et ses règles de chemins, les scripts de compilation partie par partie, plusieurs fichiers source, un Makefile à vous, et les options de `v32csharp`.

Les exemples utilisent [examples/ch04-build/](examples/ch04-build/) : deux balles qui rebondissent sur l'écran. Il est petit, mais il a deux fichiers source, une texture, un son, une sauvegarde sur la carte mémoire et son propre Makefile.

## Sommaire

- [Ce que le programme indique à la compilation](#ce-que-le-programme-indique-à-la-compilation)
  - [Les lignes de cartouche](#les-lignes-de-cartouche)
  - [Les fichiers que nomme le programme](#les-fichiers-que-nomme-le-programme)
- [Plusieurs fichiers source](#plusieurs-fichiers-source)
- [La définition de la cartouche](#la-définition-de-la-cartouche)
- [Les scripts de compilation](#les-scripts-de-compilation)
  - [Make.sh, partie par partie](#makesh-partie-par-partie)
  - [Make.bat](#makebat)
  - [Le jumeau optimisé](#le-jumeau-optimisé)
  - [Les variables qui modifient les scripts](#les-variables-qui-modifient-les-scripts)
- [Votre propre script ou Makefile](#votre-propre-script-ou-makefile)
- [Les options de v32csharp](#les-options-de-v32csharp)

## Ce que le programme indique à la compilation

### Les lignes de cartouche

Une **ligne de cartouche** commence par `#`, comme une ligne du préprocesseur, mais elle s'adresse à la compilation. v32csharp les partage avec v32cc et les autres outils v32. Voici les premières lignes de [bounce.cs](examples/ch04-build/bounce.cs) :

```csharp
#title "Bounce"
#version "1.0"
#saveid "v32cs bounce"
#texture BallSheet "assets/ball.png"
#sound Blip "assets/blip.wav"
```

| Ligne | Effet |
|---|---|
| `#title "Bounce"` | le titre de la cartouche, dans la définition et dans l'en-tête de la cartouche (par défaut : le nom du fichier) |
| `#version "1.0"` | la version de la cartouche, `major.minor` (1.0 par défaut) |
| `#saveid "v32cs bounce"` | le nom qui marque une carte mémoire comme appartenant à ce jeu ; 20 caractères comptent ([chapitre 15](15-saves-and-errors.fr.md)) |
| `#texture Name "file.png"` | met une image dans la cartouche ; `Name` est son numéro, un `int` |
| `#sound Name "file.wav"` | met un son dans la cartouche ; `Name` est son numéro |
| `#tone Name "file.tone"` | une banque V32SYNTH de musiques et d'effets, utilisée sous la forme `Name.song` ([chapitre 11](11-sound.fr.md)) |
| `#tilemap Name "level.tmx"` | un calque d'une carte Tiled, ou un `.vmap` avec sa largeur et sa hauteur (`"level.vmap" 60 24`), lu sous la forme `Name[y, x]` ([chapitre 9](09-graphics.fr.md)) |

Placez-les en haut du fichier, avant les lignes `using`.

### Les fichiers que nomme le programme

`BallSheet` et `Blip` sont des constantes que crée v32csharp. Les textures sont numérotées à partir de 0 dans l'ordre de leurs lignes `#texture`, et les sons à partir de 0 dans l'ordre de leurs lignes `#sound`. Vous utilisez les noms, pas les numéros :

```csharp
Video.SelectTexture(BallSheet);
...
Audio.PlaySound(Blip);
```

Un chemin est relatif au dossier du fichier `.cs` qui le nomme, et `/` fonctionne sur tous les systèmes. Ainsi, **le programme est la seule liste de ses fichiers** : il n'y a pas de fichier de projet séparé à tenir à jour.

Une ligne `#tone` ajoute plus qu'elle-même. v32csharp lit la banque, écrit à côté d'elle les formes d'onde qu'elle utilise, sous la forme `v32synth_<wave>.wav`, et les ajoute aux sons après les vôtres. Une ligne `#tilemap` n'ajoute aucun fichier à la cartouche : la carte devient des données du programme.

## Plusieurs fichiers source

Un programme peut compter autant de fichiers `.cs` que vous voulez. Nommez-les tous sur la ligne de commande :

```sh
$ v32csharp bounce.cs Ball.cs -o obj/bounce.vbin --rom-xml=obj/bounce.xml
```

Ils sont traduits ensemble, comme un seul programme. Il n'y a aucun ordre à respecter entre les classes, ni de `#include` à écrire : `bounce.cs` utilise la classe `Ball`, qui est dans `Ball.cs`, comme il le ferait dans un projet .NET. Un seul des fichiers contient `static void Main()`. Si vous oubliez un fichier, v32csharp dit que ce qu'il contenait n'est pas là :

```text
bounce.cs:17: error: 'Ball' is not defined here
```

Le premier fichier de la ligne de commande a un second rôle : les scripts de compilation sont écrits à côté de lui. Les fichiers peuvent être dans des sous-dossiers : un chemin dans une ligne `#texture`, `#sound` ou `#tone` reste relatif au fichier qui contient la ligne, et les scripts le retrouvent à partir de là.

## La définition de la cartouche

`--rom-xml=FILE` demande la définition :

```sh
$ v32csharp bounce.cs Ball.cs -o obj/bounce.vbin --rom-xml=obj/bounce.xml
$ cat obj/bounce.xml
```

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Bounce" version="1.0" />
    <binary path="bounce.vbin" />
    <textures>
        <texture path="ball.vtex" />
    </textures>
    <sounds>
        <sound path="blip.vsnd" />
    </sounds>
</rom-definition>
```

Trois règles expliquent tout ce qu'elle contient :

1. **Les chemins sont relatifs au dossier de la définition.** `packrom` lit `bounce.vbin` dans `obj/`, parce que la définition est dans `obj/`.
2. **Les textures et les sons sont nommés par leurs fichiers convertis**, `.vtex` et `.vsnd`, avec le nom du PNG ou du WAV et sans le dossier. La compilation convertit `assets/ball.png` en `obj/ball.vtex`. Deux fichiers de même nom dans des dossiers différents entreraient en collision : gardez des noms uniques.
3. **L'ordre fait la numérotation.** Le premier `<texture>` est la texture 0, et c'est ce que vaut `BallSheet`. Ne réordonnez jamais la liste à la main.

Un programme avec une ligne `#tone` a ses formes d'onde dans la liste des sons, par exemple :

```xml
    <sounds>
        <sound path="v32synth_nestri.vsnd" />
        <sound path="v32synth_square.vsnd" />
        <sound path="v32synth_pulse25.vsnd" />
    </sounds>
```

## Les scripts de compilation

Avec `--rom-xml`, v32csharp écrit aussi `Make.sh` et `Make.bat` à côté du premier fichier `.cs`. Ils sont réécrits à chaque exécution de ce genre : ne les modifiez pas. Changez le programme, ou tenez votre propre script ([plus bas](#votre-propre-script-ou-makefile)). v32csharp ne remplace jamais un script qu'il n'a pas écrit ; il avertit et le laisse tel quel.

### Make.sh, partie par partie

Il commence par se placer dans son propre dossier, si bien qu'il fonctionne de n'importe où, et par vérifier que tous les outils dont il a besoin sont dans le `PATH`, de sorte qu'un outil manquant fait échouer le script dès le début, avec son nom :

```sh
cd -- "$(dirname -- "${BASH_SOURCE[0]:-$0}")" || exit 1
...
V32CSHARP="${V32CSHARP:-v32csharp}"
need_tool "$V32CSHARP"
need_tool v32as
PACKROM="${PACKROM:-packrom}"
need_tool "$PACKROM"
```

Les convertisseurs sont ensuite choisis : les officiels `png2vircon` et `wav2vircon`, ou `MEDIAtoVIRCON`, l'outil de la communauté, quand ils manquent. Puis les dossiers, puisque les outils officiels ne les créent pas :

```sh
mkdir -p bin
mkdir -p obj
```

Viennent les étapes. La traduction et la compilation sont un seul appel à `v32csharp`, qui écrit de l'assembleur ; `--no-build-scripts` l'empêche de réécrire le script en cours d'exécution :

```sh
echo Translate and compile the C# code
"$V32CSHARP" bounce.cs Ball.cs -o obj/bounce.asm --rom-xml=obj/bounce.xml --no-build-scripts || abort_build
...
echo Assemble the ASM code
v32as -c obj/bounce.asm -o obj/bounce.vbin || abort_build
...
echo Convert the textures and sounds
"$TEXCONV" assets/ball.png -o obj/ball.vtex || abort_build
"$SNDCONV" assets/blip.wav -o obj/blip.vsnd || abort_build

echo Pack the ROM
"$PACKROM" obj/bounce.xml -o bin/bounce.v32 || abort_build
```

(`v32as -c` assemble pour une cartouche.) Les options comme `--alloc=gc`, `--exceptions` ou `-g` que vous avez données à `v32csharp` sont écrites dans ces lignes, si bien que le script compile le programme de la même façon. Tout ce qui échoue affiche son propre message, puis `BUILD FAILED`, et le script s'arrête avec le code de sortie 1.

### Make.bat

`Make.bat` effectue les mêmes étapes pour l'Invite de commandes de Windows, avec les mêmes variables d'outils (`set PACKROM=...`). Lancez-le avec `Make.bat`, ou par un double clic.

### Le jumeau optimisé

Quand `v32opt` est dans le `PATH`, les scripts construisent une seconde cartouche à partir du même programme : `v32opt -O3` réécrit `obj/bounce.asm` en `obj/bounceOpt.asm`, qui est assemblé puis empaqueté à partir de `obj/bounceOpt.xml` en `bin/bounceOpt.v32`. Les deux doivent se jouer de la même façon ; le jumeau consomme moins de cycles. Sur 600 trames dans v32sim, les balles rebondissantes prennent en moyenne 2629 cycles par trame, et le jumeau 2149. Si quelque chose échoue du côté optimisé, le script avertit et conserve la cartouche normale. `NO_OPT=1 ./Make.sh` saute le jumeau.

### Les variables qui modifient les scripts

| Variable | Par défaut | Change |
|---|---|---|
| `V32CSHARP` | `v32csharp` | le traducteur à exécuter |
| `PACKROM` | `packrom` | l'empaqueteur |
| `PNG2VIRCON`, `WAV2VIRCON` | `png2vircon`, `wav2vircon` | les convertisseurs |
| `MEDIACONV` | `MEDIAtoVIRCON` | le convertisseur utilisé quand les officiels manquent |
| `FORCE_MEDIACONV` | non définie | `1` : toujours utiliser `MEDIAtoVIRCON` |
| `V32OPT`, `V32OPT_FLAGS` | `v32opt`, `-O3` | l'optimiseur et ses options |
| `NO_OPT` | non définie | `1` : pas de jumeau optimisé |

v32cc est trouvé par `v32csharp` lui-même, grâce à `$V32CC` ([chapitre 2](02-installing.fr.md#où-v32csharp-trouve-son-environnement-dexécution-et-ses-outils)).

## Votre propre script ou Makefile

Un projet peut demander plus que ce que font les scripts générés : d'autres dossiers, des ressources fabriquées par un script à vous, plusieurs programmes côte à côte. `--no-build-scripts` laisse les scripts tranquilles, et toute la compilation tient en quatre commandes :

```sh
v32csharp bounce.cs Ball.cs -o obj/bounce.vbin --rom-xml=obj/bounce.xml --no-build-scripts
png2vircon assets/ball.png -o obj/ball.vtex
wav2vircon assets/blip.wav -o obj/blip.vsnd
packrom obj/bounce.xml -o bin/bounce.v32
```

Sous forme de Makefile, la cartouche dépendant de tout ce qui y entre ([examples/ch04-build/Makefile](examples/ch04-build/Makefile) ; les lignes en retrait commencent par une tabulation) :

```text
# chapter 4: a Makefile of your own instead of the generated Make.sh and Make.bat
SOURCES = bounce.cs Ball.cs
V32CSHARPFLAGS = -O3

bin/bounce.v32: obj/bounce.vbin obj/ball.vtex obj/blip.vsnd
	@mkdir -p bin
	packrom obj/bounce.xml -o $@

obj/bounce.vbin: $(SOURCES)
	@mkdir -p obj
	v32csharp $(SOURCES) $(V32CSHARPFLAGS) -o $@ --rom-xml=obj/bounce.xml --no-build-scripts

obj/%.vtex: assets/%.png
	@mkdir -p obj
	png2vircon $< -o $@

obj/%.vsnd: assets/%.wav
	@mkdir -p obj
	wav2vircon $< -o $@

clean:
	rm -rf obj bin
```

```sh
$ make
v32csharp bounce.cs Ball.cs -O3 -o obj/bounce.vbin --rom-xml=obj/bounce.xml --no-build-scripts
png2vircon assets/ball.png -o obj/ball.vtex
wav2vircon assets/blip.wav -o obj/blip.vsnd
packrom obj/bounce.xml -o bin/bounce.v32
$ make
make: 'bin/bounce.v32' is up to date.
```

La cartouche :

![Deux balles jaunes sur un écran bleu foncé, avec Bounces: 0 en haut à gauche et START saves en bas à gauche](images/ch04-bounce.png)

Ce Makefile construit une seule cartouche, et l'optimise : `-O3` fait passer l'assembleur par `v32opt` avant de l'assembler. Retirez-le de `V32CSHARPFLAGS` quand vous n'avez pas `v32opt`, ou quand vous voulez l'assembleur tel que v32cc l'a écrit.

## Les options de v32csharp

Ce que demande l'extension du fichier de sortie :

| `-o` | Étapes exécutées | Remarques |
|---|---|---|
| `x.c` (ou pas de `-o` : le nom du premier fichier avec `.c`) | traduire | les marques `#line` sont activées, les messages de v32cc désignent donc le `.cs` |
| `x.asm` | traduire, compiler | le C est supprimé sauf avec `--keep-c` |
| `x.vbin` | traduire, compiler, assembler | l'assembleur est conservé à côté |

Les options, selon leur usage :

| Option | Par défaut | Signification |
|---|---|---|
| `--rom-xml=FILE` | | écrire la définition de la cartouche (et les scripts de compilation) |
| `--no-build-scripts` | | avec `--rom-xml` : ne pas écrire `Make.sh` ni `Make.bat` |
| `-g` | désactivée | des marques `#line` vers le `.cs`, et `-g` pour v32cc et v32as ([chapitre 16](16-debugging-and-performance.fr.md)) |
| `--no-line-markers` | | du C sans lignes `#line`, pour le lire |
| `--keep-c` | | conserver le C quand la sortie est `.asm` ou `.vbin` |
| `--cc=PATH`, `--as=PATH`, `--opt=PATH` | | le compilateur, l'assembleur et l'optimiseur à exécuter ([chapitre 2](02-installing.fr.md#où-v32csharp-trouve-son-environnement-dexécution-et-ses-outils)) |
| `--cc-opt=OPT` | | une option de plus pour v32cc (à répéter pour en ajouter) |
| `-O1`, `-O2`, `-O3`, `-Os` | `-O0` | avec une sortie `.asm` ou `.vbin` : optimiser avec v32opt (`-O` vaut `-O2`) |
| `--alloc=malloc\|arena\|gc` | `malloc` | la gestion de la mémoire ([chapitre 7](07-memory.fr.md)) |
| `--heap-words=N`, `--gc-threshold=N` | | les tailles pour l'arène et le ramasse-miettes |
| `--exceptions` | désactivée | `try`/`catch` fonctionne ([chapitre 15](15-saves-and-errors.fr.md)) |
| `--no-bounds-check` | vérifiés | ne pas vérifier les indices des tableaux |
| `--null-checks` | désactivée | vérifier l'absence de null à chaque accès à un membre |
| `--kbd-port=N` | 2 | le port de manette d'un clavier v32kbd pour `Console.ReadLine` (0 : aucun) |
| `-DNAME` | | définir un nom pour `#if` |
| `-Werror`, `-w`, `-Wno-alloc` | | les avertissements sont des erreurs ; aucun avertissement ; aucun avertissement sur la mémoire jamais libérée |
| `--print-runtime-dir`, `--version`, `--help` | | afficher et s'arrêter |

Les options `-O` ne sont pas écrites dans les scripts de compilation, qui fabriquent eux-mêmes leur jumeau optimisé ; utilisez-y `V32OPT_FLAGS`.

---

← [3. Hello, world](03-hello-world.fr.md) · [Index](README.fr.md) · [5. Le C# sur Vircon32](05-csharp-on-vircon32.fr.md) →
