[English](01-introduction.md) | [Español](01-introduction.es.md) | **Français**

# 1. Introduction

Ce chapitre présente ce que vous allez utiliser : la console Vircon32, le langage V32BASIC, et la chaîne d'outils qui transforme un fichier `.bas` en cartouche. Rien n'est à taper ici ; le [chapitre 2](02-installing.fr.md) installe les outils et le [chapitre 3](03-hello-world.fr.md) construit la première cartouche.

## Sommaire

- [Ce qu'est Vircon32](#ce-quest-vircon32)
- [Ce qu'est V32BASIC](#ce-quest-v32basic)
- [D'un fichier .bas à une cartouche](#dun-fichier-bas-à-une-cartouche)
- [Pourquoi traduire le BASIC en C](#pourquoi-traduire-le-basic-en-c)
- [Ce que V32BASIC ajoute à QBasic](#ce-que-v32basic-ajoute-à-qbasic)
- [Le modèle mental d'une cartouche](#le-modèle-mental-dune-cartouche)
- [Les rouages](#les-rouages)
- [Ce que V32BASIC ne fait pas (encore)](#ce-que-v32basic-ne-fait-pas-encore)

## Ce qu'est Vircon32

Vircon32 est une console de jeux 32 bits qui n'existe que sous la forme d'une spécification et d'un émulateur. Elle a été conçue pour être assez simple pour qu'on la comprenne entièrement : un CPU, un GPU qui dessine des rectangles de textures, une puce sonore qui joue des échantillons, quatre manettes et une carte mémoire.

| Composant | Ce qu'il offre à un programme |
|---|---|
| CPU | 15 millions d'instructions par seconde, des mots de 32 bits (les adresses mémoire comptent des mots, pas des octets), entiers et flottants 32 bits |
| Écran | 640 x 360 pixels, redessiné 60 fois par seconde |
| GPU | dessine des régions de textures (jusqu'à 256 textures de 1024 x 1024 dans une cartouche), mises à l'échelle, pivotées et mélangées ; il dispose d'un budget de pixels par trame |
| SPU | 16 canaux qui jouent les sons de la cartouche (jusqu'à 1024), chacun avec son propre volume, sa vitesse et sa boucle |
| Manettes | quatre ports, chacun avec une croix directionnelle, A, B, X, Y, L, R et START |
| Carte mémoire | 256K mots qui conservent les sauvegardes d'un jeu d'une session à l'autre |
| Cartouche | un fichier `.v32` : le programme, ses textures et ses sons |

Une trame dure 1/60 de seconde. Pendant ce temps, le CPU peut effectuer environ 250 000 cycles de travail, ce qui est largement suffisant pour un jeu en 2D si le programme ne les gaspille pas. Le [chapitre 6](06-game-loop-and-timing.fr.md) le mesure.

## Ce qu'est V32BASIC

**V32BASIC** est un BASIC dans le style de Microsoft QBasic 1.1, conçu pour cette console. Son traducteur est la commande `V32BASIC` (en majuscules, comme MEDIAtoVIRCON). Les anciens listings numérotés fonctionnent :

```basic
10 INPUT "What is your name"; N$
20 PRINT "Hello, "; N$
30 FOR I = 1 TO 3: PRINT I;: NEXT I
40 END
```

tout comme les programmes structurés avec `SUB`, `FUNCTION`, `TYPE`, `SELECT CASE` et `DO ... LOOP`, qui est la façon dont tous les jeux de cette série sont écrits :

```basic
SUB MovePaddle (i)
    y! = paddleY(i) + (PAD(BUP, i) - PAD(BDOWN, i)) * PADDLESPEED
    IF y! < FIELDTOP + PADDLEH \ 2 THEN y! = FIELDTOP + PADDLEH \ 2
    IF y! > FIELDBOTTOM - PADDLEH \ 2 THEN y! = FIELDBOTTOM - PADDLEH \ 2
    paddleY(i) = y!
END SUB
```

Le langage est celui de QBasic, avec les tailles de la console (INTEGER fait 32 bits) et des instructions pour ce que la console possède et que QBasic n'avait pas : textures et sprites, manettes, sons de la cartouche et carte mémoire.

## D'un fichier .bas à une cartouche

V32BASIC ne compile pas lui-même en code machine. Il traduit le BASIC en C, et confie le C à **v32cc**, le compilateur C des v32tools. Une seule commande exécute toute la chaîne jusqu'au fichier programme :

```mermaid
flowchart LR
    bas[game.bas] -->|V32BASIC| c[game.c]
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
| 1 | `V32BASIC` | le programme BASIC | un fichier C : le programme, puis l'environnement d'exécution BASIC (`basrt.c`) inclus à la fin |
| 2 | `v32cc --hosted` | le C | de l'assembleur Vircon32, lié à la bibliothèque C de v32cc (`malloc`, la carte mémoire) |
| 3 | `v32as` | l'assembleur | le binaire du programme, `.vbin` |
| 4 | `png2vircon`, `wav2vircon` | les fichiers PNG et WAV que nomme le programme | textures et sons |
| 5 | `packrom` | la définition de la cartouche (`.xml`) et les fichiers ci-dessus | la cartouche, `.v32` |

Avec `-o game.vbin`, `V32BASIC` exécute lui-même les étapes 1 à 3. Avec `--rom-xml=game.xml`, il fait aussi écrire par v32cc la définition de la cartouche pour l'étape 5, et il écrit un `Make.sh` et un `Make.bat` qui exécutent les cinq étapes. Le [chapitre 3](03-hello-world.fr.md) fait chaque étape une fois à la main, et le [chapitre 4](04-the-build-pipeline.fr.md) explique les scripts.

## Pourquoi traduire le BASIC en C

Un interpréteur BASIC sur la console devrait lire et décoder le programme pendant son exécution, et chaque `x = x + 1` coûterait des dizaines d'instructions. V32BASIC, au contraire, décide tout ce qu'il peut avant la construction de la cartouche : le type de chaque variable, l'emplacement de chaque tableau, la procédure visée par chaque appel. Ce qui reste est du C ordinaire, que v32cc compile en un assembleur identique à celui d'un programme C écrit à la main.

C'est pourquoi le scroller du [chapitre 12](12-tutorial-scroller.fr.md) peut faire tourner le même jeu que la version C, aux mêmes 60 trames par seconde, en utilisant environ 15 % du CPU sur une trame moyenne. Cela signifie aussi que vous profitez gratuitement des outils de débogage de la chaîne C : avec `-g`, le simulateur `v32sim` indique les adresses sous la forme `game.bas:LINE`.

Cela explique également les quelques points où V32BASIC diffère de QBasic. Un programme BASIC est ici, au bout du compte, un programme C : ses nombres sont donc ceux de la console et ses chaînes vivent dans la mémoire de `malloc`.

## Ce que V32BASIC ajoute à QBasic

| Domaine | Instructions et fonctions | Chapitre |
|---|---|---|
| Trames | `VSYNC`, `FRAMES` | [6](06-game-loop-and-timing.fr.md) |
| Graphismes | `TEXTURE("file.png")`, `SPRITEDEF`, `SPRITE`, `RGB`, `RGBA`, `DRAWTEXT` | [7](07-graphics.fr.md) |
| Manettes | `PAD`, `PADPRESSED`, `PADHELD` | [8](08-input.fr.md) |
| Son | `SOUNDFILE("file.wav")`, `PLAYSOUND`, `STOPSOUND`, `PAUSESOUND`, `RESUMESOUND`, `SOUNDVOLUME`, `SOUNDSPEED`, `SOUNDSTATE` | [9](09-sound.fr.md) |
| Sauvegardes | `SAVEDATA`, `LOADDATA`, `KILL`, `FILEEXISTS`, `CARDSTATE`, `'$SAVEID` | [13](13-data-includes-and-saves.fr.md) |
| Fichiers source | `'$INCLUDE`, `'$TITLE`, `'$VERSION` | [4](04-the-build-pipeline.fr.md), [13](13-data-includes-and-saves.fr.md) |
| La machine | `PEEK`, `POKE`, `VARPTR`, `SADD`, `ASM` | [14](14-memory-and-assembly.fr.md) |

## Le modèle mental d'une cartouche

Un programme QBasic dessine sur un écran qui conserve ce qui a été dessiné. Un jeu sur console fonctionne à l'inverse : **à chaque trame, il efface l'écran et redessine toute l'image**, puis attend la trame suivante. En V32BASIC, cette boucle s'écrit :

```basic
DO
    ' mise à jour : lire les manettes, déplacer les objets, décider de ce qui s'est passé
    ' dessin : CLS, puis tout ce qui est à l'écran, de l'arrière vers l'avant
    VSYNC                       ' afficher l'image et attendre la trame suivante
LOOP
```

`VSYNC` est le battement de cœur. Tout ce que fait un jeu se passe entre deux `VSYNC`, en un soixantième de seconde. Les programmes en mode texte ordinaires (`PRINT`, `INPUT`) fonctionnent aussi, sans boucle de votre part : V32BASIC gère un écran texte de 80 x 24 caractères et l'affiche chaque fois que le programme attend.

## Les rouages

| Fichier | Qui l'écrit | Ce que c'est |
|---|---|---|
| `game.bas` | vous | le programme |
| `*.bi` | vous | fichiers d'inclusion (`'$INCLUDE`), souvent générés par un script : cartes, tables, dispositions de sprites |
| `assets/*.png`, `assets/*.wav` | vous ou un script | images et sons, désignés dans le programme par `TEXTURE` et `SOUNDFILE` |
| `obj/game.c` | `V32BASIC` | la traduction en C (conservée avec `-o game.c` ou `--keep-c`) |
| `obj/game.asm` | `v32cc` | l'assembleur |
| `obj/game.vbin` | `v32as` | le binaire du programme |
| `obj/game.xml` | `v32cc`, à la demande de `--rom-xml` | la définition de la cartouche pour `packrom` |
| `Make.sh`, `Make.bat` | `V32BASIC`, avec `--rom-xml` | les scripts de compilation |
| `bin/game.v32` | `packrom` | la cartouche |

L'environnement d'exécution, `basrt.h` et `basrt.c`, est fourni avec V32BASIC (dans `lib/V32BASIC/` des sources, `include/V32BASIC/` d'un zip de version). C'est du C, compilé dans chaque cartouche avec votre programme, qui contient ce dont le BASIC a besoin au-delà du C : la mise en forme de `PRINT`, les chaînes, l'écran texte, `INPUT`, `DATA` et les messages d'erreur.

## Ce que V32BASIC ne fait pas (encore)

V32BASIC est un pilote. Ces parties de QBasic n'y figurent pas : les fichiers à accès direct et binaires, `ON ERROR`, `STATIC`, les chaînes de longueur fixe et les champs de type chaîne dans `TYPE`, `DRAW`, `WINDOW` et la forme graphique de `VIEW` (textures et sprites les remplacent). Les fichiers texte sur la carte mémoire (`OPEN`, `PRINT #`), `PLAY`, `SOUND`, `PAINT`, `GET` et `PUT` sont là, depuis V32BASIC `20261221-dev`. Le [chapitre 5](05-basic-on-vircon32.fr.md#différences-avec-qbasic) en donne la liste complète. Aucun des jeux de cette série n'en a eu besoin.

---

← [Index](README.fr.md) · [2. Installation](02-installing.fr.md) →
