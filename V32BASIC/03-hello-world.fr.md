[English](03-hello-world.md) | [Español](03-hello-world.es.md) | **Français**

# 3. Hello, world

Dans ce chapitre, vous construisez une cartouche qui affiche « Hello, world! », et vous la construisez deux fois pour voir chaque étape une fois. D'abord **à la main** : traduire le BASIC en C, compiler le C, l'assembler, écrire vous-même la définition de la cartouche, empaqueter la cartouche et la lancer. Ensuite, vous laissez `V32BASIC` s'occuper de la paperasse : la définition de la cartouche et un script de compilation sont tirés du source. Après cela, vous lisez le C qu'a écrit V32BASIC, et vous terminez par un second programme, une boucle de trames qui déplace du texte avec la croix directionnelle.

Il vous faut les outils du [chapitre 2](02-installing.fr.md), avec sa [liste de vérification](02-installing.fr.md#vérifiez-votre-installation) validée. Les sources finies se trouvent dans [examples/hello/](examples/hello/). Les commandes et leur sortie sont réelles ; les chemins absolus sont abrégés en `.../`.

## Sommaire

- [Préparer un dossier](#préparer-un-dossier)
- [La plus petite cartouche](#la-plus-petite-cartouche)
- [La construire à la main](#la-construire-à-la-main)
  - [1. Traduire : du BASIC au C](#1-traduire--du-basic-au-c)
  - [2. Compiler : du C à l'assembleur](#2-compiler--du-c-à-lassembleur)
  - [3. Assembler](#3-assembler)
  - [4. Décrire la cartouche](#4-décrire-la-cartouche)
  - [5. Empaqueter la cartouche](#5-empaqueter-la-cartouche)
  - [6. La lancer](#6-la-lancer)
- [Laisser V32BASIC s'occuper de la paperasse](#laisser-v32basic-soccuper-de-la-paperasse)
- [Lire le C](#lire-le-c)
- [Le faire bouger](#le-faire-bouger)
  - [Ce qu'est devenue la boucle de trames](#ce-quest-devenue-la-boucle-de-trames)
- [Et ensuite](#et-ensuite)

## Préparer un dossier

Tout se passe dans un seul dossier, qui contient le source, et tout ce que produisent les outils est rangé dans deux dossiers à côté : **`obj/`** pour les sous-produits (le C, l'assembleur, le programme, la définition de la cartouche) et **`bin/`** pour la cartouche finie. Faire le ménage revient alors à `rm -rf obj bin`.

```sh
cd examples/hello
mkdir -p obj bin
```

## La plus petite cartouche

Créez `hello.bas` (ou ouvrez [examples/hello/hello.bas](examples/hello/hello.bas)) :

```basic
' hello.bas -- la plus petite cartouche V32BASIC (chapitre 3) : une ligne de texte.
'$TITLE: 'Hello, world'
PRINT "Hello, world!"
```

Trois lignes, dont une seule fait quelque chose :

- `'` commence un commentaire, comme en QBasic.
- `'$TITLE: 'Hello, world'` est une **métacommande** : un commentaire que lit le traducteur. Elle donne son nom à la cartouche ; l'émulateur affiche ce nom, et il figure dans l'en-tête de la cartouche. Sans elle, la cartouche porte le nom du fichier.
- `PRINT` écrit sur l'écran texte : 80 colonnes sur 24 lignes de caractères de 8 x 15 pixels.

Une fois la dernière ligne exécutée, le programme se termine, comme le ferait `END` : l'écran affiche « Press any key to continue », et une touche (ou START sur la manette 1) relance la cartouche.

## La construire à la main

### 1. Traduire : du BASIC au C

```sh
$ V32BASIC hello.bas -o obj/hello.c
$ wc -l obj/hello.c
28 obj/hello.c
```

`V32BASIC` vérifie d'abord tout le programme. Si quelque chose ne va pas, il affiche `FILE:LINE: error: ...` et n'écrit rien ; sinon, il écrit un fichier C. La section [Lire le C](#lire-le-c) ci-dessous regarde ce qu'il contient.

### 2. Compiler : du C à l'assembleur

```sh
$ v32cc --hosted -I "$(V32BASIC --print-runtime-dir)" obj/hello.c -o obj/hello.asm
```

`--hosted` lie la bibliothèque C de v32cc, dont l'environnement d'exécution a besoin. `-I` désigne le dossier qui contient `basrt.h` et `basrt.c`, l'environnement d'exécution BASIC (`V32BASIC --print-runtime-dir` affiche celui qu'utilise V32BASIC lui-même ; dans l'arborescence des sources, c'est `lib/V32BASIC`) : le fichier C inclut l'en-tête au début et le code à la fin, si bien que toute la cartouche forme une seule unité de traduction.

### 3. Assembler

```sh
$ v32as obj/hello.asm -o obj/hello.vbin
$ ls -l obj
-rw-r--r-- 1 root root 45409 Dec 13 20:36 hello.asm
-rw-r--r-- 1 root root   513 Dec 13 20:36 hello.c
-rw-r--r-- 1 root root 14216 Dec 13 20:36 hello.vbin
```

14 Ko pour un seul `PRINT` ? Presque tout est l'environnement d'exécution : l'écran texte, la mise en forme des nombres, `INPUT`, la fin « Press any key ». Un programme qui utilise moins de BASIC embarque moins de la bibliothèque C, mais l'écran texte est toujours là. C'est un coût fixe : le Pong de 500 lignes du [chapitre 10](10-tutorial-pong.fr.md) fait 64 Ko.

Les étapes 1 à 3 tiennent en une seule commande quand la sortie se termine par `.vbin` :

```sh
$ V32BASIC hello.bas -o obj/hello.vbin
```

`V32BASIC` lance lui-même v32cc et v32as, avec le `-I` déjà renseigné. C'est ainsi que vous procéderez toujours ; le chemin long ne sert qu'à montrer ce qui se passe.

### 4. Décrire la cartouche

`packrom` empaquette une cartouche à partir d'une définition en XML. Créez `obj/hello.xml` :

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

Les chemins de la définition sont relatifs au dossier de la définition elle-même : `hello.vbin` désigne donc ici `obj/hello.vbin`.

### 5. Empaqueter la cartouche

```sh
$ packrom obj/hello.xml -o bin/hello.v32
$ ls -l bin
-rw-r--r-- 1 root root 14344 Dec 13 20:34 hello.v32
```

La cartouche est le programme plus un en-tête de 128 octets contenant le titre et la version. `packrom` ne crée pas `bin/`, c'est pourquoi vous l'avez créé au début.

### 6. La lancer

**Dans l'émulateur officiel.** Chargez `bin/hello.v32` avec *Cartridge, Load cartridge...* et allumez la console, ou donnez la cartouche sur la ligne de commande :

```sh
Vircon32 bin/hello.v32
```

Après le logo du BIOS, la cartouche démarre :

![Hello, world! en gris, et Press any key to continue en jaune, en haut à gauche d'un écran noir](images/ch03-hello.png)

**Dans v32sim**, sans fenêtre. `--console` affiche l'écran texte à la fin de l'exécution :

```sh
$ v32sim -r -q --max-frames=10 --console bin/hello.v32
Hello, world!
Press any key to continue
```

`-r` lance l'exécution immédiatement, `-q` rend le simulateur silencieux, et `--max-frames=10` l'arrête au bout de dix trames. Cette série utilise v32sim pour vérifier chaque exemple ; le [chapitre 6](06-game-loop-and-timing.fr.md#mesurer) y ajoute ses statistiques de trames et ses captures d'écran.

## Laisser V32BASIC s'occuper de la paperasse

Écrire la définition à la main devient vite lassant, et un jeu nomme des textures et des sons qui doivent y être listés. Demandez-la avec `--rom-xml` :

```sh
$ rm -rf obj bin
$ V32BASIC hello.bas -o obj/hello.vbin --rom-xml=obj/hello.xml
$ ls . obj
Make.bat  Make.sh  hello.bas  move.bas  obj

obj:
hello.asm  hello.vbin  hello.xml  helloOpt.xml
```

Trois choses sont apparues :

- **`obj/hello.xml`**, la définition que vous avez écrite à la main à l'étape 4, écrite par v32cc à partir de ce que dit le programme : son `'$TITLE`, son `'$VERSION` (1.0 s'il n'y en a pas), et les fichiers que nomment ses `TEXTURE` et `SOUNDFILE`.
- **`obj/helloOpt.xml`**, la même pour la jumelle optimisée que produit le script de compilation quand `v32opt` est installé.
- **`Make.sh`** et **`Make.bat`**, des scripts de compilation pour Linux et macOS et pour Windows. Ils exécutent toutes les étapes, du BASIC jusqu'à la cartouche :

```sh
$ ./Make.sh
note: v32opt not used -- skipping the optimized (Opt) build

Translate and compile the BASIC code
--------------------------

Assemble the ASM code
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
$ ls bin
hello.v32
```

```bat
Make.bat
```

Désormais, le cycle est le suivant : modifier le `.bas`, lancer `./Make.sh`, lancer la cartouche. Ne relancez la ligne `V32BASIC ... --rom-xml` que lorsque le programme se met à nommer de nouveaux fichiers, puisque le script est écrit à partir de ce que nomme le programme. Le [chapitre 4](04-the-build-pipeline.fr.md) lit le script ligne par ligne.

## Lire le C

Vous n'avez jamais besoin de lire le C qu'écrit V32BASIC, mais le faire une fois dissipe tout le mystère. Voici `obj/hello.c`, sans les marqueurs `#line` qui renvoient les messages de v32cc vers `hello.bas` :

```c
/* Generated by V32BASIC 20270101-release from hello.bas. Build with v32cc --hosted. */
#define BAS_TMP_WORDS 16384
#define BAS_GOSUB_DEPTH 64
#title "Hello, world"
#include "basrt.h"

static const bas_datum bas_data_table[] = {
    {0, "", 0}
};
static const int bas_data_count = 0;

int main(void)
{
    int _tm = 0;
    bas_init(1);
    bas_ps(BAS_LIT(13, "Hello, world!"));
    bas_pnl();
    goto proc_exit;
proc_exit:
    bas_end();
    return 0;
}

#include "basrt.c"
```

- `#title` est la manière propre à v32cc de nommer une cartouche : la métacommande `'$TITLE` est devenue cela, et v32cc la recopie dans la définition.
- `BAS_TMP_WORDS` et `BAS_GOSUB_DEPTH` sont les tailles de l'espace de travail des chaînes et de la pile de `GOSUB`, réglées par les options du même nom ([chapitre 5](05-basic-on-vircon32.fr.md#des-chaînes-sans-ramasse-miettes)).
- `bas_data_table` est l'endroit où vont les instructions `DATA` ; ce programme n'en a aucune.
- `PRINT "Hello, world!"` est devenu deux appels : afficher une chaîne (`bas_ps`), puis terminer la ligne (`bas_pnl`), parce que le `PRINT` ne se termine pas par `;`. `BAS_LIT(13, ...)` est une constante chaîne qui connaît sa longueur : elle ne coûte donc aucune mémoire à l'exécution.
- Le code de niveau module est `main`. Il se termine par `bas_end()`, qui affiche « Press any key to continue » et attend.

## Le faire bouger

Un programme qui affiche puis se termine est un programme QBasic. Un jeu est une boucle qui dessine une nouvelle image à chaque trame. Voici la plus petite : un texte que la croix directionnelle de la manette 1 déplace sur l'écran ([examples/hello/move.bas](examples/hello/move.bas)) :

```basic
' move.bas -- chapitre 3 : un texte que la croix de la manette 1 déplace, redessiné à chaque trame.
'$TITLE: 'Hello, mover'
'$VERSION: '1.0'
CONST SPEED = 4                     ' pixels par trame
CONST MAXX = 520, MAXY = 340        ' 640 - 12 lettres de 10 pixels ; 360 - une ligne de 20 pixels
x = 260: y = 170
DO
    IF PAD(0) THEN x = x - SPEED    ' PAD(bouton) vaut -1 tant que le bouton est maintenu : 0 gauche, 1 droite,
    IF PAD(1) THEN x = x + SPEED    ' 2 haut, 3 bas
    IF PAD(2) THEN y = y - SPEED
    IF PAD(3) THEN y = y + SPEED
    IF x < 0 THEN x = 0
    IF x > MAXX THEN x = MAXX
    IF y < 0 THEN y = 0
    IF y > MAXY THEN y = MAXY
    CLS
    DRAWTEXT (x, y), "HELLO, WORLD"
    VSYNC                           ' afficher cette trame et attendre la suivante
LOOP
```

Quatre mots propres à la console sont nouveaux :

| | |
|---|---|
| `PAD(button)` | -1 (vrai) tant qu'un bouton de la manette 1 est maintenu, sinon 0. Les boutons sont numérotés 0 gauche, 1 droite, 2 haut, 3 bas, puis A, B, X, Y, L, R et START ([chapitre 8](08-input.fr.md)). |
| `CLS` | efface l'écran, ici en noir |
| `DRAWTEXT (x, y), t$` | écrit du texte à une position en pixels avec la police de la console, 10 x 20 pixels par lettre ([chapitre 7](07-graphics.fr.md#texte)) |
| `VSYNC` | affiche l'image dessinée jusque-là et attend la trame suivante, un soixantième de seconde plus tard |

La boucle ne se termine jamais, donc le programme n'atteint jamais « Press any key ». À chaque trame, il lit la manette, modifie la position, efface l'écran et dessine le texte au nouvel emplacement. Maintenir la croix le déplace de quatre pixels par trame, soit 240 pixels par seconde.

Compilez-le de la même manière :

```sh
$ V32BASIC move.bas -o obj/move.vbin --rom-xml=obj/move.xml && ./Make.sh
```

(La ligne `V32BASIC` a réécrit `Make.sh` pour `move.bas` : les scripts construisent le programme pour lequel ils ont été écrits en dernier.) Dans v32sim, un script de boutons remplace vos mains. `--input='RIGHT@1-25'` maintient RIGHT de la trame 1 à la trame 25, et `--screenshot-at` enregistre une image :

```sh
$ v32sim -r -q --max-frames=40 --input='RIGHT@1-25' --screenshot-at=30 --screenshot-file=move.png bin/move.v32
```

![HELLO, WORLD en blanc, à droite du centre d'un écran noir](images/ch03-move.png)

### Ce qu'est devenue la boucle de trames

Le C de la boucle (obtenu avec `V32BASIC --no-line-markers move.bas -o obj/move.c`) est ce que vous auriez écrit en C :

```c
    gX_s = 260.0;
    gY_s = 170.0;
    for (;;) {
        if (bas_pad(0, 0)) {
            gX_s = (gX_s - ((float)((4))));
        }
        ...
        bas_cls();
        bas_drawtext(gX_s, gY_s, BAS_LIT(12, "HELLO, WORLD"), 0, 1, 0, 0);
        bas_vsync();
    }
```

`x` est devenu une variable C globale `gX_s`. Le `_s` signifie SINGLE : en BASIC, un nom sans suffixe de type est un flottant 32 bits, comme en QBasic. Les positions en pixels sont des nombres entiers, et l'arithmétique entière est moins coûteuse sur ce CPU : les jeux placent donc `DEFINT A-Z` en tête, ce qui fait de tout nom sans suffixe un INTEGER. Le [chapitre 5](05-basic-on-vircon32.fr.md) explique les types.

## Et ensuite

- Le [chapitre 4](04-the-build-pipeline.fr.md) démonte la compilation : métacommandes, définition, scripts, textures et sons.
- Ou passez directement au [chapitre 6](06-game-loop-and-timing.fr.md) pour la boucle de trames, puis au [chapitre 10](10-tutorial-pong.fr.md) pour un jeu complet.

---

← [2. Installation](02-installing.fr.md) · [Index](README.fr.md) · [4. La chaîne de compilation](04-the-build-pipeline.fr.md) →
