[English](14-tilemaps-and-saves.md) | [Español](14-tilemaps-and-saves.es.md) | **Français**

# 14. Cartes de tuiles et sauvegardes

Deux fonctionnalités dont la plupart des jeux ont besoin tôt ou tard, et que v32lua
prend en charge directement : les **cartes de tuiles** (des dispositions de niveau stockées dans la cartouche et
dessinées tuile par tuile) et la **carte mémoire** (le périphérique de sauvegarde persistant
de la console). Toutes deux fonctionnent par mots et toutes deux ont quelques pièges
qu'il vaut mieux apprendre ici que dans un rapport de bogue.

Ce chapitre comporte trois programmes d'exemple complets dans
[`examples/ch14-tilemap-save/`](examples/ch14-tilemap-save/) : une
promenade à défilement horizontal dans un niveau de tuiles, avec une caméra et des collisions,
une salle à deux calques lue dans une carte Tiled, et un enregistrement de sauvegarde avec une
somme de contrôle.

## Sommaire

- [Les cartes de tuiles](#les-cartes-de-tuiles)
  - [Déclarer une carte de tuiles](#déclarer-une-carte-de-tuiles)
  - [Le format CSV et ses limites](#le-format-csv-et-ses-limites)
  - [Les cartes Tiled (.tmx)](#les-cartes-tiled-tmx)
  - [Les constantes de taille](#les-constantes-de-taille)
  - [tilemap.get, tilemap.set, tilemap.render](#tilemapget-tilemapset-tilemaprender)
  - [D'abord en ROM, en RAM à la première écriture](#dabord-en-rom-en-ram-à-la-première-écriture)
  - [Deux calques d'un .tmx](#deux-calques-dun-tmx)
  - [Dessiner une carte qui défile avec une caméra](#dessiner-une-carte-qui-défile-avec-une-caméra)
  - [Les collisions avec les tuiles](#les-collisions-avec-les-tuiles)
  - [Le programme complet](#le-programme-complet)
- [La carte mémoire](#la-carte-mémoire)
  - [Le modèle matériel](#le-modèle-matériel)
  - [L'API memcard](#lapi-memcard)
  - [Sans carte](#sans-carte)
  - [Un format de sauvegarde robuste](#un-format-de-sauvegarde-robuste)
  - [Sauvegarder des tables](#sauvegarder-des-tables)
  - [Tester les sauvegardes](#tester-les-sauvegardes)

## Les cartes de tuiles

Une carte de tuiles est une grille de nombres. v32lua ne donne à la grille aucune
signification intégrée, mais la signification naturelle, et celle que suppose `tilemap.render()`, est
que chaque nombre est un **identifiant de région du GPU** : l'identifiant que vous passeriez à
`spr()` pour dessiner cette tuile.

Les cartes de tuiles de v32lua sont volontairement modestes : une grille plate par
déclaration, pas de tuiles animées, pas de listes d'objets. Les calques, ce sont
plusieurs cartes de tuiles dessinées dans l'ordre ; tout le reste relève de la logique de votre jeu.

### Déclarer une carte de tuiles

Comme les textures et les sons, une carte de tuiles se déclare avec une indication `--#` en
haut du source :

```lua
--#texture TILES "assets/tiles.png"
--#tilemap LEVEL "assets/level.csv"
```

`LEVEL` devient un **nom connu à la compilation**. Ce n'est pas une valeur Lua : vous
ne pouvez pas le stocker dans une variable, le passer à une fonction ni le calculer. Il
ne peut apparaître que comme premier argument de `tilemap.get`, `tilemap.set`
et `tilemap.render`, et le compilateur le résout en la taille de la carte et son
emplacement en ROM. Un second `--#tilemap` portant le même nom est une erreur de
compilation.

Contrairement aux textures et aux sons, une carte de tuiles n'est **pas** une ressource de la cartouche :
rien n'est ajouté au XML, et `packrom` ne la voit jamais. Ses cases sont
écrites directement dans le programme sous forme de constantes : une carte de tuiles fait donc
partie de la ROM de code de la cartouche. (Voir
[la chaîne de compilation](04-build-pipeline.fr.md) pour les autres indications `--#`.)

> [!NOTE]
> Le chemin d'un fichier `--#tilemap` est résolu relativement au dossier du
> **fichier source que vous compilez**, comme les chemins des textures et des sons
> (y compris quand l'indication se trouve dans un fichier inclus par `--#include`) : la compilation
> fonctionne donc depuis n'importe quel répertoire courant (`v32lua -o obj/game.asm
> examples/api-tour/api_tour.lua` lancé depuis la racine du dépôt trouve
> `examples/api-tour/assets/level.csv`). Un chemin absolu est utilisé tel
> quel. Si le fichier est introuvable, le message indique où le compilateur
> a cherché :
>
> ```text
> [Semantic Error] on line 1: --#tilemap 'M': could not open 'sub/missing.csv' (a tilemap path is relative to the source file's folder, not to the current directory; tried 'a/sub/missing.csv')
> ```

### Le format CSV et ses limites

Le fichier est du texte brut, une ligne de la carte par ligne de texte, avec des identifiants de tuile séparés
par des virgules :

```text
2,2,2,3,2,2
1,1,1,1,1,1
```

Les règles, d'après l'analyseur :

* Le **nombre de lignes** est la hauteur ; le nombre de valeurs de la **première
  ligne** est la largeur. Chaque autre ligne doit avoir exactement ce nombre de
  valeurs, sinon la compilation s'arrête avec une erreur qui nomme la ligne.
* Les lignes vides sont sautées, un `\r` final ou des espaces sont supprimés : un
  fichier créé sous Windows fonctionne donc.
* Les valeurs sont lues comme des entiers. Tout ce qui n'est pas un nombre se lit comme
  0 (ce n'est pas une erreur). Les valeurs négatives sont acceptées.
* Il n'y a pas d'en-tête, pas de syntaxe de commentaire et pas de guillemets. Un
  calque exporté depuis Tiled (« Export As... CSV ») est déjà dans ce format.
* L'extension du fichier n'a pas d'importance : la démo fournie avec v32lua
  utilise `.map`, les exemples d'ici utilisent `.csv`.
* La carte coûte **un mot de ROM par case**. Une carte de 64 x 11 fait 704
  mots. Il n'y a pas d'autre limite stricte de taille que le budget de ROM de la cartouche
  (le code et les données constantes doivent se trouver dans les 4M premiers mots, voir le
  [NaN-boxing](16-advanced-features.fr.md#le-nan-boxing-avec-un-peu-de-détail)).

L'identifiant de tuile 0 n'est qu'un nombre. Si vous l'utilisez pour « vide », dites-le dans votre
code : soit sautez-le vous-même, soit passez-le comme `skip_id` à
`tilemap.render()`.

### Les cartes Tiled (.tmx)

La même indication lit aussi une carte enregistrée par
[Tiled](https://www.mapeditor.org) : il n'y a donc pas d'étape
d'exportation (il faut v32lua `20261224-dev` ou plus récent). Une
indication est un calque de tuiles : le premier, ou celui dont le nom
suit le chemin.

```lua
--#tilemap LEVEL "assets/level.tmx"          -- the map's first tile layer
--#tilemap WALLS "assets/level.tmx" "walls"  -- the layer called "walls"
```

Un `.tmx` peut se dessiner dans Tiled ou dans l'éditeur de cartes de
tuiles de l'[IDE v32emu](../v32emu-ide.fr.md). Les règles :

* Les numéros sont ceux du `tiled2vircon` officiel : les tuiles se
  comptent à partir de 0, ligne par ligne, celle du haut d'abord, et
  **une case vide vaut aussi 0**. Laissez vide la première tuile de
  l'image du jeu de tuiles, pour que 0 n'ait qu'un sens. Un export CSV de
  Tiled écrit -1 pour une case vide : changez `skip_id` ou vos tests quand
  une carte passe de `.csv` à `.tmx`.
* Les tuiles retournées ou pivotées ne gardent que leur numéro, avec un
  avertissement.
* Les données d'un calque peuvent être en CSV, XML ou Base64 (brut, zlib
  ou gzip). Les cartes infinies et Zstandard ne sont pas lus.
* Le chemin suit les règles ci-dessus. Un calque absent est une erreur qui
  énumère les calques présents :

```text
[Semantic Error] on line 1: --#tilemap 'M': "assets/level.tmx" has no layer "nope"; it has "scenery", "walls"
```

**Un `.vmap` dans `--#tilemap`.** `--#tilemap` accepte aussi un `.vmap`, avec la largeur de la carte en tuiles après le fichier et, au choix, sa hauteur (demande v32lua `20261229-dev` ou plus récent) : `--#tilemap WALLS "obj/walls.vmap" 20 11`. Le fichier ne contient que les numéros des tuiles : la largeur est donc obligatoire ; `WALLS_WIDTH` et `WALLS_HEIGHT` sont définies, mais pas les deux tailles d'une tuile. Donnez aussi la hauteur : elle est vérifiée, alors qu'une largeur fausse qui divise le nombre de tuiles passe inaperçue et déforme la carte. Si vous avez le `.tmx`, le nommer est plus simple. Un `tiled2vircon` publié (jusqu'à la v26.11.05) écrit un `.vmap` défectueux quand le Tile Layer Format de la carte est Base64 : mettez-le en CSV, ou convertissez avec MEDIAtoVIRCON.

### Les constantes de taille

Chaque carte de tuiles vient avec `NAME_WIDTH` et `NAME_HEIGHT`, sa taille
en tuiles, depuis un `.csv` comme depuis un `.tmx`. Un `.tmx` donne aussi
`NAME_TILE_WIDTH` et `NAME_TILE_HEIGHT`, la taille d'une tuile en pixels ;
un `.csv` ou un `.vmap` ne l'enregistre pas. Ce sont des nombres fixés avant l'exécution
de votre première instruction : le programme n'a pas à répéter ce que dit
le fichier :

```lua
MAP_W = LEVEL_WIDTH      -- instead of MAP_W = 64, "must match the file"
MAP_H = LEVEL_HEIGHT
```

Un nom que votre programme affecte au niveau supérieur, ou déclare comme
fonction, reste le vôtre et ne reçoit pas la constante.

### tilemap.get, tilemap.set, tilemap.render

```text
tilemap.get(NAME, x, y)        -> number, or nil when out of bounds
tilemap.set(NAME, x, y, v)     -> v   (out-of-bounds write: silent no-op)
tilemap.render(NAME, sx, sy, w, h, x, y, tile_w, tile_h [, skip_id])
```

| Appel | Sémantique |
| --- | --- |
| `tilemap.get(NAME, x, y)` | `x` est la colonne et `y` la ligne, toutes deux **à partir de 0** (contrairement aux tables Lua). Hors limites sur l'un ou l'autre axe, dans un sens ou dans l'autre, donne `nil`. Lire depuis la ROM ne coûte pas de RAM. |
| `tilemap.set(NAME, x, y, v)` | Stocke `v` (n'importe quel nombre, **non** borné à 0 à 255 ; un identifiant de région peut être plus grand). Les écritures hors limites ne font rien. Le premier appel sur une carte de tuiles donnée la promeut en RAM (section suivante). |
| `tilemap.render(NAME, sx, sy, w, h, x, y, tile_w, tile_h [, skip_id])` | Dessine le bloc de `w` x `h` cases commençant à la case `(sx, sy)` à l'écran au pixel `(x, y)`, un `spr(tile_value, screen_x, screen_y)` par case, les cases étant espacées de `tile_w` et `tile_h` pixels. Lit la copie promue en RAM s'il y en a une : les modifications sont donc visibles. Ne promeut jamais. |

Les détails de `render` qui comptent :

* `sx` et `sy` sont **bornés** à `0 .. max(0, dimension - w_or_h)` :
  vous pouvez donc pousser une position de défilement au-delà du bord sans dessiner
  n'importe quoi. Gardez `w` et `h` au plus égaux à la taille de la carte : une fenêtre plus large que
  la carte n'est pas bornée, et ses cases en trop sont lues au mauvais endroit
  (l'indice déborde sur la ligne suivante).
* `tile_w` et `tile_h` sont obligatoires. Ils ne règlent que l'*espacement* ;
  chaque région est dessinée à sa propre taille native : une région plus étroite
  se place donc contre le bord gauche de sa case.
* `skip_id` supprime l'appel à `spr()` pour les cases qui lui sont égales (aucun dessin
  du tout), ce qui est la façon économique de laisser vides les cartes clairsemées.
* Elle défile par **cases entières**, pas par pixels. Il n'y a pas de décalage
  fractionnaire ; voir [plus bas](#dessiner-une-carte-qui-défile-avec-une-caméra) pour un
  défilement fluide au pixel près, fait à la main.
* Chaque case dessinée est un dessin du GPU : le coût est donc le nombre de cases
  multiplié par le coût habituel de `spr()` et par le budget de pixels (voir
  [le budget de pixels du GPU](../asmref.fr.md#budget-de-pixels-du-gpu)).

Passer des nombres entiers pour `x` et `y` est la bonne habitude ; les coordonnées
fractionnaires sont converties en entiers par la conversion matérielle, et vous
ne devriez pas dépendre de la manière dont elle le fait.

### D'abord en ROM, en RAM à la première écriture

Une carte de tuiles commence sa vie **en lecture seule, en ROM**. `tilemap.get` et
`tilemap.render` la lisent directement là, sans coût en RAM.

Le *premier* `tilemap.set()` sur une carte de tuiles donnée la promeut : l'environnement d'exécution
alloue `width x height` mots sur le tas, y copie chaque case,
et à partir de là la carte de tuiles est un tableau en RAM. Les écritures suivantes y vont
directement. La promotion se fait carte par carte : modifier une carte ne touche donc pas
les autres.

Conséquences :

* **Prévoyez la RAM** : une carte de 64 x 11 fait 704 mots une fois modifiée, une carte de 256 x 64
  en fait 16 384. C'est une allocation unique.
* La copie est faite **dans l'arène ouverte à ce moment-là, quelle qu'elle soit**,
  mais l'environnement d'exécution l'épingle : une libération d'arène ne la libère donc jamais. Malgré tout,
  l'habitude la plus propre est de faire le premier `set` en dehors de toute arène.
* Une copie n'est **pas réinitialisée** quand le joueur meurt ou qu'un niveau recommence. Si
  vous voulez retrouver une carte intacte, vous devez réécrire les cases vous-même
  (ou garder une table séparée « quels blocs sont encore là », ce que
  fait la démo Breakout fournie : la carte de tuiles est la conception immuable du
  niveau, et une table garde trace de ce qui a été détruit).

### Deux calques d'un .tmx

[`examples/ch14-tilemap-save/layers.lua`](examples/ch14-tilemap-save/layers.lua)
lit deux calques de
[`assets/level.tmx`](examples/ch14-tilemap-save/assets/level.tmx), une
salle de 20 x 11 : `scenery`, qui est seulement dessiné, et `walls`, qui
est dessiné et arrête aussi le joueur. La première tuile de `layers.png`
est vide : `tilemap.render()` reçoit donc 0 comme `skip_id`, et
l'identifiant d'une région est le numéro de la tuile. La croix
directionnelle déplace le joueur.

![Une salle aux murs de briques, des buissons verts et un petit joueur jaune arrêté contre un mur qui pend du plafond](images/ch14-layers.png)

<details>
<summary>layers.lua</summary>

```lua
--#title "Ch14: two layers from a .tmx"
--#texture TILES "assets/layers.png"
--#tilemap SCENERY "assets/level.tmx"            -- le premier calque de tuiles
--#tilemap WALLS   "assets/level.tmx" "walls"    -- le calque nommé walls

PLAYER = 3               -- région du joueur (les murs sont la tuile 2)
SIZE   = 24              -- le joueur fait 24 x 24 pixels
px, py = 64, 64

function define_region(id, x, w, h)
    ioports.gpu.region = id
    ioports.gpu.minX = x
    ioports.gpu.minY = 0
    ioports.gpu.maxX = x + w - 1
    ioports.gpu.maxY = h - 1
    ioports.gpu.hotX = x
    ioports.gpu.hotY = 0
end

function init()
    ioports.gpu.texture = TILES
    define_region(1, 32, 32, 32)          -- la région n est la tuile n : le buisson
    define_region(2, 64, 32, 32)          -- la brique
    define_region(PLAYER, 96, SIZE, SIZE)
end

-- Y a-t-il un mur sous le pixel (x, y) ?  Hors de la carte, tilemap.get()
-- donne nil, qui n'est pas 0 non plus : l'extérieur est donc solide.
function wall_at(x, y)
    return tilemap.get(WALLS, x // WALLS_TILE_WIDTH, y // WALLS_TILE_HEIGHT) ~= 0
end

-- la boîte du joueur peut-elle avoir son coin supérieur gauche en (x, y) ?
function free(x, y)
    local r, b = x + SIZE - 1, y + SIZE - 1
    return not (wall_at(x, y) or wall_at(r, y) or wall_at(x, b) or wall_at(r, b))
end

function draw_layers()
    tilemap.render(SCENERY, 0, 0, SCENERY_WIDTH, SCENERY_HEIGHT, 0, 0,
                   SCENERY_TILE_WIDTH, SCENERY_TILE_HEIGHT, 0)    -- 0 : sauter le vide
    tilemap.render(WALLS, 0, 0, WALLS_WIDTH, WALLS_HEIGHT, 0, 0,
                   WALLS_TILE_WIDTH, WALLS_TILE_HEIGHT, 0)
end

function game_loop()
    local dx, dy = 0, 0
    if btn(0) then dx = -2 end
    if btn(1) then dx = 2 end
    if btn(2) then dy = -2 end
    if btn(3) then dy = 2 end
    if free(px + dx, py) then px = px + dx end    -- un axe à la fois
    if free(px, py + dy) then py = py + dy end

    ioports.gpu.clear(rgba(100, 170, 255))
    draw_layers()
    spr(PLAYER, px, py)
end
```

</details>

```sh
cd examples/ch14-tilemap-save
v32lua -o obj/layers.asm layers.lua && ./Make.sh      # bin/layers.v32
```

Rien dans le programme ne dit la taille de la carte ni de ses tuiles.
Changez la carte, recompilez, et les boucles et les collisions suivent.

### Dessiner une carte qui défile avec une caméra

Le défilement le plus simple tient en un appel à `tilemap.render` :

```lua
-- 20 colonnes x 6 lignes de cases de 32 pixels, à partir de la colonne "col"
tilemap.render(LEVEL, col, 0, 20, 6, 0, 0, 32, 32)
```

Changer `col` d'une unité déplace l'image de 32 pixels. C'est très bien pour un
jeu de réflexion ou un donjon sur grille (la démo fournie
`demos/api_tilemap` fait exactement cela), mais pour un jeu de plateformes, vous voulez que le
monde glisse pixel par pixel. Pour cela, dessinez les cases vous-même :
la position en pixels de la caméra est découpée en une partie en tuiles entières et un
reste inférieur à une tuile.

```mermaid
flowchart LR
    C["x de la caméra en pixels (cam_x)"] --> F["première colonne = cam_x // 32"]
    C --> R["décalage = cam_x - first * 32 (0 à 31)"]
    F --> D["dessiner les colonnes first .. first + 20"]
    R --> D
    D --> S["chaque case en i * 32 - shift"]
```

```lua
local first = cam_x // TILE                 -- première colonne visible
local shift = cam_x - first * TILE          -- de combien de pixels elle est coupée
for ty = 0, MAP_H - 1 do
    for i = 0, 20 do                        -- une colonne de plus, pour le décalage
        local t = tilemap.get(LEVEL, first + i, ty)
        if t ~= nil and t ~= 0 then
            spr(t, i * TILE - shift, ty * TILE)
        end
    end
end
```

Pourquoi cela fonctionne, pas à pas :

1. Un écran de 640 pixels montre 20 colonnes entières de 32 pixels, mais quand la
   caméra n'est pas alignée sur une limite de tuile, il faut aussi voir le bord droit d'une
   21e colonne. D'où la boucle `0 .. 20`.
2. `cam_x // TILE` est la colonne sous le bord gauche de la caméra, `shift` est
   la distance à laquelle ce bord pénètre dans cette colonne. Chaque case est dessinée `shift`
   pixels plus à gauche que sa position sur la grille.
3. `tilemap.get` renvoie `nil` quand `first + i` dépasse l'extrémité droite de
   la carte, ce que gère le test `t ~= nil` : la boucle n'a donc besoin d'aucune
   borne à elle. (C'est la caméra que vous bornez.)
4. La caméra suit le joueur et est bornée à la carte :

   ```lua
   cam_x = px + PW // 2 - VIEW_W // 2        -- centrer sur le joueur
   if cam_x < 0 then cam_x = 0 end
   if cam_x > CAM_MAX then cam_x = CAM_MAX end   -- CAM_MAX = largeur de la carte - écran
   ```
5. Ce qui n'est pas une tuile (le joueur, les ennemis) est dessiné en
   `world_x - cam_x`. Tout dans la logique du jeu reste en coordonnées du **monde** ;
   seul le dessin soustrait la caméra.

Le coût est d'environ 21 x 11 = 231 paires `tilemap.get` + `spr` par trame. C'est
largement dans le budget de 250 000 cycles d'une trame à ces tailles ; si vous descendez
à des tuiles de 16 pixels (environ 900 cases), mesurez avec `system.cycles()` (voir le
[chapitre 6](06-game-loop-and-timing.fr.md)), et envisagez `skip_id` ou de ne
dessiner que les cases non vides. Le budget de pixels (voir le
[budget de pixels du GPU](../asmref.fr.md#budget-de-pixels-du-gpu)) est rarement la limite
pour des tuiles : 231 cases de 32 x 32 font environ 237 000 pixels sur un budget de 2 073 600
par trame.

### Les collisions avec les tuiles

Une collision avec une carte de tuiles est une consultation, pas une recherche. Pour demander « le
joueur est-il dans un mur ? », convertissez les coins de la boîte du joueur en coordonnées de
tuile avec `//` et testez les tuiles qu'ils touchent :

```lua
function solid(tx, ty)
    local t = tilemap.get(LEVEL, tx, ty)
    if t == nil then
        return tx < 0 or tx >= MAP_W      -- sur les côtés, les bords de la carte sont des murs
    end
    return t == 1 or t == 2               -- les identifiants de tuile 1 et 2 sont solides
end

function hits_solid(x, y)                 -- boîte dont le coin supérieur gauche est en (x, y)
    local x0 = x // TILE
    local x1 = (x + PW - 1) // TILE
    local y0 = y // TILE
    local y1 = (y + PH - 1) // TILE
    for ty = y0, y1 do
        for tx = x0, x1 do
            if solid(tx, ty) then return true end
        end
    end
    return false
end
```

Une boîte d'au plus 32 x 32 pixels touche au plus quatre tuiles : cela fait donc une
poignée de consultations. Deux détails rendent cela robuste :

* **Déplacez-vous sur un axe à la fois, un pixel à la fois.** Se déplacer en X, tester,
  puis se déplacer en Y, tester, permet au joueur de glisser le long des murs au lieu de
  s'y coller, et des pas d'un pixel garantissent qu'un joueur rapide ne peut jamais sauter par-dessus un
  mur fin. Avec des vitesses de quelques pixels par trame, cela fait quelques
  appels à `hits_solid` et c'est peu coûteux. La boucle de l'exemple est :

  ```lua
  function move_x(dx)
      local step = 1
      if dx < 0 then step = -1 end
      for i = 1, math.abs(dx) do
          if hits_solid(px + step, py) then
              vx = 0
              return
          end
          px = px + step
      end
  end
  ```
* **Ce que signifie `nil`** est une décision. Au-dessus et en dessous de la carte, cela signifie
  « rien ici » (un trou est donc un espace ouvert, et le joueur peut tomber
  hors de la carte et être replacé). Sur les côtés, c'est un mur. Choisissez pour chaque jeu.

Les *propriétés* de tuile autres que « solide » reposent sur la même idée : gardez une table
indexée par identifiant de tuile (`SOLID[t]`, `DAMAGE[t]`) ou comparez des intervalles
(`t >= 10 and t < 20` signifie « échelle »). Les identifiants ne sont que des nombres.

Les objets à ramasser modifient la carte. L'exemple retire une pièce avec
`tilemap.set(LEVEL, tx, ty, 0)`, ce qui est aussi le moment où la carte est
promue en RAM.

### Le programme complet

[`examples/ch14-tilemap-save/tilemap_walk.lua`](examples/ch14-tilemap-save/tilemap_walk.lua)
est complet. Ses ressources sont générées par
[`make_assets.py`](examples/ch14-tilemap-save/make_assets.py) (bibliothèque
standard de Python et Pillow) : une planche de 128 x 32 avec trois tuiles de 32 x 32
(herbe, terre, pièce) et un joueur de 20 x 28, plus un `level.csv` de 64 x 11.
Le programme tire la taille de la carte de `LEVEL_WIDTH` et `LEVEL_HEIGHT`.
Commandes : gauche et droite pour marcher, A pour sauter.

<details>
<summary>tilemap_walk.lua</summary>

```lua
--#title "Ch14: tilemap, camera, collision"
--#texture TILES "assets/tiles.png"
--#tilemap LEVEL "assets/level.csv"

-- Une carte de tuiles de 64 x 11, tuiles de 32 px, défilement fluide au pixel avec une caméra,
-- collisions avec les tuiles, et pièces ramassées avec tilemap.set().

TILE     = 32
MAP_W    = LEVEL_WIDTH   -- en tuiles : fourni par --#tilemap LEVEL (64)
MAP_H    = LEVEL_HEIGHT  -- (11)
VIEW_W   = 640
CAM_MAX  = MAP_W * TILE - VIEW_W      -- la caméra ne montre jamais au-delà de la carte

REGION_PLAYER = 4
PW, PH   = 20, 28        -- boîte de collision du joueur en pixels

START_X, START_Y = 64, 260

px, py   = START_X, START_Y
vx, vy   = 0, 0
on_floor = false
coins    = 0
cam_x    = 0

function define_region(id, x, y, w, h)
    ioports.gpu.region = id
    ioports.gpu.minX = x
    ioports.gpu.minY = y
    ioports.gpu.maxX = x + w - 1
    ioports.gpu.maxY = y + h - 1
    ioports.gpu.hotX = x
    ioports.gpu.hotY = y
end

function init()
    ioports.gpu.texture = TILES
    define_region(1,  0, 0, 32, 32)      -- herbe
    define_region(2, 32, 0, 32, 32)      -- terre
    define_region(3, 64, 0, 32, 32)      -- pièce
    define_region(REGION_PLAYER, 96, 0, 20, 28)
end

-- La tuile de la colonne tx, ligne ty est-elle solide ?  Sur les côtés, les bords
-- de la carte comptent comme des murs ; au-dessus et en dessous, c'est ouvert (tomber, c'est un trou).
function solid(tx, ty)
    local t = tilemap.get(LEVEL, tx, ty)
    if t == nil then
        return tx < 0 or tx >= MAP_W
    end
    return t == 1 or t == 2
end

-- Une boîte de joueur dont le coin supérieur gauche est en (x, y) chevauche-t-elle une tuile solide ?
function hits_solid(x, y)
    local x0 = x // TILE
    local x1 = (x + PW - 1) // TILE
    local y0 = y // TILE
    local y1 = (y + PH - 1) // TILE
    for ty = y0, y1 do
        for tx = x0, x1 do
            if solid(tx, ty) then return true end
        end
    end
    return false
end

-- Se déplacer d'un pixel à la fois pour qu'un joueur rapide ne puisse jamais sauter un mur.
function move_x(dx)
    local step = 1
    if dx < 0 then step = -1 end
    for i = 1, math.abs(dx) do
        if hits_solid(px + step, py) then
            vx = 0
            return
        end
        px = px + step
    end
end

function move_y(dy)
    local step = 1
    if dy < 0 then step = -1 end
    on_floor = false
    for i = 1, math.abs(dy) do
        if hits_solid(px, py + step) then
            if step > 0 then on_floor = true end
            vy = 0
            return
        end
        py = py + step
    end
end

-- Ramasser chaque tuile de pièce que touche la boîte du joueur.  Le premier tilemap.set()
-- copie toute la carte de la ROM vers la RAM (une fois) ; ensuite, c'est une simple écriture.
function collect_coins()
    local x0 = px // TILE
    local x1 = (px + PW - 1) // TILE
    local y0 = py // TILE
    local y1 = (py + PH - 1) // TILE
    for ty = y0, y1 do
        for tx = x0, x1 do
            if tilemap.get(LEVEL, tx, ty) == 3 then
                tilemap.set(LEVEL, tx, ty, 0)
                coins = coins + 1
            end
        end
    end
end

function update()
    vx = 0
    if btn(0) then vx = -3 end
    if btn(1) then vx = 3 end
    if btnp(5) and on_floor then vy = -14 end

    vy = vy + 1                       -- gravité
    if vy > 12 then vy = 12 end

    move_x(vx)
    move_y(vy)
    collect_coins()

    if py > MAP_H * TILE + 64 then    -- tombé dans un trou : on recommence
        px, py, vy = START_X, START_Y, 0
    end

    -- caméra : centrer sur le joueur, borner à la carte
    cam_x = px + PW // 2 - VIEW_W // 2
    if cam_x < 0 then cam_x = 0 end
    if cam_x > CAM_MAX then cam_x = CAM_MAX end
end

function draw()
    ioports.gpu.clear(100, 170, 255)

    -- Défilement fluide : dessiner les 21 colonnes qui peuvent être à l'écran, décalées
    -- vers la gauche de la partie de la position de la caméra inférieure à une tuile.
    local first = cam_x // TILE
    local shift = cam_x - first * TILE
    for ty = 0, MAP_H - 1 do
        for i = 0, 20 do
            local t = tilemap.get(LEVEL, first + i, ty)
            if t ~= nil and t ~= 0 then
                spr(t, i * TILE - shift, ty * TILE)
            end
        end
    end

    spr(REGION_PLAYER, px - cam_x, py)

    print(8, 8, "COINS")
    print(64, 8, coins)
end

function game_loop()
    update()
    draw()
end
```

</details>

Compilez-le depuis le dossier de l'exemple (pour que le chemin du `--#tilemap` soit résolu) :

```sh
cd examples/ch14-tilemap-save
python3 make_assets.py            # nécessaire seulement pour régénérer les ressources
v32lua --no-build-scripts -o /tmp/tilemap_walk.asm tilemap_walk.lua
```

Sans `--no-build-scripts`, `v32lua` écrit aussi un `Make.sh` qui
convertit le PNG, assemble et empaquette la cartouche ; voir le
[chapitre 4](04-build-pipeline.fr.md).

Remarques sur le code :

* Les définitions de régions ont lieu dans `init()`. Chaque région est un rectangle de
  la planche de texture plus un point d'ancrage ; ici, le point d'ancrage est le coin supérieur
  gauche, si bien que `spr(id, x, y)` place le coin en `(x, y)`. (Écrire
  `minX/minY` règle aussi le point d'ancrage, et l'exemple l'écrit de nouveau pour
  être explicite.)
* Les identifiants de tuile de la carte *sont* les identifiants de région (1 = herbe, 2 = terre, 3 = pièce),
  ce qui explique que la boucle de dessin puisse passer `t` directement à `spr()`.
* La physique du joueur n'utilise que des nombres entiers (vitesses de 3, saut de 14,
  gravité de 1) : les positions restent donc des entiers exacts en float32 et les
  consultations de tuiles par `//` sont toujours correctes.
* Rien n'alloue dans la trame : chaque valeur est un nombre et chaque
  chaîne est un littéral (voir le
  [chapitre 13](13-memory-and-arenas.fr.md#ce-qui-alloue-et-ce-qui-nalloue-pas)).
  La seule allocation est la copie de 704 mots, la première fois qu'une pièce est
  ramassée.

## La carte mémoire

### Le modèle matériel

La carte mémoire de Vircon32 est un périphérique distinct, qui ne fait partie ni de la RAM ni de la
ROM. Du point de vue du CPU, c'est un bloc de **262 144 mots**
(256k mots, 1 Mo) qui apparaît à `0x30000000`, et dont le contenu
**persiste** d'une exécution à l'autre : l'émulateur réécrit la carte dans son fichier
à la fin de chaque trame où elle a changé. (Le format du fichier se trouve dans la
[référence matérielle](../asmref.fr.md#fichier-de-carte-mémoire).) Il existe un
port en lecture seule, `MEM_Connected`, qui indique si une carte est insérée.

Selon la convention de la bibliothèque Vircon32 d'origine, les **20 premiers mots** de la
carte sont une *signature* du jeu (tout à zéro signifie une carte vide), qui permet à
un programme de distinguer « ma carte » de celle d'un autre jeu. v32lua garde la même
idée avec sa propre numérotation :

```text
0x30000000  +--------------------------------------+  position -24
            |  title / id: 20 words                |
            |  (memcard.title() reads and writes)  |  position -5
            +--------------------------------------+
            |  reserved, 3 words                   |  positions -4 .. -2
            +--------------------------------------+
            |  auto-append cursor                  |  position -1
0x30000018  +--------------------------------------+  position 0
            |  your data                           |
            |  ...                                 |
0x3003FFFF  +--------------------------------------+  last word
```

Une `position` est toujours relative au début de la **zone de données**
(`0x30000018`) : vos données de sauvegarde commencent donc à la position 0 et il y a
262 120 mots de données. Les positions négatives remontent dans le bloc du titre et
le curseur ; évitez-les, sauf si c'est voulu.

Comme tout est un mot, une carte ne stocke pas d'octets, de texte ni
d'objets : elle stocke des mots de 32 bits. Un nombre Lua est un float32 : un nombre
est donc stocké sous la forme du motif de bits de ce flottant et relu tel quel. Une chaîne
occupe *un mot par caractère*.

### L'API memcard

```text
memcard.save(value, position)  -> value   raw write of exactly one word
memcard.load(position)         -> value   raw read of exactly one word
memcard[position] = value      same as memcard.save(value, position)
memcard[position]              same as memcard.load(position)

memcard.save(value)            -> value   auto-append at the on-card cursor
memcard.load()                 -> value   same as memcard.load(0)
memcard.load_table(position)   -> table or nil
memcard.title(str_or_table)    -> nil     set the 20-word title/id
memcard.title()                -> table   read the 20-word title/id (1..20)
```

**Les formes à position explicite sont celles à utiliser pour les sauvegardes de jeu.** Elles
font exactement un mot, sans étiquette ni gestion interne, et ne coûtent presque
rien (une position constante se compile en une seule écriture). Deux mises en garde :

* Une position calculée à l'exécution est **bornée** à la plage de la carte
  au lieu de lever une erreur : un bogue dans votre arithmétique d'indices écrit donc
  dans le premier ou le dernier mot de la carte au lieu d'arrêter le
  programme. Vérifiez vos indices.
* Sauvegardez des *nombres* (et des booléens, et `nil`). `memcard.save(a_string, pos)`
  ou `memcard.save(a_table, pos)` avec une position explicite stocke un **pointeur**
  brut vers la RAM, qui n'a aucun sens après le démarrage suivant. Utilisez pour cela les
  formes étiquetées ci-dessous.

**La forme à ajout automatique** (`memcard.save(value)` sans position) garde un
curseur *sur la carte* (position -1, « combien de mots ont été ajoutés jusqu'ici »),
si bien que des sauvegardes répétées prolongent un journal au fil de nombreuses sessions. Elle
tient compte du type :

| Valeur | Ce qui est écrit | Mots |
| --- | --- | --- |
| Une chaîne | l'étiquette `1`, la longueur, puis un mot par caractère | 2 + longueur |
| Une table | l'étiquette `2`, le nombre de paires, puis clé et valeur pour chaque paire | 2 + 2 x paires |
| Un nombre, un booléen, `nil` ou une fonction | l'étiquette `0`, le mot brut | 2 |

`memcard.load()` sans position ne suit **pas** ce curseur ; elle
lit la position 0. Pour lire un journal, vous devez savoir où commence chaque enregistrement
(la valeur du curseur, `memcard.load(-1)`, vous dit où irait le *prochain*).
Pour une sauvegarde de jeu, vous ne voulez presque jamais de la forme à ajout automatique.

**`memcard.title(...)`** fixe ou lit le titre/identifiant de 20 mots de la carte. Une
chaîne est stockée à raison d'un caractère par mot (tronquée ou complétée par des zéros jusqu'à 20),
ou vous pouvez passer une table de 20 nombres pour un identifiant qui n'est pas du texte.
La lecture renvoie une **nouvelle** table de 20 nombres, indices 1 à 20 (les tables Lua
commencent à 1 ici), allouée sur le tas à chaque appel : lisez-la une seule fois.
Toute autre chose (un nombre, `nil`, une table contenant autre chose qu'un nombre) provoque une
panique à l'exécution, `RUNTIME ERROR: memcard.title() MUST BE STRING OR INDEXED
TABLE`. C'est l'étiquette propre de la carte, indépendante du `--#title` de votre
cartouche.

Les nombres passent par le float32 : un entier sauvegardé n'est donc exact que jusqu'à
2^24 = 16 777 216. Gardez les scores et les compteurs dans cette plage, ou répartissez une
valeur plus grande sur deux mots.

`memcard.*` n'est disponible que dans l'API native. Avec `--#api pico8`
et `--#api tic80`, c'est une erreur de compilation, car ces couches ont
leurs propres fonctions de sauvegarde (`dget`/`dset`, `pmem`) qui utilisent la même carte
avec une organisation différente ; les mélanger corromprait celle à laquelle vous
ne vous adressiez pas.

### Sans carte

La présence d'une carte est une propriété matérielle qui peut être fausse : le
joueur peut n'en avoir configuré aucune, ou n'en avoir branché aucune à l'émulateur. Dans
v32lua :

```lua
if ioports.mem.connected then
    -- on peut toucher à la carte sans risque
end
```

`ioports.mem.connected` est un vrai booléen (true ou false), pas un nombre.

La référence matérielle dit que la page de la carte mémoire n'est pas accessible quand
aucune carte n'est insérée. Y accéder est alors une erreur mémoire de la
console elle-même, que le BIOS signale sur son propre écran d'erreur système.
v32lua ne protège pas `memcard.load` et `memcard.save` par une vérification
de présence à votre place. Donc :

> [!IMPORTANT]
> Testez `ioports.mem.connected` avant **chaque** groupe d'accès à la carte,
> y compris `memcard.title()`, et décidez de ce que fait le jeu sans
> carte : en général, continuer à jouer et simplement ne pas sauvegarder.

Une bonne structure consiste à envelopper la carte dans deux fonctions (`load_game()` et
`save_game()`), qui commencent chacune par la vérification, comme le fait l'exemple ci-dessous :
le reste du jeu ne mentionne alors jamais la carte.

### Un format de sauvegarde robuste

Un enregistrement de sauvegarde doit survivre à trois choses : une carte vierge, les données de quelqu'un
d'autre au même endroit, et une version différente de votre propre jeu. La
défense habituelle est un petit en-tête et une somme de contrôle :

| Position | Contenu | Rôle |
| --- | --- | --- |
| 0 | `MAGIC` (un petit nombre improbable) | « ceci est une de mes sauvegardes » |
| 1 | `VERSION` | la version de l'organisation ; incrémentez-la quand l'organisation change |
| 2... | la charge utile | vos données |
| dernière | somme de contrôle de tout ce qui précède | détecte la corruption et les écritures partielles |

Les règles qui font que cela fonctionne :

1. **Validez dans l'ordre** : carte présente, nombre magique, version, somme de contrôle, et
   seulement ensuite utilisez la charge utile. Tout échec signifie « pas de sauvegarde », et
   le jeu repart de zéro. Ne vous fiez jamais à des valeurs de la charge utile que vous n'avez pas
   vérifiées.
2. **Écrivez tout d'un coup, la somme de contrôle en dernier.** L'émulateur sauvegarde
   la carte à la fin de la trame : un enregistrement écrit au cours d'une même
   trame est donc stocké en entier ou pas du tout. Si une sauvegarde s'étale sur plusieurs
   trames, écrivez la somme de contrôle en dernier, pour qu'une séquence à moitié finie échoue
   à la validation au lieu de paraître valide.
3. **Gardez chaque mot exact en float32.** Les nombres jusqu'à 2^24 sont exacts ;
   la somme de contrôle ci-dessous reste sous 65 521, si bien que son arithmétique ne sort jamais
   de cette plage.
4. **Réservez de la place.** Laissez des mots inutilisés, ou espacez largement vos enregistrements,
   pour qu'une version ultérieure puisse ajouter des champs. Incrémentez alors `VERSION`, et
   écrivez une migration (ou rejetez l'ancien format).
5. **Ne sauvegardez pas de pointeurs ni d'objets du tas.** Sauvegardez les nombres nécessaires pour
   les reconstruire.

```mermaid
flowchart TD
    A["load_game()"] --> B{"carte branchée ?"}
    B -- non --> N["repartir de zéro, sans sauvegarde"]
    B -- oui --> C{"mot 0 = MAGIC ?"}
    C -- non --> N2["carte vide ou étrangère : repartir de zéro"]
    C -- oui --> D{"VERSION connue ?"}
    D -- non --> N3["ancien format : migrer ou repartir de zéro"]
    D -- oui --> E{"somme de contrôle correcte ?"}
    E -- non --> N4["corrompue : repartir de zéro"]
    E -- oui --> OK["utiliser la charge utile"]
```

L'exemple
[`save_game.lua`](examples/ch14-tilemap-save/save_game.lua) met cela
en œuvre pour un enregistrement de cinq mots (nombre magique, version, meilleur score, nombre de parties,
somme de contrôle). Il fixe le titre de la carte, charge au démarrage, incrémente le nombre de
parties, et sauvegarde quand vous appuyez sur START :

<details>
<summary>save_game.lua</summary>

```lua
--#title "Ch14: a robust save record"

-- Un enregistrement de sauvegarde de cinq mots au début de la zone de données :
--
--   position 0   MAGIC     identifie « une sauvegarde de ce jeu »
--   position 1   VERSION   version de l'organisation, incrémentée quand l'organisation change
--   position 2   best      meilleur score
--   position 3   plays     nombre de fois où le jeu a été lancé
--   position 4   checksum  des positions 0..3
--
-- Chaque valeur est gardée sous 65521 pour que l'arithmétique de la somme de contrôle reste exacte
-- en float32 (mantisse de 24 bits).

MAGIC       = 0x5E3A            -- n'importe quel petit nombre improbable
VERSION     = 1
SAVE_BASE   = 0
SAVE_WORDS  = 5
SCORE_MAX   = 60000

best        = 0
plays       = 0
score       = 0
status      = "NO SAVE"

-- somme des quatre premiers mots pondérée par la position, modulo un nombre premier
function save_checksum()
    local s = 0
    for i = 0, SAVE_WORDS - 2 do
        s = (s * 31 + memcard.load(SAVE_BASE + i) % 65521) % 65521
    end
    return s
end

-- renvoie true quand un enregistrement valide a été trouvé et chargé dans best/plays
function load_game()
    if not ioports.mem.connected then
        status = "NO CARD"
        return false
    end
    if memcard.load(SAVE_BASE) ~= MAGIC then
        status = "EMPTY CARD"          -- jamais sauvegardée (ou les données de quelqu'un d'autre)
        return false
    end
    if memcard.load(SAVE_BASE + 1) ~= VERSION then
        status = "OLD VERSION"         -- une migration irait ici
        return false
    end
    if memcard.load(SAVE_BASE + 4) ~= save_checksum() then
        status = "CORRUPT"
        return false
    end
    best  = memcard.load(SAVE_BASE + 2)
    plays = memcard.load(SAVE_BASE + 3)
    status = "LOADED"
    return true
end

-- écrire tout l'enregistrement dans une même trame ; la somme de contrôle en dernier
function save_game()
    if not ioports.mem.connected then
        status = "NO CARD"
        return false
    end
    memcard.save(MAGIC,   SAVE_BASE)
    memcard.save(VERSION, SAVE_BASE + 1)
    memcard.save(best,    SAVE_BASE + 2)
    memcard.save(plays,   SAVE_BASE + 3)
    memcard.save(save_checksum(), SAVE_BASE + 4)
    status = "SAVED"
    return true
end

function init()
    if ioports.mem.connected then
        memcard.title("V32LUA SAVE DEMO")  -- l'étiquette propre de la carte
    end
    if load_game() then
        plays = plays + 1
    else
        best, plays = 0, 1
    end
    save_game()
end

function game_loop()
    ioports.gpu.clear("black")

    if btn(5) then score = score + 7 end          -- maintenir A pour marquer des points
    if score > SCORE_MAX then score = SCORE_MAX end
    if btnp(4) then                                -- START : sauvegarder
        if score > best then best = score end
        save_game()
    end

    print(8, 8,  "SAVE STATUS")
    print(130, 8, status)
    print(8, 28, "PLAYS")
    print(130, 28, plays)
    print(8, 44, "BEST")
    print(130, 44, best)
    print(8, 60, "SCORE")
    print(130, 60, score)
    print(8, 90, "HOLD A TO SCORE, START TO SAVE")
end
```

</details>

Points à remarquer :

* La somme de contrôle est calculée *à partir de la carte*, pas à partir des variables : elle
  couvre donc exactement ce qu'un `load_game()` ultérieur lira. `save_game()`
  écrit d'abord les quatre mots de données, puis calcule et écrit la
  somme de contrôle.
* `status` ne contient que des chaînes littérales en ROM. `print` dessine un nombre ou une
  chaîne avec le même appel, et rien n'alloue dans la trame.
* `x % 65521` utilise le modulo de Lua (toujours positif ou nul pour un module
  positif). Le multiplicateur garde chaque valeur intermédiaire sous
  2^24 (65 520 x 31 + 65 520 fait environ 2,1 millions) : le float32 n'arrondit
  donc pas.
* `memcard.load(...) ~= MAGIC` compare des nombres. Sur une carte vierge, tous les
  mots valent 0 : une carte jamais écrite échoue donc au test du nombre magique et compte
  comme « vide ». Un nombre magique `0x5E3A` vaut 24 122, largement exact.
* L'écriture a lieu sur START (et une fois au démarrage). Un vrai jeu sauvegarderait
  aux points de contrôle (fin de niveau, fin de partie) et jamais à chaque trame.

> [!NOTE]
> Le `lib/memcard.lua` fourni (voir le [chapitre 15](15-libraries-and-structure.fr.md#les-portages-de-la-bibliothèque-standard))
> propose des fonctions utilitaires à la manière du C (`card_is_connected`, `card_read_data`,
> `card_write_signature`, ...) pour du code porté depuis la bibliothèque C de Vircon32.
> Ses fonctions de signature utilisent les positions de *données* 0 à 19 plutôt
> que les mots de titre de la carte : une carte écrite de cette façon n'est donc pas
> compatible octet pour octet avec une version C du même jeu.

### Sauvegarder des tables

`memcard.save(a_table)` (sans position) écrit un vidage brut des paires
clé/valeur vivantes de la table, et `memcard.load_table(position)` reconstruit une nouvelle
table à partir de celui-ci. `position` est obligatoire, et `load_table` vérifie d'abord le mot
d'étiquette : elle renvoie `nil` plutôt que de mal lire quelque chose qui n'est pas
un vidage de table.

```lua
local scores = { alice = 500, bob = 350, carol = 900 }
memcard.save(scores)                       -- au curseur d'ajout de la carte
local copy = memcard.load_table(0)         -- si c'était le premier enregistrement
print(10, 10, copy.alice)                  -- 500
```

Les limites sont les mêmes que partout dans `memcard` : les clés et les valeurs qui
sont des **nombres, des booléens ou nil** survivent pour toujours ; une chaîne, une table ou
une fonction utilisée comme clé ou comme valeur est stockée sous forme de pointeur brut et ne signifie
plus rien après un redémarrage (elle n'est *ni* suivie *ni* copiée). Il n'y a pas
de sérialisation récursive. Les paires sont écrites dans l'ordre où la table
est parcourue : ne vous fiez donc pas à leur position. Pour un ensemble fixe de champs,
l'enregistrement à positions explicites ci-dessus est plus simple, plus petit et plus sûr ; réservez le
vidage de table aux petites tables numériques.

> [!NOTE]
> La référence de l'API amont explique le vidage de table en disant que la
> partie tableau d'une table n'est « actuellement pas implémentée », si bien que chaque table
> vivrait dans la partie hachage. Ce texte est dépassé : les tables ont bien une
> vraie partie tableau, et le vidage parcourt les deux parties (il utilise le même
> parcours que `pairs`). Le comportement que vous observez est le même dans les deux cas :
> `load_table` vous rend les mêmes clés et les mêmes valeurs.

`load_table` et `memcard.title()` allouent tous deux. En mode arène (voir le
[chapitre 13](13-memory-and-arenas.fr.md#le-danger-des-références-pendantes)), une
table qu'ils renvoient est une valeur créée dans l'arène ouverte, comme n'importe quelle autre.

### Tester les sauvegardes

* **v32sim** prend un fichier de carte avec `-M file` (`--memcfile=file`) et
  y réécrit les modifications à la fin de chaque trame. Un fichier de carte, c'est
  la signature de 8 octets `V32-MEMC` suivie de 262 144 mots petit-boutistes,
  soit 1 048 584 octets en tout. **Le fichier doit exister** : s'il manque,
  v32sim s'arrête avec `Unable to open 'card.memc' for reading` (code de
  sortie 11). Créez une carte vide une fois, par exemple
  `python3 -c "open('card.memc','wb').write(b'V32-MEMC'+bytes(262144*4))"`,
  puis lancez `v32sim -r -q --fast --max-frames=400 -M card.memc
  bin/save_game.v32` (avec `-B` pour le BIOS si vous en avez un). Lancez-le deux fois
  avec la même carte pour tester la persistance (l'écran de `save_game.lua`
  affiche `PLAYS 2` la seconde fois, vérifié) ; recréez le fichier pour tester le
  cas de la carte vide ; modifiez un octet pour tester la somme de contrôle.
* Pour tester le cas **sans carte**, lancez simplement sans fichier de carte ou
  sans carte insérée dans l'émulateur.
* Pour l'émulateur officiel, voyez sa propre documentation pour savoir comment le fichier
  de carte est choisi.

---

← [13. Mémoire, arènes et ramasse-miettes](13-memory-and-arenas.fr.md) · [Index](README.fr.md) · [15. Bibliothèques et structure de projet](15-libraries-and-structure.fr.md) →
