[English](05-csharp-on-vircon32.md) | **Español** | [Français](05-csharp-on-vircon32.fr.md)

# 5. C# en Vircon32

Este capítulo es el C# que necesitas para el resto de la serie, y los puntos en los que v32csharp difiere de .NET porque el programa se ejecuta en una consola de 32 bits sin sistema operativo y se compila a través de C. Si conoces C# por Unity, MonoGame o un curso, casi todo es lo que esperas. Las clases, los genéricos, los delegados y las colecciones están en el [capítulo 6](06-classes-and-collections.es.md), y la memoria en el [capítulo 7](07-memory.es.md).

Los programas están en [examples/ch05-language/](examples/ch05-language/). Imprimen lo que van encontrando en la pantalla de texto de la consola, y las salidas de abajo son de esas ejecuciones.

La lista completa de lo que funciona y lo que no es `docs/SUBSET.md` en el paquete de v32csharp.

## Contenido

- [Programas y espacios de nombres](#programas-y-espacios-de-nombres)
- [Tipos](#tipos)
  - [Enteros](#enteros)
  - [Coma flotante](#coma-flotante)
- [Cadenas](#cadenas)
- [Enumeraciones](#enumeraciones)
- [Structs y boxing](#structs-y-boxing)
- [Propiedades](#propiedades)
- [Patrones y expresiones switch](#patrones-y-expresiones-switch)
- [Métodos](#métodos)
- [Arrays](#arrays)
- [El preprocesador](#el-preprocesador)
- [Errores en tiempo de ejecución](#errores-en-tiempo-de-ejecución)
- [Lo que se deja fuera](#lo-que-se-deja-fuera)
- [Diferencias que conviene recordar](#diferencias-que-conviene-recordar)

## Programas y espacios de nombres

Un programa es uno o más archivos `.cs` con un `static void Main()` o `static int Main()` en una clase. No se aceptan las instrucciones de nivel superior. `using`, `using static`, los espacios de nombres y los espacios de nombres anidados funcionan como en C#, y los archivos de un programa se dan juntos en la línea de órdenes ([capítulo 4](04-the-build-pipeline.es.md)). La biblioteca está en `System`, `System.Collections.Generic`, `System.Text` y `Vircon32`.

```csharp
using System;
using static System.Math;
using Game.Parts;

namespace Game.Parts
{
    static class Info { public static string Text = "from Game.Parts"; }
}
```

Cuando `Main` termina, un programa que usó la pantalla de texto imprime `Press any key to continue` y espera. Un juego no termina: se queda en un bucle, dibujando un fotograma cada vez ([capítulo 8](08-game-loop-and-scenes.es.md)).

## Tipos

La consola tiene un solo tamaño de celda de memoria, la palabra de 32 bits, así que cada tipo pequeño ocupa una entera.

| C# | En Vircon32 |
|---|---|
| `int`, `uint` | una palabra, como en C# |
| `short`, `ushort`, `byte`, `sbyte`, `char` | una palabra cada uno; los valores siguen dando la vuelta en el rango del tipo |
| `bool` | una palabra |
| `long`, `ulong` | 64 bits en dos palabras, más lentos que `int` |
| `float` | una palabra |
| `double` | una palabra: **lo mismo que `float`** |
| `decimal` | no está |
| `string`, `object`, arrays, clases | referencias, de una palabra, a algo que está en el montón |

`sizeof` cuenta palabras, no bytes: `sizeof(int)` y `sizeof(char)` son 1, `sizeof(long)` es 2.

### Enteros

[types.cs](examples/ch05-language/types.cs) imprime:

```text
int.MaxValue + 1 = -2147483648
(byte)300 = 44    (short)40000 = -25536
long: 9000000000
sizeof: char 1, int 1, long 2, double 1
1.0 / 3 = 0.33333334
0.1 + 0.2 = 0.3
16777217.0 = 16777216
7 / 2 = 3    -7 / 2 = -3    -7 % 3 = -1    7f / 2 = 3.5
(int)-2.7f = -2    Math.Round(2.5f) = 2
Math.Sqrt(-1) = NaN
Unhandled exception. System.DivideByZeroException: Attempted to divide by zero.
Press any key to continue
```

La aritmética da la vuelta, también dentro de `checked`, que se acepta y no hace nada. La división entera por cero lanza `DivideByZeroException`, como en .NET.

### Coma flotante

Un `double` tiene aquí 32 bits, unas 7 cifras significativas. El código que dice `double` se compila y se ejecuta, con la precisión de `float`: `1.0 / 3` es `0.33333334`, y `16777217.0` no se distingue de `16777216`. Los flotantes se imprimen como el texto más corto que se vuelve a leer como el mismo valor.

Para posiciones y velocidades, `float` sirve. Para puntuaciones, contadores y casillas de una rejilla usa `int`: es exacto.

> [!WARNING]
> Dividir un `float` entre cero mientras el programa se ejecuta **no** da infinito. La consola lanza su error de división, el programa se detiene en la pantalla de error de la BIOS, y ningún `catch` lo ve. Comprueba el divisor cuando pueda ser cero, como al normalizar un vector de longitud 0. Una constante como `1f / 0`, calculada al traducir el programa, es `Infinity` como en .NET.

## Cadenas

Las cadenas son referencias inmutables a unidades de código UTF-16, de una palabra cada una, así que una cadena de N caracteres ocupa unas N palabras. Están los métodos habituales, `==` compara el texto, y la interpolación admite alineación y formatos. [text.cs](examples/ch05-language/text.cs):

```csharp
string name = "Vircon32";
Console.WriteLine($"{name.Substring(0, 3)} {name[3]} {name.ToUpper()} {name.IndexOf("32")} {name.Length}");
Console.WriteLine($"same text: {name == "Vircon" + 32}");
// ...
Console.WriteLine($"[{42,6}][{-42,-6}]");
Console.WriteLine($"{255:X4}  {7:D3}  {3.14159f:F2}  {1234567:N0}  {0.25f:P0}");
Console.WriteLine("{0} + {1}", 1, 2);
```

```text
Vir c VIRCON32 6 8
same text: True
red | green | blue
[    42][-42   ]
00FF  007  3.14  1,234,567  25%
1 + 2
-5  5  C:\games
TryParse: False 0
> HP 100/100
Press any key to continue
```

`string.Format` y la forma `{0}` de `Console.WriteLine` necesitan una cadena de formato constante. `StringBuilder` está en `System.Text`. Lo que cuesta una cadena, y cuándo hay que liberarla, está en el [capítulo 7](07-memory.es.md#qué-reserva-memoria).

## Enumeraciones

Las enumeraciones tienen valores explícitos y un tipo base si lo pides. `ToString()` da el nombre, un valor sin nombre se imprime como su número, y `HasFlag` comprueba un indicador. Una combinación de indicadores también se imprime como su número: .NET escribiría `Red, Blue` donde v32csharp escribe `3`.

```csharp
[Flags]
enum Keys : byte { None = 0, Red = 1, Blue = 2 }
// ...
Direction d = Direction.Down;
Console.WriteLine($"{d} {(int)d} {(Direction)7}");     // Down 2 7
Keys held = Keys.Red | Keys.Blue;
Console.WriteLine($"{held} {held.HasFlag(Keys.Blue)}"); // 3 True
```

## Structs y boxing

Un `struct` es un valor: asignarlo o pasarlo copia sus campos, un array de structs los guarda uno detrás de otro, y no cuesta nada de montón. Guardar uno en un `object`, o en una variable de interfaz, mete una copia en una caja en el montón (boxing). Como en C#, el elemento de un `List` de structs es una copia, así que `list[0].X = 7` es un error.

[values.cs](examples/ch05-language/values.cs):

```csharp
Vec a = new Vec(1, 2);
Vec copy = a;
copy.X = 9;
Console.WriteLine($"a {a}  copy {copy}  sum {a + copy}  length {a.Length:F3}");
object boxed = a;
a.X = 5;
Console.WriteLine($"boxed {boxed}  a {a}");
```

```text
a (1, 2)  copy (9, 2)  sum (10, 4)  length 2.236
boxed (1, 2)  a (5, 2)
```

Los structs pueden tener constructores, métodos, propiedades y operadores, y un struct sin `Equals` ni `GetHashCode` propios sigue sirviendo como clave de `Dictionary`, comparado por su contenido.

## Propiedades

Funcionan las propiedades automáticas (`{ get; set; }`, `{ get; private set; }`, con inicializadores), las de cuerpo de expresión, los descriptores `get`/`set` completos y los indexadores. Un descriptor `init` se acepta y se comporta como `set`: v32csharp no te impide asignarlo más tarde. Los inicializadores de objeto funcionan.

```csharp
public int Health
{
    get => health;
    set => health = Math.Clamp(value, 0, 100);
}
// ...
var hero = new Hero { Name = "Ada" };
hero.Health -= 130;
hero.Add(50);
Console.WriteLine($"{hero.Name}: health {hero.Health}, alive {hero.Alive}, score {hero.Score}");
```

```text
Ada: health 0, alive False, score 50
```

## Patrones y expresiones switch

`is` y `switch` admiten patrones de tipo, constantes, `null`, `not`, `and`, `or`, patrones relacionales, `var`, descartes y guardas `when`. Funcionan también con un `object`: una constante coincide con un valor de su mismo tipo y valor, y una prueba de tipo que no necesita variable es el nombre del tipo sin más, como `Direction`:

```csharp
static string Describe(object thing) => thing switch
{
    int n when n < 0 => "a debt",
    int n => $"the number {n}",
    string s => $"the text {s}",
    Direction.Up => "up",
    Direction => "some other way",
    null => "nothing",
    _ => "something else"
};
```

Para `-3, 12, "key", Direction.Up, Direction.Left, null, 2.5f` responde:

```text
a debt
the number 12
the text key
up
some other way
nothing
something else
```

Una instrucción `switch` funciona con enteros, enumeraciones, caracteres, cadenas y objetos, con los mismos patrones (`case int n when n > 100:`) y con `goto case` y `goto default`.

## Métodos

Funcionan la sobrecarga, los parámetros `ref` y `out` (`out var x`, `out _`), los arrays `params`, los parámetros opcionales y los argumentos con nombre, y los argumentos se evalúan de izquierda a derecha. [methods.cs](examples/ch05-language/methods.cs):

```csharp
Extra.Swap(ref x, ref y);
Extra.Divide(17, 5, out int q, out var r);
Console.WriteLine($"sum {Extra.Sum(1, 2, 3)} {Extra.Sum()}   damage {Extra.Damage(10)} {Extra.Damage(10, bonus: 5)}");
```

```text
swap 2 1   17 / 5 = 3 rest 2
sum 6 0   damage 8 13
```

Como en C#, un método, propiedad o lambda que devuelve un valor tiene que devolverlo por todos los caminos. Para un método `Sign` con `if (x > 0) return 1; else if (x < 0) return -1;` y nada detrás, v32csharp (`20261224-dev` o posterior) dice:

```text
r.cs:1: error: Sign: not every way through it returns a value (int)
```

Todavía no hay funciones locales: escribe un método estático privado, o una lambda guardada en un `Func`.

## Arrays

Funcionan `T[]`, `T[,]` y los arrays escalonados `T[][]`, con `Length`, `Rank`, `GetLength(d)` y `GetUpperBound(d)`. Están `Array.Sort`, `Reverse`, `IndexOf`, `Fill`, `Resize`, `Copy`, `Find` y otros métodos de `Array`. Las tres dimensiones no.

```csharp
var grid = new int[Rows, Columns];
for (int row = 0; row < grid.GetLength(0); row++)
    for (int col = 0; col < grid.GetLength(1); col++)
        grid[row, col] = row * 10 + col;
```

```text
12 cells, rank 2, last 23
3  3  True
17 33 52 80
```

Todos los índices se comprueban. `times[times.Length]` termina el programa así:

```text
Unhandled exception. System.IndexOutOfRangeException: Index was outside the boun
ds of the array.
Press any key to continue
```

`--no-bounds-check` quita las comprobaciones cuando el juego ya funciona ([capítulo 16](16-debugging-and-performance.es.md)).

## El preprocesador

Funcionan `#if`, `#elif`, `#else`, `#endif`, `#define`, `#undef`, `#region`, `#error` y `#warning`, y `-DNAME` define un símbolo desde la línea de órdenes. v32csharp define siempre `V32CSHARP` y `VIRCON32`, además de `V32CSHARP_MALLOC`, `V32CSHARP_ARENA` o `V32CSHARP_GC` según el modo de memoria, y `V32CSHARP_EXCEPTIONS` con `--exceptions`. Eso permite que un archivo contenga las partes que difieren entre la consola y un PC:

```csharp
#if V32CSHARP
using Vircon32;
#endif
```

Las líneas como `#title`, `#texture` y `#sound` no son C#: describen el cartucho ([capítulo 4](04-the-build-pipeline.es.md)).

## Errores en tiempo de ejecución

Las excepciones están desactivadas salvo que compiles con `--exceptions` ([capítulo 15](15-saves-and-errors.es.md)). Sin esa opción, un `throw`, o una comprobación que falla (índice, null, división entera por cero, conversión), detiene el programa e imprime el mensaje, como arriba. `finally` y `using` se siguen ejecutando en las salidas normales de un bloque.

## Lo que se deja fuera

Cada una de estas cosas es un error cuando v32csharp traduce el programa. La sintaxis de la segunda tabla no se reconoce, así que el mensaje es un error de sintaxis en esa línea. [leftout.cs](examples/ch05-language/leftout.cs) es un archivo hecho para fallar:

```sh
$ v32csharp leftout.cs -o obj/leftout.vbin
leftout.cs:6: error: System.Linq (LINQ) is not supported: use loops, or List's Find, FindAll, ConvertAll and Sort
leftout.cs:13: error: tuples are not supported: use a struct, or out parameters
leftout.cs:14: error: local functions are not supported yet: use a private static method, or a lambda (Func<...>)
```

Primero informa de esos tres; `int?`, `dynamic` y `decimal`, que también están en el archivo, se comunican cuando los anteriores han desaparecido.

| Escribiste | v32csharp dice | Escribe en su lugar |
|---|---|---|
| `int? best` | `nullable value types (int?) are not supported: use a flag beside the value, or a class` | un `bool` junto al valor, o un valor que signifique «ninguno», como -1 |
| `var p = (3, "gold");` | `tuples are not supported: use a struct, or out parameters` | un `struct` |
| `using System.Linq;` | `System.Linq (LINQ) is not supported: use loops, or List's Find, FindAll, ConvertAll and Sort` | bucles, métodos de `List`, un iterador |
| `numbers.Where(...)` | `int[] has no member named Where` | `Array.FindAll` |
| `from x in a select x` | `query expressions (LINQ) are not supported: use a loop, or List's Find, FindAll, ConvertAll and Sort` | un bucle |
| `int Twice(int x) => x * 2;` dentro de un método | `local functions are not supported yet: use a private static method, or a lambda (Func<...>)` | un método estático privado |
| `async`, `await` | `async is not supported (Vircon32 has one thread: do the work a little each frame)` | una máquina de estados o `yield` ([capítulo 8](08-game-loop-and-scenes.es.md)) |
| `lock (x)` | `'lock' is not supported` | nada: hay un solo hilo |
| `dynamic d` | `dynamic is not supported (there is no run-time binding)` | el tipo, o una interfaz |
| `record R(int A);` | `records are not supported: use a class or a struct` | una clase o un struct |
| `class C(int a)` | `primary constructors are not supported` | un constructor |
| `new { X = 1 }` | `anonymous types (new { ... }) are not supported` | una clase o un struct |
| `decimal price` | `decimal is not supported: use float or double` | céntimos en `int`, o `float` |
| `unsafe` | `'unsafe' is not supported` | `v32.Peek`, `v32.Poke`, `[Native]` ([capítulo 16](16-debugging-and-performance.es.md)) |
| un cuerpo de método en una interfaz | `default interface methods are not supported` | una clase base abstracta |
| `~C()` | `finalizers (~C) are not supported` | `Dispose()` y `v32.Delete` |
| `new int[2, 2, 2]` | `arrays of rank 3 are not supported` | un solo array y `z * w * h + y * w + x` |
| `event E { add {} remove {} }` | `custom event accessors are not supported` | un campo `event` normal |
| `typeof(int).GetMethods()` | `System.Type has no member named GetMethods` | solo existen `Name` y `FullName` |
| `try` / `catch` | `try/catch needs exceptions, which are off: compile with --exceptions` | `--exceptions` |
| instrucciones fuera de una clase | `top-level statements are not supported: put them in static void Main()` | `Main` |

| Sintaxis | Escribe en su lugar |
|---|---|
| `List<int> l = new();` | `new List<int>()`, o `var l = new List<int>();` |
| `int[] a = [1, 2, 3];` | `int[] a = { 1, 2, 3 };` |
| `a[1..3]`, `a[^1]` | `Array.Copy`, `a[a.Length - 1]` |
| `s is { Length: 2 }`, `a is [1]` | `s != null && s.Length == 2` |
| `required`, cadenas sin procesar `"""` | un parámetro del constructor; `@"..."` |
| `null!` | quita el `!` (`string?` se acepta) |
| métodos de extensión (`this int x`) | un método estático llamado por su clase: la declaración se acepta, pero `3.Twice()` da `int has no member named Twice` |

## Diferencias que conviene recordar

| | .NET | v32csharp |
|---|---|---|
| `double` | 64 bits | 32 bits, lo mismo que `float` |
| División de `float` entre cero en ejecución | infinito o NaN | la consola se detiene con su pantalla de error |
| `ToString()` de una enumeración de indicadores | `Red, Blue` | `3` |
| Liberar memoria | un recolector de basura | tú eliges: [capítulo 7](07-memory.es.md) |
| Excepciones | siempre activas | desactivadas salvo con `--exceptions` |
| Descriptores `init` | asignables solo al construir | se comportan como `set` |
| `private`, `readonly` | los hace cumplir el compilador | se aceptan, no se comprueban: código que .NET rechaza se compila |
| Una local leída antes de asignarla | error de compilación | no se comprueba |
| `char` | 2 bytes | una palabra |
| Consola de texto | un terminal | una pantalla de 80x24 dibujada sobre el fotograma |
| `Console.ReadLine` | el teclado | un teclado v32kbd o uno en pantalla ([capítulo 10](10-input.es.md)) |

---

← [4. El proceso de compilación](04-the-build-pipeline.es.md) · [Índice](README.es.md) · [6. Clases y colecciones](06-classes-and-collections.es.md) →
