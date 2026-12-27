[English](14-tutorial-scroller.md) | **Español** | [Français](14-tutorial-scroller.fr.md)

# 14. Tutorial: un scroller

El tercer juego es **Starfall**, un shooter de desplazamiento lateral: un mundo de 4.000 píxeles de ancho que pasa a su propio ritmo, una nave que vuela sobre él y dispara, platillos que zigzaguean por el cielo, tanques que avanzan por el suelo y devuelven los disparos, explosiones, dos niveles, música y una pausa. Es el programa más grande de la serie, y el que más se apoya en el lenguaje: una clase abstracta con subclases, una reserva genérica, estructuras para las cajas de colisión y las animaciones, y escenas detrás de una interfaz. Hace todo eso sin reservar memoria una vez que ha arrancado.

Es el mismo juego que los scrollers en [ensamblador](../v32as/13-tutorial-scroller.es.md), [C](../v32cc/12-tutorial-scroller.es.md), [C++](../v32cxx/15-tutorial-scroller.es.md), [Lua](../v32lua/12-tutorial-scroller.es.md) y [BASIC](../V32BASIC/12-tutorial-scroller.es.md). Sus reglas, números, oleadas, gráficos y sonidos están acordados en [`starfall.md`](../starfall.es.md), y la versión en C# los sigue tan de cerca que, con los mismos botones, dibuja la misma imagen que la compilación en C++ en cada fotograma que se ha comparado ([más abajo](#compararlo-con-la-compilación-en-c)). Las fuentes están en [examples/scroller/](examples/scroller/README.es.md).

![STARFALL en amarillo sobre el fondo estrellado, con los controles y PRESS START](images/ch14-title.png)

## Contenido

- [Cómo leer este capítulo](#cómo-leer-este-capítulo)
- [El diseño](#el-diseño)
  - [El mundo y la cámara](#el-mundo-y-la-cámara)
  - [float y truncamiento](#float-y-truncamiento)
  - [Crearlo todo una sola vez](#crearlo-todo-una-sola-vez)
- [Los recursos](#los-recursos)
- [Paso 1: la cámara, el fondo y el suelo](#paso-1-la-cámara-el-fondo-y-el-suelo)
  - [El mapa de tiles](#el-mapa-de-tiles)
  - [Parallax](#parallax)
  - [Dibujar solo lo que está en pantalla](#dibujar-solo-lo-que-está-en-pantalla)
- [Paso 2: la nave y sus disparos](#paso-2-la-nave-y-sus-disparos)
  - [Actores](#actores)
  - [Una reserva genérica](#una-reserva-genérica)
  - [Una nave que viaja con la cámara](#una-nave-que-viaja-con-la-cámara)
- [Paso 3: oleadas, enemigos y reglas](#paso-3-oleadas-enemigos-y-reglas)
  - [Los niveles como datos](#los-niveles-como-datos)
  - [Enemigos, drones y tanques](#enemigos-drones-y-tanques)
  - [Apuntar un disparo](#apuntar-un-disparo)
  - [Cajas que se solapan](#cajas-que-se-solapan)
  - [Daño, vidas y el final de un nivel](#daño-vidas-y-el-final-de-un-nivel)
  - [El orden de un fotograma](#el-orden-de-un-fotograma)
- [Paso 4: el juego completo](#paso-4-el-juego-completo)
  - [Varios archivos, un programa](#varios-archivos-un-programa)
  - [Música y efectos](#música-y-efectos)
  - [Escenas y pausa](#escenas-y-pausa)
  - [Demostrar que no se reserva nada](#demostrar-que-no-se-reserva-nada)
- [Compararlo con la compilación en C++](#compararlo-con-la-compilación-en-c)
- [Lo que cuesta](#lo-que-cuesta)
- [Compílalo y ejecútalo](#compílalo-y-ejecútalo)
- [Ideas para ampliarlo](#ideas-para-ampliarlo)

## Cómo leer este capítulo

| Archivo | Qué es |
|---|---|
| [`steps/step1.cs`](examples/scroller/steps/step1.cs) | paso 1: la cámara, dos capas de parallax y el suelo a partir del mapa de tiles |
| [`steps/step2.cs`](examples/scroller/steps/step2.cs) | paso 2: los actores, la reserva, la nave y sus disparos |
| [`steps/step3.cs`](examples/scroller/steps/step3.cs) | paso 3: oleadas, drones, tanques, disparos enemigos, explosiones, daño, vidas, puntuación: el juego en un nivel, sin sonido ni pantallas |
| [`scroller.cs`](examples/scroller/scroller.cs) y ocho archivos más | el juego terminado: música y efectos, el título, la pausa, el nivel 2 y la pantalla final |
| `assets/` | las dos texturas y los cinco sonidos |
| [`make_assets.py`](examples/scroller/make_assets.py) | genera las imágenes, los sonidos y `Terrain.cs` |

Cada paso es un programa completo en un solo archivo. Están en una carpeta propia porque un archivo `.cs` sin `Main` pertenece a todos los programas de la carpeta en la que está, y el juego terminado son varios archivos así. Compila un paso desde dentro de `steps/`:

```sh
cd examples/scroller/steps
v32csharp step2.cs -o obj/step2.vbin --rom-xml=obj/step2.xml && ./Make.sh
v32sim -r bin/step2.v32
```

## El diseño

### El mundo y la cámara

El mundo es un mapa de 100 x 9 tiles de 40 x 40 píxeles: 4.000 x 360. La pantalla muestra 640 de ellos. Cuáles 640 lo dice un solo número, la **cámara**: la x del mundo del borde izquierdo de la pantalla.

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

Todo en el juego tiene una posición en el mundo, la de su centro, y se dibuja en su x del mundo menos la de la cámara. La cámara avanza hacia la derecha a la velocidad del nivel, 1,5 píxeles por fotograma en el nivel 1 y 2 en el nivel 2, y se detiene en 3.360, donde la pantalla muestra los últimos 640 píxeles. Nada desplaza la pantalla en sí: cada fotograma se dibuja desde cero, y mover la cámara *es* el desplazamiento.

### float y truncamiento

Las posiciones, las velocidades y la cámara son `float`, porque las cosas se mueven por fracciones de píxel: 1,5 la cámara, 1,2 un dron, 0,4 un tanque. Un número de píxel o de tile es un `int`, y la conversión `(int)x` descarta la fracción, como en cualquier C#. En Vircon32 un `double` también es un `float` ([capítulo 5](05-csharp-on-vircon32.es.md)), pero las constantes se siguen escribiendo `1.2f`, para que el código signifique lo mismo para un programador de .NET.

### Crearlo todo una sola vez

Una consola no tiene un fotograma de sobra para un recolector de basura, y Starfall no lo pide. Todos los actores se crean cuando arranca el programa, en reservas fijas; también las tres escenas y el mundo. Volver a empezar un nivel, o empezar el nivel 2, restablece los objetos en lugar de crear otros. El programa se compila con el `--alloc=malloc` por defecto y nunca llama a `v32.Delete`, porque no hay nada que borrar ([capítulo 7](07-memory.es.md)).

## Los recursos

`make_assets.py` dibuja las imágenes y escribe los sonidos, los mismos bytes que en las demás versiones de Starfall:

- `assets/sheet.png`, 256 x 256: los tres tiles del terreno, los tres fotogramas de la llama de la nave, dos fotogramas de un dron y dos de un tanque, los dos disparos, cinco fotogramas de una explosión y el icono de vida.
- `assets/backdrop.png`, 640 x 500: el cielo estrellado (640 x 360) encima de una franja de montañas (640 x 140).
- `theme.wav`, `shoot.wav`, `boom.wav`, `hurt.wav`, `clear.wav`.

También escribe [`Terrain.cs`](examples/scroller/Terrain.cs), los dos mapas. Las imágenes se recortan en regiones por número:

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

`Art.DefineRegions` da a cada número su rectángulo y su punto de anclaje una sola vez, al principio ([capítulo 9](09-graphics.es.md)). Los tiles tienen el punto de anclaje en la esquina superior izquierda; todo lo demás, en el centro:

```csharp
private static void Define(int region, int x, int y, int width, int height, int hotX, int hotY)
{
    Video.SelectRegion(region);
    Video.DefineRegion(x, y, x + width - 1, y + height - 1, x + hotX, y + hotY);
}
```

## Paso 1: la cámara, el fondo y el suelo

[step1.cs](examples/scroller/steps/step1.cs) mueve la cámara a lo largo del nivel 1 y dibuja el fondo y el suelo:

![El cielo nocturno con una gran luna morada, montañas bajas, hierba abajo y un techo de roca gris](images/ch14-step1.png)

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

`new Camera { Speed = level.Scroll }` es un inicializador de objeto corriente. El bucle tiene la forma de todos los juegos de la consola: actualizar, limpiar, dibujar, `Time.EndFrame()`.

### El mapa de tiles

Un mapa es texto, una cadena por fila de tiles, un carácter por tile, para poder leerlo y editarlo a simple vista. `.` es vacío, `=` hierba (la superficie del suelo), `#` tierra y `R` roca, el techo:

```csharp
public static readonly string[] Level1 =
{
    ".........................RRRRRRRRRRRRRRRRRRRRRRRRR.....RRRR.....RR.......RRRRRR.....................",
    "............................RR......................................................................",
    "....................................................................................................",
```

(Siguen seis filas más. En su lugar se puede usar un mapa dibujado en Tiled, con [`#tilemap`](09-graphics.es.md).) El juego no necesita más que las cadenas: preguntar si un punto del mundo es sólido es hallar su columna y su fila y mirar un carácter.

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

`GroundTop` es la y de la hierba más alta de una columna. Sobre ella se apoyarán los tanques.

### Parallax

El fondo son dos imágenes tan anchas como la pantalla: las estrellas, muy lejos, y las montañas, más cerca. Cada una se desliza hacia la izquierda una fracción del movimiento de la cámara, y la diferencia de velocidad es lo que hace que una parezca más lejana que la otra:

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

Cada imagen se repite cada 640 píxeles. Desplazada `offset` a la izquierda, deja un hueco de `offset` píxeles a la derecha, que una segunda copia rellena. Dos dibujos por capa, esté donde esté la cámara.

### Dibujar solo lo que está en pantalla

El mapa tiene 900 tiles; la pantalla muestra 16 columnas de ellos, 17 cuando la cámara está entre dos columnas. `DrawGround` dibuja esas columnas y se salta los tiles vacíos:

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

La cámara se convierte en número entero una sola vez, así que cada tile cae en un píxel entero y los tiles no vibran unos contra otros. La expresión switch elige la región según el carácter.

## Paso 2: la nave y sus disparos

[step2.cs](examples/scroller/steps/step2.cs) añade la nave, que se pilota con la cruceta, y sus disparos, que salen mientras se mantiene pulsado A.

![La nave cerca del techo de roca, con disparos por delante](images/ch14-step2.png)

### Actores

Todo lo que se mueve tiene una posición, una caja de colisión, una imagen y una actualización propia. Eso es una clase abstracta:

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

`Region` es abstracta: cada tipo dice qué imagen muestra ahora. `Tint` es virtual, para el destello rojo de un enemigo alcanzado. `Draw` es igual para todos, y se salta lo que está fuera de la pantalla, así que no se gasta ninguna orden de dibujo en un dron que aún está a 200 píxeles.

El disparo del jugador es el actor más pequeño:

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

### Una reserva genérica

Un disparo aparece, vuela un segundo y desaparece. Puede haber veinte a la vez, o ninguno. El juego los guarda en una **reserva**: un array lo bastante grande para el máximo que puede haber, lleno de objetos cuando arranca el juego, cada uno con un indicador `Alive`. Disparar da vida a uno libre; un disparo que sale de la pantalla solo baja su indicador.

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

La restricción `where T : Actor, new()` hace dos cosas, como en .NET: la reserva puede llamar a `new T()`, y puede usar todo lo que tiene `Actor` (`Alive`, `Spawn`, `Update`). El juego tiene cinco reservas, `Pool<Shot>` de 24, `Pool<Drone>` de 12, `Pool<Tank>` de 6, `Pool<EnemyShot>` de 12 y `Pool<Explosion>` de 12. v32csharp escribe una copia de la clase para cada `T`, como hace C++ con las plantillas.

Una reserva llena tiene un significado sencillo y visible: el disparo número 25 no sale. Una `List<T>` con `Add` y `RemoveAt` también serviría, pero cada disparo nuevo sería un objeto que crear y, más tarde, que liberar ([capítulo 6](06-classes-and-collections.es.md)).

### Una nave que viaja con la cámara

La nave tiene una posición en el mundo como todo lo demás, pero el jugador la piensa como una posición en la pantalla. Así que en cada fotograma se mueve con la cámara, después según la cruceta, y luego se la mantiene dentro de la pantalla:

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

`IsHeld` es verdadero mientras un botón está pulsado; `Axis` convierte dos botones en -1, 0 o 1. Sale un disparo cada 7 fotogramas mientras A está pulsado: la espera es un contador, como todos los temporizadores del juego.

La llama de la nave son tres imágenes de cuatro fotogramas cada una. Cuál se muestra lo lleva una pequeña estructura:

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

Una estructura es un valor: el campo `flame` de la nave *es* la animación, no una referencia a una, y `flame.Update()` la cambia en el sitio, como en .NET. Cada dron y cada tanque lleva la suya del mismo modo, sin crear ningún objeto para ella.

## Paso 3: oleadas, enemigos y reglas

[step3.cs](examples/scroller/steps/step3.cs) es el juego en un nivel, sin sonido ni pantallas: oleadas de enemigos, explosiones, daño, tres vidas, una puntuación y el marcador. Un nivel perdido o superado vuelve a empezar.

![La nave disparando sobre dos tanques en el suelo, con disparos enemigos en el aire y una explosión, la puntuación 001400 y dos vidas](images/ch14-step3.png)

### Los niveles como datos

Un nivel es su nombre, su velocidad de desplazamiento, su mapa y una lista de **oleadas**: en qué x aparece una oleada, si es de drones o de tanques, cuántos, a qué altura y a qué distancia unos de otros.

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

Son los números de `starfall.md`, escritos una sola vez, en un array por nivel (`Level.All` en el juego terminado). Hacer el juego más difícil es editar la tabla. La tabla está ordenada por x, así que solo hay que vigilar la siguiente oleada. Una oleada se lanza cuando el borde derecho de la pantalla llega a 60 píxeles de ella, así que sus enemigos entran volando desde fuera:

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

### Enemigos, drones y tanques

Los drones y los tanques tienen en común puntos de vida, una puntuación y un destello rojo. Eso va en una segunda clase abstracta entre ellos y `Actor`:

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

Los métodos `override` llaman a `base.Update(world)` y `base.Spawn(x, y)` para conservar lo que hace la clase de arriba. Un dron añade la onda senoidal:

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

La fase parte de la x del dron, así que los drones de una oleada, lanzados con 50 píxeles de separación, van desacompasados y la oleada parece una serpiente en vez de una fila en marcha. Un tanque avanza despacio hacia la izquierda, y en cada fotograma toma su altura del suelo que tiene debajo, así que sube y baja con el mapa:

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

`World world` se pasa a `Update` en lugar de guardarse en cada actor: así es como un tanque pregunta por el suelo, la cámara y la nave, y dispara.

### Apuntar un disparo

Un tanque dispara cuando ha recargado, está en pantalla y la nave está a más de 100 píxeles por delante de él. El disparo vuela recto hacia donde estaba la nave, a 2,5 píxeles por fotograma sea cual sea la distancia. La dirección es la diferencia entre las dos posiciones; al dividirla por su longitud queda de 1 píxel de largo, y al multiplicarla por la rapidez se convierte en la velocidad:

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

`Math.Sqrt` y `Math.Sin` trabajan con `float` y usan las instrucciones de la propia consola.

### Cajas que se solapan

Todos los impactos del juego, salvo los del suelo, son dos cajas situadas por sus centros: se solapan cuando los centros están más cerca que la suma de las dos semimedidas, a lo ancho y a lo alto.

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

`Actor` tiene una propiedad `Box => new Box(X, Y, halfWidth, halfHeight)`. En una estructura, `new` no reserva nada: el valor se construye donde se usa. Un disparo se comprueba contra cada dron vivo y después contra cada tanque, y el primero con el que se solapa recibe el daño:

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

Es un método genérico: el mismo código sirve para `Pool<Drone>` y `Pool<Tank>`, y la restricción `where T : Enemy` le permite llamar a `Hit`. `ShotsVersus(drones)` no necesita `<Drone>`; el tipo se deduce.

El suelo es otra cosa. Para él la nave no es una caja sino un dardo, y se comprueban cinco puntos de su contorno:

```csharp
public bool Touches(Level level) =>
    level.Solid(X + 18, Y) || level.Solid(X - 18, Y - 8) || level.Solid(X - 18, Y + 8)
    || level.Solid(X, Y + 11) || level.Solid(X, Y - 11);
```

### Daño, vidas y el final de un nivel

Un dron aguanta dos impactos y un tanque cinco; `Enemy.Hit`, más arriba, los cuenta. Que la nave choque con un enemigo le hace a este cinco de daño, lo que destruye a cualquiera de los dos tipos, y cuesta una vida. La nave alcanzada explota y vuelve a empezar protegida durante dos segundos, salvo que fuera su última vida:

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

Mientras está protegida, la nave parpadea: `World.Draw` se la salta cuando `Blinked` es verdadero, cuatro fotogramas de cada ocho.

```csharp
public bool Protected => protection > 0;
public bool Blinked => (protection / 4) % 2 != 0;
```

Un nivel se **supera** cuando la cámara llega al final del mundo, y se **pierde** con la última vida. En ambos casos sigue unos segundos, 3 al superarlo y 2,5 al perder, mientras terminan las explosiones, y solo entonces el juego continúa.

### El orden de un fotograma

`starfall.md` dice en qué orden ocurren las cosas en un fotograma, porque el orden decide los casos ajustados. Todas las versiones lo siguen:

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

y dibujan de atrás hacia delante: el fondo, el suelo, los tanques, los drones, los disparos, los disparos enemigos, las explosiones, la nave y el marcador.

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

`$"{Score:D6}"` da formato a la puntuación con seis cifras. Una cadena pasada directamente a `Video.Print` vive en un espacio temporal, así que crear una en cada fotograma no pierde memoria.

## Paso 4: el juego completo

El juego terminado añade el sonido, las pantallas de título y final, la pausa y el segundo nivel.

![El nivel 1 en juego: drones, dos de ellos en rojo por un impacto, un tanque en el suelo y los disparos de la nave](images/ch14-play.png)

### Varios archivos, un programa

| Archivo | Qué contiene |
|---|---|
| [`scroller.cs`](examples/scroller/scroller.cs) | las líneas de cartucho y `Main` |
| [`Art.cs`](examples/scroller/Art.cs) | regiones, texto, la estructura `Animation`, sonidos |
| [`Level.cs`](examples/scroller/Level.cs) | `Wave`, `Camera`, `Parallax`, `Level` y sus dos tablas |
| [`Terrain.cs`](examples/scroller/Terrain.cs) | los dos mapas (generado) |
| [`Actors.cs`](examples/scroller/Actors.cs) | `Box`, `Actor`, `Pool<T>`, disparos y explosiones |
| [`Ship.cs`](examples/scroller/Ship.cs) | el jugador |
| [`Enemies.cs`](examples/scroller/Enemies.cs) | `Enemy`, `Drone`, `Tank` |
| [`World.cs`](examples/scroller/World.cs) | un nivel en juego |
| [`Scenes.cs`](examples/scroller/Scenes.cs) | `IScene`, el bucle del juego, las tres pantallas |

Los nueve van en la línea de órdenes. El primero da nombre al cartucho, y es el que tiene las líneas `#title`, `#texture` y `#sound`; los números que declaran (`Sheet`, `Theme`) se pueden usar en todos los archivos.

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

### Música y efectos

La música suena en bucle en el canal 0, que se reserva para ella. Un efecto se toca en el canal que esté libre, y su volumen se ajusta después en ese canal; `PlaySound` devuelve el canal que ha tomado, o -1 cuando todos están ocupados.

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

`Audio.StopChannel` antes de tocar hace que la música empiece desde su primera nota en cada nivel. `PauseChannel` conserva su posición, que al detenerla se perdería ([capítulo 11](11-sound.es.md)).

### Escenas y pausa

El título, el nivel y la pantalla final son clases detrás de una misma interfaz ([capítulo 8](08-game-loop-and-scenes.es.md)). `Update` devuelve la escena que toma el relevo, o `null` para quedarse:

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

El cambio ocurre al principio del fotograma siguiente, después de que la escena anterior se haya dibujado por última vez. Las tres escenas existen desde el principio; `Prepare` le entrega a una lo que necesita, y `Enter` hace el resto. Cuando se supera el nivel 1, la escena de juego prepara el nivel 2 y se devuelve a sí misma: se sale de ella y se vuelve a entrar.

La pausa vive en el `Update` de la escena de juego:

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

Un fotograma en pausa dibuja el mundo exactamente como el anterior, así que nada se mueve. `IsPressed` es verdadero solo en el fotograma en que START se pulsa, así que mantenerlo pulsado no hace parpadear la pausa.

`Enter` llama a `world.Start`, que deja cada objeto como estaba cuando empezó el programa:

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

`Reset` es más que bajar `Alive`: también reinicia la animación de cada hueco. Un hueco de dron que conservara el tiempo de su animación mostraría en el nivel 2 la otra imagen de sus luces, donde la compilación en C++, que crea un mundo nuevo, las empieza de cero.

![SECTOR 2: un suelo más bajo y accidentado, una fila de drones, un tanque destellando en rojo](images/ch14-sector2.png)

### Demostrar que no se reserva nada

`v32.HeapUsed()` da las palabras en uso. Si se compila con `-DSHOW_STATS`, el marcador lo muestra, junto con los ciclos gastados hasta ese momento del fotograma:

```sh
v32csharp scroller.cs Art.cs Level.cs Terrain.cs Actors.cs Ship.cs Enemies.cs World.cs Scenes.cs \
      -DSHOW_STATS -DGODMODE -o obj/scroller.vbin --rom-xml=obj/scroller.xml && ./Make.sh
```

![El marcador en el sector 2 con HEAP 17386 y CYCLES 76119 bajo la puntuación](images/ch14-stats.png)

`HEAP 17386` está en pantalla al principio del nivel 1, en el nivel 2 y en una partida nueva tras la pantalla final. (`-DGODMODE` hace que la nave no pueda ser alcanzada, para llegar al otro extremo de un nivel al hacer pruebas.)

## Compararlo con la compilación en C++

Starfall no tiene números aleatorios, así que dos compilaciones que reciben los mismos botones en los mismos fotogramas deben dibujar las mismas imágenes. El cartucho en C# y [el de C++](../v32cxx/15-tutorial-scroller.es.md) se ejecutaron en v32sim con la misma entrada programada y se compararon sus capturas:

```sh
v32sim -r -q --fast --max-frames=5700 \
    --input='START@30-31,A@60-9000,UP@200-230,DOWN@500-520,RIGHT@700-900,UP@1100-1140,START@4000-4001,A@4100-9000' \
    --screenshot-at=40-5400/10 --screenshot-file=cs-%d.png --audio=cs.wav bin/scroller.v32
```

Tres ejecuciones así con botones distintos, de 537 imágenes cada una, dieron imágenes idénticas, píxel a píxel, y sonido idéntico. También una ejecución de 269 imágenes de los dos juegos compilados con `-DGODMODE`, que recorre los dos niveles, dos pausas, `YOU WIN`, el título y una segunda partida.

Comparar imágenes es una prueba estricta. Detecta una oleada lanzada un fotograma tarde, un tanque un píxel más abajo, una suma hecha en otro orden y una animación que no se ha reiniciado.

## Lo que cuesta

Un fotograma tiene 250.000 ciclos ([capítulo 8](08-game-loop-and-scenes.es.md)). Estos son los fotogramas de juego de una ejecución con `-DGODMODE` por los dos niveles:

| Compilación | media | peor fotograma |
|---|---|---|
| `v32csharp` | 42.097 (16,8%) | 93.704 (37%) |
| `v32csharp -O3` | 33.836 (13,5%) | 80.897 (32%) |
| `v32csharp -O3 --no-bounds-check` | 29.928 (12,0%) | 74.448 (30%) |
| la compilación en C++ | 22.286 (8,9%) | 39.437 (16%) |

El juego mantiene 60 fotogramas por segundo en todas las compilaciones, con más de la mitad de cada fotograma de sobra. Cuesta alrededor del doble que la versión en C++: C# comprueba los índices de arrays y cadenas, y este programa construye un valor `Box` en cada prueba de colisión. El [capítulo 16](16-debugging-and-performance.es.md) lleva este juego al perfilador y muestra adónde van los ciclos.

## Compílalo y ejecútalo

```sh
cd examples/scroller
python3 -I make_assets.py                                    # assets/ and Terrain.cs: already there
v32csharp scroller.cs Art.cs Level.cs Terrain.cs Actors.cs Ship.cs Enemies.cs World.cs Scenes.cs \
      -o obj/scroller.vbin --rom-xml=obj/scroller.xml && ./Make.sh
Vircon32 bin/scroller.v32
```

La cruceta pilota, A dispara, START pausa. Cuando v32opt está instalado, `Make.sh` escribe además `bin/scrollerOpt.v32`.

## Ideas para ampliarlo

- **Un tercer nivel.** Añade un mapa a `make_assets.py` y un tercer `Level` a `Level.All`. Las escenas cuentan los niveles con `Level.All.Length`, así que no cambia nada más.
- **Potenciadores.** Un `PowerUp : Actor` en una reserva propia; al tocar uno, la espera entre disparos se acorta durante un rato.
- **Un jefe.** Un `Enemy` con muchos puntos de vida y un `Update` escrito con `yield`, un paso de su patrón de ataque cada vez ([capítulo 8](08-game-loop-and-scenes.es.md)).
- **Una mejor puntuación.** Guárdala en la tarjeta de memoria, como en el [capítulo 15](15-saves-and-errors.es.md).

---

← [13. Tutorial: Snake](13-tutorial-snake.es.md) · [Índice](README.es.md) · [15. Guardado y errores](15-saves-and-errors.es.md) →
