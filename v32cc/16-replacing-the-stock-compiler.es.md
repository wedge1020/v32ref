[English](16-replacing-the-stock-compiler.md) | **Español** | [Français](16-replacing-the-stock-compiler.fr.md)

# 16. Sustituir el compilador estándar

Este capítulo es para quien ya tiene proyectos de Vircon32 compilados con el `compile` estándar, o se encuentra por ahí código y scripts de compilación al estilo estándar, y quiere que v32cc tome el relevo. Muestra cómo hacer que v32cc responda al nombre `compile` para que los scripts de compilación existentes funcionen sin cambios, qué cambia el **modo de sustitución directa** (drop-in), dónde se diferencian el dialecto estándar y C en formas que dan problemas al portar, y cómo migrar un proyecto pequeño paso a paso: primero sin cambios, después en modo C, después con indicaciones del cartucho y scripts generados y, por último, usando lo que C ofrece más allá del dialecto estándar. Necesitas el [capítulo 4](04-the-build-pipeline.es.md) (el proceso de compilación) y, para la parte del lenguaje, el [capítulo 5](05-c-on-vircon32.es.md); las herramientas estándar (`compile`, `assemble`, `packrom`) solo hacen falta si quieres comparar.

## Contenido

- [Por qué sustituir compile](#por-qué-sustituir-compile)
- [El modo de sustitución directa](#el-modo-de-sustitución-directa)
  - [Instalar v32cc como compile](#instalar-v32cc-como-compile)
  - [Qué cambia el modo](#qué-cambia-el-modo)
  - [La prueba: el mismo programa, los mismos fotogramas](#la-prueba-el-mismo-programa-los-mismos-fotogramas)
- [Dónde se diferencian el dialecto estándar y C](#dónde-se-diferencian-el-dialecto-estándar-y-c)
- [Portar un proyecto estándar](#portar-un-proyecto-estándar)
  - [Paso 1: compilarlo sin cambios](#paso-1-compilarlo-sin-cambios)
  - [Paso 2: pasar al modo C](#paso-2-pasar-al-modo-c)
  - [Paso 3: indicaciones y scripts generados](#paso-3-indicaciones-y-scripts-generados)
  - [Paso 4: usar C](#paso-4-usar-c)
- [Una lista de comprobación para portar](#una-lista-de-comprobación-para-portar)
- [Problemas comunes](#problemas-comunes)
- [Resumen](#resumen)

## Por qué sustituir compile

El capítulo 1 comparó los dos compiladores ([Su relación con el compile estándar](01-introduction.es.md#su-relación-con-el-compile-oficial)); la versión corta es lo que importa para portar.

**Lo que conservas.** El lenguaje que lee el compilador estándar (su sintaxis de declarador `int[40] table;`, los archivos `embedded`, los bloques `asm { }`), las cabeceras estándar sin modificar, la convención de llamada y el código de arranque, `NULL` como -1, el `assemble` y el `packrom` estándar, y el formato del cartucho. Un programa estándar significa lo mismo con v32cc.

**Lo que ganas.** C estándar más allá del dialecto estándar (`static`, `unsigned`, `?:`, tablas para `switch`, structs por valor, inicializadores designados, literales compuestos y más: [capítulo 5](05-c-on-vircon32.es.md#qué-acepta-v32cc-más-allá-del-compilador-original)), diagnósticos de verdad con avisos que puedes activar, eliminación de código muerto, indicaciones del cartucho con XML y scripts de compilación generados ([capítulo 4](04-the-build-pipeline.es.md)), compilación separada ([capítulo 14](14-multi-file-projects.es.md)), información de depuración ([capítulo 17](17-debugging.es.md)) y las indicaciones para el optimizador ([capítulo 18](18-advanced-features.es.md)).

**Lo que cuesta.** Nada en el código fuente si usas el modo de sustitución directa, y un puñado de cambios pequeños y mecánicos si pasas al modo C. El resto de este capítulo son esos cambios.

```mermaid
flowchart LR
    A[proyecto estándar<br/>game.c + XML + script] -->|"v32cc llamado compile<br/>(paso 1)"| B[misma compilación, mismo comportamiento del cartucho]
    B -->|"quitar el modo de sustitución<br/>arreglar lo que C rechaza (paso 2)"| C[modo C, XML escrito a mano]
    C -->|"indicaciones + scripts generados<br/>(paso 3)"| D[sin XML, sin scripts]
    D -->|"static, structs, ...<br/>(paso 4)"| E[un proyecto de v32cc]
```

Puedes detenerte en cualquier flecha. Cada paso compila y funciona.

## El modo de sustitución directa

### Instalar v32cc como compile

Las herramientas estándar son tres programas en fila: `compile` (de C a ensamblador), `assemble` (de ensamblador a un `.vbin`) y `packrom` (de XML y recursos a un cartucho `.v32`). La compilación de un proyecto, sea un `.bat`, un `.sh`, un Makefile o un comando de un IDE, los llama por su nombre. Si un programa llamado `compile` que en realidad es v32cc aparece primero en el `PATH`, no hay que cambiar nada más.

v32cc mira el nombre con el que se le ha arrancado. Arrancado como `compile` (`compile.exe` en Windows) activa el **modo estándar**; arrancado como `v32cc`, no. Así que basta con un enlace o una copia:

```sh
$ mkdir -p ~/bin && ln -s "$(command -v v32cc)" ~/bin/compile      # Linux, macOS
$ export PATH="$HOME/bin:$PATH"                                    # por delante del compilador estándar
$ compile --version
v32cc 20270101-release
Vircon32 C compiler
```

En Windows, copia `v32cc.exe` como `compile.exe` (una copia, no un enlace, es la opción segura) en una carpeta que vaya por delante de las herramientas estándar, o en lugar del `compile.exe` estándar. En Linux basta con un enlace porque v32cc encuentra sus cabeceras y bibliotecas a partir de su propia ubicación, no de su nombre.

El mismo modo está disponible con el nombre normal mediante una opción, lo que viene bien para un comando suelto o para una prueba:

```sh
$ v32cc --stock-mode game.c -o game.asm       # lo mismo que: compile game.c -o game.asm
```

> [!NOTE]
> Sin `-o`, tanto el `compile` estándar como v32cc escriben `NAME.asm` junto al archivo fuente. Lo que cambia es el contenido: el modo escribe la sintaxis estándar que lee el `assemble` estándar, mientras que `v32cc` con su propio nombre escribe la sintaxis mejorada para `v32as`.

### Qué cambia el modo

El modo es la línea de comandos, la salida y el dialecto del compilador estándar, **en todos los puntos en que se diferencian de C o de los valores por defecto de v32cc**. Todo lo demás de v32cc sigue disponible en el modo (`static`, `?:`, `-Wall`, structs por valor, `--asm-syntax=enhanced`...), así que un programa estándar puede empezar a crecer sin salir de él.

| Aspecto | En el modo | Con su propio nombre |
|---|---|---|
| Sintaxis del ensamblador | `--standard`: solo lo que acepta el `assemble` estándar | la sintaxis mejorada, que necesita `v32as` |
| `-c`, `-s`, `-S`, `--debugmode`, `-O1`..`-O3`, `-Wall` en una línea de comandos estándar | se ignoran (los scripts estándar los pasan) | `-c` compila a un objeto `.v32o` y no escribe ningún `.asm` |
| Nombre de salida | `NAME.asm` cuando no se da `-o` | explícito |
| Globales | se conservan todas, la RAM empieza en la dirección 0 (`--keep-data`, `--data-base 0`) | las no usadas se eliminan, la RAM empieza en 1 |
| Globales `const` | viven en RAM, inicializadas en tiempo de ejecución | en ROM, expresiones constantes |
| `int* a, b;` | dos punteros | `a` un puntero, `b` un `int` |
| `>>` sobre un `int` | lógico (`-8 >> 1` vale 2147483644) | aritmético (-4) |
| Inicializadores de globales | `int c = f(1);` se ejecuta antes de `main` | un error: no es una constante |
| `a == b` con structs | compara palabra a palabra | un error |
| `010`, `'\0'` | diez, `'0'` (con un aviso) | ocho, 0 |
| `#include "defines.h"` para `Defines.h` | se encuentra, como en Windows | solo se encuentra tal como está escrito |

`NULL` vale -1 en los dos: es el valor estándar y el valor por defecto de v32cc. `v32cc(1)`, sección STOCK COMPATIBILITY, tiene la lista completa. Lo que muestra la tabla es que el modo no *se aproxima* al compilador estándar: elige el comportamiento estándar en cada punto en que los dos se diferencian, y eso es lo que hace que el mismo programa se comporte igual.

> [!IMPORTANT]
> El modo solo cambia el compilador. El `assemble` estándar sigue leyendo solo la sintaxis estándar, y por eso el modo implica `--standard`. Si compilas con v32cc con su propio nombre y aun así quieres el `assemble` estándar, pasa tú mismo `--standard` ([capítulo 4](04-the-build-pipeline.es.md#v32as-o-el-assemble-oficial)).

### La prueba: el mismo programa, los mismos fotogramas

[`examples/ch16-stock/`](examples/ch16-stock/) contiene un pequeño programa escrito para el compilador estándar, con su XML y su script de compilación, ninguno de los cuales menciona v32cc:

```c
#include "video.h"
#include "input.h"
#include "time.h"
#include "string.h"

const int SPEED = 3;            // un objeto const: el compilador estándar lo guarda en RAM
int x = SPEED * 100;            // inicializador en tiempo de ejecución en el ámbito del archivo
int *pa, pb;                    // estándar: LOS DOS son punteros
int half;
int[12] text;

int step( int v )
{
    return v >> 1;              // estándar: desplazamiento lógico
}
```

y `build.sh`, el del propio proyecto:

```sh
#!/bin/sh
set -e
mkdir -p obj bin
compile game.c -o obj/game.asm
assemble obj/game.asm -o obj/game.vbin
packrom game.xml -o bin/game.v32
```

Compilado una vez con el compilador estándar (`stock-compile` enlazado como `compile` por delante de todo) y otra con v32cc enlazado como `compile`, el script no cambia. Los dos cartuchos tienen tamaños distintos, porque v32cc solo enlaza lo que usa el programa, pero se comportan igual: ejecutar los dos durante 400 fotogramas en el ejecutor sin interfaz con la misma entrada de mando programada produce el mismo flujo de comandos de la GPU.

```sh
$ PATH=/tmp/stockbin:$PATH ./build.sh && cp bin/game.v32 stock.v32       # compile = estándar
$ PATH=/tmp/v32bin:$PATH   ./build.sh && cp bin/game.v32 v32cc.v32       # compile = v32cc
$ ls -l *.v32
-rw-r--r-- 1 user user 3408 Nov 29 17:19 stock.v32
-rw-r--r-- 1 user user 2896 Nov 29 17:19 v32cc.v32
$ for m in stock v32cc; do v32orun --bios $V32_BIOS --cart $m.v32 -f 400 -g \
>     -p "300:Right=1;340:Right=-1" | grep GPU | md5sum; done
8df227a73ac89d1551bffa194d3dedb9  -
8df227a73ac89d1551bffa194d3dedb9  -
```

El ensamblador no es idéntico (10916 bytes del compilador estándar, 8184 de v32cc en este caso), porque el compilador estándar conserva todas las globales y todas las funciones de las cabeceras aunque nadie las llame. El comportamiento es lo que promete el modo, y lo que `make realcheck` verifica en el árbol de código de v32cc frente a los propios programas de prueba del compilador estándar ([USAGE](https://github.com/wedge1020/v32cc/blob/main/docs/USAGE.md), sección 7).

## Dónde se diferencian el dialecto estándar y C

El [capítulo 5](05-c-on-vircon32.es.md#en-qué-se-diferencian-los-dos) enumera todas las diferencias con sus razones. Esta es la lista corta de las que **dan problemas al salir del modo**, en el orden en que suele encontrárselas un port. Las dos primeras hacen que el compilador se detenga; las demás compilan y después cambian lo que hace el programa, y por eso merecen la atención.

| Código estándar | En modo C | Qué hacer | Señal |
|---|---|---|---|
| `const int N = 3; int x = N * 2;` | `N` no es una expresión constante | `#define N 3`, o `enum { N = 3 };` | error |
| `int *a, b;` con el sentido de dos punteros | `b` es un `int` | escribe `int *a, *b;` | error en el primer uso de `b` como puntero |
| `int c = f(1);` en el ámbito del archivo | no es constante | inicializa en `main` | error |
| `a == b` con dos structs | no está permitido | compara los campos, o código al estilo de `memcmp` | error |
| `-8 >> 1` sobre un `int` | aritmético: -4, no 2147483644 | `(int)((unsigned)v >> 1)` para el desplazamiento lógico | **silencioso** |
| `010`, `'\0'` | ocho en octal, el valor 0 | escribe el decimal que querías | **silencioso** (el compilador estándar avisaba) |
| una global `const` que parcheas desde asm o lees como RAM | en ROM, de solo lectura | quita el `const` a los datos que modificas | cuelgue o escritura ignorada |
| un puntero a la primera global en la dirección 0 | la RAM empieza en 1; la dirección 0 queda como puntero nulo | nada, o `--data-base 0` | silencioso |
| constantes float redondeadas a seis decimales | exactas | nada, salvo que dependieras del redondeo | silencioso |
| `(int*)0` | `NULL` (-1) | escribe `NULL` cuando sea lo que quieres decir | silencioso |

> [!WARNING]
> Las filas silenciosas son la razón para portar por pasos y comparar el comportamiento después de cada uno, como hace el ejemplo. `>>` sobre un valor negativo y un `const` que en realidad era una variable son las dos que cambian programas.

## Portar un proyecto estándar

El ejemplo de [`examples/ch16-stock/`](examples/ch16-stock/) es un programa estándar deliberadamente pequeño que toca la mayoría de las filas de arriba. Su árbol:

```text
ch16-stock/
  game.c        the stock program
  game.xml      the hand-written ROM definition
  build.sh      the project's own build: compile, assemble, packrom
  port/
    game.c      the same program ported to C, with hints
```

### Paso 1: compilarlo sin cambios

Pon `compile` (v32cc) por delante del estándar en el `PATH` y ejecuta el script del propio proyecto, como en la sección anterior. Nada en `game.c`, `game.xml` ni `build.sh` cambia, el cartucho funciona y, a partir de aquí, el proyecto se compila con un compilador al que puedes pedirle avisos:

```sh
$ v32cc --stock-mode -Wall game.c -o obj/game.asm
$
```

No se imprime nada. El inicializador en tiempo de ejecución de la línea 8 (`int x = SPEED * 100;`) hace que v32cc genere una función de arranque propia, `__v32_dyninit`, a la que el enlace llama antes de `main`. Antes de v32cc 20261203-dev, `-Wall` informaba de esa función como `warning: static function '__v32_dyninit' is defined but not used [-Wunused-function]`: inofensivo, y no es un error de tu programa; si lo ves, actualiza el compilador. El paso 2 elimina el inicializador de todos modos. Podrías quedarte indefinidamente en el paso 1: el dialecto estándar está totalmente soportado.

### Paso 2: pasar al modo C

Quita `--stock-mode` (o el nombre `compile`, llamando explícitamente a `v32cc`) y compila el mismo archivo:

```sh
$ v32cc game.c -o obj/game.asm
game.c:8:9: error: 'SPEED' is a const object, not a constant expression in C: use a #define or an enum constant
game.c:31:15: error: invalid dereference of non-pointer (int)
v32cc: error: parser finished with errors
```

Dos errores, cada uno de una fila de la tabla de arriba, y los mensajes dicen qué hacer.

1. Línea 8: `int x = SPEED * 100;` inicializa una global a partir de un objeto `const`. En C eso necesita una constante: convierte `SPEED` en un `#define` (o en un `enum`). De regalo, la constante ya no ocupa una palabra de RAM y el inicializador en tiempo de ejecución desaparece.
2. Línea 31: `*pb`, donde `pb` es un `int`. El compilador estándar leía `int *pa, pb;` como dos punteros; C lo lee como un puntero y un entero. Escribe `int *pa, *pb;`.

La diferencia silenciosa no se diagnostica en absoluto: `step` devuelve `v >> 1`, y para `-8` el compilador estándar da 2147483644 donde C da -4. Si quieres el desplazamiento lógico o el aritmético es una decisión que solo puedes tomar tú; el port conserva el comportamiento del programa diciéndolo explícitamente:

```c
static int step( int v )
{
    return (int)((unsigned)v >> 1);   // antes: v >> 1, un desplazamiento lógico en el dialecto estándar
}
```

Recompila y compara, como en el paso 1: el programa dibuja los mismos fotogramas.

> [!TIP]
> Activa `-Wall` mientras portas. No cambia lo que se acepta, pero informa de lo que simplemente parece sospechoso, como un puntero guardado en un `int` (`-Wint-conversion`; `--warn-error=int-conversion` lo convierte en error). Los [Avisos](05-c-on-vircon32.es.md#advertencias) del capítulo 5 y el capítulo 17 los describen.

### Paso 3: indicaciones y scripts generados

El `game.xml` y el `build.sh` escritos a mano ya pueden irse. En el capítulo 4, las propiedades del cartucho pasan al código fuente como indicaciones y v32cc escribe el XML y los scripts. Nuestro programa no tiene texturas, así que solo hacen falta dos líneas:

```c
#title   "Stock Game"
#version 1.0
```

y la compilación es un solo comando, con los scripts escritos junto a la salida:

```sh
$ cd port
$ v32cc game.c -o obj/game.asm --rom-xml obj/game.xml
$ ./Make.sh
...
BUILD SUCCESSFUL
$ ls bin obj
bin:
game.v32  gameOpt.v32

obj:
game.asm  game.vbin  game.xml  gameOpt.asm  gameOpt.vbin  gameOpt.xml
```

`obj/game.xml` es el archivo que escribíamos a mano, ahora generado:

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Stock Game" version="1.0" />
    <binary path="game.vbin" />
    <textures>
    </textures>
    <sounds>
    </sounds>
</rom-definition>
```

Un proyecto con texturas y sonidos gana más: cada entrada `<texture>` y `<sound>`, con sus regiones, sale de líneas `#texture` y `#sound` ([capítulo 4](04-the-build-pipeline.es.md#las-cuatro-indicaciones-de-cartucho)), y las rutas de los recursos dejan de vivir en dos sitios. La compilación generada además hace algunas cosas que el script escrito a mano no hacía: `Make.sh` construye el gemelo optimizado `gameOpt.v32` cuando `v32opt` está instalado, ensambla con `v32as` y comprueba que cada herramienta existe antes de empezar.

> [!NOTE]
> `#title` y las demás indicaciones son directivas que solo conoce v32cc: el compilador estándar se detiene con `fatal error: unsupported preprocessor directive "title"`. En cuanto añades indicaciones, el código fuente deja de compilar con `compile`. Ese es el verdadero punto de no retorno de un port, y la razón por la que los pasos 1 y 2 van primero.

Dos opciones mantienen intactos los scripts que funcionan, si así lo quieres: `--no-build-scripts` impide que v32cc escriba `Make.sh` y `Make.bat`, y un script escrito a mano puede llamar a `v32cc` para el paso de compilación y a `assemble` o `v32as` para el siguiente. Lo que importa es que el `assemble` estándar necesita `--standard` (ver la nota importante de arriba).

### Paso 4: usar C

El `port/game.c` portado usa tres cosas que no tiene el dialecto estándar, ninguna necesaria y todas del tipo de cambio que hace que un programa sea más fácil de mantener:

```c
#define SPEED 3                 // antes: const int SPEED = 3;

typedef struct { int x, y; } Vec;

static Vec add( Vec a, Vec b )  // structs por valor, y una función privada
{
    return (Vec){ a.x + b.x, a.y + b.y };
}

static Vec pos = { SPEED * 100, 100 };
```

y en el bucle:

```c
if( gamepad_right() > 0 ) pos = add( pos, (Vec){  SPEED, 0 } );
if( gamepad_left() > 0 )  pos = add( pos, (Vec){ -SPEED, 0 } );
```

`static` mantiene los nombres privados del archivo (importan en cuanto el proyecto tiene varios: [capítulo 14](14-multi-file-projects.es.md)), un struct viaja por valor y un literal compuesto construye el argumento donde se usa. El comportamiento del programa no cambia, y así es: el flujo de la GPU del port con la misma entrada programada tiene la misma suma de comprobación que la compilación estándar.

```sh
$ v32orun --bios $V32_BIOS --cart bin/game.v32 -f 400 -g -p "300:Right=1;340:Right=-1" | grep GPU | md5sum
8df227a73ac89d1551bffa194d3dedb9  -
```

A partir de aquí, el proyecto es un proyecto de v32cc normal. El capítulo 5 describe el resto del lenguaje, el capítulo 14 lo divide en archivos y el capítulo 18 lo afina.

## Una lista de comprobación para portar

- [ ] Instala v32cc como `compile` (o añade `--stock-mode`) y compila el proyecto **sin cambios**; conserva el cartucho estándar para comparar.
- [ ] Compara el comportamiento, no los bytes: ejecuta los dos durante unos cientos de fotogramas con entrada programada y compara el flujo de la GPU, o juega a los dos.
- [ ] Añade `-Wall` y lee cada aviso una vez.
- [ ] Quita el modo. Arregla lo que C rechaza: `const` usado como constante (usa `#define` o `enum`), declaraciones `int *a, b;`, inicializadores en el ámbito del archivo que llaman a funciones (muévelos a `main`), `==` entre structs.
- [ ] Revisa cada `>>` sobre un valor con signo y cada constante que parezca octal o `'\0'` sobre los que avisaba el compilador estándar.
- [ ] Revisa los datos que se han movido: una tabla `const` ahora está en ROM (una ventaja), pero todo aquello en lo que escribas debe perder su `const`.
- [ ] Busca código que supusiera que la dirección 0 de la RAM contiene la primera global, o que existen todas las globales (`--data-base 0`, `--keep-data`).
- [ ] Si alguien más compila también el programa con el compilador estándar, mantén `void main` y no uses indicaciones (no compilan con `compile`).
- [ ] Sustituye el XML y los scripts escritos a mano por indicaciones y `Make.sh` ([capítulo 4](04-the-build-pipeline.es.md)).
- [ ] Empieza a usar `static`, structs por valor y lo demás, un cambio cada vez.

## Problemas comunes

| Síntoma | Causa | Solución |
|---|---|---|
| El script antiguo sigue ejecutando el compilador estándar | `compile` no es el primero en el `PATH`, o el script usa una ruta completa | `command -v compile` y `compile --version` (dice `v32cc`); pon el enlace por delante, o edita la ruta en el script |
| `assemble` falla con la salida | v32cc se ejecutó con su propio nombre y escribió la sintaxis mejorada | usa el nombre `compile` o `--stock-mode`, o pasa `--standard` |
| `-c` no produjo ningún `.asm` | con su propio nombre, `-c` significa «solo compilar, escribir un `.v32o`» | como `compile`, o con `--stock-mode`, `-c` se ignora; o quita `-c` |
| `error: ... is a const object, not a constant expression in C` | modo C, un `const` estándar usado como constante | `#define` o `enum`; o vuelve al modo |
| `invalid dereference of non-pointer (int)` después de portar | `int *a, b;` leído al estilo estándar frente a C | `int *a, *b;` |
| Un desplazamiento de un valor negativo cambió de resultado | `>>` lógico (estándar) frente a aritmético (C) | convierte a `unsigned` donde el desplazamiento lógico sea lo que quieres |
| `unknown directive #title` del compilador estándar | indicaciones en el código fuente | las indicaciones son solo de v32cc: compila con v32cc, o quítalas |
| `main` con `int` falla en el compilador estándar | el compilador estándar prohíbe devolver un valor | mantén `void main` mientras existan las dos compilaciones |
| Una dirección calculada como 0 ahora es `NULL`, o al revés | `--data-base`, `--null` | mantén los valores por defecto, o pasa `--data-base 0` |
| Los tamaños del programa difieren de la compilación estándar | v32cc elimina funciones muertas y globales no usadas | es lo esperado; `--keep-data` conserva las globales |

## Resumen

- Llama `compile` a v32cc (o añade `--stock-mode`) y la propia compilación de un proyecto estándar funciona sin cambios; el modo elige el comportamiento estándar en todos los puntos en que se diferencia de C, e implica `--standard` para que el `assemble` estándar pueda leer la salida.
- Porta por pasos y compara el comportamiento después de cada uno. Las diferencias ruidosas (constantes `const`, `int *a, b;`) son errores de compilación; las silenciosas (`>>`, octal, `const` en ROM) necesitan una revisión.
- Las indicaciones y los scripts generados sustituyen al XML y a la compilación escritos a mano; son el punto a partir del cual el código fuente ya no compila con el `compile` estándar.
- Pasado ese punto, es un proyecto de v32cc: `static`, structs por valor y el resto del [capítulo 5](05-c-on-vircon32.es.md).

← [15. La biblioteca de C](15-the-c-library.es.md) · [Índice](README.es.md) · [17. Depuración](17-debugging.es.md) →
