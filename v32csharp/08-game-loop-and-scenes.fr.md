[English](08-game-loop-and-scenes.md) | [Español](08-game-loop-and-scenes.es.md) | **Français**

# 8. Boucle de jeu et scènes

Un jeu est une boucle qui s'exécute 60 fois par seconde. Dans Unity ou MonoGame, cette boucle appartient au moteur, qui appelle vos `Update` et `Draw` ; sur Vircon32 la boucle est la vôtre, écrite dans `Main`. Ce chapitre traite de la boucle, de la façon de découper un jeu en scènes derrière une interface, de l'usage d'un itérateur comme script, de la quantité de travail qui tient dans une trame et de la façon de la mesurer. Les exemples sont dans [examples/ch08-loop/](examples/ch08-loop/).

## Sommaire

- [La plus petite boucle](#la-plus-petite-boucle)
- [Ce que fait EndFrame](#ce-que-fait-endframe)
- [Le temps se compte en trames](#le-temps-se-compte-en-trames)
- [Mettre à jour, puis dessiner](#mettre-à-jour-puis-dessiner)
- [Scènes](#scènes)
- [Des scripts avec yield](#des-scripts-avec-yield)
- [Le budget de cycles](#le-budget-de-cycles)
- [Mesurer avec v32sim](#mesurer-avec-v32sim)
- [Rendre une trame moins coûteuse](#rendre-une-trame-moins-coûteuse)

## La plus petite boucle

[smallest.cs](examples/ch08-loop/smallest.cs) fait traverser l'écran à un carré :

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

`Main` ne se termine jamais. Un jeu de console n'a pas de fenêtre à fermer : il tourne jusqu'à ce qu'on éteigne ou réinitialise la machine. Si `Main` se termine, le programme est fini (un programme qui a utilisé la console texte affiche alors « Press any key to continue » et attend).

## Ce que fait EndFrame

`Time.EndFrame()` marque la fin d'une trame. Il attend que la console commence la suivante, un soixantième de seconde après le début de la précédente. Une boucle avec un seul `EndFrame` tourne donc exactement 60 fois par seconde, tant que chaque tour tient dans une trame. Au passage il affiche le texte de `Console.Write`, si le programme s'en sert, et fait avancer d'une trame la musique [V32SYNTH](11-sound.fr.md#la-musique-en-notes--tone-et-synth).

Entre deux appels, chaque appel de dessin va directement au GPU, qui dessine dans l'image dans l'ordre de vos instructions : ce qui est dessiné plus tard est au-dessus.

Un tour qui prend plus d'une trame ne fait pas planter le jeu. La console montre ce qui est dessiné quand le soixantième s'achève, la boucle finit dans la trame suivante, et `EndFrame` attend celle d'après. Le jeu tourne à 30 trames par seconde, et une image à moitié dessinée peut clignoter.

`Time.Wait(frames)` attend plusieurs trames d'un coup. Il convient à un écran titre ou à un programme d'essai ; une boucle de jeu qui l'appelle cesse de lire la manette et d'animer pendant tout ce temps.

## Le temps se compte en trames

Il n'y a pas de `deltaTime` : une trame dure 1/60 s, toujours. Les vitesses sont en pixels par trame, et les minuteries sont des nombres de trames :

```csharp
_framesLeft = Seconds * 60;
...
return --_framesLeft == 0 ? Scenes.Over : this;             // every frame of play
...
Video.Print(530, 8, $"TIME {(_framesLeft + 59) / 60}");     // seconds left, rounded up
```

Tout ce qui clignote ou s'anime relève du même calcul. `_frames / 30 % 2 == 0` est vrai pendant une demi-seconde et faux pendant la suivante. `Time.FrameCounter()` donne le nombre de trames depuis la mise sous tension de la console, pour quand vous n'avez pas de compteur à vous.

Les nombres aléatoires viennent de `System.Random`, comme dans .NET. `new Random()` part de l'horloge et des compteurs de la console, donc chaque exécution diffère. `new Random(1)` donne toujours les mêmes nombres, ce qu'il vous faut pendant les essais.

## Mettre à jour, puis dessiner

Gardez séparées les deux moitiés d'une trame. La **mise à jour** lit les manettes, déplace les choses et décide de ce qui s'est passé ; elle ne dessine rien. Le **dessin** efface l'écran et dessine l'état tel qu'il est ; il ne change rien. Une pause est alors une mise à jour qui revient tôt pendant que le dessin continue, et quand une trame est trop lente vous savez quelle moitié examiner.

## Scènes

Un jeu, c'est un écran titre, puis la partie, puis un écran de fin, puis de nouveau le titre. Donnez à chacun sa classe derrière une même interface. [scenes.cs](examples/ch08-loop/scenes.cs) est un petit jeu d'attrape construit ainsi :

```csharp
interface IScene
{
    void Enter();
    IScene Update();        // returns the scene of the next frame
    void Draw();
}
```

`Enter` prépare la scène, `Update` renvoie la scène de la trame suivante (`this` pour rester) et `Draw` dessine. Le programme principal tout entier est la boucle qui respecte ce contrat :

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

Les scènes sont créées une fois et conservées :

```csharp
static class Scenes
{
    public static readonly TitleScene Title = new TitleScene();
    public static readonly PlayScene Play = new PlayScene();
    public static readonly OverScene Over = new OverScene();
}
```

Un `new PlayScene()` à chaque START serait normal en .NET, où le ramasse-miettes récupère l'ancienne. v32csharp ne ramasse rien sans qu'on le demande ([chapitre 7](07-memory.fr.md)), l'exemple réutilise donc trois objets, et `Enter` remet à zéro ce qu'exige une nouvelle partie. Un état qui doit survivre à une partie, comme le meilleur score, est simplement un champ que `Enter` ne remet pas à zéro.

La mise à jour de la scène de jeu montre la forme habituelle : la pause d'abord, puis le mouvement, puis les règles, puis la décision sur la scène suivante.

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

![Un carré jaune et un carré cyan sur fond noir, SCORE 0 en haut à gauche, TIME 9 en haut à droite et PAUSED au milieu](images/ch08-scenes.png)

Le texte construit à chaque trame avec `$"SCORE {Score}"` ne coûte pas de mémoire : une chaîne interpolée passée directement à `Video.Print` vit dans une zone temporaire. Cela vaut pour `Video.Print`, pas pour une méthode à vous : une chaîne passée à `Text.Center`, qui centre une ligne, est une chaîne ordinaire qui reste tant qu'on ne la libère pas. L'écran de fin crée donc ses deux lignes une seule fois, à l'entrée :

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

## Des scripts avec yield

Une scène cinématique est une liste de choses qui arrivent les unes après les autres sur de nombreuses trames : marcher jusque-là, attendre, dire une réplique, attendre, sauter deux fois. Écrite en machine à états, c'est un `switch` avec un cas par étape. Écrite en itérateur, elle se lit de haut en bas, comme les coroutines de Unity. [cutscene.cs](examples/ch08-loop/cutscene.cs) contient ce script :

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

Chaque nombre est le nombre de trames à attendre avant l'étape suivante. Aucun moteur ne l'exécute, le programme a donc un petit exécuteur :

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

La boucle du jeu continue d'appeler `Update` une fois par trame et de dessiner, le reste du jeu reste donc vivant pendant la scène. `Skip` exécute d'un coup toutes les étapes restantes : comme le script déplace lui-même les acteurs, le sauter les laisse exactement là où les aurait laissés son déroulement.

Appeler `Meeting(stage)` alloue un objet qui contient les variables locales de la méthode ; les étapes n'allouent rien. Avec le mode par défaut, `--alloc=malloc`, l'exécuteur le libère avec `v32.Delete`, et le nombre en haut de l'écran montre que cela fonctionne : le tas contient 16450 mots pendant l'exécution du script et 16438 ensuite. (L'essentiel est la zone temporaire des chaînes.)

`yield` ne peut pas figurer dans un `try` ou un `using`, dans une méthode de struct ni dans une lambda, et les itérateurs n'ont pas de `Dispose()` ni de `Reset()` à eux.

## Le budget de cycles

Dans une trame, le CPU dispose de **250 000 cycles** (15 millions par seconde, divisés par 60). Le GPU a son propre budget de pixels. Une trame qui demande plus que l'un ou l'autre est en retard.

`Time.CycleCounter()` renvoie les cycles dépensés depuis le début de la trame courante, la différence de deux lectures est donc le coût de ce qui se trouve entre elles. [budget.cs](examples/ch08-loop/budget.cs) fait chacune de plusieurs choses 100 fois et retranche le coût de la boucle vide :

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

![Un tableau de cycles : un tour de boucle vide 7, une addition entière 4, un appel de méthode 14, un appel par interface 69, FillRect 154, Print de dix caractères 508, Print d'une chaîne interpolée 1423](images/ch08-budget.png)

Les résultats, pour la cartouche ordinaire et pour sa jumelle optimisée :

| Travail | Cycles, à chaque fois | Optimisé |
|---|---|---|
| un tour vide d'une boucle `for` | 7 | 5 |
| `sum += i` (`int`) | 4 | 4 |
| `f = f * 1.01f + 1` (`float`) | 6 | 4 |
| un appel de méthode | 14 | 6 |
| un appel virtuel | 17 | 17 |
| un appel par interface | 69 | 70 |
| `Video.DrawRegionAt` | 15 | 9 |
| `Video.FillRect` | 154 | 74 |
| `Video.Print` de 10 caractères | 508 | 315 |
| `Video.Print` de `$"SCORE {i}"` | 1423 | 1228 |

L'arithmétique et le dessin d'une région sont bon marché, et les `float` coûtent à peu près autant que les entiers. Construire une chaîne est ce qui coûte cher dans cette liste. Un appel par interface coûte plus qu'un appel virtuel, ce qui compte dans une boucle sur des milliers d'objets et pas du tout pour trois scènes.

## Mesurer avec v32sim

`v32sim` exécute une cartouche sans fenêtre, plus vite que le temps réel, et rend compte de chaque trame. `--frame-stats=FILE` écrit une ligne par trame dans un fichier CSV et affiche un résumé :

```sh
v32sim -r -q --fast --max-frames=900 --input='START@30-31,RIGHT@40-100' \
    --frame-stats=fs.csv --frame-stats-top=0 bin/scenes.v32
```

```text
[frame-stats] 900 frames (first 0 skipped), csv fs.csv
[frame-stats] cpu: mean 1.16%  p95 1.37%  max 3.14%  frames at 100%: 0
[frame-stats] gpu: mean 5.78%  p95 5.85%  max 5.85%  frames at 100%: 0
```

`--input` maintient des boutons de manette sur des trames données, le script joue donc la partie ([chapitre 10](10-input.fr.md#tester-sans-manette)). La valeur à surveiller est `frames at 100%` : chacune de ces trames était en retard. Dans le CSV, la colonne `end` indique `w` pour une trame finie à temps et `b` pour une qui ne l'est pas. Pour voir quelles fonctions prennent le temps, compilez avec `v32csharp -g` et ajoutez `--profile-by=function --profile-top=10` ([chapitre 16](16-debugging-and-performance.fr.md)).

## Rendre une trame moins coûteuse

Mesurez d'abord, puis :

1. **Faites-en moins par trame.** Ce qui ne change pas à chaque trame (une table, une carte convertie sous une autre forme, une chaîne à afficher) peut être fait une fois, quand cela change.
2. **Dessinez moins.** Ne dessinez que ce qui est à l'écran ; pour les cartes de tuiles, utilisez [`Video.DrawTiles`](09-graphics.fr.md#cartes-de-tuiles).
3. **Utilisez la jumelle optimisée**, `bin/nameOpt.v32`, que le script de construction produit avec v32opt.
4. **Désactivez les contrôles de tableaux** une fois le jeu au point : `--no-bounds-check`.

---

← [7. Mémoire](07-memory.fr.md) · [Index](README.fr.md) · [9. Graphismes](09-graphics.fr.md) →
