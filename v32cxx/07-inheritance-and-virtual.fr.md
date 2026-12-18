[English](07-inheritance-and-virtual.md) | [Español](07-inheritance-and-virtual.es.md) | **Français**

# 7. Héritage et fonctions virtuelles

Un jeu est rempli de *sortes* de choses que l'on traite de la même façon : chaque entité se met à jour et se dessine,
mais un marcheur marche, un poursuivant poursuit et une étincelle s'éteint. En C, vous écrivez partout un `switch` sur
une étiquette de type ; en C++, vous écrivez une classe de base avec des fonctions **virtuelles** et laissez chaque sorte
dire ce qu'elle fait. Ce chapitre montre comment v32cxx abaisse l'héritage et la répartition virtuelle en C (une vtable
de pointeurs de fonction, que vous pouvez lire), ce que **coûte** un appel virtuel en cycles mesurés dans v32sim,
comment construire une hiérarchie d'entités, et quand un `switch` ou une simple composition est le meilleur outil.

Il vous faut le [chapitre 6](06-classes-and-objects.fr.md) (constructeurs, destructeurs, `Vec2`). Les programmes se trouvent dans
[`examples/ch07-virtual/`](examples/ch07-virtual/README.fr.md) et incluent les en-têtes du chapitre 6 (`vec2.hpp`, `draw.hpp`, `cycles.hpp`) par
chemin relatif ; compilez comme avant avec `v32c++ -o obj/NAME.c NAME.cpp && ./Make.sh`.

## Sommaire

- [Héritage simple](#héritage-simple)
- [Fonctions virtuelles](#fonctions-virtuelles)
- [Les vtables dans le C généré](#les-vtables-dans-le-c-généré)
- [Ce que coûte un appel virtuel](#ce-que-coûte-un-appel-virtuel)
- [Une hiérarchie d'entités](#une-hiérarchie-dentités)
- [Pièges](#pièges)
- [Un switch ou une composition à la place](#un-switch-ou-une-composition-à-la-place)
- [Résumé](#résumé)

## Héritage simple

`class Derived : public Base` fait d'un `Derived` aussi un `Base` : il a les membres et les méthodes de la base et peut y ajouter les siens. v32cxx
prend en charge **l'héritage simple uniquement** (pas d'héritage multiple, jamais : [chapitre 5](05-cpp-on-vircon32.fr.md#ce-qui-nest-pas-là)). En interne, un objet
dérivé est formé des mots de sa base suivis des siens, si bien qu'un `Derived *` peut se tenir là où un `Base *` est attendu sans aucun ajustement (la conversion est gratuite),
et de même pour une référence. Le contrôle d'accès est appliqué à travers l'héritage (les membres `protected` sont visibles des classes dérivées), la base est construite
en premier (depuis la liste d'initialisation du constructeur dérivé : `: Entity(x, y, c)`, ou implicitement quand elle a un constructeur par défaut), et les destructeurs
s'exécutent dans l'ordre inverse : celui de la classe dérivée, puis celui de la base.

```cpp
class Player : public Entity {
public:
    Player(float x, float y) : Entity(x, y, color_white) { }
    ...
};
```

L'héritage seul n'est que la réutilisation de champs et de méthodes non virtuelles, et ne coûte rien à l'exécution : `Player::method()` est un appel direct.
La partie intéressante, ce sont les fonctions virtuelles.

## Fonctions virtuelles

Marquez une méthode `virtual` dans la base, et un appel à travers un **pointeur ou une référence vers la base** exécute la redéfinition qui appartient à la classe
réelle de l'objet :

- `virtual void update() = 0;` une fonction **virtuelle pure** : la base n'a pas de corps et ne peut pas être instanciée ; chaque classe dérivée concrète doit en fournir un.
- `virtual bool alive() const { return true; }` : une fonction virtuelle avec un comportement **par défaut** que les classes dérivées peuvent redéfinir.
- `void update() override` dans une classe dérivée : le mot-clé vérifie que la fonction redéfinit réellement quelque chose (une erreur si ce n'est pas le cas, par exemple après une faute de frappe ou un changement
  de signature). Utilisez-le toujours.
- `void update() final`, `class Spinner final : public Entity` : interdit toute redéfinition / dérivation ultérieure (également vérifié).
- `virtual ~Entity() { }` : un **destructeur virtuel**, indispensable dès que vous faites un `delete` d'un objet dérivé à travers un pointeur vers la base ; sans lui, seul le destructeur de la base s'exécuterait.

> [!IMPORTANT]
> Un destructeur ne peut pas lui-même être marqué `override` dans v32cxx (`~Spark() override` est une erreur de syntaxe) : écrivez `~Spark()`, et il redéfinit le destructeur
> virtuel de la base de toute façon, comme en C++.

Le programme [`entities.cpp`](examples/ch07-virtual/entities.cpp) est un petit monde d'entités, dessinées sous forme de rectangles. Voici la classe de base entière et deux
des classes dérivées ; le fichier complet est [plus bas](#une-hiérarchie-dentités).

```cpp
class Entity {
public:
    Vec2 pos;
    int color;

    Entity(float x, float y, int c) : pos(x, y), color(c) { }
    virtual ~Entity() { }

    virtual void update() = 0;                          // virtuelle pure : chaque entité doit la définir
    virtual bool alive() const { return true; }         // virtuelle avec un comportement par défaut

    virtual void draw() const {                         // virtuelle par défaut : un carré
        fill_rect((int)pos.x, (int)pos.y, Size, Size, color);
    }
};

// ---- le joueur : lit la croix directionnelle ----------------------------------------
```

```cpp
class Chaser : public Entity {
public:
    Chaser(float x, float y, Entity *t) : Entity(x, y, color_red), target(t) { }

    void update() override {
        pos += (target->pos - pos) * 0.02f;
    }

private:
    Entity *target;
};
```

`Chaser::update`, c'est l'arithmétique de Vec2 du chapitre 6, appliquée à ce que pointe `target` : le pointeur est un `Entity *`, donc un poursuivant peut suivre un joueur, un
marcheur ou n'importe quoi d'autre.

## Les vtables dans le C généré

Le C n'a pas de fonctions virtuelles, donc v32cxx construit ce que construisent les compilateurs C++ : une **vtable**, une table de pointeurs de fonction par classe, et un pointeur caché dans chaque
objet, qui pointe vers la table de sa classe. Le plus petit programme qui le montre est [`vtable.cpp`](examples/ch07-virtual/vtable.cpp) :

```cpp
// vtable.cpp : une hiérarchie minimale, pour lire ce que v32c++ en fait (v32c++ -vv)
#title "vtable"
#include "time.h"

class Shape {
public:
    Shape(int s) : size(s) { }
    virtual ~Shape() { }
    virtual int area() const { return 0; }
    virtual void grow() { size++; }
    int describe() const { return size; }       // non virtuelle : une fonction ordinaire

protected:
    int size;
};

class Square : public Shape {
public:
    Square(int s) : Shape(s), tag(7) { }
    int area() const override { return size * size; }

private:
    int tag;
};

int total_area(Shape *a, Shape *b) {
    return a->area() + b->describe();
}

int main() {
    Square sq(3);
    Shape *s = &sq;
    int n = total_area(s, s);
    s->grow();
    while (true) end_frame();
    return n;
}
```

`v32c++ -vv --no-build-scripts -x -o obj/vtable.c vtable.cpp` écrit ceci (commentaires omis). D'abord les **données** : une structure de vtable par classe, avec un emplacement pour chaque
méthode virtuelle, **y compris le destructeur**, dans un ordre fixe sur lequel toute la hiérarchie s'accorde ; puis les objets, dont le premier mot est le pointeur vers la table :

```c
struct Shape_VTable {
    void(Shape *)* Shape__dtor__void;
    int(const Shape *)* Shape__area__void;
    void(Shape *)* Shape__grow__void;
};

struct Shape {
    Shape_VTable *vtable;
    int size;
};

struct Square_VTable {
    void(Shape *)* Shape__dtor__void;
    int(const Shape *)* Shape__area__void;
    void(Shape *)* Shape__grow__void;
};

struct Square {
    Square_VTable *vtable;
    int size;
    int tag;
};
```

Ensuite **une instance de la table par classe**, remplie avec les adresses des fonctions. `Square` redéfinit `area` et son propre destructeur, et hérite de `Shape::grow`, donc son emplacement
pour `grow` pointe vers la fonction de la base :

```c
Shape_VTable Shape_vtable_instance = {
    &Shape__dtor__void,
    &Shape__area__void,
    &Shape__grow__void
};

Square_VTable Square_vtable_instance = {
    (void(Shape *)*)&Square__dtor__void,
    (int(const Shape *)*)&Square__area__void,
    &Shape__grow__void
};
```

Les **constructeurs** fixent le pointeur, la base d'abord puis la classe dérivée, de sorte qu'à la fin l'objet pointe vers la table de sa classe réelle :

```c
void Shape__Shape__int(Shape * this, int s)
{
    (this->size = s);
    (this->vtable = (&Shape_vtable_instance));
}

void Square__Square__int(Square * this, int s)
{
    Shape__Shape__int(((Shape *)this), s);
    (this->tag = 7);
    (this->vtable = (&Square_vtable_instance));
}
```

et un **appel virtuel** est un appel indirect à travers lui, tandis que `describe()`, non virtuelle, est un appel direct :

```c
int total_area__Shape_ptr_Shape_ptr(Shape * a, Shape * b)
{
    {
        int __v32_ret_tmp0 = (a->vtable->Shape__area__void(a) + Shape__describe__void(b));
        return __v32_ret_tmp0;
    }
}
```

Le `delete` d'un pointeur vers la base passe par l'emplacement du destructeur, d'où la nécessité que le destructeur soit virtuel :

```c
void v32_delete_Shape(Shape *ptr)
{
    if (ptr == NULL) return;
    ptr->vtable->Shape__dtor__void(ptr);
    free(ptr);
}
```

Les coûts, en mémoire :

- **un mot de plus par objet** (le pointeur de table) : un `Shape`, c'est `size` plus le pointeur, 2 mots ; un `Square`, 3 ;
- **une table par classe**, un mot par méthode virtuelle (données statiques, partagées par tous les objets de la classe) ;
- une écriture du pointeur de table dans chaque constructeur (une instruction par niveau de constructeur).

Les classes **sans** fonctions virtuelles n'ont ni table ni pointeur : vous ne payez que ce que vous utilisez. Une classe utilisée comme petit type
valeur (`Vec2`) ne devrait jamais être virtuelle.

## Ce que coûte un appel virtuel

`bench7.cpp` mesure un appel à travers chaque mécanisme, puis un passage sur huit objets mélangés :

La sortie ci-dessous est celle de l'ensemble de [`bench7.cpp`](examples/ch07-virtual/bench7.cpp), reproduit ici en entier pour que rien n'en reste caché :

<details>
<summary>Le programme entier : <code>bench7.cpp</code></summary>

```cpp
// bench7.cpp : le coût d'un appel virtuel, face à un appel direct, un pointeur de fonction et un switch
#title "bench7"
#include "../ch05-language/show.hpp"
#include "../ch06-classes/cycles.hpp"

enum Count { N = 100, Things = 8 };

int base_cycles;

// ---- les mêmes quatre « sortes » de trois façons ------------------------------------------
class Thing {
public:
    int x;
    Thing() : x(0) { }
    virtual ~Thing() { }
    virtual void update() { x += 1; }
    void direct() { x += 1; }                       // non virtuelle
};

class Fast : public Thing {
public:
    void update() override { x += 3; }
};

class Slow : public Thing {
public:
    void update() override { x += 2; }
};

// la façon par table : une étiquette de type et un switch
struct Tagged {
    int kind;
    int x;
};

void update_tagged(Tagged *t) {
    switch (t->kind) {
        case 0: t->x += 1; break;
        case 1: t->x += 3; break;
        case 2: t->x += 2; break;
    }
}

// la façon du C : un pointeur de fonction dans les données
typedef void (*UpdateFn)(int *x);
void up_plain(int *x) { *x += 1; }
void up_fast(int *x)  { *x += 3; }
void up_slow(int *x)  { *x += 2; }

struct Slot {
    UpdateFn update;
    int x;
};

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

// un passage sur Things objets
#define PASS(label, work)                                           \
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
    Thing t;
    Fast f;
    Thing *p = &t;                                  // un pointeur vers la base sur un objet de base
    Thing *q = &f;                                  // un pointeur vers la base sur un objet dérivé
    Tagged tagged = { 1, 0 };
    Slot slot;
    slot.update = up_fast;
    slot.x = 0;

    Thing *things[Things];
    Tagged tags[Things];
    Slot slots[Things];
    for (int k = 0; k < Things; k++) {
        if (k % 3 == 0)      { things[k] = new Thing(); tags[k].kind = 0; slots[k].update = up_plain; }
        else if (k % 3 == 1) { things[k] = new Fast();  tags[k].kind = 1; slots[k].update = up_fast; }
        else                 { things[k] = new Slow();  tags[k].kind = 2; slots[k].update = up_slow; }
        tags[k].x = 0;
        slots[k].x = 0;
    }

    int used;
    end_frame();
    {
        CycleMeter meter(used);
        for (int i = 0; i < N; i++) { }
    }
    base_cycles = used / N;
    show::add("empty loop iteration (subtracted): ", base_cycles);

    show::add("one call:");
    BENCH("  t.direct()           non-virtual:       ", t.direct())
    BENCH("  p->direct()          non-virtual, ptr:  ", p->direct())
    BENCH("  t.update()           virtual, object:   ", t.update())
    BENCH("  p->update()          virtual, base ptr: ", p->update())
    BENCH("  q->update()          virtual, derived:  ", q->update())
    BENCH("  update_tagged(&tag)  switch:            ", update_tagged(&tagged))
    BENCH("  slot.update(&x)      function pointer:  ", slot.update(&slot.x))

    show::add("a pass over 8 mixed objects:");
    PASS("  virtual update()                         ", for (int k = 0; k < Things; k++) things[k]->update())
    PASS("  switch on a kind tag                     ", for (int k = 0; k < Things; k++) update_tagged(&tags[k]))
    PASS("  switch written inline in the loop        ", for (int k = 0; k < Things; k++) { switch (tags[k].kind) { case 0: tags[k].x += 1; break; case 1: tags[k].x += 3; break; case 2: tags[k].x += 2; break; } })
    PASS("  function pointers                        ", for (int k = 0; k < Things; k++) slots[k].update(&slots[k].x))
    show::forever();
    return 0;
}
```

</details>

```text
empty loop iteration (subtracted): 8
one call:
  t.direct()           non-virtual:       13
  p->direct()          non-virtual, ptr:  13
  t.update()           virtual, object:   19
  p->update()          virtual, base ptr: 17
  q->update()          virtual, derived:  17
  update_tagged(&tag)  switch:            22
  slot.update(&x)      function pointer:  14
a pass over 8 mixed objects:
  virtual update()                         245
  switch on a kind tag                     264
  switch written inline in the loop        224
  function pointers                        245
```

(Cycles par opération, boucle vide soustraite. `x += 1` est le travail effectué dans tous les cas.)

| | cycles |
|---|---|
| appel de méthode non virtuelle `p->direct()` | 13 |
| appel **virtuel** à travers un pointeur vers la base `p->update()` | **17** |
| un appel à travers un pointeur de fonction stocké dans les données | 14 |
| un `switch` sur une étiquette de type à l'intérieur d'une fonction | 22 |

- L'indirection coûte environ **quatre cycles** de plus qu'un appel direct (17 contre 13) : charger le pointeur de table, charger l'emplacement, l'appeler. C'est tout.
- Un appel virtuel n'est pas plus lent que la façon de faire du C, un pointeur de fonction dans chaque objet (14, plus le chargement supplémentaire qu'ajoute la vtable), et un
  switch **à l'intérieur d'une fonction appelée** est plus lent que les deux (22).
- Un passage sur huit objets mélangés : **245** cycles pour les appels virtuels, 264 pour l'appel d'une fonction à switch, 245 pour les pointeurs de fonction, et **224** quand le switch est
  écrit en ligne dans le corps de la boucle. Par objet, cela fait 28 à 33 cycles dans tous les cas : la répartition n'en est qu'une petite partie ; ce qui domine, c'est que chacun de ces cas est un appel de fonction (environ 16 à 20 cycles) qui fait un peu de travail.
- La seule façon de battre un appel virtuel est de **ne pas appeler du tout** (le switch en ligne, qui économise environ 8 % ici, au prix de mettre le code de toutes les sortes au même
  endroit).

À 250 000 cycles par trame, 200 entités avec un `update()` virtuel et un `draw()` virtuel coûtent environ 200 x 2 x 40 = 16 000 cycles de surcoût de répartition et d'appel,
6 % de la trame, avant tout travail réel (voir [le budget de cycles](09-game-loop-and-scenes.fr.md#le-budget-de-cycles)). C'est assez bon marché pour que vous
choisissiez la hiérarchie pour des raisons de conception, et que vous mesuriez avant d'y renoncer.

## Une hiérarchie d'entités

Voici la conception qu'utiliseront les chapitres Pong, Snake et scroller : une classe de base `Entity` qui connaît sa position et sait comment être mise à jour et dessinée, des classes dérivées pour chaque
sorte, et un `World` qui possède une liste de `Entity *` et ne sait rien d'autre à leur sujet. Le programme complet :

```cpp
// entities.cpp : une hiérarchie d'entités : une classe de base, update() et draw() virtuelles
#title "entities"
#include "time.h"
#include "video.h"
#include "input.h"
#include "math.h"
#include "string.h"
#include "../ch06-classes/draw.hpp"
#include "../ch06-classes/vec2.hpp"

enum Limits { MaxEntities = 12, Size = 14 };

int sparks_freed = 0;                    // combien d'étincelles ont été détruites (à travers la classe de base)

// ---- la classe de base : ce que toute chose du monde sait faire ----------------------
class Entity {
public:
    Vec2 pos;
    int color;

    Entity(float x, float y, int c) : pos(x, y), color(c) { }
    virtual ~Entity() { }

    virtual void update() = 0;                          // virtuelle pure : chaque entité doit la définir
    virtual bool alive() const { return true; }         // virtuelle avec un comportement par défaut

    virtual void draw() const {                         // virtuelle par défaut : un carré
        fill_rect((int)pos.x, (int)pos.y, Size, Size, color);
    }
};

// ---- le joueur : lit la croix directionnelle ----------------------------------------
class Player : public Entity {
public:
    Player(float x, float y) : Entity(x, y, color_white) { }

    void update() override {
        int dx, dy;
        select_gamepad(0);
        gamepad_direction(&dx, &dy);
        pos += Vec2((float)dx, (float)dy) * 3.0f;
    }
};

// ---- un marcheur : patrouille de gauche à droite -----------------------------------------
class Walker : public Entity {
public:
    Walker(float x, float y) : Entity(x, y, color_green), dir(1.0f) { }

    void update() override {
        pos.x += dir * 1.5f;
        if (pos.x < 20.0f || pos.x > 600.0f) dir = -dir;
    }

private:
    float dir;
};

// ---- un poursuivant : se dirige vers une entité cible, avec les opérateurs de Vec2 ----------
class Chaser : public Entity {
public:
    Chaser(float x, float y, Entity *t) : Entity(x, y, color_red), target(t) { }

    void update() override {
        pos += (target->pos - pos) * 0.02f;
    }

private:
    Entity *target;
};

// ---- une toupie : redéfinit draw() pour avoir un autre aspect, et n'est pas faite pour être étendue
class Spinner final : public Entity {
public:
    Spinner(float x, float y) : Entity(x, y, color_cyan), angle(0.0f) { }

    void update() override {
        angle += 0.08f;
    }

    void draw() const override {
        for (int i = 0; i < 4; i++) {
            float a = angle + i * 1.5708f;
            fill_rect((int)(pos.x + 22.0f * cos(a)), (int)(pos.y + 22.0f * sin(a)), 6, 6, color);
        }
    }

private:
    float angle;
};

// ---- une étincelle : vit un moment, puis se déclare morte -----------------------------------
class Spark : public Entity {
public:
    Spark(float x, float y) : Entity(x, y, color_yellow), life(90) { }
    ~Spark() { sparks_freed++; }

    void update() override {
        pos.y -= 1.0f;
        life--;
    }

    bool alive() const override { return life > 0; }

private:
    int life;
};

// ---- le monde : une liste de pointeurs vers la classe de base, et rien d'autre à savoir -----
class World {
public:
    World() : count(0) { }

    ~World() {
        for (int i = 0; i < count; i++) delete items[i];    // les destructeurs virtuels s'exécutent
    }

    void add(Entity *e) {
        if (count < MaxEntities) items[count++] = e;
    }

    void update() {
        for (int i = 0; i < count; i++) items[i]->update();
        for (int i = 0; i < count; i++) {                   // remplacer les mortes
            if (!items[i]->alive()) {
                float x = items[i]->pos.x;
                delete items[i];                            // à travers un pointeur Entity
                items[i] = new Spark(x, 340.0f);
            }
        }
    }

    void draw() const {
        for (int i = 0; i < count; i++) items[i]->draw();
    }

    int size() const { return count; }

private:
    Entity *items[MaxEntities];
    int count;
};

World world;

int main() {
    Player *player = new Player(300.0f, 200.0f);
    world.add(player);
    world.add(new Walker(60.0f, 60.0f));
    world.add(new Walker(500.0f, 110.0f));
    world.add(new Chaser(40.0f, 300.0f, player));
    world.add(new Chaser(580.0f, 320.0f, player));
    world.add(new Spinner(320.0f, 90.0f));
    world.add(new Spinner(120.0f, 160.0f));
    for (int i = 0; i < 5; i++) world.add(new Spark(100.0f + 100.0f * i, 340.0f - 15.0f * i));

    while (true) {
        world.update();
        clear_screen(make_color_rgb(20, 24, 40));
        world.draw();

        char text[40];
        char number[16];
        strcpy(text, "entities: ");
        itoa(world.size(), number, 10);
        strcat(text, number);
        strcat(text, "   sparks freed: ");
        itoa(sparks_freed, number, 10);
        strcat(text, number);
        print_at(16, 12, text);
        end_frame();
    }
    return 0;
}
```

![entities.cpp : un joueur (blanc), deux marcheurs (verts), deux poursuivants (rouges), deux toupies (cyan) et cinq étincelles (jaunes)](images/ch07-entities.png)

Ce qu'il faut remarquer :

- `World::update()` et `World::draw()` appellent `items[i]->update()` et `items[i]->draw()` : **ajouter une nouvelle sorte d'entité ne change aucun code dans `World`**. C'est
  le principe ouvert/fermé, et c'est la raison d'utiliser des fonctions virtuelles.
- `Spinner` redéfinit `draw()` en plus de `update()`, pour dessiner quatre petits carrés en orbite ; les autres sortes héritent du carré de la base. Elle est `final` : rien
  n'en dérive, et le compilateur le vérifie.
- `Spark` se déclare morte avec `alive()`, et `World::update()` **la supprime à travers un `Entity *`** et met une nouvelle à sa place :
  `sparks freed` compte combien de destructeurs se sont exécutés, ce qui ne fonctionne que parce que `~Entity()` est virtuel.
- Le joueur (le carré blanc) est déplacé par la croix directionnelle : `entities.cpp` lit `gamepad_direction`. L'image a été prise après une entrée scriptée
  (`Right@40-80,Down@90-110`) : les deux poursuivants se sont rapprochés de lui.
- `new` dans une boucle de jeu est le point faible de cet exemple en particulier. Il alloue une fois par étincelle quand l'une d'elles meurt ; un vrai jeu garderait les entités mortes dans une
  **réserve** (*pool*) et les réutiliserait, ce qui est le sujet du [chapitre 8](08-memory.fr.md#réserves-dobjets).

## Pièges

- **Oublier `virtual` sur le destructeur** d'une classe de base utilisée de façon polymorphe : `delete basePtr` n'exécute alors que le destructeur de la base et laisse fuir
  tout ce que possédait la classe dérivée.
- **Le découpage** (*slicing*) : `Entity e = *player;` ne copie que la partie de base (et, comme l'a montré le chapitre 6, copie des mots bruts). Passez et stockez les objets polymorphes par pointeur ou par référence.
- **Pas de RTTI** : il n'y a pas de `typeid`, et `dynamic_cast` est accepté avec un avertissement mais n'est qu'une conversion simple qui ne vérifie rien. Si vous avez besoin de connaître la sorte d'un objet, ajoutez
  une méthode virtuelle (`virtual int kind() const`) et faites un switch dessus, ou gardez les sortes dans des listes séparées.
- **Un appel virtuel n'est sûr que si le pointeur l'est** : appeler à travers un `Entity *` pendant ou non initialisé saute à travers des données sans valeur. Un tableau de pointeurs doit être initialisé (à
  `nullptr`, qui vaut `-1` sur cette console, pas 0 : v32cxx écrit un `0` affecté à un pointeur sous la forme `NULL`) avant usage.
- **Un `vector<Entity>` contenant des objets dérivés** les découpe ; `vector<Entity *>` fonctionne, mais ses éléments sont de la mémoire brute ([chapitre 16](16-containers-strings-and-generics.fr.md)).

## Un switch ou une composition à la place

Les fonctions virtuelles sont le bon outil quand il y a une **variété ouverte derrière une seule interface** et que le code qui utilise l'interface ne doit pas changer quand on ajoute une sorte. Deux
autres outils sont meilleurs dans certaines situations, et tous deux sont bon marché ici :

**Un `switch` sur une sorte** (ce que le banc d'essai appelait « switch inline »). Choisissez-le quand l'ensemble des sortes est petit et fixe, et qu'elles tiennent toutes dans un écran de code (un
état d'animation, les quatre types de tuiles, un `GameState`). Il n'a pas de table, pas d'autre mot par objet que l'étiquette, et le compilateur peut vous montrer toutes les sortes au même endroit. C'est la bonne forme pour
une *machine à états* ([chapitre 9](09-game-loop-and-scenes.fr.md#scènes)) où les « sortes » sont les valeurs d'une seule variable. Il cesse de passer à l'échelle quand chaque cas se dote de ses propres données.

**La composition** : une seule classe avec de petits objets de comportement qu'elle utilise ou non, au lieu d'une classe par combinaison. Le programme
[`composition.cpp`](examples/ch07-virtual/composition.cpp) construit un marcheur, un poursuivant et un marcheur qui poursuit aussi (un objet qui demanderait une troisième classe, ou l'héritage multiple, dans
une hiérarchie) à partir d'un seul `Entity` doté d'une partie `Patrol` et d'une partie `Homing` :

```cpp
class Entity {
public:
    Vec2 pos;
    int has_patrol;
    int has_homing;
    Patrol patrol;
    Homing homing;

    Entity() : has_patrol(0), has_homing(0) { }

    void update(const Vec2 &target) {
        if (has_patrol) patrol.update(pos);
        if (has_homing) homing.update(pos, target);
    }
};
```

La sortie ci-dessous est celle de l'ensemble de [`composition.cpp`](examples/ch07-virtual/composition.cpp), reproduit ici en entier pour que rien n'en reste caché :

<details>
<summary>Le programme entier : <code>composition.cpp</code></summary>

```cpp
// composition.cpp : la même variété sans fonctions virtuelles : une classe, des comportements optionnels
#title "composition"
#include "../ch05-language/show.hpp"
#include "../ch06-classes/vec2.hpp"

// les comportements sont de petits types valeur avec un update() ; une entité a ceux qu'elle veut
class Patrol {
public:
    float left, right, speed;
    Patrol() : left(0.0f), right(0.0f), speed(0.0f) { }
    void update(Vec2 &pos) {
        pos.x += speed;
        if (pos.x < left || pos.x > right) speed = -speed;
    }
};

class Homing {
public:
    float rate;
    Homing() : rate(0.0f) { }
    void update(Vec2 &pos, const Vec2 &target) {
        pos += (target - pos) * rate;
    }
};

class Entity {
public:
    Vec2 pos;
    int has_patrol;
    int has_homing;
    Patrol patrol;
    Homing homing;

    Entity() : has_patrol(0), has_homing(0) { }

    void update(const Vec2 &target) {
        if (has_patrol) patrol.update(pos);
        if (has_homing) homing.update(pos, target);
    }
};

int main() {
    Entity walker;
    walker.pos = Vec2(100.0f, 60.0f);
    walker.has_patrol = 1;
    walker.patrol.left = 20.0f;
    walker.patrol.right = 600.0f;
    walker.patrol.speed = 1.5f;

    Entity chaser;
    chaser.pos = Vec2(40.0f, 300.0f);
    chaser.has_homing = 1;
    chaser.homing.rate = 0.02f;

    Entity both;                         // un marcheur qui poursuit aussi : aucune nouvelle classe
    both.pos = Vec2(100.0f, 100.0f);
    both.has_patrol = 1;
    both.patrol.left = 20.0f;
    both.patrol.right = 600.0f;
    both.patrol.speed = 1.0f;
    both.has_homing = 1;
    both.homing.rate = 0.01f;

    Vec2 player(300.0f, 200.0f);
    for (int i = 0; i < 100; i++) {
        walker.update(player);
        chaser.update(player);
        both.update(player);
    }
    show::add("walker.x after 100 updates: ", walker.pos.x);
    show::add("chaser.x after 100 updates: ", chaser.pos.x);
    show::add("chaser.y after 100 updates: ", chaser.pos.y);
    show::add("both.x after 100 updates:   ", both.pos.x);
    show::forever();
    return 0;
}
```

</details>

```text
walker.x after 100 updates: 250
chaser.x after 100 updates: 265.51892
chaser.y after 100 updates: 213.26193
both.x after 100 updates:   289.55634
```

Il n'y a ni table ni pointeur ; un comportement inutilisé coûte un test de drapeau. Le prix à payer est que l'entité transporte les données de tous les comportements qu'elle pourrait avoir (un `Patrol`, ce sont trois flottants
que la plupart des entités n'utilisent pas), et les combinaisons sont limitées à celles que connaît `Entity::update`. Pour les jeux qui ont des dizaines de sortes d'entités, la réponse habituelle est un mélange : une **petite
hiérarchie** pour ce qui diffère vraiment (la façon dont l'entité est dessinée, dont elle est contrôlée) et la **composition** pour ce qu'elle possède (un `Health`, un `Weapon`, un `Sprite`).

Une règle empirique :

| Situation | À utiliser |
|---|---|
| sortes ouvertes, une interface, les appelants ne doivent pas changer | fonctions virtuelles |
| une poignée de sortes ou d'états fixes | `switch` sur une énumération |
| combinaisons de capacités indépendantes | composition (objets membres) |
| tout petits types valeur, utilisés dans des boucles critiques | rien de tout cela : de simples classes non virtuelles |

## Résumé

- L'héritage simple est gratuit ; `virtual` coûte un mot par objet, une table par classe et environ **4 cycles** par appel de plus qu'un appel direct.
- Marquez les redéfinitions `override` (et les feuilles `final`) ; donnez à chaque base polymorphe un **destructeur virtuel** (écrivez-le `~Derived()`, sans `override`).
- Le C généré est une structure de pointeurs de fonction par classe et un pointeur dans chaque objet, fixé par les constructeurs : lisez-le avec `-vv`.
- Un appel virtuel n'est pas plus lent que les solutions du C (pointeurs de fonction, switch dans une fonction) ; seul un switch en ligne est plus rapide.
- Manipulez les objets polymorphes par pointeur, jamais par valeur ; pas de RTTI, donc ajoutez un `kind()` si vous devez poser la question.
- Préférez un `switch` pour quelques sortes fixes, et la composition pour des capacités indépendantes.

Suite : le [chapitre 8](08-memory.fr.md) : où vivent les objets, `new` et `delete`, les allocateurs, et les réserves pour que rien de tout cela n'alloue pendant que le jeu tourne.

---

← [6. Classes et objets](06-classes-and-objects.fr.md) · [Index](README.fr.md) · [8. Mémoire](08-memory.fr.md) →
