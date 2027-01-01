[English](12-tutorial-scroller.md) | **Español** | [Français](12-tutorial-scroller.fr.md)

# 12. Tutorial: un scroller

Pong tenía dos palas y una pelota; Snake, una lista que crecía sobre una cuadrícula. Un **shoot 'em up de desplazamiento lateral** (side-scroller) tiene un mundo más ancho que la pantalla y *decenas de cosas que aparecen y desaparecen*: disparos, platillos, tanques, balas enemigas, explosiones. Este capítulo construye uno, **Starfall**, en pasos que se compilan y se ejecutan cada uno, y dedica sus palabras a lo que el C puro hace natural en un juego así: **structs y arrays fijos de structs como pools** con un indicador `alive`, funciones que reciben un puntero a un pool o a una ranura, **tablas constantes en ROM** para las oleadas y el mapa de tiles, una **cámara** que no es más que un número, capas de **parallax**, un **mapa de tiles** que se lee como datos, cajas que se solapan, apuntar con un **vector normalizado**, un gestor de sonido con **música que se repite en bucle en su propio canal y se pausa con el juego**, y una máquina de estados para las pantallas.

Es el mismo juego que los scrollers en [C++](../v32cxx/15-tutorial-scroller.es.md), [Lua](../v32lua/12-tutorial-scroller.es.md) y [ensamblador](../v32as/13-tutorial-scroller.es.md): los números, las reglas, las pantallas, las oleadas, los gráficos y el sonido están acordados en [`starfall.md`](../starfall.es.md), y los archivos de gráficos y sonido son idénticos byte a byte a los de la versión en C++. Lo que cambia es la forma del código. No es una adaptación: no hay clases, ni llamadas virtuales, ni reserva dinámica de memoria, solo los datos y las funciones que trabajan con ellos.

Necesitas el [capítulo 6](06-game-loop-and-timing.es.md) (el fotograma y la máquina de estados), el [capítulo 7](07-graphics.es.md) (regiones y dibujo), el [capítulo 8](08-input.es.md) (el `Pad`) y el [capítulo 9](09-sound.es.md) (canales), además de los structs y los datos `const` del [capítulo 5](05-c-on-vircon32.es.md). El [capítulo 10](10-tutorial-pong.es.md) y el [capítulo 11](11-tutorial-snake.es.md) crearon los hábitos que se usan aquí (un struct para el estado, funciones que reciben un puntero a él, `change_state`) y no se vuelven a explicar. Los datos de los mapas y las oleadas se limitan a arrays `const` sencillos; el [capítulo 13](13-data-tilemaps-and-saves.es.md) profundiza en los datos en ROM, los datos `embedded` y los mapas de tiles. Todo está en [`examples/scroller/`](examples/scroller/README.es.md): de `scroller1.c` a `scroller8.c` son los pasos y [`scroller.c`](examples/scroller/scroller.c) es el juego terminado.

**Lo que se ejecutó.** Cada programa de aquí se compiló con v32cc `20270101-release`, se ensambló con v32as `20270101-release`, se empaquetó con el `packrom` oficial y se ejecutó en v32sim `20270101-release` con entradas de mando programadas (`--input=`), sin interfaz gráfica, tomando capturas en fotogramas elegidos; las imágenes de abajo son esas capturas. El sonido se comprobó con la traza de la SPU de v32sim (qué sonó, en qué canal, a qué volumen y en qué fotograma), no de oído.

## Contenido

- [Cómo leer este capítulo](#cómo-leer-este-capítulo)
- [El diseño](#el-diseño)
  - [Coordenadas y la cámara](#coordenadas-y-la-cámara)
  - [Por qué pools](#por-qué-pools)
  - [El modelo de datos](#el-modelo-de-datos)
- [Los recursos](#los-recursos)
- [Paso 1: la cámara y el fondo](#paso-1-la-cámara-y-el-fondo)
- [Paso 2: el suelo](#paso-2-el-suelo)
- [Paso 3: la nave](#paso-3-la-nave)
- [Paso 4: los disparos, y el primer pool](#paso-4-los-disparos-y-el-primer-pool)
- [Paso 5: niveles como datos, oleadas y drones](#paso-5-niveles-como-datos-oleadas-y-drones)
- [Paso 6: tanques que se apoyan en el suelo](#paso-6-tanques-que-se-apoyan-en-el-suelo)
- [Paso 7: colisiones y daño](#paso-7-colisiones-y-daño)
- [Paso 8: sonido y música](#paso-8-sonido-y-música)
- [Paso 9: pantallas, pausa y el final](#paso-9-pantallas-pausa-y-el-final)
- [Cuatro lecciones de C](#cuatro-lecciones-de-c)
- [Comprobarlo frente a starfall.md](#comprobarlo-frente-a-starfallmd)
- [Lo que cuesta](#lo-que-cuesta)
- [El programa terminado](#el-programa-terminado)
- [Compílalo](#compílalo)
- [Ideas para ampliarlo](#ideas-para-ampliarlo)

## Cómo leer este capítulo

| Archivo | Qué es |
|---|---|
| `scroller1.c` | paso 1: la cámara y dos capas de parallax |
| `scroller2.c` | paso 2: el mapa de tiles en ROM, `solid()`, `ground_top()`, dibujar solo los tiles que están en pantalla; una sonda para probarlos |
| `scroller3.c` | paso 3: la nave |
| `scroller4.c` | paso 4: los disparos, y el pool |
| `scroller5.c` | paso 5: `levels.h`, oleadas, drones |
| `scroller6.c` | paso 6: tanques y disparos enemigos |
| `scroller7.c` | paso 7: colisiones, daño, explosiones, vidas, puntuación, HUD: el juego completo en un nivel, sin sonido |
| `scroller8.c` | paso 8: sonido y música |
| `scroller.c` | paso 9, el juego terminado: el título, la pausa, el nivel 2, la pantalla final |
| `levels.h` | los dos niveles: velocidad de desplazamiento y oleadas, como tablas `const` |
| `art.h`, `pad.h`, `sfx.h`, `sounds.h` | texturas y funciones auxiliares de dibujo; el `Pad` del [capítulo 8](08-input.es.md); el gestor de sonido del [capítulo 9](09-sound.es.md), adaptado; las cinco indicaciones de sonido |
| `make_assets.py` | escribe las imágenes, los sonidos y tres cabeceras generadas |
| `layouts.c` | no forma parte del juego: el pequeño programa que hay detrás de [Cuatro lecciones de C](#cuatro-lecciones-de-c) |

Los pasos son acumulativos, y un listado es código *nuevo o modificado*, recortado del archivo de ese paso. Compila uno como antes; `Make.sh` se reescribe para cada programa, así que compila y ejecuta los pasos de uno en uno ([capítulo 10](10-tutorial-pong.es.md#cómo-leer-este-capítulo)):

```sh
$ cd examples/scroller
$ python3 -I make_assets.py                     # solo para regenerar assets/: están incluidos en el repositorio
$ mkdir -p obj
$ v32cc scroller4.c -o obj/scroller4.asm --rom-xml obj/scroller4.xml && ./Make.sh
$ ls bin
scroller4.v32  scroller4Opt.v32
```

## El diseño

### Coordenadas y la cámara

El mundo son 100 columnas de tiles de 40 píxeles: **4000 píxeles de ancho y 360 de alto**, que es la altura de la pantalla, así que no hay desplazamiento vertical. La **cámara** es un solo `float`: la x de mundo del borde izquierdo de la pantalla. Empieza en 0 y avanza hacia la derecha a la velocidad de desplazamiento del nivel en cada fotograma hasta llegar a 4000 - 640 = 3360.

```text
world x:   0                    camera                camera + 640                      4000
           |----------------------|=====================|-------------------------------|
                                   the screen: what is drawn
 screen x = world x - camera       (a thing at world x = camera + 100 is drawn at x = 100)
```

Todo lo que existe tiene una posición en el **mundo**, y la lógica del juego nunca menciona la pantalla. Solo el código de dibujo resta la cámara: `( int )( x - camera )`. Esa única regla elimina toda una clase de errores (un disparo que «se mueve con la cámara» y por tanto nunca llega), y hace que cambiar la cámara sea barato: la nave va montada en ella (su velocidad es la de la cámara más la del jugador), los tanques están quietos en el mundo y la pantalla se desliza por delante de ellos. Las posiciones son floats porque las velocidades no son enteras: la cámara avanza 1.5 píxeles por fotograma, un tanque 0.4. El cast `(int)` al final de cada dibujo trunca, igual que en la versión en C++.

### Por qué pools

Los disparos, los drones, los tanques, los disparos enemigos y las explosiones aparecen y desaparecen todo el tiempo. En el dialecto estándar no hay `malloc` (y con la biblioteca de C tampoco lo querrías aquí): la respuesta habitual es un **pool**, un array fijo de structs con un indicador `alive`. Una cosa nueva ocupa la primera ranura que no está viva; una cosa que se va devuelve su ranura borrando el indicador. El array se reserva una sola vez, como parte de un struct, y nunca se mueve; un bucle sobre él es un `for` y un `if( !alive ) continue`.

| Pool | Ranuras | Qué pasa cuando está lleno |
|---|---|---|
| disparos | 24 | el disparo no sale |
| drones | 12 | se omite el resto de la oleada |
| tanques | 6 | se omite el resto de la oleada |
| disparos enemigos | 12 | el tanque no dispara (y lo vuelve a intentar en el siguiente fotograma) |
| explosiones | 12 | la explosión no se dibuja (su sonido sí suena) |

Los tamaños son los de `starfall.md`, y son garantías además de límites: el mundo entero ocupa **333 palabras** (el compilador pliega `sizeof( World )` en una constante) y se borra con un solo `memset` al principio de un nivel.

```mermaid
flowchart TD
    main["main: game_update, game_draw, end_frame"] --> gu[game_update]
    main --> gd[game_draw]
    gu --> up[update_play]
    up --> wu[world_update]
    wu --> cam[camera_update]
    wu --> wv[waves_update]
    wu --> mv["ship / tanks / drones / shots / enemy shots / blasts _update"]
    wu --> co[world_collide]
    gd --> wd[world_draw]
    wd --> dr["fondo, suelo, los pools, nave, HUD"]
```

### El modelo de datos

| Cosa | Tipo | Qué contiene |
|---|---|---|
| `Ship`, `Shot`, `Drone`, `Tank`, `EnemyShot`, `Blast` | structs | una ranura de un pool: `alive`, la posición y lo que solo necesita ese tipo (`hp`, `flash`, `reload`, `age`...) |
| `World` | struct | un nivel en juego: la cámara, el nivel, la puntuación y las vidas, la fase y su temporizador, la nave y todos los pools |
| `Wave`, `Level` | structs en tablas `const` | cuándo y qué lanzar; mapa, velocidad, oleadas |
| `Game` | struct | lo que sobrevive a un nivel: el estado, el mando, la cámara del título, el número de nivel, el indicador de pausa |
| `find_free`, `FREE_SLOT` | función y macro | la primera ranura libre de cualquier pool |
| `*_spawn`, `*_update`, `*_draw`, `*_hit` | funciones sobre `World*` | lo que hace cada tipo; nunca recurren a una variable global |
| `solid`, `ground_top`, `tile_at` | funciones sobre un `TileMap` | el suelo como pregunta |

Hay **un struct por tipo**, no un struct para todo. Un disparo ocupa tres palabras y un tanque siete; una sola `Entity` gorda con todos los miembros desperdiciaría la mayor parte de sus palabras en cada ranura y ocultaría qué campos usa cada tipo. El precio es que los cinco pools no pueden compartir bucles, y las lecciones del final dicen lo que eso cuesta (poco) y dónde se nota (en `find_free`).

## Los recursos

El juego tiene dos texturas y cinco sonidos, generados por [`make_assets.py`](examples/scroller/make_assets.py), que es el script de la versión en C++ con solo su salida cambiada: `sheet.png` (256 x 256: tres tiles de terreno, los tres fotogramas de la llama de la nave, dos drones, dos tanques, los dos tipos de disparo, cinco fotogramas de explosión, el icono de vida) y `backdrop.png` (640 x 500: las estrellas, 640 x 360, encima de las montañas, 640 x 140). Todos los archivos son **idénticos, byte a byte**, a los de C++ (comprobado con `cmp`). El script también escribe tres **cabeceras generadas**, para que las imágenes y el código no puedan desincronizarse. [`layout.h`](examples/scroller/assets/layout.h) contiene los números de región y las tablas de regiones:

```c
#define MAP_ROWS     9        // filas de cada mapa
#define MAP_COLS     100      // columnas de cada mapa
#define TILE         40       // un tile es de 40 x 40 píxeles

#define SHEET_REGIONS 18
enum SheetRegion
{
    R_GRASS = 1,
    R_DIRT = 2,
    R_ROCK = 3,
    R_SHIP0 = 4,
    R_SHIP1 = 5,
    R_SHIP2 = 6,
    R_DRONE0 = 7,
    R_DRONE1 = 8,
    R_TANK0 = 9,
    R_TANK1 = 10,
    R_SHOT = 11,
    R_ENEMYSHOT = 12,
    R_BOOM0 = 13,
    R_BOOM1 = 14,
    R_BOOM2 = 15,
    R_BOOM3 = 16,
    R_BOOM4 = 17,
    R_LIFE = 18
};
```
```c
const RegionDef sheet_regions[ SHEET_REGIONS + 1 ] =
{
    [ R_GRASS ] = { 0, 0, 39, 39, 0, 0 },
    [ R_DIRT ] = { 40, 0, 79, 39, 40, 0 },
    [ R_ROCK ] = { 80, 0, 119, 39, 80, 0 },
    [ R_SHIP0 ] = { 0, 40, 39, 63, 20, 52 },
    [ R_SHIP1 ] = { 40, 40, 79, 63, 60, 52 },
```

Los números empiezan en 1, como en la versión en C++, así que la entrada 0 de cada tabla no se usa. El punto de anclaje de una región se da en coordenadas de **textura**, como lo quiere `define_region` ([capítulo 7](07-graphics.es.md#regiones-y-puntos-de-anclaje)): la nave 0 es el rectángulo de (0, 40) a (39, 63) con su anclaje en (20, 52), su centro. El anclaje de cada sprite es su centro, así que una cosa se dibuja *en su posición*; los anclajes de los tiles de terreno son sus esquinas superiores izquierdas. `terrain1.h` y `terrain2.h` contienen los mapas, una cadena por fila:

```c
const char* const terrain1[ MAP_ROWS ] =
{
    ".........................RRRRRRRRRRRRRRRRRRRRRRRRR.....RRRR.....RR.......RRRRRR.....................",
    "............................RR......................................................................",
```
```text
   ...  (seven more rows of 100 characters: '.' empty, '=' grass, '#' dirt, 'R' rock; the last has the ground)
```

> [!NOTE]
> Los tamaños son `#define` (`MAP_ROWS`, `SHEET_REGIONS`...), nunca `const int`. v32cc, como C, no acepta un objeto `const` donde se necesita una constante: `int a[ N ];` o `int b = N * 2;` con `const int N = 4;` dan el error *"'N' is a const object, not a constant expression in C: use a #define or an enum constant"* ([capítulo 5](05-c-on-vircon32.es.md#en-qué-se-diferencian-los-dos), [capítulo 16](16-replacing-the-stock-compiler.es.md#dónde-se-diferencian-el-dialecto-estándar-y-c)). El compilador estándar permitía las dos cosas; los comentarios del scroller en C++ dicen lo mismo. `const char* const terrain1[ MAP_ROWS ]` es un array de punteros a cadenas, todo ello `const`, así que todo vive en ROM ([capítulo 5](05-c-on-vircon32.es.md#const-la-rom-y-dónde-viven-los-datos)): leer un tile son dos cargas, `map[ row ][ col ]`.

Las cabeceras son lo que incluye el [`art.h`](examples/scroller/art.h) de los programas: declara `RegionDef`, incluye el `layout.h` generado y proporciona `define_regions()` (un bucle sobre cada tabla), `put()` y `put_tinted()` para los sprites y `text_at()`, `text_centered()`, `text_right()` y `number_at()` para la fuente de la BIOS en cualquier tamaño y color.

## Paso 1: la cámara y el fondo

[`scroller1.c`](examples/scroller/scroller1.c) tiene un `World` con un solo miembro, la cámara, y un bucle que la mueve. Dos capas de fondo se dibujan a una fracción de la cámara: las estrellas (factor 0.1, parte superior en y = 0) y las montañas (factor 0.35, parte superior en y = 220). Cuanto más lejos está una capa, menos se mueve, y eso es todo lo que es el *parallax*.

```c
// un fotograma de lógica: la cámara avanza a la derecha, y vuelve al principio al final del mundo
void world_update( World* w )
{
    w->camera += SCROLL_SPEED;
    if( w->camera >= CAMERA_END )
        w->camera = 0;
}

// dibuja una imagen del fondo, desplazada a la izquierda según su parte de la cámara. La imagen mide 640 de ancho y
// se repite: cuando el desplazamiento es mayor que 0, una segunda copia rellena el hueco de la derecha
void draw_layer( int region, int top, float factor, float camera )
{
    int offset = ( int )( camera * factor ) % LAYER_W;      // 0 .. 639

    select_texture( TEX_BACKDROP );
    select_region( region );
    draw_region_at( -offset, top );
    if( offset > 0 )
        draw_region_at( LAYER_W - offset, top );
}
```

Una imagen de 640 píxeles de ancho, desplazada `offset` a la izquierda, deja un hueco de `offset` píxeles en su borde derecho; una segunda copia dibujada en `640 - offset` lo rellena, y cuando el desplazamiento es 0 no hay nada que rellenar. El desplazamiento es la parte entera en píxeles de `camera * factor`, módulo 640, así que da la vuelta sin costuras: las montañas se dibujan a partir de senoides de ciclos completos precisamente por eso. Al final del mundo, este paso vuelve a empezar desde 0, para que puedas ver cómo se repiten las capas; a partir del paso 3 la cámara se detiene ahí.

> [!TIP]
> Un dibujo cuesta el **tamaño de su región**, esté o no en pantalla ([capítulo 7](07-graphics.es.md#el-presupuesto-de-píxeles)). Las estrellas son de 640 x 360 y, siempre que el desplazamiento no es 0, se dibujan dos veces: 460 800 píxeles, una quinta parte del presupuesto de la GPU, para un fondo. Es lo más caro del juego y [Lo que cuesta](#lo-que-cuesta) lo mide.

## Paso 2: el suelo

[`scroller2.c`](examples/scroller/scroller2.c) añade el mapa de tiles y tres pequeñas funciones que lo convierten en preguntas.

```c
// el carácter de tile en una columna y fila del mapa; '.' (vacío) fuera de él
char tile_at( TileMap map, int col, int row )
{
    if( col < 0 || col >= MAP_COLS || row < 0 || row >= MAP_ROWS )
        return '.';
    return map[ row ][ col ];
}

// ¿está el punto de mundo (x, y) dentro de un tile que no está vacío?
int solid( TileMap map, float x, float y )
{
    return tile_at( map, ( int )x / TILE, ( int )y / TILE ) != '.';
}

// la y de la parte superior del suelo en una columna: el primer tile de hierba desde arriba, o el fondo del
// mundo (MAP_ROWS * TILE = 360) cuando la columna no tiene hierba
int ground_top( TileMap map, int col )
{
    for( int row = 0; row < MAP_ROWS; row++ )
    {
        if( tile_at( map, col, row ) == '=' )
            return row * TILE;
    }
    return MAP_ROWS * TILE;
}
```

`solid( x, y )` es «¿está el punto de mundo dentro de un tile que no está vacío?», y `tile_at` devuelve `'.'` fuera del mapa, así que nada es sólido más allá de los bordes. (`( int )x / TILE` trunca hacia cero, así que un punto justo a la izquierda del mapa, x = -10, está en la columna 0, no en la -1; nada del juego va ahí). `ground_top( column )` es la y del primer tile de hierba desde arriba, la superficie del suelo, o 360 para una columna que no tiene ninguno.

Dibujar el suelo es la otra mitad. El mapa tiene 100 columnas y la pantalla muestra 17 (16 tiles enteros más parte de otro, sea cual sea la fracción de la cámara), así que el bucle solo recorre esas y se salta los tiles vacíos; obtiene la cadena de cada fila una sola vez, fuera del bucle interior:

```c
// dibuja el suelo: solo las columnas que están en pantalla, y solo los tiles que no están vacíos
void draw_ground( TileMap map, float camera )
{
    int cam_x = ( int )camera;
    int first = cam_x / TILE;
    int last = first + screen_width / TILE;     // 16 columnas más allá: 17 cubren la pantalla con cualquier desplazamiento

    if( last >= MAP_COLS )
        last = MAP_COLS - 1;

    select_texture( TEX_SHEET );
    for( int row = 0; row < MAP_ROWS; row++ )
    {
        const char* line = map[ row ];
        int y = row * TILE;

        for( int col = first; col <= last; col++ )
        {
            char tile = line[ col ];

            if( tile == '.' )
                continue;
            select_region( tile == '=' ? R_GRASS : tile == '#' ? R_DIRT : R_ROCK );
            draw_region_at( col * TILE - cam_x, y );
        }
    }
}
```

El programa tiene una **sonda**, el punto rojo, que la cruceta mueve por la pantalla. El texto dice si el punto que hay debajo es `SOLID` o `EMPTY`, y un icono de vida se coloca sobre la parte superior del suelo en la columna de la sonda:

![Paso 2: el suelo desplazándose, la sonda (un punto rojo) por encima del suelo, el texto EMPTY y GROUND TOP 320](images/ch12-step2-probe.png)

Lleva la sonda dentro de la hierba y el texto cambia; muévela sobre el terreno bajo y el icono baja a y = 320, un tile por encima del fondo. Esta es la única prueba del mapa que necesita el resto del juego, y `solid` y `ground_top` son todo lo que preguntan el tanque, el disparo y la nave.

## Paso 3: la nave

[`scroller3.c`](examples/scroller/scroller3.c) cambia la sonda por la nave: un struct, una función de aparición, una actualización y cinco puntos de su contorno que no deben estar dentro del suelo.

```c
typedef struct
{
    int   alive;            // 1 mientras vuela
    float x, y;             // el centro, en píxeles de mundo
    int   protection;       // fotogramas de protección que quedan: no la pueden alcanzar, y parpadea
    int   anim;             // contador de fotogramas de la llama
} Ship;
```
```c
// pone la nave en su posición inicial, relativa a la cámara, protegida durante un rato
void ship_spawn( World* w )
{
    w->ship = ( Ship ){ .alive = 1, .x = w->camera + SHIP_START_X, .y = SHIP_START_Y, .protection = SHIP_PROTECTION };
}

// hace volar la nave: la velocidad de la cámara más la del jugador, sin salir de la pantalla
void ship_update( World* w, const Pad* pad )
{
    Ship* s = &w->ship;
    int dx, dy;

    pad_direction( pad, &dx, &dy );
    s->x += SCROLL_SPEED + dx * SHIP_SPEED;         // va montada en la cámara, y se mueve encima de ella
    s->y += dy * SHIP_SPEED;

    if( s->x < w->camera + SHIP_MARGIN_X )                s->x = w->camera + SHIP_MARGIN_X;
    if( s->x > w->camera + screen_width - SHIP_MARGIN_X ) s->x = w->camera + screen_width - SHIP_MARGIN_X;
    if( s->y < SHIP_MIN_Y )                               s->y = SHIP_MIN_Y;
    if( s->y > SHIP_MAX_Y )                               s->y = SHIP_MAX_Y;

    s->anim = ( s->anim + 1 ) % ( SHIP_FRAMES * SHIP_FRAME_TICKS );
    if( s->protection > 0 )
        s->protection--;
}

// ¿está alguno de los cinco puntos del contorno de la nave dentro de un tile sólido?
int ship_in_terrain( const World* w )
{
    float x = w->ship.x;
    float y = w->ship.y;

    return solid( w->map, x + 18, y ) || solid( w->map, x - 18, y - 8 ) || solid( w->map, x - 18, y + 8 ) ||
           solid( w->map, x, y + 11 ) || solid( w->map, x, y - 11 );
}

// la nave ha sido alcanzada: vuelve al principio, protegida. No pasa nada mientras está protegida.
void ship_hit( World* w )
{
    if( !w->ship.alive || w->ship.protection > 0 )
        return;
    w->hits++;
    ship_spawn( w );
}
```

* **Va montada en la cámara.** Su velocidad es la de desplazamiento más los 3 píxeles por fotograma del jugador en cada dirección: con la cruceta suelta mantiene su sitio en la pantalla, y con LEFT se va quedando atrás. Los límites son 24 píxeles desde los lados de la pantalla y de 20 a 340 en vertical. Al final del mundo la cámara se detiene y la nave sigue apretándose contra el límite derecho.
* **Un literal de struct como aparición.** `( Ship ){ .alive = 1, .x = ..., .y = ..., .protection = 120 }` construye el struct entero con todos los demás miembros a cero y lo copia sobre el anterior, y por eso al reaparecer se olvidan el tiempo de recarga y el fotograma de la llama sin una línea para cada uno. El compilador construye el temporal en la pila, lo pone a cero y lo copia ([más abajo](#cuatro-lecciones-de-c)).
* **La protección** cuenta hacia atrás desde 120 fotogramas; la nave solo se dibuja mientras `( protection / 4 ) % 2 == 0`, así que parpadea cuatro fotogramas sí y cuatro no, y con 0 siempre se dibuja.
* **El suelo hace daño.** `ship_in_terrain` prueba cinco puntos (el morro, las dos esquinas de la cola, la panza y el lomo), que son el contorno de la nave y no su caja: puede volar muy cerca del suelo. En este paso un impacto solo se cuenta (`HITS`) y devuelve la nave al principio; el paso 7 lo convierte en una vida.

## Paso 4: los disparos, y el primer pool

[`scroller4.c`](examples/scroller/scroller4.c) añade los disparos del jugador, y con ellos el primer pool. Ocupar una ranura es igual en todos los pools, así que hay una sola función para ello:

```c
// el índice de la primera ranura libre de un pool, o -1 cuando todas las ranuras están vivas. Un pool es un array de structs
// que tienen cada uno un miembro `alive`: `alive` apunta al indicador de la primera ranura, y el indicador de la siguiente ranura está
// `stride` palabras más allá (el tamaño de un struct, que en esta máquina cuenta palabras, es exactamente eso)
int find_free( const int* alive, int count, int stride )
{
    for( int i = 0; i < count; i++ )
    {
        if( !alive[ i * stride ] )
            return i;
    }
    return -1;
}

// find_free para un pool entero: su primer indicador, su longitud y el tamaño de una ranura
#define FREE_SLOT( pool )  find_free( &( pool )[ 0 ].alive, sizeof( pool ) / sizeof( ( pool )[ 0 ] ), sizeof( ( pool )[ 0 ] ) )
```

Un pool es un array de structs que tienen cada uno un miembro `alive`. `find_free` recibe la dirección del indicador de la primera ranura, el número de ranuras y el **paso** (*stride*), la distancia en palabras del indicador de una ranura al de la siguiente, que es exactamente el `sizeof` de una ranura, porque en esta máquina `sizeof` cuenta palabras ([capítulo 5](05-c-on-vircon32.es.md#la-máquina-de-palabras)). La macro rellena los tres a partir del propio array, así que `FREE_SLOT( w->shots )` es correcto para cualquier pool y no se le puede dar una longitud equivocada. (El compilador pliega `sizeof( pool ) / sizeof( ( pool )[ 0 ] )`: el punto de llamada carga las constantes 24 y 3). El precio es que depende de la disposición del struct: es una convención, `alive` tiene que ser un `int`, y un pool que no la siga se comportará mal sin ningún aviso. La alternativa sencilla es un bucle de tres líneas por pool; con cinco pools, gana el compartido.

```c
// lanza uno de los disparos del jugador desde (x, y); con todas las ranuras vivas no hace nada
void shot_fire( World* w, float x, float y )
{
    int i = FREE_SLOT( w->shots );

    if( i >= 0 )
        w->shots[ i ] = ( Shot ){ .alive = 1, .x = x, .y = y };
}

// mueve todos los disparos; uno que ha salido de la pantalla por la derecha, o está dentro del suelo, desaparece
void shots_update( World* w )
{
    for( int i = 0; i < MAX_SHOTS; i++ )
    {
        Shot* s = &w->shots[ i ];

        if( !s->alive )
            continue;
        s->x += SHOT_SPEED + SCROLL_SPEED;
        if( s->x > w->camera + screen_width + 20 || solid( w->map, s->x, s->y ) )
            s->alive = 0;
    }
}
```

Un disparo se crea con el mismo literal compuesto que la nave. Se mueve `7 + scroll` píxeles por fotograma, más rápido que la cámara, y muere cuando sobrepasa en 20 píxeles el borde derecho de la pantalla o cuando su centro está en un tile sólido. La nave dispara mientras se mantiene A y su tiempo de recarga es 0, un disparo cada 7 fotogramas, 8.6 por segundo:

```c
    if( s->cooldown > 0 )
        s->cooldown--;
    if( pad_held( pad, PAD_A ) && s->cooldown == 0 )
    {
        shot_fire( w, s->x + SHIP_MUZZLE_X, s->y );
        s->cooldown = SHIP_COOLDOWN;
    }
```

El dibujo se salta lo que no se puede ver. `on_screen` es una prueba de dos comparaciones, aplicada antes de cada `put`:

```c
// ¿está en la pantalla algo centrado en la x de mundo, de `half` píxeles de ancho a cada lado?
int on_screen( const World* w, float x, float half )
{
    return x + half > w->camera && x - half < w->camera + screen_width;
}

// dibuja los disparos que están en la pantalla
void shots_draw( const World* w )
{
    for( int i = 0; i < MAX_SHOTS; i++ )
    {
        const Shot* s = &w->shots[ i ];

        if( s->alive && on_screen( w, s->x, SHOT_HALF_W + 4 ) )
            put( R_SHOT, ( int )( s->x - w->camera ), ( int )s->y );
    }
}
```

## Paso 5: niveles como datos, oleadas y drones

Un nivel es un mapa, una velocidad de desplazamiento y una lista de oleadas, y el código del juego nunca debería mencionar un nivel concreto. [`levels.h`](examples/scroller/levels.h) los guarda como tablas `const`:

```c
enum Kind { KIND_DRONE, KIND_TANK };

// "Cuando el borde derecho de la pantalla (más un poco) llegue a la x de mundo, lanza `count` enemigos de este
// tipo, el primero en x y los demás `gap` píxeles más a la derecha, a la altura y." Un tanque ignora y:
// se apoya en el suelo esté donde esté.
typedef struct
{
    int x;
    int kind;
    int count;
    int y;
    int gap;
} Wave;
```

Las oleadas están ordenadas por x, y cada tabla **termina con un centinela**, una oleada cuya x es -1, que ninguna oleada real tiene; así la tabla no necesita longitud, y un bucle puede detenerse en él:

```c
const Wave level1_waves[] =
{
    {  700, KIND_DRONE, 4, 150,  50 },
    { 1000, KIND_DRONE, 3, 120,  60 },
    { 1150, KIND_TANK,  1,   0,   0 },
```
```text
    ...   (ten more waves)
    {   -1, 0,          0,   0,   0 },      // el final de la tabla
};
```

A continuación vienen un nivel y la tabla de niveles:

```c
// un nivel: su nombre para el HUD, su mapa, lo rápido que se mueve la cámara, sus oleadas
typedef struct
{
    const char* name;
    TileMap     map;
    float       scroll;         // velocidad de la cámara, en píxeles de mundo por fotograma
    const Wave* waves;
} Level;

#define LEVEL_COUNT  2

const Level levels[ LEVEL_COUNT ] =
{
    { "SECTOR 1", terrain1, 1.5, level1_waves },
    { "SECTOR 2", terrain2, 2.0, level2_waves },
};
```

Todo es `const`, así que está en ROM: `levels[ 1 ].waves` es un puntero a ROM y `levels[ 1 ].map` un puntero al segundo mapa. Dos niveles son dos filas de datos; un tercero sería otra fila y su tabla.

`world_start` borra el mundo y lo apunta a un nivel, y las oleadas se lanzan a medida que avanza la cámara:

```c
// lanza todas las oleadas que tocan: la tabla está ordenada, así que solo hay que preguntar por la siguiente
void waves_update( World* w )
{
    const Wave* wave = &w->level->waves[ w->next_wave ];

    while( wave->x >= 0 && w->camera + screen_width + WAVE_LEAD >= wave->x )
    {
        launch( w, wave );
        w->next_wave++;
        wave = &w->level->waves[ w->next_wave ];
    }
}

// lanza los enemigos de una oleada: `count` de ellos, separados `gap` píxeles, el primero en la x de la oleada
void launch( World* w, const Wave* wave )
{
    for( int i = 0; i < wave->count; i++ )
    {
        float x = wave->x + i * wave->gap;

        if( !drone_spawn( w, x, wave->y ) )
            break;                                  // no hay ranura libre: se omite el resto de la oleada
    }
}

// pone el mundo al principio de un nivel
void world_start( World* w, int level )
{
    memset( w, 0, sizeof( World ) );
    w->level = &levels[ level ];
    w->map = w->level->map;
    w->scroll = w->level->scroll;
    ship_spawn( w );
}
```

`waves_update` solo pregunta por la oleada **siguiente** (la tabla está ordenada), y lanza en un mismo fotograma todas las oleadas que tocan (dos oleadas del nivel 2 comparten x = 2300). `launch` coloca `count` enemigos separados `gap` píxeles y se detiene en cuanto encuentra un pool lleno. Una oleada se lanza cuando el borde derecho de la pantalla más 60 llega a su x, así que sus enemigos empiezan justo fuera de la pantalla.

El dron es el primer enemigo: un struct con una altura base, una fase y un contador de animación.

```c
// lanza un dron en (x, y). Devuelve 0, sin hacer nada, si todas las ranuras están vivas.
int drone_spawn( World* w, float x, float y )
{
    int i = FREE_SLOT( w->drones );

    if( i < 0 )
        return 0;
    w->drones[ i ] = ( Drone ){ .alive = 1, .x = x, .y = y, .base_y = y, .phase = x * DRONE_PHASE_SKEW };
    return 1;
}

// mueve cada dron a lo largo de su onda; uno que se ha quedado detrás de la cámara desaparece
void drones_update( World* w )
{
    for( int i = 0; i < MAX_DRONES; i++ )
    {
        Drone* d = &w->drones[ i ];

        if( !d->alive )
            continue;
        d->phase += DRONE_PHASE_STEP;               // antes de usarla: el primer fotograma ya va un paso por delante
        d->x -= DRONE_SPEED;
        d->y = d->base_y + DRONE_AMPLITUDE * sin( d->phase );
        d->anim = ( d->anim + 1 ) % ( DRONE_FRAMES * DRONE_FRAME_TICKS );
        if( d->x < w->camera - 40 )
            d->alive = 0;
    }
}
```

La fase empieza en `x * 0.02`, así que los drones en fila van desacompasados, y crece 0.07 en cada fotograma *antes* de usarse; la altura es `base_y + 32 * sin( phase )`. `sin` es una sola instrucción de la máquina, y la función de `math.h` simplemente la envuelve. Un dron desaparece cuando está 40 píxeles por detrás de la cámara.

## Paso 6: tanques que se apoyan en el suelo

[`scroller6.c`](examples/scroller/scroller6.c) añade el tanque y el disparo del tanque. Fíjate en la línea que importa:

```c
// mueve cada tanque: sigue el suelo, dispara cuando puede, y desaparece cuando queda detrás de la cámara
void tanks_update( World* w )
{
    for( int i = 0; i < MAX_TANKS; i++ )
    {
        Tank* t = &w->tanks[ i ];

        if( !t->alive )
            continue;
        t->x -= TANK_SPEED;
        t->y = ground_top( w->map, ( int )t->x / TILE ) - TANK_HALF_H;      // sobre el suelo, en cada fotograma
        t->anim = ( t->anim + 1 ) % ( TANK_FRAMES * TANK_FRAME_TICKS );

        if( t->reload > 0 )
            t->reload--;
        if( t->reload == 0 && w->ship.alive && t->x - w->ship.x > TANK_RANGE &&
            t->x > w->camera && t->x < w->camera + screen_width )
        {
            enemy_fire( w, t->x, t->y - TANK_MUZZLE_Y, w->ship.x - t->x, w->ship.y - t->y );
            t->reload = TANK_RELOAD;
        }
        if( t->x < w->camera - 60 )
            t->alive = 0;
    }
}
```

**`t->y = ground_top( ... ) - TANK_HALF_H` se ejecuta en cada fotograma.** La altura del tanque no se guarda al aparecer y se deja así; se *deriva* del mapa, de la columna que hay bajo el tanque, en cada fotograma. (`tank_spawn` ni siquiera recibe una y: la y de un tanque en la tabla de oleadas se ignora). La razón está en los números. El tanque se mueve 0.4 píxeles por fotograma, así que cruza un tile de 40 píxeles en 100 fotogramas; el suelo es una escalera, y allí donde sube o baja un tile, el tanque tiene que subir o bajar con él. Una y calculada una sola vez al aparecer sería correcta para exactamente una columna: el tanque flotaría sobre un valle y se hundiría en una colina. Una y calculada en cada fotograma es correcta esté donde esté el tanque, sea cual sea el mapa, y el mapa son datos a los que nunca hay que contarles nada de los tanques. Es otra vez la lección del índice de la cola de Snake: **no guardes lo que puedes calcular, cuando la copia guardada tiene que mantenerse sincronizada con aquello de lo que salió.** Cuesta una llamada a `ground_top` por tanque vivo y fotograma, como mucho nueve lecturas de tile.

![El paso 6 en el juego terminado: un tanque sobre la hierba cerca del borde inferior dispara a la nave](images/ch12-play.png)

(La imagen es del juego terminado, el fotograma 500 de la ejecución de [Comprobarlo frente a starfall.md](#comprobarlo-frente-a-starfallmd): el tanque se apoya en el suelo, un dron zigzaguea por encima, se está reproduciendo una explosión, y el disparo del tanque, el pequeño punto rojo, vuela hacia donde estaba la nave).

**Apuntar.** El tanque dispara cuando se ha agotado su recarga, la nave está viva, el tanque está **más de 100 píxeles por delante de la nave** (`tank.x - ship.x > 100`: el tanque está a la derecha de la nave) y el tanque está en pantalla. El disparo sale de la boca del cañón del tanque, `( x, y - 14 )`, y vuela hacia la nave con un **vector normalizado**:

```c
// dispara un disparo enemigo desde (x, y) en la dirección (dx, dy), que no necesita tener longitud 1
void enemy_fire( World* w, float x, float y, float dx, float dy )
{
    int i = FREE_SLOT( w->enemy_shots );
    float length = sqrt( dx * dx + dy * dy );

    if( i < 0 || length == 0 )
        return;
    w->enemy_shots[ i ] = ( EnemyShot ){ .alive = 1, .x = x, .y = y,
                                         .vx = dx / length * ENEMY_SHOT_SPEED, .vy = dy / length * ENEMY_SHOT_SPEED };
}
```

El vector del tanque a la nave es `( dx, dy )`; su longitud es `sqrt( dx*dx + dy*dy )`; dividir por ella da un vector de longitud 1 que apunta en la misma dirección, y multiplicar por 2.5 da un disparo cuya **velocidad es de 2.5 píxeles por fotograma sea cual sea la dirección**. Sin la división, a una nave a 300 píxeles le dispararía una bala 300 / 2.5 = 120 veces demasiado rápida. (La puntería se toma desde el centro del tanque, como en la referencia, y la boca del cañón es solo desde donde se dibuja el disparo). Un vector de longitud cero dividiría por cero, lo que en esta máquina detiene el programa ([capítulo 5](05-c-on-vircon32.es.md#cuando-la-cpu-te-detiene)), así que se rechaza primero; con un alcance de 100 píxeles no puede ocurrir, pero la línea sale gratis. El disparo tiene velocidad y no tiene gravedad, y muere fuera de la pantalla, fuera del rango de 0 a 360, o en un tile sólido.

## Paso 7: colisiones y daño

[`scroller7.c`](examples/scroller/scroller7.c) lo convierte en un juego. El archivo ha crecido lo bastante como para ponerlo en orden: aparición de cosas, daño, actualización, colisiones, dibujo; cada función solo llama a funciones que están por encima de ella, porque así C no necesita prototipos.

**Cajas.** Dos cajas se solapan cuando la distancia entre sus centros es menor que la suma de sus semitamaños en los dos ejes. Las sumas las da quien llama como constantes, que suma el compilador:

```c
// ¿se solapan dos cajas de colisión? Dos centros, y las sumas de los dos semitamaños
int overlap( float ax, float ay, float bx, float by, float half_w, float half_h )
{
    float dx = ax - bx;
    float dy = ay - by;

    if( dx < 0 )
        dx = -dx;
    if( dy < 0 )
        dy = -dy;
    return dx < half_w && dy < half_h;
}
```

**Daño.** Los enemigos tienen puntos de vida (el dron 2, el tanque 5) y un destello al ser alcanzados. Un impacto recibe un puntero a la ranura, porque una copia no cambiaría nada:

```c
// un dron pierde puntos de vida y destella; sin ninguno explota y se paga su puntuación
void drone_hit( World* w, Drone* d, int damage )
{
    d->hp -= damage;
    d->flash = HIT_FLASH;
    if( d->hp <= 0 )
    {
        d->alive = 0;
        explode( w, d->x, d->y );
        w->score += DRONE_SCORE;
    }
}

// la nave ha sido alcanzada: una explosión, una vida menos, y o bien el final o un nuevo comienzo. No pasa nada mientras la
// nave está protegida, o si ya no está.
void ship_hit( World* w )
{
    if( !w->ship.alive || w->ship.protection > 0 )
        return;

    explode( w, w->ship.x, w->ship.y );
    w->lives--;
    if( w->lives <= 0 )
    {
        w->ship.alive = 0;
        w->phase = PHASE_LOST;
        w->timer = LOST_FRAMES;
        return;
    }
    ship_spawn( w );                                // de vuelta a la posición inicial, protegida durante un rato
}
```

Con 0 puntos de vida el enemigo muere en el acto: una explosión en su posición y la puntuación sumada. El destello es un **tinte rojo** (`0xFF6060FF`, en el orden `0xAABBGGRR`) durante cuatro fotogramas, que `draw_enemy` aplica con `put_tinted`. La nave, cuando la alcanzan, explota, pierde una vida y o bien reaparece, protegida, o desaparece para siempre; sin vidas, el nivel está *perdido* y 150 fotogramas después termina la partida.

**Las reglas, en orden.** `world_collide` sigue `starfall.md`: la nave contra el suelo; cada disparo contra los drones y luego contra los tanques (un disparo alcanza **como mucho a un** enemigo, el primero con el que se solapa, y se gasta); luego, si la nave está viva, la nave contra los drones, los tanques y los disparos enemigos, donde lo primero con lo que se solapa en cada grupo recibe 5 de daño (así que muere) y la nave queda alcanzada.

```c
// un disparo contra los enemigos: el primer dron o tanque con el que se solapa recibe uno de daño, y el disparo se gasta
void shot_collide( World* w, Shot* s )
{
    for( int i = 0; i < MAX_DRONES; i++ )
    {
        Drone* d = &w->drones[ i ];

        if( d->alive && overlap( s->x, s->y, d->x, d->y, SHOT_HALF_W + DRONE_HALF_W, SHOT_HALF_H + DRONE_HALF_H ) )
        {
            drone_hit( w, d, 1 );
            s->alive = 0;
            return;
        }
    }
    for( int i = 0; i < MAX_TANKS; i++ )
    {
        Tank* t = &w->tanks[ i ];

        if( t->alive && overlap( s->x, s->y, t->x, t->y, SHOT_HALF_W + TANK_HALF_W, SHOT_HALF_H + TANK_HALF_H ) )
        {
            tank_hit( w, t, 1 );
            s->alive = 0;
            return;
        }
    }
}

// todas las colisiones de un fotograma, en el orden que dan las reglas
void world_collide( World* w )
{
    if( w->ship.alive && ship_in_terrain( w ) )
        ship_hit( w );
    for( int i = 0; i < MAX_SHOTS; i++ )
    {
        if( w->shots[ i ].alive )
            shot_collide( w, &w->shots[ i ] );
    }
    if( w->ship.alive )
        ship_collide( w );
}
```

> [!NOTE]
> Los tres grupos de `ship_collide` son bucles separados, como en la referencia en C++, así que en un mismo fotograma una nave que toca un dron *y* un disparo enemigo destruye a ambos, aunque solo cuenta el primer impacto (el segundo encuentra la nave protegida). `starfall.md` dice «solo cuenta lo primero con lo que se solapa»; el comportamiento del código, que define la referencia, es el de aquí.

**El final del nivel.** La cámara se detiene en 3360 y el nivel superado pone en marcha un temporizador de 180 fotogramas; un nivel perdido pone uno de 150. Ambos están en la fase y el temporizador del `World`, y `world_update` primero hace avanzar el temporizador, luego mueve la cámara, después lanza las oleadas, lo mueve todo y comprueba las colisiones:

```c
// la cámara avanza a la derecha; al final del mundo se detiene, y el nivel queda superado (una sola vez)
void camera_update( World* w )
{
    if( w->camera < CAMERA_END )
    {
        w->camera += w->scroll;
        return;
    }
    w->camera = CAMERA_END;
    if( w->phase == PHASE_PLAYING )
    {
        w->phase = PHASE_CLEARED;
        w->timer = CLEAR_FRAMES;
    }
}

// un fotograma del nivel, en el orden de las reglas: temporizador, cámara, oleadas, objetos móviles, colisiones
void world_update( World* w, const Pad* pad )
{
    if( w->phase != PHASE_PLAYING && w->timer > 0 )
        w->timer--;
    camera_update( w );
    waves_update( w );
    if( w->ship.alive )
        ship_update( w, pad );
    tanks_update( w );
    drones_update( w );
    shots_update( w );
    enemy_shots_update( w );
    blasts_update( w );
    world_collide( w );
}
```

Al final del paso 7, `main` simplemente vuelve a empezar el nivel 1 cuando el nivel se supera o se pierde.

## Paso 8: sonido y música

El sonido es una cabecera, [`sfx.h`](examples/scroller/sfx.h), adaptada del gestor del [capítulo 9](09-sound.es.md#un-gestor-de-sonido) de tres formas, cada una por una razón propia de este juego. **Los efectos usan cualquier canal libre**, no uno fijo: una explosión, un daño y un disparo pueden llegar en el mismo fotograma y no deben cortarse entre sí. **La música es una pista en bucle en su propio canal** (el último, el 15, como en el capítulo 9) con un inicio inmediato, una parada, una pausa y una reanudación; no hay fundidos. **Los volúmenes** son los de `starfall.md`: música 0.7, disparo 0.35, explosión 0.6, daño 0.8, nivel superado 0.7.

```c
// reproduce un efecto en el primer canal de efectos libre y devuelve el canal, o -1 si todos están ocupados: el
// efecto se descarta entonces, que es lo que quiere un juego (un sonido que no se puede oír no merece un corte)
int sfx_play( int effect )
{
    const Effect* e = &effects[ effect ];

    for( int c = 0; c < EFFECT_CHANNELS; c++ )
    {
        if( get_channel_state( c ) != channel_stopped )
            continue;

        // el volumen y la velocidad pertenecen al canal y se mantienen desde su último sonido, así que se fijan los dos cada vez
        select_channel( c );
        set_channel_volume( e->volume );
        set_channel_speed( 1.0 );
        play_sound_in_channel( e->sound, c );
        return c;
    }
    return -1;
}

// empieza una pista en el canal de música, desde el principio, en bucle; se corta lo que estuviera sonando en el canal
void music_start( int sound, float volume )
{
    // el bucle pertenece al sonido, y el canal lo copia cuando empieza a reproducir
    select_sound( sound );
    set_sound_loop( true );

    stop_channel( CH_MUSIC );                       // el sonido de un canal solo puede cambiar mientras está detenido
    select_channel( CH_MUSIC );
    set_channel_volume( volume );
    set_channel_speed( 1.0 );
    play_sound_in_channel( sound, CH_MUSIC );
}

// pausa la música donde está
void music_pause( void )
{
    pause_channel( CH_MUSIC );
}

// continúa desde donde la detuvo music_pause (y no hace nada si la música no está en pausa)
void music_resume( void )
{
    if( get_channel_state( CH_MUSIC ) == channel_paused )
        play_channel( CH_MUSIC );
}
```

`sfx_play` busca un canal detenido entre el 0 y el 14, fija el volumen y la velocidad (pertenecen al canal y se mantienen desde su último sonido, así que se fijan cada vez), reproduce y devuelve el canal; cuando los quince están ocupados devuelve -1 y el efecto se **descarta**, que es lo que un juego quiere de un sonido de disparo. No usa `play_sound` porque esa función no fija ningún volumen. `music_start` fija primero el indicador de bucle *del sonido* (el canal lo copia cuando empieza), detiene el canal (el sonido de un canal solo puede cambiar mientras está detenido) y luego reproduce: así siempre empieza desde la primera muestra. `music_resume` pregunta primero: `play_channel` sobre un canal *que está sonando* lo **reinicia**, y sobre uno en pausa lo reanuda ([capítulo 9](09-sound.es.md#detener-pausar-y-reanudar)).

Los sonidos los disparan **eventos de las reglas**, no lo que muestra la pantalla, así que cada uno es una línea en la función que produce el evento: `sfx_play( FX_SHOOT )` donde dispara la nave, `FX_BOOM` en `explode`, `FX_HURT` en `ship_hit`, `FX_CLEAR` donde la cámara llega al final. El paso también le da un comienzo al nivel:

```c
// empieza un nivel: el mundo, y la música desde su primera nota
void level_begin( World* w, int level, int score, int lives )
{
    world_start( w, level, score, lives );
    music_start( SND_THEME, MUSIC_VOLUME );
}
```

Cinco indicaciones `#sound` son el único cambio que importa en el tamaño del cartucho: el cartucho entero ocupa 2 244 888 bytes, de los que las texturas son 262 144 y 1 280 000, los sonidos 673 844 y el programa el resto. Los pasos 1 a 7 dejan fuera `sounds.h`, porque cada `#sound` va a la ROM se reproduzca o no.

## Paso 9: pantallas, pausa y el final

[`scroller.c`](examples/scroller/scroller.c) pone un `Game` alrededor del `World`: el título, el juego y el final son una máquina de estados, como en los [capítulos 6, 10 y 11](06-game-loop-and-timing.es.md#una-máquina-de-estados-para-título-partida-y-fin-de-partida).

```mermaid
stateDiagram-v2
    [*] --> TITLE
    TITLE --> PLAY: START o A (nivel 1)
    PLAY --> PLAY: nivel superado (nivel 2)
    PLAY --> END: nivel 2 superado (YOU WIN), o la última vida (GAME OVER)
    END --> TITLE: START
```

```c
// las pantallas del juego
enum State { STATE_TITLE, STATE_PLAY, STATE_END };

// todo lo que sobrevive a un nivel: la pantalla, el mando y el nivel que se está jugando
typedef struct
{
    int   state;
    int   frame;            // fotogramas desde que empezó el programa (el parpadeo del título)
    Pad   pad;
    float title_camera;     // el fondo del título se desliza por sí solo
    int   level;            // el índice del nivel que se está jugando
    int   paused;           // 1 mientras START tiene congelado el nivel
    int   won;              // en la pantalla final: 1 para YOU WIN, 0 para GAME OVER
    int   score;            // en la pantalla final: lo que puntuó el jugador
    World world;
} Game;

Game game;
```
```c
// todo cambio de pantalla pasa por aquí, así que entrar en una tiene un solo sitio donde prepararla. Entrar en
// STATE_END espera que g->won y g->score estén fijados.
void change_state( Game* g, int next )
{
    switch( next )
    {
        case STATE_TITLE:
            music_stop();
            g->title_camera = 0;
            break;

        case STATE_PLAY:                            // una partida nueva: nivel 1, sin puntuación, todas las vidas
            g->level = 0;
            g->paused = 0;
            level_begin( &g->world, 0, 0, START_LIVES );
            break;

        case STATE_END:
            music_stop();
            break;
    }
    g->state = next;
}

// el nivel: START lo pausa (y la música con él) y lo reanuda; si no, se ejecuta, y cómo termine
// decide lo que viene después
void update_play( Game* g )
{
    World* w = &g->world;

    if( pad_pressed( &g->pad, PAD_START ) )
    {
        g->paused = !g->paused;
        if( g->paused )
            music_pause();
        else
            music_resume();
    }
    if( g->paused )
        return;

    world_update( w, &g->pad );
    if( world_cleared( w ) )
    {
        if( g->level + 1 < LEVEL_COUNT )
        {
            g->level++;                             // el siguiente nivel, con la puntuación y las vidas que se llevan
            level_begin( w, g->level, w->score, w->lives );
        }
        else
        {
            g->won = 1;
            g->score = w->score;
            change_state( g, STATE_END );
        }
    }
    else if( world_lost( w ) )
    {
        g->won = 0;
        g->score = w->score;
        change_state( g, STATE_END );
    }
}
```

**La pausa es un indicador, no un estado.** Pong la convirtió en un estado porque además tenía que recordar adónde volver. Aquí una partida en pausa es la partida en juego con `world_update` omitido, y no cambia nada más, ni siquiera la imagen; `START` invierte `g->paused` y pausa o reanuda la música. (`START` se lee con `pad_pressed`, verdadero durante un fotograma, así que la pulsación que salió del título no puede además pausar el nivel). **Un nivel nuevo tampoco es un cambio de estado:** `level_begin` empieza el siguiente nivel con la puntuación y las vidas acumuladas y reinicia la música desde su primera nota; `change_state` es para las pantallas. El título y la pantalla final son silenciosos (`music_stop`).

```c
// el título: el fondo deslizándose, el nombre, los controles y un aviso que parpadea dos veces por segundo
void draw_title( const Game* g )
{
    draw_backdrop( g->title_camera );
    text_centered( 110, 4, color_yellow, "STARFALL" );
    text_centered( 200, 1, color_white, "D-PAD: FLY    A: FIRE    START: PAUSE" );
    if( ( g->frame / BLINK_FRAMES ) % 2 == 0 )
        text_centered( 260, 1, color_white, "PRESS START" );
}

// el final: cómo terminó, la puntuación con seis dígitos, y la salida
void draw_end( const Game* g )
{
    text_centered( 110, 3, color_yellow, g->won ? "YOU WIN" : "GAME OVER" );
    text_centered( 190, 1, color_white, "SCORE" );
    number_at( ( screen_width - 6 * bios_character_width ) / 2, 215, color_white, g->score, 6 );
    text_centered( 280, 1, color_white, "PRESS START" );
}
```

![El título: STARFALL en amarillo, los controles, las estrellas y las montañas desplazándose a velocidad de cámara 1.0 (la línea PRESS START está aquí en su mitad apagada del parpadeo)](images/ch12-title.png)

![Nivel 2, SECTOR 2: el suelo sube y baja, hay tanques sobre él, llegan drones; la puntuación se arrastra desde el nivel 1](images/ch12-sector2.png)

![La pantalla final tras la última vida: GAME OVER, SCORE 001200](images/ch12-gameover.png)

![La pantalla final tras el nivel 2: YOU WIN](images/ch12-win.png)

## Cuatro lecciones de C

**1. Calcular, no guardar: el tanque.** [Más arriba](#paso-6-tanques-que-se-apoyan-en-el-suelo). El mismo hábito sirve para `ground_top`, la posición en pantalla del sprite (`x - camera`, nunca guardada), el fotograma de animación (`anim / ticks`) y la imagen de la explosión (`age / 4`): cada una es función de números que ya están ahí.

**2. Array de structs, o struct de arrays, en una máquina de palabras.** En una máquina con cachés, el struct de arrays puede ganar, porque un bucle sobre un miembro lee memoria contigua. Vircon32 no tiene caché: cada palabra cuesta el mismo ciclo, así que la disposición solo importa por las **instrucciones** que escribe el compilador para encontrar cada miembro. [`layouts.c`](examples/scroller/layouts.c) escribe el mismo bucle de tres formas y v32cc lo compila; la tabla cuenta las instrucciones de cada función en `obj/layouts.asm`, con la entrada y el retorno incluidos.

| Versión | Instrucciones |
|---|---|
| array de structs, `Drone* d = &drones[ i ];` una vez, y luego `d->x` | 38 |
| lo mismo, nombrando `drones[ i ]` cada vez | 48 |
| un struct de arrays, `x_of[ i ]` | 43 |

```c
// el bucle con la dirección de la ranura tomada una sola vez
void aos_pointer( void )
{
    for( int i = 0; i < DRONES; i++ )
    {
        Drone* d = &drones[ i ];

        if( !d->alive )
            continue;
        d->x -= 1.2;
        d->y = d->y + d->x;
    }
}

// el mismo bucle, nombrando la ranura por su índice cada vez
void aos_index( void )
{
    for( int i = 0; i < DRONES; i++ )
    {
        if( !drones[ i ].alive )
            continue;
        drones[ i ].x -= 1.2;
        drones[ i ].y = drones[ i ].y + drones[ i ].x;
    }
}
```

La versión con puntero gana porque la dirección de la ranura (un `mov`, un `imul` por el tamaño del struct, un `iadd`) se calcula **una sola vez**; `d->x` son entonces dos instrucciones, una carga del puntero y una carga o almacenamiento con un desplazamiento. `drones[ i ].x` rehace la multiplicación en cada mención, y el struct de arrays hace lo mismo con cada uno de sus arrays. El `imul` cuesta un ciclo como todo lo demás, así que el coste no es la multiplicación sino el *número de veces que se reconstruye la dirección*. La regla que se deduce es sencilla: **toma un puntero a la ranura al principio del bucle**, que es como está escrita cada función del juego, y mantén un struct por tipo para que sus campos estén juntos.

**3. Pasa un struct por puntero.** Una función que tiene que cambiar una ranura necesita su dirección: en C, un struct se pasa **por valor**, como una copia.

```c
// un impacto, dada la dirección del dron: cambia el dron en el pool
void hit_by_pointer( Drone* d, int damage )
{
    d->hp -= damage;
    d->flash = 4;
}

// un impacto, dada una copia del dron: cambia la copia, que desaparece cuando la función retorna
void hit_by_value( Drone d, int damage )
{
    d.hp -= damage;
    d.flash = 4;
}

// las dos llamadas, como las haría un juego
void hit_both_ways( void )
{
    hit_by_pointer( &drones[ 3 ], 1 );
    hit_by_value( drones[ 4 ], 1 );
}
```

La llamada por puntero son seis instrucciones (la dirección, el daño, la llamada); la llamada por valor son ocho, una de las cuales, `movs`, copia las ocho palabras del dron en la pila, a ciclo por palabra, y la función cambia la copia y la pierde. Incluso para una función que solo *lee*, un puntero es una palabra en la pila donde una copia es el struct entero; con `const` ( `const World* w` en cada función de dibujo ) deja claro que no se cambia nada.

**4. Evita trabajo por fotograma.** Un fotograma tiene 250 000 ciclos, pero buena parte del código se ejecuta sesenta veces por segundo para nada si no se tiene cuidado. Lo que hace Starfall al respecto: las ranuras muertas se saltan con la primera prueba de cada bucle (unas 18 instrucciones por ranura libre, contadas en el ensamblador de `drones_update`); no se dibuja nada que esté fuera de la pantalla, porque un dibujo cuesta los píxeles de su región de todos modos; el suelo dibuja 17 columnas, no 100, y un tile vacío cuesta 18 instrucciones donde uno dibujado cuesta unas 50; `waves_update` solo mira la siguiente oleada; `solid` y `ground_top` consultan tablas en ROM, y no se copia nada de ellas; el mundo se borra una vez por nivel con un solo `memset`; las sumas de semitamaños, los pasos y la longitud de los pools son constantes que pliega el compilador. Nada de esto es ingenioso, y todo ello es la diferencia entre un bucle que escala con el número de cosas *vivas* y uno que escala con el número de cosas *posibles*.

## Comprobarlo frente a starfall.md

El juego terminado se ejecutó en v32sim con la entrada programada `START@100-102,A@110-1500,RIGHT@150-400,UP@420-470,DOWN@500-540` (START en el título, A mantenido a partir del fotograma 110, un poco de vuelo) y capturas en los fotogramas indicados. El nivel 2 y la victoria necesitan una nave que sobreviva 4500 fotogramas; esa ejecución usó una copia del programa con `START_LIVES` a 99 (o una protección de 100000 fotogramas para la medición de costes de abajo), que es una prueba y no el programa.

| Elemento de `starfall.md` | Cómo se verificó |
|---|---|
| Título: STARFALL a escala 4 en amarillo, los tres controles, el fondo desplazándose | fotograma 30: [el título](images/ch12-title.png) (PRESS START está en su mitad apagada: `( frame / 30 ) % 2`) |
| START empieza el nivel 1 con 3 vidas, puntuación 0, música desde la primera muestra | traza de la SPU: en el fotograma 100 del cartucho (START) se activa el indicador de bucle de la música, el canal 15 se detiene, su volumen se fija en 0.7 (0x3F333333), y el sonido 0 se asigna y se reproduce; el HUD de los fotogramas 300 y 500 muestra 3 iconos al principio |
| HUD: SCORE, seis dígitos, iconos de vida, nombre del nivel a la derecha | [fotograma 300](images/ch12-flying.png) y [fotograma 500](images/ch12-play.png) |
| La nave va montada en la cámara, dispara mientras se mantiene A, los disparos adelantan a la pantalla | fotograma 300: la nave en x más o menos 535 y una ráfaga de disparos a su derecha |
| Los tanques se apoyan en el suelo, lo siguen y disparan a una nave que está más de 100 píxeles por delante | fotograma 500: un tanque sobre la hierba en y 320 con un disparo enemigo en el aire; una ejecución de un arnés en C en el anfitrión (el mismo código fuente, con stubs sin SDL) comprobó `y == ground_top - 15` para cada tanque vivo en cada fotograma: ninguna excepción en dos niveles |
| Los drones zigzaguean | fotogramas 500 y 2900: drones a distintas alturas, los vecinos desacompasados |
| Los impactos dan un destello rojo, la nave parpadea tras un impacto | fotograma 500: la nave está oculta en su parpadeo tras el impacto que la dejó con 2 vidas |
| Se reproduce la explosión | fotograma 500: un sprite de explosión |
| El techo es roca; el suelo cambia de altura | fotogramas 500, 2900 |
| La pausa congela el juego y la música | START en el 700 y otra vez en el 760: las capturas de los fotogramas 705 y 740 son archivos **idénticos byte a byte**; traza de la SPU: orden de pausa (0x31) en el fotograma 700, reanudación (reproducir en un canal en pausa) en el 760; ningún sonido de disparo entre medias |
| Efectos a 0.35 / 0.6 / ...; descartados cuando los canales están ocupados | traza de la SPU: escrituras de volumen 0x3EB33333 (0.35) por cada disparo, 0x3F19999A (0.6) por cada explosión |
| Nivel 1 superado, 3 s después empieza el nivel 2 con la puntuación y las vidas | fotograma 2900: SECTOR 2 con SCORE 003600 y tres iconos (compilación con trampa) |
| Nivel 2 superado: YOU WIN, la puntuación con seis dígitos | fotograma 4700: [YOU WIN](images/ch12-win.png) con 006800 |
| Última vida: GAME OVER tras 150 fotogramas, START al título | fotograma 1400 del juego real: [GAME OVER](images/ch12-gameover.png), SCORE 001200 |
| Los mismos gráficos en los dos niveles, el nivel 2 más concurrido | fotograma 2900 |

No lo comprobó la ejecución: el fotograma exacto de cada oleada y los números de la lista de paridad de `starfall.md` más allá de lo que muestran las capturas; se derivan de las tablas de `levels.h`, que están copiadas de `starfall.md`.

## Lo que cuesta

El `--frame-stats` de v32sim midió el juego terminado durante 4450 fotogramas después del logotipo de la BIOS: el título, el nivel 1, el nivel 2 y la pantalla de victoria, con la nave protegida para que sobreviviera (una copia de prueba). En los fotogramas en los que se estaba jugando el nivel:

| | Por fotograma |
|---|---|
| ciclos de CPU, media | unos 16 800 de 250 000 (6.7%) |
| ciclos de CPU, peor caso | 29 970 (12.0%) |
| píxeles de GPU, peor caso | 863 826 de 2 073 600 (41.7%) |
| comandos de dibujo, peor caso | 101 |
| dibujos descartados, fotogramas por encima del presupuesto | 0, 0 |

(Los fotogramas del título cuestan unos 11 300 ciclos: texto, un dibujo por cada glifo). Estas cifras salen de `v32sim -r --fast --frame-stats=...` sobre el programa, así que son mediciones, no estimaciones.

Contar el ensamblador dice adónde van. Un fotograma de juego son **unos cien comandos de dibujo**: el fondo son cuatro (dos capas, cada una dibujada dos veces), el suelo como mucho 63 tiles en el nivel 1 y 49 en el nivel 2 (contados en los mapas), luego los sprites, y luego una veintena de glifos del HUD, cada uno un dibujo de unas 60 instrucciones, como dijo del texto el [capítulo 6](06-game-loop-and-timing.es.md#el-presupuesto-de-ciclos). La lógica es la parte pequeña: la actualización de un dron vivo son unas 80 instrucciones, una ranura libre 18, un disparo contra un dron unas 45. La CPU no es el problema; **la GPU es el presupuesto más caro**: solo las dos capas del fondo, copias incluidas, son 640 000 píxeles, el 31% del presupuesto, y el juego terminado nunca descarta un dibujo con un 41.7%. Una tercera capa a pantalla completa sería lo que habría que pensarse dos veces, no cien enemigos más.

## El programa terminado

<details>
<summary><code>scroller.c</code> completo</summary>

```c
// scroller.c -- Starfall, el juego terminado del capítulo 12: un shoot 'em up de desplazamiento lateral en C para Vircon32.
//
//   La cruceta pilota la nave, A dispara, START pausa y reanuda.
//   título -> SECTOR 1 -> SECTOR 2 -> YOU WIN; perder la última vida es GAME OVER; START en la pantalla final lleva al título.
//
// El mismo juego que los scrollers en C++, Lua y ensamblador (../../../starfall.md dice exactamente qué es). Los
// datos son tablas en levels.h y en las cabeceras generadas de assets/; el sonido es sfx.h; este archivo son las reglas:
// el mundo (un nivel en juego, con todos los pools), y un Game a su alrededor con la máquina de estados de las pantallas.
#title "Starfall"

#include "video.h"
#include "time.h"
#include "misc.h"
#include "math.h"
#include "pad.h"
#include "art.h"
#include "levels.h"
#include "sfx.h"

// --------------------------------------------------------------------------------------- constantes

#define WORLD_W           ( MAP_COLS * TILE )         // 4000 píxeles: el mundo es más ancho que la pantalla
#define CAMERA_END        ( WORLD_W - screen_width )  // 3360: la última posición de la cámara
#define WAVE_LEAD         60                          // una oleada se lanza cuando el borde derecho de la pantalla está así de cerca

#define LAYER_W           640                         // las dos imágenes del fondo son tan anchas como la pantalla
#define STARS_TOP         0
#define STARS_FACTOR      0.1                         // del movimiento de la cámara: lejos
#define MOUNTAINS_TOP     220
#define MOUNTAINS_FACTOR  0.35                        // más cerca

#define SHIP_SPEED        3                           // píxeles por fotograma, en cada dirección
#define SHIP_START_X      100                         // dónde aparece, desde el borde izquierdo de la cámara
#define SHIP_START_Y      180
#define SHIP_MARGIN_X     24                          // lo cerca de los lados de la pantalla que puede volar
#define SHIP_MIN_Y        20
#define SHIP_MAX_Y        340
#define SHIP_HALF_W       18                          // la mitad de la caja de colisión
#define SHIP_HALF_H       9
#define SHIP_FRAMES       3                           // la llama tiene tres imágenes ...
#define SHIP_FRAME_TICKS  4                           // ... de cuatro fotogramas cada una
#define SHIP_PROTECTION   120                         // fotogramas de protección tras un comienzo
#define SHIP_COOLDOWN     7                           // fotogramas entre dos disparos
#define SHIP_MUZZLE_X     24                          // un disparo sale a esta distancia por delante del centro de la nave
#define START_LIVES       3

#define MAX_SHOTS         24                          // el pool de los disparos del jugador
#define SHOT_SPEED        7                           // sumada a la de la cámara, para que adelante a la pantalla
#define SHOT_HALF_W       6
#define SHOT_HALF_H       2

#define MAX_DRONES        12
#define DRONE_SPEED       1.2                         // vuela hacia la izquierda ...
#define DRONE_AMPLITUDE   32                          // ... en una senoide de esta altura ...
#define DRONE_PHASE_STEP  0.07                        // ... que avanza estos radianes por fotograma
#define DRONE_PHASE_SKEW  0.02                        // radianes por píxel de x: los vecinos van desacompasados
#define DRONE_HALF_W      13
#define DRONE_HALF_H      12
#define DRONE_FRAMES      2
#define DRONE_FRAME_TICKS 12
#define DRONE_HP          2
#define DRONE_SCORE       100

#define MAX_TANKS         6
#define TANK_SPEED        0.4
#define TANK_HALF_W       19
#define TANK_HALF_H       15                          // así que el centro de un tanque está 15 por encima de la superficie del suelo
#define TANK_FRAMES       2
#define TANK_FRAME_TICKS  10
#define TANK_HP           5
#define TANK_SCORE        250
#define TANK_FIRST_RELOAD 60                          // fotogramas desde que aparece hasta que puede disparar
#define TANK_RELOAD       100                         // fotogramas entre dos disparos
#define TANK_RANGE        100                         // solo dispara a una nave que esté a esta distancia (o más) por delante
#define TANK_MUZZLE_Y     14                          // un disparo sale a esta distancia por encima del centro del tanque

#define MAX_ENEMY_SHOTS   12
#define ENEMY_SHOT_SPEED  2.5                         // píxeles de mundo por fotograma, sea cual sea la dirección
#define ENEMY_SHOT_HALF   4

#define MAX_BLASTS        12                          // explosiones
#define BLAST_FRAMES      5                           // cinco imágenes ...
#define BLAST_FRAME_TICKS 4                           // ... de cuatro fotogramas cada una

#define HIT_FLASH         4                           // fotogramas que un enemigo se queda rojo tras un impacto
#define HIT_TINT          0xFF6060FF                  // 0xAABBGGRR: un color de multiplicación rojizo
#define SHIP_DAMAGE       5                           // lo que la nave le hace a aquello con lo que choca
#define CLEAR_FRAMES      180                         // desde el final del nivel hasta lo que viene después
#define LOST_FRAMES       150                         // desde la última vida hasta lo que viene después

// lo que está haciendo el nivel
enum Phase { PHASE_PLAYING, PHASE_CLEARED, PHASE_LOST };

#define TITLE_SCROLL      1.0                         // lo rápido que se desliza el fondo del título
#define BLINK_FRAMES      30                          // "PRESS START" se ve durante estos fotogramas, y luego no

// ---------------------------------------------------------------------------------------- tipos

// la nave del jugador: una posición (su centro, en el mundo), y lo que está haciendo
typedef struct
{
    int   alive;            // 1 mientras vuela
    float x, y;             // el centro, en píxeles de mundo
    int   cooldown;         // fotogramas hasta que pueda volver a disparar
    int   protection;       // fotogramas de protección que quedan: no la pueden alcanzar, y parpadea
    int   anim;             // contador de fotogramas de la llama
} Ship;

// uno de los disparos del jugador: vuela hacia la derecha
typedef struct
{
    int   alive;            // 1 mientras vuela; una ranura con 0 está libre
    float x, y;             // el centro, en píxeles de mundo
} Shot;

// un dron: un platillo que vuela hacia la izquierda siguiendo una senoide
typedef struct
{
    int   alive;
    float x, y;
    float base_y;           // el centro de su onda
    float phase;            // en qué punto de su onda está, en radianes
    int   hp;               // puntos de vida que quedan
    int   flash;            // fotogramas de rojo que quedan tras un impacto
    int   anim;             // contador de fotogramas de su animación
} Drone;

// un tanque: avanza hacia la izquierda por el suelo y dispara a la nave
typedef struct
{
    int   alive;
    float x, y;
    int   hp;
    int   flash;
    int   reload;           // fotogramas hasta que pueda disparar
    int   anim;
} Tank;

// el disparo de un tanque: vuela en línea recta, en la dirección en que se apuntó
typedef struct
{
    int   alive;
    float x, y;
    float vx, vy;           // píxeles de mundo por fotograma
} EnemyShot;

// una explosión: reproduce sus cinco imágenes y libera su ranura
typedef struct
{
    int   alive;
    float x, y;
    int   age;              // fotogramas desde que empezó: 0 .. 19
} Blast;

// todo lo que el scroller conserva entre fotogramas
typedef struct
{
    float camera;           // la x de mundo del borde izquierdo de la pantalla
    float scroll;           // cuánto se mueve en cada fotograma: la velocidad del nivel
    const Level* level;     // el nivel que se está jugando
    TileMap map;            // sus tiles
    int   next_wave;        // el índice de la siguiente oleada de la tabla del nivel
    int   score;
    int   lives;
    int   phase;            // PHASE_PLAYING, PHASE_CLEARED o PHASE_LOST
    int   timer;            // fotogramas que faltan para que cuente el final del nivel, una vez superado o perdido
    Ship  ship;
    Shot  shots[ MAX_SHOTS ];
    Drone drones[ MAX_DRONES ];
    Tank  tanks[ MAX_TANKS ];
    EnemyShot enemy_shots[ MAX_ENEMY_SHOTS ];
    Blast blasts[ MAX_BLASTS ];
} World;

// ---------------------------------------------------------------------------------------- el mapa

// el carácter de tile en una columna y fila del mapa; '.' (vacío) fuera de él
char tile_at( TileMap map, int col, int row )
{
    if( col < 0 || col >= MAP_COLS || row < 0 || row >= MAP_ROWS )
        return '.';
    return map[ row ][ col ];
}

// ¿está el punto de mundo (x, y) dentro de un tile que no está vacío?
int solid( TileMap map, float x, float y )
{
    return tile_at( map, ( int )x / TILE, ( int )y / TILE ) != '.';
}

// la y de la parte superior del suelo en una columna: el primer tile de hierba desde arriba, o el fondo del
// mundo (MAP_ROWS * TILE = 360) cuando la columna no tiene hierba
int ground_top( TileMap map, int col )
{
    for( int row = 0; row < MAP_ROWS; row++ )
    {
        if( tile_at( map, col, row ) == '=' )
            return row * TILE;
    }
    return MAP_ROWS * TILE;
}

// ---------------------------------------------------------------------------------------- pools

// el índice de la primera ranura libre de un pool, o -1 cuando todas las ranuras están vivas. Un pool es un array de structs
// que tienen cada uno un miembro `alive`: `alive` apunta al indicador de la primera ranura, y el indicador de la siguiente ranura está
// `stride` palabras más allá (el tamaño de un struct, que en esta máquina cuenta palabras, es exactamente eso)
int find_free( const int* alive, int count, int stride )
{
    for( int i = 0; i < count; i++ )
    {
        if( !alive[ i * stride ] )
            return i;
    }
    return -1;
}

// find_free para un pool entero: su primer indicador, su longitud y el tamaño de una ranura
#define FREE_SLOT( pool )  find_free( &( pool )[ 0 ].alive, sizeof( pool ) / sizeof( ( pool )[ 0 ] ), sizeof( ( pool )[ 0 ] ) )

// ¿está en la pantalla algo centrado en la x de mundo, de `half` píxeles de ancho a cada lado?
int on_screen( const World* w, float x, float half )
{
    return x + half > w->camera && x - half < w->camera + screen_width;
}

// ¿se solapan dos cajas de colisión? Dos centros, y las sumas de los dos semitamaños
int overlap( float ax, float ay, float bx, float by, float half_w, float half_h )
{
    float dx = ax - bx;
    float dy = ay - by;

    if( dx < 0 )
        dx = -dx;
    if( dy < 0 )
        dy = -dy;
    return dx < half_w && dy < half_h;
}

// ------------------------------------------------------------------------------------- aparición de cosas

// pone la nave en su posición inicial, relativa a la cámara, protegida durante un rato
void ship_spawn( World* w )
{
    w->ship = ( Ship ){ .alive = 1, .x = w->camera + SHIP_START_X, .y = SHIP_START_Y, .protection = SHIP_PROTECTION };
}

// lanza uno de los disparos del jugador desde (x, y); con todas las ranuras vivas no hace nada
void shot_fire( World* w, float x, float y )
{
    int i = FREE_SLOT( w->shots );

    if( i >= 0 )
        w->shots[ i ] = ( Shot ){ .alive = 1, .x = x, .y = y };
}

// lanza un dron en (x, y). Devuelve 0, sin hacer nada, si todas las ranuras están vivas.
int drone_spawn( World* w, float x, float y )
{
    int i = FREE_SLOT( w->drones );

    if( i < 0 )
        return 0;
    w->drones[ i ] = ( Drone ){ .alive = 1, .x = x, .y = y, .base_y = y, .phase = x * DRONE_PHASE_SKEW, .hp = DRONE_HP };
    return 1;
}

// lanza un tanque en la x de mundo. No se pide su y: la primera actualización lo pone sobre el suelo.
int tank_spawn( World* w, float x )
{
    int i = FREE_SLOT( w->tanks );

    if( i < 0 )
        return 0;
    w->tanks[ i ] = ( Tank ){ .alive = 1, .x = x, .hp = TANK_HP, .reload = TANK_FIRST_RELOAD };
    return 1;
}

// dispara un disparo enemigo desde (x, y) en la dirección (dx, dy), que no necesita tener longitud 1
void enemy_fire( World* w, float x, float y, float dx, float dy )
{
    int i = FREE_SLOT( w->enemy_shots );
    float length = sqrt( dx * dx + dy * dy );

    if( i < 0 || length == 0 )
        return;
    w->enemy_shots[ i ] = ( EnemyShot ){ .alive = 1, .x = x, .y = y,
                                         .vx = dx / length * ENEMY_SHOT_SPEED, .vy = dy / length * ENEMY_SHOT_SPEED };
}

// empieza una explosión en (x, y): la imagen, si hay ranura, y el sonido
void explode( World* w, float x, float y )
{
    int i = FREE_SLOT( w->blasts );

    if( i >= 0 )
        w->blasts[ i ] = ( Blast ){ .alive = 1, .x = x, .y = y };
    sfx_play( FX_BOOM );
}

// lanza los enemigos de una oleada: `count` de ellos, separados `gap` píxeles, el primero en la x de la oleada
void launch( World* w, const Wave* wave )
{
    for( int i = 0; i < wave->count; i++ )
    {
        float x = wave->x + i * wave->gap;
        int launched = wave->kind == KIND_TANK ? tank_spawn( w, x ) : drone_spawn( w, x, wave->y );

        if( !launched )
            break;                                  // no hay ranura libre: se omite el resto de la oleada
    }
}

// pone el mundo al principio de un nivel, con la puntuación y las vidas que trae el jugador
void world_start( World* w, int level, int score, int lives )
{
    memset( w, 0, sizeof( World ) );
    w->level = &levels[ level ];
    w->map = w->level->map;
    w->scroll = w->level->scroll;
    w->score = score;
    w->lives = lives;
    ship_spawn( w );
}

// empieza un nivel: el mundo, y la música desde su primera nota
void level_begin( World* w, int level, int score, int lives )
{
    world_start( w, level, score, lives );
    music_start( SND_THEME, MUSIC_VOLUME );
}

// ------------------------------------------------------------------------------------------ daño

// la nave ha sido alcanzada: una explosión, una vida menos, y o bien el final o un nuevo comienzo. No pasa nada mientras la
// nave está protegida, o si ya no está.
void ship_hit( World* w )
{
    if( !w->ship.alive || w->ship.protection > 0 )
        return;

    explode( w, w->ship.x, w->ship.y );
    sfx_play( FX_HURT );
    w->lives--;
    if( w->lives <= 0 )
    {
        w->ship.alive = 0;
        w->phase = PHASE_LOST;
        w->timer = LOST_FRAMES;
        return;
    }
    ship_spawn( w );                                // de vuelta a la posición inicial, protegida durante un rato
}

// un dron pierde puntos de vida y destella; sin ninguno explota y se paga su puntuación
void drone_hit( World* w, Drone* d, int damage )
{
    d->hp -= damage;
    d->flash = HIT_FLASH;
    if( d->hp <= 0 )
    {
        d->alive = 0;
        explode( w, d->x, d->y );
        w->score += DRONE_SCORE;
    }
}

// lo mismo para un tanque
void tank_hit( World* w, Tank* t, int damage )
{
    t->hp -= damage;
    t->flash = HIT_FLASH;
    if( t->hp <= 0 )
    {
        t->alive = 0;
        explode( w, t->x, t->y );
        w->score += TANK_SCORE;
    }
}

// --------------------------------------------------------------------------------- actualización

// hace volar la nave: la velocidad de la cámara más la del jugador, sin salir de la pantalla; dispara mientras se mantiene A
void ship_update( World* w, const Pad* pad )
{
    Ship* s = &w->ship;
    int dx, dy;

    pad_direction( pad, &dx, &dy );
    s->x += w->scroll + dx * SHIP_SPEED;            // va montada en la cámara, y se mueve encima de ella
    s->y += dy * SHIP_SPEED;

    if( s->x < w->camera + SHIP_MARGIN_X )                s->x = w->camera + SHIP_MARGIN_X;
    if( s->x > w->camera + screen_width - SHIP_MARGIN_X ) s->x = w->camera + screen_width - SHIP_MARGIN_X;
    if( s->y < SHIP_MIN_Y )                               s->y = SHIP_MIN_Y;
    if( s->y > SHIP_MAX_Y )                               s->y = SHIP_MAX_Y;

    s->anim = ( s->anim + 1 ) % ( SHIP_FRAMES * SHIP_FRAME_TICKS );

    if( s->cooldown > 0 )
        s->cooldown--;
    if( pad_held( pad, PAD_A ) && s->cooldown == 0 )
    {
        shot_fire( w, s->x + SHIP_MUZZLE_X, s->y );
        s->cooldown = SHIP_COOLDOWN;
        sfx_play( FX_SHOOT );
    }

    if( s->protection > 0 )
        s->protection--;
}

// mueve todos los disparos; uno que ha salido de la pantalla por la derecha, o está dentro del suelo, desaparece
void shots_update( World* w )
{
    for( int i = 0; i < MAX_SHOTS; i++ )
    {
        Shot* s = &w->shots[ i ];

        if( !s->alive )
            continue;
        s->x += SHOT_SPEED + w->scroll;
        if( s->x > w->camera + screen_width + 20 || solid( w->map, s->x, s->y ) )
            s->alive = 0;
    }
}

// mueve cada dron a lo largo de su onda; uno que se ha quedado detrás de la cámara desaparece
void drones_update( World* w )
{
    for( int i = 0; i < MAX_DRONES; i++ )
    {
        Drone* d = &w->drones[ i ];

        if( !d->alive )
            continue;
        if( d->flash > 0 )
            d->flash--;
        d->phase += DRONE_PHASE_STEP;               // antes de usarla: el primer fotograma ya va un paso por delante
        d->x -= DRONE_SPEED;
        d->y = d->base_y + DRONE_AMPLITUDE * sin( d->phase );
        d->anim = ( d->anim + 1 ) % ( DRONE_FRAMES * DRONE_FRAME_TICKS );
        if( d->x < w->camera - 40 )
            d->alive = 0;
    }
}

// mueve cada tanque: sigue el suelo, dispara cuando puede, y desaparece cuando queda detrás de la cámara
void tanks_update( World* w )
{
    for( int i = 0; i < MAX_TANKS; i++ )
    {
        Tank* t = &w->tanks[ i ];

        if( !t->alive )
            continue;
        if( t->flash > 0 )
            t->flash--;
        t->x -= TANK_SPEED;
        t->y = ground_top( w->map, ( int )t->x / TILE ) - TANK_HALF_H;      // sobre el suelo, en cada fotograma
        t->anim = ( t->anim + 1 ) % ( TANK_FRAMES * TANK_FRAME_TICKS );

        if( t->reload > 0 )
            t->reload--;
        if( t->reload == 0 && w->ship.alive && t->x - w->ship.x > TANK_RANGE &&
            t->x > w->camera && t->x < w->camera + screen_width )
        {
            enemy_fire( w, t->x, t->y - TANK_MUZZLE_Y, w->ship.x - t->x, w->ship.y - t->y );
            t->reload = TANK_RELOAD;
        }
        if( t->x < w->camera - 60 )
            t->alive = 0;
    }
}

// mueve todos los disparos enemigos; uno que sale de la pantalla o del mundo, o entra en el suelo, desaparece
void enemy_shots_update( World* w )
{
    for( int i = 0; i < MAX_ENEMY_SHOTS; i++ )
    {
        EnemyShot* s = &w->enemy_shots[ i ];

        if( !s->alive )
            continue;
        s->x += s->vx;
        s->y += s->vy;
        if( !on_screen( w, s->x, 8 ) || s->y < 0 || s->y > screen_height || solid( w->map, s->x, s->y ) )
            s->alive = 0;
    }
}

// envejece cada explosión; a los veinte fotogramas su ranura vuelve a quedar libre
void blasts_update( World* w )
{
    for( int i = 0; i < MAX_BLASTS; i++ )
    {
        Blast* b = &w->blasts[ i ];

        if( !b->alive )
            continue;
        b->age++;
        if( b->age >= BLAST_FRAMES * BLAST_FRAME_TICKS )
            b->alive = 0;
    }
}

// lanza todas las oleadas que tocan: la tabla está ordenada, así que solo hay que preguntar por la siguiente
void waves_update( World* w )
{
    const Wave* wave = &w->level->waves[ w->next_wave ];

    while( wave->x >= 0 && w->camera + screen_width + WAVE_LEAD >= wave->x )
    {
        launch( w, wave );
        w->next_wave++;
        wave = &w->level->waves[ w->next_wave ];
    }
}

// la cámara avanza a la derecha; al final del mundo se detiene, y el nivel queda superado (una sola vez)
void camera_update( World* w )
{
    if( w->camera < CAMERA_END )
    {
        w->camera += w->scroll;
        return;
    }
    w->camera = CAMERA_END;
    if( w->phase == PHASE_PLAYING )
    {
        w->phase = PHASE_CLEARED;
        w->timer = CLEAR_FRAMES;
        sfx_play( FX_CLEAR );
    }
}

// ---------------------------------------------------------------------------------------- colisiones

// ¿está alguno de los cinco puntos del contorno de la nave dentro de un tile sólido?
int ship_in_terrain( const World* w )
{
    float x = w->ship.x;
    float y = w->ship.y;

    return solid( w->map, x + 18, y ) || solid( w->map, x - 18, y - 8 ) || solid( w->map, x - 18, y + 8 ) ||
           solid( w->map, x, y + 11 ) || solid( w->map, x, y - 11 );
}

// un disparo contra los enemigos: el primer dron o tanque con el que se solapa recibe uno de daño, y el disparo se gasta
void shot_collide( World* w, Shot* s )
{
    for( int i = 0; i < MAX_DRONES; i++ )
    {
        Drone* d = &w->drones[ i ];

        if( d->alive && overlap( s->x, s->y, d->x, d->y, SHOT_HALF_W + DRONE_HALF_W, SHOT_HALF_H + DRONE_HALF_H ) )
        {
            drone_hit( w, d, 1 );
            s->alive = 0;
            return;
        }
    }
    for( int i = 0; i < MAX_TANKS; i++ )
    {
        Tank* t = &w->tanks[ i ];

        if( t->alive && overlap( s->x, s->y, t->x, t->y, SHOT_HALF_W + TANK_HALF_W, SHOT_HALF_H + TANK_HALF_H ) )
        {
            tank_hit( w, t, 1 );
            s->alive = 0;
            return;
        }
    }
}

// la nave contra los drones, luego los tanques, luego los disparos enemigos: en cada grupo lo primero con lo que se solapa recibe
// cinco de daño (así que queda destruido), y la nave queda alcanzada
void ship_collide( World* w )
{
    const Ship* s = &w->ship;

    for( int i = 0; i < MAX_DRONES; i++ )
    {
        Drone* d = &w->drones[ i ];

        if( d->alive && overlap( s->x, s->y, d->x, d->y, SHIP_HALF_W + DRONE_HALF_W, SHIP_HALF_H + DRONE_HALF_H ) )
        {
            drone_hit( w, d, SHIP_DAMAGE );
            ship_hit( w );
            break;
        }
    }
    for( int i = 0; i < MAX_TANKS; i++ )
    {
        Tank* t = &w->tanks[ i ];

        if( t->alive && overlap( s->x, s->y, t->x, t->y, SHIP_HALF_W + TANK_HALF_W, SHIP_HALF_H + TANK_HALF_H ) )
        {
            tank_hit( w, t, SHIP_DAMAGE );
            ship_hit( w );
            break;
        }
    }
    for( int i = 0; i < MAX_ENEMY_SHOTS; i++ )
    {
        EnemyShot* e = &w->enemy_shots[ i ];

        if( e->alive && overlap( s->x, s->y, e->x, e->y, SHIP_HALF_W + ENEMY_SHOT_HALF, SHIP_HALF_H + ENEMY_SHOT_HALF ) )
        {
            e->alive = 0;
            ship_hit( w );
            break;
        }
    }
}

// todas las colisiones de un fotograma, en el orden que dan las reglas
void world_collide( World* w )
{
    if( w->ship.alive && ship_in_terrain( w ) )
        ship_hit( w );
    for( int i = 0; i < MAX_SHOTS; i++ )
    {
        if( w->shots[ i ].alive )
            shot_collide( w, &w->shots[ i ] );
    }
    if( w->ship.alive )
        ship_collide( w );
}

// ------------------------------------------------------------------------------------ un fotograma de lógica

// un fotograma del nivel, en el orden de las reglas: temporizador, cámara, oleadas, objetos móviles, colisiones
void world_update( World* w, const Pad* pad )
{
    if( w->phase != PHASE_PLAYING && w->timer > 0 )
        w->timer--;
    camera_update( w );
    waves_update( w );
    if( w->ship.alive )
        ship_update( w, pad );
    tanks_update( w );
    drones_update( w );
    shots_update( w );
    enemy_shots_update( w );
    blasts_update( w );
    world_collide( w );
}

// ¿se ha superado el nivel, y se ha agotado la pausa que sigue?
int world_cleared( const World* w )
{
    return w->phase == PHASE_CLEARED && w->timer <= 0;
}

// ¿se ha perdido la última vida, y se ha agotado la pausa que sigue?
int world_lost( const World* w )
{
    return w->phase == PHASE_LOST && w->timer <= 0;
}

// -------------------------------------------------------------------------------------- dibujo

// dibuja una imagen del fondo, desplazada a la izquierda según su parte de la cámara. La imagen mide 640 de ancho y
// se repite: cuando el desplazamiento es mayor que 0, una segunda copia rellena el hueco de la derecha
void draw_layer( int region, int top, float factor, float camera )
{
    int offset = ( int )( camera * factor ) % LAYER_W;      // 0 .. 639

    select_texture( TEX_BACKDROP );
    select_region( region );
    draw_region_at( -offset, top );
    if( offset > 0 )
        draw_region_at( LAYER_W - offset, top );
}

// dibuja el suelo: solo las columnas que están en pantalla, y solo los tiles que no están vacíos
void draw_ground( TileMap map, float camera )
{
    int cam_x = ( int )camera;
    int first = cam_x / TILE;
    int last = first + screen_width / TILE;     // 16 columnas más allá: 17 cubren la pantalla con cualquier desplazamiento

    if( last >= MAP_COLS )
        last = MAP_COLS - 1;

    select_texture( TEX_SHEET );
    for( int row = 0; row < MAP_ROWS; row++ )
    {
        const char* line = map[ row ];
        int y = row * TILE;

        for( int col = first; col <= last; col++ )
        {
            char tile = line[ col ];

            if( tile == '.' )
                continue;
            select_region( tile == '=' ? R_GRASS : tile == '#' ? R_DIRT : R_ROCK );
            draw_region_at( col * TILE - cam_x, y );
        }
    }
}

// dibuja un enemigo: rojo mientras destella, y tal cual el resto del tiempo
void draw_enemy( const World* w, int region, float x, float y, int flash )
{
    int sx = ( int )( x - w->camera );

    if( flash > 0 )
        put_tinted( region, sx, ( int )y, HIT_TINT );
    else
        put( region, sx, ( int )y );
}

// dibuja los tanques que están en la pantalla
void tanks_draw( const World* w )
{
    for( int i = 0; i < MAX_TANKS; i++ )
    {
        const Tank* t = &w->tanks[ i ];

        if( t->alive && on_screen( w, t->x, TANK_HALF_W + 4 ) )
            draw_enemy( w, R_TANK0 + t->anim / TANK_FRAME_TICKS, t->x, t->y, t->flash );
    }
}

// dibuja los drones que están en la pantalla
void drones_draw( const World* w )
{
    for( int i = 0; i < MAX_DRONES; i++ )
    {
        const Drone* d = &w->drones[ i ];

        if( d->alive && on_screen( w, d->x, DRONE_HALF_W + 4 ) )
            draw_enemy( w, R_DRONE0 + d->anim / DRONE_FRAME_TICKS, d->x, d->y, d->flash );
    }
}

// dibuja los disparos que están en la pantalla
void shots_draw( const World* w )
{
    for( int i = 0; i < MAX_SHOTS; i++ )
    {
        const Shot* s = &w->shots[ i ];

        if( s->alive && on_screen( w, s->x, SHOT_HALF_W + 4 ) )
            put( R_SHOT, ( int )( s->x - w->camera ), ( int )s->y );
    }
}

// dibuja los disparos enemigos que están en la pantalla
void enemy_shots_draw( const World* w )
{
    for( int i = 0; i < MAX_ENEMY_SHOTS; i++ )
    {
        const EnemyShot* s = &w->enemy_shots[ i ];

        if( s->alive && on_screen( w, s->x, ENEMY_SHOT_HALF + 4 ) )
            put( R_ENEMYSHOT, ( int )( s->x - w->camera ), ( int )s->y );
    }
}

// dibuja las explosiones que están en la pantalla: una imagen por cada cuatro fotogramas de edad
void blasts_draw( const World* w )
{
    for( int i = 0; i < MAX_BLASTS; i++ )
    {
        const Blast* b = &w->blasts[ i ];

        if( b->alive && on_screen( w, b->x, 12 ) )
            put( R_BOOM0 + b->age / BLAST_FRAME_TICKS, ( int )( b->x - w->camera ), ( int )b->y );
    }
}

// dibuja la nave, con su fotograma de llama; mientras está protegida se dibuja en uno de cada dos grupos de cuatro fotogramas
void ship_draw( const World* w )
{
    const Ship* s = &w->ship;

    if( ( s->protection / 4 ) % 2 == 0 )
        put( R_SHIP0 + s->anim / SHIP_FRAME_TICKS, ( int )( s->x - w->camera ), ( int )s->y );
}

// el HUD: la puntuación, un icono de vida por cada vida que queda, y el nombre del nivel
void hud_draw( const World* w )
{
    text_at( 10, 6, 1, color_white, "SCORE" );
    number_at( 70, 6, color_white, w->score, 6 );
    for( int i = 0; i < w->lives; i++ )
        put( R_LIFE, 300 + 26 * i, 16 );
    text_right( 630, 6, color_white, w->level->name );
}

// las dos capas del fondo, primero la lejana
void draw_backdrop( float camera )
{
    draw_layer( B_STARS, STARS_TOP, STARS_FACTOR, camera );
    draw_layer( B_MOUNTAINS, MOUNTAINS_TOP, MOUNTAINS_FACTOR, camera );
}

// un fotograma del nivel, de atrás hacia delante: fondo, suelo, enemigos, disparos, explosiones, nave, HUD
void world_draw( const World* w )
{
    draw_backdrop( w->camera );
    draw_ground( w->map, w->camera );
    tanks_draw( w );
    drones_draw( w );
    shots_draw( w );
    enemy_shots_draw( w );
    blasts_draw( w );
    if( w->ship.alive )
        ship_draw( w );
    hud_draw( w );
}

// ---------------------------------------------------------------------------------------- el juego

// las pantallas del juego
enum State { STATE_TITLE, STATE_PLAY, STATE_END };

// todo lo que sobrevive a un nivel: la pantalla, el mando y el nivel que se está jugando
typedef struct
{
    int   state;
    int   frame;            // fotogramas desde que empezó el programa (el parpadeo del título)
    Pad   pad;
    float title_camera;     // el fondo del título se desliza por sí solo
    int   level;            // el índice del nivel que se está jugando
    int   paused;           // 1 mientras START tiene congelado el nivel
    int   won;              // en la pantalla final: 1 para YOU WIN, 0 para GAME OVER
    int   score;            // en la pantalla final: lo que puntuó el jugador
    World world;
} Game;

Game game;

// todo cambio de pantalla pasa por aquí, así que entrar en una tiene un solo sitio donde prepararla. Entrar en
// STATE_END espera que g->won y g->score estén fijados.
void change_state( Game* g, int next )
{
    switch( next )
    {
        case STATE_TITLE:
            music_stop();
            g->title_camera = 0;
            break;

        case STATE_PLAY:                            // una partida nueva: nivel 1, sin puntuación, todas las vidas
            g->level = 0;
            g->paused = 0;
            level_begin( &g->world, 0, 0, START_LIVES );
            break;

        case STATE_END:
            music_stop();
            break;
    }
    g->state = next;
}

// el título: el fondo se desliza; START o A empiezan una partida
void update_title( Game* g )
{
    g->title_camera += TITLE_SCROLL;
    if( pad_pressed( &g->pad, PAD_START ) || pad_pressed( &g->pad, PAD_A ) )
        change_state( g, STATE_PLAY );
}

// el nivel: START lo pausa (y la música con él) y lo reanuda; si no, se ejecuta, y cómo termine
// decide lo que viene después
void update_play( Game* g )
{
    World* w = &g->world;

    if( pad_pressed( &g->pad, PAD_START ) )
    {
        g->paused = !g->paused;
        if( g->paused )
            music_pause();
        else
            music_resume();
    }
    if( g->paused )
        return;

    world_update( w, &g->pad );
    if( world_cleared( w ) )
    {
        if( g->level + 1 < LEVEL_COUNT )
        {
            g->level++;                             // el siguiente nivel, con la puntuación y las vidas que se llevan
            level_begin( w, g->level, w->score, w->lives );
        }
        else
        {
            g->won = 1;
            g->score = w->score;
            change_state( g, STATE_END );
        }
    }
    else if( world_lost( w ) )
    {
        g->won = 0;
        g->score = w->score;
        change_state( g, STATE_END );
    }
}

// el final: START vuelve al título
void update_end( Game* g )
{
    if( pad_pressed( &g->pad, PAD_START ) )
        change_state( g, STATE_TITLE );
}

// un fotograma del juego: leer el mando y hacer lo que diga la pantalla actual (no dibuja nada)
void game_update( Game* g )
{
    pad_read( &g->pad, 0 );

    switch( g->state )
    {
        case STATE_TITLE: update_title( g ); break;
        case STATE_PLAY:  update_play( g );  break;
        case STATE_END:   update_end( g );   break;
    }
}

// el título: el fondo deslizándose, el nombre, los controles y un aviso que parpadea dos veces por segundo
void draw_title( const Game* g )
{
    draw_backdrop( g->title_camera );
    text_centered( 110, 4, color_yellow, "STARFALL" );
    text_centered( 200, 1, color_white, "D-PAD: FLY    A: FIRE    START: PAUSE" );
    if( ( g->frame / BLINK_FRAMES ) % 2 == 0 )
        text_centered( 260, 1, color_white, "PRESS START" );
}

// el final: cómo terminó, la puntuación con seis dígitos, y la salida
void draw_end( const Game* g )
{
    text_centered( 110, 3, color_yellow, g->won ? "YOU WIN" : "GAME OVER" );
    text_centered( 190, 1, color_white, "SCORE" );
    number_at( ( screen_width - 6 * bios_character_width ) / 2, 215, color_white, g->score, 6 );
    text_centered( 280, 1, color_white, "PRESS START" );
}

// un fotograma de imagen: borrar, y luego dibujar lo que diga la pantalla actual (no cambia nada)
void game_draw( const Game* g )
{
    clear_screen( color_black );

    switch( g->state )
    {
        case STATE_TITLE: draw_title( g );          break;
        case STATE_PLAY:  world_draw( &g->world );  break;
        case STATE_END:   draw_end( g );            break;
    }
}

// ---------------------------------------------------------------------------------------- main

int main( void )
{
    define_regions();
    sfx_init();
    change_state( &game, STATE_TITLE );

    while( 1 )
    {
        game_update( &game );
        game_draw( &game );
        end_frame();
        game.frame++;
    }
    return 0;
}
```
</details>

## Compílalo

```sh
$ cd examples/scroller
$ python3 -I make_assets.py           # solo para regenerar assets/: ya están en el repositorio
$ mkdir -p obj
$ v32cc scroller.c -o obj/scroller.asm --rom-xml obj/scroller.xml && ./Make.sh
...
BUILD SUCCESSFUL
$ v32sim -r --fast --max-frames=1500 --input='START@100-102,A@110-1500,RIGHT@150-400,UP@420-470,DOWN@500-540' \
         --screenshot-at=300,500 --screenshot-file=/tmp/shot-%d.png bin/scroller.v32 </dev/null
```

`obj/scroller.xml` es lo que `v32cc` dedujo de las indicaciones de `art.h` y `sounds.h`: dos texturas, `sheet` y `backdrop`, y cinco sonidos. Juega a `bin/scroller.v32` en el emulador: la **cruceta** mueve la nave, **A** dispara, **START** empieza, pausa y reanuda, y sale de la pantalla final. Todos los pasos se compilan igual; los pasos 1 a 7 no tienen sonidos en su XML.

## Ideas para ampliarlo

- **Un tercer nivel.** Añade un mapa a `make_assets.py`, una tabla de oleadas a `levels.h` y una fila a `levels[]`; cambia `LEVEL_COUNT`. Nada en `scroller.c` nombra un nivel.
- **Un enemigo nuevo.** Un tercer tipo en `Kind`, un struct, un pool, `*_spawn`, `*_update`, `*_draw`, un `case` más en `launch` y un bucle más en `world_collide`. Después fíjate en cuánto de todo eso es igual que el tanque: ahí es donde un struct `Enemy` compartido empezaría a compensar.
- **Un potenciador.** Un pool de objetos que caen y una segunda arma (tres disparos en abanico: solo cambian `shot_fire` y el tiempo de recarga).
- **Un jefe al final de un nivel.** Detén la cámara antes (`CAMERA_END` como campo de `Level`) y genera un tanque grande con muchos puntos de vida.
- **Una puntuación máxima en la tarjeta de memoria.** El capítulo 11 guardaba una tabla; la pantalla final tiene una puntuación y un hueco para un nombre ([capítulo 13](13-data-tilemaps-and-saves.es.md)).
- **Una capa de depuración.** `get_cycle_counter()` ([capítulo 6](06-game-loop-and-timing.es.md#el-presupuesto-de-ciclos)) impreso con `number_at` muestra el presupuesto en directo.
- **El mismo juego, de otra forma.** Lee los scrollers en [C++](../v32cxx/15-tutorial-scroller.es.md), [Lua](../v32lua/12-tutorial-scroller.es.md) y [ensamblador](../v32as/13-tutorial-scroller.es.md): los mismos números, otras formas.

---

← [11. Tutorial: Snake](11-tutorial-snake.es.md) · [Índice](README.es.md) · [13. Datos, mapas de tiles y la tarjeta de memoria](13-data-tilemaps-and-saves.es.md) →
