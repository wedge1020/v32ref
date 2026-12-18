[English](11-input.md) | **Español** | [Français](11-input.fr.md)

# 11. Entrada

Un mando de Vircon32 tiene once controles (las cuatro direcciones de la cruceta, Start, A, B, X, Y, L, R) y la consola
tiene cuatro mandos. El hardware no te dice "se ha pulsado un botón"; te dice durante cuántos fotogramas ha estado un control
en su estado actual, y todo lo demás (mantenido, pulsado, soltado, autorrepetición) es aritmética sobre ese número.
Este capítulo muestra lo que devuelve una lectura, construye sobre ello la clase **`Gamepad`** de la biblioteca, y usa
dos instancias para dos jugadores.

Necesitas el [capítulo 9](09-game-loop-and-scenes.es.md) (`Game` lee los mandos una vez por fotograma). El hardware, puerto a
puerto, está en el [capítulo 9 de v32as](../v32as/09-input.es.md) y en la [referencia de ensamblador](../asmref.es.md#input). Los programas están en
[`examples/ch11-input/`](examples/ch11-input/); compila cada uno con `v32c++ -o obj/NAME.c NAME.cpp && ./Make.sh`.

## Contenido

- [Lo que devuelve una lectura](#lo-que-devuelve-una-lectura)
- [Una clase de mando](#una-clase-de-mando)
- [Dos jugadores](#dos-jugadores)
- [Probar la entrada sin mando](#probar-la-entrada-sin-mando)
- [Juntándolo todo](#juntándolo-todo)

## Lo que devuelve una lectura

El SDK lee cada control con una función propia (`gamepad_left()`, `gamepad_button_a()`, ...) que actúan sobre el
**mando seleccionado** (`select_gamepad(0..3)`). Cada una devuelve un **recuento de fotogramas con signo** que nunca es exactamente cero en
el sentido de "pulsado":

* **mayor que 0**: pulsado, durante ese número de fotogramas. **1 es el fotograma en que bajó.**
* **0 o menos**: sin pulsar, durante ese número de fotogramas. **-1 es el fotograma en que se soltó.** Un mando que nadie ha tocado da
  -3600 (los recuentos se limitan a +/-3600, un minuto).

Así que "está pulsado" es `> 0`, "se acaba de pulsar" es `== 1` y "se acaba de soltar" es `== -1`. La cruceta no puede
informar de Izquierda y Derecha (ni de Arriba y Abajo) a la vez: pulsar una suelta la opuesta. Todo esto se captura una vez por
fotograma, cuando empieza el fotograma, así que dos lecturas en un mismo fotograma coinciden. `gamepad_is_connected()` es un simple sí/no, y un mando
que no está conectado ignora la entrada y sigue dando -3600.

`monitor.cpp` muestra los números en bruto usando solo el SDK, con sintaxis de C a secas (una función con un parámetro
array, un bucle `while (1)`):

```cpp
void show(int row, int *label, int value) {
    int text[16];
    print_at(40, 40 + row * 22, label);
    itoa(value, text, 10);
    print_at(200, 40 + row * 22, text);
}

void main() {
    while (1) {
        clear_screen(color_black);
        select_gamepad(0);

        print_at(40, 10, "GAMEPAD 0   CONNECTED:");
        print_at(300, 10, gamepad_is_connected() ? "YES" : "NO");

        show(0,  "LEFT",  gamepad_left());
        show(1,  "RIGHT", gamepad_right());
        show(2,  "UP",    gamepad_up());
        show(3,  "DOWN",  gamepad_down());
        show(4,  "START", gamepad_button_start());
        show(5,  "A",     gamepad_button_a());
        show(6,  "B",     gamepad_button_b());
        show(7,  "X",     gamepad_button_x());
        show(8,  "Y",     gamepad_button_y());
        show(9,  "L",     gamepad_button_l());
        show(10, "R",     gamepad_button_r());

        print_at(40, 300, ">0: HELD FOR N FRAMES (1 = JUST PRESSED)");
        print_at(40, 322, "<=0: UP FOR N FRAMES (-1 = JUST RELEASED)");
        end_frame();
    }
}
```

![izquierda: recuentos en bruto con A mantenido 21 fotogramas y Derecha 11; derecha: la tabla de la clase Gamepad](images/ch11-monitor-gamepad.png)

En la mitad izquierda de la imagen, tomada 20 fotogramas después de que bajara A (el script mantiene A desde el fotograma 10) y 10 después de que lo hiciera Derecha, A
da 21, Derecha da 11 y todo lo demás da -3600. Pulsa y suelta tú un botón y mira cómo el recuento
sube, luego salta a -1 durante un solo fotograma y baja: ese único fotograma en -1 es tu única oportunidad de ver la suelta.

> [!NOTE]
> El SDK también tiene `gamepad_direction(&dx, &dy)`, que rellena dos ints con -1, 0 o 1 a partir de la cruceta, y
> `gamepad_direction_normalized()` para floats cuya diagonal tiene longitud 1. El `<v32/input.hpp>` de v32cxx envuelve el SDK
> con valores `Button` tipados y un `GamepadScope` (un objeto RAII que selecciona un mando y restaura el
> anterior en la llave de cierre; consulta el [capítulo 6](06-classes-and-objects.es.md#constructores-y-destructores)). La biblioteca de esta serie mantiene su propio `Gamepad`, más pequeño, para que
> funcione solo con las cabeceras del SDK.

## Una clase de mando

Leer once controles con once llamadas a función, y recordar qué mando está seleccionado, es justo para lo que sirve una clase. `Gamepad`
guarda un número de mando y los once recuentos, los refresca en `update()` y responde a todas las preguntas a partir de la
instantánea guardada:

```cpp
#pragma once
// gamepad.hpp: Gamepad, una instantánea de los controles de un mando con mantenido / pulsado / soltado.
//
// La consola captura los mandos una vez por fotograma y cada control se lee como un RECUENTO DE FOTOGRAMAS CON SIGNO:
// +N = mantenido N fotogramas (1 es el fotograma en que bajó), -N = suelto N fotogramas (-1 es el fotograma
// en que se soltó; un mando que nadie ha tocado da -3600).  Gamepad lee los once controles en
// un array en update(), así que todas las preguntas de un fotograma ven el mismo estado.

#include "input.h"

enum Btn {
    BtnLeft, BtnRight, BtnUp, BtnDown,
    BtnStart, BtnA, BtnB, BtnX, BtnY, BtnL, BtnR,
    BtnCount
};

class Gamepad {
public:
    int id;                  // 0..3, cuál de los cuatro mandos de la consola
    bool isConnected;
    int state[BtnCount];     // los recuentos de fotogramas con signo, indexados por Btn

    Gamepad(int padId = 0) : id(padId), isConnected(false) { clear(); }

    // Lee el mando.  Llámalo una vez al principio de cada fotograma, antes de que nada haga una pregunta.
    void update() {
        int previous = get_selected_gamepad();
        select_gamepad(id);
        isConnected = gamepad_is_connected();
        state[BtnLeft]  = gamepad_left();
        state[BtnRight] = gamepad_right();
        state[BtnUp]    = gamepad_up();
        state[BtnDown]  = gamepad_down();
        state[BtnStart] = gamepad_button_start();
        state[BtnA]     = gamepad_button_a();
        state[BtnB]     = gamepad_button_b();
        state[BtnX]     = gamepad_button_x();
        state[BtnY]     = gamepad_button_y();
        state[BtnL]     = gamepad_button_l();
        state[BtnR]     = gamepad_button_r();
        select_gamepad(previous);
    }

    int  frames(Btn b) const   { return state[b]; }          // el recuento con signo en bruto
    bool held(Btn b) const     { return state[b] > 0; }      // pulsado ahora mismo
    bool pressed(Btn b) const  { return state[b] == 1; }     // bajó en este fotograma
    bool released(Btn b) const { return state[b] == -1; }    // subió en este fotograma

    // Verdadero en el fotograma de la pulsación, después otra vez tras "delay" fotogramas y cada "interval"
    // fotogramas a partir de ahí: la autorrepetición de un teclado o del cursor de un menú.
    bool repeated(Btn b, int delay, int interval) const {
        int n = state[b];
        if (n == 1) return true;
        return n > delay && (n - delay) % interval == 0;
    }

    int dx() const { return held(BtnRight) - held(BtnLeft); }    // -1, 0 o 1
    int dy() const { return held(BtnDown) - held(BtnUp); }       // la y crece hacia abajo

private:
    void clear() {
        for (int i = 0; i < BtnCount; i++) state[i] = -3600;
    }
};
```

Aspectos de diseño:

* **Una instantánea.** `update()` lee todos los controles una vez; `held`, `pressed` y `released` solo miran el array.
  Todas las preguntas de un fotograma coinciden, a una escena nunca le tiene que importar si otra escena seleccionó otro mando, y el
  coste se paga una sola vez (los 194 ciclos medidos en el [capítulo 9](09-game-loop-and-scenes.es.md#el-presupuesto-de-ciclos)).
* **`update()` restaura la selección.** Primero lee `get_selected_gamepad()` y luego lo vuelve a poner, así que un `Gamepad` se puede
  usar junto a código de entrada del SDK en bruto sin alterarlo.
* **El botón es un enum.** `Btn` da nombre a los controles y sirve además como índice del array. `BtnCount` es el tamaño del
  array, y el truco habitual con enums para decir "cuántos".
* **`repeated(b, delay, interval)`** es la autorrepetición al estilo de un teclado construida solo a partir del recuento de fotogramas: verdadero en el
  fotograma de la pulsación, después tras `delay` fotogramas y cada `interval` fotogramas mientras el botón sigue pulsado. No se guarda ningún estado extra, porque el recuento *es* el estado.
* **`dx()` y `dy()`** convierten la cruceta en -1/0/1, listos para multiplicar por una velocidad. `held()` devuelve un `bool`, y
  `bool - bool` es un int en C, así que la expresión `held(BtnRight) - held(BtnLeft)` funciona sin más.

La clase es también el sitio desde donde algún día la entrada podría venir de otra parte (una demo grabada para un modo de atracción, un
jugador por red): el juego pregunta `pad.pressed(BtnA)` y no le importa de dónde salen los números.

`Game` posee dos (`pad1`, `pad2`) y los actualiza antes de cada `update()`. `gamepad.cpp` es una tabla de todos los
controles y un cursor de menú gobernado por `repeated()`:

```cpp
class PadScene : public Scene {
public:
    Text t;
    Text hot;
    int cursor;
    int pressedCount;     // cuántas veces se pulsó A
    int releasedCount;

    PadScene() : t(), hot(color_yellow, 1), cursor(0), pressedCount(0), releasedCount(0) {}

    void update() {
        Gamepad &pad = game->pad1;
        // autorrepetición: el primer movimiento al instante, luego tras 20 fotogramas, luego cada 5 fotogramas
        if (pad.repeated(BtnDown, 20, 5) && cursor < 7) cursor++;
        if (pad.repeated(BtnUp, 20, 5) && cursor > 0)   cursor--;
        if (pad.pressed(BtnA))  pressedCount++;
        if (pad.released(BtnA)) releasedCount++;
    }

    void row(int i, const char *name, Btn b) {
        Gamepad &pad = game->pad1;
        Text &x = pad.held(b) ? hot : t;
        int y = 40 + i * 22;
        x.draw(40, y, name);
        x.number(120, y, pad.frames(b));
        if (pad.held(b))     x.draw(220, y, "H");
        if (pad.pressed(b))  x.draw(250, y, "P");
        if (pad.released(b)) x.draw(280, y, "R");
    }

    void draw() {
        t.draw(40, 10, "BUTTON   FRAMES   H   P   R");
        row(0, "LEFT", BtnLeft);   row(1, "RIGHT", BtnRight);
        row(2, "UP", BtnUp);       row(3, "DOWN", BtnDown);
        row(4, "START", BtnStart); row(5, "A", BtnA);
        row(6, "B", BtnB);         row(7, "X", BtnX);
        row(8, "Y", BtnY);         row(9, "L", BtnL);
        row(10, "R", BtnR);

        t.draw(360, 10, "MENU (AUTO-REPEAT)");
        for (int i = 0; i < 8; i++) {
            if (i == cursor) fillRect(360, 40 + i * 24, 200, 22, color_blue);
            t.draw(372, 44 + i * 24, "ITEM");
            t.number(432, 44 + i * 24, i + 1);
        }
        t.draw(360, 270, "A PRESSED");   t.number(480, 270, pressedCount);
        t.draw(360, 294, "A RELEASED");  t.number(480, 294, releasedCount);
    }
};
```

La mitad derecha de la captura de arriba se tomó tras mantener Abajo durante 40 fotogramas y pulsar A una vez: el cursor fue hasta
el séptimo elemento (un paso al instante y luego uno cada 5 fotogramas tras un retardo de 20 fotogramas), la tabla muestra `START` mantenido con
31 fotogramas y `H`, y `DOWN` dando -29, los fotogramas desde que se soltó. Los contadores de A de la parte inferior del menú
cuentan una pulsación y una suelta: cada uno de esos dos eventos dura exactamente un fotograma.

> [!TIP]
> `pressed()` se dispara en el fotograma en que baja el botón, así que una pulsación es un evento aunque el jugador lo mantenga durante un
> segundo. Esa es la prueba adecuada para "saltar", "disparar una vez", "elegir una opción del menú", "pausa". Usa `held()` para
> "caminar" y "seguir disparando". Usa `released()` para "soltar para lanzar un disparo cargado".

## Dos jugadores

Dos jugadores son una clase usada dos veces. Un `Player` guarda un **puntero a su `Gamepad`** (no una copia: una copia sería una
instantánea que nunca se actualiza), su propia nave y un contador. El mismo `update()` sirve para los dos:

```cpp
class Player {
public:
    Gamepad *pad;
    Sprite ship;
    int presses;
    int color;

    Player(Gamepad *p, float x, int c) : pad(p), presses(0), color(c) {
        ship = Sprite(sheet, 0);
        ship.pos = Vec2(x, 200.0);
        ship.tint = c;
        ship.setScale(2.0);
    }

    void update() {
        if (!pad->isConnected) return;
        ship.pos += Vec2(pad->dx(), pad->dy()) * 4.0;
        if (pad->held(BtnL)) ship.angle -= 0.06;
        if (pad->held(BtnR)) ship.angle += 0.06;
        if (pad->pressed(BtnA)) presses++;
    }

    void draw(int hudX) {
        Text t(color, 1);
        if (pad->isConnected) {
            ship.draw();
            t.draw(hudX, 10, "PRESSES");
            t.number(hudX + 80, 10, presses);
        } else {
            t.draw(hudX, 10, "NOT CONNECTED");
        }
    }
};
```

El jugador 1 usa `game->pad1` (el mando 0) y el jugador 2, `game->pad2` (el mando 1). `isConnected` permite a un juego decidir qué hacer con un mando que no está
enchufado: este se salta la actualización y muestra "NOT CONNECTED" en lugar de la nave. La escena construye sus jugadores en
`enter()` porque necesita `game`, que el bucle asigna justo antes de `enter()`, y los borra en su destructor,
así que no se pierde nada cuando se sustituye la escena:

```cpp
class TwoScene : public Scene {
public:
    Player *p1;
    Player *p2;

    TwoScene() : p1(0), p2(0) {}
    ~TwoScene() { delete p1; delete p2; }

    void enter() {
        p1 = new Player(&game->pad1, 160.0, color_cyan);
        p2 = new Player(&game->pad2, 480.0, color_orange);
    }
    void update() { p1->update(); p2->update(); }
    void draw() { p1->draw(20); p2->draw(380); }
};
```

La salida de abajo es la salida de todo [`gamepad.cpp`](examples/ch11-input/gamepad.cpp), que se lista aquí completo para que no quede nada sin ver:

<details>
<summary>El programa completo: <code>gamepad.cpp</code></summary>

```cpp
// gamepad.cpp: la clase Gamepad.  Una tabla de todos los controles (recuento en bruto, mantenido, pulsado,
// soltado) y un cursor de menú que se mueve con autorrepetición.

#title "Ch 11: the Gamepad class"
#version 1.0

#include "../lib/gamelib.hpp"

class PadScene : public Scene {
public:
    Text t;
    Text hot;
    int cursor;
    int pressedCount;     // cuántas veces se pulsó A
    int releasedCount;

    PadScene() : t(), hot(color_yellow, 1), cursor(0), pressedCount(0), releasedCount(0) {}

    void update() {
        Gamepad &pad = game->pad1;
        // autorrepetición: el primer movimiento al instante, luego tras 20 fotogramas, luego cada 5 fotogramas
        if (pad.repeated(BtnDown, 20, 5) && cursor < 7) cursor++;
        if (pad.repeated(BtnUp, 20, 5) && cursor > 0)   cursor--;
        if (pad.pressed(BtnA))  pressedCount++;
        if (pad.released(BtnA)) releasedCount++;
    }

    void row(int i, const char *name, Btn b) {
        Gamepad &pad = game->pad1;
        Text &x = pad.held(b) ? hot : t;
        int y = 40 + i * 22;
        x.draw(40, y, name);
        x.number(120, y, pad.frames(b));
        if (pad.held(b))     x.draw(220, y, "H");
        if (pad.pressed(b))  x.draw(250, y, "P");
        if (pad.released(b)) x.draw(280, y, "R");
    }

    void draw() {
        t.draw(40, 10, "BUTTON   FRAMES   H   P   R");
        row(0, "LEFT", BtnLeft);   row(1, "RIGHT", BtnRight);
        row(2, "UP", BtnUp);       row(3, "DOWN", BtnDown);
        row(4, "START", BtnStart); row(5, "A", BtnA);
        row(6, "B", BtnB);         row(7, "X", BtnX);
        row(8, "Y", BtnY);         row(9, "L", BtnL);
        row(10, "R", BtnR);

        t.draw(360, 10, "MENU (AUTO-REPEAT)");
        for (int i = 0; i < 8; i++) {
            if (i == cursor) fillRect(360, 40 + i * 24, 200, 22, color_blue);
            t.draw(372, 44 + i * 24, "ITEM");
            t.number(432, 44 + i * 24, i + 1);
        }
        t.draw(360, 270, "A PRESSED");   t.number(480, 270, pressedCount);
        t.draw(360, 294, "A RELEASED");  t.number(480, 294, releasedCount);
    }
};

void main() {
    Game game;
    game.run(new PadScene());
}
```

</details>

![jugador 1 (cian) y jugador 2 (naranja): cada uno se dirige con su propio mando](images/ch11-twoplayers.png)

La ejecución de la imagen alimenta el primer mando con `Right@10-60,Up@30-50` más dos pulsaciones de A, y el segundo con `Left@10-60,R@40-80`
más una A: el jugador 1 (cian) fue hacia arriba y a la derecha y pulsó dos veces; el jugador 2 (naranja) fue a la izquierda y giró en sentido horario con R,
y pulsó una vez.

> [!NOTE]
> El número de un mando es su **puerto**, no un "jugador": un juego debería decir "el mando 0 es el jugador 1" en un solo sitio (aquí, en el
> `enter()` de la escena). Cuando un juego necesita un modo de un jugador, aceptar entrada de cualquier mando conectado es un bucle sobre los cuatro
> `Gamepad`: la biblioteca mantiene dos, que es lo que necesitan los juegos de los tutoriales.

## Probar la entrada sin mando

No necesitas hardware para probar la entrada. `v32sim` acepta un script por mando: `--input='Start@60-62,Up@100-140'` mantiene Start durante
los fotogramas 60 a 62 y Arriba del 100 al 140 del **cartucho** (el fotograma 0 es el primer fotograma del cartucho; el logotipo de la BIOS
no cuenta), y `--input2=...` hace lo mismo para el segundo mando. Todas las capturas de este capítulo salen de
ejecuciones como

```sh
v32sim -B $BIOS --fast -q -r -x --max-frames=700 --screenshot-at=30 \
       --screenshot-file=shot-%d.png --input='A@10-40,Right@20-70,B@50-51' bin/monitor.v32 </dev/null
```

así que la *misma* entrada produce la *misma* partida cada vez: un script de entrada más un `seed()` aleatorio fijo es una prueba
automatizada de un juego entero. (`--max-frames` cuenta el logotipo de la BIOS, unos 250 fotogramas, así que pide unos 700.)

## Juntándolo todo

| Pregunta | Respuesta |
|---|---|
| ¿Está pulsado el botón? | `pad.held(BtnA)` : recuento > 0 |
| ¿Bajó en este fotograma? | `pad.pressed(BtnA)` : recuento == 1 |
| ¿Subió en este fotograma? | `pad.released(BtnA)` : recuento == -1 |
| Moverse con la cruceta | `pos += Vec2(pad.dx(), pad.dy()) * speed` |
| Cursor de menú | `pad.repeated(BtnDown, 20, 5)` |
| Dos jugadores | dos `Gamepad`, cada `Player` tiene un puntero al suyo |

El teclado y el ratón necesitan hardware extra (un dispositivo v32io): están en el [capítulo 18](18-advanced-features.es.md), el de
funciones avanzadas de esta serie, y en el propio [`docs/V32IO.md`](https://github.com/wedge1020/v32cxx/blob/main/docs/V32IO.md) de v32cxx. El [capítulo 12](12-sound.es.md) da
al juego su sonido.

---

← [10. Gráficos](10-graphics.es.md) · [Índice](README.es.md) · [12. Sonido](12-sound.es.md) →
