[English](01-introduction.md) | [Español](01-introduction.es.md) | **Français**

# 1. Introduction

Ce chapitre explique pour quelle machine vous développez, ce qu'est `v32as` et en quoi il diffère de l'assembleur fourni avec Vircon32, pourquoi vous pourriez vouloir écrire un jeu en langage d'assemblage, et quels programmes interviennent entre votre fichier `.asm` et une cartouche qui tourne dans un émulateur. Il n'y a presque pas encore de code à taper ; c'est au chapitre [3](03-hello-world.fr.md) que vous construirez quelque chose. Si vous connaissez déjà Vircon32 et voulez démarrer, passez directement à [Installation](02-installing.fr.md).

Vous n'avez pas besoin de connaître le langage d'assemblage, Vircon32 ni le fonctionnement d'un CPU. Vous devez en revanche savoir programmer dans un langage quelconque : cette série explique la machine et l'assembleur, pas ce qu'est une boucle ou une fonction. Le chapitre [4](04-assembly-essentials.fr.md) enseigne l'assembleur dont vous vous servirez vraiment, et tout le reste se trouve dans la [référence de l'assembleur](../asmref.fr.md).

## Sommaire

- [Ce qu'est Vircon32](#ce-quest-vircon32)
- [Ce qu'est v32as](#ce-quest-v32as)
- [Pourquoi écrire en assembleur](#pourquoi-écrire-en-assembleur)
- [Les pièces du puzzle](#les-pièces-du-puzzle)
- [Le modèle mental d'une cartouche](#le-modèle-mental-dune-cartouche)
- [Ce que v32as ne fait pas](#ce-que-v32as-ne-fait-pas)

## Ce qu'est Vircon32

Vircon32 est une *console imaginaire* (fantasy console) : une console de jeu qui n'a jamais été fabriquée en tant que produit, définie à la place par une spécification, avec des émulateurs qui l'implémentent. Comme la machine est petite, simple et entièrement spécifiée, vous pouvez la comprendre en totalité, ce qui fait une grande partie de son attrait, et c'est la raison pour laquelle écrire un jeu entier en langage d'assemblage est une entreprise raisonnable. La référence matérielle complète se trouve dans la [référence de l'assembleur](../asmref.fr.md) de ce dépôt ; les chiffres qui comptent pour la programmation de jeux sont les suivants (voir son [Aide-mémoire du système](../asmref.fr.md#aide-mémoire-du-système)) :

| | |
|---|---|
| CPU | 32 bits, 15 millions de cycles par seconde ; à 60 trames par seconde, cela fait **250 000 cycles par trame** |
| Écran | **640 x 360** pixels, **60 trames par seconde** |
| Mémoire | RAM de 4M mots (16 Mo) ; une ROM de cartouche jusqu'à 128M mots (512 Mo) |
| GPU | dessine des *régions* rectangulaires de *textures* (chacune jusqu'à 1024 x 1024 pixels, jusqu'à 256 par cartouche, 4096 régions par texture) ; un budget de pixels par trame de neuf écrans complets |
| SPU | la puce sonore : **16 canaux**, 44 100 Hz, jusqu'à 1024 sons par cartouche |
| Entrées | **4 manettes**, numériques : croix directionnelle, A, B, X, Y, L, R et Start |
| Stockage | une **carte mémoire** de 256k mots (1 Mo) pour les sauvegardes |

Cinq propriétés façonnent tout ce qui se trouve dans cette série.

**Elle est adressée par mots.** Il n'y a pas d'octets. Chaque adresse, chaque taille et chaque cellule de mémoire est un *mot* de 32 bits. Une instruction fait un ou deux mots ; un caractère d'une chaîne occupe un mot entier. Chaque fois que cette série donne une adresse ou une taille sans unité, il s'agit de mots. Les seuls octets que vous rencontrerez sont dans les formats de fichiers (un fichier `.vbin` ou `.v32` est une liste de mots de 32 bits stockés chacun sur quatre octets).

**Un registre n'a pas de type.** Le CPU possède 16 registres généraux, de 32 bits chacun. Que ces 32 bits soient un entier, un flottant, une couleur ou une adresse, c'est l'*instruction* qui les utilise qui en décide : `iadd` les additionne comme des entiers, `fadd` comme des flottants. L'assembleur ne peut pas vérifier que vous avez utilisé la bonne ; le chapitre [4](04-assembly-essentials.fr.md#entiers-et-flottants) montre ce qui se passe si ce n'est pas le cas.

**Il n'y a pas de système d'exploitation.** La console démarre un petit programme appelé le *BIOS*, qui affiche un logo puis passe la main à votre cartouche. À partir de là, votre code est maître de la machine. Il communique avec le GPU, le SPU et les manettes en lisant et en écrivant des *ports d'E/S* numérotés avec les instructions `in` et `out`, et c'est à lui de gérer le temps.

**La trame est l'unité de temps.** Un jeu est une boucle. Chaque passage lit les entrées, met à jour le jeu, dessine, puis exécute l'instruction `wait`, qui arrête le CPU jusqu'au début de la trame suivante. Si le travail prend plus de 250 000 cycles, la trame est en retard et le jeu ralentit. La référence matérielle décrit cela précisément dans [Déroulement d'une trame](../asmref.fr.md#déroulement-dune-trame) ; le chapitre [7](07-game-loop-and-timing.fr.md) le traite du point de vue du programmeur.

**La mémoire est répartie en quatre endroits.** La RAM (en lecture et écriture, où résident vos variables et la pile), le BIOS (en lecture seule), votre cartouche (en lecture seule : le programme *et* ses données constantes) et la carte mémoire. Chacun a sa propre plage d'adresses, indiquée dans la [carte de la mémoire](../asmref.fr.md#carte-de-la-mémoire-de-vircon32). Le fait que la cartouche soit en lecture seule a une conséquence que vous rencontrerez au chapitre [4](04-assembly-essentials.fr.md#mémoire--ram-rom-et-variables) : une variable ne peut pas être une valeur étiquetée dans votre programme, elle doit résider en RAM.

Un programme Vircon32 est distribué sous forme de **cartouche**, un fichier `.v32` qui contient le programme assemblé, les textures (`.vtex`) et les sons (`.vsnd`). Le format de fichier est décrit dans [ROM V32 empaquetée](../asmref.fr.md#rom-v32-empaquetée), et le chapitre [3](03-hello-world.fr.md#le-fichier-de-cartouche) en ouvre une.

## Ce qu'est v32as

**v32as** est un assembleur : il lit du langage d'assemblage, un fichier texte où chaque ligne est une instruction machine (ou un morceau de données), et écrit le programme binaire, un fichier **VBIN**. La chaîne d'outils propre à Vircon32 comprend un assembleur appelé `assemble`. `v32as` en est un remplaçant direct, écrit séparément : **pour le même source, il écrit les mêmes octets**, et tout ce que l'assembleur officiel accepte, il l'accepte. C'est vérifié : la suite de tests de v32as compare sa sortie à celle de l'assembleur officiel, et `--standard` désactive toutes les extensions pour que vous puissiez demander « l'outil officiel accepterait-il ceci ? ».

Par-dessus, il ajoute des choses qui rendent l'écriture à la main d'un jeu entier bien plus supportable :

| Ajout | Ce qu'il vous apporte | Chapitre |
|---|---|---|
| un vrai **préprocesseur de macros** | `%macro` avec opérandes vérifiés, `%if`, `%eval`, boucles `%rep`, `%define` à paramètres, `%include <...>` avec un chemin de bibliothèques ; l'assembleur officiel n'a que `%define`, `%ifdef` et `%include` | [6](06-preprocessor-and-macros.fr.md) |
| des **directives de cartouche** | `%title`, `%version`, `%texture`, `%sound` dans le source écrivent le XML dont `packrom` a besoin, ainsi que `Make.sh` / `Make.bat` pour lancer toute la compilation | [5](05-build-pipeline.fr.md) |
| un langage plus agréable | nombres `0b1010` et `2Ah`, littéraux caractères (`'A'`), étiquettes `.local`, opérandes `label+N`, mnémoniques insensibles à la casse | [4](04-assembly-essentials.fr.md), [6](06-preprocessor-and-macros.fr.md) |
| des diagnostics qui désignent **votre** ligne | une erreur dans une macro ou un fichier inclus pointe vers la ligne que vous avez écrite, avec la chaîne des inclusions et des expansions | [15](15-debugging.fr.md) |
| des **listings** et un mode interactif | `-T` affiche l'encodage de chaque instruction, `-i` assemble ce que vous tapez | [3](03-hello-world.fr.md), [15](15-debugging.fr.md) |
| des **fichiers de débogage** pour le simulateur | `-g` écrit la correspondance adresse-source que lit `v32sim` | [15](15-debugging.fr.md) |
| des **objets et un éditeur de liens** | `-C` et `v32asld` pour l'assemblage séparé | [16](16-advanced-features.fr.md) |
| l'accès aux registres internes du CPU | `IP`, `IR`, `IV` via `mov`, pour du code auto-modifiant | [16](16-advanced-features.fr.md) |

Tout ce qui figure dans cette liste est une *extension* : c'est ce que vous utilisez quand vous écrivez un jeu. Un programme qui n'en utilise aucune s'assemble de la même façon avec `assemble`, et les programmes des chapitres 3 et 4 sont pour la plupart de ce genre.

L'ensemble de v32as est documenté dans son [README](https://github.com/wedge1020/v32as/blob/main/README.md) et dans le [guide d'utilisation](https://github.com/wedge1020/v32as/blob/main/docs/USAGE.md) orienté tâches. Cette série est le *tutoriel* : elle utilise v32as pour créer des jeux, et explique pourquoi chaque idiome est ce qu'il est.

> [!NOTE]
> Quelques petites choses diffèrent même sans activer d'extension. La plus importante : un nombre avec un zéro en tête (`0100`) est **octal** dans v32as et **décimal** dans l'assembleur officiel. v32as avertit pour chacun de ces littéraux ; n'écrivez pas de zéros en tête. La liste se trouve dans le README, sous [`--standard`](https://github.com/wedge1020/v32as/blob/main/README.md#--standard-the-official-assembler-exactly).

## Pourquoi écrire en assembleur

Il existe d'autres façons de programmer Vircon32. Il y a un compilateur C officiel, et la communauté a ajouté [v32cc](../v32cc/README.fr.md) (un compilateur C plus complet), [v32cxx](../v32cxx/README.fr.md) (C++) et **v32lua** (Lua, avec une [série de tutoriels](../v32lua/01-introduction.fr.md) comme celle-ci). Tous produisent au final de l'assembleur et utilisent les mêmes outils à partir de là. La question honnête est donc : pourquoi ne pas utiliser l'un d'eux ?

Raisons d'écrire en assembleur :

- **Vous voyez tout.** Il n'y a pas d'environnement d'exécution, pas de bibliothèque que vous n'avez pas écrite, pas d'allocation cachée. Chaque instruction est la vôtre, et son coût se trouve dans un tableau de la référence. Sur une machine avec un budget strict de 250 000 cycles par trame et un budget de pixels sur le GPU, savoir exactement ce que coûte une trame a de la valeur.
- **C'est compact.** Un jeu complet tient en quelques milliers de mots. Un programme compilé emporte son environnement d'exécution avec lui (le tutoriel v32lua remarque qu'un programme Lua de trois lignes produit environ 12 000 lignes d'assembleur).
- **Cela vous apprend la machine.** Quel que soit le langage que vous utiliserez ensuite, vous comprendrez ce qu'il fait, et vous saurez lire la sortie d'un compilateur, déboguer au niveau des instructions et écrire la seule routine d'un jeu qui doit être rapide.
- **C'est le socle commun.** Tous les langages de Vircon32 aboutissent ici, donc ce que vous apprenez s'applique à tous ; le chapitre [16](16-advanced-features.fr.md#mélanger-avec-la-sortie-dun-compilateur) montre de l'assembleur et du code compilé dans un même programme.

Raisons de ne pas le faire :

- **C'est long à écrire.** Il n'y a pas d'expressions (`x = a * b + c` fait trois instructions et une décision sur les registres), pas de types, pas de structures, pas de variables locales nommées. Le préprocesseur du chapitre [6](06-preprocessor-and-macros.fr.md) comble une partie de cet écart, mais pas tout.
- **Les erreurs sont silencieuses.** Utiliser une instruction flottante sur un entier produit un nombre, pas une erreur. Oublier de sauvegarder un registre modifie une variable ailleurs. La première moitié du chapitre [15](15-debugging.fr.md) porte sur la façon de les débusquer.
- **Un gros jeu, c'est beaucoup de lignes.** Les chapitres suivants construisent Pong, Snake et un scroller ; chacun fait quelques centaines de lignes. C'est gérable. Dix fois plus, sans discipline, ce n'est pas drôle.

Si vous voulez un jeu rapidement, la [série Lua](../v32lua/01-introduction.fr.md) est la voie la plus rapide. Si vous voulez savoir *comment ça marche*, ou si vous aimez ce genre de programmation pour lui-même, vous êtes au bon endroit. Cette série construit les trois mêmes jeux que la série Lua ([Pong](11-tutorial-pong.fr.md), [Snake](12-tutorial-snake.fr.md) et un [scroller](13-tutorial-scroller.fr.md)), pour que vous puissiez comparer.

## Les pièces du puzzle

L'assemblage n'est qu'une étape d'une courte chaîne. Voici tout ce qui intervient du source à l'écran, `v32as` faisant le travail du `assemble` officiel et, en option, celui du XML et du script de compilation :

```mermaid
flowchart TD
    ASM["game.asm<br/>(avec %title %texture %sound)"]
    INC["fichiers inclus<br/>(.inc, lib/*.asm)"]
    PNG["images PNG"]
    WAV["sons WAV"]
    V32AS["v32as"]
    VBIN["game.vbin<br/>(le programme)"]
    XML["game.xml<br/>gameOpt.xml"]
    MAKE["Make.sh / Make.bat"]
    P2V["png2vircon"]
    W2V["wav2vircon"]
    VTEX["fichiers .vtex"]
    VSND["fichiers .vsnd"]
    PACK["packrom"]
    V32["game.v32<br/>(la cartouche)"]
    EMU["émulateur Vircon32"]
    SIM["v32sim<br/>(débogueur / sans fenêtre)"]
    OPT["v32opt<br/>(facultatif)"]
    OASM["gameOpt.asm"]

    ASM --> V32AS
    INC --> V32AS
    PNG -. "nommées par %texture" .-> V32AS
    WAV -. "nommés par %sound" .-> V32AS
    V32AS --> VBIN
    V32AS -- "--rom-xml" --> XML
    V32AS -- "--build-scripts" --> MAKE
    ASM -.-> OPT --> OASM -.-> V32AS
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

1. **Vous écrivez `game.asm`** (et les fichiers qu'il inclut). En plus des instructions, il peut porter des directives qui décrivent la cartouche : son titre, ses textures et ses sons. (Le [chapitre 5](05-build-pipeline.fr.md#les-directives-de-cartouche) les présente.)
2. **`v32as` l'assemble.** Le préprocesseur s'exécute d'abord (en développant les macros, les inclusions et les conditions), puis chaque ligne est encodée, et `game.vbin` est écrit : le programme, avec un petit en-tête, sous forme de mots de 32 bits. Avec `--rom-xml`, il écrit aussi `game.xml`, la définition de cartouche que lit `packrom`, et avec `--build-scripts`, il écrit `Make.sh` et `Make.bat`, qui rejouent toute la chaîne en une seule commande.
3. **`png2vircon` et `wav2vircon`** convertissent vos images et vos sons dans les formats propres à la console, `.vtex` et `.vsnd`. Les textures et les sons *ne sont pas dans le programme* : le programme se contente de les sélectionner par numéro.
4. **`packrom`** lit le XML, qui nomme le `.vbin`, les fichiers `.vtex` et les fichiers `.vsnd`, et les empaquette dans un seul `game.v32`.
5. **L'émulateur** (ou `v32sim`) exécute le fichier `.v32` : d'abord le BIOS, puis votre cartouche.
6. **En option, `v32opt`** lit l'assembleur (prétraité), écrit un `gameOpt.asm` plus petit ou plus rapide, et les mêmes étapes d'assemblage et d'empaquetage produisent `gameOpt.v32`. Le [chapitre 5](05-build-pipeline.fr.md#la-compilation-optimisée-opt) explique quand on peut s'y fier.

Qui fournit chaque programme :

| Programme | Provenance | Nécessaire ? |
|---|---|---|
| `v32as` (et `v32asld`) | l'assembleur de cette série | oui |
| `packrom`, `png2vircon`, `wav2vircon` | les **Dev Tools** officiels | oui (les deux derniers seulement si vous avez des textures ou des sons) |
| un émulateur | l'**Emulator** officiel | oui, pour jouer |
| `v32sim` | communauté : simulateur et débogueur en mode texte | facultatif, utile |
| `v32opt` | communauté : optimiseur d'assembleur | facultatif |

Les outils officiels sont décrits dans la section [Chaîne d'outils](../asmref.fr.md#chaîne-doutils) de la référence matérielle. Le chapitre [2](02-installing.fr.md) montre comment obtenir chacun d'eux.

> [!NOTE]
> Vous exécuterez rarement toutes ces étapes à la main. `Make.sh` fait tout, et le chapitre [5](05-build-pipeline.fr.md#scripts-de-compilation-générés) explique comment reprendre la main sur le script ou le remplacer par un Makefile. Le chapitre [3](03-hello-world.fr.md) fait la première compilation à la main *exprès*, une fois, pour que vous puissiez voir ce que fait chaque outil et ce que contient chaque fichier.

## Le modèle mental d'une cartouche

Gardez cette image en tête et vous saurez facilement situer presque tout le reste de la série.

```mermaid
flowchart LR
    subgraph ROM ["Cartouche (lecture seule)"]
        CODE["votre code et vos données constantes"]
        TEX["textures .vtex"]
        SND["sons .vsnd"]
    end
    subgraph CONSOLE ["Console"]
        CPU["CPU + RAM (16 Mo)"]
        GPU["GPU"]
        SPU["SPU"]
        PAD["manettes x4"]
        CARD["carte mémoire (1 Mo)"]
    end
    CODE --> CPU
    CPU -- "ports out / in" --> GPU
    CPU -- "ports out / in" --> SPU
    PAD -- "ports in" --> CPU
    CPU <--> CARD
    TEX --> GPU
    SND --> SPU
```

- **La cartouche est en lecture seule, et votre programme commence à son premier mot.** Le CPU commence à exécuter au premier mot du programme, à l'adresse `0x20000000`. C'est pourquoi un programme commence par son code de démarrage (par convention l'étiquette `_main`) et que les routines viennent après. Les chaînes et les tables que vous écrivez avec `string` ou `integer` font partie de ce programme en lecture seule.

- **Les variables résident en RAM**, à des adresses que vous choisissez. La RAM est remise à zéro lors de la réinitialisation de la console. La pile réside en haut de la RAM et croît vers le bas, donc les variables aux adresses basses ne risquent rien. Le chapitre [4](04-assembly-essentials.fr.md#mémoire--ram-rom-et-variables) montre comment les nommer.

- **Les textures et les sons sont numérotés** dans l'ordre de leurs lignes `%texture` et `%sound` : la première texture porte le numéro 0, la deuxième le numéro 1, et ainsi de suite. Le nom que vous donnez dans la directive devient une constante contenant ce numéro.

- **Dessiner, c'est sélectionner et commander.** Pour dessiner, vous sélectionnez une texture et une *région* de celle-ci (un rectangle), vous fixez une position, et vous écrivez une commande sur le port du GPU. Vous définissez vous-même les régions, une fois, au démarrage ([chapitre 8](08-graphics.fr.md)). Il n'y a pas d'instruction « dessiner un sprite », seulement des ports. Écrire une valeur dans un port avec `out` *est* la façon de presque tout faire : effacer l'écran, jouer un son, demander un nombre aléatoire.

- **Le temps se compte en trames.** Vous faites votre travail, vous dessinez, et vous faites un `wait` pour attendre la trame suivante ([chapitre 7](07-game-loop-and-timing.fr.md)). Les entrées sont lues au début de la trame et ne changent pas pendant celle-ci.

- **Sauvegarder, c'est la carte mémoire**, un espace séparé de 1 Mo que vous lisez et écrivez comme de la RAM à une autre adresse ([chapitre 14](14-data-tilemaps-and-saves.fr.md#la-carte-mémoire)).

Pour rendre cela concret, voici un programme complet : il remplit l'écran de bleu foncé, à chaque trame, indéfiniment (le chapitre [3](03-hello-world.fr.md) le compile et l'exécute).

```asm
_main:
    mov   R0, 0xFF400000            ; une couleur, 0xAABBGGRR : opaque, bleu = 0x40
    out   GPU_ClearColor, R0        ; indique au GPU quelle couleur signifie « effacer »

_frame:
    out   GPU_Command, GPUCommand_ClearScreen   ; remplit l'écran avec elle
    wait                            ; s'arrête jusqu'au début de la trame suivante
    jmp   _frame                    ; puis recommence avec la suivante
```

Six lignes d'instructions, dont `mov` est la seule qui ne concerne pas le matériel : tout le reste consiste à écrire dans un port (`out`), à attendre la trame (`wait`) ou à revenir en arrière (`jmp`). Remarquez ce qui n'y est *pas* : pas de bibliothèque, pas de mise en place, pas de `main` appelé par quelque chose. Le BIOS a sauté à la première instruction, et c'est tout.

## Ce que v32as ne fait pas

Pour fixer les attentes dès maintenant :

- **Il n'exécute pas votre programme.** Il produit un binaire. L'exécution est le travail de l'émulateur (ou de `v32sim`) ; les chapitres sur la compilation montrent comment faire les deux.
- **Il n'y a pas d'expressions dans les opérandes.** Vous ne pouvez pas écrire `mov R0, WIDTH / 2 + 4` et laisser l'assembleur faire le calcul à la place du CPU. Le préprocesseur peut calculer une constante à l'assemblage avec `%eval` (chapitre [6](06-preprocessor-and-macros.fr.md#définitions-et-expressions)) ; le reste, ce sont des instructions.
- **Il ne vérifie pas les types.** Un entier dans une instruction flottante n'est qu'un nombre. Le simulateur et les habitudes de débogage du chapitre [15](15-debugging.fr.md) sont votre vérificateur de types.
- **Il n'alloue pas de mémoire pour vous.** Il n'y a pas de directive « réserver une variable ». C'est vous qui décidez que `0x00` est le X du joueur et `0x01` son Y, et qui l'écrivez dans un bloc de lignes `%define`.
- **Il ne remplace pas les autres outils.** `packrom`, `png2vircon` et `wav2vircon` sont les outils officiels, utilisés tels quels.

Suite : [installer les outils](02-installing.fr.md).

---

[Index](README.fr.md) · [2. Installation](02-installing.fr.md) →
