[English](01-introduction.md) | [Español](01-introduction.es.md) | **Français**

# 1. Introduction

Ce chapitre explique pour quelle machine vous programmez, ce qu'est `v32cc` et quel est son rapport avec l'outil `compile` livré avec Vircon32, comment un fichier C devient une cartouche, ce qu'apporte v32cc, pourquoi le C est un bon langage pour une console aussi petite, et quel programme fait quel travail entre votre fichier `.c` et l'écran. Il n'y a presque pas encore de code à taper ; c'est au chapitre [3](03-hello-world.fr.md) que vous construirez quelque chose. Si vous connaissez déjà Vircon32 et voulez vous lancer, passez directement à l'[installation](02-installing.fr.md).

Vous n'avez pas besoin de connaître Vircon32, son processeur ni le langage d'assemblage. Il vous faut en revanche savoir lire et écrire du C simple : variables, fonctions, `if` et boucles, tableaux, structures et pointeurs. Cette série enseigne *le C avec v32cc sur Vircon32*, et non le C à partir de zéro. Elle consacre son temps à ce qui est différent ici : ce que la machine fait de vos types, ce en quoi le compilateur transforme votre code, et ce que font les outils qui l'entourent.

## Sommaire

- [Ce qu'est Vircon32](#ce-quest-vircon32)
- [Ce qu'est v32cc](#ce-quest-v32cc)
  - [Son rapport avec le compile d'origine](#son-rapport-avec-le-compile-dorigine)
- [D'un fichier .c à une cartouche](#dun-fichier-c-à-une-cartouche)
- [Ce qu'apporte v32cc](#ce-quapporte-v32cc)
- [Pourquoi le C sur cette machine](#pourquoi-le-c-sur-cette-machine)
- [Les rouages](#les-rouages)
- [Ce que devient une fonction C](#ce-que-devient-une-fonction-c)
- [Ce que v32cc ne fait pas](#ce-que-v32cc-ne-fait-pas)

## Ce qu'est Vircon32

Vircon32 est une *console imaginaire* (*fantasy console*) : une console de jeu qui n'a jamais été fabriquée comme produit, définie à la place par une spécification, avec des émulateurs qui l'implémentent. La machine est petite, simple et entièrement spécifiée, si bien que vous pouvez la comprendre en totalité. La [série sur l'assembleur](../v32as/01-introduction.fr.md#ce-quest-vircon32) la décrit en détail et la [référence de l'assembleur](../asmref.fr.md) est la référence matérielle complète. Voici les chiffres dont un programmeur C a besoin (voir l'[aide-mémoire du système](../asmref.fr.md#aide-mémoire-du-système)) :

| | |
|---|---|
| Processeur | 32 bits, 15 millions de cycles par seconde ; à 60 trames par seconde, cela fait **250 000 cycles par trame** |
| Écran | **640 x 360** pixels, **60 trames par seconde** |
| Mémoire | RAM de 4M mots (16 Mo) ; une ROM de cartouche jusqu'à 128M mots (512 Mo) ; le BIOS (lecture seule) |
| GPU | dessine des *régions* rectangulaires de *textures* (jusqu'à 256 textures par cartouche, chacune jusqu'à 1024 x 1024 pixels) ; un budget de pixels par trame de neuf écrans complets ([le GPU](../asmref.fr.md#gpu)) |
| SPU | la puce sonore : **16 canaux**, 44 100 Hz, jusqu'à 1024 sons par cartouche ([le SPU](../asmref.fr.md#spu)) |
| Manettes | **4 manettes**, numériques : croix directionnelle, A, B, X, Y, L, R et Start ([entrées](../asmref.fr.md#input)) |
| Carte mémoire | **256k mots** (1 Mo) pour les parties sauvegardées ([la carte](../asmref.fr.md#memcard)) |
| Cartouche | un fichier `.v32` : le programme, les textures (`.vtex`) et les sons (`.vsnd`) ([ROM V32 empaquetée](../asmref.fr.md#rom-v32-empaquetée)) |

Cinq propriétés façonnent un programme C pour cette machine.

**Tout est un mot de 32 bits.** Il n'y a pas d'octets. Une adresse machine désigne un mot, et toutes les tailles se comptent en mots. En C, cela signifie que `char`, `short`, `int`, `long long`, `float`, `double` et tout pointeur occupent **un mot**, et `sizeof` le confirme. Une chaîne occupe un mot par caractère. Le programme ci-dessous, `examples/intro/sizes.c`, dessine un tableau des tailles, pour que vous n'ayez pas à le croire sur parole :

![Les tailles des types scalaires, d'un tableau et de quelques structures, toutes comptées en mots](images/ch01-sizes.png)

Une structure, ce sont ses membres disposés dans l'ordre, un mot chacun (`struct Flags` : 2, `struct Sprite` : 4), et une structure qui en contient une autre fait la somme (`struct Enemy` est une `struct Sprite` plus un mot : 5). Le chapitre [5](05-c-on-vircon32.fr.md) s'appuie sur ces bases.

**Il n'y a que des entiers et des flottants.** Le processeur fait de l'arithmétique entière sur 32 bits et de l'arithmétique à virgule flottante sur 32 bits en matériel. Il n'y a ni entier de 64 bits ni flottant de 64 bits : v32cc lit `long long` comme un entier de 32 bits (avec un avertissement, visible dans la compilation de `sizes.c`) et `double` comme un `float`.

**Il n'y a pas de système d'exploitation.** La console lance un petit programme appelé le *BIOS*, qui affiche un logo et passe la main à votre cartouche. À partir de là, votre code possède la machine. Il communique avec le GPU, le SPU et les manettes via des fonctions des en-têtes d'origine (`video.h`, `input.h`, ...), qui lisent et écrivent les ports d'E/S du matériel, et il gère lui-même le temps.

**La trame est l'unité de temps.** Un jeu est une boucle. Chaque passage lit les entrées, met à jour le jeu, dessine, puis appelle `end_frame()`, qui attend le début de la trame suivante. Si le travail prend plus de 250 000 cycles, la trame est en retard et le jeu ralentit. [Comment se déroule une trame](../asmref.fr.md#déroulement-dune-trame) le décrit précisément, et le chapitre [6](06-game-loop-and-timing.fr.md) l'aborde du côté du C.

**La mémoire se trouve à quatre endroits.** La RAM (lecture et écriture : vos variables et la pile), le BIOS (lecture seule), votre cartouche (lecture seule : le programme *et* ses données constantes) et la carte mémoire. Chacun a sa propre plage d'adresses, indiquée dans la [carte de la mémoire](../asmref.fr.md#carte-de-la-mémoire-de-vircon32). Que la cartouche soit en lecture seule importe à un programmeur C : un tableau global que vous modifiez doit vivre en RAM, et le compilateur l'y place, tandis qu'une table qui ne change jamais peut rester en ROM (chapitre [13](13-data-tilemaps-and-saves.fr.md)).

## Ce qu'est v32cc

**v32cc** est un compilateur C pour Vircon32. Il lit du C et écrit du langage d'assemblage pour le processeur de la console, et il est aussi son propre éditeur de liens : donnez-lui plusieurs sources, objets et archives, et il les lie en un seul programme. C'est un unique petit programme écrit en C, sans dépendances, qui se compile en quelques secondes sous Linux, macOS, Windows et les BSD.

C'est le second compilateur C de la plateforme. Le premier est le **`compile` d'origine** des DevTools officiels de Vircon32, qui lit le *dialecte Vircon32* du C : une bonne partie du C avec quelques différences délibérées (il n'a pas de `?:`, les tableaux se déclarent `int[4] table;`, etc.). v32cc a été écrit pour prendre sa place :

- Il lit ce dialecte, avec les en-têtes d'origine, sans modification. Un programme qui se compile avec `compile` se compile avec v32cc.
- Il lit bien davantage de C standard au-delà : `static`, `unsigned`, `?:`, les tables de saut de `switch`, les structures passées et renvoyées par valeur, les initialiseurs désignés, les littéraux composés, les fonctions variadiques, `_Static_assert`, `_Generic` et plus encore. Le fichier `docs/CONFORMANCE.md` du projet indique exactement ce qui est couvert, de C89 à C23.
- Il écrit l'assembleur sous la même forme, avec la même convention d'appel et le même code de démarrage, si bien que ce qu'il produit tourne sur la même console et se lie avec de l'assembleur écrit à la main ([la convention d'appel](../asmref.fr.md#convention-dappel)).
- Autour du langage, il s'acquitte des corvées de compilation que les outils d'origine vous laissent : il écrit la définition de la cartouche et les scripts de compilation à partir d'indications dans votre source, et il compile plusieurs fichiers séparément.

Tout ce qu'il écrit est du texte que vous pouvez lire. Le langage de toute cette série est le C ordinaire, et la sortie de v32cc est le genre d'assembleur que la [série v32as](../v32as/README.fr.md) vous apprend à écrire à la main.

### Son rapport avec le compile d'origine

Cette relation a deux faces, et il vaut la peine de les distinguer.

**Sous son propre nom**, v32cc est un compilateur C. `v32cc game.c -o game.asm` compile du C standard avec les en-têtes d'origine dans le chemin d'inclusion, écrit l'assembleur dans la syntaxe *étendue* que lit `v32as` (étiquettes `.local`, opérandes `label+N`), et traite les particularités du dialecte d'origine comme le fait le C. C'est ainsi que cette série compile tout.

**Sous le nom `compile`**, c'est un remplaçant direct. Lancé sous ce nom (un lien ou une copie appelée `compile`), ou avec `--stock-mode`, il accepte la ligne de commande du compilateur d'origine, écrit la syntaxe que lit l'`assemble` d'origine, et suit l'interprétation du compilateur d'origine aux endroits où le dialecte diffère du C : `Texture* a, b;` déclare deux pointeurs, `==` compare des structures, une variable globale peut avoir un initialiseur évalué à l'exécution, `>>` est logique. Les scripts de compilation existants fonctionnent alors sans changement, et le `compile` d'origine n'est plus nécessaire :

```sh
$ ln -s "$(command -v v32cc)" ~/bin/compile      # un lien suffit : v32cc trouve ses propres en-têtes
$ compile --version
v32cc 20270101-release
Vircon32 C compiler
$ compile game.c -o game.asm                      # exactement comme avant
$ assemble game.asm -o game.vbin
```

Ce n'est qu'un aperçu. Le chapitre [16](16-replacing-the-stock-compiler.fr.md) traite ce mode en entier : le tableau de tout ce qui diffère, ce qu'il faut vérifier quand vous portez un projet, et comment faire évoluer un projet d'origine au-delà du dialecte d'origine sans quitter ce mode.

> [!NOTE]
> v32cc est un outil communautaire, qui ne fait pas partie des DevTools officiels. Le projet se trouve sur [github.com/wedge1020/v32cc](https://github.com/wedge1020/v32cc). Il est vérifié par rapport au compilateur d'origine avec les propres programmes de test de celui-ci et avec les programmes des dépôts officiels et communautaires (le `make realcheck` du projet). Cette série décrit **v32cc `20270101-release`** ; quand ce texte et l'outil ne sont pas d'accord, fiez-vous à l'outil et signalez-le.

## D'un fichier .c à une cartouche

Une compilation est une chaîne de petits outils, chacun faisant un seul travail. Voici tout ce qui intervient entre votre source et l'écran :

```mermaid
flowchart TD
    SRC["game.c<br/>indications #title #texture #sound"]
    HDR["en-têtes d'origine<br/>video.h input.h audio.h ..."]
    PNG["images PNG"]
    WAV["sons WAV"]
    CC["v32cc<br/>(compilation et édition de liens)"]
    ASM["obj/game.asm"]
    XML["obj/game.xml<br/>obj/gameOpt.xml"]
    MAKE["Make.sh / Make.bat"]
    OPT["v32opt<br/>(facultatif)"]
    OASM["obj/gameOpt.asm"]
    AS["v32as<br/>(ou assemble --standard)"]
    VBIN["obj/game.vbin<br/>(le programme)"]
    P2V["png2vircon"]
    W2V["wav2vircon"]
    VTEX[".vtex"]
    VSND[".vsnd"]
    PACK["packrom"]
    V32["bin/game.v32<br/>(la cartouche)"]
    EMU["émulateur Vircon32"]
    SIM["v32sim<br/>(débogueur / sans affichage)"]

    SRC --> CC
    HDR -. "#include" .-> CC
    CC --> ASM
    CC --> XML
    CC --> MAKE
    ASM -.-> OPT --> OASM
    ASM --> AS
    OASM -.-> AS
    AS --> VBIN
    PNG --> P2V --> VTEX
    WAV --> W2V --> VSND
    VBIN --> PACK
    VTEX --> PACK
    VSND --> PACK
    XML --> PACK
    PACK --> V32
    V32 --> EMU
    V32 --> SIM
```

Étape par étape :

1. **Vous écrivez `game.c`.** En plus du code, il peut porter des *indications de cartouche* : des lignes `#title`, `#version`, `#texture` et `#sound` qui disent ce qui entre dans la cartouche ([chapitre 4](04-the-build-pipeline.fr.md)).
2. **`v32cc` le compile** en `obj/game.asm`. Quand vous lui donnez `--rom-xml obj/game.xml`, il écrit aussi la définition de cartouche que lit `packrom`, une seconde définition pour la compilation optimisée (`gameOpt.xml`), et les scripts `Make.sh` et `Make.bat`, qui rejouent toute la chaîne en une seule commande.
3. **`v32opt`**, s'il est installé, lit l'assembleur et écrit un `gameOpt.asm` plus petit et plus rapide : un *jumeau* optimisé de la cartouche est construit à côté de la version normale. v32cc lui-même n'optimise pas ; il peut seulement transmettre à `v32opt` ce qu'il sait ([chapitre 18](18-advanced-features.fr.md)).
4. **`v32as`** transforme l'assembleur en `.vbin`, le code machine. (L'`assemble` d'origine fait le même travail si l'on a demandé à v32cc une sortie `--standard`.)
5. **`png2vircon` et `wav2vircon`** convertissent vos images et vos sons dans les formats de la console. Le programme ne les contient pas : il les sélectionne par numéro.
6. **`packrom`** lit le XML, qui nomme les fichiers `.vbin`, `.vtex` et `.vsnd`, et empaquette un unique `game.v32`.
7. **L'émulateur** (ou `v32sim`) exécute le `.v32` : d'abord le BIOS, puis votre cartouche.

Qui fournit chaque programme :

| Programme | Provenance | Nécessaire ? |
|---|---|---|
| `v32cc` | **l'outil de cette série** | oui |
| `assemble`, `packrom`, `png2vircon`, `wav2vircon`, `compile` | les **DevTools** officiels | `packrom` oui ; les convertisseurs pour les textures et les sons ; `assemble` seulement sans v32as ; `compile` jamais |
| un émulateur | l'**émulateur** officiel | pour jouer |
| `v32as` | communauté : l'assembleur, la cible par défaut de v32cc | oui (ou `assemble`) |
| `v32sim` | communauté : simulateur en mode texte, débogueur et exécuteur sans affichage | facultatif, très utile |
| `v32opt` | communauté : optimiseur d'assembleur | facultatif |

Le chapitre [2](02-installing.fr.md) montre comment obtenir chacun d'eux.

> [!NOTE]
> Vous lancez rarement les étapes à la main. `Make.sh` fait tout, et le chapitre [4](04-the-build-pipeline.fr.md) le lit ligne par ligne. Le chapitre [3](03-hello-world.fr.md) fait la première compilation à la main *exprès*, une fois, pour que vous voyiez ce que fait chaque outil et ce que contient chaque fichier.

## Ce qu'apporte v32cc

Comparé au compilateur d'origine, en un seul endroit. La colonne *d'origine* décrit ce que fait le `compile` officiel v26.11.05 ; les exemples sont de vrais messages d'erreur obtenus en le lançant.

| | Le `compile` d'origine | v32cc |
|---|---|---|
| **Langage** | le dialecte Vircon32 : pas de `?:` (`character '?' is not a valid identifier start`), pas de `static`, `unsigned`, `inline`, pas de fonctions variadiques ni d'initialiseurs désignés, tableaux uniquement sous la forme `int[4] table;` (`arrays need to be declared as 'type[n] name'`), pas d'exposant dans les constantes flottantes | tout cela est accepté, **ainsi que** le dialecte lui-même : `int[4] table;` et `int table[4];` fonctionnent tous deux. Structures par valeur, littéraux composés, `_Static_assert`, `_Generic`, extensions GNU |
| **`main`** | ne doit pas renvoyer de valeur (`function "main" cannot return any value`) | `int main( void )` ou `void main( void )` |
| **Fichiers** | un seul source par exécution | plusieurs sources en une commande, ou compilation séparée en objets `.v32o` et archives `.v32a`, avec fichiers de dépendances (`-MD`) ; l'édition de liens supprime le code mort et signale les symboles non définis et dupliqués avec fichier et ligne ([chapitre 14](14-multi-file-projects.fr.md)) |
| **La cartouche** | vous écrivez le XML et le script de compilation à la main | `#title`, `#version`, `#texture`, `#sound` dans le source ; `--rom-xml` écrit la définition, et `Make.sh` / `Make.bat` (ou un Makefile) la compilation ([chapitre 4](04-the-build-pipeline.fr.md)) |
| **Qualité du code** | garde chaque variable globale, utilisée ou non, et certaines fonctions d'en-tête que rien n'appelle | lie tout le programme et élimine ce que rien n'atteint ; tables de saut pour les `switch` denses ; déversement de registres (*register spilling*) pour les expressions profondes |
| **Optimisation** | aucune | aucune par lui-même, mais `-O1` et au-delà annotent l'assembleur avec des indications pour `v32opt`, et le source peut demander `#pragma unroll`, `inline` et `__attribute__((always_inline, hot, cold))` ([chapitre 18](18-advanced-features.fr.md)) |
| **Bibliothèque C** | uniquement les en-têtes d'origine (`print_at`, `malloc`, `itoa`, ...) | les en-têtes d'origine, et avec `--hosted` une vraie bibliothèque C : `printf`, `malloc`, `<string.h>`, `<stdlib.h>`, `<math.h>`, un terminal texte, curses, des fichiers sur la carte mémoire ([chapitre 15](15-the-c-library.fr.md)) |
| **Débogage** | `-g` écrit une table des lignes | `-g` écrit des marqueurs pour `v32sim`, qui débogue alors au niveau du C : points d'arrêt sur des lignes C, variables par leur nom ([chapitre 17](17-debugging.fr.md)) |
| **Diagnostics** | une erreur arrête la compilation | des avertissements classés par *catégories* que vous pouvez activer, désactiver ou transformer en erreurs (`-Wall`, `-Wno-long-long`, `--warn-error=...`) |
| **Assembleur** | la syntaxe de l'`assemble` d'origine | deux dialectes : celui par défaut (étendu, pour `v32as`) et `--standard` (ce que lit l'`assemble` d'origine) ; les deux s'assemblent en un programme identique |
| **Ligne de commande** | `compile` | la même, sous le nom `compile` ou avec `--stock-mode` ; bien d'autres options sous son propre nom |

Ce que v32cc conserve est tout aussi important : les en-têtes d'origine, non modifiés et dans le chemin d'inclusion par défaut ; les blocs `asm { "..." }` ; les fichiers de données `embedded` ; la convention d'appel et le code de démarrage d'origine ; et l'interprétation d'origine de `NULL`, qui vaut **-1**, si bien qu'un pointeur est vrai quand il diffère de `NULL` (`--null 0` change cela). Un programme d'origine se compile tel quel.

Un moyen rapide de voir la différence est de donner le même petit fichier aux deux compilateurs :

```c
static int count;

int pick( int a, int b )
{
    return a > b ? a : b;
}

int main( void )
{
    unsigned n = 3;
    count = pick( 1, 2 ) + n;
    return count;
}
```

```sh
$ compile ex.c -o ex.asm                  # le compilateur d'origine
ex.c:5:19: fatal error: character '?' is not a valid identifier start
compile: error: compilation terminated
$ v32cc ex.c -o ex.asm                    # v32cc
$
```

Le compilateur d'origine s'arrête à la première chose qu'il ne connaît pas. v32cc ne dit rien, parce qu'il n'y a rien à dire.

## Pourquoi le C sur cette machine

Le SDK officiel de Vircon32 est une bibliothèque C de fonctions pour le GPU, le SPU, les entrées, la carte mémoire et le temps, et le compilateur officiel lit du C : le C est donc le langage natif de la plateforme. Il convient aussi à la machine, pour plusieurs raisons.

- **Il est proche du matériel, et vous voyez à quel point.** `a + b` sur des `int`, c'est un `iadd` ; un appel de fonction, c'est l'empilement des arguments puis un `call`. Il n'y a ni environnement d'exécution, ni ramasse-miettes, ni allocation cachée derrière une instruction, si bien que le coût d'une ligne est le coût des instructions que vous pouvez lire dans le fichier `.asm`.
- **Le matériel est prévisible.** Le processeur n'a ni cache ni pipeline : chaque instruction a un coût fixe indiqué dans la référence, si bien que « combien ça coûte ? » a une réponse que vous pouvez mesurer par rapport au budget de 250 000 cycles par trame.
- **Les jeux, ce sont des données plus des fonctions.** Un tableau de structures pour les entités, une table pour la carte de tuiles ou les régions de sprites, une fonction par tâche, une variable d'état dans la boucle principale : c'est la forme de la plupart des jeux sur cette console, et c'est celle des jeux de cette série (Pong, Snake et un scroller, chapitres [10](10-tutorial-pong.fr.md) à [12](12-tutorial-scroller.fr.md)). Ils sont conçus de la façon qui convient le mieux au C ordinaire, et ce ne sont pas des portages des versions en assembleur, en Lua ou en C++ des séries sœurs.
- **Les outils se rejoignent dans le C.** Le SDK est en C, les programmes Vircon32 des autres sont en C, et les autres langages de la console reposent sur lui : v32cxx écrit du C que v32cc peut compiler.

Le choix entre les langages de la communauté est surtout un choix de la quantité de mécanique que vous voulez entre vous et la machine :

| Série | Langage | Ce que c'est | Vous le choisissez quand |
|---|---|---|---|
| [v32as](../v32as/README.fr.md) | assembleur | l'assembleur lui-même ; chaque instruction est la vôtre | vous voulez savoir exactement ce qui s'exécute, ou optimiser à la main |
| **v32cc** | **C** | un compilateur vers l'assembleur : structures, tableaux, fonctions, rien de caché | vous voulez un langage petit, rapide et prévisible avec tout le SDK |
| [v32cxx](../v32cxx/README.fr.md) | sous-ensemble de C++ | un transpileur vers le C : classes, fonctions virtuelles, constructeurs, conteneurs | vous pensez en objets et voulez le RAII |
| [v32lua](../v32lua/README.fr.md) | sous-ensemble de Lua | un compilateur vers l'assembleur : valeurs dynamiques, tables, chaînes | vous voulez des scripts rapides, ou porter une cartouche PICO-8 ou TIC-80 |

Les quatre aboutissent au même endroit, à de l'assembleur assemblé par les mêmes outils et empaqueté par le même `packrom`, si bien que vous pouvez combiner ce que vous apprenez : la sortie de v32cc est ce qu'enseigne la série sur l'assembleur, et le C qu'écrit v32cxx est compilé par v32cc ([chapitre 4 de v32cxx](../v32cxx/04-the-build-pipeline.fr.md)).

## Les rouages

Voici chaque pièce, dans l'ordre où les données la traversent, avec son rôle et la raison pour laquelle c'est un programme séparé.

**Le compilateur : `v32cc`.** Du C en entrée, de l'assembleur en sortie (et, en option, le XML de la cartouche et les scripts de compilation). Il s'occupe du prétraitement, de l'analyse syntaxique, de la vérification des types avec avertissements, de la génération de code et de l'édition de liens. Sa sortie est un seul fichier `.asm` pour tout le programme, après suppression de chaque fonction et de chaque variable globale que rien n'atteint.

**L'assembleur : `v32as`, ou l'`assemble` d'origine.** L'assembleur est du texte ; la console exécute du binaire. L'assembleur transforme chaque instruction en un ou deux mots de 32 bits et écrit un fichier `.vbin` : le programme. La sortie par défaut de v32cc utilise des étiquettes `.local` et des opérandes `label+N` que seul v32as lit ; `--standard` produit la syntaxe d'origine pour l'`assemble` d'origine. Une fois assemblés, les deux programmes sont identiques.

**Les convertisseurs : `png2vircon` et `wav2vircon`.** Le GPU ne lit pas les fichiers PNG, et le SPU ne lit pas les fichiers WAV. Les convertisseurs écrivent les formats propres à la console : une texture `.vtex` (une image matricielle jusqu'à 1024 x 1024 pixels) et un son `.vsnd` (des échantillons). Ce sont des outils officiels.

**La définition de la ROM (XML).** Une cartouche est plus qu'un programme : c'est le programme, jusqu'à 256 textures et jusqu'à 1024 sons, un titre et une version. Un petit fichier XML liste les fichiers `.vbin`, `.vtex` et `.vsnd` qui la composent, dans l'ordre, et *l'ordre, c'est la numérotation* : la première `<texture>` est la texture 0, celle que sélectionne `select_texture( 0 )`. C'est pourquoi l'indication `#texture NAME "file.png"` existe : elle fait de `NAME` une macro pour l'indice, et écrit le XML de sorte que les deux ne puissent pas se contredire.

**L'empaqueteur : `packrom`.** Il lit le XML et écrit la cartouche, un fichier `.v32` avec un en-tête et les trois types de données ([ROM V32 empaquetée](../asmref.fr.md#rom-v32-empaquetée)). Il vérifie les tailles et les nombres par rapport aux limites de la console.

**Le BIOS.** Un programme fixe dans la mémoire en lecture seule de la console. À la mise sous tension, il s'exécute en premier : il affiche le logo (pendant environ 250 trames avec le BIOS standard) puis saute au début de votre cartouche. Il fournit aussi une **texture de police** (texture numéro -1) avec laquelle dessine `print_at`, pour que vous puissiez afficher du texte sans texture à vous ([texte du BIOS](../asmref.fr.md#texte-du-bios)). Vous ne compilez pas le BIOS (`-b` en crée un si jamais vous le voulez) ; l'émulateur apporte le BIOS standard.

**Le code de démarrage et `main`.** v32cc commence chaque programme par `call __function_main` et `hlt` : appeler `main`, et arrêter le processeur s'il revient. Si le programme a des variables globales, quelques instructions avant l'appel mettent leurs mots à zéro (nécessite v32cc `20261218-dev` ou plus récent). Il n'y a rien d'autre : pas d'`argc` ni d'`argv`, pas de constructeurs statiques, pas de gestionnaires `exit`. Les variables globales sans initialiseur commencent donc à zéro. Le `main` d'un jeu est une boucle qui ne revient jamais.

**Les en-têtes d'origine : l'API de la console.** `video.h`, `input.h`, `audio.h`, `time.h`, `memcard.h`, `misc.h`, `math.h` et `string.h` sont des en-têtes C ordinaires, et leurs fonctions sont des fonctions C ordinaires dont le corps tient en une ou deux lignes d'assembleur en ligne. `select_texture( n )`, c'est `out GPU_SelectedTexture, R0` ; `end_frame()`, c'est `wait`. C'est pourquoi l'API est si facile à comprendre : il n'y a derrière que les ports du matériel. Les en-têtes sont livrés avec v32cc, non modifiés, dans le chemin d'inclusion par défaut :

| En-tête | Ce qu'il vous donne | Chapitre |
|---|---|---|
| `video.h` | textures, régions, dessin, couleurs, `print_at`, `clear_screen` | [7](07-graphics.fr.md) |
| `input.h` | les manettes : `gamepad_left()`, `gamepad_button_a()`, ... | [8](08-input.fr.md) |
| `audio.h` | les sons et les 16 canaux : `play_sound`, volume, lecture en boucle | [9](09-sound.fr.md) |
| `time.h` | `end_frame()`, les compteurs de trames et de cycles, la date et l'heure, `sleep` | [6](06-game-loop-and-timing.fr.md) |
| `memcard.h` | la carte mémoire : signature, `card_read_data`, `card_write_data` | [13](13-data-tilemaps-and-saves.fr.md) |
| `misc.h` | `memcpy`, `memset`, `malloc`, `free`, `rand`, `srand` | [5](05-c-on-vircon32.fr.md) |
| `math.h` | `sin`, `cos`, `sqrt`, `pow`, `floor`, `min`, `max`, `abs`, ... | [5](05-c-on-vircon32.fr.md) |
| `string.h` | `strlen`, `strcpy`, `itoa`, `ftoa`, `isalpha`, ... | [5](05-c-on-vircon32.fr.md) |

> [!NOTE]
> Ces en-têtes ne sont *pas* du C ISO. `strcpy` ne renvoie rien, les chaînes sont des `int*`, `memset` ne renvoie rien et `exit()` ne prend pas d'argument. Un programme qui veut la bibliothèque ISO la demande avec `--hosted` ([chapitre 15](15-the-c-library.fr.md)) ; les en-têtes de la console restent disponibles dans tous les cas.

## Ce que devient une fonction C

Gardez cette image en tête et le reste de la série se mettra facilement en place. Voici une petite fonction et un `main` qui l'appelle (`examples/intro/clamp.c`) :

```c
// Maintient value dans l'intervalle lo..hi.
int clamp( int value, int lo, int hi )
{
    if( value < lo )
        return lo;
    if( value > hi )
        return hi;
    return value;
}
```

et voici ce que `v32cc` écrit pour elle, tel que cela figure dans `obj/clamp.asm` (commentaires ajoutés) :

```asm
__function_clamp:
  push BP                  ; le prologue standard : sauvegarder le pointeur de cadre de l'appelant
  mov BP, SP               ;   et créer le cadre de cette fonction
  mov R0, [BP+2]           ; value est l'argument 0, en [BP+2]
  mov R1, [BP+3]           ; lo est l'argument 1
  ilt R0, R1               ; R0 = value < lo   (inférieur strict entier)
  jf R0, .if_9_end         ; sauter si faux : ignorer le return
  mov R0, [BP+3]           ; return lo : le résultat va dans R0
  jmp .return
.if_9_end:
  mov R0, [BP+2]
  mov R1, [BP+4]           ; hi est l'argument 2
  igt R0, R1               ; R0 = value > hi
  jf R0, .if_10_end
  mov R0, [BP+4]           ; return hi
  jmp .return
.if_10_end:
  mov R0, [BP+2]           ; return value
.return:
  mov SP, BP               ; l'épilogue : abandonner le cadre,
  pop BP                   ;   restaurer le pointeur de cadre de l'appelant,
  ret                      ;   et revenir à l'appelant
```

L'appelant, dans `main`, construit les arguments sur la pile et l'appelle :

```asm
  mov R0, [BP-1]           ; x est une variable locale, en [BP-1]
  iadd R0, 3
  mov [SP], R0             ; argument 0 en [SP]
  mov R0, 0
  mov [SP+1], R0           ; argument 1 en [SP+1]
  mov R0, 600
  mov [SP+2], R0           ; argument 2 en [SP+2]
  call __function_clamp
  mov [BP-1], R0           ; le résultat revient dans R0
```

Trois choses à remarquer. Une fonction C est une **étiquette** (`__function_NAME`) avec un cadre autour du code. Les arguments voyagent **sur la pile**, pas dans des registres, et aucun registre ne survit à un appel, c'est pourquoi même cette minuscule fonction recharge `value` depuis la pile : [la convention d'appel](../asmref.fr.md#convention-dappel) est celle d'origine, et c'est elle qui permet au code de v32cc de se lier avec celui du compilateur d'origine et avec de l'assembleur écrit à la main. Et chaque instruction C se résume à une poignée de chargements, une opération et un stockage. Ce n'est pas du code serré : v32cc génère un assembleur simple et prévisible et laisse le resserrage à `v32opt`. Pour ce programme entier, le `.vbin` du jumeau optimisé fait 692 octets contre 888, et entre autres choses il transforme chaque `return` d'un paramètre en un déplacement de registre :

```asm
  jf R0, .if_9_end
    MOV R0, R1             ; v32opt : R1 contient déjà lo
  jmp .return
```

Le chapitre [3](03-hello-world.fr.md#lire-lassembleur-généré) lit ligne par ligne un programme généré complet.

## Ce que v32cc ne fait pas

Pour fixer les attentes dès le départ. Le README du projet et [NOTES.md](https://github.com/wedge1020/v32cc/blob/main/NOTES.md) font référence ; voici les points qui comptent pour les jeux.

- **Il n'optimise pas.** À `-O0` comme à `-O3`, le code est le même ; `-O1` et au-delà ne font qu'ajouter des commentaires pour `v32opt`. Si une trame est trop lente, les solutions se trouvent d'abord dans votre algorithme et ensuite dans `v32opt` (chapitre [18](18-advanced-features.fr.md)).
- **Il n'a pas d'octets.** Chaque type occupe un mot de 32 bits : `sizeof( char ) == sizeof( int ) == sizeof( long long ) == sizeof( double ) == 1`. Un `char` simple est un mot entier et ne reboucle pas ; `signed char`, `unsigned char`, `short`, `unsigned short` et `int8_t` à `uint16_t` rebouclent bien à 8 et 16 bits, mais occupent tout de même un mot chacun. Un tableau de 1 000 `char` fait 1 000 mots, donc compactez les données autrement si la mémoire compte.
- **`long long` fait 32 bits et `double` est un flottant de 32 bits.** Chaque utilisation de `long long` produit un avertissement (`-Wlong-long`), mais `int64_t` et `uint64_t` sont des typedefs silencieux de 32 bits, si bien que du code qui attend 64 bits compile et se comporte mal.
- **Le code de démarrage ne met à zéro que les globales** ; le reste de la RAM est tel que le BIOS l'a laissé, et **la division par zéro déclenche une exception** sur le processeur.
- **Une partie du C est refusée, avec un diagnostic :** `asm` au niveau du fichier, `goto` calculé et adresses d'étiquettes (`&&label`), tableaux de longueur variable et `_Complex`. `_Alignas` est vérifié puis ignoré, puisque chaque objet occupe un nombre entier de mots.
- **Il n'y a pas de bibliothèque C à moins de la demander.** Sans `--hosted`, vous avez les en-têtes d'origine et rien d'autre : pas de `printf`, et `malloc` est celui d'origine, de `misc.h`. Avec, vous obtenez une bibliothèque hébergée conçue pour une console sans terminal ni système de fichiers, si bien que `stdout` passe par un crochet (*hook*) et que les fichiers vivent en mémoire ou sur la carte.
- **Ce n'est pas le compilateur officiel.** Il est écrit pour lire ce que lit le compilateur officiel, mais il ne copie pas ses diagnostics, et il accepte davantage. Un programme qui se compile avec v32cc peut ne pas se compiler avec `compile` s'il utilise `static`, `?:`, `int main` et ainsi de suite. Restez dans le dialecte si vous devez compiler avec les deux.
- **C'est un travail en cours.** `NOTES.md` contient la liste des choses à faire : un vrai `long long` de 64 bits, le `goto` calculé, l'`asm` au niveau du fichier.

Suite : [installer les outils](02-installing.fr.md).

---

[Index](README.fr.md) · [2. Installation](02-installing.fr.md) →
