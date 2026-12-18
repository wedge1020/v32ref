[English](01-introduction.md) | **Español** | [Français](01-introduction.fr.md)

# 1. Introducción

Este capítulo explica para qué estás programando, qué es `v32cxx` y cómo un archivo de C++ se convierte en un cartucho de Vircon32, por qué la programación orientada a objetos encaja bien en una consola tan pequeña, qué parte de C++ tienes y cuál no, y que el C a secas también funciona. Todavía casi no hay código que escribir; el capítulo [3](03-hello-world.es.md) es donde construyes algo. Si ya conoces Vircon32 y quieres ponerte en marcha, salta a [Instalación](02-installing.es.md).

No necesitas conocer Vircon32. Sí necesitas saber programar y haber visto clases de C++ (un constructor, un método, `public` y `private`): esta serie enseña *C++ con v32cxx en Vircon32*, no C++ desde cero. Dedica su tiempo a lo que es distinto aquí: lo que cuesta cada característica en esta máquina, en qué C se convierte, y cuándo debería usarla un juego.

## Contenido

- [Qué es Vircon32](#qué-es-vircon32)
- [Qué es v32cxx](#qué-es-v32cxx)
- [Por qué programación orientada a objetos aquí](#por-qué-programación-orientada-a-objetos-aquí)
- [El subconjunto: lo que hay](#el-subconjunto-lo-que-hay)
- [Lo que no hay, y por qué](#lo-que-no-hay-y-por-qué)
- [El C a secas también funciona](#el-c-a-secas-también-funciona)
- [Las piezas](#las-piezas)
- [En qué se convierte una clase](#en-qué-se-convierte-una-clase)
- [Lo que no hace v32cxx](#lo-que-no-hace-v32cxx)

## Qué es Vircon32

Vircon32 es una *consola de fantasía*: una consola de videojuegos que nunca se fabricó como producto, definida en cambio por una especificación, con emuladores que la implementan. La máquina es pequeña, sencilla y está completamente especificada, así que puedes entenderla entera. La [serie de ensamblador](../v32as/01-introduction.es.md#qué-es-vircon32) la describe con detalle y la [referencia del ensamblador](../asmref.es.md) es la referencia completa del hardware; las cifras que necesita un programador de C++ son estas (consulta la [referencia rápida del sistema](../asmref.es.md#referencia-rápida-del-sistema)):

| | |
|---|---|
| CPU | 32 bits, 15 millones de ciclos por segundo; a 60 fotogramas por segundo son **250.000 ciclos por fotograma** |
| Pantalla | **640 x 360** píxeles, **60 fotogramas por segundo** |
| Memoria | RAM de 4M palabras (16 MB); una ROM de cartucho de hasta 128M palabras |
| GPU | dibuja *regiones* rectangulares de *texturas* (hasta 256 texturas por cartucho, cada una de hasta 1024 x 1024 píxeles); un presupuesto de píxeles por fotograma de nueve pantallas completas |
| SPU | el chip de sonido: **16 canales**, 44.100 Hz |
| Entrada | **4 mandos**, digitales: cruceta, A, B, X, Y, L, R y Start |
| Almacenamiento | una **tarjeta de memoria** de 256k palabras (1 MB) para las partidas guardadas |

Cuatro propiedades son las que más importan cuando escribes C++ para ella.

**Todo es una palabra de 32 bits.** No hay bytes. `char`, `bool`, `int`, `float` y cualquier puntero ocupan **una palabra**, y `sizeof` cuenta palabras. Una cadena ocupa una palabra por carácter, y un miembro `char` cuesta lo mismo que un `int`. El programa siguiente (`examples/hello/sizes.cpp`) dibuja una tabla de tamaños, para que no tengas que creértelo sin más:

![Los tamaños de char, int, float, punteros y unas cuantas clases, todos contados en palabras](images/ch01-sizes.png)

Una clase son sus miembros dispuestos en orden, una palabra cada uno (`Flags`: 2, `Sprite`: 4). Una clase derivada contiene primero su clase base y después sus propios miembros (`Enemy` es un `Sprite` más una palabra: 5). Una clase con una función `virtual` empieza con una palabra extra, un puntero a su tabla de funciones (`Actor`: el puntero y un `int`: 2). Los capítulos [6](06-classes-and-objects.es.md) y [7](07-inheritance-and-virtual.es.md) parten de aquí.

**Enteros y floats es todo lo que tienes.** `int` es un entero con signo de 32 bits y `float` un número de coma flotante de 32 bits, ambos en hardware; no hay `double` (v32cxx lee `double` como `float`), y `short`, `long` y `unsigned` son el mismo `int` (con un aviso en el caso de `unsigned`). El capítulo [5](05-cpp-on-vircon32.es.md) explica lo que eso significa para tus tipos.

**No hay sistema operativo.** La consola arranca un pequeño programa llamado *BIOS*, que muestra un logotipo y cede el control a tu cartucho. A partir de ahí tu código es dueño de la máquina: habla con la GPU, la SPU y los mandos mediante funciones del SDK (la biblioteca de C oficial de la plataforma), y lleva el tiempo por sí mismo.

**El fotograma es la unidad de tiempo.** Un juego es un bucle. Cada pasada lee la entrada, actualiza el juego, dibuja y luego llama a `end_frame()`, que espera hasta que empieza el siguiente fotograma. Si el trabajo lleva más de 250.000 ciclos, el fotograma llega tarde y el juego se ralentiza. [Cómo se ejecuta un fotograma](../asmref.es.md#cómo-se-ejecuta-un-fotograma) lo describe con precisión, y el capítulo [9](09-game-loop-and-scenes.es.md#el-modelo-de-fotograma) lo trata desde el lado de C++.

Un programa de Vircon32 se distribuye como un **cartucho**, un archivo `.v32` que contiene el programa compilado, las texturas (`.vtex`) y los sonidos (`.vsnd`). El formato del archivo está en [Packed V32 ROM](../asmref.es.md#rom-v32-empaquetada).

## Qué es v32cxx

**v32cxx** es un *transpilador*: lee C++ (o C) y escribe C, en concreto el dialecto de C que acepta el compilador de C propio de Vircon32. El proyecto genera un mismo programa con dos nombres: **`v32c++`** para entrada en C++ y **`v32c`** para entrada en C. Son el mismo programa, y la extensión del archivo que le das (`.cpp` o `.c`) decide qué lenguaje lee.

Así funcionaba la primera implementación de C++, el `cfront` de Bjarne Stroustrup, en los años 80: traducir a C y dejar que un compilador de C de confianza hiciera el resto. Encaja bien con Vircon32, porque Vircon32 ya tiene un compilador de C, un ensamblador y un empaquetador, todos oficiales, y `v32c++` los deja todos tal como están. Su trabajo es solo la parte delantera: las partes de C++ que le faltan a C, y los puntos donde el C de Vircon32 difiere del C estándar.

Lo que hace, en orden:

1. **Preprocesa** tu código fuente: `#include` de tus propios archivos `.hpp` y `.cpp`, `#define`, `#if`, y las directivas de cartucho `#title`, `#texture`, `#sound`.
2. **Lo analiza y lo comprueba**: clases, sobrecarga, control de acceso, `override` y `final`, etc., con errores que nombran tu archivo y tu línea.
3. **Lo traduce** a C: cada clase se convierte en un `struct`, cada método en una función con un `this` explícito, una llamada virtual en una llamada a través de una tabla, la llamada a un destructor se escribe en cada sitio donde termina un ámbito, `new` y `delete` se convierten en llamadas. Después reescribe lo que el C de Vircon32 no admite (no hay `?:`, no se permite la palabra `struct` delante de un nombre de tipo, solo parámetros de una palabra, y unas cuantas decenas de reglas más).
4. **Escribe** el archivo C (`obj/game.c`), una definición de cartucho (`obj/game.xml`) y un script de compilación (`Make.sh`, `Make.bat`).

El script de compilación ejecuta después el `compile` oficial sobre el C, `assemble` sobre el ensamblador, los oficiales `png2vircon` y `wav2vircon` sobre tus imágenes y sonidos, y `packrom` sobre todo ello. Puedes cambiar el compilador de C oficial por el [v32cc](../v32cc/README.es.md) de la comunidad (capítulo [4](04-the-build-pipeline.es.md#elegir-el-compilador-de-c)).

El C generado está pensado para **leerse**. v32cxx empezó como material de un curso para enseñar programación de juegos en Vircon32, empezando por C y pasando a C++, y mostrar cómo se traduce un constructor o una función virtual es tan importante como la herramienta. `v32c++ -vv` añade comentarios a la salida donde la traducción es menos evidente, y esta serie muestra el C generado allí donde enseña algo.

> [!NOTE]
> v32cxx es un **subconjunto** de C++ con una forma deliberada, no un compilador conforme al estándar. Se comprueba contra el compilador, el ensamblador y la consola reales de Vircon32, pero se desarrolla en abierto como proyecto docente y tiene carencias conocidas. El [README](https://github.com/wedge1020/v32cxx/blob/main/README.md) del proyecto es la referencia: enumera todas las opciones y, con franqueza, lo que falta. Cuando esta serie y la herramienta no coincidan, fíate de la herramienta e infórmanos.

## Por qué programación orientada a objetos aquí

¿Es una máquina de 15 MHz con 250.000 ciclos por fotograma el lugar para clases y funciones virtuales? Sí, por tres razones, y con dos precauciones.

- **Una clase no cuesta nada que no veas.** Una clase es un `struct`, y un método no virtual es una función normal que recibe el objeto como primer argumento. `ship.update()` es la llamada `Ship__update__void(&ship)`. No hay maquinaria oculta detrás (ni información de tipos en tiempo de ejecución, ni excepciones, ni metadatos), así que un programa escrito con clases se ejecuta como el programa en C que habrías escrito a mano, y puedes leer ese C.
- **El hardware es predecible.** La CPU no tiene caché ni *pipeline*: cada instrucción tiene un coste fijo que figura en la referencia, así que "¿cuánto cuesta esta abstracción?" tiene una respuesta que puedes medir. Esta serie lo mide donde importa (el capítulo [7](07-inheritance-and-virtual.es.md#lo-que-cuesta-una-llamada-virtual) cronometra una llamada virtual).
- **Los juegos están hechos de objetos.** Una nave, una bala, una pala, una escena, un mando, un canal de sonido: cada uno tiene estado y comportamiento, y algunos vienen en familias (un enemigo *es una* entidad). Una `Scene` con `update()` y `draw()` virtuales es una pantalla de título, de juego y de fin de partida más limpia que un `switch` sobre un número de estado. Los constructores y destructores mantienen ordenados los recursos (una textura seleccionada, un canal, un bloque de memoria): *RAII*, capítulo [6](06-classes-and-objects.es.md#constructores-y-destructores).

Las precauciones:

- **Las llamadas no son baratas.** La convención de llamada oficial pasa todos los argumentos por la pila y no mantiene vivo ningún registro a través de una llamada (la sección de la [convención de llamada](../asmref.es.md#convención-de-llamada) tiene los detalles). Un pequeño método de acceso llamado en un bucle interno cuesta ciclos de verdad, y una llamada virtual cuesta un poco más. Escribe el bucle caliente de forma sencilla; usa las abstracciones a su alrededor.
- **La memoria es un montón (heap) direccionado por palabras con `malloc`.** `new` está permitido, pero un juego que reserva memoria en cada fotograma es un juego que acabará fallando. El capítulo [8](08-memory.es.md) muestra dónde deberían vivir los objetos (globales, la pila, *pools*) y los asignadores que ofrece v32cxx.

Los juegos de esta serie (Pong, Snake y un scroller, capítulos [13](13-tutorial-pong.es.md) a [15](15-tutorial-scroller.es.md)) están diseñados de la forma que mejor encaja con C++: jerarquías de clases, tipos valor, RAII, escenas. No son adaptaciones de las versiones en ensamblador o Lua de las series hermanas ([v32as](../v32as/README.es.md), [v32lua](../v32lua/README.es.md)), aunque compararlas es instructivo.

## El subconjunto: lo que hay

La lista del README del proyecto es larga; esta es la parte que importa para los juegos, con el capítulo que la enseña.

| Característica | En v32cxx | Capítulo |
|---|---|---|
| `class` / `struct`, `public` / `protected` / `private`, `friend` | sí; el acceso se hace cumplir, también a través de la herencia | [6](06-classes-and-objects.es.md) |
| constructores, destructores, listas de inicialización de miembros, argumentos por defecto, constructores de copia | sí; los destructores se ejecutan en cada salida de ámbito | [6](06-classes-and-objects.es.md#constructores-y-destructores) |
| objetos en la pila, como globales, en arrays, como miembros, como temporales, en el montón | sí; los objetos de ámbito de archivo se construyen al principio de `main` | [6](06-classes-and-objects.es.md), [8](08-memory.es.md#dónde-viven-los-objetos) |
| herencia simple, `virtual`, virtuales puras, destructores virtuales, `override`, `final` | sí | [7](07-inheritance-and-virtual.es.md) |
| sobrecarga de operadores (aritméticos, de comparación, `[]`, `()`, `++`, `->`, `*`), operadores de conversión | sí | [6](06-classes-and-objects.es.md#tipos-valor-y-operadores) |
| referencias, `const` (aceptado, no se hace cumplir) | sí | [5](05-cpp-on-vircon32.es.md#referencias) |
| sobrecarga de funciones y métodos, argumentos por defecto | sí; una llamada ambigua es un error | [5](05-cpp-on-vircon32.es.md#sobrecarga) |
| espacios de nombres, `using`, `enum class`, `auto`, `for` basado en rangos, `nullptr` | sí | [5](05-cpp-on-vircon32.es.md#espacios-de-nombres) |
| `new` / `delete` / `new[]` / `delete[]` | sí: el `malloc` del SDK, una arena o un recolector de basura | [8](08-memory.es.md#new-y-delete) |
| `std::string`, `std::array<T, N>`, `std::vector<T>` | sí, como formas fijas que expande el transpilador, no como plantillas | [16](16-containers-strings-and-generics.es.md) |
| todo el lenguaje de sentencias de C: `switch`, `goto`, `?:`, punteros a función, uniones, operaciones de bits | sí | [5](05-cpp-on-vircon32.es.md) |
| ensamblador en línea (`asm { }`), tipos `native` para structs de C de las cabeceras | sí | [18](18-advanced-features.es.md#ensamblador-en-línea) |
| cabeceras de C++ para el SDK (`<v32/video.hpp>`, ...) con guardas RAII | sí | [Instalación](02-installing.es.md#dónde-encuentra-v32cxx-sus-cabeceras) |

## Lo que no hay, y por qué

Cuatro cosas están **fuera del alcance para siempre**: las plantillas, las excepciones, la información de tipos en tiempo de ejecución (RTTI) y la herencia múltiple. El proyecto lo dice claramente, para poder terminarse algún día, y en una consola como esta la pérdida es pequeña:

| Falta | Lo que verás | Por qué aquí es aceptable |
|---|---|---|
| **plantillas** | `syntax error, unexpected '<'` | `std::array`, `std::vector` y `std::string` vienen integrados, expandidos por tipo de elemento; para tus propios contenedores, escribe una clase (o una macro) por tipo. Capítulo [16](16-containers-strings-and-generics.es.md) |
| **excepciones** | `try` es un error de sintaxis | En un juego de consola no hay nadie que capture un error; comprueba un valor de retorno, y usa RAII para la limpieza |
| **RTTI** | `dynamic_cast` se acepta con un aviso y funciona como `static_cast`: sin comprobación en tiempo de ejecución | Guarda un miembro `kind`, o una función virtual que diga qué eres |
| **herencia múltiple** | `class C : public A, public B` es un error de sintaxis | La herencia simple más la composición cubren las jerarquías de entidades (capítulo [7](07-inheritance-and-virtual.es.md)) |

Y algunas cosas que faltan *hoy*, no por principio: los miembros de clase `static` (un error claro), `constexpr`, las lambdas, `mutable`, las clases anidadas y los enums de ámbito de clase (errores de sintaxis). Usa una variable de ámbito de archivo o un espacio de nombres en lugar de miembros estáticos, `const int` o `#define` en lugar de `constexpr`, y declara fuera la clase "anidada" o el enum. [Lo que no hay](05-cpp-on-vircon32.es.md#lo-que-no-hay), en el capítulo 5, tiene los detalles y las soluciones.

## El C a secas también funciona

v32cxx también lee **C**. `v32c++ game.c` y `v32c game.c` hacen lo mismo: un archivo con extensión `.c` se transpila como C. Esto importa por tres razones.

- **El C es un comienzo suave.** El capítulo [3](03-hello-world.es.md#primero-un-programa-en-c) construye primero un cartucho a partir de un archivo C y luego escribe el mismo programa como una clase de C++, para que veas exactamente lo que aportan las clases.
- **El C++ puede usar C libremente.** Un archivo `.cpp` es el subconjunto de C más las clases; mezclar `struct`s y funciones libres con clases es normal, y a menudo lo correcto para las partes calientes de un juego.
- **Puede que ya tengas C.** Entra sintaxis de C estándar y sale C de Vircon32. Puedes escribir `int scores[4];`, `x ? a : b`, `struct S s;` y declaraciones de funciones al estilo K&R, y el compilador de Vircon32 (que quiere `int [4] scores;`, no tiene `?:` y rechaza `struct` delante de un tipo) nunca las ve. La demostración del proyecto convierte el juego de Unix Rogue a partir de su código fuente original. Los detalles están en [docs/C_INPUT.md](https://github.com/wedge1020/v32cxx/blob/main/docs/C_INPUT.md), y el capítulo [18](18-advanced-features.es.md#mezclar-c-y-c) trata los archivos C, las bibliotecas y la mezcla.

## Las piezas

Una compilación es una cadena de herramientas pequeñas. Esto es todo lo que interviene entre tu código fuente y la pantalla:

```mermaid
flowchart TD
    CPP["game.cpp / game.c<br/>(con #title #texture #sound dentro)"]
    HDR["tus archivos .hpp<br/>y v32/*.hpp"]
    SDK["cabeceras del SDK<br/>video.h input.h ..."]
    PNG["imágenes PNG"]
    WAV["sonidos WAV"]
    V32CXX["v32c++ / v32c<br/>(el transpilador)"]
    C["obj/game.c<br/>(C de Vircon32)"]
    XML["obj/game.xml<br/>obj/gameOpt.xml"]
    MAKE["Make.sh / Make.bat"]
    COMPILE["compile<br/>(o v32cc)"]
    ASM["obj/game.asm"]
    OPT["v32opt<br/>(opcional)"]
    OASM["obj/gameOpt.asm"]
    ASSEMBLE["assemble<br/>(o v32as)"]
    VBIN["obj/game.vbin<br/>(el programa)"]
    P2V["png2vircon"]
    W2V["wav2vircon"]
    PACK["packrom"]
    V32["bin/game.v32<br/>(el cartucho)"]
    EMU["emulador de Vircon32"]
    SIM["v32sim<br/>(depurador / sin interfaz)"]

    CPP --> V32CXX
    HDR --> V32CXX
    SDK -. "leídas por sus macros y tipos" .-> V32CXX
    V32CXX --> C
    V32CXX --> XML
    V32CXX --> MAKE
    C --> COMPILE
    SDK -. "incluidas por" .-> COMPILE
    COMPILE --> ASM
    ASM -.-> OPT --> OASM
    ASM --> ASSEMBLE
    OASM -.-> ASSEMBLE
    ASSEMBLE --> VBIN
    PNG --> P2V --> VTEX[".vtex"]
    WAV --> W2V --> VSND[".vsnd"]
    VBIN --> PACK
    VTEX --> PACK
    VSND --> PACK
    XML --> PACK
    PACK --> V32
    V32 --> EMU
    V32 --> SIM
```

Paso a paso:

1. **Escribes `game.cpp`** (y los archivos `.hpp` que incluye). Además del código, lleva hasta cinco *directivas de cartucho*: el título, un título para la compilación optimizada, la versión, las texturas y los sonidos ([capítulo 4](04-the-build-pipeline.es.md#las-directivas-de-cartucho)).
2. **`v32c++` lo transpila** a `obj/game.c`. También escribe `obj/game.xml`, la definición del cartucho que lee `packrom`, y `Make.sh` / `Make.bat`, que repiten toda la cadena con un solo comando.
3. **`compile`**, el compilador de C oficial, convierte el C en ensamblador. (Con el `v32cc` de la comunidad este paso es distinto y el ensamblador debe ser `v32as`; el capítulo 4 lo explica.)
4. **`v32opt`**, si está instalado, lee ese ensamblador y escribe un `gameOpt.asm` más pequeño y rápido: se compila un *gemelo* optimizado del cartucho junto al normal.
5. **`assemble`** convierte el ensamblador en un `.vbin`, el código máquina.
6. **`png2vircon` y `wav2vircon`** convierten las imágenes y los sonidos a los formatos de la consola. Las texturas y los sonidos no están en el programa: el programa los selecciona por número.
7. **`packrom`** lee el XML, que nombra los archivos `.vbin`, `.vtex` y `.vsnd`, y empaqueta un único `game.v32`.
8. **El emulador** (o `v32sim`) ejecuta el `.v32`: primero la BIOS, luego tu cartucho.

Quién proporciona cada programa:

| Programa | De dónde | ¿Necesario? |
|---|---|---|
| `v32c++` y `v32c` | **v32cxx**, la herramienta de esta serie | sí |
| `compile`, `assemble`, `packrom`, `png2vircon`, `wav2vircon` | las **Dev Tools** oficiales | sí (los dos últimos solo para texturas y sonidos) |
| un emulador | el **Emulator** oficial | sí, para jugar |
| `v32sim` | comunidad: simulador y depurador en modo texto | opcional, muy útil |
| `v32opt` | comunidad: optimizador de ensamblador | opcional |
| `v32cc`, `v32as` | comunidad: compilador de C y ensamblador, usados en lugar de `compile` y `assemble` | opcional |

El capítulo [2](02-installing.es.md) muestra cómo conseguir cada uno.

> [!NOTE]
> Rara vez ejecutas los pasos a mano. `Make.sh` lo hace todo, y el capítulo [4](04-the-build-pipeline.es.md#scripts-de-compilación-generados) lo lee línea a línea. El capítulo [3](03-hello-world.es.md) hace la primera compilación a mano *a propósito*, una vez, para que veas qué hace cada herramienta y qué contiene cada archivo.

## En qué se convierte una clase

Ten esta imagen en la cabeza y el resto de la serie será fácil de ubicar. Este es todo el primer programa en C++ del capítulo 3, una clase con un constructor y un método:

```cpp
class Banner {
public:
    Banner( int x, int y, int* text ) : x( x ), y( y ), text( text ) {}
    void draw() { print_at( x, y, text ); }
private:
    int x;
    int y;
    int* text;
};

Banner banner( 260, 170, "HELLO, WORLD" );
```

y esto es lo que escribe `v32c++` para ella (recortado; el listado completo está en el capítulo [3](03-hello-world.es.md#leer-el-c-generado)):

```c
struct Banner {
    int x;
    int y;
    int * text;
};

Banner banner;

void Banner__Banner__int_int_int_ptr(Banner * this, int x, int y, int * text)
{
    (this->x = x);
    (this->y = y);
    (this->text = text);
}

void Banner__draw__void(Banner * this)
{
    print_at(this->x, this->y, this->text);
}

void main(void)
{
    Banner__Banner__int_int_int_ptr((&banner), 260, 170, "HELLO, WORLD");
    ...
        Banner__draw__void((&banner));
```

Hay tres cosas que ver. La clase es un `struct` normal de tres palabras. Cada función tiene un **nombre decorado** (*mangled*: `Clase__método__tipos-de-parámetros`), de modo que las sobrecargas reciben nombres distintos, y recibe `this` como primer argumento explícito. Y el objeto global `banner` no tiene llamada al constructor en su declaración: la llamada se trasladó al principio de `main`, porque C no tiene código que se ejecute antes de `main`. Cada característica de esta serie es una variación de estos tres movimientos.

## Lo que no hace v32cxx

Para dejar claras las expectativas desde el principio:

- **No ejecuta tu programa.** Produce C. Compilar y ejecutar es trabajo de otras herramientas.
- **No es un compilador de C++ completo.** No hay plantillas, excepciones, RTTI ni herencia múltiple, y hay una lista de carencias más pequeñas. Rechaza con un error lo que no sabe hacer en lugar de adivinar; los casos que requieren tu atención se enumeran en el capítulo [5](05-cpp-on-vircon32.es.md#lo-que-no-hay).
- **No oculta la máquina.** `int` es una palabra, `float` es el único tipo de coma flotante, la memoria son palabras, y las funciones del SDK son las funciones de C de la plataforma. Las cabeceras de C++ las envuelven (nunca las sustituyen), y siempre puedes llamar directamente a la API de C.
- **No sustituye a las demás herramientas.** `compile`, `assemble`, `packrom`, `png2vircon` y `wav2vircon` son las oficiales, usadas tal cual.

Siguiente: [instalar las herramientas](02-installing.es.md).

---

[Índice](README.es.md) · [2. Instalación](02-installing.es.md) →
