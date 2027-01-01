[English](14-data-tilemaps-and-saves.md) | **Español** | [Français](14-data-tilemaps-and-saves.fr.md)

# 14. Datos, mapas de tiles y partidas guardadas

Un juego es código y *datos*: diseños de niveles, tablas de consulta, rectángulos de sprites, récords. Este capítulo trata de los datos. Verás cómo se escriben y se leen tablas en v32as (`integer`, `float`, `pointer` y `string`), cómo meter en el cartucho un archivo binario generado por un script (`datafile`), cómo hacer que el ensamblador *calcule* una tabla por ti con `%rep` y `%eval` (una tabla de senos), un formato de **mapa de tiles** con una cámara que dibuja solo lo que está en pantalla, cómo copiar datos de la ROM a la RAM con `movs` cuando necesitas modificarlos, y cómo guardar una partida en la **tarjeta de memoria** de forma segura.

Necesitas [4. Lo esencial del ensamblador](04-assembly-essentials.es.md), [6. El preprocesador y las macros](06-preprocessor-and-macros.es.md) y [8. Gráficos](08-graphics.es.md); [12. Tutorial: Snake](12-tutorial-snake.es.md) usa una primera forma, sencilla, de la tarjeta de memoria. Los programas están en [`examples/ch14-data/`](examples/ch14-data/README.es.md), que también tiene un [README](examples/ch14-data/README.es.md) con el formato del mapa de tiles. La versión de Lua de este capítulo es [14. Mapas de tiles y guardado](../v32lua/14-tilemaps-and-saves.es.md); allí el compilador oculta la mayor parte de la memoria; aquí la ves entera.

> [!NOTE]
> Todo lo que sigue se ensambló con v32as `20270101-release` y se ejecutó en [v32sim](https://github.com/wedge1020/v32sim) con entrada guionizada; todos los bloques de salida son reales. Compila cualquier programa del capítulo desde `examples/ch14-data/` con `v32as --build-scripts -o obj/NAME.vbin NAME.asm && ./Make.sh`.

## Contenido

- [Tablas en ROM](#tablas-en-rom)
- [Archivos binarios con datafile](#archivos-binarios-con-datafile)
- [Tablas generadas](#tablas-generadas)
- [Mapas de tiles](#mapas-de-tiles)
- [Copiar a la RAM](#copiar-a-la-ram)
- [La tarjeta de memoria](#la-tarjeta-de-memoria)
- [Pruebas y compilación](#pruebas-y-compilación)

## Tablas en ROM

Las directivas de datos (`integer`, `float`, `pointer`, `string`, `datafile`) escriben palabras **dentro del programa**, en el lugar donde está la directiva, y una etiqueta delante de ellas da la dirección de la primera palabra ([asmref](../asmref.es.md#directivas-de-datos-del-ensamblador)). Cuatro cosas que hay que recordar sobre ellas:

| Directiva | Palabras escritas | Notas |
|---|---|---|
| `integer 1, -2, 0x10` | una por valor | |
| `float 0.75, 3` | una por valor | `3` pasa a ser `3.0`; la palabra es el patrón de bits del float |
| `pointer _a, _b` | una por etiqueta | la *dirección* de cada etiqueta |
| `string "ab"` | una **por carácter**, y luego una palabra 0 | no es una cadena de bytes de C: cada carácter es una palabra entera. (`zstring`, un extra de v32as, empaqueta cuatro por palabra). |

* **Es ROM.** El programa se ejecuta desde el cartucho, que es de solo lectura: una tabla con etiqueta se puede leer pero no escribir. Una escritura en una dirección de ROM es un error de CPU (`InvalidMemoryWrite`, [asmref](../asmref.es.md#códigos-de-error-de-la-cpu)). Los datos que quieras modificar van en la RAM ([Copiar a la RAM](#copiar-a-la-ram), más abajo).
* **Todo es una palabra.** El elemento `i` de una tabla en `_t` está en la dirección `_t + i`, nunca en `_t + 4 * i`. Un registro de `N` palabras está en `_t + N * i`: su *paso* (stride) es `N`.
* **Tú eliges el tipo; la tabla no lo sabe.** `integer 5` y `float 7.0e-45` pueden ser la misma palabra; lo que decide es la instrucción con la que la lees (`iadd` o `fadd`, `cif` / `cfi` para convertir). Pon en cada tabla un comentario que diga qué son sus palabras.
* **La CPU no debe toparse con ella.** Datos y código comparten un mismo flujo, así que las tablas van después de la última instrucción que puede ejecutarse (tras el `jmp` final del bucle principal), o tras instrucciones `ret`, nunca en medio de una secuencia de código.

Para leer una tabla, pon su dirección en un registro y usa `[reg]` o `[reg + offset]`. El desplazamiento debe ser un entero sin más, así que un campo de un registro es `[R3 + ITEM_PRICE]` con `ITEM_PRICE` un 1 definido con `%define`, pero **nunca una etiqueta**: `mov R1, [R0 + _table]` no existe ([asmref](../asmref.es.md#tamaño-de-las-instrucciones-y-formas-de-los-operandos)). Por eso el elemento `i` de una tabla referida por etiqueta son tres instrucciones, la macro `LOOKUP` de Snake:

```asm
%macro LOOKUP 3
  %ifidn %1, %3
    %error "LOOKUP: the destination and the index must be different registers"
  %endif
    mov   %1, %2                    ; dirección de la tabla
    iadd  %1, %3                    ; ... de su palabra número índice
    mov   %1, [%1]                  ; ... y su contenido
%endmacro
```

### Registros y tablas de punteros

[`tables.asm`](examples/ch14-data/tables.asm) es la lista de una tienda. Cada registro son cuatro palabras: un **puntero** al nombre (una cadena en otro lugar de la ROM), el precio (un entero), un factor de descuento (un float) y un tipo (un entero que es un índice en una *tabla de punteros a cadenas*):

```asm
_items:                             ; puntero al nombre, precio, factor, tipo
    pointer  _name_sword
    integer  120
    float    0.75
    integer  0
    pointer  _name_shield
    integer  200
    float    0.5
    integer  0
    pointer  _name_potion
    integer  60
    float    1.0
    integer  1
    pointer  _name_scroll
    integer  400
    float    0.25
    integer  2

_kind_names:                        ; una tabla de punteros: indexada por el tipo
    pointer  _kind_weapon, _kind_potion, _kind_magic

_powers:
    integer  1, 2, 4, 8, 16, 32, 64, 128
```

Un puntero permite que los registros tengan el mismo tamaño sea cual sea su texto. El programa recorre los registros con un paso fijo, leyendo cada campo a un desplazamiento fijo desde la dirección del registro:

```asm
    mov   R3, _items                ; R3 = dirección del registro actual
    mov   R4, ITEM_COUNT            ; R4 = registros que quedan
    mov   R5, 60                    ; R5 = y de la línea actual
_row:
    mov   R0, 40
    mov   R1, R5
    mov   R2, [R3 + ITEM_NAME]      ; un puntero: la dirección de los caracteres del nombre
    call  _print_string

    mov   R0, 240
    mov   R1, R5
    mov   R2, [R3 + ITEM_PRICE]
    call  _print_int

    mov   R0, 340
    mov   R1, R5
    mov   R2, [R3 + ITEM_PRICE]
    cif   R2                        ; el factor es un float: convertir, multiplicar, volver a convertir
    mov   R6, [R3 + ITEM_FACTOR]
    fmul  R2, R6
    cfi   R2
    call  _print_int

    mov   R6, [R3 + ITEM_KIND]      ; una tabla de punteros, indexada por el número de tipo
    mov   R2, _kind_names
    iadd  R2, R6                    ; dirección del puntero ...
    mov   R2, [R2]                  ; ... y el propio puntero
    mov   R0, 440
    mov   R1, R5
    call  _print_string

    iadd  R3, ITEM_SIZE             ; siguiente registro: un paso más allá
    iadd  R5, 30
    isub  R4, 1
    jt    R4, _row
```

Aquí al precio le pasan tres cosas. Se imprime tal cual (un entero). Se multiplica por el descuento, lo que requiere las instrucciones float: `cif` convierte el entero en float, `fmul` multiplica y `cfi` lo convierte de vuelta ([4. Fundamentos del ensamblador](04-assembly-essentials.es.md#enteros-y-flotantes)). Y la palabra del *tipo* no se imprime, sino que se usa como índice en `_kind_names`, cuyas palabras son punteros: leer `[R2]` da un puntero, y un puntero es justo lo que `_print_string` quiere en `R2`. (Los factores 0,75, 0,5 y 0,25 se eligieron porque son exactos en binario; con 0,8 el producto podría salir 199,99999 y `cfi` lo truncaría).

### Una tabla de regiones

La hoja de sprites de [Snake](12-tutorial-snake.es.md#paso-1-una-hoja-de-sprites-y-sus-regiones) es una fila regular, así que una fórmula define sus regiones. Cuando las imágenes tienen tamaños distintos no hay fórmula, y los rectángulos son *datos*: [`regions.asm`](examples/ch14-data/regions.asm) tiene una tabla con una fila de siete palabras por región, y un bucle que copia cada fila en los puertos de la GPU ([8. Gráficos](08-graphics.es.md#definir-muchas-regiones)):

```asm
_define_regions:
    push  R1
    push  R2
    SELECT_TEXTURE TEX_ICONS
    mov   R1, _regions              ; R1 = la fila que se está leyendo
    mov   R2, ICON_COUNT            ; R2 = filas que quedan
_define_row:
    mov   R0, [R1]
    out   GPU_SelectedRegion, R0
    mov   R0, [R1 + 1]
    out   GPU_RegionMinX, R0
    mov   R0, [R1 + 2]
    out   GPU_RegionMinY, R0
    mov   R0, [R1 + 3]
    out   GPU_RegionMaxX, R0
    mov   R0, [R1 + 4]
    out   GPU_RegionMaxY, R0
    mov   R0, [R1 + 5]
    out   GPU_RegionHotspotX, R0
    mov   R0, [R1 + 6]
    out   GPU_RegionHotspotY, R0
    iadd  R1, REGION_SIZE           ; siguiente fila
    isub  R2, 1
    jt    R2, _define_row
    pop   R2
    pop   R1
    ret

; ---------------------------------------------------------------------------
; La tabla de regiones: id, x mín, y mín, x máx, y máx, punto de anclaje x, punto de anclaje y
; ---------------------------------------------------------------------------
_regions:
    integer  0,   0,  0,  15, 15,   8,  8      ; moneda    16 x 16, punto de anclaje en el centro
    integer  1,  20,  0,  43, 19,  32, 10      ; corazón   24 x 20, punto de anclaje en el centro
    integer  2,  50,  0,  81, 11,  66,  6      ; llave     32 x 12, punto de anclaje en el centro
    integer  3,   0, 24,  39, 63,  20, 44      ; estrella  40 x 40, punto de anclaje en el centro
```

La misma rutina define dos regiones o doscientas; para añadir un icono añades una fila e incrementas `ICON_COUNT`. Este patrón, una tabla para el *qué* y un pequeño bucle para el *cómo*, es el corazón del código dirigido por datos, y la razón por la que el scroller del [capítulo 13](13-tutorial-scroller.es.md) guarda sus enemigos y niveles en tablas.

## Archivos binarios con datafile

Escribir una tabla grande a mano es tedioso y propenso a errores. `datafile "ruta"` incluye un **archivo binario** como palabras, en la etiqueta que tiene delante, lo que significa que un script (o cualquier herramienta) puede producir los datos y el ensamblador los incorpora. Las reglas ([README](https://github.com/wedge1020/v32as/blob/main/README.md#the-language)):

* El archivo se lee como **palabras de 32 bits en little-endian**, sea cual sea el orden de bytes del anfitrión. Su tamaño debe ser **múltiplo de 4 bytes**.
* Dónde se busca: una ruta absoluta; el directorio del archivo que contiene la directiva; cada directorio `-I`; el directorio actual. `--standard` (el comportamiento del ensamblador oficial) solo conoce el directorio del archivo y el actual.
* Los archivos leídos aparecen como dependencias con `-MD`, así que un Makefile recompila cuando cambian los datos.

El ejemplo lee `assets/scores.bin`, que escribe [`make_assets.py`](examples/ch14-data/make_assets.py): primero el número de registros y luego, por cada registro, un entero (una puntuación) y un float (un factor de velocidad):

```python
SCORES = [(12000, 0.50), (9500, 0.75), (7200, 1.00), (4100, 1.25), (800, 2.00)]

def write_scores():
    data = struct.pack("<i", len(SCORES))
    for score, speed in SCORES:
        data += struct.pack("<i", score) + struct.pack("<f", speed)
    write("scores.bin", data)
```

`"<i"` y `"<f"` son el entero y el float de 32 bits en little-endian de Python: las mismas disposiciones que las de Vircon32. `od` muestra el archivo como las palabras que verá el programa:

```sh
$ od -A d -t d4 assets/scores.bin
0000000           5       12000  1056964608        9500
0000016  1061158912        7200  1065353216        4100
0000032  1067450368         800  1073741824
0000044
$ od -A d -t x4 assets/scores.bin | head -3
0000000 00000005 00002ee0 3f000000 0000251c
0000016 3f400000 00001c20 3f800000 00001004
0000032 3fa00000 00000320 40000000
```

44 bytes, 11 palabras. Los enteros se leen como ellos mismos; los floats son patrones de bits (`0x3F000000` es 0,5, `0x3F800000` es 1,0), que es exactamente lo que habría escrito una directiva `float`. El propio listado del ensamblador coincide:

```sh
$ v32as -T -n datafile.asm | grep -A3 'data:        0x00000005'
data:        0x00000005
data:        0x00002EE0
data:        0x3F000000
data:        0x0000251C
```

y [`datafile.asm`](examples/ch14-data/datafile.asm) pone el archivo en una etiqueta y lo lee:

```asm
_scores:
    datafile "assets/scores.bin"
_scores_end:
```

```asm
    mov   R3, _scores
    mov   R4, [R3]                  ; palabra 0 del archivo: cuántos registros siguen
    iadd  R3, 1                     ; R3 = el primer registro
    mov   R5, 70                    ; R5 = y de la línea
    mov   R6, 1                     ; R6 = puesto
_record:
    mov   R0, 40
    mov   R1, R5
    mov   R2, R6
    call  _print_int
    mov   R0, 100
    mov   R1, R5
    mov   R2, [R3]                  ; la puntuación: un entero
    call  _print_int
    mov   R2, [R3 + 1]              ; la velocidad: la misma palabra leída como float
    mov   R7, 100.0
    fmul  R2, R7
    cfi   R2                        ; un porcentaje
    mov   R0, 220
    mov   R1, R5
    call  _print_int
    PRINT_AT 255, R5, _str_percent  ; (la macro pone R5 en R1)
    iadd  R3, RECORD_SIZE
    iadd  R5, 30
    iadd  R6, 1
    isub  R4, 1
    jt    R4, _record
```

Lee la primera palabra como el contador, la salta y luego recorre los registros con un paso de 2. La misma palabra es un entero para la puntuación y un float para la velocidad: `fmul` y `cfi` convierten 0,75 en 75 (por ciento).

**¿Cuánto mide el archivo?** El ensamblador no te lo puede decir en una expresión. Las direcciones solo se conocen tras el ensamblado, así que esto es un error:

```sh
$ v32as d3.asm -o o.vbin        # _start: integer 1, 2, 3  _end: integer %eval(_end - _start)
d3.asm:4: error: %eval: label '_end' has no value yet (addresses are only known after assembly)
```

Dos formas de sortearlo: poner el contador en los datos (una palabra de cabecera, como hace `scores.bin`, o un contador definido con `%define` junto al archivo, como hace el mapa de tiles más abajo), o calcular la longitud **en tiempo de ejecución**, porque ahí una etiqueta no es más que un número. `datafile.asm` imprime `_scores_end - _scores` de esta forma, con `isub`, y muestra 11.

Los dos errores con los que te encontrarás:

```sh
$ v32as d1.asm -o o.vbin        # un archivo de 9 bytes
d1.asm:2:14: error: data file "bad.bin" size must be a multiple of 4 bytes
$ v32as d2.asm -o o.vbin        # un archivo que no existe
d2.asm:2:14: error: cannot open data file "assets/none.bin" (looked in .)
```

y la lista de dependencias:

```sh
$ v32as -MD -MF datafile.d -o datafile.vbin datafile.asm
$ cat datafile.d
datafile.vbin: \
  datafile.asm \
  ../lib/hw.inc \
  ../lib/text.asm \
  assets/scores.bin
```

> [!TIP]
> Escribe los datos binarios desde un script con un formato little-endian explícito (`struct.pack("<...")`, nunca `array` nativo ni `tobytes()`) para que el archivo sea el mismo en todas las máquinas, y guarda el script junto al archivo: el mapa de tiles de la siguiente sección es de los que se regeneran editando una lista de cadenas, no editando bytes a mano.

## Tablas generadas

Una tabla de consulta sustituye un cálculo por una lectura: un seno para una onda o un ángulo, un cuadrado, una curva de suavizado. ¿De dónde salen los números? Podrías ejecutar Python y pegarlos. Pero el ensamblador tiene un preprocesador con **aritmética float** (en `%assign` y `%eval`) y **`%rep`** para repetir líneas, y entre los dos escriben tablas por ti, de modo que el *código fuente* contiene la fórmula y el cartucho contiene los números ([6. El preprocesador](06-preprocessor-and-macros.es.md#repetición)). No hay `sin()` en el preprocesador, pero hay muchas formas de conseguir uno. [`sine.asm`](examples/ch14-data/sine.asm) crea tres tablas.

**Una tabla de senos.** La aproximación racional de Bhaskara del seno en [0, pi] es `sin(x) = 16 x (pi - x) / (5 pi^2 - 4 x (pi - x))`, y la segunda mitad de la vuelta es la misma curva cambiada de signo. Su error es inferior a 0,0017, muy por debajo del redondeo a número entero que hace la tabla:

```asm
%assign i 0
_sine:
%rep SINE_N
  %assign x  i * (2.0 * PI / SINE_N)
  %if x < PI
    %assign s  16 * x * (PI - x) / (5 * PI * PI - 4 * x * (PI - x))
  %else
    %assign y  x - PI
    %assign s  -16 * y * (PI - y) / (5 * PI * PI - 4 * y * (PI - y))
  %endif
    integer  %eval(round(s * 100))
  %assign i i + 1
%endrep
```

Cómo se lee, línea a línea:

* `%assign i 0` crea un contador en el preprocesador. `%rep SINE_N ... %endrep` repite 64 veces las líneas que hay entre ellos.
* `%assign x i * (2.0 * PI / SINE_N)` calcula *en ese momento* el ángulo de la entrada `i`, con aritmética float (un operando float hace float toda la operación); `%if x < PI` elige la mitad de la vuelta.
* `integer %eval(round(s * 100))` evalúa la expresión y la sustituye por el número: `round()` redondea al entero más cercano (los medios, alejándose de cero) y da un entero, que es lo que necesita la directiva `integer`. `floor()` y `ceil()` funcionan igual; `float(round(x))` daría la forma float.
* `%assign i i + 1` avanza el contador.

`-E -P` muestra lo que ve realmente el ensamblador:

```sh
$ v32as -E -P sine.asm | sed -n '/^_sine:/,+6p'
_sine:
    integer  0
    integer  10
    integer  20
    integer  29
    integer  38
    integer  47
```

Los 64 valores coinciden con `round(100 * sin(2 * pi * i / 64))` calculado con `math.sin` de Python (la mayor diferencia con el seno real es 0,49, que no es más que el redondeo). Los valores van de -100 a 100, así que basta un `iadd R1, 170` para convertir la tabla en una altura de pantalla; una tabla en *coma fija* (aquí el factor es 100; las potencias de dos como 256 son más rápidas de deshacer) es la forma habitual de tener fracciones sin floats.

**Cuadrados** a partir de una suma acumulada, sin ninguna multiplicación: `(n + 1)^2 = n^2 + 2n + 1`:

```asm
; Los cuadrados, a partir de la identidad (n + 1)^2 = n^2 + 2n + 1: una suma acumulada.
%assign sq 0
%assign n  0
_squares:
%rep SQUARE_COUNT
    integer  sq
  %assign sq sq + 2 * n + 1
  %assign n  n + 1
%endrep
```

**Una tabla de floats**, la curva de suavizado `t * t * (3 - 2 t)` muestreada en 17 puntos. Una tabla de floats se escribe en la forma más corta que, al leerse, da el mismo float:

```asm
; smoothstep(t) = t * t * (3 - 2t) para t = 0, 1/16, ... 1: lento, rápido, lento
%assign i 0
_ease:
%rep EASE_STEPS + 1
  %assign t  i / float(EASE_STEPS)
    float    %eval(t * t * (3 - 2 * t))
  %assign i i + 1
%endrep
```

```sh
$ v32as -E -P sine.asm | sed -n '/^_ease:/,+4p'
_ease:
    float    0.0
    float    0.011230469
    float    0.04296875
    float    0.092285156
```

**Usarlas.** La tabla de senos tiene 64 entradas, una potencia de dos, así que una fase que crece sin límite da la vuelta con `and R7, 63`, sin división: los seis bits bajos son la posición en la tabla. Un cuarto de vuelta después (16 entradas) la misma tabla es el coseno. La tabla de suavizado se lee con `LOOKUP`, se escala por una constante float y se convierte de vuelta a píxeles:

```asm
_wave:
    mov   R7, R5
    imul  R7, 3                     ; la fase avanza 3 entradas de la tabla por columna ...
    iadd  R7, R6                    ; ... y 1 por fotograma
    and   R7, SINE_MASK             ; índice & 63 da la vuelta a la tabla, sin división
    LOOKUP R1, _sine, R7            ; R1 = -100 .. 100
    iadd  R1, 170                   ; la línea central de la onda
    mov   R0, R5
    imul  R0, 8
    mov   R2, 8
    mov   R3, 8
    mov   R4, COLOR_CYAN
    call  _fill_rect
    iadd  R7, 16                    ; un cuarto de vuelta más allá: el coseno
    and   R7, SINE_MASK
    LOOKUP R1, _sine, R7
    iadd  R1, 170
    mov   R0, R5
    imul  R0, 8
    mov   R2, 4
    mov   R3, 4
    mov   R4, COLOR_YELLOW
    call  _fill_rect
```

```asm
    ; una caja que se desplaza con suavizado por la parte superior de la pantalla: la tabla float escala una distancia
    mov   R0, R6
    idiv  R0, 3                     ; un reloj más lento
    imod  R0, 32                    ; 0 .. 31
    mov   R1, R0
    ilt   R1, 17
    jt    R1, _going
    mov   R1, 32
    isub  R1, R0                    ; 17 .. 31 -> 15 .. 1: de vuelta
    mov   R0, R1
_going:                             ; R0 = 0 .. 16 .. 1
    LOOKUP R1, _ease, R0            ; R1 = un float, 0.0 .. 1.0
    fmul  R1, 560.0                 ; la distancia, como float
    cfi   R1                        ; a un número entero de píxeles
    iadd  R1, 40
    mov   R0, R1
    mov   R1, 30
    mov   R2, 20
    mov   R3, 20
    mov   R4, COLOR_WHITE
    call  _fill_rect
```

![Las tablas generadas en acción: una onda senoidal en cian, su coseno en amarillo, barras tan altas como los cuadrados y la caja blanca con suavizado arriba](images/ch14-sine.png)

> [!NOTE]
> Los bucles del preprocesador cuestan tiempo de ensamblado, no de ejecución, y un programa se ejecuta desde una ROM de como mucho 128 millones de palabras; una tabla de 4.096 entradas no es nada. Los únicos límites son los del preprocesador: 1.000.000 de repeticiones por `%rep`, y unos 4 millones de líneas reproducidas en total.

## Mapas de tiles

Un **mapa de tiles** es una cuadrícula de números, cada uno de los cuales nombra una imagen, que dibuja un nivel a partir de unos pocos tiles repetidos: en lugar de la imagen de 1.280 x 768 píxeles del nivel, una tabla de 40 x 24 palabras y una hoja de seis tiles pequeños. Así es como guarda su mundo casi cualquier juego 2D. Un mapa de tiles no tiene un significado predefinido en Vircon32; este capítulo define uno, y el scroller del [capítulo 13](13-tutorial-scroller.es.md) lo sigue. Un mapa dibujado en un editor de mapas también puede entrar directamente, con [`%tilemap`](#un-mapa-de-tiled).

### El formato del mapa de tiles

> [!IMPORTANT]
> Este es el formato que usan los ejemplos (y el scroller). También está en [`examples/ch14-data/README.md`](examples/ch14-data/README.es.md).

* Un mapa de tiles es un **archivo binario** incluido con `datafile`: **palabras de 32 bits en little-endian**, sin cabecera ni relleno. Su tamaño en bytes es `4 * width * height`.
* Las palabras van **por filas**: la fila 0 (la de arriba) de izquierda a derecha, luego la fila 1, y así sucesivamente. La palabra de la columna `x` de la fila `y` es la palabra número `y * width + x`.
* Una palabra por tile: **0 significa vacío** (no se dibuja nada) y **n > 0 significa "dibuja la región n"** de la textura de tiles. Los números de tile *son* números de región, así que la región 0 nunca se dibuja; deja sin usar la celda 0 de la hoja de tiles.
* El archivo no guarda su tamaño. `%define MAP_W` y `%define MAP_H` van junto a la línea `datafile` y deben coincidir con el script que escribió el archivo.
* En el programa, el mapa son datos normales de ROM: una etiqueta y luego la línea `datafile`. El tile de la columna `x`, fila `y` está en la dirección `_map + y * MAP_W + x`.

```asm
%define MAP_W       40              ; el tamaño del archivo de mapa de tiles de abajo:
%define MAP_H       24              ; mantenlos sincronizados con make_assets.py
...
_map:
    datafile "assets/map.bin"       ; MAP_W * MAP_H palabras
```

[`make_assets.py`](examples/ch14-data/make_assets.py) escribe el archivo a partir de una lista de cadenas y una leyenda, para que diseñes el nivel como texto:

```python
LEGEND = {".": 0, "#": 1, "T": 2, ",": 3, "*": 4, "~": 5}   # carácter -> id de tile

MAP = [
    "TTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTT",
    "T......................................T",
    "T...................*..............**..T",
    "T.,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,T",
    ...
]

def write_map():
    height, width = len(MAP), len(MAP[0])
    assert all(len(row) == width for row in MAP), "every row must have the same length"
    words = [LEGEND[ch] for row in MAP for ch in row]
    write("map.bin", struct.pack("<%di" % len(words), *words))
```

Imprime `map.bin: 40 x 24 tiles = 960 words  (%define MAP_W 40, %define MAP_H 24)`: las dos líneas que hay que pegar en el código fuente. La hoja de tiles, `assets/tiles.png`, son siete celdas de 32 x 32 en fila: la celda 0 está vacía a propósito, las celdas 1 a 5 son el terreno (muro, árbol, camino, flor, agua) y la celda 6 es el jugador, que no forma parte de ningún mapa. La región `n` es la celda `n`, definida con un bucle como el de Snake.

Las reglas del juego sobre los tiles son otra tabla, indexada por número de tile: cuáles bloquean al jugador.

```asm
_solid_table:
    integer  0, 1, 1, 0, 0, 1, 0
```

> [!TIP]
> Las *propiedades* de los tiles (sólido, dañino, resbaladizo) son tablas indexadas por número de tile, o rangos de números (todos los tiles del 10 al 19 son escaleras). No repartas comparaciones `ieq R0, 4` por todo el código: una tabla es un único sitio donde mirar y un único sitio que cambiar.

### Consultar un tile

El tile de la columna `R0`, fila `R1` es una multiplicación, una suma y una lectura, tras comprobar que la posición está dentro del mapa. El mapa se lee a través del puntero `V_MAP` (una variable de RAM que contiene la dirección de la primera palabra), lo que cobrará importancia dos secciones más adelante:

```asm
; ---------------------------------------------------------------------------
; _tile_at: el tile en (columna R0, fila R1); -1 fuera del mapa
; entradas: R0 = columna, R1 = fila   salidas: R0 = tile   modifica: nada más
; ---------------------------------------------------------------------------
_tile_at:
    push  R1
    push  R2
    mov   R2, R0
    ilt   R2, 0
    jt    R2, .outside              ; fuera por el borde izquierdo
    mov   R2, R0
    ige   R2, MAP_W
    jt    R2, .outside              ; fuera por el borde derecho
    mov   R2, R1
    ilt   R2, 0
    jt    R2, .outside              ; por encima del mapa
    mov   R2, R1
    ige   R2, MAP_H
    jt    R2, .outside              ; por debajo del mapa
    imul  R1, MAP_W                 ; índice = fila * MAP_W + columna
    iadd  R0, R1
    mov   R2, [V_MAP]
    iadd  R2, R0                    ; dirección de esa palabra, en ROM o en RAM
    mov   R0, [R2]
    jmp   .done
.outside:
    mov   R0, -1
.done:
    pop   R2
    pop   R1
    ret
```

Preguntar por una posición fuera del mapa devuelve -1 en lugar de leer lo que haya antes o después de la tabla.

### Dibujar un mapa con una cámara

El mapa mide 1.280 x 768 píxeles y la pantalla 640 x 360, así que el juego muestra una ventana sobre él. La **cámara** es la posición en el mundo de la esquina superior izquierda de la pantalla. Todo en la lógica del juego permanece en coordenadas del *mundo* (el jugador en `(px, py)`, en píxeles desde la esquina del mapa); solo el dibujo resta la cámara.

```mermaid
flowchart LR
    C["x de la cámara en píxeles"] --> F["primera columna = x / 32"]
    C --> R["desplazamiento = x mod 32  (de 0 a 31)"]
    F --> D["dibujar las columnas primera .. primera + 20"]
    R --> D
    D --> S["columna c en x de pantalla = c * 32 - desplazamiento"]
```

La cámara sigue al jugador, de modo que el centro del jugador sea el centro de la pantalla, *limitada* para que nunca muestre nada fuera del mapa:

```asm
; ---------------------------------------------------------------------------
; _update_camera: centrar en el jugador y luego mantener la pantalla dentro del mapa
; entradas: ninguna   salidas: ninguna   modifica: R0
; ---------------------------------------------------------------------------
_update_camera:
    mov   R0, [V_PX]
    iadd  R0, %eval(TILE / 2)       ; el centro del sprite
    isub  R0, %eval(SCREEN_W / 2)   ; ... va al centro de la pantalla
    imax  R0, 0                     ; limitar: 0 <= x <= CAM_MAX_X
    imin  R0, CAM_MAX_X
    mov   [V_CAM_X], R0
    mov   R0, [V_PY]
    iadd  R0, %eval(TILE / 2)
    isub  R0, %eval(SCREEN_H / 2)
    imax  R0, 0
    imin  R0, CAM_MAX_Y
    mov   [V_CAM_Y], R0
    ret
```

`CAM_MAX_X` y `CAM_MAX_Y` se definen con `%assign` en `maplib.inc` a partir del tamaño del mapa (`MAP_W * TILE - SCREEN_W`: 640, y 408 para la altura).

**Descarte (culling).** Dibujar los 960 tiles en cada fotograma desperdiciaría la mayoría de los dibujos: solo unos 20 x 11 están en pantalla. La rutina divide la posición de la cámara en un número entero de tiles (la *primera columna y fila visibles*) y un resto (cuántos píxeles de esa primera columna quedan cortados por el borde de la pantalla), y dibuja solo los tiles que se pueden ver: 21 columnas (20 enteras más la que se ve en parte) y 12 filas. Ese recorte es la razón de que el bucle recorra una columna y una fila más de las que da dividir el tamaño de la pantalla. Se detiene antes en los bordes derecho e inferior del mapa, y se salta el tile 0:

```asm
; ---------------------------------------------------------------------------
; _draw_map: dibuja los tiles que están en pantalla, y solo esos. La posición de la cámara
; se divide en un número entero de tiles (la primera columna y fila visibles) y un resto
; (cuánto cortan el borde de la pantalla esa columna y esa fila).
; entradas: ninguna   salidas: ninguna   modifica: nada
; ---------------------------------------------------------------------------
_draw_map:
    push  R0
    push  R1
    push  R2
    push  R3
    push  R4
    push  R5
    push  R6
    push  R7
    push  R8
    push  R9
    push  R10
    SELECT_TEXTURE TEX_TILES
    mov   R3, [V_CAM_X]
    mov   R5, R3
    imod  R5, TILE                  ; R5 = píxeles de la primera columna que quedan fuera de la pantalla
    idiv  R3, TILE                  ; R3 = primera columna visible
    mov   R4, [V_CAM_Y]
    mov   R6, R4
    imod  R6, TILE                  ; R6 = píxeles de la primera fila que quedan fuera de la pantalla
    idiv  R4, TILE                  ; R4 = primera fila visible
    mov   R10, MAP_W
    isub  R10, R3                   ; columnas que quedan en el mapa ...
    imin  R10, VIEW_COLS            ; ... o tantas como quepan en pantalla
    mov   R2, 0                     ; R2 = fila en pantalla, 0 ..
_map_row:
    mov   R7, R4
    iadd  R7, R2                    ; R7 = fila en el mapa
    mov   R0, R7
    ige   R0, MAP_H
    jt    R0, _map_done             ; el mapa termina antes que la pantalla
    imul  R7, MAP_W
    iadd  R7, R3                    ; índice del primer tile visible de la fila
    mov   R0, [V_MAP]
    iadd  R7, R0                    ; R7 = su dirección
    mov   R9, R2
    imul  R9, TILE
    isub  R9, R6                    ; R9 = y en pantalla de esta fila
    mov   R8, 0
    isub  R8, R5                    ; R8 = x en pantalla del primer tile (<= 0)
    mov   R1, R10                   ; R1 = tiles que quedan en esta fila
_map_tile:
    mov   R0, [R7]
    jf    R0, _map_empty            ; 0: nada que dibujar
    out   GPU_SelectedRegion, R0    ; el número de tile es el número de región
    DRAW  R8, R9
_map_empty:
    iadd  R7, 1                     ; siguiente tile de la fila ...
    iadd  R8, TILE                  ; ... un tile más a la derecha
    isub  R1, 1
    jt    R1, _map_tile
    iadd  R2, 1
    mov   R0, R2
    ilt   R0, VIEW_ROWS
    jt    R0, _map_row
_map_done:
    pop   R10
    pop   R9
    pop   R8
    pop   R7
    pop   R6
    pop   R5
    pop   R4
    pop   R3
    pop   R2
    pop   R1
    pop   R0
    ret
```

El puntero `R7` recorre una fila del mapa; no hay ninguna multiplicación en el bucle interior, y `R8` se desplaza 32 píxeles a la derecha con cada tile. La misma rutina sirve para cualquier tamaño de mapa porque `MAP_W` y `MAP_H` están definidos con `%define`.

[`tilemap.asm`](examples/ch14-data/tilemap.asm) la usa, con el mapa en ROM, y muestra `TIM_CycleCounter` como el coste del fotograma: **unos 2.800 ciclos de los 250.000** que ofrece un fotograma (2.728 en el primer fotograma y 2.832 en la captura de abajo), para el equivalente a 252 tiles de bucle. El presupuesto de píxeles es más limitante que los ciclos: 252 tiles de 32 x 32 píxeles son unos 258.000 de los 2.073.600 píxeles que permite un fotograma ([8. Gráficos](08-graphics.es.md#el-presupuesto-de-píxeles)).

```asm
_main:
    call  _define_tile_regions
    mov   R0, _map                  ; el mapa se lee de la ROM
    mov   [V_MAP], R0
    mov   R0, START_X
    mov   [V_PX], R0
    mov   R0, START_Y
    mov   [V_PY], R0
_frame:
    call  _walk
    call  _update_camera
    CLEAR GRASS_COLOR
    call  _draw_map
    call  _draw_player
    in    R0, TIM_CycleCounter      ; ¿cuánto del fotograma se ha gastado?
    mov   [V_CYCLES], R0
    PRINT_AT 8, 4, _str_cycles
    mov   R2, [V_CYCLES]
    call  _print_int                ; R0 = x tras el texto
    wait
    jmp   _frame

; ---------------------------------------------------------------------------
```

![Caminando por el mapa de tiles: árboles, muros, un estanque, un camino y flores; el jugador en el centro y el recuento de ciclos arriba](images/ch14-tilemap.png)

### Colisión con los tiles

La colisión con un mapa de tiles es una consulta, no una búsqueda: convierte las esquinas del jugador a coordenadas de tile y pregunta a la tabla de sólidos por cada una. El jugador es un sprite de 32 x 32 con una caja de colisión más pequeña, de 24 x 24, en su interior (píxeles 4 a 27), para que el jugador pueda pasar entre dos árboles separados por un tile. Una caja así de pequeña toca como mucho cuatro tiles, y comprobar sus cuatro esquinas detecta cualquier solapamiento:

```asm
; ---------------------------------------------------------------------------
; _is_solid: ¿no puede el jugador entrar en el tile de (columna R0, fila R1)? Fuera del
; mapa cuenta como sólido.
; entradas: R0 = columna, R1 = fila   salidas: R0 = 1 (sólido) o 0   modifica: nada más
; ---------------------------------------------------------------------------
_is_solid:
    push  R1
    call  _tile_at
    mov   R1, R0
    ilt   R1, 0
    jt    R1, .solid                ; -1: fuera del mapa
    mov   R1, _solid_table
    iadd  R1, R0
    mov   R0, [R1]                  ; lo dice la tabla, una palabra por número de tile
    jmp   .done
.solid:
    mov   R0, 1
.done:
    pop   R1
    ret

; ---------------------------------------------------------------------------
; _box_blocked: ¿se solaparía la caja de colisión de 24 x 24 del jugador con un tile sólido si la
; esquina superior izquierda del sprite estuviera en el píxel (R0, R1)? Comprueba las cuatro esquinas de la caja.
; Píxel -> tile es una división entre TILE. IDIV trunca hacia cero, así que esto solo es
; correcto para coordenadas no negativas: el borde sólido del mapa lo garantiza.
; entradas: R0 = x, R1 = y   salidas: R0 = 1 (bloqueado) o 0   modifica: nada más
; ---------------------------------------------------------------------------
%macro CORNER 2                     ; comprueba la esquina en (x + %1, y + %2)
    mov   R2, R4
    iadd  R2, %1
    idiv  R2, TILE                  ; columna del tile
    mov   R3, R5
    iadd  R3, %2
    idiv  R3, TILE                  ; fila del tile
    mov   R0, R2
    mov   R1, R3
    call  _is_solid
    jt    R0, .blocked
%endmacro

_box_blocked:
    push  R1
    push  R2
    push  R3
    push  R4
    push  R5
    mov   R4, R0                    ; R4 = x
    mov   R5, R1                    ; R5 = y
    CORNER BOX_FIRST, BOX_FIRST
    CORNER BOX_LAST,  BOX_FIRST
    CORNER BOX_FIRST, BOX_LAST
    CORNER BOX_LAST,  BOX_LAST
    mov   R0, 0
.blocked:                           ; (R0 ya vale 1 cuando saltamos aquí)
    pop   R5
    pop   R4
    pop   R3
    pop   R2
    pop   R1
    ret
```

De píxel a tile es una división entre 32 (`idiv`, que trunca **hacia cero**: -1 / 32 es 0, no -1, así que esto solo es correcto para coordenadas no negativas, cosa que garantiza el borde sólido de árboles al no dejar nunca salir al jugador). La macro `CORNER` expande las mismas seis líneas cuatro veces; cada expansión salta a la etiqueta `.blocked` de la rutina con `R0 = 1` si hay contacto.

Moverse sigue entonces dos reglas que lo hacen robusto: **mover un eje cada vez** y **hacer un movimiento solo si la nueva posición está libre**. Moverse en x, comprobar, y luego moverse en y, comprobar, permite al jugador deslizarse a lo largo de las paredes en lugar de quedarse pegado, y a 2 píxeles por fotograma nunca puede atravesar de un salto una pared delgada:

```asm
; ---------------------------------------------------------------------------
; _walk: mueve al jugador con la cruceta. X e Y se mueven una tras otra, y
; cada movimiento solo se hace si la nueva posición está libre: el jugador se desliza por las paredes.
; entradas: ninguna   salidas: ninguna   modifica: R0, R1, R4-R7
; ---------------------------------------------------------------------------
_walk:
    SELECT_PAD 0
    in    R4, INP_GamepadLeft
    igt   R4, 0                     ; 1 mientras se mantiene
    in    R5, INP_GamepadRight
    igt   R5, 0
    isub  R5, R4                    ; -1, 0 o +1
    imul  R5, PLAYER_SPEED
    mov   R6, [V_PX]
    iadd  R6, R5                    ; R6 = dónde estaría x
    mov   R0, R6
    mov   R1, [V_PY]
    call  _box_blocked
    jt    R0, .vertical
    mov   [V_PX], R6
.vertical:
    in    R4, INP_GamepadUp
    igt   R4, 0
    in    R5, INP_GamepadDown
    igt   R5, 0
    isub  R5, R4
    imul  R5, PLAYER_SPEED
    mov   R7, [V_PY]
    iadd  R7, R5                    ; R7 = dónde estaría y
    mov   R0, [V_PX]
    mov   R1, R7
    call  _box_blocked
    jt    R0, .done
    mov   [V_PY], R7
.done:
    ret
```

Izquierda y derecha son `INP_GamepadLeft` e `INP_GamepadRight` leídos como mantenidos (`igt R, 0`) y restados: `derecha - izquierda` es -1, 0 o +1 sin bifurcaciones, y también 0 si se mantenían ambos.

### Un mapa de Tiled

Un nivel también puede dibujarse en un editor de mapas y entrar en el programa tal cual: en [Tiled](https://www.mapeditor.org), o en el editor de mapas de tiles del [v32emu IDE](../v32emu-ide.es.md). La directiva `%tilemap _NAME "level.tmx" "Layer"` lee una capa del archivo `.tmx` al ensamblar el programa, sin paso de conversión (necesita v32as `20261224-dev` o posterior). Donde está la línea coloca la etiqueta `_NAME` y después los tiles, una palabra `integer` cada uno, fila a fila desde arriba, de modo que `_NAME + y * ancho + x` es el tile de la columna `x`, fila `y`, como en el [formato de arriba](#el-formato-del-mapa-de-tiles). Sin nombre de capa toma la primera capa de tiles. Además define cuatro constantes: `_NAME_WIDTH` y `_NAME_HEIGHT` (el tamaño del mapa en tiles), `_NAME_TILE_WIDTH` y `_NAME_TILE_HEIGHT` (el tamaño de un tile en píxeles).

[`tiled.asm`](examples/ch14-data/tiled.asm) camina sobre [`assets/level.tmx`](examples/ch14-data/assets/level.tmx), un mapa de 24 x 14 tiles sobre el mismo `tiles.png`, con dos capas: `Ground` (caminos y flores) solo se dibuja, y `Walls` (árboles, muros de piedra, agua) se dibuja encima y bloquea al jugador.

```asm
    jmp   _main                     ; the maps are data: jump over them

%tilemap _ground "assets/level.tmx" "Ground"
%tilemap _walls  "assets/level.tmx" "Walls"

%define MAP_W       _walls_WIDTH    ; 24 and 14, from the map: known only from here on
%define MAP_H       _walls_HEIGHT
%include "maplib.inc"

_main:
```

```asm
_frame:
    mov   R0, _walls                ; collision looks the tiles up in this layer
    mov   [V_MAP], R0
    call  _walk
    call  _update_camera
    CLEAR GRASS_COLOR
    mov   R0, _ground               ; draw the lower layer ...
    mov   [V_MAP], R0
    call  _draw_map
    mov   R0, _walls                ; ... and the upper one over it
    mov   [V_MAP], R0
    call  _draw_map
    call  _draw_player
    wait
    jmp   _frame
```

Las rutinas de `maplib.asm` no cambian: `V_MAP` apunta a la capa que se dibuja o se comprueba, y como `_draw_map` salta el tile 0, los huecos de la capa de arriba dejan ver la de abajo. La colisión es `_walk` con `V_MAP` en `_walls`, usando la misma `_solid_table`.

![tiled.asm: las dos capas del mapa de Tiled, caminos y flores debajo, árboles, muros y agua encima](images/ch14-tiled.png)

Compílalo como los demás, o con `v32as --pack -o obj/tiled.vbin tiled.asm` ([capítulo 5](05-build-pipeline.es.md#sin-script---pack)). `-MD` incluye el `.tmx` entre las dependencias, así que un Makefile, o el `Makefile` generado, vuelve a ensamblar cuando cambia el mapa.

**Dónde va la línea.** Los tiles son datos, así que la CPU no debe ejecutarlos. Las constantes son defines, conocidas solo a partir de la línea `%tilemap`. Por tanto, un programa que las usa tiene la directiva **por encima de ese código**, detrás de un `jmp` que la salta, como aquí. Un programa que solo usa la etiqueta puede tenerla al final, con los demás datos.

**Los números.** El número de un tile es su posición en el conjunto de tiles, contando desde 0, que es el número que escribe `tiled2vircon`; un hueco vacío es **también 0**. Así que deja vacía la primera imagen del conjunto de tiles, como lo está la celda 0 de `tiles.png`: entonces 0 significa «nada» en los dos sentidos, y el tile `n` es la región `n`. Los tiles volteados o girados conservan solo su número, con un aviso. Los datos de capa pueden ser CSV, XML o Base64 (sin comprimir, zlib o gzip); los mapas infinitos y la compresión Zstandard se rechazan. `%tilemap` es una extensión de v32as, un error con `--standard`.

Los errores aparecen en la línea de la directiva, o en la línea que usó una constante demasiado pronto:

```text
e1.asm:2:1: error: "assets/level.tmx" has no layer "Water"; it has "Ground", "Walls"
e2.asm:2:5: error: undefined label '_walls_WIDTH'
e3.asm:3:1: error: cannot find the map file "assets/none.tmx" (next to e3.asm, in the -I directories or in the current directory)
e4.asm:2:1: error: "inf.tmx": the map is infinite: turn off Infinite in Tiled's map properties
e5.asm:2:1: warning: "flip.tmx": flip marks dropped; 1 tile(s) are flipped or turned
```

**A la manera oficial.** Las DevTools oficiales convierten primero el mapa: `tiled2vircon` escribe un archivo `.vmap` por capa, con el nombre de la capa, en una carpeta que ya exista, y `datafile` incluye cada uno:

```sh
$ mkdir -p obj/maps
$ tiled2vircon assets/level.tmx -o obj/maps
Saving layer "obj/maps/Ground.vmap"
Saving layer "obj/maps/Walls.vmap"
```

```asm
_ground:
    datafile "obj/maps/Ground.vmap"
_walls:
    datafile "obj/maps/Walls.vmap"
```

Las palabras son las mismas: para este mapa, un programa con estas dos líneas `datafile` y otro con las dos líneas `%tilemap` se ensamblan en binarios idénticos. Con `datafile` los tamaños los escribes tú (`%define MAP_W 24`), y vuelves a ejecutar `tiled2vircon` cuando cambia el mapa (los scripts generados no lo hacen). [MEDIAtoVIRCON](https://github.com/wedge1020/MEDIAtoVIRCON) escribe los mismos archivos `.vmap`.

**Un `.vmap` en `%tilemap`.** `%tilemap` también admite un `.vmap`, con el ancho del mapa en tiles detrás del archivo y, si quieres, el alto (necesita v32as `20261229-dev` o posterior): `%tilemap _walls "obj/maps/Walls.vmap" 24 14`. El archivo no contiene más que los números de los tiles, así que el ancho no se puede omitir; `_walls_WIDTH` y `_walls_HEIGHT` quedan definidas, pero no los dos tamaños del tile. Da también el alto: se comprueba, mientras que un ancho equivocado que resulte dividir el número de tiles pasa inadvertido y deforma el mapa. Si tienes el `.tmx`, nombrarlo es más sencillo. Un `tiled2vircon` publicado (hasta la v26.11.05) escribe un `.vmap` defectuoso cuando el Tile Layer Format del mapa es Base64: ponlo en CSV, o convierte con MEDIAtoVIRCON.

## Copiar a la RAM

Todo lo anterior leía el mapa de la ROM, lo cual es gratis: no cuesta RAM. Pero la ROM no puede cambiar. Un juego que deja al jugador recoger una flor, romper un bloque o abrir una puerta necesita un mapa en el que pueda escribir. La solución es **copiar el mapa a la RAM al empezar un nivel** (y otra vez para reiniciarlo), y leer y escribir la copia.

La copia es una sola instrucción, `movs` ([asmref](../asmref.es.md#movs)): copia palabras desde la dirección de `SR` a la dirección de `DR`, `CR` palabras, a un ciclo por palabra. Son los registros `R12`, `R13` y `R11`, que la instrucción usa implícitamente, así que guárdalos si los estás usando para otra cosa. Sus parientes son `sets` (rellena `CR` palabras en `DR` con el valor de `SR`) y `cmps` (compara, con el resultado en el registro que indiques: 0 cuando todas las palabras son iguales). Dos advertencias: **siempre procesan al menos una palabra**, incluso con `CR = 0`; y dejan modificados los tres registros, así que vuelve a cargarlos antes del siguiente uso.

[`flowers.asm`](examples/ch14-data/flowers.asm) es `tilemap.asm` con dos diferencias. Al principio copia el nivel a la RAM y hace que `V_MAP` apunte a la copia; como todas las rutinas leen el mapa *a través del puntero*, nada del código de dibujo o de colisión cambia:

```asm
; ---------------------------------------------------------------------------
; _reset_level: copia el nivel de la ROM a la RAM y pone al jugador en el inicio
; entradas: ninguna   salidas: ninguna   modifica: R0 (CR, SR y DR se guardan)
; ---------------------------------------------------------------------------
_reset_level:
    push  CR
    push  SR
    push  DR
    mov   SR, _map                  ; MOVS copia CR palabras de [SR] a [DR] ...
    mov   DR, MAP_RAM
    mov   CR, MAP_SIZE              ; ... en una instrucción (un ciclo por palabra)
    movs
    pop   DR
    pop   SR
    pop   CR
    mov   R0, START_X
    mov   [V_PX], R0
    mov   R0, START_Y
    mov   [V_PY], R0
    mov   R0, 0
    mov   [V_FLOWERS], R0
    ret
```

y pasar por encima de una flor (tile 4) escribe 0 en la copia:

```asm
; ---------------------------------------------------------------------------
; _pick_up: si el tile bajo el centro del jugador es una flor, la quita
; entradas: ninguna   salidas: ninguna   modifica: R0-R2
; ---------------------------------------------------------------------------
_pick_up:
    mov   R0, [V_PX]
    iadd  R0, %eval(TILE / 2)
    idiv  R0, TILE                  ; columna bajo el centro del jugador
    mov   R1, [V_PY]
    iadd  R1, %eval(TILE / 2)
    idiv  R1, TILE                  ; fila
    imul  R1, MAP_W
    iadd  R1, R0                    ; índice en el mapa
    mov   R2, MAP_RAM
    iadd  R2, R1                    ; dirección en la copia en RAM: se puede escribir, a diferencia de la ROM
    mov   R0, [R2]
    ine   R0, TILE_FLOWER
    jt    R0, .done
    mov   R0, 0
    mov   [R2], R0                  ; la flor ha desaparecido
    mov   R0, [V_FLOWERS]
    iadd  R0, 1
    mov   [V_FLOWERS], R0
.done:
    ret
```

START vuelve a llamar a `_reset_level`: el mapa original sigue en la ROM, así que reiniciar es solo otra copia. (Esta es la misma razón por la que un juego guarda sus valores *iniciales* en tablas de ROM y los copia a las variables: una tabla en ROM es lo único que un error nunca puede modificar). El coste de la copia en RAM: 960 palabras aquí, de cuatro millones.

¿Merece la pena `movs`? [`copycost.asm`](examples/ch14-data/copycost.asm) copia las 960 palabras dos veces, con `movs` y con el bucle obvio (cargar, guardar, avanzar dos punteros, un contador, un salto), lee `TIM_CycleCounter` alrededor de cada una y compara los resultados con `cmps`. Imprime:

```text
COPYING 960 WORDS (CYCLES)

MOVS:              964
LOOP:              5764

CMPS (0 = EQUAL):  0
```

El bucle son seis instrucciones por palabra, así que es seis veces más lento (5.764 = 6 x 960 + 4); `movs` cuesta un ciclo por palabra (964 = 960 + 4 por cargar `SR`, `DR`, `CR` y el `in`). Para cualquier cosa que sea una copia directa o un relleno (borrar una pantalla de tiles, reiniciar un array, copiar un nivel), `movs` y `sets` son la herramienta adecuada.

## La tarjeta de memoria

La tarjeta de memoria de Vircon32 es un pequeño almacenamiento extraíble, separado del cartucho y de la RAM. Contiene 256k palabras (1 MiB), y lo que escribes sobrevive a un apagado.

**El modelo.** No hay instrucciones ni puertos para leerla y escribirla. La tarjeta es *memoria*: si hay una tarjeta insertada, sus palabras aparecen en las direcciones **`0x30000000` a `0x3003FFFF`** ([asmref](../asmref.es.md#mapa-de-memoria-de-vircon32)), y usas los mismos `mov` y `movs` que para la RAM. Un puerto, `MEM_Connected`, indica si hay una tarjeta insertada (1) o no (0). La consola vuelca una tarjeta modificada al final de cada fotograma ([asmref](../asmref.es.md#cómo-se-ejecuta-un-fotograma)), así que un registro escrito dentro de un mismo fotograma se guarda entero o no se guarda.

**Sin tarjeta.** La página de memoria de la tarjeta *no existe*, y tocarla es un error, no un cero. Este programa, sin darle ninguna tarjeta al simulador, lee la primera palabra de la tarjeta sin comprobar nada:

```asm
    mov   R0, [0x30000000]          ; leer la primera palabra de la tarjeta, sin comprobar nada
```

```sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=400 bin/nocard.v32
[v32sim] system error 0 at IP=0x20000001
```

El error 0 es `InvalidMemoryRead` ([códigos de error de la CPU](../asmref.es.md#códigos-de-error-de-la-cpu)); en una consola aparecería la pantalla de error de la BIOS y detendría el juego. Así que la regla es absoluta:

> [!IMPORTANT]
> Comprueba `MEM_Connected` antes de **cada** acceso a la tarjeta, y decide qué hace el juego sin ella (normalmente: seguir jugando y no guardar).

**Darle una tarjeta a v32sim.** `-M FILE` (`--memcfile=FILE`) carga un archivo de tarjeta y vuelca en él los cambios al final de cada fotograma; v32sim no crea un archivo que falte (`-M missing.bin` se detiene con "Unable to open"). Un archivo de tarjeta son los 8 bytes `V32-MEMC` seguidos de las 262.144 palabras de la tarjeta en little-endian, 1.048.584 bytes en total ([asmref](../asmref.es.md#archivo-de-tarjeta-de-memoria)). [`make_card.py`](examples/ch14-data/make_card.py) escribe una en blanco (todas las palabras a cero) o, con `--foreign`, una que contiene los datos de otro juego:

```sh
$ python3 make_card.py card.bin
wrote card.bin 1048584 bytes
```

`od` lee el archivo de la tarjeta: la palabra `n` de la tarjeta está en el byte `8 + 4 n` del archivo, así que la primera palabra de nuestro registro, la palabra 20, está en el byte 88.

**Un formato robusto.** Como una tarjeta puede estar en blanco, puede contener datos *de otro juego*, puede contener los nuestros de una versión anterior del juego o puede estar dañada, una partida guardada necesita algo más que los números. La convención de la biblioteca de C estándar de la consola es que las primeras **20 palabras son una firma** que identifica al dueño (todo ceros significa en blanco). [`savecard.asm`](examples/ch14-data/savecard.asm) añade una versión y una suma de verificación:

| Palabras | Contenido | Por qué |
|---|---|---|
| 0 a 19 | firma: `V32AS CH14 SAVE`, rellenada con ceros | "esto es mío"; todo ceros = en blanco |
| 20 | versión del formato (1) | para poder reconocer un formato posterior |
| 21 | número de partidas | datos |
| 22 | mejor puntuación | datos |
| 23 | suma de verificación de las palabras 20 a 22 | se detecta un registro dañado o escrito a medias |

La carga valida por orden, y solo entonces se fía de los números:

```mermaid
flowchart TD
    A["cargar"] --> B{"¿MEM_Connected?"}
    B -- no --> N["NO CARD: seguir jugando, nunca guardar"]
    B -- sí --> C{"¿firma igual a la nuestra?"}
    C -- sí --> D{"¿versión y suma de verificación correctas?"}
    D -- sí --> OK["LOADED: usar los números"]
    D -- no --> BAD["DAMAGED: empezar de cero, se puede sobrescribir"]
    C -- no --> E{"¿todo ceros?"}
    E -- sí --> NEW["BLANK: empezar de cero, se puede formatear"]
    E -- no --> F["FOREIGN: mirar, nunca escribir"]
```

Las dos comparaciones son `cmps` (nuestra firma en ROM frente a la tarjeta, y luego un bloque de 20 ceros en ROM frente a la tarjeta). La firma se construye como la de Snake, con `%strlen` y `%rep` rellenándola hasta exactamente 20 palabras, y el cargador es una transcripción directa del diagrama:

```asm
; ---------------------------------------------------------------------------
; _load_game: averigua qué hay en la tarjeta y carga la partida si es nuestra y está sana
; entradas: ninguna   salidas: ninguna (se fijan V_STATUS, V_CAN_SAVE, V_PLAYS, V_BEST)
; modifica: R0, R1 (CR, SR y DR se guardan)
; ---------------------------------------------------------------------------
_load_game:
    mov   R0, 0
    mov   [V_CAN_SAVE], R0
    mov   [V_PLAYS], R0
    mov   [V_BEST], R0
    mov   R0, STATUS_NO_CARD
    mov   [V_STATUS], R0
    in    R0, MEM_Connected
    jf    R0, .done                 ; sin tarjeta: su memoria ni siquiera existe. Parar.

    push  CR
    push  SR
    push  DR
    mov   CR, SIG_WORDS
    mov   DR, _signature
    mov   SR, CARD
    cmps  R0                        ; R0 = 0 si las 20 palabras son iguales
    jf    R0, .ours
    mov   CR, SIG_WORDS             ; no es nuestra: ¿está en blanco (todo ceros)?
    mov   DR, _zeros
    mov   SR, CARD
    cmps  R0
    jf    R0, .blank
    mov   R0, STATUS_FOREIGN        ; datos de otro: mirar, pero nunca tocar
    jmp   .status
.blank:
    mov   R0, 1
    mov   [V_CAN_SAVE], R0          ; una tarjeta en blanco se puede formatear
    mov   R0, STATUS_NEW_CARD
    jmp   .status
.ours:
    mov   R0, 1
    mov   [V_CAN_SAVE], R0          ; nuestra: podemos sobrescribirla, esté sana o no
    mov   R0, [CARD_VERSION]
    ine   R0, SAVE_VERSION
    jt    R0, .corrupt              ; un formato que no conocemos
    mov   R0, CARD_VERSION
    mov   R1, SAVE_WORDS
    call  _checksum
    mov   R1, [CARD_CHECK]
    ine   R0, R1
    jt    R0, .corrupt              ; los números no coinciden con su suma de verificación
    mov   R0, [CARD_PLAYS]
    mov   [V_PLAYS], R0
    mov   R0, [CARD_BEST]
    mov   [V_BEST], R0
    mov   R0, STATUS_LOADED
    jmp   .status
.corrupt:
    mov   R0, STATUS_CORRUPT        ; empezar de cero (y sobrescribirla en el próximo guardado)
.status:
    mov   [V_STATUS], R0
    pop   DR
    pop   SR
    pop   CR
.done:
    ret
```

Guardar escribe **todo, con la suma de verificación al final**: si un guardado pudiera interrumpirse entre palabras (dentro de un fotograma no puede, pero un juego podría repartir uno entre varios), un registro escrito a medias no pasaría la suma de verificación en lugar de parecer válido. `movs` copia la firma desde la ROM; la suma de verificación es un hash sencillo, `h = h * 31 + word`, sobre las palabras tal como están *en la tarjeta*, así que cubre exactamente lo que leerá una carga posterior:

```asm
; ---------------------------------------------------------------------------
; _save_game: escribe el registro completo, con la suma de verificación al final
; entradas: ninguna   salidas: ninguna   modifica: R0, R1 (CR, SR y DR se guardan)
; ---------------------------------------------------------------------------
_save_game:
    mov   R0, [V_CAN_SAVE]
    jf    R0, .done                 ; sin tarjeta, o no es nuestra tarjeta
    push  CR
    push  SR
    push  DR
    mov   SR, _signature            ; ROM -> tarjeta, 20 palabras en una instrucción
    mov   DR, CARD
    mov   CR, SIG_WORDS
    movs
    pop   DR
    pop   SR
    pop   CR
    mov   R0, SAVE_VERSION
    mov   [CARD_VERSION], R0
    mov   R0, [V_PLAYS]
    mov   [CARD_PLAYS], R0
    mov   R0, [V_BEST]
    mov   [CARD_BEST], R0
    mov   R0, CARD_VERSION
    mov   R1, SAVE_WORDS
    call  _checksum
    mov   [CARD_CHECK], R0
    mov   R0, _msg_saved
    mov   [V_MESSAGE], R0
.done:
    ret

; ---------------------------------------------------------------------------
; _erase_save: volver a una tarjeta en blanco (ceros sobre la firma y el registro)
; entradas: ninguna   salidas: ninguna   modifica: R0 (CR, SR y DR se guardan)
; ---------------------------------------------------------------------------
_erase_save:
    mov   R0, [V_CAN_SAVE]
    jf    R0, .done
    push  CR
    push  SR
    push  DR
    mov   SR, 0                     ; SETS: el valor ...
    mov   DR, CARD                  ; ... la primera dirección ...
    mov   CR, WIPE_WORDS            ; ... y cuántas palabras
    sets
    pop   DR
    pop   SR
    pop   CR
    mov   R0, 0
    mov   [V_PLAYS], R0
    mov   [V_BEST], R0
    mov   R0, STATUS_NEW_CARD
    mov   [V_STATUS], R0
    mov   R0, _msg_erased
    mov   [V_MESSAGE], R0
.done:
    ret

; ---------------------------------------------------------------------------
; _checksum: un hash de R1 palabras consecutivas a partir de la dirección R0: h = h * 31 + palabra
; entradas: R0 = dirección, R1 = cantidad (al menos 1)   salidas: R0 = hash   modifica: nada más
; ---------------------------------------------------------------------------
_checksum:
    push  R1
    push  R2
    push  R3
    mov   R2, R0                    ; R2 = dirección de la siguiente palabra
    mov   R0, 0                     ; R0 = el hash hasta ahora
.word:
    mov   R3, [R2]
    imul  R0, 31
    iadd  R0, R3
    iadd  R2, 1
    isub  R1, 1
    jt    R1, .word
    pop   R3
    pop   R2
    pop   R1
    ret
```

Fíjate en lo que `_save_game` y `_erase_save` no hacen: comprueban `V_CAN_SAVE`, que solo vale 1 para una tarjeta en blanco o una que es nuestra. Una tarjeta ajena nunca se escribe, y una tarjeta que no está nunca se toca.

**Dos ejecuciones con una misma tarjeta.** El programa muestra el estado, el número de partidas, el récord y la puntuación actual; A suma 10 a la puntuación, START guarda y B borra. La primera ejecución, con una tarjeta en blanco, pulsa A dos veces y START; la segunda no hace nada:

```sh
$ python3 make_card.py card.bin
wrote card.bin 1048584 bytes
$ od -A d -t d4 -j 88 -N 16 card.bin
0000088           0           0           0           0
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=420 -M card.bin \
         --input='A@10-11,A@15-16,Start@20-21' bin/savecard.v32
$ od -A d -t d4 -j 88 -N 16 card.bin
0000088           1           1          20        1012
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=420 -M card.bin bin/savecard.v32
$ od -A d -t d4 -j 88 -N 16 card.bin
0000088           1           2          20        1043
```

El registro tras la primera ejecución es versión 1, una partida, récord 20 y suma de verificación `(1 * 31 + 1) * 31 + 20 = 1012`; tras la segunda, el número de partidas es 2 y la suma de verificación `(1 * 31 + 2) * 31 + 20 = 1043`. La segunda ejecución leyó la partida guardada por la primera: la pantalla muestra `LOADED`, `PLAYS: 2`, `BEST: 20`.

![La segunda ejecución: la tarjeta indica LOADED, 2 partidas y un récord de 20 de la primera ejecución](images/ch14-savecard.png)

**Los otros tres caminos**, también ejecutados:

* *Sin tarjeta* (sin `-M`): la línea de estado dice `NO CARD`, el juego funciona y no se guarda nada.
* *Una partida guardada dañada*: cambia el número de partidas de la tarjeta de la segunda ejecución sin arreglar la suma de verificación, y vuelve a ejecutar:

  ```sh
  $ printf '\143' | dd of=card.bin bs=1 seek=92 conv=notrunc 2>/dev/null
  $ od -A d -t d4 -j 88 -N 16 card.bin
  0000088           1          99          20        1043
  $ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=420 -M card.bin bin/savecard.v32
  $ od -A d -t d4 -j 88 -N 16 card.bin
  0000088           1           1           0         992
  ```

  La pantalla decía `DAMAGED SAVE: STARTING OVER`; el juego empezó de cero y luego guardó un registro sano (1 partida, récord 0, suma de verificación 992).
* *La tarjeta de otro juego* (`make_card.py foreign.bin --foreign`): la pantalla dice `ANOTHER GAME'S CARD: HANDS OFF`, y START y B no hacen nada. La tarjeta queda bit a bit como estaba (la firma `OTHER GAME 1.0` y la palabra 20, 12345):

  ```sh
  $ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=420 -M foreign.bin \
           --input='Start@10-11,B@12-13' bin/savecard.v32
  $ od -A d -t d4 -j 8 -N 16 foreign.bin
  0000008          79          84          72          69
  $ od -A d -t d4 -j 88 -N 16 foreign.bin
  0000088       12345           0           0           0
  ```

**Consejos prácticos.** Guarda en momentos naturales (fin de partida, un punto de control, el final de un nivel), no en cada fotograma; incluye una palabra de versión para poder cambiar el formato; mantén tus datos lejos de las palabras de la firma; nunca guardes *direcciones* (un puntero a la ROM o a la RAM no significa nada en otra sesión ni en otra compilación); y guarda enteros, que son exactos (a diferencia de la parte fraccionaria de un float, un contador no deriva).

## Pruebas y compilación

Todo se ejecuta sin interfaz. Para los programas de datos de este capítulo, una ejecución es una compilación y una captura de pantalla:

```sh
$ v32as --build-scripts -o obj/tilemap.vbin tilemap.asm
$ ./Make.sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=500 \
         --input='Right@2-100,Down@5-80' --screenshot-at=200 \
         --screenshot-file=shot-%d.png bin/tilemap.v32
```

(`--max-frames` cuenta también los aproximadamente 250 fotogramas del logotipo de la BIOS; `--screenshot-at` cuenta los fotogramas del cartucho desde 0. Para el conjunto completo de opciones de v32sim, consulta [15. Depuración](15-debugging.es.md#depurar-con-v32sim)). Las paredes se probaron manteniendo Derecha durante 400 fotogramas desde el tile (4, 4): el jugador se detuvo en x = 516, donde la caja se encuentra con el árbol de la columna 17 (`516 + 27 = 543`, a un píxel de su primera columna, 544). `--dump=N@ADDR` imprime palabras de RAM, y así es como se leyó.

`rm -rf bin obj` elimina los productos de la compilación.

---

← [13. Tutorial: un scroller](13-tutorial-scroller.es.md) · [Índice](README.es.md) · [15. Depuración](15-debugging.es.md) →
