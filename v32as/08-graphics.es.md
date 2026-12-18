[English](08-graphics.md) | **Español** | [Français](08-graphics.fr.md)

# 8. Gráficos

La GPU de Vircon32 es sencilla y estricta: dibuja **rectángulos de texturas** en una pantalla de
640 x 360, nada más, y tiene un presupuesto fijo de píxeles por fotograma. Este capítulo explica el
modelo desde abajo (una textura son solo píxeles; una *región* es un rectángulo de ella que **tu
programa define en tiempo de ejecución**; dibujar consiste en seleccionar una región y escribir su
posición), muestra cuatro formas de definir muchas regiones sin escribir cien líneas (una macro por
región, un bucle sobre una cuadrícula, un `%rep` en tiempo de ensamblado, una tabla en ROM leída por un
bucle) además del Texture Region Editor oficial, y luego trata el zoom, la rotación, el tintado, la
mezcla, el texto, los rectángulos, el orden de dibujo y el presupuesto de píxeles, con los números
reales.

Necesitas el [capítulo 6](06-preprocessor-and-macros.es.md) (las macros de `hw.inc` se usan en todo
momento) y el [capítulo 7](07-game-loop-and-timing.es.md) (el bucle de fotogramas). La versión en Lua de
este capítulo es el [capítulo 7 de v32lua](../v32lua/07-graphics.es.md). Los programas están en
[`examples/ch08-graphics/`](examples/ch08-graphics/): `regions.asm` (definir regiones) y `gfx.asm`
(dibujar), ambos con `assets/sheet.png`, creado por `make_assets.py`.

## Contenido

- [Texturas](#texturas)
- [Regiones y puntos de anclaje](#regiones-y-puntos-de-anclaje)
- [Definir muchas regiones](#definir-muchas-regiones)
- [Dibujar](#dibujar)
- [Colores y tintado](#colores-y-tintado)
- [Mezcla](#mezcla)
- [Texto](#texto)
- [Rectángulos](#rectángulos)
- [Orden de dibujo](#orden-de-dibujo)
- [El presupuesto de píxeles](#el-presupuesto-de-píxeles)
- [Juntándolo todo](#juntándolo-todo)

## Texturas

Una **textura** es una imagen de hasta 1024 x 1024 píxeles que vive en la GPU, no en la RAM. Un
cartucho puede llevar hasta 256. Las texturas se crean a partir de archivos PNG con el `png2vircon`
oficial (`png2vircon sheet.png -o sheet.vtex`), que lee imágenes con paleta, en escala de grises y RGB
además de RGBA (una imagen sin canal alfa pasa a ser totalmente opaca) y rechaza cualquier cosa mayor de
1024 en cualquiera de las dos direcciones. Nunca lo ejecutas a mano: nombras el PNG en el código fuente y
el script de compilación generado lo llama ([capítulo 5](05-build-pipeline.es.md#las-directivas-de-cartucho));
para un JPEG, GIF u otro formato llama en su lugar al conversor de la comunidad
[MEDIAtoVIRCON](05-build-pipeline.es.md#otros-formatos-multimedia-mediatovircon):

```asm
%texture TEX_SHEET "assets/sheet.png"
```

`TEX_SHEET` se convierte en una constante con el número de la textura (0 para el primer `%texture`, 1
para el siguiente, por orden de aparición). La **textura seleccionada** es un puerto de la GPU, y las
órdenes de región y de dibujo trabajan sobre la que esté seleccionada en ese momento:

```asm
    out   GPU_SelectedTexture, TEX_SHEET        ; o  SELECT_TEXTURE TEX_SHEET  (hw.inc)
```

La textura **-1** es la textura de la BIOS: la fuente de la propia consola y algunas imágenes extra,
siempre presente (consulta [Texto](#texto) y [Rectángulos](#rectángulos)).

La textura son *solo píxeles*. La GPU no sabe que tu hoja tiene una nave arriba a la izquierda; **no se
puede dibujar nada de ella hasta que el programa haya definido regiones**, y una región de una textura
del cartucho no tiene contenido definido al arrancar. Los píxeles con alfa 0 se omiten, y el alfa
parcial se mezcla ([Mezcla](#mezcla)). El muestreo es por vecino más cercano, así que el pixel art
escalado se mantiene nítido.

Cambiar de textura es una sola escritura en un puerto, pero cada textura tiene sus propias regiones, así
que un juego con dos hojas selecciona la adecuada antes de dibujar de ella. Agrupa los sprites
relacionados en una sola hoja, en una cuadrícula regular cuando puedas: así las definiciones de regiones
se convierten en un bucle.

La hoja que se usa en este capítulo mide 256 x 128 (`make_assets.py` la dibuja usando solo la biblioteca
estándar):

| Dónde | Qué |
|---|---|
| y 0..31, x 0..127 | nave (apunta hacia arriba), resplandor (blanco, con alfa que se desvanece hasta 0), bloque (blanco), gema; 32 x 32 cada uno |
| y 0..31, x 128..255 | cuatro fotogramas de un orbe que palpita, 32 x 32 cada uno |
| y 32..47 | ocho tiles de 16 x 16 |
| y 64..111 | un rótulo de 44 x 24, un corazón de 16 x 16, una torre de 24 x 48, una flecha de 32 x 16 |

## Regiones y puntos de anclaje

Una **región** es un rectángulo de una textura más un **punto de anclaje** (hotspot). Cada textura tiene
sus propias 4096 regiones (números de 0 a 4095) y cada una recuerda su configuración cuando cambias a
otra textura y vuelves. Una región se define seleccionando la textura y el número de región, y escribiendo
después el rectángulo y el punto de anclaje en seis puertos
([texturas y regiones de la GPU](../asmref.es.md#texturas-y-regiones-de-la-gpu)):

```asm
    out   GPU_SelectedTexture, TEX_SHEET
    out   GPU_SelectedRegion,  0           ; región 0 de esa textura
    out   GPU_RegionMinX,      0           ; el rectángulo, inclusivo
    out   GPU_RegionMinY,      0
    out   GPU_RegionMaxX,      31
    out   GPU_RegionMaxY,      31
    out   GPU_RegionHotspotX,  16          ; el punto de la región que cae sobre el
    out   GPU_RegionHotspotY,  16          ; punto de dibujo: aquí, su centro
```

Catorce instrucciones como esas son lo que escribe la macro `DEFINE_REGION` de `hw.inc` (medido en el
capítulo 7: 14 ciclos):

```asm
    DEFINE_REGION 0,  0, 0, 31, 31,  16, 16     ; id, minx, miny, maxx, maxy, hotx, hoty
```

Los datos que importan, todos comprobados con la referencia del hardware **y** ejecutados con la lógica
oficial de la consola:

* **Los límites son inclusivos.** `MinX = 0`, `MaxX = 31` mide 32 píxeles de ancho: el ancho es
  `Max - Min + 1`.
* **Todas las coordenadas son píxeles de la textura**, desde la esquina superior izquierda de la textura
  (0, 0), *incluido el punto de anclaje*. Para una región cuya esquina está en (64, 32), el centro es el
  punto de anclaje (64 + 16, 32 + 16), no (16, 16). Equivocarse en esto dibuja el sprite lejos de donde
  lo pediste, o fuera de la pantalla.
* **`Min > Max` refleja** la imagen en ese eje (una escala negativa también).
* **Las escrituras nunca fallan.** Los valores fuera de rango se recortan (min/max a 0..1023, el punto de
  anclaje a -1024..2047) o se ignoran (un número de región fuera de 0..4095); no se produce ningún error.
* **El punto de anclaje empieza en (0, 0) y es independiente de la esquina.** Escribir `MinX` **no** lo
  mueve. Una región en (96, 0) cuyo punto de anclaje olvidaste escribir se dibuja con el píxel (0, 0) de la
  textura sobre el punto de dibujo, es decir, 96 píxeles a la derecha de donde esperas. (Lo probamos en
  v32sim y con la lógica oficial de la consola, con el mismo resultado). Escribe siempre los seis valores.

El **punto de anclaje** es el pivote de todo: el punto de la región que se coloca exactamente en la
posición de dibujo, y el centro de cualquier escalado y rotación. La elección correcta depende del sprite:

| Sprite | Punto de anclaje | Por qué |
|---|---|---|
| nave, pelota, cualquier cosa que rote o haga zoom | su centro | gira y escala sin moverse |
| un personaje de pie sobre el suelo | centro inferior, entre los pies | `y` es la línea del suelo; un reflejo gira alrededor de los pies |
| tile, elemento del HUD | esquina superior izquierda | las posiciones son coordenadas de maquetación |
| una torre que crece hacia arriba desde un punto | centro inferior | el punto de dibujo es donde se apoya |
| una flecha o un láser | la punta | el punto de dibujo es el objetivo |

`regions.asm` dibuja cada región con su punto de anclaje sobre una pequeña cruz roja, para que veas las
elecciones:

![veinte regiones, cada una dibujada con su punto de anclaje sobre una cruz roja; la hoja completa debajo](images/ch08-regions.png)

Las regiones 2 (el bloque) y 4 (el rótulo) tienen su punto de anclaje en la esquina superior izquierda, la
6 (la torre) en el centro inferior, la 7 (la flecha) en la punta y las demás en el centro. v32sim puede
recuadrar regiones en sus capturas, que es la forma más rápida de comprobar una definición:
`--highlight=TEXTURE:REGION[,...]`, aquí con las veinte:

```sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=400 \
         --highlight=0:0,0:1,0:2,...,0:19 --screenshot-at=30 --screenshot-file=shot-%d.png bin/regions.v32
```

![la misma pantalla con los rectángulos de las regiones recuadrados en rojo](images/ch08-highlight.png)

(`0:2`, `0:4`, etc. son *textura 0, región n*; usa `bios:N` para la textura de la BIOS. El recuadro es el
rectángulo donde se dibuja la región, con el punto de anclaje incluido).

## Definir muchas regiones

Un juego real tiene docenas de regiones. Escribir las 14 líneas de `DEFINE_REGION` para cada una es
posible (la nave, el resplandor, el bloque y la gema de `regions.asm` hacen exactamente eso), pero la
mayoría de las hojas son *regulares*, y hay formas mejores. Cada una tiene su lugar; `regions.asm` usa una
para cada grupo de regiones de la misma hoja y termina con la misma imagen de arriba.

### 1. Una macro por región

```asm
    SELECT_TEXTURE TEX_SHEET            ; primero: las regiones de abajo son de esta textura
    DEFINE_REGION 0,   0,  0,  31, 31,  16, 16       ; nave: punto de anclaje en el centro
    DEFINE_REGION 1,  32,  0,  63, 31,  48, 16       ; resplandor: igual
    DEFINE_REGION 2,  64,  0,  95, 31,  64,  0       ; bloque: punto de anclaje = su esquina superior izquierda
    DEFINE_REGION 3,  96,  0, 127, 31, 112, 16       ; gema
```

Lo mejor para sprites irregulares y para un puñado de regiones. Da nombre a los números de región con
`%define R_SHIP 0` para que el código de dibujo diga `SELECT_REGION R_SHIP`. (`gfx.asm` lo hace).

### 2. Una tabla en ROM, leída por un bucle

Cuando los números son datos, guárdalos como datos. Una fila de siete palabras `integer` por región, y una
rutina que lee filas hasta encontrar un terminador:

```asm
; Datos: id, minx, miny, maxx, maxy, punto de anclaje x, punto de anclaje y   (esquinas inclusivas, píxeles de textura)
_region_table:
    integer 4,    0, 64,  43, 87,    0,  64        ; rótulo: anclaje arriba a la izquierda
    integer 5,   64, 64,  79, 79,   72,  72        ; corazón: centro
    integer 6,   96, 64, 119, 111, 108, 111        ; torre: centro inferior
    integer 7,  128, 64, 159, 79,  159,  72        ; flecha: la punta
    integer -1                                      ; fin de la tabla

; _define_from_table: R2 = dirección de la tabla.  Define regiones de la textura seleccionada.
_define_from_table:
    push  R0
    push  R1
.row:
    mov   R0, [R2]                      ; el id ...
    mov   R1, R0
    ilt   R1, 0
    jt    R1, .done                     ; ... -1 termina la tabla
    out   GPU_SelectedRegion, R0
    mov   R0, [R2 + 1]
    out   GPU_RegionMinX, R0
    mov   R0, [R2 + 2]
    out   GPU_RegionMinY, R0
    mov   R0, [R2 + 3]
    out   GPU_RegionMaxX, R0
    mov   R0, [R2 + 4]
    out   GPU_RegionMaxY, R0
    mov   R0, [R2 + 5]
    out   GPU_RegionHotspotX, R0
    mov   R0, [R2 + 6]
    out   GPU_RegionHotspotY, R0
    iadd  R2, 7                         ; siguiente fila
    jmp   .row
.done:
    pop   R1
    pop   R0
    ret
```

llamada como `mov R2, _region_table` / `call _define_from_table`. La rutina tiene 30 instrucciones, haya
las regiones que haya; la tabla son datos que puedes generar con un script o desde una hoja de cálculo.
Un operando de memoria `[R2 + 3]` es `[register + integer]`, la única forma que indexa. Este es el mejor
método para **hojas irregulares con muchas regiones** y el que hay que usar cuando los números los produce
una herramienta.

### 3. Una cuadrícula definida por un bucle

Una hoja de sprites suele ser una cuadrícula de celdas iguales. `_define_grid` recibe el primer id, la
esquina superior izquierda de la primera celda, el tamaño de celda, el número de columnas y de filas, y
dónde está el punto de anclaje dentro de una celda:

```asm
    mov   R0, 8                         ; primer id
    mov   R1, 128                       ; x0
    mov   R2, 0                         ; y0
    mov   R3, 32                        ; ancho de celda
    mov   R4, 32                        ; alto de celda
    mov   R5, 4                         ; columnas
    mov   R6, 1                         ; filas
    mov   R7, 16                        ; desplazamiento del anclaje dentro de la celda: x
    mov   R8, 16                        ;                                                y
    call  _define_grid                  ; devuelve R0 = el siguiente id libre
```

La rutina (consulta `regions.asm`) calcula el borde izquierdo de cada celda como
`x0 + column * width`, escribe `Min`, luego el punto de anclaje como `left + offset`, luego
`Max = left + width - 1` (¡límites inclusivos!), y lo mismo para y, fila a fila. Los ids consecutivos
hacen que elegir un fotograma de animación sea aritmética: el fotograma `f` del orbe es la región `8 + f`.
Lo mejor para **fotogramas de animación y conjuntos de tiles**.

### 4. Una cuadrícula desenrollada al ensamblar, con `%rep`

Como `DEFINE_REGION` es una macro, el preprocesador puede escribir la cuadrícula por ti
([capítulo 6](06-preprocessor-and-macros.es.md#repetición)):

```asm
    ; ids 12..19: ocho tiles de 16 x 16; %@ cuenta 1, 2, 3 ...
%rep 8
    DEFINE_REGION %eval(11 + %@), %eval((%@ - 1) * 16), 32, %eval((%@ - 1) * 16 + 15), 47, %eval((%@ - 1) * 16), 32
%endrep
```

Eso se expande a ocho líneas `DEFINE_REGION` con los números calculados
(`DEFINE_REGION 12, 0, 32, 15, 47, 0, 32`, luego `13, 16, ...`), 14 instrucciones cada una, **sin bucle y
sin registros en tiempo de ejecución**. Cuesta ROM (8 x 14 instrucciones aquí, frente a 40 de la rutina
con bucle) y ciclos solo al arrancar. Lo mejor cuando la cuadrícula es pequeña, o cuando quieres ver los
números en la salida de `-E -P`; el bucle es mejor cuando la cuadrícula es grande (`%rep 4000` sería
absurdo).

### 5. El Texture Region Editor oficial

El proyecto Vircon32 incluye una herramienta gráfica para esto, **TextureRegionEditor**, en el
repositorio [ComputerSoftware](https://github.com/vircon32/ComputerSoftware) (carpeta
`TextureRegionEditor`; un programa de Windows Forms escrito en Visual Basic, con licencia BSD de 3
cláusulas). Cargas un PNG (**Load PNG texture**), marcas rectángulos sobre la imagen con el ratón (las
herramientas: *Pan view*, *Top-left*, *Bott-right*, *Hotspot*, *Move all*) o escribes los números, y los
organizas como **Single regions** y **Region matrices** (una primera región repetida `Columns` x `Rows`
veces con una `Separation`: exactamente el caso de la cuadrícula de arriba). Después puede:

* **Save project XML** / Load project XML: `<texture-regions>` con elementos `<texture name path>`,
  `<region name left top right bottom hotspot-x hotspot-y>` y `<matrix columns rows separation>`. Este es
  *tu* código fuente: guárdalo junto a los gráficos.
  [`editor/sheet.regions.xml`](examples/ch08-graphics/editor/sheet.regions.xml) es el proyecto de nuestra
  hoja.
* **Export C header**: para el compilador de C (una función `define_regions_NAME()`).
* **Export ASM header**: un archivo en ensamblador para el público de este capítulo. Asigna los **números
  de región automáticamente, primero las regiones sueltas y luego las matrices, en el orden de la lista**,
  y escribe (de `FileExports.vb`, `ExportASMHeader`):

  ```asm
  %include "DefineRegionMatrix.asm"            ; solo si hay matrices

  %define RegionShip  0                        ; un nombre por cada región suelta
  ...
  %define FirstRegionOrb1  8                   ; uno por matriz: el id de su primera región
  %define FirstRegionTile1  12

  _define_regions_sheet:                       ; "tu código de inicialización debe llamar a esta subrutina"
    out GPU_SelectedTexture, sheet             ; el nombre sale del nombre del archivo PNG
    out GPU_SelectedRegion, RegionShip         ; regiones sueltas: seis escrituras en puertos cada una
    out GPU_RegionMinX, 0
    ...
    out GPU_SelectedRegion, FirstRegionOrb1    ; matrices: nueve argumentos apilados y un call
    mov R0, 128
    push R0
    ...                                        ; left, top, right, bottom, hotspot x, hotspot y,
    call _define_region_matrix                 ; columns, rows, separation
    ret
  ```

  El archivo va envuelto en una guarda de inclusión (`%ifndef TEXTUREREGIONS_SHEET`).
  `DefineRegionMatrix.asm` es la propia rutina del editor para las matrices (copiada junto a la
  exportación; el repositorio del editor la tiene, y `examples/ch08-graphics/editor/` tiene una copia
  literal, con licencia BSD: copyright 2022-24 Carra). Toma los nueve valores de la pila, vuelve a leer el
  primer id de `GPU_SelectedRegion` y recorre filas y columnas exactamente igual que `_define_grid`.
  **Modifica de R0 a R7**.

Usar la exportación desde v32as requiere tres pequeños pasos, todos visibles en `regions.asm` compilado con
`-DUSE_EDITOR`:

```sh
$ v32as -DUSE_EDITOR --build-scripts -o obj/regions.vbin regions.asm && ./Make.sh
```

1. **Inclúyela después de tu código**, como cualquier archivo de rutinas (contiene código):
   `%include "editor/sheet_regions.asm"` al final del programa. Su propio
   `%include "DefineRegionMatrix.asm"` se busca respecto a *su* directorio.
2. **Nombra la textura**: la exportación selecciona la textura por el nombre que el editor sacó del nombre
   del archivo (`sheet`), y v32as define el nombre que diste en `%texture`. Así que, o llamas `sheet` a la
   textura en `%texture`, o añades `%define sheet TEX_SHEET` antes de la inclusión, como hace
   `regions.asm`.
3. **Llama a `_define_regions_sheet` una vez**, al arrancar.

> [!NOTE]
> El editor es un programa de Windows y no se pudo ejecutar mientras se escribía este capítulo. Los
> archivos de `examples/ch08-graphics/editor/` los escribe `make_assets.py` siguiendo `FileExports.vb`
> sentencia a sentencia (la misma lista de regiones genera el XML, la exportación ASM y los números usados
> en este capítulo), así que lo que escribe el editor para ese XML tiene esta forma. Lo que *sí* se probó es
> la parte que te importa: la exportación se ensambla con v32as, y `regions.asm -DUSE_EDITOR` produce una
> captura **idéntica byte a byte** a la de las definiciones escritas a mano.

¿Cuál elegir? Una breve guía de decisión:

| Tu hoja | Usa |
|---|---|
| unos pocos sprites, irregulares | líneas `DEFINE_REGION` (1) |
| fotogramas de animación, conjuntos de tiles (regulares) | una cuadrícula: bucle (3) o `%rep` (4) |
| muchas regiones irregulares, o datos de una herramienta | una tabla en ROM (2) |
| te gusta dibujar los rectángulos en pantalla | el editor (5), para cualquiera de los casos anteriores |

En un juego de mapa de tiles ([capítulo 14](14-data-tilemaps-and-saves.es.md#mapas-de-tiles)) los números de
región son simplemente números de tile, así que el caso de la cuadrícula es el que más usarás.

## Dibujar

Dibujar una región consiste en: seleccionar la textura y la región, fijar la posición y dar una orden. El punto de anclaje cae sobre la
posición (**en píxeles de pantalla desde la esquina superior izquierda, con y creciendo hacia abajo**; la pantalla mide 640 x 360; las
coordenadas se recortan a -1000..1640 y -1000..1360 y las partes que quedan fuera de la pantalla se recortan, así que los sprites
parcialmente fuera de la pantalla no dan problemas):

```asm
    SELECT_REGION R_SHIP
    DRAW  64, 80                        ; out GPU_DrawingPointX, ... GPU_DrawingPointY, ... GPUCommand_DrawRegion
```

Hay cuatro órdenes de dibujo. La escala y el ángulo son **puertos aparte** que la orden puede usar o no:

| Orden | Valor | Usa |
|---|---|---|
| `GPUCommand_DrawRegion` | 0x11 | solo la posición |
| `GPUCommand_DrawRegionZoomed` | 0x12 | + `GPU_DrawingScaleX`, `GPU_DrawingScaleY` |
| `GPUCommand_DrawRegionRotated` | 0x13 | + `GPU_DrawingAngle` |
| `GPUCommand_DrawRegionRotozoomed` | 0x14 | + ambos |

Los puertos de escala y el de ángulo son **flotantes** (escribe el patrón de bits: `out GPU_DrawingScaleX, 2.0` lo hace; para usar un
entero, conviértelo antes con `cif`). La escala 1.0 es el tamaño natural, 2.0 el doble de grande en ese eje, y una **escala negativa
refleja** (una escala de -1.0 en x voltea en horizontal; combinada con el punto de anclaje en los pies, un personaje se da la vuelta sin
moverse). El escalado se hace alrededor del punto de anclaje, y luego la rotación alrededor del punto de anclaje. Los valores
persisten: **restablécelos** (1.0 y 0.0), o el siguiente dibujo con zoom o rotado usará los antiguos. Los valores se recortan a
-1024..1024 y un NaN o un infinito se ignora.

**El ángulo está en radianes, y un ángulo positivo gira en el sentido de las agujas del reloj**, porque y crece hacia abajo (el emulador
rota con `x' = x cos a - y sin a`, `y' = x sin a + y cos a` sobre coordenadas de pantalla). La página 1 de `gfx.asm` dibuja una nave cuya
imagen apunta *hacia arriba* con los ángulos 0, 0.7854, 1.5708 y 3.1416:

![naves normales, con zoom, reflejadas, rotadas y con rotozoom; ángulos fijos; una nave que apunta](images/ch08-modes.png)

Arriba, arriba a la derecha, derecha, abajo: en el sentido de las agujas del reloj. Recuérdalo cuando calcules ángulos: `atan2`
([referencia](../asmref.es.md#atan2)) devuelve el ángulo desde el eje +x hacia +y, que en pantalla también es en el sentido de las agujas
del reloj, así que un sprite dibujado apuntando a la **derecha** con ángulo 0 apunta a un objetivo con `angle = atan2(dy, dx)`, y uno
dibujado apuntando **hacia arriba** (como esta nave) necesita `+ pi/2`:

```asm
    mov   R0, R5
    isub  R0, 576                       ; R0 = dx, R1 = dy: el objetivo visto desde la nave
    mov   R1, R6
    isub  R1, 220
    mov   R2, R0
    or    R2, R1
    jf    R2, _aim_skip                 ; atan2(0, 0) es un error de CPU: nunca le pases un vector nulo
    cif   R0
    cif   R1
    atan2 R1, R0                        ; la y PRIMERO: R1 = ángulo desde el eje +x, en sentido horario
    fadd  R1, HALF_PI                   ; la nave apunta HACIA ARRIBA con ángulo 0, no a la derecha
    out   GPU_DrawingAngle, R1
    SELECT_REGION R_SHIP
    DRAW_AS GPUCommand_DrawRegionRotated, 576, 220
_aim_skip:
```

(`DRAW_AS command, x, y` es una macro de cuatro líneas de `gfx.asm`: `DRAW` con la orden que elijas). Un ángulo que gira es un flotante
en RAM: `fadd R0, 0.03` en cada fotograma, y luego `fmod R0, 6.28318531` para mantenerlo pequeño (el puerto se recorta en +-1024
radianes, unos nueve minutos a esa velocidad). El coste de las órdenes con zoom y rotadas está en
[El presupuesto de píxeles](#el-presupuesto-de-píxeles).

## Colores y tintado

Un color es una palabra de 32 bits **`0xAABBGGRR`**: alfa en el byte alto, luego azul, verde, rojo (el rojo en el byte *bajo*; la
notación RGBA habitual está invertida porque las palabras son little-endian). `COLOR_RED` es `0xFF0000FF`, `COLOR_BLUE` `0xFFFF0000`.
Dos puertos reciben colores:

* `GPU_ClearColor` (inicialmente negro opaco) es el color de `GPUCommand_ClearScreen`. `CLEAR COLOR_DARKBLUE` de `hw.inc` lo escribe y
  da la orden.
* **`GPU_MultiplyColor`** (inicialmente `0xFFFFFFFF`, "blanco", neutro) multiplica cada componente de cada píxel dibujado, **alfa
  incluido**. Es el efecto más barato que tiene la GPU: **tintar** un sprite blanco de cualquier color, **desvanecer** con el byte alfa
  (`0x80FFFFFF` dibuja semitransparente), hacer que un sprite destelle en blanco durante un fotograma al recibir daño. Persiste hasta
  que lo cambias:

```asm
    SELECT_REGION R_BLOCK               ; el mismo bloque blanco, cinco colores de multiplicación
    DRAW  40, 70
    TINT  COLOR_RED
    DRAW  160, 70
    ...
    TINT  0x80FFFFFF                    ; blanco, alfa 0x80: semitransparente
    DRAW  520, 70
    TINT  COLOR_WHITE                   ; y de vuelta a neutro
```

Un sprite pensado para tintarse debería estar dibujado en **blanco** (o gris) en la textura, porque la multiplicación solo puede
oscurecer: tintar de verde un sprite rojo da negro. La página 2 de `gfx.asm` (debajo de la demostración de mezcla) muestra el bloque
blanco, rojo, verde, azul y semitransparente, sobre una franja amarilla.

> [!NOTE]
> Un borrado con un color translúcido no borra: un borrado es un rectángulo de pantalla completa dibujado con el modo de mezcla activo,
> así que `0x40000000` mezcla negro sobre el fotograma anterior, un desenfoque de movimiento barato. Cuesta lo mismo que cualquier
> borrado.

## Mezcla

Cómo se combina un píxel dibujado *S* (el color de la textura por `GPU_MultiplyColor`) con el píxel de pantalla *D* es el **modo de
mezcla**, puerto `GPU_ActiveBlending` ([referencia](../asmref.es.md#mezcla)):

| Modo | Valor | Resultado por componente | Uso |
|---|---|---|---|
| `GPUBlendingMode_Alpha` | 0x20 (por defecto) | `S * A + D * (1 - A)` | sprites normales |
| `GPUBlendingMode_Add` | 0x21 | `D + S * A` | luz, fuego, resplandor, explosiones |
| `GPUBlendingMode_Subtract` | 0x22 | `D - S * A` | sombras, oscuridad |

Los resultados se recortan a 0..255. El modo persiste: `out GPU_ActiveBlending, GPUBlendingMode_Alpha` cuando hayas terminado. El mismo
resplandor naranja sobre un panel gris, en los tres modos (página 2 de `gfx.asm`):

![mezcla alfa, aditiva y sustractiva de un mismo sprite de resplandor](images/ch08-blend.png)

Alfa pone una mancha naranja suave sobre el gris; Add aclara hacia el blanco donde la luz es más intensa; Subtract quita el naranja y
deja una sombra azul oscura. **Ten en cuenta que el borrado también respeta el modo**: con Add o Subtract activos, un "borrado" suma o
resta al fotograma anterior en lugar de sustituirlo. Dibuja tus efectos y luego restablece Alpha antes del borrado del siguiente
fotograma.

## Texto

La textura de la BIOS (-1) contiene una fuente cuyo **número de región es el código del carácter** (consulta
[Fuente de la BIOS](../asmref.es.md#fuente-de-la-bios)): `'A'` es la región 65, un espacio es la región 32. Cada carácter mide 10 x 20 píxeles y es
blanco (así que `GPU_MultiplyColor` lo colorea). Imprimir una cadena es, por tanto, un bucle que selecciona la textura de la BIOS y
luego, para cada carácter, selecciona la región igual al código, lo dibuja en x y avanza x en 10: eso es `_print_string` de `text.asm`
([capítulo 6](06-preprocessor-and-macros.es.md#textasm-y-drawasm-rutinas)), que dibuja todos los caracteres, espacios incluidos, y se
detiene en la palabra 0. Los saltos de línea son cosa tuya.

```asm
    mov   R0, 10                        ; x
    mov   R1, 40                        ; y de la parte superior de los caracteres
    mov   R2, _str_hello                ; dirección de la cadena
    call  _print_string                 ; R0 = x tras el último carácter
    ...
_str_hello: string "HELLO"
```

`_print_int` imprime un entero con signo, `_print_centered` centra una cadena en la pantalla. `gfx.asm` añade una macro
`TEXT x, y, "literal"` que pone los caracteres en línea en el código, detrás de un `jmp` y una etiqueta privada (`%%str`), así que un
texto es solo una línea del programa. Cosas que recordar:

* Las rutinas seleccionan **la textura de la BIOS**. Si después dibujas de tu propia hoja, vuelve a seleccionarla: `TEXT` lo hace.
* El **punto de anclaje de las regiones de la fuente es la esquina superior izquierda**, así que `y` es la parte superior del carácter.
* Cada carácter cuesta 10 x 20 = **200 píxeles del presupuesto**, espacios incluidos. Un HUD de 60 caracteres son 12.000 píxeles (el
  0,6% de un fotograma).
* Un **color de multiplicación** tinta el texto: `TINT COLOR_YELLOW` antes de `_print_string`. `_fill_rect` lo restablece a blanco, así
  que tinta después de cualquier rectángulo.
* La textura de la BIOS también contiene otras imágenes (el logotipo de la BIOS y unos cuantos símbolos); es un buen sitio donde mirar
  cuando quieres un símbolo rápido sin dibujos propios.

## Rectángulos

No hay ninguna orden de "rellenar rectángulo", pero la textura de la BIOS tiene la región **256**: **un único píxel blanco**. Dibújalo
con un zoom de (w, h) y cubre exactamente un rectángulo de w x h, y el color de multiplicación lo pinta. Eso es todo lo que hace
`_fill_rect` de `draw.asm`:

```asm
_fill_rect:                             ; R0 = x, R1 = y, R2 = ancho, R3 = alto, R4 = color
    push  R5
    mov   R5, -1
    out   GPU_SelectedTexture, R5       ; textura de la BIOS
    mov   R5, 256
    out   GPU_SelectedRegion, R5        ; su región de un píxel
    out   GPU_MultiplyColor, R4         ; blanco * color = color
    mov   R5, R2
    cif   R5                            ; los puertos de escala reciben flotantes
    out   GPU_DrawingScaleX, R5
    mov   R5, R3
    cif   R5
    out   GPU_DrawingScaleY, R5
    out   GPU_DrawingPointX, R0
    out   GPU_DrawingPointY, R1
    out   GPU_Command, GPUCommand_DrawRegionZoomed
    mov   R5, 1.0                       ; restablece el estado compartido de la GPU
    ...
```

El punto de anclaje de la región 256 es su esquina superior izquierda, así que (x, y) es la esquina del rectángulo. El alfa del color
funciona, así que `0x80FF0000` es un panel azul semitransparente. (Su coste: un dibujo con zoom, ver más abajo: un rectángulo de
100 x 100 son 11.500 píxeles). La página 3 de `gfx.asm` dibuja rectángulos superpuestos y uno translúcido.

## Orden de dibujo

No hay búfer de profundidad ni capas: **el orden de dibujo es el único orden**. Lo que dibujas después tapa lo que dibujaste antes, así
que dibuja primero los fondos, luego el mundo, luego el HUD y luego el texto. La página 3 muestra las dos consecuencias: rojo, luego
verde, luego un azul translúcido; y el texto dibujado antes de un rectángulo queda oculto por él, mientras que el texto dibujado después
queda encima.

![texto, rectángulos y orden de dibujo](images/ch08-text.png)

El orden también importa para el presupuesto: cuando se agota el presupuesto de píxeles, **los dibujos del final del fotograma son los
que se descartan**, así que conviene dibujar lo más importante (normalmente el jugador y el HUD) *antes* que lo opcional (partículas,
decoración del fondo), o mantener el presupuesto holgado.

## El presupuesto de píxeles

En cada fotograma la GPU puede pintar `9 x 640 x 360 = 2,073,600` píxeles, nueve pantallas completas. `GPU_RemainingPixels` empieza
cada fotograma con ese valor y cada orden gasta de él ([referencia](../asmref.es.md#presupuesto-de-píxeles-de-la-gpu)):

* un dibujo cuesta el **ancho x alto** de la región (recortado al tamaño de la *pantalla*, no a lo que es visible: un sprite fuera de la
  pantalla también paga), multiplicado por `1 + 0.15` si tiene zoom (antes se multiplica el tamaño por la escala) `+ 0.25` si está
  rotado;
* un **borrado** cuesta media pantalla: 115.200;
* una vez agotado el presupuesto, el puerto lee **-1** y todas las órdenes siguientes de ese fotograma no dibujan **nada**; se rellena en
  el siguiente fotograma.

La página 4 de `gfx.asm` mide el coste de dibujos individuales leyendo `GPU_RemainingPixels` antes y después (macros `COST_BEGIN` y
`COST_END n`: la diferencia es lo que gastó el dibujo), y luego dibuja N bloques de 64 x 64:

![la tabla de costes y 244 bloques](images/ch08-budget.png)

| Operación | Píxeles | Comprobación |
|---|---|---|
| el borrado | 115.200 | la mitad de 640 x 360 |
| una nave de 32 x 32, normal | 1.024 | 32 x 32 |
| la misma, zoom 2 | 4.710 | 64 x 64 x 1,15 |
| la misma, rotada | 1.280 | 32 x 32 x 1,25 |
| rotozoom 2 | 5.734 | 64 x 64 x 1,40 |
| un rectángulo de 100 x 100 | 11.500 | 100 x 100 x 1,15 (un dibujo con zoom) |

Los números de la tabla son lo que el programa lee del puerto; ejecutamos el mismo cartucho **tanto** en v32sim como con la lógica oficial
de la consola (`v32orun`) y las palabras de RAM que los contienen son idénticas (`0x1C200 0x400 0x1266 0x500 0x1666 0x2CEC`). Una página 4
vacía gasta 165.110 píxeles por fotograma (`--frame-stats` de v32sim: el 7,96% del presupuesto), de los que 115.200 son el borrado y unos
25.000 son 125 caracteres de texto. Con 244 bloques en pantalla (como en la captura), el marcador amarillo dibujado el último, abajo a la
izquierda, sigue ahí; a partir de unos 460 bloques (1.908.490 / 4.096) el presupuesto se agota, el puerto lee **-1** y el marcador
desaparece.

Cómo vivir dentro de él:

* **Cuenta en pantallas.** 2.073.600 son nueve pantallas: un fondo de pantalla completa cuesta una pantalla (230.400), así que un puñado
  de capas de pantalla completa es asumible, cien capas translúcidas no.
* **Un sprite de 32 x 32 son 1.024 píxeles, así que en un fotograma caben unos 2.000.** El zoom cuesta un 15% más, la rotación un 25%
  más.
* **Los rectángulos con zoom son baratos por llamada, no por píxel**: llenar la pantalla con ellos cuesta una pantalla. Usa una región de
  textura (un fondo dibujado) en lugar de 100 rectángulos cuando puedas.
* **No borres para luego volver a dibujar un fondo de pantalla completa**: el fondo ya cubre la pantalla; sáltate el borrado y ahorra
  115.200 píxeles. (Mantenlo si hay partes de la pantalla que no quedan cubiertas).
* **Mide.** `v32sim --frame-stats=FILE` escribe una fila por fotograma con los píxeles gastados (`gpu_pct`) y los ciclos, e imprime las
  regiones a las que más se ha cargado (`--frame-stats-top=N`); un vistazo rápido te dice si tu cuello de botella es la CPU o la GPU.
  Dentro del juego, lee `GPU_RemainingPixels` al final del fotograma y muestra `2073600 - value`.
* Cuando desaparecen sprites del **final** de tu orden de dibujo, es el presupuesto.

## Juntándolo todo

`regions.asm` y `gfx.asm` son los dos programas de este capítulo. Compílalos y ejecútalos así (desde `examples/ch08-graphics`):

```sh
$ v32as --build-scripts -o obj/regions.vbin regions.asm && ./Make.sh
$ v32as --build-scripts -o obj/gfx.vbin gfx.asm && ./Make.sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=700 --screenshot-at=100 --screenshot-file=shot-%d.png \
         --input='Start@5-7,Start@10-12,Start@15-17,Up@30-90' bin/gfx.v32
```

`gfx.asm`: **Start** pasa por cuatro páginas (modos de dibujo, color y mezcla, texto y rectángulos, el presupuesto); en la página 1 la
cruceta mueve el objetivo al que apunta la nave de la derecha; en la página 4 **Up** y **Down** cambian el número de bloques. Muestra las
técnicas del capítulo tal como las escribiría un juego: una tabla de saltos de páginas (capítulo 7), las macros locales `DRAW_AS`,
`SCALE`, `TEXT`, `NUM`, `RECT`, que hacen que el código de dibujo se lea como un guion, y el medidor de costes. Ejecútalo en v32sim con
entrada guionizada y capturas de cada página.

Algunas cosas que probar:

* Define la región de la **torre** con su punto de anclaje en la esquina superior izquierda, dibújala y mira dónde cae; luego en el
  centro inferior.
* Haz que `_define_grid` admita un **hueco** entre celdas (la `Separation` del editor).
* Dibuja 600 bloques y usa `--frame-stats-top=5` para ver a qué región se le carga más.
* Escribe un efecto `FADE_TO color, frames` con `GPU_MultiplyColor` y un contador en RAM.

---

← [7. Bucle de juego y temporización](07-game-loop-and-timing.es.md) · [Índice](README.es.md) · [9. Entrada](09-input.es.md) →
