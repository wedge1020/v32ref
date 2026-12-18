[English](03-hello-world.md) | **Español** | [Français](03-hello-world.fr.md)

# 3. Hola, mundo

En este capítulo construyes un cartucho que escribe "HELLO, WORLD" sobre una pantalla azul, de tres formas: como programa en **C a secas** (v32cxx acepta C tal cual), luego como una **clase de C++**, y por último como un par de programas que mueven el texto con la cruceta. Sigues el primer cartucho a lo largo de toda la cadena de herramientas **a mano** (transpilar, compilar, ensamblar, mirar la definición del cartucho, empaquetar), luego dejas que el script de compilación generado haga el papeleo, y por último lees el C que escribió `v32c++` para la clase, que es la clave del resto de la serie.

Necesitas las herramientas del [capítulo 2](02-installing.es.md) con la [lista de comprobación](02-installing.es.md#comprueba-tu-instalación) superada. Los fuentes terminados están en [examples/hello/](examples/hello/); los listados de abajo están recortados de esos archivos. Se compilaron y ejecutaron con `v32sim`, y las capturas de pantalla salen de él.

## Contenido

- [Prepara una carpeta](#prepara-una-carpeta)
- [Primero, un programa en C](#primero-un-programa-en-c)
  - [El programa, línea a línea](#el-programa-línea-a-línea)
  - [Transpílalo](#transpílalo)
  - [Compilar, ensamblar, empaquetar](#compilar-ensamblar-empaquetar)
  - [Ejecútalo](#ejecútalo)
  - [Deja que v32c++ escriba el script de compilación](#deja-que-v32c-escriba-el-script-de-compilación)
- [Lo mismo con una clase](#lo-mismo-con-una-clase)
- [Leer el C generado](#leer-el-c-generado)
- [Hacer que se mueva](#hacer-que-se-mueva)
- [Siguientes pasos](#siguientes-pasos)

## Prepara una carpeta

Todo ocurre en una carpeta con los fuentes dentro, y todo lo que hacen las herramientas se guarda en dos carpetas a su lado: **`obj/`** para los subproductos (el C generado, el ensamblador, el `.vbin`, el XML del cartucho) y **`bin/`** para el cartucho terminado. Limpiar es entonces `rm -rf bin obj`. (El [capítulo 4](04-the-build-pipeline.es.md#estructuras-de-proyecto) trata esta y otras estructuras.) Trabaja dentro de una copia del árbol `examples`, en su carpeta `hello`:

```sh
cd examples/hello
```

El primer programa solo incluye cabeceras del SDK, así que también podrías escribirlo en una carpeta vacía.

## Primero, un programa en C

El cartucho más pequeño que hace algo visible. Es C, no C++, y es deliberado: muestra que `v32c++` acepta C normal, y le da a la versión en C++ algo con lo que compararse. Crea `hello.c` (o abre [examples/hello/hello.c](examples/hello/hello.c)):

```c
/* hello.c: el cartucho más pequeño. C a secas: v32c++ lo lee tal cual. */
#include "video.h"
#include "time.h"

#title "Hello, C"

void main( void )
{
    while( 1 )
    {
        clear_screen( color_blue );
        print_at( 260, 170, "HELLO, WORLD" );
        end_frame();
    }
}
```

### El programa, línea a línea

- `#include "video.h"` y `"time.h"` son cabeceras del SDK de Vircon32. `video.h` tiene `clear_screen`, `print_at` y los nombres de los colores; `time.h` tiene `end_frame`. Ni tú ni `v32c++` las leéis como código fuente que traducir: la línea pasa tal cual al C generado, y el compilador oficial la resuelve. (`v32c++` también las lee por sus macros: [capítulo 2](02-installing.es.md#dónde-encuentra-v32cxx-las-cabeceras-del-sdk).)
- `#title "Hello, C"` es una **directiva de cartucho**. No es C: `v32c++` la saca del código y la usa como título en la definición del cartucho. El capítulo [4](04-the-build-pipeline.es.md#las-directivas-de-cartucho) cubre las cinco.
- `void main( void )` es el punto de entrada. El código de arranque de la consola llama a `main` y se detiene cuando esta retorna, así que el `main` de un juego es un bucle infinito.
- `clear_screen( color_blue )` rellena la pantalla. Los colores son palabras `0xAABBGGRR`, y `color_blue` es uno de los nombres del SDK.
- `print_at( 260, 170, "HELLO, WORLD" )` dibuja texto con la fuente integrada de la BIOS en una posición en píxeles (la esquina superior izquierda de la primera letra). Cada carácter mide **10 x 20** píxeles y la cadena ocupa una palabra por carácter, así que 12 letras ocupan 120 píxeles de ancho: 260 es el centro, y 170 la mitad de una pantalla de 360 píxeles de alto.
- `end_frame()` espera hasta que empieza el siguiente fotograma. Sin él, el bucle redibujaría tan rápido como permita la CPU y la consola iría muy por delante de sus 60 fotogramas por segundo.

### Transpílalo

```sh
$ v32c++ -o obj/hello.c hello.c
$ ls . obj
.:
Make.bat  Make.sh  hello.c  obj

obj:
hello.c  hello.xml  helloOpt.xml
```

`v32c++` no dice nada cuando todo va bien. `-o` da nombre al C generado y se creó `obj/` para él (v32cxx crea las carpetas de salida que falten). Aparecieron tres cosas junto al fuente o en `obj/`: `obj/hello.c` es el C de Vircon32, `obj/hello.xml` la definición del cartucho (`helloOpt.xml` es el gemelo para una compilación optimizada, capítulo [4](04-the-build-pipeline.es.md#la-compilación-optimizada)) y `Make.sh` / `Make.bat` los scripts de compilación. La salida por defecto de un archivo C se sobrescribiría a sí misma (`hello.c` a `hello.c`), y por eso aquí hace falta `-o` (sin él, `v32c++` escribe `hello-transpiled.c`), y por eso la salida va a `obj/`.

Mira lo que escribió. Para un programa en C que ya es C de Vircon32 válido, es casi lo mismo:

```c
#include "video.h"
#include "time.h"
/* Auto-generated Vircon32 C -- do not edit by hand. */



void main(void);

void main(void)
{
    while (1)
    {
        clear_screen(color_blue);
        print_at(260, 170, "HELLO, WORLD");
        end_frame();
    }
}
```

Solo son nuevos el comentario `/* Auto-generated ... */`, la declaración adelantada de `main` y `void main(void)` (el C de Vircon32 quiere exactamente esa forma, la escribas como la escribas). La línea `#title` ha desaparecido, y la contiene la definición del cartucho:

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Hello, C" version="1.0" />
<binary path="hello.vbin" />
<textures />
<sounds />
</rom-definition>
```

Este es el archivo que lee `packrom`. Podrías escribirlo a mano (eso es todo lo que hay: un título, una versión, el programa, una lista de texturas y una lista de sonidos, con rutas relativas al XML), pero `v32c++` lo escribe a partir de tus directivas, de modo que los números de las texturas en el programa y en el XML no pueden desincronizarse.

### Compilar, ensamblar, empaquetar

El resto de la cadena son las herramientas oficiales, ejecutadas como lo haría el script de compilación:

```sh
$ compile obj/hello.c -o obj/hello.asm
$ assemble obj/hello.asm -o obj/hello.vbin
$ mkdir -p bin
$ packrom obj/hello.xml -o bin/hello.v32
$ ls -l obj bin
bin:
total 4
-rw-r--r-- 1 root root 1052 Nov 28 23:59 hello.v32

obj:
total 20
-rw-r--r-- 1 root root 3423 Nov 28 23:59 hello.asm
-rw-r--r-- 1 root root  261 Nov 28 23:59 hello.c
-rw-r--r-- 1 root root  924 Nov 28 23:59 hello.vbin
-rw-r--r-- 1 root root  218 Nov 28 23:59 hello.xml
-rw-r--r-- 1 root root  233 Nov 28 23:59 helloOpt.xml
```

- **`compile`** convierte el C de Vircon32 en texto de ensamblador. El `hello.asm` que escribió empieza con el arranque de tres instrucciones (`call __global_scope_initialization`, `call __function_main`, `hlt`) y luego contiene *todas las funciones de las cabeceras del SDK* que incluiste, porque `compile` conserva las funciones a las que nadie llama, seguidas de tu `main`.
- **`assemble`** convierte el ensamblador en `hello.vbin`, el código máquina en palabras de 32 bits (924 bytes: 231 palabras).
- **`packrom`** lee el XML, encuentra `hello.vbin` a su lado y escribe el cartucho, `bin/hello.v32`. No crea `bin/`, de ahí el `mkdir -p`. (El `Make.sh` generado lo hace por ti.)

Esto es lo que hizo `compile` con el bucle `while` (el `main` de `obj/hello.asm`, recortado):

```text
__function_main:
  push BP
  mov BP, SP
  isub SP, 3
__while_571_start:
  ...
  mov R1, -65536          ; color_blue, 0xFFFF0000
  mov [SP], R1            ; primer argumento, en la pila
  call __function_clear_screen
  mov R1, 260
  mov [SP], R1
  mov R1, 170
  mov [SP+1], R1
  mov R1, __literal_string_579
  mov [SP+2], R1
  call __function_print_at
  call __function_end_frame
  jmp __while_571_start
```

Los argumentos pasan por la pila y ningún registro se conserva a través de una llamada: la *convención de llamada* del compilador oficial ([asmref](../asmref.es.md#convención-de-llamada)). Cada llamada en C++ se construye sobre esto, y por eso el capítulo [7](07-inheritance-and-virtual.es.md#lo-que-cuesta-una-llamada-virtual) puede contar lo que cuesta una abstracción.

### Ejecútalo

**En el emulador oficial.** Arráncalo (el programa se llama `Vircon32`), luego usa *Cartridge, Load cartridge...* para abrir `bin/hello.v32` y *Console, Power ON*; o pásale el archivo en la línea de comandos y se encenderá solo:

```sh
Vircon32 bin/hello.v32
```

La consola arranca pasando por el logotipo de la BIOS y luego empieza tu cartucho.

**En v32sim, sin interfaz.** Si instalaste `v32sim`, ejecuta el cartucho sin ventana y haz que guarde una captura de pantalla:

```sh
BIOS=/usr/local/Vircon32/Emulator/Bios/StandardBios.v32      # o donde esté la tuya
v32sim -B $BIOS --fast -q -r -x --max-frames=700 --screenshot-at=30 --screenshot-file=shot-%d.png bin/hello.v32 </dev/null
```

```text
[screenshot] frame 30: wrote shot-30.png
```

`-B` indica el archivo de la BIOS; `--fast` ejecuta tan rápido como sea posible en lugar de en tiempo real; `-q` es "silencioso, para scripts"; `-r` ejecuta en lugar de esperar órdenes del depurador; `-x` hace que el código de salida diga cómo terminó el programa (2 significa "detenido en el límite de fotogramas", que es lo que pide `--max-frames`); `--screenshot-at=30` toma una imagen después del fotograma 30 del cartucho; `</dev/null` no le da ninguna entrada. **El fotograma 0 es el primer fotograma del cartucho**, después del logotipo de la BIOS, que dura unos 250 fotogramas y que `--max-frames` también cuenta. La imagen es un PNG normal de 640 x 360:

![HELLO, WORLD en blanco sobre una pantalla azul](images/hello-world.png)

### Deja que v32c++ escriba el script de compilación

Ya has visto que `v32c++` escribió `Make.sh`. Ejecútalo:

```sh
$ ./Make.sh
```

```text
Transpile to Vircon32 C
--------------------------

Compile the C code
--------------------------

Assemble the ASM code
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
```

(Si la shell dice "permission denied", usa `bash Make.sh` una vez.) El script vuelve a transpilar, compila, ensambla, empaqueta `bin/hello.v32` y, como aquí está instalado `v32opt`, también compila `bin/helloOpt.v32`, el gemelo optimizado (676 bytes frente a 1052: descarta las funciones del SDK a las que nadie llama). Si un paso falla, el script se detiene ahí y muestra `BUILD FAILED` con el mensaje de la herramienta que falló justo encima. El capítulo [4](04-the-build-pipeline.es.md#scripts-de-compilación-generados) lo lee línea a línea.

A partir de aquí, cada programa se compila exactamente con esta receta:

```sh
v32c++ -o obj/NAME.c SOURCE && ./Make.sh
```

y se ejecuta con `bin/NAME.v32`. Como `Make.sh` se regenera en cada ejecución de `v32c++`, *un programa por carpeta* evita sorpresas: los ejemplos de `hello/` comparten carpeta, así que el script siempre compila el último que transpilaste. `rm -rf bin obj Make.sh Make.bat` deja la carpeta solo con los fuentes.

## Lo mismo con una clase

Ahora el mismo programa en C++. Un cartel es "una línea de texto que sabe dónde va", y eso es una clase. Abre [examples/hello/hello_class.cpp](examples/hello/hello_class.cpp):

```cpp
// hello_class.cpp: el mismo cartucho que hello.c, escrito como una clase de C++.
#include "video.h"
#include "time.h"

#title "Hello, C++"

// Una línea de texto que sabe dónde va en la pantalla.
class Banner {
public:
    Banner( int x, int y, int* text ) : x( x ), y( y ), text( text ) {}

    void draw() {
        print_at( x, y, text );
    }

private:
    int  x;
    int  y;
    int* text;
};

Banner banner( 260, 170, "HELLO, WORLD" );

void main() {
    while( true ) {
        clear_screen( color_blue );
        banner.draw();
        end_frame();
    }
}
```

Qué ha cambiado:

- Una **clase** `Banner` contiene tres miembros (su posición y su texto) y un método, `draw`. Los miembros son `private`: solo los métodos de la propia clase los tocan.
- El **constructor** `Banner( int x, int y, int* text ) : x( x ), y( y ), text( text ) {}` tiene una *lista de inicialización de miembros* que asigna a cada miembro el parámetro del mismo nombre. El estilo que se usa en toda esta serie: los miembros no llevan prefijo ni sufijo, y un parámetro que oculta a un miembro no es problema en una lista de inicialización; en otros sitios, `this->x` dice a cuál te refieres.
- El objeto `banner` es una **global** con argumentos para el constructor. `main` ya no conoce la posición ni el texto, solo `banner.draw()`.
- `void main()` y `while( true )` son formas de C++; `v32c++` escribe `void main(void)` de todos modos.

Compílalo y ejecútalo como antes:

```sh
v32c++ -o obj/hello_class.c hello_class.cpp && ./Make.sh
v32sim -B $BIOS --fast -q -r -x --max-frames=700 --screenshot-at=30 --screenshot-file=shot-%d.png bin/hello_class.v32 </dev/null
```

La captura es la misma que la de arriba. En cuanto al comportamiento, aquí una clase no cambia nada; lo importante es hacia dónde te deja crecer (un `Banner` con muchas propiedades, una clase base para todo lo que se dibuja). La siguiente sección muestra lo que costó.

## Leer el C generado

`-vv` hace que `v32c++` explique el C que escribe con comentarios allí donde la traducción es menos evidente (nunca cambia el código). Este es `obj/hello_class.c` generado con `v32c++ -vv -o obj/hello_class.c hello_class.cpp`, en el orden del archivo:

```c
#include "video.h"
#include "time.h"
/* Auto-generated Vircon32 C -- do not edit by hand. */

struct Banner;


struct Banner {
    int x;
    int y;
    int * text;
};

Banner banner;

void Banner__Banner__int_int_int_ptr(Banner * this, int x, int y, int * text);
void Banner__draw__void(Banner * this);
void main(void);
...
/* C has no implicit object parameter -- this-injection gives every method an explicit 'this' as its first parameter, standing in for what C++'s own 'this' would otherwise mean */
void Banner__Banner__int_int_int_ptr(Banner * this, int x, int y, int * text)
{
    (this->x = x);
    (this->y = y);
    (this->text = text);
}


/* C has no implicit object parameter -- this-injection gives every method an explicit 'this' as its first parameter, standing in for what C++'s own 'this' would otherwise mean */
void Banner__draw__void(Banner * this)
{
    print_at(this->x, this->y, this->text);
}


void main(void)
{
    Banner__Banner__int_int_int_ptr((&banner), 260, 170, "HELLO, WORLD");
    while (true)
    {
        clear_screen(color_blue);
        Banner__draw__void((&banner));
        end_frame();
    }
}
```

Léelo como una lista de movimientos:

1. **La clase es un `struct`**, de tres palabras, en el orden de declaración. Primero se declara el struct por adelantado (`struct Banner;`) para que los structs puedan apuntarse unos a otros. El C de Vircon32 no quiere la palabra `struct` cuando *usas* el tipo, y `v32c++` la quita: `Banner banner;`.
2. **Cada método es una función** llamada `Clase__método__tipos-de-parámetros`: `Banner__draw__void` (un método sin parámetros: `void`). Los tipos de los parámetros forman parte del nombre para que las sobrecargas reciban nombres distintos; un puntero se escribe `ptr`. El constructor es `Banner__Banner__int_int_int_ptr` y no devuelve nada.
3. **`this` es un primer parámetro explícito**, que es todo lo que `this` fue siempre. `x` dentro de `draw` es `this->x` en C.
4. **La llamada al constructor de la global está en `main`.** C no tiene código que se ejecute antes de `main`, así que cada objeto de ámbito de archivo se construye al principio de `main`, en el orden del código fuente, y se destruye (se llama a su destructor, el último construido primero) cuando termina `main`. Esto tiene consecuencias: el objeto no existe mientras se inicializan otras globales, y un programa que no define `main` no construye ninguno. El capítulo [6](06-classes-and-objects.es.md#constructores-y-destructores) vuelve sobre ello.
5. **Las llamadas pasan `&banner`.** `banner.draw()` es `Banner__draw__void((&banner))`: la dirección del objeto y luego los argumentos. No se busca nada en tiempo de ejecución.

> [!NOTE]
> Los nombres que empiezan por `__v32_` en el C generado son del propio transpilador (temporales, el destructor de las globales); tu programa no debería usar ese prefijo. El capítulo [17](17-debugging.es.md#depurar-con-v32sim) enumera los nombres que muestra un depurador.

**Qué más hay en el archivo.** Nada: v32c++ escribe solo lo que usa el programa. `new`, `new[]` y `delete` se traducen a pequeñas funciones auxiliares (`v32_new_...`, `v32_delete`, capítulo [8](08-memory.es.md#new-y-delete)), y `#include "misc.h"` (para `malloc`) viene con ellas, pero un programa que nunca reserva memoria no recibe ninguna de las dos cosas. (La versión 20261128 escribía las funciones auxiliares para cada clase, y como `compile` conserva las funciones a las que nadie llama, `hello_class` salía de 3936 bytes.) El programa en C++ es el programa en C más lo que v32cxx escribió para la clase:

| | cartucho normal | gemelo optimizado |
|---|---|---|
| `hello.c` (C) | 1052 bytes | 676 bytes |
| `hello_class.cpp` (C++) | 1288 bytes | 908 bytes |

Los 236 bytes de diferencia entre los dos cartuchos normales son las dos funciones de la clase y el manejo del struct; `v32opt` también descarta las funciones del SDK a las que nadie llama. Es un recordatorio de que el programa en C++ es el programa en C más lo que v32cxx escribió por ti, y de que puedes mirarlo todo.

## Hacer que se mueva

Un juego necesita estado que cambie. Dos programas, en dos lenguajes, hacen lo mismo: el cartel sigue la cruceta del mando 0 y no se sale de la pantalla. Primero la versión en C, [examples/hello/move_struct.c](examples/hello/move_struct.c), escrita como la escribe un programador de C:

```c
/* move_struct.c: un cartel que sigue la cruceta, en C a secas. Sintaxis de C estándar:
   v32c++ reescribe lo que el dialecto de C propio de Vircon32 no admite (el operador
   ternario, el declarador de array, la palabra clave struct). */
#include "video.h"
#include "input.h"
#include "time.h"

#title   "Hello, mover (C)"
#version 1.0

#define SPEED 4
#define MAX_X 520       /* 640 píxeles - 12 letras * 10 píxeles */
#define MAX_Y 340       /* 360 píxeles - una fila de 20 píxeles */

struct banner {
    int x;
    int y;
    char *text;
};

static int clamp( int v, int lo, int hi )
{
    return v < lo ? lo : v > hi ? hi : v;
}

static void banner_update( struct banner *b )
{
    int dx;
    int dy;
    select_gamepad( 0 );
    gamepad_direction( &dx, &dy );
    b->x = clamp( b->x + dx * SPEED, 0, MAX_X );
    b->y = clamp( b->y + dy * SPEED, 0, MAX_Y );
}

struct banner banner = { 260, 170, "HELLO, WORLD" };
int trail[4];

void main( void )
{
    int i;
    for( i = 0; i < 4; i++ )
        trail[i] = 0;

    while( 1 )
    {
        banner_update( &banner );
        clear_screen( color_blue );
        print_at( banner.x, banner.y, banner.text );
        end_frame();
    }
}
```

Usa cosas que el C de Vircon32 no tiene, y `v32c++` las reescribe. Mira la salida (`v32c++ -o obj/move_struct.c move_struct.c`):

```c
struct banner_tag;


struct banner_tag {
    int x;
    int y;
    char * text;
};

int clamp(int v, int lo, int hi);
void banner_update(banner_tag * b);
void main(void);
banner_tag banner = {260, 170, "HELLO, WORLD"};
int [4] trail;
...
int clamp(int v, int lo, int hi);
void banner_update(banner_tag * b);
void main(void);
banner_tag banner = {260, 170, "HELLO, WORLD"};
int [4] trail;


int clamp(int v, int lo, int hi)
{
    {
        int __v32_ret_tmp0;
        if ((v < lo))
        {
            (__v32_ret_tmp0 = lo);
        }
        else
        {
            if ((v > hi))
            {
                (__v32_ret_tmp0 = hi);
            }
            else
            {
                (__v32_ret_tmp0 = v);
            }
        }
        return __v32_ret_tmp0;
    }
}
```

- `struct banner banner = {...}` pasó a ser `banner_tag banner = {...}`: no hay palabra clave `struct` en el C de Vircon32, y como la *etiqueta* `banner` y la *variable* `banner` comparten nombre (algo legal en C, donde las etiquetas tienen su propio espacio de nombres), la etiqueta se renombró a `banner_tag`.
- `int trail[4];` pasó a ser `int [4] trail;`: el C de Vircon32 escribe el tamaño antes del nombre.
- El **ternario** anidado `v < lo ? lo : v > hi ? hi : v` se convirtió en `if`/`else` que asignan un temporal, porque el C de Vircon32 no tiene `?:`.
- Se eliminó `static` (no hay enlazador, así que de todos modos los nombres de ámbito de archivo forman un único programa) y los `#define` se pasaron tal cual.

Tú escribes C estándar; la tabla del capítulo 5 enumera las particularidades. Ahora la versión en C++, [examples/hello/move_class.cpp](examples/hello/move_class.cpp), con dos clases pequeñas:

```cpp
// move_class.cpp: un cartel que sigue la cruceta. Dos clases, un bucle de fotogramas.
#include "video.h"
#include "input.h"
#include "time.h"

#title   "Hello, mover"
#version 1.0

const int kSpeed = 4;       // píxeles por fotograma
const int kMaxX  = 520;     // 640 píxeles - 12 letras * 10 píxeles
const int kMaxY  = 340;     // 360 píxeles - una fila de 20 píxeles

// Una posición en la pantalla que sabe moverse sin salirse de ella.
class Position {
public:
    Position( int x, int y ) : x( x ), y( y ) {}

    void move( int dx, int dy ) {
        x += dx * kSpeed;
        y += dy * kSpeed;
        if( x < 0 )     x = 0;
        if( x > kMaxX ) x = kMaxX;
        if( y < 0 )     y = 0;
        if( y > kMaxY ) y = kMaxY;
    }

    int x;
    int y;
};

// Una línea de texto que está en una Position y sigue al mando 0 (el primero).
class Banner {
public:
    Banner( int x, int y, int* text ) : pos( x, y ), text( text ) {}

    void update() {
        int dx;
        int dy;
        select_gamepad( 0 );
        gamepad_direction( &dx, &dy );
        pos.move( dx, dy );
    }

    void draw() {
        print_at( pos.x, pos.y, text );
    }

private:
    Position pos;
    int*     text;
};

Banner banner( 260, 170, "HELLO, WORLD" );

void main() {
    while( true ) {
        banner.update();
        clear_screen( color_blue );
        banner.draw();
        end_frame();
    }
}
```

`Position` sabe moverse sin salirse de la pantalla; `Banner` *tiene una* `Position` (un objeto miembro, construido en la lista de inicialización `pos( x, y )`) y lee el mando. Su C generado cuenta la misma historia que antes, un nivel más abajo:

```c
struct Position {
    int x;
    int y;
};

struct Banner {
    Position pos;
    int * text;
};

const int kSpeed = 4;
const int kMaxX = 520;
const int kMaxY = 340;
Banner banner;
...
void Position__move__int_int(Position * this, int dx, int dy)
{
    (this->x += (dx * kSpeed));
    (this->y += (dy * kSpeed));
    if ((this->x < 0))
    (this->x = 0);
    if ((this->x > kMaxX))
    (this->x = ((int)kMaxX));
    if ((this->y < 0))
    (this->y = 0);
    if ((this->y > kMaxY))
    (this->y = ((int)kMaxY));
}
```

`Banner` contiene una `Position` entera (dos palabras) seguida del puntero al texto: los miembros que son objetos se guardan dentro, no se apunta a ellos. `kSpeed`, `kMaxX` y `kMaxY` conservaron sus nombres y siguieron siendo `const int` en el C (esta serie escribe las constantes como `const int` con nombres `kAsí`, o como `#define`). Los dos programas dibujan lo mismo, cosa que puedes comprobar ejecutándolos con la misma entrada guionizada: mantener Right en los fotogramas 30 a 60 y Up en los fotogramas 30 a 50:

```sh
v32c++ -o obj/move_class.c move_class.cpp && ./Make.sh
v32sim -B $BIOS --fast -q -r -x --max-frames=500 --screenshot-at=110 --screenshot-file=shot-%d.png \
       --input='Right@30-60,Up@30-50' bin/move_class.v32 </dev/null
```

![El cartel después de moverse a la derecha y hacia arriba: queda en la parte superior derecha de la pantalla](images/hello-move.png)

El cartel se movió 30 fotogramas a la derecha (4 píxeles cada uno) y 20 hacia arriba desde (260, 170), y las capturas de los dos programas son idénticas byte a byte. (`--input` mantiene un botón pulsado durante un intervalo de fotogramas del cartucho, contados como en `--screenshot-at`.)

> [!TIP]
> `gamepad_direction( &dx, &dy )` escribe -1, 0 o 1 en cada variable. En cambio, la lectura de un botón devuelve el **número de fotogramas** que lleva pulsado (0 o menos cuando está suelto), así que `gamepad_button_a() == 1` significa "recién pulsado". El capítulo [11](11-input.es.md#lo-que-devuelve-una-lectura) lo trata.

## Siguientes pasos

Has recorrido el ciclo completo: escribir C o C++ con directivas, transpilar, compilar, ensamblar, empaquetar y ejecutar, primero a mano y luego con el script de compilación; y has leído el C en que se convierte una clase.

- ¿Quieres entender cada directiva, el XML, los scripts de compilación, otros compiladores de C y las estructuras de proyecto? Capítulo [4](04-the-build-pipeline.es.md).
- ¿Quieres el lenguaje: referencias, sobrecarga, espacios de nombres, cadenas y arrays? Capítulo [5](05-cpp-on-vircon32.es.md).
- ¿Quieres clases, constructores y RAII para juegos? Capítulo [6](06-classes-and-objects.es.md).

---

← [2. Instalación](02-installing.es.md) · [Índice](README.es.md) · [4. El proceso de compilación](04-the-build-pipeline.es.md) →
