[English](08-memory.md) | **Español** | [Français](08-memory.fr.md)

# 8. Memoria

C++ facilita reservar memoria: `new Enemy`, `std::vector`, una cadena que crece. En una consola con 4 millones de palabras de RAM, un fotograma fijo de 250.000 ciclos y
sin sistema operativo, la pregunta útil es **dónde vive cada objeto, cuánto cuesta cada forma de crear uno, y
qué pasa después con la memoria**. Este capítulo recorre los tres sitios (ámbito de archivo, la pila, el montón), muestra `new`, `delete` y los arrays de objetos
y en qué se convierten, mide el montón, explica los tres asignadores que puede generar v32cxx (`--alloc=malloc|arena|gc`) y termina con la técnica en la que acaban
la mayoría de los juegos reales: los **pools de objetos**, para que no se reserve nada mientras el juego se ejecuta.

Necesitas los capítulos [6](06-classes-and-objects.es.md) y [7](07-inheritance-and-virtual.es.md). Los programas están en
[`examples/ch08-memory/`](examples/ch08-memory/README.es.md); compílalos como antes. Los que necesitan un asignador lo dicen en su primer comentario
(`v32c++ --alloc=arena arena.cpp`).

## Contenido

- [Dónde viven los objetos](#dónde-viven-los-objetos)
- [new y delete](#new-y-delete)
- [Medir el montón](#medir-el-montón)
- [Asignadores](#asignadores)
- [Pools de objetos](#pools-de-objetos)
- [Las reglas para un juego](#las-reglas-para-un-juego)
- [Resumen](#resumen)

## Dónde viven los objetos

La RAM son 4M palabras, de `0x00000000` a `0x003FFFFF` ([mapa de memoria](../asmref.es.md#mapa-de-memoria-de-vircon32)). El SDK y el código generado la reparten por convención:

```text
0x000000  +--------------------+
          | globals, file-scope|   variables y objetos, colocados por el compilador,
          | objects, strings   |   desde la dirección 0 hacia arriba
          +--------------------+
0x100000  | heap               |   el malloc/free del SDK: 2M palabras (misc.h: malloc_start_address)
          |                    |
0x2FFFFF  +--------------------+
          | stack              |   crece HACIA ABAJO desde lo alto de la RAM:
          |                    |   locales, parámetros, direcciones de retorno
0x3FFFFF  +--------------------+
```

`where.cpp` imprime una dirección de cada tipo:

```cpp
// where.cpp: dónde viven los objetos: ámbito de archivo, la pila y el montón
#title "where"
#include "../ch05-language/show.hpp"
#include "heap.hpp"

class Thing {
public:
    int a;
    int b;
    Thing() : a(1), b(2) { }
};

int plain_global = 5;                   // una variable global
Thing global_thing;                     // un objeto global (construido al principio de main)
Thing global_array[4];                  // un array de objetos globales

void deeper(int depth) {
    Thing local;                        // un objeto en la pila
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

Cómo leerlo:

- **Ámbito de archivo** (globales, objetos globales, arrays globales): cerca de la dirección 0 (`0x4B4` aquí, tras las variables y los datos de cadenas del propio programa). El
  almacenamiento existe durante toda la ejecución; los objetos con constructores se construyen al principio de `main`
  ([capítulo 6](06-classes-and-objects.es.md#constructores-y-destructores)). No cuesta nada en tiempo de ejecución, y su tamaño queda fijado al compilar. **Aquí es donde
  debería vivir la mayor parte del estado del juego**: no puede fallar, no puede tener fugas y nunca se fragmenta.
- **La pila** (locales): en lo alto de la RAM, creciendo hacia abajo. Cada llamada baja el puntero de pila en las locales de la función llamada más la dirección de retorno; las tres llamadas a
  `deeper()` movieron la local de `0x3FFFEC` a `0x3FFFD5`, **23 palabras para tres llamadas** de una función con una local de dos palabras. Crear un objeto local son unas pocas
  instrucciones más su constructor ([capítulo 6](06-classes-and-objects.es.md#el-coste-de-this)), y destruirlo es la llamada al destructor. No pongas arrays grandes en la
  pila: nada impide que la pila crezca hacia abajo hasta meterse en el montón (la consola lanza `StackOverflow` solo en la dirección 0).
- **El montón** (`new`, `malloc`, `std::vector` y el `std::string` que no reserva memoria): el asignador del SDK en `misc.h`, que sirve 2M palabras
  de `0x100000` a `0x2FFFFF`. Fíjate en las direcciones: los bloques se entregan desde **arriba** de esa región hacia abajo.

Una regla práctica de qué va dónde:

| Objeto | Ponlo en | Por qué |
|---|---|---|
| el juego, el mundo, los objetos de escena, los pools | ámbito de archivo | uno de cada, vive toda la ejecución |
| un `Vec2`, un temporal, una guarda como `Tint` | la pila | con ámbito, lo libera la llave de cierre |
| algo cuyo número o tiempo de vida no se conoce al compilar | el montón, o un pool | la única opción |

## new y delete

`new T(args)` reserva `sizeof(T)` palabras del montón y llama al constructor; `delete p` llama al destructor (a través de la vtable si es virtual) y libera las
palabras. `new T[n]` construye `n` elementos, en orden, y `delete[]` los destruye empezando por el último. Todo ello es C generado (de
`where.cpp`; sin los comentarios de `-vv`):

```c
Thing *v32_new_Thing(void)                         // más o menos: new Thing()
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

Detalles que conviene saber, todos del README de v32cxx:

- `new T[n]` de una clase con destructor reserva **una palabra más** delante de los elementos para recordar `n`, de modo que `delete[]` pueda destruirlos (`new int[100]`, un array
  simple, no tiene cabecera). Un `delete` de un array reservado con `new[]`, o un `delete[]` de un solo objeto, es el mismo error que en C++: emparéjalos.
- `new T[n]{a, b}` construye los primeros elementos a partir de la lista y construye por defecto el resto. `n` puede ser un valor de tiempo de ejecución (incluido 0).
- `new int`, `new float` y `new Node *` reservan una palabra y `delete` la libera.
- **`new` no puede fallar de forma visible**: el `malloc` del SDK devuelve `NULL` (-1) cuando el montón está lleno y v32cxx no lo comprueba; con `--alloc=arena` o `gc`, quedarse sin memoria imprime
  `OUT OF MEMORY` en la pantalla y se detiene. En ambos casos, un pool evita la cuestión.
- Una clase con constructor se inicializa con él; las formas de inicialización por valor `new T()`, `new T[n]()` y `new T[n]{}` ponen a cero lo que crean.

### Arrays de objetos

`Thing global_array[4];` en el ámbito de archivo, `Thing local[4];` en la pila y `new Thing[4]` en el montón llaman todos al constructor por defecto de cada elemento, en orden
(y a los destructores en orden inverso). Una clase **sin constructor por defecto** no puede estar en un array sin inicializador: escribe los elementos de forma explícita
(`Ball balls[3] = { Ball(...), Ball(...), Ball(...) }`, como hace `vec2_demo.cpp`) o dale uno. Un array fijo **miembro** de una clase se construye cuando se construye la clase,
y eso es lo que hace que un pool sea un único objeto (más abajo).

## Medir el montón

El montón del SDK es una lista doblemente enlazada de bloques, cada uno con una cabecera de **cuatro palabras** (anterior, siguiente, tamaño, indicador de libre) delante de sus datos, y `malloc_first_block` apunta al primero. Como
`misc.h` es una cabecera normal, un programa puede recorrer la lista e informar de cuánto se usa. Eso es [`heap.hpp`](examples/ch08-memory/heap.hpp):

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

(`heap_free()` y `heap_blocks()` son el mismo bucle sumando los bloques libres y contando.) De `where.cpp`:

- tres reservas (`new Thing`: 2 palabras, `new int[100]`: 100, `new Thing[4]`: 8) dieron **4 bloques** y **122 palabras** en uso: 2 + 100 + 8 más 3 x 4 palabras de cabeceras.
  El cuarto bloque es el espacio libre que queda.
- tras los tres delete: **1 bloque**, 0 en uso, 2.097.152 libres: al liberar se fusionaron todos los vecinos de nuevo en un único bloque libre.

Ahí se esconden dos costes: una **cabecera de 4 palabras por reserva** (un `Thing` de dos palabras ocupa en realidad 6), y un malloc que tiene que **buscar** en la lista (`new + delete` de un objeto pequeño cuesta
215 ciclos, más abajo). Un juego que reserva miles de objetos diminutos paga ambos.

## Asignadores

Por defecto, `new`, `new[]` y los búferes de los vectores llaman al `malloc` y al `free` del SDK, que es lo que reflejan los números de arriba. En su lugar, v32cxx puede generar **su propio
asignador** detrás de `new`, elegido al transpilar: `--alloc=malloc` (el predeterminado), `--alloc=arena` o `--alloc=gc`, con `--heap-words=N` (por defecto 262.144 palabras) para dimensionar
la arena o el montón del recolector. Los tres se adaptan a tres tipos de programa. Los programas de abajo muestran cada uno; `bench8.cpp` los cronometra.

### El predeterminado: malloc

Un asignador de propósito general: cualquier tamaño, cualquier orden de liberación, primer ajuste (*first fit*), fusión de vecinos. Sus puntos débiles son los de cualquier `malloc`: una búsqueda en cada llamada, 4 palabras de cabecera y la **fragmentación** (espacio libre
partido en trozos demasiado pequeños para usarse) si reservas y liberas en un orden cambiante durante mucho tiempo. `frame_alloc.cpp` ejecuta tres patrones de 100 balas cada uno e imprime el montón (los números son `bloques x 10000 + palabras en uso`):

```cpp
int main() {
    show::add("(blocks * 10000 + words in use)");
    report("start");

    // 1. una fuga: una Bullet por fotograma, nunca borrada
    for (int f = 0; f < Frames; f++) {
        Bullet *b = new Bullet();
        b->x = f;
    }
    report("1. leaked 100 Bullets");

    // 2. rotación: reservar y liberar en un orden distinto cada fotograma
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

    // 3. el pool: el mismo tráfico, sin montón en absoluto
    for (int f = 0; f < Frames; f++) {
        Bullet *b = pool.spawn();
        if (b) { b->x = f; pool.release(b); }
    }
    report("3. pool: 100 spawn + release");
    show::forever();
    return 0;
}
```

La salida de abajo es la salida de todo [`bench8.cpp`](examples/ch08-memory/bench8.cpp), que se lista aquí completo para que no quede nada sin ver:

<details>
<summary>El programa completo: <code>bench8.cpp</code></summary>

```cpp
// bench8.cpp: lo que cuesta reservar una Bullet: montón, arena, recolector, pool, pila
// compílalo tres veces: v32c++ bench8.cpp, v32c++ --alloc=arena bench8.cpp, v32c++ --alloc=gc bench8.cpp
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

- la **fuga**: un `new Bullet` por fotograma que nunca se borra dejó 101 bloques (las 100 balas y el resto libre) y 900 palabras en uso (9 por bala: 5 + 4 de cabecera), y nada las liberará nunca. Una bala perdida por fotograma son
  **540 palabras por segundo, 32.400 por minuto**: cerca del 1,5 % del montón por minuto, y el montón se acaba en poco más de una hora;
- la **rotación** (una bala distinta sustituida cada fotograma) terminó con 106 bloques: las 100 perdidas, las 4 vivas y 2 huecos libres entre ellas (936 palabras en uso, siendo las 36 extra las 4 balas vivas); tras borrar las
  cuatro últimas, el montón volvió a los 101 bloques y 900 palabras de la fuga, fusionado;
- el **pool** dejó el montón exactamente como estaba: 0 palabras reservadas.

### `--alloc=arena`: avanzar un puntero y liberar en bloque

```sh
$ v32c++ --alloc=arena arena.cpp
```

La arena toma un bloque de `--heap-words` palabras del `malloc` del SDK al principio de `main` y sirve cada `new` moviendo un puntero. **No se libera nada uno a
uno**; `delete` ejecuta el destructor y conserva el espacio, y devuelves la memoria en bloque con `<v32/memory.hpp>`:

```cpp
// arena.cpp: memoria temporal por fotograma con --alloc=arena (compilar: v32c++ --alloc=arena arena.cpp)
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

    int level = v32::arena_mark();                  // el principio de "un nivel"
    Particle *boss = new Particle(1, 2);
    show::add("after one level object, used: ", v32::arena_used());

    for (int frame = 0; frame < 3; frame++) {
        int mark = v32::arena_mark();               // el principio de un fotograma
        for (int i = 0; i < 10; i++) {
            Particle *p = new Particle(i, frame);   // objetos temporales: nunca se borran
            p->x++;
        }
        show::add("  frame: used inside = ", v32::arena_used());
        v32::arena_release(mark);                   // todo lo posterior a `mark` desaparece
        show::add("  frame: used after release = ", v32::arena_used());
    }
    show::add("destructors run so far: ", destroyed);

    v32::arena_release(level);                      // el nivel ha terminado: boss también se va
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

`arena_mark()` devuelve un marcador, y `arena_release(mark)` libera todo lo reservado desde él **y ejecuta los destructores de los objetos que siguen vivos ahí, del más nuevo al más antiguo**
(30 partículas temporales y luego el jefe: 31 destructores; un objeto al que ya hiciste `delete` no se destruye dos veces). La estructura de un juego sale sola: **una marca al principio de un
nivel y otra al principio de un fotograma**. Todo lo que reserva un fotograma (una lista temporal, un `std::vector` que crece, un objeto temporal) desaparece con una llamada; todo lo que reserva un
nivel desaparece cuando el nivel termina. El sobrecoste se ve en los números: cada `Particle` de 2 palabras ocupó 6, siendo las 4 de más el registro de contabilidad de la arena, y **un `std::vector` que crece reserva de nuevo y
copia, y el búfer antiguo solo se recupera con la liberación**. Otras llamadas: `arena_reset()`, `arena_used()`, `arena_free()` (en palabras).

Úsala cuando la memoria tiene un ámbito natural: por fotograma, por nivel, por escena.

### `--alloc=gc`: un recolector de basura

```sh
$ v32c++ --alloc=gc gc.cpp
```

El mismo gancho, respaldado por un **recolector conservador de marcado y barrido (*mark-and-sweep*)**: no hace falta hacer `delete` de nada (`delete` sigue funcionando y libera al instante). Las raíces del recolector son los punteros,
objetos y arrays de ámbito de archivo que pueden contener uno, y la pila de la máquina con los registros; cualquier palabra que apunte dentro de un bloque mantiene vivo el bloque.

```cpp
// gc.cpp: un montón con recolección de basura con --alloc=gc (compilar: v32c++ --alloc=gc gc.cpp)
#title "gc"
#include "../ch05-language/show.hpp"
#include <v32/memory.hpp>

class Node {
public:
    int value;
    Node *next;
    Node(int v, Node *n) : value(v), next(n) { }
};

Node *keep = 0;                          // una raíz: se exploran los punteros de ámbito de archivo

int main() {
    show::add("gc words in use at start: ", v32::gc_used());

    keep = new Node(1, nullptr);               // alcanzable: sobrevive a todas las recolecciones
    for (int i = 0; i < 1000; i++) {
        Node *garbage = new Node(i, keep);   // se descarta en la siguiente pasada: inalcanzable
        garbage->value++;
    }
    show::add("after 1000 allocations: ", v32::gc_used());
    show::add("  collections so far: ", v32::gc_collections());

    v32::gc_collect();                   // una vez por fotograma, en un momento tranquilo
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

Mil reservas usaron 6.006 palabras sin que se hubiera ejecutado aún ninguna recolección (el umbral es una cuarta parte del montón); después, `gc_collect()` liberó todo lo que era inalcanzable y conservó el
nodo al que apunta el global `keep`: quedan 12 palabras (ese nodo y lo que el examen conservador todavía encuentre referenciado). También se ejecuta una recolección cuando una reserva no encuentra sitio, y tras `--gc-threshold=N` palabras.

Los límites que hay que tener en cuenta al diseñar: **una recolección es una pausa** (llama tú a `gc_collect()` en un momento tranquilo, una vez por fotograma, o acepta que ocurrirá en cualquier reserva); **un
objeto que se recolecta no recibe destructor** (así que no hay RAII para lo que libera el recolector); un entero que parece una dirección del montón mantiene vivo un bloque muerto; `gc_used()`, `gc_free()` y `gc_collections()` informan del estado.

### Lo que cuestan

`bench8.cpp` cronometra cuatro operaciones, compilado una vez por asignador (ciclos por operación):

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

| por operación (ciclos) | malloc | arena | gc |
|---|---|---|---|
| `new Bullet` y luego `delete` | 215 | 90 | 350 |
| `new Bullet`, conservado | 146 | 81 | 201 |
| `spawn()` + `release()` del pool | 56 | 56 | 56 |
| `Bullet b;` en la pila | 31 | 31 | 31 |

El pool y la pila no dependen del asignador. El `new` de la arena es la reserva en el montón más barata (avanzar un puntero más la contabilidad de la lista de destructores), el `malloc`
del SDK queda en medio y el del recolector es el más caro (y su `delete` sigue liberando al instante); **tomar un objeto de un pool es de dos a cuatro veces más barato que cualquiera de ellos**, y un objeto
en la pila más barato aún. Elige el asignador según la forma del programa, y aun así mantén el tráfico por fotograma fuera del montón.

| Asignador | Elígelo cuando | Cuidado con |
|---|---|---|
| `malloc` (predeterminado) | pocas reservas de larga vida; quieres el comportamiento del SDK | fragmentación, cabeceras de 4 palabras, tiempo de búsqueda |
| `arena` | la memoria tiene un ámbito (fotograma, nivel, escena) | no hay liberación individual; el tamaño de la arena es fijo |
| `gc` | prototipos; grafos de objetos sin un propietario claro | pausas; sin destructores para los objetos recolectados; montón fijo |

> [!NOTE]
> `--alloc=arena` y `--alloc=gc` redirigen solo lo que genera v32cxx (`new`, `new[]`, los búferes de `std::vector`). Tus propias llamadas a `malloc` y `v32::HeapBlock`
> siguen usando el montón del SDK, e incluir `<v32/memory.hpp>` sin uno de esos indicadores es un error de compilación. Pasa el indicador a `v32c++`; el `Make.sh` generado
> lo recuerda.

## Pools de objetos

La estrategia en la que acaban la mayoría de los juegos es no reservar nada durante la partida. Un **pool** posee un array fijo de objetos, construido una sola vez; "crear" uno consiste en encontrar una ranura sin usar y marcarla
como activa, y "destruirlo" consiste en marcarla como libre. Sin `malloc`, sin fragmentación, sin sorpresas de `OUT OF MEMORY`, con un límite estricto elegido por ti y (como mostró la tabla) la operación más barata de todas.

[`pool.cpp`](examples/ch08-memory/pool.cpp) dispara un chorro de balas desde el centro de la pantalla. La clase es toda la técnica:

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

    // devuelve una bala para rellenar, o 0 cuando todas están en uso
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

y el bucle principal del programa y su captura de pantalla:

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

![pool.cpp: 22 balas en vuelo, y 0 palabras de montón en uso](images/ch08-pool.png)

El contador de la esquina es `heap_used()` medido respecto al valor del principio: se queda en **0** por mucho que dure el programa, mientras `active` sube y baja a medida que las
balas salen de la pantalla y sus ranuras se reciclan.

Aspectos de diseño:

- El array es un **miembro** del pool, así que se construye (se ejecuta cada constructor `Bullet()`) cuando se construye el pool, en el ámbito de archivo, al principio de `main`. El almacenamiento forma parte de los datos globales: no hay reserva.
- `spawn()` devuelve un puntero a una ranura, o `0` cuando el pool está lleno: **decide qué significa un pool lleno** (descartar el disparo, sustituir el más antiguo, subir el límite) en lugar de dejar que sea
  un accidente. Después, la ranura encontrada se inicializa por asignación: como el constructor se ejecutó una vez al principio, `spawn()` debe asignar **todos** los campos que necesita una bala nueva.
- Buscar una ranura libre es un recorrido lineal: con 32 ranuras es barato (el `spawn() + release()` de la prueba son 56 ciclos con 8). Para cientos de ranuras, mantén una **lista libre** (un array de índices libres, o un campo `next_free` en cada ranura) para que `spawn()` sea de tiempo constante.
- **Pools polimórficos**: un pool de una clase base no puede guardar objetos derivados por valor (se rebanarían). O bien haces un pool por cada tipo concreto (`BulletPool`, `EnemyPool`), o bien
  mantienes ranuras `Entity *` que apuntan a arrays de cada tipo.
- Los pools eliminan también la cuestión del destructor: un objeto que nunca se destruye no necesita destructor, y un método de reinicio sustituye tanto al constructor como al destructor para reutilizarlo.

## Las reglas para un juego

1. **Prefiere el ámbito de archivo.** Reserva el mundo, los pools y las escenas de forma estática. Es lo más rápido, lo más simple y lo único que no se puede agotar.
2. **Nada de `new` en el bucle de fotogramas.** Reserva al arrancar o cuando se crea una escena; usa pools para las cosas que aparecen y desaparecen durante la partida. Un `new` en `update()` es lo primero que hay que quitar cuando un juego se ralentiza
   o se queda sin memoria.
3. **Si tienes que reservar por fotograma, usa una arena** y libera con la marca del fotograma; o construye el búfer una vez y reutilízalo.
4. **Libera lo que reservas, en la misma capa que lo reservó**: quien llama a `new` escribe el `delete` correspondiente, o es dueño de la marca de la arena.
5. **No copies objetos propietarios** ([capítulo 6](06-classes-and-objects.es.md#copiar)); pasa punteros y referencias.
6. **Conoce tus números**: 2M palabras de montón, 4 palabras por cabecera de bloque, unos 150 a 215 ciclos por `new`, 56 por una ranura de pool. Mide con `heap_used()` (o con el
   `arena_used()`/`gc_used()` propio del asignador) en el mismo punto del bucle de juego: no debe crecer de un minuto al siguiente. Haz una gráfica, o imprímelo en una esquina como hace `pool.cpp`.
7. **Mantén las cadenas y los vectores fuera del bucle.** Un `std::string` son 65 palabras que se copian enteras; un `std::vector` que crece reserva memoria ([capítulo 16](16-containers-strings-and-generics.es.md)).

## Resumen

- Tres hogares: el ámbito de archivo (el mejor), la pila (con ámbito, pequeña), el montón (`new`, `malloc`, vectores; 2M palabras, 4 palabras de cabecera por bloque).
- `new`/`delete` son funciones generadas alrededor de `malloc`/`free` y el constructor/destructor; `new[]` de una clase con destructor guarda una palabra de recuento.
- `--alloc=arena` (reserva avanzando un puntero, liberación en bloque con `arena_mark`/`arena_release`, se ejecutan los destructores) y `--alloc=gc` (un recolector de marcado y barrido, `gc_collect()` una vez por fotograma) sustituyen al
  asignador del SDK detrás de `new`.
- Medido: `new` + `delete` 215 ciclos (malloc), 90 (arena), 350 (gc); una ranura de pool, 56; un objeto en la pila, 31.
- El montón se puede medir recorriendo `malloc_first_block`: hazlo, y asegúrate de que la cifra se mantiene plana.
- Pools: arrays fijos de objetos reutilizables; ninguna reserva durante la partida.

Siguiente: los capítulos de la caja de herramientas se apoyan en estas piezas, empezando por el [bucle de juego y las escenas](09-game-loop-and-scenes.es.md).

---

← [7. Herencia y funciones virtuales](07-inheritance-and-virtual.es.md) · [Índice](README.es.md) · [9. Bucle de juego y escenas](09-game-loop-and-scenes.es.md) →
