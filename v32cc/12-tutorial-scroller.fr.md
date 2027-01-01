[English](12-tutorial-scroller.md) | [Español](12-tutorial-scroller.es.md) | **Français**

# 12. Tutoriel : un scroller

Pong avait deux raquettes et une balle, Snake une liste qui grandit sur une grille. Un **shoot'em up à défilement horizontal** (*side-scrolling shooter*) a un monde plus large que l'écran et *des dizaines de choses qui vont et viennent* : des tirs, des soucoupes, des chars, des balles ennemies, des explosions. Ce chapitre en construit un, **Starfall**, en étapes qui chacune se compilent et s'exécutent, et consacre ses mots à ce que le C tout simple rend naturel pour un tel jeu : des **structs et des tableaux fixes de structs servant de *pools*** avec un indicateur `alive`, des fonctions qui prennent un pointeur vers un pool ou vers un emplacement, des **tables constantes en ROM** pour les vagues et la carte de tuiles, une **caméra** qui n'est qu'un nombre, des couches de **parallaxe**, une **carte de tuiles** lue comme des données, des boîtes qui se chevauchent, la visée avec un **vecteur normalisé**, un gestionnaire de sons avec **une musique qui boucle sur son propre canal et se met en pause avec le jeu**, et une machine à états pour les écrans.

C'est le même jeu que les scrollers en [C++](../v32cxx/15-tutorial-scroller.fr.md), en [Lua](../v32lua/12-tutorial-scroller.fr.md) et en [assembleur](../v32as/13-tutorial-scroller.fr.md) : les nombres, les règles, les écrans, les vagues, les graphismes et le son sont fixés dans [`starfall.md`](../starfall.fr.md), et les fichiers de graphismes et de son sont identiques octet pour octet à ceux de la version C++. Ce qui diffère, c'est la forme du code. Ce n'est pas un portage : il n'y a ni classes, ni appels virtuels, ni allocation dynamique, seulement les données et les fonctions qui travaillent dessus.

Il vous faut le [chapitre 6](06-game-loop-and-timing.fr.md) (la trame et la machine à états), le [chapitre 7](07-graphics.fr.md) (les régions et le dessin), le [chapitre 8](08-input.fr.md) (le `Pad`) et le [chapitre 9](09-sound.fr.md) (les canaux), ainsi que les structs et les données `const` du [chapitre 5](05-c-on-vircon32.fr.md). Le [chapitre 10](10-tutorial-pong.fr.md) et le [chapitre 11](11-tutorial-snake.fr.md) ont construit les habitudes utilisées ici (une struct pour l'état, des fonctions qui prennent un pointeur vers elle, `change_state`) et elles ne sont pas réexpliquées. Les données des cartes et des vagues se limitent à de simples tableaux `const` ; le [chapitre 13](13-data-tilemaps-and-saves.fr.md) approfondit les données en ROM, les données `embedded` et les cartes de tuiles. Tout se trouve dans [`examples/scroller/`](examples/scroller/README.fr.md) : `scroller1.c` à `scroller8.c` sont les étapes et [`scroller.c`](examples/scroller/scroller.c) est le jeu terminé.

**Ce qui a été exécuté.** Chaque programme présenté ici a été compilé avec v32cc `20270101-release`, assemblé avec v32as `20270101-release`, empaqueté avec le `packrom` officiel, et exécuté sur v32sim `20270101-release` avec des entrées de manette scriptées (`--input=`), sans affichage, en prenant des captures d'écran à des trames choisies ; les images ci-dessous sont ces captures. Le son a été vérifié à partir de la trace SPU de v32sim (ce qui a été joué, sur quel canal, à quel volume, à quelle trame), et non à l'oreille.

## Sommaire

- [Comment lire ce chapitre](#comment-lire-ce-chapitre)
- [La conception](#la-conception)
  - [Les coordonnées et la caméra](#les-coordonnées-et-la-caméra)
  - [Pourquoi des pools](#pourquoi-des-pools)
  - [Le modèle de données](#le-modèle-de-données)
- [Les ressources](#les-ressources)
- [Étape 1 : la caméra et le fond](#étape-1--la-caméra-et-le-fond)
- [Étape 2 : le sol](#étape-2--le-sol)
- [Étape 3 : le vaisseau](#étape-3--le-vaisseau)
- [Étape 4 : les tirs, et le premier pool](#étape-4--les-tirs-et-le-premier-pool)
- [Étape 5 : les niveaux comme données, les vagues et les drones](#étape-5--les-niveaux-comme-données-les-vagues-et-les-drones)
- [Étape 6 : des chars qui se tiennent sur le sol](#étape-6--des-chars-qui-se-tiennent-sur-le-sol)
- [Étape 7 : collisions et dégâts](#étape-7--collisions-et-dégâts)
- [Étape 8 : son et musique](#étape-8--son-et-musique)
- [Étape 9 : les écrans, la pause et la fin](#étape-9--les-écrans-la-pause-et-la-fin)
- [Quatre leçons de C](#quatre-leçons-de-c)
- [Le vérifier par rapport à starfall.md](#le-vérifier-par-rapport-à-starfallmd)
- [Ce que ça coûte](#ce-que-ça-coûte)
- [Le programme terminé](#le-programme-terminé)
- [Compilez-le](#compilez-le)
- [Idées pour aller plus loin](#idées-pour-aller-plus-loin)

## Comment lire ce chapitre

| Fichier | Ce que c'est |
|---|---|
| `scroller1.c` | étape 1 : la caméra, et deux couches de parallaxe |
| `scroller2.c` | étape 2 : la carte de tuiles en ROM, `solid()`, `ground_top()`, ne dessiner que les tuiles à l'écran ; une sonde pour les essayer |
| `scroller3.c` | étape 3 : le vaisseau |
| `scroller4.c` | étape 4 : les tirs, et le pool |
| `scroller5.c` | étape 5 : `levels.h`, les vagues, les drones |
| `scroller6.c` | étape 6 : les chars et les tirs ennemis |
| `scroller7.c` | étape 7 : collisions, dégâts, explosions, vies, score, affichage tête haute : le jeu entier sur un niveau, sans son |
| `scroller8.c` | étape 8 : son et musique |
| `scroller.c` | étape 9, le jeu terminé : le titre, la pause, le niveau 2, l'écran de fin |
| `levels.h` | les deux niveaux : vitesse de défilement et vagues, sous forme de tables `const` |
| `art.h`, `pad.h`, `sfx.h`, `sounds.h` | les textures et les utilitaires de dessin ; le `Pad` du [chapitre 8](08-input.fr.md) ; le gestionnaire de sons du [chapitre 9](09-sound.fr.md), adapté ; les cinq indications de sons |
| `make_assets.py` | écrit les images, les sons et trois en-têtes générés |
| `layouts.c` | ne fait pas partie du jeu : le petit programme derrière [Quatre leçons de C](#quatre-leçons-de-c) |

Les étapes sont cumulatives, et un listing est du code *nouveau ou modifié*, extrait du fichier de cette étape. Compilez-en une comme avant ; `Make.sh` est réécrit pour chaque programme, donc compilez et lancez une étape à la fois ([chapitre 10](10-tutorial-pong.fr.md#comment-lire-ce-chapitre)) :

```sh
$ cd examples/scroller
$ python3 -I make_assets.py                     # seulement pour régénérer assets/ : ils sont versionnés
$ mkdir -p obj
$ v32cc scroller4.c -o obj/scroller4.asm --rom-xml obj/scroller4.xml && ./Make.sh
$ ls bin
scroller4.v32  scroller4Opt.v32
```

## La conception

### Les coordonnées et la caméra

Le monde fait 100 colonnes de tuiles de 40 pixels : **4000 pixels de large et 360 de haut**, la hauteur de l'écran, donc il n'y a pas de défilement vertical. La **caméra** est un seul `float` : le x dans le monde du bord gauche de l'écran. Elle commence à 0 et avance vers la droite de la vitesse de défilement du niveau à chaque trame, jusqu'à atteindre 4000 - 640 = 3360.

```text
world x:   0                    camera                camera + 640                      4000
           |----------------------|=====================|-------------------------------|
                                   the screen: what is drawn
 screen x = world x - camera       (a thing at world x = camera + 100 is drawn at x = 100)
```

Tout ce qui existe a une position dans le **monde**, et la logique du jeu ne mentionne jamais l'écran. Seul le code de dessin soustrait la caméra : `( int )( x - camera )`. Cette seule règle élimine toute une catégorie de bogues (un tir qui « se déplace avec la caméra » et n'arrive donc jamais), et elle rend la caméra facile à modifier : le vaisseau la suit (sa vitesse est celle de la caméra plus celle du joueur), les chars restent immobiles dans le monde et l'écran glisse devant eux. Les positions sont des floats parce que les vitesses ne sont pas entières : la caméra avance de 1,5 pixel par trame, un char de 0,4. Le cast `(int)` à la fin de chaque dessin tronque, comme le fait la version C++.

### Pourquoi des pools

Les tirs, les drones, les chars, les tirs ennemis et les explosions apparaissent et disparaissent sans arrêt. Il n'y a pas de `malloc` dans le dialecte d'origine (et avec la bibliothèque C, vous n'en voudriez pas ici) : la réponse habituelle est un **pool**, un tableau fixe de structs avec un indicateur `alive`. Un nouvel objet prend le premier emplacement qui n'est pas vivant ; un objet qui part rend son emplacement en effaçant l'indicateur. Le tableau est alloué une fois, en tant que partie d'une struct, et ne bouge jamais ; une boucle sur lui est un `for` et un `if( !alive ) continue`.

| Pool | Emplacements | Ce qui se passe quand il est plein |
|---|---|---|
| tirs | 24 | le tir n'est pas tiré |
| drones | 12 | le reste de la vague est sauté |
| chars | 6 | le reste de la vague est sauté |
| tirs ennemis | 12 | le char ne tire pas (et réessaie à la trame suivante) |
| explosions | 12 | l'explosion n'est pas dessinée (son son est quand même joué) |

Les tailles sont celles de `starfall.md`, et ce sont des garanties autant que des limites : le monde entier fait **333 mots** (`sizeof( World )` est replié en constante par le compilateur) et est effacé par un seul `memset` au début d'un niveau.

```mermaid
flowchart TD
    main["main : game_update, game_draw, end_frame"] --> gu[game_update]
    main --> gd[game_draw]
    gu --> up[update_play]
    up --> wu[world_update]
    wu --> cam[camera_update]
    wu --> wv[waves_update]
    wu --> mv["ship / tanks / drones / shots / enemy shots / blasts _update"]
    wu --> co[world_collide]
    gd --> wd[world_draw]
    wd --> dr["fond, sol, les pools, vaisseau, HUD"]
```

### Le modèle de données

| Chose | Nature | Ce qu'elle contient |
|---|---|---|
| `Ship`, `Shot`, `Drone`, `Tank`, `EnemyShot`, `Blast` | structs | un emplacement d'un pool : `alive`, la position, et ce dont seul ce type a besoin (`hp`, `flash`, `reload`, `age`...) |
| `World` | struct | un niveau en cours : la caméra, le niveau, le score et les vies, la phase et sa minuterie, le vaisseau et tous les pools |
| `Wave`, `Level` | structs dans des tables `const` | quand et quoi lancer ; carte, vitesse, vagues |
| `Game` | struct | ce qui survit à un niveau : l'état, la manette, la caméra du titre, le numéro de niveau, l'indicateur de pause |
| `find_free`, `FREE_SLOT` | fonction et macro | le premier emplacement libre de n'importe quel pool |
| `*_spawn`, `*_update`, `*_draw`, `*_hit` | fonctions sur `World*` | ce que fait un type ; elles ne vont jamais chercher une globale |
| `solid`, `ground_top`, `tile_at` | fonctions sur une `TileMap` | le sol sous forme de questions |

Il y a **une struct par type**, pas une struct pour tout. Un tir fait trois mots et un char sept ; une seule grosse `Entity` avec tous les membres gaspillerait la plupart de ses mots dans chaque emplacement et cacherait quels champs utilise un type. Le prix, c'est que les cinq pools ne peuvent pas partager de boucles, et les leçons de la fin disent ce que cela coûte (peu) et où cela se voit (dans `find_free`).

## Les ressources

Le jeu a deux textures et cinq sons, produits par [`make_assets.py`](examples/scroller/make_assets.py), qui est le script de la version C++ dont seule la sortie a changé : `sheet.png` (256 x 256 : trois tuiles de terrain, les trois images de flamme du vaisseau, deux drones, deux chars, les deux types de tir, cinq images d'explosion, l'icône de vie) et `backdrop.png` (640 x 500 : les étoiles, 640 x 360, au-dessus des montagnes, 640 x 140). Tous les fichiers sont **identiques, octet pour octet**, à ceux de la version C++ (vérifié avec `cmp`). Le script écrit aussi trois **en-têtes générés**, pour que les images et le code ne puissent pas diverger. [`layout.h`](examples/scroller/assets/layout.h) contient les numéros de régions et les tables de régions :

```c
#define MAP_ROWS     9        // lignes de chaque carte
#define MAP_COLS     100      // colonnes de chaque carte
#define TILE         40       // une tuile fait 40 x 40 pixels

#define SHEET_REGIONS 18
enum SheetRegion
{
    R_GRASS = 1,
    R_DIRT = 2,
    R_ROCK = 3,
    R_SHIP0 = 4,
    R_SHIP1 = 5,
    R_SHIP2 = 6,
    R_DRONE0 = 7,
    R_DRONE1 = 8,
    R_TANK0 = 9,
    R_TANK1 = 10,
    R_SHOT = 11,
    R_ENEMYSHOT = 12,
    R_BOOM0 = 13,
    R_BOOM1 = 14,
    R_BOOM2 = 15,
    R_BOOM3 = 16,
    R_BOOM4 = 17,
    R_LIFE = 18
};
```
```c
const RegionDef sheet_regions[ SHEET_REGIONS + 1 ] =
{
    [ R_GRASS ] = { 0, 0, 39, 39, 0, 0 },
    [ R_DIRT ] = { 40, 0, 79, 39, 40, 0 },
    [ R_ROCK ] = { 80, 0, 119, 39, 80, 0 },
    [ R_SHIP0 ] = { 0, 40, 39, 63, 20, 52 },
    [ R_SHIP1 ] = { 40, 40, 79, 63, 60, 52 },
```

Les numéros commencent à 1, comme dans la version C++, donc l'entrée 0 de chaque table est inutilisée. Le point d'ancrage d'une région est donné en coordonnées de **texture**, comme le veut `define_region` ([chapitre 7](07-graphics.fr.md#régions-et-points-dancrage)) : le vaisseau 0 est le rectangle (0, 40) à (39, 63) avec son point d'ancrage en (20, 52), son centre. Le point d'ancrage de chaque sprite est son centre, donc un objet est dessiné *à sa position* ; les points d'ancrage des tuiles de terrain sont leurs coins supérieurs gauches. `terrain1.h` et `terrain2.h` contiennent les cartes, une chaîne par ligne :

```c
const char* const terrain1[ MAP_ROWS ] =
{
    ".........................RRRRRRRRRRRRRRRRRRRRRRRRR.....RRRR.....RR.......RRRRRR.....................",
    "............................RR......................................................................",
```
```text
   ...  (seven more rows of 100 characters: '.' empty, '=' grass, '#' dirt, 'R' rock; the last has the ground)
```

> [!NOTE]
> Les tailles sont des `#define` (`MAP_ROWS`, `SHEET_REGIONS`...), jamais des `const int`. v32cc, comme le C, n'accepte pas un objet `const` là où une constante est requise : `int a[ N ];` ou `int b = N * 2;` avec `const int N = 4;` provoque l'erreur *"'N' is a const object, not a constant expression in C: use a #define or an enum constant"* ([chapitre 5](05-c-on-vircon32.fr.md#là-où-les-deux-diffèrent), [chapitre 16](16-replacing-the-stock-compiler.fr.md#où-le-dialecte-dorigine-et-le-c-diffèrent)). Le compilateur d'origine acceptait les deux ; les commentaires du scroller C++ disent la même chose. `const char* const terrain1[ MAP_ROWS ]` est un tableau de pointeurs vers des chaînes, entièrement `const`, donc entièrement en ROM ([chapitre 5](05-c-on-vircon32.fr.md#const-la-rom-et-lemplacement-des-données)) : lire une tuile, ce sont deux chargements, `map[ row ][ col ]`.

Les en-têtes sont ceux qu'inclut l'[`art.h`](examples/scroller/art.h) des programmes : il déclare `RegionDef`, inclut le `layout.h` généré, et fournit `define_regions()` (une boucle sur chaque table), `put()` et `put_tinted()` pour les sprites, ainsi que `text_at()`, `text_centered()`, `text_right()` et `number_at()` pour la police du BIOS dans n'importe quelle taille et couleur.

## Étape 1 : la caméra et le fond

[`scroller1.c`](examples/scroller/scroller1.c) a un `World` avec un seul membre, la caméra, et une boucle qui la déplace. Deux couches de fond sont dessinées à une fraction de la caméra : les étoiles (facteur 0,1, haut à y = 0) et les montagnes (facteur 0,35, haut à y = 220). Plus une couche est lointaine, moins elle bouge : c'est tout ce qu'est la *parallaxe*.

```c
// une trame de logique : la caméra avance vers la droite, et revient au début à la fin du monde
void world_update( World* w )
{
    w->camera += SCROLL_SPEED;
    if( w->camera >= CAMERA_END )
        w->camera = 0;
}

// dessine une image de fond, décalée vers la gauche de sa part de la caméra. L'image fait 640 de large et
// se répète : quand le décalage est supérieur à 0, une seconde copie comble le vide à droite
void draw_layer( int region, int top, float factor, float camera )
{
    int offset = ( int )( camera * factor ) % LAYER_W;      // 0 .. 639

    select_texture( TEX_BACKDROP );
    select_region( region );
    draw_region_at( -offset, top );
    if( offset > 0 )
        draw_region_at( LAYER_W - offset, top );
}
```

Une image de 640 pixels de large, décalée vers la gauche de `offset`, laisse un vide de `offset` pixels sur son bord droit ; une seconde copie dessinée à `640 - offset` le comble, et quand le décalage est 0, il n'y a rien à combler. Le décalage est la partie entière en pixels de `camera * factor`, modulo 640, donc il reboucle sans couture : les montagnes sont dessinées à partir de sinusoïdes d'un nombre entier de cycles exactement pour cette raison. À la fin du monde, cette étape repart de 0, pour que vous puissiez voir les couches se répéter ; à partir de l'étape 3, la caméra s'y arrête.

> [!TIP]
> Un dessin coûte la **taille de sa région**, qu'il soit à l'écran ou non ([chapitre 7](07-graphics.fr.md#le-budget-de-pixels)). Les étoiles font 640 x 360 et, chaque fois que le décalage n'est pas 0, sont dessinées deux fois : 460 800 pixels, un cinquième du budget du GPU, pour un fond. C'est ce qui coûte le plus cher dans le jeu, et [Ce que ça coûte](#ce-que-ça-coûte) le mesure.

## Étape 2 : le sol

[`scroller2.c`](examples/scroller/scroller2.c) ajoute la carte de tuiles et trois petites fonctions qui la transforment en questions.

```c
// le caractère de tuile à une colonne et une ligne de la carte ; '.' (vide) en dehors
char tile_at( TileMap map, int col, int row )
{
    if( col < 0 || col >= MAP_COLS || row < 0 || row >= MAP_ROWS )
        return '.';
    return map[ row ][ col ];
}

// le point du monde (x, y) est-il dans une tuile non vide ?
int solid( TileMap map, float x, float y )
{
    return tile_at( map, ( int )x / TILE, ( int )y / TILE ) != '.';
}

// le y du dessus du sol dans une colonne : la première tuile d'herbe en partant du haut, ou le bas du
// monde (MAP_ROWS * TILE = 360) quand la colonne n'a pas d'herbe
int ground_top( TileMap map, int col )
{
    for( int row = 0; row < MAP_ROWS; row++ )
    {
        if( tile_at( map, col, row ) == '=' )
            return row * TILE;
    }
    return MAP_ROWS * TILE;
}
```

`solid( x, y )` répond à « le point du monde est-il dans une tuile non vide », et `tile_at` renvoie `'.'` en dehors de la carte, donc rien n'est solide au-delà des bords. (`( int )x / TILE` tronque vers zéro, donc un point juste à gauche de la carte, x = -10, est en colonne 0, pas -1 ; rien dans le jeu n'y va.) `ground_top( column )` est le y de la première tuile d'herbe en partant du haut, la surface du sol, ou 360 pour une colonne qui n'en a pas.

Dessiner le sol est l'autre moitié. La carte fait 100 colonnes, l'écran en montre 17 (16 tuiles entières plus une partie d'une autre, quelle que soit la fraction de la caméra), donc la boucle ne couvre que celles-là, et saute les tuiles vides ; elle récupère la chaîne de chaque ligne une fois, en dehors de la boucle interne :

```c
// dessine le sol : seulement les colonnes à l'écran, et seulement les tuiles non vides
void draw_ground( TileMap map, float camera )
{
    int cam_x = ( int )camera;
    int first = cam_x / TILE;
    int last = first + screen_width / TILE;     // 16 colonnes plus loin : 17 couvrent l'écran quel que soit le décalage

    if( last >= MAP_COLS )
        last = MAP_COLS - 1;

    select_texture( TEX_SHEET );
    for( int row = 0; row < MAP_ROWS; row++ )
    {
        const char* line = map[ row ];
        int y = row * TILE;

        for( int col = first; col <= last; col++ )
        {
            char tile = line[ col ];

            if( tile == '.' )
                continue;
            select_region( tile == '=' ? R_GRASS : tile == '#' ? R_DIRT : R_ROCK );
            draw_region_at( col * TILE - cam_x, y );
        }
    }
}
```

Le programme a une **sonde**, le point rouge, que la croix directionnelle déplace sur l'écran. Le texte indique si le point situé dessous est `SOLID` ou `EMPTY`, et une icône de vie se pose sur le dessus du sol dans la colonne de la sonde :

![Étape 2 : le sol qui défile, la sonde (un point rouge) au-dessus du sol, le texte EMPTY et GROUND TOP 320](images/ch12-step2-probe.png)

Faites voler la sonde dans l'herbe et le texte change ; déplacez-la au-dessus du sol bas et l'icône descend à y = 320, une tuile au-dessus du bas. C'est le seul test dont le reste du jeu a besoin sur la carte, et `solid` et `ground_top` sont tout ce que demandent jamais le char, le tir et le vaisseau.

## Étape 3 : le vaisseau

[`scroller3.c`](examples/scroller/scroller3.c) abandonne la sonde au profit du vaisseau : une struct, une fonction d'apparition, une mise à jour, cinq points de son contour qui ne doivent pas être dans le sol.

```c
typedef struct
{
    int   alive;            // 1 tant qu'il vole
    float x, y;             // le centre, en pixels du monde
    int   protection;       // trames de protection restantes : il ne peut pas être touché, et il clignote
    int   anim;             // compteur d'images de la flamme
} Ship;
```
```c
// place le vaisseau à son point de départ, relativement à la caméra, protégé pendant un moment
void ship_spawn( World* w )
{
    w->ship = ( Ship ){ .alive = 1, .x = w->camera + SHIP_START_X, .y = SHIP_START_Y, .protection = SHIP_PROTECTION };
}

// fait voler le vaisseau : la vitesse de la caméra plus celle du joueur, en le gardant dans l'écran
void ship_update( World* w, const Pad* pad )
{
    Ship* s = &w->ship;
    int dx, dy;

    pad_direction( pad, &dx, &dy );
    s->x += SCROLL_SPEED + dx * SHIP_SPEED;         // il suit la caméra, et se déplace par-dessus
    s->y += dy * SHIP_SPEED;

    if( s->x < w->camera + SHIP_MARGIN_X )                s->x = w->camera + SHIP_MARGIN_X;
    if( s->x > w->camera + screen_width - SHIP_MARGIN_X ) s->x = w->camera + screen_width - SHIP_MARGIN_X;
    if( s->y < SHIP_MIN_Y )                               s->y = SHIP_MIN_Y;
    if( s->y > SHIP_MAX_Y )                               s->y = SHIP_MAX_Y;

    s->anim = ( s->anim + 1 ) % ( SHIP_FRAMES * SHIP_FRAME_TICKS );
    if( s->protection > 0 )
        s->protection--;
}

// l'un des cinq points du contour du vaisseau est-il dans une tuile solide ?
int ship_in_terrain( const World* w )
{
    float x = w->ship.x;
    float y = w->ship.y;

    return solid( w->map, x + 18, y ) || solid( w->map, x - 18, y - 8 ) || solid( w->map, x - 18, y + 8 ) ||
           solid( w->map, x, y + 11 ) || solid( w->map, x, y - 11 );
}

// le vaisseau est touché : retour au départ, protégé. Rien ne se passe tant qu'il est protégé.
void ship_hit( World* w )
{
    if( !w->ship.alive || w->ship.protection > 0 )
        return;
    w->hits++;
    ship_spawn( w );
}
```

* **Il suit la caméra.** Sa vitesse est la vitesse de défilement plus les 3 pixels par trame du joueur dans chaque direction : croix directionnelle relâchée, il garde sa place à l'écran, et avec LEFT il recule. Les limites sont à 24 pixels des côtés de l'écran et de 20 à 340 verticalement. À la fin du monde, la caméra s'arrête et le vaisseau continue de buter contre la limite droite.
* **Un littéral de struct comme apparition.** `( Ship ){ .alive = 1, .x = ..., .y = ..., .protection = 120 }` construit la struct entière avec tous les autres membres à zéro et la copie par-dessus l'ancienne, c'est pourquoi une réapparition oublie le temps de recharge et l'image de la flamme sans une ligne pour chacun. Le compilateur construit le temporaire sur la pile, l'efface et le copie ([plus bas](#quatre-leçons-de-c)).
* **La protection** est décomptée à partir de 120 trames ; le vaisseau n'est dessiné que tant que `( protection / 4 ) % 2 == 0`, donc il clignote quatre trames allumé, quatre éteint, et est toujours dessiné à 0.
* **Le sol fait mal.** `ship_in_terrain` teste cinq points (le nez, les deux coins de queue, le ventre et le dos), qui forment le contour du vaisseau plutôt que sa boîte : il peut voler très près du sol. À cette étape, un impact ne fait que compter (`HITS`) et renvoyer le vaisseau au départ ; l'étape 7 en fait une vie.

## Étape 4 : les tirs, et le premier pool

[`scroller4.c`](examples/scroller/scroller4.c) ajoute les tirs du joueur, et avec eux le premier pool. Prendre un emplacement se fait de la même façon pour tous les pools, donc il y a une seule fonction pour cela :

```c
// l'indice du premier emplacement libre d'un pool, ou -1 quand tous les emplacements sont vivants. Un pool est un tableau de structs
// qui ont chacune un membre `alive` : `alive` pointe vers l'indicateur du premier emplacement, et l'indicateur de l'emplacement suivant
// est `stride` mots plus loin (la taille d'une struct, qui sur cette machine compte des mots, vaut exactement cela)
int find_free( const int* alive, int count, int stride )
{
    for( int i = 0; i < count; i++ )
    {
        if( !alive[ i * stride ] )
            return i;
    }
    return -1;
}

// find_free pour un pool entier : son premier indicateur, sa longueur et la taille d'un emplacement
#define FREE_SLOT( pool )  find_free( &( pool )[ 0 ].alive, sizeof( pool ) / sizeof( ( pool )[ 0 ] ), sizeof( ( pool )[ 0 ] ) )
```

Un pool est un tableau de structs qui ont chacune un membre `alive`. `find_free` reçoit l'adresse de l'indicateur du premier emplacement, le nombre d'emplacements et le **pas** (*stride*), la distance en mots entre l'indicateur d'un emplacement et le suivant, qui vaut exactement le `sizeof` d'un emplacement, parce que sur cette machine `sizeof` compte des mots ([chapitre 5](05-c-on-vircon32.fr.md#la-machine-à-mots)). La macro remplit les trois à partir du tableau lui-même, donc `FREE_SLOT( w->shots )` est correct pour n'importe quel pool et ne peut pas recevoir une mauvaise longueur. (`sizeof( pool ) / sizeof( ( pool )[ 0 ] )` est replié par le compilateur : le site d'appel charge les constantes 24 et 3.) Le prix, c'est qu'elle repose sur la disposition de la struct : c'est une convention, `alive` doit être un `int`, et un pool qui ne la suit pas se comportera mal sans avertissement. L'alternative simple est une boucle de trois lignes par pool ; avec cinq pools, la version partagée l'emporte.

```c
// lance l'un des tirs du joueur depuis (x, y) ; si tous les emplacements sont vivants, ne fait rien
void shot_fire( World* w, float x, float y )
{
    int i = FREE_SLOT( w->shots );

    if( i >= 0 )
        w->shots[ i ] = ( Shot ){ .alive = 1, .x = x, .y = y };
}

// déplace chaque tir ; un tir sorti de l'écran par la droite, ou dans le sol, disparaît
void shots_update( World* w )
{
    for( int i = 0; i < MAX_SHOTS; i++ )
    {
        Shot* s = &w->shots[ i ];

        if( !s->alive )
            continue;
        s->x += SHOT_SPEED + SCROLL_SPEED;
        if( s->x > w->camera + screen_width + 20 || solid( w->map, s->x, s->y ) )
            s->alive = 0;
    }
}
```

Un tir est créé avec le même littéral composé que le vaisseau. Il avance de `7 + scroll` pixels par trame, plus vite que la caméra, et meurt quand il dépasse de 20 pixels le bord droit de l'écran ou quand son centre est dans une tuile solide. Le vaisseau tire tant que A est maintenu et que son temps de recharge vaut 0, un tir toutes les 7 trames, 8,6 par seconde :

```c
    if( s->cooldown > 0 )
        s->cooldown--;
    if( pad_held( pad, PAD_A ) && s->cooldown == 0 )
    {
        shot_fire( w, s->x + SHIP_MUZZLE_X, s->y );
        s->cooldown = SHIP_COOLDOWN;
    }
```

Le dessin saute ce qui ne peut pas être vu. `on_screen` est un test à deux comparaisons, appliqué avant chaque `put` :

```c
// un objet centré au x du monde, large de `half` pixels de chaque côté, est-il à l'écran ?
int on_screen( const World* w, float x, float half )
{
    return x + half > w->camera && x - half < w->camera + screen_width;
}

// dessine les tirs qui sont à l'écran
void shots_draw( const World* w )
{
    for( int i = 0; i < MAX_SHOTS; i++ )
    {
        const Shot* s = &w->shots[ i ];

        if( s->alive && on_screen( w, s->x, SHOT_HALF_W + 4 ) )
            put( R_SHOT, ( int )( s->x - w->camera ), ( int )s->y );
    }
}
```

## Étape 5 : les niveaux comme données, les vagues et les drones

Un niveau, c'est une carte, une vitesse de défilement et une liste de vagues, et le code du jeu ne doit jamais mentionner un niveau particulier. [`levels.h`](examples/scroller/levels.h) les contient sous forme de tables `const` :

```c
enum Kind { KIND_DRONE, KIND_TANK };

// « Quand le bord droit de l'écran (plus un peu) atteint le x du monde, lancer `count` ennemis de ce
// type, le premier en x et les autres `gap` pixels plus à droite, à la hauteur y. » Un char ignore y : il
// se tient sur le sol où qu'il soit.
typedef struct
{
    int x;
    int kind;
    int count;
    int y;
    int gap;
} Wave;
```

Les vagues sont triées par x, et chaque table **se termine par une sentinelle**, une vague dont le x vaut -1, ce qu'aucune vraie vague n'a ; la table n'a donc pas besoin de longueur, et une boucle peut s'y arrêter :

```c
const Wave level1_waves[] =
{
    {  700, KIND_DRONE, 4, 150,  50 },
    { 1000, KIND_DRONE, 3, 120,  60 },
    { 1150, KIND_TANK,  1,   0,   0 },
```
```text
    ...   (ten more waves)
    {   -1, 0,          0,   0,   0 },      // the end of the table
};
```

Un niveau et la table des niveaux viennent ensuite :

```c
// un niveau : son nom pour l'affichage tête haute, sa carte, la vitesse de la caméra, ses vagues
typedef struct
{
    const char* name;
    TileMap     map;
    float       scroll;         // vitesse de la caméra, en pixels du monde par trame
    const Wave* waves;
} Level;

#define LEVEL_COUNT  2

const Level levels[ LEVEL_COUNT ] =
{
    { "SECTOR 1", terrain1, 1.5, level1_waves },
    { "SECTOR 2", terrain2, 2.0, level2_waves },
};
```

Tout est `const`, donc tout est en ROM : `levels[ 1 ].waves` est un pointeur vers la ROM et `levels[ 1 ].map` un pointeur vers la seconde carte. Deux niveaux, ce sont deux lignes de données ; un troisième serait une ligne de plus et sa table.

`world_start` efface le monde et le fait pointer vers un niveau, et les vagues sont lancées à mesure que la caméra avance :

```c
// lance chaque vague qui est due : la table est triée, donc il suffit d'interroger la suivante
void waves_update( World* w )
{
    const Wave* wave = &w->level->waves[ w->next_wave ];

    while( wave->x >= 0 && w->camera + screen_width + WAVE_LEAD >= wave->x )
    {
        launch( w, wave );
        w->next_wave++;
        wave = &w->level->waves[ w->next_wave ];
    }
}

// lance les ennemis d'une vague : `count` d'entre eux, espacés de `gap` pixels, le premier au x de la vague
void launch( World* w, const Wave* wave )
{
    for( int i = 0; i < wave->count; i++ )
    {
        float x = wave->x + i * wave->gap;

        if( !drone_spawn( w, x, wave->y ) )
            break;                                  // aucun emplacement libre : le reste de la vague est sauté
    }
}

// place le monde au début d'un niveau
void world_start( World* w, int level )
{
    memset( w, 0, sizeof( World ) );
    w->level = &levels[ level ];
    w->map = w->level->map;
    w->scroll = w->level->scroll;
    ship_spawn( w );
}
```

`waves_update` n'interroge que la vague **suivante** (la table est triée), et lance chaque vague due dans une même trame (deux vagues du niveau 2 partagent x = 2300). `launch` place `count` ennemis espacés de `gap` pixels et s'arrête au premier pool plein. Une vague est lancée quand le bord droit de l'écran plus 60 atteint son x, donc ses ennemis commencent juste au-delà de l'écran.

Le drone est le premier ennemi : une struct avec une hauteur de base, une phase et un compteur d'animation.

```c
// lance un drone en (x, y). Renvoie 0, sans rien faire, si tous les emplacements sont vivants.
int drone_spawn( World* w, float x, float y )
{
    int i = FREE_SLOT( w->drones );

    if( i < 0 )
        return 0;
    w->drones[ i ] = ( Drone ){ .alive = 1, .x = x, .y = y, .base_y = y, .phase = x * DRONE_PHASE_SKEW };
    return 1;
}

// déplace chaque drone le long de son onde ; un drone passé derrière la caméra disparaît
void drones_update( World* w )
{
    for( int i = 0; i < MAX_DRONES; i++ )
    {
        Drone* d = &w->drones[ i ];

        if( !d->alive )
            continue;
        d->phase += DRONE_PHASE_STEP;               // avant d'être utilisée : la première trame est déjà un pas plus loin
        d->x -= DRONE_SPEED;
        d->y = d->base_y + DRONE_AMPLITUDE * sin( d->phase );
        d->anim = ( d->anim + 1 ) % ( DRONE_FRAMES * DRONE_FRAME_TICKS );
        if( d->x < w->camera - 40 )
            d->alive = 0;
    }
}
```

La phase commence à `x * 0.02`, donc des drones alignés sont décalés les uns par rapport aux autres, et augmente de 0,07 à chaque trame *avant* d'être utilisée ; la hauteur vaut `base_y + 32 * sin( phase )`. `sin` est une seule instruction de la machine, la fonction de `math.h` ne fait que l'envelopper. Un drone disparaît quand il est 40 pixels derrière la caméra.

## Étape 6 : des chars qui se tiennent sur le sol

[`scroller6.c`](examples/scroller/scroller6.c) ajoute le char et son tir. Regardez la ligne qui compte :

```c
// déplace chaque char : il suit le sol, tire quand il le peut, et disparaît une fois derrière la caméra
void tanks_update( World* w )
{
    for( int i = 0; i < MAX_TANKS; i++ )
    {
        Tank* t = &w->tanks[ i ];

        if( !t->alive )
            continue;
        t->x -= TANK_SPEED;
        t->y = ground_top( w->map, ( int )t->x / TILE ) - TANK_HALF_H;      // sur le sol, à chaque trame
        t->anim = ( t->anim + 1 ) % ( TANK_FRAMES * TANK_FRAME_TICKS );

        if( t->reload > 0 )
            t->reload--;
        if( t->reload == 0 && w->ship.alive && t->x - w->ship.x > TANK_RANGE &&
            t->x > w->camera && t->x < w->camera + screen_width )
        {
            enemy_fire( w, t->x, t->y - TANK_MUZZLE_Y, w->ship.x - t->x, w->ship.y - t->y );
            t->reload = TANK_RELOAD;
        }
        if( t->x < w->camera - 60 )
            t->alive = 0;
    }
}
```

**`t->y = ground_top( ... ) - TANK_HALF_H` s'exécute à chaque trame.** La hauteur du char n'est pas stockée à son apparition puis laissée telle quelle ; elle est *déduite* de la carte, de la colonne sous le char, à chaque trame. (`tank_spawn` ne prend même pas de y : le y d'un char dans la table des vagues est ignoré.) La raison est dans les nombres. Le char avance de 0,4 pixel par trame, donc il traverse une tuile de 40 pixels en 100 trames ; le sol est un escalier, et partout où il monte ou descend d'une tuile, le char doit suivre. Un y calculé une fois à l'apparition serait juste pour exactement une colonne : le char flotterait au-dessus d'une vallée et s'enfoncerait dans une colline. Un y calculé à chaque trame est juste où que soit le char, quelle que soit la carte, et la carte est une donnée à qui l'on n'a jamais besoin de parler des chars. C'est de nouveau la leçon de l'indice de queue de Snake : **ne stockez pas ce que vous pouvez calculer, quand la copie stockée doit être maintenue en accord avec ce dont elle provient.** Cela coûte un appel à `ground_top` par char vivant et par trame, au plus neuf lectures de tuiles.

![L'étape 6 dans le jeu terminé : un char sur l'herbe près du bord inférieur tire sur le vaisseau](images/ch12-play.png)

(L'image est celle du jeu terminé, trame 500 de l'exécution décrite dans [Le vérifier par rapport à starfall.md](#le-vérifier-par-rapport-à-starfallmd) : le char se tient sur le sol, un drone ondule au-dessus, une explosion est en cours, et le tir du char, le petit point rouge, vole vers l'endroit où se trouvait le vaisseau.)

**La visée.** Le char tire quand son rechargement est terminé, que le vaisseau est vivant, que le char est **plus de 100 pixels devant le vaisseau** (`tank.x - ship.x > 100` : le char est à droite du vaisseau), et que le char est à l'écran. Le tir part de la bouche du canon, `( x, y - 14 )`, et vole vers le vaisseau selon un **vecteur normalisé** :

```c
// tire un tir ennemi depuis (x, y) dans la direction (dx, dy), qui n'a pas besoin d'être de longueur 1
void enemy_fire( World* w, float x, float y, float dx, float dy )
{
    int i = FREE_SLOT( w->enemy_shots );
    float length = sqrt( dx * dx + dy * dy );

    if( i < 0 || length == 0 )
        return;
    w->enemy_shots[ i ] = ( EnemyShot ){ .alive = 1, .x = x, .y = y,
                                         .vx = dx / length * ENEMY_SHOT_SPEED, .vy = dy / length * ENEMY_SHOT_SPEED };
}
```

Le vecteur du char au vaisseau est `( dx, dy )` ; sa longueur est `sqrt( dx*dx + dy*dy )` ; diviser par elle donne un vecteur de longueur 1 qui pointe dans la même direction, et multiplier par 2,5 donne un tir dont la **vitesse est de 2,5 pixels par trame quelle que soit la direction**. Sans la division, un vaisseau à 300 pixels serait visé par une balle 300 / 2,5 = 120 fois trop rapide. (La visée est prise depuis le centre du char, comme dans la référence, et la bouche du canon n'est que l'endroit d'où le tir est dessiné.) Un vecteur de longueur nulle provoquerait une division par zéro, ce qui sur cette machine arrête le programme ([chapitre 5](05-c-on-vircon32.fr.md#quand-le-cpu-vous-arrête)), donc il est refusé d'abord ; cela ne peut pas arriver avec une portée de 100 pixels, mais la ligne ne coûte rien. Le tir a une vélocité et pas de gravité, et meurt hors de l'écran, en dehors de 0 à 360, ou dans une tuile solide.

## Étape 7 : collisions et dégâts

[`scroller7.c`](examples/scroller/scroller7.c) en fait un jeu. Le fichier a suffisamment grandi pour être mis en ordre : faire apparaître les objets, les dégâts, la mise à jour, les collisions, le dessin ; chaque fonction n'appelle que des fonctions situées au-dessus d'elle, car le C n'a alors pas besoin de prototypes.

**Les boîtes.** Deux boîtes se chevauchent quand la distance entre leurs centres est inférieure à la somme de leurs demi-tailles sur les deux axes. Les sommes sont données par l'appelant sous forme de constantes, que le compilateur additionne :

```c
// deux boîtes de collision se chevauchent-elles ? Deux centres, et les sommes des deux demi-tailles
int overlap( float ax, float ay, float bx, float by, float half_w, float half_h )
{
    float dx = ax - bx;
    float dy = ay - by;

    if( dx < 0 )
        dx = -dx;
    if( dy < 0 )
        dy = -dy;
    return dx < half_w && dy < half_h;
}
```

**Les dégâts.** Les ennemis ont des points de vie (drone 2, char 5) et un flash d'impact. Un impact prend un pointeur vers l'emplacement, car une copie ne changerait rien :

```c
// un drone perd des points de vie et clignote ; à zéro il explose et son score est versé
void drone_hit( World* w, Drone* d, int damage )
{
    d->hp -= damage;
    d->flash = HIT_FLASH;
    if( d->hp <= 0 )
    {
        d->alive = 0;
        explode( w, d->x, d->y );
        w->score += DRONE_SCORE;
    }
}

// le vaisseau est touché : une explosion, une vie de moins, et soit la fin soit un nouveau départ. Rien ne se passe tant que le
// vaisseau est protégé, ou déjà disparu.
void ship_hit( World* w )
{
    if( !w->ship.alive || w->ship.protection > 0 )
        return;

    explode( w, w->ship.x, w->ship.y );
    w->lives--;
    if( w->lives <= 0 )
    {
        w->ship.alive = 0;
        w->phase = PHASE_LOST;
        w->timer = LOST_FRAMES;
        return;
    }
    ship_spawn( w );                                // retour à la position de départ, protégé pendant un moment
}
```

À 0 point de vie, l'ennemi meurt aussitôt : une explosion à sa position, le score ajouté. Le flash est une **teinte rouge** (`0xFF6060FF`, dans l'ordre `0xAABBGGRR`) pendant quatre trames, que `draw_enemy` applique avec `put_tinted`. Le vaisseau, quand il est touché, explose, perd une vie et soit réapparaît, protégé, soit disparaît pour de bon ; sans vie restante, le niveau est *perdu* et 150 trames plus tard la partie se termine.

**Les règles, dans l'ordre.** `world_collide` suit `starfall.md` : le vaisseau contre le sol ; chaque tir contre les drones, puis les chars (un tir touche **au plus un** ennemi, le premier qu'il chevauche, et il est consommé) ; puis, si le vaisseau est vivant, le vaisseau contre les drones, les chars et les tirs ennemis, où la première chose chevauchée dans chaque groupe subit 5 points de dégâts (donc meurt) et le vaisseau est touché.

```c
// un tir contre les ennemis : le premier drone ou char qu'il chevauche subit un point de dégâts, et le tir est consommé
void shot_collide( World* w, Shot* s )
{
    for( int i = 0; i < MAX_DRONES; i++ )
    {
        Drone* d = &w->drones[ i ];

        if( d->alive && overlap( s->x, s->y, d->x, d->y, SHOT_HALF_W + DRONE_HALF_W, SHOT_HALF_H + DRONE_HALF_H ) )
        {
            drone_hit( w, d, 1 );
            s->alive = 0;
            return;
        }
    }
    for( int i = 0; i < MAX_TANKS; i++ )
    {
        Tank* t = &w->tanks[ i ];

        if( t->alive && overlap( s->x, s->y, t->x, t->y, SHOT_HALF_W + TANK_HALF_W, SHOT_HALF_H + TANK_HALF_H ) )
        {
            tank_hit( w, t, 1 );
            s->alive = 0;
            return;
        }
    }
}

// toutes les collisions d'une trame, dans l'ordre que donnent les règles
void world_collide( World* w )
{
    if( w->ship.alive && ship_in_terrain( w ) )
        ship_hit( w );
    for( int i = 0; i < MAX_SHOTS; i++ )
    {
        if( w->shots[ i ].alive )
            shot_collide( w, &w->shots[ i ] );
    }
    if( w->ship.alive )
        ship_collide( w );
}
```

> [!NOTE]
> Les trois groupes de `ship_collide` sont des boucles séparées, comme dans la référence C++, donc dans une même trame un vaisseau qui touche un drone *et* un tir ennemi détruit les deux, bien que seul le premier impact compte (le second trouve le vaisseau protégé). `starfall.md` dit « seule la première chose chevauchée compte » ; le comportement du code, que définit la référence, est celui présenté ici.

**La fin du niveau.** La caméra s'arrête à 3360 et la réussite lance une minuterie de 180 trames ; un niveau perdu en lance une de 150. Les deux sont dans la phase et la minuterie du `World`, et `world_update` fait d'abord avancer la minuterie, puis déplace la caméra, puis lance les vagues, déplace tout et teste les collisions :

```c
// la caméra avance vers la droite ; à la fin du monde elle s'arrête, et le niveau est réussi (une fois)
void camera_update( World* w )
{
    if( w->camera < CAMERA_END )
    {
        w->camera += w->scroll;
        return;
    }
    w->camera = CAMERA_END;
    if( w->phase == PHASE_PLAYING )
    {
        w->phase = PHASE_CLEARED;
        w->timer = CLEAR_FRAMES;
    }
}

// une trame du niveau, dans l'ordre des règles : minuterie, caméra, vagues, objets mobiles, collisions
void world_update( World* w, const Pad* pad )
{
    if( w->phase != PHASE_PLAYING && w->timer > 0 )
        w->timer--;
    camera_update( w );
    waves_update( w );
    if( w->ship.alive )
        ship_update( w, pad );
    tanks_update( w );
    drones_update( w );
    shots_update( w );
    enemy_shots_update( w );
    blasts_update( w );
    world_collide( w );
}
```

À la fin de l'étape 7, `main` relance simplement le niveau 1 quand le niveau est réussi ou perdu.

## Étape 8 : son et musique

Le son est un en-tête, [`sfx.h`](examples/scroller/sfx.h), adapté du gestionnaire du [chapitre 9](09-sound.fr.md#un-gestionnaire-de-son) de trois façons, chacune pour une raison propre à ce jeu. **Les effets prennent n'importe quel canal libre**, pas un canal fixe : une explosion, un impact et un tir peuvent survenir dans la même trame et ne doivent pas se couper. **La musique est une piste en boucle sur son propre canal** (le dernier, 15, comme au chapitre 9) avec un démarrage immédiat, un arrêt, une pause et une reprise ; il n'y a pas de fondus. **Les volumes** sont ceux de `starfall.md` : musique 0,7, tir 0,35, explosion 0,6, impact 0,8, réussite 0,7.

```c
// joue un effet sur le premier canal d'effets libre et renvoie le canal, ou -1 si tous sont occupés : l'effet
// est alors abandonné, ce que veut un jeu (un son qu'on ne peut pas entendre ne vaut pas une coupure)
int sfx_play( int effect )
{
    const Effect* e = &effects[ effect ];

    for( int c = 0; c < EFFECT_CHANNELS; c++ )
    {
        if( get_channel_state( c ) != channel_stopped )
            continue;

        // le volume et la vitesse appartiennent au canal et restent ceux de son dernier son, donc on règle les deux à chaque fois
        select_channel( c );
        set_channel_volume( e->volume );
        set_channel_speed( 1.0 );
        play_sound_in_channel( e->sound, c );
        return c;
    }
    return -1;
}

// démarre une piste sur le canal de musique, depuis son début, en boucle ; ce que jouait le canal est coupé
void music_start( int sound, float volume )
{
    // la boucle appartient au son, et le canal la copie quand il commence à jouer
    select_sound( sound );
    set_sound_loop( true );

    stop_channel( CH_MUSIC );                       // le son d'un canal ne peut changer que lorsqu'il est arrêté
    select_channel( CH_MUSIC );
    set_channel_volume( volume );
    set_channel_speed( 1.0 );
    play_sound_in_channel( sound, CH_MUSIC );
}

// met la musique en pause là où elle en est
void music_pause( void )
{
    pause_channel( CH_MUSIC );
}

// reprend là où music_pause l'a arrêtée (et ne fait rien si la musique n'est pas en pause)
void music_resume( void )
{
    if( get_channel_state( CH_MUSIC ) == channel_paused )
        play_channel( CH_MUSIC );
}
```

`sfx_play` cherche un canal arrêté parmi 0 à 14, règle le volume et la vitesse (ils appartiennent au canal et restent ceux de son dernier son, donc on les règle à chaque fois), joue, et renvoie le canal ; quand les quinze sont occupés, elle renvoie -1 et l'effet est **abandonné**, ce que veut un jeu pour un son de tir. Elle n'utilise pas `play_sound` parce que cette fonction ne règle pas de volume. `music_start` règle d'abord l'indicateur de boucle du *son* (le canal le copie quand il démarre), arrête le canal (le son d'un canal ne peut changer que lorsqu'il est arrêté), puis joue : elle commence donc toujours au premier échantillon. `music_resume` vérifie d'abord : `play_channel` sur un canal *en lecture* le **redémarre**, sur un canal en pause il le reprend ([chapitre 9](09-sound.fr.md#arrêter-mettre-en-pause-et-reprendre)).

Les sons sont déclenchés par des **événements des règles**, pas par ce que montre l'écran, donc chacun tient en une ligne dans la fonction qui produit l'événement : `sfx_play( FX_SHOOT )` là où le vaisseau tire, `FX_BOOM` dans `explode`, `FX_HURT` dans `ship_hit`, `FX_CLEAR` là où la caméra atteint la fin. L'étape donne aussi un début au niveau :

```c
// commence un niveau : le monde, et la musique depuis sa première note
void level_begin( World* w, int level, int score, int lives )
{
    world_start( w, level, score, lives );
    music_start( SND_THEME, MUSIC_VOLUME );
}
```

Cinq indications `#sound` sont le seul changement de taille de la cartouche qui compte : la cartouche entière fait 2 244 888 octets, dont 262 144 et 1 280 000 pour les textures, 673 844 pour les sons, et le reste pour le programme. Les étapes 1 à 7 laissent `sounds.h` de côté, parce que chaque `#sound` va dans la ROM, qu'il soit joué ou non.

## Étape 9 : les écrans, la pause et la fin

[`scroller.c`](examples/scroller/scroller.c) place un `Game` autour du `World` : le titre, le jeu et la fin forment une machine à états, comme aux [chapitres 6, 10 et 11](06-game-loop-and-timing.fr.md#une-machine-à-états-pour-le-titre-la-partie-et-le-game-over).

```mermaid
stateDiagram-v2
    [*] --> TITLE
    TITLE --> PLAY: START ou A (niveau 1)
    PLAY --> PLAY: niveau réussi (niveau 2)
    PLAY --> END: niveau 2 réussi (YOU WIN), ou la dernière vie (GAME OVER)
    END --> TITLE: START
```

```c
// les écrans du jeu
enum State { STATE_TITLE, STATE_PLAY, STATE_END };

// tout ce qui survit à un niveau : l'écran, la manette, et le niveau en cours
typedef struct
{
    int   state;
    int   frame;            // trames depuis le début du programme (le clignotement du titre)
    Pad   pad;
    float title_camera;     // le fond du titre défile tout seul
    int   level;            // l'indice du niveau en cours
    int   paused;           // 1 tant que START a figé le niveau
    int   won;              // sur l'écran de fin : 1 pour YOU WIN, 0 pour GAME OVER
    int   score;            // sur l'écran de fin : ce que le joueur a marqué
    World world;
} Game;

Game game;
```
```c
// tout changement d'écran passe par ici, donc entrer dans un écran n'a qu'un seul endroit où préparer les choses. Entrer dans
// STATE_END suppose que g->won et g->score sont réglés.
void change_state( Game* g, int next )
{
    switch( next )
    {
        case STATE_TITLE:
            music_stop();
            g->title_camera = 0;
            break;

        case STATE_PLAY:                            // une nouvelle partie : niveau 1, aucun score, toutes les vies
            g->level = 0;
            g->paused = 0;
            level_begin( &g->world, 0, 0, START_LIVES );
            break;

        case STATE_END:
            music_stop();
            break;
    }
    g->state = next;
}

// le niveau : START le met en pause (et la musique avec) et le reprend ; sinon il s'exécute, et la façon dont il se termine
// décide de la suite
void update_play( Game* g )
{
    World* w = &g->world;

    if( pad_pressed( &g->pad, PAD_START ) )
    {
        g->paused = !g->paused;
        if( g->paused )
            music_pause();
        else
            music_resume();
    }
    if( g->paused )
        return;

    world_update( w, &g->pad );
    if( world_cleared( w ) )
    {
        if( g->level + 1 < LEVEL_COUNT )
        {
            g->level++;                             // le niveau suivant, avec le score et les vies acquis
            level_begin( w, g->level, w->score, w->lives );
        }
        else
        {
            g->won = 1;
            g->score = w->score;
            change_state( g, STATE_END );
        }
    }
    else if( world_lost( w ) )
    {
        g->won = 0;
        g->score = w->score;
        change_state( g, STATE_END );
    }
}
```

**La pause est un indicateur, pas un état.** Pong en faisait un état parce qu'il devait aussi se souvenir où revenir. Ici, un jeu en pause est le jeu en cours dont on saute `world_update`, et rien d'autre ne diffère, pas même l'image ; `START` inverse `g->paused` et met en pause ou reprend la musique. (`START` est lu avec `pad_pressed`, vrai pendant une seule trame, donc l'appui qui a quitté le titre ne peut pas aussi mettre le niveau en pause.) **Un nouveau niveau n'est pas non plus un changement d'état :** `level_begin` démarre le niveau suivant avec le score et les vies acquis et relance la musique depuis sa première note ; `change_state` sert aux écrans. Le titre et l'écran de fin sont silencieux (`music_stop`).

```c
// le titre : le fond qui défile, le nom, les commandes, et une invite qui clignote deux fois par seconde
void draw_title( const Game* g )
{
    draw_backdrop( g->title_camera );
    text_centered( 110, 4, color_yellow, "STARFALL" );
    text_centered( 200, 1, color_white, "D-PAD: FLY    A: FIRE    START: PAUSE" );
    if( ( g->frame / BLINK_FRAMES ) % 2 == 0 )
        text_centered( 260, 1, color_white, "PRESS START" );
}

// la fin : comment cela s'est terminé, le score sur six chiffres, et la sortie
void draw_end( const Game* g )
{
    text_centered( 110, 3, color_yellow, g->won ? "YOU WIN" : "GAME OVER" );
    text_centered( 190, 1, color_white, "SCORE" );
    number_at( ( screen_width - 6 * bios_character_width ) / 2, 215, color_white, g->score, 6 );
    text_centered( 280, 1, color_white, "PRESS START" );
}
```

![Le titre : STARFALL en jaune, les commandes, les étoiles et les montagnes qui dérivent à la vitesse de caméra 1,0 (la ligne PRESS START est ici dans sa moitié éteinte du clignotement)](images/ch12-title.png)

![Niveau 2, SECTOR 2 : le sol monte et descend, des chars s'y tiennent, des drones arrivent ; le score est reporté du niveau 1](images/ch12-sector2.png)

![L'écran de fin après la dernière vie : GAME OVER, SCORE 001200](images/ch12-gameover.png)

![L'écran de fin après le niveau 2 : YOU WIN](images/ch12-win.png)

## Quatre leçons de C

**1. Calculez, ne stockez pas : le char.** [Plus haut](#étape-6--des-chars-qui-se-tiennent-sur-le-sol). La même habitude sert pour `ground_top`, la position à l'écran du sprite (`x - camera`, jamais stockée), l'image d'animation (`anim / ticks`) et l'image de l'explosion (`age / 4`) : chacune est une fonction de nombres déjà présents.

**2. Tableau de structs ou struct de tableaux, sur une machine à mots.** Sur une machine avec des caches, la struct de tableaux peut l'emporter, parce qu'une boucle sur un membre lit de la mémoire contiguë. Vircon32 n'a pas de cache : chaque mot coûte le même cycle unique, donc la disposition ne compte qu'à travers les **instructions** que le compilateur écrit pour trouver chaque membre. [`layouts.c`](examples/scroller/layouts.c) écrit la même boucle de trois façons et v32cc la compile ; le tableau compte les instructions de chaque fonction dans `obj/layouts.asm`, entrée et retour compris.

| Version | Instructions |
|---|---|
| tableau de structs, `Drone* d = &drones[ i ];` une fois, puis `d->x` | 38 |
| la même, en nommant `drones[ i ]` à chaque fois | 48 |
| une struct de tableaux, `x_of[ i ]` | 43 |

```c
// la boucle avec l'adresse de l'emplacement prise une fois
void aos_pointer( void )
{
    for( int i = 0; i < DRONES; i++ )
    {
        Drone* d = &drones[ i ];

        if( !d->alive )
            continue;
        d->x -= 1.2;
        d->y = d->y + d->x;
    }
}

// la même boucle, en nommant l'emplacement par son indice à chaque fois
void aos_index( void )
{
    for( int i = 0; i < DRONES; i++ )
    {
        if( !drones[ i ].alive )
            continue;
        drones[ i ].x -= 1.2;
        drones[ i ].y = drones[ i ].y + drones[ i ].x;
    }
}
```

La version à pointeur l'emporte parce que l'adresse de l'emplacement (un `mov`, un `imul` par la taille de la struct, un `iadd`) est calculée **une fois** ; `d->x` fait alors deux instructions, un chargement du pointeur et un chargement ou une écriture à un décalage. `drones[ i ].x` refait la multiplication à chaque mention, et la struct de tableaux fait de même pour chacun de ses tableaux. L'`imul` coûte un cycle comme tout le reste, donc le coût n'est pas la multiplication mais *le nombre de fois où l'adresse est reconstruite*. La règle qui en découle est simple : **prenez un pointeur vers l'emplacement en haut de la boucle**, ce qui est la façon dont chaque fonction du jeu est écrite, et gardez une struct par type pour que ses champs restent groupés.

**3. Passez une struct par pointeur.** Une fonction qui doit modifier un emplacement a besoin de son adresse : en C, une struct est passée **par valeur**, sous forme de copie.

```c
// un impact, avec l'adresse du drone : il modifie le drone dans le pool
void hit_by_pointer( Drone* d, int damage )
{
    d->hp -= damage;
    d->flash = 4;
}

// un impact, avec une copie du drone : il modifie la copie, qui disparaît au retour de la fonction
void hit_by_value( Drone d, int damage )
{
    d.hp -= damage;
    d.flash = 4;
}

// les deux appels, tels qu'un jeu les ferait
void hit_both_ways( void )
{
    hit_by_pointer( &drones[ 3 ], 1 );
    hit_by_value( drones[ 4 ], 1 );
}
```

L'appel par pointeur fait six instructions (l'adresse, les dégâts, l'appel) ; l'appel par valeur en fait huit, dont l'une, `movs`, copie les huit mots du drone sur la pile, un cycle chacun, et la fonction modifie la copie et la perd. Même pour une fonction qui ne fait que *lire*, un pointeur occupe un mot sur la pile là où une copie occupe toute la struct ; avec `const` ( `const World* w` dans chaque fonction de dessin ), il indique que rien n'est modifié.

**4. Évitez le travail à chaque trame.** Une trame dispose de 250 000 cycles, mais une bonne partie du code s'exécute soixante fois par seconde pour rien si l'on n'y prend pas garde. Ce que fait Starfall à ce sujet : les emplacements morts sont sautés par le premier test de chaque boucle (environ 18 instructions pour un emplacement libre, comptées dans l'assembleur de `drones_update`) ; rien de ce qui est hors de l'écran n'est dessiné, parce qu'un dessin coûte les pixels de sa région dans tous les cas ; le sol dessine 17 colonnes, pas 100, et une tuile vide coûte 18 instructions là où une tuile dessinée en coûte environ 50 ; `waves_update` ne regarde que la vague suivante ; `solid` et `ground_top` interrogent des tables en ROM, et rien n'en est copié ; le monde est effacé une fois par niveau avec un seul `memset` ; les sommes de demi-tailles, les pas et la longueur des pools sont des constantes que le compilateur replie. Rien de tout cela n'est astucieux, et tout cela fait la différence entre une boucle qui croît avec le nombre d'objets *vivants* et une qui croît avec le nombre d'objets *possibles*.

## Le vérifier par rapport à starfall.md

Le jeu terminé a été exécuté sur v32sim avec l'entrée scriptée `START@100-102,A@110-1500,RIGHT@150-400,UP@420-470,DOWN@500-540` (START sur le titre, A maintenu à partir de la trame 110, un peu de vol) et des captures d'écran aux trames indiquées. Le niveau 2 et la victoire demandent un vaisseau qui survit 4500 trames ; cette exécution a utilisé une copie du programme avec `START_LIVES` à 99 (ou une protection de 100000 trames pour la mesure de coût plus bas), ce qui est un test et non le programme.

| Élément de `starfall.md` | Comment il a été vérifié |
|---|---|
| Titre : STARFALL à l'échelle 4 en jaune, les trois commandes, le fond qui dérive | trame 30 : [le titre](images/ch12-title.png) (PRESS START est dans sa moitié éteinte : `( frame / 30 ) % 2`) |
| START commence le niveau 1 avec 3 vies, un score de 0, la musique depuis le premier échantillon | trace SPU : à la trame 100 de la cartouche (START), l'indicateur de boucle de la musique est réglé, le canal 15 est arrêté, son volume réglé à 0,7 (0x3F333333), le son 0 assigné et joué ; l'affichage tête haute des trames 300 et 500 montre 3 icônes au départ |
| Affichage tête haute : SCORE, six chiffres, icônes de vie, nom du niveau à droite | [trame 300](images/ch12-flying.png) et [trame 500](images/ch12-play.png) |
| Le vaisseau suit la caméra, tire tant que A est maintenu, les tirs devancent l'écran | trame 300 : le vaisseau à x environ 535 et un flot de tirs à sa droite |
| Les chars se tiennent sur le sol, le suivent, et tirent sur un vaisseau à plus de 100 pixels devant eux | trame 500 : un char sur l'herbe à y 320 avec un tir ennemi en l'air ; une exécution d'un banc de test en C sur l'hôte (même source, bouchons sans SDL) a vérifié `y == ground_top - 15` pour chaque char vivant à chaque trame : aucune exception sur deux niveaux |
| Les drones ondulent | trames 500 et 2900 : des drones à des hauteurs différentes, voisins décalés |
| Les impacts donnent un flash rouge, le vaisseau clignote après un impact | trame 500 : le vaisseau est caché dans son clignotement après l'impact qui a laissé 2 vies |
| L'explosion se joue | trame 500 : un sprite d'explosion |
| Le plafond est en roche ; le sol change de hauteur | trames 500, 2900 |
| La pause fige le jeu et la musique | START à 700 puis de nouveau à 760 : les captures aux trames 705 et 740 sont des fichiers **identiques octet pour octet** ; trace SPU : commande de pause (0x31) à la trame 700, reprise (lecture sur un canal en pause) à 760 ; aucun son de tir entre les deux |
| Effets à 0,35 / 0,6 / ... ; abandonnés quand les canaux sont occupés | trace SPU : écritures de volume 0x3EB33333 (0,35) pour chaque tir, 0x3F19999A (0,6) pour chaque explosion |
| Niveau 1 réussi, 3 s plus tard le niveau 2 commence avec le score et les vies | trame 2900 : SECTOR 2 avec SCORE 003600 et trois icônes (version de triche) |
| Niveau 2 réussi : YOU WIN, score sur six chiffres | trame 4700 : [YOU WIN](images/ch12-win.png) avec 006800 |
| Dernière vie : GAME OVER après 150 trames, START vers le titre | trame 1400 du vrai jeu : [GAME OVER](images/ch12-gameover.png), SCORE 001200 |
| Mêmes graphismes pour les deux niveaux, niveau 2 plus chargé | trame 2900 |

Non vérifié par l'exécution : la trame exacte de chaque vague et les nombres de la liste de parité de `starfall.md` au-delà de ce que montrent les captures ; ils découlent des tables de `levels.h`, qui sont copiées de `starfall.md`.

## Ce que ça coûte

Le `--frame-stats` de v32sim a compté le jeu terminé sur 4 450 trames après le logo du BIOS : le titre, le niveau 1, le niveau 2 et l'écran de victoire, avec le vaisseau protégé pour qu'il survive (une copie de test). Sur les trames où le niveau était en cours :

| | Par trame |
|---|---|
| Cycles du processeur, moyenne | environ 16 800 sur 250 000 (6,7 %) |
| Cycles du processeur, pire cas | 29 970 (12,0 %) |
| Pixels du GPU, pire cas | 863 826 sur 2 073 600 (41,7 %) |
| Commandes de dessin, pire cas | 101 |
| Dessins abandonnés, trames hors budget | 0, 0 |

(Les trames du titre coûtent environ 11 300 cycles : du texte, un dessin par glyphe.) Ces chiffres viennent de `v32sim -r --fast --frame-stats=...` sur le programme, ce sont donc des mesures, pas des estimations.

Compter l'assembleur dit où ils passent. Une trame de jeu, ce sont **environ une centaine de commandes de dessin** : le fond en compte quatre (deux couches, chacune dessinée deux fois), le sol au plus 63 tuiles au niveau 1 et 49 au niveau 2 (comptées sur les cartes), puis les sprites, puis une vingtaine de glyphes d'affichage tête haute, chacun un dessin d'environ 60 instructions, comme le disait le [chapitre 6](06-game-loop-and-timing.fr.md#le-budget-de-cycles) à propos du texte. La logique est la plus petite part : la mise à jour d'un drone vivant fait environ 80 instructions, un emplacement libre 18, un tir contre un drone environ 45. Le processeur n'est pas le problème ; **le GPU est le budget le plus cher** : les deux couches de fond à elles seules, copies comprises, font 640 000 pixels, 31 % du budget, et le jeu terminé n'abandonne jamais un dessin, à 41,7 %. Une troisième couche plein écran serait la chose à laquelle réfléchir à deux fois, pas une centaine d'ennemis de plus.

## Le programme terminé

<details>
<summary><code>scroller.c</code> en entier</summary>

```c
// scroller.c -- Starfall, le jeu terminé du chapitre 12 : un shoot'em up à défilement horizontal en C pour Vircon32.
//
//   La croix directionnelle pilote le vaisseau, A tire, START met en pause et reprend.
//   titre -> SECTOR 1 -> SECTOR 2 -> YOU WIN ; la dernière vie perdue donne GAME OVER ; START sur l'écran de fin ramène au titre.
//
// Le même jeu que les scrollers en C++, en Lua et en assembleur (../../../starfall.md dit exactement ce qu'il est). Les
// données sont des tables dans levels.h et les en-têtes générés de assets/ ; le son est sfx.h ; ce fichier, ce sont les règles :
// le monde (un niveau en cours, avec tous les pools), et un Game autour avec la machine à états des écrans.
#title "Starfall"

#include "video.h"
#include "time.h"
#include "misc.h"
#include "math.h"
#include "pad.h"
#include "art.h"
#include "levels.h"
#include "sfx.h"

// ---------------------------------------------------------------------------------------- constantes

#define WORLD_W           ( MAP_COLS * TILE )         // 4000 pixels : le monde est plus large que l'écran
#define CAMERA_END        ( WORLD_W - screen_width )  // 3360 : la dernière position de la caméra
#define WAVE_LEAD         60                          // une vague est lancée quand le bord droit de l'écran est aussi proche

#define LAYER_W           640                         // les deux images de fond sont aussi larges que l'écran
#define STARS_TOP         0
#define STARS_FACTOR      0.1                         // du mouvement de la caméra : au loin
#define MOUNTAINS_TOP     220
#define MOUNTAINS_FACTOR  0.35                        // plus près

#define SHIP_SPEED        3                           // pixels par trame, dans chaque direction
#define SHIP_START_X      100                         // où il apparaît, depuis le bord gauche de la caméra
#define SHIP_START_Y      180
#define SHIP_MARGIN_X     24                          // à quelle distance des côtés de l'écran il peut voler
#define SHIP_MIN_Y        20
#define SHIP_MAX_Y        340
#define SHIP_HALF_W       18                          // la moitié de la boîte de collision
#define SHIP_HALF_H       9
#define SHIP_FRAMES       3                           // la flamme a trois images ...
#define SHIP_FRAME_TICKS  4                           // ... de quatre trames chacune
#define SHIP_PROTECTION   120                         // trames de protection après un départ
#define SHIP_COOLDOWN     7                           // trames entre deux tirs
#define SHIP_MUZZLE_X     24                          // un tir part à cette distance devant le centre du vaisseau
#define START_LIVES       3

#define MAX_SHOTS         24                          // le pool des tirs du joueur
#define SHOT_SPEED        7                           // en plus de celle de la caméra, pour qu'il devance l'écran
#define SHOT_HALF_W       6
#define SHOT_HALF_H       2

#define MAX_DRONES        12
#define DRONE_SPEED       1.2                         // il vole vers la gauche ...
#define DRONE_AMPLITUDE   32                          // ... selon une sinusoïde de cette hauteur ...
#define DRONE_PHASE_STEP  0.07                        // ... qui avance d'autant de radians par trame
#define DRONE_PHASE_SKEW  0.02                        // radians par pixel de x : les voisins sont décalés
#define DRONE_HALF_W      13
#define DRONE_HALF_H      12
#define DRONE_FRAMES      2
#define DRONE_FRAME_TICKS 12
#define DRONE_HP          2
#define DRONE_SCORE       100

#define MAX_TANKS         6
#define TANK_SPEED        0.4
#define TANK_HALF_W       19
#define TANK_HALF_H       15                          // donc le centre d'un char est 15 au-dessus du dessus du sol
#define TANK_FRAMES       2
#define TANK_FRAME_TICKS  10
#define TANK_HP           5
#define TANK_SCORE        250
#define TANK_FIRST_RELOAD 60                          // trames après son apparition avant qu'il puisse tirer
#define TANK_RELOAD       100                         // trames entre deux tirs
#define TANK_RANGE        100                         // il ne tire que sur un vaisseau à cette distance (ou plus) devant lui
#define TANK_MUZZLE_Y     14                          // un tir part à cette distance au-dessus du centre du char

#define MAX_ENEMY_SHOTS   12
#define ENEMY_SHOT_SPEED  2.5                         // pixels du monde par trame, quelle que soit la direction
#define ENEMY_SHOT_HALF   4

#define MAX_BLASTS        12                          // explosions
#define BLAST_FRAMES      5                           // cinq images ...
#define BLAST_FRAME_TICKS 4                           // ... de quatre trames chacune

#define HIT_FLASH         4                           // trames pendant lesquelles un ennemi reste rouge après un impact
#define HIT_TINT          0xFF6060FF                  // 0xAABBGGRR : une couleur de multiplication rougeâtre
#define SHIP_DAMAGE       5                           // ce que fait le vaisseau à ce qu'il percute
#define CLEAR_FRAMES      180                         // de la fin du niveau à ce qui suit
#define LOST_FRAMES       150                         // de la dernière vie à ce qui suit

// ce que fait le niveau
enum Phase { PHASE_PLAYING, PHASE_CLEARED, PHASE_LOST };

#define TITLE_SCROLL      1.0                         // la vitesse de défilement du fond du titre
#define BLINK_FRAMES      30                          // « PRESS START » est allumé pendant autant de trames, puis éteint

// ---------------------------------------------------------------------------------------- types

// le vaisseau du joueur : une position (son centre, dans le monde), et ce qu'il fait
typedef struct
{
    int   alive;            // 1 tant qu'il vole
    float x, y;             // le centre, en pixels du monde
    int   cooldown;         // trames avant qu'il puisse tirer à nouveau
    int   protection;       // trames de protection restantes : il ne peut pas être touché, et il clignote
    int   anim;             // compteur d'images de la flamme
} Ship;

// l'un des tirs du joueur : il vole vers la droite
typedef struct
{
    int   alive;            // 1 tant qu'il vole ; un emplacement à 0 est libre
    float x, y;             // le centre, en pixels du monde
} Shot;

// un drone : une soucoupe qui vole vers la gauche selon une sinusoïde
typedef struct
{
    int   alive;
    float x, y;
    float base_y;           // le milieu de son onde
    float phase;            // où il en est dans son onde, en radians
    int   hp;               // points de vie restants
    int   flash;            // trames de rouge restantes après un impact
    int   anim;             // compteur d'images de son animation
} Drone;

// un char : il roule vers la gauche le long du sol et tire sur le vaisseau
typedef struct
{
    int   alive;
    float x, y;
    int   hp;
    int   flash;
    int   reload;           // trames avant qu'il puisse tirer
    int   anim;
} Tank;

// le tir d'un char : il vole en ligne droite, dans la direction où il a été visé
typedef struct
{
    int   alive;
    float x, y;
    float vx, vy;           // pixels du monde par trame
} EnemyShot;

// une explosion : elle joue ses cinq images et libère son emplacement
typedef struct
{
    int   alive;
    float x, y;
    int   age;              // trames depuis son début : 0 .. 19
} Blast;

// tout ce que le scroller conserve d'une trame à l'autre
typedef struct
{
    float camera;           // le x dans le monde du bord gauche de l'écran
    float scroll;           // de combien elle avance à chaque trame : la vitesse du niveau
    const Level* level;     // le niveau en cours
    TileMap map;            // ses tuiles
    int   next_wave;        // l'indice de la prochaine vague dans la table du niveau
    int   score;
    int   lives;
    int   phase;            // PHASE_PLAYING, PHASE_CLEARED ou PHASE_LOST
    int   timer;            // trames restantes avant que la fin du niveau compte, une fois réussi ou perdu
    Ship  ship;
    Shot  shots[ MAX_SHOTS ];
    Drone drones[ MAX_DRONES ];
    Tank  tanks[ MAX_TANKS ];
    EnemyShot enemy_shots[ MAX_ENEMY_SHOTS ];
    Blast blasts[ MAX_BLASTS ];
} World;

// ---------------------------------------------------------------------------------------- la carte

// le caractère de tuile à une colonne et une ligne de la carte ; '.' (vide) en dehors
char tile_at( TileMap map, int col, int row )
{
    if( col < 0 || col >= MAP_COLS || row < 0 || row >= MAP_ROWS )
        return '.';
    return map[ row ][ col ];
}

// le point du monde (x, y) est-il dans une tuile non vide ?
int solid( TileMap map, float x, float y )
{
    return tile_at( map, ( int )x / TILE, ( int )y / TILE ) != '.';
}

// le y du dessus du sol dans une colonne : la première tuile d'herbe en partant du haut, ou le bas du
// monde (MAP_ROWS * TILE = 360) quand la colonne n'a pas d'herbe
int ground_top( TileMap map, int col )
{
    for( int row = 0; row < MAP_ROWS; row++ )
    {
        if( tile_at( map, col, row ) == '=' )
            return row * TILE;
    }
    return MAP_ROWS * TILE;
}

// ---------------------------------------------------------------------------------------- pools

// l'indice du premier emplacement libre d'un pool, ou -1 quand tous les emplacements sont vivants. Un pool est un tableau de structs
// qui ont chacune un membre `alive` : `alive` pointe vers l'indicateur du premier emplacement, et l'indicateur de l'emplacement suivant
// est `stride` mots plus loin (la taille d'une struct, qui sur cette machine compte des mots, vaut exactement cela)
int find_free( const int* alive, int count, int stride )
{
    for( int i = 0; i < count; i++ )
    {
        if( !alive[ i * stride ] )
            return i;
    }
    return -1;
}

// find_free pour un pool entier : son premier indicateur, sa longueur et la taille d'un emplacement
#define FREE_SLOT( pool )  find_free( &( pool )[ 0 ].alive, sizeof( pool ) / sizeof( ( pool )[ 0 ] ), sizeof( ( pool )[ 0 ] ) )

// un objet centré au x du monde, large de `half` pixels de chaque côté, est-il à l'écran ?
int on_screen( const World* w, float x, float half )
{
    return x + half > w->camera && x - half < w->camera + screen_width;
}

// deux boîtes de collision se chevauchent-elles ? Deux centres, et les sommes des deux demi-tailles
int overlap( float ax, float ay, float bx, float by, float half_w, float half_h )
{
    float dx = ax - bx;
    float dy = ay - by;

    if( dx < 0 )
        dx = -dx;
    if( dy < 0 )
        dy = -dy;
    return dx < half_w && dy < half_h;
}

// ---------------------------------------------------------------------------------------- faire apparaître les objets

// place le vaisseau à son point de départ, relativement à la caméra, protégé pendant un moment
void ship_spawn( World* w )
{
    w->ship = ( Ship ){ .alive = 1, .x = w->camera + SHIP_START_X, .y = SHIP_START_Y, .protection = SHIP_PROTECTION };
}

// lance l'un des tirs du joueur depuis (x, y) ; si tous les emplacements sont vivants, ne fait rien
void shot_fire( World* w, float x, float y )
{
    int i = FREE_SLOT( w->shots );

    if( i >= 0 )
        w->shots[ i ] = ( Shot ){ .alive = 1, .x = x, .y = y };
}

// lance un drone en (x, y). Renvoie 0, sans rien faire, si tous les emplacements sont vivants.
int drone_spawn( World* w, float x, float y )
{
    int i = FREE_SLOT( w->drones );

    if( i < 0 )
        return 0;
    w->drones[ i ] = ( Drone ){ .alive = 1, .x = x, .y = y, .base_y = y, .phase = x * DRONE_PHASE_SKEW, .hp = DRONE_HP };
    return 1;
}

// lance un char au x du monde. Son y n'est pas demandé : la première mise à jour le pose sur le sol.
int tank_spawn( World* w, float x )
{
    int i = FREE_SLOT( w->tanks );

    if( i < 0 )
        return 0;
    w->tanks[ i ] = ( Tank ){ .alive = 1, .x = x, .hp = TANK_HP, .reload = TANK_FIRST_RELOAD };
    return 1;
}

// tire un tir ennemi depuis (x, y) dans la direction (dx, dy), qui n'a pas besoin d'être de longueur 1
void enemy_fire( World* w, float x, float y, float dx, float dy )
{
    int i = FREE_SLOT( w->enemy_shots );
    float length = sqrt( dx * dx + dy * dy );

    if( i < 0 || length == 0 )
        return;
    w->enemy_shots[ i ] = ( EnemyShot ){ .alive = 1, .x = x, .y = y,
                                         .vx = dx / length * ENEMY_SHOT_SPEED, .vy = dy / length * ENEMY_SHOT_SPEED };
}

// démarre une explosion en (x, y) : l'image, s'il y a un emplacement, et le son
void explode( World* w, float x, float y )
{
    int i = FREE_SLOT( w->blasts );

    if( i >= 0 )
        w->blasts[ i ] = ( Blast ){ .alive = 1, .x = x, .y = y };
    sfx_play( FX_BOOM );
}

// lance les ennemis d'une vague : `count` d'entre eux, espacés de `gap` pixels, le premier au x de la vague
void launch( World* w, const Wave* wave )
{
    for( int i = 0; i < wave->count; i++ )
    {
        float x = wave->x + i * wave->gap;
        int launched = wave->kind == KIND_TANK ? tank_spawn( w, x ) : drone_spawn( w, x, wave->y );

        if( !launched )
            break;                                  // aucun emplacement libre : le reste de la vague est sauté
    }
}

// place le monde au début d'un niveau, avec le score et les vies qu'apporte le joueur
void world_start( World* w, int level, int score, int lives )
{
    memset( w, 0, sizeof( World ) );
    w->level = &levels[ level ];
    w->map = w->level->map;
    w->scroll = w->level->scroll;
    w->score = score;
    w->lives = lives;
    ship_spawn( w );
}

// commence un niveau : le monde, et la musique depuis sa première note
void level_begin( World* w, int level, int score, int lives )
{
    world_start( w, level, score, lives );
    music_start( SND_THEME, MUSIC_VOLUME );
}

// ---------------------------------------------------------------------------------------- dégâts

// le vaisseau est touché : une explosion, une vie de moins, et soit la fin soit un nouveau départ. Rien ne se passe tant que le
// vaisseau est protégé, ou déjà disparu.
void ship_hit( World* w )
{
    if( !w->ship.alive || w->ship.protection > 0 )
        return;

    explode( w, w->ship.x, w->ship.y );
    sfx_play( FX_HURT );
    w->lives--;
    if( w->lives <= 0 )
    {
        w->ship.alive = 0;
        w->phase = PHASE_LOST;
        w->timer = LOST_FRAMES;
        return;
    }
    ship_spawn( w );                                // retour à la position de départ, protégé pendant un moment
}

// un drone perd des points de vie et clignote ; à zéro il explose et son score est versé
void drone_hit( World* w, Drone* d, int damage )
{
    d->hp -= damage;
    d->flash = HIT_FLASH;
    if( d->hp <= 0 )
    {
        d->alive = 0;
        explode( w, d->x, d->y );
        w->score += DRONE_SCORE;
    }
}

// la même chose pour un char
void tank_hit( World* w, Tank* t, int damage )
{
    t->hp -= damage;
    t->flash = HIT_FLASH;
    if( t->hp <= 0 )
    {
        t->alive = 0;
        explode( w, t->x, t->y );
        w->score += TANK_SCORE;
    }
}

// ---------------------------------------------------------------------------------------- mise à jour

// fait voler le vaisseau : la vitesse de la caméra plus celle du joueur, dans les limites de l'écran ; il tire tant que A est maintenu
void ship_update( World* w, const Pad* pad )
{
    Ship* s = &w->ship;
    int dx, dy;

    pad_direction( pad, &dx, &dy );
    s->x += w->scroll + dx * SHIP_SPEED;            // il suit la caméra, et se déplace par-dessus
    s->y += dy * SHIP_SPEED;

    if( s->x < w->camera + SHIP_MARGIN_X )                s->x = w->camera + SHIP_MARGIN_X;
    if( s->x > w->camera + screen_width - SHIP_MARGIN_X ) s->x = w->camera + screen_width - SHIP_MARGIN_X;
    if( s->y < SHIP_MIN_Y )                               s->y = SHIP_MIN_Y;
    if( s->y > SHIP_MAX_Y )                               s->y = SHIP_MAX_Y;

    s->anim = ( s->anim + 1 ) % ( SHIP_FRAMES * SHIP_FRAME_TICKS );

    if( s->cooldown > 0 )
        s->cooldown--;
    if( pad_held( pad, PAD_A ) && s->cooldown == 0 )
    {
        shot_fire( w, s->x + SHIP_MUZZLE_X, s->y );
        s->cooldown = SHIP_COOLDOWN;
        sfx_play( FX_SHOOT );
    }

    if( s->protection > 0 )
        s->protection--;
}

// déplace chaque tir ; un tir sorti de l'écran par la droite, ou dans le sol, disparaît
void shots_update( World* w )
{
    for( int i = 0; i < MAX_SHOTS; i++ )
    {
        Shot* s = &w->shots[ i ];

        if( !s->alive )
            continue;
        s->x += SHOT_SPEED + w->scroll;
        if( s->x > w->camera + screen_width + 20 || solid( w->map, s->x, s->y ) )
            s->alive = 0;
    }
}

// déplace chaque drone le long de son onde ; un drone passé derrière la caméra disparaît
void drones_update( World* w )
{
    for( int i = 0; i < MAX_DRONES; i++ )
    {
        Drone* d = &w->drones[ i ];

        if( !d->alive )
            continue;
        if( d->flash > 0 )
            d->flash--;
        d->phase += DRONE_PHASE_STEP;               // avant d'être utilisée : la première trame est déjà un pas plus loin
        d->x -= DRONE_SPEED;
        d->y = d->base_y + DRONE_AMPLITUDE * sin( d->phase );
        d->anim = ( d->anim + 1 ) % ( DRONE_FRAMES * DRONE_FRAME_TICKS );
        if( d->x < w->camera - 40 )
            d->alive = 0;
    }
}

// déplace chaque char : il suit le sol, tire quand il le peut, et disparaît une fois derrière la caméra
void tanks_update( World* w )
{
    for( int i = 0; i < MAX_TANKS; i++ )
    {
        Tank* t = &w->tanks[ i ];

        if( !t->alive )
            continue;
        if( t->flash > 0 )
            t->flash--;
        t->x -= TANK_SPEED;
        t->y = ground_top( w->map, ( int )t->x / TILE ) - TANK_HALF_H;      // sur le sol, à chaque trame
        t->anim = ( t->anim + 1 ) % ( TANK_FRAMES * TANK_FRAME_TICKS );

        if( t->reload > 0 )
            t->reload--;
        if( t->reload == 0 && w->ship.alive && t->x - w->ship.x > TANK_RANGE &&
            t->x > w->camera && t->x < w->camera + screen_width )
        {
            enemy_fire( w, t->x, t->y - TANK_MUZZLE_Y, w->ship.x - t->x, w->ship.y - t->y );
            t->reload = TANK_RELOAD;
        }
        if( t->x < w->camera - 60 )
            t->alive = 0;
    }
}

// déplace chaque tir ennemi ; un tir qui quitte l'écran ou le monde, ou entre dans le sol, disparaît
void enemy_shots_update( World* w )
{
    for( int i = 0; i < MAX_ENEMY_SHOTS; i++ )
    {
        EnemyShot* s = &w->enemy_shots[ i ];

        if( !s->alive )
            continue;
        s->x += s->vx;
        s->y += s->vy;
        if( !on_screen( w, s->x, 8 ) || s->y < 0 || s->y > screen_height || solid( w->map, s->x, s->y ) )
            s->alive = 0;
    }
}

// fait vieillir chaque explosion ; à vingt trames son emplacement est de nouveau libre
void blasts_update( World* w )
{
    for( int i = 0; i < MAX_BLASTS; i++ )
    {
        Blast* b = &w->blasts[ i ];

        if( !b->alive )
            continue;
        b->age++;
        if( b->age >= BLAST_FRAMES * BLAST_FRAME_TICKS )
            b->alive = 0;
    }
}

// lance chaque vague qui est due : la table est triée, donc il suffit d'interroger la suivante
void waves_update( World* w )
{
    const Wave* wave = &w->level->waves[ w->next_wave ];

    while( wave->x >= 0 && w->camera + screen_width + WAVE_LEAD >= wave->x )
    {
        launch( w, wave );
        w->next_wave++;
        wave = &w->level->waves[ w->next_wave ];
    }
}

// la caméra avance vers la droite ; à la fin du monde elle s'arrête, et le niveau est réussi (une fois)
void camera_update( World* w )
{
    if( w->camera < CAMERA_END )
    {
        w->camera += w->scroll;
        return;
    }
    w->camera = CAMERA_END;
    if( w->phase == PHASE_PLAYING )
    {
        w->phase = PHASE_CLEARED;
        w->timer = CLEAR_FRAMES;
        sfx_play( FX_CLEAR );
    }
}

// ---------------------------------------------------------------------------------------- collisions

// l'un des cinq points du contour du vaisseau est-il dans une tuile solide ?
int ship_in_terrain( const World* w )
{
    float x = w->ship.x;
    float y = w->ship.y;

    return solid( w->map, x + 18, y ) || solid( w->map, x - 18, y - 8 ) || solid( w->map, x - 18, y + 8 ) ||
           solid( w->map, x, y + 11 ) || solid( w->map, x, y - 11 );
}

// un tir contre les ennemis : le premier drone ou char qu'il chevauche subit un point de dégâts, et le tir est consommé
void shot_collide( World* w, Shot* s )
{
    for( int i = 0; i < MAX_DRONES; i++ )
    {
        Drone* d = &w->drones[ i ];

        if( d->alive && overlap( s->x, s->y, d->x, d->y, SHOT_HALF_W + DRONE_HALF_W, SHOT_HALF_H + DRONE_HALF_H ) )
        {
            drone_hit( w, d, 1 );
            s->alive = 0;
            return;
        }
    }
    for( int i = 0; i < MAX_TANKS; i++ )
    {
        Tank* t = &w->tanks[ i ];

        if( t->alive && overlap( s->x, s->y, t->x, t->y, SHOT_HALF_W + TANK_HALF_W, SHOT_HALF_H + TANK_HALF_H ) )
        {
            tank_hit( w, t, 1 );
            s->alive = 0;
            return;
        }
    }
}

// le vaisseau contre les drones, puis les chars, puis les tirs ennemis : dans chaque groupe, la première chose qu'il chevauche subit
// cinq points de dégâts (elle est donc détruite), et le vaisseau est touché
void ship_collide( World* w )
{
    const Ship* s = &w->ship;

    for( int i = 0; i < MAX_DRONES; i++ )
    {
        Drone* d = &w->drones[ i ];

        if( d->alive && overlap( s->x, s->y, d->x, d->y, SHIP_HALF_W + DRONE_HALF_W, SHIP_HALF_H + DRONE_HALF_H ) )
        {
            drone_hit( w, d, SHIP_DAMAGE );
            ship_hit( w );
            break;
        }
    }
    for( int i = 0; i < MAX_TANKS; i++ )
    {
        Tank* t = &w->tanks[ i ];

        if( t->alive && overlap( s->x, s->y, t->x, t->y, SHIP_HALF_W + TANK_HALF_W, SHIP_HALF_H + TANK_HALF_H ) )
        {
            tank_hit( w, t, SHIP_DAMAGE );
            ship_hit( w );
            break;
        }
    }
    for( int i = 0; i < MAX_ENEMY_SHOTS; i++ )
    {
        EnemyShot* e = &w->enemy_shots[ i ];

        if( e->alive && overlap( s->x, s->y, e->x, e->y, SHIP_HALF_W + ENEMY_SHOT_HALF, SHIP_HALF_H + ENEMY_SHOT_HALF ) )
        {
            e->alive = 0;
            ship_hit( w );
            break;
        }
    }
}

// toutes les collisions d'une trame, dans l'ordre que donnent les règles
void world_collide( World* w )
{
    if( w->ship.alive && ship_in_terrain( w ) )
        ship_hit( w );
    for( int i = 0; i < MAX_SHOTS; i++ )
    {
        if( w->shots[ i ].alive )
            shot_collide( w, &w->shots[ i ] );
    }
    if( w->ship.alive )
        ship_collide( w );
}

// ---------------------------------------------------------------------------------------- une trame de logique

// une trame du niveau, dans l'ordre des règles : minuterie, caméra, vagues, objets mobiles, collisions
void world_update( World* w, const Pad* pad )
{
    if( w->phase != PHASE_PLAYING && w->timer > 0 )
        w->timer--;
    camera_update( w );
    waves_update( w );
    if( w->ship.alive )
        ship_update( w, pad );
    tanks_update( w );
    drones_update( w );
    shots_update( w );
    enemy_shots_update( w );
    blasts_update( w );
    world_collide( w );
}

// le niveau est-il réussi, et la pause qui suit est-elle écoulée ?
int world_cleared( const World* w )
{
    return w->phase == PHASE_CLEARED && w->timer <= 0;
}

// la dernière vie est-elle perdue, et la pause qui suit est-elle écoulée ?
int world_lost( const World* w )
{
    return w->phase == PHASE_LOST && w->timer <= 0;
}

// ---------------------------------------------------------------------------------------- dessin

// dessine une image de fond, décalée vers la gauche de sa part de la caméra. L'image fait 640 de large et
// se répète : quand le décalage est supérieur à 0, une seconde copie comble le vide à droite
void draw_layer( int region, int top, float factor, float camera )
{
    int offset = ( int )( camera * factor ) % LAYER_W;      // 0 .. 639

    select_texture( TEX_BACKDROP );
    select_region( region );
    draw_region_at( -offset, top );
    if( offset > 0 )
        draw_region_at( LAYER_W - offset, top );
}

// dessine le sol : seulement les colonnes à l'écran, et seulement les tuiles non vides
void draw_ground( TileMap map, float camera )
{
    int cam_x = ( int )camera;
    int first = cam_x / TILE;
    int last = first + screen_width / TILE;     // 16 colonnes plus loin : 17 couvrent l'écran quel que soit le décalage

    if( last >= MAP_COLS )
        last = MAP_COLS - 1;

    select_texture( TEX_SHEET );
    for( int row = 0; row < MAP_ROWS; row++ )
    {
        const char* line = map[ row ];
        int y = row * TILE;

        for( int col = first; col <= last; col++ )
        {
            char tile = line[ col ];

            if( tile == '.' )
                continue;
            select_region( tile == '=' ? R_GRASS : tile == '#' ? R_DIRT : R_ROCK );
            draw_region_at( col * TILE - cam_x, y );
        }
    }
}

// dessine un ennemi : rouge pendant qu'il clignote, tel quel sinon
void draw_enemy( const World* w, int region, float x, float y, int flash )
{
    int sx = ( int )( x - w->camera );

    if( flash > 0 )
        put_tinted( region, sx, ( int )y, HIT_TINT );
    else
        put( region, sx, ( int )y );
}

// dessine les chars qui sont à l'écran
void tanks_draw( const World* w )
{
    for( int i = 0; i < MAX_TANKS; i++ )
    {
        const Tank* t = &w->tanks[ i ];

        if( t->alive && on_screen( w, t->x, TANK_HALF_W + 4 ) )
            draw_enemy( w, R_TANK0 + t->anim / TANK_FRAME_TICKS, t->x, t->y, t->flash );
    }
}

// dessine les drones qui sont à l'écran
void drones_draw( const World* w )
{
    for( int i = 0; i < MAX_DRONES; i++ )
    {
        const Drone* d = &w->drones[ i ];

        if( d->alive && on_screen( w, d->x, DRONE_HALF_W + 4 ) )
            draw_enemy( w, R_DRONE0 + d->anim / DRONE_FRAME_TICKS, d->x, d->y, d->flash );
    }
}

// dessine les tirs qui sont à l'écran
void shots_draw( const World* w )
{
    for( int i = 0; i < MAX_SHOTS; i++ )
    {
        const Shot* s = &w->shots[ i ];

        if( s->alive && on_screen( w, s->x, SHOT_HALF_W + 4 ) )
            put( R_SHOT, ( int )( s->x - w->camera ), ( int )s->y );
    }
}

// dessine les tirs ennemis qui sont à l'écran
void enemy_shots_draw( const World* w )
{
    for( int i = 0; i < MAX_ENEMY_SHOTS; i++ )
    {
        const EnemyShot* s = &w->enemy_shots[ i ];

        if( s->alive && on_screen( w, s->x, ENEMY_SHOT_HALF + 4 ) )
            put( R_ENEMYSHOT, ( int )( s->x - w->camera ), ( int )s->y );
    }
}

// dessine les explosions qui sont à l'écran : une image par tranche de quatre trames d'âge
void blasts_draw( const World* w )
{
    for( int i = 0; i < MAX_BLASTS; i++ )
    {
        const Blast* b = &w->blasts[ i ];

        if( b->alive && on_screen( w, b->x, 12 ) )
            put( R_BOOM0 + b->age / BLAST_FRAME_TICKS, ( int )( b->x - w->camera ), ( int )b->y );
    }
}

// dessine le vaisseau, avec son image de flamme ; tant qu'il est protégé, il est dessiné un groupe de quatre trames sur deux
void ship_draw( const World* w )
{
    const Ship* s = &w->ship;

    if( ( s->protection / 4 ) % 2 == 0 )
        put( R_SHIP0 + s->anim / SHIP_FRAME_TICKS, ( int )( s->x - w->camera ), ( int )s->y );
}

// l'affichage tête haute : le score, une icône de vie par vie restante, et le nom du niveau
void hud_draw( const World* w )
{
    text_at( 10, 6, 1, color_white, "SCORE" );
    number_at( 70, 6, color_white, w->score, 6 );
    for( int i = 0; i < w->lives; i++ )
        put( R_LIFE, 300 + 26 * i, 16 );
    text_right( 630, 6, color_white, w->level->name );
}

// les deux couches de fond, la plus lointaine d'abord
void draw_backdrop( float camera )
{
    draw_layer( B_STARS, STARS_TOP, STARS_FACTOR, camera );
    draw_layer( B_MOUNTAINS, MOUNTAINS_TOP, MOUNTAINS_FACTOR, camera );
}

// une trame du niveau, de l'arrière vers l'avant : fond, sol, ennemis, tirs, explosions, vaisseau, affichage tête haute
void world_draw( const World* w )
{
    draw_backdrop( w->camera );
    draw_ground( w->map, w->camera );
    tanks_draw( w );
    drones_draw( w );
    shots_draw( w );
    enemy_shots_draw( w );
    blasts_draw( w );
    if( w->ship.alive )
        ship_draw( w );
    hud_draw( w );
}

// ---------------------------------------------------------------------------------------- le jeu

// les écrans du jeu
enum State { STATE_TITLE, STATE_PLAY, STATE_END };

// tout ce qui survit à un niveau : l'écran, la manette, et le niveau en cours
typedef struct
{
    int   state;
    int   frame;            // trames depuis le début du programme (le clignotement du titre)
    Pad   pad;
    float title_camera;     // le fond du titre défile tout seul
    int   level;            // l'indice du niveau en cours
    int   paused;           // 1 tant que START a figé le niveau
    int   won;              // sur l'écran de fin : 1 pour YOU WIN, 0 pour GAME OVER
    int   score;            // sur l'écran de fin : ce que le joueur a marqué
    World world;
} Game;

Game game;

// tout changement d'écran passe par ici, donc entrer dans un écran n'a qu'un seul endroit où préparer les choses. Entrer dans
// STATE_END suppose que g->won et g->score sont réglés.
void change_state( Game* g, int next )
{
    switch( next )
    {
        case STATE_TITLE:
            music_stop();
            g->title_camera = 0;
            break;

        case STATE_PLAY:                            // une nouvelle partie : niveau 1, aucun score, toutes les vies
            g->level = 0;
            g->paused = 0;
            level_begin( &g->world, 0, 0, START_LIVES );
            break;

        case STATE_END:
            music_stop();
            break;
    }
    g->state = next;
}

// le titre : le fond défile ; START ou A commence une partie
void update_title( Game* g )
{
    g->title_camera += TITLE_SCROLL;
    if( pad_pressed( &g->pad, PAD_START ) || pad_pressed( &g->pad, PAD_A ) )
        change_state( g, STATE_PLAY );
}

// le niveau : START le met en pause (et la musique avec) et le reprend ; sinon il s'exécute, et la façon dont il se termine
// décide de la suite
void update_play( Game* g )
{
    World* w = &g->world;

    if( pad_pressed( &g->pad, PAD_START ) )
    {
        g->paused = !g->paused;
        if( g->paused )
            music_pause();
        else
            music_resume();
    }
    if( g->paused )
        return;

    world_update( w, &g->pad );
    if( world_cleared( w ) )
    {
        if( g->level + 1 < LEVEL_COUNT )
        {
            g->level++;                             // le niveau suivant, avec le score et les vies acquis
            level_begin( w, g->level, w->score, w->lives );
        }
        else
        {
            g->won = 1;
            g->score = w->score;
            change_state( g, STATE_END );
        }
    }
    else if( world_lost( w ) )
    {
        g->won = 0;
        g->score = w->score;
        change_state( g, STATE_END );
    }
}

// la fin : START ramène au titre
void update_end( Game* g )
{
    if( pad_pressed( &g->pad, PAD_START ) )
        change_state( g, STATE_TITLE );
}

// une trame du jeu : lire la manette, puis faire ce que dit l'écran courant (ne dessine rien)
void game_update( Game* g )
{
    pad_read( &g->pad, 0 );

    switch( g->state )
    {
        case STATE_TITLE: update_title( g ); break;
        case STATE_PLAY:  update_play( g );  break;
        case STATE_END:   update_end( g );   break;
    }
}

// le titre : le fond qui défile, le nom, les commandes, et une invite qui clignote deux fois par seconde
void draw_title( const Game* g )
{
    draw_backdrop( g->title_camera );
    text_centered( 110, 4, color_yellow, "STARFALL" );
    text_centered( 200, 1, color_white, "D-PAD: FLY    A: FIRE    START: PAUSE" );
    if( ( g->frame / BLINK_FRAMES ) % 2 == 0 )
        text_centered( 260, 1, color_white, "PRESS START" );
}

// la fin : comment cela s'est terminé, le score sur six chiffres, et la sortie
void draw_end( const Game* g )
{
    text_centered( 110, 3, color_yellow, g->won ? "YOU WIN" : "GAME OVER" );
    text_centered( 190, 1, color_white, "SCORE" );
    number_at( ( screen_width - 6 * bios_character_width ) / 2, 215, color_white, g->score, 6 );
    text_centered( 280, 1, color_white, "PRESS START" );
}

// une trame d'image : effacer, puis dessiner ce que dit l'écran courant (ne modifie rien)
void game_draw( const Game* g )
{
    clear_screen( color_black );

    switch( g->state )
    {
        case STATE_TITLE: draw_title( g );          break;
        case STATE_PLAY:  world_draw( &g->world );  break;
        case STATE_END:   draw_end( g );            break;
    }
}

// ---------------------------------------------------------------------------------------- main

int main( void )
{
    define_regions();
    sfx_init();
    change_state( &game, STATE_TITLE );

    while( 1 )
    {
        game_update( &game );
        game_draw( &game );
        end_frame();
        game.frame++;
    }
    return 0;
}
```
</details>

## Compilez-le

```sh
$ cd examples/scroller
$ python3 -I make_assets.py           # seulement pour régénérer assets/ : ils sont versionnés
$ mkdir -p obj
$ v32cc scroller.c -o obj/scroller.asm --rom-xml obj/scroller.xml && ./Make.sh
...
BUILD SUCCESSFUL
$ v32sim -r --fast --max-frames=1500 --input='START@100-102,A@110-1500,RIGHT@150-400,UP@420-470,DOWN@500-540' \
         --screenshot-at=300,500 --screenshot-file=/tmp/shot-%d.png bin/scroller.v32 </dev/null
```

`obj/scroller.xml` est ce que `v32cc` a déduit des indications de `art.h` et `sounds.h` : deux textures, `sheet` et `backdrop`, et cinq sons. Lancez `bin/scroller.v32` dans l'émulateur : la **croix directionnelle** fait voler le vaisseau, **A** tire, **START** démarre, met en pause et reprend la partie, et quitte l'écran de fin. Chaque étape se compile de la même façon ; les étapes 1 à 7 n'ont aucun son dans leur XML.

## Idées pour aller plus loin

- **Un troisième niveau.** Ajoutez une carte à `make_assets.py`, une table de vagues à `levels.h` et une ligne à `levels[]` ; modifiez `LEVEL_COUNT`. Rien dans `scroller.c` ne nomme un niveau.
- **Un nouvel ennemi.** Un troisième genre dans `Kind`, une structure, un pool, `*_spawn`, `*_update`, `*_draw`, un `case` de plus dans `launch` et une boucle de plus dans `world_collide`. Remarquez alors à quel point tout cela ressemble au tank : c'est là qu'une structure `Enemy` commune commencerait à être rentable.
- **Un bonus.** Un pool d'objets à ramasser qui tombent, une deuxième arme (trois tirs en éventail : seuls `shot_fire` et le temps de recharge changent).
- **Un boss en fin de niveau.** Arrêtez la caméra plus tôt (`CAMERA_END` comme champ de `Level`) et faites apparaître un grand tank avec beaucoup de points de vie.
- **Un meilleur score sur la carte mémoire.** Le chapitre 11 sauvegardait une table ; l'écran de fin a un score et une place pour un nom ([chapitre 13](13-data-tilemaps-and-saves.fr.md)).
- **Un affichage de débogage.** `get_cycle_counter()` ([chapitre 6](06-game-loop-and-timing.fr.md#le-budget-de-cycles)) affiché avec `number_at` montre le budget en direct.
- **Le même jeu, autrement.** Lisez les scrollers en [C++](../v32cxx/15-tutorial-scroller.fr.md), en [Lua](../v32lua/12-tutorial-scroller.fr.md) et en [assembleur](../v32as/13-tutorial-scroller.fr.md) : les mêmes nombres, d'autres formes.

---

← [11. Tutoriel : Snake](11-tutorial-snake.fr.md) · [Index](README.fr.md) · [13. Données, cartes de tuiles et carte mémoire](13-data-tilemaps-and-saves.fr.md) →
