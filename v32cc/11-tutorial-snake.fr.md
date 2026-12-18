[English](11-tutorial-snake.md) | [Español](11-tutorial-snake.es.md) | **Français**

# 11. Tutoriel : Snake

Snake est un jeu différent de Pong sur le point qui compte pour un programmeur : son monde est une **grille**, son objet principal est une **liste qui grandit et rétrécit par les deux bouts**, et il pose la question de ce que fait un jeu quand il est terminé. Ce chapitre le construit en quatre étapes, chacune un programme complet et compilable, et explique le *pourquoi* des choix qui en font du C tout simple : un **tampon circulaire** pour le serpent et une **grille d'occupation** à côté, de sorte qu'un pas coûte autant pour un serpent de trois cases que de trois cents ; une **file de deux virages**, pour qu'une paire d'appuis rapides ne soit ni perdue ni mortelle ; une **minuterie de pas** qui fait avancer le serpent plus lentement que la trame ; une **machine à états** avec une phase d'agonie ; et, pour finir, ce que Pong n'avait pas : une **table des meilleurs scores conservée sur la carte mémoire**, avec une signature, une version et une somme de contrôle, qui survit d'un démarrage de la console au suivant.

Ce n'est pas un portage des versions en [assembleur](../v32as/12-tutorial-snake.fr.md), en [Lua](../v32lua/11-tutorial-snake.fr.md) ou en [C++](../v32cxx/14-tutorial-snake.fr.md). C'est le Snake que suggère le C tout simple : des structs, des tableaux fixes, des fonctions qui opèrent sur eux, des tables, et un `switch`.

Il vous faut au moins le [chapitre 6](06-game-loop-and-timing.fr.md), et une compilation qui fonctionne ([chapitre 4](04-the-build-pipeline.fr.md)). Les éléments sont utilisés comme le [chapitre 10](10-tutorial-pong.fr.md) les a utilisés et ne sont pas réexpliqués : les régions et le dessin du [chapitre 7](07-graphics.fr.md), le `Pad` du [chapitre 8](08-input.fr.md), le gestionnaire de sons du [chapitre 9](09-sound.fr.md). Le jeu terminé est [`examples/snake/snake.c`](examples/snake/snake.c), avec son code de carte mémoire dans [`scores.h`](examples/snake/scores.h) ; les étapes sont [`snake1.c`](examples/snake/snake1.c), [`snake2.c`](examples/snake/snake2.c) et [`snake3.c`](examples/snake/snake3.c), et chaque listing ci-dessous est extrait de ces fichiers.

## Sommaire

- [Comment lire ce chapitre](#comment-lire-ce-chapitre)
- [La conception](#la-conception)
  - [Un monde de cases](#un-monde-de-cases)
  - [Un serpent est une file : le tampon circulaire](#un-serpent-est-une-file--le-tampon-circulaire)
  - [Une grille d'occupation à côté](#une-grille-doccupation-à-côté)
- [Étape 1 : se déplacer et se diriger](#étape-1--se-déplacer-et-se-diriger)
  - [Les ressources](#les-ressources)
  - [Les directions sont des nombres avec lesquels on calcule](#les-directions-sont-des-nombres-avec-lesquels-on-calcule)
  - [L'anneau dans le code](#lanneau-dans-le-code)
  - [Se diriger avec une file de deux virages](#se-diriger-avec-une-file-de-deux-virages)
  - [La minuterie de pas](#la-minuterie-de-pas)
  - [Le dessiner](#le-dessiner)
- [Étape 2 : nourriture, croissance, score et vitesse](#étape-2--nourriture-croissance-score-et-vitesse)
  - [Entrer en collision avec soi-même](#entrer-en-collision-avec-soi-même)
  - [Où va la nourriture](#où-va-la-nourriture)
  - [Croissance, score et vitesse](#croissance-score-et-vitesse)
- [Étape 3 : le jeu entier, une machine à états et un ordinateur contre qui jouer](#étape-3--le-jeu-entier-une-machine-à-états-et-un-ordinateur-contre-qui-jouer)
  - [La struct Game](#la-struct-game)
  - [Une machine à états avec une phase d'agonie](#une-machine-à-états-avec-une-phase-dagonie)
  - [Les règles du serpent, en un seul endroit](#les-règles-du-serpent-en-un-seul-endroit)
  - [Un ordinateur contre qui jouer](#un-ordinateur-contre-qui-jouer)
  - [Dessiner à partir de l'état](#dessiner-à-partir-de-létat)
  - [Le son](#le-son)
- [Étape 4 : la carte mémoire](#étape-4--la-carte-mémoire)
  - [Ce qu'est une carte mémoire](#ce-quest-une-carte-mémoire)
  - [Des mots, pas des octets](#des-mots-pas-des-octets)
  - [La signature, et pourquoi un jeu en écrit une](#la-signature-et-pourquoi-un-jeu-en-écrit-une)
  - [Ce qui est sauvegardé](#ce-qui-est-sauvegardé)
  - [La somme de contrôle](#la-somme-de-contrôle)
  - [Le chargement : six cartes possibles](#le-chargement--six-cartes-possibles)
  - [La sauvegarde](#la-sauvegarde)
  - [La table en mémoire](#la-table-en-mémoire)
  - [La saisie du nom](#la-saisie-du-nom)
  - [Vérifier la carte : deux exécutions](#vérifier-la-carte--deux-exécutions)
  - [Le crochet de test](#le-crochet-de-test)
- [Est-ce qu'il joue vraiment ? Une exécution scriptée](#est-ce-quil-joue-vraiment--une-exécution-scriptée)
- [Ce que ça coûte](#ce-que-ça-coûte)
- [Compilez et lancez](#compilez-et-lancez)
- [Idées pour aller plus loin](#idées-pour-aller-plus-loin)

## Comment lire ce chapitre

Tout se trouve dans [`examples/snake/`](examples/snake/README.fr.md), et, comme pour Pong, le dossier est autonome : `pad.h` et `sfx.h` y ont été *copiés*, chacun avec un commentaire indiquant sa provenance.

| Fichier | Ce que c'est |
|---|---|
| `snake1.c` | étape 1 : la grille, le serpent en tampon circulaire, la direction avec une file de virages, une minuterie de pas |
| `snake2.c` | étape 2 : l'étape 1 plus la grille d'occupation, la nourriture, la croissance, le score et la vitesse |
| `snake3.c` | étape 3 : le jeu entier sous forme d'une struct `Game` avec états, son et joueur ordinateur ; sans carte mémoire |
| `snake.c` | étape 4, le jeu terminé : l'étape 3 plus la table des meilleurs scores, la saisie du nom et la carte mémoire |
| `scores.h` | la table et le code de la carte mémoire : signature, `SaveData`, somme de contrôle, `card_load`, `card_save` |
| `art.h` | l'indication de texture, la table des régions, `put()`, `put_rotated()`, `fill_rect()` et les utilitaires de texte |
| `pad.h`, `sfx.h`, `sounds.h` | l'instantané de manette (du [chapitre 8](08-input.fr.md)), le gestionnaire de sons (du [chapitre 9](09-sound.fr.md)) et les quatre indications de sons |
| `make_assets.py` | écrit `assets/snake.png` et les quatre fichiers WAV (versionnés avec lui) |
| `cardtool.py` | examine l'intérieur d'un fichier de carte mémoire, et fabrique les cartes difficiles auxquelles le jeu doit faire face |
| `*.script` | les scripts `v32shot` qui ont produit les captures d'écran et vérifié le jeu |

Les étapes sont cumulatives, et un listing est du code *nouveau ou modifié*. Compilez et lancez n'importe laquelle comme ceci :

```sh
$ cd examples/snake
$ v32cc snake2.c -o obj/snake2.asm --rom-xml obj/snake2.xml && ./Make.sh
$ ls bin
snake2.v32  snake2Opt.v32
```

`Make.sh` est réécrit pour chaque programme que vous compilez, donc compilez et lancez une étape à la fois (le [chapitre 10](10-tutorial-pong.fr.md#comment-lire-ce-chapitre) explique pourquoi). Deux `#define` du jeu terminé peuvent être modifiés sur la ligne de commande au lieu du source, ce dont le chapitre se sert : `-D WRAP_WALLS=1` (le plateau reboucle sur lui-même) et `-D DEMO_SAVES=1` (un crochet de test, [plus bas](#le-crochet-de-test)).

## La conception

| Chose | Nature | Ce qu'elle contient ou fait |
|---|---|---|
| `Cell` | struct | une position sur le plateau : colonne et ligne |
| `Snake` | struct | le **tampon circulaire** de cases, la **grille d'occupation**, la direction, la file de virages, la croissance due |
| `Game` | struct | tout le reste : l'état, le serpent, la nourriture, la manette, le score, la minuterie, la table des meilleurs scores |
| `snake_step`, `snake_turn`, `snake_can_enter` | fonctions sur `Snake` | les règles du mouvement ; elles ne dessinent jamais |
| `food_place`, `step_frames` | fonctions | où va la prochaine pomme, à quelle vitesse va le serpent |
| `game_update`, `game_draw` | fonctions sur `Game` | une trame de logique, une trame d'image, comme dans Pong |
| `change_state` | fonction | le seul endroit où l'on entre dans un état |
| `Card`, `card_load`, `card_save` | struct et fonctions dans `scores.h` | la table et sa vie sur la carte mémoire |
| `dir_dx`, `dir_dy`, `menu_labels`, `effects`, `region_table` | tables `const` | ce qui serait sinon une série d'instructions presque identiques |

### Un monde de cases

Le monde est une grille de cases, et le jeu vit en **coordonnées de cases** : le serpent, la nourriture et chaque collision sont des colonnes et des lignes. Les pixels n'apparaissent que dans le code de dessin, dans deux petites fonctions qui transforment une case en pixel situé en son milieu. C'est le premier choix, et il supprime toute une catégorie de problèmes : il n'y a pas de « la tête chevauche-t-elle la pomme de trois pixels », seulement « les deux cases sont-elles la même case ».

```c
#define CELL          20                    // une case fait 20 x 20 pixels
#define GRID_W        32                    // 32 cases en largeur : 640 pixels
#define GRID_H        17                    // 17 cases en hauteur : 340 pixels, sous une bande de 20 pixels pour le texte
#define BOARD_X       0                     // où commence la case (0, 0) à l'écran
#define BOARD_Y       20
#define MAX_LEN       ( GRID_W * GRID_H )   // la longueur maximale d'un serpent : il remplit le plateau
```

32 cases de 20 pixels font exactement les 640 pixels de largeur de l'écran ; 17 lignes font 340 de ses 360 pixels, et les 20 restants sont une ligne de texte, la bande au-dessus du plateau (`BOARD_Y`) où la police du BIOS affiche le score. (18 lignes utiliseraient tout l'écran et ne laisseraient aucune place à l'affichage tête haute. Les nombres sont tous des `#define`, donc un plateau différent est une modification à un seul endroit, et dans la taille des sprites.) `MAX_LEN` est le nombre de cases, et c'est **la longueur maximale qu'un serpent puisse atteindre** : 544. Ce nombre dimensionne les tableaux ci-dessous, et il signifie que rien dans ce jeu n'a jamais besoin de `malloc` ni ne peut manquer de place.

### Un serpent est une file : le tampon circulaire

Que *fait* le serpent, en tant que données ? À chaque pas, il **gagne une case à la tête** et, sauf s'il grandit, **en perd une à la queue**. C'est une file : les éléments entrent par un bout et sortent par l'autre. La structure C évidente est un tableau de cases avec la queue à l'indice 0 et la tête à `length - 1`, et le pas évident consiste à tout décaler d'un cran :

```c
// la manière évidente : chaque pas déplace chaque case
for( int i = 0; i < length - 1; i++ )
    cells[ i ] = cells[ i + 1 ];
cells[ length - 1 ] = next;
```

C'est une boucle de `length` copies à chaque pas. Cela fonctionne, et le coût croît avec le serpent : plus vous êtes long, plus le jeu travaille, sans raison, puisque *rien dans le corps du serpent n'a changé hormis ses deux bouts*. Un **tampon circulaire** rend le coût identique pour toute longueur. Les cases restent là où elles sont écrites, et **ce sont les indices qui bougent** :

```text
MAX_LEN = 8, length = 5, head = 1.   The snake's i-th cell, counted from the tail (i = 0 is the tail):
                                     index = ( head - length + 1 + i ) mod MAX_LEN

 index    0    1    2    3    4    5    6    7
        +----+----+----+----+----+----+----+----+
        | c3 | c4 |    |    |    | c0 | c1 | c2 |      c0 = tail, c4 = head
        +----+----+----+----+----+----+----+----+
              ^ head                ^ tail  ( 1 - 5 + 1 + 0 = -3, mod 8 = 5 )
```

Un pas se résume alors à deux affectations : `head` avance d'une place (en revenant du dernier indice à 0), et la nouvelle case y est écrite. La queue ne demande **aucun travail** : l'ancienne case de queue ne fait simplement plus partie des `length` cases qui se terminent à la tête. Un serpent qui grandit fait une chose de plus, `length++`, et la queue reste dans la fenêtre. Le tableau fait `MAX_LEN` cases fixes, la mémoire est allouée une fois (c'est un champ de la struct), et le `%` constitue tout l'« anneau ».

| | décaler un tableau | tampon circulaire |
|---|---|---|
| un pas coûte | `length` copies | une écriture, un incrément |
| croître | un élément de plus à la fin | `length++` |
| la case numéro i depuis la queue | `cells[ i ]` | `cells[ ( head - length + 1 + i ) % MAX_LEN ]` |
| la mémoire | `MAX_LEN` cases | `MAX_LEN` cases |

Le prix est l'avant-dernière ligne : trouver la i-ème case demande une expression au lieu d'un indice, c'est pourquoi elle est enveloppée dans une fonction (`snake_cell`) et pourquoi le code qui parcourt tout le serpent parcourt plutôt un indice (le code de dessin, [plus bas](#ce-que-ça-coûte)). `head` et `length` sont le seul état : l'indice de la queue est *déduit* (`head - length + 1`), car le stocker aussi ajouterait un troisième nombre qui pourrait contredire les deux autres.

(La même structure, une tête, une queue et un tableau qui reboucle, est la **FIFO** de tous les tampons série, tampons audio et files d'entrée que vous rencontrerez. La file de virages ci-dessous en est une minuscule.)

### Une grille d'occupation à côté

L'anneau est parfait pour *dessiner* le serpent (le parcourir de la queue à la tête) et mauvais pour une question que le jeu pose à chaque pas : **cette case fait-elle partie du serpent ?** Y répondre à partir de l'anneau oblige à parcourir jusqu'à 544 cases. La réponse est bon marché si l'on retourne la question : gardez un second tableau, indexé par *case* et non par ordre le long du serpent, qui dit pour chaque case si le serpent s'y trouve :

```c
int occupied[ GRID_H ][ GRID_W ];     // 1 là où se trouve une case du serpent
```

Déplacer le serpent fait alors deux choses de plus : `occupied[ head ] = 1` pour la case où il entre et `occupied[ tail ] = 0` pour celle qu'il quitte, et la question « la tête peut-elle aller là ? » se résume à **une lecture de tableau**, pour toute longueur. Les deux structures sont deux vues du même serpent et doivent être modifiées ensemble, c'est pourquoi elles vivent dans la même struct `Snake` et seules `snake_init` et `snake_step` les écrivent. La grille répond aussi à la question dont a besoin la nourriture, « quelles cases sont libres ? », [à l'étape 2](#où-va-la-nourriture).

(Un tableau 2D en C est un tableau de tableaux, `occupied[ y ][ x ]` avec la ligne d'abord ; en mémoire, ce sont 544 mots consécutifs, ligne après ligne, puisqu'un mot est aussi un `int` : [chapitre 5](05-c-on-vircon32.fr.md#structures-et-tableaux).)

## Étape 1 : se déplacer et se diriger

Le premier programme a un serpent et une croix directionnelle, et rien d'autre : pas de nourriture, pas de score, aucun moyen de mourir. Il met en place l'**anneau**, les **directions**, la **file de virages** et la **minuterie de pas**, et le bouton A fait grandir le serpent d'une case pour que vous puissiez voir l'anneau fonctionner avant qu'il y ait de la nourriture pour le faire grandir. Un mur fait simplement repartir le serpent.

### Les ressources

Le jeu a une seule texture, `assets/snake.png`, de 128 x 64 pixels, peinte par [`make_assets.py`](examples/snake/make_assets.py) et versionnée avec lui, comme au [chapitre 7](07-graphics.fr.md#les-indications-et-les-ressources-générées). Elle est presque entièrement **blanche**, donc la couleur de multiplication la colore : un sprite de tête, un sprite de corps et un sprite de queue font un serpent qui peut être de n'importe quelle couleur, et la couleur peut varier sur sa longueur. La pomme est l'exception : elle est dessinée dans ses propres couleurs et affichée avec une couleur de multiplication blanche, ce qui la laisse telle qu'elle a été peinte.

| Quoi | Où dans la texture | Taille |
|---|---|---|
| tête, tournée vers la droite, avec des yeux sombres | (0, 0) | 20 x 20 |
| segment de corps, un carré arrondi | (24, 0) | 20 x 20 |
| queue : large à gauche, une pointe à droite | (48, 0) | 20 x 20 |
| nourriture : une pomme rouge avec une feuille | (72, 0) | 20 x 20 |
| un pixel blanc, étiré en rectangles | (96, 0) | 1 x 1 |
| la tête d'un serpent mort, avec des yeux en croix | (0, 24) | 20 x 20 |

Chaque sprite fait **une case de la grille** et a son **point d'ancrage au milieu**, ce qui donne les deux règles de dessin du jeu : un sprite est placé au pixel situé au *centre* de sa case, et un sprite est *tourné* autour de ce même point. La tête et la queue sont dessinées une fois, tournées vers la droite, puis pivotées : il n'y a pas de sprite de tête vers le haut, vers le bas ou vers la gauche, ni de table pour choisir entre eux. La table des régions est celle de l'`art.h` de Pong, avec ces lignes :

```c
// chaque sprite est une case de grille de 20 x 20 avec son ancrage au milieu, donc un sprite se place par le
// centre de sa case et pivote autour de ce centre
const RegionDef region_table[ REGION_COUNT ] =
{
    [ R_HEAD  ] = {  0,  0, 19, 19,  10, 10 },      // tournée vers la droite : angle 0
    [ R_BODY  ] = { 24,  0, 43, 19,  34, 10 },
    [ R_TAIL  ] = { 48,  0, 67, 19,  58, 10 },      // sa pointe est à droite : l'angle 0 oriente la pointe vers la droite
    [ R_FOOD  ] = { 72,  0, 91, 19,  82, 10 },
    [ R_PIXEL ] = { 96,  0, 96,  0,  96,  0 },      // un pixel blanc, à étirer en rectangles
    [ R_DEAD  ] = {  0, 24, 19, 43,  10, 34 },      // la tête d'un serpent mort
};
```

et l'utilitaire de dessin qui ajoute la rotation au `put()` de Pong :

```c
// la même chose, tournée de `angle` radians (sens horaire) autour du point d'ancrage
void put_rotated( int region, int x, int y, float angle, int color )
{
    select_texture( TEX_SNAKE );
    select_region( region );
    set_multiply_color( color );
    set_drawing_angle( angle );
    draw_region_rotated_at( x, y );
    set_drawing_angle( 0 );
}
```

`set_drawing_angle` reste en vigueur jusqu'à ce qu'on le change, donc l'utilitaire le remet à 0 : un `draw_region_at` ultérieur ignore de toute façon l'angle ([chapitre 7](07-graphics.fr.md#zoom-rotation-et-retournement)), mais un dessin *pivoté* ultérieur effectué par un autre code ne l'ignorerait pas. L'angle est en radians et croît dans le sens horaire, donc les quatre directions sont 0, 90, 180 et 270 degrés, ce qui mène au choix suivant.

### Les directions sont des nombres avec lesquels on calcule

```c
// les quatre directions, dans le sens horaire à partir de « droite », de sorte que +1 tourne à droite, +2 fait demi-tour et l'angle vaut dir * 90 degrés
enum Dir { DIR_RIGHT, DIR_DOWN, DIR_LEFT, DIR_UP };

const int dir_dx[ 4 ] = { 1, 0, -1, 0 };
const int dir_dy[ 4 ] = { 0, 1, 0, -1 };
```

Les quatre directions sont numérotées **dans le sens horaire à partir de « droite »**, et la numérotation est choisie pour que l'arithmétique ait un sens :

| Expression | Signification | Sert à |
|---|---|---|
| `dir + 1` (mod 4) | tourner à droite | le joueur ordinateur ([étape 3](#un-ordinateur-contre-qui-jouer)) |
| `dir + 2` (mod 4) | faire demi-tour : la direction **opposée** | rejeter un demi-tour |
| `dir + 3` (mod 4) | tourner à gauche | le joueur ordinateur |
| `dir * pi / 2` | l'angle, dans le sens horaire, en radians | dessiner la tête |
| `dir_dx[ dir ]`, `dir_dy[ dir ]` | le pas en cases | se déplacer |

Deux petites tables `const` contiennent les pas : `dir_dx` vaut `{ 1, 0, -1, 0 }` et `dir_dy` vaut `{ 0, 1, 0, -1 }`, donc « droite » est (+1, 0), « bas » est (0, +1) (y croît vers le bas) et ainsi de suite. Elles sont en ROM ([chapitre 5](05-c-on-vircon32.fr.md#const-la-rom-et-lemplacement-des-données)) ; l'alternative, un `switch` dans le code de déplacement qui dit `case DIR_RIGHT: x++; break;` quatre fois, est la série d'instructions presque identiques qu'une table remplace.

### L'anneau dans le code

```c
// une position sur le plateau, en cases
typedef struct
{
    int x, y;
} Cell;
```

```c
// le serpent : un tampon circulaire de cases, la direction qu'il suit, les virages en attente, et la croissance due
typedef struct
{
    Cell cells[ MAX_LEN ];      // l'anneau : les cases vivent ici, et seuls les indices bougent
    int  head;                  // indice de la tête dans `cells`
    int  length;                // combien de cases de l'anneau forment le serpent : la tête et les length - 1 avant elle
    int  dir;                   // la direction du dernier pas
    int  queue[ QUEUE_LEN ];    // virages qui attendent les prochains pas, le plus ancien d'abord
    int  queued;                // combien sont en attente
    int  grow;                  // cases que le serpent doit encore gagner : il ne perd pas sa queue lors d'un pas
} Snake;
```

`Snake` contient l'anneau (`cells`, `head`, `length`), la direction du dernier pas, une file de virages en attente et le compteur `grow` : la **croissance due**. Un serpent qui mange ne grandit pas d'une case d'un coup ; on lui *dit* de grandir, et la croissance est versée à raison d'une case par pas, dans les pas qui suivent (le code du pas suivant montre comment). Les deux utilitaires qui lisent l'anneau :

```c
// l'indice dans l'anneau de la i-ème case du serpent, comptée depuis la queue : 0 est la queue, length - 1 la tête
int snake_index( const Snake* s, int i )
{
    return ( s->head - s->length + 1 + i + MAX_LEN ) % MAX_LEN;
}
```

```c
// la i-ème case du serpent, comptée depuis la queue
Cell snake_cell( const Snake* s, int i )
{
    return s->cells[ snake_index( s, i ) ];
}
```

`snake_index` est la formule du schéma. Le `+ MAX_LEN` à l'intérieur n'est pas décoratif : le `%` du C appliqué à un nombre négatif est négatif, et `head - length + 1 + i` est négatif chaque fois que la queue a fait le tour de la fin du tableau. Ajouter d'abord `MAX_LEN` garde la somme positive.

```c
// place un serpent de trois cases au milieu du plateau, se dirigeant vers la droite
void snake_init( Snake* s )
{
    s->length = 3;
    s->head = 2;
    for( int i = 0; i < 3; i++ )
    {
        s->cells[ i ].x = GRID_W / 2 - 2 + i;
        s->cells[ i ].y = GRID_H / 2;
    }
    s->dir = DIR_RIGHT;
    s->queued = 0;
    s->grow = 0;
}
```

et le pas, le cœur du jeu :

```c
// déplace le serpent d'une case. Renvoie 0 s'il a heurté le mur (et alors il ne bouge pas).
int snake_step( Snake* s )
{
    // le plus ancien virage en attente devient la direction
    if( s->queued > 0 )
    {
        s->dir = s->queue[ 0 ];
        s->queue[ 0 ] = s->queue[ 1 ];
        s->queued--;
    }

    Cell next = cell_ahead( s->cells[ s->head ], s->dir );
    if( !cell_inside( next ) )
        return 0;

    // la tête avance d'une place dans l'anneau ; la queue ne demande aucun travail : la case qu'elle quitte
    // ne fait simplement plus partie des `length` cases qui se terminent à la tête
    s->head = ( s->head + 1 ) % MAX_LEN;
    s->cells[ s->head ] = next;

    if( s->grow > 0 )
    {
        s->grow--;
        s->length++;                                // ... sauf si le serpent grandit : il la garde alors
    }
    return 1;
}
```

Lisez-la dans l'ordre. Le **plus ancien virage en attente devient la direction** (la file est détaillée plus loin). La case devant est calculée par `cell_ahead`, et `cell_inside` est un test à quatre comparaisons : un mur n'est que le bord de la grille, et `-1` ou `GRID_W` est à l'extérieur. Le pas renvoie 0 et *ne bouge pas* s'il heurtait le mur. Viennent ensuite les deux lignes de l'anneau : `head` avance d'une place, en rebouclant avec `%`, et la nouvelle case y est écrite. Enfin la croissance : un serpent avec `grow > 0` **garde sa queue** à ce pas, en allongeant la fenêtre d'une case (`length++`), et rembourse une unité de sa dette. Un serpent sans croissance due garde simplement `length`, et la fenêtre glisse d'un cran : la queue a bougé sans que rien ne soit copié.

La règle des murs tient en un `#define` :

```c
// la case située à un pas de `from` dans une direction, rebouclée sur le plateau si le jeu reboucle
Cell cell_ahead( Cell from, int dir )
{
    Cell c = { from.x + dir_dx[ dir ], from.y + dir_dy[ dir ] };
#if WRAP_WALLS
    c.x = ( c.x + GRID_W ) % GRID_W;
    c.y = ( c.y + GRID_H ) % GRID_H;
#endif
    return c;
}
```

Avec `WRAP_WALLS` à 1, la case devant la dernière colonne est la première, `cell_inside` est toujours vrai, et le serpent ne peut mourir que sur lui-même. À 0, un mur tue. Le choix est fait par le préprocesseur, pas par un `if` à l'exécution : les deux versions sont la même fonction compacte, et rien de l'autre n'est compilé. (`-D WRAP_WALLS=1` sur la ligne de commande de `v32cc` le règle sans modifier le fichier.)

### Se diriger avec une file de deux virages

Un pas se produit toutes les quelques trames, mais le pouce du joueur agit à chaque trame. La première chose qu'un programme de Snake doit trancher, c'est ce qu'est un virage *pendant l'intervalle entre deux pas*, et les réponses évidentes sont toutes fausses, d'une manière qu'on remarque dès la première minute de jeu :

| Conception | Ce qui ne va pas |
|---|---|
| **Fixer la direction à l'appui**, refuser un demi-tour par rapport à la direction courante | En allant à droite, appuyez sur UP puis LEFT dans le même pas : UP passe, puis LEFT n'est pas un demi-tour *par rapport à UP*. La direction est maintenant à gauche, mais le serpent s'est déplacé en dernier vers la droite : le pas suivant met la tête sur son propre cou. Une paire d'appuis parfaitement ordinaire vous tue. |
| **Un seul virage en attente**, le dernier appui l'emporte | Les deux mêmes appuis : UP est écrasé par LEFT, qui est alors rejeté comme demi-tour. Le demi-tour en U qu'a fait le joueur est perdu sans bruit, et le serpent continue tout droit. |
| **Mettre les virages en file**, comparer chacun avec celui *qui le précède dans la file* | UP est mis en file (ce n'est pas l'opposé de droite) ; LEFT est comparé à UP, pas à la direction du serpent, donc il est accepté aussi.  |

La troisième est ce que fait le jeu. (Dans la séquence ci-dessous, UP est l'*opposé de la direction du serpent*, et il est accepté malgré tout : au moment où il sera exécuté, le serpent ira vers la gauche.) C'est peu de chose :

```c
// demande un virage. Il est comparé à la direction qu'aura le serpent quand il y arrivera, c'est-à-dire le
// dernier virage en file s'il y en a un : ainsi deux appuis rapides font deux virages, et « gauche » puis « droite »
// en allant à droite ne peuvent pas retourner le serpent sur lui-même.
void snake_turn( Snake* s, int dir )
{
    int last = s->queued > 0 ? s->queue[ s->queued - 1 ] : s->dir;

    if( dir == last || dir == dir_opposite( last ) )
        return;                                     // pas de changement, ou un demi-tour : les deux sont ignorés

    if( s->queued < QUEUE_LEN )
        s->queue[ s->queued++ ] = dir;
}
```

La direction à laquelle un nouveau virage doit être comparé est **la direction qu'aura le serpent quand il y arrivera** : le dernier virage en file s'il y en a un, sinon la direction courante. Un virage égal à celle-ci est *sans changement* (un second appui sur le même bouton) et un virage opposé est un *demi-tour* ; les deux sont abandonnés. La file a une longueur de deux : `QUEUE_LEN` vaut 2.

Pourquoi deux, et pas un ou cinq ? Un, c'est la conception « le dernier appui l'emporte » : elle perd les paires rapides. Deux couvre ce que fait une main : un demi-tour en U, c'est deux appuis, et rien dans Snake n'en demande trois dans un même pas, qui, à la vitesse la plus élevée de ce jeu, dure cinq trames, soit un douzième de seconde. Une file *plus longue* est pire qu'une courte, dans l'autre sens : elle fait **traîner** le serpent derrière le pouce. Tapez cinq virages dans la panique, et le serpent continue de les exécuter pendant une seconde après que vous avez lâché. La file existe pour retenir un très bref instant d'entrée, pas pour la mettre en tampon.

```mermaid
sequenceDiagram
    participant P as joueur
    participant Q as file (2)
    participant S as serpent
    Note over S: va vers DOWN, un pas toutes les 10 trames
    P->>Q: trame 330 : LEFT
    Note over Q: pas l'opposé de DOWN : en file [LEFT]
    P->>Q: trame 331 : UP
    Note over Q: comparé à LEFT, pas à DOWN : en file [LEFT, UP]
    S->>Q: pas suivant : prendre LEFT
    S->>Q: le pas d'après : prendre UP
    Note over S: est allé à gauche, puis en haut
    P->>Q: trame 360 : DOWN
    Note over Q: le serpent va vers UP : DOWN est un demi-tour, refusé
```

### La minuterie de pas

```c
    if( --timer <= 0 )
    {
        timer = STEP_FRAMES;
        if( !snake_step( &snake ) )
            snake_init( &snake );                   // dans le mur : on recommence
    }
```

`update()` s'exécute à chaque trame, lit la manette, met les virages en file et décompte une minuterie ; le serpent fait un pas quand elle atteint 0. **La fréquence de trames et la vitesse du jeu sont deux nombres distincts.** La fréquence de trames est de 60 et il ne vous appartient pas de la changer ; la vitesse du serpent est « une case toutes les `timer` trames », et 10 trames font six cases par seconde. La minuterie est une *variable* décomptée (pas une différence du compteur de trames), donc une pause, qui cesse simplement d'appeler ce code, l'arrête aussi ([chapitre 6](06-game-loop-and-timing.fr.md#des-trames-pas-des-secondes)). Deux autres conséquences : l'entrée est lue à chaque trame, à 60 Hz, c'est pourquoi `snake_turn` met en file et ne déplace pas ; et **la vitesse est un nombre entier de trames**, donc le jeu ne peut devenir plus rapide ou plus lent que d'un nombre entier de trames par pas, à partir du pas suivant : la table des vitesses de l'[étape 2](#croissance-score-et-vitesse) est une table de trames.

### Le dessiner

```c
// le serpent, de la queue à la tête, chaque case un peu plus claire que la précédente
void draw_snake( const Snake* s )
{
    for( int i = 0; i < s->length; i++ )
    {
        Cell c = snake_cell( s, i );
        int  color = color_mix( COLOR_TAIL, COLOR_HEAD, (float)i / s->length );
        int  x = cell_center_x( c );
        int  y = cell_center_y( c );

        if( i == s->length - 1 )
            put_rotated( R_HEAD, x, y, s->dir * HALF_PI, COLOR_HEAD );
        else if( i == 0 )
            put_rotated( R_TAIL, x, y, cell_angle( snake_cell( s, 1 ), c ), color );
        else
            put( R_BODY, x, y, color );
    }
}
```

Le serpent est dessiné de la queue à la tête : la *i*-ème case est demandée par son numéro, sa couleur est un `color_mix` entre la couleur de la queue et celle de la tête selon *i* / longueur (le corps se dégrade ainsi sur sa longueur sans sprite supplémentaire), la tête est le sprite de tête tourné de `dir * HALF_PI`, et la queue est tournée pour pointer **à l'opposé de la case qui la précède** (`cell_angle` est l'`atan2` de la différence des colonnes et des lignes des deux cases, et il tient compte du rebouclage). Le plateau est un rectangle de bordure et un rectangle sombre, tous deux la région d'un pixel étirée ([chapitre 7](07-graphics.fr.md#les-rectangles)).

![L'étape 1 sur trois trames : en descente ; le virage LEFT effectué, avec le UP en attente dans la file ; le UP effectué, avec le DOWN pressé à la trame 360 refusé](images/ch11-step1.png)

[`snake1.script`](examples/snake/snake1.script) lui fournit les appuis de manette : six appuis sur A font grandir le serpent jusqu'à neuf cases, DOWN le fait tourner, puis **LEFT à la trame 330 et UP à la trame 331** arrivent dans le même pas et sont tous deux exécutés, dans l'ordre. La dernière ligne, DOWN à la trame 360, demande un demi-tour au serpent qui monte et est ignorée : la capture à la trame 420 (non montrée) montre la même colonne, une case plus haut.

```sh
$ v32shot $V32_BIOS bin/snake1.v32 snake1.script obj/s1 322 346 372
frame 322 -> obj/s1322.ppm
frame 346 -> obj/s1346.ppm
frame 372 -> obj/s1372.ppm
```

## Étape 2 : nourriture, croissance, score et vitesse

L'étape 2 transforme le jouet en un jeu que l'on peut perdre. Elle ajoute la **grille d'occupation**, pour que le serpent puisse se heurter lui-même ; la **nourriture**, placée sur une case libre ; la **croissance**, versée au fil des pas qui suivent une pomme ; le **score** et une **vitesse** qui augmente avec lui. Un mur ou le propre corps du serpent ne fait encore que relancer la partie ; les états arrivent à l'étape 3.

### Entrer en collision avec soi-même

La `Snake` gagne la grille et `snake_step` le test qui l'utilise. Le pas indique désormais *comment* il s'est passé, sous la forme d'une petite enum, pour que l'appelant puisse distinguer un mur d'une morsure :

```c
// ce qu'a donné un pas du serpent
enum StepResult { STEP_MOVED, STEP_WALL, STEP_SELF };
```

```c
// déplace le serpent d'une case et dit comment cela s'est passé. Un mur ou son propre corps l'arrête sur place.
enum StepResult snake_step( Snake* s )
{
    // le plus ancien virage en attente devient la direction
    if( s->queued > 0 )
    {
        s->dir = s->queue[ 0 ];
        s->queue[ 0 ] = s->queue[ 1 ];
        s->queued--;
    }

    Cell next = cell_ahead( s->cells[ s->head ], s->dir );
    if( !cell_inside( next ) )
        return STEP_WALL;

    // le corps fait obstacle, sauf si la case est celle de la queue et que la queue est sur le point d'en sortir
    Cell tail = snake_cell( s, 0 );
    int  tail_leaves = s->grow == 0;
    int  is_tail = next.x == tail.x && next.y == tail.y;

    if( s->occupied[ next.y ][ next.x ] && !( tail_leaves && is_tail ) )
        return STEP_SELF;

    // la queue quitte sa case maintenant, sauf si le serpent grandit : dans l'anneau cela ne coûte rien,
    // dans la grille la case est effacée. Ceci vient en premier : si la tête s'apprête à entrer dans cette même
    // case, l'effacer après coup effacerait la tête.
    if( tail_leaves )
        s->occupied[ tail.y ][ tail.x ] = 0;
    else
    {
        s->grow--;
        s->length++;
    }

    // la tête avance d'une place dans l'anneau, et entre dans sa nouvelle case dans la grille
    s->head = ( s->head + 1 ) % MAX_LEN;
    s->cells[ s->head ] = next;
    s->occupied[ next.y ][ next.x ] = 1;
    return STEP_MOVED;
}
```

La nouvelle case est testée deux fois : contre les murs, comme avant, et contre la grille. Il y a une subtilité, et c'est le genre de détail qui distingue un Snake qui sonne juste d'un Snake qui vous tue injustement. **La tête peut entrer dans la case que la queue est en train de quitter.** Un serpent qui poursuit sa propre queue autour d'un pâté de cases, c'est du Snake légal, et la tête et la queue sont alors en permanence dans des cases voisines :

```text
        before                          after one step
     +-------+-------+              +-------+-------+
     | tail  |   2   |              | head  | tail  |
     +-------+-------+     --->     +-------+-------+
     | head  |   3   |              |   4   |   3   |
     +-------+-------+              +-------+-------+
   the head's next cell is the       the head entered the cell the tail
   tail's, which `occupied` says     had just left; the old tail's cell
   is taken                          is free for exactly this step
```

Si le test était simplement `occupied[ next ]`, ce mouvement serait refusé, et le joueur mourrait à un endroit où, selon les règles du jeu, il y avait de la place. La case est donc bloquée **sauf si c'est la case de la queue et que la queue est vraiment sur le point de la quitter** : `tail_leaves` vaut `grow == 0`. Un serpent qui grandit garde sa queue, et la même case *est* alors bloquée.

Le code maintient ensuite la grille en accord avec l'anneau, et l'**ordre** compte : la case de la queue est effacée *d'abord*, et la nouvelle case de la tête est marquée *ensuite*. Quand la tête entre dans la case que la queue vient de quitter, ce sont la même case, et l'effacer après l'avoir marquée effacerait la tête de la grille : le serpent pourrait alors traverser plus tard la case de sa propre tête. C'est un bogue qui survit à beaucoup de tests de jeu, car seul un serpent qui poursuit sa propre queue l'atteint : le genre de bogue qu'une courte session de test manque.

### Où va la nourriture

La pomme va sur une **case libre**, et la grille d'occupation sait lesquelles le sont. Il y a deux façons d'en choisir une, et le choix est de ceux qui comptent pour un programme qui doit terminer sa trame :

**Réessayer.** Choisir une case au hasard ; si elle est occupée, recommencer.

```c
do { x = rand() % GRID_W;  y = rand() % GRID_H; }
while( occupied[ y ][ x ] );
```

Cela tient en trois lignes et c'est uniforme. Son coût est *aléatoire* : avec *libres* cases sur 544, le nombre d'essais attendu est 544 / *libres*, ce qui n'est rien pour un serpent court et un désastre pour un long :

| longueur du serpent | cases libres | essais attendus |
|---|---|---|
| 3 | 541 | 1,01 |
| 100 | 444 | 1,2 |
| 300 | 244 | 2,2 |
| 500 | 44 | 12 |
| 540 | 4 | 136 |
| 543 | 1 | 544 |
| 544 | 0 | **ne se termine jamais** |

La moyenne ne reste petite que tant qu'il y a de la place, et la dernière ligne est une boucle infinie dans un programme qui doit atteindre `end_frame` soixante fois par seconde : le jeu se figerait au moment précis où le joueur remplit le plateau, c'est-à-dire le moment où il a gagné.

**Compter, puis choisir.** Le nombre de cases libres est connu sans regarder : `GRID_W * GRID_H - length`. Choisissez `n` entre 0 et ce nombre moins un, et parcourez la grille jusqu'à la *n*-ième case libre :

```c
// place la nourriture sur une case libre, choisie uniformément : compter les cases libres, tirer la n-ième
// au hasard, et parcourir le plateau pour la trouver. Renvoie 0 s'il n'y a aucune case libre : le serpent remplit le plateau.
int food_place( const Snake* s, Cell* food )
{
    int free_cells = GRID_W * GRID_H - s->length;
    if( free_cells <= 0 )
        return 0;

    int n = rand() % free_cells;
    for( int y = 0; y < GRID_H; y++ )
        for( int x = 0; x < GRID_W; x++ )
            if( !s->occupied[ y ][ x ] )
            {
                if( n == 0 )
                {
                    food->x = x;
                    food->y = y;
                    return 1;
                }
                n--;
            }
    return 0;                                       // jamais atteint : il y en avait free_cells
}
```

C'est une quantité de travail fixe : un passage sur au plus 544 cases, quel que soit le serpent. C'est aussi uniforme : chaque case libre est la *n*-ième pour exactement un `n`. Et **cela sait quand il n'y a plus de place** : sans case libre, la fonction renvoie 0, et l'appelant peut dire « vous avez rempli le plateau ». C'est pourquoi le jeu l'utilise. Le prix est faible et mesurable : la trame où une pomme est mangée coûte environ 13 000 cycles de plus que ses voisines ([plus bas](#ce-que-ça-coûte)), une fois par pomme, soit un vingtième de trame.

(Une troisième façon tient un tableau des cases libres, en retirant celle où entre le serpent et en ajoutant celle qu'il quitte, en O(1) chacune : aucun parcours du tout. C'est la bonne réponse si le plateau était assez grand pour que le parcours compte ; voir les idées à la fin.)

### Croissance, score et vitesse

Une pomme ne rallonge pas le serpent d'un coup. Elle ajoute `GROW_PER_FOOD` à la dette `grow` du serpent, et chaque pas suivant, qui aurait abandonné la queue, la garde à la place et retire un de la dette : un serpent qui mange grandit de trois cases au fil des trois pas suivants, en douceur, sans cas particulier nulle part ailleurs. (`grow` peut s'additionner : manger à nouveau alors que deux cases sont encore dues la porte à cinq.)

Le serpent accélère aussi à mesure qu'il mange, en trames entières par pas :

```c
// la vitesse du serpent après `eaten` pommes : trames par pas
int step_frames( int eaten )
{
    int frames = STEP_START - eaten / FOODS_PER_LEVEL;
    return frames < STEP_MIN ? STEP_MIN : frames;
}
```

| pommes mangées | 0-1 | 2-3 | 4-5 | 6-7 | 8-9 | 10-11 | 12-13 | 14 ou plus |
|---|---|---|---|---|---|---|---|---|
| trames par pas | 12 | 11 | 10 | 9 | 8 | 7 | 6 | 5 |
| pas par seconde | 5,0 | 5,5 | 6,0 | 6,7 | 7,5 | 8,6 | 10 | 12 |
| niveau affiché | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 et plus |

C'est une formule et non une table parce que sa forme est « une trame plus rapide toutes les deux pommes, jusqu'à un plancher », et les deux nombres (`FOODS_PER_LEVEL`, `STEP_MIN`) sont nommés. Le plancher a une raison du même ordre que le plafond de la balle de Pong : à 5 trames par pas, le serpent traverse le plateau de 32 cases en moins de trois secondes et un pouce doit tourner à temps, alors qu'un pas ne dure que 83 millisecondes. Une trame est aussi le changement le plus fin que la minuterie puisse offrir : la vitesse *est* l'entier `timer`.

Le score est `FOOD_POINTS` (10) plus le niveau auquel la pomme amène le serpent, de sorte qu'une pomme vaut plus à mesure que le jeu accélère. La mise à jour de l'étape 2 (dans `snake2.c`) assemble le tout : mettre les virages en file à chaque trame ; quand la minuterie expire, la recharger depuis `step_frames( foods )` et faire un pas ; sur `STEP_WALL` ou `STEP_SELF`, appeler `new_game()` ; sinon, si la tête est sur la pomme, ajouter `GROW_PER_FOOD` à `grow`, compter la pomme, augmenter le score et placer la pomme suivante (et s'il n'y a pas de place pour elle, le plateau est plein : recommencer). L'étape 3 a la même logique dans un meilleur foyer, `update_play`, [plus bas](#une-machine-à-états-avec-une-phase-dagonie).
![Étape 2 : la tête vient de manger la pomme dans le coin supérieur gauche : le score est de 10 et la pomme suivante est apparue ; les trois cases dont le serpent va grandir sont encore à venir](images/ch11-step2.png)

[`snake2.script`](examples/snake/snake2.script) montre le résultat. Le générateur n'est pas initialisé à cette étape, donc la première pomme est toujours au même endroit (en haut à gauche, la deuxième case libre dans l'ordre de lecture), le script dirige le serpent jusqu'à elle, et la capture est prise juste après qu'elle a été mangée. L'affichage tête haute utilise de nouveau la police du BIOS : `hud_number` joint un libellé et un nombre avec `strcpy`, `itoa` et `strcat`, comme le faisait le `hud.h` des chapitres 6 et 8.

## Étape 3 : le jeu entier, une machine à états et un ordinateur contre qui jouer

L'étape 3 est le vrai jeu moins la carte : un écran titre, le jeu, la pause, une phase d'agonie, une fin de partie, le son, et un joueur ordinateur. C'est aussi là que la conception passe, comme pour Pong, de « quelques globales » à **une seule struct `Game`** donnée à chaque fonction.

### La struct Game

```c
// le jeu entier
typedef struct
{
    enum State  state;
    enum Ending ending;         // ce qui a mis fin à la partie
    Snake       snake;
    Cell        food;
    Pad         pad;            // la manette, lue une fois par trame
    int         score;
    int         foods;          // pommes mangées dans cette partie
    int         timer;          // trames jusqu'au prochain pas ; dans `dying`, trames restantes du clignotement
    int         menu;           // le choix de l'écran titre : 0 est PLAY, 1 est DEMO
    int         bot;            // 1 tant que l'ordinateur dirige
} Game;
```

(L'[étape 4](#étape-4--la-carte-mémoire) ajoute cinq champs de plus, pour les meilleurs scores.) La `Snake` est un champ, avec son anneau et sa grille, et il en va de même pour tout ce dont la trame a besoin : le `Pad`, la pomme, le score, la minuterie. `timer` a deux rôles, un par état : dans `play`, il compte les trames jusqu'au prochain pas, et dans `dying`, il compte le clignotement. Un champ qui signifie des choses différentes selon les états n'est sûr que parce qu'**on entre dans un état par une seule fonction**, qui le fixe ; ici, c'est `change_state`.

`Game game;` est une globale, et chaque fonction prend quand même un `Game*` (ou un `const Game*`, pour le dessin), pour les mêmes raisons que dans Pong : les fonctions se lisent comme si le jeu leur était passé, et le `const` de `game_draw` est l'aide du compilateur pour tenir la promesse que le dessin ne modifie rien.

### Une machine à états avec une phase d'agonie

```mermaid
stateDiagram-v2
    [*] --> TITLE
    TITLE --> PLAY: START ou A (PLAY ou DEMO)
    PLAY --> PAUSED: START
    PAUSED --> PLAY: START
    PLAY --> DYING: mur ou propre corps
    DYING --> GAME_OVER: le clignotement se termine (PLAY)
    DYING --> TITLE: le clignotement se termine (DEMO)
    PLAY --> GAME_OVER: le plateau est plein
    GAME_OVER --> TITLE: START ou A
```

La machine à enum et `switch` du [chapitre 6](06-game-loop-and-timing.fr.md#avec-un-enum-et-un-switch), avec ses deux habitudes : chaque changement passe par une seule fonction, et `game_update` est un `switch` avec une petite fonction par état.

```c
// tout changement d'état passe par ici, donc entrer dans un état n'a qu'un seul endroit où préparer les choses
void change_state( Game* g, enum State next )
{
    switch( next )
    {
        case STATE_TITLE:
            break;

        case STATE_PLAY:
            if( g->state != STATE_PAUSED )          // revenir d'une pause n'est pas une nouvelle partie
                game_reset( g );
            break;

        case STATE_PAUSED:
            break;

        case STATE_DYING:
            g->timer = DYING_FRAMES;
            sfx_play( FX_DIE );
            break;

        case STATE_GAME_OVER:
            break;
    }
    g->state = next;
}
```

Tout ce qui se produit **une fois, à l'entrée** est ici : une nouvelle partie quand le jeu commence (mais *pas* quand on entre dans le jeu depuis une pause : le `if` demande d'où l'on vient, ce qui est encore dans `g->state` puisque la ligne qui stocke le nouvel état vient en dernier), la minuterie du clignotement et le son de mort quand le serpent meurt. Dans Pong, le code d'entrée réinitialisait davantage ; ici la plupart des états n'ont besoin de rien, et le `switch` les liste quand même tous, ce qui rend un état *oublié* visible.

Une nouvelle partie est préparée par `game_reset`, qui est aussi l'endroit où le générateur est initialisé :

```c
// démarre une nouvelle partie : un serpent court, une première pomme, aucun score ; le générateur est initialisé
// avec la trame à laquelle le joueur a commencé, qui n'est jamais deux fois la même
void game_reset( Game* g )
{
    srand( get_frame_counter() + 1 );
    snake_init( &g->snake );
    food_place( &g->snake, &g->food );
    g->score = 0;
    g->foods = 0;
    g->ending = END_NONE;
    g->timer = step_frames( 0 );
}
```

La graine est le compteur de trames au moment où le jeu commence, qui dépend du moment où le joueur a pressé START : le timing humain est la part imprévisible ([chapitre 6](06-game-loop-and-timing.fr.md#les-nombres-aléatoires)). Ensuite le serpent, la première pomme et le score remis à zéro ; la pomme est placée *après* la graine, donc elle diffère à chaque partie.

```c
// une trame du jeu : lire la manette, puis faire ce que dit l'état courant (ne dessine rien)
void game_update( Game* g )
{
    pad_read( &g->pad, 0 );

    switch( g->state )
    {
        case STATE_TITLE:     update_title( g );     break;
        case STATE_PLAY:      update_play( g );      break;
        case STATE_PAUSED:    update_paused( g );    break;
        case STATE_DYING:     update_dying( g );     break;
        case STATE_GAME_OVER: update_game_over( g ); break;
    }
}
```

Les fonctions du titre, de la pause et de la fin de partie font quelques lignes. Celle du jeu est la plus intéressante :

```c
void update_play( Game* g )
{
    if( pad_pressed( &g->pad, PAD_START ) )
    {
        change_state( g, STATE_PAUSED );
        return;
    }

    if( !g->bot )
        read_steering( g );

    if( --g->timer > 0 )
        return;                                     // pas une trame de pas
    g->timer = step_frames( g->foods );

    if( g->bot )
        snake_turn( &g->snake, bot_choose( g ) );

    enum StepResult result = snake_step( &g->snake );
    if( result != STEP_MOVED )
    {
        g->ending = result == STEP_WALL ? END_WALL : END_SELF;
        change_state( g, STATE_DYING );
    }
    else if( cell_same( snake_head( &g->snake ), g->food ) )
        eat_food( g );
}
```

Lisez-la depuis le début : la **pause** est vérifiée d'abord ; la **direction** est lue à chaque trame (et seulement si un humain joue), parce que les virages sont mis en file à 60 Hz ; le décompte `--g->timer > 0` sort à chaque trame qui n'est pas une trame de pas ; puis vient le pas, dans cet ordre : le virage de l'ordinateur s'il joue, le **pas**, puis ce que le pas *signifie*. Un résultat autre que `STEP_MOVED` est une mort, et `ending` enregistre de quel type pour l'écran de fin de partie. Le repas est vérifié *après* un pas réussi, en comparant la tête avec la pomme ; `snake_head( &g->snake )` est le `cells[ head ]` de l'anneau.

```c
// le serpent a atteint la pomme : il grandit, le score monte, il y a une nouvelle pomme
void eat_food( Game* g )
{
    g->snake.grow += GROW_PER_FOOD;
    g->foods++;
    g->score += FOOD_POINTS + level_of( g->foods );
    sfx_play( FX_EAT );

    if( !food_place( &g->snake, &g->food ) )
    {
        g->ending = END_FULL;                       // aucune case libre pour une pomme : le plateau est plein
        change_state( g, STATE_GAME_OVER );
    }
}
```

`eat_food` fait les quatre choses que fait une pomme : la dette de croissance, le score, le son, et la pomme suivante ; et s'il n'y a pas de place pour elle, le plateau est plein et la partie est gagnée.

La mort occupe deux états parce que le joueur doit voir *ce qui s'est passé*. Quand le serpent meurt, il est **figé**, et pendant 75 trames il clignote entre le rouge et ses propres couleurs avec les yeux en croix, et le son de mort retentit : ce n'est que lorsque le clignotement se termine que le jeu passe à la suite.

![Le serpent après une morsure : figé, les yeux en croix, dans la moitié rouge de son clignotement](images/ch11-dying.png)

```c
void update_dying( Game* g )
{
    if( --g->timer <= 0 )
        end_of_game( g );
}
```

Une pause, c'est la même astuce que dans Pong, en moins cher : START pendant le jeu fait passer l'état à `paused`, et `update_play` n'est simplement plus appelée, donc la minuterie, le serpent et la pomme s'arrêtent sans rien à sauvegarder. `draw_overlay` assombrit l'image avec un rectangle étiré (un noir translucide, alpha 190) et écrit le titre par-dessus.

![En pause](images/ch11-paused.png)

### Les règles du serpent, en un seul endroit

L'étape 3 transforme le test de l'étape 2 en une fonction à part entière, parce que le joueur ordinateur a besoin de la réponse à la même question :

```c
// la tête peut-elle entrer dans cette case au prochain pas ? Pas à travers un mur, et pas dans le corps : sauf
// dans la propre case de la queue, quand la queue est sur le point de la quitter.
int snake_can_enter( const Snake* s, Cell c )
{
    if( !cell_inside( c ) )
        return 0;
    if( !s->occupied[ c.y ][ c.x ] )
        return 1;
    return s->grow == 0 && cell_same( c, snake_cell( s, 0 ) );
}
```

`snake_can_enter` répond à « la tête peut-elle aller dans cette case au prochain pas ? », grâce aux murs, à la grille et à l'unique exception de la queue. `snake_step` est celle de l'étape 2 avec cet appel à la place du test en ligne (et le même ordre, queue effacée d'abord et tête marquée ensuite) ; l'ordinateur la pose avant de choisir. Les règles sont écrites **une seule fois**, et le joueur comme l'ordinateur leur obéissent.

### Un ordinateur contre qui jouer

Snake n'a pas de second joueur, mais un **joueur ordinateur** mérite sa place : c'est la démo de l'écran titre, et c'est ce qui permet à ce chapitre de *vérifier* que le jeu se joue, sans aucun humain ([plus bas](#est-ce-quil-joue-vraiment--une-exécution-scriptée)). Il n'a pas besoin d'être malin, seulement d'obéir aux mêmes règles qu'un humain, et il le fait en utilisant les deux mêmes fonctions qu'atteint un humain : il demande un virage à `snake_turn`, et le jeu appelle `snake_step`.

```c
// les virages qu'envisage l'ordinateur, à ajouter à la direction : tout droit, un virage à droite, un virage à gauche
const int bot_turns[ 3 ] = { 0, 1, 3 };
```

```c
// le choix de direction de l'ordinateur : parmi aller tout droit et tourner d'un côté ou de l'autre, celles qui ne
// le tuent pas, et parmi elles celle qui finit le plus près de la nourriture (en cases, à vol d'oiseau, sans tenir compte du corps).
// Il ne regarde pas plus loin, donc il se piège tôt ou tard : ce que veulent justement la démo et les tests.
int bot_choose( const Game* g )
{
    const Snake* s = &g->snake;
    Cell head = snake_head( s );
    int  best = s->dir;
    int  best_distance = 100000;

    for( int i = 0; i < 3; i++ )
    {
        int  dir = ( s->dir + bot_turns[ i ] ) % 4;
        Cell c = cell_ahead( head, dir );

        if( !snake_can_enter( s, c ) )
            continue;

        int distance = abs( c.x - g->food.x ) + abs( c.y - g->food.y );
        if( distance < best_distance )          // `<`, pour qu'en cas d'égalité tout droit (essayé en premier) l'emporte
        {
            best_distance = distance;
            best = dir;
        }
    }
    return best;
}
```

À chaque pas, il examine les trois directions qu'il pourrait prendre (tout droit, un virage à droite, un virage à gauche : `dir + 0`, `+ 1`, `+ 3`, l'arithmétique de la [table des directions](#les-directions-sont-des-nombres-avec-lesquels-on-calcule)), écarte celles que `snake_can_enter` déclare mortelles, et parmi les autres prend celle qui finit **le plus près de la pomme**, en cases. Le `<` et l'ordre de la table tranchent les égalités en faveur de la ligne droite, ce qui donne un serpent moins nerveux. Il n'a ni mémoire ni anticipation, donc il se piège tôt ou tard dans un enroulement : c'est exactement ce qu'il faut pour une démo, qui doit se terminer, et pour un test, qui doit trouver une mort.

### Dessiner à partir de l'état

`game_draw` est une fonction du `Game` et de rien d'autre :

```c
// l'image du jeu (n'y modifie rien)
void game_draw( const Game* g )
{
    clear_screen( color_black );

    if( g->state == STATE_TITLE )
    {
        draw_title( g );
        return;
    }

    int dying = g->state == STATE_DYING;

    draw_board();
    put( R_FOOD, cell_center_x( g->food ), cell_center_y( g->food ), color_white );
    draw_snake( &g->snake, dying || g->state == STATE_GAME_OVER, dying && ( g->timer / 8 ) % 2 );
    draw_hud( g );

    if( g->state == STATE_PAUSED )
        draw_overlay( "PAUSED", "START TO CONTINUE" );
    else if( g->state == STATE_GAME_OVER )
    {
        draw_overlay( "GAME OVER", ending_text( g->ending ) );

        char line[ 32 ];
        char number[ 16 ];
        strcpy( line, "SCORE " );
        itoa( g->score, number, 10 );
        strcat( line, number );
        text_centered( 230, COLOR_TITLE, line );
        text_centered( 300, COLOR_DIM, "PRESS START" );
    }
}
```

Le titre et l'écran de saisie se dessinent à partir de rien, les autres états dessinent le plateau, la pomme, le serpent et l'affichage tête haute, puis un état ajoute sa superposition : la pause, la fin de partie. Un état qui clignote (le serpent agonisant) lit le nombre dans `timer` : `( g->timer / 8 ) % 2`, l'idiome du compte à rebours et du clignotement du [chapitre 6](06-game-loop-and-timing.fr.md#un-compte-à-rebours-et-du-texte-clignotant).

![L'écran titre du jeu terminé avec une carte neuve : le titre, le menu, la table par défaut et l'état de la carte](images/ch11-title.png)

Le texte utilise la police du BIOS via les utilitaires de `art.h` : `text_at` et `text_centered` règlent la couleur de multiplication autour de `print_at`, `title_centered` agrandit les glyphes, et un nombre est construit avec `itoa` et `strcat`. (Le texte n'est pas gratuit : [ce que ça coûte](#ce-que-ça-coûte).)

### Le son

Quatre effets, produits par le même `make_assets.py` (un gazouillis est une onde carrée avec une enveloppe, comme dans Pong), et joués via une copie du `sfx.h` de Pong dont la table d'effets est celle de Snake :

| Effet | Son | Canal | Joué quand |
|---|---|---|---|
| `FX_EAT` | deux bips montants, 0,13 s | `CH_EAT` | le serpent mange |
| `FX_TURN` | un tic de 30 ms | `CH_TURN` | un virage est mis en file (et un choix de menu, une lettre qui change) |
| `FX_DIE` | un grognement descendant, 0,7 s | `CH_EVENT` | le serpent meurt |
| `FX_HISCORE` | un arpège montant, 0,9 s | `CH_EVENT` | la saisie du nom s'ouvre |

Chaque *type* de son a son propre canal, donc un repas ne coupe jamais un tic de virage, ce qui est la règle du [chapitre 9](09-sound.fr.md#un-canal-pour-chaque-sorte-deffet) ; la mort et la fanfare du meilleur score partagent un canal, puisque la seconde ne joue qu'une fois la première terminée. Un détail vaut la ligne : le son de virage est joué quand `snake_turn` *accepte* un virage, pas quand le bouton est pressé, parce qu'un demi-tour refusé (qui ne fait rien) qui ferait quand même un clic serait un mensonge :

```c
// ce que le joueur a demandé à la croix directionnelle à cette trame : met en file les virages pressés
void read_steering( Game* g )
{
    if( pad_pressed( &g->pad, PAD_RIGHT ) && snake_turn( &g->snake, DIR_RIGHT ) ) sfx_play( FX_TURN );
    if( pad_pressed( &g->pad, PAD_DOWN )  && snake_turn( &g->snake, DIR_DOWN ) )  sfx_play( FX_TURN );
    if( pad_pressed( &g->pad, PAD_LEFT )  && snake_turn( &g->snake, DIR_LEFT ) )  sfx_play( FX_TURN );
    if( pad_pressed( &g->pad, PAD_UP )    && snake_turn( &g->snake, DIR_UP ) )    sfx_play( FX_TURN );
}
```

`snake_turn` ne renvoie 1 que s'il a mis le virage en file ; le `&&` court-circuite, donc le son est joué exactement à ce moment-là.

## Étape 4 : la carte mémoire

Le jeu terminé a ce qu'aucune des trois premières étapes n'a : une mémoire. Les cinq meilleurs scores de tous les temps sont conservés dans une table, chacun avec trois initiales que le joueur saisit après la partie, et la table est **sauvegardée sur la carte mémoire** puis rechargée au prochain démarrage de la console. Cette étape utilise l'API de carte mémoire de la bibliothèque d'origine dans un vrai but, et c'est la partie du jeu où le C tout simple sur une machine à mots montre le plus son caractère : une struct est un bloc de mots, et c'est vous qui décidez de ce qu'il contient, de son nom, et de ce qu'il faut faire quand ce que vous trouvez n'est pas ce que vous avez écrit.

### Ce qu'est une carte mémoire

Une carte mémoire Vircon32, ce sont **256k mots** (1 Mo), un bloc de mémoire que le processeur voit à l'adresse `0x30000000`, dans la page de la [carte de la mémoire](../asmref.fr.md#carte-de-la-mémoire-de-vircon32) qui suit la cartouche. Il n'y a ni système de fichiers ni API d'appels au BIOS : la mémoire de la carte se lit et s'écrit avec les mêmes `MOV` et `MOVS` que la RAM, et **une écriture persiste** parce que la console réécrit la carte dans son fichier à la fin de chaque trame ([comment se déroule une trame](../asmref.fr.md#déroulement-dune-trame)). La carte n'est *pas* garantie d'être présente, et sans elle sa page de mémoire n'est **pas accessible** : y toucher est une erreur qui arrête le processeur. Chaque utilisation est donc protégée par un appel qui pose la question. Ce que le système fournit, c'est le port [`MEM_Connected`](../asmref.fr.md#memcard), et une **convention** : selon la règle de la bibliothèque d'origine, les 20 premiers mots d'une carte sont la **signature** du jeu qui la possède, et que des zéros signifie une carte vide.

`memcard.h`, l'en-tête d'origine, est cette convention en sept fonctions :

| Fonction | Ce qu'elle fait |
|---|---|
| `card_is_connected()` | 1 s'il y a une carte dans l'emplacement (lit le port `MEM_Connected`) |
| `card_is_empty()` | 1 si la signature de la carte n'est faite que de zéros : une carte neuve |
| `card_signature_matches( &sig )` | 1 si les 20 premiers mots de la carte sont égaux aux 20 mots de `sig` |
| `card_read_signature( &sig )` | copie la signature de 20 mots de la carte dans `sig` |
| `card_write_signature( &sig )` | copie les 20 mots de `sig` au début de la carte |
| `card_read_data( dest, offset, size )` | copie `size` mots, à partir de `offset` mots dans la carte, vers `dest` |
| `card_write_data( source, offset, size )` | copie `size` mots depuis `source` vers la carte, à `offset` mots du début |

`sig` est un `game_signature`, que l'en-tête définit comme `int[20]`. Toutes les fonctions sont de petits blocs `asm` autour de `MOVS` et `CMPS` (une copie de bloc et une comparaison de bloc d'autant de mots : [MOVS](../asmref.fr.md#movs), [CMPS](../asmref.fr.md#cmps)), et v32cc compile l'en-tête sans modification, comme tout en-tête d'origine. (La bibliothèque C du [chapitre 15](15-the-c-library.fr.md) peut aussi traiter la carte comme un **fichier**, ce qui est l'autre façon de l'utiliser ; le [chapitre 13](13-data-tilemaps-and-saves.fr.md) compare les deux. Ce chapitre utilise les mots bruts, parce que les mots bruts montrent ce qui se passe.)

### Des mots, pas des octets

Chaque nombre de l'API de la carte est en **mots** : le décalage dans la carte, la taille d'une copie, les 20 de la signature. Et `sizeof` aussi : sur cette machine, `sizeof( SaveData )` est le nombre de *mots* qu'occupe la struct ([chapitre 5](05-c-on-vircon32.fr.md#la-machine-à-mots)), ce qui est exactement le nombre que veulent `card_read_data` et `card_write_data`. Rien n'est converti, et aucun `* sizeof( int )` n'est écrit nulle part : l'habitude du programmeur PC de multiplier par la taille de l'élément doit rester à la porte, car ici la taille de l'élément est 1. La carte elle-même fait 262 144 mots ; en tant que fichier sur votre ordinateur, ce sont 8 octets d'en-tête (`V32-MEMC`) et 4 octets par mot, soit 1 048 584 octets ([le format de fichier](../asmref.fr.md#fichier-de-carte-mémoire)), et un mot de la carte est un entier 32 bits petit-boutiste dans ce fichier. C'est le seul endroit où les octets apparaissent, et c'est la raison pour laquelle `cardtool.py`, plus bas, doit multiplier par 4.

### La signature, et pourquoi un jeu en écrit une

La carte, ce sont **des mots bruts sans propriétaire**. Un jeu qui lit sa sauvegarde sur une carte écrite par un autre jeu obtient 22 mots des données de quelqu'un d'autre, et certains de ces mots auront l'air tout à fait plausibles. Deux problèmes en découlent, et la signature répond aux deux :

1. **À qui est cette carte ?** Une première ligne de défense, avant de faire confiance au moindre mot de la sauvegarde : la carte est-elle *à moi* ? Un motif fixe et improbable de 20 mots, écrit au début de la carte par ce jeu et vérifié au chargement, le dit. (Une somme de contrôle sur les données est une seconde défense, [plus bas](#la-somme-de-contrôle) ; une signature dit « à moi » avant que l'analyse ne commence, et une somme de contrôle dit « intacte » après.)
2. **Vide, ou à quelqu'un d'autre ?** Les deux se ressemblent pour un programme qui ne vérifie que « y a-t-il des données ? », et il faut les traiter de façon *opposée*. Une carte entièrement à zéro est une carte vide et peut être écrite sans demander ; une carte qui contient autre chose, et qui n'est pas la nôtre, est **la sauvegarde d'un autre jeu**, et ne doit jamais être écrasée en silence. Sans signature, le programme ne peut pas les distinguer.

La sauvegarde du jeu comporte donc la signature et les données qu'elle protège, dans cet ordre, et la signature est écrite **lors de la première sauvegarde du jeu** : c'est « formater » la carte, la revendiquer. (L'ordre d'écriture est expliqué dans [la sauvegarde](#la-sauvegarde).) La signature de ce jeu est un texte de 16 caractères, un caractère par mot, complété par des zéros :

```c
// la signature de ce jeu : elle identifie à qui sont les données de la carte. N'importe quels 20 mots, pourvu qu'ils ne soient pas tous nuls
// (cela signifie « vide ») et qu'aucun autre jeu ne les utilise : ici, le texte ci-dessous, un caractère par mot.
game_signature snake_signature = "V32CC SNAKE CH11";
```

Une chaîne littérale initialise le tableau de 20 mots : les caractères d'abord, puis des zéros, donc la signature n'est pas entièrement nulle, et il est peu probable qu'un autre jeu qui suit la convention choisisse les mêmes mots.

### Ce qui est sauvegardé

```c
// une ligne de la table : un score et les initiales de son auteur
typedef struct
{
    int score;
    int name[ NAME_LEN ];       // trois caractères, un par mot : de 'A' à 'Z'
} ScoreEntry;

// ce qui est stocké sur la carte : une version, la table, et une somme de contrôle de tout ce qui précède
typedef struct
{
    int        version;
    ScoreEntry scores[ SCORE_COUNT ];
    int        checksum;        // à garder en dernier : elle est calculée sur les mots qui la précèdent
} SaveData;
```

La sauvegarde est **une struct** : une version, cinq lignes de table, une somme de contrôle. L'ensemble fait 22 mots (une `ScoreEntry` en fait quatre : un score et trois initiales, un caractère par mot), et sa place sur la carte est fixe :

| Mots de la carte | Quoi | Taille |
|---|---|---|
| 0 à 19 | la signature | 20 |
| 20 | la **version** de la disposition | 1 |
| 21 à 40 | la table : cinq lignes d'un score et trois initiales | 20 |
| 41 | la **somme de contrôle** des mots 20 à 40 | 1 |
| 42 à 262 143 | inutilisés : tous à zéro | 262 102 |

Les initiales occupent un caractère par mot, parce qu'un caractère *est* un mot sur cette machine ; en tasser trois dans un seul économiserait deux mots sur 262 144, ce qui ne vaut aucune complication. La **version** indique quelle disposition a le reste de la struct. Le jour où une version ultérieure du jeu voudra un champ de plus (disons, un compteur de parties jouées), elle écrira la version 2, et ce que le nouveau jeu trouvera sur une ancienne carte sera une *version 1* qu'il peut lire et mettre à niveau ; ce que l'ancien jeu trouvera sur une nouvelle carte sera une *version 2* qu'il ne doit ni mal lire ni détruire. Sans ce champ, il n'y a aucun moyen de le savoir, et la seule règle sûre est alors de ne jamais changer la disposition. (Le code de chargement ci-dessous fait exactement cela : plus ancienne qu'il ne connaît, une sauvegarde endommagée ; plus récente qu'il ne connaît, n'y touchez pas.)

### La somme de contrôle

```c
// une somme de contrôle des mots d'une sauvegarde, tous sauf la somme elle-même : elle change si un seul mot change
// (ou presque n'importe quel changement, ce qui est tout ce que promet une somme de contrôle)
int save_checksum( const SaveData* d )
{
    const int* word = (const int*)d;
    int sum = 0x5A17;

    for( int i = 0; i < sizeof( SaveData ) - 1; i++ )       // sizeof compte des mots : la somme de contrôle est le dernier
        sum = sum * 31 + word[ i ];
    return sum;
}
```

Une somme de contrôle est un nombre calculé à partir des données, conservé à côté d'elles, et recalculé quand les données sont lues : si les deux diffèrent, les données ne sont pas ce qui a été écrit. Celle-ci est un produit-somme glissant sur **les mots de la struct sauf le dernier** (la boucle tourne `sizeof( SaveData ) - 1` fois et le champ de somme de contrôle est le dernier membre, donc il ne s'inclut pas lui-même) ; changer un seul mot change la somme, et échanger deux mots aussi (une simple somme ne le remarquerait pas). Elle part d'une valeur non nulle, pour qu'un bloc de zéros, la chose erronée la plus courante à trouver, ne donne pas un 0 plausible. Elle **détecte les accidents** : une écriture tronquée ou interrompue, une mauvaise modification du fichier de la carte, une autre disposition lue comme celle-ci. Elle ne détecte pas une personne qui modifie la table et recalcule la somme de contrôle, et ce n'est pas son but : une table des meilleurs scores sur une console imaginaire n'a aucun besoin d'être infalsifiable, et ce n'est pas de la cryptographie.

### Le chargement : six cartes possibles

Lire la carte, ce n'est pas « lire la table ». Le programme pose cinq questions, dans un ordre qui ne touche jamais un mot auquel il n'a pas droit, et **la réponse décide de ce que fait le jeu** :

```mermaid
flowchart TD
    A{"card_is_connected() ?"} -- non --> N["CARD_NONE<br/>valeurs par défaut, ne jamais sauvegarder"]
    A -- oui --> B{"card_is_empty() ?"}
    B -- oui --> K["CARD_BLANK<br/>valeurs par défaut, formater à la première sauvegarde"]
    B -- non --> C{"signature correspondante ?"}
    C -- non --> F["CARD_FOREIGN<br/>valeurs par défaut, ne jamais toucher la carte"]
    C -- oui --> R["lire la SaveData"]
    R --> V{"version ?"}
    V -- "plus récente que la nôtre" --> W["CARD_NEWER<br/>valeurs par défaut, ne jamais toucher la carte"]
    V -- "pas la nôtre ou 0" --> D["CARD_DAMAGED<br/>valeurs par défaut, écraser à la sauvegarde"]
    V -- la nôtre --> S{"somme de contrôle correcte ?"}
    S -- non --> D
    S -- oui --> O["CARD_OK<br/>utiliser la table sauvegardée"]
```

```c
// lit la carte dans `card` : la table sauvegardée s'il y en a une, les valeurs par défaut sinon, et indique de quel
// cas il s'agissait. On ne fait confiance à la table que si la carte est à nous, la version connue et la somme de contrôle correcte.
enum CardStatus card_load( Card* card )
{
    save_defaults( &card->data );

    if( !card_is_connected() )
        return card->status = CARD_NONE;

    if( card_is_empty() )
        return card->status = CARD_BLANK;

    if( !card_signature_matches( &snake_signature ) )
        return card->status = CARD_FOREIGN;

    SaveData saved;
    card_read_data( &saved, SAVE_OFFSET, sizeof( SaveData ) );

    if( saved.version > SAVE_VERSION )
        return card->status = CARD_NEWER;               // écrite par un jeu plus récent : ne pas la lire, ne pas l'effacer

    if( saved.version != SAVE_VERSION || saved.checksum != save_checksum( &saved ) )
        return card->status = CARD_DAMAGED;

    card->data = saved;
    return card->status = CARD_OK;
}
```

| État | Ce qu'est la carte | Ce que fait le jeu | L'écran titre affiche |
|---|---|---|---|
| `CARD_NONE` | pas de carte dans l'emplacement | joue avec la table par défaut en mémoire ; **n'écrit jamais** | NO MEMORY CARD: SCORES WILL NOT BE SAVED |
| `CARD_BLANK` | une carte dont la signature est entièrement nulle | table par défaut ; la première sauvegarde formate la carte | NEW MEMORY CARD: SCORES WILL BE SAVED |
| `CARD_OK` | notre signature, une version que nous connaissons, une somme de contrôle correcte | **la table sauvegardée** | SCORES LOADED FROM THE MEMORY CARD |
| `CARD_DAMAGED` | notre signature, mais la sauvegarde échoue à la version ou à la somme de contrôle | table par défaut ; la prochaine sauvegarde **remplace** celle qui est endommagée | CARD DATA DAMAGED: STARTING A NEW TABLE |
| `CARD_FOREIGN` | la signature de quelqu'un d'autre | table par défaut ; **n'écrit jamais**, la carte n'est pas à nous | CARD IS ANOTHER GAME'S: NOT USED |
| `CARD_NEWER` | notre signature, une version *plus récente* | table par défaut ; **n'écrit jamais** : les données d'un jeu plus récent doivent survivre à un jeu plus ancien | CARD HAS A NEWER SAVE: NOT USED |

![L'écran titre pour six cartes : aucun fichier de carte ; une carte vide neuve ; une carte avec une table sauvegardée ; une carte dont la sauvegarde échoue à la somme de contrôle ; une carte avec une sauvegarde plus récente ; et la carte d'un autre jeu](images/ch11-card-states.png)

Quatre règles se trouvent dans ce tableau et dans le code, et elles constituent tout ce qu'il faut pour « être un bon citoyen d'un support partagé » :

- **Tous les chemins laissent le jeu avec une table utilisable.** `save_defaults` s'exécute *en premier*, donc un échec à n'importe quelle question ultérieure se contente de retourner : le jeu joue alors avec les valeurs par défaut, et jamais avec une struct à moitié lue. (La table sauvegardée n'est copiée qu'à la toute fin, dans le seul cas qui passe toutes les vérifications : `card->data = saved`, une copie de struct.)
- **Ne rien lire avant de demander.** La mémoire de la carte provoque une faute s'il n'y a pas de carte ; `card_is_connected()` est donc le premier appel, et il est vérifié avant que `card_is_empty()` ou `card_read_data()` ne touchent la mémoire.
- **Ne jamais écraser ce qui n'est pas à vous.** `FOREIGN` et `NEWER` sont en *lecture seule* pour le jeu, pendant toute la session.
- **Endommagée, c'est le problème du jeu lui-même.** Notre signature avec une mauvaise sauvegarde signifie que c'est nous qui l'avons écrite (ou que quelque chose l'a abîmée), et personne d'autre ne pâtit de son remplacement, donc cette carte est traitée comme une carte neuve et est écrasée par la sauvegarde suivante.

L'état est conservé dans le `Card`, parce que les écrans titre et de fin de partie l'affichent, et parce que **la sauvegarde en a de nouveau besoin**.

### La sauvegarde

```c
// écrit la table sur la carte. Renvoie 1 si elle a été écrite. C'est refusé quand la carte n'était pas là pour
// être lue (la table en mémoire n'en est jamais venue, elle pourrait donc en remplacer une vraie) et quand ce qui s'y
// trouve n'est pas à nous ; et on vérifie à nouveau que la carte est toujours là et toujours à nous, car elle a pu changer.
int card_save( Card* card )
{
    if( card->status == CARD_NONE || card->status == CARD_FOREIGN || card->status == CARD_NEWER )
        return 0;

    if( !card_is_connected() )
    {
        card->status = CARD_NONE;
        return 0;
    }

    if( !card_is_empty() && !card_signature_matches( &snake_signature ) )
    {
        card->status = CARD_FOREIGN;                    // une autre carte a été insérée depuis le chargement
        return 0;
    }

    card->data.version = SAVE_VERSION;
    card->data.checksum = save_checksum( &card->data );

    card_write_data( &card->data, SAVE_OFFSET, sizeof( SaveData ) );
    card_write_signature( &snake_signature );           // après les données : une carte avec notre signature a nos données
    card->status = CARD_OK;
    return 1;
}
```

Sauvegarder, ce sont à nouveau les questions du chargement, dans l'autre sens. Le premier `if` refuse les trois cas où le jeu ne doit pas écrire : **pas de carte** (`NONE` : la table en mémoire n'a *jamais été lue depuis une carte*, donc l'écrire sur une carte apparue plus tard pourrait remplacer une vraie table par les valeurs par défaut et un seul nouveau score), **étrangère** et **plus récente**. Les deux suivants protègent contre une carte qui a **changé** depuis le chargement (le joueur l'a retirée, ou en a inséré une autre) : le jeu repose la question, et consigne ce qu'il trouve dans l'état que les écrans affichent.

Vient ensuite l'écriture, en deux appels, **les données avant la signature** : `card_write_data` place les 22 mots à l'offset 20, et `card_write_signature` écrit les 20 mots du début. Les deux sont des copies de mémoire, elles se produisent dans une même trame, et le fichier de la carte est écrit à la fin de celle-ci, donc le fichier sur disque n'est jamais dans un état intermédiaire. L'ordre est malgré tout une habitude qui a sa raison : une carte qui porte notre signature doit porter nos données. Sur une plateforme où une écriture peut être interrompue, c'est l'ordre qui fait de l'état interrompu « pas de signature, donc une carte vierge » et jamais « une signature sur des données corrompues ». La `checksum` et la `version` sont remplies au passage, à un seul endroit, pour qu'aucun appelant ne puisse les oublier.

Le jeu sauvegarde **une fois par nouvelle entrée**, quand le joueur a fini de taper ses initiales, et jamais à aucun autre moment. La carte n'est pas faite pour une mise à jour à chaque trame : une écriture qui ne fait que répéter ce qui s'y trouve est un risque inutile, et le joueur n'a fait aucun score dont la table doive se souvenir entre deux entrées.

### La table en mémoire

La table elle-même ne sait rien de la carte ; ce sont trois petites fonctions sur une `SaveData` :

```c
// une table de cinq scores plausibles, pour une carte qui n'en a pas
void save_defaults( SaveData* d )
{
    const char* names = "ACEBOBCATDOTEEL";
    d->version = SAVE_VERSION;
    for( int i = 0; i < SCORE_COUNT; i++ )
    {
        d->scores[ i ].score = ( SCORE_COUNT - i ) * 20;        // 100, 80, 60, 40, 20
        for( int j = 0; j < NAME_LEN; j++ )
            d->scores[ i ].name[ j ] = names[ i * NAME_LEN + j ];
    }
    d->checksum = 0;
}
```

```c
// où un score entrerait dans la table : 0 pour la première place ... SCORE_COUNT - 1 pour la dernière, ou
// SCORE_COUNT s'il n'entre pas dans la table. Il doit battre une entrée, pas l'égaler : le score plus ancien reste au-dessus.
int scores_rank( const SaveData* d, int score )
{
    for( int i = 0; i < SCORE_COUNT; i++ )
        if( score > d->scores[ i ].score )
            return i;
    return SCORE_COUNT;
}
```

```c
// insère un score au rang `rank` : les entrées à partir de là descendent d'une place, et la dernière tombe.
// (Décaler est le bon outil pour cinq entrées, une fois par partie ; c'est le mauvais pour le serpent.)
void scores_insert( SaveData* d, int rank, int score, const int* name )
{
    for( int i = SCORE_COUNT - 1; i > rank; i-- )
        d->scores[ i ] = d->scores[ i - 1 ];

    d->scores[ rank ].score = score;
    for( int j = 0; j < NAME_LEN; j++ )
        d->scores[ rank ].name[ j ] = name[ j ];
}
```

`save_defaults` est la table d'une carte qui n'en a pas : cinq lignes plausibles (ACE, BOB, CAT, DOT et EEL, dans l'ordre alphabétique, de 100 à 20 points), comme sont livrées les bornes d'arcade ; une carte jamais utilisée affiche une table dans laquelle un vrai score peut entrer après deux pommes. `scores_rank` indique où irait un score, 0 pour la première place, `SCORE_COUNT` (5) pour « nulle part », et un score doit **battre** une ligne pour prendre sa place : une égalité ne déloge pas le score plus ancien. `scores_insert` fait de la place en **décalant les lignes du dessous** et abandonne la dernière. C'est le décalage qui était mauvais pour le serpent et qui est bon ici : cinq entrées, une fois par partie, écrit en quatre lignes et manifestement correct. La bonne structure est la plus simple qui soit assez rapide, et la table n'a aucune vitesse à atteindre.

### La saisie du nom

Un score qui entre dans la table ouvre un nouvel état, `entry`, entre l'agonie et l'écran de fin de partie :

```mermaid
stateDiagram-v2
    DYING --> ENTRY: le score entre dans la table
    DYING --> GAME_OVER: il n'y entre pas (ou la démo a joué)
    ENTRY --> GAME_OVER: START, ou A sur la troisième lettre
```

```c
// où va le jeu quand il est terminé : un score qui entre dans la table demande des initiales ; les parties de la
// démo ne comptent pas (sauf si un test le demande) et reviennent au titre
void end_of_game( Game* g )
{
    if( g->bot && !DEMO_SAVES )
    {
        change_state( g, STATE_TITLE );
        return;
    }

    g->rank = scores_rank( &g->card.data, g->score );
    change_state( g, g->rank < SCORE_COUNT ? STATE_ENTRY : STATE_GAME_OVER );
}
```

Le test est `scores_rank` : s'il y a une place, le jeu demande des initiales, et les parties de la démo ne comptent pas (le score d'un ordinateur n'a pas d'initiales) sauf si `DEMO_SAVES` est défini, ce qui est [le crochet de test](#le-crochet-de-test). L'écran de saisie est le classique : trois lettres, dont une soulignée.

![La saisie du nom : un nouveau meilleur score et trois grandes lettres, ZAC, avec le curseur sous la troisième](images/ch11-entry.png)

```c
// UP et DOWN changent la lettre (et se répètent tant qu'ils sont maintenus), LEFT / RIGHT / A / B passent d'une lettre à l'autre,
// A sur la dernière et START terminent
void update_entry( Game* g )
{
    const Pad* p = &g->pad;
    int* letter = &g->name[ g->cursor ];

    g->timer++;                                     // pour le clignotement du curseur

    if( pad_repeat( p, PAD_UP, 20, 6 ) )
    {
        *letter = *letter == 'Z' ? 'A' : *letter + 1;
        sfx_play( FX_TURN );
    }
    if( pad_repeat( p, PAD_DOWN, 20, 6 ) )
    {
        *letter = *letter == 'A' ? 'Z' : *letter - 1;
        sfx_play( FX_TURN );
    }

    if( pad_pressed( p, PAD_RIGHT ) && g->cursor < NAME_LEN - 1 )
        g->cursor++;
    if( ( pad_pressed( p, PAD_LEFT ) || pad_pressed( p, PAD_B ) ) && g->cursor > 0 )
        g->cursor--;

    if( pad_pressed( p, PAD_A ) )
    {
        if( g->cursor < NAME_LEN - 1 )
            g->cursor++;
        else
            finish_entry( g );
    }
    else if( pad_pressed( p, PAD_START ) )
        finish_entry( g );
}
```

UP et DOWN changent la lettre sous le curseur, en rebouclant de Z à A et inversement, et utilisent le `pad_repeat` du [chapitre 8](08-input.fr.md#répétition-automatique-et-menu) pour que maintenir une direction fasse défiler l'alphabet (après 20 trames, puis toutes les 6) ; LEFT, RIGHT, A et B déplacent le curseur ; A sur la dernière lettre et START terminent. Le curseur clignote d'après `timer`, que l'état `entry` incrémente. La fin tient en deux appels :

```c
// les initiales sont saisies : le score entre dans la table et la table part sur la carte
void finish_entry( Game* g )
{
    scores_insert( &g->card.data, g->rank, g->score, g->name );
    g->saved = card_save( &g->card );
    change_state( g, STATE_GAME_OVER );
}
```

la nouvelle ligne entre dans la table, la table part sur la carte, et `saved` retient si cela a fonctionné, pour que l'écran de fin de partie puisse le dire : SCORE SAVED TO THE MEMORY CARD, ou l'état qui explique pourquoi ce n'est pas le cas.

![L'écran de fin de partie après la saisie : la table avec la nouvelle ligne, ZAC 203, en surbrillance dorée, et la confirmation qu'elle a été sauvegardée](images/ch11-gameover.png)

### Vérifier la carte : deux exécutions

Une sauvegarde n'en est une que si une *seconde exécution* la retrouve. Les exécuteurs sans affichage attachent un fichier de carte : **`v32shot` le prend dans la variable d'environnement `V32SHOT_CARD`**, et **`v32orun` prend `--memc FILE`** ; l'un comme l'autre crée un fichier manquant sous forme de carte vide et formatée. Sans eux, il n'y a aucune carte dans l'emplacement, ce qui est le cas `NONE`. [`save.script`](examples/snake/save.script) joue une partie avec l'ordinateur (la compilation `DEMO_SAVES`, [plus bas](#le-crochet-de-test)), et tape ZAC quand la saisie s'ouvre :

```sh
$ v32cc -D DEMO_SAVES=1 snake.c -o obj/snake.asm --rom-xml obj/snake.xml && ./Make.sh
$ V32SHOT_CARD=card.memc v32shot $V32_BIOS bin/snake.v32 save.script obj/A 3140 3220 3260
frame 3140 -> obj/A3140.ppm
frame 3220 -> obj/A3220.ppm
frame 3260 -> obj/A3260.ppm
```

Les deux premières captures sont les images ci-dessus. Le fichier de la carte fait maintenant 1 048 584 octets sur disque, et `cardtool.py` montre ce que le jeu y a écrit :

```sh
$ python3 cardtool.py dump card.memc
signature : V32CC SNAKE CH11
version   : 1
line 1    : score  203  initials ZAC
line 2    : score  100  initials ACE
line 3    : score   80  initials BOB
line 4    : score   60  initials CAT
line 5    : score   40  initials DOT
checksum  : 0x866EE95A
the rest  : all zero
```

On y trouve la signature, la version, la nouvelle ligne en tête avec les anciennes décalées vers le bas (EEL est tombé), la somme de contrôle, et **rien d'autre** : 42 mots d'une carte qui en compte 262 144. La **seconde exécution** est une autre compilation du jeu (la simple : sans `DEMO_SAVES`) et un script qui n'appuie sur rien, [`reload.script`](examples/snake/reload.script), avec le même fichier de carte :

```sh
$ v32cc snake.c -o obj/snake.asm --rom-xml obj/snake.xml && ./Make.sh
$ V32SHOT_CARD=card.memc v32shot $V32_BIOS bin/snake.v32 reload.script obj/B 400
frame 400 -> obj/B400.ppm
```

![L'écran titre de la seconde exécution : la table avec ZAC 203 en tête, et SCORES LOADED FROM THE MEMORY CARD](images/ch11-reload.png)

La table saisie lors de la première exécution est sur l'écran titre de la seconde. (`v32orun` fait le même travail avec `--memc card.memc`, son option `-p` scripte la manette, et son option `-s` journalise les sons : la mort du serpent de l'ordinateur est le son 2 à la trame 5 773 et la fanfare de la saisie, le son 3, arrive 75 trames plus tard, à 5 848, donc toute la séquence peut être suivie sans image.)

Les cartes difficiles sont elles aussi fabriquées par `cardtool.py`, à partir de la carte ci-dessus : `foreign` écrit une carte qui commence par la signature d'un autre jeu, `damage` augmente le premier score de un *sans* corriger la somme de contrôle, `newer` change le mot de version en 2. Chacune, avec le même script, produit le panneau correspondant de l'image des six cartes ci-dessus : et chacune est vérifiée selon la règle qui compte le plus, **ce que le jeu fait à la carte**. Recompilez la version `DEMO_SAVES`, lancez-la jusqu'à l'écran de saisie sur chaque carte, appuyez sur START, et comparez le fichier de la carte avant et après :

```sh
$ v32cc -D DEMO_SAVES=1 snake.c -o obj/snake.asm --rom-xml obj/snake.xml && ./Make.sh
$ python3 cardtool.py foreign foreign.memc
$ cp foreign.memc before.memc
$ v32orun --bios $V32_BIOS --cart bin/snake.v32 -f 6100 --memc foreign.memc \
      -p "300:Down=1;301:Down=-1;310:Start=1;311:Start=-1;5900:Start=1;5901:Start=-1"
$ cmp foreign.memc before.memc && echo "the other game's card is untouched"
the other game's card is untouched
```

La même exécution sur la carte `newer` laisse aussi le fichier identique. Sur la carte `damaged`, le fichier *change* : la propre sauvegarde endommagée du jeu est remplacée par une sauvegarde valide, avec le nouveau score et les initiales AAA (START a été pressé tout de suite), et `dump` montre la version 1 et une somme de contrôle désormais correcte. **Sans aucune carte** (pas de `--memc`), le jeu se joue et saisit ses initiales, et rien n'est écrit, parce qu'il n'y a nulle part où écrire.

### Le crochet de test

`DEMO_SAVES` est un `#define` qui vaut 0 par défaut et constitue la **seule** différence entre les deux compilations ci-dessus : quand il vaut 1, les parties jouées par l'*ordinateur* entrent dans la table comme les autres. Rien dans le jeu terminé n'en dépend. Il existe parce qu'un test de carte a besoin d'une partie avec un score, et qu'un script ne sait pas jouer à Snake : avec lui, l'ordinateur en joue une, et le script n'a qu'à taper trois lettres. Un crochet de ce genre, absent de la compilation livrée et réglé depuis la ligne de commande, est le moyen honnête le moins cher de tester un chemin qu'emprunte normalement un humain.

## Est-ce qu'il joue vraiment ? Une exécution scriptée

Un jeu qui compile n'est pas un jeu qui se joue, et un jeu avec une table des meilleurs scores a plus à prouver que la plupart. Les vérifications ici sont des exécutions avec des entrées scriptées, lues dans leurs captures d'écran et, mieux, dans ce que le jeu a *fait*.

**La démo est le test.** L'ordinateur joue depuis le titre (DOWN sélectionne DEMO, START commence) sans aide, donc ce qu'il fait met en jeu tout le jeu : la direction, la file, la minuterie de pas, les repas, la croissance, l'accélération, une collision avec soi-même, le clignotement de l'agonie et le retour au titre. L'entrée se résume à deux appuis, et `v32orun` l'exécute avec `-p` et affiche ce qui a été demandé au SPU (`-s`, comme au [chapitre 9](09-sound.fr.md)). Une pomme produit le son 0, un choix de menu le son 1 et une mort le son 2, donc compter les assignations revient à compter les événements :

```sh
$ v32orun --bios $V32_BIOS --cart bin/snake.v32 -f 6000 -s \
      -p "300:Down=1;301:Down=-1;310:Start=1;311:Start=-1" \
    | awk '/ChannelAssignedSound = [0-9]/ { n[$5]++ } END { for( k in n ) print "sound", k, n[k] }'
sound 2 1
sound 1 1
sound 0 36
```

En 6 000 trames, l'ordinateur **a mangé 36 pommes** (son 0), a fait l'unique choix de menu (son 1) et **est mort une fois** (son 2, à la trame 5 773, une partie de 5 500 trames : le serpent mesurait alors environ 110 cases et allait à sa vitesse maximale). Trente-six pommes, cela fait 108 cases de croissance, 14 pommes, c'est la vitesse maximale, et rien de tout cela n'a été scripté hormis le START. La vitesse est visible sur les captures, qui proviennent d'une seconde exécution du même type (les deux exécuteurs ne transmettent pas le START exactement à la même trame, et le jeu tire sa graine de cette trame, donc leurs parties diffèrent dans leurs détails) :

![La démo au bout d'un moment : un serpent de 9 cases et un score de 23 au niveau 2](images/ch11-play.png)

![Plus tard : 45 cases, niveau 8, un score de 203 ; le corps se dégrade d'une queue sombre à une tête claire, et la pomme attend en haut](images/ch11-long.png)

Le long serpent est le cas pour lequel l'anneau et la grille ont été construits : 45 cases, et un pas coûte autant que pour 3. L'exécution s'est terminée sur **YOU ATE YOURSELF** (la capture de la fin de partie est plus haut, dans [la saisie du nom](#la-saisie-du-nom)), et l'autre mort a son propre script : [`wall.script`](examples/snake/wall.script) appuie sur START sur le titre pour une partie humaine, puis **plus rien du tout**, donc le serpent va tout droit dans le mur :

![La fin de partie après un mur : un score de 0 n'entre pas dans la table, donc pas de saisie ; la table et la raison pour laquelle les scores ne sont pas conservés sont affichées](images/ch11-wall.png)

(Les deux chemins de l'état de fin de partie sont tous deux ici : celui-ci, qui n'entre pas dans la table, et celui du meilleur score plus haut, avec la saisie.) Ce que les exécutions n'ont *pas* fait, c'est remplir le plateau : le chemin `END_FULL` n'est atteint par aucun script ici, parce que l'ordinateur n'anticipe pas assez loin pour remplir 544 cases. C'est la première des idées à la fin.

> [!TIP]
> Scriptez le test *avant* que la fonctionnalité soit terminée. [`snake1.script`](examples/snake/snake1.script) met la direction et la file à l'épreuve bien avant qu'il y ait quoi que ce soit à manger, et ses captures montrent à la fois une paire de virages mis en file et un demi-tour refusé. Un bogue qu'un script reproduit de la même façon à chaque fois est un bogue que l'on peut corriger ; un bogue trouvé en jouant ne reviendra peut-être jamais.

## Ce que ça coûte

Le [chapitre 6](06-game-loop-and-timing.fr.md#mesurer-de-lextérieur--v32orun--b) mesurait les trames avec `v32orun -b` ; la voici appliquée au jeu terminé, sur la partie de l'ordinateur de la section précédente. Les chiffres sont des cycles par trame, sur 250 000 :

```sh
$ v32orun --bios $V32_BIOS --cart bin/snake.v32 -f 6000 -b -p "300:Down=1;301:Down=-1;310:Start=1;311:Start=-1" \
    | awk '/^FC/ && ( $2 == 320 || $2 == 5603 || $2 == 5604 )'
FC 320 3316 0
FC 5603 26929 0
FC 5604 13635 0
```

| État | Cycles par trame (moyenne) | Part du budget | Pourquoi |
|---|---|---|---|
| titre | 9 783 | 3,9 % | environ 130 caractères de texte : un caractère est un dessin, environ 75 cycles |
| jeu, un serpent de 3 cases | 3 360 | 1,3 % | le plateau, la pomme, la tête, la queue, l'affichage tête haute (22 caractères) |
| jeu, environ 12 cases | 4 442 | 1,8 % | |
| jeu, environ 28 cases | 6 259 | 2,5 % | |
| jeu, environ 100 cases | 14 833 | 5,9 % | chaque case du corps est un dessin, environ 110 cycles |
| agonie, environ 110 cases | 14 096 | 5,6 % | la même image, qui clignote |
| saisie du nom | 5 658 | 2,3 % | trois grandes lettres et les indications |
| la pire trame de l'exécution | 26 929 | 10,8 % | un pas où une pomme est mangée : le parcours des cases libres, 13 000 cycles de plus que sa voisine |

Rien ne déborde : l'exécuteur a compté 0 trame en dépassement sur 6 000, et la pire trame représente un dixième du budget. Le coût du jeu est dominé, comme celui de Pong, par le **nombre de dessins**, et ici il croît avec le serpent : la logique d'un pas (l'anneau, la grille, la file, les trois questions de l'ordinateur) coûte quelques centaines de cycles, et le reste, c'est *dessiner chaque case, à chaque trame*.

C'est pourquoi le dessin a demandé du travail, et le jeu terminé a un `draw_snake` différent de celui des étapes 1 à 3 (celui de l'étape 3 ne fait qu'ajouter la tête morte et le clignotement rouge à [celui de l'étape 1](#le-dessiner)). La version directe demande chaque case à l'anneau par son numéro, mélange la couleur avec de l'arithmétique flottante, et appelle `put()`, qui sélectionne de nouveau la texture et la région à chaque fois. C'est clair et cela coûte environ **440 cycles par segment** : un serpent de 100 cases, c'est 48 000 cycles par trame, et un plateau plein de 544 en coûterait environ 240 000, **96 % du budget de la trame** pour le serpent seul : le jeu déborderait au moment même où le joueur gagnerait. La version terminée est celle à comparer :

```c
// le serpent, de la queue à la tête, chaque case un peu plus claire que la précédente. Un serpent mort
// a les yeux en croix et clignote entre ses couleurs et le rouge.
//
// Le corps est l'essentiel du dessin (jusqu'à 540 cases), donc il est dessiné de la manière économique : la texture et la région
// sont sélectionnées une fois pour tout le corps, l'anneau est parcouru par un indice au lieu de demander chaque case, et la teinte
// est de l'arithmétique entière. Seules la couleur et la position changent d'un segment au suivant.
void draw_snake( const Snake* s, int dead, int red )
{
    int n = s->length;
    int index = snake_index( s, 0 );

    select_texture( TEX_SNAKE );
    select_region( R_BODY );

    for( int i = 0; i < n; i++ )
    {
        if( i > 0 && i < n - 1 )                    // le corps : tout sauf la queue (i = 0) et la tête (i = n - 1)
        {
            int color = red ? COLOR_DEAD : make_color_rgb( TAIL_R + ( HEAD_R - TAIL_R ) * i / n,
                                                           TAIL_G + ( HEAD_G - TAIL_G ) * i / n,
                                                           TAIL_B + ( HEAD_B - TAIL_B ) * i / n );
            set_multiply_color( color );
            draw_region_at( BOARD_X + s->cells[ index ].x * CELL + CELL / 2,
                            BOARD_Y + s->cells[ index ].y * CELL + CELL / 2 );
        }
        if( ++index == MAX_LEN )
            index = 0;
    }
    set_multiply_color( color_white );

    // la queue pointe à l'opposé de la case qui la précède, la tête dans la direction du serpent
    Cell tail = snake_cell( s, 0 );
    Cell head = snake_head( s );
    put_rotated( R_TAIL, cell_center_x( tail ), cell_center_y( tail ), cell_angle( snake_cell( s, 1 ), tail ),
                 red ? COLOR_DEAD : COLOR_TAIL );
    put_rotated( dead ? R_DEAD : R_HEAD, cell_center_x( head ), cell_center_y( head ), s->dir * HALF_PI,
                 red ? COLOR_DEAD : COLOR_HEAD );
}
```

Elle fait le même dessin pour environ **110 cycles par segment**, quatre fois moins cher, avec trois changements, chacun une règle générale pour une boucle qui s'exécute des centaines de fois par trame. La texture et la région sont **sélectionnées une fois** avant la boucle, parce que le corps est un seul sprite et que rien d'autre n'est dessiné entre-temps ; l'**anneau est parcouru par un indice** qu'on incrémente et qu'on fait reboucler, au lieu d'être recalculé pour chaque case avec un `%` et un appel de fonction ; et la teinte est de l'**arithmétique entière**, `from + ( to - from ) * i / n`, dans la boucle, au lieu d'une fonction qui décompose et recompose la couleur avec de l'arithmétique flottante et des conversions. Seul ce qui change d'un segment au suivant, la couleur et la position, est réglé dans la boucle. La tête et la queue sont dessinées après, avec `put_rotated()`, car elles sont deux et pivotées.

| Cycles par trame | 3 cases | environ 12 | environ 28 | environ 100 |
|---|---|---|---|---|
| le `draw_snake` de l'étape 3 | 4 141 | 7 922 | 14 723 | 48 238 |
| le `draw_snake` terminé | 3 360 | 4 442 | 6 259 | 14 833 |

Un serpent de 544 cases coûterait environ 63 000 cycles par trame : un quart du budget, et aucun dépassement. (Le budget du GPU est l'autre limite : les 544 cases font 217 600 pixels, l'équivalent d'un écran entier et bien moins que les neuf écrans qu'autorise une trame, [chapitre 7](07-graphics.fr.md#le-budget-de-pixels).) La leçon est celle du [chapitre 6](06-game-loop-and-timing.fr.md#le-budget-de-cycles) : **mesurez, puis regardez la boucle qui s'exécute le plus.** Le [chapitre 18](18-advanced-features.fr.md) va plus loin, avec l'optimiseur.

La **cartouche** fait environ 373 Ko : le programme fait 29 Ko (7 301 mots), la texture 33 Ko et les quatre sons 311 Ko, dont la fanfare de 0,9 seconde et la mort de 0,7 seconde font 282 Ko : c'est sur les sons qu'il faut économiser si la taille compte ([chapitre 9](09-sound.fr.md#ce-que-coûte-le-son--la-rom)). La RAM se compte en quelques milliers de mots : la struct `Game`, avec l'anneau et la grille à l'intérieur, en fait environ 1 700.

## Compilez et lancez

```sh
$ cd examples/snake
$ python3 make_assets.py           # seulement pour régénérer assets/ : ils sont versionnés
$ v32cc snake.c -o obj/snake.asm --rom-xml obj/snake.xml && ./Make.sh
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

`obj/snake.xml` est ce que `v32cc` a déduit des indications de `art.h` et `sounds.h` ([chapitre 4](04-the-build-pipeline.fr.md#la-définition-de-rom-générée)) :

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="snake" version="1.0" />
    <binary path="snake.vbin" />
    <textures>
        <texture path="snake.vtex" />
    </textures>
    <sounds>
        <sound path="eat.vsnd" />
        <sound path="turn.vsnd" />
        <sound path="die.vsnd" />
        <sound path="hiscore.vsnd" />
    </sounds>
</rom-definition>
```

Jouez à `bin/snake.v32` dans l'émulateur Vircon32, avec une carte mémoire où la table puisse vivre. Commandes :

| Où | Commande | Effet |
|---|---|---|
| titre | **UP / DOWN** | choisir PLAY ou DEMO |
| titre | **START** ou **A** | commencer |
| jeu | **D-PAD** | diriger (deux virages sont mémorisés) |
| jeu, pause | **START** | mettre en pause et reprendre |
| saisie du nom | **UP / DOWN** | changer la lettre (maintenir pour répéter) |
| saisie du nom | **LEFT / RIGHT**, **A**, **B** | passer d'une lettre à l'autre ; **A** sur la troisième termine |
| saisie du nom | **START** | terminer tout de suite |
| fin de partie | **START** ou **A** | revenir au titre |

Exécutez un script sans affichage et prenez des captures d'écran (les scripts connectent eux-mêmes la manette ; les numéros de trame comptent le logo du BIOS, donc la première trame de la cartouche est vers 250) :

```sh
$ V32SHOT_CARD=card.memc v32shot $V32_BIOS bin/snake.v32 reload.script obj/B 400
frame 400 -> obj/B400.ppm
```

Les scripts sont `snake1.script` et `snake2.script` (pour les étapes), `wall.script`, `pause.script`, `save.script` (demande la compilation `-D DEMO_SAVES=1`) et `reload.script`. Nettoyez le dossier avec `rm -rf obj bin Make.sh Make.bat` ; il reste les sources, `make_assets.py`, `cardtool.py`, les ressources et les scripts.

## Idées pour aller plus loin

- **Un robot qui remplit le plateau.** L'ordinateur est glouton et meurt dans un enroulement. Un serpent qui suit un **cycle hamiltonien** (un parcours fermé passant par chaque case, qui existe sur ce plateau de 32 x 17 parce qu'un des côtés est pair) ne meurt jamais, et remplit le plateau : le seul moyen d'atteindre `END_FULL`, qui n'est pas testé, et une jolie utilisation du même `snake_turn`.
- **Un mouvement fluide.** Le serpent saute d'une case à la fois. Dessinez la tête, la queue et les cases du corps à une position interpolée par `timer / step_frames( foods )` entre l'endroit où elles étaient et celui où elles sont, et le jeu bouge aussi fluidement que le permet la fréquence de trames, tandis que ses règles restent sur la grille.
- **Des murs dans le plateau.** Un niveau est une seconde grille de cases toujours bloquées : `snake_can_enter` reçoit un test de plus, le `food_place` de la pomme une condition de plus, et les niveaux sont des données en ROM ([chapitre 13](13-data-tilemaps-and-saves.fr.md)).
- **Une liste libre pour la nourriture.** Gardez les cases libres dans un tableau, en retirant une case quand le serpent y entre et en la remettant quand il la quitte : placer la nourriture devient alors O(1), au prix d'une seconde structure qu'il faut maintenir en accord avec les deux autres.
- **Une pomme bonus** qui apparaît de temps en temps, vaut plus, et disparaît après quelques secondes : une nourriture de plus, une minuterie, et un son.
- **Rebouclage ou murs depuis le titre.** `WRAP_WALLS` devient un champ de `Game`, choisi dans le menu, avec une table pour chacun (la sauvegarde passe d'une table à deux : c'est le moment d'utiliser le champ de version, et d'écrire un lecteur pour la version 1).
- **Effacer une carte étrangère, volontairement.** Aujourd'hui, la carte d'un autre jeu n'est jamais touchée. Laissez le joueur l'effacer en maintenant L, R et START pendant trois secondes sur le titre, avec un message qui dit ce qui va être perdu : le seul cas où écraser est légitime, c'est quand une personne l'a demandé.
- **Une meilleure somme de contrôle.** Remplacez la somme glissante par un CRC-32 (une table de 256 mots en ROM et une boucle), et utilisez la même fonction pour protéger la signature.
- **De la musique** sur son propre canal, en boucle, avec les fondus du [chapitre 9](09-sound.fr.md#changements-de-scène-et-fondus) : plus rapide à mesure que le serpent accélère, en réglant la vitesse du canal ([chapitre 9](09-sound.fr.md#la-vitesse-cest-la-hauteur)).

---

← [10. Tutoriel : Pong](10-tutorial-pong.fr.md) · [Index](README.fr.md) · [12. Tutoriel : un scroller](12-tutorial-scroller.fr.md) →
