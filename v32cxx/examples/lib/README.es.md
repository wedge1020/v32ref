[English](README.md) | **Español** | [Français](README.fr.md)

# La biblioteca de juegos (`examples/lib/`)

Una pequeña biblioteca de clases de C++ para juegos de Vircon32, escrita para v32cxx y construida paso a paso en los
[capítulos 9 a 12](../../09-game-loop-and-scenes.es.md) del tutorial. Los tres juegos del tutorial
([Pong](../../13-tutorial-pong.es.md), [Snake](../../14-tutorial-snake.es.md) y
[el scroller](../../15-tutorial-scroller.es.md)) la usan tal cual. Es **solo de cabeceras**: archivos `.hpp` normales que
v32c++ expande en línea dentro de tu programa, así que no hay nada que compilar ni enlazar por separado.

Es pequeña y sencilla a propósito. Está escrita en el estilo que enseña la serie: tipos valor
(`Vec2`, `Rect`, `Sprite`), objetos que limpian lo que ensucian, una clase base abstracta con funciones
virtuales (`Scene`) y ningún truco ingenioso. Léela; son unas 600 líneas en total.

## Cómo usarla

```cpp
// game.cpp, en una carpeta que está junto a lib/
#include "../lib/gamelib.hpp"       // todo; o incluye solo las cabeceras que necesites
```

y compila como siempre:

```sh
v32c++ -o obj/game.c game.cpp
./Make.sh
```

* **No hace falta `-I`**: la biblioteca incluye sus propios archivos con rutas relativas a sí misma, y lo único más
  que incluye son cabeceras del SDK (`video.h`, `input.h`, `audio.h`, `string.h`, `misc.h`, `math.h`, `time.h`),
  que v32c++ pasa tal cual al compilador de C y que también lee para conocer los nombres que definen
  (`color_white`, `screen_width`, ...). Si tu propio programa incluye una cabecera de v32cxx
  (`<v32/memcard.hpp>`, `<v32/memory.hpp>`, ...), v32c++ la encuentra junto a su propio binario (una copia instalada o
  un árbol de compilación); `-I` o `V32CXX_INCLUDE` solo hacen falta para una copia que esté en otro sitio.
* **`--silence-unused-args`** no hace falta para la biblioteca en sí: un `virtual void enter() {}` vacío ya no
  provoca un aviso `argument "this" is not used`. Añade la opción cuando un parámetro de *tu* función no se lee
  nunca (una retrollamada como `void onHit(int damage) {}`), algo sobre lo que el compilador de Vircon32 sigue avisando;
  la opción queda recordada en el `Make.sh` generado.
* Compila igual con el `compile` oficial que con `--compiler=v32cc`.
* Un programa elige sus texturas y sonidos con las líneas `#texture` / `#sound` de siempre **en su propio archivo
  fuente** (los nombres de las indicaciones, como `Sheet` y `Blip`, son los identificadores que pasas a `SpriteSheet` y `Sound`).

[`demo/demo.cpp`](demo/demo.cpp) usa cada clase una vez: una escena de título y una escena de juego, una nave que diriges
con la cruceta, un orbe animado, un efecto de sonido con A y música con B. Compílalo con las dos órdenes de arriba
en `demo/`; `python3 make_assets.py` allí regenera sus recursos.

## Qué contiene

| Cabecera | Clases y funciones | Para qué |
|---|---|---|
| `vec2.hpp` | `Vec2`, `Rect` | vectores y rectángulos 2D, con operadores |
| `random.hpp` | `Random` | el generador de números aleatorios del hardware |
| `timer.hpp` | `Countdown` | un temporizador contado en fotogramas |
| `sprite.hpp` | `SpriteSheet`, `Sprite`, `Animation` | texturas, regiones, dibujo, animación |
| `draw.hpp` | `fillRect`, `fillBox`, `frameBox` | rectángulos sólidos |
| `text.hpp` | `Text` | cadenas y números con la fuente de la BIOS |
| `gamepad.hpp` | `Btn`, `Gamepad` | mantenido / pulsado / soltado, autorrepetición |
| `sound.hpp` | `Sound`, `Music`, `findFreeChannel`, `startOnChannel` | efectos y música en bucle |
| `scene.hpp` | `Scene`, `Game` | el bucle de fotogramas y las pantallas de un juego |
| `gamelib.hpp` | | incluye todo lo anterior |

La interfaz se resume a continuación; los capítulos explican el hardware y el diseño de cada parte.

### `vec2.hpp`

```cpp
class Vec2 {                          // float x, y (y crece hacia abajo)
    Vec2(float px = 0, float py = 0);
    Vec2 operator+(const Vec2 &), operator-(const Vec2 &), operator*(float), operator/(float), operator-();
    void operator+=(const Vec2 &), operator-=(const Vec2 &), operator*=(float);
    bool operator==(const Vec2 &), operator!=(const Vec2 &);
    float dot(const Vec2 &), lengthSquared(), length();
    Vec2 normalized();
};
class Rect {                          // float x, y, w, h: esquina superior izquierda y tamaño
    Rect(float x = 0, float y = 0, float w = 0, float h = 0);
    float right(), bottom();  Vec2 center();
    bool contains(const Vec2 &);  bool overlaps(const Rect &);
};
```

### `random.hpp`, `timer.hpp`

```cpp
class Random {   void seed(int);  int next();  int range(int lo, int hi);  float unit();  bool chance(int percent); };
class Countdown { int left;  Countdown(int frames = 0);  void start(int);  void tick();  bool done();  bool running(); };
```

### `sprite.hpp`, `draw.hpp`

```cpp
class SpriteSheet {                   // una textura y las regiones definidas sobre ella
    int texture;
    SpriteSheet(int textureId = -1);
    void define(int region, int x, int y, int w, int h, int hotX, int hotY);
    void defineCentered(int region, int x, int y, int w, int h);
    int  defineGrid(int firstRegion, int x, int y, int cellW, int cellH, int cols, int rows);  // devuelve la siguiente región libre
};
class Sprite {                        // un tipo valor: cópialo, guarda arrays de él
    int texture, region;  Vec2 pos;  float scaleX, scaleY, angle;   // ángulo en radianes, en sentido horario
    int tint;  int blend;  bool visible;                           // tint 0xAABBGGRR; blend: blending_alpha/add/subtract
    Sprite();  Sprite(const SpriteSheet &, int region);
    void setScale(float);  void flipX();
    void draw() const;                // elige la más barata de las cuatro órdenes de dibujo de la GPU
    Rect bounds(float w, float h) const;
};
class Animation {                     // primera, cantidad, ticks, tiempo
    Animation(int firstRegion = 0, int frameCount = 1, int ticksPerFrame = 1);
    void update();  void restart();  int region() const;
};
void fillRect(float x, float y, float w, float h, int color);
void fillBox(const Rect &, int color);
void frameBox(const Rect &, float thickness, int color);
```

Las regiones deben definirse (una vez, al principio de `main`) antes de dibujar nada con ellas. El argumento
del punto de anclaje de `define` es relativo a la esquina de la región; la biblioteca lo convierte a las
coordenadas de textura que quiere la GPU.

### `text.hpp`

```cpp
class Text {                          // fuente de la BIOS, 10 x 20 píxeles por carácter multiplicados por la escala
    int color;  int scale;            // color de multiplicación, ampliación por un número entero
    Text(int color = color_white, int scale = 1);
    int charWidth(), charHeight(), width(const char *s);
    void draw(int x, int y, const char *s);          // '\n' empieza una línea nueva
    void drawCentered(int y, const char *s);  void drawRight(int x, int y, const char *s);
    void number(int x, int y, int value);  void numberPadded(int x, int y, int value, int places);
};
```

### `gamepad.hpp`

```cpp
enum Btn { BtnLeft, BtnRight, BtnUp, BtnDown, BtnStart, BtnA, BtnB, BtnX, BtnY, BtnL, BtnR, BtnCount };
class Gamepad {
    Gamepad(int padId = 0);
    void update();                    // lee el mando: una vez por fotograma (Game lo hace para pad1 y pad2)
    bool held(Btn), pressed(Btn), released(Btn);
    bool repeated(Btn, int delay, int interval);
    int  frames(Btn);                 // la cuenta de fotogramas en bruto, con signo
    int  dx(), dy();                  // -1, 0, 1 según la cruceta
    bool isConnected;
};
```

### `sound.hpp`

```cpp
enum SoundLayout { MusicChannel = 0, FirstEffectChannel = 1, LastEffectChannel = 15 };
int  findFreeChannel(int first, int last);       // -1 cuando todos están ocupados
class Sound {                         // un efecto en los canales compartidos 1..15
    int id;  float volume, speed;
    Sound(int soundId = -1, float volume = 1.0);
    int play();  int playAtSpeed(float);           // el canal usado, o -1
};
class Music {                         // un bucle en el canal 0
    Music(int soundId = -1, float volume = 1.0);
    void play();  void pause();  void resume();  void stop();  bool playing();
    void setVolume(float);  void setLoopPoints(int startSample, int endSample);
};
```

### `scene.hpp`

```cpp
class Scene {                         // deriva de ella; sobrescribe update() y draw()
    Game *game;                       // se asigna antes de enter()
    virtual ~Scene();
    virtual void enter();  virtual void leave();     // opcionales
    virtual void update() = 0;  virtual void draw() = 0;
};
class Game {
    Gamepad pad1, pad2;  Random random;
    int frame;  int cycles;  int background;         // fotogramas ejecutados; ciclos de CPU del fotograma anterior; color de borrado
    void change(Scene *next, bool owned = true);     // cambia al principio del siguiente fotograma
    void run(Scene *first, bool owned = true);       // el bucle de fotogramas: no retorna hasta quit()
    void quit();
};
```

En cada fotograma, `run()` hace lo siguiente: cambia de escena si se ha pedido, lee los dos mandos, `update()`, borra la pantalla,
`draw()`, registra la cuenta de ciclos, `end_frame()`. Una escena pasada con `owned == true` (un `new Scene`)
la elimina el juego cuando se sustituye.

## Convenciones y cosas que conviene saber

* **Nombres**: clases en `PascalCase`, métodos y campos en `camelCase`, sin prefijos, `this->` solo donde hace falta.
  Todo está en el espacio de nombres global. Los nombres `Point`, `Channel`, `String`, `Date`, `Keyboard`, `Mouse` y
  `Stopwatch` los ocupan clases de las cabeceras `<v32/...>` (las clases de un espacio de nombres conservan su nombre sin
  prefijo en el C generado), así que no los uses para tus propias clases si incluyes esas cabeceras.
* **Nombres sobrecargados y argumentos `int`**: un argumento `int` se convierte a `float` también para un nombre sobrecargado
  (gana una coincidencia exacta, luego una promoción, luego una conversión aritmética), así que `Vec2(3, 4)` funciona sea cual
  sea la forma en que estén escritos los constructores. Aun así, la biblioteca tiene un único constructor con argumentos por
  defecto para `Vec2`, `Rect` y `Sound`, y para los rectángulos tiene `fillRect` (cuatro números) y `fillBox` (un `Rect`).
* **Sin miembros `static`, clases anidadas ni enums en el ámbito de clase**: v32cxx no los tiene, así que las constantes son
  enums de ámbito de archivo (`MusicChannel`, `BtnA`, ...).
* **Por valor o por referencia**: `Vec2` y `Rect` pueden pasarse y devolverse por valor (v32c++ lo reescribe
  con punteros ocultos); el código que se ejecuta en cada fotograma recibe `const Vec2 &` para evitar copias.
* **Estado de dibujo**: `Sprite::draw` y `Text::draw` restauran el tinte (y un sprite, su modo de mezcla), y cada
  dibujo establece la escala y el ángulo que necesita, así que nada se filtra de un dibujo al siguiente. Dejan **seleccionada
  la última textura**; selecciona la textura que quieras antes de llamar directamente a las funciones de dibujo del SDK.
* **Coste**: toda la biblioteca con la demo cuesta unos pocos miles de ciclos por fotograma; la demo informa de
  unos 4.600 de los 250.000 de cada fotograma (`Game::cycles`).
