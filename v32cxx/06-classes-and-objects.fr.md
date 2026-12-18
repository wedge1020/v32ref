[English](06-classes-and-objects.md) | [Español](06-classes-and-objects.es.md) | **Français**

# 6. Classes et objets

La classe est l'unité de conception d'un jeu v32cxx : un `Vec2` qui s'additionne comme un nombre, un `Health` qui ne
peut pas devenir négatif, un `Tint` qui remet en place la couleur du GPU, une réserve de `Bullet`. Ce chapitre
construit ces pièces et montre ce que coûte chacune : l'**encapsulation**, les **constructeurs et destructeurs** (et
l'idiome qu'ils permettent, le RAII), les **types valeur avec surcharge d'opérateurs**, les **opérateurs de
conversion**, et ce qu'il faut écrire là où le C++ utiliserait des **membres `static`** (que v32cxx n'a pas). Chaque
affirmation sur le code généré est vérifiée avec `-vv`, et chaque coût est un nombre de cycles mesuré dans v32sim.

Il vous faut le [chapitre 5](05-cpp-on-vircon32.fr.md) (références, surcharge, coût d'un appel). Les programmes se
trouvent dans [`examples/ch06-classes/`](examples/ch06-classes/README.fr.md) ; compilez-les comme au chapitre 5, avec
`v32c++ -o obj/NAME.c NAME.cpp && ./Make.sh` (`copying.cpp` a des paramètres que rien ne lit : ajoutez-lui `--silence-unused-args`).

## Sommaire

- [Des classes pour les jeux](#des-classes-pour-les-jeux)
- [Constructeurs et destructeurs](#constructeurs-et-destructeurs)
- [RAII : des gardes pour l'état](#raii--des-gardes-pour-létat)
- [Copie](#copie)
- [Types valeur et opérateurs](#types-valeur-et-opérateurs)
- [Opérateurs de conversion](#opérateurs-de-conversion)
- [Le coût de this](#le-coût-de-this)
- [Membres statiques](#membres-statiques)
- [Résumé](#résumé)

## Des classes pour les jeux

`class` et `struct` sont la même chose avec un accès par défaut différent (`private` pour une classe, `public` pour
une structure). Le contrôle d'accès (`public`, `protected`, `private`) est **appliqué** par v32cxx, y compris à
travers l'héritage, et les fonctions et classes `friend` fonctionnent. La raison de l'utiliser est la raison
habituelle : une classe maintient un *invariant* vrai, quel que soit le comportement du reste du jeu.

```cpp
// encapsulation.cpp : données privées, invariant de classe, méthodes const, friend
#title "encapsulation"
#include "../ch05-language/show.hpp"

// Health garantit 0 <= current <= maximum, quoi que fassent les appelants
class Health {
public:
    Health(int max) : maximum(max), current(max) { }

    void damage(int amount) {
        current -= amount;
        if (current < 0) current = 0;
    }

    void heal(int amount) {
        current += amount;
        if (current > maximum) current = maximum;
    }

    int  value() const   { return current; }       // const : promet de ne pas modifier *this
    bool dead() const    { return current == 0; }
    int  percent() const { return current * 100 / maximum; }

private:
    int maximum;
    int current;

    friend void debug_set(Health &h, int value);   // une fonction amie peut toucher à la partie privée
};

void debug_set(Health &h, int value) {
    h.current = value;
}

int main() {
    Health hp(50);
    hp.damage(80);                       // ramené à 0
    show::add("after 80 damage: ", hp.value());
    int d = hp.dead();
    show::add("dead? ", d);
    hp.heal(20);
    show::add("after healing 20: ", hp.value());
    show::add("percent: ", hp.percent());
    debug_set(hp, 49);
    show::add("debug_set(hp, 49): ", hp.value());
    show::forever();
    return 0;
}
```

```text
after 80 damage: 0
dead? 1
after healing 20: 20
percent: 40
debug_set(hp, 49): 49
```

Si un autre code touche à la partie privée, le transpileur s'arrête (voici le vrai message pour
`hp.current = 999;`) :

```text
semantic error at priv.cpp:10: 'current' is a private member of class 'Health' and cannot be accessed here
```

Les méthodes marquées `const` (`value() const`) promettent de ne pas modifier l'objet ; v32cxx les accepte et les
émet mais ne fait pas respecter la promesse (chapitre 5). Les données et les méthodes définies dans le corps de la
classe sont écrites sur place dans le source et sont des fonctions ordinaires dans le C généré : **il n'y a pas
d'intégration en ligne**, donc un accesseur coûte un appel (voir [Le coût de this](#le-coût-de-this)). Pour une
boucle chaude, lisez directement le membre, rendez-le `public`, ou gardez le travail à l'intérieur de la classe.

En mémoire, un objet de classe n'est que ses membres, les uns à la suite des autres, un mot chacun (deux `int` font
deux mots), plus **un mot supplémentaire** au début si la classe a des fonctions virtuelles
([chapitre 7](07-inheritance-and-virtual.fr.md)). Il n'y a pas d'autre surcoût : `sizeof(Health)` vaut 2.

## Constructeurs et destructeurs

Un **constructeur** s'exécute quand un objet est construit et un **destructeur** quand il disparaît, et v32cxx
insère les deux appels pour vous, dans l'ordre du C++. Il prend en charge les constructeurs surchargés, les arguments
par défaut, les listes d'initialisation des membres (`: x(px), y(py)`, exécutées dans l'ordre de *déclaration*, comme
l'exige le C++), les valeurs par défaut des membres dans la classe (`int lives = 3;`), les initialiseurs de classe de
base (`: Base(args)`), et les destructeurs qui s'enchaînent vers les membres et les bases.

C'est l'endroit où le destructeur est appelé qui fait fonctionner l'idiome. Le programme `raii.cpp` journalise chaque
construction et chaque destruction :

```cpp
// raii.cpp : quand s'exécutent constructeurs et destructeurs : portées, boucles, retours anticipés, portée fichier
#title "raii"
#include "../ch05-language/show.hpp"

// journalise sa propre construction et sa propre destruction
class Tracer {
public:
    Tracer(const char *n) : name(n) {
        show::add("  ctor ", name);
    }

    ~Tracer() {
        show::add("  dtor ", name);
        if (name[0] == 'g') show::draw_once();      // le dernier objet : afficher les dernières lignes
    }

private:
    const char *name;
};

Tracer global("global");               // portée fichier : construit au début de main

// un retour anticipé exécute les destructeurs de tout ce qui a été déclaré jusque-là
int early(int x) {
    Tracer in_function("in_function");
    if (x > 0) {
        Tracer in_branch("in_branch");
        return x;                      // in_branch, puis in_function sont détruits ici
    }
    return 0;
}

int main() {
    show::add("main starts");
    Tracer outer("outer");
    {
        show::add("block opens");
        Tracer first("first");
        Tracer second("second");
        show::add("block closes");
    }
    for (int i = 0; i < 2; i++) {
        Tracer each("each");           // construit et détruit à chaque passage
    }
    early(1);
    show::add("main ends");
    show::frames(60);
    return 0;                          // outer, puis global, sont détruits après ceci
}
```

```text
  ctor global
main starts
  ctor outer
block opens
  ctor first
  ctor second
block closes
  dtor second
  dtor first
  ctor each
  dtor each
  ctor each
  dtor each
  ctor in_function
  ctor in_branch
  dtor in_branch
  dtor in_function
main ends
  dtor outer
  dtor global
```

Lisez le journal en regard du source :

- l'objet de **portée fichier** `global` est construit en premier, tout au début de `main`, avant la ligne « main starts » ;
- les objets d'un bloc sont détruits à l'accolade fermante, **du dernier construit au premier** (`second`, puis `first`) ;
- l'objet du corps d'une boucle est construit et détruit à chaque passage ;
- un `return` anticipé détruit tout ce qui a été construit jusque-là dans la fonction (`in_branch`, puis `in_function`) ;
- quand `main` se termine, ses variables locales disparaissent (`outer`), puis les objets de portée fichier (`global`), du dernier construit au premier.

La même chose dans le C généré. Voici `lowering.cpp`, une `Door` avec un constructeur et un destructeur, une porte
globale et une fonction avec deux retours :

```cpp
// lowering.cpp : une petite classe, pour lire ce que v32c++ en fait (v32c++ -vv)
#title "lowering"
#include "time.h"

int doors_open = 0;

class Door {
public:
    Door(int s) : state(s) {
        doors_open += s;
    }

    ~Door() {
        doors_open -= state;
    }

    int  is_open() const { return state; }
    void toggle()        { state = 1 - state; }

private:
    int state;
};

Door entrance(1);                       // portée fichier

int check(int x) {
    Door d(0);
    if (x > 0) return d.is_open();      // le destructeur s'exécute ici...
    d.toggle();
    return d.is_open();                 // ... et ici
}

int main() {
    Door *p = new Door(1);
    int r = check(3);
    delete p;
    while (true) end_frame();
    return r;
}
```

```sh
$ v32c++ -vv --no-build-scripts -x -o obj/lowering.c lowering.cpp
```

(Les commentaires de `-vv` sont omis ci-dessous.) Un constructeur et un destructeur sont de simples fonctions avec
`this` comme premier paramètre explicite, et il en va de même d'une méthode :

```c
void Door__Door__int(Door * this, int s)
{
    (this->state = s);
    (doors_open += s);
}

void Door__dtor__void(Door * this)
{
    (doors_open -= this->state);
}

int Door__is_open__void(const Door * this)
{
    {
        int __v32_ret_tmp0 = ((int)this->state);
        return __v32_ret_tmp0;
    }
}
```

`check()` montre où se trouvent les appels du destructeur : avant **chaque** `return`, la valeur renvoyée étant
calculée d'abord :

```c
int check__int(int x)
{
    Door d;
    Door__Door__int((&d), 0);
    if ((x > 0))
    {
        int __v32_ret_tmp0 = Door__is_open__void((&d));
        Door__dtor__void((&d));
        return __v32_ret_tmp0;
    }
    Door__toggle__void((&d));
    {
        int __v32_ret_tmp1 = Door__is_open__void((&d));
        Door__dtor__void((&d));
        return __v32_ret_tmp1;
    }
}
```

et `main` montre `new`, `delete` et l'objet de portée fichier :

```c
void main(void)
{
    Door__Door__int((&entrance), 1);
    (__v32_globals_live = 1);
    Door * p = v32_new_Door__Door__int(1);
    int r = check__int(3);
    v32_delete_Door(p);
    while (true)
    {
        end_frame();
    }
    {
        int __v32_ret_tmp0 = r;
        {
            __v32_destroy_globals();
            __v32_ret_tmp0;
            return;
        }
    }
}

void __v32_destroy_globals(void)
{
    if (__v32_globals_live)
    {
        (__v32_globals_live = 0);
        Door__dtor__void((&entrance));
    }
}
```

Trois conséquences dont tenir compte dans la conception :

1. **La destruction est déterministe et locale.** Il n'y a pas de ramasse-miettes (sauf si vous en demandez un,
   [chapitre 8](08-memory.fr.md#allocateurs)). Une ressource libérée dans un destructeur l'est sur chaque chemin de sortie de
   la portée, sans `goto cleanup`. `break`, `continue` et `goto` hors d'une portée détruisent aussi ses objets.
2. **Les objets de portée fichier sont construits quand `main` commence et détruits quand elle se termine.** Le `main`
   d'un jeu se termine normalement par `while (true)`, donc ces destructeurs **ne s'exécutent jamais** ; ils ne comptent
   que pour un programme qui revient de `main` (ou appelle `exit`). Ne mettez rien d'essentiel dans le destructeur d'un
   objet global. Les objets *à l'intérieur* d'un espace de noms sont construits et détruits de la même façon. Un
   programme sans `main` n'en construit aucun.
3. **L'ordre est celui des constructeurs, pas celui des définitions d'un fichier à l'autre** : au sein d'un fichier,
   c'est l'ordre du source ; vous ne pouvez pas compter sur le fait que le constructeur d'une variable globale ait été
   exécuté quand celui d'une autre l'est, gardez donc les constructeurs globaux simples (affecter des champs ; ne pas
   appeler d'autres variables globales).

## RAII : des gardes pour l'état

*Resource Acquisition Is Initialization* (l'acquisition d'une ressource est une initialisation) : liez « mettre
quelque chose en place » à un constructeur et « le défaire » au destructeur, et toute une catégorie de bogues (oublier
de défaire, sur l'un des nombreux chemins de sortie) disparaît. Vircon32 a deux sortes d'état qui s'y prêtent
parfaitement.

**L'état du GPU** est global : la couleur de multiplication, la texture sélectionnée, le mode de mélange. Un code qui le
modifie et oublie de le rétablir teinte tout ce qui est dessiné ensuite. `Tint`
([`draw.hpp`](examples/ch06-classes/draw.hpp)) est tout l'idiome en six lignes :

```cpp
// la couleur de multiplication du GPU est un état global : cette classe la définit et la rétablit toujours
class Tint {
public:
    Tint(int color) { set_multiply_color(color); }
    ~Tint()         { set_multiply_color(color_white); }
};
```

et son utilisation dans `vec2_demo.cpp` :

```cpp
            Tint tint(color_yellow);            // rétablie à l'accolade fermante
            print_at(16, 12, "Vec2 + operators: six balls, gravity 0.05");
        }
        print_at(16, 28, "this line is white again");
```

Le premier `print_at` est jaune ; le second, après l'accolade fermante, est de nouveau blanc (`vec2_demo.cpp` les
dessine en haut de l'image dans [la section suivante](#types-valeur-et-opérateurs)).

**La mesure** est l'autre. `CycleMeter` ([`cycles.hpp`](examples/ch06-classes/cycles.hpp)) lit le compteur de cycles de la
console quand il est construit et stocke la différence quand il est détruit ; chaque banc d'essai de ce tutoriel
l'utilise :

```cpp
class CycleMeter {
public:
    CycleMeter(int &result) : out(result), start(get_cycle_counter()) { }

    ~CycleMeter() {
        out = get_cycle_counter() - start;
    }

private:
    int &out;
    int start;
};
```

Remarquez le **membre référence** `int &out`, lié dans la liste d'initialisation : le destructeur écrit la réponse dans
la variable de l'appelant. Le même schéma convient à une sélection de texture, à une sélection de manette, à une
session ouverte sur la carte mémoire, à la réservation d'un canal : l'état en deux temps « sélectionner X, faire Y » du
SDK est exactement ce pour quoi le RAII a été conçu (les en-têtes d'enveloppes optionnels `<v32/...>` du projet v32cxx
fournissent `TextureScope`, `GamepadScope` et d'autres sur le même modèle).

## Copie

Un objet de classe est copié comme le C++ le copie **quand la classe déclare un constructeur de copie** : `T c = a;`, une classe passée **par valeur** et `return local;` l'appellent tous. Une classe qui n'en a pas est copiée comme de la mémoire brute (ses mots), ce qui est exactement ce qu'il faut pour un type valeur. Le programme `copying.cpp` compte quelles formes appellent quoi ; son `main` est :

```cpp
int main() {
    {
        Counted a(1);                       // ctor
        Counted b(a);                       // initialisation directe : le constructeur de copie s'exécute
        Counted c = a;                      // initialisation par copie : le constructeur de copie s'exécute
        c = a;                              // affectation : operator= s'exécute
        by_value(a);                        // l'argument est copié dans un temporaire : le constructeur de copie s'exécute
        by_reference(a);                    // rien n'est copié
        Counted d = make(5);                // make() copie sa variable locale dans le résultat ; d le récupère
        report("inside the block:");
    }
    report("after the block:");
    show::forever();
    return 0;
}
```

```text
inside the block:
   constructors:      2
   copy constructors: 4
   assignments:       1
   destructors:       1
after the block:
   constructors:      2
   copy constructors: 4
   assignments:       1
   destructors:       6
```

- `Counted b(a);` et `Counted c = a;` exécutent le constructeur de copie (compte 1 et 2) ;
- passer `a` par valeur l'exécute vers un temporaire (3), et `return t;` dans `make()` l'exécute vers la valeur renvoyée (4) ; `Counted d = make(5)` récupère ensuite simplement l'objet renvoyé ;
- `c = a;` exécute votre `operator=` ;
- chaque objet voit son destructeur exécuté quand il sort de portée, y compris le temporaire de l'appel par valeur : la variable locale `t` de `make` (1 à l'intérieur du bloc), puis `d`, le temporaire, `c`, `b` et `a` à la fin du bloc (6 en tout). Les constructeurs comptés sont les deux appels de `Counted(int)` (`a` et `t`).

(Dans la version 20261128, une copie qui n'était pas une initialisation directe copiait des mots bruts et n'exécutait jamais le constructeur de copie, ce qui laissait 5 destructeurs contre 1 constructeur de copie.) Avec un constructeur de copie qui fait ce qu'il faut (une copie profonde, un compteur de références), copier une classe qui possède quelque chose est sûr, et cela coûte ce à quoi vous vous attendez : un appel par copie, et un temporaire par argument passé par valeur. Sans lui, la règle demeure : **une classe dont le destructeur libère quelque chose ne doit pas être copiée par valeur.** Passez-la par référence ou par pointeur, gardez-la en un seul endroit, et donnez un nom à la « copie » quand vous en avez besoin (`clone()`). Les types valeur simples (`Vec2`, `Fixed`, une structure `Score`) n'ont rien à libérer, la copie brute est donc exactement ce qu'il leur faut, et c'est ce qui les rend bon marché à utiliser. C'est aussi pourquoi `std::string` garde ses caractères à l'intérieur de l'objet, et pourquoi `std::vector` refuse d'être copié : sinon, les deux partageraient un même tampon.

## Types valeur et opérateurs

Un **type valeur** est une petite classe que vous traitez comme un nombre : pas de tas, copiée librement, avec des
opérateurs pour les calculs. C'est la raison pour laquelle la surcharge d'opérateurs mérite sa place dans un jeu :
`pos += vel * dt` se lit comme de la physique. v32cxx prend en charge les opérateurs arithmétiques, de comparaison et
d'affectation composée, le `-` unaire, `!`, `~`, `[]`, `()`, `++`/`--` préfixes et suffixes, `=`, `<<`/`>>` et les
autres, en membres ou en fonctions libres, plus `&&`/`||`/`,` (sans court-circuit : les deux côtés sont évalués, comme
en C++ quand ils sont surchargés). Le `&` unaire ne peut pas être surchargé.

Un vecteur 2D :

```cpp
// vec2.hpp : un vecteur 2D comme type valeur : copié librement, pas de tas, des opérateurs pour les calculs
//
//   Vec2 a(1.0f, 2.0f);
//   Vec2 b = a + Vec2(3.0f, 4.0f) * 0.5f;
//   a += b;
//
// Coût : deux mots par objet. Un opérateur est un appel de fonction ordinaire (voir le chapitre 6),
// et celui qui renvoie un Vec2 le renvoie à travers un pointeur caché.
#pragma once

class Vec2 {
public:
    float x;
    float y;

    Vec2() : x(0.0f), y(0.0f) { }
    Vec2(float px, float py) : x(px), y(py) { }

    Vec2 operator+(const Vec2 &o) const { return Vec2(x + o.x, y + o.y); }
    Vec2 operator-(const Vec2 &o) const { return Vec2(x - o.x, y - o.y); }
    Vec2 operator*(float k) const       { return Vec2(x * k, y * k); }
    Vec2 operator-() const              { return Vec2(-x, -y); }

    Vec2 &operator+=(const Vec2 &o) {
        x += o.x;
        y += o.y;
        return *this;
    }

    Vec2 &operator*=(float k) {
        x *= k;
        y *= k;
        return *this;
    }

    bool operator==(const Vec2 &o) const { return x == o.x && y == o.y; }

    float dot(const Vec2 &o) const { return x * o.x + y * o.y; }
    float length_squared() const   { return x * x + y * y; }
};
```

et un programme qui l'utilise : six balles, chacune avec une position et une vitesse de type `Vec2`, déplacées avec
`+=` et dessinées sous forme de rectangles :

```cpp
// vec2_demo.cpp : des balles qui rebondissent, déplacées avec les opérateurs de Vec2
#title "vec2_demo"
#include "time.h"
#include "video.h"
#include "draw.hpp"
#include "vec2.hpp"

enum Sizes { BallCount = 6, BallSize = 16 };

// une balle : une position et une vitesse (types valeur) plus une couleur
class Ball {
public:
    Vec2 pos;
    Vec2 vel;
    int color;

    Ball() : color(color_white) { }

    Ball(float x, float y, float vx, float vy, int c) : pos(x, y), vel(vx, vy), color(c) { }

    void step() {
        pos += vel;
        if (pos.x < 0.0f)                         { pos.x = 0.0f;                         vel.x = -vel.x; }
        if (pos.x > screen_width - BallSize)      { pos.x = screen_width - BallSize;      vel.x = -vel.x; }
        if (pos.y < 0.0f)                         { pos.y = 0.0f;                         vel.y = -vel.y; }
        if (pos.y > screen_height - BallSize)     { pos.y = screen_height - BallSize;     vel.y = -vel.y; }
    }

    void draw() const {
        fill_rect((int)pos.x, (int)pos.y, BallSize, BallSize, color);
    }
};

Ball balls[BallCount] = {
    Ball(40.0f, 30.0f, 2.0f, 1.5f, color_red),
    Ball(120.0f, 200.0f, -1.5f, 2.5f, color_green),
    Ball(300.0f, 100.0f, 3.0f, -2.0f, color_cyan),
    Ball(500.0f, 250.0f, -2.5f, -1.0f, color_yellow),
    Ball(250.0f, 300.0f, 1.0f, -3.0f, color_orange),
    Ball(580.0f, 60.0f, -3.0f, 2.0f, color_magenta)
};

int main() {
    Vec2 gravity(0.0f, 0.05f);
    while (true) {
        clear_screen(make_color_rgb(20, 24, 40));
        for (int i = 0; i < BallCount; i++) {
            balls[i].vel += gravity;            // Vec2 += Vec2
            balls[i].step();
            balls[i].draw();
        }
        {
            Tint tint(color_yellow);            // rétablie à l'accolade fermante
            print_at(16, 12, "Vec2 + operators: six balls, gravity 0.05");
        }
        print_at(16, 28, "this line is white again");
        end_frame();
    }
    return 0;
}
```

![vec2_demo.cpp : six balles et une légende jaune](images/ch06-vec2.png)

Ce qu'il faut y voir : un **tableau d'objets de portée fichier** avec des arguments de constructeur
(`Ball balls[BallCount] = { Ball(...), ... }`, chaque élément étant construit sur place au début de `main`) ;
`balls[i].vel += gravity` est `Vec2 += Vec2` ; une classe contenant deux membres `Vec2` les construit dans sa liste
d'initialisation (`pos(x, y), vel(vx, vy)`).

Un opérateur est une fonction ordinaire, et **celui qui renvoie un objet le renvoie à travers un pointeur caché**, parce
que le C de Vircon32 ne peut pas renvoyer plus d'un mot. Voici ce que devient `c = a + b` (tiré de `bench6.cpp`) :

```c
void Vec2__op_add__Vec2_ref(const Vec2 * this, Vec2 * __v32_ret, const Vec2 * o)
{
    {
        Vec2 __v32_obj0;
        Vec2__Vec2__float_float((&__v32_obj0), (this->x + o->x), (this->y + o->y));
        {
            {
                ((*__v32_ret) = __v32_obj0);
                return;
            }
        }
    }
}

Vec2 * Vec2__op_addeq__Vec2_ref(Vec2 * this, const Vec2 * o)
{
    (this->x += ((float)o->x));
    (this->y += ((float)o->y));
    {
        Vec2 * __v32_ret_tmp0 = this;
        return __v32_ret_tmp0;
    }
}
```

et au point d'appel :

```c
    Vec2__op_add__Vec2_ref((&a), (&c), (&b));       // c = a + b : le résultat va directement dans c
```

`operator+` construit un `Vec2` local avec le constructeur (un appel), le copie dans le résultat (une copie mot à mot),
et revient. Donc `a + b` coûte un appel à l'opérateur, un appel au constructeur et deux copies de mots. `bench6.cpp` le
mesure :

La sortie ci-dessous est celle de l'intégralité de [`bench6.cpp`](examples/ch06-classes/bench6.cpp), listé ici en entier pour que rien n'y reste caché :

<details>
<summary>Le programme entier : <code>bench6.cpp</code></summary>

```cpp
// bench6.cpp : ce que coûtent Vec2 et ses opérateurs en cycles CPU, comparés aux mêmes calculs faits à la main
#title "bench6"
#include "../ch05-language/show.hpp"
#include "cycles.hpp"
#include "vec2.hpp"
#include "fixed.hpp"

enum Count { N = 100 };

int sink;
float fsink;
int base_cycles;
Vec2 gv;

// la même arithmétique sous forme de fonctions libres sur de simples flottants
float add_x(float ax, float bx)          { return ax + bx; }
void  add_into(float &ax, float &ay, float bx, float by) { ax += bx; ay += by; }

// une méthode qui ne touche à aucun membre, et une qui en touche deux
class Probe {
public:
    int a;
    int b;
    int nothing() { return 7; }
    int sum() { return a + b; }
};

int plain_sum(Probe *p) { return p->a + p->b; }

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
    Vec2 a(1.0f, 2.0f);
    Vec2 b(0.5f, 0.25f);
    Vec2 c;
    float ax = 1.0f, ay = 2.0f, bx = 0.5f, by = 0.25f;
    Fixed fa(3), fb(2), fc;
    float xa = 3.0f, xb = 2.0f, xc = 0.0f;
    Probe probe;
    probe.a = 3;
    probe.b = 4;

    int used;
    end_frame();
    {
        CycleMeter meter(used);
        for (int i = 0; i < N; i++) { }
    }
    base_cycles = used / N;
    show::add("empty loop iteration (subtracted): ", base_cycles);

    BENCH("by hand: cx = ax + bx; cy = ay + by:  ", { fsink = ax + bx; fsink = ay + by; })
    BENCH("add_into(ax, ay, bx, by):             ", add_into(ax, ay, bx, by))
    BENCH("c = a + b           (operator+):      ", c = a + b)
    BENCH("a += b              (operator+=):     ", a += b)
    BENCH("c = a * 2.0f        (operator*):      ", c = a * 2.0f)
        BENCH("Vec2 v(1, 2)        (constructor):    ", { Vec2 v(1.0f, 2.0f); gv = v; })
    BENCH("Vec2 v;             (default ctor):   ", { Vec2 v; gv = v; })
    BENCH("fsink = a.dot(b):                     ", fsink = a.dot(b))
    BENCH("probe.nothing()     (no member):      ", sink = probe.nothing())
    BENCH("probe.sum()         (two members):    ", sink = probe.sum())
    BENCH("plain_sum(&probe)   (free function):  ", sink = plain_sum(&probe))
    BENCH("float:  xc = xa * xb:                 ", xc = xa * xb)
    BENCH("Fixed:  fc = fa * fb:                 ", fc = fa * fb)
    BENCH("float:  xc = xa + xb:                 ", xc = xa + xb)
    BENCH("Fixed:  fc = fa + fb:                 ", fc = fa + fb)
    BENCH("Fixed:  fc += fa:                     ", fc += fa)
    show::forever();
    return 0;
}
```

</details>

```text
empty loop iteration (subtracted): 8
by hand: cx = ax + bx; cy = ay + by:  8
add_into(ax, ay, bx, by):             26
c = a + b           (operator+):      48
a += b              (operator+=):     34
c = a * 2.0f        (operator*):      45
Vec2 v(1, 2)        (constructor):    24
Vec2 v;             (default ctor):   20
fsink = a.dot(b):                     35
probe.nothing()     (no member):      16
probe.sum()         (two members):    24
plain_sum(&probe)   (free function):  24
float:  xc = xa * xb:                 4
Fixed:  fc = fa * fb:                 41
float:  xc = xa + xb:                 4
Fixed:  fc = fa + fb:                 40
Fixed:  fc += fa:                     26
```

Lecture du tableau (cycles par opération, boucle vide soustraite) :

| | cycles |
|---|---|
| les calculs à la main, deux additions flottantes | 8 |
| `c = a + b` (`Vec2::operator+`) | 48 |
| `a += b` (`operator+=`, sans temporaire) | 34 |
| `a.dot(b)` | 35 |
| construire un `Vec2` avec `Vec2 v(1, 2)` / `Vec2 v;` et le stocker dans une variable globale | 24 / 20 |

Une expression chargée d'opérateurs coûte donc **cinq ou six fois** plus que la même arithmétique sur de simples
flottants, et un enchaînement `a + b * 0.5f - a` fait trois appels et trois temporaires. À 250 000 cycles par trame,
c'est bon marché quand cela s'exécute quelques centaines de fois (200 entités x 150 cycles = 30 000, 12 % d'une trame)
et ruineux par tuile ou par pixel. Les règles pratiques :

- Utilisez les types valeur et les opérateurs pour la logique **par entité** et par trame, là où ils rendent le code
  court et manifestement correct.
- Préférez les formes composées (`+=`, `*=`) : elles mettent à jour sur place, sans temporaire.
- Dans une boucle interne qui s'exécute des milliers de fois, repassez à des flottants dans des variables locales, ou
  ajoutez une fonction membre qui fait tout le travail (`void Vec2::add_scaled(const Vec2 &o, float k)`) en un seul appel.
- Passez les types valeur par `const &` quand ils font plus d'un mot (un `Vec2` en fait deux).

## Opérateurs de conversion

Une classe peut dire comment elle se transforme en un autre type. `Fixed` est un nombre à virgule fixe 24.8 (la valeur
multipliée par 256, stockée dans un `int`) ; ses **constructeurs de conversion** le construisent à partir d'un `int` ou
d'un `float`, et ses **opérateurs de conversion** le retransforment :

```cpp
// fixed.hpp : Fixed, un nombre à virgule fixe 24.8, sous forme de type valeur avec opérateurs et conversions
//
//   Fixed speed(2);                 // à partir d'un int (un constructeur de conversion)
//   Fixed x = 100;                  // idem, dans une initialisation
//   x += speed * Fixed(0.5f);       // Fixed * Fixed, à partir d'un float
//   int pixel = x;                  // opérateur de conversion : tronque en int
//   float f = x;                    // opérateur de conversion : vers un float
//
// La valeur est `raw`, le nombre multiplié par 256. Les entiers s'additionnent et se soustraient exactement et
// se comportent de façon identique sur toutes les machines, ce qui est la seule raison de préférer ceci au float
// (le float de la console est une instruction matérielle et il est plus rapide : voir bench6.cpp).
#pragma once

class Fixed {
public:
    int raw;

    Fixed() : raw(0) { }
    Fixed(int whole) : raw(whole * 256) { }
    Fixed(float value) : raw((int)(value * 256.0f)) { }

    operator int() const   { return raw / 256; }
    operator float() const { return raw / 256.0f; }

    Fixed operator+(const Fixed &o) const { Fixed r; r.raw = raw + o.raw; return r; }
    Fixed operator-(const Fixed &o) const { Fixed r; r.raw = raw - o.raw; return r; }
    Fixed operator*(const Fixed &o) const { Fixed r; r.raw = (raw * o.raw) / 256; return r; }
    Fixed operator/(const Fixed &o) const { Fixed r; r.raw = (raw * 256) / o.raw; return r; }

    Fixed &operator+=(const Fixed &o) { raw += o.raw; return *this; }
    Fixed &operator-=(const Fixed &o) { raw -= o.raw; return *this; }

    bool operator<(const Fixed &o) const  { return raw < o.raw; }
    bool operator>(const Fixed &o) const  { return raw > o.raw; }
    bool operator==(const Fixed &o) const { return raw == o.raw; }
};
```

Où chaque conversion est utilisée :

```cpp
// fixed_demo.cpp : Fixed en action, et ses opérateurs de conversion
#title "fixed_demo"
#include "../ch05-language/show.hpp"
#include "fixed.hpp"

// prend un int : un Fixed s'y convertit grâce à operator int()
int to_pixels(int v) { return v; }

int main() {
    Fixed x = 100;                       // constructeur de conversion à partir d'un int
    Fixed speed(0.75f);                  // ... et à partir d'un float
    for (int frame = 0; frame < 10; frame++)
        x += speed;                      // dix trames de déplacement

    show::add("x after 10 frames (as int):   ", (int)x);
    show::add("x after 10 frames (as float): ", (float)x);
    show::add("x.raw: ", x.raw);

    int pixel = x;                       // operator int() dans une initialisation
    show::add("int pixel = x:                ", pixel);
    show::add("to_pixels(x):                 ", to_pixels(x));

    float half = x * Fixed(0.5f);        // Fixed * Fixed, puis operator float()
    show::add("x * 0.5 as float:             ", half);

    Fixed limit = 107;
    int beyond = (x > limit);
    show::add("x > 107:                      ", beyond);
    int beyond2 = (x > Fixed(107.0f));
    show::add("x > 107.0f:                   ", beyond2);

    Fixed third = Fixed(1) / Fixed(3);
    show::add("1/3 raw (of 256):             ", third.raw);
    show::forever();
    return 0;
}
```

```text
x after 10 frames (as int):   107
x after 10 frames (as float): 107.5
x.raw: 27520
int pixel = x:                107
to_pixels(x):                 107
x * 0.5 as float:             53.75
x > 107:                      1
x > 107.0f:                   1
1/3 raw (of 256):             85
```

`int pixel = x;` appelle `operator int()` ; `to_pixels(x)` convertit vers le type du paramètre ; `Fixed x = 100;` et
`Fixed limit = 107;` appellent le constructeur de conversion. v32cxx applique les conversions dans les initialisations,
les affectations, les retours, les conditions (`if (handle)`), les arguments (y compris pour choisir entre des
surcharges), l'arithmétique et les comparaisons, les indices et les conversions explicites ; avec plusieurs candidats et
aucun exact, il signale une ambiguïté au lieu de deviner.

Soyez toutefois honnête sur le moment de l'utiliser. Le `float` de la console est un type **matériel**, et `Fixed` est du
logiciel construit sur des entiers : dans `bench6.cpp`, `xc = xa * xb` sur des flottants coûte **4** cycles et
`fc = fa * fb` sur des `Fixed` en coûte **41** ; pour les sommes, c'est 4 contre 40. N'utilisez pas la virgule fixe pour
la vitesse ici (la raison habituelle ailleurs). Utilisez-la quand vous avez besoin de résultats **identiques au bit
près** (rejeux, jeu en synchronisation stricte), de pas entiers exacts (une position qui doit tomber sur un pixel) ou
d'une API uniquement entière. Sinon, un membre `float` est plus rapide et plus clair. L'intérêt de `Fixed` dans ce
chapitre est la forme de l'idiome : une minuscule classe avec un constructeur de conversion, un opérateur de conversion
et les opérateurs arithmétiques, que vous pouvez réutiliser pour n'importe quelle unité (`Meters`, `Frames`, `Angle`)
afin qu'on ne puisse pas les confondre.

> [!NOTE]
> Marquez `explicit` les constructeurs à un seul argument quand vous ne voulez **pas** qu'ils convertissent sans
> prévenir (`explicit Frames(int n)`) : v32cxx accepte le mot-clé. Les opérateurs de conversion (`operator bool()`,
> `operator int()`) fonctionnent sans lui ; une conversion en `bool` est ce qui rend `if (handle)` et `!handle`
> agréables à lire sur une classe de type poignée.

## Le coût de this

Chaque méthode a un premier paramètre caché, `this`, et il coûte ce que coûte n'importe quel paramètre : il est empilé
lors de l'appel et lu pour atteindre un membre (`this->x`). Les chiffres pour trois minuscules méthodes et une fonction
libre qui fait le même travail :

| | cycles |
|---|---|
| `probe.nothing()` (renvoie 7 ; ne touche à aucun membre) | 16 |
| `probe.sum()` (additionne deux membres) | 24 |
| `plain_sum(&probe)` (une fonction libre, un paramètre pointeur) | 24 |

Une méthode *est* une fonction libre avec un pointeur en premier paramètre (c'est littéralement ce qu'est le C généré),
il n'y a donc aucune pénalité à en écrire une sous forme de méthode et aucun gain à l'éviter. Ce qui coûte, c'est l'appel
lui-même (environ 16 cycles au minimum) et, pour les méthodes qui passent sans cesse par `this`, les chargements
supplémentaires. Mettez le travail dans la classe pour qu'un seul appel en fasse beaucoup, plutôt que de nombreux
accesseurs d'une ligne appelés dans une boucle.

La même mesure pour le constructeur montre le prix de la construction d'un petit objet : construire un `Vec2` et le stocker dans une variable globale coûte **20** avec le constructeur par défaut et 24 avec celui à deux arguments, chacun étant un appel.
Déclarer un vecteur temporaire dans une boucle interne n'est pas gratuit comme ce l'est sur un CPU de bureau.

## Membres statiques

Le C++ place les données et les fonctions propres à la classe dans des membres `static`. **v32cxx ne prend pas en charge
les membres de classe `static`** (l'erreur dit `static class members are not supported: use a variable or a function at file scope`, et suggère un espace de noms ; le README le classe parmi les « Known limitations »), la question devient donc ce qu'il faut écrire à la place. Il existe
quatre remplaçants ordinaires, et `statics.cpp` les utilise tous :

```cpp
// statics.cpp : ce qu'il faut écrire là où le C++ utiliserait des membres de classe `static` (v32cxx n'en a pas)
#title "statics"
#include "../ch05-language/show.hpp"

// 1. « données statiques » : un exemplaire unique pour toute la classe va dans un espace de noms à part
namespace bullet_stats {
    int alive = 0;
    int fired = 0;
    enum Limits { MaxAlive = 4 };      // une constante de classe est une constante d'énumération
}

// 2. « fonction statique » : une fonction libre dans le même espace de noms
namespace bullet_stats {
    int next_id() {
        static int id = 100;           // une variable static locale à une fonction fonctionne
        id++;
        return id;
    }
}

class Bullet {
public:
    int id;

    Bullet() : id(bullet_stats::next_id()) {
        bullet_stats::alive++;
        bullet_stats::fired++;
    }

    ~Bullet() {
        bullet_stats::alive--;
    }
};

// 3. un « constructeur nommé » : une fonction libre qui construit l'objet comme vous le voulez
Bullet *spawn_bullet() {
    if (bullet_stats::alive >= bullet_stats::MaxAlive) return 0;
    return new Bullet();
}

int main() {
    Bullet *shots[6];
    for (int i = 0; i < 6; i++) shots[i] = spawn_bullet();

    show::add("alive after 6 spawn attempts: ", bullet_stats::alive);
    show::add("fired:                        ", bullet_stats::fired);
    int refused = 0;
    for (int i = 0; i < 6; i++) if (shots[i] == 0) refused++;
    show::add("refused (limit is 4):         ", refused);
    show::add("id of the first bullet:       ", shots[0]->id);

    delete shots[0];
    show::add("alive after one delete:       ", bullet_stats::alive);
    show::add("next id:                      ", bullet_stats::next_id());
    show::forever();
    return 0;
}
```

```text
alive after 6 spawn attempts: 4
fired:                        4
refused (limit is 4):         2
id of the first bullet:       101
alive after one delete:       3
next id:                      105
```

| Le C++ écrirait | écrivez |
|---|---|
| `static int count;` dans la classe | une variable dans un espace de noms nommé d'après la classe (`bullet_stats::alive`) |
| `static const int Max = 8;` | une constante d'énumération dans cet espace de noms (`MaxAlive`) ou un `#define` |
| `static int next_id();` | une fonction libre dans le même espace de noms |
| une fonction avec un état persistant | une variable `static` locale à la fonction (v32cxx la déplace en portée fichier sous un nom unique) |
| un « constructeur nommé » / une fabrique (`static Bullet *spawn()`) | une fonction libre qui renvoie l'objet (`spawn_bullet()`) |

Une variable `static` locale à une fonction et une variable `static` de portée fichier fonctionnent toutes deux, vous
pouvez donc garder un compteur privé à un fichier. Un espace de noms joue le rôle du « côté statique » de la classe et ne
coûte rien ; il garde aussi au même endroit l'état propre à la classe et les fonctions qui le lisent, ce qui est de toute
façon l'intérêt des membres statiques. La seule chose que vous perdez est l'accès privé aux détails internes de la
classe depuis le côté statique ; donnez-lui les fonctions publiques dont il a besoin, ou déclarez-le `friend`.

## Résumé

- Une classe, ce sont les mots de ses membres (plus un mot pour un pointeur de vtable quand elle a des fonctions
  virtuelles). `private`/`protected`/`public` et `friend` sont appliqués.
- Les constructeurs et les destructeurs sont de simples fonctions appelées pour vous : à la déclaration, et à **chaque**
  sortie de portée (accolade, `return`, `break`, `continue`, `goto`). Les objets de portée fichier sont construits au
  début de `main` et détruits seulement si `main` se termine.
- Utilisez le RAII pour un état qui doit être rétabli : couleur du GPU, sélection de texture, mesure, réservations.
- Les copies exécutent votre constructeur de copie quand vous en déclarez un (`T c = a;`, arguments par valeur, `return local;`) ; sans lui, ce sont des copies brutes de mots, donc ne copiez pas des objets qui possèdent quelque chose à moins d'avoir écrit la copie. Les types valeur sont exactement ceux qui peuvent être copiés.
- Les opérateurs sont des appels avec des pointeurs de résultat cachés : 5 à 6 fois le coût de l'arithmétique flottante
  simple ; les formes composées sont moins chères ; excellents par entité, inadaptés par pixel. `float` est plus rapide
  qu'un `Fixed` logiciel.
- Il n'y a pas de membres `static` : utilisez un espace de noms, des constantes d'énumération, des fonctions libres et
  des variables statiques locales aux fonctions.

Suite : le [chapitre 7](07-inheritance-and-virtual.fr.md) ajoute l'héritage et les fonctions virtuelles : une hiérarchie d'entités, les vtables, et ce que coûte un appel virtuel.

---

← [5. Le C++ sur Vircon32](05-cpp-on-vircon32.fr.md) · [Index](README.fr.md) · [7. Héritage et fonctions virtuelles](07-inheritance-and-virtual.fr.md) →
