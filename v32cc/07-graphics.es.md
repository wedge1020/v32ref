[English](07-graphics.md) | **Español** | [Français](07-graphics.fr.md)

# 7. Gráficos

La pantalla de Vircon32 no es una cuadrícula de píxeles en la que escribe tu programa. Es una **GPU** a la que tu programa envía **comandos**: "borra con este color", "dibuja aquí este rectángulo de esa imagen, girado así". Este capítulo trata de ese modelo y de todo lo que se construye sobre él: las **texturas** (las imágenes del cartucho), las **regiones** (los rectángulos de ellas que puedes dibujar) y sus **puntos de anclaje**, las cuatro formas de dibujar una región (normal, con zoom, rotada, con rotación y zoom), la animación cambiando de región, el tinte y la mezcla, los rectángulos, el texto (la fuente de la BIOS y una fuente propia), el orden de dibujo, un sprite como struct de C y el **presupuesto de píxeles** que te da la GPU en cada fotograma y qué pasa cuando lo gastas. Termina con una demo completa.

Necesitas el [capítulo 4](04-the-build-pipeline.es.md) (la indicación `#texture` y la compilación) y el [capítulo 6](06-game-loop-and-timing.es.md) (el fotograma). Los programas están en [`examples/ch07-graphics/`](examples/ch07-graphics/README.es.md); el `make_assets.py` de esa carpeta escribe las tres texturas PNG que usan. El lado del hardware está en la [referencia de ensamblador](../asmref.es.md#gpu); este capítulo es su lado en C.

## Contenido

- [El modelo de la GPU](#el-modelo-de-la-gpu)
  - [Comandos, no un framebuffer](#comandos-no-un-framebuffer)
  - [Las texturas viven en el cartucho](#las-texturas-viven-en-el-cartucho)
- [Texturas a partir de archivos PNG](#texturas-a-partir-de-archivos-png)
  - [Las indicaciones y los recursos generados](#las-indicaciones-y-los-recursos-generados)
  - [Límites de tamaño](#límites-de-tamaño)
  - [Seleccionar una textura](#seleccionar-una-textura)
- [Regiones y puntos de anclaje](#regiones-y-puntos-de-anclaje)
  - [Definir una región](#definir-una-región)
  - [El punto de anclaje](#el-punto-de-anclaje)
  - [Una tabla de regiones para una hoja de sprites](#una-tabla-de-regiones-para-una-hoja-de-sprites)
  - [Seleccionar una región, y qué la reinicia](#seleccionar-una-región-y-qué-la-reinicia)
- [Dibujar](#dibujar)
  - [Los cuatro comandos de dibujo](#los-cuatro-comandos-de-dibujo)
  - [Zoom, rotación y volteo](#zoom-rotación-y-volteo)
  - [Animación cambiando de región](#animación-cambiando-de-región)
- [Color](#color)
  - [Tinte y fundidos: el color de multiplicación](#tinte-y-fundidos-el-color-de-multiplicación)
  - [Modos de mezcla](#modos-de-mezcla)
  - [Rectángulos](#rectángulos)
- [Texto](#texto)
  - [La fuente de la BIOS](#la-fuente-de-la-bios)
  - [Números, centrado y ampliación](#números-centrado-y-ampliación)
  - [Una fuente propia](#una-fuente-propia)
- [Orden de dibujo y capas](#orden-de-dibujo-y-capas)
- [Sprites como structs y arrays](#sprites-como-structs-y-arrays)
- [El presupuesto de píxeles](#el-presupuesto-de-píxeles)
  - [Lo que cuesta cada comando](#lo-que-cuesta-cada-comando)
  - [Medirlo y superarlo](#medirlo-y-superarlo)
- [Una demo completa: coins](#una-demo-completa-coins)
- [Trampas comunes](#trampas-comunes)
- [Resumen](#resumen)

## El modelo de la GPU

### Comandos, no un framebuffer

En muchas máquinas pequeñas dibujas escribiendo píxeles en memoria. Vircon32 no te da esa memoria. La GPU **no tiene un framebuffer que tu programa pueda leer o escribir**; tiene un puñado de **puertos** (ajustes) y un **puerto de comandos**. Para dibujar, fijas los puertos que describen lo que quieres y luego escribes un comando:

```mermaid
flowchart LR
    P["tu programa<br/>(la CPU)"] -- "OUT a los puertos:<br/>textura y región seleccionadas,<br/>punto de dibujo, escala, ángulo,<br/>color de multiplicación, mezcla" --> G["GPU"]
    P -- "OUT GPU_Command:<br/>ClearScreen / DrawRegion /<br/>DrawRegionZoomed / ...Rotated / ...Rotozoomed" --> G
    T["texturas<br/>(en el cartucho,<br/>más la textura de la BIOS)"] --> G
    G --> S["la imagen<br/>que se muestra al final del fotograma"]
```

Cada función de `video.h` es un envoltorio de una a tres líneas que escribe puertos: `select_texture( id )` es `OUT GPU_SelectedTexture`, `draw_region_at( x, y )` escribe los dos puertos del punto de dibujo y luego `GPU_Command`. Abre `video.h` una vez; no hay nada en ella que no puedas leer. Las consecuencias importan más que la mecánica:

- **Nada se queda en pantalla por sí solo.** En cada fotograma borras y vuelves a dibujarlo todo ([capítulo 6](06-game-loop-and-timing.es.md#la-forma-de-un-bucle-de-juego)). No hay sprites que "existan" entre fotogramas.
- **Los ajustes persisten.** El color de multiplicación, la escala, el ángulo, el modo de mezcla, la textura y la región seleccionadas se quedan como los dejaste hasta que los cambias. La mayoría de los fallos gráficos son un ajuste que sobró del dibujo anterior ([trampas](#trampas-comunes)).
- **No puedes volver a leer píxeles.** No existe "de qué color es el píxel en x, y". Las colisiones se calculan sobre tus propios datos, nunca sobre la imagen.
- **La GPU gasta un presupuesto** de píxeles por fotograma: [más abajo](#el-presupuesto-de-píxeles).

### Las texturas viven en el cartucho

Una **textura** es una imagen de hasta 1024 x 1024 píxeles que guarda la GPU, procedente de la ROM de vídeo del cartucho ([formato de textura](../asmref.es.md#textura-vtex)). Un cartucho lleva hasta 256, numeradas desde 0 en el orden de la definición de la ROM. Hay una más, siempre presente: **la textura -1, la textura de la BIOS**, que contiene la fuente de caracteres de la consola. Por eso el texto funciona sin recursos: `print_at` selecciona la textura -1 ([más abajo](#la-fuente-de-la-bios)).

Nunca se dibuja nada directamente desde una textura. Primero defines una **región**, un rectángulo de la textura con un punto de referencia, y dibujas eso. Una textura con una hoja de sprites es "solo píxeles" hasta que tu programa dice dónde están los sprites.

## Texturas a partir de archivos PNG

### Las indicaciones y los recursos generados

Declaras una textura en el fuente con la indicación `#texture` ([capítulo 4](04-the-build-pipeline.es.md)). Las tres texturas de los programas de este capítulo se declaran una vez, en la cabecera que incluyen todos, `gfx.h`:

```c
#texture TEX_SHEET "assets/sheet.png"      // 128 x 96: fotogramas de la moneda, una nave, una flecha, una caja, un brillo
#texture TEX_TILES "assets/tiles.png"      //  64 x 64: dieciséis tiles de 16 x 16
#texture TEX_FONT  "assets/font.png"       // 224 x 72: cuarenta y dos glifos de 16 x 24
```

`TEX_SHEET`, `TEX_TILES` y `TEX_FONT` se convierten en **macros para los índices de textura**, 0, 1 y 2, por orden de aparición (el mismo archivo dos veces conserva su índice). Las mismas líneas escriben la definición de la ROM, en el mismo orden, así que la macro y el cartucho siempre coinciden:

```xml
    <textures>
        <texture path="sheet.vtex" />
        <texture path="tiles.vtex" />
        <texture path="font.vtex" />
    </textures>
```

y `Make.sh` convierte cada PNG en un `.vtex` con `png2vircon` antes de que `packrom` los empaquete (otros formatos de imagen van al conversor de la comunidad [MEDIAtoVIRCON](04-the-build-pipeline.es.md#otros-formatos-de-medios-mediatovircon)). Usa las macros, nunca los números a secas: así, reordenar las indicaciones no puede romper el dibujo.

Los PNG salen de [`make_assets.py`](examples/ch07-graphics/make_assets.py), un script corto de Python (PIL) que los pinta y que se guarda en el repositorio junto con su salida, para que las imágenes sean reproducibles y puedas ver qué es una "hoja":

![La hoja de sprites: ocho fotogramas de una moneda girando, una nave, una flecha, una caja blanca y un brillo, en una cuadrícula de 4 por 3 celdas de 32 por 32](images/ch07-regions.png)

La parte izquierda de esta captura es la propia hoja, dibujada como una sola región grande; a la derecha están sus doce regiones, cada una dibujada junto a su id. El alfa importa: los píxeles transparentes del PNG siguen siendo transparentes en pantalla, y el brillo tiene un degradado suave de alfa.

### Límites de tamaño

- Una textura tiene **como mucho 1024 x 1024** píxeles; `packrom` rechaza una más grande ("texture size is larger than allowed by Vircon32 GPU").
- **No hace falta que los tamaños sean potencias de dos.** `png2vircon` guarda el PNG con su propio ancho y alto (la hoja es de 128 x 96, la fuente de 224 x 72). La GPU guarda cada textura como una imagen completa de 1024 x 1024 con tu dibujo en la esquina superior izquierda y píxeles transparentes en el resto, así que una región fuera de tu dibujo simplemente no dibuja nada.
- **256 texturas** por cartucho, **4096 regiones** por textura.
- Cada píxel es una palabra de 32 bits, así que una textura de 1024 x 1024 son 4 MB de ROM; el tamaño del cartucho es el límite con el que te toparás primero. Agrupa las imágenes pequeñas en una hoja.

### Seleccionar una textura

`select_texture( TEX_SHEET )` hace que la textura sea aquella a la que se refieren los puertos de región y los comandos de dibujo. `get_selected_texture()` la vuelve a leer, y `select_texture( -1 )` selecciona la textura de la BIOS. Un id que no es una textura existente se **ignora** (la selección anterior se mantiene), así que una errata dibuja desde la textura equivocada en vez de fallar.

## Regiones y puntos de anclaje

### Definir una región

Una región son seis números: las esquinas del rectángulo en la textura (**inclusivas**, así que una celda de 32 píxeles es `0..31`) y el **punto de anclaje**. `define_region` los fija en la región *seleccionada en ese momento* de la textura *seleccionada en ese momento*, así que definir son siempre tres pasos: elegir la textura, elegir el número de región, definirla:

```c
select_texture( TEX_SHEET );
select_region( 8 );
define_region( 0, 64, 31, 95,      // x mínima, y mínima, x máxima, y máxima
               16, 80 );           // x, y del punto de anclaje: en coordenadas de la textura, no relativas a la región
```

Dos formas más cortas fijan el punto de anclaje por ti:

| Función | Punto de anclaje |
|---|---|
| `define_region( min_x, min_y, max_x, max_y, hotspot_x, hotspot_y )` | el indicado |
| `define_region_topleft( min_x, min_y, max_x, max_y )` | la esquina superior izquierda, `(min_x, min_y)` |
| `define_region_center( min_x, min_y, max_x, max_y )` | el centro, `( (min_x + max_x) / 2, (min_y + max_y) / 2 )` en aritmética entera |
| `set_region_hotspot( x, y )` | cambia solo el punto de anclaje de la región seleccionada |
| `define_region_matrix( first_id, min_x, min_y, max_x, max_y, hotspot_x, hotspot_y, columns, rows, gap )` | define `columns x rows` regiones con ids consecutivos, todas del tamaño de la primera, colocadas fila a fila con `gap` píxeles entre ellas; el punto de anclaje conserva el mismo lugar en cada una |

Los números de región van de 0 a 4095 y pertenecen a la textura: la región 5 de la textura 0 y la región 5 de la textura 1 son regiones distintas, y cada una conserva su definición mientras trabajas con otra. **Las regiones del cartucho no tienen contenido definido al arrancar**: defínelas antes del primer dibujo. Las regiones de la textura de la BIOS son la excepción ([texto](#la-fuente-de-la-bios)).

Las regiones son solo datos. Los mismos píxeles pueden ser varias regiones, y las regiones pueden solaparse, que es como consigues la misma imagen con dos puntos de anclaje distintos.

### El punto de anclaje

El **punto de anclaje** (*hotspot*) es el punto de la región que se coloca sobre el **punto de dibujo** al dibujarla, y el punto **alrededor del cual giran el zoom y la rotación**. Decide dónde se sitúa el sprite y cómo se mueve cuando gira. [`hotspot.c`](examples/ch07-graphics/hotspot.c) define tres regiones sobre los mismos píxeles de la nave y dibuja cada una en el mismo punto, marcado con una cruz roja, normal arriba y rotada 45 grados abajo (la nave además está ampliada tres veces para que se vea fácilmente):

![La nave dibujada con su punto de anclaje en el centro, en la esquina superior izquierda y en el morro; debajo, lo mismo girado 45 grados en el sentido de las agujas del reloj alrededor de la cruz roja](images/ch07-hotspot.png)

- **Centro**: la nave queda alrededor del punto y gira sobre sí misma. Es lo que quieres para algo cuya posición es su centro: una nave, una pelota, una moneda.
- **Esquina superior izquierda**: la cruz está en la esquina superior izquierda de la región, así que el sprite cuelga hacia abajo y a la derecha del punto. Es el punto de anclaje natural para los tiles y todo lo que se coloca en una cuadrícula, y el que da `define_region_topleft`.
- **Morro**: el sprite queda detrás del punto y gira alrededor de su punta, como una aguja de reloj. La flecha de la hoja tiene su punto de anclaje en la cola por el mismo motivo (`set_region_hotspot`).

Elige el punto de anclaje pensando en el *movimiento*, no en la imagen. Un personaje cuyo punto de anclaje son los pies se puede colocar en el suelo con `y = ground`; un sprite que gira necesita ahí su pivote.

> [!NOTE]
> `define_region_center` usa aritmética entera sobre coordenadas de píxel, así que en una celda de 32 píxeles elige el píxel 15 (`(0 + 31) / 2`), no el 16. El sprite queda medio píxel desplazado del centro real; con un dibujo por vecino más próximo nadie lo nota, pero si quieres exactamente 16, llama a `define_region` con `x + 16`.

### Una tabla de regiones para una hoja de sprites

Una hoja es una cuadrícula de celdas, y la región de la celda `n` se deduce de `n` con aritmética, así que lo mejor es definir una hoja **en un bucle**, con los números de región nombrados por un enum. Esto es `gfx.h`:

```c
// las regiones de la hoja: la celda n de la cuadrícula de 4 x 3 celdas de 32 x 32 es la región n
enum SheetRegion
{
    R_COIN0, R_COIN1, R_COIN2, R_COIN3, R_COIN4, R_COIN5, R_COIN6, R_COIN7,
    R_SHIP, R_ARROW, R_BOX, R_GLOW,
    R_PIXEL,                                // un píxel blanco de la caja, para los rectángulos
    SHEET_REGION_COUNT
};

#define COIN_FRAMES     8
#define SHEET_COLUMNS   4
#define CELL_SIZE       32

// define todas las regiones de la hoja; llámala una vez, antes del primer dibujo
void define_sheet_regions( void )
{
    select_texture( TEX_SHEET );

    // las 12 celdas de la cuadrícula: cada región es una celda, con su punto de anclaje en el centro
    for( int id = R_COIN0; id <= R_GLOW; id++ )
    {
        int x = ( id % SHEET_COLUMNS ) * CELL_SIZE;
        int y = ( id / SHEET_COLUMNS ) * CELL_SIZE;
        select_region( id );
        define_region_center( x, y, x + CELL_SIZE - 1, y + CELL_SIZE - 1 );
    }

    // la flecha gira alrededor de su cola: el punto de anclaje es la cola, no el centro
    select_region( R_ARROW );
    set_region_hotspot( 33, 79 );

    // una región de un píxel, tomada del interior de la caja blanca
    select_region( R_PIXEL );
    define_region_topleft( 70, 70, 70, 70 );
}
```

Hay tres cosas que sacar de aquí. El **enum** da un nombre a cada región y mantiene los números en sintonía con la hoja (`R_COIN0 + i` es el fotograma `i` de la moneda, que usa la [animación](#animación-cambiando-de-región)). El **bucle** sustituye doce llamadas a `define_region` escritas a mano, y una región que no sigue el patrón (el punto de anclaje de la flecha, la región de un píxel) es una línea después. Y una **tabla de regiones en código** no cuesta nada en el cartucho: los números se convierten en instrucciones, que se ejecutan una vez al arrancar.

Cuando todas las celdas tienen el mismo tamaño y el punto de anclaje en la misma posición, `define_region_matrix` es el bucle ya escrito. El conjunto de tiles y la fuente la usan:

```c
void define_tile_regions( void )
{
    select_texture( TEX_TILES );
    define_region_matrix( 0,                              // el id de la primera región
                          0, 0, 15, 15,                   // el primer tile: x mínima, y mínima, x máxima, y máxima
                          0, 0,                           // su punto de anclaje
                          4, 4,                           // 4 x 4 tiles
                          0 );                            // sin separación entre ellos
}
```

El tile `n` de la cuadrícula de 4 x 4 es la región `n`, con su punto de anclaje en la esquina superior izquierda, así que dibujar un tile en `(column * 16, row * 16)` lo coloca exactamente en su celda.

### Seleccionar una región, y qué la reinicia

`select_region( id )` elige la región que usa el siguiente dibujo. La región seleccionada es **un único puerto para todas las texturas**, y varias funciones auxiliares la cambian a tus espaldas:

- `print_at` selecciona la textura -1 y una región por carácter, y restaura solo la **textura**, no la región.
- Cualquier función auxiliar tuya que dibuje otra cosa (un rectángulo, un tile) selecciona su propia región.

Así que **vuelve a seleccionar la textura y la región antes de cada dibujo**. Las llamadas cuestan unos pocos ciclos cada una, y no merece la pena ahorrárselas a cambio de horas de confusión. `hotspot.c` tiene un buen ejemplo: dibuja una mira con rectángulos entre el dibujo normal y el rotado, y el rotado desaparece hasta que `show` vuelve a seleccionar la región (la función auxiliar de los rectángulos también reinicia la escala, así que la escala también se vuelve a fijar).

## Dibujar

### Los cuatro comandos de dibujo

Hay cuatro comandos de dibujo, del más barato al más caro, y una forma `_at` de cada uno que fija primero el punto de dibujo:

| Función | Usa | También disponible como |
|---|---|---|
| `draw_region()` | el punto de dibujo | `draw_region_at( x, y )` |
| `draw_region_zoomed()` | el punto y la **escala** | `draw_region_zoomed_at( x, y )` |
| `draw_region_rotated()` | el punto y el **ángulo** | `draw_region_rotated_at( x, y )` |
| `draw_region_rotozoomed()` | el punto, la escala **y** el ángulo | `draw_region_rotozoomed_at( x, y )` |

Los ajustes que leen vienen de `set_drawing_point( x, y )`, `set_drawing_scale( sx, sy )` y `set_drawing_angle( radians )`, con sus funciones `get_` correspondientes. El punto está en píxeles de pantalla, desde la esquina superior izquierda, con la y creciendo **hacia abajo**; la escala y el ángulo son **floats** (un argumento `int` se convierte); y un comando **ignora los ajustes que no usa**: `draw_region_at` dibuja a tamaño natural y recto aunque haya una escala y un ángulo fijados.

### Zoom, rotación y volteo

[`transforms.c`](examples/ch07-graphics/transforms.c) dibuja la misma nave de todas las formas:

![Doce naves: los cuatro comandos, zoom de 2 y de 0,5, una rotación de 30 grados, volteos con escalas negativas y una fila que muestra qué ajuste ignora cada comando](images/ch07-transforms.png)

- **El zoom** multiplica el ancho y el alto de la región, de forma independiente en x y en y, **alrededor del punto de anclaje**. Una escala de 2 dibuja una nave de 64 x 64, una de 0,5 una de 16 x 16. El escalado es por vecino más próximo: los píxeles se hacen más grandes, no más suaves, lo que va bien con el pixel art. La escala puede ser fraccionaria y distinta en x y en y (así es como una región de un píxel se convierte en un rectángulo, [más abajo](#rectángulos)).
- **La rotación** va en **radianes**, y como la y crece hacia abajo, un ángulo creciente gira **en el sentido de las agujas del reloj**. `pi / 6` son 30 grados (`pi` es una macro de `math.h`). La rotación también es alrededor del punto de anclaje, así que el punto de anclaje es el pivote ([más arriba](#el-punto-de-anclaje)). Para orientar algo según una dirección, usa `atan2( dy, dx )`: con la nave dibujada apuntando a la derecha, ese es su ángulo. La imagen de la nave apunta a la derecha a propósito, ya que el ángulo 0 es "sin giro".
- **El volteo** es una **escala negativa**: `-1` en x refleja de izquierda a derecha, `-1` en y de arriba abajo, y ambos son media vuelta. Voltea alrededor del punto de anclaje, así que un sprite volteado se queda en su sitio cuando el punto de anclaje está en el centro; con un punto de anclaje en la esquina superior izquierda se voltea *hacia* la zona a la izquierda (o por encima) del punto, y tienes que ajustar la posición. La otra forma de reflejar es una región con `min` mayor que `max` en ese eje ([la referencia](../asmref.es.md#texturas-y-regiones-de-la-gpu)), que no cuesta nada al dibujar; el signo de la escala es más sencillo cuando la dirección cambia durante el juego.
- Rotación y zoom juntos es `draw_region_rotozoomed_at` tras fijar ambos. Primero se aplica la escala y luego la rotación.

Usa el **comando más barato que dé la imagen**: los dibujos normales son más baratos en píxeles de GPU que los de zoom, y los de zoom más que los rotados ([los costes](#lo-que-cuesta-cada-comando)).

### Animación cambiando de región

Una animación es una fila de regiones y un contador: el fotograma que se muestra es `first_region + ( time / frames_per_step ) % frame_count`. La moneda de la hoja tiene ocho fotogramas en las regiones `R_COIN0` a `R_COIN7`. [`anim.c`](examples/ch07-graphics/anim.c):

```c
#define FRAMES_PER_STEP  6               // fotogramas de pantalla por fotograma de animación: 10 fotogramas de animación por segundo

int step = ( elapsed / speeds[ i ] ) % COIN_FRAMES;       // una de tres velocidades
select_texture( TEX_SHEET );
select_region( R_COIN0 + step );
draw_region_at( 100 + i * 100, 160 );

// desfasadas: cada moneda empieza un fotograma después que la anterior
int step = ( elapsed / FRAMES_PER_STEP + i ) % COIN_FRAMES;
```

![Los ocho fotogramas de la moneda en fila; las monedas de debajo muestran fotogramas distintos a tres velocidades, y una fila de monedas desfasadas entre sí](images/ch07-anim.png)

El tiempo es el **contador de fotogramas, en fotogramas** (`elapsed` es una diferencia de `get_frame_counter()`, como en el [capítulo 6](06-game-loop-and-timing.es.md#fotogramas-no-segundos)). El divisor es la velocidad de la animación: dividir por 6 muestra cada fotograma durante seis fotogramas de pantalla, diez fotogramas de animación por segundo. Un cambio de estado que reinicia una animación (un salto, un ataque) guarda el fotograma en el que empezó y cuenta desde él. Dar a cada objeto un *desfase* es lo que hace que una multitud de monedas idénticas no gire al unísono.

## Color

Los colores son palabras `0xAABBGGRR`: alfa en el byte alto, luego azul, verde, rojo ([formato de color](../asmref.es.md#formato-binario-del-color-de-la-gpu)), por eso el rojo es `0xFF0000FF`. `video.h` tiene `color_white`, `color_red`, `color_black` y una docena más, `make_color_rgb( r, g, b )` y `make_color_rgba( r, g, b, a )` (de 0 a 255 cada uno), `make_gray( v )` y `get_color_red()` y sus hermanas para descomponer un color. `clear_screen( color )` pinta toda la pantalla de un color.

### Tinte y fundidos: el color de multiplicación

`set_multiply_color( color )` multiplica cada píxel que dibuja la GPU por este color, canal a canal, **alfa incluido**. El blanco (`0xFFFFFFFF`, el valor predeterminado) no cambia nada, así que es el valor que hay que restaurar. El efecto:

- un **tinte**: multiplica por rojo y solo sobrevive el rojo de la imagen; un sprite blanco se puede dibujar de cualquier color (así se pinta la textura de la fuente de [más abajo](#una-fuente-propia), y por eso se dibuja en blanco);
- **oscurecer**: un gris (`make_gray( 128 )`) divide cada canal por la mitad;
- **fundidos y translucidez**: un alfa por debajo de 255 (`0x80FFFFFF`) dibuja el sprite medio transparente.

```c
set_multiply_color( color );
set_drawing_scale( 2, 2 );
draw_region_zoomed_at( x, y );
set_multiply_color( color_white );       // el siguiente dibujo espera el valor neutro
```

### Modos de mezcla

El **modo de mezcla** dice cómo se combina un píxel dibujado con el píxel que ya hay en la pantalla ([las fórmulas](../asmref.es.md#mezcla)). `set_blending_mode` recibe una de tres constantes, y el modo se mantiene hasta que lo cambias:

| Modo | Resultado | Uso |
|---|---|---|
| `blending_alpha` (el predeterminado) | el origen sobre la pantalla, según su alfa | sprites normales, paneles translúcidos |
| `blending_add` | pantalla **más** origen | luz: brillos, destellos, fuego, láseres |
| `blending_subtract` | pantalla **menos** origen | sombras, oscurecimiento, efectos en negativo |

[`color.c`](examples/ch07-graphics/color.c) muestra el color de multiplicación (arriba) y el mismo brillo naranja dibujado en cada modo sobre tres franjas de distinto brillo (en medio):

![Arriba: una nave en blanco, rojo, verde, gris apagado y medio transparente sobre una franja roja. En medio: un brillo naranja dibujado con alfa, suma y resta sobre tres franjas. Abajo: rectángulos sólidos, translúcidos y de contorno](images/ch07-color.png)

La suma aclara y satura en blanco; la resta abre un agujero oscuro (en la franja azul quita el *naranja*, dejando la parte azul más intensa). Devuelve siempre el modo a `blending_alpha` después del efecto, como hace `glow_in`: un `blending_add` olvidado hace que brille todo lo que viene después.

> [!WARNING]
> `clear_screen` es un rectángulo a pantalla completa dibujado con el modo de mezcla *activo*. Con un color de borrado translúcido, o con la suma o la resta activas, se mezcla con el fotograma anterior en vez de sustituirlo. Borra en `blending_alpha` con un color opaco salvo que quieras esa estela.

### Rectángulos

No hay un comando de "rellenar rectángulo". Lo haces a partir de una región: una **región de un píxel** (`R_PIXEL` de la hoja es un píxel blanco dentro de la caja blanca), **estirada** al tamaño del rectángulo con el zoom y pintada con el color de multiplicación. Esta es toda la función auxiliar, de `gfx.h`:

```c
void fill_rect( int x, int y, int w, int h, int color )
{
    select_texture( TEX_SHEET );
    select_region( R_PIXEL );
    set_multiply_color( color );
    set_drawing_scale( w, h );
    draw_region_zoomed_at( x, y );

    // deja la GPU como todos los demás esperan encontrarla
    set_multiply_color( color_white );
    set_drawing_scale( 1, 1 );
}
```

El punto de anclaje del píxel es su esquina superior izquierda, así que `(x, y)` es la esquina superior izquierda del rectángulo. Cualquier alfa en el color da un panel translúcido, y los marcos y las líneas son unos pocos rectángulos finos (`frame_rect` son cuatro). Como la función auxiliar restaura la escala y el color, se puede llamar desde cualquier sitio; sí cambia la textura y la región seleccionadas, como toda función auxiliar de dibujo.

> [!TIP]
> Un cartucho sin textura propia puede dibujar rectángulos igualmente: la textura de la BIOS (`-1`) ya tiene uno. Su región **256** es un único píxel blanco, junto a los 256 caracteres de la fuente (regiones 0 a 255). `select_texture( -1 ); select_region( 256 );` en lugar de las dos primeras líneas de `fill_rect` da los mismos rectángulos, y sigue funcionando en un programa que aún no tiene hoja de sprites. La BIOS define esa región al arrancar; déjala como está, ya que otro código (o una biblioteca) puede depender de ella.

## Texto

### La fuente de la BIOS

El texto no necesita recursos. La textura de la BIOS (-1) contiene una fuente cuyo **número de región es el código del carácter**, cada glifo de **10 x 20 píxeles**, ya definidos cuando arranca tu cartucho ([texto de la BIOS](../asmref.es.md#texto-de-la-bios)). `print_at( x, y, text )` de `video.h` es eso y nada más: selecciona la textura -1, dibuja una región por carácter avanzando x en `bios_character_width` (10), empieza una línea nueva en un `'\n'` (y avanza en `bios_character_height`, 20) y vuelve a seleccionar la textura anterior. También está `print( text )`, que imprime en el punto de dibujo actual.

Los caracteres 32 a 126 son ASCII; el resto son letras acentuadas y símbolos. [`text.c`](examples/ch07-graphics/text.c) dibuja todos los glifos de la fuente a su derecha:

![La tabla de la fuente de la BIOS a la derecha; a la izquierda, print_at con un salto de línea, números, texto centrado y ampliado, y la textura de la fuente en tres colores](images/ch07-text.png)

`print_at` cuesta un dibujo por carácter, unos 60 a 80 ciclos de CPU cada uno y 200 píxeles de GPU cada uno (10 x 20), así que una pantalla llena de texto no sale gratis (el [capítulo 6](06-game-loop-and-timing.es.md#medir-con-el-contador-de-ciclos) lo midió). El texto se dibuja con el color de multiplicación actual, así que un `set_multiply_color` antes de `print_at` lo colorea, y los glifos de la BIOS son blancos sobre transparente, así que el tinte es exacto.

### Números, centrado y ampliación

`print_at` imprime cadenas. Para imprimir un número, haz primero una cadena con `itoa( value, buffer, base )` del `string.h` original (base de 2 a 16; solo la base 10 lleva signo; **no comprueba el tamaño del búfer**, así que dale 16 palabras, suficientes para cualquier número de 32 bits y un signo):

```c
int score = 12450;
char number[ 16 ];
itoa( score, number, 10 );
print_at( 8, 56, "Score: " );
print_at( 8 + 7 * bios_character_width, 56, number );     // después de los 7 caracteres de la etiqueta
itoa( score, number, 16 );                                 // base 16: 30A2
```

`draw_int( x, y, label, value )`, del `hud.h` del capítulo 6, une una etiqueta y un número con `strcpy`, `itoa` y `strcat` para el caso habitual. Como la fuente es de **ancho fijo**, la maquetación es aritmética: una cadena de `n` caracteres mide `n * 10` píxeles de ancho, y eso da el **texto centrado**, de `gfx.h`:

```c
void print_centered( int y, char* text )
{
    int x = ( screen_width - strlen( text ) * bios_character_width ) / 2;
    print_at( x, y, text );
}
```

(Para texto con `'\n'`, centra cada línea tú mismo). El texto más grande son los mismos glifos dibujados **con zoom**: selecciona la región de cada carácter y usa `draw_region_zoomed_at`, avanzando `10 * scale`. `print_scaled( x, y, text, scale )` de `gfx.h` lo hace; una escala entera mantiene los píxeles cuadrados, y cada glifo cuesta lo que un dibujo con zoom.

### Una fuente propia

Una fuente es una hoja cuyas regiones son glifos, e "imprimir" es el bucle de dibujo de `print_at` con tu textura. El `font.png` de este capítulo contiene 42 glifos (dígitos, mayúsculas, `: - + ! .`) de 16 x 24 píxeles en una cuadrícula de 14 columnas, en el orden de la cadena `FONT_CHARS`; `define_region_matrix` crea las regiones, y el **índice de un carácter en esa cadena es su región**:

```c
#define FONT_CHARS   "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ:-+!."
#define FONT_ADVANCE 16

// la región de un carácter en la textura de la fuente: su índice en FONT_CHARS, o -1 si la fuente no lo tiene
int font_region( char c )
{
    char chars[] = FONT_CHARS;
    for( int i = 0; chars[ i ] != 0; i++ )
        if( chars[ i ] == c )
            return i;
    return -1;
}

// texto con la textura de la fuente (solo mayúsculas, dígitos y : - + ! .); un espacio o un carácter desconocido es un hueco
void font_text( int x, int y, char* text, int color )
{
    select_texture( TEX_FONT );
    set_multiply_color( color );
    while( *text )
    {
        int region = font_region( *text );
        if( region >= 0 )
        {
            select_region( region );
            draw_region_at( x, y );
        }
        x += FONT_ADVANCE;
        text++;
    }
    set_multiply_color( color_white );
}
```

Hacer la correspondencia a través de una cadena mantiene en sintonía el archivo de la fuente y el código: para añadir un glifo, añádelo al PNG y a la cadena. Los glifos están pintados de blanco, así que el argumento de color los tiñe (las tres líneas de colores de la captura son una sola fuente). Esta fuente también es de ancho fijo; una fuente proporcional necesita una tabla de anchos por glifo, un array indexado por región. Los números vuelven a usar `itoa` (`font_number`).

## Orden de dibujo y capas

No hay búfer de profundidad ni ordenación: **lo último que se dibuja queda encima.** El orden de tus llamadas de dibujo *es* la disposición en capas. [`layers.c`](examples/ch07-graphics/layers.c) dibuja tres cuadrados en dos órdenes, y una pequeña escena por capas:

![Tres cuadrados superpuestos dibujados rojo, verde, azul, y de nuevo azul, verde, rojo; y una escena con tiles de suelo, una moneda, una nave, un brillo aditivo y una barra de HUD translúcida](images/ch07-layers.png)

La escena sigue el orden habitual, de atrás hacia delante: **fondo** (el borrado o un mapa de tiles), **cosas en el suelo**, **personajes**, **efectos** (brillos, en `blending_add`), **HUD** (texto y paneles, para que nada los tape). Mantén `draw()` estructurado así, una función por capa, y los fallos de capas se arreglan en una línea. Cuando los objetos deben superponerse con una profundidad que cambia (un personaje pasa por detrás de un árbol), ordena la *tabla* por y antes de dibujar, o dibuja en dos pasadas.

## Sprites como structs y arrays

Un juego tiene muchas cosas que dibujar, cada una con el mismo tipo de datos: una posición, una región, un tamaño, un ángulo, un color. En C eso es un **struct y un array de ellos**, la organización que recomienda el [capítulo 5](05-c-on-vircon32.es.md#structs-y-arrays): los bucles de actualización y de dibujo son simples `for` sobre la tabla, y el coste por sprite son unas pocas palabras. `sprite.h`:

```c
// todo lo necesario para dibujar una cosa y moverla: dónde, qué región, qué tamaño, qué giro, qué color
typedef struct
{
    int   x, y;               // el punto de dibujo, en píxeles
    int   vx, vy;             // velocidad, píxeles por fotograma
    int   region;             // región de TEX_SHEET; en los sprites animados, el primer fotograma
    int   frames;             // 1 para una imagen fija; si no, el número de regiones consecutivas que recorrer
    int   step_frames;        // fotogramas de pantalla por fotograma de animación
    float scale;              // 1.0 es el tamaño natural; negativo voltea
    float angle;              // radianes, en el sentido de las agujas del reloj
    float spin;               // cambio de ángulo por fotograma
    int   color;              // color de multiplicación
    int   visible;            // 0 omite el sprite
} Sprite;

#define MAX_SPRITES 64

Sprite sprites[ MAX_SPRITES ];
int    sprite_count = 0;
```

`add_sprite( x, y, region, frames )` rellena el siguiente hueco con valores predeterminados (escala 1, ángulo 0, blanco) y devuelve su índice; `move_sprite( s )` suma la velocidad a la posición y el giro al ángulo. La función de dibujo elige el fotograma de animación a partir del tiempo y el **comando más barato** para lo que necesita el sprite:

```c
void draw_sprite( Sprite* s, int now )
{
    if( !s->visible )
        return;

    int region = s->region;
    if( s->frames > 1 )
        region += ( now / s->step_frames ) % s->frames;

    select_texture( TEX_SHEET );
    select_region( region );
    set_multiply_color( s->color );

    int turned = ( s->angle != 0 );
    int sized  = ( s->scale != 1 );
    set_drawing_scale( s->scale, s->scale );
    set_drawing_angle( s->angle );

    if( turned && sized ) draw_region_rotozoomed_at( s->x, s->y );
    else if( turned )     draw_region_rotated_at( s->x, s->y );
    else if( sized )      draw_region_zoomed_at( s->x, s->y );
    else                  draw_region_at( s->x, s->y );

    set_multiply_color( color_white );
}
```

Recibe un **puntero** a la entrada de la tabla (`Sprite* s`), así que no se copia nada, y fija *todos* los ajustes que necesita, así que funciona deje lo que deje el dibujo anterior. [`sprites.c`](examples/ch07-graphics/sprites.c) llena la tabla con doce monedas que rebotan y dos flechas, y su bucle tiene la forma de cualquier juego:

```c
for( int i = 0; i < sprite_count; i++ )         // actualizar
    move_sprite( &sprites[ i ] );
...
clear_screen( make_color_rgb( 20, 24, 40 ) );   // dibujar
for( int i = 0; i < sprite_count; i++ )
    draw_sprite( &sprites[ i ], now );
```

![Doce monedas en distintos fotogramas de animación y dos flechas que giran, una ampliada, una amarilla y una cian](images/ch07-sprites.png)

> [!WARNING]
> No llames `frame_time` a un campo de un struct: `time.h` lo define como una **macro** (un fotograma en segundos), y la declaración del campo falla con un desconcertante "declaration does not declare anything". El struct de arriba usa `step_frames`. Lo mismo vale para `frames_per_second` y los nombres de `video.h` como `screen_width`.

## El presupuesto de píxeles

La GPU no dibuja un número ilimitado de píxeles por fotograma. Tiene un **presupuesto de nueve pantallas**: 9 x 640 x 360 = **2.073.600 píxeles** por fotograma, que se rellena al inicio de cada fotograma ([la referencia](../asmref.es.md#presupuesto-de-píxeles-de-la-gpu)). Cada comando gasta de él, y cuando llega a cero, **ese dibujo y todos los posteriores del fotograma se descartan**: no se dibuja nada, no se informa de nada al programa, y a la imagen simplemente le faltan.

### Lo que cuesta cada comando

| Comando | Coste en píxeles |
|---|---|
| un dibujo | ancho x alto de la región (recortado al tamaño de la pantalla) |
| un dibujo **con zoom** | el tamaño *escalado*, por 1,15 |
| un dibujo **rotado** | el tamaño, por 1,25 |
| **con rotación y zoom** | el tamaño escalado, por 1,40 |
| `clear_screen` | media pantalla: **115.200** |

El coste es por el tamaño de la región, **esté o no en pantalla**: un sprite muy fuera de la imagen sigue pagando, así que no dibujes lo que ves que está fuera de pantalla. Algunas cifras: un glifo de la BIOS son 200 píxeles, una moneda de 32 x 32 1.024, un tile de 16 x 16 256, así que un mapa completo de 40 x 23 tiles cuesta 235.520, el 11% del presupuesto. Un rectángulo de 160 x 160 dibujado con la región de un píxel estirada cuesta 160 x 160 x 1,15 = **29.440**, y uno a pantalla completa 265.000: **lo caro es lo grande**, rectángulos grandes, sprites grandes con zoom y capas a pantalla completa. Un juego de sprites pequeños se queda sin ciclos de CPU mucho antes que sin píxeles; un juego con muchas capas a pantalla completa o grandes paneles translúcidos puede quedarse antes sin píxeles.

### Medirlo y superarlo

`video.h` no tiene una función para el presupuesto restante, pero es un puerto, `GPU_RemainingPixels`, y una función que lo lee es un bloque `asm` de una línea como los de `video.h` (de `gfx.h`):

```c
// los píxeles que la GPU aún puede dibujar en este fotograma (-1 cuando se ha agotado): una lectura de GPU_RemainingPixels
int get_remaining_pixels( void )
{
    asm
    {
        "in R0, GPU_RemainingPixels"
    }
}
```

[`budget.c`](examples/ch07-graphics/budget.c) dibuja `count` rectángulos translúcidos de 160 x 160 (ARRIBA y ABAJO cambian `count`) después de un borrado, lee los píxeles restantes y luego dibuja su HUD **al final**. Con 60 rectángulos el coste esperado es 115.200 del borrado más 60 x 29.440, es decir, 1.881.600, y la GPU coincide al píxel:

![budget.c con 60 rectángulos: el HUD dice coste esperado 1881600 y píxeles restantes 192000](images/ch07-budget-ok.png)

2.073.600 - 1.881.600 = quedan 192.000. Quince pulsaciones de ARRIBA después, 75 rectángulos piden más de lo que hay:

![budget.c con 75 rectángulos: el panel de texto ha desaparecido, y faltan los últimos rectángulos](images/ch07-budget-over.png)

El HUD ha desaparecido: eran los últimos dibujos, así que fueron los descartados. Nada lo señaló, y la cuenta de ciclos del propio programa no se ve afectada. Desde fuera, **`v32orun -g` informa de los dibujos descartados**: la línea `STATUS` termina con `gpu_dropped=` y dice cuándo empezó:

```sh
$ v32orun --bios StandardBios.v32 --cart bin/budget.v32 -f 400 -g -p "300:Up=1;301:Up=-1;304:Up=1;305:Up=-1;..." | grep ^STATUS
STATUS FRAMES_EXHAUSTED frames=400 cycles=2483831 ip=20000390 overruns=0 gpu_dropped=7228 (in 83 frames, first F317: over the GPU's 9-screen pixel budget)
```

La ejecución con 60 rectángulos y sin pulsaciones termina con `gpu_dropped=0`, igual que todos los demás programas de este capítulo. `-g` también registra cada comando de GPU con el rectángulo calculado, lo que ayuda con la pregunta "qué dibujó el fotograma N":

```text
F300 GPU ClearScreen color=FF141414
F300 GPU DrawZoomed tex=0 reg=12 pt=(0,0) sx=160 sy=160 ang=0 mul=5AC82828 blend=20 src=(70,70)-(70,70) hot=(70,70) SCREEN=(0.00,0.00 160.00x160.00)
```

En un juego, el remedio es la tabla de costes: menos dibujos o más pequeños, nada de dibujar lo que está fuera de pantalla, un borrado y redibujado más pequeño (un mapa de tiles que llena la pantalla no necesita `clear_screen`, lo que ahorra 115.200) y **dibuja primero lo importante**, para que cuando falle el presupuesto lo que se pierda sea un adorno y no el HUD. Leer `get_remaining_pixels()` al final de un fotograma durante el desarrollo te muestra lo cerca que estás.

## Una demo completa: coins

[`demo.c`](examples/ch07-graphics/demo.c) junta todo el capítulo: un fondo de mapa de tiles calculado con un hash (sin datos de mapa), una tabla de sprites (una nave ampliada 1,5 veces que **se orienta hacia donde vuela** con `atan2`, diez monedas que giran desfasadas), un destello aditivo donde se recoge una moneda, un panel de HUD translúcido, la puntuación con la textura de la fuente y una pista con la fuente de la BIOS. La cruceta pilota la nave (el [capítulo 8](08-input.es.md) trata la entrada como es debido). El corazón del programa:

```c
void draw( int now )
{
    draw_map();                                              // suelo: no hace falta borrar

    for( int i = SHIP + 1; i <= COINS; i++ )                 // cosas en el suelo
        draw_sprite( &sprites[ i ], now );
    draw_sprite( &sprites[ SHIP ], now );                    // la nave por encima de las monedas

    if( flash > 0 )                                          // efectos: un brillo aditivo
    {
        set_blending_mode( blending_add );
        select_texture( TEX_SHEET );
        select_region( R_GLOW );
        set_multiply_color( make_color_rgb( 255, 220, 120 ) );
        set_drawing_scale( 3 + flash * 0.2, 3 + flash * 0.2 );
        draw_region_zoomed_at( flash_x, flash_y );
        set_multiply_color( color_white );
        set_drawing_scale( 1, 1 );
        set_blending_mode( blending_alpha );
        flash--;
    }

    // el HUD: un panel translúcido, la puntuación con la textura de la fuente, una pista con la fuente de la BIOS
    fill_rect( 0, 0, screen_width, 34, make_color_rgba( 0, 0, 0, 150 ) );
    font_text( 8, 5, "SCORE", color_white );
    font_number( 8 + 6 * FONT_ADVANCE, 5, score, color_yellow );
    print_at( screen_width - 21 * bios_character_width - 8, 8, "D-pad: fly over coins" );
}
```

![La demo coins: un campo de mapa de tiles con agua abajo a la izquierda, monedas que giran, la nave apuntando a la derecha y una barra de HUD con la puntuación](images/ch07-demo.png)

Compílala y ejecútala como siempre:

```sh
$ python3 make_assets.py
$ v32cc demo.c -o obj/demo.asm --rom-xml obj/demo.xml && ./Make.sh
```

Un fotograma de la demo cuesta unos **73.700 ciclos de CPU** (el 29% de 250.000, medido con `v32orun -b`) y emite unos 960 comandos de dibujo, casi todos tiles, por eso un mapa que se dibuja entero en cada fotograma es lo primero que hay que optimizar en un juego más grande: dibuja solo los tiles que están en pantalla (este llena la pantalla), o construye el mapa con menos regiones y más grandes. Del lado de la GPU va holgado: 920 tiles x 256 = 235.520 píxeles, unos pocos sprites y un panel, en torno al 13% del presupuesto, y `gpu_dropped=0`.

## Trampas comunes

- **Un ajuste olvidado.** El color de multiplicación, la escala, el ángulo, el modo de mezcla, la textura y la región persisten. Una función auxiliar que cambia uno debe restaurarlo, o cada dibujo debe fijar lo que necesita ([`draw_sprite`](#sprites-como-structs-y-arrays) los fija todos). Síntomas: todo teñido, todo enorme, todo girando, todo brillando.
- **Dibujar con una región sin definir.** Una región del cartucho no tiene contenido hasta que la defines: un `define_all_regions()` olvidado no dibuja nada, o dibuja basura. La fuente de la BIOS es la excepción.
- **Seleccionar la región antes que la textura.** El puerto de región es global, y la textura decide qué tabla indexa. Siempre: textura, región, dibujo.
- **Una función auxiliar que cambió la región.** `print_at` y todas las funciones auxiliares de dibujo seleccionan regiones. Vuelve a seleccionar antes del siguiente dibujo.
- **Olvidar qué significa el punto de anclaje.** Un sprite que está "desplazado la mitad de su tamaño" tiene el punto de anclaje en la esquina superior izquierda donde querías el centro; un sprite que se balancea al girar tiene el punto de anclaje descentrado.
- **El punto de anclaje en las coordenadas equivocadas.** El punto de anclaje de `define_region` va en píxeles de la *textura*, no relativo a la región: una región en `(32, 64)` con punto de anclaje `(16, 16)` lo tiene muy fuera de ella.
- **No borrar.** La imagen anterior ha desaparecido, y un fotograma que no borra y dibuja menos muestra lo que la GPU conserva de antes. Borra primero, o cubre toda la pantalla.
- **Un HUD descartado.** Si desaparecen las últimas cosas de la pantalla, comprueba el presupuesto: `v32orun -g` y `gpu_dropped`.
- **Los dibujos fuera de pantalla cuestan píxeles.** Omítelos en tu propio código.
- **Nombres que son macros.** `frame_time`, `pi`, `screen_width` y el resto de los `#define` de las cabeceras no pueden ser nombres de campos ni de variables.

## Resumen

- La GPU recibe **comandos**; no hay framebuffer. Sus ajustes son puertos persistentes, que escriben las funciones de `video.h`.
- Las **texturas** (hasta 1024 x 1024, de cualquier tamaño, 256 de ellas) salen de archivos PNG mediante indicaciones `#texture`, que también definen las macros de índice; la textura -1 es la textura de la BIOS con la fuente.
- Una **región** es un rectángulo de una textura y un **punto de anclaje**; el punto de anclaje es la posición y el pivote. Define las regiones de una hoja en un bucle, ponles nombre con un enum y usa `define_region_matrix` para cuadrículas uniformes.
- Dibujar: `draw_region_at`, `_zoomed_at`, `_rotated_at`, `_rotozoomed_at`; una escala negativa voltea; los ángulos van en radianes, en el sentido de las agujas del reloj. Para animar, recorre las regiones con un contador de fotogramas.
- `set_multiply_color` tiñe y funde; `blending_alpha`, `_add` y `_subtract` combinan con la pantalla; una región de un píxel estirada da cualquier rectángulo.
- El texto son regiones: `print_at` con la fuente de la BIOS de 10 x 20, `itoa` para los números, y tu propia fuente como una textura con correspondencia a través de una cadena.
- El orden de dibujo es la disposición en capas. Un **struct y un array** con un único `draw_sprite` es la forma de una tabla de objetos.
- La GPU gasta **2.073.600 píxeles por fotograma**, y un borrado 115.200; los dibujos que se pasan se descartan en silencio, y `v32orun -g` informa de `gpu_dropped`.

A continuación, el [capítulo 8](08-input.es.md) lee el mando que hace que estas imágenes se muevan.

---

← [6. Bucle de juego y temporización](06-game-loop-and-timing.es.md) · [Índice](README.es.md) · [8. Entrada](08-input.es.md) →
