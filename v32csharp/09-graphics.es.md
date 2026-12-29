[English](09-graphics.md) | **Español** | [Français](09-graphics.fr.md)

# 9. Gráficos

La consola dibuja de una sola manera: copia rectángulos de las texturas a la pantalla, escalados, girados y teñidos por el camino. No hay un `SpriteBatch` que abrir y cerrar, ni un objeto sprite: seleccionas una textura y una región, y dibujas. Este capítulo trata de las regiones y sus puntos de anclaje, las formas de dibujar una, los colores y la mezcla, el texto y los mapas de baldosas con desplazamiento y cámara. Los ejemplos están en [examples/ch09-graphics/](examples/ch09-graphics/).

![Una manzana normal, grande y ancha; una cara normal y reflejada; caras giradas sobre su centro y su esquina; seis piezas de cuerpo teñidas y una cara translúcida; cuadrados superpuestos en colores sumados y restados; texto en blanco y amarillo sobre una caja translúcida](images/ch09-graphics.png)

## Contenido

- [La pantalla](#la-pantalla)
- [Texturas y regiones](#texturas-y-regiones)
- [El punto de anclaje](#el-punto-de-anclaje)
- [Dibujar una región](#dibujar-una-región)
- [Colores y tinte](#colores-y-tinte)
- [Mezcla](#mezcla)
- [Rectángulos y texto](#rectángulos-y-texto)
- [Estado que se conserva](#estado-que-se-conserva)
- [Mapas de baldosas](#mapas-de-baldosas)
- [Una cámara](#una-cámara)
- [Lo que cuestan las dos formas](#lo-que-cuestan-las-dos-formas)

## La pantalla

640 x 360 píxeles, con (0, 0) arriba a la izquierda, x hacia la derecha e y **hacia abajo**. `Video.ScreenWidth` y `Video.ScreenHeight` son esos números. `Video.ClearScreen(color)` pinta toda la pantalla, normalmente lo primero del dibujo, y todo lo que venga después se dibuja encima en orden.

## Texturas y regiones

Una **textura** es un PNG del cartucho, nombrado por una línea de cartucho:

```csharp
#texture Sheet "assets/snake.png"
```

`Sheet` es un `int`, el número de la textura: 0 para el primer `#texture`, 1 para el siguiente. Una textura puede medir hasta 1024 x 1024 píxeles. Pon muchas imágenes pequeñas en una sola textura, una hoja, en vez de una imagen por archivo.

Una **región** es un rectángulo numerado de una textura. Cada textura tiene las suyas, hasta 4096, y los números los eliges tú, así que ponles nombre:

```csharp
// region numbers of Sheet: the program chooses them
const int Head = 0, Body = 1, Tail = 2, Apple = 3, Corner = 4;

static void DefineRegions()
{
    Video.SelectTexture(Sheet);
    // four 20x20 pictures, 4 pixels apart, hotspot in the middle of each
    Video.DefineRegionMatrix(Head, 0, 0, 19, 19, 10, 10, 4, 1, 4);
    // the head again, with its hotspot in its top left corner
    Video.SelectRegion(Corner);
    Video.DefineRegionTopLeft(0, 0, 19, 19);
}
```

Las esquinas son el primer y el último píxel, **ambos incluidos**: `0, 0, 19, 19` mide 20 x 20. Todo esto actúa sobre lo seleccionado: `SelectTexture`, después `SelectRegion`, y entonces definir o dibujar.

| Llamada | Define |
|---|---|
| `DefineRegion(minX, minY, maxX, maxY, hotspotX, hotspotY)` | la región seleccionada, con el anclaje donde digas |
| `DefineRegionTopLeft(minX, minY, maxX, maxY)` | anclaje en la esquina superior izquierda |
| `DefineRegionCenter(minX, minY, maxX, maxY)` | anclaje en el centro |
| `DefineRegionMatrix(first, minX, minY, maxX, maxY, hotspotX, hotspotY, across, down, gap)` | una cuadrícula de regiones iguales, numeradas fila a fila desde `first` |

## El punto de anclaje

El punto de anclaje (*hotspot*) es el punto de la región que cae en la posición donde dibujas, y el punto alrededor del que gira y se escala. Se da **en coordenadas de la textura**, como las esquinas, y no contado desde la esquina de la región: el centro de la región que va de (24, 0) a (43, 19) es (34, 10). `DefineRegionMatrix` toma el anclaje de la primera región y lo desplaza junto con cada rectángulo.

| Uso | Punto de anclaje |
|---|---|
| una pelota, una nave, todo lo que gira o se coloca por su centro | el centro |
| una baldosa de un mapa, una cifra, todo lo que va en una cuadrícula | arriba a la izquierda |
| un personaje de pie en el suelo | el centro de sus pies |

## Dibujar una región

`Video.DrawRegionAt(x, y)` dibuja la región seleccionada tal cual. Las demás llamadas añaden una escala, un ángulo o ambos:

| Llamada | Usa |
|---|---|
| `DrawRegionAt(x, y)` | nada más |
| `DrawRegionZoomedAt(x, y)` | la escala de `SetDrawingScale(scaleX, scaleY)` |
| `DrawRegionRotatedAt(x, y)` | el ángulo de `SetDrawingAngle(radians)` |
| `DrawRegionRotozoomedAt(x, y)` | ambos |

Fijar una escala o un ángulo no afecta a una llamada que no lo usa: después de `SetDrawingScale(3, 3)`, `DrawRegionAt` sigue dibujando a tamaño 1. [graphics.cs](examples/ch09-graphics/graphics.cs) envuelve el caso escalado en un método:

```csharp
static void Zoomed(int region, int x, int y, float scaleX, float scaleY)
{
    Video.SelectRegion(region);
    Video.SetDrawingScale(scaleX, scaleY);
    Video.DrawRegionZoomedAt(x, y);
}
```

Una **escala negativa refleja**: `-3, 3` es tres veces mayor y volteada de izquierda a derecha, así que una nave que mira a la izquierda no necesita imagen propia.

El ángulo va en radianes y el positivo gira en el sentido de las agujas del reloj en la pantalla. Una región gira alrededor de su punto de anclaje, cosa que el ejemplo muestra con una misma imagen definida dos veces:

```csharp
Video.SetDrawingAngle(angle);
Video.SelectRegion(Head);
Video.SetDrawingScale(3, 3);
Video.DrawRegionRotozoomedAt(80, 160);
Video.SelectRegion(Corner);
Video.DrawRegionRotozoomedAt(200, 160);
Video.FillRect(198, 158, 4, 4, Color.Yellow);       // the hotspot
Video.SelectRegion(Tail);
Video.DrawRegionRotatedAt(280, 160);
```

## Colores y tinte

Un color es un `int`. `Color.RGB(r, g, b)` crea uno opaco, `Color.RGBA(r, g, b, a)` uno con alfa (0 invisible, 255 opaco), `Color.GrayLevel(n)` un gris, y `Color` tiene nombres para los habituales (`Color.White`, `Color.Yellow`, `Color.Orange`, ...). `Color` no es un struct con propiedades `R`, `G`, `B` como en XNA.

`Video.SetMultiplyColor(color)` multiplica por ese color cada píxel que se dibuje a partir de entonces. El blanco deja la imagen como está, un color tiñe una imagen blanca exactamente de ese color, y un alfa menor que 255 la hace translúcida:

```csharp
// the multiply color tints what is drawn after it
for (int i = 0; i < 6; i++)
{
    Video.SetMultiplyColor(Color.RGB(40 * i, 255 - 30 * i, 120 + 20 * i));
    Zoomed(Body, 350 + 34 * i, 160, 1.5f, 1.5f);
}
Video.SetMultiplyColor(Color.RGBA(255, 255, 255, 80));    // mostly see-through
Zoomed(Head, 580, 160, 3, 3);
Video.SetMultiplyColor(Color.White);
```

Por eso las hojas de esta serie son casi todas blancas: una imagen sirve de dos palas, o de serpiente que cambia de tono de la cabeza a la cola. Un tinte solo puede oscurecer: sobre la manzana roja, cualquier tinte que no sea blanco da una manzana más oscura.

## Mezcla

`Video.SetBlendingMode` elige cómo se une un píxel dibujado con el que tiene debajo:

| Modo | Resultado | Uso |
|---|---|---|
| `Blending.Alpha` | lo cubre, según el alfa (el inicial) | todo lo normal |
| `Blending.Add` | suma los dos colores, más claro | fuego, láseres, resplandores |
| `Blending.Subtract` | resta de lo que hay, más oscuro | sombras, efectos de color |

```csharp
Video.SetBlendingMode(Blending.Add);
Video.FillRect(40, 240, 70, 70, Color.RGB(200, 0, 0));
Video.FillRect(75, 260, 70, 70, Color.RGB(0, 200, 0));
Video.FillRect(110, 240, 70, 70, Color.RGB(0, 0, 200));
Video.SetBlendingMode(Blending.Alpha);
```

## Rectángulos y texto

`Video.FillRect(x, y, width, height, color)` rellena un rectángulo. No necesita ninguna textura tuya. Sirve para paredes, barras, tableros y, con un color translúcido, para oscurecer la pantalla detrás de un menú de pausa.

`Video.Print(x, y, text)` escribe con la fuente propia de la consola, de 10 x 20 píxeles por carácter, en una posición en píxeles. Tiene un solo tamaño; su color es el color de multiplicación:

```csharp
Video.FillRect(400, 240, 200, 90, Color.RGBA(255, 80, 80, 128));
Video.Print(420, 250, "Video.Print");
Video.SetMultiplyColor(Color.Yellow);
Video.Print(420, 280, "in yellow");
Video.SetMultiplyColor(Color.White);
```

Para centrar una línea, resta la mitad de su anchura: `(Video.ScreenWidth - 10 * text.Length) / 2`. `Console.Write` es la otra forma de mostrar texto, en una pantalla de 80 x 24 dibujada sobre la imagen: buena para herramientas y depuración. Un juego dibuja sus palabras con `Video.Print`, como parte de la imagen.

## Estado que se conserva

La textura y la región seleccionadas, el color de multiplicación, la escala, el ángulo y el modo de mezcla son ajustes de la GPU, y cada uno conserva su valor hasta que algo lo cambia, también de un fotograma a otro. Dos costumbres evitan sorpresas:

- Devuelve a su sitio lo que hayas cambiado (`SetMultiplyColor(Color.White)`, `SetBlendingMode(Blending.Alpha)`).
- `Video.FillRect` y `Video.Print` no requieren ese cuidado: dejan como estaban tu textura, tu región y tu tinte seleccionados.

## Mapas de baldosas

Un nivel es una cuadrícula de baldosas. Dibújalo en [Tiled](https://www.mapeditor.org) y nombra una de sus capas:

```csharp
#texture Tiles "assets/room.png"
#tilemap Level "assets/level.tmx"
```

`Level[y, x]` es la baldosa de la fila `y`, columna `x`, ambas desde 0, con la fila de arriba primero. `Level_WIDTH` y `Level_HEIGHT` son el tamaño en baldosas y `Level_TILE_WIDTH` y `Level_TILE_HEIGHT` el tamaño de una baldosa en píxeles, todos constantes. Las baldosas se cuentan desde 0 y un hueco vacío es también 0, así que deja vacía la primera baldosa de la imagen del conjunto. El mapa se queda en la ROM del cartucho: es de solo lectura, y no es un `int[,]`, así que no se puede pasar a un método ni recorrer con `foreach`. `#tilemap Walls "assets/level.tmx" "walls"` lee la capa con ese nombre.

**Un `.vmap` en `#tilemap`.** `#tilemap` también admite un `.vmap`, con el ancho del mapa en tiles detrás del archivo y, si quieres, el alto (necesita v32csharp y v32cc `20261229-dev` o posteriores): `#tilemap Level "obj/level.vmap" 60 24`. El archivo no contiene más que los números de los tiles, así que el ancho no se puede omitir; `Level_WIDTH` y `Level_HEIGHT` quedan definidas, pero no los dos tamaños del tile. Da también el alto: se comprueba, mientras que un ancho equivocado que resulte dividir el número de tiles pasa inadvertido y deforma el mapa. Si tienes el `.tmx`, nombrarlo es más sencillo. Un `tiled2vircon` publicado (hasta la v26.11.05) escribe un `.vmap` defectuoso cuando el Tile Layer Format del mapa es Base64: ponlo en CSV, o convierte con MEDIAtoVIRCON.

En [tiles.cs](examples/ch09-graphics/tiles.cs) el número de una baldosa es además el número de su región:

```csharp
Video.SelectTexture(Tiles);
Video.DefineRegionMatrix(0, 0, 0, 31, 31, 0, 0, 4, 1, 0);     // tile n is region n
```

El programa dibuja el mapa de dos maneras. La primera es un bucle sobre las celdas que muestra la pantalla:

```csharp
static void DrawWithLoop(int cameraX, int cameraY)
{
    int lastColumn = Math.Min((cameraX + Video.ScreenWidth - 1) / Level_TILE_WIDTH, Level_WIDTH - 1);
    int lastRow = Math.Min((cameraY + Video.ScreenHeight - 1) / Level_TILE_HEIGHT, Level_HEIGHT - 1);
    for (int y = cameraY / Level_TILE_HEIGHT; y <= lastRow; y++)
        for (int x = cameraX / Level_TILE_WIDTH; x <= lastColumn; x++)
        {
            int tile = Level[y, x];
            if (tile == 0) continue;
            Video.SelectRegion(tile);
            Video.DrawRegionAt(x * Level_TILE_WIDTH - cameraX, y * Level_TILE_HEIGHT - cameraY);
        }
}
```

La segunda es `Video.DrawTiles(map, columns, cameraX, cameraY, tileWidth, tileHeight)`, que hace todo el trabajo en una llamada. Recibe un `int[]` con un número de región por celda, fila tras fila, y un número negativo para nada. Así que el programa copia el mapa una vez, al principio:

```csharp
// the map as DrawTiles wants it: a region number per cell, -1 for nothing
static readonly int[] Cells = new int[Level_WIDTH * Level_HEIGHT];

static void CopyLevel()
{
    for (int y = 0; y < Level_HEIGHT; y++)
        for (int x = 0; x < Level_WIDTH; x++)
            Cells[y * Level_WIDTH + x] = Level[y, x] != 0 ? Level[y, x] : -1;
}
```

y después dibuja con:

```csharp
Video.DrawTiles(Cells, Level_WIDTH, cameraX, cameraY, Level_TILE_WIDTH, Level_TILE_HEIGHT);
```

El array es tuyo, así que un bloque que se rompe o una puerta que se abre es una asignación a `Cells`. `DrawTiles` dibuja cada celda por su esquina superior izquierda, así que define las regiones de las baldosas con el anclaje ahí.

El mapa de este ejemplo, de 60 x 24 baldosas, lo escribió [make_assets.py](examples/ch09-graphics/make_assets.py); abre [level.tmx](examples/ch09-graphics/assets/level.tmx) en Tiled para cambiarlo.

## Una cámara

Una cámara es el punto del mundo que aparece en la esquina superior izquierda de la pantalla. Todo lo del mundo se dibuja en su posición menos la de la cámara. Para seguir al jugador, ponlo en el centro y no muestres lo que queda más allá de los bordes del mapa:

```csharp
// the camera: the player in the middle, without showing past the edges
int cameraX = Math.Clamp(playerX + 16 - Video.ScreenWidth / 2, 0, WorldWidth - Video.ScreenWidth);
int cameraY = Math.Clamp(playerY + 16 - Video.ScreenHeight / 2, 0, WorldHeight - Video.ScreenHeight);
```

Lo que pertenece a la pantalla, como la barra de puntuación, se dibuja sin restar la cámara, después del mundo.

![Muros y repisas de ladrillo con algunos arbustos y un pequeño jugador amarillo; una barra arriba dice A: DrawTiles, tiles: 2830 cycles, camera 721,381](images/ch09-tiles.png)

## Lo que cuestan las dos formas

El ejemplo mide su propio dibujo con `Time.CycleCounter()` y muestra la cifra; A cambia entre las dos formas. En la posición inicial, donde la pantalla abarca 21 x 12 celdas:

| Forma | Cartucho normal | Optimizado |
|---|---|---|
| el bucle con `DrawRegionAt` | 16 510 ciclos | 14 760 ciclos |
| `Video.DrawTiles` | 2596 ciclos | 2564 ciclos |

El bucle se lleva cerca del 7% de un fotograma, lo que un juego pequeño se puede permitir. `DrawTiles` se lleva cerca del 1%. La GPU hace el mismo trabajo en ambos casos. Copiar las 1440 celdas y definir las regiones ocurre una sola vez, en el primer fotograma.

---

← [8. Bucle de juego y escenas](08-game-loop-and-scenes.es.md) · [Índice](README.es.md) · [10. Entrada](10-input.es.md) →
