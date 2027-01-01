[English](13-tutorial-pong.md) | **Español** | [Français](13-tutorial-pong.fr.md)

# 13. Tutorial: Pong

Pong es el juego completo más pequeño, y eso lo convierte en el sitio adecuado para ver lo que te aporta el diseño orientado a objetos en una
Vircon32. Este capítulo lo construye tal como C++ con v32cxx te invita a construirlo: una `Court`, una `Ball` y una familia de
`Paddle` que son *jugadores* (una `HumanPaddle` dirigida por un mando, una `ComputerPaddle` dirigida por un poco de
razonamiento), tres `Scene` (título, partido, fin de partida) que el `Game` de la biblioteca de juego ejecuta de una en una, tipos valor para
posiciones y rectángulos, y tres efectos de sonido. No es una adaptación de la versión en [Lua](../v32lua/10-tutorial-pong.es.md) ni de la de
[ensamblador](../v32as/11-tutorial-pong.es.md); es el Pong que sale de forma natural cuando el lenguaje te da clases.

Verás, en uso: clases con constructores y listas de inicialización de miembros, tipos valor pasados por referencia, una pequeña
jerarquía de clases con una función virtual pura y en qué se convierte en el C generado, `new` y `delete` ligados a la vida de
una escena (RAII), escenas como estados de un juego, el rival controlado por el ordenador como una clase, y efectos de sonido como objetos de
ámbito de archivo. Necesitas el [capítulo 3](03-hello-world.es.md) (compilar), el [capítulo 6](06-classes-and-objects.es.md) (clases) y el
[capítulo 7](07-inheritance-and-virtual.es.md) (`virtual`); la biblioteca de juego que usa el código se describe en los
[capítulos 9 a 12](09-game-loop-and-scenes.es.md) y en [`examples/lib/README.md`](examples/lib/README.es.md), y cada
pieza se recuerda allí donde se usa. El juego terminado es [`examples/pong/pong.cpp`](examples/pong/pong.cpp) con
[`court.hpp`](examples/pong/court.hpp) y [`paddle.hpp`](examples/pong/paddle.hpp); cada paso es un programa completo
en [`examples/pong/steps/`](examples/pong/steps/).

> [!NOTE]
> Todo lo que sigue se construyó con v32cxx `20270101-release`, se compiló con el `compile`
> oficial, se empaquetó con el `packrom` oficial y se ejecutó en v32sim con entrada guionizada en los dos mandos. Las
> capturas, las cuentas de ciclos y las trazas de sonido salen de esas ejecuciones.

## Contenido

- [Cómo leer este capítulo](#cómo-leer-este-capítulo)
- [El diseño](#el-diseño)
- [Paso 1: una pista](#paso-1-una-pista)
- [Paso 2: palas y dos mandos](#paso-2-palas-y-dos-mandos)
- [Paso 3: una pelota que rebota en las paredes](#paso-3-una-pelota-que-rebota-en-las-paredes)
- [Paso 4: colisiones con las palas, ángulos y aceleración](#paso-4-colisiones-con-las-palas-ángulos-y-aceleración)
- [Paso 5: estados, puntuación y tres escenas](#paso-5-estados-puntuación-y-tres-escenas)
- [Paso 6: los jugadores como jerarquía de clases](#paso-6-los-jugadores-como-jerarquía-de-clases)
- [Paso 7: efectos de sonido](#paso-7-efectos-de-sonido)
- [El juego terminado](#el-juego-terminado)
- [Lo que cuesta](#lo-que-cuesta)
- [Compílalo y ejecútalo](#compílalo-y-ejecútalo)
- [Ideas para ampliarlo](#ideas-para-ampliarlo)

## Cómo leer este capítulo

Cada paso muestra el código *nuevo o modificado*, recortado directamente del archivo del paso (`steps/stepN.cpp`), así que todo listado es
código que se ha compilado. Los archivos son acumulativos: `step4.cpp` es `step3.cpp` más lo que muestra el paso 4. Para compilar y ejecutar un
paso:

```sh
$ cd v32cxx/examples/pong/steps
$ v32c++ -o obj/step1.c step1.cpp
$ ./Make.sh
$ v32sim -B StandardBios.v32 bin/step1.v32
```

`v32c++` escribe `obj/step1.c` y, junto al código fuente, `Make.sh` y `Make.bat`; ejecutar `Make.sh` compila, ensambla,
convierte los recursos y empaqueta `bin/step1.v32` (y `bin/step1Opt.v32` cuando `v32opt` está instalado): consulta el
[capítulo 4](04-the-build-pipeline.es.md#scripts-de-compilación-generados). Para limpiar, `rm -rf bin obj`.
La biblioteca no necesita ningún indicador: un método que no toca ningún miembro, como un `virtual void enter() {}` vacío, solía provocar un
aviso de `this` sin usar en el compilador de C, y desde v32cxx `20261204-dev` eso se silencia solo. A partir del paso 6 las palas tienen
funciones `steer(const Ball &ball)` que no leen `ball` (la pala humana se dirige con el mando), y el compilador avisa
de ese parámetro; esas compilaciones añaden `--silence-unused-args`.

## El diseño

```mermaid
classDiagram
    class Scene {
        <<abstract>>
        update()
        draw()
        enter()
        leave()
    }
    class TitleScene
    class PlayScene
    class GameOverScene
    class Paddle {
        <<abstract>>
        steer(ball)
        update()
        bounce(ball)
    }
    class HumanPaddle
    class ComputerPaddle
    class Court
    class Ball
    Scene <|-- TitleScene
    Scene <|-- PlayScene
    Scene <|-- GameOverScene
    Paddle <|-- HumanPaddle
    Paddle <|-- ComputerPaddle
    PlayScene *-- Court
    PlayScene *-- Ball
    PlayScene o-- Paddle : dos, poseídas con new/delete
```

Las piezas, y por qué cada una tiene la forma que tiene:

| Pieza | Tipo | Por qué |
|---|---|---|
| `Vec2`, `Rect` (biblioteca) | tipos valor | una posición, una velocidad y un rectángulo son *valores*: se copian, se suman, se devuelven. Sin montón, sin destructor, sin más coste que sus palabras |
| `Court` | clase normal | posee la geometría (dónde están las paredes) y la dibuja; nada más en el juego escribe a fuego la posición de una pared |
| `Ball` | clase normal, miembros por valor | una posición, una velocidad y una rapidez; se mueve sola y rebota en las paredes; las *palas* deciden cómo rebota en ellas |
| `Paddle` | clase base abstracta | todo lo que hace una pala excepto decidir hacia dónde ir: moverse, limitarse, devolver una pelota, dibujarse |
| `HumanPaddle`, `ComputerPaddle` | clases derivadas | cada una sobrescribe la única función virtual, `steer()`: la cruceta, o unas pocas líneas de inteligencia artificial |
| `TitleScene`, `PlayScene`, `GameOverScene` | `Scene` | los estados del juego. Una escena se crea al entrar en ella y se borra al salir, así que sus objetos viven exactamente lo que se necesitan |
| `Sound` (biblioteca) | tipo valor | un id y un volumen; los tres efectos son objetos de ámbito de archivo |

La única decisión de diseño que merece la pena dejar clara desde el principio: **el juego nunca pregunta qué tipo de pala tiene.** `PlayScene` guarda
dos `Paddle *` y llama a `update`, `bounce` y `draw` sobre ellas. El Pong de un jugador y el de dos jugadores se diferencian en una sola línea
(`new ComputerPaddle` en lugar de `new HumanPaddle`), y un tercer tipo de jugador (una demo grabada, un jugador por red)
añadiría una clase y no cambiaría nada más.

## Paso 1: una pista

El primer programa no tiene mecánica de juego: un `Game` (del `scene.hpp` de la biblioteca) ejecuta una `Scene` que dibuja las paredes y
la red. Todo lo que hay en pantalla es un rectángulo, dibujado con `fillRect` (la biblioteca lo dibuja estirando la región del
píxel blanco de la BIOS; consulta el [capítulo 10](10-graphics.es.md#dibujar)).

```cpp
// El tamaño de todo, en píxeles. Los enums de ámbito de archivo son las constantes enteras de v32cxx.
enum Layout {
    ScreenW = 640,
    ScreenH = 360,
    WallH   = 8,        // el grosor de las paredes superior e inferior
    NetW    = 4,
    NetStep = 24        // un trazo de la red más el hueco que lo sigue
};

// El campo de juego: conoce su propia geometría y cómo dibujarse.
class Court {
public:
    int top() const    { return WallH; }               // la y en la que rebota la pelota
    int bottom() const { return ScreenH - WallH; }

    void draw() const {
        fillRect(0.0, 0.0, ScreenW, WallH, color_white);
        fillRect(0.0, ScreenH - WallH, ScreenW, WallH, color_white);
        for (int y = WallH + 4; y < ScreenH - WallH; y += NetStep)
            fillRect((ScreenW - NetW) / 2, y, NetW, NetStep / 2, color_gray);
    }
};

class PlayScene : public Scene {
public:
    Court court;

    void update() {}
    void draw() { court.draw(); }
};

void main() {
    Game game;
    game.run(new PlayScene());
}
```

Tres cosas en las que fijarse. Las **constantes** son un `enum` de ámbito de archivo para los enteros y `const float` para los floats, porque
v32cxx no tiene miembros de clase `static`, ni `constexpr`, ni enums de ámbito de clase
([capítulo 5](05-cpp-on-vircon32.es.md#lo-que-no-hay)): `Layout` no es un tipo que vayas a usar, solo un sitio para dar nombre a
números. **`Court` es una clase sin datos**: existe para poseer el conocimiento de dónde están las paredes (`top()`,
`bottom()`) y para dibujarlas, de modo que la pelota y las palas le pregunten a la pista en lugar de repetir `8` y `352`.
Y **`Game::run` nunca retorna**: es el bucle de fotogramas del [capítulo 9](09-game-loop-and-scenes.es.md#el-modelo-de-fotograma),
así que `main` termina con él. La escena se creó con `new` y a partir de ahí `Game` es su dueño (borra una escena cuando
cambia a otra).

## Paso 2: palas y dos mandos

Una pala es un `Rect` más la regla de que no puede salirse de la pista. Su primera versión se mueve según el `dy` que se le
dé:

```cpp
// Una pala: un rectángulo que se mueve arriba y abajo dentro de la pista.
class Paddle {
public:
    Rect box;

    Paddle(float x = 0.0) : box(x, (ScreenH - PaddleH) / 2, PaddleW, PaddleH) {}

    // Se mueve dy píxeles y se queda entre las paredes.
    void moveBy(float dy, const Court &court) {
        box.y += dy;
        if (box.y < court.top()) box.y = court.top();
        if (box.bottom() > court.bottom()) box.y = court.bottom() - PaddleH;
    }

    void draw() const { fillBox(box, color_white); }
};

class PlayScene : public Scene {
public:
    Court court;
    Paddle left;
    Paddle right;

    PlayScene() : left(PaddleMargin), right(ScreenW - PaddleMargin - PaddleW) {}

    void update() {
        left.moveBy(game->pad1.dy() * PaddleSpeed, court);
        right.moveBy(game->pad2.dy() * PaddleSpeed, court);
    }

    void draw() {
        court.draw();
        left.draw();
        right.draw();
    }
};
```

`Paddle(float x = 0.0)` construye su rectángulo en la lista de inicialización de miembros: `box(x, ..., PaddleW, PaddleH)` llama
al constructor de `Rect` en el sitio, sin ninguna asignación posterior. `PlayScene` guarda dos `Paddle` *por valor*, como miembros:
no hay montón, ni puntero, ni nada que liberar; se construyen con la escena y se destruyen con ella.

`game->pad1.dy()` es el `Gamepad` de la biblioteca: `-1`, `0` o `+1` a partir de la cruceta, leído una vez por fotograma por `Game` antes
de que se llame a `update()` ([capítulo 11](11-input.es.md#una-clase-de-mando)). Multiplicar por `PaddleSpeed` (un `int` por un
`float`: v32cxx lo convierte) da los píxeles de este fotograma.

> [!NOTE]
> El segundo mando es `game->pad2`, el puerto 1. El script de entrada de v32sim lo controla con `--input2`, y así es como
> se probaron todas las afirmaciones sobre dos jugadores de este capítulo.

## Paso 3: una pelota que rebota en las paredes

La pelota es la estrella de los tipos valor del juego:

```cpp
// La pelota: un cuadrado con una posición, una velocidad y una rapidez. Las posiciones son floats, así que una
// pelota que se mueve 4,3 píxeles por fotograma lo hace de verdad, y solo draw() redondea a la pantalla.
class Ball {
public:
    Vec2 pos;       // la esquina superior izquierda
    Vec2 vel;       // píxeles por fotograma
    float speed;    // la longitud de vel, guardada para que un rebote pueda reconstruir vel a partir de un ángulo

    Ball() : speed(BallStartSpeed) { center(); }

    void center() {
        pos = Vec2((ScreenW - BallSize) / 2, (ScreenH - BallSize) / 2);
        vel = Vec2(0.0, 0.0);
    }

    // Pone la pelota en marcha hacia la derecha (dir = 1) o hacia la izquierda (dir = -1), a angle radianes de la horizontal.
    void serve(int dir, float angle) {
        speed = BallStartSpeed;
        vel = Vec2(cos(angle) * dir, sin(angle)) * speed;
    }

    Rect bounds() const { return Rect(pos.x, pos.y, BallSize, BallSize); }

    // Avanza un fotograma y rebota en las paredes superior e inferior. Verdadero si rebotó.
    bool move(const Court &court) {
        pos += vel;
        if (pos.y < court.top()) {
            pos.y = court.top();
            vel.y = -vel.y;
            return true;
        }
        if (pos.y + BallSize > court.bottom()) {
            pos.y = court.bottom() - BallSize;
            vel.y = -vel.y;
            return true;
        }
        return false;
    }

    void draw() const { fillBox(bounds(), color_white); }
};
```

`Vec2 pos` y `Vec2 vel` son miembros que son *objetos*; `pos += vel` es `Vec2::operator+=`, una línea en lugar de dos
sentencias sobre `x` e `y`. Son floats: una pelota a 4,4 píxeles por fotograma se mueve de verdad 4,4, y el redondeo a la
pantalla solo ocurre cuando se dibuja el rectángulo. `vel = Vec2(cos(angle) * dir, sin(angle)) * speed` construye un
`Vec2` temporal, lo escala con `operator*` y lo asigna: C generado que verás en
[Lo que cuesta](#lo-que-cuesta).

`move()` devuelve un `bool`, `true` cuando la pelota rebotó. La pelota no reproduce sonidos (no sabe nada de
sonido); *informa*, y quien la llama decide qué significa eso. Esto da su fruto en el paso 7 sin ningún cambio en `Ball`.

`PlayScene` recibe una pelota y, de momento, vuelve a sacar cuando la pelota sale de la pantalla:

```cpp
class PlayScene : public Scene {
public:
    Court court;
    Paddle left;
    Paddle right;
    Ball ball;

    PlayScene() : left(PaddleMargin), right(ScreenW - PaddleMargin - PaddleW) {}

    void enter() { ball.serve(1, game->random.unit() - 0.5); }

    void update() {
        left.moveBy(game->pad1.dy() * PaddleSpeed, court);
        right.moveBy(game->pad2.dy() * PaddleSpeed, court);

        ball.move(court);
        if (ball.pos.x < -BallSize || ball.pos.x > ScreenW) {   // fuera de la pantalla: sacar de nuevo
            ball.center();
            ball.serve(1, game->random.unit() - 0.5);
        }
    }

    void draw() {
        court.draw();
        left.draw();
        right.draw();
        ball.draw();
    }
};
```

## Paso 4: colisiones con las palas, ángulos y aceleración

Dos reglas hacen que Pong se sienta como Pong: el **ángulo** de la devolución depende de *dónde* golpea la pelota en la pala, y la
pelota va **más rápido** con cada golpe. Ambas pertenecen a `Paddle`, porque la pala es quien conoce su propia geometría. Las nuevas
constantes y el nuevo método:

```cpp
const float BallStartSpeed = 4.0;
const float BallSpeedUp = 0.4;        // se suma a la rapidez en cada golpe de pala
const float BallMaxSpeed = 11.0;      // debe quedar por debajo de PaddleW + BallSize, para que no pueda atravesarla
const float MaxBounceAngle = 0.9;     // radianes (unos 52 grados) para un golpe en el mismo borde
```

```cpp
    // Si la pelota toca esta pala (y está llegando, no alejándose), la devuelve y
    // retorna true. El punto de impacto decide el ángulo: el centro la devuelve plana, los bordes inclinada.
    bool bounce(Ball &ball) const {
        if (ball.vel.x * facing >= 0.0) return false;            // se aleja de esta pala
        Rect b = ball.bounds();
        if (!box.overlaps(b)) return false;

        float offset = (b.center().y - box.center().y) / (PaddleH / 2);   // -1 (arriba) .. +1 (abajo)
        if (offset > 1.0) offset = 1.0;
        if (offset < -1.0) offset = -1.0;

        ball.speed += BallSpeedUp;
        if (ball.speed > BallMaxSpeed) ball.speed = BallMaxSpeed;
        float angle = offset * MaxBounceAngle;
        ball.vel = Vec2(cos(angle) * facing, sin(angle)) * ball.speed;

        // Pon la pelota justo fuera de la pala para que el siguiente fotograma no pueda volver a golpearla.
        if (facing > 0) ball.pos.x = box.right();
        else ball.pos.x = box.x - BallSize;
        return true;
    }
```

Cómo razona `bounce()`, en orden:

1. **¿Está llegando la pelota?** `ball.vel.x * facing >= 0` es verdadero para una pelota que se *aleja* de esta pala (`facing` es
   `+1` para la pala izquierda, cuya pelota sale hacia la derecha, y `-1` para la derecha). Sin esta prueba, una pelota que siguiera
   solapándose con la pala en el siguiente fotograma se "golpearía" otra vez y podría quedar atrapada dentro.
2. **¿Está tocando?** `box.overlaps(b)` es la prueba de `Rect`; `ball.bounds()` devuelve un `Rect` *por valor*, que v32c++
   convierte en un parámetro puntero oculto ([capítulo 5](05-cpp-on-vircon32.es.md#referencias)).
3. **¿Dónde?** `offset` vale `-1` en el borde superior de la pala, `0` en el centro y `+1` en el inferior, y el ángulo de
   salida es `offset * MaxBounceAngle`. Un golpe en el centro vuelve plano, uno en el borde vuelve a unos 52 grados.
4. **¿A qué velocidad?** `speed` crece en `BallSpeedUp` y se detiene en `BallMaxSpeed`. El tope no es solo cuestión de gusto: la pelota no debe
   poder cruzar una pala en un solo fotograma (`PaddleW + BallSize` son 24 píxeles, el tope es 11 por fotograma), o pasaría
   por encima de ella (el "efecto túnel").
5. **Empújala fuera.** La pelota se coloca justo fuera de la pala, para que la prueba de solapamiento del siguiente fotograma no pueda tener éxito.

`cos` y `sin` son las funciones de `math.h` del SDK (`sin` por hardware; `cos` es `sin(x + pi/2)`), y reciben radianes.

`PlayScene::update` llama ahora a `left.bounce(ball); right.bounce(ball);` después de `ball.move(court)`. En el paso 4 las palas
son valores `Paddle` con un `facing`, construidas como `left(PaddleMargin, 1)` y `right(ScreenW - PaddleMargin - PaddleW, -1)`.

## Paso 5: estados, puntuación y tres escenas

Ahora, el juego alrededor de la pelota: una puntuación, una pausa antes de cada saque, un ganador, una pantalla de título y una de fin de partida.

Las pantallas del juego son **escenas**: `TitleScene`, `PlayScene` y `GameOverScene` derivan todas de la `Scene` de la
biblioteca, y `game->change(new OtherScene())` cambia al principio del siguiente fotograma (borrando la escena que se estaba
ejecutando). Esto sustituye la "variable de estado más un gran `switch`" de las versiones en ensamblador y en Lua por algo que el
compilador comprueba: cada pantalla es una clase con sus propios datos (la escena de fin de partida lleva el marcador final; la de título no tiene
ninguno) y sus propios `update()` y `draw()`.

Dentro de un partido sigue habiendo tres pequeños estados, porque son *fases de una misma escena* que comparten todos sus datos, y
una escena por fase solo serviría para mover los datos de un lado a otro:

```cpp
// Las tres cosas por las que pasa un punto.
enum PlayState { Serving, Rally, Scored };

class TitleScene : public Scene {
public:
    Text big;
    Text small;

    TitleScene() : big(color_yellow, 8), small(color_white, 2) {}
    void update();
    void draw();
};

// Un partido, desde el primer saque hasta el último punto.
class PlayScene : public Scene {
public:
    Court court;
    Paddle left;
    Paddle right;
    Ball ball;
    int scoreLeft;
    int scoreRight;
    PlayState state;
    Countdown wait;         // cuánto le queda al estado actual
    int serveDir;           // +1: el siguiente saque va hacia la derecha
    Text digits;

    PlayScene()
        : left(PaddleMargin, 1), right(ScreenW - PaddleMargin - PaddleW, -1),
          scoreLeft(0), scoreRight(0), state(Serving), serveDir(1), digits(color_gray, 4) {}

    void enter() { startServe(); }
    void update();
    void draw();

    void startServe() {
        ball.center();
        state = Serving;
        wait.start(ServeDelay);
    }

    // La pelota ha salido de la pantalla: el otro lado puntúa.
    void point(bool leftScored) {
        if (leftScored) { scoreLeft++; serveDir = -1; }     // quien perdió el punto recibe
        else            { scoreRight++; serveDir = 1; }
        ball.vel = Vec2(0.0, 0.0);
        state = Scored;
        wait.start(ScoreDelay);
    }

    bool finished() const { return scoreLeft >= WinScore || scoreRight >= WinScore; }
};

class GameOverScene : public Scene {
public:
    int scoreLeft;
    int scoreRight;
    Text big;
    Text small;

    GameOverScene(int l, int r) : scoreLeft(l), scoreRight(r), big(color_yellow, 4), small(color_white, 2) {}
    void update();
    void draw();
};
```

Dos detalles. `point()` fija `serveDir` de modo que **el jugador que perdió el punto reciba el siguiente saque**, y pone a cero
la velocidad de la pelota (la pelota no se dibuja en el estado `Scored`, como muestra `draw()`). `finished()` es donde vive la
regla de "el primero en llegar a 7", escrita una sola vez. Y las escenas se refieren unas a otras (`TitleScene` crea una `PlayScene`, que
crea una `GameOverScene`, que crea una `TitleScene`), así que primero se declaran las clases y sus métodos se definen
después, fuera de la clase, cuando ya existen todos los nombres: el patrón que usa la demo de la biblioteca.

El `update` del partido es la máquina de estados en unas veinte líneas:

```cpp
void PlayScene::update() {
    left.moveBy(game->pad1.dy() * PaddleSpeed, court);
    right.moveBy(game->pad2.dy() * PaddleSpeed, court);

    if (state == Serving) {
        wait.tick();
        if (wait.done()) {
            ball.serve(serveDir, (game->random.unit() - 0.5) * 0.8);
            state = Rally;
        }
    } else if (state == Rally) {
        ball.move(court);
        left.bounce(ball);
        right.bounce(ball);
        if (ball.pos.x + BallSize < 0.0) point(false);
        else if (ball.pos.x > ScreenW) point(true);
    } else {
        wait.tick();
        if (wait.done()) {
            if (finished()) game->change(new GameOverScene(scoreLeft, scoreRight));
            else startServe();
        }
    }
}
```

![La escena de título](images/pong-title.png)

![Un peloteo, con la pala del ordenador (derecha) siguiendo la pelota](images/pong-play.png)

![La escena de fin de partida tras un partido 7 a 6](images/pong-over.png)

## Paso 6: los jugadores como jerarquía de clases

Hasta ahora, las dos palas se controlan con mandos. Un rival controlado por el ordenador se podría hacer con un `if` dentro de `PlayScene`
(`if (computerPlays) ...`), y entonces ese `if` se repetiría en todos los sitios donde se menciona a un jugador. Una jerarquía de clases
pone la diferencia en un solo sitio. `Paddle` pasa a ser abstracta: conserva lo que hacen todas las palas y declara lo único
que varía como una **función virtual pura**:

```cpp
// Una pala: un rectángulo que se mueve arriba y abajo dentro de la pista. Lo que la mueve es lo
// único que difiere entre jugadores, así que esa es la única función virtual: steer().
class Paddle {
public:
    Rect box;
    int facing;     // +1 para la pala izquierda (la pelota sale hacia la derecha), -1 para la derecha
    float speed;    // píxeles por fotograma a dirección máxima

    Paddle(float x, int dir, float pixelsPerFrame)
        : box(x, (ScreenH - PaddleH) / 2, PaddleW, PaddleH), facing(dir), speed(pixelsPerFrame) {}
    virtual ~Paddle() {}

    // Hacia dónde ir en este fotograma: -1 (arriba) .. 0 (quieta) .. +1 (abajo).
    virtual float steer(const Ball &ball) = 0;

    void update(const Ball &ball, const Court &court) {
        box.y += steer(ball) * speed;
        if (box.y < court.top()) box.y = court.top();
        if (box.bottom() > court.bottom()) box.y = court.bottom() - PaddleH;
    }

    // Si la pelota toca esta pala (y está llegando, no alejándose), la devuelve y
    // retorna true. El punto de impacto decide el ángulo: el centro la devuelve plana, los bordes inclinada.
    bool bounce(Ball &ball) const {
        if (ball.vel.x * facing >= 0.0) return false;            // se aleja de esta pala
        Rect b = ball.bounds();
        if (!box.overlaps(b)) return false;

        float offset = (b.center().y - box.center().y) / (PaddleH / 2);   // -1 (arriba) .. +1 (abajo)
        if (offset > 1.0) offset = 1.0;
        if (offset < -1.0) offset = -1.0;

        ball.speed += BallSpeedUp;
        if (ball.speed > BallMaxSpeed) ball.speed = BallMaxSpeed;
        float angle = offset * MaxBounceAngle;
        ball.vel = Vec2(cos(angle) * facing, sin(angle)) * ball.speed;

        // Pon la pelota justo fuera de la pala para que el siguiente fotograma no pueda volver a golpearla.
        if (facing > 0) ball.pos.x = box.right();
        else ball.pos.x = box.x - BallSize;
        return true;
    }

    void draw() const { fillBox(box, color_white); }
};
```

`virtual float steer(const Ball &ball) = 0;` dice "toda pala responde a esto, y la clase base no puede": el `= 0`
hace que `Paddle` sea abstracta (no puedes crear una), y `virtual ~Paddle() {}` hace que `delete` a través de un `Paddle *` ejecute el
destructor correcto. `update()` *no* es virtual. Es igual para todos los jugadores y llama a `steer()` para saber lo único
que difiere. Esta forma (un algoritmo fijo en la clase base que llama a un único gancho virtual) es el uso más habitual
de `virtual` en un juego, y es la que hay que preferir antes que una función virtual por cada comportamiento.

Los dos jugadores:

```cpp
// Una pala dirigida por la cruceta de un mando.
class HumanPaddle : public Paddle {
public:
    Gamepad *pad;

    HumanPaddle(float x, int dir, Gamepad *gamepad) : Paddle(x, dir, HumanSpeed), pad(gamepad) {}

    float steer(const Ball &ball) { return pad->dy(); }
};

// Una pala que sigue a la pelota, de forma imperfecta: es más lenta que un humano, solo reacciona a una
// pelota que viene hacia ella, y apunta a un punto ligeramente erróneo que vuelve a elegir de vez en cuando.
class ComputerPaddle : public Paddle {
public:
    Random *random;
    float aim;              // el error actual, en píxeles
    Countdown rethink;      // fotogramas hasta que se vuelve a elegir el error

    ComputerPaddle(float x, int dir, Random *rng)
        : Paddle(x, dir, ComputerSpeed), random(rng), aim(0.0) {}

    float steer(const Ball &ball) {
        float target = ScreenH / 2;                       // una pelota que se aleja: esperar en el centro
        if (ball.vel.x * facing < 0.0) {                  // una pelota que viene hacia nosotros
            rethink.tick();
            if (rethink.done()) {
                aim = random->range(-AimError, AimError);
                rethink.start(15);
            }
            target = ball.bounds().center().y + aim;
        }
        float diff = target - box.center().y;
        if (diff > DeadZone) return 1.0;
        if (diff < -DeadZone) return -1.0;
        return 0.0;
    }
};
```

`HumanPaddle::steer` es una línea. `ComputerPaddle::steer` es el rival, y es imperfecto a propósito:

- Es **más lento** que un humano (`ComputerSpeed` 3,6 frente a 5 píxeles por fotograma). La velocidad vertical de la pelota tras un
  golpe en el borde a máxima velocidad es `11 * sin(0.9)`, unos 8,6 píxeles por fotograma, así que un tiro inclinado le gana.
- **Solo reacciona a una pelota que viene hacia él** (`ball.vel.x * facing < 0`); una pelota que se aleja lo devuelve al centro.
- **Apunta a un punto ligeramente erróneo** (`aim`, hasta 22 píxeles de desvío) que vuelve a elegir cada 15 fotogramas a partir del
  `Random` compartido: el `Random` de la biblioteca vive en `Game`, así que el rival recibe un puntero a él en lugar de poseer un segundo
  generador.
- **No persigue** una pelota que ya está a menos de `DeadZone` (6) píxeles de su centro: eso es más que los 3,6 píxeles que
  se mueve en un fotograma, así que se asienta en lugar de temblar.

Los cuatro números son nombres de `enum` o `const` al principio del archivo; ajustar la dificultad es editarlos. La
cadena de constructores muestra la regla de C++ que conviene conocer: `ComputerPaddle(...) : Paddle(x, dir, ComputerSpeed), random(rng),
aim(0.0)` ejecuta primero el constructor de la base y luego los miembros.

`PlayScene` guarda ahora `Paddle *left, *right` y los crea cuando *entra*, porque solo entonces está asignado `game` (así la
pala humana puede apuntar a `game->pad1` y la del ordenador a `game->random`). Los borra en su destructor:

```cpp
// Un partido, desde el primer saque hasta el último punto.
class PlayScene : public Scene {
public:
    Court court;
    Paddle *left;           // Human o Computer: PlayScene ni lo sabe ni le importa
    Paddle *right;
    Ball ball;
    bool twoPlayers;
    int scoreLeft;
    int scoreRight;
    PlayState state;
    Countdown wait;         // cuánto le queda al estado actual
    int serveDir;           // +1: el siguiente saque va hacia la derecha
    Text digits;

    PlayScene(bool two)
        : left(0), right(0), twoPlayers(two),
          scoreLeft(0), scoreRight(0), state(Serving), serveDir(1), digits(color_gray, 4) {}

    // Los jugadores se crean cuando empieza la escena (para entonces game ya está asignado) y se borran con ella.
    ~PlayScene() {
        delete left;
        delete right;
    }

    void enter() {
        left = new HumanPaddle(PaddleMargin, 1, &game->pad1);
        float rightX = ScreenW - PaddleMargin - PaddleW;
        if (twoPlayers) right = new HumanPaddle(rightX, -1, &game->pad2);
        else            right = new ComputerPaddle(rightX, -1, &game->random);
        startServe();
    }
    void update();
    void draw();
```

Ese destructor es **RAII a mano**: la escena posee las palas exactamente mientras existe. `Game::change` borra
la escena antigua a través de un `Scene *`; el destructor de `Scene` es virtual, así que se ejecuta `~PlayScene` y las palas vuelven al
montón. Ningún código por fotograma reserva nada; un partido reserva dos objetos pequeños y los libera al terminar.

La escena de título elige el modo: `Start` en el mando 1 empieza un partido de un jugador, y `A` en el mando 1 o `Start` en el mando 2, uno de
dos jugadores:

```cpp
void TitleScene::update() {
    if (game->pad1.pressed(BtnStart)) game->change(new PlayScene(false));
    if (game->pad1.pressed(BtnA) || game->pad2.pressed(BtnStart)) game->change(new PlayScene(true));
}
```

## Paso 7: efectos de sonido

Tres líneas `#sound` (el nombre de la indicación se convierte en el id que el programa pasa a `Sound`) y tres objetos `Sound`
de ámbito de archivo, que v32c++ construye al principio de `main`:

```cpp
#sound   SndPaddle "../assets/paddle.wav"
#sound   SndWall   "../assets/wall.wav"
#sound   SndScore  "../assets/score.wav"
```

```cpp
// Los tres efectos: un Sound es solo un id y un volumen, así que los objetos de ámbito de archivo sirven.
Sound paddleSound(SndPaddle, 1.0);
Sound wallSound(SndWall, 1.0);
Sound scoreSound(SndScore, 1.0);
```

Los sonidos los crea [`make_assets.py`](examples/pong/make_assets.py) (solo con la biblioteca estándar de Python):
archivos WAV estéreo de 16 bits, un pitido de 70 ms, un pitido más grave de 50 ms y un tono descendente, que `wav2vircon` convierte en
sonidos de Vircon32 dentro de `Make.sh`. Después vienen las llamadas en `PlayScene::update`, cada una reaccionando a algo de lo que *informaron*
los objetos del juego:

```cpp
        if (ball.move(court)) wallSound.play();
        if (left->bounce(ball) || right->bounce(ball)) {
            // una pelota más rápida da una nota más aguda: la propia rapidez controla el tono
            paddleSound.playAtSpeed(0.8 + (ball.speed - BallStartSpeed) * 0.06);
        }
        if (ball.pos.x + BallSize < 0.0) point(false);
```

El tono del pitido de la pala sigue la rapidez de la pelota a través de `playAtSpeed` (1.0 es el tono grabado, 2.0 una octava más alto), así que
un peloteo que se acelera también sube de tono, gratis. `Sound::play()` toma el primer canal libre del 1 al 15 y
descarta el sonido si todos están ocupados ([capítulo 12](12-sound.es.md#una-clase-de-sonido)). La tercera llamada, `scoreSound.play()`, está en
`point()`.

## El juego terminado

El paso 7 es el juego entero en un solo archivo. La versión terminada de `examples/pong/` es el mismo código repartido como lo haría un
proyecto, y produce un cartucho que se comporta igual:

| Archivo | Contiene |
|---|---|
| [`court.hpp`](examples/pong/court.hpp) | los tamaños y las reglas (`Layout`, `Rules`, las constantes de velocidad), `Court`, `Ball` |
| [`paddle.hpp`](examples/pong/paddle.hpp) | `Paddle`, `HumanPaddle`, `ComputerPaddle` |
| [`pong.cpp`](examples/pong/pong.cpp) | las líneas `#title`/`#sound`, los objetos `Sound`, las tres escenas, `main` |
| [`../lib/`](examples/lib/README.es.md) | `Vec2`, `Rect`, `Sprite`... `Text`, `Gamepad`, `Sound`, `Scene`, `Game` (compartidos con los demás juegos) |

Orden de lectura del conjunto: `main` (al final de `pong.cpp`) crea un `Game` y ejecuta una `TitleScene`;
`PlayScene::update` es el corazón; `Paddle::bounce` es la única matemática.

## Lo que cuesta

C++ no es gratis en una máquina sin caché y con 250.000 ciclos por fotograma, así que las afirmaciones están medidas. Las estadísticas
de fotogramas de v32sim sobre 640 fotogramas de partida de un jugador (tras el logotipo de la BIOS):

```sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --seed=7 --max-frames=900 --input='Start@10-12' \
         --frame-stats=stats.csv --frame-stats-skip=260 bin/pong.v32
[frame-stats] 640 frames (first 260 skipped), csv stats.csv
[frame-stats] cpu: mean 1.52%  p95 1.60%  max 1.81%  frames at 100%: 0
[frame-stats] gpu: mean 6.62%  p95 6.61%  max 9.77%  frames at 100%: 0
[frame-stats] counter per frame         mean     p50     p95     p99     max        total
...
[frame-stats] gpu.draws                21.88      22      22      22      35        14003
...
[frame-stats] cpu.cycles             3804.58    3875    4012    4074    4519      2434930
[frame-stats] gpu.pixels           137171.15  137092  137092  137092  202600     87789538
```

El juego entero, con escenas, llamadas virtuales, operadores de `Vec2` y todo lo demás, usa **unos 3.800 ciclos de los 250.000** (el 1,5 %)
y 22 llamadas de dibujo (las dos paredes de la pista y los 15 trazos de la red, dos palas, la pelota, dos dígitos). El cartucho
optimizado (`bin/pongOpt.v32`, de `v32opt`) muestra las mismas capturas y unos 2.500 ciclos. La GPU es la parte más
atareada, con unos 137.000 píxeles por fotograma (el 6,6 % de su presupuesto): los rectángulos se dibujan estirando una región de un píxel, y
en el informe por región de v32sim esa región (-1:256) supone cerca del 64 % de los píxeles dibujados en un partido entero. Los dos números
dejan mucho margen para la siguiente versión del juego.

Merece la pena ver una vez en qué se convierte el C++. El C generado (`obj/pong.c`) contiene un
struct de punteros a función por cada clase que tiene funciones virtuales, un puntero a él como primera palabra de cada objeto,
y, para todo lo demás, una llamada directa a una función cuyo nombre codifica la clase y los tipos de los argumentos:

```c
struct Paddle_VTable {
    void(Paddle *)* Paddle__dtor__void;
    float(Paddle *, const Ball *)* Paddle__steer__Ball_ref;
};
...
ComputerPaddle_VTable ComputerPaddle_vtable_instance = {
    (void(Paddle *)*)&ComputerPaddle__dtor__void,
    (float(Paddle *, const Ball *)*)&ComputerPaddle__steer__Ball_ref
};
...
void Paddle__update__Ball_ref_Court_ref(Paddle * this, const Ball * ball, const Court * court)
{
    (this->box.y += (this->vtable->Paddle__steer__Ball_ref(this, ball) * this->speed));
```

Así que `steer()` cuesta, frente a una llamada directa, una carga extra del puntero a la vtable, una carga del puntero a función y una llamada indirecta,
dos veces por fotograma en un juego que tiene 250.000 ciclos para gastar: no se puede medir aquí, y es el precio de no volver a
escribir nunca `if (computer)`. Un constructor de `ComputerPaddle` asigna el puntero a la vtable
(`this->vtable = &ComputerPaddle_vtable_instance`) después de que se haya ejecutado el constructor de la base. `delete left` en `~PlayScene`
se convierte en `v32_delete_Paddle(this->left)`, que llama al destructor virtual a través de esa misma tabla. Un método que
devuelve un objeto por valor, `Rect Ball::bounds() const`, se convierte en `void Ball__bounds__void(const Ball *this, Rect
*__v32_ret)`, un puntero oculto al temporal de quien llama; por eso el código que se ejecuta en cada fotograma (`bounce()`, `steer()`)
recibe la pelota por referencia y llama a `bounds()` una sola vez, guardándolo en una local.

La traza de sonido muestra los objetos en acción. Ejecutando en modo de un jugador con la pala izquierda quieta y quedándonos solo con los eventos en
los que se asigna un sonido a un canal (`--spu-trace=`, después `--trace-dump=` y un `awk` de una línea sobre las escrituras de
`SPU_ChannelAssignedSound`; los números de fotograma cuentan también los fotogramas del logotipo de la BIOS):

```text
frame  sound
  395  0  paddle   el ordenador devuelve el primer saque
  434  1  wall     la pelota rebota en una pared
  539  2  score    el humano quieto falla: 0 - 1
  759  0  paddle   el ordenador devuelve el siguiente saque
  902  1  wall
  903  2  score
 1124  0  paddle
 1244  1  wall
 1266  2  score
 1487  0  paddle
```

Todos los saques que recibe el ordenador los devuelve (sonido 0), y cada punto que gana va seguido del sonido de puntuación. En una
ejecución de dos jugadores con los dos mandos quietos, el partido llega a la escena de fin de partida con 7 a 6 (13 sonidos de puntuación en la traza, el
último al final del partido), y `Start` ahí vuelve al título.

## Compílalo y ejecútalo

```sh
$ cd v32cxx/examples/pong
$ v32c++ --silence-unused-args -o obj/pong.c pong.cpp
$ ./Make.sh

Transpile to Vircon32 C
--------------------------

Compile the C code
--------------------------

Assemble the ASM code
--------------------------

Convert the textures and sounds
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
$ python3 make_assets.py        # solo para regenerar assets/*.wav; están en el repositorio
```

Ejecútalo en v32sim con dos mandos guionizados (los fotogramas se cuentan desde el primer fotograma del cartucho; `--max-frames` cuenta también el
logotipo de la BIOS, unos 250 fotogramas):

```sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --seed=7 --max-frames=450 --screenshot-at=90 \
         --input='A@10-12,Down@20-40' --input2='Up@20-60' bin/pong.v32
```

`A` en el mando 1 empieza un partido de dos jugadores; el mando 1 baja su pala 105 píxeles (21 fotogramas a 5 píxeles), el mando 2 la sube
hasta que topa con la pared; la captura del fotograma 90 muestra las dos palas donde dice la aritmética. Con el `compile` oficial y con
`--compiler=v32cc` ([capítulo 4](04-the-build-pipeline.es.md#elegir-el-compilador-de-c)) el juego se compila igual. Tras
limpiar (`rm -rf bin obj Make.sh Make.bat`) la carpeta solo contiene los fuentes, `make_assets.py` y los recursos.

## Ideas para ampliarlo

- **Dificultad**: convierte `ComputerSpeed` y `AimError` en parámetros del constructor y deja que la escena de título ofrezca tres niveles.
- **Una tercera clase de jugador**: una `DemoPaddle` que juegue en los dos lados en la pantalla de título. Es una clase y una línea en
  `TitleScene`, que es justo la gracia del paso 6.
- **Efecto**: suma la propia velocidad de la pala al ángulo en `bounce()`: una pala en movimiento "corta" la pelota.
- **Pausa**: una `PauseScene` que guarde un puntero a la `PlayScene` y la dibuje congelada; la forma `owned == false` de
  `Game::change` existe para una escena a la que quieres volver.
- **Música**: una `Music` en bucle de la biblioteca en el canal 0, arrancada en `PlayScene::enter` y parada en `leave`
  ([capítulo 12](12-sound.es.md#música-y-bucles)).
- **Sprites**: sustituye los rectángulos por una `SpriteSheet` y varios `Sprite` ([capítulo 10](10-graphics.es.md#una-clase-de-sprite)): las
  clases `Paddle` y `Ball` solo cambian en `draw()`.

---

← [12. Sonido](12-sound.es.md) · [Índice](README.es.md) · [14. Tutorial: Snake](14-tutorial-snake.es.md) →
