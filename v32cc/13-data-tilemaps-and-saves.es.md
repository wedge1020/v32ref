[English](13-data-tilemaps-and-saves.md) | **Español** | [Français](13-data-tilemaps-and-saves.fr.md)

# 13. Datos, mapas de tiles y la tarjeta de memoria

Un juego es código y **datos**, y en Vircon32 la diferencia entre ambos importa más que en un PC: el cartucho es memoria de solo lectura que contiene las dos cosas, la RAM es pequeña y se borra al encender, y nada sobrevive a un apagado salvo lo que guardes en la **tarjeta de memoria**. Este capítulo trata de los datos. Empieza por *dónde* vive cada tipo de dato y cómo saberlo (`const`, `embedded`, `static`, una global corriente), pasa a las **tablas** como forma de escribir juegos (animación, curvas, niveles, texto), explica `embedded` y `#embed` exactamente como los define v32cc, construye un **mapa de tiles** en cuatro formatos de almacenamiento detrás de una sola función (con atributos, colisiones por consulta y dibujando solo las columnas visibles) y termina con la tarjeta de memoria a fondo: el hardware, las dos formas de usarla (`memcard.h` y los archivos de la biblioteca de C) y cómo **diseñar un formato de guardado** que sobreviva a versiones nuevas, a daños, a varias ranuras, a la falta de tarjeta y a la tarjeta de otro juego.

El [capítulo 5](05-c-on-vircon32.es.md#const-la-rom-y-dónde-viven-los-datos) presentó la ROM y la RAM, y el [capítulo 11](11-tutorial-snake.es.md#paso-4-la-tarjeta-de-memoria) construyó una tabla de puntuaciones máximas en la tarjeta con una firma, una versión y una suma de comprobación. Este capítulo se apoya en los dos y no los repite: si no has leído la [sección de la tarjeta](11-tutorial-snake.es.md#paso-4-la-tarjeta-de-memoria) del capítulo de Snake, léela antes, porque los seis estados de una tarjeta y el orden de las comprobaciones se usan aquí sin volver a explicarlos. El [capítulo 12](12-tutorial-scroller.es.md) dibuja su mapa a partir de simples arrays de cadenas; este capítulo muestra qué más puede ser un mapa y qué cuesta cada opción. Los programas están en [`examples/ch13-data/`](examples/ch13-data/README.es.md).

**Qué se ejecutó.** Todos los programas de este capítulo se compilaron con v32cc `20270101-release`, se ensamblaron con v32as `20270101-release`, se empaquetaron con el `packrom` oficial y se ejecutaron sin interfaz en v32sim `20270101-release` con entrada de mando programada (`--input`), un archivo de tarjeta de memoria (`-M`) y capturas de pantalla; las capturas y los números de abajo salen de esas ejecuciones, y los comandos están en [Compílalo y ejecútalo](#compílalo-y-ejecútalo).

## Contenido

- [Dónde viven los datos](#dónde-viven-los-datos)
  - [Los tipos, lado a lado](#los-tipos-lado-a-lado)
  - [Una tabla de punteros no está en ROM automáticamente](#una-tabla-de-punteros-no-está-en-rom-automáticamente)
  - [Cómo saber dónde está un objeto](#cómo-saber-dónde-está-un-objeto)
- [Tablas de datos](#tablas-de-datos)
  - [Por qué tablas](#por-qué-tablas)
  - [Tablas de consulta: y por qué no para el seno](#tablas-de-consulta-y-por-qué-no-para-el-seno)
  - [Animación, curvas y niveles como datos](#animación-curvas-y-niveles-como-datos)
  - [Diseñar una tabla](#diseñar-una-tabla)
- [embedded y #embed](#embedded-y-embed)
  - [embedded: un archivo como palabras](#embedded-un-archivo-como-palabras)
  - [#embed: un archivo como lista de bytes](#embed-un-archivo-como-lista-de-bytes)
  - [Cuál usar y dónde se busca el archivo](#cuál-usar-y-dónde-se-busca-el-archivo)
- [Mapas de tiles como datos](#mapas-de-tiles-como-datos)
  - [Un mapa desde un editor de mapas: `#tilemap`](#un-mapa-desde-un-editor-de-mapas-tilemap)
  - [Cuatro formatos y lo que cuestan](#cuatro-formatos-y-lo-que-cuestan)
  - [Convertir un mapa al compilar](#convertir-un-mapa-al-compilar)
  - [Una función delante de todos](#una-función-delante-de-todos)
  - [Atributos de tiles y colisiones](#atributos-de-tiles-y-colisiones)
  - [Dibujar solo lo visible](#dibujar-solo-lo-visible)
  - [ROM para el mapa, RAM para lo que cambia](#rom-para-el-mapa-ram-para-lo-que-cambia)
  - [Los cuatro formatos, en ejecución](#los-cuatro-formatos-en-ejecución)
- [La tarjeta de memoria a fondo](#la-tarjeta-de-memoria-a-fondo)
  - [El hardware](#el-hardware)
  - [Dos formas de usar la tarjeta](#dos-formas-de-usar-la-tarjeta)
  - [Diseñar un formato de guardado](#diseñar-un-formato-de-guardado)
  - [Ranuras que fallan por separado](#ranuras-que-fallan-por-separado)
  - [Versiones y migración](#versiones-y-migración)
  - [El programa](#el-programa)
  - [El mismo trabajo con archivos](#el-mismo-trabajo-con-archivos)
  - [Sin tarjeta, la tarjeta de otro juego](#sin-tarjeta-la-tarjeta-de-otro-juego)
  - [Probar sin consola](#probar-sin-consola)
- [Errores comunes](#errores-comunes)
- [Compílalo y ejecútalo](#compílalo-y-ejecútalo)
- [Referencia rápida](#referencia-rápida)
- [Ideas para ampliarlo](#ideas-para-ampliarlo)

## Dónde viven los datos

La máquina tiene cuatro páginas de memoria ([mapa de memoria](../asmref.es.md#mapa-de-memoria-de-vircon32)). Dos importan para los datos: la página del **cartucho** en `0x20000000`, que es de solo lectura y contiene el programa *y* todas las constantes, y la página de **RAM** en 0, que es de lectura y escritura, tiene 4M palabras, se pone a cero al encender y contiene las globales, la pila y el montón. La tarjeta de memoria es un tercer lugar para los datos, con sus propias reglas, que se trata [más abajo](#la-tarjeta-de-memoria-a-fondo).

```mermaid
flowchart LR
    subgraph rom ["Página del cartucho 0x20000000: solo lectura"]
        code["código"]
        consts["tablas const, literales de cadena"]
        emb["archivos embedded"]
    end
    subgraph ram ["Página de RAM 0: lectura/escritura, 4M palabras"]
        globals["globales y locales static: desde la palabra 1 hacia arriba"]
        heap["el montón de malloc: desde 1M palabras hacia arriba"]
        stack["la pila: desde 0x3FFFFF hacia abajo"]
    end
    subgraph card ["Página de la tarjeta de memoria 0x30000000: lectura/escritura, 256k palabras, puede faltar"]
        sig["firma, y luego lo tuyo"]
    end
    rom -. "se lee donde está: no se copia nada" .-> ram
    ram -. "card_read_data / card_write_data" .-> card
```

Al arrancar no se copia nada de la ROM a la RAM. Una tabla `const` se lee *en el cartucho*, con el mismo `mov R0, [address]` que lee la RAM, así que no cuesta RAM ni tiempo de arranque. Todo lo que el programa modifica tiene que estar en la RAM, y la RAM no tiene más valor inicial que el cero: la consola la borra entera al encender, así que una global con un inicializador distinto de cero se **inicializa con código** que se ejecuta antes de `main` (el capítulo 5 muestra las instrucciones). Ese único hecho explica casi toda esta sección.

### Los tipos, lado a lado

| Declaración | Dónde | Coste | Modificable |
|---|---|---|---|
| `const int t[ 4 ] = { 1, 2, 3, 4 };` | ROM | 4 palabras de ROM | no: asignar es un error de compilación |
| `static const int t[ 4 ] = ...;` | ROM | lo mismo, y privada del archivo | no |
| `const char* const names[ 2 ] = { "ab", "cd" };` | ROM: el array *y* las cadenas | 2 punteros + los caracteres | no |
| `embedded int blob[] = "file.bin";` | ROM | el tamaño del archivo en palabras, nada más | **no** por diseño, pero el compilador no te lo impide (ver abajo) |
| `int t[ 4 ] = { 1, 2, 3, 4 };` | RAM | 4 palabras de RAM **y** unas 8 palabras de código de arranque | sí |
| `int t[ 100 ];` | RAM | 100 palabras de RAM, sin código | sí |
| `static int calls;` en una función | RAM, como una global | 1 palabra de RAM | sí |
| una local `int x;` | la pila | nada permanente | sí |
| `malloc( n )` | RAM, el montón | `n` palabras mientras viva, más una cabecera | sí |

La que hay que mirar es la quinta fila. `int t[ 4 ] = { 1, 2, 3, 4 };` *funciona*, pero cuesta ROM por el código que guarda los cuatro valores al arrancar, y RAM por las cuatro palabras; como `const` cuesta las cuatro palabras de ROM y nada más. **Si una tabla nunca se escribe, hazla `const`.**

### Una tabla de punteros no está en ROM automáticamente

Este es el error que más vale la pena conocer. Aquí hay dos arrays de cadenas (de [`where.c`](examples/ch13-data/where.c)):

```c
const char* const  names[ 2 ]         = { "ONE", "TWO" };    // ROM
const char*        names_in_ram[ 2 ]  = { "ONE", "TWO" };    // el array está en RAM
```

Parecen iguales y no lo son. En `names_in_ram` los *caracteres* son `const` (eso es lo que dice el primer `const`: `const char*` es «puntero a const char»), pero **el array de punteros no lo es**: puedes escribir legalmente `names_in_ram[ 0 ] = "THREE"`. Así que el array es una variable en RAM y v32cc lo rellena con código de arranque. El ensamblador generado lo muestra:

```asm
__global_scope_initialization:
  mov R0, __literal_string_0
  mov [global_names2], R0
  mov R0, __literal_string_1
  mov [%eval(global_names2+1)], R0
```

mientras que `names`, el que lleva el segundo `const`, es una simple lista de direcciones en la sección de solo lectura:

```asm
__const_names:
  pointer __literal_string_0
  pointer __literal_string_1
```

La regla para una tabla de cadenas, de structs que contienen punteros o de punteros a función: pon `const` también **después** del `*` (`const char* const`, `void ( * const handlers[] )( void )`), para que el *array* sea constante.

### Cómo saber dónde está un objeto

Tres formas, de la más barata a la más cara:

1. **La dirección.** Las direcciones de ROM empiezan por `0x2` y las de RAM están por debajo de `0x400000`. [`where.c`](examples/ch13-data/where.c) imprime la dirección de un objeto de cada tipo:

   ![La pantalla de where.c: los arrays const, la cadena y el archivo embedded están en 0x2000....; las globales de 0x505 a 0x510; una local en 0x3FFFED; un bloque de malloc en 0x2FFFFC](images/ch13-where.png)

   El grupo de arriba, `sine_like`, `path`, `names`, `names[ 0 ]` (la dirección del propio literal de cadena) y el blob `embedded`, están todos en `0x2000....`: el cartucho. El grupo de abajo es RAM: las globales y la local `static` desde `0x505` hacia arriba (las primeras 1.280 palabras, por debajo, son el búfer de texto de `show.h`), la local en la pila en `0x3FFFED`, justo debajo del final de la RAM, y un bloque del `malloc` estándar en `0x2FFFFC`, dentro de la región del asignador estándar (de 1M a 3M palabras; el [capítulo 15](15-the-c-library.es.md) trata el asignador de la biblioteca hospedada).
2. **`--print-kept`** lista lo que el enlace conservó, con su tamaño: líneas `V` para variables (RAM: nombre, dirección, palabras) y líneas `R` para datos de solo lectura. `v32cc tilemap.c -o x.asm --print-kept` es como se leyeron los tamaños de este capítulo.
3. **El ensamblador.** Los datos de ROM están bajo `; read-only data` como `integer`, `pointer`, `string` y `datafile`; las variables de RAM son solo direcciones definidas con `%define`, sin ningún dato.

> [!NOTE]
> v32cc elimina lo que nada usa: una tabla `const` que el programa nunca lee no está en el cartucho, aunque esté en una cabecera que incluyas. Por eso `maps.h`, más abajo, puede incluir los cuatro formatos de mapa y cada compilación conserva solo uno.

## Tablas de datos

### Por qué tablas

Una **tabla** son datos que ocupan el lugar de una serie de sentencias `if` o de un cálculo. En esta máquina las tablas son la forma natural de escribir un juego, por tres razones. Son **baratas**: una tabla `const` cuesta sus palabras de ROM y una lectura cuesta una instrucción. **Separan el diseño del código**: la velocidad del nivel 2 es un número en una tabla, no una línea en una función, y un diseñador, o tú dentro de un mes, la cambia sin tocar la lógica. Y son **comprobables**: `sizeof table / sizeof table[ 0 ]` es la longitud, un inicializador designado `[ TILE_COIN ] = ...` ata una fila a su significado, y una fila que falta se ve.

Los tipos de tabla que usa un juego:

| Tipo | Ejemplo | Dónde en esta serie |
|---|---|---|
| **Tabla de consulta** | un valor precalculado para cada entrada: los puntos de cada tipo de enemigo, una curva, `tile_flags[ tile ]` | abajo y [atributos de tiles](#atributos-de-tiles-y-colisiones) |
| **Tabla de regiones** | los rectángulos de una hoja de sprites | [capítulo 7](07-graphics.es.md#una-tabla-de-regiones-para-una-hoja-de-sprites) |
| **Tabla de animación** | qué fotograma y durante cuántos ticks | abajo |
| **Datos de nivel** | el mapa, las oleadas de enemigos, la velocidad | [mapas de tiles](#mapas-de-tiles-como-datos) y [capítulo 12](12-tutorial-scroller.es.md) |
| **Tabla de cadenas** | todos los mensajes, los nombres de las opciones del menú | [`const char* const`](#una-tabla-de-punteros-no-está-en-rom-automáticamente) |
| **Tabla de despacho** | una función por estado o por tecla | [capítulo 6](06-game-loop-and-timing.es.md#con-una-tabla-de-funciones) |

### Tablas de consulta: y por qué no para el seno

En un PC la tabla de consulta clásica es la tabla de senos, porque `sin` es lento. **En Vircon32 no lo es**: la CPU tiene `SIN`, `ACOS`, `ATAN2`, `SQRT` y `POW` como instrucciones sueltas ([juego de instrucciones](../asmref.es.md#sin)), y el `sin()` estándar de `math.h` son unas pocas instrucciones alrededor de `sin R0`. Una tabla de senos costaría ROM y una lectura de memoria para sustituir una sola instrucción. En esta máquina las tablas son para lo que la CPU *no* tiene: una curva que no es un seno (una desaceleración, un arco de salto que un diseñador ajustó a mano), una correspondencia sin fórmula (el color de cada tipo de tile, la puntuación de cada enemigo), una serie de puntos de ruta. Acuérdate de preguntarte «¿qué instrucción hace esto?» antes de construir una tabla para evitar un cálculo.

### Animación, curvas y niveles como datos

[`tables.c`](examples/ch13-data/tables.c) tiene tres tablas. Las dos primeras animan una moneda:

```c
// un paso del giro: lo ancha que es la moneda, como fracción de su anchura total, y durante cuántos fotogramas
typedef struct
{
    float width;
    int   frames;
} SpinStep;

const SpinStep spin[ 7 ] =
{
    { 1.00, 8 }, { 0.70, 3 }, { 0.40, 3 }, { 0.10, 4 },
    { 0.40, 3 }, { 0.70, 3 }, { 1.00, 8 }
};

// la altura de la moneda sobre su posición de reposo en cada fotograma de un salto: rápido al principio, más lento cerca de arriba
const int bounce[ 12 ] = { 0, 15, 28, 39, 48, 55, 60, 63, 64, 64, 63, 60 };
```

La animación es la tabla `spin`: lo ancha que es la moneda y durante cuántos fotogramas, una vuelta completa en siete filas. Nada en el código conoce los números. Las funciones que la leen son pequeñas y son toda la lógica:

```c
// en qué paso del giro está la moneda en el fotograma `frame` de la animación, buscado recorriendo la tabla
int spin_step_at( int frame )
{
    int total = 0;

    for( int i = 0; i < SPIN_STEPS; i++ )
        total += spin[ i ].frames;
    frame %= total;

    for( int i = 0; i < SPIN_STEPS; i++ )
    {
        if( frame < spin[ i ].frames )
            return i;
        frame -= spin[ i ].frames;
    }
    return 0;
}
```

La tercera tabla es el diseño del juego, una **tabla de structs** construida con inicializadores designados:

```c
typedef struct
{
    const char* name;
    float       scroll_speed;
    int         columns;
} LevelInfo;

const LevelInfo levels[ 3 ] =
{
    { .name = "SECTOR 1", .scroll_speed = 1.5, .columns = 100 },
    { .name = "SECTOR 2", .scroll_speed = 2.0, .columns = 100 },
    { .name = "SECTOR 3", .scroll_speed = 2.5, .columns = 140 }
};

#define LEVEL_COUNT  ( sizeof( levels ) / sizeof( levels[ 0 ] ) )
```

`sizeof` cuenta palabras, así que la macro de longitud es correcta en esta máquina sin ninguna conversión. El programa muestra la moneda girando y botando y deja elegir un nivel con LEFT y RIGHT; la captura se tomó tras un RIGHT (SECTOR 2), con la moneda a mitad de giro:

![La pantalla de tables.c: SECTOR 2, COLUMNS 100, SPEED 2 y una moneda girando](images/ch13-tables.png)

(La moneda se coloca por su punto de anclaje (hotspot), que `define_region` toma como un punto *de la textura*, no de la región: `180, 20` es el centro del tile cuya esquina superior izquierda está en `160, 0`. La primera versión de este programa pasaba `20, 20` y dibujaba la moneda 160 píxeles a la derecha de donde se pedía, y así es como se comprobó esa regla.)

### Diseñar una tabla

- **Indexa con un `enum`.** `[ TILE_GRASS ] = TF_SOLID` dice qué es la fila; añadir un tile en medio del enum sin su fila deja un hueco visible (una posición sin inicializar vale cero), no una tabla desplazada.
- **Una tabla de structs, no varios arrays paralelos.** `levels[ n ].name` y `levels[ n ].scroll_speed` siguen juntos cuando insertas un nivel.
- **Calcula la longitud** con `sizeof`; nunca escribas el 3 dos veces.
- **`const`, incluido el segundo `const` para los punteros.**
- **Mantén la tabla ordenada o con clave si vas a buscar en ella.** Una tabla recorrida linealmente, como en `spin_step_at`, está bien para siete filas y mal para setecientas.

## embedded y #embed

Una textura o un sonido es un archivo que las herramientas de compilación convierten y que `packrom` coloca en el cartucho en su propia zona ([capítulo 4](04-the-build-pipeline.es.md#las-cuatro-indicaciones-de-cartucho)): la GPU y la SPU lo leen, la CPU no puede. **Tus propios archivos de datos** (un nivel, una tabla generada por una herramienta, un script, una fuente) tiene que leerlos la CPU, y van **en la ROM del programa**. v32cc tiene dos formas de hacerlo, y se diferencian en una cosa: de qué está hecho cada elemento del array.

### embedded: un archivo como palabras

```c
embedded int level_flat[] = "assets/level.bin";
```

`embedded` es la declaración del compilador estándar, que v32cc conserva. El array se rellena con el **contenido del archivo, leído como palabras de 32 bits en little-endian**: los bytes 0 a 3 son el elemento 0, y así sucesivamente. En el ensamblador es una sola línea, y es el *ensamblador* quien lee el archivo:

```asm
__embedded_level_flat:
  datafile "../assets/level.bin"
```

así que un archivo de 3.600 bytes son 900 palabras de ROM, el array tiene 900 elementos y `sizeof( level_flat )` vale 900. Las reglas, cada una comprobada con el compilador:

| Regla | Detalle |
|---|---|
| El tipo de elemento | un array cuyos elementos ocupen una palabra: `int`, `float`, `char`, un puntero, `unsigned`. Un struct de una palabra se acepta; cualquier cosa mayor da `an embedded variable must be an array of one-word elements (int, float, ...)` |
| La longitud | si la omites (`level_flat[]`), son las palabras del archivo. Si das una **mayor**, el resto se rellena con ceros. Si das una **menor**, es un error: `embedded file "lvl.bin" is 6 words, too big for an array of 3 (it would be cut off)` |
| El tamaño del archivo | se cuenta como `( bytes + 3 ) / 4` palabras, y la referencia del ensamblador dice que un `datafile` debe ser **múltiplo de 4 bytes**: escribe tus archivos así (`struct.pack( "<i", ... )` lo hace) |
| Un archivo vacío | un error: `is empty` |
| Un archivo que no existe | un error que nombra todos los sitios donde buscó: `cannot open embedded file "nothere.bin" (searched '.', ...)` |
| Declaraciones | en el ámbito del archivo o dentro de una función (el objeto sigue siendo una sola copia en ROM, con un nombre único); `static embedded` es privado del archivo; `embedded int[ 6 ] a = "f";` (la sintaxis de declarador estándar) también funciona |
| **Solo lectura** | el objeto está en ROM, pero **no** está calificado como `const`, así que `level_flat[ 0 ] = 1;` compila sin aviso, incluso con `-Wall`, y es un error `InvalidMemoryWrite` en tiempo de ejecución ([errores de la CPU](../asmref.es.md#códigos-de-error-de-la-cpu)). Escribe `const embedded int level_flat[] = ...;` y la misma línea es un error de compilación: `assignment to const-qualified object` |
| Sin usar | no está en el cartucho, como cualquier dato no referenciado |

El aspecto del archivo generado es el propio archivo: [`maptool.py`](examples/ch13-data/maptool.py) escribe `level.bin` con `struct.pack( "<i", tile )` para cada tile del mapa, 900 palabras.

> [!TIP]
> Escribe siempre `const embedded`. El lenguaje no tiene `const` en la declaración estándar, pero v32cc lo acepta, y convertir un error en la consola del *jugador* en un error en *tu* compilación es precisamente para lo que sirve `const`.

### #embed: un archivo como lista de bytes

```c
const char text[] =
{
#embed "assets/level.txt"
};
```

`#embed` es la directiva de preprocesador de C23, y v32cc la implementa como dice el estándar: se sustituye por los **bytes del archivo como una lista de enteros separados por comas**, un número por byte (`-E` muestra `46,46,35,35,10,...`). Cada elemento de `text[]` es, por tanto, un *carácter*, como lo es una cadena de C en esta máquina, un carácter por palabra, y un archivo de texto de 909 bytes da un array de 909 palabras. La directiva acepta los parámetros del estándar, y todos funcionan:

| Parámetro | Efecto |
|---|---|
| `limit( N )` | como mucho los N primeros bytes |
| `prefix( tokens )` | tokens que se ponen antes de la lista, si la hay |
| `suffix( tokens )` | tokens que se ponen después, si la hay |
| `if_empty( tokens )` | qué poner en su lugar si el archivo está vacío (o con `limit( 0 )`) |

```c
// los cuatro primeros bytes del archivo de texto, con un 0 añadido: el texto de los cuatro primeros tiles como cadena de C
const char first_four[] =
{
#embed "assets/level.txt" limit( 4 ) suffix( , 0 )
};
```

Como es una directiva de preprocesador, `#embed` puede ir en cualquier sitio donde pueda ir una lista de números: en un array de `char`, de `int` o de `float`, en el inicializador de un struct. `#embed < file >` con corchetes angulares busca solo en los directorios de `-I`. Un parámetro desconocido o un archivo que no existe es un error fatal.

[`embed.c`](examples/ch13-data/embed.c) incluye el **mismo nivel dos veces**, `level.bin` con `embedded` (900 palabras, un número de tile cada una) y `level.txt` con `#embed` (909 palabras: 100 caracteres y un salto de línea por cada una de las 9 filas), y comprueba que coinciden tile a tile:

![La pantalla de embed.c: 900 palabras en flat[], 909 palabras en text[], 0 tiles distintos, los cuatro primeros caracteres .... y las 30 primeras columnas de la fila 7](images/ch13-embed.png)

### Cuál usar y dónde se busca el archivo

| Tienes | Usa | Porque |
|---|---|---|
| un archivo binario de palabras de 32 bits (una tabla, un mapa, una fuente generada por una herramienta) | `embedded` | una palabra por elemento, sin texto de por medio; lo lee el ensamblador, así que la compilación sigue siendo rápida |
| un archivo de texto (un mapa dibujado en un editor de texto, un script, una lista de mensajes) | `#embed` | un elemento por carácter, que es lo que es una cadena aquí; además puede llevar un `prefix` y un `suffix` para formar una cadena |
| un archivo de **bytes** que quieres a uno por elemento | `#embed` | `embedded` empaquetaría cuatro bytes en cada palabra |
| un archivo que quieres empaquetado a cuatro bytes por palabra, para ahorrar ROM | `embedded`, y desempaqueta con desplazamientos | una tabla de valores de 8 bits ocupa la cuarta parte, a cambio de código para leerla |

Los dos se buscan, se escriben y se registran de la misma forma:

- **Dónde se buscan.** Un nombre entre comillas se busca junto al archivo que contiene la declaración o la directiva, después en cada directorio de `-I` y después en el directorio actual; una ruta absoluta se usa tal cual. El error lista todos los sitios probados. (`embedded` se busca exactamente igual que `#embed "..."`.)
- **Cuándo se leen.** `#embed` se lee en *tiempo de compilación*, dentro del programa. Un archivo `embedded` solo se *nombra* en tiempo de compilación (se lee su tamaño, para dimensionar el array) y **lo lee el ensamblador**. El ensamblador generado dice dónde está, y `--embed-paths=` elige cómo se escribe la ruta: `auto` (por defecto: relativa a la carpeta del archivo de salida cuando se puede, por eso `obj/tilemap.asm` dice `../assets/level.bin`), `absolute`, `relative` (al directorio actual) o `name` (tal como está escrita en el código fuente).
- **Con compilación separada** ([capítulo 14](14-multi-file-projects.es.md)) la ruta se registra en el objeto y se lee al *enlazar*: enlaza desde la misma carpeta o compila con `--embed-paths=absolute`.
- **Dependencias.** `-MD` y `-MMD` listan los archivos incrustados, así que un Makefile recompila cuando cambia `level.bin`.
- **El dialecto estándar.** `embedded` es la declaración del compilador estándar y funciona en `--stock-mode` ([capítulo 16](16-replacing-the-stock-compiler.es.md)); en ese modo la ruta se escribe relativa al directorio actual, que es donde busca el ensamblador estándar. `#embed` es un añadido.

## Mapas de tiles como datos

Un mapa de tiles es una cuadrícula de números pequeños, cada uno de los cuales dice qué tile hay en esa celda. Es la forma más barata de hacer un nivel grande: la imagen son 40 x 40 tiles dibujados a partir de un puñado de regiones, y el *nivel* son unos cientos de palabras. El [capítulo 12](12-tutorial-scroller.es.md) escribe su mapa como un array de cadenas; esta sección ve qué más puede ser un mapa.

**Para meter en un juego un mapa dibujado en un editor de mapas, usa [`#tilemap`](#un-mapa-desde-un-editor-de-mapas-tilemap)**: es el camino directo. Los formatos que vienen después tratan de cómo se *almacena* un mapa, lo que importa cuando el mapa lo genera una herramienta o un script tuyo, o cuando importa lo que ocupa en ROM.

### Un mapa desde un editor de mapas: `#tilemap`

Un archivo `.tmx` es el archivo de mapa de [Tiled](https://www.mapeditor.org); también se puede dibujar con el editor de mapas de tiles del [IDE de v32emu](../v32emu-ide.es.md). Una línea por capa lo incorpora al programa, sin paso de conversión (requiere v32cc `20261224-dev` o posterior). [`tiled.c`](examples/ch13-data/tiled.c) es un ejemplo de una sola pantalla sobre [`assets/level.tmx`](examples/ch13-data/assets/level.tmx), de 16 x 9 tiles en dos capas, `Sky` (nubes, solo se dibujan) y `Walls` (se dibuja y es sólida):

```c
#texture TEX_TILES "assets/tiled_tiles.png"     // 9 pictures in a row; picture 0 is clear
#tilemap SKY   "assets/level.tmx" "Sky"         // SKY[ y ][ x ], SKY_WIDTH, SKY_HEIGHT, ...
#tilemap WALLS "assets/level.tmx" "Walls"       // WALLS[ y ][ x ], WALLS_WIDTH, ...
```

Cada línea crea un array `static const int` en ROM, indexado como `[ y ][ x ]` con la fila de arriba primero, y cuatro constantes con su nombre: `WALLS_WIDTH` y `WALLS_HEIGHT` (el tamaño en tiles), `WALLS_TILE_WIDTH` y `WALLS_TILE_HEIGHT` (un tile en píxeles). Sin el nombre de una capa se lee la primera capa de tiles del mapa. El `.tmx` se busca como el archivo de un `#texture`, primero junto al archivo que contiene la línea, y `-MD` lo incluye, así que un Makefile recompila cuando cambia el mapa. Un array que nadie lee no se guarda. `#tilemap` solo lee los números: la imagen de los tiles sigue siendo tu `#texture` y tus regiones.

**Los números, y por qué la imagen 0 está vacía.** El número de un tile es su posición en el conjunto de tiles, contando desde 0, los mismos números que escribe `tiled2vircon`. Un hueco vacío del mapa es **también 0**. Así que deja vacío el primer tile de la imagen: entonces 0 siempre significa «aquí no hay nada», y los tiles dibujados son 1, 2, 3 y sucesivos. `tiled_tiles.png` son los tiles de `tiles.png` desplazados un lugar a la derecha (con una nube y el jugador detrás), así que el tile 1 es hierba y el 3 es roca, y `tiled.c` usa el número de tile como número de región. El principio del archivo muestra la otra cara: dentro de un `.tmx` los números son uno más (`firstgid="1"`), y `#tilemap` lo descuenta.

```xml
<map version="1.10" orientation="orthogonal" renderorder="right-down" width="16" height="9" tilewidth="40" tileheight="40" infinite="0" nextlayerid="3" nextobjectid="1">
 <tileset firstgid="1" name="tiled_tiles" tilewidth="40" tileheight="40" tilecount="9" columns="9">
  <image source="tiled_tiles.png" width="360" height="40"/>
 </tileset>
 <layer id="1" name="Sky" width="16" height="9">
  <data encoding="csv">
0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
0,0,8,8,0,0,0,0,0,0,0,0,0,8,8,0,
```

Así que la nube, el tile 7, se escribe `8` en el archivo.

**Colisión contra la segunda capa.** El cielo se dibuja y se ignora; solo se consulta `WALLS`, y cualquier tile que haya en ella es sólido:

```c
// is the pixel inside a wall? Left and right of the map are solid, above and below it are not.
int solid( int x, int y )
{
    if( x < 0 || x >= WALLS_WIDTH * TILE_W )
        return 1;
    if( y < 0 || y >= WALLS_HEIGHT * TILE_H )
        return 0;
    return WALLS[ y / TILE_H ][ x / TILE_W ] != 0;
}
```

El jugador es más pequeño que un tile, así que `blocked()` pregunta a `solid()` por las cuatro esquinas de su caja, y el jugador se mueve un píxel cada vez hasta que el siguiente está bloqueado. El dibujo recorre las dos capas, primero el cielo, saltándose los ceros:

```c
            if( SKY[ row ][ col ] )             // 0: nothing to draw
            {
                select_region( SKY[ row ][ col ] );
                draw_region_at( col * TILE_W, row * TILE_H );
            }
```

![La pantalla de tiled.c: dos capas de un mapa de 16 x 9, nubes y plataformas de roca sobre un suelo de hierba, con el jugador de pie en una plataforma](images/ch13-tiled.png)

Para un mapa más ancho que la pantalla, añade una cámara y dibuja solo las [columnas visibles](#dibujar-solo-lo-visible); para tiles que hagan cosas distintas, indexa una [tabla de atributos](#atributos-de-tiles-y-colisiones) con el número de tile. Las dos cosas funcionan con `WALLS[ row ][ col ]` tal cual.

**Cuando algo falla.** Un archivo o una capa que no existen, un segundo `#tilemap` con el mismo nombre para otra cosa, un mapa infinito y la compresión Zstandard son errores de compilación; un tile volteado o girado conserva su número, pierde el volteo y produce un aviso. Los datos de una capa pueden ser CSV, XML o Base64 (sin comprimir, zlib o gzip).

```text
tiled.c:1:12: error: #tilemap file "assets/nomap.tmx" not found (looked in '.', ...)
tiled.c:1:12: error: #tilemap: ".../assets/level.tmx" has no layer "walls"; it has "Sky", "Walls"
tiled.c:2:10: error: #tilemap: 'M' is already another file or layer
tiled.c:1:12: error: #tilemap: the map is infinite: turn off Infinite in Tiled's map properties
tiled.c:1:12: error: #tilemap: layer "Sky" is compressed with zstd: set Tile Layer Format to CSV in Tiled's map properties
tiled.c:1:12: warning: #tilemap "assets/level.tmx": flip marks dropped; 1 tiles [-Wrom-hint]
```

**A la manera estándar.** El compilador estándar no conoce `#tilemap`. La herramienta oficial `tiled2vircon` convierte el mapa en un archivo `.vmap` por capa, con el nombre de la capa, que se incorpora con `embedded` ([abajo](#embedded-un-archivo-como-palabras)):

```sh
$ tiled2vircon assets/level.tmx -o obj          # obj/Sky.vmap and obj/Walls.vmap; obj must exist
```

```c
embedded int[ 9 ][ 16 ] walls = "obj/Walls.vmap";      // walls[ y ][ x ], the same numbers as WALLS
```

Es un paso más en la compilación, y los tamaños los escribes tú. Las dos formas dieron los mismos 144 números para cada capa de este mapa. `MEDIAtoVIRCON assets/level.tmx -o obj` escribe los mismos archivos `.vmap`.

**Un `.vmap` en `#tilemap`.** `#tilemap` también admite un `.vmap`, con el ancho del mapa en tiles detrás del archivo y, si quieres, el alto (necesita v32cc `20261229-dev` o posterior): `#tilemap WALLS "obj/Walls.vmap" 16 9`. El archivo no contiene más que los números de los tiles, así que el ancho no se puede omitir; `WALLS_WIDTH` y `WALLS_HEIGHT` quedan definidas, pero no los dos tamaños del tile. Da también el alto: se comprueba, mientras que un ancho equivocado que resulte dividir el número de tiles pasa inadvertido y deforma el mapa. Si tienes el `.tmx`, nombrarlo es más sencillo. Un `tiled2vircon` publicado (hasta la v26.11.05) escribe un `.vmap` defectuoso cuando el Tile Layer Format del mapa es Base64: ponlo en CSV, o convierte con MEDIAtoVIRCON.

### Cuatro formatos y lo que cuestan

El mapa de prueba es [`assets/level.txt`](examples/ch13-data/assets/level.txt): 100 columnas por 9 filas de tiles de 40 píxeles, es decir, 4.000 píxeles de ancho y exactamente la altura de la pantalla (el mismo tamaño que el del scroller):

```text
....................................................................................................
....................................................................................................
.....................................................................................oo......oo.....
.........o.................o.....................................oo.................RRRR....RRRR....
........RRR...............RRR.................RRRR..RR.oo.......RRRR................................
........................................oo...==============...............................^.........
...ooo........^..oo...........^..o...========##############.........^...^..oo....===================
======================..=============######################...=================..###################
######################~~###################################~~~#################~~###################
```

`.` es vacío, `=` hierba, `#` tierra, `R` roca, `^` pinchos, `o` una moneda, `~` agua: siete tipos, numerados del 0 al 6 en ese orden (`enum Tile`).

| Formato | Cómo se guarda | Palabras de ROM (este mapa) | Consultar un tile | Bueno para |
|---|---|---|---|---|
| **Filas de cadenas** | `const char* const rows[ 9 ] = { "....", ... }` | 918 (900 caracteres, 9 terminadores, 9 punteros) | `rows[ r ][ c ]` es un carácter; se convierte en número buscándolo entre los 7 caracteres de tile | legibilidad: ves el nivel en el código fuente; edición a mano |
| **Palabras planas** | una palabra por tile, fila a fila, en un archivo incluido con `embedded` | 900 | `flat[ r * W + c ]`: una multiplicación, una suma, una carga | un nivel generado por una herramienta; el más sencillo de indexar; conjuntos de tiles grandes (sin el límite de 8 tipos) |
| **Columnas empaquetadas** | una palabra por columna, **3 bits por tile** (la fila de arriba en los bits más bajos): 9 filas x 3 bits = 27 bits | 100 | `( packed[ c ] >> 3 * r ) & 7` | conjuntos de tiles pequeños (hasta 8 tipos) en una máquina donde una palabra tiene 32 bits; 9 veces más pequeño que el mapa plano |
| **Tramos por columna** | cada columna como una lista de pares (tile, cuántos), con un índice de dónde empieza cada columna | 821 (360 tramos x 2, y 101 índices) | saltar tramos enteros hasta que la fila caiga dentro de uno | mapas con zonas largas y uniformes |

Dos cosas que sacar de la tabla. Primero, **una palabra tiene 32 bits y un tile necesita 3**: en una máquina sin bytes, la forma de ser compacto es empaquetar *varios tiles en una palabra* con desplazamientos y máscaras, como hace el formato empaquetado (diez filas de 3 bits caben en 30 bits). Eso es la novena parte del formato plano, y no es más complicado que un array. Segundo, **la codificación por tramos (RLE) no compensa aquí**: este mapa está lleno de suelo y cielo, lo que parece el mejor caso, y aun así los tramos suman 821 palabras frente a 900, porque cada columna son unos pocos tramos cortos y el formato necesita un índice. RLE compensa en mapas mucho más grandes con zonas uniformes amplias (un mapa de 400 x 100 casi todo cielo), o cuando el mapa se guarda como *filas* de tramos largos; para un side-scroller de 100 columnas, no.

Tampoco le des demasiada importancia a los tamaños. El juego entero ocupa unas 3.000 palabras de ROM, y 900 palabras de mapa son un tercio; el mapa empaquetado deja el juego en 2.200. Un mapa es una decisión de diseño antes que una decisión de tamaño: las cadenas son el formato en el que el nivel es *visible*, y para un juego de 100 columnas eso vale 800 palabras.

### Convertir un mapa al compilar

[`maptool.py`](examples/ch13-data/maptool.py) es un pequeño script que solo usa la biblioteca estándar y convierte el mapa a los cuatro formatos. Lee o bien el mapa de texto (`level.txt`; el tile de un carácter es su posición en `".=#R^o~"`) o bien un **CSV de números de tile**, una fila por línea, que es lo que exporta un editor de mapas como Tiled (para un `.tmx` no hace falta ningún script: [`#tilemap`](#un-mapa-desde-un-editor-de-mapas-tilemap)):

```sh
$ python3 maptool.py assets/level.txt
assets/level.txt: 100 columns x 9 rows = 900 tiles
  flat words (level.bin, embedded) :  900 words
  rows as strings                  :  918 words  (900 characters + 9 terminators + 9 pointers)
  packed, one word per column      :  100 words
  runs per column                  :  821 words  (360 runs x 2 + 101 indexes)
```

Escribe `level.bin` (para `embedded`), `level.csv` y tres cabeceras de C: `level_rows.h`, `level_packed.h` y `level_rle.h`. El archivo plano se genera con `struct.pack( "<i", tile )`, la palabra de 32 bits en little-endian que lee `embedded`. Si le das el CSV que él mismo escribió, produce un `level.bin` idéntico byte a byte. En un proyecto real los archivos generados son un paso de la compilación: pon `python3 maptool.py assets/level.txt` en el Makefile con `assets/level.txt` como dependencia de las cabeceras (el `Make.sh` generado no sabe nada de esto: ejecuta la herramienta antes de `v32cc`, igual que en todos los ejemplos se ejecuta `make_assets.py` antes de compilar).

Hacer la conversión con el *compilador* es justo para lo que sirve `#embed`: deja el mapa de texto como está y deja que `#embed` lo lea, como hace `embed.c`. El precio es que el array tiene un salto de línea por fila y un *carácter* por tile, así que cada consulta pasa por una conversión de carácter a tile, y el archivo es más grande (909 palabras frente a 900, y frente a las 100 del mapa empaquetado). Para un prototipo es lo más rápido que funciona; cuando el formato del mapa se estabilice, conviértelo.

### Una función delante de todos

El juego no debe conocer el formato. [`maps.h`](examples/ch13-data/maps.h) guarda el mapa de una de cuatro formas, elegida con `-D MAP_FORMAT=0` a `3`, y exporta una única función:

```c
// el tile de una columna y una fila. Fuera del mapa, a izquierda y derecha hay roca (una pared) y por
// arriba y por abajo está vacío (aire), así que quien llama nunca tiene que comprobar los bordes.
int tile_at( int col, int row )
{
    if( col < 0 || col >= MAP_W )
        return TILE_ROCK;
    if( row < 0 || row >= MAP_H )
        return TILE_EMPTY;

#if MAP_FORMAT == FORMAT_ROWS
    return tile_from_char( level_rows[ row ][ col ] );
#elif MAP_FORMAT == FORMAT_FLAT
    return level_flat[ row * MAP_W + col ];
#elif MAP_FORMAT == FORMAT_PACKED
    return ( level_packed[ col ] >> ( 3 * row ) ) & 7;
#elif MAP_FORMAT == FORMAT_RLE
    int i = level_rle_start[ col ];             // el primer tramo de la columna
    while( row >= level_rle[ i + 1 ] )          // saltar tramos enteros hasta que la fila caiga dentro de uno
    {
        row -= level_rle[ i + 1 ];
        i += 2;
    }
    return level_rle[ i ];
#endif
}
```

Hacer que los bordes formen parte de la función es una pequeña decisión de diseño que elimina toda una clase de errores: el código que mueve al jugador nunca escribe `if( col < 0 ...`, porque la izquierda y la derecha del mapa son paredes. (La tabla empaquetada se genera como `const unsigned`, y es a propósito: para un `int` con signo, el `>>` de v32cc es un desplazamiento *aritmético*, que la CPU no tiene, y el compilador emite 7 instrucciones de tratamiento del signo alrededor del `shl`; para un `unsigned` es `imul R1, -1` y `shl R0, R1`, un desplazamiento a la izquierda con una cuenta negada. Los dos son correctos para un valor de 27 bits; el de `unsigned` es más corto.)

### Atributos de tiles y colisiones

Lo que un tile *hace* es una segunda tabla, indexada por el número de tile, una palabra por tipo, con un bit por propiedad:

```c
enum TileFlag
{
    TF_SOLID  = 1,                          // detiene al jugador
    TF_HAZARD = 2,                          // devuelve al jugador al inicio
    TF_PICKUP = 4                           // se recoge al tocarlo y entonces desaparece
};

const int tile_flags[ TILE_KINDS ] =
{
    [ TILE_EMPTY  ] = 0,
    [ TILE_GRASS  ] = TF_SOLID,
    [ TILE_DIRT   ] = TF_SOLID,
    [ TILE_ROCK   ] = TF_SOLID,
    [ TILE_SPIKES ] = TF_HAZARD,
    [ TILE_COIN   ] = TF_PICKUP,
    [ TILE_WATER  ] = TF_HAZARD
};
```

Esta tabla es todo lo que significa «qué son los pinchos»: añadir hielo que sea sólido y resbaladizo es un valor nuevo en el enum, una fila nueva y un bit nuevo, sin ningún cambio en el código de colisiones. **La colisión con un mapa es una consulta, no una prueba contra objetos**: para saber qué toca la caja del jugador, divide sus esquinas entre el tamaño del tile y mira los tiles que quedan entre ellas:

```c
// los flags de todos los tiles que toca la caja del jugador, combinados con or; tocar una moneda la recoge
int touched_flags( Game* g, float x, float y, int take_pickups )
{
    int flags = 0;
    int first_col = cell_of( (int)x );
    int last_col  = cell_of( (int)x + PLAYER_W - 1 );
    int first_row = cell_of( (int)y );
    int last_row  = cell_of( (int)y + PLAYER_H - 1 );

    for( int col = first_col; col <= last_col; col++ )
    {
        for( int row = first_row; row <= last_row; row++ )
        {
            int tile = world_tile( g, col, row );
            flags |= tile_flags[ tile ];
            ...
```

Una caja de 24 x 32 sobre tiles de 40 píxeles toca como mucho 2 x 2 tiles, así que una consulta de colisión son como mucho cuatro consultas a la tabla, sea cual sea el tamaño del mapa. (`cell_of` es una división que redondea hacia abajo también con números negativos: `-1 / 40` vale 0 en C, pero el píxel -1 está en la columna -1.) El jugador se mueve un eje cada vez, y cuando un movimiento mete la caja en algo sólido, se la devuelve *contra* el tile: `p->x = cell_of( (int)p->x + PLAYER_W ) * TILE - PLAYER_W` apoya el borde derecho en el borde izquierdo del tile con el que chocó. «Estar en el suelo» no se recuerda; se pregunta: **¿está la caja, un píxel más abajo, dentro de algo sólido?**, en cada fotograma. (Una versión anterior del programa guardaba un flag que se activaba al aterrizar; con una gravedad de 0,5 la caída alterna entre aterrizar y no aterrizar, el flag parpadeaba y se perdía una de cada dos pulsaciones de salto. Se descubrió ejecutándolo.)

### Dibujar solo lo visible

El mapa tiene 100 columnas y la pantalla muestra 16. Dibujar los 900 tiles en cada fotograma gastaría nueve décimas partes de los dibujos en píxeles que están fuera de la pantalla, y cada dibujo cuesta ([capítulo 7](07-graphics.es.md#el-presupuesto-de-píxeles)). Las columnas visibles se deducen de la cámara, la x del mundo en el borde izquierdo de la pantalla:

```c
// dibuja los tiles de las columnas que están en pantalla, y solo esas
void draw_tiles( Game* g )
{
    int first = g->camera / TILE;                           // la columna del borde izquierdo (visible en parte)
    int last  = ( g->camera + screen_width - 1 ) / TILE;    // y la del borde derecho

    select_texture( TEX_TILES );
    for( int col = first; col <= last; col++ )
    {
        for( int row = 0; row < MAP_H; row++ )
        {
            int region = tile_region[ world_tile( g, col, row ) ];

            if( region == R_NONE )                          // aire: nada que dibujar
                continue;
            select_region( region );
            draw_region_at( col * TILE - g->camera, row * TILE );
        }
    }
    g->columns_drawn = last - first + 1;
}
```

16 columnas llenan exactamente 640 píxeles, así que una cámara que no sea múltiplo de 40 muestra **17** (parte de la primera y parte de la última): el programa imprime la cuenta y la captura de abajo dice 17. El aire se salta, y la textura se selecciona una sola vez. La captura es el juego después de que el jugador haya caminado hacia la derecha desde el inicio, saltado dos veces y cogido cinco monedas:

![La pantalla de tilemap.c: el jugador sobre la hierba, un tile de pinchos detrás, un foso con agua delante y el HUD que dice ROWS OF STRINGS, COINS 5, DEATHS 0, COLUMNS DRAWN 17](images/ch13-tilemap.png)

### ROM para el mapa, RAM para lo que cambia

El mapa está en ROM y no puede cambiar, pero una moneda recogida tiene que desaparecer. La respuesta no es copiar el mapa a RAM (900 palabras), sino guardar **solo la diferencia**: `int taken[ MAP_W ]` es una palabra por columna, y el bit *r* de `taken[ c ]` dice que se recogió la moneda de la fila *r* de la columna *c*. `world_tile()` es el único sitio que lo aplica:

```c
// el tile de una columna y una fila tal como lo ve el juego: el del mapa, salvo que una moneda recogida es aire
int world_tile( const Game* g, int col, int row )
{
    int tile = tile_at( col, row );

    if( tile == TILE_COIN && ( g->taken[ col ] >> row ) & 1 )
        return TILE_EMPTY;
    return tile;
}
```

Tanto el dibujo como las colisiones pasan por ella, así que no pueden discrepar. Este es el patrón general para un mundo que es casi todo fijo: **una base de solo lectura en ROM y una pequeña capa superpuesta en RAM**, con una función que las combina. Toda la RAM del juego, el jugador, la cámara, los contadores y la capa superpuesta, son 121 palabras (`--print-kept` dice `V,game,1,121`). Ese mismo patrón es lo que guardaría una *partida guardada* de un juego así: no el mapa, solo la capa superpuesta.

### Los cuatro formatos, en ejecución

Las cuatro compilaciones se ejecutaron con la misma entrada programada (`RIGHT` pulsado desde el fotograma 20, `A` en el 60 y el 100), con `--frame-stats` de v32sim para los ciclos. Las capturas del fotograma 330 de las cuatro compilaciones son **idénticas píxel a píxel** salvo la línea de texto que nombra el formato, lo que demuestra que el juego no distingue los formatos. El coste de las consultas está en los ciclos por fotograma (media de los fotogramas del cartucho 250 a 600, contados como los cuenta `--frame-stats-skip=250`, sobre un presupuesto de 250.000):

| `MAP_FORMAT` | Palabras de ROM del mapa | Palabras de todo el programa (v32as) | Ciclos medios por fotograma |
|---|---|---|---|
| 0, filas de cadenas | 918 (+ 8 por los caracteres de tile) | 2.963 | 20.821 |
| 1, palabras planas (`embedded`) | 900 | 2.991 | 16.041 |
| 2, columnas empaquetadas | 100 | 2.196 | 16.230 |
| 3, tramos por columna | 821 | 2.951 | 19.624 |

Todos los formatos caben de sobra en el fotograma. La clasificación es la que sugiere el código: las consultas plana y empaquetada son un puñado de instrucciones, las cadenas pagan la búsqueda de carácter a tile (hasta siete comparaciones por consulta) y los tramos pagan el recorrido de una columna. En cada fotograma se dibujan unos 150 tiles y se consultan unas cuantas docenas para las colisiones, así que la consulta es el coste principal de la *lógica*; el dibujo, como siempre, es el resto. El formato empaquetado es **tan rápido como el plano y nueve veces más pequeño**, y por eso es el que hay que elegir cuando el conjunto de tiles es pequeño. (Los tamaños son los de los `.vbin` que escribió v32as, en palabras; los ciclos son los ciclos de CPU por fotograma que informa `--frame-stats`.)

## La tarjeta de memoria a fondo

### El hardware

El [capítulo 11](11-tutorial-snake.es.md#qué-es-una-tarjeta-de-memoria) dio lo esencial; aquí están los detalles en los que se apoya el resto de este capítulo.

| | |
|---|---|
| **Tamaño** | 262.144 palabras (256k), 1 MB |
| **Dirección** | `0x30000000` en el mapa de memoria; la página es de lectura y escritura |
| **Presencia** | el puerto `MEM_Connected` dice si hay una tarjeta en la ranura ([el puerto MEMCARD](../asmref.es.md#memcard)); sin tarjeta la página **no es accesible**, y tocarla es un error que detiene la CPU, así que todo acceso va protegido |
| **Acceso** | memoria normal: `mov`, y `movs` para copiar un bloque ([MOVS](../asmref.es.md#movs)). La BIOS no ofrece llamadas para la tarjeta: no hay «sistema de archivos» ni nada que abrir |
| **Persistencia** | la consola vuelca una tarjeta modificada a su archivo al **final de cada fotograma** ([cómo se ejecuta un fotograma](../asmref.es.md#cómo-se-ejecuta-un-fotograma)); un programa no guarda, escribe, y el final del fotograma hace el resto |
| **El archivo** | los 8 bytes `V32-MEMC` y las 262.144 palabras, en little-endian: exactamente 1.048.584 bytes, o el emulador lo rechaza ([el formato del archivo](../asmref.es.md#archivo-de-tarjeta-de-memoria)) |
| **Una convención** | según la regla de la biblioteca estándar, las 20 primeras palabras son la **firma** del juego al que pertenece la tarjeta, y todo a cero significa una tarjeta vacía |

Así que el sistema te da un bloque de palabras que puede faltar y una convención sobre a quién pertenece. Todo lo demás en una tarjeta, la disposición, las versiones, las sumas de comprobación, las ranuras, los archivos, depende del programa, y todo programa que comparta una tarjeta tiene que tratarla con cuidado.

### Dos formas de usar la tarjeta

| | `memcard.h` (estándar) | `<v32card.h>` (la biblioteca de C, `--hosted`) |
|---|---|---|
| **Qué obtienes** | siete funciones sobre palabras en bruto: `card_is_connected`, `card_is_empty`, `card_signature_matches`, `card_read_signature`, `card_write_signature`, `card_read_data( dest, offset, size )`, `card_write_data( source, offset, size )` | `v32_card_use( "SIGNATURE" )`, `v32_card_state`, `v32_card_format`, `v32_card_free_words`, `v32_card_file` (lista los archivos; requiere v32cc `20261218-dev` o posterior), y después `fopen`, `fclose`, `fread`, `fwrite`, `fprintf`, `fgets`, `remove`, `rename`, `stat` sobre **archivos con nombre** |
| **La disposición** | la tuya: desplazamientos, structs, versiones | la de la biblioteca: la firma, un número mágico y una versión de formato, un directorio de 16 entradas (un nombre de hasta 23 caracteres, un inicio y un tamaño) y después cada archivo en un único bloque contiguo; primer hueco que quepa |
| **Compilar con** | nada: cualquier programa | `--hosted`, que enlaza la biblioteca de C ([capítulo 15](15-the-c-library.es.md)) |
| **Qué cuesta** | en las mediciones de este capítulo `slots.c` ocupa 3.468 palabras de ROM y 103 palabras de RAM; las llamadas de `memcard.h` en bruto, solas, 140 palabras de ROM y 21 de RAM | `files.c` ocupa 12.171 palabras de ROM y 2.112 palabras de RAM; la mayor parte es `stdio` y el código de terminal que trae la biblioteca, no el código de la tarjeta |
| **Errores** | compruebas tú cada estado | `fopen` falla y `errno` dice por qué: `ENODEV` (no hay tarjeta), `EACCES` (es de otro juego), `ENOSPC` (no hay espacio) |
| **Versiones, sumas de comprobación, daños** | todo tuyo | **todo sigue siendo tuyo**: la biblioteca guarda lo que escribas |
| **Varias partidas** | ranuras, como abajo | archivos con nombre |
| **Una tarjeta compartida con otro programa** | por la firma | por la firma: `v32_card_use` también escribe una, y una tarjeta con la firma de otro juego nunca se escribe |

La elección es sencilla. Un juego con las cabeceras estándar usa `memcard.h`: son unos cientos de palabras, no necesita biblioteca y deja que la disposición sea exactamente la que el juego quiera. Un programa hospedado (una herramienta de texto, un port, un programa que ya usa `stdio`) usa archivos, porque es lo que espera su código. Las dos disposiciones **no son compatibles**: una tarjeta escrita por una es, para la otra, una tarjeta con una firma que no reconoce o con un directorio sin sentido. Elige una por juego y dale su propia firma.

Las palabras de la propia biblioteca. `v32_card_use` recibe el texto de la firma (solo se guardan y comparan sus 20 primeros caracteres; `NULL` da `"V32 FILES"`) y devuelve el estado de la tarjeta:

| `v32_card_state()` | Significado | Escrituras |
|---|---|---|
| `V32CARD_NONE` (0) | no hay tarjeta en la ranura | `fopen` para escritura falla con `ENODEV` |
| `V32CARD_READY` (1) | la tarjeta de este programa: su firma y su formato coinciden | sí |
| `V32CARD_BLANK` (2) | vacía, o en un formato propio que no es el nuestro | se formatea en la primera escritura |
| `V32CARD_FOREIGN` (3) | datos de otro juego | nunca: `EACCES` |

Son los mismos casos que los cuatro primeros de los seis del capítulo 11; «dañada» y «más nueva» se refieren al *contenido*, que la biblioteca no puede juzgar por ti.

### Diseñar un formato de guardado

La tabla del capítulo 11 ponía una versión, los datos y una suma de comprobación en un struct en una posición fija. Los juegos reales añaden más. Los principios, en el orden en que compensan:

1. **Palabras, no bytes.** El `sizeof` de un struct es su tamaño en la unidad de la tarjeta, así que `card_write_data( &save, offset, sizeof( Save ) )` es correcto sin ninguna aritmética. Un struct no tiene relleno en esta máquina, así que la disposición en la tarjeta es exactamente el orden de los miembros. **El archivo de la tarjeta es lo que un PC ve como bytes**, y el único sitio donde aparece ese hecho es en una herramienta que lea el archivo.
2. **Guarda valores, no direcciones.** Nunca guardes un puntero, un puntero a función o un `enum` cuyos números puedas reordenar: una dirección solo tiene sentido en la compilación que la creó. Guarda índices (el número de nivel, el id del objeto) y reconstruye los punteros al cargar. `float` está bien: el patrón de bits es el mismo en todas las Vircon32.
3. **Una firma dice de quién es la tarjeta**, una **palabra de disposición** dice qué formato de *tarjeta* es, y una **versión** en cada registro dice qué formato de *registro* es. Son tres preguntas y cada una necesita su propia respuesta.
4. **Una longitud y una suma de comprobación en cada registro.** La longitud permite a un lector saltarse o rechazar un registro que no entiende; la suma de comprobación dice que está completo. Las dos son baratas.
5. **Un solo escritor para todo el registro, en una sola llamada.** Construye el registro en RAM y escríbelo con un único `card_write_data`, para que la tarjeta nunca contenga la mitad (el final del fotograma escribe el archivo, así que nada ve la mitad de una llamada).
6. **Al formatear, la firma se escribe la última** y los datos primero, para que una tarjeta que lleva tu firma lleve siempre tu disposición.
7. **Nunca sobrescribas lo que no entiendes.** Una tarjeta con otra firma, una palabra de disposición que no conoces, un registro con una versión más nueva: solo lectura, durante toda la sesión.
8. **Escribe poco.** Una vez por cada evento que el jugador quiera conservar, nunca una vez por fotograma.
9. **Deja espacio.** Los registros de tamaño fijo (64 palabras para 15 de datos) permiten que una versión posterior crezca en el mismo sitio. 262.144 palabras son unos 4.000 registros así; no hace falta apretar.

[`save.h`](examples/ch13-data/save.h) es una pequeña biblioteca que hace todo esto para **tres ranuras**.

### Ranuras que fallan por separado

La partida guardada del capítulo 11 era un único struct: una palabra dañada y se pierde toda la tabla. Un juego con varias ranuras de guardado solo debería perder la que está dañada. La disposición, según el comentario del principio de `save.h`:

```text
0 .. 19     the signature of this game: "V32CC SAVES CH13", one character per word
20          the layout of the card: CARD_LAYOUT (1)
21          how many slots the card holds: SLOT_COUNT (3)
22          how many words a slot takes: SLOT_WORDS (64)
23 .. 31    reserved, zero
32 + 64 n   slot n (0, 1, 2):
    +0          the version of the payload layout (0: the slot is empty)
    +1          the length of the payload in words
    +2          the checksum of words +0, +1 and the payload
    +3 ..       the payload, then zeros up to the end of the slot
```

```mermaid
flowchart LR
    subgraph card ["La tarjeta: 262.144 palabras"]
        direction LR
        sig["0..19<br/>firma"] --> hdr["20..22<br/>disposición, ranuras, tamaño de ranura"] --> res["23..31<br/>reservado"] --> s0["32..95<br/>ranura 0"] --> s1["96..159<br/>ranura 1"] --> s2["160..223<br/>ranura 2"] --> rest["224..<br/>sin usar: cero"]
    end
    subgraph slot ["Una ranura: 64 palabras"]
        direction LR
        v["versión"] --> l["longitud"] --> c["suma de comprobación"] --> p["datos"] --> z["ceros"]
    end
    s1 -.-> slot
```

La cabecera dice tres cosas sobre la *tarjeta*: de quién es (la firma), en qué formato está (disposición 1, con tres ranuras de 64 palabras) y, por tanto, dónde está cada ranura. Una tarjeta que tiene nuestra firma pero una cabecera distinta, por ejemplo 4 ranuras de 128 palabras de una versión posterior, es `CARD_UNKNOWN`: el juego no la toca. El estado de una tarjeta es una sola función, con las preguntas en el orden que nunca toca una palabra a la que no tiene derecho (el orden del [diagrama de flujo del capítulo 11](11-tutorial-snake.es.md#cargar-seis-tarjetas-posibles)):

```c
enum CardState card_open( void )
{
    int header[ 3 ];

    if( !card_is_connected() )
        return CARD_NONE;
    if( card_is_empty() )
        return CARD_BLANK;
    if( !card_signature_matches( &save_signature ) )
        return CARD_FOREIGN;

    card_read_data( header, SIGNATURE_WORDS, 3 );
    if( header[ 0 ] != CARD_LAYOUT || header[ 1 ] != SLOT_COUNT || header[ 2 ] != SLOT_WORDS )
        return CARD_UNKNOWN;
    return CARD_READY;
}
```

Formatear una tarjeta vacía escribe primero las ranuras y la cabecera, y la firma **la última** (regla 6): una tarjeta interrumpida a medias no tiene firma, así que vuelve a estar vacía, nunca es «nuestra con basura». Y también pone a cero la zona de ranuras, porque una tarjeta cuya firma es cero está «vacía» por convención, no necesariamente vacía de verdad.

```c
void card_format( void )
{
    int header[ 3 ] = { CARD_LAYOUT, SLOT_COUNT, SLOT_WORDS };
    int zeros[ SLOT_WORDS ];

    memset( zeros, 0, SLOT_WORDS );
    for( int n = 0; n < SLOT_COUNT; n++ )
        card_write_data( zeros, slot_offset( n ), SLOT_WORDS );
    card_write_data( header, SIGNATURE_WORDS, 3 );
    card_write_signature( &save_signature );
}
```

Cada función de escritura vuelve a llamar a `card_open()` (puede que hayan cambiado la tarjeta desde que se dibujó la lista) y solo formatea una tarjeta que esté en `CARD_BLANK`. Leer una ranura son cinco preguntas, y la respuesta es un estado:

| `SlotStatus` | Qué es la ranura | Qué hace el juego |
|---|---|---|
| `SLOT_EMPTY` | todo a cero | aquí puede ir una partida nueva |
| `SLOT_OK` | la versión actual, la longitud correcta, la suma de comprobación coincide | cargarla |
| `SLOT_UPGRADED` | una versión **más antigua** que está completa: se convirtió en memoria | cargarla; la próxima vez que se guarde se escribe la disposición nueva |
| `SLOT_DAMAGED` | una versión conocida con una longitud o una suma de comprobación incorrectas, o una versión 0 que no está vacía | no fiarse; una partida nueva la sustituye |
| `SLOT_NEWER` | una versión que este juego no conoce (mayor que la suya) | **no leerla, no escribirla, no borrarla** |

```c
    int version = slot[ SLOT_VERSION ];
    int length = slot[ SLOT_LENGTH ];

    if( version > SAVE_VERSION )
        return SLOT_NEWER;                  // de un juego más nuevo: no leerla, no borrarla
    if( version < 1 || length != payload_words[ version ] || SLOT_HEADER + length > SLOT_WORDS )
        return SLOT_DAMAGED;
    if( slot[ SLOT_CHECKSUM ] != slot_checksum( slot ) )
        return SLOT_DAMAGED;
```

El orden importa: el bucle de la suma de comprobación usa `length` como límite, así que la longitud se valida *primero*; si no, una longitud dañada haría que la suma de comprobación leyera más allá de la ranura. La suma de comprobación es la acumulativa `sum * 31 + word` del capítulo 11, sobre la versión, la longitud y los datos, así que también queda cubierta la propia cabecera de la ranura.

### Versiones y migración

Supón que la versión 1 del juego guardaba `SaveV1`, cinco palabras (un nombre, un nivel, un número de monedas), y que la versión 2 quiere estrellas por cada nivel, el tiempo de juego y un ajuste de volumen: `SaveV2`, 15 palabras. Un jugador que tiene una tarjeta de la versión 1 la mete en la versión 2. ¿Qué debería pasar? **Que sus partidas se carguen.** Eso es la migración, y el mecanismo es pequeño:

```c
// versión 1 de una partida guardada: lo que conservaba la primera versión del juego
typedef struct { int name[ NAME_LEN ]; int level; int coins; } SaveV1;

// versión 2: lo mismo, y después las estrellas ganadas en cada nivel, el tiempo de juego y el volumen
typedef struct { int name[ NAME_LEN ]; int level; int coins; int stars[ LEVELS ]; int play_seconds; int volume; } SaveV2;

typedef SaveV2 Save;            // la disposición que usa ahora el juego: todo lo que está fuera de save.h dice Save
#define SAVE_VERSION 2

// cuántas palabras tienen los datos en cada versión de la disposición (el índice 0 no es una versión)
const int payload_words[ SAVE_VERSION + 1 ] = { 0, WORDS_OF( SaveV1 ), WORDS_OF( SaveV2 ) };

// la migración: unos datos de la versión 1 se convierten en un Save de la versión 2. Lo que tenía v1 se
// copia, y lo nuevo recibe un valor por defecto razonable.
void migrate_v1_to_v2( const SaveV1* old, Save* s )
{
    save_defaults( s );                     // campos nuevos: estrellas 0, tiempo de juego 0, volumen 7
    for( int i = 0; i < NAME_LEN; i++ )
        s->name[ i ] = old->name[ i ];
    s->level = old->level;
    s->coins = old->coins;
}
```

Las reglas que hacen que esto funcione, todas en el código de arriba:

- **El juego solo ve la disposición más nueva** (`Save`). `slot_read` convierte los datos antiguos antes de devolverlos, así que ninguna otra función menciona `SaveV1`.
- **El struct antiguo se queda en el código fuente para siempre**, con su tamaño en la tabla, porque puede haber por ahí una tarjeta que lo tenga.
- **Leer nunca escribe.** Una ranura actualizada se convierte en RAM y **se deja en la tarjeta tal como estaba**; solo el siguiente *guardado* escribe la versión 2. Un jugador que carga la partida de la versión 1 en la versión 2 y después vuelve a la versión 1 sigue teniendo una tarjeta que la versión 1 puede leer.
- **Cada migración sube a la versión siguiente**, así que la versión 3 añade `migrate_v2_to_v3` y una partida de la versión 1 se migra dos veces, nunca con una función que conozca tres disposiciones.
- **El escritor siempre escribe la última.** `slot_write` no tiene parámetro de versión.
- **Una versión más nueva se deja en paz** (la primera fila de la tabla de arriba): la versión 1 que se encuentra una partida de la versión 2 no debe ni leerla (la interpretaría mal) ni sobrescribirla.

### El programa

[`slots.c`](examples/ch13-data/slots.c) es una lista de ranuras y un juego muy pequeño sobre `save.h`. A abre la ranura que está bajo el cursor: una ranura vacía empieza una partida nueva (nombre `AAA`, nivel 1) y una guardada continúa; en el juego, A recoge una moneda, B termina el nivel (y registra estrellas), START guarda y vuelve a la lista, Y vuelve sin guardar, y X en la lista vacía una ranura. La línea de cada ranura muestra lo que contiene o por qué no se puede usar, y la línea de arriba es el estado de la tarjeta. Los textos de estado son tablas, indexadas por los enums (`slot_messages[ SLOT_DAMAGED ]`).

Compilado con `-D TEST_HOOKS=1`, dos teclas extra hacen lo que un jugador rara vez hace: **L** escribe la ranura bajo el cursor como lo habría hecho la versión 1 (`slot_write_v1`), y **R** la daña cambiando una palabra de los datos y dejando la suma de comprobación como estaba (`slot_damage`). En la compilación normal no se incluyen, la misma idea que el [gancho de prueba](11-tutorial-snake.es.md#el-gancho-de-prueba) del capítulo 11: los caminos que más importan, la migración y los daños, son los que un jugador casi nunca recorre, y una prueba tiene que recorrerlos a propósito.

**Qué se ejecutó.** Todo lo de abajo se ejecutó con `v32sim -r --fast -M card.memc --input=...`; `-M` conecta el archivo de la tarjeta, y el programa lo vio como la tarjeta. [`cardtool.py`](examples/ch13-data/cardtool.py) creó la tarjeta vacía (`new`) y vuelve a leer el archivo (`dump`) con su propia copia de la suma de comprobación, así que es una comprobación independiente de lo que escribió el juego.

*Primera ejecución, una tarjeta nueva.* `cardtool.py new` escribe una tarjeta llena de ceros. La línea del título dice `NEW CARD: IT IS PREPARED WHEN YOU FIRST SAVE`: una tarjeta vacía. El script abre la ranura 1, recoge tres monedas (A), termina un nivel (B) y guarda (START). `cardtool.py dump` sobre el archivo, después:

```text
$ python3 cardtool.py dump card.memc
signature : V32CC SAVES CH13
header    : layout 1, 3 slots of 64 words
slot 1    : version 2, checksum ok: name AAA level 2 coins 3 stars [1, 0, 0, 0, 0, 0, 0, 0] seconds 1 volume 7
slot 2    : empty
slot 3    : empty
last word that is not zero: 49 (of 262144)
```

El juego formateó la tarjeta en el primer guardado (firma, cabecera) y escribió una ranura, y su suma de comprobación es correcta en Python. *Segunda ejecución, el mismo archivo:* sin ninguna entrada, y la lista muestra la partida que guardó la primera ejecución:

![La lista de ranuras de slots.c en la segunda ejecución: MEMORY CARD READY, SLOT 1 AAA LEVEL 2 COINS 3 SECONDS 1, SAVED, y dos ranuras vacías](images/ch13-slots-reload.png)

*Migración y daños.* Con la compilación de prueba, `DOWN`, `L` (una ranura en el formato antiguo en la ranura 2), `UP`, `R` (dañar la ranura 1). La pantalla y el archivo:

![La lista de ranuras tras las teclas de prueba: ranura 1 DAMAGED: A NEW GAME REPLACES IT; ranura 2 OLD LEVEL 3 COINS 40 SAVED BY AN OLDER VERSION: UPGRADED; ranura 3 EMPTY](images/ch13-slots-states.png)

```text
slot 1    : version 2, CHECKSUM WRONG (stored 0x471F99C3, computed 0xE479DBAB): name AAA level 2 coins 1003 stars [1, 0, 0, 0, 0, 0, 0, 0] seconds 1 volume 7
slot 2    : version 1, checksum ok: name OLD level 3 coins 40
slot 3    : empty
```

La ranura 2 está **en la tarjeta como versión 1** y el juego la muestra actualizada: leer no escribió. Después, abre la ranura 2, recoge una moneda y guarda. `dump` da `slot 2: version 2, checksum ok: name OLD level 3 coins 41 stars [0, 0, 0, 0, 0, 0, 0, 0] seconds 0 volume 7`: migrada, con los campos nuevos en sus valores por defecto, y escrita en la disposición nueva por el guardado. La ranura 1 está dañada y **sigue** dañada hasta que el jugador la abre y guarda encima una partida nueva.

*Más nueva, ajena.* `cardtool.py newer` marca una ranura como versión 3 y `foreign` escribe la firma de otro juego. En las dos ejecuciones el script pulsa A, START y X (abrir, guardar, vaciar), y el archivo de la tarjeta queda después **idéntico byte a byte** al de antes (lo dice `cmp`): el juego se negó a escribir. Con la tarjeta ajena, la pantalla dice lo que ha pasado:

![La lista de ranuras con la tarjeta de otro juego: ANOTHER GAME'S CARD: NOT TOUCHED, GAMES CANNOT BE SAVED, tres ranuras vacías y el mensaje CANNOT EMPTY THAT SLOT](images/ch13-slots-foreign.png)

**Sin archivo de tarjeta** (sin `-M`), la lista dice `NO MEMORY CARD: GAMES CANNOT BE SAVED`; se puede jugar, y no se escribe nada, porque `open_slot` da una partida que no se conserva (`playing = -1`).

### El mismo trabajo con archivos

[`files.c`](examples/ch13-data/files.c) guarda el mismo tipo de perfil (una versión, un nivel, un número de monedas) como **un archivo llamado `profile`** en la tarjeta. Es un programa hospedado: `--hosted` y `#include <v32card.h>`.

```c
int state = v32_card_use( "V32CC FILES CH13" );         // elegir la tarjeta como lugar de los archivos: ANTES del primer fopen

// lee el archivo del perfil: 1 si se cargó uno válido, 0 si no hay ninguno (o no es nuestro)
int profile_load( Profile* profile )
{
    FILE* file = fopen( "profile", "r" );
    Profile loaded;

    if( !file )
        return 0;

    int words = fread( &loaded, sizeof( Profile ), 1, file );       // los tamaños van en palabras: un Profile, 3 palabras
    fclose( file );

    if( words != 1 || loaded.version != PROFILE_VERSION )
        return 0;
    *profile = loaded;
    return 1;
}
```

Todo es igual que con palabras en bruto salvo adónde van los bytes. El guardado es `fopen( "profile", "w" )`, `fwrite`, `fclose`, y **el archivo llega a la tarjeta en el `fclose`** (o en `fflush`, o en `rewind`): un archivo abierto vive en RAM. El espacio se busca con el primer hueco que quepa al escribirlo, así que los archivos pueden crecer y encoger. `errno` dice por qué falló una escritura. El programa muestra el estado (`THIS GAME'S CARD`), el perfil y `v32_card_free_words()`; ejecutado dos veces sobre la misma tarjeta (la primera ejecución: tres pulsaciones de A y START), la pantalla de la segunda ejecución es:

![La pantalla de files.c en la segunda ejecución: THIS GAME'S CARD, LEVEL 1, COINS 3, FREE WORDS ON THE CARD 261703, PROFILE LOADED](images/ch13-files.png)

Las palabras libres, 261.703, son las 262.144 de la tarjeta menos las 438 palabras de firma, cabecera y directorio de la propia biblioteca, menos las 3 del perfil. Ejecuta `cardtool.py dump` sobre esta tarjeta y verá una firma, `V32CC FILES CH13`, y una «cabecera» que para él no tiene sentido (es un directorio, no ranuras): esa es la incompatibilidad de la tabla de arriba, a la vista. Lo que la biblioteca **no** hizo con el perfil es lo esperable: nada comprueba la versión, nada calcula una suma de comprobación, nada lo migra. `profile_load` hace la única comprobación que puede, la versión, y un juego real añadiría las demás, las mismas que `save.h` y por las mismas razones. La API de archivos quita el trabajo de la disposición (desplazamientos, ranuras, formateo); no quita el diseño.

### Sin tarjeta, la tarjeta de otro juego

Dos estados que todo código de tarjeta debe manejar y que casi ninguna prueba cubre. El capítulo 11 tiene la tabla de lo que hace el juego en cada uno; el resumen para un sistema de guardado es:

| Estado | El juego | Porque |
|---|---|---|
| **Sin tarjeta** | se juega; nunca escribe; lo dice | los datos en memoria nunca salieron de una tarjeta, así que escribirlos en una tarjeta que aparezca después podría sustituir una partida real por los valores por defecto |
| **Vacía** | se juega; el primer guardado la formatea | una tarjeta vacía es la invitación del jugador |
| **Ajena** | se juega; nunca escribe; lo dice | son datos de otra persona |
| **Disposición desconocida, registro más nuevo** | lo mismo: nunca escribe | la escribió un juego más nuevo, que puede ser el que el jugador quiera recuperar |
| **Registro dañado** | ofrece una partida nueva encima | es nuestro y no se perjudica a nadie más |

Un juego que **no puede** guardar debería poder jugarse igualmente. El peor sistema de guardado es el que se niega a arrancar.

### Probar sin consola

La tarjeta es un archivo, y eso es lo que permite probarla sin hardware. Lo que dice la propia documentación de v32sim sobre la tarjeta:

- **`-M`, `--memcfile=FILE`** carga un archivo como tarjeta de memoria. Se validan la cabecera `V32-MEMC` y el tamaño.
- **Los cambios llegan al archivo al final de cada fotograma**, como hace el emulador de escritorio, así que si se mata el simulador se pierde como mucho un fotograma de escrituras.
- **`load memc:PATH` y `unload memc`** cambian y quitan la tarjeta en tiempo de ejecución, para probar una tarjeta que se saca o se cambia mientras el juego está en marcha.
- **`x 0x30000000 N`** muestra `N` palabras de la tarjeta en el prompt; `save` y `restore` incluyen la tarjeta en el estado de la máquina; `--frame-stats` cuenta las palabras de la tarjeta que un fotograma leyó y escribió (`memcard_accesses`).
- Una tarjeta con una cabecera **v32dev** válida se trata en v32sim como un buzón de dispositivo; un archivo de tarjeta normal, como estos, no se ve afectado.

Así que una prueba tiene tres pasos: crear la tarjeta (`cardtool.py new`, `v1`, `damage`, `newer`, `foreign`, `layout`), ejecutar el juego con `-M` y entrada programada, y volver a leer el archivo. Los casos de este capítulo son exactamente eso, y una **segunda ejecución sobre el mismo archivo** es la única prueba de verdad de un guardado: un programa que «guarda» y no lo vuelve a cargar no ha demostrado nada. La comprobación más importante es la negativa: que, en una tarjeta en la que el juego no debe escribir, el archivo no cambie (`cmp before after`).

La lógica del formato también se puede probar **en un PC sin ningún simulador**, porque `save.h` es C normal sobre siete funciones. Sustituye `memcard.h` por siete funciones sobre un array de 262.144 ints (y define `WORDS_OF( type )` como `sizeof( type ) / 4` en el PC, donde `sizeof` cuenta bytes), y una prueba de diez líneas puede recorrer todos los estados: sin tarjeta, vacía, correcta, actualizada, dañada, más nueva, ajena, disposición desconocida, y comprobar que el array de la tarjeta no cambia tras cada escritura rechazada. Cuando se escribió este capítulo, `save.h` se probó así con una prueba compilada en el PC sobre todos los estados, y la suma de comprobación de `cardtool.py` se comparó con la de C sobre los archivos que generaba. Es la forma más barata de dejar bien la migración *antes* de que se encuentre con la tarjeta de un jugador.

## Errores comunes

| Error | Lo que ves | Solución |
|---|---|---|
| Una tabla de cadenas declarada `const char* names[]` | ningún error; el array está en RAM, con código de arranque para rellenarlo | `const char* const names[]` ([arriba](#una-tabla-de-punteros-no-está-en-rom-automáticamente)) |
| Una tabla grande inicializada que nunca se escribe, sin `const` | el cartucho crece 4 palabras de código de arranque por entrada, y la RAM, lo que ocupa la tabla | `const` |
| Un archivo `embedded` mayor que el array que declaras | `error: embedded file "lvl.bin" is 6 words, too big for an array of 3 (it would be cut off)` | omite la longitud |
| No se encuentra un archivo `embedded` | `error: cannot open embedded file "nothere.bin" (searched '.', ...)` seguido de todas las carpetas probadas | la ruta es relativa al *archivo fuente que lo declara*, después a `-I` y después a la carpeta actual |
| `#embed` de un archivo binario de palabras | ningún error, pero el array tiene **cuatro elementos por palabra**: cada byte es un elemento, y los valores son bytes | usa `embedded` para palabras |
| `embedded` de un archivo de texto | ningún error, pero se empaquetan cuatro caracteres en cada palabra | usa `#embed` |
| Escribir en un array `embedded` | compila sin aviso; un error de CPU `InvalidMemoryWrite` en tiempo de ejecución | `const embedded`, que convierte la escritura en un error de compilación |
| Enlazar objetos compilados por separado desde otra carpeta | el ensamblador no encuentra el archivo `embedded` | enlaza desde la carpeta en la que compilaste, o usa `--embed-paths=absolute` |
| `file-scope initializer = a function call` para una tabla | `error: not a compile-time constant` | haz que los datos sean constantes, o rellénalos en `main` |
| Construir una tabla de valores de `sin` | funciona, y cuesta ROM para lo que hace una instrucción | llama a `sin()` |
| Empaquetar tiles en un `int` con signo y desplazar a la derecha | funciona; 7 instrucciones de tratamiento del signo por desplazamiento | guarda los datos empaquetados como `unsigned` |
| Poner un tile de un mapa `.tmx` en la primera imagen de la hoja | cada hueco vacío se dibuja como ese tile, o ese tile no se distingue nunca de un hueco vacío | deja vacía la imagen 0; 0 significa las dos cosas |
| Un nombre de capa en `#tilemap` distinto del del mapa, aunque sea en las mayúsculas | `error: #tilemap: ".../level.tmx" has no layer "walls"; it has "Sky", "Walls"` | copia el nombre del mensaje |
| Leer la tarjeta sin `card_is_connected()` | un error de CPU que detiene el programa cuando no hay tarjeta | pregunta antes, siempre |
| Tratar una firma toda a cero como «sin datos» | una tarjeta con datos y la firma a cero está «vacía» por convención: formatéala solo cuando quieras sobrescribirla | comprueba toda la zona de guardado antes de formatear si la tarjeta puede ser un resto anterior |
| Guardar un puntero, un puntero a función o un `enum` que puedas renumerar | la partida carga y se cuelga, o significa otra cosa, en la siguiente compilación | guarda índices y reconstruye los punteros |
| Cambiar `SaveV2` en el sitio al añadir un campo | las tarjetas antiguas se leen como basura (la longitud y la suma de comprobación de las antiguas ya no coinciden, así que se dan por dañadas: el jugador lo pierde todo) | añade `SaveV3`, un número de versión nuevo, una migración, y conserva `SaveV2` |
| Escribir la tarjeta en cada fotograma | una escritura por fotograma en un archivo: un desperdicio, y una ventana para los daños | escribe cuando haya un evento |
| Leer la versión y fiarse de los datos sin la longitud | una longitud dañada hace que el bucle de la suma de comprobación se salga del registro | valida la longitud antes de la suma de comprobación |
| Usar la disposición en bruto de la tarjeta y los archivos de la biblioteca de C en la misma tarjeta | cada uno ve los datos del otro como ajenos o dañados | una sola disposición por juego |
| Probar el guardado solo con una tarjeta que creó el juego | los caminos de migración, daños y tarjeta ajena nunca se ejecutan | crea las tarjetas incómodas (`cardtool.py`) y compara el archivo antes y después |

## Compílalo y ejecútalo

Todos los programas se compilan igual, desde `examples/ch13-data` (con `export PATH` para incluir v32cc, v32as, packrom, png2vircon y v32sim; `Make.sh` se reescribe para cada programa, así que compílalos de uno en uno):

```sh
$ python3 make_assets.py && python3 maptool.py assets/level.txt     # los gráficos y el nivel (los dos están en el repositorio)
$ v32cc tilemap.c -o obj/tilemap.asm --rom-xml obj/tilemap.xml && ./Make.sh
BUILD SUCCESSFUL
$ v32sim -r --fast --max-frames=400 --input='RIGHT@20-200,A@60-62,A@140-142' \
      --screenshot-at=330 --screenshot-file=obj/tilemap-%d.png bin/tilemap.v32 </dev/null
```

`tiled.c` se compila igual; esta ejecución camina a la derecha, salta a una plataforma y toma la captura de arriba:

```sh
$ v32cc tiled.c -o obj/tiled.asm --rom-xml obj/tiled.xml && ./Make.sh
$ v32sim -r --fast --max-frames=400 --input='RIGHT@10-45,A@25-27' \
      --screenshot-at=150 --screenshot-file=obj/tiled-%d.png bin/tiled.v32 </dev/null
```

Los otros formatos: añade `-D MAP_FORMAT=1` (palabras planas), `2` (empaquetado) o `3` (tramos). Los ciclos por fotograma: añade `--frame-stats=obj/fs.csv --frame-stats-skip=250` y lee la línea `cpu.cycles` del informe que imprime v32sim. `where.c`, `embed.c` y `tables.c` se compilan igual y no necesitan entrada (`tables.c` acepta `RIGHT` para cambiar de nivel).

Los programas de la tarjeta:

```sh
$ python3 cardtool.py new card.memc                                  # una tarjeta vacía
$ v32cc -D TEST_HOOKS=1 slots.c -o obj/slots.asm --rom-xml obj/slots.xml && ./Make.sh
$ v32sim -r --fast --max-frames=150 -M card.memc \
      --input='A@10-11,A@20-21,A@30-31,A@40-41,B@50-51,START@60-61' bin/slots.v32 </dev/null    # primera ejecución
$ python3 cardtool.py dump card.memc
$ v32sim -r --fast --max-frames=60 -M card.memc --screenshot-at=10 --screenshot-file=obj/again-%d.png bin/slots.v32 </dev/null   # segunda ejecución
$ python3 cardtool.py v1 card.memc 1                                 # crear una ranura en el formato antiguo; también: damage, newer, foreign, layout
$ v32cc --hosted files.c -o obj/files.asm --rom-xml obj/files.xml && ./Make.sh
```

Los tamaños que se citan en este capítulo son los tamaños de los archivos `.vbin` de v32as divididos entre 4, y `--print-kept` para los datos. Limpia con `rm -rf bin obj Make.sh Make.bat`.

## Referencia rápida

| Quiero | Escribe |
|---|---|
| una tabla en ROM | `const int t[ N ] = { ... };` |
| una tabla de cadenas en ROM | `const char* const t[] = { "a", "b" };` |
| una tabla de structs, por nombre | `const Info t[] = { { .name = "x", .speed = 2.0 }, ... };` |
| un archivo de palabras en ROM | `const embedded int data[] = "path/file.bin";` |
| una capa de un mapa de Tiled | `#tilemap NAME "level.tmx" "Layer"`, o `"layer.vmap" WIDTH HEIGHT`, luego `NAME[ y ][ x ]`, `NAME_WIDTH`, `NAME_HEIGHT` |
| un archivo de bytes, un elemento cada uno | `const char data[] = {` salto de línea `#embed "path/file.txt"` salto de línea `};` |
| solo una parte, con un terminador | `#embed "f" limit( 4 ) suffix( , 0 )` |
| cómo se escribe la ruta de un archivo incrustado | `--embed-paths=auto|absolute|relative|name` |
| la longitud de una tabla | `sizeof( t ) / sizeof( t[ 0 ] )` |
| el tamaño de un struct en la tarjeta | `sizeof( Save )` (palabras) |
| comprobar la tarjeta | `card_is_connected()`, después `card_is_empty()`, después `card_signature_matches( &sig )` |
| un bloque de la tarjeta | `card_read_data( &dest, offset, size )`, `card_write_data( &src, offset, size )` |
| archivos en la tarjeta | `--hosted`, `v32_card_use( "SIG" )` antes del primer `fopen` |
| qué hay en ROM y en RAM | `v32cc x.c -o x.asm --print-kept` |
| un archivo de tarjeta para v32sim | `v32sim -r -M card.memc ...` |

## Ideas para ampliarlo

- **Desplazar un mapa más grande.** Haz el mapa de 400 columnas y léelo en el formato empaquetado; el coste de dibujo no cambia, porque solo se dibujan las columnas visibles. Prueba `--print-kept` con el formato plano a ese tamaño.
- **Una segunda capa de tiles.** Un fondo de tiles lentos que se repiten, dibujado primero, con su propio mapa empaquetado y una cámara que se mueve a la mitad de velocidad.
- **Hielo y cintas transportadoras.** Un cuarto flag, `TF_SLIPPERY`, y una fila en la tabla; cambia `update_player` para que lo lea.
- **Guarda la capa superpuesta.** Pon `taken[ MAP_W ]` (100 palabras) en un `Save`, sube la versión, escribe la migración desde la versión que no la tenía y observa cómo un nivel vuelve con las monedas ya recogidas.
- **Una tercera versión.** Añade un campo a `SaveV2` de la forma correcta: `SaveV3`, `migrate_v2_to_v3`, un `payload_words` más largo y una tarjeta creada con `cardtool.py v1` que se migre dos veces.
- **Una ranura de copia.** Copia una ranura en otra con un `card_read_data` y un `card_write_data` de 64 palabras.
- **Un mapa de editor más grande.** Abre `assets/level.tmx` en un editor de mapas, hazlo de 100 columnas de ancho y dale a `tiled.c` una cámara y el dibujo de las columnas visibles solamente.

---

← [12. Tutorial: un scroller](12-tutorial-scroller.es.md) · [Índice](README.es.md) · [14. Proyectos de varios archivos y bibliotecas](14-multi-file-projects.es.md) →
