[English](10-input.md) | **Español** | [Français](10-input.fr.md)

# 10. Entrada

La consola tiene cuatro puertos de mando. Cada mando tiene una cruceta y siete botones: A, B, X, Y, L, R y START. No hay ratón ni `Keyboard.GetState()`. Este capítulo trata de cómo leer los botones, los contadores que hay detrás, varios jugadores, la repetición de tecla, las pruebas sin mando y el teclado. Los ejemplos están en [examples/ch10-input/](examples/ch10-input/).

![Dos filas de once casillas de botones rotuladas de Left a Start, con Up y A encendidos en el mando 1 y L y Start en el mando 2; los mandos 3 y 4 dicen not connected](images/ch10-pads.png)

## Contenido

- [Mantenido, pulsado, soltado](#mantenido-pulsado-soltado)
- [Los contadores](#los-contadores)
- [Varios jugadores](#varios-jugadores)
- [Repetición de tecla](#repetición-de-tecla)
- [Cargar un botón](#cargar-un-botón)
- [Probar sin mando](#probar-sin-mando)
- [El teclado](#el-teclado)

## Mantenido, pulsado, soltado

`Button` es un enum: `Left`, `Right`, `Up`, `Down`, `A`, `B`, `X`, `Y`, `L`, `R`, `Start`. Tres métodos de `Gamepad` responden a tres preguntas distintas sobre uno:

| Método | Verdadero | Úsalo para |
|---|---|---|
| `IsHeld(b)` | en cada fotograma que el botón está pulsado | moverse, acelerar, disparar sin parar |
| `IsPressed(b)` | solo en el fotograma en que se pulsa | saltar, pausar, elegir en un menú |
| `IsReleased(b)` | solo en el fotograma en que se suelta | lanzar un disparo cargado, cortar un salto |

```csharp
if (Gamepad.IsHeld(Button.Left)) x -= 4;
if (Gamepad.IsPressed(Button.Start)) paused = !paused;
```

Con `IsHeld` en la segunda línea, el juego pausaría y reanudaría sesenta veces por segundo mientras START estuviera pulsado. No necesitas recordar el estado del fotograma anterior como en MonoGame: la consola cuenta por ti, y cada método se puede llamar cuantas veces quieras en un fotograma con la misma respuesta. (Un juego que va con retraso puede perderse una pulsación que dure un fotograma; una pulsación humana dura varios.)

Cada dirección es un botón aparte, así que el movimiento son cuatro `if`. Mantener una diagonal mueve en los dos sentidos a la vez, unas 1,4 veces más deprisa que en línea recta; donde eso importe, multiplica ambos pasos por 0,7071.

## Los contadores

Detrás de los tres métodos la consola guarda un número por botón. Son los fotogramas que lleva pulsado (1, 2, 3, ...) o, cuando está suelto, menos los fotogramas transcurridos desde que se soltó. `Gamepad.Left()`, `Right()`, `Up()`, `Down()`, `ButtonA()`, `ButtonB()`, `ButtonX()`, `ButtonY()`, `ButtonL()`, `ButtonR()` y `ButtonStart()` los devuelven. `IsHeld` es "mayor que 0", `IsPressed` es "igual a 1" e `IsReleased` es "igual a -1".

[pads.cs](examples/ch10-input/pads.cs) dibuja bajo cada botón pulsado una barra, tan larga como el tiempo que lleva pulsado. No hay un método que reciba un `Button` y devuelva su contador, así que escribe uno con una expresión switch:

```csharp
// the raw counter of a button: > 0 frames held, <= 0 frames since it was let go
static int Counter(Button b) => b switch
{
    Button.Left => Gamepad.Left(),
    Button.Right => Gamepad.Right(),
    Button.Up => Gamepad.Up(),
    Button.Down => Gamepad.Down(),
    Button.A => Gamepad.ButtonA(),
    Button.B => Gamepad.ButtonB(),
    Button.X => Gamepad.ButtonX(),
    Button.Y => Gamepad.ButtonY(),
    Button.L => Gamepad.ButtonL(),
    Button.R => Gamepad.ButtonR(),
    _ => Gamepad.ButtonStart()
};
```

Rotula las casillas con `b.ToString()`, el nombre del valor del enum. Pasado directamente a `Video.Print`, ese texto no ocupa memoria ([capítulo 7](07-memory.es.md)).

## Varios jugadores

`Gamepad.Select(port)` elige el mando que leen todas las llamadas posteriores, de 0 a 3. Al empezar está seleccionado el mando 0. La selección se mantiene, así que un juego de dos jugadores selecciona antes de leer a cada uno:

```csharp
Gamepad.Select(port);                   // everything below reads this gamepad
Video.Print(10, top, $"PAD {port + 1}");
if (!Gamepad.IsConnected())
{
    Video.Print(100, top, "not connected");
    return;
}
```

Un mando enchufado no es un jugador hasta que el juego lo diga. Decide qué puertos pueden pausar y cuáles pueden unirse: un segundo mando tirado en el suelo no debería pausar una partida de un jugador.

## Repetición de tecla

Un menú debe avanzar una línea por pulsación y seguir avanzando mientras se mantiene la dirección, como se repite un teclado. Con el contador eso es una sola expresión. [repeat.cs](examples/ch10-input/repeat.cs):

```csharp
// true when the button goes down, then again every `interval` frames after `delay`
static bool Repeats(int held, int delay = 20, int interval = 6) =>
    held == 1 || (held >= delay && (held - delay) % interval == 0);
```

```csharp
if (Repeats(Gamepad.Up())) row = (row + Items.Length - 1) % Items.Length;
if (Repeats(Gamepad.Down())) row = (row + 1) % Items.Length;
if (Repeats(Gamepad.Left()) && Values[row] > 0) Values[row]--;
if (Repeats(Gamepad.Right()) && Values[row] < 99) Values[row]++;
```

Un paso al pulsar, una pausa de un tercio de segundo y luego diez pasos por segundo.

## Cargar un botón

Para un disparo que sea más fuerte cuanto más tiempo se mantenga A, dispara al soltar. En ese fotograma el contador ya vale -1, así que guárdalo mientras el botón está pulsado:

```csharp
if (Gamepad.IsHeld(Button.A)) charge = Gamepad.ButtonA();
if (Gamepad.IsReleased(Button.A)) shot = charge;      // the counter is -1 by now
```

## Probar sin mando

`v32sim` puede mantener botones pulsados en los fotogramas que elijas, de modo que una orden juega la partida igual cada vez. `--input` es el mando 1 y `--input2` el mando 2. Un guion es una lista de `BUTTON@FIRST-LAST` (o `@FRAME` para un solo fotograma), con los nombres `LEFT RIGHT UP DOWN A B X Y L R START`, y `+` mantiene varios a la vez:

```sh
v32sim -r -q --fast --max-frames=200 \
    --input='RIGHT@20-25,A+UP@60-199' --input2='B@40-41,START@90-199,L@100-130' \
    --screenshot-at=129 --screenshot-file=pads.png bin/pads.v32
```

Esa orden hizo la imagen del principio de este capítulo. Dos pulsaciones necesitan un hueco entre ellas: `A@10-11,A@20-21` son dos pulsaciones, `A@10-21` es una.

## El teclado

`Console.ReadLine()` funciona, y espera una línea como en .NET. [keyboard.cs](examples/ch10-input/keyboard.cs):

```csharp
Console.Write("Your name? ");
string name = Console.ReadLine();
Console.WriteLine($"Hello, {name}.");

Console.Write("A number? ");
if (int.TryParse(Console.ReadLine(), out int number))
    Console.WriteLine($"Twice that is {number * 2}.");
else
    Console.WriteLine("That is not a number.");
```

Las teclas vienen de un **teclado v32kbd**, que se enchufa en un puerto de mando: el puerto 2, el del tercer mando, salvo que el programa se compile con `--kbd-port=N` (0 para ningún teclado). Sin él, el mando 1 escribe en un teclado dibujado en la pantalla: la cruceta mueve, A escribe, START es Enter. En v32sim, `--v32kbd` emula el teclado y `--kbd-input` le da el texto:

```sh
printf 'Ada\n21\n' > keys.txt
v32sim -r -q --fast --max-frames=300 --v32kbd --kbd-sync --kbd-input=keys.txt \
    --console bin/keyboard.v32
```

```text
Your name? Ada
Hello, Ada.
A number? 21
Twice that is 42.
Press any key to continue
```

`ReadLine` no vuelve hasta que llega Enter, y mientras tanto no se ejecuta nada más del programa. Eso va bien en un programa de texto o en la anotación de un récord que tenga pantalla propia, no en medio de una escena de acción.

---

← [9. Gráficos](09-graphics.es.md) · [Índice](README.es.md) · [11. Sonido](11-sound.es.md) →
