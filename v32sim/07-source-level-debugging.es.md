[English](07-source-level-debugging.md) | **Español** | [Français](07-source-level-debugging.fr.md)

# 7. Depuración a nivel de código fuente

Hasta ahora, cada parada ha sido una instrucción: `[2000003D] MOV R0, 0x00000000`, con una línea de código fuente al lado cuando la pedías. Esa es la vista adecuada para el ensamblador. En un programa escrito en C, C++ o Lua, las instrucciones de máquina son cosa del compilador, y lo que quieres es detenerte en **líneas**, avanzar **por líneas**, ver las **llamadas** que te han traído hasta donde estás y leer las **variables** por su nombre. v32sim hace todo eso cuando el programa se compiló con información de depuración. Este capítulo muestra cómo, con un pequeño juego en C, y qué cambia para el ensamblador.

Necesitas v32cc (y v32as y `packrom`) para construir el ejemplo. El [capítulo 17](../v32cc/17-debugging.es.md) de la serie de v32cc usa el mismo juego desde el lado de C. Este capítulo trata del lado del depurador: qué hace exactamente cada orden, y por qué.

## Contenido

- [Quién escribe la información de depuración](#quién-escribe-la-información-de-depuración)
- [El programa: catch](#el-programa-catch)
- [Pasos de instrucción y pasos de línea](#pasos-de-instrucción-y-pasos-de-línea)
- [next, línea a línea](#next-línea-a-línea)
- [Salir de un bucle: until](#salir-de-un-bucle-until)
- [La pila: bt, up, down, frame](#la-pila-bt-up-down-frame)
- [Variables: locals, print, x](#variables-locals-print-x)
- [Punteros](#punteros)
- [Salir de una función: finish](#salir-de-una-función-finish)
- [Dentro de la biblioteca](#dentro-de-la-biblioteca)
- [Ensamblador en un modo de código fuente](#ensamblador-en-un-modo-de-código-fuente)
- [Código optimizado](#código-optimizado)
- [Resumen](#resumen)

## Quién escribe la información de depuración

Solo el ensamblador conoce la dirección de cada instrucción, así que los archivos de depuración siempre vienen del **ensamblador** (v32as con `-g`, o el `assemble -g` oficial). La parte del compilador es dejar **marcadores** en el ensamblador que escribe: líneas de comentario como `;@src catch.c:49` que dicen de qué línea de código fuente proceden las instrucciones siguientes, y líneas `;@var` que dicen dónde vive cada variable. El ensamblador las convierte en archivos junto al `.vbin`:

```mermaid
flowchart LR
    C["catch.c"] -->|"v32cc -g"| A["catch.asm<br/>marcadores ;@src ;@var"]
    L["game.lua"] -->|"v32lua -g"| A
    X["game.cpp"] -->|"v32c++ -g --compiler=v32cc"| A
    A -->|"v32as -g"| F[".vbin.debug  líneas<br/>.vbin.vars  variables<br/>.vbin.sym  etiquetas"]
    F --> S["v32sim"]
```

| Archivo | Contiene | Sirve para |
|---|---|---|
| `NAME.vbin.debug` | una línea por instrucción: dirección, archivo, línea, función | líneas, `break FILE:LINE`, `step` y `next` por líneas, `bt` |
| `NAME.vbin.vars` | cada variable: dónde es válida, dónde vive (una dirección de RAM o `BP+N`), su tipo | `locals`, y los nombres de C en `print`, `x`, `watch`, `display` |
| `NAME.vbin.sym` | cada etiqueta con su dirección y su tamaño | etiquetas en `print`, `x`, `break` |
| `NAME.asm.sym`, `NAME.asm.debug` | los archivos de símbolos y de líneas propios de v32cc | las globales de C; la tabla de líneas de la salida del compilador ensamblada sin marcadores |

v32sim los encuentra por sí solo junto al cartucho, en su carpeta `obj/` o `../obj/`, o en `obj/` o en la carpeta actual ([capítulo 1](01-introduction.es.md#dónde-se-sitúa-v32sim-en-la-cadena-de-herramientas)). `--debug-dir=DIR` añade una carpeta en la que buscar primero, y `-n` hace que v32sim los ignore todos. Los archivos no forman parte del cartucho: una compilación con `-g` ejecuta exactamente el mismo programa, con el mismo tamaño.

## El programa: catch

[`examples/catch/catch.c`](examples/catch/catch.c) es el juego del capítulo 17 de la serie de v32cc, copiado aquí: caen gotas y una cesta las recoge. Lo que importa aquí son cuatro `Drop`, unas cuantas globales y tres funciones:

```c
typedef struct
{
    int x;
    int y;
    int speed;          // píxeles por fotograma
    int active;         // 1 mientras está cayendo
} Drop;

Drop drops[ DROP_COUNT ];
int  basket_x = 285;
int  score = 0;
int  missed = 0;

int drop_update( Drop* drop )            // línea 47
{
    drop->y += drop->speed;              // línea 49
    ...
void game_update( void )                 // línea 63
{
    ...
    for( int i = 0; i < DROP_COUNT; i++ )                // línea 73
    {
        Drop* drop = &drops[ i ];
        if( !drop->active )
        {
            if( rand() % 30 == 0 )                       // línea 79
                drop_spawn( drop );
            continue;                                    // línea 82
        }
        ASSERT( drop->speed > 0 );
        int result = drop_update( drop );                // línea 86
        ...
```

Constrúyelo con `-g` y sin el gemelo optimizado (`NO_OPT=1`; consulta [Código optimizado](#código-optimizado) para saber por qué):

```sh
$ cd examples/catch
$ v32cc -g catch.c -o obj/catch.asm --rom-xml obj/catch.xml
$ NO_OPT=1 ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ head -n 3 obj/catch.vbin.vars
var,0x20000000,0x2000026B,drops,@0x00000001,struct:-:4{x:int@0;y:int@1;speed:int@2;active:int@3}[4],-,0
var,0x20000000,0x2000026B,basket_x,@0x00000011,int,-,0
var,0x20000000,0x2000026B,score,@0x00000012,int,-,0
```

Las primeras líneas de `.vars` son las globales, válidas en todo el programa: `drops` en la dirección de RAM 1, con su tipo detallado, `basket_x` en `0x11` y `score` en `0x12`.

El juego usa `rand()`, así que todas las sesiones se arrancan con `--seed=1` para que las gotas caigan siempre igual (el capítulo 9 trata de las ejecuciones reproducibles). Las sesiones de [`examples/catch/sessions/`](examples/catch/sessions/) se ejecutan con `-q`, el modo por lotes del capítulo 9. Eso omite los prompts y las líneas de instrucción en hexadecimal y muestra solo las paradas y lo que imprimen las órdenes, que es lo que conviene a un lenguaje con líneas. Por eso este capítulo muestra primero las órdenes de cada sesión y después su salida.

## Pasos de instrucción y pasos de línea

En su modo por defecto, `asm`, v32sim avanza por instrucciones sea cual sea el lenguaje. Los **modos de código fuente** hacen que `step` y `next` avancen por líneas. `set mode = C` (o `lua`, o `src` para cualquier lenguaje) cambia de modo dentro de una sesión, y `-L C` lo hace desde el principio. [`sessions/modes.cmd`](examples/catch/sessions/modes.cmd), ejecutado de forma interactiva como `v32sim --seed=1 bin/catch.v32 < sessions/modes.cmd`:

```text
v32sim> break drop_update
v32sim> continue
[breakpoint] triggered on 0x200000F5 (catch.c:47 in drop_update)
[200000F5] 55 C0 00 00 PUSH  R14
v32sim> set source=true
  C catch.c:47: int drop_update( Drop* drop )
[200000F5] 55 C0 00 00 PUSH  R14
v32sim> step
[200000F6] 4D DE 40 00 MOV   R14,             R15
v32sim> set mode = C
v32sim> step
[step] catch.c:49 in drop_update:     drop->y += drop->speed;
[200000F7] 4E 1D 00 00 MOV   R0,              [R14+2]
[200000F8] 00 00 00 02
v32sim> step
[step] catch.c:51 in drop_update:     if( drop->y < BASKET_Y )
[20000103] 4E 1D 00 00 MOV   R0,              [R14+2]
[20000104] 00 00 00 02
v32sim> step
[step] catch.c:52 in drop_update:         return 0;
v32sim>
[step] catch.c:60 in drop_update: }
```

`break drop_update` se detuvo en la primera instrucción de la función, `push R14`: R14 es BP, y esto es el comienzo del **prólogo** de la función, que prepara su marco. El primer `step`, en modo `asm`, ejecutó esa única instrucción. Después de `set mode = C`, cada `step` ejecutó una línea entera, con todas las instrucciones que hicieran falta, e imprimió `[step] FILE:LINE in FUNCTION: TEXT`. La línea vacía repitió el `step`, como en el capítulo 3. `set source=true` imprimió la línea de C encima de la línea de instrucción (en un modo de código fuente, la línea `[step]` ya la muestra). Aquí se omiten las líneas de instrucción que v32sim repite tras `set`.

Usa el modo `asm` para el ensamblador, y para ver en qué se convirtió una línea de C. Usa un modo de código fuente para todo lo demás.

## next, línea a línea

`next` en un modo de código fuente ejecuta hasta la siguiente línea **de esta función**, ejecutando hasta el final cualquier llamada que haya por el camino. [`sessions/lines.cmd`](examples/catch/sessions/lines.cmd), con `-L C`:

```text
tbreak game_update
continue
next
...                     (eleven nexts)
print/d i
```

```text
[tbreak] triggered on 0x20000130 (catch.c:63 in game_update)
[next] catch.c:65 in game_update:     select_gamepad( 0 );
[next] catch.c:66 in game_update:     basket_x += BASKET_STEP * ( gamepad_right() > 0 ) - BASKET_STEP * ( gamepad_left() > 0 );
[next] catch.c:68 in game_update:     if( basket_x < 0 )
[next] catch.c:70 in game_update:     if( basket_x > screen_width - BASKET_WIDTH )
[next] catch.c:73 in game_update:     for( int i = 0; i < DROP_COUNT; i++ )
[next] catch.c:75 in game_update:         Drop* drop = &drops[ i ];
[next] catch.c:77 in game_update:         if( !drop->active )
[next] catch.c:79 in game_update:             if( rand() % 30 == 0 )
[next] catch.c:82 in game_update:             continue;
[next] catch.c:75 in game_update:         Drop* drop = &drops[ i ];
[next] catch.c:77 in game_update:         if( !drop->active )
i(0x003FFFEB)/d: 1
```

Léelo como una traza del camino del programa. Se saltaron las líneas 69 y 71: la cesta está dentro de la pantalla, así que no se entró en ninguno de los dos `if`. La línea 66 llamó a tres funciones y la línea 79 llamó a `rand()`, y `next` ejecutó cada llamada hasta su final. La primera gota no está activa y `rand() % 30` no dio 0, así que el bucle siguió con `continue` (línea 82) y volvió a la línea 75 para la segunda gota, `i` = 1.

Cómo sabe `next` que una llamada ha terminado: anota el puntero de pila en el `call` y espera a una instrucción de esta función con el puntero de pila de vuelta en ese valor. Así funciona con la recursión, donde la misma función es a la vez la que llama y la llamada, y no depende de los marcos.

## Salir de un bucle: until

Recorrer un bucle cuatro veces para dejarlo atrás es tedioso. **`until`** es un `next` que solo se detiene en una línea **posterior** a la actual. Un salto de vuelta al principio del bucle no cuenta, así que `until` en la última línea del cuerpo de un bucle ejecuta las pasadas que quedan y se detiene después del bucle. [`sessions/loop.cmd`](examples/catch/sessions/loop.cmd):

```text
tbreak catch.c:82
continue
print/d i
list
until
until
```

```text
[tbreak] 0x2000019D (catch.c:82 in game_update)
[tbreak] triggered on 0x2000019D (catch.c:82 in game_update)
i(0x003FFFEB)/d: 0
     78	        {
     79	            if( rand() % 30 == 0 )
     80	                drop_spawn( drop );
     81	
=>   82	            continue;
     83	        }
     84	
     85	        ASSERT( drop->speed > 0 );
     86	        int result = drop_update( drop );
     87	
[until] catch.c:93 in game_update: }
[until] catch.c:118 in main:         game_draw();
```

Con `i` = 0, en la línea 82, `until` ejecutó las pasadas de las gotas 0 a 3 y se detuvo en la línea 93, el final de `game_update`. Un segundo `until` salió de la función y se detuvo en `main`, en la línea que sigue a la llamada. `until` se detiene cuando la función retorna, igual que `next`.

`list` muestra diez líneas alrededor de la actual, con `=>` en la línea actual. Otro `list` muestra las diez siguientes, y `list LINE`, `list FILE:LINE` y `list FUNCTION` muestran otros sitios. `until FILE:LINE` (o `until LINE`) ejecuta hasta esa línea, o hasta que la función retorne, lo que ocurra antes: "ejecuta hasta aquí", sin poner un punto de ruptura.

## La pila: bt, up, down, frame

Un número de línea dice dónde está el programa. La **pila** dice cómo ha llegado hasta ahí. [`sessions/frames.cmd`](examples/catch/sessions/frames.cmd) se detiene en `drop_update` para una gota activa:

```text
break catch.c:49
continue
bt
```

```text
[break] 0x200000F7 (catch.c:49 in drop_update)
[breakpoint] triggered on 0x200000F7 (catch.c:49 in drop_update)
#0  drop_update (catch.c:49)
#1  game_update (catch.c:86)  [0x200001A6]
#2  main (catch.c:117)  [0x20000246]
#3  ?? [0x20000004]
#4  __boot (StubBios.asm:71)  [0x10000008]
```

`bt` (`backtrace`) lista los **marcos**, desde la función en ejecución (#0) hacia fuera, hasta sus llamadoras. Cada línea es la función, la línea en la que está (para #0) o en la que hizo la llamada (para las demás) y la dirección de retorno. Léelo desde abajo: el `__boot` de la BIOS llamó al código de arranque del cartucho en `0x20000004`, que no tiene código fuente (`??`: es el arranque propio de v32cc, no una línea de tu programa). Ese llamó a `main`, que en la línea 117 llamó a `game_update`, que en la línea 86 llamó a `drop_update`.

v32sim encuentra los marcos siguiendo la **cadena de BP**. El prólogo de toda función de v32cc y de v32lua apila el BP de la llamadora y hace que BP apunte al valor guardado, así que `[BP]` es el BP de la llamadora y `[BP+1]` la dirección de retorno. v32sim reconoce las instrucciones del prólogo y del epílogo, así que `bt` también acierta en la primera instrucción de una función. En un programa en ensamblador, `bt` lista en cambio los `call`, ya que las rutinas escritas a mano rara vez tienen marcos así.

`frame N` selecciona el marco N, y `up` y `down` se mueven un marco hacia fuera o hacia dentro. El marco seleccionado decide qué variables ven `locals`, `print` y `x`, y dónde actúan `list` y `finish`.

## Variables: locals, print, x

`locals` lista lo que es visible en el marco seleccionado: las globales y luego los parámetros y las variables locales del marco, cada una con su valor, su tipo y su ubicación. La misma sesión, en la línea 49:

```text
locals
```

```text
drops = {0x00000000, 0x00000000, ... 0x000000C8, 0x00000000, 0x00000001, 0x00000001}    (struct:-:4{x:int@0;y:int@1;speed:int@2;active:int@3}[4], @0x00000001)
basket_x = 285    (int, @0x00000011)
score = 0    (int, @0x00000012)
missed = 0    (int, @0x00000013)
drop = 0x0000000D <drops+12>    (ptr, BP+2)
```

(Las 16 palabras de `drops` aparecen abreviadas aquí). La ubicación es o bien `@ADDRESS`, una palabra fija de RAM para una global, o bien `BP+N` / `BP-N`, una casilla del marco: un parámetro por encima de BP (`drop` en `BP+2`, tras el BP guardado y la dirección de retorno), una local por debajo. El tipo detalla la struct: cuatro miembros `int` en los desplazamientos de palabra 0 a 3, así que cada `Drop` ocupa cuatro palabras y `drops`, dieciséis.

Un marco hacia arriba, en `game_update`:

```text
up
locals result
print/d i
```

```text
#1  game_update (catch.c:86)  [0x200001A6]
86	        int result = drop_update( drop );
result = 536871530    (int, BP-3)
i(0x003FFFEB)/d: 3
```

`locals NAME` muestra una variable. `result` contiene un disparate: la línea 86 todavía está en curso, `drop_update` no ha retornado y la casilla contiene lo que dejó ahí un uso anterior de esa palabra de la pila. C no borra las variables locales, y la máquina tampoco. El valor de una local solo tiene sentido después de que se haya ejecutado la línea que lo fija. `print i` encontró la variable del bucle del marco de `game_update`, en su dirección de pila `0x003FFFEB`, y su valor 3: es la cuarta gota.

Una local solo se puede nombrar donde existe. Cuando el bucle ha terminado (el `until` de arriba, en la línea 93), `print i` dice `unknown symbol 'i'`, porque `i` solo es válida dentro del `for`.

## Punteros

`drop` es un puntero, `0x0000000D`, y v32sim lo anota como `<drops+12>` porque conoce el array: el elemento 3, en la palabra 12 de `drops`. Para leer aquello a lo que apunta:

```text
print/d [[drop]]
x/d drops+12 4
```

```text
[0x003FFFE5(0x0000000D)]/d: 200
drops+12(0x0000000D)/d: 200
0x0000000E/d: 0
0x0000000F/d: 1
0x00000010/d: 1
```

`[[drop]]` es "la palabra a la que apunta la variable `drop`": el primer miembro, `x` = 200. (`[drop]` es la propia variable, la casilla de pila en `0x003FFFE5`, así que un solo par de corchetes leería el puntero). `x drops+12 4` lee las cuatro palabras de la struct: `x` = 200, `y` = 0, `speed` = 1, `active` = 1.

v32sim no sigue `->` ni índices de arrays: `print drop->y` y `print drops[3].y` son errores de sintaxis. Los archivos de depuración dicen qué es una variable, no a qué apunta un puntero. Usa los desplazamientos de palabra de la struct que da `locals`, como arriba (`y` es la palabra 1: `print/d drops+13`). Un miembro de una **variable** de tipo struct se puede nombrar con puntos, como en `print pos.y` o `watch player.hp < 10`, pero `catch` no tiene ninguna variable así.

## Salir de una función: finish

`finish` ejecuta hasta que la función del marco seleccionado retorna y se detiene en su llamadora. Una función devuelve su valor en R0, así que un `print R0` justo después lo muestra. La misma sesión vuelve a bajar a `drop_update` y la termina:

```text
down
finish
print/d R0
next
locals result
```

```text
#0  drop_update (catch.c:49)
49	    drop->y += drop->speed;
[finish] running until drop_update (catch.c:49) returns
[finish] catch.c:86 in game_update:         int result = drop_update( drop );
R0/d: 0
[next] catch.c:88 in game_update:         if( result > 0 )
result = 0    (int, BP-3)
```

La parada vuelve a estar en la línea 86, con la llamada hecha pero su valor aún sin guardar: 0, "ni recogida ni perdida". Tras un `next` se ha ejecutado la asignación y `result` también vale 0.

Después de `up`, `finish` termina el marco *seleccionado*, así que `up` y luego `finish` te sacan de dos funciones de una vez. `finish` necesita la cadena de BP, así que no funciona en rutinas de ensamblador sin marcos. Ahí, un `next` desde la llamadora, o un `tbreak` en la dirección de retorno que muestran `bt` o `print [SP]`, hace lo mismo.

## Dentro de la biblioteca

`step` entra en toda llamada que tenga código fuente, incluidas las de la biblioteca de C. Muchas de sus funciones están en las cabeceras. [`sessions/into.cmd`](examples/catch/sessions/into.cmd):

```text
tbreak catch.c:79
continue
step
step
step
bt
finish
finish
```

```text
[tbreak] 0x20000190 (catch.c:79 in game_update)
[tbreak] triggered on 0x20000190 (catch.c:79 in game_update)
[step] misc.h:385 in rand: int rand()
[step] misc.h:387 in rand:     asm
[step] misc.h:391 in rand: }
#0  rand (misc.h:391)
#1  game_update (catch.c:79)  [0x20000192]
#2  main (catch.c:117)  [0x20000246]
#3  ?? [0x20000004]
#4  __boot (StubBios.asm:71)  [0x10000008]
[finish] running until rand (misc.h:391) returns
[finish] catch.c:79 in game_update:             if( rand() % 30 == 0 )
[finish] running until game_update (catch.c:79) returns
[finish] catch.c:118 in main:         game_draw();
```

`rand()` está en el `misc.h` de v32cc, unas pocas líneas con un bloque `asm`, y `step` lo recorrió. Cuando no querías entrar, `finish` te vuelve a sacar: aquí, a la línea 79, donde el resultado de `rand()` está a punto de usarse. Un segundo `finish` salió también de `game_update`.

En el código **sin** código fuente, como el código de arranque de `0x20000004` o una biblioteca compilada sin `-g`, nunca hay paradas: `step` lo atraviesa hasta la siguiente línea que tenga código fuente, y `bt` lo muestra como `??`.

## Ensamblador en un modo de código fuente

Los modos de código fuente también funcionan con el ensamblador. Una línea es entonces una línea del archivo `.asm`, lo que importa allí donde una línea son varias instrucciones: una macro. [`tally`](examples/tally/), del capítulo 3, con [`sessions/srcmode.cmd`](examples/tally/sessions/srcmode.cmd):

```text
break _count_presses
continue
set mode = src
step
step
step
```

```text
[breakpoint] triggered on 0x2000003D (tally.asm:53 in _count_presses)
[step] tally.asm:54 in _count_presses:     PRESSED R0, INP_GamepadButtonA
[step] tally.asm:55 in _count_presses:     jf    R0, _count_presses_done
[step] tally.asm:60 in _count_presses_done:     ret
```

`SELECT_PAD 0` (línea 53) y `PRESSED R0, INP_GamepadButtonA` (línea 54) son macros de dos instrucciones cada una, y cada una ocupó un `step`. Se tomó el `jf` (A no está pulsado), así que la siguiente línea fue la 60. En modo `asm`, el mismo recorrido lleva un `step` por instrucción. Un programa en Lua compilado con `v32lua -g` funciona como C, con `-L lua`, que además muestra los valores de Lua en su propio formato (capítulo 16).

## Código optimizado

El `Make.sh` generado por v32cc también construye un gemelo optimizado, `bin/catchOpt.v32`, con v32opt, salvo que se fije `NO_OPT=1`. Con `-g`, el gemelo también recibe información de líneas. (Esto necesita v32cc `20261203-dev`: las versiones anteriores detenían la compilación buscando un archivo de depuración que v32opt no escribe). Construye los dos y depura el gemelo de la misma manera ([`sessions/opt.cmd`](examples/catch/sessions/opt.cmd), con las opciones de las demás sesiones):

```sh
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ v32sim -q -L C --seed=1 --fast bin/catchOpt.v32 < sessions/opt.cmd
```

```text
[breakpoint] triggered on 0x200000D6 (catch.c:63 in game_update)
[next] catch.c:65 in game_update:     select_gamepad( 0 );
[next] input.h:26 in game_update:     asm
[step] catch.c:66 in game_update:     basket_x += BASKET_STEP * ( gamepad_right() > 0 ) - BASKET_STEP * ( gamepad_left() > 0 );
[next] input.h:74 in game_update:     asm
[next] catch.c:66 in game_update:     basket_x += BASKET_STEP * ( gamepad_right() > 0 ) - BASKET_STEP * ( gamepad_left() > 0 );
[next] input.h:64 in game_update:     asm
#0  game_update (input.h:64)
#1  main (catch.c:117)  [0x200001D8]
#2  ?? [0x20000004]
#3  __boot (StubBios.asm:71)  [0x10000008]
score = 0    (int, @0x00000012)
```

La compilación normal recorre la misma función como las líneas 63, 65, 66, 68, 70: un `next` por línea, con las llamadas ejecutadas hasta su final. El gemelo es distinto en tres aspectos:

- **Las llamadas se han convertido en código.** v32opt copió las pequeñas funciones de la biblioteca dentro de `game_update` (expansión en línea, *inlining*), así que `next` ya no pasa por encima de `select_gamepad( 0 )`: entra en su cuerpo, que es la línea 26 del `input.h` de v32cc, todavía "in game_update". No hay llamada, así que no hay marco: `bt` muestra `game_update` en `input.h:64`, el cuerpo de `gamepad_left`.
- **Las líneas se visitan más de una vez.** La línea 66 llama a dos funciones; con las dos expandidas en línea, el recorrido va de la línea 66 a `gamepad_right` (`input.h:74`), vuelve a la línea 66 y entra en `gamepad_left` (`input.h:64`).
- **Las variables pueden moverse.** Una variable que el optimizador mantiene en un registro se sigue hasta allí gracias a los registros `;@home` que escribe v32opt, y solo se muestra en el marco 0. Una cuyo registro o casilla de pila se reutilizó aparece como `<optimized out>`. Las globales como `score` se quedan en la RAM y siempre son correctas.

El gemelo también es más pequeño (2140 bytes frente a 2616 del cartucho normal; `game_update` empieza en `0x200000D6` en lugar de `0x20000130`), así que sus direcciones no son las de la compilación normal: un punto de ruptura por dirección, un `replace` o un archivo de estado hechos con una compilación no sirven para la otra.

**Depura la compilación normal.** Cuando un error solo aparece en la optimizada, usa la normal para saber qué buscar y después síguelo en el gemelo por líneas y por globales, y en modo `asm` cuando las líneas se vuelvan confusas.

## Resumen

| Orden | En un modo de código fuente (`-L C`, `set mode = C\|lua\|src`) |
|---|---|
| `step` | hasta la siguiente línea, entrando en las llamadas que tienen código fuente |
| `next` | hasta la siguiente línea de esta función, con las llamadas ejecutadas hasta su final |
| `until` | hasta una línea posterior de esta función (sale de un bucle), o fuera de ella |
| `until LINE`, `until FILE:LINE` | hasta esa línea, o fuera de la función |
| `finish` | hasta que retorna el marco seleccionado; su valor está en R0 |
| `bt`, `frame N`, `up`, `down` | los marcos, y cuál está seleccionado |
| `locals [NAME]` | globales, parámetros y locales del marco seleccionado |
| `print NAME`, `print [[PTR]]`, `x ARRAY+N COUNT` | una variable, aquello a lo que apunta un puntero, palabras de un array |
| `list`, `list LINE`, `list FUNCTION` | diez líneas de código fuente |
| `set source=true`, `--source` | la línea de código fuente en cada parada, en cualquier modo |

Los puntos de vigilancia, `display` y `expect` (capítulo 9) también aceptan nombres de C: `watch score != 0` se detiene cuando se recoge una gota. Así es como el capítulo 17 de la serie de v32cc averigua quién escribe `score`.

---

← [6. Errores de la CPU](06-cpu-errors.es.md) · [Índice](README.es.md) · [8. Modificar la máquina](08-changing-the-machine.es.md) →
