[English](15-saves-and-errors.md) | [Español](15-saves-and-errors.es.md) | **Français**

# 15. Sauvegardes et erreurs

Un jeu doit réussir deux choses qui ne se voient pas tant que tout va bien : conserver quelque chose quand la console est éteinte, et bien se comporter quand quelque chose tourne mal. Ce chapitre traite de la carte mémoire avec `#saveid` et `MemoryCard`, de ce que font par défaut `throw` et les vérifications à l'exécution, de `try`, `catch` et `finally` avec `--exceptions`, et de `using` avec `IDisposable`. Les programmes sont dans [examples/ch15-saves/](examples/ch15-saves/).

![Le programme de sauvegarde après une partie : meilleur 3, parties 1, records enregistrés](images/ch15-saved.png)

## Sommaire

- [La carte mémoire](#la-carte-mémoire)
  - [À qui est la carte](#à-qui-est-la-carte)
  - [Enregistrer et charger](#enregistrer-et-charger)
  - [Quand cela échoue](#quand-cela-échoue)
  - [Concevoir un fichier de sauvegarde](#concevoir-un-fichier-de-sauvegarde)
  - [Tester les sauvegardes sans personne](#tester-les-sauvegardes-sans-personne)
- [Quand quelque chose tourne mal](#quand-quelque-chose-tourne-mal)
  - [Les vérifications à l'exécution](#les-vérifications-à-lexécution)
  - [null](#null)
  - [finally et using sans exceptions](#finally-et-using-sans-exceptions)
- [Les exceptions](#les-exceptions)
  - [try, catch et finally](#try-catch-et-finally)
  - [Ce qu'elles coûtent](#ce-quelles-coûtent)
  - [Quand les activer](#quand-les-activer)
- [using et IDisposable](#using-et-idisposable)

## La carte mémoire

Une console Vircon32 a un emplacement pour une carte mémoire : 256K mots qui conservent leur contenu. Il n'y a pas de système de fichiers à ouvrir avec `FileStream`. L'espace de noms `Vircon32` a une classe statique, `MemoryCard`, qui y garde jusqu'à 16 fichiers nommés, chacun étant un tableau d'`int` ou un texte.

### À qui est la carte

Une carte appartient à un seul jeu. Le jeu nomme ses données avec une ligne de cartouche :

```csharp
#saveid "v32cs ch15 save"
```

Sans `#saveid`, c'est le `#title` qui sert, et sans lui, le nom du fichier. Seuls les 20 premiers caractères comptent. Donnez un `#saveid` à tout jeu qui enregistre, et gardez-le d'une version à l'autre : si vous le changez, la carte de chaque joueur devient la carte d'un autre jeu.

`MemoryCard.State()` dit ce qu'il y a dans l'emplacement :

| `CardState` | L'emplacement contient | `Save` | `Load` |
|---|---|---|---|
| `None` | aucune carte | `false` | `null` |
| `Blank` | une carte vide | écrit, et la carte devient celle de ce jeu | `null` : il n'y a pas de fichiers |
| `Ready` | une carte de ce jeu | écrit | lit |
| `Foreign` | la carte d'un autre jeu | `false` : elle n'est jamais écrite | `null` |

### Enregistrer et charger

| Membre | Ce qu'il fait |
|---|---|
| `Save(name, int[] data)` | écrit un fichier, à la place de celui du même nom ; `true` quand il est sur la carte |
| `Load(name)` | un nouvel `int[]` avec les mots du fichier, ou `null` |
| `SaveText(name, string)`, `LoadText(name)` | la même chose pour du texte |
| `Exists(name)`, `Delete(name)` | si ce fichier existe ; le supprimer |
| `FreeWords()` | les mots encore libres |
| `State()`, `IsConnected()`, `Error()` | ce qu'il y a dans l'emplacement ; pourquoi le dernier `Save` ou `Load` a échoué |

Un nom a de 1 à 24 caractères. Un fichier prend 3 mots de plus que ses données. `Save` relit le fichier et le compare : `true` veut donc dire que les données sont là.

Rien dans `MemoryCard` ne lève d'exception. L'absence de carte ou de fichier est une réponse ordinaire, à tester.

[save.cs](examples/ch15-saves/save.cs) est un petit programme autour d'un meilleur score. Ce que le jeu conserve est une classe qui sait se lire et s'écrire elle-même :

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

La boucle principale enregistre quand une partie se termine :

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

`Load` renvoie un nouveau tableau : avec `--alloc=malloc`, le programme le supprime une fois les valeurs prises ([chapitre 7](07-memory.fr.md)). `Save` reçoit à chaque fois le même tableau `file` : enregistrer n'alloue rien qui reste.

Enregistrez quand il s'est passé quelque chose qui mérite d'être gardé, un nouveau record ou la fin d'un niveau, et non à chaque trame.

### Quand cela échoue

Après un `false` de `Save` ou `SaveText`, ou un `null` de `Load` ou `LoadText`, `MemoryCard.Error()` dit pourquoi :

| `CardError` | Signification |
|---|---|
| `NoCard` | il n'y a pas de carte |
| `Foreign` | la carte appartient à un autre jeu |
| `BadName` | le nom est vide ou dépasse 24 caractères |
| `Full` | plus de place sur la carte, ou elle a déjà 16 fichiers |
| `NoMemory` | pas assez de RAM pour construire le fichier |
| `NotKept` | ce qui a été écrit n'y était pas à la relecture |
| `NoFile` | `Load` : pas de tel fichier, ou pas du genre demandé |

`Records` transforme la raison en phrase avec une expression switch dont les branches sont des littéraux de chaîne : l'afficher n'alloue rien.

```csharp
private static string Why(CardError error) => error switch
{
    CardError.NoCard => "No card: nothing was kept",
    CardError.Foreign => "Another game's card: not written",
    CardError.Full => "The card is full",
    _ => "The card could not be used",
};
```

### Concevoir un fichier de sauvegarde

- **Vérifiez avant d'utiliser.** `Records.Load` ne change `Best` et `Games` que si le fichier a la bonne longueur et que sa somme de contrôle concorde. Une carte abîmée ne laisse jamais la moitié d'un record dans le jeu. Une somme de contrôle attrape aussi un score modifié à la main.
- **Mettez la version dans le nom.** `RECORDS1` contient trois mots. Si une version ultérieure en garde davantage, elle écrit `RECORDS2` et ne lit `RECORDS1` que pour reprendre les anciens nombres.
- **Vérifiez les nombres qui vont indexer un tableau.** Un numéro de niveau chargé valant 700 arrête le jeu à sa première utilisation comme indice.
- **N'insistez jamais.** Un joueur sans carte, ou avec la carte d'un autre jeu, doit pouvoir jouer quand même. Dites que rien ne sera conservé, et continuez.

### Tester les sauvegardes sans personne

v32sim accepte une carte avec `-M` et la réécrit quand il s'arrête. Une carte vierge, ce sont les huit caractères `V32-MEMC` et un mégaoctet de zéros :

```sh
{ printf 'V32-MEMC'; head -c 1048576 /dev/zero; } > card.memc
v32sim -r -q --fast --max-frames=200 -M card.memc --input='A@10,A@20,A@30,B@40' \
       --screenshot-at=90 --screenshot-file=first.png bin/save.v32
v32sim -r -q --fast --max-frames=80 -M card.memc \
       --screenshot-at=60 --screenshot-file=second.png bin/save.v32
```

La première exécution marque trois points et termine la partie, et affiche `Records saved`. La seconde commence par `Records loaded` avec un record de 3. Une exécution sans `-M` affiche `No card: nothing will be kept`. Changer un mot du fichier dans `card.memc` avec un éditeur hexadécimal donne `The records are damaged: starting again`. Avec une carte enregistrée par un autre programme, le jeu commence par `Another game's card: nothing will be kept`, et dit `Another game's card: not written` à la fin d'une partie.

## Quand quelque chose tourne mal

### Les vérifications à l'exécution

Par défaut, v32csharp a les exceptions **désactivées**. Un `throw`, ou une vérification qui échoue, arrête le programme et affiche ce que .NET afficherait :

```text
Unhandled exception. System.IndexOutOfRangeException: Index was outside the boun
ds of the array.
Press any key to continue
```

L'écran de la console fait 80 caractères de large : les longs messages sont coupés. Voici quelques-uns des messages, chacun issu d'une exécution réelle :

| L'erreur | L'exception affichée |
|---|---|
| `a[3]` dans un tableau de 3 | `System.IndexOutOfRangeException: Index was outside the bounds of the array.` |
| `s.Length` avec `s` une chaîne nulle | `System.NullReferenceException: Object reference not set to an instance of an object.` |
| `5 / z` avec `z` valant 0 | `System.DivideByZeroException: Attempted to divide by zero.` |
| `(int)o` avec une chaîne dans `o` | `System.InvalidCastException: Unable to cast object of type 'System.String' to type 'System.Int32'.` |
| `queue.Dequeue()` sur une file vide | `System.InvalidOperationException: Queue empty.` |
| `dict[3]` sans cette clé | `System.Collections.Generic.KeyNotFoundException: The given key was not present in the dictionary.` |
| `list[0]` sur une liste vide | `System.ArgumentOutOfRangeException: Index was out of range. Must be non-negative and less than the size of the collection.` |
| `int.Parse("x")` | `System.FormatException: Input string was not in a correct format.` |
| `throw new InvalidOperationException("The door is locked")` | `System.InvalidOperationException: The door is locked` |

C'est ce qu'il faut à un jeu en cours d'écriture : il s'arrête là où est le bogue. Le message n'a pas de numéro de ligne ; le [chapitre 16](16-debugging-and-performance.fr.md#trouver-où-il-sest-arrêté) montre comment obtenir la chaîne des appels avec v32sim. `--no-bounds-check` retire les vérifications de tableaux, après quoi un mauvais indice lit ou écrit ce qui se trouve à cette adresse.

### null

> [!WARNING]
> Toutes les utilisations de `null` ne sont pas détectées, sauf si vous construisez avec `--null-checks`. La console a de la mémoire ordinaire à l'adresse 0 : le matériel n'arrête donc pas un programme qui y va.

Sans l'option, une **chaîne** nulle et un appel à travers une **interface** nulle sont signalés, mais les cas suivants continuent en silence :

| Avec une référence nulle | Sans `--null-checks` |
|---|---|
| lire ou écrire un champ | lit ou écrit la mémoire près de l'adresse 0 |
| appeler une méthode | l'exécute, avec `this` nul |
| appeler une méthode virtuelle | peut ne rien faire du tout |
| `Length` d'un tableau | donne 0 |
| appeler un délégué | le programme s'arrête sans message |

Avec `--null-checks`, chacun de ces cas lève `NullReferenceException`. Construisez ainsi pendant le développement ; le [chapitre 16](16-debugging-and-performance.fr.md#ce-que-coûtent-les-vérifications) mesure ce que cela coûte.

### finally et using sans exceptions

Les blocs `finally` et `using` fonctionnent dans les deux modes sur les sorties normales d'un bloc : atteindre sa fin, `return`, `break` et `continue`. Sans `--exceptions`, une vérification qui échoue termine le programme là où il est, et rien n'est déroulé. [errors.cs](examples/ch15-saves/errors.cs) montre les deux :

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

![L'écran de la console : les lignes de finally et de close, life 0 à 2, puis l'IndexOutOfRangeException non gérée en rouge](images/ch15-panic.png)

`close intro` est affiché, et `finally: halved 10` avant lui. `close level` ne l'est jamais : le programme s'est arrêté avec `level` encore ouvert. Sur une console, cela n'a pas d'importance, puisque rien ne survit au programme hormis la carte mémoire, et qu'une sauvegarde est complète quand `Save` revient.

## Les exceptions

`try` et `catch` demandent `--exceptions`. Sans l'option, ils ne se traduisent pas ([notry.cs](examples/ch15-saves/notry.cs)) :

```text
notry.cs:13: error: try/catch needs exceptions, which are off: compile with --exceptions
notry.cs:13: note: without --exceptions, throw stops the program with its message; finally and using still work
```

### try, catch et finally

Avec l'option, ils fonctionnent comme en C# : `catch` par type, filtres `when`, `finally` à la sortie, `throw;` pour faire suivre une exception, et vos propres classes d'exception. [exceptions.cs](examples/ch15-saves/exceptions.cs) lit les lignes d'un niveau, qui peuvent être fausses de plusieurs façons :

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

Sa sortie pour le deuxième et le dernier des cinq niveaux :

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

`done]` vient avant le message : `using` libère l'objet `Loading` quand l'exception quitte `Count`, avant que le `catch` s'exécute. Le programme journalise ensuite une exception, la fait suivre avec `throw;`, la rattrape avec un filtre, et termine en en levant une que personne n'attrape :

```text
logged: LevelException
caught again: line 1
Unhandled exception. LevelException: nobody catches this one
Press any key to continue
```

Une exception est un objet, créé par `new`, de même que les chaînes de son message. Un jeu qui lève et attrape souvent doit être construit avec `--alloc=gc`, ou supprimer l'exception quand il a fini avec elle ([chapitre 7](07-memory.fr.md)).

### Ce qu'elles coûtent

[cost.cs](examples/ch15-saves/cost.cs) appelle 100 fois chacune de quatre méthodes d'une ligne et divise les cycles :

```text
a plain method           32 cycles a call
try ... finally          59 cycles a call
try ... catch            55 cycles a call
throw and catch         728 cycles a call
```

Un `try` qui n'attrape rien coûte quelques dizaines de cycles ; une levée coûte autant que de nombreux appels, surtout pour créer et supprimer l'objet exception. Sans `--exceptions`, la méthode avec `finally` prend 37 cycles. Une trame en a 250 000 : rien de tout cela ne compte dans du code exécuté quelques fois par trame. Cela compte dans une boucle sur toutes les tuiles.

### Quand les activer

La plupart des jeux n'en ont pas besoin. Un bogue doit arrêter le programme pour que vous le voyiez, et une entrée incorrecte se teste mieux : `int.TryParse`, `dict.TryGetValue`, `MemoryCard.Exists`. Activez-les pour du code qui se remet réellement d'erreurs qu'il ne peut pas tester à l'avance, comme un lecteur de niveaux en texte écrits par les joueurs, ou le portage d'un code qui les utilise déjà.

## using et IDisposable

Une classe qui implémente `IDisposable` peut servir dans une instruction ou une déclaration `using`, et `Dispose()` est appelée à la sortie, avec ou sans exceptions :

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

`Dispose()` ne libère pas la mémoire de l'objet : c'est le rôle de `v32.Delete(obj)`, qui appelle d'abord `Dispose()` lui-même ([chapitre 7](07-memory.fr.md)). `using` sert à ce qui doit être défait : un canal sonore à arrêter, une couleur de dessin à remettre, une sélection à restaurer.

---

← [14. Tutoriel : un scroller](14-tutorial-scroller.fr.md) · [Index](README.fr.md) · [16. Débogage et performances](16-debugging-and-performance.fr.md) →
