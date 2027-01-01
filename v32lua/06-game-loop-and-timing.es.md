[English](06-game-loop-and-timing.md) | **Español** | [Français](06-game-loop-and-timing.fr.md)

# 6. Bucle de juego y temporización

Un juego de Vircon32 es un bucle que hace una cantidad limitada de trabajo por fotograma y después
dice «he terminado» con un `WAIT`. Todo lo relativo a la temporización se deriva de eso: la consola
tiene un reloj fijo, presupuestos fijos y no hay tiempo delta. Este capítulo explica el modelo de
fotogramas, las dos formas en que v32lua te deja escribir el bucle (`main()` o `game_loop()`),
cómo contar el tiempo en fotogramas, cómo estructurar un juego en estados, cómo funcionan los
números aleatorios y cómo medir cuánto de un fotograma estás usando.

Este documento describe v32lua `20270101-release`.

## Contenido

- [El modelo de fotogramas](#el-modelo-de-fotogramas)
- [Dos formas de escribir el bucle](#dos-formas-de-escribir-el-bucle)
- [Lo que genera el compilador](#lo-que-genera-el-compilador)
- [Diseño de paso fijo: el tiempo son fotogramas](#diseño-de-paso-fijo-el-tiempo-son-fotogramas)
- [Máquinas de estados](#máquinas-de-estados)
- [Las funciones de sistema](#las-funciones-de-sistema)
- [Números aleatorios](#números-aleatorios)
- [Medir el rendimiento](#medir-el-rendimiento)
- [Juntándolo todo](#juntándolo-todo)

## El modelo de fotogramas

La consola ejecuta un **fotograma** cada vez, 60 veces por segundo. Un fotograma tiene tres fases
(consulta [How a frame runs](../asmref.es.md#cómo-se-ejecuta-un-fotograma) en la referencia del hardware para las
reglas precisas):

1. **Inicio del fotograma.** El contador de fotogramas del temporizador avanza, el contador de
   ciclos vuelve a 0, se rellena el presupuesto de píxeles de la GPU, la SPU produce el audio de
   este fotograma a partir de las órdenes que diste, y se capturan los mandos (lo que lees no
   cambia durante el fotograma).
2. **Se ejecuta tu código.** La CPU ejecuta una instrucción por ciclo hasta que ejecuta `WAIT` (o
   `HLT`), o hasta que ha usado los 250.000 ciclos del fotograma.
3. **Fin del fotograma.** El fotograma termina; empieza el siguiente.

```mermaid
sequenceDiagram
    participant H as Consola (inicio del fotograma)
    participant C as Tu código (CPU)
    participant G as GPU
    participant S as SPU
    H->>H: contador de fotogramas +1, contador de ciclos = 0
    H->>G: rellena el presupuesto de píxeles (2.073.600)
    H->>S: mezcla el audio de este fotograma
    H->>C: estado de los mandos capturado, ejecutar
    C->>C: lee la entrada, actualiza el estado del juego
    C->>G: clear, spr(), print() ... (cada uno gasta píxeles)
    C->>S: music.play(), sfx.play() ...
    C->>H: WAIT (se salta el resto del fotograma)
    Note over H,C: empieza el siguiente fotograma
```

Los presupuestos, según la referencia del hardware
([System Quick Reference](../asmref.es.md#referencia-rápida-del-sistema)):

| Presupuesto | Por fotograma | Por segundo |
|---|---|---|
| Ciclos de CPU | 250.000 | 15.000.000 |
| Píxeles de GPU | 9 x 640 x 360 = 2.073.600 | unos 124 millones |
| Muestras de audio por canal | 735 | 44.100 |

Dos consecuencias dan forma a todo juego:

* **Un fotograma que termina antes espera.** `WAIT` devuelve el resto del fotograma; el siguiente
  fotograma no empieza antes ni dura más. Eso es lo que te fija a 60 FPS. Un juego que hace una
  décima parte del trabajo permitido sigue funcionando exactamente a 60 FPS.
* **Un fotograma que se pasa se ralentiza.** Si usas más de 250.000 ciclos entre dos `WAIT`,
  pierdes la cadencia de 60 FPS y el excedente pasa al siguiente fotograma, así que el juego va a
  30 FPS (o la fracción que resulte) y, según dónde caiga el límite del fotograma, puede mostrarse
  una imagen a medio dibujar. No hay salto de fotogramas ni recuperación. Los juegos de paso fijo
  simplemente van más lentos.

Para hacerse una idea de la escala: el compilador emite algo así como de 10 a 20 instrucciones
para una sentencia sencilla como `x = x + 1` (estimado a partir del ensamblador generado; varía
con los tipos y el optimizador). Eso sitúa el presupuesto de CPU entre unos pocos miles y diez mil
sentencias sencillas por fotograma, lo que es generoso para un juego 2D pero no ilimitado. En el
lado de la GPU, un sprite de 32x32 cuesta 1.024 píxeles, así que en un fotograma caben unos 2.000,
menos lo que cueste el fondo: un borrado de pantalla completa cuesta media pantalla y una imagen a
pantalla completa una entera. Los dibujos con zoom cuestan un 15 % más y los rotados un 25 % más.
Cuando se agota el presupuesto de píxeles, el puerto `ioports.gpu.pixels` se lee como -1 y los
dibujos siguientes de ese fotograma se ignoran sin avisar.

## Dos formas de escribir el bucle

v32lua necesita al menos un punto de entrada, `main()` o `game_loop()`, y acepta un `init()`
opcional delante de cualquiera de los dos.

### `init()`

Si existe, `init()` se ejecuta exactamente una vez, después de preparar todas las globales de
nivel superior y antes de que empiece el bucle. Es el sitio para definir las regiones de textura,
fijar el color de borrado, construir los *pools* de objetos y arrancar la música.

### `game_loop()`: el arnés que espera solo

Escribes el trabajo de un fotograma. El compilador lo envuelve en un bucle que lo llama y después
lanza el `WAIT`:

```lua
local x = 0

function init()
    ioports.gpu.bgcolor = 0xFF000000
end

function game_loop()
    ioports.gpu.clear()
    x = (x + 2) % 640
    rectfill(x, 100, x + 15, 115)
end
```

Nunca escribes `system.wait()` y no puedes olvidarlo. Es la forma natural para juegos de arcade y
la que usan sobre todo los demás capítulos. Equivale a `TIC()` en TIC-80 y a `_draw()`/`_update()`
en PICO-8.

### `main()`: el bucle es tuyo

Aquí tu función se ejecuta una vez y la CPU se detiene cuando retorna, así que el bucle y el
`WAIT` los escribes tú:

```lua
function init()
    ioports.gpu.bgcolor = 0xFF000000
end

function main()
    local x = 0
    while true do
        ioports.gpu.clear()
        x = (x + 2) % 640
        rectfill(x, 100, x + 15, 115)
        system.wait()                -- fin del fotograma: obligatorio
    end
end
```

El compilador comprueba que `main()` contenga un `system.wait()` o un `ioports.gpu.sync()` (son la
misma instrucción) y avisa si no, porque sin uno de ellos el programa recorre su bucle a toda
velocidad sin ritmo o simplemente termina. La comprobación sigue las llamadas a tus propias
funciones (directamente y a través de otras funciones), así que una espera en una función auxiliar
a la que llama `main()` cuenta. El aviso es `main(): no WAIT or ioports.gpu.sync() found in
main() or in the functions it calls`. Si `main()` o una de esas funciones también llama a través
de una variable, un campo de tabla o una clausura, que la comprobación no puede seguir, el texto
añade que es solo una nota
([capítulo 4](04-build-pipeline.es.md#diagnóstico--v--w--g-y-compañía)).

El estilo `main()` se gana el sueldo cuando el flujo es secuencial por naturaleza: una pantalla de
título, luego un nivel, luego una pantalla de fin de partida, cada uno con su propio bucle y sus
variables locales, y funciones auxiliares bloqueantes como «espera un segundo»:

```lua
local function wait_frames(n)
    for i = 1, n do system.wait() end
end

local function title()
    while not btnp(4) do             -- hasta que se pulse Start
        ioports.gpu.clear()
        print(250, 170, "PRESS START")
        system.wait()
    end
end

local function play()
    local t = 0
    while t < 300 do                 -- 5 segundos
        ioports.gpu.clear()
        print(10, 10, t)
        t = t + 1
        system.wait()
    end
end

function main()
    while true do
        title()
        play()
        wait_frames(60)              -- una pausa de un segundo
    end
end
```

Cada bucle de aquí debe llamar a `system.wait()` una vez por iteración; si se te olvida uno, el
juego se congela en esa pantalla durante el resto del presupuesto del fotograma y después va a un
ritmo extraño.

> [!NOTE]
> Si declaras tanto `main()` como `game_loop()`, se ejecuta `main()` y `game_loop()` no se llama
> nunca. También puedes llamar a `system.wait()` dentro de `game_loop()` (simplemente termina
> antes el fotograma y el arnés espera al siguiente), lo que a veces viene bien para una
> introducción bloqueante.

### ¿Cuál debería usar?

| | `game_loop()` | `main()` |
|---|---|---|
| Ritmo de fotogramas | Automático | Escribes `system.wait()` |
| Estado entre fotogramas | Globales / locales de nivel superior | Las locales del bucle sirven |
| Pantallas / niveles | Variable de estado + cadena de `if` (más abajo) | Funciones con sus propios bucles |
| Fácil de olvidar | Nada | El `WAIT` |
| Igual que otras consolas de fantasía | Sí | Como el `main()` de C |

Ninguno es más rápido. Elige el que se lea mejor para tu juego; puedes convertir uno en el otro de
forma mecánica.

## Lo que genera el compilador

En los programas con `game_loop()`, el código de arranque es, en orden: algunas comprobaciones de
cordura de la distribución de la ROM, una llamada al inicializador global (tus sentencias de nivel
superior), una llamada a `init()` si existe, y después este bucle:

```text
__start:
    CALL  __function_game_loop    ; tu función
    WAIT                          ; fin del fotograma
    JMP   __start
    HLT                           ; (nunca se llega aquí)
```

En términos de Lua es exactamente:

```lua
-- (lo genera el compilador; tú no lo escribes)
-- ... inicialización de las globales ...
-- init()                                  -- solo si la definiste
while true do
    game_loop()
    system.wait()
end
```

En los programas con `main()`, el código de arranque es el mismo hasta `init()`, y después
`CALL __function_main` seguido de `HLT`. No se añade nada más: no hay borrado implícito, ni `WAIT`
implícito, ni paso de presentación. Si tu programa usa el teclado o el ratón v32io (capítulo 8),
el compilador inserta además una lectura del dispositivo una vez por fotograma antes de tu código
y antes de cada `WAIT`.

Como no hay borrado implícito, **tú** decides si un fotograma empieza con la pantalla limpia. La
mayoría de los juegos llaman primero a `ioports.gpu.clear()`. No borrar es un efecto legítimo
(estelas), y un borrado con un color translúcido es un desenfoque de movimiento barato
(capítulo 7).

## Diseño de paso fijo: el tiempo son fotogramas

La consola es determinista: cada fotograma dura 1/60 s, y un fotograma que se pasa simplemente se
alarga. Así que el estilo idiomático es **paso fijo sin tiempo delta**:

* Expresa las velocidades en **unidades por fotograma**: `x = x + 2` son 120 píxeles por segundo.
  Convierte desde segundos con `n * 60`.
* Expresa las duraciones en **fotogramas**: un temporizador de 3 segundos es `180`.
* Nunca multipliques por el «tiempo transcurrido». No existe; si lo quieres, siempre es `1/60`.

Cuenta el tiempo con variables normales, o con el contador de hardware que corre libremente:

```lua
local cooldown = 0
local flash    = 0

function game_loop()
    if cooldown > 0 then cooldown = cooldown - 1 end
    if btn(5) and cooldown == 0 then
        cooldown = 15                       -- 0,25 s a 60 fps
        flash = 6
    end
    if flash > 0 then flash = flash - 1 end

    -- reloj de animación a partir del contador de hardware: 0..3, 7,5 pasos por segundo
    local anim = (system.frames() // 8) % 4
end
```

`system.frames()` es «fotogramas desde el encendido» y sigue corriendo haga lo que haga tu
programa; es ideal para trucos de «cada N fotogramas» y animaciones en bucle
(`frames() // 8 % 4`). Dos precauciones:

* Cuenta desde el encendido, **no desde el inicio de tu juego**, y la BIOS se ejecuta primero, así
  que no empieza en 0 cuando empieza tu código. Para el tiempo transcurrido, guarda
  `local start = system.frames()` y resta.
* Como todo número, es un float32: exacto hasta 16.777.216 fotogramas (unas 77 horas), lo que no
  es un límite práctico.

Una variable contador que mantengas tú (`frame = frame + 1` en el estado de juego) sirve igual y
además se pausa cuando dejas de incrementarla, cosa que el contador de hardware no hace. Usa el
que corresponda según si el tiempo debe pausarse.

> [!TIP]
> Mantén una pequeña tabla de constantes con nombre para las duraciones
> (`local T_RESPAWN = 90`) en lugar de esparcir números mágicos; así, pasar de 90 a 120 fotogramas
> es una sola línea.

## Máquinas de estados

Sin corrutinas, la forma estándar de estructurar un juego es una **máquina de estados**: una
variable que dice en qué pantalla estás, y una función de actualización (y de dibujo) por estado.

```lua
local TITLE, PLAY, OVER = 1, 2, 3
local state = TITLE

function game_loop()
    ioports.gpu.clear()
    if state == TITLE then
        update_title()
    elseif state == PLAY then
        update_play()
        draw_play()
    else
        update_over()
    end
end
```

Cada `update_*` gestiona su propia entrada y decide las transiciones asignando `state` (y
reiniciando lo que necesite el siguiente estado: puntuaciones, temporizadores, el *pool* de
objetos). Una variable `state` también hace que la pausa sea trivial: un cuarto estado que solo
dibuja.

Con muchos estados, una tabla de funciones mantiene corto `game_loop()`:

```lua
local states = {
    [TITLE] = update_title,
    [PLAY]  = update_play,
    [OVER]  = update_over,
}

function game_loop()
    ioports.gpu.clear()
    states[state]()
end
```

(Las tablas de funciones están bien. Llamar a través de una tabla cuesta una búsqueda en hash o en
array más una llamada indirecta; la cadena de `if` son unas pocas comparaciones. Ambas quedan muy
por debajo del presupuesto del fotograma.)

Reinicia el mundo al entrar en un estado, no al salir, para que todos los caminos de entrada
acaben igual. En el ejemplo de abajo, `start_game()` hace el reinicio y además da semilla al
generador de números aleatorios.

## Las funciones de sistema

Todas son intrínsecas; consulta [api/native-api.md](api/native-api.es.md) para la referencia.

| Llamada | Devuelve | Notas |
|---|---|---|
| `system.wait()` | nil | `WAIT`: termina este fotograma. Igual que `ioports.gpu.sync()`. |
| `system.halt()` | nil | `HLT`: detiene la CPU para siempre (terminado, nada más que dibujar). |
| `system.frames()` | número | Fotogramas desde el encendido (`ioports.tim.frames`). Los `()` son opcionales. |
| `system.cycles()` | número | Ciclos de CPU usados hasta ahora **en este fotograma** (`ioports.tim.cycles`). Vuelve a 0 en cada fotograma. |
| `system.date()` | cadena, año, mes, día | `"YYYY-MM-DD"`, y después tres números. Reloj de tiempo real. |
| `system.time()` | cadena, hora, minuto, segundo | `"HH:MM:SS"`, y después tres números. |

`date()` y `time()` devuelven **cuatro** valores con la cadena formateada primero, así que para
obtener los números sáltatela:

```lua
local _, year, month, day       = system.date()
local _, hour, minute, second   = system.time()
```

Son un reloj de tiempo real, no un contador desde el arranque, y son decodificadores fijos: no hay
cadena de formato como en `os.date`. `system.frames` y `system.cycles` tampoco son tiempo de reloj
de pared; usa fotogramas para el tiempo de juego, y el reloj solo para cosas como una función
«diaria» o para dar semilla.

Para nombres portados al estilo de C hay una biblioteca opcional,
[`lib/time.lua`](https://github.com/wedge1020/v32lua/blob/main/lib/time.lua),
que se incluye con `--#include "time.lua"`. Define `frames_per_second`, `frame_time`,
`get_frame_counter()`, `end_frame()`, `sleep(frames)` (un bucle de `system.wait()`), y
`translate_date()` / `translate_time()`, que separan las palabras empaquetadas
`ioports.tim.date` / `ioports.tim.time` en una tabla. (`--#include` y dónde vive la biblioteca
están en los capítulos 2 y 15.)

## Números aleatorios

Dos interfaces, un solo generador por debajo.

| Llamada | Devuelve |
|---|---|
| `math.random()` | float en `[0, 1)` |
| `math.random(n)` | entero en `[1, n]` |
| `math.random(m, n)` | entero en `[m, n]` |
| `math.randomseed(x)` | da semilla al generador |
| `ioports.rng.value` | el siguiente valor en bruto, un entero de 1 a 2.147.483.646 |
| `ioports.rng.seed = x` | le da semilla (solo escritura) |

`math.random` está construido directamente sobre el puerto RNG de hardware de la consola (el
código generado lee `RNG_CurrentValue` y lo reduce), y `math.randomseed` escribe en el mismo
puerto: es el mismo registro que `ioports.rng.value` y `ioports.rng.seed`, así que las dos
interfaces comparten un generador. Volver a dar semilla a través de cualquiera reinicia la
secuencia para ambas, y una lectura de `ioports.rng.value` entre dos llamadas a `math.random()`
cambia lo que devuelve la segunda. Comprobado en v32sim: después de `ioports.rng.seed = 5`, dos
lecturas de `ioports.rng.value` dan `5` y `241355`; con una llamada a `math.random()` entre las
dos lecturas, la segunda lectura da en cambio `913028992`, porque la llamada consumió un valor.

Qué es el generador de hardware
([RNG en la referencia del hardware](../asmref.es.md#rng)): un generador congruencial lineal sencillo.
Consecuencias:

* **Es determinista desde el reinicio.** Tras el encendido la secuencia es siempre la misma (los
  primeros valores en bruto son 1, 48271, 182605794, ...), así que un juego que nunca da semilla
  se juega igual en cada arranque. Vale para una demo o una repetición; normalmente no es lo que
  quieres.
* **Dale semilla con algo que varíe.** El reloj de pared
  (`math.randomseed(ioports.tim.time)`) o, mejor para un juego, el contador de fotogramas en el
  momento en que el jugador pulsa Start (como hace `dodge.lua` más abajo): depende de cuánto tiempo
  se quedó en la pantalla de título.
* **Una semilla de 0 se ignora** (bloquearía el generador). **Una semilla negativa cuenta como su
  valor absoluto:** desde `20261128-dev`, `math.randomseed(-5)` da la misma semilla que
  `math.randomseed(5)` (una prueba que leyó `ioports.rng.value` justo después de cada llamada
  obtuvo `5` las dos veces). La escritura en bruto `ioports.rng.seed = x` no hace eso; el puerto
  solo borra el bit de signo de lo que recibe. Una semilla que no es un número (como la cadena que
  devuelve primero `system.time()`) recurre a una mezcla de la fecha y la hora (el compilador
  avisa cuando puede ver que ocurre).
* **Reduce con un módulo, no con una máscara.** `math.random(n)` reduce el valor en bruto módulo
  `n`; si usas `ioports.rng.value` tú mismo, haz lo mismo (`% n`), porque los bits bajos de este
  tipo de generador son débiles y `& mask` los dejaría al descubierto.

Para un nivel reproducible o una repetición, da una semilla fija (`math.randomseed(1234)`) al
principio y llama a `math.random` en el mismo orden.

## Medir el rendimiento

Adivinar no es fiable; Vircon32 te da dos medidores exactos.

**CPU: `system.cycles()`.** Cuenta los ciclos desde que empezó el fotograma. Léelo como lo último
antes de que termine el fotograma, y tendrás el coste de CPU del fotograma:

```lua
function game_loop()
    -- ... actualizar y dibujar ...
    used = system.cycles()          -- una global; léela en el siguiente fotograma
end
-- 250000 es el límite; used / 250000 es la fracción del fotograma
```

(Con `main()`, léelo justo antes de `system.wait()`.) Muestra el valor del fotograma anterior en
el siguiente fotograma, como hace `dodge.lua` con su medidor del botón Y. Ten en cuenta que una
lectura incluye el trabajo propio del compilador al inicio del fotograma, que es pequeño.

**GPU: `ioports.gpu.pixels`.** Es el presupuesto de píxeles *restante*, así que el gasto es
`2073600 - ioports.gpu.pixels`:

```lua
local spent = 2073600 - ioports.gpu.pixels
-- 2073600 son nueve pantallas completas; spent / 230400 es "pantallas dibujadas"
```

Una lectura de -1 significa que te quedaste sin presupuesto y los dibujos siguientes se
descartaron. Si desaparecen sprites del final de tu orden de dibujo (lo último que se dibuja), ese
es el síntoma.

**Comprobación a nivel de fotograma.** Si de repente todo el juego va a media velocidad, te has
pasado. Una prueba aproximada que no necesita medidores:

```lua
local f0 = system.frames()
heavy_function()
local frames_taken = system.frames() - f0   -- 0 = cabe en este fotograma
```

Si `frames_taken` es mayor que 0, la función cruzó el límite de un fotograma.

> [!TIP]
> El optimizador [v32opt](https://github.com/wedge1020/v32opt) (capítulo
> 16) reduce el número de instrucciones del código generado, lo que baja directamente la lectura
> de ciclos. Mide con él y sin él.

## Juntándolo todo

[`examples/ch06-game-loop/dodge.lua`](examples/ch06-game-loop/dodge.lua)
es un juego completo sin recursos: esquiva los bloques que caen con Izquierda y Derecha. Demuestra
cada idea de este capítulo:

* `init()` construye una vez un ***pool*** de 12 tablas de bloque; `game_loop()` solo las
  reutiliza, así que no se reserva nada por fotograma.
* Una **máquina de estados** `TITLE`/`PLAY`/`OVER`, con `start_game()` como punto de reinicio al
  entrar.
* Movimiento de **paso fijo** en píxeles por fotograma, y el tiempo guardado como un recuento de
  fotogramas (`frame // 60` son los segundos sobrevividos).
* **Semilla** del generador aleatorio a partir de `system.frames()` cuando el jugador empieza.
* Frecuencia de aparición y velocidad de los bloques que aumentan con el contador de fotogramas.
* Un **medidor de rendimiento** (pulsa Y) que muestra el `system.cycles()` y el gasto de píxeles
  del fotograma anterior.
* Texto mostrado como etiqueta y número por separado (`print(60, 10, frame // 60)`) para que el
  HUD no reserve cadenas en cada fotograma.

Compílalo (los scripts Make son opcionales; no hacen falta recursos):

```sh
v32lua --no-build-scripts -o obj/dodge.asm dodge.lua
```

<details>
<summary>Listado: dodge.lua</summary>

```lua
--#title "Dodge (chapter 6)"
--#version "1.0"

local SW, SH   = 640, 360       -- tamaño de la pantalla
local PLAYER_W = 32
local PLAYER_Y = 320
local NBLOCKS  = 12             -- tamaño del pool: las tablas se crean una vez, en init()

local TITLE, PLAY, OVER = 1, 2, 3
local state = TITLE

local px              -- x del jugador (borde izquierdo)
local blocks          -- pool de bloques que caen
local frame           -- fotogramas pasados en PLAY
local spawn_every     -- fotogramas entre apariciones, se reduce con el tiempo
local score, best = 0, 0
local show_meter = false
local cycles_used, pixels_used = 0, 0

function init()
    ioports.gpu.bgcolor = 0xFF201020
    blocks = {}
    for i = 1, NBLOCKS do
        blocks[i] = {active = false, x = 0, y = 0, w = 24, speed = 3}
    end
end

local function start_game()
    px = (SW - PLAYER_W) // 2
    frame = 0
    spawn_every = 40
    score = 0
    for i = 1, NBLOCKS do blocks[i].active = false end
    -- El RNG empieza en el mismo valor en cada arranque.  Dale semilla con el
    -- contador de fotogramas: depende de cuánto se quedó el jugador en el título.
    math.randomseed(system.frames())
    state = PLAY
end

local function spawn()
    for i = 1, NBLOCKS do
        local b = blocks[i]
        if not b.active then
            b.active = true
            b.w = math.random(16, 48)
            b.x = math.random(0, SW - b.w)
            b.y = -20
            b.speed = 2 + math.random() * 3 + frame / 1200
            return
        end
    end
end

local function update_title()
    if btnp(4) or btnp(5) then start_game() end
end

local function update_play()
    -- movimiento: píxeles por fotograma (no hay tiempo delta)
    if btn(0) then px = px - 5 end
    if btn(1) then px = px + 5 end
    if px < 0 then px = 0 end
    if px > SW - PLAYER_W then px = SW - PLAYER_W end

    frame = frame + 1
    if frame % spawn_every == 0 then
        spawn()
        if spawn_every > 12 and frame % 300 == 0 then
            spawn_every = spawn_every - 4        -- acelera cada 5 segundos
        end
    end

    for i = 1, NBLOCKS do
        local b = blocks[i]
        if b.active then
            b.y = b.y + b.speed
            if b.y > SH then
                b.active = false
            elseif b.y + 20 > PLAYER_Y and b.y < PLAYER_Y + 16
                   and b.x < px + PLAYER_W and b.x + b.w > px then
                state = OVER
                score = frame // 60                  -- segundos enteros sobrevividos
                if score > best then best = score end
            end
        end
    end
end

local function update_over()
    if btnp(4) or btnp(5) then state = TITLE end
end

local function draw_play()
    for i = 1, NBLOCKS do
        local b = blocks[i]
        if b.active then
            rectfill(b.x, b.y, b.x + b.w, b.y + 20, rgba(230, 90, 60))
        end
    end
    rectfill(px, PLAYER_Y, px + PLAYER_W, PLAYER_Y + 16, rgba(90, 220, 140))
end

function game_loop()
    ioports.gpu.clear()                              -- usa bgcolor

    if state == TITLE then
        update_title()
        print(250, 120, "D O D G E")
        print(190, 170, "Left/Right to move, Start to play")
        print(250, 220, "BEST")
        print(310, 220, best)
    elseif state == PLAY then
        update_play()
        draw_play()
        print(10, 10, "TIME")
        print(60, 10, frame // 60)
    else
        update_over()
        draw_play()
        print(240, 140, "GAME OVER")
        print(240, 170, "SURVIVED")
        print(330, 170, score)
        print(190, 220, "Start to return to the title")
    end

    -- Y activa o desactiva el medidor de rendimiento (cifras del fotograma anterior).
    if btnp(8) then show_meter = not show_meter end
    if show_meter then
        print(10, 330, "CYC")
        print(60, 330, cycles_used)
        print(220, 330, "PIX")
        print(270, 330, pixels_used)
    end
    cycles_used = system.cycles()
    pixels_used = 2073600 - ioports.gpu.pixels
end
```

</details>

Comportamiento esperado: una pantalla de título con la mejor puntuación; tras pulsar Start, un
bloque verde abajo se mueve 5 píxeles por fotograma con la cruceta mientras caen bloques naranjas,
cada vez más a menudo según pasa el tiempo; tocar uno muestra "GAME OVER" y el número de segundos
sobrevividos; Start vuelve al título. Pulsar Y muestra las lecturas de ciclos y píxeles en la parte
de abajo.

Algunas cosas que probar:

* Sube `NBLOCKS` a 200 y haz que aparezcan más rápido, y observa el medidor de ciclos.
* Sustituye `print(60, 10, frame // 60)` por `print(10, 10, "TIME " .. frame // 60)`
  y piensa cuánta RAM reserva eso en una sesión de diez minutos (el capítulo 13 tiene las
  cuentas).
* Conviértelo de `game_loop()` a `main()` con una función por pantalla.

---

← [5. Lua en Vircon32](05-lua-on-vircon32.es.md) · [Índice](README.es.md) · [7. Gráficos](07-graphics.es.md) →
