[English](08-memory.md) | [Español](08-memory.es.md) | **Français**

# 8. Mémoire

Le C++ rend l'allocation facile : `new Enemy`, `std::vector`, une chaîne qui grandit. Sur une console dotée de 4 millions de mots de RAM, d'une trame fixe de 250 000 cycles et
d'aucun système d'exploitation, la question utile est **où vit chaque objet, combien coûte chaque façon d'en créer un, et
ce qu'il advient de la mémoire ensuite**. Ce chapitre cartographie les trois emplacements (portée fichier, pile, tas), montre `new`, `delete` et les tableaux d'objets
et ce qu'ils deviennent, mesure le tas, présente les trois allocateurs que v32cxx peut générer (`--alloc=malloc|arena|gc`), et se termine par la technique adoptée par la plupart
des vrais jeux : les **réserves d'objets** (*object pools*), pour que rien ne soit alloué pendant que le jeu tourne.

Il vous faut les chapitres [6](06-classes-and-objects.fr.md) et [7](07-inheritance-and-virtual.fr.md). Les programmes se trouvent dans
[`examples/ch08-memory/`](examples/ch08-memory/README.fr.md) ; compilez comme avant. Ceux qui ont besoin d'un allocateur l'indiquent dans leur premier commentaire
(`v32c++ --alloc=arena arena.cpp`).

## Sommaire

- [Où vivent les objets](#où-vivent-les-objets)
- [new et delete](#new-et-delete)
- [Mesurer le tas](#mesurer-le-tas)
- [Allocateurs](#allocateurs)
- [Réserves d'objets](#réserves-dobjets)
- [Les règles pour un jeu](#les-règles-pour-un-jeu)
- [Résumé](#résumé)

## Où vivent les objets

La RAM fait 4M mots, de `0x00000000` à `0x003FFFFF` ([carte de la mémoire](../asmref.fr.md#carte-de-la-mémoire-de-vircon32)). Le SDK et le code généré la divisent par convention :

```text
0x000000  +--------------------+
          | globales, objets   |   variables et objets, disposés par le compilateur,
          | portée fichier,    |   à partir de l'adresse 0 en montant
          | chaînes            |
          +--------------------+
0x100000  | tas                |   le malloc/free du SDK : 2M mots (misc.h : malloc_start_address)
          |                    |
0x2FFFFF  +--------------------+
          | pile               |   croît VERS LE BAS depuis le haut de la RAM :
          |                    |   variables locales, paramètres, adresses de retour
0x3FFFFF  +--------------------+
```

`where.cpp` affiche une adresse de chaque sorte :

```cpp
// where.cpp : où vivent les objets : portée fichier, pile et tas
#title "where"
#include "../ch05-language/show.hpp"
#include "heap.hpp"

class Thing {
public:
    int a;
    int b;
    Thing() : a(1), b(2) { }
};

int plain_global = 5;                   // une variable globale
Thing global_thing;                     // un objet global (construit au début de main)
Thing global_array[4];                  // un tableau d'objets globaux

void deeper(int depth) {
    Thing local;                        // un objet sur la pile
    if (depth == 0) {
        show::add_hex("stack, 3 calls deep:     0x", (int)&local);
        return;
    }
    deeper(depth - 1);
}

int main() {
    Thing local_thing;
    Thing *heap_thing = new Thing();
    int  *heap_ints = new int[100];
    Thing *heap_array = new Thing[4];

    show::add_hex("plain_global:            0x", (int)&plain_global);
    show::add_hex("global_thing:            0x", (int)&global_thing);
    show::add_hex("global_array[0]:         0x", (int)&global_array[0]);
    show::add_hex("global_array[3]:         0x", (int)&global_array[3]);
    show::add_hex("local_thing (main):      0x", (int)&local_thing);
    deeper(2);
    show::add_hex("new Thing:               0x", (int)heap_thing);
    show::add_hex("new int[100]:            0x", (int)heap_ints);
    show::add_hex("new Thing[4]:            0x", (int)heap_array);
    show::add_hex("heap starts at:          0x", (int)malloc_start_address);
    show::add_hex("heap ends at:            0x", (int)malloc_end_address);
    show::add("sizeof(Thing) in words:   ", (int)sizeof(Thing));
    show::add("heap blocks:              ", heap_blocks());
    show::add("heap words in use:        ", heap_used());

    delete heap_thing;
    delete[] heap_ints;
    delete[] heap_array;
    show::add("after the deletes: blocks ", heap_blocks());
    show::add("  words in use:           ", heap_used());
    show::add("  free words:             ", heap_free());
    show::forever();
    return 0;
}
```

```text
plain_global:            0x4B4
global_thing:            0x4B5
global_array[0]:         0x4B7
global_array[3]:         0x4BD
local_thing (main):      0x3FFFEC
stack, 3 calls deep:     0x3FFFD5
new Thing:               0x2FFFFE
new int[100]:            0x2FFF96
new Thing[4]:            0x2FFF8A
heap starts at:          0x100000
heap ends at:            0x2FFFFF
sizeof(Thing) in words:   2
heap blocks:              4
heap words in use:        122
after the deletes: blocks 1
  words in use:           0
  free words:             2097152
```

Comment le lire :

- **La portée fichier** (globales, objets globaux, tableaux globaux) : près de l'adresse 0 (`0x4B4` ici, après les variables propres du programme et ses données de chaînes). Le
  stockage existe pendant toute l'exécution ; les objets dotés de constructeurs sont construits au début de `main`
  ([chapitre 6](06-classes-and-objects.fr.md#constructeurs-et-destructeurs)). Cela ne coûte rien à l'exécution, et la taille est fixée à la compilation. **C'est ici que
  doit vivre l'essentiel de l'état du jeu** : cela ne peut pas échouer, ne peut pas fuir et ne se fragmente jamais.
- **La pile** (variables locales) : en haut de la RAM, croissant vers le bas. Chaque appel abaisse le pointeur de pile de la taille des variables locales de l'appelé plus l'adresse de retour ; les trois appels de
  `deeper()` ont déplacé la variable locale de `0x3FFFEC` à `0x3FFFD5`, soit **23 mots pour trois appels** d'une fonction ayant une variable locale de deux mots. Créer un objet local coûte quelques
  instructions plus son constructeur ([chapitre 6](06-classes-and-objects.fr.md#le-coût-de-this)), et le détruire coûte l'appel du destructeur. Ne mettez pas de grands tableaux sur la
  pile : rien n'empêche la pile de descendre jusque dans le tas (la console ne lève `StackOverflow` qu'à l'adresse 0).
- **Le tas** (`new`, `malloc`, `std::vector` et le `std::string` qui n'alloue pas) : l'allocateur du SDK dans `misc.h`, qui sert 2M mots
  de `0x100000` à `0x2FFFFF`. Remarquez les adresses : les blocs sont distribués depuis le **haut** de cette région, en descendant.

Une règle empirique pour savoir quoi mettre où :

| Objet | Où le mettre | Pourquoi |
|---|---|---|
| le jeu, le monde, les objets de scène, les réserves | portée fichier | un seul de chaque, vit pendant toute l'exécution |
| un `Vec2`, un temporaire, une garde comme `Tint` | la pile | à portée limitée, libéré par l'accolade fermante |
| une chose dont le nombre ou la durée de vie n'est pas connu à la compilation | le tas, ou une réserve | le seul choix possible |

## new et delete

`new T(args)` alloue `sizeof(T)` mots sur le tas et appelle le constructeur ; `delete p` appelle le destructeur (à travers la vtable s'il est virtuel) et libère les
mots. `new T[n]` construit `n` éléments, dans l'ordre, et `delete[]` les détruit en commençant par le dernier. Tout cela est du C généré (tiré de
`where.cpp` ; commentaires de `-vv` omis) :

```c
Thing *v32_new_Thing(void)                         // en gros : new Thing()
{
    Thing *self = (Thing *)malloc(sizeof(Thing));
    Thing__Thing__void(self);
    return self;
}

void v32_delete_Thing(Thing *ptr)                  // delete p
{
    if (ptr == NULL) return;
    Thing__dtor__void(ptr);
    free(ptr);
}
```

Des détails bons à savoir, tous tirés du README de v32cxx :

- `new T[n]` d'une classe dotée d'un destructeur alloue **un mot de plus** devant les éléments pour mémoriser `n`, afin que `delete[]` puisse les détruire (`new int[100]`, un simple
  tableau, n'a pas d'en-tête). Un `delete` sur un tableau alloué avec `new[]`, ou un `delete[]` sur un objet seul, est la même erreur qu'en C++ : appariez-les.
- `new T[n]{a, b}` construit les premiers éléments à partir de la liste et construit les autres par défaut. `n` peut être une valeur connue à l'exécution (y compris 0).
- `new int`, `new float` et `new Node *` allouent un mot et `delete` le libère.
- **`new` ne peut pas échouer bruyamment** : le `malloc` du SDK renvoie `NULL` (-1) quand le tas est plein et v32cxx ne le vérifie pas ; avec `--alloc=arena` ou `gc`, l'épuisement affiche
  `OUT OF MEMORY` à l'écran et arrête la console. Dans les deux cas, une réserve évite la question.
- Une classe dotée d'un constructeur est initialisée par celui-ci ; les formes à initialisation par valeur `new T()`, `new T[n]()` et `new T[n]{}` mettent à zéro ce qu'elles créent.

### Tableaux d'objets

`Thing global_array[4];` en portée fichier, `Thing local[4];` sur la pile et `new Thing[4]` sur le tas appellent tous le constructeur par défaut de chaque élément, dans l'ordre
(et les destructeurs dans l'ordre inverse). Une classe **sans constructeur par défaut** ne peut pas figurer dans un tableau sans initialiseur : écrivez les éléments explicitement
(`Ball balls[3] = { Ball(...), Ball(...), Ball(...) }`, comme le fait `vec2_demo.cpp`) ou donnez-lui en un. Un **membre** tableau fixe d'une classe est construit en même temps que la classe,
ce qui permet à une réserve d'être un seul objet (voir plus bas).

## Mesurer le tas

Le tas du SDK est une liste doublement chaînée de blocs, chacun doté d'un en-tête de **quatre mots** (précédent, suivant, taille, drapeau libre) devant ses données, et `malloc_first_block` pointe vers le premier. Comme
`misc.h` est un simple en-tête, un programme peut parcourir la liste et indiquer combien est utilisé. C'est [`heap.hpp`](examples/ch08-memory/heap.hpp) :

```cpp
int heap_used() {
    int total = 0;
    malloc_block *b = malloc_first_block;
    while (b != NULL) {
        if (!b->free) total += b->size + 4;
        b = b->next;
    }
    return total;
}
```

(`heap_free()` et `heap_blocks()` sont la même boucle, qui additionne les blocs libres et qui compte.) D'après `where.cpp` :

- trois allocations (`new Thing` : 2 mots, `new int[100]` : 100, `new Thing[4]` : 8) ont donné **4 blocs** et **122 mots** utilisés : 2 + 100 + 8 plus 3 x 4 mots d'en-têtes.
  Le quatrième bloc est l'espace libre restant.
- après les trois suppressions : **1 bloc**, 0 utilisé, 2 097 152 libres : la libération a fusionné chaque voisin en un seul bloc libre.

Deux coûts s'y cachent : un **en-tête de 4 mots par allocation** (un `Thing` de deux mots en prend en réalité 6), et un malloc qui doit **parcourir** la liste (`new + delete` d'un petit objet coûte
215 cycles, voir plus bas). Un jeu qui alloue des milliers de minuscules objets paie les deux.

## Allocateurs

Par défaut, `new`, `new[]` et les tampons des vecteurs appellent le `malloc` et le `free` du SDK, ce que mesurent les chiffres ci-dessus. v32cxx peut à la place générer **son propre
allocateur** derrière `new`, choisi au moment de la transpilation : `--alloc=malloc` (par défaut), `--alloc=arena` ou `--alloc=gc`, avec `--heap-words=N` (262 144 mots par défaut) qui dimensionne
l'arène ou le tas du ramasse-miettes. Les trois conviennent à trois sortes de programmes. Les programmes ci-dessous montrent chacun d'eux ; `bench8.cpp` les chronomètre.

### Par défaut : malloc

Un allocateur généraliste : n'importe quelle taille, n'importe quel ordre de libération, premier bloc adéquat (*first fit*), fusion des voisins. Ses faiblesses sont celles de tout `malloc` : une recherche à chaque appel, 4 mots d'en-tête, et la **fragmentation** (l'espace libre
découpé en morceaux trop petits pour servir) si vous allouez et libérez dans un ordre changeant pendant longtemps. `frame_alloc.cpp` exécute trois schémas de 100 balles chacun et affiche l'état du tas (les nombres valent `blocs x 10000 + mots utilisés`) :

```cpp
int main() {
    show::add("(blocks * 10000 + words in use)");
    report("start");

    // 1. une fuite : un Bullet par trame, jamais supprimé
    for (int f = 0; f < Frames; f++) {
        Bullet *b = new Bullet();
        b->x = f;
    }
    report("1. leaked 100 Bullets");

    // 2. renouvellement : allouer et libérer dans un ordre différent à chaque trame
    Bullet *live[4];
    for (int i = 0; i < 4; i++) live[i] = 0;
    for (int f = 0; f < Frames; f++) {
        int slot = (f * 3) % 4;
        if (live[slot]) delete live[slot];
        live[slot] = new Bullet();
    }
    report("2. churn: 100 new, 96 delete");
    for (int i = 0; i < 4; i++) if (live[i]) delete live[i];
    report("   after deleting the last 4");

    // 3. la réserve : le même trafic, sans aucun tas
    for (int f = 0; f < Frames; f++) {
        Bullet *b = pool.spawn();
        if (b) { b->x = f; pool.release(b); }
    }
    report("3. pool: 100 spawn + release");
    show::forever();
    return 0;
}
```

La sortie ci-dessous est celle de l'ensemble de [`bench8.cpp`](examples/ch08-memory/bench8.cpp), reproduit ici en entier pour que rien n'en reste caché :

<details>
<summary>Le programme entier : <code>bench8.cpp</code></summary>

```cpp
// bench8.cpp : ce que coûte l'allocation d'un Bullet : tas, arène, ramasse-miettes, réserve, pile
// à compiler trois fois : v32c++ bench8.cpp, v32c++ --alloc=arena bench8.cpp, v32c++ --alloc=gc bench8.cpp
#title "bench8"
#include "../ch05-language/show.hpp"
#include "../ch06-classes/cycles.hpp"

enum Count { N = 100, PoolSize = 8 };

int base_cycles;

class Bullet {
public:
    float x, y, dx, dy;
    int active;
    Bullet() : x(0.0f), y(0.0f), dx(0.0f), dy(0.0f), active(0) { }
};

class BulletPool {
public:
    Bullet *spawn() {
        for (int i = 0; i < PoolSize; i++)
            if (!items[i].active) { items[i].active = 1; return &items[i]; }
        return 0;
    }
    void release(Bullet *b) { b->active = 0; }
private:
    Bullet items[PoolSize];
};

BulletPool pool;
Bullet *sink;

#define BENCH(label, work)                                          \
    {                                                               \
        int used;                                                   \
        end_frame();                                                \
        {                                                           \
            CycleMeter meter(used);                                 \
            for (int i = 0; i < N; i++) { work; }                   \
        }                                                           \
        int per = used / N - base_cycles;                           \
        show::add(label, per);                                      \
    }

int main() {
#ifdef __V32_ARENA__
    show::add("built with --alloc=arena");
#else
#ifdef __V32_GC__
    show::add("built with --alloc=gc");
#else
    show::add("built with the SDK malloc (the default)");
#endif
#endif
    int used;
    end_frame();
    {
        CycleMeter meter(used);
        for (int i = 0; i < N; i++) { }
    }
    base_cycles = used / N;

    BENCH("new Bullet + delete:        ", { Bullet *b = new Bullet(); delete b; })
    BENCH("new Bullet (kept):          ", { sink = new Bullet(); })
    BENCH("pool.spawn() + release():   ", { Bullet *b = pool.spawn(); pool.release(b); })
    BENCH("Bullet b;  (on the stack):  ", { Bullet b; sink = 0; b.x = 1.0f; })
    show::forever();
    return 0;
}
```

</details>

```text
(blocks * 10000 + words in use)
start
   blocks / words in use: 0
1. leaked 100 Bullets
   blocks / words in use: 1010900
2. churn: 100 new, 96 delete
   blocks / words in use: 1060936
   after deleting the last 4
   blocks / words in use: 1010900
3. pool: 100 spawn + release
   blocks / words in use: 1010900
```

- la **fuite** : un `new Bullet` par trame jamais supprimé a laissé 101 blocs (les 100 balles et le reste libre) et 900 mots utilisés (9 par balle : 5 + 4 d'en-tête), et rien ne les libérera jamais. Une balle perdue par trame, c'est
  **540 mots par seconde, 32 400 par minute** : environ 1,5 % du tas par minute, et le tas est épuisé en à peine plus d'une heure ;
- le **renouvellement** (une balle différente remplacée à chaque trame) s'est terminé avec 106 blocs : les 100 perdues, les 4 vivantes et 2 trous libres entre elles (936 mots utilisés, les 36 de plus étant les 4 balles vivantes) ; après la suppression des
  quatre dernières, le tas est revenu aux 101 blocs et 900 mots de la fuite, fusionnés ;
- la **réserve** a laissé le tas exactement comme il était : 0 mot alloué.

### `--alloc=arena` : allocation par incrément et libération en bloc

```sh
$ v32c++ --alloc=arena arena.cpp
```

L'arène prend un bloc de `--heap-words` mots au `malloc` du SDK au début de `main` et sert chaque `new` en déplaçant un pointeur. **Rien n'est libéré un
par un** ; `delete` exécute le destructeur et garde l'espace, et vous rendez la mémoire en bloc avec `<v32/memory.hpp>` :

```cpp
// arena.cpp : mémoire de travail par trame avec --alloc=arena (compilation : v32c++ --alloc=arena arena.cpp)
#title "arena"
#include "../ch05-language/show.hpp"
#include <v32/memory.hpp>

int destroyed = 0;

class Particle {
public:
    int x, y;
    Particle(int px, int py) : x(px), y(py) { }
    ~Particle() { destroyed++; }
};

int main() {
    show::add("arena words free at start: ", v32::arena_free());

    int level = v32::arena_mark();                  // le début d'« un niveau »
    Particle *boss = new Particle(1, 2);
    show::add("after one level object, used: ", v32::arena_used());

    for (int frame = 0; frame < 3; frame++) {
        int mark = v32::arena_mark();               // le début d'une trame
        for (int i = 0; i < 10; i++) {
            Particle *p = new Particle(i, frame);   // objets de travail : jamais supprimés
            p->x++;
        }
        show::add("  frame: used inside = ", v32::arena_used());
        v32::arena_release(mark);                   // tout ce qui suit `mark` disparaît
        show::add("  frame: used after release = ", v32::arena_used());
    }
    show::add("destructors run so far: ", destroyed);

    v32::arena_release(level);                      // le niveau est fini : boss part aussi
    show::add("after the level: used = ", v32::arena_used());
    show::add("destructors run: ", destroyed);
    boss = 0;
    show::forever();
    return 0;
}
```

```text
arena words free at start: 262144
after one level object, used: 6
  frame: used inside = 66
  frame: used after release = 6
  frame: used inside = 66
  frame: used after release = 6
  frame: used inside = 66
  frame: used after release = 6
destructors run so far: 30
after the level: used = 0
destructors run: 31
```

`arena_mark()` renvoie un marqueur, `arena_release(mark)` libère tout ce qui a été alloué depuis **et exécute les destructeurs des objets qui y sont encore vivants, du plus récent au plus ancien**
(30 particules de travail puis le boss : 31 destructeurs ; un objet que vous avez déjà supprimé avec `delete` n'est pas détruit deux fois). La structure d'un jeu en découle : **une marque au début d'un
niveau et une au début d'une trame**. Tout ce qu'une trame alloue (une liste temporaire, un `std::vector` qui grandit, un objet de travail) disparaît en un appel ; tout ce qu'un
niveau alloue disparaît quand le niveau se termine. Le surcoût est visible dans les chiffres : chaque `Particle` de 2 mots en a pris 6, les 4 de plus étant l'enregistrement de comptabilité de l'arène, et **un `std::vector` qui grandit réalloue et
recopie, l'ancien tampon ne revenant qu'à la libération**. Autres appels : `arena_reset()`, `arena_used()`, `arena_free()` (en mots).

Utilisez-la quand la mémoire a une portée naturelle : par trame, par niveau, par scène.

### `--alloc=gc` : un ramasse-miettes

```sh
$ v32c++ --alloc=gc gc.cpp
```

Le même point d'accroche (*hook*), mais adossé à un **ramasse-miettes conservatif de type marquage-balayage** (*mark-and-sweep*) : rien n'a besoin d'être supprimé avec `delete` (`delete` fonctionne toujours et libère immédiatement). Les racines du ramasse-miettes sont les
pointeurs, objets et tableaux de portée fichier qui peuvent en contenir un, ainsi que la pile de la machine et les registres ; tout mot qui pointe dans un bloc maintient ce bloc en vie.

```cpp
// gc.cpp : un tas géré par ramasse-miettes avec --alloc=gc (compilation : v32c++ --alloc=gc gc.cpp)
#title "gc"
#include "../ch05-language/show.hpp"
#include <v32/memory.hpp>

class Node {
public:
    int value;
    Node *next;
    Node(int v, Node *n) : value(v), next(n) { }
};

Node *keep = 0;                          // une racine : les pointeurs de portée fichier sont examinés

int main() {
    show::add("gc words in use at start: ", v32::gc_used());

    keep = new Node(1, nullptr);               // atteignable : survit à chaque collecte
    for (int i = 0; i < 1000; i++) {
        Node *garbage = new Node(i, keep);   // abandonné au tour suivant : inatteignable
        garbage->value++;
    }
    show::add("after 1000 allocations: ", v32::gc_used());
    show::add("  collections so far: ", v32::gc_collections());

    v32::gc_collect();                   // une fois par trame, à un moment calme
    show::add("after gc_collect(): ", v32::gc_used());
    show::add("  collections so far: ", v32::gc_collections());
    show::add("the kept node is intact, value = ", keep->value);
    show::forever();
    return 0;
}
```

```text
gc words in use at start: 0
after 1000 allocations: 6006
  collections so far: 0
after gc_collect(): 12
  collections so far: 1
the kept node is intact, value = 1
```

Mille allocations ont utilisé 6 006 mots sans qu'aucune collecte n'ait encore eu lieu (le seuil est un quart du tas) ; `gc_collect()` a ensuite libéré tout ce qui était inatteignable et gardé le
nœud tenu par la globale `keep` : il reste 12 mots (ce nœud et tout ce que l'examen conservatif trouve encore référencé). Une collecte a aussi lieu quand une allocation ne trouve pas de place, et après `--gc-threshold=N` mots.

Les limites autour desquelles concevoir : **une collecte est une pause** (appelez `gc_collect()` vous-même à un moment calme, une fois par trame, ou acceptez qu'elle se produise à n'importe quelle allocation) ; **un
objet collecté n'a pas droit à son destructeur** (donc pas de RAII pour les choses que libère le ramasse-miettes) ; un entier qui ressemble à une adresse du tas maintient en vie un bloc mort ; `gc_used()`, `gc_free()` et `gc_collections()` indiquent l'état.

### Ce qu'ils coûtent

`bench8.cpp` chronomètre quatre opérations, compilé une fois par allocateur (cycles par opération) :

```text
built with the SDK malloc (the default)
new Bullet + delete:        215
new Bullet (kept):          146
pool.spawn() + release():   56
Bullet b;  (on the stack):  31
```

```text
built with --alloc=arena
new Bullet + delete:        90
new Bullet (kept):          81
pool.spawn() + release():   56
Bullet b;  (on the stack):  31
```

```text
built with --alloc=gc
new Bullet + delete:        350
new Bullet (kept):          201
pool.spawn() + release():   56
Bullet b;  (on the stack):  31
```

| par opération (cycles) | malloc | arena | gc |
|---|---|---|---|
| `new Bullet` puis `delete` | 215 | 90 | 350 |
| `new Bullet`, conservé | 146 | 81 | 201 |
| `spawn()` + `release()` de la réserve | 56 | 56 | 56 |
| `Bullet b;` sur la pile | 31 | 31 | 31 |

La réserve et la pile ne dépendent pas de l'allocateur. Le `new` de l'arène est l'allocation sur le tas la moins chère (un incrément de pointeur plus la comptabilité de la liste des destructeurs), le `malloc`
du SDK est au milieu et celui du ramasse-miettes est le plus coûteux (et son `delete` libère toujours immédiatement) ; **acquérir un élément d'une réserve est deux à quatre fois moins cher que n'importe lequel d'entre eux**, et un objet
sur la pile l'est encore moins. Choisissez l'allocateur selon la forme du programme, et gardez quand même le trafic par trame hors du tas.

| Allocateur | Choisissez-le quand | Méfiez-vous de |
|---|---|---|
| `malloc` (par défaut) | allocations peu nombreuses et durables ; vous voulez le comportement du SDK | la fragmentation, les en-têtes de 4 mots, le temps de recherche |
| `arena` | la mémoire a une portée (trame, niveau, scène) | pas de libération individuelle ; la taille de l'arène est fixe |
| `gc` | prototypage ; graphes d'objets à la propriété floue | les pauses ; pas de destructeurs pour les objets collectés ; tas fixe |

> [!NOTE]
> `--alloc=arena` et `--alloc=gc` ne redirigent que ce que génère v32cxx (`new`, `new[]`, les tampons de `std::vector`). Vos propres appels à `malloc` et `v32::HeapBlock`
> utilisent toujours le tas du SDK, et inclure `<v32/memory.hpp>` sans l'une de ces options est une erreur de compilation. Passez l'option à `v32c++` ; le `Make.sh` généré
> s'en souvient.

## Réserves d'objets

La stratégie à laquelle aboutissent la plupart des jeux est de ne pas allouer du tout pendant la partie. Une **réserve** possède un tableau fixe d'objets, construit une fois ; en « créer » un signifie trouver un emplacement inutilisé et le marquer
actif, le « détruire » signifie le marquer libre. Pas de `malloc`, pas de fragmentation, pas de mauvaise surprise `OUT OF MEMORY`, une limite stricte que vous avez choisie, et (comme l'a montré le tableau) l'opération la moins chère de toutes.

[`pool.cpp`](examples/ch08-memory/pool.cpp) tire un flot de balles depuis le milieu de l'écran. La classe, c'est toute la technique :

```cpp
class Bullet {
public:
    float x, y, dx, dy;
    int active;

    Bullet() : x(0.0f), y(0.0f), dx(0.0f), dy(0.0f), active(0) { }

    void update() {
        x += dx;
        y += dy;
        if (x < 0.0f || x > screen_width || y < 0.0f || y > screen_height) active = 0;
    }

    void draw() const { fill_rect((int)x, (int)y, 6, 6, color_yellow); }
};

class BulletPool {
public:
    BulletPool() : live(0) { }

    // renvoie une balle à remplir, ou 0 quand toutes sont utilisées
    Bullet *spawn(float x, float y, float dx, float dy) {
        for (int i = 0; i < PoolSize; i++) {
            if (!items[i].active) {
                Bullet *b = &items[i];
                b->x = x; b->y = y; b->dx = dx; b->dy = dy;
                b->active = 1;
                return b;
            }
        }
        return 0;
    }

    void update() {
        live = 0;
        for (int i = 0; i < PoolSize; i++) {
            if (items[i].active) { items[i].update(); live++; }
        }
    }

    void draw() const {
        for (int i = 0; i < PoolSize; i++) if (items[i].active) items[i].draw();
    }

    int count() const { return live; }

private:
    Bullet items[PoolSize];
    int live;
};

BulletPool bullets;
```

ainsi que la boucle principale du programme et sa capture d'écran :

```cpp
int main() {
    int frame = 0;
    float angle = 0.0f;
    int heap_at_start = heap_used();
    while (true) {
        angle += 0.11f;
        if (frame % 4 == 0)
            bullets.spawn(320.0f, 180.0f, 3.0f * cos(angle), 3.0f * sin(angle));
        bullets.update();

        clear_screen(make_color_rgb(20, 24, 40));
        bullets.draw();
        fill_rect(314, 174, 12, 12, color_white);

        char text[48], number[16];
        strcpy(text, "active: ");
        itoa(bullets.count(), number, 10);
        strcat(text, number);
        strcat(text, "   heap words in use: ");
        itoa(heap_used() - heap_at_start, number, 10);
        strcat(text, number);
        print_at(16, 12, text);
        frame++;
        end_frame();
    }
    return 0;
}
```

![pool.cpp : 22 balles en vol, et 0 mot de tas utilisé](images/ch08-pool.png)

Le compteur dans le coin est `heap_used()` mesuré par rapport à la valeur de départ : il reste à **0** quelle que soit la durée d'exécution du programme, tandis que `active` monte et descend à mesure que
les balles quittent l'écran et que leurs emplacements sont recyclés.

Points de conception :

- Le tableau est un **membre** de la réserve, il est donc construit (chaque constructeur `Bullet()` s'exécute) en même temps que la réserve, en portée fichier, au début de `main`. Le stockage fait partie des données globales : aucune allocation.
- `spawn()` renvoie un pointeur vers un emplacement, ou `0` quand la réserve est pleine : **décidez de ce que signifie une réserve pleine** (abandonner le tir, remplacer le plus ancien, augmenter la limite) plutôt que d'en faire
  un accident. Un emplacement trouvé est ensuite initialisé par affectation : comme le constructeur ne s'est exécuté qu'une fois au départ, `spawn()` doit fixer **chaque** champ dont une balle neuve a besoin.
- La recherche d'un emplacement libre est un parcours linéaire : avec 32 emplacements, c'est bon marché (le `spawn() + release()` du banc d'essai coûte 56 cycles avec 8). Pour des centaines d'emplacements, tenez une **liste libre** (un tableau d'indices libres, ou un champ `next_free` dans chaque emplacement) pour que `spawn()` soit en temps constant.
- **Réserves polymorphes** : une réserve d'une classe de base ne peut pas contenir d'objets dérivés par valeur (ils seraient découpés). Faites soit une réserve par sorte concrète (`BulletPool`, `EnemyPool`), soit
  des emplacements `Entity *` qui pointent dans des tableaux propres à chaque sorte.
- Les réserves éliminent aussi la question du destructeur : un objet jamais détruit n'a pas besoin de destructeur, et une méthode de réinitialisation remplace à la fois le constructeur et le destructeur pour la réutilisation.

## Les règles pour un jeu

1. **Préférez la portée fichier.** Allouez le monde, les réserves et les scènes de façon statique. C'est la solution la plus rapide, la plus simple et la seule qui ne peut pas s'épuiser.
2. **Pas de `new` dans la boucle de trame.** Allouez au démarrage ou quand une scène est créée ; utilisez des réserves pour les choses qui apparaissent et disparaissent pendant la partie. Un `new` dans `update()` est la première chose à retirer quand un jeu ralentit
   ou manque de mémoire.
3. **Si vous devez allouer à chaque trame, utilisez une arène** et libérez avec la marque de la trame ; ou construisez le tampon une fois et réutilisez-le.
4. **Libérez ce que vous allouez, dans la couche même qui l'a alloué** : celui qui appelle `new` écrit le `delete` correspondant, ou possède la marque de l'arène.
5. **Ne copiez pas les propriétaires** ([chapitre 6](06-classes-and-objects.fr.md#copie)) ; passez des pointeurs et des références.
6. **Connaissez vos chiffres** : 2M mots de tas, 4 mots par en-tête de bloc, environ 150 à 215 cycles pour un `new`, 56 pour un emplacement de réserve. Mesurez avec `heap_used()` (ou le
   `arena_used()`/`gc_used()` propre à l'allocateur) au même point de la boucle de jeu : la valeur ne doit pas croître d'une minute à l'autre. Tracez-la, ou affichez-la dans un coin comme le fait `pool.cpp`.
7. **Gardez les chaînes et les vecteurs hors de la boucle.** Un `std::string`, ce sont 65 mots copiés en entier ; un `std::vector` qui grandit alloue ([chapitre 16](16-containers-strings-and-generics.fr.md)).

## Résumé

- Trois domiciles : la portée fichier (la meilleure), la pile (à portée limitée, petite), le tas (`new`, `malloc`, vecteurs ; 2M mots, 4 mots d'en-tête par bloc).
- `new`/`delete` sont des fonctions générées autour de `malloc`/`free` et du constructeur/destructeur ; `new[]` d'une classe dotée d'un destructeur garde un mot de compte.
- `--alloc=arena` (allocation par incrément, libération en bloc avec `arena_mark`/`arena_release`, destructeurs exécutés) et `--alloc=gc` (un ramasse-miettes par marquage-balayage, `gc_collect()` une fois par trame) remplacent l'allocateur
  du SDK derrière `new`.
- Mesuré : `new` + `delete` 215 cycles (malloc), 90 (arena), 350 (gc) ; un emplacement de réserve 56 ; un objet sur la pile 31.
- Le tas peut être mesuré en parcourant `malloc_first_block` : faites-le, et vérifiez que le chiffre reste plat.
- Les réserves : des tableaux fixes d'objets réutilisables ; aucune allocation pendant la partie.

Suite : les chapitres de la boîte à outils s'appuient sur ces pièces, en commençant par la [boucle de jeu et les scènes](09-game-loop-and-scenes.fr.md).

---

← [7. Héritage et fonctions virtuelles](07-inheritance-and-virtual.fr.md) · [Index](README.fr.md) · [9. Boucle de jeu et scènes](09-game-loop-and-scenes.fr.md) →
