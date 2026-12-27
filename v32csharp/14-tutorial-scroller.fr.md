[English](14-tutorial-scroller.md) | [Español](14-tutorial-scroller.es.md) | **Français**

# 14. Tutoriel : un scroller

Le troisième jeu est **Starfall**, un jeu de tir à défilement horizontal (*side-scroller*) : un monde de 4 000 pixels de large qui défile à sa propre vitesse, un vaisseau qui le survole et tire, des soucoupes qui zigzaguent dans le ciel, des chars qui roulent au sol et ripostent, des explosions, deux niveaux, de la musique et une pause. C'est le plus gros programme de la série, et celui qui s'appuie le plus sur le langage : une classe abstraite avec des sous-classes, une réserve générique, des structures pour les boîtes de collision et les animations, et des scènes derrière une interface. Il fait tout cela sans rien allouer une fois démarré.

C'est le même jeu que les scrollers en [assembleur](../v32as/13-tutorial-scroller.fr.md), en [C](../v32cc/12-tutorial-scroller.fr.md), en [C++](../v32cxx/15-tutorial-scroller.fr.md), en [Lua](../v32lua/12-tutorial-scroller.fr.md) et en [BASIC](../V32BASIC/12-tutorial-scroller.fr.md). Ses règles, ses nombres, ses vagues, ses graphismes et ses sons sont fixés dans [`starfall.md`](../starfall.fr.md), et la version C# les suit de si près qu'avec les mêmes boutons, elle dessine la même image que la version C++ sur chacune des trames comparées ([plus bas](#le-comparer-à-la-version-c)). Les sources se trouvent dans [examples/scroller/](examples/scroller/README.fr.md).

![STARFALL en jaune sur le fond étoilé, avec les commandes et PRESS START](images/ch14-title.png)

## Sommaire

- [Comment lire ce chapitre](#comment-lire-ce-chapitre)
- [La conception](#la-conception)
  - [Le monde et la caméra](#le-monde-et-la-caméra)
  - [float et troncature](#float-et-troncature)
  - [Tout créer une seule fois](#tout-créer-une-seule-fois)
- [Les ressources](#les-ressources)
- [Étape 1 : la caméra, le fond et le sol](#étape-1--la-caméra-le-fond-et-le-sol)
  - [La carte de tuiles](#la-carte-de-tuiles)
  - [La parallaxe](#la-parallaxe)
  - [Ne dessiner que ce qui est à l'écran](#ne-dessiner-que-ce-qui-est-à-lécran)
- [Étape 2 : le vaisseau et ses tirs](#étape-2--le-vaisseau-et-ses-tirs)
  - [Les acteurs](#les-acteurs)
  - [Une réserve générique](#une-réserve-générique)
  - [Un vaisseau qui suit la caméra](#un-vaisseau-qui-suit-la-caméra)
- [Étape 3 : les vagues, les ennemis et les règles](#étape-3--les-vagues-les-ennemis-et-les-règles)
  - [Les niveaux sous forme de données](#les-niveaux-sous-forme-de-données)
  - [Ennemis, drones et chars](#ennemis-drones-et-chars)
  - [Viser un tir](#viser-un-tir)
  - [Des boîtes qui se chevauchent](#des-boîtes-qui-se-chevauchent)
  - [Dégâts, vies et fin d'un niveau](#dégâts-vies-et-fin-dun-niveau)
  - [L'ordre d'une trame](#lordre-dune-trame)
- [Étape 4 : le jeu complet](#étape-4--le-jeu-complet)
  - [Plusieurs fichiers, un programme](#plusieurs-fichiers-un-programme)
  - [La musique et les effets](#la-musique-et-les-effets)
  - [Les scènes et la pause](#les-scènes-et-la-pause)
  - [Prouver que rien n'est alloué](#prouver-que-rien-nest-alloué)
- [Le comparer à la version C++](#le-comparer-à-la-version-c)
- [Ce que cela coûte](#ce-que-cela-coûte)
- [Le construire et le lancer](#le-construire-et-le-lancer)
- [Idées pour le prolonger](#idées-pour-le-prolonger)

## Comment lire ce chapitre

| Fichier | Ce que c'est |
|---|---|
| [`steps/step1.cs`](examples/scroller/steps/step1.cs) | étape 1 : la caméra, deux plans de parallaxe et le sol tiré de la carte de tuiles |
| [`steps/step2.cs`](examples/scroller/steps/step2.cs) | étape 2 : les acteurs, la réserve, le vaisseau et ses tirs |
| [`steps/step3.cs`](examples/scroller/steps/step3.cs) | étape 3 : vagues, drones, chars, tirs ennemis, explosions, dégâts, vies, score : le jeu sur un niveau, sans son ni écrans |
| [`scroller.cs`](examples/scroller/scroller.cs) et huit autres fichiers | le jeu terminé : musique et effets, l'écran titre, la pause, le niveau 2 et l'écran de fin |
| `assets/` | les deux textures et les cinq sons |
| [`make_assets.py`](examples/scroller/make_assets.py) | écrit les images, les sons et `Terrain.cs` |

Chaque étape est un programme complet en un seul fichier. Elles sont dans un dossier à part parce qu'un fichier `.cs` sans `Main` appartient à tous les programmes du dossier où il se trouve, et le jeu terminé se compose de plusieurs fichiers de ce genre. Construisez une étape depuis `steps/` :

```sh
cd examples/scroller/steps
v32csharp step2.cs -o obj/step2.vbin --rom-xml=obj/step2.xml && ./Make.sh
v32sim -r bin/step2.v32
```

## La conception

### Le monde et la caméra

Le monde est une carte de 100 x 9 tuiles de 40 x 40 pixels : 4 000 x 360. L'écran en montre 640. Lesquels, un seul nombre le dit, la **caméra** : l'abscisse, dans le monde, du bord gauche de l'écran.

```csharp
class Camera
{
    public float X;             // the world x of the screen's left edge
    public float Speed;         // world pixels per frame

    public void Update() => X += Speed;

    // Is something centered at worldX, "half" pixels to each side, on the screen?
    public bool Sees(float worldX, float half) => worldX + half > X && worldX - half < X + Video.ScreenWidth;
}
```

Tout ce qui est dans le jeu a une position dans le monde, celle de son centre, et se dessine à son abscisse dans le monde moins celle de la caméra. La caméra avance vers la droite à la vitesse du niveau, 1,5 pixel par trame au niveau 1 et 2 au niveau 2, et s'arrête à 3 360, où l'écran montre les 640 derniers pixels. Rien ne fait défiler l'écran lui-même : chaque trame est dessinée à partir de rien, et déplacer la caméra *est* le défilement.

### float et troncature

Les positions, les vitesses et la caméra sont des `float`, car les choses se déplacent par fractions de pixel : 1,5 pour la caméra, 1,2 pour un drone, 0,4 pour un char. Un numéro de pixel ou de tuile est un `int`, et la conversion `(int)x` supprime la fraction, comme dans tout C#. Sur Vircon32, un `double` est aussi un `float` ([chapitre 5](05-csharp-on-vircon32.fr.md)), mais les constantes s'écrivent quand même `1.2f`, pour que le source veuille dire la même chose à un programmeur .NET.

### Tout créer une seule fois

Une console n'a pas de trame à perdre pour un ramasse-miettes, et Starfall n'en demande pas. Tous les acteurs sont créés au démarrage du programme, dans des réserves fixes ; les trois scènes et le monde aussi. Recommencer un niveau, ou commencer le niveau 2, réinitialise les objets au lieu d'en créer de nouveaux. Le programme est construit avec le `--alloc=malloc` par défaut et n'appelle jamais `v32.Delete`, car il n'y a rien à supprimer ([chapitre 7](07-memory.fr.md)).

## Les ressources

`make_assets.py` dessine les images et écrit les sons, les mêmes octets que dans les autres versions de Starfall :

- `assets/sheet.png`, 256 x 256 : les trois tuiles de terrain, les trois images de la flamme du vaisseau, deux images d'un drone et deux d'un char, les deux tirs, cinq images d'une explosion et l'icône de vie.
- `assets/backdrop.png`, 640 x 500 : le ciel étoilé (640 x 360) au-dessus d'une bande de montagnes (640 x 140).
- `theme.wav`, `shoot.wav`, `boom.wav`, `hurt.wav`, `clear.wav`.

Il écrit aussi [`Terrain.cs`](examples/scroller/Terrain.cs), les deux cartes. Les images sont découpées en régions numérotées :

```csharp
static class Regions
{
    public const int Grass = 1, Dirt = 2, Rock = 3;
    public const int Ship = 4;          // 3 frames
    public const int Drone = 7;         // 2 frames
    public const int Tank = 9;          // 2 frames
    public const int Shot = 11, EnemyShot = 12;
    public const int Boom = 13;         // 5 frames
    public const int Life = 18;
    public const int Stars = 1, Mountains = 2;     // regions of the Backdrop texture
}
```

`Art.DefineRegions` donne à chaque numéro son rectangle et son point d'ancrage une fois pour toutes, au début ([chapitre 9](09-graphics.fr.md)). Les tuiles ont leur point d'ancrage au coin supérieur gauche ; tout le reste, au centre :

```csharp
private static void Define(int region, int x, int y, int width, int height, int hotX, int hotY)
{
    Video.SelectRegion(region);
    Video.DefineRegion(x, y, x + width - 1, y + height - 1, x + hotX, y + hotY);
}
```

## Étape 1 : la caméra, le fond et le sol

[step1.cs](examples/scroller/steps/step1.cs) déplace la caméra le long du niveau 1 et dessine le fond et le sol :

![Le ciel nocturne avec une grande lune violette, des montagnes basses, de l'herbe en bas et un plafond de roche grise](images/ch14-step1.png)

```csharp
static void Main()
{
    Art.DefineRegions();
    var level = new Level("SECTOR 1", 1.5f, Terrain.Level1);
    var camera = new Camera { Speed = level.Scroll };
    float end = level.Width - Video.ScreenWidth;
    while (true)
    {
        if (camera.X < end) camera.Update();
        else camera.X = end;

        Video.ClearScreen(Color.Black);
        Parallax.Backdrops(camera);
        level.DrawGround(camera);
        Time.EndFrame();
    }
}
```

`new Camera { Speed = level.Scroll }` est un initialiseur d'objet ordinaire. La boucle a la forme de tous les jeux de la console : mettre à jour, effacer, dessiner, `Time.EndFrame()`.

### La carte de tuiles

Une carte est du texte, une chaîne par rangée de tuiles, un caractère par tuile, pour qu'on puisse la lire et la modifier à l'œil. `.` est vide, `=` l'herbe (le dessus du sol), `#` la terre et `R` la roche, le plafond :

```csharp
public static readonly string[] Level1 =
{
    ".........................RRRRRRRRRRRRRRRRRRRRRRRRR.....RRRR.....RR.......RRRRRR.....................",
    "............................RR......................................................................",
    "....................................................................................................",
```

(Six autres rangées suivent. On peut utiliser à la place une carte dessinée dans Tiled, avec [`#tilemap`](09-graphics.fr.md).) Les chaînes suffisent au jeu : demander si un point du monde est solide, c'est trouver sa colonne et sa rangée et regarder un caractère.

```csharp
// Is the world point (x, y) inside a tile? Outside the map nothing is solid.
public bool Solid(float x, float y)
{
    int column = (int)x / Tile, row = (int)y / Tile;
    if (column < 0 || column >= Columns || row < 0 || row >= rows.Length) return false;
    return rows[row][column] != '.';
}
```

```csharp
// The y of the first grass tile of a column, from the top.
public float GroundTop(int column)
{
    if (column >= 0 && column < Columns)
        for (int row = 0; row < rows.Length; row++)
            if (rows[row][column] == '=') return row * Tile;
    return rows.Length * Tile;
}
```

`GroundTop` est l'ordonnée de l'herbe la plus haute d'une colonne. Les chars s'y poseront.

### La parallaxe

Le fond se compose de deux images aussi larges que l'écran : les étoiles, très loin, et les montagnes, plus près. Chacune glisse vers la gauche d'une fraction du mouvement de la caméra, et la différence de vitesse est ce qui fait paraître l'une plus lointaine que l'autre :

```csharp
// A picture 640 wide that repeats, sliding at a fraction of the camera's speed.
static class Parallax
{
    public static void Draw(int region, int top, float factor, Camera camera)
    {
        int offset = (int)(camera.X * factor) % Video.ScreenWidth;
        Video.SelectTexture(Backdrop);
        Video.SelectRegion(region);
        Video.DrawRegionAt(-offset, top);
        if (offset > 0) Video.DrawRegionAt(Video.ScreenWidth - offset, top);
    }

    public static void Backdrops(Camera camera)
    {
        Draw(Regions.Stars, 0, 0.1f, camera);
        Draw(Regions.Mountains, 220, 0.35f, camera);
    }
}
```

Chaque image se répète tous les 640 pixels. Décalée de `offset` vers la gauche, elle laisse un trou de `offset` pixels à droite, qu'une seconde copie comble. Deux dessins par plan, où que soit la caméra.

### Ne dessiner que ce qui est à l'écran

La carte compte 900 tuiles ; l'écran en montre 16 colonnes, 17 quand la caméra est entre deux colonnes. `DrawGround` dessine ces colonnes et saute les tuiles vides :

```csharp
// Only the columns on the screen, and only the tiles that are not empty.
public void DrawGround(Camera camera)
{
    int cameraX = (int)camera.X;
    int first = cameraX / Tile;
    int last = first + Video.ScreenWidth / Tile;
    if (last >= Columns) last = Columns - 1;
    Video.SelectTexture(Sheet);
    for (int row = 0; row < rows.Length; row++)
    {
        string line = rows[row];
        for (int column = first; column <= last; column++)
        {
            char tile = line[column];
            if (tile == '.') continue;
            Video.SelectRegion(tile switch { '=' => Regions.Grass, '#' => Regions.Dirt, _ => Regions.Rock });
            Video.DrawRegionAt(column * Tile - cameraX, row * Tile);
        }
    }
}
```

La caméra est convertie en nombre entier une seule fois, si bien que chaque tuile tombe sur un pixel entier et que les tuiles ne tremblent pas les unes contre les autres. L'expression switch choisit la région d'après le caractère.

## Étape 2 : le vaisseau et ses tirs

[step2.cs](examples/scroller/steps/step2.cs) ajoute le vaisseau, piloté à la croix directionnelle, et ses tirs, émis tant que A est maintenu.

![Le vaisseau près du plafond de roche, avec des tirs devant lui](images/ch14-step2.png)

### Les acteurs

Tout ce qui bouge a une position, une boîte de collision, une image et une mise à jour qui lui est propre. C'est une classe abstraite :

```csharp
abstract class Actor
{
    public bool Alive;
    public float X, Y;                  // the center, in world pixels
    protected float halfWidth = 8, halfHeight = 8;

    public Box Box => new Box(X, Y, halfWidth, halfHeight);

    protected abstract int Region { get; }
    protected virtual int Tint => Color.White;

    public virtual void Spawn(float x, float y)
    {
        X = x;
        Y = y;
        Alive = true;
    }

    // The state the actor had when the program started: a level begins with every slot like this.
    public virtual void Reset() => Alive = false;

    public abstract void Update(World world);

    public virtual void Hit(int damage, World world) => Alive = false;

    public void Draw(Camera camera)
    {
        if (!camera.Sees(X, halfWidth + 4)) return;
        Video.SelectTexture(Sheet);
        Video.SelectRegion(Region);
        if (Tint != Color.White) Video.SetMultiplyColor(Tint);
        Video.DrawRegionAt((int)(X - camera.X), (int)Y);
        if (Tint != Color.White) Video.SetMultiplyColor(Color.White);
    }
}
```

`Region` est abstraite : chaque sorte dit quelle image elle montre en ce moment. `Tint` est virtuelle, pour l'éclair rouge d'un ennemi touché. `Draw` est la même pour tous, et saute ce qui est hors de l'écran : aucune commande de dessin n'est dépensée pour un drone encore à 200 pixels.

Le tir du joueur est le plus petit des acteurs :

```csharp
// The player's bullet.
class Shot : Actor
{
    public Shot()
    {
        halfWidth = 6;
        halfHeight = 2;
    }

    protected override int Region => Regions.Shot;

    public override void Update(World world)
    {
        X += 7 + world.Camera.Speed;            // faster than the camera, so it leaves the screen
        if (X > world.Camera.X + Video.ScreenWidth + 20 || world.Level.Solid(X, Y)) Alive = false;
    }
}
```

### Une réserve générique

Un tir apparaît, vole une seconde et disparaît. Il peut y en avoir vingt à la fois, ou aucun. Le jeu les garde dans une **réserve** : un tableau assez grand pour le maximum possible, rempli d'objets au démarrage du jeu, chacun avec un indicateur `Alive`. Tirer donne vie à un objet libre ; un tir qui quitte l'écran ne fait que baisser son indicateur.

```csharp
// A fixed set of actors of one kind, all made when the game starts.
class Pool<T> where T : Actor, new()
{
    private readonly T[] items;

    public Pool(int size)
    {
        items = new T[size];
        for (int i = 0; i < size; i++) items[i] = new T();
    }

    public int Size => items.Length;
    public T this[int i] => items[i];

    // Brings the first free slot to life. A full pool gives null, and the caller does without.
    public T Spawn(float x, float y)
    {
        foreach (T item in items)
        {
            if (item.Alive) continue;
            item.Spawn(x, y);
            return item;
        }
        return null;
    }

    public void Update(World world)
    {
        foreach (T item in items)
            if (item.Alive) item.Update(world);
    }

    public void Draw(Camera camera)
    {
        foreach (T item in items)
            if (item.Alive) item.Draw(camera);
    }

    public void Reset()
    {
        foreach (T item in items) item.Reset();
    }
}
```

La contrainte `where T : Actor, new()` fait deux choses, comme en .NET : la réserve peut appeler `new T()`, et elle peut utiliser tout ce qu'a `Actor` (`Alive`, `Spawn`, `Update`). Le jeu a cinq réserves, `Pool<Shot>` de 24, `Pool<Drone>` de 12, `Pool<Tank>` de 6, `Pool<EnemyShot>` de 12 et `Pool<Explosion>` de 12. v32csharp écrit une copie de la classe pour chaque `T`, comme le C++ le fait avec les patrons.

Une réserve pleine a un sens simple et visible : le 25e tir ne part pas. Une `List<T>` avec `Add` et `RemoveAt` conviendrait aussi, mais chaque nouveau tir serait un objet à créer et, plus tard, à libérer ([chapitre 6](06-classes-and-collections.fr.md)).

### Un vaisseau qui suit la caméra

Le vaisseau a une position dans le monde comme tout le reste, mais le joueur la voit comme une position à l'écran. À chaque trame, il avance donc avec la caméra, puis selon la croix directionnelle, et il est ensuite maintenu dans l'écran :

```csharp
public override void Update(World world)
{
    Camera camera = world.Camera;
    int dx = Axis(Button.Left, Button.Right);
    int dy = Axis(Button.Up, Button.Down);
    X += camera.Speed + dx * 3;             // the ship rides the camera and moves on top of it
    Y += dy * 3;
    X = Math.Clamp(X, camera.X + 24, camera.X + Video.ScreenWidth - 24);
    Y = Math.Clamp(Y, 20f, 340f);

    flame.Update();

    if (cooldown > 0) cooldown--;
    if (Gamepad.IsHeld(Button.A) && cooldown == 0)
    {
        world.Fire(X + 24, Y);
        cooldown = 7;
        Sfx.Shoot();
    }
    if (protection > 0) protection--;
}
```

```csharp
private static int Axis(Button negative, Button positive) =>
    (Gamepad.IsHeld(positive) ? 1 : 0) - (Gamepad.IsHeld(negative) ? 1 : 0);
```

`IsHeld` est vrai tant qu'un bouton est enfoncé ; `Axis` transforme deux boutons en -1, 0 ou 1. Un tir part toutes les 7 trames tant que A est maintenu : le délai est un compteur, comme toutes les temporisations du jeu.

La flamme du vaisseau, ce sont trois images de quatre trames chacune. Une petite structure retient laquelle est montrée :

```csharp
// Which picture of a looping animation is showing. A struct: each owner holds its own copy.
struct Animation
{
    private readonly int first, count, ticks;
    private int time;

    public Animation(int first, int count, int ticks)
    {
        this.first = first;
        this.count = count;
        this.ticks = ticks;
        time = 0;
    }

    public void Restart() => time = 0;

    public void Update()
    {
        time++;
        if (time >= count * ticks) time = 0;
    }

    public int Region => first + time / ticks;
}
```

Une structure est une valeur : le champ `flame` du vaisseau *est* l'animation, et non une référence vers une animation, et `flame.Update()` la modifie sur place, comme en .NET. Chaque drone et chaque char porte la sienne de la même façon, sans qu'aucun objet soit créé pour elle.

## Étape 3 : les vagues, les ennemis et les règles

[step3.cs](examples/scroller/steps/step3.cs) est le jeu sur un niveau, sans son ni écrans : des vagues d'ennemis, des explosions, des dégâts, trois vies, un score et l'affichage tête haute. Un niveau perdu ou terminé recommence.

![Le vaisseau tirant au-dessus de deux chars au sol, avec des tirs ennemis en l'air et une explosion, le score 001400 et deux vies](images/ch14-step3.png)

### Les niveaux sous forme de données

Un niveau, c'est son nom, sa vitesse de défilement, sa carte et une liste de **vagues** : à quelle abscisse une vague apparaît, si ce sont des drones ou des chars, combien, à quelle hauteur et à quel écart.

```csharp
// "When the right edge of the screen (plus 60) reaches X, launch Count enemies, the first at X
// and each next one Gap pixels further right, at height Y." A tank ignores Y: it stands on the ground.
struct Wave
{
    public readonly int X, Count, Y, Gap;
    public readonly Kind Kind;

    public Wave(int x, Kind kind, int count, int y, int gap)
    {
        X = x;
        Kind = kind;
        Count = count;
        Y = y;
        Gap = gap;
    }
}
```

```csharp
new Wave(700, Kind.Drone, 4, 150, 50),
new Wave(1000, Kind.Drone, 3, 120, 60),
new Wave(1150, Kind.Tank, 1, 0, 0),
new Wave(1400, Kind.Drone, 5, 180, 45),
```

Ce sont les nombres de `starfall.md`, écrits une seule fois, dans un tableau par niveau (`Level.All` dans le jeu terminé). Rendre le jeu plus difficile, c'est modifier la table. La table est triée par abscisse : seule la vague suivante est à surveiller. Une vague est lancée quand le bord droit de l'écran arrive à 60 pixels d'elle, si bien que ses ennemis entrent en volant depuis l'extérieur :

```csharp
private void LaunchWaves()
{
    Wave[] waves = Level.Waves;
    while (nextWave < waves.Length && Camera.X + Video.ScreenWidth + 60 >= waves[nextWave].X)
        Launch(waves[nextWave++]);
}
```

```csharp
private void Launch(Wave wave)
{
    for (int i = 0; i < wave.Count; i++)
    {
        float x = wave.X + i * wave.Gap;
        Actor enemy;
        if (wave.Kind == Kind.Tank) enemy = tanks.Spawn(x, wave.Y);
        else enemy = drones.Spawn(x, wave.Y);
        if (enemy == null) break;               // no free slot: the rest of the wave is skipped
    }
}
```

### Ennemis, drones et chars

Les drones et les chars ont en commun des points de vie, un score et un éclair rouge. Cela va dans une seconde classe abstraite, entre eux et `Actor` :

```csharp
abstract class Enemy : Actor
{
    private const int HitTint = unchecked((int)0xFF6060FF);     // 0xAABBGGRR: reddish

    protected int health;
    protected int points;
    private int flash;                  // frames of "just hit" tint left

    protected override int Tint => flash > 0 ? HitTint : Color.White;

    public override void Spawn(float x, float y)
    {
        base.Spawn(x, y);
        flash = 0;
    }

    public override void Update(World world)
    {
        if (flash > 0) flash--;
    }

    public override void Hit(int damage, World world)
    {
        health -= damage;
        flash = 4;
        if (health > 0) return;
        Alive = false;
        world.Explode(X, Y);
        world.Score += points;
    }
}
```

Les méthodes `override` appellent `base.Update(world)` et `base.Spawn(x, y)` pour conserver ce que fait la classe du dessus. Un drone ajoute la sinusoïde :

```csharp
// A saucer that weaves in a sine wave toward the left.
class Drone : Enemy
{
    private Animation animation;
    private float baseY, phase;

    public Drone()
    {
        halfWidth = 13;
        halfHeight = 12;
        points = 100;
        Reset();
    }

    protected override int Region => animation.Region;

    public override void Reset()
    {
        base.Reset();
        animation = new Animation(Regions.Drone, 2, 12);
    }

    public override void Spawn(float x, float y)
    {
        base.Spawn(x, y);
        health = 2;
        baseY = y;
        phase = x * 0.02f;              // neighbors in a line are out of step
    }

    public override void Update(World world)
    {
        base.Update(world);
        phase += 0.07f;
        X += -1.2f;
        Y = baseY + 32 * Math.Sin(phase);
        animation.Update();
        if (X < world.Camera.X - 40) Alive = false;
    }
}
```

La phase part de l'abscisse du drone, si bien que les drones d'une vague, lancés à 50 pixels d'écart, sont décalés les uns par rapport aux autres et que la vague ressemble à un serpent plutôt qu'à une file au pas. Un char avance lentement vers la gauche, et à chaque trame il prend sa hauteur au sol qui est sous lui : il monte et descend avec la carte.

```csharp
public override void Update(World world)
{
    base.Update(world);
    X += -0.4f;
    Y = world.Level.GroundTop((int)X / Level.Tile) - halfHeight;       // follow the ground
    animation.Update();
    if (reload > 0) reload--;
    Ship ship = world.Ship;
    if (reload == 0 && ship.Alive && X - ship.X > 100 && world.Camera.Sees(X, 0))
    {
        world.EnemyFire(X, Y - 14, ship.X - X, ship.Y - Y);
        reload = 100;
    }
    if (X < world.Camera.X - 60) Alive = false;
}
```

`World world` est passé à `Update` au lieu d'être gardé dans chaque acteur : c'est ainsi qu'un char interroge le sol, la caméra et le vaisseau, et tire.

### Viser un tir

Un char tire quand il a rechargé, qu'il est à l'écran et que le vaisseau est à plus de 100 pixels devant lui. Le tir file droit vers l'endroit où était le vaisseau, à 2,5 pixels par trame quelle que soit la distance. La direction est la différence entre les deux positions ; en la divisant par sa longueur, on la ramène à 1 pixel de long, et en la multipliant par l'allure, on obtient la vitesse :

```csharp
public void Aim(float dx, float dy, float speed)
{
    float length = Math.Sqrt(dx * dx + dy * dy);
    vx = 0;
    vy = 0;
    if (length == 0) return;
    vx = dx / length * speed;
    vy = dy / length * speed;
}
```

`Math.Sqrt` et `Math.Sin` travaillent sur des `float` et utilisent les instructions de la console.

### Des boîtes qui se chevauchent

Toutes les collisions du jeu, sauf celles avec le sol, mettent en jeu deux boîtes placées par leurs centres : elles se chevauchent quand les centres sont plus proches que la somme des deux demi-tailles, en largeur et en hauteur.

```csharp
// A hit box: its center and half its size.
struct Box
{
    public float X, Y, HalfWidth, HalfHeight;

    public Box(float x, float y, float halfWidth, float halfHeight)
    {
        X = x;
        Y = y;
        HalfWidth = halfWidth;
        HalfHeight = halfHeight;
    }

    public bool Overlaps(Box other) =>
        Math.Abs(X - other.X) < HalfWidth + other.HalfWidth && Math.Abs(Y - other.Y) < HalfHeight + other.HalfHeight;
}
```

`Actor` a une propriété `Box => new Box(X, Y, halfWidth, halfHeight)`. Pour une structure, `new` n'alloue rien : la valeur est construite là où elle sert. Un tir est testé contre chaque drone vivant, puis contre chaque char, et le premier qu'il chevauche encaisse les dégâts :

```csharp
// Each bullet hits at most one enemy: the first it overlaps.
private void ShotsVersus<T>(Pool<T> enemies) where T : Enemy, new()
{
    for (int i = 0; i < shots.Size; i++)
    {
        Shot shot = shots[i];
        if (!shot.Alive) continue;
        for (int j = 0; j < enemies.Size; j++)
        {
            T enemy = enemies[j];
            if (!enemy.Alive || !shot.Box.Overlaps(enemy.Box)) continue;
            enemy.Hit(1, this);
            shot.Alive = false;
            break;
        }
    }
}
```

C'est une méthode générique : le même code sert à `Pool<Drone>` et à `Pool<Tank>`, et la contrainte `where T : Enemy` lui permet d'appeler `Hit`. `ShotsVersus(drones)` n'a pas besoin de `<Drone>` ; le type est déduit.

Le sol, c'est différent. Pour lui, le vaisseau n'est pas une boîte mais une fléchette, et cinq points de son contour sont testés :

```csharp
public bool Touches(Level level) =>
    level.Solid(X + 18, Y) || level.Solid(X - 18, Y - 8) || level.Solid(X - 18, Y + 8)
    || level.Solid(X, Y + 11) || level.Solid(X, Y - 11);
```

### Dégâts, vies et fin d'un niveau

Un drone encaisse deux coups et un char cinq ; `Enemy.Hit`, ci-dessus, les compte. Un vaisseau qui percute un ennemi lui inflige cinq points de dégâts, ce qui détruit l'une comme l'autre sorte, et y perd une vie. Un vaisseau touché explose et repart protégé pendant deux secondes, sauf si c'était sa dernière vie :

```csharp
private void HitShip()
{
    if (!Ship.Alive || Ship.Protected) return;
#if GODMODE
    return;                             // for testing: build with -DGODMODE
#endif
    Explode(Ship.X, Ship.Y);
    Sfx.Hurt();
    lives--;
    if (lives <= 0)
    {
        Ship.Alive = false;
        lost = true;
        cleared = false;
        timer = 150;
        return;
    }
    Ship.Spawn(Camera.X + 100, 180);
}
```

Tant qu'il est protégé, le vaisseau clignote : `World.Draw` le saute quand `Blinked` est vrai, quatre trames sur huit.

```csharp
public bool Protected => protection > 0;
public bool Blinked => (protection / 4) % 2 != 0;
```

Un niveau est **terminé** quand la caméra atteint le bout du monde, et **perdu** avec la dernière vie. Dans les deux cas, il continue quelques secondes, 3 après une réussite et 2,5 après un échec, le temps que les explosions s'achèvent, et alors seulement le jeu passe à la suite.

### L'ordre d'une trame

`starfall.md` dit dans quel ordre les choses se passent au cours d'une trame, car cet ordre départage les cas limites. Toutes les versions le suivent :

```csharp
public void Update()
{
    if ((cleared || lost) && timer > 0) timer--;
    Scroll();
    LaunchWaves();
    if (Ship.Alive) Ship.Update(this);
    tanks.Update(this);
    drones.Update(this);
    shots.Update(this);
    enemyShots.Update(this);
    explosions.Update(this);
    Collide();
}
```

et dessinent de l'arrière vers l'avant : le fond, le sol, les chars, les drones, les tirs, les tirs ennemis, les explosions, le vaisseau et l'affichage tête haute.

```csharp
public void Draw()
{
    Parallax.Backdrops(Camera);
    Level.DrawGround(Camera);
    tanks.Draw(Camera);
    drones.Draw(Camera);
    shots.Draw(Camera);
    enemyShots.Draw(Camera);
    explosions.Draw(Camera);
    if (Ship.Alive && !Ship.Blinked) Ship.Draw(Camera);
    DrawHud();
}
```

```csharp
private void DrawHud()
{
    Video.Print(10, 6, "SCORE");
    Video.Print(70, 6, $"{Score:D6}");
    Video.SelectTexture(Sheet);
    Video.SelectRegion(Regions.Life);
    for (int i = 0; i < lives; i++) Video.DrawRegionAt(300 + i * 26, 16);
    Video.Print(630 - Level.Name.Length * 10, 6, Level.Name);
#if SHOW_STATS
    Video.Print(10, 30, $"HEAP {v32.HeapUsed()}");
    Video.Print(10, 50, $"CYCLES {Time.CycleCounter()}");
#endif
}
```

`$"{Score:D6}"` met le score en forme sur six chiffres. Une chaîne passée directement à `Video.Print` vit dans un espace temporaire : en créer une à chaque trame ne fait rien fuir.

## Étape 4 : le jeu complet

Le jeu terminé ajoute le son, les écrans de titre et de fin, la pause et le second niveau.

![Le niveau 1 en cours : des drones, dont deux rouges après un coup, un char au sol et les tirs du vaisseau](images/ch14-play.png)

### Plusieurs fichiers, un programme

| Fichier | Ce qu'il contient |
|---|---|
| [`scroller.cs`](examples/scroller/scroller.cs) | les lignes de cartouche et `Main` |
| [`Art.cs`](examples/scroller/Art.cs) | les régions, le texte, la structure `Animation`, les sons |
| [`Level.cs`](examples/scroller/Level.cs) | `Wave`, `Camera`, `Parallax`, `Level` et ses deux tables |
| [`Terrain.cs`](examples/scroller/Terrain.cs) | les deux cartes (généré) |
| [`Actors.cs`](examples/scroller/Actors.cs) | `Box`, `Actor`, `Pool<T>`, les tirs et les explosions |
| [`Ship.cs`](examples/scroller/Ship.cs) | le joueur |
| [`Enemies.cs`](examples/scroller/Enemies.cs) | `Enemy`, `Drone`, `Tank` |
| [`World.cs`](examples/scroller/World.cs) | un niveau en cours |
| [`Scenes.cs`](examples/scroller/Scenes.cs) | `IScene`, la boucle du jeu, les trois écrans |

Les neuf vont sur la ligne de commande. Le premier donne son nom à la cartouche, et c'est lui qui porte les lignes `#title`, `#texture` et `#sound` ; les numéros qu'elles déclarent (`Sheet`, `Theme`) sont utilisables dans tous les fichiers.

```sh
v32csharp scroller.cs Art.cs Level.cs Terrain.cs Actors.cs Ship.cs Enemies.cs World.cs Scenes.cs \
      -o obj/scroller.vbin --rom-xml=obj/scroller.xml && ./Make.sh
```

```csharp
static class Program
{
    static void Main()
    {
        Art.DefineRegions();
        var game = new Game();
        game.Run();
    }
}
```

### La musique et les effets

La musique boucle sur le canal 0, qui lui est réservé. Un effet est joué sur le canal libre, et son volume est réglé ensuite sur ce canal ; `PlaySound` renvoie le canal qu'il a pris, ou -1 quand tous sont occupés.

```csharp
// The sounds. The music keeps channel 0 to itself; an effect takes whichever channel is free.
static class Sfx
{
    private const int MusicChannel = 0;

    public static void Shoot() => Play(ShootFx, 0.35f);
    public static void Boom() => Play(BoomFx, 0.6f);
    public static void Hurt() => Play(HurtFx, 0.8f);
    public static void Clear() => Play(ClearFx, 0.7f);

    private static void Play(int sound, float volume)
    {
        int channel = Audio.PlaySound(sound);
        if (channel < 0) return;                    // all channels busy: the effect is dropped
        Audio.SelectChannel(channel);
        Audio.SetChannelVolume(volume);
    }

    public static void StartMusic()
    {
        Audio.StopChannel(MusicChannel);            // from the beginning, every time
        Audio.SelectSound(Theme);
        Audio.SetSoundLoop(true);
        Audio.PlaySoundInChannel(Theme, MusicChannel);
        Audio.SelectChannel(MusicChannel);
        Audio.SetChannelVolume(0.7f);
    }

    public static void PauseMusic() => Audio.PauseChannel(MusicChannel);
    public static void ResumeMusic() => Audio.ResumeChannel(MusicChannel);
    public static void StopMusic() => Audio.StopChannel(MusicChannel);
}
```

`Audio.StopChannel` avant de jouer fait repartir la musique de sa première note à chaque niveau. `PauseChannel` conserve sa position, qu'un arrêt perdrait ([chapitre 11](11-sound.fr.md)).

### Les scènes et la pause

Le titre, le niveau et l'écran de fin sont des classes derrière une même interface ([chapitre 8](08-game-loop-and-scenes.fr.md)). `Update` renvoie la scène qui prend le relais, ou `null` pour rester :

```csharp
interface IScene
{
    void Enter();                   // it has just become the current scene
    IScene Update();                // one step; returns the scene that takes over, or null to stay
    void Draw();
    void Leave();
}
```

```csharp
public void Run()
{
    IScene current = Title;
    current.Enter();
    IScene next = null;
    while (true)
    {
        if (next != null)
        {
            current.Leave();
            current = next;
            current.Enter();
        }
        next = current.Update();
        Video.ClearScreen(Color.Black);
        current.Draw();
        Time.EndFrame();
        Frame++;
    }
}
```

Le changement a lieu au début de la trame suivante, après que l'ancienne scène s'est dessinée une dernière fois. Les trois scènes existent dès le début ; `Prepare` remet à l'une ce dont elle a besoin, et `Enter` fait le reste. Quand le niveau 1 est terminé, la scène de jeu prépare le niveau 2 et se renvoie elle-même : on en sort et on y rentre.

La pause se trouve dans le `Update` de la scène de jeu :

```csharp
public IScene Update()
{
    if (Gamepad.IsPressed(Button.Start))
    {
        paused = !paused;
        if (paused) Sfx.PauseMusic();
        else Sfx.ResumeMusic();
    }
    if (paused) return null;
    world.Update();
    if (world.Cleared && world.Number + 1 < Level.All.Length)
    {
        Prepare(world.Number + 1, world.Score, world.Lives);
        return this;                        // leave and enter again, with the next level
    }
    if (world.Cleared || world.Lost)
    {
        game.End.Prepare(world.Cleared, world.Score);
        return game.End;
    }
    return null;
}
```

Une trame en pause dessine le monde exactement comme la précédente : rien ne bouge. `IsPressed` n'est vrai que sur la trame où START s'enfonce : le maintenir ne fait pas clignoter la pause.

`Enter` appelle `world.Start`, qui remet chaque objet dans l'état où il était au démarrage du programme :

```csharp
public void Start(int levelNumber, int score, int startLives)
{
    number = levelNumber;
    Level = Level.All[levelNumber];
    Score = score;
    lives = startLives;
    nextWave = 0;
    cleared = false;
    lost = false;
    timer = 0;
    Camera.X = 0;
    Camera.Speed = Level.Scroll;
    shots.Reset();
    tanks.Reset();
    drones.Reset();
    enemyShots.Reset();
    explosions.Reset();
    Ship.Reset();
    Ship.Spawn(Camera.X + 100, 180);
}
```

`Reset` fait plus que baisser `Alive` : il relance aussi l'animation de chaque emplacement. Un emplacement de drone qui aurait gardé son temps d'animation montrerait au niveau 2 l'autre image de ses feux, là où la version C++, qui crée un monde neuf, les reprend du début.

![SECTOR 2 : un sol plus bas et accidenté, une file de drones, un char clignotant en rouge](images/ch14-sector2.png)

### Prouver que rien n'est alloué

`v32.HeapUsed()` donne le nombre de mots utilisés. Quand le jeu est construit avec `-DSHOW_STATS`, l'affichage tête haute le montre, avec les cycles dépensés jusque-là dans la trame :

```sh
v32csharp scroller.cs Art.cs Level.cs Terrain.cs Actors.cs Ship.cs Enemies.cs World.cs Scenes.cs \
      -DSHOW_STATS -DGODMODE -o obj/scroller.vbin --rom-xml=obj/scroller.xml && ./Make.sh
```

![L'affichage tête haute au secteur 2 avec HEAP 17386 et CYCLES 76119 sous le score](images/ch14-stats.png)

`HEAP 17386` est à l'écran au début du niveau 1, au niveau 2 et dans une nouvelle partie après l'écran de fin. (`-DGODMODE` rend le vaisseau intouchable, pour atteindre le bout d'un niveau pendant les essais.)

## Le comparer à la version C++

Starfall n'a pas de nombres aléatoires : deux versions qui reçoivent les mêmes boutons aux mêmes trames doivent dessiner les mêmes images. La cartouche C# et [celle en C++](../v32cxx/15-tutorial-scroller.fr.md) ont été exécutées sur v32sim avec la même entrée programmée, et leurs captures d'écran comparées :

```sh
v32sim -r -q --fast --max-frames=5700 \
    --input='START@30-31,A@60-9000,UP@200-230,DOWN@500-520,RIGHT@700-900,UP@1100-1140,START@4000-4001,A@4100-9000' \
    --screenshot-at=40-5400/10 --screenshot-file=cs-%d.png --audio=cs.wav bin/scroller.v32
```

Trois exécutions de ce genre avec des boutons différents, de 537 images chacune, ont donné des images identiques, pixel pour pixel, et un son identique. De même pour une exécution de 269 images des deux jeux construits avec `-DGODMODE`, qui traverse les deux niveaux, deux pauses, `YOU WIN`, le titre et une seconde partie.

Comparer des images est un test sévère. Il attrape une vague lancée une trame trop tard, un char un pixel trop bas, une addition faite dans un autre ordre et une animation qui n'a pas été relancée.

## Ce que cela coûte

Une trame compte 250 000 cycles ([chapitre 8](08-game-loop-and-scenes.fr.md)). Voici les trames de jeu d'une exécution `-DGODMODE` à travers les deux niveaux :

| Version | moyenne | pire trame |
|---|---|---|
| `v32csharp` | 42 097 (16,8 %) | 93 704 (37 %) |
| `v32csharp -O3` | 33 836 (13,5 %) | 80 897 (32 %) |
| `v32csharp -O3 --no-bounds-check` | 29 928 (12,0 %) | 74 448 (30 %) |
| la version C++ | 22 286 (8,9 %) | 39 437 (16 %) |

Le jeu tient 60 trames par seconde dans toutes les versions, avec plus de la moitié de chaque trame en réserve. Il coûte environ deux fois plus que la version C++ : C# vérifie les indices des tableaux et des chaînes, et ce programme construit une valeur `Box` à chaque test de collision. Le [chapitre 16](16-debugging-and-performance.fr.md) passe ce jeu au profileur et montre où partent les cycles.

## Le construire et le lancer

```sh
cd examples/scroller
python3 -I make_assets.py                                    # assets/ and Terrain.cs: already there
v32csharp scroller.cs Art.cs Level.cs Terrain.cs Actors.cs Ship.cs Enemies.cs World.cs Scenes.cs \
      -o obj/scroller.vbin --rom-xml=obj/scroller.xml && ./Make.sh
Vircon32 bin/scroller.v32
```

La croix directionnelle pilote, A tire, START met en pause. Quand v32opt est installé, `Make.sh` écrit aussi `bin/scrollerOpt.v32`.

## Idées pour le prolonger

- **Un troisième niveau.** Ajoutez une carte à `make_assets.py` et un troisième `Level` à `Level.All`. Les scènes comptent les niveaux avec `Level.All.Length` : rien d'autre ne change.
- **Des bonus.** Un `PowerUp : Actor` dans sa propre réserve ; en toucher un raccourcit un moment le délai entre les tirs.
- **Un boss.** Un `Enemy` avec beaucoup de points de vie et un `Update` écrit avec `yield`, une étape de sa séquence d'attaque à la fois ([chapitre 8](08-game-loop-and-scenes.fr.md)).
- **Un meilleur score.** Enregistrez-le sur la carte mémoire, comme au [chapitre 15](15-saves-and-errors.fr.md).

---

← [13. Tutoriel : Snake](13-tutorial-snake.fr.md) · [Index](README.fr.md) · [15. Sauvegardes et erreurs](15-saves-and-errors.fr.md) →
