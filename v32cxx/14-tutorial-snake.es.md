[English](14-tutorial-snake.md) | **Español** | [Français](14-tutorial-snake.fr.md)

# 14. Tutorial: Snake

Snake es un juego de lógica sobre una cuadrícula, y es un primer juego agradable para C++ porque todo en él es una cosa pequeña con reglas: una *posición*, un *tablero*, una *serpiente*, una *puntuación en una tarjeta*. En este capítulo lo construyes en seis pasos, cada uno un programa que compila y se ejecuta: una hoja de sprites con un tipo valor `Cell` y una clase `Grid`, un cuerpo guardado en un **búfer circular**, una clase `Snake` con una cola de giros pendientes, un `Board` que posee las reglas (comida a partir del generador de números aleatorios, crecimiento, puntuación, velocidad), tres **escenas** (título, partida, fin de partida) sobre el bucle `Game` de la biblioteca, y una clase `HighScore` que guarda la mejor puntuación en la **tarjeta de memoria**, protegida por una comprobación de firma, para que sobreviva a un apagado.

Necesitas los capítulos anteriores, sobre todo [6. Clases y objetos](06-classes-and-objects.es.md) (constructores, tipos valor, operadores), [8. Memoria](08-memory.es.md) (dónde viven los objetos), [9. Bucle de juego y escenas](09-game-loop-and-scenes.es.md) (la biblioteca `Game`/`Scene` y los números aleatorios), [10. Gráficos](10-graphics.es.md) (regiones, sprites, texto) y [11. Entrada](11-input.es.md) (`Gamepad`). El juego terminado es [`examples/snake/snake.cpp`](examples/snake/snake.cpp) con sus cabeceras; todos los programas intermedios están en [`examples/snake/steps/`](examples/snake/steps/).

Este es un Snake escrito para C++ y v32cxx, no traducido de la versión en [Lua](../v32lua/11-tutorial-snake.es.md) ni de la de [ensamblador](../v32as/12-tutorial-snake.es.md). Donde aquellas guardan números en arrays y ramifican según una variable de estado, esta versión da un tipo a cada idea: `Cell`, `Grid`, `Snake`, `Board`, `HighScore`, y una clase `Scene` por pantalla.

> [!NOTE]
> Todo lo que sigue se construyó con v32cxx `20270101-release` y el `compile` oficial, y se ejecutó en [v32sim](https://github.com/wedge1020/v32sim) con entrada guionizada, capturas y un archivo de tarjeta de memoria.

## Contenido

- [Diseño: tipos para las ideas](#diseño-tipos-para-las-ideas)
- [Paso 1: una hoja de sprites, Cell y Grid](#paso-1-una-hoja-de-sprites-cell-y-grid)
- [Paso 2: el cuerpo como búfer circular](#paso-2-el-cuerpo-como-búfer-circular)
- [Paso 3: una clase Snake que gira](#paso-3-una-clase-snake-que-gira)
- [Paso 4: el Board: comida, crecimiento y puntuación](#paso-4-el-board-comida-crecimiento-y-puntuación)
- [Paso 5: escenas](#paso-5-escenas)
- [Paso 6: una puntuación máxima en la tarjeta de memoria](#paso-6-una-puntuación-máxima-en-la-tarjeta-de-memoria)
- [Compílalo y pruébalo](#compílalo-y-pruébalo)
- [Ideas para ampliarlo](#ideas-para-ampliarlo)

![Snake en juego: una serpiente de cinco celdas, una manzana, la puntuación en la franja superior](images/snake-play.png)

## Diseño: tipos para las ideas

**La cuadrícula.** La pantalla mide 640 por 360 píxeles. Con celdas de 20 píxeles salen 32 columnas, y 17 filas bajo una franja de 20 píxeles para la puntuación (la fuente de la BIOS mide 20 píxeles de alto). Una posición es una `Cell` con una columna y una fila; solo se convierte en píxeles al dibujarla. La cuadrícula tiene `32 * 17 = 544` celdas.

**El anillo.** La serpiente es una cola de celdas: cada movimiento añade una en la cabeza y, salvo que la serpiente acabe de comer, quita una de la cola. Desplazar un array en cada movimiento copiaría hasta 544 celdas; un **búfer circular** no copia ninguna. Mantén un array fijo y dos índices, `head` y `tail`, y deja que ambos den la vuelta al llegar al final del array:

```text
  slot:   0   1   2   3   4   5   6   7        capacidad 8 en este dibujo (544 en el juego)
        +---+---+---+---+---+---+---+---+
        | . | T | o | o | H | . | . | . |      T = cola, H = cabeza, o = cuerpo
        +---+---+---+---+---+---+---+---+
              ^               ^
           tailIdx=1       headIdx=4

  ranura siguiente a i:   i + 1, o 0 tras la última ranura (el anillo da la vuelta)
```

**El mapa de ocupación.** El juego pregunta constantemente "¿esta celda es parte de la serpiente?", para morir cuando te muerdes y para poner comida en una celda vacía. Buscar en el anillo cuesta hasta 544 comparaciones; en su lugar, el `Grid` guarda una palabra por celda, 1 donde está la serpiente. Un movimiento cambia como mucho dos entradas, así que "¿está ocupada `c`?" es una lectura de array.

**Las clases.**

```mermaid
classDiagram
    Scene <|-- TitleScene
    Scene <|-- PlayScene
    Scene <|-- OverScene
    PlayScene *-- Board
    PlayScene *-- Countdown : reloj
    Board *-- Grid
    Board *-- Snake
    Board *-- Cell : comida
    Snake --> Grid : mantiene su ocupación
    Snake *-- Cell : el anillo
    TitleScene ..> HighScore
    OverScene ..> HighScore
    class Board {
      step() StepResult
      stepFrames() int
    }
    class Snake {
      steer() advance() next()
    }
    class HighScore {
      load() submit()
    }
```

`Cell`, `Grid`, `Snake` y `Board` no saben nada de dibujar ni de la consola: son reglas. Las escenas (de la `Scene` de la biblioteca; consulta [9. Bucle de juego y escenas](09-game-loop-and-scenes.es.md#escenas)) las dibujan y les suministran entrada y tiempo. Esa separación es la principal decisión de diseño: las reglas se pueden leer, y probar, sin pantalla.

**El reloj.** El juego se ejecuta 60 veces por segundo, pero la serpiente se mueve de 5 a 15 celdas por segundo. Un `Countdown` (de la biblioteca) cuenta fotogramas; cuando se agota, la serpiente se mueve y la cuenta atrás vuelve a empezar. La entrada se lee y la pantalla se dibuja en cada fotograma; solo el movimiento va al ritmo lento.

**Lo que cuesta.** Todo lo que sigue está construido con clases sin funciones virtuales, aparte de las tres escenas, así que una llamada a método es una llamada normal con un argumento `this` de más. Los objetos viven unos dentro de otros (un `Board` *contiene* su `Grid` y su `Snake`, el anillo es un array miembro), así que una partida entera es un único bloque de unas 1.650 palabras que se reserva al crear una `PlayScene` y se libera cuando la siguiente escena la sustituye. El único precio de este orden es que crear una `PlayScene` construye 544 `Cell`: un fotograma de unos 17.000 ciclos (el 7 % del presupuesto de un fotograma), una vez por partida.

## Paso 1: una hoja de sprites, Cell y Grid

La hoja son siete tiles de 20 por 20 en fila: un segmento de cuerpo, la manzana, cuatro cabezas (derecha, abajo, izquierda, arriba) y una cabeza muerta. [`make_assets.py`](examples/snake/make_assets.py) la escribe solo con la biblioteca estándar de Python:

```sh
$ python3 make_assets.py
wrote .../examples/snake/assets/snake.png (140, 20)
```

Los tiles de cabeza están en el orden del enum `Dir` de más abajo, así que la región de una cabeza es `RegHead + direction`, sin tabla. Primero los dos tipos pequeños, [`cell.hpp`](examples/snake/cell.hpp):

```cpp
#pragma once
// cell.hpp: Cell (una posición en la cuadrícula, un tipo valor) y Dir (las cuatro direcciones).

// Las cuatro direcciones, numeradas en sentido horario desde "derecha", que es también el orden de los tiles
// de cabeza en la hoja de sprites: la región de una cabeza es RegHead + dir.  La opuesta de d es
// (d + 2) % 4.
enum Dir { DirRight, DirDown, DirLeft, DirUp };

// Una columna y una fila de la cuadrícula.  Dos palabras, que se copian libremente y se comparan con == como un int.
class Cell {
public:
    int x;
    int y;

    Cell(int cx = 0, int cy = 0) : x(cx), y(cy) {}

    bool operator==(const Cell &o) const { return x == o.x && y == o.y; }
    bool operator!=(const Cell &o) const { return x != o.x || y != o.y; }

    // La celda vecina en la dirección d (puede quedar fuera de la cuadrícula: lo pregunta Grid::inside()).
    Cell toward(int d) const {
        switch (d) {
        case DirRight: return Cell(x + 1, y);
        case DirDown:  return Cell(x, y + 1);
        case DirLeft:  return Cell(x - 1, y);
        }
        return Cell(x, y - 1);
    }
};
```

`Cell` es un **tipo valor** ([capítulo 6](06-classes-and-objects.es.md#tipos-valor-y-operadores)): dos palabras, que se copian por asignación y se comparan con `==`. `toward()` devuelve una `Cell` por valor, cosa que el C de Vircon32 no puede hacer con un struct, así que v32c++ lo convierte en un puntero oculto, como muestra el C generado (`v32c++ -vv` lo conserva; la llamada y el prototipo son salida real):

```c
void Cell__toward__int(const Cell * this, Cell * __v32_ret, int d);
...
Cell__toward__int((&c), (&c), ((d + 2) % 4));        /* c = c.toward((d + 2) % 4); */
```

Tú escribes `c = c.toward(d)`; el compilador pasa la propia dirección de `c` como hueco para el resultado. (Escribir en el objeto que se está leyendo es seguro aquí porque `toward` construye la celda nueva en un temporal y la copia al final.)

Después, [`grid.hpp`](examples/snake/grid.hpp):

```cpp
#pragma once
// grid.hpp: Grid, el campo de juego.  Conoce su tamaño, qué celdas ocupa la serpiente y dónde cae
// una celda en la pantalla.  No sabe nada de serpientes: Snake la mantiene al día.

#include <array>
#include "../lib/vec2.hpp"
#include "cell.hpp"

// 32 columnas de celdas de 20 píxeles = 640 píxeles; 17 filas = 340 píxeles, bajo una franja de 20 píxeles para la puntuación.
enum GridLayout { GridW = 32, GridH = 17, GridCells = 544, CellPx = 20, GridTop = 20 };

class Grid {
public:
    Grid() : taken(0) { clear(); }

    void clear() {
        used.fill(0);
        taken = 0;
    }

    bool inside(const Cell &c) const { return c.x >= 0 && c.x < GridW && c.y >= 0 && c.y < GridH; }
    bool occupied(const Cell &c) const { return used[c.y * GridW + c.x] != 0; }

    void mark(const Cell &c)   { used[c.y * GridW + c.x] = 1; taken++; }
    void unmark(const Cell &c) { used[c.y * GridW + c.x] = 0; taken--; }

    int freeCount() const { return GridCells - taken; }

    // La n-ésima celda vacía en orden de lectura, con n de 0 a freeCount() - 1.  Elegir n al azar
    // y recorrer hasta ella hace que todas las celdas vacías sean igual de probables, sin reintentos.
    Cell nthFree(int n) const {
        for (int i = 0; i < GridCells; i++) {
            if (used[i] == 0) {
                if (n == 0) return Cell(i % GridW, i / GridW);
                n--;
            }
        }
        return Cell(0, 0);
    }

    // Dónde está el centro de una celda en la pantalla (los anclajes de los sprites están en sus centros).
    Vec2 center(const Cell &c) const {
        return Vec2(c.x * CellPx + CellPx / 2, GridTop + c.y * CellPx + CellPx / 2);
    }

private:
    std::array<int, GridCells> used;    // una palabra por celda: 1 donde está la serpiente
    int taken;                          // cuántas celdas ocupa la serpiente
};
```

Tres cosas en las que fijarse. El array es un **`std::array<int, GridCells>`**: v32c++ lo expande en un struct normal, y `used[i]` se convierte en `this->used.m_data[i]`, escrito en el sitio sin ninguna llamada ([16. Contenedores, cadenas y genéricos](16-containers-strings-and-generics.es.md#arrays-fijos)). Su longitud debe ser un literal, un `#define` o una constante de enum, y por eso los tamaños están en un `enum GridLayout` (v32cxx no tiene `constexpr` ni constantes de ámbito de clase). Y `nthFree()` está escrito para la comida: con `n` elegido al azar, hace que todas las celdas vacías sean igual de probables y siempre termina, mientras que "probar celdas al azar hasta dar con una vacía" se ralentiza a medida que la serpiente llena el tablero.

Las regiones se definen una vez al principio de `main` con el `define_region` del SDK. Sus argumentos de anclaje van en coordenadas de la *textura*, así que el centro del tile `i` es `i * 20 + 10`, no `10`:

```cpp
void defineRegions() {
    select_texture(Sheet);
    for (int i = 0; i < 7; i++) {
        select_region(i);
        define_region(i * CellPx, 0, i * CellPx + CellPx - 1, CellPx - 1,
                      i * CellPx + CellPx / 2, CellPx / 2);
    }
}
```

[`steps/step1.cpp`](examples/snake/steps/step1.cpp) dibuja una serpiente de cuatro celdas y una manzana a través de `Grid::center()`. Compila cada paso en su carpeta:

```sh
$ cd examples/snake/steps
$ v32c++ -o obj/step1.c step1.cpp && ./Make.sh
...
BUILD SUCCESSFUL
```

No hace falta ningún indicador: el propio v32c++ silencia el aviso de `this` sin usar de la biblioteca, y los pasos que incluyen `<v32/memcard.hpp>` (del paso 6 en adelante) encuentran esa cabecera junto al binario de `v32c++`, desde cualquier carpeta ([el README de la biblioteca](examples/lib/README.es.md) da más detalles).

**Ahora deberías ver** una serpiente verde con la cabeza a la derecha de tres celdas de cuerpo, y una manzana a su derecha.

## Paso 2: el cuerpo como búfer circular

[`steps/step2.cpp`](examples/snake/steps/step2.cpp) guarda el anillo en una pequeña clase propia:

```cpp
class Ring {
public:
    std::array<Cell, SnakeCapacity> cells;
    int head;                // índice de la celda más nueva
    int tail;                // índice de la celda más antigua
    int count;

    Ring() : head(0), tail(0), count(0) {}

    void push(const Cell &c) {
        head++;
        if (head == SnakeCapacity) head = 0;
        cells[head] = c;
        count++;
    }

    void pop() {
        tail++;
        if (tail == SnakeCapacity) tail = 0;
        count--;
    }

    Cell at(int i) const {                       // 0 = cola, count - 1 = cabeza
        int k = tail + i;
        if (k >= SnakeCapacity) k -= SnakeCapacity;
        return cells[k];
    }
};
```

Un movimiento es un push en la cabeza y un pop en la cola, y no se copia nada. El array es un `std::array<Cell, 544>`: dimensionado para el peor caso, una serpiente que llena el tablero. Sus elementos son objetos, así que v32c++ construye los 544 cuando se construye un `Ring`, que es el coste mencionado más arriba.

La escena mueve la serpiente a un paso fijo con un `Countdown`:

```cpp
    void update() {
        clock.tick();
        if (!clock.done()) return;
        clock.start(10);                         // un movimiento cada 10 fotogramas: 6 por segundo

        Cell h = ring.at(ring.count - 1);
        Cell n = h.toward(DirRight);
        if (!grid.inside(n)) {                   // en la pared: volver a empezar
            ring = Ring();
            ring.head = -1;
            for (int i = 0; i < 4; i++) ring.push(Cell(2 + i, 8));
            return;
        }
        ring.push(n);                            // un movimiento es un push en la cabeza ...
        ring.pop();                              // ... y un pop en la cola
    }
```

`clock.tick()` se ejecuta en cada fotograma; `clock.done()` es verdadero cada diez fotogramas, y `start(10)` lo vuelve a armar. La serpiente avanza hacia la derecha a 6 celdas por segundo y vuelve a empezar al llegar a la pared.

**Ahora deberías ver** la serpiente de cuatro celdas cruzando la pantalla y reapareciendo por la izquierda.

## Paso 3: una clase Snake que gira

El [`snake.hpp`](examples/snake/snake.hpp) final convierte el anillo en la serpiente del juego: además mantiene la ocupación de la cuadrícula al ritmo del cuerpo, y guarda una **cola de giros**.

```cpp
#pragma once
// snake.hpp: Snake, el cuerpo como un búfer circular de celdas.
//
// El cuerpo es una cola: un movimiento añade una celda en la cabeza y, salvo que la serpiente esté creciendo, quita
// una de la cola.  Ambos extremos se mueven por un array fijo que da la vuelta, así que nunca se copia
// ni se reserva nada.  La serpiente mantiene la ocupación del Grid al ritmo de su cuerpo, así que
// "¿esta celda es parte de la serpiente?" es una lectura de array.

#include <array>
#include "cell.hpp"
#include "grid.hpp"

enum SnakeLimits { SnakeCapacity = GridCells, TurnQueueSize = 2 };

class Snake {
public:
    // La cuadrícula se comparte con el Board que posee a ambos: la serpiente guarda una referencia a ella.
    Snake(Grid &g) : grid(g), headIdx(0), tailIdx(0), count(0), dir(DirRight), turnCount(0) {}

    // Coloca una serpiente de "len" celdas que termina en "head", en dirección d, sobre una cuadrícula vacía.
    void reset(const Cell &head, int len, int d) {
        grid.clear();
        dir = d;
        turnCount = 0;
        tailIdx = 0;
        count = 0;
        Cell c = head;
        for (int i = 1; i < len; i++) c = c.toward((d + 2) % 4);   // retrocede hasta la cola
        for (int i = 0; i < len; i++) {
            ring[i] = c;
            grid.mark(c);
            c = c.toward(d);
        }
        count = len;
        headIdx = len - 1;
    }

    // Pide girar hacia la dirección d.  Hasta dos giros esperan en una pequeña cola, así que dos toques rápidos
    // entre dos movimientos (arriba, luego izquierda) cuentan los dos; un giro de vuelta atrás, o la dirección
    // que ya está la última en la cola, se ignora.
    void steer(int d) {
        int last = turnCount > 0 ? turns[turnCount - 1] : dir;
        if (d == last || d == (last + 2) % 4) return;
        if (turnCount < TurnQueueSize) {
            turns[turnCount] = d;
            turnCount++;
        }
    }

    int  length() const { return count; }
    int  heading() const { return dir; }
    Cell head() const { return ring[headIdx]; }
    Cell tail() const { return ring[tailIdx]; }

    // La i-ésima celda contando desde la cola (0) hasta la cabeza (length() - 1).
    Cell at(int i) const {
        int k = tailIdx + i;
        if (k >= SnakeCapacity) k -= SnakeCapacity;
        return ring[k];
    }

    // La celda en la que entra la cabeza en el siguiente movimiento, tras aplicar el giro más antiguo de la cola.
    Cell next() const {
        return head().toward(turnCount > 0 ? turns[0] : dir);
    }

    // Un movimiento: aplica un giro de la cola, quita la cola del cuerpo salvo si "grow", añade la nueva cabeza.
    // Quien llama ya ha comprobado que next() es una celda válida.
    void advance(bool grow) {
        if (turnCount > 0) {
            dir = turns[0];
            turns[0] = turns[1];
            turnCount--;
        }
        Cell h = head().toward(dir);
        if (!grow) {                       // la cola sale primero: la cabeza puede entrar en su celda
            grid.unmark(ring[tailIdx]);
            tailIdx++;
            if (tailIdx == SnakeCapacity) tailIdx = 0;
            count--;
        }
        headIdx++;
        if (headIdx == SnakeCapacity) headIdx = 0;
        ring[headIdx] = h;
        grid.mark(h);
        count++;
    }

private:
    Grid &grid;
    std::array<Cell, SnakeCapacity> ring;
    int headIdx;
    int tailIdx;
    int count;
    int dir;
    std::array<int, TurnQueueSize> turns;
    int turnCount;
};
```

**La cola de giros.** La serpiente se mueve cada 10 fotogramas o así, pero un jugador puede tocar dos direcciones en uno de esos intervalos: arriba, luego izquierda. Si la dirección solo guardara "la siguiente dirección", el segundo toque sobrescribiría el primero y la serpiente giraría hacia el lado equivocado o, peor aún, se daría la vuelta contra sí misma. Así que `steer()` pone en cola hasta dos giros, ignora una repetición e ignora una inversión de la última dirección en cola, y `advance()` toma uno de la cola en cada movimiento. `next()` mira la cola sin cambiar nada, que es lo que necesita la prueba de colisión.

**La cola sale primero.** En `advance()` la cola se quita *antes* de añadir la cabeza. Si fuera al revés, una serpiente que se mueve a la celda que su propia cola está dejando marcaría esa celda y después la borraría, y la cuadrícula diría que la celda de la cabeza está vacía.

> [!NOTE]
> `Snake` guarda la cuadrícula como una **referencia** (`Grid &grid`), ligada en la lista de inicialización: `Board` escribe `snake(grid)`, y `SteerScene` en el paso 3 hace lo mismo. La `Snake` no es dueña del `Grid`, y una referencia lo dice sin un caso nulo que comprobar. (v32cxx 20261128 perdía el operador de dirección en `snake(grid)` cuando `grid` era a su vez un objeto miembro, así que este tutorial usaba entonces un puntero y `&grid`; la versión 20261129 lo pasa correctamente.)

**Leer el C generado.** El anillo es `this->ring.m_data[this->tailIdx]` y una copia de `Cell` es una asignación de struct: ninguna llamada a función en ninguno de los dos casos.

[`steps/step3.cpp`](examples/snake/steps/step3.cpp) mete una `Snake` en una escena con las pruebas de colisión:

```cpp
        Cell n = snake.next();
        bool wall = !grid.inside(n);
        // Morderse: la celda está ocupada, salvo que sea la cola, que se va en este movimiento.
        bool bite = !wall && grid.occupied(n) && !(n == snake.tail());
        if (wall || bite) {
            snake.reset(Cell(8, 8), 4, DirRight);
            return;
        }
```

Un movimiento es mortal cuando la siguiente celda está fuera de la cuadrícula, u ocupada, salvo que sea la cola, que se va en este movimiento. (Cuando la serpiente está *comiendo*, la cola no se va, así que ahí la regla cambia: consulta el paso siguiente.)

**Ahora deberías ver** la serpiente obedecer a la cruceta, y volver a empezar cuando choca con una pared o consigo misma.

## Paso 4: el Board: comida, crecimiento y puntuación

[`board.hpp`](examples/snake/board.hpp) contiene las reglas de una partida, y nada que dibuje:

```cpp
#pragma once
// board.hpp: Board, las reglas del juego sin nada de dibujo: la cuadrícula, la serpiente, la comida,
// la puntuación y lo que hace un paso.  Las escenas lo dibujan y le suministran tiempo y entrada.

#include "../lib/random.hpp"
#include "snake.hpp"

enum StepResult { StepMoved, StepAte, StepDied, StepWon };

class Board {
public:
    Grid  grid;
    Snake snake;       // declarada después de grid: se construye en segundo lugar y guarda una referencia a la cuadrícula
    Cell  food;
    int   score;
    int   eaten;

    Board() : grid(), snake(grid), food(), score(0), eaten(0) {}

    void start(Random &random) {
        snake.reset(Cell(8, 8), 4, DirRight);
        score = 0;
        eaten = 0;
        placeFood(random);
    }

    // Fotogramas entre dos movimientos: 12 al principio, un fotograma menos por cada tres manzanas, nunca menos de 4.
    int stepFrames() const {
        int frames = 12 - eaten / 3;
        return frames < 4 ? 4 : frames;
    }

    // Mueve la serpiente una celda y dice qué ha pasado.
    int step(Random &random) {
        Cell n = snake.next();
        if (!grid.inside(n)) return StepDied;                  // la pared
        bool eating = (n == food);
        if (grid.occupied(n) && !(n == snake.tail() && !eating))
            return StepDied;                                    // ella misma (la cola se está yendo)
        snake.advance(eating);
        if (!eating) return StepMoved;
        eaten++;
        score += 10;
        if (grid.freeCount() == 0) return StepWon;              // la serpiente llena el tablero
        placeFood(random);
        return StepAte;
    }

private:
    void placeFood(Random &random) {
        food = grid.nthFree(random.range(0, grid.freeCount() - 1));
    }
};
```

`step()` devuelve un `StepResult` que dice qué ha pasado y deja que la escena decida qué hacer al respecto: reproducir un sonido, sacudir la pantalla, mostrar un mensaje. Las reglas no llaman a la escena, así que no hay un puntero de vuelta a ella ni ninguna función virtual: la dependencia va en un solo sentido.

* **La comida.** `placeFood()` pide al `Random` de la biblioteca un número entre 0 y el número de celdas libres menos uno, y recorre hasta esa celda con `Grid::nthFree()`. `Random::range()` usa `%`, porque los bits bajos del generador por hardware son débiles ([capítulo 9](09-game-loop-and-scenes.es.md#números-aleatorios)). El generador es un único registro de hardware compartido por todos los objetos `Random`; el juego le pone la semilla desde la pantalla de título.
* **Comer.** El `advance(eating)` de la serpiente conserva la cola cuando la cabeza entra en la celda de la comida, así que crece en uno. La regla de la cola que se va de la prueba de colisión tiene que saberlo: al comer, la cola se queda, así que la celda de la cola *no* está libre.
* **Velocidad.** `stepFrames()` empieza en 12 fotogramas por movimiento y pierde un fotograma por cada tres manzanas, hasta un mínimo de 4 (15 movimientos por segundo).
* **Ganar.** Una serpiente que llena las 544 celdas no deja sitio para la comida: `step()` informa de `StepWon` en lugar de pedirle a `nthFree()` una celda que no existe.

[`steps/step4.cpp`](examples/snake/steps/step4.cpp) es una `PlayScene` alrededor de un `Board` que vuelve a empezar cuando la serpiente muere.

**Ahora deberías ver** una manzana; comérsela alarga la serpiente una celda, suma 10 a la puntuación y, cada tres manzanas, acelera la serpiente.

## Paso 5: escenas

Las tres pantallas son clases derivadas de `Scene`, y `Game` ejecuta la que esté activa ([capítulo 9](09-game-loop-and-scenes.es.md#escenas)):

```mermaid
stateDiagram-v2
    [*] --> TitleScene
    TitleScene --> PlayScene : Start
    PlayScene --> OverScene : la serpiente muere (tras 1 segundo)
    OverScene --> PlayScene : Start
    OverScene --> TitleScene : B
```

Las escenas cambian de una a otra, así que `snake.cpp` declara por adelantado `PlayScene` y define los métodos fuera de la clase, después de las tres clases. La primera parte del archivo:

```cpp
class PlayScene;

// "ETIQUETA 123" centrado en la pantalla: la etiqueta, un espacio, el número.
void labelledNumber(Text &text, int y, const char *label, int value) {
    int digits = 1;
    for (int v = value; v >= 10; v /= 10) digits++;
    int w = text.width(label) + text.charWidth() * (1 + digits);
    int x = 320 - w / 2;
    text.draw(x, y, label);
    text.number(x + text.width(label) + text.charWidth(), y, value);
}

class TitleScene : public Scene {
public:
    Text big;
    Text small;

    TitleScene() : big(color_green, 4), small(color_white, 1) {}
    void update();
    void draw();
};

class PlayScene : public Scene {
public:
    Board     board;
    Countdown clock;        // fotogramas hasta el siguiente movimiento
    Countdown dying;        // fotogramas que la serpiente muerta sigue en pantalla
    bool      dead;
    bool      won;
    Sprite    brush;        // un solo sprite, que se mueve de celda en celda mientras se dibuja el cuerpo
    Text      hud;

    PlayScene() : clock(0), dying(0), dead(false), won(false), hud(color_white, 1) {}

    void enter();
    void update();
    void draw();
};

class OverScene : public Scene {
public:
    int  score;
    bool won;
    bool record;
    Text big;
    Text small;

    OverScene(int finalScore, bool didWin)
        : score(finalScore), won(didWin), record(false), big(color_red, 4), small(color_white, 1) {}

    void enter() { record = highScore.submit(score); }
    void update();
    void draw();
};
```

`PlayScene` posee un `Board`, así que una partida nueva es una `PlayScene` nueva (`game->change(new PlayScene())`): el tablero entero se reserva, se construye, se juega y lo borra `Game` cuando llega la siguiente escena. No hay ningún `reset()` en el que olvidarse de un campo. La escena de partida:

```cpp
// ---------------------------------------------------------------- partida

void PlayScene::enter() {
    board.start(game->random);
    brush = Sprite(sheet, RegBody);
    clock.start(board.stepFrames());
}

void PlayScene::update() {
    Gamepad &pad = game->pad1;
    if (dead) {
        dying.tick();
        if (dying.done()) game->change(new OverScene(board.score, won));
        return;
    }
    if (pad.pressed(BtnRight)) board.snake.steer(DirRight);
    if (pad.pressed(BtnDown))  board.snake.steer(DirDown);
    if (pad.pressed(BtnLeft))  board.snake.steer(DirLeft);
    if (pad.pressed(BtnUp))    board.snake.steer(DirUp);

    clock.tick();
    if (!clock.done()) return;
    clock.start(board.stepFrames());

    int result = board.step(game->random);
    if (result == StepDied || result == StepWon) {
        dead = true;
        won = (result == StepWon);
        dying.start(60);
    }
}

void PlayScene::draw() {
    brush.region = RegFood;
    brush.pos = board.grid.center(board.food);
    brush.draw();

    int last = board.snake.length() - 1;
    for (int i = 0; i < last; i++) {
        brush.region = RegBody;
        brush.pos = board.grid.center(board.snake.at(i));
        brush.draw();
    }
    brush.region = dead && !won ? RegDead : RegHead + board.snake.heading();
    brush.pos = board.grid.center(board.snake.head());
    brush.draw();

    hud.draw(8, 0, "SCORE");
    hud.number(8 + 6 * 10, 0, board.score);
    hud.draw(520, 0, "BEST");
    hud.number(520 + 5 * 10, 0, highScore.best);
}
```

* La **serpiente muerta se queda en pantalla** un segundo: `dead` y un segundo `Countdown`, `dying`, convierten la escena en su propia pequeña máquina de estados, y la cabeza se dibuja con el tile de los ojos en cruz. Es más barato que una cuarta escena que tendría que copiar el tablero.
* **Un solo `Sprite`, `brush`**, se mueve de celda en celda y se vuelve a dibujar. Un `Sprite` es un tipo valor de unas diez palabras; cambiar su `region` y su `pos` y llamar a `draw()` es todo lo que necesita un dibujo, así que no hay un array de 544 sprites. `Sprite::draw()` elige la orden de dibujo más barata de la GPU, aquí una normal ([10. Gráficos](10-graphics.es.md#el-presupuesto-de-píxeles)).
* **La entrada se lee en cada fotograma**, pero la serpiente se mueve al ritmo del reloj: la cola de giros es lo que conecta las dos frecuencias.

Y las otras dos escenas y `main`:

```cpp
// ---------------------------------------------------------------- título

void TitleScene::update() {
    if (game->pad1.pressed(BtnStart)) {
        game->random.seed(game->frame + 1);      // cuánto esperaste en el título: una semilla
        game->change(new PlayScene());
    }
}

void TitleScene::draw() {
    big.drawCentered(80, "SNAKE");
    labelledNumber(small, 190, "BEST", highScore.best);
    if ((game->frame / 30) % 2 == 0) small.drawCentered(280, "PRESS START");
}
```

```cpp
// ---------------------------------------------------------------- fin de partida

void OverScene::update() {
    if (game->pad1.pressed(BtnStart)) game->change(new PlayScene());
    if (game->pad1.pressed(BtnB))     game->change(new TitleScene());
}

void OverScene::draw() {
    big.drawCentered(70, won ? "YOU WIN" : "GAME OVER");
    labelledNumber(small, 170, "SCORE", score);
    if (record) small.drawCentered(210, "NEW BEST!");
    else labelledNumber(small, 210, "BEST", highScore.best);
    small.drawCentered(290, "START: AGAIN    B: TITLE");
}

// ---------------------------------------------------------------- main

// Siete tiles de 20 x 20 en fila, una región cada uno, con el anclaje en el centro del tile.  El
// define_region() del SDK recibe el anclaje en coordenadas de la TEXTURA, así que es x + 10, no 10.
void defineRegions() {
    select_texture(Sheet);
    for (int i = 0; i < 7; i++) {
        select_region(i);
        define_region(i * CellPx, 0, i * CellPx + CellPx - 1, CellPx - 1,
                      i * CellPx + CellPx / 2, CellPx / 2);
    }
}

void main() {
    defineRegions();
    highScore.load();
    Game game;
    game.run(new TitleScene());
}
```

[`steps/step5.cpp`](examples/snake/steps/step5.cpp) es este juego con un `HighScore` provisional que solo recuerda la mejor puntuación hasta que se apaga la consola.

**Ahora deberías ver** la pantalla de título, una partida, una pantalla de fin de partida con la puntuación, y START para otra partida. La mejor puntuación se conserva mientras la consola esté encendida.

## Paso 6: una puntuación máxima en la tarjeta de memoria

La tarjeta de memoria de Vircon32 es un almacenamiento persistente aparte: lo que escribe un juego sobrevive a un apagado, y la tarjeta se puede llevar de una consola a otra. La tarjeta es *memoria*: cuando hay una insertada, sus 262.144 palabras aparecen en la dirección `0x30000000` y se leen y escriben como la RAM; la consola las guarda al final de cada fotograma ([asmref](../asmref.es.md#memcard)). Importan tres cosas:

* **Comprueba primero que hay una tarjeta conectada.** Sin tarjeta insertada, la página de memoria no existe, y leerla o escribirla es un error de CPU, no un cero. El `card_is_connected()` del SDK es la comprobación.
* **La tarjeta la comparten todos los juegos.** Por convención de la biblioteca oficial, las primeras 20 palabras de la tarjeta son una **firma** que dice qué juego es su dueño; todo ceros significa una tarjeta vacía. Un juego comprueba la firma antes de fiarse de los datos, y no debe sobrescribir los de otro juego.
* **Palabras, no bytes.** Una puntuación es una palabra.

El [`<v32/memcard.hpp>`](https://github.com/wedge1020/v32cxx) de v32cxx envuelve esto como `v32::MemoryCard`: un pequeño objeto que guarda un puntero a *tu* firma (20 ints) con `is_ours()`, `is_blank()`, `claim()`, `load()` y `save()`. `claim()` escribe la firma solo cuando la tarjeta está vacía o ya es nuestra, así que la tarjeta de otro juego se rechaza; `load()` y `save()` cuentan en palabras a partir de la firma, así que un desplazamiento erróneo no puede dañarla. Cada llamada vuelve a comprobar que hay una tarjeta conectada, porque se puede sacar en cualquier momento. Nuestra clase encima de ella, [`highscore.hpp`](examples/snake/highscore.hpp):

```cpp
#pragma once
// highscore.hpp: HighScore, la mejor puntuación, guardada en la tarjeta de memoria entre sesiones.
//
// Disposición en la tarjeta, en palabras, contadas desde el final de la firma de 20 palabras de la tarjeta:
//     0  número mágico (dice "un registro de Snake, formato 1")
//     1  la mejor puntuación
//     2  best XOR magic (una suma de comprobación: un registro dañado no la supera y se ignora)
// La firma es lo que marca la tarjeta como nuestra.  Una tarjeta con la firma de otro juego
// nunca se toca; una tarjeta vacía se reclama (se escribe nuestra firma) en el primer guardado.

#include <v32/memcard.hpp>

enum RecordLayout { RecordMagic = 0x534E4B31, RecordWords = 3 };   // "SNK1"

int snakeSignature[20] = "V32CXX SNAKE";        // el texto, y después ceros hasta 20 palabras

class HighScore {
public:
    int best;                  // la mejor puntuación conocida: 0 hasta que se carga o se supera un récord

    HighScore() : best(0) {}

    // Lee el registro, si hay una tarjeta, es nuestra y el registro está intacto.
    // Devuelve true cuando se encontró un registro.
    bool load() {
        v32::MemoryCard card(snakeSignature);
        int record[RecordWords];
        if (!card.load(record, 0, RecordWords)) return false;       // no hay tarjeta, o no es nuestra
        if (record[0] != RecordMagic) return false;
        if (record[2] != (record[1] ^ RecordMagic)) return false;   // dañado
        best = record[1];
        return true;
    }

    // Ofrece la puntuación de una partida terminada.  Un nuevo récord se recuerda y se guarda; devuelve true en ese caso.
    bool submit(int score) {
        if (score <= best) return false;
        best = score;
        save();
        return true;
    }

private:
    void save() {
        v32::MemoryCard card(snakeSignature);
        if (!card.claim()) return;            // no hay tarjeta, o es de otro juego: déjala en paz
        int record[RecordWords];
        record[0] = RecordMagic;
        record[1] = best;
        record[2] = best ^ RecordMagic;
        card.save(record, 0, RecordWords);
    }
};
```

* **La firma** es el texto `V32CXX SNAKE` rellenado con ceros hasta 20 palabras (`int snakeSignature[20] = "V32CXX SNAKE";`: cada carácter es una palabra).
* **El registro** son tres palabras: un número mágico que da nombre al formato (`SNK1`, por si una versión posterior del juego cambia la disposición), la puntuación, y la puntuación XOR el número mágico, una suma de comprobación. Un registro que no supera alguna de las dos pruebas se ignora, así que una tarjeta escrita a medias o editada a mano da una mejor puntuación de 0 en lugar de basura.
* **`load()`** se llama una vez desde `main`, para que la pantalla de título muestre el récord; **`submit()`** se llama desde `OverScene::enter()` con cada puntuación final y solo guarda un nuevo récord, así que la tarjeta se escribe como mucho una vez por partida.
* **Sin tarjeta**, o con **una ajena**, `load()` y `save()` no hacen nada sin decir nada, y el juego guarda la mejor puntuación en RAM durante la sesión.

> [!NOTE]
> Un `MemoryCard` se construye donde se usa (una local en `load()` y `save()`), y solo guarda un puntero al array global de la firma. Cuesta una palabra y ninguna preparación, y no puede quedarse desfasado cuando se cambia la tarjeta.

### Probar la tarjeta

`v32sim -M` carga un archivo de tarjeta, escribe en él los cambios y necesita que el archivo exista: un archivo de tarjeta son los 8 caracteres `V32-MEMC` seguidos de 1.048.576 bytes (262.144 palabras) de datos. Crea uno vacío y juega una partida con entrada guionizada que come una manzana y luego choca contra la pared (la comida se coloca a partir de una semilla fija, así que la ejecución es repetible):

```sh
$ python3 -c "open('card.bin','wb').write(b'V32-MEMC' + bytes(1048576))"
$ v32sim -B $BIOS --fast -q -r -x --max-frames=900 --screenshot-at=540 \
         --screenshot-file=over-%d.png -M card.bin \
         --input='Start@60-62,Up@70-71,Right@147-148' bin/snake.v32 </dev/null
[screenshot] frame 540: wrote over-540.png
```

![La pantalla de fin de partida tras la primera partida: puntuación 10, un nuevo récord](images/snake-over.png)

Mira dentro del archivo de tarjeta (las palabras 0 a 19 son la firma, y después viene nuestro registro de tres palabras):

```sh
$ python3 -c "
import struct
d = open('card.bin','rb').read()[8:]
w = struct.unpack('<%di' % (len(d)//4), d)[:23]
print(bytes(x for x in w[:20] if x).decode(), w[20:], hex(w[20]))"
V32CXX SNAKE (1397639985, 10, 1397639995) 0x534e4b31
```

La firma, el número mágico `0x534e4b31` (`SNK1`), la puntuación 10 y su suma de comprobación. Ahora una **segunda ejecución**, un proceso nuevo de v32sim con el mismo archivo de tarjeta y sin más entrada que el reloj:

```sh
$ v32sim -B $BIOS --fast -q -r -x --max-frames=400 --screenshot-at=10 \
         --screenshot-file=title-%d.png -M card.bin bin/snake.v32 </dev/null
[screenshot] frame 10: wrote title-10.png
```

![La pantalla de título de la segunda ejecución: BEST 10, leído de la tarjeta](images/snake-title.png)

El título muestra `BEST 10`, escrito por el primer proceso y leído por el segundo. Y la protección: una tarjeta que lleva la firma de otro juego (`OTHER GAME`, con un registro propio) queda idéntica byte a byte tras la misma partida, porque `claim()` la rechazó:

```sh
$ cmp foreign.bin foreign-after.bin && echo foreign card untouched
foreign card untouched
```

**Ahora deberías ver** una mejor puntuación que sobrevive a reiniciar el emulador, y una tarjeta de otro juego que se deja en paz.

## Compílalo y pruébalo

El juego terminado, en `examples/snake/`:

```sh
$ v32c++ -o obj/snake.c snake.cpp && ./Make.sh
...
BUILD SUCCESSFUL
$ ls bin
snake.v32  snakeOpt.v32
```

La compilación está limpia (sin avisos de v32c++ ni de `compile`), y la estructura de archivos es la habitual: se conservan los fuentes y `assets/`, y `bin/` y `obj/` se limpian con `rm -rf bin obj`.

Lo que se probó, todo en v32sim:

* **Todos los pasos** compilan y se ejecutan, cada uno visto en una captura (la hoja, la serpiente que avanza, la serpiente que gira, el tablero con su manzana, las escenas); comer y crecer se comprobaron en el juego completo.
* **Movimiento y crecimiento** con entrada guionizada: seis filas hacia arriba, a la derecha por la fila superior hasta la manzana, comer, crecer de cuatro celdas a cinco, puntuación 10, y luego la pared: fin de partida tras la pausa de un segundo.
* **La tarjeta**: la ejecución en dos procesos de arriba, con una tarjeta vacía y con una ajena; la ejecución **sin `-M`** (sin tarjeta conectada) se juega con normalidad.
* **Coste**, con `--frame-stats` sobre 700 fotogramas con una partida en curso: media de CPU del 0,69 % del presupuesto del fotograma, con un máximo del 6,85 % en el fotograma que construye la `PlayScene` (544 celdas construidas); media de GPU del 5,5 %, 22 dibujos como mucho.

## Ideas para ampliarlo

* **Sonido.** Un pitido al comer y un tono grave al morir: `Sound` de la biblioteca ([12. Sonido](12-sound.es.md#una-clase-de-sonido)); `Board::step()` ya le dice a la escena lo que ha pasado.
* **Una clase `Direction`** en lugar del enum `Dir` y el `% 4`: `opposite()`, `turnLeft()`, `turnRight()`; un ejercicio para ver cuánto cuesta una clase pequeña frente a un enum (cada llamada es una llamada de verdad).
* **Pausa.** Una `PauseScene` que *no* sea propiedad de `Game` (`game->change(pause, false)`) y devuelva el control a la `PlayScene`, que entonces tampoco debe ser propiedad de `Game`: el indicador `owned` de la biblioteca existe para esto.
* **Obstáculos.** Marca unas cuantas celdas en la `Grid` al empezar una partida: `placeFood()` y la prueba de colisión ya las respetan. (`freeCount()` también acierta, porque `mark()` cuenta cada celda que marca.)
* **Modo con vuelta al otro lado.** En `Board::step()`, sustituye la prueba de las paredes por `n.x = (n.x + GridW) % GridW` y lo mismo para `y`.
* **Dos serpientes**, con un segundo `Board` que no comparta nada: una buena prueba de si las clases son realmente independientes.
* **Varios récords.** Una tabla de cinco puntuaciones en el registro de la tarjeta, con el número mágico y la suma de comprobación cubriéndola entera.

---

← [13. Tutorial: Pong](13-tutorial-pong.es.md) · [Índice](README.es.md) · [15. Tutorial: un scroller](15-tutorial-scroller.es.md) →
