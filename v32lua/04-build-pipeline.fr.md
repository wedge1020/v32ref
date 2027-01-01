[English](04-build-pipeline.md) | [Español](04-build-pipeline.es.md) | **Français**

# 4. La chaîne de compilation : indications, XML, scripts de compilation, Makefiles

Le [chapitre 3](03-hello-world.fr.md) a montré la chaîne en marche. Ce chapitre
l'ouvre. Il couvre chaque indication `--#` et son effet, le XML de cartouche
qu'écrit v32lua et les règles des chemins qu'il contient, les scripts de
compilation (`Make.sh`, `Make.bat` et `Makefile`) et le moment où ils sont
réécrits, les autres formats de médias, les organisations de projet, l'écriture de votre propre
Makefile, et la façon dont se combinent les options de la ligne de commande, les indications
et les valeurs par défaut.

Tout ce qui suit décrit v32lua `20270101-release`. Des détails comme
les valeurs par défaut peuvent changer ; `v32lua --help` et le fichier
[USAGE.md](https://github.com/wedge1020/v32lua/blob/main/doc/USAGE.md) du projet
font foi pour la version que vous avez.

## Sommaire

- [Qui lit quoi](#qui-lit-quoi)
- [La ligne de commande](#la-ligne-de-commande)
- [Les indications](#les-indications)
- [Le XML de cartouche](#le-xml-de-cartouche)
- [Organisations de projet](#organisations-de-projet)
- [Scripts de compilation générés](#scripts-de-compilation-générés)
- [Autres formats de médias : MEDIAtoVIRCON](#autres-formats-de-médias--mediatovircon)
- [Le Makefile généré](#le-makefile-généré)
- [Écrire votre propre Makefile](#écrire-votre-propre-makefile)
- [Priorité : options, indications et valeurs par défaut](#priorité--options-indications-et-valeurs-par-défaut)
- [Diagnostics : -v, -w, -g et compagnie](#diagnostics---v--w--g-et-compagnie)
- [Erreurs courantes](#erreurs-courantes)

## Qui lit quoi

Trois sources de réglages alimentent le compilateur, et quatre sortes de fichiers
en sortent. Puis un second groupe d'outils lit ces fichiers, et la seule
règle à retenir est que **`packrom` lit chaque chemin du XML
relativement au fichier XML lui-même**.

```mermaid
flowchart TD
    subgraph IN ["Ce que lit v32lua"]
        SRC["game.lua<br/>et fichiers --#include"]
        HINTS["indications --#<br/>(dans le source)"]
        OPTS["options de la ligne de commande"]
        CFG["valeurs par défaut intégrées<br/>(inc/config.h)"]
    end
    SRC --- HINTS
    HINTS --> V32LUA["v32lua"]
    OPTS --> V32LUA
    CFG --> V32LUA
    V32LUA --> ASM["game.asm"]
    V32LUA --> XML["game.xml<br/>gameOpt.xml"]
    V32LUA --> SCR["Make.sh<br/>Make.bat"]
    ASM --> AS["assemble"] --> VBIN["game.vbin"]
    PNG["fichiers PNG nommés par les indications"] --> P2V["png2vircon"] --> VTEX["fichiers .vtex"]
    WAV["fichiers WAV nommés par les indications"] --> W2V["wav2vircon"] --> VSND["fichiers .vsnd"]
    XML --> PACK["packrom"]
    VBIN -. "chemin dans le XML" .-> PACK
    VTEX -. "chemin dans le XML" .-> PACK
    VSND -. "chemin dans le XML" .-> PACK
    PACK --> ROM["game.v32"]
    SCR -. "lance, dans l'ordre" .-> V32LUA
    SCR -. "lance" .-> AS
    SCR -. "lance" .-> P2V
    SCR -. "lance" .-> W2V
    SCR -. "lance" .-> PACK
```

Le compilateur lui-même ne lit jamais vos fichiers PNG ou WAV. Il ne note que
leurs *noms*. La conversion a lieu dans le script de compilation, ou dans votre
Makefile, et la seule responsabilité du compilateur est de s'assurer que le XML
nomme exactement les fichiers que produisent ces étapes, dans le bon ordre.

## La ligne de commande

```text
v32lua [options] file
```

`file` est l'entrée. Trois sortes sont acceptées :

| Entrée | Signification |
|---|---|
| `.lua` | un programme Lua (API native sauf indication contraire) |
| `.p8` | une cartouche PICO-8 ; compilée directement, API détectée |
| `.tic` | une cartouche TIC-80 (cartouches Lua uniquement) ; API détectée |

Lancer `v32lua` sans argument affiche le texte d'utilisation et se termine avec
le code de retour 1. Les valeurs d'option s'écrivent `--opt value` ou `--opt=value`.

### Les options de base

| Option | Effet |
|---|---|
| `-o FILE` | Le fichier de sortie en assembleur. Par défaut : le nom de l'entrée dont l'extension est remplacée par `.asm`, à côté de l'entrée. Un dossier manquant est créé : `-o obj/game.asm` crée `obj/` (et les dossiers au-dessus) s'il n'existe pas |
| `-v`, `--verbose` | Affiche les cinq étapes du compilateur, les titres de cartouche et chaque fichier qu'il enregistre |
| `-w` | Supprime tous les avertissements |
| `-g` | Écrit aussi `FILE.debug` (par exemple `game.asm.debug`) : une correspondance des lignes d'assembleur vers les lignes Lua, plus des marqueurs `;@src` dans l'assembleur. Sert avec `v32as` et `v32sim` (chapitre [16](16-advanced-features.fr.md)) |
| `-d`, `--debug` | Sortie de débogage interne au compilateur (pour le développement du compilateur) |
| `-b` | Construit un **BIOS** au lieu d'une cartouche (chapitre [16](16-advanced-features.fr.md)) ; le XML reçoit `type="bios"` |
| `--version`, `--help`, `-h` | Informations |

### Options de cartouche et de compilation

Chacune remplace l'indication `--#` correspondante quand les deux sont présentes.
`v32lua --help` les liste toutes.

| Option | Équivaut à l'indication | Effet |
|---|---|---|
| `--api pico8\|tic80\|vircon32` | `--#api` | La couche d'API. Par défaut : détectée d'après le type de fichier, d'après l'indication, ou d'après les points d'entrée (`TIC()` signifie TIC-80 ; `_draw()`/`_update()` signifient PICO-8 ; sinon native) |
| `--title TEXT` | `--#title` | Titre de la cartouche |
| `--titleopt TEXT` (ou `--title-opt`) | `--#titleopt` | Titre de la cartouche optimisée |
| `--no-diff-opt-title` | `--#no-diff-opt-title` | Donne à la cartouche optimisée le même titre |
| `--xml-preserve-paths` | aucune | Garde les chemins des ressources tels qu'écrits et place le XML dans le dossier du projet ([plus bas](#le-xml-de-cartouche)) |
| `--build-scripts[=sh,bat,make]` | aucune | Les scripts de compilation à écrire ; par défaut `sh,bat`, et `make` ajoute [un `Makefile`](#le-makefile-généré) |
| `--build-script-dir DIR` | aucune | Écrit les scripts de compilation dans `DIR` |
| `-MD`, `-MF FILE` | aucune | Écrit un fichier de dépendances pour make, par défaut la sortie avec `.d` |
| `--no-build-scripts` | aucune | N'écrit aucun script de compilation |
| `--gc none\|arena\|marksweep`, `--gc-check` | `--#gc`, `--#gc-check` | Gestion du tas (chapitre [13](13-memory-and-arenas.fr.md)) |
| `--int`, `--float` | `--#int`, `--#float` | Nombres entiers au lieu de float32 ; `--float` (le défaut) l'emporte sur une indication `--#int` (chapitre [16](16-advanced-features.fr.md#mode-entier---int)) |
| `--assembler NAME`, `--v32as` | `--#assembler "NAME"` | L'assembleur que lancent les scripts de compilation ; par défaut `assemble` ([plus bas](#choisir-lassembleur)) |
| `--keyboard N`, `--mouse N` | `--#keyboard`, `--#mouse` | Port de manette (0 à 3) d'un clavier ou d'une souris v32io (chapitre [8](08-input.fr.md)) |
| `--allow-float-as-clearcolor` | identique | Ancien comportement pour les couleurs d'effacement numériques |
| `--skip-fn NAMES`, `--hook-fn FN=HOOK` | `--#skip-fn`, `--#hook-fn` | Remplace le corps de fonctions, ou y ajoute un point d'accroche (chapitre [16](16-advanced-features.fr.md)) |
| `--rate HZ`, `--bezel FILE`, `--no-bezel`, `--fast-circles`, `--tic80-commit`, `--bdr-step N` | `--#rate`, `--#bezel`, `--#fast-circles`, `--#bdr-step` (`--tic80-commit` n'a pas d'indication) | Options des couches PICO-8 et TIC-80 ([PICO-8](api/pico8-api.fr.md), [TIC-80](api/tic80-api.fr.md)) |

### Commutateurs de génération de code

Pour déboguer le compilateur ou l'optimiseur, pas pour l'usage courant :

| Option | Effet |
|---|---|
| `--no-direct-calls` | Appelle les fonctions nommées via le `__builtin_exec` général au lieu de les appeler directement |
| `--no-inline` | Ne développe jamais sur place l'appel d'une minuscule fonction `return <expr>` |
| `--no-hints` | Omet les lignes de commentaire `;@` qui indiquent à `v32opt` des faits sur le code |
| `--no-runtime-trim` | Garde toute la bibliothèque d'exécution dans le `.asm`, pas seulement les routines que le programme peut atteindre |
| `--runtime-trim-stats` | Affiche la part de l'environnement d'exécution conservée, par exemple `v32lua: runtime kept 288 of 841 routines/labels, 2120 of 6972 lines` |
| `--gc-stress` | Avec `--gc marksweep` : effectue une collecte avant chaque allocation (très lent) |

## Les indications

Une **indication** est un commentaire Lua qui commence par `--#` et dit au
compilateur quelque chose sur la cartouche. Pour Lua, c'est un commentaire, sans
aucun effet à l'exécution.

### Comment les indications sont lues

- Une indication tient sur une ligne : `--#name arguments`. Les chaînes doivent être entre
  **guillemets doubles**.
- Placez les indications en haut du fichier. (Elles sont reconnues partout où une
  instruction peut apparaître, même dans une fonction, et comptent quand même ; mais une
  indication enfouie dans le code passe facilement inaperçue.)
- **L'ordre compte pour les ressources.** Les textures sont numérotées 0, 1, 2, ... dans
  l'ordre où apparaissent leurs indications *après* l'insertion des fichiers `--#include` ;
  de même pour les sons, séparément des textures. Les numéros correspondent aux lignes
  `<texture>` et `<sound>` du XML.
- Les noms de ressources (`ship` dans `--#texture ship "..."`) deviennent des noms utilisables
  dans le code, qui contiennent le numéro de la ressource.
- **Une indication que le compilateur ne sait pas lire est signalée**, pas ignorée. Pour les
  quatre indications qui nomment un fichier (`--#texture`, `--#sound`, `--#tilemap`,
  `--#include`), c'est une **erreur** et la compilation s'arrête :

  ```text
  [Semantic Error] on line 1: --#texture: cannot read the hint '--#texture bg x.png'; expected --#texture NAME "path" (a name, then the path in double quotes; single quotes and bare paths are not accepted)
  ```

  Un `--#title` sans texte entre guillemets, une indication sans aucune valeur et un
  nom d'indication que le compilateur ne connaît pas sont des **avertissements** : l'indication est
  ignorée et la compilation continue.

  ```text
  [Semantic Warning] on line 1: --#title: expected the text in double quotes, e.g. --#title "My Game"; hint ignored (got '--#title Foo')
  [Semantic Warning] on line 2: --#rate: missing value; hint ignored
  [Semantic Warning] on line 3: unknown hint '--#foo' ignored (known hints: api, p8, title, titleopt, version, texture, sound, tilemap, include, rate, bezel, keyboard, mouse, gc, gc-check, int, float, fast-circles, skip-fn, hook-fn, bdr-step, allow-float-as-clearcolor, no-diff-opt-title, assembler); to write a plain comment, put a space after the dashes: -- #...
  ```

  (Les avertissements sont abrégés ici : chacun affiche aussi la ligne du source.)
  Un commentaire qui commence simplement par `--#` déclenche donc un avertissement ;
  écrivez `-- #` (une espace après les tirets) pour un commentaire ordinaire. Une ligne
  de bannière `--###` n'est pas signalée.
- Une indication sur la ligne de commande (`--title`, `--api`, ...) l'emporte sur la même
  indication dans le source ([priorité](#priorité--options-indications-et-valeurs-par-défaut)).

### Référence des indications

**Identité de la cartouche**

| Indication | Ce qu'elle fait | Pourquoi l'utiliser |
|---|---|---|
| `--#title "Text"` | Le titre de la cartouche, jusqu'à 63 caractères, le maximum qu'accepte `packrom` ; un titre plus long est coupé, avec un avertissement. | Il s'affiche dans les menus et sur la carte mémoire. Sans lui, le titre est le nom du fichier source sans son extension |
| `--#version "1.0"` | La chaîne de version de la cartouche dans le XML. Par défaut `1.0`. | Marquer les versions publiées |
| `--#titleopt "Text"` | Le titre du jumeau optimisé. Par défaut : le titre suivi de ` [optimized]`. | Distinguer les deux compilations |
| `--#no-diff-opt-title` | Le jumeau garde exactement le même titre. Un `--#titleopt` explicite l'emporte quand même. | Quand vous ne voulez pas le suffixe |

**Ressources**

| Indication | Ce qu'elle fait | Remarques |
|---|---|---|
| `--#texture NAME "path/image.png"` | Ajoute la texture numéro N (0, 1, 2, ...). `NAME` contient N. | Une cartouche peut contenir jusqu'à 256 textures. Le XML nomme le `.vtex` converti. Le chemin est entre **guillemets doubles** ; un chemin nu ou entre guillemets simples est une erreur. Les images autres que PNG sont converties par [MEDIAtoVIRCON](#autres-formats-de-médias--mediatovircon) |
| `--#sound NAME "path/sound.wav"` | Ajoute le son numéro N. `NAME` contient N. | Le XML nomme le `.vsnd` converti. Pour `wav2vircon`, les fichiers WAV doivent être en 44100 Hz, 16 bits, stéréo. Les autres formats sonores passent par [MEDIAtoVIRCON](#autres-formats-de-médias--mediatovircon) |
| `--#tilemap NAME "path/map.csv"`, ou `"path/map.tmx" ["Layer"]`, ou `"path/map.vmap" WIDTH [HEIGHT]` | Lit une carte de tuiles CSV, un calque d'une carte Tiled ou un `.vmap`, à la compilation et l'intègre à la ROM. `NAME` sert avec `tilemap.*` et dans les constantes `NAME_WIDTH` et `NAME_HEIGHT`. | Ce n'est pas un type de fichier Vircon32 : les données sont dans le programme. Le chemin est relatif au dossier du fichier source. Chapitre [14](14-tilemaps-and-saves.fr.md) |
| `--#include "file.lua"` | Insère le fichier dans votre programme à cet endroit, avant l'analyse. | Le seul moyen de répartir un programme sur plusieurs fichiers. Chapitre [15](15-libraries-and-structure.fr.md) |

`--#include` accepte les guillemets simples ou doubles, peut être indenté, et un
`-- comment` en fin de ligne est toléré. Le fichier est cherché aux
[endroits listés au chapitre 2](02-installing.fr.md#où-v32lua-trouve-sa-bibliothèque-dinclusion).
Chaque fichier est inclus au plus une fois, les cycles sont détectés, et les messages
d'erreur indiquent le bon fichier et la bonne ligne.

**Choix de l'API et options des couches**

| Indication | Ce qu'elle fait |
|---|---|
| `--#api "pico8"`, `"tic80"` ou `"vircon32"` | Choisit la couche d'API, avec les mêmes valeurs que `--api` (`native` et `v32` fonctionnent aussi pour l'API native, qui est le défaut). Placez-la en premier dans le fichier, avant toute syntaxe propre à une couche. Un nom inconnu est une erreur qui liste les choix possibles |
| `--#p8 "cart.p8"` | PICO-8 : prend la planche de sprites, les drapeaux et la carte dans un fichier `.p8` ; implique `--#api "pico8"` |
| `--#rate 11025\|22050\|44100` | Fréquence d'échantillonnage des sons synthétisés depuis une cartouche PICO-8 ou TIC-80 (par défaut 22050). `--#p8rate` est l'ancien nom |
| `--#bezel off\|on\|"art.png"` | Panneaux latéraux PICO-8 |
| `--#fast-circles` | PICO-8 et TIC-80 : grands cercles pleins dessinés plus vite, avec des bords légèrement différents |
| `--#bdr-step N` | TIC-80 : appelle `BDR(row)` toutes les N lignes |

**Options d'exécution et de périphériques**

| Indication | Ce qu'elle fait |
|---|---|
| `--#gc none\|arena\|marksweep` | Gestion du tas ; `arena` ajoute `arena.mark()` et `arena.release()`, `marksweep` ajoute un ramasse-miettes et `collectgarbage()` (chapitre [13](13-memory-and-arenas.fr.md)) |
| `--#gc-check` | Avec `arena` : détecte les stockages qui survivraient à une arène (pour les compilations de développement) |
| `--#int`, `--#float` | Compile le programme avec des nombres entiers 32 bits, ou avec les float32 par défaut (chapitre [16](16-advanced-features.fr.md#mode-entier---int)). API native uniquement |
| `--#assembler "NAME"` | L'assembleur que lancent les scripts de compilation ([plus bas](#choisir-lassembleur)) |
| `--#keyboard 0..3`, `--#mouse 0..3` | Port de manette du clavier ou de la souris v32io (par défaut 2 et 3) |
| `--#allow-float-as-clearcolor` | Un nombre passé à `ioports.gpu.clear` garde ses bits de flottant comme couleur (ancien comportement) |
| `--#skip-fn names`, `--#hook-fn fn=hook` | Compile des fonctions avec un corps vide, ou appelle d'abord un point d'accroche (chapitre [16](16-advanced-features.fr.md)) |

> [!NOTE]
> Les noms de ressources doivent être des identifiants Lua valides, et ne pas entrer en conflit avec
> vos propres variables. Les numéros sont attribués par position, donc réordonner
> les lignes `--#texture` change quelle texture est laquelle. Les noms restent
> corrects car ce sont des constantes, mais tout XML écrit à la main, ou toute
> liste de textures dans un Makefile, doit suivre.

## Le XML de cartouche

À chaque compilation, v32lua écrit le XML dont `packrom` a besoin : `game.xml`, et
son jumeau `gameOpt.xml`.

### Structure

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Space Invaders Vircon32" version="1.2" />
<binary path="game.vbin" />
<textures>
    <texture path="background.vtex" /> <!-- bg_space -->
    <texture path="ship.vtex" /> <!-- spr_player -->
</textures>
<sounds>
    <sound path="laser.vsnd" /> <!-- sfx_laser -->
    <sound path="stage1.vsnd" /> <!-- bgm_stage1 -->
</sounds>
</rom-definition>
```

(à partir d'un source contenant `--#texture bg_space "assets/textures/background.png"`
et ainsi de suite, compilé avec `-o obj/game.asm`).

| Élément | Signification |
|---|---|
| `<rom type=...>` | `cartridge` normalement ; `bios` avec `-b`. Le titre est échappé pour le XML (`&`, `<`, `>`, `"`) |
| `<binary path=...>` | Le programme assemblé. Il n'existe pas tant que `assemble` ne l'a pas créé |
| `<textures>` / `<texture>` | Une ligne par `--#texture`, dans l'ordre. Le commentaire final nomme l'indication |
| `<sounds>` / `<sound>` | Une ligne par `--#sound`, dans l'ordre |

L'en-tête de la ROM contient un titre de 63 caractères au plus (la section
[Packed V32 ROM](../asmref.fr.md#rom-v32-empaquetée) de la référence matérielle liste les
champs), alors gardez des titres courts.

### Où les fichiers sont attendus : noms nus

`packrom` lit chaque chemin du XML **relativement au fichier XML**. v32lua
écrit donc le XML **à côté du fichier `-o`** et n'y met que des *noms
de fichiers* :

- le programme est `game.vbin`, nommé d'après le fichier `-o` ;
- `assets/textures/ship.png` devient `ship.vtex` (le dossier disparaît
  et l'extension change) ;
- `assets/music/stage1.wav` devient `stage1.vsnd`.

Les fichiers convertis doivent donc se retrouver **dans le même dossier que le XML**.
Dans l'organisation du [chapitre 3](03-hello-world.fr.md), c'est le dossier
du projet ; avec `-o obj/game.asm`, c'est `obj/`, et on demande à `png2vircon`
d'écrire là (`-o obj/ship.vtex`). L'avantage est que rien n'est à
modifier : le projet se compile depuis n'importe quel dossier.

> [!IMPORTANT]
> C'est de loin la cause la plus fréquente des erreurs « file not found » de
> `packrom` : le `.vtex` ou le `.vsnd` n'est pas là où le XML l'attend.
> Convertissez chaque ressource vers *le dossier qui contient le XML*, sous le nom que
> montre le XML.

**Même nom de fichier dans deux dossiers.** Si deux ressources se réduisent au même
nom, la première le garde et la suivante garde juste assez de ses
dossiers pour être unique. `textures/ship.png` et `textures/extra/ship.png`
donnent `ship.vtex` et `extra/ship.vtex` ; le second est attendu dans
`extra/` à côté du XML (le script de compilation le crée). Quand les dossiers
ne suffisent pas à les distinguer (`textures/ship.png` et `textures/ship.jpg`),
le second reçoit `_2`, avec un avertissement :

```text
---- warning: texture 'a' and 'c' would both be 'ship.vtex' in the XML: 'c' is written as 'ship_2.vtex' ----
```

**Une indication qui nomme un fichier converti.** Si l'indication indique déjà
`.vtex` (ou `.vsnd`), le XML nomme ce fichier. Le script de compilation
généré utilise alors un PNG (ou un WAV) du même nom à côté, s'il y en
a un, et sinon copie le `.vtex` à sa place.

### `--xml-preserve-paths` : garder les chemins

Avec `--xml-preserve-paths`, le XML garde les chemins des ressources **tels qu'écrits**
dans les indications (avec l'extension convertie), et se place dans le
*dossier du projet* :

- le dossier du **fichier source** ; ou
- le **parent** du dossier du source, quand le source est dans un
  dossier nommé `src` et la sortie dans un dossier frère comme `obj/`.

`<binary>` devient le chemin du `.vbin` relatif au XML, et les chemins des
indications sont recalculés par rapport au dossier du XML. Pour le projet
`src/game.lua`, `src/assets/ship.png`, compilé avec
`v32lua --xml-preserve-paths -o obj/game.asm src/game.lua` :

```xml
<binary path="obj/game.vbin" />
<textures>
    <texture path="src/assets/ship.vtex" /> <!-- ship -->
</textures>
<sounds>
    <sound path="src/sounds/beep.vsnd" /> <!-- beep -->
</sounds>
```

et le XML est `game.xml` à la racine du projet, à côté de `src/` et `obj/`.
Les fichiers `.vtex` et `.vsnd` vont maintenant **à côté de leurs sources**
(`src/assets/ship.vtex`) et rien n'est rassemblé dans `obj/`. Quand le
source n'est *pas* dans `src/`, le XML va dans le dossier du source et
les chemins sont relatifs à celui-ci (un `-o ../obj/game.asm` donne donc
`<binary path="../obj/game.vbin" />`).

Utilisez-le quand vos ressources vivent à côté du source et que vous voulez y mettre le XML
aussi ; laissez-le de côté pour l'organisation plus simple « tout ce qui est compilé atterrit dans `obj/` ».
Les deux modes ne peuvent pas être mélangés dans une même compilation.

### Le jumeau optimisé

À côté de `game.xml`, v32lua écrit toujours `gameOpt.xml` : identique sauf
pour `<binary path="gameOpt.vbin" />` et le titre. Il sert à la
compilation qui passe par `v32opt` :

```sh
v32opt -L lua -O3 -o obj/gameOpt.asm obj/game.asm
assemble obj/gameOpt.asm -o obj/gameOpt.vbin
packrom obj/gameOpt.xml -o bin/gameOpt.v32
```

Comme le jumeau pointe vers les mêmes fichiers de textures et de sons, rien n'est
converti deux fois, et il n'y a pas d'étape `sed` pour réécrire le XML.

**Règles de titre**, pour distinguer les deux cartouches dans un menu :

| Réglage | Titre normal | Titre optimisé |
|---|---|---|
| rien de fixé | nom du fichier, par ex. `game` | `game [optimized]` |
| `--#title "Space"` | `Space` | `Space [optimized]` |
| `--#title "Space"` plus `--#titleopt "Space (fast)"` | `Space` | `Space (fast)` |
| `--#title "Space"` plus `--#no-diff-opt-title` | `Space` | `Space` |
| à la fois un `titleopt` et `no-diff-opt-title` | | le `titleopt` l'emporte |
| le titre se termine déjà par ` [optimized]` | | pas ajouté deux fois |

Sur la ligne de commande, `--title`, `--titleopt` et `--no-diff-opt-title`
font la même chose et l'emportent sur les indications. Pour une cartouche PICO-8 ou TIC-80,
le titre par défaut est le titre propre de la cartouche (PICO-8 : la première
ligne de commentaire ; TIC-80 : la métadonnée `-- title:`), préfixé de `[PICO8]` ou
`[TIC80]`.

Le jumeau est écrit que vous utilisiez l'optimiseur ou non ; il ne coûte
rien.

## Organisations de projet

L'endroit où le compilateur écrit dépend de `-o` et de l'emplacement du
source. Trois organisations couvrent la plupart des projets.

### À plat : tout dans un seul dossier

```text
hello/
  hello.lua
  assets/ship.png
  (generated:) hello.asm hello.xml helloOpt.xml Make.sh Make.bat
               hello.vbin ship.vtex bin/hello.v32
```

C'est l'organisation du chapitre 3 : `v32lua hello.lua`. Le XML et les
fichiers convertis sont à côté du source. C'est simple, et un peu
encombré.

### Sources, objets et binaires séparés

```text
project/
  src/
    game.lua
    assets/ship.png
    sounds/beep.wav
  obj/                    (intermediate files)
    game.asm  game.xml  gameOpt.xml
    game.vbin  ship.vtex  beep.vsnd
  bin/                    (cartridges)
    game.v32  gameOpt.v32
  Make.sh  Make.bat       (in the project folder, not in src/)
```

Compilé par `v32lua -o obj/game.asm src/game.lua`. Le compilateur remarque que
le source est dans `src/` et la sortie dans un dossier frère, et considère
le **parent comme dossier du projet** : les scripts de compilation y vont. Le
XML va à côté du fichier `-o` (`obj/`), avec des noms nus, et les
ressources converties sont attendues dans `obj/` aussi. Les chemins d'indication comme
`assets/ship.png` sont cherchés relativement au répertoire courant ou, s'ils n'y
sont pas, relativement au fichier source. Les chemins de `--#tilemap`, que le
compilateur lit lui-même, sont relatifs au dossier du fichier source, comme
les chemins de textures et de sons (voir le
[chapitre 14](14-tilemaps-and-saves.fr.md)). C'est l'organisation de
[examples/hello-make](examples/hello-make/).

Le compilateur crée `obj/` (et `v32as` crée lui aussi le dossier de son
fichier `-o`), donc `v32lua -o obj/game.asm src/game.lua` fonctionne dans un
dossier neuf. Les autres outils, non : `png2vircon`, `wav2vircon`,
`assemble` et `packrom` échouent si leur dossier de sortie manque, c'est pourquoi
`Make.sh` lance `mkdir -p` pour chaque dossier dont il a besoin, et un Makefile fait
de même (la règle `obj bin:`). Avec cette organisation, nettoyer se résume à
`rm -rf bin obj` : les sources et les ressources ne sont pas touchées, et la compilation
suivante recrée les dossiers.

### Ressources à côté du source, XML à la racine du projet

```text
project/
  src/game.lua
  src/assets/ship.png         ship.vtex is made here, next to it
  obj/game.asm  obj/game.vbin
  game.xml  gameOpt.xml       (project root)
  Make.sh  Make.bat
  bin/game.v32
```

Compilé avec `--xml-preserve-paths`, comme ci-dessus. Le script généré
convertit alors chaque texture *à côté de son source* et appelle
`packrom game.xml -o bin/game.v32`.

Pour les programmes plus gros, les fichiers sources eux-mêmes sont en général rangés dans
`src/` et rassemblés avec `--#include` (chapitre
[15](15-libraries-and-structure.fr.md)) ; le fichier principal est celui que vous passez
à `v32lua`.

## Scripts de compilation générés

Sauf si vous passez `--no-build-scripts`, chaque compilation réussie écrit
`Make.sh` (Linux et macOS, exécutable, `#!/bin/bash`) et `Make.bat`
(Windows, fins de ligne CR LF). Ils contiennent toute la compilation de **ce**
programme, déduite des mêmes informations que le XML.
`--build-scripts=sh,bat,make` choisit lesquels écrire, et
`--build-script-dir DIR` où.

### Ce que fait chaque étape

Le script est construit comme un plan, puis écrit dans cet ordre :

| # | Étape | Ce qui est écrit |
|---|---|---|
| 1 | En-tête et `cd` | le script se place dans son propre dossier (`cd /d "%~dp0"` dans le fichier batch) : chaque chemin lui est donc relatif et il fonctionne de n'importe où |
| 2 | Vérifier les outils | `v32lua`, l'assembleur (`assemble`), `packrom` et, s'il y a des ressources, les convertisseurs ; s'il en manque un, la compilation s'arrête avec `ERROR: NAME is needed to build, but was not found in PATH` |
| 3 | L'optimiseur est-il là ? | `v32opt` trouvé et `NO_OPT` non défini ; sinon `note: v32opt not used -- skipping the optimized (Opt) build` |
| 4 | Créer les dossiers | `mkdir -p bin`, `obj`, et tout dossier dans lequel une ressource est convertie ; un ancien `bin/gameOpt.v32` est supprimé |
| 5 | Compiler le code Lua | `"$V32LUA" --no-build-scripts [your options] -o obj/game.asm src/game.lua`, puis, pour le jumeau, `"$V32OPT" -L lua $V32OPT_FLAGS -o obj/gameOpt.asm obj/game.asm` (par défaut `v32opt -L lua -O3 ...`) |
| 6 | Assembler le code ASM | `"$ASSEMBLER" obj/game.asm -o obj/game.vbin`, et de même pour le jumeau |
| 7 | Convertir les textures et les sons | `"$TEXCONV" src/assets/ship.png -o obj/ship.vtex` pour chaque `--#texture`, `"$SNDCONV" src/sounds/beep.wav -o obj/beep.vsnd` pour chaque `--#sound` |
| 8 | Empaqueter la ROM | `"$PACKROM" obj/game.xml -o bin/game.v32`, et le jumeau à partir de `obj/gameOpt.xml` |
| 9 | Bilan | `BUILD SUCCESSFUL`, ou `BUILD FAILED` et code de retour 1 |

Les commandes de la compilation normale sont suivies de `|| abort_build` dans le
script shell (`|| goto :failed` dans le fichier batch). Si une étape optimisée
échoue, c'est un avertissement, pas un échec : le script le signale (`warning:
v32opt failed -- skipping the optimized (Opt) build`, `warning: the
optimized code did not assemble -- skipping the optimized (Opt) build` ou
`warning: the optimized cartridge was not packed`), ne garde pas de jumeau et
termine la cartouche normale.

Les scripts lisent ces variables d'environnement, les mêmes que lisent les scripts de
v32as, v32cc et v32c++ :

| Variable | Effet |
|---|---|
| `V32LUA`, `PACKROM` | le compilateur et l'empaqueteur à lancer |
| `ASSEMBLER` | l'assembleur à lancer (par défaut `assemble`, ou celui [choisi](#choisir-lassembleur) à la compilation) |
| `PNG2VIRCON`, `WAV2VIRCON`, `MEDIACONV` | les convertisseurs (par défaut `png2vircon`, `wav2vircon`, `MEDIAtoVIRCON`) |
| `FORCE_MEDIACONV` | n'importe quelle valeur : [MEDIAtoVIRCON](#autres-formats-de-médias--mediatovircon) convertit aussi les PNG et WAV |
| `NO_OPT` | n'importe quelle valeur saute la compilation optimisée |
| `V32OPT` | l'optimiseur à lancer, pour un optimiseur qui n'est pas dans le `PATH` (par défaut `v32opt`) |
| `V32OPT_FLAGS` | ses options (par défaut `-O3`) ; `-L lua` est toujours ajouté |

```sh
$ NO_OPT=1 ./Make.sh             # seulement bin/game.v32
$ V32OPT_FLAGS=-Os ./Make.sh     # le jumeau en -Os
```

(Dans le fichier batch : `set V32OPT_FLAGS=-Os`, puis `Make.bat`.) Le choix d'un
niveau est le sujet de la [série v32opt](../v32opt/README.fr.md).

Un script pour l'organisation `src/` et `obj/` ci-dessus contient, en son milieu
(les étapes optimisées sont omises ici) :

```sh
"$V32LUA" --no-build-scripts -o obj/game.asm src/game.lua || abort_build

"$ASSEMBLER" obj/game.asm -o obj/game.vbin || abort_build

"$TEXCONV" src/assets/ship.png -o obj/ship.vtex || abort_build
"$SNDCONV" src/sounds/beep.wav -o obj/beep.vsnd || abort_build

"$PACKROM" obj/game.xml -o bin/game.v32 || abort_build
```

Avec `--xml-preserve-paths`, le même script convertit plutôt dans les
dossiers des sources et empaquette le XML depuis la racine du projet :

```sh
"$V32LUA" --no-build-scripts --xml-preserve-paths -o obj/game.asm src/game.lua || abort_build
"$ASSEMBLER" obj/game.asm -o obj/game.vbin || abort_build
"$TEXCONV" src/assets/ship.png -o src/assets/ship.vtex || abort_build
"$SNDCONV" src/sounds/beep.wav -o src/sounds/beep.vsnd || abort_build
"$PACKROM" game.xml -o bin/game.v32 || abort_build
```

**Les options sont reportées.** La ligne `v32lua` du script répète les
options que vous avez données : `--api`, `--title`, `--titleopt`, `--no-diff-opt-title`,
`--rate`, `--bezel`, `--no-bezel`, `--fast-circles`, `--gc`, `--gc-check`,
`--gc-stress`, `--int`, `--float`, `--no-runtime-trim`,
`--allow-float-as-clearcolor`, `--keyboard`, `--mouse`,
`--xml-preserve-paths`, `--skip-fn`, `--hook-fn`, `--tic80-commit`,
`--bdr-step`, `--no-direct-calls`, `--no-inline` et `-w`. `--assembler`
devient la valeur par défaut de la variable `ASSEMBLER`. Avec `-g`, la
ligne de compilation reçoit `-g` et la ligne d'assemblage reçoit `-g program` (pour que
l'assembleur écrive la table d'adresses que lit le débogueur). Avec `-b`, `v32lua`
et `assemble` reçoivent tous deux `-b`, de même que MEDIAtoVIRCON (sous la forme `--bios`) pour les sons qu'il convertit. (`-v`, `-d` et `--no-hints` ne sont pas
répétés.) Le script n'est jamais plus complet que la commande que vous avez lancée
au moment où il a été écrit.

**Limites.** Les cartes Tiled (`tiled2vircon`) ne sont pas prises en charge par les
scripts générés ; utilisez `--#tilemap`, ou ajoutez la ligne de conversion à votre propre copie.

### Choisir l'assembleur

Les scripts lancent l'`assemble` officiel sauf indication contraire. (Ce
choix est nouveau dans v32lua `20261214-dev`.) `v32as`, le remplaçant direct,
peut être choisi à trois endroits :

```sh
v32lua --v32as -o obj/game.asm src/game.lua    # raccourci de --assembler v32as
ASSEMBLER=v32as ./Make.sh                      # pour une seule compilation
```

```lua
--#assembler "v32as"
```

L'option l'emporte sur l'indication, et `ASSEMBLER` dans l'environnement l'emporte sur
les deux. Les scripts utilisent la ligne de commande qu'accepte `assemble` (`-o`, `-b`, `-g
program`), donc tout programme que vous nommez doit l'accepter, comme le fait `v32as`. Avec
`-g` et `v32as`, le débogueur reçoit aussi les
[variables locales](16-advanced-features.fr.md#-g-et-le-débogage-au-niveau-source).

### Règles de régénération

Les scripts sont réécrits par les *compilations*, pas par les *exécutions du script*.
Les règles exactes (d'après `src/buildscript.c`) :

1. **Une compilation (sans `--no-build-scripts`) écrit les scripts qui lui ont été
   demandés** (`Make.sh` et `Make.bat`, sauf si `--build-scripts` en décide
   autrement) dans le dossier du projet : à côté du source, ou dans le parent
   quand le source est dans `src/` et la sortie dans un dossier frère.
2. **Avant d'écraser, le compilateur lit le début de tout script
   existant** (environ 600 octets). S'il contient le texte `Generated by
   v32lua` (que tout script généré porte près de son début), le fichier est
   considéré comme appartenant à v32lua et il est remplacé.
3. **Si ce texte est absent, le fichier n'est pas touché**, et le compilateur
   affiche un avertissement :

   ```text
   [Semantic Warning]: /home/me/hello/Make.sh exists and was not generated by v32lua; leaving it alone (--no-build-scripts silences this)
   ```

   Votre version n'est jamais modifiée.
4. **La commande `v32lua` d'un script généré passe
   `--no-build-scripts`**, si bien que lancer `./Make.sh` ne réécrit jamais le
   script. Les modifications que vous apportez à un script généré survivent donc aussi
   longtemps que vous compilez *via* le script. Elles sont perdues la prochaine fois que vous
   lancez `v32lua` à la main sur le source.
5. `Make.sh`, `Make.bat` et `Makefile` sont évalués séparément.
6. Il y a un seul nom de script par dossier. Un second programme compilé dans le
   même dossier remplace le script du premier.

Le commentaire d'en-tête qu'écrit le générateur dit « Edit freely: v32lua leaves
a Make.sh it did not write alone ». Lisez-le en gardant la règle 2 en tête : c'est
la **marque** qui dit à v32lua que le fichier lui appartient.

### Reprendre la main sur le script de compilation

Pour garder vos modifications pour de bon, dites à v32lua que le fichier est à vous en retirant
la marque :

1. Lancez `v32lua game.lua` une fois pour obtenir un script adapté à votre projet.
2. Ouvrez `Make.sh` et changez la ligne `# Generated by v32lua
   20270101-release for game.lua.` en n'importe quoi d'autre (par exemple `# Based on
   output of v32lua 20270101-release, edited by hand.`).
3. Modifiez le reste. Désormais, une compilation le laisse tranquille (et avertit une fois
   par compilation sauf si vous passez `--no-build-scripts`).

Faites de même pour `Make.bat` si vous compilez sous Windows. Les modifications typiques consistent à
ajouter une étape de copie pour des fichiers supplémentaires, à ajouter `-g`, ou à lancer l'émulateur à la fin. (Pour
un autre assembleur, il existe [un réglage](#choisir-lassembleur).)

> [!TIP]
> Mettez `--no-build-scripts` dans la ligne de compilation de vos propres scripts (le
> script généré le fait déjà), et dans tout Makefile. Cela évite qu'une
> compilation de routine n'écrive un `Make.sh` dans votre arborescence.

## Autres formats de médias : MEDIAtoVIRCON

Les convertisseurs d'origine lisent le PNG et le WAV.
[MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON) est un convertisseur
communautaire qui transforme d'autres images (JPEG, GIF, BMP, TGA, WebP, ...) en
`.vtex` et d'autres sons (MP3, Ogg, FLAC, ...) en `.vsnd`, à l'aide de FFmpeg
([l'installer](02-installing.fr.md#étape-3--les-outils-optionnels)). Une indication peut nommer
un tel fichier, et les scripts et le Makefile générés font le reste :

- Les fichiers `.png` et `.wav` vont à `png2vircon` et `wav2vircon`, comme avant.
  MEDIAtoVIRCON prend le relais quand le convertisseur d'origine est introuvable, ou toujours
  avec `FORCE_MEDIACONV=1`.
- Tout autre format va à MEDIAtoVIRCON (`MEDIACONV` nomme le
  programme). Un projet qui n'utilise que du PNG et du WAV n'en a pas besoin.
- Une indication qui nomme `a.jpg` convertit le JPEG, même si un `a.png` se trouve
  à côté.
- Une indication peut nommer un fichier média qui **n'existe pas encore**. Si un `.wav` (ou
  un `.png`) du même nom est là, la compilation l'utilise jusqu'à ce que le fichier
  arrive : avec `--#sound theme "assets/theme.m4a"` et seulement
  `assets/theme.wav` sur le disque, `Make.sh` teste la présence du `.m4a` à chaque compilation,
  et le `Makefile` généré aussi. Rien n'a besoin d'être régénéré quand
  vous déposez le `.m4a` (depuis v32lua `20261214-dev`).
- Dans une compilation de BIOS (`-b`), les sons qu'il convertit reçoivent `--bios`, qui
  impose la limite de son du BIOS.

Avec un dossier `assets/` contenant `ship.png`, `ship.jpg`, un second
`ship.png` dans `assets/extra/`, `beep.wav` et `music.mp3`, ces indications

```lua
--#title "Media demo"
--#texture ship  "assets/ship.png"
--#texture photo "assets/ship.jpg"
--#texture extra "assets/extra/ship.png"
--#sound   beep  "assets/beep.wav"
--#sound   music "assets/music.mp3"
function main()
    system.wait()
end
```

font que `v32lua -o obj/media.asm media.lua` avertit

```text
---- warning: texture 'ship' and 'photo' would both be 'ship.vtex' in the XML: 'photo' is written as 'ship_2.vtex' ----
```

et écrit ces lignes de conversion dans `Make.sh` :

```sh
"$TEXCONV" assets/ship.png -o obj/ship.vtex || abort_build
"$MEDIACONV" assets/ship.jpg -o obj/ship_2.vtex || abort_build
"$TEXCONV" assets/extra/ship.png -o obj/extra/ship.vtex || abort_build
"$SNDCONV" assets/beep.wav -o obj/beep.vsnd || abort_build
"$MEDIACONV" assets/music.mp3 -o obj/music.vsnd || abort_build
```

Quand MEDIAtoVIRCON est nécessaire et absent, le script s'arrête avant de compiler
quoi que ce soit : `ERROR: MEDIAtoVIRCON is needed to convert media other than PNG
and WAV, but was not found in PATH`.

## Le Makefile généré

`--build-scripts=sh,bat,make` (ou simplement `--build-scripts=make`) écrit un
`Makefile` avec les mêmes étapes que `Make.sh`, sous forme de règles make, pour que make
ne recompile que ce qui a changé. (v32as, v32cc et v32c++ écrivent le même genre
de Makefile.) [examples/hello-make](examples/hello-make/) contient déjà un
`Makefile` écrit à la main ([plus bas](#écrire-votre-propre-makefile)), que
v32lua ne remplacera pas ; pour essayer, mettez-le donc de côté dans une copie du
dossier :

```sh
v32lua -o obj/game.asm src/game.lua --build-scripts=sh,bat,make
```

<details><summary>Makefile</summary>

```make
# Generated by v32lua 20270101-release for src/game.lua.
# Edit freely: v32lua leaves a Makefile it did not write alone, and
# --no-build-scripts stops it writing these.

V32LUA ?= v32lua
ASSEMBLER ?= assemble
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

all: bin/game.v32
ifeq ($(HAVE_OPT),1)
all: bin/gameOpt.v32
else
all: drop-stale-opt
.PHONY: drop-stale-opt
drop-stale-opt:
	@rm -f bin/gameOpt.v32
endif

clean:
	rm -f obj/game.asm obj/game.vbin obj/game.xml bin/game.v32 obj/game.d obj/gameOpt.asm obj/gameOpt.vbin obj/gameOpt.xml bin/gameOpt.v32 obj/game.d.made obj/ship.vtex obj/beep.vsnd

obj/game.xml obj/gameOpt.xml: obj/game.asm

obj/game.asm: src/game.lua
	$(call need,$(V32LUA))
	@mkdir -p obj bin
	$(V32LUA) --no-build-scripts -MD -MF obj/game.d -o obj/game.asm src/game.lua
	@touch obj/game.d.made

# the compile step writes the dependency file and then a stamp. If something else wrote its output last (the run
# that wrote this Makefile, Make.sh, a command typed by hand), make compiles again, to learn the includes
V32_HASH := \#
ifneq ($(shell test -f obj/game.d.made && ! test obj/game.asm -nt obj/game.d.made && echo current),current)
obj/game.asm: v32-compile-again
endif
.PHONY: v32-compile-again
v32-compile-again:

obj/game.vbin: obj/game.asm
	$(call need,$(ASSEMBLER))
	$(ASSEMBLER) obj/game.asm -o obj/game.vbin

obj/ship.vtex: src/assets/ship.png
	$(call need,$(TEXCONV))
	@mkdir -p obj
	$(TEXCONV) src/assets/ship.png -o obj/ship.vtex

obj/beep.vsnd: src/sounds/beep.wav
	$(call need,$(SNDCONV))
	@mkdir -p obj
	$(SNDCONV) src/sounds/beep.wav -o obj/beep.vsnd

bin/game.v32: obj/game.vbin obj/game.xml obj/ship.vtex obj/beep.vsnd
	$(call need,$(PACKROM))
	@mkdir -p bin
	$(PACKROM) obj/game.xml -o bin/game.v32

# the optimized cartridge: a step that fails is a warning, as in Make.sh, and make goes on
bin/gameOpt.v32: obj/game.asm obj/gameOpt.xml obj/ship.vtex obj/beep.vsnd
	@mkdir -p obj bin
	@rm -f bin/gameOpt.v32
	@run() { echo "$$*"; "$$@"; }; \
	if ! run $(V32OPT) -L lua $(V32OPT_FLAGS) -o obj/gameOpt.asm obj/game.asm; then echo "warning: v32opt failed -- skipping the optimized (Opt) build"; \
	elif ! run $(ASSEMBLER) obj/gameOpt.asm -o obj/gameOpt.vbin; then echo "warning: the optimized code did not assemble -- skipping the optimized (Opt) build"; \
	elif ! run $(PACKROM) obj/gameOpt.xml -o bin/gameOpt.v32; then echo "warning: the optimized cartridge was not packed"; rm -f bin/gameOpt.v32; \
	fi

# the files the source includes
-include obj/game.d
```

</details>

`bin/game.v32` a besoin du programme, du XML et des ressources converties, et
chacun a sa propre règle, donc toucher `ship.png` convertit la texture et
réempaquette sans recompiler. La règle de compilation liste le fichier source ; les
fichiers `--#include` et `--#tilemap` viennent de `-include obj/game.d`, le
fichier de dépendances écrit par `-MD -MF obj/game.d`. La cartouche optimisée est
une seule recette dont les étapes s'exécutent dans un seul shell : un échec y affiche l'avertissement
qu'afficherait `Make.sh`, et `make` réussit quand même avec la cartouche
normale. Sans le jumeau, `all` lance aussi `drop-stale-opt`, qui
supprime un ancien `bin/gameOpt.v32`. `make clean` supprime les fichiers que le
Makefile construit, et rien d'autre.

Après `make clean` :

```text
$ make
v32lua --no-build-scripts -MD -MF obj/game.d -o obj/game.asm src/game.lua
assemble obj/game.asm -o obj/game.vbin
png2vircon src/assets/ship.png -o obj/ship.vtex
wav2vircon src/sounds/beep.wav -o obj/beep.vsnd
packrom obj/game.xml -o bin/game.v32
v32opt -L lua -O3 -o obj/gameOpt.asm obj/game.asm
assemble obj/gameOpt.asm -o obj/gameOpt.vbin
packrom obj/gameOpt.xml -o bin/gameOpt.v32
```

`make NO_OPT=1` ne compile que la cartouche normale. `make V32OPT_FLAGS=-Os`
choisit un autre niveau ; make ne remarque pas que seules les options ont changé,
alors faites d'abord `make clean`.

## Écrire votre propre Makefile

Les scripts générés recompilent tout à chaque fois. Un Makefile ne compile
que ce qui a changé, ce qui compte quand vous convertissez beaucoup de grandes images, et
[v32lua peut en écrire un](#le-makefile-généré). Écrire le vôtre vous permet
d'ajouter vos propres étapes (copier des fichiers, lancer des tests, démarrer
l'émulateur). Les démos de v32lua ont des Makefiles dans ce style
(`demos/*/Makefile` dans le
[dépôt](https://github.com/wedge1020/v32lua/tree/main/demos)) ;
[examples/hello-make/Makefile](examples/hello-make/Makefile) en est un
complet pour l'organisation `src/`, `obj/`, `bin/`. Son cœur est :

```make
GAME     := game
TEXTURES := obj/ship.vtex
SOUNDS   := obj/beep.vsnd
SOURCES  := $(wildcard src/*.lua)

all: bin/$(GAME).v32

obj bin:
	mkdir -p $@

obj/$(GAME).asm: $(SOURCES) | obj
	v32lua --no-build-scripts -o $@ src/$(GAME).lua

obj/%.vbin: obj/%.asm
	assemble $< -o $@

obj/%.vtex: src/assets/%.png | obj
	png2vircon $< -o $@

obj/%.vsnd: src/sounds/%.wav | obj
	wav2vircon $< -o $@

bin/$(GAME).v32: obj/$(GAME).vbin $(TEXTURES) $(SOUNDS) | bin
	packrom obj/$(GAME).xml -o $@
```

(Les recettes d'un Makefile commencent par une tabulation.) Ce que disent les règles, et pourquoi :

- **La règle de compilation dépend de chaque fichier `.lua`.** `$(wildcard
  src/*.lua)` inclut les fichiers que vous insérez avec `--#include`. Si vos inclusions vivent dans
  d'autres dossiers, ajoutez-les, sinon tout changement là-bas passe inaperçu.
- **`--no-build-scripts` dans la compilation.** Le Makefile est la compilation ;
  sans ce commutateur, une compilation déposerait un `Make.sh` dans votre arborescence.
- **Le XML est un sous-produit de la compilation.** Une compilation écrit
  `obj/game.asm`, `obj/game.xml` et `obj/gameOpt.xml`. Plutôt que de
  déclarer les trois comme cibles (ce qui casse les compilations parallèles), la
  cartouche dépend du `.vbin`, qui dépend du `.asm` : toute
  modification du source recompile le `.asm`, et donc tout ce qui suit.
- **Les listes de textures et de sons sont à vous de les tenir à jour.** Le Makefile
  répète les noms qu'impliquent les indications `--#texture` et `--#sound`
  (`ship.vtex` d'après `assets/ship.png`). Ajoutez une indication, ajoutez un nom ici. Le
  `Make.sh` généré les déduit lui-même ; un Makefile doit être informé.
  En oublier un provoque une plainte de `packrom` au sujet d'un fichier manquant.
- **Les fichiers convertis atterrissent à côté du XML.** La règle `obj/%.vtex` écrit
  dans `obj/` parce que c'est là que `obj/game.xml` cherche
  `ship.vtex` ([noms nus](#où-les-fichiers-sont-attendus--noms-nus)).
  Avec `--xml-preserve-paths`, les cibles de conversion seraient
  `src/assets/ship.vtex`, et le XML se trouverait plutôt à la racine du projet.
- **Les prérequis d'ordre seul** (`| obj`) garantissent que le dossier existe
  sans faire dépendre chaque fichier de son horodatage.
- **La compilation optimisée est facultative.** La cible `opt` de l'exemple lance
  `v32opt -L lua -O3`, assemble le résultat et empaquette `gameOpt.xml` ; elle
  ne s'exécute que si `v32opt` est installé, et un échec dans celle-ci ne fait pas
  échouer la compilation principale. Elle lit les mêmes variables que `Make.sh` :
  `make NO_OPT=1` la laisse de côté, `make V32OPT_FLAGS=-Os` change le
  niveau.

> [!NOTE]
> Sous Windows, lancez le Makefile depuis le shell MSYS2 (ou utilisez `Make.bat`).
> Les recettes n'utilisent que des outils POSIX (`mkdir -p`, `rm -f`).

Pour utiliser `v32as` au lieu de `assemble`, remplacez l'outil :
`make ASSEMBLE=v32as` avec ce Makefile, `make ASSEMBLER=v32as` avec celui
que génère v32lua. (`v32as FILE.asm -o FILE.vbin` fait ce que fait `assemble`.)

## Priorité : options, indications et valeurs par défaut

Pour chaque réglage qui a une forme en ligne de commande et une forme d'indication, l'ordre
est :

1. **l'option de la ligne de commande** (`--title`, `--api`, ...), puis
2. **l'indication `--#` dans le source**, puis
3. **les métadonnées propres de la cartouche**, quand elles s'appliquent (le titre d'une
   cartouche `.p8` ou `.tic`), puis
4. **la valeur par défaut intégrée au compilateur**, qui se trouve dans
   `inc/config.h` et peut être changée à la compilation de v32lua.

Deux conséquences. Une cartouche PICO-8 se compile sans modification avec
`v32lua celeste.p8 --title "celeste" --rate 11025` : la ligne de commande
l'emporte sur ce que dit la cartouche. Et un Makefile ou un script de compilation peut figer un
réglage pour une compilation (`--gc arena`) sans toucher au source.

Pour le titre de la cartouche, l'ordre est `--title`, `--#title`, le titre propre de la
cartouche (TIC-80 ou PICO-8), puis le nom du fichier (préfixé de `[PICO8]` ou
`[TIC80]` pour ces API).

Valeurs par défaut que vous pourriez rencontrer dans `config.h` : fréquence d'échantillonnage de 22050 pour le son
synthétisé, clavier sur le port de manette 2, souris sur le port 3, scripts de compilation activés.
`V32LUA_DEFAULT_BUILD_SCRIPTS` y permet à une version personnalisée du compilateur
de désactiver les scripts par défaut.

## Diagnostics : -v, -w, -g et compagnie

**`-v`** raconte la compilation ; c'est le moyen le plus rapide de voir ce que le
compilateur a compris :

```text
$ v32lua -v hello_sprite.lua
stage 1: running lexer
stage 2: running preprocessor
stage 3: running parser
cart title: "Hello Sprite"
optimized cart title: "Hello Sprite [optimized]"
stage 4: running analyzer
stage 5: running emitter
saving output file
saving cart config file hello_sprite.xml
saving cart config file hello_spriteOpt.xml
saving build script Make.sh
saving build script Make.bat
compilation successful
```

L'étape 2 développe les `--#include` ; l'étape 3 construit l'arbre syntaxique, en lisant
les indications au fur et à mesure ; l'étape 4 résout les noms et enregistre les
fonctions ; l'étape 5 écrit l'assembleur. Les lignes de titre montrent le résultat des règles
de titre ; « saving build script » vous dit si un script a été écrit (un
script qui vous appartient est sauté, avec un avertissement).

**`-w`** masque les avertissements. Utilisez-le avec parcimonie : des avertissements comme
« `main(): no WAIT or ioports.gpu.sync() found in main() or in the
functions it calls` » ont généralement raison. La vérification suit les appels à
vos propres fonctions, donc un `system.wait()` dans une fonction auxiliaire que `main()` appelle
(directement ou via d'autres fonctions auxiliaires) compte. Quand `main()` ou l'une de
ces fonctions appelle aussi via une variable, un champ de table ou une
fermeture, que la vérification ne peut pas suivre, le même avertissement précise qu'il ne s'agit
que d'une remarque :

```text
[Semantic Warning]: main(): no WAIT or ioports.gpu.sync() found in main() or in the functions it calls directly; it also calls functions through variables, tables or closures, which this check does not follow, so this is only a note (make sure system.wait() runs every frame)
```

**`-g`** écrit `FILE.debug` (sous la forme `game.asm.debug`, un CSV de
`asmfile,asmline,luafile,lualine,function`) et des marqueurs `;@src FILE:LINE`
dans l'assembleur. Donnez-le à l'assembleur pour obtenir la table d'adresses :
`v32as -g --map game.asm.debug game.asm` (ou laissez le script généré le
faire : il ajoute `-g program` à `assemble`). `v32sim` affiche alors les lignes du source Lua
pendant que vous avancez pas à pas. Voir le chapitre [16](16-advanced-features.fr.md) et
le fichier
[DEBUGGING.md](https://github.com/wedge1020/v32lua/blob/main/doc/DEBUGGING.md) du projet.

**Les lignes `;@`** de l'assembleur sont des commentaires destinés aux outils : `v32opt`
y lit des faits comme « cette fonction ne prend jamais l'adresse d'un cadre » ou « la
limite de cette boucle ne change pas » ; les débogueurs y lisent les emplacements dans le source. Ce sont
de simples commentaires, donc la cartouche assemblée est identique avec ou sans
eux (`--no-hints` omet les faits destinés à l'optimiseur). Le format est décrit dans
[HINTS.md](https://github.com/wedge1020/v32lua/blob/main/doc/HINTS.md).

**Les erreurs** affichent un extrait surligné de la ligne fautive. Les erreurs
dans un fichier inclus nomment ce fichier et son propre numéro de ligne.

## Erreurs courantes

| Symptôme | Cause |
|---|---|
| `--#texture: cannot read the hint ...` | L'indication est mal formée : son chemin a besoin de **guillemets doubles**, et la forme est `--#texture NAME "path"` |
| `unknown hint '--#foo' ignored` (un avertissement) | Un nom d'indication mal orthographié, ou un commentaire qui commence par `--#` ; écrivez `-- #` pour un simple commentaire |
| `Could not create the output folder 'obj' (for 'obj/game.asm'): ...` | `-o` crée les dossiers manquants, donc ce message signifie qu'il n'a pas pu : un *fichier* portant le nom du dossier, pas de permission, ou un lecteur qui n'existe pas. La raison suit les deux-points |
| `Could not open output file 'obj/game.asm' for writing` | Le dossier existe mais le fichier ne peut pas être écrit (permissions, ou fichier en lecture seule) |
| `packrom` ne trouve pas `ship.vtex` | Le fichier converti n'est pas à côté du XML. Convertissez vers le dossier du XML, ou changez d'organisation/`--xml-preserve-paths` de façon cohérente |
| La mauvaise image apparaît | Les numéros de texture suivent l'ordre des indications ; une indication ajoutée en haut renumérote les autres. Utilisez les noms, jamais des numéros littéraux |
| Une modification de `Make.sh` a disparu | Vous avez compilé à la main, ce qui a réécrit le script généré. Retirez la marque `Generated by v32lua` pour le garder ([Reprendre la main](#reprendre-la-main-sur-le-script-de-compilation)) |
| `Make.sh exists and was not generated by v32lua; leaving it alone` | Un avertissement sans gravité pour un script qui vous appartient. Passez `--no-build-scripts` dans vos propres compilations |
| `ERROR: MEDIAtoVIRCON is needed to convert media other than PNG and WAV, ...` | Une indication nomme un autre format : [installez MEDIAtoVIRCON](02-installing.fr.md#étape-3--les-outils-optionnels) ou définissez `MEDIACONV` |
| Les sons échouent dans `wav2vircon` | Les WAV sources doivent être en 44100 Hz, 16 bits, stéréo |
| La texture a la mauvaise taille ou échoue | Les textures font au plus 1024 x 1024 pixels |

---

← [3. Bonjour, le monde](03-hello-world.fr.md) · [Index](README.fr.md) · [5. Lua sur Vircon32](05-lua-on-vircon32.fr.md) →
