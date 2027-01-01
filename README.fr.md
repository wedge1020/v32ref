[English](README.md) | [Español](README.es.md) | **Français**

# v32ref : références et tutoriels Vircon32

**v32ref** est un ensemble de documents de référence et de séries de tutoriels pas à pas
pour créer des logiciels pour la console imaginaire (fantasy console)
[Vircon32](http://www.vircon32.com/), avec les outils de développement officiels et les
**v32tools** de la communauté ([v32as], [v32cc], [v32cxx], [v32csharp], [v32lua], [V32BASIC], [v32opt], [v32sim],
[v32io], [MEDIAtoVIRCON]).

Tout est ici en markdown simple, prévu pour être lu sur GitHub : les tableaux, les
diagrammes (mermaid) et les remarques s'y affichent correctement. Les programmes d'exemple de chaque
tutoriel se trouvent dans les dossiers `examples/` des séries, complets et prêts à compiler.

**Version de v32ref :** `20270101-release`

## Sommaire

- [Par où commencer](#par-où-commencer)
- [La référence](#la-référence)
- [Les séries de tutoriels](#les-séries-de-tutoriels)
- [La chaîne d'outils en un coup d'œil](#la-chaîne-doutils-en-un-coup-dœil)
- [Conventions communes à tous les documents](#conventions-communes-à-tous-les-documents)
- [Organisation du dépôt](#organisation-du-dépôt)
- [Maintenir ce dépôt](#maintenir-ce-dépôt)

## Par où commencer

| Si vous voulez... | Lisez |
| --- | --- |
| essayer tout de suite, sans rien installer | [les pages avec l'IDE](https://wedge1020.github.io/v32ref/), et [comment suivre les tutoriels dedans](v32emu-ide.fr.md) |
| chercher une instruction, un port, un registre ou un format de fichier | la [référence du langage d'assemblage](asmref.fr.md) |
| écrire des jeux en assembleur et comprendre la machine de bas en haut | la [série v32as](v32as/README.fr.md) |
| écrire des jeux en Lua (ou porter des cartouches PICO-8 / TIC-80) | la [série v32lua](v32lua/README.fr.md) |
| écrire des jeux en BASIC, à la manière de QBasic, avec sprites, son et sauvegardes | la [série V32BASIC](V32BASIC/README.fr.md) |
| écrire des jeux en C pur, ou compiler des projets du compilateur d'origine avec un remplaçant direct de `compile` issu de la communauté | la [série v32cc](v32cc/README.fr.md) |
| écrire des jeux en C++ (ou en C), avec classes, `virtual` et RAII sur une machine à mots de 32 bits | la [série v32cxx](v32cxx/README.fr.md) |
| écrire des jeux en C#, avec classes, génériques, lambdas et `List`, sans machine virtuelle | la [série v32csharp](v32csharp/README.fr.md) |
| optimiser | la [série v32opt](v32opt/README.fr.md) : activer l'optimiseur et vérifier son résultat sans lire d'assembleur, lire ce qu'il a fait, apprendre l'assembleur avec lui, et le piloter ; ainsi que les chapitres sur les fonctionnalités avancées des séries [v32as](v32as/16-advanced-features.fr.md) et [v32cc](v32cc/18-advanced-features.fr.md) |
| déboguer | la série v32as ([débogage](v32as/15-debugging.fr.md), [fonctionnalités avancées](v32as/16-advanced-features.fr.md)) et les chapitres de débogage de la série v32cxx ; la [série v32sim](v32sim/README.fr.md) couvre le débogage, le test et la mesure d'une cartouche dans n'importe quel langage, et la série v32cc a les siens ([débogage](v32cc/17-debugging.fr.md), [fonctionnalités avancées](v32cc/18-advanced-features.fr.md)) |

**Dans votre navigateur, sans rien installer :** [wedge1020.github.io/v32ref](https://wedge1020.github.io/v32ref/) propose une page pour chaque série,
avec un éditeur, les outils, l'émulateur et le tutoriel côte à côte, et le premier programme prêt à exécuter. [Suivre les tutoriels dans
l'IDE de v32emu](v32emu-ide.fr.md) explique comment l'utiliser, y compris depuis votre propre ordinateur.

Les séries sont indépendantes : chacune commence par l'installation de ses outils. Elles
partagent la référence et construisent les trois mêmes jeux (Pong, Snake et un
jeu à défilement horizontal) pour que vous puissiez comparer comment une même conception se traduit
en assembleur et dans un langage de haut niveau.

## La référence

[**asmref.md**](asmref.fr.md) : la référence du langage d'assemblage et du matériel
Vircon32. Un aide-mémoire dense de toute la machine, vérifié par recoupement avec les
documents de spécification officiels, les sources de l'émulateur et des outils de développement,
et les v32tools :

- l'[aide-mémoire du système](asmref.fr.md#aide-mémoire-du-système) (écran,
  horloge, mémoire et limites) ;
- la [syntaxe du langage d'assemblage](asmref.fr.md#syntaxe-du-langage-dassemblage),
  les [directives de données](asmref.fr.md#directives-de-données-de-lassembleur) et un
  [programme minimal](asmref.fr.md#un-programme-minimal) ;
- chaque [instruction](asmref.fr.md#jeu-dinstructions-vircon32--vue-détaillée),
  les [registres](asmref.fr.md#registres-de-vircon32), la
  [convention d'appel](asmref.fr.md#convention-dappel) et les
  [codes d'erreur du CPU](asmref.fr.md#codes-derreur-du-cpu) ;
- la [carte de la mémoire](asmref.fr.md#carte-de-la-mémoire-de-vircon32) et chaque
  [port d'E/S](asmref.fr.md#ports-des-ioports) : minuterie, générateur aléatoire, GPU, SPU, entrées, cartouche
  et carte mémoire ;
- le [BIOS](asmref.fr.md#bios-de-vircon32) (texture et police) et les
  [formats binaires](asmref.fr.md#spécifications-binaires-de-vircon32) (encodage des
  instructions, `.v32`, `.vbin`, `.vtex`, `.vsnd`, fichiers de carte mémoire) ;
- les [pièges et détails matériels](asmref.fr.md#pièges-et-détails-matériels).

Les tutoriels renvoient vers elle au lieu de la répéter.

## Les séries de tutoriels

| Série | Outil | Ce qu'elle couvre |
| --- | --- | --- |
| [v32as/](v32as/README.fr.md) | [v32as], l'assembleur | Créer des jeux en assembleur Vircon32 : obtenir et installer les outils, une première cartouche construite à la main puis automatiquement, juste ce qu'il faut d'assembleur, la chaîne de compilation (XML de ROM et scripts de compilation générés), le préprocesseur et les bibliothèques de macros, la boucle de jeu et la synchronisation, les graphismes (textures, régions, dessin, texte), la manette, le son, trois jeux complets (Pong, Snake, un scroller), les données et les cartes de tuiles, la carte mémoire, le débogage avec v32sim, et les fonctionnalités avancées (objets et édition de liens, `--standard`, code auto-modifiant, mélange avec la sortie d'un compilateur) |
| [v32lua/](v32lua/README.fr.md) | [v32lua], le compilateur Lua | Créer des jeux en Lua : installation, la chaîne de compilation et ses indications, Lua tel qu'il fonctionne sur cette machine, la boucle de jeu, les graphismes, les entrées, le son, les trois mêmes jeux, la mémoire, les arènes et le ramasse-miettes, les cartes de tuiles et les sauvegardes, les bibliothèques, les fonctionnalités avancées (dont le mode entier), et les références des API native, PICO-8 et TIC-80 |
| [V32BASIC/](V32BASIC/README.fr.md) | [V32BASIC], le traducteur de BASIC vers C | Créer des jeux en BASIC : ce qu'est V32BASIC et pourquoi il produit du C, installation, une première cartouche, la chaîne de compilation (métacommandes, XML de ROM et scripts de compilation générés), le BASIC sur la machine à mots (entiers 32 bits, chaînes sans ramasse-miettes, enregistrements), la boucle de jeu, les graphismes avec textures et sprites, les entrées, le son, les trois mêmes jeux, `DATA`, les fichiers d'inclusion et la carte mémoire, ainsi que la mémoire, l'assembleur en ligne et le débogage |
| [v32cxx/](v32cxx/README.fr.md) | [v32cxx], le transpileur de C++ vers C | Créer des jeux en C++ (et en C) : installation, la chaîne de compilation et ses directives, le langage tel que v32cxx le propose, classes et RAII, héritage et `virtual`, mémoire et allocateurs, la boucle de jeu et les scènes, les graphismes, les entrées, le son, les trois mêmes jeux, conteneurs et chaînes, le débogage, et les fonctionnalités avancées (mélanger C et C++, bibliothèques, assembleur en ligne, types natifs, v32io, le backend v32cc) |
| [v32csharp/](v32csharp/README.fr.md) | [v32csharp], le traducteur de C# vers C | Créer des jeux en C# : ce qu'est v32csharp et pourquoi il écrit du C, l'installation, une première cartouche, la chaîne de construction (lignes de cartouche, XML de ROM et scripts de construction générés), C# sur la machine à mots et ce qui est laissé de côté, classes, génériques, délégués et collections, les trois façons de gérer la mémoire (`v32.Delete`, une arène, un ramasse-miettes), la boucle de jeu, les scènes et les itérateurs comme scripts, graphismes et cartes de tuiles, entrées, son et musique V32SYNTH, les trois mêmes jeux, la carte mémoire et les exceptions, puis débogage et performances |
| [v32cc/](v32cc/README.fr.md) | [v32cc], le compilateur C | Créer des jeux en C : obtention et installation, une première cartouche à la main puis automatiquement, la chaîne de compilation (indications de cartouche, XML de ROM et scripts de compilation générés), le C sur la machine à mots, la boucle de jeu, les graphismes, les entrées, le son, les trois mêmes jeux, les données et la carte mémoire, les projets à plusieurs fichiers, la bibliothèque C, le remplacement du `compile` d'origine, le débogage, l'optimisation |
| [v32opt/](v32opt/README.fr.md) | [v32opt], l'optimiseur d'assembleur | Utiliser l'optimiseur quel que soit votre langage, en quatre parcours : le créateur de jeux (installation, une première optimisation, le jumeau optimisé des scripts de compilation générés, choisir un niveau, vérifier que la cartouche plus rapide est toujours le même jeu, trouver la passe qui l'a cassée, chaque langage), le lecteur qui connaît l'assembleur (lire la sortie, les passes à lucarne (peephole), sur fonction entière, de registres et de boucles), l'étudiant (l'optimiseur comme partenaire de travaux pratiques, des travaux pratiques avec corrigés), et le programmeur assembleur expérimenté (indications, écrire pour l'optimiseur, réglage fin, profils et bancs d'essai, débogage du code optimisé, l'intérieur de v32opt) |
| [v32sim/](v32sim/README.fr.md) | [v32sim], le débogueur et simulateur | Déboguer et tester des programmes Vircon32 sans fenêtre : ce que modélise v32sim et jusqu'où lui faire confiance, l'installer et choisir un BIOS, une première session (points d'arrêt, exécution pas à pas, trames entières, captures d'écran), examiner registres, mémoire, ports et manettes, points d'arrêt et points de surveillance, erreurs du CPU, débogage au niveau source en C, modifier registres, mémoire et code dans une session en cours, scripts batch et codes de sortie, entrées manette, clavier et souris scriptées, captures d'écran et écran texte, une suite de tests pour trois jeux, mesurer une trame (statistiques de trames, le profileur, comparer des compilations), accélérer les longues exécutions, la carte mémoire et la boîte aux lettres v32dev, valeurs Lua et tas de v32lua, symboles C, traces GPU et SPU, et V32TRACE pour les cartouches traduites, les scripts d'aide et les outils oracles construits sur la logique même de la console (que faire quand v32sim et l'émulateur ne sont pas d'accord), et un aide-mémoire |

Chaque série a la même forme : un index (`README.md`) avec l'ordre de lecture
et les conventions, des chapitres numérotés (`01-introduction.md`,
`02-installing.md`, ...), chacun se terminant par une ligne *précédent · index · suivant*,
et un dossier `examples/` contenant chaque programme complet des
chapitres avec ses ressources et le script qui les génère.

## La chaîne d'outils en un coup d'œil

Une cartouche Vircon32 (`.v32`) est un programme accompagné des textures et des sons qu'il
utilise. Les outils officiels et les outils de la communauté s'articulent ainsi :

```mermaid
flowchart LR
    lua[".lua"] -->|v32lua| asm
    c[".c"] -->|"v32cc / compile"| asm
    cpp[".cpp"] -->|v32cxx| c
    bas[".bas"] -->|V32BASIC| c
    cs[".cs"] -->|v32csharp| c
    asm[".asm"] -->|"v32opt (facultatif)"| asm
    asm -->|"v32as / assemble"| vbin[".vbin"]
    png[".png"] -->|png2vircon| vtex[".vtex"]
    wav[".wav"] -->|wav2vircon| vsnd[".vsnd"]
    img[".jpg, .gif, ..."] -->|MEDIAtoVIRCON| vtex
    snd[".mp3, .ogg, ..."] -->|MEDIAtoVIRCON| vsnd
    vbin --> packrom
    vtex --> packrom
    vsnd --> packrom
    xml["définition de ROM .xml"] --> packrom
    packrom --> v32["cartouche .v32"]
    v32 --> emu["émulateur Vircon32"]
    v32 --> emu2["v32emu (bureau, navigateur)"]
    v32 --> sim["v32sim (débogueur)"]
```

| Outil | Rôle | Où |
| --- | --- | --- |
| `assemble` | assembleur officiel : `.asm` vers `.vbin` | [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| `compile` | compilateur C officiel : `.c` vers `.asm` | DevTools |
| `png2vircon` | image PNG vers texture `.vtex` | DevTools |
| `wav2vircon` | son WAV vers `.vsnd` | DevTools |
| `packrom` | XML de définition de ROM + `.vbin` + textures + sons vers une cartouche `.v32` | DevTools |
| Émulateur Vircon32 | lit les cartouches `.v32` | [Emulator](https://github.com/vircon32/ComputerSoftware/releases) |
| [v32as] | assembleur et éditeur de liens (`v32asld`) : un remplaçant direct de `assemble` avec un préprocesseur de macros, XML de ROM et scripts de compilation générés, objets, listings et sortie de débogage | v32tools |
| [v32cc] | compilateur C : le dialecte d'origine et le C ISO, compilation séparée, une bibliothèque C | v32tools |
| [v32cxx] | transpileur de C++ vers C (`v32c++`, `v32c`) | v32tools |
| [V32BASIC] | traducteur BASIC : un dialecte QBasic avec sprites, son et sauvegardes sur carte mémoire, vers du C pour v32cc | v32tools |
| [v32lua] | compilateur Lua : `.lua` (ou cartouches PICO-8 / TIC-80) vers `.asm`, XML de ROM et scripts de compilation | v32tools |
| [v32csharp] | traducteur C# : un sous-ensemble de C# vers du C pour v32cc | v32tools |
| [v32opt] | optimiseur à lucarne (peephole) et par flot de données pour l'assembleur généré | v32tools |
| [v32sim] | débogueur et simulateur en mode texte : points d'arrêt, points de surveillance, exécutions sans fenêtre, captures d'écran, profilage | v32tools |
| [v32emu] | émulateur pour le bureau et le navigateur web, avec le débogueur de v32sim et les périphériques de v32io ; sa version web a un [IDE](v32emu-ide.fr.md) qui réunit tous ces outils | v32tools |
| [v32io] | bibliothèques clavier, souris, stockage et série pour les périphériques Vircon32 | v32tools |
| [MEDIAtoVIRCON] | convertisseur de médias : autres formats d'image et de son (JPEG, GIF, MP3, Ogg, FLAC, ...) vers `.vtex` / `.vsnd`, avec FFmpeg | v32tools |

Le méta-projet [v32tools](https://github.com/wedge1020/v32tools) compile,
teste et installe en une seule fois n'importe quelle sélection des outils de la communauté.

## Conventions communes à tous les documents

- **Machine adressée par mots.** Vircon32 n'a pas d'octets : chaque adresse, taille
  et quantité s'exprime en mots de 32 bits sauf mention contraire dans un document (la RAM fait 4M
  mots, soit 16 Mo).
- **Écran.** 640 x 360 pixels, origine en haut à gauche, x vers la droite, y
  vers le bas, 60 trames par seconde.
- **Les couleurs** s'écrivent `0xAABBGGRR` : l'alpha dans l'octet de poids fort, le rouge dans
  l'octet de poids faible.
- **Versions.** Chaque série nomme la version de son outil qu'elle
  décrit. La référence décrit les DevTools officiels v26.11.05.
- **Sorties réelles.** Les commandes et leurs sorties sont copiées d'exécutions réelles.
  Les programmes d'exemple ont été compilés et exécutés avec des entrées scriptées dans [v32sim] ; lorsqu'un
  chapitre n'a pas pu vérifier quelque chose (une plateforme), il le dit.
- **Les remarques** utilisent les encadrés de GitHub : *Note* pour une chose bonne à savoir, *Tip*
  pour une meilleure façon de faire, *Important* pour une chose qui peut poser problème,
  *Warning* pour une chose qui peut faire perdre du travail.

## Organisation du dépôt

```text
README.md        this overview
asmref.md        the Vircon32 assembly language and hardware reference
v32emu-ide.md    following along in the IDE of v32emu, in a browser
library.json     the list of pages and examples for that IDE (make library writes it)
images/          the reference's figures (from the specification documents)
v32as/           the v32as tutorial series and its examples/
v32lua/          the v32lua tutorial series, API references and examples/
V32BASIC/        the V32BASIC tutorial series and its examples/
v32cxx/          the v32cxx tutorial series and its examples/
v32csharp/           the v32csharp tutorial series and its examples/
starfall.md      the shared spec of the scroller game (identical in every series)
v32cc/           the v32cc tutorial series and its examples/
v32opt/          the v32opt tutorial series and its examples/
v32sim/          the v32sim tutorial series and its examples/
tools/           checklinks.py (links and #anchors), checki18n.py (translations), stampversion.py (tool versions),
                 library.py (library.json), site.py (the web pages)
.github/         the workflow that publishes the web pages
*.es.md *.fr.md  the Spanish and French translation beside every page
Makefile         version, archive, check
VERSION          the version of this repository
```

## Maintenir ce dépôt

```sh
make check        # chaque lien relatif et chaque #ancre se résout, et les traductions sont à jour (python3)
make library      # après avoir ajouté ou renommé une page ou un exemple : réécrit library.json (make check dit quand)
make library-zip  # ../v32ref-library-YYYYMMDD.zip : pages et exemples en un seul fichier, pour l'IDE sans serveur
make site         # ../v32ref-site : les pages web avec l'IDE, telles que .github/workflows/pages.yml les publie
make examples     # compile chaque exemple v32as, v32cc, v32cxx, v32csharp, v32lua et V32BASIC (nécessite les outils de chaque série dans le PATH)
make clean        # supprime les produits de compilation des exemples
make version      # appose la version de v32ref (VERSION) et indique les versions d'outils que décrivent les documents
make version VERSION=20261201-dev   # fixe d'abord une nouvelle version de v32ref, puis l'appose
make version v32lua=20261130-release            # les documents décrivent désormais cette version de v32lua
make version v32as=20261201-dev v32sim=20261201-dev devtools=v26.12.01   # plusieurs à la fois
make version v32lua=20261130-release DRY=1      # liste seulement ce qui changerait
make archive      # ../v32ref-project-YYYYMMDD.zip (la date de la version)
```

`make version` distingue deux sortes de versions. La version propre de v32ref
(`VERSION`, `YYYYMMDD-status`) est apposée dans ce fichier. La version de
chaque outil que décrivent les documents est enregistrée dans `TOOLVERSIONS` (une paire
`tool version` par ligne ; les outils `v32as`, `V32BASIC`, `v32cc`, `v32cxx`, `v32csharp`, `v32lua`,
`v32opt`, `v32sim`, `v32io`, `MEDIAtoVIRCON` sous la forme `YYYYMMDD-status`, et `devtools` sous la forme
`vYY.MM.DD`). Donner un nom d'outil comme variable lance `tools/stampversion.py`,
qui réécrit, dans chaque `*.md` (et dans les lignes de commentaire des sources d'exemple),
uniquement une version liée au nom de cet outil : `v32lua <version>`,
v32lua `` `<version>` ``, `v32lua version <version>`,
`v32lua (<version>)`, les lignes de sortie de `--version`, les lignes de tableau et
`v32lua-<version>-linux.zip`. Il laisse intactes les versions des autres outils, les dates seules
et les seuils (« before <version> », « <version> and later »), ainsi
qu'une version précédée de mots d'historique (« since v32sim <version> »,
« Before v32cc <version> », « This needs v32cc <version> », « new in v32lua
<version> »), qui désigne la version où quelque chose a changé. Il liste
chaque fichier modifié avec un décompte, et affiche toute occurrence restante de
l'ancienne version qu'il n'a pas touchée, pour que vous la vérifiiez à la main. Pour `devtools`,
seule la version enregistrée est remplacée, de sorte qu'un historique comme « Dev Tools
vOLD was the newest » reste tel quel. Une version mal formée est refusée. Lancer
`python3 -I tools/stampversion.py --dry-run v32lua=...` fait la même chose que `DRY=1`.

Chaque page a, à côté d'elle, une traduction espagnole (`NOM.es.md`) et une
traduction française (`NOM.fr.md`), et une ligne de langues en tête relie les
trois. Les liens d'une traduction pointent vers des pages de la même langue.
Quand vous modifiez une page, reportez la modification dans les deux
traductions : `make check` lance `tools/checki18n.py`, qui signale une
traduction manquante, une ligne de langues incorrecte et une traduction dont
les titres ou les blocs de code ne correspondent plus à la page anglaise.
`make version` estampille la ligne de version des trois README, et
`tools/stampversion.py` reconnaît aussi la formulation espagnole et française
autour de la version d'un outil.

Les pages web viennent de la branche `main` du dépôt : `.github/workflows/pages.yml` les produit avec `tools/site.py` et les publie
avec GitHub Pages (Settings, Pages, Source: GitHub Actions). Tant que `main` n'a pas de version avec ces pages, un envoi (push) sur `dev` les publie ; pour cela, `dev` doit être autorisée dans Settings, Environments, `github-pages`. L'IDE n'est pas copié dans ce dépôt ; les pages le chargent depuis les
pages de [v32emu] elles-mêmes, qui se trouvent à côté d'elles à `wedge1020.github.io/v32emu/`.

Les corrections et nouveaux contenus sont les bienvenus sous forme d'issues ou de pull requests.
Garder chaque exemple compilable avec les outils actuels est la meilleure
vérification du texte ; merci donc de compiler les exemples (et de lancer `make check`)
avant d'envoyer une modification.

[v32as]: https://github.com/wedge1020/v32as
[v32cc]: https://github.com/wedge1020/v32cc
[v32cxx]: https://github.com/wedge1020/v32cxx
[v32lua]: https://github.com/wedge1020/v32lua
[V32BASIC]: V32BASIC/README.fr.md
[v32csharp]: https://github.com/wedge1020/v32csharp
[v32emu]: https://github.com/wedge1020/v32emu
[v32opt]: https://github.com/wedge1020/v32opt
[v32sim]: https://github.com/wedge1020/v32sim
[v32io]: https://github.com/wedge1020/v32io
[MEDIAtoVIRCON]: https://github.com/wedge1020/MEDIAtoVIRCON
