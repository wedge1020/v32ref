[English](05-csharp-on-vircon32.md) | [Español](05-csharp-on-vircon32.es.md) | **Français**

# 5. Le C# sur Vircon32

Ce chapitre présente le C# dont vous aurez besoin pour le reste de la série, ainsi que les points où v32csharp diffère de .NET parce que le programme s'exécute sur une console 32 bits sans système d'exploitation et qu'il est compilé en passant par le C. Si vous connaissez le C# par Unity, MonoGame ou un cours, l'essentiel est ce que vous attendez. Les classes, les génériques, les délégués et les collections sont au [chapitre 6](06-classes-and-collections.fr.md), et la mémoire au [chapitre 7](07-memory.fr.md).

Les programmes sont dans [examples/ch05-language/](examples/ch05-language/). Ils affichent ce qu'ils constatent sur l'écran texte de la console, et les sorties ci-dessous viennent de ces exécutions.

La liste complète de ce qui fonctionne et de ce qui ne fonctionne pas est `docs/SUBSET.md` dans le paquet v32csharp.

## Sommaire

- [Programmes et espaces de noms](#programmes-et-espaces-de-noms)
- [Types](#types)
  - [Entiers](#entiers)
  - [Virgule flottante](#virgule-flottante)
- [Chaînes](#chaînes)
- [Énumérations](#énumérations)
- [Structures et boxing](#structures-et-boxing)
- [Propriétés](#propriétés)
- [Motifs et expressions switch](#motifs-et-expressions-switch)
- [Méthodes](#méthodes)
- [Tableaux](#tableaux)
- [Le préprocesseur](#le-préprocesseur)
- [Erreurs d'exécution](#erreurs-dexécution)
- [Ce qui est laissé de côté](#ce-qui-est-laissé-de-côté)
- [Différences à garder en tête](#différences-à-garder-en-tête)

## Programmes et espaces de noms

Un programme est un ou plusieurs fichiers `.cs` avec un `static void Main()` ou `static int Main()` dans une classe. Les instructions de niveau supérieur ne sont pas acceptées. `using`, `using static`, les espaces de noms et les espaces de noms imbriqués fonctionnent comme en C#, et les fichiers d'un programme sont donnés ensemble sur la ligne de commande ([chapitre 4](04-the-build-pipeline.fr.md)). La bibliothèque est dans `System`, `System.Collections.Generic`, `System.Text` et `Vircon32`.

```csharp
using System;
using static System.Math;
using Game.Parts;

namespace Game.Parts
{
    static class Info { public static string Text = "from Game.Parts"; }
}
```

Quand `Main` se termine, un programme qui a utilisé l'écran texte affiche `Press any key to continue` et attend. Un jeu ne se termine pas : il boucle, en dessinant une image à la fois ([chapitre 8](08-game-loop-and-scenes.fr.md)).

## Types

La console n'a qu'une taille de case mémoire, le mot de 32 bits, si bien que chaque petit type en occupe un entier.

| C# | Sur Vircon32 |
|---|---|
| `int`, `uint` | un mot, comme en C# |
| `short`, `ushort`, `byte`, `sbyte`, `char` | un mot chacun ; les valeurs rebouclent toujours dans l'intervalle du type |
| `bool` | un mot |
| `long`, `ulong` | 64 bits en deux mots, plus lents que `int` |
| `float` | un mot |
| `double` | un mot : **la même chose que `float`** |
| `decimal` | absent |
| `string`, `object`, tableaux, classes | des références, d'un mot, vers quelque chose qui est sur le tas |

`sizeof` compte des mots, pas des octets : `sizeof(int)` et `sizeof(char)` valent 1, `sizeof(long)` vaut 2.

### Entiers

[types.cs](examples/ch05-language/types.cs) affiche :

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

L'arithmétique reboucle, y compris dans `checked`, qui est accepté et ne fait rien. La division entière par zéro lève `DivideByZeroException`, comme en .NET.

### Virgule flottante

Un `double` a ici 32 bits, environ 7 chiffres significatifs. Le code qui écrit `double` se compile et s'exécute, avec la précision de `float` : `1.0 / 3` vaut `0.33333334`, et `16777217.0` ne se distingue pas de `16777216`. Les flottants s'affichent sous la forme du texte le plus court qui se relit comme la même valeur.

Pour les positions et les vitesses, `float` convient. Pour les scores, les compteurs et les cases d'une grille, utilisez `int` : il est exact.

> [!WARNING]
> Diviser un `float` par zéro pendant que le programme tourne ne donne **pas** l'infini. La console lève son erreur de division, le programme s'arrête sur l'écran d'erreur du BIOS, et aucun `catch` ne la voit. Testez le diviseur quand il peut être nul, par exemple en normalisant un vecteur de longueur 0. Une constante comme `1f / 0`, calculée à la traduction du programme, vaut `Infinity` comme en .NET.

## Chaînes

Les chaînes sont des références immuables vers des unités de code UTF-16, d'un mot chacune : une chaîne de N caractères occupe donc environ N mots. Les méthodes habituelles sont là, `==` compare le texte, et l'interpolation accepte l'alignement et les formats. [text.cs](examples/ch05-language/text.cs) :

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

`string.Format` et la forme `{0}` de `Console.WriteLine` exigent une chaîne de format constante. `StringBuilder` est dans `System.Text`. Le coût d'une chaîne, et le moment où il faut la libérer, sont au [chapitre 7](07-memory.fr.md#ce-qui-alloue).

## Énumérations

Les énumérations ont des valeurs explicites et un type de base si vous le demandez. `ToString()` donne le nom, une valeur sans nom s'affiche comme son nombre, et `HasFlag` teste un indicateur. Une combinaison d'indicateurs s'affiche aussi comme son nombre : .NET écrirait `Red, Blue` là où v32csharp écrit `3`.

```csharp
[Flags]
enum Keys : byte { None = 0, Red = 1, Blue = 2 }
// ...
Direction d = Direction.Down;
Console.WriteLine($"{d} {(int)d} {(Direction)7}");     // Down 2 7
Keys held = Keys.Red | Keys.Blue;
Console.WriteLine($"{held} {held.HasFlag(Keys.Blue)}"); // 3 True
```

## Structures et boxing

Un `struct` est une valeur : l'affecter ou le passer copie ses champs, un tableau de structures les range les uns à la suite des autres, et cela ne coûte rien sur le tas. En ranger un dans un `object`, ou dans une variable d'interface, en met une copie en boîte sur le tas (boxing). Comme en C#, l'élément d'une `List` de structures est une copie, donc `list[0].X = 7` est une erreur.

[values.cs](examples/ch05-language/values.cs) :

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

Les structures peuvent avoir des constructeurs, des méthodes, des propriétés et des opérateurs, et une structure sans `Equals` ni `GetHashCode` propres sert quand même de clé de `Dictionary`, comparée par son contenu.

## Propriétés

Les propriétés automatiques (`{ get; set; }`, `{ get; private set; }`, avec initialiseurs), celles à corps d'expression, les accesseurs `get`/`set` complets et les indexeurs fonctionnent. Un accesseur `init` est accepté et se comporte comme `set` : v32csharp ne vous empêche pas de l'affecter plus tard. Les initialiseurs d'objet fonctionnent.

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

## Motifs et expressions switch

`is` et `switch` acceptent les motifs de type, les constantes, `null`, `not`, `and`, `or`, les motifs relationnels, `var`, les éléments ignorés et les gardes `when`. Ils fonctionnent aussi sur un `object` : une constante correspond à une valeur de même type et de même valeur, et un test de type qui n'a pas besoin de variable est le seul nom du type, comme `Direction` :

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

Pour `-3, 12, "key", Direction.Up, Direction.Left, null, 2.5f`, elle répond :

```text
a debt
the number 12
the text key
up
some other way
nothing
something else
```

Une instruction `switch` fonctionne sur les entiers, les énumérations, les caractères, les chaînes et les objets, avec les mêmes motifs (`case int n when n > 100:`) et avec `goto case` et `goto default`.

## Méthodes

La surcharge, les paramètres `ref` et `out` (`out var x`, `out _`), les tableaux `params`, les paramètres facultatifs et les arguments nommés fonctionnent, et les arguments sont évalués de gauche à droite. [methods.cs](examples/ch05-language/methods.cs) :

```csharp
Extra.Swap(ref x, ref y);
Extra.Divide(17, 5, out int q, out var r);
Console.WriteLine($"sum {Extra.Sum(1, 2, 3)} {Extra.Sum()}   damage {Extra.Damage(10)} {Extra.Damage(10, bonus: 5)}");
```

```text
swap 2 1   17 / 5 = 3 rest 2
sum 6 0   damage 8 13
```

Comme en C#, une méthode, une propriété ou une lambda qui renvoie une valeur doit en renvoyer une sur tous les chemins. Pour une méthode `Sign` avec `if (x > 0) return 1; else if (x < 0) return -1;` et rien après, v32csharp (`20261224-dev` ou plus récent) dit :

```text
r.cs:1: error: Sign: not every way through it returns a value (int)
```

Il n'y a pas encore de fonctions locales : écrivez une méthode statique privée, ou une lambda gardée dans un `Func`.

## Tableaux

`T[]`, `T[,]` et les tableaux de tableaux `T[][]` fonctionnent, avec `Length`, `Rank`, `GetLength(d)` et `GetUpperBound(d)`. `Array.Sort`, `Reverse`, `IndexOf`, `Fill`, `Resize`, `Copy`, `Find` et d'autres méthodes d'`Array` sont là. Pas les trois dimensions.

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

Chaque indice est vérifié. `times[times.Length]` termine le programme ainsi :

```text
Unhandled exception. System.IndexOutOfRangeException: Index was outside the boun
ds of the array.
Press any key to continue
```

`--no-bounds-check` retire les vérifications quand le jeu fonctionne ([chapitre 16](16-debugging-and-performance.fr.md)).

## Le préprocesseur

`#if`, `#elif`, `#else`, `#endif`, `#define`, `#undef`, `#region`, `#error` et `#warning` fonctionnent, et `-DNAME` définit un symbole depuis la ligne de commande. v32csharp définit toujours `V32CSHARP` et `VIRCON32`, plus `V32CSHARP_MALLOC`, `V32CSHARP_ARENA` ou `V32CSHARP_GC` selon le mode mémoire, et `V32CSHARP_EXCEPTIONS` avec `--exceptions`. Un même fichier peut ainsi contenir les parties qui diffèrent entre la console et un PC :

```csharp
#if V32CSHARP
using Vircon32;
#endif
```

Les lignes comme `#title`, `#texture` et `#sound` ne sont pas du C# : elles décrivent la cartouche ([chapitre 4](04-the-build-pipeline.fr.md)).

## Erreurs d'exécution

Les exceptions sont désactivées sauf si vous compilez avec `--exceptions` ([chapitre 15](15-saves-and-errors.fr.md)). Sans cette option, un `throw`, ou une vérification qui échoue (indice, null, division entière par zéro, conversion), arrête le programme et affiche le message, comme ci-dessus. `finally` et `using` s'exécutent toujours sur les sorties normales d'un bloc.

## Ce qui est laissé de côté

Chacune de ces constructions est une erreur quand v32csharp traduit le programme. La syntaxe du second tableau n'est pas reconnue : le message est donc une erreur de syntaxe à cette ligne. [leftout.cs](examples/ch05-language/leftout.cs) est un fichier fait pour échouer :

```sh
$ v32csharp leftout.cs -o obj/leftout.vbin
leftout.cs:6: error: System.Linq (LINQ) is not supported: use loops, or List's Find, FindAll, ConvertAll and Sort
leftout.cs:13: error: tuples are not supported: use a struct, or out parameters
leftout.cs:14: error: local functions are not supported yet: use a private static method, or a lambda (Func<...>)
```

Il signale d'abord ces trois-là ; `int?`, `dynamic` et `decimal`, aussi présents dans le fichier, sont signalés une fois les précédents retirés.

| Vous avez écrit | v32csharp dit | Écrivez plutôt |
|---|---|---|
| `int? best` | `nullable value types (int?) are not supported: use a flag beside the value, or a class` | un `bool` à côté de la valeur, ou une valeur qui veut dire « aucune », comme -1 |
| `var p = (3, "gold");` | `tuples are not supported: use a struct, or out parameters` | un `struct` |
| `using System.Linq;` | `System.Linq (LINQ) is not supported: use loops, or List's Find, FindAll, ConvertAll and Sort` | des boucles, les méthodes de `List`, un itérateur |
| `numbers.Where(...)` | `int[] has no member named Where` | `Array.FindAll` |
| `from x in a select x` | `query expressions (LINQ) are not supported: use a loop, or List's Find, FindAll, ConvertAll and Sort` | une boucle |
| `int Twice(int x) => x * 2;` dans une méthode | `local functions are not supported yet: use a private static method, or a lambda (Func<...>)` | une méthode statique privée |
| `async`, `await` | `async is not supported (Vircon32 has one thread: do the work a little each frame)` | une machine à états ou `yield` ([chapitre 8](08-game-loop-and-scenes.fr.md)) |
| `lock (x)` | `'lock' is not supported` | rien : il n'y a qu'un fil d'exécution |
| `dynamic d` | `dynamic is not supported (there is no run-time binding)` | le type, ou une interface |
| `record R(int A);` | `records are not supported: use a class or a struct` | une classe ou une structure |
| `class C(int a)` | `primary constructors are not supported` | un constructeur |
| `new { X = 1 }` | `anonymous types (new { ... }) are not supported` | une classe ou une structure |
| `decimal price` | `decimal is not supported: use float or double` | des centimes en `int`, ou `float` |
| `unsafe` | `'unsafe' is not supported` | `v32.Peek`, `v32.Poke`, `[Native]` ([chapitre 16](16-debugging-and-performance.fr.md)) |
| un corps de méthode dans une interface | `default interface methods are not supported` | une classe de base abstraite |
| `~C()` | `finalizers (~C) are not supported` | `Dispose()` et `v32.Delete` |
| `new int[2, 2, 2]` | `arrays of rank 3 are not supported` | un seul tableau et `z * w * h + y * w + x` |
| `event E { add {} remove {} }` | `custom event accessors are not supported` | un champ `event` ordinaire |
| `typeof(int).GetMethods()` | `System.Type has no member named GetMethods` | seuls `Name` et `FullName` existent |
| `try` / `catch` | `try/catch needs exceptions, which are off: compile with --exceptions` | `--exceptions` |
| des instructions hors d'une classe | `top-level statements are not supported: put them in static void Main()` | `Main` |

| Syntaxe | Écrivez plutôt |
|---|---|
| `List<int> l = new();` | `new List<int>()`, ou `var l = new List<int>();` |
| `int[] a = [1, 2, 3];` | `int[] a = { 1, 2, 3 };` |
| `a[1..3]`, `a[^1]` | `Array.Copy`, `a[a.Length - 1]` |
| `s is { Length: 2 }`, `a is [1]` | `s != null && s.Length == 2` |
| `required`, chaînes brutes `"""` | un paramètre du constructeur ; `@"..."` |
| `null!` | retirez le `!` (`string?` est accepté) |
| méthodes d'extension (`this int x`) | une méthode statique appelée par sa classe : la déclaration est acceptée, mais `3.Twice()` donne `int has no member named Twice` |

## Différences à garder en tête

| | .NET | v32csharp |
|---|---|---|
| `double` | 64 bits | 32 bits, comme `float` |
| Division d'un `float` par zéro à l'exécution | infini ou NaN | la console s'arrête sur son écran d'erreur |
| `ToString()` d'une énumération d'indicateurs | `Red, Blue` | `3` |
| Libération de la mémoire | un ramasse-miettes | vous choisissez : [chapitre 7](07-memory.fr.md) |
| Exceptions | toujours actives | désactivées sauf avec `--exceptions` |
| Accesseurs `init` | affectables seulement à la construction | se comportent comme `set` |
| `private`, `readonly` | imposés par le compilateur | acceptés, non vérifiés : du code que .NET refuse se compile |
| Une locale lue avant d'être affectée | erreur de compilation | non vérifié |
| `char` | 2 octets | un mot |
| Console texte | un terminal | un écran de 80x24 dessiné par-dessus l'image |
| `Console.ReadLine` | le clavier | un clavier v32kbd ou un clavier à l'écran ([chapitre 10](10-input.fr.md)) |

---

← [4. La chaîne de compilation](04-the-build-pipeline.fr.md) · [Index](README.fr.md) · [6. Classes et collections](06-classes-and-collections.fr.md) →
