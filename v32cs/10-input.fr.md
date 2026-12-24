[English](10-input.md) | [Español](10-input.es.md) | **Français**

# 10. Entrées

La console possède quatre ports de manette. Chaque manette a une croix directionnelle et sept boutons : A, B, X, Y, L, R et START. Il n'y a pas de souris ni de `Keyboard.GetState()`. Ce chapitre couvre la lecture des boutons, les compteurs qui se cachent derrière, le jeu à plusieurs, la répétition de touche, les tests sans manette et le clavier. Les exemples sont dans [examples/ch10-input/](examples/ch10-input/).

![Deux rangées de onze cases de boutons étiquetées de Left à Start, avec Up et A allumés sur la manette 1 et L et Start sur la manette 2 ; les manettes 3 et 4 indiquent not connected](images/ch10-pads.png)

## Sommaire

- [Maintenu, appuyé, relâché](#maintenu-appuyé-relâché)
- [Les compteurs](#les-compteurs)
- [Plusieurs joueurs](#plusieurs-joueurs)
- [Répétition de touche](#répétition-de-touche)
- [Charger un bouton](#charger-un-bouton)
- [Tester sans manette](#tester-sans-manette)
- [Le clavier](#le-clavier)

## Maintenu, appuyé, relâché

`Button` est une énumération : `Left`, `Right`, `Up`, `Down`, `A`, `B`, `X`, `Y`, `L`, `R`, `Start`. Trois méthodes de `Gamepad` répondent à trois questions différentes à son sujet :

| Méthode | Vrai | À utiliser pour |
|---|---|---|
| `IsHeld(b)` | à chaque trame où le bouton est enfoncé | se déplacer, accélérer, tirer en continu |
| `IsPressed(b)` | seulement à la trame où il s'enfonce | sauter, mettre en pause, choisir dans un menu |
| `IsReleased(b)` | seulement à la trame où il remonte | lâcher un tir chargé, écourter un saut |

```csharp
if (Gamepad.IsHeld(Button.Left)) x -= 4;
if (Gamepad.IsPressed(Button.Start)) paused = !paused;
```

Avec `IsHeld` à la deuxième ligne, le jeu se mettrait en pause et reprendrait soixante fois par seconde tant que START est enfoncé. Vous n'avez pas à retenir l'état de la trame précédente comme dans MonoGame : la console compte pour vous, et chaque méthode peut être appelée autant de fois que vous voulez dans une trame avec la même réponse. (Un jeu en retard peut manquer un appui d'une seule trame ; un appui humain en dure plusieurs.)

Chaque direction est un bouton à part, le mouvement tient donc en quatre `if`. Maintenir une diagonale déplace dans les deux sens à la fois, environ 1,4 fois plus vite qu'en ligne droite ; là où cela compte, multipliez les deux pas par 0,7071.

## Les compteurs

Derrière les trois méthodes, la console tient un nombre par bouton. C'est le nombre de trames depuis lesquelles le bouton est enfoncé (1, 2, 3, ...) ou, quand il est relevé, l'opposé du nombre de trames depuis qu'il a été lâché. `Gamepad.Left()`, `Right()`, `Up()`, `Down()`, `ButtonA()`, `ButtonB()`, `ButtonX()`, `ButtonY()`, `ButtonL()`, `ButtonR()` et `ButtonStart()` les renvoient. `IsHeld` signifie « supérieur à 0 », `IsPressed` « égal à 1 » et `IsReleased` « égal à -1 ».

[pads.cs](examples/ch10-input/pads.cs) dessine sous chaque bouton enfoncé une barre aussi longue que la durée de l'appui. Aucune méthode ne prend un `Button` pour renvoyer son compteur, il en écrit donc une avec une expression switch :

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

Il étiquette les cases avec `b.ToString()`, le nom de la valeur de l'énumération. Passé directement à `Video.Print`, ce texte n'occupe pas de mémoire ([chapitre 7](07-memory.fr.md)).

## Plusieurs joueurs

`Gamepad.Select(port)` choisit la manette que lisent tous les appels suivants, de 0 à 3. La manette 0 est sélectionnée au départ. La sélection reste, un jeu à deux sélectionne donc avant de lire chacun :

```csharp
Gamepad.Select(port);                   // everything below reads this gamepad
Video.Print(10, top, $"PAD {port + 1}");
if (!Gamepad.IsConnected())
{
    Video.Print(100, top, "not connected");
    return;
}
```

Une manette branchée n'est pas un joueur tant que le jeu ne le dit pas. Décidez quels ports peuvent mettre en pause, et lesquels peuvent rejoindre : une seconde manette posée par terre ne devrait pas mettre en pause une partie à un joueur.

## Répétition de touche

Un menu doit avancer d'une ligne par appui, et continuer tant que la direction est maintenue, comme un clavier qui répète. Avec le compteur, c'est une seule expression. [repeat.cs](examples/ch10-input/repeat.cs) :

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

Un pas à l'appui, une pause d'un tiers de seconde, puis dix pas par seconde.

## Charger un bouton

Pour un tir d'autant plus fort qu'on maintient A longtemps, tirez au relâchement. À cette trame le compteur vaut déjà -1, gardez-le donc tant que le bouton est enfoncé :

```csharp
if (Gamepad.IsHeld(Button.A)) charge = Gamepad.ButtonA();
if (Gamepad.IsReleased(Button.A)) shot = charge;      // the counter is -1 by now
```

## Tester sans manette

`v32sim` peut maintenir des boutons sur les trames de votre choix, une commande joue ainsi la partie de la même façon à chaque fois. `--input` est la manette 1 et `--input2` la manette 2. Un script est une liste de `BUTTON@FIRST-LAST` (ou `@FRAME` pour une seule trame), avec les noms `LEFT RIGHT UP DOWN A B X Y L R START`, et `+` en maintient plusieurs à la fois :

```sh
v32sim -r -q --fast --max-frames=200 \
    --input='RIGHT@20-25,A+UP@60-199' --input2='B@40-41,START@90-199,L@100-130' \
    --screenshot-at=129 --screenshot-file=pads.png bin/pads.v32
```

Cette commande a produit l'image du début de ce chapitre. Deux appuis demandent un intervalle entre eux : `A@10-11,A@20-21` fait deux appuis, `A@10-21` en fait un.

## Le clavier

`Console.ReadLine()` fonctionne, et attend une ligne comme dans .NET. [keyboard.cs](examples/ch10-input/keyboard.cs) :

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

Les touches viennent d'un **clavier v32kbd**, qui se branche sur un port de manette : le port 2, celui de la troisième manette, sauf si le programme est construit avec `--kbd-port=N` (0 pour aucun clavier). Sans lui, la manette 1 tape sur un clavier dessiné à l'écran : la croix déplace, A tape, START est Entrée. Dans v32sim, `--v32kbd` émule le clavier et `--kbd-input` lui fournit le texte :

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

`ReadLine` ne revient pas avant Entrée, et rien d'autre du programme ne s'exécute entre-temps. Cela convient à un programme en mode texte ou à une saisie de meilleur score qui a son propre écran, pas au milieu d'une scène d'action.

---

← [9. Graphismes](09-graphics.fr.md) · [Index](README.fr.md) · [11. Son](11-sound.fr.md) →
