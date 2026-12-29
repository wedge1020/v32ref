[English](10-graphics.md) | [Español](10-graphics.es.md) | **Français**

# 10. Graphismes

Le GPU de Vircon32 est simple et strict : il dessine des **rectangles de textures** sur un écran de 640 x 360, rien
d'autre, et il dispose d'un budget fixe de pixels par trame. Ce chapitre explique le modèle (une texture n'est que des pixels ; une
*région* en est un rectangle que votre programme définit à l'exécution), puis construit pas à pas la moitié graphique de la bibliothèque
de jeu : **`SpriteSheet`** (une texture et ses régions), **`Sprite`** (une valeur dessinable avec
position, échelle, rotation, teinte et mélange), **`Animation`**, **`Text`** (la police du BIOS) et
les fonctions d'aide pour les **rectangles**. Il se termine par le budget de pixels et le fait surprenant que les petits sprites épuisent le
*processeur* avant d'épuiser les pixels.

Il vous faut le [chapitre 9](09-game-loop-and-scenes.fr.md) (la boucle de trame et `Scene`). Le matériel est décrit dans toute sa profondeur dans le
[chapitre 8 de v32as](../v32as/08-graphics.fr.md) et dans la [référence de l'assembleur](../asmref.fr.md#textures-et-régions-du-gpu) ; ici,
il est présenté à travers des classes C++. Les programmes se trouvent dans [`examples/ch10-graphics/`](examples/ch10-graphics/) ; leurs
ressources (`assets/sheet.png` et `assets/tiles.png`) sont produites par `make_assets.py`, et la carte `assets/level.tmx`
est écrite à la main. Compilez chacun avec `v32c++ -o obj/NAME.c NAME.cpp && ./Make.sh`.

## Sommaire

- [Textures et régions](#textures-et-régions)
- [Une classe de sprite](#une-classe-de-sprite)
- [Dessiner](#dessiner)
- [Texte](#texte)
- [Rectangles](#rectangles)
- [Le budget de pixels](#le-budget-de-pixels)
- [Cartes de tuiles](#cartes-de-tuiles)
- [Assembler le tout](#assembler-le-tout)

## Textures et régions

Une **texture** est une image d'au plus 1024 x 1024 pixels qui vit dans le GPU, pas dans la RAM. Une cartouche en transporte jusqu'à
256. Vous ne les convertissez jamais à la main : vous nommez le PNG dans le source, et le script de compilation généré
exécute l'outil officiel `png2vircon` ([chapitre 4](04-the-build-pipeline.fr.md#les-directives-de-cartouche) ; les autres formats d'image passent par le convertisseur communautaire [MEDIAtoVIRCON](04-the-build-pipeline.fr.md#autres-formats-de-médias--mediatovircon)) :

```cpp
#texture Sheet "assets/sheet.png"
```

v32c++ transforme le nom en un `#define` contenant le numéro de la texture (0 pour le premier `#texture`, 1 pour le suivant) :
`select_texture(Sheet)` est la façon de la choisir. La texture **-1** est la texture du BIOS, la police propre à la console et quelques
images supplémentaires, toujours présente.

La texture n'est *que des pixels*. Le GPU ne sait pas que votre planche a un vaisseau en haut à gauche : **rien ne peut être
dessiné tant que le programme n'a pas défini de régions**. Une **région** est un rectangle de la texture sélectionnée (coins
inclus), plus un **point d'ancrage** (*hotspot*) : le point de la région qui est placé à la position de dessin. Chaque texture a ses
propres 4 096 régions, une région d'une texture de cartouche n'a aucun contenu au démarrage, et en définir une revient à écrire six
nombres dans des ports du GPU. Le SDK l'enveloppe :

```cpp
select_texture( Sheet );
select_region( 0 );                          // région 0 de CETTE texture
define_region( 0, 0, 31, 31, 16, 16 );       // x min, y min, x max, y max, x du point d'ancrage, y du point d'ancrage
```

> [!IMPORTANT]
> Le point d'ancrage est donné en **coordonnées de texture**, pas relativement à la région. Une région en (64, 0) dont le point d'ancrage
> doit être son centre a besoin du point d'ancrage (80, 16), pas (16, 16). Avec la mauvaise valeur, l'image est dessinée décalée de
> la différence, mise à l'échelle par le zoom, ce qui est un bogue déroutant pour toutes les régions sauf la première de la planche (dont le
> coin est à l'origine). Le `SpriteSheet::define` de la bibliothèque prend le point d'ancrage **relativement à la région** et fait
> l'addition pour vous.

Les numéros de région sont choisis par vous. Une habitude pratique est une seule `enum` de noms de régions :

```cpp
enum Regions { Ship, Glow, Block, Gem, OrbFirst, ShipCorner = 20, TileFirst = 30 };
```

## Une classe de sprite

`SpriteSheet` est la comptabilité des textures et des régions. Elle mémorise le numéro de texture et définit les régions, une par une
ou sous forme de grille :

```cpp
class SpriteSheet {
public:
    int texture;          // le numéro donné par une indication « #texture »

    SpriteSheet(int textureId = -1) : texture(textureId) {}

    // Une région : pixels (x, y) à (x + w - 1, y + h - 1).  Le point d'ancrage est donné RELATIVEMENT au
    // coin supérieur gauche de la région (hotX, hotY) ; le GPU le veut en coordonnées de TEXTURE, donc ceci ajoute
    // (x, y) avant d'appeler define_region().
    void define(int region, int x, int y, int w, int h, int hotX, int hotY) {
        select_texture(texture);
        select_region(region);
        define_region(x, y, x + w - 1, y + h - 1, x + hotX, y + hotY);
    }

    // Une région dont le point d'ancrage est son centre : elle est dessinée autour du point que vous donnez.
    void defineCentered(int region, int x, int y, int w, int h) {
        define(region, x, y, w, h, w / 2, h / 2);
    }

    // Une grille de cellules égales, numérotées ligne par ligne à partir de firstRegion, point d'ancrage au centre
    // de chaque cellule.  Renvoie le prochain numéro de région inutilisé, pour que les grilles puissent se suivre.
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

Tout est une fonction membre ordinaire avec de simples entiers : rien à détruire, rien de caché. Un `SpriteSheet sheet(Sheet);`
en **portée fichier** est construit au démarrage de `main()`, puis `main()` définit les régions une fois. Voici
le programme `regions.cpp`, qui définit les mêmes pixels deux fois avec deux points d'ancrage différents :

```cpp
void main() {
    // Une région est définie une fois, avant que quoi que ce soit n'en soit dessiné.
    sheet.defineCentered(Ship, 0, 0, 32, 32);            // point d'ancrage au milieu
    sheet.define(ShipCorner, 0, 0, 32, 32, 0, 0);        // les mêmes pixels, point d'ancrage en haut à gauche
    sheet.defineCentered(Glow, 32, 0, 32, 32);
    sheet.defineCentered(Block, 64, 0, 32, 32);
    sheet.defineCentered(Gem, 96, 0, 32, 32);
    sheet.defineGrid(OrbFirst, 128, 0, 32, 32, 4, 1);    // régions 4, 5, 6, 7
    sheet.defineGrid(TileFirst, 0, 32, 16, 16, 8, 1);    // régions 30 .. 37

    Game game;
    game.run(new RegionScene());
}
```

et dessine le vaisseau sur un réticule avec chacune, puis les bandes d'orbes et de tuiles créées par `defineGrid` :

```cpp
class RegionScene : public Scene {
public:
    Text t;
    RegionScene() : t() {}
    void update() {}

    void draw() {
        // un réticule en (120, 120) et en (120, 260) : le point de dessin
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

        // chaque région de la grille sur une ligne (l'orbe), puis les tuiles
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

![régions : deux points d'ancrage, deux grilles ; et les modes de dessin de la section suivante](images/ch10-regions-draw.png)

Dans la moitié gauche, le réticule rouge est la position de dessin. Avec le point d'ancrage au milieu de la région, le vaisseau
est *centré* sur la croix ; avec le point d'ancrage en haut à gauche, la croix est au coin du vaisseau. Choisissez le point d'ancrage
selon ce que vous voudrez faire du sprite : un point d'ancrage centré pour les choses qui tournent ou qui sont placées par leur
milieu ; un point d'ancrage aux pieds ou dans un coin pour les personnages qui se tiennent sur le sol.

Vient ensuite la chose dessinable elle-même. Un `Sprite` est un **type valeur** : une texture, une région, une position `Vec2`, une échelle et
un angle, une teinte et un mode de mélange. Une dizaine de mots, pas de destructeur, vous pouvez donc le copier, en garder des tableaux et créer
des temporaires librement (`Sprite s(sheet, Ship);`) :

```cpp
class SpriteSheet {
public:
    int texture;          // le numéro donné par une indication « #texture »

    SpriteSheet(int textureId = -1) : texture(textureId) {}

    // Une région : pixels (x, y) à (x + w - 1, y + h - 1).  Le point d'ancrage est donné RELATIVEMENT au
    // coin supérieur gauche de la région (hotX, hotY) ; le GPU le veut en coordonnées de TEXTURE, donc ceci ajoute
    // (x, y) avant d'appeler define_region().
    void define(int region, int x, int y, int w, int h, int hotX, int hotY) {
        select_texture(texture);
        select_region(region);
        define_region(x, y, x + w - 1, y + h - 1, x + hotX, y + hotY);
    }

    // Une région dont le point d'ancrage est son centre : elle est dessinée autour du point que vous donnez.
    void defineCentered(int region, int x, int y, int w, int h) {
        define(region, x, y, w, h, w / 2, h / 2);
    }

    // Une grille de cellules égales, numérotées ligne par ligne à partir de firstRegion, point d'ancrage au centre
    // de chaque cellule.  Renvoie le prochain numéro de région inutilisé, pour que les grilles puissent se suivre.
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

// Une chose dessinable : une texture, une région, une position et les paramètres de dessin.  C'est un type
// valeur (une dizaine de mots) : copiez-le, gardez-en des tableaux, mettez-le dans un autre objet.
class Sprite {
public:
    int texture;
    int region;
    Vec2 pos;             // où le point d'ancrage de la région arrive à l'écran
    float scaleX;
    float scaleY;
    float angle;          // radians ; positif tourne dans le sens HORAIRE à l'écran
    int tint;             // couleur de multiplication, 0xAABBGGRR ; le blanc laisse les pixels inchangés
    int blend;            // blending_alpha, blending_add ou blending_subtract
    bool visible;

    Sprite()
        : texture(-1), region(0), pos(), scaleX(1.0), scaleY(1.0), angle(0.0),
          tint(color_white), blend(blending_alpha), visible(true) {}

    Sprite(const SpriteSheet &sheet, int regionId)
        : texture(sheet.texture), region(regionId), pos(), scaleX(1.0), scaleY(1.0),
          angle(0.0), tint(color_white), blend(blending_alpha), visible(true) {}

    void setScale(float s)   { scaleX = s; scaleY = s; }
    void flipX()             { scaleX = -scaleX; }

    // Dessine le sprite.  Le GPU a quatre commandes de dessin (simple, agrandi, pivoté, roto-zoomé)
    // de coûts différents, donc on choisit la moins chère qui fait le travail.  L'état de dessin qu'elle
    // modifie (teinte, mélange) est remis au neutre, pour que le sprite suivant n'en hérite pas.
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

    // Un rectangle (en pixels d'écran) de la taille d'une région w par h autour du point d'ancrage, pour
    // les tests de collision.  Exact seulement pour les régions dont le point d'ancrage est le centre.
    Rect bounds(float w, float h) const {
        return Rect(pos.x - w * scaleX / 2.0, pos.y - h * scaleY / 2.0, w * scaleX, h * scaleY);
    }
};
```

Deux choix de conception méritent d'être vus. D'abord, un sprite stocke le **numéro de texture et le numéro de région**, pas un pointeur vers sa
planche : une copie d'un sprite reste valide quoi qu'il arrive à l'objet planche, et le sprite se suffit à lui-même
pour être dessiné. Ensuite, `draw()` choisit **la moins chère des quatre commandes du GPU** pour ce que demande le sprite, et remet
au neutre l'état qu'elle a modifié, de sorte que la teinte d'un sprite ne déborde jamais sur le suivant.

`Animation` choisit la région au fil du temps. Elle ne possède aucune image, seulement l'arithmétique : `count` régions consécutives
à partir de `first`, chacune affichée pendant `ticks` trames du jeu :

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

Vous appelez `update()` une fois par trame et copiez le résultat dans le sprite (`orb.region = spin.region();`). La démo
de [`lib/demo`](examples/lib/demo/demo.cpp) fait exactement cela pour une orbe à quatre images.

## Dessiner

Dessiner une région, c'est : sélectionner la texture et la région, fixer la position, émettre une commande. Le point d'ancrage arrive à la
position, en pixels d'écran depuis le coin supérieur gauche, **y croissant vers le bas** (l'écran fait 640 x 360 ; les parties qui en sortent sont
rognées, donc des sprites partiellement hors de l'écran ne posent aucun problème). Il y a quatre commandes, et l'échelle et l'angle sont des registres
du GPU séparés, que la commande utilise ou non :

| Fonction du SDK | Utilise | Coût supplémentaire |
|---|---|---|
| `draw_region_at(x, y)` | position | aucun |
| `draw_region_zoomed_at(x, y)` | + échelle | +15 % des pixels |
| `draw_region_rotated_at(x, y)` | + angle | +25 % |
| `draw_region_rotozoomed_at(x, y)` | + les deux | les deux |

Les valeurs persistent jusqu'à ce que vous les changiez, c'est pourquoi `Sprite::draw` fixe ce dont il a besoin à chaque fois. L'échelle est un
flottant par axe : 1.0 pour la taille naturelle, 2.0 pour le double, et une **échelle négative produit un miroir** de cet axe (`flipX()` retourne un personnage
autour de son point d'ancrage). L'angle est en **radians** et **le matériel tourne dans le sens horaire**, car y croît vers le bas.
`sprites.cpp` dessine un vaisseau (une image qui pointe vers le *haut*) dans chaque mode :

```cpp
class DrawScene : public Scene {
public:
    Text t;
    float spin;
    DrawScene() : t(), spin(0.0) {}

    void update() { spin += 0.03; if (spin > 6.2832) spin -= 6.2832; }

    void draw() {
        Sprite s(sheet, Ship);

        s.pos = Vec2(60, 80);   s.draw();                         // simple
        s.pos = Vec2(160, 80);  s.setScale(2.0); s.draw();        // agrandi
        s.pos = Vec2(260, 80);  s.scaleX = 2.0; s.scaleY = 0.6; s.draw();   // étiré
        s.setScale(1.0);
        s.pos = Vec2(360, 80);  s.angle = 1.5708; s.draw();       // un quart de tour : pointe vers la droite
        s.pos = Vec2(460, 80);  s.angle = spin; s.setScale(1.5); s.draw();    // roto-zoomé
        t.draw(30, 130, "plain  x2  stretch  90 deg  spinning");

        Sprite b(sheet, Block);
        b.pos = Vec2(60, 220);   b.tint = color_red;    b.draw();
        b.pos = Vec2(110, 220);  b.tint = color_green;  b.draw();
        b.pos = Vec2(160, 220);  b.tint = 0x80FFFFFF;   b.draw();   // à moitié transparent
        t.draw(30, 250, "tints");

        fillRect(300, 190, 280, 80, color_darkgray);
        Sprite g(sheet, Glow);
        g.pos = Vec2(340, 230);  g.draw();                        // mélange alpha : une tache douce
        g.pos = Vec2(420, 230);  g.blend = blending_add; g.draw();
        g.pos = Vec2(500, 230);  g.blend = blending_add; g.tint = color_orange; g.draw();
        t.draw(300, 280, "alpha  add  add+orange");
    }
};
```

(Le miroir est invisible sur ce vaisseau symétrique, c'est pourquoi l'exemple l'étire à la place ; un vaisseau qui pointe
vers la gauche ou la droite montre immédiatement l'effet de `flipX()`.) La rotation de 1,5708 radian (un quart de tour) fait passer la flèche
de « pointe vers le haut » à « pointe vers la droite » : sens horaire. Si vous orientez un sprite avec `atan2(dy, dx)` (l'angle depuis l'axe +x vers +y,
qui à l'écran est aussi le sens horaire), une image dessinée en pointant vers la **droite** n'a besoin d'aucune correction, et une image pointant vers le **haut**
a besoin de `+ pi/2`.

**Teinte.** `set_multiply_color` multiplie chaque texel par une couleur (`0xAABBGGRR` : alpha d'abord, puis bleu, vert,
rouge, donc `color_red` vaut `0xFF0000FF`). Le blanc ne change rien. Dessinez des graphismes blancs et teintez-les pour obtenir plusieurs couleurs à partir d'une seule
image : les trois blocs de la capture d'écran sont une seule image. L'octet alpha de la teinte rend le sprite translucide.

**Mélange.** Le mode par défaut `blending_alpha` mélange selon l'alpha du texel. `blending_add` ajoute la couleur à ce qui est déjà à
l'écran (lumière, étincelles, explosions) et `blending_subtract` assombrit. Le sprite de halo doux de l'image a un alpha qui décroît
jusqu'à zéro sur son bord : avec le mélange alpha, c'est une douce tache grise ; avec l'addition, il brille ; et teinté en orange, c'est une flamme.
Le mélange s'applique à tout ce qui est dessiné ensuite, c'est pourquoi `Sprite::draw` le rétablit.

**L'ordre de dessin** est l'ordre des appels : ce que vous dessinez plus tard est au-dessus. Il n'y a pas de tampon de profondeur ni d'autres
couches que votre propre ordre de dessin.

## Texte

La texture du BIOS contient une police dont **le numéro de région est le code du caractère**, chaque glyphe faisant 10 x 20 pixels. Afficher du texte,
c'est donc : sélectionner la texture -1, puis pour chaque caractère sélectionner la région égale à son code, la dessiner, avancer x
de 10. Le `print_at` du SDK fait exactement cela, mais ne peut ni teinter ni agrandir le texte. `Text` est la même boucle avec une couleur
et une échelle entière :

```cpp
class Text {
public:
    int color;        // couleur de multiplication des glyphes (la police est blanche)
    int scale;        // agrandissement entier : 1 = 10 x 20 pixels par caractère

    Text(int textColor = color_white, int textScale = 1) : color(textColor), scale(textScale) {}

    int charWidth() const  { return bios_character_width * scale; }
    int charHeight() const { return bios_character_height * scale; }
    int width(const char *s) const { return strlen(s) * bios_character_width * scale; }

    // Dessine s avec son coin supérieur gauche en (x, y).  Un '\n' commence une nouvelle ligne en dessous.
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

    // La même chose, centrée sur la colonne du milieu de l'écran.
    void drawCentered(int y, const char *s) const {
        draw((screen_width - width(s)) / 2, y, s);
    }

    // La même chose, se terminant en x (alignée à droite).
    void drawRight(int x, int y, const char *s) const {
        draw(x - width(s), y, s);
    }

    // Un entier en décimal.
    void number(int x, int y, int value) const {
        char digits[16];
        itoa(value, digits, 10);
        draw(x, y, digits);
    }
    ...
};
```

Les chaînes sont des suites de mots terminées par zéro, un caractère par mot (le `char` de Vircon32 est un mot entier), et un
`"literal"` est converti pour vous ; `const char *` est simplement un pointeur vers ces mots. `number()` formate un entier avec l'`itoa`
du SDK dans un petit tampon local ; `numberPadded()` ajoute des zéros en tête pour les scores.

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

La sortie ci-dessous est celle de l'ensemble de [`sprites.cpp`](examples/ch10-graphics/sprites.cpp), reproduit ici en entier pour que rien n'en reste caché :

<details>
<summary>Le programme entier : <code>sprites.cpp</code></summary>

```cpp
// sprites.cpp : les modes de dessin de Sprite : simple, agrandi, étiré, pivoté, roto-zoomé,
// teinté, et mélange additif.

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

        s.pos = Vec2(60, 80);   s.draw();                         // simple
        s.pos = Vec2(160, 80);  s.setScale(2.0); s.draw();        // agrandi
        s.pos = Vec2(260, 80);  s.scaleX = 2.0; s.scaleY = 0.6; s.draw();   // étiré
        s.setScale(1.0);
        s.pos = Vec2(360, 80);  s.angle = 1.5708; s.draw();       // un quart de tour : pointe vers la droite
        s.pos = Vec2(460, 80);  s.angle = spin; s.setScale(1.5); s.draw();    // roto-zoomé
        t.draw(30, 130, "plain  x2  stretch  90 deg  spinning");

        Sprite b(sheet, Block);
        b.pos = Vec2(60, 220);   b.tint = color_red;    b.draw();
        b.pos = Vec2(110, 220);  b.tint = color_green;  b.draw();
        b.pos = Vec2(160, 220);  b.tint = 0x80FFFFFF;   b.draw();   // à moitié transparent
        t.draw(30, 250, "tints");

        fillRect(300, 190, 280, 80, color_darkgray);
        Sprite g(sheet, Glow);
        g.pos = Vec2(340, 230);  g.draw();                        // mélange alpha : une tache douce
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

![Text : échelles, couleurs, alignement, un score complété par des zéros](images/ch10-text.png)

La police a des lettres minuscules, les chiffres, la ponctuation et des caractères de dessin de cadres ([police du BIOS](../asmref.fr.md#police-du-bios)). Le coût est
d'environ 80 cycles CPU par caractère (mesuré au [chapitre 9](09-game-loop-and-scenes.fr.md#le-budget-de-cycles)) : une poignée de lignes d'état ne coûte
rien, une page de texte à chaque trame, si. Un glyphe coûte aussi des pixels du GPU : 200 pour un simple caractère de 10 x 20, davantage pour les
caractères agrandis.

## Rectangles

Il n'y a pas de commande « remplir un rectangle », mais la texture du BIOS a la région **256** : un **unique pixel blanc** avec son
point d'ancrage dans son coin supérieur gauche. Dessinez-le agrandi de (w, h) et il couvre exactement un rectangle de w x h, et la couleur de multiplication
le peint. C'est tout ce que fait `fillRect` :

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

Un alpha inférieur à 255 dans la couleur donne un panneau translucide (`0x80FF0000` est un bleu à moitié transparent). Le coût est celui d'un dessin
agrandi : un rectangle de 100 x 100 dépense 11 500 pixels. `fillBox` et `frameBox` font la même chose avec un `Rect` ; le contour est fait de
quatre rectangles fins. (Ils ont des noms différents de `fillRect` par simplicité : la bibliothèque garde une seule signature par nom. Voir le
[README de la bibliothèque](examples/lib/README.fr.md#conventions-et-choses-à-savoir).)

## Le budget de pixels

À chaque trame, le GPU peut dessiner **2 073 600 pixels** (9 écrans). Chaque commande en dépense : un dessin simple coûte la largeur x la hauteur
de la région (rognée à l'écran), multipliée par 1,15 si elle est agrandie, par 1,25 si elle est pivotée ; un `clear_screen` coûte la moitié
d'un écran, **115 200**. Quand le budget est épuisé, les commandes suivantes de cette trame **ne dessinent rien** (elles sont « abandonnées ») :
il n'y a aucune erreur, les choses disparaissent simplement, et le budget est rechargé à la trame suivante ([asmref](../asmref.fr.md#budget-de-pixels-du-gpu)).

Deux programmes montrent les deux façons d'atteindre une limite. `pixels.cpp` dessine de grands blocs translucides (agrandis 5 fois, 160 x 160, soit
29 440 pixels chacun) et affiche le coût qu'il prévoit ; l'interface (HUD) est dessinée **en dernier**, c'est donc la première chose à disparaître :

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

La sortie ci-dessous est celle de l'ensemble de [`pixels.cpp`](examples/ch10-graphics/pixels.cpp), reproduit ici en entier pour que rien n'en reste caché :

<details>
<summary>Le programme entier : <code>pixels.cpp</code></summary>

```cpp
// pixels.cpp : épuiser les pixels du GPU, pas les cycles CPU.  Haut / Bas modifient le nombre de grands
// blocs translucides (agrandis 5 fois, 160 x 160) dessinés à chaque trame.  Le budget du GPU est de
// 2 073 600 pixels ; le HUD est dessiné en dernier, c'est donc la première chose à disparaître.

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

![25 blocs et le HUD ; puis plus de blocs que le budget ne le permet : le HUD a disparu](images/ch10-pixels.png)

Sous `v32sim --frame-stats=FILE`, le nombre de pixels par trame de cette exécution augmente d'exactement 147 200 tous les 5 blocs
(5 x 29 440), atteint **2 042 108** pixels avec 87 dessins (les caractères du HUD comptent aussi), et à partir du palier
suivant, chaque trame affiche 2 073 600 pixels avec **26 dessins abandonnés** : le budget est dépensé, les derniers blocs et tout
le HUD sont perdus. C'est l'image de droite.

`budget.cpp` fait l'inverse : beaucoup de *petits* sprites (32 x 32, 1 024 pixels chacun), 100 de plus à chaque appui sur Haut. Les
statistiques de trame de cette exécution montrent que le coût par tranche de 100 sprites augmente de 100 x 1 024 = 102 400 pixels... et d'**environ 15 800 cycles
CPU**. Cela fait 158 cycles par sprite (la position `Vec2`, l'appel à `draw()`, les quatre écritures de ports pour sélectionner et dessiner). Le
budget CPU de 250 000 cycles est épuisé à environ **1 580 sprites par trame**, alors que seulement 1,73 million des 2,07
millions de pixels ont été dépensés : après cela, chaque trame se termine par `b` (budget) au lieu de `w` (wait) dans les statistiques,
et le jeu ralentit au lieu d'abandonner des dessins.

| Budget | Par trame | Vous limite d'abord quand vous |
|---|---:|---|
| pixels du GPU | 2 073 600 | dessinez des choses grandes ou nombreuses qui se chevauchent (arrière-plans, sprites agrandis, couches translucides) |
| cycles CPU | 250 000 | dessinez beaucoup de petites choses (environ 158 cycles chacune via `Sprite::draw`) |

> [!TIP]
> Dépensez les pixels pour un arrière-plan qui couvre l'écran *une seule fois* (un effacement coûte 115 200, un arrière-plan en tuiles plein écran un
> peu plus de 230 400), dessinez les sprites à leur taille naturelle quand vous le pouvez (le zoom et la rotation ajoutent 15 % et 25 %), et
> surveillez les deux nombres avec `--frame-stats`. Dans un jeu de quelques centaines de petits sprites, le temps CPU de la *logique*
> comptera bien avant le GPU.

## Cartes de tuiles

Un niveau fait de tuiles est une grille de petits nombres, et l'écrire à la main dans le source lasse vite. **`#tilemap NOM "niveau.tmx" ["Calque"]`** (nécessite v32cxx 20261224-dev ou plus récent) prend un calque d'une carte [Tiled](https://www.mapeditor.org) et en fait une table dans la ROM de la cartouche, `NOM[y][x]`, la ligne 0 en haut. v32c++ lit lui-même le `.tmx` : il n'y a pas d'étape de conversion, et la construction dépend du fichier. La carte de l'exemple, [`assets/level.tmx`](examples/ch10-graphics/assets/level.tmx), compte 40 x 12 tuiles de 32 x 32 pixels sur deux calques : `scenery` (nuages et buissons) et `walls` (ce que le joueur ne peut pas traverser). Son jeu de tuiles est `assets/tiles.png`, huit tuiles en ligne. Vous pouvez la modifier dans Tiled ou dans l'éditeur de cartes de tuiles de l'[IDE de v32emu](../v32emu-ide.fr.md).

```cpp
#texture Tiles "assets/tiles.png"
#tilemap Scenery "assets/level.tmx" "scenery"
#tilemap Walls   "assets/level.tmx" "walls"
```

Chaque nom apporte aussi `NOM_WIDTH` et `NOM_HEIGHT` (en tuiles) et `NOM_TILE_WIDTH` et `NOM_TILE_HEIGHT` (en pixels). Sans nom de calque, vous obtenez le premier calque de tuiles.

> [!IMPORTANT]
> Une case contient le numéro de la tuile dans le jeu de tuiles, compté à partir de 0, et **une place vide vaut aussi 0**. Laissez vide la première tuile de l'image, pour que les deux signifient « rien ». Ce sont les numéros du `tiled2vircon` officiel. Une tuile retournée garde son numéro et perd le retournement, avec un avertissement. Les calques enregistrés en CSV, XML ou Base64 (brut, zlib ou gzip) sont lus ; les cartes infinies et la compression Zstandard ne le sont pas.

**Un `.vmap` dans `#tilemap`.** `#tilemap` accepte aussi un `.vmap`, avec la largeur de la carte en tuiles après le fichier et, au choix, sa hauteur (demande v32cxx `20261229-dev` ou plus récent, et avec `--target=v32cc` aussi v32cc `20261229-dev` ou plus récent) : `#tilemap Walls "obj/walls.vmap" 40 12`. Le fichier ne contient que les numéros des tuiles : la largeur est donc obligatoire ; `Walls_WIDTH` et `Walls_HEIGHT` sont définies, mais pas les deux tailles d'une tuile. Donnez aussi la hauteur : elle est vérifiée, alors qu'une largeur fausse qui divise le nombre de tuiles passe inaperçue et déforme la carte. Si vous avez le `.tmx`, le nommer est plus simple. Un `tiled2vircon` publié (jusqu'à la v26.11.05) écrit un `.vmap` défectueux quand le Tile Layer Format de la carte est Base64 : mettez-le en CSV, ou convertissez avec MEDIAtoVIRCON.

La classe `TileMap` du programme conserve un **pointeur vers la première case** et les dimensions, et fait deux choses : elle dessine les tuiles que l'écran peut voir et répond aux questions de collision. Un pointeur permet à une seule classe de servir n'importe quel calque de n'importe quelle taille, et évite un coût de la cible d'origine : là, chaque `NOM[y][x]` du C généré appelle une petite fonction pour obtenir l'adresse de la table.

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

La boucle de dessin s'adresse directement au SDK : la texture est sélectionnée une fois, et chaque tuile coûte une région et un dessin. Seules les colonnes et les lignes à l'écran sont parcourues, au plus 21 x 12, quelle que soit la taille de la carte. La scène déplace le joueur un axe à la fois et dessine les deux calques dans l'ordre, décalés par la caméra :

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

![tilemap : deux calques, la caméra décalée, le joueur arrêté par un mur](images/ch10-tilemap.png)

La croix directionnelle déplace le joueur ; la capture a été prise après avoir marché à droite, en bas puis encore à droite, avec la caméra avancée de 518 pixels dans la carte et le joueur contre un mur. À cet endroit, une image coûte environ 17 700 cycles CPU (7 % du budget) et 197 696 pixels. Elle se construit comme les autres :

```sh
v32c++ -o obj/tilemap.c tilemap.cpp && ./Make.sh
```

## Assembler le tout

Le `draw()` d'une trame, c'est désormais : effacer (la boucle s'en charge), dessiner l'arrière-plan et les sprites de l'arrière vers l'avant avec
`Sprite::draw()`, puis le texte par-dessus. Les pièces de la bibliothèque :

| Classe | Ce qu'elle contient | Coûts |
|---|---|---|
| `SpriteSheet` | un numéro de texture | rien : elle ne fait que définir les régions, une fois |
| `Sprite` | texture, région, `Vec2`, échelle, angle, teinte, mélange | environ 150 cycles pour le dessiner |
| `Animation` | première région, nombre, ticks | quelques cycles par `update()` |
| `Text` | couleur, échelle | environ 80 cycles par caractère |
| `fillRect` / `fillBox` | rien | 88 cycles et w x h x 1,15 pixels |

Le [chapitre 11](11-input.fr.md) lit la manette qui déplace les sprites.

---

← [9. Boucle de jeu et scènes](09-game-loop-and-scenes.fr.md) · [Index](README.fr.md) · [11. Entrées](11-input.fr.md) →
