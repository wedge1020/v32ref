[English](06-classes-and-objects.md) | **Español** | [Français](06-classes-and-objects.fr.md)

# 6. Clases y objetos

Una clase es la unidad de diseño en un juego con v32cxx: un `Vec2` que se suma como un número, un `Health` que no puede
ser negativo, un `Tint` que devuelve el color de la GPU a su estado, un *pool* de `Bullet`. Este capítulo construye esas piezas y
muestra lo que cuesta cada una: **encapsulación**, **constructores y destructores** (y el idioma que hacen posible,
RAII), **tipos valor con sobrecarga de operadores**, **operadores de conversión**, y qué escribir donde C++
usaría **miembros `static`** (que v32cxx no tiene). Cada afirmación sobre el código generado está
comprobada con `-vv`, y cada coste es una cuenta de ciclos medida en v32sim.

Necesitas el [capítulo 5](05-cpp-on-vircon32.es.md) (referencias, sobrecarga, el coste de una llamada). Los programas están en
[`examples/ch06-classes/`](examples/ch06-classes/README.es.md); compílalos como en el capítulo 5, con
`v32c++ -o obj/NAME.c NAME.cpp && ./Make.sh` (`copying.cpp` tiene parámetros que nada lee: añádele `--silence-unused-args`).

## Contenido

- [Clases para juegos](#clases-para-juegos)
- [Constructores y destructores](#constructores-y-destructores)
- [RAII: guardas para el estado](#raii-guardas-para-el-estado)
- [Copiar](#copiar)
- [Tipos valor y operadores](#tipos-valor-y-operadores)
- [Operadores de conversión](#operadores-de-conversión)
- [El coste de this](#el-coste-de-this)
- [Miembros estáticos](#miembros-estáticos)
- [Resumen](#resumen)

## Clases para juegos

`class` y `struct` son lo mismo con un acceso por defecto distinto (`private` para una clase,
`public` para un struct). v32cxx **hace cumplir** el control de acceso (`public`, `protected`, `private`), también
a través de la herencia, y las funciones y clases `friend` funcionan. La razón para usarlo es la de siempre: una clase
mantiene cierto un *invariante* se comporte como se comporte el resto del juego.

```cpp
// encapsulation.cpp: datos privados, un invariante de clase, métodos const, friend
#title "encapsulation"
#include "../ch05-language/show.hpp"

// Health mantiene 0 <= current <= maximum, hagan lo que hagan quienes la llaman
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

    int  value() const   { return current; }       // const: promete no cambiar *this
    bool dead() const    { return current == 0; }
    int  percent() const { return current * 100 / maximum; }

private:
    int maximum;
    int current;

    friend void debug_set(Health &h, int value);   // una función friend puede tocar la parte privada
};

void debug_set(Health &h, int value) {
    h.current = value;
}

int main() {
    Health hp(50);
    hp.damage(80);                       // limitado a 0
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

Si cualquier otro código toca la parte privada, el transpilador se detiene (este es el mensaje real para
`hp.current = 999;`):

```text
semantic error at priv.cpp:10: 'current' is a private member of class 'Health' and cannot be accessed here
```

Los métodos marcados `const` (`value() const`) prometen no cambiar el objeto; v32cxx los acepta y los emite, pero no
hace cumplir la promesa (capítulo 5). Los datos y métodos definidos dentro del cuerpo de la clase se escriben en el sitio en
el código fuente y son funciones normales en el C generado: **no hay expansión en línea**, así que un *getter* cuesta una llamada
(mira [El coste de this](#el-coste-de-this)). Para un bucle caliente, lee el miembro directamente, hazlo `public`, o mantén
el trabajo dentro de la clase.

En memoria, un objeto de una clase son solo sus miembros, uno detrás de otro, una palabra cada uno (dos `int` son dos palabras), más
**una palabra extra** al principio si la clase tiene funciones virtuales ([capítulo 7](07-inheritance-and-virtual.es.md)). No hay
ningún otro gasto: `sizeof(Health)` es 2.

## Constructores y destructores

Un **constructor** se ejecuta cuando se construye un objeto y un **destructor** cuando desaparece, y v32cxx inserta las dos
llamadas por ti, en el orden de C++. Admite constructores sobrecargados, argumentos por defecto, listas de inicialización de
miembros (`: x(px), y(py)`, ejecutadas en el orden de *declaración*, como exige C++), valores por defecto de los miembros dentro de la clase
(`int lives = 3;`), inicializadores de la clase base (`: Base(args)`), y destructores que se encadenan con los de los miembros y las bases.

Dónde se llama al destructor es lo que hace que el idioma funcione. El programa `raii.cpp` registra cada construcción y
destrucción:

```cpp
// raii.cpp: cuándo se ejecutan los constructores y destructores: ámbitos, bucles, retornos anticipados, ámbito de archivo
#title "raii"
#include "../ch05-language/show.hpp"

// registra su propia construcción y destrucción
class Tracer {
public:
    Tracer(const char *n) : name(n) {
        show::add("  ctor ", name);
    }

    ~Tracer() {
        show::add("  dtor ", name);
        if (name[0] == 'g') show::draw_once();      // el último objeto: muestra las líneas finales
    }

private:
    const char *name;
};

Tracer global("global");               // ámbito de archivo: se construye al principio de main

// un retorno anticipado ejecuta los destructores de todo lo declarado hasta ese momento
int early(int x) {
    Tracer in_function("in_function");
    if (x > 0) {
        Tracer in_branch("in_branch");
        return x;                      // aquí se destruyen in_branch y luego in_function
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
        Tracer each("each");           // se construye y se destruye en cada pasada
    }
    early(1);
    show::add("main ends");
    show::frames(60);
    return 0;                          // después de esto se destruyen outer y luego global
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

Lee el registro junto al código fuente:

- el objeto de **ámbito de archivo** `global` se construye primero, al mismo principio de `main`, antes de la línea "main starts";
- los objetos de un bloque se destruyen en la llave de cierre, **el último construido primero** (`second`, luego `first`);
- el objeto del cuerpo de un bucle se construye y se destruye en cada pasada;
- un `return` anticipado destruye todo lo construido hasta entonces en la función (`in_branch`, luego `in_function`);
- cuando termina `main`, se van sus locales (`outer`) y luego los objetos de ámbito de archivo (`global`), el último construido primero.

Lo mismo en el C generado. Este es `lowering.cpp`, una `Door` con un constructor y un destructor, una global
y una función con dos `return`:

```cpp
// lowering.cpp: una clase pequeña, para leer en qué la convierte v32c++ (v32c++ -vv)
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

Door entrance(1);                       // ámbito de archivo

int check(int x) {
    Door d(0);
    if (x > 0) return d.is_open();      // el destructor se ejecuta aquí ...
    d.toggle();
    return d.is_open();                 // ... y aquí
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

(Abajo se omiten los comentarios de `-vv`.) Un constructor y un destructor son funciones normales con `this` como
primer parámetro explícito, y un método es igual:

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

`check()` muestra dónde están las llamadas al destructor: antes de **cada** `return`, con el valor devuelto calculado
primero:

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

y `main` muestra `new`, `delete` y el objeto de ámbito de archivo:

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

Tres consecuencias a tener en cuenta al diseñar:

1. **La destrucción es determinista y local.** No hay recolector de basura (a menos que pidas uno,
   [capítulo 8](08-memory.es.md#asignadores)). Un recurso liberado en un destructor se libera en cada camino de salida del
   ámbito, sin `goto cleanup`. `break`, `continue` y `goto` fuera de un ámbito también destruyen sus objetos.
2. **Los objetos de ámbito de archivo se construyen cuando empieza `main` y se destruyen cuando termina.** El `main` de un juego normalmente termina
   con `while (true)`, así que esos destructores **nunca se ejecutan**; solo importan para un programa que retorna de `main`
   (o llama a `exit`). No pongas nada esencial en el destructor de un objeto global. Los objetos *dentro* de un
   espacio de nombres se construyen y se destruyen igual. Un programa sin `main` no construye ninguno.
3. **El orden es el orden de construcción, no el orden de definición entre archivos**: dentro de un archivo es el orden del código fuente; no
   puedes contar con que el constructor de una global se haya ejecutado cuando se ejecuta el de otra, así que mantén sencillos los constructores
   de las globales (asigna campos; no llames a otras globales).

## RAII: guardas para el estado

*Resource Acquisition Is Initialization* (la adquisición de recursos es inicialización): ata "preparar algo" a un constructor y "deshacerlo" al destructor, y toda
una clase de fallos (olvidar deshacer algo, en uno de varios caminos de salida) desaparece. Vircon32 tiene dos tipos de
estado que encajan exactamente con esto.

**El estado de la GPU** es global: el color de multiplicación, la textura seleccionada, el modo de mezcla. El código que lo cambia y se olvida de
restaurarlo tiñe todo lo que se dibuja después. `Tint` ([`draw.hpp`](examples/ch06-classes/draw.hpp)) es el
idioma entero en seis líneas:

```cpp
// el color de multiplicación de la GPU es estado global: esta clase lo fija y siempre lo restaura
class Tint {
public:
    Tint(int color) { set_multiply_color(color); }
    ~Tint()         { set_multiply_color(color_white); }
};
```

y su uso en `vec2_demo.cpp`:

```cpp
            Tint tint(color_yellow);            // se restaura en la llave de cierre
            print_at(16, 12, "Vec2 + operators: six balls, gravity 0.05");
        }
        print_at(16, 28, "this line is white again");
```

El primer `print_at` sale amarillo; el segundo, después de la llave de cierre, vuelve a ser blanco (`vec2_demo.cpp` los dibuja
en la parte superior de la imagen en [la sección siguiente](#tipos-valor-y-operadores)).

**La medición** es el otro. `CycleMeter` ([`cycles.hpp`](examples/ch06-classes/cycles.hpp)) lee el contador de ciclos de la consola
cuando se construye y guarda la diferencia cuando se destruye; todas las pruebas de rendimiento de este tutorial lo usan:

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

Fíjate en el **miembro referencia** `int &out`, ligado en la lista de inicialización: el destructor escribe la respuesta en la variable de quien llama.
El mismo patrón sirve para la selección de una textura, la selección de un mando, una sesión abierta con la tarjeta de memoria, la reserva de
un canal: el estado en dos pasos del SDK, "selecciona X, haz Y", es justo para lo que se inventó RAII (las cabeceras opcionales
de envoltorio `<v32/...>` del proyecto v32cxx ofrecen `TextureScope`, `GamepadScope` y compañía con el mismo patrón).

## Copiar

Un objeto de una clase se copia como lo copia C++ **cuando la clase declara un constructor de copia**: `T c = a;`, una clase pasada **por valor** y `return local;` lo llaman todos. Una clase sin él se copia como memoria en bruto (sus palabras), que es exactamente lo correcto para un tipo valor. El programa `copying.cpp` cuenta qué formas llaman a qué; su `main` es:

```cpp
int main() {
    {
        Counted a(1);                       // constructor
        Counted b(a);                       // inicialización directa: se ejecuta el constructor de copia
        Counted c = a;                      // inicialización por copia: se ejecuta el constructor de copia
        c = a;                              // asignación: se ejecuta operator=
        by_value(a);                        // el argumento se copia en un temporal: se ejecuta el constructor de copia
        by_reference(a);                    // no se copia nada
        Counted d = make(5);                // make() copia su local en el resultado; d se lo queda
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

- `Counted b(a);` y `Counted c = a;` ejecutan el constructor de copia (cuentas 1 y 2);
- pasar `a` por valor lo ejecuta hacia un temporal (3), y `return t;` en `make()` lo ejecuta hacia el valor devuelto (4); `Counted d = make(5)` simplemente se queda con el objeto devuelto;
- `c = a;` ejecuta tu `operator=`;
- cada objeto ejecuta su destructor cuando sale de su ámbito, incluido el temporal de la llamada por valor: la local `t` de `make` (1 dentro del bloque), y luego `d`, el temporal, `c`, `b` y `a` cuando termina el bloque (6 en total). Los constructores que cuentan son las dos llamadas a `Counted(int)` (`a` y `t`).

(En la versión 20261128, una copia que no era una inicialización directa copiaba palabras en bruto y nunca ejecutaba el constructor de copia, lo que dejaba 5 destructores frente a 1 constructor de copia.) Con un constructor de copia que haga lo correcto (una copia profunda, un contador de referencias), copiar una clase que posee algo es seguro, y cuesta lo que cabría esperar: una llamada por copia, y un temporal por cada argumento por valor. Sin él, la regla se mantiene: **una clase con un destructor que libera algo no debe copiarse por valor.** Pásala por referencia o por puntero, mantenla en un solo sitio, y dale un nombre a la "copia" cuando necesites una (`clone()`). Los tipos valor simples (`Vec2`, `Fixed`, un struct `Score`) no tienen nada que liberar, así que la copia en bruto es exactamente lo correcto para ellos, y eso es lo que los hace baratos de usar. Por eso también `std::string` guarda sus caracteres dentro del objeto, y `std::vector` se niega a ser copiado: de lo contrario, ambos compartirían un mismo búfer.

## Tipos valor y operadores

Un **tipo valor** es una clase pequeña que tratas como un número: sin montón, se copia libremente, con operadores para las matemáticas.
Es la razón por la que la sobrecarga de operadores se gana su sitio en un juego: `pos += vel * dt` se lee como la física.
v32cxx admite los operadores aritméticos, de comparación y de asignación compuesta, los unarios `-`, `!`, `~`, `[]`, `()`, `++`/`--` prefijos y
postfijos, `=`, `<<`/`>>` y el resto, como miembros o como funciones libres, además de `&&`/`||`/`,` (sin
cortocircuito: se evalúan los dos lados, como en C++ cuando están sobrecargados). El `&` unario no se puede sobrecargar.

Un vector 2D:

```cpp
// vec2.hpp: un vector 2D como tipo valor: se copia libremente, sin montón, con operadores para las matemáticas
//
//   Vec2 a(1.0f, 2.0f);
//   Vec2 b = a + Vec2(3.0f, 4.0f) * 0.5f;
//   a += b;
//
// Coste: dos palabras por objeto. Un operador es una llamada a función normal (mira el capítulo 6),
// y uno que devuelve un Vec2 lo devuelve a través de un puntero oculto.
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

y un programa que lo usa: seis pelotas, cada una con una posición y una velocidad `Vec2`, movidas con `+=` y dibujadas como rectángulos:

```cpp
// vec2_demo.cpp: pelotas que rebotan, movidas con los operadores de Vec2
#title "vec2_demo"
#include "time.h"
#include "video.h"
#include "draw.hpp"
#include "vec2.hpp"

enum Sizes { BallCount = 6, BallSize = 16 };

// una pelota: una posición y una velocidad (tipos valor) más un color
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
            Tint tint(color_yellow);            // se restaura en la llave de cierre
            print_at(16, 12, "Vec2 + operators: six balls, gravity 0.05");
        }
        print_at(16, 28, "this line is white again");
        end_frame();
    }
    return 0;
}
```

![vec2_demo.cpp: seis pelotas y un rótulo amarillo](images/ch06-vec2.png)

Cosas que ver en él: un **array de objetos de ámbito de archivo** con argumentos de constructor (`Ball balls[BallCount] = { Ball(...), ... }`, cada
elemento construido en el sitio al principio de `main`); `balls[i].vel += gravity` es `Vec2 += Vec2`; una clase que contiene dos miembros `Vec2`
los construye en su lista de inicialización (`pos(x, y), vel(vx, vy)`).

Un operador es una función normal, y **uno que devuelve un objeto lo devuelve a través de un puntero oculto**, porque el C de Vircon32 no puede
devolver más de una palabra. Esto es en lo que se convierte `c = a + b` (de `bench6.cpp`):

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

y en el lugar de la llamada:

```c
    Vec2__op_add__Vec2_ref((&a), (&c), (&b));       // c = a + b: el resultado va directamente a c
```

`operator+` construye un `Vec2` local con el constructor (una llamada), lo copia en el resultado (una copia palabra a palabra) y retorna. Así que `a + b` cuesta
una llamada al operador, una llamada al constructor y dos copias de palabras. `bench6.cpp` lo mide:

La salida de abajo es la salida de todo [`bench6.cpp`](examples/ch06-classes/bench6.cpp), que se muestra aquí completo para que no quede nada sin ver:

<details>
<summary>El programa completo: <code>bench6.cpp</code></summary>

```cpp
// bench6.cpp: lo que cuestan Vec2 y sus operadores en ciclos de CPU, frente a las mismas cuentas a mano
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

// la misma aritmética como funciones libres sobre floats normales
float add_x(float ax, float bx)          { return ax + bx; }
void  add_into(float &ax, float &ay, float bx, float by) { ax += bx; ay += by; }

// un método que no toca ningún miembro, y uno que toca dos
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

Cómo leer la tabla (ciclos por operación, restado el bucle vacío):

| | ciclos |
|---|---|
| las cuentas a mano, dos sumas float | 8 |
| `c = a + b` (`Vec2::operator+`) | 48 |
| `a += b` (`operator+=`, sin temporal) | 34 |
| `a.dot(b)` | 35 |
| construir un `Vec2` con `Vec2 v(1, 2)` / `Vec2 v;` y guardarlo en una global | 24 / 20 |

Así que una expresión cargada de operadores cuesta **cinco o seis veces** lo que la misma aritmética sobre floats normales, y un
`a + b * 0.5f - a` encadenado hace tres llamadas y tres temporales. Con 250.000 ciclos por fotograma, eso es barato cuando se ejecuta unos
cientos de veces (200 entidades x 150 ciclos = 30.000, el 12 % de un fotograma) y ruinoso por tile o por píxel. Las reglas prácticas:

- Usa tipos valor y operadores para la lógica **por entidad** y por fotograma, donde hacen que el código sea corto y evidentemente correcto.
- Prefiere las formas compuestas (`+=`, `*=`): actualizan en el sitio sin temporal.
- En un bucle interno que se ejecuta miles de veces, baja a floats en variables locales, o añade una función miembro que haga
  todo el trabajo (`void Vec2::add_scaled(const Vec2 &o, float k)`) en una sola llamada.
- Pasa los tipos valor por `const &` cuando ocupen más de una palabra (un `Vec2` ocupa dos).

## Operadores de conversión

Una clase puede decir cómo se convierte en otro tipo. `Fixed` es un número en coma fija 24.8 (el valor multiplicado por 256, guardado en un
`int`); sus **constructores de conversión** lo construyen a partir de un `int` o un `float`, y sus **operadores de conversión** lo convierten de vuelta:

```cpp
// fixed.hpp: Fixed, un número en coma fija 24.8, como tipo valor con operadores y conversiones
//
//   Fixed speed(2);                 // a partir de un int (un constructor de conversión)
//   Fixed x = 100;                  // lo mismo, en una inicialización
//   x += speed * Fixed(0.5f);       // Fixed * Fixed, a partir de un float
//   int pixel = x;                  // operador de conversión: trunca a un int
//   float f = x;                    // operador de conversión: a un float
//
// El valor es `raw`, el número multiplicado por 256. Los enteros se suman y se restan de forma exacta y
// se comportan igual en todas las máquinas, que es la única razón para preferir esto a float
// (el float de la consola es una instrucción de hardware y es más rápido: mira bench6.cpp).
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

Dónde se usa cada conversión:

```cpp
// fixed_demo.cpp: Fixed en uso, y sus operadores de conversión
#title "fixed_demo"
#include "../ch05-language/show.hpp"
#include "fixed.hpp"

// recibe un int: un Fixed se convierte a él mediante operator int()
int to_pixels(int v) { return v; }

int main() {
    Fixed x = 100;                       // constructor de conversión a partir de int
    Fixed speed(0.75f);                  // ... y a partir de float
    for (int frame = 0; frame < 10; frame++)
        x += speed;                      // diez fotogramas de movimiento

    show::add("x after 10 frames (as int):   ", (int)x);
    show::add("x after 10 frames (as float): ", (float)x);
    show::add("x.raw: ", x.raw);

    int pixel = x;                       // operator int() en una inicialización
    show::add("int pixel = x:                ", pixel);
    show::add("to_pixels(x):                 ", to_pixels(x));

    float half = x * Fixed(0.5f);        // Fixed * Fixed, y luego operator float()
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

`int pixel = x;` llama a `operator int()`; `to_pixels(x)` convierte al tipo del parámetro; `Fixed x = 100;` y `Fixed limit = 107;` llaman
al constructor de conversión. v32cxx aplica las conversiones en inicializaciones, asignaciones, retornos, condiciones (`if (handle)`),
argumentos (también al elegir entre sobrecargas), aritmética y comparaciones, índices y conversiones explícitas; con varios candidatos
y ninguno exacto, informa de una ambigüedad en lugar de adivinar.

Pero hay que ser sincero sobre cuándo usarlo. El `float` de la consola es un tipo de **hardware**, y `Fixed` es software sobre
enteros: en `bench6.cpp`, `xc = xa * xb` con floats cuesta **4** ciclos y `fc = fa * fb` con `Fixed` cuesta **41**; las sumas son 4
frente a 40. Aquí no uses coma fija por velocidad (la razón habitual en otras máquinas). Úsala cuando necesites resultados que
sean **idénticos bit a bit** (repeticiones, juego en *lock-step*), pasos enteros exactos (una posición que debe caer en un píxel) o una API
solo de enteros. En otro caso, un miembro `float` es más rápido y más claro. La gracia de `Fixed` en este capítulo es la forma del
idioma: una clase diminuta con un constructor de conversión, un operador de conversión y los operadores aritméticos, que puedes
reutilizar para cualquier unidad (`Meters`, `Frames`, `Angle`) para que no se mezclen.

> [!NOTE]
> Marca como `explicit` los constructores de un solo argumento cuando **no** quieras que conviertan sin avisar (`explicit Frames(int n)`):
> v32cxx acepta la palabra clave. Los operadores de conversión (`operator bool()`, `operator int()`) funcionan sin ella; una conversión a `bool` es lo que hace que
> `if (handle)` y `!handle` se lean bien en una clase manejador.

## El coste de this

Cada método tiene un primer parámetro oculto, `this`, y cuesta lo que cuesta cualquier parámetro: se apila en la llamada y
se lee para llegar a un miembro (`this->x`). Las cifras de tres métodos diminutos y de una función libre que hace el mismo trabajo:

| | ciclos |
|---|---|
| `probe.nothing()` (devuelve 7; no toca ningún miembro) | 16 |
| `probe.sum()` (suma dos miembros) | 24 |
| `plain_sum(&probe)` (una función libre, un parámetro puntero) | 24 |

Un método *es* una función libre con un primer parámetro puntero (eso es literalmente lo que es el C generado), así que no hay
penalización por escribirla como método ni ganancia por evitarlo. Lo que cuesta es la propia llamada (unos 16 ciclos como mínimo)
y, en los métodos que acceden a través de `this` repetidamente, las cargas extra. Pon el trabajo en la clase para que una llamada haga mucho,
en lugar de muchos métodos de acceso de una línea llamados desde un bucle.

La misma medición para el constructor muestra el precio de construir un objeto pequeño: construir un `Vec2` y guardarlo en una global cuesta **20** con el constructor por defecto y 24 con el de dos argumentos, cada uno una llamada.
Declarar un vector temporal en un bucle interno no es gratis como lo es en una CPU de escritorio.

## Miembros estáticos

C++ pone los datos y las funciones de cada clase en miembros `static`. **v32cxx no admite miembros de clase `static`**
(el error dice `static class members are not supported: use a variable or a function at file scope`, y sugiere un espacio de nombres; el README lo incluye en "Known limitations"), así que la pregunta pasa a ser qué escribir en su lugar. Hay
cuatro sustitutos corrientes, y `statics.cpp` los usa todos:

```cpp
// statics.cpp: qué escribir donde C++ usaría miembros de clase `static` (v32cxx no tiene)
#title "statics"
#include "../ch05-language/show.hpp"

// 1. "datos estáticos": una única copia para toda la clase va en un espacio de nombres propio
namespace bullet_stats {
    int alive = 0;
    int fired = 0;
    enum Limits { MaxAlive = 4 };      // una constante de clase es una constante de enum
}

// 2. "función estática": una función libre en el mismo espacio de nombres
namespace bullet_stats {
    int next_id() {
        static int id = 100;           // un static local de función funciona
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

// 3. un "constructor con nombre": una función libre que construye el objeto como tú quieras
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

| C++ diría | escribe |
|---|---|
| `static int count;` en la clase | una variable en un espacio de nombres con el nombre de la clase (`bullet_stats::alive`) |
| `static const int Max = 8;` | una constante de enum en ese espacio de nombres (`MaxAlive`) o `#define` |
| `static int next_id();` | una función libre en el mismo espacio de nombres |
| una función con estado persistente | un `static` local de función (v32cxx lo mueve al ámbito de archivo con un nombre único) |
| un "constructor con nombre" / fábrica (`static Bullet *spawn()`) | una función libre que devuelve el objeto (`spawn_bullet()`) |

Tanto un `static` local de función como un `static` de ámbito de archivo funcionan, así que puedes mantener un contador privado para un archivo. Un espacio de nombres hace el papel del
"lado estático" de la clase y no cuesta nada; además mantiene en un mismo sitio el estado de la clase y las funciones que lo leen, que
es al fin y al cabo la razón de ser de los estáticos. Lo único que pierdes es el acceso privado a las interioridades de la clase desde el lado estático; dale las
funciones públicas que necesite, o declárala `friend`.

## Resumen

- Una clase son las palabras de sus miembros (más una palabra para el puntero a la vtable cuando tiene funciones virtuales). `private`/`protected`/`public` y
  `friend` se hacen cumplir.
- Los constructores y destructores son funciones normales que se llaman por ti: en la declaración, y en **cada** salida de ámbito (llave, `return`, `break`,
  `continue`, `goto`). Los objetos de ámbito de archivo se construyen al principio de `main` y solo se destruyen si `main` retorna.
- Usa RAII para el estado que hay que restaurar: el color de la GPU, la selección de textura, las mediciones, las reservas.
- Las copias ejecutan tu constructor de copia cuando lo declaras (`T c = a;`, argumentos por valor, `return local;`); sin él son copias de palabras en bruto, así que no copies objetos que poseen algo a menos que hayas escrito la copia. Los tipos valor son justamente los que se pueden copiar.
- Los operadores son llamadas con punteros de resultado ocultos: entre 5 y 6 veces el coste de la aritmética float normal; las formas compuestas son más baratas; estupendos
  por entidad, inadecuados por píxel. `float` es más rápido que un `Fixed` por software.
- No hay miembros `static`: usa un espacio de nombres, constantes de enum, funciones libres y statics locales de función.

Siguiente: el [capítulo 7](07-inheritance-and-virtual.es.md) añade la herencia y las funciones virtuales: una jerarquía de entidades, las vtables, y lo que cuesta una llamada virtual.

---

← [5. C++ en Vircon32](05-cpp-on-vircon32.es.md) · [Índice](README.es.md) · [7. Herencia y funciones virtuales](07-inheritance-and-virtual.es.md) →
