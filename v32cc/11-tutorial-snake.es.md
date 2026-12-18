[English](11-tutorial-snake.md) | **Español** | [Français](11-tutorial-snake.fr.md)

# 11. Tutorial: Snake

Snake es un juego distinto de Pong en lo que le importa a un programador: su mundo es una **cuadrícula**, su objeto principal es una **lista que crece y se encoge por los dos extremos**, y plantea qué hace un juego cuando termina. Este capítulo lo construye en cuatro pasos, cada uno un programa completo que se puede compilar, y explica el *porqué* de las decisiones que lo convierten en C puro: un **búfer circular** para la serpiente y una **cuadrícula de ocupación** a su lado, para que un paso cueste lo mismo con una serpiente de tres celdas que con una de trescientas; una **cola de dos giros**, para que un par de pulsaciones rápidas ni se pierda ni sea mortal; un **temporizador de pasos** que mueve la serpiente más despacio que los fotogramas; una **máquina de estados** con una fase de muerte; y, al final, la parte que Pong no tenía: una **tabla de récords guardada en la tarjeta de memoria**, con una firma, una versión y una suma de comprobación, que sobrevive de una ejecución de la consola a la siguiente.

No es una adaptación de las versiones en [ensamblador](../v32as/12-tutorial-snake.es.md), [Lua](../v32lua/11-tutorial-snake.es.md) o [C++](../v32cxx/14-tutorial-snake.es.md). Es el Snake que sugiere el C puro: structs, arrays de tamaño fijo, funciones que operan sobre ellos, tablas y un `switch`.

Necesitas como mínimo el [capítulo 6](06-game-loop-and-timing.es.md) y una compilación que funcione ([capítulo 4](04-the-build-pipeline.es.md)). Las piezas se usan como las usó el [capítulo 10](10-tutorial-pong.es.md) y no se vuelven a explicar: las regiones y el dibujo del [capítulo 7](07-graphics.es.md), el `Pad` del [capítulo 8](08-input.es.md), el gestor de sonido del [capítulo 9](09-sound.es.md). El juego terminado es [`examples/snake/snake.c`](examples/snake/snake.c), con su código de tarjeta de memoria en [`scores.h`](examples/snake/scores.h); los pasos son [`snake1.c`](examples/snake/snake1.c), [`snake2.c`](examples/snake/snake2.c) y [`snake3.c`](examples/snake/snake3.c), y cada listado de abajo está recortado de esos archivos.

## Contenido

- [Cómo leer este capítulo](#cómo-leer-este-capítulo)
- [El diseño](#el-diseño)
  - [Un mundo de celdas](#un-mundo-de-celdas)
  - [Una serpiente es una cola: el búfer circular](#una-serpiente-es-una-cola-el-búfer-circular)
  - [Una cuadrícula de ocupación a su lado](#una-cuadrícula-de-ocupación-a-su-lado)
- [Paso 1: moverse y girar](#paso-1-moverse-y-girar)
  - [Los recursos](#los-recursos)
  - [Las direcciones son números con los que se puede calcular](#las-direcciones-son-números-con-los-que-se-puede-calcular)
  - [El anillo en código](#el-anillo-en-código)
  - [Girar con una cola de dos giros](#girar-con-una-cola-de-dos-giros)
  - [El temporizador de pasos](#el-temporizador-de-pasos)
  - [Dibujarla](#dibujarla)
- [Paso 2: comida, crecimiento, puntuación y velocidad](#paso-2-comida-crecimiento-puntuación-y-velocidad)
  - [Chocar contigo misma](#chocar-contigo-misma)
  - [Dónde va la comida](#dónde-va-la-comida)
  - [Crecimiento, puntuación y velocidad](#crecimiento-puntuación-y-velocidad)
- [Paso 3: el juego completo, una máquina de estados y un ordenador contra el que jugar](#paso-3-el-juego-completo-una-máquina-de-estados-y-un-ordenador-contra-el-que-jugar)
  - [El struct Game](#el-struct-game)
  - [Una máquina de estados con una fase de muerte](#una-máquina-de-estados-con-una-fase-de-muerte)
  - [Las reglas de la serpiente, en un solo sitio](#las-reglas-de-la-serpiente-en-un-solo-sitio)
  - [Un ordenador contra el que jugar](#un-ordenador-contra-el-que-jugar)
  - [Dibujar a partir del estado](#dibujar-a-partir-del-estado)
  - [Sonido](#sonido)
- [Paso 4: la tarjeta de memoria](#paso-4-la-tarjeta-de-memoria)
  - [Qué es una tarjeta de memoria](#qué-es-una-tarjeta-de-memoria)
  - [Palabras, no bytes](#palabras-no-bytes)
  - [La firma, y por qué un juego escribe una](#la-firma-y-por-qué-un-juego-escribe-una)
  - [Qué se guarda](#qué-se-guarda)
  - [La suma de comprobación](#la-suma-de-comprobación)
  - [Cargar: seis tarjetas posibles](#cargar-seis-tarjetas-posibles)
  - [Guardar](#guardar)
  - [La tabla en memoria](#la-tabla-en-memoria)
  - [La introducción del nombre](#la-introducción-del-nombre)
  - [Comprobar la tarjeta: dos ejecuciones](#comprobar-la-tarjeta-dos-ejecuciones)
  - [El gancho de prueba](#el-gancho-de-prueba)
- [¿De verdad se puede jugar? Una ejecución con guion](#de-verdad-se-puede-jugar-una-ejecución-con-guion)
- [Lo que cuesta](#lo-que-cuesta)
- [Compílalo y ejecútalo](#compílalo-y-ejecútalo)
- [Ideas para ampliarlo](#ideas-para-ampliarlo)

## Cómo leer este capítulo

Todo está en [`examples/snake/`](examples/snake/README.es.md) y, como con Pong, la carpeta es autónoma: `pad.h` y `sfx.h` se han *copiado* en ella, cada uno con un comentario que indica de dónde viene.

| Archivo | Qué es |
|---|---|
| `snake1.c` | paso 1: la cuadrícula, la serpiente como búfer circular, el giro con una cola de giros, un temporizador de pasos |
| `snake2.c` | paso 2: el paso 1 más la cuadrícula de ocupación, la comida, el crecimiento, la puntuación y la velocidad |
| `snake3.c` | paso 3: el juego completo como un único struct `Game` con estados, sonido y un jugador controlado por el ordenador; sin tarjeta de memoria |
| `snake.c` | paso 4, el juego terminado: el paso 3 más la tabla de récords, la introducción del nombre y la tarjeta de memoria |
| `scores.h` | la tabla y el código de la tarjeta de memoria: firma, `SaveData`, suma de comprobación, `card_load`, `card_save` |
| `art.h` | la indicación de textura, la tabla de regiones, `put()`, `put_rotated()`, `fill_rect()` y funciones auxiliares de texto |
| `pad.h`, `sfx.h`, `sounds.h` | la instantánea del mando (del [capítulo 8](08-input.es.md)), el gestor de sonido (del [capítulo 9](09-sound.es.md)) y las cuatro indicaciones de sonido |
| `make_assets.py` | escribe `assets/snake.png` y los cuatro archivos WAV (incluidos en el repositorio junto con él) |
| `cardtool.py` | examina el interior de un archivo de tarjeta de memoria y fabrica las tarjetas problemáticas con las que el juego debe saber lidiar |
| `*.script` | los scripts de `v32shot` que produjeron las capturas de pantalla y comprobaron el juego |

Los pasos son acumulativos, y un listado es código *nuevo o modificado*. Compila y ejecuta cualquiera de ellos así:

```sh
$ cd examples/snake
$ v32cc snake2.c -o obj/snake2.asm --rom-xml obj/snake2.xml && ./Make.sh
$ ls bin
snake2.v32  snake2Opt.v32
```

`Make.sh` se reescribe para cada programa que compilas, así que compila y ejecuta los pasos de uno en uno (el [capítulo 10](10-tutorial-pong.es.md#cómo-leer-este-capítulo) explica por qué). Dos `#define` del juego terminado se pueden cambiar en la línea de órdenes en lugar de en el código fuente, y el capítulo lo aprovecha: `-D WRAP_WALLS=1` (el tablero da la vuelta) y `-D DEMO_SAVES=1` (un gancho de prueba, [más abajo](#el-gancho-de-prueba)).

## El diseño

| Cosa | Tipo | Qué contiene o qué hace |
|---|---|---|
| `Cell` | struct | una posición en el tablero: columna y fila |
| `Snake` | struct | el **búfer circular** de celdas, la **cuadrícula de ocupación**, la dirección, la cola de giros, el crecimiento pendiente |
| `Game` | struct | todo lo demás: el estado, la serpiente, la comida, el mando, la puntuación, el temporizador, la tabla de récords |
| `snake_step`, `snake_turn`, `snake_can_enter` | funciones sobre `Snake` | las reglas del movimiento; nunca dibujan |
| `food_place`, `step_frames` | funciones | dónde va la siguiente manzana, lo rápida que es la serpiente |
| `game_update`, `game_draw` | funciones sobre `Game` | un fotograma de lógica, un fotograma de imagen, como en Pong |
| `change_state` | función | el único lugar donde se entra en un estado |
| `Card`, `card_load`, `card_save` | struct y funciones en `scores.h` | la tabla y su vida en la tarjeta de memoria |
| `dir_dx`, `dir_dy`, `menu_labels`, `effects`, `region_table` | tablas `const` | lo que de otro modo sería una serie de sentencias casi idénticas |

### Un mundo de celdas

El mundo es una cuadrícula de celdas, y el juego vive en **coordenadas de celda**: la serpiente, la comida y cada colisión son columnas y filas. Los píxeles solo aparecen en el código de dibujo, en dos pequeñas funciones que convierten una celda en el píxel de su centro. Esta es la primera decisión y elimina toda una clase de problemas: no existe «¿se solapa la cabeza con la manzana tres píxeles?», solo «¿son las dos celdas la misma celda?».

```c
#define CELL          20                    // una celda es de 20 x 20 píxeles
#define GRID_W        32                    // 32 celdas de ancho: 640 píxeles
#define GRID_H        17                    // 17 celdas de alto: 340 píxeles, bajo una franja de 20 píxeles para el texto
#define BOARD_X       0                     // dónde empieza la celda (0, 0) en la pantalla
#define BOARD_Y       20
#define MAX_LEN       ( GRID_W * GRID_H )   // lo más larga que puede llegar a ser una serpiente: llena el tablero
```

32 celdas de 20 píxeles dan exactamente los 640 píxeles de ancho de la pantalla; 17 filas dan 340 de sus 360 píxeles, y los 20 restantes son una línea de texto, la franja sobre el tablero (`BOARD_Y`) donde la fuente de la BIOS pone la puntuación. (18 filas ocuparían la pantalla entera y no dejarían sitio para el HUD. Los números son todos `#define`, así que un tablero distinto es un cambio en un solo sitio, y en el tamaño de los sprites). `MAX_LEN` es el número de celdas, y es **lo más larga que puede llegar a ser una serpiente**: 544. Ese número dimensiona los arrays de abajo, y significa que nada en este juego necesita nunca `malloc` ni puede quedarse sin espacio.

### Una serpiente es una cola: el búfer circular

¿Qué *hace* la serpiente, como datos? En cada paso **gana una celda en la cabeza** y, salvo que esté creciendo, **pierde una en la cola**. Eso es una cola: las cosas entran por un extremo y salen por el otro. La estructura obvia en C es un array de celdas con la cola en el índice 0 y la cabeza en `length - 1`, y el paso obvio es desplazarlo todo una posición:

```c
// la forma obvia: cada paso mueve todas las celdas
for( int i = 0; i < length - 1; i++ )
    cells[ i ] = cells[ i + 1 ];
cells[ length - 1 ] = next;
```

Eso es un bucle de `length` copias en cada paso. Funciona, y el coste crece con la serpiente: cuanto más larga eres, más trabaja el juego, sin motivo, porque *del cuerpo de la serpiente no cambió nada salvo sus dos extremos*. Un **búfer circular** hace que el coste sea el mismo para cualquier longitud. Las celdas se quedan donde se escriben, y **lo que se mueve son los índices**:

```text
MAX_LEN = 8, length = 5, head = 1.   The snake's i-th cell, counted from the tail (i = 0 is the tail):
                                     index = ( head - length + 1 + i ) mod MAX_LEN

 index    0    1    2    3    4    5    6    7
        +----+----+----+----+----+----+----+----+
        | c3 | c4 |    |    |    | c0 | c1 | c2 |      c0 = tail, c4 = head
        +----+----+----+----+----+----+----+----+
              ^ head                ^ tail  ( 1 - 5 + 1 + 0 = -3, mod 8 = 5 )
```

Un paso son entonces dos asignaciones: `head` avanza una posición (pasando del último índice al 0) y la nueva celda se escribe ahí. La cola **no necesita ningún trabajo**: la antigua celda de la cola simplemente deja de ser una de las `length` celdas que terminan en la cabeza. Una serpiente que crece hace una cosa más, `length++`, y la cola se queda dentro de la ventana. El array tiene un tamaño fijo de `MAX_LEN` celdas, la memoria se reserva una sola vez (es un campo del struct), y el `%` es todo lo que hay del «anillo».

| | desplazar un array | búfer circular |
|---|---|---|
| un paso cuesta | `length` copias | una escritura, un incremento |
| crecer | un elemento más al final | `length++` |
| la celda número i desde la cola | `cells[ i ]` | `cells[ ( head - length + 1 + i ) % MAX_LEN ]` |
| la memoria | `MAX_LEN` celdas | `MAX_LEN` celdas |

El precio es la penúltima fila: encontrar la celda i-ésima requiere una expresión en lugar de un subíndice, y por eso va envuelta en una función (`snake_cell`) y por eso el código que recorre la serpiente entera recorre en su lugar un índice (el código de dibujo, [más abajo](#lo-que-cuesta)). `head` y `length` son el único estado: el índice de la cola se *deriva* (`head - length + 1`), porque guardarlo también sería un tercer número que podría no coincidir con los otros dos.

(La misma estructura, una cabeza, una cola y un array que da la vuelta, es la **FIFO** de todo búfer serie, búfer de audio y cola de entrada que te vas a encontrar. La cola de giros de abajo es una diminuta).

### Una cuadrícula de ocupación a su lado

El anillo es perfecto para *dibujar* la serpiente (se recorre de la cola a la cabeza) y malo para una pregunta que el juego hace en cada paso: **¿esta celda forma parte de la serpiente?** Responderla desde el anillo significa recorrer hasta 544 celdas. La respuesta es barata si se le da la vuelta a la pregunta: mantener un segundo array, indexado por *celda* y no por orden a lo largo de la serpiente, que diga para cada celda si la serpiente está en ella:

```c
int occupied[ GRID_H ][ GRID_W ];     // 1 donde hay una celda de la serpiente
```

Mover la serpiente hace entonces dos cosas más: `occupied[ head ] = 1` para la celda en la que entra y `occupied[ tail ] = 0` para la celda que deja, y la pregunta «¿puede ir ahí la cabeza?» es **una lectura de array**, para cualquier longitud. Las dos estructuras son dos vistas de la misma serpiente y tienen que cambiarse a la vez, y por eso viven en el mismo struct `Snake` y solo `snake_init` y `snake_step` escriben en ellas. La cuadrícula también responde a la pregunta que necesita la comida, «¿qué celdas están libres?», [en el paso 2](#dónde-va-la-comida).

(Un array 2D en C es un array de arrays, `occupied[ y ][ x ]` con la fila primero; en memoria son 544 palabras consecutivas, fila tras fila, ya que una palabra es también un `int`: [capítulo 5](05-c-on-vircon32.es.md#structs-y-arrays)).

## Paso 1: moverse y girar

El primer programa tiene una serpiente y una cruceta y nada más: ni comida, ni puntuación, ni forma de morir. Deja resueltos el **anillo**, las **direcciones**, la **cola de giros** y el **temporizador de pasos**, y el botón A hace crecer la serpiente una celda para que puedas ver funcionar el anillo antes de que haya comida con la que crecer. Una pared simplemente hace que la serpiente vuelva a empezar.

### Los recursos

El juego tiene una sola textura, `assets/snake.png`, de 128 x 64 píxeles, pintada por [`make_assets.py`](examples/snake/make_assets.py) e incluida en el repositorio junto con él, como en el [capítulo 7](07-graphics.es.md#las-indicaciones-y-los-recursos-generados). Casi toda es **blanca**, así que el color de multiplicación la tiñe: un sprite de cabeza, uno de cuerpo y uno de cola forman una serpiente que puede ser de cualquier color, y el color puede cambiar a lo largo de su cuerpo. La manzana es la excepción: está dibujada con sus propios colores y se muestra con un color de multiplicación blanco, que la deja tal como se pintó.

| Qué | Dónde en la textura | Tamaño |
|---|---|---|
| cabeza, mirando a la derecha, con ojos oscuros | (0, 0) | 20 x 20 |
| segmento del cuerpo, un cuadrado redondeado | (24, 0) | 20 x 20 |
| cola: ancha a la izquierda, en punta a la derecha | (48, 0) | 20 x 20 |
| comida: una manzana roja con una hoja | (72, 0) | 20 x 20 |
| un píxel blanco, estirado para formar rectángulos | (96, 0) | 1 x 1 |
| la cabeza de una serpiente muerta, con los ojos en cruz | (0, 24) | 20 x 20 |

Cada sprite es **una celda de la cuadrícula** y tiene su **punto de anclaje en el centro**, lo que da las dos reglas de dibujo del juego: un sprite se coloca en el píxel del *centro* de su celda, y un sprite se *gira* alrededor de ese mismo punto. La cabeza y la cola se dibujan una vez, mirando a la derecha, y se rotan: no hay sprite de cabeza hacia arriba, hacia abajo ni hacia la izquierda, ni una tabla que elija entre ellos. La tabla de regiones es la del `art.h` de Pong, con estas filas:

```c
// cada sprite es una celda de 20 x 20 de la cuadrícula con su anclaje en el centro, así que un sprite se coloca
// por el centro de su celda y se gira alrededor de ese centro
const RegionDef region_table[ REGION_COUNT ] =
{
    [ R_HEAD  ] = {  0,  0, 19, 19,  10, 10 },      // mirando a la derecha: ángulo 0
    [ R_BODY  ] = { 24,  0, 43, 19,  34, 10 },
    [ R_TAIL  ] = { 48,  0, 67, 19,  58, 10 },      // su punta está a la derecha: el ángulo 0 apunta la punta a la derecha
    [ R_FOOD  ] = { 72,  0, 91, 19,  82, 10 },
    [ R_PIXEL ] = { 96,  0, 96,  0,  96,  0 },      // un píxel blanco, para estirarlo en rectángulos
    [ R_DEAD  ] = {  0, 24, 19, 43,  10, 34 },      // la cabeza de una serpiente que ha muerto
};
```

y la función auxiliar de dibujo que añade la rotación al `put()` de Pong:

```c
// lo mismo, girado `angle` radianes (en sentido horario) alrededor del anclaje
void put_rotated( int region, int x, int y, float angle, int color )
{
    select_texture( TEX_SNAKE );
    select_region( region );
    set_multiply_color( color );
    set_drawing_angle( angle );
    draw_region_rotated_at( x, y );
    set_drawing_angle( 0 );
}
```

`set_drawing_angle` se mantiene hasta que se cambia, así que la función auxiliar lo devuelve a 0: un `draw_region_at` posterior ignora el ángulo de todos modos ([capítulo 7](07-graphics.es.md#zoom-rotación-y-volteo)), pero un dibujo *rotado* posterior hecho por otro código no lo haría. El ángulo está en radianes y crece en sentido horario, así que las cuatro direcciones son 0, 90, 180 y 270 grados, que es la siguiente decisión.

### Las direcciones son números con los que se puede calcular

```c
// las cuatro direcciones, en sentido horario desde "derecha", para que +1 gire a la derecha, +2 invierta y el ángulo sea dir * 90 grados
enum Dir { DIR_RIGHT, DIR_DOWN, DIR_LEFT, DIR_UP };

const int dir_dx[ 4 ] = { 1, 0, -1, 0 };
const int dir_dy[ 4 ] = { 0, 1, 0, -1 };
```

Las cuatro direcciones se numeran **en sentido horario empezando por «derecha»**, y la numeración se elige para que la aritmética signifique algo:

| Expresión | Significado | Se usa para |
|---|---|---|
| `dir + 1` (mod 4) | girar a la derecha | el jugador controlado por el ordenador ([paso 3](#un-ordenador-contra-el-que-jugar)) |
| `dir + 2` (mod 4) | dar media vuelta: la **opuesta** | rechazar una inversión |
| `dir + 3` (mod 4) | girar a la izquierda | el jugador controlado por el ordenador |
| `dir * pi / 2` | el ángulo, en sentido horario, en radianes | dibujar la cabeza |
| `dir_dx[ dir ]`, `dir_dy[ dir ]` | el paso en celdas | moverse |

Dos pequeñas tablas `const` contienen los pasos: `dir_dx` es `{ 1, 0, -1, 0 }` y `dir_dy` es `{ 0, 1, 0, -1 }`, así que «derecha» es (+1, 0), «abajo» es (0, +1) (la y crece hacia abajo), y así sucesivamente. Están en ROM ([capítulo 5](05-c-on-vircon32.es.md#const-la-rom-y-dónde-viven-los-datos)); la alternativa, un `switch` en el código de movimiento que diga `case DIR_RIGHT: x++; break;` cuatro veces, es la serie de sentencias casi idénticas que sustituye una tabla.

### El anillo en código

```c
// una posición en el tablero, en celdas
typedef struct
{
    int x, y;
} Cell;
```

```c
// la serpiente: un búfer circular de celdas, la dirección en la que va, los giros en espera y el crecimiento pendiente
typedef struct
{
    Cell cells[ MAX_LEN ];      // el anillo: las celdas viven aquí, y solo se mueven los índices
    int  head;                  // índice en `cells` de la cabeza
    int  length;                // cuántas celdas del anillo son la serpiente: la cabeza y las length - 1 anteriores
    int  dir;                   // la dirección del último paso
    int  queue[ QUEUE_LEN ];    // giros que esperan a los próximos pasos, el más antiguo primero
    int  queued;                // cuántos están esperando
    int  grow;                  // celdas que a la serpiente aún le quedan por crecer: no pierde la cola en un paso
} Snake;
```

`Snake` tiene el anillo (`cells`, `head`, `length`), la dirección del último paso, una cola de giros en espera y el contador `grow`: el **crecimiento pendiente**. Una serpiente que come no crece una celda de golpe; se le *dice* que crezca, y el crecimiento se va pagando a razón de una celda por paso, en los pasos siguientes (el código del paso muestra cómo). Las dos funciones auxiliares que leen el anillo:

```c
// el índice en el anillo de la celda i-ésima de la serpiente, contando desde la cola: 0 es la cola, length - 1 la cabeza
int snake_index( const Snake* s, int i )
{
    return ( s->head - s->length + 1 + i + MAX_LEN ) % MAX_LEN;
}
```

```c
// la celda i-ésima de la serpiente, contando desde la cola
Cell snake_cell( const Snake* s, int i )
{
    return s->cells[ snake_index( s, i ) ];
}
```

`snake_index` es la fórmula del diagrama. El `+ MAX_LEN` de dentro no es decoración: el `%` de C aplicado a un número negativo da un resultado negativo, y `head - length + 1 + i` es negativo siempre que la cola ha dado la vuelta al final del array. Sumar `MAX_LEN` primero mantiene la suma positiva.

```c
// pone una serpiente de tres celdas en el centro del tablero, yendo hacia la derecha
void snake_init( Snake* s )
{
    s->length = 3;
    s->head = 2;
    for( int i = 0; i < 3; i++ )
    {
        s->cells[ i ].x = GRID_W / 2 - 2 + i;
        s->cells[ i ].y = GRID_H / 2;
    }
    s->dir = DIR_RIGHT;
    s->queued = 0;
    s->grow = 0;
}
```

y el paso, el corazón del juego:

```c
// mueve la serpiente una celda. Devuelve 0 si chocó con la pared (y entonces no se mueve).
int snake_step( Snake* s )
{
    // el giro en espera más antiguo pasa a ser la dirección
    if( s->queued > 0 )
    {
        s->dir = s->queue[ 0 ];
        s->queue[ 0 ] = s->queue[ 1 ];
        s->queued--;
    }

    Cell next = cell_ahead( s->cells[ s->head ], s->dir );
    if( !cell_inside( next ) )
        return 0;

    // la cabeza avanza una posición en el anillo; la cola no necesita trabajo: la celda que deja simplemente
    // ya no es una de las `length` celdas que terminan en la cabeza
    s->head = ( s->head + 1 ) % MAX_LEN;
    s->cells[ s->head ] = next;

    if( s->grow > 0 )
    {
        s->grow--;
        s->length++;                                // ... salvo que la serpiente esté creciendo: entonces la conserva
    }
    return 1;
}
```

Léelo en orden. El **giro en espera más antiguo pasa a ser la dirección** (sobre la cola, más a continuación). La celda de delante la calcula `cell_ahead`, y `cell_inside` es una prueba de cuatro comparaciones: una pared es simplemente el borde de la cuadrícula, y `-1` o `GRID_W` están fuera. El paso devuelve 0 y *no se mueve* si fuera a chocar con la pared. Luego vienen las dos líneas del anillo: `head` avanza una posición, dando la vuelta con `%`, y la nueva celda se escribe ahí. Por último, el crecimiento: una serpiente con `grow > 0` **conserva su cola** en este paso, haciendo la ventana una celda más larga (`length++`), y paga una unidad de su deuda. Una serpiente sin crecimiento pendiente simplemente mantiene `length`, y la ventana se desliza una posición: la cola se ha movido sin copiar nada.

La regla de las paredes es un `#define`:

```c
// la celda a un paso de `from` en una dirección, dando la vuelta al tablero si el juego da la vuelta
Cell cell_ahead( Cell from, int dir )
{
    Cell c = { from.x + dir_dx[ dir ], from.y + dir_dy[ dir ] };
#if WRAP_WALLS
    c.x = ( c.x + GRID_W ) % GRID_W;
    c.y = ( c.y + GRID_H ) % GRID_H;
#endif
    return c;
}
```

Con `WRAP_WALLS` a 1, la celda que hay delante de la última columna es la primera, `cell_inside` siempre es verdadero y la serpiente solo puede morir chocando consigo misma. Con 0, una pared mata. La elección la hace el preprocesador, no un `if` en tiempo de ejecución: las dos versiones son la misma función compacta, y no se compila nada de la otra. (`-D WRAP_WALLS=1` en la línea de órdenes de `v32cc` la activa sin editar el archivo).

### Girar con una cola de dos giros

Un paso ocurre cada pocos fotogramas, pero el pulgar del jugador actúa en cada fotograma. Lo primero que tiene que resolver un programa de Snake es qué es un giro *en el tiempo entre dos pasos*, y las respuestas obvias son todas incorrectas de una forma que notas al minuto de jugar:

| Diseño | Qué sale mal |
|---|---|
| **Fijar la dirección al pulsar**, rechazando una inversión de la dirección actual | Yendo a la derecha, pulsa UP y luego LEFT dentro del mismo paso: UP está bien, y luego LEFT no es una inversión *de UP*. La dirección ahora es izquierda, pero la serpiente se movió por última vez a la derecha: el siguiente paso pone la cabeza sobre su propio cuello. Un par de pulsaciones perfectamente normal te mata. |
| **Un solo giro pendiente**, gana la última pulsación | Las mismas dos pulsaciones: LEFT sobrescribe UP, y luego se rechaza por ser una inversión. El cambio de sentido que hizo el jugador se pierde en silencio, y la serpiente sigue adelante. |
| **Poner los giros en cola**, comparando cada uno con el *anterior en la cola* | UP entra en la cola (no es lo opuesto a derecha); LEFT se compara con UP, no con el rumbo de la serpiente, así que también se acepta.  |

La tercera es lo que hace el juego. (En la secuencia de abajo, UP es *lo opuesto al rumbo de la serpiente*, y aun así se acepta: para cuando se ejecute, la serpiente irá hacia la izquierda). Es pequeño:

```c
// pide un giro. Se compara con la dirección que tendrá la serpiente cuando llegue a él, que es el
// último giro en cola si lo hay: así dos pulsaciones rápidas hacen dos giros, y "izquierda" y luego "derecha"
// yendo a la derecha no pueden invertir la serpiente sobre sí misma.
void snake_turn( Snake* s, int dir )
{
    int last = s->queued > 0 ? s->queue[ s->queued - 1 ] : s->dir;

    if( dir == last || dir == dir_opposite( last ) )
        return;                                     // sin cambio, o una inversión: ambos se ignoran

    if( s->queued < QUEUE_LEN )
        s->queue[ s->queued++ ] = dir;
}
```

La dirección con la que hay que comparar un giro nuevo es **la dirección que tendrá la serpiente cuando llegue a él**: el último giro en cola si lo hay, y si no, la dirección actual. Un giro igual a esa dirección es *sin cambio* (una segunda pulsación del mismo botón) y un giro opuesto a ella es una *inversión*; los dos se descartan. La cola tiene longitud dos: `QUEUE_LEN` vale 2.

¿Por qué dos, y no uno o cinco? Uno es el diseño de «gana la última pulsación»: pierde los pares rápidos. Dos cubre lo que hace una mano: un cambio de sentido son dos pulsaciones, y nada en Snake necesita tres dentro de un mismo paso, que a la velocidad máxima de este juego son cinco fotogramas, una doceava parte de segundo. Una cola *más larga* es peor que una corta, en el sentido contrario: hace que la serpiente vaya con **retraso** respecto al pulgar. Pulsa cinco giros presa del pánico y la serpiente seguirá haciéndolos durante un segundo después de que hayas soltado. La cola existe para retener un momento muy breve de entrada, no para almacenarla.

```mermaid
sequenceDiagram
    participant P as jugador
    participant Q as cola (2)
    participant S as serpiente
    Note over S: va hacia DOWN, un paso cada 10 fotogramas
    P->>Q: fotograma 330: LEFT
    Note over Q: no es lo opuesto a DOWN: en cola [LEFT]
    P->>Q: fotograma 331: UP
    Note over Q: se compara con LEFT, no con DOWN: en cola [LEFT, UP]
    S->>Q: siguiente paso: toma LEFT
    S->>Q: el paso siguiente: toma UP
    Note over S: fue a la izquierda, luego arriba
    P->>Q: fotograma 360: DOWN
    Note over Q: la serpiente va hacia UP: DOWN es una inversión, rechazada
```

### El temporizador de pasos

```c
    if( --timer <= 0 )
    {
        timer = STEP_FRAMES;
        if( !snake_step( &snake ) )
            snake_init( &snake );                   // contra la pared: volver a empezar
    }
```

`update()` se ejecuta en cada fotograma, lee el mando, pone giros en cola y hace una cuenta atrás con un temporizador; la serpiente da un paso cuando llega a 0. **La tasa de fotogramas y la velocidad del juego son números separados.** La tasa de fotogramas es 60 y no la puedes cambiar; la velocidad de la serpiente es «una celda cada `timer` fotogramas», y 10 fotogramas son seis celdas por segundo. El temporizador es una *variable* de cuenta atrás (no una diferencia del contador de fotogramas), así que una pausa, que simplemente deja de llamar a este código, también lo detiene ([capítulo 6](06-game-loop-and-timing.es.md#fotogramas-no-segundos)). Otras dos consecuencias: la entrada se lee en cada fotograma, a 60 Hz, y por eso `snake_turn` pone en cola y no mueve; y **la velocidad es un número entero de fotogramas**, así que el juego solo puede ir un número entero de fotogramas por paso más rápido o más lento, a partir del siguiente paso: la tabla de velocidades del [paso 2](#crecimiento-puntuación-y-velocidad) es una tabla de fotogramas.

### Dibujarla

```c
// la serpiente, de la cola a la cabeza, cada celda un poco más clara que la anterior
void draw_snake( const Snake* s )
{
    for( int i = 0; i < s->length; i++ )
    {
        Cell c = snake_cell( s, i );
        int  color = color_mix( COLOR_TAIL, COLOR_HEAD, (float)i / s->length );
        int  x = cell_center_x( c );
        int  y = cell_center_y( c );

        if( i == s->length - 1 )
            put_rotated( R_HEAD, x, y, s->dir * HALF_PI, COLOR_HEAD );
        else if( i == 0 )
            put_rotated( R_TAIL, x, y, cell_angle( snake_cell( s, 1 ), c ), color );
        else
            put( R_BODY, x, y, color );
    }
}
```

La serpiente se dibuja de la cola a la cabeza: la celda *i*-ésima se pide por su número, su color es `color_mix` entre el color de la cola y el de la cabeza según *i* / longitud (así el cuerpo se degrada a lo largo de su longitud sin ningún sprite extra), la cabeza es el sprite de cabeza girado `dir * HALF_PI`, y la cola se gira para que apunte **en sentido contrario a la celda que tiene delante** (`cell_angle` es el `atan2` de la diferencia de las columnas y filas de las dos celdas, y tiene en cuenta la vuelta del tablero). El tablero es un rectángulo de borde y un rectángulo oscuro, los dos la región de un píxel estirada ([capítulo 7](07-graphics.es.md#rectángulos)).

![El paso 1 en tres fotogramas: bajando; el giro LEFT hecho, con UP esperando en la cola; el UP hecho, con el DOWN pulsado en el fotograma 360 rechazado](images/ch11-step1.png)

[`snake1.script`](examples/snake/snake1.script) le alimenta el mando: seis pulsaciones de A hacen crecer la serpiente hasta nueve celdas, DOWN la gira, y luego **LEFT en el fotograma 330 y UP en el fotograma 331** llegan en el mismo paso y se ejecutan los dos, en orden. La última línea, DOWN en el fotograma 360, pide una inversión de la serpiente que va hacia arriba y se ignora: la captura del fotograma 420 (no mostrada) es la misma columna, una celda más arriba.

```sh
$ v32shot $V32_BIOS bin/snake1.v32 snake1.script obj/s1 322 346 372
frame 322 -> obj/s1322.ppm
frame 346 -> obj/s1346.ppm
frame 372 -> obj/s1372.ppm
```

## Paso 2: comida, crecimiento, puntuación y velocidad

El paso 2 convierte el juguete en un juego en el que se puede perder. Añade la **cuadrícula de ocupación**, para que la serpiente pueda chocar consigo misma; la **comida**, colocada en una celda libre; el **crecimiento**, que se paga a lo largo de los pasos que siguen a una manzana; la **puntuación** y una **velocidad** que sube con ella. Una pared o el propio cuerpo de la serpiente siguen sin hacer más que reiniciar el juego; los estados llegan en el paso 3.

### Chocar contigo misma

El `Snake` gana la cuadrícula y `snake_step` la comprobación que la usa. El paso ahora dice *cómo* fue, con un pequeño enum, para que quien lo llama pueda distinguir una pared de un mordisco:

```c
// en qué quedó un paso de la serpiente
enum StepResult { STEP_MOVED, STEP_WALL, STEP_SELF };
```

```c
// mueve la serpiente una celda y dice cómo fue. Una pared o su propio cuerpo la detienen donde está.
enum StepResult snake_step( Snake* s )
{
    // el giro en espera más antiguo pasa a ser la dirección
    if( s->queued > 0 )
    {
        s->dir = s->queue[ 0 ];
        s->queue[ 0 ] = s->queue[ 1 ];
        s->queued--;
    }

    Cell next = cell_ahead( s->cells[ s->head ], s->dir );
    if( !cell_inside( next ) )
        return STEP_WALL;

    // el cuerpo estorba salvo que la celda sea la de la cola y la cola esté a punto de salir de ella
    Cell tail = snake_cell( s, 0 );
    int  tail_leaves = s->grow == 0;
    int  is_tail = next.x == tail.x && next.y == tail.y;

    if( s->occupied[ next.y ][ next.x ] && !( tail_leaves && is_tail ) )
        return STEP_SELF;

    // la cola deja ahora su celda, salvo que la serpiente esté creciendo: en el anillo esto no cuesta nada,
    // en la cuadrícula la celda se borra. Esto va primero: si la cabeza está a punto de entrar en esa misma celda,
    // borrarla después borraría la cabeza.
    if( tail_leaves )
        s->occupied[ tail.y ][ tail.x ] = 0;
    else
    {
        s->grow--;
        s->length++;
    }

    // la cabeza avanza una posición en el anillo, y entra en su nueva celda en la cuadrícula
    s->head = ( s->head + 1 ) % MAX_LEN;
    s->cells[ s->head ] = next;
    s->occupied[ next.y ][ next.x ] = 1;
    return STEP_MOVED;
}
```

La nueva celda se comprueba dos veces: contra las paredes, como antes, y contra la cuadrícula. Hay una sutileza, y es el tipo de detalle que separa un Snake que se siente bien de uno que te mata injustamente. **La cabeza puede entrar en la celda que está dejando la cola.** Una serpiente que persigue su propia cola alrededor de un bloque es Snake legal, y la cabeza y la cola están todo el rato en celdas vecinas:

```text
        before                          after one step
     +-------+-------+              +-------+-------+
     | tail  |   2   |              | head  | tail  |
     +-------+-------+     --->     +-------+-------+
     | head  |   3   |              |   4   |   3   |
     +-------+-------+              +-------+-------+
   the head's next cell is the       the head entered the cell the tail
   tail's, which `occupied` says     had just left; the old tail's cell
   is taken                          is free for exactly this step
```

Si la prueba fuera solo `occupied[ next ]`, este movimiento se rechazaría, y el jugador moriría en un sitio donde, según las reglas del juego, había espacio. Así que la celda está bloqueada **salvo que sea la celda de la cola y la cola de verdad esté a punto de dejarla**: `tail_leaves` es `grow == 0`. Una serpiente que está creciendo conserva su cola, y entonces esa misma celda *sí* está bloqueada.

Después, el código mantiene la cuadrícula sincronizada con el anillo, y el **orden** importa: la celda de la cola se borra *primero*, y la nueva celda de la cabeza se marca *después*. Cuando la cabeza entra en la celda que la cola acaba de dejar, son la misma celda, y borrarla después de marcarla eliminaría la cabeza de la cuadrícula: la serpiente podría luego atravesar la celda de su propia cabeza. Es un error que sobrevive a muchas pruebas de juego, porque solo lo alcanza una serpiente que persigue su propia cola: el tipo de error que se le escapa a una prueba de juego corta.

### Dónde va la comida

La manzana va en una **celda libre**, y la cuadrícula de ocupación sabe cuáles son. Hay dos formas de elegir una, y la elección es de las que importan en un programa que tiene que terminar su fotograma:

**Reintentar.** Elige una celda al azar; si está ocupada, vuelve a elegir.

```c
do { x = rand() % GRID_W;  y = rand() % GRID_H; }
while( occupied[ y ][ x ] );
```

Son tres líneas y es uniforme. Su coste es *aleatorio*: con *libres* celdas de 544, el número esperado de intentos es 544 / *libres*, lo cual no es nada para una serpiente corta y un desastre para una larga:

| longitud de la serpiente | celdas libres | intentos esperados |
|---|---|---|
| 3 | 541 | 1.01 |
| 100 | 444 | 1.2 |
| 300 | 244 | 2.2 |
| 500 | 44 | 12 |
| 540 | 4 | 136 |
| 543 | 1 | 544 |
| 544 | 0 | **no termina nunca** |

La media solo se mantiene pequeña mientras hay espacio, y la última fila es un bucle infinito en un programa que tiene que llegar a `end_frame` sesenta veces por segundo: el juego se congelaría justo en el momento en que el jugador llena el tablero, que es el momento en que ha ganado.

**Contar, y luego elegir.** El número de celdas libres se conoce sin mirar: `GRID_W * GRID_H - length`. Elige `n` entre 0 y ese número menos uno, y recorre la cuadrícula hasta la *n*-ésima celda libre:

```c
// pone la comida en una celda libre, elegida de forma uniforme: cuenta las celdas libres, elige al azar
// la n-ésima, y recorre el tablero para encontrarla. Devuelve 0 si no hay celda libre: la serpiente llena el tablero.
int food_place( const Snake* s, Cell* food )
{
    int free_cells = GRID_W * GRID_H - s->length;
    if( free_cells <= 0 )
        return 0;

    int n = rand() % free_cells;
    for( int y = 0; y < GRID_H; y++ )
        for( int x = 0; x < GRID_W; x++ )
            if( !s->occupied[ y ][ x ] )
            {
                if( n == 0 )
                {
                    food->x = x;
                    food->y = y;
                    return 1;
                }
                n--;
            }
    return 0;                                       // no se alcanza: había free_cells celdas libres
}
```

Esto es una cantidad fija de trabajo: una pasada sobre como mucho 544 celdas, sea cual sea la serpiente. También es uniforme: cada celda libre es la *n*-ésima para exactamente un `n`. Y **sabe cuándo no hay espacio**: sin ninguna celda libre devuelve 0, y quien la llama puede decir «has llenado el tablero». Por eso la usa el juego. El precio es pequeño y se puede medir: el fotograma en el que se come una manzana cuesta unos 13 000 ciclos más que sus vecinos ([más abajo](#lo-que-cuesta)), una vez por manzana, lo que es una veinteava parte de un fotograma.

(Una tercera forma mantiene un array de las celdas libres, quitando la que ocupa la serpiente y añadiendo la que deja, O(1) cada una: sin ningún recorrido. Es la respuesta correcta si el tablero fuera lo bastante grande como para que el recorrido importase; consulta las ideas del final).

### Crecimiento, puntuación y velocidad

Una manzana no alarga la serpiente de golpe. Suma `GROW_PER_FOOD` a la deuda `grow` de la serpiente, y cada paso siguiente, que dejaría caer la cola, la conserva en su lugar y resta uno de la deuda: una serpiente que come crece tres celdas durante los tres pasos siguientes, con suavidad, sin ningún caso especial en ningún otro sitio. (`grow` se puede acumular: comer otra vez debiendo todavía dos celdas la deja en cinco).

La serpiente también se vuelve más rápida a medida que come, en fotogramas enteros por paso:

```c
// lo rápido que va la serpiente tras `eaten` manzanas: fotogramas por paso
int step_frames( int eaten )
{
    int frames = STEP_START - eaten / FOODS_PER_LEVEL;
    return frames < STEP_MIN ? STEP_MIN : frames;
}
```

| manzanas comidas | 0-1 | 2-3 | 4-5 | 6-7 | 8-9 | 10-11 | 12-13 | 14 o más |
|---|---|---|---|---|---|---|---|---|
| fotogramas por paso | 12 | 11 | 10 | 9 | 8 | 7 | 6 | 5 |
| pasos por segundo | 5.0 | 5.5 | 6.0 | 6.7 | 7.5 | 8.6 | 10 | 12 |
| nivel mostrado | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 y más |

Es una fórmula y no una tabla porque la forma es «un fotograma más rápido cada dos manzanas, hasta un mínimo», y los dos números (`FOODS_PER_LEVEL`, `STEP_MIN`) tienen nombre. El mínimo tiene una razón del mismo tipo que el límite de la pelota de Pong: a 5 fotogramas por paso la serpiente cruza el tablero de 32 celdas en menos de tres segundos y un pulgar tiene que girar a tiempo, y un paso dura solo 83 milisegundos. Un fotograma es además el cambio más fino que puede ofrecer el temporizador: la velocidad *es* el entero `timer`.

La puntuación es `FOOD_POINTS` (10) más el nivel al que la manzana lleva a la serpiente, de modo que una manzana vale más cuanto más rápido va el juego. La actualización del paso 2 (en `snake2.c`) lo junta todo: poner los giros en cola en cada fotograma; cuando el temporizador se agota, recargarlo con `step_frames( foods )` y dar un paso; con `STEP_WALL` o `STEP_SELF`, llamar a `new_game()`; si no, si la cabeza está sobre la manzana, sumar `GROW_PER_FOOD` a `grow`, contar la manzana, sumar a la puntuación y colocar la siguiente manzana (y si no hay sitio para una, el tablero está lleno: volver a empezar). El paso 3 tiene la misma lógica en un hogar mejor, `update_play`, [más abajo](#una-máquina-de-estados-con-una-fase-de-muerte).
![Paso 2: la cabeza acaba de comerse la manzana de la esquina superior izquierda: la puntuación es 10 y ha aparecido la siguiente manzana; aún faltan las tres celdas que crecerá la serpiente](images/ch11-step2.png)

[`snake2.script`](examples/snake/snake2.script) muestra el resultado. En este paso no se siembra el generador, así que la primera manzana está siempre en el mismo sitio (arriba a la izquierda, la segunda celda libre en orden de lectura), el script lleva la serpiente hasta ella, y la captura es de justo después de comérsela. El HUD vuelve a usar la fuente de la BIOS: `hud_number` une una etiqueta y un número con `strcpy`, `itoa` y `strcat`, como hacía el `hud.h` de los capítulos 6 y 8.

## Paso 3: el juego completo, una máquina de estados y un ordenador contra el que jugar

El paso 3 es el juego de verdad sin la tarjeta: una pantalla de título, juego, pausa, una fase de muerte, un fin de partida, sonido y un jugador controlado por el ordenador. Es también donde el diseño pasa, como en Pong, de «unas cuantas variables globales» a **un único struct `Game`** que recibe cada función.

### El struct Game

```c
// el juego completo
typedef struct
{
    enum State  state;
    enum Ending ending;         // qué terminó la partida
    Snake       snake;
    Cell        food;
    Pad         pad;            // el mando, leído una vez por fotograma
    int         score;
    int         foods;          // manzanas comidas en esta partida
    int         timer;          // fotogramas hasta el siguiente paso; en `dying`, fotogramas que quedan del parpadeo
    int         menu;           // la opción de la pantalla de título: 0 es PLAY, 1 es DEMO
    int         bot;            // 1 mientras dirige el ordenador
} Game;
```

(El [paso 4](#paso-4-la-tarjeta-de-memoria) añade cinco campos más, para los récords). El `Snake` es un campo, con su anillo y su cuadrícula, y también lo es todo lo demás que necesita el fotograma: el `Pad`, la manzana, la puntuación, el temporizador. `timer` tiene dos tareas, una por estado: en `play` cuenta los fotogramas hasta el siguiente paso, y en `dying` cuenta el parpadeo. Un campo que significa cosas distintas en estados distintos solo es seguro porque **en un estado se entra a través de una sola función**, que lo inicializa; aquí es `change_state`.

`Game game;` es una variable global, y aun así todas las funciones reciben un `Game*` (o un `const Game*`, para dibujar), por las mismas razones que en Pong: las funciones se leen como si el juego se les pasara, y el `const` de `game_draw` es la ayuda del compilador para cumplir la promesa de que dibujar no cambia nada.

### Una máquina de estados con una fase de muerte

```mermaid
stateDiagram-v2
    [*] --> TITLE
    TITLE --> PLAY: START o A (PLAY o DEMO)
    PLAY --> PAUSED: START
    PAUSED --> PLAY: START
    PLAY --> DYING: pared o su propio cuerpo
    DYING --> GAME_OVER: termina el parpadeo (PLAY)
    DYING --> TITLE: termina el parpadeo (DEMO)
    PLAY --> GAME_OVER: el tablero está lleno
    GAME_OVER --> TITLE: START o A
```

La máquina de enum y switch del [capítulo 6](06-game-loop-and-timing.es.md#con-un-enum-y-un-switch), con sus dos hábitos: todo cambio pasa por una sola función, y `game_update` es un `switch` con una pequeña función por estado.

```c
// todo cambio de estado pasa por aquí, así que entrar en un estado tiene un solo sitio donde prepararlo
void change_state( Game* g, enum State next )
{
    switch( next )
    {
        case STATE_TITLE:
            break;

        case STATE_PLAY:
            if( g->state != STATE_PAUSED )          // volver de una pausa no es una partida nueva
                game_reset( g );
            break;

        case STATE_PAUSED:
            break;

        case STATE_DYING:
            g->timer = DYING_FRAMES;
            sfx_play( FX_DIE );
            break;

        case STATE_GAME_OVER:
            break;
    }
    g->state = next;
}
```

Todo lo que ocurre **una vez, al entrar** está aquí: una partida nueva cuando empieza el juego (pero *no* cuando se entra en el juego desde una pausa: el `if` pregunta de dónde viene, que sigue estando en `g->state` porque la línea que guarda el nuevo estado va al final), el temporizador del parpadeo y el sonido de muerte cuando la serpiente muere. En Pong el código de entrada reiniciaba más cosas; aquí la mayoría de los estados no necesitan nada, y el `switch` sigue listándolos todos, que es lo que hace visible un estado *olvidado*.

Una partida nueva la prepara `game_reset`, que es también donde se siembra el generador:

```c
// empieza una partida nueva: una serpiente corta, una primera manzana, sin puntuación; el generador se siembra con el
// fotograma en el que empezó el jugador, que nunca es el mismo dos veces
void game_reset( Game* g )
{
    srand( get_frame_counter() + 1 );
    snake_init( &g->snake );
    food_place( &g->snake, &g->food );
    g->score = 0;
    g->foods = 0;
    g->ending = END_NONE;
    g->timer = step_frames( 0 );
}
```

La semilla es el contador de fotogramas en el momento en que empieza el juego, que depende de cuándo pulsó START el jugador: la sincronización del humano es la parte impredecible ([capítulo 6](06-game-loop-and-timing.es.md#números-aleatorios)). Luego la serpiente, la primera manzana y la puntuación a cero; la manzana se coloca *después* de la semilla, así que cambia en cada partida.

```c
// un fotograma del juego: leer el mando y hacer lo que diga el estado actual (no dibuja nada)
void game_update( Game* g )
{
    pad_read( &g->pad, 0 );

    switch( g->state )
    {
        case STATE_TITLE:     update_title( g );     break;
        case STATE_PLAY:      update_play( g );      break;
        case STATE_PAUSED:    update_paused( g );    break;
        case STATE_DYING:     update_dying( g );     break;
        case STATE_GAME_OVER: update_game_over( g ); break;
    }
}
```

Las funciones del título, la pausa y el fin de partida tienen unas pocas líneas. La interesante es la del juego:

```c
void update_play( Game* g )
{
    if( pad_pressed( &g->pad, PAD_START ) )
    {
        change_state( g, STATE_PAUSED );
        return;
    }

    if( !g->bot )
        read_steering( g );

    if( --g->timer > 0 )
        return;                                     // no es un fotograma de paso
    g->timer = step_frames( g->foods );

    if( g->bot )
        snake_turn( &g->snake, bot_choose( g ) );

    enum StepResult result = snake_step( &g->snake );
    if( result != STEP_MOVED )
    {
        g->ending = result == STEP_WALL ? END_WALL : END_SELF;
        change_state( g, STATE_DYING );
    }
    else if( cell_same( snake_head( &g->snake ), g->food ) )
        eat_food( g );
}
```

Léela desde arriba: la **pausa** se comprueba primero; la **dirección** se lee en cada fotograma (y solo si juega un humano), porque los giros se ponen en cola a 60 Hz; la cuenta atrás `--g->timer > 0` retorna en cada fotograma que no es de paso; y luego viene el paso, en este orden: el giro del ordenador si está jugando, el **paso**, y después lo que el paso *significó*. Un resultado distinto de `STEP_MOVED` es una muerte, y `ending` registra de qué tipo para la pantalla de fin de partida. Comer se comprueba *después* de un paso con éxito, comparando la cabeza con la manzana; `snake_head( &g->snake )` es el `cells[ head ]` del anillo.

```c
// la serpiente ha llegado a la manzana: crece, sube la puntuación, hay una manzana nueva
void eat_food( Game* g )
{
    g->snake.grow += GROW_PER_FOOD;
    g->foods++;
    g->score += FOOD_POINTS + level_of( g->foods );
    sfx_play( FX_EAT );

    if( !food_place( &g->snake, &g->food ) )
    {
        g->ending = END_FULL;                       // no hay celda libre para una manzana: el tablero está lleno
        change_state( g, STATE_GAME_OVER );
    }
}
```

`eat_food` hace las cuatro cosas que hace una manzana: la deuda de crecimiento, la puntuación, el sonido y la siguiente manzana; y si no hay sitio para una, el tablero está lleno y la partida está ganada.

La muerte son dos estados porque el jugador tiene que ver *qué ha pasado*. Cuando la serpiente muere se queda **congelada**, y durante 75 fotogramas parpadea entre el rojo y sus propios colores con los ojos en cruz, y suena el sonido de muerte: solo cuando termina el parpadeo pasa el juego a lo siguiente.

![La serpiente tras un mordisco: congelada, con los ojos en cruz, en la mitad roja de su parpadeo](images/ch11-dying.png)

```c
void update_dying( Game* g )
{
    if( --g->timer <= 0 )
        end_of_game( g );
}
```

Una pausa es el mismo truco que en Pong, y más barato: START durante el juego cambia el estado a `paused`, y `update_play` simplemente no se llama, así que el temporizador, la serpiente y la manzana se detienen sin nada que guardar. `draw_overlay` oscurece la imagen con un rectángulo estirado (un negro translúcido, alfa 190) y escribe el título encima.

![En pausa](images/ch11-paused.png)

### Las reglas de la serpiente, en un solo sitio

El paso 3 convierte la comprobación del paso 2 en una función propia, porque el jugador controlado por el ordenador necesita la respuesta a la misma pregunta:

```c
// ¿puede la cabeza entrar en esta celda en el siguiente paso? No a través de una pared, ni dentro del cuerpo: salvo
// en la propia celda de la cola, cuando la cola está a punto de dejarla.
int snake_can_enter( const Snake* s, Cell c )
{
    if( !cell_inside( c ) )
        return 0;
    if( !s->occupied[ c.y ][ c.x ] )
        return 1;
    return s->grow == 0 && cell_same( c, snake_cell( s, 0 ) );
}
```

`snake_can_enter` es «¿puede la cabeza entrar en esta celda en el siguiente paso?», respondida por las paredes, la cuadrícula y la única excepción de la cola. `snake_step` es el del paso 2 con esta llamada donde estaba la prueba en línea (y el mismo orden: la cola se borra primero y la cabeza se marca después); el ordenador la consulta antes de elegir. Las reglas se escriben **una sola vez**, y tanto el jugador como el ordenador las obedecen.

### Un ordenador contra el que jugar

Snake no tiene segundo jugador, pero un **jugador controlado por el ordenador** se gana su sitio: es la demo de la pantalla de título, y es lo que permite a este capítulo *comprobar* que el juego funciona, sin ningún humano ([más abajo](#de-verdad-se-puede-jugar-una-ejecución-con-guion)). No necesita ser listo, solo obedecer las mismas reglas que un humano, y lo hace usando las mismas dos funciones a las que llega un humano: le pide un giro a `snake_turn`, y el juego llama a `snake_step`.

```c
// los giros que considera el ordenador, sumados a la dirección: seguir recto, girar a la derecha, girar a la izquierda
const int bot_turns[ 3 ] = { 0, 1, 3 };
```

```c
// la dirección que elige el ordenador: de seguir recto y girar a uno u otro lado, las que no lo
// matan, y de esas la que termina más cerca de la comida (en celdas, en línea recta, ignorando el cuerpo).
// No mira hacia delante, así que tarde o temprano se encierra: que es lo que quieren la demo y las pruebas.
int bot_choose( const Game* g )
{
    const Snake* s = &g->snake;
    Cell head = snake_head( s );
    int  best = s->dir;
    int  best_distance = 100000;

    for( int i = 0; i < 3; i++ )
    {
        int  dir = ( s->dir + bot_turns[ i ] ) % 4;
        Cell c = cell_ahead( head, dir );

        if( !snake_can_enter( s, c ) )
            continue;

        int distance = abs( c.x - g->food.x ) + abs( c.y - g->food.y );
        if( distance < best_distance )          // `<`, para que en un empate gane seguir recto (que se prueba primero)
        {
            best_distance = distance;
            best = dir;
        }
    }
    return best;
}
```

En cada paso mira las tres direcciones que podría tomar (seguir recto, girar a la derecha, girar a la izquierda: `dir + 0`, `+ 1`, `+ 3`, la aritmética de la [tabla de direcciones](#las-direcciones-son-números-con-los-que-se-puede-calcular)), descarta las que `snake_can_enter` dice que son mortales, y de las demás toma la que termina **más cerca de la manzana**, contando en celdas. El `<` y el orden de la tabla deciden los empates a favor de seguir recto, que es la serpiente menos nerviosa. No tiene memoria ni mira hacia delante, así que tarde o temprano se encierra en una espiral: eso es exactamente lo correcto para una demo, que debe terminar, y para una prueba, que debe encontrar una muerte.

### Dibujar a partir del estado

`game_draw` es una función del `Game` y de nada más:

```c
// la imagen del juego (no cambia nada en él)
void game_draw( const Game* g )
{
    clear_screen( color_black );

    if( g->state == STATE_TITLE )
    {
        draw_title( g );
        return;
    }

    int dying = g->state == STATE_DYING;

    draw_board();
    put( R_FOOD, cell_center_x( g->food ), cell_center_y( g->food ), color_white );
    draw_snake( &g->snake, dying || g->state == STATE_GAME_OVER, dying && ( g->timer / 8 ) % 2 );
    draw_hud( g );

    if( g->state == STATE_PAUSED )
        draw_overlay( "PAUSED", "START TO CONTINUE" );
    else if( g->state == STATE_GAME_OVER )
    {
        draw_overlay( "GAME OVER", ending_text( g->ending ) );

        char line[ 32 ];
        char number[ 16 ];
        strcpy( line, "SCORE " );
        itoa( g->score, number, 10 );
        strcat( line, number );
        text_centered( 230, COLOR_TITLE, line );
        text_centered( 300, COLOR_DIM, "PRESS START" );
    }
}
```

El título y la pantalla de introducción se dibujan desde cero; los demás estados dibujan el tablero, la manzana, la serpiente y el HUD, y luego cada estado añade su superposición: la pausa, el fin de partida. Un estado que parpadea (la serpiente moribunda) lee el número de `timer`: `( g->timer / 8 ) % 2`, el modismo de cuenta atrás y parpadeo del [capítulo 6](06-game-loop-and-timing.es.md#una-cuenta-atrás-y-texto-parpadeante).

![La pantalla de título del juego terminado con una tarjeta nueva: el título, el menú, la tabla por defecto y el estado de la tarjeta](images/ch11-title.png)

El texto es la fuente de la BIOS a través de las funciones auxiliares de `art.h`: `text_at` y `text_centered` fijan el color de multiplicación alrededor de `print_at`, `title_centered` agranda los glifos, y un número se construye con `itoa` y `strcat`. (El texto no es gratis: [lo que cuesta](#lo-que-cuesta)).

### Sonido

Cuatro efectos, generados por el mismo `make_assets.py` (un gorjeo es una onda cuadrada con una envolvente, como en Pong), y reproducidos mediante una copia del `sfx.h` de Pong cuya tabla de efectos es la de Snake:

| Efecto | Sonido | Canal | Suena cuando |
|---|---|---|---|
| `FX_EAT` | dos pitidos ascendentes, 0.13 s | `CH_EAT` | la serpiente come |
| `FX_TURN` | un tic de 30 ms | `CH_TURN` | se pone un giro en cola (y al elegir en un menú, al cambiar una letra) |
| `FX_DIE` | un gruñido descendente, 0.7 s | `CH_EVENT` | la serpiente muere |
| `FX_HISCORE` | un arpegio ascendente, 0.9 s | `CH_EVENT` | se abre la introducción del nombre |

Cada *tipo* de sonido tiene su propio canal, así que comer nunca corta un tic de giro, que es la regla del [capítulo 9](09-sound.es.md#un-canal-para-cada-tipo-de-efecto); la muerte y la fanfarria del récord comparten uno, ya que la segunda solo suena después de que haya terminado la primera. Hay un detalle que merece la línea: el sonido de giro se reproduce cuando `snake_turn` *acepta* un giro, no cuando se pulsa el botón, porque una inversión rechazada (que no hace nada) que aun así hiciera clic sería una mentira:

```c
// lo que el jugador le ha pedido a la cruceta en este fotograma: pone en cola los giros que se pulsaron
void read_steering( Game* g )
{
    if( pad_pressed( &g->pad, PAD_RIGHT ) && snake_turn( &g->snake, DIR_RIGHT ) ) sfx_play( FX_TURN );
    if( pad_pressed( &g->pad, PAD_DOWN )  && snake_turn( &g->snake, DIR_DOWN ) )  sfx_play( FX_TURN );
    if( pad_pressed( &g->pad, PAD_LEFT )  && snake_turn( &g->snake, DIR_LEFT ) )  sfx_play( FX_TURN );
    if( pad_pressed( &g->pad, PAD_UP )    && snake_turn( &g->snake, DIR_UP ) )    sfx_play( FX_TURN );
}
```

`snake_turn` devuelve 1 solo si puso el giro en cola; el `&&` cortocircuita, así que el sonido se reproduce exactamente en ese caso.

## Paso 4: la tarjeta de memoria

El juego terminado tiene lo que no tiene ninguno de los tres primeros pasos: memoria. Las cinco mejores puntuaciones de todos los tiempos se guardan en una tabla, cada una con tres iniciales que el jugador introduce tras la partida, y la tabla se **guarda en la tarjeta de memoria** y se vuelve a cargar la próxima vez que arranca la consola. Este paso es la API de tarjeta de memoria de la biblioteca estándar, usada con un propósito real, y la parte del juego donde más se nota el carácter del C puro en una máquina de palabras: un struct es un bloque de palabras, y tú decides qué hay en él, cómo llamarlo y qué hacer cuando lo que encuentras no es lo que escribiste.

### Qué es una tarjeta de memoria

Una tarjeta de memoria de Vircon32 tiene **256k palabras** (1 MB), un bloque de memoria que la CPU ve en la dirección `0x30000000`, en la página del [mapa de memoria](../asmref.es.md#mapa-de-memoria-de-vircon32) que sigue al cartucho. No hay sistema de archivos ni una API de llamadas a la BIOS: la memoria de la tarjeta se lee y se escribe con los mismos `MOV` y `MOVS` que la RAM, y **una escritura persiste** porque la consola vuelve a escribir la tarjeta en su archivo al final de cada fotograma ([cómo se ejecuta un fotograma](../asmref.es.md#cómo-se-ejecuta-un-fotograma)). *No* está garantizado que la tarjeta esté ahí, y sin ella su página de memoria **no es accesible**: tocarla es un error que detiene la CPU. Así que cada uso va protegido por una llamada que lo pregunta. Lo que da el sistema es el puerto [`MEM_Connected`](../asmref.es.md#memcard) y una **convención**: según la regla de la biblioteca estándar, las primeras 20 palabras de una tarjeta son la **firma** del juego al que pertenece, y todo ceros significa una tarjeta vacía.

`memcard.h`, la cabecera estándar, es esa convención en siete funciones:

| Función | Qué hace |
|---|---|
| `card_is_connected()` | 1 si hay una tarjeta en la ranura (lee el puerto `MEM_Connected`) |
| `card_is_empty()` | 1 si la firma de la tarjeta es todo ceros: una tarjeta nueva |
| `card_signature_matches( &sig )` | 1 si las primeras 20 palabras de la tarjeta son iguales a las 20 palabras de `sig` |
| `card_read_signature( &sig )` | copia la firma de 20 palabras de la tarjeta en `sig` |
| `card_write_signature( &sig )` | copia las 20 palabras de `sig` al principio de la tarjeta |
| `card_read_data( dest, offset, size )` | copia `size` palabras, empezando `offset` palabras dentro de la tarjeta, en `dest` |
| `card_write_data( source, offset, size )` | copia `size` palabras de `source` a la tarjeta, `offset` palabras dentro |

`sig` es un `game_signature`, que la cabecera define como `int[20]`. Todas las funciones son pequeños bloques `asm` en torno a `MOVS` y `CMPS` (una copia de bloque y una comparación de bloque de esa cantidad de palabras: [MOVS](../asmref.es.md#movs), [CMPS](../asmref.es.md#cmps)), y v32cc compila la cabecera sin cambios, como hace con todas las cabeceras estándar. (La biblioteca de C del [capítulo 15](15-the-c-library.es.md) también puede tratar la tarjeta como un **archivo**, que es la otra forma de usarla; el [capítulo 13](13-data-tilemaps-and-saves.es.md) compara las dos. Este capítulo usa las palabras en bruto, porque las palabras en bruto muestran lo que está pasando).

### Palabras, no bytes

Cada número de la API de la tarjeta está en **palabras**: el desplazamiento dentro de la tarjeta, el tamaño de una copia, las 20 de la firma. Y también `sizeof`: en esta máquina, `sizeof( SaveData )` es el número de *palabras* que ocupa el struct ([capítulo 5](05-c-on-vircon32.es.md#la-máquina-de-palabras)), que es exactamente el número que quieren `card_read_data` y `card_write_data`. No se convierte nada, y no se escribe `* sizeof( int )` en ninguna parte: la costumbre de un programador de PC de multiplicar por el tamaño del elemento hay que dejarla en la puerta, porque aquí el tamaño del elemento es 1. La tarjeta en sí tiene 262 144 palabras; como archivo en tu ordenador son 8 bytes de cabecera (`V32-MEMC`) y 4 bytes por palabra, 1 048 584 bytes ([el formato de archivo](../asmref.es.md#archivo-de-tarjeta-de-memoria)), y una palabra de la tarjeta es un entero de 32 bits little-endian en ese archivo. Ese es el único sitio donde aparecen bytes, y es la razón por la que `cardtool.py`, más abajo, tiene que multiplicar por 4.

### La firma, y por qué un juego escribe una

La tarjeta son **palabras en bruto sin dueño**. Un juego que lee su partida guardada de una tarjeta que escribió otro juego obtiene 22 palabras de datos ajenos, y algunas de esas palabras parecerán perfectamente plausibles. De ahí salen dos problemas, y la firma es la respuesta a ambos:

1. **¿De quién es esta tarjeta?** Una primera línea de defensa, antes de confiar en una sola palabra de la partida guardada: ¿la tarjeta es *mía*? Un patrón fijo e improbable de 20 palabras, escrito al principio de la tarjeta por este juego y comprobado al cargar, lo dice. (Una suma de comprobación sobre los datos es una segunda defensa, [más abajo](#la-suma-de-comprobación); una firma dice «mía» antes de empezar a interpretar los datos, y una suma de comprobación dice «intacta» después).
2. **¿Vacía, o de otro?** A un programa que solo comprueba «¿hay datos?» le parecen iguales, y hay que tratarlas de forma *opuesta*. Una tarjeta todo a ceros es una tarjeta vacía y se puede escribir sin preguntar; una tarjeta con otra cosa dentro, que no es nuestra, es **la partida guardada de otro juego**, y nunca debe sobrescribirse en silencio. Sin una firma, el programa no puede distinguirlas.

Así que la partida guardada del juego tiene la firma y los datos que protege, en ese orden, y la firma se escribe **cuando el juego guarda por primera vez**: eso es «formatear» la tarjeta, reclamarla. (El orden de escritura se explica en [Guardar](#guardar)). La firma de este juego es un texto de 16 caracteres, un carácter por palabra, rellenado con ceros:

```c
// la firma de este juego: identifica de quién son los datos de la tarjeta. Cualesquiera 20 palabras, siempre que no sean todo ceros
// (eso significa "vacía") y ningún otro juego las use: aquí, el texto de abajo, un carácter por palabra.
game_signature snake_signature = "V32CC SNAKE CH11";
```

Un literal de cadena inicializa el array de 20 palabras: primero van los caracteres y luego ceros, así que la firma no es todo ceros, y es poco probable que otro juego que siga la convención elija las mismas palabras.

### Qué se guarda

```c
// una línea de la tabla: una puntuación y las iniciales de quien la hizo
typedef struct
{
    int score;
    int name[ NAME_LEN ];       // tres caracteres, uno por palabra: de 'A' a 'Z'
} ScoreEntry;

// lo que se almacena en la tarjeta: una versión, la tabla y una suma de comprobación de todo lo anterior
typedef struct
{
    int        version;
    ScoreEntry scores[ SCORE_COUNT ];
    int        checksum;        // mantenlo el último: se calcula sobre las palabras que tiene delante
} SaveData;
```

La partida guardada es **un struct**: una versión, cinco líneas de la tabla, una suma de comprobación. En total son 22 palabras (un `ScoreEntry` son cuatro: una puntuación y tres iniciales, un carácter por palabra), y su sitio en la tarjeta es fijo:

| Palabras de la tarjeta | Qué | Tamaño |
|---|---|---|
| de 0 a 19 | la firma | 20 |
| 20 | la **versión** del formato | 1 |
| de 21 a 40 | la tabla: cinco líneas de una puntuación y tres iniciales | 20 |
| 41 | la **suma de comprobación** de las palabras 20 a 40 | 1 |
| de 42 a 262 143 | sin usar: todo ceros | 262 102 |

Las iniciales van a un carácter por palabra, porque un carácter *es* una palabra en esta máquina; empaquetar tres en una ahorraría dos palabras de 262 144, lo que no vale ninguna complicación. La **versión** dice qué formato tiene el resto del struct. El día en que una versión posterior del juego quiera un campo más (por ejemplo, un contador de partidas jugadas), escribirá la versión 2, y lo que el juego nuevo encuentre en una tarjeta antigua será una *versión 1* que puede leer y actualizar; lo que el juego antiguo encuentre en una tarjeta nueva será una *versión 2* que no debe malinterpretar ni destruir. Sin el campo no hay forma de saberlo, y entonces la única regla segura es no cambiar nunca el formato. (El código de carga de abajo hace exactamente esto: más antigua de lo que conoce, una partida dañada; más nueva de lo que conoce, no tocarla).

### La suma de comprobación

```c
// una suma de comprobación de las palabras de una partida guardada, todas salvo la propia suma: cambia si cambia cualquier palabra
// (o casi cualquier cambio, que es todo lo que promete una suma de comprobación)
int save_checksum( const SaveData* d )
{
    const int* word = (const int*)d;
    int sum = 0x5A17;

    for( int i = 0; i < sizeof( SaveData ) - 1; i++ )       // sizeof cuenta palabras: la suma de comprobación es la última
        sum = sum * 31 + word[ i ];
    return sum;
}
```

Una suma de comprobación es un número calculado a partir de los datos, guardado junto a ellos y calculado de nuevo cuando se leen: si los dos difieren, los datos no son los que se escribieron. Esta es una multiplicación y suma acumulativa sobre **las palabras del struct salvo la última** (el bucle se ejecuta `sizeof( SaveData ) - 1` veces y el campo de la suma de comprobación es el último miembro, así que no se incluye a sí mismo); cambiar cualquier palabra cambia la suma, y también intercambiar dos (una suma simple no lo notaría). Empieza en un valor distinto de cero, para que un bloque de ceros, lo más habitual cuando se encuentra algo incorrecto, no sume un 0 plausible. **Detecta accidentes**: una escritura truncada o interrumpida, una mala edición del archivo de la tarjeta, otro formato leído como este. No detecta a una persona que edita la tabla y recalcula la suma de comprobación, y no pretende hacerlo: una tabla de récords en una consola de fantasía no necesita ser a prueba de manipulaciones, y esto no es criptografía.

### Cargar: seis tarjetas posibles

Leer la tarjeta no es «leer la tabla». El programa hace cinco preguntas, en un orden que nunca toca una palabra a la que no tiene derecho, y **la respuesta decide lo que hace el juego**:

```mermaid
flowchart TD
    A{"¿card_is_connected()?"} -- no --> N["CARD_NONE<br/>valores por defecto, nunca guardar"]
    A -- sí --> B{"¿card_is_empty()?"}
    B -- sí --> K["CARD_BLANK<br/>valores por defecto, formatear al guardar por primera vez"]
    B -- no --> C{"¿coincide la firma?"}
    C -- no --> F["CARD_FOREIGN<br/>valores por defecto, no tocar nunca la tarjeta"]
    C -- sí --> R["leer el SaveData"]
    R --> V{"¿versión?"}
    V -- "más nueva que la nuestra" --> W["CARD_NEWER<br/>valores por defecto, no tocar nunca la tarjeta"]
    V -- "no es la nuestra o es 0" --> D["CARD_DAMAGED<br/>valores por defecto, sobrescribir al guardar"]
    V -- la nuestra --> S{"¿coincide la suma de comprobación?"}
    S -- no --> D
    S -- sí --> O["CARD_OK<br/>usar la tabla guardada"]
```

```c
// lee la tarjeta en `card`: la tabla guardada si la hay, y si no los valores por defecto, y dice qué
// caso era. Solo se confía en la tabla si la tarjeta es nuestra, la versión es una que conocemos y la suma de comprobación coincide.
enum CardStatus card_load( Card* card )
{
    save_defaults( &card->data );

    if( !card_is_connected() )
        return card->status = CARD_NONE;

    if( card_is_empty() )
        return card->status = CARD_BLANK;

    if( !card_signature_matches( &snake_signature ) )
        return card->status = CARD_FOREIGN;

    SaveData saved;
    card_read_data( &saved, SAVE_OFFSET, sizeof( SaveData ) );

    if( saved.version > SAVE_VERSION )
        return card->status = CARD_NEWER;               // escrita por un juego más nuevo: no leerla, no borrarla

    if( saved.version != SAVE_VERSION || saved.checksum != save_checksum( &saved ) )
        return card->status = CARD_DAMAGED;

    card->data = saved;
    return card->status = CARD_OK;
}
```

| Estado | Qué es la tarjeta | Qué hace el juego | La pantalla de título dice |
|---|---|---|---|
| `CARD_NONE` | no hay tarjeta en la ranura | juega con la tabla por defecto en memoria; **nunca escribe** | NO MEMORY CARD: SCORES WILL NOT BE SAVED |
| `CARD_BLANK` | una tarjeta con la firma todo a ceros | tabla por defecto; el primer guardado formatea la tarjeta | NEW MEMORY CARD: SCORES WILL BE SAVED |
| `CARD_OK` | nuestra firma, una versión que conocemos, una suma de comprobación que coincide | **la tabla guardada** | SCORES LOADED FROM THE MEMORY CARD |
| `CARD_DAMAGED` | nuestra firma, pero la partida guardada falla en la versión o en la suma de comprobación | tabla por defecto; el siguiente guardado **sustituye** a la dañada | CARD DATA DAMAGED: STARTING A NEW TABLE |
| `CARD_FOREIGN` | la firma de otro | tabla por defecto; **nunca escribe**, la tarjeta no es nuestra | CARD IS ANOTHER GAME'S: NOT USED |
| `CARD_NEWER` | nuestra firma, una versión *más nueva* | tabla por defecto; **nunca escribe**: los datos de un juego más nuevo deben sobrevivir a un juego más antiguo | CARD HAS A NEWER SAVE: NOT USED |

![La pantalla de título para seis tarjetas: ningún archivo de tarjeta; una tarjeta nueva vacía; una tarjeta con una tabla guardada; una tarjeta cuya partida guardada falla la suma de comprobación; una tarjeta con una partida más nueva; y la tarjeta de otro juego](images/ch11-card-states.png)

En esa tabla y en el código hay cuatro reglas, y son todo lo que hace falta para «ser un buen ciudadano de un medio compartido»:

- **Todos los caminos dejan al juego con una tabla utilizable.** `save_defaults` se ejecuta *primero*, así que un fallo en cualquier pregunta posterior simplemente retorna: el juego juega entonces con los valores por defecto, y nunca con un struct leído a medias. (La tabla guardada solo se copia al final del todo, en el único caso que supera todas las comprobaciones: `card->data = saved`, una copia de struct).
- **No leer nada antes de preguntar.** La memoria de la tarjeta falla si no hay tarjeta; así que `card_is_connected()` es la primera llamada, y se comprueba antes de que `card_is_empty()` o `card_read_data()` toquen la memoria.
- **No sobrescribir nunca lo que no es tuyo.** `FOREIGN` y `NEWER` son de *solo lectura* para el juego, durante toda la sesión.
- **Una partida dañada es problema del propio juego.** Nuestra firma con una partida en mal estado significa que la escribimos nosotros (o que algo la estropeó) y a nadie más le perjudica sustituirla, así que esa tarjeta se trata como una nueva y se sobrescribe en el siguiente guardado.

El estado se guarda en el `Card`, porque las pantallas de título y de fin de partida lo muestran, y porque **guardar lo vuelve a necesitar**.

### Guardar

```c
// escribe la tabla en la tarjeta. Devuelve 1 si se escribió. Se rechaza cuando la tarjeta no estaba ahí para
// leerla (la tabla en memoria nunca salió de ella, así que podría sustituir a una real) y cuando lo que hay en ella
// no nos corresponde sobrescribirlo; y vuelve a comprobar que la tarjeta sigue ahí y sigue siendo nuestra, ya que puede haber cambiado.
int card_save( Card* card )
{
    if( card->status == CARD_NONE || card->status == CARD_FOREIGN || card->status == CARD_NEWER )
        return 0;

    if( !card_is_connected() )
    {
        card->status = CARD_NONE;
        return 0;
    }

    if( !card_is_empty() && !card_signature_matches( &snake_signature ) )
    {
        card->status = CARD_FOREIGN;                    // se ha puesto otra tarjeta desde la carga
        return 0;
    }

    card->data.version = SAVE_VERSION;
    card->data.checksum = save_checksum( &card->data );

    card_write_data( &card->data, SAVE_OFFSET, sizeof( SaveData ) );
    card_write_signature( &snake_signature );           // después de los datos: una tarjeta con nuestra firma tiene nuestros datos
    card->status = CARD_OK;
    return 1;
}
```

Guardar son de nuevo las preguntas de la carga, en sentido contrario. El primer `if` rechaza los tres casos en los que el juego no debe escribir: **sin tarjeta** (`NONE`: la tabla en memoria *nunca se leyó de una tarjeta*, así que escribirla en una que apareció después podría sustituir una tabla real por los valores por defecto y una puntuación nueva), **ajena** y **más nueva**. Los dos siguientes protegen contra una tarjeta que **ha cambiado** desde la carga (el jugador la sacó, o metió otra): el juego vuelve a preguntar, y registra lo que encuentra en el estado que muestran las pantallas.

Luego viene la escritura, en dos llamadas, **los datos antes que la firma**: `card_write_data` pone las 22 palabras en el desplazamiento 20, y `card_write_signature` escribe las 20 palabras del principio. Las dos son copias de memoria, ocurren dentro de un mismo fotograma, y el archivo de la tarjeta se escribe al final de este, así que el archivo en disco nunca queda a medias. Aun así, el orden es un hábito con una razón: una tarjeta que lleva nuestra firma debe llevar nuestros datos. En una plataforma donde una escritura puede interrumpirse, el orden es lo que hace que el estado interrumpido sea «sin firma, así que una tarjeta vacía» y nunca «una firma sobre basura». La `checksum` y la `version` se rellenan a la salida, en un solo sitio, para que ningún llamador pueda olvidarlas.

El juego guarda **una vez por cada entrada nueva**, cuando el jugador ha terminado de escribir sus iniciales, y nunca en ningún otro momento. La tarjeta no es lugar para una actualización por fotograma: una escritura que solo repite lo que ya hay es un riesgo inútil, y entre dos entradas el jugador no ha conseguido ninguna puntuación que la tabla necesite recordar.

### La tabla en memoria

La tabla en sí no sabe nada de la tarjeta; son tres pequeñas funciones sobre un `SaveData`:

```c
// una tabla con cinco puntuaciones plausibles, para una tarjeta que no tiene ninguna
void save_defaults( SaveData* d )
{
    const char* names = "ACEBOBCATDOTEEL";
    d->version = SAVE_VERSION;
    for( int i = 0; i < SCORE_COUNT; i++ )
    {
        d->scores[ i ].score = ( SCORE_COUNT - i ) * 20;        // 100, 80, 60, 40, 20
        for( int j = 0; j < NAME_LEN; j++ )
            d->scores[ i ].name[ j ] = names[ i * NAME_LEN + j ];
    }
    d->checksum = 0;
}
```

```c
// dónde entraría una puntuación en la tabla: 0 para el primer puesto ... SCORE_COUNT - 1 para el último, o
// SCORE_COUNT si no entra en la tabla. Tiene que superar una entrada, no empatarla: la puntuación más antigua queda por encima.
int scores_rank( const SaveData* d, int score )
{
    for( int i = 0; i < SCORE_COUNT; i++ )
        if( score > d->scores[ i ].score )
            return i;
    return SCORE_COUNT;
}
```

```c
// inserta una puntuación en `rank`: las entradas desde ahí hacia abajo bajan un puesto, y la última se cae.
// (Desplazar es la herramienta adecuada para cinco entradas, una vez por partida; es la equivocada para la serpiente).
void scores_insert( SaveData* d, int rank, int score, const int* name )
{
    for( int i = SCORE_COUNT - 1; i > rank; i-- )
        d->scores[ i ] = d->scores[ i - 1 ];

    d->scores[ rank ].score = score;
    for( int j = 0; j < NAME_LEN; j++ )
        d->scores[ rank ].name[ j ] = name[ j ];
}
```

`save_defaults` es la tabla de una tarjeta que no tiene ninguna: cinco líneas plausibles (ACE, BOB, CAT, DOT y EEL, en orden alfabético, de 100 a 20 puntos), como viene de fábrica una máquina recreativa; una tarjeta que nunca se ha usado muestra una tabla en la que una puntuación real puede entrar tras dos manzanas. `scores_rank` dice dónde iría una puntuación, 0 para el primer puesto, `SCORE_COUNT` (5) para «en ninguno», y una puntuación tiene que **superar** una línea para ocupar su lugar: un empate no desplaza a la puntuación más antigua. `scores_insert` hace sitio **desplazando las líneas de abajo** y descarta la última. Este es el desplazamiento que era incorrecto para la serpiente y es correcto aquí: cinco entradas, una vez por partida, escrito en cuatro líneas y evidentemente correcto. La estructura adecuada es la más sencilla que sea lo bastante rápida, y la tabla no tiene ninguna prisa.

### La introducción del nombre

Una puntuación que entra en la tabla abre un nuevo estado, `entry`, entre la muerte y la pantalla de fin de partida:

```mermaid
stateDiagram-v2
    DYING --> ENTRY: la puntuación entra en la tabla
    DYING --> GAME_OVER: no entra (o jugó la demo)
    ENTRY --> GAME_OVER: START, o A en la tercera letra
```

```c
// a dónde va el juego cuando termina: una puntuación que entra en la tabla pide iniciales; las partidas
// de la demo no cuentan (salvo que una prueba lo pida) y vuelven al título
void end_of_game( Game* g )
{
    if( g->bot && !DEMO_SAVES )
    {
        change_state( g, STATE_TITLE );
        return;
    }

    g->rank = scores_rank( &g->card.data, g->score );
    change_state( g, g->rank < SCORE_COUNT ? STATE_ENTRY : STATE_GAME_OVER );
}
```

La prueba es `scores_rank`: si hay un puesto, el juego pide iniciales, y las partidas de la demo no cuentan (la puntuación de un ordenador no tiene iniciales) salvo que esté definido `DEMO_SAVES`, que es [el gancho de prueba](#el-gancho-de-prueba). La pantalla de introducción es la clásica: tres letras, una subrayada.

![La introducción del nombre: un nuevo récord y tres letras grandes, ZAC, con el cursor bajo la tercera](images/ch11-entry.png)

```c
// UP y DOWN cambian la letra (y se repiten mientras se mantienen), LEFT / RIGHT / A / B se mueven entre las tres,
// A en la última y START terminan
void update_entry( Game* g )
{
    const Pad* p = &g->pad;
    int* letter = &g->name[ g->cursor ];

    g->timer++;                                     // para el parpadeo del cursor

    if( pad_repeat( p, PAD_UP, 20, 6 ) )
    {
        *letter = *letter == 'Z' ? 'A' : *letter + 1;
        sfx_play( FX_TURN );
    }
    if( pad_repeat( p, PAD_DOWN, 20, 6 ) )
    {
        *letter = *letter == 'A' ? 'Z' : *letter - 1;
        sfx_play( FX_TURN );
    }

    if( pad_pressed( p, PAD_RIGHT ) && g->cursor < NAME_LEN - 1 )
        g->cursor++;
    if( ( pad_pressed( p, PAD_LEFT ) || pad_pressed( p, PAD_B ) ) && g->cursor > 0 )
        g->cursor--;

    if( pad_pressed( p, PAD_A ) )
    {
        if( g->cursor < NAME_LEN - 1 )
            g->cursor++;
        else
            finish_entry( g );
    }
    else if( pad_pressed( p, PAD_START ) )
        finish_entry( g );
}
```

UP y DOWN cambian la letra bajo el cursor, dando la vuelta de la Z a la A y al revés, y usan el `pad_repeat` del [capítulo 8](08-input.es.md#autorrepetición-y-un-menú) para que mantener pulsada una dirección recorra el alfabeto (tras 20 fotogramas, y luego cada 6); LEFT, RIGHT, A y B mueven el cursor; A en la última letra y START terminan. El cursor parpadea según `timer`, que el estado `entry` va incrementando. El final son dos llamadas:

```c
// las iniciales están listas: la puntuación entra en la tabla y la tabla va a la tarjeta
void finish_entry( Game* g )
{
    scores_insert( &g->card.data, g->rank, g->score, g->name );
    g->saved = card_save( &g->card );
    change_state( g, STATE_GAME_OVER );
}
```

la nueva línea entra en la tabla, la tabla va a la tarjeta, y `saved` recuerda si funcionó, para que la pantalla de fin de partida pueda decir cuál de las dos cosas pasó: SCORE SAVED TO THE MEMORY CARD, o el estado que explica por qué no.

![La pantalla de fin de partida tras la introducción: la tabla con la nueva línea, ZAC 203, resaltada en dorado, y la confirmación de que se guardó](images/ch11-gameover.png)

### Comprobar la tarjeta: dos ejecuciones

Una partida guardada solo lo es si una *segunda ejecución* la encuentra. Los ejecutores sin interfaz gráfica conectan un archivo de tarjeta: **`v32shot` lo toma de la variable de entorno `V32SHOT_CARD`**, y **`v32orun` acepta `--memc FILE`**; cualquiera de los dos crea un archivo que no existe como una tarjeta vacía y formateada. Sin ellos no hay ninguna tarjeta en la ranura, que es el caso `NONE`. [`save.script`](examples/snake/save.script) juega una partida con el ordenador (la compilación con `DEMO_SAVES`, [más abajo](#el-gancho-de-prueba)) y escribe ZAC cuando se abre la introducción:

```sh
$ v32cc -D DEMO_SAVES=1 snake.c -o obj/snake.asm --rom-xml obj/snake.xml && ./Make.sh
$ V32SHOT_CARD=card.memc v32shot $V32_BIOS bin/snake.v32 save.script obj/A 3140 3220 3260
frame 3140 -> obj/A3140.ppm
frame 3220 -> obj/A3220.ppm
frame 3260 -> obj/A3260.ppm
```

Las dos primeras capturas son las imágenes de arriba. El archivo de la tarjeta ocupa ahora 1 048 584 bytes en disco, y `cardtool.py` muestra lo que el juego escribió en él:

```sh
$ python3 cardtool.py dump card.memc
signature : V32CC SNAKE CH11
version   : 1
line 1    : score  203  initials ZAC
line 2    : score  100  initials ACE
line 3    : score   80  initials BOB
line 4    : score   60  initials CAT
line 5    : score   40  initials DOT
checksum  : 0x866EE95A
the rest  : all zero
```

Ahí están la firma, la versión, la nueva línea arriba del todo con las anteriores desplazadas hacia abajo (EEL se ha caído), la suma de comprobación, y **nada más**: 42 palabras de una tarjeta que tiene 262 144. La **segunda ejecución** es otra compilación del juego (la normal: sin `DEMO_SAVES`) y un script que no pulsa nada, [`reload.script`](examples/snake/reload.script), con el mismo archivo de tarjeta:

```sh
$ v32cc snake.c -o obj/snake.asm --rom-xml obj/snake.xml && ./Make.sh
$ V32SHOT_CARD=card.memc v32shot $V32_BIOS bin/snake.v32 reload.script obj/B 400
frame 400 -> obj/B400.ppm
```

![La pantalla de título de la segunda ejecución: la tabla con ZAC 203 arriba del todo, y SCORES LOADED FROM THE MEMORY CARD](images/ch11-reload.png)

La tabla que se escribió en la primera ejecución está en la pantalla de título de la segunda. (`v32orun` hace el mismo trabajo con `--memc card.memc`, su opción `-p` programa el mando y su opción `-s` registra los sonidos: la muerte de la serpiente del ordenador es el sonido 2 en el fotograma 5 773 y la fanfarria de la introducción, el sonido 3, llega 75 fotogramas después, en el 5 848, así que toda la secuencia se puede seguir sin ninguna imagen).

Las tarjetas problemáticas también las fabrica `cardtool.py`, a partir de la tarjeta de arriba: `foreign` escribe una tarjeta que empieza con la firma de otro juego, `damage` sube en uno la primera puntuación *sin* corregir la suma de comprobación, `newer` cambia la palabra de versión a 2. Cada una, con el mismo script, produce el panel correspondiente de la imagen de seis tarjetas de arriba; y cada una se comprueba frente a la regla que más importa, **lo que el juego le hace a la tarjeta**. Vuelve a compilar la versión con `DEMO_SAVES`, ejecútala hasta la pantalla de introducción con cada tarjeta, pulsa START y compara el archivo de la tarjeta antes y después:

```sh
$ v32cc -D DEMO_SAVES=1 snake.c -o obj/snake.asm --rom-xml obj/snake.xml && ./Make.sh
$ python3 cardtool.py foreign foreign.memc
$ cp foreign.memc before.memc
$ v32orun --bios $V32_BIOS --cart bin/snake.v32 -f 6100 --memc foreign.memc \
      -p "300:Down=1;301:Down=-1;310:Start=1;311:Start=-1;5900:Start=1;5901:Start=-1"
$ cmp foreign.memc before.memc && echo "the other game's card is untouched"
the other game's card is untouched
```

La misma ejecución con la tarjeta `newer` también deja el archivo idéntico. Con la tarjeta `damaged` el archivo *cambia*: la partida dañada del propio juego se sustituye por una válida, con la nueva puntuación y las iniciales AAA (se pulsó START de inmediato), y `dump` muestra la versión 1 y una suma de comprobación que ahora coincide. **Sin ninguna tarjeta** (sin `--memc`) el juego se juega y pide las iniciales, y no se escribe nada, porque no hay dónde escribir.

### El gancho de prueba

`DEMO_SAVES` es un `#define` que por defecto vale 0 y es la **única** diferencia entre las dos compilaciones de arriba: cuando vale 1, las partidas que juega el *ordenador* entran en la tabla como cualquier otra. Nada del juego terminado depende de él. Existe porque una prueba de la tarjeta necesita una partida con una puntuación, y un script no puede jugar a Snake: con él, juega el ordenador, y el script solo tiene que escribir tres letras. Un gancho como este, que no se compila en la versión publicada y se activa desde la línea de órdenes, es la forma honesta más barata de probar un camino que normalmente recorre un humano.

## ¿De verdad se puede jugar? Una ejecución con guion

Un juego que compila no es un juego que se puede jugar, y un juego con una tabla de récords tiene más que demostrar que la mayoría. Las comprobaciones aquí son ejecuciones con entradas programadas, leídas en sus capturas y, mejor aún, en lo que el juego *hizo*.

**La demo es la prueba.** El ordenador juega desde el título (DOWN selecciona DEMO, START empieza) sin ayuda, así que lo que hace pone a prueba el juego entero: el giro, la cola, el temporizador de pasos, comer, crecer, la aceleración, una colisión consigo misma, el parpadeo de la muerte y la vuelta al título. La entrada son dos pulsaciones, y `v32orun` la ejecuta con `-p` e imprime lo que se le ordenó a la SPU (`-s`, como en el [capítulo 9](09-sound.es.md)). Una manzana produce el sonido 0, una opción de menú el sonido 1 y una muerte el sonido 2, así que contar asignaciones es contar eventos:

```sh
$ v32orun --bios $V32_BIOS --cart bin/snake.v32 -f 6000 -s \
      -p "300:Down=1;301:Down=-1;310:Start=1;311:Start=-1" \
    | awk '/ChannelAssignedSound = [0-9]/ { n[$5]++ } END { for( k in n ) print "sound", k, n[k] }'
sound 2 1
sound 1 1
sound 0 36
```

En 6 000 fotogramas el ordenador **se comió 36 manzanas** (sonido 0), hizo la única elección de menú (sonido 1) y **murió una vez** (sonido 2, en el fotograma 5 773, una partida de 5 500 fotogramas: para entonces la serpiente medía unas 110 celdas y se movía a su máxima velocidad). Treinta y seis manzanas son 108 celdas de crecimiento, 14 manzanas son la velocidad máxima, y nada de eso estaba programado salvo el START. La velocidad se ve en las capturas, que son de una segunda ejecución del mismo tipo (los dos ejecutores no entregan el START exactamente en el mismo fotograma, y la semilla del juego sale de ese fotograma, así que sus partidas difieren en los detalles):

![La demo a cierta altura: una serpiente de 9 celdas y una puntuación de 23 en el nivel 2](images/ch11-play.png)

![Más tarde: 45 celdas, nivel 8, una puntuación de 203; el cuerpo se degrada de la cola oscura a la cabeza clara, y la manzana espera arriba](images/ch11-long.png)

La serpiente larga es el caso para el que se construyeron el anillo y la cuadrícula: 45 celdas y un paso cuesta lo mismo que con 3. La ejecución terminó en **YOU ATE YOURSELF** (la captura del fin de partida está arriba, en [la introducción del nombre](#la-introducción-del-nombre)), y la otra muerte tiene un script propio: [`wall.script`](examples/snake/wall.script) pulsa START en el título para una partida humana y luego **nada en absoluto**, así que la serpiente sigue recto hasta la pared:

![El fin de partida tras una pared: una puntuación de 0 no entra en la tabla, así que no hay introducción; se muestran la tabla y el motivo por el que no se guardan las puntuaciones](images/ch11-wall.png)

(Los dos caminos del estado de fin de partida están aquí: este, que no entra en la tabla, y el del récord de arriba, con la introducción). Lo que *no* han hecho las ejecuciones es llenar el tablero: ningún script de aquí llega al camino `END_FULL`, porque el ordenador no mira lo bastante lejos como para llenar 544 celdas. Es la primera de las ideas del final.

> [!TIP]
> Escribe el guion de la prueba *antes* de terminar la funcionalidad. [`snake1.script`](examples/snake/snake1.script) pone a prueba el giro y la cola mucho antes de que haya nada que comer, y sus capturas muestran tanto un par de giros en cola como una inversión rechazada. Un error que un script reproduce siempre de la misma forma es un error que puedes corregir; uno que encuentras jugando quizá no vuelva nunca.

## Lo que cuesta

El [capítulo 6](06-game-loop-and-timing.es.md#medir-desde-fuera-v32orun--b) midió fotogramas con `v32orun -b`; aquí se aplica al juego terminado, a lo largo de la partida del ordenador de la sección anterior. Las cifras son ciclos por fotograma, sobre 250 000:

```sh
$ v32orun --bios $V32_BIOS --cart bin/snake.v32 -f 6000 -b -p "300:Down=1;301:Down=-1;310:Start=1;311:Start=-1" \
    | awk '/^FC/ && ( $2 == 320 || $2 == 5603 || $2 == 5604 )'
FC 320 3316 0
FC 5603 26929 0
FC 5604 13635 0
```

| Estado | Ciclos por fotograma (media) | Del presupuesto | Por qué |
|---|---|---|---|
| título | 9 783 | 3.9% | unos 130 caracteres de texto: un carácter es un dibujo, unos 75 ciclos |
| juego, una serpiente de 3 celdas | 3 360 | 1.3% | el tablero, la manzana, la cabeza, la cola, el HUD (22 caracteres) |
| juego, unas 12 celdas | 4 442 | 1.8% | |
| juego, unas 28 celdas | 6 259 | 2.5% | |
| juego, unas 100 celdas | 14 833 | 5.9% | cada celda del cuerpo es un dibujo, unos 110 ciclos |
| muriendo, unas 110 celdas | 14 096 | 5.6% | la misma imagen, parpadeando |
| introducción del nombre | 5 658 | 2.3% | tres letras grandes y las indicaciones |
| el peor fotograma de la ejecución | 26 929 | 10.8% | un paso en el que se come una manzana: el recorrido de celdas libres, 13 000 ciclos más que su vecino |

Nada se pasa del presupuesto: el ejecutor contó 0 fotogramas excedidos de 6 000, y el peor fotograma es una décima parte del presupuesto. El coste del juego lo domina, como en Pong, el **número de dibujos**, y aquí crece con la serpiente: la lógica de un paso (el anillo, la cuadrícula, la cola, las tres preguntas del ordenador) son unos cientos de ciclos, y el resto es *dibujar cada celda, en cada fotograma*.

Por eso el dibujo necesitó trabajo, y el juego terminado tiene un `draw_snake` distinto del de los pasos 1 a 3 (el del paso 3 solo añade la cabeza muerta y el parpadeo rojo al [del paso 1](#dibujarla)). La versión directa le pide al anillo cada celda por su número, mezcla el color con aritmética de coma flotante y llama a `put()`, que vuelve a seleccionar la textura y la región cada vez. Es claro y cuesta unos **440 ciclos por segmento**: una serpiente de 100 celdas son 48 000 ciclos por fotograma, y un tablero lleno de 544 serían unos 240 000, **el 96% del presupuesto del fotograma** solo para la serpiente: el juego se pasaría del presupuesto justo en el momento en que el jugador estuviera ganando. La versión terminada es la que hay que comparar:

```c
// la serpiente, de la cola a la cabeza, cada celda un poco más clara que la anterior. Una serpiente muerta
// tiene los ojos en cruz y parpadea entre sus colores y el rojo.
//
// El cuerpo es la mayor parte del dibujo (hasta 540 celdas), así que se dibuja de la forma barata: la textura y la región
// se seleccionan una sola vez para todo él, el anillo se recorre con un índice en lugar de pedir cada celda, y el degradado
// es aritmética entera. Solo cambian el color y la posición de un segmento al siguiente.
void draw_snake( const Snake* s, int dead, int red )
{
    int n = s->length;
    int index = snake_index( s, 0 );

    select_texture( TEX_SNAKE );
    select_region( R_BODY );

    for( int i = 0; i < n; i++ )
    {
        if( i > 0 && i < n - 1 )                    // el cuerpo: todo salvo la cola (i = 0) y la cabeza (i = n - 1)
        {
            int color = red ? COLOR_DEAD : make_color_rgb( TAIL_R + ( HEAD_R - TAIL_R ) * i / n,
                                                           TAIL_G + ( HEAD_G - TAIL_G ) * i / n,
                                                           TAIL_B + ( HEAD_B - TAIL_B ) * i / n );
            set_multiply_color( color );
            draw_region_at( BOARD_X + s->cells[ index ].x * CELL + CELL / 2,
                            BOARD_Y + s->cells[ index ].y * CELL + CELL / 2 );
        }
        if( ++index == MAX_LEN )
            index = 0;
    }
    set_multiply_color( color_white );

    // la cola apunta en sentido contrario a la celda que tiene delante, la cabeza hacia donde va la serpiente
    Cell tail = snake_cell( s, 0 );
    Cell head = snake_head( s );
    put_rotated( R_TAIL, cell_center_x( tail ), cell_center_y( tail ), cell_angle( snake_cell( s, 1 ), tail ),
                 red ? COLOR_DEAD : COLOR_TAIL );
    put_rotated( dead ? R_DEAD : R_HEAD, cell_center_x( head ), cell_center_y( head ), s->dir * HALF_PI,
                 red ? COLOR_DEAD : COLOR_HEAD );
}
```

Hace el mismo dibujo por unos **110 ciclos por segmento**, cuatro veces más barato, con tres cambios, cada uno una regla general para un bucle que se ejecuta cientos de veces por fotograma. La textura y la región se **seleccionan una sola vez** antes del bucle, porque el cuerpo es un único sprite y no se dibuja nada más entre medias; el **anillo se recorre con un índice** que se incrementa y da la vuelta, en lugar de recalcularlo para cada celda con un `%` y una llamada a función; y el degradado es **aritmética entera**, `from + ( to - from ) * i / n`, dentro del bucle, en lugar de una función que desempaqueta y vuelve a empaquetar el color con aritmética de coma flotante y conversiones. Solo se fija en el bucle lo que cambia de un segmento al siguiente, el color y la posición. La cabeza y la cola se dibujan después, con `put_rotated()`, porque son dos y van rotadas.

| Ciclos por fotograma | 3 celdas | unas 12 | unas 28 | unas 100 |
|---|---|---|---|---|
| el `draw_snake` del paso 3 | 4 141 | 7 922 | 14 723 | 48 238 |
| el `draw_snake` terminado | 3 360 | 4 442 | 6 259 | 14 833 |

Una serpiente de 544 celdas costaría unos 63 000 ciclos por fotograma: una cuarta parte del presupuesto, y sin pasarse. (El presupuesto de la GPU es el otro límite: las 544 celdas son 217 600 píxeles, una pantalla entera y muy por debajo de las nueve pantallas que permite un fotograma, [capítulo 7](07-graphics.es.md#el-presupuesto-de-píxeles)). La lección es la del [capítulo 6](06-game-loop-and-timing.es.md#el-presupuesto-de-ciclos): **mide, y luego mira el bucle que más se ejecuta.** El [capítulo 18](18-advanced-features.es.md) va más allá, con el optimizador.

El **cartucho** ocupa unos 373 KB: el programa son 29 KB (7 301 palabras), la textura 33 KB y los cuatro sonidos 311 KB, de los cuales la fanfarria de 0.9 segundos y la muerte de 0.7 segundos son 282 KB: los sonidos son donde ahorrar si importa el tamaño ([capítulo 9](09-sound.es.md#lo-que-cuesta-el-sonido-rom)). La RAM son unos pocos miles de palabras: el struct `Game`, con el anillo y la cuadrícula dentro, ocupa unas 1 700.

## Compílalo y ejecútalo

```sh
$ cd examples/snake
$ python3 make_assets.py           # solo para regenerar assets/: están incluidos en el repositorio
$ v32cc snake.c -o obj/snake.asm --rom-xml obj/snake.xml && ./Make.sh
...
Compile the C code
--------------------------

Assemble the ASM code
--------------------------

Convert the textures and sounds
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
```

`obj/snake.xml` es lo que `v32cc` dedujo de las indicaciones de `art.h` y `sounds.h` ([capítulo 4](04-the-build-pipeline.es.md#la-definición-de-la-rom-generada)):

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="snake" version="1.0" />
    <binary path="snake.vbin" />
    <textures>
        <texture path="snake.vtex" />
    </textures>
    <sounds>
        <sound path="eat.vsnd" />
        <sound path="turn.vsnd" />
        <sound path="die.vsnd" />
        <sound path="hiscore.vsnd" />
    </sounds>
</rom-definition>
```

Juega a `bin/snake.v32` en el emulador de Vircon32, con una tarjeta de memoria donde viva la tabla. Controles:

| Dónde | Control | Qué hace |
|---|---|---|
| título | **UP / DOWN** | elegir PLAY o DEMO |
| título | **START** o **A** | empezar |
| juego | **D-PAD** | girar (se recuerdan dos giros) |
| juego, en pausa | **START** | pausar y reanudar |
| introducción del nombre | **UP / DOWN** | cambiar la letra (mantén pulsado para repetir) |
| introducción del nombre | **LEFT / RIGHT**, **A**, **B** | moverse entre las letras; **A** en la tercera termina |
| introducción del nombre | **START** | terminar de inmediato |
| fin de partida | **START** o **A** | volver al título |

Ejecuta un script sin interfaz gráfica y toma capturas (los scripts conectan el mando por sí mismos; los números de fotograma cuentan el logotipo de la BIOS, así que el primer fotograma del cartucho es más o menos el 250):

```sh
$ V32SHOT_CARD=card.memc v32shot $V32_BIOS bin/snake.v32 reload.script obj/B 400
frame 400 -> obj/B400.ppm
```

Los scripts son `snake1.script` y `snake2.script` (para los pasos), `wall.script`, `pause.script`, `save.script` (necesita la compilación con `-D DEMO_SAVES=1`) y `reload.script`. Limpia la carpeta con `rm -rf obj bin Make.sh Make.bat`; lo que queda son los fuentes, `make_assets.py`, `cardtool.py`, los recursos y los scripts.

## Ideas para ampliarlo

- **Un bot que llene el tablero.** El ordenador es codicioso y muere en una espiral. Una serpiente que sigue un **ciclo hamiltoniano** (una ruta cerrada que pasa por todas las celdas, que existe en este tablero de 32 x 17 porque uno de los lados es par) no muere nunca, y llena el tablero: la única forma de llegar a `END_FULL`, que está sin probar, y un buen uso del mismo `snake_turn`.
- **Movimiento suave.** La serpiente salta de celda en celda. Dibuja las celdas de la cabeza, la cola y el cuerpo en una posición interpolada según `timer / step_frames( foods )` entre donde estaban y donde están, y el juego se moverá con toda la suavidad que permita la tasa de fotogramas mientras sus reglas siguen en la cuadrícula.
- **Paredes dentro del tablero.** Un nivel es una segunda cuadrícula de celdas siempre bloqueadas: `snake_can_enter` gana una prueba más, el `food_place` de la manzana una condición más, y los niveles son datos en ROM ([capítulo 13](13-data-tilemaps-and-saves.es.md)).
- **Una lista de libres para la comida.** Guarda las celdas libres en un array, quitando una celda cuando la serpiente entra en ella y devolviéndola cuando sale: colocar la comida es entonces O(1), a costa de una segunda estructura que hay que mantener sincronizada con las otras dos.
- **Una manzana extra** que aparece de vez en cuando, vale más y desaparece tras unos segundos: una comida más, un temporizador y un sonido.
- **Vuelta o paredes en el título.** `WRAP_WALLS` pasa a ser un campo de `Game`, elegido en el menú, con una tabla para cada modo (la partida guardada pasa de una tabla a dos: es el momento de usar el campo de versión y de escribir un lector para la versión 1).
- **Borrar una tarjeta ajena, a propósito.** Hoy la tarjeta de otro juego no se toca nunca. Deja que el jugador la borre manteniendo L, R y START durante tres segundos en el título, con un mensaje que diga lo que se va a perder: el único caso en el que sobrescribir es correcto es cuando una persona lo ha pedido.
- **Una suma de comprobación mejor.** Sustituye la suma acumulativa por un CRC-32 (una tabla de 256 palabras en ROM y un bucle), y usa la misma función para proteger la firma.
- **Música** en su propio canal, en bucle, con los fundidos del [capítulo 9](09-sound.es.md#cambios-de-escena-y-fundidos): más rápida a medida que la serpiente acelera, cambiando la velocidad del canal ([capítulo 9](09-sound.es.md#la-velocidad-es-el-tono)).

---

← [10. Tutorial: Pong](10-tutorial-pong.es.md) · [Índice](README.es.md) · [12. Tutorial: un scroller](12-tutorial-scroller.es.md) →
