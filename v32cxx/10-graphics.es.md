[English](10-graphics.md) | **Español** | [Français](10-graphics.fr.md)

# 10. Gráficos

La GPU de Vircon32 es sencilla y estricta: dibuja **rectángulos de texturas** sobre una pantalla de 640 x 360, nada
más, y tiene un presupuesto fijo de píxeles por fotograma. Este capítulo explica el modelo (una textura son solo píxeles; una
*región* es un rectángulo de ella que tu programa define en tiempo de ejecución) y después construye paso a paso la mitad gráfica de la biblioteca
de juego: **`SpriteSheet`** (una textura y sus regiones), **`Sprite`** (un valor dibujable con
posición, escala, rotación, tinte y fusión), **`Animation`**, **`Text`** (la fuente de la BIOS) y
las funciones auxiliares de **rectángulos**. Termina con el presupuesto de píxeles y el hecho sorprendente de que los sprites pequeños agotan la
*CPU* antes que los píxeles.

Necesitas el [capítulo 9](09-game-loop-and-scenes.es.md) (el bucle de fotogramas y `Scene`). El hardware a fondo está en el
[capítulo 8 de v32as](../v32as/08-graphics.es.md) y en la [referencia de ensamblador](../asmref.es.md#texturas-y-regiones-de-la-gpu); aquí
se muestra a través de clases de C++. Los programas están en [`examples/ch10-graphics/`](examples/ch10-graphics/); sus
recursos (`assets/sheet.png` y `assets/tiles.png`) los crea `make_assets.py`, y el mapa `assets/level.tmx` está
escrito a mano. Compila cada uno con `v32c++ -o obj/NAME.c NAME.cpp && ./Make.sh`.

## Contenido

- [Texturas y regiones](#texturas-y-regiones)
- [Una clase de sprite](#una-clase-de-sprite)
- [Dibujar](#dibujar)
- [Texto](#texto)
- [Rectángulos](#rectángulos)
- [El presupuesto de píxeles](#el-presupuesto-de-píxeles)
- [Mapas de tiles](#mapas-de-tiles)
- [Juntándolo todo](#juntándolo-todo)

## Texturas y regiones

Una **textura** es una imagen de hasta 1024 x 1024 píxeles que vive en la GPU, no en la RAM. Un cartucho lleva hasta
256. Nunca las conviertes a mano: nombras el PNG en el código fuente y el script de compilación generado
ejecuta el `png2vircon` oficial ([capítulo 4](04-the-build-pipeline.es.md#las-directivas-de-cartucho); los demás formatos de imagen pasan por el conversor de la comunidad [MEDIAtoVIRCON](04-the-build-pipeline.es.md#otros-formatos-multimedia-mediatovircon)):

```cpp
#texture Sheet "assets/sheet.png"
```

v32c++ convierte el nombre en un `#define` que contiene el número de la textura (0 para el primer `#texture`, 1 para el siguiente):
`select_texture(Sheet)` es como la eliges. La textura **-1** es la textura de la BIOS, la fuente propia de la consola y unas cuantas
imágenes extra, siempre presente.

La textura son *solo píxeles*. La GPU no sabe que tu hoja tiene una nave arriba a la izquierda: **no se puede dibujar
nada hasta que el programa ha definido regiones**. Una **región** es un rectángulo de la textura seleccionada (con las esquinas
incluidas), más un **punto de anclaje (hotspot)**: el punto de la región que se coloca en la posición de dibujo. Cada textura tiene sus
propias 4.096 regiones, una región de una textura del cartucho no tiene contenido al arrancar, y definir una es escribir seis
números en puertos de la GPU. El SDK lo envuelve:

```cpp
select_texture( Sheet );
select_region( 0 );                          // región 0 de ESTA textura
define_region( 0, 0, 31, 31, 16, 16 );       // x mín, y mín, x máx, y máx, x del anclaje, y del anclaje
```

> [!IMPORTANT]
> El punto de anclaje se da en **coordenadas de la textura**, no relativo a la región. Una región en (64, 0) cuyo anclaje
> deba ser su centro necesita el anclaje (80, 16), no (16, 16). Con el valor equivocado la imagen se dibuja desplazada en
> la diferencia, escalada por el zoom, lo que es un fallo desconcertante para todas las regiones salvo la primera de la hoja (cuya
> esquina está en el origen). El `SpriteSheet::define` de la biblioteca recibe el anclaje **relativo a la región** y hace
> la suma por ti.

Los números de región los eliges tú. Una costumbre práctica es un único `enum` con los nombres de las regiones:

```cpp
enum Regions { Ship, Glow, Block, Gem, OrbFirst, ShipCorner = 20, TileFirst = 30 };
```

## Una clase de sprite

`SpriteSheet` lleva la contabilidad de texturas y regiones. Recuerda el número de textura y define regiones, de una en una
o en forma de cuadrícula:

```cpp
class SpriteSheet {
public:
    int texture;          // el número que dio una indicación "#texture"

    SpriteSheet(int textureId = -1) : texture(textureId) {}

    // Una región: los píxeles de (x, y) a (x + w - 1, y + h - 1).  El anclaje se da RELATIVO a la
    // esquina superior izquierda de la región (hotX, hotY); la GPU lo quiere en coordenadas de la TEXTURA, así que esto suma
    // (x, y) antes de llamar a define_region().
    void define(int region, int x, int y, int w, int h, int hotX, int hotY) {
        select_texture(texture);
        select_region(region);
        define_region(x, y, x + w - 1, y + h - 1, x + hotX, y + hotY);
    }

    // Una región cuyo anclaje es su centro: se dibuja alrededor del punto que das.
    void defineCentered(int region, int x, int y, int w, int h) {
        define(region, x, y, w, h, w / 2, h / 2);
    }

    // Una cuadrícula de celdas iguales, numeradas fila a fila desde firstRegion, con el anclaje en el centro de cada
    // celda.  Devuelve el siguiente número de región sin usar, para que las cuadrículas puedan ir una tras otra.
    int defineGrid(int firstRegion, int x, int y, int cellW, int cellH, int cols, int rows) {
        int region = firstRegion;
        for (int r = 0; r < rows; r++) {
            for (int c = 0; c < cols; c++) {
                defineCentered(region, x + c * cellW, y + r * cellH, cellW, cellH);
                region++;
            }
        }
        return region;
    }
};
```

Todo son funciones miembro normales con enteros simples: nada que destruir, nada oculto. Un `SpriteSheet sheet(Sheet);`
de **ámbito de archivo** se construye cuando empieza `main()`, y después `main()` define las regiones una vez. Este
es el programa `regions.cpp`, que define los mismos píxeles dos veces con dos anclajes distintos:

```cpp
void main() {
    // Una región se define una vez, antes de dibujar nada a partir de ella.
    sheet.defineCentered(Ship, 0, 0, 32, 32);            // anclaje en el centro
    sheet.define(ShipCorner, 0, 0, 32, 32, 0, 0);        // los mismos píxeles, anclaje arriba a la izquierda
    sheet.defineCentered(Glow, 32, 0, 32, 32);
    sheet.defineCentered(Block, 64, 0, 32, 32);
    sheet.defineCentered(Gem, 96, 0, 32, 32);
    sheet.defineGrid(OrbFirst, 128, 0, 32, 32, 4, 1);    // regiones 4, 5, 6, 7
    sheet.defineGrid(TileFirst, 0, 32, 16, 16, 8, 1);    // regiones 30 .. 37

    Game game;
    game.run(new RegionScene());
}
```

y dibuja la nave en una cruz con cada una, y después las tiras de orbes y tiles que hizo `defineGrid`:

```cpp
class RegionScene : public Scene {
public:
    Text t;
    RegionScene() : t() {}
    void update() {}

    void draw() {
        // una cruz en (120, 120) y en (120, 260): el punto de dibujo
        fillRect(100, 120, 40, 1, color_red);  fillRect(120, 100, 1, 40, color_red);
        fillRect(100, 260, 40, 1, color_red);  fillRect(120, 240, 1, 40, color_red);

        Sprite centered(sheet, Ship);
        centered.pos = Vec2(120, 120);
        centered.draw();
        Sprite corner(sheet, ShipCorner);
        corner.pos = Vec2(120, 260);
        corner.draw();
        t.draw(20, 20, "HOTSPOT: CENTER");
        t.draw(20, 300, "HOTSPOT: TOP-LEFT");

        // todas las regiones de la cuadrícula en fila (el orbe), y después los tiles
        for (int i = 0; i < 4; i++) {
            Sprite orb(sheet, OrbFirst + i);
            orb.pos = Vec2(300 + i * 48, 120);
            orb.draw();
        }
        for (int i = 0; i < 8; i++) {
            Sprite tile(sheet, TileFirst + i);
            tile.pos = Vec2(300 + i * 24, 260);
            tile.draw();
        }
        t.draw(300, 20, "defineGrid: 4 ORBS");
        t.draw(300, 300, "defineGrid: 8 TILES");
    }
};
```

![regiones: dos anclajes, dos cuadrículas; y los modos de dibujo de la sección siguiente](images/ch10-regions-draw.png)

En la mitad izquierda, la cruz roja es la posición de dibujo. Con el anclaje en el centro de la región, la nave
queda *centrada* sobre la cruz; con el anclaje arriba a la izquierda, la cruz está en la esquina de la nave. Elige el anclaje
según lo que vayas a querer hacer con el sprite: un anclaje centrado para lo que gira o se coloca por su
centro; un anclaje en los pies o en una esquina para personajes que pisan el suelo.

Ahora, la propia cosa dibujable. Un `Sprite` es un **tipo valor**: una textura, una región, una posición `Vec2`, escala y
ángulo, un tinte y un modo de fusión. Unas diez palabras, sin destructor, así que puedes copiarlo, guardar arrays de ellos y crear
temporales con libertad (`Sprite s(sheet, Ship);`):

```cpp
class SpriteSheet {
public:
    int texture;          // el número que dio una indicación "#texture"

    SpriteSheet(int textureId = -1) : texture(textureId) {}

    // Una región: los píxeles de (x, y) a (x + w - 1, y + h - 1).  El anclaje se da RELATIVO a la
    // esquina superior izquierda de la región (hotX, hotY); la GPU lo quiere en coordenadas de la TEXTURA, así que esto suma
    // (x, y) antes de llamar a define_region().
    void define(int region, int x, int y, int w, int h, int hotX, int hotY) {
        select_texture(texture);
        select_region(region);
        define_region(x, y, x + w - 1, y + h - 1, x + hotX, y + hotY);
    }

    // Una región cuyo anclaje es su centro: se dibuja alrededor del punto que das.
    void defineCentered(int region, int x, int y, int w, int h) {
        define(region, x, y, w, h, w / 2, h / 2);
    }

    // Una cuadrícula de celdas iguales, numeradas fila a fila desde firstRegion, con el anclaje en el centro de cada
    // celda.  Devuelve el siguiente número de región sin usar, para que las cuadrículas puedan ir una tras otra.
    int defineGrid(int firstRegion, int x, int y, int cellW, int cellH, int cols, int rows) {
        int region = firstRegion;
        for (int r = 0; r < rows; r++) {
            for (int c = 0; c < cols; c++) {
                defineCentered(region, x + c * cellW, y + r * cellH, cellW, cellH);
                region++;
            }
        }
        return region;
    }
};

// Una cosa dibujable: una textura, una región, una posición y los parámetros de dibujo.  Es un tipo
// valor (unas diez palabras): cópialo, guarda arrays de ellos, mételo en otro objeto.
class Sprite {
public:
    int texture;
    int region;
    Vec2 pos;             // dónde cae en pantalla el anclaje de la región
    float scaleX;
    float scaleY;
    float angle;          // radianes; los positivos giran en sentido HORARIO en pantalla
    int tint;             // color de multiplicación, 0xAABBGGRR; el blanco deja los píxeles sin cambios
    int blend;            // blending_alpha, blending_add o blending_subtract
    bool visible;

    Sprite()
        : texture(-1), region(0), pos(), scaleX(1.0), scaleY(1.0), angle(0.0),
          tint(color_white), blend(blending_alpha), visible(true) {}

    Sprite(const SpriteSheet &sheet, int regionId)
        : texture(sheet.texture), region(regionId), pos(), scaleX(1.0), scaleY(1.0),
          angle(0.0), tint(color_white), blend(blending_alpha), visible(true) {}

    void setScale(float s)   { scaleX = s; scaleY = s; }
    void flipX()             { scaleX = -scaleX; }

    // Dibuja el sprite.  La GPU tiene cuatro órdenes de dibujo (normal, con zoom, rotado, rotado con zoom)
    // con costes distintos, así que elige la más barata que haga el trabajo.  El estado de dibujo que
    // cambia (tinte, fusión) se devuelve a neutro, para que el siguiente sprite no lo herede.
    void draw() const {
        if (!visible) return;
        select_texture(texture);
        select_region(region);
        int x = pos.x;
        int y = pos.y;
        if (tint != color_white)         set_multiply_color(tint);
        if (blend != blending_alpha)     set_blending_mode(blend);

        bool zoomed  = (scaleX != 1.0 || scaleY != 1.0);
        bool rotated = (angle != 0.0);
        if (zoomed)  set_drawing_scale(scaleX, scaleY);
        if (rotated) set_drawing_angle(angle);

        if (zoomed && rotated)  draw_region_rotozoomed_at(x, y);
        else if (zoomed)        draw_region_zoomed_at(x, y);
        else if (rotated)       draw_region_rotated_at(x, y);
        else                    draw_region_at(x, y);

        if (tint != color_white)         set_multiply_color(color_white);
        if (blend != blending_alpha)     set_blending_mode(blending_alpha);
    }

    // Un rectángulo (en píxeles de pantalla) del tamaño de la región w por h alrededor del anclaje, para
    // pruebas de colisión.  Solo es exacto para regiones cuyo anclaje es el centro.
    Rect bounds(float w, float h) const {
        return Rect(pos.x - w * scaleX / 2.0, pos.y - h * scaleY / 2.0, w * scaleX, h * scaleY);
    }
};
```

Dos decisiones de diseño que merece la pena ver. Primero, un sprite guarda el **número de textura y el número de región**, no un puntero a su
hoja: una copia de un sprite sigue siendo válida pase lo que pase con el objeto hoja, y el sprite es autosuficiente
para dibujarse. Segundo, `draw()` elige **la más barata de las cuatro órdenes de la GPU** para lo que pide el sprite, y devuelve
a neutro el estado que cambió, para que el tinte de un sprite nunca se cuele en el siguiente.

`Animation` elige la región a lo largo del tiempo. No posee imágenes, solo la aritmética: `count` regiones consecutivas
a partir de `first`, cada una mostrada durante `ticks` fotogramas del juego:

```cpp
class Animation {
public:
    int first;
    int count;
    int ticks;
    int time;

    Animation(int firstRegion = 0, int frameCount = 1, int ticksPerFrame = 1)
        : first(firstRegion), count(frameCount), ticks(ticksPerFrame), time(0) {}

    void restart()    { time = 0; }
    void update()     { time++; if (time >= count * ticks) time = 0; }
    int  region() const { return first + time / ticks; }
};
```

Llamas a `update()` una vez por fotograma y copias el resultado en el sprite (`orb.region = spin.region();`). La demo
de [`lib/demo`](examples/lib/demo/demo.cpp) hace justo eso para un orbe de cuatro fotogramas.

## Dibujar

Dibujar una región consiste en: seleccionar la textura y la región, fijar la posición, emitir una orden. El anclaje cae en la
posición, en píxeles de pantalla desde arriba a la izquierda, **con la y creciendo hacia abajo** (la pantalla es de 640 x 360; lo que queda fuera
se recorta, así que no hay problema con los sprites parcialmente fuera de la pantalla). Hay cuatro órdenes, y la escala y el ángulo son registros
separados de la GPU que la orden puede usar o no:

| Función del SDK | Usa | Coste extra |
|---|---|---|
| `draw_region_at(x, y)` | posición | ninguno |
| `draw_region_zoomed_at(x, y)` | + escala | +15 % de los píxeles |
| `draw_region_rotated_at(x, y)` | + ángulo | +25 % |
| `draw_region_rotozoomed_at(x, y)` | + ambos | ambos |

Los valores persisten hasta que los cambias, y por eso `Sprite::draw` fija lo que necesita cada vez. La escala es un
float por eje: 1.0 es el tamaño natural, 2.0 el doble, y una **escala negativa refleja** ese eje (`flipX()` da la vuelta a un personaje
alrededor de su anclaje). El ángulo va en **radianes** y **el hardware gira en sentido horario**, porque la y crece hacia abajo.
`sprites.cpp` dibuja una nave (una imagen que apunta *hacia arriba*) en todos los modos:

```cpp
class DrawScene : public Scene {
public:
    Text t;
    float spin;
    DrawScene() : t(), spin(0.0) {}

    void update() { spin += 0.03; if (spin > 6.2832) spin -= 6.2832; }

    void draw() {
        Sprite s(sheet, Ship);

        s.pos = Vec2(60, 80);   s.draw();                         // normal
        s.pos = Vec2(160, 80);  s.setScale(2.0); s.draw();        // con zoom
        s.pos = Vec2(260, 80);  s.scaleX = 2.0; s.scaleY = 0.6; s.draw();   // estirado
        s.setScale(1.0);
        s.pos = Vec2(360, 80);  s.angle = 1.5708; s.draw();       // un cuarto de vuelta: apunta a la derecha
        s.pos = Vec2(460, 80);  s.angle = spin; s.setScale(1.5); s.draw();    // rotado con zoom
        t.draw(30, 130, "plain  x2  stretch  90 deg  spinning");

        Sprite b(sheet, Block);
        b.pos = Vec2(60, 220);   b.tint = color_red;    b.draw();
        b.pos = Vec2(110, 220);  b.tint = color_green;  b.draw();
        b.pos = Vec2(160, 220);  b.tint = 0x80FFFFFF;   b.draw();   // semitransparente
        t.draw(30, 250, "tints");

        fillRect(300, 190, 280, 80, color_darkgray);
        Sprite g(sheet, Glow);
        g.pos = Vec2(340, 230);  g.draw();                        // fusión alfa: una mancha suave
        g.pos = Vec2(420, 230);  g.blend = blending_add; g.draw();
        g.pos = Vec2(500, 230);  g.blend = blending_add; g.tint = color_orange; g.draw();
        t.draw(300, 280, "alpha  add  add+orange");
    }
};
```

(El reflejo no se ve en esta nave simétrica, y por eso el ejemplo la estira en su lugar; una nave que apunte
a izquierda o derecha muestra `flipX()` al momento.) La rotación de 1,5708 radianes (un cuarto de vuelta) hace que la flecha pase de
apuntar hacia arriba a apuntar a la derecha: en sentido horario. Si orientas un sprite con `atan2(dy, dx)` (el ángulo desde el eje +x hacia +y,
que en pantalla también es horario), una imagen dibujada apuntando **a la derecha** no necesita corrección, y una que apunte **hacia arriba**
necesita `+ pi/2`.

**Tinte.** `set_multiply_color` multiplica cada texel por un color (`0xAABBGGRR`: primero alfa, luego azul, verde,
rojo, así que `color_red` es `0xFF0000FF`). El blanco no cambia nada. Dibuja los gráficos en blanco y tíñelos para sacar varios colores de una sola
imagen: los tres bloques de la captura son una misma imagen. El byte alfa del tinte hace que el sprite sea translúcido.

**Fusión.** El `blending_alpha` por defecto mezcla según el alfa del texel. `blending_add` suma el color a lo que ya hay en
la pantalla (luz, chispas, explosiones) y `blending_subtract` oscurece. El sprite de brillo suave de la imagen tiene un alfa que se desvanece
hasta cero en su borde: con fusión alfa es una mancha gris suave, con suma brilla, y teñido de naranja es una llama.
La fusión se aplica a todo lo que se dibuja después, y por eso `Sprite::draw` la restaura.

El **orden de dibujo** es el orden de las llamadas: lo que dibujas después queda encima. No hay búfer de profundidad ni más capas
que tu propio orden de dibujo.

## Texto

La textura de la BIOS contiene una fuente en la que **el número de región es el código del carácter**, con cada glifo de 10 x 20 píxeles. Imprimir
consiste por tanto en: seleccionar la textura -1 y, para cada carácter, seleccionar la región igual a su código, dibujarla y avanzar la x
en 10. El `print_at` del SDK hace exactamente eso, pero no puede teñir ni agrandar el texto. `Text` es el mismo bucle con un color
y una escala entera:

```cpp
class Text {
public:
    int color;        // color de multiplicación de los glifos (la fuente es blanca)
    int scale;        // ampliación entera: 1 = 10 x 20 píxeles por carácter

    Text(int textColor = color_white, int textScale = 1) : color(textColor), scale(textScale) {}

    int charWidth() const  { return bios_character_width * scale; }
    int charHeight() const { return bios_character_height * scale; }
    int width(const char *s) const { return strlen(s) * bios_character_width * scale; }

    // Dibuja s con su esquina superior izquierda en (x, y).  Un '\n' empieza una línea nueva debajo.
    void draw(int x, int y, const char *s) const {
        int previousTexture = get_selected_texture();
        select_texture(-1);
        set_multiply_color(color);
        if (scale != 1) set_drawing_scale(scale, scale);
        int cx = x;
        int cy = y;
        for (int i = 0; s[i] != 0; i++) {
            if (s[i] == '\n') {
                cx = x;
                cy += charHeight();
            } else {
                select_region(s[i]);
                if (scale == 1) draw_region_at(cx, cy);
                else            draw_region_zoomed_at(cx, cy);
                cx += charWidth();
            }
        }
        if (color != color_white) set_multiply_color(color_white);
        select_texture(previousTexture);
    }

    // Lo mismo, centrado en la columna central de la pantalla.
    void drawCentered(int y, const char *s) const {
        draw((screen_width - width(s)) / 2, y, s);
    }

    // Lo mismo, terminando en x (alineado a la derecha).
    void drawRight(int x, int y, const char *s) const {
        draw(x - width(s), y, s);
    }

    // Un número entero en decimal.
    void number(int x, int y, int value) const {
        char digits[16];
        itoa(value, digits, 10);
        draw(x, y, digits);
    }
    ...
};
```

Las cadenas son secuencias de palabras terminadas en cero, un carácter por palabra (el `char` de Vircon32 es una palabra entera), y un
`"literal"` se convierte por ti; `const char *` es simplemente un puntero a esas palabras. `number()` formatea un entero con el `itoa`
del SDK en un pequeño búfer local; `numberPadded()` añade ceros a la izquierda para las puntuaciones.

```cpp
class TextScene : public Scene {
public:
    Text plain;
    Text yellow;
    Text big;
    Text score;

    TextScene() : plain(), yellow(color_yellow, 2), big(color_cyan, 4), score(color_green, 2) {}
    void update() {}

    void draw() {
        plain.draw(20, 20, "SCALE 1, WHITE.\nA SECOND LINE.");
        yellow.draw(20, 80, "SCALE 2, YELLOW");
        big.drawCentered(130, "SCALE 4");
        plain.drawCentered(230, "CENTERED");
        plain.drawRight(620, 20, "RIGHT-ALIGNED");
        score.draw(20, 280, "SCORE");
        score.numberPadded(140, 280, 420, 6);
        plain.draw(20, 330, "lower case works too: the BIOS font has it");
    }
};
```

La salida de abajo es la salida de todo [`sprites.cpp`](examples/ch10-graphics/sprites.cpp), que se lista aquí completo para que no quede nada sin ver:

<details>
<summary>El programa completo: <code>sprites.cpp</code></summary>

```cpp
// sprites.cpp: los modos de dibujo de Sprite: normal, con zoom, estirado, rotado, rotado con zoom,
// teñido y con fusión aditiva.

#title "Ch 10: drawing"
#version 1.0
#texture Sheet "assets/sheet.png"

#include "../lib/gamelib.hpp"

SpriteSheet sheet(Sheet);

enum Regions { Ship, Glow, Block, Gem };

class DrawScene : public Scene {
public:
    Text t;
    float spin;
    DrawScene() : t(), spin(0.0) {}

    void update() { spin += 0.03; if (spin > 6.2832) spin -= 6.2832; }

    void draw() {
        Sprite s(sheet, Ship);

        s.pos = Vec2(60, 80);   s.draw();                         // normal
        s.pos = Vec2(160, 80);  s.setScale(2.0); s.draw();        // con zoom
        s.pos = Vec2(260, 80);  s.scaleX = 2.0; s.scaleY = 0.6; s.draw();   // estirado
        s.setScale(1.0);
        s.pos = Vec2(360, 80);  s.angle = 1.5708; s.draw();       // un cuarto de vuelta: apunta a la derecha
        s.pos = Vec2(460, 80);  s.angle = spin; s.setScale(1.5); s.draw();    // rotado con zoom
        t.draw(30, 130, "plain  x2  stretch  90 deg  spinning");

        Sprite b(sheet, Block);
        b.pos = Vec2(60, 220);   b.tint = color_red;    b.draw();
        b.pos = Vec2(110, 220);  b.tint = color_green;  b.draw();
        b.pos = Vec2(160, 220);  b.tint = 0x80FFFFFF;   b.draw();   // semitransparente
        t.draw(30, 250, "tints");

        fillRect(300, 190, 280, 80, color_darkgray);
        Sprite g(sheet, Glow);
        g.pos = Vec2(340, 230);  g.draw();                        // fusión alfa: una mancha suave
        g.pos = Vec2(420, 230);  g.blend = blending_add; g.draw();
        g.pos = Vec2(500, 230);  g.blend = blending_add; g.tint = color_orange; g.draw();
        t.draw(300, 280, "alpha  add  add+orange");
    }
};

void main() {
    sheet.defineCentered(Ship, 0, 0, 32, 32);
    sheet.defineCentered(Glow, 32, 0, 32, 32);
    sheet.defineCentered(Block, 64, 0, 32, 32);
    Game game;
    game.run(new DrawScene());
}
```

</details>

![Text: escalas, colores, alineación, una puntuación con ceros a la izquierda](images/ch10-text.png)

La fuente tiene minúsculas, los dígitos, signos de puntuación y caracteres de dibujo de recuadros ([fuente de la BIOS](../asmref.es.md#fuente-de-la-bios)). El coste es
de unos 80 ciclos de CPU por carácter (medido en el [capítulo 9](09-game-loop-and-scenes.es.md#el-presupuesto-de-ciclos)): un puñado de líneas de estado salen
gratis, una página de texto en cada fotograma no. Un glifo también cuesta píxeles de GPU: 200 para un carácter normal de 10 x 20, más para los
ampliados.

## Rectángulos

No existe una orden de "rellenar rectángulo", pero la textura de la BIOS tiene la región **256**: un **único píxel blanco** con su
anclaje en su esquina superior izquierda. Dibújalo con un zoom de (w, h) y cubre exactamente un rectángulo de w x h, y el color de multiplicación
lo pinta. Eso es todo lo que hace `fillRect`:

```cpp
void fillRect(float x, float y, float w, float h, int color) {
    select_texture(-1);
    select_region(256);
    set_multiply_color(color);
    set_drawing_scale(w, h);
    draw_region_zoomed_at(x, y);
    set_multiply_color(color_white);
}
```

Un alfa por debajo de 255 en el color da un panel translúcido (`0x80FF0000` es azul semitransparente). El coste es el de un dibujo
con zoom: un rectángulo de 100 x 100 gasta 11.500 píxeles. `fillBox` y `frameBox` son lo mismo con un `Rect`; el contorno son
cuatro rectángulos finos. (Tienen nombres distintos de `fillRect` por simplicidad: la biblioteca mantiene una firma por nombre. Consulta el
[README de la biblioteca](examples/lib/README.es.md#convenciones-y-cosas-que-conviene-saber).)

## El presupuesto de píxeles

En cada fotograma la GPU puede dibujar **2.073.600 píxeles** (9 pantallas). Cada orden gasta: un dibujo normal cuesta el ancho x alto
de la región (recortado a la pantalla), por 1,15 si tiene zoom, por 1,25 si está rotado; un `clear_screen` cuesta media
pantalla, **115.200**. Cuando el presupuesto se agota, las órdenes siguientes de ese fotograma **no dibujan nada** (se "descartan"):
no hay ningún error, las cosas simplemente desaparecen, y el presupuesto se recarga en el siguiente fotograma ([asmref](../asmref.es.md#presupuesto-de-píxeles-de-la-gpu)).

Dos programas muestran las dos maneras de toparse con un límite. `pixels.cpp` dibuja grandes bloques translúcidos (con zoom de 5x, 160 x 160, es decir,
29.440 píxeles cada uno) e imprime el coste que espera; el HUD se dibuja **al final**, así que es lo primero que desaparece:

```cpp
    void draw() {
        for (int i = 0; i < count; i++) {
            block.pos = Vec2(80 + (i % 6) * 96, 80 + ((i / 6) % 3) * 100);
            block.draw();
        }
        fillRect(0, 0, 330, 24, 0xFF000000);
        t.draw(8, 2, "BLOCKS");
        t.number(80, 2, count);
        t.draw(140, 2, "PIXELS");
        t.number(220, 2, count * 29440 + 115200);
    }
};
```

La salida de abajo es la salida de todo [`pixels.cpp`](examples/ch10-graphics/pixels.cpp), que se lista aquí completo para que no quede nada sin ver:

<details>
<summary>El programa completo: <code>pixels.cpp</code></summary>

```cpp
// pixels.cpp: quedarse sin píxeles de GPU, no sin ciclos de CPU.  Arriba / Abajo cambian cuántos bloques
// grandes (con zoom de 5x, 160 x 160) translúcidos se dibujan en cada fotograma.  El presupuesto de la GPU es de
// 2.073.600 píxeles; el HUD se dibuja al final, así que es lo primero que desaparece.

#title "Ch 10: running out of pixels"
#version 1.0
#texture Sheet "assets/sheet.png"

#include "../lib/gamelib.hpp"

SpriteSheet sheet(Sheet);

class PixelScene : public Scene {
public:
    Text t;
    Sprite block;
    int count;

    PixelScene() : t(), count(0) {
        block = Sprite(sheet, 2);
        block.setScale(5.0);
        block.tint = 0x30FFFFFF;
    }

    void update() {
        if (game->pad1.repeated(BtnUp, 15, 6))   count += 5;
        if (game->pad1.repeated(BtnDown, 15, 6) && count > 0) count -= 5;
    }

    void draw() {
        for (int i = 0; i < count; i++) {
            block.pos = Vec2(80 + (i % 6) * 96, 80 + ((i / 6) % 3) * 100);
            block.draw();
        }
        fillRect(0, 0, 330, 24, 0xFF000000);
        t.draw(8, 2, "BLOCKS");
        t.number(80, 2, count);
        t.draw(140, 2, "PIXELS");
        t.number(220, 2, count * 29440 + 115200);
    }
};

void main() {
    sheet.defineCentered(2, 64, 0, 32, 32);
    Game game;
    game.run(new PixelScene());
}
```

</details>

![25 bloques y el HUD; después, más bloques de los que caben en el presupuesto: el HUD ha desaparecido](images/ch10-pixels.png)

Con `v32sim --frame-stats=FILE`, la cuenta de píxeles por fotograma de esta ejecución crece exactamente 147.200 por cada 5 bloques
(5 x 29.440), llega a **2.042.108** píxeles con 87 dibujos (los caracteres del HUD también cuentan) y, a partir del siguiente
paso, todos los fotogramas muestran 2.073.600 píxeles con **26 dibujos descartados**: el presupuesto se ha gastado, y se pierden los últimos bloques y todo
el HUD. Esa es la imagen de la derecha.

`budget.cpp` hace lo contrario: muchos sprites *pequeños* (32 x 32, 1.024 píxeles cada uno), 100 más por cada pulsación de Arriba. Las estadísticas
de fotogramas de esa ejecución muestran que el coste por cada 100 sprites crece en 100 x 1.024 = 102.400 píxeles... y en **unos 15.800 ciclos
de CPU**. Eso son 158 ciclos por sprite (la posición `Vec2`, la llamada a `draw()`, las cuatro escrituras de puerto de selección/dibujo). El
presupuesto de CPU de 250.000 ciclos se agota hacia los **1.580 sprites por fotograma**, cuando solo se han gastado 1,73 millones de los 2,07
millones de píxeles: a partir de ahí todos los fotogramas terminan con `b` (presupuesto) en lugar de `w` (espera) en las estadísticas,
y el juego se ralentiza en lugar de descartar dibujos.

| Presupuesto | Por fotograma | Te limita antes cuando |
|---|---:|---|
| píxeles de GPU | 2.073.600 | dibujas cosas grandes o muchas cosas superpuestas (fondos, sprites con zoom, capas translúcidas) |
| ciclos de CPU | 250.000 | dibujas muchas cosas pequeñas (unos 158 ciclos cada una a través de `Sprite::draw`) |

> [!TIP]
> Gasta los píxeles en un fondo que cubra la pantalla *una sola vez* (un borrado son 115.200, un fondo de tiles a pantalla completa
> algo más de 230.400), dibuja los sprites a su tamaño natural cuando puedas (el zoom y la rotación añaden un 15 % y un 25 %), y
> vigila los dos números con `--frame-stats`. En un juego de unos cientos de sprites pequeños, el tiempo de CPU de la *lógica*
> importará mucho antes que la GPU.

## Mapas de tiles

Un nivel hecho de tiles es una cuadrícula de números pequeños, y escribirla a mano en el código fuente cansa pronto. **`#tilemap NOMBRE "nivel.tmx" ["Capa"]`** (requiere v32cxx 20261224-dev o posterior) toma una capa de un mapa de [Tiled](https://www.mapeditor.org) y la convierte en una tabla en la ROM del cartucho, `NOMBRE[y][x]`, con la fila 0 arriba. v32c++ lee el `.tmx` por sí mismo: no hay paso de conversión, y la compilación depende del archivo. El mapa del ejemplo, [`assets/level.tmx`](examples/ch10-graphics/assets/level.tmx), tiene 40 x 12 tiles de 32 x 32 píxeles en dos capas: `scenery` (nubes y arbustos) y `walls` (lo que el jugador no puede atravesar). Su juego de tiles es `assets/tiles.png`, ocho tiles en fila. Puedes editarlo en Tiled o en el editor de mapas de tiles del [IDE de v32emu](../v32emu-ide.es.md).

```cpp
#texture Tiles "assets/tiles.png"
#tilemap Scenery "assets/level.tmx" "scenery"
#tilemap Walls   "assets/level.tmx" "walls"
```

Cada nombre trae además `NOMBRE_WIDTH` y `NOMBRE_HEIGHT` (en tiles) y `NOMBRE_TILE_WIDTH` y `NOMBRE_TILE_HEIGHT` (en píxeles). Sin nombre de capa se obtiene la primera capa de tiles.

> [!IMPORTANT]
> Una celda guarda el número del tile en el juego de tiles, contado desde 0, y **un hueco vacío también es 0**. Deja vacío el primer tile de la imagen, para que ambos signifiquen «nada». Son los números del `tiled2vircon` oficial. Un tile volteado conserva su número y pierde el volteo, con un aviso. Se leen las capas guardadas como CSV, XML o Base64 (sin comprimir, zlib o gzip); los mapas infinitos y la compresión Zstandard, no.

**Un `.vmap` en `#tilemap`.** `#tilemap` también admite un `.vmap`, con el ancho del mapa en tiles detrás del archivo y, si quieres, el alto (necesita v32cxx `20261229-dev` o posterior, y con `--target=v32cc` también v32cc `20261229-dev` o posterior): `#tilemap Walls "obj/walls.vmap" 40 12`. El archivo no contiene más que los números de los tiles, así que el ancho no se puede omitir; `Walls_WIDTH` y `Walls_HEIGHT` quedan definidas, pero no los dos tamaños del tile. Da también el alto: se comprueba, mientras que un ancho equivocado que resulte dividir el número de tiles pasa inadvertido y deforma el mapa. Si tienes el `.tmx`, nombrarlo es más sencillo. Un `tiled2vircon` publicado (hasta la v26.11.05) escribe un `.vmap` defectuoso cuando el Tile Layer Format del mapa es Base64: ponlo en CSV, o convierte con MEDIAtoVIRCON.

La clase `TileMap` del programa guarda un **puntero a la primera celda** y el tamaño, y hace dos trabajos: dibuja los tiles que la pantalla puede ver y responde preguntas de colisión. Un puntero permite que una sola clase sirva para cualquier capa de cualquier tamaño, y evita un coste del destino oficial: allí, cada `NOMBRE[y][x]` del C generado llama a una pequeña función para obtener la dirección de la tabla.

```cpp
// One layer of a map: where its numbers are, and how many columns and rows.
class TileMap {
public:
    const int *cells;     // cols * rows tile numbers, row after row
    int cols;
    int rows;

    TileMap(const int *table, int c, int r) : cells(table), cols(c), rows(r) {}

    int width() const  { return cols * TileSize; }     // in pixels
    int height() const { return rows * TileSize; }

    // Is the point inside a tile?  Everything outside the map counts as solid.
    bool solidAt(int x, int y) const {
        if (x < 0 || y < 0 || x >= width() || y >= height()) return true;
        return cells[y / TileSize * cols + x / TileSize] != 0;
    }

    // Does a box touch a solid tile?  Testing the four corners is enough for a box that
    // is no larger than a tile.
    bool boxHits(int x, int y, int w, int h) const {
        return solidAt(x, y) || solidAt(x + w - 1, y)
            || solidAt(x, y + h - 1) || solidAt(x + w - 1, y + h - 1);
    }

    // Draws the tiles the screen can see; (camX, camY) is the map pixel at its top-left.
    void draw(const SpriteSheet &sheet, int camX, int camY) const {
        int firstCol = camX / TileSize;
        int firstRow = camY / TileSize;
        int lastCol = (camX + screen_width - 1) / TileSize;
        int lastRow = (camY + screen_height - 1) / TileSize;
        if (lastCol >= cols) lastCol = cols - 1;
        if (lastRow >= rows) lastRow = rows - 1;

        select_texture(sheet.texture);
        for (int row = firstRow; row <= lastRow; row++) {
            for (int col = firstCol; col <= lastCol; col++) {
                int tile = cells[row * cols + col];
                if (tile == 0) continue;                  // nothing there
                select_region(tile);                      // region n shows tile n
                draw_region_at(col * TileSize - camX, row * TileSize - camY);
            }
        }
    }
};
```

El bucle de dibujo va directamente al SDK: la textura se selecciona una vez, y cada tile es una región y un dibujo. Solo se visitan las columnas y filas que están en pantalla, como mucho 21 x 12, por grande que sea el mapa. La escena mueve al jugador un eje cada vez y dibuja las dos capas en orden, desplazadas por la cámara:

```cpp
// The camera's position on one axis: the player in the middle, the screen inside the map.
int follow(int player, int screen, int map) {
    int cam = player - screen / 2;
    if (cam > map - screen) cam = map - screen;
    if (cam < 0) cam = 0;
    return cam;
}

class MapScene : public Scene {
public:
    TileMap scenery;
    TileMap walls;
    int x;                // the player's top-left corner, in map pixels
    int y;
    Text t;

    MapScene()
        : scenery(&Scenery[0][0], Scenery_WIDTH, Scenery_HEIGHT),
          walls(&Walls[0][0], Walls_WIDTH, Walls_HEIGHT),
          x(64), y(64), t() {}

    void update() {
        int dx = 3 * game->pad1.dx();
        int dy = 3 * game->pad1.dy();
        // one axis at a time, so that the player can slide along a wall
        if (!walls.boxHits(x + dx, y, PlayerSize, PlayerSize)) x += dx;
        if (!walls.boxHits(x, y + dy, PlayerSize, PlayerSize)) y += dy;
    }

    void draw() {
        int camX = follow(x, screen_width, walls.width());
        int camY = follow(y, screen_height, walls.height());
        scenery.draw(tiles, camX, camY);
        walls.draw(tiles, camX, camY);
        select_region(PlayerTile);
        draw_region_at(x - 4 - camX, y - 4 - camY);       // the tile has a 4 pixel margin
        t.draw(40, 40, "X");
        t.number(60, 40, x);
        t.draw(120, 40, "Y");
        t.number(140, 40, y);
    }
};

void main() {
    // one region per tile, hotspot at its top-left corner
    for (int n = 0; n < 8; n++)
        tiles.define(n, n * TileSize, 0, TileSize, TileSize, 0, 0);
    Game game;
    game.run(new MapScene());
}
```

![tilemap: dos capas, la cámara desplazada, el jugador detenido por una pared](images/ch10-tilemap.png)

La cruceta mueve; la captura se tomó tras andar a la derecha, abajo y otra vez a la derecha, con la cámara 518 píxeles dentro del mapa y el jugador contra una pared. Allí un fotograma cuesta unos 17.700 ciclos de CPU (el 7 % del presupuesto) y 197.696 píxeles. Se compila como los demás:

```sh
v32c++ -o obj/tilemap.c tilemap.cpp && ./Make.sh
```

## Juntándolo todo

El `draw()` de un fotograma es ahora: borrar (lo hace el bucle), dibujar el fondo y los sprites de atrás hacia delante con
`Sprite::draw()`, y luego el texto encima. Las piezas de la biblioteca:

| Clase | Qué contiene | Coste |
|---|---|---|
| `SpriteSheet` | un número de textura | nada: solo define regiones, una vez |
| `Sprite` | textura, región, `Vec2`, escala, ángulo, tinte, fusión | unos 150 ciclos para dibujarlo |
| `Animation` | primera región, cantidad, ticks | unos pocos ciclos por `update()` |
| `Text` | color, escala | unos 80 ciclos por carácter |
| `fillRect` / `fillBox` | nada | 88 ciclos y w x h x 1,15 píxeles |

El [capítulo 11](11-input.es.md) lee el mando que mueve los sprites.

---

← [9. Bucle de juego y escenas](09-game-loop-and-scenes.es.md) · [Índice](README.es.md) · [11. Entrada](11-input.es.md) →
