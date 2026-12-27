[English](15-saves-and-errors.md) | **Español** | [Français](15-saves-and-errors.fr.md)

# 15. Guardado y errores

Un juego tiene que hacer bien dos cosas que no se ven mientras todo va bien: conservar algo cuando se apaga la consola, y qué ocurre cuando algo falla. Este capítulo trata la tarjeta de memoria con `#saveid` y `MemoryCard`, lo que hacen por defecto `throw` y las comprobaciones en ejecución, `try`, `catch` y `finally` con `--exceptions`, y `using` con `IDisposable`. Los programas están en [examples/ch15-saves/](examples/ch15-saves/).

![El programa de guardado tras una partida: mejor 3, partidas 1, récords guardados](images/ch15-saved.png)

## Contenido

- [La tarjeta de memoria](#la-tarjeta-de-memoria)
  - [De quién es la tarjeta](#de-quién-es-la-tarjeta)
  - [Guardar y cargar](#guardar-y-cargar)
  - [Cuando falla](#cuando-falla)
  - [Diseñar un archivo de guardado](#diseñar-un-archivo-de-guardado)
  - [Probar el guardado sin una persona](#probar-el-guardado-sin-una-persona)
- [Cuando algo sale mal](#cuando-algo-sale-mal)
  - [Las comprobaciones en ejecución](#las-comprobaciones-en-ejecución)
  - [null](#null)
  - [finally y using sin excepciones](#finally-y-using-sin-excepciones)
- [Excepciones](#excepciones)
  - [try, catch y finally](#try-catch-y-finally)
  - [Lo que cuestan](#lo-que-cuestan)
  - [Cuándo activarlas](#cuándo-activarlas)
- [using e IDisposable](#using-e-idisposable)

## La tarjeta de memoria

Una consola Vircon32 tiene una ranura para una tarjeta de memoria: 256K palabras que conservan su contenido. No hay un sistema de archivos que abrir con `FileStream`. El espacio de nombres `Vircon32` tiene una clase estática, `MemoryCard`, que guarda en ella hasta 16 archivos con nombre, cada uno un array de `int` o un texto.

### De quién es la tarjeta

Una tarjeta pertenece a un solo juego. El juego da nombre a sus datos con una línea de cartucho:

```csharp
#saveid "v32cs ch15 save"
```

Sin `#saveid` se usa el `#title`, y sin él, el nombre del archivo. Solo cuentan los primeros 20 caracteres. Pon un `#saveid` a todo juego que guarde, y consérvalo de una versión a la siguiente: si lo cambias, la tarjeta de cada jugador pasa a ser la de otro juego.

`MemoryCard.State()` dice qué hay en la ranura:

| `CardState` | La ranura tiene | `Save` | `Load` |
|---|---|---|---|
| `None` | ninguna tarjeta | `false` | `null` |
| `Blank` | una tarjeta vacía | escribe, y la tarjeta pasa a ser de este juego | `null`: no hay archivos |
| `Ready` | una tarjeta de este juego | escribe | lee |
| `Foreign` | la tarjeta de otro juego | `false`: nunca se escribe | `null` |

### Guardar y cargar

| Miembro | Qué hace |
|---|---|
| `Save(name, int[] data)` | escribe un archivo y sustituye al del mismo nombre; `true` cuando está en la tarjeta |
| `Load(name)` | un `int[]` nuevo con las palabras del archivo, o `null` |
| `SaveText(name, string)`, `LoadText(name)` | lo mismo para texto |
| `Exists(name)`, `Delete(name)` | si existe ese archivo; lo borra |
| `FreeWords()` | las palabras que quedan libres |
| `State()`, `IsConnected()`, `Error()` | qué hay en la ranura; por qué falló el último `Save` o `Load` |

Un nombre tiene de 1 a 24 caracteres. Un archivo ocupa 3 palabras más que sus datos. `Save` vuelve a leer el archivo y lo compara, así que `true` significa que los datos están ahí.

Nada de `MemoryCard` lanza excepciones. Que falte la tarjeta o el archivo es una respuesta corriente, que hay que comprobar.

[save.cs](examples/ch15-saves/save.cs) es un programa pequeño en torno a una mejor puntuación. Lo que el juego conserva es una clase que sabe leerse y escribirse a sí misma:

```csharp
// What the game keeps, and the file it keeps it in: the best score, the games played, a checksum.
class Records
{
    private const string FileName = "RECORDS1";
    private const int Words = 3;

    public int Best, Games;
    private readonly int[] file = new int[Words];

    // What to tell the player. The records change only when the whole file is good.
    public string Load()
    {
        switch (MemoryCard.State())
        {
            case CardState.None: return "No card: nothing will be kept";
            case CardState.Foreign: return "Another game's card: nothing will be kept";
            case CardState.Blank: return "A new card";
        }
        if (!MemoryCard.Exists(FileName)) return "No records yet";

        int[] data = MemoryCard.Load(FileName);         // a new array, ours to delete
        if (data == null) return Why(MemoryCard.Error());
        bool good = data.Length == Words && data[2] == Checksum(data[0], data[1]);
        if (good)
        {
            Best = data[0];
            Games = data[1];
        }
        v32.Delete(data);
        return good ? "Records loaded" : "The records are damaged: starting again";
    }

    public string Save()
    {
        file[0] = Best;
        file[1] = Games;
        file[2] = Checksum(Best, Games);
        return MemoryCard.Save(FileName, file) ? "Records saved" : Why(MemoryCard.Error());
    }

    private static int Checksum(int best, int games) => ((best * 31 + games) % 65521) ^ 0x5A5A;

    private static string Why(CardError error) => error switch
    {
        CardError.NoCard => "No card: nothing was kept",
        CardError.Foreign => "Another game's card: not written",
        CardError.Full => "The card is full",
        _ => "The card could not be used",
    };
}
```

El bucle principal guarda cuando termina una partida:

```csharp
static void Main()
{
    var records = new Records();
    string message = records.Load();
    int score = 0;

    while (true)
    {
        if (Gamepad.IsPressed(Button.A)) score++;
        if (Gamepad.IsPressed(Button.B))
        {
            records.Games++;
            if (score > records.Best) records.Best = score;
            score = 0;
            message = records.Save();           // once a game, not once a frame
        }

        Video.ClearScreen(Color.RGB(16, 24, 48));
        Video.Print(100, 80, $"Score   {score}");
        Video.Print(100, 120, $"Best    {records.Best}");
        Video.Print(100, 140, $"Games   {records.Games}");
        Video.Print(100, 200, message);
        Video.Print(100, 280, "A: score    B: end the game");
        Time.EndFrame();
    }
}
```

`Load` devuelve un array nuevo, así que con `--alloc=malloc` el programa lo borra cuando ha sacado los valores ([capítulo 7](07-memory.es.md)). A `Save` se le entrega siempre el mismo array `file`, así que guardar no reserva nada que permanezca.

Guarda cuando haya ocurrido algo que merezca conservarse, una nueva mejor marca o el final de un nivel, no en cada fotograma.

### Cuando falla

Tras un `false` de `Save` o `SaveText`, o un `null` de `Load` o `LoadText`, `MemoryCard.Error()` dice por qué:

| `CardError` | Significado |
|---|---|
| `NoCard` | no hay tarjeta |
| `Foreign` | la tarjeta es de otro juego |
| `BadName` | el nombre está vacío o tiene más de 24 caracteres |
| `Full` | no queda sitio en la tarjeta, o ya tiene 16 archivos |
| `NoMemory` | no hay RAM suficiente para construir el archivo |
| `NotKept` | lo escrito no estaba al volver a leerlo |
| `NoFile` | `Load`: no existe el archivo, o no es del tipo pedido |

`Records` convierte la razón en una frase con una expresión switch cuyas ramas son literales de cadena, así que mostrarla no reserva nada:

```csharp
private static string Why(CardError error) => error switch
{
    CardError.NoCard => "No card: nothing was kept",
    CardError.Foreign => "Another game's card: not written",
    CardError.Full => "The card is full",
    _ => "The card could not be used",
};
```

### Diseñar un archivo de guardado

- **Comprueba antes de usar.** `Records.Load` cambia `Best` y `Games` solo cuando el archivo tiene la longitud correcta y su suma de comprobación coincide. Una tarjeta dañada nunca deja medio récord en el juego. La suma de comprobación también detecta una puntuación editada a mano.
- **Pon la versión en el nombre.** `RECORDS1` contiene tres palabras. Si una versión posterior conserva más, escribe `RECORDS2` y lee `RECORDS1` solo para traspasar los números antiguos.
- **Comprueba los números que vayan a indexar un array.** Un número de nivel cargado que valga 700 detiene el juego en cuanto se usa como índice.
- **No insistas.** Un jugador sin tarjeta, o con la tarjeta de otro juego, tiene que poder jugar igualmente. Di que no se conservará nada y sigue.

### Probar el guardado sin una persona

v32sim admite una tarjeta con `-M` y la vuelve a escribir cuando se detiene. Una tarjeta en blanco son los ocho caracteres `V32-MEMC` y un megabyte de ceros:

```sh
{ printf 'V32-MEMC'; head -c 1048576 /dev/zero; } > card.memc
v32sim -r -q --fast --max-frames=200 -M card.memc --input='A@10,A@20,A@30,B@40' \
       --screenshot-at=90 --screenshot-file=first.png bin/save.v32
v32sim -r -q --fast --max-frames=80 -M card.memc \
       --screenshot-at=60 --screenshot-file=second.png bin/save.v32
```

La primera ejecución consigue tres puntos y termina la partida, y muestra `Records saved`. La segunda empieza con `Records loaded` y una mejor marca de 3. Una ejecución sin `-M` muestra `No card: nothing will be kept`. Cambiar una palabra del archivo en `card.memc` con un editor hexadecimal da `The records are damaged: starting again`. Con una tarjeta guardada por otro programa, el juego empieza con `Another game's card: nothing will be kept`, y dice `Another game's card: not written` cuando termina una partida.

## Cuando algo sale mal

### Las comprobaciones en ejecución

Por defecto v32csharp tiene las excepciones **desactivadas**. Un `throw`, o una comprobación que falla, detiene el programa e imprime lo que imprimiría .NET:

```text
Unhandled exception. System.IndexOutOfRangeException: Index was outside the boun
ds of the array.
Press any key to continue
```

La pantalla de consola tiene 80 caracteres de ancho, así que los mensajes largos se parten. Estos son algunos de los mensajes, cada uno de una ejecución real:

| El error | La excepción que se imprime |
|---|---|
| `a[3]` en un array de 3 | `System.IndexOutOfRangeException: Index was outside the bounds of the array.` |
| `s.Length` con `s` una cadena nula | `System.NullReferenceException: Object reference not set to an instance of an object.` |
| `5 / z` con `z` igual a 0 | `System.DivideByZeroException: Attempted to divide by zero.` |
| `(int)o` con una cadena en `o` | `System.InvalidCastException: Unable to cast object of type 'System.String' to type 'System.Int32'.` |
| `queue.Dequeue()` en una cola vacía | `System.InvalidOperationException: Queue empty.` |
| `dict[3]` sin esa clave | `System.Collections.Generic.KeyNotFoundException: The given key was not present in the dictionary.` |
| `list[0]` en una lista vacía | `System.ArgumentOutOfRangeException: Index was out of range. Must be non-negative and less than the size of the collection.` |
| `int.Parse("x")` | `System.FormatException: Input string was not in a correct format.` |
| `throw new InvalidOperationException("The door is locked")` | `System.InvalidOperationException: The door is locked` |

Es lo que conviene a un juego mientras se está escribiendo: se detiene donde está el fallo. El mensaje no tiene número de línea; el [capítulo 16](16-debugging-and-performance.es.md#averiguar-dónde-se-detuvo) muestra cómo obtener la cadena de llamadas con v32sim. `--no-bounds-check` quita las comprobaciones de arrays, y entonces un índice erróneo lee o escribe lo que haya en esa dirección.

### null

> [!WARNING]
> No todos los usos de `null` se detectan si no compilas con `--null-checks`. La consola tiene memoria normal en la dirección 0, así que el hardware no detiene a un programa que vaya allí.

Sin la opción, se informa de una **cadena** nula y de una llamada a través de una **interfaz** nula, pero estos siguen en silencio:

| Con una referencia nula | Sin `--null-checks` |
|---|---|
| leer o escribir un campo | lee o escribe memoria cerca de la dirección 0 |
| llamar a un método | lo ejecuta, con `this` nulo |
| llamar a un método virtual | puede no hacer nada en absoluto |
| `Length` de un array | da 0 |
| llamar a un delegado | el programa se detiene sin ningún mensaje |

Con `--null-checks` cada uno de estos lanza `NullReferenceException`. Compila así mientras desarrollas; el [capítulo 16](16-debugging-and-performance.es.md#lo-que-cuestan-las-comprobaciones) mide lo que cuesta.

### finally y using sin excepciones

Los bloques `finally` y `using` funcionan en los dos modos en las salidas normales de un bloque: llegar al final, `return`, `break` y `continue`. Sin `--exceptions`, una comprobación que falla termina el programa donde está, y no se deshace nada. [errors.cs](examples/ch15-saves/errors.cs) muestra las dos cosas:

```csharp
static void Main()
{
    using (new Banner("intro"))
    {
        Console.WriteLine($"half is {Half(10)}");
    }

    using var level = new Banner("level");
    int[] lives = new int[3];
    for (int i = 0; i <= lives.Length; i++)     // one too far
    {
        lives[i] = 1;
        Console.WriteLine($"life {i}");
    }
    Console.WriteLine("not reached");
}
```

![La pantalla de consola: las líneas de finally y close, life 0 a 2 y después la IndexOutOfRangeException no controlada en rojo](images/ch15-panic.png)

Se imprime `close intro`, y antes `finally: halved 10`. `close level` no se imprime nunca: el programa se detuvo con `level` todavía abierto. En una consola no importa, porque nada sobrevive al programa salvo la tarjeta de memoria, y un guardado está completo cuando `Save` regresa.

## Excepciones

`try` y `catch` necesitan `--exceptions`. Sin la opción no se traducen ([notry.cs](examples/ch15-saves/notry.cs)):

```text
notry.cs:13: error: try/catch needs exceptions, which are off: compile with --exceptions
notry.cs:13: note: without --exceptions, throw stops the program with its message; finally and using still work
```

### try, catch y finally

Con la opción funcionan como en C#: `catch` por tipo, filtros `when`, `finally` al salir, `throw;` para dejar pasar una excepción y clases de excepción propias. [exceptions.cs](examples/ch15-saves/exceptions.cs) lee las líneas de un nivel, que pueden estar mal de varias maneras:

```sh
v32csharp exceptions.cs --exceptions --alloc=gc -o obj/exceptions.vbin --rom-xml=obj/exceptions.xml && ./Make.sh
```

```csharp
class LevelException : Exception
{
    public readonly int Line;

    public LevelException(int line, string message) : base(message) => Line = line;
}
```

```csharp
// Each line of a level is "kind,count": "drone,4".
static int Count(string[] level)
{
    using var loading = new Loading();
    int total = 0;
    for (int i = 0; i < level.Length; i++)
    {
        string[] parts = level[i].Split(',');
        if (parts[0] != "drone" && parts[0] != "tank")
            throw new LevelException(i + 1, $"unknown enemy '{parts[0]}'");
        total += int.Parse(parts[1]);
    }
    return total;
}
```

```csharp
static void Try(string name, string[] level)
{
    Console.WriteLine(name);
    try
    {
        Console.WriteLine($"  {Count(level)} enemies");
    }
    catch (LevelException e)
    {
        Console.WriteLine($"  line {e.Line}: {e.Message}");
    }
    catch (FormatException e)
    {
        Console.WriteLine($"  {e.Message}");
    }
    catch (IndexOutOfRangeException)
    {
        Console.WriteLine("  a line without a comma");
    }
    finally
    {
        Console.WriteLine($"  end of {name}");
    }
}
```

Su salida para el segundo y el último de los cinco niveles:

```text
typo
  [loading
   done]
  line 1: unknown enemy 'drnoe'
  end of typo
comma
  [loading
   done]
  a line without a comma
  end of comma
```

`done]` aparece antes del mensaje: `using` libera el objeto `Loading` cuando la excepción sale de `Count`, antes de que se ejecute el `catch`. Después el programa registra una excepción, la deja pasar con `throw;`, la vuelve a capturar con un filtro y termina lanzando una que nadie captura:

```text
logged: LevelException
caught again: line 1
Unhandled exception. LevelException: nobody catches this one
Press any key to continue
```

Una excepción es un objeto, creado con `new`, y también lo son las cadenas de su mensaje. Un juego que lance y capture muchas veces debe compilarse con `--alloc=gc`, o borrar la excepción cuando haya terminado con ella ([capítulo 7](07-memory.es.md)).

### Lo que cuestan

[cost.cs](examples/ch15-saves/cost.cs) llama 100 veces a cada uno de cuatro métodos de una línea y divide los ciclos:

```text
a plain method           32 cycles a call
try ... finally          59 cycles a call
try ... catch            55 cycles a call
throw and catch         728 cycles a call
```

Un `try` que no captura nada cuesta unas decenas de ciclos; un lanzamiento cuesta como muchas llamadas, la mayor parte en crear y borrar el objeto de la excepción. Sin `--exceptions` el método con `finally` tarda 37 ciclos. Un fotograma tiene 250.000, así que nada de esto importa en código que se ejecuta unas pocas veces por fotograma. Sí importa en un bucle sobre todos los tiles.

### Cuándo activarlas

La mayoría de los juegos no las necesitan. Un fallo debe detener el programa para que lo veas, y una entrada mala es mejor comprobarla: `int.TryParse`, `dict.TryGetValue`, `MemoryCard.Exists`. Actívalas para código que de verdad se recupera de errores que no puede comprobar de antemano, como un lector de niveles en texto escritos por los jugadores, o la adaptación de un código que ya las usa.

## using e IDisposable

Una clase que implementa `IDisposable` se puede usar en una sentencia o declaración `using`, y `Dispose()` se llama al salir, con excepciones o sin ellas:

```csharp
class Banner : IDisposable
{
    private readonly string name;

    public Banner(string name)
    {
        this.name = name;
        Console.WriteLine($"open {name}");
    }

    public void Dispose() => Console.WriteLine($"close {name}");
}
```

`Dispose()` no libera la memoria del objeto: eso es `v32.Delete(obj)`, que antes llama él mismo a `Dispose()` ([capítulo 7](07-memory.es.md)). `using` es para lo que hay que deshacer: un canal de sonido que detener, un color de dibujo que restaurar, una selección que recuperar.

---

← [14. Tutorial: un scroller](14-tutorial-scroller.es.md) · [Índice](README.es.md) · [16. Depuración y rendimiento](16-debugging-and-performance.es.md) →
