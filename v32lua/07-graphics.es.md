[English](07-graphics.md) | **Español** | [Français](07-graphics.fr.md)

# 7. Gráficos

Vircon32 dibuja imágenes 2D: le das a la GPU una **textura** (una imagen grande guardada en el
cartucho), recortas **regiones** de ella (los sprites) y después le dices que dibuje una región en
una posición de la pantalla, con escala, rotación, tinte o mezcla opcionales. No hay motor de
tiles, ni paleta, ni lista de sprites: en cada fotograma borras la pantalla y dibujas todo lo que
quieres ver, de atrás hacia delante. v32lua te da tanto los puertos de la GPU en bruto como un
cómodo `spr()` por encima de ellos.

Este capítulo explica el modelo (texturas, regiones, puntos de anclaje), cómo definir regiones a
partir de una hoja de sprites, todas las formas de dibujar, cómo funcionan los colores, el tinte y
la mezcla, y qué significa en la práctica el presupuesto de píxeles.

Este documento describe v32lua `20270101-release`. Para las listas completas de argumentos consulta
[api/native-api.md](api/native-api.es.md) y el
[API.md](https://github.com/wedge1020/v32lua/blob/main/doc/API.md) original; para el hardware en sí,
consulta la [sección GPU](../asmref.es.md#gpu) de la referencia.

## Contenido

- [La visión general](#la-visión-general)
- [La pantalla](#la-pantalla)
- [Texturas](#texturas)
- [Regiones](#regiones)
- [Puntos de anclaje](#puntos-de-anclaje)
- [Definir muchas regiones](#definir-muchas-regiones)
- [Dibujar: spr() y los puertos en bruto](#dibujar-spr-y-los-puertos-en-bruto)
- [Colores](#colores)
- [Borrar la pantalla](#borrar-la-pantalla)
- [Tinte, fundidos y transparencia](#tinte-fundidos-y-transparencia)
- [Modos de mezcla](#modos-de-mezcla)
- [Rectángulos](#rectángulos)
- [Texto](#texto)
- [Orden de dibujo](#orden-de-dibujo)
- [El presupuesto de píxeles](#el-presupuesto-de-píxeles)
- [Juntándolo todo](#juntándolo-todo)

## La visión general

```mermaid
flowchart LR
    A["sheet.png<br/>(tu arte)"] -->|png2vircon| B["sheet.vtex"]
    B -->|packrom, a partir del XML| C["textura N<br/>en el cartucho"]
    C -->|"init(): escribir los puertos de región"| D["regiones 1..n<br/>(rectángulo + punto de anclaje)"]
    D -->|"spr(id, x, y)<br/>o ioports.gpu.draw()"| E["pantalla<br/>640 x 360"]
```

* `--#texture NAME "path/sheet.png"` en tu código fuente le dice al compilador que incluya la
  textura en el XML del cartucho y que cree la global `NAME` con su número de textura (0 para el
  primer `--#texture`, 1 para el siguiente, ...). Los scripts de compilación (o `png2vircon` a
  mano) convierten el PNG en el archivo `.vtex` que nombra el XML. Consulta el capítulo 4, que
  también trata [otros formatos de imagen](04-build-pipeline.es.md#otros-formatos-de-recursos-mediatovircon).
* La GPU no dibuja «una textura». Dibuja la **región** seleccionada en ese momento de la
  **textura** seleccionada en ese momento. Las regiones tienes que definirlas tú, una vez,
  normalmente en `init()`.
* Después, `spr(region, x, y, ...)` e `ioports.gpu.draw()` la dibujan.

## La pantalla

La pantalla mide **640 x 360** píxeles. El origen está **arriba a la izquierda**; x crece hacia la
derecha e y crece **hacia abajo**. Un dibujo puede empezar o extenderse fuera de la pantalla (se
recorta): las coordenadas se limitan a -1000..1640 en x y a -1000..1360 en y, así que los sprites
parcialmente fuera de pantalla no dan problemas.

La GPU muestrea las texturas con filtrado de **vecino más cercano**: el pixel art escalado sigue
nítido y nunca se emborrona.

## Texturas

Una textura es una imagen de hasta **1024 x 1024** píxeles que vive en la GPU, no en la RAM. Un
cartucho puede llevar hasta **256** texturas. Los archivos de origen son PNG con canal alfa; un
píxel totalmente transparente se omite y el alfa parcial se mezcla (consulta
[Mezcla](#modos-de-mezcla)).

Eliges la textura que usan las operaciones de región y de dibujo escribiendo su número:

```lua
--#texture SHEET "assets/sheet.png"
--#texture FONT  "assets/font.png"

function init()
    ioports.gpu.texture = SHEET        -- el NAME no es más que un número
end
```

La textura **-1** es la **textura de la BIOS** integrada en la consola, que contiene la fuente de
texto y algunas otras imágenes; no necesita `--#texture`. Consulta [Texto](#texto).

Agrupa los sprites relacionados en una sola hoja. Cambiar de textura solo cuesta una escritura en
un puerto, pero cada textura tiene su propio juego de regiones, así que menos hojas y más llenas
significan menos código de preparación. Coloca los sprites en una cuadrícula regular cuando
puedas: así las definiciones de regiones son un bucle (más abajo).

> [!NOTE]
> `spr()` **no** selecciona una textura. Dibuja la región *n* de la textura que esté seleccionada
> en ese momento. Fija `ioports.gpu.texture` antes de dibujar, y de nuevo cada vez que cambies de
> hoja. `print()` y `rectfill()` seleccionan una textura por su cuenta, pero después restauran tu
> selección.

## Regiones

Una **región** es un rectángulo de una textura más un punto de anclaje. Cada textura tiene sus
propias **4096 regiones**, numeradas de 0 a 4095, y cada región conserva sus ajustes cuando cambias
a otra textura y vuelves. Las regiones de una textura del cartucho no tienen contenido definido al
arrancar, así que una región que dibujes debe haberse definido antes.

Una región se define con seis escrituras en puertos, después de seleccionar la textura y el número
de región:

```lua
ioports.gpu.texture = SHEET
ioports.gpu.region  = 1        -- ranura de región 1 de SHEET (la que usa spr(1,...))
ioports.gpu.minX = 6           -- esquina superior izquierda, en píxeles de la textura
ioports.gpu.minY = 156
ioports.gpu.maxX = 58          -- esquina inferior derecha, INCLUIDA
ioports.gpu.maxY = 208
ioports.gpu.hotX = 6           -- punto de anclaje; consulta la siguiente sección
ioports.gpu.hotY = 156
```

Detalles que importan:

* **Los límites son inclusivos.** Una región de `minX = 0` a `maxX = 31` mide 32 píxeles de ancho.
  El ancho es `maxX - minX + 1`.
* **Todas las coordenadas están en píxeles de la textura**, desde la propia esquina superior
  izquierda de la textura (0, 0), incluido el punto de anclaje.
* **Si `min` es mayor que `max`, la región se refleja** en ese eje.
* **Escribir `minX` también fija `hotX` (y `minY` fija `hotY`)** al mismo valor, para que una
  región a la que olvides dar punto de anclaje se dibuje igualmente con su esquina superior
  izquierda en el punto de dibujo. Eso significa que **debes escribir `hotX` y `hotY` después de
  `minX` y `minY`**, o tu punto de anclaje se sobrescribe. Solo importa el orden de `min` antes de
  `hot`; las demás escrituras pueden ir en cualquier orden.

> [!WARNING]
> El punto de anclaje es un punto *de la textura*, no un desplazamiento desde la región. Para una
> región cuya esquina superior izquierda es (64, 32), el «centro» es `hotX = 64 + 16`,
> `hotY = 32 + 16`, no 16, 16. Si lo olvidas, el sprite se dibuja lejos de donde pediste, o fuera
> de la pantalla.

## Puntos de anclaje

El **punto de anclaje** (hotspot) es el punto de la región que se coloca exactamente en la
posición de dibujo `(x, y)`. También es el **pivote** para la escala y la rotación.

```text
 texture
 (0,0) +------------------------------>  x
       |
       |        minX,minY
       |           +----------------------+
       |           |                      |
       |           |           *  hotX,hotY   <- lands on (gpu.x, gpu.y)
       |           |                      |
       |           +----------------------+
       |                              maxX,maxY (inclusive)
       v
       y
```

¿Por qué no usar siempre la esquina superior izquierda? Porque el punto adecuado depende del
sprite:

| Sprite | Buen punto de anclaje | Por qué |
|---|---|---|
| Nave, pelota, cualquier cosa que rote o haga zoom | El centro | Gira y se escala en el sitio en lugar de balancearse alrededor de una esquina |
| Personaje de pie en el suelo | El centro inferior de los pies | `y` es la línea del suelo; voltear con un `scale_x` negativo refleja alrededor de los pies |
| Tile o elemento del HUD | Arriba a la izquierda | Las posiciones son coordenadas de maquetación |
| Mano que sujeta un arma | La empuñadura | El arma gira alrededor de la mano |

Con el punto de anclaje arriba a la izquierda, `spr(id, 100, 100)` pone el píxel superior
izquierdo del sprite en (100, 100). Con el punto de anclaje en el centro, pone ahí el centro del
sprite. La escala y el ángulo se aplican alrededor del punto de anclaje, así que una nave con el
punto de anclaje centrado y rotada con `spr(SHIP, 320, 180, 1, 1, 45)` gira en el sitio en
(320, 180), mientras que con el punto de anclaje arriba a la izquierda la misma llamada la haría
balancearse alrededor de su esquina.

## Definir muchas regiones

Una hoja de sprites suele ser una cuadrícula de celdas iguales, así que escribe una función
auxiliar una vez. Esta (del ejemplo de este capítulo) define `cols x rows` celdas con ids
consecutivos, con el punto de anclaje en un desplazamiento elegido dentro de cada celda:

```lua
-- Define una cuadrícula de regiones iguales con ids consecutivos desde first_id.
-- (x0, y0) es la esquina superior izquierda de la primera celda, w x h su tamaño.
-- El punto de anclaje es la esquina superior izquierda de la propia celda más
-- (hot_dx, hot_dy).  Devuelve el siguiente id libre.
local function grid_regions(first_id, x0, y0, w, h, cols, rows, hot_dx, hot_dy)
    local id = first_id
    for row = 0, rows - 1 do
        for col = 0, cols - 1 do
            local x = x0 + col * w
            local y = y0 + row * h
            ioports.gpu.region = id
            ioports.gpu.minX = x                 -- (esto también fija hotX ...)
            ioports.gpu.minY = y
            ioports.gpu.maxX = x + w - 1         -- los máximos son inclusivos
            ioports.gpu.maxY = y + h - 1
            ioports.gpu.hotX = x + hot_dx        -- ... así que fija hot DESPUÉS de min
            ioports.gpu.hotY = y + hot_dy
            id = id + 1
        end
    end
    return id
end

function init()
    ioports.gpu.texture = SHEET
    grid_regions(1,  0,  0, 32, 32, 4, 1, 16, 16)   -- cuatro fotogramas de 32x32, centrados
    grid_regions(16, 0, 64, 16, 16, 8, 1,  0,  0)   -- ocho tiles de 16x16, arriba a la izquierda
end
```

Así, los fotogramas de una animación tienen ids consecutivos, y elegir uno es aritmética:
`spr(1 + (frame // 8) % 4, x, y)`.

**Las funciones auxiliares de la biblioteca.** v32lua incluye
[`lib/video.lua`](https://github.com/wedge1020/v32lua/blob/main/lib/video.lua),
un port de las funciones de regiones de la biblioteca de C de Vircon32, que puedes incluir con
`--#include "video.lua"` (consulta los capítulos 2 y 15 para saber dónde vive la biblioteca). Cada
función se aplica a la textura y la región **seleccionadas en ese momento**:

| Función | Qué hace |
|---|---|
| `select_texture(id)`, `select_region(id)` | Escriben los dos puertos de selección. |
| `define_region(minX, minY, maxX, maxY, hotX, hotY)` | Los seis valores. |
| `define_region_topleft(minX, minY, maxX, maxY)` | Punto de anclaje arriba a la izquierda. |
| `define_region_center(minX, minY, maxX, maxY)` | Punto de anclaje en el centro, `(min + max) // 2`. |
| `define_region_matrix(firstId, firstMinX, firstMinY, firstMaxX, firstMaxY, firstHotX, firstHotY, elementsX, elementsY, gap)` | Una cuadrícula de regiones iguales con ids consecutivos, fila a fila, empezando por la celda superior izquierda; el punto de anclaje mantiene el mismo desplazamiento en cada celda. `gap` es el espacio entre celdas. |

También define las constantes `VIRCON32_BLEND_ALPHA`, `_ADD` y `_SUBTRACT` (0x20, 0x21, 0x22).
Incluirla añade estos nombres como globales. El editor de regiones del compilador de C exporta
llamadas con esta forma, y por eso existen estas funciones auxiliares.

## Dibujar: spr() y los puertos en bruto

### spr()

```text
spr(region, x, y [, scale_x [, scale_y [, angle [, color [, blend]]]]])
```

| Argumento | Por defecto | Significado |
|---|---|---|
| `region` | obligatorio | Número de región de la textura seleccionada. |
| `x`, `y` | obligatorios | Dónde va el **punto de anclaje**, en píxeles de pantalla. Se truncan a enteros. |
| `scale_x`, `scale_y` | 1 | Factores de zoom. Un valor negativo voltea la imagen en ese eje. |
| `angle` | 0 | Rotación en **grados**, alrededor del punto de anclaje. |
| `color` | `0xFFFFFFFF` | Color de multiplicación: tinte y alfa (consulta [Tinte](#tinte-fundidos-y-transparencia)). |
| `blend` | `"alpha"` | `"alpha"`, `"add"` o `"subtract"` (literal de cadena), o su número de 0x20 a 0x22. |

Deja de pasar argumentos para tomar los valores por defecto, o pasa `nil` para saltarte uno y
llegar a uno posterior: `spr(id, x, y, nil, nil, 45)` rota sin tocar la escala;
`spr(id, x, y, 1, 1, 0, nil, "add")` mezcla sin teñir.

Cada llamada elige la más barata de las cuatro órdenes de dibujo de la GPU según los **valores** de
la escala y el ángulo en tiempo de ejecución:

| Escala | Ángulo | Orden de la GPU | Coste extra en píxeles |
|---|---|---|---|
| 1, 1 | 0 | dibujo simple | ninguno |
| distinta de 1, 1 | 0 | con zoom | +15 % |
| 1, 1 | distinto de 0 | rotado | +25 % |
| distinta de 1, 1 | distinto de 0 | rotozoom | +15 % y +25 % |

Así que escribir `spr(id, x, y, 1, 1, 0)` es tan barato como `spr(id, x, y)`; lo que cuenta son
los valores reales.

Otros datos:

* **Sentido de la rotación.** Un ángulo positivo gira el sprite **en el sentido de las agujas del
  reloj** en pantalla (y apunta hacia abajo), y `spr()` recibe **grados**: el entorno de ejecución
  multiplica por pi/180 antes de escribir el ángulo de dibujo de la GPU, que está en radianes (por
  eso `ioports.gpu.angle` recibe radianes y `spr()` grados). Comprobado en v32sim con un sprite
  cuyo borde superior es blanco y el derecho rojo: con `spr(0, x, y, 1, 1, 90)` el borde blanco
  queda a la derecha y el rojo abajo. Si un sprite gira al revés de lo que quiere tu juego, cambia
  el signo del ángulo.
* `spr()` escribe el color de multiplicación y el modo de mezcla en **cada** llamada, así que un
  tinte o una mezcla nunca se filtran al siguiente `spr()`. No reinicia los puertos de escala ni
  de ángulo, que solo usan las órdenes con zoom/rotación.
* `spr()` siempre llama a una rutina interna; no se expande en línea, así que un dibujo cuesta un
  poco de CPU además de píxeles.
* No devuelve nada.

### Los puertos en bruto

`spr()` es un envoltorio sobre estos puertos, en los que puedes escribir directamente (para un
dibujo que repite la misma región muchas veces, o para reutilizar un ajuste):

| Puerto | Significado |
|---|---|
| `ioports.gpu.texture`, `.region` | Selección |
| `ioports.gpu.x`, `.y` | Posición de dibujo (enteros; los floats se truncan) |
| `ioports.gpu.scaleX`, `.scaleY` | Zoom (float) |
| `ioports.gpu.angle` | Rotación en **radianes** (float), positiva en el sentido de las agujas del reloj |
| `ioports.gpu.multiply` | Color de multiplicación |
| `ioports.gpu.blending` | Modo de mezcla |
| `ioports.gpu.draw([mode])` | Lanza el dibujo: `"draw"` (por defecto), `"zoom"`, `"rotate"`, `"rotozoom"` (o de 0 a 3) |

```lua
ioports.gpu.region = GEM
ioports.gpu.x = 560
ioports.gpu.y = 200
ioports.gpu.angle = system.frames() * 0.05     -- radianes
ioports.gpu.draw("rotate")                     -- solo rotación; la escala se ignora
```

El modo de `draw()` no se adivina: elige el que corresponda al estado que fijaste. `"zoom"` usa
`scaleX`/`scaleY`, `"rotate"` usa `angle`, `"rotozoom"` usa ambos, y `"draw"` los ignora. Los
puertos son persistentes, así que una escala que fijes se mantiene hasta que la cambies.

## Colores

Los colores son palabras de 32 bits en el orden **`0xAABBGGRR`**: alfa en el byte alto, después
azul, verde y rojo como el byte *más bajo*. Por tanto, el orden de lectura habitual «RGBA» aparece
invertido en un literal hexadecimal:

| Color | Literal |
|---|---|
| Negro opaco | `0xFF000000` |
| Blanco opaco | `0xFFFFFFFF` |
| Rojo opaco | `0xFF0000FF` |
| Verde opaco | `0xFF00FF00` |
| Azul opaco | `0xFFFF0000` |
| Blanco semitransparente | `0x80FFFFFF` |

Rara vez los escribirás a mano. El compilador ofrece:

| Forma | Uso |
|---|---|
| un **literal** numérico (`0xFF003366`) | Exacto; se pliega al compilar. |
| `rgba(r, g, b [, a])` | Componentes de 0 a 255 (limitados y truncados); el alfa vale 255 por defecto. Se pliega al compilar cuando todos son literales. Recibe los componentes en orden natural, así que nunca piensas en el orden de los bytes. |
| `color(n)` | Un número que contiene un color empaquetado (calculado, o leído de una tabla de colores), convertido en la palabra en bruto. |
| `hex("0xAABBGGRR")` | Un literal de cadena con dígitos hexadecimales como la palabra exacta. |

`rgba()`, `color()` y `hex()` devuelven una **palabra en bruto**, no un número de Lua corriente.
Pasarla a `spr()`, `rect()`, `rectfill()`, `ioports.gpu.clear()` o a un puerto de color siempre es
correcto. Ten cuidado al guardarla o compararla: algunos colores parecen `nil` o una tabla
(consulta el [capítulo 5](05-lua-on-vircon32.es.md#palabras-de-color-en-bruto-y-la-advertencia-sobre-nil)).
El modismo seguro es guardar `r, g, b, a` como números y llamar a `rgba()` en el punto de uso:

```lua
spr(GLOW, x, y, 3, 3, 0, rgba(255, 180, 60, pulse), "add")   -- pulse cambia en cada fotograma
```

Dos límites de precisión que conviene conocer:

* Una *variable* que contiene un color como `0xFF003366` es un float32, que solo conserva 24 bits
  significativos; los colores con alfa `0xFF` y pocos bits bajos distintos suelen sobrevivir, pero
  otros (`0x802040FF`) se redondean. Cuando importen los bits exactos, usa `rgba()` o un literal.
* Escribir en un puerto de color un *número que no es un literal* (o pasarlo como `color`) lo
  convierte en entero y lo usa como la palabra, con un aviso del compilador. Rara vez es lo que
  querías.

## Borrar la pantalla

`ioports.gpu.clear()` rellena la pantalla con el color de borrado. Normalmente se llama lo primero
en cada fotograma (el arnés no lo hace). El color sale de `ioports.gpu.bgcolor` (inicialmente
negro opaco), o puedes fijarlo en la misma llamada:

```lua
ioports.gpu.bgcolor = 0xFF003366     -- se fija una vez, en init()
ioports.gpu.clear()                  -- borra con él

ioports.gpu.clear("black")           -- predefinidos: "black" "white" "blue" "red" "green"
ioports.gpu.clear(0xFF202020)        -- literal empaquetado
ioports.gpu.clear(32, 32, 32)        -- componentes r, g, b [, a]
ioports.gpu.clear(rgba(16, 16, 48))  -- palabra empaquetada
```

Un borrado cuesta media pantalla de píxeles. Se dibuja con el **modo de mezcla activo**, así que un
borrado con un color translúcido (o con suma/resta activa) se mezcla con lo que ya hay en lugar de
sustituirlo: `ioports.gpu.clear(0, 0, 0, 40)` al principio de un fotograma deja estelas que se
desvanecen, un desenfoque de movimiento barato.

## Tinte, fundidos y transparencia

Cada píxel dibujado se multiplica, componente a componente, por el **color de multiplicación**
(`ioports.gpu.multiply`, o el `color` de `spr()`). El blanco (`0xFFFFFFFF`) deja la imagen igual.

* **Tinte:** un sprite blanco (o en escala de grises) multiplicado por un color se vuelve de ese
  color. Por eso el sprite de bloque del ejemplo es blanco: una sola imagen sirve para cualquier
  color.
* **Fundido / transparencia:** el componente alfa escala el propio alfa del sprite.
  `rgba(255, 255, 255, 128)` lo dibuja más o menos semitransparente; anima el 128 para hacer un
  fundido.
* **Oscurecer:** `rgba(128, 128, 128)` reduce a la mitad cada color.

```lua
spr(id, x, y, 1, 1, 0, rgba(255, 90, 90))           -- tinte rojo
spr(id, x, y, 1, 1, 0, rgba(255, 255, 255, alpha))  -- fundido con alfa 0..255
rectfill(0, 0, 639, 359, rgba(0, 0, 0, fade))        -- funde toda la pantalla a negro
```

`ioports.gpu.multiply` es estado persistente de la GPU. `spr()` lo sobrescribe en cada llamada,
`rectfill()` y `rect()` lo fijan y lo restauran ellos mismos, pero `print()` y el
`ioports.gpu.draw()` en bruto usan lo que contenga en ese momento. Para dibujar texto en color:

```lua
ioports.gpu.multiply = rgba(255, 220, 0)
print(10, 4, "SCORE")
ioports.gpu.multiply = 0xFFFFFFFF      -- y se restaura
```

## Modos de mezcla

Cómo se combina un píxel dibujado con lo que ya hay en pantalla. Para un píxel de origen `S` (el
color de la textura por el color de multiplicación) con alfa `A`, sobre un píxel de pantalla `D`:

| Modo | Por componente | Aspecto |
|---|---|---|
| `"alpha"` (por defecto) | `S*A + D*(1-A)` | Transparencia normal |
| `"add"` | `D + S*A` | Aclara: brillos, luz, fuego, chispas |
| `"subtract"` | `D - S*A` | Oscurece: sombras, luz «negativa» |

Los resultados se limitan de 0 a 255. Dónde fijar el modo:

```lua
spr(id, x, y, 1, 1, 0, nil, "add")        -- por llamada (un literal de cadena, o 0x21)

ioports.gpu.blending("add")               -- puerto en bruto, la forma de llamada necesita un literal
ioports.gpu.blending = mode               -- puerto en bruto, asignación: un número 0x20..0x22
```

Como `spr()` escribe el modo de mezcla en cada llamada, un modo fijado con
`ioports.gpu.blending(...)` lo sustituye la siguiente llamada a `spr()`; el ajuste en bruto importa
para lo que *no* lo escribe: las llamadas en bruto a `ioports.gpu.draw()`, `rect()`/`rectfill()`
(que «lo dejan como está»), el borrado y `print()`. El modo es también lo que usa un borrado
translúcido (ver arriba).

## Rectángulos

```lua
rect(x1, y1, x2, y2 [, color])        -- contorno de 1 píxel
rectfill(x1, y1, x2, y2 [, color])    -- relleno
```

Los dos puntos son esquinas opuestas, **ambas incluidas**, en cualquier orden:
`rectfill(10, 20, 19, 24)` cubre 10 x 5 píxeles. Las coordenadas se redondean hacia abajo.
`color` es una palabra empaquetada, como en `spr()` (por defecto blanco opaco); un color con alfa
por debajo de 255 se mezcla con el modo de mezcla actual.

Dibujan con la región 256 de la textura de la BIOS, un único píxel blanco que define la BIOS,
escalado al tamaño, así que **no necesitan arte ni añaden nada al cartucho**. `rectfill` es un
dibujo; `rect` son hasta cuatro. Ambos restauran después el estado de la GPU (textura, región,
color de multiplicación, escala), así que puedes llamarlos en cualquier sitio. Un rectángulo
relleno cuesta su área en píxeles (más la penalización del zoom), así que un `rectfill` de
pantalla completa cuesta una pantalla entera.

## Texto

```lua
print(x, y, value)
```

`print` dibuja `value` (convertido en cadena si no lo es) con la fuente de la BIOS, con la esquina
**superior izquierda** del primer carácter en el píxel `(x, y)`. Notas:

* Cada carácter mide **10 x 20** píxeles y el texto avanza 10 píxeles por carácter. Por tanto, la
  pantalla tiene 64 columnas por 18 filas de texto.
* No interpreta `\n`; coloca tú cada línea con una `y` nueva.
* La fuente es el juego de caracteres de la BIOS (códigos parecidos a Windows-1252). Consulta la
  [fuente de la BIOS](../asmref.es.md#fuente-de-la-bios) en la referencia para ver los glifos.
* Guarda y restaura la textura y la región seleccionadas.
* Dibuja con el color de multiplicación y el modo de mezcla actuales, así que puedes
  [teñirlo](#tinte-fundidos-y-transparencia) fijando `ioports.gpu.multiply`.
* Pasar un número lo dibuja directamente sin reserva permanente; concatenar (`"Score " .. n`)
  reserva una cadena nueva cada vez que se ejecuta (capítulo 5).

Como la fuente no es más que una textura, puedes usarla tú mismo: selecciona la textura -1, y la
región *n* es el código de carácter *n*. Eso te da texto escalado, rotado o teñido con el mismo
`spr()` que usas para todo lo demás:

```lua
ioports.gpu.texture = -1
spr(86, 40, 130, 4, 4)         -- 'V' (código 86) a cuatro veces su tamaño
spr(51, 80, 130, 4, 4)         -- '3'
spr(50, 120, 130, 4, 4)        -- '2'
ioports.gpu.texture = SHEET    -- de vuelta a tu propia hoja
```

Para una fuente propia, pon los glifos en tu propia textura, define una región por carácter (una
cuadrícula, como arriba) y escribe un pequeño bucle que llame a `string.byte` y a `spr`.

## Orden de dibujo

No hay búfer de profundidad ni sistema de capas. La GPU dibuja en el orden en que lanzas las
órdenes, y cada dibujo tapa lo que ya hay. Es el **algoritmo del pintor**: dibuja primero el fondo,
después los objetos de atrás hacia delante y por último el HUD. El ejemplo lo hace en este orden:
borrado, tiles, franja, orbes, brillo, nave, gema giratoria, texto grande, panel del HUD, texto del
HUD.

De esto se siguen dos cosas. Los sprites superpuestos cuestan su área completa cada vez, así que
mucho sobredibujado (una pantalla de partículas sobre un fondo del tamaño de la pantalla) gasta el
presupuesto rápidamente. Y como un dibujo es definitivo una vez lanzado, todo lo que deba aparecer
*encima* de otra cosa tiene que dibujarse *después*; ordena tú mismo tu lista de objetos por
profundidad si lo necesitas.

## El presupuesto de píxeles

En cada fotograma la GPU puede dibujar **2.073.600 píxeles** (nueve pantallas completas), y cada
orden gasta de ahí:

| Operación | Coste en píxeles |
|---|---|
| Dibujo simple | ancho x alto de la región, con cada lado limitado al tamaño de la pantalla (640 x 360) |
| Dibujo con zoom | (ancho x scale_x) x (alto x scale_y), y después x 1,15 |
| Dibujo rotado | ancho x alto x 1,25 |
| Dibujo con rotozoom | tamaño escalado x 1,40 |
| `ioports.gpu.clear()` | media pantalla, 115.200 |
| `rectfill(...)` | su área, x 1,15 (es un dibujo con zoom) |

Cuando se agota el presupuesto, `ioports.gpu.pixels` se lee como -1 y las órdenes siguientes de
ese fotograma no dibujan **nada**: desaparece lo último de tu orden de dibujo. Normalmente es el
HUD, lo que es una buena razón para medir en lugar de adivinar. El capítulo 6 muestra cómo leer el
medidor; el ejemplo de este capítulo lo muestra en pantalla. Leyéndolo y haciendo un poco de
aritmética:

* Un sprite de 32 x 32 son 1.024 píxeles; el presupuesto entero da para unos 2.000.
* Un fondo de pantalla completa son 230.400 píxeles; dos capas de pantalla completa y un borrado
  usan algo más de un cuarto de fotograma.
* Un sprite de 100 x 100 escalado 3x son 90.000 x 1,15, unos 104.000 píxeles; unos veinte de esos
  llenarían el presupuesto.

El coste es el **tamaño de la región dibujada**, con su ancho limitado a 640 y su alto a 360, caiga
donde caiga el dibujo: la GPU no cobra menos por la parte que queda fuera de la pantalla
(comprobado en el código fuente oficial de la GPU, `VirconGPU.cpp`: multiplica `min(width, 640)`
por `min(height, 360)`, y por los factores de escala y rotación, sin mirar la posición). Un sprite
que está medio fuera de la pantalla cuesta lo mismo que uno totalmente dentro; solo se limita una
región mayor que la pantalla. La imagen se recorta, la factura no.

## Juntándolo todo

[`examples/ch07-graphics/`](examples/ch07-graphics/) contiene un programa que usa todo lo anterior,
con una pequeña hoja de sprites generada:

* [`make_assets.py`](examples/ch07-graphics/make_assets.py) escribe `assets/sheet.png`
  (128 x 96) usando solo Python y Pillow. El PNG generado está incluido en el repositorio, así que
  no necesitas ejecutarlo. Distribución: cuatro fotogramas de un orbe que palpita (32 x 32), una
  nave, un brillo, un bloque blanco y una gema (32 x 32 cada uno), y ocho tiles de 16 x 16.
* [`sprites.lua`](examples/ch07-graphics/sprites.lua) define las regiones con una función
  auxiliar `grid_regions()` y después, en cada fotograma, dibuja: una tira de tiles, una franja
  brillante con el mismo orbe animado de seis formas distintas (simple, con zoom, teñido,
  translúcido, aditivo, sustractivo), un brillo aditivo que palpita bajo una nave que mueves con
  la cruceta, rotas con L y R y escalas con A y B, una gema rotada mediante los puertos en bruto,
  un gran "V32" con la fuente de la BIOS, y un HUD translúcido con texto teñido y un medidor de
  píxeles en directo.

Compílalo de la forma habitual (capítulo 4), o simplemente compila para comprobarlo:

```sh
cd examples/ch07-graphics
v32lua --no-build-scripts -o obj/sprites.asm sprites.lua
png2vircon assets/sheet.png -o obj/sheet.vtex     # lo que espera el XML
```

<details>
<summary>Listado: sprites.lua</summary>

```lua
--#title "Graphics tour (chapter 7)"
--#version "1.0"
--#texture SHEET "assets/sheet.png"

-- Ids de región en SHEET (consulta make_assets.py para la distribución de la hoja).
local ORB   = 1      -- 1..4  cuatro fotogramas de animación, 32 x 32
local SHIP  = 5      -- 5 nave, 6 brillo, 7 bloque, 8 gema, 32 x 32
local GLOW  = 6
local GEM   = 8
local TILE0 = 16     -- 16..23 ocho tiles de 16 x 16

local function grid_regions(first_id, x0, y0, w, h, cols, rows, hot_dx, hot_dy)
    local id = first_id
    for row = 0, rows - 1 do
        for col = 0, cols - 1 do
            local x = x0 + col * w
            local y = y0 + row * h
            ioports.gpu.region = id
            ioports.gpu.minX = x                 -- (esto también fija hotX ...)
            ioports.gpu.minY = y
            ioports.gpu.maxX = x + w - 1         -- los máximos son inclusivos
            ioports.gpu.maxY = y + h - 1
            ioports.gpu.hotX = x + hot_dx        -- ... así que fija hot DESPUÉS de min
            ioports.gpu.hotY = y + hot_dy
            id = id + 1
        end
    end
    return id
end

local ship_x, ship_y = 320, 200
local ship_angle, ship_zoom = 0, 1
local spent = 0                  -- píxeles gastados en el fotograma anterior

function init()
    ioports.gpu.bgcolor = 0xFF182030
    ioports.gpu.texture = SHEET
    grid_regions(ORB,   0,  0, 32, 32, 4, 1, 16, 16)   -- orbes, centrados
    grid_regions(SHIP,  0, 32, 32, 32, 4, 1, 16, 16)   -- nave, brillo, bloque, gema
    grid_regions(TILE0, 0, 64, 16, 16, 8, 1,  0,  0)   -- tiles, anclaje arriba a la izquierda
end

function game_loop()
    local t = system.frames()

    -- controles
    if btn(0) then ship_x = ship_x - 3 end
    if btn(1) then ship_x = ship_x + 3 end
    if btn(2) then ship_y = ship_y - 3 end
    if btn(3) then ship_y = ship_y + 3 end
    if btn(9)  then ship_angle = ship_angle - 3 end     -- L
    if btn(10) then ship_angle = ship_angle + 3 end     -- R
    if btn(5) and ship_zoom < 4   then ship_zoom = ship_zoom + 0.05 end   -- A
    if btn(6) and ship_zoom > 0.5 then ship_zoom = ship_zoom - 0.05 end   -- B
    ship_angle = ship_angle % 360

    -- dibujo: algoritmo del pintor, de atrás hacia delante
    ioports.gpu.clear()                                  -- 0,5 pantallas de píxeles

    for i = 0, 39 do
        spr(TILE0 + i % 8,       i * 16, 344)
        spr(TILE0 + (i + 3) % 8, i * 16, 328)
    end

    rectfill(0, 36, 639, 100, rgba(200, 160, 40))
    local f = ORB + (t // 8) % 4                         -- fotograma de animación 1..4
    spr(f,  50, 68)                                      -- simple
    spr(f, 130, 68, 2, 2)                                -- zoom
    spr(f, 210, 68, 1, 1, 0, rgba(255, 90, 90))          -- tinte rojo
    spr(f, 290, 68, 1, 1, 0, rgba(255, 255, 255, 110))   -- 43 % opaco
    spr(f, 370, 68, 1, 1, 0, nil, "add")                 -- mezcla aditiva
    spr(f, 450, 68, 1, 1, 0, nil, "subtract")            -- mezcla sustractiva

    local pulse = 128 + 100 * math.sin(t * 0.08)
    spr(GLOW, ship_x, ship_y, 3, 3, 0, rgba(255, 180, 60, pulse), "add")
    spr(SHIP, ship_x, ship_y, ship_zoom, ship_zoom, ship_angle)

    ioports.gpu.region = GEM
    ioports.gpu.x = 560
    ioports.gpu.y = 200
    ioports.gpu.angle = t * 0.05
    ioports.gpu.draw("rotate")

    ioports.gpu.texture = -1
    spr(86, 40, 130, 4, 4)                               -- V
    spr(51, 80, 130, 4, 4)                               -- 3
    spr(50, 120, 130, 4, 4)                              -- 2
    ioports.gpu.texture = SHEET

    rectfill(0, 0, 639, 27, rgba(0, 0, 0, 160))
    ioports.gpu.multiply = rgba(255, 220, 0)             -- tiñe el texto
    print(10, 4, "ANGLE")
    ioports.gpu.multiply = 0xFFFFFFFF                    -- y lo restaura
    print(80, 4, ship_angle)
    print(200, 4, "PIXELS")
    print(280, 4, spent)

    spent = 2073600 - ioports.gpu.pixels                 -- se muestra en el siguiente fotograma
end
```

</details>

Comportamiento esperado: una pantalla gris azulada oscura con una doble fila de tiles a lo largo
de la parte inferior; una franja amarilla cerca de la parte superior con seis orbes azules que
palpitan a la vez, los del medio teñidos, translúcidos y dibujados de forma aditiva y sustractiva
sobre la franja; una nave en forma de flecha roja y blanca con un brillo naranja que palpita, que
puedes mover, girar y escalar; una gema que gira a la derecha; "V32" en letras grandes a la
izquierda; y una franja oscura en la parte superior con `ANGLE`, el ángulo de la nave en grados,
`PIXELS` y el gasto de píxeles del fotograma anterior.

Cosas que probar: oculta el brillo y observa la nave; cambia el punto de anclaje de la nave de
(16, 16) a (0, 0) en la llamada a `grid_regions` y mira cómo se balancea alrededor de su esquina;
sustituye el `ioports.gpu.clear()` simple por `ioports.gpu.clear(0, 0, 0, 40)` para obtener una
estela de desenfoque de movimiento.

---

← [6. Bucle de juego y temporización](06-game-loop-and-timing.es.md) · [Índice](README.es.md) · [8. Entrada](08-input.es.md) →
