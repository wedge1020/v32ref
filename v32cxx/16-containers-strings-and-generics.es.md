[English](16-containers-strings-and-generics.md) | **Español** | [Français](16-containers-strings-and-generics.fr.md)

# 16. Contenedores, cadenas y genéricos

Los programadores de C++ echan mano de `std::string` y `std::vector` sin pensarlo. En Vircon32 también puedes, pero ambos son distintos de los de un compilador de escritorio, porque v32cxx **no tiene plantillas**. Este capítulo explica lo que te da a cambio (un `std::string` de capacidad fija, y `std::array<T, N>` y `std::vector<T>` generados tipo a tipo), lo que cuesta cada uno en palabras de RAM y en ciclos de CPU, medido en v32sim, y cuándo un simple array fijo dentro de una clase es la mejor herramienta.

Necesitas los capítulos [5](05-cpp-on-vircon32.es.md) (el subconjunto del lenguaje, `std::string` y `std::array` en breve), [6](06-classes-and-objects.es.md) (constructores y destructores) y [8](08-memory.es.md) (dónde viven los objetos, `new`, asignadores). Los programas están en [`examples/ch16-containers/`](examples/ch16-containers/). Todo se ejecutó con v32cxx 20270101-release, v32cc 20270101-release, v32as/v32sim 20261224-dev, v32opt 20270101-release, las DevTools oficiales v26.11.05 y la StandardBios; más abajo, `$BIOS` es la ruta de su `StandardBios.v32`.

## Contenido

- [Genéricos sin plantillas](#genéricos-sin-plantillas)
- [std::string](#stdstring)
- [Contenedores](#contenedores)
- [Arrays fijos](#arrays-fijos)
- [Lo que cuesta](#lo-que-cuesta)
- [Cómo elegir](#cómo-elegir)

## Genéricos sin plantillas

v32c++ no puede compilar `template <typename T>`: la gramática no tiene nada parecido, y el error lo dice claramente (`syntax error, unexpected '<'`). Lo que tiene es la técnica que usaba el propio C++ antes de que existieran las plantillas, la del `<generic.h>` de cfront: por cada `std::array<T, N>` o `std::vector<T>` distinto que nombra tu programa, el transpilador escribe una **clase normal** con `T` y `N` ya sustituidos, la analiza como una clase que hubieras escrito a mano y, a partir de ahí, olvida que fue generada. Los nombres son mecánicos: `std::array<Enemy, 8>` se convierte en la clase `array_Enemy_8`, `std::vector<int>` en `vector_int`. ([GENERICS.md](https://github.com/wedge1020/v32cxx/blob/main/docs/GENERICS.md) tiene los detalles.)

`std::string` es el tercer tipo incorporado, pero no se genera por tipo: es una clase C++ normal, escrita en C++ e integrada en el transpilador ([STRING.md](https://github.com/wedge1020/v32cxx/blob/main/docs/STRING.md)). Incluye `<string>`, `<array>` o `<vector>`; no hay tales archivos en disco, el transpilador reconoce esas líneas.

Lo que **no** hay: `std::map`, `std::list`, `std::set`, `std::pair`, algoritmos, iteradores como tipos, streams. `#include <map>` (y `<unordered_map>`, `<set>`, `<unordered_set>`, `<list>`, `<forward_list>`, `<deque>`, `<queue>`, `<stack>`) es un error que lo dice ([`errors/map.cpp`](examples/ch16-containers/errors/map.cpp)); la versión 20261128 aceptaba el include y fallaba en el primer uso con un mensaje que ni siquiera mencionaba los mapas:

```sh
$ v32c++ -o obj/map.c map.cpp
map.cpp:2: error: #include <map>: std::map is not supported -- the library has only std::string, std::array<T, N> and std::vector<T> (see docs/GENERICS.md); use a plain array or a class of your own
```

Un error de sintaxis en el primer `<` después de un nombre casi siempre es una plantilla. Eso es lo que dan tus propias plantillas ([`errors/twice.cpp`](examples/ch16-containers/errors/twice.cpp)):

```sh
$ v32c++ -o obj/twice.c twice.cpp
twice.cpp:2: error: syntax error, unexpected '<', expecting COLONCOLON
---- parse failed for twice.cpp ----
```

Los sustitutos de una plantilla propia son los que siempre han usado los programadores de C: una clase por tipo de elemento (cópiala; en una máquina tan pequeña las copias se quedan cortas), un `#define` para el tipo de elemento o el tamaño, o una clase base con funciones `virtual` cuando los elementos son objetos de una misma jerarquía. Consulta el [capítulo 5](05-cpp-on-vircon32.es.md#lo-que-no-hay).

> [!NOTE]
> Los programas de este capítulo que usan `std::string` se compilan con `v32c++ --silence-unused-args`. Algunos métodos de `std::string` no hacen nada (`reserve`, `shrink_to_fit`), y el compilador oficial de Vircon32 avisa de cada argumento sin usar y se detiene a los diez avisos (el `this` de un método que lo ignora lo silencia el propio v32c++; el `n` de `reserve(n)`, no). La opción hace que cada una de esas funciones empiece con un `name;` suelto, que el compilador cuenta como un uso. Sin ella la compilación sigue teniendo éxito, con un aviso de `string` (`argument "n" is not used`); consulta el [capítulo 17](17-debugging.es.md#argumentos-sin-usar).

## std::string

Un `std::string` guarda sus caracteres **dentro del objeto**, en un array de `V32_STRING_CAPACITY + 1` caracteres, y nunca reserva memoria. El motivo es la copia: un objeto de una clase sin constructor de copia se copia como memoria en bruto, y una cadena que apuntara a memoria del montón la compartirían sus copias y se liberaría dos veces. Con los caracteres dentro del objeto, una copia es una copia real e independiente, así que una cadena se puede asignar, pasar, devolver, guardar en un vector o en un miembro de una clase exactamente igual que en C++. El C generado muestra la disposición (de `v32c++ -vv`):

```c
struct string {
    char [(V32_STRING_CAPACITY + 1)] m_data;
    int m_size;
};
```

El precio se paga en dos sitios.

1. **Truncamiento.** Una cadena que crecería más allá de la capacidad se corta, sin avisar: `size()` nunca supera `capacity()`. La capacidad es de **63 caracteres** a menos que la cambies, antes del include o en la línea de comandos, para todo el programa:

   ```cpp
   #define V32_STRING_CAPACITY 127
   #include <string>
   ```

   ```sh
   v32c++ -D V32_STRING_CAPACITY=127 -o obj/strings.c strings.cpp
   ```

2. **Palabras.** En Vircon32 un `char` es una palabra completa de 32 bits, así que una cadena ocupa `capacity + 2` palabras sea cual sea su longitud (65 por defecto), y copiar una las copia todas.

[`strings.cpp`](examples/ch16-containers/strings.cpp) construye una etiqueta de puntuación, une cadenas, busca y pregunta tamaños:

```cpp
// strings.cpp: std::string en Vircon32 (capítulo 16)
#title "Strings"
#version 1.0

#include "video.h"
#include "time.h"
#include <string>

// Una etiqueta de puntuación construida con std::string: "SCORE 001500".
std::string scoreLabel(int score) {
    std::string digits = std::to_string(score);
    std::string text = "SCORE ";
    for (int i = digits.size(); i < 6; i++) text += '0';
    text += digits;
    return text;
}

void line(int y, const std::string &s) {
    print_at(10, y, s.c_str());
}

void main() {
    std::string name = "ann";
    std::string label = scoreLabel(1500);
    std::string joined = name + ":" + std::to_string(42);
    std::string tail = label.substr(6);

    // 63 caracteres es la capacidad por defecto: una cadena más larga se corta.
    std::string big(70, 'x');

    while (true) {
        clear_screen(color_black);
        line(10, label);
        line(30, joined);
        line(50, tail);
        line(70, "find \"ann\": " + std::to_string(joined.find("ann")));
        line(90, "find \"zz\": " + std::to_string(joined.find("zz")));
        line(110, "size of big: " + std::to_string(big.size()));
        line(130, "capacity: " + std::to_string(big.capacity()));
        line(150, "sizeof(string): " + std::to_string((int)sizeof(std::string)));
        end_frame();
    }
}
```

```sh
$ v32c++ --silence-unused-args -o obj/strings.c strings.cpp
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ v32sim -B $BIOS --fast -q -r -x --max-frames=300 --screenshot-at=30 --screenshot-file=obj/strings-%d.png bin/strings.v32 </dev/null
[screenshot] frame 30: wrote obj/strings-30.png
```

![el programa de cadenas: SCORE 001500, ann:42, resultados de find, size 63, capacity 63, sizeof 65](images/ch16-strings.png)

Lee la pantalla comparándola con el código fuente:

- `"find \"zz\": "` muestra `-1`: aquí `std::string::npos` es `-1`, y los tamaños y las posiciones son `int` normales (no hay `size_t`), así que `if (s.find("x") != std::string::npos)` se lee como siempre.
- `big(70, 'x')` pidió 70 caracteres y obtuvo **63**. Nada avisó. Con `-D V32_STRING_CAPACITY=127` el mismo programa imprime `size of big: 70`, `capacity: 127` y `sizeof(string): 129` (`127 + 2`).
- `"find \"ann\": " + std::to_string(...)` es un `const char *` más un `std::string`, lo cual está permitido; `"a" + "b"` (dos literales) tampoco es C++.

Las funciones de texto del SDK reciben un puntero normal, y `c_str()` y `data()` dan uno: el transpilador quita el `const` cuando el puntero va a una función de C, así que `print_at(10, 40, text.c_str());` funciona tal como está escrito.

### Pasa las cadenas por referencia

Como una copia es el objeto entero, pasar una cadena por valor copia 65 palabras. [`bench.cpp`](examples/ch16-containers/bench.cpp) lo cronometra (las cifras son de la compilación normal; consulta [Lo que cuesta](#lo-que-cuesta) para las demás):

| Operación | Ciclos |
|---|---|
| `byValue(text)`: pasar por valor, devolver por valor | 159 |
| `byRef(text)`: pasar y devolver `const std::string &` | 44 |
| construir `"SCORE " + to_string(1500)` | 896 |

La copia del bloque en sí es barata (pasa por la instrucción de movimiento de bloques de la consola), pero cada copia extra son otras 65 palabras de pila, y la versión por referencia, de 44 ciclos, es además la que no crece con la capacidad. La costumbre es la de C++: `const std::string &` para los parámetros.

Construir texto es la parte cara: 896 ciclos por una etiqueta, alrededor del 0,36 % de los 250.000 ciclos de un fotograma, así que una puntuación dibujada en cada fotograma no es nada, y cien etiquetas reconstruidas en cada fotograma sí. Construye una etiqueta cuando cambie su valor, guárdala en un miembro y dibuja el miembro.

### Límites que conviene conocer

- No hay streams, ni `string_view`, ni cadenas anchas, ni `+` de dos literales; los iteradores son `char *`.
- `stoi` y `stof` reciben solo la cadena; `std::to_string(float)` siempre escribe seis decimales.
- `at()`, `front()`, `substr()` y los demás **no** comprueban los límites ni lanzan excepciones (no hay excepciones); las posiciones fuera de rango se ajustan cuando eso sale barato; si no, el índice es problema tuyo.
- Un literal que tenga que convertirse en cadena **en la condición o el paso de un bucle** es un error, con un mensaje que te dice cómo arreglarlo:

  ```sh
  $ v32c++ -o obj/loopcond.c loopcond.cpp
  semantic error at loopcond.cpp:6: this argument needs converting to 'string', which is not supported in a loop's condition or step -- construct the object in a variable first and pass that
  ---- 1 semantic error(s) in loopcond.cpp ----
  ```
- Una conversión con estilo de función construye una cadena temporal: `std::string(names[i]) + ": "` funciona (la versión 20261128 lo rechazaba como error de sintaxis, y `bench.cpp` sigue declarando una variable y añadiéndole texto, que además es la forma más barata de construir una línea).

## Contenedores

### std::array

`std::array<T, N>` es un struct que contiene `T m_data[N]`. El tipo de elemento puede ser `int`, `float`, `bool`, `char`, cualquier struct, clase, unión o enum, un puntero a uno de ellos, u otro `std::array`; la longitud es un literal entero, una constante definida con `#define` o una constante de enum. Los elementos de tipo clase se construyen cuando se construye el array y se destruyen cuando se destruye. La copia del array entero (`b = a`) es una asignación de struct normal, y `= {1, 2, 3}` lo inicializa.

Existen `size()`, `max_size()`, `empty()`, `front()`, `back()`, `data()`, `begin()`, `end()`, `fill(v)`, `operator[]` y `at(i)`; `at` no comprueba los límites. Dos arrays con el mismo tipo de elemento y la misma longitud escrita de forma distinta son tipos distintos cuando la longitud es una constante con nombre: `std::array<int, MAX>` y `std::array<int, 8>` no coinciden aunque `MAX` valga 8, mientras que un `#define` se expande antes del análisis y no tiene ese problema.

### std::vector

`std::vector<T>` contiene un puntero, un tamaño y una capacidad. `push_back` duplica la capacidad (4, 8, 16, ...), `reserve(n)` reserva por adelantado, `clear()` conserva el almacenamiento, `erase(pos)` e `insert(pos, v)` reciben un `T *` (`v.begin() + i`), y `a = b` copia los elementos. El almacenamiento sale del asignador que usa `new` (el `malloc` del SDK por defecto, o la arena o el recolector con `--alloc`, consulta el [capítulo 8](08-memory.es.md#asignadores)); un montón agotado no se notifica como excepción (no las hay), sino que acaba en un error de CPU ([capítulo 17](17-debugging.es.md#errores-habituales)).

[`containers.cpp`](examples/ch16-containers/containers.cpp) usa los dos con una pequeña clase `Bullet` y una clase `Enemy`:

```cpp
// containers.cpp: std::array y std::vector en Vircon32 (capítulo 16)
#title "Containers"
#version 1.0

#include "video.h"
#include "time.h"
#include <array>
#include <vector>
#include <string>

// Un disparo. Un vector guarda sus elementos como memoria en bruto, así que una
// clase cuyo constructor solo rellena campos (sin destructor) es un buen elemento.
struct Bullet {
    int x;
    int y;
    int dy;
    Bullet(int x, int y, int dy) : x(x), y(y), dy(dy) {}
};

// Un enemigo con constructor: std::array construye cada elemento.
class Enemy {
public:
    int hp;
    int x;
    Enemy() : hp(3), x(0) {}
    bool dead() { return hp <= 0; }
};

std::array<Enemy, 4> enemies;          // ámbito de archivo: se construye al principio de main
std::vector<Bullet> bullets;

int row = 0;
void say(const std::string &s) {
    print_at(10, 10 + row * 20, s.c_str());
    row++;
}

void main() {
    // La capacidad se duplica: 4, 8, 16.
    std::string caps = "capacity:";
    int last = -1;
    for (int i = 0; i < 9; i++) {
        bullets.push_back(Bullet(i * 10, 100, -2));
        if (bullets.capacity() != last) {
            last = bullets.capacity();
            caps += " " + std::to_string(last) + "@" + std::to_string(bullets.size());
        }
    }

    // Borrar mientras se recorre: avanzar solo cuando no se ha borrado nada.
    for (int i = 0; i < bullets.size(); ) {
        if (bullets[i].x % 20 == 0) bullets.erase(bullets.begin() + i);
        else i++;
    }

    // for basado en rango: una referencia cambia el elemento en su sitio.
    for (Bullet &b : bullets) b.y += b.dy;
    int sum = 0;
    for (const Bullet &b : bullets) sum += b.y;

    // std::array de objetos: el constructor se ejecutó para cada elemento.
    enemies[1].hp = 0;
    int alive = 0;
    for (Enemy &e : enemies) if (!e.dead()) alive++;

    while (true) {
        row = 0;
        clear_screen(color_black);
        say(caps);
        say("after erase: size " + std::to_string(bullets.size()));
        say("sum of y: " + std::to_string(sum));
        say("enemies alive: " + std::to_string(alive) + " of " + std::to_string(enemies.size()));
        say("sizeof(Bullet): " + std::to_string((int)sizeof(Bullet)));
        say("sizeof(enemies): " + std::to_string((int)sizeof(enemies)));
        end_frame();
    }
}
```

La salida de abajo es la salida de [`bench.cpp`](examples/ch16-containers/bench.cpp) entero, que se lista aquí completo para que no quede nada sin ver:

<details>
<summary>El programa completo: <code>bench.cpp</code></summary>

```cpp
// bench.cpp: lo que cuestan los contenedores y las cadenas, en ciclos de CPU (capítulo 16)
// Cada prueba se ejecuta dentro de un fotograma y se cronometra con get_cycle_counter();
// los resultados se muestran en pantalla y se guardan en results[] para v32sim --dump.
#title "Container costs"
#version 1.0

#include "video.h"
#include "time.h"
#include <array>
#include <vector>
#include <string>

#define N 200

struct Shot {
    int x;
    int y;
};

int cArray[N];
std::array<int, N> stdArray;
std::vector<int> vec;
Shot pool[64];                // un pool fijo: la alternativa a un vector
int results[10];

std::string byValue(std::string s) { return s; }
const std::string &byRef(const std::string &s) { return s; }

void main() {
    int t, sum;
    for (int i = 0; i < N; i++) { cArray[i] = i; stdArray[i] = i; vec.push_back(i); }

    // 0: sumar N ints de un array de C
    t = get_cycle_counter(); sum = 0;
    for (int i = 0; i < N; i++) sum += cArray[i];
    results[0] = get_cycle_counter() - t;

    // 1: lo mismo desde un std::array, con índice
    t = get_cycle_counter(); sum = 0;
    for (int i = 0; i < stdArray.size(); i++) sum += stdArray[i];
    results[1] = get_cycle_counter() - t;

    // 2: lo mismo desde un std::vector, con índice
    t = get_cycle_counter(); sum = 0;
    for (int i = 0; i < vec.size(); i++) sum += vec[i];
    results[2] = get_cycle_counter() - t;

    // 3: lo mismo desde un std::vector, con for basado en rango
    t = get_cycle_counter(); sum = 0;
    for (int v : vec) sum += v;
    results[3] = get_cycle_counter() - t;

    // 4: 60 llamadas a push_back sobre un vector vacío (crece 4, 8, 16, 32, 64)
    std::vector<Shot> grown;
    t = get_cycle_counter();
    for (int i = 0; i < 60; i++) { Shot s; s.x = i; s.y = i; grown.push_back(s); }
    results[4] = get_cycle_counter() - t;

    // 5: lo mismo después de reserve(60)
    std::vector<Shot> reserved;
    reserved.reserve(60);
    t = get_cycle_counter();
    for (int i = 0; i < 60; i++) { Shot s; s.x = i; s.y = i; reserved.push_back(s); }
    results[5] = get_cycle_counter() - t;

    // 6: los mismos 60 disparos en un pool fijo
    int used = 0;
    t = get_cycle_counter();
    for (int i = 0; i < 60; i++) { pool[used].x = i; pool[used].y = i; used++; }
    results[6] = get_cycle_counter() - t;

    // 7: construir "SCORE 001500" (el scoreLabel de strings.cpp)
    t = get_cycle_counter();
    std::string text = "SCORE ";
    text += std::to_string(1500);
    results[7] = get_cycle_counter() - t;

    // 8: pasar una cadena por valor (copia su cuerpo entero de 65 palabras dos veces)
    t = get_cycle_counter();
    std::string copy = byValue(text);
    results[8] = get_cycle_counter() - t;

    // 9: pasarla por referencia constante
    t = get_cycle_counter();
    const std::string &same = byRef(text);
    sum += same.size();
    results[9] = get_cycle_counter() - t;

    static const char *names[10] = {
        "C array sum", "std::array sum", "std::vector [i] sum", "vector range-for sum",
        "60 push_back", "60 push_back + reserve", "60 into fixed pool",
        "build SCORE text", "string by value", "string by const &" };
    while (true) {
        clear_screen(color_black);
        for (int i = 0; i < 10; i++) {
            std::string line = names[i];
            line += ": " + std::to_string(results[i]);
            print_at(10, 10 + i * 20, line.c_str());
        }
        end_frame();
    }
}
```

</details>

![el programa de contenedores: crecimiento de la capacidad 4@1 8@5 16@9, tamaño 4 tras el borrado, suma 392, 3 de 4 enemigos vivos](images/ch16-containers.png)

Lo que demuestra la pantalla:

- **La capacidad se duplica**: el primer `push_back` reserva 4, el quinto 8, el noveno 16 (`4@1 8@5 16@9`).
- **El bucle de borrado** solo avanza cuando no ha borrado, porque `erase` desplaza hacia abajo los elementos siguientes. De nueve balas con `x = 0, 10, ..., 80` se van las cinco cuya `x` es múltiplo de 20, y quedan cuatro.
- **El `for` basado en rango** con `Bullet &` cambia los elementos en su sitio (`sum of y` es 4 * 98 = 392); se reescribe durante el análisis como el bucle de punteros al que equivale, así que funciona sobre cualquier cosa con `begin()` y `end()` que devuelvan `T *`, o una clase iteradora tuya con `*`, `++` y `!=`. `end()` se pide una sola vez, antes del bucle, así que no añadas ni borres elementos del vector dentro de él. Un array de C normal no puede ser el rango, y el rango se evalúa dos veces, una para `begin()` y otra para `end()`, así que usa una variable, no una llamada a función.
- **`std::array<Enemy, 4>`** en ámbito de archivo se construyó (`hp` es 3) antes de que se ejecutara `main`: las variables globales se construyen al principio de `main`.
- `sizeof(Bullet)` es **3** y `sizeof(enemies)` es **8**: los tamaños se cuentan en palabras, y `Enemy` ocupa dos palabras.

> [!NOTE]
> `bullets.push_back({i * 10, 100, -2});` es un error: `a braced list {...} as a call argument is not supported: build the object first (P p = {1, 2, 3}; v.push_back(p);) or name the type (v.push_back(P(1, 2, 3));)`. Construye el elemento, `Bullet(i * 10, 100, -2)`, que es por lo que `Bullet` tiene un constructor.

### Los accesores se escriben en el sitio

`v[i]` es un operador sobrecargado, y en esta máquina una llamada cuesta una llamada, un retorno y una desreferencia. Para las clases generadas, el transpilador escribe el cuerpo del accesor donde iría la llamada. [`inplace.cpp`](examples/ch16-containers/inplace.cpp) tiene seis líneas:

```cpp
// inplace.cpp: leer el C en que se convierten std::array y std::vector (capítulo 16)
// v32c++ -vv --no-inline-containers -o obj/inplace.c inplace.cpp   muestra las llamadas en su lugar
#include <array>
#include <vector>

std::array<int, 4> a;
std::vector<int> v;

int f(int i) { return a[i] + v[i]; }

void main() {
    v.push_back(1);
    f(0);
}
```

El C generado para `f` es una indexación de arrays normal:

```c
int f__int(int i)
{
    {
        int __v32_ret_tmp0 = (a.m_data[i] + v.m_data[i]);
        return __v32_ret_tmp0;
    }
}
```

y con `--no-inline-containers`, que mantiene cada accesor como una llamada (útil para leer el C generado junto a la clase de la que salió, y para nada más):

```c
int f__int(int i)
{
    {
        int __v32_ret_tmp0 = ((*array_int_4__op_index__int((&a), i)) + (*vector_int__op_index__int((&v), i)));
        return __v32_ret_tmp0;
    }
}
```

Lo mismo vale para `size()`, `empty()`, `front()`, `back()`, `data()`, `begin()`, `end()` y `capacity()`. Todo lo que modifica el contenedor (`push_back`, `erase`, `resize`, `insert`) sigue siendo una llamada. Un accesor que mencionaría el contenedor dos veces, o ninguna, solo se escribe en el sitio cuando la expresión del contenedor no contiene ninguna llamada: `makeList().back()` conserva su llamada, así que `makeList()` se ejecuta una sola vez.

### Trampas

- **Los elementos son memoria en bruto.** Un vector copia los elementos con una asignación normal y nunca ejecuta el constructor ni el destructor de un elemento. Los números, los punteros, los structs simples y las clases cuyo constructor solo rellena campos se comportan como se espera, funciones virtuales incluidas. Una clase con *destructor* provoca un aviso, y el aviso lo cuenta todo:

  ```sh
  $ v32c++ -o obj/vecdtor.c vecdtor.cpp
  vecdtor.cpp:9: warning: std::vector<Res>: Res has a destructor, but a std::vector does not
        run it for its elements (they are copied in and dropped as raw memory).
        Whatever the destructor releases is yours to release, or hold pointers:
        std::vector<Res *>. [-Wvector-destructor]
  ```

  Guarda punteros (`std::vector<Enemy *>`) para esas clases, o convierte el aviso en error con `--warn-error=vector-destructor`.
- **Se rechazan las copias que no sean `a = b`.** Sin constructores de copia, cada una dejaría dos vectores dueños de un mismo búfer:

  ```sh
  $ v32c++ -o obj/vecbyval.c vecbyval.cpp
  vecbyval.cpp:3: error: a std::vector can't be passed by value (it would share its storage with the original): pass a reference, `std::vector<T> &`
  vecbyval.cpp:6: error: a std::vector can't be initialized from another value: declare it empty, then assign (`b = a;` copies the elements) or push_back
  ---- parse failed for vecbyval.cpp ----
  ```
- **Una referencia a un elemento de un vector muere cuando el vector crece**, exactamente igual que en C++, pero aquí nada se cuelga: [`bugs/dangling.cpp`](examples/ch17-debugging/bugs/dangling.cpp) escribe a través de una referencia obsoleta y la escritura se pierde (el capítulo 17 lo muestra). Usa un índice, o haz antes `reserve`.
- **`std::vector<std::vector<int> >`** necesita el espacio entre los dos `>` (aquí `>>` es el operador de desplazamiento), y los vectores interiores son memoria en bruto como cualquier otro elemento: no se construyen.
- Crecer copia todos los elementos, así que usa `reserve(n)` cuando conozcas el tamaño.

## Arrays fijos

La alternativa es un array normal dentro de una clase, con un contador. [`fixedpool.cpp`](examples/ch16-containers/fixedpool.cpp) tiene la forma a la que acaba llegando la mayor parte del código de juegos en esta máquina:

```cpp
// fixedpool.cpp: un pool de capacidad fija, la alternativa a std::vector con un array normal
#title "Fixed pool"
#version 1.0

#include "video.h"
#include "time.h"
#include <string>

#define MAX_SHOTS 8

struct Shot {
    int x;
    int y;
    int dy;
};

// Hasta MAX_SHOTS disparos en un array que vive dentro del objeto.
// No se reserva nada, nada puede fallar a medias, y quitar un disparo
// es intercambiarlo con el último (el orden no importa para las balas).
class ShotPool {
public:
    ShotPool() : count(0) {}

    bool add(int x, int y, int dy) {
        if (count == MAX_SHOTS) return false;       // lleno: quien llama decide
        shots[count].x = x;
        shots[count].y = y;
        shots[count].dy = dy;
        count++;
        return true;
    }

    void update() {
        for (int i = 0; i < count; ) {
            shots[i].y += shots[i].dy;
            if (shots[i].y < 40) {                  // fuera por arriba: quitar con intercambio
                count--;
                shots[i] = shots[count];
            } else {
                i++;
            }
        }
    }

    int size() { return count; }
    Shot &at(int i) { return shots[i]; }

private:
    Shot shots[MAX_SHOTS];
    int count;
};

ShotPool pool;

void main() {
    int frame = 0;
    int refused = 0;
    while (true) {
        if (frame % 10 == 0 && !pool.add(100 + frame, 300, -4)) refused++;
        pool.update();

        clear_screen(color_black);
        for (int i = 0; i < pool.size(); i++) {
            Shot &s = pool.at(i);
            print_at(s.x, s.y, "^");
        }
        std::string info = "shots: " + std::to_string(pool.size());
        info += "  refused: " + std::to_string(refused);
        print_at(10, 10, info.c_str());
        end_frame();
        frame++;
    }
}
```

![disparos subiendo por la pantalla desde un pool fijo de ocho](images/ch16-fixedpool.png)

Por qué este suele ser el mejor diseño:

- **Sin montón.** El pool forma parte de lo que sea su dueño (una variable global, un miembro, una variable local de `main`). No se reserva nada, nada crece, nada se fragmenta, y el uso de memoria del programa es el mismo en el fotograma 1 y en el 100.000. Un juego que nunca debe quedarse sin memoria a mitad de un nivel quiere esta propiedad más que poder cambiar de tamaño.
- **Un pool lleno es una decisión, no un cuelgue.** `add` devuelve `false` cuando el array está lleno y quien llama elige: descartar el disparo, sustituir el más antiguo, contarlo (`refused`). Un vector reservaría más, o con el montón agotado fallaría con un error de CPU, no con un valor que puedas comprobar (capítulo [17](17-debugging.es.md#errores-habituales)).
- **Quitar con intercambio** (`shots[i] = shots[count]` después de `count--`) es O(1) y mantiene los disparos vivos agrupados al principio, a costa del orden, que las balas no necesitan. El `erase` de un vector desplaza todo lo que va después del elemento.
- **El coste se ve en el código fuente.** El bucle toca `count` elementos y no se ejecuta ningún código oculto (la sección siguiente tiene las cifras).

El límite es el que tú elegiste: ocho disparos. Elígelo a partir del diseño (lo máximo que puede disparar el jugador en lo que dura un disparo), no por miedo. El [capítulo 8](08-memory.es.md#pools-de-objetos) construye la misma idea para objetos con constructores y funciones virtuales, y los juegos de los capítulos [13](13-tutorial-pong.es.md) a [15](15-tutorial-scroller.es.md) usan pools como este.

## Lo que cuesta

[`bench.cpp`](examples/ch16-containers/bench.cpp) ejecuta cada prueba dentro de un fotograma y la cronometra con `get_cycle_counter()`. Las pruebas de arrays suman 200 `int`; las de vectores añaden 60 structs `Shot` de dos palabras. El programa también muestra las cifras en pantalla:

![la pantalla de tiempos de bench.cpp](images/ch16-bench.png)

Ciclos de la prueba completa, en tres compilaciones del mismo código fuente: el cartucho normal, el cartucho `v32opt -O3` que `Make.sh` compila a su lado (`bin/benchOpt.v32`), y la compilación normal con `--no-inline-containers`.

| Prueba | Normal | Opt | `--no-inline-containers` |
|---|---:|---:|---:|
| sumar 200 ints, array de C | 3017 | 2808 | 3017 |
| sumar 200 ints, `std::array`, `a[i]` y `a.size()` | 3017 | 2808 | 9231 |
| sumar 200 ints, `std::vector`, `v[i]` y `v.size()` | 3218 | 3009 | 10235 |
| sumar 200 ints, `std::vector`, `for` basado en rango | 3022 | 2614 | 3054 |
| 60 `push_back`, sin `reserve` | 5517 | 5361 | 5517 |
| 60 `push_back` tras `reserve(60)` | 2955 | 2887 | 2955 |
| 60 añadidos a un array fijo | 1515 | 1447 | 1515 |
| construir `"SCORE " + to_string(1500)` | 896 | 814 | 896 |
| cadena por valor / por `const &` | 159 / 44 | 151 / 31 | 159 / 44 |

Lo que dice la tabla:

- **Los accesores en el sitio hacen que `std::array` sea tan rápido como un array de C** (3017 frente a 3017, unos 15 ciclos por elemento, casi todo el bucle y la carga). El vector paga un poco por leer `m_data` a través de un puntero (3218). Sin la reescritura en el sitio, los mismos bucles son tres veces más lentos (9231, 10235): esta es la optimización que hace que los contenedores sean utilizables, y está activada por defecto.
- **El `for` basado en rango es la forma más rápida de recorrer un vector**: pide `end()` una vez y luego avanza un puntero, 3022 frente a 3218 del bucle con índice, y 2614 frente a 3009 tras `v32opt -O3`. Usa el índice cuando lo necesites, o cuando el bucle añada o borre elementos.
- **Crecer cuesta.** Sesenta llamadas a `push_back` sin `reserve` tardan 5517 ciclos; tras `reserve(60)`, 2955, casi la mitad. Cada paso de crecimiento (4, 8, 16, 32, 64) reserva, copia y libera. Añadir a un array fijo tarda 1515: unos 25 ciclos por elemento, frente a unos 49 de un vector con reserva, donde cada `push_back` es una llamada.
- **El optimizador ayuda aquí un pequeño porcentaje** (un 7 % en los bucles simples), no más: este código es tráfico de memoria y control de bucles, que `v32opt` no puede eliminar. El capítulo [18](18-advanced-features.es.md#rendimiento) examina en qué sí ayuda.
- **El texto es la parte cara de un fotograma típico.** Perfilar la prueba de rendimiento con la opción `--profile-by=function` de v32sim (capítulo [18](18-advanced-features.es.md#rendimiento)) muestra `string__append__char_ptr`, `print_at` y `std__to_string__int` en lo más alto: el código de visualización que imprime los resultados cuesta más que el código que se está midiendo.

## Cómo elegir

| Necesitas | Usa | Porque |
|---|---|---|
| Un número fijo de cosas conocido en tiempo de compilación (4 búnkeres, 8 ranuras) | `std::array<T, N>` o un `T a[N]` normal | la misma velocidad que un array de C, los límites en el tipo, se puede copiar entero |
| Un pool con un máximo (balas, partículas, enemigos) | un array fijo en una clase con `count` | sin montón, un pool lleno se gestiona a la vista, quitar con intercambio |
| Una lista de tamaño desconocido que cambia poco (los objetos recogibles de un nivel, cargados una vez) | `std::vector<T>` con `reserve` | el código más sencillo; una sola reserva |
| Una lista que crece y encoge en cada fotograma | un pool fijo, o un vector con `reserve` hasta el máximo y `clear()` | cada paso de crecimiento cuesta reservas y copias |
| Objetos con destructores, o de una jerarquía de clases | `std::vector<T *>` o un array de punteros, cuyos dueños están en otra parte | un vector nunca ejecuta los destructores de los elementos |
| Texto corto que cambia poco (etiquetas, nombres) | `std::string` en un miembro, pasado como `const std::string &` | copias independientes, nunca reserva memoria |
| Muchas cadenas, o cadenas largas | `const char *` a la ROM, o un `V32_STRING_CAPACITY` menor | cada cadena ocupa `capacity + 2` palabras, sea cual sea su longitud |
| Un mapa o un conjunto | un array ordenado y una búsqueda binaria, o una pequeña tabla hash escrita por ti | la biblioteca no tiene ninguno |

Todo esto es C generado normal. Cuando un contenedor haga algo que no esperas, lee la clase generada (`-vv`, capítulo [17](17-debugging.es.md)) en lugar de adivinar: es corta, está en tu carpeta `obj/` y es el código que se ejecuta.

---

← [15. Tutorial: un scroller](15-tutorial-scroller.es.md) · [Índice](README.es.md) · [17. Depuración](17-debugging.es.md) →
