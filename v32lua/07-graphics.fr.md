[English](07-graphics.md) | [Español](07-graphics.es.md) | **Français**

# 7. Le graphisme

Vircon32 dessine des images 2D : vous donnez au GPU une **texture** (une grande image
stockée dans la cartouche), vous y découpez des **régions** (les sprites), puis
vous lui demandez de dessiner une région à une position de l'écran, éventuellement agrandie,
tournée, teintée ou mélangée. Il n'y a ni moteur de tuiles, ni palette, ni
liste de sprites : à chaque trame, vous effacez l'écran et dessinez tout ce que vous
voulez voir, de l'arrière vers l'avant. v32lua vous donne à la fois les ports bruts du GPU et un
`spr()` pratique par-dessus.

Ce chapitre explique le modèle (textures, régions, points d'ancrage), comment
définir des régions à partir d'une planche de sprites, toutes les façons de dessiner, comment fonctionnent les couleurs,
la teinte et le mélange, et ce que signifie en pratique le budget de pixels.

Ce document décrit v32lua `20270101-release`. Pour les listes complètes
d'arguments, voir [api/native-api.md](api/native-api.fr.md) et le fichier amont
[API.md](https://github.com/wedge1020/v32lua/blob/main/doc/API.md) ; pour le
matériel lui-même, voir la [section GPU](../asmref.fr.md#gpu) de la référence.

## Sommaire

- [Vue d'ensemble](#vue-densemble)
- [L'écran](#lécran)
- [Textures](#textures)
- [Régions](#régions)
- [Points d'ancrage](#points-dancrage)
- [Définir de nombreuses régions](#définir-de-nombreuses-régions)
- [Dessiner : spr() et les ports bruts](#dessiner--spr-et-les-ports-bruts)
- [Couleurs](#couleurs)
- [Effacer l'écran](#effacer-lécran)
- [Teinte, fondu et transparence](#teinte-fondu-et-transparence)
- [Modes de mélange](#modes-de-mélange)
- [Rectangles](#rectangles)
- [Texte](#texte)
- [Ordre de dessin](#ordre-de-dessin)
- [Le budget de pixels](#le-budget-de-pixels)
- [Assembler le tout](#assembler-le-tout)

## Vue d'ensemble

```mermaid
flowchart LR
    A["sheet.png<br/>(vos graphismes)"] -->|png2vircon| B["sheet.vtex"]
    B -->|packrom, depuis le XML| C["texture N<br/>dans la cartouche"]
    C -->|"init() : écriture des ports de région"| D["régions 1..n<br/>(rectangle + point d'ancrage)"]
    D -->|"spr(id, x, y)<br/>ou ioports.gpu.draw()"| E["écran<br/>640 x 360"]
```

* `--#texture NAME "path/sheet.png"` dans votre source dit au compilateur de
  lister la texture dans le XML de la cartouche et de créer la globale `NAME`
  contenant son numéro de texture (0 pour le premier `--#texture`, 1 pour le
  suivant, ...). Les scripts de compilation (ou `png2vircon` à la main) convertissent le PNG
  en fichier `.vtex` que nomme le XML. Voir le chapitre 4, qui couvre aussi
  les [autres formats d'image](04-build-pipeline.fr.md#autres-formats-de-médias--mediatovircon).
* Le GPU ne dessine pas « une texture ». Il dessine la **région** actuellement sélectionnée
  de la **texture** actuellement sélectionnée. Vous devez définir
  les régions vous-même, une fois, en général dans `init()`.
* `spr(region, x, y, ...)` et `ioports.gpu.draw()` la dessinent ensuite.

## L'écran

L'écran fait **640 x 360** pixels. L'origine est en **haut à gauche** ; x
croît vers la droite et y croît vers le **bas**. Un dessin peut commencer ou déborder hors de
l'écran (il est découpé) : les coordonnées sont bornées à -1000..1640 en x et
-1000..1360 en y, donc des sprites partiellement hors écran ne posent pas de problème.

Le GPU échantillonne les textures avec un filtrage au **plus proche voisin** : le pixel art
agrandi reste net et ne devient jamais flou.

## Textures

Une texture est une image d'au plus **1024 x 1024** pixels qui vit dans le
GPU, pas en RAM. Une cartouche peut contenir jusqu'à **256** textures. Les fichiers sources
sont des PNG avec un canal alpha ; un pixel entièrement transparent est
ignoré et un alpha partiel est mélangé (voir [Mélange](#modes-de-mélange)).

Vous choisissez la texture utilisée par les opérations de région et de dessin en écrivant son
numéro :

```lua
--#texture SHEET "assets/sheet.png"
--#texture FONT  "assets/font.png"

function init()
    ioports.gpu.texture = SHEET        -- le NAME n'est qu'un nombre
end
```

La texture **-1** est la **texture du BIOS** intégrée à la console, qui contient la
police de texte et quelques autres images ; elle n'a pas besoin de `--#texture`. Voir
[Texte](#texte).

Regroupez les sprites apparentés dans une même planche. Changer de texture ne coûte qu'une écriture
de port, mais chaque texture a son propre jeu de régions, donc des planches moins nombreuses et plus
remplies signifient moins de code de mise en place. Gardez les sprites sur une grille régulière quand vous le pouvez :
les définitions de régions deviennent alors une boucle (plus bas).

> [!NOTE]
> `spr()` ne sélectionne **pas** de texture. Elle dessine la région *n* de la
> texture sélectionnée à cet instant. Fixez `ioports.gpu.texture` avant de
> dessiner, et à nouveau chaque fois que vous changez de planche. `print()` et `rectfill()`
> sélectionnent eux-mêmes une texture mais restaurent votre sélection ensuite.

## Régions

Une **région** est un rectangle d'une texture plus un point d'ancrage. Chaque texture a
ses propres **4096 régions**, numérotées de 0 à 4095, et chaque région garde ses
réglages quand vous passez à une autre texture puis revenez. Les régions d'une
texture de cartouche n'ont pas de contenu défini au démarrage, donc une région que vous
dessinez doit avoir été définie auparavant.

Vous définissez une région avec six écritures de ports, après avoir sélectionné la texture et
le numéro de région :

```lua
ioports.gpu.texture = SHEET
ioports.gpu.region  = 1        -- emplacement de région 1 de SHEET (celui qu'utilise spr(1,...))
ioports.gpu.minX = 6           -- coin supérieur gauche, en pixels de texture
ioports.gpu.minY = 156
ioports.gpu.maxX = 58          -- coin inférieur droit, INCLUS
ioports.gpu.maxY = 208
ioports.gpu.hotX = 6           -- point d'ancrage ; voir la section suivante
ioports.gpu.hotY = 156
```

Les détails qui comptent :

* **Les bornes sont incluses.** Une région de `minX = 0` à `maxX = 31` fait 32
  pixels de large. La largeur vaut `maxX - minX + 1`.
* **Toutes les coordonnées sont en pixels de texture**, depuis le coin supérieur gauche
  (0, 0) de la texture elle-même, point d'ancrage compris.
* **Si `min` est plus grand que `max`, la région est mise en miroir** sur cet axe.
* **Écrire `minX` fixe aussi `hotX` (et `minY` fixe `hotY`)** à la
  même valeur, pour qu'une région à laquelle vous oubliez de donner un point d'ancrage se dessine quand même
  avec son coin supérieur gauche au point de dessin. Cela signifie **écrivez `hotX`
  et `hotY` après `minX` et `minY`**, sinon votre point d'ancrage est écrasé.
  Seul compte l'ordre `min` avant `hot` ; les autres écritures peuvent venir
  dans n'importe quel ordre.

> [!WARNING]
> Le point d'ancrage est un point *de la texture*, pas un décalage depuis la région.
> Pour une région dont le coin supérieur gauche est (64, 32), le « centre » est `hotX = 64 + 16`,
> `hotY = 32 + 16`, pas 16, 16. L'oublier dessine le sprite loin de
> l'endroit demandé, ou hors de l'écran.

## Points d'ancrage

Le **point d'ancrage** est le point de la région qui est placé exactement sur
la position de dessin `(x, y)`. C'est aussi le **pivot** de la mise à l'échelle et de la
rotation.

```text
 texture
 (0,0) +------------------------------>  x
       |
       |        minX,minY
       |           +----------------------+
       |           |                      |
       |           |           *  hotX,hotY   <- lands on (gpu.x, gpu.y)
       |           |                      |
       |           +----------------------+
       |                              maxX,maxY (inclusive)
       v
       y
```

Pourquoi ne pas toujours utiliser le coin supérieur gauche ? Parce que le bon point dépend du
sprite :

| Sprite | Bon point d'ancrage | Pourquoi |
|---|---|---|
| Vaisseau, balle, tout ce qui tourne ou zoome | Le centre | Il tourne et change d'échelle sur place au lieu de pivoter autour d'un coin |
| Personnage debout sur le sol | Bas des pieds, au centre | `y` est la ligne du sol ; retourner l'image avec un `scale_x` négatif la met en miroir autour des pieds |
| Tuile ou élément d'interface | Haut à gauche | Les positions sont des coordonnées de mise en page |
| Main tenant une arme | La poignée | L'arme tourne autour de la main |

Avec le point d'ancrage en haut à gauche, `spr(id, 100, 100)` place le pixel supérieur gauche
du sprite en (100, 100). Avec le point d'ancrage au centre, c'est le centre du
sprite qui s'y trouve. L'échelle et l'angle s'appliquent autour du point d'ancrage, donc
un vaisseau au point d'ancrage centré tourné par `spr(SHIP, 320, 180, 1, 1, 45)`
pivote sur place en (320, 180), alors qu'avec un point d'ancrage en haut à gauche le même
appel le ferait tourner autour de son coin.

## Définir de nombreuses régions

Une planche de sprites est en général une grille de cellules égales ; écrivez donc une fonction auxiliaire une fois pour toutes.
Celle-ci (tirée de l'exemple de ce chapitre) définit `cols x rows` cellules
aux identifiants consécutifs, avec le point d'ancrage à un décalage choisi dans chaque cellule :

```lua
-- Définit une grille de régions de même taille aux identifiants consécutifs, à partir
-- de first_id. (x0, y0) est le coin supérieur gauche de la première cellule, w x h la
-- taille d'une cellule. Le point d'ancrage est le coin supérieur gauche de la cellule plus
-- (hot_dx, hot_dy). Renvoie le prochain identifiant libre.
local function grid_regions(first_id, x0, y0, w, h, cols, rows, hot_dx, hot_dy)
    local id = first_id
    for row = 0, rows - 1 do
        for col = 0, cols - 1 do
            local x = x0 + col * w
            local y = y0 + row * h
            ioports.gpu.region = id
            ioports.gpu.minX = x                 -- (ceci fixe aussi hotX ...)
            ioports.gpu.minY = y
            ioports.gpu.maxX = x + w - 1         -- les maxima sont inclus
            ioports.gpu.maxY = y + h - 1
            ioports.gpu.hotX = x + hot_dx        -- ... donc fixer hot APRÈS min
            ioports.gpu.hotY = y + hot_dy
            id = id + 1
        end
    end
    return id
end

function init()
    ioports.gpu.texture = SHEET
    grid_regions(1,  0,  0, 32, 32, 4, 1, 16, 16)   -- quatre images 32x32, centrées
    grid_regions(16, 0, 64, 16, 16, 8, 1,  0,  0)   -- huit tuiles 16x16, haut à gauche
end
```

Les images d'une animation reçoivent alors des identifiants consécutifs, et en choisir une relève de
l'arithmétique : `spr(1 + (frame // 8) % 4, x, y)`.

**Les fonctions de la bibliothèque.** v32lua fournit
[`lib/video.lua`](https://github.com/wedge1020/v32lua/blob/main/lib/video.lua),
un portage des fonctions de régions de la bibliothèque C de Vircon32, que vous pouvez inclure
avec `--#include "video.lua"` (voir les chapitres 2 et 15 pour l'emplacement de la
bibliothèque). Chaque fonction s'applique à la texture et à la région **actuellement
sélectionnées** :

| Fonction | Rôle |
|---|---|
| `select_texture(id)`, `select_region(id)` | Écrit les deux ports de sélection. |
| `define_region(minX, minY, maxX, maxY, hotX, hotY)` | Les six valeurs. |
| `define_region_topleft(minX, minY, maxX, maxY)` | Point d'ancrage en haut à gauche. |
| `define_region_center(minX, minY, maxX, maxY)` | Point d'ancrage au centre, `(min + max) // 2`. |
| `define_region_matrix(firstId, firstMinX, firstMinY, firstMaxX, firstMaxY, firstHotX, firstHotY, elementsX, elementsY, gap)` | Une grille de régions égales aux identifiants consécutifs, ligne par ligne, à partir de la cellule en haut à gauche ; le point d'ancrage garde le même décalage dans chaque cellule. `gap` est l'espace entre les cellules. |

Elle définit aussi les constantes `VIRCON32_BLEND_ALPHA`, `_ADD` et
`_SUBTRACT` (0x20, 0x21, 0x22). L'inclure ajoute ces noms comme globales.
L'éditeur de régions du compilateur C exporte des appels de cette forme, d'où
l'existence de ces fonctions.

## Dessiner : spr() et les ports bruts

### spr()

```text
spr(region, x, y [, scale_x [, scale_y [, angle [, color [, blend]]]]])
```

| Argument | Défaut | Signification |
|---|---|---|
| `region` | obligatoire | Numéro de région de la texture sélectionnée. |
| `x`, `y` | obligatoire | Où va le **point d'ancrage**, en pixels de l'écran. Tronqués en entiers. |
| `scale_x`, `scale_y` | 1 | Facteurs d'agrandissement. Une valeur négative retourne l'image sur cet axe. |
| `angle` | 0 | Rotation en **degrés**, autour du point d'ancrage. |
| `color` | `0xFFFFFFFF` | Couleur de multiplication : teinte et alpha (voir [Teinte](#teinte-fondu-et-transparence)). |
| `blend` | `"alpha"` | `"alpha"`, `"add"` ou `"subtract"` (littéral chaîne), ou son numéro de 0x20 à 0x22. |

Arrêtez de fournir des arguments pour prendre les valeurs par défaut, ou passez `nil` pour en sauter un
et atteindre un suivant : `spr(id, x, y, nil, nil, 45)` fait tourner sans
toucher à l'échelle ; `spr(id, x, y, 1, 1, 0, nil, "add")` mélange sans
teinter.

Chaque appel choisit la moins coûteuse des quatre commandes de dessin du GPU d'après les
**valeurs** de l'échelle et de l'angle à l'exécution :

| Échelle | Angle | Commande GPU | Surcoût en pixels |
|---|---|---|---|
| 1, 1 | 0 | dessin simple | aucun |
| différente de 1, 1 | 0 | agrandi | +15 % |
| 1, 1 | différent de 0 | tourné | +25 % |
| différente de 1, 1 | différent de 0 | tourné et agrandi | +15 % et +25 % |

Écrire `spr(id, x, y, 1, 1, 0)` coûte donc aussi peu que `spr(id, x, y)` ; ce
sont les valeurs réelles qui comptent.

Autres faits :

* **Sens de rotation.** Un angle positif fait tourner le sprite dans le
  **sens horaire** à l'écran (y pointe vers le bas), et `spr()` prend des **degrés** :
  l'environnement d'exécution multiplie par pi/180 avant d'écrire l'angle de dessin du GPU,
  qui est en radians (c'est pourquoi `ioports.gpu.angle` prend des
  radians et `spr()` des degrés). Vérifié dans v32sim avec un sprite dont le bord
  supérieur est blanc et le bord droit rouge : avec `spr(0, x, y, 1, 1, 90)`, le bord blanc
  est à droite et le rouge en bas. Si un sprite tourne
  dans le mauvais sens pour votre jeu, inversez le signe de l'angle.
* `spr()` écrit la couleur de multiplication et le mode de mélange à **chaque**
  appel, si bien qu'une teinte ou un mélange ne déborde jamais sur le `spr()` suivant. Elle ne
  réinitialise pas les ports d'échelle et d'angle, que seules les commandes agrandie/tournée
  utilisent.
* `spr()` appelle toujours une routine intégrée ; elle n'est pas mise en ligne, donc un dessin
  coûte un peu de CPU en plus des pixels.
* Elle ne renvoie rien.

### Les ports bruts

`spr()` enveloppe ces ports, que vous pouvez écrire directement
(pour un dessin qui répète plusieurs fois la même région, ou pour réutiliser un
réglage) :

| Port | Signification |
|---|---|
| `ioports.gpu.texture`, `.region` | Sélection |
| `ioports.gpu.x`, `.y` | Position de dessin (entiers ; les flottants sont tronqués) |
| `ioports.gpu.scaleX`, `.scaleY` | Agrandissement (flottant) |
| `ioports.gpu.angle` | Rotation en **radians** (flottant), positive dans le sens horaire |
| `ioports.gpu.multiply` | Couleur de multiplication |
| `ioports.gpu.blending` | Mode de mélange |
| `ioports.gpu.draw([mode])` | Lance le dessin : `"draw"` (défaut), `"zoom"`, `"rotate"`, `"rotozoom"` (ou 0 à 3) |

```lua
ioports.gpu.region = GEM
ioports.gpu.x = 560
ioports.gpu.y = 200
ioports.gpu.angle = system.frames() * 0.05     -- radians
ioports.gpu.draw("rotate")                     -- rotation seule ; l'échelle est ignorée
```

Le mode de `draw()` n'est pas deviné : choisissez celui qui correspond à l'état
que vous avez fixé. `"zoom"` utilise `scaleX`/`scaleY`, `"rotate"` utilise `angle`,
`"rotozoom"` utilise les deux, et `"draw"` les ignore. Les ports sont
persistants, donc une échelle que vous fixez reste jusqu'à ce que vous la changiez.

## Couleurs

Les couleurs sont des mots de 32 bits dans l'ordre **`0xAABBGGRR`** : alpha dans l'octet
de poids fort, puis bleu, vert et rouge comme octet de *poids faible*. L'ordre de lecture
habituel « RGBA » est donc inversé dans un littéral hexadécimal :

| Couleur | Littéral |
|---|---|
| Noir opaque | `0xFF000000` |
| Blanc opaque | `0xFFFFFFFF` |
| Rouge opaque | `0xFF0000FF` |
| Vert opaque | `0xFF00FF00` |
| Bleu opaque | `0xFFFF0000` |
| Blanc à moitié transparent | `0x80FFFFFF` |

Vous les tapez rarement à la main. Le compilateur propose :

| Forme | Usage |
|---|---|
| un **littéral** numérique (`0xFF003366`) | Exact ; calculé à la compilation. |
| `rgba(r, g, b [, a])` | Composantes de 0 à 255 (bornées, tronquées) ; alpha vaut 255 par défaut. Calculé à la compilation quand toutes sont des littéraux. Prend les composantes dans l'ordre naturel, vous n'avez donc jamais à penser à l'ordre des octets. |
| `color(n)` | Un nombre qui contient une couleur empaquetée (calculée, ou lue dans une table de couleurs), transformé en mot brut. |
| `hex("0xAABBGGRR")` | Un littéral chaîne de chiffres hexadécimaux, pris comme mot exact. |

`rgba()`, `color()` et `hex()` renvoient un **mot brut**, pas un nombre Lua
ordinaire. Le passer à `spr()`, `rect()`, `rectfill()`, `ioports.gpu.clear()`
ou à un port de couleur est toujours correct. Soyez prudent quand vous le stockez ou le comparez :
certaines couleurs ressemblent à `nil` ou à une table (voir le
[chapitre 5](05-lua-on-vircon32.fr.md#mots-de-couleur-bruts-et-la-mise-en-garde-sur-nil)).
L'idiome sûr consiste à garder `r, g, b, a` comme nombres et à appeler `rgba()` au
moment de l'utilisation :

```lua
spr(GLOW, x, y, 3, 3, 0, rgba(255, 180, 60, pulse), "add")   -- pulse change à chaque trame
```

Deux limites de précision à connaître :

* Une *variable* contenant une couleur comme `0xFF003366` est un float32, qui ne garde
  que 24 bits significatifs ; les couleurs à alpha `0xFF` avec peu de bits de poids faible distincts
  survivent en général, mais d'autres (`0x802040FF`) sont arrondies. Quand les bits exacts
  comptent, utilisez `rgba()` ou un littéral.
* Écrire un *nombre qui n'est pas un littéral* dans un port de couleur (ou le passer
  comme `color`) le convertit en entier et l'utilise comme mot, avec un
  avertissement du compilateur. C'est rarement ce que vous vouliez.

## Effacer l'écran

`ioports.gpu.clear()` remplit l'écran avec la couleur d'effacement. Vous l'appelez
normalement en premier à chaque trame (le harnais ne le fait pas). La couleur vient de
`ioports.gpu.bgcolor` (noir opaque au départ), ou vous pouvez la fixer dans le
même appel :

```lua
ioports.gpu.bgcolor = 0xFF003366     -- fixé une fois, dans init()
ioports.gpu.clear()                  -- efface avec cette couleur

ioports.gpu.clear("black")           -- préréglage : "black" "white" "blue" "red" "green"
ioports.gpu.clear(0xFF202020)        -- littéral empaqueté
ioports.gpu.clear(32, 32, 32)        -- composantes r, g, b [, a]
ioports.gpu.clear(rgba(16, 16, 48))  -- mot empaqueté
```

Un effacement coûte un demi-écran de pixels. Il est dessiné avec le **mode de
mélange actif**, donc un effacement avec une couleur translucide (ou avec add/subtract
actif) se mélange à ce qui est déjà là au lieu de le remplacer :
`ioports.gpu.clear(0, 0, 0, 40)` au début d'une trame laisse des traînées
qui s'estompent, un flou de mouvement bon marché.

## Teinte, fondu et transparence

Chaque pixel dessiné est multiplié, composante par composante, par la
**couleur de multiplication** (`ioports.gpu.multiply`, ou le `color` de `spr()`). Le blanc
(`0xFFFFFFFF`) laisse l'image inchangée.

* **Teinte :** un sprite blanc (ou en niveaux de gris) multiplié par une couleur prend
  cette couleur. C'est pourquoi le sprite de bloc de l'exemple est blanc : une seule image
  sert pour toutes les couleurs.
* **Fondu / transparence :** la composante alpha met à l'échelle l'alpha propre du
  sprite. `rgba(255, 255, 255, 128)` le dessine à peu près à moitié transparent ;
  animez le 128 pour un fondu.
* **Assombrir :** `rgba(128, 128, 128)` divise chaque couleur par deux.

```lua
spr(id, x, y, 1, 1, 0, rgba(255, 90, 90))           -- teinte rouge
spr(id, x, y, 1, 1, 0, rgba(255, 255, 255, alpha))  -- fondu par alpha 0..255
rectfill(0, 0, 639, 359, rgba(0, 0, 0, fade))        -- fondu de tout l'écran vers le noir
```

`ioports.gpu.multiply` fait partie de l'état persistant du GPU. `spr()` l'écrase à
chaque appel, `rectfill()` et `rect()` le fixent et le restaurent eux-mêmes, mais
`print()` et `ioports.gpu.draw()` brut utilisent ce qu'il contient à ce moment-là. Pour
dessiner du texte en couleur :

```lua
ioports.gpu.multiply = rgba(255, 220, 0)
print(10, 4, "SCORE")
ioports.gpu.multiply = 0xFFFFFFFF      -- le remettre en place
```

## Modes de mélange

La façon dont un pixel dessiné se combine avec ce qui est déjà à l'écran. Pour un pixel
source `S` (couleur de texture multipliée par la couleur de multiplication) d'alpha `A`, par-dessus un
pixel d'écran `D` :

| Mode | Par composante | Rendu |
|---|---|---|
| `"alpha"` (défaut) | `S*A + D*(1-A)` | Transparence normale |
| `"add"` | `D + S*A` | Éclaircit : halos, lumière, feu, étincelles |
| `"subtract"` | `D - S*A` | Assombrit : ombres, lumière « négative » |

Les résultats sont bornés entre 0 et 255. Où fixer le mode :

```lua
spr(id, x, y, 1, 1, 0, nil, "add")        -- par appel (un littéral chaîne, ou 0x21)

ioports.gpu.blending("add")               -- port brut, la forme appel exige un littéral
ioports.gpu.blending = mode               -- port brut, affectation : un nombre 0x20..0x22
```

Comme `spr()` écrit le mode de mélange à chaque appel, un mode fixé avec
`ioports.gpu.blending(...)` est remplacé au prochain appel de `spr()` ; le réglage
brut compte pour ce qui ne l'écrit *pas* : les appels bruts à `ioports.gpu.draw()`,
`rect()`/`rectfill()` (qui « le laissent tel quel »), l'effacement, et
`print()`. Le mode est aussi celui qu'utilise un effacement translucide (voir plus haut).

## Rectangles

```lua
rect(x1, y1, x2, y2 [, color])        -- contour de 1 pixel
rectfill(x1, y1, x2, y2 [, color])    -- plein
```

Les deux points sont des coins opposés, **tous deux inclus**, dans n'importe quel ordre :
`rectfill(10, 20, 19, 24)` couvre 10 x 5 pixels. Les coordonnées sont arrondies à l'entier inférieur.
`color` est un mot empaqueté comme pour `spr()` (blanc opaque par défaut) ; une couleur
dont l'alpha est inférieur à 255 se mélange selon le mode de mélange courant.

Ils dessinent avec la région 256 de la texture du BIOS, un unique pixel blanc que le BIOS
définit, mis à l'échelle ; ils n'ont donc besoin **d'aucun graphisme et n'ajoutent rien à la
cartouche**. `rectfill` est un seul dessin ; `rect` en fait jusqu'à quatre. Les deux remettent
l'état du GPU (texture, région, couleur de multiplication, échelle) en place ensuite, vous pouvez donc
les appeler n'importe où. Un rectangle plein coûte sa surface en pixels (plus
la pénalité d'agrandissement), donc un `rectfill` plein écran coûte un écran entier.

## Texte

```lua
print(x, y, value)
```

`print` dessine `value` (convertie en chaîne si elle n'en est pas une) avec la
police du BIOS, le coin **supérieur gauche** du premier caractère au pixel `(x, y)`.
Remarques :

* Chaque caractère fait **10 x 20** pixels et le texte avance de 10 pixels
  par caractère. L'écran fait donc 64 colonnes sur 18 lignes de texte.
* Il n'interprète pas `\n` ; placez chaque ligne vous-même avec un nouveau `y`.
* La police est le jeu de caractères du BIOS (codes proches de Windows-1252). Voir la
  [police du BIOS](../asmref.fr.md#police-du-bios) dans la référence pour les glyphes.
* Il sauvegarde et restaure la texture et la région sélectionnées.
* Il dessine avec la couleur de multiplication et le mode de mélange courants, donc
  [teintez-le](#teinte-fondu-et-transparence) en fixant `ioports.gpu.multiply`.
* Passer un nombre le dessine directement sans allocation permanente ;
  concaténer (`"Score " .. n`) alloue une nouvelle chaîne à chaque exécution
  (chapitre 5).

Comme la police n'est qu'une texture, vous pouvez l'utiliser vous-même : sélectionnez
la texture -1, et la région *n* est le code de caractère *n*. Vous obtenez ainsi du texte agrandi,
tourné ou teinté avec le même `spr()` que vous utilisez pour tout le reste :

```lua
ioports.gpu.texture = -1
spr(86, 40, 130, 4, 4)         -- 'V' (code 86) quatre fois plus grand
spr(51, 80, 130, 4, 4)         -- '3'
spr(50, 120, 130, 4, 4)        -- '2'
ioports.gpu.texture = SHEET    -- retour à votre propre planche
```

Pour une police personnalisée, mettez les glyphes dans votre propre texture, définissez une région
par caractère (une grille, comme plus haut) et écrivez une petite boucle qui appelle
`string.byte` et `spr`.

## Ordre de dessin

Il n'y a ni tampon de profondeur ni système de calques. Le GPU dessine dans l'ordre
où vous envoyez les commandes, et chaque dessin recouvre ce qui est déjà là. C'est
l'**algorithme du peintre** : dessinez d'abord le fond, puis les objets de l'arrière
vers l'avant, puis l'interface. L'exemple procède dans cet ordre : effacement, tuiles,
bande, orbes, halo, vaisseau, gemme qui tourne, gros texte, panneau d'interface, texte d'interface.

Deux choses en découlent. Les sprites qui se chevauchent coûtent leur surface entière à chaque fois, donc
une forte superposition (un écran de particules sur un fond de la taille de l'écran) consomme
le budget rapidement. Et comme un dessin est définitif une fois envoyé, tout ce qui
doit apparaître *par-dessus* autre chose doit être dessiné *après* ; triez votre
liste d'objets par profondeur vous-même si nécessaire.

## Le budget de pixels

À chaque trame, le GPU peut dessiner **2 073 600 pixels** (neuf écrans complets), et
chaque commande puise dans ce budget :

| Opération | Coût en pixels |
|---|---|
| Dessin simple | largeur x hauteur de la région, chaque côté limité à la taille de l'écran (640 x 360) |
| Dessin agrandi | (largeur x scale_x) x (hauteur x scale_y), puis x 1,15 |
| Dessin tourné | largeur x hauteur x 1,25 |
| Dessin tourné et agrandi | taille mise à l'échelle x 1,40 |
| `ioports.gpu.clear()` | un demi-écran, 115 200 |
| `rectfill(...)` | sa surface, x 1,15 (c'est un dessin agrandi) |

Quand le budget est épuisé, `ioports.gpu.pixels` se lit -1 et les
commandes suivantes de cette trame ne dessinent **rien** : les derniers éléments de votre ordre de dessin
disparaissent. Typiquement, c'est l'interface, ce qui est une bonne raison de mesurer
plutôt que de deviner. Le chapitre 6 montre comment lire le compteur ; l'exemple
de ce chapitre l'affiche. En le lisant et avec un peu d'arithmétique :

* Un sprite de 32 x 32 fait 1 024 pixels ; le budget complet en représente environ 2 000.
* Un fond plein écran fait 230 400 pixels ; deux couches plein écran et un
  effacement utilisent un peu plus du quart d'une trame.
* Un sprite de 100 x 100 agrandi 3 fois fait 90 000 x 1,15, soit environ 104 000 pixels ;
  une vingtaine d'entre eux rempliraient le budget.

Le coût est la **taille de la région dessinée**, sa largeur étant limitée à 640
et sa hauteur à 360, où que le dessin atterrisse : le GPU ne facture pas
moins pour la partie hors écran (vérifié dans le source officiel du GPU,
`VirconGPU.cpp` : il multiplie `min(width, 640)` par `min(height, 360)`, et
par les facteurs de mise à l'échelle et de rotation, sans regarder la position). Un
sprite à moitié hors écran coûte autant qu'un sprite entièrement visible ; seule une
région plus grande que l'écran est plafonnée. L'image est découpée, la facture
ne l'est pas.

## Assembler le tout

[`examples/ch07-graphics/`](examples/ch07-graphics/) contient un programme qui
utilise tout ce qui précède, avec une minuscule planche de sprites générée :

* [`make_assets.py`](examples/ch07-graphics/make_assets.py) écrit
  `assets/sheet.png` (128 x 96) avec seulement Python et Pillow. Le
  PNG généré est versionné, vous n'avez donc pas besoin de le lancer. Organisation : quatre
  images d'orbe pulsant (32 x 32), un vaisseau, un halo, un bloc blanc et une gemme
  (32 x 32 chacun), et huit tuiles de 16 x 16.
* [`sprites.lua`](examples/ch07-graphics/sprites.lua) définit les régions
  avec une fonction auxiliaire `grid_regions()`, puis dessine à chaque trame : une bande de tuiles, une
  bande lumineuse avec le même orbe animé de six façons différentes (simple,
  agrandi, teinté, translucide, additif, soustractif), un halo additif
  pulsant sous un vaisseau que vous déplacez avec la croix directionnelle, faites tourner avec L et R et agrandissez
  avec A et B, une gemme tournée via les ports bruts, un grand « V32 » avec
  la police du BIOS, et une interface translucide avec du texte teinté et un compteur
  de pixels en direct.

Compilez-le de la manière habituelle (chapitre 4), ou compilez simplement pour vérifier :

```sh
cd examples/ch07-graphics
v32lua --no-build-scripts -o obj/sprites.asm sprites.lua
png2vircon assets/sheet.png -o obj/sheet.vtex     # ce qu'attend le XML
```

<details>
<summary>Listing : sprites.lua</summary>

```lua
--#title "Graphics tour (chapter 7)"
--#version "1.0"
--#texture SHEET "assets/sheet.png"

-- Identifiants de régions sur SHEET (voir make_assets.py pour l'organisation de la planche).
local ORB   = 1      -- 1..4  quatre images d'animation, 32 x 32
local SHIP  = 5      -- 5 vaisseau, 6 halo, 7 bloc, 8 gemme, 32 x 32
local GLOW  = 6
local GEM   = 8
local TILE0 = 16     -- 16..23 huit tuiles de 16 x 16

local function grid_regions(first_id, x0, y0, w, h, cols, rows, hot_dx, hot_dy)
    local id = first_id
    for row = 0, rows - 1 do
        for col = 0, cols - 1 do
            local x = x0 + col * w
            local y = y0 + row * h
            ioports.gpu.region = id
            ioports.gpu.minX = x                 -- (ceci fixe aussi hotX ...)
            ioports.gpu.minY = y
            ioports.gpu.maxX = x + w - 1         -- les maxima sont inclus
            ioports.gpu.maxY = y + h - 1
            ioports.gpu.hotX = x + hot_dx        -- ... donc fixer hot APRÈS min
            ioports.gpu.hotY = y + hot_dy
            id = id + 1
        end
    end
    return id
end

local ship_x, ship_y = 320, 200
local ship_angle, ship_zoom = 0, 1
local spent = 0                  -- pixels dépensés à la trame précédente

function init()
    ioports.gpu.bgcolor = 0xFF182030
    ioports.gpu.texture = SHEET
    grid_regions(ORB,   0,  0, 32, 32, 4, 1, 16, 16)   -- orbes, centrés
    grid_regions(SHIP,  0, 32, 32, 32, 4, 1, 16, 16)   -- vaisseau, halo, bloc, gemme
    grid_regions(TILE0, 0, 64, 16, 16, 8, 1,  0,  0)   -- tuiles, point d'ancrage en haut à gauche
end

function game_loop()
    local t = system.frames()

    -- commandes
    if btn(0) then ship_x = ship_x - 3 end
    if btn(1) then ship_x = ship_x + 3 end
    if btn(2) then ship_y = ship_y - 3 end
    if btn(3) then ship_y = ship_y + 3 end
    if btn(9)  then ship_angle = ship_angle - 3 end     -- L
    if btn(10) then ship_angle = ship_angle + 3 end     -- R
    if btn(5) and ship_zoom < 4   then ship_zoom = ship_zoom + 0.05 end   -- A
    if btn(6) and ship_zoom > 0.5 then ship_zoom = ship_zoom - 0.05 end   -- B
    ship_angle = ship_angle % 360

    -- dessin : algorithme du peintre, de l'arrière vers l'avant
    ioports.gpu.clear()                                  -- 0,5 écran de pixels

    for i = 0, 39 do
        spr(TILE0 + i % 8,       i * 16, 344)
        spr(TILE0 + (i + 3) % 8, i * 16, 328)
    end

    rectfill(0, 36, 639, 100, rgba(200, 160, 40))
    local f = ORB + (t // 8) % 4                         -- image d'animation 1..4
    spr(f,  50, 68)                                      -- simple
    spr(f, 130, 68, 2, 2)                                -- agrandi
    spr(f, 210, 68, 1, 1, 0, rgba(255, 90, 90))          -- teinte rouge
    spr(f, 290, 68, 1, 1, 0, rgba(255, 255, 255, 110))   -- opaque à 43 %
    spr(f, 370, 68, 1, 1, 0, nil, "add")                 -- mélange additif
    spr(f, 450, 68, 1, 1, 0, nil, "subtract")            -- mélange soustractif

    local pulse = 128 + 100 * math.sin(t * 0.08)
    spr(GLOW, ship_x, ship_y, 3, 3, 0, rgba(255, 180, 60, pulse), "add")
    spr(SHIP, ship_x, ship_y, ship_zoom, ship_zoom, ship_angle)

    ioports.gpu.region = GEM
    ioports.gpu.x = 560
    ioports.gpu.y = 200
    ioports.gpu.angle = t * 0.05
    ioports.gpu.draw("rotate")

    ioports.gpu.texture = -1
    spr(86, 40, 130, 4, 4)                               -- V
    spr(51, 80, 130, 4, 4)                               -- 3
    spr(50, 120, 130, 4, 4)                              -- 2
    ioports.gpu.texture = SHEET

    rectfill(0, 0, 639, 27, rgba(0, 0, 0, 160))
    ioports.gpu.multiply = rgba(255, 220, 0)             -- teinter le texte
    print(10, 4, "ANGLE")
    ioports.gpu.multiply = 0xFFFFFFFF                    -- et remettre en place
    print(80, 4, ship_angle)
    print(200, 4, "PIXELS")
    print(280, 4, spent)

    spent = 2073600 - ioports.gpu.pixels                 -- affiché à la trame suivante
end
```

</details>

Comportement attendu : un écran gris-bleu foncé avec une double rangée de tuiles
en bas ; une bande jaune près du haut avec six orbes bleus qui pulsent
ensemble, ceux du milieu teintés, translucides, et dessinés de façon additive et
soustractive sur la bande ; un vaisseau en forme de flèche rouge et blanche avec un halo
orange qui pulse, que vous pouvez déplacer, faire tourner et agrandir ; une gemme qui tourne sur
la droite ; « V32 » en grandes lettres à gauche ; et une bande sombre en
haut qui affiche `ANGLE`, l'angle du vaisseau en degrés, `PIXELS` et la dépense en pixels
de la trame précédente.

À essayer : masquez le halo et observez le vaisseau ; changez le point d'ancrage
du vaisseau de (16, 16) en (0, 0) dans l'appel à `grid_regions` et regardez-le
pivoter autour de son coin ; remplacez le simple `ioports.gpu.clear()` par
`ioports.gpu.clear(0, 0, 0, 40)` pour une traînée de flou de mouvement.

---

← [6. Boucle de jeu et timing](06-game-loop-and-timing.fr.md) · [Index](README.fr.md) · [8. Les entrées](08-input.fr.md) →
