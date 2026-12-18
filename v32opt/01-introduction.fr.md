[English](01-introduction.md) | [Español](01-introduction.es.md) | **Français**

# 1. Introduction

> **Parcours :** tout le monde. Aucun assembleur nécessaire ; les encadrés marqués *pour les lecteurs d'assembleur* peuvent être sautés.

Ce chapitre explique ce qu'est v32opt, ce qu'un optimiseur fait à un programme et ce qu'il promet de ne pas faire, pourquoi rendre un programme Vircon32 « plus rapide » revient à exécuter moins d'instructions, l'unique règle qui accompagne tout optimiseur, les niveaux d'optimisation en une phrase chacun, et la place de v32opt parmi les autres outils. Il n'y a encore rien à taper : le chapitre [2](02-installing.fr.md) installe l'outil et le chapitre [3](03-first-optimization.fr.md) le lance.

## Sommaire

- [Ce qu'est v32opt](#ce-quest-v32opt)
- [Ce que fait un optimiseur, en un exemple](#ce-que-fait-un-optimiseur-en-un-exemple)
- [Ce que « plus rapide » veut dire sur cette machine](#ce-que--plus-rapide--veut-dire-sur-cette-machine)
- [L'unique règle](#lunique-règle)
- [Les niveaux en une phrase chacun](#les-niveaux-en-une-phrase-chacun)
- [Ce qu'il lit, et comment il sait ce qu'il peut changer](#ce-quil-lit-et-comment-il-sait-ce-quil-peut-changer)
- [La place de v32opt dans la chaîne d'outils](#la-place-de-v32opt-dans-la-chaîne-doutils)
- [Ce que v32opt ne fait pas](#ce-que-v32opt-ne-fait-pas)
- [Quatre lecteurs, un outil](#quatre-lecteurs-un-outil)

## Ce qu'est v32opt

Tous les langages utilisables sur Vircon32 aboutissent au même endroit. Un compilateur (le `compile` officiel pour le C, [v32cc](../v32cc/README.fr.md) pour le C, [v32cxx](../v32cxx/README.fr.md) pour le C++, [v32lua](../v32lua/README.fr.md) pour Lua) traduit votre source en **assembleur** : un fichier texte contenant les instructions propres à la console, une par ligne, comme `mov R0, [BP-1]` (« copier un mot de la mémoire dans le registre R0 ») ou `iadd R2, R3` (« ajouter R3 à R2 »). Un assembleur transforme ce texte en code machine, qui va dans la cartouche.

Un compilateur est d'abord écrit pour être *correct*. Il traduit chaque morceau de votre programme isolément, d'une manière fixe, sans regarder ce qui précède ou ce qui suit. Le résultat fonctionne, mais il se répète : il range une valeur en mémoire et la relit aussitôt, ajoute zéro, saute à la ligne suivante, garde un compteur de boucle en mémoire et va le chercher à chaque tour. Certains compilateurs Vircon32 ne font délibérément aucune optimisation (v32cc en fait partie ; sa série [explique pourquoi](../v32cc/18-advanced-features.fr.md)) et laissent ce travail à un outil séparé.

**v32opt** est cet outil. Il lit un fichier d'assembleur, repère ces motifs, et écrit un nouveau fichier d'assembleur qui fait la même chose avec moins d'instructions :

```text
your source  -->  compiler  -->  game.asm  -->  v32opt  -->  gameOpt.asm  -->  assembler  -->  cartridge
```

Il travaille sur l'assembleur, donc il fonctionne pour tous les langages à la fois, et aussi sur l'assembleur que vous avez écrit à la main. C'est un programme en ligne de commande sans dépendances, écrit en C, pour Linux, macOS, Windows et les BSD.

## Ce que fait un optimiseur, en un exemple

Voici une ligne de C tirée du programme du chapitre 3, à l'intérieur d'une boucle qui s'exécute une fois pour chaque `i` :

```c
s += i; s += i * 3;
```

Le compilateur garde `s` et `i` en mémoire (à `[BP-2]` et `[BP-1]`, deux mots du cadre de pile de la fonction), donc il l'écrit en neuf instructions : deux chargements, une addition et un rangement pour `s += i`, puis la même chose, avec une multiplication, pour `s += i * 3` :

```asm
  mov R0, [BP-2]
  mov R1, [BP-1]
  iadd R0, R1
  mov [BP-2], R0
  mov R0, [BP-2]
  mov R1, [BP-1]
  imul R1, 3
  iadd R0, R1
  mov [BP-2], R0
```

v32opt en `-O2` en écrit quatre :

```asm
    mov R1, R3
    iadd R2, R3
  imul R1, 3
    iadd R2, R1
```

Deux choses se sont produites. D'abord, v32opt a prouvé que rien d'autre dans la fonction ne peut voir `s` et `i` en mémoire (aucun pointeur vers eux n'est jamais créé, donc rien d'autre ne peut les lire ou les modifier dans le dos de la fonction), et il les garde donc dans des registres : `s` dans R2, `i` dans R3. Tous leurs chargements et rangements disparaissent. Ensuite, les valeurs étant dans des registres, les allers-retours par R0 n'ont plus de raison d'être, et les additions vont directement dans R2. La boucle qui contient cette ligne est passée de 18 instructions par tour à 10, et le programme calcule exactement les mêmes nombres.

> [!NOTE]
> **Pour les lecteurs d'assembleur.** Les deux indentations du second listing ne sont pas décoratives : dans cette sortie, les lignes que v32opt a réécrites sont indentées de quatre espaces et celles qu'il a conservées de deux. Le chapitre [3](03-first-optimization.fr.md#ce-qui-a-changé) s'en sert, et le chapitre 9 montre la façon fiable de voir chaque changement : `-d`, qui écrit un commentaire pour chacun en nommant la passe qui l'a fait.

Un optimiseur, ce n'est que cela : de nombreuses petites réécritures de ce genre, chacune autorisée seulement quand on peut prouver qu'elle ne change pas ce que fait le programme. v32opt en compte une trentaine, appelées **passes**, et les exécute encore et encore jusqu'à ce qu'aucune ne trouve plus rien à faire.

## Ce que « plus rapide » veut dire sur cette machine

Sur un PC moderne, savoir si un programme est plus rapide qu'un autre est une question difficile : les caches, les pipelines et les prédicteurs de branchement font dépendre le temps d'une instruction de ce qui s'est exécuté avant. Sur Vircon32, c'est simple :

- **Chaque instruction prend exactement un cycle CPU.** Une multiplication coûte autant qu'une addition ; un chargement depuis la mémoire coûte autant qu'une copie de registre.
- **Une trame dispose de 250 000 cycles** (le CPU tourne à 15 millions de cycles par seconde, 60 trames par seconde ; [le système en chiffres](../asmref.fr.md#aide-mémoire-du-système)). Un jeu dont la trame en demande davantage tourne tout simplement à moins de 60 trames par seconde.
- **Une instruction occupe un mot de 32 bits, ou deux** quand elle porte une constante (un *immédiat*) comme le `3` de `imul R1, 3` ([taille des instructions](../asmref.fr.md#taille-des-instructions-et-formes-dopérandes)).

Pour cette console, « plus rapide » signifie donc **moins d'instructions exécutées**, et « plus petit » **moins de mots dans le programme**, et les deux se comptent exactement. Cela fait de Vircon32 un endroit exceptionnellement honnête pour regarder un optimiseur travailler : on peut prédire le gain d'une modification en comptant les lignes, et [v32sim](../v32sim/README.fr.md) peut confirmer la prédiction au cycle près. La partie IV de cette série s'appuie là-dessus.

Les deux objectifs ne s'accordent pas toujours. Certaines passes accélèrent une boucle en **recopiant** son corps plusieurs fois (moins de sauts et de tests par élément traité), ce qui agrandit le programme. Les niveaux ci-dessous sont en partie un choix entre les deux.

## L'unique règle

> [!IMPORTANT]
> **Ne livrez jamais une compilation optimisée à laquelle vous n'avez pas joué.**
>
> v32opt est sévèrement testé (des centaines de cas unitaires, une vérification qui s'assure qu'aucune passe n'utilise jamais un registre que le programme n'utilisait pas, et un banc qui exécute des programmes aléatoires avant et après optimisation et compare leur mémoire), et chacune de ses réécritures est conçue pour être sûre. Mais il réécrit votre programme, et votre programme est le seul cas que ses tests n'ont jamais vu. Traitez la cartouche optimisée comme une nouvelle compilation : jouez-y, comparez-la avec la version non optimisée, et conservez la version non optimisée.

C'est moins contraignant qu'il n'y paraît. Les scripts de compilation générés par les v32tools construisent déjà **les deux** cartouches côte à côte quand v32opt est installé (`game.v32` et `gameOpt.v32` : chapitre 4), et les chapitres 6 et 7 montrent comment les comparer et que faire quand elles diffèrent.

## Les niveaux en une phrase chacun

Vous choisissez la quantité de travail de v32opt avec un **niveau**, comme les options `-O` de la plupart des compilateurs. Rien ne se passe si vous ne le demandez pas.

| Niveau | En une phrase | Risque |
|---|---|---|
| `-O0` | Rien : le programme est recopié tel quel (le défaut). | aucun |
| `-O1` | Élimine le petit gaspillage local, quelques instructions à la fois. | très faible |
| `-O2` | Examine des fonctions entières : garde les variables dans des registres, supprime le code et les fonctions jamais utilisés, calcule à l'avance les résultats constants. | faible |
| `-O3` | Recopie aussi les petites fonctions dans leurs appelants et réécrit les boucles, échangeant de la taille contre de la vitesse. | modéré |
| `-Os` | `-O3` sans les réécritures de boucles, pour quand la cartouche est trop grosse. | modéré |

Chaque niveau contient ceux qui le précèdent, et n'importe quelle passe peut être activée ou désactivée par son nom (`-fno-inline`, par exemple). Le chapitre 5 traite du choix ; la réponse courte, pour l'instant, est **commencez par `-O2`**, et utilisez `-O3` quand une trame ne tient pas.

## Ce qu'il lit, et comment il sait ce qu'il peut changer

v32opt ne voit jamais que de l'assembleur, mais il le lit en sachant un peu d'où il vient :

| Source | Via | v32opt |
|---|---|---|
| C | le `compile` d'origine, ou v32cc | la cible principale : chaque passe est conçue autour de cette sortie |
| C++ | v32c++, puis un compilateur C | comme pour le C : l'assembleur *est* une sortie de compilateur C |
| Lua | v32lua | avec `-L lua`, qui informe les passes des valeurs étiquetées de Lua |
| assembleur écrit à la main | vous | fonctionne, gagne moins (le [chapitre 17](17-writing-assembly-for-the-optimizer.fr.md) explique pourquoi, et comment écrire pour lui) |
| une cartouche désassemblée | `unpackrom` + `disassemble` | pas sûr, à aucun niveau : tout changement de taille la casse ([chapitre 8](08-your-language.fr.md#pas-une-cartouche-désassemblée)) |

Les compilateurs marquent leurs fonctions, leurs cadres et leurs boucles de façon reconnaissable (étiquettes `__function_NAME:`, un cadre `push BP / mov BP, SP`, des étiquettes de boucle `.for_1_start:`), et les passes cherchent ces formes. Deux compilateurs plus récents vont plus loin : **v32cc** et **v32lua** écrivent des lignes de commentaire commençant par `;@` qui énoncent des faits que l'optimiseur ne pourrait sinon que deviner, comme « aucun pointeur n'est jamais créé vers cette variable » ou « cette fonction ne peut modifier que ces registres ». Ces **indications** (*hints*) ne sont que des commentaires : l'assembleur les ignore, et un programme qui n'en a pas est quand même optimisé correctement, simplement avec plus de prudence. Le chapitre 16 leur est consacré.

## La place de v32opt dans la chaîne d'outils

```mermaid
flowchart LR
    lua[".lua"] -->|v32lua| asm[".asm"]
    c[".c"] -->|"v32cc / compile"| asm
    cpp[".cpp"] -->|v32c++| c
    hand[".asm écrit à la main"] --> asm
    asm -->|v32opt| opt["NAMEOpt.asm"]
    asm -->|"v32as / assemble"| vbin[".vbin"]
    opt -->|"v32as / assemble"| vbinopt["NAMEOpt.vbin"]
    vbin --> packrom
    vbinopt --> packrom
    packrom --> v32["NAME.v32"]
    packrom --> v32opt["NAMEOpt.v32"]
    v32 --> run["émulateur / v32sim"]
    v32opt --> run
```

v32opt est optionnel à chaque étape : une cartouche construite sans lui est une cartouche correcte. Le schéma montre les deux compilations que font les scripts générés, ce qui est la façon la plus courante d'utiliser l'optimiseur. L'assembleur optimisé passe par le même assembleur que la version simple ; rien après v32opt n'a besoin de savoir qu'il est intervenu.

## Ce que v32opt ne fait pas

- **Il ne change pas votre algorithme.** Il retire le gaspillage du code écrit par le compilateur ; il ne peut pas transformer une façon lente de faire quelque chose en une façon rapide. Si une trame dépasse largement son budget, la correction est d'abord dans votre source.
- **Il ne compile ni n'assemble.** Il lit du texte d'assembleur et écrit du texte d'assembleur. Il vous faut toujours un compilateur (pour tout ce qui n'est pas de l'assembleur), un assembleur et `packrom`.
- **Il ne développe pas les macros.** `%macro`, `%if`, `%rep` et `%include` sont des constructions du préprocesseur. Si on les lui donne telles qu'écrites, v32opt traite chaque appel de macro comme du code qu'il ne voit pas, ce qui est sûr mais laisse le code autour de l'appel tel quel ; les scripts de compilation donnent à v32opt le fichier prétraité (chapitres 4 et 17).
- **Il ne devine pas les intentions.** Il ne change que ce dont il peut prouver que l'effet reste inchangé. Là où il ne peut pas le prouver (un saut calculé, de la mémoire qu'un pointeur pourrait atteindre, un registre qu'un appel pourrait modifier), il laisse le code tranquille. Manquer une optimisation est un échec délibéré et sûr ; le fichier `ISSUES` du projet recense ceux qui sont connus.
- **Il ne déplace pas les données.** Il ne relocalise jamais les adresses écrites sous forme de nombres, ce qui explique pourquoi les programmes désassemblés, où chaque adresse de donnée est un nombre, cassent dès que le code change de taille (chapitre 8).

## Quatre lecteurs, un outil

La suite de la série est organisée pour quatre types de lecteurs, décrits dans l'[index](README.fr.md#pour-qui--quatre-lecteurs) : le **créateur de jeux**, qui veut une cartouche plus rapide et ne lit pas l'assembleur (partie II) ; le **lecteur qui connaît l'assembleur**, qui veut savoir ce qui a changé et pourquoi c'était permis (partie III) ; l'**étudiant**, qui peut se servir de l'optimiseur pour apprendre l'assembleur (partie IV) ; et le **programmeur expérimenté en assembleur**, qui veut l'alimenter, l'orienter, le mesurer et le déboguer (partie V). Les chapitres 2 et 3 s'adressent à tout le monde.

Précédent : [Index](README.fr.md) · Haut : [Index](README.fr.md) · Suivant : [Installation](02-installing.fr.md)
