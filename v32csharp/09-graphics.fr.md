[English](09-graphics.md) | [Español](09-graphics.es.md) | **Français**

# 9. Graphismes

La console dessine d'une seule façon : elle copie des rectangles des textures vers l'écran, mis à l'échelle, tournés et teintés en chemin. Il n'y a pas de `SpriteBatch` à ouvrir et fermer, ni d'objet sprite : vous sélectionnez une texture et une région, et vous dessinez. Ce chapitre couvre les régions et leurs points d'ancrage, les façons d'en dessiner une, les couleurs et le mélange, le texte, et les cartes de tuiles défilantes avec une caméra. Les exemples sont dans [examples/ch09-graphics/](examples/ch09-graphics/).

![Une pomme normale, grande et large ; un visage normal et en miroir ; des visages tournés autour de leur centre et de leur coin ; six morceaux de corps teintés et un visage translucide ; des carrés superposés en couleurs ajoutées et soustraites ; du texte blanc et jaune sur un rectangle translucide](images/ch09-graphics.png)

## Sommaire

- [L'écran](#lécran)
- [Textures et régions](#textures-et-régions)
- [Le point d'ancrage](#le-point-dancrage)
- [Dessiner une région](#dessiner-une-région)
- [Couleurs et teinte](#couleurs-et-teinte)
- [Mélange](#mélange)
- [Rectangles et texte](#rectangles-et-texte)
- [Un état qui persiste](#un-état-qui-persiste)
- [Cartes de tuiles](#cartes-de-tuiles)
- [Une caméra](#une-caméra)
- [Ce que coûtent les deux méthodes](#ce-que-coûtent-les-deux-méthodes)

## L'écran

640 x 360 pixels, (0, 0) en haut à gauche, x vers la droite et y **vers le bas**. `Video.ScreenWidth` et `Video.ScreenHeight` sont ces nombres. `Video.ClearScreen(color)` peint tout l'écran, en général la première chose du dessin, et tout ce qui suit est dessiné par-dessus dans l'ordre.

## Textures et régions

Une **texture** est un PNG de la cartouche, nommé par une ligne de cartouche :

```csharp
#texture Sheet "assets/snake.png"
```

`Sheet` est un `int`, le numéro de la texture : 0 pour le premier `#texture`, 1 pour le suivant. Une texture peut mesurer jusqu'à 1024 x 1024 pixels. Mettez beaucoup de petites images dans une seule texture, une planche, plutôt qu'une image par fichier.

Une **région** est un rectangle numéroté d'une texture. Chaque texture a les siennes, jusqu'à 4096, et c'est vous qui choisissez les numéros, donnez-leur donc des noms :

```csharp
// region numbers of Sheet: the program chooses them
const int Head = 0, Body = 1, Tail = 2, Apple = 3, Corner = 4;

static void DefineRegions()
{
    Video.SelectTexture(Sheet);
    // four 20x20 pictures, 4 pixels apart, hotspot in the middle of each
    Video.DefineRegionMatrix(Head, 0, 0, 19, 19, 10, 10, 4, 1, 4);
    // the head again, with its hotspot in its top left corner
    Video.SelectRegion(Corner);
    Video.DefineRegionTopLeft(0, 0, 19, 19);
}
```

Les coins sont le premier et le dernier pixel, **tous deux compris** : `0, 0, 19, 19` mesure 20 x 20. Tout cela agit sur ce qui est sélectionné : `SelectTexture`, puis `SelectRegion`, puis définir ou dessiner.

| Appel | Définit |
|---|---|
| `DefineRegion(minX, minY, maxX, maxY, hotspotX, hotspotY)` | la région sélectionnée, avec l'ancrage où vous voulez |
| `DefineRegionTopLeft(minX, minY, maxX, maxY)` | ancrage au coin supérieur gauche |
| `DefineRegionCenter(minX, minY, maxX, maxY)` | ancrage au centre |
| `DefineRegionMatrix(first, minX, minY, maxX, maxY, hotspotX, hotspotY, across, down, gap)` | une grille de régions égales, numérotées ligne par ligne à partir de `first` |

## Le point d'ancrage

Le point d'ancrage (*hotspot*) est le point de la région qui tombe sur la position où vous dessinez, et le point autour duquel elle tourne et change d'échelle. Il est donné **dans les coordonnées de la texture**, comme les coins, et non compté depuis le coin de la région : le centre de la région allant de (24, 0) à (43, 19) est (34, 10). `DefineRegionMatrix` prend l'ancrage de la première région et le déplace avec chaque rectangle.

| Usage | Point d'ancrage |
|---|---|
| une balle, un vaisseau, tout ce qui tourne ou se place par son centre | le centre |
| une tuile de carte, un chiffre, tout ce qui est sur une grille | en haut à gauche |
| un personnage debout sur le sol | le milieu de ses pieds |

## Dessiner une région

`Video.DrawRegionAt(x, y)` dessine la région sélectionnée telle quelle. Les autres appels ajoutent une échelle, un angle, ou les deux :

| Appel | Utilise |
|---|---|
| `DrawRegionAt(x, y)` | rien d'autre |
| `DrawRegionZoomedAt(x, y)` | l'échelle de `SetDrawingScale(scaleX, scaleY)` |
| `DrawRegionRotatedAt(x, y)` | l'angle de `SetDrawingAngle(radians)` |
| `DrawRegionRotozoomedAt(x, y)` | les deux |

Fixer une échelle ou un angle n'a aucun effet sur un appel qui ne s'en sert pas : après `SetDrawingScale(3, 3)`, `DrawRegionAt` dessine toujours à la taille 1. [graphics.cs](examples/ch09-graphics/graphics.cs) enveloppe le cas avec échelle dans une méthode :

```csharp
static void Zoomed(int region, int x, int y, float scaleX, float scaleY)
{
    Video.SelectRegion(region);
    Video.SetDrawingScale(scaleX, scaleY);
    Video.DrawRegionZoomedAt(x, y);
}
```

Une **échelle négative fait un miroir** : `-3, 3` donne une image trois fois plus grande et retournée de gauche à droite, un vaisseau qui regarde à gauche n'a donc pas besoin de sa propre image.

L'angle est en radians et une valeur positive tourne dans le sens des aiguilles d'une montre à l'écran. Une région tourne autour de son point d'ancrage, ce que l'exemple montre avec une même image définie deux fois :

```csharp
Video.SetDrawingAngle(angle);
Video.SelectRegion(Head);
Video.SetDrawingScale(3, 3);
Video.DrawRegionRotozoomedAt(80, 160);
Video.SelectRegion(Corner);
Video.DrawRegionRotozoomedAt(200, 160);
Video.FillRect(198, 158, 4, 4, Color.Yellow);       // the hotspot
Video.SelectRegion(Tail);
Video.DrawRegionRotatedAt(280, 160);
```

## Couleurs et teinte

Une couleur est un `int`. `Color.RGB(r, g, b)` en crée une opaque, `Color.RGBA(r, g, b, a)` une avec alpha (0 invisible, 255 opaque), `Color.GrayLevel(n)` un gris, et `Color` a des noms pour les plus courantes (`Color.White`, `Color.Yellow`, `Color.Orange`, ...). `Color` n'est pas un struct avec des propriétés `R`, `G`, `B` comme dans XNA.

`Video.SetMultiplyColor(color)` multiplie par cette couleur chaque pixel dessiné ensuite. Le blanc laisse l'image telle quelle, une couleur teinte une image blanche exactement de cette couleur, et un alpha inférieur à 255 la rend translucide :

```csharp
// the multiply color tints what is drawn after it
for (int i = 0; i < 6; i++)
{
    Video.SetMultiplyColor(Color.RGB(40 * i, 255 - 30 * i, 120 + 20 * i));
    Zoomed(Body, 350 + 34 * i, 160, 1.5f, 1.5f);
}
Video.SetMultiplyColor(Color.RGBA(255, 255, 255, 80));    // mostly see-through
Zoomed(Head, 580, 160, 3, 3);
Video.SetMultiplyColor(Color.White);
```

C'est pourquoi les planches de cette série sont surtout blanches : une image sert de deux raquettes, ou de serpent qui change de nuance de la tête à la queue. Une teinte ne peut qu'assombrir : sur la pomme rouge, toute teinte autre que le blanc donne une pomme plus sombre.

## Mélange

`Video.SetBlendingMode` choisit la façon dont un pixel dessiné se combine avec celui du dessous :

| Mode | Résultat | Usage |
|---|---|---|
| `Blending.Alpha` | le recouvre, selon l'alpha (le mode de départ) | tout ce qui est normal |
| `Blending.Add` | additionne les deux couleurs, plus clair | feu, lasers, lueurs |
| `Blending.Subtract` | soustrait de ce qui est là, plus sombre | ombres, effets de couleur |

```csharp
Video.SetBlendingMode(Blending.Add);
Video.FillRect(40, 240, 70, 70, Color.RGB(200, 0, 0));
Video.FillRect(75, 260, 70, 70, Color.RGB(0, 200, 0));
Video.FillRect(110, 240, 70, 70, Color.RGB(0, 0, 200));
Video.SetBlendingMode(Blending.Alpha);
```

## Rectangles et texte

`Video.FillRect(x, y, width, height, color)` remplit un rectangle. Il n'a besoin d'aucune texture à vous. Il sert aux murs, aux barres, aux plateaux et, avec une couleur translucide, à assombrir l'écran derrière un menu de pause.

`Video.Print(x, y, text)` écrit avec la police propre à la console, 10 x 20 pixels par caractère, à une position en pixels. Il n'a qu'une taille ; sa couleur est la couleur de multiplication :

```csharp
Video.FillRect(400, 240, 200, 90, Color.RGBA(255, 80, 80, 128));
Video.Print(420, 250, "Video.Print");
Video.SetMultiplyColor(Color.Yellow);
Video.Print(420, 280, "in yellow");
Video.SetMultiplyColor(Color.White);
```

Pour centrer une ligne, retranchez la moitié de sa largeur : `(Video.ScreenWidth - 10 * text.Length) / 2`. `Console.Write` est l'autre façon d'afficher du texte, sur un écran de 80 x 24 dessiné par-dessus l'image : bien pour les outils et le débogage. Un jeu dessine ses mots avec `Video.Print`, comme partie de l'image.

## Un état qui persiste

La texture et la région sélectionnées, la couleur de multiplication, l'échelle, l'angle et le mode de mélange sont des réglages du GPU, et chacun garde sa valeur jusqu'à ce que quelque chose la change, d'une trame à l'autre aussi. Deux habitudes évitent les surprises :

- Remettez ce que vous avez changé (`SetMultiplyColor(Color.White)`, `SetBlendingMode(Blending.Alpha)`).
- `Video.FillRect` et `Video.Print` ne demandent pas cette précaution : ils laissent telles quelles la texture, la région et la teinte sélectionnées.

## Cartes de tuiles

Un niveau est une grille de tuiles. Dessinez-le dans [Tiled](https://www.mapeditor.org) et nommez l'une de ses couches :

```csharp
#texture Tiles "assets/room.png"
#tilemap Level "assets/level.tmx"
```

`Level[y, x]` est la tuile de la ligne `y`, colonne `x`, toutes deux à partir de 0, la ligne du haut en premier. `Level_WIDTH` et `Level_HEIGHT` sont la taille en tuiles et `Level_TILE_WIDTH` et `Level_TILE_HEIGHT` la taille d'une tuile en pixels, toutes des constantes. Les tuiles se comptent à partir de 0 et un emplacement vide vaut aussi 0, laissez donc vide la première tuile de l'image du jeu de tuiles. La carte reste dans la ROM de la cartouche : elle est en lecture seule, et ce n'est pas un `int[,]`, on ne peut donc ni la passer à une méthode ni la parcourir avec `foreach`. `#tilemap Walls "assets/level.tmx" "walls"` lit la couche portant ce nom.

**Un `.vmap` dans `#tilemap`.** `#tilemap` accepte aussi un `.vmap`, avec la largeur de la carte en tuiles après le fichier et, au choix, sa hauteur (demande v32csharp et v32cc `20261229-dev` ou plus récents) : `#tilemap Level "obj/level.vmap" 60 24`. Le fichier ne contient que les numéros des tuiles : la largeur est donc obligatoire ; `Level_WIDTH` et `Level_HEIGHT` sont définies, mais pas les deux tailles d'une tuile. Donnez aussi la hauteur : elle est vérifiée, alors qu'une largeur fausse qui divise le nombre de tuiles passe inaperçue et déforme la carte. Si vous avez le `.tmx`, le nommer est plus simple. Un `tiled2vircon` publié (jusqu'à la v26.11.05) écrit un `.vmap` défectueux quand le Tile Layer Format de la carte est Base64 : mettez-le en CSV, ou convertissez avec MEDIAtoVIRCON.

Dans [tiles.cs](examples/ch09-graphics/tiles.cs), le numéro d'une tuile est aussi le numéro de sa région :

```csharp
Video.SelectTexture(Tiles);
Video.DefineRegionMatrix(0, 0, 0, 31, 31, 0, 0, 4, 1, 0);     // tile n is region n
```

Le programme dessine la carte de deux façons. La première est une boucle sur les cases que l'écran montre :

```csharp
static void DrawWithLoop(int cameraX, int cameraY)
{
    int lastColumn = Math.Min((cameraX + Video.ScreenWidth - 1) / Level_TILE_WIDTH, Level_WIDTH - 1);
    int lastRow = Math.Min((cameraY + Video.ScreenHeight - 1) / Level_TILE_HEIGHT, Level_HEIGHT - 1);
    for (int y = cameraY / Level_TILE_HEIGHT; y <= lastRow; y++)
        for (int x = cameraX / Level_TILE_WIDTH; x <= lastColumn; x++)
        {
            int tile = Level[y, x];
            if (tile == 0) continue;
            Video.SelectRegion(tile);
            Video.DrawRegionAt(x * Level_TILE_WIDTH - cameraX, y * Level_TILE_HEIGHT - cameraY);
        }
}
```

La seconde est `Video.DrawTiles(map, columns, cameraX, cameraY, tileWidth, tileHeight)`, qui fait tout le travail en un appel. Il reçoit un `int[]` avec un numéro de région par case, ligne après ligne, et un nombre négatif pour rien. Le programme copie donc la carte une fois, au début :

```csharp
// the map as DrawTiles wants it: a region number per cell, -1 for nothing
static readonly int[] Cells = new int[Level_WIDTH * Level_HEIGHT];

static void CopyLevel()
{
    for (int y = 0; y < Level_HEIGHT; y++)
        for (int x = 0; x < Level_WIDTH; x++)
            Cells[y * Level_WIDTH + x] = Level[y, x] != 0 ? Level[y, x] : -1;
}
```

puis dessine avec :

```csharp
Video.DrawTiles(Cells, Level_WIDTH, cameraX, cameraY, Level_TILE_WIDTH, Level_TILE_HEIGHT);
```

Le tableau est à vous, un bloc qui casse ou une porte qui s'ouvre est donc une affectation dans `Cells`. `DrawTiles` dessine chaque case par son coin supérieur gauche, définissez donc les régions des tuiles avec l'ancrage à cet endroit.

La carte de cet exemple, 60 x 24 tuiles, a été écrite par [make_assets.py](examples/ch09-graphics/make_assets.py) ; ouvrez [level.tmx](examples/ch09-graphics/assets/level.tmx) dans Tiled pour la modifier.

## Une caméra

Une caméra est le point du monde qui apparaît au coin supérieur gauche de l'écran. Tout ce qui est dans le monde est dessiné à sa position moins celle de la caméra. Pour suivre le joueur, placez-le au milieu et ne montrez pas ce qui dépasse les bords de la carte :

```csharp
// the camera: the player in the middle, without showing past the edges
int cameraX = Math.Clamp(playerX + 16 - Video.ScreenWidth / 2, 0, WorldWidth - Video.ScreenWidth);
int cameraY = Math.Clamp(playerY + 16 - Video.ScreenHeight / 2, 0, WorldHeight - Video.ScreenHeight);
```

Ce qui appartient à l'écran, comme la barre de score, se dessine sans retrancher la caméra, après le monde.

![Des murs et des corniches en briques avec quelques buissons et un petit joueur jaune ; une barre en haut indique A: DrawTiles, tiles: 2830 cycles, camera 721,381](images/ch09-tiles.png)

## Ce que coûtent les deux méthodes

L'exemple mesure son propre dessin avec `Time.CycleCounter()` et affiche le nombre ; A bascule entre les deux méthodes. À la position de départ, où l'écran couvre 21 x 12 cases :

| Méthode | Cartouche ordinaire | Optimisée |
|---|---|---|
| la boucle avec `DrawRegionAt` | 16 510 cycles | 14 760 cycles |
| `Video.DrawTiles` | 2596 cycles | 2564 cycles |

La boucle prend environ 7 % d'une trame, ce qu'un petit jeu peut se permettre. `DrawTiles` en prend environ 1 %. Le GPU fait le même travail dans les deux cas. Copier les 1440 cases et définir les régions n'a lieu qu'une fois, dans la première trame.

---

← [8. Boucle de jeu et scènes](08-game-loop-and-scenes.fr.md) · [Index](README.fr.md) · [10. Entrées](10-input.fr.md) →
