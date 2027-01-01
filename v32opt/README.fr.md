[English](README.md) | [Español](README.es.md) | **Français**

# Optimiser des programmes Vircon32 avec v32opt

Une série de tutoriels et de référence pour **v32opt**, l'optimiseur d'assembleur de la
console imaginaire [Vircon32](http://www.vircon32.com/). Les séries consacrées aux langages
dans ce dépôt vous apprennent à *écrire* une cartouche ; la [série v32sim](../v32sim/README.fr.md)
vous apprend à *regarder à l'intérieur*. Cette série porte sur l'étape intermédiaire, celle
que la plupart des compilations franchissent déjà sans qu'on le leur demande : un programme
qui lit l'assembleur écrit par votre compilateur et écrit un programme plus petit et plus
rapide qui fait la même chose.

Cette série fait partie de **v32ref**, une collection plus large de documentation et de
tutoriels pour les v32tools : voir la [présentation générale](../README.fr.md). La machine est
documentée une seule fois, dans la [référence du langage d'assemblage](../asmref.fr.md), et les
chapitres y renvoient.

> [!NOTE]
> **État :** les 21 chapitres sont écrits et suivent v32opt `20270101-release`.

> [!TIP]
> **Essayez-la dans votre navigateur**, sans rien installer : [wedge1020.github.io/v32ref/v32opt](https://wedge1020.github.io/v32ref/v32opt/) affiche cette série à côté d'un éditeur et de l'émulateur, avec l'optimiseur activé. [Comment suivre les tutoriels](../v32emu-ide.fr.md).

## Sommaire

- [Pour qui : quatre lecteurs](#pour-qui--quatre-lecteurs)
- [Ordre de lecture](#ordre-de-lecture)
- [Comment lire les blocs de code](#comment-lire-les-blocs-de-code)
- [Conventions](#conventions)
- [Les outils en un coup d'œil](#les-outils-en-un-coup-dœil)
- [Contributions et corrections](#contributions-et-corrections)

## Pour qui : quatre lecteurs

v32opt est utilisé par des gens qui ne regardent jamais l'assembleur, et par des gens dont
c'est le métier de le lire. Plutôt que d'écrire pour une moyenne des deux, la série est
organisée en parcours, et chaque chapitre indique en tête à quels lecteurs il s'adresse.

| Lecteur | Vous... | Ce que vous apporte la série | Parcours |
|---|---|---|---|
| **Le créateur de jeux** | écrivez en C, C++ ou Lua (ou comptez le faire) et ne lisez pas l'assembleur | comment activer l'optimiseur, choisir un niveau, vérifier que la cartouche plus rapide est toujours votre jeu, et que faire quand ce n'est pas le cas ; aucun assembleur nécessaire | Parties I et II |
| **Le connaisseur de l'assembleur** | savez ce que sont un registre, un chargement et un saut, peut-être grâce à la [série v32as](../v32as/README.fr.md) | comment lire ce qu'a fait l'optimiseur, famille de passes par famille de passes, et pourquoi chaque changement est permis | Parties I à III |
| **L'étudiant** (et l'enseignant) | apprenez le langage d'assemblage | une façon d'utiliser l'optimiseur comme partenaire : prédire ce qu'il va faire, lancer une passe, expliquer la différence ; des travaux pratiques avec corrigés | Parties III et IV |
| **Le programmeur assembleur expérimenté** | savez lire la sortie et la juger | comment fournir à l'optimiseur ce dont il a besoin, le régler, le profiler, déboguer ce qu'il a produit, trouver la transformation unique qui a cassé un programme, et voir ses limites | Parties III et V |

Le parcours étudiant fait le pont entre les deux derniers. Un optimiseur est un ensemble
de petites affirmations précises sur l'assembleur (« ces deux instructions peuvent n'en
faire qu'une », « cette valeur n'est plus jamais lue », « ce mot de mémoire peut vivre dans
un registre »), dont chacune doit être *prouvée* avant qu'il n'agisse. Le regarder faire ces
affirmations une à une, et les vérifier, est un bon moyen d'apprendre ce que signifient les
instructions ; essayer de le battre est un bon moyen d'apprendre ce qui rend le code rapide
sur cette machine.

## Ordre de lecture

Tout le monde lit les chapitres 1 à 3. Ensuite, suivez votre parcours ; les parties sont
écrites pour qu'un créateur de jeux puisse s'arrêter après la partie II sans rien perdre.

| # | Document | Parcours | Contenu |
|---|---|---|---|
| | **Partie I : Premiers pas** | tout le monde | |
| 1 | [Introduction](01-introduction.fr.md) | tout le monde | Ce qu'est un optimiseur, ce que v32opt fait et ne fait pas, la règle unique, les niveaux en une phrase chacun, pourquoi « plus rapide » sur Vircon32 veut dire « moins d'instructions », la place de v32opt dans la chaîne d'outils, les quatre parcours |
| 2 | [Installation](02-installing.fr.md) | tout le monde | Un zip de version ou une compilation depuis les sources (make ou CMake), l'installation avec les scripts d'aide, le manuel en trois langues, `PATH`, les suites de tests, une liste de vérification, le dépannage |
| 3 | [Une première optimisation](03-first-optimization.fr.md) | tout le monde | L'assembleur d'un petit programme C de `-O0` à `-Os` : le fichier de sortie, `-v` et `-t`, ce qui a rétréci, une boucle passée de 18 instructions par tour à 10, la règle unique en pratique |
| | **Partie II : L'optimiseur dans votre compilation** | créateur de jeux | |
| 4 | [Le jumeau optimisé](04-the-optimized-twin.fr.md) | créateur de jeux | Vous l'utilisez peut-être déjà : le `NAMEOpt.v32` que produisent les scripts de compilation générés par v32as, v32cc, v32c++ et v32lua, Pong compilé de trois façons, `NO_OPT`, `V32OPT` et `V32OPT_FLAGS`, un optimiseur absent ou en échec, les Makefiles, garder les deux cartouches |
| 5 | [Choisir un niveau](05-choosing-a-level.fr.md) | créateur de jeux | `-O1` à `-O3` et `-Os` en pratique : quatre jeux mesurés en taille et en cycles par trame, un script qui mesure chaque niveau de votre propre jeu, la trame moyenne et la pire trame, quand un programme plus gros est le plus rapide, une table de décision |
| 6 | [Est-ce encore mon jeu ?](06-is-it-still-my-game.fr.md) | créateur de jeux | Jouer aux deux versions, la même exécution deux fois dans v32sim (entrée, graine, horloge), comparer ce que chaque trame a dessiné et joué, les captures d'écran, la différence attendue (une version brute qui perd des trames), l'entrée et les trames perdues, à quoi ressemble une vraie différence |
| 7 | [Quand quelque chose casse](07-when-something-breaks.fr.md) | créateur de jeux | Une vraie casse, Bounce, du symptôme au niveau, du niveau à la passe (`-fno-NAME`), de la passe au changement unique (`--trigger-max`, `-d`), mon code ou l'optimiseur ?, garder une passe désactivée dans votre compilation, écrire un rapport de bogue |
| 8 | [Votre langage et v32opt](08-your-language.fr.md) | créateur de jeux | Ce que chaque compilateur dit à l'optimiseur (l'en-tête `;@hints`), mesuré : le C via le `compile` d'origine et via v32cc (et son `-O1`), le C++ via v32c++, Lua (`-L lua` et l'en-tête), l'assembleur écrit à la main, et une cartouche désassemblée qui casse |
| | **Partie III : Lire le travail de l'optimiseur** | connaisseurs de l'assembleur, étudiants, expérimentés | |
| 9 | [Lire la sortie](09-reading-the-output.fr.md) | connaisseurs de l'assembleur | Le modèle de coût (un cycle par instruction, les immédiats coûtent un mot), `-t`, `-d` et ses commentaires `[DEBUG pass]`, ce que `-d` ne montre pas, les nouvelles étiquettes, les lignes `;@`, comparer deux niveaux, compter une boucle à la main et la vérifier dans v32sim au cycle près |
| 10 | [Les passes à lucarne](10-the-peephole-passes.fr.md) | connaisseurs de l'assembleur | Les dix-sept passes de `-O1` par familles : paires et déplacements, transmission et rechargements, algèbre et réduction de force, sauts, registres morts et copies, avec un avant-après pour chacune |
| 11 | [Analyse de la fonction entière](11-whole-function-analysis.fr.md) | connaisseurs de l'assembleur | Le graphe de flot de contrôle et la vivacité de `-O2`, les sous-expressions communes, les fonctions mortes, le repliement de constantes entre blocs, la suppression du pointeur de cadre, et `--dot` pour dessiner le graphe |
| 12 | [Des registres au lieu de la mémoire](12-registers-instead-of-memory.fr.md) | connaisseurs de l'assembleur | La promotion des variables locales et des variables de boucle, la convention d'appel (à qui sont ces registres ?), ce qui garde une variable en mémoire, `;@home` |
| 13 | [Intégration en ligne et boucles](13-inlining-and-loops.fr.md) | connaisseurs de l'assembleur | `-O3` : intégration en ligne, inversion de boucle, déroulage complet et partiel, repliement de l'indice, réduction de force par pointeur, immédiats répétés, et pourquoi `-O3` peut être plus gros |
| | **Partie IV : Apprendre l'assembleur avec v32opt** | étudiants, enseignants | |
| 14 | [L'optimiseur, partenaire de travaux pratiques](14-the-optimizer-as-a-lab-partner.fr.md) | étudiants | Prédire, lancer, expliquer : une passe à la fois avec `-f`, avancer de transformation en transformation avec `--trigger-max`, lire `-d`, mesurer avec v32sim, battre l'optimiseur à la main ; notes pour les enseignants |
| 15 | [Travaux pratiques](15-labs.fr.md) | étudiants | Sept exercices gradués, de « quelles instructions disparaissent ? » à « la boucle que l'optimiseur ne peut pas améliorer », avec les fichiers et les corrigés détaillés dans [examples/ch15-labs/](examples/ch15-labs/) |
| | **Partie V : Travailler avec l'optimiseur** | expérimentés | |
| 16 | [Ce que les compilateurs disent à l'optimiseur](16-what-compilers-tell-the-optimizer.fr.md) | expérimentés | Les indications `;@` : la convention d'appel, les mots du cadre qui s'échappent, `noinline`, `volatile`, `inline` et `#pragma unroll`, les écrire à la main |
| 17 | [Écrire de l'assembleur pour l'optimiseur](17-writing-assembly-for-the-optimizer.fr.md) | expérimentés | Les formes que reconnaissent les passes, ce qui les fait abandonner, mettre du code hors de sa portée, mélanger code écrit à la main et code compilé |
| 18 | [Réglages, profils et bancs d'essai](18-tuning-profiles-and-benchmarks.fr.md) | expérimentés | Les limites des boucles, `-O3` guidé par un profil avec `v32prof.py`, `bench.py`, `--tune`, comparer compilateurs et langages sur un même travail |
| 19 | [Déboguer du code optimisé](19-debugging-optimized-code.fr.md) | expérimentés | Les marqueurs de source et les enregistrements de variables à travers les passes, `--check-src` et `--check-vars`, avancer pas à pas dans une version optimisée avec v32sim, le graphe de flot de contrôle |
| 20 | [Au cœur de v32opt](20-inside-v32opt.fr.md) | expérimentés | La boucle jusqu'au point fixe et l'ordre des passes, les suites de tests (unitaires, lint, différentielles), trouver une mauvaise compilation dans l'optimiseur lui-même, signaler et contribuer |
| 21 | [Aide-mémoire](21-quick-reference.fr.md) | tout le monde | Chaque option, niveau, nom de passe, réglage, indication et code de sortie en quelques pages |
| | [examples/](examples/README.fr.md) | | Les fichiers des chapitres |

```mermaid
flowchart LR
    c1[1 Introduction] --> c2[2 Installation] --> c3[3 Première optimisation]
    c3 --> p2
    c3 --> p3
    subgraph p2 [Partie II : dans votre compilation]
        c4[4 Le jumeau] --> c5[5 Niveaux] --> c6[6 Encore mon jeu ?] --> c7[7 Quand ça casse] --> c8[8 Votre langage]
    end
    subgraph p3 [Partie III : lire le travail]
        c9[9 Lire la sortie] --> c10[10 Passes à lucarne] --> c11[11 Fonctions entières] --> c12[12 Registres] --> c13[13 Intégration et boucles]
    end
    p3 --> p4
    p3 --> p5
    subgraph p4 [Partie IV : apprendre avec lui]
        c14[14 Partenaire de TP] --> c15[15 Travaux pratiques]
    end
    subgraph p5 [Partie V : travailler avec lui]
        c16[16 Indications] --> c17[17 Écrire pour lui] --> c18[18 Réglages] --> c19[19 Débogage] --> c20[20 Au cœur de v32opt]
    end
    p4 -.-> p5
```

## Comment lire les blocs de code

- **Les blocs `sh`** sont pour Linux et macOS (et le shell MSYS2 sous Windows). Une
  ligne qui commence par `$ ` est une commande que vous tapez, suivie de sa sortie ;
  quand il n'y a pas de `$`, le bloc est un script ou une liste de commandes.
- **Les blocs `asm`** sont de l'assembleur Vircon32 : la sortie du compilateur, ou celle de v32opt.
  Quand un bloc est raccourci (lignes de commentaire `;@` omises, ou une seule
  fonction montrée), le texte le dit.
- **Les blocs `text`** sont d'autres sorties.
- **Les blocs `c`, `cpp` et `lua`** sont les sources dont vient l'assembleur.
- **Les blocs `mermaid`** sont des diagrammes, dessinés par GitHub quand vous affichez la page.

Les notes figurent dans des encadrés : *Remarque* pour quelque chose qu'il vaut la peine de savoir, *Astuce* pour une meilleure façon de faire,
*Important* pour quelque chose qui peut causer des problèmes, *Attention* pour quelque chose qui
peut faire perdre du travail.

Chaque chapitre se termine par une ligne de liens : chapitre précédent, cet index, chapitre
suivant.

## Conventions

- **Version.** La série décrit **v32opt `20270101-release`**. Lancez
  `v32opt --version` pour voir ce que vous avez ; ce qui a changé entre les versions se trouve dans le
  [CHANGES](https://github.com/wedge1020/v32opt/blob/main/CHANGES.md) du projet.
- **Source de vérité.** Ces chapitres enseignent ; les documents du projet lui-même sont la
  référence : le [README](https://github.com/wedge1020/v32opt/blob/main/README.md) de v32opt
  décrit chaque passe, [USAGE](https://github.com/wedge1020/v32opt/blob/main/USAGE.md)
  est son propre guide en langage simple, `doc/` contient les notes techniques, `ISSUES` les
  limites connues, et `man v32opt` chaque option. Quand un détail ici semble
  contredire l'outil, faites confiance à l'outil et signalez-le.
- **Instructions, mots et cycles.** Chaque instruction Vircon32 prend un cycle du
  processeur, et une trame en compte 250 000 ; une instruction occupe un mot de 32 bits, ou
  deux quand elle porte une valeur immédiate. Donc « moins d'instructions exécutées » *veut dire*
  « plus rapide », et « moins de mots » veut dire « plus petit ». Le chapitre 1
  [explique](01-introduction.fr.md#ce-que--plus-rapide--veut-dire-sur-cette-machine) pourquoi cela
  fait de la console un lieu exceptionnellement honnête pour étudier un optimiseur.
- **Machine adressée par mots.** Vircon32 n'a pas d'octets : chaque adresse et chaque
  taille se compte en mots de 32 bits.
- **De vraies sorties.** Chaque sortie de commande d'un chapitre a été produite par les outils
  nommés ci-dessus, sous Linux. Quand une étape n'a pas pu être lancée (une plateforme, un outil
  indisponible au moment où le chapitre a été écrit), le chapitre le dit, et quand un
  chiffre a été compté à partir d'un listing plutôt que mesuré lors d'une exécution, il le dit
  aussi.

## Les outils en un coup d'œil

| Outil | Rôle | Nécessaire ? | Où |
|---|---|---|---|
| **v32opt** | l'optimiseur | oui | [github.com/wedge1020/v32opt](https://github.com/wedge1020/v32opt) |
| un compilateur | écrit l'assembleur que lit v32opt : v32cc, le `compile` d'origine, v32c++ (via un compilateur C), v32lua | à partir de la partie II (le chapitre 3 apporte son propre assembleur) | les [v32tools](https://github.com/wedge1020/v32tools), les [DevTools](https://github.com/vircon32/ComputerSoftware/releases) |
| un assembleur et `packrom` | transforment l'assembleur optimisé en cartouche : v32as ou l'`assemble` d'origine | à partir de la partie II | les v32tools, les DevTools |
| **v32sim** | lance les deux versions sans affichage, compte leurs cycles, compare leurs résultats | pour vérifier et mesurer (chapitres 5, 6, 14 et suivants) | [github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim) |
| l'émulateur Vircon32 | pour jouer aux deux versions | pour jouer | [Emulator](https://github.com/vircon32/ComputerSoftware/releases) |
| Python 3 | `v32prof.py`, `bench.py` et les bancs de test | chapitres 18 à 20 | votre système |

## Contributions et corrections

Si une sortie ici ne correspond pas à ce qu'affiche votre v32opt, ou si une explication ne
correspond pas à ce qu'il fait, ouvrez une *issue* ou une *pull request* sur le dépôt
v32ref. Les entrées de chaque chapitre sont dans [examples/](examples/README.fr.md), donc chaque
exécution peut être refaite avec un v32opt plus récent et comparée.

Suivant : [Introduction](01-introduction.fr.md) · Niveau supérieur : [présentation générale de v32ref](../README.fr.md)
