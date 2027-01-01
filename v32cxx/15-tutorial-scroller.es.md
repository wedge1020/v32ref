[English](15-tutorial-scroller.md) | **Español** | [Français](15-tutorial-scroller.fr.md)

# 15. Tutorial: un scroller

Este es el tercer juego de la serie, y el más grande: un pequeño juego de disparos horizontal llamado
*Starfall*. Una nave vuela sobre un terreno que se desplaza, delante de dos capas de fondo con paralaje,
y dispara a drones y tanques que llegan según una tabla de oleadas. Tiene una cámara, un mapa de tiles,
una jerarquía de entidades con `update()` y `draw()` virtuales, pools de objetos, una pista de música y
efectos de sonido, una pantalla de título, dos niveles y una pantalla de fin de partida.

Es el juego en el que C++ demuestra lo que vale. [Pong](13-tutorial-pong.es.md) y [Snake](14-tutorial-snake.es.md)
caben en unas pocas clases; aquí lo que importa es la *estructura*: una interfaz `Entity` a la que el
bucle de fotogramas llama sin saber qué hay detrás, un objeto `World` cuya vida es la vida de un nivel,
pools que nunca reservan memoria mientras el juego corre y niveles que son datos. No es una adaptación de
los scrollers en [Lua](../v32lua/12-tutorial-scroller.es.md) o en [ensamblador](../v32as/13-tutorial-scroller.es.md): el
juego es del mismo tipo, pero el diseño es el que les sienta bien a las clases. Necesitas los capítulos
[6](06-classes-and-objects.es.md) a [9](09-game-loop-and-scenes.es.md) (clases, `virtual`, pools, escenas) y
[10](10-graphics.es.md) a [12](12-sound.es.md) (`Sprite`, `Gamepad`, `Sound` y `Music` de la biblioteca de juego).
El juego terminado está en [`examples/scroller/`](examples/scroller/) y cada paso de abajo es un programa
completo en [`examples/scroller/steps/`](examples/scroller/steps/).

> [!NOTE]
> Todo lo de aquí se compiló con v32cxx `20270101-release` (sin avisos de v32c++, y del `compile` oficial
> solo el inofensivo `variable "Layer_vtable_instance" is not used`, la vtable de la clase abstracta `Layer`; también compila con `--compiler=v32cc`), se ejecutó en v32sim `20270101-release` con entrada guionizada,
> y se midió allí. Las capturas de pantalla y todas las cifras salen de esas ejecuciones.

## Contenido

- [El plan](#el-plan)
- [Memoria: un nivel es una sola reserva](#memoria-un-nivel-es-una-sola-reserva)
- [Paso 1: una cámara y capas de paralaje](#paso-1-una-cámara-y-capas-de-paralaje)
- [Paso 2: el terreno a partir de un mapa de tiles](#paso-2-el-terreno-a-partir-de-un-mapa-de-tiles)
- [Paso 3: entidades, un pool, la nave](#paso-3-entidades-un-pool-la-nave)
- [Paso 4: enemigos, oleadas y colisiones](#paso-4-enemigos-oleadas-y-colisiones)
- [Paso 5: sonido, escenas y niveles](#paso-5-sonido-escenas-y-niveles)
- [Medir el presupuesto del fotograma](#medir-el-presupuesto-del-fotograma)
- [El listado completo](#el-listado-completo)
- [Compílalo](#compílalo)
- [Ideas para ampliarlo](#ideas-para-ampliarlo)

## El plan

**La forma del programa.** Cinco ideas, cada una una clase o dos:

1. **`Entity` es la única interfaz.** Todo lo que se mueve (la nave, las balas, los enemigos, las
   explosiones) deriva de ella y redefine `update()`; la mayoría hereda `draw()`. El mundo los llama a
   través de un puntero a `Entity` y nunca pregunta de qué tipo es: esa es la llamada virtual del
   [capítulo 7](07-inheritance-and-virtual.es.md#funciones-virtuales).
2. **`Pool` en lugar de `new`.** Las balas y los enemigos aparecen y desaparecen docenas de veces por
   segundo. Cada tipo tiene un array fijo de objetos construido una sola vez; un pool entrega una ranura
   que no está `alive` y la recupera cuando la entidad muere. No se reserva ni se libera nada mientras el
   juego corre ([capítulo 8](08-memory.es.md#pools-de-objetos)).
3. **`World` es dueño de un nivel.** La cámara, las capas, el terreno y *todas* las entidades son
   miembros de un único objeto. Un nivel es un `new`; salir de él es un `delete`, que ejecuta los
   destructores de todo (RAII a escala de nivel). "Empezar de nuevo" es "crear otro".
4. **`Layer` es la interfaz del fondo.** Una imagen con paralaje y el mapa de tiles son ambos `Layer`s con
   un `draw(camera)` virtual; el mundo dibuja sus tres capas en un bucle.
5. **Los niveles son datos.** El mapa de tiles es una lista de cadenas y los enemigos salen de una tabla de
   registros `Wave`. Nada en el código nombra un nivel concreto.

```mermaid
classDiagram
    class Entity {
        +World* world
        +bool alive
        +Vec2 pos
        +Vec2 vel
        +spawn(x, y)*
        +update()*
        +draw(camera)*
        +onHit(damage)*
    }
    Entity <|-- Ship
    Entity <|-- Shot
    Entity <|-- Enemy
    Entity <|-- EnemyShot
    Entity <|-- Explosion
    Enemy <|-- Drone
    Enemy <|-- Tank
    class Layer {
        +draw(camera)*
    }
    Layer <|-- ParallaxLayer
    Layer <|-- TileLayer
    class Pool {
        +Entity* items[]
        +acquire()
        +update()
        +draw(camera)
    }
    class World {
        +Camera camera
        +Layer* layers[]
        +Ship ship
        +Shot shots[24]
        +Drone drones[12]
        +start()
        +update()
        +draw()
    }
    World *-- Ship
    World *-- Pool
    World o-- Layer
    Pool o-- Entity
    class Scene {
        +update()*
        +draw()*
    }
    Scene <|-- TitleScene
    Scene <|-- PlayScene
    Scene <|-- EndScene
    PlayScene *-- World
```

(`*` marca una función virtual.) El fotograma es el del [capítulo 9](09-game-loop-and-scenes.es.md#el-modelo-de-fotograma):
el `Game::run` de la biblioteca lee los mandos, llama al `update()` de la escena actual, borra la pantalla,
llama a `draw()` y termina el fotograma. La escena de juego le pasa ambas cosas a su `World`:

```mermaid
flowchart TD
    A["Game::run: mandos, scene->update()"] --> B["PlayScene::update"]
    B --> C["World::update"]
    C --> C1["la cámara avanza; spawnWaves()"]
    C1 --> C2["ship.update(); cada pool: update() en cada entidad viva"]
    C2 --> C3["collide(): disparos contra enemigos, nave contra todo"]
    A --> D["clear_screen; PlayScene::draw"]
    D --> E["World::draw: capas de atrás adelante, luego cada pool, la nave, el HUD"]
    E --> F["end_frame()"]
```

**Coordenadas.** El nivel es más ancho que la pantalla (4.000 píxeles; la pantalla muestra 640). Todo lo
que existe tiene una posición en el **mundo**; la **cámara** es la x del mundo del borde izquierdo de la
pantalla, y crece en cada fotograma según la velocidad de desplazamiento del nivel. Solo el dibujo
convierte, con una resta: `screen_x = world_x -
camera.x`. La nave también vive en coordenadas del mundo: suma la velocidad de la cámara a su propio
movimiento, así que se deja llevar y el jugador la mueve *encima* del desplazamiento. No hay
desplazamiento vertical, así que una y del mundo es una y de la pantalla.

**Archivos.**

| Archivo | Qué es |
|---|---|
| `assets/sheet.png` | 256 x 256: tiles del terreno, nave, dron, tanque, disparos, fotogramas de la explosión |
| `assets/backdrop.png` | 640 x 500: las dos imágenes con paralaje (estrellas; montañas) |
| `assets/layout.hpp` | *generado*: los números de región (`RegShip0`, ...) y las funciones que definen las regiones |
| `assets/terrain1.hpp`, `terrain2.hpp` | *generados*: los dos mapas de tiles, una cadena por fila |
| `assets/theme.wav`, `shoot.wav`, `boom.wav`, `hurt.wav`, `clear.wav` | el sonido |
| `make_assets.py` | regenera todo lo anterior (solo la biblioteca estándar de Python 3) |
| `camera.hpp`, `layers.hpp`, `tilemap.hpp` | `Camera`; `Layer`, `ParallaxLayer`; `TileMap`, `TileLayer` |
| `entity.hpp`, `actors.hpp`, `actors.cpp` | `Entity` y `Pool`; las clases derivadas de `Entity` (declaradas, y luego sus métodos) |
| `levels.hpp`, `world.hpp` | los niveles como datos; `World` |
| `scroller.cpp` | las indicaciones de cartucho, los recursos compartidos, las tres escenas y `main()` |
| `steps/step1` ... `steps/step4` | el programa tal como queda tras cada paso, una carpeta por paso (el paso 5 es la carpeta de arriba) |
| `steps/src/`, `steps/make_steps.py` | el original anotado del que se recortan los pasos (consulta [Compílalo](#compílalo)) |
| `bench/dispatch.cpp` | una microprueba de rendimiento para [Medir el presupuesto del fotograma](#medir-el-presupuesto-del-fotograma) |

El código usa la biblioteca de juego compartida de [`examples/lib/`](examples/lib/README.es.md) (`Vec2`, `Sprite`, `Animation`,
`Text`, `Gamepad`, `Sound`, `Music`, `Scene`, `Game`); se incluye entera con
`#include "../lib/gamelib.hpp"`.

**Lo que los compiladores nos obligaron a escribir de otra manera.** El subconjunto de C++ que acepta v32cxx ([capítulo 5](05-cpp-on-vircon32.es.md#lo-que-no-hay)) y los compiladores de C que tiene detrás
dieron forma a algunos detalles. Están reunidos aquí para que más adelante no parezcan arbitrarios (la versión 20261128 necesitaba más: una función auxiliar `place()` en lugar de `Entity::spawn(x, y)`, constantes de enum para los tamaños de los arrays y un solo constructor por función float sobrecargada; la 20261129 ya no):

| Dónde | Qué | En su lugar |
|---|---|---|
| inicializadores globales | v32cc no acepta una variable `const int` en un inicializador global (el compilador oficial sí) | un `#define` para el ancho del mapa |
| tablas de datos | v32cc rechaza `sizeof(table) / sizeof(table[0])` en un inicializador global | una entrada centinela (una oleada con `x` igual a -1) cierra la tabla |
| clases | no hay miembros `static`, clases anidadas ni enums con ámbito de clase | enums y funciones de ámbito de archivo |

## Memoria: un nivel es una sola reserva

El [capítulo 8](08-memory.es.md#dónde-viven-los-objetos) enumera dónde puede vivir un objeto. El scroller usa tres
sitios, uno para cada duración:

* **Ámbito de archivo**, para lo que vive tanto como el programa: los dos `SpriteSheet` y los objetos
  `Sound` y `Music`. v32cxx construye los objetos de ámbito de archivo al principio de `main()`.
* **El montón, una vez por nivel**: `new PlayScene(...)`. La escena contiene un `World`, que contiene la
  nave y *todo el almacenamiento de los pools*: `Shot shots[24]`, `Drone drones[12]`, etcétera, como
  arrays de objetos guardados por valor. Construir la `PlayScene` los construye todos, uno tras otro;
  borrarla ejecuta todos los destructores. `Game::change()` borra la escena a la que sustituye, así que la
  memoria del nivel se libera cuando la siguiente escena toma el relevo.
* **La pila**: valores temporales, como un `Vec2` devuelto por valor.

¿Cuánto ocupa un nivel? Un programa de prueba de un solo uso (el `main()` de `scroller.cpp` sustituido por
unas líneas que llaman a `sizeof`, `new` y `delete` entre lecturas de `get_cycle_counter()`) imprimió esto:

| | |
|---|---|
| `sizeof(PlayScene)` | 1.707 palabras |
| `new PlayScene()` | 21.136 ciclos |
| su `delete` | 2.360 ciclos |

Unos 7 KB de RAM, y un `new` que cuesta menos de una décima parte de los 250.000 ciclos de un fotograma,
pagado una sola vez al principio de un nivel. La alternativa, `new Shot` para cada bala y `delete` cuando
sale de la pantalla, pagaría una llamada al asignador en cada disparo y dejaría huecos en el montón; un
pool no paga nada después del arranque y *no puede* quedarse sin memoria en mitad de un combate (lo que se
le acaban son las ranuras, y `acquire()` lo indica devolviendo 0: el juego simplemente se queda sin esa bala).

## Paso 1: una cámara y capas de paralaje

El primer programa dibuja dos capas de fondo que se deslizan a velocidades distintas mientras la cámara
avanza sola a 1,5 píxeles por fotograma. Todavía no hay nada interactivo.

La cámara es un valor pequeño con tres tareas: recordar dónde está la pantalla, moverse y decir si algo
está en ella.

```cpp
#pragma once
// camera.hpp: la cámara horizontal.
//
// El mundo es más ancho que la pantalla.  Todo lo que existe vive en coordenadas del MUNDO; solo
// el dibujo convierte a coordenadas de PANTALLA, restando la cámara.  No hay desplazamiento
// vertical, así que una y del mundo ya es una y de la pantalla.

// La x del mundo del borde izquierdo de la pantalla, y lo rápido que se mueve.
class Camera {
public:
    float x;
    float speed;                       // píxeles del mundo por fotograma

    Camera(float scrollSpeed = 0.0) : x(0.0), speed(scrollSpeed) {}

    void update() { x += speed; }

    // ¿Está en pantalla algo centrado en worldX, de "half" píxeles de ancho a cada lado?
    bool sees(float worldX, float half) const {
        return worldX + half > x && worldX - half < x + screen_width;
    }
};
```

`sees()` es la función más útil de la cámara: todo `draw()` que pueda llamarse para algo fuera de la
pantalla debería preguntarle primero. La GPU cobra el tamaño completo de una región aunque esté casi
(o del todo) fuera de la pantalla, así que dibujar algo que no se puede ver es puro desperdicio
([capítulo 10](10-graphics.es.md#el-presupuesto-de-píxeles)).

El fondo es un `Layer`, una clase abstracta con una función virtual pura, y `ParallaxLayer` es la
primera implementación:

```cpp
#pragma once
// layers.hpp: lo que se dibuja detrás de la acción, de atrás adelante, cada cosa un Layer.

// Lo que sabe hacer toda capa de fondo: dibujarse para una cámara dada.
class Layer {
public:
    virtual ~Layer() {}
    virtual void draw(const Camera &cam) = 0;
};

// Una imagen que se repite en horizontal y se desliza a una fracción de la velocidad de la
// cámara: cuanto menor es el factor, más lejos parece estar.
class ParallaxLayer : public Layer {
public:
    int texture;
    int region;
    int width;                         // de la región, en píxeles: la distancia de repetición
    float top;                         // y de pantalla del borde superior de la región
    float factor;                      // 0.0 = fija, 1.0 = se mueve con el mundo

    ParallaxLayer(int tex = -1, int reg = 0, int w = 640, float y = 0.0, float f = 0.5)
        : texture(tex), region(reg), width(w), top(y), factor(f) {}

    void draw(const Camera &cam) {
        int offset = (int)(cam.x * factor) % width;       // 0 .. width-1
        select_texture(texture);
        select_region(region);
        draw_region_at(-offset, (int)top);                // la imagen, desplazada a la izquierda
        if (offset > 0) draw_region_at(width - offset, (int)top);   // su repetición llena el hueco
    }
};
```

Una capa con paralaje es una imagen que se repite cada `width` píxeles y se mueve a `factor` veces la
velocidad de la cámara: las estrellas a 0,1, las montañas a 0,35. El desplazamiento es `cam.x * factor`
ajustado al ancho de la imagen; la imagen se dibuja en `-offset` y, cuando queda parte del hueco, una vez
más en `width - offset`. (Por eso las imágenes se hicieron para encajar en mosaico: `make_assets.py`
construye las montañas con un número entero de periodos de seno.) `ParallaxLayer` tiene un constructor
con argumentos por defecto, así que puede ser un miembro construido en la lista de inicialización del
`World` y también construirse por defecto.

El `World` del paso 1 contiene una cámara, dos capas y un array de `Layer *`. El bucle de `draw()` no
sabe qué tipo de capas tiene:

```cpp
#pragma once
// world.hpp: el World es dueño de todo lo que existe mientras se juega un nivel: la cámara, las
// capas de fondo, el terreno y cada entidad, en pools cuyo almacenamiento forma parte del objeto.
// Construir un World no reserva nada en tiempo de ejecución salvo el propio World; borrar uno
// lo libera todo.  "Empezar el nivel de nuevo" es "crear un World nuevo".

class World {
public:
    Game *game = 0;
    const Gamepad *pad = 0;
    Camera camera;
    ParallaxLayer stars;
    ParallaxLayer mountains;
    Layer *layers[3];
    int layerCount = 0;

    World()
        : camera(1.5),
          stars(Backdrop, RegStars, 640, 0.0, 0.1),
          mountains(Backdrop, RegMountains, 640, 220.0, 0.35)
    {
        layers[layerCount++] = &stars;
        layers[layerCount++] = &mountains;
    }

    // Empieza un nivel.  La escena lo llama cuando pasa a ser la actual, porque solo entonces
    // conoce el Game (y por tanto el mando).
    void start(Game *g, int levelNumber, int startScore, int startLives) {
        game = g;
        pad = &g->pad1;
    }

    void update() {
        float endX = 1000000.0;                    // no hay final hasta que haya un mapa
        if (camera.x < endX) {
            camera.update();
        } else {
            camera.x = endX;
        }
    }

    void draw() {
        for (int i = 0; i < layerCount; i++) layers[i]->draw(camera);
    }

};
```

Y el programa: la escena que es dueña del mundo, y `main()`. (El comentario de cabecera de `scroller.cpp`
describe el juego terminado, y las listas de archivos que contiene crecen a medida que los pasos añaden
archivos.)

```cpp
// scroller.cpp: "Starfall", un juego de disparos de desplazamiento lateral en C++ para Vircon32.
//
//   v32c++ --silence-unused-args -o obj/scroller.c scroller.cpp && ./Make.sh
//
// La cruceta mueve la nave, A dispara, Start pausa.  Organización: camera.hpp, layers.hpp, tilemap.hpp
// (el fondo y el suelo), entity.hpp, actors.hpp y actors.cpp (lo que se mueve),
// levels.hpp (los niveles como datos), world.hpp (un nivel en juego).  Este archivo tiene las
// indicaciones de cartucho, los recursos compartidos y las escenas.

#title "Starfall"
#version 1.0
#texture Sheet "../../assets/sheet.png"
#texture Backdrop "../../assets/backdrop.png"

#include "../../../lib/gamelib.hpp"

// Recursos que puede usar cualquier clase.  Los objetos de ámbito de archivo se construyen al principio de main().
SpriteSheet sheet(Sheet);
SpriteSheet backdropSheet(Backdrop);

#include "../../assets/layout.hpp"
#include "camera.hpp"
#include "layers.hpp"
#include "world.hpp"

// Un nivel en juego.  Es dueño de un World, así que volver a empezarlo significa crear una PlayScene nueva.
class PlayScene : public Scene {
public:
    World world;
    int levelNumber;
    int startScore;
    int startLives;

    PlayScene(int level = 0, int score = 0, int lives = 3)
        : levelNumber(level), startScore(score), startLives(lives)
    {}

    void enter() {
        world.start(game, levelNumber, startScore, startLives);
    }

    void update();
    void draw() { world.draw(); }
};

void PlayScene::update() {
    world.update();
}

void main() {
    defineSheetRegions(sheet);
    defineBackdropRegions(backdropSheet);
    Game game;
    game.run(new PlayScene());
}
```

Aquí aparecen dos piezas de la biblioteca sin presentación: `SpriteSheet` guarda una textura y define sus
regiones (la `defineBackdropRegions()` generada la llama), y `Game::run()` es el bucle de fotogramas.
Compílalo y ejecútalo desde `examples/scroller/steps/step1/`:

```sh
v32c++ --silence-unused-args -o obj/scroller.c scroller.cpp && ./Make.sh
v32sim -B StandardBios.v32 bin/scroller.v32
```

`--silence-unused-args` es para los parámetros de las funciones propias del juego que no leen su argumento
(un `onHit(int damage) {}` virtual que no hace nada, un `draw(const Camera &cam)` que ignora la cámara), por los que el
compilador oficial avisa con "argument is not used". El `enter() {}` vacío de la biblioteca ya no necesita ninguna opción: v32c++
silencia por sí solo el `this` sin usar. La opción se conserva en el `Make.sh` generado. La opción `--screenshot-at` de v32sim captura las imágenes de los pasos siguientes.

## Paso 2: el terreno a partir de un mapa de tiles

El suelo es una cuadrícula de tiles de 40 x 40 píxeles. El terreno de un nivel se guarda como una cadena
por fila, en una cabecera generada, para que se pueda leer (y editar) como un dibujo:

```cpp
enum TerrainSize { TerrainRows = 9 };   // an enum constant: a const int ...

#define Terrain1Cols 100        // a #define: v32cc will not take a cons ...
const char *terrain1[TerrainRows] = {
    ".........................RRRRRRRRRRRRRRRRRRRRRRRRR.....RRRR.....RR. ...
    "............................RR..................................... ...
    "................................................................... ...
    "................................................................... ...
    "................................................................... ...
    "................................................................... ...
    "............=..=.....................============.................. ...
    "..........==#==#=............========############=.............==== ...
    "==========#######============#####################=============#### ...
};
```

`'.'` es vacío, `'='` hierba (la parte de arriba del suelo), `'#'` tierra y `'R'` la roca del techo.
(Las filas del archivo real tienen 100 caracteres de ancho; el listado muestra su comienzo.) `TerrainRows`
es una constante de enum por la regla de los tamaños de array de arriba. Un mapa dibujado en [Tiled](https://www.mapeditor.org) puede ocupar el lugar de esas filas: el [capítulo 10](10-graphics.es.md#mapas-de-tiles) muestra `#tilemap`.

`TileMap` sabe leer esas filas y hacerles preguntas; `TileLayer` es el segundo `Layer`:

```cpp
#pragma once
// tilemap.hpp: el suelo como una cuadrícula de tiles de 40 x 40, y el Layer que lo dibuja.

const int TileSize = 40;

// Una cuadrícula de tiles guardada como cadenas, una por fila (consulta terrain.hpp).  No es dueña de las filas.
class TileMap {
public:
    const char **rows;
    int cols;
    int rowCount;

    TileMap() : rows(0), cols(0), rowCount(0) {}

    void set(const char **r, int c, int rc) { rows = r; cols = c; rowCount = rc; }

    // El carácter del tile en una columna y una fila; '.' (vacío) fuera del mapa.
    char at(int col, int row) const {
        if (col < 0 || col >= cols || row < 0 || row >= rowCount) return '.';
        return rows[row][col];
    }

    // ¿Está el punto del mundo (x, y) dentro de un tile sólido?
    bool solidAt(float x, float y) const {
        return at((int)x / TileSize, (int)y / TileSize) != '.';
    }

    // La y de la parte de arriba del suelo en una columna: el primer tile de hierba desde arriba.
    float groundTop(int col) const {
        for (int row = 0; row < rowCount; row++) {
            if (at(col, row) == '=') return row * TileSize;
        }
        return rowCount * TileSize;
    }

    float width() const { return cols * TileSize; }
};

// La región de la GPU que muestra cada carácter de tile.
int tileRegion(char tile) {
    if (tile == '=') return RegGrass;
    if (tile == '#') return RegDirt;
    return RegRock;
}

// Dibuja solo las columnas que están en pantalla, y solo los tiles que no están vacíos.
class TileLayer : public Layer {
public:
    int texture;
    const TileMap *map;

    TileLayer(int tex = -1) : texture(tex), map(0) {}

    void draw(const Camera &cam) {
        int camX = (int)cam.x;
        int first = camX / TileSize;
        int last = first + screen_width / TileSize + 1;        // una más: la que se ve en parte
        select_texture(texture);
        for (int col = first; col <= last; col++) {
            for (int row = 0; row < map->rowCount; row++) {
                char tile = map->at(col, row);
                if (tile == '.') continue;
                select_region(tileRegion(tile));
                draw_region_at(col * TileSize - camX, row * TileSize);
            }
        }
    }
};
```

`TileMap` no es dueño de sus filas, apunta a ellas (`const char **rows`): los datos viven en la cabecera
generada, en los datos constantes del cartucho. `at()` comprueba los límites, así que quien lo llama nunca
tiene que pensar en los bordes del mapa; `solidAt()` y `groundTop()` son las preguntas que necesitará el
juego (¿está este punto del mundo dentro del suelo? ¿dónde empieza el suelo en esta columna?).

`TileLayer::draw()` es el primer fragmento de código cuyo *coste* importa, porque se ejecuta en cada
fotograma sobre 17 columnas por 9 filas. Dibuja solo las columnas que se solapan con la pantalla y se
salta los tiles vacíos. Es correcto y sencillo, y en [Medir el presupuesto del fotograma](#medir-el-presupuesto-del-fotograma) resulta ser
la cosa más cara que hace la CPU.

Un nivel es un `LevelDef`: de momento un nombre, un mapa de tiles, su ancho y una velocidad de
desplazamiento. `levels` es una tabla de ellos, y el código del juego llega a un nivel solo a través de ella:

```cpp
#pragma once
// levels.hpp: qué es un nivel, como datos.  Un nivel es un mapa de tiles, una velocidad de
// desplazamiento y (desde el paso 4) una tabla de oleadas; el código del juego nunca menciona un nivel concreto.

struct LevelDef {
    const char *name;
    const char **terrain;              // las filas del mapa de tiles
    int cols;
    float scroll;                      // velocidad de la cámara, píxeles por fotograma
};

const LevelDef levels[2] = {
    { "SECTOR 1", terrain1, Terrain1Cols, 1.5
    }
};
```

Los cambios en `World` son pequeños: un `TileMap` y un `TileLayer` como miembros, la capa añadida al array,
y `start()` haciendo que el mapa apunte a las filas del nivel y tomando de él la velocidad de
desplazamiento. `update()` detiene la cámara al final del mapa.

Una nota sobre la notación. De aquí en adelante, un cambio en un archivo que ya se ha mostrado se escribe como un **diff** respecto al paso anterior. Una línea que empieza con `+` se **añade** en este paso, una línea que empieza con `-` se **elimina** (o se sustituye por las líneas `+` que tiene al lado), y una línea que empieza con un espacio es contexto sin cambios, que está ahí para mostrar dónde va el cambio. Una línea como `@@ -10,6 +10,8 @@` solo dice en qué parte del archivo está el fragmento (línea 10, seis líneas antes y ocho después); puedes saltártela. Aplica las líneas `+` y `-` a mano, o abre el archivo del paso en `steps/`, que ya las tiene.

```diff
@@ -10,6 +10,8 @@
     const Gamepad *pad = 0;
     Camera camera;
+    TileMap terrain;
     ParallaxLayer stars;
     ParallaxLayer mountains;
+    TileLayer ground;
     Layer *layers[3];
     int layerCount = 0;
@@ -19,7 +21,10 @@
           stars(Backdrop, RegStars, 640, 0.0, 0.1),
           mountains(Backdrop, RegMountains, 640, 220.0, 0.35)
+        , ground(Sheet)
     {
         layers[layerCount++] = &stars;
         layers[layerCount++] = &mountains;
+        layers[layerCount++] = &ground;
+        ground.map = &terrain;
     }
 
@@ -29,8 +34,13 @@
         game = g;
         pad = &g->pad1;
+        const LevelDef &def = levels[levelNumber];
+        terrain.set(def.terrain, def.cols, TerrainRows);
+        camera.x = 0.0;
+        camera.speed = def.scroll;
     }
 
     void update() {
         float endX = 1000000.0;                    // no hay final hasta que haya un mapa
+        endX = terrain.width() - screen_width;
         if (camera.x < endX) {
             camera.update();
```

(`ground(Sheet)` pasa el número de la textura, el nombre que le dio la indicación `#texture Sheet`; la capa
se construye solo con su textura, y `ground.map = &terrain` la hace apuntar al mapa en el cuerpo del constructor.)
Ejecútalo: el suelo se desplaza a la velocidad de la cámara, las montañas a más o menos un tercio de ella,
las estrellas a una décima parte.

![Las capas de paralaje y el mapa de tiles](images/scroller-layers.png)

## Paso 3: entidades, un pool, la nave

Ahora, lo que se mueve. Todo deriva de `Entity`:

```cpp
#pragma once
// entity.hpp: Entity, la base de todo lo que se mueve, y Pool, un conjunto fijo de entidades.

class World;                           // se define más adelante; las entidades solo guardan un puntero a él

// Cualquier cosa del mundo del juego.  El bucle de fotogramas solo conoce esta interfaz: llama a
// update() y draw() a través de un puntero a Entity y cada clase hace lo suyo (una llamada virtual).
class Entity {
public:
    World *world;
    bool alive;                        // una ranura del pool está libre cuando esto es false
    Vec2 pos;                          // coordenadas del mundo del centro
    Vec2 vel;                          // píxeles del mundo por fotograma
    float halfW;                       // la mitad de la caja de colisión, para colisiones y descartes
    float halfH;
    Sprite sprite;

    Entity() : world(0), alive(false), pos(), vel(), halfW(8.0), halfH(8.0), sprite() {}
    virtual ~Entity() {}

    // Da vida a una ranura del pool en una posición.  Cada clase reinicia su propio estado en su
    // spawn(), después de la parte compartida: Entity::spawn(x, y).
    virtual void spawn(float x, float y) {
        pos = Vec2(x, y);
        vel = Vec2(0.0, 0.0);
        alive = true;
    }
    virtual void update() = 0;
    virtual void draw(const Camera &cam) {
        if (!cam.sees(pos.x, halfW + 4.0)) return;        // nunca pidas a la GPU lo que no se ve
        sprite.pos.x = pos.x - cam.x;
        sprite.pos.y = pos.y;
        sprite.draw();
    }
    virtual void onHit(int damage) {}                    // algo le ha disparado o la ha tocado

    void kill() { alive = false; }

    // ¿Se solapan las cajas de colisión de dos entidades?  Cuatro comparaciones, ningún objeto temporal.
    bool touches(const Entity &o) const {
        float dx = pos.x - o.pos.x;
        float dy = pos.y - o.pos.y;
        if (dx < 0.0) dx = -dx;
        if (dy < 0.0) dy = -dy;
        return dx < halfW + o.halfW && dy < halfH + o.halfH;
    }
};

enum PoolLimit { MaxPool = 32 };

// Un conjunto fijo de entidades que se construyen una vez y se reutilizan.  No se reserva nada
// mientras el juego corre: acquire() entrega una ranura que no está viva, kill() la devuelve.
class Pool {
public:
    Entity *items[MaxPool];
    int count;

    Pool() : count(0) {}

    void add(Entity *e) { items[count] = e; count++; }

    // La primera ranura libre, o 0 cuando el pool está lleno (quien llama simplemente se queda sin ella).
    Entity *acquire() {
        for (int i = 0; i < count; i++) {
            if (!items[i]->alive) return items[i];
        }
        return 0;
    }

    void update() {
        for (int i = 0; i < count; i++) {
            if (items[i]->alive) items[i]->update();
        }
    }

    void draw(const Camera &cam) {
        for (int i = 0; i < count; i++) {
            if (items[i]->alive) items[i]->draw(cam);
        }
    }

    void clear() {
        for (int i = 0; i < count; i++) items[i]->alive = false;
    }

    int aliveCount() const {
        int n = 0;
        for (int i = 0; i < count; i++) if (items[i]->alive) n++;
        return n;
    }
};
```

Puntos en los que merece la pena detenerse:

* **El estado es público y pequeño.** Una entidad tiene una posición, una velocidad, un semitamaño (para
  las colisiones *y* para el descarte en `draw()`), un `Sprite` y un puntero al `World` al que pertenece.
  El puntero `world` es la forma en que una entidad llega a la cámara, al terreno y a los servicios del
  mundo (`fire()`, `explode()`) sin ser miembro de él: las clases se declaran antes que `World`, y solo
  hace falta una declaración adelantada.
* **`alive` es la lista de libres del pool.** Una ranura está libre cuando no está viva. No hay ninguna
  lista que mantener.
* **Tres funciones virtuales, una de ellas pura.** `update()` es pura: cada tipo de entidad se mueve a su
  manera. `draw()` tiene una versión por defecto (descartar, convertir de mundo a pantalla, dibujar el
  sprite), así que la mayoría de las clases no escriben la suya. `spawn()` reinicializa una ranura cuando
  se entrega; es lo que haría un constructor para un objeto que no se está construyendo, y por eso cada
  clase reinicia en ella su propio estado.
* **`onHit()` es una función virtual vacía**, no pura: las balas, las explosiones y la nave no tienen
  nada que hacer cuando algo les da; los enemigos sí.
* **`touches()` compara floats y no construye nada.** La biblioteca tiene `Rect::overlaps()`, pero crear
  dos `Rect` en cada prueba es mucho más caro que cuatro comparaciones ([las mediciones de más abajo](#medir-el-presupuesto-del-fotograma)).

`Pool` guarda punteros a entidades, sea cual sea su clase. No es dueño de ellas: son miembros del
`World`, y el pool es solo una vista que sabe encontrar una libre. Así es como una sola clase sirve a
todos los tipos de entidad sin plantillas:

```cpp
Entity *e = shotPool.acquire();     // un Shot libre, como Entity *
if (e != 0) e->spawn(x, y);         // una llamada virtual: Shot::spawn
```

Un puntero a una clase derivada se convierte implícitamente en un puntero a su clase base, que es lo que
permite que `pool.add(&shots[i])` funcione; para la dirección contraria (cuando hay que ver una entidad
como un `Ship`, por ejemplo) el mundo simplemente guarda un miembro con tipo, `Ship ship;`.

La nave y la bala. Las clases se declaran primero, en `actors.hpp`:

```cpp
class Ship : public Entity {
public:
    Animation flame;                   // la llama del motor: tres fotogramas
    int cooldown;                      // fotogramas hasta que pueda volver a disparar
    int invulnerable;                  // fotogramas de protección que quedan tras recibir un golpe

    Ship();
    void spawn(float x, float y);
    void update();
};
```

```cpp
class Shot : public Entity {
public:
    Shot();
    void spawn(float x, float y);
    void update();
};
```

Sus métodos vienen en `actors.cpp`, *después* de `World`, porque llaman a `world->fire()` y leen
`world->camera`: el cuerpo de un método que usa una clase tiene que ir después de la definición de esa
clase. `scroller.cpp` incluye el archivo con `#include`: v32cxx trabaja con una sola unidad de
traducción, así que un ".cpp" no es más que un archivo que se incluye en el sitio adecuado.

```cpp
// actors.cpp: los métodos de las clases de entidad que necesitan el World (y por eso van después de él).

Ship::Ship() : flame(RegShip0, 3, 4), cooldown(0), invulnerable(0) {
    sprite = Sprite(sheet, RegShip0);
    halfW = 18.0;
    halfH = 9.0;
}

void Ship::spawn(float x, float y) {
    Entity::spawn(x, y);
    cooldown = 0;
}

void Ship::update() {
    const Gamepad &pad = *world->pad;
    const Camera &cam = world->camera;
    pos.x += cam.speed + pad.dx() * 3.0;       // la nave va con la cámara, y se mueve encima de ella
    pos.y += pad.dy() * 3.0;
    if (pos.x < cam.x + 24.0) pos.x = cam.x + 24.0;
    if (pos.x > cam.x + screen_width - 24.0) pos.x = cam.x + screen_width - 24.0;
    if (pos.y < 20.0) pos.y = 20.0;
    if (pos.y > 340.0) pos.y = 340.0;

    flame.update();
    sprite.region = flame.region();

    if (cooldown > 0) cooldown--;
    if (pad.held(BtnA) && cooldown == 0) {
        world->fire(pos.x + 24.0, pos.y);
        cooldown = 7;
    }
    if (invulnerable > 0) {
        invulnerable--;
        sprite.visible = (invulnerable / 4) % 2 == 0;          // parpadea mientras está protegida
    } else {
        sprite.visible = true;
    }
}

Shot::Shot() {
    sprite = Sprite(sheet, RegShot);
    halfW = 6.0;
    halfH = 2.0;
}

void Shot::spawn(float x, float y) {
    Entity::spawn(x, y);
    vel.x = 7.0;
}

void Shot::update() {
    pos.x += vel.x + world->camera.speed;     // más rápida que la cámara, así que sale de la pantalla
    if (pos.x > world->camera.x + screen_width + 20.0 || world->terrain.solidAt(pos.x, pos.y)) {
        kill();
    }
}
```

Fíjate en `Ship::update()`: la x de la nave crece `cam.speed` en cada fotograma *más* el movimiento del
jugador, así que en la pantalla se queda quieta a menos que el jugador la mueva; después se limita a la
ventana de la cámara. La x de la bala crece su propia velocidad *más* la de la cámara, así que su
velocidad respecto a la pantalla es constante. Y `sprite = Sprite(sheet, RegShip0)` en el cuerpo de un
constructor construye un temporal y lo asigna: `Sprite` es un tipo valor, el tipo de la biblioteca del
[capítulo 10](10-graphics.es.md#una-clase-de-sprite).

Los cambios del mundo: la nave, los 24 disparos, un pool para ellos, una lista de pools que se actualizan
y se dibujan todos igual, y `fire()`.

```diff
@@ -5,4 +5,10 @@
 // lo libera todo.  "Empezar el nivel de nuevo" es "crear un World nuevo".
 
+// Cuántas cosas de cada tipo pueden existir a la vez.  Son constantes de enum porque v32c++ quiere
+// que el tamaño de un array sea un literal, un #define o una constante de enum (un "const int" no basta).
+enum PoolSizes {
+    ShotCount = 24
+};
+
 class World {
 public:
@@ -16,4 +22,9 @@
     Layer *layers[3];
     int layerCount = 0;
+    Ship ship;
+    Shot shots[ShotCount];
+    Pool shotPool;
+    Pool *pools[5];                    // todo lo que se actualiza y se dibuja de la misma manera
+    int poolCount = 0;
 
     World()
@@ -27,4 +38,7 @@
         layers[layerCount++] = &ground;
         ground.map = &terrain;
+        ship.world = this;
+        for (int i = 0; i < ShotCount; i++) { shots[i].world = this; shotPool.add(&shots[i]); }
+        pools[poolCount++] = &shotPool;
     }
 
@@ -38,4 +52,11 @@
         camera.x = 0.0;
         camera.speed = def.scroll;
+        ship.spawn(camera.x + 100.0, 180.0);
+    }
+
+    // Lanza la bala del jugador desde (x, y), si hay una ranura libre.
+    void fire(float x, float y) {
+        Entity *e = shotPool.acquire();
+        if (e != 0) e->spawn(x, y);
     }
 
@@ -48,8 +69,12 @@
             camera.x = endX;
         }
+        if (ship.alive) ship.update();
+        for (int i = 0; i < poolCount; i++) pools[i]->update();
     }
 
     void draw() {
         for (int i = 0; i < layerCount; i++) layers[i]->draw(camera);
+        for (int i = 0; i < poolCount; i++) pools[i]->draw(camera);
+        if (ship.alive) ship.draw(camera);
     }
 
```

`World::update()` llama directamente a `ship.update()` (la nave es un `Ship`, el compilador sabe qué
función es) y luego recorre los pools con `pools[i]->update()`, que llama a `items[j]->update()`. Ese es
el único sitio donde se produce una llamada virtual dentro de un bucle. `-vv` muestra lo que es en C:

```c
void Pool__update__void(Pool * this)
{
    for (int i = 0; (i < this->count); (i++))
    {
        if (this->items[i]->alive)
        /* virtual call: dispatched through the vtable at runtime ... */
        this->items[i]->vtable->Entity__update__void(this->items[i]);
    }
}
```

(de `v32c++ -vv`; el comentario está abreviado). Cada objeto empieza con un puntero a la tabla de punteros
a funciones de su clase, y la llamada lo carga, carga la función y la llama con el objeto como `this`.
Mantén pulsadas la cruceta y A: la nave se mueve y dispara.

## Paso 4: enemigos, oleadas y colisiones

Los enemigos comparten puntos de vida, un valor de puntuación y un destello al recibir un golpe, así que
tienen una clase base propia, que también es abstracta (deja `update()` a cada tipo):

```cpp
class Enemy : public Entity {
public:
    int hp;
    int points;                        // la puntuación que vale
    int flash;                         // fotogramas que le quedan del tinte de "golpe recibido"

    Enemy() : hp(1), points(0), flash(0) {}
    void onHit(int damage);
    void tick();                       // el trabajo de cada fotograma que comparten todos los enemigos
};
```

```cpp
class Drone : public Enemy {
public:
    Animation anim;
    float baseY;
    float phase;

    Drone();
    void spawn(float x, float y);
    void update();
};
```

```cpp
class Tank : public Enemy {
public:
    Animation anim;
    int reload;

    Tank();
    void spawn(float x, float y);
    void update();
};
```

El resto (`EnemyShot`, `Explosion`) está en [`actors.hpp`](examples/scroller/actors.hpp). El
comportamiento está en `actors.cpp`. `Enemy::onHit()` es lo que hace que un enemigo destruido explote y
puntúe; `Drone` y `Tank` solo se diferencian en cómo se mueven:

```cpp
void Enemy::onHit(int damage) {
    hp -= damage;
    flash = 4;
    sprite.tint = HitTint;
    if (hp <= 0) {
        kill();
        world->explode(pos.x, pos.y);
        world->addScore(points);
    }
}
```

```cpp
void Drone::spawn(float x, float y) {
    Entity::spawn(x, y);
    hp = 2;
    flash = 0;
    sprite.tint = color_white;
    baseY = y;
    phase = x * 0.02;                          // los vecinos de una fila van desfasados
    vel.x = -1.2;
}
```

```cpp
void Drone::update() {
    tick();
    phase += 0.07;
    pos.x += vel.x;
    pos.y = baseY + 32.0 * sin(phase);
    anim.update();
    sprite.region = anim.region();
    if (pos.x < world->camera.x - 40.0) kill();
}
```

```cpp
void Tank::update() {
    tick();
    pos.x += vel.x;
    pos.y = world->terrain.groundTop((int)pos.x / TileSize) - halfH;      // seguir el suelo
    anim.update();
    sprite.region = anim.region();
    if (reload > 0) reload--;
    const Ship &ship = world->ship;
    if (reload == 0 && ship.alive && pos.x - ship.pos.x > 100.0 &&
        world->camera.sees(pos.x, 0.0)) {
        world->enemyFire(pos.x, pos.y - 14.0, (ship.pos - pos).normalized());
        reload = 100;
    }
    if (pos.x < world->camera.x - 60.0) kill();
}
```

Un dron vuela siguiendo una onda senoidal alrededor de la altura a la que se lanzó; los vecinos de una
fila van desfasados porque cada uno empieza con una fase tomada de su x. Un tanque sigue el suelo (le
pregunta al terreno dónde está el suelo en su columna) y, cuando está en pantalla y la nave está lo
bastante lejos a la izquierda, le dispara: `(ship.pos - pos).normalized()` es una expresión de `Vec2`, el
tipo valor funcionando como debe, y `enemyFire()` convierte esa dirección en la velocidad de una bala. Dos
detalles sobre cómo usa una subclase su base: `Entity::spawn(x, y)` es la parte compartida de todo `spawn()`: una llamada cualificada al método de la clase base, que es una llamada directa, no virtual, y
`tick()` es el trabajo de cada fotograma que hacen *todos* los enemigos, llamado en primer lugar por el `update()` de cada tipo.

**Los niveles como datos.** Una oleada dice: cuando el borde derecho de la pantalla esté a menos de 60
píxeles de la x del mundo, lanza `count` enemigos de tipo `kind`, separados `gap` píxeles, a la altura
`y`. La tabla está ordenada por `x` y termina con una entrada cuya `x` es -1:

```cpp
enum Kind { KindDrone, KindTank };

// "Cuando el borde derecho de la pantalla llegue a la x del mundo, lanza `count` enemigos de este
// tipo, el primero en x y los demás `gap` píxeles más a la derecha, a la altura y."
struct Wave {
    int x;
    int kind;
    int count;
    int y;
    int gap;
};
```

```cpp
const Wave level1Waves[] = {
    {  700, KindDrone, 4, 150, 50 },
    { 1000, KindDrone, 3, 120, 60 },
    { 1150, KindTank,  1,   0,  0 },
    { 1400, KindDrone, 5, 180, 45 },
```

(la tabla sigue; el archivo completo tiene 13 oleadas para el primer nivel y 14 para el segundo.) Leer la
tabla es un cursor, `nextWave`, que solo avanza. Lanzar una oleada es un bucle sobre `acquire()`:

```cpp
    void launch(const Wave &w) {
        Pool *pool = (w.kind == KindTank) ? &tankPool : &dronePool;
        for (int i = 0; i < w.count; i++) {
            Entity *e = pool->acquire();
            if (e == 0) break;                     // no quedan ranuras: saltar el resto de la oleada
            e->spawn(w.x + i * w.gap, w.y);
        }
    }
```

```cpp
    void spawnWaves() {
        while (level->waves[nextWave].x >= 0 &&
               camera.x + screen_width + 60.0 >= level->waves[nextWave].x) {
            launch(level->waves[nextWave]);
            nextWave++;
        }
    }
```

Si el pool está lleno, `launch()` simplemente se detiene: la oleada es más escasa de lo previsto, nada se
cuelga y no se toca la memoria. Los tamaños de los pools se eligieron para que esto ocurra pocas veces en
estos dos niveles.

**Colisiones.** Las hace el mundo, en tres bucles pequeños que son iguales para todos los tipos porque
trabajan con pools y punteros a `Entity`:

```cpp
    void bulletsVersus(Pool &bullets, Pool &targets) {
        for (int i = 0; i < bullets.count; i++) {
            Entity *b = bullets.items[i];
            if (!b->alive) continue;
            for (int j = 0; j < targets.count; j++) {
                Entity *t = targets.items[j];
                if (!t->alive) continue;
                if (b->touches(*t)) {
                    t->onHit(1);
                    b->kill();
                    break;
                }
            }
        }
    }
```

```cpp
    void shipVersus(Pool &others) {
        for (int i = 0; i < others.count; i++) {
            Entity *o = others.items[i];
            if (o->alive && ship.touches(*o)) {
                o->onHit(5);
                shipHit();
                return;
            }
        }
    }
```

```cpp
    void collide() {
        if (ship.alive && shipInTerrain()) shipHit();
        bulletsVersus(shotPool, dronePool);
        bulletsVersus(shotPool, tankPool);
        if (ship.alive) {
            shipVersus(dronePool);
            shipVersus(tankPool);
            shipVersus(enemyShotPool);
        }
    }
```

`bulletsVersus()` es genérica en el sentido que importa: no sabe nada de drones ni de tanques, solo que
lo que hay en `targets` tiene una caja de colisión y un `onHit()`. Añadir un tercer tipo de enemigo
requiere un pool nuevo en la lista y una línea más en `collide()`. Un disparo que acierta llama a
`t->onHit(1)`; se ejecuta la redefinición correcta (`Enemy::onHit()`); la nave al tocar un disparo enemigo
llama a `EnemyShot::onHit()`, que simplemente lo elimina. El terreno se comprueba aparte, con cinco puntos
de sondeo alrededor de la nave (`shipInTerrain()`), y los disparos comprueban el terreno por su cuenta.

Esto es O(disparos x enemigos) por fotograma: como mucho 24 x 18 = 432 pruebas de cajas, y una ranura
muerta cuesta una comprobación de `alive`. No es gratis (consulta el perfil de más abajo), pero es
sencillo, y para tan pocos objetos una cuadrícula o un barrido costaría más de lo que ahorra.

De momento la nave, cuando recibe un golpe, solo explota y vuelve a empezar, protegida durante dos
segundos (parpadea). Dispara a la primera oleada:

![La nave, drones, un tanque y disparos](images/scroller-play.png)

## Paso 5: sonido, escenas y niveles

El último paso añade lo que convierte el programa en un juego. Primero, el sonido. El `Sound` de la
biblioteca reproduce un efecto en el primer canal libre del 1 al 15, y `Music` repite una pista en bucle
en el canal 0 ([capítulo 12](12-sound.es.md#música-y-bucles)); ambos son objetos de ámbito de archivo en
`scroller.cpp`, declarados con la indicación `#sound`, y el código que provoca un evento simplemente lo
dice (`shootFx.play()` en `Ship::update()`, `boomFx.play()` en `World::explode()`, `hurtFx.play()` cuando
la nave recibe un golpe, `clearFx.play()` al final de un nivel). El sonido no está enredado con la lógica
del juego: es una línea en el evento.

Después, las reglas, en `World`: puntuación, vidas y una fase (`PhasePlaying`, `PhaseCleared`,
`PhaseLost`) con un `Countdown` de la biblioteca que hace que los momentos de "nivel superado" y "fin de
partida" duren un par de segundos antes de que la escena reaccione. El HUD es un puñado de llamadas a
`Text` e iconos. Todo ello es un diff sobre `world.hpp`:

```diff
@@ -15,4 +15,6 @@
 };
 
+enum Phase { PhasePlaying, PhaseCleared, PhaseLost };
+
 class World {
 public:
@@ -41,4 +43,10 @@
     const LevelDef *level = 0;
     int nextWave = 0;
+    int levelIndex = 0;
+    int score = 0;
+    int lives = 3;
+    Phase phase = PhasePlaying;
+    Countdown timer;
+    Text hud;
 
     World()
@@ -47,4 +55,5 @@
           mountains(Backdrop, RegMountains, 640, 220.0, 0.35)
         , ground(Sheet)
+        , hud(color_white, 1)
     {
         layers[layerCount++] = &stars;
@@ -77,4 +86,8 @@
         nextWave = 0;
         ship.spawn(camera.x + 100.0, 180.0);
+        levelIndex = levelNumber;
+        score = startScore;
+        lives = startLives;
+        phase = PhasePlaying;
     }
 
@@ -94,7 +107,9 @@
         Entity *e = blastPool.acquire();
         if (e != 0) e->spawn(x, y);
+        boomFx.play();
     }
 
     void addScore(int points) {
+        score += points;
     }
 
@@ -156,5 +171,16 @@
     void shipHit() {
         if (!ship.alive || ship.invulnerable > 0) return;
+#ifdef GODMODE
+        return;                                    // para pruebas: compila con -DGODMODE
+#endif
         explode(ship.pos.x, ship.pos.y);
+        hurtFx.play();
+        lives--;
+        if (lives <= 0) {
+            ship.alive = false;
+            phase = PhaseLost;
+            timer.start(150);
+            return;
+        }
         ship.spawn(camera.x + 100.0, 180.0);       // vuelta a la posición inicial, protegida durante un rato
     }
@@ -172,4 +198,5 @@
 
     void update() {
+        if (phase == PhaseCleared || phase == PhaseLost) timer.tick();
         float endX = 1000000.0;                    // no hay final hasta que haya un mapa
         endX = terrain.width() - screen_width;
@@ -178,4 +205,9 @@
         } else {
             camera.x = endX;
+            if (phase == PhasePlaying) {
+                phase = PhaseCleared;
+                timer.start(180);
+                clearFx.play();
+            }
         }
         spawnWaves();
@@ -189,5 +221,23 @@
         for (int i = 0; i < poolCount; i++) pools[i]->draw(camera);
         if (ship.alive) ship.draw(camera);
+        drawHud();
+    }
+
+    void drawHud() {
+        hud.draw(10, 6, "SCORE");
+        hud.numberPadded(70, 6, score, 6);
+        for (int i = 0; i < lives; i++) {
+            Sprite icon(sheet, RegLife);
+            icon.pos = Vec2(300.0 + i * 26.0, 16.0);
+            icon.draw();
+        }
+        hud.drawRight(screen_width - 10, 6, levels[levelIndex].name);
+#ifdef SHOW_STATS
+        hud.draw(10, 30, "CYCLES");
+        hud.number(80, 30, game->cycles);
+#endif
     }
 
+    bool cleared() const { return phase == PhaseCleared && timer.done(); }
+    bool lost() const    { return phase == PhaseLost && timer.done(); }
 };
```

El segundo nivel son solo datos: un segundo mapa, una velocidad de desplazamiento mayor y una tabla de
oleadas más densa:

```cpp
const LevelDef levels[2] = {
    { "SECTOR 1", terrain1, Terrain1Cols, 1.5
      , level1Waves
    }
    , { "SECTOR 2", terrain2, Terrain2Cols, 2.0, level2Waves }
};
```

Por último, las escenas. `PlayScene` es dueña de un `World` y decide qué pasa cuando este termina: superar
un nivel crea la *siguiente* `PlayScene` (llevando consigo la puntuación y las vidas), y el último nivel o
la última vida crean una `EndScene`. Las escenas de título y de final son diminutas:

```cpp
class PlayScene : public Scene {
public:
    World world;
    int levelNumber;
    int startScore;
    int startLives;
    bool paused;

    PlayScene(int level = 0, int score = 0, int lives = 3)
        : levelNumber(level), startScore(score), startLives(lives)
        , paused(false)
    {}

    void enter() {
        world.start(game, levelNumber, startScore, startLives);
        theme.play();
    }
    void leave() { theme.stop(); }

    void update();
    void draw() { world.draw(); }
};
```

```cpp
void PlayScene::update() {
    if (game->pad1.pressed(BtnStart)) {
        paused = !paused;
        if (paused) theme.pause(); else theme.resume();
    }
    if (paused) return;
    world.update();
    if (world.cleared()) {
        if (levelNumber + 1 < 2) game->change(new PlayScene(levelNumber + 1, world.score, world.lives));
        else game->change(new EndScene(true, world.score));
    } else if (world.lost()) {
        game->change(new EndScene(false, world.score));
    }
}
```

```cpp
class TitleScene : public Scene {
public:
    Camera camera;
    ParallaxLayer stars;
    ParallaxLayer mountains;
    Text big;
    Text small;

    TitleScene()
        : camera(1.0), stars(Backdrop, RegStars, 640, 0.0, 0.1),
          mountains(Backdrop, RegMountains, 640, 220.0, 0.35), big(color_yellow, 4),
          small(color_white, 1) {}

    void update();
    void draw();
};
```

```cpp
void TitleScene::update() {
    camera.update();
    if (game->pad1.pressed(BtnStart) || game->pad1.pressed(BtnA)) game->change(new PlayScene());
}
```

(`EndScene` tiene la misma forma. El botón `Start` pausa la música y la actualización; un `bool` y dos
líneas.) Esta es la respuesta a "¿cómo vuelvo a empezar un nivel?", algo que un lenguaje con objetos en el
montón pone más difícil que el ensamblador: no se reinicia nada a mano. Cuando el jugador pierde, la
`EndScene` es un objeto nuevo; pulsar Start en ella crea una `TitleScene` nueva, que crea una `PlayScene`
nueva, que crea un `World` nuevo; los antiguos los borró `Game::change()`, ejecutando sus destructores por
el camino. Un error del tipo "se me olvidó limpiar X al reiniciar" no puede ocurrir, porque no hay ninguna
X antigua.

![La pantalla de título](images/scroller-title.png)

## Medir el presupuesto del fotograma

Dos presupuestos, como siempre: **250.000 ciclos de CPU** y **2.073.600 píxeles de GPU** por fotograma
([capítulo 9](09-game-loop-and-scenes.es.md#el-presupuesto-de-ciclos), [capítulo 10](10-graphics.es.md#el-presupuesto-de-píxeles)).
Para medir un juego que se juega solo, el juego terminado puede compilarse con `-DGODMODE` (la nave nunca
recibe daño, así que una ejecución guionizada llega al final del nivel; la macro está en
`World::shipHit()`) y ejecutarse con la nave disparando todo el rato mientras sube y baja. Se dejan fuera
los primeros 300 fotogramas (el logotipo de la BIOS y el título).

```sh
v32c++ -DGODMODE --silence-unused-args -o obj/scroller.c scroller.cpp && ./Make.sh
v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=2900 \
       --frame-stats=stats.csv --frame-stats-skip=300 --frame-stats-top=3 \
       --input='Start@30-32,A@40-9000,Up@300-340,Down@700-760' bin/scroller.v32 </dev/null
```

```text
[frame-stats] 2600 frames (first 300 skipped), csv /tmp/god/st.csv
[frame-stats] cpu: mean 9.46%  p95 12.57%  max 15.57%  frames at 100%: 0
[frame-stats] gpu: mean 39.54%  p95 41.61%  max 41.77%  frames at 100%: 0
[frame-stats] gpu.draws                73.34      72      96      99     100       190689
[frame-stats] cpu.cycles            23648.91   23305   31430   33760   38921     61487164
[frame-stats] gpu.pixels           819844.53  815096  862856  866008  866120   2131595776
[frame-stats] 37 distinct regions drawn; by pixels charged (of 1832075776):
[frame-stats]   tex:region        draws         pixels   share  dropped
[frame-stats]       1:1            5196     1197158400   65.3%        0
[frame-stats]       1:2            5198      465740800   25.4%        0
[frame-stats]       0:1           44018       70428800    3.8%        0
```

(Se han omitido algunos contadores.) Cómo leerlo:

* **CPU: 9,5 % de media, 15,6 % en el peor fotograma.** Unos 23.600 ciclos de 250.000. El juego usa una
  décima parte de la CPU: las llamadas virtuales, la aritmética de `Vec2`, los floats y un par de
  recorridos de pools caben con muchísimo margen. Un diseño en C++ es asequible en esta máquina, pero no
  es gratis: el scroller en ensamblador de la serie hermana, que guarda sus objetos en arrays paralelos y
  hace el mismo trabajo, gasta alrededor del 1,3 % del fotograma.
* **GPU: 39,5 %.** Y dos tercios son el fondo: la región `1:1` (las estrellas, 640 x 360, dibujada dos
  veces siempre que el desplazamiento no es cero) es el 65 % de todos los píxeles cobrados y la `1:2` (las
  montañas) el 25 %. Los tiles (`0:1`, `0:2`, `0:3`), todos los sprites y el texto son más o menos una
  décima parte. La forma de recuperar tiempo de GPU es dibujar la capa en dos trozos que juntos midan
  exactamente un ancho de pantalla en lugar de dos imágenes enteras: 230.400 píxeles en lugar de 460.800
  para las estrellas.
* **Ningún fotograma llega al 100 %** de ninguno de los dos.

**Adónde va la CPU.** v32sim puede atribuir ciclos a funciones cuando el programa tiene información de
depuración (`v32c++ -g --compiler=v32cc --assembler=v32as`, consulta el [capítulo 17](17-debugging.es.md#depurar-con-v32sim)).
La primera vez que se ejecutó esto, con el `TileLayer::draw()` directo del paso 2, esta era la parte de
arriba de la lista (el cartucho compilado con v32cc es un poco más rápido que el del compilador oficial:
11,1 % frente a 13,2 %):

```sh
v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=2900 --profile-event=cycles \
       --profile-by=function --profile-top=9 --input='...' bin/scroller.v32 </dev/null
```

```text
# 72678042 cycles; hottest functions:
    15442970  21.2%  TileMap__at__int_int
    12695541  17.5%  TileLayer__draw__Camera_ref
     9472579  13.0%  World__bulletsVersus__Pool_ref_Pool_ref
     3831157   5.3%  Entity__touches__Entity_ref
     3401301   4.7%  Pool__draw__Camera_ref
     3339927   4.6%  Pool__update__void
     2965914   4.1%  Sprite__draw__void
     2472547   3.4%  Text__draw__int_int_char_ptr
     1983180   2.7%  draw_region_at
```

Mira las dos primeras líneas: `TileMap::at()` y `TileLayer::draw()`, juntas el 39 % de la CPU de un juego
con entidades, colisiones y sonido, para dibujar una imagen que cambia un píxel por fotograma. 17 x 9 =
153 celdas por fotograma, cada una con una llamada a función con comprobación de límites, una
comparación, una llamada a `tileRegion()` y dos llamadas a la GPU. El bucle se reescribió (esta es la
versión del juego terminado; la sencilla es el listado del paso 2):

```cpp
    void draw(const Camera &cam) {
        int camX = (int)cam.x;
        int first = camX / TileSize;
        int last = first + screen_width / TileSize;
        if (last >= map->cols) last = map->cols - 1;
        select_texture(texture);
        for (int row = 0; row < map->rowCount; row++) {
            const char *line = map->rows[row];
            int y = row * TileSize;
            for (int col = first; col <= last; col++) {
                char tile = line[col];
                if (tile == '.') continue;
                if (tile == '=') select_region(RegGrass);
                else if (tile == '#') select_region(RegDirt);
                else select_region(RegRock);
                draw_region_at(col * TileSize - camX, y);
            }
        }
    }
```

Obtiene la cadena de cada fila una sola vez, la indexa directamente, elige la región en el sitio y dibuja
17 columnas en lugar de 18 (el bucle sencillo dibujaba una columna que nadie ve). La imagen es idéntica
byte a byte (las capturas de las dos versiones son iguales), y:

| | Media de CPU | p95 | máx. |
|---|---|---|---|
| bucle de tiles sencillo (paso 2) | 13,2 % | 16,3 % | 19,1 % |
| el bucle de arriba | 9,5 % | 12,6 % | 15,6 % |
| el mismo, optimizado con `v32opt` (`scrollerOpt.v32`) | 8,3 % | 11,2 % | 13,7 % |

Esa es la lección del perfil: el coste que importaba no era la característica de C++ de la que trata el
capítulo, sino un bucle interno que hacía trabajo innecesario 153 veces por fotograma. Ahora, la lista del
juego final:

```text
# 54422438 cycles; hottest functions:
     9472579  17.4%  World__bulletsVersus__Pool_ref_Pool_ref
     9427555  17.3%  TileLayer__draw__Camera_ref
     3831157   7.0%  Entity__touches__Entity_ref
     3401301   6.2%  Pool__draw__Camera_ref
     3339927   6.1%  Pool__update__void
     2965914   5.4%  Sprite__draw__void
     2472547   4.5%  Text__draw__int_int_char_ptr
     1932850   3.6%  draw_region_at
     1915214   3.5%  TileMap__at__int_int
```

El bucle de colisiones (`bulletsVersus()` y `touches()`) es ahora la partida más grande, con más o menos
una cuarta parte, y después viene el código de dibujo.

**Lo que cuesta una llamada virtual.** [`bench/dispatch.cpp`](examples/scroller/bench/dispatch.cpp) llama
a un método trivial (`n += 1`) 640 veces a través de un puntero a una clase base, y 640 veces directamente
sobre el objeto, con el contador de ciclos de la consola alrededor de cada bucle (se restan los 8 ciclos
del bucle vacío). Los resultados se muestran en la pantalla:

```text
cycles per call (640 calls each)

loop alone                     8
virtual tick()                23
plain method                  16
overlap with Rects           163
overlap with floats           54
```

Una llamada virtual cuesta **7 ciclos más** que una directa para un cuerpo tan pequeño: carga del objeto
el puntero a la vtable, de la tabla el puntero a la función, y llama a través de él. (Aquí cada llamada
carga además el puntero del objeto desde un array; el [capítulo 7](07-inheritance-and-virtual.es.md#lo-que-cuesta-una-llamada-virtual)
mide unos 4 más limpios con el puntero ya en la mano. La conclusión es la misma.) Siete ciclos no son nada
al lado de lo que hacen los *cuerpos* (el `update()` de un dron tiene un `sin()`; el de un tanque, mucho
más). El juego hace del orden de 100 llamadas virtuales por fotograma, entre update y draw, lo que son
unos 700 ciclos, el 0,3 % del presupuesto; y el perfil de arriba muestra lo mismo: `Pool::update()` y
`Pool::draw()`, que contienen el despacho, cuestan un 6 % cada una, sobre todo por los bucles que lo
rodean. La conclusión para este juego (y probablemente para la mayoría de los juegos que puede ejecutar
esta máquina) es que **no merece la pena evitar el despacho virtual.** Lo que sí merecería la pena evitar
es una función virtual que no hace casi nada y se llama miles de veces, por cada tile por ejemplo: por eso
el `Layer` de tiles es un único `draw()` virtual y el bucle sobre los tiles no lo es.

La misma prueba de rendimiento muestra el coste de la *otra* característica de C++ que se mantuvo fuera de
la ruta crítica. El `Rect::overlaps()` de la biblioteca es elegante, y comprobar dos cajas con él
(construyendo antes dos `Rect`) costó **163 ciclos**; `Entity::touches()` con cuatro comparaciones de
floats costó **54**. La diferencia está en construir y copiar objetos, que el transpilador convierte en
llamadas y escrituras en memoria. Los tipos valor están bien en código que se ejecuta unas pocas veces por
fotograma; en un bucle que puede ejecutarse cientos de veces, escribe la aritmética a mano.

**El dibujo.** Todo `draw()` del juego termina en uno o dos comandos de GPU, y los costes varían según el
tipo: unos 73 comandos de dibujo por fotograma, casi todos tiles de 40 x 40 y sprites pequeños. Lo que
merece la pena recordar es el orden: el coste de CPU de un dibujo es el trabajo *alrededor* del comando de
GPU (`Sprite::draw()` selecciona la textura y la región, comprueba el escalado y la rotación, y restaura el
tinte; una llamada sencilla a `draw_region_at` es mucho más barata), y el coste de GPU es el área. En un
scroller manda el área de su fondo y los ciclos de sus bucles, no el número de sprites.

## El listado completo

El juego terminado son estos archivos de [`examples/scroller/`](examples/scroller/) (las líneas de código,
entre paréntesis):

| Archivo | |
|---|---|
| [`scroller.cpp`](examples/scroller/scroller.cpp) | indicaciones, recursos, `TitleScene`, `PlayScene`, `EndScene`, `main()` (144) |
| [`world.hpp`](examples/scroller/world.hpp) | `World` (243) |
| [`entity.hpp`](examples/scroller/entity.hpp), [`actors.hpp`](examples/scroller/actors.hpp), [`actors.cpp`](examples/scroller/actors.cpp) | `Entity`, `Pool` y todas las clases derivadas de `Entity` (94, 87, 172) |
| [`camera.hpp`](examples/scroller/camera.hpp), [`layers.hpp`](examples/scroller/layers.hpp), [`tilemap.hpp`](examples/scroller/tilemap.hpp) | `Camera`, `Layer`, `ParallaxLayer`, `TileMap`, `TileLayer` (22, 31, 69) |
| [`levels.hpp`](examples/scroller/levels.hpp) | `Wave`, `LevelDef` y las tablas de los dos niveles (65) |
| [`make_assets.py`](examples/scroller/make_assets.py) | las imágenes, el sonido, `layout.hpp` y las cabeceras del terreno |

## Compílalo

```sh
cd examples/scroller
python3 make_assets.py                    # solo para regenerar assets/ (están en el repositorio)
v32c++ --silence-unused-args -o obj/scroller.c scroller.cpp && ./Make.sh    # bin/scroller.v32
```

`Make.sh` lo escribe v32c++; la salida va a `obj/` y `bin/`, así que `rm -rf bin obj Make.sh
Make.bat` lo limpia todo. Compila con `--compiler=v32cc` para usar el compilador de C de la comunidad
(`bin/scroller.v32` es el mismo juego). Los pasos se compilan igual, cada uno desde su propia carpeta
(`cd steps/step3`).

Las carpetas de los pasos no se editan a mano. `steps/src/` tiene el original anotado de cada archivo
fuente: una línea `//@ N` abre un bloque que existe desde el paso N en adelante (`//@ N-M`: solo en los
pasos N a M), `//@ end` lo cierra, y `python3 steps/make_steps.py` escribe de `steps/step1` a
`steps/step4` y el juego terminado, sin que quede ninguna marca en ellos. Los listados de este capítulo
están recortados de esos archivos.

## Ideas para ampliarlo

* **Trocear el fondo.** Dibuja las estrellas como dos regiones que sumen una pantalla, como se midió
  arriba: la carga de la GPU baja un tercio.
* **Una lista de libres para los pools.** `acquire()` recorre las ranuras; una pila de índices libres lo
  hace constante. ¿Merece la pena con 24 ranuras? Mide `Pool::acquire` en un perfil antes de decidirlo.
* **Un jefe.** Un `Enemy` con unos cuantos puntos de vida, un patrón en `update()` y ningún `kill()` hasta
  que termine, y un tipo de `Wave` para él. Una tercera clase de `Layer` podría dibujar una capa de nubes
  más cercana.
* **Potenciadores.** Una nueva clase derivada de `Entity` que la prueba `touches()` de la nave recoja; el
  `onHit()` de la nave podría ser el sitio que lo gestione.
* **Un récord** guardado en la tarjeta de memoria, como en [Snake](14-tutorial-snake.es.md).
* **Recortar el coste de las colisiones.** Sáltate un pool cuando no haya nada vivo en él (`aliveCount()`
  está para eso), o comprueba los enemigos solo contra los disparos que tienen delante.
* **Dos jugadores.** `Game` ya tiene `pad2`; una segunda `Ship` en el mundo y un segundo juego de disparos.

---

← [14. Tutorial: Snake](14-tutorial-snake.es.md) · [Índice](README.es.md) · [16. Contenedores, cadenas y genéricos](16-containers-strings-and-generics.es.md) →
