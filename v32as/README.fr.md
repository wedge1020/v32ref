[English](README.md) | [Español](README.es.md) | **Français**

# Créer des jeux Vircon32 avec v32as

Une série de tutoriels et de références pour écrire des jeux pour la
console imaginaire (fantasy console) [Vircon32](http://www.vircon32.com/)
en **langage d'assemblage**, avec **v32as**, un remplaçant direct de
l'assembleur officiel qui ajoute un préprocesseur de macros, des
définitions de cartouche et des scripts de compilation générés, l'édition
de liens, des listings et des informations de débogage. Elle enseigne tout
le parcours : obtenir et installer les outils, construire une première
cartouche à la main puis automatiquement, juste assez de langage
d'assemblage pour être productif, la chaîne de compilation, les graphismes,
les entrées et le son, trois jeux complets, les données et les
sauvegardes, le débogage et les fonctionnalités avancées.

Cette série fait partie de **v32ref**, une collection plus large de
documentation et de tutoriels pour les v32tools : voir la
[présentation générale](../README.fr.md). Le matériel et le jeu d'instructions
sont documentés une seule fois, dans la
[référence du langage d'assemblage](../asmref.fr.md), et les chapitres y
renvoient.

> [!TIP]
> **Essayez-la dans votre navigateur**, sans rien installer : [wedge1020.github.io/v32ref/v32as](https://wedge1020.github.io/v32ref/v32as/) affiche cette série à côté d'un éditeur, des outils et de l'émulateur, avec son premier programme prêt à exécuter. [Comment suivre les tutoriels](../v32emu-ide.fr.md).

## À qui s'adresse-t-elle ?

Vous savez programmer, dans n'importe quel langage. Vous avez peut-être
déjà vu un peu de langage d'assemblage, mais vous n'avez pas besoin de
connaître Vircon32, son CPU ni ses puces graphique et sonore. Le but est
que vous fassiez tourner une cartouche rapidement *et* que vous compreniez
les rouages : ce que fait la console à chaque trame, ce que fait chaque
outil de la compilation et pourquoi, et ce que votre programme doit faire
lui-même parce que rien d'autre ne le fera. Quand quelque chose ne va pas,
vous devriez savoir où chercher.

Ce n'est pas un cours de langage d'assemblage en général. Elle enseigne
*l'assembleur sur Vircon32 avec v32as* : les instructions, les idiomes et
les conventions dont un jeu a besoin, la machine sur laquelle ils
s'exécutent, et les outils qui les entourent. Vircon32 est une cible
accueillante pour cela : un CPU 32 bits avec seize registres, pas d'octets
(tout est un mot de 32 bits), l'arithmétique entière *et* flottante en
matériel, et un GPU et une puce sonore que l'on pilote en écrivant dans
quelques dizaines de ports.

Si vous préférez écrire dans un langage de haut niveau, la
[série v32lua](../v32lua/README.fr.md) construit les trois mêmes jeux en Lua,
et les deux forment une bonne paire : le compilateur Lua écrit le genre
d'assembleur que cette série vous apprend à écrire à la main.

## Ordre de lecture

Lisez les cinq premiers chapitres dans l'ordre. Ensuite, les chapitres 6 à
10 forment la boîte à outils et peuvent être lus selon vos besoins, les
chapitres 11 à 13 sont des projets complets, et les suivants vont plus
loin.

| # | Document | Contenu |
|---|---|---|
| 1 | [Introduction](01-introduction.fr.md) | Vircon32 en tant que machine, ce qu'est v32as et en quoi il diffère de l'assembleur officiel, pourquoi l'assembleur, les rouages d'une compilation, le modèle mental d'une cartouche |
| 2 | [Installation](02-installing.fr.md) | Les outils et l'émulateur officiels, v32as depuis un zip de version ou depuis les sources sous Linux, macOS, Windows et BSD, où il trouve ses bibliothèques de macros, les outils facultatifs, `PATH`, une liste de vérification, le dépannage |
| 3 | [Hello, world](03-hello-world.fr.md) | Une première cartouche construite entièrement à la main, puis avec des fichiers générés : effacer l'écran, du texte avec la police du BIOS, un carré déplacé à la manette, un sprite à partir d'un PNG ; chaque fichier expliqué |
| 4 | [L'essentiel de l'assembleur](04-assembly-essentials.fr.md) | Juste assez d'assembleur : registres, entiers et flottants, mémoire et variables, ports, décisions et boucles, sous-routines et pile, la convention sur les registres qu'utilise la série |
| 5 | [La chaîne de compilation](05-build-pipeline.fr.md) | `%title`, `%texture`, `%sound`, la définition de ROM générée (XML), les `Make.sh` / `Make.bat` / `Makefile` générés, les autres formats de médias (MEDIAtoVIRCON), la compilation optimisée, l'organisation des projets, votre propre Makefile |
| 6 | [Le préprocesseur et les macros](06-preprocessor-and-macros.fr.md) | Définitions et valeurs calculées, macros d'instructions, étiquettes locales, répétition, les bibliothèques fournies, une bibliothèque de jeu à vous |
| 7 | [Boucle de jeu et timing](07-game-loop-and-timing.fr.md) | Le modèle des trames, la boucle principale, machines à états et tables de sauts, le budget de cycles, minuteries et nombres aléatoires |
| 8 | [Graphismes](08-graphics.fr.md) | Textures, régions et points d'ancrage, définir de nombreuses régions, dessiner (zoom, rotation), couleurs et teinte, mélange, texte, rectangles, le budget de pixels |
| 9 | [Entrées](09-input.fr.md) | Le modèle de la manette, ce que renvoie une lecture, maintenu, appuyé et relâché, deux joueurs |
| 10 | [Son](10-sound.fr.md) | Le modèle du SPU, préparer les sons, effets, musique et boucles, canaux, volume et vitesse |
| 11 | [Tutoriel : Pong](11-tutorial-pong.fr.md) | Un Pong complet à un ou deux joueurs, pas à pas |
| 12 | [Tutoriel : Snake](12-tutorial-snake.fr.md) | Un Snake complet avec un tampon circulaire et un meilleur score sur la carte mémoire |
| 13 | [Tutoriel : un scroller](13-tutorial-scroller.fr.md) | Starfall : un jeu de tir à défilement horizontal (side-scroller), le même jeu que dans l'autre série, avec parallaxe, carte de tuiles, positions flottantes, réserves d'objets, tanks qui visent, machine à états, musique et deux secteurs |
| 14 | [Données, cartes de tuiles et sauvegardes](14-data-tilemaps-and-saves.fr.md) | Tables en ROM, fichiers binaires avec `datafile`, tables générées, cartes de tuiles, copie en RAM, la carte mémoire |
| 15 | [Débogage](15-debugging.fr.md) | Lire les diagnostics, listings, le mode interactif, fichiers de débogage, v32sim, erreurs CPU, bogues courants |
| 16 | [Fonctionnalités avancées](16-advanced-features.fr.md) | Fichiers objets et éditeur de liens, `--standard`, code auto-modifiant, l'optimiseur, mélange avec la sortie d'un compilateur, performances |
| | [examples/](examples/README.fr.md) | Le source complet et compilable de chaque programme des chapitres, avec les ressources et les scripts qui les génèrent ; [examples/lib/](examples/lib/README.fr.md) contient la petite bibliothèque de jeu que partagent les programmes |

```mermaid
flowchart LR
    c1[1 Introduction] --> c2[2 Installation] --> c3[3 Hello, world] --> c4[4 L'essentiel de l'assembleur] --> c5[5 Chaîne de compilation]
    c5 --> toolbox
    subgraph toolbox [la boîte à outils : à lire selon les besoins]
        c6[6 Macros]
        c7[7 Boucle et timing]
        c8[8 Graphismes]
        c9[9 Entrées]
        c10[10 Son]
    end
    toolbox --> games
    subgraph games [projets complets]
        c11[11 Pong] --> c12[12 Snake] --> c13[13 Scroller]
    end
    games --> deeper
    subgraph deeper [pour aller plus loin]
        c14[14 Données et sauvegardes]
        c15[15 Débogage]
        c16[16 Avancé]
    end
```

## Comment lire les blocs de code

- Les **blocs `asm`** sont de l'assembleur v32as. Un bloc qui commence par
  `_main:` est normalement un *programme complet* qui s'assemble tel quel,
  et les chapitres conservent ces programmes dans [examples/](examples/README.fr.md).
  Un bloc qui n'en a pas est un *fragment* : il a besoin d'un programme
  autour de lui.
- Les **blocs `sh`** sont pour Linux et macOS (et le shell MSYS2 sous
  Windows). Une ligne qui commence par `$ ` est une commande à taper, et
  le texte qui suit est sa sortie ; quand il n'y a pas de `$`, le bloc est
  un script ou une liste de commandes.
- Les **blocs `bat`** sont les équivalents pour l'invite de commandes de
  Windows.
- Les **blocs `xml`** sont des fichiers écrits par les outils, copiés
  depuis une sortie réelle.
- Les **blocs `text`** sont d'autres sorties : listings, arborescences de
  fichiers, sessions de débogage.
- Les **blocs `mermaid`** sont des diagrammes, dessinés par GitHub quand
  vous consultez la page.

Les remarques apparaissent dans des encadrés : *Remarque* pour quelque
chose d'utile à savoir, *Astuce* pour une meilleure façon de faire,
*Important* pour quelque chose qui peut causer des problèmes, *Attention*
pour quelque chose qui peut faire perdre du travail.

Chaque chapitre se termine par une ligne de liens : chapitre précédent, cet
index, chapitre suivant.

## Conventions

- **Version.** La série décrit **v32as `20270101-release`** et les outils de
  développement officiels **v26.11.05**. Lancez `v32as --version` pour
  voir ce que vous avez ; ce qui a changé d'une version à l'autre figure
  dans le fichier [CHANGES](https://github.com/wedge1020/v32as/blob/main/CHANGES.md)
  du projet.
- **Source de vérité.** Ces chapitres enseignent ; les documents du projet
  lui-même font référence : le
  [README](https://github.com/wedge1020/v32as/blob/main/README.md) de v32as
  liste chaque option et chaque format de fichier, et
  [USAGE](https://github.com/wedge1020/v32as/blob/main/docs/USAGE.md) est
  son guide par tâche. Quand un détail ici semble contredire l'outil, fiez-vous
  à l'outil et signalez-le.
- **Machine adressée par mots.** Vircon32 n'a pas d'octets : chaque
  adresse mémoire et chaque taille se comptent en **mots** de 32 bits (la
  RAM fait 4M mots, soit 16 Mo). Une chaîne occupe un mot par caractère.
- **Écran.** 640 x 360 pixels, origine en haut à gauche, x vers la
  droite, y vers le bas, 60 trames par seconde. Les couleurs s'écrivent
  `0xAABBGGRR`.
- **Style d'assembleur.** Mnémoniques en minuscules, registres en
  majuscules (`mov R0, 5`), étiquettes `_like_this:` dans la marge de
  gauche, instructions indentées, constantes et macros en MAJUSCULES.
  Chaque routine a un commentaire d'en-tête qui indique ce qu'elle
  reçoit, renvoie et modifie ; le chapitre 4 explique la
  [convention sur les registres](04-assembly-essentials.fr.md#une-convention-pour-les-registres)
  que suivent tous les exemples.
- **Compilés et exécutés.** Chaque programme d'exemple a été assemblé avec
  v32as, empaqueté avec le `packrom` officiel, et exécuté dans le
  simulateur [v32sim](https://github.com/wedge1020/v32sim) avec des
  entrées de manette scriptées ; les captures d'écran proviennent de ces
  exécutions.

## Les outils en un coup d'œil

| Outil | Rôle | Nécessaire ? | Où |
|---|---|---|---|
| **v32as** | assembleur : `.asm` vers `.vbin`, plus le XML de la cartouche et les scripts de compilation ; `v32asld` lie les fichiers objets | oui | [github.com/wedge1020/v32as](https://github.com/wedge1020/v32as) |
| `png2vircon` | PNG vers texture `.vtex` (officiel) | pour les textures | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| `wav2vircon` | WAV vers son `.vsnd` (officiel) | pour les sons | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| MEDIAtoVIRCON | autres formats d'image et de son vers `.vtex` / `.vsnd` (communautaire) | seulement pour les formats autres que PNG et WAV | [github.com/wedge1020/MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON) |
| `packrom` | XML, `.vbin`, `.vtex`, `.vsnd` vers la cartouche `.v32` (officiel) | oui | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| Émulateur Vircon32 | exécute les cartouches `.v32` (officiel) | pour jouer | [Releases](https://github.com/vircon32/ComputerSoftware/releases) |
| `assemble` | l'assembleur officiel, que v32as remplace | non | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| **v32sim** | simulateur et débogueur en mode texte : points d'arrêt, exécutions sans affichage, captures d'écran | recommandé | [github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim) |
| **v32opt** | optimiseur : quand il est installé, `Make.sh` construit une jumelle optimisée de votre cartouche | facultatif | [github.com/wedge1020/v32opt](https://github.com/wedge1020/v32opt) |

## Contributions et corrections

Si vous trouvez ici un programme qui ne s'assemble pas, ou une explication
qui ne correspond pas à ce que font les outils, ouvrez une issue ou une
pull request sur le dépôt v32ref. Chaque programme complet des chapitres se
trouve dans [examples/](examples/README.fr.md), et `make examples` à la racine du dépôt
les compile tous ; veiller à ce qu'ils se compilent avec le v32as actuel
est le meilleur moyen de vérifier le texte.

Suivant : [Introduction](01-introduction.fr.md) · Niveau supérieur : [présentation de v32ref](../README.fr.md)
