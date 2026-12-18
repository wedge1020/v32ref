[English](07-inheritance-and-virtual.md) | **Español** | [Français](07-inheritance-and-virtual.fr.md)

# 7. Herencia y funciones virtuales

Un juego está lleno de *tipos* de cosas que se manejan igual: todas las entidades se actualizan y se dibujan, pero un caminante
camina, un perseguidor persigue y una chispa se apaga. En C escribes un `switch` sobre una etiqueta de tipo en todas partes; en C++ escribes una clase
base con funciones **virtuales** y dejas que cada tipo diga lo que hace. Este capítulo muestra cómo v32cxx traduce a C la herencia
y el despacho virtual (una vtable de punteros a función, que puedes leer), lo que **cuesta** una llamada virtual en
ciclos medidos en v32sim, cómo construir una jerarquía de entidades, y cuándo un `switch` o la composición sin más son la mejor herramienta.

Necesitas el [capítulo 6](06-classes-and-objects.es.md) (constructores, destructores, `Vec2`). Los programas están en
[`examples/ch07-virtual/`](examples/ch07-virtual/README.es.md) e incluyen las cabeceras del capítulo 6 (`vec2.hpp`, `draw.hpp`, `cycles.hpp`) por
ruta relativa; compílalos como antes con `v32c++ -o obj/NAME.c NAME.cpp && ./Make.sh`.

## Contenido

- [Herencia simple](#herencia-simple)
- [Funciones virtuales](#funciones-virtuales)
- [Las vtables en el C generado](#las-vtables-en-el-c-generado)
- [Lo que cuesta una llamada virtual](#lo-que-cuesta-una-llamada-virtual)
- [Una jerarquía de entidades](#una-jerarquía-de-entidades)
- [Errores habituales](#errores-habituales)
- [Un switch o composición en su lugar](#un-switch-o-composición-en-su-lugar)
- [Resumen](#resumen)

## Herencia simple

`class Derived : public Base` hace que un `Derived` sea también un `Base`: tiene los miembros y métodos de la base y puede añadir los suyos. v32cxx
admite **solo herencia simple** (nada de herencia múltiple, nunca: [capítulo 5](05-cpp-on-vircon32.es.md#lo-que-no-hay)). Por dentro, un objeto
derivado son las palabras de su base seguidas de las suyas, así que un `Derived *` puede ir donde se espera un `Base *` sin ningún ajuste (la conversión es gratis),
y lo mismo una referencia. El control de acceso se hace cumplir a través de la herencia (los miembros `protected` son visibles para las clases derivadas), la base se construye
primero (desde la lista de inicialización del constructor derivado: `: Entity(x, y, c)`, o implícitamente cuando tiene un constructor por defecto), y los destructores se ejecutan en orden inverso:
primero el derivado y luego el de la base.

```cpp
class Player : public Entity {
public:
    Player(float x, float y) : Entity(x, y, color_white) { }
    ...
};
```

La herencia por sí sola es solo reutilizar campos y métodos no virtuales, y no cuesta nada en tiempo de ejecución: `Player::method()` es una llamada directa.
Lo interesante son las funciones virtuales.

## Funciones virtuales

Marca un método como `virtual` en la base, y una llamada a través de un **puntero o referencia a la base** ejecuta la versión sobrescrita que corresponde a la clase
real del objeto:

- `virtual void update() = 0;` una función **virtual pura**: la base no tiene cuerpo y no se puede instanciar; toda clase derivada concreta debe aportar uno.
- `virtual bool alive() const { return true; }`: una virtual con un comportamiento **por defecto** que las clases derivadas pueden sobrescribir.
- `void update() override` en una clase derivada: la palabra clave comprueba que la función de verdad sobrescribe algo (da un error si no, p. ej. tras una errata o un cambio de
  firma). Úsala siempre.
- `void update() final`, `class Spinner final : public Entity`: prohíben seguir sobrescribiendo / derivando (también se comprueba).
- `virtual ~Entity() { }`: un **destructor virtual**, obligatorio siempre que hagas `delete` de un objeto derivado a través de un puntero a la base; sin él solo se ejecutaría el destructor de la base.

> [!IMPORTANT]
> En v32cxx un destructor no se puede marcar como `override` (`~Spark() override` es un error de sintaxis): escribe `~Spark()` y sobrescribe el destructor virtual de la base
> igualmente, como en C++.

El programa [`entities.cpp`](examples/ch07-virtual/entities.cpp) es un pequeño mundo de entidades, dibujadas como rectángulos. Esta es la clase base entera y dos
de las derivadas; el archivo completo está [más abajo](#una-jerarquía-de-entidades).

```cpp
class Entity {
public:
    Vec2 pos;
    int color;

    Entity(float x, float y, int c) : pos(x, y), color(c) { }
    virtual ~Entity() { }

    virtual void update() = 0;                          // virtual pura: cada entidad debe decirlo
    virtual bool alive() const { return true; }         // virtual con un valor por defecto

    virtual void draw() const {                         // virtual con un valor por defecto: un cuadrado
        fill_rect((int)pos.x, (int)pos.y, Size, Size, color);
    }
};

// ---- el jugador: lee la cruceta -----------------------------------------------------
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

`Chaser::update` es la aritmética de Vec2 del capítulo 6, aplicada a lo que sea que apunte `target`: el puntero es un `Entity *`, así que un perseguidor puede seguir a un jugador, a un
caminante o a cualquier otra cosa.

## Las vtables en el C generado

C no tiene funciones virtuales, así que v32cxx construye lo mismo que construyen los compiladores de C++: una **vtable**, una tabla de punteros a función por clase, y un puntero oculto en cada
objeto que apunta a la tabla de su clase. El programa más pequeño que lo muestra es [`vtable.cpp`](examples/ch07-virtual/vtable.cpp):

```cpp
// vtable.cpp: una jerarquía mínima, para leer en qué la convierte v32c++ (v32c++ -vv)
#title "vtable"
#include "time.h"

class Shape {
public:
    Shape(int s) : size(s) { }
    virtual ~Shape() { }
    virtual int area() const { return 0; }
    virtual void grow() { size++; }
    int describe() const { return size; }       // no virtual: una función normal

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

`v32c++ -vv --no-build-scripts -x -o obj/vtable.c vtable.cpp` escribe esto (sin los comentarios). Primero los **datos**: un struct de vtable por clase con una ranura para cada
método virtual, **incluido el destructor**, en un orden fijo en el que coincide toda la jerarquía; y los objetos, cuya primera palabra es el puntero a la tabla:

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

Después, **una instancia de la tabla por clase**, rellena con las direcciones de las funciones. `Square` sobrescribe `area` y su propio destructor, y hereda `Shape::grow`, así que su ranura
para `grow` apunta a la función de la base:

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

Los **constructores** asignan el puntero, primero la base y después la derivada, de modo que al final el objeto apunta a la tabla de su clase real:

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

y una **llamada virtual** es una llamada indirecta a través de él, mientras que el `describe()` no virtual es una llamada directa:

```c
int total_area__Shape_ptr_Shape_ptr(Shape * a, Shape * b)
{
    {
        int __v32_ret_tmp0 = (a->vtable->Shape__area__void(a) + Shape__describe__void(b));
        return __v32_ret_tmp0;
    }
}
```

El `delete` de un puntero a la base pasa por la ranura del destructor, y por eso el destructor tiene que ser virtual:

```c
void v32_delete_Shape(Shape *ptr)
{
    if (ptr == NULL) return;
    ptr->vtable->Shape__dtor__void(ptr);
    free(ptr);
}
```

Costes, en memoria:

- **una palabra más por objeto** (el puntero a la tabla): un `Shape` es `size` más el puntero, 2 palabras; un `Square`, 3;
- **una tabla por clase**, una palabra por método virtual (datos estáticos, compartidos por todos los objetos de la clase);
- un almacenamiento del puntero a la tabla en cada constructor (una instrucción por nivel de constructor).

Las clases **sin** funciones virtuales no tienen tabla ni puntero: solo pagas por lo que usas. Una clase que se usa como un tipo valor
pequeño (`Vec2`) no debería ser nunca virtual.

## Lo que cuesta una llamada virtual

`bench7.cpp` mide una llamada a través de cada mecanismo y después una pasada sobre ocho objetos mezclados:

La salida de abajo es la salida de todo [`bench7.cpp`](examples/ch07-virtual/bench7.cpp), que se lista aquí completo para que no quede nada sin ver:

<details>
<summary>El programa completo: <code>bench7.cpp</code></summary>

```cpp
// bench7.cpp: el coste de una llamada virtual, frente a una llamada directa, un puntero a función y un switch
#title "bench7"
#include "../ch05-language/show.hpp"
#include "../ch06-classes/cycles.hpp"

enum Count { N = 100, Things = 8 };

int base_cycles;

// ---- los mismos cuatro "tipos" de tres maneras --------------------------------------------
class Thing {
public:
    int x;
    Thing() : x(0) { }
    virtual ~Thing() { }
    virtual void update() { x += 1; }
    void direct() { x += 1; }                       // no virtual
};

class Fast : public Thing {
public:
    void update() override { x += 3; }
};

class Slow : public Thing {
public:
    void update() override { x += 2; }
};

// a la manera de tabla: una etiqueta de tipo y un switch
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

// a la manera de C: un puntero a función en los datos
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

// una pasada sobre Things objetos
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
    Thing *p = &t;                                  // un puntero a la base que apunta a un objeto base
    Thing *q = &f;                                  // un puntero a la base que apunta a un objeto derivado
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

(Ciclos por operación, con el bucle vacío restado. `x += 1` es el trabajo que se hace en todos los casos.)

| | ciclos |
|---|---|
| llamada a método no virtual `p->direct()` | 13 |
| llamada **virtual** a través de un puntero a la base `p->update()` | **17** |
| una llamada a través de un puntero a función guardado en los datos | 14 |
| un `switch` sobre una etiqueta de tipo dentro de una función | 22 |

- La indirección cuesta unos **cuatro ciclos** más que una llamada directa (17 frente a 13): cargar el puntero a la tabla, cargar la ranura, llamarla. Nada más.
- Una llamada virtual no es más lenta que la manera de C de hacer lo mismo, un puntero a función en cada objeto (14 más la carga extra que añade la vtable), y un
  switch **dentro de una función llamada** es más lento que ambos (22).
- Una pasada sobre ocho objetos mezclados: **245** ciclos con llamadas virtuales, 264 llamando a una función con switch, 245 con punteros a función, y **224** cuando el switch está
  escrito en línea en el cuerpo del bucle. Por objeto son de 28 a 33 ciclos en todos los casos: el despacho es una parte pequeña; lo que domina es que cada uno de ellos es una llamada a función (de unos 16 a 20 ciclos) que hace un poco de trabajo.
- La única manera de ganar a una llamada virtual es **no llamar en absoluto** (el switch en línea, que ahorra aquí cerca de un 8 %, a cambio de poner el código de todos los tipos en un mismo
  sitio).

Con 250.000 ciclos por fotograma, 200 entidades con un `update()` virtual y un `draw()` virtual cuestan unos 200 x 2 x 40 = 16.000 ciclos de despacho y sobrecoste
de llamada, el 6 % del fotograma, antes de cualquier trabajo real (consulta [el presupuesto de ciclos](09-game-loop-and-scenes.es.md#el-presupuesto-de-ciclos)). Es lo bastante barato como para que
elijas la jerarquía por razones de diseño, y midas antes de renunciar a ella.

## Una jerarquía de entidades

Este es el diseño que usarán los capítulos de Pong, Snake y el scroller: una clase base `Entity` que conoce su posición y cómo actualizarse y dibujarse, clases derivadas para cada
tipo, y un `World` que posee una lista de `Entity *` y no sabe nada más de ellas. El programa completo:

```cpp
// entities.cpp: una jerarquía de entidades: una clase base, update() y draw() virtuales
#title "entities"
#include "time.h"
#include "video.h"
#include "input.h"
#include "math.h"
#include "string.h"
#include "../ch06-classes/draw.hpp"
#include "../ch06-classes/vec2.hpp"

enum Limits { MaxEntities = 12, Size = 14 };

int sparks_freed = 0;                    // cuántas Sparks se destruyeron (a través de la clase base)

// ---- la clase base: lo que puede hacer cada cosa del mundo -------------------------
class Entity {
public:
    Vec2 pos;
    int color;

    Entity(float x, float y, int c) : pos(x, y), color(c) { }
    virtual ~Entity() { }

    virtual void update() = 0;                          // virtual pura: cada entidad debe decirlo
    virtual bool alive() const { return true; }         // virtual con un valor por defecto

    virtual void draw() const {                         // virtual con un valor por defecto: un cuadrado
        fill_rect((int)pos.x, (int)pos.y, Size, Size, color);
    }
};

// ---- el jugador: lee la cruceta -----------------------------------------------------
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

// ---- un caminante: patrulla a izquierda y derecha ------------------------------------------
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

// ---- un perseguidor: se acerca a una entidad objetivo, con los operadores de Vec2 ---------------
class Chaser : public Entity {
public:
    Chaser(float x, float y, Entity *t) : Entity(x, y, color_red), target(t) { }

    void update() override {
        pos += (target->pos - pos) * 0.02f;
    }

private:
    Entity *target;
};

// ---- un girador: sobrescribe draw() para verse distinto, y no está pensado para extenderse -------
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

// ---- una chispa: vive un rato y luego informa de que ha muerto ----------------------------------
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

// ---- el mundo: una lista de punteros a la clase base, y nada más que saber -------------------
class World {
public:
    World() : count(0) { }

    ~World() {
        for (int i = 0; i < count; i++) delete items[i];    // se ejecutan los destructores virtuales
    }

    void add(Entity *e) {
        if (count < MaxEntities) items[count++] = e;
    }

    void update() {
        for (int i = 0; i < count; i++) items[i]->update();
        for (int i = 0; i < count; i++) {                   // sustituye a las muertas
            if (!items[i]->alive()) {
                float x = items[i]->pos.x;
                delete items[i];                            // a través de un puntero a Entity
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

![entities.cpp: un jugador (blanco), dos caminantes (verdes), dos perseguidores (rojos), dos giradores (cian) y cinco chispas (amarillas)](images/ch07-entities.png)

En qué fijarse:

- `World::update()` y `World::draw()` llaman a `items[i]->update()` y a `items[i]->draw()`: **añadir un nuevo tipo de entidad no cambia nada de código en `World`**. Ese es
  el principio abierto/cerrado, y es la razón para usar funciones virtuales.
- `Spinner` sobrescribe `draw()` además de `update()`, para dibujar cuatro cuadraditos en órbita; los demás tipos heredan el cuadrado de la base. Es `final`: nada
  deriva de ella, y el compilador lo comprueba.
- `Spark` informa de que ha muerto con `alive()`, y `World::update()` **la borra a través de un `Entity *`** y pone una nueva en su lugar:
  `sparks freed` cuenta cuántos destructores se ejecutaron, lo cual solo funciona porque `~Entity()` es virtual.
- El jugador (el cuadrado blanco) se mueve con la cruceta: `entities.cpp` lee `gamepad_direction`. La imagen se tomó tras una entrada guionizada
  (`Right@40-80,Down@90-110`): los dos perseguidores se le han echado encima.
- `new` dentro de un bucle de juego es el punto débil de este ejemplo concreto. Reserva memoria una vez por cada chispa que muere; un juego real guardaría las entidades muertas en un
  **pool** y las reutilizaría, que es el tema del [capítulo 8](08-memory.es.md#pools-de-objetos).

## Errores habituales

- **Olvidar `virtual` en el destructor** de una clase base que se usa de forma polimórfica: `delete basePtr` ejecuta entonces solo el destructor de la base y pierde
  todo lo que poseía la clase derivada.
- **Rebanado (*slicing*)**: `Entity e = *player;` copia solo la parte de la base (y, como mostró el capítulo 6, copia palabras en bruto). Pasa y guarda los objetos polimórficos por puntero o referencia.
- **No hay RTTI**: no existe `typeid`, y `dynamic_cast` se acepta con un aviso pero es un cast normal que no comprueba nada. Si necesitas saber el tipo de un objeto, añade
  un método virtual (`virtual int kind() const`) y haz un switch sobre él, o guarda los tipos en listas separadas.
- **Una llamada virtual es tan segura como el puntero**: llamar a través de un `Entity *` colgante o sin inicializar salta a través de basura. Un array de punteros debe inicializarse (a
  `nullptr`, que en esta consola es `-1`, no 0: v32cxx escribe como `NULL` un `0` asignado a un puntero) antes de usarlo.
- **Un `vector<Entity>` que guarda objetos derivados** los rebana; `vector<Entity *>` funciona, pero sus elementos son memoria en bruto ([capítulo 16](16-containers-strings-and-generics.es.md)).

## Un switch o composición en su lugar

Las funciones virtuales son la herramienta adecuada cuando hay **una variedad abierta detrás de una interfaz** y el código que usa la interfaz no debería cambiar al añadir un tipo. Otras
dos herramientas son mejores en algunas situaciones, y las dos salen baratas aquí:

**Un `switch` sobre un tipo** (lo que la prueba de rendimiento llamaba "switch inline"). Elígelo cuando el conjunto de tipos es pequeño y fijo, y todos caben en una pantalla de código (un
estado de animación, los cuatro tipos de tile, un `GameState`). No tiene tabla, ni más palabras por objeto que la etiqueta, y el compilador puede enseñarte todos los tipos en un mismo sitio. Es la forma adecuada para
una *máquina de estados* ([capítulo 9](09-game-loop-and-scenes.es.md#escenas)) en la que los "tipos" son valores de una sola variable. Deja de escalar cuando cada caso empieza a tener sus propios datos.

**Composición**: una sola clase con pequeños objetos de comportamiento que puede usar o no, en lugar de una clase por cada combinación. El programa
[`composition.cpp`](examples/ch07-virtual/composition.cpp) construye un caminante, un perseguidor y un caminante que además persigue (un objeto que en una jerarquía necesitaría una tercera clase,
o herencia múltiple) a partir de un único `Entity` con una parte `Patrol` y otra `Homing`:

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

La salida de abajo es la salida de todo [`composition.cpp`](examples/ch07-virtual/composition.cpp), que se lista aquí completo para que no quede nada sin ver:

<details>
<summary>El programa completo: <code>composition.cpp</code></summary>

```cpp
// composition.cpp: la misma variedad sin funciones virtuales: una clase, comportamientos opcionales
#title "composition"
#include "../ch05-language/show.hpp"
#include "../ch06-classes/vec2.hpp"

// los comportamientos son pequeños tipos valor con un update(); una entidad tiene los que quiere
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

    Entity both;                         // un caminante que además persigue: no hace falta una clase nueva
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

No hay tabla ni puntero; un comportamiento que no se usa cuesta la comprobación de un indicador. El precio es que la entidad lleva los datos de todos los comportamientos que podría tener (un `Patrol` son tres floats
que la mayoría de las entidades no usa), y las combinaciones se limitan a las que conoce `Entity::update`. En juegos con docenas de tipos de entidad, la respuesta habitual es una mezcla: una **jerarquía
pequeña** para lo que de verdad difiere (cómo se dibuja, cómo se controla) y **composición** para lo que tiene (un `Health`, un `Weapon`, un `Sprite`).

Una regla práctica:

| Situación | Usa |
|---|---|
| tipos abiertos, una interfaz, quien llama no debe cambiar | funciones virtuales |
| un puñado de tipos o estados fijos | `switch` sobre un enum |
| combinaciones de capacidades independientes | composición (objetos miembro) |
| tipos valor diminutos, usados en bucles críticos | nada de lo anterior: clases normales no virtuales |

## Resumen

- La herencia simple es gratis; `virtual` cuesta una palabra por objeto, una tabla por clase y unos **4 ciclos** por llamada más que una llamada directa.
- Marca las versiones sobrescritas con `override` (y las hojas con `final`); da a toda base polimórfica un **destructor virtual** (escríbelo como `~Derived()`, sin `override`).
- El C generado es un struct de punteros a función por clase y un puntero en cada objeto, asignado por los constructores: léelo con `-vv`.
- Una llamada virtual no es más lenta que las alternativas de C (punteros a función, switch dentro de una función); un switch en línea es lo único más rápido.
- Guarda los objetos polimórficos por puntero, nunca por valor; no hay RTTI, así que añade un `kind()` si necesitas preguntar.
- Recurre a un `switch` para unos pocos tipos fijos, y a la composición para capacidades independientes.

Siguiente: [capítulo 8](08-memory.es.md): dónde viven los objetos, `new` y `delete`, los asignadores, y los pools para que nada de esto reserve memoria mientras el juego se ejecuta.

---

← [6. Clases y objetos](06-classes-and-objects.es.md) · [Índice](README.es.md) · [8. Memoria](08-memory.es.md) →
