[English](13-tutorial-snake.md) | [Español](13-tutorial-snake.es.md) | **Français**

# 13. Tutoriel : Snake

Le deuxième jeu : un Snake sur une grille, avec des pommes qui rendent le serpent plus long et plus rapide, un ordinateur qui joue une démonstration, une pause et un tableau des meilleurs scores avec trois initiales, conservé sur la carte mémoire. Pong parlait de mouvement en fractions de pixel ; Snake parle de données : une file pour le corps, une grille, un petit type valeur pour une case et un tableau qui doit survivre à l'extinction de la console.

Les règles et les nombres sont ceux du Snake des séries [V32BASIC](../V32BASIC/11-tutorial-snake.fr.md) et [v32cc](../v32cc/11-tutorial-snake.fr.md). Les sources se trouvent dans [examples/snake/](examples/snake/README.fr.md).

![SNAKE en grandes lettres vertes, le menu PLAY et DEMO avec une pomme à côté de PLAY, un tableau de cinq meilleurs scores et la ligne NO MEMORY CARD: SCORES WILL NOT BE SAVED](images/ch13-title.png)

## Sommaire

- [La conception](#la-conception)
- [Les ressources](#les-ressources)
- [Étape 1 : un serpent qui se dirige](#étape-1--un-serpent-qui-se-dirige)
  - [Une case et une direction](#une-case-et-une-direction)
  - [Le corps comme une file](#le-corps-comme-une-file)
  - [Une file de virages](#une-file-de-virages)
  - [Dessiner le serpent](#dessiner-le-serpent)
- [Étape 2 : pommes, croissance et vitesse](#étape-2--pommes-croissance-et-vitesse)
  - [La grille d'occupation](#la-grille-doccupation)
  - [Placer une pomme équitablement](#placer-une-pomme-équitablement)
- [Étape 3 : le jeu complet](#étape-3--le-jeu-complet)
  - [Les états](#les-états)
  - [Le joueur ordinateur](#le-joueur-ordinateur)
  - [Le tableau des meilleurs scores](#le-tableau-des-meilleurs-scores)
  - [La saisie du nom](#la-saisie-du-nom)
  - [La carte mémoire](#la-carte-mémoire)
- [Tester la carte sans humain](#tester-la-carte-sans-humain)
- [Ce qu'il alloue](#ce-quil-alloue)
- [Ce qu'il coûte](#ce-quil-coûte)
- [Compilez et lancez](#compilez-et-lancez)
- [Idées pour aller plus loin](#idées-pour-aller-plus-loin)

## La conception

Le plateau mesure 32 x 17 cases de 20 x 20 pixels : 640 x 340, sous une bande de 20 pixels pour le score. Le serpent avance d'une case à la fois, toutes les quelques images ; la croix directionnelle le fait tourner. Une pomme l'allonge de 3 cases, ajoute 10 points plus le niveau et, une pomme sur deux, l'accélère d'une image, de 12 images par pas (5 pas par seconde) à 5 (12 par seconde). Un mur ou son propre corps le tuent. Un score qui en bat un dans le tableau de cinq demande trois initiales, et le tableau est sauvegardé sur la carte mémoire.

| Type | Ce que c'est |
|---|---|
| `Cell` | un `readonly struct` : une colonne et une ligne |
| `Dir`, `State`, `Ending`, `StepResult`, `CardStatus` | des enums |
| `Board` | une classe statique : la taille de la grille et le dessin |
| `Snake` | le corps, la grille qu'il couvre et les virages en attente |
| `Bot` | le joueur ordinateur |
| `HighScores`, `NameEntry` | le tableau avec son fichier, et les trois lettres |
| `Game` | la machine à états et les règles |

## Les ressources

`make_assets.py` écrit `assets/snake.png`, de 128 x 64, et quatre sons. Chaque image est une case de 20 x 20, dessinée en blanc (la couleur de multiplication la teinte), sauf la pomme, qui est rouge :

| Région | Où | Quoi |
|---|---|---|
| tête | (0, 0)-(19, 19) | tournée vers la droite, avec deux yeux |
| corps | (24, 0)-(43, 19) | un carré arrondi |
| queue | (48, 0)-(67, 19) | la pointe à droite |
| pomme | (72, 0)-(91, 19) | avec ses propres couleurs |
| tête morte | (0, 24)-(19, 43) | les yeux en croix |

Chacune a son point d'ancrage en son milieu : elle est donc dessinée au centre de sa case et tourne autour de ce centre.

## Étape 1 : un serpent qui se dirige

[snake1.cs](examples/snake/snake1.cs) a un serpent qui avance, tourne et grandit quand on appuie sur A. Un mur le fait recommencer.

![Le plateau avec un court serpent allant du vert foncé à la queue au vert clair à la tête, et la ligne D-PAD STEERS A GROWS LENGTH 6](images/ch13-step1.png)

### Une case et une direction

Les quatre directions sont un enum dont l'ordre sert dans les calculs : dans le sens des aiguilles d'une montre à partir de la droite, de sorte que +1 est un virage à droite, +2 un demi-tour, et que la tête est tournée d'un quart de tour pour chacune.

```csharp
enum Dir { Right, Down, Left, Up }
```

Une case, ce sont deux nombres que l'on copie, compare et renvoie, ce qui en fait un struct :

```csharp
readonly struct Cell
{
    public readonly int X, Y;
    public Cell(int x, int y) { X = x; Y = y; }

    public bool Inside => X >= 0 && X < Board.Width && Y >= 0 && Y < Board.Height;

    // the next cell in a direction
    public Cell Toward(Dir d) => d switch
    {
        Dir.Right => new Cell(X + 1, Y),
        Dir.Down => new Cell(X, Y + 1),
        Dir.Left => new Cell(X - 1, Y),
        _ => new Cell(X, Y - 1)
    };
```

Un struct vit là où il est déclaré : `new Cell(…)` n'alloue rien ([chapitre 7](07-memory.fr.md)). `Cell` surcharge aussi `==` et `!=`.

### Le corps comme une file

Un pas ajoute une case à la tête et en retire une à la queue. C'est une file, et `Queue<Cell>` en est une : à l'intérieur, un tampon circulaire qui ne déplace aucun élément quand on en ajoute ou retire un. La queue du serpent est `Peek()`. Une file ne montre pas son élément le plus récent, le serpent conserve donc `Head` lui-même :

```csharp
    void Add(Cell c)
    {
        _body.Enqueue(c);
        Head = c;
    }
```

```csharp
        if (_grow > 0)
            _grow--;
        else
            _body.Dequeue();
        Add(next);
```

Grandir n'est pas une opération à part : un pas qui ne défile rien laisse le serpent plus long d'une case.

### Une file de virages

Le serpent avance toutes les 12 images, mais un joueur peut appuyer sur deux directions pendant ces 12 images : en allant à droite, DOWN puis LEFT, pour revenir une ligne plus bas. Si seul le dernier appui comptait, LEFT l'emporterait, et LEFT est un demi-tour : les deux seraient perdus. Les virages attendent donc dans une seconde file, deux au plus, et chaque nouveau est comparé à la direction que le serpent *aura* :

```csharp
    public bool Turn(Dir d)
    {
        Dir last = _turns.Count > 0 ? _lastAsked : Heading;
        if (d == last || d == Back(last) || _turns.Count >= MaxTurns) return false;
        _turns.Enqueue(d);
        _lastAsked = d;
        return true;
    }
```

Chaque pas prend le virage le plus ancien : `if (_turns.Count > 0) Heading = _turns.Dequeue();`. La croix est lue avec `IsPressed` : maintenir une direction demande un seul virage ([chapitre 10](10-input.fr.md)).

### Dessiner le serpent

`foreach` sur une file va de l'élément le plus ancien au plus récent, c'est-à-dire de la queue à la tête :

```csharp
        foreach (Cell c in _body)
        {
            if (i == 1)
                // the tail points away from the cell in front of it
                Board.DrawTail(tail, Between(c, tail), Color.RGB(40, 150, 90));
            if (i > 0 && i < n - 1)
                Board.DrawBody(c, Color.RGB(40 + 130 * i / n, 150 + 105 * i / n, 90 + 30 * i / n));
            i++;
        }
        Board.DrawHead(Head, Heading, Color.RGB(170, 255, 120));
```

La couleur passe de celle de la queue à celle de la tête en nombres entiers ; multiplier avant de diviser garde la précision. La tête et la queue sont tournées : on fixe un angle, puis on dessine la région pivotée ([chapitre 9](09-graphics.fr.md)) :

```csharp
        Video.SetDrawingAngle((int)facing * QuarterTurn);
        Video.DrawRegionRotatedAt(c.X * CellSize + CellSize / 2, Top + c.Y * CellSize + CellSize / 2);
```

## Étape 2 : pommes, croissance et vitesse

[snake2.cs](examples/snake/snake2.cs) ajoute une classe `Game` avec une pomme, un score, un niveau et l'accélération, et rend le corps solide. Mourir fait toujours recommencer.

![Un serpent de six cases allant à droite après avoir mangé, une nouvelle pomme au-dessus, et SCORE 11, LENGTH 6 et LEVEL 1 dans la bande](images/ch13-step2.png)

La vitesse et le niveau viennent tous deux du nombre de pommes mangées : il n'y a rien d'autre à tenir à jour avec elles :

```csharp
    int Level => _foods / FoodsPerLevel + 1;
    int StepFrames => Math.Max(StepStart - _foods / FoodsPerLevel, StepMin);
```

### La grille d'occupation

La case de devant fait-elle partie du serpent ? La file pourrait répondre en parcourant tout le corps. Un tableau à deux dimensions répond tout de suite :

```csharp
    readonly bool[,] _occupied = new bool[Board.Height, Board.Width];
```

`Add` marque l'élément de la nouvelle tête, et un pas qui défile la queue efface celui de la queue. La file connaît l'ordre des cases, la grille sait lesquelles sont prises. Un cas est subtil :

```csharp
    public bool CanEnter(Cell c)
    {
        if (!c.Inside) return false;
        return !_occupied[c.Y, c.X] || (_grow == 0 && c == _body.Peek());
    }
```

La case où se trouve maintenant la queue sera libre quand la tête y arrivera, car la queue se déplace au même pas, sauf si le serpent grandit. Un serpent qui poursuit sa propre queue dans un carré serré est dans les règles.

### Placer une pomme équitablement

Chaque case libre doit avoir la même chance. Essayer des cases au hasard jusqu'à en trouver une libre prend de plus en plus de temps à mesure que le plateau se remplit. Mieux vaut compter les cases libres, choisir un nombre inférieur à ce total et parcourir le plateau jusqu'à lui :

```csharp
    bool PlaceFood()
    {
        int free = Board.Width * Board.Height - _snake.Length;
        if (free <= 0) return false;
        int n = _random.Next(free);
        for (int y = 0; y < Board.Height; y++)
        {
            for (int x = 0; x < Board.Width; x++)
            {
                if (!_snake.IsTaken(x, y) && n-- == 0)
                {
                    _food = new Cell(x, y);
                    return true;
                }
            }
        }
        return false;
    }
```

La méthode renvoie `false` quand le serpent remplit le plateau, ce qui termine la partie.

## Étape 3 : le jeu complet

[snake.cs](examples/snake/snake.cs) est le jeu terminé. Les étapes 1 et 2 y sont presque telles quelles ; le reste, ce sont les états, le joueur ordinateur, le son, les meilleurs scores et la carte.

![Un serpent de 54 cases serpentant sur le plateau, avec SCORE 259, LENGTH 54 et LEVEL 9](images/ch13-play.png)

### Les états

| État | Ce qui se passe | Mène à |
|---|---|---|
| `Title` | le menu (PLAY, DEMO), le tableau et ce que contient la carte | `Play` avec START ou A |
| `Play` | le jeu, par un humain ou par l'ordinateur | `Paused` avec START, `Dying` en cas de choc |
| `Paused` | le plateau sous un voile sombre | `Play` avec START |
| `Dying` | le serpent mort clignote en rouge pendant 75 images | `Entry`, `GameOver`, ou `Title` après une démonstration |
| `Entry` | trois initiales pour un nouveau meilleur score | `GameOver` |
| `GameOver` | ce qui s'est passé, le score et le tableau | `Title` avec START ou A |

`ChangeState` prépare chaque état, et sait que revenir d'une pause n'est pas une nouvelle partie :

```csharp
            case State.Play:
                if (_state != State.Paused) NewGame();      // a pause is not a new game
                break;
```

Les quatre boutons de la croix et les quatre directions sont deux tableaux parallèles, lus seulement quand un humain joue :

```csharp
        if (!_demo)
            for (int i = 0; i < Buttons.Length; i++)
                if (Gamepad.IsPressed(Buttons[i]) && _snake.Turn(Directions[i]))
                    Sfx.Turn(_random);
```

### Le joueur ordinateur

L'ordinateur de la démonstration regarde un pas en avant : entre aller tout droit, tourner à droite et tourner à gauche, il prend le mouvement qui ne le tue pas et finit le plus près de la pomme, en comptant les cases en largeur et en hauteur.

```csharp
        for (int i = 0; i < 3; i++)
        {
            Dir d = i switch
            {
                0 => snake.Heading,
                1 => Snake.Right(snake.Heading),
                _ => Snake.Left(snake.Heading)
            };
            Cell next = snake.Head.Toward(d);
            if (snake.CanEnter(next) && next.DistanceTo(food) < bestDistance)
            {
                bestDistance = next.DistanceTo(food);
                best = d;
            }
        }
```

Le `<` fait que tout droit, essayé en premier, gagne les égalités. Le choix de l'ordinateur passe par le même `Turn` que celui d'un joueur : il ne peut rien faire qu'un joueur ne pourrait pas. Comme il ne regarde qu'un pas en avant, il finit tôt ou tard dans une impasse, ce qu'on attend d'une démonstration : des parties qui se terminent.

### Le tableau des meilleurs scores

Une entrée est un nom et un score, et le tableau est un array de cinq structs, le meilleur en premier :

```csharp
struct ScoreEntry
{
    public string Name;
    public int Score;
}
```

La place d'un nouveau score est la première entrée qu'il bat (une égalité ne déplace pas un score plus ancien). L'insertion fait descendre d'un rang les entrées suivantes, ce qui copie les structs, et la dernière disparaît :

```csharp
    public void Insert(int place, char[] name, int score)
    {
        v32.Free(_entries[Count - 1].Name);         // the one that falls off the table
        for (int i = Count - 1; i > place; i--)
            _entries[i] = _entries[i - 1];
        _entries[place].Name = new string(name);
        _entries[place].Score = score;
    }
```

`new string(name)` alloue : le nom qui quitte le tableau est donc libéré. Les cinq noms de départ sont des littéraux, que `v32.Free` laisse tranquilles.

Le tableau est affiché avec `Video.Print`. Celui-ci lit sa chaîne sans la garder : ces chaînes interpolées ne coûtent aucune mémoire à libérer. Le format `,5` aligne le score à droite sur cinq colonnes :

```csharp
            Video.Print(264, line, entry.Name);
            Video.Print(366, line, $"{entry.Score,5}");     // right-aligned in 5 columns
```

### La saisie du nom

![NEW HIGH SCORE en or, SCORE 240 PLACE 1 et trois grandes lettres AAA avec une barre dorée sous la première](images/ch13-entry.png)

Les initiales sont un `char[]`, que l'on peut parcourir par le calcul. UP ajoute un et DOWN retire un, et les deux bouclent entre A et Z :

```csharp
        Letters[_cursor] = (char)('A' + (Letters[_cursor] - 'A' + by + 26) % 26);
```

Une lettre continue de changer tant que UP ou DOWN est maintenu, après une courte attente, comme la répétition d'un clavier. `IsPressed` et `IsHeld` ne peuvent pas dire depuis combien de temps un bouton est enfoncé, mais les compteurs bruts le peuvent : `Gamepad.Up()` est le nombre d'images depuis lequel il est maintenu.

```csharp
    static bool Repeats(int framesHeld) =>
        framesHeld == 1 || (framesHeld >= 20 && (framesHeld - 20) % 6 == 0);
```

RIGHT et LEFT se déplacent entre les lettres, A passe à la suivante et termine sur la dernière, et START termine aussitôt.

### La carte mémoire

Le programme nomme ses données sauvegardées en tête :

```csharp
#saveid "v32cs snake"
```

Le tableau va dans un fichier, `SCORES1`, sous forme d'un `int[]` : pour chaque entrée son score et ses trois lettres, puis une somme de contrôle, 21 mots en tout. Si une version ultérieure range le tableau autrement, elle utilise un nouveau nom de fichier et ne lit jamais de travers un ancien. Le [chapitre 15](15-saves-and-errors.fr.md) présente toute la classe `MemoryCard`.

Au démarrage, le jeu lit la carte et décide ce qu'elle est :

```csharp
        switch (MemoryCard.State())
        {
            case CardState.None: Status = CardStatus.None; return;
            case CardState.Blank: Status = CardStatus.Blank; return;
            case CardState.Foreign: Status = CardStatus.Foreign; return;
        }
        if (!MemoryCard.Exists(FileName))
        {
            Status = CardStatus.Blank;              // this game's card, with no table yet
            return;
        }

        Status = CardStatus.Damaged;
        int[] file = MemoryCard.Load(FileName);     // a new array: ours to delete
        if (file == null) return;
        if (file.Length == Words && file[Words - 1] == Checksum(file))
        {
            int k = 0;
            for (int i = 0; i < Count; i++)
            {
                _entries[i].Score = file[k++];
                for (int j = 0; j < NameLength; j++)
                    _letters[j] = (char)file[k++];
                v32.Free(_entries[i].Name);
                _entries[i].Name = new string(_letters);
            }
            Status = CardStatus.Loaded;
        }
        v32.Delete(file);
```

L'écran titre dit ce qu'il en est, avec une expression switch de `CardStatus` vers une phrase. Deux règles méritent d'être reprises dans tout jeu qui sauvegarde :

- **Vérifiez avant d'utiliser.** Le tableau ne remplace les valeurs par défaut que si le fichier a la bonne longueur et que sa somme de contrôle concorde. Une carte abîmée ne laisse jamais un demi-tableau dans le jeu.
- **N'écrivez jamais sur une carte qui n'est pas la vôtre.** `MemoryCard` refuse lui-même d'écrire sur la carte d'un autre jeu, et `Save` renvoie `false` quand le tableau n'y est pas arrivé, avec la raison dans `MemoryCard.Error()`.

```csharp
        if (MemoryCard.Save(FileName, _file))
        {
            Status = CardStatus.Loaded;
            return true;
        }
        if (MemoryCard.Error() == CardError.NoCard) Status = CardStatus.None;
        else if (MemoryCard.Error() == CardError.Foreign) Status = CardStatus.Foreign;
        return false;
```

La somme de contrôle est un nombre calculé à partir des vingt autres mots. Le `% 65521` à chaque étape garde `sum * 31` loin de la limite des 32 bits :

```csharp
        int sum = 23063;
        for (int i = 0; i < Words - 1; i++)
            sum = (sum * 31 + file[i]) % 65521;
        return sum;
```

## Tester la carte sans humain

Les parties de la démonstration n'entrent pas dans le tableau, puisque personne ne les a jouées. Un symbole du préprocesseur change cela pour les tests :

```csharp
#if DEMOSAVES
    const bool DemoSaves = true;
#else
    const bool DemoSaves = false;
#endif
```

`-DDEMOSAVES` le définit, et `Make.sh` conserve l'option. Avec une carte vide (une carte créée par Vircon32, ou `mkcart.py --blank-card` du dossier `tests/` de v32csharp) et A enfoncé toutes les 50 images, les démonstrations se suivent, chaque bon score est saisi en AAA et sauvegardé :

```sh
$ v32csharp snake.cs -DDEMOSAVES -o obj/snaketest.vbin --rom-xml=obj/snaketest.xml && ./Make.sh
$ python3 -I .../v32csharp/tests/mkcart.py --blank-card card.memc
$ A=$(python3 -c "print(','.join('A@%d' % f for f in range(40, 20000, 50)))")
$ v32sim -r -q --fast --fixed-clock --max-frames=20000 -M card.memc --input="DOWN@20,$A" bin/snaketest.v32
```

DOWN sur le titre choisit DEMO. A lance ensuite chaque démonstration, termine chaque saisie et quitte chaque écran de fin de partie. Après l'exécution, le vrai jeu, démarré avec la même carte, charge le tableau :

```sh
$ v32sim -r -q --fast --max-frames=62 -M card.memc --screenshot-at=30 bin/snake.v32
```

![L'écran titre avec cinq scores AAA de 320 à 104, et SCORES LOADED FROM THE MEMORY CARD](images/ch13-loaded.png)

Changez un octet d'un score dans `card.memc` et relancez : la somme de contrôle ne concorde plus, et le jeu le dit.

![L'écran titre avec le tableau inventé de ACE à EEL, et CARD DATA DAMAGED: STARTING A NEW TABLE en ambre](images/ch13-damaged.png)

Sans `-M`, le logement est vide et le titre indique NO MEMORY CARD, comme sur la première image de ce chapitre.

## Ce qu'il alloue

Le jeu est compilé avec l'option par défaut, `--alloc=malloc`. Les objets et les tableaux sont créés une fois. Ce qui se passe ensuite est borné :

- La `Queue<Cell>` du corps double son tableau quand un serpent est plus long que jamais, et libère l'ancien. Une nouvelle partie appelle `Clear`, qui garde le tableau.
- Un nouveau nom dans le tableau des scores en remplace un qui est libéré.
- Le tableau renvoyé par `MemoryCard.Load` est supprimé dès qu'il a été lu.
- Les chaînes destinées à `Video.Print` sont temporaires.

Avec `v32.HeapUsed()` affiché à l'écran, comme au [chapitre 12](12-tutorial-pong.fr.md), une exécution de parties de démonstration avec `-DDEMOSAVES` a montré 17124 mots au titre, 17407 après 20 000 images, et 17407 à chaque contrôle jusqu'à l'image 100 000.

## Ce qu'il coûte

D'après les statistiques d'images de l'exécution de démonstration de 20 000 images ci-dessus (`snaketest.v32` et `snaketestOpt.v32`, qui jouent des parties différentes parce que la graine inclut le compteur de cycles) :

| CPU par image | normal | `Opt` |
|---|---|---|
| moyenne | 5,2 % | 5,1 % |
| 95 % des images sous | 9,6 % | 9,6 % |
| la pire | 31,4 % | 32,0 % |

Les pires images sont rares et tiennent largement dans le budget d'une image. Parmi les images ordinaires, le texte pèse lourd : les écrans titre et de fin de partie en dessinent une vingtaine de lignes.

## Compilez et lancez

```sh
$ cd examples/snake
$ v32csharp snake.cs -o obj/snake.vbin --rom-xml=obj/snake.xml && ./Make.sh
$ Vircon32 bin/snake.v32
```

Mettez une carte mémoire dans la console pour conserver les meilleurs scores.

## Idées pour aller plus loin

- **Des murs qui se traversent.** Faites boucler `Toward` sur le plateau, et apprenez à `Between` à orienter la queue à travers le bord.
- **Une démonstration plus maligne.** Faites compter à `Bot` les cases libres qu'il pourrait encore atteindre après chaque mouvement (un remplissage par diffusion sur la grille), et évitez les mouvements qui en laissent trop peu.
- **Des obstacles.** Marquez des rochers comme occupés au début de chaque niveau ; le serpent, la pomme et l'ordinateur les respectent sans autre changement.
- **Deux serpents.** `Snake` est une classe : créez-en deux, un par manette.
- **Un nom plus long.** `NameLength` est utilisé partout où le nom apparaît ; changez aussi le nom du fichier, car l'ancien fichier n'a plus la bonne longueur.

---

← [12. Tutoriel : Pong](12-tutorial-pong.fr.md) · [Index](README.fr.md) · [14. Tutoriel : Scroller](14-tutorial-scroller.fr.md) →
