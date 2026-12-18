[English](10-tutorial-pong.md) | [Español](10-tutorial-pong.es.md) | **Français**

# 10. Tutoriel : Pong

Pong est le plus petit jeu complet qui soit, et le construire est le moyen le plus rapide de voir les éléments des quatre chapitres précédents fonctionner ensemble : la trame et la machine à états du [chapitre 6](06-game-loop-and-timing.fr.md), les régions et les rectangles du [chapitre 7](07-graphics.fr.md), un instantané de la manette par joueur du [chapitre 8](08-input.fr.md), et un gestionnaire de sons du [chapitre 9](09-sound.fr.md). Ce chapitre le construit en quatre étapes, chacune un programme complet et compilable, et explique le *pourquoi* de chaque choix de conception : pourquoi l'état tient dans une seule struct, pourquoi la mise à jour et le dessin sont séparés, pourquoi la balle est un float et une raquette se déplace selon ce que son contrôleur *demande*, comment l'angle de rebond découle d'une seule soustraction, et comment un adversaire géré par l'ordinateur peut être lent, faillible et pourtant amusant.

Ce n'est pas un portage des versions en [assembleur](../v32as/11-tutorial-pong.fr.md), en [Lua](../v32lua/10-tutorial-pong.fr.md) ou en [C++](../v32cxx/13-tutorial-pong.fr.md). C'est le Pong que suggère le C tout simple : quelques structs, des fonctions qui opèrent sur elles, des tables pour les données, et un `switch` pour les états.

Il vous faut au moins le [chapitre 6](06-game-loop-and-timing.fr.md), et une compilation qui fonctionne ([chapitre 4](04-the-build-pipeline.fr.md)) ; les chapitres [7](07-graphics.fr.md), [8](08-input.fr.md) et [9](09-sound.fr.md) sont cités là où leurs éléments servent, et rien n'est réexpliqué. Le jeu terminé est [`examples/pong/pong.c`](examples/pong/pong.c) ; les étapes sont [`pong1.c`](examples/pong/pong1.c), [`pong2.c`](examples/pong/pong2.c) et [`pong3.c`](examples/pong/pong3.c), et chaque listing ci-dessous est extrait de ces fichiers.

## Sommaire

- [Comment lire ce chapitre](#comment-lire-ce-chapitre)
- [La conception](#la-conception)
  - [Une struct, deux fonctions par trame](#une-struct-deux-fonctions-par-trame)
  - [Des floats, et pourquoi pas la virgule fixe](#des-floats-et-pourquoi-pas-la-virgule-fixe)
  - [Les nombres qui définissent le jeu](#les-nombres-qui-définissent-le-jeu)
- [Étape 1 : le terrain et deux raquettes](#étape-1--le-terrain-et-deux-raquettes)
  - [Les ressources](#les-ressources)
  - [La table des régions](#la-table-des-régions)
  - [Les raquettes, et la mise à jour séparée du dessin](#les-raquettes-et-la-mise-à-jour-séparée-du-dessin)
- [Étape 2 : une balle](#étape-2--une-balle)
  - [Le service : vitesse et direction](#le-service--vitesse-et-direction)
  - [Les murs](#les-murs)
  - [Les maths de la collision](#les-maths-de-la-collision)
  - [L'accélération, et pourquoi la balle ne peut pas traverser](#laccélération-et-pourquoi-la-balle-ne-peut-pas-traverser)
- [Étape 3 : une struct, les états, un ordinateur contre qui jouer](#étape-3--une-struct-les-états-un-ordinateur-contre-qui-jouer)
  - [La struct Game](#la-struct-game)
  - [La machine à états](#la-machine-à-états)
  - [Le score](#le-score)
  - [Qui joue une raquette](#qui-joue-une-raquette)
  - [Le joueur ordinateur](#le-joueur-ordinateur)
  - [Dessiner à partir de l'état](#dessiner-à-partir-de-létat)
- [Étape 4 : le son, la pause et la sensation d'un point](#étape-4--le-son-la-pause-et-la-sensation-dun-point)
  - [Le son](#le-son)
  - [La pause](#la-pause)
  - [Un flash et une secousse](#un-flash-et-une-secousse)
- [Est-ce qu'il joue vraiment ? Un match scripté](#est-ce-quil-joue-vraiment--un-match-scripté)
- [Ce que ça coûte](#ce-que-ça-coûte)
- [Compilez et lancez](#compilez-et-lancez)
- [Idées pour aller plus loin](#idées-pour-aller-plus-loin)

## Comment lire ce chapitre

Tout se trouve dans [`examples/pong/`](examples/pong/README.fr.md), et le dossier est autonome : les utilitaires des chapitres précédents y ont été *copiés*, chacun avec un commentaire indiquant d'où il vient, si bien qu'il se compile sans rien d'autre autour. (Une copie est l'état honnête des choses pour l'instant : le [chapitre 14](14-multi-file-projects.fr.md) transforme ce genre d'utilitaires en bibliothèque.)

| Fichier | Ce que c'est |
|---|---|
| `pong1.c` | étape 1 : le terrain et deux raquettes déplacées par deux manettes |
| `pong2.c` | étape 2 : l'étape 1 plus une balle qui rebondit, accélère et est servie à nouveau |
| `pong3.c` | étape 3 : le jeu entier, sous forme d'une struct `Game` avec états, score et joueur ordinateur ; sans son |
| `pong.c` | étape 4, le jeu terminé : l'étape 3 plus le son, la pause et les effets d'un point |
| `art.h` | l'indication de texture, la table des régions, `put()` et `fill_rect()`, `text_centered()` |
| `pad.h` | l'instantané de manette du [chapitre 8](08-input.fr.md#une-structure-dentrées-lue-une-fois-par-trame), copié |
| `sfx.h`, `sounds.h` | le gestionnaire de sons du [chapitre 9](09-sound.fr.md#un-gestionnaire-de-son), réduit aux quatre effets de ce jeu |
| `make_assets.py` | écrit `assets/pong.png` et les quatre fichiers WAV (versionnés avec lui) |
| `*.script` | les scripts `v32shot` qui ont produit les captures d'écran et vérifié le jeu |

Les étapes sont cumulatives : chacune est la précédente plus ce que montre sa section, donc un listing est du code *nouveau ou modifié*. Compilez et lancez n'importe laquelle comme ceci (la convention de compilation du [chapitre 4](04-the-build-pipeline.fr.md)) :

```sh
$ cd examples/pong
$ v32cc pong2.c -o obj/pong2.asm --rom-xml obj/pong2.xml && ./Make.sh
$ ls bin
pong2.v32  pong2Opt.v32
```

`Make.sh` est écrit par `v32cc` à côté du source et réécrit pour chaque programme que vous compilez, donc compilez et lancez une étape à la fois. (`pong2Opt.v32` est le jumeau optimisé que `Make.sh` produit quand [v32opt](18-advanced-features.fr.md) est installé ; les captures d'écran et les chiffres présentés ici proviennent de la cartouche simple.)

## La conception

Avant tout code, ce qu'*est* Pong, en tant que données et en tant que comportement :

| Chose | Nature | Ce qu'elle contient ou fait |
|---|---|---|
| `Paddle` | struct | son centre (`x`, `y`), la manette qui la dirige, et la petite mémoire dont un joueur ordinateur a besoin |
| `Ball` | struct | son centre, sa vélocité, sa vitesse et les frappes de l'échange |
| `Game` | struct | **tout le reste** : l'état, les deux raquettes, la balle, les deux manettes, les scores, les minuteries |
| `paddle_update`, `ball_update`, `collide_ball_paddle` | fonctions sur ces structs | les règles du mouvement ; elles ne dessinent jamais |
| `game_update`, `game_draw` | fonctions sur `Game` | une trame de logique, une trame d'image |
| `change_state` | fonction | le seul endroit où l'on entre dans un état |
| `region_table`, `effects`, `menu_labels` | tables `const` | ce qui serait sinon une série d'instructions presque identiques |

### Une struct, deux fonctions par trame

Le `main` du jeu terminé est la boucle du [chapitre 6](06-game-loop-and-timing.fr.md#la-forme-dune-boucle-de-jeu), inchangée :

```c
    while( 1 )
    {
        game_update( &game );
        game_draw( &game );
        end_frame();
    }
```

et le reste découle de deux règles.

**Tout l'état du jeu se trouve dans une seule struct `Game`.** Pas dans une douzaine de globales : une struct que l'on peut passer à une fonction est un état sur lequel on peut raisonner. Tout ce dont `game_draw` a besoin est dans le `Game` qu'on lui donne, et rien d'autre ne décide de ce qui est à l'écran, ce qui rend la fonction de dessin sûre à lire, à sauter ou à appeler deux fois. Cela donne aussi à la machine à états un foyer évident : `game.state`. L'étape 2 garde l'état dans des globales, exprès, pour que l'étape 3 puisse montrer la différence : cette étape est un déplacement mécanique dans la struct, et les fonctions raccourcissent parce qu'elles ne vont plus chercher des globales.

**`game_update` modifie l'état et ne dessine rien ; `game_draw` dessine et ne modifie rien.** La boucle les appelle dans cet ordre, une fois chacune, à chaque trame. Le `const Game*` que prend `game_draw` est l'aide du compilateur pour tenir cette promesse (la seule exception, le décalage de la secousse, est une variable de portée fichier du code de dessin et est expliquée [plus bas](#un-flash-et-une-secousse)).

```mermaid
flowchart LR
    P["pad_read x2<br/>instantané des deux manettes"] --> S{"état ?"}
    S -->|title| T["menu"]
    S -->|serve| V["compte à rebours du service"]
    S -->|play| L["les raquettes bougent,<br/>la balle bouge, collisions,<br/>point ?"]
    S -->|point| Q["gel, flash, secousse"]
    S -->|paused| W["attendre START"]
    S -->|game over| G["attendre START"]
    T & V & L & Q & W & G --> D["game_draw :<br/>effacer, terrain, raquettes,<br/>balle, score, superposition"]
    D --> E["end_frame"]
    E --> P
```

### Des floats, et pourquoi pas la virgule fixe

La balle se déplace de fractions de pixel par trame : une vitesse de 5,5 et un angle de 20 degrés donnent `5.17` pixels vers la droite et `1.88` vers le bas, par trame. Une position entière ne peut pas contenir cela, et il existe deux réponses classiques : la **virgule fixe** (un `int` qui compte, disons, des 256es de pixel, avec des décalages pour retrouver le pixel) ou la **virgule flottante**.

Ce jeu utilise `float`, et la raison est propre à cette console. La virgule fixe existe parce que, sur beaucoup de processeurs, les instructions entières sont bien moins coûteuses que les instructions flottantes, ou parce qu'il n'y a pas d'unité flottante du tout. Vircon32 a une unité flottante, ses opérations flottantes (`FADD`, `FMUL`, `FDIV`, `SIN` et les autres) prennent **un cycle chacune, autant que les opérations entières**, et `float` occupe un mot comme tous les autres types ([chapitre 5](05-c-on-vircon32.fr.md#les-flottants-et-mathh)). La virgule fixe n'apporterait rien et coûterait en clarté : chaque multiplication demande un décalage en retour, chaque constante doit être mise à l'échelle, et le rebond a besoin de `sin` et `cos`, que le processeur fournit directement pour les floats. La position de la balle, sa vélocité et les positions des raquettes sont donc des floats, avec trois petites conséquences :

- **Dessiner demande un entier.** `draw_region_at` prend des coordonnées en pixels, donc `put()` convertit avec `(int)x`, qui tronque vers zéro. Faites-le à un seul endroit, et une position décalée d'une fraction de pixel est invisible.
- **Comparez avec `<` et `>`, jamais avec `==`.** Rien dans le jeu ne teste l'égalité de deux floats.
- **Mélanger floats et entiers implique une conversion.** Une conversion (`CFI`, `CIF`) est une instruction à part entière, d'un cycle ; quelques-unes par objet dessiné, ce n'est rien ici, et cela ne mériterait réflexion que dans un jeu comptant des milliers d'objets.

Les compteurs et les scores restent des `int` : les trames, les frappes et les points sont des nombres entiers, et l'arithmétique `int` sur eux est exacte.

### Les nombres qui définissent le jeu

Chaque nombre de réglage est un `#define` en tête de fichier, nommé d'après ce qu'il signifie dans le jeu, de sorte que changer la sensation du jeu se fait à un seul endroit et qu'aucune fonction ne contient un `5.0` ou un `72` nu :

```c
#define PADDLE_SPEED      6.0
#define SERVE_SPEED       5.0
#define BALL_ACCEL        0.5
#define BALL_MAX_SPEED    12.0
#define MAX_BOUNCE_ANGLE  1.0472
#define CPU_SPEED         4.4
#define CPU_REACTION      14
#define WIN_SCORE         7
```

Les positions sont en pixels et les vitesses en **pixels par trame** ([chapitre 6](06-game-loop-and-timing.fr.md#la-forme-dune-boucle-de-jeu)) : une balle à 12 pixels par trame traverse l'écran de 640 pixels en moins d'une seconde. L'origine est le coin supérieur gauche de l'écran, et les `x, y` d'une raquette et de la balle sont leurs **centres**, qui sont aussi l'emplacement des points d'ancrage (hotspots) de leurs régions. Les centres réduisent le test de collision à une soustraction par axe, et ils font de « où est-elle tombée sur la raquette » simplement `ball.y - paddle.y`.

## Étape 1 : le terrain et deux raquettes

Le premier programme n'a ni balle ni règles : deux raquettes, chacune dirigée par sa propre manette, dans un terrain avec des murs et un filet. Il met en place les trois choses sur lesquelles reposent toutes les étapes suivantes : les **ressources**, la **table des régions**, et la **séparation entre mise à jour et dessin**.

### Les ressources

Le jeu a une seule texture, `assets/pong.png`, de 320 x 128 pixels, peinte par [`make_assets.py`](examples/pong/make_assets.py) avec PIL et versionnée avec le script, comme au [chapitre 7](07-graphics.fr.md#les-indications-et-les-ressources-générées). Tout ce qu'elle contient est **blanc**, donc la couleur de multiplication la colore : la même région de raquette est cyan pour le joueur de gauche et orange pour celui de droite.

| Quoi | Où dans la texture | Taille |
|---|---|---|
| raquette | (0, 0) | 12 x 72 |
| balle | (16, 0) | 16 x 16, un disque aux bords adoucis |
| segment de filet | (40, 0) | 4 x 16 |
| un pixel blanc | (48, 0) | 1 x 1, étiré en rectangles |
| chiffres 0 à 9 | (n x 32, 80) | 32 x 48 chacun, style sept segments |

La région d'un pixel est l'astuce des rectangles du [chapitre 7](07-graphics.fr.md#les-rectangles) : les murs, l'assombrissement de la pause et le flash d'un point sont tous ce pixel, étiré. Les quatre sons sont produits par le même script (un bip à 660 Hz pour une raquette, un plus grave et plus sourd pour un mur, deux tons descendants pour un point, un arpège descendant pour la fin du match), donc `python3 make_assets.py` reconstruit les cinq fichiers.

### La table des régions

Les régions sont des **données** : un tableau `const` de structs, indexé par une enum, et une boucle qui les définit. Voici `art.h` :

```c
// les régions de la texture, dans l'ordre de la table ci-dessous
enum Region
{
    R_PADDLE, R_BALL, R_NET, R_PIXEL,
    R_DIGIT0, R_DIGIT1, R_DIGIT2, R_DIGIT3, R_DIGIT4, R_DIGIT5, R_DIGIT6, R_DIGIT7, R_DIGIT8, R_DIGIT9,
    REGION_COUNT
};
```

```c
// une ligne par région : son rectangle dans la texture (coins inclus) et son point d'ancrage
typedef struct
{
    int min_x, min_y, max_x, max_y;
    int hot_x, hot_y;
} RegionDef;
```

```c
const RegionDef region_table[ REGION_COUNT ] =
{
    [ R_PADDLE ] = {  0, 0, 11, 71,   6, 36 },      // ancrage au milieu : une raquette se place par son centre
    [ R_BALL   ] = { 16, 0, 31, 15,  24,  8 },      // la balle aussi
    [ R_NET    ] = { 40, 0, 43, 15,  40,  0 },      // un segment de filet, ancrage en haut à gauche
    [ R_PIXEL  ] = { 48, 0, 48,  0,  48,  0 },      // un pixel blanc, à étirer en rectangles
    [ R_DIGIT0 ] = DIGIT( 0 ), [ R_DIGIT1 ] = DIGIT( 1 ), [ R_DIGIT2 ] = DIGIT( 2 ),
    [ R_DIGIT3 ] = DIGIT( 3 ), [ R_DIGIT4 ] = DIGIT( 4 ), [ R_DIGIT5 ] = DIGIT( 5 ),
    [ R_DIGIT6 ] = DIGIT( 6 ), [ R_DIGIT7 ] = DIGIT( 7 ), [ R_DIGIT8 ] = DIGIT( 8 ),
    [ R_DIGIT9 ] = DIGIT( 9 ),
};
```

```c
// définit toutes les régions à partir de la table ; à appeler une fois, avant le premier dessin
void define_regions( void )
{
    select_texture( TEX_PONG );
    for( int i = 0; i < REGION_COUNT; i++ )
    {
        const RegionDef* r = &region_table[ i ];
        select_region( i );
        define_region( r->min_x, r->min_y, r->max_x, r->max_y, r->hot_x, r->hot_y );
    }
}
```

Trois décisions s'y trouvent. L'**enum** nomme chaque région et ses valeurs sont les indices de la table, donc `R_DIGIT0 + score` est la région d'un score. La **table** est `const`, elle vit donc dans la ROM de la cartouche ([chapitre 5](05-c-on-vircon32.fr.md#const-la-rom-et-lemplacement-des-données)) et ne coûte aucune instruction ; la *boucle* coûte quelques centaines de cycles, une seule fois. Et les **points d'ancrage** sont choisis selon la façon dont les objets sont placés : la raquette et la balle ont le leur au milieu (`6, 36` est le milieu d'une région de 12 x 72, en coordonnées de texture), donc dessiner au centre de l'objet ne demande aucun calcul ; le filet et les chiffres ont le leur en haut à gauche. La macro `DIGIT( n )` écrit dix lignes presque identiques à partir d'une formule.

Le dessin passe par un seul utilitaire, `put()`, et l'utilitaire de rectangle `fill_rect()` du chapitre 7 est copié à côté :

```c
// dessine une région de la texture du jeu avec son ancrage en (x, y), décalée par l'offset de la vue
void put( int region, float x, float y )
{
    select_texture( TEX_PONG );
    select_region( region );
    draw_region_at( (int)x + view_x, (int)y + view_y );
}
```

`put()` est l'endroit où le float devient des pixels, et où la secousse d'écran de l'étape 4 sera appliquée (`view_x` et `view_y` valent 0 d'ici là).

### Les raquettes, et la mise à jour séparée du dessin

```c
// une raquette : son centre, et la manette qui la dirige
typedef struct
{
    float x, y;
    int   pad;
} Paddle;
```

```c
// déplace une raquette de dy pixels, mais jamais dans les murs
void paddle_move( Paddle* p, float dy )
{
    p->y = clamp( p->y + dy, FIELD_TOP + PADDLE_H / 2, FIELD_BOTTOM - PADDLE_H / 2 );
}
```

```c
// une trame du jeu : lire les manettes, déplacer les raquettes (ne dessine rien)
void update( void )
{
    pad_read( &pad[ 0 ], 0 );
    pad_read( &pad[ 1 ], 1 );

    for( int i = 0; i < 2; i++ )
    {
        int dx, dy;
        pad_direction( &pad[ paddle[ i ].pad ], &dx, &dy );
        paddle_move( &paddle[ i ], dy * PADDLE_SPEED );
    }
}
```

`update` lit les deux manettes avec le `pad_read` du [chapitre 8](08-input.fr.md#une-structure-dentrées-lue-une-fois-par-trame) (l'instantané est pris une fois, et tout ce qui suit interroge la struct), transforme la croix directionnelle en -1, 0 ou 1 verticalement, et déplace la raquette de `dy * PADDLE_SPEED` pixels par trame. 6 pixels par trame traversent le terrain de 336 pixels en 56 trames, environ une seconde : assez vite pour paraître direct, et assez lentement pour qu'on puisse rater la balle. Le **clamp** garde le centre de la raquette entre les murs, avec une demi-hauteur de marge.

Remarquez que `paddle_move` prend *de combien se déplacer*, pas *quel bouton a été pressé*. C'est un choix pour l'étape 3 : l'ordinateur produira lui aussi une distance, et la fonction qui l'applique ne se soucie pas de sa provenance.

`draw` est l'autre moitié ; elle lit l'état et rien d'autre :

```c
// l'image du jeu (n'y modifie rien)
void draw( void )
{
    clear_screen( COLOR_BACKGROUND );
    draw_court();
    draw_paddle( &paddle[ 0 ], COLOR_LEFT );
    draw_paddle( &paddle[ 1 ], COLOR_RIGHT );
}
```

![Étape 1 : le terrain, la raquette de gauche en haut après un appui maintenu sur UP, celle de droite plus bas après DOWN](images/ch10-pong1.png)

Le script [`pong1.script`](examples/pong/pong1.script) a maintenu UP sur la manette 1 pendant 40 trames et DOWN sur la manette 2 pendant 20, et la capture à la trame 290 montre le résultat : la raquette de gauche a touché le mur du haut et s'est arrêtée (le clamp), celle de droite est descendue de 120 pixels (20 trames à 6 pixels).

```sh
$ v32shot $V32_BIOS bin/pong1.v32 pong1.script obj/p1 290
frame 290 -> obj/p1290.ppm
```

## Étape 2 : une balle

Le deuxième programme ajoute la balle, et avec elle tout ce qui relève de la physique : le service, les murs, les collisions avec les raquettes et la vitesse. L'état tient encore dans quelques globales (`Ball ball; Paddle paddle[ 2 ]; Pad pad[ 2 ];`), et quand la balle quitte le terrain, elle est simplement servie à nouveau. Personne ne marque.

```c
// la balle : centre, vélocité en pixels par trame, et la vitesse qu'elle est censée avoir
typedef struct
{
    float x, y;
    float vx, vy;
    float speed;                // la longueur de (vx, vy)
    int   hits;                 // frappes de raquette dans cet échange
} Ball;
```

La balle a une position et une **vélocité** (`vx`, `vy`, en pixels par trame). Elle a aussi une `speed`, qui est redondante, puisque c'est la longueur de `(vx, vy)`, mais qui vaut quand même d'être stockée : le rebond reconstruit la vélocité à partir d'un angle et d'une longueur, et c'est la longueur qui augmente au fil de l'échange.

### Le service : vitesse et direction

```c
// place la balle au milieu et la lance vers dir (+1 à droite, -1 à gauche), avec un léger angle aléatoire
void ball_serve( Ball* b, int dir )
{
    float angle = random_signed() * 0.35;          // environ 20 degrés d'un côté ou de l'autre
    b->x = FIELD_MIDDLE_X;
    b->y = FIELD_MIDDLE_Y;
    b->speed = SERVE_SPEED;
    b->hits = 0;
    b->vx = dir * b->speed * cos( angle );
    b->vy = b->speed * sin( angle );
}
```

Une vélocité, c'est une vitesse et une direction, et la direction se pense le plus facilement comme un **angle**. Pour un service, l'angle est petit et aléatoire (`random_signed()` va de -1.0 à 1.0 comme dans `sfx.h`, donc `* 0.35` donne jusqu'à environ 20 degrés d'un côté ou de l'autre), et les composantes découlent de la trigonométrie :

```text
vx = dir * speed * cos( angle )
vy =       speed * sin( angle )
```

`dir` vaut +1 (à droite) ou -1 (à gauche). La longueur de `(vx, vy)` est `speed` quel que soit l'angle, parce que `cos² + sin² = 1` : **un angle change l'endroit où va la balle, jamais sa vitesse**, ce qui est exactement la propriété recherchée. (`sin` et `cos` sont des fonctions de `math.h` qui prennent des radians et coûtent une douzaine de cycles : [chapitre 5](05-c-on-vircon32.fr.md#les-flottants-et-mathh).)

### Les murs

```c
// déplace la balle d'une trame et la fait rebondir sur les murs du haut et du bas
void ball_update( Ball* b )
{
    b->x += b->vx;
    b->y += b->vy;

    if( b->y - BALL_R < FIELD_TOP )
    {
        b->y = FIELD_TOP + BALL_R;              // de retour à l'intérieur, pour qu'elle ne puisse pas rester collée au mur
        b->vy = -b->vy;
    }
    else if( b->y + BALL_R > FIELD_BOTTOM )
    {
        b->y = FIELD_BOTTOM - BALL_R;
        b->vy = -b->vy;
    }
}
```

La balle se déplace de sa vélocité, et un mur inverse la composante verticale. Deux détails font la différence entre une balle qui fonctionne et une qui reste parfois collée :

- **Comparez le bord de la balle, pas son centre.** `y - BALL_R < FIELD_TOP` signifie « le haut de la balle est dans le mur ».
- **Remettez-la en place avant de la réfléchir.** La ligne `b->y = FIELD_TOP + BALL_R` place la balle exactement au contact du mur. Sans elle, une balle qui a pénétré de 4 pixels et s'est retournée pourrait encore être dans le mur à la trame suivante, se retourner de nouveau, et vibrer contre le mur.

Seul `vy` s'inverse, donc un rebond sur un mur conserve la vitesse et le mouvement horizontal, comme le ferait un vrai rebond.

### Les maths de la collision

La raquette est un rectangle de 12 de large et 72 de haut ; la balle est un carré de 16 de côté (elle se *dessine* comme un disque, et c'est le carré qui sert au test, ce qu'aucun joueur ne peut distinguer d'un cercle à cette taille). Deux rectangles alignés sur les axes se chevauchent quand, **sur chaque axe, la distance entre leurs centres est inférieure à la moitié d'une taille plus la moitié de l'autre**. Avec les centres comme coordonnées, cela fait une soustraction par axe :

```text
       |<---- 14 ---->|              half_w = ( PADDLE_W  + BALL_SIZE ) / 2 = ( 12 + 16 ) / 2 = 14
   +----+            +----+
   |    |            | B  |  ball    half_h = ( PADDLE_H  + BALL_SIZE ) / 2 = ( 72 + 16 ) / 2 = 44
   |    |            +----+
   |  P |
   |    |  paddle    they overlap when   | ball.x - paddle.x | <= half_w
   |    |                          and   | ball.y - paddle.y | <= half_h
   +----+
```

S'ils se chevauchent, c'est la raquette qui décide du rebond. La règle classique, celle qui fait de Pong un jeu d'adresse plutôt que de hasard, est que **l'angle dépend de l'endroit où tombe la balle** : le milieu de la raquette la renvoie tout droit, et les bords la renvoient en pente raide. Prenez `offset = ( ball.y - paddle.y ) / half_h`, qui vaut -1 quand le centre de la balle est un `half_h` entier au-dessus du centre de la raquette, 0 au milieu et +1 en bas ; multipliez par le plus grand angle que vous autorisez (60 degrés, `MAX_BOUNCE_ANGLE`) et vous obtenez l'angle de sortie :

```text
    offset   -1.0         -0.5          0           +0.5         +1.0
    angle    -60°         -30°          0°          +30°         +60°
                                  paddle
       ball goes up  \      \       +---+        /       /  ball goes down
         steeply      \      \      |   |       /       /      steeply
                       \      ___   |   |  ___ /       /
                              straight back from the middle
```

La même formule de vélocité que pour le service donne alors la nouvelle vélocité, vers le côté d'où la balle est venue. Pour une balle à 5,5 et à 12 pixels par trame :

| offset | angle | `vx, vy` à la vitesse 5,5 | `vx, vy` à la vitesse 12 |
|---|---|---|---|
| -1,0 (bord du haut) | -60° | 2.75, -4.76 | 6.00, -10.39 |
| -0,5 | -30° | 4.76, -2.75 | 10.39, -6.00 |
| 0 (milieu) | 0° | 5.50, 0.00 | 12.00, 0.00 |
| +0,5 | +30° | 4.76, 2.75 | 10.39, 6.00 |
| +1,0 (bord du bas) | +60° | 2.75, 4.76 | 6.00, 10.39 |

(`vx` est donné pour une balle qui part vers la droite.) Le plafond à 60 degrés compte : à 90, la balle partirait tout droit vers le haut sans vitesse horizontale et ne reviendrait jamais.

```c
// la balle rencontre-t-elle cette raquette ? Si oui, la fait rebondir : plus elle tombe loin du milieu
// de la raquette, plus elle repart en pente raide ; et elle va plus vite qu'avant. Renvoie 1 en cas de frappe.
int collide_ball_paddle( Ball* b, const Paddle* p )
{
    int   dir    = paddle_direction( p );
    float half_w = ( PADDLE_W + BALL_SIZE ) / 2.0;      // des centres plus proches que cela se chevauchent horizontalement
    float half_h = ( PADDLE_H + BALL_SIZE ) / 2.0;      // et plus proches que cela, verticalement

    // seulement une balle qui arrive vers la raquette, et dont le centre est encore devant elle
    if( b->vx * dir >= 0 )
        return 0;
    if( ( b->x - p->x ) * dir < 0 )
        return 0;

    // les deux rectangles se chevauchent si les centres sont plus proches que la somme des demi-tailles
    if( fabs( b->x - p->x ) > half_w || fabs( b->y - p->y ) > half_h )
        return 0;

    // où sur la raquette : -1 au bord du haut, 0 au milieu, +1 au bord du bas
    float offset = ( b->y - p->y ) / half_h;
    float angle  = offset * MAX_BOUNCE_ANGLE;

    b->speed = fmin( b->speed + BALL_ACCEL, BALL_MAX_SPEED );
    b->vx = dir * b->speed * cos( angle );
    b->vy = b->speed * sin( angle );
    b->x  = p->x + dir * half_w;                    // hors de la raquette, sur sa face
    b->hits++;
    return 1;
}
```

Lisez-la depuis le début, car les deux `return 0` du départ sont aussi importants que les maths :

1. **`b->vx * dir >= 0` : la balle doit venir vers la raquette.** `paddle_direction()` vaut +1 pour la raquette de gauche et -1 pour celle de droite, la direction dans laquelle une balle doit *repartir*, donc une balle qui se déplace *dans le sens de* `dir` est déjà en train de s'éloigner. Sans ce test, une balle qui chevauche la raquette pendant deux trames (une balle se déplace jusqu'à 12 pixels par trame, une raquette fait 12 de large) rebondirait les deux fois, et le second rebond la renverrait *dans* la raquette.
2. **`( b->x - p->x ) * dir < 0` : le centre de la balle doit encore être devant la raquette.** Une balle qui arrive par-dessus ou par-dessous la raquette et en effleure le bord supérieur a déjà dépassé la ligne médiane de la raquette ; la faire rebondir la ramènerait d'un coup sur l'*avant* de la raquette, une téléportation. Ce test transforme une interception tardive en ce qu'elle doit être : la balle passe derrière la raquette et le point est perdu.
3. **Le test de chevauchement** est constitué des deux comparaisons du schéma ci-dessus.
4. **Le rebond** est le tableau ci-dessus, avec l'augmentation de vitesse de la section suivante, et `b->x = p->x + dir * half_w` ramène la balle sur la face de la raquette, pour la même raison que le code des murs remet la balle en place : aucun chevauchement ne reste pour la trame suivante.

### L'accélération, et pourquoi la balle ne peut pas traverser

`b->speed = fmin( b->speed + BALL_ACCEL, BALL_MAX_SPEED )` rend chaque frappe de raquette plus rapide de 0,5 pixel par trame, jusqu'à 12 :

| frappes dans l'échange | 0 (service) | 1 | 2 | 4 | 8 | 12 | 14 et plus |
|---|---|---|---|---|---|---|---|
| pixels par trame | 5,0 | 5,5 | 6,0 | 7,0 | 9,0 | 11,0 | 12,0 |
| trames pour traverser le terrain | 117 | 106 | 97 | 83 | 65 | 53 | 49 |

Un échange qui se prolonge devient plus difficile : c'est toute la courbe de difficulté du jeu, en une ligne. Le **plafond** est un choix de conception qui a aussi une raison physique. Une simulation discrète déplace la balle d'un pas entier à chaque trame, et si ce pas est plus grand que la fenêtre de chevauchement, la balle peut sauter d'un côté de la raquette à l'autre sans jamais la chevaucher : c'est l'**effet tunnel** (*tunnelling*). Ici la fenêtre vaut `PADDLE_W + BALL_SIZE`, 28 pixels, et le pas est d'au plus 12, donc une balle en route vers une raquette passe toujours au moins une trame dans la fenêtre. Montez `BALL_MAX_SPEED` au-delà de 28 et la balle commencerait à sauter par-dessus les raquettes ; une balle plus rapide demande un test *balayé* (le segment parcouru par la balle, contre le rectangle de la raquette). Le plafond le rend inutile.

![Étape 2 : la balle en vol entre les deux raquettes](images/ch10-pong2.png)

`pong2.c` se joue sans score : service, rebond, et nouveau service quand la balle sort. Lancez-le avec deux manettes et renvoyez la balle avec différentes parties de la raquette : les angles sont tout l'intérêt de cette étape.

## Étape 3 : une struct, les états, un ordinateur contre qui jouer

L'étape 3 est le vrai jeu : le score, un écran titre, un joueur contre l'ordinateur, deux joueurs, une fin de partie. C'est aussi là que la conception passe de « quelques globales » à « un seul `Game` ».

### La struct Game

```c
// une raquette : son centre, la manette qui la dirige, et la mémoire de l'ordinateur quand il n'y en a pas
typedef struct
{
    float x, y;                 // centre de la raquette
    int   pad;                  // numéro de manette 0 ou 1, ou NO_PAD
    int   wait;                 // ordinateur : trames restantes avant qu'il réagisse à la balle qui arrive
    int   think;                // ordinateur : trames avant qu'il revise sa visée
    float target;               // ordinateur : le y vers lequel il se dirige
    float blunder;              // ordinateur : un écart qu'il a décidé de commettre, pour ce renvoi
    int   was_incoming;         // ordinateur : la balle venait-elle vers lui à la trame précédente ?
} Paddle;
```

```c
// le jeu entier
typedef struct
{
    enum State state;
    enum State paused_from;     // où revenir quand la pause se termine
    Paddle paddle[ 2 ];         // 0 est la raquette de gauche, 1 celle de droite
    Ball   ball;
    Pad    pad[ 2 ];            // les deux manettes, lues une fois par trame
    int    score[ 2 ];
    int    players;             // humains dans ce match : 0 (une démo), 1 ou 2
    int    menu;                // le choix de l'écran titre
    int    timer;               // trames restantes d'un service ou d'un point
    int    serve_dir;           // +1 : la prochaine balle part à droite, -1 : à gauche
    int    winner;              // 0 ou 1 une fois le match décidé, -1 avant
    int    best_rally;          // le plus long échange du match, en frappes
    int    flash;               // trames restantes du flash blanc après un point
    int    shake;               // trames restantes de la secousse après un point
} Game;
```

(Les listings de cette étape sont extraits du `pong.c` terminé. `pong3.c` est le même programme sans les lignes du son (`sfx_play`), de la pause (`paused_from`, `start_pressed`, `STATE_PAUSED`) et du flash et de la secousse d'un point (`flash`, `shake`), qu'ajoute l'[étape 4](#étape-4--le-son-la-pause-et-la-sensation-dun-point).) Chaque élément d'état est là : les manettes, parce que la mise à jour de chaque état les lit ; les deux raquettes dans un tableau, parce que la plupart du code les traite de la même façon (`for( i = 0; i < 2; i++ )`) et parce que les indices 0 et 1 *sont* « gauche » et « droite » ; les scores ; les minuteries. La mémoire de l'ordinateur (`wait`, `think`, `target`, `blunder`, `was_incoming`) se trouve dans la `Paddle` qu'il contrôle, donc la raquette d'un humain n'utilise tout simplement jamais ces champs : quelques mots perdus, en échange d'aucune seconde struct, d'aucun pointeur à suivre, et d'une raquette qui peut passer d'humain à ordinateur en changeant un seul champ (`pad`).

`Game game;` est une globale, et chaque fonction prend quand même un `Game*`. C'est voulu : les fonctions sont écrites comme si le jeu leur était passé, ce qui permet de les tester avec un autre `Game`, et `const Game*` permet à celles qui ne font que lire de le dire.

### La machine à états

```mermaid
stateDiagram-v2
    [*] --> TITLE
    TITLE --> SERVE: START ou A
    SERVE --> PLAY: la minuterie du service expire
    SERVE --> PAUSED: START
    PLAY --> POINT: la balle quitte le terrain
    PLAY --> PAUSED: START
    PAUSED --> SERVE: START
    PAUSED --> PLAY: START
    POINT --> SERVE: le gel se termine
    POINT --> GAME_OVER: le gel se termine, un camp a WIN_SCORE
    GAME_OVER --> TITLE: START
```

C'est la machine à enum et `switch` du [chapitre 6](06-game-loop-and-timing.fr.md#avec-un-enum-et-un-switch), avec les deux mêmes habitudes. **L'entrée dans un état passe par une seule fonction :**

```c
// tout changement d'état passe par ici, donc entrer dans un état n'a qu'un seul endroit où préparer les choses
void change_state( Game* g, enum State next )
{
    switch( next )
    {
        case STATE_TITLE:
            paddle_init( &g->paddle[ 0 ], 0, NO_PAD );
            paddle_init( &g->paddle[ 1 ], 1, NO_PAD );
            g->score[ 0 ] = 0;
            g->score[ 1 ] = 0;
            ball_reset( &g->ball );
            break;

        case STATE_SERVE:
            if( g->state != STATE_PAUSED )          // retour d'une pause : le compte à rebours continue
            {
                ball_reset( &g->ball );
                g->timer = SERVE_FRAMES;
            }
            break;

        case STATE_PLAY:
            if( g->state != STATE_PAUSED )          // retour d'une pause : la balle continue de voler
                ball_serve( &g->ball, g->serve_dir );
            break;

        case STATE_POINT:
            g->timer = POINT_FRAMES;
            g->flash = 10;
            g->shake = 16;
            sfx_play( FX_POINT );
            break;

        case STATE_GAME_OVER:
            sfx_play( FX_OVER );
            break;

        case STATE_PAUSED:
            break;
    }
    g->state = next;
}
```

Tout ce qui doit se produire *une fois, à l'entrée* est ici : réinitialiser les raquettes quand le titre apparaît, placer la balle au milieu pour un service, la lancer quand le jeu commence, et (dans le jeu terminé) le son du point et la secousse. (Les deux tests `if( g->state != STATE_PAUSED )` appartiennent à la pause de l'étape 4, [plus bas](#la-pause) : `pong3.c` n'a pas de pause et s'en passe.) Écrites aux endroits qui changent d'état, chacune de ces actions serait répétée, et oubliée à l'un d'eux. **`game_update` est un `switch`** avec une petite fonction par état :

```c
// une trame du jeu : lire les manettes, puis faire ce que dit l'état courant (ne dessine rien)
void game_update( Game* g )
{
    pad_read( &g->pad[ 0 ], 0 );
    pad_read( &g->pad[ 1 ], 1 );

    switch( g->state )
    {
        case STATE_TITLE:     update_title( g );     break;
        case STATE_SERVE:     update_serve( g );     break;
        case STATE_PLAY:      update_play( g );      break;
        case STATE_POINT:     update_point( g );     break;
        case STATE_PAUSED:    update_paused( g );    break;
        case STATE_GAME_OVER: update_game_over( g ); break;
    }
}
```

Les fonctions du titre, du service, du point et de la fin de partie font quelques lignes chacune. La plus intéressante est celle du jeu :

```c
void update_play( Game* g )
{
    for( int i = 0; i < 2; i++ )
        paddle_update( g, &g->paddle[ i ] );

    enum BallEvent event = ball_update( &g->ball );
    if( event == EVENT_WALL )
        sfx_play( FX_WALL );

    for( int i = 0; i < 2; i++ )
        if( collide_ball_paddle( &g->ball, &g->paddle[ i ] ) )
        {
            sfx_play( FX_HIT );
            if( g->ball.hits > g->best_rally )
                g->best_rally = g->ball.hits;
        }

    if( event == EVENT_OUT_LEFT )
        score_point( g, 1 );
    else if( event == EVENT_OUT_RIGHT )
        score_point( g, 0 );
    else if( start_pressed( g ) )
    {
        g->paused_from = STATE_PLAY;
        change_state( g, STATE_PAUSED );
    }
}
```

Lisez l'ordre : **les raquettes bougent, puis la balle, puis les collisions, puis les conséquences.** L'événement de la balle (`ball_update` renvoie un mur, ou une sortie par le bord gauche ou droit) est gardé dans une variable locale et traité *après* les collisions avec les raquettes, de sorte qu'une balle qui atteint la raquette à la trame même où elle aurait franchi le bord est quand même rattrapée. Ce n'est qu'ensuite qu'un point est marqué.

Le **service** est un état à part entière parce qu'un échange a besoin d'une respiration : la balle attend au milieu, en clignotant, pendant 75 trames (un clignotement au quart de seconde, `( g->timer / 8 ) % 2`), pendant que les raquettes bougent toujours, et `change_state( g, STATE_PLAY )` la lance. La minuterie est une variable décomptée, pas une différence du compteur de trames, donc une pause l'arrête ([chapitre 6](06-game-loop-and-timing.fr.md#des-trames-pas-des-secondes)).

### Le score

```c
// un point pour le camp `side` : l'autre camp reçoit le prochain service
void score_point( Game* g, int side )
{
    g->score[ side ]++;
    g->serve_dir = ( side == 0 ) ? 1 : -1;       // vers celui qui a perdu le point
    if( g->score[ side ] >= WIN_SCORE )
        g->winner = side;
    change_state( g, STATE_POINT );
}
```

Un point passe lui aussi par une seule fonction : le compter, décider qui sert ensuite, décider si le match est terminé, et entrer dans `STATE_POINT`. Deux choix méritent d'être défendus. **La balle va au joueur qui a perdu le point** (`serve_dir` pointe *vers* le perdant) : le perdant vient d'être puni et reçoit la balle la plus facile, ce qui garde les matchs serrés. Et **on n'entre pas dans la fin de partie ici, mais via la minuterie de l'état point** : le dernier point a toujours droit à ses 90 trames de gel, de secousse et de son, puis l'écran de fin de partie apparaît avec le score final encore visible derrière. `winner` vaut -1 jusqu'à ce que quelqu'un atteigne `WIN_SCORE` (7, un `#define` et un seul chiffre, puisque le score est dessiné avec un seul glyphe).

### Qui joue une raquette

Un match compte 0, 1 ou 2 humains. Les trois choix de l'écran titre forment une table, pas trois `if` :

```c
// les choix de l'écran titre : le libellé et le nombre d'humains que chacun représente
const char* menu_labels[ 3 ]  = { "1 PLAYER", "2 PLAYERS", "DEMO" };
const int   menu_players[ 3 ] = { 1, 2, 0 };
```

et `new_match` transforme le choix en raquettes :

```c
// démarre un match avec les humains choisis sur l'écran titre
void new_match( Game* g )
{
    g->players = menu_players[ g->menu ];
    paddle_init( &g->paddle[ 0 ], 0, g->players >= 1 ? 0 : NO_PAD );
    paddle_init( &g->paddle[ 1 ], 1, g->players == 2 ? 1 : NO_PAD );
    g->score[ 0 ] = 0;
    g->score[ 1 ] = 0;
    g->winner = -1;
    g->best_rally = 0;
    g->serve_dir = ( rand() % 2 ) ? 1 : -1;
    change_state( g, STATE_SERVE );
}
```

`Paddle.pad` est le numéro de la manette qui dirige la raquette, ou `NO_PAD` (-1) pour l'ordinateur. Un joueur, c'est la raquette de gauche sur la manette 1 ; deux joueurs ajoutent la manette 2 pour la raquette de droite ; la **démo**, ce sont deux ordinateurs. Ainsi, le reste du jeu ne demande jamais « est-ce une partie à un joueur ? » :

```c
// déplace une raquette pendant une trame, quel que soit celui qui la joue
void paddle_update( Game* g, Paddle* p )
{
    if( p->pad == NO_PAD )
        paddle_move( p, cpu_steer( p, &g->ball ) );
    else
        paddle_move( p, human_steer( g, p ) );
}
```

Chaque raquette, quel que soit son joueur, produit *de combien se déplacer à cette trame*, et `paddle_move` l'applique avec le même clamp. C'est le choix que l'étape 1 a préparé : un humain interroge `human_steer`, qui lit la croix directionnelle de la manette et multiplie par `PADDLE_SPEED` ; l'ordinateur interroge `cpu_steer`. Un troisième type de joueur (un joueur enregistré, par exemple) serait une troisième fonction et un `if` de plus.

La démo vaut d'être là pour plus que la vitrine : elle joue un match entier sans aucune entrée, et c'est ainsi que ce chapitre [vérifie que le jeu fonctionne](#est-ce-quil-joue-vraiment--un-match-scripté).

### Le joueur ordinateur

Un adversaire géré par l'ordinateur a deux tâches qui tirent en sens opposés : être **assez bon pour renvoyer un service**, et **assez mauvais pour perdre**. La façon habituelle d'obtenir les deux est de lui donner les limites d'un humain, puis quelques-unes à lui, plutôt que de le faire « mal jouer » au hasard. Les constantes :

| Réglage | Valeur | Ce qu'il fait |
|---|---|---|
| `CPU_SPEED` | 4,4 px/trame | sa vitesse maximale : celle d'un humain est 6,0, et une balle rapide et pentue se déplace jusqu'à 10,4 px/trame verticalement, donc il ne peut pas tout rattraper |
| `CPU_REACTION` | 14 trames | le délai après que la balle s'est tournée vers lui avant qu'il commence à bouger : environ un quart de seconde, le temps de réaction d'un humain |
| `CPU_THINK` | 8 trames | la fréquence à laquelle il revoit sa visée pendant le suivi : il suit la balle par paliers, pas parfaitement |
| `CPU_AIM_ERROR` | 22 px | sa visée est décalée d'au plus cette valeur, donc il renvoie souvent la balle avec le bord de la raquette, en biais |
| `CPU_BLUNDER_ODDS` | 1 sur 7 | un renvoi pour lequel il vise `0.8 x PADDLE_H` trop haut ou trop bas : il fait des erreurs |
| `CPU_DEADZONE` | 4 px | assez près : il s'arrête plutôt que de trembler autour de sa cible |

```c
// de combien l'ordinateur veut déplacer la raquette à cette trame
// Il est lent exprès : il réagit tard, vise avec une erreur, vise parfois mal, et ne peut pas devancer
// une balle rapide et pentue, parce que sa vitesse est plafonnée.
float cpu_steer( Paddle* p, const Ball* ball )
{
    int incoming = ball->vx * paddle_direction( p ) < 0;

    if( !incoming )
    {
        // attendre au milieu, et se préparer à être lent à remarquer la prochaine balle
        p->target = FIELD_MIDDLE_Y;
        p->wait = CPU_REACTION;
        p->was_incoming = 0;
    }
    else
    {
        if( !p->was_incoming )
        {
            // la balle vient de se tourner vers nous : décider, pour ce renvoi, s'il y aura une bévue
            p->blunder = 0.0;
            if( rand() % CPU_BLUNDER_ODDS == 0 )
                p->blunder = ( rand() % 2 ? 1 : -1 ) * PADDLE_H * 0.8;
            p->think = 0;
        }
        p->was_incoming = 1;

        if( p->wait > 0 )
            p->wait--;
        else if( --p->think <= 0 )
        {
            // revoir la visée sur la hauteur de la balle, avec une erreur
            p->target = ball->y + p->blunder + random_range( -CPU_AIM_ERROR, CPU_AIM_ERROR );
            p->think = CPU_THINK;
        }
    }

    float distance = p->target - p->y;
    if( fabs( distance ) < CPU_DEADZONE )
        return 0.0;
    return clamp( distance, -CPU_SPEED, CPU_SPEED );
}
```

Lecture : `incoming` est vrai quand la balle se dirige vers cette raquette. Tant que ce n'est **pas** le cas, l'ordinateur dérive vers le milieu et garde sa minuterie de réaction pleine, de sorte qu'il est toujours lent à remarquer la balle *suivante*. Dès que la balle se tourne vers lui (`was_incoming` faux, puis vrai), il décide, **une fois pour ce renvoi**, s'il fera une bévue ; puis il attend `CPU_REACTION` trames, et seulement alors il regarde la balle, toutes les `CPU_THINK` trames, et vise la hauteur de la balle plus la bévue plus une erreur aléatoire. Les quatre dernières lignes transforment une cible en mouvement : s'arrêter dans la zone morte, sinon parcourir la distance, **mais jamais plus vite que `CPU_SPEED`**.

Tout ce que sait l'ordinateur, c'est ce que voit un humain : la position de la balle et le sens dans lequel elle se déplace. Il ne prédit pas où la balle va arriver (pas de réflexion de la trajectoire sur les murs) : il suit la hauteur de la balle à mesure qu'elle arrive, et c'est pourquoi une balle rapide et pentue le bat, et pourquoi la stratégie d'un bon joueur contre lui est la même que contre une personne : « donner de l'angle, et accélérer ».

Tout ici est un nombre dans un `#define`. Pour un adversaire plus coriace, augmentez `CPU_SPEED`, diminuez `CPU_REACTION` et la probabilité de `CPU_BLUNDER_ODDS`, et réduisez `CPU_AIM_ERROR` ; les [idées pour aller plus loin](#idées-pour-aller-plus-loin) suggèrent d'en faire des niveaux de difficulté.

### Dessiner à partir de l'état

```c
// l'image complète de l'état courant (ne modifie rien dans le jeu)
void game_draw( const Game* g )
{
    char text[ 48 ];

    // la secousse : tant qu'elle dure, tout est dessiné décalé de quelques pixels, d'une quantité qui s'éteint
    view_x = 0;
    view_y = 0;
    if( g->shake > 0 )
    {
        view_x = random_range( -g->shake, g->shake ) / 3;
        view_y = random_range( -g->shake, g->shake ) / 3;
    }

    clear_screen( COLOR_BACKGROUND );

    if( g->state == STATE_TITLE )
    {
        draw_court();
        draw_paddle( &g->paddle[ 0 ], COLOR_LEFT );
        draw_paddle( &g->paddle[ 1 ], COLOR_RIGHT );
        set_multiply_color( COLOR_TEXT );
        text_centered( 50, "PONG", 6 );
        for( int i = 0; i < 3; i++ )
        {
            set_multiply_color( i == g->menu ? COLOR_LEFT : COLOR_NET );
            text_centered( 176 + i * 42, menu_labels[ i ], 2 );
        }
        set_multiply_color( COLOR_TEXT );
        if( ( get_frame_counter() / 30 ) % 2 == 0 )
            text_centered( 322, "UP / DOWN choose, START plays", 1 );
        set_multiply_color( color_white );
    }
    else
    {
        draw_field( g );

        // la balle est cachée pendant l'affichage d'un point, et clignote en attendant d'être servie
        if( g->state == STATE_PLAY || g->state == STATE_PAUSED ||
            ( g->state == STATE_SERVE && ( g->timer / 8 ) % 2 == 0 ) )
            draw_ball( &g->ball );
    }

    set_multiply_color( COLOR_TEXT );
    switch( g->state )
    {
        case STATE_PAUSED:
            dim_screen( 140 );
            set_multiply_color( COLOR_TEXT );
            text_centered( 150, "PAUSED", 4 );
            text_centered( 220, "START to resume", 1 );
            break;

        case STATE_GAME_OVER:
            dim_screen( 140 );
            set_multiply_color( COLOR_TEXT );
            strcpy( text, side_name( g, g->winner ) );
            strcat( text, g->players == 1 && g->winner == 0 ? " WIN!" : " WINS!" );
            if( g->players == 1 && g->winner == 1 )
                strcpy( text, "CPU WINS" );
            text_centered( 120, text, 4 );
            strcpy( text, "LONGEST RALLY: " );
            itoa( g->best_rally, text + strlen( text ), 10 );
            text_centered( 200, text, 2 );
            text_centered( 250, "START: title", 1 );
            break;

        default:
            break;
    }
    set_multiply_color( color_white );

    // le flash après un point : blanc, s'estompant sur ses dix trames
    if( g->flash > 0 )
        fill_rect( 0, 0, screen_width, screen_height, make_color_rgba( 255, 255, 255, g->flash * 8 ) );

    view_x = 0;
    view_y = 0;
}
```

`game_draw` est elle aussi une fonction en forme de `switch` sur l'état, mais une petite : le terrain, les scores et les raquettes sont dessinés par tous les états sauf le titre ; la balle n'est dessinée que lorsqu'elle doit être vue (en jeu, en pause, et pendant la moitié visible du clignotement du service) ; et les superpositions (le message de pause, le message de fin de partie) sont dessinées en dernier, par-dessus tout. Le dessin ne modifie jamais le jeu. Le texte de fin de partie, `"LEFT WINS!"`, `"CPU WINS"` et ainsi de suite, est assemblé avec `strcpy` et `strcat` dans un tampon local à partir du nom du gagnant.

![L'écran titre : PONG, les trois choix avec le choix courant en surbrillance](images/ch10-title.png)

![Un échange dans la démo : un point marqué, la balle en vol entre les raquettes](images/ch10-rally.png)

## Étape 4 : le son, la pause et la sensation d'un point

`pong.c` est l'étape 3 avec trois ajouts, tous petits parce que la conception a prévu une place pour chacun.

### Le son

Le gestionnaire de sons du [chapitre 9](09-sound.fr.md#un-gestionnaire-de-son) est copié sous le nom `sfx.h` et allégé : la musique, les fondus et l'utilitaire de durée de son ont disparu, et la table contient les quatre effets de ce jeu, chacun sur son propre canal pour qu'un point ne coupe jamais une frappe de raquette qui résonne encore ([chapitre 9](09-sound.fr.md#un-canal-pour-chaque-sorte-deffet)) :

```c
const Effect effects[ FX_COUNT ] =
{
    [ FX_HIT   ] = { SND_HIT,   CH_HIT,   0.7, 0.06 },
    [ FX_WALL  ] = { SND_WALL,  CH_WALL,  0.6, 0.04 },
    [ FX_POINT ] = { SND_POINT, CH_SCORE, 0.8, 0.00 },
    [ FX_OVER  ] = { SND_OVER,  CH_SCORE, 0.8, 0.00 },
};
```

et une frappe reçoit une petite **variation de hauteur** ([chapitre 9](09-sound.fr.md#variation-de-hauteur)) pour qu'un échange de cinquante frappes ne fasse pas cinquante bips identiques. Les appels tiennent en une ligne chacun, à l'endroit où l'événement se produit : `sfx_play( FX_WALL )` là où `update_play` voit l'événement de mur, `sfx_play( FX_HIT )` dans la boucle de collision, et les sons du point et de la fin de partie dans le code d'entrée de `change_state`, de sorte qu'ils ne jouent qu'une seule fois, quelle que soit la durée de l'état. `main` appelle `sfx_init()` une fois.

### La pause

START met en pause, et START reprend. La pause est un état comme les autres, avec un champ supplémentaire, `paused_from`, pour pouvoir revenir à celui du service ou du jeu qu'elle a interrompu :

```c
// un humain a-t-il demandé la pause ? Le START de la manette 1 le fait toujours ; celui de la manette 2 seulement dans un match à deux joueurs.
int start_pressed( const Game* g )
{
    return pad_pressed( &g->pad[ 0 ], PAD_START ) ||
           ( g->players == 2 && pad_pressed( &g->pad[ 1 ], PAD_START ) );
}
```

```c
void update_paused( Game* g )
{
    if( start_pressed( g ) )
        change_state( g, g->paused_from );
}
```

Quitter la pause passe par `change_state` comme tout autre changement, et c'est un piège : `change_state( g, STATE_PLAY )` est la façon dont un échange *commence*, et entrer dans le jeu sert la balle. Une première version de ce programme faisait exactement cela à chaque reprise : la balle perdait sa vitesse, prenait un nouvel angle aléatoire vers le camp qui avait reçu le dernier service (souvent en repartant tout droit d'où elle venait), et le compteur d'échange revenait à 0 ; une pause pendant le service relançait son compte à rebours. Reprendre n'est pas entrer, donc `change_state` saute le travail d'entrée du service et du jeu quand l'état qu'il quitte est `STATE_PAUSED` (les deux tests de son listing [plus haut](#la-machine-à-états)) ; tout le reste concernant la balle et la minuterie a simplement été laissé tel quel. Le serpent du [chapitre 11](11-tutorial-snake.fr.md) fait de même pour son état de jeu.

`start_pressed` est un *appui* (`== 1`, [chapitre 8](08-input.fr.md#maintenu-enfoncé-relâché)), donc le START qui met en pause ne peut pas aussi reprendre à la trame suivante. Le START de la première manette met toujours en pause, donc une démo peut aussi être mise en pause ; le START de la seconde manette ne compte que dans un match à deux joueurs. (Rien ne s'exécute dans `STATE_PAUSED` hormis l'attente de START : la balle, les raquettes et la minuterie du service restent immobiles. Un son en cours se termine, ce qui est le bon comportement pour un bip.)

### Un flash et une secousse

Quand un point est marqué, un peu d'exagération aide le joueur à remarquer qu'il s'est passé quelque chose. L'état point règle deux compteurs, `flash = 10` et `shake = 16`, et les décompte ; `game_draw` les transforme en images :

```c
    // la secousse : tant qu'elle dure, tout est dessiné décalé de quelques pixels, d'une quantité qui s'éteint
    view_x = 0;
    view_y = 0;
    if( g->shake > 0 )
    {
        view_x = random_range( -g->shake, g->shake ) / 3;
        view_y = random_range( -g->shake, g->shake ) / 3;
    }
```

```c
    // le flash après un point : blanc, s'estompant sur ses dix trames
    if( g->flash > 0 )
        fill_rect( 0, 0, screen_width, screen_height, make_color_rgba( 255, 255, 255, g->flash * 8 ) );
```

La **secousse** est un décalage aléatoire, d'au plus un tiers du compteur de secousse restant, ajouté à tout ce que dessine la trame : `put()` et `fill_rect()` ajoutent `view_x` et `view_y` à chaque coordonnée, donc aucune fonction de dessin n'a besoin de connaître la secousse. Le compteur est sa propre enveloppe, puisque le décalage diminue à mesure qu'il décroît. Le **flash** est un rectangle blanc plein écran dont l'alpha vaut `flash * 8`, la région d'un pixel étirée sur tout l'écran : environ 80 sur 255 à la première trame, s'estompant jusqu'à rien. Les deux sont remis à 0 à la fin de `game_draw`, ce qui est l'exception à « le dessin ne modifie rien » : `view_x` et `view_y` sont des variables côté dessin, fixées et effacées à l'intérieur d'un seul appel.

![La trame après un point : le terrain clignote en blanc et est légèrement secoué, le score a changé, la balle a disparu](images/ch10-point.png)

![Deux joueurs : la manette 1 maintient UP et la manette 2 maintient DOWN, les raquettes contre les murs opposés](images/ch10-twoplayers.png)

![En pause : le terrain assombri, PAUSED par-dessus](images/ch10-paused.png)

![La fin d'un match contre l'ordinateur : le score final visible en sourdine derrière CPU WINS et le plus long échange du match](images/ch10-gameover.png)

## Est-ce qu'il joue vraiment ? Un match scripté

Un jeu qui compile n'est pas un jeu qui se joue. La vérification est un *match* : une exécution avec des entrées scriptées, dont on peut lire le résultat dans ses captures d'écran et, mieux, dans ce que le jeu a *fait*, ce que ses propres sons enregistrent.

La **démo** est le test idéal, car elle n'a besoin d'aucune entrée au-delà de « démarrer » : deux joueurs ordinateur jouent jusqu'à 7 sans aide. [`demo.script`](examples/pong/demo.script) tient en quatre lignes :

```text
# la démo : ordinateur contre ordinateur. UP sur le titre reboucle vers DEMO, START commence.
0 connect 0 1
300 tap 0 up
310 tap 0 start
```

et `v32orun` peut exécuter les mêmes entrées avec `-p` et afficher ce qui a été demandé au SPU (`-s`, comme au [chapitre 9](09-sound.fr.md)). Une frappe de raquette assigne le son 0 à un canal, un rebond sur un mur le son 1, un point le son 2 et la fin du match le son 3, donc compter les assignations revient à compter les événements :

```sh
$ v32orun --bios $V32_BIOS --cart bin/pong.v32 -f 13000 -s \
      -p "300:Up=1;301:Up=-1;310:Start=1;311:Start=-1" \
    | awk '/ChannelAssignedSound = [0-9]/ { n[$5]++ } END { for( k in n ) print "sound", k, n[k] }'
sound 3 1
sound 2 11
sound 1 66
sound 0 74
```

Le match compte **74 frappes de raquette, 66 rebonds sur les murs, 11 points et exactement une fin de partie** : un échange a eu lieu, les murs et les raquettes ont renvoyé la balle, des points ont été marqués, et le match s'est terminé une fois. Onze points, cela correspond à un match en 7 : le gagnant en a 7 et le perdant 4. Les trames auxquelles les sons de point et de fin de partie ont été assignés montrent la machine à états à l'œuvre :

```sh
$ v32orun --bios $V32_BIOS --cart bin/pong.v32 -f 13000 -s -p "300:Up=1;301:Up=-1;310:Start=1;311:Start=-1" \
    | awk '/ChannelAssignedSound = [23]$/ { print $1, "sound", $5 }' | tail -3
F7994 sound 2
F9286 sound 2
F9376 sound 3
```

Le dernier point est à la trame 9 286 et le son de fin de partie 90 trames plus tard, à 9 376 : le gel de `POINT_FRAMES`, comme prévu.

Les **captures d'écran** vérifient le côté humain. (Ce sont des exécutions séparées des scripts par `v32shot` : le match tire sa graine de la trame à laquelle START est pressé, et les deux exécuteurs transmettent l'appui à une trame d'écart, donc les matchs diffèrent dans leurs détails.) [`oneplayer.script`](examples/pong/oneplayer.script) démarre un match à un joueur avec l'humain immobile, et les captures de l'exécution montrent le score qui change à mesure que les points sont marqués (un flash à la trame 646 est le premier, 1-0 pour le camp de l'humain : la balle a dépassé l'ordinateur), l'ordinateur gagnant 7 à 2 à la trame 3 400, et l'écran de fin de partie avec le plus long échange. [`twoplayer.script`](examples/pong/twoplayer.script) utilise les deux manettes (DOWN sur le titre sélectionne deux joueurs), déplace chaque raquette, et teste la pause avec le START d'une manette et la reprise avec celui de l'autre. La capture de la pause ci-dessus en provient.

> [!TIP]
> Scriptez le test *avant* que la fonctionnalité soit terminée. [`pong2.script`](examples/pong/pong2.script) n'a aucune entrée, et une capture de son exécution suffit pour voir les murs et les collisions avec les raquettes à l'œuvre bien avant que le score n'existe. Une exécution scriptée qui échoue de la même façon à chaque fois est un bogue que l'on peut corriger ; un bogue que l'on reproduit en jouant est un bogue qu'on ne reverra peut-être jamais.

## Ce que ça coûte

Le [chapitre 6](06-game-loop-and-timing.fr.md#mesurer-de-lextérieur--v32orun--b) mesurait les trames avec `v32orun -b` ; la voici appliquée au jeu terminé, sur un match à un joueur avec une pause au milieu. Les chiffres sont des cycles par trame, sur 250 000, sur les trames où le jeu était dans chaque état :

| État | Cycles par trame (moyenne) | Part du budget | Pourquoi |
|---|---|---|---|
| titre | environ 4 000 | 1,6 % | le texte du menu : chaque caractère est un dessin |
| service | 2 363 | 0,9 % | terrain, raquettes, une balle qui clignote, une raquette ordinateur qui réfléchit |
| jeu | 2 617 | 1,0 % | la même chose, plus la balle et les tests de collision |
| pause | 3 405 | 1,4 % | le dessin du jeu, plus un rectangle d'assombrissement et le texte |
| la pire trame de toute l'exécution | 5 314 | 2,1 % | un point : la secousse et le flash |

```sh
$ v32orun --bios $V32_BIOS --cart bin/pong.v32 -f 3500 -b -p "300:Start=1;301:Start=-1" | awk '/^FC/ && $2>=400 && $2<=402'
FC 400 2620 0
FC 401 2620 0
FC 402 2620 0
```

Le jeu entier, avec ses floats, sa trigonométrie, son joueur ordinateur et sa machine à états, utilise environ **un pour cent du processeur** : la logique en est une petite partie et le dessin l'essentiel. Une trame de jeu, ce sont 20 commandes de dessin : un effacement, les deux murs, douze segments de filet, deux chiffres, deux raquettes et la balle. Ce dernier point, en cycles, justifie le choix des floats et de `cos` et `sin` plutôt que des astuces en virgule fixe : il n'y a jamais eu un cycle à économiser. Ce que le chiffre *dit*, en revanche, c'est que le coût réside dans le **nombre de dessins**, comme au chapitre 6, et que c'est là qu'il faut regarder en premier si vous enrichissez le jeu.

Le **GPU** est l'autre budget ([chapitre 7](07-graphics.fr.md#le-budget-de-pixels)). En comptant les pixels selon l'arithmétique de ce chapitre, une trame de jeu, c'est l'effacement (640 x 360 = 230 400), deux murs (7 680 chacun), le filet (12 x 64), les chiffres (2 x 1 536), les raquettes (2 x 864) et la balle (256) : environ 251 600 pixels, **12 % des neuf écrans que le GPU accorde à une trame**. Le flash plein écran et l'assombrissement de la pause représentent un écran de plus chacun, 230 400 pixels, c'est pourquoi ce sont des rectangles uniques étirés et non de nombreux petits, et pourquoi ils sont assez bon marché pour être utilisés librement.

La cartouche fait environ 460 Ko, et presque tout est constitué de ressources : la texture de 320 x 128 fait 164 Ko et les quatre sons 277 Ko (chaque échantillon occupe 4 octets dans la cartouche, donc l'arpège d'une seconde de la fin de partie fait 176 Ko à lui seul) ; le programme représente les 19 Ko restants. Si la taille compte un jour, c'est sur les sons qu'il faut économiser : plus courts, ou à une fréquence plus basse ([chapitre 9](09-sound.fr.md#ce-que-coûte-le-son--la-rom)).

## Compilez et lancez

```sh
$ cd examples/pong
$ python3 make_assets.py           # seulement pour régénérer assets/ : ils sont versionnés
$ v32cc pong.c -o obj/pong.asm --rom-xml obj/pong.xml && ./Make.sh
...
Compile the C code
--------------------------

Assemble the ASM code
--------------------------

Convert the textures and sounds
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
```

`obj/pong.xml` est ce que `v32cc` a déduit des indications de `art.h` et `sounds.h` ([chapitre 4](04-the-build-pipeline.fr.md#la-définition-de-rom-générée)) :

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="pong" version="1.0" />
    <binary path="pong.vbin" />
    <textures>
        <texture path="pong.vtex" />
    </textures>
    <sounds>
        <sound path="hit.vsnd" />
        <sound path="wall.vsnd" />
        <sound path="point.vsnd" />
        <sound path="over.vsnd" />
    </sounds>
</rom-definition>
```

Jouez à `bin/pong.v32` dans l'émulateur Vircon32. Commandes : **UP / DOWN** déplacent votre raquette et choisissent dans le menu ; **START** (ou **A** sur le titre) démarre un match, met en pause et reprend, et quitte l'écran de fin de partie. Une seconde manette est le second joueur.

Exécutez un script sans affichage et prenez des captures d'écran (les scripts connectent eux-mêmes les manettes ; les numéros de trame comptent le logo du BIOS, donc la première trame de la cartouche est vers 250) :

```sh
$ v32shot $V32_BIOS bin/pong.v32 twoplayer.script obj/t 440 910
frame 440 -> obj/t440.ppm
frame 910 -> obj/t910.ppm
```

Nettoyez le dossier avec `rm -rf obj bin Make.sh Make.bat` ; il reste les sources, `make_assets.py`, les ressources et les scripts.

## Idées pour aller plus loin

- **Des niveaux de difficulté.** `CPU_SPEED`, `CPU_REACTION`, `CPU_AIM_ERROR` et `CPU_BLUNDER_ODDS` sont des constantes. Faites-en les champs d'une petite struct `Difficulty`, une table `const` de trois lignes (facile, normal, difficile), et ajoutez le choix au menu du titre. Le code de l'ordinateur ne change pas, seule la provenance de ses nombres change.
- **De l'effet.** Dans `collide_ball_paddle`, ajoutez au `vy` de sortie une partie du propre mouvement de la raquette pendant cette trame, de sorte qu'une raquette en mouvement « coupe » la balle. Il vous faut la vélocité de la raquette, ce qui signifie que `paddle_move` doit stocker le `dy` qu'il a appliqué.
- **Un ordinateur qui anticipe.** Au lieu de suivre la hauteur de la balle, calculez où la balle croisera le x de la raquette, en repliant la trajectoire sur les murs ; un rebond, c'est `y = FIELD_TOP + BALL_R + fmod( ... )` avec un miroir. Ne l'utilisez qu'à un niveau difficile, en gardant la bévue et l'erreur.
- **De la musique.** Ajoutez une piste en boucle sur `CH_MUSIC` avec les fondus du [chapitre 9](09-sound.fr.md#changements-de-scène-et-fondus), en fondu entrant au début d'un match et sortant à la fin de partie.
- **Un meilleur score sur la carte mémoire.** Conservez le plus long échange de tous les temps ([chapitre 13](13-data-tilemaps-and-saves.fr.md)) : `best_rally` est déjà compté, et le [chapitre 11](11-tutorial-snake.fr.md) montre comment sauvegarder un score.
- **Une collision balayée.** Montez `BALL_MAX_SPEED` au-delà de 30 pour que la balle traverse les raquettes ; puis ajoutez le test balayé décrit [plus haut](#laccélération-et-pourquoi-la-balle-ne-peut-pas-traverser) et regardez le phénomène cesser.

---

← [9. Le son](09-sound.fr.md) · [Index](README.fr.md) · [11. Tutoriel : Snake](11-tutorial-snake.fr.md) →
