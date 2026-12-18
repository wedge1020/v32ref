[English](01-introduction.md) | [Español](01-introduction.es.md) | **Français**

# 1. Introduction

Ce chapitre explique pour quoi vous développez, ce qu'est `v32cxx` et comment un fichier C++ devient une cartouche Vircon32, pourquoi la programmation orientée objet convient bien à une console aussi petite, quelle partie du C++ vous obtenez et laquelle vous n'obtenez pas, et que le C simple fonctionne aussi. Il n'y a presque pas encore de code à taper ; c'est au chapitre [3](03-hello-world.fr.md) que vous construirez quelque chose. Si vous connaissez déjà Vircon32 et voulez démarrer, passez directement à l'[Installation](02-installing.fr.md).

Vous n'avez pas besoin de connaître Vircon32. Il vous faut en revanche savoir programmer et avoir déjà rencontré les classes C++ (un constructeur, une méthode, `public` et `private`) : cette série enseigne *le C++ avec v32cxx sur Vircon32*, pas le C++ à partir de zéro. Elle consacre son temps à ce qui est différent ici : ce que coûte chaque fonctionnalité sur cette machine, en quel C elle se transforme, et quand un jeu devrait l'utiliser.

## Sommaire

- [Ce qu'est Vircon32](#ce-quest-vircon32)
- [Ce qu'est v32cxx](#ce-quest-v32cxx)
- [Pourquoi la programmation orientée objet ici](#pourquoi-la-programmation-orientée-objet-ici)
- [Le sous-ensemble : ce qui est là](#le-sous-ensemble--ce-qui-est-là)
- [Ce qui n'est pas là, et pourquoi](#ce-qui-nest-pas-là-et-pourquoi)
- [Le C simple fonctionne aussi](#le-c-simple-fonctionne-aussi)
- [Les rouages](#les-rouages)
- [Ce que devient une classe](#ce-que-devient-une-classe)
- [Ce que v32cxx ne fait pas](#ce-que-v32cxx-ne-fait-pas)

## Ce qu'est Vircon32

Vircon32 est une *console imaginaire* (fantasy console) : une console de jeu qui n'a jamais été fabriquée comme produit, définie à la place par une spécification, avec des émulateurs qui la mettent en œuvre. La machine est petite, simple et entièrement spécifiée, vous pouvez donc la comprendre en totalité. La [série sur l'assembleur](../v32as/01-introduction.fr.md#ce-quest-vircon32) la décrit en détail et la [référence de l'assembleur](../asmref.fr.md) est la référence matérielle complète ; les chiffres dont un programmeur C++ a besoin sont les suivants (voir l'[aide-mémoire du système](../asmref.fr.md#aide-mémoire-du-système)) :

| | |
|---|---|
| CPU | 32 bits, 15 millions de cycles par seconde ; à 60 trames par seconde, cela fait **250 000 cycles par trame** |
| Écran | **640 x 360** pixels, **60 trames par seconde** |
| Mémoire | RAM de 4M mots (16 Mo) ; une ROM de cartouche jusqu'à 128M mots |
| GPU | dessine des *régions* rectangulaires de *textures* (jusqu'à 256 textures par cartouche, chacune jusqu'à 1024 x 1024 pixels) ; un budget de pixels par trame de neuf écrans complets |
| SPU | la puce sonore : **16 canaux**, 44 100 Hz |
| Entrées | **4 manettes**, numériques : croix directionnelle, A, B, X, Y, L, R et Start |
| Stockage | une **carte mémoire** de 256k mots (1 Mo) pour les parties sauvegardées |

Quatre propriétés comptent le plus quand vous écrivez du C++ pour elle.

**Tout est un mot de 32 bits.** Il n'y a pas d'octets. `char`, `bool`, `int`, `float` et chaque pointeur occupent **un mot**, et `sizeof` compte en mots. Une chaîne occupe un mot par caractère, et un membre `char` coûte autant qu'un `int`. Le programme ci-dessous (`examples/hello/sizes.cpp`) affiche un tableau des tailles, pour que vous n'ayez pas à le croire sur parole :

![Les tailles de char, int, float, des pointeurs et de quelques classes, toutes comptées en mots](images/ch01-sizes.png)

Une classe, ce sont ses membres disposés dans l'ordre, un mot chacun (`Flags` : 2, `Sprite` : 4). Une classe dérivée contient d'abord sa classe de base, puis ses propres membres (`Enemy` est un `Sprite` plus un mot : 5). Une classe avec une fonction `virtual` commence par un mot supplémentaire, un pointeur vers sa table de fonctions (`Actor` : le pointeur et un `int` : 2). Les chapitres [6](06-classes-and-objects.fr.md) et [7](07-inheritance-and-virtual.fr.md) s'appuient sur cela.

**Vous n'avez que des entiers et des flottants.** `int` est un entier signé de 32 bits et `float` un flottant de 32 bits, tous deux gérés par le matériel ; il n'y a pas de `double` (v32cxx lit `double` comme `float`), et `short`, `long` et `unsigned` sont le même `int` (avec un avertissement pour `unsigned`). Le chapitre [5](05-cpp-on-vircon32.fr.md) détaille ce que cela implique pour vos types.

**Il n'y a pas de système d'exploitation.** La console lance un petit programme appelé le *BIOS*, qui affiche un logo et passe la main à votre cartouche. À partir de là, votre code possède la machine : il dialogue avec le GPU, le SPU et les manettes au moyen des fonctions du SDK (la bibliothèque C officielle de la plateforme), et il gère le temps lui-même.

**La trame est l'unité de temps.** Un jeu est une boucle. Chaque passage lit les entrées, met à jour le jeu, dessine, puis appelle `end_frame()`, qui attend le début de la trame suivante. Si le travail dépasse 250 000 cycles, la trame est en retard et le jeu ralentit. [Comment s'exécute une trame](../asmref.fr.md#déroulement-dune-trame) le décrit précisément, et le chapitre [9](09-game-loop-and-scenes.fr.md#le-modèle-de-trame) le traite du côté C++.

Un programme Vircon32 est distribué sous forme de **cartouche**, un fichier `.v32` qui contient le programme compilé, les textures (`.vtex`) et les sons (`.vsnd`). Le format du fichier est décrit dans [Packed V32 ROM](../asmref.fr.md#rom-v32-empaquetée).

## Ce qu'est v32cxx

**v32cxx** est un *transpileur* : il lit du C++ (ou du C) et écrit du C, plus précisément le dialecte C qu'accepte le compilateur C propre à Vircon32. Le projet construit un seul programme sous deux noms : **`v32c++`** pour une entrée en C++ et **`v32c`** pour une entrée en C. C'est le même programme, et c'est l'extension du fichier que vous lui donnez (`.cpp` ou `.c`) qui décide du langage qu'il lit.

C'est ainsi que fonctionnait la première mise en œuvre du C++, le `cfront` de Bjarne Stroustrup, dans les années 1980 : traduire en C et laisser un compilateur C éprouvé faire le reste. Cela convient bien à Vircon32, qui a déjà un compilateur C, un assembleur et un empaqueteur, tous officiels, et `v32c++` les laisse tous tels quels. Son travail se limite à l'avant de la chaîne : les parties du C++ qui manquent au C, et les endroits où le C de Vircon32 diffère du C standard.

Ce qu'il fait, dans l'ordre :

1. Il **prétraite** votre source : `#include` de vos propres fichiers `.hpp` et `.cpp`, `#define`, `#if`, et les directives de cartouche `#title`, `#texture`, `#sound`.
2. Il l'**analyse et la vérifie** : classes, surcharge, contrôle d'accès, `override` et `final`, etc., avec des erreurs qui nomment votre fichier et votre ligne.
3. Il l'**abaisse** en C : chaque classe devient une `struct`, chaque méthode une fonction avec un `this` explicite, un appel virtuel devient un appel à travers une table, un appel de destructeur est écrit à chaque endroit où une portée se termine, `new` et `delete` deviennent des appels. Ensuite, il réécrit tout ce que le C de Vircon32 ne peut pas accepter (il n'y a pas de `?:`, pas de mot-clé `struct` devant un nom de type, uniquement des paramètres d'un mot, et quelques dizaines d'autres règles).
4. Il **écrit** le fichier C (`obj/game.c`), une définition de cartouche (`obj/game.xml`) et un script de compilation (`Make.sh`, `Make.bat`).

Le script de compilation lance ensuite le `compile` officiel sur le C, `assemble` sur l'assembleur, les `png2vircon` et `wav2vircon` officiels sur vos images et vos sons, et `packrom` sur l'ensemble. Vous pouvez remplacer le compilateur C officiel par [v32cc](../v32cc/README.fr.md), celui de la communauté (chapitre [4](04-the-build-pipeline.fr.md#choisir-le-compilateur-c)).

Le C généré est fait pour être **lu**. v32cxx a commencé comme support de cours pour enseigner la programmation de jeux sur Vircon32, en partant du C pour aller vers le C++, et montrer comment un constructeur ou une fonction virtuelle est abaissé compte autant que l'outil. `v32c++ -vv` ajoute des commentaires dans la sortie là où la traduction est la moins évidente, et cette série montre le C généré chaque fois qu'il enseigne quelque chose.

> [!NOTE]
> v32cxx est un **sous-ensemble** du C++ à la forme délibérée, pas un compilateur conforme. Il est vérifié avec les vrais compilateur, assembleur et console Vircon32, mais il est développé ouvertement comme projet pédagogique et a des lacunes connues. Le [README](https://github.com/wedge1020/v32cxx/blob/main/README.md) du projet fait référence : il liste toutes les options et, honnêtement, ce qui manque. Quand cette série et l'outil ne sont pas d'accord, faites confiance à l'outil et signalez-le.

## Pourquoi la programmation orientée objet ici

Une machine à 15 MHz avec 250 000 cycles par trame est-elle l'endroit pour des classes et des fonctions virtuelles ? Oui, pour trois raisons, avec deux mises en garde.

- **Une classe ne coûte rien que vous ne voyiez pas.** Une classe est une `struct`, et une méthode non virtuelle est une fonction ordinaire qui prend l'objet comme premier argument. `ship.update()` est l'appel `Ship__update__void(&ship)`. Il n'y a aucune machinerie cachée derrière (pas d'informations de type à l'exécution, pas d'exceptions, pas de métadonnées), donc un programme écrit avec des classes s'exécute comme le programme C que vous auriez écrit à la main, et vous pouvez lire ce C.
- **Le matériel est prévisible.** Le CPU n'a ni cache ni pipeline : chaque instruction a un coût fixe indiqué dans la référence, donc la question « combien coûte cette abstraction ? » a une réponse que vous pouvez mesurer. Cette série la mesure là où cela compte (le chapitre [7](07-inheritance-and-virtual.fr.md#ce-que-coûte-un-appel-virtuel) chronomètre un appel virtuel).
- **Les jeux sont faits d'objets.** Un vaisseau, un projectile, une raquette, une scène, une manette, un canal sonore : chacun a un état et un comportement, et certains forment des familles (un ennemi *est une* entité). Une `Scene` avec des `update()` et `draw()` virtuelles donne un écran titre, une partie et un écran de game over plus propres qu'un `switch` sur un numéro d'état. Les constructeurs et les destructeurs rendent la gestion des ressources (une texture sélectionnée, un canal, un bloc de mémoire) ordonnée : c'est le *RAII*, chapitre [6](06-classes-and-objects.fr.md#constructeurs-et-destructeurs).

Les mises en garde :

- **Les appels ne sont pas gratuits.** La convention d'appel d'origine passe chaque argument sur la pile et ne conserve aucun registre d'un appel à l'autre (la section [convention d'appel](../asmref.fr.md#convention-dappel) donne les détails). Un minuscule accesseur appelé dans une boucle interne coûte de vrais cycles, et un appel virtuel coûte un peu plus. Écrivez simplement la boucle chaude ; utilisez les abstractions autour.
- **La mémoire est un tas adressé par mots avec `malloc`.** `new` est permis, mais un jeu qui alloue à chaque trame est un jeu qui finira par échouer. Le chapitre [8](08-memory.fr.md) montre où les objets devraient vivre (variables globales, pile, réserves) et les allocateurs que propose v32cxx.

Les jeux de cette série (Pong, Snake et un scroller, chapitres [13](13-tutorial-pong.fr.md) à [15](15-tutorial-scroller.fr.md)) sont conçus de la façon qui convient le mieux au C++ : hiérarchies de classes, types valeur, RAII, scènes. Ce ne sont pas des portages des versions en assembleur ou en Lua des séries sœurs ([v32as](../v32as/README.fr.md), [v32lua](../v32lua/README.fr.md)), même si les comparer est instructif.

## Le sous-ensemble : ce qui est là

La liste du README du projet est longue ; voici la partie qui compte pour les jeux, avec le chapitre qui l'enseigne.

| Fonctionnalité | Dans v32cxx | Chapitre |
|---|---|---|
| `class` / `struct`, `public` / `protected` / `private`, `friend` | oui ; l'accès est contrôlé, y compris à travers l'héritage | [6](06-classes-and-objects.fr.md) |
| constructeurs, destructeurs, listes d'initialisation des membres, arguments par défaut, constructeurs de copie | oui ; les destructeurs s'exécutent à chaque sortie de portée | [6](06-classes-and-objects.fr.md#constructeurs-et-destructeurs) |
| objets sur la pile, en variables globales, dans des tableaux, comme membres, comme temporaires, sur le tas | oui ; les objets de portée fichier sont construits au début de `main` | [6](06-classes-and-objects.fr.md), [8](08-memory.fr.md#où-vivent-les-objets) |
| héritage simple, `virtual`, virtuelles pures, destructeurs virtuels, `override`, `final` | oui | [7](07-inheritance-and-virtual.fr.md) |
| surcharge d'opérateurs (arithmétiques, comparaison, `[]`, `()`, `++`, `->`, `*`), opérateurs de conversion | oui | [6](06-classes-and-objects.fr.md#types-valeur-et-opérateurs) |
| références, `const` (accepté, non contrôlé) | oui | [5](05-cpp-on-vircon32.fr.md#références) |
| surcharge de fonctions et de méthodes, arguments par défaut | oui ; un appel ambigu est une erreur | [5](05-cpp-on-vircon32.fr.md#surcharge) |
| espaces de noms, `using`, `enum class`, `auto`, `for` sur intervalle, `nullptr` | oui | [5](05-cpp-on-vircon32.fr.md#espaces-de-noms) |
| `new` / `delete` / `new[]` / `delete[]` | oui : le `malloc` du SDK, une arène ou un ramasse-miettes | [8](08-memory.fr.md#new-et-delete) |
| `std::string`, `std::array<T, N>`, `std::vector<T>` | oui, sous forme de types fixes que le transpileur développe, pas de templates | [16](16-containers-strings-and-generics.fr.md) |
| tout le langage d'instructions du C : `switch`, `goto`, `?:`, pointeurs de fonction, unions, opérations sur les bits | oui | [5](05-cpp-on-vircon32.fr.md) |
| assembleur en ligne (`asm { }`), types `native` pour les structures C des en-têtes | oui | [18](18-advanced-features.fr.md#assembleur-en-ligne) |
| en-têtes C++ pour le SDK (`<v32/video.hpp>`, ...) avec des gardes RAII | oui | [Installation](02-installing.fr.md#où-v32cxx-trouve-ses-en-têtes) |

## Ce qui n'est pas là, et pourquoi

Quatre choses sont **définitivement hors du périmètre** : les templates, les exceptions, les informations de type à l'exécution (RTTI) et l'héritage multiple. Le projet le dit clairement, pour rester achevable, et pour une console comme celle-ci la perte est faible :

| Absent | Ce que vous verrez | Pourquoi c'est acceptable ici |
|---|---|---|
| **templates** | `syntax error, unexpected '<'` | `std::array`, `std::vector` et `std::string` sont intégrés, développés pour chaque type d'élément ; pour vos propres conteneurs, écrivez une classe (ou une macro) par type. Chapitre [16](16-containers-strings-and-generics.fr.md) |
| **exceptions** | `try` est une erreur de syntaxe | Dans un jeu sur console, personne n'est là pour attraper une erreur ; testez une valeur de retour, et utilisez le RAII pour le nettoyage |
| **RTTI** | `dynamic_cast` est accepté avec un avertissement et fonctionne comme `static_cast` : aucune vérification à l'exécution | Gardez un membre `kind`, ou une fonction virtuelle qui dit ce que vous êtes |
| **héritage multiple** | `class C : public A, public B` est une erreur de syntaxe | L'héritage simple plus la composition suffisent pour les hiérarchies d'entités (chapitre [7](07-inheritance-and-virtual.fr.md)) |

Et certaines choses manquent *aujourd'hui*, sans que ce soit une question de principe : les membres de classe `static` (une erreur claire), `constexpr`, les lambdas, `mutable`, les classes imbriquées et les énumérations de portée classe (erreurs de syntaxe). Utilisez une variable de portée fichier ou un espace de noms à la place des membres statiques, `const int` ou `#define` pour `constexpr`, et déclarez la classe « imbriquée » ou l'énumération à l'extérieur. [Ce qui n'est pas là](05-cpp-on-vircon32.fr.md#ce-qui-nest-pas-là), au chapitre 5, donne les détails et les solutions de contournement.

## Le C simple fonctionne aussi

v32cxx lit aussi le **C**. `v32c++ game.c` et `v32c game.c` font la même chose : un fichier nommé `.c` est transpilé en tant que C. Cela compte pour trois raisons.

- **Le C est un démarrage en douceur.** Le chapitre [3](03-hello-world.fr.md#dabord-un-programme-c) construit d'abord une cartouche à partir d'un fichier C, puis écrit le même programme sous forme de classe C++, pour que vous voyiez exactement ce qu'apportent les classes.
- **Le C++ peut utiliser librement le C.** Un fichier `.cpp`, c'est le sous-ensemble C plus les classes ; mélanger des `struct` et des fonctions libres avec des classes est normal, et souvent la bonne solution pour les parties chaudes d'un jeu.
- **Vous avez peut-être déjà du C.** La syntaxe C standard entre et du C Vircon32 sort. Vous pouvez écrire `int scores[4];`, `x ? a : b`, `struct S s;` et des déclarations de fonctions K&R, et le compilateur Vircon32 (qui veut `int [4] scores;`, n'a pas de `?:` et refuse `struct` devant un type) ne les voit jamais. La démo du projet convertit le jeu Unix Rogue à partir de ses sources d'origine. Les détails sont dans [docs/C_INPUT.md](https://github.com/wedge1020/v32cxx/blob/main/docs/C_INPUT.md), et le chapitre [18](18-advanced-features.fr.md#mélanger-c-et-c) traite des fichiers C, des bibliothèques et du mélange des deux.

## Les rouages

Une compilation est une chaîne de petits outils. Voici tout ce qui intervient entre votre source et l'écran :

```mermaid
flowchart TD
    CPP["game.cpp / game.c<br/>(#title #texture #sound à l'intérieur)"]
    HDR["vos fichiers .hpp<br/>et v32/*.hpp"]
    SDK["en-têtes du SDK<br/>video.h input.h ..."]
    PNG["images PNG"]
    WAV["sons WAV"]
    V32CXX["v32c++ / v32c<br/>(le transpileur)"]
    C["obj/game.c<br/>(C Vircon32)"]
    XML["obj/game.xml<br/>obj/gameOpt.xml"]
    MAKE["Make.sh / Make.bat"]
    COMPILE["compile<br/>(ou v32cc)"]
    ASM["obj/game.asm"]
    OPT["v32opt<br/>(optionnel)"]
    OASM["obj/gameOpt.asm"]
    ASSEMBLE["assemble<br/>(ou v32as)"]
    VBIN["obj/game.vbin<br/>(le programme)"]
    P2V["png2vircon"]
    W2V["wav2vircon"]
    PACK["packrom"]
    V32["bin/game.v32<br/>(la cartouche)"]
    EMU["émulateur Vircon32"]
    SIM["v32sim<br/>(débogueur / sans affichage)"]

    CPP --> V32CXX
    HDR --> V32CXX
    SDK -. "lus pour leurs macros et leurs types" .-> V32CXX
    V32CXX --> C
    V32CXX --> XML
    V32CXX --> MAKE
    C --> COMPILE
    SDK -. "inclus par" .-> COMPILE
    COMPILE --> ASM
    ASM -.-> OPT --> OASM
    ASM --> ASSEMBLE
    OASM -.-> ASSEMBLE
    ASSEMBLE --> VBIN
    PNG --> P2V --> VTEX[".vtex"]
    WAV --> W2V --> VSND[".vsnd"]
    VBIN --> PACK
    VTEX --> PACK
    VSND --> PACK
    XML --> PACK
    PACK --> V32
    V32 --> EMU
    V32 --> SIM
```

Étape par étape :

1. **Vous écrivez `game.cpp`** (et les fichiers `.hpp` qu'il inclut). En plus du code, il porte jusqu'à cinq *directives de cartouche* : le titre, un titre pour la version optimisée, la version, les textures et les sons ([chapitre 4](04-the-build-pipeline.fr.md#les-directives-de-cartouche)).
2. **`v32c++` le transpile** en `obj/game.c`. Il écrit aussi `obj/game.xml`, la définition de cartouche que lit `packrom`, et `Make.sh` / `Make.bat`, qui répètent toute la chaîne en une seule commande.
3. **`compile`**, le compilateur C officiel, transforme le C en assembleur. (Avec le `v32cc` de la communauté, cette étape est différente et l'assembleur doit être `v32as` ; le chapitre 4 l'explique.)
4. **`v32opt`**, s'il est installé, lit cet assembleur et écrit un `gameOpt.asm` plus petit et plus rapide : une *jumelle* optimisée de la cartouche est compilée à côté de la version brute.
5. **`assemble`** transforme l'assembleur en un `.vbin`, le code machine.
6. **`png2vircon` et `wav2vircon`** convertissent les images et les sons dans les formats de la console. Les textures et les sons ne sont pas dans le programme : le programme les sélectionne par numéro.
7. **`packrom`** lit le XML, qui nomme les fichiers `.vbin`, `.vtex` et `.vsnd`, et empaquette un unique `game.v32`.
8. **L'émulateur** (ou `v32sim`) exécute le `.v32` : d'abord le BIOS, puis votre cartouche.

Qui fournit chaque programme :

| Programme | Origine | Nécessaire ? |
|---|---|---|
| `v32c++` et `v32c` | **v32cxx**, l'outil de cette série | oui |
| `compile`, `assemble`, `packrom`, `png2vircon`, `wav2vircon` | les **Dev Tools** officiels | oui (les deux derniers seulement pour les textures et les sons) |
| un émulateur | l'**Emulator** officiel | oui, pour jouer |
| `v32sim` | communauté : simulateur et débogueur en mode texte | optionnel, très utile |
| `v32opt` | communauté : optimiseur d'assembleur | optionnel |
| `v32cc`, `v32as` | communauté : compilateur C et assembleur, utilisés à la place de `compile` et `assemble` | optionnel |

Le chapitre [2](02-installing.fr.md) montre comment obtenir chacun d'eux.

> [!NOTE]
> Vous lancez rarement les étapes à la main. `Make.sh` fait tout, et le chapitre [4](04-the-build-pipeline.fr.md#scripts-de-compilation-générés) le lit ligne par ligne. Le chapitre [3](03-hello-world.fr.md) fait la première compilation à la main *exprès*, une fois, pour que vous voyiez ce que fait chaque outil et ce que contient chaque fichier.

## Ce que devient une classe

Gardez cette image en tête et le reste de la série sera facile à situer. Voici l'intégralité du premier programme C++ du chapitre 3, une classe avec un constructeur et une méthode :

```cpp
class Banner {
public:
    Banner( int x, int y, int* text ) : x( x ), y( y ), text( text ) {}
    void draw() { print_at( x, y, text ); }
private:
    int x;
    int y;
    int* text;
};

Banner banner( 260, 170, "HELLO, WORLD" );
```

et voici ce que `v32c++` écrit pour elle (abrégé ; le listing complet est au chapitre [3](03-hello-world.fr.md#lire-le-c-généré)) :

```c
struct Banner {
    int x;
    int y;
    int * text;
};

Banner banner;

void Banner__Banner__int_int_int_ptr(Banner * this, int x, int y, int * text)
{
    (this->x = x);
    (this->y = y);
    (this->text = text);
}

void Banner__draw__void(Banner * this)
{
    print_at(this->x, this->y, this->text);
}

void main(void)
{
    Banner__Banner__int_int_int_ptr((&banner), 260, 170, "HELLO, WORLD");
    ...
        Banner__draw__void((&banner));
```

Trois choses à remarquer. La classe est une simple `struct` de trois mots. Chaque fonction a un **nom décoré** (`Class__method__parameter-types`), si bien que les surcharges reçoivent des noms différents, et prend `this` comme premier argument explicite. Et l'objet global `banner` n'a pas d'appel de constructeur à sa déclaration : l'appel a été déplacé au début de `main`, parce que le C n'a pas de code qui s'exécute avant `main`. Chaque fonctionnalité de cette série est une variation sur ces trois mouvements.

## Ce que v32cxx ne fait pas

Pour clarifier les attentes dès le début :

- **Il n'exécute pas votre programme.** Il produit du C. Compiler et exécuter sont le travail d'autres outils.
- **Ce n'est pas un compilateur C++ complet.** Pas de templates, d'exceptions, de RTTI ni d'héritage multiple, et une liste de lacunes plus petites. Il rejette ce qu'il ne sait pas faire avec une erreur plutôt que de deviner ; les cas qui demandent votre attention sont listés au chapitre [5](05-cpp-on-vircon32.fr.md#ce-qui-nest-pas-là).
- **Il ne cache pas la machine.** `int` fait un mot, `float` est le seul type flottant, la mémoire est faite de mots, et les fonctions du SDK sont les fonctions C de la plateforme. Les en-têtes C++ les enveloppent (ils ne les remplacent jamais), et vous pouvez toujours appeler directement l'API C.
- **Il ne remplace pas les autres outils.** `compile`, `assemble`, `packrom`, `png2vircon` et `wav2vircon` sont les outils officiels, utilisés tels quels.

Suite : [installer les outils](02-installing.fr.md).

---

[Index](README.fr.md) · [2. Installation](02-installing.fr.md) →
