[English](03-hello-world.md) | [Español](03-hello-world.es.md) | **Français**

# 3. Hello, world

Dans ce chapitre, vous construisez une cartouche qui affiche un message de bienvenue, et vous la construisez deux fois pour voir chaque étape une fois. D'abord **à la main** : traduire le C# en C, compiler le C, l'assembler, écrire vous-même la définition de la cartouche, empaqueter la cartouche et l'exécuter. Ensuite, vous laissez `v32csharp` s'occuper de la paperasse : la définition de la cartouche et un script de compilation sont tirés du code source. Après cela, vous lisez le C qu'a écrit v32csharp, et vous terminez par un second programme, une boucle de trames qui déplace un texte avec la croix directionnelle.

Il vous faut les outils du [chapitre 2](02-installing.fr.md), sa [liste de vérification](02-installing.fr.md#vérifiez-votre-installation) étant passée. Les sources terminées sont dans [examples/hello/](examples/hello/). Les commandes et leurs sorties sont réelles.

## Sommaire

- [Préparer un dossier](#préparer-un-dossier)
- [La plus petite cartouche](#la-plus-petite-cartouche)
- [La construire à la main](#la-construire-à-la-main)
  - [1. Traduire : du C# au C](#1-traduire--du-c-au-c)
  - [2. Compiler : du C à l'assembleur](#2-compiler--du-c-à-lassembleur)
  - [3. Assembler](#3-assembler)
  - [4. Décrire la cartouche](#4-décrire-la-cartouche)
  - [5. Empaqueter la cartouche](#5-empaqueter-la-cartouche)
  - [6. L'exécuter](#6-lexécuter)
- [Laisser v32csharp s'occuper de la paperasse](#laisser-v32csharp-soccuper-de-la-paperasse)
- [Lire le C](#lire-le-c)
- [Le faire bouger](#le-faire-bouger)
  - [Ce qu'est devenue la boucle de trames](#ce-quest-devenue-la-boucle-de-trames)
- [Et ensuite](#et-ensuite)

## Préparer un dossier

Tout se passe dans un seul dossier, avec la source dedans et tout ce que produisent les outils rangé dans deux dossiers à côté : **`obj/`** pour les sous-produits (le C, l'assembleur, le programme, la définition de la cartouche) et **`bin/`** pour la cartouche terminée. Nettoyer se résume alors à `rm -rf obj bin`.

```sh
cd examples/hello
mkdir -p obj bin
```

## La plus petite cartouche

Créez `hello.cs` (ou ouvrez [examples/hello/hello.cs](examples/hello/hello.cs)) :

```csharp
// hello.cs: text on the console's screen (chapter 3)
//   v32csharp hello.cs -o obj/hello.vbin --rom-xml=obj/hello.xml && ./Make.sh
#title "Hello, world"
using System;

static class Program
{
    static void Main()
    {
        string name = "Vircon32";
        Console.WriteLine($"Hello, {name}!");
        for (int i = 1; i <= 3; i++)
            Console.WriteLine($"{i} x 7 = {i * 7}");
    }
}
```

C'est du C# ordinaire, à une ligne près :

- `#title "Hello, world"` est une **ligne de cartouche**. Elle nomme la cartouche ; l'émulateur affiche ce nom, qui figure dans l'en-tête de la cartouche. Sans elle, la cartouche porte le nom du fichier.
- `static void Main()` dans une classe est le point de départ du programme. Les instructions de niveau supérieur ne sont pas prises en charge.
- `Console.WriteLine` écrit sur l'écran texte : 80 colonnes sur 24 lignes.

Changez le nom, ou la table qu'il affiche, et recompilez : le cycle se résume à cela.

Quand `Main` se termine, l'écran affiche « Press any key to continue » et le programme attend.

## La construire à la main

### 1. Traduire : du C# au C

```sh
$ v32csharp hello.cs -o obj/hello.c
$ wc -l obj/hello.c
255 obj/hello.c
```

`v32csharp` vérifie d'abord le programme. Si quelque chose ne va pas, il affiche `FICHIER:LIGNE: error: ...` et n'écrit rien ; sinon, il écrit un fichier C. La section [Lire le C](#lire-le-c), plus bas, regarde dedans.

### 2. Compiler : du C à l'assembleur

```sh
$ v32cc --hosted -I "$(v32csharp --print-runtime-dir)" obj/hello.c -o obj/hello.asm
```

`--hosted` lie la bibliothèque C de v32cc, dont l'environnement d'exécution a besoin. `-I` nomme le dossier qui contient `csrt.h` et `csrt.c`, l'environnement d'exécution (`v32csharp --print-runtime-dir` affiche celui qu'utilise v32csharp lui-même ; dans l'arbre des sources, c'est `lib/v32csharp`) : le fichier C inclut l'en-tête au début et le code à la fin, si bien que tout le programme forme une seule unité de traduction.

### 3. Assembler

```sh
$ v32as obj/hello.asm -o obj/hello.vbin
$ ls -l obj
-rw-r--r-- 1 root root 94242 Dec 24 17:51 hello.asm
-rw-r--r-- 1 root root  7489 Dec 24 17:51 hello.c
-rw-r--r-- 1 root root 34744 Dec 24 17:51 hello.vbin
```

34 Ko pour quelques lignes de texte ? Presque tout est l'environnement d'exécution et les parties de la bibliothèque qu'emporte tout programme : les objets et les chaînes, la mise en forme des nombres, l'écran texte, les messages des erreurs à l'exécution, la fin « Press any key ». C'est surtout un coût fixe, qui n'augmente pas à chaque ligne que vous écrivez.

Les étapes 1 à 3 ne font qu'une commande quand la sortie se termine par `.vbin` :

```sh
$ v32csharp hello.cs -o obj/hello.vbin
```

`v32csharp` exécute lui-même v32cc et v32as, avec le `-I` déjà rempli. C'est ainsi que vous ferez toujours ; le long chemin ne sert qu'à montrer ce qui se passe.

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

Les chemins de la définition sont relatifs au dossier de la définition elle-même : `hello.vbin` désigne ici `obj/hello.vbin`.

### 5. Empaqueter la cartouche

```sh
$ packrom obj/hello.xml -o bin/hello.v32
$ ls -l bin
-rw-r--r-- 1 root root 34872 Dec 24 17:51 hello.v32
```

La cartouche est le programme précédé d'un en-tête de 128 octets avec le titre et la version. `packrom` ne crée pas `bin/`, et c'est pourquoi vous l'avez créé au début.

### 6. L'exécuter

**Dans l'émulateur officiel.** Chargez `bin/hello.v32` avec *Cartridge, Load cartridge...* et allumez la console, ou indiquez-le sur la ligne de commande :

```sh
Vircon32 bin/hello.v32
```

Après le logo du BIOS, la cartouche démarre :

![Hello, Vircon32! et trois lignes de la table de 7 en gris, puis Press any key to continue en jaune, en haut à gauche d'un écran noir](images/ch03-hello.png)

**Dans v32sim**, sans fenêtre. `--console` affiche l'écran texte à la fin de l'exécution :

```sh
$ v32sim -r -q --max-frames=10 --console bin/hello.v32
Hello, Vircon32!
1 x 7 = 7
2 x 7 = 14
3 x 7 = 21
Press any key to continue
```

`-r` lance aussitôt, `-q` rend le simulateur silencieux, et `--max-frames=10` s'arrête après dix trames.

## Laisser v32csharp s'occuper de la paperasse

Écrire la définition à la main lasse vite, et un jeu nomme des textures et des sons qui doivent y figurer. Demandez-la avec `--rom-xml` :

```sh
$ rm -rf obj bin
$ v32csharp hello.cs -o obj/hello.vbin --rom-xml=obj/hello.xml
$ ls . obj
.:
Make.bat  Make.sh  hello.cs  move.cs  obj

obj:
hello.asm  hello.vbin  hello.xml  helloOpt.xml
```

Trois choses sont apparues :

- **`obj/hello.xml`**, la définition que vous avez écrite à la main à l'étape 4, écrite par v32cc d'après ce que dit le programme : son `#title`, sa `#version` (1.0 en son absence) et les fichiers que nomment ses lignes `#texture`, `#sound` et `#tone`.
- **`obj/helloOpt.xml`**, la même chose pour le jumeau optimisé que construit le script quand `v32opt` est installé.
- **`Make.sh`** et **`Make.bat`**, des scripts de compilation pour Linux et macOS et pour Windows. Ils exécutent toutes les étapes, du C# à la cartouche :

```sh
$ ./Make.sh

Translate and compile the C# code
--------------------------

Assemble the ASM code
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
$ ls bin
hello.v32  helloOpt.v32
```

```bat
Make.bat
```

Désormais le cycle est : modifier le `.cs`, lancer `./Make.sh`, exécuter la cartouche. Ne relancez la ligne `v32csharp ... --rom-xml` que lorsque le programme se met à nommer de nouveaux fichiers ou a un nouveau fichier source, ou quand vous voulez d'autres options, puisque le script est écrit d'après cela. Le [chapitre 4](04-the-build-pipeline.fr.md) lit le script partie par partie.

## Lire le C

Vous n'avez jamais besoin de lire le C qu'écrit v32csharp, mais le faire une fois ôte tout mystère à l'affaire. Voici `obj/hello.c`, fortement raccourci, et sans les marques `#line` qui font pointer les messages de v32cc vers `hello.cs` (`--no-line-markers` les omet) :

```c
/* Generated by v32csharp 20270101-release from hello.cs. */
#title "Hello, world"
#define CS_ALLOC_MALLOC 1
#define CS_KBD_PORT 2
#include "csrt.h"

/* types */
struct System_Object_desc { cs_type t; void *s[3]; };
...
static void Program_Main(void)
{
    cs_string * l_name = (&cs_lit0);
    cs_con_wsl(({ cs_sb t1; cs_sb_begin(&t1, 1); cs_sb_str(&t1, (&cs_lit1), 0); cs_sb_str(&t1, l_name, 0); cs_sb_str(&t1, (&cs_lit2), 0); cs_sb_end(&t1); }));
    {
        int l_i = 1;
        for (; (l_i <= 3); ++l_i) {
            cs_con_wsl(({ cs_sb t3; cs_sb_begin(&t3, 1); cs_sb_int(&t3, l_i, 0, 0); cs_sb_str(&t3, (&cs_lit3), 0); cs_sb_int(&t3, (l_i * 7), 0, 0); cs_sb_end(&t3); }));
        }
    }
}
...
int main(void)
{
    cs_init();
    System_String_sinit();
    Program_Main();
    cs_end();
    return 0;
}

#include "csrt.c"
```

- `#title` est la façon qu'a v32cc lui-même de nommer une cartouche ; v32cc le recopie dans la définition.
- La plus grande partie du fichier, omise ici, déclare les types de la bibliothèque que le programme peut atteindre.
- `Program.Main` est devenu la fonction C `Program_Main` : nom de la classe, tiret bas, nom de la méthode. Vous verrez ces noms dans le débogueur de v32sim et dans les profils.
- `string name = "Vircon32";` est devenu un pointeur vers une chaîne constante qui fait partie du programme : elle ne coûte rien à l'exécution.
- Chaque chaîne interpolée est construite morceau par morceau par un constructeur de chaînes (`cs_sb`), et `cs_con_wsl` écrit le résultat comme une ligne.
- Le `main` du C prépare l'environnement d'exécution, exécute les initialisateurs statiques, appelle votre `Main`, et se termine par `cs_end()`, qui affiche « Press any key to continue ».

## Le faire bouger

Un programme qui affiche puis s'arrête est un bon début. Un jeu est une boucle qui dessine une nouvelle image à chaque trame. En voici un petit : un texte que la croix directionnelle de la manette 1 déplace sur l'écran ([examples/hello/move.cs](examples/hello/move.cs)) :

```csharp
// move.cs: text that the d-pad moves, drawn afresh every frame (chapter 3)
//   v32csharp move.cs -o obj/move.vbin --rom-xml=obj/move.xml && ./Make.sh
#title "Hello, mover"
using System;
using Vircon32;

static class Program
{
    const int Speed = 4;                    // pixels per frame
    const string Message = "HELLO, WORLD";

    static void Main()
    {
        int x = 260, y = 170;
        while (true)
        {
            if (Gamepad.IsHeld(Button.Left)) x -= Speed;
            if (Gamepad.IsHeld(Button.Right)) x += Speed;
            if (Gamepad.IsHeld(Button.Up)) y -= Speed;
            if (Gamepad.IsHeld(Button.Down)) y += Speed;

            // a letter of the console's font is 10 x 20 pixels
            x = Math.Clamp(x, 0, Video.ScreenWidth - Message.Length * 10);
            y = Math.Clamp(y, 0, Video.ScreenHeight - 20);

            Video.ClearScreen(Color.Black);
            Video.Print(x, y, Message);
            Time.EndFrame();                // show the picture, wait for the next frame
        }
    }
}
```

L'espace de noms `Vircon32`, c'est la console :

| | |
|---|---|
| `Gamepad.IsHeld(button)` | vrai tant qu'un bouton de la manette est enfoncé ([chapitre 10](10-input.fr.md)) |
| `Video.ClearScreen(color)` | remplit l'écran d'une seule couleur |
| `Video.Print(x, y, text)` | écrit un texte à une position en pixels avec la police propre à la console, 10 x 20 pixels par lettre ([chapitre 9](09-graphics.fr.md)) |
| `Time.EndFrame()` | montre l'image dessinée jusque-là et attend la trame suivante, un soixantième de seconde plus tard |

La boucle ne se termine jamais, le programme n'atteint donc jamais « Press any key ». À chaque trame, il lit la manette, déplace la position, efface l'écran et dessine le texte au nouvel endroit. Maintenir la croix le déplace de quatre pixels par trame, soit 240 pixels par seconde.

Compilez-le de la même façon :

```sh
$ v32csharp move.cs -o obj/move.vbin --rom-xml=obj/move.xml && ./Make.sh
```

(La ligne `v32csharp` a réécrit `Make.sh` pour `move.cs` : les scripts compilent le programme pour lequel ils ont été écrits en dernier.) Dans v32sim, un scénario de boutons remplace vos mains. `--input='RIGHT@1-25'` maintient RIGHT de la trame 1 à la trame 25, et `--screenshot-at` enregistre une image :

```sh
$ v32sim -r -q --max-frames=40 --input='RIGHT@1-25' --screenshot-at=30 --screenshot-file=move.png bin/move.v32
```

![HELLO, WORLD en blanc, à droite du milieu d'un écran noir](images/ch03-move.png)

### Ce qu'est devenue la boucle de trames

Le C de la boucle est celui que vous auriez écrit en C :

```c
static void Program_Main(void)
{
    int l_x = 260;
    int l_y = 170;
    while (1) {
        if (cs_pad_held(0)) {
            (l_x = (l_x - 4));
        }
        ...
        (l_x = System_Math_Clamp(l_x, 0, (640 - (cs_str_len((&cs_lit0)) * 10))));
        (l_y = System_Math_Clamp(l_y, 0, 340));
        clear_screen((-16777216));
        cs_video_print(l_x, l_y, (&cs_lit0));
        cs_end_frame();
    }
}
```

`Speed` et `Video.ScreenWidth` sont des constantes : leurs nombres sont écrits en place. `Button.Left` vaut 0. `Math.Clamp` est une méthode de la bibliothèque, traduite comme les vôtres. `Video.ClearScreen` est le `clear_screen` de v32cc, appelé directement, et `Color.Black` est le nombre qu'attend le GPU.

## Et ensuite

- Le [chapitre 4](04-the-build-pipeline.fr.md) démonte la compilation : les lignes de cartouche, la définition, les scripts, les textures et les sons.
- Ou passez au [chapitre 8](08-game-loop-and-scenes.fr.md) pour la boucle de trames, puis au [chapitre 12](12-tutorial-pong.fr.md) pour un jeu entier.

---

← [2. Installation](02-installing.fr.md) · [Index](README.fr.md) · [4. La chaîne de compilation](04-the-build-pipeline.fr.md) →
