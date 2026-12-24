[English](03-hello-world.md) | [Español](03-hello-world.es.md) | **Français**

# 3. Hello, world

Dans ce chapitre, vous construisez une cartouche qui écrit « HELLO, WORLD » sur un écran bleu, et vous la construisez de trois façons pour voir chaque étape une fois. D'abord **à la main** : compiler le C en assembleur, l'assembler, écrire vous-même la définition de la cartouche, empaqueter la cartouche et la lancer. Ensuite avec l'**assembleur d'origine**, pour voir pourquoi il existe deux syntaxes d'assembleur. Puis vous laissez v32cc s'occuper de la paperasse : la définition de la cartouche et un script de compilation sortent du source. Après cela, vous lisez l'assembleur que v32cc a écrit pour `main`, vous découvrez ce qui se passe quand `main` revient, et vous terminez par un second programme qui déplace le texte avec la croix directionnelle.

Il vous faut les outils du [chapitre 2](02-installing.fr.md), avec sa [liste de vérification](02-installing.fr.md) validée. Les sources terminées sont dans [examples/hello/](examples/hello/) et les extraits ci-dessous sont tirés de ces fichiers. Les commandes et leurs sorties sont réelles ; les chemins absolus sont abrégés en `.../`.

## Sommaire

- [Préparer un dossier](#préparer-un-dossier)
- [La plus petite cartouche](#la-plus-petite-cartouche)
  - [Le programme, ligne par ligne](#le-programme-ligne-par-ligne)
- [La construire à la main](#la-construire-à-la-main)
  - [1. Compiler : du C à l'assembleur](#1-compiler--du-c-à-lassembleur)
  - [2. Assembler : de l'assembleur à un programme](#2-assembler--de-lassembleur-à-un-programme)
  - [3. Décrire la cartouche](#3-décrire-la-cartouche)
  - [4. Empaqueter la cartouche](#4-empaqueter-la-cartouche)
  - [5. La lancer](#5-la-lancer)
- [Avec l'assembleur d'origine](#avec-lassembleur-dorigine)
- [Laisser v32cc s'occuper de la paperasse](#laisser-v32cc-soccuper-de-la-paperasse)
  - [Un titre dans le source](#un-titre-dans-le-source)
  - [Le script de compilation](#le-script-de-compilation)
  - [Le jumeau optimisé](#le-jumeau-optimisé)
- [Lire l'assembleur généré](#lire-lassembleur-généré)
  - [Le code de démarrage](#le-code-de-démarrage)
  - [main, ligne par ligne](#main-ligne-par-ligne)
  - [À quoi ressemble un appel](#à-quoi-ressemble-un-appel)
- [void main et int main](#void-main-et-int-main)
- [Le faire bouger](#le-faire-bouger)
- [Et ensuite](#et-ensuite)

## Préparer un dossier

Tout se passe dans un seul dossier, avec le source dedans et tout ce que produisent les outils rangé dans deux dossiers à côté : **`obj/`** pour les produits intermédiaires (l'assembleur, le programme, la définition de la cartouche) et **`bin/`** pour la cartouche terminée. Nettoyer revient alors à `rm -rf obj bin`. (Le [chapitre 4](04-the-build-pipeline.fr.md#organisations-de-projet) discute de cette organisation et d'autres.) Travaillez dans le dossier `hello` des exemples :

```sh
cd examples/hello
mkdir -p obj bin
```

Le `mkdir` est nécessaire pour la compilation à la main : `packrom` ne créera pas `bin/` pour vous. (Le script de compilation généré le fait pour vous, comme vous le verrez.) Le premier programme n'inclut que les en-têtes Vircon32 d'origine, vous pouvez donc aussi le taper dans un dossier vide.

## La plus petite cartouche

Une cartouche a besoin de trois choses : effacer l'écran, dessiner quelque chose, et dire à la console que la trame est terminée. Créez `hello.c` (ou ouvrez [examples/hello/hello.c](examples/hello/hello.c)) :

```c
// hello.c : la plus petite cartouche. Effacer l'écran, écrire une ligne, terminer la trame.
#include "video.h"
#include "time.h"

#title "Hello, world"

void main( void )
{
    while( 1 )
    {
        clear_screen( color_blue );
        print_at( 260, 170, "HELLO, WORLD" );
        end_frame();
    }
}
```

### Le programme, ligne par ligne

- **`#include "video.h"`** et **`"time.h"`** sont les en-têtes propres à la console, livrés avec v32cc (les mêmes fichiers qu'utilisent les outils Vircon32 d'origine). `video.h` contient `clear_screen`, `print_at` et les noms des couleurs ; `time.h` contient `end_frame`. Ce ne sont pas une bibliothèque que vous liez : ils contiennent le *source* de ces fonctions, écrit avec un peu d'assembleur en ligne autour des ports de la console. v32cc les compile avec votre programme et, comme vous le verrez dans le listing, ne garde que celles que votre programme atteint.
- **`#title "Hello, world"`** n'est pas du C. C'est une *indication de cartouche*, que v32cc lit quand vous lui demandez d'écrire la définition de la cartouche, et qu'il ignore sinon. Elle ne joue aucun rôle dans la compilation à la main ; [plus bas](#un-titre-dans-le-source), elle trouve sa raison d'être.
- **`void main( void )`** est le point d'entrée. Le code de démarrage appelle `main` ; il n'y a rien d'autre (pas d'`argc`, pas d'`argv`, pas de système d'exploitation). Le `main` d'un jeu est une boucle infinie, car quand `main` revient, la console s'arrête ([plus bas](#void-main-et-int-main)).
- **`while( 1 )`** est la *boucle de trames* : tout ce qui s'y trouve se produit une fois par trame, 60 fois par seconde.
- **`clear_screen( color_blue )`** remplit l'écran d'une couleur. Les couleurs sont des mots de 32 bits de la forme `0xAABBGGRR` (alpha, bleu, vert, rouge), et `color_blue` est l'un des noms de `video.h`. L'écran n'est **pas** effacé automatiquement : ce que vous avez dessiné à la trame précédente reste jusqu'à ce que vous dessiniez par-dessus, si bien que presque chaque programme commence sa trame par un effacement.
- **`print_at( 260, 170, "HELLO, WORLD" )`** dessine du texte avec la police intégrée du BIOS. La position est en pixels depuis le coin supérieur gauche de l'écran (x vers la droite, y vers le bas), et désigne le coin supérieur gauche de la première lettre. Chaque caractère fait **10 x 20** pixels, donc 12 lettres font 120 pixels de large : commencer à x = 260 les centre sur un écran de 640 pixels, et y = 170 centre une ligne de 20 pixels sur un écran de 360. La chaîne se termine par un zéro et un `'\n'` dans la chaîne commence une nouvelle ligne. La police est la texture du BIOS ([asmref : texte du BIOS](../asmref.fr.md#texte-du-bios)) ; le fonctionnement du texte est l'affaire du [chapitre 7](07-graphics.fr.md).
- **`end_frame()`** attend la trame suivante. En dessous se trouve l'instruction `wait` ([asmref : comment se déroule une trame](../asmref.fr.md#déroulement-dune-trame)) : le processeur est bloqué jusqu'à ce que la console commence une trame, 60 fois par seconde. Tout ce que vous avez dessiné depuis le dernier `end_frame` est affiché comme une seule image. Sans lui, la boucle redessinerait aussi vite que le processeur le permet, et la plupart de ces images ne seraient jamais vues. Le [chapitre 6](06-game-loop-and-timing.fr.md) est consacré à cette seule ligne.

C'est une cartouche complète. Reste à en faire une.

## La construire à la main

Le chemin du fichier C à une cartouche compte quatre étapes. Ici, vous les parcourez chacune vous-même, une fois ; après ce chapitre, un seul script s'en charge.

```mermaid
flowchart LR
    c["hello.c"] -->|"v32cc"| asm["obj/hello.asm"]
    asm -->|"v32as"| vbin["obj/hello.vbin"]
    xml["obj/hello.xml<br/>(vous l'écrivez)"] -->|"packrom"| rom["bin/hello.v32"]
    vbin -.->|"nommé dans le XML"| xml
```

### 1. Compiler : du C à l'assembleur

```sh
$ v32cc hello.c -o obj/hello.asm
$ ls obj
hello.asm
```

`v32cc` ne dit rien quand il réussit. `-o` nomme la sortie ; sans lui, l'assembleur serait écrit à côté du source sous le nom `hello.asm`. Un dossier manquant dans le chemin de `-o` est créé, donc `-o obj/hello.asm` fonctionne même avant que vous ayez créé `obj/`. Le fichier est du texte : 2249 octets d'assembleur, que [nous lisons plus bas](#lire-lassembleur-généré).

### 2. Assembler : de l'assembleur à un programme

```sh
$ v32as obj/hello.asm
$ ls -l obj
-rw-r--r-- 1 root root 2249 Nov 29 11:18 hello.asm
-rw-r--r-- 1 root root  700 Nov 29 11:18 hello.vbin
```

L'assembleur transforme le texte en code machine, un fichier `.vbin` (« Vircon binary ») : le programme sous forme de mots de 32 bits, prêt à être placé au début de la mémoire programme de la cartouche. Par défaut, il reprend le nom de son entrée avec l'extension `.vbin`, ici `obj/hello.vbin`. (`-o` permettrait d'en décider autrement.)

### 3. Décrire la cartouche

Le `.vbin` n'est que le programme. Une cartouche a aussi un titre, une version, et les textures et les sons qu'utilise le programme, et `packrom` apprend tout cela d'un petit fichier XML, la **définition de ROM**. Écrivez `obj/hello.xml` :

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Hello, world" version="1.0" />
    <binary path="hello.vbin" />
    <textures />
    <sounds />
</rom-definition>
```

Chaque élément a un rôle :

| Élément | Ce qu'il dit |
|---|---|
| `<rom-definition version="1.0">` | La racine. Sa `version` est la **version de Vircon32** pour laquelle le fichier a été écrit (pas la vôtre) ; `packrom` refuse une définition plus récente que les outils. `1.0` convient à toutes les cartouches aujourd'hui. |
| `<rom type="cartridge" ... />` | Le type de ROM : `cartridge` ou `bios` (`v32cc -b` construit un BIOS, [chapitre 18](18-advanced-features.fr.md)). |
| `title="Hello, world"` | Le nom que la console affiche pour la cartouche. Au plus **63 caractères** ; `packrom` refuse un nom plus long. |
| `version="1.0"` | La version de *votre* cartouche, affichée par l'émulateur. Ce doit être deux nombres séparés par un point (`1.0`, `0.3`) : `packrom` rejette `2` ou `1.x`. |
| `<binary path="hello.vbin" />` | Le programme. Le chemin est **relatif au fichier XML**, et non à l'endroit où vous lancez `packrom`, c'est pourquoi le XML se trouve dans `obj/` à côté du `.vbin`. |
| `<textures />` | La liste des fichiers d'images (`.vtex`) que porte la cartouche. La nôtre n'en a aucun : elle n'utilise que la police du BIOS. |
| `<sounds />` | La même chose pour les sons (`.vsnd`). Aucun. |

> [!IMPORTANT]
> `packrom` exige que `<textures>` et `<sounds>` **existent**, même quand ils sont vides. Il cherche les deux éléments avant de regarder ce qu'ils contiennent, et s'arrête avec `Cannot find element <textures> inside <rom-definition>` (puis la même chose pour `<sounds>`) si l'un d'eux manque. `<textures />` et `<textures></textures>` sont le même élément. C'est l'erreur la plus fréquente des définitions écrites à la main, et l'une des raisons pour lesquelles v32cc écrit le fichier pour vous.

Les chapitres suivants ajoutent des lignes `<texture path="..." />` et `<sound path="..." />`. Leur **ordre** compte : la première texture est la texture 0, la deuxième la texture 1, et le programme y fait référence par ces numéros (le [chapitre 4](04-the-build-pipeline.fr.md#les-quatre-indications-de-cartouche) montre comment v32cc garde les numéros et le XML en phase).

### 4. Empaqueter la cartouche

```sh
$ packrom obj/hello.xml -o bin/hello.v32
$ ls -l bin
-rw-r--r-- 1 root root 828 Nov 29 11:18 hello.v32
```

`packrom` lit la définition, charge le `.vbin` (et les éventuelles textures et sons), et écrit le fichier de la cartouche : un en-tête avec le titre et la version, puis le programme et les ressources. 828 octets : notre programme de 700 octets plus l'en-tête. Il ne crée pas `bin/`, c'est pourquoi vous avez lancé `mkdir -p bin` au début.

### 5. La lancer

**Dans l'émulateur officiel.** Chargez `bin/hello.v32` avec *Cartridge, Load cartridge...* et allumez la console, ou donnez-le sur la ligne de commande :

```sh
Vircon32 bin/hello.v32
```

La console démarre en passant par le logo du BIOS, ce qui prend environ quatre secondes, puis votre cartouche commence : du texte blanc sur un écran bleu.

![HELLO, WORLD en blanc sur un écran bleu](images/ch03-hello.png)

**Sans affichage, avec `v32orun`.** Le simulateur `v32sim` est livré avec un exécuteur qui n'a besoin d'aucune fenêtre ; c'est ce qu'utilise un script (ou ce tutoriel) pour vérifier une cartouche. `-g` journalise chaque commande du GPU :

```sh
$ v32orun --bios $V32_BIOS --cart bin/hello.v32 -f 400 -g | grep 'pt=(260,170)' | head -1
F250 GPU DrawRegion tex=-1 reg=72 pt=(260,170) sx=1 sy=1 ang=0 mul=FFFFFFFF blend=20 src=(81,62)-(90,81) hot=(81,62) SCREEN=(260.00,170.00 10.00x20.00)
```

`--bios` désigne le fichier du BIOS (celui de votre installation officielle : `StandardBios.v32`), `--cart` la cartouche, `-f 400` exécute 400 trames. La ligne dit : à la trame 250, le GPU a reçu l'ordre de dessiner la région 72 de la texture -1 (la police du BIOS, où le numéro de région est le code du caractère : 72 est `H`) en (260, 170), sur 10 x 20 pixels. **La trame 250** est la première trame de la cartouche : le logo du BIOS occupe les trames précédentes. Rien n'a besoin d'être configuré pour voir cela : le `H` est exactement là où `print_at( 260, 170, ... )` l'a demandé.

> [!TIP]
> Le même exécuteur scripte la manette (`-p "300:Right=1;330:Right=-1"` maintient Right de la trame 300 à la trame 330) et `v32shot` prend des captures d'écran des trames choisies. Le [chapitre 17](17-debugging.fr.md) couvre les deux ; les captures d'écran de cette série en proviennent.

Vous avez construit une cartouche. Quatre commandes et un fichier écrit à la main ; le reste du chapitre réduit chacune d'elles.

## Avec l'assembleur d'origine

La sortie par défaut de `v32cc` est écrite pour `v32as`. Si vous n'avez que les outils officiels, l'`assemble` d'origine lit le même programme dans le dialecte qu'il connaît. Demandez-le à v32cc avec `--standard` :

```sh
$ mkdir -p std
$ v32cc --standard hello.c -o std/hello.asm
$ assemble std/hello.asm -o std/hello.vbin
$ cmp obj/hello.vbin std/hello.vbin && echo identical
identical
```

Les deux assembleurs ont produit **les mêmes octets**, et c'est tout l'intérêt : les deux fichiers d'assembleur sont deux graphies du même programme. Seule la façon d'écrire le fichier diffère. Comparez la fin de `main` dans les deux fichiers :

```text
        default (v32as)                       --standard (assemble)
        ---------------                       ---------------------
__function_main:                      __function_main:
  push BP                               push BP
  ...                                   ...
.for_9_start:                         __for_9_start:
  ...                                   ...
  jmp .for_9_start                      jmp __for_9_start
.for_9_end:                           __for_9_end:
.return:                              __function_main_return:
  mov SP, BP                            mov SP, BP
```

L'assembleur d'origine n'a qu'un seul espace de noms plat pour les étiquettes, si bien que chaque étiquette dont une fonction a besoin doit être unique globalement, et v32cc doit y intégrer le nom de la fonction (`__function_main_return`, `__function_print_at_return`). v32as a des **étiquettes locales** : un nom qui commence par un point appartient à la fonction située au-dessus, si bien que chaque fonction peut avoir ses propres `.return` et `.for_9_start`. Il a aussi `%define` et `%ifndef`, que v32cc utilise pour nommer les variables globales. La syntaxe étendue est celle par défaut parce qu'elle est plus courte et surtout lisible ; la syntaxe standard est là pour que vous ne soyez jamais obligé d'installer autre chose que les outils officiels. Les [chapitres sur l'assembleur de la série v32as](../v32as/README.fr.md) décrivent les extensions ; le [chapitre 4](04-the-build-pipeline.fr.md#v32as-ou-lassemble-dorigine) montre comment choisir l'assembleur pour toute la compilation (`--assembler`, `V32CC_ASSEMBLER`) et vérifie cette affirmation sur un programme plus gros.

`--asm-syntax=standard` est la forme longue de `--standard` ; `--asm-syntax=enhanced` est la valeur par défaut.

> [!NOTE]
> Tout ce qui suit l'assembleur (le XML, `packrom`, l'émulateur) est identique pour les deux syntaxes. À partir d'ici, le chapitre utilise celle par défaut.

## Laisser v32cc s'occuper de la paperasse

Regardez ce que vous avez écrit à la main : le XML contient le titre, la version, le nom du `.vbin` (que vous avez choisi sur la ligne de `v32as`), et les listes de textures et de sons (qui doivent correspondre aux numéros qu'utilise le programme). Chacun de ces faits est déjà connu du compilateur, ou peut lui être indiqué dans le source.

### Un titre dans le source

La ligne qui se trouve sous les inclusions depuis le début représente tout le travail :

```c
#title "Hello, world"
```

`#title` est une **indication de cartouche** : une ligne qui n'est pas du C, que v32cc retire du programme et utilise pour décrire la cartouche. (Jusqu'ici, rien ne demandait de définition, donc rien ne l'utilisait, et v32cc a compilé le fichier sans un mot.) Il y en a quatre (`#title`, `#version`, `#texture`, `#sound`) et le [chapitre 4](04-the-build-pipeline.fr.md#les-quatre-indications-de-cartouche) les couvre toutes. Demandez maintenant aussi la définition, avec `--rom-xml` :

```sh
$ rm -rf obj bin
$ v32cc hello.c -o obj/hello.asm --rom-xml obj/hello.xml
$ ls -R
.:
Make.bat  Make.sh  hello.c  obj

./obj:
hello.asm  hello.xml  helloOpt.xml
```

Trois nouveautés sont apparues. `obj/hello.xml` est la définition de ROM que vous aviez écrite à la main ; `Make.sh` et `Make.bat` sont des scripts de compilation, écrits à côté du source ; et `obj/helloOpt.xml` est la définition d'un jumeau optimisé, expliqué [plus bas](#le-jumeau-optimisé). Voici `obj/hello.xml` :

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Hello, world" version="1.0" />
    <binary path="hello.vbin" />
    <textures>
    </textures>
    <sounds>
    </sounds>
</rom-definition>
```

C'est la vôtre, avec les éléments vides écrits en entier et le binaire nommé d'après la sortie : `-o obj/hello.asm` implique `hello.vbin` dans le même dossier. Sans `#title`, le titre serait le nom de la sortie sans extension (`hello`), et sans `#version`, la version est `1.0`.

### Le script de compilation

`Make.sh` exécute toute la chaîne, exactement les commandes que vous avez tapées, avec des vérifications autour :

```sh
$ ./Make.sh

Compile the C code
--------------------------

Assemble the ASM code
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
$ ls bin obj
bin:
hello.v32  helloOpt.v32

obj:
hello.asm  hello.vbin  hello.xml  helloOpt.asm  helloOpt.vbin  helloOpt.xml
```

(Si le shell répond « permission denied », lancez-le une fois avec `bash Make.sh`.) Le cœur du script, qui est un fichier que vous pouvez lire en entier :

```sh
mkdir -p bin
mkdir -p obj
...
"$V32CC" hello.c -o obj/hello.asm --rom-xml obj/hello.xml --no-build-scripts || abort_build
...
v32as -c obj/hello.asm -o obj/hello.vbin || abort_build
...
"$PACKROM" obj/hello.xml -o bin/hello.v32 || abort_build
```

Il se place dans son propre dossier (pour pouvoir être lancé de n'importe où), crée les dossiers que les outils ne créeront pas, recompile (avec `--no-build-scripts`, pour ne pas se réécrire lui-même), assemble et empaquette. Si une étape échoue, le script s'arrête sur `BUILD FAILED` avec le message de l'outil en échec juste au-dessus. Avant tout cela, il vérifie que `v32cc`, `v32as` et `packrom` peuvent être trouvés, et dit lequel manque le cas échéant. `Make.bat` est le même script pour l'invite de commandes de Windows (`goto :failed` là où le shell a `abort_build`). Le [chapitre 4](04-the-build-pipeline.fr.md#makesh-pas-à-pas) lit les deux ligne par ligne et couvre les options qui choisissent où ils sont écrits et quel assembleur ils utilisent.

À partir d'ici, chaque programme de cette série se compile avec exactement cette recette, lancée dans le dossier de son exemple :

```sh
v32cc NAME.c -o obj/NAME.asm --rom-xml obj/NAME.xml && ./Make.sh
```

et la cartouche est `bin/NAME.v32`.

> [!NOTE]
> Chaque exécution de `v32cc` qui écrit une définition réécrit `Make.sh` et `Make.bat` pour **ce** programme. Quand un dossier contient plusieurs programmes, comme `examples/hello/`, le script construit toujours celui que vous avez compilé en dernier. C'est sans conséquence une fois qu'on le sait, et c'est la raison pour laquelle les exemples des chapitres suivants comptent un programme par dossier. (Un script que v32cc n'a pas écrit n'est jamais écrasé : [chapitre 4](04-the-build-pipeline.fr.md#la-règle--generated-by-v32cc-).)

### Le jumeau optimisé

Si `v32opt` est installé, le script a fait plus que ce que vous avez demandé : à côté de `hello.v32`, il y a un `helloOpt.v32`. Le script a passé l'optimiseur sur l'assembleur (`v32opt -O3 obj/hello.asm -o obj/helloOpt.asm`), a assemblé le résultat, et l'a empaqueté avec `obj/helloOpt.xml`, qui est la même définition avec le binaire `helloOpt.vbin` et le titre `Hello, world [optimized]`. Comparez :

| | normal | jumeau optimisé |
|---|---|---|
| assembleur | 2249 octets | 1535 octets |
| programme (`.vbin`) | 700 octets | 508 octets |
| cartouche (`.v32`) | 828 octets | 636 octets |

v32cc lui-même n'optimise pas (il le dit dans `--help`) ; l'optimiseur est un outil séparé qui lit et réécrit l'assembleur. Dans le `main` du jumeau, l'appel à `clear_screen` est devenu les deux instructions `out` qui composaient la fonction, et l'appel à `end_frame` un simple `wait` : les fonctions minuscules sont recopiées dans leurs appelants, et celles que plus personne n'appelle sont supprimées. Les deux cartouches font la même chose à l'écran. Si `v32opt` n'est pas installé, le script affiche `note: v32opt not used -- skipping the optimized (Opt) build` et continue avec la version normale ; il fait de même quand vous le lancez avec `NO_OPT=1 ./Make.sh`. Le [chapitre 18](18-advanced-features.fr.md) traite de l'optimisation ; le [chapitre 4](04-the-build-pipeline.fr.md#le-jumeau-optimisé) en montre le côté script.

## Lire l'assembleur généré

Ouvrez `obj/hello.asm`. C'est ce qu'est devenue votre boucle de trois lignes, et le lire une fois démystifie tout ce que fait le compilateur par la suite. Il fait environ 130 lignes, en trois parties : le **démarrage**, les **fonctions** (celles de la bibliothèque, puis les vôtres), et les **données en lecture seule**.

### Le code de démarrage

Les premières lignes du fichier :

```asm
; program start section
  call __function_main
  hlt

; location of global variables
```

C'est tout ce qui s'exécute avant votre programme. La console commence l'exécution à la première instruction de la cartouche, donc le compilateur y place une minuscule entrée : appeler `main`, et s'il revient, `hlt` (arrêter le processeur, [asmref : HLT](../asmref.fr.md#hlt)). Pas de système d'exploitation, pas d'environnement d'exécution : la première chose que fait la cartouche est d'appeler votre fonction.

Si le programme avait des variables globales, quelques instructions viendraient d'abord mettre leurs mots à zéro, et si l'une avait une valeur initiale (`int counter = 5;`), un second appel suivrait : `call __global_scope_initialization`, une fonction écrite par le compilateur qui range les valeurs initiales en RAM avant le début de `main`. `hello.c` n'a aucune globale, donc ni l'un ni l'autre n'est là.

### main, ligne par ligne

Voici `main` tiré du listing, avec des notes :

```asm
__function_main:
  push BP                       ; sauvegarder le pointeur de cadre de l'appelant
  mov BP, SP                    ; BP = le cadre de cette fonction
  isub SP, 3                    ; réserver 3 mots (le plus gros appel effectué plus bas)
.for_9_start:                   ; la boucle while( 1 ) ; étiquette locale, avec un point en tête
  mov R0, -65536                ; color_blue : 0xFFFF0000
  mov [SP], R0                  ; argument 0 de clear_screen, en [SP]
  call __function_clear_screen
  mov R0, 260
  mov [SP], R0                  ; argument 0 de print_at : x
  mov R0, 170
  mov [SP+1], R0                ;                      argument 1 : y
  mov R0, __literal_string_0
  mov [SP+2], R0                ;                      argument 2 : l'adresse de la chaîne
  call __function_print_at
  call __function_end_frame     ; pas d'arguments
.for_9_continue:
  jmp .for_9_start              ; retour en haut de la boucle
.for_9_end:
.return:
  mov SP, BP                    ; abandonner le cadre
  pop BP
  ret                           ; retour au code de démarrage, qui s'arrête
```

Les noms. Chaque fonction C `f` devient l'étiquette `__function_f`, le double soulignement la tenant à l'écart des étiquettes que vous pourriez écrire en assembleur en ligne. Les étiquettes qui commencent par un point sont locales à la fonction située au-dessus, si bien que chaque fonction a son propre `.return`. Le numéro de la boucle, 9, est un compteur que le compilateur tient pour toutes les boucles et tous les `if` du fichier ; votre `while( 1 )` apparaît avec une étiquette de style `for` parce que les boucles sont une seule construction à l'intérieur du compilateur. Rien ne saute vers l'étiquette `.for_9_end` : la boucle ne se termine jamais.

Le cadre. `push BP`, `mov BP, SP` et `isub SP, 3` forment le *prologue* de toute fonction : sauvegarder l'ancien pointeur de cadre, en créer un nouveau, et réserver de l'espace en dessous. Les variables locales vivent en `[BP-1]`, `[BP-2]`, etc. ; ici il n'y en a aucune, donc les trois mots réservés sont la **zone des arguments sortants** : de l'espace au bas du cadre, où les appels effectués depuis `main` placent leurs arguments. Trois mots, parce que le plus gros appel (`print_at`) a trois arguments. L'épilogue en bas (`mov SP, BP`, `pop BP`, `ret`) est écrit en entier même si ce `main` ne l'atteint jamais, puisqu'il boucle indéfiniment : le compilateur ne cherche pas ce genre de choses, et c'est précisément le genre de reste dont l'optimiseur s'occupe.

La couleur. `-65536` est `0xFFFF0000` lu comme un nombre signé : alpha 255, bleu 255, vert et rouge 0. `color_blue` est une macro pour ce mot, et la constante s'est retrouvée directement dans un `mov`. Tout est un mot sur cette machine, il n'y a donc aucune différence entre un `int` et une couleur.

### À quoi ressemble un appel

Les appels suivent la **convention d'appel** partagée par le compilateur d'origine, v32cc et l'assembleur écrit à la main ([asmref : convention d'appel](../asmref.fr.md#convention-dappel)) ; voici ce qu'elle donne dans le listing :

| Étape | Qui | Quoi |
|---|---|---|
| 1 | l'appelant | évalue chaque argument dans un registre et range l'argument *i* en `[SP+i]` |
| 2 | l'appelant | `call __function_f` (empile l'adresse de retour et saute) |
| 3 | l'appelé | `push BP` / `mov BP, SP` : l'argument *i* est maintenant en `[BP+2+i]` (`[BP]` est le `BP` sauvegardé, `[BP+1]` l'adresse de retour) |
| 4 | l'appelé | place le résultat, s'il y en a un, dans `R0` |
| 5 | l'appelé | `mov SP, BP` / `pop BP` / `ret` |

Aucun registre ne survit à un appel : l'appelant garde ce dont il a encore besoin dans son propre cadre. La zone des arguments est réservée une fois, dans le prologue, si bien que, contrairement à la séquence classique de l'asmref, il n'y a pas de `iadd SP, n` après chaque appel.

Vous pouvez voir le côté réception dans `print_at`, qui se trouve aussi dans le fichier (abrégé) :

```asm
__function_print_at:
  push BP
  mov BP, SP
  isub SP, 4                    ; 2 variables locales + 2 mots pour les appels qu'elle effectue
  ...
.for_3_start:                   ; pour chaque caractère de la chaîne
  mov R0, [BP+4]                ; argument 2 : le pointeur de chaîne, text
  mov R0, [R0]                  ; le caractère pointé
  jf R0, .for_3_end             ; le 0 final termine la boucle
  ...
  mov R0, [BP+2]                ; argument 0 : x
  mov [SP], R0
  mov R0, [BP+3]                ; argument 1 : y
  mov [SP+1], R0
  call __function_draw_region_at
  mov R0, [BP+2]
  iadd R0, 10                   ; le caractère suivant est 10 pixels plus à droite
  mov [BP+2], R0
  ...
```

C'est le `print_at` de `video.h`, compilé avec votre programme : pour chaque mot de la chaîne, il sélectionne la région de la police du BIOS correspondant à ce code de caractère et la dessine, en se décalant de 10 pixels vers la droite (et, pour un `'\n'`, en revenant au x de départ et 20 pixels plus bas). `[BP+2]`, `[BP+3]` et `[BP+4]` sont les trois arguments que `main` a rangés en `[SP]`, `[SP+1]` et `[SP+2]` : les deux faces de la même convention. La bibliothèque n'a aucun statut particulier. C'est du C.

La **chaîne** est la dernière chose du fichier :

```asm
; read-only data
__literal_string_0:
  string "HELLO, WORLD"
```

`"HELLO, WORLD"` a été placée dans les données en lecture seule de la cartouche, sous une étiquette inventée par le compilateur, et `main` a chargé son **adresse** (`mov R0, __literal_string_0`) pour la passer en tant que `text`. La directive `string` range un caractère par mot, suivi d'un mot nul, c'est pourquoi `print_at` peut la parcourir avec `[R0]` et `iadd R0, 1` (le [chapitre 5](05-c-on-vircon32.fr.md) traite de `char` et des chaînes). Rien n'est copié en RAM : la chaîne vit dans la cartouche, et `print_at` la lit là.

> [!NOTE]
> Quelles fonctions se trouvent dans le fichier ? Sept : `select_texture`, `get_selected_texture`, `select_region`, `clear_screen`, `draw_region_at`, `print_at` et `end_frame`, plus `main`. `video.h` et `time.h` définissent des dizaines de fonctions, mais v32cc n'écrit que celles que le programme atteint depuis `main` : `print_at` a besoin des sélecteurs de texture et de région et de `draw_region_at`, et de rien d'autre. Le `compile` d'origine les écrit toutes, appelées ou non. (`-k NAME` en conserve une, `--print-kept` liste celles qui ont survécu : [chapitre 14](14-multi-file-projects.fr.md).)

## void main et int main

Les outils d'origine veulent `void main( void )`, tout comme le code ci-dessus. v32cc accepte aussi la forme que l'on enseigne pour tout programme C, `int main( void )`. Essayez-la avec un programme dont le `main` *revient*, [examples/hello/returns.c](examples/hello/returns.c) :

```c
// returns.c : ce qui se passe quand main revient. Dessine trois trames, puis revient.
#include "video.h"
#include "time.h"

#title "main returns"

int main( void )
{
    int frame;

    for( frame = 0; frame < 3; frame++ )
    {
        clear_screen( color_blue );
        print_at( 260, 170, "MAIN IS RETURNING" );
        end_frame();
    }
    return 42;
}
```

Le `return 42` se compile à la fin du listing : `mov R0, 42` (le résultat va dans `R0`, comme pour toute fonction), puis l'épilogue habituel et `ret`. Cela aboutit dans le code de démarrage, sur l'instruction qui suit `call __function_main` : le `hlt`. Lancez-le et demandez à l'exécuteur l'état de la machine à la fin (`-f 400` trames, sans `-g`) :

```sh
$ v32orun --bios $V32_BIOS --cart bin/returns.v32 -f 400 | tail -2
STATUS HALT frames=253 cycles=38394 ip=20000003 overruns=0 gpu_dropped=0
REGS R0=0000002A R1=00000003 R2=000000FB ...
```

La console s'est **arrêtée** après 253 trames (250 pour le BIOS et 3 pour nous, les trois que la boucle a dessinées), le pointeur d'instruction est en `20000003`, le troisième mot de la cartouche (le `hlt`), et `R0` contient `0x2A`, soit 42 : la valeur de retour, posée dans un registre que personne ne lira. L'écran garde la dernière image, et plus rien ne se passe ; l'émulateur affiche un « MAIN IS RETURNING » figé. Il n'y a pas de système d'exploitation à qui remettre le 42, donc `int main` n'apporte rien par rapport à `void main`, sinon que du code C existant se compile sans modification.

> [!TIP]
> Le `main` d'un jeu ne devrait pas revenir. Si vous voulez un état « le programme est terminé », faites-en un état de la boucle qui continue d'appeler `end_frame()` ([chapitre 6](06-game-loop-and-timing.fr.md#une-machine-à-états-pour-le-titre-la-partie-et-le-game-over)). Revenir laisse la console arrêtée avec la dernière trame à l'écran, et la seule issue est de la réinitialiser.

## Le faire bouger

Un jeu a besoin d'un état qui change. Le second programme, [examples/hello/move.c](examples/hello/move.c), fait suivre au texte la croix directionnelle de la première manette et le maintient à l'écran :

```c
// move.c : le texte suit la croix directionnelle de la manette 0 et reste à l'écran.
#include "video.h"
#include "input.h"
#include "time.h"

#title   "Hello, mover"
#version 1.0

#define SPEED 4         // pixels par trame
#define MAX_X 520       // 640 pixels - 12 lettres * 10 pixels
#define MAX_Y 340       // 360 pixels - une ligne de 20 pixels

// Maintient value dans [low, high].
static int clamp( int value, int low, int high )
{
    if( value < low )
        return low;
    if( value > high )
        return high;
    return value;
}

int main( void )
{
    int x = 260;
    int y = 170;
    int dx;
    int dy;

    while( 1 )
    {
        // lire la croix directionnelle de la première manette : dx, dy valent -1, 0 ou 1
        select_gamepad( 0 );
        gamepad_direction( &dx, &dy );

        x = clamp( x + dx * SPEED, 0, MAX_X );
        y = clamp( y + dy * SPEED, 0, MAX_Y );

        clear_screen( color_blue );
        print_at( x, y, "HELLO, WORLD" );
        end_frame();
    }
}
```

Compilez-le et lancez-le avec la même recette (il remplace le `Make.sh` de `hello`, comme le disait la note ci-dessus) :

```sh
v32cc move.c -o obj/move.asm --rom-xml obj/move.xml && ./Make.sh
```

Ce qui est nouveau :

- **`#include "input.h"`** apporte les fonctions de manette de l'en-tête d'origine. La console a jusqu'à quatre manettes, et le port d'entrée lit **celle qui est sélectionnée** : `select_gamepad( 0 )` choisit la première (les manettes sont numérotées à partir de 0). Sélectionner à chaque trame n'est pas strictement nécessaire pour une seule manette, mais ça ne coûte presque rien et ça garde le code correct quand un second joueur arrive ([chapitre 8](08-input.fr.md)).
- **`gamepad_direction( &dx, &dy )`** écrit l'état de la croix directionnelle dans deux variables sous la forme -1, 0 ou 1 : `dx` vaut -1 pour la gauche et 1 pour la droite, `dy` vaut -1 pour le haut et 1 pour le bas (y croît vers le bas, comme à l'écran). Elle prend des **pointeurs**, donc l'appel passe les *adresses* de `dx` et `dy` : la fonction écrit à travers eux. (La gauche l'emporte sur la droite et le haut sur le bas si les deux sont maintenus.) L'en-tête contient aussi les lectures brutes, `gamepad_left()`, `gamepad_right()`, `gamepad_up()`, `gamepad_down()`, `gamepad_button_a()` et consorts, ainsi que `gamepad_is_connected()` ; le [chapitre 8](08-input.fr.md) couvre ce qu'elles renvoient.
- **`static int clamp(...)`** est une fonction C ordinaire marquée `static`. Le compilateur d'origine ne connaît pas ce mot-clé (il s'arrête avec `identifier "static" has not been declared`), donc si vous venez de lui, la note ci-dessous explique ce que fait le mot-clé. Les nombres 520 et 340 sont la taille de l'écran moins la taille du texte, si bien que le texte s'arrête aux bords au lieu de sortir de l'écran.
- L'**état**, ce sont deux variables locales, `x` et `y`, qui gardent leurs valeurs d'une trame à l'autre parce que la boucle `while` ne quitte jamais `main`. La trame a la forme sur laquelle reposent tous les chapitres suivants : *lire les entrées, mettre à jour, effacer, dessiner, `end_frame`*.

> [!NOTE]
> **Ce que signifie `static`.** Le C donne deux rôles à ce mot-clé, selon l'endroit où il apparaît.
>
> - **Devant une fonction ou une variable globale**, `static` limite le nom au fichier où il est écrit. Sans lui, une fonction ou une variable globale est *externe* : chaque fichier `.c` du programme peut la voir et l'appeler, et deux fichiers qui définissent tous deux un `clamp` entrent en conflit lors de l'édition de liens (`error: duplicate definition of 'clamp' (first defined in a.c:1)`). Avec `static`, chaque fichier peut avoir son propre `clamp` privé, et les autres fichiers ne peuvent pas l'appeler par accident. Cela indique aussi au compilateur que rien en dehors de ce fichier n'utilise la fonction, si bien que si ce fichier ne l'appelle pas non plus, l'édition de liens peut l'éliminer de la cartouche, et `-Wall` le signale (`warning: static function 'clamp' is defined but not used [-Wunused-function]`). Dans un programme d'un seul fichier, comme celui-ci, `static` ne change rien au fonctionnement du programme ; il exprime l'intention « ceci est une fonction auxiliaire pour ce fichier », ce qui commence à compter dans un [projet à plusieurs fichiers](14-multi-file-projects.fr.md).
> - **Devant une variable locale à l'intérieur d'une fonction**, `static` change *la durée de vie* de la variable, et non qui peut la voir. Une variable locale ordinaire est créée à chaque appel de la fonction et perdue quand elle revient. Une variable locale `static` est créée une fois, avant le début de `main`, vit en RAM comme une variable globale pendant toute l'exécution, et garde sa valeur d'un appel à l'autre. Son initialiseur s'exécute une seule fois, pas à chaque appel :
>
>   ```c
>   // Renvoie 1, puis 2, puis 3, ... lors d'appels successifs.
>   int next_id( void )
>   {
>       static int last = 0;    // un seul exemplaire, mis à 0 une fois, conservé entre les appels
>       last = last + 1;
>       return last;
>   }
>   ```
>
>   C'est la façon propre de donner à une fonction un compteur ou un cache sans créer une variable globale que le reste du programme pourrait modifier.
>
> Le compilateur d'origine n'a aucun de ces deux sens : chaque fonction et chaque variable globale qu'il compile est visible de tout le programme, et une variable locale qui doit survivre entre les appels doit devenir une variable globale. Le [chapitre 5](05-c-on-vircon32.fr.md#énumérations-switch--static-et-inline) montre `static` et `inline` côte à côte, et ce qui manque au dialecte d'origine.

Pour le voir faire quelque chose sans manette, scriptez-en une. Ceci maintient Right pendant les 30 trames à partir de la trame 300, puis Up pendant 20 trames, et affiche toutes les 8 trames l'endroit où la première lettre est dessinée :

```sh
$ v32orun --bios $V32_BIOS --cart bin/move.v32 -f 400 -g -p "300:Right=1;330:Right=-1;330:Up=1;350:Up=-1" \
      | grep 'reg=72 ' | awk '{print $1,$6}' | awk 'NR%8==1' | head -14
F250 pt=(260,170)  F258 pt=(260,170)  F266 pt=(260,170)  F274 pt=(260,170)
F282 pt=(260,170)  F290 pt=(260,170)  F298 pt=(260,170)  F306 pt=(284,170)
F314 pt=(316,170)  F322 pt=(348,170)  F330 pt=(380,170)  F338 pt=(380,138)
F346 pt=(380,106)  F354 pt=(380,90)
```

Le texte reste en place jusqu'à la trame 300, se déplace vers la droite de 4 pixels par trame jusqu'à x = 380 (260 + 30 x 4), puis vers le haut de 4 pixels par trame jusqu'à y = 90 (170 - 20 x 4), et s'arrête là. La même exécution en images, après le déplacement vers la droite et à la fin :

![Le texte après le déplacement vers la droite : il s'est décalé de 120 pixels à droite du centre](images/ch03-move-right.png)

![Le texte après le déplacement vers le haut : il se trouve maintenant dans la partie supérieure droite de l'écran](images/ch03-move-moved.png)

> [!NOTE]
> Un script de captures d'écran avec `v32shot` doit d'abord connecter la manette : `0 connect 0 1` en première ligne, puis `300 press 0 right`. L'émulateur officiel et `v32orun -p` ont déjà la manette 0 connectée. La recette se trouve au [chapitre 17](17-debugging.fr.md).

## Et ensuite

Vous avez parcouru toute la boucle : source C, assembleur, programme, définition, cartouche, exécution ; d'abord à la main, puis avec la paperasse écrite pour vous, et vous avez regardé ce qu'est devenu votre programme.

- Pour comprendre chaque indication, le XML qu'écrit v32cc, les scripts de compilation, le jumeau optimisé, les organisations de projet, et pour écrire votre propre Makefile : [chapitre 4](04-the-build-pipeline.fr.md).
- Pour apprendre le langage tel que v32cc le propose sur une machine où chaque type occupe un mot : [chapitre 5](05-c-on-vircon32.fr.md).
- Pour comprendre la trame, `end_frame` et le budget de cycles : [chapitre 6](06-game-loop-and-timing.fr.md).

---

← [2. Installation](02-installing.fr.md) · [Index](README.fr.md) · [4. La chaîne de compilation](04-the-build-pipeline.fr.md) →
