[English](17-debugging.md) | **Español** | [Français](17-debugging.fr.md)

# 17. Depuración

Un cartucho de C++ pasa por más herramientas que uno de ensamblador (v32c++, un compilador de C, el ensamblador, `packrom`), y un error puede notificarlo cualquiera de ellas, cada una con su propia voz. Este capítulo sigue el problema a lo largo de esa cadena: primero los **diagnósticos** (lo que dice v32c++, lo que dice el compilador de C y cómo hacer que el segundo hable en términos de tus líneas de C++), luego **leer el C generado** (`-vv`, `-vvv`), después los **mapas de depuración** y v32sim usado como depurador a nivel de código fuente con cartuchos de C++ (puntos de ruptura en funciones y en `file:line`, trazas de la pila de llamadas, variables locales, objetos, puntos de vigilancia, perfiles), luego los **errores de CPU** que puede provocar un programa en C++ y, por último, un catálogo de **errores habituales** con sus síntomas.

Necesitas los capítulos [3](03-hello-world.es.md) y [4](04-the-build-pipeline.es.md) (compilar un cartucho), y los capítulos [6](06-classes-and-objects.es.md) y [7](07-inheritance-and-virtual.es.md) para los ejemplos con clases. Los programas están en [`examples/ch17-debugging/`](examples/ch17-debugging/). Todo se ejecutó con v32cxx 20270101-release, v32cc 20270101-release, v32as 20270101-release, v32opt y v32sim 20270101-release y la StandardBios (`$BIOS` es la ruta de su `StandardBios.v32`); cada sesión es salida real, recortada donde se indica. Para la parte de hardware de un cuelgue, consulta la tabla de errores de CPU de la [referencia](../asmref.es.md#códigos-de-error-de-la-cpu) y el capítulo 15 de la [serie de ensamblador](../v32as/15-debugging.es.md#errores-de-cpu).

> [!TIP]
> El [tutorial de v32sim](../v32sim/README.es.md) trata el depurador en profundidad, para todos los lenguajes: depuración a nivel de código fuente ([capítulo 7](../v32sim/07-source-level-debugging.es.md)), scripts por lotes, entrada guionizada, conjuntos de pruebas, estadísticas por fotograma y el perfilador.

## Contenido

- [Leer los diagnósticos](#leer-los-diagnósticos)
- [Leer el C generado](#leer-el-c-generado)
- [Mapas de depuración: -g](#mapas-de-depuración--g)
- [Depurar con v32sim](#depurar-con-v32sim)
- [Errores de CPU](#errores-de-cpu)
- [Errores habituales](#errores-habituales)
- [Una lista de comprobación](#una-lista-de-comprobación)

## Leer los diagnósticos

La compilación de un cartucho tiene cuatro sitios donde fallar, y saber cuál de ellos ha hablado es la mitad del arreglo.

```mermaid
flowchart LR
    A[game.cpp] -->|v32c++| B[game.c]
    B -->|compile o v32cc| C[game.asm]
    C -->|assemble o v32as| D[game.vbin]
    D -->|packrom| E[game.v32]
    A -. sintaxis, semántica, no soportado, avisos .-> X1((v32c++))
    B -. nombres no declarados, tipos erróneos .-> X2((compilador de C))
    C -. instrucción desconocida en bloques asm .-> X3((ensamblador))
    D -. falta una textura o un sonido .-> X4((packrom))
```

### v32c++: sintaxis, semántica y funciones no soportadas

Los mensajes tienen la forma `file:line: error: text` (los semánticos, `semantic error at file:line: text`), la forma a la que saben saltar los editores y `make`. v32c++ no dice nada cuando todo va bien, termina con estado 1 ante cualquier error y no escribe ningún archivo de salida. Cuatro archivos pequeños de [`diagnostics/`](examples/ch17-debugging/diagnostics/) muestran los tipos.

Los **errores de sintaxis** se notifican donde los detectó el analizador, que a menudo es la línea *siguiente* al error. [`syn.cpp`](examples/ch17-debugging/diagnostics/syn.cpp) olvida un `;` después de `int y` en la línea 7:

```sh
$ v32c++ -o obj/syn.c syn.cpp
syn.cpp:8: error: syntax error, unexpected VOID_KW, expecting ';' or ':'
---- parse failed for syn.cpp ----
```

Los nombres de los tokens son los de la gramática (`VOID_KW`, `INT_KW`), no los de C++; léelos como "la palabra clave `void`". Cuando un mensaje no tenga sentido, mira la línea de arriba.

Los **errores semánticos** vienen de la pasada que conoce las clases. [`sem.cpp`](examples/ch17-debugging/diagnostics/sem.cpp) llama a un método con pocos argumentos y toca un miembro privado; v32c++ notifica ambos antes de detenerse:

```sh
$ v32c++ -o obj/sem.c sem.cpp
semantic error at sem.cpp:14: 'move' expects 1 argument(s), but 0 were given
semantic error at sem.cpp:15: 'secret' is a private member of class 'Ball' and cannot be accessed here
---- 2 semantic error(s) in sem.cpp ----
```

Las **funciones no soportadas** lo dicen, o fallan como error de sintaxis en el primer token que la gramática no tiene. [`unsup.cpp`](examples/ch17-debugging/diagnostics/unsup.cpp) usa un miembro de datos `static` y una lambda:

```sh
$ v32c++ -o obj/unsup.c unsup.cpp
unsup.cpp:4: error: static class members are not supported: use a variable or a function at file scope (a namespace groups them, `namespace CounterData { int count; int next(); }`)
unsup.cpp:8: error: syntax error, unexpected '['
---- parse failed for unsup.cpp ----
```

Las plantillas, las excepciones, RTTI y la herencia múltiple también se rechazan, y no se van a añadir; consulta el [capítulo 5](05-cpp-on-vircon32.es.md#lo-que-no-hay).

### Avisos de v32c++

Un aviso se imprime con su tipo entre corchetes y no detiene la compilación. [`warn.cpp`](examples/ch17-debugging/diagnostics/warn.cpp) usa `unsigned`, que Vircon32 no tiene (todo entero es una palabra de 32 bits con signo):

```sh
$ v32c++ -o obj/warn.c warn.cpp
warn.cpp:5: warning: `unsigned` is treated as plain int (Vircon32 has only a signed 32-bit integer): <, >, /, % and >> on it are done as unsigned operations (see --no-unsigned-ops); a conversion to float above 2^31 still reads it as negative (reported once) [-Wunsigned]
```

`v32c++ --list-warnings` enumera los tipos (`rom`, `unsigned`, `dropped-args`, `vector-destructor`, `include-in-body`, `undefined-reference`, `no-effect`, `dynamic-cast`, ... diecinueve en total), y `--warn-error` los convierte todos en errores, o solo los tipos que nombres (`--warn-error=unsigned,vector-destructor`). Una compilación de publicación que tiene que salir limpia lo usa:

```sh
$ v32c++ --warn-error -o obj/warn.c warn.cpp
warn.cpp:5: warning: `unsigned` is treated as plain int ... [-Wunsigned]
---- 1 warning(s) treated as errors (--warn-error) ----
$ echo $?
1
```

### El compilador de C

v32c++ no lo comprueba todo: un miembro que no existe, un nombre no declarado o una llamada a una función del SDK que no existe pasan sin problemas, y es el **compilador de C** el que los encuentra. [`cerr.cpp`](examples/ch17-debugging/diagnostics/cerr.cpp) tiene tres errores de ese tipo (`b.speed`, `undefinedName` y `draw_rectangle`, que el SDK no tiene: los rectángulos se dibujan con la región de la BIOS, [capítulo 10](10-graphics.es.md#dibujar)):

```sh
$ v32c++ -o obj/cerr.c cerr.cpp
$ echo $?
0
$ compile obj/cerr.c -o obj/cerr.asm
obj/cerr.c:24:8: fatal error: "speed" is not a member of type "Ball"
compile: error: compilation terminated
$ echo $?
1
```

El `compile` oficial se detiene en el **primer** error y nombra una línea del *C* generado (`obj/cerr.c:24`), no de tu C++. Hay dos formas de llegar desde ahí a tu código fuente:

1. El **mapa de líneas** que escribe `-g`, `obj/cerr.c.debug`, con una fila `c_path,c_line,cpp_path,cpp_line[,function]` por cada línea mapeada. Busca la fila más cercana en la 24 o por encima (`obj/cerr.c,24,cerr.cpp,13`: la línea 13 de `cerr.cpp`).
2. **v32cc**, el compilador de C de la comunidad, lee los marcadores `#line`, así que con `--line-markers` sus mensajes nombran tu archivo y tu línea, y notifica todos los errores que encuentra, no solo el primero:

```sh
$ v32c++ --line-markers -o obj/cerr2.c cerr.cpp
$ v32cc -S --target-compat=v32cxx obj/cerr2.c -o obj/cerr2.asm
cerr.cpp:13:8: error: no member named 'speed' in struct Ball
cerr.cpp:13:14: error: cannot assign int to struct Ball
cerr.cpp:14:14: error: 'undefinedName' undeclared
cerr.cpp:15:5: warning: implicit declaration of function 'draw_rectangle' [-Wimplicit-function]
v32cc: error: parser finished with errors
```

Aunque publiques con el compilador oficial, compilar con `--compiler=v32cc` mientras arreglas un montón de errores es una buena costumbre; consulta el [capítulo 4](04-the-build-pipeline.es.md#elegir-el-compilador-de-c) y el [capítulo 18](18-advanced-features.es.md#el-backend-v32cc).

### El ensamblador y packrom

Aquí los errores son más raros y casi siempre vienen de `asm` en línea o de un recurso que falta: una instrucción que el ensamblador no conoce (`obj/asm.asm:997: parser error: invalid start of sentence: Identifier: nop`: Vircon32 no tiene `nop`) o una ruta de `#texture` o `#sound` que no existe (la notifica `Make.sh` cuando convierte los recursos). Arregla el archivo que nombra el mensaje; los números de línea se refieren al `.asm` generado.

### Argumentos sin usar

El compilador oficial avisa de cada argumento de función que no se usa, y se detiene a los diez avisos. El `this` oculto de un método que no toca ningún miembro ya no cuenta: desde v32cxx `20261204-dev`, un método así empieza con un `this;` suelto. Lo que queda es algún parámetro tuyo que nada lee, y los parámetros de unos pocos métodos de `std::string` (`reserve(int n)` no hace nada). Los avisos son sobre el C generado, no sobre tu lógica:

```sh
$ ./Make.sh
...
obj/strings.c:193:42: warning: argument "n" is not used
```

`--silence-unused-args` hace que cada función que ignora un parámetro empiece con un `name;` suelto, que el compilador cuenta como un uso, a cambio de un poco de código por parámetro; con ella, la compilación no dice nada. Úsala en `v32c++` (el `Make.sh` generado la repite). Cuando hay más de diez, solo ves los diez primeros, y por eso una lista larga puede parecer que termina de golpe.

Un segundo aviso, inofensivo, es `variable "Base_vtable_instance" is not used`: la vtable de una clase cuyo propio constructor no llama nadie (una base abstracta, por ejemplo, porque cada constructor derivado instala su propia tabla). No cambia el programa.

## Leer el C generado

Cuando el comportamiento te sorprenda, lee lo que escribió v32c++. `-v` imprime las etapas; **`-vv`** además escribe comentarios en el C donde la traducción es menos obvia: vtables, el `this` explícito, en qué se convierten `new` y `delete`, destructores al salir de un ámbito, llamadas virtuales. Nunca cambia el código. [`shapes.cpp`](examples/ch17-debugging/shapes.cpp) es una pequeña jerarquía (`Shape`, `Rect : Shape`, `Square : Rect`, todas con un `area()` virtual) que se usa en el resto del capítulo:

```cpp
// shapes.cpp: una pequeña jerarquía de clases para depurar (capítulo 17)
#title "Debug me"
#version 1.0

#include "video.h"
#include "time.h"

// Clase base: un objeto con una posición y un area() virtual.
class Shape {
public:
    int x;
    int y;
    Shape(int x, int y) : x(x), y(y) {}
    virtual int area() { return 0; }
};

class Rect : public Shape {
public:
    int w;
    int h;
    Rect(int x, int y, int w, int h) : Shape(x, y), w(w), h(h) {}
    virtual int area() {
        int result = w * h;
        return result;
    }
};

class Square : public Rect {
public:
    Square(int x, int y, int side) : Rect(x, y, side, side) {}
};

int total(Shape *list[], int count) {
    int sum = 0;
    for (int i = 0; i < count; i++) {
        int a = list[i]->area();
        sum += a;
    }
    return sum;
}

int grandTotal = 0;

void main() {
    Rect r(10, 20, 3, 4);
    Square s(0, 0, 5);
    Shape *shapes[2];
    shapes[0] = &r;
    shapes[1] = &s;
    grandTotal = total(shapes, 2);
    while (true) {
        clear_screen(color_black);
        print_at(10, 10, "debug me");
        end_frame();
    }
}
```

`v32c++ -vv -o obj/shapes.c shapes.cpp` da, en parte (aquí se han cortado los comentarios largos):

```c
/* a vtable type: one function-pointer field per virtual method, ... */
struct Shape_VTable {
    int(Shape *)* Shape__area__void;
};

struct Shape {
    /* C has no built-in dynamic dispatch -- this pointer to a table of function pointers ... */
    Shape_VTable *vtable;
    int x;
    int y;
};

/* every object of this class points its own vtable field at THIS single, shared instance ... */
Rect_VTable Rect_vtable_instance = {
    (int(Shape *)*)&Rect__area__void
};

void Rect__Rect__int_int_int_int(Rect * this, int x, int y, int w, int h)
{
    Shape__Shape__int_int(((Shape *)this), x, y);
    (this->w = w);
    (this->h = h);
    (this->vtable = (&Rect_vtable_instance));
}

int total__Shape_ptr_ptr_int(Shape * * list, int count)
{
    int sum = 0;
    for (int i = 0; (i < count); (i++))
    {
        Shape * v32_temp_0 = list[i];
        int a = v32_temp_0->vtable->Shape__area__void(v32_temp_0);
        (sum += a);
    }
    ...
```

Todo lo que necesitas para depurar una clase está en este C: un objeto es un struct cuya **primera palabra es el puntero a la vtable**, después los campos de la clase base y luego los de la derivada (`vtable, x, y, w, h` para un `Rect`); un método es una función cuyo nombre deletrea la clase, el método y los tipos de los parámetros (`Rect__area__void`) y cuyo primer parámetro es `this`; un constructor asigna el puntero a la vtable **después** de que se haya ejecutado el constructor base, así que una llamada virtual dentro de un constructor base llega a la versión de la base, como en C++; y una llamada virtual es `p->vtable->name(p)`. Los nombres que empiezan por `__v32_` (`__v32_ret_tmp0`) son variables temporales del transpilador.

**`-vvv`** añade los volcados internos y, lo que es útil, un **registro de notas de traducción** (*lowering notes*): una línea por cada sitio donde v32c++ reescribió tu código para sortear una peculiaridad del compilador de Vircon32. [`lowering.cpp`](examples/ch17-debugging/lowering.cpp) tiene un operador ternario en una declaración y un desplazamiento con signo:

```sh
$ v32c++ -vvv -o obj/lowering.c lowering.cpp 2>&1 | sed -n '/lowering notes/,$p'
---- lowering notes (quirk-driven rewrites) ----
line 3: rewrote `m = cond ? a : b` (declaration) into an if/else
line 4: rewrote a signed `>>` as an arithmetic shift (Vircon32's shift is logical; --no-signed-shift to keep it, or use `unsigned`)
stage 4: running code generator
wrote generated Vircon32 C to obj/lowering.c
```

Si una línea crítica es más lenta de lo que parece, mira las notas: un `>>` con signo son unas cuantas instrucciones, no una (la opción `--no-signed-shift` conserva el desplazamiento lógico de una sola instrucción, que es incorrecto para los números negativos).

## Mapas de depuración: -g

`-g` hace que v32c++ escriba `<output>.c.debug`, una tabla dispersa que relaciona las líneas del C generado con tu código fuente, siguiendo el modelo de los mapas de depuración del propio Vircon32. Para `shapes.cpp`:

```text
obj/shapes.c,69,shapes.cpp,13,Shape__Shape__int_int
obj/shapes.c,77,shapes.cpp,14,Shape__area__void
obj/shapes.c,87,shapes.cpp,21,Rect__Rect__int_int_int_int
obj/shapes.c,96,shapes.cpp,22,Rect__area__void
obj/shapes.c,98,shapes.cpp,23
obj/shapes.c,99,shapes.cpp,24
obj/shapes.c,106,shapes.cpp,30,Square__Square__int_int_int
```

El mapa por sí solo es para ti y para las herramientas que lo leen. Para usarlo desde un depurador, la línea de C tiene que llegar al ensamblador y al cartucho, y eso depende del compilador:

| | `compile -g` oficial + `assemble -g program` | `v32cc -g` + `v32as -g` (`--compiler=v32cc`) |
|---|---|---|
| La línea de código que muestra v32sim | una línea del **C** generado (`shapes.c:96`) | una línea de tu **C++** (`shapes.cpp:24`) |
| `break FUNCTION` | sí, por el nombre en C (`Rect__area__void`) | sí |
| `break FILE:LINE` | el archivo `.c` | tu archivo `.cpp` |
| `bt`, `finish`, `next`, `until` | sí | sí |
| `locals`, `print` de variables locales | no | sí, con los nombres de C++ |

El compilador oficial rechaza `#line`, así que con él la línea de C++ solo se puede buscar a mano en el mapa `.c.debug`. Con v32cc, `--line-markers` (implícito en `-g --compiler=v32cc`) escribe `#line N "file.cpp"` antes de cada función y cada sentencia, v32cc lleva el archivo y la línea a comentarios `;@src` en el ensamblador y `;@var` para cada variable local, `v32as -g` los convierte en `.vbin.debug` y `.vbin.vars`, y v32sim los lee de junto al cartucho. Un solo comando lo prepara todo:

```sh
$ v32c++ -g --compiler=v32cc --assembler=v32as -o obj/shapes.c shapes.cpp
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
```

El `Make.sh` generado ejecuta `v32cc -S --target-compat=v32cxx -g` y `v32as -g -B -c`, y después `packrom`; `obj/` acaba conteniendo `shapes.asm.debug`, `shapes.vbin.debug`, `shapes.vbin.vars` y `shapes.vbin.sym` junto al XML del cartucho, y `bin/shapes.v32` es el cartucho. El código que escribe el transpilador sin equivalente en C++ (los asignadores `v32_new_*`, una llamada a un destructor al salir de un ámbito, el epílogo de una función) toma la línea de la sentencia más cercana, y la `}` de cierre de una función muestra la línea siguiente a su última sentencia.

Con el compilador oficial la compilación se hace a mano, ya que `Make.sh` no pasa `-g` a `compile` ni a `assemble`:

```sh
$ v32c++ -g -o obj/shapes.c shapes.cpp
$ compile -g obj/shapes.c -o obj/shapes.asm
$ assemble -g program obj/shapes.asm -o obj/shapes.vbin
$ mkdir -p bin && packrom obj/shapes.xml -o bin/shapes.v32
```

(`program` es el modo de referencia del ensamblador oficial: direcciones en palabras relativas al comienzo del programa, que es lo que espera v32sim.)

> [!TIP]
> Depura el cartucho **normal**, `bin/shapes.v32`, no `shapesOpt.v32`. `v32opt` reescribe el código y lleva variables a registros; v32sim las sigue mediante los registros `;@home` cuando puede y muestra `<optimized out>` cuando no, pero la compilación directa es la que dice la verdad sobre tu código fuente.

## Depurar con v32sim

[v32sim](https://github.com/wedge1020/v32sim) ejecuta el cartucho y hace también de depurador. Arráncalo con la BIOS, `-L src` (modo a nivel de código fuente: `step` y `next` avanzan por líneas de código, mostrando la línea en cada parada) y `--source`. Los comandos vienen del terminal, o de un archivo o de la entrada estándar en modo por lotes (`-q`), que es lo que usan las sesiones de abajo, para que se puedan reproducir. Los comandos que importan para C++:

| Comando | Qué hace |
|---|---|
| `break FILE:LINE`, `break LINE` | punto de ruptura en una línea de código (la siguiente línea con código, si esa no tiene) |
| `break FUNCTION` | punto de ruptura en la primera instrucción de una función, por su nombre en C |
| `tbreak ...`, `unbreak N` | punto de ruptura de un solo uso; quitar el punto de ruptura N |
| `continue`, `run N` | continuar; ejecutar N fotogramas |
| `step`, `next` | hasta la siguiente línea de código, entrando en las llamadas o pasándolas por encima |
| `finish` | ejecutar hasta que vuelva el marco seleccionado |
| `until`, `until LINE` | salir de un bucle; ejecutar hasta una línea |
| `bt`, `up`, `down`, `frame N` | la cadena de llamadas, el marco seleccionado |
| `locals [NAME]` | variables locales y parámetros del marco seleccionado, con tipos y valores |
| `print/F X`, `x/F X [N]` | un valor; N palabras desde X (`/d` decimal, `/x` hexadecimal, `/f` float, `/s` cadena) |
| `list [FILE:LINE\|FUNCTION]` | el código fuente alrededor de la línea actual |
| `watch LOC OP VAL` | detenerse cuando una variable global o una palabra de memoria cumpla una condición |
| `screenshot FILE` | escribir la pantalla en un archivo |

### Una sesión sobre líneas de C++

[`sessions/cxx-break.cmd`](examples/ch17-debugging/sessions/cxx-break.cmd) se detiene dentro de `Rect::area()` en su línea de código fuente, mira la pila y las variables locales, sube al llamador, examina el objeto y ejecuta hasta el retorno. El cartucho se compiló con `-g --compiler=v32cc` como antes:

```sh
$ cat sessions/cxx-break.cmd
# break on a C++ line, look around, climb the stack, run to the return
break shapes.cpp:24
continue
bt
locals
list
up
locals i
frame 0
print/x this
x/d 0x003FFFE9 5
print/x [[this]]
finish
quit
$ v32sim -B $BIOS --fast -q -L src --source bin/shapes.v32 < sessions/cxx-break.cmd
[break] 0x200000EE (shapes.cpp:24 in Rect__area__void)
[breakpoint] triggered on 0x200000EE (shapes.cpp:24 in Rect__area__void)
#0  Rect__area__void (shapes.cpp:24)
#1  total__Shape_ptr_ptr_int (shapes.cpp:36)  [0x2000013B]
#2  main (shapes.cpp:50)  [0x20000191]
#3  ?? [0x20000004]
#4  ?? [0x10000008]
grandTotal = 0    (int, @0x00000001)
Shape_vtable_instance = {Shape__area__void = 0x200000AB <Shape__area__void>}    (struct:Shape_VTable:1{Shape__area__void:ptr@0}, @0x00000002)
Rect_vtable_instance = {Shape__area__void = 0x200000DF <Rect__area__void>}    (struct:Rect_VTable:1{Shape__area__void:ptr@0}, @0x00000003)
Square_vtable_instance = {Shape__area__void = 0x200000DF <Rect__area__void>}    (struct:Square_VTable:1{Shape__area__void:ptr@0}, @0x00000004)
this = 0x003FFFE9    (ptr, BP+2)
result = 12    (int, BP-1)
__v32_ret_tmp0 = 0    (int, BP-2)
     20	    int h;
     21	    Rect(int x, int y, int w, int h) : Shape(x, y), w(w), h(h) {}
     22	    virtual int area() {
     23	        int result = w * h;
=>   24	        return result;
     25	    }
     26	};
     27	
     28	class Square : public Rect {
     29	public:
#1  total__Shape_ptr_ptr_int (shapes.cpp:36)  [0x2000013B]
36	        int a = list[i]->area();
i = 0    (int, BP-2)
#0  Rect__area__void (shapes.cpp:24)
24	        return result;
this(0x003FFFD6)/x: 0x003fffe9
0x003FFFE9/d: 3
0x003FFFEA/d: 10
0x003FFFEB/d: 20
0x003FFFEC/d: 3
0x003FFFED/d: 4
[0x003FFFD6(0x003FFFE9)]/x: 0x00000003
[finish] running until Rect__area__void (shapes.cpp:24) returns
[finish] shapes.cpp:36 in total__Shape_ptr_ptr_int:         int a = list[i]->area();
```

Lo que te dice cada parte:

- El punto de ruptura está en una **línea de C++** y se encuentra por el nombre del archivo, a través de los mapas de depuración; `bt` nombra las funciones por su nombre en C (`Rect__area__void`, `total__Shape_ptr_ptr_int`: clase, método y tipos de los parámetros) y las líneas por tu `.cpp`. Los dos marcos `??` son el código de arranque y la BIOS. La cadena de llamadas `main → total → Rect::area` es la del código fuente, y el marco de la línea 36 es la llamada virtual: `list[i]->area()`.
- `locals` enumera primero las variables de **ámbito de archivo** (`grandTotal` y las tres instancias de vtable, las tablas `<Class>_vtable_instance` generadas, cada una con la dirección de la función que esa clase usa para `area`: `Square` no tiene `area` propio, así que su tabla apunta a `Rect__area__void`) y después las variables del marco con sus nombres de C++: `this`, `result` y la `__v32_ret_tmp0` del transpilador. `up` pasa al llamador y `locals i` lee una de sus variables locales.
- `print this` imprime la **ranura de la variable local** (su dirección en la pila, `0x003FFFD6`) y el puntero que contiene (`0x003fffe9`). Para ver el objeto, examina el valor del puntero como dirección: `x/d 0x003FFFE9 5` muestra cinco palabras, y son exactamente la disposición que predijo el C generado: **`3`** (el puntero a la vtable: la dirección de `Rect_vtable_instance`, `@0x00000003` en el listado de `locals`), luego `x = 10`, `y = 20`, `w = 3`, `h = 4`. `print/x [[this]]` lee a través del puntero en un solo paso y muestra el mismo `0x3`. El puntero a la vtable de la primera palabra es lo primero que hay que comprobar cuando una llamada virtual sale mal.
- `finish` ejecuta hasta el retorno y se detiene en el punto de llamada, de vuelta en la línea 36.

> [!NOTE]
> `print` admite registros, direcciones, etiquetas y variables, no expresiones de C++: `print this->w` es un error de sintaxis, y un miembro de un struct se lee como un desplazamiento en palabras desde el puntero (`print/d [[this]+4]` tampoco se acepta; usa `x` con la dirección del objeto y un recuento). La dirección del objeto es `0x003FFFE9` en esta ejecución y aquí es determinista, porque el programa arranca siempre igual, pero no será la misma en tu programa: imprime primero el puntero.

Un punto de ruptura en una **función** se detiene en su primera instrucción, antes de que exista el marco. Ahí, `locals` y `print this` todavía no encuentran las variables (`unknown symbol 'this'`), y `bt` muestra la línea de la llave de apertura; avanza una vez con `next`, o pon el punto de ruptura en un `FILE:LINE` dentro del cuerpo, como antes. [`sessions/by-function.cmd`](examples/ch17-debugging/sessions/by-function.cmd) se detiene en el nombre en C, avanza por líneas de código, lee una variable local, deja que llegue la segunda llamada (la del `Square`) y pone un **punto de vigilancia** en una variable global:

```sh
$ cat sessions/by-function.cmd
# break on a method by its C name, step by source line, watch a global change
break Rect__area__void
continue
next
next
print/d result
continue
bt
unbreak 0
watch grandTotal != 0
continue
print/d grandTotal
quit
$ v32sim -B $BIOS --fast -q -L src --source bin/shapes.v32 < sessions/by-function.cmd
[breakpoint] triggered on 0x200000DF (shapes.cpp:22 in Rect__area__void)
[next] shapes.cpp:23 in Rect__area__void:         int result = w * h;
[next] shapes.cpp:24 in Rect__area__void:         return result;
result(0x003FFFD3)/d: 12
[breakpoint] triggered on 0x200000DF (shapes.cpp:22 in Rect__area__void)
#0  Rect__area__void (shapes.cpp:22)
#1  total__Shape_ptr_ptr_int (shapes.cpp:36)  [0x2000013B]
#2  main (shapes.cpp:50)  [0x20000191]
#3  ?? [0x20000004]
#4  ?? [0x10000008]
Watchpoint set: [grandTotal] != 0x00000000
[wpoint] triggered: [grandTotal] != 0x00000000 (current: 0x00000025 vs 0x00000000)
grandTotal(0x00000001)/d: 37
```

`next` pasó por encima de `int result = w * h;` y `print/d result` mostró 12 (3 * 4). El segundo `continue` se detuvo en la siguiente llamada, la del `Square` (la misma función: `Square` hereda `Rect::area`), y el punto de vigilancia (`unbreak 0` quitó antes el punto de ruptura; si no, el siguiente `continue` se habría vuelto a detener) esperó a que cambiara `grandTotal`, y cambió: `0x25` es 37 = 12 + 25. Los puntos de vigilancia sobre variables globales son la forma más rápida de averiguar *quién* cambió un valor: la parada muestra el código que estaba a punto de ejecutarse, y `bt` dice en qué función.

> [!WARNING]
> Un punto de vigilancia sobre algo que nunca cambia deja que el programa se ejecute para siempre (un cartucho es un bucle infinito). Añade `--max-frames=N` a la línea de comandos, o ejecuta la sesión bajo `timeout`.

### El compilador oficial: líneas de C

Con el compilador oficial (compilando a mano como antes), el mismo programa se puede depurar sobre el **C generado**. [`sessions/stock-break.cmd`](examples/ch17-debugging/sessions/stock-break.cmd):

```sh
$ v32sim -B $BIOS --fast -q -L src --source bin/shapes.v32 < sessions/stock-break.cmd
[breakpoint] triggered on 0x20000113 (shapes.c:96 in Rect__area__void)
#0  Rect__area__void (shapes.c:96)
#1  total__Shape_ptr_ptr_int (shapes.c:120)  [0x2000017A]
#2  main (shapes.c:138)  [0x200001D5]
#3  ?? [0x20000004]
#4  ?? [0x10000008]
[ERROR] no local variable information is loaded (NAME.vbin.vars: v32cc -g or v32lua -g, then v32as -g)
[next] shapes.c:98 in Rect__area__void:     int result = (this->w * this->h);
[next] shapes.c:100 in Rect__area__void:         int __v32_ret_tmp0 = result;
[finish] running until Rect__area__void (shapes.c:100) returns
[finish] shapes.c:120 in total__Shape_ptr_ptr_int:         (sum += a);
```

Las funciones, las trazas de llamadas y el avance paso a paso funcionan; las líneas son las del `obj/shapes.c` generado, y no hay variables locales. La línea 96 es `shapes.cpp:22` en el mapa `.c.debug` de arriba (`obj/shapes.c,96,shapes.cpp,22,Rect__area__void`), y la línea 98 es `shapes.cpp:23`. `list` muestra el C, que es el código que se ejecuta de verdad. Para un error difícil, recompila con v32cc; basta con un comando.

### Adónde va el tiempo

El perfilador de v32sim suma las instrucciones ejecutadas por función, usando las mismas etiquetas de depuración, así que las funciones de C++ aparecen con sus nombres en C. Este es el perfil de la prueba de rendimiento de cadenas y contenedores del [capítulo 16](16-containers-strings-and-generics.es.md#lo-que-cuesta), compilada con `-g --compiler=v32cc`:

```sh
$ v32sim -B $BIOS --fast -q -r -x --max-frames=300 --profile-by=function --profile-top=8 bin/bench.v32 </dev/null
# 1263031 instructions executed; hottest functions:
      280791  22.2%     45 addresses  string__append__char_ptr  (from 0x20000291)
      262500  20.8%     39 addresses  print_at  (from 0x2000006E)
      143728  11.4%     46 addresses  string__append__string_ref  (from 0x200002DD)
      110000   8.7%     10 addresses  draw_region_at  (from 0x20000061)
      101915   8.1%     61 addresses  std__to_string__int  (from 0x20000519)
       93808   7.4%     26 addresses  string__push_back__char  (from 0x20000265)
       77000   6.1%      7 addresses  select_region  (from 0x2000004F)
       46345   3.7%    339 addresses  main  (from 0x200005B4)
```

La mayor parte de la ejecución es el propio código de visualización de la prueba, que construye diez cadenas de etiqueta en cada fotograma: `string__append__*` y `std__to_string__int` se llevan la mitad de las instrucciones, `print_at` otra quinta parte, y el trabajo medido (`main`) el 3,7 %. Para cifras por fotograma (`--frame-stats=FILE` escribe ciclos, % de CPU y píxeles de GPU por fotograma e imprime la media, el p95 y el máximo al terminar la ejecución), consulta los capítulos [9](09-game-loop-and-scenes.es.md#el-presupuesto-de-ciclos) y [18](18-advanced-features.es.md#rendimiento).

## Errores de CPU

Un error de CPU no es una excepción que puedas capturar: la CPU guarda el error en registros y salta al vector de error de la BIOS, que dibuja una pantalla y se detiene. v32sim, ejecutado con `-x`, se detiene en el error y termina con estado 3 en lugar de entrar en la BIOS. La tabla de errores está en la [referencia](../asmref.es.md#códigos-de-error-de-la-cpu); el capítulo 15 de la serie de ensamblador los repasa uno a uno. Los que provoca un programa en C++ son:

| Código | Nombre | Causa típica en C++ |
|---|---|---|
| 0 | InvalidMemoryRead | desreferenciar un puntero nulo (`NULL` es -1 con el compilador oficial) o un puntero liberado o basura; una llamada virtual a través de uno de ellos |
| 1 | InvalidMemoryWrite | una escritura a través de un puntero devuelto por una reserva fallida; escribir en una tabla `const` de la ROM |
| 4 | StackOverflow | recursión sin límite (un push por debajo del fondo de la RAM) |
| 6 | DivisionError | división entera o `%` por cero, división de floats por cero (un error, no infinito) |

[`bugs/nullcall.cpp`](examples/ch17-debugging/bugs/nullcall.cpp) llama a una función virtual a través de un puntero nulo:

```cpp
// nullcall.cpp: una llamada virtual a través de un puntero nulo (capítulo 17)
#include "video.h"
#include "time.h"
class Shape {
public:
    int x;
    virtual int area() { return 0; }
};
void main() {
    Shape *p = 0;
    int a = p->area();                  // lee la vtable a través de un puntero nulo
    while (true) {
        clear_screen(color_black);
        print_at(10, 10, a == 0 ? "zero" : "other");
        end_frame();
    }
}
```

```sh
$ v32sim -B $BIOS --fast -q -r -x --max-frames=300 bin/nullcall.v32 </dev/null; echo "exit status $?"
[v32sim] system error 0 at IP=0x200000D2
exit status 3
```

El error 0 es una lectura de una dirección no válida. En una sesión, v32sim se detiene al principio del manejador de la BIOS con el informe de la CPU en `R0` a `R3` (código de error, dirección siguiente a la instrucción que falló, la palabra de la instrucción, su inmediato), deja que el manejador dibuje y hace una captura de pantalla ([`error-screen.cmd`](examples/ch17-debugging/bugs/error-screen.cmd)):

```sh
$ v32sim -B $BIOS --fast -q bin/nullcall.v32 < error-screen.cmd
R0: 0x00000000
R1: 0x200000D3
R3: 0xFFFFFFFF
[breakpoint] triggered on 0x10000002
[screenshot] wrote obj/error-screen.png
```

![la pantalla de error de la BIOS: INVALID MEMORY READ, puntero de instrucción 0x200000D3, valor inmediato 0xFFFFFFFF](images/ch17-null-read.png)

El **valor inmediato 0xFFFFFFFF** es la dirección que el programa intentó leer: `-1`, el `NULL` del SDK. ¿En qué parte del código fuente? Pon un punto de ruptura en la instrucción que falla (`IP` en la línea `system error`) y pregunta ([`where.cmd`](examples/ch17-debugging/bugs/where.cmd), cartucho compilado con la cadena de depuración oficial):

```sh
$ v32sim -B $BIOS --fast -q -L src --source bin/nullcall.v32 < where.cmd
[breakpoint] triggered on 0x200000D2 (nullcall.c:38 in main)
#0  main (nullcall.c:38)
#1  ?? [0x20000004]
#2  ?? [0x10000008]
```

y `obj/nullcall.c.debug` tiene `obj/nullcall.c,38,nullcall.cpp,11`: `nullcall.cpp:11`, la línea de `p->area()`. Con la cadena de v32cc, la respuesta es directamente la línea del `.cpp`.

> [!IMPORTANT]
> **Que una desreferencia nula provoque un error depende del compilador de C.** El `NULL` del compilador oficial es -1, una dirección que no es memoria, así que la lectura de arriba es un error de CPU. v32cc, usado como lo llama v32c++ (`--target-compat=v32cxx`), hace que `NULL` sea **0**, que es una palabra válida de la RAM: el mismo programa compilado con `--compiler=v32cc` lee palabras de la parte baja de la RAM como si fueran una vtable, salta a lo que encuentre y, en este programa, acaba en un `HLT` en la dirección 0 sin ninguna pantalla de error. (`v32cc --help`: `--target-compat=<v32cxx|stock>`, "NULL == 0" frente a "v32cc's own defaults".) Comprueba tú mismo los nulos donde importe, y no tomes la ausencia de un cuelgue como una prueba.

## Errores habituales

Primero una tabla, y después los detalles. Cada uno tiene un programa en [`bugs/`](examples/ch17-debugging/bugs/) donde se puede ver.

| Síntoma | Causa probable | Cómo encontrarlo |
|---|---|---|
| Pantalla en blanco o negra, sin error | el programa nunca llega a `end_frame()`, o `clear_screen` se ejecuta después del dibujo | `break` en el bucle principal; `run 10` y `screenshot` |
| `system error 0` o `1`, inmediato `0xFFFFFFFF` | un puntero nulo, o una reserva fallida (`new` devuelve -1) | el inmediato de la pantalla de error; `where.cmd` |
| Una escritura no tiene efecto | una referencia o un puntero a un `std::vector` que creció (el búfer se movió) | `dangling.cpp` |
| El texto se corta a los 63 caracteres | `std::string` trunca sin avisar | capítulo [16](16-containers-strings-and-generics.es.md#stdstring) |
| `OUT OF MEMORY` o el programa se detiene antes de tiempo | montón agotado | `oom.cpp`; `--alloc` y `--heap-words`, capítulo [8](08-memory.es.md#asignadores) |
| La tasa de fotogramas baja de 60 | se superan los 250.000 ciclos del fotograma | `--frame-stats`; `--yield-points` ([18](18-advanced-features.es.md#rendimiento)) |
| Comportamiento virtual extraño | la palabra de la vtable es incorrecta (objeto sobrescrito, un puntero convertido a la clase equivocada) | `x` sobre la dirección del objeto: la primera palabra |
| diez avisos, y luego silencio | el límite de argumentos sin usar | `--silence-unused-args` |
| `syntax error ... INT_KW`, `<` | una plantilla o una clase de cabecera que falta | [capítulo 16](16-containers-strings-and-generics.es.md#genéricos-sin-plantillas) |

### Una referencia que murió

`std::vector` crece reservando un búfer nuevo, copiando y liberando el antiguo. [`dangling.cpp`](examples/ch17-debugging/bugs/dangling.cpp) toma una referencia a un elemento del vector, lo hace crecer y luego escribe a través de la referencia:

```cpp
// dangling.cpp: una referencia a un std::vector que luego crece (capítulo 17)
#include "video.h"
#include "time.h"
#include <vector>
#include <string>
struct Enemy { int hp; Enemy(int hp) : hp(hp) {} };
std::vector<Enemy> v;
void main() {
    v.push_back(Enemy(3));
    Enemy &e = v[0];            // una referencia dentro del búfer
    for (int i = 0; i < 4; i++) v.push_back(Enemy(i));   // crece: el búfer se mueve
    e.hp = 99;                  // escribe en el búfer ANTIGUO, ya liberado
    std::string s = "v[0].hp = " + std::to_string(v[0].hp);
    while (true) { clear_screen(color_black); print_at(10, 10, s.c_str()); end_frame(); }
}
```

La pantalla muestra `v[0].hp = 3`: la escritura de 99 fue al búfer antiguo, ya liberado. Nada se cuelga, y eso es lo que lo convierte en un error malo: el valor simplemente es incorrecto. Un punto de vigilancia sobre la dirección del elemento nunca habría saltado. Toma un índice (`v[0]`) cuando vuelvas a necesitar el elemento, o haz `reserve` antes de tomar la referencia.

### Sin memoria

[`oom.cpp`](examples/ch17-debugging/bugs/oom.cpp) reserva objetos de 1000 palabras hasta que se acaba el montón. Con el asignador por defecto, `new` no tiene forma de decir que no: devuelve el valor de fallo del SDK (-1) y el constructor escribe a través de él:

```sh
$ v32sim -B $BIOS --fast -q -r -x --max-frames=500 bin/oom.v32 </dev/null; echo "exit status $?"
[v32sim] system error 1 at IP=0x20001303
exit status 3
```

El error 1 es una *escritura* en memoria no válida, con `0xFFFFFFFF` como dirección en la pantalla de error. Con `--alloc=arena --heap-words=4096`, el entorno de ejecución lo comprueba, imprime `OUT OF MEMORY (arena full)` en la pantalla y se detiene (`--alloc=gc` dice `OUT OF MEMORY (gc heap full)` después de una recolección):

```sh
$ v32sim -B $BIOS --fast -q -r -x --warn-halt --max-frames=500 bin/oom.v32 </dev/null
[HLT] the program executed HLT at 0x20000384 after 251 frames: the emulator stops here
```

Desde el punto de vista del programa, los dos son el mismo error: se quedó sin montón. Busca la reserva que sobra (una fuga en cada fotograma: un `new` sin `delete` en `update()`) con las técnicas del [capítulo 8](08-memory.es.md#new-y-delete), o dale al asignador lo que necesita el diseño.

### Una llamada virtual en un constructor

[`ctor.cpp`](examples/ch17-debugging/bugs/ctor.cpp) es un **no-error**, incluido porque es lo primero de lo que sospecha la gente: un constructor de `Base` llama al `who()` virtual, que `Derived` redefine. Imprime `seen in ctor 1, now 2`, como hace C++: durante el constructor base, el objeto sigue siendo un `Base` (la vtable derivada se guarda después de que se haya ejecutado el constructor base, como muestra el C generado de arriba).

### Fotogramas que tardan demasiado

Un fotograma tiene 250.000 ciclos de CPU. Un bucle que use más hace que el fotograma llegue tarde, y el juego va a media velocidad o peor, sin ningún error. `--frame-stats=FILE` hace que v32sim escriba una fila CSV por fotograma e imprima un resumen al terminar la ejecución: mira `frames at 100%`. El programa de cálculo largo del [capítulo 18](18-advanced-features.es.md#rendimiento) da, para la compilación normal:

```text
[frame-stats] cpu: mean 5.56%  p95 1.03%  max 100.00%  frames at 100%: 20
```

Veinte fotogramas seguidos en el límite: durante un tercio de segundo la pantalla no se actualizó. El arreglo ahí es repartir el trabajo (`--yield-points`), o hacerlo por trozos en cada fotograma con tu propia máquina de estados.

## Una lista de comprobación

Cuando algo va mal, en este orden:

1. **¿Qué herramienta ha hablado?** v32c++ (`file:line:` de tu código fuente), el compilador de C (`obj/x.c:NN`: usa el mapa `.c.debug` o recompila con `--compiler=v32cc --line-markers`), el ensamblador (`asm` en línea), packrom (un recurso).
2. Compila con `-g --compiler=v32cc --assembler=v32as`, **ejecuta hasta el problema** con un punto de ruptura en la función o en la línea, y mira `bt` y `locals`.
3. Para un objeto defectuoso, `x/d ADDRESS N` sobre el puntero: la primera palabra es el puntero a la vtable, luego vienen los campos de la clase base y después los de la derivada.
4. Para un valor que cambia solo, un `watch` sobre la variable global o la dirección.
5. Para un cuelgue, la **pantalla de error**: el código (0 lectura, 1 escritura, 4 pila, 6 división), el puntero de instrucción y el valor inmediato (`0xFFFFFFFF` significa `NULL`).
6. Lee el C generado (`-vv`) para todo lo que se comporte de forma distinta a lo que escribiste: el C es el programa que se ejecuta.
7. Ejecuta `--frame-stats` antes de culpar al lenguaje de que un juego vaya lento.

---

← [16. Contenedores, cadenas y genéricos](16-containers-strings-and-generics.es.md) · [Índice](README.es.md) · [18. Funciones avanzadas](18-advanced-features.es.md) →
