[English](12-tutorial-scroller.md) | [Español](12-tutorial-scroller.es.md) | **Français**

# Tutoriel : un jeu de tir à défilement horizontal

Voici le troisième jeu, et le plus gros : *Starfall*, un petit jeu de tir horizontal.
Un vaisseau survole un terrain qui défile devant deux couches de parallaxe, et
abat des drones qui serpentent dans les airs et des chars postés au
sol qui ripostent. Il a une caméra, des cartes de tuiles, des réserves d'objets, de la musique et
des effets sonores, un écran titre, une pause, deux niveaux et un écran de fin, et
ses données de niveau sont allouées et libérées avec des **arènes**.

![L'écran titre](images/ch12-title.png)

**C'est le même jeu dans chaque série.** Les tutoriels de scroller de ce
dépôt (ici, [C++](../v32cxx/15-tutorial-scroller.fr.md),
[C](../v32cc/12-tutorial-scroller.fr.md) et
[assembleur](../v32as/13-tutorial-scroller.fr.md)) sont écrits dans le style
que suggère chaque langage, mais ils construisent un seul jeu, et [starfall.md](../starfall.fr.md)
est le cahier des charges auquel ils se conforment : les écrans, les vitesses, les points de vie,
les boîtes de collision, la taille des réserves, les deux tables de vagues, les volumes sonores. Quand ce
chapitre parle de « la spécification », il désigne cette page. Les graphismes et les sons sont
les *mêmes fichiers* que dans la version C++ : `make_assets.py` est ici celui du C++
avec les générateurs pour Lua, et les fichiers PNG et WAV qu'il écrit sont identiques octet
pour octet à ceux du C++ (vérifié avec `cmp`).

Ce qui est propre à v32lua, c'est le *comment* : le vaisseau et les écrans sont de simples
variables et fonctions, les ennemis vivent dans des **réserves d'enregistrements alloués
une seule fois**, les cartes de tuiles sont des fichiers CSV `--#tilemap`, et le programme est
écrit avec `main()` pour que les données d'un niveau puissent vivre dans des variables locales
et dans une **arène**. Le jeu terminé est
[`examples/scroller/scroller.lua`](examples/scroller/scroller.lua) ; chaque
étape ci-dessous est un programme complet dans
[`examples/scroller/steps/`](examples/scroller/steps/). Lisez d'abord
[Pong](10-tutorial-pong.fr.md) et [Snake](11-tutorial-snake.fr.md) ; la
question de l'allocation de
[l'étape 7 de Snake](11-tutorial-snake.fr.md#étape-7--score-vitesse-et-la-question-de-lallocation)
est celle à laquelle ce chapitre répond.

> [!NOTE]
> Tout ce qui suit a été compilé avec v32lua `20270101-release` (chaque étape et
> le jeu terminé compilent sans avertissement, y compris avec `--gc-check`) et
> exécuté dans v32sim `20270101-release` avec des entrées scriptées : les captures d'écran et
> les mesures proviennent de ces exécutions. Le son n'a pas été écouté ;
> ce qui en est dit provient du code et de l'activité du SPU
> que compte v32sim.

## Sommaire

- [Le plan](#le-plan)
- [Étape 1 : deux textures, et des régions tirées d'une table](#étape-1--deux-textures-et-des-régions-tirées-dune-table)
- [Étape 2 : une caméra et des couches de parallaxe](#étape-2--une-caméra-et-des-couches-de-parallaxe)
- [Étape 3 : le terrain à partir de cartes de tuiles](#étape-3--le-terrain-à-partir-de-cartes-de-tuiles)
- [Étape 4 : le vaisseau](#étape-4--le-vaisseau)
- [Étape 5 : les tirs, et pourquoi ils vivent dans une réserve](#étape-5--les-tirs-et-pourquoi-ils-vivent-dans-une-réserve)
- [Étape 6 : drones, vagues et collisions](#étape-6--drones-vagues-et-collisions)
- [Étape 7 : les chars, et pourquoi leur y vient de la carte](#étape-7--les-chars-et-pourquoi-leur-y-vient-de-la-carte)
- [Étape 8 : effets sonores et musique](#étape-8--effets-sonores-et-musique)
- [Étape 9 : écrans, niveaux, et un tas que l'on peut réinitialiser](#étape-9--écrans-niveaux-et-un-tas-que-lon-peut-réinitialiser)
- [Le vérifier par rapport à la spécification](#le-vérifier-par-rapport-à-la-spécification)
- [Le listing complet](#le-listing-complet)
- [Compilez-le](#compilez-le)
- [Idées pour aller plus loin](#idées-pour-aller-plus-loin)

## Le plan

**Les coordonnées.** La carte fait 100 colonnes de 40 pixels, soit 4 000 pixels de large
et 360 de haut ; l'écran en montre 640. Tout ce qui existe a une
position dans le **monde**. La **caméra** est le x du monde du bord gauche de l'écran,
et elle augmente de la vitesse de défilement du niveau à chaque trame (1,5 au niveau 1,
2,0 au niveau 2) jusqu'à atteindre `END_X = 4000 - 640 = 3360` :

```text
 world x:   0                                  camera      camera+640      4000
            |--------------------------------[=== screen ===]-----------------|
            screen_x = world_x - camera
```

Seul le *dessin* fait la conversion, avec une soustraction. Le vaisseau vit lui aussi dans les
coordonnées du monde : à chaque trame, il ajoute la vitesse de la caméra à son propre
mouvement, si bien qu'il suit le mouvement, et le joueur le déplace *par-dessus* le
défilement. Il n'y a pas de défilement vertical : un y du monde est donc un y de l'écran.
Les positions des objets sont leurs **centres**, et le point d'ancrage de chaque sprite est
son centre : `spr(region, x, y)` place donc le milieu de l'image en
`(x, y)`.

**Les fichiers.**

| Fichier | Ce que c'est |
|---|---|
| `assets/sheet.png` | 256 x 256 : tuiles de terrain, vaisseau, drone, char, tirs, images d'explosion, icône de vie |
| `assets/backdrop.png` | 640 x 500 : les étoiles et les montagnes |
| `assets/layout.lua` | *généré* : les numéros de région (`REG_SHIP`, ...) et les rectangles des régions |
| `assets/terrain1.csv`, `terrain2.csv` | *généré* : les deux cartes de tuiles, 9 lignes de 100 identifiants de tuile |
| `assets/theme.wav`, `shoot.wav`, `boom.wav`, `hurt.wav`, `clear.wav` | le son |
| `make_assets.py` | régénère tout ce qui précède (bibliothèque standard de Python 3 uniquement) |
| `scroller.lua` | le jeu |
| `steps/src/scroller.lua`, `steps/make_steps.py`, `steps/step1` ... `step8` | les étapes (voir [Compilez-le](#compilez-le)) |

**La forme du programme.** Trois écrans, chacun une fonction avec sa propre
boucle de trames qui renvoie l'écran suivant, et, dans l'écran de jeu, un niveau
qui est une courte suite de phases :

```mermaid
stateDiagram-v2
    [*] --> Title
    Title --> Play: START ou A
    Play --> Play: niveau 1 terminé, le niveau 2 commence
    Play --> End: niveau 2 terminé (YOU WIN), ou dernière vie perdue (GAME OVER)
    End --> Title: START
```

```mermaid
stateDiagram-v2
    [*] --> Playing
    Playing --> Cleared: la caméra atteint la fin de la carte
    Playing --> Lost: la dernière vie est perdue
    Cleared --> [*]: après 180 trames
    Lost --> [*]: après 150 trames
```

et une trame d'un niveau suit toujours la même séquence (l'« ordre de
jeu » de la spécification) : lire la manette ; si START a été pressé, basculer la pause ; déplacer la caméra ;
lancer les vagues dont le moment est venu ; mettre à jour le vaisseau, les chars, les drones, les tirs, les tirs
ennemis et les explosions ; tester les collisions ; effacer l'écran et dessiner de l'arrière vers l'avant.

**Des enregistrements, pas des tableaux parallèles.** Snake et la première version de ce
chapitre gardaient chaque champ d'une réserve dans un tableau à part (`b_x`, `b_y`,
...). Ici, chaque réserve est un tableau de petites tables, une par emplacement :
`drones[i].x`. Cela se lit bien mieux, et cela ne coûte rien de plus à
l'exécution : lire un champ comme `d.x` se compile en une recherche de hachage intégrée en ligne d'environ
vingt instructions, à peu près ce que coûte un indice de tableau `t[i]`. Ce qui
compte, c'est que les tables sont créées **une seule fois**, dans `init()`, et qu'à partir de là
on n'y écrit plus que des nombres et des booléens.

## Étape 1 : deux textures, et des régions tirées d'une table

Deux fichiers PNG, deux indications `--#texture` (et, à partir de l'étape suivante, d'autres
indications pour ce dont le programme a besoin) :

```lua
--#title "Starfall"
--#version "1.0"
--#texture SHEET    "../../assets/sheet.png"
--#texture BACKDROP "../../assets/backdrop.png"
--#include "../../assets/layout.lua"
```

`SHEET` devient la texture 0 et `BACKDROP` la texture 1. **Les numéros de région appartiennent
à une texture** : la région 1 de `SHEET` est la tuile d'herbe, la région 1 de
`BACKDROP` est le champ d'étoiles. `ioports.gpu.texture` sélectionne la texture
à laquelle se rapportent les définitions de régions *et* les appels à `spr()`.

Les rectangles des régions sont générés par `make_assets.py` à côté des
images, dans `assets/layout.lua`, que le programme intègre avec
`--#include` (voir le [chapitre 15](15-libraries-and-structure.fr.md)). Les images
et les numéros ne peuvent pas se désynchroniser :

```lua
REG_GRASS = 1
REG_DIRT = 2
REG_ROCK = 3
REG_SHIP = 4          -- première de 3 images
REG_DRONE = 7         -- première de 2 images
REG_TANK = 9          -- première de 2 images
REG_SHOT = 11
REG_ENEMY_SHOT = 12
REG_BOOM = 13         -- première de 5 images
REG_LIFE = 18

REG_STARS = 1
REG_MOUNTAINS = 2
```

```lua
-- SHEET_REGIONS : groupes de sept nombres : région, x, y, largeur, hauteur, point d'ancrage x, point d'ancrage y
-- (le point d'ancrage est relatif au coin supérieur gauche de la région)
SHEET_REGIONS = {
     1,   0,   0,  40,  40,  0,  0,   -- Herbe
     2,  40,   0,  40,  40,  0,  0,   -- Terre
     3,  80,   0,  40,  40,  0,  0,   -- Roche
    ...
}
```

Chaque groupe de sept nombres est une région : numéro, x, y, largeur, hauteur et
le **point d'ancrage**, donné relativement au coin de la région. Les tuiles de terrain
ont leur point d'ancrage au coin supérieur gauche (une tuile est donc dessinée *à partir de* son
coin) et chaque sprite l'a en son milieu. Une seule fonction parcourt une table :

```lua
-- Définir les régions du GPU de la texture sélectionnée à partir d'une liste de groupes de
-- sept nombres : id, x, y, largeur, hauteur, point d'ancrage x, point d'ancrage y.
function define_regions(list)
    for i = 1, #list, 7 do
        local x = list[i + 1]
        local y = list[i + 2]
        ioports.gpu.region = list[i]
        ioports.gpu.minX = x
        ioports.gpu.minY = y
        ioports.gpu.maxX = x + list[i + 3] - 1
        ioports.gpu.maxY = y + list[i + 4] - 1
        ioports.gpu.hotX = x + list[i + 5]      -- un point de la texture
        ioports.gpu.hotY = y + list[i + 6]
    end
end
```

Le GPU veut le point d'ancrage comme un point *de la texture*, pas relatif à la
région : la boucle ajoute donc `x` et `y`. (Écrire `minX` règle aussi le
point d'ancrage sur ce même point ; le point d'ancrage est écrit après, c'est donc lui qui l'emporte.)

```lua
function init()
    ioports.gpu.texture = SHEET
    define_regions(SHEET_REGIONS)
    ioports.gpu.texture = BACKDROP
    define_regions(BACKDROP_REGIONS)
end
```

`init()` s'exécute une fois, avant la première trame. Le programme de l'étape 1, c'est cela
plus un `game_loop()` qui dessine quelques sprites :

```lua
function game_loop()
    ioports.gpu.clear(0xFF000000)
    ioports.gpu.texture = BACKDROP
    spr(REG_STARS, 0, 0)
    spr(REG_MOUNTAINS, 0, 220)
    ioports.gpu.texture = SHEET
    spr(REG_SHIP, 100, 150)
    spr(REG_DRONE, 400, 120)
    spr(REG_TANK, 480, 200)
    spr(REG_SHOT, 200, 160)
end
```

> [!NOTE]
> `spr(region, x, y)` place le **point d'ancrage** de la région en `(x, y)`, pas son
> coin supérieur gauche (le texte de l'API le dit depuis v32lua `20261203-dev` ; il
> disait auparavant « top-left »). Avec des points d'ancrage au coin supérieur gauche (l'ancienne façon, et les
> tuiles de terrain), les deux reviennent au même ; avec des points d'ancrage centrés, non.

**Vous devriez maintenant voir** un ciel étoilé avec une lune violette, des montagnes en
bas et, immobiles dans les airs, un vaisseau, un char, un drone et un tir.

## Étape 2 : une caméra et des couches de parallaxe

La parallaxe est l'illusion de profondeur qu'on obtient quand les choses lointaines bougent plus lentement
que les choses proches. Les étoiles bougent à **0,1** fois la vitesse de la caméra et les
montagnes à **0,35** ; le sol et tout ce qui s'y trouve bougent avec la
caméra elle-même.

Chaque couche est une image de 640 pixels qui se répète. Avec
`offset = floor(camera * factor) % 640`, elle est dessinée en `-offset` et, quand
cela laisse un trou à droite (`offset > 0`), une fois de plus en `640 - offset` ;
la paire couvre toujours l'écran, et quand le décalage reboucle de 639 à 0,
l'image est la même : la boucle est donc invisible. (C'est pourquoi
`make_assets.py` rend les deux couches raccordables : les montagnes sont des sinusoïdes avec
un nombre entier de périodes sur 640 pixels.)

```lua
-- Une couche de parallaxe : 640 pixels de large, donc dessinée en -offset et,
-- quand cela laisse un trou à droite, une seconde fois après la première.
function draw_layer(region, top, cam, factor)
    local offset = math.floor(cam * factor) % SCREEN_W
    spr(region, -offset, top)
    if offset > 0 then spr(region, SCREEN_W - offset, top) end
end

function draw_backdrop(cam)
    ioports.gpu.texture = BACKDROP
    draw_layer(REG_STARS, 0, cam, 0.1)
    draw_layer(REG_MOUNTAINS, 220, cam, 0.35)
end
```

`math.floor` garde le décalage sur un nombre entier de pixels, pour que les couches ne
scintillent pas, et `draw_backdrop` laisse `BACKDROP` sélectionnée : chaque dessin qui
a besoin d'une autre texture la sélectionne d'abord. La trame est coupée en deux, comme dans
la spécification : `update_level` déplace les choses, `draw_level` les dessine.

```lua
function update_level()
    camera = camera + scroll
end

-- Les couches de l'arrière vers l'avant, puis les objets, puis le HUD.
function draw_level()
    draw_backdrop(camera)
end
```

```lua
function game_loop()
    update_level()
    ioports.gpu.clear(0xFF000000)
    draw_level()
end
```

> [!TIP]
> Le temps du GPU est limité : environ neuf écrans de pixels par trame (voir
> l'[aide-mémoire du système](../asmref.fr.md#aide-mémoire-du-système)), et
> le GPU facture la taille complète d'une région même quand une partie est hors de l'écran.
> Les étoiles font 640 x 360 et les montagnes 640 x 140 : une trame dans laquelle
> les deux sont dessinées deux fois coûte donc au plus (230 400 + 89 600) x 2 = 640 000
> pixels, environ 31 % du budget. C'est une grosse part pour un arrière-plan :
> voyez les mesures dans [Le vérifier par rapport à la spécification](#le-vérifier-par-rapport-à-la-spécification).

**Vous devriez maintenant voir** les étoiles dériver lentement et les montagnes plus vite,
derrière un vaisseau qui ne bouge pas.

## Étape 3 : le terrain à partir de cartes de tuiles

Le sol et le plafond de la caverne sont faits de tuiles de 40 x 40 pixels. Une **carte de tuiles**
est une grille de nombres, un par case. v32lua en intègre une à partir d'un fichier CSV avec une
indication, et Starfall en a deux, une par niveau :

```lua
--#tilemap TERRAIN1 "../../assets/terrain1.csv"
--#tilemap TERRAIN2 "../../assets/terrain2.csv"
```

Le format est du texte brut : une ligne de la carte par ligne de texte, des nombres séparés par des virgules, toutes
les lignes de la même longueur (une carte irrégulière est une erreur de compilation). Voici les
14 premières colonnes des 9 lignes de la première carte :

```text
0,0,0,0,0,0,0,0,0,0,0,0,0,0
0,0,0,0,0,0,0,0,0,0,0,0,0,0
0,0,0,0,0,0,0,0,0,0,0,0,0,0
0,0,0,0,0,0,0,0,0,0,0,0,0,0
0,0,0,0,0,0,0,0,0,0,0,0,0,0
0,0,0,0,0,0,0,0,0,0,0,0,0,0
0,0,0,0,0,0,0,0,0,0,0,0,1,0
0,0,0,0,0,0,0,0,0,0,1,1,2,1
1,1,1,1,1,1,1,1,1,1,2,2,2,2
```

Un numéro de tuile est ce que vous décidez. `tilemap.render` le prend pour un **numéro de
région du GPU** : c'est donc ce que nous avons choisi : **1 herbe, 2 terre, 3 roche** et 0
pour « rien ici », les mêmes numéros que les régions de `sheet.png`.
(`make_assets.py` les écrit à partir de la même marche aléatoire que celle qui produit les cartes
du C++ : les fichiers CSV et les `terrain1.hpp`, `terrain2.hpp` du C++ décrivent les
deux mêmes cartes.) La carte fait partie du programme, pas de la cartouche : pas
d'entrée XML et pas d'étape de conversion.

**`TERRAIN1` est un nom connu du compilateur, pas une variable.** Vous ne pouvez pas
le garder dans une variable ni le passer à une fonction : avec deux cartes, chaque
accès doit donc *nommer* la carte qu'il vise. Tous ces accès se trouvent dans une seule
petite fonction, qui regarde le numéro du niveau :

```lua
-- La tuile à une colonne et une ligne de la carte du niveau courant : un numéro
-- de région (1 herbe, 2 terre, 3 roche), 0 pour vide, nil hors de la carte.
function tile_at(col, row)
    if level_no == 1 then
        return tilemap.get(TERRAIN1, col, row)
    end
    return tilemap.get(TERRAIN2, col, row)
end

-- Le point du monde (x, y) est-il dans une tuile solide ?
function solid(x, y)
    local t = tile_at(math.floor(x / TILE), math.floor(y / TILE))
    return t ~= nil and t ~= 0
end
```

`tilemap.get(MAP, column, row)` renvoie la tuile qui s'y trouve, ou `nil` hors de la
carte ; une tuile est solide quand elle n'est ni `nil` ni 0. Une
collision avec le terrain, ce n'est rien de plus : diviser la position en pixels par la taille de tuile et
demander ce qu'il y a dans cette case. L'API n'a pas d'autre aide à la collision que `get`.

Le dessin tient en un appel par trame :

```lua
-- Seulement les colonnes à l'écran : 17 quand la caméra est au milieu
-- d'une tuile, moins à la fin de la carte (voir le chapitre).
function draw_ground()
    ioports.gpu.texture = SHEET
    local cam = math.floor(camera)
    local first = cam // TILE
    local count = math.min(17, MAP_COLS - first)
    if level_no == 1 then
        tilemap.render(TERRAIN1, first, 0, count, MAP_ROWS,
                       -(cam % TILE), 0, TILE, TILE, 0)
    else
        tilemap.render(TERRAIN2, first, 0, count, MAP_ROWS,
                       -(cam % TILE), 0, TILE, TILE, 0)
    end
end
```

`tilemap.render(MAP, sx, sy, w, h, x, y, tile_w, tile_h [, skip])` dessine un
bloc de `w` sur `h` cases à partir de la case `(sx, sy)` au pixel `(x, y)`.

* `sx` est `first`, la colonne du bord gauche de l'écran, et `w` vaut 17
  colonnes : 16 remplissent l'écran, et quand la caméra est au milieu d'une
  tuile, une de plus comble le trou à droite.
* `x` vaut `-(cam % TILE)` : les pixels restants décalent tout le bloc vers la gauche,
  si bien que le défilement est fluide au pixel près, bien que l'API elle-même avance par
  cases entières. La caméra est d'abord arrondie vers le bas (`math.floor`) pour que les
  tuiles tombent sur des pixels entiers.
* `skip` vaut 0 : les cases vides ne dessinent donc rien du tout.

> [!WARNING]
> `render` borne `sx` pour que `sx + w` ne dépasse jamais le bord droit de la carte.
> À la fin de la carte (`camera = 3360`, `first = 84`), 17 colonnes ne tiendraient
> pas, et la borne décalerait silencieusement tout d'une tuile. La largeur
> est donc `math.min(17, MAP_COLS - first)` : 16 à cet endroit.

Le niveau a aussi une fin : `update_level` arrête la caméra à `END_X`
(3360). À l'étape 6, ce moment devient « niveau terminé ».

```lua
function update_level()
    if camera < END_X then
        camera = camera + scroll
    else
        camera = END_X
    end
end
```

**Vous devriez maintenant voir** un sol coiffé d'herbe défiler en bas et
des plafonds de roche par endroits, devant les couches, en défilant jusqu'à la fin
de la carte où il s'arrête.

## Étape 4 : le vaisseau

Un vaisseau que vous dirigez, qui suit la caméra, qui ne peut pas quitter l'écran
et que le sol endommage.

La manette est lue **une fois par trame**, dans des variables, par une seule fonction : chaque
écran l'utilise, et `btnp` (le test « enfoncé à cette trame ») ne fonctionne que s'il
est appelé à chaque trame, car il mémorise l'état précédent du
bouton entre deux appels.

```lua
-- La manette, une fois par trame : ce qui est maintenu, et ce qui a été enfoncé à cette trame.
function read_pad()
    pad_dx = 0
    pad_dy = 0
    if btn(1, 0) then pad_dx = pad_dx + 1 end
    if btn(0, 0) then pad_dx = pad_dx - 1 end
    if btn(3, 0) then pad_dy = pad_dy + 1 end
    if btn(2, 0) then pad_dy = pad_dy - 1 end
    pad_fire    = btn(5, 0)
    pad_a_press = btnp(5, 0)
    pad_start   = btnp(4, 0)
end
```

`btn(id, 0)` signifie « maintenu » (0 gauche, 1 droite, 2 haut, 3 bas, 4 START, 5 A, voir le
[chapitre 8](08-input.fr.md)) ; `pad_dx` et `pad_dy` valent -1, 0 ou 1.

```lua
-- Placer le vaisseau à sa position de départ, protégé pendant deux secondes.
function spawn_ship()
    ship_x = camera + 100
    ship_y = 180
    ship_alive = true
    ship_cool = 0
    ship_prot = 120
end

function update_ship()
    -- le vaisseau suit la caméra, et se déplace par-dessus
    ship_x = ship_x + scroll + pad_dx * 3
    ship_y = ship_y + pad_dy * 3
    ship_x = math.max(camera + 24, math.min(camera + SCREEN_W - 24, ship_x))
    ship_y = math.max(20, math.min(340, ship_y))

    ship_anim = ship_anim + 1
    if ship_anim >= 12 then ship_anim = 0 end

    if ship_prot > 0 then ship_prot = ship_prot - 1 end
end
```

* **Le vaisseau suit la caméra** : `x` augmente de `scroll` plus le
  mouvement du joueur (3 pixels par trame), et est borné à `[camera + 24, camera +
  616]` et `[20, 340]` : l'habituel `math.max(low, math.min(high, v))`.
* **La protection.** Un vaisseau nouveau ou réapparu est protégé pendant 120 trames, et
  le compteur est décrémenté d'abord : le vaisseau n'est donc affiché que tant que
  `(ship_prot // 4) % 2 == 0` : il clignote, quatre trames affiché et quatre caché, et
  il est toujours affiché une fois le compteur à 0.
* **L'animation**, c'est « choisir une autre région toutes les quelques trames » : les trois images
  de flamme sont les régions 4, 5, 6, `ship_anim` compte de 0 à 11 et
  `ship_anim // 4` est l'image (`//` est la division entière par défaut).

```lua
function draw_ship()
    if not ship_alive then return end
    -- tant qu'il est protégé, il clignote : affiché 4 trames, caché 4
    if ship_prot == 0 or (ship_prot // 4) % 2 == 0 then
        spr(REG_SHIP + ship_anim // 4, ship_x - camera, ship_y)
    end
end
```

**La collision avec le terrain utilise cinq points, pas une boîte.** Le vaisseau est touché quand l'un
des points `(x+18, y)` (le nez), `(x-18, y-8)`, `(x-18, y+8)` (la
queue), `(x, y+11)` et `(x, y-11)` se trouve dans une tuile solide ; dans un jeu de tir, une forme
indulgente paraît plus juste qu'une boîte qui touche par un coin.
Contre les ennemis, il utilise bien une boîte, de 18 sur 9 pixels de chaque côté du centre.

```lua
-- L'un des cinq points autour du vaisseau est-il dans le sol ?
function ship_in_terrain()
    return solid(ship_x + 18, ship_y)
        or solid(ship_x - 18, ship_y - 8)
        or solid(ship_x - 18, ship_y + 8)
        or solid(ship_x, ship_y + 11)
        or solid(ship_x, ship_y - 11)
end

function ship_hit()
    if not ship_alive or ship_prot > 0 then return end
    lives = lives - 1
    if lives <= 0 then
        ship_alive = false
        return
    end
    spawn_ship()                               -- retour au départ, protégé
end

function collide()
    if ship_alive and ship_in_terrain() then ship_hit() end
end
```

Être touché coûte une vie et renvoie le vaisseau à son départ, protégé.
(Les explosions, le son et la fin de la partie sont ajoutés aux étapes suivantes ;
rien n'affiche encore les vies.)

**Vous devriez maintenant voir** votre vaisseau animé survoler la scène qui défile.
Foncez dans le sol, et il revient d'un bond au départ en clignotant.

## Étape 5 : les tirs, et pourquoi ils vivent dans une réserve

Le vaisseau tire tant que A est maintenu, au plus une fois toutes les 7 trames. Chaque tir
a besoin d'une position et d'un indicateur « en service ». La première idée est de créer une table
pour chaque tir et de la jeter quand il quitte l'écran. **Ne faites pas
cela.** Il n'y a pas de ramasse-miettes dans le mode par défaut (voir
[l'étape 7 de Snake](11-tutorial-snake.fr.md#étape-7--score-vitesse-et-la-question-de-lallocation)) :
chaque table jetée est perdue pour de bon, et un jeu de tir produit des centaines de
tirs par minute.

La réponse est une **réserve d'objets** (*object pool*) : créer un nombre fixe d'enregistrements une fois, au
démarrage, et les réutiliser. « Tirer », c'est trouver un enregistrement dont `on` vaut false
et le remplir ; « détruire », c'est mettre `on` à false. Rien n'est créé
ni jeté pendant que le jeu tourne.

```lua
-- les réserves : des tableaux d'enregistrements, alloués une fois dans init()
shots  = {}
```

```lua
function make_pools()
    for i = 1, SHOT_COUNT do
        shots[i] = { on = false, x = 0, y = 0 }
    end
end
```

```lua
-- Le premier enregistrement libre d'une réserve, ou nil quand elle est pleine.
function acquire(pool)
    for i = 1, #pool do
        local e = pool[i]
        if not e.on then return e end
    end
    return nil
end

function fire_shot(x, y)
    local s = acquire(shots)
    if s == nil then return end                -- pas d'emplacement libre : pas de tir
    s.on = true
    s.x = x
    s.y = y
end
```

et dans `update_ship`, après le mouvement :

```lua
    if ship_cool > 0 then ship_cool = ship_cool - 1 end
    if pad_fire and ship_cool == 0 then
        fire_shot(ship_x + 24, ship_y)
        ship_cool = 7
    end
```

```lua
function update_shots()
    for i = 1, SHOT_COUNT do
        local s = shots[i]
        if s.on then
            s.x = s.x + 7 + scroll             -- plus rapide que la caméra
            if s.x > camera + SCREEN_W + 20 or solid(s.x, s.y) then
                s.on = false
            end
        end
    end
end
```

* **Un tir avance de `7 + scroll`** pixels par trame : il va donc plus vite que l'écran,
  et meurt quand il dépasse le bord droit (`camera + 640 + 20`) ou quand son
  centre est dans une tuile solide.
* **Pourquoi 24 emplacements ?** Un tir traverse l'écran en 80 trames environ, et un
  est tiré toutes les 7 : une douzaine sont donc vivants en même temps ; 24 laissent de la marge, et si
  la réserve *est* pleine, le tir n'est tout simplement pas lancé, ce qui est une limite
  inoffensive de la cadence de tir. (La spécification fixe ce nombre à 24.)
* Les tirs vivent dans les coordonnées du **monde** : ils restent donc là d'où ils ont été tirés
  pendant que la caméra bouge. Le dessin parcourt la réserve et convertit, et
  ne demande même pas au GPU de dessiner ce qui est hors de l'écran :

```lua
-- Une chose centrée en x du monde, large de "half" pixels de chaque côté,
-- est-elle à l'écran ?
function sees(x, half)
    return x + half > camera and x - half < camera + SCREEN_W
end

function draw_shots()
    for i = 1, SHOT_COUNT do
        local s = shots[i]
        if s.on and sees(s.x, 10) then spr(REG_SHOT, s.x - camera, s.y) end
    end
end
```

**Vous devriez maintenant voir** un flot de tirs jaunes quitter le vaisseau tant que A est
maintenu, et disparaître au bord droit ou quand ils touchent le sol.

## Étape 6 : drones, vagues et collisions

Le **drone** a 2 points de vie, vaut 100 points, et vole vers la gauche à 1,2
pixel par trame en ondulant de haut en bas sur une sinusoïde :

```lua
function update_drones()
    for i = 1, DRONE_COUNT do
        local d = drones[i]
        if d.on then
            if d.flash > 0 then d.flash = d.flash - 1 end
            d.phase = d.phase + 0.07
            d.x = d.x - 1.2
            d.y = d.base_y + 32 * math.sin(d.phase)
            d.anim = d.anim + 1
            if d.anim >= 24 then d.anim = 0 end
            if d.x < camera - 40 then d.on = false end
        end
    end
end
```

Sa hauteur est la ligne de base `base_y` plus `32 * sin(phase)`, et `phase`
augmente de 0,07 par trame (une onde d'environ 90 trames de long). Elle part de
`x * 0.02` : des drones lancés en ligne, à quelques pixels d'écart, sont donc
déphasés les uns par rapport aux autres. Un drone qui a dépassé le bord gauche libère son
emplacement.

```lua
function spawn_drone(x, y)
    local d = acquire(drones)
    if d == nil then return false end
    d.on = true
    d.x = x
    d.y = y
    d.base_y = y
    d.phase = x * 0.02                         -- les voisins sont déphasés
    d.hp = 2
    d.flash = 0
    return true
end
```

### Les vagues : les niveaux sont des données

*Quand* chaque ennemi apparaît-il ? Une **vague** est `(x, kind, count, y, gap)` :
quand le bord droit de l'écran plus 60 pixels atteint le `x` du monde, lancer
`count` ennemis de ce type, le premier en `x` et les autres `gap` pixels
plus à droite, tous à la hauteur `y`. Les vagues d'un niveau sont une liste triée par
`x` :

```lua
-- Une vague : « quand le bord droit de l'écran (plus 60) atteint x, lancer
-- count ennemis de ce type, le premier en x et les autres gap pixels
-- plus à droite, à la hauteur y ».  Un char ignore y : il est posé sur le sol.
function wave(x, kind, count, y, gap)
    return { x = x, kind = kind, count = count, y = y, gap = gap }
end

-- Les vagues du niveau 1, triées par x.  La table et chacun de ses enregistrements
-- sont créés quand cette fonction est appelée.
function level1_waves()
    return {
        wave( 700, KIND_DRONE, 4, 150,  50),
        wave(1000, KIND_DRONE, 3, 120,  60),
        wave(1400, KIND_DRONE, 5, 180,  45),
        wave(1800, KIND_DRONE, 4, 130,  55),
        wave(2050, KIND_DRONE, 4, 200,  55),
        wave(2600, KIND_DRONE, 6, 150,  40),
        wave(3050, KIND_DRONE, 5, 120,  45),
        wave(3200, KIND_DRONE, 5, 200,  45),
    }
end
```

(L'étape 6 n'a que les vagues de drones ; les vagues de chars arrivent avec les chars.)
Consommer la liste demande un seul nombre, `next_wave`, la prochaine vague pas encore
lancée. Comme la liste est triée, seule la suivante est jamais examinée ;
plusieurs peuvent être dues dans la même trame, d'où une boucle :

```lua
-- Lancer les ennemis d'une vague.  Quand une réserve est pleine, le reste est sauté.
function launch(w)
    for i = 0, w.count - 1 do
        local x = w.x + i * w.gap
        if not spawn_drone(x, w.y) then return end
    end
end

-- Lancer chaque vague dont le moment est venu : il peut y en avoir plusieurs dans une trame.
function spawn_waves(waves)
    while next_wave <= #waves
          and camera + SCREEN_W + 60 >= waves[next_wave].x do
        launch(waves[next_wave])
        next_wave = next_wave + 1
    end
end
```

Quand une réserve n'a plus d'emplacement libre, le reste de la vague est sauté.

### Touches, éclairs, explosions et score

Chaque tir est testé contre chaque drone : 24 x 12 = 288 tests de boîtes au plus,
chacun de quelques comparaisons. Deux boîtes se chevauchent quand `|dx| < half_w_a + half_w_b` et
`|dy| < half_h_a + half_h_b` :

```lua
-- Deux boîtes, données par leur centre et leurs demi-dimensions, se chevauchent-elles ?
function touches(ax, ay, aw, ah, bx, by, bw, bh)
    return math.abs(ax - bx) < aw + bw and math.abs(ay - by) < ah + bh
end

-- Un ennemi subit des dégâts ; à 0 point de vie, il meurt et rapporte des points.
function hit_enemy(e, damage, points)
    e.hp = e.hp - damage
    e.flash = 4
    if e.hp <= 0 then
        e.on = false
        explode(e.x, e.y)
        score = score + points
    end
end

-- Chaque tir contre chaque ennemi d'une réserve (demi-dimensions hw, hh).  Un tir
-- touche au plus un ennemi, et il est consommé.
function shots_versus(pool, hw, hh, points)
    for i = 1, SHOT_COUNT do
        local s = shots[i]
        if s.on then
            for j = 1, #pool do
                local e = pool[j]
                if e.on and touches(s.x, s.y, 6, 2, e.x, e.y, hw, hh) then
                    hit_enemy(e, 1, points)
                    s.on = false
                    break
                end
            end
        end
    end
end
```

Un tir touche **au plus un** ennemi (le `break`) et il est consommé. L'ennemi
perd un point de vie et clignote (`flash = 4` : dessiné avec une teinte rouge pendant quatre
trames) ; à 0, il meurt aussitôt, avec une explosion et son score. Le vaisseau
contre un ennemi, c'est le même test, dans l'autre sens, et l'ennemi subit
5 dégâts, si bien qu'il meurt toujours :

```lua
-- Le vaisseau contre les ennemis d'une réserve : le premier qu'il touche subit
-- 5 dégâts (il meurt donc) et le vaisseau est touché.
function ship_versus(pool, hw, hh, points)
    for j = 1, #pool do
        local e = pool[j]
        if e.on and touches(ship_x, ship_y, 18, 9, e.x, e.y, hw, hh) then
            hit_enemy(e, 5, points)
            ship_hit()
            return
        end
    end
end

function collide()
    if ship_alive and ship_in_terrain() then ship_hit() end
    shots_versus(drones, 13, 12, 100)
    if ship_alive then
        ship_versus(drones, 13, 12, 100)
    end
end
```

Les explosions sont une réserve de plus : 5 images de 4 tics chacune, puis l'emplacement est
libre.

```lua
function explode(x, y)
    local b = acquire(blasts)
    if b ~= nil then
        b.on = true
        b.x = x
        b.y = y
        b.t = 0
    end
end

function update_blasts()
    for i = 1, BLAST_COUNT do
        local b = blasts[i]
        if b.on then
            b.t = b.t + 1
            if b.t >= 20 then b.on = false end
        end
    end
end

function draw_blasts()
    for i = 1, BLAST_COUNT do
        local b = blasts[i]
        if b.on and sees(b.x, 12) then
            spr(REG_BOOM + b.t // 4, b.x - camera, b.y)
        end
    end
end
```

Le coup reçu par le vaisseau fait maintenant ce que dit la spécification : une explosion, une vie de moins,
et sans vie restante, le vaisseau disparaît et le niveau est **perdu**, ce qui
démarre une minuterie de 150 trames. Atteindre la fin de la carte démarre plutôt une minuterie
de 180 trames (**terminé**), et `update_level` décompte l'une ou l'autre :

```lua
function ship_hit()
    if not ship_alive or ship_prot > 0 then return end
    explode(ship_x, ship_y)
    lives = lives - 1
    if lives <= 0 then
        ship_alive = false
        phase = PHASE_LOST
        timer = 150
        return
    end
    spawn_ship()                               -- retour au départ, protégé
end

-- Fait avancer tout d'une trame.  Les vagues du niveau arrivent en paramètre.
function update_level(waves)
    if phase ~= PHASE_PLAYING and timer > 0 then timer = timer - 1 end
    if camera < END_X then
        camera = camera + scroll
    else
        camera = END_X
        if phase == PHASE_PLAYING then         -- la fin de la carte : terminé
            phase = PHASE_CLEARED
            timer = 180
        end
    end
    spawn_waves(waves)
    if ship_alive then update_ship() end
    update_drones()
    update_shots()
    update_blasts()
    collide()
end
```

### Dessiner les ennemis, et le HUD

```lua
function draw_drones()
    for i = 1, DRONE_COUNT do
        local d = drones[i]
        if d.on and sees(d.x, 17) then
            local region = REG_DRONE + d.anim // 12
            if d.flash > 0 then
                spr(region, d.x - camera, d.y, nil, nil, nil, 0xFF6060FF)
            else
                spr(region, d.x - camera, d.y)
            end
        end
    end
end
```

Le sixième argument de `spr` est une couleur de multiplication, ici `0xFF6060FF` dans
l'ordre `0xAABBGGRR` : une teinte rouge. Trois choses à savoir sur les couleurs :

* **Écrivez toujours une couleur sous forme de littéral**, comme ici. Un littéral est converti à la compilation
  en le mot de 32 bits exact. Un nombre dans une variable est un float32,
  qui ne garde que 24 bits : `0xFF6060FF` stocké dans une variable serait donc
  arrondi à autre chose.
* **La couleur de multiplication est un état du GPU.** `spr()` l'écrit à chaque appel : le
  `spr()` simple suivant revient donc à la normale, mais `print()` est lui aussi multiplié
  par elle : avant de dessiner du texte, le HUD écrit `ioports.gpu.multiply =
  0xFFFFFFFF`.
* L'ennemi est dessiné avec son centre en `(x - camera, y)` et seulement quand il
  est visible (`sees(x, half + 4)`).

```lua
function draw_hud(name)
    ioports.gpu.multiply = 0xFFFFFFFF
    print(10, 6, "SCORE")
    print(70, 6, string.format("%06d", score)) -- une nouvelle chaîne à chaque trame !
    ioports.gpu.texture = SHEET
    for i = 0, lives - 1 do
        spr(REG_LIFE, 300 + 26 * i, 16)
    end
    ioports.gpu.multiply = 0xFFFFFFFF
    print(SCREEN_W - 10 - #name * 10, 6, name)
end
```

Le HUD est du texte blanc à l'échelle 1 : `SCORE`, le score sur six chiffres complétés par des zéros
(`string.format("%06d", score)`), un petit vaisseau par vie restante, et le
nom du niveau aligné à droite sur x = 630.

Regardez le commentaire de la ligne `string.format`. Elle construit une **nouvelle chaîne
à chaque trame** : sept mots de tas (six chiffres et un terminateur, selon la
règle du [chapitre 13](13-memory-and-arenas.fr.md#ce-qui-alloue-et-ce-qui-nalloue-pas))
que rien ne libère dans le mode par défaut. À 60 trames par seconde, cela fait environ 420 mots par
seconde, ce qu'un tas de 4 millions de mots supporte pendant des heures, mais c'est une fuite,
et l'étape 9 la guérit avec une arène de trame plutôt qu'avec un cache.

**Vous devriez maintenant voir** des drones arriver de la droite en lignes et
onduler, clignoter en rouge quand ils sont touchés, exploser quand ils sont détruits ; le score
augmenter et les petits vaisseaux montrer vos vies.

![Niveau 1 : drones, HUD et terrain](images/ch12-sector1.png)

## Étape 7 : les chars, et pourquoi leur y vient de la carte

Le **char** a 5 points de vie, vaut 250 points, est plus gros, et avance vers la gauche à
seulement 0,4 pixel par trame. La table des vagues a un `y` pour chaque vague, mais pour un
char ce nombre est **ignoré** : un char n'est pas *à* une hauteur, il est posé sur le
sol, où que soit le sol.

Le sol n'est pas plat. Les cartes sont des colonnes d'herbe sur de la terre, d'une à
trois tuiles d'épaisseur : le dessus du sol dans une colonne est donc à y = 320, 280
ou 240. Un char qui prendrait sa hauteur dans la table des vagues flotterait dans
les airs au-dessus de certaines colonnes et s'enfoncerait dans la terre dans d'autres ; un char qui
garderait la hauteur de son départ ferait les deux en avançant. La
hauteur doit venir **de la carte, à chaque trame** :

```lua
-- Le y du dessus du sol dans une colonne : la première tuile d'herbe en partant
-- du haut, ou le bas de la carte quand la colonne n'a pas d'herbe.
function ground_top(col)
    for row = 0, MAP_ROWS - 1 do
        if tile_at(col, row) == REG_GRASS then
            return row * TILE
        end
    end
    return MAP_ROWS * TILE
end
```

`ground_top(col)` descend la colonne avec `tilemap.get` à la recherche de la première tuile
d'**herbe** (id 1) et renvoie son bord supérieur. Chercher de l'herbe et non
« la première tuile non vide » est délibéré : la roche du
plafond de la caverne est aussi une tuile, et elle ne doit pas compter comme du sol. Si une colonne
n'a pas d'herbe, la réponse est le bas de la carte, 360.

```text
          tank.x -> column 3         column 4         column 5
 y=240                                                 ########
 y=280                      ########  ########  ...    ########
 y=320   ########   ...     ########  ########         ########
                          tank center y = ground_top(col) - 15
```

Le centre d'un char est 15 pixels au-dessus du sol (la moitié de sa hauteur), et la
colonne est celle au-dessus de laquelle se trouve son centre (`math.floor(x / 40)`) : quand son
centre passe d'une colonne à la suivante sur une marche du terrain, le
char monte ou descend de la hauteur de la marche en une trame : il *suit*
le sol en marches de 40 pixels, sans lissage, et c'est le cas dans toutes les
versions de ce jeu.

```lua
function spawn_tank(x)
    local t = acquire(tanks)
    if t == nil then return false end
    t.on = true
    t.x = x
    t.y = 0                                    -- la première mise à jour le fixe
    t.hp = 5
    t.flash = 0
    t.reload = 60
    return true
end

function update_tanks()
    for i = 1, TANK_COUNT do
        local t = tanks[i]
        if t.on then
            if t.flash > 0 then t.flash = t.flash - 1 end
            t.x = t.x - 0.4
            -- le y d'un char vient de la carte, à chaque trame
            t.y = ground_top(math.floor(t.x / TILE)) - 15
            t.anim = t.anim + 1
            if t.anim >= 20 then t.anim = 0 end
            if t.reload > 0 then t.reload = t.reload - 1 end
            if t.reload == 0 and ship_alive and t.x - ship_x > 100
               and t.x > camera and t.x < camera + SCREEN_W then
                -- viser : un vecteur vers le vaisseau, ramené à 2,5 pixels de long
                local dx = ship_x - t.x
                local dy = ship_y - t.y
                local len = math.sqrt(dx * dx + dy * dy)
                enemy_fire(t.x, t.y - 14, dx / len * 2.5, dy / len * 2.5)
                t.reload = 100
            end
            if t.x < camera - 60 then t.on = false end
        end
    end
end
```

### Le char riposte

`reload` part de 60 et décompte jusqu'à 0. À 0, si le vaisseau est vivant,
que le char est **à plus de 100 pixels devant le vaisseau** (`t.x - ship_x >
100`) et à l'écran, il tire un **tir ennemi** et le rechargement passe à
100. Le tir est dirigé vers le vaisseau au moment où il part : prendre le
vecteur du char vers le vaisseau, le ramener à une longueur de 1, puis à une longueur de 2,5
à la place :

```text
 tank (1000, 300), ship (800, 180):  dx = -200, dy = -120
 len = sqrt(dx*dx + dy*dy) = sqrt(54400) = 233.2
 velocity = (dx / len * 2.5, dy / len * 2.5) = (-2.14, -1.29)       its length is 2.5
```

Diviser par `len`, c'est la **normalisation** ; sans elle, le tir serait
d'autant plus rapide que le vaisseau est loin. `math.sqrt` est une fonction intrinsèque. (Un
char à plus de 100 pixels du vaisseau n'a jamais un `len` nul.)
La direction est mesurée à partir du centre du char, et le tir apparaît
14 pixels au-dessus (`t.y - 14`), au niveau du canon.

Un tir ennemi est une réserve de 12, se déplace en pixels du *monde* (à l'écran, il est donc
ralenti par la caméra), et meurt quand il quitte l'écran, passe
au-dessus de 0 ou en dessous de 360, ou entre dans une tuile solide :

```lua
-- Un tir de char, partant de (x, y) avec la vitesse (vx, vy).
function enemy_fire(x, y, vx, vy)
    local s = acquire(eshots)
    if s == nil then return end
    s.on = true
    s.x = x
    s.y = y
    s.vx = vx
    s.vy = vy
end

function update_eshots()
    for i = 1, ESHOT_COUNT do
        local s = eshots[i]
        if s.on then
            s.x = s.x + s.vx
            s.y = s.y + s.vy
            if not sees(s.x, 8) or s.y < 0 or s.y > SCREEN_H
               or solid(s.x, s.y) then
                s.on = false
            end
        end
    end
end

function ship_versus_eshots()
    for j = 1, ESHOT_COUNT do
        local s = eshots[j]
        if s.on and touches(ship_x, ship_y, 18, 9, s.x, s.y, 4, 4) then
            s.on = false
            ship_hit()
            return
        end
    end
end
```

`launch` distingue maintenant les deux types, `collide` a les lignes supplémentaires pour
les chars et les tirs ennemis, et `draw_tanks`, c'est `draw_drones` avec une autre
région et une autre demi-taille (voir le listing) :

```lua
-- Lancer les ennemis d'une vague.  Quand une réserve est pleine, le reste est sauté.
function launch(w)
    for i = 0, w.count - 1 do
        local x = w.x + i * w.gap
        if w.kind == KIND_TANK then
            if not spawn_tank(x) then return end
        else
            if not spawn_drone(x, w.y) then return end
        end
    end
end

function collide()
    if ship_alive and ship_in_terrain() then ship_hit() end
    shots_versus(drones, 13, 12, 100)
    shots_versus(tanks, 19, 15, 250)
    if ship_alive then
        ship_versus(drones, 13, 12, 100)
        ship_versus(tanks, 19, 15, 250)
        ship_versus_eshots()
    end
end
```

**Vous devriez maintenant voir** des chars rouler sur le sol, monter et descendre
avec le terrain, et vous tirer de petits projectiles rouges dessus ; détruire un char
demande cinq coups, et toucher quoi que ce soit coûte une vie.

![Un char posé sur le sol, et un tir ennemi](images/ch12-tank.png)

## Étape 8 : effets sonores et musique

Cinq sons, tous produits par `make_assets.py` (16 bits stéréo, 44 100 Hz) : quatre
effets (`shoot.wav` 0,09 s, `boom.wav` 0,35 s, `hurt.wav` 0,5 s,
`clear.wav` 0,48 s) et une boucle de 2,4 secondes (`theme.wav`).

```lua
--#sound THEME     "../../assets/theme.wav"
--#sound SHOOT_FX  "../../assets/shoot.wav"
--#sound BOOM_FX   "../../assets/boom.wav"
--#sound HURT_FX   "../../assets/hurt.wav"
--#sound CLEAR_FX  "../../assets/clear.wav"
```

```lua
        sfx.play(SHOOT_FX, nil, 0.35)
```

`sfx.play(sound, channel, volume, speed)` : le canal est `nil`, ce qui prend
à tour de rôle le suivant des canaux 1 à 15, si bien qu'un effet n'interrompt jamais la
musique, et le volume est celui de la spécification : tir 0,35, explosion 0,6, coup reçu 0,8, niveau terminé
0,7 (1,0 signifie « tel qu'enregistré »). Les appels se trouvent dans `update_ship`, `explode`,
`ship_hit` et à l'endroit où le niveau est terminé.

```lua
    music.play(THEME, 0, true, 0.7)
```

`music.play(sound, channel, loop, volume)` : canal 0, en boucle, à 0,7. Dans
le programme de l'étape 8, la musique démarre depuis `init()` ; dans le jeu terminé,
elle démarre avec chaque niveau.

> [!NOTE]
> La spécification dit qu'un effet prend un canal *libre* et qu'il est abandonné quand tous
> sont occupés. `sfx.play` sans canal prend plutôt les canaux à tour
> de rôle : avec 15 effets joués en même temps, le plus ancien est donc coupé. Les
> effets d'ici durent au plus une demi-seconde : cela ne peut donc pas arriver en jeu.

Les cinq fichiers WAV font 674 064 octets à eux tous, de loin la plus grosse partie de
cet exemple : c'est le son qui fait la taille d'une cartouche
([chapitre 9](09-sound.fr.md)).

**Vous devriez entendre** la musique tourner en boucle, un bip à chaque tir, un bruit d'explosion
à chaque ennemi détruit et un son descendant quand le vaisseau est touché.

## Étape 9 : écrans, niveaux, et un tas que l'on peut réinitialiser

Le jeu prend maintenant sa forme. Regardez ce qu'il alloue, et *quand* :

| Quoi | Créé | Durée de vie |
|---|---|---|
| les réserves, les tables de régions, les numéros des cartes | une fois, dans `init()` et en haut du fichier | pour toujours |
| les **vagues** d'un niveau, et son nom `"SECTOR 1"` | quand le niveau commence | jusqu'à sa fin |
| la chaîne du score du HUD | à chaque trame | jusqu'à la fin de la trame |

Sur le tas par défaut, les deux dernières sont des fuites. (Le [ramasse-miettes
par marquage et balayage](13-memory-and-arenas.fr.md#le-ramasse-miettes----gc-marksweep) de
`--gc marksweep` les libérerait aussi, mais une collecte met le jeu en pause à un
moment qu'elle choisit, alors qu'ici nous savons exactement quand chaque chose meurt.) La réponse de v32lua aux
données à *portée limitée*,
ce sont les **arènes** : compilez avec `--gc arena` (ici, l'indication `--#gc
arena`) ; `arena.mark()` note le sommet du tas, `arena.release(m)`
libère en une seule fois tout ce qui a été alloué depuis la marque, et `arena.used()`
indique les mots du tas utilisés. Une arène n'est pas une sorte de mémoire mais une
promesse : « ce que j'alloue entre cette marque et cette libération est
temporaire ». Le [chapitre 13](13-memory-and-arenas.fr.md) explique l'allocateur
et les motifs d'utilisation ; ce programme en utilise deux, **une arène par niveau**
et **une arène par trame**, imbriquées :

```text
 heap: [ permanent: pools, tables ][ level arena: waves, name ][ frame arena: "000250" ]
                                    ^ m                         ^ fm
       arena.release(fm) every frame --------------------------'  (frees the score string)
       arena.release(m) when the level ends ---------------------'  (frees the waves too)
```

```lua
--#gc arena
```

Les vagues d'un niveau sont construites par une fonction : elles appartiennent donc à l'arène
ouverte au moment où elle est appelée :

```lua
-- Les vagues du niveau 2.
function level2_waves()
    return {
        wave( 700, KIND_DRONE, 5, 140,  40),
        wave( 900, KIND_TANK,  2,   0, 120),
        wave(1100, KIND_DRONE, 6, 190,  35),
        wave(1350, KIND_DRONE, 6, 120,  35),
        wave(1500, KIND_TANK,  2,   0, 100),
        wave(1800, KIND_DRONE, 7, 160,  35),
        wave(2000, KIND_TANK,  3,   0, 100),
        wave(2300, KIND_DRONE, 6, 130,  40),
        wave(2300, KIND_DRONE, 6, 200,  40),
        wave(2700, KIND_TANK,  3,   0, 110),
        wave(2900, KIND_DRONE, 8, 160,  30),
        wave(3150, KIND_DRONE, 6, 120,  35),
        wave(3300, KIND_DRONE, 6, 210,  35),
        wave(3450, KIND_TANK,  3,   0, 120),
    }
end

-- Les vagues du niveau n, construites maintenant : elles appartiennent à l'arène ouverte.
function build_waves(n)
    if n == 1 then return level1_waves() end
    return level2_waves()
end
```

(Chaque enregistrement est une table à cinq clés de type chaîne, ce qui, selon la règle du
chapitre 13, fait 5 + 34 mots : les vagues d'un niveau font quelque 570 mots, et dans
ce programme 779 mots de tas avec le nom et le reste, mesurés plus bas.
Une liste plate de nombres serait plus petite ; c'est l'arène qui rend abordables
les enregistrements lisibles.)

### La machine à états

Chaque écran est une fonction avec sa propre boucle de trames qui renvoie l'écran
suivant, et `main` est la machine à états :

```lua
-- La fin de chaque trame de chaque écran.
function end_frame()
    frame = frame + 1
    system.wait()
end

function main()
    local state = STATE_TITLE
    while true do
        if state == STATE_TITLE then
            state = run_title()
        elseif state == STATE_PLAY then
            state = run_game()
        else
            state = run_end()
        end
    end
end
```

`end_frame` est la fin de *chaque* trame de *chaque* écran. Il compte aussi les
trames : le « PRESS START » du titre clignote deux fois par seconde avec
`(frame // 30) % 2 == 0`. `main` n'a pas de `system.wait()` à lui ; depuis
`20261128-dev`, la vérification par le compilateur de la présence d'un `WAIT` suit les fonctions
que `main` appelle (jusqu'à `20261126-dev`, elle ne regardait qu'à l'intérieur de `main`, et
un `system.wait()` placé là faisait taire l'avertissement).

```lua
function run_title()
    local cam = 0
    local go = false
    while not go do
        read_pad()
        cam = cam + 1                          -- l'arrière-plan dérive
        go = pad_start or pad_a_press
        ioports.gpu.clear(0xFF000000)
        draw_backdrop(cam)
        draw_big("STARFALL", 110, 4)
        print_centered("D-PAD: FLY    A: FIRE    START: PAUSE", 200)
        if (frame // 30) % 2 == 0 then print_centered("PRESS START", 260) end
        end_frame()
    end
    return STATE_PLAY
end
```

L'écran titre dessine l'arrière-plan avec sa propre caméra, qui dérive de 1
pixel par trame, puis le texte. Le texte a deux cas. `print(x, y, value)`
utilise la police du BIOS à l'échelle 1, en blanc. Les grandes lettres jaunes du
titre sont dessinées **glyphe par glyphe** : dans la texture du BIOS (numéro -1), le
numéro de région *est* le caractère : `spr(string.byte(s, i), ...)` avec
une échelle dessine donc la lettre `i` :

```lua
-- Du texte dans la police du BIOS.  print() dessine en blanc (ou dans la teinte réglée),
-- à l'échelle 1 ; les écrans titres utilisent de grandes lettres jaunes, dessinées glyphe
-- par glyphe : dans la texture du BIOS (-1), le numéro de région EST le caractère.
function print_centered(s, y)
    ioports.gpu.multiply = 0xFFFFFFFF
    print((SCREEN_W - #s * 10) // 2, y, s)
end

function draw_big(s, y, scale)
    local x = (SCREEN_W - #s * 10 * scale) // 2
    ioports.gpu.texture = -1
    for i = 1, #s do
        spr(string.byte(s, i), x + (i - 1) * 10 * scale, y,
            scale, scale, nil, 0xFF00FFFF)     -- jaune, 0xAABBGGRR
    end
    ioports.gpu.multiply = 0xFFFFFFFF
end
```

(Le jaune est `0xFF00FFFF`, un littéral ; la couleur de multiplication est réinitialisée ensuite
pour que le `print` suivant soit blanc.)

```lua
-- La partie : niveau 1, puis niveau 2, avec le score et les vies conservés.
function run_game()
    score = 0
    lives = 3
    local result = PHASE_PLAYING
    for n = 1, 2 do
        local m = arena.mark()                 -- le niveau commence : ouvrir une arène
        result = play_level(n)
        arena.release(m)                       -- le niveau se termine : tout libérer
        if result == PHASE_LOST then break end
    end
    won = (result == PHASE_CLEARED)
    return STATE_END
end

-- Un niveau, de sa première trame à sa fin.  Renvoie comment il s'est terminé
-- (PHASE_CLEARED ou PHASE_LOST).  Ce que cette fonction alloue (les
-- vagues, le nom) est libéré par l'arena.release de l'appelant.
function play_level(n)
    start_level(n)
    local waves = build_waves(n)
    local name = "SECTOR " .. n
    local paused = false
    music.play(THEME, 0, true, 0.7)            -- depuis le début, en boucle
    local over = false
    while not over do
        local fm = arena.mark()                -- l'arène propre à la trame
        read_pad()
        if pad_start then
            paused = not paused
            if paused then music.pause(0) else music.resume(0) end
        end
        if not paused then
            update_level(waves)
            over = level_over()
        end
        ioports.gpu.clear(0xFF000000)
        draw_level(name)
        arena.release(fm)                      -- libère la chaîne du score
        end_frame()
    end
    music.stop(0)
    return phase
end
```

* `run_game` ouvre l'**arène du niveau** autour de `play_level` et la libère
  quand le niveau est fini, qu'il ait été terminé ou perdu. Le score et les vies
  sont de simples variables globales : ils passent donc intacts du niveau 1 au niveau 2.
* `play_level` alloue les vagues et le nom *dans* cette arène, comme
  **variables locales**, et les transmet en paramètres. Chaque trame a sa propre
  marque et sa propre libération autour de la partie qui alloue (la chaîne du HUD).
* **La pause.** START bascule `paused` ; la mise à jour est sautée, le dessin
  non : la scène figée reste donc à l'écran, et la musique est mise en pause
  avec `music.pause(0)` et reprise là où elle en était avec `music.resume(0)`
  (qui n'agit que sur un canal en pause, et ne peut donc jamais relancer un
  canal en train de jouer). La musique est lancée avec chaque niveau,
  depuis le début, et arrêtée quand le niveau se termine ; les écrans titre et de fin
  sont silencieux.
* `play_level` dessine une trame de plus après la fin du niveau (la mise à jour
  a dit « fini », le dessin a lieu quand même) et renvoie comment il s'est terminé :
  la phase.

```lua
-- Le niveau est-il fini (terminé, ou dernière vie perdue, et la minuterie écoulée) ?
function level_over()
    return phase ~= PHASE_PLAYING and timer <= 0
end

-- Commencer un niveau : la caméra, le vaisseau et des réserves vides.
function start_level(n)
    level_no = n
    camera = 0
    scroll = LEVEL_SCROLL[n]
    next_wave = 1
    phase = PHASE_PLAYING
    timer = 0
    clear_pool(shots)
    clear_pool(drones)
    clear_pool(tanks)
    clear_pool(eshots)
    clear_pool(blasts)
    ship_anim = 0
    spawn_ship()
end

function clear_pool(pool)
    for i = 1, #pool do
        local e = pool[i]
        e.on = false
        if e.anim ~= nil then e.anim = 0 end
    end
end
```

`start_level` remet au départ la caméra, la phase, le vaisseau et *toutes les réserves*
(les réserves sont réutilisées d'un niveau à l'autre, il faut donc les
vider), et fixe la vitesse de défilement à partir d'une table.

```lua
function run_end()
    local m = arena.mark()
    local digits = string.format("%06d", score)
    local headline = "GAME OVER"
    if won then headline = "YOU WIN" end
    local go = false
    while not go do
        read_pad()
        go = pad_start
        ioports.gpu.clear(0xFF000000)
        draw_big(headline, 110, 3)
        print_centered("SCORE", 190)
        print(290, 215, digits)
        print_centered("PRESS START", 280)
        end_frame()
    end
    arena.release(m)
    return STATE_TITLE
end
```

L'écran de fin a sa propre petite arène, pour la chaîne du score qu'il crée une fois.

![Niveau 2, avec le score et les vies du niveau 1 conservés](images/ch12-sector2.png)

![L'écran de fin après la dernière vie](images/ch12-game-over.png)

### Pourquoi le jeu est écrit avec `main()`

Jusqu'ici, chaque jeu avait un `game_loop()` que le compilateur appelle et fait suivre
d'un `WAIT`. Celui-ci est écrit avec `main()` et ses propres boucles, pour
les besoins de l'arène : les données d'un niveau doivent être tenues par des **variables
locales** d'une fonction qui vit pendant tout le niveau (`play_level`),
à l'intérieur de la paire marque/libération, si bien que *la structure du code est la
durée de vie des données*. Un `game_loop()` retourne à chaque trame et devrait
garder les vagues dans une variable globale, ce qui est permis, mais c'est exactement ce que `--gc-check`
signale.

### La seule règle, et `--gc-check`

Après la libération, **rien de ce qui survit à l'arène ne doit encore faire référence à une
valeur créée à l'intérieur** : une variable globale, une table créée avant la marque. Voici une
erreur qui enfreint cette règle :

```lua
-- FAUX : une variable globale survit à l'arène du niveau
function play_level(n)
    start_level(n)
    current_waves = build_waves(n)     -- une variable globale pointe maintenant dans l'arène
    ...
end
-- après arena.release(m), current_waves fait référence à de la mémoire libérée
```

Les nombres, les booléens et les chaînes *littérales* sont sûrs ; une table ou une chaîne que vous
avez créée ne l'est pas. C'est pourquoi l'état du jeu (`score`, `phase`, `lives`,
le vaisseau) est fait de nombres et de booléens, et pourquoi les réserves, créées une fois en dehors de toute
arène, ne reçoivent jamais que des nombres. Pour attraper les violations pendant
le développement, compilez avec `--gc-check` : le programme s'arrête sur un écran
rouge au moment de l'écriture fautive. Le jeu terminé et chaque étape
compilent avec, et une exécution de la version vérifiée à travers le niveau 1 et jusque dans le
niveau 2 ne s'est arrêtée sur aucune erreur (voir plus bas).

> [!NOTE]
> Un `local` au niveau supérieur d'un fichier n'est pas une variable de pile : v32lua
> le promeut en variable globale, et ce serait donc exactement le genre de variable que
> vise la règle. Le programme utilise de simples noms globaux pour son état, et
> des variables locales seulement à l'intérieur des fonctions.

**Vous devriez maintenant voir** le jeu entier : l'écran titre avec la scène qui
dérive derrière ; START lance le niveau 1 (« SECTOR 1 ») ; à la fin de la carte,
le son de fin de niveau retentit et, trois secondes plus tard, un niveau 2 plus rapide et plus chargé commence
avec votre score et vos vies ; START met en pause et reprend ; `YOU WIN` après le niveau 2
ou `GAME OVER` après la dernière vie, avec le score, et START ramène à
l'écran titre.

## Le vérifier par rapport à la spécification

Le jeu terminé a été compilé et exécuté dans v32sim `20270101-release` (cartouche
construite avec v32lua `20270101-release`, `v32sim -r --fast --seed=1 --input=...`).
Ce qui a été examiné :

| Point de la spécification | Comment il a été vérifié |
|---|---|
| Titre : arrière-plan qui défile, `STARFALL` en jaune à l'échelle 4, ligne des commandes, `PRESS START` qui clignote | capture d'écran à la trame 30 (plus haut) ; le clignotement est `(frame // 30) % 2` dans `run_title` |
| START ou A commence ; niveau 1 avec 3 vies, score 0 ; HUD aux positions de la spécification | captures d'écran après `START@60-62` : `SCORE 000100`, trois icônes de vaisseau, `SECTOR 1` à droite |
| Les chars sont posés sur le sol, le suivent, tirent quand ils sont plus de 100 devant | capture d'écran à la trame 900 (plus haut) : un char sur la marche, des tirs ennemis volant vers le vaisseau |
| Les drones ondulent, 2 coups ; une collision tue aussitôt | drones à différentes hauteurs sur les captures d'écran ; le score avance par pas de 100 et de 250 dans le HUD |
| Éclair quand on est touché, clignotement de protection, vies perdues | vies de 3 à 1 au cours de la partie ; clignotement lu dans `draw_ship` |
| La pause fige tout | les trames 1050 et 1060 d'une exécution avec `START@1000-1002,START@1100-1102` sont des PNG identiques octet pour octet ; le nombre de canaux en lecture du SPU tombe à 0 à la pause et revient après la reprise |
| La musique démarre avec le niveau, titre silencieux | compteurs du SPU par trame de v32sim : rien ne joue avant la première trame du niveau, puis un canal en boucle |
| La caméra s'arrête, son de fin de niveau, niveau 2 trois secondes plus tard avec score et vies | captures d'écran d'une exécution (vaisseau rendu invulnérable dans une copie de travail seulement) : `SECTOR 2` avec le score conservé, puis `YOU WIN` avec `006500` |
| `GAME OVER` avec le score | capture d'écran (plus haut), `004300` |
| Disposition de l'écran de fin, START vers le titre | `YOU WIN` / `GAME OVER` à l'échelle 3, `SCORE`, six chiffres en x = 290, `PRESS START` ; le titre revient |

**Coût d'une trame** (`--frame-stats`, 3 000 trames du niveau 1 avec A maintenu et
rien d'autre, si bien que le vaisseau meurt et réapparaît) : le CPU a utilisé 24,6 % de la
trame en moyenne, 33,1 % au 95e centile et 51,7 % au plus, et
aucune trame ne l'a utilisée entièrement. Le GPU a utilisé 39,4 % en moyenne et 41,8 % au plus,
et aucun dessin n'a été abandonné.

**Le tas** (version `--gc-check`, `v32sim --heap`, jusqu'à la fin du niveau 1
et dans le niveau 2) : le tas permanent après `init()` fait 2 419 mots ; pendant
le niveau 1, le tas reste stable à 3 198 mots de la première trame à la dernière
(l'arène du niveau contient 779 mots et l'arène de trame est libérée à chaque
trame), le pic de toute l'exécution est de 3 331 mots, et aucun `ARENA ERROR`
n'est apparu.

## Le listing complet

<details>
<summary>examples/scroller/scroller.lua (version finale, 834 lignes)</summary>

```lua
--#title "Starfall"
--#version "1.0"
--#gc arena
--#texture SHEET    "assets/sheet.png"
--#texture BACKDROP "assets/backdrop.png"
--#tilemap TERRAIN1 "assets/terrain1.csv"
--#tilemap TERRAIN2 "assets/terrain2.csv"
--#sound THEME     "assets/theme.wav"
--#sound SHOOT_FX  "assets/shoot.wav"
--#sound BOOM_FX   "assets/boom.wav"
--#sound HURT_FX   "assets/hurt.wav"
--#sound CLEAR_FX  "assets/clear.wav"
--#include "assets/layout.lua"

-- Starfall : un jeu de tir à défilement horizontal pour Vircon32, écrit avec v32lua.
-- La croix directionnelle pilote le vaisseau, A tire (maintenez-le), START commence et met en pause.
--
-- C'est le même jeu que les scrollers en C++, en C et en assembleur de ce
-- dépôt : les règles et les nombres sont dans ../../../starfall.md.
--
-- Compilez avec --gc arena (l'indication ci-dessus s'en charge).  Pendant le développement,
-- ajoutez --gc-check sur la ligne de commande pour attraper les erreurs d'arène.

------------------------------------------------------------------------
-- Constantes
------------------------------------------------------------------------
SCREEN_W = 640
SCREEN_H = 360

-- les cartes : 9 lignes x 100 colonnes de tuiles de 40 x 40 pixels
TILE     = 40
MAP_ROWS = 9
MAP_COLS = 100
MAP_W    = MAP_COLS * TILE        -- 4000 pixels
END_X    = MAP_W - SCREEN_W       -- la caméra s'arrête ici : 3360

-- combien de chaque chose peuvent exister en même temps
SHOT_COUNT  = 24
DRONE_COUNT = 12
TANK_COUNT  = 6
ESHOT_COUNT = 12
BLAST_COUNT = 12

KIND_DRONE = 1
KIND_TANK  = 2

-- les écrans, et les phases d'un niveau
STATE_TITLE = 1
STATE_PLAY  = 2
STATE_END   = 3

PHASE_PLAYING = 1
PHASE_CLEARED = 2
PHASE_LOST    = 3

-- la vitesse de la caméra de chaque niveau, en pixels par trame
LEVEL_SCROLL = { 1.5, 2.0 }

------------------------------------------------------------------------
-- État.  Uniquement des nombres et des booléens : rien ne peut donc pointer dans une arène
------------------------------------------------------------------------
frame    = 0                      -- trames depuis le démarrage du programme
camera   = 0                      -- x du monde du bord gauche de l'écran
scroll   = 1.5                    -- vitesse de la caméra
level_no = 1
phase    = PHASE_PLAYING
timer    = 0                      -- trames avant la fin d'un niveau terminé ou perdu
next_wave = 1                     -- la prochaine vague du niveau à lancer
score    = 0
lives    = 3
won      = false                  -- comment la partie s'est terminée

-- le vaisseau : il n'y en a qu'un, donc de simples variables.  Ses x et y sont des coordonnées du MONDE
ship_x     = 100
ship_y     = 180
ship_alive = true
ship_cool  = 0                    -- trames avant de pouvoir tirer de nouveau
ship_prot  = 0                    -- trames de protection restantes
ship_anim  = 0                    -- animation de la flamme du moteur, 0..11

-- la manette, lue une fois par trame par read_pad()
pad_dx      = 0
pad_dy      = 0
pad_fire    = false
pad_a_press = false
pad_start   = false

-- les réserves : des tableaux d'enregistrements, alloués une fois dans init()
shots  = {}
drones = {}
tanks  = {}
eshots = {}
blasts = {}

------------------------------------------------------------------------
-- Mise en place (s'exécute une fois, avant main) : régions et réserves.  Tout ce qui est créé
-- ici vit pendant toute l'exécution, en dehors de toute arène.
------------------------------------------------------------------------
-- Définir les régions du GPU de la texture sélectionnée à partir d'une liste de groupes de
-- sept nombres : id, x, y, largeur, hauteur, point d'ancrage x, point d'ancrage y.
function define_regions(list)
    for i = 1, #list, 7 do
        local x = list[i + 1]
        local y = list[i + 2]
        ioports.gpu.region = list[i]
        ioports.gpu.minX = x
        ioports.gpu.minY = y
        ioports.gpu.maxX = x + list[i + 3] - 1
        ioports.gpu.maxY = y + list[i + 4] - 1
        ioports.gpu.hotX = x + list[i + 5]      -- un point de la texture
        ioports.gpu.hotY = y + list[i + 6]
    end
end

function make_pools()
    for i = 1, SHOT_COUNT do
        shots[i] = { on = false, x = 0, y = 0 }
    end
    for i = 1, DRONE_COUNT do
        drones[i] = { on = false, x = 0, y = 0, base_y = 0, phase = 0,
                      hp = 0, flash = 0, anim = 0 }
    end
    for i = 1, TANK_COUNT do
        tanks[i] = { on = false, x = 0, y = 0, hp = 0, flash = 0,
                     anim = 0, reload = 0 }
    end
    for i = 1, ESHOT_COUNT do
        eshots[i] = { on = false, x = 0, y = 0, vx = 0, vy = 0 }
    end
    for i = 1, BLAST_COUNT do
        blasts[i] = { on = false, x = 0, y = 0, t = 0 }
    end
end

function init()
    ioports.gpu.texture = SHEET
    define_regions(SHEET_REGIONS)
    ioports.gpu.texture = BACKDROP
    define_regions(BACKDROP_REGIONS)
    make_pools()
end

------------------------------------------------------------------------
-- Fonctions utilitaires
------------------------------------------------------------------------
-- Le premier enregistrement libre d'une réserve, ou nil quand elle est pleine.
function acquire(pool)
    for i = 1, #pool do
        local e = pool[i]
        if not e.on then return e end
    end
    return nil
end

function clear_pool(pool)
    for i = 1, #pool do
        local e = pool[i]
        e.on = false
        if e.anim ~= nil then e.anim = 0 end
    end
end

-- Deux boîtes, données par leur centre et leurs demi-dimensions, se chevauchent-elles ?
function touches(ax, ay, aw, ah, bx, by, bw, bh)
    return math.abs(ax - bx) < aw + bw and math.abs(ay - by) < ah + bh
end

-- Une chose centrée en x du monde, large de "half" pixels de chaque côté,
-- est-elle à l'écran ?
function sees(x, half)
    return x + half > camera and x - half < camera + SCREEN_W
end

-- La manette, une fois par trame : ce qui est maintenu, et ce qui a été enfoncé à cette trame.
function read_pad()
    pad_dx = 0
    pad_dy = 0
    if btn(1, 0) then pad_dx = pad_dx + 1 end
    if btn(0, 0) then pad_dx = pad_dx - 1 end
    if btn(3, 0) then pad_dy = pad_dy + 1 end
    if btn(2, 0) then pad_dy = pad_dy - 1 end
    pad_fire    = btn(5, 0)
    pad_a_press = btnp(5, 0)
    pad_start   = btnp(4, 0)
end

-- La fin de chaque trame de chaque écran.
function end_frame()
    frame = frame + 1
    system.wait()
end

------------------------------------------------------------------------
-- Le terrain : deux cartes de tuiles, trouvées par leur nom à la compilation
------------------------------------------------------------------------
-- La tuile à une colonne et une ligne de la carte du niveau courant : un numéro
-- de région (1 herbe, 2 terre, 3 roche), 0 pour vide, nil hors de la carte.
function tile_at(col, row)
    if level_no == 1 then
        return tilemap.get(TERRAIN1, col, row)
    end
    return tilemap.get(TERRAIN2, col, row)
end

-- Le point du monde (x, y) est-il dans une tuile solide ?
function solid(x, y)
    local t = tile_at(math.floor(x / TILE), math.floor(y / TILE))
    return t ~= nil and t ~= 0
end

-- Le y du dessus du sol dans une colonne : la première tuile d'herbe en partant
-- du haut, ou le bas de la carte quand la colonne n'a pas d'herbe.
function ground_top(col)
    for row = 0, MAP_ROWS - 1 do
        if tile_at(col, row) == REG_GRASS then
            return row * TILE
        end
    end
    return MAP_ROWS * TILE
end

------------------------------------------------------------------------
-- Données des niveaux
------------------------------------------------------------------------
-- Une vague : « quand le bord droit de l'écran (plus 60) atteint x, lancer
-- count ennemis de ce type, le premier en x et les autres gap pixels
-- plus à droite, à la hauteur y ».  Un char ignore y : il est posé sur le sol.
function wave(x, kind, count, y, gap)
    return { x = x, kind = kind, count = count, y = y, gap = gap }
end

-- Les vagues du niveau 1, triées par x.  La table et chacun de ses enregistrements
-- sont créés quand cette fonction est appelée.
function level1_waves()
    return {
        wave( 700, KIND_DRONE, 4, 150,  50),
        wave(1000, KIND_DRONE, 3, 120,  60),
        wave(1150, KIND_TANK,  1,   0,   0),
        wave(1400, KIND_DRONE, 5, 180,  45),
        wave(1700, KIND_TANK,  1,   0,   0),
        wave(1800, KIND_DRONE, 4, 130,  55),
        wave(2050, KIND_DRONE, 4, 200,  55),
        wave(2250, KIND_TANK,  2,   0, 140),
        wave(2600, KIND_DRONE, 6, 150,  40),
        wave(2900, KIND_TANK,  1,   0,   0),
        wave(3050, KIND_DRONE, 5, 120,  45),
        wave(3200, KIND_DRONE, 5, 200,  45),
        wave(3400, KIND_TANK,  2,   0, 160),
    }
end

-- Les vagues du niveau 2.
function level2_waves()
    return {
        wave( 700, KIND_DRONE, 5, 140,  40),
        wave( 900, KIND_TANK,  2,   0, 120),
        wave(1100, KIND_DRONE, 6, 190,  35),
        wave(1350, KIND_DRONE, 6, 120,  35),
        wave(1500, KIND_TANK,  2,   0, 100),
        wave(1800, KIND_DRONE, 7, 160,  35),
        wave(2000, KIND_TANK,  3,   0, 100),
        wave(2300, KIND_DRONE, 6, 130,  40),
        wave(2300, KIND_DRONE, 6, 200,  40),
        wave(2700, KIND_TANK,  3,   0, 110),
        wave(2900, KIND_DRONE, 8, 160,  30),
        wave(3150, KIND_DRONE, 6, 120,  35),
        wave(3300, KIND_DRONE, 6, 210,  35),
        wave(3450, KIND_TANK,  3,   0, 120),
    }
end

-- Les vagues du niveau n, construites maintenant : elles appartiennent à l'arène ouverte.
function build_waves(n)
    if n == 1 then return level1_waves() end
    return level2_waves()
end

------------------------------------------------------------------------
-- Apparition
------------------------------------------------------------------------
function fire_shot(x, y)
    local s = acquire(shots)
    if s == nil then return end                -- pas d'emplacement libre : pas de tir
    s.on = true
    s.x = x
    s.y = y
end

-- Un tir de char, partant de (x, y) avec la vitesse (vx, vy).
function enemy_fire(x, y, vx, vy)
    local s = acquire(eshots)
    if s == nil then return end
    s.on = true
    s.x = x
    s.y = y
    s.vx = vx
    s.vy = vy
end

function explode(x, y)
    local b = acquire(blasts)
    if b ~= nil then
        b.on = true
        b.x = x
        b.y = y
        b.t = 0
    end
    sfx.play(BOOM_FX, nil, 0.6)
end

function spawn_drone(x, y)
    local d = acquire(drones)
    if d == nil then return false end
    d.on = true
    d.x = x
    d.y = y
    d.base_y = y
    d.phase = x * 0.02                         -- les voisins sont déphasés
    d.hp = 2
    d.flash = 0
    return true
end

function spawn_tank(x)
    local t = acquire(tanks)
    if t == nil then return false end
    t.on = true
    t.x = x
    t.y = 0                                    -- la première mise à jour le fixe
    t.hp = 5
    t.flash = 0
    t.reload = 60
    return true
end

-- Lancer les ennemis d'une vague.  Quand une réserve est pleine, le reste est sauté.
function launch(w)
    for i = 0, w.count - 1 do
        local x = w.x + i * w.gap
        if w.kind == KIND_TANK then
            if not spawn_tank(x) then return end
        else
            if not spawn_drone(x, w.y) then return end
        end
    end
end

-- Lancer chaque vague dont le moment est venu : il peut y en avoir plusieurs dans une trame.
function spawn_waves(waves)
    while next_wave <= #waves
          and camera + SCREEN_W + 60 >= waves[next_wave].x do
        launch(waves[next_wave])
        next_wave = next_wave + 1
    end
end

------------------------------------------------------------------------
-- Le vaisseau
------------------------------------------------------------------------
-- Placer le vaisseau à sa position de départ, protégé pendant deux secondes.
function spawn_ship()
    ship_x = camera + 100
    ship_y = 180
    ship_alive = true
    ship_cool = 0
    ship_prot = 120
end

function update_ship()
    -- le vaisseau suit la caméra, et se déplace par-dessus
    ship_x = ship_x + scroll + pad_dx * 3
    ship_y = ship_y + pad_dy * 3
    ship_x = math.max(camera + 24, math.min(camera + SCREEN_W - 24, ship_x))
    ship_y = math.max(20, math.min(340, ship_y))

    ship_anim = ship_anim + 1
    if ship_anim >= 12 then ship_anim = 0 end

    if ship_cool > 0 then ship_cool = ship_cool - 1 end
    if pad_fire and ship_cool == 0 then
        fire_shot(ship_x + 24, ship_y)
        ship_cool = 7
        sfx.play(SHOOT_FX, nil, 0.35)
    end
    if ship_prot > 0 then ship_prot = ship_prot - 1 end
end

-- L'un des cinq points autour du vaisseau est-il dans le sol ?
function ship_in_terrain()
    return solid(ship_x + 18, ship_y)
        or solid(ship_x - 18, ship_y - 8)
        or solid(ship_x - 18, ship_y + 8)
        or solid(ship_x, ship_y + 11)
        or solid(ship_x, ship_y - 11)
end

function ship_hit()
    if not ship_alive or ship_prot > 0 then return end
    explode(ship_x, ship_y)
    sfx.play(HURT_FX, nil, 0.8)
    lives = lives - 1
    if lives <= 0 then
        ship_alive = false
        phase = PHASE_LOST
        timer = 150
        return
    end
    spawn_ship()                               -- retour au départ, protégé
end

------------------------------------------------------------------------
-- Mettre à jour ce qui bouge
------------------------------------------------------------------------
function update_shots()
    for i = 1, SHOT_COUNT do
        local s = shots[i]
        if s.on then
            s.x = s.x + 7 + scroll             -- plus rapide que la caméra
            if s.x > camera + SCREEN_W + 20 or solid(s.x, s.y) then
                s.on = false
            end
        end
    end
end

function update_drones()
    for i = 1, DRONE_COUNT do
        local d = drones[i]
        if d.on then
            if d.flash > 0 then d.flash = d.flash - 1 end
            d.phase = d.phase + 0.07
            d.x = d.x - 1.2
            d.y = d.base_y + 32 * math.sin(d.phase)
            d.anim = d.anim + 1
            if d.anim >= 24 then d.anim = 0 end
            if d.x < camera - 40 then d.on = false end
        end
    end
end

function update_tanks()
    for i = 1, TANK_COUNT do
        local t = tanks[i]
        if t.on then
            if t.flash > 0 then t.flash = t.flash - 1 end
            t.x = t.x - 0.4
            -- le y d'un char vient de la carte, à chaque trame
            t.y = ground_top(math.floor(t.x / TILE)) - 15
            t.anim = t.anim + 1
            if t.anim >= 20 then t.anim = 0 end
            if t.reload > 0 then t.reload = t.reload - 1 end
            if t.reload == 0 and ship_alive and t.x - ship_x > 100
               and t.x > camera and t.x < camera + SCREEN_W then
                -- viser : un vecteur vers le vaisseau, ramené à 2,5 pixels de long
                local dx = ship_x - t.x
                local dy = ship_y - t.y
                local len = math.sqrt(dx * dx + dy * dy)
                enemy_fire(t.x, t.y - 14, dx / len * 2.5, dy / len * 2.5)
                t.reload = 100
            end
            if t.x < camera - 60 then t.on = false end
        end
    end
end

function update_eshots()
    for i = 1, ESHOT_COUNT do
        local s = eshots[i]
        if s.on then
            s.x = s.x + s.vx
            s.y = s.y + s.vy
            if not sees(s.x, 8) or s.y < 0 or s.y > SCREEN_H
               or solid(s.x, s.y) then
                s.on = false
            end
        end
    end
end

function update_blasts()
    for i = 1, BLAST_COUNT do
        local b = blasts[i]
        if b.on then
            b.t = b.t + 1
            if b.t >= 20 then b.on = false end
        end
    end
end

------------------------------------------------------------------------
-- Collisions
------------------------------------------------------------------------
-- Un ennemi subit des dégâts ; à 0 point de vie, il meurt et rapporte des points.
function hit_enemy(e, damage, points)
    e.hp = e.hp - damage
    e.flash = 4
    if e.hp <= 0 then
        e.on = false
        explode(e.x, e.y)
        score = score + points
    end
end

-- Chaque tir contre chaque ennemi d'une réserve (demi-dimensions hw, hh).  Un tir
-- touche au plus un ennemi, et il est consommé.
function shots_versus(pool, hw, hh, points)
    for i = 1, SHOT_COUNT do
        local s = shots[i]
        if s.on then
            for j = 1, #pool do
                local e = pool[j]
                if e.on and touches(s.x, s.y, 6, 2, e.x, e.y, hw, hh) then
                    hit_enemy(e, 1, points)
                    s.on = false
                    break
                end
            end
        end
    end
end

-- Le vaisseau contre les ennemis d'une réserve : le premier qu'il touche subit
-- 5 dégâts (il meurt donc) et le vaisseau est touché.
function ship_versus(pool, hw, hh, points)
    for j = 1, #pool do
        local e = pool[j]
        if e.on and touches(ship_x, ship_y, 18, 9, e.x, e.y, hw, hh) then
            hit_enemy(e, 5, points)
            ship_hit()
            return
        end
    end
end

function ship_versus_eshots()
    for j = 1, ESHOT_COUNT do
        local s = eshots[j]
        if s.on and touches(ship_x, ship_y, 18, 9, s.x, s.y, 4, 4) then
            s.on = false
            ship_hit()
            return
        end
    end
end

function collide()
    if ship_alive and ship_in_terrain() then ship_hit() end
    shots_versus(drones, 13, 12, 100)
    shots_versus(tanks, 19, 15, 250)
    if ship_alive then
        ship_versus(drones, 13, 12, 100)
        ship_versus(tanks, 19, 15, 250)
        ship_versus_eshots()
    end
end

------------------------------------------------------------------------
-- Une trame d'un niveau (la moitié mise à jour)
------------------------------------------------------------------------
-- Fait avancer tout d'une trame.  Les vagues du niveau arrivent en paramètre.
function update_level(waves)
    if phase ~= PHASE_PLAYING and timer > 0 then timer = timer - 1 end
    if camera < END_X then
        camera = camera + scroll
    else
        camera = END_X
        if phase == PHASE_PLAYING then         -- la fin de la carte : terminé
            phase = PHASE_CLEARED
            timer = 180
            sfx.play(CLEAR_FX, nil, 0.7)
        end
    end
    spawn_waves(waves)
    if ship_alive then update_ship() end
    update_tanks()
    update_drones()
    update_shots()
    update_eshots()
    update_blasts()
    collide()
end

-- Le niveau est-il fini (terminé, ou dernière vie perdue, et la minuterie écoulée) ?
function level_over()
    return phase ~= PHASE_PLAYING and timer <= 0
end

-- Commencer un niveau : la caméra, le vaisseau et des réserves vides.
function start_level(n)
    level_no = n
    camera = 0
    scroll = LEVEL_SCROLL[n]
    next_wave = 1
    phase = PHASE_PLAYING
    timer = 0
    clear_pool(shots)
    clear_pool(drones)
    clear_pool(tanks)
    clear_pool(eshots)
    clear_pool(blasts)
    ship_anim = 0
    spawn_ship()
end

------------------------------------------------------------------------
-- Dessin
------------------------------------------------------------------------
-- Une couche de parallaxe : 640 pixels de large, donc dessinée en -offset et,
-- quand cela laisse un trou à droite, une seconde fois après la première.
function draw_layer(region, top, cam, factor)
    local offset = math.floor(cam * factor) % SCREEN_W
    spr(region, -offset, top)
    if offset > 0 then spr(region, SCREEN_W - offset, top) end
end

function draw_backdrop(cam)
    ioports.gpu.texture = BACKDROP
    draw_layer(REG_STARS, 0, cam, 0.1)
    draw_layer(REG_MOUNTAINS, 220, cam, 0.35)
end

-- Seulement les colonnes à l'écran : 17 quand la caméra est au milieu
-- d'une tuile, moins à la fin de la carte (voir le chapitre).
function draw_ground()
    ioports.gpu.texture = SHEET
    local cam = math.floor(camera)
    local first = cam // TILE
    local count = math.min(17, MAP_COLS - first)
    if level_no == 1 then
        tilemap.render(TERRAIN1, first, 0, count, MAP_ROWS,
                       -(cam % TILE), 0, TILE, TILE, 0)
    else
        tilemap.render(TERRAIN2, first, 0, count, MAP_ROWS,
                       -(cam % TILE), 0, TILE, TILE, 0)
    end
end

function draw_tanks()
    for i = 1, TANK_COUNT do
        local t = tanks[i]
        if t.on and sees(t.x, 23) then
            local region = REG_TANK + t.anim // 10
            if t.flash > 0 then
                spr(region, t.x - camera, t.y, nil, nil, nil, 0xFF6060FF)
            else
                spr(region, t.x - camera, t.y)
            end
        end
    end
end

function draw_drones()
    for i = 1, DRONE_COUNT do
        local d = drones[i]
        if d.on and sees(d.x, 17) then
            local region = REG_DRONE + d.anim // 12
            if d.flash > 0 then
                spr(region, d.x - camera, d.y, nil, nil, nil, 0xFF6060FF)
            else
                spr(region, d.x - camera, d.y)
            end
        end
    end
end

function draw_shots()
    for i = 1, SHOT_COUNT do
        local s = shots[i]
        if s.on and sees(s.x, 10) then spr(REG_SHOT, s.x - camera, s.y) end
    end
    for i = 1, ESHOT_COUNT do
        local s = eshots[i]
        if s.on and sees(s.x, 8) then
            spr(REG_ENEMY_SHOT, s.x - camera, s.y)
        end
    end
end

function draw_blasts()
    for i = 1, BLAST_COUNT do
        local b = blasts[i]
        if b.on and sees(b.x, 12) then
            spr(REG_BOOM + b.t // 4, b.x - camera, b.y)
        end
    end
end

function draw_ship()
    if not ship_alive then return end
    -- tant qu'il est protégé, il clignote : affiché 4 trames, caché 4
    if ship_prot == 0 or (ship_prot // 4) % 2 == 0 then
        spr(REG_SHIP + ship_anim // 4, ship_x - camera, ship_y)
    end
end

-- Du texte dans la police du BIOS.  print() dessine en blanc (ou dans la teinte réglée),
-- à l'échelle 1 ; les écrans titres utilisent de grandes lettres jaunes, dessinées glyphe
-- par glyphe : dans la texture du BIOS (-1), le numéro de région EST le caractère.
function print_centered(s, y)
    ioports.gpu.multiply = 0xFFFFFFFF
    print((SCREEN_W - #s * 10) // 2, y, s)
end

function draw_big(s, y, scale)
    local x = (SCREEN_W - #s * 10 * scale) // 2
    ioports.gpu.texture = -1
    for i = 1, #s do
        spr(string.byte(s, i), x + (i - 1) * 10 * scale, y,
            scale, scale, nil, 0xFF00FFFF)     -- jaune, 0xAABBGGRR
    end
    ioports.gpu.multiply = 0xFFFFFFFF
end

function draw_hud(name)
    ioports.gpu.multiply = 0xFFFFFFFF
    print(10, 6, "SCORE")
    print(70, 6, string.format("%06d", score)) -- une nouvelle chaîne à chaque trame !
    ioports.gpu.texture = SHEET
    for i = 0, lives - 1 do
        spr(REG_LIFE, 300 + 26 * i, 16)
    end
    ioports.gpu.multiply = 0xFFFFFFFF
    print(SCREEN_W - 10 - #name * 10, 6, name)
end

-- Les couches de l'arrière vers l'avant, puis les objets, puis le HUD.
function draw_level(name)
    draw_backdrop(camera)
    draw_ground()
    draw_tanks()
    draw_drones()
    draw_shots()
    draw_blasts()
    draw_ship()
    draw_hud(name)
end

------------------------------------------------------------------------
-- Les écrans.  Chacun exécute sa propre boucle de trames et renvoie le suivant
------------------------------------------------------------------------
function run_title()
    local cam = 0
    local go = false
    while not go do
        read_pad()
        cam = cam + 1                          -- l'arrière-plan dérive
        go = pad_start or pad_a_press
        ioports.gpu.clear(0xFF000000)
        draw_backdrop(cam)
        draw_big("STARFALL", 110, 4)
        print_centered("D-PAD: FLY    A: FIRE    START: PAUSE", 200)
        if (frame // 30) % 2 == 0 then print_centered("PRESS START", 260) end
        end_frame()
    end
    return STATE_PLAY
end

-- Un niveau, de sa première trame à sa fin.  Renvoie comment il s'est terminé
-- (PHASE_CLEARED ou PHASE_LOST).  Ce que cette fonction alloue (les
-- vagues, le nom) est libéré par l'arena.release de l'appelant.
function play_level(n)
    start_level(n)
    local waves = build_waves(n)
    local name = "SECTOR " .. n
    local paused = false
    music.play(THEME, 0, true, 0.7)            -- depuis le début, en boucle
    local over = false
    while not over do
        local fm = arena.mark()                -- l'arène propre à la trame
        read_pad()
        if pad_start then
            paused = not paused
            if paused then music.pause(0) else music.resume(0) end
        end
        if not paused then
            update_level(waves)
            over = level_over()
        end
        ioports.gpu.clear(0xFF000000)
        draw_level(name)
        arena.release(fm)                      -- libère la chaîne du score
        end_frame()
    end
    music.stop(0)
    return phase
end

-- La partie : niveau 1, puis niveau 2, avec le score et les vies conservés.
function run_game()
    score = 0
    lives = 3
    local result = PHASE_PLAYING
    for n = 1, 2 do
        local m = arena.mark()                 -- le niveau commence : ouvrir une arène
        result = play_level(n)
        arena.release(m)                       -- le niveau se termine : tout libérer
        if result == PHASE_LOST then break end
    end
    won = (result == PHASE_CLEARED)
    return STATE_END
end

function run_end()
    local m = arena.mark()
    local digits = string.format("%06d", score)
    local headline = "GAME OVER"
    if won then headline = "YOU WIN" end
    local go = false
    while not go do
        read_pad()
        go = pad_start
        ioports.gpu.clear(0xFF000000)
        draw_big(headline, 110, 3)
        print_centered("SCORE", 190)
        print(290, 215, digits)
        print_centered("PRESS START", 280)
        end_frame()
    end
    arena.release(m)
    return STATE_TITLE
end

function main()
    local state = STATE_TITLE
    while true do
        if state == STATE_TITLE then
            state = run_title()
        elseif state == STATE_PLAY then
            state = run_game()
        else
            state = run_end()
        end
    end
end
```

</details>

## Compilez-le

Depuis `examples/scroller/`, avec les DevTools de Vircon32 (`assemble`,
`packrom`, `png2vircon`, `wav2vircon`) et `v32lua` dans votre `PATH` (voir
[02-installing.md](02-installing.fr.md)) :

```sh
python3 make_assets.py       # facultatif : les ressources sont versionnées (bibliothèque standard uniquement)
v32lua -o obj/scroller.asm scroller.lua
./Make.sh                    # sous Windows : Make.bat
```

La première exécution de `v32lua` écrit `obj/scroller.asm`, `obj/scroller.xml` et les
scripts de compilation ; `Make.sh` refait la compilation, assemble, convertit les deux PNG
et les cinq WAV, et empaquette `bin/scroller.v32`. Les cartes de tuiles n'ont besoin d'aucune
étape de conversion : elles sont intégrées au programme. L'indication `--#gc arena` est
dans le source : les scripts n'ont donc besoin d'aucune option ; pour une version vérifiée, compilez
la première fois avec `--gc-check` (`v32lua --gc-check -o obj/scroller.asm
scroller.lua`) et le `Make.sh` généré le répète. `rm -rf bin obj Make.sh
Make.bat` fait le ménage. Voir [04-build-pipeline.md](04-build-pipeline.fr.md).

Pour surveiller le tas pendant que le jeu tourne, avec v32sim :

```sh
v32sim -r --fast --max-frames=3300 --input='START@60-62,A@100-3300' --heap=obj/scroller.asm bin/scroller.v32
```

(`-r` lance l'exécution sans s'arrêter à l'invite.) `used` devrait revenir à la
même valeur à chaque trame d'un niveau, et redescendre à sa fin ; voir le
[chapitre 13](13-memory-and-arenas.fr.md#mesurer-le-tas).

Chaque étape se compile de la même façon depuis son propre dossier, par exemple
`cd steps/step7`. Les dossiers des étapes ne sont **pas modifiés à la main** :
`steps/src/scroller.lua` est la source maîtresse annotée, dans laquelle une ligne `--@ N`
ouvre un bloc qui existe à partir de l'étape N (`--@ N-M` : seulement dans les étapes N à
M), `--@ end` le ferme, et un marqueur en fin de ligne s'applique à cette
ligne ; `python3 steps/make_steps.py` écrit `steps/step1` à `steps/step8`
ainsi que le jeu terminé. Les listings de ce chapitre sont découpés dans ces
fichiers.

## Idées pour aller plus loin

* **Précalculer le sol.** `ground_top` parcourt une colonne à chaque
  trame pour chaque char. Construisez un tableau des 100 hauteurs du sol quand le
  niveau commence, dans l'arène du niveau, et lisez-le à la place.
* **Un boss** à la fin du niveau 2, avec une barre de vie dessinée avec `rectfill`.
* **Plus de types d'ennemis** : un type d'enregistrement avec ses propres fonctions `update_` et `draw_`,
  un nouveau numéro de type dans les vagues, une nouvelle réserve.
* **Des bonus** lâchés par les chars : tir double, bouclier, vitesse.
* **Un meilleur score** sauvegardé sur la carte mémoire, comme dans
  [Snake](11-tutorial-snake.fr.md#étape-8--un-meilleur-score-sur-la-carte-mémoire),
  et affiché sur l'écran titre.
* **Plus de niveaux.** Un niveau, c'est une carte, une vitesse de défilement et une liste de vagues : un
  troisième niveau, c'est un troisième CSV, un `--#tilemap` et une branche dans `tile_at` et
  `draw_ground`, puisqu'une carte doit être nommée dans le source.
* **Créer les cartes dans Tiled.** Dessinez une carte, exportez le calque en CSV et gardez les
  numéros de tuile égaux aux numéros de région.
* **Deux joueurs**, avec `btn(id, 1)` et un second vaisseau.

---

← [11. Tutoriel : Snake](11-tutorial-snake.fr.md) · [Index](README.fr.md) · [13. Mémoire, arènes et ramasse-miettes](13-memory-and-arenas.fr.md) →
