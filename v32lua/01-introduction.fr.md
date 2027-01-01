[English](01-introduction.md) | [Español](01-introduction.es.md) | **Français**

# 1. Introduction : Vircon32, v32lua et les pièces en mouvement

Ce chapitre explique pour quelle machine vous programmez, ce qu'est v32lua et pourquoi
c'est un *compilateur*, et quels programmes interviennent entre votre fichier `.lua`
et une cartouche qui tourne dans un émulateur. Rien à taper pour l'instant ; c'est au chapitre
[3](03-hello-world.fr.md) que vous construirez quelque chose. Si vous connaissez déjà
Vircon32 et voulez vous lancer, passez directement à l'[Installation](02-installing.fr.md).

## Sommaire

- [Ce qu'est Vircon32](#ce-quest-vircon32)
- [Ce qu'est v32lua](#ce-quest-v32lua)
- [Pourquoi un compilateur, et ce que cela implique pour votre code](#pourquoi-un-compilateur-et-ce-que-cela-implique-pour-votre-code)
- [Les pièces en mouvement](#les-pièces-en-mouvement)
- [Les trois couches d'API](#les-trois-couches-dapi)
- [Le modèle mental d'une cartouche](#le-modèle-mental-dune-cartouche)
- [Ce que v32lua ne fait pas](#ce-que-v32lua-ne-fait-pas)

## Ce qu'est Vircon32

Vircon32 est une *console imaginaire* (fantasy console) : une console de jeu qui n'a jamais été
fabriquée comme produit, définie par une spécification, avec des émulateurs qui
l'implémentent. Comme la machine est petite, simple et entièrement spécifiée, vous pouvez
la comprendre en entier, et c'est une grande partie de son attrait. La référence complète
du matériel se trouve dans la [référence de l'assembleur](../asmref.fr.md) de ce dépôt ; les
chiffres qui comptent pour programmer des jeux sont les suivants (voir son [aide-mémoire
du système](../asmref.fr.md#aide-mémoire-du-système)) :

| | |
|---|---|
| CPU | 32 bits, 15 millions de cycles par seconde ; à 60 trames par seconde, cela fait **250 000 cycles par trame** |
| Écran | **640 x 360** pixels, **60 trames par seconde** |
| Mémoire | RAM de 4M mots (16 Mo) ; une ROM de cartouche jusqu'à 128M mots (512 Mo) |
| GPU | dessine des *régions* rectangulaires de *textures* (chacune jusqu'à 1024 x 1024 pixels, jusqu'à 256 par cartouche, 4096 régions par texture) ; un budget de pixels par trame de neuf écrans complets |
| SPU | la puce sonore : **16 canaux**, 44 100 Hz, jusqu'à 1024 sons par cartouche |
| Entrées | **4 manettes**, numériques : croix directionnelle, A, B, X, Y, L, R et Start |
| Stockage | une **carte mémoire** de 256k mots (1 Mo) pour les sauvegardes |

Trois propriétés façonnent tout ce qui suit dans cette série.

**Elle est adressée par mots.** Il n'y a pas d'octets. Chaque adresse, chaque taille
et chaque case mémoire est un *mot* de 32 bits ; même un seul caractère d'une
chaîne occupe un mot entier dans la directive `string` de l'assembleur.
Chaque fois que cette série donne une adresse ou une taille sans unité, il s'agit
de mots.

**Il n'y a pas de système d'exploitation.** La console démarre un petit programme
appelé le *BIOS*, qui affiche un logo puis passe la main à votre
cartouche. À partir de ce moment, votre code possède la machine. Il parle au
GPU, au SPU et aux manettes en lisant et en écrivant des *ports d'E/S* numérotés,
et c'est à lui de tenir le temps : s'il lui faut plus de
250 000 cycles pour terminer une trame, cette trame est en retard.

**La trame est l'unité de temps.** Un jeu est une boucle. Chaque passage fait le
travail du jeu, dessine, puis exécute l'instruction `WAIT`, qui arrête
le CPU jusqu'au début de la trame suivante. La référence du matériel le décrit
précisément dans [Comment se déroule une trame](../asmref.fr.md#déroulement-dune-trame) ;
le chapitre [6](06-game-loop-and-timing.fr.md) de cette série le traite du point de vue du
programmeur.

Un programme Vircon32 est distribué sous forme de **cartouche**, un fichier `.v32`
qui contient le programme compilé, les textures (`.vtex`) et les
sons (`.vsnd`). Le format du fichier est décrit dans [ROM V32
empaquetée](../asmref.fr.md#rom-v32-empaquetée).

## Ce qu'est v32lua

**v32lua** est un compilateur qui lit un programme Lua et écrit du langage d'assemblage
Vircon32, plus le petit fichier XML dont l'outil d'empaquetage a besoin.
Vous utilisez ensuite les outils Vircon32 ordinaires pour assembler et empaqueter le résultat
en une cartouche.

Il a été écrit pour se placer à côté du compilateur C officiel, pas par-dessus.
Dans la chaîne d'outils officielle, vous choisissez un langage, C ou Lua, et à partir de
l'étape d'assemblage la compilation est la même dans les deux cas. Au moment de la
rédaction (v32lua `20270101-release`), c'est un travail en cours : le sous-ensemble du
langage est large, mais pas complet (le chapitre [5](05-lua-on-vircon32.fr.md)
liste ce qui manque).

En plus de l'API native de Vircon32, v32lua propose deux *couches de
compatibilité*, pour que les cartouches écrites pour les consoles imaginaires **PICO-8** et **TIC-80**
se compilent avec peu ou pas de modifications. Cette série porte
surtout sur l'API native ; les couches sont traitées dans la section [référence
de l'API](api/pico8-api.fr.md).

## Pourquoi un compilateur, et ce que cela implique pour votre code

La plupart des implémentations de Lua fournissent un *interpréteur* : un programme qui lit du code Lua
(ou du bytecode) et en exécute le sens au moment de l'exécution. Sur une machine
dotée d'un CPU à 15 MHz et de 250 000 cycles par trame, ce serait doublement coûteux :
l'interpréteur prend de la place, et chaque opération Lua demande des dizaines
d'instructions CPU pour être répartie.

v32lua fait le travail à l'avance. Il traduit chaque instruction Lua en
instructions Vircon32 qui font la même chose, si bien que la cartouche
contient **du code natif et aucun interpréteur**. Une instruction comme `x = x +
speed` devient un chargement, une addition flottante et une écriture.

### Une valeur, un mot : le NaN-boxing

Les variables Lua sont *typées dynamiquement* : `x` peut contenir un nombre maintenant et une
chaîne plus tard. Le coût habituel de cette souplesse est une étiquette de type stockée à côté de chaque
valeur. v32lua l'évite grâce à une astuce appelée *NaN-boxing*, que vous n'avez besoin
de comprendre qu'au niveau de « qu'est-ce que cela change pour moi ».

Un nombre Vircon32 est une valeur flottante IEEE 754 sur 32 bits (`float32`).
Ce format a de nombreuses configurations de bits qui sont « pas un nombre » (NaN), et aucun
résultat arithmétique ordinaire ne les utilise jamais. v32lua utilise ces configurations pour
*encoder tout ce qui n'est pas un nombre* : `nil`, `true` et `false`,
les chaînes, les tables et les fonctions. Les 22 bits de poids faible d'une telle configuration contiennent une
charge utile, en général une adresse. Chaque valeur Lua, quel que soit son type, fait
donc **exactement un mot de 32 bits** : elle tient dans un registre, un emplacement de
pile, une entrée de table ou une variable globale, et se déplace avec une seule
instruction.

Ce que cela signifie pour vous :

- **Les nombres sont des `float32`.** Il n'y a pas de type entier séparé. Les entiers
  sont exacts jusqu'à 2^24 (16 777 216) ; au-delà, vous perdez les chiffres de poids faible. Les compteurs
  de boucle, les coordonnées et les scores ne posent aucun problème. (L'option `--int` compile
  un programme entier avec des entiers de 32 bits à la place : [chapitre
  16](16-advanced-features.fr.md#mode-entier---int).)

- **L'arithmétique est rapide.** Un nombre est stocké tel quel, donc l'addition est
  l'addition flottante du CPU lui-même, sans déballage.

- **Les vérifications de type sont bon marché** : un masque et une comparaison, et c'est ainsi que `type()`,
  `#` et l'indexation des tables décident quoi faire.

- **Il y a une limite à l'endroit où vivent les choses.** Les charges utiles font 22 bits, donc
  les chaînes et les fonctions de la cartouche doivent se trouver dans les premiers 4M mots
  de la ROM (16 Mo de code et de données de chaînes ; les textures et les sons ne
  comptent pas). Le programme s'arrête avec un message clair au démarrage si vous
  dépassez cette limite.

- **La division par zéro donne une réponse finie**, car un infini ou un NaN
  serait pris pour une valeur emballée.

La disposition complète des bits se trouve dans le document
[NaN_boxing](https://github.com/wedge1020/v32lua/blob/main/doc/NaN_boxing.md) de v32lua.
Le chapitre [16](16-advanced-features.fr.md) en donne une vue d'ensemble.

### Les intrinsèques matériels

L'autre conséquence de la compilation est que v32lua peut reconnaître
certains noms et les compiler en instructions uniques au lieu d'appels de
fonction. Écrire `ioports.gpu.x = 100` n'est pas une consultation de table
suivie d'un appel : cela devient une seule instruction `OUT` vers le port de position
de dessin du GPU. Ces noms s'appellent des **intrinsèques**. `ioports.gpu.*`,
`ioports.spu.*`, `ioports.inp.*`, `system.*`, `btn()`, `spr()` et
`rectfill()` sont tous des intrinsèques. Le compilateur signale un nom de port mal orthographié
(`ioports.gpu.colour`) dès la compilation.

## Les pièces en mouvement

Compiler n'est qu'une étape d'une courte chaîne. Voici tout ce qui intervient
de la source à l'écran :

```mermaid
flowchart TD
    LUA["game.lua<br/>(indications --# à l'intérieur)"]
    PNG["images PNG"]
    WAV["sons WAV"]
    V32LUA["v32lua"]
    ASM["game.asm"]
    XML["game.xml<br/>gameOpt.xml"]
    MAKE["Make.sh / Make.bat"]
    ASSEMBLE["assemble"]
    VBIN["game.vbin"]
    P2V["png2vircon"]
    W2V["wav2vircon"]
    VTEX["fichiers .vtex"]
    VSND["fichiers .vsnd"]
    PACK["packrom"]
    V32["game.v32<br/>(la cartouche)"]
    EMU["émulateur Vircon32"]
    SIM["v32sim<br/>(débogueur / sans affichage)"]
    OPT["v32opt<br/>(optionnel)"]
    OASM["gameOpt.asm"]

    LUA --> V32LUA
    PNG -. "nommées par --#texture" .-> V32LUA
    WAV -. "nommés par --#sound" .-> V32LUA
    V32LUA --> ASM
    V32LUA --> XML
    V32LUA --> MAKE
    ASM --> ASSEMBLE --> VBIN
    ASM -.-> OPT --> OASM -.-> ASSEMBLE
    PNG --> P2V --> VTEX
    WAV --> W2V --> VSND
    VBIN --> PACK
    VTEX --> PACK
    VSND --> PACK
    XML --> PACK
    PACK --> V32
    V32 --> EMU
    V32 --> SIM
```

Étape par étape :

1. **Vous écrivez `game.lua`**, avec quelques commentaires spéciaux commençant par
   `--#` (appelés *indications*) qui décrivent la cartouche : son titre, ses
   textures et ses sons. Les indications sont le moyen par lequel le compilateur apprend ce que
   contient la cartouche. (Le [chapitre 4](04-build-pipeline.fr.md) les liste
   toutes.)
2. **`v32lua` le compile.** Il écrit `game.asm` (le programme, sous forme de texte
   en assembleur Vircon32), `game.xml` (la définition de la cartouche que
   lit `packrom`), un jumeau `gameOpt.xml` pour une compilation optimisée, et
   deux scripts de compilation, `Make.sh` et `Make.bat`, qui refont toute la
   chaîne ci-dessous en une seule commande.
3. **`assemble`** (des DevTools officiels ; `v32as` le remplace directement)
   transforme le texte en assembleur en `game.vbin`, le programme
   binaire.
4. **`png2vircon`** et **`wav2vircon`** convertissent vos images et vos
   sons dans les formats propres à la console, `.vtex` et `.vsnd`.
5. **`packrom`** lit le XML, qui nomme le `.vbin`, les fichiers `.vtex`
   et les fichiers `.vsnd`, et les empaquette en un seul `game.v32`.
6. **L'émulateur** (ou `v32sim`) exécute le fichier `.v32`.
7. **En option, `v32opt`** lit `game.asm`, écrit un `gameOpt.asm`
   plus rapide, et les mêmes étapes d'assemblage et d'empaquetage produisent alors
   `gameOpt.v32`. C'est pourquoi le compilateur écrit toujours le XML jumeau.

Les outils officiels sont décrits dans la section
[Chaîne d'outils](../asmref.fr.md#chaîne-doutils) de la référence du matériel.
Le chapitre [2](02-installing.fr.md) montre comment obtenir chacun d'eux.

> [!NOTE]
> Vous lancez rarement ces étapes à la main. `Make.sh` fait tout, et
> le chapitre [4](04-build-pipeline.fr.md) explique comment reprendre le script en main
> ou le remplacer par un Makefile.

## Les trois couches d'API

« L'API » est l'ensemble des fonctions et des noms que votre programme peut appeler. v32lua
en a trois, et une cartouche en utilise exactement une. Vous choisissez avec une
indication (`--#api "pico8"` ou `"tic80"`) ; sans indication, vous obtenez l'API
native.

| Couche | Ce que c'est | Choisissez-la quand |
|---|---|---|
| **Native** (par défaut) | Les ports propres à la console et les enveloppes de v32lua : `ioports.gpu.*`, `spr(region, x, y)`, `rectfill()`, `btn()`, `music.*`, `sfx.*`, `tilemap.*`, `memcard.*`, `system.*` | Vous écrivez un nouveau jeu pour Vircon32. C'est la couche qui utilise tout l'écran de 640 x 360, les 16 canaux sonores et le vrai matériel. **C'est elle que cette série enseigne.** |
| **PICO-8** | Les fonctions de PICO-8 (`_init`, `_update`, `_draw`, `spr`, `map`, `cls`, `add`, `foreach`, ...), un écran de 128 x 128 agrandi et centré, et le son et la musique de PICO-8, synthétisés à la compilation. Une cartouche `.p8` se compile directement | Vous avez une cartouche PICO-8 à faire venir, ou vous connaissez PICO-8 et voulez en retrouver la sensation |
| **TIC-80** | Les fonctions de TIC-80 (`TIC()`, `spr`, `map`, `btn`, `sfx`, `music`, ...), un écran de 240 x 136 agrandi | Vous avez une cartouche Lua TIC-80 à faire venir |

Choisir une couche de compatibilité *remplace* les noms natifs : avec
`--#api "pico8"`, `spr`, `btn` et `print` sont les fonctions de PICO-8 avec
l'ordre des arguments de PICO-8, et `ioports.*` n'est pas disponible. Vous ne pouvez pas mélanger
les deux dans une même cartouche.

La référence de chaque couche, notes de portage comprises,
se trouve dans [api/native-api.md](api/native-api.fr.md),
[api/pico8-api.md](api/pico8-api.fr.md) et
[api/tic80-api.md](api/tic80-api.fr.md).

## Le modèle mental d'une cartouche

Gardez cette image en tête, et la plupart du reste de la série sera facile
à situer.

```mermaid
flowchart LR
    subgraph ROM ["Cartouche (lecture seule)"]
        CODE["votre code compilé"]
        STR["littéraux de chaîne"]
        TEX["textures .vtex"]
        SND["sons .vsnd"]
        MAP["cartes de tuiles (optionnelles)"]
    end
    subgraph CONSOLE ["Console"]
        CPU["CPU + RAM (16 Mo)"]
        GPU["GPU"]
        SPU["SPU"]
        PAD["manettes x4"]
        CARD["carte mémoire (1 Mo)"]
    end
    CODE --> CPU
    STR --> CPU
    CPU -- "ports OUT / IN" --> GPU
    CPU -- "ports OUT / IN" --> SPU
    PAD -- "ports IN" --> CPU
    CPU <--> CARD
    TEX --> GPU
    SND --> SPU
```

- La **cartouche est en lecture seule**. Votre code, vos littéraux de chaîne, vos
  textures et vos sons sont fixés à la compilation. Il n'y a pas de système
  de fichiers ni de `require` ; `--#include` colle d'autres fichiers Lua dans votre
  programme pendant la compilation.

- **Les textures et les sons sont numérotés** dans l'ordre de leurs indications : la
  première `--#texture` est la texture 0, la seconde la texture 1, et ainsi de suite.
  Le nom donné dans l'indication devient une constante qui contient ce numéro.

- **Dessiner, c'est sélectionner et commander.** Pour dessiner, vous sélectionnez une texture
  et une *région* de celle-ci (un rectangle), vous fixez une position, et vous émettez
  une commande de dessin. Le `spr()` de v32lua fait les trois dernières étapes en
  un seul appel. Vous définissez les régions vous-même, une fois, au démarrage (chapitre
  [7](07-graphics.fr.md)).

- **Le temps, ce sont des trames.** Vous faites votre travail, vous dessinez, et vous attendez la
  trame suivante avec `WAIT`. Dans v32lua, c'est soit un `system.wait()` explicite dans votre
  propre boucle (`main()`), soit implicite si vous définissez `game_loop()` ([chapitre
  6](06-game-loop-and-timing.fr.md)).

- **La RAM est à vous, avec un tas simple.** Les globales, la pile et le tas
  se partagent 4M mots. Par défaut, le tas est un *allocateur linéaire* (bump allocator) qui ne libère
  jamais rien, si bien que l'habitude à prendre est « créer les tables une fois, les réutiliser »
  ([chapitre 13](13-memory-and-arenas.fr.md)).

- **Sauvegarder, c'est la carte mémoire**, un stockage séparé de 1 Mo que vous lisez et écrivez
  avec `memcard.*` ([chapitre 14](14-tilemaps-and-saves.fr.md)).

## Ce que v32lua ne fait pas

Pour fixer les attentes dès le départ (la liste du chapitre [5](05-lua-on-vircon32.fr.md)
est la liste complète) :

- **Pas de bibliothèque standard Lua au-delà de l'essentiel.** `math`, `string` et
  `table` sont disponibles en partie ; `os`, `io`, `coroutine`, `pcall`,
  `error`, `assert` et `select` ne le sont pas.

- **Pas de ramasse-miettes par défaut.** Deux modes optionnels libèrent la mémoire :
  les arènes (`--gc arena`), pour les allocations limitées à une trame, et un ramasse-miettes
  mark-and-sweep (`--gc marksweep`). Les deux sont traités au [chapitre
  13](13-memory-and-arenas.fr.md).

- **Le clavier et la souris demandent du matériel supplémentaire.** La console n'a que
  des manettes. v32lua peut lire un clavier ou une souris à travers un adaptateur *v32io*
  ou un émulateur modifié, ce que traite le chapitre [8](08-input.fr.md).

- **Toutes les fonctionnalités de Lua ne sont pas prises en charge.** C'est un compilateur pour un large
  sous-ensemble, et les lacunes documentées sont listées dans la
  [feuille de route](https://github.com/wedge1020/v32lua/blob/main/README.md#roadmap--not-yet-implemented).

---

[Index](README.fr.md) · [2. Installation](02-installing.fr.md) →
