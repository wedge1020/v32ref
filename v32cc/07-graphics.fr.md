[English](07-graphics.md) | [Español](07-graphics.es.md) | **Français**

# 7. Le graphisme

L'écran de Vircon32 n'est pas une grille de pixels dans laquelle votre programme écrit. C'est un **GPU** auquel votre programme envoie des **commandes** : « efface avec cette couleur », « dessine ici ce rectangle de telle image, tourné de telle façon ». Ce chapitre porte sur ce modèle et tout ce qui repose dessus : les **textures** (les images de la cartouche), les **régions** (les rectangles de ces images que vous pouvez dessiner) et leurs **points d'ancrage**, les quatre façons de dessiner une région (simple, zoomée, tournée, rotozoomée), l'animation par changement de région, la teinte et le mélange, les rectangles, le texte (la police du BIOS et une police à vous), l'ordre de dessin, un sprite sous forme de structure C, et le **budget de pixels** que le GPU vous accorde à chaque trame et ce qui se passe quand vous le dépensez. Il se termine par une démo complète.

Il vous faut le [chapitre 4](04-the-build-pipeline.fr.md) (l'indication `#texture` et la compilation) et le [chapitre 6](06-game-loop-and-timing.fr.md) (la trame). Les programmes se trouvent dans [`examples/ch07-graphics/`](examples/ch07-graphics/README.fr.md) ; `make_assets.py`, au même endroit, écrit les trois textures PNG qu'ils utilisent. Le côté matériel se trouve dans la [référence de l'assembleur](../asmref.fr.md#gpu) ; ce chapitre en est le côté C.

## Sommaire

- [Le modèle du GPU](#le-modèle-du-gpu)
  - [Des commandes, pas un framebuffer](#des-commandes-pas-un-framebuffer)
  - [Les textures vivent dans la cartouche](#les-textures-vivent-dans-la-cartouche)
- [Des textures à partir de fichiers PNG](#des-textures-à-partir-de-fichiers-png)
  - [Les indications et les ressources générées](#les-indications-et-les-ressources-générées)
  - [Limites de taille](#limites-de-taille)
  - [Sélectionner une texture](#sélectionner-une-texture)
- [Régions et points d'ancrage](#régions-et-points-dancrage)
  - [Définir une région](#définir-une-région)
  - [Le point d'ancrage](#le-point-dancrage)
  - [Une table de régions pour une planche de sprites](#une-table-de-régions-pour-une-planche-de-sprites)
  - [Sélectionner une région, et ce qui la réinitialise](#sélectionner-une-région-et-ce-qui-la-réinitialise)
- [Dessiner](#dessiner)
  - [Les quatre commandes de dessin](#les-quatre-commandes-de-dessin)
  - [Zoom, rotation et retournement](#zoom-rotation-et-retournement)
  - [L'animation par cycle de régions](#lanimation-par-cycle-de-régions)
- [La couleur](#la-couleur)
  - [Teinte et fondu : la couleur de multiplication](#teinte-et-fondu--la-couleur-de-multiplication)
  - [Les modes de mélange](#les-modes-de-mélange)
  - [Les rectangles](#les-rectangles)
- [Le texte](#le-texte)
  - [La police du BIOS](#la-police-du-bios)
  - [Nombres, centrage et agrandissement](#nombres-centrage-et-agrandissement)
  - [Une police à vous](#une-police-à-vous)
- [Ordre de dessin et couches](#ordre-de-dessin-et-couches)
- [Les sprites comme structures et tableaux](#les-sprites-comme-structures-et-tableaux)
- [Le budget de pixels](#le-budget-de-pixels)
  - [Ce que coûte chaque commande](#ce-que-coûte-chaque-commande)
  - [Le mesurer et le dépasser](#le-mesurer-et-le-dépasser)
- [Une démo complète : coins](#une-démo-complète--coins)
- [Pièges courants](#pièges-courants)
- [Résumé](#résumé)

## Le modèle du GPU

### Des commandes, pas un framebuffer

Sur beaucoup de petites machines, on dessine en écrivant des pixels en mémoire. Vircon32 ne vous donne pas cette mémoire. Le GPU n'a **aucun framebuffer que votre programme puisse lire ou écrire** ; il a une poignée de **ports** (des réglages) et un **port de commande**. Pour dessiner, vous réglez les ports qui décrivent ce que vous voulez, puis vous écrivez une commande :

```mermaid
flowchart LR
    P["votre programme<br/>(le CPU)"] -- "ports OUT :<br/>texture, région sélectionnées,<br/>point de dessin, échelle, angle,<br/>couleur de multiplication, mélange" --> G["GPU"]
    P -- "OUT GPU_Command :<br/>ClearScreen / DrawRegion /<br/>DrawRegionZoomed / ...Rotated / ...Rotozoomed" --> G
    T["textures<br/>(dans la cartouche,<br/>plus la texture du BIOS)"] --> G
    G --> S["l'image<br/>affichée en fin de trame"]
```

Chaque fonction de `video.h` est une enveloppe d'une à trois lignes qui écrit des ports : `select_texture( id )` est `OUT GPU_SelectedTexture`, `draw_region_at( x, y )` écrit les deux ports du point de dessin puis `GPU_Command`. Ouvrez `video.h` une fois ; il ne contient rien que vous ne puissiez lire. Les conséquences comptent plus que la mécanique :

- **Rien ne reste à l'écran tout seul.** À chaque trame, vous effacez et redessinez tout ([chapitre 6](06-game-loop-and-timing.fr.md#la-forme-dune-boucle-de-jeu)). Il n'y a pas de sprites qui « existent » entre deux trames.
- **Les réglages persistent.** La couleur de multiplication, l'échelle, l'angle, le mode de mélange, la texture et la région sélectionnées restent tels que vous les avez laissés jusqu'à ce que vous les changiez. La plupart des bogues graphiques sont un réglage resté du dessin précédent ([pièges](#pièges-courants)).
- **Vous ne pouvez pas relire les pixels.** Il n'existe pas de « quelle est la couleur du pixel en x, y ». La collision se fait sur vos propres données, jamais sur l'image.
- **Le GPU dépense un budget** de pixels par trame : [voir plus bas](#le-budget-de-pixels).

### Les textures vivent dans la cartouche

Une **texture** est une image d'au plus 1024 x 1024 pixels détenue par le GPU, issue de la ROM vidéo de la cartouche ([format de texture](../asmref.fr.md#texture-vtex)). Une cartouche en transporte jusqu'à 256, numérotées à partir de 0 dans l'ordre de la définition de la ROM. Il y en a une de plus, toujours présente : **la texture -1, la texture du BIOS**, qui contient la police de caractères de la console. C'est pourquoi le texte fonctionne sans aucune ressource : `print_at` sélectionne la texture -1 ([voir plus bas](#la-police-du-bios)).

On ne dessine jamais directement à partir d'une texture. Vous définissez d'abord une **région**, un rectangle de la texture avec un point de référence, et vous dessinez celle-ci. Une texture qui porte une planche de sprites n'est « que des pixels » tant que votre programme n'a pas dit où se trouvent les sprites.

## Des textures à partir de fichiers PNG

### Les indications et les ressources générées

Vous déclarez une texture dans le source avec l'indication `#texture` ([chapitre 4](04-the-build-pipeline.fr.md)). Les trois textures des programmes de ce chapitre sont déclarées une seule fois, dans l'en-tête qu'ils incluent tous, `gfx.h` :

```c
#texture TEX_SHEET "assets/sheet.png"      // 128 x 96 : images de la pièce, un vaisseau, une flèche, une boîte, un halo
#texture TEX_TILES "assets/tiles.png"      //  64 x 64 : seize tuiles de 16 x 16
#texture TEX_FONT  "assets/font.png"       // 224 x 72 : quarante-deux glyphes de 16 x 24
```

`TEX_SHEET`, `TEX_TILES` et `TEX_FONT` deviennent des **macros pour les indices de texture**, 0, 1 et 2, dans l'ordre d'apparition (le même fichier deux fois garde son indice). Les mêmes lignes écrivent la définition de la ROM, dans le même ordre, donc la macro et la cartouche concordent toujours :

```xml
    <textures>
        <texture path="sheet.vtex" />
        <texture path="tiles.vtex" />
        <texture path="font.vtex" />
    </textures>
```

et `Make.sh` convertit chaque PNG en `.vtex` avec `png2vircon` avant que `packrom` ne les empaquette (les autres formats d'image passent par le convertisseur communautaire [MEDIAtoVIRCON](04-the-build-pipeline.fr.md#autres-formats-de-médias--mediatovircon)). Utilisez les macros, jamais les numéros bruts : réordonner les indications ne peut alors pas casser le dessin.

Les PNG viennent de [`make_assets.py`](examples/ch07-graphics/make_assets.py), un court script Python (PIL) qui les peint et qui est versionné avec ce qu'il produit, afin que les images soient reproductibles et que vous puissiez voir ce qu'est une « planche » :

![La planche de sprites : huit images d'une pièce qui tourne, un vaisseau, une flèche, une boîte blanche et un halo, sur une grille de 4 par 3 cases de 32 par 32](images/ch07-regions.png)

La gauche de cette capture est la planche elle-même, dessinée comme une seule grande région ; à droite se trouvent ses douze régions, chacune dessinée avec son identifiant. L'alpha compte : les pixels transparents du PNG restent transparents à l'écran, et le halo a un dégradé d'alpha doux.

### Limites de taille

- Une texture fait **au plus 1024 x 1024** pixels ; `packrom` en refuse une plus grande (« texture size is larger than allowed by Vircon32 GPU »).
- **Les tailles en puissances de deux ne sont pas exigées.** `png2vircon` stocke le PNG à sa propre largeur et hauteur (la planche fait 128 x 96, la police 224 x 72). Le GPU garde chaque texture sous forme d'une image complète de 1024 x 1024 avec votre image dans le coin supérieur gauche et des pixels transparents ailleurs, donc une région en dehors de votre image ne dessine simplement rien.
- **256 textures** par cartouche, **4096 régions** par texture.
- Chaque pixel est un mot de 32 bits, donc une texture de 1024 x 1024 fait 4 Mo de ROM ; la taille de la cartouche est la limite que vous rencontrerez en premier. Regroupez les petites images sur une planche.

### Sélectionner une texture

`select_texture( TEX_SHEET )` fait de cette texture celle à laquelle se réfèrent les ports de région et les commandes de dessin. `get_selected_texture()` la relit, et `select_texture( -1 )` sélectionne la texture du BIOS. Un identifiant qui ne correspond à aucune texture existante est **ignoré** (l'ancienne sélection reste), donc une faute de frappe dessine à partir de la mauvaise texture au lieu d'échouer.

## Régions et points d'ancrage

### Définir une région

Une région, ce sont six nombres : les coins du rectangle dans la texture (**inclus**, donc une case de 32 pixels va de `0..31`) et le **point d'ancrage**. `define_region` les applique à la région *actuellement sélectionnée* de la texture *actuellement sélectionnée*, donc définir se fait toujours en trois étapes : choisir la texture, choisir le numéro de région, la définir :

```c
select_texture( TEX_SHEET );
select_region( 8 );
define_region( 0, 64, 31, 95,      // x min, y min, x max, y max
               16, 80 );           // point d'ancrage x, y : en coordonnées de texture, pas relatives à la région
```

Deux formes plus courtes fixent le point d'ancrage pour vous :

| Fonction | Point d'ancrage |
|---|---|
| `define_region( min_x, min_y, max_x, max_y, hotspot_x, hotspot_y )` | tel qu'indiqué |
| `define_region_topleft( min_x, min_y, max_x, max_y )` | le coin supérieur gauche, `(min_x, min_y)` |
| `define_region_center( min_x, min_y, max_x, max_y )` | le milieu, `( (min_x + max_x) / 2, (min_y + max_y) / 2 )` en arithmétique entière |
| `set_region_hotspot( x, y )` | ne change que le point d'ancrage de la région sélectionnée |
| `define_region_matrix( first_id, min_x, min_y, max_x, max_y, hotspot_x, hotspot_y, columns, rows, gap )` | définit `columns x rows` régions aux identifiants consécutifs, toutes de la taille de la première, disposées ligne par ligne avec `gap` pixels entre elles ; le point d'ancrage garde la même place dans chacune |

Les numéros de région vont de 0 à 4095 et appartiennent à la texture : la région 5 de la texture 0 et la région 5 de la texture 1 sont des régions différentes, et chacune garde sa définition pendant que vous travaillez avec une autre. **Les régions de la cartouche n'ont pas de contenu défini au démarrage** : définissez-les avant le premier dessin. Les régions de la texture du BIOS font exception ([texte](#la-police-du-bios)).

Les régions ne sont que des données. Les mêmes pixels peuvent former plusieurs régions, et les régions peuvent se chevaucher, ce qui permet d'avoir la même image avec deux points d'ancrage différents.

### Le point d'ancrage

Le **point d'ancrage** est le point de la région qui est placé sur le **point de dessin** quand vous la dessinez, et le point **autour duquel tournent le zoom et la rotation**. Il décide de l'endroit où se trouve le sprite et de la façon dont il bouge quand il tourne. [`hotspot.c`](examples/ch07-graphics/hotspot.c) définit trois régions sur les mêmes pixels du vaisseau et les dessine chacune au même point, marqué d'une croix rouge, simple en haut et tournée de 45 degrés en dessous (le vaisseau est aussi agrandi trois fois pour être facile à voir) :

![Le vaisseau dessiné avec son point d'ancrage au centre, en haut à gauche et au nez ; en dessous, les mêmes tournés de 45 degrés dans le sens horaire autour de la croix rouge](images/ch07-hotspot.png)

- **Centre** : le vaisseau se place autour du point, et tourne sur place. C'est ce que vous voulez pour un objet dont la position est son milieu : un vaisseau, une balle, une pièce.
- **En haut à gauche** : la croix est au coin supérieur gauche de la région, donc le sprite pend vers le bas et la droite du point. C'est le point d'ancrage naturel des tuiles et de tout ce qui est disposé sur une grille, et ce que donne `define_region_topleft`.
- **Nez** : le sprite se place derrière le point et tourne autour de sa pointe, comme une aiguille d'horloge. La flèche de la planche a son point d'ancrage à sa queue pour la même raison (`set_region_hotspot`).

Choisissez le point d'ancrage pour le *mouvement*, pas pour l'image. Un personnage dont les pieds sont le point d'ancrage peut être posé au sol avec `y = ground` ; un sprite qui tourne a besoin de son pivot à cet endroit.

> [!NOTE]
> `define_region_center` utilise l'arithmétique entière sur les coordonnées en pixels, donc sur une case de 32 pixels elle choisit le pixel 15 (`(0 + 31) / 2`), pas 16. Le sprite est décalé d'un demi-pixel par rapport au vrai centre ; avec un dessin au plus proche voisin, personne ne le voit, mais si vous voulez exactement 16, appelez `define_region` avec `x + 16`.

### Une table de régions pour une planche de sprites

Une planche est une grille de cases, et la région de la case `n` se déduit de `n` par arithmétique, donc une planche se définit au mieux **dans une boucle**, avec les numéros de région nommés par un enum. Voici `gfx.h` :

```c
// les régions de la planche : la case n de la grille de 4 x 3 cases de 32 x 32 est la région n
enum SheetRegion
{
    R_COIN0, R_COIN1, R_COIN2, R_COIN3, R_COIN4, R_COIN5, R_COIN6, R_COIN7,
    R_SHIP, R_ARROW, R_BOX, R_GLOW,
    R_PIXEL,                                // un pixel blanc de la boîte, pour les rectangles
    SHEET_REGION_COUNT
};

#define COIN_FRAMES     8
#define SHEET_COLUMNS   4
#define CELL_SIZE       32

// définit toutes les régions de la planche ; à appeler une fois, avant le premier dessin
void define_sheet_regions( void )
{
    select_texture( TEX_SHEET );

    // les 12 cases de la grille : chaque région est une case, avec son point d'ancrage au centre
    for( int id = R_COIN0; id <= R_GLOW; id++ )
    {
        int x = ( id % SHEET_COLUMNS ) * CELL_SIZE;
        int y = ( id / SHEET_COLUMNS ) * CELL_SIZE;
        select_region( id );
        define_region_center( x, y, x + CELL_SIZE - 1, y + CELL_SIZE - 1 );
    }

    // la flèche tourne autour de sa queue : le point d'ancrage est la queue, pas le centre
    select_region( R_ARROW );
    set_region_hotspot( 33, 79 );

    // une région d'un pixel, prise à l'intérieur de la boîte blanche
    select_region( R_PIXEL );
    define_region_topleft( 70, 70, 70, 70 );
}
```

Trois choses à en retenir. L'**enum** donne un nom à chaque région et garde les numéros en accord avec la planche (`R_COIN0 + i` est l'image `i` de la pièce, ce qu'utilise l'[animation](#lanimation-par-cycle-de-régions)). La **boucle** remplace douze appels à `define_region` écrits à la main, et une région qui ne suit pas le motif (le point d'ancrage de la flèche, la région d'un pixel) tient en une ligne après elle. Et une **table de régions dans le code** ne coûte rien dans la cartouche : les nombres deviennent des instructions, exécutées une fois au démarrage.

Quand toutes les cases ont la même taille et la même position de point d'ancrage, `define_region_matrix` est la boucle déjà écrite. Le jeu de tuiles et la police l'utilisent :

```c
void define_tile_regions( void )
{
    select_texture( TEX_TILES );
    define_region_matrix( 0,                              // le premier identifiant de région
                          0, 0, 15, 15,                   // la première tuile : x min, y min, x max, y max
                          0, 0,                           // son point d'ancrage
                          4, 4,                           // 4 x 4 tuiles
                          0 );                            // pas d'espace entre elles
}
```

La tuile `n` de la grille de 4 x 4 est la région `n`, avec son point d'ancrage en haut à gauche, donc dessiner une tuile en `(column * 16, row * 16)` la place exactement dans sa case.

### Sélectionner une région, et ce qui la réinitialise

`select_region( id )` choisit la région qu'utilise le dessin suivant. La région sélectionnée est **un seul port pour toutes les textures**, et plusieurs utilitaires la changent dans votre dos :

- `print_at` sélectionne la texture -1 et une région par caractère, et ne restaure que la **texture**, pas la région.
- N'importe quel utilitaire à vous qui dessine autre chose (un rectangle, une tuile) sélectionne sa propre région.

Donc **sélectionnez de nouveau la texture et la région avant chaque dessin**. Les appels coûtent quelques cycles chacun, et des heures de perplexité ne valent pas l'économie. `hotspot.c` en donne un bon exemple : il dessine un réticule avec des rectangles entre le dessin simple et le dessin tourné, et le dessin tourné disparaît tant que `show` ne resélectionne pas la région (l'utilitaire de rectangle réinitialise aussi l'échelle, donc l'échelle est réglée de nouveau elle aussi).

## Dessiner

### Les quatre commandes de dessin

Il y a quatre commandes de dessin, de la moins chère à la plus chère, et une forme `_at` de chacune qui règle d'abord le point de dessin :

| Fonction | Utilise | Existe aussi sous la forme |
|---|---|---|
| `draw_region()` | le point de dessin | `draw_region_at( x, y )` |
| `draw_region_zoomed()` | le point et l'**échelle** | `draw_region_zoomed_at( x, y )` |
| `draw_region_rotated()` | le point et l'**angle** | `draw_region_rotated_at( x, y )` |
| `draw_region_rotozoomed()` | le point, l'échelle **et** l'angle | `draw_region_rotozoomed_at( x, y )` |

Les réglages qu'elles lisent viennent de `set_drawing_point( x, y )`, `set_drawing_scale( sx, sy )` et `set_drawing_angle( radians )`, avec les fonctions `get_` correspondantes. Le point est en pixels d'écran, depuis le coin supérieur gauche, avec y qui croît **vers le bas** ; l'échelle et l'angle sont des **flottants** (un argument `int` est converti) ; et une commande **ignore les réglages qu'elle n'utilise pas** : `draw_region_at` dessine à la taille naturelle et droit même si une échelle et un angle sont réglés.

### Zoom, rotation et retournement

[`transforms.c`](examples/ch07-graphics/transforms.c) dessine le même vaisseau de toutes les façons :

![Douze vaisseaux : les quatre commandes, un zoom de 2 et de 0.5, une rotation de 30 degrés, des retournements avec des échelles négatives, et une rangée qui montre quel réglage chaque commande ignore](images/ch07-transforms.png)

- **Le zoom** multiplie la largeur et la hauteur de la région, indépendamment en x et en y, **autour du point d'ancrage**. Une échelle de 2 dessine un vaisseau de 64 x 64, 0.5 un vaisseau de 16 x 16. La mise à l'échelle se fait au plus proche voisin : les pixels grossissent, sans être lissés, ce qui convient au pixel art. L'échelle peut être fractionnaire et différer en x et en y (c'est ainsi qu'une région d'un pixel devient un rectangle, [voir plus bas](#les-rectangles)).
- **La rotation** est en **radians**, et comme y croît vers le bas, un angle croissant tourne **dans le sens horaire**. `pi / 6` vaut 30 degrés (`pi` est une macro de `math.h`). La rotation se fait elle aussi autour du point d'ancrage, donc le point d'ancrage est le pivot ([voir plus haut](#le-point-dancrage)). Pour orienter quelque chose selon une direction, utilisez `atan2( dy, dx )` : avec le vaisseau dessiné pointant vers la droite, c'est son angle. L'image du vaisseau pointe vers la droite exprès, puisque l'angle 0 signifie « pas de rotation ».
- **Le retournement** est une **échelle négative** : `-1` en x fait un miroir de gauche à droite, `-1` en y de haut en bas, les deux font un demi-tour. Il retourne autour du point d'ancrage, donc un sprite retourné reste à sa place quand le point d'ancrage est au centre ; avec un point d'ancrage en haut à gauche, il se retourne *vers* la zone à gauche (ou au-dessus) du point, et vous ajustez la position. L'autre façon de faire un miroir est une région avec `min` plus grand que `max` sur cet axe ([la référence](../asmref.fr.md#textures-et-régions-du-gpu)), ce qui ne coûte rien au moment du dessin ; le signe de l'échelle est plus simple quand la direction change pendant le jeu.
- Rotation et zoom ensemble, c'est `draw_region_rotozoomed_at` après avoir réglé les deux. L'échelle est appliquée d'abord, puis la rotation.

Utilisez la **commande la moins chère qui donne l'image** : les dessins simples coûtent moins de pixels GPU que les dessins zoomés, et les zoomés moins que les tournés ([les coûts](#ce-que-coûte-chaque-commande)).

### L'animation par cycle de régions

Une animation, c'est une rangée de régions et un compteur : l'image à afficher est `first_region + ( time / frames_per_step ) % frame_count`. La pièce de la planche a huit images dans les régions `R_COIN0` à `R_COIN7`. [`anim.c`](examples/ch07-graphics/anim.c) :

```c
#define FRAMES_PER_STEP  6               // trames d'écran par image d'animation : 10 images d'animation par seconde

int step = ( elapsed / speeds[ i ] ) % COIN_FRAMES;       // une parmi trois vitesses
select_texture( TEX_SHEET );
select_region( R_COIN0 + step );
draw_region_at( 100 + i * 100, 160 );

// décalées : chaque pièce commence une image plus tard que la précédente
int step = ( elapsed / FRAMES_PER_STEP + i ) % COIN_FRAMES;
```

![Les huit images de la pièce en rangée ; les pièces en dessous montrent des images différentes à trois vitesses, et une rangée de pièces décalées les unes par rapport aux autres](images/ch07-anim.png)

Le temps, c'est le **compteur de trames, en trames** (`elapsed` est une différence de `get_frame_counter()`, comme au [chapitre 6](06-game-loop-and-timing.fr.md#des-trames-pas-des-secondes)). Le diviseur est la vitesse de l'animation : diviser par 6 montre chaque image pendant six trames d'écran, soit dix images d'animation par seconde. Un changement d'état qui relance une animation (un saut, une attaque) mémorise la trame où elle a commencé et compte à partir de là. Donner à chaque objet un *décalage* est ce qui empêche une foule de pièces identiques de tourner en parfaite synchronie.

## La couleur

Les couleurs sont des mots `0xAABBGGRR` : l'alpha dans l'octet de poids fort, puis le bleu, le vert, le rouge ([format des couleurs](../asmref.fr.md#format-binaire-des-couleurs-du-gpu)), ce qui explique que le rouge soit `0xFF0000FF`. `video.h` fournit `color_white`, `color_red`, `color_black` et une douzaine d'autres, `make_color_rgb( r, g, b )` et `make_color_rgba( r, g, b, a )` (de 0 à 255 chacun), `make_gray( v )` et `get_color_red()` et ses semblables pour décomposer une couleur. `clear_screen( color )` peint tout l'écran d'une couleur.

### Teinte et fondu : la couleur de multiplication

`set_multiply_color( color )` multiplie chaque pixel que dessine le GPU par cette couleur, canal par canal, **y compris l'alpha**. Le blanc (`0xFFFFFFFF`, la valeur par défaut) ne change rien, c'est donc la valeur à restaurer. L'effet :

- une **teinte** : multipliez par du rouge et seul le rouge de l'image subsiste ; un seul sprite blanc peut être dessiné dans n'importe quelle couleur (c'est ainsi qu'est peinte la texture de police [plus bas](#une-police-à-vous), et la raison pour laquelle elle est dessinée en blanc) ;
- un **assombrissement** : un gris (`make_gray( 128 )`) divise chaque canal par deux ;
- le **fondu et la translucidité** : un alpha inférieur à 255 (`0x80FFFFFF`) dessine le sprite à moitié transparent.

```c
set_multiply_color( color );
set_drawing_scale( 2, 2 );
draw_region_zoomed_at( x, y );
set_multiply_color( color_white );       // le dessin suivant attend la valeur neutre
```

### Les modes de mélange

Le **mode de mélange** dit comment un pixel dessiné se combine avec le pixel déjà présent à l'écran ([les formules](../asmref.fr.md#mélange)). `set_blending_mode` prend l'une de trois constantes, et le mode reste jusqu'à ce que vous le changiez :

| Mode | Résultat | Usage |
|---|---|---|
| `blending_alpha` (par défaut) | la source par-dessus l'écran, selon son alpha | sprites ordinaires, panneaux translucides |
| `blending_add` | l'écran **plus** la source | la lumière : halos, flashs, feu, lasers |
| `blending_subtract` | l'écran **moins** la source | ombres, assombrissement, effets négatifs |

[`color.c`](examples/ch07-graphics/color.c) montre la couleur de multiplication (en haut) et le même halo orange dessiné dans chaque mode sur trois bandes de luminosité différente (au milieu) :

![En haut : un vaisseau en blanc, rouge, vert, gris sombre et à moitié transparent sur une bande rouge. Au milieu : un halo orange dessiné en alpha, en addition et en soustraction sur trois bandes. En bas : des rectangles pleins, translucides et en contour](images/ch07-color.png)

L'addition éclaircit et sature au blanc ; la soustraction creuse un trou sombre (dans la bande bleue, elle retire l'*orange*, laissant la partie bleue plus profonde). Remettez toujours le mode à `blending_alpha` après l'effet, comme le fait `glow_in` : un `blending_add` oublié fait briller tout ce qui suit.

> [!WARNING]
> `clear_screen` est un rectangle plein écran dessiné avec le mode de mélange *actif*. Avec une couleur d'effacement translucide, ou avec l'addition ou la soustraction actives, il se mélange avec la trame précédente au lieu de la remplacer. Effacez en `blending_alpha` avec une couleur opaque, sauf si vous voulez cette traînée.

### Les rectangles

Il n'existe pas de commande « remplir un rectangle ». Vous en fabriquez un à partir d'une région : une **région d'un pixel** (le `R_PIXEL` de la planche est un pixel blanc à l'intérieur de la boîte blanche), **étirée** à la taille du rectangle avec le zoom et peinte avec la couleur de multiplication. Voici tout l'utilitaire, tiré de `gfx.h` :

```c
void fill_rect( int x, int y, int w, int h, int color )
{
    select_texture( TEX_SHEET );
    select_region( R_PIXEL );
    set_multiply_color( color );
    set_drawing_scale( w, h );
    draw_region_zoomed_at( x, y );

    // laisser le GPU dans l'état où tout le monde s'attend à le trouver
    set_multiply_color( color_white );
    set_drawing_scale( 1, 1 );
}
```

Le point d'ancrage du pixel est son coin supérieur gauche, donc `(x, y)` est le coin supérieur gauche du rectangle. Tout alpha dans la couleur donne un panneau translucide, et les cadres et les lignes sont quelques rectangles fins (`frame_rect` en fait quatre). Comme l'utilitaire restaure l'échelle et la couleur, on peut l'appeler n'importe où ; il change bien la texture et la région sélectionnées, comme tout utilitaire de dessin.

> [!TIP]
> Une cartouche sans texture à elle peut quand même dessiner des rectangles : la texture du BIOS (`-1`) en a déjà un. Sa région **256** est un unique pixel blanc, à côté des 256 caractères de la police (régions 0 à 255). `select_texture( -1 ); select_region( 256 );` à la place des deux premières lignes de `fill_rect` donne les mêmes rectangles, et continue de fonctionner dans un programme qui n'a pas encore de planche de sprites. Le BIOS définit cette région au démarrage ; laissez-la telle quelle, car d'autre code (ou une bibliothèque) peut compter dessus.

## Le texte

### La police du BIOS

Le texte n'a besoin d'aucune ressource. La texture du BIOS (-1) contient une police dont **le numéro de région est le code du caractère**, chaque glyphe faisant **10 x 20 pixels**, déjà définie quand votre cartouche démarre ([texte du BIOS](../asmref.fr.md#texte-du-bios)). `print_at( x, y, text )` de `video.h` n'est que cela : elle sélectionne la texture -1, dessine une région par caractère en avançant x de `bios_character_width` (10), commence une nouvelle ligne à un `'\n'` (y avance de `bios_character_height`, 20), et resélectionne la texture précédente. Il y a aussi `print( text )`, qui affiche au point de dessin courant.

Les caractères 32 à 126 sont l'ASCII ; les autres sont des lettres accentuées et des symboles. [`text.c`](examples/ch07-graphics/text.c) dessine chaque glyphe de la police sur sa droite :

![La table de la police du BIOS à droite ; à gauche, print_at avec un saut de ligne, des nombres, du texte centré et agrandi et la texture de police en trois couleurs](images/ch07-text.png)

`print_at` coûte un dessin par caractère, environ 60 à 80 cycles CPU chacun et 200 pixels GPU chacun (10 x 20), donc un écran plein de texte n'est pas gratuit (le [chapitre 6](06-game-loop-and-timing.fr.md#mesurer-avec-le-compteur-de-cycles) l'a mesuré). Le texte est dessiné avec la couleur de multiplication courante, donc `set_multiply_color` avant `print_at` le colore, et les glyphes du BIOS sont blancs sur fond transparent, si bien que la teinte est exacte.

### Nombres, centrage et agrandissement

`print_at` affiche des chaînes. Pour afficher un nombre, fabriquez d'abord une chaîne avec `itoa( value, buffer, base )` du `string.h` d'origine (base 2 à 16 ; seule la base 10 est signée ; **aucune vérification de la taille du tampon**, donnez-lui donc 16 mots, assez pour n'importe quel nombre de 32 bits et un signe) :

```c
int score = 12450;
char number[ 16 ];
itoa( score, number, 10 );
print_at( 8, 56, "Score: " );
print_at( 8 + 7 * bios_character_width, 56, number );     // après les 7 caractères de l'étiquette
itoa( score, number, 16 );                                 // base 16 : 30A2
```

`draw_int( x, y, label, value )`, du `hud.h` du chapitre 6, joint une étiquette et un nombre avec `strcpy`, `itoa` et `strcat` pour le cas courant. Comme la police est **à chasse fixe**, la mise en page est de l'arithmétique : une chaîne de `n` caractères fait `n * 10` pixels de large, et cela donne le **texte centré**, tiré de `gfx.h` :

```c
void print_centered( int y, char* text )
{
    int x = ( screen_width - strlen( text ) * bios_character_width ) / 2;
    print_at( x, y, text );
}
```

(Pour du texte avec des `'\n'`, centrez chaque ligne vous-même.) Un texte plus grand, ce sont les mêmes glyphes dessinés **zoomés** : sélectionnez la région de chaque caractère et appelez `draw_region_zoomed_at`, en avançant de `10 * scale`. `print_scaled( x, y, text, scale )` de `gfx.h` le fait ; une échelle entière garde les pixels carrés, et chaque glyphe coûte autant qu'un dessin zoomé.

### Une police à vous

Une police est une planche dont les régions sont des glyphes, et « afficher » est la boucle de dessin de `print_at` avec votre texture. Le `font.png` de ce chapitre contient 42 glyphes (chiffres, majuscules, `: - + ! .`) de 16 x 24 pixels sur une grille de 14 colonnes, dans l'ordre de la chaîne `FONT_CHARS` ; `define_region_matrix` crée les régions, et **l'indice d'un caractère dans cette chaîne est sa région** :

```c
#define FONT_CHARS   "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ:-+!."
#define FONT_ADVANCE 16

// la région d'un caractère dans la texture de police : son indice dans FONT_CHARS, ou -1 si la police ne l'a pas
int font_region( char c )
{
    char chars[] = FONT_CHARS;
    for( int i = 0; chars[ i ] != 0; i++ )
        if( chars[ i ] == c )
            return i;
    return -1;
}

// du texte dans la texture de police (majuscules, chiffres et : - + ! . seulement) ; un espace ou un caractère inconnu laisse un blanc
void font_text( int x, int y, char* text, int color )
{
    select_texture( TEX_FONT );
    set_multiply_color( color );
    while( *text )
    {
        int region = font_region( *text );
        if( region >= 0 )
        {
            select_region( region );
            draw_region_at( x, y );
        }
        x += FONT_ADVANCE;
        text++;
    }
    set_multiply_color( color_white );
}
```

Passer par une chaîne garde le fichier de police et le code en accord : pour ajouter un glyphe, ajoutez-le au PNG et à la chaîne. Les glyphes sont peints en blanc, donc l'argument de couleur les teinte (les trois lignes colorées de la capture sont une seule police). Cette police est elle aussi à chasse fixe ; une police proportionnelle a besoin d'une table de largeurs par glyphe, un tableau indexé par la région. Les nombres utilisent de nouveau `itoa` (`font_number`).

## Ordre de dessin et couches

Il n'y a ni tampon de profondeur ni tri : **la dernière chose dessinée est au-dessus.** L'ordre de vos appels de dessin *est* la superposition des couches. [`layers.c`](examples/ch07-graphics/layers.c) dessine trois carrés dans deux ordres, et une petite scène en couches :

![Trois carrés qui se chevauchent dessinés rouge, vert, bleu, puis bleu, vert, rouge ; et une scène de tuiles de sol, une pièce, un vaisseau, un halo additif et une barre d'interface translucide](images/ch07-layers.png)

La scène suit l'ordre habituel, de l'arrière vers l'avant : **arrière-plan** (l'effacement ou une carte de tuiles), **objets au sol**, **personnages**, **effets** (halos, en `blending_add`), **interface** (texte et panneaux, pour que rien ne les recouvre). Gardez `draw()` structurée ainsi, une fonction par couche, et les bogues de superposition se corrigent en une ligne. Quand des objets doivent se chevaucher selon une profondeur qui change (un personnage passe derrière un arbre), triez la *table* par y avant de dessiner, ou dessinez en deux passes.

## Les sprites comme structures et tableaux

Un jeu a beaucoup de choses à dessiner, chacune avec le même genre de données : une position, une région, une taille, un angle, une couleur. En C, c'est **une structure et un tableau de structures**, l'organisation que recommande le [chapitre 5](05-c-on-vircon32.fr.md#structures-et-tableaux) : les boucles de mise à jour et de dessin sont de simples boucles `for` sur la table, et le coût par sprite est de quelques mots. `sprite.h` :

```c
// tout ce qu'il faut pour dessiner une chose et la déplacer : où, quelle région, quelle taille, quelle rotation, quelle couleur
typedef struct
{
    int   x, y;               // le point de dessin, en pixels
    int   vx, vy;             // vitesse, en pixels par trame
    int   region;             // région de TEX_SHEET ; pour les sprites animés, la première image
    int   frames;             // 1 pour une image fixe, sinon le nombre de régions consécutives à parcourir
    int   step_frames;        // trames d'écran par image d'animation
    float scale;              // 1.0 est la taille naturelle ; négatif retourne
    float angle;              // radians, sens horaire
    float spin;               // variation de l'angle par trame
    int   color;              // couleur de multiplication
    int   visible;            // 0 fait sauter le sprite
} Sprite;

#define MAX_SPRITES 64

Sprite sprites[ MAX_SPRITES ];
int    sprite_count = 0;
```

`add_sprite( x, y, region, frames )` remplit l'emplacement suivant avec des valeurs par défaut (échelle 1, angle 0, blanc) et renvoie son indice ; `move_sprite( s )` ajoute la vitesse à la position et la rotation à l'angle. La fonction de dessin choisit l'image d'animation en fonction du temps et la **commande la moins chère** pour ce dont le sprite a besoin :

```c
void draw_sprite( Sprite* s, int now )
{
    if( !s->visible )
        return;

    int region = s->region;
    if( s->frames > 1 )
        region += ( now / s->step_frames ) % s->frames;

    select_texture( TEX_SHEET );
    select_region( region );
    set_multiply_color( s->color );

    int turned = ( s->angle != 0 );
    int sized  = ( s->scale != 1 );
    set_drawing_scale( s->scale, s->scale );
    set_drawing_angle( s->angle );

    if( turned && sized ) draw_region_rotozoomed_at( s->x, s->y );
    else if( turned )     draw_region_rotated_at( s->x, s->y );
    else if( sized )      draw_region_zoomed_at( s->x, s->y );
    else                  draw_region_at( s->x, s->y );

    set_multiply_color( color_white );
}
```

Elle reçoit un **pointeur** vers l'entrée de la table (`Sprite* s`), donc rien n'est copié, et elle règle *chaque* réglage dont elle a besoin, donc elle fonctionne quoi qu'ait laissé le dessin précédent. [`sprites.c`](examples/ch07-graphics/sprites.c) remplit la table avec douze pièces qui rebondissent et deux flèches, et sa boucle a la forme de tout jeu :

```c
for( int i = 0; i < sprite_count; i++ )         // mise à jour
    move_sprite( &sprites[ i ] );
...
clear_screen( make_color_rgb( 20, 24, 40 ) );   // dessin
for( int i = 0; i < sprite_count; i++ )
    draw_sprite( &sprites[ i ], now );
```

![Douze pièces dans différentes images d'animation et deux flèches qui tournent, l'une agrandie, l'une jaune et l'une cyan](images/ch07-sprites.png)

> [!WARNING]
> Ne nommez pas un champ de structure `frame_time` : `time.h` le définit comme une **macro** (une trame en secondes), et la déclaration du champ échoue avec un déroutant « declaration does not declare anything ». La structure ci-dessus utilise `step_frames`. Il en va de même pour `frames_per_second` et les noms de `video.h` comme `screen_width`.

## Le budget de pixels

Le GPU ne dessine pas un nombre illimité de pixels par trame. Il a un **budget de neuf écrans** : 9 x 640 x 360 = **2 073 600 pixels** par trame, rechargé à chaque début de trame ([la référence](../asmref.fr.md#budget-de-pixels-du-gpu)). Chaque commande y puise, et quand il atteint zéro, **ce dessin et tous les dessins suivants de la trame sont abandonnés** : rien n'est dessiné, rien n'est signalé au programme, et il manque simplement ces éléments à l'image.

### Ce que coûte chaque commande

| Commande | Coût en pixels |
|---|---|
| un dessin | la largeur x la hauteur de la région (rognées à la taille de l'écran) |
| un dessin **zoomé** | la taille *mise à l'échelle*, multipliée par 1.15 |
| un dessin **tourné** | la taille, multipliée par 1.25 |
| **rotozoomé** | la taille mise à l'échelle, multipliée par 1.40 |
| `clear_screen` | un demi-écran : **115 200** |

Le coût correspond à la taille de la région, **qu'elle soit à l'écran ou non** : un sprite très loin hors de l'image paie quand même, donc ne dessinez pas ce dont vous voyez que c'est hors écran. Quelques chiffres : un glyphe du BIOS fait 200 pixels, une pièce de 32 x 32 en fait 1 024, une tuile de 16 x 16 en fait 256, donc une carte complète de 40 x 23 tuiles coûte 235 520, 11 % du budget. Un rectangle de 160 x 160 dessiné avec la région d'un pixel étirée coûte 160 x 160 x 1,15 = **29 440**, et un rectangle plein écran 265 000 : **ce qui coûte cher, ce sont les grandes choses**, les grands rectangles, les grands sprites zoomés et les couches plein écran. Un jeu de petits sprites manque de cycles CPU bien avant de manquer de pixels ; un jeu avec beaucoup de couches plein écran ou de grands panneaux translucides peut manquer de pixels en premier.

### Le mesurer et le dépasser

`video.h` n'a pas de fonction pour le budget restant, mais c'est un seul port, `GPU_RemainingPixels`, et une fonction qui le lit est un bloc `asm` d'une ligne comme ceux de `video.h` (tiré de `gfx.h`) :

```c
// les pixels que le GPU peut encore dessiner pendant cette trame (-1 une fois épuisés) : une lecture de GPU_RemainingPixels
int get_remaining_pixels( void )
{
    asm
    {
        "in R0, GPU_RemainingPixels"
    }
}
```

[`budget.c`](examples/ch07-graphics/budget.c) dessine `count` rectangles translucides de 160 x 160 (HAUT et BAS changent `count`) après un effacement, lit les pixels restants, puis dessine son interface **en dernier**. Avec 60 rectangles, le coût attendu est de 115 200 pour l'effacement plus 60 x 29 440, soit 1 881 600, et le GPU est d'accord au pixel près :

![budget.c avec 60 rectangles : l'interface indique un coût attendu de 1881600 et 192000 pixels restants](images/ch07-budget-ok.png)

2 073 600 - 1 881 600 = 192 000 restants. Quinze appuis sur HAUT plus tard, 75 rectangles demandent plus qu'il n'y en a :

![budget.c avec 75 rectangles : le panneau de texte a disparu, et les derniers rectangles manquent](images/ch07-budget-over.png)

L'interface a disparu : c'étaient les derniers dessins, donc ce sont eux qui ont été abandonnés. Rien ne l'a signalé, et le décompte de cycles du programme lui-même n'est pas affecté. De l'extérieur, **`v32orun -g` signale les dessins abandonnés** : la ligne `STATUS` se termine par `gpu_dropped=`, et indique quand cela a commencé :

```sh
$ v32orun --bios StandardBios.v32 --cart bin/budget.v32 -f 400 -g -p "300:Up=1;301:Up=-1;304:Up=1;305:Up=-1;..." | grep ^STATUS
STATUS FRAMES_EXHAUSTED frames=400 cycles=2483831 ip=20000390 overruns=0 gpu_dropped=7228 (in 83 frames, first F317: over the GPU's 9-screen pixel budget)
```

L'exécution avec 60 rectangles et sans appui se termine par `gpu_dropped=0`, tout comme tous les autres programmes de ce chapitre. `-g` journalise aussi chaque commande GPU avec le rectangle calculé, ce qui aide pour la question « qu'a dessiné la trame N » :

```text
F300 GPU ClearScreen color=FF141414
F300 GPU DrawZoomed tex=0 reg=12 pt=(0,0) sx=160 sy=160 ang=0 mul=5AC82828 blend=20 src=(70,70)-(70,70) hot=(70,70) SCREEN=(0.00,0.00 160.00x160.00)
```

Dans un jeu, le remède est le tableau des coûts : des dessins moins nombreux ou plus petits, pas de dessin de ce qui est hors écran, un effacement-redessin plus petit (une carte de tuiles qui remplit l'écran n'a pas besoin de `clear_screen`, ce qui économise 115 200), et **dessinez les choses importantes d'abord**, pour que, quand le budget lâche, ce qui est perdu soit une décoration et non l'interface. `get_remaining_pixels()` lu à la fin d'une trame pendant le développement montre à quel point vous en êtes proche.

## Une démo complète : coins

[`demo.c`](examples/ch07-graphics/demo.c) assemble le chapitre : un arrière-plan en carte de tuiles calculé par un hachage (sans données de carte), une table de sprites (un vaisseau agrandi 1,5 fois qui **se tourne dans la direction où il vole** grâce à `atan2`, dix pièces qui tournent de façon décalée), un flash additif là où une pièce est ramassée, un panneau d'interface translucide, le score dans la texture de police et une indication dans la police du BIOS. La croix directionnelle pilote le vaisseau (le [chapitre 8](08-input.fr.md) traite correctement des entrées). Le cœur du programme :

```c
void draw( int now )
{
    draw_map();                                              // le sol : pas besoin d'effacer

    for( int i = SHIP + 1; i <= COINS; i++ )                 // les objets au sol
        draw_sprite( &sprites[ i ], now );
    draw_sprite( &sprites[ SHIP ], now );                    // le vaisseau au-dessus des pièces

    if( flash > 0 )                                          // effets : un halo additif
    {
        set_blending_mode( blending_add );
        select_texture( TEX_SHEET );
        select_region( R_GLOW );
        set_multiply_color( make_color_rgb( 255, 220, 120 ) );
        set_drawing_scale( 3 + flash * 0.2, 3 + flash * 0.2 );
        draw_region_zoomed_at( flash_x, flash_y );
        set_multiply_color( color_white );
        set_drawing_scale( 1, 1 );
        set_blending_mode( blending_alpha );
        flash--;
    }

    // l'interface : un panneau translucide, le score dans la texture de police, une indication dans la police du BIOS
    fill_rect( 0, 0, screen_width, 34, make_color_rgba( 0, 0, 0, 150 ) );
    font_text( 8, 5, "SCORE", color_white );
    font_number( 8 + 6 * FONT_ADVANCE, 5, score, color_yellow );
    print_at( screen_width - 21 * bios_character_width - 8, 8, "D-pad: fly over coins" );
}
```

![La démo coins : un terrain en carte de tuiles avec de l'eau en bas à gauche, des pièces qui tournent, le vaisseau pointant vers la droite, et une barre d'interface avec le score](images/ch07-demo.png)

Compilez-la et lancez-la comme toujours :

```sh
$ python3 make_assets.py
$ v32cc demo.c -o obj/demo.asm --rom-xml obj/demo.xml && ./Make.sh
```

Une trame de la démo coûte environ **73 700 cycles CPU** (29 % de 250 000, mesuré avec `v32orun -b`) et émet environ 960 commandes de dessin, presque toutes des tuiles, ce qui explique pourquoi une carte entièrement redessinée à chaque trame est la première chose à optimiser dans un jeu plus gros : ne dessinez que les tuiles à l'écran (celle-ci remplit l'écran), ou construisez la carte à partir de régions moins nombreuses et plus grandes. Côté GPU, on est à l'aise : 920 tuiles x 256 = 235 520 pixels, quelques sprites et un panneau, environ 13 % du budget, et `gpu_dropped=0`.

## Pièges courants

- **Un réglage resté en place.** La couleur de multiplication, l'échelle, l'angle, le mode de mélange, la texture et la région persistent. Un utilitaire qui en change un doit le restaurer, ou chaque dessin doit régler ce dont il a besoin ([`draw_sprite`](#les-sprites-comme-structures-et-tableaux) les règle tous). Symptômes : tout est teinté, tout est énorme, tout tourne, tout brille.
- **Dessiner avec une région non définie.** Une région de cartouche n'a pas de contenu tant que vous ne l'avez pas définie : un `define_all_regions()` oublié ne dessine rien, ou des déchets. La police du BIOS fait exception.
- **Sélectionner la région avant la texture.** Le port de région est global, et c'est la texture qui décide quelle table il indexe. Toujours : texture, région, dessin.
- **Un utilitaire qui a changé la région.** `print_at` et tous les utilitaires de dessin sélectionnent des régions. Resélectionnez avant le dessin suivant.
- **Oublier ce que signifie le point d'ancrage.** Un sprite « décalé de la moitié de sa taille » a un point d'ancrage en haut à gauche là où vous vouliez le centre ; un sprite qui balance quand il tourne a son point d'ancrage décentré.
- **Un point d'ancrage dans les mauvaises coordonnées.** Le point d'ancrage de `define_region` est en pixels de *texture*, pas relatif à la région : une région en `(32, 64)` avec un point d'ancrage `(16, 16)` a son point d'ancrage loin en dehors d'elle.
- **Ne pas effacer.** L'image précédente a disparu, et une trame qui n'efface pas et dessine moins montre ce que le GPU gardait d'avant. Effacez d'abord, ou couvrez tout l'écran.
- **Une interface abandonnée.** Si les dernières choses à l'écran disparaissent, vérifiez le budget : `v32orun -g` et `gpu_dropped`.
- **Les dessins hors écran coûtent des pixels.** Sautez-les dans votre propre code.
- **Des noms qui sont des macros.** `frame_time`, `pi`, `screen_width` et les autres `#define` des en-têtes ne peuvent pas être des noms de champs ou de variables.

## Résumé

- Le GPU reçoit des **commandes** ; il n'y a pas de framebuffer. Ses réglages sont des ports persistants, écrits par les fonctions de `video.h`.
- Les **textures** (jusqu'à 1024 x 1024, de n'importe quelle taille, 256 au maximum) viennent de PNG via les indications `#texture`, qui définissent aussi les macros d'indice ; la texture -1 est la texture du BIOS avec la police.
- Une **région** est un rectangle d'une texture et un **point d'ancrage** ; le point d'ancrage est la position et le pivot. Définissez les régions d'une planche dans une boucle, nommez-les avec un enum, utilisez `define_region_matrix` pour les grilles uniformes.
- Le dessin : `draw_region_at`, `_zoomed_at`, `_rotated_at`, `_rotozoomed_at` ; une échelle négative retourne ; les angles sont en radians, dans le sens horaire. Parcourez des régions avec un compteur de trames pour animer.
- `set_multiply_color` teinte et estompe ; `blending_alpha`, `_add`, `_subtract` se combinent avec l'écran ; une région d'un pixel étirée fait n'importe quel rectangle.
- Le texte, ce sont des régions : `print_at` avec la police du BIOS de 10 x 20, `itoa` pour les nombres, votre propre police sous forme de texture associée à une chaîne.
- L'ordre de dessin est la superposition des couches. **Une structure et un tableau** avec un seul `draw_sprite`, c'est la forme d'une table d'objets.
- Le GPU dépense **2 073 600 pixels par trame**, un effacement 115 200 ; les dessins en trop sont abandonnés en silence, et `v32orun -g` signale `gpu_dropped`.

Ensuite, le [chapitre 8](08-input.fr.md) lit la manette qui fait bouger ces images.

---

← [6. Boucle de jeu et timing](06-game-loop-and-timing.fr.md) · [Index](README.fr.md) · [8. Les entrées](08-input.fr.md) →
