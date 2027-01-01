[English](18-advanced-features.md) | [Español](18-advanced-features.es.md) | **Français**

# 18. Fonctionnalités avancées

Les chapitres précédents ont utilisé v32cxx comme le feront la plupart des programmes : des classes C++, le SDK, un seul fichier source, le compilateur d'origine. Ce chapitre couvre tout ce qui gravite autour : l'entrée en **C** pur et la façon dont C et C++ se rencontrent, **plusieurs fichiers** et les **bibliothèques**, l'**assembleur en ligne**, les **types `native`** pour les structures des en-têtes C, **`--yield-points`** pour les calculs longs, la compilation d'un **BIOS** au lieu d'une cartouche, la prise en charge du **clavier et de la souris** (v32io), le backend **v32cc**, et ce que coûtent les constructions du C++.

Il vous faut les chapitres [3](03-hello-world.fr.md) et [4](04-the-build-pipeline.fr.md) (la compilation) et [17](17-debugging.fr.md) (lire les diagnostics et le C généré). Les programmes se trouvent dans [`examples/ch18-advanced/`](examples/ch18-advanced/). Tout a été lancé avec v32cxx 20270101-release, v32cc 20270101-release, v32as 20270101-release, v32opt et v32sim 20270101-release, les DevTools officiels v26.11.05 et le StandardBios (`$BIOS` est le chemin de son `StandardBios.v32`).

## Sommaire

- [Mélanger C et C++](#mélanger-c-et-c)
- [Bibliothèques](#bibliothèques)
- [Assembleur en ligne](#assembleur-en-ligne)
- [Types natifs](#types-natifs)
- [Calculs longs : --yield-points](#calculs-longs----yield-points)
- [Compiler un BIOS](#compiler-un-bios)
- [Clavier et souris : v32io](#clavier-et-souris--v32io)
- [Le backend v32cc](#le-backend-v32cc)
- [Performances](#performances)

## Mélanger C et C++

v32cxx lit le C. Un fichier dont le nom se termine par `.c` est transpilé en tant que **C**, pas en C++ ; c'est l'extension qui décide, et elle active pour toute l'exécution un mode qui accepte ce qu'accepte le C ancien et que le C++ refuse : des étiquettes de structure sans espace de noms propre, des prototypes à la K&R qui en disent moins que la définition, des fonctions variadiques, `0` comme pointeur nul, des initialiseurs désignés, `main(argc, argv)`, et d'autres encore ([C_INPUT.md](https://github.com/wedge1020/v32cxx/blob/main/docs/C_INPUT.md) les liste tous). `v32c` est le même programme sous un second nom, pour le C (`v32c game.c` et `v32c++ game.c` font la même chose), et les scripts de compilation qu'il écrit appellent le nom que vous avez utilisé.

[`c/counter.c`](examples/ch18-advanced/c/counter.c) est une cartouche C complète :

```c
/* counter.c : un simple programme C, entrée valide pour v32c++ (chapitre 18) */
#include "video.h"
#include "time.h"
#include "string.h"

struct Counter {
    int value;
    int step;
};

void counter_tick(struct Counter *c) {
    c->value += c->step;
}

struct Counter counter = { 0, 3 };

void main(void) {
    char number[16];
    char label[32];
    while (1) {
        counter_tick(&counter);
        itoa(counter.value, number, 10);
        strcpy(label, "ticks: ");
        strcat(label, number);
        clear_screen(color_black);
        print_at(10, 10, label);
        end_frame();
    }
}
```

```sh
$ v32c -o obj/counter.c counter.c
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
```

![le programme C : ticks: 63 à la trame 20](images/ch18-c-counter.png)

Le C généré est le programme avec l'orthographe de Vircon32 : `Counter` est utilisé sans le mot-clé `struct` (le C de Vircon32 le permet), et les tableaux s'écrivent `char [16] number;` :

```c
void counter_tick(Counter * c)
{
    (c->value += c->step);
}
...
void main(void)
{
    char [16] number;
    char [32] label;
    while (1)
    {
        counter_tick((&counter));
        itoa(counter.value, number, 10);
```

Quand la sortie serait l'entrée (`game.c` vers `game.c`), un `-o` qui nomme l'entrée est une erreur, et sans `-o` v32c++ écrit `game-transpiled.c` ; les exemples précisent toujours `-o obj/name.c`, ce qui évite la question.

> [!NOTE]
> L'entrée en C ne change pas la nature de la machine. `char`, `short` et `int` font tous un mot de 32 bits (`sizeof(char) == sizeof(int) == 1`), `unsigned` est `int`, `double` est `float`, et `NULL` vaut -1 pour le SDK alors que le pointeur nul du C vaut 0 : en mode C, `NULL`, et un littéral `0` utilisé comme pointeur, s'écrivent `((void *)0)`, et un pointeur utilisé comme condition est comparé à 0, si bien que le C portable fonctionne. Ne donnez aux fonctions du SDK que ce qu'elles attendent : `malloc` renvoie -1 en cas d'échec, pas 0.

### Du code C dans du C++

L'autre sens ne demande rien du tout : un fichier `.cpp` peut utiliser le C librement. Structures, tableaux, tampons de `char`, `itoa` et `strcpy` du `string.h` du SDK, pointeurs de fonctions, macros : tous les programmes de ce chapitre le font (`asm.cpp`, `native.cpp` et `perf.cpp` construisent leur texte avec `itoa`/`strcpy`/`strcat` au lieu de `std::string`, pour garder leur code petit et leurs mesures nettes). Prenez le C++ là où une classe aide et le C là où une fonction suffit.

### Ce qui ne se mélange pas : le langage d'un fichier

Toutes les entrées d'une même compilation doivent être en C, ou toutes en C++ :

```sh
$ v32c++ -o obj/x.c libmain.c lib/clamp.cpp
---- error: cannot link C and C++ sources together (libmain.c and /tmp/clamp.cpp) ----
```

Vous ne pouvez pas appeler la fonction d'un fichier C depuis un fichier C++ en liant les deux ; les fichiers sont fusionnés en un seul programme *sous forme de source*, car le compilateur Vircon32 n'a pas d'éditeur de liens. Convertissez le fichier C en C++ (c'est presque toujours déjà valide ; renommez-le) ou l'inverse, et voyez la section suivante pour la façon dont plusieurs fichiers sont liés.

### Plusieurs fichiers, un programme

Donnez plusieurs fichiers à v32c (ou à v32c++, pour des sources C++) et il les lie lui-même, en un seul programme :

```sh
v32c main.c util.c -o obj/main.c
```

Un prototype ou une déclaration `extern` dans un fichier se lie à la définition dans un autre ; un en-tête lu par un fichier n'est pas relu par les autres, comme s'il contenait `#pragma once` ; une fonction ou une variable `static` reste privée à son fichier (renommée en cas de conflit : `helper` dans `b.c` devient `helper__b`) ; le XML de la cartouche et `Make.sh` prennent le nom du premier fichier. Une fonction définie deux fois est une erreur qui nomme les deux endroits :

```sh
$ v32c -o obj/x.c libmain.c lib/clamp.c /tmp/clamp2.c
/tmp/clamp2.c:3: error: multiple definition of 'clampi' (first defined at lib/clamp.c:3)
lib/vecmath.h:6: error: undefined reference to 'lerpi' (declared, never defined)
---- parse failed for libmain.c ----
```

(Le second message dit vrai : `lerpi` est appelée par `libmain.c` et `lerp.c` n'a pas été fourni.) La vérification des références non définies ne concerne que le C ; les fichiers C++ se lient de la même façon, avec les classes dans un `.hpp` partagé et les méthodes définies dans un autre fichier, et `--allow-undefined` transforme la vérification en avertissement quand un prototype nomme quelque chose que le SDK définit lui-même.

## Bibliothèques

Une bibliothèque est un **index** de fichiers sources, `libname.v32a` : pour chaque membre, les symboles qu'il définit et les noms qu'utilise son code. Lier un programme avec elle n'y prend que les membres qui définissent quelque chose dont le programme a besoin, puis les membres dont ceux-là ont besoin, et ainsi de suite. Les membres sont des sources, pas du code objet, et sont donc relus à chaque édition de liens, mais ceux qui ne servent pas ne coûtent rien dans la cartouche. [`mixlib/`](examples/ch18-advanced/mixlib/) a trois membres : `clamp.cpp`, `square.cpp` (que rien n'utilise) et `lerp.cpp`, qui appelle `clampi` :

```cpp
// lerp.cpp : membre 3 de la bibliothèque (appelle clampi, donc entraîne clamp.cpp)
#include "lerp.hpp"
#include "clamp.hpp"
int lerpi(int a, int b, int t256) {
    t256 = clampi(t256, 0, 256);
    return a + (b - a) * t256 / 256;
}
```

et un programme principal qui utilise `lerpi` à travers une classe :

```cpp
// main.cpp : du C++ qui appelle la bibliothèque C (chapitre 18)
#title "Library"
#version 1.0

#include "video.h"
#include "time.h"
#include "string.h"
#include "src/lerp.hpp"

class Meter {
public:
    int low;
    int high;
    Meter(int low, int high) : low(low), high(high) {}
    int at(int t) { return lerpi(low, high, t); }
};

void main() {
    Meter m(100, 200);
    int a = m.at(128);          // 150
    int b = lerpi(0, 10, 999);  // t ramené à 256 : 10
    char number[16];
    char line[32];
    while (true) {
        clear_screen(color_black);
        itoa(a, number, 10); strcpy(line, "at(128) = "); strcat(line, number);
        print_at(10, 10, line);
        itoa(b, number, 10); strcpy(line, "lerp clamped = "); strcat(line, number);
        print_at(10, 30, line);
        end_frame();
    }
}
```

```sh
$ v32c++ --mklib obj/vecmath.v32a src/clamp.cpp src/square.cpp src/lerp.cpp
$ cat obj/vecmath.v32a
v32a 1
member 158 ../src/clamp.cpp
d clampi
member 105 ../src/square.cpp
d sqi
member 220 ../src/lerp.cpp
d lerpi
r clampi
$ v32c++ -o obj/main.c main.cpp obj/vecmath.v32a
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ grep -c sqi obj/main.c
0
```

Chaque membre liste ce qu'il définit (`d`) et ce à quoi il fait référence (`r`) ; `lerp.cpp` fait référence à `clampi`, donc `clamp.cpp` est venu avec lui ; `square.cpp` non (`sqi` n'apparaît nulle part dans le C généré). `-L dir -lvecmath` trouve `libvecmath.v32a` dans un répertoire au lieu de nommer le fichier, et le `Make.sh` généré répète la bibliothèque sur sa ligne de transpilation. L'index contient des chemins relatifs et la taille de chaque membre : gardez donc les membres là où ils étaient et reconstruisez l'index après en avoir modifié un (un membre modifié est une erreur, `library ... is out of date`, et non une incohérence silencieuse). Les `-I` et `-D` donnés à `--mklib` servent à lire les membres et doivent être redonnés lors de l'édition de liens.

![résultats de lerp : at(128) = 150, lerp clamped = 10](images/ch18-lib.png)

La même chose fonctionne pour le C, avec `v32c --mklib` et des membres `.c` : [`c/lib/`](examples/ch18-advanced/c/lib/) et [`c/libmain.c`](examples/ch18-advanced/c/libmain.c) donnent le même écran.

> [!NOTE]
> Le prototype d'une fonction que rien ne définit et que rien n'appelle est retiré du C généré, en C++ comme en C ; un en-tête partagé qui déclare les trois fonctions fonctionne donc pour un programme qui n'en utilise que deux (un membre inutilisé n'est pas lié). Dans la version 20261128, le cas du C++ était une erreur du compilateur C (`function 'sqi__int' has been declared but not fully defined`), et c'est pourquoi `mixlib/src/` donne à chaque membre son propre petit en-tête ; cette organisation reste soignée. Une fonction qui *est* appelée et n'a pas de définition reste une erreur. Utilisez des en-têtes `.hpp` pour vos propres déclarations : un include `.h` est transmis tel quel au C généré, sous forme de texte, et le compilateur C le cherche à côté de `obj/`, sans le trouver.

## Assembleur en ligne

Un bloc `asm` transmet des instructions directement au compilateur Vircon32, et c'est ainsi qu'est écrit le `video.h` du SDK lui-même : chaque fonction GPU est une fine enveloppe `asm { ... }`. v32c++ accepte la forme native et les orthographes de GCC (`asm("..")`, `__asm__`, `asm volatile`), et écrit toujours la forme native à accolades dans le C. [`asm/asm.cpp`](examples/ch18-advanced/asm/asm.cpp) :

```cpp
// asm.cpp : de l'assembleur en ligne depuis le C++ (chapitre 18)
#title "Inline asm"
#version 1.0

#include "video.h"
#include "time.h"
#include "string.h"

// {name} dans le texte est la valeur de la variable C ; le résultat est laissé dans R0.
int addAsm(int a, int b) {
    asm {
        "mov R0, {a}"
        "mov R1, {b}"
        "iadd R0, R1"
    }
}

// Lire directement un port d'E/S : le compteur de trames.
int frameCounter() {
    asm {
        "in R0, TIM_FrameCounter"
    }
}

// Les orthographes de GCC sont acceptées aussi et ressortent sous la même forme à accolades.
void pause() {
    asm volatile("mov R1, R1");     // Vircon32 n'a pas de nop : un déplacement qui ne fait rien
}

// Une méthode peut utiliser asm ; mettez d'abord ce dont l'asm a besoin dans une locale,
// car {this->x} n'est pas valide.
class Accumulator {
public:
    int total;
    Accumulator() : total(0) {}
    void add(int v) {
        int t = total;
        asm {
            "mov R0, {t}"
            "mov R1, {v}"
            "iadd R0, R1"
            "mov {t}, R0"
        }
        total = t;
    }
};

void show(int y, const char *label, int value) {
    char number[16];
    char line[48];
    itoa(value, number, 10);
    strcpy(line, label);
    strcat(line, number);
    print_at(10, y, line);
}

void main() {
    Accumulator acc;
    acc.add(5);
    acc.add(7);
    int sum = addAsm(20, 22);
    pause();
    while (true) {
        clear_screen(color_black);
        show(10, "addAsm(20, 22) = ", sum);
        show(30, "acc.total = ", acc.total);
        show(50, "frame counter = ", frameCounter());
        end_frame();
    }
}
```

![résultats de l'assembleur en ligne : addAsm(20, 22) = 42, acc.total = 12, compteur de trames](images/ch18-asm.png)

Les règles, toutes visibles ci-dessus :

- Le corps est fait de **littéraux de chaîne, une instruction chacun**. `{name}` dans un littéral est la valeur d'une variable C, résolue par le compilateur Vircon32 : `"mov R0, {a}"` charge le paramètre `a` ; `"mov {t}, R0"` écrit dans une locale. Une **fonction qui se termine par un bloc asm renvoie ce que le bloc laisse dans `R0`** (`addAsm` renvoie 42 ; `frameCounter` lit le port `TIM_FrameCounter` dans `R0`).
- Seules des **variables simples** peuvent être nommées. Dans une méthode, copiez d'abord ce dont vous avez besoin dans une locale (`int t = total;`), car `{this->total}` n'est pas valide ; recopiez le résultat ensuite. v32c++ ne réécrit rien à l'intérieur des littéraux.
- Seul l'asm **au niveau instruction** existe : pas de `int x = asm(...)`, et l'asm *étendu* de GCC (`asm("..." : "=r"(x) : "r"(y))`) est refusé avec un message qui renvoie à `{param}`.
- Vircon32 a son propre jeu d'instructions : il n'y a pas de `nop`, donc `asm("nop")` se transpile puis échoue dans l'assembleur (`invalid start of sentence: Identifier: nop`) ; `asm volatile("mov R1, R1")` ne fait rien, en toute légalité. De l'asm écrit pour un autre CPU (le `wfi` de RISC-V) est transmis tel quel et ne veut rien dire ici.
- Le compilateur d'origine n'avertit pas pour les paramètres que seul le corps asm lit, si bien qu'`asm.cpp` se compile sans aucune option. Avec `--silence-unused-args`, v32c++ ajouterait les simples `a;` et `b;` que vous voyez dans ce C généré, car l'option ne regarde pas à l'intérieur des littéraux :

```c
int addAsm__int_int(int a, int b)
{
    a;
    b;
    asm
    {
        "mov R0, {a}"
        "mov R1, {b}"
        "iadd R0, R1"
    }
}
```

- Le compilateur Vircon32 supprime une fonction que rien n'appelle, avec les données de son bloc asm. Appelez-la.
- Le bloc s'exécute au milieu de code compilé. La [convention d'appel](../asmref.fr.md#convention-dappel) traite `R0` à `R10` comme des temporaires, donc un bloc peut les utiliser ; ne modifiez jamais `BP` ni `SP` sans les restaurer, et sauvegardez tout ce que vous dérangez d'autre.

Un `#include` dans le corps d'un `asm { }` est développé là où il se trouve, ce qui permet de garder une table générée dans un fichier à part ; l'assembleur refuse certains noms d'étiquette dans les opérandes, et les noms qui commencent par `__` s'assemblent. Le `v32::IoDevice` des en-têtes v32io s'en sert pour écrire une routine de 68 mots de code machine dans un tableau membre et l'appeler.

## Types natifs

Les en-têtes C du SDK définissent des types (`date_info`, `time_info`, `game_signature`, `malloc_block`) et des fonctions qui les prennent. v32c++ lit un `.h` transmis tel quel, mais un type dont il ne peut pas voir la disposition est *opaque* : `native Name;` le déclare pour qu'il puisse être utilisé comme **pointeur ou référence**, et rien d'autre. Le compilateur en aval connaît la vraie disposition, v32c++ n'émet rien pour la déclaration, et toute utilisation par valeur (une locale, un paramètre, une valeur de retour, un membre, `sizeof`) est une erreur, car utiliser par valeur un type de taille inconnue produirait sans rien dire le mauvais emplacement de pile :

```sh
$ v32c++ -o obj/nat2.c nat2.cpp
semantic error at nat2.cpp:5: native type 'game_signature' may only be used by pointer or reference (its layout is defined in a C header this transpiler does not parse)
semantic error at nat2.cpp:4: native type 'game_signature' may only be used by pointer or reference (its layout is defined in a C header this transpiler does not parse)
---- 2 semantic error(s) in nat2.cpp ----
```

Une structure simple dans un en-tête du SDK n'a **pas** besoin de rester opaque. En récoltant un en-tête, la pré-analyse lit chaque `struct NAME { ... };` dont les membres sont tous des int, des float, des bool, des char, des pointeurs ou des tableaux de ceux-ci, et remplace la ligne `native NAME;` par la structure : les locales par valeur, les paramètres et `sizeof` fonctionnent alors. `date_info` et `time_info` sont de telles structures. [`native/native.cpp`](examples/ch18-advanced/native/native.cpp) utilise à la fois une vraie structure et un type natif :

```cpp
// native.cpp : les types des en-têtes C vus depuis le C++ (chapitre 18)
#title "Native types"
#version 1.0

#include "video.h"
#include "time.h"
#include "memcard.h"
#include "string.h"

native game_signature;            // disposition inconnue ici : pointeurs seulement

// Un game_signature est un bloc de 20 mots ; c'est le côté C++ qui possède le stockage.
int mySignature[20] = "NATIVE";

bool cardMatches(int *sig) {
    return card_signature_matches((game_signature *)sig);
}

void show(int y, const char *label, int value) {
    char number[16];
    char line[48];
    itoa(value, number, 10);
    strcpy(line, label);
    strcat(line, number);
    print_at(10, y, line);
}

void main() {
    date_info d;                  // de simples champs int : la structure de l'en-tête est lue
    time_info t;
    int now = get_date();
    translate_date(now, &d);
    translate_time(get_time(), &t);
    while (true) {
        clear_screen(color_black);
        show(10, "year:  ", d.year);
        show(30, "month: ", d.month);
        show(50, "day:   ", d.day);
        show(70, "hour:  ", t.hours);
        show(90, "card:  ", card_is_connected());
        if (card_is_connected()) show(110, "match: ", cardMatches(mySignature));
        end_frame();
    }
}
```

```sh
$ v32sim -B $BIOS --fast -q -r -x --fixed-clock=2026,332,3700 --max-frames=300 --screenshot-at=20 --screenshot-file=obj/native-%d.png bin/native.v32 </dev/null
```

![résultats de translate_date et translate_time : année 2026, mois 11, jour 29, heure 1, carte 0](images/ch18-native.png)

`--fixed-clock=Y,D,S` fait démarrer la date de la console en l'an 2026, au jour 332 de l'année (en partant de zéro : le 29 novembre) et à 3700 secondes : le programme affiche 2026, 11, 29 et l'heure 1. `date_info d;` est une locale par valeur d'une structure que l'en-tête a définie, et `translate_date(now, &d)` est la vraie fonction du SDK. `game_signature` est un `typedef int[20]` : le programme possède donc le stockage sous forme de `int mySignature[20]`, que les fonctions de la carte mémoire acceptent après une conversion à la frontière C (`(game_signature *)sig`) : c'est le schéma qu'utilise `v32/memcard.hpp`. Un `native` portant sur un nom qui n'existe pas en aval n'est vérifié qu'à l'exécution du compilateur C, comme n'importe quelle faute de frappe dans un appel transmis tel quel.

## Calculs longs : --yield-points

Une trame dispose de 250 000 cycles ([chapitre 9](09-game-loop-and-scenes.fr.md#le-budget-de-cycles)), et une fonction qui en demande davantage met simplement la trame en retard. `--yield-points[=N]` insère

```c
if (get_cycle_counter() > N) yield();
```

à chaque entrée de fonction, chaque corps de boucle et chaque étiquette (N vaut 100000 par défaut), si bien qu'un long calcul rend la main avant la fin de la trame : c'est la **préemption coopérative**. Le `yield()` est *votre* fonction (`--yield-func=NAME` la renomme, `--yield-counter=NAME` renomme celle du compteur de cycles), qui en général affiche une trame et appelle `end_frame()` ; une fonction marquée `__attribute__((no_yield))`, une fonction qui contient de l'`asm`, et les fonctions d'aide `__v32_*` sont ignorées. [`yield/yield.cpp`](examples/ch18-advanced/yield/yield.cpp) compte les nombres premiers inférieurs à 20000 sans aucun `end_frame()` dans le travail :

```cpp
// yield.cpp : --yield-points répartit un long calcul sur plusieurs trames (chapitre 18)
#title "Yield points"
#version 1.0

#include "video.h"
#include "time.h"
#include "string.h"

void yield();                     // déclarée d'abord : les vérifications insérées l'appellent

int frames = 0;
int progress = 0;

// Appelée par les vérifications insérées une fois qu'une trame a utilisé sa part de cycles.
// C'est une fonction du programme lui-même : ici, elle se contente d'afficher une trame et d'attendre.
__attribute__((no_yield)) void yield() {
    char number[16];
    char line[48];
    frames++;
    itoa(progress, number, 10);
    strcpy(line, "counted to ");
    strcat(line, number);
    clear_screen(color_black);
    print_at(10, 10, line);
    end_frame();
}

// Un long travail sans end_frame() : plusieurs millions de cycles.
int countPrimes(int limit) {
    int count = 0;
    for (int n = 2; n < limit; n++) {
        bool prime = true;
        for (int d = 2; d * d <= n; d++) {
            if (n % d == 0) { prime = false; break; }
        }
        if (prime) count++;
        progress = n;
    }
    return count;
}

void main() {
    int primes = countPrimes(20000);
    char number[16];
    char line[48];
    while (true) {
        itoa(primes, number, 10);
        strcpy(line, "primes below 20000: ");
        strcat(line, number);
        clear_screen(color_black);
        print_at(10, 10, line);
        itoa(frames, number, 10);
        strcpy(line, "yields: ");
        strcat(line, number);
        print_at(10, 30, line);
        end_frame();
    }
}
```

Deux détails comptent. `yield` elle-même doit être marquée `no_yield` (sinon chaque vérification s'appellerait elle-même), et `--yield-func=` prend le nom que vous avez écrit dans la source (`yield` ; le nom décoré du C généré, `yield__void`, est accepté aussi). Compilez le programme simple et celui avec vérifications, et laissez v32sim décrire les trames :

```sh
$ v32c++ -o obj/plain.c yield.cpp && ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ v32c++ --yield-points=200000 --yield-func=yield -o obj/yield.c yield.cpp && ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ for c in plain yield; do echo "== $c"; v32sim -B $BIOS --fast -q -r -x --max-frames=700 --frame-stats=obj/$c.csv --frame-stats-skip=250 bin/$c.v32 </dev/null 2>&1 | grep 'cpu: \|cpu.cycles'; done
== plain
[frame-stats] cpu: mean 5.56%  p95 1.03%  max 100.00%  frames at 100%: 20
[frame-stats] cpu.cycles            13906.38    2582    2582  250000  250000      6257872
== yield
[frame-stats] cpu: mean 8.74%  p95 80.54%  max 80.55%  frames at 100%: 0
[frame-stats] cpu.cycles            21844.85    2684  201345  201365  201370      9830184
```

Le programme simple a **20 trames à 100 %** d'affilée ; l'écran ne montre rien de nouveau pendant un tiers de seconde. Avec les vérifications, aucune trame ne dépasse 80,55 % (200 000 plus ce que laisse la granularité d'une vérification), et 43 trames montrent la progression (`counted to 4492`, comme sur la capture ci-dessous). Le prix, ce sont les vérifications : l'exécution complète coûte 9,83 millions de cycles au lieu de 6,26 millions (cette boucle n'est faite que d'entrées de fonction et de corps de boucle, le pire cas), et le travail prend 43 trames au lieu de 20. Utilisez-le quand un long travail doit garder l'écran vivant et que vous ne pouvez pas le restructurer en une machine à états à vous ; N doit être bien inférieur à 250 000 pour qu'une vérification ait de la place pour tomber avant la fin de la trame, et bien supérieur au travail d'une itération.

![la version avec yield en plein travail : counted to 4492](images/ch18-yield.png)

## Compiler un BIOS

Le BIOS est lui aussi un programme : `-b` en transpile un (le `<rom>` du XML reçoit `type="bios"`, et le `Make.sh` généré appelle `compile -b` et `assemble -b`). v32c++ vérifie la forme d'un BIOS et signale toutes les infractions d'un coup : **exactement une `#texture`**, au plus un `#sound`, et un `void error_handler()` à côté de `main`. La console démarre le CPU en `0x10000004` ; les quatre premiers mots sont le **vecteur d'erreur**, vers lequel le CPU saute en cas d'erreur CPU ; le BIOS démarre la cartouche en appelant son premier mot, `0x20000000`. [`mybios/mybios.cpp`](examples/ch18-advanced/mybios/mybios.cpp) est le plus petit BIOS utile :

```cpp
// mybios.cpp : le plus petit BIOS utile écrit en C++ (chapitre 18)
// Compilez avec -b. Affiche un écran vert pendant 30 trames, puis démarre la cartouche.
// Une erreur CPU aboutit dans error_handler() : un écran rouge, et le code d'erreur
// conservé dans une globale où un débogueur peut le lire.
#title "My BIOS"
#version 1.0

#texture unused "assets/texture.png"        // un BIOS contient exactement une texture ...
#sound   silence "assets/silence.wav"       // ... et au plus un son

#include "video.h"
#include "time.h"

int errorSeen = 0;                          // mot 0 de la RAM : rien n'est alloué, c'est donc la première globale

void error_handler() {
    errorSeen = 1;
    clear_screen(color_red);
}

void main() {
    for (int i = 0; i < 30; i++) {
        clear_screen(color_green);
        end_frame();
    }
    asm {
        "call 0x20000000"                   // le premier mot de la cartouche
    }
}
```

et [`cart.cpp`](examples/ch18-advanced/mybios/cart.cpp) est une cartouche pour l'essayer ; `-DFAIL` lui fait d'abord diviser par zéro. `make_assets.py` écrit la texture et le son de remplissage dont un BIOS a besoin :

```sh
$ python3 make_assets.py
wrote assets/texture.png and assets/silence.wav
$ v32c++ -b -o obj/mybios.c mybios.cpp && ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ v32c++ -o obj/cart.c cart.cpp && ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ v32c++ -DFAIL -o obj/fail.c cart.cpp && ./Make.sh | tail -n 1
BUILD SUCCESSFUL
```

(`Make.sh` est réécrit à chaque exécution de v32c++ : lancez-le donc juste après la transpilation qui l'a écrit ; il compile le fichier que vous venez de transpiler.) v32sim exécute un BIOS à vous avec `-B`, à la place du StandardBios. La première cartouche démarre normalement après les 30 trames vertes ; la seconde divise par zéro :

```sh
$ v32sim -B bin/mybios.v32 --fast -q -r -x --max-frames=100 --screenshot-at=10,60 --screenshot-file=obj/cart-%d.png bin/cart.v32 </dev/null; echo "exit status $?"
[screenshot] frame 10: wrote obj/cart-10.png
[screenshot] frame 60: wrote obj/cart-60.png
exit status 2
$ v32sim -B bin/mybios.v32 --fast -q -r -x --max-frames=100 bin/fail.v32 </dev/null; echo "exit status $?"
[v32sim] system error 6 at IP=0x200000C1
exit status 3
```

La trame 10 est verte (le BIOS), la trame 60 bleue (la cartouche). Dans une session, le vecteur d'erreur s'exécute et l'on peut relire ce que le BIOS a enregistré ([`fail.cmd`](examples/ch18-advanced/mybios/fail.cmd)) :

```sh
$ cat fail.cmd
# a CPU error stops v32sim at the BIOS error vector; let error_handler() run, then look
continue
break 0x10000002
continue
print/d ram:0x0
screenshot obj/bios-fail.png
quit
$ v32sim -B bin/mybios.v32 --fast -q --source bin/fail.v32 < fail.cmd
[breakpoint] triggered on 0x10000002
0x00000000/d: 1
[screenshot] wrote obj/bios-fail.png
```

![l'écran d'erreur du BIOS, entièrement rouge](images/ch18-bios-fail.png)

`errorSeen` vit au mot 0 de la RAM : le programme du BIOS n'alloue rien, sa première globale est donc le premier mot de la RAM (un programme qui lie l'allocateur du SDK y trouve ce dernier aux mots 0 à 2). L'écran rouge est l'`error_handler()` du BIOS, le **1** est l'indicateur qu'il a positionné. Ce BIOS et celui du chapitre 16 de la série sur l'assembleur sont interchangeables du point de vue de v32sim ; voir la [série sur l'assembleur](../v32as/16-advanced-features.fr.md#compilations-de-bios).

## Clavier et souris : v32io

La console n'a pas de port clavier ni souris. Un **périphérique v32io** est une manette dont les 11 commandes transportent des données de clavier ou de souris, et trois en-têtes, `<v32/v32io.hpp>`, `<v32/keyboard.hpp>` et `<v32/mouse.hpp>`, les décodent en objets `v32::Keyboard` et `v32::Mouse` ([V32IO.md](https://github.com/wedge1020/v32cxx/blob/main/docs/V32IO.md) est le guide complet).

> [!IMPORTANT]
> **Cela nécessite un périphérique v32io** : soit l'adaptateur matériel v32io (un clavier ou une souris USB dans la carte v32io-pico, qui fonctionne avec n'importe quel émulateur Vircon32), soit un DesktopEmulator Vircon32 modifié avec les périphériques de manette `v32kbd` / `v32mouse` (la branche `v32io` du fork ComputerSoftware, ou l'émulateur d'origine avec les correctifs du dépôt v32io). Le périphérique clavier propre à l'émulateur d'origine n'est **pas** un clavier v32io, et rien dans une cartouche ne peut y changer quoi que ce soit. **v32sim** émule lui-même un clavier et une souris v32io, et c'est ainsi que l'exemple ci-dessous a été lancé.

[`v32io/typing.cpp`](examples/ch18-advanced/v32io/typing.cpp) :

```cpp
// typing.cpp : un clavier sur la manette 2 avec le pilote v32io (chapitre 18)
#title "Typing"
#version 1.0

#include "video.h"
#include "time.h"
#include <string>
#include <v32/keyboard.hpp>

v32::Keyboard keyboard(v32::SecondGamepadPort);   // un clavier v32io sur la « Gamepad 2 »

void main() {
    std::string text;
    int pressed = 0;
    while (true) {
        keyboard.probe();                         // une fois à CHAQUE trame
        for (int key = keyboard.read(); key > 0; key = keyboard.read()) {
            pressed++;
            if (key == v32::KeyEnter) text.clear();
            else if (key == v32::KeyBackspace) { if (!text.empty()) text.pop_back(); }
            else if (keyboard.glyph(key) > 0) text += (char)keyboard.glyph(key);
        }
        clear_screen(color_black);
        print_at(10, 10, "type something (Enter clears)");
        print_at(10, 40, text.c_str());
        std::string info = "keys read: " + std::to_string(pressed);
        print_at(10, 330, info.c_str());
        end_frame();
    }
}
```

Trois règles y apparaissent. Le périphérique est un objet global ordinaire avec son port de manette (`SecondGamepadPort` est la « Gamepad 2 »). `probe()` doit être appelée **une fois à chaque trame**, avant `end_frame()` : la console ne met à jour les manettes qu'entre les trames, et un clavier signale au plus un événement de touche par trame, si bien qu'une trame sans sondage peut perdre une touche. Et `read()` renvoie le caractère tapé (majuscule et verrouillage des majuscules appliqués) ou un code de touche inférieur à 32, que `glyph()` transforme en quelque chose que l'on peut dessiner (0 pour les touches sans caractère). Utilisez `read()` pour du texte, `is_down()` pour des commandes de jeu maintenues, et `next_event()` quand l'appui et le relâchement comptent tous deux.

Les en-têtes `v32::` sont du source C++ intégré à votre programme, trouvés à côté de l'exécutable `v32c++` (une copie installée ou un arbre de compilation ; `-I` nomme un autre dossier qui contient `v32/`) :

```sh
$ v32c++ --silence-unused-args -o obj/typing.c typing.cpp
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
```

v32sim joue le rôle du clavier avec `--v32kbd=1` (le port 1 est la Gamepad 2 ; sans numéro, v32sim 20261224-dev ou plus récent utilise le port 2, la Gamepad 3, si bien qu'un programme écrit pour ce port passe `v32::ThirdGamepadPort`) et un fichier de commandes qui tape :

```sh
$ cat typing.cmd
# v32sim plays the part of a v32io keyboard on Gamepad 2 (--v32kbd=1)
run 300
kbd type "Hello, v32io!"
run 60
screenshot obj/typing.png
quit
$ v32sim -B $BIOS --fast -q --v32kbd=1 -C typing.cmd bin/typing.v32
[screenshot] wrote obj/typing.png
```

![le programme de saisie après « Hello, v32io! » : le texte, et 15 touches lues](images/ch18-typing.png)

Le compteur indique **15**, pas 13 : les deux caractères obtenus avec la touche majuscule (`H` et `!`) arrivent sous la forme d'un appui sur la touche majuscule suivi du caractère, et `read()` renvoie aussi le code de la touche majuscule ; `glyph()` vaut 0 pour elle, donc le texte l'ignore. Pour des tests scriptés d'un jeu entier, le `tools/v32io-script.py` de v32sim transforme des actions (`kbd 1 type Hello`, `mouse 2 click left`) en script d'entrées. Les classes portent leur nom nu dans le C généré (`Keyboard`, `Mouse`, `IoDevice`), si bien qu'un programme ne peut pas définir une classe à lui portant l'un de ces noms.

## Le backend v32cc

Le `compile` d'origine est utilisé par défaut, mais `--compiler=v32cc` fait appeler au `Make.sh` généré **v32cc**, le compilateur C de la communauté, sous la forme `v32cc -S --target-compat=v32cxx` (et avec `-g`, aussi `-g`). Vous avez déjà rencontré ce qu'il change :

- **Des diagnostics dans vos lignes, et tous.** Avec `--line-markers` (implicite avec `-g`), v32cc nomme votre fichier `.cpp` et votre ligne, et signale toutes les erreurs, là où le compilateur d'origine s'arrête à la première, en numéros de ligne du C ([chapitre 17](17-debugging.fr.md#le-compilateur-c)).
- **Le débogage au niveau source avec variables locales** dans v32sim ([chapitre 17](17-debugging.fr.md#déboguer-avec-v32sim)).
- **Un `NULL` différent.** v32cc avec `--target-compat=v32cxx` fait valoir `NULL` 0 ; celui du compilateur d'origine vaut -1, si bien qu'un déréférencement nul est une erreur CPU avec le compilateur d'origine et passe sans bruit avec v32cc (chapitre 17). N'écrivez jamais de code qui compte sur l'un ou l'autre.
- **Un code différent.** Le même C se compile en un assembleur différent, si bien que les nombres de cycles diffèrent (section suivante).

Compilez avec l'un ou l'autre de la même façon, et comparez : `Make.sh` est la seule différence.

```sh
$ v32c++ --compiler=v32cc -o obj/perf.c perf.cpp && ./Make.sh | tail -n 1
BUILD SUCCESSFUL
```

**Une seule option suffit.** `--compiler=v32cc` implique l'assembleur : le `Make.sh` généré appelle `v32as -B -c` (qui lit l'assembleur de v32cc, et c'est lui qui transporte les informations de débogage) ; l'`assemble` officiel le refuse (`obj/main.asm:12: lexer error: character '.' is not a valid identifier start`), donc ne nommez un autre assembleur que si vous savez qu'il lit cette sortie. `--compiler-style=stock|v32cc` impose la façon dont la commande est appelée quand son nom ne le dit pas, et `V32CXX_COMPILER` dans l'environnement fixe la valeur par défaut.

## Performances

[`perf/perf.cpp`](examples/ch18-advanced/perf/perf.cpp) mesure ce que coûtent les constructions du C++, en cycles CPU, en exécutant chacune 100 fois dans une trame et en chronométrant avec `get_cycle_counter()` :

```cpp
#include "time.h"
#include <vector>

#define CALLS 100

int plainAdd(int a, int b) { return a + b; }

class Counter {
public:
    int n;
    Counter() : n(0) {}
    void bump() { n++; }                    // une méthode : this est passé explicitement
    int get() { return n; }
};

class Base {
public:
    virtual int value() { return 1; }
};

class Derived : public Base {
public:
    virtual int value() { return 2; }
};

class Value {                               // un petit type valeur avec un opérateur
public:
    int v;
    Value(int v) : v(v) {}
    Value operator+(const Value &o) const { return Value(v + o.v); }
};

int results[8];

void main() {
    int t, sum = 0;

    t = get_cycle_counter();
    for (int i = 0; i < CALLS; i++) sum += i;
    results[0] = get_cycle_counter() - t;               // 0 : la boucle vide avec une addition

    t = get_cycle_counter();
    for (int i = 0; i < CALLS; i++) sum = plainAdd(sum, i);
    results[1] = get_cycle_counter() - t;               // 1 : un appel de fonction libre

    Counter c;
    t = get_cycle_counter();
    for (int i = 0; i < CALLS; i++) c.bump();
    results[2] = get_cycle_counter() - t;               // 2 : un appel de méthode

    Derived d;
    Base *b = &d;
    t = get_cycle_counter();
    for (int i = 0; i < CALLS; i++) sum += b->value();
    results[3] = get_cycle_counter() - t;               // 3 : un appel virtuel

    Value x(1), y(2);
    t = get_cycle_counter();
    for (int i = 0; i < CALLS; i++) x = x + y;
    results[4] = get_cycle_counter() - t;               // 4 : operator+ sur un type valeur

    std::vector<int> v;
    v.reserve(CALLS);
    t = get_cycle_counter();
    for (int i = 0; i < CALLS; i++) v.push_back(i);
    results[5] = get_cycle_counter() - t;               // 5 : push_back après reserve

    results[6] = sum + c.get() + x.v;                   // garder le travail en vie
    while (true) {
        clear_screen(color_black);
        end_frame();
    }
}
```

Compilé de quatre façons, avec le compilateur d'origine et avec v32cc, chacun en cartouche normale et en cartouche optimisée que `Make.sh` construit à côté (`v32opt -O3`), et vidé depuis la RAM (`--dump=12@0` ; le tableau des résultats est au mot 3 pour la compilation d'origine, au mot 4 pour v32cc, comme l'indique la ligne `%define global_results` du `.asm`) :

```sh
$ for c in stock stockOpt v32cc v32ccOpt; do echo -n "$c: "; v32sim -B $BIOS --fast -q -r --max-frames=300 --dump=12@0 $c.v32 </dev/null | tr '\n' ' '; echo; done
stock: 1048576 3145727 1048576 1215 2915 2115 2915 5015 4215 10401 0 536871807
stockOpt: 1048576 3145727 1048576 1107 2507 1407 2507 4008 4107 10401 0 536871292
v32cc: 0 1048576 3145727 1048576 1213 2513 2213 3013 5313 3913 10401 0
v32ccOpt: 0 1048576 3145727 1048576 1107 2307 1307 2707 4307 3807 10401 0
```

(Les premiers mots sont ceux de l'allocateur du SDK.) Cycles **par itération** (le total des 100 appels divisé par 100, ce qui inclut les quelque 12 de la boucle elle-même) :

| Test | origine | origine + opt | v32cc | v32cc + opt |
|---|---:|---:|---:|---:|
| boucle vide, `sum += i` | 12 | 11 | 12 | 11 |
| appel de fonction libre `plainAdd(sum, i)` | 29 | 25 | 25 | 23 |
| appel de méthode `c.bump()` (`n++`) | 21 | 14 | 22 | 13 |
| appel virtuel `b->value()` | 29 | 25 | 30 | 27 |
| `x = x + y` avec un type valeur et `operator+` | 50 | 40 | 53 | 43 |
| `push_back` après `reserve` | 42 | 41 | 39 | 38 |
| taille du code de la cartouche (`.vbin`, octets) | 6256 | 4052 | 4184 | 3576 |

Ce qu'on en tire :

- **Un appel coûte environ 17 cycles** de plus que la boucle (29 contre 12), et tout ce qui est construit à partir d'appels coûte autant plus son corps. Un **appel virtuel coûte autant qu'un appel simple** dans ce programme (29 contre 29 avec le compilateur d'origine) : la consultation de la table, ce sont deux chargements de plus, que l'appel et le retour éclipsent. C'est la réponse à « puis-je me permettre `virtual` dans un jeu ? » : oui, appel par appel ; voir le [chapitre 7](07-inheritance-and-virtual.fr.md#ce-que-coûte-un-appel-virtuel). Ce que vous ne pouvez pas vous permettre, c'est *cent mille* de quoi que ce soit par trame.
- **Un opérateur sur un type valeur est un appel de fonction** (50 pour `x = x + y` : un appel pour `operator+`, un appel de constructeur pour le résultat, une affectation). Très bien pour un `Vec2` dans une mise à jour, coûteux dans une boucle interne sur des milliers de particules, où un simple `x += dx; y += dy` sur des champs coûte quelques cycles.
- **v32opt retire ici environ 10 à 35 % des cycles et 15 à 35 % du code** (de 6256 à 4052 octets avec le compilateur d'origine), et ne coûte rien dans la source. C'est l'accélération la moins chère qui soit. Testez la cartouche optimisée autant que la normale : c'est un programme différent pour le débogueur, et la compilation produit les fichiers `Opt` à côté des fichiers normaux.
- **Les deux compilateurs sont proches** (à environ 15 % près, dans des sens différents selon la construction) ; le code de v32cc est plus petit (4184 contre 6256 octets avant optimisation). Choisissez d'après les diagnostics et le débogueur, pas d'après la vitesse.
- **Ce n'est pas dans `virtual`, les références et `this` que passe le temps.** Les coûts qui comptent, dans l'ordre où ils ont été mesurés dans cette série : construire du texte à chaque trame ([chapitre 16](16-containers-strings-and-generics.fr.md#ce-que-cela-coûte) : 896 cycles pour une étiquette), copier des `std::string` entiers (159 pour une copie par valeur), faire grandir des vectors (deux fois plus cher sans `reserve`), un dépassement du budget de pixels ([chapitre 10](10-graphics.fr.md#le-budget-de-pixels) : le GPU, pas le CPU), et les vérifications de `--yield-points` (environ 1,5 fois sur une boucle serrée). Profilez d'abord : `v32sim --profile-by=function --profile-top=8` sur une compilation `-g` nomme les fonctions C++ ([chapitre 17](17-debugging.fr.md#où-passe-le-temps)), et `--frame-stats` donne le pourcentage de CPU et de GPU pour chaque trame.

> [!TIP]
> Ce qui coûte vraiment, et qui est entre vos mains : passez les objets par pointeur ou par `const &` ; faites un `reserve` sur les vectors ; gardez une étiquette de texte jusqu'à ce que sa valeur change ; limitez les opérateurs des boucles critiques à des champs ; copiez `size()` dans une locale dans une boucle critique sur un vector ; et faites de la **trame** l'unité de travail : mise à jour, dessin, `end_frame()`.

---

← [17. Débogage](17-debugging.fr.md) · [Index](README.fr.md)
