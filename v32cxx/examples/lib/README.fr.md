[English](README.md) | [Español](README.es.md) | **Français**

# La bibliothèque de jeu (`examples/lib/`)

Une petite bibliothèque de classes C++ pour les jeux Vircon32, écrite pour v32cxx et construite pas à pas dans les
[chapitres 9 à 12](../../09-game-loop-and-scenes.fr.md) du tutoriel. Les trois jeux du tutoriel
([Pong](../../13-tutorial-pong.fr.md), [Snake](../../14-tutorial-snake.fr.md) et
[le scroller](../../15-tutorial-scroller.fr.md)) l'utilisent telle quelle. Elle est **entièrement en en-têtes** (*header-only*) : de simples fichiers `.hpp` que
v32c++ intègre à votre programme, si bien qu'il n'y a rien à compiler ni à lier séparément.

Elle est volontairement petite et simple. Elle est écrite dans le style qu'enseigne la série : des types valeur
(`Vec2`, `Rect`, `Sprite`), des objets qui font le ménage derrière eux, une seule classe de base abstraite avec des fonctions
virtuelles (`Scene`), et aucune astuce. Lisez-la ; elle fait environ 600 lignes en tout.

## L'utiliser

```cpp
// game.cpp, dans un dossier placé à côté de lib/
#include "../lib/gamelib.hpp"       // tout ; ou n'incluez que les en-têtes dont vous avez besoin
```

et compilez comme d'habitude :

```sh
v32c++ -o obj/game.c game.cpp
./Make.sh
```

* **Aucun `-I` n'est nécessaire** : la bibliothèque inclut ses propres fichiers par rapport à elle-même, et les seules autres choses
  qu'elle inclut sont des en-têtes du SDK (`video.h`, `input.h`, `audio.h`, `string.h`, `misc.h`, `math.h`, `time.h`),
  que v32c++ transmet au compilateur C et lit aussi pour les noms qu'ils définissent
  (`color_white`, `screen_width`, ...). Si votre propre programme inclut un en-tête de v32cxx
  (`<v32/memcard.hpp>`, `<v32/memory.hpp>`, ...), v32c++ le trouve à côté de son propre binaire (une copie installée ou
  une arborescence de compilation) ; `-I` ou `V32CXX_INCLUDE` ne servent que pour une copie placée ailleurs.
* **`--silence-unused-args`** n'est pas nécessaire pour la bibliothèque elle-même : un `virtual void enter() {}` vide ne
  provoque plus d'avertissement `argument "this" is not used`. Ajoutez l'option quand un paramètre de *votre* fonction n'est
  jamais lu (une fonction de rappel comme `void onHit(int damage) {}`), ce pour quoi le compilateur Vircon32 avertit toujours ;
  l'option est mémorisée dans le `Make.sh` généré.
* Elle se compile aussi bien avec le `compile` d'origine qu'avec `--compiler=v32cc`.
* Un programme choisit ses textures et ses sons avec les lignes habituelles `#texture` / `#sound` **dans son propre fichier
  source** (les noms des indications, comme `Sheet` et `Blip`, sont les identifiants que vous passez à `SpriteSheet` et à `Sound`).

[`demo/demo.cpp`](demo/demo.cpp) utilise chaque classe une fois : une scène de titre et une scène de jeu, un vaisseau que vous dirigez
avec la croix directionnelle, un orbe animé, un effet sonore sur A et de la musique sur B. Compilez-le avec les deux commandes ci-dessus
dans `demo/` ; `python3 make_assets.py` y régénère ses ressources.

## Ce qu'elle contient

| En-tête | Classes et fonctions | À quoi ça sert |
|---|---|---|
| `vec2.hpp` | `Vec2`, `Rect` | vecteurs 2D et rectangles, avec opérateurs |
| `random.hpp` | `Random` | le générateur matériel de nombres aléatoires |
| `timer.hpp` | `Countdown` | une minuterie comptée en trames |
| `sprite.hpp` | `SpriteSheet`, `Sprite`, `Animation` | textures, régions, dessin, animation |
| `draw.hpp` | `fillRect`, `fillBox`, `frameBox` | rectangles pleins |
| `text.hpp` | `Text` | chaînes et nombres dans la police du BIOS |
| `gamepad.hpp` | `Btn`, `Gamepad` | maintenu / appuyé / relâché, répétition automatique |
| `sound.hpp` | `Sound`, `Music`, `findFreeChannel`, `startOnChannel` | effets et musique en boucle |
| `scene.hpp` | `Scene`, `Game` | la boucle de trames et les écrans d'un jeu |
| `gamelib.hpp` | | inclut tout ce qui précède |

L'interface est résumée ci-dessous ; les chapitres expliquent le matériel et la conception de chaque partie.

### `vec2.hpp`

```cpp
class Vec2 {                          // float x, y (y croît vers le bas)
    Vec2(float px = 0, float py = 0);
    Vec2 operator+(const Vec2 &), operator-(const Vec2 &), operator*(float), operator/(float), operator-();
    void operator+=(const Vec2 &), operator-=(const Vec2 &), operator*=(float);
    bool operator==(const Vec2 &), operator!=(const Vec2 &);
    float dot(const Vec2 &), lengthSquared(), length();
    Vec2 normalized();
};
class Rect {                          // float x, y, w, h : coin supérieur gauche et taille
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
class SpriteSheet {                   // une texture et les régions définies sur elle
    int texture;
    SpriteSheet(int textureId = -1);
    void define(int region, int x, int y, int w, int h, int hotX, int hotY);
    void defineCentered(int region, int x, int y, int w, int h);
    int  defineGrid(int firstRegion, int x, int y, int cellW, int cellH, int cols, int rows);  // renvoie la prochaine région libre
};
class Sprite {                        // un type valeur : copiez-le, gardez-en des tableaux
    int texture, region;  Vec2 pos;  float scaleX, scaleY, angle;   // angle en radians, sens horaire
    int tint;  int blend;  bool visible;                           // tint 0xAABBGGRR ; blend : blending_alpha/add/subtract
    Sprite();  Sprite(const SpriteSheet &, int region);
    void setScale(float);  void flipX();
    void draw() const;                // choisit la moins coûteuse des quatre commandes de dessin du GPU
    Rect bounds(float w, float h) const;
};
class Animation {                     // first, count, ticks, time
    Animation(int firstRegion = 0, int frameCount = 1, int ticksPerFrame = 1);
    void update();  void restart();  int region() const;
};
void fillRect(float x, float y, float w, float h, int color);
void fillBox(const Rect &, int color);
void frameBox(const Rect &, float thickness, int color);
```

Les régions doivent être définies (une fois, au début de `main`) avant que quoi que ce soit ne soit dessiné à partir d'elles. L'argument
de point d'ancrage de `define` est relatif au coin de la région ; la bibliothèque le convertit dans les coordonnées de
texture qu'attend le GPU.

### `text.hpp`

```cpp
class Text {                          // police du BIOS, 10 x 20 pixels par caractère fois l'échelle
    int color;  int scale;            // couleur multiplicative, agrandissement entier
    Text(int color = color_white, int scale = 1);
    int charWidth(), charHeight(), width(const char *s);
    void draw(int x, int y, const char *s);          // '\n' commence une nouvelle ligne
    void drawCentered(int y, const char *s);  void drawRight(int x, int y, const char *s);
    void number(int x, int y, int value);  void numberPadded(int x, int y, int value, int places);
};
```

### `gamepad.hpp`

```cpp
enum Btn { BtnLeft, BtnRight, BtnUp, BtnDown, BtnStart, BtnA, BtnB, BtnX, BtnY, BtnL, BtnR, BtnCount };
class Gamepad {
    Gamepad(int padId = 0);
    void update();                    // lit la manette : une fois par trame (Game le fait pour pad1 et pad2)
    bool held(Btn), pressed(Btn), released(Btn);
    bool repeated(Btn, int delay, int interval);
    int  frames(Btn);                 // le nombre brut de trames, signé
    int  dx(), dy();                  // -1, 0, 1 d'après la croix directionnelle
    bool isConnected;
};
```

### `sound.hpp`

```cpp
enum SoundLayout { MusicChannel = 0, FirstEffectChannel = 1, LastEffectChannel = 15 };
int  findFreeChannel(int first, int last);       // -1 quand tous sont occupés
class Sound {                         // un effet sur les canaux partagés 1..15
    int id;  float volume, speed;
    Sound(int soundId = -1, float volume = 1.0);
    int play();  int playAtSpeed(float);           // le canal utilisé, ou -1
};
class Music {                         // une boucle sur le canal 0
    Music(int soundId = -1, float volume = 1.0);
    void play();  void pause();  void resume();  void stop();  bool playing();
    void setVolume(float);  void setLoopPoints(int startSample, int endSample);
};
```

### `scene.hpp`

```cpp
class Scene {                         // dérivez-en ; redéfinissez update() et draw()
    Game *game;                       // fixé avant enter()
    virtual ~Scene();
    virtual void enter();  virtual void leave();     // facultatives
    virtual void update() = 0;  virtual void draw() = 0;
};
class Game {
    Gamepad pad1, pad2;  Random random;
    int frame;  int cycles;  int background;         // trames exécutées ; cycles CPU de la trame précédente ; couleur d'effacement
    void change(Scene *next, bool owned = true);     // change de scène au début de la trame suivante
    void run(Scene *first, bool owned = true);       // la boucle de trames : ne revient jamais avant quit()
    void quit();
};
```

À chaque trame, `run()` : change de scène si un changement a été demandé, lit les deux manettes, appelle `update()`, efface l'écran,
appelle `draw()`, enregistre le nombre de cycles, appelle `end_frame()`. Une scène passée avec `owned == true` (un `new Scene`)
est supprimée par le jeu quand elle est remplacée.

## Conventions et choses à savoir

* **Nommage** : classes en `PascalCase`, méthodes et champs en `camelCase`, pas de préfixes, `this->` seulement là où il le faut.
  Tout est dans l'espace de noms global. Les noms `Point`, `Channel`, `String`, `Date`, `Keyboard`, `Mouse` et
  `Stopwatch` sont pris par des classes des en-têtes `<v32/...>` (les classes d'un espace de noms gardent leur nom nu
  dans le C généré) : ne les utilisez donc pas pour vos propres classes si vous incluez ces en-têtes.
* **Noms surchargés et arguments `int`** : un argument `int` se convertit aussi en `float` pour un nom surchargé
  (une correspondance exacte l'emporte, puis une promotion, puis une conversion arithmétique), si bien que `Vec2(3, 4)` fonctionne quelle que soit
  la façon dont les constructeurs sont écrits. La bibliothèque garde tout de même un seul constructeur avec des arguments par défaut pour
  `Vec2`, `Rect` et `Sound`, et les rectangles ont `fillRect` (quatre nombres) et `fillBox` (un `Rect`).
* **Pas de membres `static`, de classes imbriquées ni d'énumérations de portée de classe** : v32cxx ne les a pas, donc les constantes sont des
  énumérations de portée de fichier (`MusicChannel`, `BtnA`, ...).
* **Par valeur ou par référence** : `Vec2` et `Rect` peuvent être passés et renvoyés par valeur (v32c++ réécrit cela
  en pointeurs cachés) ; le code qui s'exécute à chaque trame prend `const Vec2 &` pour éviter la copie.
* **État de dessin** : `Sprite::draw` et `Text::draw` rétablissent la teinte (et un sprite son mode de mélange), et chaque
  dessin fixe l'échelle et l'angle dont il a besoin, si bien que rien ne déborde d'un dessin sur le suivant. Ils laissent **la dernière
  texture sélectionnée** ; sélectionnez la texture voulue avant des appels de dessin bruts du SDK.
* **Coût** : la bibliothèque entière avec la démo représente quelques milliers de cycles par trame ; la démo en indique
  environ 4 600 sur les 250 000 de chaque trame (`Game::cycles`).
