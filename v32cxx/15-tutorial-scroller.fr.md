[English](15-tutorial-scroller.md) | [Español](15-tutorial-scroller.es.md) | **Français**

# 15. Tutoriel : un scroller

Voici le troisième et le plus grand jeu de la série : un petit jeu de tir à défilement horizontal appelé *Starfall*. Un
vaisseau survole un terrain qui défile, devant deux couches d'arrière-plan en parallaxe, et abat des drones et des chars
qui arrivent selon une table de vagues. Il a une caméra, une carte de tuiles, une hiérarchie d'entités avec des
`update()` et `draw()` virtuelles, des réserves d'objets, une musique et des effets sonores, un écran titre, deux
niveaux et un écran de fin de partie.

C'est le jeu où le C++ montre ce qu'il vaut. [Pong](13-tutorial-pong.fr.md) et [Snake](14-tutorial-snake.fr.md)
tiennent en quelques classes ; ici, c'est la *structure* qui compte : une interface `Entity` que la boucle de trame
appelle sans savoir ce qu'il y a derrière, un objet `World` dont la durée de vie est celle d'un niveau, des réserves qui
n'allouent jamais rien pendant que le jeu tourne, et des niveaux qui sont des données. Ce n'est pas un portage des
scrollers en [Lua](../v32lua/12-tutorial-scroller.fr.md) ou en [assembleur](../v32as/13-tutorial-scroller.fr.md) : le
jeu est du même genre, mais la conception est celle qui convient aux classes. Il vous faut les chapitres
[6](06-classes-and-objects.fr.md) à [9](09-game-loop-and-scenes.fr.md) (classes, `virtual`, réserves, scènes) et
[10](10-graphics.fr.md) à [12](12-sound.fr.md) (les `Sprite`, `Gamepad`, `Sound` et `Music` de la bibliothèque de jeu).
Le jeu terminé se trouve dans [`examples/scroller/`](examples/scroller/) et chaque étape ci-dessous est un programme
complet dans [`examples/scroller/steps/`](examples/scroller/steps/).

> [!NOTE]
> Tout ce qui suit a été compilé avec v32cxx `20270101-release` (aucun avertissement de v32c++, et du `compile` d'origine
> seulement l'inoffensif `variable "Layer_vtable_instance" is not used`, la vtable de la classe abstraite `Layer` ; le jeu se compile aussi avec `--compiler=v32cc`), lancé dans v32sim `20270101-release` avec des entrées scriptées,
> et mesuré là. Les captures d'écran et tous les nombres viennent de ces exécutions.

## Sommaire

- [Le plan](#le-plan)
- [Mémoire : un niveau, une seule allocation](#mémoire--un-niveau-une-seule-allocation)
- [Étape 1 : une caméra et des couches en parallaxe](#étape-1--une-caméra-et-des-couches-en-parallaxe)
- [Étape 2 : le terrain à partir d'une carte de tuiles](#étape-2--le-terrain-à-partir-dune-carte-de-tuiles)
- [Étape 3 : les entités, une réserve, le vaisseau](#étape-3--les-entités-une-réserve-le-vaisseau)
- [Étape 4 : ennemis, vagues et collisions](#étape-4--ennemis-vagues-et-collisions)
- [Étape 5 : son, scènes et niveaux](#étape-5--son-scènes-et-niveaux)
- [Mesurer le budget d'une trame](#mesurer-le-budget-dune-trame)
- [Le listing complet](#le-listing-complet)
- [Compilez-le](#compilez-le)
- [Idées pour aller plus loin](#idées-pour-aller-plus-loin)

## Le plan

**La forme du programme.** Cinq idées, chacune une classe ou deux :

1. **`Entity` est l'interface unique.** Tout ce qui bouge (le vaisseau, les tirs, les ennemis, les explosions)
   en dérive et redéfinit `update()` ; la plupart héritent de `draw()`. Le monde les appelle par un pointeur
   sur `Entity` et ne demande jamais de quel type il s'agit : c'est l'appel virtuel du
   [chapitre 7](07-inheritance-and-virtual.fr.md#fonctions-virtuelles).
2. **`Pool` plutôt que `new`.** Les tirs et les ennemis apparaissent et disparaissent des dizaines de fois par seconde.
   Chaque type a un tableau fixe d'objets construits une seule fois ; une réserve fournit un emplacement qui n'est pas
   `alive` et le reprend quand l'entité meurt. Rien n'est alloué ni libéré pendant que le jeu tourne
   ([chapitre 8](08-memory.fr.md#réserves-dobjets)).
3. **`World` possède un niveau.** La caméra, les couches, le terrain et *toutes* les entités sont membres d'un seul
   objet. Un niveau, c'est un `new` ; le quitter, c'est un `delete`, qui exécute les destructeurs de tout le reste
   (le RAII à l'échelle d'un niveau). « Recommencer », c'est « en créer un autre ».
4. **`Layer` est l'interface de l'arrière-plan.** Une image en parallaxe et la carte de tuiles sont toutes deux des
   `Layer` avec une fonction virtuelle `draw(camera)` ; le monde dessine ses trois couches dans une boucle.
5. **Les niveaux sont des données.** La carte de tuiles est une liste de chaînes et les ennemis viennent d'une table
   d'enregistrements `Wave`. Rien dans le code ne nomme un niveau en particulier.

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

(`*` signale une fonction virtuelle.) La trame est celle du [chapitre 9](09-game-loop-and-scenes.fr.md#le-modèle-de-trame) :
le `Game::run` de la bibliothèque lit les manettes, appelle l'`update()` de la scène courante, efface l'écran, appelle
`draw()` et termine la trame. La scène de jeu transmet les deux à son `World` :

```mermaid
flowchart TD
    A["Game::run : manettes, scene->update()"] --> B["PlayScene::update"]
    B --> C["World::update"]
    C --> C1["la caméra avance ; spawnWaves()"]
    C1 --> C2["ship.update() ; chaque réserve : update() sur chaque entité vivante"]
    C2 --> C3["collide() : tirs contre ennemis, vaisseau contre tout"]
    A --> D["clear_screen ; PlayScene::draw"]
    D --> E["World::draw : couches du fond vers l'avant, puis chaque réserve, le vaisseau, le HUD"]
    E --> F["end_frame()"]
```

**Coordonnées.** Le niveau est plus large que l'écran (4 000 pixels, l'écran en montre 640). Tout ce qui existe a une
position dans le **monde** ; la **caméra** est le x, dans le monde, du bord gauche de l'écran, et elle avance à chaque
trame de la vitesse de défilement du niveau. Seul le dessin fait la conversion, avec une soustraction : `screen_x = world_x -
camera.x`. Le vaisseau, lui aussi, vit en coordonnées du monde : il ajoute la vitesse de la caméra à son propre
mouvement, si bien qu'il est emporté avec elle et que le joueur le déplace *par-dessus* le défilement. Il n'y a pas de
défilement vertical, donc un y du monde est un y de l'écran.

**Fichiers.**

| Fichier | Ce que c'est |
|---|---|
| `assets/sheet.png` | 256 x 256 : tuiles du terrain, vaisseau, drone, char, tirs, images de l'explosion |
| `assets/backdrop.png` | 640 x 500 : les deux images en parallaxe (étoiles ; montagnes) |
| `assets/layout.hpp` | *généré* : les numéros de région (`RegShip0`, ...) et les fonctions qui définissent les régions |
| `assets/terrain1.hpp`, `terrain2.hpp` | *générés* : les deux cartes de tuiles, une chaîne par ligne |
| `assets/theme.wav`, `shoot.wav`, `boom.wav`, `hurt.wav`, `clear.wav` | le son |
| `make_assets.py` | régénère tout ce qui précède (bibliothèque standard de Python 3 uniquement) |
| `camera.hpp`, `layers.hpp`, `tilemap.hpp` | `Camera` ; `Layer`, `ParallaxLayer` ; `TileMap`, `TileLayer` |
| `entity.hpp`, `actors.hpp`, `actors.cpp` | `Entity` et `Pool` ; les classes dérivées d'`Entity` (déclarées, puis leurs méthodes) |
| `levels.hpp`, `world.hpp` | les niveaux sous forme de données ; `World` |
| `scroller.cpp` | les indications de cartouche, les ressources partagées, les trois scènes et `main()` |
| `steps/step1` ... `steps/step4` | le programme tel qu'il est après chaque étape, un dossier chacun (l'étape 5 est le dossier au-dessus) |
| `steps/src/`, `steps/make_steps.py` | la source maîtresse annotée dont les étapes sont découpées (voir [Compilez-le](#compilez-le)) |
| `bench/dispatch.cpp` | un micro-banc d'essai pour [Mesurer le budget d'une trame](#mesurer-le-budget-dune-trame) |

Le code utilise la bibliothèque de jeu partagée de [`examples/lib/`](examples/lib/README.fr.md) (`Vec2`, `Sprite`, `Animation`,
`Text`, `Gamepad`, `Sound`, `Music`, `Scene`, `Game`) ; elle est incluse en entier avec
`#include "../lib/gamelib.hpp"`.

**Ce que les compilateurs nous ont fait écrire autrement.** Le sous-ensemble du C++ qu'accepte v32cxx ([chapitre 5](05-cpp-on-vircon32.fr.md#ce-qui-nest-pas-là)) et les compilateurs C qui sont derrière lui
ont façonné quelques détails. Ils sont rassemblés ici pour qu'ils ne paraissent pas arbitraires plus loin (la version 20261128 en exigeait davantage : une fonction d'aide `place()` au lieu d'`Entity::spawn(x, y)`, des constantes d'énumération pour les tailles de tableau et un seul constructeur par fonction float surchargée ; la 20261129 non) :

| Où | Quoi | À la place |
|---|---|---|
| initialiseurs globaux | v32cc n'accepte pas une variable `const int` dans un initialiseur global (le compilateur d'origine, si) | un `#define` pour la largeur de la carte |
| tables de données | v32cc refuse `sizeof(table) / sizeof(table[0])` dans un initialiseur global | une entrée sentinelle (une vague dont le `x` vaut -1) termine la table |
| classes | pas de membres `static`, de classes imbriquées ni d'énumérations dans la portée d'une classe | des énumérations et des fonctions au niveau du fichier |

## Mémoire : un niveau, une seule allocation

Le [chapitre 8](08-memory.fr.md#où-vivent-les-objets) énumère les endroits où un objet peut vivre. Le scroller en utilise
trois, un pour chaque durée de vie :

* **La portée du fichier**, pour ce qui vit aussi longtemps que le programme : les deux `SpriteSheet` et les objets
  `Sound` et `Music`. v32cxx construit les objets de portée fichier au début de `main()`.
* **Le tas, une fois par niveau** : `new PlayScene(...)`. La scène contient un `World`, qui contient le vaisseau et
  *tout le stockage des réserves* : `Shot shots[24]`, `Drone drones[12]`, etc., sous forme de tableaux d'objets tenus
  par valeur. Construire la `PlayScene` les construit tous, l'un après l'autre ; la supprimer exécute chaque
  destructeur. `Game::change()` supprime la scène qu'elle remplace, si bien que la mémoire du niveau est libérée quand
  la scène suivante prend le relais.
* **La pile** : les temporaires, comme un `Vec2` renvoyé par valeur.

Quelle est la taille d'un niveau ? Un programme de test jetable (le `main()` de `scroller.cpp` remplacé par quelques
lignes qui appellent `sizeof`, `new` et `delete` entre des lectures de `get_cycle_counter()`) a affiché ceci :

| | |
|---|---|
| `sizeof(PlayScene)` | 1 707 mots |
| `new PlayScene()` | 21 136 cycles |
| `delete` de celle-ci | 2 360 cycles |

Environ 7 Ko de RAM, et un `new` qui coûte moins d'un dixième des 250 000 cycles d'une trame, payé une fois au
début d'un niveau. L'autre solution, un `new Shot` pour chaque tir et un `delete` quand il sort de l'écran,
paierait un appel à l'allocateur à chaque tir et laisserait des trous dans le tas ; une réserve ne coûte plus rien
après le départ et *ne peut pas* manquer de mémoire au milieu d'un combat (elle manque d'emplacements à la place, et
`acquire()` le signale en renvoyant 0 : le jeu se passe simplement de ce tir).

## Étape 1 : une caméra et des couches en parallaxe

Le premier programme dessine deux couches d'arrière-plan qui glissent à des vitesses différentes pendant que la caméra
avance toute seule à 1,5 pixel par trame. Rien n'est encore interactif.

La caméra est une petite valeur qui a trois rôles : se souvenir d'où se trouve l'écran, avancer, et dire si quelque
chose est dessus.

```cpp
#pragma once
// camera.hpp : la caméra horizontale.
//
// Le monde est plus large que l'écran.  Tout ce qui existe vit en coordonnées du MONDE ; seul le
// dessin convertit en coordonnées de l'ÉCRAN, en soustrayant la caméra.  Il n'y a pas de
// défilement vertical, donc un y du monde est déjà un y de l'écran.

// Le x, dans le monde, du bord gauche de l'écran, et la vitesse à laquelle il avance.
class Camera {
public:
    float x;
    float speed;                       // pixels du monde par trame

    Camera(float scrollSpeed = 0.0) : x(0.0), speed(scrollSpeed) {}

    void update() { x += speed; }

    // Un objet centré en worldX, large de "half" pixels de chaque côté, est-il à l'écran ?
    bool sees(float worldX, float half) const {
        return worldX + half > x && worldX - half < x + screen_width;
    }
};
```

`sees()` est la fonction la plus utile de la caméra : tout `draw()` susceptible d'être appelé pour un objet hors de
l'écran devrait la consulter d'abord. Le GPU facture la taille complète d'une région même quand elle est en grande
partie (ou entièrement) hors de l'écran, si bien qu'un dessin qu'on ne peut pas voir est du pur gaspillage
([chapitre 10](10-graphics.fr.md#le-budget-de-pixels)).

L'arrière-plan est un `Layer`, une classe abstraite avec une seule fonction virtuelle pure, et `ParallaxLayer` en est
la première implémentation :

```cpp
#pragma once
// layers.hpp : ce qui est dessiné derrière l'action, du fond vers l'avant, chacun étant un Layer.

// Ce que sait faire toute couche d'arrière-plan : se dessiner pour une caméra donnée.
class Layer {
public:
    virtual ~Layer() {}
    virtual void draw(const Camera &cam) = 0;
};

// Une image qui se répète horizontalement et glisse à une fraction de la vitesse de la caméra :
// plus le facteur est petit, plus elle paraît lointaine.
class ParallaxLayer : public Layer {
public:
    int texture;
    int region;
    int width;                         // de la région, en pixels : la distance de répétition
    float top;                         // y à l'écran du bord supérieur de la région
    float factor;                      // 0.0 = fixe, 1.0 = bouge avec le monde

    ParallaxLayer(int tex = -1, int reg = 0, int w = 640, float y = 0.0, float f = 0.5)
        : texture(tex), region(reg), width(w), top(y), factor(f) {}

    void draw(const Camera &cam) {
        int offset = (int)(cam.x * factor) % width;       // 0 .. width-1
        select_texture(texture);
        select_region(region);
        draw_region_at(-offset, (int)top);                // l'image, décalée vers la gauche
        if (offset > 0) draw_region_at(width - offset, (int)top);   // sa répétition comble le vide
    }
};
```

Une couche en parallaxe est une image qui se répète tous les `width` pixels et avance à `factor` fois la vitesse de
la caméra : les étoiles à 0,1, les montagnes à 0,35. Le décalage est `cam.x * factor` ramené à la largeur de l'image ;
l'image est dessinée en `-offset` et, quand il reste une partie du vide, une fois de plus en
`width - offset`. (C'est pour cela que les images ont été faites pour se raccorder : `make_assets.py` construit les
montagnes à partir d'un nombre entier de périodes de sinus.) `ParallaxLayer` a un constructeur avec des arguments par
défaut, si bien qu'elle peut être un membre construit dans la liste d'initialisation du `World` et aussi être construite
par défaut.

Le `World` de l'étape 1 contient une caméra, deux couches et un tableau de `Layer *`. La boucle de `draw()` ne sait
pas de quel type sont ses couches :

```cpp
#pragma once
// world.hpp : le World possède tout ce qui existe pendant qu'on joue un niveau : la caméra, les
// couches d'arrière-plan, le terrain et chaque entité, dans des réserves dont le stockage fait partie de l'objet.
// Construire un World n'alloue rien à l'exécution sauf le World lui-même ; en supprimer un libère
// le tout.  « Recommencer le niveau », c'est « créer un nouveau World ».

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

    // Commence un niveau.  La scène l'appelle quand elle devient la scène courante, car c'est
    // seulement à ce moment qu'elle connaît le Game (et donc la manette).
    void start(Game *g, int levelNumber, int startScore, int startLives) {
        game = g;
        pad = &g->pad1;
    }

    void update() {
        float endX = 1000000.0;                    // pas de fin tant qu'il n'y a pas de carte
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

Et le programme : la scène qui possède le monde, et `main()`. (Le commentaire d'en-tête de `scroller.cpp`
décrit le jeu terminé, et les listes de fichiers qu'il contient s'allongent à mesure que les étapes ajoutent des fichiers.)

```cpp
// scroller.cpp : « Starfall », un jeu de tir à défilement horizontal en C++ pour Vircon32.
//
//   v32c++ --silence-unused-args -o obj/scroller.c scroller.cpp && ./Make.sh
//
// La croix directionnelle pilote le vaisseau, A tire, Start met en pause.  Organisation : camera.hpp, layers.hpp, tilemap.hpp
// (l'arrière-plan et le sol), entity.hpp, actors.hpp et actors.cpp (ce qui bouge),
// levels.hpp (les niveaux sous forme de données), world.hpp (un niveau en cours).  Ce fichier contient les
// indications de cartouche, les ressources partagées et les scènes.

#title "Starfall"
#version 1.0
#texture Sheet "../../assets/sheet.png"
#texture Backdrop "../../assets/backdrop.png"

#include "../../../lib/gamelib.hpp"

// Ressources que toute classe peut utiliser.  Les objets de portée fichier sont construits au début de main().
SpriteSheet sheet(Sheet);
SpriteSheet backdropSheet(Backdrop);

#include "../../assets/layout.hpp"
#include "camera.hpp"
#include "layers.hpp"
#include "world.hpp"

// Un niveau en cours.  Il possède un World, donc le recommencer signifie créer une nouvelle PlayScene.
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

Deux pièces de la bibliothèque apparaissent ici sans présentation : `SpriteSheet` contient une texture et définit ses
régions (la fonction générée `defineBackdropRegions()` l'appelle), et `Game::run()` est la boucle de trame. Compilez-le
et lancez-le depuis `examples/scroller/steps/step1/` :

```sh
v32c++ --silence-unused-args -o obj/scroller.c scroller.cpp && ./Make.sh
v32sim -B StandardBios.v32 bin/scroller.v32
```

`--silence-unused-args` sert pour les paramètres des fonctions du jeu qui ne lisent pas leur argument
(un `onHit(int damage) {}` virtuel qui ne fait rien, un `draw(const Camera &cam)` qui ignore la caméra), à propos desquels le compilateur
d'origine avertit, « argument is not used ». Le `enter() {}` vide de la bibliothèque n'a plus besoin d'aucune option : v32c++
fait taire lui-même le `this` inutilisé. L'option est conservée dans le `Make.sh` généré. L'option `--screenshot-at` de v32sim capture les images des étapes suivantes.

## Étape 2 : le terrain à partir d'une carte de tuiles

Le sol est une grille de tuiles de 40 x 40 pixels. Le terrain d'un niveau est stocké sous forme d'une chaîne par
ligne, dans un en-tête généré, pour qu'on puisse le lire (et le modifier) comme une image :

```cpp
enum TerrainSize { TerrainRows = 9 };   // une constante d'énumération : un const int ...

#define Terrain1Cols 100        // un #define : v32cc n'accepte pas une cons ...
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

`'.'` est le vide, `'='` l'herbe (le dessus du sol), `'#'` la terre et `'R'` la roche du plafond.
(Les lignes du vrai fichier font 100 caractères de large ; le listing en montre le début.) `TerrainRows` est une
constante d'énumération à cause de la règle sur la taille des tableaux vue plus haut. Une carte dessinée dans [Tiled](https://www.mapeditor.org) peut prendre la place de ces lignes : le [chapitre 10](10-graphics.fr.md#cartes-de-tuiles) montre `#tilemap`.

`TileMap` sait lire ces lignes et les interroger ; `TileLayer` est le deuxième `Layer` :

```cpp
#pragma once
// tilemap.hpp : le sol sous forme d'une grille de tuiles de 40 x 40, et le Layer qui le dessine.

const int TileSize = 40;

// Une grille de tuiles stockée sous forme de chaînes, une par ligne (voir terrain.hpp).  Elle ne possède pas les lignes.
class TileMap {
public:
    const char **rows;
    int cols;
    int rowCount;

    TileMap() : rows(0), cols(0), rowCount(0) {}

    void set(const char **r, int c, int rc) { rows = r; cols = c; rowCount = rc; }

    // Le caractère de la tuile à une colonne et une ligne ; '.' (vide) hors de la carte.
    char at(int col, int row) const {
        if (col < 0 || col >= cols || row < 0 || row >= rowCount) return '.';
        return rows[row][col];
    }

    // Le point du monde (x, y) est-il dans une tuile solide ?
    bool solidAt(float x, float y) const {
        return at((int)x / TileSize, (int)y / TileSize) != '.';
    }

    // Le y du dessus du sol dans une colonne : la première tuile d'herbe en partant du haut.
    float groundTop(int col) const {
        for (int row = 0; row < rowCount; row++) {
            if (at(col, row) == '=') return row * TileSize;
        }
        return rowCount * TileSize;
    }

    float width() const { return cols * TileSize; }
};

// La région du GPU qui affiche chaque caractère de tuile.
int tileRegion(char tile) {
    if (tile == '=') return RegGrass;
    if (tile == '#') return RegDirt;
    return RegRock;
}

// Ne dessine que les colonnes qui sont à l'écran, et seulement les tuiles qui ne sont pas vides.
class TileLayer : public Layer {
public:
    int texture;
    const TileMap *map;

    TileLayer(int tex = -1) : texture(tex), map(0) {}

    void draw(const Camera &cam) {
        int camX = (int)cam.x;
        int first = camX / TileSize;
        int last = first + screen_width / TileSize + 1;        // une de plus : celle qui est en partie visible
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

`TileMap` ne possède pas ses lignes, il pointe vers elles (`const char **rows`) : les données vivent dans l'en-tête
généré, parmi les données constantes de la cartouche. `at()` vérifie les bornes, si bien que les appelants n'ont jamais
à penser aux bords de la carte ; `solidAt()` et `groundTop()` sont les questions dont le jeu aura besoin (ce point du
monde est-il dans le sol ? où le sol commence-t-il dans cette colonne ?).

`TileLayer::draw()` est le premier morceau de code dont le *coût* compte, car il s'exécute à chaque trame sur
17 colonnes et 9 lignes. Il ne dessine que les colonnes qui chevauchent l'écran et saute les tuiles vides. Il est
correct et simple, et dans [Mesurer le budget d'une trame](#mesurer-le-budget-dune-trame) il s'avère être
la chose la plus coûteuse que fait le CPU.

Un niveau est un `LevelDef` : pour l'instant un nom, une carte de tuiles, sa largeur et une vitesse de défilement.
`levels` en est une table, et le code du jeu n'atteint un niveau que par elle :

```cpp
#pragma once
// levels.hpp : ce qu'est un niveau, sous forme de données.  Un niveau est une carte de tuiles, une vitesse de défilement et (à partir de l'étape 4)
// une table de vagues ; le code du jeu ne mentionne jamais un niveau particulier.

struct LevelDef {
    const char *name;
    const char **terrain;              // les lignes de la carte de tuiles
    int cols;
    float scroll;                      // vitesse de la caméra, en pixels par trame
};

const LevelDef levels[2] = {
    { "SECTOR 1", terrain1, Terrain1Cols, 1.5
    }
};
```

Les modifications de `World` sont minimes : un `TileMap` et un `TileLayer` comme membres, la couche ajoutée au tableau,
et `start()` qui fait pointer la carte vers les lignes du niveau et en prend la vitesse de défilement. `update()` arrête
la caméra à la fin de la carte.

Un mot sur la notation. À partir d'ici, une modification d'un fichier déjà montré est écrite sous forme de **diff** par rapport à l'étape précédente. Une ligne qui commence par `+` est **ajoutée** à cette étape, une ligne qui commence par `-` est **supprimée** (ou remplacée par les lignes `+` voisines), et une ligne qui commence par une espace est du contexte inchangé, là pour montrer où va la modification. Une ligne comme `@@ -10,6 +10,8 @@` indique seulement où se trouve le morceau dans le fichier (ligne 10, six lignes avant et huit après) ; vous pouvez l'ignorer. Appliquez les lignes `+` et `-` à la main, ou ouvrez le fichier de l'étape dans `steps/`, qui les contient déjà.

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
         float endX = 1000000.0;                    // pas de fin tant qu'il n'y a pas de carte
+        endX = terrain.width() - screen_width;
         if (camera.x < endX) {
             camera.update();
```

(`ground(Sheet)` passe le numéro de la texture, le nom que lui a donné l'indication `#texture Sheet` ; la couche est
construite avec sa seule texture, et `ground.map = &terrain` la fait pointer vers la carte dans le corps du constructeur.)
Lancez-le : le sol défile à la vitesse de la caméra, les montagnes à environ un tiers de celle-ci, les étoiles à un
dixième.

![Les couches en parallaxe et la carte de tuiles](images/scroller-layers.png)

## Étape 3 : les entités, une réserve, le vaisseau

Passons à ce qui bouge. Tout dérive d'`Entity` :

```cpp
#pragma once
// entity.hpp : Entity, la base de tout ce qui bouge, et Pool, un ensemble fixe d'entités.

class World;                           // défini plus loin ; les entités n'en gardent qu'un pointeur

// N'importe quoi dans le monde du jeu.  La boucle de trame ne connaît que cette interface : elle appelle update()
// et draw() par un pointeur sur Entity et chaque classe fait ce qui lui est propre (un appel virtuel).
class Entity {
public:
    World *world;
    bool alive;                        // un emplacement de la réserve est libre quand ceci est faux
    Vec2 pos;                          // coordonnées du centre dans le monde
    Vec2 vel;                          // pixels du monde par trame
    float halfW;                       // la moitié de la boîte de collision, pour les collisions et l'élimination
    float halfH;
    Sprite sprite;

    Entity() : world(0), alive(false), pos(), vel(), halfW(8.0), halfH(8.0), sprite() {}
    virtual ~Entity() {}

    // Donne vie à un emplacement de la réserve à une position.  Chaque classe réinitialise son propre état dans son spawn(),
    // après la partie commune : Entity::spawn(x, y).
    virtual void spawn(float x, float y) {
        pos = Vec2(x, y);
        vel = Vec2(0.0, 0.0);
        alive = true;
    }
    virtual void update() = 0;
    virtual void draw(const Camera &cam) {
        if (!cam.sees(pos.x, halfW + 4.0)) return;        // ne jamais demander au GPU ce qu'on ne voit pas
        sprite.pos.x = pos.x - cam.x;
        sprite.pos.y = pos.y;
        sprite.draw();
    }
    virtual void onHit(int damage) {}                    // quelque chose l'a touchée ou heurtée

    void kill() { alive = false; }

    // Les boîtes de collision de deux entités se chevauchent-elles ?  Quatre comparaisons, aucun objet temporaire.
    bool touches(const Entity &o) const {
        float dx = pos.x - o.pos.x;
        float dy = pos.y - o.pos.y;
        if (dx < 0.0) dx = -dx;
        if (dy < 0.0) dy = -dy;
        return dx < halfW + o.halfW && dy < halfH + o.halfH;
    }
};

enum PoolLimit { MaxPool = 32 };

// Un ensemble fixe d'entités construites une fois et réutilisées.  Rien n'est alloué pendant que le jeu
// tourne : acquire() fournit un emplacement qui n'est pas vivant, kill() le rend.
class Pool {
public:
    Entity *items[MaxPool];
    int count;

    Pool() : count(0) {}

    void add(Entity *e) { items[count] = e; count++; }

    // Le premier emplacement libre, ou 0 quand la réserve est pleine (l'appelant s'en passe, simplement).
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

Quelques points qui méritent qu'on s'y arrête :

* **L'état est public et réduit.** Une entité a une position, une vitesse, une demi-taille (pour les collisions *et*
  pour l'élimination dans `draw()`), un `Sprite` et un pointeur vers le `World` auquel elle appartient. Le pointeur
  `world` est le moyen par lequel une entité atteint la caméra, le terrain et les services du monde (`fire()`, `explode()`)
  sans en être membre : les classes sont déclarées avant `World`, et seule une déclaration anticipée
  est nécessaire.
* **`alive` est la liste libre de la réserve.** Un emplacement est libre quand il n'est pas vivant. Il n'y a aucune
  liste à tenir à jour.
* **Trois fonctions virtuelles, dont une pure.** `update()` est pure : chaque type d'entité bouge à sa façon.
  `draw()` a une version par défaut (élimination, conversion du monde vers l'écran, dessin du sprite), si bien que la
  plupart des classes n'en écrivent pas. `spawn()` réinitialise un emplacement quand il est fourni ; c'est ce que
  ferait un constructeur pour un objet qu'on ne construit pas, et c'est pourquoi chaque classe y réinitialise son propre état.
* **`onHit()` est une fonction virtuelle vide**, pas une fonction pure : les tirs, les explosions et le vaisseau n'ont
  rien à faire quand quelque chose les touche, les ennemis si.
* **`touches()` compare des floats et ne construit rien.** La bibliothèque a `Rect::overlaps()`, mais créer deux
  `Rect` par test coûte bien plus cher que quatre comparaisons ([les mesures plus bas](#mesurer-le-budget-dune-trame)).

`Pool` contient des pointeurs vers des entités, quelle que soit leur classe. Elle ne les possède pas : elles sont
membres du `World`, et la réserve n'est qu'une vue capable d'en trouver une libre. C'est ainsi qu'une seule classe sert
tous les types d'entités, sans templates :

```cpp
Entity *e = shotPool.acquire();     // un Shot libre, en tant qu'Entity *
if (e != 0) e->spawn(x, y);         // un appel virtuel : Shot::spawn
```

Un pointeur sur une classe dérivée se convertit implicitement en pointeur sur sa classe de base, et c'est ce qui permet
à `pool.add(&shots[i])` de fonctionner ; pour l'autre sens (quand une entité doit être vue comme un `Ship`, par exemple)
le monde garde simplement un membre typé, `Ship ship;`.

Le vaisseau et le tir. Les classes sont d'abord déclarées, dans `actors.hpp` :

```cpp
class Ship : public Entity {
public:
    Animation flame;                   // la flamme du moteur : trois images
    int cooldown;                      // trames avant de pouvoir tirer à nouveau
    int invulnerable;                  // trames de protection restantes après avoir été touché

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

Leurs méthodes viennent dans `actors.cpp`, *après* `World`, car elles appellent `world->fire()` et lisent
`world->camera` : le corps d'une méthode qui utilise une classe doit venir après la définition de cette classe. Le
fichier est inclus par `#include` dans `scroller.cpp` : v32cxx travaille sur une seule unité de traduction, si bien
qu'un « .cpp » n'est qu'un fichier inclus au bon endroit.

```cpp
// actors.cpp : les méthodes des classes d'entités qui ont besoin du World (et viennent donc après lui).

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
    pos.x += cam.speed + pad.dx() * 3.0;       // le vaisseau suit la caméra, et bouge par-dessus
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
        sprite.visible = (invulnerable / 4) % 2 == 0;          // clignote tant qu'il est protégé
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
    pos.x += vel.x + world->camera.speed;     // plus rapide que la caméra, donc il sort de l'écran
    if (pos.x > world->camera.x + screen_width + 20.0 || world->terrain.solidAt(pos.x, pos.y)) {
        kill();
    }
}
```

Remarquez `Ship::update()` : le x du vaisseau augmente de `cam.speed` à chaque trame, *plus* le mouvement du joueur,
si bien qu'à l'écran il reste en place à moins que le joueur ne le déplace ; il est ensuite limité à la fenêtre de
la caméra. Le x du tir augmente de sa propre vitesse *plus* celle de la caméra, si bien que sa vitesse par rapport à
l'écran est constante. Et `sprite = Sprite(sheet, RegShip0)` dans le corps d'un constructeur construit un temporaire et
l'affecte : `Sprite` est un type valeur, le type de la bibliothèque vu au [chapitre 10](10-graphics.fr.md#une-classe-de-sprite).

Les modifications du monde : le vaisseau, les 24 tirs, une réserve pour eux, une liste de réserves qui sont toutes
mises à jour et dessinées de la même façon, et `fire()`.

```diff
@@ -5,4 +5,10 @@
 // le tout.  « Recommencer le niveau », c'est « créer un nouveau World ».
 
+// Combien de chaque chose peuvent exister à la fois.  Ce sont des constantes d'énumération car v32c++ veut que
+// la taille d'un tableau soit un littéral, un #define ou une constante d'énumération (un « const int » ne suffit pas).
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
+    Pool *pools[5];                    // tout ce qui est mis à jour et dessiné de la même façon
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
+    // Lance le tir du joueur depuis (x, y), si un emplacement est libre.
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

`World::update()` appelle directement `ship.update()` (le vaisseau est un `Ship`, le compilateur sait quelle fonction
appeler) puis parcourt les réserves avec `pools[i]->update()`, qui appelle `items[j]->update()`. C'est le
seul endroit où un appel virtuel a lieu dans une boucle. `-vv` montre ce que c'est en C :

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

(tiré de `v32c++ -vv` ; le commentaire est raccourci). Chaque objet commence par un pointeur vers la table de
pointeurs de fonctions de sa classe, et l'appel la charge, charge la fonction et l'appelle avec l'objet comme `this`.
Maintenez la croix directionnelle et A : le vaisseau bouge et tire.

## Étape 4 : ennemis, vagues et collisions

Les ennemis ont en commun des points de vie, une valeur de score et un éclair quand ils sont touchés : ils ont donc
une classe de base à eux, abstraite elle aussi (elle laisse `update()` à chaque type) :

```cpp
class Enemy : public Entity {
public:
    int hp;
    int points;                        // le score qu'il rapporte
    int flash;                         // trames restantes de la teinte « vient d'être touché »

    Enemy() : hp(1), points(0), flash(0) {}
    void onHit(int damage);
    void tick();                       // le travail par trame que partagent tous les ennemis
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

Le reste (`EnemyShot`, `Explosion`) se trouve dans [`actors.hpp`](examples/scroller/actors.hpp). Le
comportement est dans `actors.cpp`. `Enemy::onHit()` est ce qui fait exploser un ennemi détruit et rapporter des points ;
`Drone` et `Tank` ne diffèrent que par leur façon de bouger :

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
    phase = x * 0.02;                          // des voisins alignés sont décalés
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
    pos.y = world->terrain.groundTop((int)pos.x / TileSize) - halfH;      // suivre le sol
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

Un drone vole en suivant une sinusoïde autour de la hauteur à laquelle il a été lancé ; des voisins alignés sont
décalés car chacun part d'une phase tirée de son x. Un char suit le sol (il demande au terrain où se trouve le sol dans
sa colonne) et, quand il est à l'écran et que le vaisseau est assez loin sur la gauche, il tire dessus :
`(ship.pos - pos).normalized()` est une expression `Vec2`, le type valeur qui fonctionne comme il se doit, et
`enemyFire()` transforme cette direction en vitesse de projectile. Deux détails sur la façon dont une sous-classe
utilise sa base : `Entity::spawn(x, y)` est la partie commune de chaque `spawn()` : un appel qualifié à la méthode de la classe de base, qui est un appel direct, non virtuel, et
`tick()` est le travail par trame que fait *chaque* ennemi, appelé en premier par l'`update()` de chaque type.

**Les niveaux sous forme de données.** Une vague dit : quand le bord droit de l'écran arrive à 60 pixels du x du
monde, lancer `count` ennemis de type `kind`, espacés de `gap` pixels, à la hauteur `y`. La table est triée par `x` et
se termine par une entrée dont le `x` vaut -1 :

```cpp
enum Kind { KindDrone, KindTank };

// « Quand le bord droit de l'écran atteint le x du monde, lancer `count` ennemis de ce type,
// le premier en x et les autres `gap` pixels plus à droite, à la hauteur y. »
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

(la table continue ; le fichier complet a 13 vagues pour le premier niveau et 14 pour le second.) La lecture de
la table est un curseur, `nextWave`, qui ne fait qu'avancer. Lancer une vague est une boucle sur `acquire()` :

```cpp
    void launch(const Wave &w) {
        Pool *pool = (w.kind == KindTank) ? &tankPool : &dronePool;
        for (int i = 0; i < w.count; i++) {
            Entity *e = pool->acquire();
            if (e == 0) break;                     // plus d'emplacement : sauter le reste de la vague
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

Si la réserve est pleine, `launch()` s'arrête simplement : la vague est moins fournie que prévu, rien ne plante, aucune
mémoire n'est touchée. Les tailles des réserves ont été choisies pour que cela arrive rarement dans ces deux niveaux.

**Les collisions.** C'est le monde qui s'en charge, dans trois petites boucles qui sont les mêmes pour tous les types
car elles travaillent sur des réserves et des pointeurs `Entity` :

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

`bulletsVersus()` est générique dans le sens qui compte : elle ne sait rien des drones ni des chars, seulement que
les choses dans `targets` ont une boîte de collision et un `onHit()`. Ajouter un troisième type d'ennemi demande une
nouvelle réserve dans la liste et une ligne de plus dans `collide()`. Un tir qui touche appelle `t->onHit(1)` ; c'est
la bonne redéfinition qui s'exécute (`Enemy::onHit()`) ; le vaisseau qui touche un tir ennemi appelle `EnemyShot::onHit()`,
qui se contente de le supprimer. Le terrain est testé à part, avec cinq points de sonde autour du vaisseau
(`shipInTerrain()`), et les tirs testent le terrain eux-mêmes.

C'est du O(tirs x ennemis) par trame : 24 x 18 = 432 tests de boîtes au plus, et un emplacement mort coûte un test de
`alive`. Ce n'est pas gratuit (voir le profil plus bas), mais c'est simple, et pour si peu d'objets une grille ou un
balayage coûterait plus qu'il ne ferait gagner.

Pour l'instant, le vaisseau touché se contente d'exploser et de repartir, protégé pendant deux secondes (il clignote).
Tirez sur la première vague :

![Le vaisseau, des drones, un char et des tirs](images/scroller-play.png)

## Étape 5 : son, scènes et niveaux

La dernière étape ajoute ce qui fait du programme un jeu. Le son d'abord. Le `Sound` de la bibliothèque joue un
effet sur le premier libre des canaux 1 à 15 et `Music` joue une piste en boucle sur le canal 0
([chapitre 12](12-sound.fr.md#musique-et-boucles)) ; les deux sont des objets de portée fichier dans `scroller.cpp`, déclarés
par l'indication `#sound`, et le code qui déclenche un événement se contente de le dire (`shootFx.play()` dans `Ship::update()`,
`boomFx.play()` dans `World::explode()`, `hurtFx.play()` quand le vaisseau est touché, `clearFx.play()` à la fin
d'un niveau). Le son n'est pas emmêlé avec la logique du jeu : c'est une ligne à l'endroit de l'événement.

Ensuite les règles, dans `World` : le score, les vies, et une phase (`PhasePlaying`, `PhaseCleared`, `PhaseLost`) avec un
`Countdown` de la bibliothèque qui fait durer les moments « niveau terminé » et « fin de partie » quelques
secondes avant que la scène ne réagisse. Le HUD tient en une poignée d'appels à `Text` et d'icônes. Tout cela est un diff de
`world.hpp` :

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
+        return;                                    // pour les tests : compiler avec -DGODMODE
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
         ship.spawn(camera.x + 100.0, 180.0);       // retour à la position de départ, protégé un moment
     }
@@ -172,4 +198,5 @@
 
     void update() {
+        if (phase == PhaseCleared || phase == PhaseLost) timer.tick();
         float endX = 1000000.0;                    // pas de fin tant qu'il n'y a pas de carte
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

Le second niveau n'est que des données : une seconde carte, une vitesse de défilement plus élevée et une table de
vagues plus dense :

```cpp
const LevelDef levels[2] = {
    { "SECTOR 1", terrain1, Terrain1Cols, 1.5
      , level1Waves
    }
    , { "SECTOR 2", terrain2, Terrain2Cols, 2.0, level2Waves }
};
```

Enfin les scènes. `PlayScene` possède un `World` et décide de ce qui se passe quand il est terminé : un niveau terminé
crée la `PlayScene` *suivante* (qui emporte le score et les vies), le dernier niveau ou la dernière vie crée une
`EndScene`. Les scènes de titre et de fin sont minuscules :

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

(`EndScene` a la même forme. Le bouton `Start` met en pause la musique et la mise à jour ; un `bool` et deux
lignes.) Voici la réponse à « comment recommencer un niveau ? », qu'un langage qui gère un tas rend plus difficile
que l'assembleur : rien n'est réinitialisé à la main. Quand le joueur perd, l'`EndScene` est un objet neuf ;
appuyer sur Start à ce moment crée une `TitleScene` neuve, qui crée une `PlayScene` neuve, qui crée un `World`
neuf ; les anciens ont été supprimés par `Game::change()`, qui a exécuté leurs destructeurs au passage. Un bogue du
genre « j'ai oublié de remettre X à zéro au redémarrage » ne peut pas se produire, car il n'y a pas d'ancien X.

![L'écran titre](images/scroller-title.png)

## Mesurer le budget d'une trame

Deux budgets, comme toujours : **250 000 cycles CPU** et **2 073 600 pixels GPU** par trame
([chapitre 9](09-game-loop-and-scenes.fr.md#le-budget-de-cycles), [chapitre 10](10-graphics.fr.md#le-budget-de-pixels)).
Pour mesurer un jeu qui joue tout seul, le jeu terminé peut être compilé avec `-DGODMODE` (le vaisseau n'est jamais
blessé, si bien qu'une partie scriptée atteint la fin du niveau ; la macro est dans `World::shipHit()`), et lancé avec
le vaisseau qui tire en permanence tout en montant et en descendant. Les 300 premières trames (le logo du BIOS et le
titre) sont laissées de côté.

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

(Certains compteurs sont omis.) Comment le lire :

* **CPU : 9,5 % en moyenne, 15,6 % pour la pire trame.** Environ 23 600 cycles sur 250 000. Le jeu utilise un
  dixième du CPU : appels virtuels, arithmétique de `Vec2`, floats et un ou deux parcours de réserve tiennent tous
  avec une très grande marge. Une conception en C++ est abordable sur cette machine, mais elle n'est pas gratuite : le
  scroller en assembleur de la série sœur, qui stocke ses objets dans des tableaux parallèles et fait le même travail,
  dépense environ 1,3 % de la trame.
* **GPU : 39,5 %.** Et les deux tiers vont à l'arrière-plan : la région `1:1` (les étoiles, 640 x 360, dessinée deux
  fois chaque fois que le décalage n'est pas nul) représente 65 % de tous les pixels facturés et `1:2` (les montagnes) 25 %.
  Les tuiles (`0:1`, `0:2`, `0:3`), tous les sprites et le texte en font environ un dixième. Pour regagner du temps
  GPU, il faudrait dessiner la couche en deux tranches qui, ensemble, font exactement la largeur d'un écran, au lieu
  de deux images entières : 230 400 pixels au lieu de 460 800 pour les étoiles.
* **Aucune trame n'atteint 100 %** de l'un ou de l'autre.

**Où va le CPU.** v32sim peut attribuer les cycles aux fonctions quand le programme a des informations de débogage
(`v32c++ -g --compiler=v32cc --assembler=v32as`, voir le [chapitre 17](17-debugging.fr.md#déboguer-avec-v32sim)).
La première fois que cela a été lancé, avec le `TileLayer::draw()` tout simple de l'étape 2, voici quel était le haut
de la liste (la cartouche compilée avec v32cc est un peu plus rapide que celle du compilateur d'origine : 11,1 % contre 13,2 %) :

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

Regardez les deux premières lignes : `TileMap::at()` et `TileLayer::draw()`, ensemble 39 % du CPU d'un jeu avec
des entités, des collisions et du son, pour dessiner une image qui change d'un pixel par trame. 17 x 9 = 153 cases
par trame, chacune un appel de fonction avec vérification des bornes, une comparaison, un appel à `tileRegion()` et
deux appels au GPU. La boucle a été réécrite (c'est la version du jeu terminé ; la version simple est le listing de l'étape 2) :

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

Elle récupère la chaîne de chaque ligne une seule fois, l'indexe directement, choisit la région sur place, et dessine
17 colonnes au lieu de 18 (la boucle simple dessinait une colonne que personne ne voit). L'image est identique octet
pour octet (les captures d'écran des deux versions sont égales), et :

| | CPU moyen | p95 | max |
|---|---|---|---|
| boucle de tuiles simple (étape 2) | 13,2 % | 16,3 % | 19,1 % |
| la boucle ci-dessus | 9,5 % | 12,6 % | 15,6 % |
| la même, optimisée par `v32opt` (`scrollerOpt.v32`) | 8,3 % | 11,2 % | 13,7 % |

Voilà la leçon du profil : le coût qui comptait n'était pas la fonctionnalité du C++ dont parle le chapitre,
mais une boucle interne qui faisait un travail inutile 153 fois par trame. Voici maintenant la liste du jeu final :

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

La boucle de collision (`bulletsVersus()` et `touches()`) est maintenant le poste le plus important, avec environ un
quart, puis vient le code de dessin.

**Ce que coûte un appel virtuel.** [`bench/dispatch.cpp`](examples/scroller/bench/dispatch.cpp) appelle une méthode
triviale (`n += 1`) 640 fois par un pointeur sur une classe de base, et 640 fois directement sur l'objet, avec
le compteur de cycles de la console autour de chaque boucle (les 8 cycles de la boucle vide sont soustraits). Les
résultats s'affichent à l'écran :

```text
cycles per call (640 calls each)

loop alone                     8
virtual tick()                23
plain method                  16
overlap with Rects           163
overlap with floats           54
```

Un appel virtuel coûte **7 cycles de plus** qu'un appel direct pour un corps aussi petit : il charge le pointeur de
vtable depuis l'objet, le pointeur de fonction depuis la table, et appelle à travers lui. (Ici, chaque appel charge
aussi le pointeur de l'objet depuis un tableau ; le [chapitre 7](07-inheritance-and-virtual.fr.md#ce-que-coûte-un-appel-virtuel)
mesure un 4 plus net avec le pointeur déjà en main. La conclusion est la même.) Sept cycles ne sont rien à côté de ce
que font les *corps* (l'`update()` d'un drone contient un `sin()` ; celui d'un char en fait bien plus). Le
jeu fait de l'ordre de 100 appels virtuels par trame, mise à jour et dessin compris, soit environ 700
cycles, 0,3 % du budget ; et le profil ci-dessus montre la même chose : `Pool::update()` et
`Pool::draw()`, qui contiennent la répartition, coûtent 6 % chacune, surtout pour les boucles qui l'entourent. La
conclusion pour ce jeu (et probablement pour la plupart des jeux que cette machine peut faire tourner) est que **la
répartition virtuelle ne vaut pas la peine d'être évitée.** Ce qui vaudrait la peine d'être évité, c'est une fonction
virtuelle qui ne fait presque rien et qui est appelée des milliers de fois, par tuile par exemple : c'est pourquoi le
`Layer` des tuiles a un seul `draw()` virtuel et que la boucle sur les tuiles n'en a pas.

Le même banc d'essai montre le coût de l'*autre* fonctionnalité du C++ qui a été tenue à l'écart du chemin critique.
Le `Rect::overlaps()` de la bibliothèque est élégant, et tester deux boîtes avec lui (en construisant d'abord deux `Rect`)
a pris **163 cycles** ; `Entity::touches()` avec quatre comparaisons de floats en a pris **54**. La différence vient de
la construction et de la copie des objets, que le transpileur transforme en appels et en écritures. Les types valeur
conviennent bien au code qui s'exécute quelques fois par trame ; dans une boucle qui peut tourner des centaines de
fois, écrivez l'arithmétique en clair.

**Le dessin.** Chaque `draw()` du jeu se termine par une ou deux commandes GPU, et les coûts diffèrent selon le type :
environ 73 commandes de dessin par trame, dont presque toutes sont des tuiles de 40 x 40 et de petits sprites. Ce
qu'il faut retenir, c'est l'ordre : le coût CPU d'un dessin est le travail *autour* de la commande GPU (`Sprite::draw()`
sélectionne la texture et la région, teste la mise à l'échelle et la rotation, et restaure la teinte ; un simple appel
à `draw_region_at` est bien moins cher), et le coût GPU est la surface. Un scroller est dominé par la surface de
son arrière-plan et les cycles de ses boucles, pas par le nombre de ses sprites.

## Le listing complet

Le jeu terminé se compose de ces fichiers dans [`examples/scroller/`](examples/scroller/) (lignes de code entre
parenthèses) :

| Fichier | |
|---|---|
| [`scroller.cpp`](examples/scroller/scroller.cpp) | indications, ressources, `TitleScene`, `PlayScene`, `EndScene`, `main()` (144) |
| [`world.hpp`](examples/scroller/world.hpp) | `World` (243) |
| [`entity.hpp`](examples/scroller/entity.hpp), [`actors.hpp`](examples/scroller/actors.hpp), [`actors.cpp`](examples/scroller/actors.cpp) | `Entity`, `Pool`, et toutes les classes dérivées d'`Entity` (94, 87, 172) |
| [`camera.hpp`](examples/scroller/camera.hpp), [`layers.hpp`](examples/scroller/layers.hpp), [`tilemap.hpp`](examples/scroller/tilemap.hpp) | `Camera`, `Layer`, `ParallaxLayer`, `TileMap`, `TileLayer` (22, 31, 69) |
| [`levels.hpp`](examples/scroller/levels.hpp) | `Wave`, `LevelDef` et les tables des deux niveaux (65) |
| [`make_assets.py`](examples/scroller/make_assets.py) | les images, le son, `layout.hpp` et les en-têtes du terrain |

## Compilez-le

```sh
cd examples/scroller
python3 make_assets.py                    # seulement pour régénérer assets/ (ils sont versionnés)
v32c++ --silence-unused-args -o obj/scroller.c scroller.cpp && ./Make.sh    # bin/scroller.v32
```

`Make.sh` est écrit par v32c++ ; la sortie va dans `obj/` et `bin/`, donc `rm -rf bin obj Make.sh
Make.bat` fait le ménage. Compilez avec `--compiler=v32cc` pour utiliser le compilateur C de la communauté (`bin/scroller.v32`
est le même jeu). Les étapes se compilent de la même façon, chacune depuis son propre dossier (`cd steps/step3`).

Les dossiers des étapes ne sont pas modifiés à la main. `steps/src/` contient la source maîtresse annotée de chaque
fichier source : une ligne `//@ N` ouvre un bloc qui existe à partir de l'étape N (`//@ N-M` : seulement aux étapes N à M),
`//@ end` le ferme, et `python3 steps/make_steps.py` écrit `steps/step1` à `steps/step4` ainsi que le jeu terminé,
sans aucun marqueur restant. Les listings de ce chapitre sont découpés dans ces fichiers.

## Idées pour aller plus loin

* **Découper l'arrière-plan.** Dessinez les étoiles sous forme de deux régions dont la somme fait un écran, comme
  mesuré plus haut : la charge du GPU baisse d'un tiers.
* **Une liste libre pour les réserves.** `acquire()` parcourt les emplacements ; une pile d'indices libres le rend
  constant. Est-ce que cela vaut la peine avec 24 emplacements ? Mesurez `Pool::acquire` dans un profil avant de décider.
* **Un boss.** Un `Enemy` avec quelques points de vie, un schéma de mouvement dans `update()` et pas de `kill()` avant
  qu'il en ait fini, et un type de `Wave` pour lui. Une troisième classe de `Layer` pourrait dessiner une couche de
  nuages plus proche.
* **Des bonus.** Une nouvelle classe dérivée d'`Entity` que le test `touches()` du vaisseau ramasse ; l'`onHit()` du
  vaisseau pourrait être l'endroit qui s'en occupe.
* **Un meilleur score** enregistré sur la carte mémoire, comme dans [Snake](14-tutorial-snake.fr.md).
* **Réduire le coût des collisions.** Sautez une réserve quand rien n'y est vivant (`aliveCount()` est là pour ça),
  ou ne testez les ennemis que contre les tirs qui sont devant eux.
* **Deux joueurs.** `Game` a déjà `pad2` ; un second `Ship` dans le monde et un second ensemble de tirs.

---

← [14. Tutoriel : Snake](14-tutorial-snake.fr.md) · [Index](README.fr.md) · [16. Conteneurs, chaînes et génériques](16-containers-strings-and-generics.fr.md) →
