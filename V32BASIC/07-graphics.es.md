[English](07-graphics.md) | **Español** | [Français](07-graphics.fr.md)

# 7. Gráficos

La consola dibuja imágenes de una sola manera: copia rectángulos de texturas en la pantalla, escalados, girados y tintados por el camino. V32BASIC le da a eso una forma de BASIC. Una **textura** es un PNG del cartucho, un **sprite** es un rectángulo de una textura con un punto por el que sujetarlo, y `SPRITE` dibuja uno en cualquier sitio. Las figuras de QBasic (`LINE`, `CIRCLE`, `PSET`) y el texto con la fuente de la consola (`DRAWTEXT`) completan el conjunto.

El ejemplo es [examples/ch07-graphics/graphics.bas](examples/ch07-graphics/graphics.bas): todas las formas de dibujar en una sola pantalla.

![Un recuadro, un recuadro relleno translúcido, una línea, un círculo y una fila de puntos a la izquierda; manzanas normales, grandes y anchas; una cara normal, en espejo y girando de dos maneras; seis piezas de cuerpo tintadas; una gran cara que se desvanece; las palabras DRAWTEXT, BIG y ANY COLOUR](images/ch07-graphics.png)

## Contenido

- [La pantalla](#la-pantalla)
- [Texturas](#texturas)
- [Sprites](#sprites)
  - [El punto de anclaje](#el-punto-de-anclaje)
  - [Recortar una hoja con un bucle](#recortar-una-hoja-con-un-bucle)
- [Dibujar un sprite](#dibujar-un-sprite)
  - [Escala y espejo](#escala-y-espejo)
  - [Rotación](#rotación)
  - [Tinte y transparencia](#tinte-y-transparencia)
- [Colores](#colores)
- [Figuras](#figuras)
- [Texto](#texto)
- [Borrar y el fondo](#borrar-y-el-fondo)
- [Imágenes blancas, coloreadas por el tinte](#imágenes-blancas-coloreadas-por-el-tinte)
- [Lo que cuesta dibujar](#lo-que-cuesta-dibujar)

## La pantalla

640 x 360 píxeles, (0, 0) arriba a la izquierda, x hacia la derecha, y hacia **abajo**. Todo lo que se dibuja en un fotograma se dibuja en el orden de las sentencias, lo posterior encima de lo anterior, y la pantalla de texto va encima de todo en `VSYNC`.

`SCREEN n` elige los sistemas de coordenadas de QBasic para los programas escritos para ellos (`SCREEN 13` es 320 x 200, escalado 1,8 veces y centrado). Los juegos lo dejan en el valor por defecto, `SCREEN 0`, donde una coordenada es un píxel.

## Texturas

```basic
CONST SHEET = TEXTURE("assets/snake.png")   ' 128 x 64: figuras blancas y una manzana roja
```

`TEXTURE("file.png")` mete la imagen en el cartucho y es su número: 0 para el primer archivo nombrado, 1 para el siguiente. Un cartucho puede llevar 256 texturas de hasta 1024 x 1024 píxeles. El número se fija al traducir el programa, así que es un `CONST`, y el archivo entra en la compilación ([capítulo 4](04-the-build-pipeline.es.md#archivos-que-nombra-el-programa)).

Pon muchas imágenes pequeñas en una sola textura, una **hoja** (*sheet*), en lugar de una imagen por textura. Son menos archivos, y la GPU dibuja más deprisa cuando no cambia de textura.

## Sprites

```basic
SPRITEDEF SPHEAD, SHEET, (0, 0)-(19, 19), (10, 10)     ' el punto de anclaje en el centro: gira en torno a él
SPRITEDEF SPAPPLE, SHEET, (72, 0)-(91, 19), (10, 10)
SPRITEDEF SPCORNER, SHEET, (0, 0)-(19, 19)             ' la misma imagen, punto de anclaje (0, 0): su esquina superior izquierda
```

`SPRITEDEF n, texture, (x1, y1)-(x2, y2)[, (hx, hy)]` crea el sprite `n` (0 a 4095) con los píxeles de la textura de x1 a x2 y de y1 a y2, **ambos extremos incluidos**: `(0, 0)-(19, 19)` es 20 x 20. Los números los eliges tú; dales nombres con `CONST`. Un sprite se puede volver a definir, lo que lo cambia a partir de ese momento.

### El punto de anclaje

El punto de anclaje es el punto del sprite que `SPRITE` coloca en la posición que le das, contado desde la esquina superior izquierda del rectángulo. También es el punto alrededor del cual gira el sprite y desde el que se escala. Elígelo según cómo se use el sprite:

| Uso | Punto de anclaje |
|---|---|
| una pelota, una nave, cualquier cosa que gire o se coloque por su centro | el centro: `(10, 10)` para un sprite de 20 x 20 |
| un tile de un mapa, un dígito, cualquier cosa colocada en una cuadrícula | la esquina superior izquierda: omítelo |
| un personaje de pie sobre el suelo | el centro de sus pies: `(w \ 2, h - 1)` |

Un mapa de esos tiles dibujado en Tiled se lee con [`TILEMAP`](13-data-includes-and-saves.es.md#mapas-de-tiles-desde-tiled).

### Recortar una hoja con un bucle

Una fila de imágenes del mismo tamaño es un bucle:

```basic
CONST SPDIGIT = 10
FOR n = 0 TO 9
    SPRITEDEF SPDIGIT + n, SHEET, (n * 32, 80)-(n * 32 + 31, 127)   ' diez dígitos de 32 x 48
NEXT
...
SPRITE SPDIGIT + score, (x, y)          ' el dígito de la puntuación
```

Así es como Pong dibuja sus marcadores ([capítulo 10](10-tutorial-pong.es.md)). Para hojas más grandes, un script puede escribir las líneas `SPRITEDEF` por ti: el `make_assets.py` del scroller dibuja su hoja y escribe `layout.bi` con un `CONST` y un `SPRITEDEF` para cada imagen ([capítulo 12](12-tutorial-scroller.es.md#los-recursos)).

## Dibujar un sprite

`SPRITE n, (x, y)[, scalex][, scaley][, angle][, tint]`. Los cuatro últimos se pueden omitir, o dejar vacíos entre comas:

```basic
SPRITE SPAPPLE, (220, 50)                       ' tal cual
SPRITE SPAPPLE, (300, 50), 3                    ' tres veces más grande, en ambos sentidos
SPRITE SPHEAD, (220, 150), 2, , angle!          ' el doble de grande, girado
SPRITE SPBODY, (380, 150), , , , RGB(40, 255, 120)   ' tal cual, tintado
```

### Escala y espejo

Una escala escala en ambos sentidos; dos escalan a lo ancho y a lo alto por separado (`3, 1` es tres veces más ancho). Una **escala negativa refleja**: `-2, 2` es el doble de grande, volteado de izquierda a derecha. Una nave que mira a la derecha es el mismo sprite que una que mira a la izquierda.

### Rotación

El ángulo está en radianes, como en `SIN` y `COS`: un cuarto de vuelta es 1.5707963, y un valor positivo gira en el sentido de las agujas del reloj en la pantalla (y apunta hacia abajo). El sprite gira alrededor de su punto de anclaje, como muestra el ejemplo con la misma imagen definida dos veces:

```basic
angle! = FRAMES * .03                            ' una vuelta completa cada 3,5 segundos
SPRITE SPHEAD, (220, 150), 2, , angle!           ' girado alrededor de su centro
SPRITE SPCORNER, (300, 130), 2, , angle!         ' girado alrededor de su esquina superior izquierda
```

Snake gira su cabeza según la dirección en la que avanza, `heading * HALFPI!`, así que una sola imagen de una cabeza mirando a la derecha sirve para las cuatro direcciones.

### Tinte y transparencia

El tinte multiplica el color de cada píxel: rojo, verde, azul y alfa. Blanco por un color es ese color, así que una imagen blanca se puede dibujar de cualquier color, y un alfa por debajo de 255 la hace translúcida:

```basic
FOR i = 0 TO 5                                   ' una imagen blanca, seis colores
    SPRITE SPBODY, (380 + i * 30, 150), 1.4, , , RGB(40 * i, 255 - 30 * i, 120 + 20 * i)
NEXT
SPRITE SPHEAD, (460, 230), 4, , , RGBA(255, 255, 255, 90 + 80 * SIN(angle!))   ' apareciendo y desvaneciéndose
```

Un tinte nunca hace una imagen más brillante de lo que es: sobre la manzana roja, un tinte blanco deja la manzana tal cual y cualquier otro tinte la oscurece.

## Colores

| Función | Da |
|---|---|
| `RGB(r, g, b)` | un color opaco; cada componente de 0 a 255 |
| `RGBA(r, g, b, a)` | un color con alfa: 0 es invisible, 255 opaco |
| 0 a 15 | los 16 colores de QBasic (`15` es blanco, `4` rojo) |
| 16 a 255 | un cubo de color 3-3-2 fijo (no la paleta de VGA) |

Toda sentencia que recibe un color acepta cualquiera de estos. Un color es un valor LONG; guarda los colores que uses a menudo en variables (`colWall = RGB(70, 90, 150)`), para que el aspecto del juego esté en un solo sitio.

## Figuras

Las sentencias gráficas de QBasic dibujan con la GPU:

```basic
LINE (20, 20)-(140, 80), sky, B                       ' un recuadro
LINE (30, 30)-(130, 70), RGBA(255, 80, 80, 128), BF   ' un recuadro relleno, semitransparente
LINE (20, 100)-(140, 140), gold                       ' una línea
CIRCLE (80, 200), 40, sky
PSET (20, 280), RGB(0, 255, 160)                      ' un píxel
```

Un recuadro relleno (`BF`) es un único rectángulo para la GPU y es tan barato como un sprite: los juegos lo usan para paredes, barras, el tablero y el oscurecimiento sobre un juego en pausa. Una línea, un círculo y `PSET` se dibujan punto a punto, lo que está bien para unos pocos y es lento para muchos ([más abajo](#lo-que-cuesta-dibujar)). `CIRCLE` dibuja también arcos, y están además `POINT`, `PAINT`, `GET`, `PUT` y `PALETTE` de QBasic (hace falta V32BASIC `20261221-dev` o posterior); un programa que las usa guarda una copia de la pantalla en RAM, lo que cuesta tiempo de CPU.

## Texto

Hay dos formas de poner texto en la pantalla.

**`DRAWTEXT (x, y), t$[, scale][, tint]`** dibuja con la fuente propia de la consola, de 10 x 20 píxeles por carácter, en una posición en píxeles, como parte de la imagen:

```basic
DRAWTEXT (200, 280), "DRAWTEXT", 1
DRAWTEXT (300, 270), "BIG", 2, gold
DRAWTEXT (380, 300), "ANY COLOUR", 1, sky
```

La escala lo agranda (2 es 20 x 40 por carácter), y el tinte lo colorea (blanco por defecto). Los juegos dibujan así todas sus palabras. Para centrar un texto, usa su ancho, 10 píxeles por carácter multiplicado por la escala:

```basic
SUB TextCentered (y, t$, scale, c)
    DRAWTEXT ((640 - LEN(t$) * 10 * scale) \ 2, y), t$, scale, c
END SUB
```

**`PRINT` y `LOCATE`** escriben en la pantalla de texto de 80 x 24 caracteres, de 8 x 15 píxeles cada uno, que se dibuja encima de todo en `VSYNC`. Es una capa aparte que conserva su contenido de un fotograma a otro hasta que `CLS` la borra: buena para una línea de depuración, no tanto para las palabras de un juego, que pertenecen a la imagen.

```basic
LOCATE 24, 2: PRINT "frame"; FRAMES;
```

## Borrar y el fondo

`CLS` borra la pantalla con el color de fondo, y con ella la pantalla de texto. `COLOR , bg` fija el fondo:

```basic
COLOR , RGB(24, 28, 40)             ' el color de fondo que pinta CLS
DO
    CLS
    ...
    VSYNC
LOOP
```

Un bucle de fotogramas llama primero a `CLS`, en cada fotograma. Cuesta un rectángulo.

## Imágenes blancas, coloreadas por el tinte

Todas las hojas de esta serie están dibujadas en blanco, salvo las pocas cosas que tienen colores propios (la manzana, la explosión). El color lo pone el tinte al dibujar el sprite: las dos palas de Pong son una sola imagen en azul y en naranja, el cuerpo de la serpiente es una sola imagen sombreada de la cola a la cabeza, y una nave parpadea en rojo al recibir un impacto dibujándola con un tinte rojo. Una sola imagen blanca es toda una familia de imágenes de colores.

## Lo que cuesta dibujar

Medido en esta consola (ciclos de CPU de los 250.000 de un fotograma, [capítulo 6](06-game-loop-and-timing.es.md#el-presupuesto)):

| Sentencia | Ciclos de CPU | Trabajo de la GPU |
|---|---|---|
| `SPRITE` | 150 | sus píxeles |
| `LINE ... , BF` | 210 | sus píxeles |
| `DRAWTEXT` de 10 caracteres | 570 | un pequeño rectángulo por carácter |
| `CIRCLE` de radio 20 | 2.300 | un punto por píxel del contorno |
| `CLS` | poco | la pantalla entera |

La GPU también tiene un presupuesto de píxeles por fotograma: dibujar la pantalla entera varias veces (grandes rectángulos translúcidos, un fondo a pantalla completa, un sprite muy ampliado) es donde se gasta. `v32sim --frame-stats` informa de ambos presupuestos. Este ejemplo usa el 29% de la CPU, casi todo en el círculo y en la línea de `PSET`, y los juegos, que solo dibujan sprites, recuadros y texto, usan mucho menos.

---

← [6. Bucle de juego y temporización](06-game-loop-and-timing.es.md) · [Índice](README.es.md) · [8. Entrada](08-input.es.md) →
