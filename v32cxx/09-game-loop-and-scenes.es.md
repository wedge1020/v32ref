[English](09-game-loop-and-scenes.md) | **Español** | [Français](09-game-loop-and-scenes.fr.md)

# 9. Bucle de juego y escenas

Un juego de Vircon32 es un bucle que se ejecuta sesenta veces por segundo: leer la entrada, mover las cosas, dibujar, devolver el resto
del fotograma a la consola. Este capítulo explica ese fotograma (lo que hace la consola alrededor de tu código, y
lo que significa para C++ el presupuesto de 250.000 ciclos), construye las dos primeras clases de la biblioteca de juego, **`Scene`** y
**`Game`**, muestra cómo se cambia de escena (título, partida, fin de partida), mide lo que cuestan por fotograma las características de C++, y
termina con el generador de números aleatorios de la consola.

Necesitas los pasos de compilación de los capítulos [3](03-hello-world.es.md) y [4](04-the-build-pipeline.es.md), las clases y
funciones virtuales de los [capítulos 6](06-classes-and-objects.es.md) y [7](07-inheritance-and-virtual.es.md) y, para la
última parte de la sección de escenas, un vistazo a la [memoria](08-memory.es.md). Los programas están en
[`examples/ch09-loop/`](examples/ch09-loop/) y usan la biblioteca de [`examples/lib/`](examples/lib/README.es.md); compila
cada uno con `v32c++ -o obj/NAME.c NAME.cpp && ./Make.sh`, exactamente como en el capítulo 4 (la biblioteca no necesita ningún indicador:
consulta [el README de la biblioteca](examples/lib/README.es.md#cómo-usarla)). El hardware se describe a fondo en el
[capítulo 7 de v32as](../v32as/07-game-loop-and-timing.es.md) y en la [referencia de ensamblador](../asmref.es.md#cómo-se-ejecuta-un-fotograma);
este capítulo trata lo que añade C++.

## Contenido

- [El modelo de fotograma](#el-modelo-de-fotograma)
- [Escenas](#escenas)
- [El presupuesto de ciclos](#el-presupuesto-de-ciclos)
- [Números aleatorios](#números-aleatorios)
- [Juntándolo todo](#juntándolo-todo)

## El modelo de fotograma

La consola ejecuta un **fotograma** cada vez, 60 por segundo. Al principio de un fotograma avanza el contador de fotogramas,
pone a 0 el contador de ciclos, recarga el presupuesto de píxeles de la GPU, produce el audio de este fotograma y **captura el estado de los
mandos**. Después se ejecuta tu código, una instrucción por ciclo, hasta que llama a `end_frame()` (el nombre que da el SDK a la
instrucción `wait`) o ha consumido **250.000 ciclos**. El siguiente fotograma empieza en el siguiente sexagésimo de segundo, tanto si
paraste antes como si no.

```mermaid
sequenceDiagram
    participant H as Consola
    participant C as Tu código
    H->>H: inicio del fotograma: contadores, presupuesto de píxeles, audio, mandos capturados
    H->>C: ejecutar
    C->>C: update(): leer la entrada, mover las cosas
    C->>C: draw(): clear_screen, dibujar regiones
    C->>H: end_frame()
    Note over H,C: el resto del fotograma se salta, el siguiente empieza a su hora
```

De ello se siguen dos consecuencias, y no dependen del lenguaje en el que escribas:

* **Un fotograma que termina antes espera.** Un programa que necesita una décima parte del presupuesto sigue funcionando a 60 fotogramas por
  segundo.
* **Un fotograma que se pasa se ralentiza.** Si pasan más de 250.000 ciclos entre dos llamadas a `end_frame()`, la
  CPU se corta en el límite del fotograma y continúa en el siguiente. No se salta nada y nada se
  pone al día: el juego va a la mitad de velocidad, o a un tercio. [El presupuesto de ciclos](#el-presupuesto-de-ciclos) lo mide.

El bucle completo más pequeño no necesita ninguna clase. Es C a secas, que v32c++ acepta tal cual
(consulta el [capítulo 3](03-hello-world.es.md#primero-un-programa-en-c)):

```cpp
void main() {
    int x = 0;
    int dx = 4;
    int text[16];                          // una cadena es un array de palabras, un carácter cada una

    while (1) {
        // ----- actualizar ---------------------------------------------------------
        x += dx;
        if (x > screen_width - 100 || x < 0) dx = -dx;

        // ----- dibujar ------------------------------------------------------------
        clear_screen(color_darkgray);
        print_at(x, 100, "FRAME LOOP");

        itoa(get_frame_counter(), text, 10);
        print_at(20, 300, "FRAME COUNTER:");
        print_at(170, 300, text);

        itoa(get_cycle_counter(), text, 10);   // ciclos usados hasta ahora EN ESTE fotograma
        print_at(20, 320, "CYCLES SO FAR:");
        print_at(170, 320, text);

        end_frame();                           // devuelve el resto del fotograma
    }
}
```

![el bucle: una palabra en movimiento y los dos contadores](images/ch09-loop.png)

Tres cosas en las que fijarse. `end_frame()` es *lo único* que marca el ritmo del juego; si lo quitas, el bucle gira
durante los 250.000 ciclos completos de cada fotograma con una imagen impredecible. El contador de ciclos que se imprime aquí cuenta los
ciclos *consumidos hasta ahora en este fotograma* (vale 1.448 cuando se dibuja el texto: el bucle es barato). Y el **contador de
fotogramas** cuenta los fotogramas desde que se **encendió** la consola, incluidos los unos 250 fotogramas del logotipo de la BIOS:
la captura se tomó en el fotograma 100 del cartucho y muestra 351. Un juego que quiera "fotogramas desde que empecé"
lleva su propio contador, como hace `Game::frame` más abajo.

> [!NOTE]
> La entrada se captura una vez por fotograma, así que leer un botón dos veces en un fotograma da la misma respuesta; las órdenes de dibujo y
> de sonido se ven como un solo lote al final del fotograma. Nunca tienes que sincronizarte con nada: haz
> tu trabajo y llama a `end_frame()`.

Reglas para el bucle, todas impuestas por el hardware:

1. **Exactamente un `end_frame()` por vuelta, al que se llegue por todos los caminos.**
2. **Actualiza y luego dibuja.** Ambos leen el mismo estado; mantenerlos separados te permite saltarte el dibujo (una pausa, una
   transición) sin alterar la lógica.
3. **Borra y luego dibuja, en cada fotograma.** La pantalla no se borra sola; un borrado cuesta media pantalla del
   presupuesto de píxeles ([capítulo 10](10-graphics.es.md#el-presupuesto-de-píxeles)).
4. **Termina todo tu trabajo antes de `end_frame()`**: lo que dejes sin hacer ocurre en el siguiente fotograma, tarde.

## Escenas

Un juego tiene pantallas (título, partida, pausa, fin de partida) y cada una quiere que se le hagan las mismas dos preguntas en cada fotograma: *¿qué
cambia?* y *¿qué aspecto tiene?* C usaría un `switch` sobre una variable de estado (el [capítulo 7 de v32as](../v32as/07-game-loop-and-timing.es.md#máquinas-de-estados)
hace lo mismo con una tabla de saltos). C++ ofrece una herramienta mejor: una **clase por pantalla**, todas derivadas de una misma clase
base abstracta, y un bucle que guarda un puntero a la actual y llama a las mismas dos funciones virtuales, sea cual sea
esa pantalla. Añadir una pantalla es añadir una clase; no cambia nada más.

### Escribirlo a mano

`handmade.cpp` construye el diseño sin biblioteca. Primero la clase base: las funciones virtuales puras dicen lo que una
pantalla *tiene* que hacer, y un destructor virtual hace que `delete` sobre un puntero a la base ejecute el destructor de la clase derivada
([capítulo 7](07-inheritance-and-virtual.es.md#funciones-virtuales)):

```cpp
// Una pantalla del juego.  Una clase virtual pura: solo dice lo que se le puede pedir a una escena.
class Scene {
public:
    virtual ~Scene() {}
    virtual void update() = 0;
    virtual void draw() = 0;
};
```

Después el bucle. Posee el puntero a la escena actual y cambia **entre fotogramas**, nunca en medio de uno:

```cpp
class Game {
public:
    Scene *current;
    Scene *pending;

    Game() : current(0), pending(0) {}

    void change(Scene *next) { pending = next; }

    void run(Scene *first) {
        current = first;
        while (true) {
            current->update();
            clear_screen(color_black);
            current->draw();
            end_frame();
            if (pending != 0) {              // cambia ENTRE fotogramas, nunca en medio de uno
                delete current;
                current = pending;
                pending = 0;
            }
        }
    }
};
```

¿Por qué no cambiar inmediatamente? `change()` se llama desde dentro del propio `update()` de una escena. Si borrara la escena
actual en el acto, el código seguiría ejecutándose dentro de un objeto que ya no existe: las funciones miembro
volverían a memoria liberada. Anotar la petición y atenderla después de `end_frame()` hace que no quede nada ejecutándose cuando
se borra la escena antigua. Este es el **cambio diferido** al que acaba llegando todo sistema de escenas.

Las escenas en sí son clases derivadas normales. Fíjate en que `BoxScene::update()` se declara en la clase y se
define *después* de `CountScene`, porque el `change()` de cada escena nombra a la otra clase:

```cpp
class BoxScene : public Scene {
public:
    int x;
    int dx;
    BoxScene() : x(100), dx(3) {}
    void update();
    void draw() {
        select_texture(-1);
        select_region(256);                  // el único píxel blanco de la textura de la BIOS
        set_drawing_scale(60.0, 60.0);
        draw_region_zoomed_at(x, 150);
    }
};

class CountScene : public Scene {
public:
    int count;
    CountScene() : count(0) {}
    void update() {
        count++;
        if (gamepad_button_start() == 1) game.change(new BoxScene());
    }
    void draw() {
        int text[16];
        itoa(count, text, 10);
        print_at(20, 20, "COUNTING (START SWITCHES SCENE)");
        print_at(20, 60, text);
    }
};

void BoxScene::update() {
    x += dx;
    if (x > 500 || x < 20) dx = -dx;
    if (gamepad_button_start() == 1) game.change(new CountScene());
}
```

`Game game;` en el ámbito de archivo es un **objeto de ámbito de archivo**: v32c++ lo construye al principio de `main()` y lo destruye
cuando `main()` termina ([capítulo 6](06-classes-and-objects.es.md#constructores-y-destructores)). Las escenas se construyen con
`new` y las libera el bucle, así que el juego nunca tiene más de una a la vez.

La salida de abajo es la salida de todo [`handmade.cpp`](examples/ch09-loop/handmade.cpp), que se lista aquí completo para que no quede nada sin ver:

<details>
<summary>El programa completo: <code>handmade.cpp</code></summary>

```cpp
// handmade.cpp: una clase base Scene y un bucle Game escritos desde cero, sin biblioteca.
// Dos escenas: un contador que cuenta fotogramas y una caja que rebota; Start cambia entre ellas.

#title "Ch 9: scenes by hand"
#version 1.0

#include "video.h"
#include "input.h"
#include "time.h"
#include "string.h"

// Una pantalla del juego.  Una clase virtual pura: solo dice lo que se le puede pedir a una escena.
class Scene {
public:
    virtual ~Scene() {}
    virtual void update() = 0;
    virtual void draw() = 0;
};

class Game;

// Posee la escena actual y ejecuta el bucle.
class Game {
public:
    Scene *current;
    Scene *pending;

    Game() : current(0), pending(0) {}

    void change(Scene *next) { pending = next; }

    void run(Scene *first) {
        current = first;
        while (true) {
            current->update();
            clear_screen(color_black);
            current->draw();
            end_frame();
            if (pending != 0) {              // cambia ENTRE fotogramas, nunca en medio de uno
                delete current;
                current = pending;
                pending = 0;
            }
        }
    }
};

Game game;                                   // un objeto de ámbito de archivo: se construye cuando empieza main()

class BoxScene : public Scene {
public:
    int x;
    int dx;
    BoxScene() : x(100), dx(3) {}
    void update();
    void draw() {
        select_texture(-1);
        select_region(256);                  // el único píxel blanco de la textura de la BIOS
        set_drawing_scale(60.0, 60.0);
        draw_region_zoomed_at(x, 150);
    }
};

class CountScene : public Scene {
public:
    int count;
    CountScene() : count(0) {}
    void update() {
        count++;
        if (gamepad_button_start() == 1) game.change(new BoxScene());
    }
    void draw() {
        int text[16];
        itoa(count, text, 10);
        print_at(20, 20, "COUNTING (START SWITCHES SCENE)");
        print_at(20, 60, text);
    }
};

void BoxScene::update() {
    x += dx;
    if (x > 500 || x < 20) dx = -dx;
    if (gamepad_button_start() == 1) game.change(new CountScene());
}

void main() {
    game.run(new CountScene());
}
```

</details>

![una escena de contador y una escena de caja, que se alternan con Start](images/ch09-handmade.png)

### En qué se convierte

Con `-vv`, v32c++ comenta el C que escribe. Las funciones virtuales de `Scene` se convierten en una **vtable**: un struct de
punteros a función, una instancia compartida por clase, y un puntero oculto a ella en cada objeto:

```c
struct Scene_VTable {
    void(Scene *)* Scene__dtor__void;
    void(Scene *)* Scene__update__void;
    void(Scene *)* Scene__draw__void;
};

struct Scene {
    /* C has no built-in dynamic dispatch -- this pointer to a table of function pointers is how a virtual call finds the right override at runtime */
    Scene_VTable *vtable;
};
```

y las dos llamadas virtuales del bucle son llamadas indirectas a través de ese puntero:

```c
        this->current->vtable->Scene__update__void(this->current);
        clear_screen(color_black);
        this->current->vtable->Scene__draw__void(this->current);
        end_frame();
```

El coste de esa indirección se mide [más abajo](#el-presupuesto-de-ciclos): 4 ciclos más que una llamada directa. Una escena
cuesta una palabra extra por objeto (el puntero a la vtable) y una pequeña tabla por clase.

### Scene y Game de la biblioteca

El [`scene.hpp`](examples/lib/scene.hpp) de la biblioteca es la misma idea con las cosas que todo juego acaba añadiendo:

```cpp
// Una pantalla del juego.  Deriva de ella y sobrescribe update() y draw().
class Scene {
public:
    Game *game;               // lo asigna Game cuando la escena pasa a ser la actual

    Scene() : game(0) {}
    virtual ~Scene() {}

    virtual void enter() {}   // la escena acaba de pasar a ser la actual
    virtual void leave() {}   // otra escena está a punto de tomar el relevo
    virtual void update() = 0;   // un paso de la lógica del juego (las entradas ya están leídas)
    virtual void draw() = 0;     // pinta el fotograma (la pantalla ya está borrada)
};
```

* `enter()` y `leave()` son ganchos opcionales (una escena arranca la música en `enter()` y la para en `leave()`);
  `update()` y `draw()` son puras.
* La escena tiene un puntero a su `Game`, así que puede llegar a lo que comparten todas las escenas sin variables globales.

`Game` lleva ese estado compartido y el bucle:

```cpp
class Game {
public:
    Gamepad pad1;
    Gamepad pad2;
    Random random;
    int frame;                // fotogramas desde que empezó run()
    int cycles;               // ciclos de CPU que usó el fotograma anterior, antes de su end_frame()
    int background;           // el color con el que se borra la pantalla en cada fotograma

    Game() : pad1(0), pad2(1), frame(0), cycles(0), background(color_black),
             current(0), pending(0), pendingOwned(false), currentOwned(false), quitting(false) {}

    ~Game() {
        if (current != 0) {
            current->leave();
            if (currentOwned) delete current;
        }
    }

    // Pide otra escena a partir del principio del siguiente fotograma.  Si "owned" es true (el
    // valor por defecto), Game borra la escena a la que sustituye, así que pasa una creada con "new";
    // pasa false para una escena que vive en otro sitio (una global, o una local de main()).
    void change(Scene *next, bool owned = true) {
        pending = next;
        pendingOwned = owned;
    }

    void quit() { quitting = true; }

    // Ejecuta "first" y después las escenas que vaya pidiendo, fotograma a fotograma, hasta quit().
    void run(Scene *first, bool owned = true) {
        change(first, owned);
        while (!quitting) {
            switchIfRequested();
            pad1.update();
            pad2.update();
            current->update();
            clear_screen(background);
            current->draw();
            cycles = get_cycle_counter();     // cuánto de los 250.000 usó este fotograma
            end_frame();
            frame++;
        }
    }
```

En cada fotograma, `run()` hace lo siguiente: cambia de escena si se pidió (ejecutando `leave()` y `enter()`), lee los dos
mandos, `update()`, borra a `background`, `draw()`, recuerda la cuenta de ciclos, `end_frame()`. Los mandos se leen
*antes* de `update()` y los lee el bucle, así que todas las escenas ven el mismo `game->pad1` y `game->pad2` actualizados
([capítulo 11](11-input.es.md)). `Game::cycles` son los ciclos de CPU que usó el fotograma (la demo de la biblioteca lo imprime en la esquina de su pantalla: unos 4.600).

`change(next, owned)` recibe una escena creada con `new` y borra la antigua por ti cuando `owned` es true (el
valor por defecto): el *propietario* de un objeto del montón es quien lo borra, y aquí el propietario es el bucle, así que una escena
nunca puede perderse. Pasa `false` para una escena que vive en otro sitio (una global o una local de `main()`) y `Game` la
dejará en paz. Si el juego termina con una escena activa, `~Game()` ejecuta su `leave()` y la borra: RAII al
nivel de una pantalla entera.

```cpp
private:
    Scene *current;
    Scene *pending;
    bool pendingOwned;
    bool currentOwned;
    bool quitting;
```

### Una escena de título, una de partida y una de fin de partida

`scenes.cpp` usa las clases de la biblioteca. Tres escenas cambian de una a otra, así que dos de ellas tienen que nombrar una clase
que se define más tarde: declárala (`class PlayScene;`), define las clases y luego define los métodos en los que
aparece `new PlayScene()` *después* de todas las clases:

```cpp
class PlayScene;

class TitleScene : public Scene {
public:
    Text big;
    Text small;

    TitleScene() : big(color_yellow, 3), small(color_white, 1) {}

    void update();
    void draw() {
        big.drawCentered(120, "BOUNCE");
        small.drawCentered(220, "PRESS START");
    }
};

class OverScene : public Scene {
public:
    int bounces;
    Text big;
    Text small;

    OverScene(int count) : bounces(count), big(color_red, 3), small(color_white, 1) {}

    void update();
    void draw() {
        big.drawCentered(100, "TIME UP");
        small.draw(250, 190, "BOUNCES");
        small.number(340, 190, bounces);
        small.drawCentered(240, "START: AGAIN");
    }
};

class PlayScene : public Scene {
public:
    Vec2 pos;
    Vec2 vel;
    Rect court;
    Countdown timer;
    int bounces;
    Text hud;

    PlayScene() : pos(320.0, 180.0), vel(4.0, 3.0), court(20.0, 40.0, 600.0, 300.0),
                  timer(300), bounces(0), hud() {}

    void enter() { game->background = 0xFF301010; }
    void leave() { game->background = color_black; }

    void update() {
        pos += vel;
        if (pos.x < court.x || pos.x > court.right())  { vel.x = -vel.x; bounces++; }
        if (pos.y < court.y || pos.y > court.bottom()) { vel.y = -vel.y; bounces++; }
        timer.tick();
        if (timer.done()) game->change(new OverScene(bounces));
    }

    void draw() {
        frameBox(court, 2.0, color_gray);
        fillRect(pos.x - 8.0, pos.y - 8.0, 16.0, 16.0, color_orange);
        hud.draw(20, 10, "TIME");
        hud.number(80, 10, timer.left / 60);
    }
};

void TitleScene::update() {
    if (game->pad1.pressed(BtnStart)) game->change(new PlayScene());
}

void OverScene::update() {
    if (game->pad1.pressed(BtnStart)) game->change(new TitleScene());
}
```

La salida de abajo es la salida de todo [`scenes.cpp`](examples/ch09-loop/scenes.cpp), que se lista aquí completo para que no quede nada sin ver:

<details>
<summary>El programa completo: <code>scenes.cpp</code></summary>

```cpp
// scenes.cpp: las clases Game y Scene de la biblioteca: una escena de título, una de partida y una de fin de partida
// que cambian de una a otra.  Partida: una pelota rebota durante cinco segundos; A en el título empieza.

#title "Ch 9: scenes"
#version 1.0

#include "../lib/gamelib.hpp"

class PlayScene;

class TitleScene : public Scene {
public:
    Text big;
    Text small;

    TitleScene() : big(color_yellow, 3), small(color_white, 1) {}

    void update();
    void draw() {
        big.drawCentered(120, "BOUNCE");
        small.drawCentered(220, "PRESS START");
    }
};

class OverScene : public Scene {
public:
    int bounces;
    Text big;
    Text small;

    OverScene(int count) : bounces(count), big(color_red, 3), small(color_white, 1) {}

    void update();
    void draw() {
        big.drawCentered(100, "TIME UP");
        small.draw(250, 190, "BOUNCES");
        small.number(340, 190, bounces);
        small.drawCentered(240, "START: AGAIN");
    }
};

class PlayScene : public Scene {
public:
    Vec2 pos;
    Vec2 vel;
    Rect court;
    Countdown timer;
    int bounces;
    Text hud;

    PlayScene() : pos(320.0, 180.0), vel(4.0, 3.0), court(20.0, 40.0, 600.0, 300.0),
                  timer(300), bounces(0), hud() {}

    void enter() { game->background = 0xFF301010; }
    void leave() { game->background = color_black; }

    void update() {
        pos += vel;
        if (pos.x < court.x || pos.x > court.right())  { vel.x = -vel.x; bounces++; }
        if (pos.y < court.y || pos.y > court.bottom()) { vel.y = -vel.y; bounces++; }
        timer.tick();
        if (timer.done()) game->change(new OverScene(bounces));
    }

    void draw() {
        frameBox(court, 2.0, color_gray);
        fillRect(pos.x - 8.0, pos.y - 8.0, 16.0, 16.0, color_orange);
        hud.draw(20, 10, "TIME");
        hud.number(80, 10, timer.left / 60);
    }
};

void TitleScene::update() {
    if (game->pad1.pressed(BtnStart)) game->change(new PlayScene());
}

void OverScene::update() {
    if (game->pad1.pressed(BtnStart)) game->change(new TitleScene());
}

void main() {
    Game game;
    game.run(new TitleScene());
}
```

</details>

![la escena de título, la de partida y la de fin de partida](images/ch09-scenes.png)

Cosas que ver en `PlayScene`: la posición y la velocidad son **tipos valor** `Vec2` con `+=`; la pista es un `Rect`;
un `Countdown` avanza una vez por fotograma, así que "cinco segundos" es `timer(300)` (no interviene ningún reloj: el fotograma *es* el reloj,
a exactamente 60 por segundo); `enter()` y `leave()` cambian el color de fondo compartido. El tiempo contado en fotogramas es
determinista: las mismas entradas dan siempre la misma partida, lo que facilita probarlo con
`v32sim --input`.

> [!TIP]
> Crea una escena con `new` en `change()` en el momento en que dejas la antigua, y pon el estado de cada visita en su
> constructor: `OverScene(bounces)` recibe la puntuación como argumento, así que nada necesita una global. Una escena que tiene que
> sobrevivir (un menú de pausa encima de una partida) es el caso para `owned = false`.

## El presupuesto de ciclos

250.000 ciclos por fotograma es un presupuesto generoso para código compilado: unos cuantos miles de sentencias. Pero C++ facilita gastar
ciclos sin verlos, así que merece la pena saber lo que cuesta cada cosa. `budget.cpp` cronometra una ejecución de
cada operación entre dos lecturas del contador de ciclos, restando los 8 ciclos que cuestan las propias dos lecturas:

```cpp
#define MEASURE(n, stmt) { int t0 = get_cycle_counter(); stmt; int t1 = get_cycle_counter(); costs[n] = t1 - t0 - overhead; }
```

La salida de abajo es la salida de todo [`budget.cpp`](examples/ch09-loop/budget.cpp), que se lista aquí completo para que no quede nada sin ver:

<details>
<summary>El programa completo: <code>budget.cpp</code></summary>

```cpp
// budget.cpp: lo que cuestan las cosas, en ciclos de CPU.  Cada operación se ejecuta una vez entre dos lecturas
// del contador de ciclos (el propio contador cuesta un poco: ese sobrecoste se mide y se resta).
// La tabla se imprime en la pantalla; los números son los que se citan en el capítulo 9.

#title "Ch 9: the cycle budget"
#version 1.0

#include "../lib/gamelib.hpp"

// Una escena cuyo update() no hace nada, para cronometrar una llamada virtual.
class Idle : public Scene {
public:
    void update() {}
    void draw() {}
};

class Plain {                         // la misma llamada sin "virtual"
public:
    void update() {}
};

class Point3 {                        // tres palabras, para una copia por valor
public:
    float a;
    float b;
    float c;
    Point3() : a(1.0), b(2.0), c(3.0) {}
};

float takeByValue(Point3 p) { return p.a; }
float takeByRef(const Point3 &p) { return p.a; }

int costs[16];

// MEASURE(índice-de-etiqueta, sentencia): ejecuta la sentencia una vez y guarda su coste, sin el sobrecoste.
int overhead = 0;
#define MEASURE(n, stmt) { int t0 = get_cycle_counter(); stmt; int t1 = get_cycle_counter(); costs[n] = t1 - t0 - overhead; }

class BudgetScene : public Scene {
public:
    Text t;
    BudgetScene() : t() {}

    void enter() {
        int a = get_cycle_counter();
        int b = get_cycle_counter();
        overhead = b - a;

        Idle idle;
        Scene *scene = &idle;
        Plain plain;
        Vec2 u(1.0, 2.0);
        Vec2 v(3.0, 4.0);
        Vec2 w;
        Rect r1(0.0, 0.0, 10.0, 10.0);
        Rect r2(5.0, 5.0, 10.0, 10.0);
        Point3 p3;
        float f = 0.0;
        bool hit = false;
        int n = 0;

        costs[0] = overhead;
        MEASURE(1, plain.update());
        MEASURE(2, scene->update());
        MEASURE(3, w = u + v);
        MEASURE(4, u += v);
        MEASURE(5, f = u.length());
        MEASURE(6, hit = r1.overlaps(r2));
        MEASURE(7, n = game->random.range(0, 9));
        MEASURE(8, game->pad1.update());
        MEASURE(9, hit = game->pad1.pressed(BtnA));
        MEASURE(10, f = takeByValue(p3));
        MEASURE(11, f = takeByRef(p3));
        MEASURE(12, t.draw(0, 0, "TEN CHARS!"));
        MEASURE(13, t.number(0, 0, 12345));
        MEASURE(14, fillRect(0.0, 0.0, 10.0, 10.0, color_red));
        Vec2 *heap;
        MEASURE(15, heap = new Vec2(1.0, 2.0));
        delete heap;
    }

    void update() {}

    void label(int row, const char *name) {
        t.draw(40, 20 + row * 20, name);
        t.number(420, 20 + row * 20, costs[row]);
    }

    void draw() {
        label(0,  "two reads of the counter");
        label(1,  "direct call, empty");
        label(2,  "virtual call, empty");
        label(3,  "Vec2 w = u + v");
        label(4,  "Vec2 u += v");
        label(5,  "u.length()");
        label(6,  "Rect overlaps");
        label(7,  "Random range");
        label(8,  "Gamepad update");
        label(9,  "Gamepad pressed");
        label(10, "Point3 by value");
        label(11, "Point3 by reference");
        label(12, "Text draw 10 chars");
        label(13, "Text number");
        label(14, "fillRect");
        label(15, "new Vec2");
    }
};

void main() {
    Game game;
    game.run(new BudgetScene());
}
```

</details>

![costes en ciclos medidos en la consola](images/ch09-budget.png)

| Operación | Ciclos |
|---|---:|
| llamada directa a un método vacío | 9 |
| llamada **virtual** a un método vacío | 13 |
| `Vec2 w = u + v` (devuelve un `Vec2` por valor) | 48 |
| `u += v` (modifica `u` en el sitio) | 24 |
| `u.length()` (incluye la raíz cuadrada) | 49 |
| `Rect::overlaps` | 70 |
| `Random::range(0, 9)` | 46 |
| `Gamepad::update()` (lee 11 controles) | 194 |
| `Gamepad::pressed(BtnA)` | 26 |
| `Point3` (3 palabras) pasado por valor | 22 |
| lo mismo pasado por `const &` | 18 |
| `Text::draw`, 10 caracteres | 806 |
| `Text::number(12345)` | 682 |
| `fillRect` | 88 |
| `new Vec2` (el `malloc` del SDK) | 142 |

Lo que esto dice, ordenado por la frecuencia con que importa:

* **Una llamada virtual cuesta unos pocos ciclos más que una directa** (4 aquí): una carga extra del puntero a la vtable
  y un salto indirecto. No es razón para evitar `virtual` en el código de un juego; es razón para no ponerlo en
  algo que se llama cien mil veces por fotograma ([capítulo 7](07-inheritance-and-virtual.es.md#lo-que-cuesta-una-llamada-virtual)).
* **Los tipos valor son baratos pero no gratis.** `u + v` construye un `Vec2` nuevo y lo copia hacia fuera: el doble de lo que cuesta `+=`.
  En un bucle interno, prefiere la forma que modifica (`+=`) y pasa las cosas como `const &`. Pasar tres palabras por valor
  cuesta unos cuatro ciclos más que por referencia: irrelevante para una llamada, apreciable para diez mil.
* **El texto es lo caro**: unos 80 ciclos por carácter (cada glifo es una selección de región y un dibujo).
  Una pantalla con 400 caracteres de texto gasta 32.000 ciclos, una octava parte del fotograma. Cuando puedas, dibuja solo lo que cambia,
  y no formatees números que no vas a mostrar.
* **`new` no es gratis**: 142 ciclos para un objeto pequeño, más el trabajo de `delete` y la contabilidad del montón.
  Crea las cosas en los cambios de escena, no en cada fotograma; el [capítulo 8](08-memory.es.md#pools-de-objetos) muestra los pools.
* Un `Gamepad::update()` son 194 ciclos: nada de qué preocuparse, y la razón de que la clase lea el mando una vez por
  fotograma en lugar de preguntar al hardware en cada consulta.

### Qué pasa cuando te pasas del presupuesto

`overrun.cpp` quema en cada fotograma una cantidad de tiempo elegida y cuenta cuántas vueltas del juego caben en 60
fotogramas de la máquina. Arriba y Abajo cambian la carga:

```cpp
    void update() {
        if (game->pad1.repeated(BtnUp, 20, 4))   work += WorkStep;
        if (game->pad1.repeated(BtnDown, 20, 4) && work > 0) work -= WorkStep;

        int s = sink;
        for (int i = 0; i < work; i++) s += i;         // el trabajo
        sink = s;

        pos.x += 4.0;                                  // un marcador que avanza un paso fijo por VUELTA
        if (pos.x > 620.0) pos.x = 0.0;
        cyclesUsed = get_cycle_counter();
    }
```

La salida de abajo es la salida de todo [`overrun.cpp`](examples/ch09-loop/overrun.cpp), que se lista aquí completo para que no quede nada sin ver:

<details>
<summary>El programa completo: <code>overrun.cpp</code></summary>

```cpp
// overrun.cpp: qué pasa cuando un fotograma necesita más de 250.000 ciclos.
// Arriba / Abajo cambian la cantidad de trabajo que se hace en cada fotograma; la escena cuenta sus propias vueltas
// frente al contador de fotogramas de la consola, para que la pérdida de velocidad se vea.

#title "Ch 9: overrunning the budget"
#version 1.0

#include "../lib/gamelib.hpp"

enum Load { WorkStep = 2000, FrameBudget = 250000 };

class OverrunScene : public Scene {
public:
    Text t;
    int work;                    // iteraciones de bucle quemadas por fotograma (unos pocos ciclos cada una)
    int sink;                    // evita que el bucle que quema tiempo sea "inútil"
    int windowStart;             // el contador de fotogramas de la máquina cuando empezó la ventana
    int loopsAtStart;            // la cuenta de fotogramas de este juego cuando empezó la ventana
    int loopsPerSecond;          // cuántas vueltas del juego caben en 60 fotogramas de la máquina
    int cyclesUsed;
    Vec2 pos;

    OverrunScene() : t(), work(0), sink(0), windowStart(0), loopsAtStart(0),
                     loopsPerSecond(0), cyclesUsed(0), pos(0.0, 300.0) {}

    void enter() {
        windowStart = get_frame_counter();
        loopsAtStart = game->frame;
    }

    void update() {
        if (game->pad1.repeated(BtnUp, 20, 4))   work += WorkStep;
        if (game->pad1.repeated(BtnDown, 20, 4) && work > 0) work -= WorkStep;

        int s = sink;
        for (int i = 0; i < work; i++) s += i;         // el trabajo
        sink = s;

        pos.x += 4.0;                                  // un marcador que avanza un paso fijo por VUELTA
        if (pos.x > 620.0) pos.x = 0.0;
        cyclesUsed = get_cycle_counter();
    }

    void draw() {
        if (get_frame_counter() - windowStart >= 60) {
            loopsPerSecond = game->frame - loopsAtStart;
            windowStart = get_frame_counter();
            loopsAtStart = game->frame;
        }
        t.draw(20, 20, "UP / DOWN: MORE / LESS WORK");
        t.draw(20, 60, "WORK ITERATIONS");  t.number(300, 60, work);
        t.draw(20, 90, "CYCLES THIS UPDATE"); t.number(300, 90, cyclesUsed);
        t.draw(20, 120, "BUDGET");           t.number(300, 120, FrameBudget);
        t.draw(20, 160, "LOOPS PER SECOND"); t.number(300, 160, loopsPerSecond);
        fillRect(pos.x, pos.y, 20.0, 20.0, color_green);
    }
};

void main() {
    Game game;
    game.run(new OverrunScene());
}
```

</details>

![el mismo bucle con 12.000 iteraciones y con 24.000](images/ch09-overrun.png)

| Trabajo por fotograma | Ciclos por fotograma | Vueltas del juego por segundo |
|---:|---:|---:|
| 0 | 536 | 60 |
| 12.000 iteraciones | 180.536 | 60 |
| 24.000 iteraciones | unos 360.000 | 30 |

Con 12.000 iteraciones el juego usa 180.536 de sus 250.000 ciclos y mantiene sus 60 vueltas por segundo; con 24.000 el
fotograma necesita unos 360.000, así que ocupa dos fotogramas de la máquina y el juego va a 30 vueltas por segundo. Todo
lo que hace el juego va más lento, *incluidas su entrada y su sonido*, porque la idea que tiene el juego del tiempo es el bucle,
no el reloj. La última fila (34.000) no da 20: el trabajo necesita unos 2,04 fotogramas, así que sigue ocupando tres... y
el redondeo se nota en las cuentas. Lo que hay que recordar: **el coste por fotograma es un precipicio, no una pendiente**. Un juego
al 95 % del presupuesto funciona perfectamente y uno al 101 % va a la mitad de velocidad.

> [!WARNING]
> No puedes ver que te pasas del presupuesto desde dentro del programa, porque el contador de ciclos vuelve a empezar en el siguiente fotograma.
> Compruébalo comparando tu propio contador de vueltas con el contador de fotogramas de la máquina (como hace `overrun.cpp`), o ejecuta
> `v32sim --frame-stats=FILE` ([capítulo 17](17-debugging.es.md#depurar-con-v32sim)), que lista los ciclos de cada
> fotograma y, en su columna `end`, si el fotograma terminó con un `wait` (`w`) o lo cortó el presupuesto (`b`).

Dos maneras de mantenerse dentro del presupuesto en C++: haz que el trabajo por fotograma no dependa del número de *cosas* que no han
cambiado (una puntuación que solo se dibuja cuando cambia), y mide con `Game::cycles` mientras desarrollas. Los juegos
de esta serie lo muestran en la esquina de la pantalla.

## Números aleatorios

La consola tiene un único generador de números aleatorios: un registro de hardware que devuelve el siguiente valor de un
generador congruencial lineal cada vez que se lee (`rand()` en `misc.h`), y que toma una semilla cuando se escribe
(`srand()`). La biblioteca lo envuelve en `Random`:

```cpp
#pragma once
// random.hpp: Random, una clase fina sobre el generador de números aleatorios de la consola.
//
// El generador es un único registro de hardware (misc.h: rand() lo lee, srand() lo escribe), así que todos
// los objetos Random comparten la misma secuencia: la clase le da una cara más amable, no estado privado.

#include "misc.h"

class Random {
public:
    // Poner una semilla hace que una ejecución sea reproducible.  El hardware ignora el 0.
    void seed(int s) { srand(s); }

    // Un valor en bruto en 1 .. 2147483646 (nunca negativo, nunca 0).
    int next() { return rand(); }

    // Un número entero de lo a hi, ambos incluidos.  Usa % (los bits bajos del generador son débiles).
    int range(int lo, int hi) { return lo + rand() % (hi - lo + 1); }

    // Un float en [0, 1).
    float unit() { return (rand() % 10000) / 10000.0; }

    // Verdadero "percent" veces de cada 100.
    bool chance(int percent) { return rand() % 100 < percent; }
};
```

Como es un único registro, *todos* los objetos `Random`, y todas las llamadas a `rand()` en cualquier sitio, comparten la misma secuencia. La
clase le da una interfaz más amable; no te da generadores independientes. `random.cpp` imprime los primeros valores
tras dos semillas y reparte 20.000 extracciones de `range(0, 9)` en diez casillas:

La salida de abajo es la salida de todo [`random.cpp`](examples/ch09-loop/random.cpp), que se lista aquí completo para que no quede nada sin ver:

<details>
<summary>El programa completo: <code>random.cpp</code></summary>

```cpp
// random.cpp: el generador de números aleatorios de la consola: sus primeros valores tras el reinicio, tras una
// semilla, y lo uniformemente que reparte Random::range() 20.000 extracciones en diez casillas.

#title "Ch 9: random numbers"
#version 1.0

#include "../lib/gamelib.hpp"

class RandomScene : public Scene {
public:
    int first[5];                 // los cinco primeros valores en bruto
    int seeded[3];                // y tras seed(12345)
    int buckets[10];
    Text t;

    RandomScene() : t() {
        for (int i = 0; i < 10; i++) buckets[i] = 0;
    }

    void enter() {
        // La BIOS ya usó el generador antes de que arrancara este cartucho, así que los
        // valores no son los del encendido.  Poner una semilla los hace conocidos.
        game->random.seed(1);
        for (int i = 0; i < 5; i++) first[i] = game->random.next();
        game->random.seed(12345);
        for (int i = 0; i < 3; i++) seeded[i] = game->random.next();

        game->random.seed(2024);
        for (int i = 0; i < 20000; i++) buckets[game->random.range(0, 9)]++;
    }

    void update() {}

    void draw() {
        t.draw(20, 10, "AFTER SEED 1:");
        for (int i = 0; i < 5; i++) t.number(20 + i * 120, 34, first[i]);
        t.draw(20, 70, "AFTER SEED 12345:");
        for (int i = 0; i < 3; i++) t.number(20 + i * 120, 94, seeded[i]);

        t.draw(20, 130, "range(0, 9) x 20000 (BARS: COUNT / 14):");
        for (int i = 0; i < 10; i++) {
            int h = buckets[i] / 14;                       // unas 2000 extracciones cada una: 143 píxeles
            fillRect(40 + i * 56, 340 - h, 40, h, color_cyan);
            t.number(40 + i * 56, 340 - h - 24, buckets[i]);
        }
    }
};

void main() {
    Game game;
    game.run(new RandomScene());
}
```

</details>

![valores tras una semilla, y la distribución de range(0, 9)](images/ch09-random.png)

Hechos que confirma la captura:

* Tras `seed(1)` la secuencia es exactamente 1, 48271, 182605794, 1291394886, 1914720637 (el generador `minstd`:
  `next = current * 48271 mod 2147483647`); tras `seed(12345)` empieza por 12345, 595905495, 1558181227. **Misma semilla,
  misma partida**: pon como semilla una constante para que un fallo sea reproducible y una prueba repetible.
* Los valores van de 1 a 2.147.483.646: nunca 0, nunca negativos. Así que `rand() % n` nunca tiene un sesgo por un
  problema de signo, y `range(lo, hi)` es `lo + rand() % (hi - lo + 1)`.
* Las diez casillas, de 2.000 extracciones esperadas cada una, salieron entre 1.960 y 2.063. Así es el azar; no es
  un defecto.
* Al encender, el generador vale 1, pero la BIOS ya lo ha usado antes de que arranque tu cartucho, así que un juego sin
  semilla no empieza desde un estado conocido. Para jugar distinto cada vez, usa como semilla algo que varíe:
  el **contador de fotogramas en el momento en que el jugador pulsa Start** es la opción clásica (el tiempo que tarda el jugador
  en pulsar un botón es la entropía). Para jugar igual cada vez, pon como semilla una constante en `main()`.

> [!NOTE]
> La [referencia de ensamblador](../asmref.es.md#rng) advierte de que los bits bajos de este tipo de generador son débiles, y
> aconseja tomar el resto por una cantidad (`rand() % n`) en lugar de aplicar una máscara (`rand() & 7`). Todo `Random`
> hace lo primero.

## Juntándolo todo

Las piezas de este capítulo forman una sola imagen: un `Game` ejecuta una `Scene` en cada fotograma; una escena es una clase con
`update()` y `draw()`; el cambio de escena se aplaza hasta el límite del fotograma y libera la escena antigua; el tiempo se mide en
fotogramas; el presupuesto es de 250.000 ciclos por fotograma y 4 de ellos son una llamada virtual. Todos los juegos de esta serie
empiezan con `Game::run(new TitleScene())`.

El [capítulo 10](10-graphics.es.md) llena `draw()` de sprites, y los dos siguientes dan a la escena su entrada y su sonido.

---

← [8. Memoria](08-memory.es.md) · [Índice](README.es.md) · [10. Gráficos](10-graphics.es.md) →
