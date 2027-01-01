[English](17-debugging.md) | **Español** | [Français](17-debugging.fr.md)

# 17. Depuración

Una máquina de palabras falla a su manera. `NULL` vale -1 y la RAM empieza a cero, así que un puntero que nadie inicializó es una dirección perfectamente válida; un array que se pasa un elemento escribe en la variable siguiente y nadie se queja; no hay `printf` salvo que lo pidas, y no hay sistema operativo que imprima «Segmentation fault». Este capítulo trata de cómo encontrar esos errores con lo que te dan v32cc y las herramientas que lo rodean: cómo **leer un diagnóstico**, para qué sirve cada **tipo de aviso**, qué escribe **`-g`** y quién lo lee, cómo detener un cartucho en ejecución **en una línea de C** en `v32sim` y mirar sus variables, cómo ejecutar **sin ventana**, y una **galería de los errores** que invita a cometer una máquina de palabras, cada uno un pequeño programa que compila, con la pantalla que produce.

Necesitas el [capítulo 4](04-the-build-pipeline.es.md) (`Make.sh`, `obj/`, `bin/`), el [capítulo 5](05-c-on-vircon32.es.md) (la máquina de palabras, los [avisos](05-c-on-vircon32.es.md#advertencias), [qué hace la CPU cuando te detiene](05-c-on-vircon32.es.md#cuando-la-cpu-te-detiene)) y el [capítulo 6](06-game-loop-and-timing.es.md) (el fotograma y su presupuesto de ciclos). Todo lo de aquí está en [`examples/ch17-debug/`](examples/ch17-debug/README.es.md), y todos los programas se compilaron con v32cc 20270101-release, v32as 20270101-release y packrom, y **se ejecutaron en v32sim 20270101-release** con su `StubBios` incluido (se comporta como la BIOS real con los cartuchos y dibuja la pantalla de error de la CPU como texto). Cada captura es una captura de esa ejecución, con la entrada programada que indica el texto. Las sesiones son la salida real de v32sim, sin las líneas de instrucciones en hexadecimal.

> [!TIP]
> El [tutorial de v32sim](../v32sim/README.es.md) trata el depurador a fondo, para todos los lenguajes: depuración a nivel de código fuente en C ([capítulo 7](../v32sim/07-source-level-debugging.es.md), con el juego `catch` de esta serie), scripts por lotes, entrada programada, baterías de pruebas, estadísticas por fotograma y el perfilador, y los símbolos de C ([capítulo 16](../v32sim/16-language-aids-and-traces.es.md#símbolos-de-c)).

## Contenido

- [Cómo leer este capítulo](#cómo-leer-este-capítulo)
- [Leer un diagnóstico](#leer-un-diagnóstico)
- [Los tipos de aviso](#los-tipos-de-aviso)
- [-g y los archivos de depuración](#-g-y-los-archivos-de-depuración)
- [v32sim a nivel de C](#v32sim-a-nivel-de-c)
- [Ejecuciones sin interfaz](#ejecuciones-sin-interfaz)
- [La caja de herramientas: dbg.h](#la-caja-de-herramientas-dbgh)
- [Un método](#un-método)
- [La galería de errores](#la-galería-de-errores)
- [Errores comunes](#errores-comunes)
- [Referencia rápida](#referencia-rápida)

## Cómo leer este capítulo

Lee «Leer un diagnóstico» y «Los tipos de aviso» una vez; se amortizan el primer día. Lee «-g y los archivos de depuración» y «v32sim a nivel de C» antes de necesitarlos, porque la primera vez que los necesites será cuando algo esté ardiendo. La galería es para hojearla: cada error es un archivo de `examples/ch17-debug/` que puedes compilar y romper a propósito.

El ejemplo que nos acompaña es [`catch.c`](examples/ch17-debug/catch.c): caen cosas desde arriba y tú mueves una cesta con LEFT y RIGHT. Es lo bastante pequeño para leerlo en dos minutos y tiene la forma de un juego de verdad (un array de structs, una función de actualización, una función de dibujo, `main`). Este es el fotograma 250 de una ejecución con RIGHT pulsado del fotograma 50 al 100 (`--input='RIGHT@50-100'`, `--seed=1`): cuatro gotas a distintas alturas y la cesta en el borde derecho.

![catch: cuatro caracteres o pequeños cayendo y el texto basket abajo a la derecha](images/ch17-catch.png)

Sus otros archivos:

| Archivo | Papel |
|---|---|
| [`catch.c`](examples/ch17-debug/catch.c) | el ejemplo que nos acompaña; `-D BUG=1` mete un error y `-D DEBUG=1` activa la caja de herramientas |
| [`dbg.h`](examples/ch17-debug/dbg.h), [`say.h`](examples/ch17-debug/say.h) | la caja de herramientas (capa superpuesta, `ASSERT`, avance fotograma a fotograma, medidor de ciclos) y una consola de texto minúscula para los programas con errores |
| `bug_*.c`, `trace.c` | la galería; cada uno tiene su arreglo con `-D FIXED=1` |
| `err_*.c`, `badrom.c`, `kinds.c`, `ramsize.c` | programas escritos para que el compilador se queje |

```mermaid
flowchart LR
    A["catch.c"] -->|"v32cc -g"| B["obj/catch.asm<br/>(marcadores ;@)"]
    B -->|"v32as -g"| C["obj/catch.vbin<br/>.vbin.debug .vbin.vars .vbin.sym"]
    C -->|"packrom"| D["bin/catch.v32"]
    D --> E["v32sim"]
    C -.->|"se encuentran junto al cartucho"| E
```

## Leer un diagnóstico

Todos los mensajes de v32cc tienen la misma forma:

```text
file:line:column: severity: text [-Wkind]
```

`severity` es `warning`, `error` o `fatal error`. El sufijo `[-Wkind]` solo existe en los avisos: es el nombre que pasas a `-Wno-kind` o a `--warn-error=kind`. La columna apunta al token que estaba leyendo el compilador, que a menudo es un token **después** del error real, así que mira la línea, y también la de encima.

Un **error fatal** se detiene en el acto. El clásico es el punto y coma que falta ([`err_syntax.c`](examples/ch17-debug/err_syntax.c), la línea 10 es `int lives = 3`):

```text
err_syntax.c:11:5: fatal error: expected ','
v32cc: error: compilation terminated
```

El error se informa en la línea 11, columna 5, donde empieza la sentencia siguiente: el analizador leyó `lives = 3` y después encontró una segunda palabra donde quería `,` o `;`. El arreglo está en la línea **anterior** a la que se nombra. Esa es la regla para los errores de sintaxis en todos los compiladores de C, y es lo primero que hay que probar.

Un **error** deja que el compilador siga, para que una sola ejecución te hable de varios errores. [`err_names.c`](examples/ch17-debug/err_names.c) tiene siete a propósito:

```text
err_names.c:17:10: error: no member named 'z' in struct <anonymous>
err_names.c:17:12: error: cannot assign int to struct <anonymous>
err_names.c:19:11: error: assignment to const-qualified object
err_names.c:21:5: error: 'scor' undeclared
err_names.c:21:10: error: expression is not assignable
err_names.c:22:32: error: too many arguments to function
err_names.c:23:15: error: too few arguments to function
err_names.c:24:5: warning: implicit declaration of function 'missing_function' [-Wimplicit-function]
v32cc: error: parser finished with errors
```

Dos cosas que aprender de él. Primero, **los errores posteriores pueden ser ecos de uno anterior**: `17:12` y `21:10` son consecuencia de los errores de esas mismas líneas (un miembro que no existe, un nombre que no está declarado), así que arregla el primer error de una línea y recompila antes de perseguir el segundo. Segundo, un struct sin etiqueta se llama `struct <anonymous>` en los mensajes, lo que es una razón para etiquetar los structs que te importan (`typedef struct Drop {...} Drop;`) en cuanto un mensaje de error necesite nombrarlos.

El **enlazador** tiene sus propios errores, con la posición de la llamada:

```text
err_link.c:8:6: error: undefined reference to 'update_enemies'
v32cc: error: linker finished with errors
```

[`err_link.c`](examples/ch17-debug/err_link.c) declara y llama a `update_enemies` y nunca la define: al compilador le basta una declaración, y solo el enlace, que ve todas las unidades, sabe que nada proporciona la función. Para varios archivos, mira el [capítulo 14](14-multi-file-projects.es.md).

> [!NOTE]
> Los archivos de `examples/ch17-debug/` hechos para fallar empiezan con la línea `// v32ref: expect-fail`. El Makefile del repositorio se los salta. Así es también como una prueba tuya puede decir «este archivo no debe compilar».

También hay avisos y errores que no dicen nada de C. Las **indicaciones del cartucho** tienen su propio tipo, `rom-hint` ([`badrom.c`](examples/ch17-debug/badrom.c)):

```text
badrom.c:5:2: warning: #version "2" has no '.': packrom wants major.minor ("2.0", for example) [-Wrom-hint]
badrom.c:6:2: warning: #texture file "assets/not-there.png" not found (looked in '.', '.') [-Wrom-hint]
```

El compilador avisa aquí porque `packrom` se detendría más tarde con un mensaje menos útil. Un programa cuyas globales son demasiado grandes recibe dos diagnósticos distintos. [`ramsize.c`](examples/ch17-debug/ramsize.c) declara `int table[ HUGE ]`:

```text
$ v32cc -DHUGE=4190000 ramsize.c -o obj/ramsize.asm
v32cc: warning: the globals end at word 4190001 (0x3FEF31): less than 65536 words of RAM are left for the stack [-Wram-size]
$ v32cc -DHUGE=5000000 ramsize.c -o obj/ramsize.asm
v32cc: error: the globals end at word 5000001 (0x4C4B41), past the console's 4194304 words of RAM
```

La RAM tiene 4.194.304 palabras y la pila crece hacia abajo desde arriba ([el mapa de memoria](../asmref.es.md#mapa-de-memoria-de-vircon32)). El aviso es el que hay que tomarse en serio: un programa que compila puede morir igualmente en tiempo de ejecución cuando la pila se encuentra con las globales.

## Los tipos de aviso

El [capítulo 5](05-c-on-vircon32.es.md#advertencias) muestra las opciones. Esta es la lista completa tal como la imprime `v32cc --list-warnings` para este compilador, con el programa que provoca cada uno. [`kinds.c`](examples/ch17-debug/kinds.c) es un programa que **compila** y provoca diez de ellos; se compila con `-Wall -Wimplicit-int`:

```text
kinds.c:7:2: warning: #warning remember to remove this scaffolding [-Wwarning-directive]
kinds.c:11:8: warning: extra token [-Wextra-token]
kinds.c:15:20: warning: bit-fields are stored as whole words; widths are not enforced [-Wbitfield]
kinds.c:20:1: warning: 'Pair' is a struct, union or enum tag, not a type name in C: write 'struct Pair' (accepted, as the stock compiler does) [-Wtag-as-type]
kinds.c:23:6: warning: conflicting types for 'set_pair' [-Wconflicting-types]
kinds.c:27:5: warning: void function should not return a value [-Wreturn-type]
kinds.c:32:5: warning: non-void function should return a value [-Wreturn-type]
kinds.c:40:16: warning: unknown attribute 'sparkle' ignored [-Wunknown-attribute]
kinds.c:42:1: warning: 'helper' has no return type, 'int' assumed [-Wimplicit-int]
kinds.c:35:12: warning: static function 'never_called' is defined but not used [-Wunused-function]
```

| Tipo | ¿Activo? | Qué significa y qué hacer |
|---|---|---|
| `uninitialized` | `-Wall` | una local que se lee antes de asignarla. En esta máquina una local es **lo que hubiera en la pila** (mira [la galería](#memoria-sin-inicializar)); `bug_uninit.c:27:9: warning: 'total' is used uninitialized` |
| `missing-return` | `-Wall` | una función no void que puede terminar sin `return`: quien llama recibe lo que haya en R0. Arréglalo |
| `unused-variable` | `-Wall` | una local que nunca se lee. Bórrala, o es una errata por otra variable |
| `unused-function` | `-Wall` | una función `static` a la que nadie llama |
| `tag-as-type` | `-Wall` | `Pair` en lugar de `struct Pair` sin typedef, que C++ y el compilador estándar aceptan y C no |
| `implicit-function` | sí | una llamada antes de cualquier declaración (`bug_float.c:33:43: ... implicit declaration of function 'lerp'`). Los argumentos **no se convierten**: mira [float frente a int](#float-frente-a-int). Casi siempre falta un `#include` o un prototipo. Merece la pena `--warn-error=implicit-function` |
| `return-type` | sí | `return x;` en una función `void`, o un `return;` a secas en una `int` |
| `conflicting-types` | sí | una declaración que no coincide con una anterior (otro tipo de parámetro, otro tipo de retorno) |
| `excess-initializer` | sí | más inicializadores que elementos: los sobrantes se pierden |
| `constant-range` | sí | `5000000000` no cabe en una palabra y se trunca |
| `long-long` | sí | `long long` es aquí una palabra de 32 bits; el código que necesite 64 bits no los tendrá |
| `bitfield` | sí | `unsigned flags : 3` ocupa una palabra entera y la anchura no se impone: no cuentes con que dé la vuelta |
| `extra-token` | sí | `#endif garbage` y cosas así |
| `warning-directive` | sí | una línea `#warning`, por diseño un recordatorio |
| `unknown-attribute` | sí | `__attribute__((sparkle))` no tiene efecto. Una errata en `inline`, `hot` o `cold` acaba aquí |
| `implicit-int` | no | `helper( void ) {...}` sin tipo de retorno, que se toma como `int`; `-Wimplicit-int` |
| `int-conversion` | no | un puntero guardado en un `int` o al revés; `-Wint-conversion`. En una máquina donde los dos ocupan una palabra es fácil hacerlo sin querer |
| `unused-argument` | no | un parámetro que nunca se usa |
| `stock-escape` | sí | un escape de cadena que el compilador estándar no conoce (se lee como el propio carácter); solo en el dialecto estándar |
| `ram-size` | sí | las globales dejan menos de 64K palabras para la pila, o se solapan con el montón de la biblioteca de C |
| `rom-hint` | sí | un `#version` sin punto, un archivo de `#texture` o `#sound` que no se encuentra, dos unidades con títulos distintos |
| `build-script` | sí | no se pudo escribir `Make.sh`, o existe uno que no generó v32cc (y **no** se sobrescribe: [capítulo 4](04-the-build-pipeline.es.md#la-regla-de-generated-by-v32cc)) |

> [!NOTE]
> «Sí» es el valor por defecto. `-Wall` activa **cinco** tipos que están desactivados por defecto: `unused-variable`, `unused-function`, `uninitialized`, `missing-return` y `tag-as-type`. (La lista del capítulo 5 es anterior a `tag-as-type`.) El `--help` y la página de manual del compilador compilado coinciden con los cinco. `--stock-mode` y las opciones del dialecto estándar cambian algunos de ellos, como explica el [capítulo 16](16-replacing-the-stock-compiler.es.md).

Una buena configuración de proyecto es `-Wall -Wint-conversion --warn-error=implicit-function`; los flags los recuerda el `Make.sh` que escribe v32cc la primera vez, así que cada recompilación avisa de la misma forma.

## -g y los archivos de depuración

La CPU ejecuta números. Para decir «detenido en la línea 49 de `catch.c`», una herramienta necesita una tabla de direcciones de instrucción a líneas, y los nombres y lugares de las variables. v32cc escribe **marcadores** en el ensamblador cuando añades **`-g`**, el ensamblador los convierte en archivos y v32sim los lee.

```sh
$ v32cc -g catch.c -o obj/catch.asm --rom-xml obj/catch.xml --no-build-scripts
$ v32as -c -g --map obj/catch.asm.debug obj/catch.asm -o obj/catch.vbin
```

(El `Make.sh` generado hace las dos cosas cuando a v32cc se le dio `-g`: `-g` está entre los flags que recuerda.) El **ensamblador** recibe líneas de comentario, que no cambian nada del programa: la salida de `v32cc -g` sin los marcadores es idéntica a la salida sin `-g`. Una función en `obj/catch.asm`:

```asm
__function_drop_update:
;@src catch.c:47
  push BP
  mov BP, SP
;@var drop loc=BP+2 type=ptr
;@src catch.c:49
  mov R0, [BP+2]
  mov R1, [R0+1]
  mov R2, [BP+2]
  mov R2, [R2+2]
  iadd R1, R2
  mov [R0+1], R1
```

`;@src FILE:LINE` dice que las instrucciones que siguen pertenecen a esa línea de ese archivo, `;@var NAME loc=... type=...` dice dónde vive una variable (`BP+2` es el primer argumento, `global_score` una global) y `;@scope` delimita el bloque en el que existe. La primera línea del archivo es `;@lang c`. v32cc escribe además dos archivos **junto al ensamblador**: `catch.asm.debug` (de línea de ensamblador a línea de código fuente, 107 entradas para `catch.c`, que incluye las funciones en línea de las cabeceras estándar) y `catch.asm.sym` (una línea por función y global con su posición en el código fuente).

**`-g` de v32as** es donde entran las direcciones, porque solo el ensamblador las conoce. A partir de los marcadores, escribe junto al `.vbin`:

| Archivo | Contiene | Línea de ejemplo (de la compilación de `catch.c`) |
|---|---|---|
| `catch.vbin.debug` | `ADDRESS,FILE,LINE[,FUNCTION]`, una por línea de código fuente, en orden de dirección | `0x200000F7,catch.c,49` |
| `catch.vbin.vars` | `var,FIRST,LAST,NAME,LOCATION,TYPE,-,0[,FUNCTION]` para cada variable y el rango de direcciones en el que es válida | `var,0x20000000,0x2000026B,score,@0x00000012,int,-,0` (una global en la palabra 0x12 de la RAM), `var,0x20000010,0x20000022,r,BP+2,int,-,0,make_color_rgb` (un parámetro) |
| `catch.vbin.sym` | funciones y globales con sus direcciones | `F,make_color_rgb,0x2000000E,20,.../video.h,66` |

La dirección `0x200000F7` es la que informó v32sim cuando se detuvo en `catch.c:49` en la sesión de abajo. v32sim busca los tres archivos **junto al `.vbin` del cartucho** (`obj/`) y junto al propio `.v32`; `--debug-dir=DIR` añade una carpeta en la que buscar primero y `-n` los ignora todos. Sin ellos, v32sim sigue siendo un buen depurador a nivel de ensamblador; con ellos, habla C.

> [!IMPORTANT]
> `-g` no cambia el programa, pero `-O` sí. v32opt mueve y fusiona instrucciones: los marcadores `;@src` se mueven con el código, una variable promovida a un registro se sigue a través de sus registros `;@home`, y una que ha desaparecido se muestra como `<optimized out>`. Depura la compilación sin optimizar. Antes de 20261203-dev había una trampa: con `-g`, el `Make.sh` generado pedía también un archivo de depuración del gemelo optimizado, `obj/catchOpt.asm.debug`, que v32opt no escribe, y la compilación se detenía (`v32as: cannot read 'obj/catchOpt.asm.debug'`, y después `BUILD FAILED`). Desde 20261203-dev el gemelo se ensambla solo con `-g`, porque los marcadores `;@src` que conserva v32opt bastan, y la compilación normal mantiene `--map`. Aun así, este capítulo depura la compilación sin optimizar (`NO_OPT=1 ./Make.sh`): es más rápida, y es el programa cuyas variables viven donde dice el código fuente.

El coste en tamaño es nulo: los archivos `.debug`, `.vars` y `.sym` no están en el cartucho. Un cartucho compilado con `-g` y uno sin él son el mismo programa y tienen el mismo tamaño.

## v32sim a nivel de C

`v32sim` es un simulador y un depurador en una sola herramienta. Con `-L C --source` muestra una línea de C en cada parada, gracias a los archivos de depuración de arriba. `-r` significa «ejecuta, no esperes», y un archivo de comandos (`-C`) contiene lo que escribirías a mano. `-q` (por lotes) imprime solo lo que imprimen los comandos. El cartucho se compila con información de depuración:

```sh
$ NO_OPT=1 ./Make.sh
$ v32sim -q -L C --source --fast --seed=1 --input='RIGHT@5-60' -C session.cmd bin/catch.v32
```

`--input='RIGHT@5-60'` mantiene RIGHT pulsado del fotograma 5 al 60 del cartucho, `--seed=1` hace que `rand()` se repita y `--fast` no frena la ejecución a 60 fotogramas por segundo. Los **comandos** que importan para C:

| Comando | Hace |
|---|---|
| `break FILE:LINE` (o `break LINE`, `break FUNCTION`) | se detiene en la primera instrucción de la línea; una línea sin código pasa a la siguiente que tenga |
| `continue`, `run N` | seguir; ejecutar N fotogramas |
| `step`, `next` | hasta la siguiente **línea** (en modo C); `step` entra en las llamadas y `next` las salta |
| `finish`, `until [LINE]` | ejecutar hasta que la función retorne; salir de un bucle, o ejecutar hasta una línea |
| `bt`, `up`, `down`, `frame N` | la pila de llamadas como `function (file:line)`; seleccionar un marco |
| `locals`, `print NAME`, `x NAME [COUNT]` | las variables del marco seleccionado, con sus tipos; una variable; palabras a partir de ella |
| `list [LINE]` | diez líneas de código fuente alrededor de la actual |
| `watch LOC OP VALUE [LABEL]`, `unwatch`, `watchlist` | detenerse cuando una comparación **pasa a ser** cierta: `watch score != 0 got_one` |
| `display/fmt X`, `expect LOC OP VALUE` | mostrar algo en cada parada; comprobar un valor (para scripts) |
| `screenshot FILE`, `console` | un PNG de la pantalla; la pantalla de texto como texto |

Un nombre en una ubicación es una variable del marco seleccionado o una global, y desde v32sim `20261203-dev` se puede nombrar un miembro de una variable struct con puntos: `print e.pos.y`, `x loc.pos 2`, `watch loc.hp > 20`. Lo que no se entiende es `->`, porque los archivos de depuración dicen qué es una variable, no a qué apunta un puntero: para `drop->y`, lee el puntero con `print drop`, súmale el desplazamiento en palabras del miembro (`y` es la palabra 1 de un `Drop`, mira el `type=` en `locals`) y usa `x` o `watch` sobre esa dirección. `display X` sigue al marco seleccionado, así que después de `up` muestra la `X` de quien llama.

**Sesión A: un punto de ruptura por línea, la pila, las variables.** El programa es el `catch.c` sin modificar.

```text
break catch.c:49
continue
bt
locals
next
next
list
```

```text
[break] 0x200000F7 (catch.c:49 in drop_update)
[breakpoint] triggered on 0x200000F7 (catch.c:49 in drop_update)
#0  drop_update (catch.c:49)
#1  game_update (catch.c:86)  [0x200001A6]
#2  main (catch.c:117)  [0x20000246]
#3  ?? [0x20000004]
#4  __boot (StubBios.asm:71)  [0x10000008]
drops = {0x00000000, 0x00000000, ... 0x000000C8, 0x00000000, 0x00000001, 0x00000001}    (struct:-:4{x:int@0;y:int@1;speed:int@2;active:int@3}[4], @0x00000001)
basket_x = 303    (int, @0x00000011)
score = 0    (int, @0x00000012)
missed = 0    (int, @0x00000013)
drop = 0x0000000D <drops+12>    (ptr, BP+2)
[next] catch.c:51 in drop_update:     if( drop->y < BASKET_Y )
[next] catch.c:52 in drop_update:         return 0;
     48	{
     49	    drop->y += drop->speed;
     50	
     51	    if( drop->y < BASKET_Y )
=>   52	        return 0;
```

Léelo como un mapa del programa: la parada está en `drop_update`, llamada desde la línea 86 de `game_update`, llamada desde la línea 117 de `main`; los dos últimos marcos son el arranque de la BIOS. `locals` muestra las globales (las palabras 1 a 0x13 de la RAM; las cuatro primeras palabras son la primera gota) y después el `drop` del marco, un puntero a `<drops+12>`, la cuarta gota. v32sim dice `drops+12` porque sabe que `drops` ocupa 4 palabras por elemento. Los `next` avanzaron hasta las líneas 51 y 52 con los argumentos de `drop_update` ya en su sitio.

**Sesión B: un punto de vigilancia, para encontrar quién cambia una variable.** `score` pasa de 0 a 1 cuando se atrapa una gota. Vigílala y deja que el programa se ejecute hasta que ocurra:

```text
watch score != 0 got_one
continue
bt
print score
print basket_x
```

```text
Watchpoint set: [score] != 0x00000000 (got_one)
[wpoint] triggered: got_one [score] != 0x00000000 (current: 0x00000001 vs 0x00000000)
#0  game_update (catch.c:90)
#1  main (catch.c:117)  [0x20000246]
...
score(0x00000012): 0x00000001
basket_x(0x00000011): 0x0000023A
```

El programa se detuvo **justo después** de la escritura, en `game_update` (la parada se muestra en la instrucción siguiente, la línea 90, el `if( result < 0 )` que hay después de `score++`), con la cesta en 0x23A = 570. Un punto de vigilancia es la respuesta a «¿quién escribe esto?»: sin buscar por el código fuente, sin `printf` en diez sitios. También funciona con direcciones (`watch 0x00000012 != 0`), con registros (`watch SP <= 0x20000000 low_stack`) y con puertos de E/S. Una variable vigilada hace que v32sim vaya más lento, porque la comprueba en cada instrucción.

**Sesión C: un error encontrado a partir de su síntoma.** Compila el juego con el error y la caja de herramientas, `v32cc -g -DBUG=1 -DDEBUG=1 catch.c ...`. En `drop_spawn` la velocidad es `rand() % 3`, es decir, 0, 1 o 2: una gota que recibe 0 nunca cae, y `ASSERT( drop->speed > 0 )` en `game_update` lo detecta. Sin depurador, el programa muestra la pantalla de abajo; con un punto de ruptura en `dbg_fail`, la función a la que llama la aserción, la pila dice de dónde vino.

![La pantalla roja de la aserción: ASSERT FAILED, catch.c, 85, drop->speed > 0](images/ch17-assert.png)

```text
break dbg_fail
continue
bt
up
print drop
x drops
```

```text
[breakpoint] triggered on 0x200002C3 (dbg.h:40 in dbg_fail)
#0  dbg_fail (dbg.h:40)
#1  game_update (catch.c:85)  [0x20000489]
#2  main (catch.c:117)  [0x20000530]
...
#1  game_update (catch.c:85)  [0x20000489]
85	        ASSERT( drop->speed > 0 );
drop(0x003FFFE8): 0x00000010
drops(0x00000004): 0x00000000
...
0x00000010: 0x000000C8
0x00000011: 0x00000000
0x00000012: 0x00000000
0x00000013: 0x00000001
```

`drop` es la dirección 0x10, el cuarto `Drop`, en las palabras 0x10 a 0x13, y sus cuatro palabras son `x = 200`, `y = 0`, `speed = 0` y `active = 1`. Una gota activa con velocidad cero: el error está en el código que asigna `speed`, que es `drop_spawn` y nada más (es la única función que pone `active = 1`). Eso costó tres comandos. El arreglo es el `1 +` de la línea correcta.

**Desbordamiento de pila, en el depurador y en la pantalla.** `bug_stack.c` se llama a sí mismo indefinidamente (abajo). El error de la CPU se entrega a la BIOS, que lo dibuja. Con la BIOS incluida en v32sim, la pantalla de error es texto, así que `--console` la imprime al terminar la ejecución; la «fault address» es la **dirección de la instrucción que falló**, y el archivo `.vbin.debug` la convierte en una línea:

```text
ERROR: STACK OVERFLOW
Program pushed too many values in the stack
and available RAM memory was exhausted.
Fault address       0x200002AF
...
V32ERR 0x00000004 0x200002AF 0x55C00000 0x200002AF
```

```text
$ grep 0x200002AF obj/bug_stack.vbin.debug
0x200002AF,bug_stack.c,12,sum_to
```

La línea 12 de `bug_stack.c` es la apertura de `sum_to`. **Todo error de CPU te da esta dirección**, y la búsqueda de una línea es lo que prometía el [capítulo 5](05-c-on-vircon32.es.md#cuando-la-cpu-te-detiene).

> [!TIP]
> No todo en v32sim es para C. `--heap` informa de un montón que crece, pero solo para cartuchos de **v32lua** (lee las variables del montón del runtime de Lua). Para un programa en C, recorre tú mismo la lista del asignador, como hace `bug_heap.c` (abajo), o usa `x`/`--dump` sobre las variables del asignador.

## Ejecuciones sin interfaz

v32sim no necesita ventana: `-r --fast` ejecuta el cartucho tan deprisa como permita el ordenador, `--max-frames=N` lo detiene, y todo lo que miraría una persona se puede pedir como archivo o como texto. En este capítulo se usan todas estas opciones.

| Quieres | Opción |
|---|---|
| una imagen del fotograma 100 | `--screenshot-at=100 --screenshot-file=/tmp/x/shot-%d.png`. Los fotogramas son los **del cartucho** (el 0 es el primero que ejecuta) |
| botones programados | `--input='A@50-52,RIGHT@100-160'` (`--input2=` para el puerto 1) |
| el texto de la pantalla | `--console` imprime la pantalla de texto de 64x18 al terminar la ejecución (lo que dibujó `print_at` con la fuente de la BIOS, y las pantallas de error) |
| palabras de la RAM | `--dump=N@ADDR` imprime N palabras desde una dirección o desde una variable (`--dump=3@basket_x` imprimió `570`, `0`, `1`: `basket_x`, `score`, `missed`) |
| en qué se va el tiempo | `--profile-by=function --profile-top=5` |
| ejecuciones reproducibles | `--seed=N`, `--fixed-clock` |

Por ejemplo, las funciones que más tiempo consumen en una ejecución de `catch.c` de 300 fotogramas:

```text
$ v32sim -r --fast --seed=1 --max-frames=300 --profile-by=function --profile-top=5 bin/catch.v32
# 409144 instructions executed; hottest functions:
      152874  37.4%     39 addresses  print_at  (from 0x20000057)
       52630  12.9%     10 addresses  draw_region_at  (from 0x2000004A)
       44729  10.9%     80 addresses  game_update  (from 0x20000130)
       44560  10.9%     65 addresses  game_draw  (from 0x200001CE)
       36841   9.0%      7 addresses  select_region  (from 0x20000030)
```

Dibujar texto es **más de un tercio del trabajo**, un resultado que no te habría dado una suposición (y lo primero que hay que mirar cuando un juego con mucho texto va lento; el [capítulo 18](18-advanced-features.es.md) mide lo que da ese tipo de cambio). Una instrucción es un ciclo ([asmref](../asmref.es.md#cómo-se-ejecuta-un-fotograma)), así que estas cuentas son también las cuentas de ciclos de la ejecución. El propio medidor de la compilación de depuración (sección siguiente) marca 6.729 ciclos por fotograma, el 2% de los 250.000.

Una **ejecución que imprime** es también una prueba. `--batch` lee comandos de la entrada estándar, `expect LOC OP VALUE` falla con código de salida 1 y `--expect-reach LABEL` dice a qué código debe llegar la ejecución; juntos convierten una sesión grabada en una prueba de regresión. Los detalles están en el README de v32sim («Running Unattended»).

## La caja de herramientas: dbg.h

Hay cosas para las que no quieres un depurador: un número que quieres ver en cada fotograma, una comprobación que detenga el juego en cuanto los datos estén mal, una pausa. [`dbg.h`](examples/ch17-debug/dbg.h) es una cabecera de 100 líneas que hace todo eso y que se compila a **nada** salvo que pases `-DDEBUG=1`, así que la compilación final usa el mismo código fuente:

| Macro | Hace | Coste en la compilación final |
|---|---|---|
| `DBG_BEGIN()` | lo primero del fotograma: L pausa, R avanza **un fotograma** mientras está en pausa, L reanuda | ninguno |
| `DBG_INT( x )` | añade una línea amarilla `x: value` a una capa superpuesta (el nombre se forma con `#x`) | ninguno |
| `DBG_END()` | lo último antes de `end_frame()`: dibuja la capa superpuesta y el medidor de ciclos (`cycles last frame`, `percent of budget`) | ninguno |
| `ASSERT( c )` | si `c` es falso, se detiene para siempre en una pantalla roja con el archivo, la línea y la condición | ninguno |

`catch.c` las usa en unas pocas líneas (`DBG_BEGIN()` al principio del bucle, tres `DBG_INT`, `DBG_END()`, un `ASSERT`). Esta es la pantalla de la compilación con `-DDEBUG=1`, pausada con L en el fotograma 20 del cartucho (`--input='L@20-21'`) y capturada en el fotograma 30:

![catch con la capa superpuesta: score 0, missed 0, basket_x 285, cycles last frame 6729, percent of budget 2 y PAUSED en rojo](images/ch17-overlay.png)

La macro `ASSERT` es la lección:

```c
#define ASSERT( c )    do { if( !( c ) ) dbg_fail( __FILE__, __LINE__, #c ); } while( 0 )
```

`__FILE__` y `__LINE__` son el lugar del **uso**, y `#c` es el texto de la condición: por eso la pantalla roja puede decir `drop->speed > 0`. `do { ... } while( 0 )` hace que la macro sea una sola sentencia, así que `if( x ) ASSERT( y ); else ...` sigue significando lo que dice. Y `dbg_fail` hace un bucle sobre `end_frame()` en lugar de detenerse: la pantalla se mantiene y el cartucho conserva su ritmo de fotogramas, así que una captura, o la ventana de un emulador, muestra el mensaje. El avance fotograma a fotograma está hecho de los mismos ingredientes: `end_frame()` en un bucle mientras está en pausa muestra la última imagen, y R sale del bucle durante un fotograma.

Medidor de ciclos: `get_cycle_counter()` ([capítulo 6](06-game-loop-and-timing.es.md#medir-con-el-contador-de-ciclos)) leído en `DBG_END` son los ciclos que ha usado el fotograma hasta ese momento, y se muestra en el fotograma **siguiente**, porque dibujar la capa superpuesta también gasta ciclos.

## Un método

La mayor parte de la depuración no tiene nada de ingenioso. Son los mismos cuatro movimientos, en el orden que menos cuesta:

```mermaid
flowchart TD
    A["Ver el síntoma"] --> B["Reducir: el programa más pequeño que lo muestra"]
    B --> C["Mirar: imprimirlo, o detenerse y leerlo"]
    C --> D{"¿Conoces el primer valor incorrecto?"}
    D -->|"no"| E["Bisecar: aserción, o vigilar la variable"]
    E --> C
    D -->|"sí"| F["Arreglar una cosa, recompilar, comprobar que el síntoma ha desaparecido"]
```

1. **Reduce.** Recorta mientras siga fallando: los programas de la galería de errores son el resultado de hacer eso, de treinta a ochenta líneas cada uno. Un programa más pequeño se recompila antes, tiene menos sospechosos y es algo que puedes publicar en una incidencia. A menudo el propio acto de reducir encuentra el error.
2. **Imprime en la terminal de texto.** Con `--hosted`, el `printf` de la biblioteca de C escribe en una terminal de texto de 80x24 ([capítulo 15](15-the-c-library.es.md#qué-hace---hosted)): [`trace.c`](examples/ch17-debug/trace.c) llama una vez a `v32_stdio_terminal()` y después imprime una línea por cada fotograma de un bucle.

   ![La terminal de texto: diez líneas "frame N: speed S" y "speed_after( 10 ) = 19", y después "[Press START]"](images/ch17-trace.png)

   Los números responden a una pregunta con solo leerlos: aquí la velocidad crece en `1 + i / 4`, una división entera (que vale 0 para `i < 4`), y la curva se dobla en el fotograma 4 donde no lo esperabas. Sin `--hosted`, el `say.h` de este capítulo (un búfer de líneas de 64x18 dibujado con `print_at`) o la capa superpuesta de `dbg.h` hacen el mismo trabajo en el entorno estándar.
3. **Haz aserciones, con parada.** Un `ASSERT` afirma lo que crees, donde lo crees. El primero que salta está más cerca del error que el síntoma. Ponlos a la entrada de las funciones que reciben punteros e índices.
4. **Avanza fotograma a fotograma.** Pausa en el momento del síntoma (`DBG_BEGIN` con L, o un punto de ruptura de v32sim) y avanza de uno en uno (R, o `run 1`), con `DBG_INT` sobre las variables sospechosas. Un error que «pasa en algún momento» se convierte en un error que pasa en el fotograma 212.
5. **Vigila una variable.** Cuando el valor incorrecto está ahí y no sabes quién lo puso: `watch x != 0`, la sesión B de arriba.

Añade un hábito: **recompila con la misma entrada**. `--seed=N` y `--input=` hacen que una ejecución se repita, lo que convierte «se colgó una vez» en una prueba.

## La galería de errores

Los programas de abajo son los errores que invita a cometer una máquina de palabras. Cada uno es un programa completo de `examples/ch17-debug/` con su arreglo en `-D FIXED=1`; cada uno se compiló, se ejecutó en v32sim y se leyó su pantalla. Los números que se muestran son la salida real del programa, salvo que una frase diga que se dedujeron del ensamblador.

### NULL vale -1, y la memoria sin asignar vale 0

![bug_null: (int)NULL: -1; target is set: reading it is not safe; target as number: 0](images/ch17-null.png)

`bug_null.c` tiene una global `Target* target;` a la que nada asigna valor. La RAM empieza a cero y `NULL` vale **-1**, así que `target` vale **0, una dirección válida**, y `if( target )` es cierto: el programa dice «target is set». En una máquina donde NULL vale 0 esta comprobación sería falsa y el error no existiría. El arreglo es la declaración `Target* target = NULL;`, que hace que la comprobación signifique lo que dice. Con `-D CRASH=1`, la versión arreglada lee `target->x` a través del NULL real, **-1**, y se detiene en la pantalla de lectura de memoria no válida de la BIOS (`Fault address 0x20000323` en v32sim, que el archivo `.vbin.debug` asocia a `bug_null.c`, línea 36, `target->x`), mientras que la versión con el error lee la palabra 0 y sigue adelante con basura. Lee el [capítulo 5](05-c-on-vircon32.es.md#null-y-los-punteros).

### Memoria sin inicializar

![bug_uninit: sum_to( 4 ), want 10: 111; first_of_three(), want 0: 203; clamp_or_not( -5 ), want 0: 301](images/ch17-uninit.png)

Tres funciones leen lo que nunca escribieron: una local `total`, un elemento de un array local y una variable que debería haber asignado una rama que se salta. Los resultados (111, 203 y 301) no son aleatorios: son **restos de llamadas anteriores** en las mismas palabras de la pila. `scribble( 100 )` guarda 101, 102 y 103 en sus tres locales y retorna; `sum_to` reutiliza después las mismas palabras, así que `total` empieza valiendo 101 (la primera local de `scribble`) y el bucle suma 10: 111. `first_of_three()` lee la palabra que era la tercera local de `scribble( 200 )`, 203, y `clamp_or_not( -5 )` se salta su asignación y devuelve lo que era la primera local de `scribble( 300 )`, 301. Esa es la naturaleza de este error: es reproducible en una consola y está mal de una forma que depende de lo que se ejecutó antes, así que añadir un `printf` puede cambiar el síntoma. `-Wall` encuentra el primero (`bug_uninit.c:27:9: warning: 'total' is used uninitialized [-Wuninitialized]`) y no los otros dos: **`-Wall` no sustituye a inicializar**. Dale a cada local un valor donde la declares.

### Un elemento de más

![bug_offbyone: lives before 3; addresses of slots 0x482, slots+4 0x486, lives 0x486; lives after 104](images/ch17-offbyone.png)

A `slots[ 4 ]` le sigue en la RAM `lives`: el programa imprime las direcciones, y `slots + 4` y `&lives` son la misma palabra, 0x486. Un bucle `for( i = 0; i <= 4; i++ ) slots[ i ] = 100 + i;` escribe cinco palabras, y la quinta, `slots[ 4 ]`, **es** `lives`: pasó de 3 a 104. No hay comprobación de límites y la palabra de más es alguna otra variable, normalmente una global de la línea siguiente, así que el síntoma aparece lejos de la causa. Un punto de vigilancia sobre `lives` (`watch lives != 3`) se detiene en la escritura y `bt` muestra el bucle. El arreglo es `<`. Un hábito útil: dimensiona los bucles con `sizeof( array ) / sizeof( array[ 0 ] )` o con una constante `COUNT` que se use tanto en la declaración como en el bucle.

### Con signo frente a sin signo, y los desplazamientos

![bug_signed: -8 >> 1 (int) -4; (unsigned) 2147483644; -7 / 2 -3; -7 % 4 -3; 1 << 31 -2147483648; -1 < 1u 0; passes of the countdown 9](images/ch17-signed.png)

La pantalla es la lección. `-8 >> 1` vale -4 para un `int`: la CPU solo tiene un desplazamiento a la derecha **lógico**, v32cc construye el aritmético con seis instrucciones, y para un `unsigned` el desplazamiento lógico es exactamente lo correcto, que es 2147483644. `/` y `%` **redondean hacia cero**: `-7 / 2` vale -3 y `-7 % 4` vale -3, y no -4 y 1. `1 << 31` es el bit de signo, o sea, un número negativo. La comparación de un `int` negativo con un `unsigned` es **falsa**, porque se hace sin signo. En realidad la comparación es `-7 < 1u` (la etiqueta dice -1): cualquier número negativo es mayor que 1 como unsigned. La última línea es una cuenta atrás `for( unsigned i = 3; i >= 0; i-- )`: `i >= 0` siempre es cierto para un `unsigned`, así que después de 3, 2, 1 y 0 el contador da la vuelta a 4294967295 y el bucle sigue; el programa lo detiene con una `guard` en la novena pasada, y el arreglo (una `i` con signo) se detendría en la cuarta. `-DFIXED=1` usa una `i` con signo. La regla: **un índice que baja hasta cero lleva signo**.

### Float frente a int

![bug_float: 1 / 2: 0; (int)-1.5: -1; floor( -1.5 ): -2; lerp( 0, 10, 0.25 ): 2 donde lo correcto es 2.5](images/ch17-float.png)

Tres despistes en una pantalla. `float half = numerator / denominator;` divide primero los enteros, así que da **0**; el float de la izquierda solo lo recibe (arreglo: `(float)numerator / denominator`). `(int)-1.5` vale **-1**, hacia cero, mientras que `floor( -1.5 )` vale -2: mira cuál quieres. El tercero es el que detectó el compilador: `lerp( 0, 10, 0.25 )` se llama antes de que se declare `lerp`, así que `bug_float.c:33:43: warning: implicit declaration of function 'lerp' [-Wimplicit-function]`. Sin prototipo, el compilador no sabe que los parámetros son floats, así que pasa las palabras enteras 0 y 10 **tal cual** (el código generado es `mov R0, 10` para el segundo argumento, donde un float 10.0 es la palabra `0x41200000`), y el tercero es el float 0.25. Lo que `lerp` hace con eso es una **respuesta casi correcta por la razón equivocada**. Las palabras 0 y 10, leídas como floats, son 0.0 y un número desnormalizado cuyo patrón de bits es 10, y en una unidad de coma flotante la aritmética con desnormalizados es lineal en esos patrones de bits, así que `from + (to - from) * t` da una palabra que es el *entero* que habría dado la suma. Después la llamada trata la palabra devuelta como un `int` (la declaración implícita dice `int lerp()`) y la convierte con `cif`, que transforma ese entero en el float que ves. Así que `lerp( 0, 10, 0.5 )` muestra casualmente 5, que es correcto y esconde el error; con `t = 0.25` la pantalla muestra **2** donde lo correcto es 2.5 (el producto 2.5 no tiene fracción que conservar en un patrón de bits), y la compilación arreglada muestra 2.5. El error es invisible justo cuando la respuesta resulta ser un número entero, que es el peor tipo. El arreglo es un prototipo (está bajo `FIXED`), y la regla es **no ignorar nunca el aviso**.

### El `end_frame()` olvidado y el fotograma demasiado largo

Dos errores de fotograma, ambos tratados donde se explica el fotograma ([capítulo 6](06-game-loop-and-timing.es.md#qué-aspecto-tiene-pasarse-del-presupuesto)): un bucle sin `end_frame()` nunca deja que la consola presente un fotograma, y un fotograma que necesita más de 250.000 ciclos invade el siguiente. Para el segundo, la herramienta es el medidor de ciclos de `dbg.h`: un `percent of budget` por encima de 100 significa un fotograma que se pasó. Pon el medidor en el juego desde el principio y vigílalo mientras añades cosas.

### Profundidad de pila

![bug_stack: sum_to( 10 ): 55; press A to call sum_to( -1 )](images/ch17-stack.png)

`sum_to( n )` se detiene en `n == 0`: llamada con 10 da 55 y la pantalla espera. Pulsa A y llama a `sum_to( -1 )`, que nunca llega a 0. Cada llamada cuesta un marco de unas pocas palabras, y cuando SP fuera a bajar de la palabra 0 la CPU lanza un **StackOverflow**, que es la pantalla de error que se muestra en la sesión «Desbordamiento de pila» de arriba, en la línea 12. La pila no se detiene antes: en su descenso atraviesa el montón y las globales, así que el programa puede quedar corrompido mucho antes del error. El arreglo es `n <= 0`; la lección es que una recursión necesita una salida a la que llegue **cualquier** entrada. La primera ejecución con el botón A pulsado (`--input='A@50-52'`) termina en la pantalla de error del desbordamiento de pila.

### El montón

![bug_heap: levels loaded: 20, heap blocks: 21, free words in heap: 97068, the last malloc returned NULL](images/ch17-heap.png)

`load_level()` reserva un nivel de 100.000 palabras cada vez que se pulsa A y nunca libera el anterior. El montón de la biblioteca es una lista de bloques; `bug_heap.c` tiene dos funciones auxiliares que la recorren (`heap_blocks()`, `heap_free_words()`) para que la pantalla pueda contarlo. Tras pulsar A 30 veces, hay **20** niveles cargados (20 bloques más un bloque libre al final), quedan libres 97.068 palabras y el último `malloc` devolvió **NULL**. La memoria libre que queda no basta, porque un bloque es contiguo. Con `-DFIXED=1` libera antes el nivel anterior, y las mismas 30 pulsaciones terminan con 30 niveles cargados, 2 bloques en el montón y 1.997.144 palabras libres (captura de esa ejecución: [`images/ch17-heap-fixed.png`](images/ch17-heap-fixed.png)). El comportamiento del montón, `free` y las arenas están en el [capítulo 15](15-the-c-library.es.md#malloc-en-esta-máquina) y en [las arenas](15-the-c-library.es.md#arenas-v32arenah): un juego que conoce su nivel más grande debería reservar una sola vez.

## Errores comunes

- **Depurar la compilación optimizada.** Las variables viven en registros y las líneas se fusionan. Compila el cartucho de depuración sin optimizar (`NO_OPT=1 ./Make.sh`) y compáralo con el gemelo solo para el rendimiento.
- **`print` en un bucle de 60 fotogramas por segundo.** Una línea impresa en cada fotograma es ilegible, y una pantalla llena de texto con `print_at` cuesta un tercio del fotograma. Imprime cuando algo cambie, o una vez cada 30 fotogramas.
- **Fiarse de un `-Wall` que no dice nada.** No ve elementos de array sin inicializar ni una rama que se salta.
- **Leer al pie de la letra la columna de un error.** Señala dónde estaba el analizador, no dónde te equivocaste.
- **Corregir primero el segundo error.** Corrige el primero, vuelve a compilar y mira de nuevo.
- **Dejar `ASSERT` en la compilación final.** `dbg.h` no genera nada sin `-DDEBUG=1`; esa es la idea. Una comprobación que deba quedarse es un `if` con una reacción visible.
- **Vigilar una variable y olvidarse de dejar de vigilarla.** v32sim comprueba cada instrucción mientras exista un punto de vigilancia.
- **Esperar una captura de pantalla del arranque de la BIOS.** Las capturas cuentan fotogramas del **cartucho**: el fotograma 0 es el primero que ejecuta el cartucho.

## Referencia rápida

| Tarea | Comando |
|---|---|
| ver todos los tipos de aviso | `v32cc --list-warnings` |
| avisos estándar | `-Wall -Wint-conversion --warn-error=implicit-function` |
| compilación de depuración | `v32cc -g prog.c -o obj/prog.asm --rom-xml obj/prog.xml` y luego `NO_OPT=1 ./Make.sh` |
| detenerse en una línea | `v32sim -L C --source -b prog.c:49 bin/prog.v32` o `break prog.c:49` en un archivo de comandos |
| quién lo escribe | `watch score != 0 name` |
| qué hay en pantalla, como texto | `--console` |
| una imagen | `--screenshot-at=100 --screenshot-file=x-%d.png` |
| la línea de un error de CPU | `grep 0xADDRESS obj/prog.vbin.debug` |
| palabras de la RAM | `--dump=N@NAME` |
| funciones más calientes | `--profile-by=function --profile-top=5` |
| caja de herramientas | `-DDEBUG=1` con `dbg.h` |

Las herramientas: el README de v32sim y `docs/USAGE.md` (el lenguaje de comandos del depurador, la depuración a nivel de código fuente y los scripts). La vista a nivel de ensamblador, los registros y los códigos de error de la CPU están en [la referencia del ensamblador](../asmref.es.md#códigos-de-error-de-la-cpu).

---

← [16. Sustituir el compilador estándar](16-replacing-the-stock-compiler.es.md) · [Índice](README.es.md) · [18. Optimización y funciones avanzadas](18-advanced-features.es.md) →
