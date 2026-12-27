[English](12-tutorial-pong.md) | [Español](12-tutorial-pong.es.md) | **Français**

# 12. Tutoriel : Pong

Le premier jeu complet : un Pong pour un ou deux joueurs, avec un adversaire ordinateur que l'on peut battre, un écran titre, une pause, des sons, ainsi qu'un flash et une secousse quand un point est marqué. Il est construit en trois programmes, chacun étant une cartouche qui fonctionne : le terrain et deux raquettes, puis une balle et le score, puis le jeu complet. En chemin, le C# prend sa forme habituelle : une classe pour chaque élément du terrain, une interface pour celui qui joue une raquette et un enum pour l'état du jeu.

Les règles et les nombres sont ceux du Pong des séries [V32BASIC](../V32BASIC/10-tutorial-pong.fr.md) et [v32cc](../v32cc/10-tutorial-pong.fr.md) : le jeu se comporte donc de la même façon. Les sources se trouvent dans [examples/pong/](examples/pong/README.fr.md).

![PONG en grandes lettres au-dessus du terrain, avec le menu 1 PLAYER, 2 PLAYERS, DEMO et une ligne d'aide](images/ch12-title.png)

## Sommaire

- [La conception](#la-conception)
- [Les ressources](#les-ressources)
- [Étape 1 : le terrain et deux raquettes](#étape-1--le-terrain-et-deux-raquettes)
- [Étape 2 : une balle et le score](#étape-2--une-balle-et-le-score)
  - [Toucher une raquette](#toucher-une-raquette)
- [Étape 3 : le jeu complet](#étape-3--le-jeu-complet)
  - [Qui joue une raquette](#qui-joue-une-raquette)
  - [Le joueur ordinateur](#le-joueur-ordinateur)
  - [Les états](#les-états)
  - [Le son](#le-son)
  - [Du texte en grandes lettres](#du-texte-en-grandes-lettres)
  - [Les sensations d'un point](#les-sensations-dun-point)
- [Rien n'est alloué pendant le jeu](#rien-nest-alloué-pendant-le-jeu)
- [Est-ce qu'il joue vraiment ?](#est-ce-quil-joue-vraiment-)
- [Ce qu'il coûte](#ce-quil-coûte)
- [Compilez et lancez](#compilez-et-lancez)
- [Idées pour aller plus loin](#idées-pour-aller-plus-loin)

## La conception

Un terrain de 640 x 360 avec un mur en haut et en bas. Une raquette de chaque côté, qui monte et descend. Une balle qui rebondit sur les murs et les raquettes, plus rapide après chaque coup de raquette et d'autant plus inclinée qu'elle frappe loin du milieu de la raquette. Une balle qui sort du terrain d'un côté donne un point à l'autre ; le premier à 7 gagne.

| Type | Ce que c'est |
|---|---|
| `Court` | une classe statique : la géométrie, la planche d'images et le dessin |
| `Paddle` | une position, une couleur et un contrôleur |
| `IController` | celui qui déplace une raquette : `HumanController` ou `CpuController` |
| `Ball` | une position et une vitesse ; elle se déplace et rebondit |
| `Game` | la machine à états, le score et tout le reste |

Les positions et les vitesses sont des `float` : une balle qui avance de 5 pixels par image à 20 degrés se déplace de 4,7 en largeur et de 1,7 vers le bas, et les fractions s'additionnent. `double` serait ici la même chose, car sur Vircon32 c'est aussi un `float` de 32 bits ([chapitre 5](05-csharp-on-vircon32.fr.md)).

## Les ressources

`make_assets.py` écrit `assets/pong.png`, une planche de 320 x 128 dessinée entièrement en blanc, et quatre sons courts :

| Image | Où dans la planche | Point d'ancrage |
|---|---|---|
| raquette, 12 x 72 | (0, 0)-(11, 71) | son centre |
| balle, 16 x 16 | (16, 0)-(31, 15) | son centre |
| un tiret du filet, 4 x 16 | (40, 0)-(43, 15) | en haut à gauche |
| chiffres de 0 à 9, 32 x 48 chacun | une rangée à y = 80 | en haut à gauche |

Tout est blanc pour que la couleur de multiplication le teinte : une seule raquette et un seul jeu de chiffres servent pour un côté bleu et un côté orange ([chapitre 9](09-graphics.fr.md)). Les lignes `#texture` et `#sound` en tête d'un programme nomment les fichiers ; chacune définit une constante `int` avec le numéro de la ressource :

```csharp
#title "Pong"
#version "1.0"
#texture Sheet "assets/pong.png"
#sound HitSound "assets/hit.wav"
#sound WallSound "assets/wall.wav"
#sound PointSound "assets/point.wav"
#sound OverSound "assets/over.wav"
```

## Étape 1 : le terrain et deux raquettes

[pong1.cs](examples/pong/pong1.cs) dessine le terrain et déplace deux raquettes. Avant tout dessin, les parties de la planche deviennent des *régions*. Les deux derniers nombres de `DefineRegion` sont le point d'ancrage, le point de l'image qui va là où vous la dessinez, en coordonnées de la planche :

```csharp
    public static void Load()
    {
        Video.SelectTexture(Sheet);
        Video.SelectRegion(PaddleRegion);
        Video.DefineRegion(0, 0, 11, 71, 6, 36);       // placed by its centre
        Video.SelectRegion(NetRegion);
        Video.DefineRegion(40, 0, 43, 15, 40, 0);      // placed by its top left corner
    }
```

Une raquette connaît sa manette. `Gamepad.Select` choisit celle sur laquelle portent les questions suivantes :

```csharp
    public void Update()
    {
        Gamepad.Select(_port);
        if (Gamepad.IsHeld(Button.Up)) Y -= Speed;
        if (Gamepad.IsHeld(Button.Down)) Y += Speed;
        Y = Math.Clamp(Y, Court.Top + Height / 2, Court.Bottom - Height / 2);
    }
```

Et `Main` est la boucle d'image du [chapitre 8](08-game-loop-and-scenes.fr.md) : mettre à jour, dessiner, attendre l'image suivante.

```csharp
        while (true)
        {
            left.Update();
            right.Update();

            Court.Draw();
            Court.DrawPaddle(left);
            Court.DrawPaddle(right);
            Time.EndFrame();
        }
```

![Le terrain : les murs, le filet en pointillés, une raquette bleue en haut à gauche et une orange en bas à droite](images/ch12-step1.png)

## Étape 2 : une balle et le score

[pong2.cs](examples/pong/pong2.cs) ajoute une classe `Ball`, le score et les régions des chiffres. La balle attend au milieu pendant 75 images, puis part avec un léger angle aléatoire. Un angle et une vitesse scalaire donnent un vecteur vitesse avec le cosinus et le sinus :

```csharp
    void Launch(Random random)
    {
        float angle = (random.NextSingle() * 2 - 1) * ServeSpread;
        _speed = ServeSpeed;
        _vx = _direction * _speed * Math.Cos(angle);
        _vy = _speed * Math.Sin(angle);
    }
```

En .NET, `Math.Cos` reçoit et renvoie un `double` ; ici, il reçoit et renvoie un `float`, aucune conversion n'est donc nécessaire.

Un mur inverse la vitesse verticale et remet la balle à l'intérieur du terrain. Sans la deuxième ligne, une balle enfoncée de 3 pixels dans le mur y serait encore à l'image suivante, ferait de nouveau demi-tour et resterait collée :

```csharp
        if (Y - Radius < Court.Top)
        {
            Y = Court.Top + Radius;
            _vy = -_vy;
        }
```

### Toucher une raquette

```csharp
    public void Bounce(Paddle paddle)
    {
        float halfWidth = (Paddle.Width + Size) / 2f;
        float halfHeight = (Paddle.Height + Size) / 2f;
        int facing = paddle.Facing;

        if (_wait > 0 || _vx * facing >= 0) return;          // going away from it
        if ((X - paddle.X) * facing < 0) return;             // already behind it
        if (Math.Abs(X - paddle.X) > halfWidth || Math.Abs(Y - paddle.Y) > halfHeight) return;

        float angle = (Y - paddle.Y) / halfHeight * MaxAngle;
        _speed = Math.Min(_speed + Acceleration, MaxSpeed);
        _vx = facing * _speed * Math.Cos(angle);
        _vy = _speed * Math.Sin(angle);
        X = paddle.X + facing * halfWidth;
    }
```

Trois filtres et un rebond. `Facing` est le sens dans lequel la balle doit repartir : +1 depuis la raquette de gauche, -1 depuis celle de droite. Une balle qui va déjà dans ce sens vient d'être frappée ; une balle derrière la raquette est manquée ; et deux rectangles placés par leurs centres se chevauchent quand les centres sont plus proches que la somme des demi-tailles, en largeur et en hauteur.

Le rebond ne se contente pas d'inverser la balle. L'endroit où elle frappe décide du nouvel angle : -60 degrés au bord supérieur de la raquette, 0 au milieu, +60 au bord inférieur. Cela donne le contrôle au joueur. Chaque coup ajoute un demi-pixel par image à la vitesse, jusqu'à 12. Enfin, la balle est posée sur la face de la raquette, pour qu'elle ne soit pas à l'intérieur à l'image suivante.

La balle ne peut pas sauter par-dessus une raquette entre deux images : la zone où les deux se chevauchent fait 28 pixels de large, plus du double de la vitesse maximale de la balle.

![Le terrain avec les scores 0 et 0 en bleu et orange, et la balle blanche en mouvement](images/ch12-step2.png)

## Étape 3 : le jeu complet

[pong.cs](examples/pong/pong.cs) est le jeu terminé. La balle est presque comme avant. Sa méthode `Move` *renvoie* désormais ce qui s'est passé, un `BallEvent`, pour que la balle ne sache rien des sons ni des scores :

```csharp
enum BallEvent { None, Wall, OutLeft, OutRight }
```

### Qui joue une raquette

Une raquette ne lit plus de manette. Elle demande à son contrôleur de combien se déplacer :

```csharp
// whoever plays a paddle: says how far to move it this frame
interface IController
{
    float Steer(Paddle paddle, Ball ball);
    void Reset();
}
```

```csharp
    public void Update(Ball ball) =>
        Y = Math.Clamp(Y + Controller.Steer(this, ball),
                       Court.Top + Height / 2, Court.Bottom - Height / 2);
```

`HumanController` est le code de l'étape 1 derrière cette interface. Le jeu ne demande jamais qui joue : un joueur, deux joueurs et la démonstration ne diffèrent que par les contrôleurs que tiennent les raquettes.

```csharp
        for (int i = 0; i < 2; i++)
        {
            IController controller = i < _players ? _humans[i] : _cpus[i];
            _paddles[i].Take(controller);
            _score[i] = 0;
        }
```

Les quatre contrôleurs sont créés une seule fois, au démarrage du jeu. Un nouveau match les redistribue, et `Take` appelle `Reset` pour que l'ordinateur oublie le précédent. Créer un `new CpuController()` à chaque match fonctionnerait aussi, mais il faudrait alors que quelqu'un supprime l'ancien ([chapitre 7](07-memory.fr.md)).

### Le joueur ordinateur

Un ordinateur qui amène sa raquette à la hauteur de la balle à chaque image ne rate jamais. `CpuController` joue comme une personne, mal de la bonne façon :

- il **réagit tard** : 14 images après que la balle s'est tournée vers lui ;
- il **vise avec une erreur** allant jusqu'à 22 pixels, et ne revise que toutes les 8 images ;
- un renvoi sur sept, il **se trompe**, en visant presque une raquette plus loin ;
- il est **plus lent** qu'un humain : 4,4 pixels par image contre 6.

```csharp
            if (!_incoming)
            {
                // it has just turned towards us: decide, for this return, whether to blunder
                _blunder = 0;
                if (_random.Next(Blunder) == 0)
                    _blunder = (_random.Next(2) * 2 - 1) * Paddle.Height * 0.8f;
                _think = 0;
                _incoming = true;
            }
            if (_delay > 0)
                _delay--;
            else if (--_think <= 0)
            {
                _target = ball.Y + _blunder + _random.Next(-AimError, AimError + 1);
                _think = Think;
            }
```

Comme en .NET, `Next(min, max)` ne renvoie jamais `max`, d'où le `+ 1`. La fin de `Steer` se déplace vers la cible, sans dépasser sa vitesse, et pas du tout quand elle en est à moins de 4 pixels, ce qui empêche la raquette de trembler :

```csharp
        float distance = _target - paddle.Y;
        return Math.Abs(distance) < DeadZone ? 0 : Math.Clamp(distance, -Speed, Speed);
```

### Les états

Le jeu est une machine à états sur un enum (le [chapitre 8](08-game-loop-and-scenes.fr.md) montre l'autre forme courante, des scènes derrière une interface) :

```csharp
enum State { Title, Serve, Play, Point, Paused, GameOver }
```

| État | Ce qui se passe | Mène à |
|---|---|---|
| `Title` | le menu par-dessus le terrain vide | `Serve` avec START ou A |
| `Serve` | la balle clignote au milieu pendant 75 images | `Play`, ou `Paused` |
| `Play` | l'échange | `Point` quand la balle sort, ou `Paused` |
| `Point` | un flash, une secousse et 90 images de repos | `Serve`, ou `GameOver` après une victoire |
| `Paused` | rien ne bouge | l'état d'où il venait |
| `GameOver` | le gagnant et le plus long échange | `Title` avec START |

Tout changement passe par `ChangeState`, qui prépare chaque état à un seul endroit. `Update` est un `switch` sur l'état, et la pause est le cas qui mérite d'être lu :

```csharp
            case State.Paused:
                // straight back, not through ChangeState: that would serve a new ball
                if (StartPressed()) _state = _pausedFrom;
                break;
```

Entrer dans `Play` sert une balle. Un échange mis en pause à son onzième coup reviendrait sous la forme d'un nouveau service, lent, s'il repassait par `ChangeState`.

Le dessin lit l'état et ne change rien. Une expression switch avec un motif `or` dit quand la balle est visible :

```csharp
        bool showBall = _state switch
        {
            State.Play or State.Paused => true,
            State.Serve => _clock / 8 % 2 == 0,
            _ => false
        };
```

### Le son

Chaque sorte de son a son propre canal : un nouveau coup coupe le précédent et laisse les autres tranquilles. Le coup de raquette et le mur reçoivent à chaque fois une vitesse de lecture, donc une hauteur, légèrement différente ([chapitre 11](11-sound.fr.md)) :

```csharp
    static void Start(int sound, int channel, float volume, float speed)
    {
        Audio.PlaySoundInChannel(sound, channel);
        Audio.SelectChannel(channel);
        Audio.SetChannelVolume(volume);
        Audio.SetChannelSpeed(speed);
    }
```

### Du texte en grandes lettres

`Video.Print` écrit avec la police de la console dans une seule taille, 10 x 20 pixels par caractère. La police est une texture ordinaire, la numéro -1, dont la région `c` est le caractère `c` : un texte agrandi est donc un dessin de régions avec une échelle :

```csharp
    public static void Draw(string text, int x, int y, int scale, int color)
    {
        Video.SelectTexture(Video.BiosTexture);
        Video.SetMultiplyColor(color);
        Video.SetDrawingScale(scale, scale);
        foreach (char c in text)
        {
            Video.SelectRegion(c);
            Video.DrawRegionZoomedAt(x, y);
            x += 10 * scale;
        }
        Video.SetDrawingScale(1, 1);
        Video.SetMultiplyColor(Color.White);
        Video.SelectTexture(Sheet);
    }
```

La méthode remet l'échelle, la couleur et la texture telles que le reste du programme les attend.

### Les sensations d'un point

Un point doit se sentir. Pendant dix images l'écran s'illumine en blanc, puis s'estompe, et pendant seize images tout ce qui est sur le terrain est dessiné décalé de quelques pixels, d'une quantité qui s'amortit :

```csharp
        Court.ShakeX = _shake > 0 ? _random.Next(-_shake, _shake + 1) / 3 : 0;
        Court.ShakeY = _shake > 0 ? _random.Next(-_shake, _shake + 1) / 3 : 0;
```

`Court` ajoute les deux décalages dans les deux méthodes par lesquelles tout le terrain est dessiné, `Put` et `Fill`. Le flash est un rectangle blanc translucide sur tout l'écran :

```csharp
        if (_flash > 0) Court.Fill(0, 0, 640, 360, Color.RGBA(255, 255, 255, _flash * 8));
```

![Un match en cours : les scores 6 et 2, les deux raquettes et la balle](images/ch12-play.png)

## Rien n'est alloué pendant le jeu

Le programme est compilé avec l'option par défaut, `--alloc=malloc`, où rien n'est libéré si vous ne le libérez pas. Une chaîne ou un objet créé à chaque image s'accumulerait jusqu'à épuiser la mémoire. Le jeu crée donc ses objets une seule fois, dans les initialiseurs de champs et le constructeur, et le menu et les messages sont des littéraux, qui vivent dans la cartouche.

Un message contient un nombre. Il est créé une fois, à l'entrée dans `GameOver`, après avoir libéré celui du match précédent :

```csharp
                v32.Free(_rallyText);       // the last match's (freeing a literal does nothing)
                _rallyText = $"LONGEST RALLY: {_bestRally}";
```

Une chaîne interpolée passée directement à `Video.Print` n'a pas besoin d'être libérée, mais `Font.Centered` est une méthode à nous : une chaîne construite pour elle est une allocation ordinaire.

Pour vérifier, ajoutez cette ligne après `game.Draw();` dans une copie du programme et observez le nombre :

```csharp
            Video.Print(10, 330, $"HEAP {v32.HeapUsed()} F {Time.FrameCounter()}");
```

Au cours d'une exécution de 23 000 images de matchs de démonstration, elle a affiché 16512 mots pendant le jeu (16384 d'entre eux sont la zone où est construite la chaîne temporaire de cette ligne elle-même), 16533 à partir du premier écran de fin de partie, et pas davantage dans les matchs suivants.

## Est-ce qu'il joue vraiment ?

`v32sim` joue un match de démonstration sans humain : UP sur le titre amène le menu sur DEMO (il boucle), et START lance.

```sh
$ v32sim -r -q --fast --fixed-clock --max-frames=10000 --input='UP@20,START@40-41' \
      --frame-stats=fs.csv --screenshot-at=9500 --screenshot-file=pong-%d.png bin/pong.v32
```

`--fixed-clock` fait partir `new Random()` de la même graine à chaque exécution, qui se répète donc à l'identique. Dans celle-ci, le match se termine à 7 contre 2, avec un plus long échange de 8 coups :

![L'écran de fin de partie : LEFT WINS! et LONGEST RALLY: 8, sur le terrain assombri avec le score 7 à 2](images/ch12-over.png)

Pour deux humains, `--input` et `--input2` pilotent les deux manettes.

## Ce qu'il coûte

D'après les statistiques d'images de cette exécution, et de la même commande avec `bin/pongOpt.v32`, qui joue un autre match parce que la graine inclut le compteur de cycles :

| CPU par image | `bin/pong.v32` | `bin/pongOpt.v32` |
|---|---|---|
| moyenne | 1,4 % | 0,8 % |
| 95 % des images sous | 2,2 % | 1,7 % |
| la pire | 7,1 % | 6,3 % |

La pire image est la deuxième, qui définit les régions et construit le jeu. Le budget d'une image est de 250 000 cycles, et ce jeu en utilise quelques milliers. `Opt` est la même cartouche dont l'assembleur est passé par v32opt ([chapitre 4](04-the-build-pipeline.fr.md)).

## Compilez et lancez

```sh
$ cd examples/pong
$ v32csharp pong.cs -o obj/pong.vbin --rom-xml=obj/pong.xml && ./Make.sh
$ Vircon32 bin/pong.v32
```

UP et DOWN choisissent sur le titre, START lance et met en pause. Le joueur 1 est la manette 1 à gauche, le joueur 2 la manette 2 à droite. Les étapes se compilent de la même façon, avec `pong1` ou `pong2` à la place de `pong`.

## Idées pour aller plus loin

- **Niveaux de difficulté.** Faites des constantes de l'ordinateur des champs `readonly` fixés par le constructeur, et proposez-en trois dans un second menu.
- **Un nouveau joueur.** Écrivez un troisième `IController` : un qui joue parfaitement, ou un qui utilise les boutons L et R.
- **L'effet.** Ajoutez une part du mouvement de la raquette à la vitesse verticale de la balle au moment du coup.
- **Scores à deux chiffres.** Dessinez 10 et plus avec deux chiffres, et jouez en 11 points.
- **Sauvegardez le plus long échange** sur la carte mémoire, comme Snake sauvegarde ses scores ([chapitre 13](13-tutorial-snake.fr.md)).

---

← [11. Son](11-sound.fr.md) · [Index](README.fr.md) · [13. Tutoriel : Snake](13-tutorial-snake.fr.md) →
