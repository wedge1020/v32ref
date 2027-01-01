[English](native-api.md) | [Español](native-api.es.md) | **Français**

# Référence de l'API native de Vircon32

Voici la référence de l'API active quand un programme ne choisit **pas**
`--#api "pico8"` ou `--#api "tic80"` : les appels qui correspondent
presque un pour un aux ports matériels de Vircon32. Elle est organisée par
catégorie, avec un tableau par groupe d'appels (signature, valeur de retour,
effet et coût), quelques pièges là où le compilateur ou le matériel a
surpris quelqu'un, et des liens vers les chapitres du tutoriel qui
enseignent chaque domaine.

Elle décrit v32lua `20270101-release`, et a été vérifiée par rapport aux sources
du compilateur (`src/intrinsics/*.c`, `src/runtime/*.s`) ainsi qu'au
[doc/API.md](https://github.com/wedge1020/v32lua/blob/main/doc/API.md) du projet amont.
Là où les deux divergent, les sources l'emportent et la différence est signalée dans
[Sources et documentation](#sources-et-documentation). Pour le matériel
derrière les ports, voir la [référence du matériel](../../asmref.fr.md).

## Sommaire

- [Comment lire cette référence](#comment-lire-cette-référence)
- [Points d'entrée](#points-dentrée)
- [Graphismes](#graphismes)
  - [Définir des régions de texture](#définir-des-régions-de-texture)
  - [spr](#spr)
  - [rect et rectfill](#rect-et-rectfill)
  - [print](#print)
  - [clear, draw, mélange, sync](#clear-draw-mélange-sync)
  - [Couleurs : rgba, color, hex](#couleurs--rgba-color-hex)
  - [ioports.gpu](#ioportsgpu)
- [Entrées](#entrées)
- [Clavier et souris](#clavier-et-souris)
- [Son](#son)
- [Système et minuterie](#système-et-minuterie)
- [Cartes de tuiles](#cartes-de-tuiles)
- [Carte mémoire](#carte-mémoire)
- [Arènes](#arènes)
- [Ramasse-miettes](#ramasse-miettes)
- [Fonctions intégrées du langage et bibliothèque standard](#fonctions-intégrées-du-langage-et-bibliothèque-standard)
- [Assembleur en ligne](#assembleur-en-ligne)
- [Modules de bibliothèque](#modules-de-bibliothèque)
- [Indications au compilateur](#indications-au-compilateur)
- [Ce qui n'est pas disponible](#ce-qui-nest-pas-disponible)
- [Sources et documentation](#sources-et-documentation)
- [Un programme qui en utilise la plus grande partie](#un-programme-qui-en-utilise-la-plus-grande-partie)

## Comment lire cette référence

**Intrinsèque.** Un nom que le compilateur reconnaît et transforme en
instructions en ligne ou en appel d'une routine de l'environnement d'exécution.
Il n'y a aucune table ni valeur de fonction Lua derrière `spr`, `btn`,
`ioports.gpu.clear` ou `music.play` : traitez-les donc comme des noms qu'on ne
peut qu'appeler (ne les stockez pas dans des variables et ne les passez pas en
argument). Si votre programme définit une fonction du même nom, la vôtre
remplace l'intrinsèque.

**Classes de coût.** Chaque entrée indique comment elle se compile, parce que sur
une console disposant de 250 000 cycles CPU par trame (voir
[comment se déroule une trame](../../asmref.fr.md#déroulement-dune-trame)), cela compte :

| Classe | Signification |
|---|---|
| **inline** | Une ou quelques instructions à l'endroit de l'appel (`IN`, `OUT`, `FADD`, ...). Pas de `CALL`, pas de trafic sur la pile. |
| **folded** | En ligne *quand chaque argument est une constante connue à la compilation* (littéraux, noms `--#sound` / `--#texture`) ; sinon un appel à l'exécution. |
| **call** | Empile toujours ses arguments et fait un `CALL` vers une routine de l'environnement d'exécution. |

**Types de ports** (utilisés dans les tableaux `ioports.*`).

* **int** : la lecture convertit l'entier matériel en flottant (`CIF`) ;
  l'écriture d'une *expression numérique* convertit avec `CFI` (troncature vers
  zéro). Un **littéral** numérique est écrit plutôt comme son mot exact de
  32 bits, si bien que `ioports.gpu.bgcolor = 0xFF003366` est exact.
* **float** : stocké tel quel.
* **bool** : les lectures donnent un vrai `true`/`false` Lua (et non `1.0`/`0.0`,
  qui seraient tous deux considérés comme vrais) ; les écritures suivent la
  notion de vérité de Lua.
* **color** : un port int contenant un mot compacté `0xAABBGGRR`. Donnez-lui un
  littéral, `rgba()`, `color()` ou `hex()`. Un *nombre* calculé à l'exécution est
  arrondi à un entier et utilisé comme mot (avec un avertissement), ce qui est
  rarement ce que vous vouliez.

Écrire un port en lecture seule, lire un port en écriture seule ou mal orthographier
un nom (`ioports.gpu.colour`) est une erreur de compilation qui liste les noms valides.
`ioports.*` et `system.*` fonctionnent avec tous les `--#api` ; la plupart des autres
noms de ce document n'existent qu'en mode natif (voir
[Ce qui n'est pas disponible](#ce-qui-nest-pas-disponible)).

## Points d'entrée

Le compilateur a besoin d'au moins l'une des fonctions `main()` ou `game_loop()` ;
`init()` est facultative.

| Fonction | Quand elle s'exécute |
|---|---|
| `init()` | Une fois, après l'initialisation des variables globales, avant la boucle. |
| `game_loop()` | À chaque trame. L'environnement d'exécution émet le `WAIT` pour vous. |
| `main()` | Une fois ; vous écrivez vous-même la boucle et le `system.wait()` (un avertissement le signale si aucun `WAIT` n'est trouvé). |

Les noms de ressources déclarés par les indications `--#texture` / `--#sound` sont
déjà définis quand `init()` ou `main()` s'exécute. Un `local` au niveau supérieur du
fichier est promu en globale (son stockage ne peut pas vivre dans un niveau de pile
qui a déjà rendu la main). Les détails et une boucle commentée se trouvent au
[chapitre 6](../06-game-loop-and-timing.fr.md).

## Graphismes

Le GPU de Vircon32 dessine une *région* d'une *texture* à une position de l'écran.
Un appel comme `spr()` est une enveloppe pratique autour d'une courte séquence
d'écritures sur des ports (sélectionner la région, régler position/échelle/angle,
émettre une commande). Tout ce que vous pouvez faire avec l'enveloppe, vous pouvez
le faire directement avec `ioports.gpu.*`, et les enveloppes n'ajoutent rien que le
GPU ne fasse déjà ; leur intérêt est de choisir pour vous la commande de dessin la
moins chère et de régler la couleur de multiplication et le mélange de façon
cohérente. Voir le [chapitre 7](../07-graphics.fr.md) pour le tutoriel et
[GPU](../../asmref.fr.md#gpu) pour le matériel.

L'écran fait **640 x 360** pixels, origine en haut à gauche. À chaque trame, le
GPU peut dépenser l'équivalent de 9 écrans de pixels (2 073 600), et chaque dessin
est facturé à sa taille entière, à l'écran ou non, plus un supplément pour le zoom
et la rotation ; une fois le budget épuisé, les dessins restants de cette trame ne
font silencieusement rien (voir
[budget de pixels du GPU](../../asmref.fr.md#budget-de-pixels-du-gpu)). `ioports.gpu.pixels`
montre ce qui reste.

### Définir des régions de texture

`spr()` et `tilemap.render()` dessinent des *régions*, et rien ne crée une région
pour vous : vous découpez chacune dans une texture chargée en écrivant sur des
ports, généralement une fois dans `init()`.

```lua
ioports.gpu.texture = SHEET    -- un nom --#texture (ou -1 : la police du BIOS)
ioports.gpu.region  = 1        -- emplacement de région 1 (0-4095) ; spr(1, ...) l'utilise
ioports.gpu.minX = 16          -- coin supérieur gauche, en pixels de texture
ioports.gpu.minY = 0           --   (écrire min règle aussi le point d'ancrage)
ioports.gpu.maxX = 31          -- coin inférieur droit, inclus
ioports.gpu.maxY = 15
-- facultatif : déplacer le point d'ancrage (le point placé à la position de dessin)
ioports.gpu.hotX = 24          -- à régler APRÈS minX / minY
ioports.gpu.hotY = 8
```

Pourquoi l'ordre compte : sur le vrai matériel, les ports du point d'ancrage valent
`0, 0` par défaut, et une région dont le point d'ancrage est loin de ses coins est
dessinée loin de l'endroit demandé, peut-être hors de l'écran. v32lua copie donc
aussi une valeur écrite dans `minX` / `minY` vers `hotX` / `hotY`, si bien qu'une
région par défaut a son point d'ancrage dans son coin supérieur gauche. Écrivez
`hotX` / `hotY` *après* `minX` / `minY` si vous en voulez un autre (par exemple le
centre d'un sprite, pour que la rotation le fasse tourner autour de son milieu).

Le [module de bibliothèque `video.lua`](#modules-de-bibliothèque) enveloppe cela
(`define_region`, `define_region_center`, `define_region_matrix`).

### spr

```text
spr(region, x, y [, scale_x [, scale_y [, angle [, color [, blend]]]]])
```

| Argument | Par défaut | Signification |
|---|---|---|
| `region` | obligatoire | Emplacement de région (`GPU_SelectedRegion`) de la texture actuellement sélectionnée. |
| `x`, `y` | obligatoire | Position à l'écran du *point d'ancrage* de la région (le coin supérieur gauche, sauf si vous l'avez déplacé). |
| `scale_x`, `scale_y` | `1` | Zoom indépendant. Les valeurs négatives font un miroir. |
| `angle` | `0` | **Degrés**, dans le sens horaire à l'écran (y pointe vers le bas) ; convertis en radians pour `GPU_DrawingAngle` (donc `ioports.gpu.angle` prend des radians et `spr()` des degrés). |
| `color` | `0xFFFFFFFF` | Couleur de multiplication, un mot compacté `0xAABBGGRR`. Teintes et fondus. |
| `blend` | `"alpha"` | `"alpha"` / `"default"`, `"add"`, `"subtract"` (**littéral** de chaîne) ou le nombre `0x20` / `0x21` / `0x22`. |

Renvoie `nil`. Pour sauter un argument et atteindre un suivant, passez `nil` :
`spr(7, x, y, nil, nil, 45)` fait une rotation sans toucher à l'échelle. Plus de 8
arguments donne un avertissement ; les arguments en trop sont abandonnés.

**Coût : call.** `spr()` appelle toujours `__builtin_vircon32_spr` ; il n'y a pas
de chemin en ligne, même quand chaque argument est un littéral. À chaque appel, il
lit l'échelle et l'angle *à l'exécution* et choisit la moins chère des quatre
commandes de dessin du GPU :

| échelle | angle | Commande GPU | Coût supplémentaire en pixels GPU |
|---|---|---|---|
| 1, 1 | 0 | `DrawRegion` | aucun |
| différente de 1 | 0 | `DrawRegionZoomed` | +15 % |
| 1, 1 | différent de 0 | `DrawRegionRotated` | +25 % |
| différente de 1 | différent de 0 | `DrawRegionRotozoomed` | +40 % |

(Les suppléments viennent des
[règles du budget de pixels](../../asmref.fr.md#budget-de-pixels-du-gpu) ; la taille d'une
région zoomée est d'abord multipliée par son échelle.) La couleur de multiplication
et le mode de mélange sont écrits à *chaque* appel, parce que ce sont des états
persistants du GPU qu'utilise chaque dessin ; `ioports.gpu.scaleX/Y` et `angle` ne
sont écrits que par les variantes qui les utilisent, ils peuvent donc être périmés
ensuite.

```lua
spr(0, x, y)                          -- simple
spr(0, x, y, 2, 2)                    -- zoomé
spr(0, x, y, 1, 1, angle)             -- pivoté
spr(7, 100, 80, nil, nil, nil, nil, "add")        -- halo additif
spr(SOLID, 0, 0, 640, 360, 0, rgba(0, 0, 0, a))   -- fondu au noir
```

Une chaîne de mode doit être un littéral (elle est résolue à la compilation) ; une
chaîne dans une variable atteindrait le GPU sous forme de pointeur. Gardez plutôt
un mode dans une variable sous forme de *nombre*.

### rect et rectfill

```text
rect(x1, y1, x2, y2 [, color])       -- contour de 1 pixel
rectfill(x1, y1, x2, y2 [, color])   -- plein
```

Coins opposés, tous deux **inclus**, dans n'importe quel ordre :
`rectfill(10, 20, 19, 24)` fait 10 x 5 pixels. Les coordonnées sont arrondies à
l'entier inférieur. `color` est un mot compacté (littéral, `rgba()`, `color()`,
`hex()`), blanc opaque par défaut ; un alpha inférieur à 255 mélange selon le mode
de mélange courant, que `rect` ne modifie pas. Renvoie `nil`.

**Coût : call** (`__builtin_vircon32_rect`, même pour des littéraux). Comment ils
dessinent : les deux utilisent la région 256 de la texture du BIOS, un unique pixel
blanc que le BIOS définit, si bien que rien n'est ajouté à votre cartouche.
`rectfill` est **un seul** dessin zoomé de ce pixel, mis à l'échelle du rectangle et
teinté par la couleur de multiplication. `rect` fait jusqu'à quatre dessins qui ne se
chevauchent pas (bords haut et bas sur toute la largeur, côtés entre les deux), si
bien qu'un contour translucide n'est pas plus sombre aux coins. L'appel restaure
l'état du GPU qu'il a touché (texture, région, couleur de multiplication, échelle),
il est donc sans danger au milieu de code `ioports.gpu.*` brut. Le coût en pixels est
le même que pour n'importe quel autre dessin : un `rectfill` plein écran coûte un
écran entier du budget de 9 écrans.

### print

```text
print(x, y, value)
```

Dessine `value` au pixel `x, y` avec la police du BIOS et renvoie `nil`.
Nombres, chaînes, booléens et `nil` sont tous acceptés (convertis comme le ferait
`tostring`). **x et y viennent en premier**, contrairement à PICO-8 et TIC-80, et un
quatrième argument est ignoré sans être évalué.

Les caractères sont dessinés à partir de la texture du BIOS (texture -1, numéro de
région = code du caractère), **10 x 20 pixels** chacun (voir
[texte du BIOS](../../asmref.fr.md#texte-du-bios)), si bien qu'une ligne de 640 pixels
contient 64 caractères. Les retours à la ligne ne sont pas gérés : faites un `print`
par ligne. La routine sauvegarde et restaure la texture et la région sélectionnées
autour du dessin. **Coût : call**, plus la conversion du nombre en texte quand
`value` est un nombre, et une allocation sur le tas pour le texte que vous
construisez avec `..` (voir [Arènes](#arènes) pour éviter que cela ne remplisse la RAM).

`printf` n'existe pas : c'est une erreur de compilation qui vous dit d'utiliser
`print(x, y, string.format(fmt, ...))`.

### clear, draw, mélange, sync

| Appel | Renvoie | Coût | Remarques |
|---|---|---|---|
| `ioports.gpu.clear()` | nil | inline | Efface avec le `bgcolor` courant. |
| `ioports.gpu.clear(color)` | nil | inline / folded | `color` est un nom prédéfini (`"black"`, `"white"`, `"blue"`, `"red"`, `"green"`), un littéral compacté, ou un mot compacté issu de `rgba()` / `hex()`. |
| `ioports.gpu.clear(r, g, b [, a])` | nil | inline / folded | Composantes de `0` à `255` (bornées, tronquées), alpha à 255 par défaut. La forme à utiliser pour des couleurs calculées : elle compacte pour vous dans le bon ordre des octets. |
| `ioports.gpu.draw([mode])` | nil | inline | Dessine la région sélectionnée en `gpu.x, gpu.y` avec les ports d'échelle et d'angle courants. `mode` vaut `"draw"` (par défaut), `"zoom"`, `"rotate"`, `"rotozoom"` ou de `0` à `3`. |
| `ioports.gpu.blending(mode)` | nil | inline | Règle le mélange : `"alpha"`/`"default"`, `"add"`, `"subtract"` (chaîne littérale). Équivaut à écrire le port `ioports.gpu.blending`. |
| `ioports.gpu.sync()` | nil | inline | `WAIT` ; identique à `system.wait()`. |

`clear` coûte un demi-écran du budget de pixels, et c'est un rectangle plein écran
dessiné avec le *mode de mélange actif* : une couleur d'effacement translucide (ou un
mélange `add`/`subtract`) se mélange avec la trame précédente au lieu de la remplacer.
C'est l'astuce derrière les traînées de flou de mouvement, et la raison pour laquelle
un nombre non littéral égaré donné comme couleur d'effacement laissait autrefois des
images fantômes. Un nombre qui n'est pas un mot littéral est désormais converti en
entier (avec un avertissement), et `--allow-float-as-clearcolor` (ou l'indication du
même nom) rétablit délibérément l'ancien comportement à bits de flottant.

```lua
ioports.gpu.clear("black")
ioports.gpu.clear(0xFF202020)        -- littéral compacté, exact
ioports.gpu.clear(r, g, b)           -- composantes tirées de variables
ioports.gpu.blending("add")          -- affecte tous les dessins suivants
```

### Couleurs : rgba, color, hex

Le mot de couleur du GPU est **`0xAABBGGRR`** : le rouge est l'octet de *poids
faible*, à l'inverse de l'habitude courante `#RRGGBB`.

| Appel | Renvoie | Coût | À utiliser pour |
|---|---|---|---|
| `rgba(r, g, b [, a])` | mot compacté | folded | Construire une couleur à partir de composantes. Chacune est bornée entre 0 et 255 et tronquée ; alpha vaut 255 par défaut. Les appels entièrement littéraux deviennent une seule constante (`rgba(1, 2, 3, 4)` vaut `0x04030201`). |
| `color(n)` | mot compacté | folded | Un nombre qui contient déjà une couleur compactée (lue dans une table, calculée, chargée depuis la carte mémoire). Arrondit à l'entier inférieur et ramène sur 32 bits ; `color(-1)` vaut `0xFFFFFFFF`. |
| `hex("0x...")` | mot compacté | à la compilation | Un littéral de chaîne de chiffres hexadécimaux, pris comme le mot exact, p. ex. `hex("0xFF8080FF")`. |

**Pourquoi elles existent.** Les nombres Lua sont ici des float32, avec 24 bits
significatifs, si bien qu'une variable contenant `0xFF202020` ne contient *pas* ces
bits ; et l'appel qui reçoit finalement la variable ne peut pas distinguer un
« nombre » d'un « mot ». Les trois intrinsèques produisent un **mot brut de 32 bits**
qui va directement vers un port sans être touché.

> [!WARNING]
> Un mot brut n'est pas une valeur Lua normale. Comme les valeurs sont codées en
> NaN-boxing (voir [FEATURES](https://github.com/wedge1020/v32lua/blob/main/doc/FEATURES.md)),
> un mot dont les bits de poids fort correspondent à une étiquette de type *est* de ce
> type pour le reste du programme : `rgba(0, 0, 192, 255)` vaut `0xFFC00000`, qui est
> `nil`. Passer le résultat directement à `spr`, `rect` ou à un port est toujours sans
> danger (il est simplement copié). **Le stocker dans une table, le tester (`if c then`)
> ou le comparer avec `nil` ne l'est pas.** L'idiome sûr consiste à garder les
> *composantes* sous forme de nombres et à appeler `rgba()` là où la couleur est utilisée.

Un `color(n)` à l'exécution passe par un float32, donc `color(x)` avec une variable
contenant `0x802040FF` donne `0x80204100`. Les couleurs d'alpha `0xFF` et les valeurs
rondes sont exactes ; quand les bits exacts comptent, gardez les composantes et
utilisez `rgba()`.

### ioports.gpu

| Propriété | Port matériel | Accès | Type | Signification |
|---|---|---|---|---|
| `texture` | `GPU_SelectedTexture` | R/W | int | Texture pour la définition des régions et les dessins : un nom `--#texture`, ou `-1` pour la texture du BIOS. |
| `region` | `GPU_SelectedRegion` | R/W | int | Emplacement de région, de 0 à 4095. |
| `minX`, `minY` | `GPU_RegionMinX/Y` | R/W | int | Coin supérieur gauche de la région, en pixels de texture. Règle aussi `hotX/hotY`. |
| `maxX`, `maxY` | `GPU_RegionMaxX/Y` | R/W | int | Coin inférieur droit de la région, inclus. |
| `hotX`, `hotY` | `GPU_RegionHotSpotX/Y` | R/W | int | Point d'ancrage. À écrire après `minX/minY`. |
| `x`, `y` | `GPU_DrawingPointX/Y` | R/W | int | L'endroit où le prochain dessin place le point d'ancrage. |
| `scaleX`, `scaleY` | `GPU_DrawingScaleX/Y` | R/W | float | Zoom pour les dessins zoomés. |
| `angle` | `GPU_DrawingAngle` | R/W | float | **Radians**, pour les dessins pivotés. (`spr()` prend des degrés.) |
| `bgcolor` | `GPU_ClearColor` | R/W | color | Utilisé par `clear()`. |
| `multiply` | `GPU_MultiplyColor` | R/W | color | Chaque dessin est multiplié par cette couleur (`0xFFFFFFFF` = aucun changement). |
| `blending` | `GPU_ActiveBlending` | R/W | int | `0x20` alpha, `0x21` add, `0x22` subtract ; ou appelez-le. |
| `pixels` | `GPU_RemainingPixels` | R | int | Pixels restants pour cette trame ; `-1` une fois le budget dépensé. |

Toutes sont **inline**. Méthodes : `clear`, `draw`, `blending`, `sync` ci-dessus.

## Entrées

```text
btn(id [, player])    -> boolean   held now
btnp(id [, player])   -> boolean   pressed this frame (edge)
```

`player` est une manette de 0 à 3 ; omis ou `nil`, il signifie « la manette déjà
sélectionnée », et aucun port n'est écrit.

| id | Bouton | Port | Nom `ioports.inp` |
|---|---|---|---|
| 0 | Gauche | `INP_GamepadLeft` | `left` |
| 1 | Droite | `INP_GamepadRight` | `right` |
| 2 | Haut | `INP_GamepadUp` | `up` |
| 3 | Bas | `INP_GamepadDown` | `down` |
| 4 | Start | `INP_GamepadButtonStart` | `START` |
| 5 | A | `INP_GamepadButtonA` | `A` |
| 6 | B | `INP_GamepadButtonB` | `B` |
| 7 | X | `INP_GamepadButtonX` | `X` |
| 8 | Y | `INP_GamepadButtonY` | `Y` |
| 9 | L | `INP_GamepadButtonL` | `L` |
| 10 | R | `INP_GamepadButtonR` | `R` |

C'est l'ordre de *Vircon32*, et non celui de PICO-8 ou de TIC-80. Un id hors de
0-10 renvoie `false`, et non une erreur. Il n'y a pas de forme sans argument
« n'importe quel bouton », pas d'entrée analogique ni de vibration : la console
n'en a pas.

**Comment ils se compilent.**

* `btn(literal)` sans joueur est **inline** : `IN` sur le port du bouton,
  comparaison avec 1, conversion en booléen. Trois ou quatre instructions.
* `btn(expr)` ou `btn(id, player)` est un **call** (`__builtin_vircon32_btn`),
  parce que le port dépend de l'id.
* `btnp()` est toujours un **call**. Le matériel dit seulement depuis combien de
  temps un bouton est enfoncé, donc v32lua garde son propre état précédent dans
  une table de 44 mots de RAM réservée par le compilateur (`player * 11 + id`) et
  met à jour l'entrée à chaque appel de `btnp`, quoi qu'il renvoie. Conséquence
  pratique : appelez `btnp(id)` **au plus une fois par trame et par bouton** : l'état
  stocké est rafraîchi par le premier appel, si bien qu'un second `btnp(id)` dans la
  même trame voit « était appuyé, est appuyé » et renvoie `false`. Inversement, un
  bouton que vous ne testez que dans une branche qui n'est pas atteinte à chaque
  trame signale un front par rapport à *la dernière fois que vous avez demandé*, et
  non par rapport à la dernière trame. Un `player` hors limites est ramené à 0-3.
* Nommer un `player` (`btn(id, 1)`, `btnp(id, 1)`) sélectionne cette manette et
  **la laisse sélectionnée** ; une lecture brute ultérieure de `ioports.inp.A` lit
  alors la manette de ce joueur. Sélectionnez explicitement (`ioports.inp.gamepad = 0`)
  quand vous mélangez les deux styles.

### ioports.inp

| Propriété | Port | Accès | Type | Signification |
|---|---|---|---|---|
| `gamepad` | `INP_SelectedGamepad` | R/W | int | Manette 0-3 que lisent les autres propriétés. La lecture renvoie la dernière valeur *que vous avez réglée* (les émulateurs renvoient une valeur fausse quand ce port est lu, donc l'environnement d'exécution la mémorise). |
| `status` | `INP_GamepadConnected` | R | bool | Manette sélectionnée connectée. |
| `left`, `right`, `up`, `down` | `INP_GamepadLeft/...` | R | int | Trames de maintien (`> 0` ; `1` = vient d'être appuyé) ou trames depuis le relâchement (`<= 0`, jusqu'à -3600). |
| `A` `B` `X` `Y` `L` `R` `START` | `INP_GamepadButton*` | R | int | Même codage. |
| `inputs` | tous les précédents | R | int | Un seul masque de bits, maintenu = 1 : bit 10 Gauche, 9 Droite, 8 Haut, 7 Bas, 6 Start, 5 A, 4 B, 3 X, 2 Y, 1 L, 0 R. |

Le codage en nombre de trames est ce qui permet à du code brut de détecter un nouvel
appui sans aucun état propre : `ioports.inp.A == 1` signifie « appuyé à cette
trame » (le matériel verrouille les entrées une fois par trame, donc les lectures ne
changent pas au milieu d'une trame). `ioports.inp.inputs` rassemble les onze ports
d'un coup, pratique pour enregistrer les entrées ; c'est un instantané de l'état
maintenu et il n'en existe pas de version à front. Voir [INPUT](../../asmref.fr.md#input)
et le [chapitre 8](../08-input.fr.md).

## Clavier et souris

> [!IMPORTANT]
> La console n'a **ni clavier ni souris**, seulement quatre manettes. Chaque appel
> de cette section lit un clavier ou une souris qui atteint la console *déguisé en
> manette* par un périphérique **v32io** : soit l'adaptateur matériel v32io (un
> clavier ou une souris USB que votre ordinateur voit comme une manette, qui
> fonctionne avec n'importe quel émulateur), soit une version modifiée de l'émulateur
> qui lit les propres périphériques de l'ordinateur (la branche `v32io` de
> [wedge1020/ComputerSoftware](https://github.com/wedge1020/ComputerSoftware)).
> Sans l'un d'eux, les programmes se compilent et tournent, mais aucune touche n'est
> jamais enfoncée et le pointeur ne bouge jamais. Proposez aussi des commandes à la manette.

**Ports.** Le clavier utilise par défaut le port de manette **2**, la souris le port
**3** (laissant 0 et 1 aux joueurs). Changez cela avec `--keyboard N` /
`--mouse N`, les indications `--#keyboard N` / `--#mouse N`, ou `kbd.port(n)` /
`mouse.port(n)` à l'exécution. Les ports se comptent à partir de 0 ; les menus des
émulateurs comptent à partir de 1 (le port 2 est « Gamepad 3 »). Une vraie manette
laissée sur ce port est lue comme un clavier et produit des touches aléatoires.

**À chaque trame.** Les périphériques signalent un événement par trame et doivent
être lus à chaque trame, sinon des événements sont perdus. Le compilateur s'en charge
pour vous dès que votre source utilise ces appels : chaque appel lit le périphérique,
le pilote de `game_loop()` le lit avant chaque trame, et `system.wait()` /
`ioports.gpu.sync()` le lisent avant leur `WAIT`. Une boucle `__rawasm__("WAIT")`
nue saute cela. Un programme sans appel clavier ni souris ne reçoit rien de ce code,
de sa RAM ni de sa lecture à chaque trame. Chaque appel de cette section est une
routine d'exécution de classe **call**.

### Clavier

| Appel | Renvoie | Signification |
|---|---|---|
| `key([k])` | booléen | Touche `k` maintenue ; sans `k` : n'importe quelle touche. |
| `keyp([k [, hold, period]])` | booléen | La touche s'est enfoncée à cette trame ; avec `hold` et `period` tous deux >= 0, elle se répète après `hold` trames toutes les `period` trames (0 = à chaque trame). Pas de répétition par défaut. |
| `kbd.read()` | nombre ou nil | Prochain *appui* de touche, sous la forme du caractère qu'il tape (Maj et Verr. Maj appliqués) ou, pour les touches qui ne sont pas des caractères, son code (Entrée 13, Retour arrière 8, flèches 1-4). |
| `kbd.event()` | nombre ou nil | Prochain événement brut : `+code` appuyée, `-code` relâchée, sans application de Maj. |
| `kbd.glyph(v)` | nombre ou nil | Le caractère de la police du BIOS que représente une valeur de `kbd.read()`, pour `print` / `string.char` ; `nil` pour un code de touche. |
| `kbd.port([n])` | nombre | Lit ou règle le port de manette (0-3) ; le régler vide les touches maintenues et la file. |
| `kbd.capslock()` | booléen | État de Verr. Maj (déduit des appuis ; désactivé au départ). |
| `kbd.connected()` | booléen | *Une manette* est branchée sur ce port. La console ne peut pas distinguer un périphérique v32io d'une vraie manette. |
| `kbd.clear()` | nil | Abandonne les événements non lus (les touches maintenues ne sont pas affectées). |

`k` est un code ou un **littéral de chaîne** résolu à la compilation : un caractère
(`"a"`, `"/"`, `" "` ; un caractère obtenu avec Maj désigne sa touche, donc `"A"` est
la touche `a`), ou un nom : `up down left right enter return tab
space backspace delete del escape esc capslock lshift rshift lctrl rctrl
lalt ralt lgui rgui f1`-`f12`, sans distinction de casse, plus les quatre noms valant
pour les deux côtés `shift ctrl alt gui`. Un nom littéral inconnu est une erreur de
compilation ; une chaîne contenue dans une variable n'est pas une touche (`false`).

Les codes désignent des *touches*, pas des caractères. Les lettres, les chiffres, l'espace et `` ` - = [ ] \ ; ' , . / ``
utilisent leur valeur ASCII US sans Maj (`a` = 97). Les autres :

| Code | Touche | Code | Touche |
|---|---|---|---|
| 1-4 | Haut, Bas, Gauche, Droite | 13 | Entrée |
| 5 | Verr. Maj | 14-25 | F1-F12 |
| 6, 7 | Maj gauche, droite | 26 | Alt droite |
| 8 | Retour arrière | 27 | Échap |
| 9 | Tab | 28, 29 | GUI gauche, droite |
| 10, 11 | Ctrl gauche, droite | 127 | Suppr |
| 12 | Alt gauche | | |

`kbd.read()` et `kbd.event()` vident la **même** file de 64 événements : utilisez donc
l'un ou l'autre (les événements au-delà de 64 sont abandonnés jusqu'à ce qu'ils soient
lus). Les caractères hors de l'ASCII US (accents, dessin de cadres) arrivent sous forme
de codes de la police du BIOS (128-255, les caractères de cadres 14-31 étant renvoyés
comme `256 + code`) ; `kbd.glyph()` annule cela.

```lua
local text = ""
function game_loop()
    local c = kbd.read()
    while c do
        if c == 8 then
            text = string.sub(text, 1, -2)       -- Retour arrière
        else
            local g = kbd.glyph(c)               -- nil pour les touches non textuelles
            if g then text = text .. string.char(g) end
        end
        c = kbd.read()
    end
    print(0, 0, text .. "_")
end
```

### Souris

| Appel | Renvoie | Signification |
|---|---|---|
| `mouse()` | `x, y, left, middle, right, scrollx, scrolly` | Pointeur en pixels d'écran, boutons sous forme de booléens, défilement toujours à `0` (le protocole n'a pas de place pour une molette). Même forme que le `mouse()` de TIC-80. |
| `mouse.pressed([b])`, `mouse.released([b])` | booléen | Un bouton de `b` s'est enfoncé / relâché à cette trame. Numéros de boutons : **1 gauche, 2 droit, 4 milieu**, à additionner pour « l'un quelconque de » ; sans argument : n'importe quel bouton. |
| `mouse.buttons()` | nombre | Boutons maintenus, 1 + 2 + 4. |
| `mouse.delta()` | `dx, dy` | Le déplacement de cette trame en pixels (après mise à l'échelle, avant bornage). |
| `mouse.position([x, y])` | `x, y` | Lit le pointeur, ou le place (borné aux limites). |
| `mouse.bounds(x1, y1, x2, y2)` | nil | Zone dans laquelle reste le pointeur (par défaut tout l'écran) ; `nil` garde un bord. |
| `mouse.scale([n])` | nombre | Pixels par pas, 2 par défaut (n >= 1). |
| `mouse.port([n])`, `mouse.connected()` | nombre, booléen | Comme pour le clavier. |

Le périphérique signale un *déplacement*, pas une position (deux compteurs en code
Gray à 12 positions, un par axe), et l'environnement d'exécution l'intègre dans son
propre pointeur, qui démarre au centre de l'écran (320, 180). Chaque lecture convertit
le changement depuis la dernière lecture en -5..+5 pas par axe, donc les lectures ne
doivent pas être espacées de plus de deux trames ; après une interruption, il reprend
simplement une nouvelle référence et le pointeur ne saute jamais. `mouse.position()`
et `mouse.scale()` sans argument ne font que lire.

```lua
function game_loop()
    local x, y, left = mouse()
    if mouse.pressed(1) then click_at(x, y) end
    rectfill(x - 1, y - 1, x + 1, y + 1)
end
```

Une globale ou une fonction à vous nommée `kbd` ou `mouse` remplace les fonctions
intégrées. Les mêmes `mouse()` et `kbd.*` fonctionnent aussi sous les couches PICO-8
et TIC-80 (dans leurs unités d'écran).

## Son

Le SPU a **16 canaux**. Chacun joue un son (une ressource `--#sound`) à la fois, avec
ses propres volume, vitesse, position et drapeau de boucle ; le SPU mixe l'audio d'une
trame au début de chaque trame. Voir [SPU](../../asmref.fr.md#spu) et le
[chapitre 9](../09-sound.fr.md).

v32lua vous donne deux espaces de noms au-dessus des ports bruts. `music.*` et `sfx.*`
sont le même mécanisme avec des valeurs par défaut différentes et une *comptabilité*
différente : `music` utilise par défaut le canal 0 ; `sfx` tourne sur les canaux 1-15,
si bien qu'un effet ne coupe jamais la musique.

| Appel | Renvoie | Coût | Remarques |
|---|---|---|---|
| `music.play(snd [, ch [, loop [, vol [, start]]]])` | canal | folded | `ch` de 0 à 15, 0 par défaut. `loop` booléen, false par défaut. `vol` de 0 à 8, 1 par défaut. `start` position de départ en échantillons (par défaut : aucune). |
| `music.pause([ch])` / `music.stop([ch])` | nil | folded | **Sans argument : les 16 canaux**, sfx compris. `stop` remet la position à zéro ; `pause` la conserve. |
| `music.resume([ch])` | nil | folded | Avec un canal : n'agit que si ce canal est *en pause* (il vérifie d'abord l'état). Sans argument : reprend tous les canaux en pause. |
| `music.playing([ch])` | booléen | folded | Vrai seulement tant que le canal joue réellement. Interrogez le matériel plutôt que de garder un drapeau : un drapeau se désynchronise dès qu'un son se termine de lui-même. |
| `music.volume(vol [, ch])` | nil | voir plus bas | |
| `sfx.play(snd [, ch [, vol [, speed]]])` | canal | **call** sans canal littéral | Canal suivant entre 1 et 15 ; ne boucle jamais. `speed` 1.0 = normal, change aussi la hauteur. |
| `sfx.stop([ch])` | nil | folded | Sans argument : arrête **seulement les canaux 1-15** (la musique continue). |
| `sfx.volume(vol [, ch])` | nil | voir plus bas | |
| `ioports.spu.cmd(mode)` | nil | inline | Commande SPU brute sur le canal *sélectionné* (plus bas). |

**`volume` a trois significations, choisies par le second argument :**

| Appel | Effet |
|---|---|
| `music.volume(v)` | Chaque canal que `music.play` a revendiqué en dernier. Toujours un **call** (les canaux possédés ne sont connus qu'à l'exécution). |
| `music.volume(v, -1)` | Le véritable volume **global** (`ioports.spu.volume`, borné entre 0 et 2) : tout. |
| `music.volume(v, n)` | Le canal `n` seulement (borné entre 0 et 8). |

`sfx.volume` fait de même avec les canaux que `sfx.play` a revendiqués. Le compilateur
suit la propriété dans deux masques de bits réservés en RAM, mis à jour uniquement par
`.play()` : un canal est « à music » ou « à sfx » *par convention, selon la manière dont
vous y avez joué en dernier*, et non par quoi que ce soit dans le matériel. Ainsi,
`sfx.volume(0.3)` baisse les effets et laisse la musique tranquille.

**Repliement (*folding*).** Si chaque argument est une constante connue à la compilation
(les noms `--#sound` comptent), l'appel devient une séquence linéaire de `OUT` ; un seul
argument dynamique envoie tout l'appel vers la routine d'exécution. `sfx.play(BLIP)` est
donc toujours un appel ; c'est aussi le code le plus petit, et le curseur est un seul mot
de RAM réservé. Le curseur avance sans vérifier si un canal est libre : chercher
coûterait jusqu'à 15 lectures de port par effet, sur un chemin exécuté à chaque saut et à
chaque pas, pour se protéger du cas de 15 effets qui se chevauchent, cas dans lequel le
plus ancien est de toute façon celui qu'il vaut mieux perdre.

**Alias à la compilation.** `play = music.play` enregistre un alias et n'émet rien ;
les appels `play(...)` ultérieurs se compilent en un code en ligne identique. Peuvent
recevoir un alias : `music.play/pause/resume/stop/playing/volume`,
`sfx.play/stop/volume`. Un alias est un *nom*, pas une valeur : le mettre dans une
table ou le passer en argument est une erreur de compilation, et
`local p = music.play` se compile mais donne un avertissement, puisque les alias
valent pour tout le programme.

### Les règles d'ordre des ports (SPU brut)

Trois comportements de la console échouent **silencieusement** si vous écrivez les
ports dans le mauvais ordre. `music.play` et `sfx.play` suivent déjà la règle ; elle
concerne le code `ioports.spu` écrit à la main.

```text
select channel          ioports.spu.channel   = ch
stop it                 ioports.spu.cmd("stop")           -- 1
assign the sound        ioports.spu.chansound = snd
set volume              ioports.spu.chanvolume = v
play                    ioports.spu.cmd("play")
loop flag, then seek    ioports.spu.chanloop  = true      -- 2
                        ioports.spu.chanpos   = n         -- 3
```

1. Un son ne peut être assigné qu'à un canal **arrêté** ; sinon, l'écriture est
   abandonnée.
2. et 3. `play` **écrase** le drapeau de boucle du canal (avec le `soundloop` propre
   au *son*) et sa position : réglez-les donc *après* la commande, même quand la
   valeur est `false`/0.

`play` sur un canal *en pause* le reprend sans toucher à la position ni à la boucle ;
sur un canal qui joue, il le relance à partir de 0. Il n'y a pas de commande de reprise
par canal (`resumeall` reprend tous les canaux en pause). Si une « reprise » redémarre
depuis le début, c'est que le canal était *arrêté*, pas en pause : le son est arrivé à
sa fin, et le diagnostic est un drapeau de boucle perdu. `pause` sur un canal terminé le
laisse en pause à la position 0.

Modes de `ioports.spu.cmd()` : `"play"`, `"pause"`, `"stop"`, `"pauseall"`,
`"resume"`, `"allstop"`, plus les alias `"resumeall"` (= `"resume"`, qui reprend tous
les canaux *en pause*) et `"stopall"` (= `"allstop"`). Omis ou `nil`, il signifie
`"play"`.

### ioports.spu

| Propriété | Port | Accès | Type | Signification |
|---|---|---|---|---|
| `volume` | `SPU_GlobalVolume` | R/W | float | Volume principal, borné entre 0 et 2. |
| `channel` | `SPU_SelectedChannel` | R/W | int | Canal de 0 à 15 pour `chan*` et `cmd()`. |
| `sound` | `SPU_SelectedSound` | R/W | int | Son sur lequel agissent les trois propriétés suivantes. |
| `length` | `SPU_SoundLength` | R | int | Longueur du son sélectionné en échantillons. |
| `soundloop` | `SPU_SoundPlayWithLoop` | R/W | bool | Le son sélectionné boucle par défaut. |
| `loopstart`, `loopend` | `SPU_SoundLoopStart/End` | R/W | int | Points de boucle, en échantillons. |
| `state` | `SPU_ChannelState` | R | int | `0x40` arrêté, `0x41` en pause, `0x42` en lecture. |
| `chansound` | `SPU_ChannelAssignedSound` | R/W | int | Son assigné au canal. |
| `chanvolume` | `SPU_ChannelVolume` | R/W | float | Borné entre 0 et 8. |
| `chanspeed` | `SPU_ChannelSpeed` | R/W | float | 1.0 normal ; de 0 à 128 ; change la hauteur. |
| `chanloop` | `SPU_ChannelLoopEnabled` | R/W | bool | Le canal boucle. À écrire **après** `cmd("play")`. |
| `chanpos` | `SPU_ChannelPosition` | R/W | int | Position en échantillons, bornée à la longueur du son. |

Les écritures de NaN ou d'infini sur les ports flottants sont ignorées.

> [!NOTE]
> L'assembleur n'accepte les noms de ports et de commandes (`SPU_Command`,
> `SPUCommand_PlaySelectedChannel`) que comme opérandes de `IN`/`OUT`. En assembleur
> en ligne, écrivez des nombres pour tout le reste : `OUT SPU_Command, 0x31` convient,
> `MOV R0, SPUCommand_PauseSelectedChannel` est une erreur d'assemblage.

## Système et minuterie

| Appel | Renvoie | Coût | Signification |
|---|---|---|---|
| `system.wait()` | nil | inline | `WAIT` : termine le travail de cette trame et dort jusqu'au début de la trame suivante. Équivaut à `ioports.gpu.sync()`. |
| `system.halt()` | nil | inline | `HLT` : arrête définitivement le CPU. |
| `system.frames()` | nombre | inline | Trames depuis la mise sous tension (`TIM_FrameCounter`). Les `()` sont facultatives. |
| `system.cycles()` | nombre | inline | Cycles CPU utilisés jusqu'ici *dans cette trame* (`TIM_CycleCounter`), remis à 0 à chaque trame. Les `()` sont facultatives. |
| `system.date()` | `"YYYY-MM-DD", y, m, d` | call | Horloge temps réel ; complétée par des zéros, quatre valeurs. |
| `system.time()` | `"HH:MM:SS", h, m, s` | call | De même. |

`system.cycles()` lu juste avant `system.wait()` vous dit quelle part de la trame de
250 000 cycles vous avez utilisée ; `system.frames()` tourne librement, c'est donc la
bonne base pour un minutage « toutes les N trames ». Aucun des deux n'est le temps de
l'horloge murale. `system.date()` / `system.time()` décodent l'horloge de la puce de
minuterie ; il n'y a pas de formatage `os.date`, et la règle des années bissextiles
est celle du calendrier grégorien. Un `system.foo()` inconnu est une erreur de
compilation.

| `ioports.tim` | Port | Type | Signification |
|---|---|---|---|
| `date` | `TIM_CurrentDate` | int, R | `year * 65536 + day of year`. |
| `time` | `TIM_CurrentTime` | int, R | Secondes depuis minuit. |
| `frames` | `TIM_FrameCounter` | int, R | = `system.frames`. |
| `cycles` | `TIM_CycleCounter` | int, R | = `system.cycles`. |

| `ioports.rng` | Port | Type | Signification |
|---|---|---|---|
| `value` | `RNG_CurrentValue` | int, R | Prochain nombre aléatoire matériel, de 1 à 2147483646. |
| `seed` | `RNG_CurrentValue` | int, W | Réinitialise la graine (le bit de signe est abandonné ; une graine de `0` est ignorée). |

Le générateur matériel est un petit générateur congruentiel linéaire (voir
[RNG](../../asmref.fr.md#rng)) : après une réinitialisation, il produit la même séquence
à chaque exécution jusqu'à ce que vous lui donniez une graine. Prenez la graine dans
l'horloge si vous voulez de la variété, par exemple
`ioports.rng.seed = ioports.tim.time`. `math.random()` lit le même port et
`math.randomseed()` l'écrit, si bien que `ioports.rng` et `math.random` sont un seul
et même générateur : chaque appel de l'un ou de l'autre consomme une valeur, et
redonner une graine par l'un redémarre la séquence pour les deux.

| `ioports.car` / `ioports.mem` | Port | Type | Signification |
|---|---|---|---|
| `car.connected` | `CAR_Connected` | bool | Cartouche présente (toujours vrai pour du code de cartouche). |
| `car.romsize` | `CAR_ProgramROMSize` | int | Taille de la ROM du programme, en mots. |
| `car.numvtex`, `car.numvsnd` | `CAR_NumberOfTextures/Sounds` | int | Ressources de la cartouche. |
| `mem.connected` | `MEM_Connected` | bool | Une carte mémoire est insérée. |

## Cartes de tuiles

```text
tilemap.get(MAP, x, y)                                      -> number or nil
tilemap.set(MAP, x, y, v)                                   -> v
tilemap.render(MAP, sx, sy, w, h, x, y, tile_w, tile_h [, skip])
```

`MAP` est un nom nu déclaré par `--#tilemap MAP "file.csv"` ou
`--#tilemap MAP "level.tmx" ["Layer"]`, résolu à la compilation, jamais une valeur d'exécution. Les trois appels sont de classe **call**.

* **Un fichier CSV** est un texte simple : une ligne par rangée, des identifiants de tuiles
  séparés par des virgules, toutes les rangées de même longueur (une carte irrégulière
  est une erreur de compilation plutôt qu'une lecture silencieuse de données
  aberrantes). La sortie *Export As CSV* de Tiled fonctionne telle quelle. Un
  identifiant de tuile n'a pas de signification fixe, mais `tilemap.render` le traite
  comme un identifiant de région à passer à `spr()`.
* **Une carte Tiled** (`.tmx`, il faut v32lua `20261224-dev` ou plus récent) donne un
  calque de tuiles, le premier ou celui qu'on nomme. Ses numéros sont ceux de
  `tiled2vircon` : les tuiles se comptent à partir de 0 et une case vide vaut aussi 0 ;
  laissez donc vide la première tuile et passez 0 comme `skip`. Les données d'un calque
  peuvent être en CSV, XML ou Base64 (brut, zlib, gzip) ; les cartes infinies ne sont pas lues.
* **Un `.vmap`** (demande v32lua `20261229-dev` ou plus récent), tel que l'écrit
  `tiled2vircon`, ne contient que les numéros des tuiles : sa taille suit donc le
  chemin, `--#tilemap MAP "walls.vmap" WIDTH [HEIGHT]`, en tuiles. Donnez les
  deux : la hauteur est vérifiée.
* **Les constantes.** `MAP_WIDTH` et `MAP_HEIGHT` (en tuiles) viennent avec toute carte ;
  `MAP_TILE_WIDTH` et `MAP_TILE_HEIGHT` (en pixels) avec un `.tmx`. Un nom que le programme
  déclare lui-même n'est pas touché.
* **Où elle réside.** Les données sont intégrées sous forme de littéraux dans la ROM du
  programme, et non comme ressource du XML de la cartouche. `tilemap.get` les lit dans
  la ROM sans coût en RAM. Le **premier** `tilemap.set` sur une carte alloue une copie
  en RAM de toute la carte et l'y copie, après quoi cette carte est modifiable ; la
  promotion se fait carte par carte. Prévoyez l'allocation (voir [Arènes](#arènes)) ;
  l'environnement d'exécution l'épingle.
* **Les coordonnées** sont `(column, row)` à partir de 0. `get` hors limites renvoie
  `nil` ; `set` hors limites ne fait rien. Les valeurs ne sont pas bornées.
* **`render`** dessine un bloc de `w` x `h` cellules commençant à la cellule
  `(sx, sy)` au pixel d'écran `(x, y)`, espacées de `tile_w` / `tile_h` pixels, à
  raison d'un `spr()` par cellule visible. `sx`/`sy` sont bornés à la carte, si bien
  que vous pouvez sans danger faire passer une position de défilement au-delà du
  bord. `tile_w`/`tile_h` sont obligatoires et ne règlent que l'*espacement* : chaque
  région est dessinée à sa propre taille, donc une région plus petite se cale contre
  le coin supérieur gauche de sa cellule. `skip` (facultatif) : les cellules ayant
  cette valeur ne sont pas dessinées du tout, la manière habituelle d'omettre les
  cellules vides.
* **Le défilement se fait par cellules entières.** Il n'y a pas de décalage
  inférieur à une tuile ; un jeu à défilement fluide dessine une rangée/colonne
  supplémentaire et décale lui-même l'origine du bloc (voir le
  [chapitre 12](../12-tutorial-scroller.fr.md)).
* Pas d'aides pour les collisions : chaque calque est une carte à part, dessinée dans
  l'ordre ; « est-ce un mur ? » revient à comparer l'identifiant de tuile.

Le chemin du fichier est résolu **par rapport au dossier du fichier source que vous
compilez** (aussi pour une indication dans un fichier inclus), comme les chemins de
textures et de sons (un chemin absolu est utilisé tel quel), si bien que le dossier
depuis lequel vous compilez n'a pas d'importance. Une carte introuvable arrête la
compilation avec `--#tilemap 'M': could not open 'x.csv' (a tilemap path is
relative to the source file's folder, not to the current directory; tried
'dir/x.csv')`.

Voir le [chapitre 14](../14-tilemaps-and-saves.fr.md).

## Carte mémoire

La carte mémoire est un vrai périphérique : un stockage persistant projeté à
`0x30000000` (256K mots), distinct de la RAM et de la ROM, et réécrit dans son fichier
par l'émulateur à la fin de toute trame au cours de laquelle il a changé (voir
[MEMCARD](../../asmref.fr.md#memcard)). La machine virtuelle est **adressée par mots** :
une position avance donc d'un mot de 4 octets à la fois, et une chaîne prend un mot
par caractère.

| Appel | Renvoie | Coût | Signification |
|---|---|---|---|
| `memcard.save(v, pos)` / `memcard[pos] = v` | `v` | inline | Écriture brute d'exactement un mot en `pos`. Aucune comptabilité. |
| `memcard.load(pos)` / `memcard[pos]` | valeur | inline | Lecture brute d'un mot. `memcard.load()` sans position lit la position 0. |
| `memcard.save(v)` | `v` | call | **Ajout automatique** à un curseur gardé *sur la carte*, selon le type (voir plus bas). |
| `memcard.load_table(pos)` | table ou nil | call | Reconstruit une table vidée par `memcard.save(t)` ; `nil` si `pos` ne contient pas de vidage de table. `pos` est obligatoire. |
| `memcard.title(str\|table)` | nil | call | Règle le titre/identifiant de la carte, de 20 mots : une chaîne (un caractère par mot, tronquée ou complétée par des zéros) ou une table de 20 nombres. |
| `memcard.title()` | table | call | Le titre sous forme d'une **nouvelle** table de 20 éléments (à partir de 1). Alloue à chaque appel : lisez-le une seule fois. |

**Disposition** (les positions sont relatives à la zone de données) :

| Position | Contenu |
|---|---|
| -24 .. -5 | Titre/identifiant (20 mots), ce qu'écrit `memcard.title()` |
| -4 .. -2 | Réservé |
| -1 | Curseur d'ajout automatique : `memcard.load(-1)` donne « mots ajoutés jusqu'ici » |
| 0 .. 262119 | Vos données (jusqu'à l'adresse `0x3003FFFF`) |

**La forme à ajout automatique** écrit `[tag][...]` au curseur et le fait avancer :
une chaîne donne `[1][length][chars...]`, une table `[2][pair count][k, v, ...]`,
tout le reste `[0][raw value]`. `memcard.load()` ne suit *pas* le curseur ; pour
relire un enregistrement ajouté, lisez son mot d'étiquette à une position que vous
connaissez.

**Ce qui survit à une extinction.** Les nombres, les booléens et `nil`, toujours.
Une chaîne ou une table sauvegardée avec la forme à ajout automatique est copiée
entièrement (les paires clé/valeur directes d'une table, sans récursion) et revient
avec `load_table`. Une **chaîne, une table ou une fonction sauvegardée à une position
explicite** (ou trouvée *à l'intérieur* d'une table vidée) est stockée sous forme de
pointeur brut : valide pendant la même exécution, dénuée de sens après un redémarrage,
parce que rien ne garantit que la disposition du tas et de la ROM sera la même.
Stockez des nombres.

Autres faits et pièges :

* Le vidage d'une table est un parcours brut du stockage par hachage de la table
  (toutes les tables sont actuellement stockées par hachage), dans un ordre sans
  intérêt. Ne dépendez pas de l'ordre des clés.
* `memcard.title(...)` avec un mauvais argument arrête le programme avec un écran
  rouge `PANIC`, après que les premiers mots d'une table ont déjà été écrits. Les mots
  d'une table passent par une conversion flottant vers entier : utilisez `-1` pour
  `0xFFFFFFFF`, et restez sous 2^24 pour l'exactitude.
* Il n'y a pas d'appel de formatage ni d'effacement : écrivez des zéros.
* Vérifiez `ioports.mem.connected` avant de compter sur elle.
* Les positions 0..19 sont libres pour *vous* ; la vraie zone de signature de la
  bibliothèque d'origine se trouve au début de la carte, dans ce que v32lua appelle le
  bloc de titre, et c'est pourquoi `lib/memcard.lua` déplace sa signature aux
  positions 0..19 (voir [Modules de bibliothèque](#modules-de-bibliothèque)).
* `memcard.*` n'est **pas** l'API de `dget`/`dset` de PICO-8 ni de `pmem` de TIC-80,
  qui utilisent la même carte avec leurs propres dispositions. Sous ces couches, seul
  `memcard[...]` est rejeté par le compilateur (voir
  [Ce qui n'est pas disponible](#ce-qui-nest-pas-disponible)).

Voir le [chapitre 14](../14-tilemaps-and-saves.fr.md).

## Arènes

```text
arena.mark()      -> number    open an arena (current heap top)
arena.release(m)  -> nil       free everything allocated since mark m
arena.used()      -> number    heap words in use
```

Demande `--gc arena` (ou `--#gc arena`) ; sans cela, utiliser `arena.*` est une erreur
de compilation. Elles fonctionnent sous toutes les API. Par défaut, le tas est un
allocateur à incrément qui ne libère rien de lui-même, si bien que chaque chaîne que
vous construisez avec `..`, chaque table et chaque fermeture restent jusqu'à la
réinitialisation. Une arène est le remède bon marché : allouez librement, puis faites
`release` en quelques instructions, quelle que soit la quantité allouée.

```lua
function game_loop()
    local m = arena.mark()
    ioports.gpu.clear("black")
    print(8, 8, "score: " .. score .. "  frame " .. system.frames())
    arena.release(m)          -- les chaînes temporaires ont disparu
end
```

Jusqu'à 16 marques peuvent être ouvertes en même temps ; libérer une marque extérieure
ferme les marques intérieures ; un mauvais `release` ou une 17e marque provoque un
arrêt avec un écran rouge `ARENA ERROR`. La règle : après la libération, rien de ce qui
survit à l'arène (une globale, une table plus ancienne, une upvalue extérieure) ne doit
encore faire référence à une valeur créée à l'intérieur. `--gc-check` trouve les
violations pendant le développement. Le chapitre [13](../13-memory-and-arenas.fr.md)
explique le modèle ; la description en amont est
[USAGE.md section 7](https://github.com/wedge1020/v32lua/blob/main/doc/USAGE.md#7-heap-management---gc).

## Ramasse-miettes

```text
collectgarbage([option])       option: a string literal, default "collect"
```

| Appel | Renvoie | Effet |
|---|---|---|
| `collectgarbage()`, `collectgarbage("collect")` | 0 | Un passage complet de marquage-balayage (*mark-and-sweep*) immédiatement. |
| `collectgarbage("count")` | nombre | Tas utilisé en Ko, blocs libres non comptés ; en Ko entiers sous `--int`. |
| `collectgarbage("step")` | `true` | Un passage complet immédiatement. |
| `collectgarbage("stop")` | 0 | Pas de passage en fin de trame (une allocation qui ne trouve pas de place déclenche quand même un passage). |
| `collectgarbage("restart")` | 0 | De nouveau des passages en fin de trame. |
| `collectgarbage("isrunning")` | booléen | `false` après `"stop"`. |

Demande `--gc marksweep` (ou `--#gc marksweep`) ; sans cela, ou avec une autre option,
l'appel est une erreur de compilation. Un programme qui définit sa propre fonction
`collectgarbage` la conserve. La durée d'un passage croît avec les données vivantes ;
voir le [chapitre
13](../13-memory-and-arenas.fr.md#le-ramasse-miettes----gc-marksweep).

## Fonctions intégrées du langage et bibliothèque standard

Tout ce qui suit est compilé dans le programme ; rien n'a besoin d'un fichier. Les
nombres sont des float32 (24 bits significatifs ; entiers de 32 bits avec
[`--int`](../16-advanced-features.fr.md#mode-entier---int)) et les chaînes contenant des nombres sont converties dans les
calculs (`"5" + 1` vaut 6). Le chapitre [5](../05-lua-on-vircon32.fr.md) couvre le
langage ; voici à quoi ressemble la surface de la bibliothèque et où elle s'écarte du
vrai Lua.

### Fonctions intégrées

| Nom | Remarques |
|---|---|
| `tostring(v)` | Exactement un argument. Les nombres entiers s'affichent sans virgule décimale, les autres avec jusqu'à six chiffres après la virgule et sans zéros finaux. |
| `tonumber(v [, base])` | Un ou deux arguments ; renvoie `nil` si le texte n'est pas un nombre. La forme à deux arguments suit les règles de Lua 5.4. |
| `type(v)` | Exactement un argument. |
| `pairs(t)`, `ipairs(t)` | Pour `for k, v in ...`. Un appel `pairs`/`ipairs` directement dans l'en-tête du `for` est compilé en un appel direct à l'environnement d'exécution (sans fermeture). `next` ne peut pas être appelé seul. |
| `setmetatable`, `getmetatable`, `rawget`, `rawset`, `rawlen`, `rawequal` | Événements pris en charge : `__index` (table ou fonction), `__newindex`, `__call`, `__tostring`, `__len`, `__metatable`. **Pas** `__add`, `__eq`, `__lt`, `__concat` et compagnie : les opérateurs se compilent en simples instructions flottantes. La métatable n'est consultée qu'en cas d'absence de la clé ou pour une nouvelle clé. |
| `goto` / `::label::` | Portée limitée au bloc ; l'idiome `goto continue` fonctionne. |
| `#`, `..` | Longueur des chaînes et des tables ; la concaténation alloue (voir [Arènes](#arènes)). |
| `//`, `%`, `^`, `& \| ~ << >> ~` | Division entière par défaut, modulo, puissance, opérateurs bit à bit. Les opérandes bit à bit sont arrondis à l'entier inférieur et pris modulo 2^32, les résultats sont reconvertis en float32, si bien que les valeurs de plus de 24 bits significatifs perdent leurs bits de poids faible (`0xDEADBEEF` est arrondi). `>>` est ici logique. |

Les valeurs de retour multiples et `...` fonctionnent (jusqu'à 32 valeurs par liste).

### `math`

`abs acos asin atan atan2 ceil cos cosh deg exp floor fmod frexp ldexp log
log10 max min modf pow rad random randomseed sin sinh sqrt tan tanh`, et
les constantes `math.pi`, `math.e`, `math.huge`.

Coûts et écarts à connaître :

* **Inline** (une instruction matérielle, parfois avec une garde) :
  `floor`, `ceil`, `abs`, `min`, `max`, `sin`, `acos`, `atan`, `atan2`,
  `pow`, `fmod`, `log`, et `sqrt` (sous forme de `POW` avec un bornage à 0). **Appels**
  à des routines d'exécution : `cos` (dérivé de `sin`), `tan`, `asin`, `exp`,
  `log10`, `deg`, `rad`, `sinh`, `cosh`, `tanh`, `random`. `min` et `max` prennent un
  ou plusieurs arguments.
* Les angles sont en **radians**.
* `atan(x)` prend **un** argument ; utilisez `atan2(y, x)` pour deux. `log(x)` est le
  logarithme népérien et prend un argument (`math.log(8, 2)` est une erreur de
  compilation) ; `log(0)` et le `log` d'un nombre négatif donnent un grand nombre
  négatif plutôt qu'un infini, parce qu'un infini ou un NaN serait relu comme une
  valeur étiquetée. `sqrt` d'un nombre négatif vaut 0. La division par zéro donne de
  même un résultat fini (saturé). Voir
  [NaN-boxing](https://github.com/wedge1020/v32lua/blob/main/doc/NaN_boxing.md).
* `math.fmod(x, y)` prend le signe de `x`, comme en vrai Lua
  (`math.fmod(-7, 3)` vaut -1) ; l'opérateur `%` prend le signe de `y` (2).
* `math.random()` est dans [0, 1) ; `math.random(n)` est un entier dans
  [1, n] ; `math.random(m, n)` dans [m, n]. `math.randomseed(x)` prend un argument ;
  un nombre négatif donne la même graine que sa valeur absolue (`-5` comme `5`), et un
  non-nombre (une chaîne, `nil`) prend la graine dans l'horloge. Il n'y a **pas** de
  `math.tointeger`, `math.type` ni `math.ult` ; `math.maxinteger` et `math.mininteger`
  n'existent qu'avec `--int`. Lire un nom de `math` qui n'existe pas se compile, et
  arrête la cartouche avec `ATTEMPT TO INDEX A
  NON-TABLE VALUE` ; en appeler un est une erreur de compilation.
* `math.huge` vaut environ 3,4e15, et non le plus grand float32 (3,4e38).
* `modf` et `frexp` renvoient deux valeurs.

### `string`

`byte char find format gsub len lower rep reverse sub upper`

| Fonction | Écart par rapport au vrai Lua |
|---|---|
| `string.find(s, pat)` | **Recherche de sous-chaîne simple uniquement** (pas de motifs, pas d'arguments `init`/`plain`) ; ne renvoie que l'indice de début, pas celui de fin. |
| `string.gsub(s, pat, repl)` | **Remplacement de sous-chaîne simple** de chaque occurrence sans chevauchement ; ne renvoie que la nouvelle chaîne (pas de compte, pas de limite `n`). |
| `string.format(fmt, ...)` | `%d %i %u %f %e %E %g %G %s %c %q %x %X %%`, drapeaux `-` et `0`, largeur, `.precision`. Pas de drapeaux `+`, espace ou `#`, pas de `%o`. |
| `string.byte(s [, i [, j]])`, `string.char(...)` | Comme en Lua. `char` et `format` ne sont *pas* disponibles comme méthodes. |
| `string.sub(s, i [, j])` | Les indices négatifs fonctionnent (`string.sub(s, -2)`). |
| `string.match`, `gmatch` | **Non implémentées** : erreur de compilation. |

Les méthodes fonctionnent sur les valeurs de chaîne pour `len sub upper lower rep byte find
reverse gsub` : `s:sub(2, #s)`, `("abc"):upper()`. Toute autre méthode sur un
*littéral* de chaîne est une erreur de compilation qui nomme le remplacement :
`("%d"):format(x)` donne `string method ':format()' is not supported
(...); use string.format(fmt, ...) instead of (fmt):format(...)`. Sur une variable,
le même appel (`s:format(x)`) n'est pas diagnostiqué et arrête la cartouche à
l'exécution (`ATTEMPT TO INDEX A NON-TABLE VALUE`) ; utilisez la forme pointée.
Les chaînes sont immuables et occupent **un mot par caractère**, si bien que
construire une longue chaîne morceau par morceau consomme une quantité de mémoire
quadratique. Les chaînes utilisées comme clés de table se comparent par leur contenu.
Un caractère NUL est stocké en interne comme le mot 256 (`string.byte` le relit quand
même comme 0).

### `table`

`concat insert move pack remove sort unpack`

* `table.insert(t, v)` / `table.insert(t, pos, v)` ; `table.remove(t [, pos])`
  renvoie la valeur retirée.
* `table.sort(t [, comp])` trie sur place ; `comp(a, b)` renvoie vrai quand
  `a` passe avant `b`.
* `table.concat(list [, sep [, i [, j]]])`.
* `table.pack(...)` règle `.n` d'après le nombre statique d'arguments ; il ne peut
  pas transmettre le `...` propre à une fonction englobante.
* `table.unpack(t [, i [, j]])` se déploie entièrement là où plusieurs valeurs sont
  acceptées (dernier argument, `return`, constructeur) ; ailleurs, seulement la
  première valeur. Il n'y a pas de `unpack` global en mode natif.

## Assembleur en ligne

```lua
local speed = 5.0
__asm__("MOV R0, {speed}\nFADD R0, 1.5\nMOV {speed}, R0")
__rawasm__("WAIT")
```

Les deux prennent **un seul littéral de chaîne** (écrivez les retours à la ligne
sous la forme `\n`), et remplacent `{name}` par l'opérande mémoire de cette variable :
`[BP - n]` pour une locale, `[BP + n]` pour un paramètre, `[var_name]` pour une
globale. Une locale capturée par une fermeture contient un pointeur vers sa boîte au
lieu de la valeur.

| | Comportement |
|---|---|
| `__asm__("...")` | Le compilateur sauvegarde les registres et le pointeur de pile qu'il utilisait et les restaure ensuite ; les changements de registres à l'intérieur de la « bulle » sont perdus à l'extérieur. Des garde-fous, pas un filet de sécurité. |
| `__rawasm__("...")` | Copié tel quel dans la sortie, sans aucune protection. C'est ainsi que sont écrits les propres tests du compilateur (des étiquettes comme `__debug1:` pour les points d'arrêt dans v32sim). |

Une fonction dont le corps contient de l'assembleur en ligne ne reçoit aucune
indication `returns=` pour l'optimiseur v32opt, puisque le compilateur ne peut pas
voir ce que fait l'assembleur. Attention à la
[règle des constantes de l'assembleur](#ioportsspu) : des noms comme `SPU_Command`
ne sont acceptés que comme opérandes de `IN`/`OUT`. Le jeu d'instructions se trouve
dans la [référence du matériel](../../asmref.fr.md), et le
[chapitre 16](../16-advanced-features.fr.md) contient des exemples commentés.

## Modules de bibliothèque

Les `lib/*.lua` sont des sources Lua ordinaires, des portages des en-têtes de la
bibliothèque C d'origine de Vircon32. Ils n'ajoutent **aucune** magie au compilateur :
`--#include "name.lua"` insère le texte avant l'analyse, et ils sont cherchés dans le
dossier du fichier qui les inclut, le répertoire de travail, chaque entrée de la
variable d'environnement `V32LUA_INCLUDE`, puis l'emplacement d'installation
(`/usr/local/Vircon32/v32tools/include/v32lua` par défaut), et enfin
`include/v32lua` à côté de l'exécutable du compilateur. Chaque fichier est inclus au
plus une fois. Tout ce qu'ils définissent est global : ils ne coûtent donc de
l'espace de code que pour ce que vous incluez, et des conflits de noms avec vos
propres fonctions sont possibles (la dernière définition l'emporte). Les sept se
compilent ensemble sans conflit. Voir le [chapitre 15](../15-libraries-and-structure.fr.md).

### `video.lua` (d'après `video.h`)

Se compile directement en écritures `ioports.gpu.*` : aucun coût d'exécution au-delà
des `OUT`.

| Nom | Signification |
|---|---|
| `VIRCON32_BLEND_ALPHA`, `_ADD`, `_SUBTRACT` | `0x20`, `0x21`, `0x22`. |
| `select_texture(id)`, `select_region(id)` | Écrivent le port. |
| `define_region(minX, minY, maxX, maxY, hotX, hotY)` | S'applique à la région sélectionnée. |
| `define_region_topleft(minX, minY, maxX, maxY)` | Point d'ancrage en haut à gauche. |
| `define_region_center(minX, minY, maxX, maxY)` | Point d'ancrage au centre (division entière par 2). |
| `define_region_matrix(firstId, firstMinX, firstMinY, firstMaxX, firstMaxY, firstHotX, firstHotY, elementsX, elementsY, gap)` | Définit `elementsX * elementsY` régions égales aux identifiants consécutifs, rangée par rangée, à partir du rectangle de la première région ; `gap` est l'espacement entre les régions dans les deux directions. |

### `audio.lua` (d'après `audio.h`)

Des enveloppes à la manière du C, « sélectionner puis agir », sur `ioports.spu.*`. Un
complément à `music.*` / `sfx.*`, pas un remplacement : vous perdez la comptabilité des
canaux, et c'est à vous de suivre la règle d'ordre des ports.

| Nom | Signification |
|---|---|
| `sound_channels` = 16 ; `channel_stopped` / `channel_paused` / `channel_playing` = `0x40` / `0x41` / `0x42` | Constantes. |
| `select_sound(id)`, `select_channel(id)`, `get_selected_sound()`, `get_selected_channel()` | Accès aux ports. |
| `set_sound_loop(b)`, `set_sound_loop_start(n)`, `set_sound_loop_end(n)` | Réglages de boucle du son sélectionné. |
| `set_channel_volume(v)`, `set_channel_speed(s)`, `set_channel_position(n)`, `set_channel_loop(b)` | Canal sélectionné ; les deux derniers doivent suivre `play_channel`. |
| `assign_channel_sound(ch, snd)` | Sélectionne le canal et assigne ; ignoré si le canal n'est pas arrêté. |
| `get_channel_speed(ch)`, `get_channel_position(ch)`, `get_channel_state(ch)` | Sélectionnent et lisent. |
| `set_global_volume(v)`, `get_global_volume()` | De 0 à 2. |
| `play_channel(ch)`, `pause_channel(ch)`, `stop_channel(ch)` | Sélectionnent et commandent. |
| `pause_all_channels()`, `stop_all_channels()`, `resume_all_channels()` | Commandes pour tous les canaux. |
| `play_sound_in_channel(snd, ch)` | Sélectionne, assigne, joue. |
| `play_sound(snd)` | Trouve le premier canal *arrêté* parmi 0-15 (jusqu'à 16 lectures de port), y joue le son, renvoie le canal ou `-1`. Contrairement à `sfx.play`, il peut attribuer le canal 0. |

### `time.lua` (d'après `time.h`)

| Nom | Signification |
|---|---|
| `frames_per_second` = 60, `frame_time` = 1/60 | Constantes. |
| `get_cycle_counter()`, `get_frame_counter()`, `get_date()`, `get_time()` | Les ports bruts. |
| `end_frame()` | `system.wait()`. |
| `translate_date(date)` | Date compactée vers une table `{year, month, day}`. Années bissextiles : divisibles par 4 et pas par 100 (pas d'exception pour 400, contrairement à `system.date()`). |
| `translate_time(time)` | Secondes depuis minuit vers `{hours, minutes, seconds}`. |
| `sleep(frames)` | Attente active de ce nombre de trames avec `system.wait()`. |

### `memcard.lua` (d'après `memcard.h`)

Les tables y sont **indexées à partir de 0** par convention, pour refléter
l'arithmétique de pointeurs du C. Les tailles sont en mots.

| Nom | Signification |
|---|---|
| `card_is_connected()` | `ioports.mem.connected`. |
| `card_read_data(dest, offset, size)`, `card_write_data(src, offset, size)` | Copient des mots entre une table et les positions de la carte `offset...`. |
| `SIGNATURE_WORDS` = 20 | |
| `card_read_signature(sig)`, `card_write_signature(sig)`, `card_signature_matches(sig)`, `card_is_empty()` | Un bloc de 20 mots « cette carte est à moi », **déplacé aux positions 0..19** de la zone de données pour ne pas entrer en collision avec `memcard.title()`. Non compatible octet pour octet avec la signature d'une compilation C. Gardez vos propres données à la position 20 ou au-delà. |

### `string.lua` (d'après `string.h`, aides pour les caractères)

Fondé sur les codes de caractères (prend un entier comme `string.byte(s, i)`, et non
une chaîne d'un caractère). Pas de ports, pas d'appels à l'environnement d'exécution.

| Nom | Signification |
|---|---|
| `isdigit isxdigit isalpha isascii isalphanum islower isupper isspace` | Prédicats ; `islower`/`isupper` incluent les lettres de Windows-1252. |
| `tolower(c)`, `toupper(c)` | De code à code. |
| `strlen(s)`, `strcmp(a, b)`, `strncmp(a, b, n)` | De vraies implémentations au-dessus de `string.len` / `string.byte`. |
| `itoa(value, buffer, base)` | Renvoie le texte (bases 2 à 16) ; accepte aussi `itoa(value, base)`. Exact pour chaque int32 qu'on peut exprimer. |
| `ftoa(value, buffer)` | Renvoie un texte avec jusqu'à 5 chiffres après la virgule, sans zéros finaux. |
| `strcpy strncpy strcat strncat` | **Bouchons** : affichent « NOT IMPLEMENTED » dans le coin supérieur gauche. Utilisez `=` et `..`. |

### `math.lua` (d'après `math.h`)

Des noms nus à la manière du C, simples relais vers `math.*` : `pi`, `INT_MIN`,
`INT_MAX`, `fmod min max abs fmin fmax fabs floor ceil sin cos tan asin
acos atan2 sqrt pow exp log`. Il n'y a pas de `round` : `floor(x + 0.5)` n'est
délibérément pas proposé, parce qu'il diffère du `ROUND` matériel pour les nombres
négatifs. Définir des globales `min`, `max`, `abs`, etc. peut masquer des choses que
vous avez écrites vous-même.

### `misc.lua` (d'après `misc.h`)

| Nom | Signification |
|---|---|
| `rand()`, `srand(seed)` | `ioports.rng.value` / `.seed` bruts : des valeurs de 32 bits sans borne, contrairement à `math.random`. |
| `memset memcpy memcmp malloc calloc realloc free` | **Bouchons** qui affichent « NOT IMPLEMENTED » ; il n'y a pas de pointeurs bruts. |

(`misc.lua` affirme aussi qu'un `exit()` nu se compile en `HLT` en mode natif ;
ce n'est pas le cas : voir [Sources et documentation](#sources-et-documentation).
Utilisez `system.halt()`.)

## Indications au compilateur

Les lignes `--#` sont des commentaires Lua ordinaires que le compilateur lit comme
des réglages de la cartouche. Placez-les en haut du fichier (et `--#api` / `--#p8`
*avant* toute syntaxe propre à PICO-8, puisque l'analyseur lexical doit le savoir).
Une option de ligne de commande du même nom a la priorité sur l'indication, et une
indication sur les valeurs par défaut de `inc/config.h`. La chaîne de compilation, le
XML et les scripts générés sont décrits au [chapitre 4](../04-build-pipeline.fr.md). Un
`--#texture`, `--#sound`, `--#tilemap` ou `--#include` que le compilateur ne peut pas
lire (un chemin nu ou entre apostrophes, un guillemet non fermé) est une erreur ; un
`--#title` ou un `--#rate` mal formé et un nom d'indication inconnu sont des
avertissements, et l'indication est ignorée.

| Indication | Argument | S'applique à | Option CLI | Remarques |
|---|---|---|---|---|
| `--#title` | `"text"` | toutes | `--title` | Guillemets obligatoires. |
| `--#titleopt` | `"text"` | toutes | `--titleopt` | Titre de la cartouche jumelle optimisée ; par défaut, le titre suivi de ` [optimized]`. |
| `--#no-diff-opt-title` | aucun | toutes | `--no-diff-opt-title` | La cartouche optimisée garde le même titre. |
| `--#version` | `"1.2"` | toutes | aucune | Version de la cartouche dans le XML. |
| `--#texture` | `NAME "path.png"` | native | aucune | Ajoute une texture ; `NAME` devient une globale contenant son indice (0, 1, ... dans l'ordre du source). Guillemets obligatoires. Les autres formats d'image sont convertis par [MEDIAtoVIRCON](../04-build-pipeline.fr.md#autres-formats-de-médias--mediatovircon). PICO-8 réserve la texture 0, TIC-80 les textures 0 à 16. |
| `--#sound` | `NAME "path.wav"` | native | aucune | Ajoute un son ; `NAME` contient son indice. Les WAV doivent être en 44100 Hz, 16 bits, stéréo pour `wav2vircon` ; les autres formats sonores sont convertis par MEDIAtoVIRCON. |
| `--#tilemap` | `NAME "path.csv"` ou `NAME "path.tmx" ["Layer"]`, ou `NAME "path.vmap" WIDTH [HEIGHT]` | native | aucune | Intègre une carte de tuiles. Chemin relatif au dossier du fichier source. Déclarer deux fois un nom est une erreur. |
| `--#include` | `"file.lua"` | toutes | aucune | Insertion textuelle avant l'analyse ; ordre de recherche ci-dessus. |
| `--#api` | `"pico8"`, `"tic80"` ou `"vircon32"` | toutes | `--api` | Mêmes valeurs que l'option (`native` et `v32` désignent aussi l'API native). |
| `--#p8` | `"cart.p8"` | PICO-8 | aucune | Prend les sprites, les drapeaux, la carte et le son d'un `.p8` ; implique `--#api "pico8"`. |
| `--#rate` | `11025`, `22050`, `44100` | PICO-8, TIC-80 | `--rate` | Fréquence d'échantillonnage du son synthétisé. `--#p8rate` est l'ancien nom. |
| `--#bezel` | `off`, `on` ou `"art.png"` | PICO-8 | `--bezel`, `--no-bezel` | Panneaux latéraux. |
| `--#fast-circles` | aucun | PICO-8, TIC-80 | `--fast-circles` | |
| `--#gc` | `none`, `arena` ou `marksweep` | toutes | `--gc` | [Arènes](#arènes) ou le [ramasse-miettes](#ramasse-miettes). |
| `--#gc-check` | aucun | toutes | `--gc-check` | Demande `arena`. |
| `--#int`, `--#float` | aucun | native | `--int`, `--float` | [Mode entier](../16-advanced-features.fr.md#mode-entier---int) ; le mode flottant est le défaut. |
| `--#assembler` | `"v32as"` | toutes | `--assembler`, `--v32as` | L'assembleur qu'exécutent les scripts de compilation. |
| `--#allow-float-as-clearcolor` | aucun | native, TIC-80 | `--allow-float-as-clearcolor` | |
| `--#keyboard` | `0`-`3` | toutes | `--keyboard` | Port de manette du clavier ; 2 par défaut. |
| `--#mouse` | `0`-`3` | toutes | `--mouse` | Port de manette de la souris ; 3 par défaut. |
| `--#skip-fn` | `name1, name2` | surtout TIC-80 | `--skip-fn` | Compile ces fonctions avec un corps vide. |
| `--#hook-fn` | `fn=hook[, ...]` | toutes | `--hook-fn` | Insère `if hook(params) then return end` au début de `fn`. |
| `--#bdr-step` | `N` | TIC-80 | `--bdr-step` | Appelle `BDR` toutes les N rangées. |

Ligne de commande seulement (pas d'indication) : `-o`, `-b` (compilation d'un BIOS,
API native seulement), `-g`, `-v`, `-w`, `--titleopt`, `--xml-preserve-paths`,
`--build-scripts`, `--build-script-dir`, `-MD`, `-MF`,
`--no-build-scripts`, `--tic80-commit`, `--no-hints`, `--no-inline`,
`--no-direct-calls`, `--no-runtime-trim`, `--runtime-trim-stats`,
`--gc-stress`. Lancez le compilateur avec `--help` pour la liste complète.

## Ce qui n'est pas disponible

| Absent | Ce qui se passe | À la place |
|---|---|---|
| `printf` | Erreur de compilation qui nomme le remplacement. | `print(x, y, string.format(...))` |
| `pcall`, `error`, `assert`, `select`, `next`, `unpack`, `exit`, `load`, `dofile`, `require` | Erreur de compilation `Undeclared function`. | Renvoyer des codes d'erreur ; `table.unpack` ; `system.halt()` ; `--#include` |
| `string.match`, `string.gmatch`, autres `string.*`, `math.*` inconnus | Erreur de compilation (« Unknown string method » / « Unknown math function »). | Boucles avec `string.find` / `string.sub` |
| métaméthodes `__add`, `__eq`, `__lt`, `__concat`, `__unm` | Ignorées silencieusement. | Des méthodes nommées |
| `os.*`, `io.*`, `coroutine.*`, `debug.*`, `utf8.*`, `package.*` | Erreur de compilation qui nomme le remplacement (un programme qui définit sa propre globale de ce nom n'est pas concerné). | `system.*`, `print`, `memcard.*` ; restructurer en machines à états |
| Ramasse-miettes | Aucun par défaut ; `collectgarbage()` est alors une erreur de compilation. | Réutiliser les tables, les [arènes](#arènes), ou le [ramasse-miettes](#ramasse-miettes) de `--gc marksweep` |
| Entiers | Chaque nombre est un float32 ; les entiers au-delà de 2^24 sont inexacts. | Découper les grandes valeurs, ou compiler avec [`--int`](../16-advanced-features.fr.md#mode-entier---int) |

Le compilateur signale les lectures de `os`, `io`, `coroutine`, `debug`, `utf8` et
`package` (les trois derniers depuis `20261128-dev`), y compris un `if os then` nu,
sauf si le programme définit lui-même ce nom :

```text
[Semantic Error] on line 3: 'os.time' is not supported: v32lua has no 'os' library (there is no operating system on the console: for the clock use system.time() / system.date() or ioports.tim.*, for the frame count system.frames()). A program that defines its own 'os' table is not affected
```

```text
[Semantic Error] on line 3: 'debug.traceback' is not supported: v32lua has no 'debug' library (for tracebacks and breakpoints use the v32sim debugger, for arena escapes build with --gc-check, to show a value use print(x, y, value)). A program that defines its own 'debug' table is not affected
```

> [!WARNING]
> Les cas silencieux sont les dangereux. Tout autre appel pointé que le compilateur ne
> reconnaît pas (`foo.bar()`, un `sytem.wait()` mal orthographié) devient une simple
> recherche dans une table globale. Dans l'API *native*, le compilateur vérifie bien
> `system.*`, `string.*`, `math.*` et `ioports.*` et signale les noms inconnus, mais un
> préfixe erroné passe inaperçu.

**Sous `--#api "pico8"` ou `"tic80"`**, `ioports.*`, `system.*`, `arena.*`,
`kbd.*` et `mouse()` fonctionnent toujours, mais pas le reste de ce document :
`spr`, `btn`, `print`, `rect`, `rectfill`, `color`, `key` et consorts deviennent les
fonctions propres à cette console, `rgba` / `hex` / `color` (natifs) ne sont pas
déclarés, et les appels `music.*`, `sfx.*`, `tilemap.*` et `memcard.*` se compilent
sans erreur en recherches de table mortes (seul `memcard[...]` est rejeté). Ne
mélangez pas les API dans un même programme.

## Sources et documentation

Différences trouvées pendant la rédaction de cette référence. La source de vérité est
le compilateur ; voici les endroits où un document amont ou un commentaire de
l'arborescence dit autre chose.

* **`tonumber(s, base)` existe.** Un commentaire dans le source des intrinsèques dit
  qu'il n'y a pas d'argument de base ; le code qui le suit en implémente un.
* **`exit()` en mode natif.** `lib/misc.lua` dit qu'un `exit()` nu se compile en
  `HLT`. En mode natif, `exit` n'est pas déclaré (seule la couche TIC-80 l'a, avec une
  sémantique différente et différée).
* **`print` avec des arguments en trop** ignore ceux-ci sans les évaluer.

## Un programme qui en utilise la plus grande partie

[`examples/api-tour/api_tour.lua`](../examples/api-tour/api_tour.lua)
déclare une texture, deux sons et une carte de tuiles, construit trois régions,
dessine la carte, déplace et fait tourner un sprite avec la manette, joue un effet,
dessine un HUD translucide et sauvegarde sur la carte mémoire. Régénérez ses
ressources provisoires avec `python3 make_assets.py`, puis compilez (depuis n'importe
quel dossier : le chemin de la carte de tuiles est relatif au fichier source) :

```sh
cd examples/api-tour
v32lua -o obj/api_tour.asm api_tour.lua
```

<details>
<summary>Le listing complet</summary>

```lua
-- api_tour.lua : un petit programme qui touche à la plus grande partie de l'API native.
--#title "Native API tour"
--#version "1.0"
--#texture SHEET "assets/sheet.png"
--#sound BLIP "assets/blip.wav"
--#sound LOOP "assets/loop.wav"
--#tilemap LEVEL "assets/level.csv"

local x     = 320
local y     = 180
local angle = 0

-- Les régions ne sont pas créées par le compilateur : définissez chacune par des écritures sur les ports.
local function region(id, x0, y0, x1, y1)
    ioports.gpu.region = id
    ioports.gpu.minX = x0       -- règle aussi hotX/hotY à la même valeur
    ioports.gpu.minY = y0
    ioports.gpu.maxX = x1
    ioports.gpu.maxY = y1
end

function init()
    ioports.gpu.texture = SHEET
    region(0, 0, 0, 15, 15)     -- vaisseau
    region(1, 16, 0, 31, 15)    -- tuile de mur
    region(2, 32, 0, 47, 15)    -- tuile de sol
    music.play(LOOP, 0, true, 0.4)
end

function game_loop()
    ioports.gpu.clear(16, 16, 48)

    -- 20 x 12 cellules, espacées de 32 px ; chaque région de 16 x 16 est dessinée à
    -- sa taille d'origine, calée sur le coin supérieur gauche de sa cellule
    tilemap.render(LEVEL, 0, 0, 20, 12, 0, 0, 32, 32, 0)

    if btn(0) then x = x - 2 end            -- Gauche
    if btn(1) then x = x + 2 end            -- Droite
    if btn(2) then y = y - 2 end            -- Haut
    if btn(3) then y = y + 2 end            -- Bas
    if btn(9)  then angle = angle - 3 end   -- L
    if btn(10) then angle = angle + 3 end   -- R
    if btnp(5) then sfx.play(BLIP) end      -- A

    spr(0, x, y, 2, 2, angle)               -- zoomé + pivoté
    rectfill(8, 8, 8 + 100, 8 + 20, rgba(0, 0, 0, 160))
    print(12, 12, "x=" .. x .. " y=" .. y)

    if btnp(4) and ioports.mem.connected then   -- Start
        memcard.save(x, 0)
    end
end
```

</details>

---

← [16. Fonctionnalités avancées](../16-advanced-features.fr.md) · [Index](../README.fr.md) · [B. API PICO-8](pico8-api.fr.md) →
