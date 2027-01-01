[English](08-input.md) | **Español** | [Français](08-input.fr.md)

# 8. Entrada

La consola Vircon32 tiene exactamente un tipo de dispositivo de entrada: el **mando**, hasta
cuatro. Cada mando es puramente digital: una cruceta, Start y los botones A, B, X, Y, L y R. No hay
stick analógico, ni presión, ni vibración, ni teclado ni ratón. (Un teclado y un ratón *pueden*
llegar a un programa de v32lua, pero solo mediante hardware adicional o un emulador modificado;
consulta [la última sección](#teclado-y-ratón-v32io).)

Lo que hace agradable el modelo de mando es la forma en que el hardware informa de un botón: no
como 0 o 1, sino como un **recuento de fotogramas**. Este capítulo explica esa codificación, las
dos capas que v32lua ofrece por encima (`ioports.inp.*` y `btn()`/`btnp()`), las trampas en torno
a la selección del mando que estás leyendo, la entrada para dos jugadores y la máscara de bits
empaquetada.

Este documento describe v32lua `20270101-release`.

## Contenido

- [El modelo de mando](#el-modelo-de-mando)
- [Qué devuelve una lectura: fotogramas pulsado](#qué-devuelve-una-lectura-fotogramas-pulsado)
- [Seleccionar un mando](#seleccionar-un-mando)
- [Los puertos en bruto](#los-puertos-en-bruto)
- [btn() y btnp()](#btn-y-btnp)
- [Pulsado en este fotograma, mantenido, soltado, repetición](#pulsado-en-este-fotograma-mantenido-soltado-repetición)
- [Dos jugadores y estado de conexión](#dos-jugadores-y-estado-de-conexión)
- [La máscara de bits: ioports.inp.inputs](#la-máscara-de-bits-ioportsinpinputs)
- [Casos límite](#casos-límite)
- [Teclado y ratón (v32io)](#teclado-y-ratón-v32io)
- [Juntándolo todo](#juntándolo-todo)

## El modelo de mando

Hay cuatro **puertos** de mando (numerados de 0 a 3) y once controles en cada mando:

| Control | id de `btn()` | Nombre del puerto en bruto |
|---|---|---|
| Izquierda | 0 | `ioports.inp.left` |
| Derecha | 1 | `ioports.inp.right` |
| Arriba | 2 | `ioports.inp.up` |
| Abajo | 3 | `ioports.inp.down` |
| Start | 4 | `ioports.inp.START` |
| A | 5 | `ioports.inp.A` |
| B | 6 | `ioports.inp.B` |
| X | 7 | `ioports.inp.X` |
| Y | 8 | `ioports.inp.Y` |
| L (gatillo izquierdo) | 9 | `ioports.inp.L` |
| R (gatillo derecho) | 10 | `ioports.inp.R` |

> [!IMPORTANT]
> Estos son los ids del **hardware**, no los de PICO-8 o TIC-80. Si has portado a mano un cartucho
> de PICO-8, `btn(4)` aquí es Start, no un botón frontal. (Las capas de compatibilidad,
> `--#api "pico8"` y `--#api "tic80"`, usan su propia numeración; esta tabla es para la API
> nativa.)

Los mandos se leen **capturados**: la consola lee todos los mandos una vez, al empezar el
fotograma, así que todas las lecturas dentro de un fotograma ven los mismos valores. Puedes leer
tantas veces como quieras sin efecto sobre la temporización.

El emulador de escritorio oficial asigna por defecto teclas al primer mando (se pueden
reconfigurar): las flechas para la cruceta, Enter para Start, y X, Z, S, A, Q, W para A, B, X, Y,
L, R.

## Qué devuelve una lectura: fotogramas pulsado

Un puerto de mando no devuelve un booleano. Devuelve un **recuento de fotogramas con signo**,
limitado a más o menos 3600:

| Valor | Significado |
|---|---|
| `> 0` | Pulsado, durante ese número de fotogramas. `1` es el primer fotograma en que estuvo abajo. |
| `<= 0` | No pulsado, durante ese número de fotogramas. `-1` es el primer fotograma en que estuvo arriba; un mando que nunca se ha tocado da `-3600`. |

Piensa en ello como un cronómetro que siempre está en marcha: positivo mientras se mantiene,
negativo mientras está suelto. Un solo número te dice tres cosas: si el botón está abajo (`> 0`),
si *acaba* de bajar (`== 1`) y cuánto tiempo lleva en su estado actual.

```mermaid
flowchart LR
    A["...<br/>-3<br/>-2<br/>-1"] -->|"pulsar"| B["1<br/>2<br/>3<br/>...<br/>60"] -->|"soltar"| C["-1<br/>-2<br/>-3<br/>..."]
```

Por eso rara vez necesitas estado propio:

| Quieres saber | Prueba |
|---|---|
| ¿Está pulsado? | `ioports.inp.A > 0` |
| ¿Bajó en este fotograma? | `ioports.inp.A == 1` |
| ¿Subió en este fotograma? | `ioports.inp.A == -1` |
| ¿Pulsado al menos un segundo? | `ioports.inp.A >= 60` |
| ¿Soltado hace poco (doble toque, ventana de combo)? | `ioports.inp.A < 0 and ioports.inp.A > -10` |
| Repetición automática mientras se mantiene | `a == 1 or (a > 20 and (a - 20) % 6 == 0)` |

La última fila es el patrón estándar de los menús: actuar en el primer fotograma, esperar 20
fotogramas y después repetir cada 6.

> [!WARNING]
> **El cero es verdadero en Lua.** `if ioports.inp.left then` es *siempre* verdadero, porque un
> botón suelto es un número (`<= 0`), y todo número es verdadero. Compara siempre:
> `if ioports.inp.left > 0 then`. (`btn()` devuelve un booleano de verdad y no tiene esta trampa.)

## Seleccionar un mando

Todos los puertos `ioports.inp.*` leen el mando **seleccionado en ese momento**. Selecciona uno
escribiendo su número:

```lua
ioports.inp.gamepad = 1          -- a partir de aquí, left/right/A/... se refieren al mando 1
local fire = ioports.inp.A
```

Cosas que conviene saber:

* Tras un reinicio la consola selecciona el mando 0. La selección persiste hasta que la cambies,
  también entre fotogramas. No cuentes con que otro código la haya dejado en el valor que
  esperas; **fíjala de forma explícita** al principio del código que lee un mando, sobre todo en
  un bucle sobre varios mandos.
* Leer `ioports.inp.gamepad` devuelve el último valor que escribiste *tú*, tal como lo registra el
  entorno de ejecución del compilador (los emuladores no pueden leer el puerto de vuelta de forma
  fiable).
* El hardware ignora la escritura de un número fuera del rango de 0 a 3.

## Los puertos en bruto

| Puerto | Tipo | Significado |
|---|---|---|
| `ioports.inp.gamepad` | entero, lectura/escritura | Mando seleccionado, de 0 a 3 |
| `ioports.inp.status` | booleano, lectura | ¿Está conectado el mando seleccionado? |
| `ioports.inp.left`, `right`, `up`, `down` | entero, lectura | Fotogramas pulsado / soltado |
| `ioports.inp.A`, `B`, `X`, `Y`, `L`, `R`, `START` | entero, lectura | La misma codificación |
| `ioports.inp.inputs` | entero, lectura | Los once como una máscara de bits (más abajo) |

Los nombres distinguen mayúsculas y minúsculas (`ioports.inp.START`, no `.start`); un nombre
erróneo es un error de compilación que enumera los válidos. Los puertos se compilan a una sola
instrucción `IN` (y una conversión a float), así que son la forma más barata de leer un botón.

## btn() y btnp()

```lua
btn(id [, player])     -- verdadero mientras el botón está pulsado
btnp(id [, player])    -- verdadero en el fotograma en que baja
```

Ambas reciben los ids de la tabla de arriba y devuelven booleanos de verdad. Son cómodas y se leen
bien:

```lua
if btn(0) then x = x - 2 end              -- Izquierda pulsada
if btnp(5) then fire() end                -- A recién pulsado
if btnp(4, 1) then pause(1) end           -- Start en el mando 1
```

Un `id` fuera del rango de 0 a 10 devuelve `false` en lugar de lanzar un error.

Comportamiento que necesitas conocer:

**`player` selecciona el mando, y se queda seleccionado.** `btn(5, 1)` escribe 1 en el puerto del
mando y lee A. Un `btn(5)` posterior sin jugador lee *también el mando 1*, porque «omitido»
significa «el mando que esté seleccionado ahora». En un juego de dos jugadores, o bien pasa
siempre `player`, o bien escribe tú `ioports.inp.gamepad` una vez por mando y por fotograma.

**`btn()` es `>= 1`.** Es exactamente `ioports.inp.X > 0` para el puerto correspondiente.

**`btnp()` tiene memoria.** El hardware informa de «fotogramas pulsado», pero `btnp()` trabaja a
partir de su propia tabla de «¿estaba abajo la última vez que miré?», una entrada para cada uno de
los 4 x 11 pares mando/botón, actualizada *cada vez que lo llamas*. Eso tiene consecuencias:

* **Llámalo una vez por botón y por fotograma.** Si llamas a `btnp(5)` dos veces en el mismo
  fotograma, la segunda llamada devuelve `false` (la primera ya anotó el botón como abajo). Guarda
  el resultado en una local.
* **Estado obsoleto tras saltarse fotogramas.** El estado recordado solo se refresca cuando
  llamas a `btnp` para ese botón. Si el botón A está pulsado mientras tu juego está en un estado
  que nunca llama a `btnp(5)` (por ejemplo, una escena de vídeo), y después entras en un estado
  que sí lo llama, la primera llamada ve «estaba arriba, ahora abajo» y devuelve `true` de
  inmediato, como si el jugador acabara de pulsarlo. Los jugadores lo notan como un disparo que
  sale en el instante en que aparece una pantalla.
* No está ligado a los fotogramas en absoluto: solo a las llamadas.

La alternativa sin estado es `ioports.inp.A == 1`, que le pregunta directamente al hardware «¿es
este el primer fotograma en que está abajo?». No puede quedar obsoleta, porque el contador del
hardware siempre está en marcha, y funciona con cualquier mando. (Solo es verdadera en el
fotograma en que empezó la pulsación, así que si un estado consume una pulsación y cambia de
estado en el mismo fotograma, el código del siguiente estado en ese mismo fotograma también ve
`== 1`. Resuélvelo haciendo la transición al final del fotograma, o retornando de la función.) Usa
`btnp` por legibilidad y `== 1` cuando te importe el estado obsoleto o quieras leer el contador de
pulsación.

## Pulsado en este fotograma, mantenido, soltado, repetición

Poniendo la codificación a trabajar. Estas son recetas pequeñas y completas al estilo
`game_loop()` del capítulo 6:

```lua
local charge = 0

function game_loop()
    ioports.inp.gamepad = 0

    -- salta en el fotograma en que baja A; no hace falta estado
    if ioports.inp.A == 1 then jump() end

    -- mantén B para cargar un disparo, suelta para disparar
    if ioports.inp.B > 0 then
        charge = ioports.inp.B               -- ya cuenta los fotogramas pulsado
        if charge > 90 then charge = 90 end  -- tope de 1,5 s
    elseif ioports.inp.B == -1 and charge > 0 then
        fire(charge)                         -- el fotograma en que se soltó
        charge = 0
    end

    -- cursor de menú con repetición automática
    local d = ioports.inp.down
    if d == 1 or (d > 20 and (d - 20) % 6 == 0) then
        cursor = cursor + 1
    end
end
```

La carga y la detección de doble toque salen gratis: el contador *es* el temporizador. Para
«pulsado en los últimos 10 fotogramas», prueba `ioports.inp.A > 0 and ioports.inp.A <= 10`.

## Dos jugadores y estado de conexión

Selecciona el mando, comprueba que existe, léelo. Un bucle sobre los mandos mantiene el código
idéntico para cada jugador:

```lua
local px = {100, 200, 300, 400}          -- una posición por mando (índice pad + 1)

function game_loop()
    for pad = 0, 3 do
        ioports.inp.gamepad = pad
        if ioports.inp.status then       -- un booleano de verdad: ¿conectado?
            local p = pad + 1
            if ioports.inp.left  > 0 then px[p] = px[p] - 3 end
            if ioports.inp.right > 0 then px[p] = px[p] + 3 end
        end
    end
end
```

* `ioports.inp.status` es un booleano (`true`/`false`, así que es seguro en un `if`). Un mando no
  conectado ignora la entrada y da `-3600` en todos los controles. Para una pantalla de
  «jugadores» que deje unirse a la gente pulsando Start, consulta `status` y `START`.
* No supongas que los mandos están conectados en orden. Puede faltar el mando 0 y estar el mando 1
  (un jugador puede enchufarlo en la segunda toma).
* Recuerda que `btn(id, pad)` y `btnp(id, pad)` dejan el mando seleccionado. El bucle de arriba
  fija la selección en cada iteración, así que es seguro mezclarlos.

## La máscara de bits: ioports.inp.inputs

`ioports.inp.inputs` lee **los once controles del mando seleccionado de una vez** y los empaqueta
en un solo número, un bit cada uno (1 = pulsado, con la misma prueba `> 0` que `btn()`):

| Bit | 10 | 9 | 8 | 7 | 6 | 5 | 4 | 3 | 2 | 1 | 0 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Control | Izquierda | Derecha | Arriba | Abajo | Start | A | B | X | Y | L | R |

Por tanto, el bit del id *i* de `btn()` es `10 - i`:

```lua
local mask = ioports.inp.inputs
local a_down = (mask >> (10 - 5)) & 1      -- A tiene el id 5: 1 si está pulsado
```

Es una instantánea de lo *pulsado*, sin recuentos de fotogramas y sin versión de máscara de
`btnp`. Se gana su sitio cuando lo que quieres tratar como un solo valor es toda la entrada: grabar
una repetición (guarda un número por fotograma), pasar la entrada a una función, o detectar
flancos en todos los botones a la vez:

```lua
local prev = 0
function game_loop()
    ioports.inp.gamepad = 0
    local mask     = ioports.inp.inputs
    local pressed  = mask & ~prev          -- bits que acaban de pasar de 0 a 1
    local released = prev & ~mask          -- bits que acaban de pasar de 1 a 0
    prev = mask
    if (pressed & 32) ~= 0 then jump() end -- bit 5 = A
end
```

Los operadores de bits funcionan aquí porque la máscara es un entero pequeño (11 bits), muy por
dentro de los 24 bits exactos del float32. Pon paréntesis alrededor de las expresiones de bits que
compares, como arriba, para que la agrupación no deje lugar a dudas.

> [!NOTE]
> Un sistema de repeticiones basado en esto es diminuto: guarda `ioports.inp.inputs` en una tabla
> en cada fotograma y, al reproducir, decodifícalo con `(mask >> n) & 1`. Una consola fija a 60 Hz
> y `math.randomseed` con una semilla fija hacen que las repeticiones sean deterministas
> (capítulo 6).

## Casos límite

* **Las dos direcciones a la vez.** El hardware no puede informar de Izquierda y Derecha (ni de
  Arriba y Abajo) pulsadas a la vez: pulsar una suelta la opuesta. Nunca tienes que resolver el
  conflicto.
* **Los mandos no conectados** dan `-3600` en todo y `status` es `false`.
* **`btn()` con un id incorrecto** devuelve `false`. Un `player` incorrecto para `btnp()` se
  limita de 0 a 3 para la tabla de estado.
* **Los recuentos tienen un tope de 3600** (un minuto a 60 Hz): un botón pulsado más tiempo se
  queda en `3600`.
* **Las lecturas se capturan.** Nada cambia durante un fotograma; una pulsación que baja y vuelve
  a subir entre dos fotogramas no se ve.
* **Start.** En una consola real Start aquí es un botón más; en la API nativa nada de v32lua
  pausa por ti (las capas PICO-8 y TIC-80 sí, como hacen esas consolas). Implementa tú un estado
  de pausa (capítulo 6).
* **Desconexión a mitad de partida.** Un mando que desaparece da `-3600` y `status` pasa a
  `false`. Un juego que necesita dos jugadores debería comprobar `status` en cada fotograma y
  pausar, no solo al arrancar.

## Teclado y ratón (v32io)

> [!WARNING]
> **La consola no tiene teclado ni ratón.** Las funciones de esta sección solo funcionan con un
> **adaptador de hardware v32io** (un teclado o ratón USB que el ordenador ve como un mando), o con
> un **emulador modificado** (la rama `v32io` del fork ComputerSoftware de wedge1020, o el código
> fuente del emulador oficial con los parches de v32io) que lee el propio teclado y ratón de tu
> ordenador. En el emulador oficial, o en una consola real, el programa compila y se ejecuta, pero
> **nunca hay ninguna tecla pulsada y el ratón nunca se mueve**. Un juego que los use debería
> indicarlo y ofrecer también controles con mando.

Cómo funciona, en una frase: el teclado o el ratón se disfraza de mando, usando los 11 controles
de un mando como 11 bits de datos. El entorno de ejecución de v32lua lo decodifica por ti, una vez
por fotograma, pero solo si tu código fuente usa estas funciones (un programa que no las usa no
recibe nada de ese código). Por defecto, el teclado se lee del **puerto de mando 2** y el ratón
del **puerto 3**, lo que deja los mandos 0 y 1 para mandos de verdad. Cámbialo con las opciones
`--keyboard N` / `--mouse N`, las indicaciones `--#keyboard N` / `--#mouse N`, o
`kbd.port(n)` / `mouse.port(n)` en tiempo de ejecución. La preparación del adaptador o del
emulador se describe en el
[API.md](https://github.com/wedge1020/v32lua/blob/main/doc/API.md#keyboard-and-mouse-what-you-need-v32io)
original.

Un mando normal que se deje en el puerto del teclado o del ratón se lee como si fuera uno de
ellos, y sus botones se convierten en teclas aleatorias; `kbd.connected()` y `mouse.connected()`
solo dicen que hay *un mando* en ese puerto.

**Teclado**

| Llamada | Devuelve |
|---|---|
| `key([k])` | `true` mientras la tecla `k` está pulsada (sin `k`: cualquier tecla) |
| `keyp([k [, hold, period]])` | `true` el fotograma en que `k` bajó; con `hold` y `period`, también se repite mientras se mantiene |
| `kbd.read()` | El siguiente carácter tecleado como número (con Mayúsculas y Bloq Mayús aplicados), o `nil` |
| `kbd.event()` | El siguiente evento: `+code` pulsada, `-code` soltada, o `nil` |
| `kbd.glyph(v)` | El carácter de la fuente de la BIOS para un valor de `kbd.read()`, o `nil` para una tecla que no es un carácter |
| `kbd.port([n])`, `kbd.capslock()`, `kbd.connected()`, `kbd.clear()` | Puerto, Bloq Mayús, dispositivo presente, descartar los eventos no leídos |

`k` es un código de tecla o un literal de cadena que se convierte en código al compilar: un
carácter (`"a"`, `"/"`), o un nombre (`"up"`, `"enter"`, `"space"`, `"escape"`, de `"f1"` a
`"f12"`, `"shift"`, `"ctrl"`, `"alt"`, ...). La tabla completa de códigos está en la
[referencia original](https://github.com/wedge1020/v32lua/blob/main/doc/API.md#keyboard-key--keyp--kbd).

```lua
local text = ""

function game_loop()
    ioports.gpu.clear()

    if key("left")  or btn(0) then x = x - 2 end      -- teclado O mando
    if key("right") or btn(1) then x = x + 2 end
    if keyp("space") or btnp(5) then fire() end
    if key("ctrl") and keyp("s") then save() end
    if keyp("down", 20, 4) then menu_next() end       -- se repite mientras se mantiene

    -- texto tecleado: lee todos los caracteres pendientes
    local c = kbd.read()
    while c do
        if c == 8 then                                -- Retroceso
            text = string.sub(text, 1, -2)
        else
            local g = kbd.glyph(c)                    -- nil para teclas sin carácter
            if g then text = text .. string.char(g) end
        end
        c = kbd.read()
    end
    print(0, 0, text)                                 -- dibuja la cadena ya hecha
    rectfill(#text * 10, 16, #text * 10 + 8, 18)      -- un cursor (sin reservar memoria)
end
```

**Ratón**

| Llamada | Devuelve |
|---|---|
| `mouse()` | `x, y, left, middle, right, scrollx, scrolly` (los botones son booleanos; el desplazamiento siempre es 0) |
| `mouse.pressed([b])`, `mouse.released([b])` | Un botón de `b` (1 izquierdo, 2 derecho, 4 central; se admiten sumas) bajó / subió en este fotograma |
| `mouse.buttons()` | Botones pulsados, como 1 + 2 + 4 |
| `mouse.delta()` | `dx, dy`: el movimiento de este fotograma |
| `mouse.position([x, y])`, `mouse.bounds(x1, y1, x2, y2)`, `mouse.scale([n])` | El puntero, sus límites, su velocidad (por defecto 2 píxeles por paso) |
| `mouse.port([n])`, `mouse.connected()` | Puerto, dispositivo presente |

El dispositivo informa del movimiento, no de la posición, así que el entorno de ejecución mantiene
un puntero que empieza en el centro de la pantalla (320, 180) y por defecto se queda dentro de la
pantalla.

```lua
function game_loop()
    local x, y, left = mouse()
    if mouse.pressed(1) then click_at(x, y) end       -- el botón izquierdo bajó
    if left then draw_at(x, y) end                    -- pulsado
    rectfill(x - 1, y - 1, x + 1, y + 1)              -- el puntero
end
```

Algunas reglas propias de estos dispositivos:

* **Ambos deben leerse en cada fotograma**, o se pierden eventos. El compilador lo hace por ti en
  `game_loop()` y antes de cada `system.wait()` / `ioports.gpu.sync()`; un bucle escrito a mano
  con `__rawasm__("WAIT")` se lo saltaría.
* No leas el puerto del teclado o del ratón con `btn()` ni con `ioports.inp.*`: sus «botones» son
  bits de datos.
* Una función o global tuya llamada `kbd` o `mouse` sustituye a las internas (como con toda
  intrínseca, capítulo 5).

La referencia completa, con los protocolos, está en el proyecto original:
[Keyboard](https://github.com/wedge1020/v32lua/blob/main/doc/API.md#keyboard-key--keyp--kbd)
y
[Mouse](https://github.com/wedge1020/v32lua/blob/main/doc/API.md#mouse-mouse--mouse).

## Juntándolo todo

[`examples/ch08-input/pads.lua`](examples/ch08-input/pads.lua) muestra todo el panorama en
pantalla, sin recursos. La pantalla se divide en cuatro paneles, uno por mando. Para cada mando
conectado muestra:

* el estado `ON` (de `ioports.inp.status`), o `--` y "not connected";
* los once bits de `ioports.inp.inputs` como pequeños cuadrados (verdes cuando están pulsados), en
  el orden de la tabla de arriba;
* los contadores de fotogramas en bruto de A y B, que puedes ver subir mientras los mantienes y
  pasar a negativo al soltarlos;
* un contador "HITS" que sube cada vez que baja A, usando la prueba sin estado `== 1`;
* un cuadrado que mueves con la cruceta (usando la prueba `> 0`), que se vuelve amarillo o azul
  cada vez que pulsas Start en ese mando (usando `btnp(4, pad)`).

El mando 0 maneja además un menú de cuatro opciones abajo a la izquierda con la receta de
repetición de arriba (arriba o abajo, repitiendo tras 20 fotogramas).

Fija `ioports.inp.gamepad = pad` de forma explícita al principio de cada iteración del bucle, como
se recomienda, y muestra los números directamente, así que no se reservan cadenas en cada
fotograma. Compílalo con:

```sh
v32lua --no-build-scripts -o obj/pads.asm pads.lua
```

<details>
<summary>Listado: pads.lua</summary>

```lua
--#title "Gamepads (chapter 8)"
--#version "1.0"

local PAD_W   = 160                 -- la pantalla se divide en 4 paneles
local MIN_X, MAX_X = 8, 128
local MIN_Y, MAX_Y = 110, 230

local sq_x, sq_y = {}, {}           -- un cuadrado por mando (índice pad + 1)
local presses    = {}               -- cuántas veces ha bajado A
local ready      = {}               -- Start lo alterna

local items  = {"START GAME", "OPTIONS", "HIGH SCORES", "QUIT"}
local cursor = 1

function init()
    ioports.gpu.bgcolor = 0xFF201020
    for p = 1, 4 do
        sq_x[p] = MIN_X + 52
        sq_y[p] = MIN_Y + 40
        presses[p] = 0
        ready[p] = false
    end
end

local function update_menu()
    -- aquí el mando 0 debe ser el seleccionado
    local d = ioports.inp.down          -- fotogramas pulsado (> 0) o desde que se soltó (< 0)
    local u = ioports.inp.up
    -- actúa en el primer fotograma, y repite cada 6 fotogramas tras 20 pulsado
    if d == 1 or (d > 20 and (d - 20) % 6 == 0) then
        cursor = cursor + 1
        if cursor > #items then cursor = 1 end
    end
    if u == 1 or (u > 20 and (u - 20) % 6 == 0) then
        cursor = cursor - 1
        if cursor < 1 then cursor = #items end
    end
end

local function draw_bits(x0, y0, mask)
    -- el bit 10 es Izquierda ... el bit 0 es R (el orden de los ids de botón)
    for b = 0, 10 do
        local on = (mask >> (10 - b)) & 1
        local x = x0 + b * 13
        if on == 1 then
            rectfill(x, y0, x + 10, y0 + 10, rgba(90, 230, 130))
        else
            rectfill(x, y0, x + 10, y0 + 10, rgba(60, 60, 80))
        end
    end
end

function game_loop()
    ioports.gpu.clear()

    for pad = 0, 3 do
        ioports.inp.gamepad = pad                -- selecciónalo primero, en cada fotograma
        local x0 = pad * PAD_W
        local p  = pad + 1

        print(x0 + 8, 8, "PAD")
        print(x0 + 48, 8, pad)

        if ioports.inp.status then               -- un booleano de verdad
            print(x0 + 90, 8, "ON")

            -- movimiento a partir de los contadores en bruto: > 0 significa pulsado
            if ioports.inp.left  > 0 then sq_x[p] = sq_x[p] - 3 end
            if ioports.inp.right > 0 then sq_x[p] = sq_x[p] + 3 end
            if ioports.inp.up    > 0 then sq_y[p] = sq_y[p] - 3 end
            if ioports.inp.down  > 0 then sq_y[p] = sq_y[p] + 3 end
            if sq_x[p] < MIN_X then sq_x[p] = MIN_X end
            if sq_x[p] > MAX_X then sq_x[p] = MAX_X end
            if sq_y[p] < MIN_Y then sq_y[p] = MIN_Y end
            if sq_y[p] > MAX_Y then sq_y[p] = MAX_Y end

            -- "== 1" es el fotograma en que bajó un botón: no hace falta estado
            if ioports.inp.A == 1 then presses[p] = presses[p] + 1 end
            -- btnp() hace lo mismo con su propio estado; Start alterna ready
            if btnp(4, pad) then ready[p] = not ready[p] end

            draw_bits(x0 + 8, 40, ioports.inp.inputs)

            print(x0 + 8, 62, "A")
            print(x0 + 28, 62, ioports.inp.A)    -- fotogramas pulsado, o <= 0
            print(x0 + 8, 82, "B")
            print(x0 + 28, 82, ioports.inp.B)
            print(x0 + 80, 62, "HITS")
            print(x0 + 120, 62, presses[p])

            if ready[p] then
                rectfill(sq_x[p], sq_y[p], sq_x[p] + 15, sq_y[p] + 15, rgba(255, 210, 60))
            else
                rectfill(sq_x[p], sq_y[p], sq_x[p] + 15, sq_y[p] + 15, rgba(120, 170, 255))
            end
            if pad == 0 then update_menu() end
        else
            print(x0 + 90, 8, "--")
            print(x0 + 8, 130, "not connected")
        end
    end

    -- el menú (mando 0)
    for i = 1, #items do
        if i == cursor then
            ioports.gpu.multiply = rgba(255, 220, 0)
            print(20, 260 + i * 20 - 20, ">")
        end
        print(40, 260 + i * 20 - 20, items[i])
        ioports.gpu.multiply = 0xFFFFFFFF
    end
end
```

</details>

Comportamiento esperado: con un mando (o el teclado del emulador haciendo de mando) el primer panel
está activo y los otros tres dicen "not connected". Mantén A y verás su contador subir en cada
fotograma; suéltalo y salta a un número negativo que se hace cada vez más negativo. La fila de
cuadrados refleja el estado de los botones. Si conectas un segundo mando, su panel cobra vida de
forma independiente.

La línea de `ioports.gpu.multiply` del bucle del menú merece una nota: print dibuja con el color de
multiplicación actual, así que teñir la fila seleccionada son dos escrituras alrededor de la
llamada, y el bucle lo vuelve a poner en blanco después de cada opción.

---

← [7. Gráficos](07-graphics.es.md) · [Índice](README.es.md) · [9. Sonido](09-sound.es.md) →
