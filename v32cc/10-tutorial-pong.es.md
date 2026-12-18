[English](10-tutorial-pong.md) | **Español** | [Français](10-tutorial-pong.fr.md)

# 10. Tutorial: Pong

Pong es el juego completo más pequeño, y construirlo es la forma más rápida de ver cómo trabajan juntas las piezas de los cuatro capítulos anteriores: el fotograma y la máquina de estados del [capítulo 6](06-game-loop-and-timing.es.md), las regiones y los rectángulos del [capítulo 7](07-graphics.es.md), una instantánea del mando por jugador del [capítulo 8](08-input.es.md) y un gestor de sonido del [capítulo 9](09-sound.es.md). Este capítulo lo construye en cuatro pasos, cada uno un programa completo que se puede compilar, y explica el *porqué* de cada decisión de diseño: por qué el estado es un único struct, por qué la actualización y el dibujo van separados, por qué la pelota es un float y una pala se mueve según lo que su controlador *pide*, cómo el ángulo de rebote sale de una sola resta, y cómo un oponente controlado por el ordenador puede ser lento, falible y aun así divertido.

No es una adaptación de las versiones en [ensamblador](../v32as/11-tutorial-pong.es.md), [Lua](../v32lua/10-tutorial-pong.es.md) o [C++](../v32cxx/13-tutorial-pong.es.md). Es el Pong que sugiere el C puro: unos pocos structs, funciones que operan sobre ellos, tablas para los datos y un `switch` para los estados.

Necesitas como mínimo el [capítulo 6](06-game-loop-and-timing.es.md) y una compilación que funcione ([capítulo 4](04-the-build-pipeline.es.md)); los capítulos [7](07-graphics.es.md), [8](08-input.es.md) y [9](09-sound.es.md) se enlazan allí donde se usan sus piezas, y no se vuelve a explicar nada. El juego terminado es [`examples/pong/pong.c`](examples/pong/pong.c); los pasos son [`pong1.c`](examples/pong/pong1.c), [`pong2.c`](examples/pong/pong2.c) y [`pong3.c`](examples/pong/pong3.c), y cada listado de abajo está recortado de esos archivos.

## Contenido

- [Cómo leer este capítulo](#cómo-leer-este-capítulo)
- [El diseño](#el-diseño)
  - [Un struct, dos funciones por fotograma](#un-struct-dos-funciones-por-fotograma)
  - [Floats, y por qué no coma fija](#floats-y-por-qué-no-coma-fija)
  - [Los números que definen el juego](#los-números-que-definen-el-juego)
- [Paso 1: la pista y dos palas](#paso-1-la-pista-y-dos-palas)
  - [Los recursos](#los-recursos)
  - [La tabla de regiones](#la-tabla-de-regiones)
  - [Las palas, y la actualización separada del dibujo](#las-palas-y-la-actualización-separada-del-dibujo)
- [Paso 2: una pelota](#paso-2-una-pelota)
  - [El saque: velocidad y dirección](#el-saque-velocidad-y-dirección)
  - [Las paredes](#las-paredes)
  - [Las matemáticas de la colisión](#las-matemáticas-de-la-colisión)
  - [Acelerar, y por qué la pelota no puede atravesar nada](#acelerar-y-por-qué-la-pelota-no-puede-atravesar-nada)
- [Paso 3: un struct, los estados y un ordenador contra el que jugar](#paso-3-un-struct-los-estados-y-un-ordenador-contra-el-que-jugar)
  - [El struct Game](#el-struct-game)
  - [La máquina de estados](#la-máquina-de-estados)
  - [La puntuación](#la-puntuación)
  - [Quién juega con cada pala](#quién-juega-con-cada-pala)
  - [El jugador controlado por el ordenador](#el-jugador-controlado-por-el-ordenador)
  - [Dibujar a partir del estado](#dibujar-a-partir-del-estado)
- [Paso 4: sonido, pausa y la sensación de un punto](#paso-4-sonido-pausa-y-la-sensación-de-un-punto)
  - [Sonido](#sonido)
  - [Pausa](#pausa)
  - [Un destello y una sacudida](#un-destello-y-una-sacudida)
- [¿De verdad se puede jugar? Un partido con guion](#de-verdad-se-puede-jugar-un-partido-con-guion)
- [Lo que cuesta](#lo-que-cuesta)
- [Compílalo y ejecútalo](#compílalo-y-ejecútalo)
- [Ideas para ampliarlo](#ideas-para-ampliarlo)

## Cómo leer este capítulo

Todo está en [`examples/pong/`](examples/pong/README.es.md), y la carpeta es autónoma: las funciones auxiliares de capítulos anteriores se han *copiado* en ella, cada una con un comentario que indica de dónde viene, así que se compila sin nada más alrededor. (Una copia es, por ahora, el estado honesto de las cosas: el [capítulo 14](14-multi-file-projects.es.md) convierte funciones auxiliares como estas en una biblioteca).

| Archivo | Qué es |
|---|---|
| `pong1.c` | paso 1: la pista y dos palas movidas por dos mandos |
| `pong2.c` | paso 2: el paso 1 más una pelota que rebota, acelera y se vuelve a sacar |
| `pong3.c` | paso 3: el juego completo, como un único struct `Game` con estados, puntuación y un jugador controlado por el ordenador; sin sonido |
| `pong.c` | paso 4, el juego terminado: el paso 3 más sonido, pausa y los efectos de un punto |
| `art.h` | la indicación de textura, la tabla de regiones, `put()` y `fill_rect()`, `text_centered()` |
| `pad.h` | la instantánea del mando del [capítulo 8](08-input.es.md#un-struct-de-entrada-leído-una-vez-por-fotograma), copiada |
| `sfx.h`, `sounds.h` | el gestor de sonido del [capítulo 9](09-sound.es.md#un-gestor-de-sonido), reducido a los cuatro efectos de este juego |
| `make_assets.py` | escribe `assets/pong.png` y los cuatro archivos WAV (incluidos en el repositorio junto con él) |
| `*.script` | los scripts de `v32shot` que produjeron las capturas de pantalla y comprobaron el juego |

Los pasos son acumulativos: cada uno es el anterior más lo que muestra su sección, así que un listado es código *nuevo o modificado*. Compila y ejecuta cualquiera de ellos así (la convención de compilación del [capítulo 4](04-the-build-pipeline.es.md)):

```sh
$ cd examples/pong
$ v32cc pong2.c -o obj/pong2.asm --rom-xml obj/pong2.xml && ./Make.sh
$ ls bin
pong2.v32  pong2Opt.v32
```

`v32cc` escribe `Make.sh` junto al código fuente y lo reescribe para cada programa que compilas, así que compila y ejecuta los pasos de uno en uno. (`pong2Opt.v32` es el gemelo optimizado que `Make.sh` genera cuando [v32opt](18-advanced-features.es.md) está instalado; las capturas y las cifras de aquí son del cartucho sin optimizar).

## El diseño

Antes de escribir código, esto es lo que *es* Pong, como datos y como comportamiento:

| Cosa | Tipo | Qué contiene o qué hace |
|---|---|---|
| `Paddle` | struct | su centro (`x`, `y`), qué mando la dirige y la poca memoria que necesita un jugador controlado por el ordenador |
| `Ball` | struct | su centro, su velocidad, su rapidez y los golpes del intercambio |
| `Game` | struct | **todo lo demás**: el estado, las dos palas, la pelota, los dos mandos, los marcadores, los temporizadores |
| `paddle_update`, `ball_update`, `collide_ball_paddle` | funciones sobre esos structs | las reglas del movimiento; nunca dibujan |
| `game_update`, `game_draw` | funciones sobre `Game` | un fotograma de lógica, un fotograma de imagen |
| `change_state` | función | el único lugar donde se entra en un estado |
| `region_table`, `effects`, `menu_labels` | tablas `const` | lo que de otro modo sería una serie de sentencias casi idénticas |

### Un struct, dos funciones por fotograma

El `main` del juego terminado es el bucle del [capítulo 6](06-game-loop-and-timing.es.md#la-forma-de-un-bucle-de-juego), sin cambios:

```c
    while( 1 )
    {
        game_update( &game );
        game_draw( &game );
        end_frame();
    }
```

y el resto se deriva de dos reglas.

**Todo el estado del juego está en un único struct `Game`.** No en una docena de variables globales: un struct que puedes pasar a una función es un estado sobre el que puedes razonar. Todo lo que `game_draw` necesita está en el `Game` que recibe, y nada más decide qué aparece en pantalla, que es lo que hace que la función de dibujo sea segura de leer, de omitir o de llamar dos veces. También le da a la máquina de estados un hogar evidente: `game.state`. El paso 2 mantiene el estado en variables globales, a propósito, para que el paso 3 pueda mostrar la diferencia: ese paso es un traslado mecánico al struct, y las funciones se acortan porque ya no tienen que recurrir a variables globales.

**`game_update` cambia el estado y no dibuja nada; `game_draw` dibuja y no cambia nada.** El bucle las llama en ese orden, una vez cada una, por fotograma. El `const Game*` que recibe `game_draw` es la ayuda del compilador para cumplir esa promesa (la única excepción, el desplazamiento de la sacudida, es una variable de ámbito de archivo del código de dibujo y se explica [más abajo](#un-destello-y-una-sacudida)).

```mermaid
flowchart LR
    P["pad_read x2<br/>instantánea de los dos mandos"] --> S{"¿estado?"}
    S -->|title| T["menú"]
    S -->|serve| V["cuenta atrás del saque"]
    S -->|play| L["las palas se mueven,<br/>la pelota se mueve, colisiones,<br/>¿punto?"]
    S -->|point| Q["congelar, destello, sacudida"]
    S -->|paused| W["esperar START"]
    S -->|game over| G["esperar START"]
    T & V & L & Q & W & G --> D["game_draw:<br/>borrar, pista, palas,<br/>pelota, marcador, superposición"]
    D --> E["end_frame"]
    E --> P
```

### Floats, y por qué no coma fija

La pelota se mueve fracciones de píxel por fotograma: una rapidez de 5.5 y un ángulo de 20 grados son `5.17` píxeles a la derecha y `1.88` hacia abajo, por fotograma. Una posición entera no puede representar eso, y hay dos respuestas clásicas: **coma fija** (un `int` que cuenta, por ejemplo, 1/256 de píxel, con desplazamientos de bits para recuperar el píxel) o **coma flotante**.

Este juego usa `float`, y el motivo es propio de esta consola. La coma fija existe porque en muchas CPU las instrucciones enteras son mucho más baratas que las de coma flotante, o porque directamente no hay unidad de coma flotante. Vircon32 tiene una unidad de coma flotante, sus operaciones en coma flotante (`FADD`, `FMUL`, `FDIV`, `SIN` y las demás) **tardan un ciclo cada una, igual que las enteras**, y `float` ocupa una palabra como cualquier otro tipo ([capítulo 5](05-c-on-vircon32.es.md#floats-y-mathh)). La coma fija no aportaría nada y costaría claridad: cada multiplicación necesita un desplazamiento de vuelta, cada constante necesita escalarse, y el rebote necesita `sin` y `cos`, que la CPU proporciona directamente para floats. Así que la posición de la pelota, su velocidad y las posiciones de las palas son floats, con tres pequeñas consecuencias:

- **Dibujar necesita un entero.** `draw_region_at` recibe coordenadas en píxeles, así que `put()` convierte con `(int)x`, que trunca hacia cero. Hazlo en un solo sitio y una posición desviada una fracción de píxel será invisible.
- **Compara con `<` y `>`, nunca con `==`.** Nada en el juego comprueba si dos floats son iguales.
- **Mezclar floats y enteros implica conversiones.** Una conversión (`CFI`, `CIF`) es una instrucción por sí misma, de un ciclo; unas pocas por objeto dibujado no son nada aquí, y solo merecerían una reflexión en un juego con miles de objetos.

Los contadores y los marcadores siguen siendo `int`: los fotogramas, los golpes y los puntos son números enteros, y la aritmética `int` sobre ellos es exacta.

### Los números que definen el juego

Cada número de ajuste es un `#define` al principio del archivo, con un nombre que dice lo que significa en el juego, de modo que cambiar la sensación del juego es un cambio en un solo sitio y ninguna función contiene un `5.0` o un `72` sueltos:

```c
#define PADDLE_SPEED      6.0
#define SERVE_SPEED       5.0
#define BALL_ACCEL        0.5
#define BALL_MAX_SPEED    12.0
#define MAX_BOUNCE_ANGLE  1.0472
#define CPU_SPEED         4.4
#define CPU_REACTION      14
#define WIN_SCORE         7
```

Las posiciones están en píxeles y las velocidades en **píxeles por fotograma** ([capítulo 6](06-game-loop-and-timing.es.md#la-forma-de-un-bucle-de-juego)): una pelota a 12 píxeles por fotograma cruza la pantalla de 640 píxeles en menos de un segundo. El origen es la esquina superior izquierda de la pantalla, y las `x, y` de una pala y de la pelota son sus **centros**, que es también donde están los puntos de anclaje (hotspots) de sus regiones. Los centros hacen que la prueba de colisión sea una resta por eje, y hacen que «en qué parte de la pala ha caído» sea simplemente `ball.y - paddle.y`.

## Paso 1: la pista y dos palas

El primer programa no tiene pelota ni reglas: dos palas, cada una dirigida por su propio mando, en una pista con paredes y una red. Deja resueltas las tres cosas sobre las que se apoya cada paso posterior: los **recursos**, la **tabla de regiones** y la **separación entre actualización y dibujo**.

### Los recursos

El juego tiene una sola textura, `assets/pong.png`, de 320 x 128 píxeles, pintada por [`make_assets.py`](examples/pong/make_assets.py) con PIL e incluida en el repositorio junto con el script, como en el [capítulo 7](07-graphics.es.md#las-indicaciones-y-los-recursos-generados). Todo lo que contiene es **blanco**, así que el color de multiplicación lo tiñe: la misma región de pala es cian para el jugador de la izquierda y naranja para el de la derecha.

| Qué | Dónde en la textura | Tamaño |
|---|---|---|
| pala | (0, 0) | 12 x 72 |
| pelota | (16, 0) | 16 x 16, un disco de bordes suaves |
| segmento de red | (40, 0) | 4 x 16 |
| un píxel blanco | (48, 0) | 1 x 1, estirado para formar rectángulos |
| dígitos del 0 al 9 | (n x 32, 80) | 32 x 48 cada uno, estilo siete segmentos |

La región de un píxel es el truco de los rectángulos del [capítulo 7](07-graphics.es.md#rectángulos): las paredes, el oscurecimiento de la pausa y el destello de un punto son todos ese píxel, estirado. Los cuatro sonidos los genera el mismo script (un pitido de 660 Hz para una pala, uno más grave y apagado para una pared, dos tonos descendentes para un punto, un arpegio descendente para el final del partido), así que `python3 make_assets.py` regenera los cinco archivos.

### La tabla de regiones

Las regiones son **datos**: un array `const` de structs, indexado por un enum, y un bucle que las define. Esto es `art.h`:

```c
// las regiones de la textura, en el orden de la tabla de abajo
enum Region
{
    R_PADDLE, R_BALL, R_NET, R_PIXEL,
    R_DIGIT0, R_DIGIT1, R_DIGIT2, R_DIGIT3, R_DIGIT4, R_DIGIT5, R_DIGIT6, R_DIGIT7, R_DIGIT8, R_DIGIT9,
    REGION_COUNT
};
```

```c
// una fila por región: su rectángulo en la textura (esquinas incluidas) y su punto de anclaje
typedef struct
{
    int min_x, min_y, max_x, max_y;
    int hot_x, hot_y;
} RegionDef;
```

```c
const RegionDef region_table[ REGION_COUNT ] =
{
    [ R_PADDLE ] = {  0, 0, 11, 71,   6, 36 },      // anclaje en el centro: una pala se coloca por su centro
    [ R_BALL   ] = { 16, 0, 31, 15,  24,  8 },      // y la pelota también
    [ R_NET    ] = { 40, 0, 43, 15,  40,  0 },      // un segmento de red, anclaje arriba a la izquierda
    [ R_PIXEL  ] = { 48, 0, 48,  0,  48,  0 },      // un píxel blanco, para estirarlo en rectángulos
    [ R_DIGIT0 ] = DIGIT( 0 ), [ R_DIGIT1 ] = DIGIT( 1 ), [ R_DIGIT2 ] = DIGIT( 2 ),
    [ R_DIGIT3 ] = DIGIT( 3 ), [ R_DIGIT4 ] = DIGIT( 4 ), [ R_DIGIT5 ] = DIGIT( 5 ),
    [ R_DIGIT6 ] = DIGIT( 6 ), [ R_DIGIT7 ] = DIGIT( 7 ), [ R_DIGIT8 ] = DIGIT( 8 ),
    [ R_DIGIT9 ] = DIGIT( 9 ),
};
```

```c
// define todas las regiones a partir de la tabla; llámala una vez, antes del primer dibujo
void define_regions( void )
{
    select_texture( TEX_PONG );
    for( int i = 0; i < REGION_COUNT; i++ )
    {
        const RegionDef* r = &region_table[ i ];
        select_region( i );
        define_region( r->min_x, r->min_y, r->max_x, r->max_y, r->hot_x, r->hot_y );
    }
}
```

Ahí dentro hay tres decisiones. El **enum** da nombre a cada región y sus números son los índices de la tabla, así que `R_DIGIT0 + score` es la región de una puntuación. La **tabla** es `const`, así que vive en la ROM del cartucho ([capítulo 5](05-c-on-vircon32.es.md#const-la-rom-y-dónde-viven-los-datos)) y no cuesta ninguna instrucción; el *bucle* cuesta unos cientos de ciclos, una sola vez. Y los **puntos de anclaje** se eligen según cómo se colocan los objetos: la pala y la pelota tienen el suyo en el centro (`6, 36` es el centro de una región de 12 x 72, en coordenadas de textura), así que dibujar en el centro del objeto no necesita aritmética; la red y los dígitos lo tienen arriba a la izquierda. La macro `DIGIT( n )` escribe diez filas casi idénticas a partir de una fórmula.

El dibujo pasa por una única función auxiliar, `put()`, y junto a ella se ha copiado la función auxiliar de rectángulos `fill_rect()` del capítulo 7:

```c
// dibuja una región de la textura del juego con su anclaje en (x, y), movida por el desplazamiento de la vista
void put( int region, float x, float y )
{
    select_texture( TEX_PONG );
    select_region( region );
    draw_region_at( (int)x + view_x, (int)y + view_y );
}
```

`put()` es donde el float se convierte en píxeles, y donde se aplicará la sacudida de pantalla del paso 4 (`view_x` y `view_y` valen 0 hasta entonces).

### Las palas, y la actualización separada del dibujo

```c
// una pala: su centro y el mando que la dirige
typedef struct
{
    float x, y;
    int   pad;
} Paddle;
```

```c
// mueve una pala dy píxeles, pero nunca dentro de las paredes
void paddle_move( Paddle* p, float dy )
{
    p->y = clamp( p->y + dy, FIELD_TOP + PADDLE_H / 2, FIELD_BOTTOM - PADDLE_H / 2 );
}
```

```c
// un fotograma del juego: leer los mandos, mover las palas (no dibuja nada)
void update( void )
{
    pad_read( &pad[ 0 ], 0 );
    pad_read( &pad[ 1 ], 1 );

    for( int i = 0; i < 2; i++ )
    {
        int dx, dy;
        pad_direction( &pad[ paddle[ i ].pad ], &dx, &dy );
        paddle_move( &paddle[ i ], dy * PADDLE_SPEED );
    }
}
```

`update` lee los dos mandos con el `pad_read` del [capítulo 8](08-input.es.md#un-struct-de-entrada-leído-una-vez-por-fotograma) (la instantánea se toma una vez, y todo lo que viene después consulta el struct), convierte la cruceta en -1, 0 o 1 en vertical y mueve la pala `dy * PADDLE_SPEED` píxeles por fotograma. A 6 píxeles por fotograma se cruza la pista de 336 píxeles en 56 fotogramas, más o menos un segundo: lo bastante rápido para sentirse directo y lo bastante lento para que se te escape la pelota. El **clamp** mantiene el centro de la pala entre las paredes, con media altura de margen.

Fíjate en que `paddle_move` recibe *cuánto moverse*, no *qué botón se pulsó*. Es una decisión pensada para el paso 3: el ordenador también producirá una distancia, y a la función que la aplica no le importa de dónde viene.

`draw` es la otra mitad, y solo lee el estado:

```c
// la imagen del juego (no cambia nada en él)
void draw( void )
{
    clear_screen( COLOR_BACKGROUND );
    draw_court();
    draw_paddle( &paddle[ 0 ], COLOR_LEFT );
    draw_paddle( &paddle[ 1 ], COLOR_RIGHT );
}
```

![Paso 1: la pista, la pala izquierda arriba tras mantener UP, la pala derecha más abajo tras DOWN](images/ch10-pong1.png)

El script [`pong1.script`](examples/pong/pong1.script) mantuvo UP en el mando 1 durante 40 fotogramas y DOWN en el mando 2 durante 20, y la captura del fotograma 290 muestra el resultado: la pala izquierda ha chocado con la pared superior y se ha detenido (el clamp), y la derecha ha bajado 120 píxeles (20 fotogramas a 6 píxeles).

```sh
$ v32shot $V32_BIOS bin/pong1.v32 pong1.script obj/p1 290
frame 290 -> obj/p1290.ppm
```

## Paso 2: una pelota

El segundo programa añade la pelota, y con ella todo lo físico: el saque, las paredes, las colisiones con las palas y la velocidad. El estado sigue siendo unas cuantas variables globales (`Ball ball; Paddle paddle[ 2 ]; Pad pad[ 2 ];`), y cuando la pelota sale de la pista simplemente se vuelve a sacar. Nadie puntúa.

```c
// la pelota: centro, velocidad en píxeles por fotograma, y lo rápido que debe ir
typedef struct
{
    float x, y;
    float vx, vy;
    float speed;                // la longitud de (vx, vy)
    int   hits;                 // golpes de pala en este intercambio
} Ball;
```

La pelota tiene una posición y una **velocidad** (`vx`, `vy`, en píxeles por fotograma). También tiene un `speed`, que es redundante, ya que es la longitud de `(vx, vy)`, y aun así merece la pena guardarlo: el rebote reconstruye la velocidad a partir de un ángulo y una longitud, y la longitud es lo que crece con el intercambio.

### El saque: velocidad y dirección

```c
// pone la pelota en el centro y la lanza hacia dir (+1 derecha, -1 izquierda), con un ligero ángulo aleatorio
void ball_serve( Ball* b, int dir )
{
    float angle = random_signed() * 0.35;          // unos 20 grados hacia un lado u otro
    b->x = FIELD_MIDDLE_X;
    b->y = FIELD_MIDDLE_Y;
    b->speed = SERVE_SPEED;
    b->hits = 0;
    b->vx = dir * b->speed * cos( angle );
    b->vy = b->speed * sin( angle );
}
```

Una velocidad es una rapidez y una dirección, y la dirección es más fácil de imaginar como un **ángulo**. En un saque el ángulo es pequeño y aleatorio (`random_signed()` va de -1.0 a 1.0, como en `sfx.h`, así que `* 0.35` da hasta unos 20 grados hacia un lado u otro), y las componentes salen de la trigonometría:

```text
vx = dir * speed * cos( angle )
vy =       speed * sin( angle )
```

`dir` vale +1 (derecha) o -1 (izquierda). La longitud de `(vx, vy)` es `speed` sea cual sea el ángulo, porque `cos² + sin² = 1`: **un ángulo cambia hacia dónde va la pelota y nunca lo rápido que va**, que es justo la propiedad que se busca. (`sin` y `cos` son funciones de `math.h` que reciben radianes y cuestan una docena de ciclos: [capítulo 5](05-c-on-vircon32.es.md#floats-y-mathh)).

### Las paredes

```c
// mueve la pelota un fotograma y la hace rebotar en las paredes superior e inferior
void ball_update( Ball* b )
{
    b->x += b->vx;
    b->y += b->vy;

    if( b->y - BALL_R < FIELD_TOP )
    {
        b->y = FIELD_TOP + BALL_R;              // de vuelta dentro, para que no se quede pegada a la pared
        b->vy = -b->vy;
    }
    else if( b->y + BALL_R > FIELD_BOTTOM )
    {
        b->y = FIELD_BOTTOM - BALL_R;
        b->vy = -b->vy;
    }
}
```

La pelota se mueve según su velocidad, y una pared invierte la componente vertical. Dos detalles marcan la diferencia entre una pelota que funciona y una que de vez en cuando se queda pegada:

- **Compara el borde de la pelota, no su centro.** `y - BALL_R < FIELD_TOP` significa «la parte superior de la pelota está dentro de la pared».
- **Devuélvela a su sitio antes de reflejarla.** La línea `b->y = FIELD_TOP + BALL_R` mueve la pelota hasta que toca justo la pared. Sin ella, una pelota que penetró 4 píxeles y se invirtió podría seguir dentro de la pared en el siguiente fotograma, invertirse de nuevo y quedarse vibrando contra la pared.

Solo se invierte `vy`, así que un rebote en la pared conserva la rapidez y el movimiento horizontal, como lo haría un rebote real.

### Las matemáticas de la colisión

La pala es un rectángulo de 12 de ancho y 72 de alto; la pelota es un cuadrado de 16 de lado (se *dibuja* como un disco, y la prueba usa un cuadrado, que ningún jugador puede distinguir de un círculo a este tamaño). Dos rectángulos alineados con los ejes se solapan cuando, **en cada eje, la distancia entre sus centros es menor que la mitad de un tamaño más la mitad del otro**. Con los centros como coordenadas, eso es una resta por eje:

```text
       |<---- 14 ---->|              half_w = ( PADDLE_W  + BALL_SIZE ) / 2 = ( 12 + 16 ) / 2 = 14
   +----+            +----+
   |    |            | B  |  ball    half_h = ( PADDLE_H  + BALL_SIZE ) / 2 = ( 72 + 16 ) / 2 = 44
   |    |            +----+
   |  P |
   |    |  paddle    they overlap when   | ball.x - paddle.x | <= half_w
   |    |                          and   | ball.y - paddle.y | <= half_h
   +----+
```

Si se solapan, la pala decide el rebote. La regla clásica, y la que hace de Pong un juego de habilidad y no de suerte, es que **el ángulo depende de dónde cae la pelota**: el centro de la pala la devuelve recta, y los bordes la despiden con un ángulo pronunciado. Toma `offset = ( ball.y - paddle.y ) / half_h`, que vale -1 cuando el centro de la pelota está un `half_h` completo por encima del centro de la pala, 0 en el centro y +1 abajo del todo; multiplícalo por el ángulo máximo que permitas (60 grados, `MAX_BOUNCE_ANGLE`) y tendrás el ángulo de salida:

```text
    offset   -1.0         -0.5          0           +0.5         +1.0
    angle    -60°         -30°          0°          +30°         +60°
                                  paddle
       ball goes up  \      \       +---+        /       /  ball goes down
         steeply      \      \      |   |       /       /      steeply
                       \      ___   |   |  ___ /       /
                              straight back from the middle
```

La misma fórmula de velocidad del saque da entonces la nueva velocidad, hacia el lado del que vino la pelota. Para una pelota a 5.5 y a 12 píxeles por fotograma:

| offset | ángulo | `vx, vy` a rapidez 5.5 | `vx, vy` a rapidez 12 |
|---|---|---|---|
| -1.0 (borde superior) | -60° | 2.75, -4.76 | 6.00, -10.39 |
| -0.5 | -30° | 4.76, -2.75 | 10.39, -6.00 |
| 0 (centro) | 0° | 5.50, 0.00 | 12.00, 0.00 |
| +0.5 | +30° | 4.76, 2.75 | 10.39, 6.00 |
| +1.0 (borde inferior) | +60° | 2.75, 4.76 | 6.00, 10.39 |

(`vx` se muestra para una pelota que sale hacia la derecha). Limitarlo a 60 grados importa: a 90 la pelota saldría recta hacia arriba sin velocidad horizontal y no volvería nunca.

```c
// ¿toca la pelota esta pala? Si es así, la hace rebotar: cuanto más lejos del centro de la pala cae,
// más inclinada sale; y va más rápida que antes. Devuelve 1 si hay golpe.
int collide_ball_paddle( Ball* b, const Paddle* p )
{
    int   dir    = paddle_direction( p );
    float half_w = ( PADDLE_W + BALL_SIZE ) / 2.0;      // centros más cerca que esto se solapan en horizontal
    float half_h = ( PADDLE_H + BALL_SIZE ) / 2.0;      // y más cerca que esto, en vertical

    // solo una pelota que viene hacia la pala y cuyo centro sigue delante de ella
    if( b->vx * dir >= 0 )
        return 0;
    if( ( b->x - p->x ) * dir < 0 )
        return 0;

    // los dos rectángulos se solapan si los centros están más cerca que la suma de los semitamaños
    if( fabs( b->x - p->x ) > half_w || fabs( b->y - p->y ) > half_h )
        return 0;

    // en qué parte de la pala: -1 en el borde superior, 0 en el centro, +1 en el borde inferior
    float offset = ( b->y - p->y ) / half_h;
    float angle  = offset * MAX_BOUNCE_ANGLE;

    b->speed = fmin( b->speed + BALL_ACCEL, BALL_MAX_SPEED );
    b->vx = dir * b->speed * cos( angle );
    b->vy = b->speed * sin( angle );
    b->x  = p->x + dir * half_w;                    // fuera de la pala, sobre su cara
    b->hits++;
    return 1;
}
```

Léela desde arriba, porque los dos `return 0` del principio son tan importantes como las matemáticas:

1. **`b->vx * dir >= 0`: la pelota debe venir hacia la pala.** `paddle_direction()` vale +1 para la pala izquierda y -1 para la derecha, la dirección en la que una pelota debe *salir*, así que una pelota que se mueve *en el sentido de* `dir` ya va de salida. Sin esta prueba, una pelota que se solapa con la pala durante dos fotogramas (una pelota se mueve hasta 12 píxeles por fotograma, y una pala tiene 12 de ancho) rebotaría en ambos, y el segundo rebote la mandaría de vuelta *hacia dentro* de la pala.
2. **`( b->x - p->x ) * dir < 0`: el centro de la pelota debe seguir delante de la pala.** Una pelota que llega desde arriba o desde abajo de la pala y roza su borde superior ya ha pasado la línea central de la pala; hacerla rebotar la llevaría de golpe a la *cara* de la pala, una teletransportación. Esta prueba convierte una parada tardía en lo que debe ser: la pelota pasa por detrás de la pala y se pierde el punto.
3. **La prueba de solapamiento** son las dos comparaciones del diagrama de arriba.
4. **El rebote** es la tabla de arriba, con el aumento de velocidad de la siguiente sección, y `b->x = p->x + dir * half_w` saca la pelota hasta la cara de la pala, por la misma razón por la que el código de las paredes devuelve la pelota a su sitio: que no quede ningún solapamiento para el siguiente fotograma.

### Acelerar, y por qué la pelota no puede atravesar nada

`b->speed = fmin( b->speed + BALL_ACCEL, BALL_MAX_SPEED )` hace que cada golpe de pala sea 0.5 píxeles por fotograma más rápido, hasta 12:

| golpes en el intercambio | 0 (saque) | 1 | 2 | 4 | 8 | 12 | 14 y siguientes |
|---|---|---|---|---|---|---|---|
| píxeles por fotograma | 5.0 | 5.5 | 6.0 | 7.0 | 9.0 | 11.0 | 12.0 |
| fotogramas para cruzar la pista | 117 | 106 | 97 | 83 | 65 | 53 | 49 |

Un intercambio que se alarga se vuelve más difícil: esa es toda la curva de dificultad del juego, en una línea. El **límite** es una decisión de diseño que además tiene una razón física. Una simulación discreta mueve la pelota un paso completo en cada fotograma, y si ese paso es mayor que la ventana de solapamiento, la pelota puede saltar de un lado de la pala al otro sin llegar a solaparse nunca: es el **efecto túnel** (*tunnelling*). Aquí la ventana es `PADDLE_W + BALL_SIZE`, 28 píxeles, y el paso es como mucho 12, así que una pelota que va hacia una pala siempre pasa al menos un fotograma dentro de la ventana. Sube `BALL_MAX_SPEED` por encima de 28 y la pelota empezaría a saltarse las palas; una pelota más rápida necesita una prueba de *barrido* (el segmento que recorrió la pelota, contra el rectángulo de la pala). El límite hace que eso sea innecesario.

![Paso 2: la pelota en vuelo entre las dos palas](images/ch10-pong2.png)

`pong2.c` se juega sin puntuación: saque, rebote y nuevo saque cuando la pelota sale. Ejecútalo con dos mandos y recibe la pelota con distintas partes de la pala: los ángulos son todo el sentido de este paso.

## Paso 3: un struct, los estados y un ordenador contra el que jugar

El paso 3 es el juego de verdad: puntuación, una pantalla de título, un jugador contra el ordenador, dos jugadores, un fin de partida. Es también donde el diseño pasa de «unas cuantas variables globales» a «un único `Game`».

### El struct Game

```c
// una pala: su centro, el mando que la dirige y la memoria del ordenador cuando no hay mando
typedef struct
{
    float x, y;                 // centro de la pala
    int   pad;                  // número de mando 0 o 1, o NO_PAD
    int   wait;                 // ordenador: fotogramas que faltan para reaccionar a la pelota que llega
    int   think;                // ordenador: fotogramas hasta que vuelve a apuntar
    float target;               // ordenador: la y hacia la que se dirige
    float blunder;              // ordenador: un desvío con el que ha decidido fallar en esta devolución
    int   was_incoming;         // ordenador: ¿venía la pelota hacia él en el fotograma anterior?
} Paddle;
```

```c
// el juego completo
typedef struct
{
    enum State state;
    enum State paused_from;     // a dónde volver cuando termine la pausa
    Paddle paddle[ 2 ];         // 0 es la pala izquierda, 1 la derecha
    Ball   ball;
    Pad    pad[ 2 ];            // los dos mandos, leídos una vez por fotograma
    int    score[ 2 ];
    int    players;             // humanos en este partido: 0 (una demo), 1 o 2
    int    menu;                // la opción elegida en la pantalla de título
    int    timer;               // fotogramas que quedan de un saque o de un punto
    int    serve_dir;           // +1: la siguiente pelota va a la derecha, -1: a la izquierda
    int    winner;              // 0 o 1 cuando el partido está decidido, -1 antes
    int    best_rally;          // el intercambio más largo del partido, en golpes
    int    flash;               // fotogramas que quedan del destello blanco tras un punto
    int    shake;               // fotogramas que quedan de la sacudida tras un punto
} Game;
```

(Los listados de este paso están recortados del `pong.c` terminado. `pong3.c` es el mismo programa sin las líneas de sonido (`sfx_play`), de pausa (`paused_from`, `start_pressed`, `STATE_PAUSED`) y del destello y la sacudida de un punto (`flash`, `shake`), que añade el [paso 4](#paso-4-sonido-pausa-y-la-sensación-de-un-punto)). Aquí está todo el estado: los mandos, porque la actualización de cada estado los lee; las dos palas en un array, porque la mayor parte del código las trata igual (`for( i = 0; i < 2; i++ )`) y porque los índices 0 y 1 *son* «izquierda» y «derecha»; los marcadores; los temporizadores. La memoria del ordenador (`wait`, `think`, `target`, `blunder`, `was_incoming`) está en la `Paddle` que controla, así que la pala de un humano simplemente nunca usa esos campos: unas pocas palabras desperdiciadas, a cambio de no tener un segundo struct ni un puntero que seguir, y de tener una pala que puede pasar de humano a ordenador cambiando un solo campo (`pad`).

`Game game;` es una variable global, y aun así todas las funciones reciben un `Game*`. Es deliberado: las funciones están escritas como si el juego se les pasara, así que se pueden probar con otro `Game`, y `const Game*` hace que las de solo lectura lo declaren.

### La máquina de estados

```mermaid
stateDiagram-v2
    [*] --> TITLE
    TITLE --> SERVE: START o A
    SERVE --> PLAY: se agota el temporizador del saque
    SERVE --> PAUSED: START
    PLAY --> POINT: la pelota sale de la pista
    PLAY --> PAUSED: START
    PAUSED --> SERVE: START
    PAUSED --> PLAY: START
    POINT --> SERVE: termina la congelación
    POINT --> GAME_OVER: termina la congelación, un lado tiene WIN_SCORE
    GAME_OVER --> TITLE: START
```

Esta es la máquina de enum y switch del [capítulo 6](06-game-loop-and-timing.es.md#con-un-enum-y-un-switch), con los mismos dos hábitos. **Entrar en un estado pasa por una sola función:**

```c
// todo cambio de estado pasa por aquí, así que entrar en un estado tiene un solo sitio donde prepararlo
void change_state( Game* g, enum State next )
{
    switch( next )
    {
        case STATE_TITLE:
            paddle_init( &g->paddle[ 0 ], 0, NO_PAD );
            paddle_init( &g->paddle[ 1 ], 1, NO_PAD );
            g->score[ 0 ] = 0;
            g->score[ 1 ] = 0;
            ball_reset( &g->ball );
            break;

        case STATE_SERVE:
            if( g->state != STATE_PAUSED )          // al volver de una pausa, la cuenta atrás continúa
            {
                ball_reset( &g->ball );
                g->timer = SERVE_FRAMES;
            }
            break;

        case STATE_PLAY:
            if( g->state != STATE_PAUSED )          // al volver de una pausa, la pelota sigue volando
                ball_serve( &g->ball, g->serve_dir );
            break;

        case STATE_POINT:
            g->timer = POINT_FRAMES;
            g->flash = 10;
            g->shake = 16;
            sfx_play( FX_POINT );
            break;

        case STATE_GAME_OVER:
            sfx_play( FX_OVER );
            break;

        case STATE_PAUSED:
            break;
    }
    g->state = next;
}
```

Todo lo que debe ocurrir *una vez, al entrar* está aquí: reiniciar las palas cuando aparece el título, poner la pelota en el centro para un saque, lanzarla cuando empieza el juego y (en el juego terminado) el sonido del punto y la sacudida. (Las dos pruebas `if( g->state != STATE_PAUSED )` pertenecen a la pausa del paso 4, [más abajo](#pausa): `pong3.c` no tiene pausa y prescinde de ellas). Si se escribiera en los sitios que cambian el estado, cada una de estas cosas se repetiría, y en alguno de ellos se olvidaría. **`game_update` es un `switch`** con una pequeña función por estado:

```c
// un fotograma del juego: leer los mandos y hacer lo que diga el estado actual (no dibuja nada)
void game_update( Game* g )
{
    pad_read( &g->pad[ 0 ], 0 );
    pad_read( &g->pad[ 1 ], 1 );

    switch( g->state )
    {
        case STATE_TITLE:     update_title( g );     break;
        case STATE_SERVE:     update_serve( g );     break;
        case STATE_PLAY:      update_play( g );      break;
        case STATE_POINT:     update_point( g );     break;
        case STATE_PAUSED:    update_paused( g );    break;
        case STATE_GAME_OVER: update_game_over( g ); break;
    }
}
```

Las funciones del título, el saque, el punto y el fin de partida tienen unas pocas líneas cada una. La interesante es la del juego:

```c
void update_play( Game* g )
{
    for( int i = 0; i < 2; i++ )
        paddle_update( g, &g->paddle[ i ] );

    enum BallEvent event = ball_update( &g->ball );
    if( event == EVENT_WALL )
        sfx_play( FX_WALL );

    for( int i = 0; i < 2; i++ )
        if( collide_ball_paddle( &g->ball, &g->paddle[ i ] ) )
        {
            sfx_play( FX_HIT );
            if( g->ball.hits > g->best_rally )
                g->best_rally = g->ball.hits;
        }

    if( event == EVENT_OUT_LEFT )
        score_point( g, 1 );
    else if( event == EVENT_OUT_RIGHT )
        score_point( g, 0 );
    else if( start_pressed( g ) )
    {
        g->paused_from = STATE_PLAY;
        change_state( g, STATE_PAUSED );
    }
}
```

Fíjate en el orden: **se mueven las palas, luego la pelota, luego las colisiones, luego las consecuencias.** El evento de la pelota (`ball_update` devuelve una pared, o la salida por el borde izquierdo o derecho) se guarda en una variable local y se trata *después* de las colisiones con las palas, así que una pelota que alcanza la pala justo en el fotograma en que habría cruzado el borde sigue atrapada. Solo entonces se anota un punto.

El **saque** es un estado propio porque un intercambio necesita un respiro: la pelota espera en el centro, parpadeando, durante 75 fotogramas (un parpadeo de un cuarto de segundo, `( g->timer / 8 ) % 2`), mientras las palas siguen moviéndose, y `change_state( g, STATE_PLAY )` la lanza. El temporizador es una variable que cuenta hacia atrás, no una diferencia del contador de fotogramas, así que una pausa lo detiene ([capítulo 6](06-game-loop-and-timing.es.md#fotogramas-no-segundos)).

### La puntuación

```c
// un punto para el lado `side`: el otro lado recibe el siguiente saque
void score_point( Game* g, int side )
{
    g->score[ side ]++;
    g->serve_dir = ( side == 0 ) ? 1 : -1;       // hacia quien ha perdido el punto
    if( g->score[ side ] >= WIN_SCORE )
        g->winner = side;
    change_state( g, STATE_POINT );
}
```

Un punto también pasa por una sola función: contarlo, decidir quién saca a continuación, decidir si el partido ha terminado y entrar en `STATE_POINT`. Hay dos decisiones que merece la pena defender. **La pelota va hacia el jugador que perdió el punto** (`serve_dir` apunta *hacia* el perdedor): el perdedor acaba de ser castigado y recibe la pelota más fácil, lo que mantiene los partidos igualados. Y **el fin de partida no se activa aquí, sino con el temporizador del estado de punto**: el último punto sigue teniendo sus 90 fotogramas de congelación, sacudida y sonido, y luego aparece la pantalla de fin de partida con el marcador final todavía visible detrás. `winner` vale -1 hasta que alguien llega a `WIN_SCORE` (7, un `#define` y un solo dígito, ya que la puntuación se dibuja con un solo glifo).

### Quién juega con cada pala

Un partido tiene 0, 1 o 2 humanos. Las tres opciones de la pantalla de título son una tabla, no tres `if`:

```c
// las opciones de la pantalla de título: la etiqueta y cuántos humanos implica cada una
const char* menu_labels[ 3 ]  = { "1 PLAYER", "2 PLAYERS", "DEMO" };
const int   menu_players[ 3 ] = { 1, 2, 0 };
```

y `new_match` convierte la opción en palas:

```c
// empieza un partido con los humanos que eligió la pantalla de título
void new_match( Game* g )
{
    g->players = menu_players[ g->menu ];
    paddle_init( &g->paddle[ 0 ], 0, g->players >= 1 ? 0 : NO_PAD );
    paddle_init( &g->paddle[ 1 ], 1, g->players == 2 ? 1 : NO_PAD );
    g->score[ 0 ] = 0;
    g->score[ 1 ] = 0;
    g->winner = -1;
    g->best_rally = 0;
    g->serve_dir = ( rand() % 2 ) ? 1 : -1;
    change_state( g, STATE_SERVE );
}
```

`Paddle.pad` es el número del mando que dirige la pala, o `NO_PAD` (-1) para el ordenador. Con un jugador, este lleva la pala izquierda con el mando 1; con dos jugadores se añade el mando 2 para la pala derecha; la **demo** son dos ordenadores. Y así el resto del juego nunca pregunta «¿es de un jugador?»:

```c
// mueve una pala durante un fotograma, la juegue quien la juegue
void paddle_update( Game* g, Paddle* p )
{
    if( p->pad == NO_PAD )
        paddle_move( p, cpu_steer( p, &g->ball ) );
    else
        paddle_move( p, human_steer( g, p ) );
}
```

Cada pala, la juegue quien la juegue, produce *cuánto moverse en este fotograma*, y `paddle_move` lo aplica con el mismo clamp. Esa es la decisión que preparó el paso 1: un humano consulta `human_steer`, que lee la cruceta del mando y multiplica por `PADDLE_SPEED`; el ordenador consulta `cpu_steer`. Un tercer tipo de jugador (uno grabado, por ejemplo) es una tercera función y un `if` más.

Merece la pena tener la demo por algo más que por lucirse: juega un partido entero sin ninguna entrada, que es como este capítulo [comprueba que el juego funciona](#de-verdad-se-puede-jugar-un-partido-con-guion).

### El jugador controlado por el ordenador

Un oponente controlado por el ordenador tiene dos tareas que tiran en sentidos opuestos: ser **lo bastante bueno para devolver un saque** y **lo bastante malo para perder**. La forma habitual de conseguir ambas cosas es darle los límites de un humano, y luego algunos propios, en lugar de hacer que «juegue mal» al azar. Las constantes:

| Parámetro | Valor | Qué hace |
|---|---|---|
| `CPU_SPEED` | 4.4 px/fotograma | su velocidad máxima: la de un humano es 6.0, y una pelota rápida e inclinada se mueve hasta 10.4 px/fotograma en vertical, así que no puede perseguirlo todo |
| `CPU_REACTION` | 14 fotogramas | cuánto tarda en empezar a moverse después de que la pelota se gire hacia él: más o menos un cuarto de segundo, el tiempo de reacción de un humano |
| `CPU_THINK` | 8 fotogramas | cada cuánto vuelve a apuntar mientras sigue la pelota: la sigue a saltos, no a la perfección |
| `CPU_AIM_ERROR` | 22 px | su puntería se desvía hasta esta cantidad, así que a menudo devuelve la pelota con el borde de la pala, en ángulo |
| `CPU_BLUNDER_ODDS` | 1 de cada 7 | una devolución en la que apunta `0.8 x PADDLE_H` demasiado alto o demasiado bajo: comete errores |
| `CPU_DEADZONE` | 4 px | lo bastante cerca: deja de moverse en lugar de temblar alrededor de su objetivo |

```c
// cuánto quiere el ordenador que se mueva la pala en este fotograma
// Es lento a propósito: reacciona tarde, apunta con error, a veces apunta mal, y no puede alcanzar
// una pelota rápida e inclinada, porque su velocidad está limitada.
float cpu_steer( Paddle* p, const Ball* ball )
{
    int incoming = ball->vx * paddle_direction( p ) < 0;

    if( !incoming )
    {
        // esperar en el centro, y prepararse para tardar en darse cuenta de la siguiente pelota
        p->target = FIELD_MIDDLE_Y;
        p->wait = CPU_REACTION;
        p->was_incoming = 0;
    }
    else
    {
        if( !p->was_incoming )
        {
            // la pelota acaba de girarse hacia nosotros: decidir, para esta devolución, si fallar
            p->blunder = 0.0;
            if( rand() % CPU_BLUNDER_ODDS == 0 )
                p->blunder = ( rand() % 2 ? 1 : -1 ) * PADDLE_H * 0.8;
            p->think = 0;
        }
        p->was_incoming = 1;

        if( p->wait > 0 )
            p->wait--;
        else if( --p->think <= 0 )
        {
            // volver a apuntar a la altura de la pelota, con un error
            p->target = ball->y + p->blunder + random_range( -CPU_AIM_ERROR, CPU_AIM_ERROR );
            p->think = CPU_THINK;
        }
    }

    float distance = p->target - p->y;
    if( fabs( distance ) < CPU_DEADZONE )
        return 0.0;
    return clamp( distance, -CPU_SPEED, CPU_SPEED );
}
```

Leyéndolo: `incoming` es verdadero cuando la pelota se mueve hacia esta pala. Mientras **no** lo hace, el ordenador se desplaza hacia el centro y mantiene lleno su temporizador de reacción, así que siempre tarda en darse cuenta de la *siguiente* pelota. En cuanto la pelota se gira hacia él (`was_incoming` falso y luego verdadero), decide, **una sola vez para esta devolución**, si va a fallar; después espera `CPU_REACTION` fotogramas, y solo entonces mira la pelota, cada `CPU_THINK` fotogramas, y apunta a la altura de la pelota más el fallo más un error aleatorio. Las últimas cuatro líneas convierten un objetivo en un movimiento: detenerse dentro de la zona muerta; si no, recorrer la distancia, **pero nunca más rápido que `CPU_SPEED`**.

Todo lo que sabe el ordenador es lo que ve un humano: la posición de la pelota y hacia dónde se mueve. No predice dónde caerá la pelota (no refleja la trayectoria en las paredes): sigue la altura de la pelota a medida que llega, y por eso una pelota rápida e inclinada lo vence, y por eso la estrategia de un buen jugador contra él es la misma que contra una persona: «dale ángulo y acelérala».

Todo aquí es un número en un `#define`. Para tener un oponente más difícil, sube `CPU_SPEED`, baja `CPU_REACTION` y la probabilidad de `CPU_BLUNDER_ODDS`, y reduce `CPU_AIM_ERROR`; [Ideas para ampliarlo](#ideas-para-ampliarlo) sugiere convertirlos en niveles de dificultad.

### Dibujar a partir del estado

```c
// la imagen completa del estado actual (no cambia nada en el juego)
void game_draw( const Game* g )
{
    char text[ 48 ];

    // la sacudida: mientras dura, todo se dibuja unos píxeles desplazado, en una cantidad que se va apagando
    view_x = 0;
    view_y = 0;
    if( g->shake > 0 )
    {
        view_x = random_range( -g->shake, g->shake ) / 3;
        view_y = random_range( -g->shake, g->shake ) / 3;
    }

    clear_screen( COLOR_BACKGROUND );

    if( g->state == STATE_TITLE )
    {
        draw_court();
        draw_paddle( &g->paddle[ 0 ], COLOR_LEFT );
        draw_paddle( &g->paddle[ 1 ], COLOR_RIGHT );
        set_multiply_color( COLOR_TEXT );
        text_centered( 50, "PONG", 6 );
        for( int i = 0; i < 3; i++ )
        {
            set_multiply_color( i == g->menu ? COLOR_LEFT : COLOR_NET );
            text_centered( 176 + i * 42, menu_labels[ i ], 2 );
        }
        set_multiply_color( COLOR_TEXT );
        if( ( get_frame_counter() / 30 ) % 2 == 0 )
            text_centered( 322, "UP / DOWN choose, START plays", 1 );
        set_multiply_color( color_white );
    }
    else
    {
        draw_field( g );

        // la pelota se oculta mientras se muestra un punto, y parpadea mientras espera el saque
        if( g->state == STATE_PLAY || g->state == STATE_PAUSED ||
            ( g->state == STATE_SERVE && ( g->timer / 8 ) % 2 == 0 ) )
            draw_ball( &g->ball );
    }

    set_multiply_color( COLOR_TEXT );
    switch( g->state )
    {
        case STATE_PAUSED:
            dim_screen( 140 );
            set_multiply_color( COLOR_TEXT );
            text_centered( 150, "PAUSED", 4 );
            text_centered( 220, "START to resume", 1 );
            break;

        case STATE_GAME_OVER:
            dim_screen( 140 );
            set_multiply_color( COLOR_TEXT );
            strcpy( text, side_name( g, g->winner ) );
            strcat( text, g->players == 1 && g->winner == 0 ? " WIN!" : " WINS!" );
            if( g->players == 1 && g->winner == 1 )
                strcpy( text, "CPU WINS" );
            text_centered( 120, text, 4 );
            strcpy( text, "LONGEST RALLY: " );
            itoa( g->best_rally, text + strlen( text ), 10 );
            text_centered( 200, text, 2 );
            text_centered( 250, "START: title", 1 );
            break;

        default:
            break;
    }
    set_multiply_color( color_white );

    // el destello tras un punto: blanco, desvaneciéndose a lo largo de sus diez fotogramas
    if( g->flash > 0 )
        fill_rect( 0, 0, screen_width, screen_height, make_color_rgba( 255, 255, 255, g->flash * 8 ) );

    view_x = 0;
    view_y = 0;
}
```

`game_draw` también es una función con forma de `switch` sobre el estado, pero pequeña: la pista, los marcadores y las palas se dibujan en todos los estados salvo el título; la pelota solo se dibuja cuando debe verse (jugando, en pausa y en la mitad visible del parpadeo del saque); y las superposiciones (el mensaje de pausa, el mensaje de fin de partida) se dibujan al final, por encima de todo. Dibujar nunca cambia el juego. El texto de fin de partida, `"LEFT WINS!"`, `"CPU WINS"` y demás, se monta con `strcpy` y `strcat` en un búfer local a partir del nombre del ganador.

![La pantalla de título: PONG, las tres opciones con la actual iluminada](images/ch10-title.png)

![Un intercambio en la demo: un punto marcado, la pelota en vuelo entre las palas](images/ch10-rally.png)

## Paso 4: sonido, pausa y la sensación de un punto

`pong.c` es el paso 3 con tres añadidos, todos pequeños porque el diseño dejó un sitio para cada uno.

### Sonido

El gestor de sonido del [capítulo 9](09-sound.es.md#un-gestor-de-sonido) se copia como `sfx.h` y se recorta: desaparecen la música, los fundidos y la función auxiliar de duración del sonido, y la tabla contiene los cuatro efectos de este juego, cada uno en su propio canal para que un punto nunca corte un golpe de pala que todavía está sonando ([capítulo 9](09-sound.es.md#un-canal-para-cada-tipo-de-efecto)):

```c
const Effect effects[ FX_COUNT ] =
{
    [ FX_HIT   ] = { SND_HIT,   CH_HIT,   0.7, 0.06 },
    [ FX_WALL  ] = { SND_WALL,  CH_WALL,  0.6, 0.04 },
    [ FX_POINT ] = { SND_POINT, CH_SCORE, 0.8, 0.00 },
    [ FX_OVER  ] = { SND_OVER,  CH_SCORE, 0.8, 0.00 },
};
```

y un golpe recibe una pequeña **variación de tono** ([capítulo 9](09-sound.es.md#variación-de-tono)) para que un intercambio de cincuenta golpes no sean cincuenta pitidos idénticos. Las llamadas son de una línea cada una, en el sitio donde ocurre el evento: `sfx_play( FX_WALL )` donde `update_play` ve el evento de pared, `sfx_play( FX_HIT )` en el bucle de colisiones, y los sonidos de punto y de fin de partida en el código de entrada de `change_state`, así que suenan exactamente una vez por mucho que dure el estado. `main` llama a `sfx_init()` una vez.

### Pausa

START pausa y START reanuda. La pausa es un estado como los demás, con un campo extra, `paused_from`, para poder volver al que haya interrumpido, el saque o el juego:

```c
// ¿ha pedido la pausa un humano? El START del mando 1 siempre lo hace; el del mando 2, solo en un partido de dos jugadores.
int start_pressed( const Game* g )
{
    return pad_pressed( &g->pad[ 0 ], PAD_START ) ||
           ( g->players == 2 && pad_pressed( &g->pad[ 1 ], PAD_START ) );
}
```

```c
void update_paused( Game* g )
{
    if( start_pressed( g ) )
        change_state( g, g->paused_from );
}
```

Salir de la pausa pasa por `change_state` como cualquier otro cambio, y eso es una trampa: `change_state( g, STATE_PLAY )` es como *empieza* un intercambio, y entrar en el juego saca la pelota. Una versión temprana de este programa hacía exactamente eso en cada reanudación: la pelota perdía su velocidad, tomaba un nuevo ángulo aleatorio hacia el lado que recibió el último saque (a menudo de vuelta por donde había venido) y el contador del intercambio volvía a 0; una pausa durante el saque reiniciaba su cuenta atrás. Reanudar no es entrar, así que `change_state` se salta el trabajo de entrada del saque y del juego cuando el estado del que sale es `STATE_PAUSED` (las dos pruebas de su listado [de más arriba](#la-máquina-de-estados)); todo lo demás sobre la pelota y el temporizador simplemente se quedó donde estaba. La serpiente del [capítulo 11](11-tutorial-snake.es.md) hace lo mismo con su estado de juego.

`start_pressed` es una *pulsación* (`== 1`, [capítulo 8](08-input.es.md#mantenido-pulsado-soltado)), así que el START que pausa no puede también reanudar en el fotograma siguiente. START en el primer mando siempre pausa, así que también se puede pausar una demo; el START del segundo mando solo cuenta en un partido de dos jugadores. (En `STATE_PAUSED` no se ejecuta nada salvo la espera de START: la pelota, las palas y el temporizador del saque se quedan quietos. Un sonido que está sonando termina, que es el comportamiento correcto para un pitido).

### Un destello y una sacudida

Cuando se marca un punto, un poco de exageración ayuda al jugador a notar que ha pasado algo. El estado de punto pone dos contadores, `flash = 10` y `shake = 16`, y los va decrementando; `game_draw` los convierte en imágenes:

```c
    // la sacudida: mientras dura, todo se dibuja unos píxeles desplazado, en una cantidad que se va apagando
    view_x = 0;
    view_y = 0;
    if( g->shake > 0 )
    {
        view_x = random_range( -g->shake, g->shake ) / 3;
        view_y = random_range( -g->shake, g->shake ) / 3;
    }
```

```c
    // el destello tras un punto: blanco, desvaneciéndose a lo largo de sus diez fotogramas
    if( g->flash > 0 )
        fill_rect( 0, 0, screen_width, screen_height, make_color_rgba( 255, 255, 255, g->flash * 8 ) );
```

La **sacudida** es un desplazamiento aleatorio, de hasta un tercio del contador de sacudida restante, que se suma a todo lo que dibuja el fotograma: `put()` y `fill_rect()` suman `view_x` y `view_y` a cada coordenada, así que ninguna función de dibujo necesita saber nada de la sacudida. El contador es su propia envolvente, ya que el desplazamiento se reduce a medida que baja. El **destello** es un rectángulo blanco a pantalla completa cuyo alfa es `flash * 8`, la región de un píxel estirada sobre la pantalla: unos 80 de 255 en el primer fotograma, desvaneciéndose hasta nada. Ambos se ponen a 0 al final de `game_draw`, que es la excepción a «dibujar no cambia nada»: `view_x` y `view_y` son variables del lado del dibujo, que se fijan y se borran dentro de una misma llamada.

![El fotograma tras un punto: la pista destella en blanco y está ligeramente sacudida, el marcador ha cambiado, la pelota ha desaparecido](images/ch10-point.png)

![Dos jugadores: el mando 1 mantiene UP y el mando 2 mantiene DOWN, las palas en paredes opuestas](images/ch10-twoplayers.png)

![En pausa: la pista oscurecida, PAUSED encima](images/ch10-paused.png)

![El final de un partido contra el ordenador: el marcador final, tenue, detrás de CPU WINS y el intercambio más largo del partido](images/ch10-gameover.png)

## ¿De verdad se puede jugar? Un partido con guion

Un juego que compila no es un juego que se puede jugar. La comprobación es un *partido*: una ejecución con entradas programadas en un guion, con un resultado que puedes leer en sus capturas y, mejor aún, en lo que el juego *hizo*, que sus propios sonidos registran.

La **demo** es la prueba ideal, porque no necesita más entrada que «empezar»: dos jugadores controlados por el ordenador juegan hasta 7 sin ayuda. [`demo.script`](examples/pong/demo.script) tiene cuatro líneas:

```text
# la demo: ordenador contra ordenador. UP en el título da la vuelta hasta DEMO, START empieza.
0 connect 0 1
300 tap 0 up
310 tap 0 start
```

y `v32orun` puede ejecutar las mismas entradas con `-p` e imprimir lo que se le ordenó a la SPU (`-s`, como en el [capítulo 9](09-sound.es.md)). Un golpe de pala asigna el sonido 0 a un canal, un golpe en la pared el sonido 1, un punto el sonido 2 y el final del partido el sonido 3, así que contar asignaciones es contar eventos:

```sh
$ v32orun --bios $V32_BIOS --cart bin/pong.v32 -f 13000 -s \
      -p "300:Up=1;301:Up=-1;310:Start=1;311:Start=-1" \
    | awk '/ChannelAssignedSound = [0-9]/ { n[$5]++ } END { for( k in n ) print "sound", k, n[k] }'
sound 3 1
sound 2 11
sound 1 66
sound 0 74
```

El partido tiene **74 golpes de pala, 66 rebotes en las paredes, 11 puntos y exactamente un fin de partida**: hubo intercambios, las paredes y las palas hicieron rebotar la pelota, se marcaron puntos y el partido terminó una vez. Once puntos cuadran con un partido a 7: el ganador tiene 7 y el perdedor 4. Los fotogramas en los que se asignaron los sonidos de punto y de fin de partida muestran la máquina de estados en acción:

```sh
$ v32orun --bios $V32_BIOS --cart bin/pong.v32 -f 13000 -s -p "300:Up=1;301:Up=-1;310:Start=1;311:Start=-1" \
    | awk '/ChannelAssignedSound = [23]$/ { print $1, "sound", $5 }' | tail -3
F7994 sound 2
F9286 sound 2
F9376 sound 3
```

El último punto es en el fotograma 9 286 y el sonido de fin de partida llega 90 fotogramas después, en el 9 376: la congelación de `POINT_FRAMES`, tal como se diseñó.

Las **capturas de pantalla** comprueban el lado humano. (Son ejecuciones separadas de los scripts con `v32shot`: la semilla del partido sale del fotograma en el que se pulsa START, y los dos ejecutores entregan la pulsación con un fotograma de diferencia, así que los partidos difieren en los detalles). [`oneplayer.script`](examples/pong/oneplayer.script) empieza un partido de un jugador con el humano quieto, y las capturas de la ejecución muestran cómo cambia el marcador a medida que se marcan puntos (un destello en el fotograma 646 es el primero, un 1-0 para el lado del humano: la pelota pasó al ordenador), al ordenador ganando 7 a 2 hacia el fotograma 3 400, y la pantalla de fin de partida con el intercambio más largo. [`twoplayer.script`](examples/pong/twoplayer.script) usa los dos mandos (DOWN en el título selecciona dos jugadores), mueve cada pala y prueba la pausa con el START de un mando y la reanudación con el del otro. La captura de la pausa de arriba sale de él.

> [!TIP]
> Escribe el guion de la prueba *antes* de terminar la funcionalidad. [`pong2.script`](examples/pong/pong2.script) no tiene ninguna entrada, y una captura de su ejecución basta para ver las paredes y las colisiones con las palas funcionando mucho antes de que exista la puntuación. Una ejecución con guion que falla siempre de la misma forma es un error que puedes corregir; un error que reproduces jugando es uno que quizá no vuelvas a ver nunca.

## Lo que cuesta

El [capítulo 6](06-game-loop-and-timing.es.md#medir-desde-fuera-v32orun--b) midió fotogramas con `v32orun -b`; aquí se aplica al juego terminado, a lo largo de un partido de un jugador con una pausa en medio. Las cifras son ciclos por fotograma, sobre 250 000, en los fotogramas en los que el juego estaba en cada estado:

| Estado | Ciclos por fotograma (media) | Del presupuesto | Por qué |
|---|---|---|---|
| título | unos 4 000 | 1.6% | el texto del menú: cada carácter es un dibujo |
| saque | 2 363 | 0.9% | pista, palas, una pelota que parpadea, una pala del ordenador pensando |
| juego | 2 617 | 1.0% | lo mismo, más la pelota y las pruebas de colisión |
| en pausa | 3 405 | 1.4% | el dibujo del juego, más un rectángulo de oscurecimiento y el texto |
| el peor fotograma de toda la ejecución | 5 314 | 2.1% | un punto: la sacudida y el destello |

```sh
$ v32orun --bios $V32_BIOS --cart bin/pong.v32 -f 3500 -b -p "300:Start=1;301:Start=-1" | awk '/^FC/ && $2>=400 && $2<=402'
FC 400 2620 0
FC 401 2620 0
FC 402 2620 0
```

El juego completo, con floats, trigonometría, un jugador controlado por el ordenador y una máquina de estados, usa más o menos **el uno por ciento de la CPU**: la lógica es una parte pequeña de eso y el dibujo es la mayor parte. Un fotograma de juego son 20 comandos de dibujo: un borrado, las dos paredes, doce segmentos de red, dos dígitos, dos palas y la pelota. Lo último, en ciclos, es la razón de elegir floats y `cos` y `sin` en lugar de trucos de coma fija: nunca hubo un ciclo que ahorrar. Lo que la cifra *sí* dice es que el coste está en el **número de dibujos**, como en el capítulo 6, y ahí es donde hay que mirar primero si añades cosas al juego.

La **GPU** es el otro presupuesto ([capítulo 7](07-graphics.es.md#el-presupuesto-de-píxeles)). Contando píxeles con la aritmética de ese capítulo, un fotograma de juego es el borrado (640 x 360 = 230 400), dos paredes (7 680 cada una), la red (12 x 64), los dígitos (2 x 1 536), las palas (2 x 864) y la pelota (256): unos 251 600 píxeles, **el 12% de las nueve pantallas que la GPU da por fotograma**. El destello a pantalla completa y el oscurecimiento de la pausa son una pantalla más cada uno, 230 400 píxeles, y por eso son rectángulos estirados únicos y no muchos pequeños, y por eso son lo bastante baratos para usarlos sin miedo.

El cartucho ocupa unos 460 KB, y casi todo son recursos: la textura de 320 x 128 ocupa 164 KB y los cuatro sonidos 277 KB (cada muestra ocupa 4 bytes en el cartucho, así que el arpegio de fin de partida, de un segundo, ocupa 176 KB él solo); el programa son los 19 KB restantes. Si alguna vez importa el tamaño, los sonidos son donde ahorrar: más cortos, o a una frecuencia de muestreo menor ([capítulo 9](09-sound.es.md#lo-que-cuesta-el-sonido-rom)).

## Compílalo y ejecútalo

```sh
$ cd examples/pong
$ python3 make_assets.py           # solo para regenerar assets/: están incluidos en el repositorio
$ v32cc pong.c -o obj/pong.asm --rom-xml obj/pong.xml && ./Make.sh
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

`obj/pong.xml` es lo que `v32cc` dedujo de las indicaciones de `art.h` y `sounds.h` ([capítulo 4](04-the-build-pipeline.es.md#la-definición-de-la-rom-generada)):

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="pong" version="1.0" />
    <binary path="pong.vbin" />
    <textures>
        <texture path="pong.vtex" />
    </textures>
    <sounds>
        <sound path="hit.vsnd" />
        <sound path="wall.vsnd" />
        <sound path="point.vsnd" />
        <sound path="over.vsnd" />
    </sounds>
</rom-definition>
```

Juega a `bin/pong.v32` en el emulador de Vircon32. Controles: **UP / DOWN** mueven tu pala y eligen en el menú; **START** (o **A** en el título) empieza un partido, pausa y reanuda, y sale de la pantalla de fin de partida. Un segundo mando es el segundo jugador.

Ejecuta un script sin interfaz gráfica y toma capturas (los scripts conectan los mandos por sí mismos; los números de fotograma cuentan el logotipo de la BIOS, así que el primer fotograma del cartucho es más o menos el 250):

```sh
$ v32shot $V32_BIOS bin/pong.v32 twoplayer.script obj/t 440 910
frame 440 -> obj/t440.ppm
frame 910 -> obj/t910.ppm
```

Limpia la carpeta con `rm -rf obj bin Make.sh Make.bat`; lo que queda son los fuentes, `make_assets.py`, los recursos y los scripts.

## Ideas para ampliarlo

- **Niveles de dificultad.** `CPU_SPEED`, `CPU_REACTION`, `CPU_AIM_ERROR` y `CPU_BLUNDER_ODDS` son constantes. Conviértelos en campos de un pequeño struct `Difficulty`, una tabla `const` de tres filas (fácil, normal, difícil), y añade la opción al menú del título. El código del ordenador no cambia, solo de dónde salen sus números.
- **Efecto.** En `collide_ball_paddle`, suma al `vy` de salida parte del propio movimiento de la pala en este fotograma, para que una pala en movimiento «corte» la pelota. Necesitas la velocidad de la pala, lo que significa que `paddle_move` debería guardar el `dy` que aplicó.
- **Un ordenador que predice.** En lugar de seguir la altura de la pelota, calcula dónde cruzará la pelota la x de la pala, plegando la trayectoria en las paredes; un rebote es `y = FIELD_TOP + BALL_R + fmod( ... )` con un espejo. Úsalo solo en un nivel difícil, manteniendo el fallo y el error.
- **Música.** Añade una pista en bucle en `CH_MUSIC` con los fundidos del [capítulo 9](09-sound.es.md#cambios-de-escena-y-fundidos), que entre con un fundido al empezar un partido y salga con otro en el fin de partida.
- **Un récord en la tarjeta de memoria.** Guarda el intercambio más largo de todos los tiempos ([capítulo 13](13-data-tilemaps-and-saves.es.md)): `best_rally` ya se cuenta, y el [capítulo 11](11-tutorial-snake.es.md) muestra cómo guardar una puntuación.
- **Una colisión de barrido.** Sube `BALL_MAX_SPEED` por encima de 30 para que la pelota atraviese las palas; luego añade la prueba de barrido descrita [más arriba](#acelerar-y-por-qué-la-pelota-no-puede-atravesar-nada) y mira cómo deja de ocurrir.

---

← [9. Sonido](09-sound.es.md) · [Índice](README.es.md) · [11. Tutorial: Snake](11-tutorial-snake.es.md) →
