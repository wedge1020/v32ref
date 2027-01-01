[English](16-advanced-features.md) | **Español** | [Français](16-advanced-features.fr.md)

# 16. Funciones avanzadas

El último capítulo de la guía reúne las herramientas a las que recurres cuando un
juego ya funciona y quieres entenderlo mejor, depurarlo, hacerlo más
rápido o llevar el compilador más allá de su camino normal: ensamblador en línea, las
herramientas de depuración, el optimizador `v32opt`, el modo entero, las compilaciones de BIOS,
las opciones para sustituir funciones, la interoperabilidad con C prevista, hábitos de rendimiento basados en
lo que el compilador genera de verdad, cómo se representan los valores y los
límites que debes conocer.

Describe v32lua `20270101-release`. Varias de estas áreas cambian deprisa;
donde es plausible que el comportamiento cambie, el texto dice «en el momento de
escribir esto».

## Contenido

- [Ensamblador en línea](#ensamblador-en-línea)
- [Depuración](#depuración)
- [El optimizador v32opt](#el-optimizador-v32opt)
- [Modo entero (`--int`)](#modo-entero---int)
- [Compilaciones de BIOS](#compilaciones-de-bios)
- [`--skip-fn` y `--hook-fn`](#--skip-fn-y---hook-fn)
- [Interoperabilidad con C (V32FFI)](#interoperabilidad-con-c-v32ffi)
- [Consejos de rendimiento](#consejos-de-rendimiento)
- [NaN-boxing con algo de detalle](#nan-boxing-con-algo-de-detalle)
- [Límites y hoja de ruta](#límites-y-hoja-de-ruta)

## Ensamblador en línea

A veces necesitas una instrucción para la que el lenguaje no tiene nombre, o
quieres mirar algo que el entorno de ejecución se guarda para sí. v32lua te permite
poner ensamblador de Vircon32 directamente dentro de una función. Hay dos formas.

| | `__asm__("...")` | `__rawasm__("...")` |
| --- | --- | --- |
| Sustitución | `{name}` se convierte en el operando de memoria de la variable | lo mismo |
| Registros | los registros generales vivos se guardan antes y se restauran después | no se guarda nada |
| `SP` y `BP` | se guardan y se restauran | no se tocan por ti |
| Uso típico | unas pocas instrucciones que leen o escriben tus variables | etiquetas, saltos, rutinas enteras; arneses de prueba |

Ambas reciben **un único literal de cadena** (escribe los saltos de línea como `\n`), no una
expresión.

### `__asm__`

```lua
total = 0

function add_one_and_a_half(x)
    __asm__("MOV R0, {x}\nFADD R0, 1.5\nMOV {x}, R0")
    return x
end
```

Cada `{name}` se sustituye en tiempo de compilación por el operando que contiene la
variable:

| Variable | Se convierte en |
| --- | --- |
| una global | `[var_name]` |
| una local | `[BP - n]` |
| un parámetro | `[BP + n]` |

Una local que captura una clausura contiene un *puntero a su caja*, no el
valor, así que `{name}` nombra entonces el puntero a la caja.

Qué significa exactamente «se guardan» (leído del compilador, y visible en el
ensamblador generado): antes de tu código, el compilador almacena `SP`, `BP` y
cada registro general que esté **vivo en ese momento en su asignador de
registros** en palabras fijas de RAM (`var_asm_snap_sp`, `_bp`, `_r0`,
`_r1`, ...); después de tu código los vuelve a cargar. Consecuencias:

* **Todo lo que dejes en un registro se pierde** cuando termina el bloque. Saca
  los resultados escribiéndolos en una variable con `{name}`, como en el
  ejemplo, no dejándolos en `R0`.
* Protege contra *accidentes*, no contra hacer algo mal:
  escribir a través de una dirección incorrecta, `PUSH`/`POP` desequilibrados (el
  puntero de pila se te restaura, pero tu código se ejecutó con el incorrecto
  mientras tanto) o tocar `R14`/`R15` (`BP`/`SP`) sigue siendo tu
  problema.
* Las palabras de la instantánea son globales compartidas, así que el bloque no es
  reentrante: no vuelvas a llamar a Lua desde dentro del asm.
* Los valores que lees están **en caja** (*boxed*). Un número es un float32 normal, así que
  `FADD` trabaja con él directamente, pero una tabla, una cadena o una función es una
  palabra con NaN-boxing (consulta [más abajo](#nan-boxing-con-algo-de-detalle)).
  Las instrucciones de hardware de enteros necesitan `CFI` para convertir desde un número de Lua,
  y `CIF` para volver a convertir.

El programa completo
[`examples/ch16-advanced/asm_demo.lua`](examples/ch16-advanced/asm_demo.lua)
muestra un parámetro, una global y un bucle `main()`:

<details>
<summary>asm_demo.lua</summary>

```lua
--#title "Ch16: inline assembly"

total = 0

-- {name} se sustituye por el operando de memoria de la variable: [BP+n] para un
-- parámetro, [BP-n] para una local, [var_name] para una global.
function add_one_and_a_half(x)
    __asm__("MOV R0, {x}\nFADD R0, 1.5\nMOV {x}, R0")
    return x
end

function bump_total()
    __asm__("MOV R0, {total}\nFADD R0, 1\nMOV {total}, R0")
end

function main()
    local v = 2
    while true do
        v = add_one_and_a_half(v)
        bump_total()
        ioports.gpu.clear("black")
        print(8, 8, v)
        print(8, 24, total)
        system.wait()
    end
end
```

</details>

Una función que contiene ensamblador en línea también pierde algunas pistas para el optimizador
(la línea `;@fn ... returns=N` solo se escribe para funciones sin
asm), así que el optimizador la trata de forma más conservadora.

### Mirar el entorno de ejecución: un uso práctico

El estado propio del entorno de ejecución es accesible por su nombre en ensamblador: `HEAP_POINTER`
es la palabra 0 de la RAM, la cima del montón. Leerla desde Lua (esto compila y es
la forma más rápida de vigilar el montón en una compilación en el modo por defecto):

```lua
heap_top = 0
function main()
    while true do
        __asm__("MOV R0, [HEAP_POINTER]\nCIF R0\nMOV {heap_top}, R0")
        ioports.gpu.clear("black")
        print(8, 8, heap_top)
        system.wait()
    end
end
```

`CIF R0` convierte la palabra en bruto a float para que Lua pueda usarla como número
(la cima del montón está por debajo de 2^22, así que es exacta). Los demás nombres `%define`
que el compilador escribe al principio del archivo `.asm` (`HEAP_START`,
`RET_COUNT`, `FREE_MASK`, `ARENA_FLOOR`, con el recolector `GC_LIVE` y
`GC_COUNT`, ...) están disponibles de la misma forma;
lee tu propio `.asm` para verlos.

### `__rawasm__`

`__rawasm__` copia la cadena en la salida **tal cual**: sin instantánea, sin
restauración. Úsalo cuando necesites etiquetas o saltos, o cuando estés probando el
compilador. Las propias pruebas unitarias del compilador están escritas como un `main()` que envuelve
una secuencia de bloques `__rawasm__` con etiquetas en las que detenerse bajo
v32sim.

> [!WARNING]
> `__rawasm__` no está protegido. Una trampa habitual es
> `__rawasm__("WAIT")` como espera de fotograma: se salta la contabilidad que
> `system.wait()` y `game_loop()` hacen alrededor de un fotograma (por ejemplo el
> estado por fotograma del que dependen `btnp()` y los lectores de teclado y ratón),
> así que las entradas pueden parecer atascadas. Usa `system.wait()`.

### Cuándo usarlo

Casi nunca, que es la respuesta correcta. Las escrituras en puertos ya son gratis
(`ioports.gpu.x = v` es un `OUT` normal; consulta
[Consejos de rendimiento](#consejos-de-rendimiento)), y las funciones intrínsecas del compilador
cubren el hardware. Usos razonables son leer una palabra del entorno de ejecución a la que el
lenguaje no llega (lo anterior), una instrucción sin forma de escribirse en Lua y
los experimentos mientras aprendes cómo funciona la máquina.

El lenguaje ensamblador en sí, el juego de instrucciones y la convención de
llamada están en la [referencia de ensamblador](../asmref.es.md): consulta las
[categorías de instrucciones](../asmref.es.md#conjunto-de-instrucciones-de-vircon32-vista-por-categorías),
la [vista detallada](../asmref.es.md#conjunto-de-instrucciones-de-vircon32-vista-detallada),
los [registros](../asmref.es.md#registros-de-vircon32) y la
[convención de llamada](../asmref.es.md#convención-de-llamada). Los detalles propios de
v32lua (lo que espera el código generado: valores en `R0`, valores de retorno
adicionales en `R2`/`R3`, `RET_COUNT`, `MV_BUF`) están en
[`doc/DEBUGGING.md`](https://github.com/wedge1020/v32lua/blob/main/doc/DEBUGGING.md).

## Depuración

No hay `pcall`, ni `error`, ni consola interactiva en el cartucho.
Depurar un programa de Vircon32 significa cuatro cosas: salida en pantalla, las
pantallas de pánico, leer el ensamblador generado y ejecutarlo bajo
**v32sim**, un simulador y depurador en modo texto.

### Salida en pantalla

`print(x, y, value)` dibuja cualquier número o cadena, y a menudo basta con eso.
Dibuja en una esquina el valor del que dudas. `system.cycles()` (los ciclos usados hasta
ahora en este fotograma; léelo justo antes de `system.wait()`) e `ioports.gpu.pixels`
(el presupuesto de píxeles que queda en este fotograma) te dicen lo pesado que es un fotograma.

### Pantallas de pánico

Cuando el entorno de ejecución se encuentra con un error, limpia la pantalla a rojo oscuro, imprime
`V32LUA PANIC` y un mensaje, y se queda esperando para siempre:

| Mensaje | Causa |
| --- | --- |
| `RUNTIME ERROR: ATTEMPT TO CALL A NON-FUNCTION VALUE` | llamar a algo que no es una función (a menudo `nil`: un nombre mal escrito o un campo que nunca se asignó) |
| `RUNTIME ERROR: ATTEMPT TO INDEX A NON-TABLE VALUE` | `x.field` o `x[i]` donde `x` no es una tabla (a menudo `nil`) |
| `RUNTIME ERROR: 'FOR' INITIAL VALUE / LIMIT / STEP MUST BE A NUMBER` | un límite de un `for` numérico que no es un número |
| `RUNTIME ERROR: OUT OF MEMORY -- HEAP WORDS USED:` | el montón se encontró con la pila; consulta el [capítulo 13](13-memory-and-arenas.es.md#quedarse-sin-memoria) |
| `ARENA ERROR: ...` | mal uso de `arena.*`, o `--gc-check` detectó un almacenamiento colgante; consulta el [capítulo 13](13-memory-and-arenas.es.md) |
| `RUNTIME ERROR: memcard.title() MUST BE STRING OR INDEXED TABLE` | un argumento incorrecto para `memcard.title` |
| `CART ERROR: PROGRAM CODE EXCEEDS 2M ROM WORDS` / `PROGRAM DATA EXCEEDS 4M ROM WORDS` | el programa es demasiado grande para la representación de valores; consulta [más abajo](#límites-y-hoja-de-ruta) |

Los errores que lanza la propia **CPU** (un acceso a memoria incorrecto, una
división entera o de coma flotante por cero, etcétera; consulta la
[tabla de errores](../asmref.es.md#códigos-de-error-de-la-cpu)) los muestra la pantalla de fallo
del sistema de la propia BIOS, no v32lua. v32lua evita la mayoría: por
ejemplo, `x / 0` da un número finito grande en lugar de provocar un fallo.

### Leer el ensamblador generado

`v32lua` escribe `game.asm`, y es legible. Puntos de referencia útiles:

* `__function_NAME:` es el código de una función global; `%define
  func_NAME` y `%define var_NAME` al principio dan la palabra de RAM de cada
  valor de función global y de cada variable.
* `__global_scope_initialization:` es el código de arranque (las sentencias de
  nivel superior se ejecutan aquí, en orden) antes de `init()` y del bucle.
* Las rutinas del entorno de ejecución se llaman `__builtin_*` y `__*`; se añaden
  después de tu código, y solo se conservan las que tu programa puede alcanzar
  (desde `20261213-dev`). Un comentario encima de ellas dice cuántas son.
  `--no-runtime-trim` las conserva todas, para leerlas.
* Con `-g`, cada línea de código fuente se marca con un comentario `;@src FILE:LINE`,
  así que puedes encontrar las instrucciones de una línea de Lua.

[`doc/DEBUGGING.md`](https://github.com/wedge1020/v32lua/blob/main/doc/DEBUGGING.md)
documenta en detalle las tablas, el uso de registros y las rutinas.

### `-g` y depuración a nivel de código fuente

```sh
v32lua -g -o obj/game.asm game.lua
```

escribe el ensamblador **y** `obj/game.asm.debug`, un mapa de líneas de ensamblador
a archivo, línea y función de Lua (`asmfile,asmline,luafile,lualine,function`).
Ensambla con la opción `-g` del ensamblador (`assemble -g program obj/game.asm`,
que es lo que ejecuta el `Make.sh` generado cuando compilaste con `-g`; o
`v32as -g obj/game.asm -o obj/game.vbin`), que produce
`obj/game.vbin.debug` (y, con `v32as`, `obj/game.vbin.vars`). `v32sim` busca
ese archivo junto al cartucho (y en `obj/`, `../obj/` y
`--debug-dir`) y te ofrece depuración **a nivel de código fuente**.

```mermaid
flowchart LR
    L["game.lua"] -->|"v32lua -g"| A["game.asm + game.asm.debug"]
    A -->|"assemble -g program"| V["game.vbin + game.vbin.debug"]
    V -->|packrom| C["game.v32"]
    C --> S["v32sim -L src --source game.v32"]
```

[v32sim](https://github.com/wedge1020/v32sim) es un depurador y simulador en modo
texto para toda la consola: ejecuta la CPU paso a paso, muestra registros,
memoria y puertos de E/S, pone puntos de ruptura y puntos de vigilancia, perfila y
vuelca la pantalla a un PNG (`screenshot`). No tiene ventana ni reproduce
sonido, pero modela la máquina con la fidelidad suficiente para probar cartuchos, y puede
funcionar desatendido a partir de archivos de comandos. Lo que más usarás con Lua:

```sh
v32sim -L src --source bin/game.v32        # líneas de código fuente mostradas en cada parada
```

| En el prompt | Hace |
| --- | --- |
| `break game.lua:42`, `break update_ball` | punto de ruptura en una línea o función de Lua |
| `step`, `next`, `finish`, `until` | en los modos de código fuente, por línea de Lua: entrar en una llamada, saltar una llamada, hasta el retorno, pasado un bucle |
| `bt`, `up`, `down`, `frame N` | la pila de llamadas, con nombres de funciones y líneas de Lua |
| `list` | diez líneas de código fuente alrededor de la actual |
| `locals`, `print NAME` | las variables del marco seleccionado, con sus valores |
| `print/s ADDR`, `x/s ADDR` | muestra palabras como texto (las cadenas son una palabra por carácter); en el modo Lua (`-L lua`) las cadenas etiquetadas se sacan de su caja |
| `--heap=obj/game.asm` | la vigilancia del montón descrita en el [capítulo 13](13-memory-and-arenas.es.md#medir-el-montón) |
| `-M card.memc` | un archivo de tarjeta de memoria, para probar partidas guardadas ([capítulo 14](14-tilemaps-and-saves.es.md#probar-los-guardados)) |

Una sesión real, con `examples/ch06-game-loop/dodge.lua` compilado con
`v32lua -g`, ensamblado con `v32as -g` y empaquetado (escrito en el
prompt `v32sim>`, aquí pasado por una tubería; `v32sim -B StandardBios.v32 -L src
--source bin/dodge.v32`):

```text
v32sim> break dodge.lua:60
[break] 0x20000360 (dodge.lua:60 in update_title)
v32sim> continue
[breakpoint] triggered on 0x20000360 (dodge.lua:60 in update_title)
  LUA dodge.lua:60:     if btnp(4) or btnp(5) then start_game() end
v32sim> bt
#0  update_title (dodge.lua:60)
#1  game_loop (dodge.lua:112)  [0x20000BC2]
#2  ?? [0x20000022]
#3  ?? [0x10000008]
v32sim> list
     56	    end
     57	end
     58	
     59	local function update_title()
=>   60	    if btnp(4) or btnp(5) then start_game() end
     61	end
v32sim> locals
SW = 640.0000    (lua, @0x0000007B, global)
SH = 360.0000    (lua, @0x0000007C, global)
...
```

(Los comandos se escriben en el prompt; los números de línea son los del
ejemplo). `break`, `bt` y `list` funcionan solo con el archivo `.vbin.debug`,
que escribe el `assemble -g program` oficial. `locals` necesita el archivo
`.vbin.vars`, que solo escribe **`v32as -g`** (a partir de las líneas `;@var` y
`;@scope` que emite `v32lua -g`): con el `assemble` oficial
responde `No locals.`, y con un cartucho que no tiene ningún archivo vars
dice `no local variable information is loaded`. Una local que el optimizador
movió a un registro se muestra desde allí, o como `<optimized out>`. La
sintaxis exacta de comandos y opciones está en el
[README de v32sim](https://github.com/wedge1020/v32sim) (y en `man v32sim`);
ha ido cambiando deprisa, así que compruébala para tu versión. Un archivo
de comandos (`-C FILE`) hace lo mismo que pasar los comandos por una tubería, `continue` y
`run N` incluidos, desde v32sim `20261128-dev`: con los comandos `break
dodge.lua:60`, `continue`, `bt` y `quit` en `t.cmd`, `v32sim -B StandardBios.v32
-L src --fast -q --source -C t.cmd bin/dodge.v32 </dev/null` se detuvo en el
punto de ruptura e imprimió la misma traza de llamadas que arriba. (Las versiones antiguas volvían a ejecutar
todo el archivo desde el principio en el primer `continue`, así que nunca se llegaba al
punto de ruptura; si tienes que usar una de ellas, pasa los comandos por una tubería).

> [!TIP]
> Depura la compilación **sin optimizar**. Tras `v32opt -O2` y superiores, las locales
> viven en registros y el avance por líneas salta de un lado a otro.

## El optimizador v32opt

`v32lua` emite deliberadamente un ensamblador sencillo y deja la
optimización a una herramienta aparte, [`v32opt`](https://github.com/wedge1020/v32opt),
un optimizador de ensamblador de Vircon32 de propósito general y varias pasadas que también sirve
al compilador de C y al ensamblador escrito a mano. Lee `game.asm` y escribe un
`gameOpt.asm` mejor, y se sitúa entre la compilación y el ensamblado:

```mermaid
flowchart LR
    L["game.lua"] -->|v32lua| A["game.asm + game.xml + gameOpt.xml"]
    A --> P["assemble + packrom game.xml: game.v32"]
    A -->|"v32opt -L lua -O3"| O["gameOpt.asm"]
    O --> Q["assemble + packrom gameOpt.xml: gameOpt.v32"]
```

```sh
v32opt -L lua -O3 -o obj/gameOpt.asm obj/game.asm
assemble -o obj/gameOpt.vbin obj/gameOpt.asm
packrom obj/gameOpt.xml -o bin/gameOpt.v32
```

Cosas que debes saber:

* **`-L lua`** activa el conocimiento de la representación de valores de v32lua:
  el optimizador no «simplificará» los modismos de etiquetado `BOXED_*`
  como si fueran aritmética normal, y puede eliminar comprobaciones de tipo que el compilador
  ha demostrado redundantes. Pásalo siempre para la salida de v32lua.
* **Niveles.** `-O1`: pasadas de mirilla (peephole) locales; `-O2` añade análisis global
  (subexpresiones comunes, código muerto, plegado de constantes, eliminación del puntero
  de marco, mantener locales y variables de bucle en registros); `-O3`
  añade la expansión en línea (inlining) de funciones y pasadas de bucle (inversión, desenrollado,
  plegado de índices, reducción de fuerza, sacar trabajo repetido de los bucles) y,
  desde v32opt `20261214-dev`, una copia de los bucles sobre tablas globales con las
  comprobaciones de tabla eliminadas. Los niveles más altos hacen la ROM más grande en
  algunos casos (desenrollado, inlining) y el programa más difícil de depurar.
  `-Os` está reservado para un nivel centrado en el tamaño y actualmente es `-O3`
  sin las pasadas de bucle.
* **El XML gemelo.** Para cada XML de cartucho, `v32lua` también escribe
  `<name>Opt.xml`, idéntico salvo que el binario es `gameOpt.vbin` y
  el título termina en ` [optimized]` (`--titleopt` o `--#titleopt` lo
  fija; `--no-diff-opt-title` mantiene el mismo título). Por eso
  `packrom obj/gameOpt.xml` no necesita editarse. Consulta el
  [capítulo 4](04-build-pipeline.es.md).
* **El `Make.sh` y el `Make.bat` generados compilan ambos** cartuchos, cuando
  `v32opt` está instalado: `bin/game.v32` y `bin/gameOpt.v32`. Un fallo
  en los pasos optimizados es un aviso; el cartucho normal se compila igualmente.
  Prueba ambos; un programa que solo funciona sin optimizar es un informe de error para
  `v32opt` (o para `v32lua`).
* **Pistas.** La optimización funciona mejor porque el compilador le cuenta lo que
  sabe, como líneas de comentario `;@` en el ensamblador. Son comentarios,
  así que el cartucho ensamblado es idéntico con ellas o sin ellas;
  `--no-hints` las omite.

| Línea de pista | Significado |
| --- | --- |
| `;@hints 1 abi=caller-save lang=lua` | una vez al principio: convención de llamada y lenguaje; `num=int` se añade en [modo entero](#modo-entero---int) |
| `;@fn __function_f escapes=none` | no se toma ninguna dirección del marco en `f` (así que las locales pueden vivir en registros) |
| `;@fn __function_f returns=N` | `f` devuelve como mucho `N` valores (los llamadores no necesitan leer `R2`/`R3`) |
| `;@fn LABEL clobbers=R0,R6-R13` | los registros que una rutina del entorno de ejecución puede cambiar |
| `;@fn __malloc clobbers=... nonzero` | `__malloc` nunca devuelve 0 (la comprobación de falta de memoria tras él es código muerto) |
| `;@loop kind=for counter=... limit=... step=...` | las palabras del marco de un `for` numérico y, cuando se conocen, sus límites constantes |
| `;@cold` / `;@cold {` ... `;@cold }` | un camino lento que se ejecuta pocas veces |
| `;@var ...`, `;@scope {`, `;@src FILE:LINE` | información de depuración, escrita solo con `-g` |

La lista completa está en
[`doc/HINTS.md`](https://github.com/wedge1020/v32lua/blob/main/doc/HINTS.md);
la parte del optimizador (niveles, pasadas individuales, el contrato de las pistas) está en
el [README de v32opt](https://github.com/wedge1020/v32opt) y en su
`doc/hints.md`.

## Modo entero (`--int`)

En todos los capítulos hasta ahora un número es un float de 32 bits. `v32lua --int` (o la
indicación `--#int`) compila todo el programa con **enteros de 32 bits**,
y solo existe un float donde el programa lo pide. Es nuevo en v32lua
`20261213-dev`, está desactivado por defecto y es solo para la API nativa: los programas de PICO-8 y
TIC-80 necesitan números float y se rechazan. `--float` en la línea de
comandos anula la indicación.

Por qué lo querrías:

* **Cuentan los 32 bits.** El modo float es exacto hasta 2^24. Los enteros son exactos
  desde -2.147.483.648 hasta 2.130.706.431, y los operadores de bits no pierden
  nada, así que los hashes, los campos empaquetados y las puntuaciones grandes funcionan.
* **El trabajo con enteros es más rápido.** Sumar los 2.000 números de una tabla costó
  88.000 ciclos en lugar de 98.000, y un bucle de `s = s + (i & 7)`, 48.000
  en lugar de 88.000 (v32sim, sin optimizar).
* **Las [recolecciones de basura](13-memory-and-arenas.es.md#lo-que-cuesta-una-recolección) son
  más cortas** cuando los datos vivos son sobre todo arrays de números.

Por qué no lo querrías: el movimiento suave, los ángulos, el escalado y el volumen son fracciones,
y aquí tienes que pedir cada una.

### Qué cambia

| | Modo float | Modo entero |
| --- | --- | --- |
| `-7 / 2` | `-3.5` | `-3`: `/` trunca hacia cero, como en C |
| `-7 // 2` | `-4` | `-4` |
| `-7 % 3` | `2` | `2` |
| `x / 0` | más o menos `math.huge` | `math.maxinteger`, o `math.mininteger` cuando `x` es negativo |
| `0xDEADBEEF & 0xFFFF` | `48896` (el literal se redondeó) | `48879` |
| `math.huge` | unos 3,4e15 | lo mismo que `math.maxinteger`, 2.130.706.431 |
| `collectgarbage("count")` | con fracción | KB enteros |

### De dónde salen los floats

Un valor es un float cuando es:

* un literal float (`1.5`, `2.0`, `1e3`), o `float(x)`;
* el resultado de `math.sin`, `math.sqrt` y las demás funciones float,
  `math.pi`, o `math.random()` sin argumento;
* leído de un puerto float (`ioports.gpu.scaleX`, `ioports.gpu.angle`,
  `ioports.spu.volume`, ...);
* el resultado de una operación aritmética con un operando float (`n * 0.5`);
* en una **local** a la que se le dio un float (`local speed = 1.5`), o el contador
  de un bucle `for` con un límite float.

> [!WARNING]
> **Todo lo demás trunca, sin decir nada.** Un float almacenado en una
> global, una tabla, una local entera, un argumento o un valor de retorno pierde su
> fracción: con `--int`, la global `speed = 2.5` vale `2`, y una función
> que termina en `return x * 0.5` devuelve `2` para `5`. Un juego escrito para
> el modo float, como el Pong de esta serie con su `SPEED_STEP = 0.4`, compila
> y se juega mal.

La respuesta habitual es la **coma fija**: guarda posiciones y velocidades en dieciseisavos
o 256avos de píxel, como enteros, y divide cuando dibujes.

En este modo existen cuatro funciones más: `float(x)` crea un float, `int(x)`
trunca uno, `asint(x)` da el patrón de bits de un float como entero y
`asfloat(n)` hace lo contrario.

[`examples/ch16-advanced/int_demo.lua`](examples/ch16-advanced/int_demo.lua)
muestra las diferencias en pantalla. Quita la línea `--#int` y vuelve a compilar
para comparar:

<details>
<summary>int_demo.lua</summary>

```lua
--#title "Ch16: integer mode"
--#int

-- Con --#int (o v32lua --int) un número es un entero de 32 bits.  Un float
-- solo existe donde el programa lo pide: aquí, dos locales.

frames = 0                      -- una global: siempre un entero en este modo
seven, two, three = -7, 2, 3
word = 0xDEADBEEF               -- se conservan los 32 bits

function main()
    local x    = 100.0          -- una local float conserva su fracción
    local step = 1.5

    while true do
        frames = frames + 1
        x = x + step
        if x > 500 or x < 100 then step = -step end

        ioports.gpu.clear("black")
        rectfill(x, 200, x + 15, 215, rgba(255, 200, 0))

        print(8,   8, "-7 / 2")          -- / trunca hacia cero, como en C
        print(120, 8, seven / two)
        print(8,   28, "-7 // 2")        -- // redondea hacia abajo
        print(120, 28, seven // two)
        print(8,   48, "-7 % 3")         -- % también redondea hacia abajo
        print(120, 48, seven % three)
        print(8,   68, "LOW BITS")       -- 0xBEEF; el modo float da 48896
        print(120, 68, word & 0xFFFF)
        print(8,   88, "X")              -- se imprime con su fracción
        print(120, 88, x)
        print(8,   108, "FRAME")
        print(120, 108, frames)
        system.wait()
    end
end
```

</details>

### Cosas que debes saber

* Las palabras de `0x7F000000` a `0x7FFFFFFF` contienen cadenas, tablas, funciones,
  `nil` y booleanos en este modo, así que un entero en ese rango no se lee
  de vuelta como número. Un literal en ese rango provoca un aviso. La aritmética da la vuelta en 32
  bits y no se comprueba.
* Las funciones de dibujo, sonido y entrada toman tus enteros tal como son
  (exactos hasta 2^24).
* El ensamblador en línea ve enteros, así que el `FADD` de
  [`asm_demo.lua`](#__asm__) sería incorrecto aquí: usa `IADD`, y ni `CFI`
  ni `CIF`.
* `v32opt` reconoce el modo por sí solo, por el `num=int` de la línea
  `;@hints`. Usa la versión `20261214-dev` o posterior: las anteriores rompen los bucles `for`
  enteros. Lo que hace con el código entero está en [la serie
  de v32opt](../v32opt/08-your-language.es.md).

Las reglas completas están en la
[sección 8 de USAGE.md](https://github.com/wedge1020/v32lua/blob/main/doc/USAGE.md#8-integer-mode---int).

## Compilaciones de BIOS

La **BIOS** de Vircon32 es el programa que la consola ejecuta antes de tu
cartucho, y se puede sustituir. `v32lua -b` compila una BIOS en lugar de un
cartucho:

```sh
v32lua -b -o obj/mybios.asm mybios.lua
```

Las reglas (las comprueba el compilador, que informa de todas las infracciones a la
vez):

* el programa define una `function error_handler()` sin parámetros, que
  la consola ejecuta cuando la CPU lanza un error de hardware, además de
  `main()` (o `game_loop()`);
* exactamente **una** `--#texture` y exactamente **un** `--#sound`: el
  `packrom` oficial rechaza una definición de ROM de BIOS con cualquier otra cantidad,
  y desde `20261128-dev` el compilador también lo comprueba, en tiempo de compilación:

  ```text
  Compiler Error: -b (BIOS) requires exactly one --#sound (found 0); packrom refuses a BIOS with no sound or with more than one
  ```

  (el mismo mensaje para `--#texture`; las versiones antiguas aceptaban una BIOS sin
  sonido y dejaban el fallo a `packrom`);
* la API nativa de vircon32 (no `pico8` ni `tic80`).

La salida empieza con el vector de errores de hardware (`CALL
__function_error_handler`, `WAIT`, `HLT`) y usa la **página de la BIOS** del
espacio de direcciones, `0x10000000`, en lugar de la página del cartucho
`0x20000000` (la constante `V32_CART_PAGE` cambia en consecuencia; los
desplazamientos dentro de las cajas NaN son los mismos). El XML generado recibe
`<rom type="bios" ...>`, y los scripts de compilación generados pasan `-b` tanto a
`v32lua` como a `assemble` (y `--bios` a
[MEDIAtoVIRCON](04-build-pipeline.es.md#otros-formatos-de-recursos-mediatovircon) para
un sonido que convierte).

[`examples/ch16-advanced/bios_demo.lua`](examples/ch16-advanced/bios_demo.lua)
es un programa mínimo que cumple las reglas y se compila con `-b`
(su única textura es un marcador de posición de 16 x 16 y su único sonido una décima de
segundo de silencio, ambos creados por `make_assets.py`).
Esto es útil sobre todo para quien experimenta con el firmware de la
consola; los juegos normales nunca lo necesitan. (Consulta el mapa de memoria para la página
de la BIOS en la [referencia del hardware](../asmref.es.md#mapa-de-memoria-de-vircon32)).

## `--skip-fn` y `--hook-fn`

Dos opciones cambian lo que hace una función **sin editar su código fuente**.
Se añadieron para portar cartuchos grandes (por ejemplo un cartucho de TIC-80 cuyo
sintetizador de música por software no puede producir sonido en esta consola de todos modos),
pero funcionan con cualquier programa, y cada una tiene una forma de indicación en el código fuente.

**`--skip-fn NAME[,NAME...]`** (indicación `--#skip-fn NAME`) compila las
funciones nombradas con un **cuerpo vacío**. Siguen existiendo y toda llamada
a ellas sigue siendo válida, pero no hacen nada y devuelven `nil`. Los nombres se
escriben como en el código fuente: `f`, `obj.f` u `obj:f`. La opción se puede repetir y
admite comas; la indicación admite una lista separada por comas o espacios.

**`--hook-fn FN=HOOK`** (indicación `--#hook-fn FN=HOOK`, repetible, separada por
comas) inserta, al principio del cuerpo de `FN`,

```lua
if HOOK(<FN's parameters>) then return end
```

así que `HOOK` ve cada llamada con los mismos argumentos, y cuando devuelve
`true` **se queda con la llamada** y el cuerpo propio de `FN` se salta. Cualquier
otro valor de retorno deja que `FN` se ejecute como siempre. Los nombres `Obj.method` funcionan
igual.

```lua
--#skip-fn expensive_effect
--#hook-fn draw_hud=my_hud_hook

function expensive_effect(t) ... end   -- compilada como: function expensive_effect(t) end

function my_hud_hook(label)            -- se llama primero, con el argumento de draw_hud
    return label == "HIDE"             -- true: el cuerpo de draw_hud se salta
end

function draw_hud(label)
    print(8, 8, label)
end
```

[`examples/ch16-advanced/skip_hook_demo.lua`](examples/ch16-advanced/skip_hook_demo.lua)
es el programa completo. Ambas opciones también se pueden dar en la línea de
comandos (`v32lua --help` las lista como equivalentes a las indicaciones).

Usos típicos: silenciar una función mientras perfilas el resto de un cartucho
(`--skip-fn`), medir lo que cuesta una función o sustituir una función en
código que no quieres editar por un gancho (*hook*) que gestiona algunas llamadas por sí mismo
(`--hook-fn`). Como la llamada sigue ocurriendo, el coste es una llamada y un
retorno, no cero.

## Interoperabilidad con C (V32FFI)

> [!NOTE]
> En el momento de escribir esto la **FFI está especificada pero no implementada**:
> el compilador tiene un cargador para las líneas marcadoras `;;FFI name, arity` de
> una biblioteca de C enlazada, pero nada lo llama, y el lector de las
> líneas de disposición de memoria descritas abajo aún no está escrito. Toma esta
> sección como una visión general del plan, y lee
> [`doc/V32FFI.md`](https://github.com/wedge1020/v32lua/blob/main/doc/V32FFI.md)
> para el texto oficial y actualizado.

**V32FFI** es el plan para llamar desde Lua a funciones de C, compiladas por
[v32cc](https://github.com/wedge1020/v32cc) (el compilador de C para Vircon32 que usa
esta familia de proyectos), sin despacho dinámico. Las ideas:

* **Convención de llamada.** Las funciones de C se exportan como etiquetas de ensamblador
  con un guion bajo delante (`select_texture` se convierte en
  `_select_texture`). Los argumentos se apilan de derecha a izquierda, el llamador
  limpia la pila y el resultado está en `R0`. Un nombre de Lua con puntos como
  `Graphics.draw_region` se resuelve como `_Graphics_draw_region`.
* **La conversión de argumentos (*marshalling*) se rige por el tipo del parámetro de C**, no por los bits de etiqueta: un `int`
  se convierte con `CFI` al entrar y con `CIF` al salir, un `float`
  pasa sin cambios (un número de Lua ya es un float32), un `bool` es una
  comprobación de etiqueta, y un puntero (una tabla o una cadena en RAM) es su dirección de RAM en bruto.
  Un argumento final que falte se rellena con 0, ya que C no tiene `nil`.
* **Memoria.** C y Lua comparten una RAM, así que la disposición cambia con la
  FFI: C se queda con la parte baja de la RAM (la palabra 0 es el puntero nulo de C, las globales de C
  empiezan en la palabra 1), el montón de C vive dentro de una reserva, y **todas las
  palabras de v32lua, incluida `HEAP_POINTER`, se mueven por encima de la reserva**
  («base de Lua»). v32cc escribe el tamaño de su parte en el `.asm` enlazado
  (`;;FFI_MAX_MEM`, `;;FFI_C_HEAP`) y v32lua lo lee al compilar.
* **Valores retenidos entre llamadas.** Una tabla, cadena o clausura de Lua que se pasa a
  C se *presta* durante la llamada. C solo puede quedársela después si se
  creó *fuera* de toda arena abierta, porque `arena.release` la liberaría
  por debajo de C. Con `--gc-check`, una llamada a una función de C declarada como
  que conserva su argumento lo comprueba. C nunca libera ni reserva en el montón
  de Lua, y quedarse sin memoria en C muestra la misma pantalla roja.

Las marcas de arena son números normales y no cruzan la frontera.

## Consejos de rendimiento

Se basan en el código que el compilador genera hoy (en el momento
de escribir esto), no en el folclore. Usa `system.cycles()` para medir; el presupuesto
es de **250.000 ciclos por fotograma** (consulta las
[notas sobre el hardware](../asmref.es.md#trampas-y-detalles-del-hardware)).

**Llama directamente a funciones globales con nombre.** Una llamada a una función global
que el compilador conoce por su nombre se convierte en un `CALL __function_NAME` directo con
los argumentos apilados. Estas *no* son directas:

* una función almacenada en una tabla (`obj.update()`, `Module.f()`, `obj:m()`),
  que hace una búsqueda en la tabla y luego `__builtin_exec`, que valida la
  etiqueta del valor y salta (una clausura además apila sus upvalues);
* una función guardada en una variable (`local f = g; f()`), un callback;
* una clausura.

Para código que se ejecuta miles de veces por fotograma, prefiere una función normal
(`update_ball()`) a un método o a un campo de tabla, y saca `local update =
World.update` fuera del bucle si tienes que usar la tabla.

**Las funciones diminutas se expanden en línea.** Una función cuyo cuerpo es un único
`return <expression>` de como mucho 16 nodos del AST (sin bucles, sin
recursividad sobre sí misma) se expande en el punto de llamada cuando cada argumento es una
expresión simple (un literal, un nombre de variable o aritmética sencilla). En
[`perf_demo.lua`](examples/ch16-advanced/perf_demo.lua), `sq(a) + sq(b)`
dentro de `dist2` compila sin ninguna llamada a `sq`, mientras que
`--no-inline` recupera ambas llamadas; `dist2`, que no es diminuta, es un
`CALL` directo. Así que escribe pequeñas funciones auxiliares con libertad (`function sq(x) return x*x
end`); no cuestan nada.

**Locales y globales.** Una local es una ranura de la pila (`[BP - n]`) y una global
una palabra fija (`[var_name]`); cada una es una carga o un almacenamiento, así que ninguna es
«lenta». Prefiere locales dentro de los bucles porque mantienen los valores fuera del
estado global, acortan los rangos de vida y son lo que `v32opt -O2` puede promover
a registros y lo que describen las pistas de bucle (`;@loop`). Hay 14
registros utilizables (`R0` a `R13`); las expresiones que necesitan más se desbordan a la
pila.

**El acceso a puertos es gratis.** `ioports.gpu.x = v`, `ioports.inp.left`,
`ioports.tim.frames` y los demás compilan a un único `OUT` o `IN`
(más una conversión float/entero donde el puerto es entero). No hay
tabla, ni llamada. Un literal asignado a un puerto entero se convierte en tiempo de
compilación. El compilador reconoce los puertos por su ruta escrita completa: crear un alias de uno
(`local g = ioports.gpu; g.x = 5`) compila, pero como búsquedas normales en tablas,
no como escrituras en puertos (lo comprobé en el código generado), así que escribe siempre
los puertos completos.

**Los números son baratos, todo lo demás no.** La aritmética es la propia instrucción
de coma flotante de la CPU detrás de una comprobación en línea de «¿es un número?»; la
llamada a `__arith_coerce` que la sigue es el camino lento para una cadena numérica.
Mantén los operandos numéricos. Compara números, no cadenas, para el estado. El `==`
de cadenas compara *contenidos*.

**Tablas.** `t[i]` con una clave entera dentro de la parte de array se lee
en línea. Una lectura de campo `t.name` sondea el bloque hash en línea cuando acierta. Un
`for` numérico evalúa su límite una vez, así que `for i = 1, #t` está bien, pero
`while i <= #t` llama a la rutina de longitud en cada iteración. Una tabla con
metatabla siempre usa la rutina de búsqueda general para una clave que falta (esto
es lo que es la búsqueda de métodos). Dimensiona las tablas de antemano y reutilízalas
([capítulo 13](13-memory-and-arenas.es.md)).

**La reserva de memoria es el principal coste oculto.** Cada `..`, `tostring`,
constructor `{...}`, clausura y método de cadena reserva memoria, consume el tiempo
del asignador y por defecto nunca devuelve la memoria (una arena o
el [recolector](13-memory-and-arenas.es.md#elegir-un-modo-de-montón) sí lo hacen). La
solución es la misma que para la memoria: reserva en `init()`, reutiliza y pasa a
`print` el número en lugar de construir una cadena.

**Dibuja menos.** La GPU puede dibujar 2.073.600 píxeles por fotograma (9 pantallas);
cada dibujo cuesta el ancho x alto de la región, más un 15 % si tiene zoom y un 25 %
si está rotado, limpiar la pantalla cuesta media pantalla, y pasado el presupuesto
todo se descarta en silencio durante ese fotograma. `ioports.gpu.pixels`
muestra lo que queda. `spr()` comprueba su escala y su ángulo en cada llamada y
elige el más barato de los cuatro dibujos de la GPU, así que no pases escala ni ángulo
si no los necesitas. `rectfill` es un único dibujo. Un sprite de fondo a pantalla completa
en cada fotograma cuesta una pantalla entera del presupuesto; usa `clear` (media
pantalla) o un sprite más pequeño.

**Las operaciones de bits** sobre números enteros por debajo de 2^24 (desplazamientos de 0 a 7 para
`<<`, de 0 a 31 para `>>`) se calculan en línea; los operandos mayores o negativos
usan una llamada más lenta al entorno de ejecución.

**Deja que `v32opt` haga el resto.** `-L lua -O2` u `-O3` suelen dar una
mejora apreciable sin coste en el código fuente ([más arriba](#el-optimizador-v32opt)).

## NaN-boxing con algo de detalle

Cada valor de Lua en v32lua es exactamente **una palabra de 32 bits**. Eso es
posible por cómo funcionan los floats de precisión simple IEEE 754: un float
cuyos 8 bits de exponente están todos a 1 (`0x7F800000`) es un infinito o un NaN,
y los bits restantes de un NaN quedan libres. v32lua nunca produce un
infinito ni un NaN con la aritmética (consulta más abajo), así que esos patrones de bits
quedan libres para llevar **otros tipos**.

* Un **número** es simplemente un float32: `FADD`, `FMUL`, etc. trabajan con él
  directamente, sin sacarlo de ninguna caja.
* Todo lo demás tiene todos los bits de exponente a 1; el **bit 31** dice si la
  carga útil es una dirección de RAM o de ROM, el **bit 22** si es una cadena o
  una tabla/función, y los **22 bits** bajos son la carga útil.

| Tipo | Etiqueta (`word & 0xFFC00000`) | Carga útil |
| --- | --- | --- |
| número | cualquier cosa que no sea una de estas | el propio float |
| cadena en ROM (un literal) | `0x7FC00000` | desplazamiento en la ROM de la cadena |
| función | `0x7F800000` | desplazamiento en la ROM del código; con el bit 21 (`0x00200000`) a 1, una clausura: la dirección de RAM / 2 de su registro |
| tabla | `0xFF800000` | dirección de RAM de la cabecera de la tabla |
| cadena en RAM (construida en tiempo de ejecución) | `0xFFC00000` | dirección de RAM (4 o más) |
| `nil` | `0xFFC00000` | 0 |
| `false` | `0xFFC00000` | 1 |
| `true` | `0xFFC00000` | 2 |
| (lápida, reservada) | `0xFFC00000` | 3 |

Las cadenas en RAM comparten etiqueta con `nil`/`false`/`true`; una carga útil por debajo de 4 es una
constante, y de 4 en adelante es una dirección real de cadena (el asignador nunca entrega
direcciones por debajo de 4).

La tabla es para el modo float. En [modo entero](#modo-entero---int) un
número es el propio entero y las etiquetas se mueven a `0x7F000000` (función),
`0x7F400000` (cadena en ROM), `0x7F800000` (tabla) y `0x7FC00000` (cadena en
RAM, `nil`, `false`, `true`), con las mismas cargas útiles.

Lo que esto te da:

* **Un valor es una palabra.** Se mueve con un `MOV` a un registro, una ranura
  de la pila, una entrada de tabla o una global, y una ranura de tabla es una palabra.
* **Las comprobaciones de tipo son una máscara y una comparación.** `type()`, `#`, `tostring()`
  y la indexación de tablas despachan según `word & 0xFFC00000`. La igualdad es casi siempre
  una comparación de patrones de bits; solo las cadenas necesitan más (se comparan por
  contenido).
* **La veracidad** solo se comprueba contra `nil` y `false`: `0` y `""` son
  verdaderos, como en Lua.

Lo que se deriva de ello (los límites):

* **Cargas útiles de 22 bits.** La RAM tiene exactamente 4M palabras, así que cabe cualquier
  dirección de RAM. Una dirección de ROM se guarda como desplazamiento y el bit de página se vuelve
  a añadir al usarla, lo que restringe **dónde pueden estar los datos de la ROM**: las cadenas
  en ROM y el código de las funciones deben estar en las primeras 4M palabras (16 MB) de la ROM
  del programa, y como una clausura es una etiqueta de función con el bit 21 a 1, *el código de
  las funciones normales debe estar en las primeras 2M palabras* (8 MB). Las texturas y
  los sonidos no cuentan. El vector de entrada comprueba ambos límites al arrancar y
  muestra `CART ERROR: PROGRAM CODE EXCEEDS 2M ROM WORDS` o `... DATA
  EXCEEDS 4M ROM WORDS` en lugar de comportarse mal. Los cartuchos reales se quedan muy lejos de
  esto. Los mapas de tiles sí cuentan: un mapa de tiles son datos en la ROM del programa, una
  palabra por celda.
* **Los números son float32.** 24 bits significativos: los enteros son exactos hasta
  2^24 = 16.777.216, y no hay un tipo entero aparte (`--int` cambia
  float32 por enteros de 32 bits en todo el programa). Los contadores de
  fotogramas, las puntuaciones y las palabras de la tarjeta de memoria que pasen de ahí pierden precisión, y
  `0xDEADBEEF` se redondea.
* **Palabras en bruto que parecen valores.** Los colores empaquetados de `rgba()`,
  `color()` y `hex()` son palabras de 32 bits en bruto, no números de Lua, y un
  color cuyos bits altos resulten ser `0xFFC00000` *es* `nil` para el resto
  del programa. Guarda los colores como componentes y llama a `rgba()` donde
  dibujes.
* **Ni infinito ni NaN.** La aritmética que produciría uno devuelve en su lugar un
  valor finito, porque se leería como un valor etiquetado:
  `x / 0` es más o menos `math.huge`, `x % 0` es 0, `math.log(0)` es
  menos `math.huge`, `math.sqrt(-4)` es 0, `math.acos` limita su
  argumento. (El propio hardware lanza un error de CPU en algunos de estos casos).
* **Las cadenas son una palabra por carácter**, con un cero de terminación. Cuestan
  4 bytes por carácter; una cadena de 100 caracteres son 101 palabras.
* **Las listas de varios valores están limitadas a 32 valores** (retornos, `...`,
  `unpack`); los que sobran se descartan.

El razonamiento completo a nivel de bits (y las alternativas consideradas para los límites
de la ROM, como *pools* de cadenas cercanas/lejanas y trampolines) está en
[`doc/NaN_boxing.md`](https://github.com/wedge1020/v32lua/blob/main/doc/NaN_boxing.md)
y en
[`doc/FEATURES.md`](https://github.com/wedge1020/v32lua/blob/main/doc/FEATURES.md).

## Límites y hoja de ruta

Del README del proyecto («Roadmap / Not Yet Implemented»), en el momento de
escribir esto. Son carencias conocidas y deliberadas, no errores:

* **Errores y llamadas protegidas:** no hay `pcall`, `error` ni `assert`.
* **Cadenas:** no hay `string.match` ni `gmatch`; `string.format` no se puede
  usar como método (`("%d"):format(x)` es un error de compilación: usa
  `string.format(...)`).
* **Metatablas:** `__index`, `__newindex`, `__call`, `__tostring`,
  `__len` y `__metatable` funcionan; los eventos aritméticos, de comparación y de
  concatenación (`__add`, `__eq`, `__lt`, `__concat`, `__unm`, ...)
  no.
* **Funciones:** no hay `select()`, y `next()` no se puede llamar como
  función (`pairs()` funciona). No hay corrutinas. Las listas de varios valores están limitadas
  a 32 valores.
* **Los operadores de bits** trabajan sobre palabras de 32 bits de números float32: un
  resultado con más de 24 bits significativos se redondea, `x << 32` y
  los desplazamientos mayores difieren de los enteros de 64 bits de Lua, y `>>` de un número negativo
  también difiere.
* **La recolección de basura** es opcional. El montón por defecto es un asignador por incremento (*bump allocator*)
  que solo recicla los bloques que una tabla en crecimiento deja pequeños; `--gc arena` y `--gc
  marksweep` liberan más ([capítulo 13](13-memory-and-arenas.es.md)). El
  recolector detiene el programa mientras trabaja (no hay modo incremental),
  y no hay tablas débiles ni finalizadores `__gc`.
* **La interoperabilidad con C** está especificada, no implementada (más arriba).
* **Falta todavía un diagnóstico de ámbito**: una `local` declarada en un
  bloque fuera de toda función a nivel de chunk (un `do ... end` suelto, o el cuerpo de un
  `if`/`while`/`for` en el nivel superior del archivo) puede ser leída por una
  función más adelante sin que el compilador lo compruebe. Mantén las locales de nivel superior
  en el nivel superior.
* **Capas de compatibilidad.** PICO-8 y TIC-80 tienen cada una sus propias carencias
  (PICO-8: `pal`/`palt` no hacen nada y dan un aviso, no hay `clip`, `pget`
  ni carga de varios cartuchos; TIC-80: `tri`, `elli`, `clip`, `font`, y
  escribir en la pantalla, la paleta o los registros de sonido mediante `poke` no tiene
  efecto visible). Están listadas en los capítulos de la API y en
  [`doc/PICO8.md`](https://github.com/wedge1020/v32lua/blob/main/doc/PICO8.md)
  y
  [`doc/TIC80.md`](https://github.com/wedge1020/v32lua/blob/main/doc/TIC80.md).
* **El teclado y el ratón** solo existen con un adaptador de hardware v32io o con el
  emulador modificado ([capítulo 8](08-input.es.md)).

Cosas que *no* son límites de v32lua sino de la consola: 4M palabras de
RAM, 250.000 ciclos y unos 2 millones de píxeles de GPU por fotograma, y una tarjeta de memoria
de 256k palabras.

Para la lista completa y actualizada, lee la sección de hoja de ruta del README y el
`CHANGELOG.md` de la versión que uses, ambos en el
[repositorio de v32lua](https://github.com/wedge1020/v32lua).

Aquí termina la guía. Los capítulos de referencia son la siguiente parada
cuando necesites una firma exacta: la
[referencia de la API nativa](api/native-api.es.md).

---

← [15. Bibliotecas y estructura del proyecto](15-libraries-and-structure.es.md) · [Índice](README.es.md) · [A. API nativa](api/native-api.es.md) →
