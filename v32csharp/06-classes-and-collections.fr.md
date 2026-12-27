[English](06-classes-and-collections.md) | [Español](06-classes-and-collections.es.md) | **Français**

# 6. Classes et collections

Ce chapitre couvre la moitié orientée objet du langage et les collections de la bibliothèque : les classes et l'héritage, les interfaces, les génériques, les délégués, les lambdas et les événements, les itérateurs, `List`, `Dictionary`, `Queue`, `Stack` et `StringBuilder`, ainsi qu'une réserve d'objets générique, la façon habituelle dont un jeu réutilise ses balles et ses étincelles. Ils se comportent comme en .NET, avec quelques limites signalées là où elles se présentent. Le moment où chaque objet est libéré est le sujet du [chapitre 7](07-memory.fr.md).

Les programmes sont dans [examples/ch06-classes/](examples/ch06-classes/). Certains sont compilés avec `-Wno-alloc`, qui fait taire les avertissements sur la mémoire qu'un programme court ne libère jamais.

## Sommaire

- [Classes et héritage](#classes-et-héritage)
- [Interfaces](#interfaces)
- [Génériques](#génériques)
- [Délégués et lambdas](#délégués-et-lambdas)
- [Événements](#événements)
- [Itérateurs](#itérateurs)
- [Collections](#collections)
  - [List](#list)
  - [Dictionary, Queue et Stack](#dictionary-queue-et-stack)
  - [StringBuilder](#stringbuilder)
- [Une réserve générique](#une-réserve-générique)
- [Ce que coûtent les appels](#ce-que-coûtent-les-appels)

## Classes et héritage

Les classes ont l'héritage simple, les constructeurs avec `: base(...)` et `: this(...)`, `virtual`, `override`, `abstract`, `sealed` et `new`, les membres statiques et les constructeurs statiques, les champs `const` et `readonly`, et les types imbriqués. Tiré de [classes.cs](examples/ch06-classes/classes.cs) :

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

Un tableau ou une `List` d'`Entity` contient des références, et chaque appel d'`Update` exécute la méthode de la classe propre à l'objet :

```text
slime at 299
bat at 496 (flying)
slime hit, health 2
as Bat: True   type: Slime   made: 2
Unhandled exception. System.InvalidCastException: Unable to cast object of type
'Slime' to type 'Bat'.
Press any key to continue
```

`is` et `as` testent la classe ; un `as` qui échoue donne `null` (le `True` ci-dessus est `bat == null`), et une conversion qui échoue termine le programme avec le message des dernières lignes. `GetType().Name` et `typeof(T).Name` donnent le nom d'un type, ce qui est toute la réflexion disponible.

## Interfaces

Une classe implémente un nombre quelconque d'interfaces, implicitement ou explicitement (`int IHittable.Health => ...`), et les interfaces peuvent être génériques. Les méthodes avec un corps dans une interface ne sont pas prises en charge.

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

## Génériques

Les classes, les structures, les interfaces et les méthodes peuvent être génériques, avec les contraintes `class`, `struct`, `new()`, une interface ou une classe de base, et les arguments de type des méthodes sont déduits. v32csharp écrit un code distinct pour chaque type avec lequel un générique est utilisé : `List<int>` et `List<string>` sont donc deux morceaux de code. Chacun a ses propres champs statiques, comme en .NET.

```csharp
static T Largest<T>(List<T> items) where T : IComparable<T>
{
    T best = items[0];
    foreach (T item in items)
        if (item.CompareTo(best) > 0) best = item;
    return best;
}
```

## Délégués et lambdas

Les types de délégués déclarés, `Action`, `Func`, `Predicate` et `Comparison` fonctionnent, avec les groupes de méthodes statiques et d'instance et les lambdas qui capturent des variables locales et des paramètres. Une lambda capture la **variable**, pas sa valeur à ce moment-là, exactement comme en C# : une boucle `for` partage une seule variable, alors que chaque tour d'un `foreach` a la sienne. [events.cs](examples/ch06-classes/events.cs) :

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

Un délégué est une valeur, pas un objet : on ne peut ni le ranger dans un `object` ni le passer à `v32.Delete`.

## Événements

Un champ `event` accepte `+=`, `-=` et `?.Invoke(...)`, et contient un nombre quelconque de gestionnaires. Pour en retirer un plus tard, gardez-le dans une variable : une seconde lambda au même texte est un délégué différent.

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

Les accesseurs `add` et `remove` personnalisés ne sont pas pris en charge. Ajouter ou retirer des gestionnaires alloue dès qu'il y en a plus d'un ([chapitre 7](07-memory.fr.md#ce-qui-alloue)) : abonnez-vous au début d'une scène, pas à chaque image.

## Itérateurs

Une méthode qui renvoie `IEnumerator<T>` ou `IEnumerable<T>` peut utiliser `yield return` et `yield break`, et `foreach` la parcourt, ou vous l'avancez vous-même avec `MoveNext()` et `Current`. Ses paramètres et ses variables locales vivent dans un objet créé à l'appel, et les pas n'allouent rien.

```csharp
static IEnumerable<int> Squares(int count)
{
    for (int i = 1; i <= count; i++)
        yield return i * i;
}
// ...
foreach (int square in Squares(5)) Console.Write($"{square} ");   // 1 4 9 16 25
```

`yield` ne peut pas être utilisé dans un `try` ou un `using`, dans la méthode d'une structure, dans une lambda ni dans une propriété, et un itérateur n'a ni `Dispose()` ni `Reset()`. Le [chapitre 8](08-game-loop-and-scenes.fr.md) utilise les itérateurs comme des scripts qui attendent un nombre d'images entre deux étapes.

## Collections

[collections.cs](examples/ch06-classes/collections.cs) les utilise :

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

`List<T>` a `Add`, `AddRange`, `Insert`, `Remove`, `RemoveAt`, `RemoveAll`, `RemoveRange`, `Clear`, `Contains`, `IndexOf`, `Find`, `FindAll`, `FindIndex`, `FindLast`, `Exists`, `TrueForAll`, `ForEach`, `ConvertAll`, `Sort`, `Reverse`, `GetRange`, `ToArray` et les initialiseurs de collection.

```csharp
var shop = new List<Item> { new Item("sword", 50), new Item("apple", 3) };
shop.Add(new Item("shield", 60));
shop.Sort();                                             // Item implements IComparable<Item>
shop.Sort((a, b) => string.Compare(a.Name, b.Name));     // or give a Comparison<T>
```

Deux limites diffèrent de .NET :

- Une `List<T>` n'est pas un `IEnumerable<T>` : `foreach` fonctionne dessus, mais on ne peut pas la passer là où un `IEnumerable<T>` est demandé. Là où il en faut un, par exemple pour une méthode à vous avec un paramètre `IEnumerable<T>`, passez un itérateur. `string.Join`, lui, accepte toute `List<T>`.
- Modifier une liste à l'intérieur de son propre `foreach` ne lève rien. La boucle voit le nouveau `Count` et continue, et c'est pourquoi l'exemple se termine par `1,2,1,2`. Parcourez avec un indice, à rebours quand vous retirez des éléments.

### Dictionary, Queue et Stack

`Dictionary<TKey, TValue>` a l'indexeur, `Add`, `Remove`, `ContainsKey`, `TryGetValue`, `GetValueOrDefault`, `Keys`, `Values`, `foreach` sur `KeyValuePair` et les initialiseurs `["key"] = value`. Il énumère dans l'ordre d'insertion tant que rien n'a été retiré, et le modifier pendant son `foreach` lève une exception, comme en .NET. `Queue<T>` et `Stack<T>` ont les méthodes habituelles, `TryDequeue` et `TryPop` comprises.

```csharp
var bag = new Dictionary<string, int> { ["coin"] = 3, ["key"] = 1 };
bag["coin"]++;
if (!bag.TryGetValue("gem", out int gems))
    Console.WriteLine($"no gem ({gems}); or: {bag.GetValueOrDefault("gem", -1)}");
```

### StringBuilder

`System.Text.StringBuilder` a `Append`, `AppendLine`, `Insert`, `Remove`, `Replace` (des caractères ou des chaînes), `Clear`, l'indexeur et `Length`. Pour construire une chaîne en plusieurs étapes, utilisez-le plutôt que `+=`, qui laisse derrière lui toutes les chaînes intermédiaires ([chapitre 7](07-memory.fr.md#ce-qui-alloue)).

## Une réserve générique

Un jeu qui crée et abandonne des objets à chaque image paie pour chacun. Une réserve les crée tous pendant le chargement et les redistribue indéfiniment. Celle-ci, tirée de [pool.cs](examples/ch06-classes/pool.cs), convient à toute classe qui a un indicateur `Alive` :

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

Le programme lance deux étincelles par image, déplace celles qui sont vivantes et rend celles qui tombent hors de l'écran :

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

![pool.cs : 118 étincelles sur 120 en service, et aucun mot ajouté au tas](images/ch06-pool.png)

La deuxième ligne à l'écran est `v32.HeapUsed()` comparé à sa valeur à la deuxième image. Elle reste à 0 pendant que le programme tourne. C'est vous qui fixez le plafond : quand la réserve est vide, `Take` renvoie `null` et le jeu ne crée pas d'étincelle à cette image.

## Ce que coûtent les appels

Une image dispose de 250 000 cycles : les appels sont donc bon marché, mais pas tous égaux. [calls.cs](examples/ch06-classes/calls.cs) appelle mille fois de chaque manière une méthode qui ajoute 1 :

```text
static method      10 cycles
instance method    12 cycles
virtual method     15 cycles
interface method   67 cycles
delegate           13 cycles
```

Un appel virtuel coûte à peine plus qu'un appel ordinaire. Un appel à travers une interface doit d'abord chercher la table de la classe, et coûte plusieurs fois plus : c'est très bien pour l'`Update` d'une scène, mais à éviter dans une boucle sur des centaines de particules, où une classe de base abstraite fait le même travail.

---

← [5. Le C# sur Vircon32](05-csharp-on-vircon32.fr.md) · [Index](README.fr.md) · [7. Mémoire](07-memory.fr.md) →
