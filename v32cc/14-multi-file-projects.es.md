[English](14-multi-file-projects.md) | **Español** | [Français](14-multi-file-projects.fr.md)

# 14. Proyectos de varios archivos y bibliotecas

Un juego que cabe en un archivo deja de caber antes de lo que esperas: el código del mando, el del texto y el de los sprites de los capítulos [7](07-graphics.es.md) y [8](08-input.es.md) se copiaron de programa en programa, y el [capítulo 10](10-tutorial-pong.es.md) lo reconoció con franqueza («una copia es, de momento, el estado honesto de las cosas»). Este capítulo es el final de ese «de momento». Muestra cómo construye v32cc un programa a partir de **varios archivos fuente**: compilando cada uno a un **objeto** (`.v32o`), empaquetando objetos en un **archivo de biblioteca** (`.v32a`), **enlazándolos** en un único archivo de ensamblador mientras **elimina todo lo que el programa no usa**, y dejando que `make` recompile exactamente lo que cambió con ayuda de los **archivos de dependencias**. Explica qué es cada una de estas cosas en esta máquina (que no tiene bytes, ni script de enlazador, ni sistema operativo), qué dicen el compilador y el enlazador cuando te equivocas (todos los mensajes de abajo son reales), dónde deben estar las indicaciones del cartucho y qué cuesta la compilación separada. Termina convirtiendo las cabeceras compartidas de los capítulos anteriores en una biblioteca de verdad, **libgame**, y construyendo con ella un pequeño juego, **Catch**.

Necesitas el [capítulo 4](04-the-build-pipeline.es.md) (las indicaciones, el XML y los scripts generados, la estructura `src/` + `obj/` y el primer Makefile, sobre los que se construye este capítulo sin repetirlos) y las funciones auxiliares de los capítulos [7](07-graphics.es.md), [8](08-input.es.md) y [10](10-tutorial-pong.es.md) en la forma en que las hayas visto. El proyecto está en [`examples/ch14-multifile/`](examples/ch14-multifile/README.es.md), y los archivos pequeños que se usan para examinar objetos y errores están en su carpeta `demos/`. Todos los comandos se ejecutaron con v32cc `20270101-release`. Aquí no se ensambló ni se empaquetó nada: el capítulo se detiene en el `.asm` enlazado, el texto del `Make.sh` generado y el XML, que es donde termina el trabajo de v32cc.

## Contenido

- [Las piezas](#las-piezas)
- [Qué es una unidad de traducción en esta máquina](#qué-es-una-unidad-de-traducción-en-esta-máquina)
- [Cabeceras y guardas de inclusión](#cabeceras-y-guardas-de-inclusión)
- [static, extern y lo que ve el enlazador](#static-extern-y-lo-que-ve-el-enlazador)
- [Qué escribe -c: el objeto](#qué-escribe--c-el-objeto)
- [Archivos de biblioteca](#archivos-de-biblioteca)
- [El enlace y la eliminación de código muerto](#el-enlace-y-la-eliminación-de-código-muerto)
  - [Ver qué sobrevive](#ver-qué-sobrevive)
  - [Antes y después, con números reales](#antes-y-después-con-números-reales)
  - [Sustituir una función de biblioteca](#sustituir-una-función-de-biblioteca)
- [Errores de enlace, reproducidos](#errores-de-enlace-reproducidos)
- [El orden de objetos y archivos de biblioteca](#el-orden-de-objetos-y-archivos-de-biblioteca)
- [Archivos de dependencias](#archivos-de-dependencias)
- [Dónde deben estar las indicaciones](#dónde-deben-estar-las-indicaciones)
- [Opciones por archivo](#opciones-por-archivo)
- [Las cabeceras estándar y la compilación separada](#las-cabeceras-estándar-y-la-compilación-separada)
- [El coste de la compilación separada](#el-coste-de-la-compilación-separada)
- [Una pequeña biblioteca de juego: libgame](#una-pequeña-biblioteca-de-juego-libgame)
  - [El diseño](#el-diseño)
  - [La biblioteca](#la-biblioteca)
  - [El juego](#el-juego)
  - [Compilarlo](#compilarlo)
  - [Qué conservó el enlace](#qué-conservó-el-enlace)
- [Un Makefile de proyecto, y el generado](#un-makefile-de-proyecto-y-el-generado)
- [Errores comunes](#errores-comunes)
- [Ideas para ampliarlo](#ideas-para-ampliarlo)

## Las piezas

El capítulo 4 dibujó el proceso de compilación desde un archivo fuente hasta un cartucho. Con varios archivos fuente crece la parte delantera: cada archivo fuente se convierte en un objeto, los objetos de una biblioteca se empaquetan en un archivo de biblioteca, y el **enlace** es un paso del propio `v32cc` (no hay un programa enlazador aparte). Su resultado es un único archivo de ensamblador normal, que el ensamblador (`v32as`) y `packrom` recogen a partir de ahí exactamente igual que antes:

```mermaid
flowchart LR
    subgraph lib ["lib/ (la biblioteca)"]
        l1["pad.c"] -->|"v32cc -c"| o1["pad.v32o"]
        l2["text.c"] -->|"v32cc -c"| o2["text.v32o"]
        l3["sprite.c"] -->|"v32cc -c"| o3["sprite.v32o"]
        l4["rng.c"] -->|"v32cc -c"| o4["rng.v32o"]
        o1 & o2 & o3 & o4 -->|"v32cc --archive"| a["libgame.v32a"]
    end
    subgraph game ["src/ (el juego)"]
        s1["main.c"] -->|"v32cc -c"| p1["main.v32o"]
        s2["rules.c"] -->|"v32cc -c"| p2["rules.v32o"]
    end
    p1 & p2 & a --> link(["v32cc: el enlace"])
    link --> asm["catch.asm"]
    link --> xml["catch.xml"]
    asm -->|"v32as"| vbin["catch.vbin"]
    vbin & xml --> pack(["packrom"])
    pack --> rom["catch.v32"]
```

El enlace escribe el ensamblador **y** la definición de la ROM, porque las indicaciones que necesita están guardadas en los objetos ([más abajo](#dónde-deben-estar-las-indicaciones)). Qué lee y qué escribe cada paso:

| Paso | Comando | Lee | Escribe |
|---|---|---|---|
| compilar | `v32cc -c a.c -o obj/a.v32o` | un archivo fuente y sus cabeceras | un objeto: el código de cada función, todavía sin colocar |
| archivar | `v32cc --archive -o libx.v32a a.v32o b.v32o` | objetos | un archivo de biblioteca: los objetos cortados en piezas, con un índice |
| enlazar | `v32cc main.v32o libx.v32a -o prog.asm` | objetos, archivos de biblioteca y archivos fuente, en cualquier combinación | el ensamblador de todo el programa (y el XML con `--rom-xml`) |
| ensamblar | `v32as prog.asm` | el ensamblador | `prog.vbin` |

Los archivos `.v32o` y `.v32a` solo existen en tu ordenador, durante la compilación. Ninguno llega al cartucho: en el `.asm` solo está lo que conserva el enlace.

## Qué es una unidad de traducción en esta máquina

Una **unidad de traducción** es un archivo fuente después de que el preprocesador haya pegado todas las cabeceras que incluye: lo que el compilador ve como una pieza. Compilar una unidad significa convertir sus funciones en ensamblador *sin conocer el resto del programa*. En la mayoría de sistemas eso se hace dejando huecos que un enlazador rellena con direcciones.

En Vircon32 hay menos que rellenar de lo que podrías pensar. Toda dirección es una dirección de palabra, las llamadas son `call LABEL` y el ensamblador resuelve las etiquetas. Lo que una unidad no puede saber es *qué* etiquetas existen, *dónde quedarán las variables globales en la RAM* y *qué funciones estarán siquiera en el programa*. Así que el generador de código de v32cc nunca escribe en un objeto una etiqueta o una dirección de RAM definitiva: escribe una **marca** (el byte 1, una letra y un nombre, el byte 2) donde va la etiqueta de una función o la dirección de una variable, y el enlace sustituye cada marca por el texto real. Ese es todo el truco, y es la razón por la que el enlace es barato y puede hacerlo el compilador: [el objeto, más abajo](#qué-escribe--c-el-objeto), las muestra.

Dos consecuencias importan a quien programa un juego. Primero, **una función es un registro** en el objeto, con una lista de las demás funciones y variables a las que hace referencia; el enlace recorre esas listas desde `main`, y así es como desaparece el código muerto. Segundo, todo lo que decide el *código* (`-D`, `-I`, el dialecto) queda fijado al compilar la unidad, y todo lo que decide la *distribución* del programa (adónde van los datos, qué función es la de entrada) se decide al enlazar. [Opciones por archivo](#opciones-por-archivo) vuelve sobre esto.

## Cabeceras y guardas de inclusión

Una unidad solo ve las funciones de otros archivos a través de **declaraciones**. Una cabecera es donde viven las declaraciones, para que todas las unidades que usan `pad_read` vean la misma:

```c
// pad.h
void pad_read( Pad* pad, int port );     // una declaración: «existe una función así en algún sitio»
```

```c
// pad.c
void pad_read( Pad* pad, int port )      // la definición: la función en sí, en un solo archivo
{
    ...
}
```

Dos reglas hacen que esto funcione.

**Declaraciones en la cabecera, definiciones en un solo `.c`.** Las cabeceras compartidas de los capítulos 8 a 11 (`pad.h`, `art.h`, `sfx.h`) ponen *definiciones* en la cabecera, lo que está bien para un único archivo fuente: nada más las incluye. Además funciona con varios, como explica la sección siguiente, porque las cabeceras estándar están escritas de la misma forma. Para una biblioteca quieres el otro estilo: la cabecera dice lo que ofrece el módulo y el archivo `.c` contiene el código, para que puedas cambiar el cuerpo de una función, recompilar un archivo y volver a enlazar, en lugar de recompilar todo lo que incluye la cabecera.

**Toda cabecera tiene una guarda de inclusión.** Una cabecera que se incluye dos veces en una unidad (porque otras dos cabeceras la incluyen) no debe declarar sus structs dos veces. [`demos/noguard.h`](examples/ch14-multifile/demos/noguard.h) declara un struct sin guarda, y [`demos/twice.c`](examples/ch14-multifile/demos/twice.c) la incluye dos veces:

```text
$ v32cc demos/twice.c -o obj/x.asm
demos/noguard.h:4:8: error: redefinition of 'Point'
v32cc: error: parser finished with errors
```

La solución son las tres líneas que has visto en todas las cabeceras de esta serie ([`demos/guard.h`](examples/ch14-multifile/demos/guard.h)):

```c
#ifndef GUARD_H
#define GUARD_H
...
#endif
```

El nombre de la guarda debe ser único para el archivo: `LIBGAME_PAD_H`, no `PAD_H`, en una biblioteca, para que no choque con un `PAD_H` del propio juego.

> [!NOTE]
> Las cabeceras estándar (`video.h`, `input.h`, ...) también tienen guarda, y **no se incluyen entre sí** ([capítulo 5](05-c-on-vircon32.es.md#las-cabeceras-originales-como-api-de-la-consola)): una cabecera tuya que use `select_texture` debe incluir ella misma `video.h`, o incluirse después de ella. El `text.c` de la biblioteca hace `#include "video.h"` por esa razón, en el archivo `.c`, y deja las cabeceras estándar fuera de `text.h`, que solo necesita `const char*`.

## static, extern y lo que ve el enlazador

Todo nombre en el ámbito del archivo es, para el enlazador, una de estas tres cosas:

| En el código fuente | Visible para otras unidades | Se descarta si nada lo usa |
|---|---|---|
| `int f( void ) { ... }`, `int counter = 5;` | sí: es una *definición*; otras unidades lo declaran | sí |
| `extern int counter;`, `int f( void );` | es un *uso*: el enlace busca la definición en otro sitio | |
| `static int f( void ) { ... }`, `static int hidden = 7;` | no: privado de esta unidad; otra unidad puede tener el suyo con el mismo nombre | sí |

`extern` (y una declaración de función sin cuerpo) dice «esto existe, en otro sitio». `static` dice «esto es mío»: el objeto lo registra con un `~` delante del nombre (`~hidden`), y el enlace mantiene separados los locales de cada archivo. [`demos/priv_a.c`](examples/ch14-multifile/demos/priv_a.c) y [`demos/priv_b.c`](examples/ch14-multifile/demos/priv_b.c) tienen cada uno un `static int step( void )`, con cuerpos distintos:

```sh
$ v32cc -c demos/priv_a.c -o obj/priv_a.v32o
$ v32cc -c demos/priv_b.c -o obj/priv_b.v32o
$ v32cc obj/priv_a.v32o obj/priv_b.v32o -o obj/priv.asm --print-kept
# v32cc symbols v1: kind,name,address,words,cfile,cline
F,step,@__function_step_s0,0,demos/priv_a.c,2
F,a_value,@__function_a_value,0,demos/priv_a.c,7
F,step,@__function_step_s1,0,demos/priv_b.c,4
F,main,@__function_main,0,demos/priv_b.c,9
# rodata-words 0
```

No hay choque: los dos `step` se convirtieron en `__function_step_s0` y `__function_step_s1` en el ensamblador. Y un `static` queda fuera del alcance de los demás archivos, aunque lo declaren:

```text
$ v32cc demos/hidden.c demos/util.c -o obj/x.asm
demos/hidden.c:2:12: error: undefined reference to 'hidden'
v32cc: error: linker finished with errors
```

(`demos/util.c` tiene `static int hidden`; `demos/hidden.c` dice `extern int hidden;`.) La regla práctica para una biblioteca, que sigue [libgame](#el-diseño): **todo lo que no forma parte de la interfaz del módulo es `static`**: las funciones auxiliares y, sobre todo, el estado propio del módulo (`rng_state` en `rng.c`). El juego no puede llegar a él por accidente, dos módulos pueden usar el mismo nombre de función auxiliar, y `-Wall` te avisa de una función static a la que nada llama (`warning: static function 'helper' is defined but not used [-Wunused-function]`).

> [!NOTE]
> Una cabecera también puede definir funciones y variables, como hacen las cabeceras estándar. El objeto marca una definición así con el flag `h`, y el enlace conserva **una sola** copia, la contengan cuantas unidades la contengan. Por eso el `pad.h` del capítulo 8 puede incluirse en dos archivos `.c` sin un error de definición duplicada, y por eso el `video.h` estándar puede incluirse en todas partes. Es una comodidad de v32cc, no C estándar (donde sería un duplicado): una definición `static` en una cabecera da a cada unidad su propia copia, y una normal da al programa una única copia compartida, lo que para una *variable* rara vez es lo que querías. Mantén tus propios datos en un solo archivo `.c`.

## Qué escribe -c: el objeto

`-c` compila cada archivo fuente a un objeto y se detiene. Mira uno de verdad: [`demos/util.c`](examples/ch14-multifile/demos/util.c) son tres funciones pequeñas y algunos datos (`counter`, una variable `static` `hidden`, una tabla `const`), y [`demos/use.c`](examples/ch14-multifile/demos/use.c) llama a dos de las tres:

```sh
$ v32cc -c demos/util.c -o obj/util.v32o
$ v32cc -c demos/use.c  -o obj/use.v32o
$ cat -v obj/util.v32o | sed -n 1,30p
V32O 1
var counter - 1 2 0 1 1 demos/util.c
size 1
i 0 5
var ~hidden s 1 3 0 1 1 demos/util.c
size 1
i 0 7
var table c 3 4 0 1 3 demos/util.c
size 3
i 0 10
i 1 20
i 2 30
func util_add e 6 1 159 demos/util.c
ref ~hidden
^AFutil_add^B:
  push BP
  mov BP, SP
  mov R0, [BP+2]
  mov R1, [BP+3]
  iadd R0, R1
  mov R1, [^AM~hidden^B]
  iadd R0, R1
.return:
  mov SP, BP
  pop BP
  ret


func util_next e 11 1 147 demos/util.c
ref counter
```

(`cat -v` hace visibles los dos bytes de marca como `^A` y `^B`; el archivo es texto, ASCII con esos dos bytes.) El formato está en el [OBJECT-FORMAT.md](https://github.com/wedge1020/v32cc/blob/main/docs/OBJECT-FORMAT.md) del proyecto; las partes que importan:

- **Un registro por definición**: `var` para una global, `func` para una función (y también `str` para los literales de cadena). Una línea `func` dice el nombre, sus **flags**, la línea del código fuente, a cuántas cosas hace referencia y cuántos bytes de código siguen.
- **Los flags** son letras: `s` static (y el nombre empieza por `~`), `c` datos constantes (vivirán en ROM), `h` definido en una cabecera, `e` escrito en la sintaxis mejorada (necesita `v32as`; un objeto sin él se enlaza en cualquiera de los dos dialectos). `-` es ninguno.
- **Las líneas `ref`** son las dependencias de la función: `util_add` hace referencia a `~hidden`, y `util_next` a `counter`. Es lo que sigue el enlace desde `main`.
- **Marcas**: `^AFutil_add^B:` es «la etiqueta de la función `util_add`, se llame como decida el enlace» (la `F`), y `^AM~hidden^B` es «la dirección en RAM de `hidden`» (la `M`). Por lo demás, el código es definitivo.
- Las etiquetas locales (`.return:`) son etiquetas locales de v32as y no necesitan marca.
- Los **valores iniciales** de las globales quedan registrados (`i 0 5`: la palabra 0 vale 5), y el enlace los convierte en el código de arranque.

El punto de llamada en `use.o` muestra la misma idea desde el lado de quien llama:

```sh
$ cat -v obj/use.v32o | sed -n 1,12p
V32O 1
func main e 5 2 239 demos/use.c
ref util_add
ref util_next
^AFmain^B:
  push BP
  mov BP, SP
  isub SP, 3
  mov R0, 1
  mov [SP], R0
  mov R0, 2
```

`main` hace referencia a `util_add` y a `util_next`, que `use.c` solo *declaró*. El objeto no contiene código para ellas ni tiene idea de dónde están, y la compilación no necesitó ninguna de las dos cosas.

> [!IMPORTANT]
> Los objetos van ligados al compilador que los escribió (`V32O 1`, sin promesa de compatibilidad): recompila todos los objetos después de actualizar v32cc. Un objeto **mejorado** no se puede enlazar en un programa `--standard`, con una línea de error por cada función, la primera de las cuales es `demos/use.c:5: error: 'main' was compiled with the enhanced assembler syntax; recompile it with --standard`: compila con el mismo `--standard` en los dos pasos.

## Archivos de biblioteca

Un archivo de biblioteca es una biblioteca en un solo archivo: `--archive` empaqueta los objetos que nombres en un `.v32a`, con un **índice** de los nombres que define, para que el enlace pueda coger solo la parte que necesita:

```sh
$ v32cc --archive -o obj/libutil.v32a obj/util.v32o
$ sed -n 1,14p obj/libutil.v32a
V32A 2
members 5
m 0000000318 0000000061 obj/util.v32o:0
m 0000000407 0000000270 obj/util.v32o:1
m 0000000704 0000000074 obj/util.v32o:2
m 0000000806 0000000210 obj/util.v32o:3
m 0000001044 0000000218 obj/util.v32o:4
symbols 5
s 0 counter
s 1 util_add
s 2 table
s 3 util_next
s 4 util_unused
member 61 obj/util.v32o:0
```

`util.v32o` era **un** objeto, y el archivo de biblioteca lo contiene como **cinco miembros**. `--archive` primero corta cada objeto en **las piezas que se pueden enlazar por separado**: aquí una pieza por función y por global, y el `static hidden` se queda junto a `util_add`, porque esa función hace referencia a él por su nombre local al archivo y no se pueden separar. Después el índice dice qué pieza define qué símbolo. La consecuencia es la razón para usar archivos de biblioteca: un programa que llama a una función de una biblioteca recibe **esa función y lo que necesita**, no el objeto entero.

Al enlazar, un miembro solo se usa si **define algo que hace falta** y que todavía no define nadie; usarlo puede hacer necesarios más miembros. `-v` nombra cada miembro que cogió el enlace:

```sh
$ v32cc -v obj/use.v32o obj/libutil.v32a -o obj/use.asm
member obj/libutil.v32a(obj/util.v32o:1): 270
member obj/libutil.v32a(obj/util.v32o:3): 210
member obj/libutil.v32a(obj/util.v32o:0): 61
```

Los tres miembros que se cogieron son `util_add` (con `hidden`), `util_next` y `counter`; `util_unused` y la tabla no se cogieron. Los miembros que no hacen falta no cuestan nada, y un miembro que no hace falta puede incluso definir un nombre que el propio programa define: para ese nombre no se consulta el archivo de biblioteca.

Un archivo de biblioteca con toda la biblioteca del juego es igual de sencillo, y es lo que hace el [Makefile](#un-makefile-de-proyecto-y-el-generado): `v32cc --archive -o obj/libgame.v32a obj/lib/pad.v32o obj/lib/rng.v32o obj/lib/sprite.v32o obj/lib/text.v32o`.

> [!WARNING]
> Hasta `20261129-dev`, `--archive` se detenía ante un objeto que llevaba una indicación `#texture` o `#sound` (`v32cc: error: obj/libhint.v32o: unknown record in object`); desde `20261203-dev` lo archiva, y al enlazar el archivo de biblioteca la textura o el sonido aparecen en la definición de la ROM. Que funcione no lo convierte en una buena idea: **los archivos fuente de una biblioteca no llevan indicaciones del cartucho** ([más abajo](#dónde-deben-estar-las-indicaciones)). Un archivo de biblioteca no transmite `#title` ni `#version` (solo lo hace un objeto que se pasa al enlace).

## El enlace y la eliminación de código muerto

El enlace es `v32cc` ejecutado sobre objetos, archivos de biblioteca y archivos fuente en cualquier combinación (compila un `.c` que se le pase, toma un `.v32o` tal cual y reconoce un archivo de biblioteca por su contenido). Hace cuatro cosas:

1. **Empieza en `main`** (o en la función que indique `-e`) y sigue las líneas `ref`: toda función y variable a la que llega se *conserva*.
2. **Saca miembros de los archivos de biblioteca** cuando algo conservado hace referencia a un nombre que todavía no está definido.
3. **Coloca** lo que conservó: las funciones en el orden de las entradas, las globales en RAM desde la dirección 1 (la dirección 0 queda como puntero nulo), los datos constantes en ROM, y escribe el código de arranque que da a las globales sus valores iniciales.
4. **Escribe un único archivo de ensamblador** y, con `--rom-xml`, la definición.

Lo que no se alcanza simplemente no se escribe. Compara de qué está hecho el programa de `demos/use.c` con y sin esa regla. `-k '*'` conserva todas las definiciones, que es lo que hace un compilador que no elimina código muerto (el `compile` estándar, [capítulo 16](16-replacing-the-stock-compiler.es.md)):

```sh
$ v32cc obj/use.v32o obj/libutil.v32a -o obj/use.asm --print-kept
# v32cc symbols v1: kind,name,address,words,cfile,cline
F,main,@__function_main,0,demos/use.c,5
F,util_add,@__function_util_add,0,demos/util.c,6
F,util_next,@__function_util_next,0,demos/util.c,11
V,hidden,1,1,demos/util.c,3
V,counter,2,1,demos/util.c,2
# rodata-words 0
$ v32cc obj/use.v32o obj/libutil.v32a -k '*' -o obj/use_all.asm --print-kept
...
F,util_unused,@__function_util_unused,0,demos/util.c,16
...
R,table,@rodata+0,3,demos/util.c,4
# rodata-words 3
$ wc -l obj/use.asm obj/use_all.asm
  68 obj/use.asm
  84 obj/use_all.asm
```

16 líneas, una función y una tabla de ROM de tres palabras: eso son `util_unused` y la tabla que lee. El mismo programa compilado **a partir de los archivos fuente** (`v32cc demos/use.c demos/util.c`) elimina el mismo código. La eliminación de código muerto es una propiedad del enlace, no de los archivos de biblioteca; lo que añaden los archivos de biblioteca es que el código sin usar ni siquiera llega a *leerse*.

> [!NOTE]
> Enlazar objetos da el mismo programa que compilar los archivos fuente juntos: para el juego Catch de más abajo, los dos archivos de ensamblador tienen el mismo número de líneas (1534) y solo se diferencian en el orden de las funciones y en los números dentro de las etiquetas locales generadas (`.if_14_end` frente a `.if_5_end`).

### Ver qué sobrevive

| Opción | Efecto |
|---|---|
| `--print-kept` | después de enlazar, lista en la salida estándar las funciones (`F`, con la etiqueta), las variables (`V`, con la dirección en RAM) y los datos de ROM (`R`) que sobrevivieron: de qué está hecho el programa |
| `-k name` | conserva una definición aunque nada llegue a ella (lo mismo que ponerle `__attribute__((used))`) |
| `-k 'PREFIX*'` | conserva todas las definiciones que empiezan por el prefijo; ponlo entre comillas para que la shell no lo expanda. Un prefijo que no coincide con nada es un error: `v32cc: error: cannot keep 'nothing_*': no definition starts with that prefix` |
| `--keep-data` | conserva todas las variables globales, incluso las no referenciadas (las funciones se siguen eliminando) |
| `-e name` | la función de entrada, en lugar de `main` |
| `--allow-undefined` | deja que el enlace termine cuando un nombre no está definido: escribe la etiqueta igualmente y el paso del ensamblador tiene que aportarla (para código que se enlaza con ensamblador escrito a mano) |

Necesitas `-k` cuando se llega a algo de una forma que el enlace no puede ver: una función a la que **solo llama ensamblador en línea**, o una a la que el depurador llamará por su nombre. A una función cuya dirección guardas en una tabla (`int (*handlers[ 2 ])( void ) = { on_hit, on_miss };`) sí se llega: la referencia está en el objeto. A una a la que solo llama un `asm` en línea (`call __function_only_asm`) no: el enlace no lee texto de ensamblador, así que necesita `-k only_asm`.

### Antes y después, con números reales

Una prueba realista de la regla: enlazar la biblioteca del juego, cuyos cuatro módulos tienen 18 funciones, en programas que usan fracciones muy distintas de ella. [`demos/tiny.c`](examples/ch14-multifile/demos/tiny.c) llama a una función (`text_centered`); Catch ([más abajo](#el-juego)) usa la mayor parte. Cada programa se enlaza dos veces, normalmente y con `-k '*'` (sin eliminar nada), y se cuenta el ensamblador generado: las *líneas* con `wc -l`, las *instrucciones* como las líneas que empiezan con dos espacios y un mnemónico (no se cuentan las tres o cuatro líneas de datos `string`), y las funciones que conservó el enlace, separadas según su procedencia (de `--print-kept`):

| Programa | Enlace | Líneas | Instrucciones | funciones de la biblioteca | funciones de las cabeceras estándar |
|---|---|---|---|---|---|
| `tiny.c` | sin eliminar nada (`-k '*'`) | 2450 | 2011 | 18 | 80 |
| `tiny.c` | normal | **203** | **157** | 3 | 6 |
| Catch | sin eliminar nada (`-k '*'`) | 3199 | 2633 | 19 | 105 |
| Catch | normal | **1534** | **1306** | 16 | 29 |

`tiny.c` trae 3 de las 18 funciones de la biblioteca (`text_centered` y las dos a las que llama) y, con ellas, seis funciones de las cabeceras estándar (`select_texture`, `select_region`, `set_drawing_scale`, `draw_region_zoomed_at`, `strlen` y el `end_frame` al que llama el propio programa): **alrededor del 8 por ciento del ensamblador** que tendría sin eliminación. Catch usa 15 de las 18 (no se llama a `pad_repeat`, `pad_released` ni `sprite_draw_tinted`; la decimosexta es el `clamp` de la cabecera) y conserva aproximadamente la mitad. El número que hay que recordar es el primero: **un programa paga por las funciones a las que llama, y por aquello a lo que llaman ellas, y por nada más**. Una biblioteca puede ofrecer treinta funciones sin coste para los juegos que usan tres. (El `compile` estándar lo escribe todo, y por eso su ensamblador es más grande; la cifra en el USAGE del proyecto es de 996 frente a 772 bytes para un programa pequeño.)

La misma eliminación se aplica a los **datos**: `table`, arriba, eran tres palabras de ROM, y la variable `static` no referenciada habría sido RAM; `--keep-data` es para el caso en que quieres las variables de todas formas, para que las encuentre un depurador.

### Sustituir una función de biblioteca

Como un miembro solo se coge cuando un nombre sigue *sin definir*, un programa que define el nombre él mismo nunca trae la versión de la biblioteca: así es como una biblioteca ofrece valores por defecto sustituibles. [`demos/replace.c`](examples/ch14-multifile/demos/replace.c) define su propio `pad_repeat` y se enlaza con el archivo de biblioteca:

```sh
$ v32cc -I lib demos/replace.c obj/libgame.v32a -o obj/replace.asm --print-kept | grep pad_
F,pad_repeat,@__function_pad_repeat,0,demos/replace.c,5
F,pad_read,@__function_pad_read,0,lib/pad.c,5
```

`pad_repeat` es el del programa y `pad_read` el de la biblioteca. Solo funciona con nombres que son **piezas separadas** del archivo de biblioteca. En `rng.c`, `rng_seed` y `rng_next` usan los dos el `rng_state` local al archivo, así que son una sola pieza; un programa que define su propio `rng_next` y llama a `rng_seed` trae esa pieza y obtiene un error (la pieza se coge entera, [`demos/replace_rng.c`](examples/ch14-multifile/demos/replace_rng.c)): `lib/rng.c:12: error: duplicate definition of 'rng_next' (first defined in demos/replace_rng.c:5)`. Si quieres que una función sea sustituible, dale un archivo propio, o uno que no comparta ningún `static` con las demás.

## Errores de enlace, reproducidos

Los mismos cuatro o cinco errores explican casi todos los enlaces fallidos. Cada uno sale de `demos/` (`util.c` y `use.c` de arriba; `util_copy.c` es otra vez `util.c`).

**Una referencia sin definir**: se declaró una función, se la llamó y nunca se definió en nada de lo que hay en la línea de comandos (se olvidó listar un archivo fuente o pasar el archivo de biblioteca). Una línea por uso, que nombra el archivo y la línea **de la declaración o de la llamada**:

```text
$ v32cc demos/use.c -o obj/x.asm
demos/use.c:2:5: error: undefined reference to 'util_add'
demos/use.c:3:5: error: undefined reference to 'util_next'
v32cc: error: linker finished with errors
```

**Sin `main`**:

```text
$ v32cc demos/util.c -o obj/x.asm
v32cc: error: undefined reference to entry function 'main'
```

**Una definición duplicada**: dos entradas definen el mismo nombre. El error nombra la segunda y dice dónde está la primera. Con dos archivos fuente, la posición es `file:line:column`; con dos objetos, `file:line`:

```text
$ v32cc demos/use.c demos/util.c demos/util_copy.c -o obj/x.asm
demos/util_copy.c:2:5: error: duplicate definition of 'counter' (first defined in demos/util.c:2)
demos/util_copy.c:4:11: error: duplicate definition of 'table' (first defined in demos/util.c:4)
demos/util_copy.c:6:5: error: duplicate definition of 'util_add' (first defined in demos/util.c:6)
demos/util_copy.c:11:5: error: duplicate definition of 'util_next' (first defined in demos/util.c:11)
demos/util_copy.c:16:5: error: duplicate definition of 'util_unused' (first defined in demos/util.c:16)
v32cc: error: linker finished with errors
$ v32cc obj/use.v32o obj/util.v32o obj/util_copy.v32o -o obj/x.asm
demos/util_copy.c:2: error: duplicate definition of 'counter' (first defined in demos/util.c:2)
...
```

Los mismos dos archivos no dan ningún problema cuando el segundo está en un **archivo de biblioteca**: `v32cc obj/use.v32o obj/util.v32o obj/libcopy.v32a` enlaza, porque nada necesitó un miembro del archivo de biblioteca. (Que es también como un duplicado se esconde hasta el día en que algo sí lo necesita.)

**Usar una función como dato, o al revés**: [`demos/calldata.c`](examples/ch14-multifile/demos/calldata.c) declara `int counter( void );` donde `util.c` tiene la variable `counter`:

```text
$ v32cc demos/calldata.c demos/util.c -o obj/x.asm
demos/calldata.c:4:5: error: 'counter' is used as a function in 'main' but is defined as data
v32cc: error: code generation finished with errors
```

**Una tabla de solo lectura declarada como modificable**, con `--standard` (la sintaxis por defecto puede leer ROM y RAM por igual, el ensamblador estándar no, así que con `--standard` es donde la declaración tiene que ser exacta). [`demos/constmix.c`](examples/ch14-multifile/demos/constmix.c) dice `extern int table[ 3 ];` para la tabla `const`:

```text
$ v32cc --standard -c demos/constmix.c -o obj/cm.v32o
$ v32cc --standard -c demos/util.c -o obj/us.v32o
$ v32cc --standard obj/cm.v32o obj/us.v32o -o obj/x.asm
demos/constmix.c:4: error: 'table' is read-only data but 'main' treats it as writable (declare it const there too)
v32cc: error: code generation finished with errors
```

Pon la declaración, `extern const int table[ 3 ];`, en la **cabecera**, para que solo haya una.

Lo que el enlazador **no** comprueba, y tienes que comprobar tú:

- **El tipo o los parámetros de una función.** [`demos/mismatch.c`](examples/ch14-multifile/demos/mismatch.c) declara `int util_add( int a );` para una función que recibe dos parámetros, y la llama con uno:

  ```text
  $ v32cc demos/mismatch.c demos/util.c -o obj/x.asm && echo linked
  linked
  ```

  El compilador comprobó la llamada contra la declaración equivocada, el objeto solo decía «hace referencia a `util_add`», y la función lee un segundo parámetro que nadie escribió. Por eso cada declaración vive en **una cabecera que también incluye el archivo que la define**: así el compilador compara la definición con ella, en el único sitio donde puede hacerlo.
- **Las opciones con las que se compilaron dos objetos.** `--null`, `--hosted` y `-D` no se registran como comprobación: un objeto compilado con `--null 0` se enlaza sin decir nada en un programa compilado con el valor por defecto (`NULL` es -1). Pasa las mismas opciones a todas las compilaciones de un proyecto. El dialecto es la única excepción, como se vio arriba.

## El orden de objetos y archivos de biblioteca

A diferencia de muchos sistemas, **el orden no decide qué definiciones se encuentran**: un símbolo que necesita un objeto se encuentra en un archivo de biblioteca esté donde esté este en la línea de comandos, antes o después. `v32cc libutil.v32a use.v32o` y `v32cc use.v32o libutil.v32a` escriben el mismo ensamblador. (Las notas del proyecto lo dicen exactamente: el orden solo importa para la distribución de la RAM.)

Lo que sí cambia el orden es la **distribución** y la **primera definición**. Los objetos se colocan en el orden dado, así que las direcciones de las globales lo siguen. [`demos/glob_a.c`](examples/ch14-multifile/demos/glob_a.c) define `a_score` y [`demos/glob_b.c`](examples/ch14-multifile/demos/glob_b.c) define `b_lives` y `main`:

```sh
$ v32cc obj/glob_a.v32o obj/glob_b.v32o -o obj/ab.asm --print-kept | grep '^V'
V,a_score,1,1,demos/glob_a.c,2
V,b_lives,2,1,demos/glob_b.c,3
$ v32cc obj/glob_b.v32o obj/glob_a.v32o -o obj/ba.asm --print-kept | grep '^V'
V,b_lives,1,1,demos/glob_b.c,3
V,a_score,2,1,demos/glob_a.c,2
```

El mismo programa (los dos archivos tienen 44 líneas); solo cambian las direcciones y el orden de las funciones. Importa en tres pequeñas cosas: un programa que **mira la memoria por dirección** está mal sea cual sea el orden que supuso (no lo hagas); una **definición duplicada** se informa contra la entrada posterior (`first defined in` nombra la anterior); y cuando dos entradas llevan un `#title` **gana la última de la línea de comandos** ([más abajo](#dónde-deben-estar-las-indicaciones)). Mantén un orden fijo en el Makefile (los objetos del juego y después los archivos de biblioteca) y el ensamblador será el mismo de una ejecución a otra.

## Archivos de dependencias

Un Makefile debe saber que `rules.v32o` no depende solo de `rules.c`, sino de todas las cabeceras que incluye el archivo, incluidas las cabeceras de las cabeceras. Escribir esa lista a mano es la forma de que las compilaciones se queden desfasadas. El compilador la escribe por ti:

| Opción | Efecto |
|---|---|
| `-MD` | escribe además una regla de Make, en un archivo con el nombre de la salida y extensión `.d` (`main.v32o` da `main.d`), que lista el archivo fuente y **todos los archivos leídos**, incluidas las cabeceras estándar del propio compilador |
| `-MMD` | lo mismo, **sin** los archivos de los directorios de inclusión del propio compilador: lo que normalmente quieres |
| `-MF file` | el nombre del archivo de dependencias (obligatorio cuando se lee de la entrada estándar o se escribe en la salida estándar) |
| `-MT target` | el objetivo que se nombra en la regla, en lugar del archivo de salida |

(`-MP`, que algunos compiladores tienen para escribir una regla vacía por cada cabecera, **no** se reconoce: `v32cc: error: unrecognized command line option '-MP'`.) Para el `src/main.c` de Catch:

```sh
$ v32cc -I lib -c -MD src/main.c -o md/main.v32o
$ cat md/main.d
md/main.v32o: src/main.c /home/claude/b/v32cc/inc/vircon32/time.h src/cartridge.h \
  src/rules.h lib/libgame.h lib/util.h lib/pad.h lib/text.h lib/sprite.h \
  lib/rng.h
$ v32cc -I lib -c -MMD src/main.c -o md/main2.v32o
$ cat md/main2.d
md/main2.v32o: src/main.c src/cartridge.h src/rules.h lib/libgame.h lib/util.h \
  lib/pad.h lib/text.h lib/sprite.h lib/rng.h
```

(La ruta absoluta es donde tu v32cc guarde sus cabeceras.) El archivo *es* un fragmento de Makefile: una regla con el objeto como objetivo y todo aquello de lo que se generó como prerrequisitos, sin receta. `-include md/main.d` en un Makefile añade esos prerrequisitos a la regla que el Makefile ya tiene por patrón (`obj/%.v32o: src/%.c`), y el primer `make` después de cambiar cualquier cabecera recompila exactamente los objetos que la incluyen.

Al **enlazar**, `-MD` y `-MMD` escriben un archivo para el `.asm` que nombra los objetos y archivos de biblioteca pasados: `obj/catch.asm: obj/main.v32o obj/rules.v32o obj/libgame.v32a`, para que un objeto o un archivo de biblioteca modificado provoque un nuevo enlace. Dos detalles dieron guerra al escribir el Makefile de este capítulo:

- **El archivo del enlace se llama como su salida.** `-o obj/catch.asm` escribe `obj/catch.d`; si el juego tiene además un archivo fuente `catch.c`, el archivo de su objeto también es `obj/catch.d`, y uno sobrescribe al otro sin avisar. Nombra el archivo del enlace con `-MF`: `-MMD -MF obj/catch.link.d`. (El juego del ejemplo es `rules.c` y `main.c` y no choca; el `-MF` está ahí para que nunca lo haga.)
- **Una cabecera borrada** que un `.d` antiguo todavía nombra detiene `make` con «no rule to make target» (no hay `-MP`). Haz `make clean` y recompila, o añade una regla `%.h: ;`.

Este es el efecto, con el Makefile real, después de una compilación completa: a cada `touch` le sigue `make obj/catch.asm`, y la tabla muestra lo que se ejecutó (todos los pasos terminan además con el enlace, que no se repite):

| Tocas | Se recompila | Se vuelve a archivar |
|---|---|---|
| `lib/rng.c` | `rng.v32o` | sí |
| `lib/pad.h` (lo incluye `libgame.h`, así que también el juego) | `main.v32o`, `rules.v32o`, `pad.v32o` | sí |
| `src/cartridge.h` (las indicaciones) | `main.v32o`, `rules.v32o` | no |
| `lib/util.h` (funciones auxiliares `static inline`; `pad.c` no la incluye) | `main.v32o`, `rules.v32o` | no |
| `assets/sheet.png` | nada: solo `png2vircon` y `packrom` | no |

## Dónde deben estar las indicaciones

El [capítulo 4](04-the-build-pipeline.es.md#las-cuatro-indicaciones-de-cartucho) dio la regla para una compilación: escribe las indicaciones una vez, en una cabecera, e inclúyela desde todos los archivos fuente que usen una macro de indicación. Con la compilación separada se convierte en una regla de diseño, porque **cada objeto lleva las indicaciones que vio su unidad**: las primeras líneas del `main.v32o` de Catch son

```text
$ head -8 obj/main.v32o
V32O 1
title Catch
version 1.0
texture ../assets/sheet.png
from /.../assets/sheet.png
sound ../assets/catch.wav
from /.../assets/catch.wav
func make_gray he 57 0 207 /.../inc/vircon32/video.h
```

(`from` es donde se encontró el archivo, para que un enlace ejecutado desde otra carpeta siga convirtiendo la imagen correcta.) El enlace lee estas líneas de cada objeto y las combina en el XML:

- **Cualquier unidad puede llevar las indicaciones.** No hay un «archivo principal» para ellas: los archivos fuente, los objetos y el enlace final contribuyen todos, y el enlace escribe la definición. El `cartridge.h` del ejemplo lo incluyen `main.c` y `rules.c`, así que *los dos* objetos llevan las mismas líneas, y el XML tiene una textura y un sonido, no dos: la misma ruta es el mismo archivo (la coincidencia es por la ruta tal como está escrita, como en el capítulo 4).
- **Las texturas y los sonidos se numeran por unidad.** Cada unidad reparte índices desde 0 en el orden en que encuentra las indicaciones, y el *enlace* añade los archivos nuevos a su lista en el orden en que los encuentra a lo largo de los objetos. Los dos coinciden solo si **todas las unidades ven las mismas indicaciones en el mismo orden**, lo que garantiza una cabecera compartida. Dos unidades que listan las mismas dos texturas en orden inverso se enlazan sin decir nada (`x.c` lista `a.png` y después `b.png`, e `y.c` al revés; la lista del enlace es `a.vtex`, `b.vtex`, así que los números de `y.c` están mal) y una de ellas dibuja la imagen equivocada.
- **Dos títulos: gana el último, con un aviso.** El tipo es `rom-hint`, y quién es el «último» lo decide la línea de comandos, porque los objetos se leen en orden. [`demos/retitle.c`](examples/ch14-multifile/demos/retitle.c) dice `#title "Catch 2"` y `#version 2.0`:

  ```text
  $ v32cc -c demos/retitle.c -o obj/retitle.v32o
  $ v32cc obj/main.v32o obj/rules.v32o obj/retitle.v32o obj/libgame.v32a -o obj/r.asm --rom-xml obj/r.xml --no-build-scripts
  v32cc: warning: obj/retitle.v32o: #title "Catch 2" replaces the earlier "Catch" [-Wrom-hint]
  v32cc: warning: obj/retitle.v32o: #version "2.0" replaces the earlier "1.0" [-Wrom-hint]
  $ grep '<rom ' obj/r.xml
      <rom type="cartridge" title="Catch 2" version="2.0" />
  ```

  Si se pasa primero, `retitle.v32o` pierde (y entonces los avisos nombran `obj/main.v32o`). Con archivos fuente, los avisos nombran el archivo, la línea y la columna, como en el capítulo 4: `demos/retitle.c:2:2: warning: #title "Catch 2" replaces the earlier "Catch" [-Wrom-hint]`. Una unidad que repite el mismo título no es un error; dos *distintos* dan el aviso.
- **Sin ninguna indicación**: un enlace que no ve ninguna escribe `title="t" version="1.0"` para `-o obj/t.asm`: el nombre de la salida y la versión por defecto.
- **Una biblioteca no debe llevarlas.** Un módulo con un `#texture` dentro, como [`demos/libhint.c`](examples/ch14-multifile/demos/libhint.c), solo se puede archivar desde `20261203-dev` ([la nota de arriba](#archivos-de-biblioteca)) y, peor aún, hace que *todos* los cartuchos que lo enlacen contengan esa imagen, numerada como quiera que la numere la cabecera del juego. El diseño que evita todo esto: el **juego** es dueño del cartucho (su `cartridge.h` tiene todas las indicaciones) y la biblioteca pide identificadores. `sheet_init( &sheet, TEX_SHEET, ... )` recibe la textura como argumento; `text.c` dibuja con la fuente de la BIOS (textura -1) y no necesita ninguna textura.

## Opciones por archivo

Los dos pasos aceptan opciones distintas, y una opción que se pasa al paso equivocado no es un error, simplemente se ignora:

| Opción | Pásala a | Por qué |
|---|---|---|
| `-I`, `-D`, `-U` | todas las compilaciones (`-c`) | cambian cómo se lee un archivo fuente |
| `--hosted`, `--freestanding`, `--null`, `--standard` | todas las compilaciones; `--hosted` y `--standard`, otra vez al enlazar | cambian el código, las cabeceras o el dialecto; `--hosted` además añade la biblioteca de C al enlazar |
| `-g`, `--emit-hints`, `-O1`..`-O3` | a los dos | los marcadores de depuración y las indicaciones para el optimizador los escribe la compilación y los conserva (o, en el caso de `-g`, ¡los descarta!) el enlace |
| `-b`, `-e`, `-k`, `--keep-data`, `--data-base`, `--allow-undefined`, `--print-kept` | al enlace | deciden qué es el programa |
| `--rom-xml`, `--build-scripts`, `--assembler` | al enlace | el enlace escribe la definición |
| `-Wall`, `-Werror`, `-w` | a la compilación | los avisos salen de leer el código fuente |

Un `-D` al enlazar no hace nada. El `rules.c` de Catch tiene `#ifndef STAR_SPEED` alrededor de su valor por defecto, así que:

```sh
$ v32cc -Wall -I lib -DSTAR_SPEED=5 -c src/rules.c -o obj/rules.v32o
$ v32cc -MMD -MF obj/catch.link.d obj/main.v32o obj/rules.v32o obj/libgame.v32a -o obj/catch5.asm ...
$ diff obj/catch.asm obj/catch5.asm
638c638
<   iadd R1, 3
---
>   iadd R1, 5
```

La única diferencia entre los dos programas es esa línea. Pasar `-DSTAR_SPEED=5` al enlace, en cambio, produce un ensamblador idéntico al original. Por eso también es natural una opción **por archivo**: es un flag de un comando `-c`, y en un Makefile una variable específica del objetivo (`obj/rules.v32o: CFLAGS += -DSTAR_SPEED=5`) la aplica a una sola unidad. Un flag que va a *todas* va en `CFLAGS`, como hace el `make DEFS=-DSTAR_SPEED=5` del ejemplo. Make no puede ver que una opción ha cambiado, así que, después de cambiar una, haz `make clean`.

Dos puntos más:

- Con **`-g`**, pasa la opción a la compilación *y* al enlace: `-c -g` registra la información de líneas en el objeto, y un enlace sin `-g` la tira ([capítulo 17](17-debugging.es.md)).
- **Los archivos `embedded` y `#embed`** ([capítulo 13](13-data-tilemaps-and-saves.es.md)) se leen cuando se *enlaza* el programa, desde la ruta registrada al compilar. Ejecuta el enlace desde la misma carpeta, o compila con `--embed-paths=absolute`.

> [!NOTE]
> El modo estándar del [capítulo 16](16-replacing-the-stock-compiler.es.md) (`compile`, `--stock-mode`) ignora `-c`: el compilador estándar no tiene objetos, y un script escrito para él que diga `compile -c` tiene que seguir funcionando. Para un proyecto con objetos, ejecuta v32cc con su propio nombre.

## Las cabeceras estándar y la compilación separada

Las cabeceras estándar definen sus funciones en las cabeceras ([capítulo 5](05-c-on-vircon32.es.md#las-cabeceras-originales-como-api-de-la-consola)), así que **toda unidad que incluye `video.h` compila todas sus funciones**, se usen o no, en su propio objeto. El flag `h` del objeto es lo que le dice al enlace que las copias son la misma función y que conserve una. Puedes ver lo que pesa esto en los objetos de la biblioteca (contando los registros `func`):

| Objeto | Funciones en el código fuente | Funciones en el objeto | De ellas, de cabeceras estándar | Tamaño |
|---|---|---|---|---|
| `rng.v32o` | 3 | 3 | 0 | 875 bytes |
| `pad.v32o` | 6 | 22 | 16 (`input.h`) | 7741 bytes |
| `sprite.v32o` | 5 | 42 | 37 (`video.h`) | 15713 bytes |
| `text.v32o` | 4 | 60 | 56 (`video.h`, `string.h`) | 27379 bytes |

Nada de eso llega al programa: el enlace conservó 3 funciones de `text.o` para `tiny.c`. Pero sí significa tres cosas. Un **archivo de biblioteca es grande** (65538 bytes para libgame, frente a 51708 de objetos, porque las piezas repiten las partes compartidas), y no pasa nada, porque es un archivo de compilación. Una **compilación paga** por cada cabecera estándar que incluye, así que incluye solo lo que usa el archivo `.c` (`text.c` incluye `video.h` y `string.h`, y no `audio.h`). Y una **biblioteca solo de cabeceras** (el estilo de los capítulos 8 a 11) cuesta lo mismo al enlazar que una compilada: la regla del código muerto elimina las funciones sin usar en las dos.

`time.h`, `video.h` y las demás tienen guarda, pueden incluirse en cualquier número de unidades y dan a todas las mismas funciones, así que las cabeceras estándar nunca provocan una definición duplicada. Lo único que hay que evitar es *copiar* una función estándar a un proyecto con el mismo nombre: se convierte en una segunda definición del mismo nombre.

## El coste de la compilación separada

Lo que pierdes cuando el compilador ve un archivo cada vez:

- **No hay expansión en línea (inlining) entre archivos.** Una llamada a una función de otra unidad es un `call` de verdad: el compilador solo tiene una declaración. Pero v32cc no hace expansión en línea *en absoluto* («no optimiza en ningún nivel»: `-O0`..`-O3` escriben el mismo código), así que una compilación de un solo archivo tampoco gana nada aquí. La desventaja es menor que en los compiladores de C que expanden en línea dentro de un archivo.
- **Las funciones auxiliares pequeñas van en cabeceras.** Una función `static inline` en una cabecera se compila en cada unidad que la incluye, y `v32cc` la escribe como una función de la unidad (llamada `clamp_s1`...) con la indicación `inline` para el optimizador:

  ```text
  $ grep -n 'call __function_clamp' obj/catch.asm
  373:  call __function_clamp_s1
  395:  call __function_clamp_s1
  $ grep clamp obj/c.asm        # compilado con -O1 en los dos pasos
  ;@fn __function_clamp_s1 inline leaf escapes=none
  ```

  La llamada sigue estando en el ensamblador de v32cc (dos veces, en `rules.c`; una copia de la función). Lo que aporta la cabecera es que la **indicación está ahí para `v32opt`** y que la función es privada de cada unidad (sin choques al enlazar). 
- **El optimizador ve el programa entero.** `v32opt` no lee tus archivos fuente: lee el ensamblador *enlazado*, en el que todas las funciones del programa, de todos los archivos y archivos de biblioteca, son funciones normales. Así que su expansión en línea puede meter `pad_held` dentro de `catch_update`, aunque estén en archivos distintos: la compilación separada de v32cc no le cuesta nada al optimizador. (Los documentos lo describen; en este capítulo no se ejecuta el optimizador, y el capítulo [18](18-advanced-features.es.md) trata de cuándo usarlo.) Lo que necesita de las compilaciones separadas es la misma opción en los dos pasos: `-O1` pasado a `-c` escribe las líneas `;@fn`, y pasado al enlace escribe la cabecera `;@hints`; si solo se pasa a la compilación, las líneas de función están y falta la cabecera, y `v32opt` supone la convención de llamada estándar, lo que solo le cuesta algo de velocidad.
- **Se confía en las declaraciones de cada unidad** ([las comprobaciones de arriba](#errores-de-enlace-reproducidos)).
- **Tiempo de compilación.** Solo se vuelven a compilar las unidades modificadas, que es de lo que se trata; el enlace es rápido, y con un archivo de biblioteca lee el índice y coge las piezas que necesita, así que no lee la biblioteca. No medí el tiempo de estos pasos, y los números dependerían de tu ordenador.

Cómo afecta al **código del juego**: lo que más importa en un fotograma es el número de llamadas, porque cada una es una llamada, la preparación de un marco de pila y un retorno ([convención de llamada](../asmref.es.md#convención-de-llamada)). `pad_held( &pad, PAD_LEFT )` a través de una biblioteca es una llamada, igual que lo sería dentro de un archivo. Pon una función en la biblioteca cuando sea **grande o se llame pocas veces por fotograma** (`text_at`, `sheet_define`), y en una cabecera como `static inline` cuando sea **una o dos líneas que se llaman muchas veces** (`clamp`, `sign`). Una biblioteca no hace más lento un juego, pero sí te quita la opción de hacer desaparecer a mano una función crítica dentro de quien la llama; donde eso importe, el sitio es el [capítulo 18](18-advanced-features.es.md).

## Una pequeña biblioteca de juego: libgame

### El diseño

Las funciones auxiliares de los capítulos 7 a 11 se convierten en cuatro módulos. Las reglas de diseño, cada una consecuencia de algo de lo anterior:

| Regla | Porque |
|---|---|
| La cabecera declara y el `.c` define | un cambio en un cuerpo recompila un archivo, no todos los que lo incluyen |
| Un asunto por `.c`, y por tanto un objeto por asunto | así el archivo de biblioteca tiene piezas que se pueden enlazar por separado |
| Todo nombre empieza por el del módulo: `pad_`, `text_`, `sheet_`/`sprite_`, `rng_` | no hay espacios de nombres: un prefijo es la única forma de no chocar con el juego y con las cabeceras estándar |
| Todo lo privado es `static` (`rng_state`) | [static y extern](#static-extern-y-lo-que-ve-el-enlazador) |
| **Ninguna indicación del cartucho en la biblioteca** | [dónde están las indicaciones](#dónde-deben-estar-las-indicaciones): el juego es dueño del cartucho |
| Los recursos llegan como **argumentos** (`sheet_init( &sheet, TEX_SHEET, ... )`) | así la biblioteca funciona con cualquier textura de cualquier juego |
| Guardas llamadas `LIBGAME_...` | [guardas de inclusión](#cabeceras-y-guardas-de-inclusión) |
| Una cabecera paraguas, `libgame.h` | un juego dice `#include "libgame.h"` y lo tiene todo; uno que quiera un módulo incluye su cabecera |

```text
ch14-multifile/
├── lib/                       libgame
│   ├── libgame.h              the umbrella header
│   ├── util.h                 static inline helpers (clamp, sign)
│   ├── pad.h  pad.c           the Pad snapshot of chapter 8: pad_read, pad_held, pad_pressed, ...
│   ├── text.h text.c          BIOS-font text: text_at, text_centered, text_number, text_width
│   ├── sprite.h sprite.c      a sheet cut into cells: sheet_init, sheet_define, sprite_draw, sprite_rect
│   └── rng.h  rng.c           a private random number generator
├── src/                       the game
│   ├── cartridge.h            the hints: the one place
│   ├── rules.h rules.c        the rules and the drawing
│   └── main.c                 the loop
├── assets/                    sheet.png, catch.wav (make_assets.py writes them)
├── demos/                     the small files of this chapter
└── Makefile
```

### La biblioteca

El `Pad` es el del capítulo 8, con sus funciones sacadas de la cabecera. `pad.h` conserva los tipos y las declaraciones, cada una con su comentario:

```c
// pad.h: el estado de entrada de un mando, leído una vez por fotograma (el Pad del capítulo 8, como módulo de biblioteca).
#ifndef LIBGAME_PAD_H
#define LIBGAME_PAD_H

// los controles, en el orden de los puertos del hardware
enum PadControl
{
    PAD_LEFT, PAD_RIGHT, PAD_UP, PAD_DOWN, PAD_START,
    PAD_A, PAD_B, PAD_X, PAD_Y, PAD_L, PAD_R,
    PAD_CONTROLS
};

// un mando: su puerto, si está conectado y la cuenta de fotogramas con signo de cada control
typedef struct
{
    int port;
    int connected;
    int count[ PAD_CONTROLS ];
} Pad;

// lee todos los controles de un mando (la única función de este módulo que toca el hardware)
void pad_read( Pad* pad, int port );

// ¿está pulsado el control?
int pad_held( const Pad* pad, int control );
...
#endif
```

y [`pad.c`](examples/ch14-multifile/lib/pad.c) incluye `input.h` (la cabecera estándar que necesita) y después `pad.h`, y contiene los seis cuerpos de función. Incluir `pad.h` *desde* `pad.c` no es decoración: hace que el compilador compruebe cada definición contra la declaración que verá el juego.

El módulo de hojas es el nuevo. Una **hoja** es una textura cortada en celdas iguales, con una región por celda; el juego dice qué textura, y la biblioteca define las regiones y dibuja. Su cabecera ([`sprite.h`](examples/ch14-multifile/lib/sprite.h)):

```c
// una hoja: la textura, el tamaño de una celda y cuántas celdas hay en una fila
typedef struct
{
    int texture;
    int cell_w;
    int cell_h;
    int columns;
    int cells;
} Sheet;

// describe una hoja; todavía no se envía nada a la GPU
void sheet_init( Sheet* sheet, int texture, int cell_w, int cell_h, int columns, int cells );

// define una región por celda (la celda n es la región n), cada una con su punto de anclaje en el centro; llámala una vez
void sheet_define( const Sheet* sheet );

// dibuja la celda n con su centro en (x, y)
void sprite_draw( const Sheet* sheet, int cell, int x, int y );

// dibuja la celda n teñida con un color (0xAABBGGRR), con su centro en (x, y)
void sprite_draw_tinted( const Sheet* sheet, int cell, int x, int y, int color );

// rellena un rectángulo estirando una celda que es blanca y sólida; su esquina superior izquierda es (x, y)
void sprite_rect( const Sheet* sheet, int solid_cell, int x, int y, int w, int h, int color );
```

`sheet_define` es el bucle de la tabla de regiones del capítulo 7, con la tabla sustituida por aritmética sobre el número de celda; `sprite_rect` es el `fill_rect` del capítulo 10, que estira una celda blanca sólida (`set_drawing_scale( (float)w / sheet->cell_w, ... )`, y después devuelve el color multiplicador y la escala a su valor, porque «deja la GPU como todos esperan encontrarla» es la cortesía de una biblioteca). El módulo de texto es el código de la fuente de la BIOS del capítulo 7 y el `text_centered` del capítulo 10, en [`text.c`](examples/ch14-multifile/lib/text.c):

```c
int text_width( const char* text, int scale )
{
    return strlen( text ) * bios_character_width * scale;
}

void text_at( int x, int y, const char* text, int scale )
{
    select_texture( -1 );               // la fuente de la BIOS: una región por código de carácter
    set_drawing_scale( scale, scale );

    while( *text )
    {
        select_region( *text );
        draw_region_zoomed_at( x, y );
        x += bios_character_width * scale;
        text++;
    }

    set_drawing_scale( 1, 1 );          // deja la GPU como todos esperan encontrarla
}
```

[`rng.c`](examples/ch14-multifile/lib/rng.c) es donde `static` se gana el sueldo: el estado del generador es un `static int` que solo pueden tocar las tres funciones del archivo:

```c
// el estado del generador: privado de este archivo, así que ningún otro archivo puede nombrarlo
static int rng_state = 1;

int rng_next( void )
{
    rng_state = rng_state * 1103515245 + 12345;
    return ( rng_state >> 16 ) & 0x7FFF;
}
```

El generador es propio de la biblioteca para que la secuencia de un juego no cambie cuando otra cosa llama a `rand()` (y para que una demo grabada de un juego, una semilla y un script, se reproduzca igual). El módulo, `pad.c`, `text.c` y `sprite.c` compilan cada uno con `-Wall` y sin avisos.

### El juego

Catch es el juego más pequeño que usa los cuatro módulos: una nave abajo se mueve a izquierda y derecha, caen estrellas, y cada estrella que atrapa la nave suma un punto; tres estrellas perdidas terminan la partida, y A vuelve a empezar. Las estrellas llegan más deprisa a medida que avanza la partida. Lo que ve el jugador: una pantalla azul oscuro, una nave azul claro en el borde inferior bajo una fina línea de suelo gris, estrellas amarillas de cinco puntas que bajan flotando, tres naves pequeñas arriba a la izquierda para las vidas y `SCORE` con el número arriba a la derecha; al final se acaban las vidas y aparecen `GAME OVER` y `PRESS A` en letras grandes.

El cartucho se describe en una cabecera que incluyen los archivos del juego, y que la biblioteca nunca ve ([`src/cartridge.h`](examples/ch14-multifile/src/cartridge.h)):

```c
#title   "Catch"
#version 1.0
#texture TEX_SHEET "../assets/sheet.png"     // 128 x 32: cuatro celdas de 32 x 32
#sound   SND_CATCH "../assets/catch.wav"

// las celdas de la hoja
#define CELL_SHIP   0
#define CELL_STAR   1
#define CELL_LIFE   2
#define CELL_SOLID  3
#define SHEET_CELLS 4
```

[`src/rules.c`](examples/ch14-multifile/src/rules.c) contiene el juego: un struct `Catch` con la nave, la puntuación, las vidas y un array de seis `Star`, y `catch_init`, `catch_update` y `catch_draw`. Usa la biblioteca como lo hace un juego, por nombre, sin ninguna pista de dónde vive: `pad_direction` y `clamp` para mover la nave, `rng_range` para colocar una estrella, `sprite_draw`, `sprite_rect` y `text_number` para dibujarla. Una estrella se atrapa cuando está a la altura de la nave y a menos de 28 píxeles de su centro, y se pierde cuando pasa del borde inferior de la pantalla. Las dos funciones auxiliares que necesita, `star_spawn` y `star_step`, son `static`: nada fuera del archivo debería llamarlas. El bucle es [`src/main.c`](examples/ch14-multifile/src/main.c) completo:

```c
// main.c: el bucle de Catch. Todo lo que usa viene de la biblioteca o de rules.c.
#include "time.h"
#include "cartridge.h"
#include "rules.h"

int main( void )
{
    Sheet sheet;
    Pad pad;
    Catch game;

    sheet_init( &sheet, TEX_SHEET, 32, 32, 4, SHEET_CELLS );
    sheet_define( &sheet );

    rng_seed( 2026 );
    catch_init( &game );

    while( 1 )
    {
        pad_read( &pad, 0 );

        // mientras la partida sigue, se mueve; cuando termina, A empieza otra
        if( !catch_update( &game, &pad ) && pad_pressed( &pad, PAD_A ) )
            catch_init( &game );

        catch_draw( &game, &sheet );

        if( game.lives <= 0 )
        {
            text_centered( 140, "GAME OVER", 4 );
            text_centered( 210, "PRESS A", 2 );
        }

        end_frame();
    }
}
```

<details>
<summary><code>rules.c</code> completo</summary>

```c
// rules.c: las reglas y el dibujo de Catch.
#include "audio.h"
#include "video.h"
#include "cartridge.h"
#include "rules.h"

#define SHIP_SPEED  6
#define SHIP_Y      330

// la velocidad de caída en píxeles por fotograma; compila con -DSTAR_SPEED=5 para un juego más difícil
#ifndef STAR_SPEED
#define STAR_SPEED  3
#endif

void catch_init( Catch* game )
{
    game->ship_x = screen_width / 2;
    game->score = 0;
    game->lives = 3;
    game->frame = 0;

    for( int i = 0; i < MAX_STARS; i++ )
        game->stars[ i ].active = 0;
}

// pone una estrella nueva en la parte de arriba de la pantalla, si hay un hueco libre
static void star_spawn( Catch* game )
{
    for( int i = 0; i < MAX_STARS; i++ )
    {
        if( !game->stars[ i ].active )
        {
            game->stars[ i ].active = 1;
            game->stars[ i ].x = rng_range( 24, screen_width - 24 );
            game->stars[ i ].y = -16;
            return;
        }
    }
}

// baja una estrella y decide su suerte: atrapada por la nave o perdida por abajo
static void star_step( Catch* game, Star* star )
{
    star->y += STAR_SPEED;

    // una estrella se atrapa cuando llega a la altura de la nave al alcance de sus lados
    if( star->y >= SHIP_Y - 16 && star->y < SHIP_Y + 8 )
    {
        int dx = star->x - game->ship_x;

        if( dx > -28 && dx < 28 )
        {
            star->active = 0;
            game->score++;
            play_sound( SND_CATCH );
            return;
        }
    }

    if( star->y > screen_height + 16 )
    {
        star->active = 0;
        game->lives--;
    }
}

int catch_update( Catch* game, const Pad* pad )
{
    int dx;
    int dy;

    if( game->lives <= 0 )
        return 0;

    pad_direction( pad, &dx, &dy );
    game->ship_x = clamp( game->ship_x + dx * SHIP_SPEED, 20, screen_width - 20 );

    // una estrella nueva cada cierto tiempo; el intervalo baja de 60 fotogramas a 20 a medida que avanza la partida
    game->frame++;
    if( game->frame % clamp( 60 - game->frame / 120, 20, 60 ) == 0 )
        star_spawn( game );

    for( int i = 0; i < MAX_STARS; i++ )
    {
        if( game->stars[ i ].active )
            star_step( game, &game->stars[ i ] );
    }

    return 1;
}

void catch_draw( const Catch* game, const Sheet* sheet )
{
    clear_screen( make_color_rgb( 8, 8, 40 ) );

    for( int i = 0; i < MAX_STARS; i++ )
    {
        if( game->stars[ i ].active )
            sprite_draw( sheet, CELL_STAR, game->stars[ i ].x, game->stars[ i ].y );
    }

    sprite_draw( sheet, CELL_SHIP, game->ship_x, SHIP_Y );

    // la línea del suelo, la fila de vidas y la puntuación
    sprite_rect( sheet, CELL_SOLID, 0, 350, screen_width, 2, make_gray( 90 ) );

    for( int i = 0; i < game->lives; i++ )
        sprite_draw( sheet, CELL_LIFE, 24 + i * 36, 24 );

    text_at( 500, 12, "SCORE", 2 );
    text_number( 580, 12, game->score, 2 );
}
```

</details>

### Compilarlo

Compila la biblioteca a objetos, empaqueta el archivo de biblioteca, compila el juego y enlaza. Estos son los comandos que ejecuta el Makefile (el Makefile de abajo lo hace con `make`; la salida es real, con la carpeta abreviada):

```sh
$ make obj/catch.asm
v32cc -Wall -I lib -c -MMD src/main.c -o obj/main.v32o
v32cc -Wall -I lib -c -MMD src/rules.c -o obj/rules.v32o
v32cc -Wall -I lib -c -MMD lib/pad.c -o obj/lib/pad.v32o
v32cc -Wall -I lib -c -MMD lib/rng.c -o obj/lib/rng.v32o
v32cc -Wall -I lib -c -MMD lib/sprite.c -o obj/lib/sprite.v32o
v32cc -Wall -I lib -c -MMD lib/text.c -o obj/lib/text.v32o
v32cc --archive -o obj/libgame.v32a obj/lib/pad.v32o obj/lib/rng.v32o obj/lib/sprite.v32o obj/lib/text.v32o
v32cc -MMD -MF obj/catch.link.d obj/main.v32o obj/rules.v32o obj/libgame.v32a -o obj/catch.asm --rom-xml obj/catch.xml --no-build-scripts
```

Ningún aviso con `-Wall`. El enlace escribió la definición a partir de las indicaciones de `main.v32o` y `rules.v32o`:

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Catch" version="1.0" />
    <binary path="catch.vbin" />
    <textures>
        <texture path="sheet.vtex" />
    </textures>
    <sounds>
        <sound path="catch.vsnd" />
    </sounds>
</rom-definition>
```

El resto (`v32as obj/catch.asm`, `png2vircon`, `wav2vircon`, `packrom obj/catch.xml -o bin/catch.v32`) es lo del capítulo 4, y `make -n` lo muestra. Con las herramientas instaladas, `make` deja `bin/catch.v32`, que el emulador ejecuta.

### Qué conservó el enlace

`--print-kept` lista de qué está hecho el juego, aparte de las funciones de las cabeceras estándar. De las 18 funciones de la biblioteca, hay 15; `pad_repeat`, `pad_released` y `sprite_draw_tinted` no están, y `rng_state` es la única variable de la biblioteca:

```sh
$ v32cc obj/main.v32o obj/rules.v32o obj/libgame.v32a -o obj/a.asm --print-kept | grep -v 'inc/vircon32'
# v32cc symbols v1: kind,name,address,words,cfile,cline
F,main,@__function_main,0,src/main.c,6
F,clamp,@__function_clamp_s1,0,lib/util.h,8
F,catch_init,@__function_catch_init,0,src/rules.c,15
F,catch_update,@__function_catch_update,0,src/rules.c,67
F,catch_draw,@__function_catch_draw,0,src/rules.c,92
F,star_spawn,@__function_star_spawn_s1,0,src/rules.c,27
F,star_step,@__function_star_step_s1,0,src/rules.c,42
F,pad_read,@__function_pad_read,0,lib/pad.c,5
F,pad_pressed,@__function_pad_pressed,0,lib/pad.c,29
F,pad_direction,@__function_pad_direction,0,lib/pad.c,49
F,rng_seed,@__function_rng_seed,0,lib/rng.c,7
F,rng_next,@__function_rng_next,0,lib/rng.c,12
F,rng_range,@__function_rng_range,0,lib/rng.c,18
F,sheet_init,@__function_sheet_init,0,lib/sprite.c,5
F,sheet_define,@__function_sheet_define,0,lib/sprite.c,14
F,sprite_draw,@__function_sprite_draw,0,lib/sprite.c,29
F,sprite_rect,@__function_sprite_rect,0,lib/sprite.c,43
F,text_at,@__function_text_at,0,lib/text.c,11
F,text_centered,@__function_text_centered,0,lib/text.c,27
F,text_number,@__function_text_number,0,lib/text.c,32
F,pad_held,@__function_pad_held,0,lib/pad.c,24
F,text_width,@__function_text_width,0,lib/text.c,6
V,rng_state,1,1,lib/rng.c,5
# rodata-words 24
```

(`pad_held` y `text_width` están porque las llaman `pad_direction` y `text_centered`.) Las dos funciones `static` de `rules.c` llevan el sufijo `_s1`, y `clamp`, el `static inline` de la cabecera, también: son nombres locales de la unidad. Los totales están en la [tabla de arriba](#antes-y-después-con-números-reales): 1534 líneas y 1306 instrucciones, frente a 3199 y 2633 si no se hubiera eliminado nada. `make size` imprime los dos recuentos de líneas.

## Un Makefile de proyecto, y el generado

El Makefile del capítulo 4 compilaba un archivo aparte y el resto en el enlace. Con una biblioteca hay dos tipos de objeto y un archivo de biblioteca, y el Makefile tiene que decir cómo dependen unos de otros. Todo [`examples/ch14-multifile/Makefile`](examples/ch14-multifile/Makefile), en el orden en que lo lee make:

```make
V32CC ?= v32cc
V32AS ?= v32as
NAME  := catch

# opciones para todas las compilaciones; -I lib permite que el juego diga #include "libgame.h"
# DEFS es para la línea de comandos: make DEFS=-DSTAR_SPEED=5 (después de cambiarlo, make clean: make no ve una opción cambiada)
CFLAGS := $(strip -Wall -I lib $(DEFS))

LIBOBJ := $(patsubst lib/%.c,obj/lib/%.v32o,$(wildcard lib/*.c))
GAMEOBJ := $(patsubst src/%.c,obj/%.v32o,$(wildcard src/*.c))
LIB := obj/libgame.v32a

all: bin/$(NAME).v32
opt: bin/$(NAME)Opt.v32
lib: $(LIB)

# el cartucho: el programa, su definición y los recursos convertidos
bin/%.v32: obj/%.xml obj/%.vbin obj/sheet.vtex obj/catch.vsnd
	@mkdir -p bin
	packrom $< -o $@

# el enlace: primero los objetos del juego, después el archivo de biblioteca. El enlace también escribe las definiciones
obj/$(NAME).asm: $(GAMEOBJ) $(LIB)
	$(V32CC) -MMD -MF obj/$(NAME).link.d $(GAMEOBJ) $(LIB) -o $@ --rom-xml obj/$(NAME).xml --no-build-scripts

obj/$(NAME).xml obj/$(NAME)Opt.xml: obj/$(NAME).asm ;

# el archivo de biblioteca: todos los objetos de la biblioteca, empaquetados
$(LIB): $(LIBOBJ)
	$(V32CC) --archive -o $@ $(LIBOBJ)

# un objeto por archivo fuente, con un archivo de dependencias (-MMD) al lado
obj/%.v32o: src/%.c
	@mkdir -p obj
	$(V32CC) $(CFLAGS) -c -MMD $< -o $@

obj/lib/%.v32o: lib/%.c
	@mkdir -p obj/lib
	$(V32CC) $(CFLAGS) -c -MMD $< -o $@
...
# archivos de dependencias escritos por -MMD: una cabecera cambiada recompila lo que la incluye
-include $(LIBOBJ:.v32o=.d) $(GAMEOBJ:.v32o=.d) obj/$(NAME).link.d
```

(Las reglas omitidas, para el `.vbin`, el gemelo optimizado y los recursos, son las del capítulo 4; el archivo las tiene, junto con `size`, `clean`, `.SECONDARY` y `.DELETE_ON_ERROR`.) Lo nuevo respecto al capítulo 4:

- **Dos reglas de patrón para los objetos**, una para `src/` y otra para `lib/`, porque los objetos van a `obj/` y a `obj/lib/`: los objetos de la biblioteca quedan separados de los del juego, y `make lib` compila solo esos.
- **Una regla para el archivo de biblioteca**: `$(LIB)` depende de todos los objetos de la biblioteca, así que tocar un archivo fuente recompila un objeto y el archivo de biblioteca, y nada del juego. El archivo de biblioteca se **rehace entero** cada vez, lo que es barato.
- **El enlace depende del archivo de biblioteca** además de los objetos del juego, así que una biblioteca cambiada provoca un nuevo enlace.
- **`-MMD` en cada compilación**, y `-include` de todos los archivos `.d` al final (si falta uno, en la primera compilación, no es un error). El archivo del enlace tiene su propio nombre, [como se vio arriba](#archivos-de-dependencias).
- **`wildcard`**: un archivo `.c` nuevo en `lib/` o en `src/` entra en la compilación por el mero hecho de estar ahí. Una *cabecera* nueva no necesita nada: la encuentran los archivos `.d`.
- **`CFLAGS`** va a todas las compilaciones y a ningún enlace; el enlace solo tiene opciones de enlace.

Una ejecución en seco desde un árbol limpio muestra el orden (`make -n NO_OPT=1`, las últimas líneas):

```text
v32cc -MMD -MF obj/catch.link.d obj/main.v32o obj/rules.v32o obj/libgame.v32a -o obj/catch.asm --rom-xml obj/catch.xml --no-build-scripts
v32as obj/catch.asm
png2vircon assets/sheet.png -o obj/sheet.vtex
wav2vircon assets/catch.wav -o obj/catch.vsnd
mkdir -p bin
packrom obj/catch.xml -o bin/catch.v32
```

### El generado, comparado

`v32cc` también puede escribir la compilación de este proyecto, pero escribe lo que se le *dio*: un único comando de compilación. Si se le pide el mismo proyecto de una vez:

```sh
$ v32cc -Wall -I lib src/main.c src/rules.c lib/pad.c lib/rng.c lib/sprite.c lib/text.c \
        -o obj/catch.asm --rom-xml obj/catch.xml --build-scripts=sh,bat,make
$ sed -n 68p Make.sh
"$V32CC" -Wall -I lib src/main.c src/rules.c lib/pad.c lib/rng.c lib/sprite.c lib/text.c -o obj/catch.asm --rom-xml obj/catch.xml --no-build-scripts || abort_build
$ sed -n 48,51p Makefile
obj/catch.asm: src/main.c
	$(call need,$(V32CC))
	@mkdir -p bin obj
	$(V32CC) -Wall -I lib src/main.c src/rules.c lib/pad.c lib/rng.c lib/sprite.c lib/text.c -o obj/catch.asm --rom-xml obj/catch.xml -MD -MF obj/catch.d --no-build-scripts
```

Los scripts son los del capítulo 4, con los archivos fuente en un solo comando: ni objetos ni archivo de biblioteca. El resultado es el mismo programa (1534 líneas, el mismo XML), y el Makefile generado *sí* recompila solo cuando el archivo de dependencias (`-MD -MF obj/catch.d`, que lista todos los archivos fuente y cabeceras) dice que algo ha cambiado, pero entonces recompila **los seis archivos fuente**. Si le das al generador objetos o un archivo de biblioteca (`v32cc src/main.c obj/libgame.v32a ...`), copia el comando tal cual y nunca crea el archivo de biblioteca: solo conoce la compilación final.

| | `Make.sh` / `Makefile` generado | Makefile escrito a mano (este capítulo) |
|---|---|---|
| Qué se compila ante un cambio | todos los archivos fuente, en un comando | las unidades cambiadas, después el archivo de biblioteca y después el enlace |
| La biblioteca | se compila con el juego cada vez | un archivo de biblioteca, que se rehace solo cuando cambia un archivo fuente de la biblioteca |
| `#texture` / `#sound` nuevos | se recogen: el script se reescribe | añades el archivo a mano a la regla del cartucho |
| Opciones | las recuerda del comando que lo escribió | en `CFLAGS` |
| Necesita un Makefile propio | no | sí; compila con `--no-build-scripts` |
| Úsalo para | un juego, un puñado de archivos; una primera compilación | una biblioteca; un proyecto en el que trabajas a diario |

Un buen orden de las cosas: empieza con el script generado, pasa al Makefile escrito a mano cuando el tiempo de compilación o una biblioteca lo pidan, y **conserva la salida del generador como referencia**: muestra, para cualquier proyecto, cuáles deberían ser la lista de herramientas y los comandos de recursos.

## Errores comunes

Cada fila se provocó con los archivos de `demos/` o con el proyecto de ejemplo.

| Error | Lo que ves | Solución |
|---|---|---|
| Un archivo fuente queda fuera del enlace (o el archivo de biblioteca) | `demos/use.c:2:5: error: undefined reference to 'util_add'` y una línea por uso, después `v32cc: error: linker finished with errors` | lista todos los archivos fuente, objetos y archivos de biblioteca que necesita el programa |
| Dos archivos definen la misma función o global | `demos/util_copy.c:2:5: error: duplicate definition of 'counter' (first defined in demos/util.c:2)` | una definición, en un `.c`; los demás la declaran `extern` en una cabecera; `static` para lo privado |
| Una cabecera sin guarda de inclusión, incluida dos veces | `demos/noguard.h:4:8: error: redefinition of 'Point'` | `#ifndef` / `#define` / `#endif` |
| `extern int hidden;` para un `static` | `demos/hidden.c:2:12: error: undefined reference to 'hidden'` | un `static` es invisible para otras unidades: hazlo global, o dale al módulo una función que lo devuelva |
| Una declaración con otros parámetros que la definición | ningún error: la llamada lee basura | una cabecera, que incluya también el `.c` que la define |
| `extern int table[ 3 ];` para una tabla `const`, con `--standard` | `error: 'table' is read-only data but 'main' treats it as writable (declare it const there too)` | declárala `extern const` en la cabecera |
| Un objeto de un compilador más antiguo, o del otro dialecto | `error: 'main' was compiled with the enhanced assembler syntax; recompile it with --standard` | recompila todos los objetos; el mismo `--standard` en todas partes |
| `-D` o `-I` al enlazar | nada: el enlace los ignora | pásalos a cada `-c` |
| `-g` solo al compilar | el enlace descarta los marcadores: no hay información de líneas en el depurador | `-g` en los dos pasos |
| Un archivo fuente de biblioteca con un `#texture` o `#sound` | antes de `20261203-dev`: `v32cc: error: obj/libhint.v32o: unknown record in object` en `--archive`; ahora se archiva, y todos los cartuchos que enlazan la biblioteca reciben la imagen | las indicaciones son cosa del juego |
| Dos unidades que listan las texturas en distinto orden | ningún mensaje: una coge la imagen equivocada | una cabecera con todas las indicaciones, incluida en todas partes |
| Dos `#title` distintos | `warning: obj/retitle.v32o: #title "Catch 2" replaces the earlier "Catch" [-Wrom-hint]`; gana el último de la línea de comandos | un único sitio para las indicaciones |
| Un archivo fuente del juego con el nombre del juego (`catch.c` para `-o obj/catch.asm`) con `-MMD` | ningún mensaje: el `catch.d` del enlace sobrescribe el del objeto | `-MF obj/catch.link.d` al enlazar |
| `-k 'nothing_*'` cuando nada coincide | `v32cc: error: cannot keep 'nothing_*': no definition starts with that prefix` | revisa el prefijo; ponlo entre comillas |
| `-k *` sin comillas | la shell lo expande a nombres de archivo | `-k '*'` |
| Desaparece una función a la que solo se llama desde `asm` en línea | el «undefined label» del ensamblador | `-k name`, o `__attribute__((used))` |
| `-MP` | `v32cc: error: unrecognized command line option '-MP'` | no está soportado: quítalo |

## Ideas para ampliarlo

- **Otro módulo**: pasa el `sfx.h` del [capítulo 9](09-sound.es.md#un-gestor-de-sonido) a la biblioteca como `sfx.c`, con la tabla de efectos pasada como argumento (`sfx_init( effects, count )`) en lugar de fija en la cabecera. Así los identificadores de sonido se quedan en el `cartridge.h` del juego, que es donde están las indicaciones.
- **Un segundo juego** con la misma biblioteca: un pong hecho con `pad`, `sprite` y `text`, con el archivo de biblioteca compilado una sola vez. El `art.h` del capítulo 10 es la tabla de regiones que hay que sustituir por `sheet_define`.
- **Un programa de prueba** para la biblioteca en `demos/`: un archivo fuente de `tests/` que llama a cada función con valores conocidos e imprime los resultados con `text_number`, enlazado con el mismo archivo de biblioteca.
- **Rehacer el archivo de biblioteca solo si cambia su contenido**: `make` lo rehace cuando cualquier objeto es más reciente; compara el archivo de biblioteca nuevo con el antiguo y haz `touch` solo si son distintos, para que una recompilación con el mismo resultado no provoque un nuevo enlace.
- **`make dist`**: la biblioteca y sus cabeceras copiadas a `dist/libgame/`, la forma en que se la darías a otra persona.
- **La biblioteca de C**: el [capítulo 15](15-the-c-library.es.md) es el mismo mecanismo, aplicado al `libc.v32a` del propio proyecto: `--hosted` es «añade este archivo de biblioteca al enlazar», y la eliminación de código muerto es lo que hace que una biblioteca de cientos de piezas cueste solo las que llama un programa (mira los tamaños en el capítulo 15).

---

← [13. Datos, mapas de tiles y la tarjeta de memoria](13-data-tilemaps-and-saves.es.md) · [Índice](README.es.md) · [15. La biblioteca de C](15-the-c-library.es.md) →
