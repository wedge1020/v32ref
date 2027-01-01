[English](13-tutorial-pong.md) | [Español](13-tutorial-pong.es.md) | **Français**

# 13. Tutoriel : Pong

Pong est le plus petit jeu complet, ce qui en fait le bon endroit pour voir ce que la conception orientée objet vous apporte sur une
Vircon32. Ce chapitre le construit comme le C++ avec v32cxx vous inviterait à le faire : un `Court`, une `Ball` et une famille de
`Paddle` qui sont des *joueurs* (une `HumanPaddle` dirigée par une manette, une `ComputerPaddle` dirigée par un petit peu de
raisonnement), trois `Scene` (titre, match, fin de partie) que le `Game` de la bibliothèque de jeu exécute une à la fois, des types valeur pour
les positions et les rectangles, et trois effets sonores. Ce n'est pas un portage de la version [Lua](../v32lua/10-tutorial-pong.fr.md) ni de la version en
[assembleur](../v32as/11-tutorial-pong.fr.md) ; c'est le Pong qui découle naturellement d'un langage qui vous donne des classes.

Vous rencontrerez, en situation : des classes avec constructeurs et listes d'initialisation des membres, des types valeur passés par référence, une petite
hiérarchie de classes avec une fonction virtuelle pure et ce qu'elle devient dans le C généré, `new` et `delete` liés à la vie d'une
scène (RAII), les scènes comme états d'un jeu, l'adversaire contrôlé par l'ordinateur sous forme de classe, et les effets sonores comme objets de
portée fichier. Il vous faut le [chapitre 3](03-hello-world.fr.md) (la compilation), le [chapitre 6](06-classes-and-objects.fr.md) (les classes) et le
[chapitre 7](07-inheritance-and-virtual.fr.md) (`virtual`) ; la bibliothèque de jeu qu'utilise le code est décrite dans les
[chapitres 9 à 12](09-game-loop-and-scenes.fr.md) et dans [`examples/lib/README.md`](examples/lib/README.fr.md), et chaque
pièce est rappelée là où elle est utilisée. Le jeu terminé est [`examples/pong/pong.cpp`](examples/pong/pong.cpp), avec
[`court.hpp`](examples/pong/court.hpp) et [`paddle.hpp`](examples/pong/paddle.hpp) ; chaque étape est un programme complet
dans [`examples/pong/steps/`](examples/pong/steps/).

> [!NOTE]
> Tout ce qui suit a été construit avec v32cxx `20270101-release`, compilé par le `compile`
> d'origine, empaqueté avec l'outil officiel `packrom`, et exécuté dans v32sim avec des entrées scriptées sur les deux manettes. Les
> captures d'écran, les nombres de cycles et les traces sonores proviennent de ces exécutions.

## Sommaire

- [Comment lire ce chapitre](#comment-lire-ce-chapitre)
- [La conception](#la-conception)
- [Étape 1 : un terrain](#étape-1--un-terrain)
- [Étape 2 : des raquettes et deux manettes](#étape-2--des-raquettes-et-deux-manettes)
- [Étape 3 : une balle qui rebondit sur les murs](#étape-3--une-balle-qui-rebondit-sur-les-murs)
- [Étape 4 : collisions avec les raquettes, angles et accélération](#étape-4--collisions-avec-les-raquettes-angles-et-accélération)
- [Étape 5 : états, score et trois scènes](#étape-5--états-score-et-trois-scènes)
- [Étape 6 : les joueurs sous forme de hiérarchie de classes](#étape-6--les-joueurs-sous-forme-de-hiérarchie-de-classes)
- [Étape 7 : effets sonores](#étape-7--effets-sonores)
- [Le jeu terminé](#le-jeu-terminé)
- [Ce que cela coûte](#ce-que-cela-coûte)
- [Compilez et lancez](#compilez-et-lancez)
- [Idées pour aller plus loin](#idées-pour-aller-plus-loin)

## Comment lire ce chapitre

Chaque étape montre le code *nouveau ou modifié*, découpé directement dans le fichier de l'étape (`steps/stepN.cpp`), donc chaque listing est
du code qui a été compilé. Les fichiers sont cumulatifs : `step4.cpp`, c'est `step3.cpp` plus ce que montre l'étape 4. Pour compiler et lancer une
étape :

```sh
$ cd v32cxx/examples/pong/steps
$ v32c++ -o obj/step1.c step1.cpp
$ ./Make.sh
$ v32sim -B StandardBios.v32 bin/step1.v32
```

`v32c++` écrit `obj/step1.c` et, à côté du source, `Make.sh` et `Make.bat` ; exécuter `Make.sh` compile, assemble,
convertit les ressources et empaquette `bin/step1.v32` (et `bin/step1Opt.v32` quand `v32opt` est installé) : voir le
[chapitre 4](04-the-build-pipeline.fr.md#scripts-de-compilation-générés). Le nettoyage se fait avec `rm -rf bin obj`.
La bibliothèque ne demande aucune option : une méthode qui ne touche aucun membre, comme un `virtual void enter() {}` vide, provoquait autrefois un
avertissement du compilateur C sur un `this` inutilisé, et depuis v32cxx `20261204-dev` celui-ci est réduit au silence automatiquement. À partir de l'étape 6, les raquettes ont
des fonctions `steer(const Ball &ball)` qui ne lisent pas `ball` (la raquette humaine se dirige avec la manette), et le compilateur émet un avertissement
sur ce paramètre ; ces compilations ajoutent `--silence-unused-args`.

## La conception

```mermaid
classDiagram
    class Scene {
        <<abstract>>
        update()
        draw()
        enter()
        leave()
    }
    class TitleScene
    class PlayScene
    class GameOverScene
    class Paddle {
        <<abstract>>
        steer(ball)
        update()
        bounce(ball)
    }
    class HumanPaddle
    class ComputerPaddle
    class Court
    class Ball
    Scene <|-- TitleScene
    Scene <|-- PlayScene
    Scene <|-- GameOverScene
    Paddle <|-- HumanPaddle
    Paddle <|-- ComputerPaddle
    PlayScene *-- Court
    PlayScene *-- Ball
    PlayScene o-- Paddle : deux, possédées avec new/delete
```

Les pièces, et pourquoi chacune a la forme qu'elle a :

| Pièce | Nature | Pourquoi |
|---|---|---|
| `Vec2`, `Rect` (bibliothèque) | types valeur | une position, une vitesse et un rectangle sont des *valeurs* : on les copie, on les additionne, on les renvoie. Pas de tas, pas de destructeur, aucun coût au-delà de leurs mots |
| `Court` | classe simple | possède la géométrie (où sont les murs) et la dessine ; rien d'autre dans le jeu ne code en dur la position d'un mur |
| `Ball` | classe simple, membres valeur | une position, une vitesse et une célérité ; elle se déplace elle-même et rebondit sur les murs ; ce sont les *raquettes* qui décident comment elle rebondit sur elles |
| `Paddle` | classe de base abstraite | tout ce que fait une raquette sauf décider dans quel sens aller : se déplacer, se borner, renvoyer une balle, se dessiner |
| `HumanPaddle`, `ComputerPaddle` | classes dérivées | chacune redéfinit l'unique fonction virtuelle, `steer()` : la croix directionnelle, ou quelques lignes d'intelligence artificielle |
| `TitleScene`, `PlayScene`, `GameOverScene` | des `Scene` | les états du jeu. Une scène est créée quand on y entre et supprimée quand on la quitte, donc ses objets vivent exactement aussi longtemps que nécessaire |
| `Sound` (bibliothèque) | type valeur | un identifiant et un volume ; les trois effets sont des objets de portée fichier |

La seule décision de conception qui mérite d'être énoncée d'emblée : **le jeu ne demande jamais de quelle sorte de raquette il dispose.** `PlayScene` contient
deux `Paddle *` et appelle `update`, `bounce` et `draw` sur elles. Le Pong à un joueur et le Pong à deux joueurs diffèrent d'une seule ligne
(`new ComputerPaddle` au lieu de `new HumanPaddle`), et une troisième sorte de joueur (une démo enregistrée, un joueur en réseau)
ajouterait une classe sans rien changer d'autre.

## Étape 1 : un terrain

Le premier programme n'a aucun gameplay : un `Game` (tiré du `scene.hpp` de la bibliothèque) exécute une `Scene` qui dessine les murs et
le filet. Tout ce qui est à l'écran est un rectangle, dessiné avec `fillRect` (la bibliothèque le dessine en étirant la région du pixel blanc
du BIOS, voir le [chapitre 10](10-graphics.fr.md#dessiner)).

```cpp
// La taille de toute chose, en pixels. Les enums de portée fichier sont les constantes entières de v32cxx.
enum Layout {
    ScreenW = 640,
    ScreenH = 360,
    WallH   = 8,        // l'épaisseur des murs du haut et du bas
    NetW    = 4,
    NetStep = 24        // un tiret du filet plus l'espace qui le suit
};

// Le terrain de jeu : il connaît sa propre géométrie et sait se dessiner.
class Court {
public:
    int top() const    { return WallH; }               // le y où la balle rebondit
    int bottom() const { return ScreenH - WallH; }

    void draw() const {
        fillRect(0.0, 0.0, ScreenW, WallH, color_white);
        fillRect(0.0, ScreenH - WallH, ScreenW, WallH, color_white);
        for (int y = WallH + 4; y < ScreenH - WallH; y += NetStep)
            fillRect((ScreenW - NetW) / 2, y, NetW, NetStep / 2, color_gray);
    }
};

class PlayScene : public Scene {
public:
    Court court;

    void update() {}
    void draw() { court.draw(); }
};

void main() {
    Game game;
    game.run(new PlayScene());
}
```

Trois choses à remarquer. Les **constantes** sont une `enum` de portée fichier pour les entiers et des `const float` pour les flottants, car
v32cxx n'a ni membres de classe `static`, ni `constexpr`, ni enums de portée classe
([chapitre 5](05-cpp-on-vircon32.fr.md#ce-qui-nest-pas-là)) : `Layout` n'est pas un type que l'on utilise, seulement un endroit où donner des noms à des
nombres. **`Court` est une classe sans données** : elle existe pour détenir la connaissance de l'emplacement des murs (`top()`,
`bottom()`) et pour les dessiner, afin que la balle et les raquettes interrogent le terrain au lieu de répéter `8` et `352`.
Enfin, **`Game::run` ne revient jamais** : c'est la boucle de trame du [chapitre 9](09-game-loop-and-scenes.fr.md#le-modèle-de-trame),
donc `main` se termine par lui. La scène a été créée avec `new`, et `Game` en est propriétaire dès lors (il supprime une scène quand il
passe à une autre).

## Étape 2 : des raquettes et deux manettes

Une raquette est un `Rect` plus la règle qu'elle ne peut pas quitter le terrain. Sa première version se déplace du `dy` qu'on
lui donne :

```cpp
// Une raquette : un rectangle qui monte et descend à l'intérieur du terrain.
class Paddle {
public:
    Rect box;

    Paddle(float x = 0.0) : box(x, (ScreenH - PaddleH) / 2, PaddleW, PaddleH) {}

    // Se déplace de dy pixels et reste entre les murs.
    void moveBy(float dy, const Court &court) {
        box.y += dy;
        if (box.y < court.top()) box.y = court.top();
        if (box.bottom() > court.bottom()) box.y = court.bottom() - PaddleH;
    }

    void draw() const { fillBox(box, color_white); }
};

class PlayScene : public Scene {
public:
    Court court;
    Paddle left;
    Paddle right;

    PlayScene() : left(PaddleMargin), right(ScreenW - PaddleMargin - PaddleW) {}

    void update() {
        left.moveBy(game->pad1.dy() * PaddleSpeed, court);
        right.moveBy(game->pad2.dy() * PaddleSpeed, court);
    }

    void draw() {
        court.draw();
        left.draw();
        right.draw();
    }
};
```

`Paddle(float x = 0.0)` construit son rectangle dans la liste d'initialisation des membres : `box(x, ..., PaddleW, PaddleH)` appelle
le constructeur de `Rect` sur place, sans affectation ensuite. `PlayScene` contient deux `Paddle` *par valeur*, comme membres :
il n'y a ni tas, ni pointeur, ni rien à libérer ; elles sont construites avec la scène et détruites avec elle.

`game->pad1.dy()` est le `Gamepad` de la bibliothèque : `-1`, `0` ou `+1` selon la croix directionnelle, lu une fois par trame par `Game` avant
l'appel de `update()` ([chapitre 11](11-input.fr.md#une-classe-de-manette)). Multiplier par `PaddleSpeed` (un `int` fois un
`float` : v32cxx fait la conversion) donne les pixels de cette trame.

> [!NOTE]
> La seconde manette est `game->pad2`, port 1. Le script d'entrée de v32sim la pilote avec `--input2`, et c'est ainsi
> qu'a été testée chaque affirmation de ce chapitre concernant le jeu à deux joueurs.

## Étape 3 : une balle qui rebondit sur les murs

La balle est la vedette du jeu parmi les types valeur :

```cpp
// La balle : un carré avec une position, une vitesse et une célérité. Les positions sont des flottants, donc une
// balle qui avance de 4,3 pixels par trame le fait vraiment, et seul draw() arrondit pour l'écran.
class Ball {
public:
    Vec2 pos;       // le coin supérieur gauche
    Vec2 vel;       // pixels par trame
    float speed;    // la longueur de vel, conservée pour qu'un rebond puisse reconstruire vel à partir d'un angle

    Ball() : speed(BallStartSpeed) { center(); }

    void center() {
        pos = Vec2((ScreenW - BallSize) / 2, (ScreenH - BallSize) / 2);
        vel = Vec2(0.0, 0.0);
    }

    // Met la balle en mouvement vers la droite (dir = 1) ou la gauche (dir = -1), à angle radians de l'horizontale.
    void serve(int dir, float angle) {
        speed = BallStartSpeed;
        vel = Vec2(cos(angle) * dir, sin(angle)) * speed;
    }

    Rect bounds() const { return Rect(pos.x, pos.y, BallSize, BallSize); }

    // Avance d'une trame et rebondit sur les murs du haut et du bas. Vrai si elle a rebondi.
    bool move(const Court &court) {
        pos += vel;
        if (pos.y < court.top()) {
            pos.y = court.top();
            vel.y = -vel.y;
            return true;
        }
        if (pos.y + BallSize > court.bottom()) {
            pos.y = court.bottom() - BallSize;
            vel.y = -vel.y;
            return true;
        }
        return false;
    }

    void draw() const { fillBox(bounds(), color_white); }
};
```

`Vec2 pos` et `Vec2 vel` sont des membres qui sont des *objets* ; `pos += vel`, c'est `Vec2::operator+=`, une ligne au lieu de deux
instructions sur `x` et `y`. Ce sont des flottants : une balle à 4,4 pixels par trame avance vraiment de 4,4, et l'arrondi à
l'écran n'a lieu qu'au moment où le rectangle est dessiné. `vel = Vec2(cos(angle) * dir, sin(angle)) * speed` construit un
`Vec2` temporaire, le met à l'échelle avec `operator*` et l'affecte : du C généré que vous verrez dans
[Ce que cela coûte](#ce-que-cela-coûte).

`move()` renvoie un `bool`, `true` quand la balle a rebondi. La balle ne joue pas de sons (elle ne sait rien du
son) ; elle *signale*, et l'appelant décide de ce que cela signifie. Cela porte ses fruits à l'étape 7, sans aucun changement dans `Ball`.

`PlayScene` reçoit une balle et, pour l'instant, sert de nouveau quand la balle quitte l'écran :

```cpp
class PlayScene : public Scene {
public:
    Court court;
    Paddle left;
    Paddle right;
    Ball ball;

    PlayScene() : left(PaddleMargin), right(ScreenW - PaddleMargin - PaddleW) {}

    void enter() { ball.serve(1, game->random.unit() - 0.5); }

    void update() {
        left.moveBy(game->pad1.dy() * PaddleSpeed, court);
        right.moveBy(game->pad2.dy() * PaddleSpeed, court);

        ball.move(court);
        if (ball.pos.x < -BallSize || ball.pos.x > ScreenW) {   // hors de l'écran : servir de nouveau
            ball.center();
            ball.serve(1, game->random.unit() - 0.5);
        }
    }

    void draw() {
        court.draw();
        left.draw();
        right.draw();
        ball.draw();
    }
};
```

## Étape 4 : collisions avec les raquettes, angles et accélération

Deux règles donnent à Pong sa sensation de Pong : l'**angle** du renvoi dépend de l'*endroit* où la balle frappe la raquette, et la
balle devient **plus rapide** à chaque frappe. Les deux appartiennent à `Paddle`, car c'est la raquette qui connaît sa propre géométrie. Les nouvelles
constantes et la nouvelle méthode :

```cpp
const float BallStartSpeed = 4.0;
const float BallSpeedUp = 0.4;        // ajouté à la célérité à chaque frappe de raquette
const float BallMaxSpeed = 11.0;      // doit rester inférieur à PaddleW + BallSize, pour qu'elle ne puisse pas traverser
const float MaxBounceAngle = 0.9;     // radians (environ 52 degrés) pour une frappe tout au bord
```

```cpp
    // Si la balle touche cette raquette (et arrive, sans repartir), la renvoie et
    // renvoie true. L'endroit de l'impact décide de l'angle : le milieu la renvoie à plat, les bords en pente raide.
    bool bounce(Ball &ball) const {
        if (ball.vel.x * facing >= 0.0) return false;            // s'éloigne de cette raquette
        Rect b = ball.bounds();
        if (!box.overlaps(b)) return false;

        float offset = (b.center().y - box.center().y) / (PaddleH / 2);   // -1 (haut) .. +1 (bas)
        if (offset > 1.0) offset = 1.0;
        if (offset < -1.0) offset = -1.0;

        ball.speed += BallSpeedUp;
        if (ball.speed > BallMaxSpeed) ball.speed = BallMaxSpeed;
        float angle = offset * MaxBounceAngle;
        ball.vel = Vec2(cos(angle) * facing, sin(angle)) * ball.speed;

        // Placer la balle juste à l'extérieur de la raquette pour que la trame suivante ne puisse pas la frapper de nouveau.
        if (facing > 0) ball.pos.x = box.right();
        else ball.pos.x = box.x - BallSize;
        return true;
    }
```

Comment raisonne `bounce()`, dans l'ordre :

1. **La balle arrive-t-elle ?** `ball.vel.x * facing >= 0` est vrai pour une balle qui *s'éloigne* de cette raquette (`facing` vaut
   `+1` pour la raquette de gauche, dont la balle repart vers la droite, `-1` pour celle de droite). Sans ce test, une balle qui
   chevauche encore la raquette à la trame suivante serait « frappée » de nouveau et pourrait se retrouver piégée à l'intérieur.
2. **Touche-t-elle ?** `box.overlaps(b)` est le test de `Rect` ; `ball.bounds()` renvoie un `Rect` *par valeur*, que v32c++
   transforme en paramètre pointeur caché ([chapitre 5](05-cpp-on-vircon32.fr.md#références)).
3. **Où ?** `offset` vaut `-1` au bord supérieur de la raquette, `0` au milieu, `+1` en bas, et l'angle de
   sortie vaut `offset * MaxBounceAngle`. Une frappe au centre repart à plat, une frappe sur le bord repart à environ 52 degrés.
4. **À quelle vitesse ?** `speed` augmente de `BallSpeedUp` et plafonne à `BallMaxSpeed`. Le plafond n'est pas qu'une affaire de goût : la balle ne doit
   pas pouvoir traverser une raquette en une seule trame (`PaddleW + BallSize` fait 24 pixels, le plafond est de 11 par trame), sinon elle
   passerait par-dessus (l'« effet tunnel »).
5. **La repousser.** La balle est placée juste à l'extérieur de la raquette, pour que le test de chevauchement de la trame suivante ne puisse pas réussir.

`cos` et `sin` sont les fonctions du `math.h` du SDK (`sin` matériel ; `cos` vaut `sin(x + pi/2)`), qui prennent des radians.

`PlayScene::update` appelle maintenant `left.bounce(ball); right.bounce(ball);` après `ball.move(court)`. À l'étape 4, les raquettes
sont des valeurs `Paddle` dotées d'un `facing`, construites sous la forme `left(PaddleMargin, 1)` et `right(ScreenW - PaddleMargin - PaddleW, -1)`.

## Étape 5 : états, score et trois scènes

Maintenant, le jeu autour de la balle : un score, une pause avant chaque service, un vainqueur, un écran titre et un écran de fin de partie.

Les écrans du jeu sont des **scènes** : `TitleScene`, `PlayScene` et `GameOverScene` dérivent toutes de la `Scene` de la
bibliothèque, et `game->change(new OtherScene())` change de scène au début de la trame suivante (en supprimant la scène qui
tournait). Cela remplace la « variable d'état plus un grand `switch` » des versions en assembleur et en Lua par quelque chose que le
compilateur vérifie : chaque écran est une classe avec ses propres données (la scène de fin de partie porte le score final ; le titre n'en a
aucune) et ses propres `update()` et `draw()`.

À l'intérieur d'un match, il reste trois petits états, car ce sont des *phases d'une même scène* qui partagent toutes ses données, et
une scène par phase ne ferait que déplacer les données :

```cpp
// Les trois étapes par lesquelles passe un point.
enum PlayState { Serving, Rally, Scored };

class TitleScene : public Scene {
public:
    Text big;
    Text small;

    TitleScene() : big(color_yellow, 8), small(color_white, 2) {}
    void update();
    void draw();
};

// Un match, du premier service au dernier point.
class PlayScene : public Scene {
public:
    Court court;
    Paddle left;
    Paddle right;
    Ball ball;
    int scoreLeft;
    int scoreRight;
    PlayState state;
    Countdown wait;         // combien de temps dure encore l'état courant
    int serveDir;           // +1 : le prochain service part vers la droite
    Text digits;

    PlayScene()
        : left(PaddleMargin, 1), right(ScreenW - PaddleMargin - PaddleW, -1),
          scoreLeft(0), scoreRight(0), state(Serving), serveDir(1), digits(color_gray, 4) {}

    void enter() { startServe(); }
    void update();
    void draw();

    void startServe() {
        ball.center();
        state = Serving;
        wait.start(ServeDelay);
    }

    // La balle a quitté l'écran : l'autre camp marque.
    void point(bool leftScored) {
        if (leftScored) { scoreLeft++; serveDir = -1; }     // celui qui a perdu le point reçoit
        else            { scoreRight++; serveDir = 1; }
        ball.vel = Vec2(0.0, 0.0);
        state = Scored;
        wait.start(ScoreDelay);
    }

    bool finished() const { return scoreLeft >= WinScore || scoreRight >= WinScore; }
};

class GameOverScene : public Scene {
public:
    int scoreLeft;
    int scoreRight;
    Text big;
    Text small;

    GameOverScene(int l, int r) : scoreLeft(l), scoreRight(r), big(color_yellow, 4), small(color_white, 2) {}
    void update();
    void draw();
};
```

Deux détails. `point()` fixe `serveDir` de sorte que **le joueur qui a perdu le point reçoive le service suivant**, et il met à zéro
la vitesse de la balle (la balle n'est pas dessinée dans l'état `Scored`, comme le montre `draw()`). `finished()` est l'endroit où vit la
règle « le premier à 7 », écrite une seule fois. Et les scènes se font référence les unes aux autres (`TitleScene` crée une `PlayScene`, qui
crée une `GameOverScene`, qui crée une `TitleScene`), donc les classes sont déclarées d'abord et leurs méthodes définies
ensuite, hors de la classe, une fois que tous les noms existent : le schéma qu'utilise la démo de la bibliothèque.

L'`update` du match, c'est la machine à états en une vingtaine de lignes :

```cpp
void PlayScene::update() {
    left.moveBy(game->pad1.dy() * PaddleSpeed, court);
    right.moveBy(game->pad2.dy() * PaddleSpeed, court);

    if (state == Serving) {
        wait.tick();
        if (wait.done()) {
            ball.serve(serveDir, (game->random.unit() - 0.5) * 0.8);
            state = Rally;
        }
    } else if (state == Rally) {
        ball.move(court);
        left.bounce(ball);
        right.bounce(ball);
        if (ball.pos.x + BallSize < 0.0) point(false);
        else if (ball.pos.x > ScreenW) point(true);
    } else {
        wait.tick();
        if (wait.done()) {
            if (finished()) game->change(new GameOverScene(scoreLeft, scoreRight));
            else startServe();
        }
    }
}
```

![La scène de titre](images/pong-title.png)

![Un échange, la raquette de l'ordinateur (à droite) suivant la balle](images/pong-play.png)

![La scène de fin de partie après un match à 7 contre 6](images/pong-over.png)

## Étape 6 : les joueurs sous forme de hiérarchie de classes

Jusqu'ici, les deux raquettes sont pilotées par des manettes. Un adversaire contrôlé par l'ordinateur pourrait se faire avec un `if` dans `PlayScene`
(`if (computerPlays) ...`), et ce `if` serait alors répété partout où il est question d'un joueur. Une hiérarchie de classes
place la différence à un seul endroit. `Paddle` devient abstraite : elle garde ce que fait toute raquette et déclare la seule chose
qui varie sous forme de **fonction virtuelle pure** :

```cpp
// Une raquette : un rectangle qui monte et descend à l'intérieur du terrain. Ce qui la déplace est la
// seule chose qui diffère entre les joueurs, c'est donc l'unique fonction virtuelle : steer().
class Paddle {
public:
    Rect box;
    int facing;     // +1 pour la raquette de gauche (la balle repart vers la droite), -1 pour celle de droite
    float speed;    // pixels par trame à pleine direction

    Paddle(float x, int dir, float pixelsPerFrame)
        : box(x, (ScreenH - PaddleH) / 2, PaddleW, PaddleH), facing(dir), speed(pixelsPerFrame) {}
    virtual ~Paddle() {}

    // Dans quel sens aller à cette trame : -1 (haut) .. 0 (rester) .. +1 (bas).
    virtual float steer(const Ball &ball) = 0;

    void update(const Ball &ball, const Court &court) {
        box.y += steer(ball) * speed;
        if (box.y < court.top()) box.y = court.top();
        if (box.bottom() > court.bottom()) box.y = court.bottom() - PaddleH;
    }

    // Si la balle touche cette raquette (et arrive, sans repartir), la renvoie et
    // renvoie true. L'endroit de l'impact décide de l'angle : le milieu la renvoie à plat, les bords en pente raide.
    bool bounce(Ball &ball) const {
        if (ball.vel.x * facing >= 0.0) return false;            // s'éloigne de cette raquette
        Rect b = ball.bounds();
        if (!box.overlaps(b)) return false;

        float offset = (b.center().y - box.center().y) / (PaddleH / 2);   // -1 (haut) .. +1 (bas)
        if (offset > 1.0) offset = 1.0;
        if (offset < -1.0) offset = -1.0;

        ball.speed += BallSpeedUp;
        if (ball.speed > BallMaxSpeed) ball.speed = BallMaxSpeed;
        float angle = offset * MaxBounceAngle;
        ball.vel = Vec2(cos(angle) * facing, sin(angle)) * ball.speed;

        // Placer la balle juste à l'extérieur de la raquette pour que la trame suivante ne puisse pas la frapper de nouveau.
        if (facing > 0) ball.pos.x = box.right();
        else ball.pos.x = box.x - BallSize;
        return true;
    }

    void draw() const { fillBox(box, color_white); }
};
```

`virtual float steer(const Ball &ball) = 0;` dit « toute raquette répond à ceci, et la classe de base ne le peut pas » : le `= 0`
rend `Paddle` abstraite (on ne peut pas en créer une), et `virtual ~Paddle() {}` fait qu'un `delete` à travers un `Paddle *` exécute le
bon destructeur. `update()` n'est *pas* virtuelle. Elle est la même pour tous les joueurs et appelle `steer()` pour connaître la seule
chose qui diffère. Cette forme (un algorithme fixe dans la classe de base qui appelle un unique point d'accroche virtuel) est l'usage le plus courant
de `virtual` dans un jeu, et c'est celle à préférer à une fonction virtuelle par comportement.

Les deux joueurs :

```cpp
// Une raquette dirigée par la croix directionnelle d'une manette.
class HumanPaddle : public Paddle {
public:
    Gamepad *pad;

    HumanPaddle(float x, int dir, Gamepad *gamepad) : Paddle(x, dir, HumanSpeed), pad(gamepad) {}

    float steer(const Ball &ball) { return pad->dy(); }
};

// Une raquette qui suit la balle, imparfaitement : elle est plus lente qu'un humain, elle ne réagit qu'à une
// balle qui vient vers elle, et elle vise un point légèrement faux qu'elle rechoisit de temps en temps.
class ComputerPaddle : public Paddle {
public:
    Random *random;
    float aim;              // l'erreur actuelle, en pixels
    Countdown rethink;      // trames avant que l'erreur soit choisie de nouveau

    ComputerPaddle(float x, int dir, Random *rng)
        : Paddle(x, dir, ComputerSpeed), random(rng), aim(0.0) {}

    float steer(const Ball &ball) {
        float target = ScreenH / 2;                       // une balle qui s'éloigne : attendre au milieu
        if (ball.vel.x * facing < 0.0) {                  // une balle qui vient vers nous
            rethink.tick();
            if (rethink.done()) {
                aim = random->range(-AimError, AimError);
                rethink.start(15);
            }
            target = ball.bounds().center().y + aim;
        }
        float diff = target - box.center().y;
        if (diff > DeadZone) return 1.0;
        if (diff < -DeadZone) return -1.0;
        return 0.0;
    }
};
```

`HumanPaddle::steer` tient en une ligne. `ComputerPaddle::steer`, c'est l'adversaire, et il est délibérément imparfait :

- Il est **plus lent** qu'un humain (`ComputerSpeed` 3,6 contre 5 pixels par trame). La vitesse verticale de la balle après une
  frappe sur le bord à pleine vitesse vaut `11 * sin(0.9)`, environ 8,6 pixels par trame, donc un tir en pente raide le bat.
- Il **ne réagit qu'à une balle qui vient vers lui** (`ball.vel.x * facing < 0`) ; une balle qui s'éloigne le renvoie au milieu.
- Il **vise un point légèrement faux** (`aim`, jusqu'à 22 pixels d'écart) qu'il rechoisit toutes les 15 trames à partir du
  `Random` partagé : le `Random` de la bibliothèque vit dans `Game`, donc l'adversaire reçoit un pointeur vers lui plutôt que de posséder un second
  générateur.
- Il **ne poursuit pas** une balle déjà à moins de `DeadZone` (6) pixels de son centre : c'est plus que les 3,6 pixels dont il
  se déplace en une trame, donc il se stabilise au lieu de trembloter.

Ces quatre nombres sont des noms `enum` ou `const` en haut du fichier ; régler la difficulté revient à les modifier. La
chaîne de constructeurs illustre la règle du C++ qu'il vaut la peine de connaître : `ComputerPaddle(...) : Paddle(x, dir, ComputerSpeed), random(rng),
aim(0.0)` exécute d'abord le constructeur de la base, puis les membres.

`PlayScene` contient maintenant `Paddle *left, *right` et les crée quand elle *entre*, car c'est seulement à ce moment que `game` est fixé (pour que la
raquette humaine puisse pointer vers `game->pad1` et celle de l'ordinateur vers `game->random`). Elle les supprime dans son destructeur :

```cpp
// Un match, du premier service au dernier point.
class PlayScene : public Scene {
public:
    Court court;
    Paddle *left;           // un Human ou un Computer : PlayScene ne le sait pas et ne s'en soucie pas
    Paddle *right;
    Ball ball;
    bool twoPlayers;
    int scoreLeft;
    int scoreRight;
    PlayState state;
    Countdown wait;         // combien de temps dure encore l'état courant
    int serveDir;           // +1 : le prochain service part vers la droite
    Text digits;

    PlayScene(bool two)
        : left(0), right(0), twoPlayers(two),
          scoreLeft(0), scoreRight(0), state(Serving), serveDir(1), digits(color_gray, 4) {}

    // Les joueurs sont créés au démarrage de la scène (game est alors fixé) et supprimés avec elle.
    ~PlayScene() {
        delete left;
        delete right;
    }

    void enter() {
        left = new HumanPaddle(PaddleMargin, 1, &game->pad1);
        float rightX = ScreenW - PaddleMargin - PaddleW;
        if (twoPlayers) right = new HumanPaddle(rightX, -1, &game->pad2);
        else            right = new ComputerPaddle(rightX, -1, &game->random);
        startServe();
    }
    void update();
    void draw();
```

Ce destructeur, c'est du **RAII à la main** : la scène possède les raquettes exactement aussi longtemps qu'elle existe. `Game::change` supprime
l'ancienne scène à travers un `Scene *`, le destructeur de `Scene` est virtuel, donc `~PlayScene` s'exécute et les raquettes retournent
au tas. Aucun code de trame n'alloue quoi que ce soit ; un match alloue deux petits objets et les libère à sa fin.

La scène de titre choisit le mode : `Start` sur la manette 1 lance un match à un joueur, `A` sur la manette 1 ou `Start` sur la manette 2 un
match à deux joueurs :

```cpp
void TitleScene::update() {
    if (game->pad1.pressed(BtnStart)) game->change(new PlayScene(false));
    if (game->pad1.pressed(BtnA) || game->pad2.pressed(BtnStart)) game->change(new PlayScene(true));
}
```

## Étape 7 : effets sonores

Trois lignes `#sound` (le nom de l'indication devient l'identifiant que le programme passe à `Sound`) et trois objets `Sound`
de portée fichier, que v32c++ construit au début de `main` :

```cpp
#sound   SndPaddle "../assets/paddle.wav"
#sound   SndWall   "../assets/wall.wav"
#sound   SndScore  "../assets/score.wav"
```

```cpp
// Les trois effets : un Sound n'est qu'un identifiant et un volume, donc des objets de portée fichier conviennent.
Sound paddleSound(SndPaddle, 1.0);
Sound wallSound(SndWall, 1.0);
Sound scoreSound(SndScore, 1.0);
```

Les sons sont produits par [`make_assets.py`](examples/pong/make_assets.py) (bibliothèque standard de Python uniquement) :
des fichiers WAV stéréo 16 bits, un bip de 70 ms, un bip plus grave de 50 ms et une tonalité descendante, que `wav2vircon` convertit en
sons Vircon32 dans `Make.sh`. Puis viennent les appels dans `PlayScene::update`, chacun réagissant à quelque chose que les objets du jeu
ont *signalé* :

```cpp
        if (ball.move(court)) wallSound.play();
        if (left->bounce(ball) || right->bounce(ball)) {
            // une balle plus rapide donne une note plus aiguë : la vitesse elle-même règle la hauteur
            paddleSound.playAtSpeed(0.8 + (ball.speed - BallStartSpeed) * 0.06);
        }
        if (ball.pos.x + BallSize < 0.0) point(false);
```

La hauteur du bip de la raquette suit la vitesse de la balle via `playAtSpeed` (1.0 est la hauteur enregistrée, 2.0 une octave au-dessus), donc
un échange qui s'accélère monte aussi dans les aigus, gratuitement. `Sound::play()` prend le premier canal libre parmi 1 à 15 et
abandonne le son si tous sont occupés ([chapitre 12](12-sound.fr.md#une-classe-de-son)). Le troisième appel, `scoreSound.play()`, se trouve dans
`point()`.

## Le jeu terminé

L'étape 7, c'est le jeu entier dans un seul fichier. La version terminée de `examples/pong/` est le même code, découpé comme le serait
un projet, et produit une cartouche au comportement identique :

| Fichier | Contient |
|---|---|
| [`court.hpp`](examples/pong/court.hpp) | les tailles et les règles (`Layout`, `Rules`, les constantes de vitesse), `Court`, `Ball` |
| [`paddle.hpp`](examples/pong/paddle.hpp) | `Paddle`, `HumanPaddle`, `ComputerPaddle` |
| [`pong.cpp`](examples/pong/pong.cpp) | les lignes `#title`/`#sound`, les objets `Sound`, les trois scènes, `main` |
| [`../lib/`](examples/lib/README.fr.md) | `Vec2`, `Rect`, `Sprite`... `Text`, `Gamepad`, `Sound`, `Scene`, `Game` (partagés avec les autres jeux) |

Ordre de lecture pour l'ensemble : `main` (en bas de `pong.cpp`) crée un `Game` et exécute une `TitleScene` ;
`PlayScene::update` en est le cœur ; `Paddle::bounce` est la seule partie mathématique.

## Ce que cela coûte

Le C++ n'est pas gratuit sur une machine sans cache et à 250 000 cycles par trame, donc les affirmations sont mesurées. Les statistiques de
trame de v32sim sur 640 trames de jeu à un joueur (après le logo du BIOS) :

```sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --seed=7 --max-frames=900 --input='Start@10-12' \
         --frame-stats=stats.csv --frame-stats-skip=260 bin/pong.v32
[frame-stats] 640 frames (first 260 skipped), csv stats.csv
[frame-stats] cpu: mean 1.52%  p95 1.60%  max 1.81%  frames at 100%: 0
[frame-stats] gpu: mean 6.62%  p95 6.61%  max 9.77%  frames at 100%: 0
[frame-stats] counter per frame         mean     p50     p95     p99     max        total
...
[frame-stats] gpu.draws                21.88      22      22      22      35        14003
...
[frame-stats] cpu.cycles             3804.58    3875    4012    4074    4519      2434930
[frame-stats] gpu.pixels           137171.15  137092  137092  137092  202600     87789538
```

Le jeu entier, scènes, appels virtuels, opérateurs de `Vec2` et tout le reste, utilise **environ 3 800 cycles sur 250 000** (1,5 %)
et 22 appels de dessin (les deux murs du terrain et 15 tirets du filet, deux raquettes, la balle, deux chiffres). La cartouche
optimisée (`bin/pongOpt.v32`, produite par `v32opt`) donne les mêmes captures d'écran et environ 2 500 cycles. Le GPU est la partie la plus
sollicitée, à environ 137 000 pixels par trame (6,6 % de son budget) : les rectangles sont dessinés en étirant une région d'un pixel, et
dans le rapport par région de v32sim, cette région (-1:256) représente environ 64 % des pixels dessinés sur tout un match. Les deux nombres
laissent beaucoup de marge pour la prochaine version du jeu.

Ce que devient le C++ mérite d'être vu une fois. Le C généré (`obj/pong.c`) contient une
structure de pointeurs de fonction par classe dotée de fonctions virtuelles, un pointeur vers elle comme premier mot de chaque objet,
et, pour tout le reste, un appel direct à une fonction dont le nom encode la classe et les types des arguments :

```c
struct Paddle_VTable {
    void(Paddle *)* Paddle__dtor__void;
    float(Paddle *, const Ball *)* Paddle__steer__Ball_ref;
};
...
ComputerPaddle_VTable ComputerPaddle_vtable_instance = {
    (void(Paddle *)*)&ComputerPaddle__dtor__void,
    (float(Paddle *, const Ball *)*)&ComputerPaddle__steer__Ball_ref
};
...
void Paddle__update__Ball_ref_Court_ref(Paddle * this, const Ball * ball, const Court * court)
{
    (this->box.y += (this->vtable->Paddle__steer__Ball_ref(this, ball) * this->speed));
```

Ainsi `steer()` coûte, par rapport à un appel direct, un chargement supplémentaire du pointeur de vtable, un chargement du pointeur de fonction et un appel indirect,
deux fois par trame dans un jeu qui a 250 000 cycles à dépenser : non mesurable ici, et c'est le prix pour ne plus jamais
écrire `if (computer)`. Un constructeur de `ComputerPaddle` fixe le pointeur de vtable
(`this->vtable = &ComputerPaddle_vtable_instance`) après l'exécution du constructeur de la base. `delete left` dans `~PlayScene`
devient `v32_delete_Paddle(this->left)`, qui appelle le destructeur virtuel à travers cette même table. Une méthode qui
renvoie un objet par valeur, `Rect Ball::bounds() const`, devient `void Ball__bounds__void(const Ball *this, Rect
*__v32_ret)`, un pointeur caché vers le temporaire de l'appelant ; c'est pourquoi le code exécuté à chaque trame (`bounce()`, `steer()`)
prend la balle par référence et n'appelle `bounds()` qu'une fois, dans une variable locale.

La trace sonore montre les objets à l'œuvre. En jouant à un joueur avec la raquette de gauche immobile, et en ne gardant que les événements dans
lesquels un son est assigné à un canal (`--spu-trace=`, puis `--trace-dump=` et un `awk` d'une ligne sur les écritures de
`SPU_ChannelAssignedSound` ; les numéros de trame comptent aussi les trames du logo du BIOS) :

```text
frame  sound
  395  0  paddle   the computer returns the first serve
  434  1  wall     the ball bounces off a wall
  539  2  score    the idle human misses: 0 - 1
  759  0  paddle   the computer returns the next serve
  902  1  wall
  903  2  score
 1124  0  paddle
 1244  1  wall
 1266  2  score
 1487  0  paddle
```

Chaque service que reçoit l'ordinateur est renvoyé (son 0), et chaque point qu'il gagne est suivi du son de score. Dans une
exécution à deux joueurs avec les deux manettes immobiles, le match atteint la scène de fin de partie à 7 contre 6 (13 sons de score dans la trace, le
dernier à la fin du match), et `Start` y ramène au titre.

## Compilez et lancez

```sh
$ cd v32cxx/examples/pong
$ v32c++ --silence-unused-args -o obj/pong.c pong.cpp
$ ./Make.sh

Transpile to Vircon32 C
--------------------------

Compile the C code
--------------------------

Assemble the ASM code
--------------------------

Convert the textures and sounds
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
$ python3 make_assets.py        # seulement pour régénérer assets/*.wav ; ils sont versionnés
```

Lancez-le dans v32sim avec deux manettes scriptées (les trames se comptent à partir de la première trame de la cartouche ; `--max-frames` compte aussi le
logo du BIOS, environ 250 trames) :

```sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --seed=7 --max-frames=450 --screenshot-at=90 \
         --input='A@10-12,Down@20-40' --input2='Up@20-60' bin/pong.v32
```

`A` sur la manette 1 lance un match à deux joueurs ; la manette 1 descend sa raquette de 105 pixels (21 trames à 5 pixels), la manette 2 monte
jusqu'à rencontrer le mur ; la capture d'écran à la trame 90 montre les deux raquettes là où le calcul l'indique. Avec le `compile` d'origine et avec
`--compiler=v32cc` ([chapitre 4](04-the-build-pipeline.fr.md#choisir-le-compilateur-c)), le jeu se compile de la même façon. Après
nettoyage (`rm -rf bin obj Make.sh Make.bat`), le dossier ne contient plus que les sources, `make_assets.py` et les ressources.

## Idées pour aller plus loin

- **Difficulté** : faites de `ComputerSpeed` et `AimError` des paramètres du constructeur et laissez la scène de titre proposer trois niveaux.
- **Une troisième classe de joueur** : une `DemoPaddle` qui joue des deux côtés sur l'écran titre. C'est une classe et une ligne dans
  `TitleScene`, ce qui est tout l'intérêt de l'étape 6.
- **L'effet** : ajoutez la vitesse propre de la raquette à l'angle dans `bounce()` : une raquette en mouvement « coupe » la balle.
- **Pause** : une `PauseScene` qui garde un pointeur vers la `PlayScene` et la dessine figée ; la forme `owned == false` de
  `Game::change` existe pour une scène à laquelle vous voulez revenir.
- **Musique** : une `Music` de la bibliothèque en boucle sur le canal 0, lancée dans `PlayScene::enter` et arrêtée dans `leave`
  ([chapitre 12](12-sound.fr.md#musique-et-boucles)).
- **Sprites** : remplacez les rectangles par une `SpriteSheet` et des `Sprite` ([chapitre 10](10-graphics.fr.md#une-classe-de-sprite)) : les
  classes `Paddle` et `Ball` ne changent que dans `draw()`.

---

← [12. Son](12-sound.fr.md) · [Index](README.fr.md) · [14. Tutoriel : Snake](14-tutorial-snake.fr.md) →
