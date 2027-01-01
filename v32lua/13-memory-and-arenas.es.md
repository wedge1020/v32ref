[English](13-memory-and-arenas.md) | **Español** | [Français](13-memory-and-arenas.fr.md)

# 13. Memoria, arenas y el recolector de basura

Todo programa en Lua que se ejecuta durante más de unos minutos tiene
que responder a una pregunta: ¿adónde va la memoria? El Lua real
responde con un recolector de basura. v32lua no ejecuta ninguno salvo
que se lo pidas. Este capítulo explica cómo está organizada la RAM de
Vircon32, qué reserva memoria y qué no, qué hace el reservador por
defecto, cómo el modo **arena** opcional (`--gc arena`) te permite
liberar grupos enteros de objetos en unas pocas instrucciones, y qué hace
y cuánto cuesta el **recolector de basura** opcional (`--gc marksweep`).
Termina con los hábitos que mantienen plano el montón de un juego.

Describe v32lua `20270101-release`. La gestión del montón es un área que
cambia entre versiones, así que los recuentos exactos de palabras de más
abajo son "en el momento de escribir esto"; las reglas son estables.

## Contenido

- [El mapa de la RAM](#el-mapa-de-la-ram)
- [Qué reserva memoria y qué no](#qué-reserva-memoria-y-qué-no)
- [El reservador por defecto](#el-reservador-por-defecto)
- [Elegir un modo de montón](#elegir-un-modo-de-montón)
- [Quedarse sin memoria](#quedarse-sin-memoria)
- [El modo arena](#el-modo-arena)
- [Patrón: una arena por fotograma](#patrón-una-arena-por-fotograma)
- [Patrón: una arena por nivel](#patrón-una-arena-por-nivel)
- [Anidamiento, y el orden de las marcas](#anidamiento-y-el-orden-de-las-marcas)
- [El peligro de las referencias colgantes](#el-peligro-de-las-referencias-colgantes)
- [Lo que el entorno de ejecución protege por ti](#lo-que-el-entorno-de-ejecución-protege-por-ti)
- [`--gc-check`](#--gc-check)
- [El recolector de basura: `--gc marksweep`](#el-recolector-de-basura---gc-marksweep)
- [Medir el montón](#medir-el-montón)
- [Estrategias que mantienen plano el montón](#estrategias-que-mantienen-plano-el-montón)
- [Referencia rápida](#referencia-rápida)

## El mapa de la RAM

Vircon32 tiene 4.194.304 palabras de RAM (4M palabras, 16 MB),
direccionadas de `0x00000000` a `0x003FFFFF` (mira el
[mapa de memoria](../asmref.es.md#mapa-de-memoria-de-vircon32)). La unidad es la
*palabra*: 32 bits, y exactamente el tamaño de un valor de Lua en v32lua
(mira [NaN-boxing](16-advanced-features.es.md#nan-boxing-con-algo-de-detalle)).
Todo lo que sigue se cuenta en palabras, no en bytes.

v32lua organiza la RAM así:

```text
0x00000000  word 0     HEAP_POINTER   the current top of the heap
            words 1-2  FTOA_SCRATCH_PTR_A / _B   number-to-text buffers
            words 3..  runtime state (print state, gamepad state,
                       multi-value return buffer, caches ...)
                       your globals: one word each
                       the free-list words (23) and, in arena mode,
                       the arena words (19), in marksweep mode
                       the collector's words (7)
HEAP_START  ------------------------------------------------------
            the heap, growing UP    tables, RAM strings, closures
                  |
                  v
                  ... free space ...
                  ^
                  |
            the stack, growing DOWN   call frames, locals, spills
0x003FFFFF  ------------------------------------------------------
            (the stack starts here at reset)
```

```mermaid
flowchart TB
    A["0x00000000: HEAP_POINTER, palabras auxiliares"]
    B["estado del entorno de ejecución y tus globales"]
    C["palabras de listas libres, de arena o del recolector (--gc)"]
    D["HEAP_START: el montón crece hacia arriba"]
    E["espacio libre"]
    F["la pila crece hacia abajo"]
    G["0x003FFFFF: cima de la pila al reiniciar"]
    A --> B --> C --> D --> E --> F --> G
```

Algunos hechos que se derivan de esto:

* **Las globales son fijas.** Cada variable global es una palabra en una
  dirección fijada al compilar. Un `local` del nivel del bloque principal
  (un `local` fuera de cualquier función) se promueve a global, así que
  también vive aquí. `HEAP_START` se calcula después de generar todo el
  código; en un programa pequeño está aproximadamente en las palabras
  150 a 170 (por ejemplo, `0x9A` en `pool_demo.lua` y `0xAA` en
  `frame_arena.lua`, que además tiene las palabras de la arena). Con
  `--gc marksweep` está como mínimo en la palabra 256.
* **Las locales y los marcos de llamada viven en la pila**, no en el
  montón. Se liberan automáticamente cuando la función retorna.
* **El montón y la pila crecen el uno hacia el otro.** El reservador se
  niega a entregar un bloque que quedaría a menos de 1.024 palabras del
  puntero de pila actual (mantiene ese hueco como margen de seguridad), y
  en su lugar va a la pantalla de falta de memoria. Hasta donde muestra
  el código fuente, esa comprobación en la reserva es el *único* sitio
  donde se examina la profundidad de la pila: una recursión desbocada no
  se notifica como tal y puede sobrescribir datos del montón antes de
  que ninguna reserva lo note.
* **La ROM está en otro sitio.** Tu código, los literales de cadena y los
  datos de los mapas de tiles están en la ROM del cartucho, en
  `0x20000000` y por encima, no en la RAM. No cuestan nada de RAM.
* **La palabra 0 contiene la cima del montón.** `arena.mark()` devuelve
  exactamente ese número; `arena.used()` es ese número menos
  `HEAP_START`.

Con la capa de interoperabilidad con C (mira el
[capítulo 16](16-advanced-features.es.md#interoperabilidad-con-c-v32ffi)) la disposición
cambiará (C se queda con la parte baja de la RAM y v32lua empieza por
encima de una reserva). Esa función todavía no se puede usar en el
momento de escribir esto, y todo lo de este capítulo describe la
disposición sin ella.

## Qué reserva memoria y qué no

El montón contiene tres tipos de objeto: **tablas**, **cadenas en RAM**
y **clausuras**. Todo lo demás es gratis.

| Operación | ¿Reserva? | Notas |
| --- | --- | --- |
| Números, booleanos, `nil` | no | Una palabra, guardada en su sitio. |
| **Literales** de cadena (`"GAME OVER"`) | no | Viven en la ROM, sin duplicados. Pasarlos y guardarlos es gratis. |
| Funciones normales (`function f() end`) y las llamadas a ellas | no | Un valor de función es una dirección de la ROM. Las llamadas, los retornos y las locales usan la pila. |
| Lecturas y escrituras de `ioports.*`, `btn()`, `spr()`, `rectfill()`, `print(x, y, n)` | no | Se compilan a instrucciones de puertos o a llamadas al entorno de ejecución que usan búferes fijos. `print` de un número pasa por un búfer auxiliar compartido. |
| `{}` | sí | Una cabecera de 5 palabras (indicadores, longitud, puntero al array, puntero al hash, metatabla). |
| Primer elemento del array (`t[1] = x`) | sí | Un bloque de array nuevo: 8 palabras como mínimo, y luego duplicando (16, 32, ...). |
| Primera clave de cadena (`t.x = 1`) | sí | Un bloque hash: 2 + 2 x capacidad palabras, con capacidad 8 al principio (18 palabras, sitio para 4 claves), y luego duplicando (34, 66, ...). |
| Un constructor de tabla `{x = 1, y = 2}` | sí | La cabecera más los bloques que necesitan las entradas: 5 + 18 = 23 palabras para hasta 4 claves de cadena. |
| `a .. b`, `s = s .. c` | sí | Una palabra **por carácter** más un terminador: `"SCORE " .. 120` son 10 palabras. |
| `tostring(n)` | sí | Unas 5 palabras para un número típico (el entorno de ejecución devuelve la parte final no usada de su búfer). |
| Métodos de cadena que devuelven una cadena (`sub`, `upper`, `lower`, `rep`, `gsub`, `reverse`), `string.format` | sí | Las cadenas usan una palabra por carácter, así que las cadenas largas son caras. |
| Una clausura (un valor de función que captura una local) | sí | Un registro de 2 + (número de variables capturadas) palabras. |
| Una local capturada por una clausura | sí | Una caja de 1 palabra, reservada cada vez que se ejecuta la declaración de la local. |
| `memcard.title()`, `memcard.load_table()` | sí | Una tabla nueva en cada llamada. |
| `setmetatable(t, mt)` | no | Guarda un puntero en la quinta palabra de la cabecera. |
| Hacer crecer una tabla | sí, pero mira abajo | Se reserva el bloque nuevo, más grande, y el bloque viejo se devuelve a la lista libre. |

(Los recuentos de palabras son los de `--gc none` y `--gc arena`. Con
[`--gc marksweep`](#el-recolector-de-basura---gc-marksweep) cada bloque
ocupa 2 palabras más).

Hay dos consecuencias que vale la pena decir claramente.

Primera: **las cadenas no son baratas**. Una cadena en RAM cuesta una
palabra entera por carácter. Una línea del HUD construida en cada
fotograma con `..` cuesta diez o veinte palabras *por fotograma* en el
modo por defecto, y la memoria nunca se devuelve. A sesenta fotogramas
por segundo, cinco líneas así son unas 4.800 palabras por segundo; un
montón de 4M palabras se llenaría en unos quince minutos. (Es una
ilustración con números redondos, no una medición).

Segunda: **los números son gratis**. Cuando un valor pueda ser un
número, haz que sea un número. Un estado `STATE_PLAYING = 2` no cuesta
nada; un estado `"playing"` tampoco cuesta nada (es un literal en ROM),
pero `"play" .. "ing"` sí.

> [!TIP]
> Para dibujar una etiqueta y un número, llama a `print` dos veces
> (`print(8, 8, "SCORE")`, `print(72, 8, score)`) en lugar de
> `print(8, 8, "SCORE " .. score)`. `print` formatea un número a través
> de un búfer compartido y no reserva nada; el `..` reserva una cadena
> nueva en cada fotograma.

## El reservador por defecto

Sin opciones (`--gc none`), el montón es un **reservador por incremento
de puntero** (*bump allocator*) con una pequeña capa de reciclaje.
Entender ambas partes elimina casi todo el misterio.

**Incremento.** `HEAP_POINTER` (la palabra 0 de la RAM) contiene la
dirección de la primera palabra libre. Para reservar `n` palabras, el
entorno de ejecución (`__malloc` en `src/runtime/memory.s`) comprueba
que `HEAP_POINTER + n` queda más de 1.024 palabras por debajo del
puntero de pila, y luego devuelve el `HEAP_POINTER` antiguo y le suma
`n`. Son una docena de instrucciones. En este camino nunca se busca,
divide ni fusiona nada.

**Reciclaje.** Lo único que el entorno de ejecución *sí* libera es la
basura que conoce con certeza: cuando una tabla se queda pequeña para su
bloque de array o de hash, el bloque viejo va a una **lista libre**
(`__mfree`), y `tostring` devuelve la parte final no usada de su búfer
de números. La siguiente reserva, de cualquier tipo (una cadena, una
tabla, una clausura), mira primero en las listas libres:

* los bloques libres se guardan en 22 clases de tamaño (la clase k
  contiene bloques de 2^k a 2^(k+1)-1 palabras);
* toma el primero de los cuatro primeros bloques de su propia clase que
  sea lo bastante grande; si no, la cabeza de la siguiente clase mayor
  no vacía; si no, incrementa el puntero;
* un bloque tomado de la lista se divide, y un resto de dos palabras o
  más vuelve a la lista de su clase.

El efecto: una tabla que crece de elemento en elemento hasta 64
elementos cuesta unas 75 palabras de montón en lugar de unas 128, porque
se reutilizan los arrays de 8, 16 y 32 palabras que va dejando atrás. El
coste de esta función son 23 palabras de RAM y unas dos instrucciones
por reserva hasta que se ha liberado algo.

Lo que **no** se recicla: una tabla, cadena o clausura a la que
simplemente dejas de hacer referencia. En este modo nada la busca, así
que se queda en el montón hasta que se reinicia la consola.

```mermaid
flowchart LR
    S["petición de reserva: n palabras"] --> Q{"¿listas libres vacías?"}
    Q -- sí --> B["incrementa HEAP_POINTER en n"]
    Q -- no --> F{"¿hueco encontrado en una clase de tamaño?"}
    F -- sí --> T["toma y divide el bloque"]
    F -- no --> B
    B --> C{"¿HEAP_POINTER + n a menos de 1024 palabras de SP?"}
    C -- sí --> O["pantalla de falta de memoria"]
    C -- no --> R["devuelve el HEAP_POINTER antiguo"]
```

## Elegir un modo de montón

`--gc none`, el reservador descrito arriba, es uno de tres modos. Un
programa usa uno de ellos, elegido con `--gc MODE` o con una indicación
`--#gc MODE` (la línea de órdenes manda sobre la indicación):

| Modo | Qué libera | Qué cuesta | Adecuado para |
| --- | --- | --- | --- |
| `none` (por defecto) | los bloques que una tabla al crecer ha dejado pequeños | nada | juegos que reservan al arrancar y reutilizan |
| [`arena`](#el-modo-arena) | todo lo creado desde una marca, cuando *tú* lo dices | unas pocas instrucciones por marca y liberación, sea cual sea la cantidad; una regla que seguir | basura con una vida útil conocida: un fotograma, un nivel |
| [`marksweep`](#el-recolector-de-basura---gc-marksweep) | lo que el programa ya no puede alcanzar, por sí solo | una pausa de vez en cuando, 2 palabras por bloque | programas donde las vidas útiles son difíciles de seguir, ports, prototipos |

El modo por defecto no es un recolector por dos motivos que se derivan
de la máquina. Un recolector tiene que mirar cada palabra viva, y
250.000 ciclos por fotograma no dan para mucho cuando los datos vivos
son grandes. Y la pausa cae en un fotograma que no has elegido tú,
mientras que un juego quiere que cada fotograma cueste más o menos lo
mismo.

Lo que suele tener un juego de consola en su lugar es *estructura*: las
cosas nacen en puntos conocidos (empieza un nivel, empieza un fotograma)
y mueren juntas (termina el nivel, termina el fotograma). Eso es
exactamente lo que aprovecha una arena. Cuando tus datos no tienen esa
forma, usa el recolector.

## Quedarse sin memoria

Cuando no se puede satisfacer una reserva, `__malloc` salta al
manejador de falta de memoria. Nunca devuelve 0 a quien llama, así que
no hay ningún caso en que una reserva fallida corrompa algo en
silencio. El manejador borra la pantalla a rojo oscuro e imprime, con la
fuente de la BIOS:

```text
V32LUA PANIC
RUNTIME ERROR: OUT OF MEMORY -- HEAP WORDS USED:
<number>
```

y después espera para siempre (`WAIT` en un bucle). El número es el
valor actual de `HEAP_POINTER`, una dirección absoluta de la RAM, así que
incluye las palabras por debajo de `HEAP_START`. Si ves esta pantalla en
un juego que llevaba un rato ejecutándose, tienes una fuga (una reserva
en un camino que se ejecuta en cada fotograma; con `--gc marksweep`,
algo que no para de crecer y sigue referenciado); si la ves al empezar
un nivel, has construido algo demasiado grande.

El mismo estilo de pantalla se usa para los demás errores en tiempo de
ejecución: `ATTEMPT TO CALL A NON-FUNCTION VALUE`, `ATTEMPT TO INDEX A
NON-TABLE VALUE`, los errores del `for` numérico, los errores de arena
de más abajo y los mensajes `CART ERROR` de la comprobación de arranque.
No hay `pcall`; un error en tiempo de ejecución termina el programa.
Consulta el [capítulo 16](16-advanced-features.es.md#depuración) para saber
cómo encontrar la línea del código fuente.

## El modo arena

Compila con `--gc arena` (o pon `--#gc arena` en el código fuente; la
línea de órdenes manda sobre la indicación) para obtener tres funciones:

```lua
local m = arena.mark()   -- abre una arena; devuelve un número
-- ... reserva libremente: cadenas, tablas, clausuras ...
arena.release(m)         -- libera todo lo reservado desde la marca m
arena.used()             -- palabras del montón en uso en este momento
```

Sin `--gc arena`, un programa que menciona `arena.*` no compila y da
`arena.mark() needs arena mode: compile with --gc arena or add a
--#gc arena hint`. (Una global o una tabla tuya llamada `arena` conserva
su nombre). Las funciones funcionan en todos los modos de API: nativo,
PICO-8 y TIC-80.

Lo que hacen, exactamente:

| Llamada | Efecto |
| --- | --- |
| `arena.mark()` | Apila la cima actual del montón (`HEAP_POINTER`) en una pequeña pila de marcas abiertas y la devuelve **como un número normal**. Son un puñado de instrucciones. |
| `arena.release(m)` | Busca `m` entre las marcas abiertas. Cierra esa marca y todas las abiertas después de ella, y devuelve `HEAP_POINTER` a `m`. Todo lo reservado desde entonces desaparece, en un solo paso; el tiempo no depende de cuánto se haya reservado. Devuelve `nil`. |
| `arena.used()` | `HEAP_POINTER - HEAP_START`, como número. Las palabras de las listas libres cuentan como usadas, porque la cima del montón no se ha movido. |

Reglas que impone el entorno de ejecución:

* Puede haber como mucho **16 marcas** abiertas a la vez. La
  decimoséptima detiene el programa con un `ARENA ERROR: TOO MANY OPEN
  arena.mark()s (16)` en rojo.
* `m` debe ser una marca **abierta**. Liberar algo que nunca fue una
  marca, o liberar la misma marca dos veces, se detiene con `ARENA ERROR:
  arena.release(m): m IS NOT AN OPEN MARK`.
* Como una marca es solo un número, puedes guardarla en cualquier sitio:
  en una local, una global, un upvalue o una tabla. No es una
  referencia a nada.

La arena no es un objeto; es una *cima del montón recordada*. Liberarla
hace retroceder el puntero del montón, y las siguientes reservas
sobrescriben las palabras liberadas. Por eso es tan barata, y también
por eso debes estar seguro de que nada sigue apuntando al rango liberado
(mira [el peligro](#el-peligro-de-las-referencias-colgantes)).

```mermaid
sequenceDiagram
    participant G as Código del juego
    participant H as Montón (HEAP_POINTER)
    Note over H: cima = 1000
    G->>H: m = arena.mark()
    Note over H: marcas = [1000], cima = 1000
    G->>H: construye una cadena de 10 palabras
    G->>H: construye una tabla de 2 campos (23 palabras)
    Note over H: cima = 1033
    G->>H: arena.release(m)
    Note over H: de nuevo cima = 1000, marcas = []
    G->>H: la siguiente reserva reutiliza de 1000 en adelante
```

## Patrón: una arena por fotograma

La victoria más fácil: abre una arena al principio del fotograma y
libérala al final. Todas las cadenas, tablas y clausuras que creó el
fotograma desaparecen, y el montón tiene exactamente el mismo tamaño al
principio de cada fotograma.

```lua
--#gc arena

function game_loop()
    local m = arena.mark()

    ioports.gpu.clear("black")
    print(8, 8, "SCORE " .. score)       -- cadena temporal

    arena.release(m)
end
```

El programa completo es
[`examples/ch13-arenas/frame_arena.lua`](examples/ch13-arenas/frame_arena.lua):

<details>
<summary>frame_arena.lua</summary>

```lua
--#title "Ch13: per-frame arena"
--#gc arena

-- El uso más sencillo de una arena: todo lo que reserva un fotograma (aquí,
-- las cadenas construidas para el HUD) se libera al final de ese fotograma, así
-- que el montón tiene el mismo tamaño al principio de cada fotograma.

score  = 0          -- los números nunca reservan: se pueden guardar en cualquier sitio
frames = 0
base   = 0          -- montón en uso antes del primer fotograma

function init()
    ioports.gpu.clear("black")
    base = arena.used()
end

function game_loop()
    local m = arena.mark()          -- abre la arena del fotograma

    frames = frames + 1
    score  = score + 10

    ioports.gpu.clear("black")

    -- cada ".." crea una cadena nueva en RAM, y tostring() de un número también
    print(8,  8, "SCORE " .. score)
    print(8, 24, "FRAME " .. frames .. "  TIME " .. tostring(system.frames()))
    print(8, 40, "HEAP IN USE " .. arena.used())     -- crece mientras la arena está abierta

    arena.release(m)                -- un paso: todas esas cadenas desaparecen

    -- tras la liberación el montón vuelve a donde empezó el fotograma
    if arena.used() ~= base then
        print(8, 56, "LEAK")
    end
end
```

</details>

Compílalo con

```sh
v32lua --no-build-scripts -o frame_arena.asm frame_arena.lua
```

Hay tres detalles del programa que vale la pena observar.

* Los números `score` y `frames` son globales y se escriben en cada
  fotograma. No pasa nada: un número es un valor, no un puntero.
* `print(8, 40, "HEAP IN USE " .. arena.used())` muestra el montón
  *dentro* de la arena, que es mayor que `base`; la comprobación `LEAK`
  tras la liberación muestra que ha vuelto a `base`.
* La liberación es lo último del fotograma, pero **antes** de cualquier
  `WAIT`. `game_loop()` emite su `WAIT` después de retornar, así que ya
  no se necesita nada de lo creado por el fotograma.

> [!NOTE]
> Si tu función de fotograma deja trabajo en cola para más tarde (por
> ejemplo, el modo TIC-80 con `--tic80-commit` reproduce sus llamadas de
> dibujo después de que `TIC()` retorne), una cadena que pasaste a un
> `print` en cola debe sobrevivir a la liberación. En ese modo, libera la
> marca del fotograma *anterior* al principio del siguiente `TIC()`.
> Consulta
> [`doc/USAGE.md`](https://github.com/wedge1020/v32lua/blob/main/doc/USAGE.md#7-heap-management---gc)
> para ver el ejemplo.

## Patrón: una arena por nivel

Un nivel es la otra vida útil natural. Todo lo que se construye al
empezar el nivel (la lista de enemigos, la copia del mapa, las cadenas
generadas) vive hasta que el nivel termina. Una arena de fotograma se
anida dentro.

La trampa está en *desde dónde se hace referencia* a los datos del
nivel. Si guardas la lista de enemigos en una global, la global
sobrevive a la arena del nivel, que es exactamente la referencia
colgante de la sección siguiente. El patrón que funciona es mantener
los datos del nivel en **locales de una función que ejecuta el nivel
entero**, y devolver solo números:

```lua
function play_level(n)
    local level_mark = arena.mark()

    local enemies = {}                       -- vive en la arena del nivel
    for i = 1, 8 + n * 4 do
        enemies[i] = { x = i * 20, y = 40, alive = true }
    end

    while level_not_over do
        local frame_mark = arena.mark()      -- anidada: solo este fotograma
        -- ... actualizar y dibujar usando enemies ...
        print(8, 8, "LEVEL " .. n)           -- cadena temporal
        arena.release(frame_mark)
        system.wait()
    end

    arena.release(level_mark)                -- el nivel entero
    return n + 1                             -- solo sale un número
end
```

Esto necesita un `main()` que haga el bucle y llame él mismo a
`system.wait()`, en lugar del punto de entrada `game_loop()`, porque la
función del nivel tiene que permanecer en la pila de llamadas a lo largo
de los fotogramas (mira el [capítulo 6](06-game-loop-and-timing.es.md) para
los dos estilos de entrada). El programa completo es
[`examples/ch13-arenas/level_arena.lua`](examples/ch13-arenas/level_arena.lua).

<details>
<summary>level_arena.lua</summary>

```lua
--#title "Ch13: level + frame arenas"
--#gc arena

-- Dos arenas anidadas.  play_level() abre la arena del NIVEL: la tabla de
-- enemigos y cada enemigo que contiene viven ahí.  Dentro, cada fotograma abre
-- una arena de FOTOGRAMA para las cadenas que construye.  Nada creado en ninguna
-- de las dos arenas se guarda en una global: la lista de enemigos es una local
-- de play_level(), y de la función solo salen números normales.

kills = 0                -- un número: se puede guardar en una global sin riesgo

function play_level(n)
    local level_mark = arena.mark()

    local enemies = {}
    for i = 1, 8 + n * 4 do
        enemies[i] = { x = i * 20, y = 40 + (i % 5) * 30, alive = true }
    end
    local left = #enemies

    while left > 0 do
        local frame_mark = arena.mark()
        ioports.gpu.clear("black")

        for i = 1, #enemies do
            local e = enemies[i]
            if e.alive then
                e.x = e.x + 1
                if e.x > 600 then e.x = 0 end
                rectfill(e.x, e.y, e.x + 8, e.y + 8, rgba(255, 80, 80))
            end
        end

        if btnp(5) then                      -- A: quita un enemigo
            enemies[left].alive = false
            left = left - 1
            kills = kills + 1
        end

        print(8,  8, "LEVEL " .. n .. "  LEFT " .. left)
        print(8, 24, "KILLS " .. kills .. "  HEAP " .. arena.used())

        arena.release(frame_mark)            -- las cadenas del fotograma
        system.wait()
    end

    arena.release(level_mark)                -- el nivel entero
    return n + 1                             -- un número
end

function main()
    local level = 1
    while true do
        -- pantalla de título
        while not btnp(5) do
            ioports.gpu.clear("black")
            print(8, 8, "PRESS A TO PLAY LEVEL")
            system.wait()
        end
        level = play_level(level)
    end
end
```

</details>

Este programa compila con `--gc-check` y pasa limpio: la tabla de
enemigos es una local, los almacenamientos en `enemies[i]` y `e.x` están
dentro de la arena del nivel (el contenedor y el valor son ambos más
nuevos que la marca de la arena del fotograma, o el valor es un número),
y la única global que se escribe (`kills`) contiene un número.

## Anidamiento, y el orden de las marcas

Las marcas forman una pila. Tres reglas cubren casi todos los errores.

1. **Libera en orden inverso.** La marca que liberes debería ser la más
   interna de las abiertas. Liberar una marca externa *también cierra
   todas las marcas abiertas después de ella*, y libera su memoria.
   Liberar después una marca interna es entonces un error (`m IS NOT AN
   OPEN MARK`).
2. **Una arena abierta dentro de otra muere con ella.** Este es el error
   clásico:

   ```lua
   function game_loop()
       local fm = arena.mark()         -- arena del fotograma
       if need_new_level then
           level_mark = arena.mark()   -- ERROR: abierta DENTRO de la arena del fotograma
           build_level()
       end
       arena.release(fm)               -- libera también el nivel
   end
   ```

   Haz los cambios de nivel *antes* de abrir la arena del fotograma, o
   justo al principio del fotograma.
3. **Una marca es una dirección del montón, no una identidad.** Dos
   marcas tomadas sin nada reservado entre ellas son *el mismo número*.
   `arena.release(m)` cierra la marca abierta más interna con ese valor,
   así que liberar el mismo número dos veces cierra ambas una tras otra,
   y una doble liberación de un valor que coincida con otra marca
   abierta no se notifica. No confíes en el error "IS NOT AN OPEN MARK"
   para atrapar todas las dobles liberaciones.

```mermaid
flowchart LR
    A["marca de nivel L: cima = 5000"] --> B["datos del nivel construidos: cima = 5800"]
    B --> C["marca de fotograma F: cima = 5800"]
    C --> D["cadenas del fotograma: cima = 5900"]
    D --> E["liberar F: cima = 5800"]
    E --> F["liberar L: cima = 5000"]
```

## El peligro de las referencias colgantes

Liberar una arena hace que la memoria sea *reutilizable*; no la borra ni
avisa a nadie que todavía tenga un puntero a ella. Si un valor creado
dentro de la arena sigue siendo alcanzable desde algo que sobrevive a la
arena, después de la liberación esa referencia apunta a memoria que la
siguiente reserva sobrescribirá. Obtienes números basura, cadenas
equivocadas y cuelgues que aparecen lejos de la causa.

**La regla:** después de una liberación, nada que sobreviva a la arena
puede hacer referencia a un valor creado dentro de ella. "Sobrevive"
significa:

* una **global** (y recuerda que un `local` del nivel del bloque
  principal es una global),
* una **tabla creada antes** de la marca,
* un **upvalue** (una local capturada) declarado antes de la marca,
* una **local de una función externa** (una variable de quien llama).

"Valor creado dentro de ella" significa una tabla (incluida la que
devuelve `memcard.title()`), una cadena en RAM (cualquier cosa que salga
de `..`, `tostring`, `string.*`) o una clausura. Los números, los
booleanos, `nil`, los literales de cadena y las funciones normales son
siempre seguros.

Ejemplos concretos de lo que está mal:

```lua
last_message = ""

function game_loop()
    local m = arena.mark()
    local msg = "FRAME " .. system.frames()   -- cadena en RAM, en la arena
    last_message = msg                        -- MAL: una global apunta a ella
    arena.release(m)
    print(8, 24, last_message)                -- lee memoria liberada
end
```

```lua
enemies = {}                                  -- creada antes de cualquier arena

function spawn()
    local m = arena.mark()
    local e = { x = 10, y = 20 }              -- tabla en la arena
    enemies[#enemies + 1] = e                 -- MAL: una tabla más antigua la retiene
    arena.release(m)
end
```

```lua
function make_counter()
    local m = arena.mark()
    local n = 0
    local inc = function() n = n + 1 end      -- clausura, en la arena
    arena.release(m)
    return inc                                -- MAL: se devuelve hacia fuera
end
```

Y las versiones correctas: guarda un número, copia fuera lo que importa,
o no pongas ese código en una arena.

```lua
last_frame = 0                                -- BIEN: un número
function game_loop()
    local m = arena.mark()
    local msg = "FRAME " .. system.frames()
    last_frame = system.frames()              -- guarda el número en su lugar
    print(8, 8, msg)
    arena.release(m)
end
```

```lua
enemies = {}
for i = 1, 20 do enemies[i] = { x = 0, y = 0 } end   -- BIEN: antes de cualquier arena

function spawn(x, y)
    local m = arena.mark()
    local label = "E" .. x                    -- temporal, nunca se guarda
    local e = find_free_enemy()
    e.x, e.y = x, y                           -- BIEN: solo se guardan números
    arena.release(m)
end
```

```mermaid
flowchart LR
    subgraph before["antes de la liberación"]
        direction TB
        G1["global last_message"] --> S1["cadena en RAM en 1010 (dentro de la arena)"]
    end
    subgraph after["tras la liberación, siguiente reserva"]
        direction TB
        G2["global last_message"] --> S2["dirección 1010: ahora contiene palabras de otro objeto"]
    end
    before --> after
```

> [!WARNING]
> Las locales del nivel del bloque principal son globales. `local last =
> nil` al principio de un archivo es una palabra global de la RAM, y
> guardar ahí un valor de arena es el mismo error que guardarlo en `_G`.
> Solo las locales declaradas *dentro de una función* son posiciones de
> la pila.

El entorno de ejecución no puede evitar todos estos casos (mira
[qué se comprueba](#--gc-check)), y por eso los patrones de arena de
arriba mantienen los datos en locales de la función que es dueña de la
arena.

## Lo que el entorno de ejecución protege por ti

Hay dos situaciones que serían peligrosas en casi cualquier programa,
así que el entorno de ejecución las gestiona:

**Una tabla más antigua que crece dentro de una arena (fijación).** Este
es un código completamente normal:

```lua
bullets = {}                      -- creada antes de cualquier arena

function game_loop()
    local m = arena.mark()
    bullets[#bullets + 1] = new_bullet()   -- puede necesitar un bloque de array mayor
    arena.release(m)
end
```

`bullets` es más antigua que la arena, pero cuando se le queda pequeño
su array, el *bloque nuevo, más grande* se reserva dentro de la arena.
Si la liberación lo liberara, `bullets` apuntaría a palabras liberadas.
Por eso los bloques que pertenecen a una tabla más antigua que la arena
más interna se reservan con `__malloc_owned`, que los **fija** (*pin*):
mueve `ARENA_PIN_TOP` al final del bloque, y una liberación nunca baja la
cima del montón por debajo de él.

El precio es que la *otra* basura de la arena que queda por debajo del
bloque fijado sigue reservada: como mucho lo equivalente a una arena por
fijación, y como las tablas crecen duplicando, las fijaciones son raras
(alrededor de log2 del tamaño final). La fijación se mantiene el resto
de la ejecución: el código fuente nunca baja `ARENA_PIN_TOP`. Una clave
nueva en la parte hash de una tabla antigua se fija de la misma forma.
Lo mismo vale para los búferes de larga vida del propio entorno de
ejecución (la RAM emulada de PICO-8 y TIC-80, un mapa de tiles promovido
a RAM por `tilemap.set`): siempre están fijados.

> [!NOTE]
> Las balas de ese fragmento siguen siendo responsabilidad tuya: el
> *bloque del array* está protegido, pero si `new_bullet()` devuelve una
> tabla creada dentro de la arena, guardarla en `bullets` es una
> referencia colgante. El problema es el elemento, no el bloque. Crea las
> tablas de las balas antes de la arena (un pool, mira más abajo) y
> guarda números en ellas.

**Los búferes de número a texto.** Los dos búferes auxiliares de 48
palabras que usa el formateo de números se reservan al arrancar en modo
arena, no en el primer uso. Si no, casi todos los programas los crearían
dentro de su primera arena de fotograma, los fijarían, y con ellos
fijarían toda la basura de esa arena.

Otros dos comportamientos del modo arena que puedes notar:

* **La reutilización de bloques se pausa mientras hay una arena
  abierta.** Un objeto creado en una arena debe quedar por encima de la
  marca, o la liberación no lo liberaría. Así que mientras
  `ARENA_DEPTH > 0`, `__malloc` incrementa el puntero en lugar de buscar
  en las listas libres, y un bloque liberado dentro de una arena abierta
  no se pone en ninguna lista (la liberación lo libera de todos modos).
  Los bloques liberados por debajo de la marca más externa se reutilizan
  cuando no hay ninguna arena abierta.
* **`arena.used()` cuenta las palabras reutilizables.** La cima del
  montón no se ha movido, así que las palabras de una lista libre siguen
  contando como usadas.

## `--gc-check`

`--gc-check` (o `--#gc-check`) es una opción de desarrollo, válida solo
con `--gc arena` (si no, se ignora con un aviso). Hace que el compilador
emita una comprobación antes de cada almacenamiento que podría crear una
referencia colgante, y detiene el programa en el acto con una pantalla
roja:

```text
V32LUA PANIC
ARENA ERROR: A VALUE MADE IN THE OPEN ARENA
WAS STORED IN SOMETHING OLDER (--gc-check)
VALUE AT WORD:              <address of the value>
STORED INTO (0 = GLOBAL):   <address of the container, 0 for a global>
ARENA STARTS AT WORD:       <heap address where the arena the value belongs to begins>
```

**Cuándo salta exactamente.** La comprobación se hace **en tiempo de
ejecución, cuando se ejecuta el almacenamiento**, mediante una pequeña
rutina (`__arena_check_store` / `__arena_check_global` en `arena.s`) a
la que se llama antes de cada almacenamiento comprobado. Solo provoca el
pánico cuando se cumplen **todas** estas condiciones:

1. hay una arena abierta (se ha llamado a `arena.mark()` y no se ha
   liberado);
2. el **valor** que se guarda es un objeto del montón cuya dirección
   está en el inicio de una arena abierta o por encima, es decir, se
   reservó después de alguna de las llamadas a `arena.mark()` que siguen
   abiertas (la comprobación recorre todas las arenas abiertas, la más
   interna y las externas; antes de `20261128-dev` solo miraba la más
   interna). Los objetos del montón son las tablas, las cadenas creadas
   en tiempo de ejecución (una cadena en RAM) y las clausuras. Los
   números, los booleanos, `nil`, los literales de cadena (viven en ROM)
   y las funciones normales (una función sin variables capturadas) nunca
   son objetos y siempre pasan;
3. el **contenedor** está por debajo del inicio de la arena a la que
   pertenece el valor (o es una global, que siempre cuenta como más
   antigua): una global, una celda de upvalue, o una tabla cuya
   *cabecera* se reservó antes de la marca de esa arena.

Un almacenamiento cuyo contenedor se creó en la misma arena (o en una
más interna) pasa, ya que el contenedor desaparece no más tarde que el
valor. Ambos casos de abajo se comprueban: un valor de la arena interna
guardado en una tabla creada en la arena externa salta, y también lo
hace un valor de una arena *externa* guardado en una global mientras hay
una arena interna abierta (quedaría colgando al liberar la externa).
Antes de `20261128-dev` el segundo pasaba sin decir nada, porque solo se
miraba la arena más interna.

**Qué comprueba** (cada uno de estos llama a la comprobación antes de
escribir):

* los almacenamientos en globales (se comprueba el *valor*; guardar
  `nil` o un número en una global siempre está bien),
* las escrituras en upvalues (locales capturadas),
* todos los almacenamientos en tablas: `t[k] = v`, `t.k = v`, los
  constructores, `rawset`, `table.insert`, el `add()` de PICO-8; tanto
  el valor **como la clave** (`T[k] = 1` con una cadena de arena `k`
  salta),
* `setmetatable` (la metatabla).

**Qué no comprueba:**

* las locales normales: un almacenamiento en una variable local nunca se
  comprueba, así que no se detecta un valor de arena devuelto por una
  función, o pasado a una local de quien llama (es tarea del programa
  dejar de usarlo tras la liberación);
* los valores de arena entregados a C a través de la FFI (previsto: una
  marca `retains`),
* nada escrito con ensamblador en línea.

Se compilaron quince programas pequeños con `--gc arena --gc-check` y se
ejecutaron en v32sim para confirmar la lista. Los que se detuvieron en
la pantalla roja: una cadena de arena guardada en una global; una
clausura de arena guardada en una global; una cadena de arena guardada a
través de un upvalue; una tabla de arena guardada en una tabla creada
antes de la marca (`T.x = {}`); una cadena de arena usada como **clave**
en una tabla más antigua; `table.insert(T, {})` en una tabla más
antigua; `setmetatable(T, {})` con una metatabla creada en la arena; una
cadena de arena puesta en una tabla creada en una arena *externa*
mientras hay una interna abierta; y una tabla de una arena *externa*
guardada en una global mientras hay una arena interna abierta (la que
antes de `20261128-dev` pasaba en silencio). Los que se ejecutaron sin
detenerse: un número, `nil`, un literal de cadena o una función sin
capturas guardados en una tabla más antigua o en una global; un
almacenamiento sin ninguna arena abierta; un almacenamiento después de
`arena.release`; un valor guardado en una tabla creada dentro de la
misma arena; y una cadena de arena devuelta por una función a una local
de quien la llama.

Úsalo así: compila tu versión normal, luego una versión de desarrollo
con `--gc arena --gc-check`, y juégala de principio a fin. Una
infracción se detiene en el almacenamiento, no en la lectura posterior
de memoria liberada, así que la pantalla señala la línea responsable.
Cuesta una llamada en cada uno de esos almacenamientos (alrededor de un
9 % más de ciclos en un cartucho de PICO-8 con mucho uso de tablas,
según la documentación original), así que no lo publiques con ella.

[`examples/ch13-arenas/escape_demo.lua`](examples/ch13-arenas/escape_demo.lua)
contiene a propósito el primer ejemplo incorrecto de arriba:

```sh
v32lua --no-build-scripts --gc-check -o escape_demo.asm escape_demo.lua
```

construye un cartucho cuyo primer fotograma se detiene en el
almacenamiento `last_message = msg` con la pantalla de arriba. Sin
`--gc-check`, el mismo cartucho se ejecuta e imprime lo que haya en las
palabras liberadas.

> [!IMPORTANT]
> `--gc-check` es estricto por diseño: señala un valor creado en una
> arena abierta que se guarda en una global *aunque vuelvas a vaciar la
> global antes de la liberación*. Por eso el patrón de nivel de arriba
> mantiene sus datos en locales en lugar de en una global `enemies` que
> se pone a `nil` antes de la liberación: esa versión dispararía la
> comprobación en la asignación. Un patrón que no puede pasar
> `--gc-check` es un patrón que no puedes verificar, así que prefiere la
> forma que pasa.

## El recolector de basura: `--gc marksweep`

`--gc marksweep` (o `--#gc marksweep`) le da a v32lua lo que tiene el
Lua normal: las cadenas, tablas y clausuras a las que ya nada hace
referencia se liberan, y el programa no cambia. Es nuevo en v32lua
`20261213-dev` y funciona en todos los modos de API.

[`examples/ch13-arenas/gc_demo.lua`](examples/ch13-arenas/gc_demo.lua)
genera basura a propósito: una tabla nueva y varias cadenas en cada
fotograma, sin ninguna marca ni liberación.

<details>
<summary>gc_demo.lua</summary>

```lua
--#title "Ch13: the garbage collector"
--#gc marksweep

-- Basura por fotograma, como en frame_arena.lua, pero sin arena.mark() ni
-- arena.release(): el recolector encuentra por sí solo las cadenas y tablas
-- muertas y las libera al final de algún fotograma.

frames  = 0
trail   = {}            -- datos vivos: alcanzables desde una global, así que se conservan
last_kb = 0
runs    = 0             -- recolecciones vistas hasta ahora

function init()
    for i = 1, 60 do trail[i] = { x = 0, y = 0 } end
end

function game_loop()
    frames = frames + 1
    ioports.gpu.clear("black")

    -- basura a propósito: una tabla nueva en cada fotograma sustituye a una vieja ...
    trail[frames % 60 + 1] = { x = frames * 3 % 640, y = 120 + frames % 100 }
    for i = 1, #trail do
        local p = trail[i]
        rectfill(p.x, p.y, p.x + 4, p.y + 4, rgba(255, 200, 80))
    end

    -- ... y cada ".." crea una cadena nueva
    local kb = collectgarbage("count")           -- montón en uso, en KB
    if kb < last_kb then runs = runs + 1 end     -- ha bajado: se ha ejecutado el recolector
    last_kb = kb
    print(8,  8, "FRAME " .. frames)
    print(8, 28, "HEAP KB " .. math.floor(kb))
    print(8, 48, "COLLECTIONS " .. runs)
end
```

</details>

En el modo por defecto este programa perdería casi 60 palabras por
fotograma para siempre. Aquí el montón se va llenando durante un rato y
luego se limpia.

### Cuándo se ejecuta

* **Al final de un fotograma** (después de `game_loop()`, en
  `system.wait()`, después de `_update`/`_draw` o de `TIC()`), cuando el
  programa ha reservado desde la última recolección tantas palabras como
  seguían en uso tras ella, y al menos 65.536 palabras. Un programa que
  reserva poco se recolecta pocas veces: `gc_demo.lua`, más o menos cada
  940 fotogramas, es decir, cada 16 segundos.
* **Cuando una reserva no encuentra sitio.** Una recolección, y luego se
  vuelve a intentar la reserva. Solo si también falla aparece la
  [pantalla roja de falta de memoria](#quedarse-sin-memoria).
* **Cuando lo pides**, con `collectgarbage()`.

### `collectgarbage`

| Llamada | Efecto |
| --- | --- |
| `collectgarbage()`, `collectgarbage("collect")` | una recolección completa ahora; devuelve 0 |
| `collectgarbage("count")` | montón en uso, en KB de 1.024 bytes (256 palabras); los bloques libres no cuentan. Un número con decimales, o KB enteros en el [modo entero](16-advanced-features.es.md#modo-entero---int) |
| `collectgarbage("step")` | también una recolección completa; devuelve `true` |
| `collectgarbage("stop")` | no más recolecciones al final de un fotograma (una reserva que no encuentra sitio sigue recolectando) |
| `collectgarbage("restart")` | vuelve a haber recolecciones al final de cada fotograma |
| `collectgarbage("isrunning")` | `false` después de `"stop"`, `true` en otro caso |

La opción debe ser un literal de cadena, y las demás opciones de Lua
(`"incremental"`, `"generational"`, `"setpause"`, ...) son errores de
compilación. Sin el recolector, la propia llamada es un error:

```text
[Semantic Error] on line 1: collectgarbage() needs the collector: compile with --gc marksweep or add a --#gc marksweep hint
```

### Cómo funciona

El recolector **marca** y **barre**. El marcado empieza por las
*raíces*, que son todas las palabras fijas de la RAM por debajo del
montón (tus globales, las palabras propias del entorno de ejecución) y
toda la pila (las locales, y los registros, que apila primero). Una
palabra que parece una referencia a un bloque del montón marca ese
bloque, y las palabras de un bloque marcado se examinan de la misma
manera. Después el barrido recorre el montón una vez: las secuencias de
bloques sin marcar se convierten en bloques libres que reutilizan las
reservas posteriores, y una secuencia justo en la cima baja la cima del
montón.

De ahí se derivan tres cosas:

* **Nada se mueve.** Una tabla conserva su dirección toda su vida, así
  que las referencias siguen siendo válidas.
* **Es conservador.** No sabe qué palabras son referencias, así que una
  palabra que por casualidad parece la dirección de un bloque mantiene
  vivo ese bloque. Eso puede conservar algo de basura; nunca libera algo
  que esté en uso.
* **Cada bloque tiene una cabecera de 2 palabras** en este modo, que el
  recolector necesita para recorrer el montón. Una tabla vacía ocupa 7
  palabras en lugar de 5. El montón empieza en la palabra 256 o más
  arriba.

### Lo que cuesta una recolección

Depende mucho más de los datos **vivos** que de la basura. Medido en
v32sim con `collectgarbage()` en un programa de prueba, sin optimizar:

| Datos vivos | Modo de coma flotante | Modo entero (`--int`) |
| --- | --- | --- |
| casi nada | 9.100 ciclos | 10.700 ciclos |
| 10.000 números pequeños en 50 arrays (52 KB) | 348.000 ciclos, 1,4 fotogramas | 107.000 ciclos, 0,4 fotogramas |
| 500 tablas `{x, y, on}` (60 KB) | 429.000 ciclos, 1,7 fotogramas | 350.000 ciclos, 1,4 fotogramas |

En `gc_demo.lua` un fotograma normal tarda unos 21.000 ciclos y un
fotograma con recolección como mucho 162.000, así que ningún fotograma
llega tarde. Con los datos vivos de las dos últimas filas, una
recolección en modo de coma flotante hace que el juego se salte uno o
dos fotogramas.

La gran diferencia de la segunda fila es un atajo del modo entero, nuevo
en v32lua `20261215-dev`: un bloque se examina de ocho en ocho palabras,
y se salta un grupo cuya palabra más grande es demasiado pequeña para
ser una referencia. Un mapa de tiles o cualquier otro array de números
se recorre rápidamente. Las tablas con claves de cadena contienen
referencias que hay que examinar, así que ganan mucho menos. En modo de
coma flotante los bits de un número pueden ser tan grandes como los de
una referencia, así que no se puede saltar nada.

### Elegir el momento

Para que una pausa no caiga en plena acción, desactiva las recolecciones
de final de fotograma mientras importa y recolecta donde nadie note un
fotograma tardío:

```lua
--#gc marksweep

function play_level(n)
    collectgarbage("stop")
    run_level(n)                  -- el bucle de fotogramas propio del nivel
    collectgarbage("restart")
    collectgarbage()              -- entre dos pantallas
end
```

Mientras las recolecciones están detenidas, la basura se acumula. Hay
sitio para millones de palabras, y si se agota, el reservador recolecta
de todos modos.

Los hábitos de las secciones siguientes siguen compensando. Menos basura
significa menos recolecciones, y menos datos vivos significa
recolecciones más cortas.

### Lo que no se mezcla

* **Las arenas.** `--gc` admite un solo modo: `arena.*` es un error de
  compilación con `marksweep`.
* **`--gc-check`** pertenece a las arenas y aquí se ignora, con un aviso.
* **`--gc-stress`** es una opción para probar el propio recolector: con
  `--gc marksweep` recolecta antes de *cada* reserva. Es extremadamente
  lento. Sin `marksweep` se ignora, con un aviso.

## Medir el montón

No tienes que adivinar cuánto reserva un fotograma.

**Desde dentro del programa.** `arena.used()` (solo en modo arena) es el
montón en uso. Imprímelo antes y después de un trozo de código, o
compáralo con una referencia tomada en `init()`, como hace
`frame_arena.lua`. Con el recolector, `collectgarbage("count")` es el
montón en uso en KB. En el modo por defecto no hay `arena.used()`, pero
un programa puede leer la cima del montón de forma limitada, leyendo la
palabra 0 de la RAM con ensamblador en línea (mira el
[capítulo 16](16-advanced-features.es.md#ensamblador-en-línea)); `v32sim` (abajo)
es la mejor herramienta.

**Desde fuera, con v32sim.** `v32sim` 20261124-dev y posteriores pueden
vigilar el montón de un cartucho de v32lua mientras se ejecuta:

```sh
v32sim --heap=obj/game.asm bin/game.v32                  # se detiene en su prompt
v32sim -r -q --fast --max-frames=420 --heap=obj/game.asm bin/game.v32   # sin supervisión
v32orun --heap -a obj/game.asm obj/game.vbin             # sin interfaz, sin BIOS
```

(`-r` ejecuta sin detenerse, `-q` es silencioso, `--max-frames` termina
la ejecución; las tres formas se ejecutaron con un cartucho del
scroller. `--heap` sin `=FILE` también funcionó aquí, encontrando
`obj/scroller.asm` a partir de `bin/scroller.v32`. Los números de
fotograma difieren: `v32sim` cuenta también los fotogramas de la BIOS,
así que el primer fotograma del cartucho es aproximadamente F250 con
StandardBios, mientras que `v32orun` empieza en F0).

Imprime una línea al final de cada fotograma y un resumen al terminar la
ejecución:

```text
HEAP F263 ptr=0x00000389 used=780 peak=790 free=56 blocks=3
HEAP F263 ptr=0x0000010E used=122 peak=122 free=0 blocks=0 floor=0x00000101 pin=0x00000000 depth=2 stack=0x000000F4,0x00000101
HEAP PEAK used=790 ptr=0x... frame=263
HEAP END ptr=0x... used=780 peak=790 free=56 blocks=3 frame=263
```

Salida real de una versión anterior y más sencilla del ejemplo del
scroller (antes de convertirse en Starfall, así que los números difieren
de una ejecución del programa actual) al final de una ejecución de 420
fotogramas:

```text
HEAP END ptr=0x0000031F used=531 peak=531 free=73 blocks=11 frame=420 floor=0x00000000 pin=0x00000000 depth=0 stack=-
```

* `used` es la cima del montón menos `HEAP_START`; `free` y `blocks`
  suman las listas libres (bloques que se quedaron pequeños y esperan
  ser reutilizados), así que `used - free` es la memoria realmente en
  uso.
* Un `used - free` que **sube fotograma tras fotograma** es una fuga.
* Con `--gc arena` la línea muestra además `floor` (la marca abierta más
  interna), `pin` (la cima de fijación), `depth` (marcas abiertas) y
  `stack` (sus valores). Un `depth` mayor que cero en un cambio de
  fotograma indica una arena que nunca se liberó; un `pin` que no para
  de subir indica que una tabla más antigua sigue creciendo dentro de
  una arena.
* `peak` te dice cuánto montón necesita un nivel o un menú.

Con `--gc marksweep` lee `used - free`, no `used`. Estas son las líneas
de `gc_demo.lua` en torno a su primera recolección:

```text
HEAP F931 ptr=0x000100A6 used=65446 peak=65446 free=2 blocks=1
HEAP F932 ptr=0x000100EB used=65515 peak=65515 free=63614 blocks=64
HEAP F933 ptr=0x000100EB used=65515 peak=65515 free=63549 blocks=63
```

La recolección al final del fotograma 932 liberó 63.612 palabras, y
`used - free` bajó de 65.444 a 1.901. `used` no se movió, porque hay un
bloque vivo cerca de la cima del montón y el recolector no mueve nada. A
partir de ahí los objetos nuevos van a los bloques libres. `used`
incluye las cabeceras de bloque de 2 palabras. Una fuga en este modo es
un `used - free` que, tras cada recolección, es mayor que tras la
anterior.

> [!TIP]
> Para encontrar **qué línea** reserva, detén el programa cuando la cima del montón (la palabra 0 de la RAM) pase de un valor y pide una traza de la pila: el [capítulo 16 del tutorial de v32sim](../v32sim/16-language-aids-and-traces.es.md#quién-lo-reservó) lo hace paso a paso, y muestra valores de Lua en memoria con `-L lua`. Necesita v32lua `20261204-dev` o posterior para que la traza de la pila nombre la línea correcta.

> [!TIP]
> Vigila también el tiempo. `system.cycles()` leído justo antes de
> `system.wait()` muestra cuántos de los 250.000 ciclos usó el
> fotograma. El código que reserva mucho es código lento, y un montón
> plano y un fotograma barato suelen ir juntos.

## Estrategias que mantienen plano el montón

Las arenas y el recolector son redes de seguridad. La mejor gestión de
memoria es no reservar.

**Reserva de antemano en `init()`.** Construye una sola vez, antes del
primer fotograma, todas las tablas que el juego vaya a necesitar. Una
tabla `bullets` de 32 ranuras preparadas cuesta 32 x 23 palabras una
vez; crear una por disparo cuesta 23 palabras *por disparo* para siempre
(en el modo por defecto).

**Usa pools de objetos.** Mantén indicadores `on` y recicla ranuras en
lugar de crear y desechar tablas.
[`examples/ch13-arenas/pool_demo.lua`](examples/ch13-arenas/pool_demo.lua)
es un programa completo: construye 32 tablas de balas en `init()` y a
partir de ahí solo escribe números en ellas. Usa el modo de montón por
defecto y no reserva nada por fotograma.

<details>
<summary>pool_demo.lua</summary>

```lua
--#title "Ch13: object pool, no allocation per frame"

-- Modo de montón por defecto (--gc none): nunca se libera nada, así que el juego
-- reserva todo lo que necesita UNA VEZ, en init(), y lo reutiliza.

MAX_BULLETS = 32
bullets  = {}         -- el pool: MAX_BULLETS tablas creadas una vez, en init()
n_active = 0
score    = 0
cool     = 0

function init()
    for i = 1, MAX_BULLETS do
        bullets[i] = { x = 0, y = 0, dy = 0, on = false }
    end
    ioports.gpu.clear("black")
end

-- toma una ranura libre; no se crea ninguna tabla
function spawn(x, y)
    for i = 1, MAX_BULLETS do
        local b = bullets[i]
        if not b.on then
            b.x, b.y, b.dy, b.on = x, y, -4, true
            n_active = n_active + 1
            return
        end
    end                       -- pool lleno: el disparo simplemente se descarta
end

function game_loop()
    ioports.gpu.clear("black")

    if cool > 0 then cool = cool - 1 end
    if btn(5) and cool == 0 then
        spawn(320, 340)
        cool = 6
    end

    for i = 1, MAX_BULLETS do
        local b = bullets[i]
        if b.on then
            b.y = b.y + b.dy
            if b.y < 0 then
                b.on = false              -- "liberarla": basta con borrar el indicador
                n_active = n_active - 1
                score = score + 1
            else
                rectfill(b.x, b.y, b.x + 3, b.y + 8, rgba(255, 255, 0))
            end
        end
    end

    -- Dos llamadas a print() en lugar de "SCORE " .. score: print() dibuja un
    -- número a través de un búfer compartido, mientras que ".." construye una
    -- cadena nueva que se quedaría en el montón para siempre.
    print(8, 8, "SCORE")
    print(72, 8, score)
    print(8, 24, "BULLETS")
    print(72, 24, n_active)
end
```

</details>

**Reutiliza las tablas.** Si necesitas una lista auxiliar en cada
fotograma, guarda una y vacíala:

```lua
scratch = {}
function clear_list(t)
    for i = #t, 1, -1 do t[i] = nil end
end
```

**No construyas cadenas en cada fotograma.** Usa literales en ROM para
los estados y las etiquetas, dibuja los números con su propia llamada a
`print` y guarda códigos numéricos en lugar de nombres. Si tienes que
formatear texto, constrúyelo cuando el valor *cambie*, no en cada
fotograma, y guárdalo antes de cualquier arena (o acepta el patrón de
arena por fotograma).

**Cuidado con `s = s .. c` en un bucle.** Cada paso reserva una cadena
nueva y más larga y deja atrás la anterior, así que el coste es
cuadrático (la hoja de ruta original menciona un juego que llenó el
montón en unos 100 segundos decodificando niveles así). Reúne las piezas
en una tabla y únelas una sola vez con `table.concat`, o haz el trabajo
dentro de una arena.

**Prefiere claves numéricas y tablas pequeñas y planas.**
`enemies[i].x` con un entero `i` lee directamente el bloque del array.
Una tabla con claves de cadena cuesta un bloque hash (18 palabras para
las cuatro primeras claves, 34 para hasta ocho, y así sucesivamente);
una tabla con 9 campos cuesta 5 + 66 palabras. Los arrays de números
para datos que de otro modo serían tablas pequeñas ("estructura de
arrays": `ex[i]`, `ey[i]`, `ealive[i]`) solo reservan tres bloques de
array para cualquier número de enemigos.

**Dimensiona las tablas una sola vez.** Una tabla que crece de elemento
en elemento pasa por las capacidades 8, 16, 32... Los bloques que se le
quedan pequeños se reciclan, pero es más barato crearla con su tamaño
final (rellena `t[1..n]` en orden en `init()`).

**Evita crear clausuras en código crítico.** Un literal de función que
captura una local cuesta un registro (2 + n palabras) y una caja de 1
palabra por cada local capturada, *cada vez que se evalúa*. Prefiere
funciones con nombre y pasa el estado como parámetros; una función que
no captura nada es una función normal y no cuesta nada.

**Lee una sola vez lo que es pesado.** `memcard.title()` y
`memcard.load_table()` devuelven una tabla nueva cada vez.

**Usa arenas para lo que quede.** Una vez que los bucles críticos no
reservan nada, envuelve lo que queda (pantallas de menú, preparación de
niveles, dibujo de texto) en arenas. Junto con `--gc-check` durante el
desarrollo, es un precio muy pequeño por un juego que puede ejecutarse
durante horas. Donde las vidas útiles están demasiado enredadas para una
arena, `--gc marksweep` hace el trabajo a cambio de una pausa.

## Referencia rápida

| Pregunta | Respuesta |
| --- | --- |
| ¿Qué tamaño tiene la RAM? | 4.194.304 palabras. El montón empieza en `HEAP_START` (unas 150 a 170 palabras en un programa pequeño) y crece hacia arriba; la pila empieza en lo más alto y crece hacia abajo. |
| ¿Cuánto cuesta una reserva? | Tabla vacía 5 palabras; bloque de array 8+ palabras; bloque hash 18+ palabras; cadena = longitud + 1 palabras; clausura 2 + palabras capturadas. |
| ¿Qué modos de montón hay? | `--gc none` (por defecto), `arena`, `marksweep`; la indicación es `--#gc MODE`. |
| ¿El modo por defecto libera algo alguna vez? | Solo los bloques que una tabla al crecer ha dejado pequeños (y los restos no usados de los textos de números). Las tablas, cadenas y clausuras muertas se quedan. |
| ¿Hay recolector de basura? | Sí, opcional: `--gc marksweep`. Marcado y barrido, conservador, nada se mueve. |
| ¿Cuándo recolecta? | Al final de un fotograma tras suficientes reservas (65.536 palabras como mínimo), cuando se acaba la memoria, y con `collectgarbage()`. |
| ¿Cuánto cuesta una recolección? | Crece con los datos vivos: 9.000 ciclos con casi nada, de 1,4 a 1,7 fotogramas con 50 a 60 KB en modo de coma flotante. `--int` es más rápido, sobre todo con arrays de números. |
| ¿Cómo obtengo arenas? | `--gc arena` o `--#gc arena`. |
| ¿Máximo de marcas abiertas? | 16. |
| ¿Qué es una marca? | La cima del montón, como un número normal. |
| ¿Qué no debe cruzar una liberación? | Una referencia desde una global, una tabla más antigua, un upvalue más antiguo o una local de una función externa a un valor creado dentro de la arena. |
| ¿Cómo encuentro las infracciones? | `--gc-check` (solo en versiones de desarrollo). |
| ¿Cómo mido? | `arena.used()` o `collectgarbage("count")` en el programa; `v32sim --heap` desde fuera. |
| ¿Qué se protege automáticamente? | Una tabla más antigua que crece dentro de una arena (fijación), y los búferes de larga vida del propio entorno de ejecución. |

---

← [12. Tutorial: un scroller](12-tutorial-scroller.es.md) · [Índice](README.es.md) · [14. Mapas de tiles y guardado](14-tilemaps-and-saves.es.md) →
