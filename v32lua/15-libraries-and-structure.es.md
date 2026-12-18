[English](15-libraries-and-structure.md) | **Español** | [Français](15-libraries-and-structure.fr.md)

# 15. Bibliotecas y estructura del proyecto

Un primer juego cabe en un archivo. Un segundo, no. Este capítulo trata
de cómo crecer más allá de ese punto con v32lua: dividir un programa en
varios archivos con `--#include`, qué te dan los archivos de biblioteca
que acompañan al compilador, cómo estructurar un juego más grande, y
hasta dónde te llevan las funciones de orientación a objetos
(metatablas) y cuánto cuestan.

El hilo común es que v32lua compila **un único programa, en un único
espacio de nombres, por adelantado**. No hay cargador de módulos, ni
`require`, ni sistema de archivos en la consola. Todo lo que aprendas
aquí se deriva de eso.

## Contenido

- [`--#include`](#--include)
- [Los ports de la biblioteca estándar](#los-ports-de-la-biblioteca-estándar)
- [Organizar un juego en varios archivos](#organizar-un-juego-en-varios-archivos)
- [Patrones de módulo sin `require`](#patrones-de-módulo-sin-require)
- [Nombres y globales](#nombres-y-globales)
- [Metatablas y patrones orientados a objetos](#metatablas-y-patrones-orientados-a-objetos)
- [Un ejemplo desarrollado: un pequeño shooter](#un-ejemplo-completo-un-pequeño-shooter)
- [Caso práctico: la demo de Breakout](#caso-de-estudio-la-demo-breakout)

## `--#include`

```lua
--#include "src/physics.lua"
--#include "src/entities.lua"
```

`--#include "file.lua"` es un **empalme textual** en tiempo de
compilación, muy parecido al `#include` de C. Antes de que el analizador
léxico del compilador vea nada, una pasada de preprocesado sustituye la
línea de la directiva por el contenido del archivo indicado. El
resultado es exactamente el programa que habrías escrito en un solo
archivo. (La directiva se escribe como un comentario de Lua, así que un
editor que conozca Lua no se queja).

Lo que implica:

* El texto incluido se coloca en el **nivel superior del bloque
  principal**, no envuelto en un `do ... end` ni en una función. Por
  tanto, un `local` de nivel superior en un archivo incluido es igual que
  uno en el archivo de entrada: se promueve a global (mira
  [Nombres y globales](#nombres-y-globales)).
* Las sentencias de nivel superior se ejecutan **en el orden del código
  fuente** al arrancar, antes de `init()` y del bucle de juego. Así que
  el orden de inclusión es el orden en que se ejecuta tu código de nivel
  superior. Un archivo solo puede usar en el momento de la carga lo que
  haya definido un include *anterior*; los *cuerpos* de las funciones
  pueden llamar a cualquier cosa definida en cualquier sitio, porque se
  ejecutan más tarde.
* Cada archivo resuelto se incluye **como mucho una vez** en toda la
  expansión, así que dos archivos que incluyan una misma función
  auxiliar compartida no la duplican. Una inclusión circular se detecta
  y se notifica (`Circular --#include: ... includes itself, directly or
  indirectly`).
* Las indicaciones `--#texture`, `--#sound` y `--#tilemap` dentro de un
  archivo incluido obtienen los id de recurso y el orden en el XML
  correctos, pero dejarlas en el archivo de entrada es más fácil de leer.
* Los errores de compilación dentro de un archivo incluido indican el
  nombre y la línea de ese archivo, no la línea del texto fusionado.
* Dos archivos incluidos que declaren cada uno un `local` de nivel
  superior con el mismo nombre comparten una única global, exactamente
  como en el equivalente de un solo archivo.

### Dónde busca el compilador

Respecto a la cadena del include, un archivo se busca en este orden:

1. el directorio del archivo que contiene el `--#include`;
2. el directorio de trabajo actual del compilador;
3. cada directorio de la variable de entorno `V32LUA_INCLUDE`, si está
   definida (separados por dos puntos; por punto y coma en Windows);
4. el directorio de biblioteca integrado
   `/usr/local/Vircon32/v32tools/include/v32lua` (el predeterminado en
   una compilación al estilo Unix; `make sysinstall` y `cmake --install`
   copian ahí `lib/*.lua`, y el instalador de Windows usa
   `...\v32tools\include\v32lua`);
5. los directorios **junto al binario del compilador**: `include/v32lua`
   y `../Vircon32/v32tools/include/v32lua`. Así es como un zip de una
   versión publicada, o una instalación con otro prefijo, encuentra su
   propia biblioteca.

Una ruta absoluta se usa tal como está escrita. Si un archivo no se
encuentra en ningún sitio, el error enumera dónde se buscó:

```text
--#include: could not find 'video.lua' (referenced from 'shooter.lua').
Searched: the including file's directory, the current directory, the
V32LUA_INCLUDE environment variable, "/usr/local/Vircon32/v32tools/include/v32lua"
and the library directories next to the compiler
```

Las rutas se resuelven desde el archivo *que incluye*, así que un
archivo de `src/` que incluye a un vecino escribe solo el nombre del
vecino, mientras que el archivo de entrada escribe `src/name.lua`.

> [!TIP]
> Si compilas desde una copia del repositorio sin instalar, apunta
> `V32LUA_INCLUDE` a la carpeta `lib/` del repositorio:
> `V32LUA_INCLUDE=/path/to/v32lua/lib v32lua ...`. Así
> `--#include "string.lua"` funciona desde cualquier proyecto.

## Los ports de la biblioteca estándar

La carpeta `lib/` del repositorio de v32lua contiene siete archivos de
Lua, escritos para `--#include`, que portan partes de la **biblioteca
estándar de C de Vircon32** (`audio.h`, `math.h`, `memcard.h`, `misc.h`,
`string.h`, `time.h`, `video.h`) a v32lua. La mayor parte de lo que
cubren ya existe en v32lua con nombres al estilo de Lua, así que
importan sobre todo si estás portando código de C o te gustan los
nombres de C. Incluye solo lo que uses; cada función que incluyes se
compila en tu cartucho.

| Archivo | Qué obtienes | Notas |
| --- | --- | --- |
| `audio.lua` | `select_sound`, `select_channel`, `set_sound_loop`, `set_sound_loop_start/_end`, `set_channel_volume/_speed/_position/_loop`, `assign_channel_sound`, `get_channel_speed/_position/_state`, `play_channel`, `pause_channel`, `stop_channel`, `pause_all_channels`, `stop_all_channels`, `resume_all_channels`, `play_sound`, `play_sound_in_channel`, `set_global_volume`, `get_global_volume`; las constantes `sound_channels`, `channel_stopped`, `channel_paused`, `channel_playing`. | Envoltorios finos sobre `ioports.spu.*`. Un complemento de `music.*` / `sfx.*`, no un sustituto: úsalos para controlar canal a canal en bruto. Ten en cuenta las reglas de orden de la SPU que detalla la cabecera del archivo (un sonido solo se puede asignar a un canal detenido; fija el bucle y la posición *después* de `play_channel`). |
| `math.lua` | `fmod`, `min`, `max`, `abs`, `fmin`, `fmax`, `fabs`, `floor`, `ceil`, `sin`, `cos`, `tan`, `asin`, `acos`, `atan2`, `sqrt`, `pow`, `exp`, `log`; constantes `INT_MIN`, `INT_MAX`. | Simples redirecciones a `math.*`. Define **globales llamadas `min`, `max`, `abs`, `floor` ...**, así que no definas variables propias con esos nombres. A propósito, no hay `round`. |
| `memcard.lua` | `card_is_connected`, `card_read_data`, `card_write_data`, `card_read_signature`, `card_write_signature`, `card_signature_matches`, `card_is_empty`; constante `SIGNATURE_WORDS = 20`. | Funciones auxiliares de tarjeta al estilo de C sobre `memcard.load/save`. Aquí las tablas se indexan desde 0, para imitar la aritmética de punteros de C. La firma se guarda en las posiciones de datos 0 a 19 (no en las palabras del título de la tarjeta, como hace la biblioteca de C), así que una tarjeta escrita de esta forma **no** es compatible byte a byte con una versión en C del mismo juego. Mira el [capítulo 14](14-tilemaps-and-saves.es.md#la-tarjeta-de-memoria). |
| `misc.lua` | `rand`, `srand`; funciones vacías `memset`, `memcpy`, `memcmp`, `malloc`, `calloc`, `realloc`, `free`. | `rand()` devuelve el registro del RNG de 32 bits **en bruto** (sin rango), a diferencia de `math.random`. Las funciones de memoria no tienen un equivalente fiel en v32lua (no hay punteros); son funciones vacías que imprimen `NOT IMPLEMENTED` arriba a la izquierda, para que el código portado siga compilando y el hueco sea visible. |
| `string.lua` | Pruebas y conversiones de caracteres sobre *códigos* de carácter: `isdigit`, `isxdigit`, `isalpha`, `isascii`, `isalphanum`, `islower`, `isupper`, `isspace`, `tolower`, `toupper`; funciones de cadena `strlen`, `strcmp`, `strncmp`, `strcpy`, `strncpy`, `strcat`, `strncat`; `itoa`, `ftoa`. | Aritmética pura, sin llamadas al entorno de ejecución. `itoa` y `ftoa` devuelven una cadena en lugar de rellenar un búfer. Reservan memoria; mira el [capítulo 13](13-memory-and-arenas.es.md). |
| `time.lua` | `get_cycle_counter`, `get_frame_counter`, `get_date`, `get_time`, `end_frame`, `translate_date`, `translate_time`, `sleep(frames)`; constantes `frames_per_second`, `frame_time`. | `translate_date` y `translate_time` devuelven una *tabla nueva* (`{year, month, day}` y `{hours, minutes, seconds}`): mantenlas fuera del código que se ejecuta en cada fotograma. `system.date()` y `system.time()` vienen integradas y devuelven los valores directamente. |
| `video.lua` | `select_texture`, `select_region`, `define_region`, `define_region_topleft`, `define_region_center`, `define_region_matrix`; las constantes de modo de fusión `VIRCON32_BLEND_ALPHA/_ADD/_SUBTRACT`. | Se compilan a las mismas escrituras en puertos que harías a mano. `define_region_matrix` fija de una vez una cuadrícula entera de regiones del mismo tamaño y es la única función auxiliar realmente nueva: `define_region_matrix(1, 0, 0, 15, 15, 0, 0, 4, 1, 0)` crea cuatro regiones de 16 x 16 con id 1 a 4 a partir de una hoja de una sola fila. |

Algunas advertencias que valen para toda la carpeta:

* Los archivos **usan muchas globales por diseño**: cada función es una
  global, y algunos nombres (`min`, `max`, `abs`, `floor`, `rand`,
  `strlen`, `sleep`) son palabras comunes. Si además defines una función
  propia con uno de esos nombres, gana la que se defina en último lugar,
  y v32lua no te avisa.
* Los comentarios de la cabecera de `lib/time.lua` decían antes que
  v32lua "no tiene operadores bit a bit", lo que nunca fue cierto en el
  compilador (tiene `& | ~ << >>`); 20261128-dev corrigió el comentario.
  El código de los archivos no se vio afectado.
* Los siete archivos compilan juntos sin errores (comprobado en el
  momento de escribir esto), pero cada función que incluyes se compila.
  Incluye solo lo que uses.

## Organizar un juego en varios archivos

Una disposición que escala (y que usa la demo de Breakout):

```text
mygame/
  mygame.lua          the entry file: hints, includes, init(), game_loop()
  src/
    constants.lua     every number and region id, UPPER_CASE
    state.lua         global game state and state transitions
    graphics.lua      region setup, drawing helpers
    ...               one file per area: player, enemies, level, ui
  levels/
    level1.csv        data for --#tilemap
  assets/
    sprites.png
  Makefile or Make.sh
```

Las convenciones que hacen que esto sea cómodo:

1. **El archivo de entrada solo conecta las piezas.** Pon las
   indicaciones `--#`, luego los includes en orden de dependencias, y
   luego `init()` y `game_loop()`. Quien lo lea debería ver toda la forma
   del programa en una pantalla.
2. **Las constantes primero.** `constants.lua` se incluye el primero
   para que todos los demás archivos puedan usar los nombres, incluso en
   el momento de la carga.
3. **Los datos antes del código que los necesita, las funciones en
   cualquier orden.** Como el código de nivel superior se ejecuta en el
   orden de inclusión pero los cuerpos de las funciones se ejecutan más
   tarde, solo los usos *en el momento de la carga* (una tabla que se
   construye a partir de otra tabla,
   `setmetatable({}, {__index = Entity})`) dependen del orden.
4. **Una responsabilidad por archivo.** Al compilador le da igual, pero
   a `git diff` y a tu yo futuro no.
5. **Escribe las rutas de `--#tilemap` desde la carpeta del archivo
   principal.** La ruta es relativa al archivo fuente que pasas a
   `v32lua`, **también en una indicación dentro de un archivo
   incluido**: un `--#tilemap M "x.csv"` en `sub/inc.lua` busca `x.csv`
   junto al archivo principal, no junto a `inc.lua` (comprobado: con el
   archivo principal en `/tmp/t/inc/` el error dice `tried
   '/tmp/t/inc/x.csv'`). No importa desde qué directorio compiles. Un
   `Makefile` que enumera las fuentes como dependencias, como el de la
   demo, recompila cuando cambia cualquier archivo. Mira el
   [capítulo 4](04-build-pipeline.es.md).

Ten en cuenta que `--#include` es el *único* mecanismo; no hay nada
parecido a un grafo de dependencias. Si `b.lua` necesita `a.lua`, o bien
incluye `a.lua` antes, o haz que `b.lua` lo incluya por sí mismo (la
regla de incluir una sola vez hace que el segundo include sea gratis).

## Patrones de módulo sin `require`

Sin `require`, un "módulo" es una convención. Todos estos funcionan, y
se pueden mezclar.

**1. Una tabla global como espacio de nombres.** Una tabla por módulo,
con las funciones dentro:

```lua
World = {}
World.score = 0

function World.init() ... end
function World.update() ... end
```

Quien llama escribe `World.update()`. Se lee bien y evita conflictos de
nombres, pero cuesta algo en tiempo de ejecución: `World.update` es una
búsqueda en tabla seguida de una llamada indirecta, mientras que un
`world_update()` normal es una llamada directa (mira el
[capítulo 16](16-advanced-features.es.md#consejos-de-rendimiento)). Úsalo para el
código de unión que se ejecuta unas pocas veces por fotograma, no para el
bucle más interno.

**2. Funciones globales con prefijo.** El estilo de la demo de Breakout:
`update_paddle()`, `draw_blocks()`, `collide_ball_with_blocks()`. Cada
una es una función global, llamada directamente. No hay espacio de
nombres, así que el prefijo es el espacio de nombres. Es la forma más
rápida.

**3. Una tabla de constantes.** `Colors = { red = 1, ... }` cuesta una
búsqueda en cada uso. Para las constantes que aparecen en código
crítico, usa globales normales (`COLOR_RED = 1`). Leer una global es una
sola carga de memoria.

**4. Funciones auxiliares "privadas".** El `local function` de Lua en el
nivel del bloque principal *no* es privado: se promueve a global,
visible en todas partes y sobrescrita por otra del mismo nombre en otro
archivo. Las opciones honestas son una convención de nombres
(`_helper`, o `Module._helper`), o definir las funciones auxiliares como
campos de la tabla del módulo. (Un `local` en un bloque `do ... end`
suelto en el nivel del bloque principal es peor: el compilador no tiene
ninguna protección si una función lo lee más tarde, así que evita ese
patrón).

**5. Módulos de datos.** Un archivo que es solo un constructor de tabla
(`LEVELS = { {...}, {...} }`) está bien, y se reserva una sola vez al
arrancar. Para datos estáticos grandes, prefiere `--#tilemap` (ROM, una
palabra por celda, sin RAM) a una tabla de Lua (RAM, 5 + bloques).

## Nombres y globales

Como todos los archivos comparten un único espacio de nombres global, un
poco de disciplina compensa:

* **Constantes** en `UPPER_CASE`, en un archivo. Son globales normales;
  nada te impide asignarles un valor, así que la convención es la única
  protección.
* **Estado** en globales `lower_case`, en un archivo (`state.lua` en la
  demo), inicializadas en el nivel superior o en `init()`.
* **Funciones** con la forma `verbo_nombre`, con un prefijo de área
  cuando no hay tabla de módulo: `update_ball`, `draw_hud`.
* **Las locales dentro de las funciones** son posiciones de la pila
  (`[BP - n]`) y no cuestan nada extra. Decláralas con `local` y mantén
  la función pequeña.
* **Evita los nombres que ya son del compilador.** Una función propia
  con el nombre de una intrínseca (`spr`, `rect`, `btn`, `print`,
  `rgba`, `color`) la sustituye en silencio. A veces es útil y a menudo
  es un error. Los puntos de entrada `init`, `game_loop` y `main` también
  son especiales.
* **No uses nombres que empiecen por `__`.** El compilador los usa para
  sus propias etiquetas y temporales.
* **Las globales son baratas, pero no están libres de riesgo.** Leer o
  escribir una global es una sola instrucción sobre una dirección fija,
  tan rápido como una local. Cada global cuesta una palabra de RAM. El
  riesgo son las erratas: un nombre no declarado es simplemente una
  global nueva que contiene `nil`, así que `scroe = scroe + 1` compila y
  no hace nada útil.

Dos comportamientos que hay que recordar:

* Un `local` al principio de un archivo (fuera de cualquier función) es
  una **global**. Por eso `local m = arena.mark()` en el nivel del bloque
  principal puede guardar un valor de arena en una palabra de larga vida
  (mira el
  [capítulo 13](13-memory-and-arenas.es.md#el-peligro-de-las-referencias-colgantes)).
* El compilador notifica las *llamadas a funciones no declaradas* y los
  *nombres de `ioports` desconocidos*, así que una compilación limpia
  atrapa muchas erratas, pero no las variables mal escritas.

## Metatablas y patrones orientados a objetos

v32lua admite la parte del sistema de metatablas de Lua que necesita el
código orientado a objetos:

| Metamétodo | ¿Se admite? |
| --- | --- |
| `__index` (una tabla, o una función `(t, k)`; las cadenas funcionan) | sí |
| `__newindex` (una tabla, o una función `(t, k, v)`) | sí, para las claves que la tabla no tiene |
| `__call` | sí (la tabla se pasa como primer argumento) |
| `__tostring`, `__len`, `__metatable` | sí |
| `__add`, `__sub`, `__mul`, ..., `__unm`, `__eq`, `__lt`, `__le`, `__concat` | **no** |

con `setmetatable`, `getmetatable`, `rawget`, `rawset`, `rawlen` y
`rawequal` disponibles. Los eventos aritméticos y de comparación faltan
a propósito: `+`, `<` y los demás se compilan directamente a
instrucciones de coma flotante, y comprobar si cada operando es una
tabla ralentizaría toda la aritmética. Eso significa que una clase de
vectores **no puede** usar `a + b`; escribe `Vec.add(a, b)`. (Usar `+`
con tablas compila, pero da un resultado sin sentido).

La metatabla solo se consulta cuando una lectura no encuentra nada, o
cuando una escritura añade una clave nueva. Una tabla sin metatabla
ejecuta el mismo código que antes.

### Una clase

```lua
Entity = {}
Entity.__index = Entity

function Entity.new(region, x, y)
    local e = { region = region, x = x, y = y, on = false }
    return setmetatable(e, Entity)
end

function Entity:draw()
    if self.on then spr(self.region, self.x, self.y) end
end

local e = Entity.new(1, 10, 20)
e:draw()                    -- Entity.draw(e): se encuentra a través de __index
```

`function Entity:draw()` es azúcar sintáctico de
`function Entity.draw(self)`, y `e:draw()` de `e.draw(e)`. La instancia
`e` no tiene un `draw` propio, así que la búsqueda pasa al `__index` de
la metatabla, que es `Entity`.

### Herencia

Una subclase es una clase cuya propia metatabla tiene como `__index` a
la clase padre, así que las búsquedas se encadenan:

```lua
Shot = setmetatable({}, { __index = Entity })
Shot.__index = Shot

function Shot.new(x, y)
    local s = Entity.new(REGION_SHOT, x, y)
    return setmetatable(s, Shot)
end
```

Una instancia busca en sí misma, luego en `Shot` y luego en `Entity`.

### Lo que cuesta

Ten claros los tres costes, porque deciden dónde encaja este estilo.

1. **Memoria.** Una instancia es una tabla normal: una cabecera de 5 palabras más un
   bloque hash (18 palabras para hasta cuatro campos, 34 para hasta ocho; consulta el
   [capítulo 13](13-memory-and-arenas.es.md#qué-reserva-memoria-y-qué-no)).
   Una clase con seis campos cuesta 5 + 34 = 39 palabras por objeto. Como por defecto
   no hay recolector de basura, creas los objetos una sola vez (en `init()`, o por
   nivel en una arena) y los reutilizas. No llames a `Entity.new` por cada bala en cada
   fotograma. (Con [`--gc
   marksweep`](13-memory-and-arenas.es.md#el-recolector-de-basura---gc-marksweep)
   puedes hacerlo, pero entonces el recolector tiene mucho más trabajo).
2. **Llamadas a métodos.** `obj:method()` no es una llamada directa. Busca el
   nombre en la instancia (y falla, porque el método vive en la clase), luego en la
   cadena de metatablas, y después llama a través del valor función. Una tabla con
   metatabla además siempre usa la rutina de búsqueda general en lugar del camino
   rápido en línea para un campo que falta. Esto va bien para miles de llamadas por
   fotograma y se nota con decenas de miles. En un bucle interno, llama mejor a una
   función global normal (`draw_entity(e)`), o saca la búsqueda fuera del bucle.
3. **Las lecturas y escrituras de campos** en una tabla con claves *presentes* son rápidas
   (`e.x` va directo a su ranura del hash). Las lecturas numéricas de array (`t[i]`)
   son aún más rápidas y se compilan en línea.

Otros patrones que funcionan, con el mismo modelo de costes:

* **`__call` como constructor:** `setmetatable(Entity, { __call = function(cls, ...) return cls.new(...) end })` te permite escribir `Entity(1, 10, 20)`.
* **`__tostring`** para la salida de depuración (la cadena que devuelve es una
  reserva nueva como cualquier otra).
* **`__newindex`** para detectar asignaciones a campos mal escritos en una
  compilación de desarrollo. Solo se dispara para claves que la tabla no tiene.
* **Valores por defecto** mediante `__index = defaults_table`.
* **Composición** (una entidad contiene una tabla de componentes): funciona, y
  cada componente es otra tabla; cuenta las palabras.

Lo que *no* tiene sentido aquí: la sobrecarga de operadores (no está soportada),
`__gc` (no está soportado; el recolector de `--gc marksweep` no ejecuta finalizadores) y las cadenas de herencia profundas en los caminos críticos (cada
nivel es otra búsqueda).

> [!TIP]
> Un término medio muy eficaz: usa clases para las cosas que existen
> en pequeño número y cambian poco (el mundo, un jefe, un menú), y
> **estructura de arrays más funciones normales** para las cosas que existen
> por cientos (balas, partículas): `bx[i]`, `by[i]`, `bon[i]` y
> `update_bullets()`.

## Un ejemplo completo: un pequeño shooter

[`examples/ch15-multifile/`](examples/ch15-multifile/) es un juego completo
y diminuto de varios archivos que combina todo lo anterior: una nave que se mueve
y dispara, una fila de enemigos, un *pool* de disparos, clases con herencia
y la inclusión de una biblioteca. Está pensado para leerse, no para admirarse.

```text
ch15-multifile/
  shooter.lua            entry file: hints, includes, init, game_loop
  make_assets.py         generates assets/sprites.png (Pillow)
  assets/sprites.png     four 16 x 16 sprites in a row
  src/config.lua         constants
  src/entity.lua         Entity class and a Shot subclass
  src/world.lua          World "module": init, fire, update, draw
```

El archivo de entrada:

```lua
--#title "Ch15: a multi-file project"
--#texture SPRITES "assets/sprites.png"

--#include "video.lua"
--#include "src/config.lua"
--#include "src/entity.lua"
--#include "src/world.lua"

function init()
    ioports.gpu.texture = SPRITES
    -- ayudante de video.lua: cuatro regiones de 16x16 en fila, ids 1..4
    define_region_matrix(1,   0, 0,  15, 15,  0, 0,  4, 1,  0)
    World.init()
end

function game_loop()
    World.update()
    World.draw()
end
```

Compílalo (desde la carpeta del ejemplo, con la biblioteca en la ruta de búsqueda):

```sh
cd examples/ch15-multifile
python3 make_assets.py
V32LUA_INCLUDE=/path/to/v32lua/lib v32lua --no-build-scripts -o /tmp/shooter.asm shooter.lua
```

En qué fijarse:

* **`video.lua`** se incluye primero. `define_region_matrix` sustituye
  cuatro bloques escritos a mano de `ioports.gpu.minX ...` por una sola línea.
* **`entity.lua`** define `Entity.new`, una subclase `Shot` y un
  método `Shot:update`. `Shot` se construye en tiempo de carga con
  `setmetatable({}, {__index = Entity})`, lo que funciona porque `Entity`
  se definió unas líneas antes en el mismo archivo. `config.lua` se
  incluye primero para que existan las constantes; aquí solo se usan dentro
  de cuerpos de funciones, así que para ellas el orden no importaría.
* **`world.lua`** es el patrón «módulo»: una única tabla global `World`.
  `World.init()` crea cada entidad una vez; los disparos son un ***pool*** (el
  indicador `on` marca una ranura libre), así que `World.fire()` no reserva nada.
* `game_loop()` no contiene ninguna reserva: ni `..`, ni constructores. La
  puntuación se dibuja con una llamada a `print` aparte para el número.

<details>
<summary>src/entity.lua</summary>

```lua
-- entity.lua: una clase diminuta.  Entity es la "tabla de clase"; las instancias
-- la tienen como metatabla, así que un método que no está en la instancia se
-- encuentra en Entity (a través de __index).

Entity = {}
Entity.__index = Entity

-- constructor: UNA reserva de tabla por entidad (4 claves caben en el primer
-- bloque hash, 23 palabras del montón).  Llámalo desde init(), nunca por fotograma.
function Entity.new(region, x, y)
    local e = {region = region, x = x, y = y, on = false}
    return setmetatable(e, Entity)
end

function Entity:place(x, y)
    self.x, self.y, self.on = x, y, true
end

function Entity:draw()
    if self.on then
        spr(self.region, self.x, self.y)
    end
end

-- Una subclase: Shot busca las cosas primero en Shot y luego en Entity.
Shot = setmetatable({}, {__index = Entity})
Shot.__index = Shot

function Shot.new(x, y)
    local s = Entity.new(REGION_SHOT, x, y)
    return setmetatable(s, Shot)
end

function Shot:update()
    if self.on then
        self.y = self.y - SHOT_SPEED
        if self.y < -16 then self.on = false end
    end
end
```

</details>

<details>
<summary>src/world.lua</summary>

```lua
-- world.lua: el patrón "módulo".  No hay require(), así que un módulo es
-- una tabla global, rellenada por funciones definidas en un archivo incluido.
-- Los demás archivos llaman a World.update(), World.draw() ...

World = {}

World.ship  = nil
World.shots = {}
World.foes  = {}
World.score = 0

function World.init()
    World.ship = Entity.new(REGION_SHIP, SCREEN_W // 2 - 8, SCREEN_H - 40)
    World.ship.on = true
    for i = 1, MAX_SHOTS do
        World.shots[i] = Shot.new(0, 0)
    end
    for i = 1, MAX_ENEMIES do
        World.foes[i] = Entity.new(REGION_ENEMY, 40 + i * 44, 40)
        World.foes[i].on = true
    end
end

function World.fire()
    for i = 1, MAX_SHOTS do
        local s = World.shots[i]
        if not s.on then
            s:place(World.ship.x + 6, World.ship.y - 8)
            return
        end
    end
end

local function overlap(a, b)
    return a.x < b.x + 14 and b.x < a.x + 14
       and a.y < b.y + 14 and b.y < a.y + 14
end

function World.update()
    local ship = World.ship
    if btn(0) and ship.x > 0 then ship.x = ship.x - SHIP_SPEED end
    if btn(1) and ship.x < SCREEN_W - 16 then ship.x = ship.x + SHIP_SPEED end
    if btnp(5) then World.fire() end

    for i = 1, MAX_SHOTS do
        local s = World.shots[i]
        s:update()
        if s.on then
            for j = 1, MAX_ENEMIES do
                local f = World.foes[j]
                if f.on and overlap(s, f) then
                    f.on, s.on = false, false
                    World.score = World.score + 10
                end
            end
        end
    end
end

function World.draw()
    ioports.gpu.clear("black")
    for i = 1, MAX_ENEMIES do World.foes[i]:draw() end
    for i = 1, MAX_SHOTS  do World.shots[i]:draw() end
    World.ship:draw()
    print(8, 8, "SCORE")
    print(64, 8, World.score)
end
```

</details>

`src/config.lua` contiene solo las constantes (`SCREEN_W`, `SCREEN_H`,
`MAX_SHOTS`, `MAX_ENEMIES`, `SHIP_SPEED`, `SHOT_SPEED` y los cuatro
ids `REGION_*`).

## Caso de estudio: la demo Breakout

`demos/v32_breakout/` en el repositorio de v32lua es un juego real de varios archivos
(unas 800 líneas) en el estilo de funciones normales. Su estructura:

```text
demos/v32_breakout/
  breakout.lua          48 lines: hints, includes, init(), game_loop()
  src/constants.lua     72 lines: sizes, speeds, timings, region ids
  src/state.lua         26 lines: game state globals, set_state(), start_new_game()
  src/graphics.lua     105 lines: region setup, text and HUD helpers
  src/blocks.lua       197 lines: block grid, collision with blocks
  src/gameplay.lua     222 lines: paddle, ball, paddle collision
  src/screens.lua      122 lines: update_*/draw_* for each screen
  levels/level1.csv     the level as a tilemap
  assets/sprites.png
  Makefile              asm, vbin, vtex, v32 targets; sources as dependencies
```

El archivo de entrada declara las indicaciones e incluye los archivos en orden de
dependencia:

```lua
--#title "V32 Breakout"
--#version "0.3.2"
--#texture sprites "assets/sprites.png"
--#tilemap LEVEL1 "levels/level1.csv"

--#include "src/constants.lua"
--#include "src/state.lua"
--#include "src/graphics.lua"
--#include "src/blocks.lua"
--#include "src/gameplay.lua"
--#include "src/screens.lua"
```

Un detalle del archivo de constantes de la demo: `FONT_CHAR_WIDTH` vale **10**, el
ancho de los caracteres de 10 x 20 de la fuente de la BIOS, que es lo que `print()`
avanza por carácter. Hasta 20261126-dev valía 8, así que el texto centrado y
alineado a la derecha quedaba demasiado a la izquierda; 20261128-dev lo corrigió. Todo
código que coloque texto a mano debería usar 10.

Cosas que merece la pena copiar:

* **Una máquina de estados en `game_loop()`.** Una global, `game_state`, toma
  un valor de una tabla de constantes `STATE_*`. `game_loop()` es una única
  cadena `if/elseif` que llama a `update_X()` y `draw_X()` para el estado
  actual. Cada pantalla (título, preparado, jugando, muriendo, fin de partida, nivel
  superado) son dos funciones en `screens.lua`. Las transiciones pasan por
  `set_state()`, que además reinicia el contador de fotogramas del estado.
* **Datos de nivel inmutables, estado de ejecución mutable.** El mapa de tiles
  `LEVEL1` es el *diseño* del nivel; solo se lee con `tilemap.get`. Los
  bloques que el jugador ha destruido se registran en una tabla aparte,
  `block_active`, así que morir y reiniciar nunca necesita restaurar
  el mapa. Compáralo con la copia a RAM en la primera escritura del
  [capítulo 14](14-tilemaps-and-saves.es.md#primero-en-rom-en-ram-con-la-primera-escritura).
* **Funciones globales normales, con prefijo**, llamadas directamente: sin
  tablas de espacio de nombres, sin llamadas a métodos en los caminos críticos.
* **Constantes en un solo archivo**, usadas en todas partes por su nombre, incluida
  la aritmética del paso para las posiciones de los bloques.
* **Conocimiento de la GPU ganado a pulso, en un comentario.** `draw_playfield_borders()`
  deja constancia de que `spr()` deja fijados el color de multiplicación y el modo de
  mezcla de la GPU, así que tras dibujos tintados hace un `spr()` fuera de pantalla con
  los argumentos por defecto para reiniciarlos antes de dibujar texto. El README de la
  demo documenta el error que llevó a ello.

Y una cosa que mejorar, como ejercicio del
[capítulo 13](13-memory-and-arenas.es.md): `draw_hud()` construye
`"LIVES " .. lives` y `"SCORE " .. format_score(score)` en **cada
fotograma**, y `format_score()` construye una segunda cadena. Según mi cuenta del
código, con la puntuación en 100 eso son unas 26 palabras del montón por fotograma, así que en
el modo de montón por defecto un juego que se dejara funcionando agotaría el montón en
unos tres cuartos de hora. Dos soluciones: dibujar la etiqueta y el
número con llamadas a `print` separadas (`print()` dibuja números sin
reservar memoria), o compilar con `--gc arena` y envolver el cuerpo de
`game_loop()` en `arena.mark()` / `arena.release(m)`. Nada de lo que crea el HUD
se conserva más allá del fotograma, así que la versión con arena es segura y pasa
`--gc-check`.

---

← [14. Mapas de tiles y guardado](14-tilemaps-and-saves.es.md) · [Índice](README.es.md) · [16. Funciones avanzadas](16-advanced-features.es.md) →
