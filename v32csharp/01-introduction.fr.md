[English](01-introduction.md) | [Español](01-introduction.es.md) | **Français**

# 1. Introduction

Ce chapitre présente ce que vous allez utiliser : la console Vircon32, le traducteur v32csharp et la chaîne d'outils qui transforme un fichier `.cs` en cartouche. Il n'y a rien à taper ici ; le [chapitre 2](02-installing.fr.md) installe les outils et le [chapitre 3](03-hello-world.fr.md) construit la première cartouche.

## Sommaire

- [Ce qu'est Vircon32](#ce-quest-vircon32)
- [Ce qu'est v32csharp](#ce-quest-v32csharp)
- [D'un fichier .cs à une cartouche](#dun-fichier-cs-à-une-cartouche)
- [Pourquoi traduire le C# en C](#pourquoi-traduire-le-c-en-c)
- [Ce qui diffère de .NET](#ce-qui-diffère-de-net)
- [Le modèle mental d'une cartouche](#le-modèle-mental-dune-cartouche)
- [Les rouages](#les-rouages)
- [Ce que v32csharp ne fait pas](#ce-que-v32csharp-ne-fait-pas)

## Ce qu'est Vircon32

Vircon32 est une console de jeux 32 bits qui n'existe que sous la forme d'une spécification et d'un émulateur. Elle a été conçue pour être assez simple pour qu'on la comprenne entièrement : un CPU, un GPU qui dessine des rectangles de textures, une puce sonore qui joue des échantillons, quatre manettes et une carte mémoire.

| Élément | Ce qu'il offre à un programme |
|---|---|
| CPU | 15 millions d'instructions par seconde, des mots de 32 bits (les adresses mémoire comptent des mots, pas des octets), des entiers et des flottants de 32 bits |
| Écran | 640 x 360 pixels, redessiné 60 fois par seconde |
| GPU | dessine des régions de textures (jusqu'à 256 textures de 1024 x 1024 dans une cartouche), mises à l'échelle, tournées et mélangées ; il a un budget de pixels par trame |
| SPU | 16 canaux qui jouent les sons de la cartouche (jusqu'à 1024), chacun avec son volume, sa vitesse et sa boucle |
| Manettes | quatre ports, chacun avec une croix directionnelle, A, B, X, Y, L, R et START |
| Carte mémoire | 256K mots qui conservent les sauvegardes d'un jeu d'une exécution à l'autre |
| Cartouche | un fichier `.v32` : le programme, ses textures et ses sons |

Une trame dure 1/60 de seconde. Pendant ce temps, le CPU peut effectuer environ 250 000 cycles de travail, ce qui est largement suffisant pour un jeu en 2D si le programme ne les gaspille pas. Le [chapitre 8](08-game-loop-and-scenes.fr.md) le mesure.

Il n'y a pas de système d'exploitation, et il n'y a pas de .NET sur la console. Une cartouche contient votre programme et le peu qu'il lui faut pour fonctionner, et rien d'autre.

## Ce qu'est v32csharp

**v32csharp** est un traducteur pour une grande partie de C#. Il lit vos fichiers `.cs` et écrit du C. Voici le genre de C# qu'il accepte :

```csharp
#title "Names"
using System;
using System.Collections.Generic;

static class Program
{
    static void Main()
    {
        var names = new List<string> { "Ann", "Bo" };
        foreach (var n in names)
            Console.WriteLine($"Hello, {n}!");
    }
}
```

Les classes à héritage simple, les interfaces, les structures, les énumérations, les propriétés, les génériques, les délégués et les lambdas, les événements, les itérateurs, les expressions switch et les motifs, l'interpolation de chaînes, ainsi que `List`, `Dictionary`, `Queue`, `Stack` et `StringBuilder` fonctionnent comme vous les connaissez. L'espace de noms `Vircon32` donne accès à la console : les textures, les manettes, les sons, la musique, l'horloge des trames et la carte mémoire.

La ligne `#title` n'est pas du C# standard. C'est une **ligne de cartouche**, qui indique à la compilation comment nommer la cartouche ; le [chapitre 4](04-the-build-pipeline.fr.md) les énumère toutes.

## D'un fichier .cs à une cartouche

v32csharp ne produit pas lui-même de code machine. Il traduit le C# en C, et confie le C à **v32cc**, le compilateur C des v32tools. Une seule commande exécute toute la chaîne jusqu'au fichier du programme :

```mermaid
flowchart LR
    cs[game.cs] -->|v32csharp| c[game.c]
    c -->|v32cc --hosted| asm[game.asm]
    asm -->|v32as| vbin[game.vbin]
    png[sheet.png] -->|png2vircon| vtex[sheet.vtex]
    wav[laser.wav] -->|wav2vircon| vsnd[laser.vsnd]
    vbin --> pack[packrom]
    vtex --> pack
    vsnd --> pack
    xml[game.xml] --> pack
    pack --> v32[game.v32]
```

| Étape | Outil | Entrée | Sortie |
|---|---|---|---|
| 1 | `v32csharp` | les fichiers C# | un fichier C : votre programme et la bibliothèque qu'il utilise, puis l'environnement d'exécution (`csrt.c`) inclus à la fin |
| 2 | `v32cc --hosted` | le C | de l'assembleur Vircon32, lié à la bibliothèque C de v32cc (`malloc`, la carte mémoire) |
| 3 | `v32as` | l'assembleur | le binaire du programme, `.vbin` |
| 4 | `png2vircon`, `wav2vircon` | les fichiers PNG et WAV que nomme le programme | textures et sons |
| 5 | `packrom` | la définition de la cartouche (`.xml`) et les fichiers ci-dessus | la cartouche, `.v32` |

Avec `-o game.vbin`, `v32csharp` exécute lui-même les étapes 1 à 3. Avec `--rom-xml=game.xml`, il fait en outre écrire par v32cc la définition de la cartouche pour l'étape 5, et il écrit un `Make.sh` et un `Make.bat` qui exécutent toutes les étapes. Le [chapitre 3](03-hello-world.fr.md) fait une fois chaque étape à la main, et le [chapitre 4](04-the-build-pipeline.fr.md) explique les scripts.

## Pourquoi traduire le C# en C

.NET exécute le C# sur une machine virtuelle qui compile pendant que le programme tourne, charge les types à mesure qu'ils sont nécessaires et ramasse les miettes quand elle le décide. Rien de tout cela ne convient à une console avec 16 Mo de RAM et sans système d'exploitation. v32csharp décide au contraire tout ce qu'il peut avant que la cartouche soit construite : la disposition de chaque objet, la table de chaque méthode virtuelle, une copie de chaque type générique pour chaque type avec lequel on l'utilise. Il reste du C ordinaire, que v32cc compile en un assembleur du même genre que celui d'un programme C écrit à la main.

Cela signifie aussi que vous disposez du débogage de la chaîne C : avec `-g`, le simulateur `v32sim` indique les adresses sous la forme `game.cs:LIGNE`.

## Ce qui diffère de .NET

Le langage est le C#, mais la machine en dessous n'est pas un PC. Voici les différences que vous rencontrerez en premier :

| Domaine | Sur Vircon32 | Chapitre |
|---|---|---|
| Nombres | chaque valeur est un mot de 32 bits ; `double` est la même chose que `float` ; `long` occupe deux mots ; il n'y a pas de `decimal` | [5](05-csharp-on-vircon32.fr.md) |
| Mémoire | rien n'est ramassé sauf si vous compilez avec `--alloc=gc` ; par défaut, vous libérez avec `v32.Delete` | [7](07-memory.fr.md) |
| Exceptions | désactivées sauf si vous compilez avec `--exceptions` ; un `throw` arrête alors le programme avec son message | [15](15-saves-and-errors.fr.md) |
| Temps | un jeu est une boucle qui appelle `Time.EndFrame()` 60 fois par seconde | [8](08-game-loop-and-scenes.fr.md) |
| Écran et entrées | `Video`, `Gamepad`, `Audio` et `MemoryCard` tiennent la place d'un moteur ou d'une bibliothèque d'interface | [9](09-graphics.fr.md) à [11](11-sound.fr.md), [15](15-saves-and-errors.fr.md) |
| Console | `Console.Write` dessine sur un écran texte de 80 x 24 ; `Console.ReadLine` lit un clavier v32kbd | [10](10-input.fr.md) |

## Le modèle mental d'une cartouche

Un programme à fenêtre dessine quand quelque chose change, et le système conserve l'image. Un jeu de console fonctionne à l'inverse : **à chaque trame, il efface l'écran et redessine toute l'image**, puis attend la trame suivante. Si vous avez écrit `Update` et `Draw` avec MonoGame, c'est la même idée, sauf que la boucle, c'est à vous de l'écrire :

```csharp
while (true)
{
    // update: read the gamepads, move things, decide what happened
    // draw: clear the screen, then everything on it, back to front
    Time.EndFrame();            // show the picture and wait for the next frame
}
```

`Time.EndFrame()` est le battement de cœur. Tout ce que fait un jeu se passe entre deux d'entre eux, en un soixantième de seconde. Les programmes texte ordinaires fonctionnent aussi, sans boucle de votre part : quand `Main` se termine, un programme qui a utilisé `Console` affiche « Press any key to continue » et attend.

## Les rouages

| Fichier | Qui l'écrit | Ce que c'est |
|---|---|---|
| `*.cs` | vous | le programme ; un ou plusieurs fichiers |
| `assets/*.png`, `assets/*.wav` | vous ou un script | les images et les sons, nommés dans le programme par des lignes `#texture` et `#sound` |
| `obj/game.c` | `v32csharp` | la traduction en C (conservée avec `-o game.c` ou `--keep-c`) |
| `obj/game.asm` | `v32cc` | l'assembleur |
| `obj/game.vbin` | `v32as` | le binaire du programme |
| `obj/game.xml` | `v32cc`, à la demande de `--rom-xml` | la définition de la cartouche pour `packrom` |
| `Make.sh`, `Make.bat` | `v32csharp`, avec `--rom-xml` | les scripts de compilation |
| `bin/game.v32` | `packrom` | la cartouche |

L'environnement d'exécution (`csrt.h`, `csrt.c`) et la bibliothèque (`System.cs`, `Collections.cs`, `Vircon32.cs`) sont livrés avec v32csharp, dans `lib/v32csharp/` dans les sources et dans `include/v32csharp/` dans un zip de version. La bibliothèque est écrite en C#, et v32csharp la lit avec chaque programme.

## Ce que v32csharp ne fait pas

v32csharp accepte un sous-ensemble de C#. Voici ce qui est laissé de côté, et v32csharp le nomme quand il le rencontre :

- LINQ et les expressions de requête
- `async`, `await` et les threads
- la réflexion (sauf `GetType().Name` et `typeof(T).Name`) et `dynamic`
- les types valeur nullables (`int?`), les tuples, les records, les fonctions locales
- les instructions de niveau supérieur : votre code va dans `static void Main()`, dans une classe
- le code `unsafe` et les pointeurs, `decimal`, les finaliseurs, les méthodes d'interface par défaut

Le [chapitre 5](05-csharp-on-vircon32.fr.md) dit quoi écrire à la place.

v32csharp est aussi moins strict que le compilateur C#. Entre autres, il ne fait pas respecter `private`, `protected`, `private set` ni `readonly`, et il accepte une variable locale lue avant d'être affectée. .NET refuserait chacun de ces cas ; ici ils se compilent, et le dernier vous donne une valeur dépourvue de sens à l'exécution.

---

← [Index](README.fr.md) · [2. Installation](02-installing.fr.md) →
