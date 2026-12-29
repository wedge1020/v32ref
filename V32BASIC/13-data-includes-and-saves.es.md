[English](13-data-includes-and-saves.md) | **Español** | [Français](13-data-includes-and-saves.fr.md)

# 13. Datos, inclusiones y guardado

Un juego es, sobre todo, datos: mapas, niveles, oleadas, nombres, tablas de números. Este capítulo trata de los tres sitios donde viven esos datos en un programa de V32BASIC. `DATA` los guarda dentro del programa, donde el código puede leerlos en orden. `'$INCLUDE` los guarda en un archivo propio, que un script puede generar o una persona puede editar sin tocar el código. Y la tarjeta de memoria guarda lo que el jugador ha conseguido, las puntuaciones máximas y los mejores tiempos, de una ejecución del cartucho a la siguiente.

Los mapas dibujados en un editor de mapas no necesitan `DATA`: consulta [Mapas de tiles desde Tiled](#mapas-de-tiles-desde-tiled).

El ejemplo es un pequeño juego de laberintos, [ch13-data/data.bas](examples/ch13-data/data.bas). Sus dos laberintos son `DATA` en un archivo de inclusión, y el mejor tiempo de cada uno se guarda en la tarjeta de memoria.

![FIRST STEPS, un laberinto de pasillos oscuros entre paredes azules, un cuadrado verde en la salida y uno amarillo en la meta, TIME 0.3, BEST 3.8, y BEST TIMES LOADED FROM THE CARD abajo](images/ch13-mazes.png)

## Contenido

- [DATA y READ](#data-y-read)
  - [Qué es un elemento](#qué-es-un-elemento)
  - [RESTORE y etiquetas](#restore-y-etiquetas)
  - [Leer rápido una tabla de cadenas](#leer-rápido-una-tabla-de-cadenas)
  - [Dónde se guarda DATA](#dónde-se-guarda-data)
- [Archivos de inclusión](#archivos-de-inclusión)
  - [Archivos de inclusión generados](#archivos-de-inclusión-generados)
- [Mapas de tiles desde Tiled](#mapas-de-tiles-desde-tiled)
- [El juego de laberintos](#el-juego-de-laberintos)
- [Guardar en la tarjeta de memoria](#guardar-en-la-tarjeta-de-memoria)
  - [SAVEDATA y LOADDATA](#savedata-y-loaddata)
  - [De quién es la tarjeta](#de-quién-es-la-tarjeta)
  - [Diseñar lo que va en un archivo](#diseñar-lo-que-va-en-un-archivo)
  - [Errores](#errores)
- [Probar el guardado sin una persona](#probar-el-guardado-sin-una-persona)
- [Ideas](#ideas)

## DATA y READ

Las líneas `DATA` son una lista de elementos escrita dentro del programa. `READ` toma el siguiente, y el que viene después en el siguiente `READ`, estén donde estén las líneas `DATA`:

```basic
READ who$, score
PRINT who$; score
DATA "ADA", 900
```

Todas las líneas `DATA` de un programa, incluidas las de los archivos de inclusión, forman una sola lista en el orden en que están escritas, como si estuvieran en una única línea larga. Una línea `DATA` dentro de un `SUB` pertenece a esa lista igualmente; no se ejecuta, y el sitio donde está no cambia nada salvo su lugar en la lista. Leer más allá del último elemento detiene el programa con `Out of DATA`.

### Qué es un elemento

Los elementos se separan con comas. Un elemento puede ser:

| Elemento | Se lee en una cadena como | Se lee en un número como |
|---|---|---|
| `12.5`, `-4`, `3E2` | su texto, `"12.5"` | el número |
| `&HFF`, `&O17` | su texto | 255, 15 |
| `HELLO WORLD` (sin comillas) | `"HELLO WORLD"`, sin los espacios de alrededor | `Syntax error` |
| `"A, B"` (con comillas) | `"A, B"`: las comillas le permiten contener comas y espacios en los extremos | `Syntax error` |
| nada, como en `1, , 3` | `""` | 0 |

Ese es el comportamiento de QBasic, `Syntax error` incluido: una palabra donde se lee un número casi siempre es una línea `DATA` desacompasada con sus `READ`, y detenerse ahí es más amable que leer un cero y seguir. El archivo `tests/data_read.bas` del paquete de V32BASIC prueba cada fila de la tabla.

### RESTORE y etiquetas

`RESTORE` a secas vuelve al primer elemento del programa. `RESTORE etiqueta` va al primer elemento después de la etiqueta, así que un programa puede tener varias tablas y leer cualquiera de ellas, tantas veces como quiera y en cualquier orden:

```basic
Maze1:
DATA "FIRST STEPS"
DATA "################"
...
Maze2:
DATA "THE LONG WAY"
...

SUB LoadMaze (n)
    IF n = 0 THEN RESTORE Maze1 ELSE RESTORE Maze2
    READ mazeName$
    ...
END SUB
```

La etiqueta es una etiqueta normal, `nombre:` al principio de una línea, o un número de línea. No tiene por qué estar justo antes de una línea `DATA`: `RESTORE` va al primer elemento escrito después de ella. Una etiqueta de un archivo de inclusión se puede usar en cualquier parte del programa.

Lee una tabla a través de una etiqueta siempre que se lea más de una vez. Snake lee sus cinco jugadores inventados cada vez que se reinicia una tabla, y el scroller lee sus tablas de nivel al comienzo de cada nivel ([capítulo 11](11-tutorial-snake.es.md#la-tabla-de-puntuaciones-máximas), [capítulo 12](12-tutorial-scroller.es.md#cargar-un-nivel)): con un `RESTORE` delante de cada lectura, no importa lo que se haya leído antes.

La tabla de un nivel suele ser una lista cuya longitud el código no debería necesitar conocer. Termínala con un elemento que no pueda ser real, y lee hasta que aparezca:

```basic
Level1:
DATA "SECTOR 1", 1.5
DATA 700, 0, 4, 150, 50,    1000, 0, 3, 120, 60,    1150, 1, 1, 0, 0
...
DATA -1

    READ levelName$, scroll
    i = 0
    DO
        READ waveX(i)
        IF waveX(i) < 0 THEN EXIT DO
        READ waveKind(i), waveCount(i), waveY(i), waveGap(i)
        i = i + 1
    LOOP
```

### Leer rápido una tabla de cadenas

Un mapa escrito como cadenas, una por fila y un carácter por casilla, es fácil de dibujar a ojo y de editar. Convertirlo en números es un bucle sobre cada carácter, y la forma habitual de mirar un carácter, `MID$(row$, c + 1, 1)`, construye cada vez una cadena nueva de un carácter. En una pantalla de 640 x 360 con tiles de 40 píxeles son 144 cadenas, lo que no es nada; en el mapa de 900 tiles del scroller es más trabajo del que cabe en un fotograma.

`ASC(s$, n)` es el código del carácter número `n` de `s$`, leído donde está, sin construir nada:

```basic
    FOR r = 0 TO ROWS - 1
        READ row$
        FOR c = 0 TO COLS - 1
            ch = ASC(row$, c + 1)               ' el código del carácter, sin crear una cadena
            wall(r, c) = ch = 35                ' "#": -1 para una pared, 0 para lo demás
            IF ch = 83 THEN px = c: py = r      ' "S"
            IF ch = 69 THEN ex = c: ey = r      ' "E"
        NEXT
    NEXT
```

Los códigos se escriben como números, con el carácter en un comentario, porque comparar dos números enteros es la prueba más barata que hay. `wall(r, c) = ch = 35` guarda la propia comparación: -1 cuando es verdadera, 0 cuando no ([capítulo 5](05-basic-on-vircon32.es.md#verdadero-falso-y-los-operadores-lógicos)).

### Dónde se guarda DATA

V32BASIC convierte toda la lista en una única tabla constante en el C que genera, cada elemento con su texto, su número y si es un número o no:

```c
static const bas_datum bas_data_table[] = {
    {11, "FIRST STEPS", 0, 0},
    {16, "################", 0, 0},
    {16, "#S.....#.......#", 0, 0},
    ...
```

La tabla se construye cuando se traduce el programa y va al cartucho con el código. `READ` avanza una posición por ella y `RESTORE` fija la posición; una etiqueta no es más que un índice en la tabla. Así que `DATA` no cuesta nada al arrancar, un `READ` de un número son unas pocas instrucciones, y un `READ` en una cadena copia sus caracteres, como cualquier asignación a una cadena. Un programa puede tener tanto `DATA` como quepa en el cartucho.

`DATA` no puede cambiar mientras el programa se ejecuta. Lo que cambia va en arrays, rellenados desde `DATA` una sola vez, como los laberintos y los tiles del scroller.

## Archivos de inclusión

`'$INCLUDE: 'archivo'` lee otro archivo fuente en el lugar del comentario, como si sus líneas estuvieran escritas ahí:

```basic
'$INCLUDE: 'mazes.bi'
```

- Es un metacomando, un comentario que V32BASIC lee, así que también funciona después de `REM`: `REM $INCLUDE: 'mazes.bi'`.
- La ruta es relativa al archivo que lo nombra, así que un archivo de inclusión puede incluir a sus vecinos por su nombre, esté donde esté el programa que lo usa.
- Un archivo de inclusión puede contener todo lo que puede contener un programa: `DATA` y etiquetas, `CONST`, `TYPE`, `DIM SHARED`, `SUB` y `FUNCTION`, incluso código que se ejecuta. `.bi`, de *BASIC include*, es la costumbre de QBasic para su nombre.
- Los archivos pueden incluir archivos, hasta 16 niveles. Un archivo que se incluye a sí mismo, directamente o a través de otros, es un error, igual que un archivo que no se puede abrir.
- Un error dentro de un archivo de inclusión se informa con el nombre y la línea de ese archivo: `inc/bad.bi:2: error: ...`.

El lugar donde va una inclusión importa en un sentido: lo que contiene está en el programa en ese lugar. Las constantes y los `TYPE` deben definirse antes de usarse, así que sus inclusiones van cerca del principio; `DATA` y los procedimientos pueden ir en cualquier parte, y el juego de laberintos pone sus laberintos al final, donde no molestan.

Un `TEXTURE("archivo")` o `SOUNDFILE("archivo")` dentro de un archivo de inclusión nombra su archivo de forma relativa al programa principal, no a la inclusión, porque esos archivos se buscan al empaquetar el cartucho, desde la carpeta del programa principal.

### Archivos de inclusión generados

Los mejores archivos de inclusión son los que nadie escribe a mano. El `make_assets.py` del scroller dibuja la hoja de sprites y, ya que sabe dónde está cada imagen, también escribe `layout.bi`: un `CONST` para cada imagen y un `SPRITEDEF` con su rectángulo y su punto de anclaje (hotspot). También escribe el mapa de cada nivel como un `.bi` de líneas `DATA` ([capítulo 12](12-tutorial-scroller.es.md#los-recursos)). Así, los números del programa no pueden discrepar de las imágenes, y cambiar los gráficos consiste en volver a ejecutar el script.

Cualquier herramienta que sepa escribir texto puede hacerlo: un editor de niveles que guarde líneas `DATA`, un script que convierta lo exportado por un editor de tiles en un `.bi`, una hoja de cálculo guardada como texto. Pon un comentario al principio que diga que el archivo es generado y con qué, para que nadie lo edite a mano y pierda el cambio la próxima vez que se genere.

## Mapas de tiles desde Tiled

Un nivel dibujado en un editor de mapas no tiene que convertirse antes en `DATA`. `TILEMAP` lee una capa de un mapa guardado por [Tiled](https://www.mapeditor.org) (hacen falta V32BASIC y v32cc `20261224-dev` o posterior):

```basic
TILEMAP level, "maps/level.tmx"             ' the map's first tile layer
TILEMAP walls, "maps/level.tmx", "walls"    ' the layer called "walls"
```

Un `.tmx` se puede dibujar en Tiled o en el editor de mapas de tiles del [IDE de v32emu](../v32emu-ide.es.md). Sin nombre de capa, es la primera capa de tiles. La sentencia da al programa:

- `name(row, column)`, el tile de ese sitio. Las filas y las columnas se cuentan desde 0, la de arriba primero. Es de solo lectura: el mapa se queda en la ROM del cartucho, y asignar a un tile es un error. Un mapa que cambia durante la partida se copia en un array tuyo.
- Las constantes `name_WIDTH` y `name_HEIGHT` (el tamaño en tiles) y `name_TILE_WIDTH` y `name_TILE_HEIGHT` (el tamaño de un tile en píxeles). Sirven en `CONST` y como límites de arrays, así que `DIM seen(level_HEIGHT - 1, level_WIDTH - 1)` sigue al mapa.

Los números son los del `tiled2vircon` oficial: los tiles se cuentan desde 0, y **un hueco vacío también es 0**. Deja vacío el primer tile de la imagen del conjunto de tiles, para que 0 tenga un solo significado. Un tile volteado o girado conserva solo su número, con un aviso. Los datos de capa pueden ser CSV, XML o Base64 (sin comprimir, zlib o gzip); no se leen mapas infinitos ni Zstandard. La ruta es relativa a la carpeta del programa, una fila o columna fuera del mapa es `Subscript out of range`, y una capa que no existe es un error que enumera las que hay:

```text
bad.bas:1: error: TILEMAP: "./assets/room.tmx" has no layer "nope"; it has "scenery", "walls"
```

**Un `.vmap` en `TILEMAP`.** `TILEMAP` también admite un `.vmap`, con el ancho del mapa en tiles detrás del archivo y, si quieres, el alto (necesita V32BASIC y v32cc `20261229-dev` o posteriores): `TILEMAP walls, "maps/walls.vmap", 20, 11`. El archivo no contiene más que los números de los tiles, así que el ancho no se puede omitir; `walls_WIDTH` y `walls_HEIGHT` quedan definidas, pero no los dos tamaños del tile. Da también el alto: se comprueba, mientras que un ancho equivocado que resulte dividir el número de tiles pasa inadvertido y deforma el mapa. Si tienes el `.tmx`, nombrarlo es más sencillo. Un `tiled2vircon` publicado (hasta la v26.11.05) escribe un `.vmap` defectuoso cuando el Tile Layer Format del mapa es Base64: ponlo en CSV, o convierte con MEDIAtoVIRCON.

[room.bas](examples/ch13-data/room.bas) lee dos capas de [assets/room.tmx](examples/ch13-data/assets/room.tmx), una sala de 20 x 11: `scenery`, que solo se dibuja, y `walls`, que además detiene al jugador. Como el número de un tile es el de su sprite, dibujar es `SPRITE t`. Las paredes cierran la sala, así que el jugador nunca pregunta por un sitio fuera del mapa.

![Una sala con paredes de ladrillo, arbustos verdes y un pequeño jugador amarillo detenido contra una pared que cuelga del techo](images/ch13-room.png)

```basic
' room.bas -- dos capas de un mapa de Tiled: una solo se dibuja, otra se dibuja y es sólida
'$TITLE: 'V32BASIC ROOM'
DEFINT A-Z

CONST SHEET = TEXTURE("assets/room.png")
CONST SPBUSH = 1, SPBRICK = 2, SPPLAYER = 3     ' el número de un tile es el de su sprite
CONST SIZE = 24                                 ' el jugador mide 24 x 24 píxeles
CONST BLEFT = 0, BRIGHT = 1, BUP = 2, BDOWN = 3

TILEMAP scenery, "assets/room.tmx"              ' la primera capa de tiles del mapa
TILEMAP walls, "assets/room.tmx", "walls"       ' la capa llamada "walls"

SPRITEDEF SPBUSH, SHEET, (32, 0)-(63, 31)
SPRITEDEF SPBRICK, SHEET, (64, 0)-(95, 31)
SPRITEDEF SPPLAYER, SHEET, (96, 0)-(119, 23)

px = 64: py = 64
COLOR , RGB(100, 170, 255)
DO
    nx = px + 2 * (PAD(BLEFT) - PAD(BRIGHT))    ' PAD vale -1 mientras se mantiene el botón
    ny = py + 2 * (PAD(BUP) - PAD(BDOWN))
    IF IsFree(nx, py) THEN px = nx              ' un eje cada vez
    IF IsFree(px, ny) THEN py = ny

    CLS
    FOR row = 0 TO scenery_HEIGHT - 1
        FOR column = 0 TO scenery_WIDTH - 1
            x = column * scenery_TILE_WIDTH
            y = row * scenery_TILE_HEIGHT
            t = scenery(row, column)
            IF t THEN SPRITE t, (x, y)          ' 0 es un hueco vacío
            t = walls(row, column)
            IF t THEN SPRITE t, (x, y)
        NEXT
    NEXT
    SPRITE SPPLAYER, (px, py)
    VSYNC
LOOP

' ¿está el píxel (x, y) en una pared?
FUNCTION WallAt (x, y)
    WallAt = walls(y \ walls_TILE_HEIGHT, x \ walls_TILE_WIDTH) <> 0
END FUNCTION

' ¿puede estar el jugador con la esquina superior izquierda en (x, y)?
FUNCTION IsFree (x, y)
    r = x + SIZE - 1
    b = y + SIZE - 1
    IsFree = NOT (WallAt(x, y) OR WallAt(r, y) OR WallAt(x, b) OR WallAt(r, b))
END FUNCTION
```

```sh
$ cd examples/ch13-data
$ V32BASIC room.bas -o obj/room.vbin --rom-xml=obj/room.xml && ./Make.sh        # bin/room.v32
```

## El juego de laberintos

[data.bas](examples/ch13-data/data.bas) recorre dos laberintos, un paso por cada pulsación de la cruceta. Llegar a la meta lleva al otro laberinto, y un tiempo mejor que el mejor se guarda en la tarjeta.

Los laberintos están en [mazes.bi](examples/ch13-data/mazes.bi): una etiqueta, un nombre y nueve filas de dieciséis caracteres cada una:

```basic
' mazes.bi -- los laberintos de data.bas, que los incluye con '$INCLUDE. Cada laberinto es una etiqueta,
' un nombre y 9 filas de 16 caracteres: '#' pared, '.' suelo, 'S' la salida, 'E' la meta.
Maze1:
DATA "FIRST STEPS"
DATA "################"
DATA "#S.....#.......#"
DATA "#.####.#.#####.#"
...
```

Los movimientos usan `PADPRESSED`, que vale -1 solo en el fotograma en que se pulsa un botón, así que una pulsación es un paso ([capítulo 8](08-input.es.md)):

```basic
DO
    clock = clock + 1
    nx = px + PADPRESSED(BLEFT) - PADPRESSED(BRIGHT)     ' -1 en el fotograma en que se pulsa un botón
    ny = py + PADPRESSED(BUP) - PADPRESSED(BDOWN)
    IF NOT wall(ny, nx) THEN px = nx: py = ny
    IF px = ex AND py = ey THEN
        IF clock < best(maze) THEN best(maze) = clock: SaveBest
        maze = (maze + 1) MOD MAZES
        LoadMaze maze
    END IF
    ...
    VSYNC
LOOP
```

Todos los laberintos están cerrados por paredes, así que `nx` y `ny` nunca pueden salirse del array. El tiempo se cuenta en fotogramas y se muestra en segundos con un decimal: `frames \ 6` décimas.

## Guardar en la tarjeta de memoria

Una consola Vircon32 tiene una ranura para una tarjeta de memoria, y una tarjeta pertenece a un juego. V32BASIC guarda en ella hasta 16 archivos pequeños para el programa, cada uno una lista de números y cadenas con un nombre. Los archivos de texto escritos con `OPEN`, `PRINT #` e `INPUT #` de QBasic viven también en la tarjeta y cuentan entre los 16 (hace falta V32BASIC `20261221-dev` o posterior). `CARDFILE$(n)` da el nombre del archivo n de la tarjeta y `CARDFREE` es el número de palabras todavía libres.

### SAVEDATA y LOADDATA

`SAVEDATA` escribe un archivo; `LOADDATA` lo vuelve a leer, en el mismo orden:

```basic
SAVEDATA "BEST1", best()                    ' un array entero
LOADDATA "BEST1", best()

SAVEDATA "OPTIONS", volume, difficulty, name$
LOADDATA "OPTIONS", volume, difficulty, name$
```

- Un elemento es cualquier expresión para `SAVEDATA`, y cualquier variable, elemento de array o campo de registro para `LOADDATA`. `name()` es un array entero, que ya debe estar dimensionado con `DIM` al tamaño que se guardó. Una variable de registro se guarda y se carga campo a campo.
- Volver a guardar sustituye el archivo. `KILL "BEST1"` lo elimina, y `FILEEXISTS("BEST1")` pregunta si existe.
- Un nombre de archivo tiene de 1 a 23 caracteres.
- `LOADDATA` comprueba el archivo entero antes de cambiar nada: o todas las variables reciben su valor o, ante un error, ninguna lo recibe. Un número guardado como INTEGER se carga en un SINGLE y al revés; una cadena donde se lee un número es `Type mismatch`. Un archivo puede contener más elementos de los que se leen, así que una versión más nueva de un juego puede añadir elementos al final y una más antigua sigue leyendo su parte.

El juego de laberintos guarda un array de mejores tiempos, una entrada por laberinto:

```basic
' los mejores tiempos de la tarjeta, si los tiene; CARDSTATE dice qué tipo de tarjeta hay en la ranura
SUB LoadBest
    FOR i = 0 TO MAZES - 1: best(i) = NOTIME: NEXT
    SELECT CASE CARDSTATE
    CASE 0
        cardNote$ = "NO MEMORY CARD: TIMES ARE NOT KEPT"
    CASE 1
        IF FILEEXISTS(BESTFILE$) THEN
            LOADDATA BESTFILE$, best()          ' un array entero, tal como se guardó
            cardNote$ = "BEST TIMES LOADED FROM THE CARD"
        ELSE
            cardNote$ = "THE CARD HAS NO TIMES YET"
        END IF
    CASE 2
        cardNote$ = "NEW CARD: TIMES WILL BE KEPT"
    CASE 3
        cardNote$ = "ANOTHER GAME'S CARD: TIMES ARE NOT KEPT"
    END SELECT
END SUB

' escribe los tiempos, cuando la tarjeta es nuestra o está en blanco (una tarjeta en blanco pasa a ser nuestra)
SUB SaveBest
    IF CARDSTATE = 1 OR CARDSTATE = 2 THEN
        SAVEDATA BESTFILE$, best()
        cardNote$ = "NEW BEST TIME SAVED ON THE CARD"
    END IF
END SUB
```

Guarda cuando haya pasado algo que valga la pena conservar, un nuevo mejor tiempo o el final de una partida, no en cada fotograma. Guardar es rápido, pero no se gana nada escribiendo los mismos números sesenta veces por segundo.

### De quién es la tarjeta

`CARDSTATE` dice qué hay en la ranura:

| `CARDSTATE` | La ranura contiene | `SAVEDATA` | `LOADDATA` |
|---|---|---|---|
| 0 | ninguna tarjeta | `Device unavailable` | `Device unavailable` |
| 1 | la tarjeta de este programa | escribe | lee |
| 2 | una tarjeta en blanco | escribe, y la tarjeta pasa a ser de este programa | `File not found`: no tiene archivos |
| 3 | la tarjeta de otro juego | `Permission denied` | `File not found`: se lee como vacía |

Una tarjeta queda marcada como de un juego por su **ID de guardado**, un nombre que se escribe en ella la primera vez que el juego guarda. El ID de guardado del programa es el metacomando `'$SAVEID`:

```basic
'$SAVEID: 'V32BASIC MAZES'
```

Si no lo hay, es el `'$TITLE`, y si tampoco, el nombre de archivo del programa. Solo cuentan los primeros 20 caracteres. Pon un ID de guardado en todo juego que guarde, y mantenlo igual de una versión del juego a la siguiente: si lo cambias, la tarjeta de cada jugador pasa a ser la tarjeta de otro juego, en la que la nueva versión nunca escribirá.

V32BASIC nunca escribe en la tarjeta de otro juego, ni siquiera para sustituirla: puede que el jugador quiera esas partidas guardadas. Un juego que encuentre una debería decirlo, como hacen el juego de laberintos y Snake, y jugar sin guardar.

### Diseñar lo que va en un archivo

Unas cuantas reglas mantienen el guardado funcionando a medida que el juego crece:

- **Nombra un archivo según lo que contiene, y dale un nombre nuevo cuando eso cambie.** El juego de laberintos guarda sus tiempos en `BEST1`. Si una versión posterior guarda más cosas por laberinto, un mejor recorrido además de un mejor tiempo, guarda `BEST2` y lee `BEST1` solo para traer los tiempos antiguos. Nunca intenta leer un archivo con un formato que no espera.
- **Añade al final.** Un elemento nuevo al final de un archivo no molesta a una versión que solo lee los elementos anteriores.
- **Comprueba lo que importa.** `LOADDATA` comprueba que el archivo esté completo y que cada elemento sea del tipo que se lee, pero no lo que significan los números: una puntuación modificada en la tarjeta se carga como cualquier otra. Snake guarda una suma de comprobación de su tabla junto con la tabla, y empieza una tabla nueva cuando las dos no coinciden ([capítulo 11](11-tutorial-snake.es.md#la-tarjeta-de-memoria)).
- **Comprueba los números que indexan arrays.** Un número de nivel cargado se convierte en un subíndice. Con las comprobaciones de límites activadas, uno incorrecto detiene el programa con `Subscript out of range` la primera vez que se usa; es mejor comprobarlo después de la carga y volver al nivel 1.

### Errores

Una sentencia de tarjeta que no puede hacer lo que se le pide detiene el programa con el mensaje de QBasic, como cualquier error en tiempo de ejecución ([capítulo 5](05-basic-on-vircon32.es.md#errores-en-tiempo-de-ejecución)):

| Mensaje | Causa |
|---|---|
| `Device unavailable` | no hay tarjeta en la ranura |
| `Permission denied` | `SAVEDATA` o `KILL` en la tarjeta de otro juego |
| `File not found` | `LOADDATA` o `KILL` de un archivo que no existe |
| `Disk full` | se han agotado las 256K palabras de la tarjeta, o sus 16 archivos |
| `Input past end of file` | `LOADDATA` pide más elementos de los que contiene el archivo |
| `Type mismatch` | `LOADDATA` lee una cadena en un número, o al revés |
| `Bad file name` | un nombre vacío o de más de 23 caracteres |

No hay `ON ERROR` para capturarlos. En su lugar, pregunta antes: `CARDSTATE` antes de cualquier sentencia de tarjeta, `FILEEXISTS` antes de `LOADDATA` y `KILL`, y el mismo número de elementos en un `LOADDATA` que en el `SAVEDATA` que escribió el archivo. El juego de laberintos hace las tres cosas, y que no haya tarjeta, que esté en blanco o que sea de otro juego nunca es un error.

## Probar el guardado sin una persona

v32sim puede jugar al juego de laberintos, tarjeta incluida. `--blank-card` en el `tests/mkcart.py` del paquete de V32BASIC crea una tarjeta vacía, `-M` la pone en la ranura, y `--input` pulsa los botones en los fotogramas indicados. Un recorrido por el primer laberinto, una pulsación cada 8 fotogramas:

```sh
$ python3 .../V32BASIC/tests/mkcart.py --blank-card card.memc
$ v32sim -r -q --fast --max-frames=300 -M card.memc \
      --input='DOWN@20,DOWN@28,DOWN@36,DOWN@44,DOWN@52,DOWN@60,RIGHT@68,...,DOWN@228' \
      --screenshot-at=10,240 bin/data.v32
```

En el fotograma 10 el juego muestra `NEW CARD: TIMES WILL BE KEPT`; en el fotograma 240 está en el segundo laberinto, con `NEW BEST TIME SAVED ON THE CARD`. v32sim vuelve a escribir la tarjeta en `card.memc` al terminar, así que una segunda ejecución con la misma tarjeta empieza con `BEST TIMES LOADED FROM THE CARD` y el mejor tiempo del primer laberinto, 3,8 segundos: la imagen del principio del capítulo. Una ejecución sin `-M` muestra la línea de sin tarjeta, y ambas ejecuciones son una prueba que puede ir en un script.

## Ideas

- **Un tercer laberinto.** Añade `Maze3:` a `mazes.bi`, sube `MAZES` y dale a `LoadMaze` un tercer `RESTORE`. A partir de tres, un `SELECT CASE` se lee mejor que varios `IF` anidados.
- **Laberintos a partir de un dibujo.** Un script corto que convierta un PNG en blanco y negro en líneas `DATA`, un carácter por píxel, y escriba `mazes.bi`.
- **El mejor recorrido.** Guarda los movimientos de la mejor partida como una cadena y reprodúcelos como un fantasma. Dale al archivo un nombre nuevo, como se explica [más arriba](#diseñar-lo-que-va-en-un-archivo).
- **Opciones en la tarjeta.** El volumen y una elección de colores, guardados en un archivo propio, para que los tiempos y las opciones nunca dependan unos de otros.

---

← [12. Tutorial: un scroller](12-tutorial-scroller.es.md) · [Índice](README.es.md) · [14. Memoria y ensamblador](14-memory-and-assembly.es.md) →
