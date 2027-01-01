[English](12-tutorial-scroller.md) | **Español** | [Français](12-tutorial-scroller.fr.md)

# Tutorial: un shooter de desplazamiento lateral

Este es el tercer juego y el más grande: *Starfall*, un pequeño shooter
horizontal. Una nave vuela sobre un terreno que se desplaza delante de
dos capas de paralaje, y dispara a drones que zigzaguean por el aire y a
tanques que están en el suelo y devuelven el fuego. Tiene una cámara,
mapas de tiles, pools de objetos, música y efectos de sonido, una
pantalla de título, una pausa, dos niveles y una pantalla final, y los
datos de cada nivel se reservan y se liberan con **arenas**.

![La pantalla de título](images/ch12-title.png)

**Es el mismo juego en todas las series.** Los tutoriales del scroller
de este repositorio (aquí, [C++](../v32cxx/15-tutorial-scroller.es.md),
[C](../v32cc/12-tutorial-scroller.es.md) y
[ensamblador](../v32as/13-tutorial-scroller.es.md)) están escritos en el
estilo que sugiere cada lenguaje, pero construyen un único juego, y
[starfall.md](../starfall.es.md) es el acuerdo que todos deben cumplir: las
pantallas, las velocidades, los puntos de vida, las cajas de colisión,
los tamaños de los pools, las dos tablas de oleadas, los volúmenes de
sonido. Cuando este capítulo dice "la especificación", se refiere a esa
página. Los gráficos y los sonidos son *los mismos archivos* que en la
versión de C++: `make_assets.py` es aquí el de C++ con los generadores
para Lua, y los archivos PNG y WAV que escribe son idénticos byte a byte
a los de C++ (comprobado con `cmp`).

Lo propio de v32lua es el *cómo*: la nave y las pantallas son variables
y funciones normales, los enemigos viven en **pools de registros
reservados una sola vez**, los mapas de tiles son archivos CSV con
`--#tilemap`, y el programa se escribe con `main()` para que los datos
de un nivel puedan vivir en variables locales y en una **arena**. El
juego terminado es
[`examples/scroller/scroller.lua`](examples/scroller/scroller.lua); cada
paso de abajo es un programa completo en
[`examples/scroller/steps/`](examples/scroller/steps/). Lee antes
[Pong](10-tutorial-pong.es.md) y [Snake](11-tutorial-snake.es.md); la cuestión
de las reservas de memoria del
[paso 7 de Snake](11-tutorial-snake.es.md#paso-7-puntuación-velocidad-y-la-cuestión-de-las-reservas-de-memoria)
es la que este capítulo responde.

> [!NOTE]
> Todo lo que sigue se compiló con v32lua `20270101-release` (cada paso y el
> juego terminado compilan sin avisos, también con `--gc-check`) y se
> ejecutó en v32sim `20270101-release` con entrada programada: las
> capturas y las mediciones salen de esas ejecuciones. El sonido no se
> escuchó; lo que se dice de él sale del código y de la actividad de la
> SPU que cuenta v32sim.

## Contenido

- [El plan](#el-plan)
- [Paso 1: dos texturas, y regiones a partir de una tabla](#paso-1-dos-texturas-y-regiones-a-partir-de-una-tabla)
- [Paso 2: una cámara y capas de paralaje](#paso-2-una-cámara-y-capas-de-paralaje)
- [Paso 3: terreno a partir de mapas de tiles](#paso-3-terreno-a-partir-de-mapas-de-tiles)
- [Paso 4: la nave](#paso-4-la-nave)
- [Paso 5: disparos, y por qué viven en un pool](#paso-5-disparos-y-por-qué-viven-en-un-pool)
- [Paso 6: drones, oleadas y colisiones](#paso-6-drones-oleadas-y-colisiones)
- [Paso 7: tanques, y por qué su y sale del mapa](#paso-7-tanques-y-por-qué-su-y-sale-del-mapa)
- [Paso 8: efectos de sonido y música](#paso-8-efectos-de-sonido-y-música)
- [Paso 9: pantallas, niveles y un montón que puedes reiniciar](#paso-9-pantallas-niveles-y-un-montón-que-puedes-reiniciar)
- [Comprobarlo frente a la especificación](#comprobarlo-frente-a-la-especificación)
- [El listado completo](#el-listado-completo)
- [Compílalo](#compílalo)
- [Ideas para ampliarlo](#ideas-para-ampliarlo)

## El plan

**Coordenadas.** El mapa tiene 100 columnas de 40 píxeles, 4.000 píxeles
de ancho y 360 de alto; la pantalla muestra 640 de ellos. Todo lo que
existe tiene una posición en el **mundo**. La **cámara** es la x del
mundo del borde izquierdo de la pantalla, y crece en cada fotograma
según la velocidad de desplazamiento del nivel (1,5 en el nivel 1, 2,0
en el nivel 2) hasta llegar a `END_X = 4000 - 640 = 3360`:

```text
 world x:   0                                  camera      camera+640      4000
            |--------------------------------[=== screen ===]-----------------|
            screen_x = world_x - camera
```

Solo el *dibujo* convierte, con una resta. La nave también vive en
coordenadas del mundo: en cada fotograma suma la velocidad de la cámara
a su propio movimiento, así que viaja con ella, y el jugador la mueve
*por encima* del desplazamiento. No hay desplazamiento vertical, así
que una y del mundo es una y de pantalla. Las posiciones de las cosas
son sus **centros**, y el punto de anclaje de cada sprite es su centro,
así que `spr(region, x, y)` pone el centro de la imagen en `(x, y)`.

**Archivos.**

| Archivo | Qué es |
|---|---|
| `assets/sheet.png` | 256 x 256: tiles de terreno, nave, dron, tanque, disparos, fotogramas de explosión, icono de vida |
| `assets/backdrop.png` | 640 x 500: las estrellas y las montañas |
| `assets/layout.lua` | *generado*: los números de región (`REG_SHIP`, ...) y los rectángulos de las regiones |
| `assets/terrain1.csv`, `terrain2.csv` | *generados*: los dos mapas de tiles, 9 filas de 100 id de tile |
| `assets/theme.wav`, `shoot.wav`, `boom.wav`, `hurt.wav`, `clear.wav` | el sonido |
| `make_assets.py` | regenera todo lo anterior (solo la biblioteca estándar de Python 3) |
| `scroller.lua` | el juego |
| `steps/src/scroller.lua`, `steps/make_steps.py`, `steps/step1` ... `step8` | los pasos (mira [Compílalo](#compílalo)) |

**La forma del programa.** Tres pantallas, cada una una función con su
propio bucle de fotogramas que devuelve la siguiente, y un nivel dentro
de la pantalla de juego que es una breve secuencia de fases:

```mermaid
stateDiagram-v2
    [*] --> Title
    Title --> Play: START o A
    Play --> Play: nivel 1 superado, empieza el nivel 2
    Play --> End: nivel 2 superado (YOU WIN), o última vida perdida (GAME OVER)
    End --> Title: START
```

```mermaid
stateDiagram-v2
    [*] --> Playing
    Playing --> Cleared: la cámara llega al final del mapa
    Playing --> Lost: se pierde la última vida
    Cleared --> [*]: tras 180 fotogramas
    Lost --> [*]: tras 150 fotogramas
```

y un fotograma de un nivel es siempre la misma secuencia (el "orden de
juego" de la especificación): leer el mando; si se pulsó START, alternar
la pausa; mover la cámara; lanzar las oleadas que tocan; actualizar la
nave, los tanques, los drones, los disparos, los disparos enemigos y las
explosiones; comprobar colisiones; borrar la pantalla y dibujar de atrás
hacia delante.

**Registros, no arrays paralelos.** Snake y la primera versión de este
capítulo guardaban cada campo de un pool en un array propio (`b_x`,
`b_y`, ...). Aquí cada pool es un array de tablas pequeñas, una por
ranura: `drones[i].x`. Se lee mucho mejor, y no cuesta nada extra en
tiempo de ejecución: leer un campo como `d.x` se compila a una búsqueda
en la tabla hash expandida en línea de unas veinte instrucciones, más o
menos lo que cuesta un índice de array `t[i]`. Lo que importa es que las
tablas se crean **una vez**, en `init()`, y a partir de ahí solo se
escriben en ellas números y booleanos.

## Paso 1: dos texturas, y regiones a partir de una tabla

Dos archivos PNG, dos indicaciones `--#texture` (y, a partir del
siguiente paso, más indicaciones para lo que necesita el programa):

```lua
--#title "Starfall"
--#version "1.0"
--#texture SHEET    "../../assets/sheet.png"
--#texture BACKDROP "../../assets/backdrop.png"
--#include "../../assets/layout.lua"
```

`SHEET` se convierte en la textura 0 y `BACKDROP` en la textura 1. **Los
números de región pertenecen a una textura**: la región 1 de `SHEET` es
el tile de hierba, la región 1 de `BACKDROP` es el campo de estrellas.
`ioports.gpu.texture` selecciona la textura a la que se refieren las
definiciones de regiones *y* las llamadas a `spr()`.

Los rectángulos de las regiones los genera `make_assets.py` junto a las
imágenes, en `assets/layout.lua`, que el programa incorpora con
`--#include` (mira el [capítulo 15](15-libraries-and-structure.es.md)). Las
imágenes y los números no pueden desincronizarse:

```lua
REG_GRASS = 1
REG_DIRT = 2
REG_ROCK = 3
REG_SHIP = 4          -- primero de 3 fotogramas
REG_DRONE = 7         -- primero de 2 fotogramas
REG_TANK = 9          -- primero de 2 fotogramas
REG_SHOT = 11
REG_ENEMY_SHOT = 12
REG_BOOM = 13         -- primero de 5 fotogramas
REG_LIFE = 18

REG_STARS = 1
REG_MOUNTAINS = 2
```

```lua
-- SHEET_REGIONS: grupos de siete números: región, x, y, ancho, alto, x del punto de anclaje, y del punto de anclaje
-- (el punto de anclaje es relativo a la esquina superior izquierda de la región)
SHEET_REGIONS = {
     1,   0,   0,  40,  40,  0,  0,   -- Hierba
     2,  40,   0,  40,  40,  0,  0,   -- Tierra
     3,  80,   0,  40,  40,  0,  0,   -- Roca
    ...
}
```

Cada grupo de siete números es una región: número, x, y, ancho, alto y
el **punto de anclaje**, relativo a la esquina de la región. Los tiles
de terreno tienen su punto de anclaje en la esquina superior izquierda
(así un tile se dibuja *desde* su esquina) y cada sprite lo tiene en el
centro. Una función recorre una tabla:

```lua
-- Define regiones de la GPU de la textura seleccionada a partir de una lista
-- de grupos de siete números: id, x, y, ancho, alto, x e y del punto de anclaje.
function define_regions(list)
    for i = 1, #list, 7 do
        local x = list[i + 1]
        local y = list[i + 2]
        ioports.gpu.region = list[i]
        ioports.gpu.minX = x
        ioports.gpu.minY = y
        ioports.gpu.maxX = x + list[i + 3] - 1
        ioports.gpu.maxY = y + list[i + 4] - 1
        ioports.gpu.hotX = x + list[i + 5]      -- un punto de la textura
        ioports.gpu.hotY = y + list[i + 6]
    end
end
```

La GPU quiere el punto de anclaje como un punto *de la textura*, no
relativo a la región, así que el bucle suma `x` e `y`. (Escribir `minX`
también pone el punto de anclaje en ese mismo punto; el punto de anclaje
se escribe después, así que es el que manda).

```lua
function init()
    ioports.gpu.texture = SHEET
    define_regions(SHEET_REGIONS)
    ioports.gpu.texture = BACKDROP
    define_regions(BACKDROP_REGIONS)
end
```

`init()` se ejecuta una vez, antes del primer fotograma. El programa del
paso 1 es eso más un `game_loop()` que dibuja unos cuantos sprites:

```lua
function game_loop()
    ioports.gpu.clear(0xFF000000)
    ioports.gpu.texture = BACKDROP
    spr(REG_STARS, 0, 0)
    spr(REG_MOUNTAINS, 0, 220)
    ioports.gpu.texture = SHEET
    spr(REG_SHIP, 100, 150)
    spr(REG_DRONE, 400, 120)
    spr(REG_TANK, 480, 200)
    spr(REG_SHOT, 200, 160)
end
```

> [!NOTE]
> `spr(region, x, y)` pone el **punto de anclaje** de la región en
> `(x, y)`, no su esquina superior izquierda (el texto de la API lo dice
> desde v32lua `20261203-dev`; antes decía "esquina superior
> izquierda"). Con puntos de anclaje en la esquina superior izquierda (la
> forma antigua, y los tiles de terreno) ambos coinciden; con puntos
> centrados, no.

**Ahora deberías ver** un cielo estrellado con una luna morada, montañas
en la parte inferior y, quietos en el aire, una nave, un tanque, un dron
y un disparo.

## Paso 2: una cámara y capas de paralaje

El paralaje es la ilusión de profundidad que se obtiene cuando las cosas
lejanas se mueven más despacio que las cercanas. Las estrellas se mueven
a **0,1** de la velocidad de la cámara y las montañas a **0,35**; el
suelo y todo lo que hay en él se mueve con la propia cámara.

Cada capa es una imagen de 640 píxeles que se repite. Con
`offset = floor(camera * factor) % 640` se dibuja en `-offset` y, cuando
eso deja un hueco a la derecha (`offset > 0`), otra vez en
`640 - offset`; el par siempre cubre la pantalla, y cuando el
desplazamiento pasa de 639 a 0 la imagen es la misma, así que el ciclo
es invisible. (Por eso `make_assets.py` hace que ambas capas encajen
como mosaico: las montañas son ondas senoidales con un número entero de
ciclos en 640 píxeles).

```lua
-- Una capa de paralaje: 640 píxeles de ancho, así que se dibuja en -offset y,
-- cuando eso deja un hueco a la derecha, una segunda vez tras la primera.
function draw_layer(region, top, cam, factor)
    local offset = math.floor(cam * factor) % SCREEN_W
    spr(region, -offset, top)
    if offset > 0 then spr(region, SCREEN_W - offset, top) end
end

function draw_backdrop(cam)
    ioports.gpu.texture = BACKDROP
    draw_layer(REG_STARS, 0, cam, 0.1)
    draw_layer(REG_MOUNTAINS, 220, cam, 0.35)
end
```

`math.floor` mantiene el desplazamiento en un número entero de píxeles,
para que las capas no titilen, y `draw_backdrop` deja `BACKDROP`
seleccionada: cada dibujo que necesita otra textura la selecciona antes.
El fotograma se divide en dos, como en la especificación: `update_level`
mueve las cosas y `draw_level` las dibuja.

```lua
function update_level()
    camera = camera + scroll
end

-- Las capas de atrás hacia delante, luego las cosas, luego el HUD.
function draw_level()
    draw_backdrop(camera)
end
```

```lua
function game_loop()
    update_level()
    ioports.gpu.clear(0xFF000000)
    draw_level()
end
```

> [!TIP]
> El tiempo de GPU es limitado: aproximadamente nueve pantallas de
> píxeles por fotograma (mira la
> [referencia rápida del sistema](../asmref.es.md#referencia-rápida-del-sistema)),
> y la GPU cobra el tamaño completo de una región aunque parte de ella
> quede fuera de la pantalla. Las estrellas miden 640 x 360 y las
> montañas 640 x 140, así que un fotograma en el que ambas se dibujan dos
> veces cuesta como mucho (230.400 + 89.600) x 2 = 640.000 píxeles,
> alrededor del 31 % del presupuesto. Es una parte grande para un fondo:
> mira las mediciones en [Comprobarlo frente a la especificación](#comprobarlo-frente-a-la-especificación).

**Ahora deberías ver** las estrellas desplazándose despacio y las
montañas más rápido, detrás de una nave que no se mueve.

## Paso 3: terreno a partir de mapas de tiles

El suelo y el techo de la cueva están hechos de tiles de 40 x 40
píxeles. Un **mapa de tiles** es una cuadrícula de números, uno por
celda. v32lua incrusta uno a partir de un archivo CSV con una
indicación, y Starfall tiene dos, uno por nivel:

```lua
--#tilemap TERRAIN1 "../../assets/terrain1.csv"
--#tilemap TERRAIN2 "../../assets/terrain2.csv"
```

El formato es texto plano: una fila por línea, números separados por
comas, todas las filas de la misma longitud (un mapa irregular es un
error de compilación). Estas son las 14 primeras columnas de las 9 filas
del primer mapa:

```text
0,0,0,0,0,0,0,0,0,0,0,0,0,0
0,0,0,0,0,0,0,0,0,0,0,0,0,0
0,0,0,0,0,0,0,0,0,0,0,0,0,0
0,0,0,0,0,0,0,0,0,0,0,0,0,0
0,0,0,0,0,0,0,0,0,0,0,0,0,0
0,0,0,0,0,0,0,0,0,0,0,0,0,0
0,0,0,0,0,0,0,0,0,0,0,0,1,0
0,0,0,0,0,0,0,0,0,0,1,1,2,1
1,1,1,1,1,1,1,1,1,1,2,2,2,2
```

Un número de tile es lo que tú decidas. `tilemap.render` lo toma como un
**número de región de la GPU**, así que eso es lo que elegimos: **1
hierba, 2 tierra, 3 roca** y 0 para "aquí no hay nada", los mismos
números que las regiones de `sheet.png`. (`make_assets.py` los escribe a
partir del mismo recorrido aleatorio que genera los mapas de C++: los
archivos CSV y los `terrain1.hpp`, `terrain2.hpp` de C++ describen los
mismos dos mapas). El mapa forma parte del programa, no del cartucho: no
hay entrada en el XML ni paso de conversión.

**`TERRAIN1` es un nombre que conoce el compilador, no una variable.**
No puedes guardarlo en una variable ni pasarlo a una función, así que
con dos mapas cada acceso tiene que *nombrar* el mapa al que se refiere.
Todos esos accesos están en una pequeña función que mira el número de
nivel:

```lua
-- El tile en una columna y fila del mapa del nivel actual: un número de
-- región (1 hierba, 2 tierra, 3 roca), 0 si está vacío, nil fuera del mapa.
function tile_at(col, row)
    if level_no == 1 then
        return tilemap.get(TERRAIN1, col, row)
    end
    return tilemap.get(TERRAIN2, col, row)
end

-- ¿Está el punto del mundo (x, y) dentro de un tile sólido?
function solid(x, y)
    local t = tile_at(math.floor(x / TILE), math.floor(y / TILE))
    return t ~= nil and t ~= 0
end
```

`tilemap.get(MAP, column, row)` devuelve el tile de esa posición, o
`nil` fuera del mapa; un tile es sólido cuando no es ni `nil` ni 0. Eso
es todo lo que es una colisión con el terreno: dividir la posición en
píxeles entre el tamaño del tile y preguntar qué hay en esa celda. La
API no tiene funciones de colisión más allá de `get`.

Dibujar es una llamada por fotograma:

```lua
-- Solo las columnas visibles: 17 cuando la cámara está a mitad de un
-- tile, menos al final del mapa (mira el capítulo).
function draw_ground()
    ioports.gpu.texture = SHEET
    local cam = math.floor(camera)
    local first = cam // TILE
    local count = math.min(17, MAP_COLS - first)
    if level_no == 1 then
        tilemap.render(TERRAIN1, first, 0, count, MAP_ROWS,
                       -(cam % TILE), 0, TILE, TILE, 0)
    else
        tilemap.render(TERRAIN2, first, 0, count, MAP_ROWS,
                       -(cam % TILE), 0, TILE, TILE, 0)
    end
end
```

`tilemap.render(MAP, sx, sy, w, h, x, y, tile_w, tile_h [, skip])`
dibuja un bloque de `w` por `h` celdas que empieza en la celda
`(sx, sy)`, en el píxel `(x, y)`.

* `sx` es `first`, la columna del borde izquierdo de la pantalla, y `w`
  son 17 columnas: 16 llenan la pantalla, y cuando la cámara está a
  mitad de un tile, una más llena el hueco de la derecha.
* `x` es `-(cam % TILE)`: los píxeles sobrantes desplazan todo el bloque
  a la izquierda, así que el desplazamiento es suave al píxel aunque la
  propia API se mueva en celdas enteras. La cámara se redondea antes
  hacia abajo (`math.floor`) para que los tiles caigan en píxeles
  enteros.
* `skip` es 0, así que las celdas vacías no dibujan nada.

> [!WARNING]
> `render` limita `sx` para que `sx + w` nunca pase del borde derecho del
> mapa. Al final del mapa (`camera = 3360`, `first = 84`) no cabrían 17
> columnas, y el límite desplazaría todo un tile sin avisar. Por eso el
> ancho es `math.min(17, MAP_COLS - first)`: 16 en ese punto.

El nivel también tiene un final: `update_level` detiene la cámara en
`END_X` (3360). En el paso 6 ese momento se convierte en "nivel
superado".

```lua
function update_level()
    if camera < END_X then
        camera = camera + scroll
    else
        camera = END_X
    end
end
```

**Ahora deberías ver** suelo con hierba encima avanzando por la parte
inferior y techos de roca en algunos tramos, delante de las capas,
desplazándose hasta el final del mapa y deteniéndose allí.

## Paso 4: la nave

Una nave que diriges, que viaja con la cámara, que no puede salir de la
pantalla y a la que el suelo daña.

El mando se lee **una vez por fotograma**, en variables, con una sola
función: todas las pantallas la usan, y `btnp` (la comprobación de "se
ha pulsado en este fotograma") solo funciona si se llama en cada
fotograma, porque recuerda el estado anterior del botón entre llamadas.

```lua
-- El mando, una vez por fotograma: qué está pulsado y qué se ha pulsado en este fotograma.
function read_pad()
    pad_dx = 0
    pad_dy = 0
    if btn(1, 0) then pad_dx = pad_dx + 1 end
    if btn(0, 0) then pad_dx = pad_dx - 1 end
    if btn(3, 0) then pad_dy = pad_dy + 1 end
    if btn(2, 0) then pad_dy = pad_dy - 1 end
    pad_fire    = btn(5, 0)
    pad_a_press = btnp(5, 0)
    pad_start   = btnp(4, 0)
end
```

`btn(id, 0)` es "mantenido" (0 izquierda, 1 derecha, 2 arriba, 3 abajo,
4 START, 5 A, mira el [capítulo 8](08-input.es.md)); `pad_dx` y `pad_dy`
valen -1, 0 o 1.

```lua
-- Pone la nave en su posición inicial, protegida durante dos segundos.
function spawn_ship()
    ship_x = camera + 100
    ship_y = 180
    ship_alive = true
    ship_cool = 0
    ship_prot = 120
end

function update_ship()
    -- la nave viaja con la cámara y se mueve por encima de ella
    ship_x = ship_x + scroll + pad_dx * 3
    ship_y = ship_y + pad_dy * 3
    ship_x = math.max(camera + 24, math.min(camera + SCREEN_W - 24, ship_x))
    ship_y = math.max(20, math.min(340, ship_y))

    ship_anim = ship_anim + 1
    if ship_anim >= 12 then ship_anim = 0 end

    if ship_prot > 0 then ship_prot = ship_prot - 1 end
end
```

* **La nave viaja con la cámara**: `x` crece en `scroll` más el
  movimiento del jugador (3 píxeles por fotograma), y se limita a
  `[camera + 24, camera + 616]` y `[20, 340]`: el habitual
  `math.max(low, math.min(high, v))`.
* **Protección.** Una nave nueva o reaparecida está protegida durante
  120 fotogramas, y el contador se decrementa primero, así que la nave
  solo se muestra mientras `(ship_prot // 4) % 2 == 0`: parpadea, cuatro
  fotogramas visible y cuatro no, y siempre se muestra cuando el
  contador llega a 0.
* **La animación** consiste en "elegir otra región cada pocos
  fotogramas": los tres fotogramas de la llama son las regiones 4, 5 y
  6, `ship_anim` cuenta de 0 a 11 y `ship_anim // 4` es el fotograma
  (`//` es la división entera hacia abajo).

```lua
function draw_ship()
    if not ship_alive then return end
    -- mientras está protegida parpadea: visible 4 fotogramas, oculta 4
    if ship_prot == 0 or (ship_prot // 4) % 2 == 0 then
        spr(REG_SHIP + ship_anim // 4, ship_x - camera, ship_y)
    end
end
```

**La colisión con el terreno usa cinco puntos, no una caja.** La nave
recibe daño cuando cualquiera de los puntos `(x+18, y)` (el morro),
`(x-18, y-8)`, `(x-18, y+8)` (la cola), `(x, y+11)` y `(x, y-11)` está
dentro de un tile sólido; en un shooter una forma tolerante parece más
justa que una caja que roza con una esquina. Contra los enemigos sí usa
una caja, de 18 por 9 píxeles a cada lado del centro.

```lua
-- ¿Está alguno de los cinco puntos alrededor de la nave dentro del suelo?
function ship_in_terrain()
    return solid(ship_x + 18, ship_y)
        or solid(ship_x - 18, ship_y - 8)
        or solid(ship_x - 18, ship_y + 8)
        or solid(ship_x, ship_y + 11)
        or solid(ship_x, ship_y - 11)
end

function ship_hit()
    if not ship_alive or ship_prot > 0 then return end
    lives = lives - 1
    if lives <= 0 then
        ship_alive = false
        return
    end
    spawn_ship()                               -- de vuelta al inicio, protegida
end

function collide()
    if ship_alive and ship_in_terrain() then ship_hit() end
end
```

Recibir un impacto cuesta una vida y devuelve la nave a su inicio,
protegida. (Las explosiones, el sonido y el final de la partida se
añaden en pasos posteriores; todavía nada muestra las vidas).

**Ahora deberías ver** tu nave animada volando sobre la escena que se
desplaza. Choca contra el suelo y vuelve de un salto al inicio,
parpadeando.

## Paso 5: disparos, y por qué viven en un pool

La nave dispara mientras A está pulsado, como mucho una vez cada 7
fotogramas. Cada disparo necesita una posición y un indicador de "en
uso". La primera idea es crear una tabla por disparo y desecharla
cuando sale de la pantalla. **No lo hagas.** En el modo por defecto no
hay recolector de basura (mira el
[paso 7 de Snake](11-tutorial-snake.es.md#paso-7-puntuación-velocidad-y-la-cuestión-de-las-reservas-de-memoria)):
cada tabla desechada se pierde para siempre, y un shooter crea cientos
de disparos por minuto.

La respuesta es un **pool de objetos**: crea un número fijo de registros
una vez, al arrancar, y reutilízalos. "Disparar" es encontrar un
registro cuyo `on` sea false y rellenarlo; "destruir" es poner `on` a
false. Mientras el juego se ejecuta no se crea ni se desecha nada.

```lua
-- los pools: arrays de registros, reservados una vez en init()
shots  = {}
```

```lua
function make_pools()
    for i = 1, SHOT_COUNT do
        shots[i] = { on = false, x = 0, y = 0 }
    end
end
```

```lua
-- El primer registro libre de un pool, o nil si está lleno.
function acquire(pool)
    for i = 1, #pool do
        local e = pool[i]
        if not e.on then return e end
    end
    return nil
end

function fire_shot(x, y)
    local s = acquire(shots)
    if s == nil then return end                -- no hay ranura libre: no hay disparo
    s.on = true
    s.x = x
    s.y = y
end
```

y en `update_ship`, después del movimiento:

```lua
    if ship_cool > 0 then ship_cool = ship_cool - 1 end
    if pad_fire and ship_cool == 0 then
        fire_shot(ship_x + 24, ship_y)
        ship_cool = 7
    end
```

```lua
function update_shots()
    for i = 1, SHOT_COUNT do
        local s = shots[i]
        if s.on then
            s.x = s.x + 7 + scroll             -- más rápido que la cámara
            if s.x > camera + SCREEN_W + 20 or solid(s.x, s.y) then
                s.on = false
            end
        end
    end
end
```

* **Un disparo avanza `7 + scroll`** píxeles por fotograma, así que deja
  atrás la pantalla, y muere cuando pasa el borde derecho
  (`camera + 640 + 20`) o cuando su centro está en un tile sólido.
* **¿Por qué 24 ranuras?** Un disparo cruza la pantalla en unos 80
  fotogramas y se dispara uno cada 7, así que hay unos 12 vivos a la
  vez; 24 deja margen, y si el pool *está* lleno, simplemente no se
  dispara, lo que es un límite inofensivo a la cadencia de fuego. (La
  especificación fija el número en 24).
* Los disparos viven en coordenadas del **mundo**, así que se quedan
  donde se dispararon mientras la cámara se mueve. El dibujo recorre el
  pool y convierte, y ni siquiera pide a la GPU lo que está fuera de la
  pantalla:

```lua
-- ¿Está en pantalla algo centrado en la x del mundo, con "half" píxeles
-- de ancho a cada lado?
function sees(x, half)
    return x + half > camera and x - half < camera + SCREEN_W
end

function draw_shots()
    for i = 1, SHOT_COUNT do
        local s = shots[i]
        if s.on and sees(s.x, 10) then spr(REG_SHOT, s.x - camera, s.y) end
    end
end
```

**Ahora deberías ver** un chorro de disparos amarillos saliendo de la
nave mientras A está pulsado, y desapareciendo en el borde derecho o al
chocar con el suelo.

## Paso 6: drones, oleadas y colisiones

El **dron** tiene 2 puntos de vida, vale 100 puntos y vuela hacia la
izquierda a 1,2 píxeles por fotograma mientras zigzaguea arriba y abajo
siguiendo una curva senoidal:

```lua
function update_drones()
    for i = 1, DRONE_COUNT do
        local d = drones[i]
        if d.on then
            if d.flash > 0 then d.flash = d.flash - 1 end
            d.phase = d.phase + 0.07
            d.x = d.x - 1.2
            d.y = d.base_y + 32 * math.sin(d.phase)
            d.anim = d.anim + 1
            if d.anim >= 24 then d.anim = 0 end
            if d.x < camera - 40 then d.on = false end
        end
    end
end
```

Su altura es la línea base `base_y` más `32 * sin(phase)`, y `phase`
crece 0,07 por fotograma (una onda de unos 90 fotogramas). Empieza en
`x * 0.02`, así que los drones lanzados en fila, a pocos píxeles unos de
otros, van desfasados entre sí. Un dron que ha pasado el borde izquierdo
libera su ranura.

```lua
function spawn_drone(x, y)
    local d = acquire(drones)
    if d == nil then return false end
    d.on = true
    d.x = x
    d.y = y
    d.base_y = y
    d.phase = x * 0.02                         -- los vecinos van desfasados
    d.hp = 2
    d.flash = 0
    return true
end
```

### Oleadas: los niveles son datos

*¿Cuándo* aparece cada enemigo? Una **oleada** es
`(x, kind, count, y, gap)`: cuando el borde derecho de la pantalla más
60 píxeles llega a la `x` del mundo, se lanzan `count` enemigos de ese
tipo, el primero en `x` y los demás `gap` píxeles más a la derecha,
todos a la altura `y`. Las oleadas de un nivel son una lista ordenada
por `x`:

```lua
-- Una oleada: "cuando el borde derecho de la pantalla (más 60) llegue a x,
-- lanza count enemigos de este tipo, el primero en x y los demás gap píxeles
-- más a la derecha, a la altura y".  Un tanque ignora y: está en el suelo.
function wave(x, kind, count, y, gap)
    return { x = x, kind = kind, count = count, y = y, gap = gap }
end

-- Las oleadas del nivel 1, ordenadas por x.  La tabla y todos sus
-- registros se crean cuando se llama a esta función.
function level1_waves()
    return {
        wave( 700, KIND_DRONE, 4, 150,  50),
        wave(1000, KIND_DRONE, 3, 120,  60),
        wave(1400, KIND_DRONE, 5, 180,  45),
        wave(1800, KIND_DRONE, 4, 130,  55),
        wave(2050, KIND_DRONE, 4, 200,  55),
        wave(2600, KIND_DRONE, 6, 150,  40),
        wave(3050, KIND_DRONE, 5, 120,  45),
        wave(3200, KIND_DRONE, 5, 200,  45),
    }
end
```

(El paso 6 solo tiene las oleadas de drones; las de tanques llegan con
los tanques). Consumir la lista necesita un número, `next_wave`, la
siguiente oleada aún no lanzada. Como la lista está ordenada, solo se
examina la siguiente; pueden tocar varias en un mismo fotograma, así
que es un bucle:

```lua
-- Lanza los enemigos de una oleada.  Si un pool está lleno, se omite el resto.
function launch(w)
    for i = 0, w.count - 1 do
        local x = w.x + i * w.gap
        if not spawn_drone(x, w.y) then return end
    end
end

-- Lanza todas las oleadas que tocan: pueden ser varias en un fotograma.
function spawn_waves(waves)
    while next_wave <= #waves
          and camera + SCREEN_W + 60 >= waves[next_wave].x do
        launch(waves[next_wave])
        next_wave = next_wave + 1
    end
end
```

Cuando un pool no tiene ranuras libres, se omite el resto de la oleada.

### Impactos, destellos, explosiones y puntuación

Cada disparo se comprueba contra cada dron: como mucho 24 x 12 = 288
comprobaciones de cajas, cada una unas pocas comparaciones. Dos cajas se
solapan cuando `|dx| < half_w_a + half_w_b` y
`|dy| < half_h_a + half_h_b`:

```lua
-- ¿Se solapan dos cajas, dadas por su centro y sus semitamaños?
function touches(ax, ay, aw, ah, bx, by, bw, bh)
    return math.abs(ax - bx) < aw + bw and math.abs(ay - by) < ah + bh
end

-- Un enemigo recibe daño; con 0 puntos de vida muere y puntúa.
function hit_enemy(e, damage, points)
    e.hp = e.hp - damage
    e.flash = 4
    if e.hp <= 0 then
        e.on = false
        explode(e.x, e.y)
        score = score + points
    end
end

-- Cada disparo contra cada enemigo de un pool (semitamaños hw, hh).  Un
-- disparo alcanza como mucho a un enemigo, y se gasta.
function shots_versus(pool, hw, hh, points)
    for i = 1, SHOT_COUNT do
        local s = shots[i]
        if s.on then
            for j = 1, #pool do
                local e = pool[j]
                if e.on and touches(s.x, s.y, 6, 2, e.x, e.y, hw, hh) then
                    hit_enemy(e, 1, points)
                    s.on = false
                    break
                end
            end
        end
    end
end
```

Un disparo alcanza **como mucho a un** enemigo (el `break`) y se gasta.
El enemigo pierde un punto de vida y destella (`flash = 4`: se dibuja
con un tinte rojo durante cuatro fotogramas); a 0 muere al instante, con
una explosión y su puntuación. La nave contra un enemigo es la misma
comprobación, al revés, y el enemigo recibe 5 de daño, así que siempre
muere:

```lua
-- La nave contra los enemigos de un pool: el primero que toca recibe
-- 5 de daño (así que muere) y la nave recibe un impacto.
function ship_versus(pool, hw, hh, points)
    for j = 1, #pool do
        local e = pool[j]
        if e.on and touches(ship_x, ship_y, 18, 9, e.x, e.y, hw, hh) then
            hit_enemy(e, 5, points)
            ship_hit()
            return
        end
    end
end

function collide()
    if ship_alive and ship_in_terrain() then ship_hit() end
    shots_versus(drones, 13, 12, 100)
    if ship_alive then
        ship_versus(drones, 13, 12, 100)
    end
end
```

Las explosiones son un pool más: 5 fotogramas de 4 ticks cada uno, y
luego la ranura queda libre.

```lua
function explode(x, y)
    local b = acquire(blasts)
    if b ~= nil then
        b.on = true
        b.x = x
        b.y = y
        b.t = 0
    end
end

function update_blasts()
    for i = 1, BLAST_COUNT do
        local b = blasts[i]
        if b.on then
            b.t = b.t + 1
            if b.t >= 20 then b.on = false end
        end
    end
end

function draw_blasts()
    for i = 1, BLAST_COUNT do
        local b = blasts[i]
        if b.on and sees(b.x, 12) then
            spr(REG_BOOM + b.t // 4, b.x - camera, b.y)
        end
    end
end
```

El impacto en la nave hace ahora lo que dice la especificación: una
explosión, una vida menos y, sin vidas, la nave desaparece y el nivel se
**pierde**, lo que pone en marcha un temporizador de 150 fotogramas.
Llegar al final del mapa pone en marcha en su lugar un temporizador de
180 fotogramas (**superado**), y `update_level` cuenta hacia atrás
cualquiera de los dos:

```lua
function ship_hit()
    if not ship_alive or ship_prot > 0 then return end
    explode(ship_x, ship_y)
    lives = lives - 1
    if lives <= 0 then
        ship_alive = false
        phase = PHASE_LOST
        timer = 150
        return
    end
    spawn_ship()                               -- de vuelta al inicio, protegida
end

-- Mueve todo un fotograma.  Las oleadas del nivel llegan como parámetro.
function update_level(waves)
    if phase ~= PHASE_PLAYING and timer > 0 then timer = timer - 1 end
    if camera < END_X then
        camera = camera + scroll
    else
        camera = END_X
        if phase == PHASE_PLAYING then         -- el final del mapa: superado
            phase = PHASE_CLEARED
            timer = 180
        end
    end
    spawn_waves(waves)
    if ship_alive then update_ship() end
    update_drones()
    update_shots()
    update_blasts()
    collide()
end
```

### Dibujar los enemigos, y el HUD

```lua
function draw_drones()
    for i = 1, DRONE_COUNT do
        local d = drones[i]
        if d.on and sees(d.x, 17) then
            local region = REG_DRONE + d.anim // 12
            if d.flash > 0 then
                spr(region, d.x - camera, d.y, nil, nil, nil, 0xFF6060FF)
            else
                spr(region, d.x - camera, d.y)
            end
        end
    end
end
```

El sexto argumento de `spr` es un color de multiplicación, aquí
`0xFF6060FF` en el orden `0xAABBGGRR`: un tinte rojo. Tres cosas que hay
que saber sobre los colores:

* **Escribe siempre un color como literal**, como aquí. Un literal se
  convierte en compilación en la palabra exacta de 32 bits. Un número en
  una variable es un float32, que solo conserva 24 bits, así que
  `0xFF6060FF` guardado en una variable se redondearía a otra cosa.
* **El color de multiplicación es estado de la GPU.** `spr()` lo escribe
  en cada llamada, así que el siguiente `spr()` normal vuelve a la
  normalidad, pero `print()` también se multiplica por él: antes de
  dibujar texto, el HUD escribe `ioports.gpu.multiply =
  0xFFFFFFFF`.
* El enemigo se dibuja con su centro en `(x - camera, y)` y solo cuando
  se puede ver (`sees(x, half + 4)`).

```lua
function draw_hud(name)
    ioports.gpu.multiply = 0xFFFFFFFF
    print(10, 6, "SCORE")
    print(70, 6, string.format("%06d", score)) -- ¡una cadena nueva en cada fotograma!
    ioports.gpu.texture = SHEET
    for i = 0, lives - 1 do
        spr(REG_LIFE, 300 + 26 * i, 16)
    end
    ioports.gpu.multiply = 0xFFFFFFFF
    print(SCREEN_W - 10 - #name * 10, 6, name)
end
```

El HUD es texto blanco a escala 1: `SCORE`, la puntuación como seis
dígitos rellenos con ceros (`string.format("%06d", score)`), una navecita
por cada vida restante y el nombre del nivel alineado a la derecha en
x = 630.

Fíjate en el comentario de la línea de `string.format`. Construye una
**cadena nueva en cada fotograma**: siete palabras de montón (seis
dígitos y un terminador, según la regla del
[capítulo 13](13-memory-and-arenas.es.md#qué-reserva-memoria-y-qué-no))
que nada libera en el modo por defecto. A 60 fotogramas por segundo son
unas 420 palabras por segundo, que un montón de 4 millones de palabras
aguanta durante horas, pero es una fuga, y el paso 9 la cura con una
arena por fotograma en lugar de con una caché.

**Ahora deberías ver** drones entrando por la derecha en filas y
zigzagueando, destellando en rojo al recibir un impacto, explotando al
morir; la puntuación subiendo y las navecitas mostrando tus vidas.

![Nivel 1: drones, el HUD y el terreno](images/ch12-sector1.png)

## Paso 7: tanques, y por qué su y sale del mapa

El **tanque** tiene 5 puntos de vida, vale 250, es más grande y se mueve
hacia la izquierda a solo 0,4 píxeles por fotograma. La tabla de oleadas
tiene una `y` para cada oleada, pero para un tanque ese número se
**ignora**: un tanque no está *a* una altura, está en el suelo, allí
donde esté el suelo.

El suelo no es plano. Los mapas son columnas de hierba sobre tierra, de
uno a tres tiles de grosor, así que la parte superior del suelo en una
columna está en y = 320, 280 o 240. Un tanque que tomara su altura de la
tabla de oleadas flotaría en el aire sobre algunas columnas y se
hundiría en la tierra en otras; uno que conservara la altura con la que
empezó haría ambas cosas mientras avanza. La altura tiene que salir
**del mapa, en cada fotograma**:

```lua
-- La y de la parte superior del suelo en una columna: el primer tile de
-- hierba desde arriba, o el fondo del mapa si la columna no tiene hierba.
function ground_top(col)
    for row = 0, MAP_ROWS - 1 do
        if tile_at(col, row) == REG_GRASS then
            return row * TILE
        end
    end
    return MAP_ROWS * TILE
end
```

`ground_top(col)` recorre la columna hacia abajo con `tilemap.get`
buscando el primer tile de **hierba** (id 1) y devuelve su borde
superior. Buscar hierba y no "el primer tile que no esté vacío" es
deliberado: la roca del techo de la cueva también es un tile, y no debe
contar como suelo. Si una columna no tiene hierba, la respuesta es el
fondo del mapa, 360.

```text
          tank.x -> column 3         column 4         column 5
 y=240                                                 ########
 y=280                      ########  ########  ...    ########
 y=320   ########   ...     ########  ########         ########
                          tank center y = ground_top(col) - 15
```

El centro de un tanque está 15 píxeles por encima del suelo (la mitad de
su altura), y la columna es aquella sobre la que está su centro
(`math.floor(x / 40)`), así que cuando su centro pasa de una columna a la
siguiente en un escalón del terreno, el tanque sube o baja la altura del
escalón en un solo fotograma: *sigue* el suelo en escalones de 40
píxeles, sin suavizado, y lo mismo hacen todas las versiones de este
juego.

```lua
function spawn_tank(x)
    local t = acquire(tanks)
    if t == nil then return false end
    t.on = true
    t.x = x
    t.y = 0                                    -- la primera actualización la fija
    t.hp = 5
    t.flash = 0
    t.reload = 60
    return true
end

function update_tanks()
    for i = 1, TANK_COUNT do
        local t = tanks[i]
        if t.on then
            if t.flash > 0 then t.flash = t.flash - 1 end
            t.x = t.x - 0.4
            -- la y de un tanque sale del mapa, en cada fotograma
            t.y = ground_top(math.floor(t.x / TILE)) - 15
            t.anim = t.anim + 1
            if t.anim >= 20 then t.anim = 0 end
            if t.reload > 0 then t.reload = t.reload - 1 end
            if t.reload == 0 and ship_alive and t.x - ship_x > 100
               and t.x > camera and t.x < camera + SCREEN_W then
                -- apuntar: un vector hacia la nave, con 2,5 píxeles de longitud
                local dx = ship_x - t.x
                local dy = ship_y - t.y
                local len = math.sqrt(dx * dx + dy * dy)
                enemy_fire(t.x, t.y - 14, dx / len * 2.5, dy / len * 2.5)
                t.reload = 100
            end
            if t.x < camera - 60 then t.on = false end
        end
    end
end
```

### El tanque devuelve el fuego

`reload` empieza en 60 y cuenta hacia atrás hasta 0. Al llegar a 0, si
la nave está viva, el tanque está **más de 100 píxeles por delante de la
nave** (`t.x - ship_x > 100`) y en pantalla, dispara un **disparo
enemigo** y la recarga pasa a 100. El disparo apunta a la nave en el
momento de disparar: toma el vector del tanque a la nave, hazlo de
longitud 1, y luego de longitud 2,5:

```text
 tank (1000, 300), ship (800, 180):  dx = -200, dy = -120
 len = sqrt(dx*dx + dy*dy) = sqrt(54400) = 233.2
 velocity = (dx / len * 2.5, dy / len * 2.5) = (-2.14, -1.29)       its length is 2.5
```

Dividir entre `len` es la **normalización**; sin ella el disparo sería
más rápido cuanto más lejos estuviera la nave. `math.sqrt` es una
función intrínseca. (Un tanque a más de 100 píxeles de la nave nunca
tiene un `len` cero). La dirección se mide desde el centro del tanque, y
el disparo aparece 14 píxeles por encima (`t.y - 14`), en el cañón.

Los disparos enemigos son un pool de 12, se mueven en píxeles del
*mundo* (así que en pantalla la cámara los ralentiza) y mueren cuando
salen de la pantalla, pasan por encima de 0 o por debajo de 360, o
entran en un tile sólido:

```lua
-- Un disparo de un tanque, que vuela desde (x, y) con velocidad (vx, vy).
function enemy_fire(x, y, vx, vy)
    local s = acquire(eshots)
    if s == nil then return end
    s.on = true
    s.x = x
    s.y = y
    s.vx = vx
    s.vy = vy
end

function update_eshots()
    for i = 1, ESHOT_COUNT do
        local s = eshots[i]
        if s.on then
            s.x = s.x + s.vx
            s.y = s.y + s.vy
            if not sees(s.x, 8) or s.y < 0 or s.y > SCREEN_H
               or solid(s.x, s.y) then
                s.on = false
            end
        end
    end
end

function ship_versus_eshots()
    for j = 1, ESHOT_COUNT do
        local s = eshots[j]
        if s.on and touches(ship_x, ship_y, 18, 9, s.x, s.y, 4, 4) then
            s.on = false
            ship_hit()
            return
        end
    end
end
```

`launch` distingue ahora los dos tipos, `collide` tiene las líneas extra
para los tanques y los disparos enemigos, y `draw_tanks` es
`draw_drones` con otra región y otro semitamaño (mira el listado):

```lua
-- Lanza los enemigos de una oleada.  Si un pool está lleno, se omite el resto.
function launch(w)
    for i = 0, w.count - 1 do
        local x = w.x + i * w.gap
        if w.kind == KIND_TANK then
            if not spawn_tank(x) then return end
        else
            if not spawn_drone(x, w.y) then return end
        end
    end
end

function collide()
    if ship_alive and ship_in_terrain() then ship_hit() end
    shots_versus(drones, 13, 12, 100)
    shots_versus(tanks, 19, 15, 250)
    if ship_alive then
        ship_versus(drones, 13, 12, 100)
        ship_versus(tanks, 19, 15, 250)
        ship_versus_eshots()
    end
end
```

**Ahora deberías ver** tanques rodando por el suelo, subiendo y bajando
con el terreno y lanzándote pequeños disparos rojos; acabar con un
tanque requiere cinco impactos, y tocar cualquier cosa cuesta una vida.

![Un tanque en el suelo, y un disparo enemigo](images/ch12-tank.png)

## Paso 8: efectos de sonido y música

Cinco sonidos, todos generados por `make_assets.py` (16 bits estéreo,
44.100 Hz): cuatro efectos (`shoot.wav` 0,09 s, `boom.wav` 0,35 s,
`hurt.wav` 0,5 s, `clear.wav` 0,48 s) y un bucle de 2,4 segundos
(`theme.wav`).

```lua
--#sound THEME     "../../assets/theme.wav"
--#sound SHOOT_FX  "../../assets/shoot.wav"
--#sound BOOM_FX   "../../assets/boom.wav"
--#sound HURT_FX   "../../assets/hurt.wav"
--#sound CLEAR_FX  "../../assets/clear.wav"
```

```lua
        sfx.play(SHOOT_FX, nil, 0.35)
```

`sfx.play(sound, channel, volume, speed)`: el canal es `nil`, que toma
por turnos el siguiente de los canales 1 a 15, así que un efecto nunca
interrumpe la música, y el volumen es el de la especificación: disparo
0,35, explosión 0,6, daño 0,8, nivel superado 0,7 (1,0 es "tal como se
grabó"). Las llamadas están en `update_ship`, `explode`, `ship_hit` y
donde se supera el nivel.

```lua
    music.play(THEME, 0, true, 0.7)
```

`music.play(sound, channel, loop, volume)`: canal 0, en bucle, a 0,7. En
el programa del paso 8 la música empieza desde `init()`; en el juego
terminado empieza con cada nivel.

> [!NOTE]
> La especificación dice que un efecto toma un canal *libre* y se
> descarta cuando todos están ocupados. `sfx.play` sin canal, en cambio,
> toma los canales por turnos, así que con 15 efectos sonando a la vez
> se corta el más antiguo. Aquí los efectos duran como mucho medio
> segundo, así que en el juego no puede ocurrir.

Los cinco archivos WAV suman 674.064 bytes, con diferencia la parte más
grande de este ejemplo: el sonido es lo que más pesa en un cartucho
([capítulo 9](09-sound.es.md)).

**Ahora deberías oír** la música en bucle, un pitido por cada disparo, una
ráfaga de ruido por cada enemigo abatido y un tono descendente cuando la
nave recibe un impacto.

## Paso 9: pantallas, niveles y un montón que puedes reiniciar

Ahora el juego toma forma. Fíjate en lo que reserva, y *cuándo*:

| Qué | Se crea | Vive |
|---|---|---|
| los pools, las tablas de regiones, los números de los mapas | una vez, en `init()` y al principio del archivo | para siempre |
| las **oleadas** de un nivel, y su nombre `"SECTOR 1"` | cuando empieza el nivel | hasta que termina |
| la cadena de la puntuación del HUD | en cada fotograma | hasta que termina el fotograma |

En el montón por defecto, las dos últimas son fugas. (El [recolector de
basura](13-memory-and-arenas.es.md#el-recolector-de-basura---gc-marksweep) de
`--gc marksweep` también las liberaría, pero una recolección pausa el
juego en el momento que ella elige, y aquí sabemos exactamente cuándo
muere cada cosa). La respuesta de v32lua a los datos con *ámbito* son
las **arenas**: compila con `--gc arena` (aquí, la indicación `--#gc
arena`) y `arena.mark()` anota la cima del montón, `arena.release(m)`
libera de una vez todo lo reservado desde la marca, y `arena.used()`
informa de las palabras del montón en uso. Una arena no es un tipo de
memoria sino una promesa: "lo que reserve entre esta marca y esa
liberación es temporal". El [capítulo 13](13-memory-and-arenas.es.md)
explica el reservador y los patrones; este programa usa dos de ellos,
**una arena por nivel** y **una arena por fotograma**, anidadas:

```text
 heap: [ permanent: pools, tables ][ level arena: waves, name ][ frame arena: "000250" ]
                                    ^ m                         ^ fm
       arena.release(fm) every frame --------------------------'  (frees the score string)
       arena.release(m) when the level ends ---------------------'  (frees the waves too)
```

```lua
--#gc arena
```

Las oleadas de un nivel las construye una función, así que pertenecen a
la arena que esté abierta cuando se la llama:

```lua
-- Las oleadas del nivel 2.
function level2_waves()
    return {
        wave( 700, KIND_DRONE, 5, 140,  40),
        wave( 900, KIND_TANK,  2,   0, 120),
        wave(1100, KIND_DRONE, 6, 190,  35),
        wave(1350, KIND_DRONE, 6, 120,  35),
        wave(1500, KIND_TANK,  2,   0, 100),
        wave(1800, KIND_DRONE, 7, 160,  35),
        wave(2000, KIND_TANK,  3,   0, 100),
        wave(2300, KIND_DRONE, 6, 130,  40),
        wave(2300, KIND_DRONE, 6, 200,  40),
        wave(2700, KIND_TANK,  3,   0, 110),
        wave(2900, KIND_DRONE, 8, 160,  30),
        wave(3150, KIND_DRONE, 6, 120,  35),
        wave(3300, KIND_DRONE, 6, 210,  35),
        wave(3450, KIND_TANK,  3,   0, 120),
    }
end

-- Las oleadas del nivel n, construidas ahora: pertenecen a la arena que esté abierta.
function build_waves(n)
    if n == 1 then return level1_waves() end
    return level2_waves()
end
```

(Cada registro es una tabla con cinco claves de cadena, lo que según la
regla del capítulo 13 son 5 + 34 palabras: las oleadas de un nivel son
unas 570 palabras, en este programa 779 palabras del montón con el
nombre y lo demás, medido más abajo. Una lista plana de números sería
más pequeña; la arena es lo que hace asequibles los registros legibles).

### La máquina de estados

Cada pantalla es una función con su propio bucle de fotogramas que
devuelve la siguiente pantalla, y `main` es la máquina de estados:

```lua
-- El final de cada fotograma de cada pantalla.
function end_frame()
    frame = frame + 1
    system.wait()
end

function main()
    local state = STATE_TITLE
    while true do
        if state == STATE_TITLE then
            state = run_title()
        elseif state == STATE_PLAY then
            state = run_game()
        else
            state = run_end()
        end
    end
end
```

`end_frame` es el final de *cada* fotograma de *cada* pantalla. También
cuenta fotogramas: el "PRESS START" del título parpadea dos veces por
segundo con `(frame // 30) % 2 == 0`. `main` no tiene un
`system.wait()` propio; desde `20261128-dev` la comprobación del
compilador de que hay un `WAIT` sigue las funciones a las que llama
`main` (hasta `20261126-dev` solo miraba dentro de `main`, y un
`system.wait()` ahí silenciaba el aviso).

```lua
function run_title()
    local cam = 0
    local go = false
    while not go do
        read_pad()
        cam = cam + 1                          -- el fondo se desplaza
        go = pad_start or pad_a_press
        ioports.gpu.clear(0xFF000000)
        draw_backdrop(cam)
        draw_big("STARFALL", 110, 4)
        print_centered("D-PAD: FLY    A: FIRE    START: PAUSE", 200)
        if (frame // 30) % 2 == 0 then print_centered("PRESS START", 260) end
        end_frame()
    end
    return STATE_PLAY
end
```

La pantalla de título dibuja el fondo con su propia cámara, que avanza
1 píxel por fotograma, y luego el texto. El texto tiene dos casos.
`print(x, y, value)` es la fuente de la BIOS a escala 1, en blanco. Las
letras grandes y amarillas del título se dibujan **glifo a glifo**: en
la textura de la BIOS (número -1) el número de región *es* el carácter,
así que `spr(string.byte(s, i), ...)` con una escala dibuja la letra
`i`:

```lua
-- Texto con la fuente de la BIOS.  print() dibuja en blanco (o con el tinte
-- que esté puesto), a escala 1; las pantallas de título usan letras grandes
-- amarillas, glifo a glifo: en la textura de la BIOS (-1) la región ES el carácter.
function print_centered(s, y)
    ioports.gpu.multiply = 0xFFFFFFFF
    print((SCREEN_W - #s * 10) // 2, y, s)
end

function draw_big(s, y, scale)
    local x = (SCREEN_W - #s * 10 * scale) // 2
    ioports.gpu.texture = -1
    for i = 1, #s do
        spr(string.byte(s, i), x + (i - 1) * 10 * scale, y,
            scale, scale, nil, 0xFF00FFFF)     -- amarillo, 0xAABBGGRR
    end
    ioports.gpu.multiply = 0xFFFFFFFF
end
```

(El amarillo es `0xFF00FFFF`, un literal; después se restablece el color
de multiplicación para que el siguiente `print` sea blanco).

```lua
-- La partida: nivel 1 y luego nivel 2, conservando puntuación y vidas.
function run_game()
    score = 0
    lives = 3
    local result = PHASE_PLAYING
    for n = 1, 2 do
        local m = arena.mark()                 -- empieza el nivel: abre una arena
        result = play_level(n)
        arena.release(m)                       -- termina el nivel: lo libera todo
        if result == PHASE_LOST then break end
    end
    won = (result == PHASE_CLEARED)
    return STATE_END
end

-- Un nivel, desde su primer fotograma hasta su final.  Devuelve cómo terminó
-- (PHASE_CLEARED o PHASE_LOST).  Lo que reserva esta función (las oleadas,
-- el nombre) lo libera el arena.release de quien la llama.
function play_level(n)
    start_level(n)
    local waves = build_waves(n)
    local name = "SECTOR " .. n
    local paused = false
    music.play(THEME, 0, true, 0.7)            -- desde el principio, en bucle
    local over = false
    while not over do
        local fm = arena.mark()                -- la arena propia del fotograma
        read_pad()
        if pad_start then
            paused = not paused
            if paused then music.pause(0) else music.resume(0) end
        end
        if not paused then
            update_level(waves)
            over = level_over()
        end
        ioports.gpu.clear(0xFF000000)
        draw_level(name)
        arena.release(fm)                      -- libera la cadena de la puntuación
        end_frame()
    end
    music.stop(0)
    return phase
end
```

* `run_game` abre la **arena del nivel** alrededor de `play_level` y la
  libera cuando el nivel termina, tanto si se supera como si se pierde.
  La puntuación y las vidas son globales normales, así que pasan intactas
  del nivel 1 al nivel 2.
* `play_level` reserva las oleadas y el nombre *dentro* de esa arena,
  como **locales**, y los pasa hacia abajo como parámetros. Cada
  fotograma tiene su propia marca y liberación alrededor de la parte que
  reserva (la cadena del HUD).
* **Pausa.** START alterna `paused`; la actualización se omite, el
  dibujo no, así que la escena congelada se queda en pantalla, y la
  música se pausa con `music.pause(0)` y se reanuda donde estaba con
  `music.resume(0)` (que solo actúa sobre un canal en pausa, así que
  nunca puede reiniciar un canal que está sonando). La música empieza
  con cada nivel, desde el principio, y se detiene cuando el nivel
  termina; las pantallas de título y final son silenciosas.
* `play_level` dibuja un fotograma más después de que el nivel termina
  (la actualización dijo "terminado", el dibujo ocurre de todos modos) y
  devuelve cómo terminó: la fase.

```lua
-- ¿Ha terminado el nivel (superado, o perdida la última vida, y el temporizador agotado)?
function level_over()
    return phase ~= PHASE_PLAYING and timer <= 0
end

-- Empieza un nivel: la cámara, la nave y los pools vacíos.
function start_level(n)
    level_no = n
    camera = 0
    scroll = LEVEL_SCROLL[n]
    next_wave = 1
    phase = PHASE_PLAYING
    timer = 0
    clear_pool(shots)
    clear_pool(drones)
    clear_pool(tanks)
    clear_pool(eshots)
    clear_pool(blasts)
    ship_anim = 0
    spawn_ship()
end

function clear_pool(pool)
    for i = 1, #pool do
        local e = pool[i]
        e.on = false
        if e.anim ~= nil then e.anim = 0 end
    end
end
```

`start_level` devuelve al inicio la cámara, la fase, la nave y *todos
los pools* (los pools se reutilizan de un nivel a otro, así que hay que
vaciarlos), y fija la velocidad de desplazamiento a partir de una tabla.

```lua
function run_end()
    local m = arena.mark()
    local digits = string.format("%06d", score)
    local headline = "GAME OVER"
    if won then headline = "YOU WIN" end
    local go = false
    while not go do
        read_pad()
        go = pad_start
        ioports.gpu.clear(0xFF000000)
        draw_big(headline, 110, 3)
        print_centered("SCORE", 190)
        print(290, 215, digits)
        print_centered("PRESS START", 280)
        end_frame()
    end
    arena.release(m)
    return STATE_TITLE
end
```

La pantalla final tiene su propia arena diminuta, para la cadena de la
puntuación que crea una sola vez.

![Nivel 2, con la puntuación y las vidas del nivel 1 conservadas](images/ch12-sector2.png)

![La pantalla final tras la última vida](images/ch12-game-over.png)

### Por qué el juego está escrito con `main()`

Hasta ahora cada juego tenía un `game_loop()` al que llama el compilador
y que sigue de un `WAIT`. Este está escrito con `main()` y bucles
propios, por la arena: los datos de un nivel deben estar en **variables
locales** de una función que vive durante todo el nivel (`play_level`),
dentro del par marca/liberación, para que *la estructura del código sea
la vida útil de los datos*. Un `game_loop()` retorna en cada fotograma y
tendría que guardar las oleadas en una global, lo cual es legal pero es
justo lo que señala `--gc-check`.

### La única regla, y `--gc-check`

Después de la liberación, **nada que sobreviva a la arena puede seguir
haciendo referencia a un valor creado dentro de ella**: una global, una
tabla creada antes de la marca. Este es un error que la incumple:

```lua
-- MAL: una global sobrevive a la arena del nivel
function play_level(n)
    start_level(n)
    current_waves = build_waves(n)     -- ahora una global apunta dentro de la arena
    ...
end
-- tras arena.release(m), current_waves hace referencia a memoria liberada
```

Los números, los booleanos y los *literales* de cadena son seguros; una
tabla o una cadena que hayas creado tú, no. Por eso el estado del juego
(`score`, `phase`, `lives`, la nave) son números y booleanos, y por eso
en los pools, creados una vez fuera de cualquier arena, solo se guardan
números. Para atrapar las infracciones mientras desarrollas, compila con
`--gc-check`: el programa se detiene con una pantalla roja en el momento
del almacenamiento incorrecto. El juego terminado y todos los pasos
compilan con esa opción, y una ejecución de la versión comprobada a
través del nivel 1 y hasta el nivel 2 no se detuvo con ningún error
(mira más abajo).

> [!NOTE]
> Un `local` en el nivel superior de un archivo no es una variable de
> pila: v32lua lo promueve a global, así que sería justo el tipo de
> variable al que se refiere la regla. El programa usa nombres globales
> normales para su estado, y locales solo dentro de funciones.

**Ahora deberías ver** el juego completo: la pantalla de título con la
escena desplazándose detrás; START empieza el nivel 1 ("SECTOR 1"); al
final del mapa suena el sonido de nivel superado y tres segundos después
empieza un nivel 2 más rápido y con más enemigos, con tu puntuación y tus
vidas; START pausa y reanuda; `YOU WIN` tras el nivel 2 o `GAME OVER`
tras la última vida, con la puntuación, y START vuelve al título.

## Comprobarlo frente a la especificación

El juego terminado se compiló y se ejecutó en v32sim `20270101-release`
(cartucho compilado con v32lua `20270101-release`,
`v32sim -r --fast --seed=1 --input=...`). Lo que se revisó:

| Punto de la especificación | Cómo se comprobó |
|---|---|
| Título: fondo que se desplaza, `STARFALL` amarillo a escala 4, línea de controles, `PRESS START` parpadeante | captura en el fotograma 30 (arriba); el parpadeo es `(frame // 30) % 2` en `run_title` |
| START o A empieza; nivel 1 con 3 vidas, puntuación 0; HUD en las posiciones de la especificación | capturas tras `START@60-62`: `SCORE 000100`, tres iconos de nave, `SECTOR 1` a la derecha |
| Los tanques están en el suelo, lo siguen, disparan cuando están más de 100 por delante | captura en el fotograma 900 (arriba): tanque en el escalón, disparos enemigos volando hacia la nave |
| Los drones zigzaguean, 2 impactos; la colisión mata al instante | drones a distintas alturas en las capturas; saltos de puntuación de 100 y 250 en el HUD |
| Destello al recibir impacto, parpadeo de protección, vidas perdidas | vidas de 3 a 1 a lo largo de la partida; parpadeo leído de `draw_ship` |
| La pausa lo congela todo | los fotogramas 1050 y 1060 de una ejecución con `START@1000-1002,START@1100-1102` son PNG idénticos byte a byte; el número de canales sonando de la SPU baja a 0 en la pausa y se recupera tras reanudar |
| La música empieza con el nivel, título en silencio | contadores de la SPU por fotograma de v32sim: no suena nada hasta el primer fotograma del nivel, luego un canal en bucle |
| La cámara se detiene, sonido de nivel superado, nivel 2 tres segundos después con puntuación y vidas | capturas en una ejecución (con la nave invulnerable solo en una copia de prueba): `SECTOR 2` con la puntuación conservada, luego `YOU WIN` con `006500` |
| `GAME OVER` con puntuación | captura (arriba), `004300` |
| Disposición de la pantalla final, START vuelve al título | `YOU WIN` / `GAME OVER` a escala 3, `SCORE`, seis dígitos en x = 290, `PRESS START`; vuelve el título |

**Coste por fotograma** (`--frame-stats`, 3.000 fotogramas del nivel 1
con A pulsado y nada más, así que la nave muere y reaparece): la CPU
usó de media el 24,6 % del fotograma, el 33,1 % en el percentil 95 y el
51,7 % como máximo, y ningún fotograma la usó entera. La GPU usó de
media el 39,4 % y como máximo el 41,8 %, y no se descartó ningún dibujo.

**Montón** (versión con `--gc-check`, `v32sim --heap`, hasta el final
del nivel 1 y entrando en el nivel 2): el montón permanente tras
`init()` es de 2.419 palabras; durante el nivel 1 el montón se mantiene
plano en 3.198 palabras del primer fotograma al último (la arena del
nivel contiene 779 palabras y la arena del fotograma se libera en cada
fotograma), el pico de toda la ejecución es de 3.331 palabras, y no
apareció ningún `ARENA ERROR`.

## El listado completo

<details>
<summary>examples/scroller/scroller.lua (final, 834 líneas)</summary>

```lua
--#title "Starfall"
--#version "1.0"
--#gc arena
--#texture SHEET    "assets/sheet.png"
--#texture BACKDROP "assets/backdrop.png"
--#tilemap TERRAIN1 "assets/terrain1.csv"
--#tilemap TERRAIN2 "assets/terrain2.csv"
--#sound THEME     "assets/theme.wav"
--#sound SHOOT_FX  "assets/shoot.wav"
--#sound BOOM_FX   "assets/boom.wav"
--#sound HURT_FX   "assets/hurt.wav"
--#sound CLEAR_FX  "assets/clear.wav"
--#include "assets/layout.lua"

-- Starfall: un shooter de desplazamiento lateral para Vircon32, escrito con v32lua.
-- La cruceta pilota la nave, A dispara (mantenlo pulsado), START empieza y pausa.
--
-- Es el mismo juego que los scrollers en C++, C y ensamblador de este
-- repositorio: las reglas y los números están en ../../../starfall.md.
--
-- Compila con --gc arena (la indicación de arriba lo hace).  Mientras desarrollas,
-- añade --gc-check en la línea de órdenes para atrapar errores con las arenas.

------------------------------------------------------------------------
-- Constantes
------------------------------------------------------------------------
SCREEN_W = 640
SCREEN_H = 360

-- los mapas: 9 filas x 100 columnas de tiles de 40 x 40 píxeles
TILE     = 40
MAP_ROWS = 9
MAP_COLS = 100
MAP_W    = MAP_COLS * TILE        -- 4000 píxeles
END_X    = MAP_W - SCREEN_W       -- la cámara se detiene aquí: 3360

-- cuántas cosas de cada tipo pueden existir a la vez
SHOT_COUNT  = 24
DRONE_COUNT = 12
TANK_COUNT  = 6
ESHOT_COUNT = 12
BLAST_COUNT = 12

KIND_DRONE = 1
KIND_TANK  = 2

-- las pantallas, y las fases de un nivel
STATE_TITLE = 1
STATE_PLAY  = 2
STATE_END   = 3

PHASE_PLAYING = 1
PHASE_CLEARED = 2
PHASE_LOST    = 3

-- la velocidad de la cámara en cada nivel, en píxeles por fotograma
LEVEL_SCROLL = { 1.5, 2.0 }

------------------------------------------------------------------------
-- Estado.  Solo números y booleanos, así que nada de ello puede apuntar a una arena
------------------------------------------------------------------------
frame    = 0                      -- fotogramas desde que empezó el programa
camera   = 0                      -- x del mundo del borde izquierdo de la pantalla
scroll   = 1.5                    -- velocidad de la cámara
level_no = 1
phase    = PHASE_PLAYING
timer    = 0                      -- fotogramas hasta que acaba un nivel superado o perdido
next_wave = 1                     -- la siguiente oleada del nivel por lanzar
score    = 0
lives    = 3
won      = false                  -- cómo terminó la partida

-- la nave: solo hay una, así que variables normales.  Su x e y son coordenadas del MUNDO
ship_x     = 100
ship_y     = 180
ship_alive = true
ship_cool  = 0                    -- fotogramas hasta que pueda volver a disparar
ship_prot  = 0                    -- fotogramas de protección restantes
ship_anim  = 0                    -- animación de la llama del motor, 0..11

-- el mando, leído una vez por fotograma por read_pad()
pad_dx      = 0
pad_dy      = 0
pad_fire    = false
pad_a_press = false
pad_start   = false

-- los pools: arrays de registros, reservados una vez en init()
shots  = {}
drones = {}
tanks  = {}
eshots = {}
blasts = {}

------------------------------------------------------------------------
-- Preparación (se ejecuta una vez, antes de main): regiones y pools.  Todo lo creado
-- aquí vive durante toda la ejecución, fuera de cualquier arena.
------------------------------------------------------------------------
-- Define regiones de la GPU de la textura seleccionada a partir de una lista
-- de grupos de siete números: id, x, y, ancho, alto, x e y del punto de anclaje.
function define_regions(list)
    for i = 1, #list, 7 do
        local x = list[i + 1]
        local y = list[i + 2]
        ioports.gpu.region = list[i]
        ioports.gpu.minX = x
        ioports.gpu.minY = y
        ioports.gpu.maxX = x + list[i + 3] - 1
        ioports.gpu.maxY = y + list[i + 4] - 1
        ioports.gpu.hotX = x + list[i + 5]      -- un punto de la textura
        ioports.gpu.hotY = y + list[i + 6]
    end
end

function make_pools()
    for i = 1, SHOT_COUNT do
        shots[i] = { on = false, x = 0, y = 0 }
    end
    for i = 1, DRONE_COUNT do
        drones[i] = { on = false, x = 0, y = 0, base_y = 0, phase = 0,
                      hp = 0, flash = 0, anim = 0 }
    end
    for i = 1, TANK_COUNT do
        tanks[i] = { on = false, x = 0, y = 0, hp = 0, flash = 0,
                     anim = 0, reload = 0 }
    end
    for i = 1, ESHOT_COUNT do
        eshots[i] = { on = false, x = 0, y = 0, vx = 0, vy = 0 }
    end
    for i = 1, BLAST_COUNT do
        blasts[i] = { on = false, x = 0, y = 0, t = 0 }
    end
end

function init()
    ioports.gpu.texture = SHEET
    define_regions(SHEET_REGIONS)
    ioports.gpu.texture = BACKDROP
    define_regions(BACKDROP_REGIONS)
    make_pools()
end

------------------------------------------------------------------------
-- Funciones auxiliares
------------------------------------------------------------------------
-- El primer registro libre de un pool, o nil si está lleno.
function acquire(pool)
    for i = 1, #pool do
        local e = pool[i]
        if not e.on then return e end
    end
    return nil
end

function clear_pool(pool)
    for i = 1, #pool do
        local e = pool[i]
        e.on = false
        if e.anim ~= nil then e.anim = 0 end
    end
end

-- ¿Se solapan dos cajas, dadas por su centro y sus semitamaños?
function touches(ax, ay, aw, ah, bx, by, bw, bh)
    return math.abs(ax - bx) < aw + bw and math.abs(ay - by) < ah + bh
end

-- ¿Está en pantalla algo centrado en la x del mundo, con "half" píxeles
-- de ancho a cada lado?
function sees(x, half)
    return x + half > camera and x - half < camera + SCREEN_W
end

-- El mando, una vez por fotograma: qué está pulsado y qué se ha pulsado en este fotograma.
function read_pad()
    pad_dx = 0
    pad_dy = 0
    if btn(1, 0) then pad_dx = pad_dx + 1 end
    if btn(0, 0) then pad_dx = pad_dx - 1 end
    if btn(3, 0) then pad_dy = pad_dy + 1 end
    if btn(2, 0) then pad_dy = pad_dy - 1 end
    pad_fire    = btn(5, 0)
    pad_a_press = btnp(5, 0)
    pad_start   = btnp(4, 0)
end

-- El final de cada fotograma de cada pantalla.
function end_frame()
    frame = frame + 1
    system.wait()
end

------------------------------------------------------------------------
-- El terreno: dos mapas de tiles, que se encuentran por nombre al compilar
------------------------------------------------------------------------
-- El tile en una columna y fila del mapa del nivel actual: un número de
-- región (1 hierba, 2 tierra, 3 roca), 0 si está vacío, nil fuera del mapa.
function tile_at(col, row)
    if level_no == 1 then
        return tilemap.get(TERRAIN1, col, row)
    end
    return tilemap.get(TERRAIN2, col, row)
end

-- ¿Está el punto del mundo (x, y) dentro de un tile sólido?
function solid(x, y)
    local t = tile_at(math.floor(x / TILE), math.floor(y / TILE))
    return t ~= nil and t ~= 0
end

-- La y de la parte superior del suelo en una columna: el primer tile de
-- hierba desde arriba, o el fondo del mapa si la columna no tiene hierba.
function ground_top(col)
    for row = 0, MAP_ROWS - 1 do
        if tile_at(col, row) == REG_GRASS then
            return row * TILE
        end
    end
    return MAP_ROWS * TILE
end

------------------------------------------------------------------------
-- Datos de los niveles
------------------------------------------------------------------------
-- Una oleada: "cuando el borde derecho de la pantalla (más 60) llegue a x,
-- lanza count enemigos de este tipo, el primero en x y los demás gap píxeles
-- más a la derecha, a la altura y".  Un tanque ignora y: está en el suelo.
function wave(x, kind, count, y, gap)
    return { x = x, kind = kind, count = count, y = y, gap = gap }
end

-- Las oleadas del nivel 1, ordenadas por x.  La tabla y todos sus
-- registros se crean cuando se llama a esta función.
function level1_waves()
    return {
        wave( 700, KIND_DRONE, 4, 150,  50),
        wave(1000, KIND_DRONE, 3, 120,  60),
        wave(1150, KIND_TANK,  1,   0,   0),
        wave(1400, KIND_DRONE, 5, 180,  45),
        wave(1700, KIND_TANK,  1,   0,   0),
        wave(1800, KIND_DRONE, 4, 130,  55),
        wave(2050, KIND_DRONE, 4, 200,  55),
        wave(2250, KIND_TANK,  2,   0, 140),
        wave(2600, KIND_DRONE, 6, 150,  40),
        wave(2900, KIND_TANK,  1,   0,   0),
        wave(3050, KIND_DRONE, 5, 120,  45),
        wave(3200, KIND_DRONE, 5, 200,  45),
        wave(3400, KIND_TANK,  2,   0, 160),
    }
end

-- Las oleadas del nivel 2.
function level2_waves()
    return {
        wave( 700, KIND_DRONE, 5, 140,  40),
        wave( 900, KIND_TANK,  2,   0, 120),
        wave(1100, KIND_DRONE, 6, 190,  35),
        wave(1350, KIND_DRONE, 6, 120,  35),
        wave(1500, KIND_TANK,  2,   0, 100),
        wave(1800, KIND_DRONE, 7, 160,  35),
        wave(2000, KIND_TANK,  3,   0, 100),
        wave(2300, KIND_DRONE, 6, 130,  40),
        wave(2300, KIND_DRONE, 6, 200,  40),
        wave(2700, KIND_TANK,  3,   0, 110),
        wave(2900, KIND_DRONE, 8, 160,  30),
        wave(3150, KIND_DRONE, 6, 120,  35),
        wave(3300, KIND_DRONE, 6, 210,  35),
        wave(3450, KIND_TANK,  3,   0, 120),
    }
end

-- Las oleadas del nivel n, construidas ahora: pertenecen a la arena que esté abierta.
function build_waves(n)
    if n == 1 then return level1_waves() end
    return level2_waves()
end

------------------------------------------------------------------------
-- Aparición de objetos
------------------------------------------------------------------------
function fire_shot(x, y)
    local s = acquire(shots)
    if s == nil then return end                -- no hay ranura libre: no hay disparo
    s.on = true
    s.x = x
    s.y = y
end

-- Un disparo de un tanque, que vuela desde (x, y) con velocidad (vx, vy).
function enemy_fire(x, y, vx, vy)
    local s = acquire(eshots)
    if s == nil then return end
    s.on = true
    s.x = x
    s.y = y
    s.vx = vx
    s.vy = vy
end

function explode(x, y)
    local b = acquire(blasts)
    if b ~= nil then
        b.on = true
        b.x = x
        b.y = y
        b.t = 0
    end
    sfx.play(BOOM_FX, nil, 0.6)
end

function spawn_drone(x, y)
    local d = acquire(drones)
    if d == nil then return false end
    d.on = true
    d.x = x
    d.y = y
    d.base_y = y
    d.phase = x * 0.02                         -- los vecinos van desfasados
    d.hp = 2
    d.flash = 0
    return true
end

function spawn_tank(x)
    local t = acquire(tanks)
    if t == nil then return false end
    t.on = true
    t.x = x
    t.y = 0                                    -- la primera actualización la fija
    t.hp = 5
    t.flash = 0
    t.reload = 60
    return true
end

-- Lanza los enemigos de una oleada.  Si un pool está lleno, se omite el resto.
function launch(w)
    for i = 0, w.count - 1 do
        local x = w.x + i * w.gap
        if w.kind == KIND_TANK then
            if not spawn_tank(x) then return end
        else
            if not spawn_drone(x, w.y) then return end
        end
    end
end

-- Lanza todas las oleadas que tocan: pueden ser varias en un fotograma.
function spawn_waves(waves)
    while next_wave <= #waves
          and camera + SCREEN_W + 60 >= waves[next_wave].x do
        launch(waves[next_wave])
        next_wave = next_wave + 1
    end
end

------------------------------------------------------------------------
-- La nave
------------------------------------------------------------------------
-- Pone la nave en su posición inicial, protegida durante dos segundos.
function spawn_ship()
    ship_x = camera + 100
    ship_y = 180
    ship_alive = true
    ship_cool = 0
    ship_prot = 120
end

function update_ship()
    -- la nave viaja con la cámara y se mueve por encima de ella
    ship_x = ship_x + scroll + pad_dx * 3
    ship_y = ship_y + pad_dy * 3
    ship_x = math.max(camera + 24, math.min(camera + SCREEN_W - 24, ship_x))
    ship_y = math.max(20, math.min(340, ship_y))

    ship_anim = ship_anim + 1
    if ship_anim >= 12 then ship_anim = 0 end

    if ship_cool > 0 then ship_cool = ship_cool - 1 end
    if pad_fire and ship_cool == 0 then
        fire_shot(ship_x + 24, ship_y)
        ship_cool = 7
        sfx.play(SHOOT_FX, nil, 0.35)
    end
    if ship_prot > 0 then ship_prot = ship_prot - 1 end
end

-- ¿Está alguno de los cinco puntos alrededor de la nave dentro del suelo?
function ship_in_terrain()
    return solid(ship_x + 18, ship_y)
        or solid(ship_x - 18, ship_y - 8)
        or solid(ship_x - 18, ship_y + 8)
        or solid(ship_x, ship_y + 11)
        or solid(ship_x, ship_y - 11)
end

function ship_hit()
    if not ship_alive or ship_prot > 0 then return end
    explode(ship_x, ship_y)
    sfx.play(HURT_FX, nil, 0.8)
    lives = lives - 1
    if lives <= 0 then
        ship_alive = false
        phase = PHASE_LOST
        timer = 150
        return
    end
    spawn_ship()                               -- de vuelta al inicio, protegida
end

------------------------------------------------------------------------
-- Actualizar las cosas que se mueven
------------------------------------------------------------------------
function update_shots()
    for i = 1, SHOT_COUNT do
        local s = shots[i]
        if s.on then
            s.x = s.x + 7 + scroll             -- más rápido que la cámara
            if s.x > camera + SCREEN_W + 20 or solid(s.x, s.y) then
                s.on = false
            end
        end
    end
end

function update_drones()
    for i = 1, DRONE_COUNT do
        local d = drones[i]
        if d.on then
            if d.flash > 0 then d.flash = d.flash - 1 end
            d.phase = d.phase + 0.07
            d.x = d.x - 1.2
            d.y = d.base_y + 32 * math.sin(d.phase)
            d.anim = d.anim + 1
            if d.anim >= 24 then d.anim = 0 end
            if d.x < camera - 40 then d.on = false end
        end
    end
end

function update_tanks()
    for i = 1, TANK_COUNT do
        local t = tanks[i]
        if t.on then
            if t.flash > 0 then t.flash = t.flash - 1 end
            t.x = t.x - 0.4
            -- la y de un tanque sale del mapa, en cada fotograma
            t.y = ground_top(math.floor(t.x / TILE)) - 15
            t.anim = t.anim + 1
            if t.anim >= 20 then t.anim = 0 end
            if t.reload > 0 then t.reload = t.reload - 1 end
            if t.reload == 0 and ship_alive and t.x - ship_x > 100
               and t.x > camera and t.x < camera + SCREEN_W then
                -- apuntar: un vector hacia la nave, con 2,5 píxeles de longitud
                local dx = ship_x - t.x
                local dy = ship_y - t.y
                local len = math.sqrt(dx * dx + dy * dy)
                enemy_fire(t.x, t.y - 14, dx / len * 2.5, dy / len * 2.5)
                t.reload = 100
            end
            if t.x < camera - 60 then t.on = false end
        end
    end
end

function update_eshots()
    for i = 1, ESHOT_COUNT do
        local s = eshots[i]
        if s.on then
            s.x = s.x + s.vx
            s.y = s.y + s.vy
            if not sees(s.x, 8) or s.y < 0 or s.y > SCREEN_H
               or solid(s.x, s.y) then
                s.on = false
            end
        end
    end
end

function update_blasts()
    for i = 1, BLAST_COUNT do
        local b = blasts[i]
        if b.on then
            b.t = b.t + 1
            if b.t >= 20 then b.on = false end
        end
    end
end

------------------------------------------------------------------------
-- Colisiones
------------------------------------------------------------------------
-- Un enemigo recibe daño; con 0 puntos de vida muere y puntúa.
function hit_enemy(e, damage, points)
    e.hp = e.hp - damage
    e.flash = 4
    if e.hp <= 0 then
        e.on = false
        explode(e.x, e.y)
        score = score + points
    end
end

-- Cada disparo contra cada enemigo de un pool (semitamaños hw, hh).  Un
-- disparo alcanza como mucho a un enemigo, y se gasta.
function shots_versus(pool, hw, hh, points)
    for i = 1, SHOT_COUNT do
        local s = shots[i]
        if s.on then
            for j = 1, #pool do
                local e = pool[j]
                if e.on and touches(s.x, s.y, 6, 2, e.x, e.y, hw, hh) then
                    hit_enemy(e, 1, points)
                    s.on = false
                    break
                end
            end
        end
    end
end

-- La nave contra los enemigos de un pool: el primero que toca recibe
-- 5 de daño (así que muere) y la nave recibe un impacto.
function ship_versus(pool, hw, hh, points)
    for j = 1, #pool do
        local e = pool[j]
        if e.on and touches(ship_x, ship_y, 18, 9, e.x, e.y, hw, hh) then
            hit_enemy(e, 5, points)
            ship_hit()
            return
        end
    end
end

function ship_versus_eshots()
    for j = 1, ESHOT_COUNT do
        local s = eshots[j]
        if s.on and touches(ship_x, ship_y, 18, 9, s.x, s.y, 4, 4) then
            s.on = false
            ship_hit()
            return
        end
    end
end

function collide()
    if ship_alive and ship_in_terrain() then ship_hit() end
    shots_versus(drones, 13, 12, 100)
    shots_versus(tanks, 19, 15, 250)
    if ship_alive then
        ship_versus(drones, 13, 12, 100)
        ship_versus(tanks, 19, 15, 250)
        ship_versus_eshots()
    end
end

------------------------------------------------------------------------
-- Un fotograma de un nivel (la mitad de actualización)
------------------------------------------------------------------------
-- Mueve todo un fotograma.  Las oleadas del nivel llegan como parámetro.
function update_level(waves)
    if phase ~= PHASE_PLAYING and timer > 0 then timer = timer - 1 end
    if camera < END_X then
        camera = camera + scroll
    else
        camera = END_X
        if phase == PHASE_PLAYING then         -- el final del mapa: superado
            phase = PHASE_CLEARED
            timer = 180
            sfx.play(CLEAR_FX, nil, 0.7)
        end
    end
    spawn_waves(waves)
    if ship_alive then update_ship() end
    update_tanks()
    update_drones()
    update_shots()
    update_eshots()
    update_blasts()
    collide()
end

-- ¿Ha terminado el nivel (superado, o perdida la última vida, y el temporizador agotado)?
function level_over()
    return phase ~= PHASE_PLAYING and timer <= 0
end

-- Empieza un nivel: la cámara, la nave y los pools vacíos.
function start_level(n)
    level_no = n
    camera = 0
    scroll = LEVEL_SCROLL[n]
    next_wave = 1
    phase = PHASE_PLAYING
    timer = 0
    clear_pool(shots)
    clear_pool(drones)
    clear_pool(tanks)
    clear_pool(eshots)
    clear_pool(blasts)
    ship_anim = 0
    spawn_ship()
end

------------------------------------------------------------------------
-- Dibujo
------------------------------------------------------------------------
-- Una capa de paralaje: 640 píxeles de ancho, así que se dibuja en -offset y,
-- cuando eso deja un hueco a la derecha, una segunda vez tras la primera.
function draw_layer(region, top, cam, factor)
    local offset = math.floor(cam * factor) % SCREEN_W
    spr(region, -offset, top)
    if offset > 0 then spr(region, SCREEN_W - offset, top) end
end

function draw_backdrop(cam)
    ioports.gpu.texture = BACKDROP
    draw_layer(REG_STARS, 0, cam, 0.1)
    draw_layer(REG_MOUNTAINS, 220, cam, 0.35)
end

-- Solo las columnas visibles: 17 cuando la cámara está a mitad de un
-- tile, menos al final del mapa (mira el capítulo).
function draw_ground()
    ioports.gpu.texture = SHEET
    local cam = math.floor(camera)
    local first = cam // TILE
    local count = math.min(17, MAP_COLS - first)
    if level_no == 1 then
        tilemap.render(TERRAIN1, first, 0, count, MAP_ROWS,
                       -(cam % TILE), 0, TILE, TILE, 0)
    else
        tilemap.render(TERRAIN2, first, 0, count, MAP_ROWS,
                       -(cam % TILE), 0, TILE, TILE, 0)
    end
end

function draw_tanks()
    for i = 1, TANK_COUNT do
        local t = tanks[i]
        if t.on and sees(t.x, 23) then
            local region = REG_TANK + t.anim // 10
            if t.flash > 0 then
                spr(region, t.x - camera, t.y, nil, nil, nil, 0xFF6060FF)
            else
                spr(region, t.x - camera, t.y)
            end
        end
    end
end

function draw_drones()
    for i = 1, DRONE_COUNT do
        local d = drones[i]
        if d.on and sees(d.x, 17) then
            local region = REG_DRONE + d.anim // 12
            if d.flash > 0 then
                spr(region, d.x - camera, d.y, nil, nil, nil, 0xFF6060FF)
            else
                spr(region, d.x - camera, d.y)
            end
        end
    end
end

function draw_shots()
    for i = 1, SHOT_COUNT do
        local s = shots[i]
        if s.on and sees(s.x, 10) then spr(REG_SHOT, s.x - camera, s.y) end
    end
    for i = 1, ESHOT_COUNT do
        local s = eshots[i]
        if s.on and sees(s.x, 8) then
            spr(REG_ENEMY_SHOT, s.x - camera, s.y)
        end
    end
end

function draw_blasts()
    for i = 1, BLAST_COUNT do
        local b = blasts[i]
        if b.on and sees(b.x, 12) then
            spr(REG_BOOM + b.t // 4, b.x - camera, b.y)
        end
    end
end

function draw_ship()
    if not ship_alive then return end
    -- mientras está protegida parpadea: visible 4 fotogramas, oculta 4
    if ship_prot == 0 or (ship_prot // 4) % 2 == 0 then
        spr(REG_SHIP + ship_anim // 4, ship_x - camera, ship_y)
    end
end

-- Texto con la fuente de la BIOS.  print() dibuja en blanco (o con el tinte
-- que esté puesto), a escala 1; las pantallas de título usan letras grandes
-- amarillas, glifo a glifo: en la textura de la BIOS (-1) la región ES el carácter.
function print_centered(s, y)
    ioports.gpu.multiply = 0xFFFFFFFF
    print((SCREEN_W - #s * 10) // 2, y, s)
end

function draw_big(s, y, scale)
    local x = (SCREEN_W - #s * 10 * scale) // 2
    ioports.gpu.texture = -1
    for i = 1, #s do
        spr(string.byte(s, i), x + (i - 1) * 10 * scale, y,
            scale, scale, nil, 0xFF00FFFF)     -- amarillo, 0xAABBGGRR
    end
    ioports.gpu.multiply = 0xFFFFFFFF
end

function draw_hud(name)
    ioports.gpu.multiply = 0xFFFFFFFF
    print(10, 6, "SCORE")
    print(70, 6, string.format("%06d", score)) -- ¡una cadena nueva en cada fotograma!
    ioports.gpu.texture = SHEET
    for i = 0, lives - 1 do
        spr(REG_LIFE, 300 + 26 * i, 16)
    end
    ioports.gpu.multiply = 0xFFFFFFFF
    print(SCREEN_W - 10 - #name * 10, 6, name)
end

-- Las capas de atrás hacia delante, luego las cosas, luego el HUD.
function draw_level(name)
    draw_backdrop(camera)
    draw_ground()
    draw_tanks()
    draw_drones()
    draw_shots()
    draw_blasts()
    draw_ship()
    draw_hud(name)
end

------------------------------------------------------------------------
-- Las pantallas.  Cada una ejecuta su propio bucle de fotogramas y devuelve la siguiente
------------------------------------------------------------------------
function run_title()
    local cam = 0
    local go = false
    while not go do
        read_pad()
        cam = cam + 1                          -- el fondo se desplaza
        go = pad_start or pad_a_press
        ioports.gpu.clear(0xFF000000)
        draw_backdrop(cam)
        draw_big("STARFALL", 110, 4)
        print_centered("D-PAD: FLY    A: FIRE    START: PAUSE", 200)
        if (frame // 30) % 2 == 0 then print_centered("PRESS START", 260) end
        end_frame()
    end
    return STATE_PLAY
end

-- Un nivel, desde su primer fotograma hasta su final.  Devuelve cómo terminó
-- (PHASE_CLEARED o PHASE_LOST).  Lo que reserva esta función (las oleadas,
-- el nombre) lo libera el arena.release de quien la llama.
function play_level(n)
    start_level(n)
    local waves = build_waves(n)
    local name = "SECTOR " .. n
    local paused = false
    music.play(THEME, 0, true, 0.7)            -- desde el principio, en bucle
    local over = false
    while not over do
        local fm = arena.mark()                -- la arena propia del fotograma
        read_pad()
        if pad_start then
            paused = not paused
            if paused then music.pause(0) else music.resume(0) end
        end
        if not paused then
            update_level(waves)
            over = level_over()
        end
        ioports.gpu.clear(0xFF000000)
        draw_level(name)
        arena.release(fm)                      -- libera la cadena de la puntuación
        end_frame()
    end
    music.stop(0)
    return phase
end

-- La partida: nivel 1 y luego nivel 2, conservando puntuación y vidas.
function run_game()
    score = 0
    lives = 3
    local result = PHASE_PLAYING
    for n = 1, 2 do
        local m = arena.mark()                 -- empieza el nivel: abre una arena
        result = play_level(n)
        arena.release(m)                       -- termina el nivel: lo libera todo
        if result == PHASE_LOST then break end
    end
    won = (result == PHASE_CLEARED)
    return STATE_END
end

function run_end()
    local m = arena.mark()
    local digits = string.format("%06d", score)
    local headline = "GAME OVER"
    if won then headline = "YOU WIN" end
    local go = false
    while not go do
        read_pad()
        go = pad_start
        ioports.gpu.clear(0xFF000000)
        draw_big(headline, 110, 3)
        print_centered("SCORE", 190)
        print(290, 215, digits)
        print_centered("PRESS START", 280)
        end_frame()
    end
    arena.release(m)
    return STATE_TITLE
end

function main()
    local state = STATE_TITLE
    while true do
        if state == STATE_TITLE then
            state = run_title()
        elseif state == STATE_PLAY then
            state = run_game()
        else
            state = run_end()
        end
    end
end
```

</details>

## Compílalo

Desde `examples/scroller/`, con las DevTools de Vircon32 (`assemble`,
`packrom`, `png2vircon`, `wav2vircon`) y `v32lua` en tu `PATH` (mira
[02-installing.md](02-installing.es.md)):

```sh
python3 make_assets.py       # opcional: los recursos están en el repositorio (solo biblioteca estándar)
v32lua -o obj/scroller.asm scroller.lua
./Make.sh                    # en Windows: Make.bat
```

La primera ejecución de `v32lua` escribe `obj/scroller.asm`,
`obj/scroller.xml` y los scripts de compilación; `Make.sh` repite la
compilación, ensambla, convierte los dos PNG y los cinco WAV, y
empaqueta `bin/scroller.v32`. Los mapas de tiles no necesitan paso de
conversión: van incrustados en el programa. La indicación `--#gc arena`
está en el código fuente, así que los scripts no necesitan ninguna
opción; para una compilación comprobada, compila la primera vez con
`--gc-check` (`v32lua --gc-check -o obj/scroller.asm
scroller.lua`) y el `Make.sh` generado lo repite. `rm -rf bin obj Make.sh
Make.bat` lo limpia todo. Consulta [04-build-pipeline.md](04-build-pipeline.es.md).

Para vigilar el montón mientras se ejecuta el juego, con v32sim:

```sh
v32sim -r --fast --max-frames=3300 --input='START@60-62,A@100-3300' --heap=obj/scroller.asm bin/scroller.v32
```

(`-r` ejecuta sin detenerse en el prompt). `used` debería volver al
mismo valor en cada fotograma de un nivel, y bajar al final del nivel;
mira el [capítulo 13](13-memory-and-arenas.es.md#medir-el-montón).

Cada paso se compila igual desde su propia carpeta, por ejemplo
`cd steps/step7`. Las carpetas de los pasos **no se editan a mano**:
`steps/src/scroller.lua` es el original anotado, en el que una línea
`--@ N` abre un bloque que existe a partir del paso N (`--@ N-M`: solo en
los pasos N a M), `--@ end` lo cierra y una marca al final de una línea
se aplica a esa línea; `python3 steps/make_steps.py` escribe de
`steps/step1` a `steps/step8` y el juego terminado. Los listados de este
capítulo están recortados de esos archivos.

## Ideas para ampliarlo

* **Precalcula el suelo.** `ground_top` recorre una columna en cada
  fotograma para cada tanque. Construye un array con las 100 alturas del
  suelo al empezar el nivel, en la arena del nivel, y léelo en su lugar.
* **Un jefe** al final del nivel 2, con una barra de vida dibujada con
  `rectfill`.
* **Más tipos de enemigo**: un tipo de registro con sus propias
  funciones `update_` y `draw_`, un nuevo número de tipo en las oleadas,
  un nuevo pool.
* **Potenciadores** que sueltan los tanques: disparo doble, un escudo,
  velocidad.
* **Un récord** guardado en la tarjeta de memoria, como en
  [Snake](11-tutorial-snake.es.md#paso-8-un-récord-en-la-tarjeta-de-memoria),
  y mostrado en la pantalla de título.
* **Más niveles.** Un nivel es un mapa, una velocidad de desplazamiento
  y una lista de oleadas: un tercer nivel es un tercer CSV, un
  `--#tilemap` y una rama en `tile_at` y `draw_ground`, ya que un mapa
  tiene que nombrarse en el código fuente.
* **Diseñar en Tiled.** Dibuja un mapa, exporta la capa como CSV y
  mantén los números de tile iguales a los números de región.
* **Dos jugadores**, con `btn(id, 1)` y una segunda nave.

---

← [11. Tutorial: Snake](11-tutorial-snake.es.md) · [Índice](README.es.md) · [13. Memoria, arenas y el recolector de basura](13-memory-and-arenas.es.md) →
