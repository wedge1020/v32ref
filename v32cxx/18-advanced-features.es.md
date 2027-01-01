[English](18-advanced-features.md) | **Español** | [Français](18-advanced-features.fr.md)

# 18. Funciones avanzadas

Los capítulos anteriores usaron v32cxx como lo harán la mayoría de los programas: clases de C++, el SDK, un solo archivo fuente, el compilador oficial. Este capítulo trata todo lo que hay alrededor: la entrada en **C** puro y cómo se encuentran C y C++, **varios archivos** y **bibliotecas**, **ensamblador en línea**, **tipos `native`** para los structs de las cabeceras de C, **`--yield-points`** para cálculos largos, compilar una **BIOS** en lugar de un cartucho, soporte de **teclado y ratón** (v32io), el backend **v32cc** y lo que cuestan las construcciones de C++.

Necesitas los capítulos [3](03-hello-world.es.md) y [4](04-the-build-pipeline.es.md) (compilar) y el [17](17-debugging.es.md) (leer los diagnósticos y el C generado). Los programas están en [`examples/ch18-advanced/`](examples/ch18-advanced/). Todo se ejecutó con v32cxx 20270101-release, v32cc 20270101-release, v32as 20270101-release, v32opt y v32sim 20270101-release, las DevTools oficiales v26.11.05 y la StandardBios (`$BIOS` es la ruta de su `StandardBios.v32`).

## Contenido

- [Mezclar C y C++](#mezclar-c-y-c)
- [Bibliotecas](#bibliotecas)
- [Ensamblador en línea](#ensamblador-en-línea)
- [Tipos nativos](#tipos-nativos)
- [Cálculos largos: --yield-points](#cálculos-largos---yield-points)
- [Compilar una BIOS](#compilar-una-bios)
- [Teclado y ratón: v32io](#teclado-y-ratón-v32io)
- [El backend v32cc](#el-backend-v32cc)
- [Rendimiento](#rendimiento)

## Mezclar C y C++

v32cxx lee C. Un archivo cuyo nombre termina en `.c` se transpila como **C**, no como C++; decide la extensión, y activa para toda la ejecución un modo que acepta lo que acepta el C antiguo y no acepta C++: etiquetas sin espacio de nombres propio, prototipos al estilo K&R que dicen menos que la definición, funciones variádicas, `0` como puntero nulo, inicializadores designados, `main(argc, argv)` y más ([C_INPUT.md](https://github.com/wedge1020/v32cxx/blob/main/docs/C_INPUT.md) los enumera todos). `v32c` es el mismo programa con un segundo nombre para C (`v32c game.c` y `v32c++ game.c` hacen lo mismo), y los scripts de compilación que escribe llaman al nombre con el que lo hayas ejecutado.

[`c/counter.c`](examples/ch18-advanced/c/counter.c) es un cartucho completo en C:

```c
/* counter.c: un programa en C puro, entrada válida para v32c++ (capítulo 18) */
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

![el programa en C: ticks: 63 en el fotograma 20](images/ch18-c-counter.png)

El C generado es el programa con la ortografía de Vircon32: `Counter` se usa sin la palabra clave `struct` (el C de Vircon32 lo permite), y los arrays se escriben `char [16] number;`:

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

Cuando la salida sería la entrada (`game.c` a `game.c`), que `-o` nombre la entrada es un error, y sin `-o` v32c++ escribe `game-transpiled.c`; los ejemplos siempre dicen `-o obj/name.c`, lo que evita la cuestión.

> [!NOTE]
> La entrada en C no cambia lo que es la máquina. `char`, `short` e `int` son todos una palabra de 32 bits (`sizeof(char) == sizeof(int) == 1`), `unsigned` es `int`, `double` es `float`, y `NULL` para el SDK es -1 mientras que el puntero nulo de C es 0: en modo C, `NULL` y un `0` literal usado como puntero se escriben `((void *)0)`, y un puntero usado como condición se compara con 0, así que el C portable funciona. Pásales a las funciones del SDK solo lo que esperan: `malloc` devuelve -1 cuando falla, no 0.

### Código C dentro de C++

La dirección contraria no necesita nada: un archivo `.cpp` puede usar C libremente. Structs, arrays, búferes de `char`, `itoa` y `strcpy` del `string.h` del SDK, punteros a funciones, macros: todos los programas de este capítulo lo hacen (`asm.cpp`, `native.cpp` y `perf.cpp` construyen su texto con `itoa`/`strcpy`/`strcat` en lugar de `std::string`, para que su código sea pequeño y sus tiempos limpios). Elige C++ donde una clase ayude y C donde baste una función.

### Lo que no se mezcla: el lenguaje de un archivo

Todas las entradas de una compilación tienen que ser C, o todas C++:

```sh
$ v32c++ -o obj/x.c libmain.c lib/clamp.cpp
---- error: cannot link C and C++ sources together (libmain.c and /tmp/clamp.cpp) ----
```

No puedes llamar a una función de un archivo C desde un archivo C++ enlazando los dos; los archivos se fusionan en un solo programa *como código fuente*, porque el compilador de Vircon32 no tiene enlazador. Convierte el archivo C a C++ (casi siempre ya es válido; cámbiale el nombre) o al revés, y consulta la sección siguiente para ver cómo se enlazan varios archivos.

### Varios archivos, un programa

Dale a v32c (o a v32c++, para fuentes en C++) varios archivos y los enlaza él mismo, como un solo programa:

```sh
v32c main.c util.c -o obj/main.c
```

Un prototipo o una declaración `extern` en un archivo se vincula a la definición de otro; una cabecera leída por un archivo no la vuelven a leer los demás, como si dijera `#pragma once`; una función o variable `static` sigue siendo privada de su archivo (se renombra si hay conflicto: `helper` en `b.c` pasa a ser `helper__b`); el XML del cartucho y `Make.sh` toman el nombre del primer archivo. Una función definida dos veces es un error que nombra los dos sitios:

```sh
$ v32c -o obj/x.c libmain.c lib/clamp.c /tmp/clamp2.c
/tmp/clamp2.c:3: error: multiple definition of 'clampi' (first defined at lib/clamp.c:3)
lib/vecmath.h:6: error: undefined reference to 'lerpi' (declared, never defined)
---- parse failed for libmain.c ----
```

(El segundo mensaje es cierto: `libmain.c` llama a `lerpi` y no se le pasó `lerp.c`.) La comprobación de referencias sin definir es solo para C; los archivos C++ se enlazan igual, con las clases en un `.hpp` compartido y los métodos definidos en otro archivo, y `--allow-undefined` convierte la comprobación en un aviso cuando un prototipo nombra algo que define el propio SDK.

## Bibliotecas

Una biblioteca es un **índice** sobre archivos fuente, `libname.v32a`: para cada miembro, los símbolos que define y los nombres que usa su código. Enlazar un programa con ella incorpora solo los miembros que definen algo que el programa necesita, luego los miembros que necesitan esos, y así sucesivamente. Los miembros son código fuente, no código objeto, así que se vuelven a leer en cada enlazado, pero los que no se usan no cuestan nada en el cartucho. [`mixlib/`](examples/ch18-advanced/mixlib/) tiene tres miembros: `clamp.cpp`, `square.cpp` (que nada usa) y `lerp.cpp`, que llama a `clampi`:

```cpp
// lerp.cpp: miembro 3 de la biblioteca (llama a clampi, así que arrastra consigo clamp.cpp)
#include "lerp.hpp"
#include "clamp.hpp"
int lerpi(int a, int b, int t256) {
    t256 = clampi(t256, 0, 256);
    return a + (b - a) * t256 / 256;
}
```

y un programa principal que usa `lerpi` a través de una clase:

```cpp
// main.cpp: C++ que llama a la biblioteca de C (capítulo 18)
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
    int b = lerpi(0, 10, 999);  // t limitado a 256: 10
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

Cada miembro enumera lo que define (`d`) y lo que referencia (`r`); `lerp.cpp` referencia `clampi`, así que `clamp.cpp` entró con él; `square.cpp` no (`sqi` no aparece en ninguna parte del C generado). `-L dir -lvecmath` busca `libvecmath.v32a` en un directorio en lugar de nombrar el archivo, y el `Make.sh` generado repite la biblioteca en su línea de transpilación. El índice guarda rutas relativas y el tamaño de cada miembro, así que deja los miembros donde estaban y reconstruye el índice después de cambiar uno (un miembro cambiado es un error, `library ... is out of date`, no una discrepancia silenciosa). Los `-I` y `-D` pasados a `--mklib` se usan para leer los miembros y hay que volver a pasarlos al enlazar.

![resultados de lerp: at(128) = 150, lerp clamped = 10](images/ch18-lib.png)

Lo mismo funciona en C, con `v32c --mklib` y miembros `.c`: [`c/lib/`](examples/ch18-advanced/c/lib/) y [`c/libmain.c`](examples/ch18-advanced/c/libmain.c) compilan a la misma pantalla.

> [!NOTE]
> El prototipo de una función que nada define y nada llama se elimina del C generado, en C++ igual que en C, así que una cabecera compartida que declara las tres funciones funciona para un programa que solo usa dos (un miembro sin usar no se enlaza). En la versión 20261128 el caso de C++ era un error del compilador de C (`function 'sqi__int' has been declared but not fully defined`), y por eso `mixlib/src/` le da a cada miembro su propia cabecera pequeña; esa organización sigue siendo ordenada. Una función que *sí* se llama y no tiene definición sigue siendo un error. Usa cabeceras `.hpp` para tus propias declaraciones: un include de `.h` se pasa tal cual al C generado como texto, donde el compilador de C lo busca junto a `obj/` y no lo encuentra.

## Ensamblador en línea

Un bloque `asm` pasa instrucciones directamente al compilador de Vircon32, que es como está escrito el propio `video.h` del SDK: cada función de la GPU es un fino envoltorio `asm { ... }`. v32c++ acepta la forma nativa y las variantes de GCC (`asm("..")`, `__asm__`, `asm volatile`), y siempre escribe en el C la forma nativa con llaves. [`asm/asm.cpp`](examples/ch18-advanced/asm/asm.cpp):

```cpp
// asm.cpp: ensamblador en línea desde C++ (capítulo 18)
#title "Inline asm"
#version 1.0

#include "video.h"
#include "time.h"
#include "string.h"

// {name} en el texto es el valor de la variable de C; el resultado se deja en R0.
int addAsm(int a, int b) {
    asm {
        "mov R0, {a}"
        "mov R1, {b}"
        "iadd R0, R1"
    }
}

// Leer un puerto de E/S directamente: el contador de fotogramas.
int frameCounter() {
    asm {
        "in R0, TIM_FrameCounter"
    }
}

// También se aceptan las variantes de GCC, y salen con la misma forma de llaves.
void pause() {
    asm volatile("mov R1, R1");     // Vircon32 no tiene nop: un movimiento que no hace nada
}

// Un método puede usar asm; pon primero en una variable local lo que necesite el asm,
// porque {this->x} no es válido.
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

![resultados del ensamblador en línea: addAsm(20, 22) = 42, acc.total = 12, contador de fotogramas](images/ch18-asm.png)

Las reglas, todas visibles arriba:

- El cuerpo son **literales de cadena, una instrucción cada uno**. `{name}` dentro de un literal es el valor de una variable de C, que resuelve el compilador de Vircon32: `"mov R0, {a}"` carga el parámetro `a`; `"mov {t}, R0"` guarda en una variable local. Una **función que termina en un bloque asm devuelve lo que el bloque deja en `R0`** (`addAsm` devuelve 42; `frameCounter` lee el puerto `TIM_FrameCounter` en `R0`).
- Solo se pueden nombrar **variables simples**. En un método, copia primero lo que necesites en una variable local (`int t = total;`), porque `{this->total}` no es válido; copia el resultado de vuelta después. v32c++ no reescribe nada dentro de los literales.
- Solo existe el asm **a nivel de sentencia**: no hay `int x = asm(...)`, y el asm *extendido* de GCC (`asm("..." : "=r"(x) : "r"(y))`) se rechaza con un mensaje que remite a `{param}`.
- Vircon32 tiene su propio juego de instrucciones: no hay `nop`, así que `asm("nop")` se transpila y luego falla en el ensamblador (`invalid start of sentence: Identifier: nop`); `asm volatile("mov R1, R1")` no hace nada, de forma legal. El asm escrito para otra CPU (el `wfi` de RISC-V) se pasa tal cual y aquí no significa nada.
- El compilador oficial no avisa de los parámetros que solo lee el cuerpo del asm, así que `asm.cpp` compila sin ninguna opción. Con `--silence-unused-args`, v32c++ añadiría los `a;` y `b;` sueltos que puedes ver en este C generado, porque la opción no mira dentro de los literales:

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

- El compilador de Vircon32 elimina una función que nada llama, junto con los datos de su bloque asm. Llámala.
- El bloque se ejecuta en mitad de código compilado. La [convención de llamada](../asmref.es.md#convención-de-llamada) trata de `R0` a `R10` como temporales, así que un bloque puede usarlos; nunca cambies `BP` ni `SP` sin restaurarlos, y guarda todo lo demás que alteres.

Un `#include` dentro del cuerpo de un `asm { }` se expande donde está, lo que permite mantener una tabla generada en un archivo propio; el ensamblador rechaza algunos nombres de etiqueta en los operandos, y los nombres que empiezan por `__` se ensamblan. `v32::IoDevice`, de las cabeceras de v32io, usa esto para escribir una rutina de código máquina de 68 palabras en un array miembro y llamarla.

## Tipos nativos

Las cabeceras de C del SDK definen tipos (`date_info`, `time_info`, `game_signature`, `malloc_block`) y funciones que los reciben. v32c++ lee un `.h` que se pasa tal cual, pero un tipo cuya disposición no puede ver es *opaco*: `native Name;` lo declara para que se pueda usar como **puntero o referencia**, y nada más. El compilador que viene después conoce la disposición real, v32c++ no emite nada para la declaración, y cualquier uso por valor (una variable local, un parámetro, un valor de retorno, un miembro, `sizeof`) es un error, porque un uso por valor de un tipo de tamaño desconocido produciría en silencio la ranura de pila equivocada:

```sh
$ v32c++ -o obj/nat2.c nat2.cpp
semantic error at nat2.cpp:5: native type 'game_signature' may only be used by pointer or reference (its layout is defined in a C header this transpiler does not parse)
semantic error at nat2.cpp:4: native type 'game_signature' may only be used by pointer or reference (its layout is defined in a C header this transpiler does not parse)
---- 2 semantic error(s) in nat2.cpp ----
```

Un struct simple de una cabecera del SDK **no** tiene por qué seguir siendo opaco. Al recopilar una cabecera, el escaneo previo lee cada `struct NAME { ... };` cuyos miembros son todos ints, floats, bools, chars, punteros o arrays de ellos, y sustituye la línea `native NAME;` por el struct: entonces funcionan las variables locales por valor, los parámetros y `sizeof`. `date_info` y `time_info` son structs de ese tipo. [`native/native.cpp`](examples/ch18-advanced/native/native.cpp) usa tanto un struct real como un tipo nativo:

```cpp
// native.cpp: tipos de cabeceras de C vistos desde C++ (capítulo 18)
#title "Native types"
#version 1.0

#include "video.h"
#include "time.h"
#include "memcard.h"
#include "string.h"

native game_signature;            // aquí no se conoce su disposición: solo punteros

// Un game_signature es un bloque de 20 palabras; el lado de C++ es dueño del almacenamiento.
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
    date_info d;                  // campos int simples: se lee el struct de la cabecera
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

![resultados de translate_date y translate_time: año 2026, mes 11, día 29, hora 1, tarjeta 0](images/ch18-native.png)

`--fixed-clock=Y,D,S` arranca la fecha de la consola en el año 2026, el día 332 del año (contando desde cero: el 29 de noviembre) y 3700 segundos: el programa imprime 2026, 11, 29 y la hora 1. `date_info d;` es una variable local por valor de un struct que definió la cabecera, y `translate_date(now, &d)` es la función real del SDK. `game_signature` es un `typedef int[20]`, así que el programa es dueño del almacenamiento como `int mySignature[20]`, que las funciones de la tarjeta de memoria aceptan tras una conversión en la frontera con C (`(game_signature *)sig`): el patrón que usa `v32/memcard.hpp`. Un `native` de un nombre que no existe más adelante no se comprueba hasta que se ejecuta el compilador de C, como cualquier errata en una llamada que se pasa tal cual.

## Cálculos largos: --yield-points

Un fotograma tiene 250.000 ciclos ([capítulo 9](09-game-loop-and-scenes.es.md#el-presupuesto-de-ciclos)), y una función que necesite más simplemente hace que el fotograma llegue tarde. `--yield-points[=N]` inserta

```c
if (get_cycle_counter() > N) yield();
```

en cada entrada de función, cada cuerpo de bucle y cada etiqueta (N vale 100000 por defecto), de modo que un cálculo largo devuelve el control antes de que termine el fotograma: **expropiación cooperativa**. El `yield()` es una función *tuya* (`--yield-func=NAME` le cambia el nombre, `--yield-counter=NAME` cambia el del contador de ciclos), que normalmente muestra un fotograma y llama a `end_frame()`; se omiten las funciones marcadas con `__attribute__((no_yield))`, las que contienen `asm` y las auxiliares `__v32_*`. [`yield/yield.cpp`](examples/ch18-advanced/yield/yield.cpp) cuenta los primos menores que 20000 sin ningún `end_frame()` en todo el trabajo:

```cpp
// yield.cpp: --yield-points reparte un cálculo largo entre fotogramas (capítulo 18)
#title "Yield points"
#version 1.0

#include "video.h"
#include "time.h"
#include "string.h"

void yield();                     // declarada primero: las comprobaciones insertadas la llaman

int frames = 0;
int progress = 0;

// La llaman las comprobaciones insertadas cuando un fotograma ha gastado su parte de ciclos.
// Es una función del propio programa: aquí solo muestra un fotograma y espera.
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

// Un trabajo largo sin ningún end_frame(): varios millones de ciclos.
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

Dos detalles importan. El propio `yield` tiene que estar marcado como `no_yield` (si no, cada comprobación se llamaría a sí misma), y `--yield-func=` recibe el nombre que escribiste en el código fuente (`yield`; también se acepta el nombre decorado del C generado, `yield__void`). Compila el programa normal y el que lleva comprobaciones, y deja que v32sim describa los fotogramas:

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

El programa normal tiene **20 fotogramas al 100 %** seguidos; la pantalla no muestra nada nuevo durante un tercio de segundo. Con las comprobaciones, ningún fotograma pasa del 80,55 % (200.000 más lo que deja la granularidad de una comprobación), y 43 fotogramas muestran el progreso (`counted to 4492`, como en la captura de abajo). El precio son las comprobaciones: la ejecución completa cuesta 9,83 millones de ciclos en lugar de 6,26 millones (este bucle no es más que entradas de función y cuerpos de bucle, el peor caso), y el trabajo tarda 43 fotogramas en lugar de 20. Úsalo cuando un trabajo largo tenga que mantener viva la pantalla y no puedas reestructurarlo en una máquina de estados propia; N debería estar muy por debajo de 250.000 para que una comprobación tenga margen para llegar antes de que termine el fotograma, y muy por encima del trabajo de una iteración.

![la versión con yield a mitad del trabajo: counted to 4492](images/ch18-yield.png)

## Compilar una BIOS

La BIOS también es un programa: `-b` transpila una (el `<rom>` del XML recibe `type="bios"`, y el `Make.sh` generado llama a `compile -b` y `assemble -b`). v32c++ comprueba la forma de una BIOS y notifica todas las infracciones a la vez: **exactamente un `#texture`**, como mucho un `#sound`, y un `void error_handler()` junto a `main`. La consola arranca la CPU en `0x10000004`; las cuatro primeras palabras son el **vector de error**, al que salta la CPU ante un error de CPU; la BIOS arranca el cartucho llamando a su primera palabra, `0x20000000`. [`mybios/mybios.cpp`](examples/ch18-advanced/mybios/mybios.cpp) es la más pequeña que resulta útil:

```cpp
// mybios.cpp: la BIOS útil más pequeña escrita en C++ (capítulo 18)
// Compílala con -b. Muestra una pantalla verde durante 30 fotogramas y luego arranca el cartucho.
// Un error de CPU acaba en error_handler(): una pantalla roja, y el código de error
// guardado en una variable global donde un depurador puede leerlo.
#title "My BIOS"
#version 1.0

#texture unused "assets/texture.png"        // una BIOS contiene exactamente una textura ...
#sound   silence "assets/silence.wav"       // ... y como mucho un sonido

#include "video.h"
#include "time.h"

int errorSeen = 0;                          // palabra 0 de la RAM: no se reserva nada, así que es la primera variable global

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
        "call 0x20000000"                   // la primera palabra del cartucho
    }
}
```

y [`cart.cpp`](examples/ch18-advanced/mybios/cart.cpp) es un cartucho para probarla; `-DFAIL` hace que primero divida por cero. `make_assets.py` escribe la textura y el sonido de relleno que necesita una BIOS:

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

(`Make.sh` se reescribe en cada ejecución de v32c++, así que ejecútalo justo después de la transpilación que lo escribió; compila el archivo que acabas de transpilar.) v32sim ejecuta una BIOS tuya con `-B`, en lugar de la StandardBios. El primer cartucho arranca con normalidad después de los 30 fotogramas verdes; el segundo divide por cero:

```sh
$ v32sim -B bin/mybios.v32 --fast -q -r -x --max-frames=100 --screenshot-at=10,60 --screenshot-file=obj/cart-%d.png bin/cart.v32 </dev/null; echo "exit status $?"
[screenshot] frame 10: wrote obj/cart-10.png
[screenshot] frame 60: wrote obj/cart-60.png
exit status 2
$ v32sim -B bin/mybios.v32 --fast -q -r -x --max-frames=100 bin/fail.v32 </dev/null; echo "exit status $?"
[v32sim] system error 6 at IP=0x200000C1
exit status 3
```

El fotograma 10 es verde (la BIOS), el 60 azul (el cartucho). En una sesión, el vector de error se ejecuta y se puede volver a leer lo que guardó la BIOS ([`fail.cmd`](examples/ch18-advanced/mybios/fail.cmd)):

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

![la pantalla de error de la BIOS, roja por completo](images/ch18-bios-fail.png)

`errorSeen` vive en la palabra 0 de la RAM: el programa de la BIOS no reserva nada, así que su primera variable global es la primera palabra de la RAM (un programa que enlaza el asignador del SDK encuentra eso en las palabras 0 a 2). La pantalla roja es el `error_handler()` de la BIOS, y el **1** es el indicador que puso. Esta BIOS y la BIOS de la serie de ensamblador del capítulo 16 son intercambiables desde el punto de vista de v32sim; consulta la [serie de ensamblador](../v32as/16-advanced-features.es.md#compilar-una-bios).

## Teclado y ratón: v32io

La consola no tiene puerto de teclado ni de ratón. Un **dispositivo v32io** es un mando cuyos 11 controles transportan datos de teclado o de ratón, y tres cabeceras, `<v32/v32io.hpp>`, `<v32/keyboard.hpp>` y `<v32/mouse.hpp>`, los decodifican en objetos `v32::Keyboard` y `v32::Mouse` ([V32IO.md](https://github.com/wedge1020/v32cxx/blob/main/docs/V32IO.md) es la guía completa).

> [!IMPORTANT]
> **Esto requiere un dispositivo v32io**: o bien el adaptador de hardware v32io (un teclado o ratón USB en la placa v32io-pico, que funciona con cualquier emulador de Vircon32), o bien un DesktopEmulator de Vircon32 modificado con los dispositivos de mando `v32kbd` / `v32mouse` (la rama `v32io` del fork de ComputerSoftware, o el emulador oficial con los parches del repositorio de v32io). El dispositivo de teclado propio del emulador oficial **no** es un teclado v32io, y nada de un cartucho puede cambiar eso. **v32sim** emula por sí mismo un teclado y un ratón v32io, que es como se ejecutó el ejemplo de abajo.

[`v32io/typing.cpp`](examples/ch18-advanced/v32io/typing.cpp):

```cpp
// typing.cpp: un teclado en el Gamepad 2 con el controlador v32io (capítulo 18)
#title "Typing"
#version 1.0

#include "video.h"
#include "time.h"
#include <string>
#include <v32/keyboard.hpp>

v32::Keyboard keyboard(v32::SecondGamepadPort);   // un teclado v32io en el "Gamepad 2"

void main() {
    std::string text;
    int pressed = 0;
    while (true) {
        keyboard.probe();                         // una vez en CADA fotograma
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

En él se ven tres reglas. El dispositivo es un objeto global normal con su puerto de mando (`SecondGamepadPort` es el "Gamepad 2"). Hay que llamar a `probe()` **una vez en cada fotograma**, antes de `end_frame()`: la consola solo actualiza los mandos entre fotogramas, y un teclado notifica como mucho un evento de tecla por fotograma, así que un fotograma sin sondeo puede perder una tecla. Y `read()` devuelve el carácter tecleado (con mayúsculas y bloqueo de mayúsculas aplicados) o un código de tecla menor que 32, que `glyph()` convierte en algo que se puede dibujar (0 para las teclas sin carácter). Usa `read()` para texto, `is_down()` para controles de juego que se mantienen pulsados, y `next_event()` cuando importen tanto la pulsación como la liberación.

Las cabeceras `v32::` son código fuente C++ que se incrusta en tu programa, y se encuentran junto al binario `v32c++` (una copia instalada o un árbol de compilación; `-I` nombra otra carpeta que contenga `v32/`):

```sh
$ v32c++ --silence-unused-args -o obj/typing.c typing.cpp
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
```

v32sim hace de teclado con `--v32kbd=1` (el puerto 1 es el Gamepad 2; sin número, v32sim 20261224-dev o posterior usa el puerto 2, el Gamepad 3, así que un programa escrito para ese puerto pasa `v32::ThirdGamepadPort`) y un archivo de comandos que teclea:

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

![el programa de escritura tras "Hello, v32io!": el texto, y 15 teclas leídas](images/ch18-typing.png)

El contador marca **15**, no 13: los dos caracteres con mayúsculas (`H` y `!`) llegan como una pulsación de la tecla de mayúsculas más el carácter, y `read()` también devuelve el código de la tecla de mayúsculas; `glyph()` vale 0 para ella, así que el texto la ignora. Para pruebas guionizadas de un juego completo, el `tools/v32io-script.py` de v32sim convierte acciones (`kbd 1 type Hello`, `mouse 2 click left`) en un script de entrada. Las clases se nombran sin prefijo en el C generado (`Keyboard`, `Mouse`, `IoDevice`), así que un programa no puede definir una clase propia con uno de esos nombres.

## El backend v32cc

El `compile` oficial es el predeterminado, pero `--compiler=v32cc` hace que el `Make.sh` generado llame a **v32cc**, el compilador de C de la comunidad, como `v32cc -S --target-compat=v32cxx` (y con `-g`, también `-g`). Ya has visto lo que cambia:

- **Diagnósticos en tus líneas, y todos ellos.** Con `--line-markers` (implícito en `-g`), v32cc nombra tu archivo `.cpp` y tu línea, y notifica todos los errores, mientras que el compilador oficial se detiene en el primero, con números de línea del C ([capítulo 17](17-debugging.es.md#el-compilador-de-c)).
- **Depuración a nivel de código fuente con variables locales** en v32sim ([capítulo 17](17-debugging.es.md#depurar-con-v32sim)).
- **Un `NULL` distinto.** v32cc con `--target-compat=v32cxx` hace que `NULL` sea 0; el del compilador oficial es -1, así que una desreferencia nula es un error de CPU con el compilador oficial y pasa en silencio con v32cc (capítulo 17). Nunca escribas código que dependa de uno u otro.
- **Código distinto.** El mismo C se compila a un ensamblador distinto, así que los recuentos de ciclos difieren (sección siguiente).

Compila con cualquiera de los dos de la misma manera, y compara: `Make.sh` es la única diferencia.

```sh
$ v32c++ --compiler=v32cc -o obj/perf.c perf.cpp && ./Make.sh | tail -n 1
BUILD SUCCESSFUL
```

**Basta con una opción.** `--compiler=v32cc` implica el ensamblador: el `Make.sh` generado llama a `v32as -B -c` (que lee el ensamblador de v32cc, y es el que transporta la información de depuración); el `assemble` oficial lo rechaza (`obj/main.asm:12: lexer error: character '.' is not a valid identifier start`), así que nombra otro ensamblador solo si sabes que lee esa salida. `--compiler-style=stock|v32cc` fuerza la forma de llamar al comando cuando su nombre no lo indica, y `V32CXX_COMPILER` en el entorno fija el predeterminado.

## Rendimiento

[`perf/perf.cpp`](examples/ch18-advanced/perf/perf.cpp) mide lo que cuestan las construcciones de C++, en ciclos de CPU, ejecutando cada una 100 veces dentro de un fotograma y cronometrándolas con `get_cycle_counter()`:

```cpp
#include "time.h"
#include <vector>

#define CALLS 100

int plainAdd(int a, int b) { return a + b; }

class Counter {
public:
    int n;
    Counter() : n(0) {}
    void bump() { n++; }                    // un método: this se pasa explícitamente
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

class Value {                               // un tipo valor pequeño con un operador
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
    results[0] = get_cycle_counter() - t;               // 0: el bucle vacío con una suma

    t = get_cycle_counter();
    for (int i = 0; i < CALLS; i++) sum = plainAdd(sum, i);
    results[1] = get_cycle_counter() - t;               // 1: una llamada a una función libre

    Counter c;
    t = get_cycle_counter();
    for (int i = 0; i < CALLS; i++) c.bump();
    results[2] = get_cycle_counter() - t;               // 2: una llamada a un método

    Derived d;
    Base *b = &d;
    t = get_cycle_counter();
    for (int i = 0; i < CALLS; i++) sum += b->value();
    results[3] = get_cycle_counter() - t;               // 3: una llamada virtual

    Value x(1), y(2);
    t = get_cycle_counter();
    for (int i = 0; i < CALLS; i++) x = x + y;
    results[4] = get_cycle_counter() - t;               // 4: operator+ sobre un tipo valor

    std::vector<int> v;
    v.reserve(CALLS);
    t = get_cycle_counter();
    for (int i = 0; i < CALLS; i++) v.push_back(i);
    results[5] = get_cycle_counter() - t;               // 5: push_back después de reserve

    results[6] = sum + c.get() + x.v;                   // mantener vivo el trabajo
    while (true) {
        clear_screen(color_black);
        end_frame();
    }
}
```

Compilado de cuatro maneras, con el compilador oficial y con v32cc, cada una como el cartucho normal y como el optimizado que `Make.sh` compila a su lado (`v32opt -O3`), y volcado desde la RAM (`--dump=12@0`; el array de resultados está en la palabra 3 en la compilación oficial y en la 4 con v32cc, como dice la línea `%define global_results` del `.asm`):

```sh
$ for c in stock stockOpt v32cc v32ccOpt; do echo -n "$c: "; v32sim -B $BIOS --fast -q -r --max-frames=300 --dump=12@0 $c.v32 </dev/null | tr '\n' ' '; echo; done
stock: 1048576 3145727 1048576 1215 2915 2115 2915 5015 4215 10401 0 536871807
stockOpt: 1048576 3145727 1048576 1107 2507 1407 2507 4008 4107 10401 0 536871292
v32cc: 0 1048576 3145727 1048576 1213 2513 2213 3013 5313 3913 10401 0
v32ccOpt: 0 1048576 3145727 1048576 1107 2307 1307 2707 4307 3807 10401 0
```

(Las primeras palabras son las del asignador del SDK.) Ciclos **por iteración** (el total de las 100 llamadas dividido entre 100, que incluye los ~12 del propio bucle):

| Prueba | oficial | oficial + opt | v32cc | v32cc + opt |
|---|---:|---:|---:|---:|
| bucle vacío, `sum += i` | 12 | 11 | 12 | 11 |
| llamada a función libre `plainAdd(sum, i)` | 29 | 25 | 25 | 23 |
| llamada a método `c.bump()` (`n++`) | 21 | 14 | 22 | 13 |
| llamada virtual `b->value()` | 29 | 25 | 30 | 27 |
| `x = x + y` con un tipo valor y `operator+` | 50 | 40 | 53 | 43 |
| `push_back` después de `reserve` | 42 | 41 | 39 | 38 |
| tamaño del código del cartucho (`.vbin`, bytes) | 6256 | 4052 | 4184 | 3576 |

Lo que se deduce:

- **Una llamada cuesta unos 17 ciclos** por encima del bucle (29 frente a 12), y todo lo que está hecho de llamadas cuesta eso más su cuerpo. Una **llamada virtual cuesta lo mismo que una llamada normal** en este programa (29 frente a 29 con el oficial): la búsqueda en la tabla son dos cargas más, que quedan eclipsadas por la llamada y el retorno. Esa es la respuesta a "¿puedo permitirme `virtual` en un juego?": sí, por llamada; consulta el [capítulo 7](07-inheritance-and-virtual.es.md#lo-que-cuesta-una-llamada-virtual). Lo que no te puedes permitir son *cien mil* de cualquier cosa por fotograma.
- **Un operador sobre un tipo valor es una llamada a función** (50 para `x = x + y`: una llamada a `operator+`, una llamada al constructor para el resultado, una asignación). Está bien para un `Vec2` en un update, y es caro en un bucle interno sobre miles de partículas, donde un simple `x += dx; y += dy` sobre los campos cuesta unos pocos ciclos.
- **v32opt recorta aquí entre un 10 y un 35 % de los ciclos y entre un 15 y un 35 % del código** (de 6256 a 4052 bytes con el compilador oficial), y no cuesta nada en el código fuente. Es la mejora de velocidad más barata que existe. Prueba el cartucho optimizado tanto como el normal: para el depurador es un programa distinto, y la compilación deja archivos `Opt` junto a los normales.
- **Los dos compiladores están cerca** (a menos de un 15 % aproximadamente, en direcciones distintas según la construcción); el código de v32cc es más pequeño (4184 frente a 6256 bytes antes de optimizar). Elige por los diagnósticos y el depurador, no por la velocidad.
- **`virtual`, las referencias y `this` no son donde se va el tiempo.** Los costes que sí lo son, en el orden en que se han medido en esta serie: construir texto en cada fotograma ([capítulo 16](16-containers-strings-and-generics.es.md#lo-que-cuesta): 896 ciclos por una etiqueta), copiar `std::string` enteros (159 por una copia por valor), hacer crecer vectores (el doble de coste sin `reserve`), superar el presupuesto de píxeles ([capítulo 10](10-graphics.es.md#el-presupuesto-de-píxeles): la GPU, no la CPU) y las comprobaciones de `--yield-points` (alrededor de 1,5 veces en un bucle ajustado). Perfila primero: `v32sim --profile-by=function --profile-top=8` sobre una compilación con `-g` nombra las funciones de C++ ([capítulo 17](17-debugging.es.md#adónde-va-el-tiempo)), y `--frame-stats` da el porcentaje de CPU y de GPU de cada fotograma.

> [!TIP]
> Lo que sí cuesta, y está en tus manos: pasa los objetos por puntero o por `const &`; haz `reserve` en los vectores; conserva una etiqueta de texto hasta que cambie su valor; haz que los operadores de los bucles críticos trabajen solo con campos; copia `size()` en una variable local en un bucle crítico sobre un vector; y deja que el **fotograma** sea la unidad de trabajo: actualizar, dibujar, `end_frame()`.

---

← [17. Depuración](17-debugging.es.md) · [Índice](README.es.md)
