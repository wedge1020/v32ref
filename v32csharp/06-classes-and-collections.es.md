[English](06-classes-and-collections.md) | **Español** | [Français](06-classes-and-collections.fr.md)

# 6. Clases y colecciones

Este capítulo trata la mitad orientada a objetos del lenguaje y las colecciones de la biblioteca: clases y herencia, interfaces, genéricos, delegados, lambdas y eventos, iteradores, `List`, `Dictionary`, `Queue`, `Stack` y `StringBuilder`, y una reserva de objetos genérica, la forma habitual en que un juego reutiliza sus balas y chispas. Se comportan como en .NET, con unos pocos límites que se indican donde aparecen. Cuándo se libera cada objeto es el tema del [capítulo 7](07-memory.es.md).

Los programas están en [examples/ch06-classes/](examples/ch06-classes/). Algunos se compilan con `-Wno-alloc`, que silencia los avisos sobre la memoria que un programa corto nunca libera.

## Contenido

- [Clases y herencia](#clases-y-herencia)
- [Interfaces](#interfaces)
- [Genéricos](#genéricos)
- [Delegados y lambdas](#delegados-y-lambdas)
- [Eventos](#eventos)
- [Iteradores](#iteradores)
- [Colecciones](#colecciones)
  - [List](#list)
  - [Dictionary, Queue y Stack](#dictionary-queue-y-stack)
  - [StringBuilder](#stringbuilder)
- [Una reserva genérica](#una-reserva-genérica)
- [Lo que cuestan las llamadas](#lo-que-cuestan-las-llamadas)

## Clases y herencia

Las clases tienen herencia simple, constructores con `: base(...)` y `: this(...)`, `virtual`, `override`, `abstract`, `sealed` y `new`, miembros estáticos y constructores estáticos, campos `const` y `readonly`, y tipos anidados. De [classes.cs](examples/ch06-classes/classes.cs):

```csharp
abstract class Entity
{
    static int created;
    public static int Created => created;

    public int X { get; protected set; }

    protected Entity(int x)
    {
        X = x;
        created++;
    }

    public abstract string Name { get; }
    public virtual void Update() { }
    public override string ToString() => $"{Name} at {X}";
}

class Bat : Entity
{
    public Bat(int x) : base(x) { }
    public override string Name => "bat";
    public override void Update() => X -= 4;
    public override string ToString() => base.ToString() + " (flying)";
}
```

Un array o un `List` de `Entity` guarda referencias, y cada llamada a `Update` ejecuta el método de la clase propia del objeto:

```text
slime at 299
bat at 496 (flying)
slime hit, health 2
as Bat: True   type: Slime   made: 2
Unhandled exception. System.InvalidCastException: Unable to cast object of type
'Slime' to type 'Bat'.
Press any key to continue
```

`is` y `as` comprueban la clase; un `as` que falla da `null` (el `True` de arriba es `bat == null`), y una conversión que falla termina el programa con el mensaje de las últimas líneas. `GetType().Name` y `typeof(T).Name` dan el nombre de un tipo, que es toda la reflexión que hay.

## Interfaces

Una clase implementa cualquier número de interfaces, de forma implícita o explícita (`int IHittable.Health => ...`), y las interfaces pueden ser genéricas. No se admiten métodos con cuerpo en una interfaz.

```csharp
interface IHittable
{
    int Health { get; }
    void Hit(int damage);
}
// ...
foreach (Entity e in entities)
    if (e is IHittable target)
    {
        target.Hit(1);
        Console.WriteLine($"{e.Name} hit, health {target.Health}");
    }
```

## Genéricos

Las clases, structs, interfaces y métodos pueden ser genéricos, con las restricciones `class`, `struct`, `new()`, una interfaz o una clase base, y los argumentos de tipo de los métodos se deducen. v32csharp escribe código separado para cada tipo con el que se usa un genérico, así que `List<int>` y `List<string>` son dos trozos de código. Cada uno tiene sus propios campos estáticos, como en .NET.

```csharp
static T Largest<T>(List<T> items) where T : IComparable<T>
{
    T best = items[0];
    foreach (T item in items)
        if (item.CompareTo(best) > 0) best = item;
    return best;
}
```

## Delegados y lambdas

Funcionan los tipos de delegado declarados, `Action`, `Func`, `Predicate` y `Comparison`, con grupos de métodos estáticos y de instancia y lambdas que capturan locales y parámetros. Una lambda captura la **variable**, no su valor en ese momento, exactamente como en C#: un bucle `for` comparte una sola variable, mientras que cada vuelta de un `foreach` tiene la suya. [events.cs](examples/ch06-classes/events.cs):

```csharp
int bonus = 100;
Func<int, int> add = score => score + bonus;
bonus = 500;
Console.WriteLine($"captured variable, not value: {add(1)}");

var later = new List<Func<int>>();
for (int i = 0; i < 3; i++) later.Add(() => i);
foreach (int n in new[] { 7, 8 }) later.Add(() => n);
foreach (Func<int> f in later) Console.Write($"{f()} ");
```

```text
method group: 42
captured variable, not value: 501
3 3 3 7 8
```

Un delegado es un valor, no un objeto: no se puede guardar en un `object` ni pasar a `v32.Delete`.

## Eventos

Un campo `event` admite `+=`, `-=` y `?.Invoke(...)`, y tiene cualquier número de controladores. Para quitar uno más tarde, guárdalo en una variable: una segunda lambda con el mismo texto es un delegado distinto.

```csharp
class Door
{
    public event Action<string> Opened;
    public void Open(string who) => Opened?.Invoke(who);
}
// ...
Action<string> count = who => openings++;
door.Opened += count;
door.Opened += who => Console.WriteLine($"{who} opened the door");
door.Open("Ada");
door.Opened -= count;
door.Open("Grace");
```

```text
Ada opened the door
Grace opened the door
counted 1
```

No se admiten descriptores `add` y `remove` propios. Añadir o quitar controladores reserva memoria en cuanto hay más de uno ([capítulo 7](07-memory.es.md#qué-reserva-memoria)), así que suscríbete cuando empieza una escena, no en cada fotograma.

## Iteradores

Un método que devuelve `IEnumerator<T>` o `IEnumerable<T>` puede usar `yield return` y `yield break`, y lo recorre `foreach`, o lo avanzas tú con `MoveNext()` y `Current`. Sus parámetros y locales viven en un objeto creado en la llamada, y los pasos no reservan nada.

```csharp
static IEnumerable<int> Squares(int count)
{
    for (int i = 1; i <= count; i++)
        yield return i * i;
}
// ...
foreach (int square in Squares(5)) Console.Write($"{square} ");   // 1 4 9 16 25
```

`yield` no puede usarse dentro de `try` o `using`, en un método de un struct, en una lambda ni en una propiedad, y un iterador no tiene `Dispose()` ni `Reset()`. El [capítulo 8](08-game-loop-and-scenes.es.md) usa los iteradores como guiones que esperan un número de fotogramas entre pasos.

## Colecciones

[collections.cs](examples/ch06-classes/collections.cs) las usa:

```text
apple:3 sword:50 shield:60
apple:3 shield:60 sword:50
largest shield:60   cheap: 1
coin=4 map=1
no gem (0); or: -1
red then blue; popped 2, 1 left
a List changed inside its foreach: 1,2,1,2
Unhandled exception. System.Collections.Generic.KeyNotFoundException: The given
key was not present in the dictionary.
Press any key to continue
```

### List

`List<T>` tiene `Add`, `AddRange`, `Insert`, `Remove`, `RemoveAt`, `RemoveAll`, `RemoveRange`, `Clear`, `Contains`, `IndexOf`, `Find`, `FindAll`, `FindIndex`, `FindLast`, `Exists`, `TrueForAll`, `ForEach`, `ConvertAll`, `Sort`, `Reverse`, `GetRange`, `ToArray` e inicializadores de colección.

```csharp
var shop = new List<Item> { new Item("sword", 50), new Item("apple", 3) };
shop.Add(new Item("shield", 60));
shop.Sort();                                             // Item implements IComparable<Item>
shop.Sort((a, b) => string.Compare(a.Name, b.Name));     // or give a Comparison<T>
```

Dos límites difieren de .NET:

- Un `List<T>` no es un `IEnumerable<T>`: `foreach` funciona con él, pero no puede pasarse donde se pide un `IEnumerable<T>`. Donde necesites uno, como en un método tuyo con un parámetro `IEnumerable<T>`, pasa un iterador. `string.Join` sí admite cualquier `List<T>`.
- Cambiar una lista dentro de su propio `foreach` no lanza nada. El bucle ve el nuevo `Count` y sigue, y por eso el ejemplo termina con `1,2,1,2`. Recorre con un índice, hacia atrás cuando quites elementos.

### Dictionary, Queue y Stack

`Dictionary<TKey, TValue>` tiene el indexador, `Add`, `Remove`, `ContainsKey`, `TryGetValue`, `GetValueOrDefault`, `Keys`, `Values`, `foreach` sobre `KeyValuePair` e inicializadores `["key"] = value`. Enumera en orden de inserción mientras no se haya quitado nada, y cambiarlo dentro de su `foreach` lanza una excepción, como en .NET. `Queue<T>` y `Stack<T>` tienen los métodos habituales, `TryDequeue` y `TryPop` incluidos.

```csharp
var bag = new Dictionary<string, int> { ["coin"] = 3, ["key"] = 1 };
bag["coin"]++;
if (!bag.TryGetValue("gem", out int gems))
    Console.WriteLine($"no gem ({gems}); or: {bag.GetValueOrDefault("gem", -1)}");
```

### StringBuilder

`System.Text.StringBuilder` tiene `Append`, `AppendLine`, `Insert`, `Remove`, `Replace` (caracteres o cadenas), `Clear`, el indexador y `Length`. Para construir una cadena en muchos pasos, úsalo en lugar de `+=`, que deja atrás todas las cadenas intermedias ([capítulo 7](07-memory.es.md#qué-reserva-memoria)).

## Una reserva genérica

Un juego que crea y suelta objetos en cada fotograma paga por cada uno. Una reserva los crea todos durante la carga y los reparte una y otra vez. Esta, de [pool.cs](examples/ch06-classes/pool.cs), sirve para cualquier clase que tenga un indicador `Alive`:

```csharp
interface IPoolable
{
    bool Alive { get; set; }
}

class Pool<T> where T : class, IPoolable, new()
{
    readonly T[] items;
    public int Used { get; private set; }

    public Pool(int size)
    {
        items = new T[size];
        for (int i = 0; i < size; i++) items[i] = new T();
    }

    public int Size => items.Length;
    public T this[int i] => items[i];

    public T Take()
    {
        foreach (T item in items)
            if (!item.Alive)
            {
                item.Alive = true;
                Used++;
                return item;
            }
        return null;
    }

    public void Return(T item)
    {
        item.Alive = false;
        Used--;
    }
}
```

El programa lanza dos chispas por fotograma, mueve las vivas y devuelve las que caen fuera de la pantalla:

```csharp
for (int i = 0; i < sparks.Size; i++)
{
    Spark s = sparks[i];
    if (!s.Alive) continue;
    s.X += s.Dx;
    s.Y += s.Dy;
    s.Dy += 0.15f;
    if (s.Y > 360) sparks.Return(s);
    else Video.FillRect((int)s.X, (int)s.Y, 6, 6, s.Color);
}
```

![pool.cs: 118 de 120 chispas en uso, y ninguna palabra añadida al montón](images/ch06-pool.png)

La segunda línea de la pantalla es `v32.HeapUsed()` comparado con su valor en el segundo fotograma. Se queda en 0 mientras el programa se ejecuta. El tope lo eliges tú: cuando la reserva está vacía, `Take` devuelve `null` y el juego no crea ninguna chispa en ese fotograma.

## Lo que cuestan las llamadas

Un fotograma tiene 250.000 ciclos, así que las llamadas son baratas, pero no todas iguales. [calls.cs](examples/ch06-classes/calls.cs) llama mil veces de cada manera a un método que suma 1:

```text
static method      10 cycles
instance method    12 cycles
virtual method     15 cycles
interface method   67 cycles
delegate           13 cycles
```

Una llamada virtual cuesta poco más que una normal. Una llamada a través de una interfaz tiene que buscar primero la tabla de la clase, y cuesta varias veces más: está bien para el `Update` de una escena, y conviene evitarla en un bucle sobre cientos de partículas, donde una clase base abstracta hace el mismo trabajo.

---

← [5. C# en Vircon32](05-csharp-on-vircon32.es.md) · [Índice](README.es.md) · [7. Memoria](07-memory.es.md) →
