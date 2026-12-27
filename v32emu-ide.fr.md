[English](v32emu-ide.md) | [Español](v32emu-ide.es.md) | **Français**

# Suivre les tutoriels dans l'IDE de v32emu

[v32emu](https://github.com/wedge1020/v32emu) est un émulateur Vircon32 pour le bureau et le navigateur web. Sa version web est livrée avec un **IDE** : un éditeur, les v32tools (v32cc, v32c++, v32csharp, V32BASIC, v32lua, v32as et v32opt), des éditeurs d'images, de cartes de tuiles, de musique et de sons, et l'émulateur avec le débogueur de v32sim, le tout dans une seule page web. Il n'y a rien à installer : c'est donc le chemin le plus court pour essayer ce qu'enseignent ces tutoriels.

L'IDE peut aussi afficher les tutoriels eux-mêmes. Ils s'ouvrent dans un panneau à côté de votre programme, et les exemples s'ouvrent comme des projets que vous pouvez exécuter et modifier.

## Sommaire

- [Obtenir l'IDE](#obtenir-lide)
- [Lire et exécuter](#lire-et-exécuter)
- [Compiler : les commandes et le bouton](#compiler--les-commandes-et-le-bouton)
- [Images, cartes et sons](#images-cartes-et-sons)
- [Déboguer](#déboguer)
- [Ce qui reste en ligne de commande](#ce-qui-reste-en-ligne-de-commande)
- [Pour les enseignants](#pour-les-enseignants)

## Obtenir l'IDE

Il y a trois façons, de la moins à la plus laborieuse :

- **Sur le web.** [wedge1020.github.io/v32ref](https://wedge1020.github.io/v32ref/) propose une page pour chaque série, avec son seul langage, la série ouverte et son premier programme chargé. Vos projets sont conservés dans votre navigateur, sur votre ordinateur ; exportez ce qui compte. Une école ou un club peut héberger lui-même les mêmes pages.
- **À partir d'une version publiée.** Le zip `v32emu-VERSION-web.zip` des [versions de v32emu](https://github.com/wedge1020/v32emu/releases) réunit tout dans un dossier, ces tutoriels compris. Placez le dossier sur un serveur web, ou servez-le depuis votre propre ordinateur : `python3 -m http.server` dans ce dossier, puis ouvrez `http://localhost:8000/ide.html`. Le fichier `v32ide.html` qu'il contient est l'IDE entier en une seule page, et s'ouvre depuis le disque d'un double-clic.
- **À partir des sources.** `make web ide V32REF=../v32ref` dans v32emu, comme le décrit son [document sur l'IDE](https://github.com/wedge1020/v32emu/blob/main/docs/IDE.md).

> [!NOTE]
> Une page ouverte depuis le disque ne peut pas forcément lire les fichiers placés à côté d'elle. Dans `v32ide.html`, les tutoriels viennent donc de GitHub, ou d'un fichier `.zip` que vous choisissez : le panneau vous le demande. `make library-zip` dans v32ref produit ce fichier, et le navigateur le garde.

## Lire et exécuter

1. Appuyez sur **Tutoriels**, en haut à gauche. Le panneau donne la liste des séries ; celle du langage de votre projet est ouverte.
2. Choisissez un chapitre. Ses exemples sont listés sous son titre, et chaque lien vers un programme dans le texte commence par un ▶.
3. Cliquez sur un exemple. Il devient un projet à part entière, avec les fichiers dont il a besoin. Appuyez sur **Exécuter** (Ctrl+Entrée, sur un Mac Cmd+Entrée).
4. Modifiez-le. Le projet est à vous ; la copie du tutoriel reste telle quelle. Quand vous rouvrez le même exemple, l'IDE demande s'il faut continuer avec votre copie ou recommencer à neuf.

Les listings ont deux boutons : **Copier**, et **Insérer**, qui place le listing dans votre programme à l'endroit du curseur. **F1** dans l'éditeur cherche le mot placé sous le curseur : une instruction ou un port d'E/S dans la [référence du langage d'assemblage](asmref.fr.md), ou une fonction des bibliothèques Lua. Le bord du panneau peut être déplacé à la souris, et l'IDE retient la page et l'endroit où vous vous êtes arrêté.

Certains exemples sont là pour montrer un message d'erreur. Ils ne compilent pas, et l'IDE le signale quand il en ouvre un.

## Compiler : les commandes et le bouton

Les chapitres compilent avec des commandes, et il vaut la peine de les connaître. **Compiler** et **Exécuter** suivent les mêmes étapes. Voici ce que fait un chapitre, et ce qui se passe dans l'IDE :

| Dans les chapitres | Dans l'IDE |
| --- | --- |
| `v32cc game.c -o obj/game.asm --rom-xml obj/game.xml`, `v32lua`, `v32c++`, `v32csharp`, `V32BASIC` | **Compiler**. Le panneau Sortie montre chaque commande avec ses options |
| `./Make.sh` : assembler, convertir les images et les sons, `packrom` | **Compiler** également |
| `--hosted`, `--int`, `--alloc=gc`, `-Wextra` et d'autres options | **Options…**, une ligne pour chaque outil |
| le jumeau optimisé, `gameOpt.v32` | **Options…**, *Optimiser avec v32opt*, avec le niveau |
| lancer l'émulateur avec `bin/game.v32` | **Exécuter** |
| regarder `obj/game.asm` | non affiché ; compilez en ligne de commande pour le lire |
| la cartouche, `bin/game.v32` | **Obtenir .v32** l'enregistre dans un fichier |

Les messages d'erreur sont ceux des outils eux-mêmes. Ils sont listés dans le panneau Sortie, où un clic mène à la ligne. Les outils sont les mêmes programmes, compilés pour le navigateur, et ils produisent le même assembleur et les mêmes cartouches.

`Make.sh`, `Make.bat` et les Makefiles ne sont pas exécutés. L'IDE n'y lit que quelques informations, comme les dossiers donnés avec `-I`. Pour emporter un projet vers la ligne de commande, utilisez **Exporter** ; pour en rapporter un, **Importer** ou **Ouvrir dossier**.

## Images, cartes et sons

Un clic sur un fichier ouvre l'éditeur qui correspond à son type :

- `.png` : l'éditeur de textures. Il marque aussi les régions et les points d'ancrage, et les écrit sous forme de constantes pour votre langage : inutile de les compter à la main comme dans les chapitres sur les graphismes.
- `.tmx` : l'éditeur de cartes de tuiles. En bas figure la ligne qui fait entrer la couche dans le programme : `#tilemap`, `--#tilemap`, `TILEMAP` ou `%tilemap`. Les chapitres sur les données des séries l'expliquent, par exemple [celui de v32cc](v32cc/13-data-tilemaps-and-saves.fr.md).
- `.tone` : l'éditeur de musique, pour les morceaux V32SYNTH des chapitres sur le son.
- `.wav` et autres sons : l'éditeur de sons, qui trouve les nombres pour les points de boucle.

Le **+** à côté de la liste des fichiers en crée un nouveau de n'importe lequel de ces types.

## Déboguer

Un clic à gauche d'un numéro de ligne pose un point d'arrêt. **Exécuter** s'y arrête alors et ouvre le débogueur sous l'image. C'est celui de v32sim : ce que la [série v32sim](v32sim/README.fr.md) dit de `break`, `print`, `watch`, `step`, `backtrace` et des autres vaut ici, saisi dans la ligne du débogueur. F9 arrête et reprend, F10 correspond à `next`, Maj+F10 à `step`, Ctrl+F10 à `finish`.

Les options de la ligne de commande de v32sim, comme `--screenshot-at`, `--frame-stats` ou les entrées scriptées, n'ont pas d'équivalent dans l'IDE. Pour des tests qui s'exécutent tout seuls, installez v32sim.

## Ce qui reste en ligne de commande

- La [série v32opt](v32opt/README.fr.md) et l'essentiel de la série v32sim consistent à lancer ces outils vous-même. Leurs pages peuvent être lues dans l'IDE ; leurs programmes ne sont pas proposés comme projets.
- Quelques exemples des séries de langages ne sont pas proposés non plus : ceux qui enseignent un Makefile ou une bibliothèque (`.v32a`), qui lient des objets à la main, qui construisent un BIOS, ou qui ont besoin d'options comme `-D`. L'IDE propose 425 programmes, et les autres sont dans les dossiers `examples/`.
- Les périphériques réseau de v32io n'existent pas dans un navigateur. Le clavier, la souris, les disques et un terminal, eux, existent.

## Pour les enseignants

Une seule copie de l'IDE sur un serveur web suffit pour de nombreuses pages. Une page à vous décide de ce qu'elle propose : les langages, un projet de départ, des fichiers non modifiables, et le chapitre ouvert. Celle-ci sert à un TP sur les graphismes en C :

```html
<!DOCTYPE html>
<meta charset="utf-8">
<title>Lab 4</title>
<body style="margin:0">
<div data-v32ide data-languages="c" data-project="lab4" data-files="main.c,ship.png"
     data-library="/v32emu/library/" data-read="v32cc/07-graphics.md"></div>
<script src="/v32emu/ide.js"></script>
```

Les pages d'un cours peuvent elles aussi prendre place dans le panneau, sous forme de fichiers Markdown avec leurs propres exemples. Le [document sur l'IDE](https://github.com/wedge1020/v32emu/blob/main/docs/IDE.md) de v32emu énumère tous les attributs et décrit le fichier dont une bibliothèque a besoin, `library.json`. Dans v32ref, `make library` l'écrit.

Suite : choisissez une série dans la [présentation générale](README.fr.md#par-où-commencer)
