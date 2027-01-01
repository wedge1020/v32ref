[English](05-cpp-on-vircon32.md) | **Español** | [Français](05-cpp-on-vircon32.fr.md)

# 5. C++ en Vircon32

Los cuatro primeros capítulos pusieron un programa en marcha. Este trata del **lenguaje** en el que lo
escribes: el C++ que acepta v32cxx, en qué se convierte cada construcción en el C que finalmente ve el
compilador de Vircon32, lo que cuesta en una máquina en la que cada valor es una palabra de 32 bits, y dónde
están los límites. Los capítulos [6](06-classes-and-objects.es.md), [7](07-inheritance-and-virtual.es.md) y
[8](08-memory.es.md) tratan después a fondo la mitad orientada a objetos (clases, funciones virtuales, memoria);
este capítulo cubre todo lo que las rodea.

Necesitas una cadena de herramientas que funcione ([capítulo 2](02-installing.es.md)) y los pasos de compilación
de los [capítulos 3](03-hello-world.es.md) y [4](04-the-build-pipeline.es.md). Los programas están en
[`examples/ch05-language/`](examples/ch05-language/README.es.md). La mayoría muestran sus resultados como líneas de texto
con la pequeña utilidad `show.hpp` (para que una captura de pantalla sea toda la salida), y cada número de este
capítulo es salida real de `v32sim`.

## Contenido

- [Cómo leer los ejemplos](#cómo-leer-los-ejemplos)
- [Los tipos y la máquina de palabras](#los-tipos-y-la-máquina-de-palabras)
- [Referencias](#referencias)
- [Sobrecarga](#sobrecarga)
- [Espacios de nombres](#espacios-de-nombres)
- [const y friends](#const-y-friends)
- [Cadenas y arrays](#cadenas-y-arrays)
- [En qué se traduce](#en-qué-se-traduce)
- [Lo que cuesta](#lo-que-cuesta)
- [Las particularidades que gestiona el transpilador](#las-particularidades-que-gestiona-el-transpilador)
- [C y C++ juntos](#c-y-c-juntos)
- [Lo que no hay](#lo-que-no-hay)
- [Resumen](#resumen)

## Cómo leer los ejemplos

Todos los ejemplos se compilan igual (consulta el [capítulo 4](04-the-build-pipeline.es.md)):

```sh
$ cd examples/ch05-language
$ v32c++ -o obj/refs.c refs.cpp
$ ./Make.sh                  # compilar, ensamblar, empaquetar: bin/refs.v32
$ v32sim -B StandardBios.v32 bin/refs.v32     # o cualquier emulador de Vircon32
```

La serie describe **v32cxx `20270101-release`**. El compilador de C de Vircon32 avisa de cada parámetro que una función nunca usa (y se detiene tras diez avisos). El `this` oculto de un método de C++ que no toca ningún miembro cuenta, pero v32c++ silencia ese por sí mismo (el método empieza con un `this;` suelto), así que los programas no necesitan ninguna opción para ello. Un parámetro **tuyo** que nada lee sigue generando el aviso, y también los parámetros de algunos métodos de `std::string` (`reserve(n)` ignora `n`): ahí la opción `--silence-unused-args` hace que el transpilador acalle el aviso (cuesta un poco de código, mira `docs/VIRCON32_QUIRKS.md` #30 en el proyecto v32cxx). Los comandos de abajo la usan solo donde hace falta, y la opción queda registrada en el `Make.sh` generado, así que `./Make.sh` no necesita argumentos.

Cada programa empieza con `#title "..."` (consulta el [capítulo 4](04-the-build-pipeline.es.md#las-directivas-de-cartucho)),
incluye las cabeceras del SDK que usa con `#include "video.h"` (la cabecera de C normal, que pasa tal cual), y
a veces `show.hpp`, una "consola de texto" de treinta líneas que puedes leer entera:

```cpp
// show.hpp: una pequeña "consola de texto" para los ejemplos de los capítulos 5 a 8.
//
// Los programas llaman a show::add() para ir construyendo hasta 20 líneas de texto (una etiqueta y,
// opcionalmente, un int o un float; show::add_hex() escribe un número en hexadecimal), y luego
// show::forever() las dibuja en cada fotograma. Las líneas son palabras normales en la global show::text,
// así que también pueden leerse al terminar una ejecución con `v32sim --dump=1200@show__text`.
#pragma once
#include "video.h"
#include "time.h"
#include "string.h"

namespace show {
    enum Limits { MaxLines = 20, Width = 60 };

    char text[MaxLines * Width];
    int lines = 0;

    // la siguiente línea libre, vaciada
    char *slot() {
        char *p = &text[lines * Width];
        p[0] = 0;
        return p;
    }

    void add(const char *label) {
        strcpy(slot(), label);
        lines++;
    }

    void add(const char *label, int value) {
        char *p = slot();
        char number[16];
        strcpy(p, label);
        itoa(value, number, 10);
        strcat(p, number);
        lines++;
    }

    void add(const char *label, float value) {
        char *p = slot();
        char number[24];
        strcpy(p, label);
        ftoa(value, number);
        strcat(p, number);
        lines++;
    }

    void add_hex(const char *label, int value) {
        char *p = slot();
        char number[16];
        strcpy(p, label);
        itoa(value, number, 16);
        strcat(p, number);
        lines++;
    }

    // etiqueta y texto
    void add(const char *label, const char *word) {
        char *p = slot();
        strcpy(p, label);
        strcat(p, (char *)word);
        lines++;
    }

    // dibuja las líneas una vez y termina el fotograma
    void draw_once() {
        clear_screen(make_color_rgb(20, 24, 40));
        for (int i = 0; i < lines; i++)
            print_at(16, 12 + 16 * i, &text[i * Width]);
        end_frame();
    }

    // dibuja durante un número de fotogramas
    void frames(int count) {
        for (int i = 0; i < count; i++) draw_once();
    }

    // dibuja las líneas, fotograma tras fotograma (nunca retorna)
    void forever() {
        while (true) draw_once();
    }
}
```

`show::add("label", value)` es en sí mismo un ejemplo de las secciones siguientes: un espacio de nombres, y
tres funciones sobrecargadas con el mismo nombre.

## Los tipos y la máquina de palabras

Vircon32 es una **máquina de palabras**: la memoria se direcciona en palabras de 32 bits, no en bytes, y cada
escalar ocupa exactamente una palabra. v32cxx hace corresponder los tipos de C++ con eso:

| C++ | en Vircon32 | notas |
|---|---|---|
| `int`, `short`, `long`, `unsigned`, `signed` | un entero con signo de 32 bits | `unsigned` se acepta con un aviso; `<`, `>`, `/`, `%` y `>>` sobre él se hacen como operaciones sin signo |
| `char`, `bool` | una palabra entera | un `char` **no** da la vuelta en 255 |
| `float`, `double`, `long double` | un float de 32 bits | hay un solo tipo de coma flotante |
| punteros, referencias | una palabra | una dirección en palabras |
| `enum`, `enum class` | una palabra | |
| `sizeof(x)` | **palabras**, no bytes | `sizeof(int)` es 1 |
| `NULL` / `nullptr` | `-1` | el `NULL` del SDK es -1 (no 0) con el compilador oficial; con `v32cc --target-compat=v32cxx` es 0 ([capítulo 18](18-advanced-features.es.md#el-backend-v32cc)) |

Las consecuencias se ven fácilmente en un programa. [`quirks.cpp`](examples/ch05-language/quirks.cpp), el `main` del programa completo (el struct `Pair` y `swapped()` están definidos más arriba en el archivo):

```cpp
int main() {
    // los tamaños se cuentan en palabras, no en bytes
    show::add("sizeof(char)   = ", (int)sizeof(char));
    show::add("sizeof(int)    = ", (int)sizeof(int));
    show::add("sizeof(float)  = ", (int)sizeof(float));
    show::add("sizeof(double) = ", (int)sizeof(double));
    show::add("sizeof(Pair)   = ", (int)sizeof(Pair));

    // un char es una palabra entera: no da la vuelta en 255
    char c = 250;
    c += 100;
    show::add("char 250 + 100 = ", (int)c);

    // el entero es de 32 bits y da la vuelta
    int big = 2147483647;
    big++;
    show::add("2147483647 + 1 = ", big);

    // semántica de C para la división y el resto
    int m = -7;
    show::add("-7 / 2 = ", m / 2);
    show::add("-7 % 2 = ", m % 2);

    // el desplazamiento a la derecha de un número negativo es aritmético, como en C
    int neg = -8;
    show::add("-8 >> 1 = ", neg >> 1);

    // los operadores ternario y coma funcionan (el transpilador los reescribe)
    int k = (neg < 0) ? 100 : 200;
    int j = (k = k + 1, k * 2);
    show::add("ternary: ", k);
    show::add("comma: ", j);

    // un struct por valor, de entrada y de salida
    Pair p = { 1, 2 };
    Pair q = swapped(p);
    show::add("swapped({1, 2}).a = ", q.a);

    // un puntero nulo es -1 en esta consola
    int *nothing = 0;
    show::add("(int)nullptr = ", (int)nothing);

    // el transpilador rellena con ceros un array local con una lista de inicialización corta
    int zeros[6] = { 0 };
    int total = 0;
    for (int i = 0; i < 6; i++) total += zeros[i];
    show::add("sum of int zeros[6] = {0}: ", total);

    // float es el único tipo de coma flotante
    float third = 1.0f / 3.0f;
    show::add("1.0f / 3.0f = ", third);
    show::forever();
    return 0;
}
```

Su salida:

```text
sizeof(char)   = 1
sizeof(int)    = 1
sizeof(float)  = 1
sizeof(double) = 1
sizeof(Pair)   = 2
char 250 + 100 = 350
2147483647 + 1 = -2147483648
-7 / 2 = -3
-7 % 2 = -1
-8 >> 1 = -4
ternary: 101
comma: 202
swapped({1, 2}).a = 2
(int)nullptr = -1
sum of int zeros[6] = {0}: 0
1.0f / 3.0f = 0.33333
```

Tres cosas para llevarse. Primera, un array de `char` es un array de palabras: un `char text[60]` usa 60 palabras
(240 bytes), y por eso `std::string` (más abajo) no es gratis. Segunda, los trucos con "unsigned char" y el
empaquetado de bits en bytes no aportan nada aquí: empaqueta en palabras enteras cuando lo necesites, con
desplazamientos y máscaras. Tercera, el entero da la vuelta a los 32 bits como en cualquier máquina, así que
`2147483647 + 1` es `-2147483648`.

Para la parte del hardware (el mapa de memoria, los registros) consulta
[la referencia del ensamblador](../asmref.es.md#mapa-de-memoria-de-vircon32); no la necesitas para escribir C++.

## Referencias

Una **referencia** es otro nombre para un objeto, y en Vircon32 es simplemente un puntero que el
transpilador desreferencia por ti. Son la herramienta de todos los días para pasar objetos sin copiarlos
y para los parámetros de salida:

```cpp
// --- referencias -------------------------------------------------------------------
void swap_ints(int &a, int &b) {
    int t = a;
    a = b;
    b = t;
}

struct Score {
    int points;
    int combo;
};

// un parámetro de "salida": el objeto de quien llama se modifica en el sitio
void add_points(Score &s, int base) {
    s.combo++;
    s.points += base * s.combo;
}

// una referencia const: sin copia, y la función llamada promete solo leer
int total(const Score &s) {
    return s.points * 10 + s.combo;
}

// devolver una referencia: la llamada puede estar a la izquierda de una asignación
int &highest(int &a, int &b) {
    if (a > b) return a;
    return b;
}

// --- sobrecarga ------------------------------------------------------------------
```

Todas estas funciones se llaman desde el `main` de un único programa, [`refs.cpp`](examples/ch05-language/refs.cpp), el `main` del programa completo (las funciones de arriba y las sobrecargas y espacios de nombres de las secciones siguientes están definidas más arriba en el archivo):

```cpp
int main() {
    int a = 3, b = 9;
    swap_ints(a, b);
    show::add("swap_ints(3, 9) gives a = ", a);

    Score s = { 100, 0 };
    add_points(s, 10);
    add_points(s, 10);
    show::add("score after two hits: ", s.points);
    show::add("total(s) = ", total(s));

    int x = 5, y = 7;
    highest(x, y) = 0;                   // asigna a y, el mayor
    show::add("x = ", x);
    show::add("y = ", y);

    show::add("clamp_to(120, 0, 100) = ", clamp_to(120, 0, 100));
    show::add("clamp_to(-0.5f, 0.0f, 1.0f) = ", clamp_to(-0.5f, 0.0f, 1.0f));
    show::add("clamp_to(50, 40) = ", clamp_to(50, 40));

    show::add("court::middle() = ", court::middle());
    show::add("court::walls::inner_width() = ", court::walls::inner_width());

    {
        using namespace court;
        show::add("with using: middle() = ", middle());
    }
    show::forever();
    return 0;
}
```

Ejecútalo y la salida es la que da C++:

```text
swap_ints(3, 9) gives a = 9
score after two hits: 130
total(s) = 1302
x = 5
y = 0
clamp_to(120, 0, 100) = 100
clamp_to(-0.5f, 0.0f, 1.0f) = 0
clamp_to(50, 40) = 40
court::middle() = 320
court::walls::inner_width() = 624
with using: middle() = 320
```

En qué se convierte `swap_ints(a, b)`, en el C que escribe v32c++ (`-vv`, mira
[En qué se traduce](#en-qué-se-traduce)):

```c
void swap_ints__int_ref_int_ref(int * a, int * b)
{
    int t = (*a);
    ((*a) = (*b));
    ((*b) = t);
}

void add_points__Score_ref_int(Score * s, int base)
{
    (s->combo++);
    (s->points += (base * s->combo));
}

int * highest__int_ref_int_ref(int * a, int * b)
{
    if (((*a) > (*b)))
    {
        int * __v32_ret_tmp0 = a;
        return __v32_ret_tmp0;
    }
    {
        int * __v32_ret_tmp1 = b;
        return __v32_ret_tmp1;
    }
}
```

Fíjate en cuatro cosas:

- Un parámetro referencia es un **parámetro puntero**, y cada uso es `(*a)` o `s->field`. Una llamada
  pasa `&a`: `swap_ints__int_ref_int_ref((&a), (&b));`. Pasar por referencia cuesta exactamente lo mismo que
  pasar un puntero (la prueba de rendimiento de abajo mide 14 ciclos para ambos).
- Una función que **devuelve** una referencia devuelve un puntero, y `highest(x, y) = 0;` asigna a través de él
  (el transpilador guarda el puntero en un temporal para que la llamada se ejecute una sola vez).
- `const T &` es la forma de pasar algo mayor que una palabra sin copiarlo. Un objeto de más de una palabra
  *puede* pasarse por valor (el transpilador lo reescribe como un puntero oculto y antes lo copia en una
  local: mira [las particularidades](#las-particularidades-que-gestiona-el-transpilador)), pero eso copia cada palabra en cada
  llamada (y, si la clase declara un constructor de copia, se ejecuta, como muestra el [capítulo 6](06-classes-and-objects.es.md#copiar)).
- Un **miembro** referencia (`int &r;`) debe ligarse en la lista de inicialización del constructor, como en C++. El
  `CycleMeter` del capítulo 6 hace exactamente eso.

> [!NOTE]
> Una referencia a un puntero (`void reset(Node *&p)`) se traduce a `Node **`; las dos formas funcionan y no
> hay nada más en ellas que requiera tu atención. No hay referencias a rvalue (`&&`) ni `std::move`: existen para
> evitar copias; usa una referencia o un puntero.

## Sobrecarga

Varias funciones (o métodos, o constructores) pueden compartir nombre; el transpilador elige una por el número
y el tipo de los argumentos, e informa de una ambigüedad en lugar de adivinar:

```cpp
// --- sobrecarga ------------------------------------------------------------------
int   clamp_to(int v, int lo, int hi)         { if (v < lo) return lo; if (v > hi) return hi; return v; }
float clamp_to(float v, float lo, float hi)   { if (v < lo) return lo; if (v > hi) return hi; return v; }
int   clamp_to(int v, int hi)                 { return clamp_to(v, 0, hi); }

// --- espacios de nombres -------------------------------------------------------------------
```

C no tiene sobrecarga, así que cada sobrecarga recibe su propio nombre en C con los tipos de los parámetros añadidos:

```c
int clamp_to__int_int_int(int v, int lo, int hi)
{
    if ((v < lo))
    {
        int __v32_ret_tmp0 = lo;
        return __v32_ret_tmp0;
    }
    if ((v > hi))
    {
        int __v32_ret_tmp1 = hi;
        return __v32_ret_tmp1;
    }
    {
        int __v32_ret_tmp2 = v;
        return __v32_ret_tmp2;
    }
}

float clamp_to__float_float_float(float v, float lo, float hi)
{
    if ((v < lo))
    {
        float __v32_ret_tmp0 = lo;
        return __v32_ret_tmp0;
    }
    if ((v > hi))
    {
        float __v32_ret_tmp1 = hi;
        return __v32_ret_tmp1;
    }
    {
        float __v32_ret_tmp2 = v;
        return __v32_ret_tmp2;
    }
}

int clamp_to__int_int(int v, int hi)
{
    {
        int __v32_ret_tmp0 = clamp_to__int_int_int(v, 0, hi);
        return __v32_ret_tmp0;
    }
}
```

Una llamada como `clamp_to(50, 40)` se resuelve al transpilar como `clamp_to__int_int(50, 40)`: **la resolución
de sobrecargas no cuesta nada en tiempo de ejecución**. Verás estos nombres decorados en la salida de `-vv`, en las
trazas de pila de v32sim y en el `.asm` que escribe el compilador, así que vale la pena reconocer el patrón:
`Class__method__paramtypes`, `ns__function__paramtypes`, con `_ptr` para los punteros y `_ref` para las referencias.

La resolución clasifica a los candidatos en cuatro niveles: una coincidencia exacta, una promoción (`bool`, `char` o un enum a `int`), una conversión aritmética (`int`, `bool`, `char` o un enum hacia y desde `float`), y una conversión definida por el usuario; una coincidencia exacta o mejor siempre gana, así que `f(3)` con `f(int)` y `f(float)` es `f(int)`, y `f(3)` con solo `f(float)` y `f(const char *)` convierte el `3` en float, como en C++. (En la versión 20261128 un `int` no se convertía a `float` cuando el nombre estaba sobrecargado; por eso la biblioteca del juego tiene un único constructor con argumentos por defecto.)

Conviene conocer dos límites, porque ambos dan un error en lugar de un programa incorrecto:

- El transpilador no puede ver el tipo del resultado de una llamada a C que pasa tal cual. Una llamada
  sobrecargada cuyo argumento sea un valor así no puede resolverse; guárdalo antes en una local con tipo (`int v = rand(); f(v);`).
- Los argumentos que no tienen una mejor coincidencia evidente son ambiguos, como en C++. Añade una conversión explícita.

## Espacios de nombres

Los espacios de nombres (anidados, con `using`) agrupan nombres y evitan que las piezas de un juego choquen. C no
tiene, así que el nombre simplemente recibe como prefijo su ruta:

```cpp
// --- espacios de nombres -------------------------------------------------------------------
namespace court {
    int width = 640;
    int middle() { return width / 2; }

    namespace walls {
        int thickness = 8;
        int inner_width() { return width - 2 * thickness; }
    }
}
```

se convierte en `court__width`, `court__middle__void()` y `court__walls__inner_width__void()` en el C (mira el
listado de arriba, donde `show__add__char_ptr_int` es `show::add(const char *, int)`). No cuestan nada en
tiempo de ejecución; son una comodidad al transpilar. `using namespace court;` funciona en ámbito de archivo o en un bloque.

Las funciones propias del SDK (`print_at`, `end_frame`, ...) están en el espacio de nombres global: son funciones
de C normales. Los envoltorios opcionales de C++ del proyecto v32cxx (`<v32/video.hpp>` y compañía) ponen los suyos en
`namespace v32`; este tutorial llama casi siempre al SDK directamente y deja los envoltorios para los capítulos de la caja de herramientas.

Una regla que recordar: una **clase** dentro de un espacio de nombres conserva su nombre sin prefijo en el C generado
(`v32::String` es `String`), así que tu programa no puede definir una clase con el mismo nombre que otra de una
cabecera que incluye. Las funciones libres y las variables sí reciben su espacio de nombres como es debido.

## const y friends

Las variables `const`, las funciones miembro `const` (`int value() const`) y los punteros a const se aceptan y
se escriben en la salida. v32cxx **no los hace cumplir**: una infracción se deja al compilador de C, que solo
hace cumplir una parte. Usa `const` como lo usarías de todos modos, como documentación y para que un lector humano
(y las comprobaciones propias del transpilador, como llamar a un método no const sobre una referencia const) detecte errores.

Otras cosas que se aceptan y en su mayoría se ignoran: `inline`, `register`, `volatile`, `explicit`, `static` y
`extern` de ámbito de archivo, las locales `auto`, el `for` basado en rangos y `enum class`.

Un `const int` inicializado con una constante **sí** puede dar tamaño a un array (`const int N = 8; int a[N];`), y también una constante de enum o un `#define`; un `enum { A, B };` **anónimo** también se acepta. Los ejemplos de esta serie usan un enum con nombre para sus constantes, porque se lee bien y además funciona en C:

```cpp
enum Limits { MaxLines = 20, Width = 60 };     // utilizable en tamaños de array: char text[MaxLines * Width];
```

(`constexpr` en sí no está soportado: mira [Lo que no hay](#lo-que-no-hay).)

## Cadenas y arrays

Las cadenas y los contenedores de C++ son plantillas, y v32cxx no tiene plantillas. En su lugar ofrece tres formas
integradas con la escritura estándar: `std::string`, `std::array<T, N>` y `std::vector<T>`. La maquinaria
genérica es el tema del [capítulo 16](16-containers-strings-and-generics.es.md); este es el recorrido:

[`strings.cpp`](examples/ch05-language/strings.cpp), el `main` del programa completo (`label()`, `Enemy` y las cabeceras están más arriba en el archivo):

```cpp
int main() {
    std::string name = "snake";
    name += " & ";
    name += "pong";
    show::add(name.c_str());
    show::add("size = ", name.size());
    show::add(label(1500).c_str());
    show::add("find(\"&\") = ", name.find("&"));
    show::add(name.substr(0, 5).c_str());
    int same = (name == "snake & pong");
    show::add("name == \"snake & pong\": ", same);

    // la capacidad es fija (63 caracteres): el texto más largo se corta, sin avisar
    std::string long_text = "0123456789012345678901234567890123456789012345678901234567890123456789";
    show::add("70 characters in, size = ", long_text.size());
    show::add("capacity = ", long_text.capacity());

    // std::array: una longitud fija, conocida al compilar
    std::array<int, 5> lives = { 3, 1, 4, 1, 5 };
    int sum = 0;
    for (int v : lives) sum += v;
    show::add("sum of the array = ", sum);
    show::add("lives.size() = ", lives.size());
    lives.fill(9);
    int third = lives[2];
    show::add("after fill(9): lives[2] = ", third);

    // std::vector: crece en el montón (malloc); no se permiten copias de vectores enteros
    std::vector<Enemy> enemies;
    for (int i = 0; i < 6; i++) {
        Enemy e = { i * 10, 3 };
        enemies.push_back(e);
    }
    show::add("enemies.size() = ", enemies.size());
    enemies.erase(enemies.begin() + 1);
    show::add("after erase(1): size = ", enemies.size());
    show::add("enemies[1].x = ", enemies[1].x);
    for (Enemy &e : enemies) e.hp += 1;
    show::add("enemies[0].hp = ", enemies[0].hp);
    show::forever();
    return 0;
}
```

```text
snake & pong
size = 12
SCORE 1500
find("&") = 6
snake
name == "snake & pong": 1
70 characters in, size = 63
capacity = 63
sum of the array = 14
lives.size() = 5
after fill(9): lives[2] = 9
enemies.size() = 6
after erase(1): size = 5
enemies[1].x = 20
enemies[0].hp = 4
```

Las diferencias con la biblioteca estándar de C++ son todas consecuencia de la máquina de palabras y de no
tener excepciones:

- `std::string` guarda sus caracteres **dentro del objeto**, con una capacidad fija de 63 caracteres (un
  `#define V32_STRING_CAPACITY` antes del include la cambia). El texto que no cabe se corta sin avisar
  (mira los 70 caracteres de arriba). Como un `char` es una palabra, cada cadena ocupa 65 palabras sea cual sea
  su longitud, y copiar una las copia todas.
- `std::array<T, N>` es un array fijo con `size()`, `fill()`, `for` por rangos y copia del array entero. Su `[]`
  se escribe en el sitio (`arr.m_data[i]`): sin llamada.
- `std::vector<T>` crece en el montón con `malloc`, y sus elementos son **memoria en bruto**: nunca ejecuta el
  constructor ni el destructor de un elemento, así que guarda en él datos simples (o punteros: `std::vector<Enemy *>`).
  No puede copiarse por valor; pásalo por referencia.
- No hay comprobación de límites en ningún sitio: no hay excepciones que lanzar.

> [!TIP]
> Imprimir: las funciones de texto del SDK reciben un puntero normal. `str.c_str()` lo convierte sin conversión explícita:
> `print_at(10, 40, text.c_str());`.

## En qué se traduce

v32cxx es un **transpilador**: escribe C de Vircon32 corriente, y el compilador oficial (o v32cc) hace el resto.
Esa es también la mejor forma de aprender lo que cuesta una construcción: pídele que muestre su trabajo.

```sh
$ v32c++ -vv --no-build-scripts -x -o obj/quirks.c quirks.cpp
```

`-vv` añade comentarios explicativos al C generado (que los listados de este tutorial omiten para ahorrar espacio),
y `-vvv` añade los volcados propios del analizador y de la traducción ([capítulo 17](17-debugging.es.md)). La tabla es el
capítulo de un vistazo; los capítulos 6 a 8 añaden las partes de objetos:

| En tu C++ | En el C generado |
|---|---|
| parámetro `int &r`, local referencia, retorno de referencia | `int *r`; los usos pasan a ser `(*r)`; las llamadas pasan `&x` |
| función sobrecargada `f(int)`, `f(float)` | `f__int`, `f__float` |
| `ns::f()`, `ns::x` | `ns__f__void()`, `ns__x` |
| método `p.m(a)` | `Class__m__int(&p, a)`: `this` es un primer parámetro explícito |
| constructor / destructor | `Class__Class__args(this, ...)` y `Class__dtor__void(this)`, llamados por ti |
| operador `a + b` | `Vec2__op_add__Vec2_ref(&a, &result, &b)` |
| método `virtual` | una entrada de puntero a función en una vtable por clase, llamada a través de `p->vtable->...` |
| `new T(args)` | `v32_new_T__...(args)`: `malloc` y luego el constructor |
| `x ? a : b`, `a, b` | un `if`/`else` y una secuencia de sentencias |
| `x >> n` (con signo) | una secuencia corta que propaga el signo |
| struct pasado o devuelto por valor | punteros ocultos y una copia |
| `std::array`, `std::vector` | una clase generada por tipo de elemento, con los accesos escritos en el sitio |

## Lo que cuesta

Aquí nada de C++ es gratis, y el modelo de costes es la llamada a función: la CPU de Vircon32 no tiene caché de
instrucciones ni ventanas de registros, pero una llamada tiene que apilar los argumentos y una dirección de retorno y un
retorno tiene que desapilarlos. El programa `bench5.cpp` mide operaciones leyendo el contador de ciclos de la consola
alrededor de 100 repeticiones y restando un bucle vacío (cada fotograma tiene 250.000 ciclos: mira el
[capítulo 9](09-game-loop-and-scenes.es.md#el-presupuesto-de-ciclos)). El `main` de [`bench5.cpp`](examples/ch05-language/bench5.cpp) completo (la macro `BENCH` y las pequeñas funciones que cronometra están más arriba en el archivo):

```cpp
int main() {
    int counter = 0;
    int shift_me = -1000;
    float f = 1.5f;
    Pair pair = { 3, 4 };
    int c_array[8] = { 1, 2, 3, 4, 5, 6, 7, 8 };
    std::array<int, 8> arr = { 1, 2, 3, 4, 5, 6, 7, 8 };
    std::vector<int> vec;
    vec.reserve(8);
    for (int k = 0; k < 8; k++) vec.push_back(k);
    std::string a = "player one";
    std::string b = "x";

    end_frame();
    {
        int t0 = get_cycle_counter();
        for (int i = 0; i < N; i++) { }
        int t1 = get_cycle_counter();
        base_cycles = (t1 - t0) / N;
    }
    show::add("empty loop iteration (subtracted): ", base_cycles);

    BENCH("a + b inline:            ", sink = i + 7)
    BENCH("add_ints(i, 7):          ", sink = add_ints(i, 7))
    BENCH("util::add(i, 7):         ", sink = util::add(i, 7))
    BENCH("twice(int):              ", sink = twice(i))
    BENCH("twice(float):            ", f = twice(f) * 0.25f)
    BENCH("bump_ref(counter):       ", bump_ref(counter))
    BENCH("bump_ptr(&counter):      ", bump_ptr(&counter))
    BENCH("sum_value(pair):         ", sink = sum_value(pair))
    BENCH("sum_ref(pair):           ", sink = sum_ref(pair))
    BENCH("x >> 1 (signed, local):  ", sink = shift_me >> 1)
    BENCH("x >> 1 (constant mask):  ", sink = (shift_me >> 1) & 255)
    BENCH("shift_s(x) call:         ", sink = shift_s(shift_me))
    BENCH("x / 2:                   ", sink = shift_me / 2)
    BENCH("c_array[i & 7]:          ", sink = c_array[i & 7])
    BENCH("arr[i & 7] (std::array): ", sink = arr[i & 7])
    BENCH("vec[i & 7] (std::vector):", sink = vec[i & 7])
    BENCH("std::string b = a:       ", b = a)
    BENCH("std::string s(\"text\"):   ", { std::string s("text"); sink = s.size(); })
    BENCH("s.size():                ", sink = a.size())
    show::forever();
    return 0;
}
```

y lo que muestra:

```text
empty loop iteration (subtracted): 8
a + b inline:            3
add_ints(i, 7):          21
util::add(i, 7):         21
twice(int):              16
twice(float):            17
bump_ref(counter):       14
bump_ptr(&counter):      14
sum_value(pair):         25
sum_ref(pair):           24
x >> 1 (signed, local):  11
x >> 1 (constant mask):  4
shift_s(x) call:         26
x / 2:                   3
c_array[i & 7]:          6
arr[i & 7] (std::array): 6
vec[i & 7] (std::vector):6
std::string b = a:       68
std::string s("text"):   197
s.size():                19
```

Cómo leerlo:

- **Una llamada cuesta unos 18 ciclos** (`a + b` en línea: 3, `add_ints(i, 7)`: 21). Ese es el precio de cada
  función no expandida en línea, y v32cxx no expande en línea las funciones del usuario (ni el compilador oficial: la llamada está en la medición). Las sobrecargas,
  los espacios de nombres y las referencias no le añaden nada: `util::add` es igual que `add_ints`, `bump_ref` igual que `bump_ptr`.
- **Pasar un objeto por valor** (`sum_value`) cuesta algo más que por referencia (25 frente a 24 para un
  struct de dos palabras); crece con el tamaño del objeto, porque la función llamada hace una copia local.
- **Un `>>` con signo de una local cuesta 11 frente a 4**: el desplazamiento de Vircon32 es lógico, así que v32cxx escribe
  en el sitio un desplazamiento aritmético (`x >> 1` para `-8` es `-4`, como en C). Los desplazamientos de valores sin signo,
  de constantes y los desplazamientos enmascarados con una constante positiva pequeña siguen siendo una instrucción. La división por una potencia de dos (`x / 2`)
  *no* es más lenta que la forma con máscara, así que escribe la división si quieres la semántica con signo.
- **Indexar es gratis** tanto en `std::array` como en `std::vector` y en los arrays de C (6 cada uno, incluido el
  trabajo del propio bucle): el transpilador escribe en el sitio los accesos de los contenedores.
- **Un `std::string` es caro**: copiar uno cuesta 68 ciclos, construir uno a partir de un literal 197, e
  incluso `size()` es una llamada (19). Mantén las cadenas fuera de los bucles internos de cada fotograma; construye el texto una vez y guárdalo.

## Las particularidades que gestiona el transpilador

El dialecto de C de Vircon32 es más pequeño que C: sin operador ternario, sin operador coma, sin `static`, sin paso de
structs por valor, retornos de una palabra, un desplazamiento a la derecha lógico, un `NULL` que vale -1... No tienes que conocer
nada de esto, porque v32cxx reescribe tu código. `docs/VIRCON32_QUIRKS.md` en el proyecto v32cxx enumera las 38 con
lo que se hace con cada una; el siguiente programa pone a prueba las que más te encontrarás, y el C real de las
tres más visibles está más abajo.

El programa es `quirks.cpp` del [principio del capítulo](#los-tipos-y-la-máquina-de-palabras), y su salida aparece allí.

El operador ternario y el operador coma, un struct de dos palabras devuelto por valor, y el desplazamiento con signo:

```c
void swapped__Pair(Pair * __v32_ret, const Pair * __v32_byval_p)
{
    Pair p = (*__v32_byval_p);
    Pair r = {p.b, p.a};
    {
        {
            ((*__v32_ret) = r);
            return;
        }
    }
}
```

```c
    int k;
    if ((neg < 0))                         // int k = (neg < 0) ? 100 : 200;
    {
        (k = 100);
    }
    else
    {
        (k = 200);
    }
    (k = (k + 1));                         // int j = (k = k + 1, k * 2);
    int j = (k * 2);
    ...
    swapped__Pair((&q), (&p));             // Pair q = swapped(p);   el resultado pasa por &q
```

El desplazamiento con signo de la línea `neg >> 1` se escribe como `(((neg ^ (-(neg >> 31))) >> 1) ^ (-(neg >> 31)))`.

Lo que sigue siendo responsabilidad **tuya**:

- Las llaves alrededor del cuerpo de un `case` que declara una variable (el compilador de C rechaza las declaraciones justo
  después de una etiqueta `case`).
- Una asignación compuesta usada como *valor* dentro de una expresión mayor (`x = (y += 2) * 3`) evalúa su destino
  dos veces en el C de Vircon32; v32cxx avisa. Como sentencia no hay problema.
- Escribir a través de un puntero que devolvió una llamada (`*next() = 5`) ejecuta la llamada más de una vez en el dialecto; como
  sentencia, v32cxx lo traduce correctamente (el `highest(x, y) = 0` de arriba).
- Los nombres que chocan con las cabeceras del SDK: estas *definen* sus funciones, así que una función tuya que se llame como una
  de ellas (`clear_screen`, `malloc`) es un error que nombra la cabecera. Cámbiale el nombre, o usa `--rename old=new`.
- Cualquier cosa que `-vv` te muestre haciendo algo caro: el transpilador es fiel, no ingenioso.

## C y C++ juntos

v32cxx también lee C, y C y C++ se mezclan libremente en un mismo programa. La entrada en C es el tema de su propio documento
([`docs/C_INPUT.md`](https://github.com/wedge1020/v32cxx/blob/main/docs/C_INPUT.md) en el proyecto v32cxx, y el
[capítulo 18](18-advanced-features.es.md#mezclar-c-y-c)); esta sección es la versión rápida: no tienes
que elegir.

Un archivo con extensión `.c` se transpila como C (`v32c` es el mismo programa con un segundo nombre). C a secas con etiquetas de
struct, punteros a función con `typedef` en la sintaxis **estándar** (el dialecto de Vircon32 los escribe al revés, y v32cxx
traduce), `malloc`, macros y costumbres de K&R: todo funciona:

```c
/* cstyle.c: C a secas tal como lo lee v32cxx (compílalo con: v32c cstyle.c, o v32c++ cstyle.c) */
#title "cstyle"
#include "video.h"
#include "time.h"
#include "string.h"
#include "misc.h"

#define MAX_NODES 4

struct Node {
    int value;
    struct Node *next;
};

typedef int (*BinaryOp)(int, int);

int add(int a, int b) { return a + b; }
int mul(int a, int b) { return a * b; }

BinaryOp operations[2] = { add, mul };      /* sintaxis estándar de puntero a función */
char *names[2] = { "add(6, 7) = ", "mul(6, 7) = " };

struct Node *push(struct Node *head, int value) {
    struct Node *n = malloc(sizeof(struct Node));
    n->value = value;
    n->next = head;
    return n;
}

int line = 0;

void show_int(char *label, int value) {
    char text[40];
    char number[16];
    strcpy(text, label);
    itoa(value, number, 10);
    strcat(text, number);
    print_at(16, 12 + 16 * line, text);
    line++;
}

int main(void) {
    struct Node *list = NULL;
    struct Node *n;
    int i, sum = 0;

    for (i = 1; i <= MAX_NODES; i++)
        list = push(list, i * 10);
    for (n = list; n != NULL; n = n->next)
        sum += n->value;

    while (1) {
        clear_screen(make_color_rgb(20, 24, 40));
        line = 0;
        show_int("sum of the list: ", sum);
        for (i = 0; i < 2; i++)
            show_int(names[i], operations[i](6, 7));
        end_frame();
    }
    return 0;
}
```

```sh
$ v32c -o obj/cstyle.c cstyle.c
$ ./Make.sh
```

Un archivo de C++ puede usar todo eso junto a las clases: un struct de C con un puntero a función, `malloc`, y una clase que
los envuelve, con `new` funcionando junto a `malloc` y los dos tipos de liberación separados:

El programa completo, [`mixed.cpp`](examples/ch05-language/mixed.cpp):

```cpp
// mixed.cpp: C y C++ en un programa: un struct de C con una tabla de punteros a función junto a una clase
#title "mixed"
#include "show.hpp"
#include "misc.h"

// ---- estilo C: un struct, un puntero a función con typedef, malloc, una macro --------------
#define SLOTS 3

typedef struct {
    int id;
    int (*score)(int);                 // sintaxis estándar de puntero a función
} Rule;

int score_double(int v) { return v * 2; }
int score_square(int v) { return v * v; }

// ---- estilo C++: una clase con un constructor, un método y un miembro referencia -------
class Table {
public:
    Table(Rule *r, int n) : rules(r), count(n) { }

    int apply(int which, int v) {
        return rules[which].score(v);
    }

    int size() const { return count; }

private:
    Rule *rules;
    int count;
};

int main() {
    // C: array de structs reservado con malloc, rellenado con un bucle
    Rule *rules = (Rule *)malloc(SLOTS * sizeof(Rule));
    for (int i = 0; i < SLOTS; i++) {
        rules[i].id = i;
        if (i % 2 == 0) rules[i].score = score_double;
        else            rules[i].score = score_square;
    }

    // C++: la clase envuelve los datos de C, y `new` funciona junto a malloc
    Table *table = new Table(rules, SLOTS);
    show::add("table size: ", table->size());
    show::add("rule 0 on 7: ", table->apply(0, 7));
    show::add("rule 1 on 7: ", table->apply(1, 7));
    show::add("rule 2 on 7: ", table->apply(2, 7));

    delete table;
    free(rules);
    show::forever();
    return 0;
}
```

Su salida:

```text
table size: 3
rule 0 on 7: 14
rule 1 on 7: 49
rule 2 on 7: 14
```

Tanto `malloc`/`free` como `new`/`delete` usan el mismo montón ([capítulo 8](08-memory.es.md)). La única regla es
emparejarlos correctamente: `delete` para `new`, `free` para `malloc`; nunca los cruces, porque `delete` ejecuta un
destructor que `free` no ejecuta.

> [!TIP]
> Una buena forma de empezar un proyecto a partir de C existente es renombrar `main.c` a `main.cpp`, compilarlo, y empezar
> a convertir un struct y sus funciones en una clase cuando quede más claro así. No hace falta cambiar nada de
> golpe.

## Lo que no hay

v32cxx implementa a propósito un **subconjunto** de C++: tiene que seguir siendo un transpilador que se pueda leer y que produzca C
que se pueda leer. Cuatro cosas están fuera del alcance de forma permanente, y unas cuantas más todavía no están hechas. Todas
se rechazan con un error o un aviso, nunca se compilan mal sin decir nada; los programas están en
[`examples/ch05-language/not-supported/`](examples/ch05-language/not-supported/) y los mensajes de abajo son reales:

| Característica | Mensaje (v32cxx 20270101-release) | En su lugar |
|---|---|---|
| plantillas | `syntax error, unexpected '<', expecting COLONCOLON` | sobrecargas; `std::array`/`std::vector` integrados |
| excepciones (`try`, `throw`) | `syntax error, unexpected '{', expecting ',' or ';'` | códigos de retorno, resultados `bool`/enum |
| herencia múltiple | `syntax error, unexpected ',', expecting '{'` | una clase base más composición |
| RTTI (`typeid`) | `dynamic_cast` da un aviso: es una conversión normal, no se comprueba nada | un `virtual int kind() const` |
| lambdas | `syntax error, unexpected '['` | una función y un struct con un puntero a función |
| miembros de clase `static` | `static class members are not supported: use a variable or a function at file scope (a namespace groups them, ...)` | una variable de ámbito de archivo o un espacio de nombres: [capítulo 6](06-classes-and-objects.es.md#miembros-estáticos) |
| clases anidadas, `enum` de ámbito de clase | `syntax error, unexpected ';', expecting IDENTIFIER` | decláralos junto a la clase |
| `constexpr` | `syntax error, unexpected INT_KW, expecting COLONCOLON` | constantes de `enum`, `#define`, `const` |

```cpp
// v32ref: expect-fail -- not-supported/multiple.cpp: solo herencia simple
class A { public: int a; };
class B { public: int b; };
class C : public A, public B { public: int c; };

int main() {
    C c;
    return c.a;
}
```

```sh
$ v32c++ -x -o obj/multiple.c not-supported/multiple.cpp
not-supported/multiple.cpp:4: error: syntax error, unexpected ',', expecting '{'
---- parse failed for not-supported/multiple.cpp ----
```

Los mensajes son del analizador sintáctico, así que dicen qué es lo que no pudo leer en lugar de "las plantillas no están
soportadas"; la tabla de arriba es la traducción. El razonamiento para las cuatro es práctico: las plantillas y las excepciones
necesitarían la maquinaria de un compilador entero y costarían memoria y ciclos que un fotograma de 250.000 ciclos no
tiene; la RTTI necesitaría un descriptor de tipo en cada objeto; la herencia múltiple convertiría cada conversión de `this`
en un ajuste. Todo lo que los juegos suelen querer de ellas tiene un sustituto más sencillo, y los capítulos
[6](06-classes-and-objects.es.md) a [8](08-memory.es.md) los muestran.

Otros límites que conviene conocer, según el README de v32cxx: un **parámetro** array bidimensional (`void f(int g[4][4])`),
las uniones mayores de una palabra pasadas por valor, `::new` y `::operator`, las funciones miembro como valores de
puntero a función, la capacidad de `std::string` (63), y la conversión de `unsigned` a float por encima de 2^31.

## Resumen

- La máquina tiene un único tamaño de valor, la palabra de 32 bits: `char` es una palabra, `sizeof` cuenta palabras, `NULL` es -1.
- Las referencias son punteros; las sobrecargas son nombres decorados; los espacios de nombres son prefijos. Todo ello es gratis en tiempo de ejecución.
- El modelo de costes es la llamada a función (unos 18 ciclos) y la copia oculta (objetos por valor, cadenas). Mide con
  el contador de ciclos; `-vv` muestra qué es la llamada.
- El transpilador oculta las particularidades del dialecto, y te avisa (errores, avisos) cuando llegas a un límite.
- C y C++ se mezclan libremente: usa el C que conoces junto a las clases que quieras.

Siguiente: el [capítulo 6](06-classes-and-objects.es.md) construye las primeras piezas orientadas a objetos de verdad: clases, constructores
y destructores, y tipos valor con operadores.

---

← [4. El proceso de compilación](04-the-build-pipeline.es.md) · [Índice](README.es.md) · [6. Clases y objetos](06-classes-and-objects.es.md) →
