[English](08-game-loop-and-scenes.md) | **Español** | [Français](08-game-loop-and-scenes.fr.md)

# 8. Bucle de juego y escenas

Un juego es un bucle que se ejecuta 60 veces por segundo. En Unity o MonoGame ese bucle es del motor, que llama a tus `Update` y `Draw`; en Vircon32 el bucle es tuyo, escrito en `Main`. Este capítulo trata del bucle, de cómo repartir un juego en escenas detrás de una interfaz, de cómo usar un iterador como guion, de cuánto trabajo cabe en un fotograma y de cómo medirlo. Los ejemplos están en [examples/ch08-loop/](examples/ch08-loop/).

## Contenido

- [El bucle más pequeño](#el-bucle-más-pequeño)
- [Qué hace EndFrame](#qué-hace-endframe)
- [El tiempo se cuenta en fotogramas](#el-tiempo-se-cuenta-en-fotogramas)
- [Primero actualizar, luego dibujar](#primero-actualizar-luego-dibujar)
- [Escenas](#escenas)
- [Guiones con yield](#guiones-con-yield)
- [El presupuesto de ciclos](#el-presupuesto-de-ciclos)
- [Medir con v32sim](#medir-con-v32sim)
- [Abaratar un fotograma](#abaratar-un-fotograma)

## El bucle más pequeño

[smallest.cs](examples/ch08-loop/smallest.cs) mueve un cuadrado por la pantalla:

```csharp
using Vircon32;

static class Smallest
{
    static void Main()
    {
        int x = 0;
        while (true)
        {
            x = (x + 4) % Video.ScreenWidth;                    // update
            Video.ClearScreen(Color.RGB(20, 24, 40));           // draw
            Video.FillRect(x, 168, 24, 24, Color.Yellow);
            Time.EndFrame();                                    // wait for the next frame
        }
    }
}
```

`Main` no termina nunca. Un juego de consola no tiene una ventana que cerrar: se ejecuta hasta que se apaga o se reinicia la máquina. Si `Main` llega a terminar, el programa se acabó (un programa que haya usado la consola de texto muestra entonces "Press any key to continue" y espera).

## Qué hace EndFrame

`Time.EndFrame()` marca el final de un fotograma. Espera hasta que la consola empieza el siguiente, un sesentavo de segundo después de que empezara el anterior. Un bucle con un solo `EndFrame` se ejecuta, por tanto, exactamente 60 veces por segundo, mientras cada vuelta quepa en un fotograma. De paso muestra el texto de `Console.Write`, si el programa lo usa, y hace avanzar un fotograma la música de [V32SYNTH](11-sound.es.md#música-como-notas-tone-y-synth).

Entre dos llamadas, cada llamada de dibujo va directa a la GPU, que dibuja en la imagen en el orden de tus instrucciones: lo que se dibuja después queda encima.

Una vuelta que tarda más de un fotograma no cuelga el juego. La consola muestra lo que esté dibujado cuando termina el sesentavo, el bucle acaba en el fotograma siguiente y `EndFrame` espera al que viene detrás. El juego va a 30 fotogramas por segundo, y una imagen a medio dibujar puede parpadear.

`Time.Wait(frames)` espera varios fotogramas de una vez. Sirve para una pantalla de presentación o un programa de prueba; un bucle de juego que la llame deja de leer el mando y de animar durante todo ese tiempo.

## El tiempo se cuenta en fotogramas

No hay `deltaTime`: un fotograma dura 1/60 s, siempre. Las velocidades son píxeles por fotograma y los temporizadores son números de fotogramas:

```csharp
_framesLeft = Seconds * 60;
...
return --_framesLeft == 0 ? Scenes.Over : this;             // every frame of play
...
Video.Print(530, 8, $"TIME {(_framesLeft + 59) / 60}");     // seconds left, rounded up
```

Todo lo que parpadea o se anima es la misma aritmética. `_frames / 30 % 2 == 0` es verdadero durante medio segundo y falso durante el siguiente. `Time.FrameCounter()` da el número de fotogramas desde que se encendió la consola, para cuando no tienes un contador propio.

Los números aleatorios salen de `System.Random`, como en .NET. `new Random()` arranca a partir del reloj y los contadores de la consola, así que cada ejecución es distinta. `new Random(1)` da siempre los mismos números, que es lo que quieres mientras pruebas.

## Primero actualizar, luego dibujar

Mantén separadas las dos mitades de un fotograma. **Actualizar** lee los mandos, mueve cosas y decide lo que ha pasado; no dibuja nada. **Dibujar** borra la pantalla y dibuja el estado tal como está; no cambia nada. Así una pausa es una actualización que vuelve antes de tiempo mientras el dibujo sigue, y cuando un fotograma va lento sabes en qué mitad mirar.

## Escenas

Un juego es una pantalla de título, después la partida, después una pantalla de fin de juego y otra vez el título. Da a cada una su propia clase detrás de una misma interfaz. [scenes.cs](examples/ch08-loop/scenes.cs) es un pequeño juego de atrapar construido así:

```csharp
interface IScene
{
    void Enter();
    IScene Update();        // returns the scene of the next frame
    void Draw();
}
```

`Enter` prepara la escena, `Update` devuelve la escena del siguiente fotograma (`this` para quedarse) y `Draw` dibuja. El programa principal entero es el bucle que cumple ese contrato:

```csharp
static void Main()
{
    IScene scene = Scenes.Title;
    scene.Enter();
    while (true)
    {
        IScene next = scene.Update();
        if (next != scene)
        {
            scene = next;
            scene.Enter();
        }
        scene.Draw();
        Time.EndFrame();
    }
}
```

Las escenas se crean una vez y se conservan:

```csharp
static class Scenes
{
    public static readonly TitleScene Title = new TitleScene();
    public static readonly PlayScene Play = new PlayScene();
    public static readonly OverScene Over = new OverScene();
}
```

Un `new PlayScene()` en cada START sería normal en .NET, donde el recolector de basura se lleva la anterior. v32csharp no recoge nada salvo que se lo pidas ([capítulo 7](07-memory.es.md)), así que el ejemplo reutiliza tres objetos, y `Enter` restablece lo que necesita una partida nueva. El estado que debe sobrevivir a una partida, como la mejor puntuación, es simplemente un campo que `Enter` no restablece.

La actualización de la escena de juego muestra la forma habitual: primero la pausa, luego el movimiento, luego las reglas y al final la decisión sobre la escena siguiente.

```csharp
public IScene Update()
{
    if (Gamepad.IsPressed(Button.Start)) _paused = !_paused;
    if (_paused) return this;

    if (Gamepad.IsHeld(Button.Left)) _x -= Speed;
    if (Gamepad.IsHeld(Button.Right)) _x += Speed;
    if (Gamepad.IsHeld(Button.Up)) _y -= Speed;
    if (Gamepad.IsHeld(Button.Down)) _y += Speed;
    _x = Math.Clamp(_x, 0, Video.ScreenWidth - Size);
    _y = Math.Clamp(_y, 40, Video.ScreenHeight - Size);

    if (Math.Abs(_x - _targetX) < Size && Math.Abs(_y - _targetY) < Size)
    {
        Score++;
        MoveTarget();
    }
    return --_framesLeft == 0 ? Scenes.Over : this;
}
```

![Un cuadrado amarillo y uno cian sobre negro, SCORE 0 arriba a la izquierda, TIME 9 arriba a la derecha y PAUSED en el centro](images/ch08-scenes.png)

El texto que se construye en cada fotograma con `$"SCORE {Score}"` no cuesta memoria: una cadena interpolada que se pasa directamente a `Video.Print` vive en una zona temporal. Eso vale para `Video.Print`, no para un método tuyo: una cadena que se pasa a `Text.Center`, que centra una línea, es una cadena corriente que permanece hasta que se libera. Por eso la pantalla de fin de juego crea sus dos líneas una sola vez, al entrar:

```csharp
public void Enter()
{
    _best = Math.Max(_best, Scenes.Play.Score);
    v32.Delete(_scoreLine);
    v32.Delete(_bestLine);
    _scoreLine = $"SCORE {Scenes.Play.Score}";
    _bestLine = $"BEST {_best}";
}
```

## Guiones con yield

Una escena cinemática es una lista de cosas que pasan una tras otra a lo largo de muchos fotogramas: andar hasta allí, esperar, decir una frase, esperar, saltar dos veces. Escrita como máquina de estados es un `switch` con un caso por paso. Escrita como iterador se lee de arriba abajo, como las corrutinas de Unity. [cutscene.cs](examples/ch08-loop/cutscene.cs) tiene este guion:

```csharp
static IEnumerator<int> Meeting(Stage stage)
{
    Actor hero = stage.Hero, elder = stage.Elder;
    while (hero.X < 300)
    {
        hero.X += 2;
        yield return 1;
    }
    yield return 30;

    stage.Say(elder, "You took your time.");
    yield return 90;
    stage.Say(hero, "What happened?");
    yield return 90;
    foreach (string line in Warning)
    {
        stage.Say(elder, line);
        yield return 90;
    }

    stage.Say(null, "");
    for (int hop = 0; hop < 2; hop++)
    {
        hero.Y -= 16;
        yield return 8;
        hero.Y += 16;
        yield return 8;
    }
}
```

Cada número es cuántos fotogramas esperar antes del paso siguiente. No hay un motor que lo ejecute, así que el programa tiene un pequeño ejecutor:

```csharp
// runs an iterator: each number it yields is how many frames to wait
class Script
{
    private IEnumerator<int> _steps;
    private int _wait;

    public bool Running => _steps != null;

    public void Start(IEnumerator<int> steps)
    {
        Stop();
        _steps = steps;
        _wait = 1;
    }

    public void Update()
    {
        if (_steps == null || --_wait > 0) return;
        if (_steps.MoveNext()) _wait = _steps.Current;
        else Stop();
    }

    public void Skip()
    {
        if (_steps == null) return;
        while (_steps.MoveNext()) { }           // every step, with no waiting
        Stop();
    }

    private void Stop()
    {
        if (_steps != null) v32.Delete(_steps);
        _steps = null;
    }
}
```

El bucle del juego sigue llamando a `Update` una vez por fotograma y dibujando, así que el resto del juego continúa vivo durante la escena. `Skip` ejecuta de golpe todos los pasos que faltan: como el propio guion mueve a los actores, saltarlo los deja exactamente donde los habría dejado verlo entero.

Llamar a `Meeting(stage)` reserva un objeto que guarda las variables locales del método; los pasos no reservan nada. Con el modo por defecto, `--alloc=malloc`, el ejecutor lo libera con `v32.Delete`, y el número de lo alto de la pantalla muestra que funciona: el montón tiene 16450 palabras mientras el guion se ejecuta y 16438 después. (La mayor parte es la zona temporal de las cadenas.)

`yield` no puede aparecer dentro de `try` o `using`, en un método de un struct ni en una lambda, y los iteradores no tienen `Dispose()` ni `Reset()` propios.

## El presupuesto de ciclos

En un fotograma la CPU dispone de **250 000 ciclos** (15 millones por segundo, divididos entre 60). La GPU tiene su propio presupuesto de píxeles. Un fotograma que necesita más de cualquiera de los dos llega tarde.

`Time.CycleCounter()` devuelve los ciclos gastados desde que empezó el fotograma actual, así que la diferencia entre dos lecturas es lo que cuesta lo que hay en medio. [budget.cs](examples/ch08-loop/budget.cs) hace cada una de varias cosas 100 veces y resta el coste del bucle vacío:

```csharp
static void Begin()
{
    Time.EndFrame();                        // a fresh frame: the counter starts again at 0
    s_start = Time.CycleCounter();
}

// cycles of one turn, without the loop's own
static void End(string name)
{
    int cycles = (Time.CycleCounter() - s_start) / Turns;
    if (s_count == 0) s_empty = cycles;
    else cycles -= s_empty;
    Names[s_count] = name;
    Cycles[s_count++] = cycles;
}
```

![Una tabla de ciclos: una vuelta de bucle vacía 7, una suma entera 4, una llamada a método 14, una llamada por interfaz 69, FillRect 154, Print de diez caracteres 508, Print de una cadena interpolada 1423](images/ch08-budget.png)

Los resultados, para el cartucho normal y para su gemelo optimizado:

| Trabajo | Ciclos, cada vez | Optimizado |
|---|---|---|
| una vuelta vacía de un bucle `for` | 7 | 5 |
| `sum += i` (`int`) | 4 | 4 |
| `f = f * 1.01f + 1` (`float`) | 6 | 4 |
| una llamada a un método | 14 | 6 |
| una llamada virtual | 17 | 17 |
| una llamada por interfaz | 69 | 70 |
| `Video.DrawRegionAt` | 15 | 9 |
| `Video.FillRect` | 154 | 74 |
| `Video.Print` de 10 caracteres | 508 | 315 |
| `Video.Print` de `$"SCORE {i}"` | 1423 | 1228 |

La aritmética y dibujar una región son baratos, y los `float` cuestan más o menos lo mismo que los enteros. Construir una cadena es lo caro de esta lista. Una llamada por interfaz cuesta más que una virtual, lo que importa en un bucle sobre miles de objetos y nada en tres escenas.

## Medir con v32sim

`v32sim` ejecuta un cartucho sin ventana, más deprisa que en tiempo real, e informa de cada fotograma. `--frame-stats=FILE` escribe una línea por fotograma en un archivo CSV e imprime un resumen:

```sh
v32sim -r -q --fast --max-frames=900 --input='START@30-31,RIGHT@40-100' \
    --frame-stats=fs.csv --frame-stats-top=0 bin/scenes.v32
```

```text
[frame-stats] 900 frames (first 0 skipped), csv fs.csv
[frame-stats] cpu: mean 1.16%  p95 1.37%  max 3.14%  frames at 100%: 0
[frame-stats] gpu: mean 5.78%  p95 5.85%  max 5.85%  frames at 100%: 0
```

`--input` mantiene pulsados botones del mando en fotogramas concretos, así que el guion juega la partida ([capítulo 10](10-input.es.md#probar-sin-mando)). La cifra que hay que mirar es `frames at 100%`: cada uno de esos llegó tarde. En el CSV, la columna `end` dice `w` para un fotograma que terminó a tiempo y `b` para uno que no. Para ver qué funciones se llevan el tiempo, compila con `v32csharp -g` y añade `--profile-by=function --profile-top=10` ([capítulo 16](16-debugging-and-performance.es.md)).

## Abaratar un fotograma

Mide primero y después:

1. **Haz menos en cada fotograma.** Lo que no cambia en cada fotograma (una tabla, un mapa convertido a otra forma, una cadena que mostrar) se puede hacer una vez, cuando cambia.
2. **Dibuja menos.** Dibuja solo lo que está en pantalla; para los mapas de baldosas usa [`Video.DrawTiles`](09-graphics.es.md#mapas-de-baldosas).
3. **Usa el gemelo optimizado**, `bin/nameOpt.v32`, que el script de construcción genera con v32opt.
4. **Quita las comprobaciones de arrays** cuando el juego esté bien: `--no-bounds-check`.

---

← [7. Memoria](07-memory.es.md) · [Índice](README.es.md) · [9. Gráficos](09-graphics.es.md) →
