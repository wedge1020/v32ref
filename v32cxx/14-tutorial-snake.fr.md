[English](14-tutorial-snake.md) | [Español](14-tutorial-snake.es.md) | **Français**

# 14. Tutoriel : Snake

Snake est un jeu de logique sur grille, et c'est un premier jeu agréable en C++ parce que tout y est une petite chose dotée de règles : une *position*, un *plateau*, un *serpent*, un *score sur une carte*. Dans ce chapitre, vous le construisez en six étapes, chacune étant un programme qui se compile et s'exécute : une planche de sprites avec un type valeur `Cell` et une classe `Grid`, un corps conservé dans un **tampon circulaire**, une classe `Snake` avec une file de virages en attente, un `Board` qui détient les règles (nourriture tirée du générateur de nombres aléatoires, croissance, score, vitesse), trois **scènes** (titre, partie, fin de partie) sur la boucle `Game` de la bibliothèque, et une classe `HighScore` qui garde le meilleur score sur la **carte mémoire**, derrière une vérification de signature, pour qu'il survive à une coupure de l'alimentation.

Il vous faut les chapitres précédents, surtout [6. Classes et objets](06-classes-and-objects.fr.md) (constructeurs, types valeur, opérateurs), [8. Mémoire](08-memory.fr.md) (où vivent les objets), [9. Boucle de jeu et scènes](09-game-loop-and-scenes.fr.md) (la bibliothèque `Game`/`Scene` et les nombres aléatoires), [10. Graphismes](10-graphics.fr.md) (régions, sprites, texte) et [11. Entrées](11-input.fr.md) (`Gamepad`). Le jeu terminé est [`examples/snake/snake.cpp`](examples/snake/snake.cpp), avec ses en-têtes ; chaque programme intermédiaire se trouve dans [`examples/snake/steps/`](examples/snake/steps/).

C'est un Snake écrit pour le C++ et v32cxx, pas une traduction de la version [Lua](../v32lua/11-tutorial-snake.fr.md) ou de la version en [assembleur](../v32as/12-tutorial-snake.fr.md). Là où celles-ci gardent des nombres dans des tableaux et se branchent sur une variable d'état, cette version donne un type à chaque idée : `Cell`, `Grid`, `Snake`, `Board`, `HighScore`, et une classe `Scene` par écran.

> [!NOTE]
> Tout ce qui suit a été construit avec v32cxx `20270101-release` et le `compile` d'origine, et exécuté dans [v32sim](https://github.com/wedge1020/v32sim) avec des entrées scriptées, des captures d'écran et un fichier de carte mémoire.

## Sommaire

- [Conception : des types pour les idées](#conception--des-types-pour-les-idées)
- [Étape 1 : une planche de sprites, Cell et Grid](#étape-1--une-planche-de-sprites-cell-et-grid)
- [Étape 2 : le corps sous forme de tampon circulaire](#étape-2--le-corps-sous-forme-de-tampon-circulaire)
- [Étape 3 : une classe Snake qui se dirige](#étape-3--une-classe-snake-qui-se-dirige)
- [Étape 4 : le Board : nourriture, croissance et score](#étape-4--le-board--nourriture-croissance-et-score)
- [Étape 5 : les scènes](#étape-5--les-scènes)
- [Étape 6 : un meilleur score sur la carte mémoire](#étape-6--un-meilleur-score-sur-la-carte-mémoire)
- [Compilez et testez](#compilez-et-testez)
- [Idées pour aller plus loin](#idées-pour-aller-plus-loin)

![Snake en cours de partie : un serpent de cinq cases, une pomme, le score dans la bande du haut](images/snake-play.png)

## Conception : des types pour les idées

**La grille.** L'écran fait 640 sur 360 pixels. Avec des cases de 20 pixels, cela fait 32 colonnes, et 17 lignes sous une bande de 20 pixels pour le score (la police du BIOS fait 20 pixels de haut). Une position est une `Cell` avec une colonne et une ligne ; elle ne devient des pixels qu'au moment du dessin. La grille a `32 * 17 = 544` cases.

**L'anneau.** Le serpent est une file de cases : chaque déplacement en ajoute une à la tête et, à moins que le serpent vienne de manger, en retire une à la queue. Décaler un tableau à chaque déplacement copierait jusqu'à 544 cases ; un **tampon circulaire** n'en copie aucune. Gardez un tableau fixe et deux indices, `head` et `tail`, et laissez-les tous deux faire le tour à la fin du tableau :

```text
  emplacement : 0   1   2   3   4   5   6   7     capacité 8 sur ce schéma (544 dans le jeu)
              +---+---+---+---+---+---+---+---+
              | . | T | o | o | H | . | . | . |   T = queue, H = tête, o = corps
              +---+---+---+---+---+---+---+---+
                    ^               ^
                 tailIdx=1       headIdx=4

  emplacement suivant i :   i + 1, ou 0 après le dernier emplacement (l'anneau boucle)
```

**La carte d'occupation.** Le jeu demande sans cesse « cette case fait-elle partie du serpent ? », pour mourir quand vous vous mordez et pour placer la nourriture sur une case vide. Chercher dans l'anneau coûte jusqu'à 544 comparaisons ; à la place, la `Grid` garde un mot par case, à 1 là où se trouve le serpent. Un déplacement modifie au plus deux entrées, donc « `c` est-elle occupée ? » est une seule lecture de tableau.

**Les classes.**

```mermaid
classDiagram
    Scene <|-- TitleScene
    Scene <|-- PlayScene
    Scene <|-- OverScene
    PlayScene *-- Board
    PlayScene *-- Countdown : clock
    Board *-- Grid
    Board *-- Snake
    Board *-- Cell : food
    Snake --> Grid : tient son occupation à jour
    Snake *-- Cell : l'anneau
    TitleScene ..> HighScore
    OverScene ..> HighScore
    class Board {
      step() StepResult
      stepFrames() int
    }
    class Snake {
      steer() advance() next()
    }
    class HighScore {
      load() submit()
    }
```

`Cell`, `Grid`, `Snake` et `Board` ne savent rien du dessin ni de la console : ce sont des règles. Les scènes (dérivées de la `Scene` de la bibliothèque, voir [9. Boucle de jeu et scènes](09-game-loop-and-scenes.fr.md#scènes)) les dessinent et leur fournissent les entrées et le temps. Cette séparation est la principale décision de conception : les règles peuvent être lues, et testées, sans écran.

**L'horloge.** Le jeu tourne 60 fois par seconde, mais le serpent avance de 5 à 15 cases par seconde. Un `Countdown` (de la bibliothèque) compte les trames ; quand il arrive à zéro, le serpent avance et le compte à rebours repart. Les entrées sont lues et l'écran dessiné à chaque trame ; seul le déplacement suit le rythme lent.

**Ce que cela coûte.** Tout ce qui suit est construit à partir de classes sans fonctions virtuelles, à part les trois scènes, donc un appel de méthode est un appel ordinaire avec un argument `this` en plus. Les objets vivent les uns dans les autres (un `Board` *contient* sa `Grid` et son `Snake`, l'anneau est un tableau membre), donc une partie entière est un seul bloc d'environ 1 650 mots, alloué quand une `PlayScene` est créée et libéré quand la scène suivante la remplace. Le seul prix de cette netteté est que la création d'une `PlayScene` construit 544 `Cell` : une trame d'environ 17 000 cycles (7 % du budget d'une trame), une fois par partie.

## Étape 1 : une planche de sprites, Cell et Grid

La planche, ce sont sept tuiles de 20 sur 20 alignées : un segment de corps, la pomme, quatre têtes (droite, bas, gauche, haut) et une tête morte. [`make_assets.py`](examples/snake/make_assets.py) l'écrit avec la seule bibliothèque standard de Python :

```sh
$ python3 make_assets.py
wrote .../examples/snake/assets/snake.png (140, 20)
```

Les tuiles de tête sont dans l'ordre de l'énumération `Dir` ci-dessous, donc la région d'une tête est `RegHead + direction`, sans table. D'abord les deux petits types, [`cell.hpp`](examples/snake/cell.hpp) :

```cpp
#pragma once
// cell.hpp : Cell (une position sur la grille, un type valeur) et Dir (les quatre directions).

// Les quatre directions, numérotées dans le sens horaire à partir de « droite », ce qui est aussi l'ordre des
// tuiles de tête dans la planche de sprites : la région d'une tête est RegHead + dir.  L'opposé de d est
// (d + 2) % 4.
enum Dir { DirRight, DirDown, DirLeft, DirUp };

// Une colonne et une ligne de la grille.  Deux mots, copiés librement, comparés avec == comme un int.
class Cell {
public:
    int x;
    int y;

    Cell(int cx = 0, int cy = 0) : x(cx), y(cy) {}

    bool operator==(const Cell &o) const { return x == o.x && y == o.y; }
    bool operator!=(const Cell &o) const { return x != o.x || y != o.y; }

    // La case voisine dans la direction d (elle peut être hors de la grille : Grid::inside() le demande).
    Cell toward(int d) const {
        switch (d) {
        case DirRight: return Cell(x + 1, y);
        case DirDown:  return Cell(x, y + 1);
        case DirLeft:  return Cell(x - 1, y);
        }
        return Cell(x, y - 1);
    }
};
```

`Cell` est un **type valeur** ([chapitre 6](06-classes-and-objects.fr.md#types-valeur-et-opérateurs)) : deux mots, copiés par affectation, comparés avec `==`. `toward()` renvoie une `Cell` par valeur, ce que le C de Vircon32 ne sait pas faire pour une structure, donc v32c++ le transforme en pointeur caché, comme le montre le C généré (`v32c++ -vv` le conserve ; l'appel et le prototype sont une sortie réelle) :

```c
void Cell__toward__int(const Cell * this, Cell * __v32_ret, int d);
...
Cell__toward__int((&c), (&c), ((d + 2) % 4));        /* c = c.toward((d + 2) % 4); */
```

Vous écrivez `c = c.toward(d)` ; le compilateur passe l'adresse de `c` elle-même comme emplacement du résultat. (Écrire dans l'objet en cours de lecture est sûr ici, car `toward` construit la nouvelle case dans un temporaire et la copie à la fin.)

Ensuite, [`grid.hpp`](examples/snake/grid.hpp) :

```cpp
#pragma once
// grid.hpp : Grid, le terrain de jeu.  Elle connaît sa taille, les cases qui contiennent le serpent, et l'endroit où une
// case se trouve à l'écran.  Elle ne sait rien des serpents : c'est Snake qui la tient à jour.

#include <array>
#include "../lib/vec2.hpp"
#include "cell.hpp"

// 32 colonnes de cases de 20 pixels = 640 pixels ; 17 lignes = 340 pixels, sous une bande de score de 20 pixels.
enum GridLayout { GridW = 32, GridH = 17, GridCells = 544, CellPx = 20, GridTop = 20 };

class Grid {
public:
    Grid() : taken(0) { clear(); }

    void clear() {
        used.fill(0);
        taken = 0;
    }

    bool inside(const Cell &c) const { return c.x >= 0 && c.x < GridW && c.y >= 0 && c.y < GridH; }
    bool occupied(const Cell &c) const { return used[c.y * GridW + c.x] != 0; }

    void mark(const Cell &c)   { used[c.y * GridW + c.x] = 1; taken++; }
    void unmark(const Cell &c) { used[c.y * GridW + c.x] = 0; taken--; }

    int freeCount() const { return GridCells - taken; }

    // La n-ième case vide dans l'ordre de lecture, n de 0 à freeCount() - 1.  Choisir n au hasard
    // et marcher jusqu'à elle rend toutes les cases vides également probables, sans nouvel essai.
    Cell nthFree(int n) const {
        for (int i = 0; i < GridCells; i++) {
            if (used[i] == 0) {
                if (n == 0) return Cell(i % GridW, i / GridW);
                n--;
            }
        }
        return Cell(0, 0);
    }

    // Où se trouve le milieu d'une case à l'écran (les points d'ancrage des sprites sont en leur centre).
    Vec2 center(const Cell &c) const {
        return Vec2(c.x * CellPx + CellPx / 2, GridTop + c.y * CellPx + CellPx / 2);
    }

private:
    std::array<int, GridCells> used;    // un mot par case : 1 là où se trouve le serpent
    int taken;                          // combien de cases contiennent le serpent
};
```

Trois choses à remarquer. Le tableau est un **`std::array<int, GridCells>`** : v32c++ le développe en une simple structure, et `used[i]` devient `this->used.m_data[i]`, écrit sur place sans appel ([16. Conteneurs, chaînes et génériques](16-containers-strings-and-generics.fr.md#tableaux-fixes)). Sa longueur doit être un littéral, un `#define` ou une constante d'énumération, c'est pourquoi les tailles sont dans une `enum GridLayout` (v32cxx n'a ni `constexpr` ni constantes de portée classe). Enfin, `nthFree()` est écrite pour la nourriture : avec `n` choisi au hasard, elle rend toutes les cases vides également probables et se termine toujours, là où « essayer des cases au hasard jusqu'à en trouver une vide » ralentit à mesure que le serpent remplit le plateau.

Les régions sont définies une fois au début de `main` avec le `define_region` du SDK. Ses arguments de point d'ancrage sont en coordonnées de *texture*, donc le milieu de la tuile `i` est `i * 20 + 10`, pas `10` :

```cpp
void defineRegions() {
    select_texture(Sheet);
    for (int i = 0; i < 7; i++) {
        select_region(i);
        define_region(i * CellPx, 0, i * CellPx + CellPx - 1, CellPx - 1,
                      i * CellPx + CellPx / 2, CellPx / 2);
    }
}
```

[`steps/step1.cpp`](examples/snake/steps/step1.cpp) dessine un serpent de quatre cases et une pomme via `Grid::center()`. Compilez chaque étape dans son dossier :

```sh
$ cd examples/snake/steps
$ v32c++ -o obj/step1.c step1.cpp && ./Make.sh
...
BUILD SUCCESSFUL
```

Aucune option n'est nécessaire : l'avertissement de la bibliothèque sur un `this` inutilisé est réduit au silence par v32c++ lui-même, et les étapes qui incluent `<v32/memcard.hpp>` (à partir de l'étape 6) trouvent cet en-tête à côté de l'exécutable `v32c++`, depuis n'importe quel dossier ([le README de la bibliothèque](examples/lib/README.fr.md) en dit plus).

**Vous devriez maintenant voir** un serpent vert dont la tête est à droite de trois cases de corps, et une pomme à sa droite.

## Étape 2 : le corps sous forme de tampon circulaire

[`steps/step2.cpp`](examples/snake/steps/step2.cpp) place l'anneau dans une petite classe à part :

```cpp
class Ring {
public:
    std::array<Cell, SnakeCapacity> cells;
    int head;                // indice de la case la plus récente
    int tail;                // indice de la case la plus ancienne
    int count;

    Ring() : head(0), tail(0), count(0) {}

    void push(const Cell &c) {
        head++;
        if (head == SnakeCapacity) head = 0;
        cells[head] = c;
        count++;
    }

    void pop() {
        tail++;
        if (tail == SnakeCapacity) tail = 0;
        count--;
    }

    Cell at(int i) const {                       // 0 = queue, count - 1 = tête
        int k = tail + i;
        if (k >= SnakeCapacity) k -= SnakeCapacity;
        return cells[k];
    }
};
```

Un déplacement, c'est un ajout à la tête et un retrait à la queue, et rien n'est copié. Le tableau est un `std::array<Cell, 544>` : dimensionné pour le pire cas, un serpent qui remplit le plateau. Ses éléments sont des objets, donc v32c++ construit les 544 quand un `Ring` est construit, ce qui est le coût mentionné plus haut.

La scène fait avancer le serpent à pas fixe avec un `Countdown` :

```cpp
    void update() {
        clock.tick();
        if (!clock.done()) return;
        clock.start(10);                         // un déplacement toutes les 10 trames : 6 par seconde

        Cell h = ring.at(ring.count - 1);
        Cell n = h.toward(DirRight);
        if (!grid.inside(n)) {                   // au mur : recommencer
            ring = Ring();
            ring.head = -1;
            for (int i = 0; i < 4; i++) ring.push(Cell(2 + i, 8));
            return;
        }
        ring.push(n);                            // un déplacement, c'est un ajout à la tête ...
        ring.pop();                              // ... et un retrait à la queue
    }
```

`clock.tick()` s'exécute à chaque trame ; `clock.done()` est vrai une trame sur dix, et `start(10)` le réarme. Le serpent avance vers la droite à 6 cases par seconde et recommence au mur.

**Vous devriez maintenant voir** le serpent de quatre cases traverser l'écran et réapparaître à gauche.

## Étape 3 : une classe Snake qui se dirige

Le [`snake.hpp`](examples/snake/snake.hpp) final transforme l'anneau en serpent du jeu : il tient aussi l'occupation de la grille en phase avec le corps, et contient une **file de virages**.

```cpp
#pragma once
// snake.hpp : Snake, le corps sous forme de tampon circulaire de cases.
//
// Le corps est une file : un déplacement ajoute une case à la tête et, à moins que le serpent grandisse, en
// retire une à la queue.  Les deux extrémités parcourent un tableau fixe qui boucle, donc rien n'est
// jamais copié ni alloué.  Le serpent tient l'occupation de la Grid en phase avec son corps, donc
// « cette case fait-elle partie du serpent ? » est une seule lecture de tableau.

#include <array>
#include "cell.hpp"
#include "grid.hpp"

enum SnakeLimits { SnakeCapacity = GridCells, TurnQueueSize = 2 };

class Snake {
public:
    // La grille est partagée avec le Board qui possède les deux : le serpent garde une référence vers elle.
    Snake(Grid &g) : grid(g), headIdx(0), tailIdx(0), count(0), dir(DirRight), turnCount(0) {}

    // Pose un serpent de « len » cases se terminant à « head », orienté dans la direction d, sur une grille vide.
    void reset(const Cell &head, int len, int d) {
        grid.clear();
        dir = d;
        turnCount = 0;
        tailIdx = 0;
        count = 0;
        Cell c = head;
        for (int i = 1; i < len; i++) c = c.toward((d + 2) % 4);   // revenir jusqu'à la queue
        for (int i = 0; i < len; i++) {
            ring[i] = c;
            grid.mark(c);
            c = c.toward(d);
        }
        count = len;
        headIdx = len - 1;
    }

    // Demande à tourner vers la direction d.  Jusqu'à deux virages attendent dans une petite file, donc deux appuis rapides
    // entre deux déplacements (haut, puis gauche) comptent tous les deux ; un demi-tour, ou la direction
    // déjà mise en file en dernier, est ignoré.
    void steer(int d) {
        int last = turnCount > 0 ? turns[turnCount - 1] : dir;
        if (d == last || d == (last + 2) % 4) return;
        if (turnCount < TurnQueueSize) {
            turns[turnCount] = d;
            turnCount++;
        }
    }

    int  length() const { return count; }
    int  heading() const { return dir; }
    Cell head() const { return ring[headIdx]; }
    Cell tail() const { return ring[tailIdx]; }

    // La i-ème case en comptant de la queue (0) à la tête (length() - 1).
    Cell at(int i) const {
        int k = tailIdx + i;
        if (k >= SnakeCapacity) k -= SnakeCapacity;
        return ring[k];
    }

    // La case dans laquelle entre la tête au prochain déplacement, après application du plus ancien virage en file.
    Cell next() const {
        return head().toward(turnCount > 0 ? turns[0] : dir);
    }

    // Un déplacement : appliquer un virage en file, retirer la queue sauf si « grow », ajouter la nouvelle tête.
    // L'appelant a déjà vérifié que next() est une case autorisée.
    void advance(bool grow) {
        if (turnCount > 0) {
            dir = turns[0];
            turns[0] = turns[1];
            turnCount--;
        }
        Cell h = head().toward(dir);
        if (!grow) {                       // la queue part d'abord : la tête peut entrer dans sa case
            grid.unmark(ring[tailIdx]);
            tailIdx++;
            if (tailIdx == SnakeCapacity) tailIdx = 0;
            count--;
        }
        headIdx++;
        if (headIdx == SnakeCapacity) headIdx = 0;
        ring[headIdx] = h;
        grid.mark(h);
        count++;
    }

private:
    Grid &grid;
    std::array<Cell, SnakeCapacity> ring;
    int headIdx;
    int tailIdx;
    int count;
    int dir;
    std::array<int, TurnQueueSize> turns;
    int turnCount;
};
```

**La file de virages.** Le serpent avance toutes les 10 trames environ, mais un joueur peut appuyer sur deux directions dans un tel intervalle : haut, puis gauche. Si la direction ne stockait que « la prochaine direction », le second appui écraserait le premier et le serpent tournerait du mauvais côté, ou, pire, ferait demi-tour sur lui-même. Donc `steer()` met en file jusqu'à deux virages, ignore une répétition et ignore une inversion de la dernière direction en file, et `advance()` en prend un dans la file à chaque déplacement. `next()` consulte la file sans rien changer, ce dont a besoin le test de collision.

**La queue part d'abord.** Dans `advance()`, la queue est retirée *avant* que la tête soit ajoutée. Dans l'ordre inverse, un serpent qui entre dans la case que sa propre queue est en train de quitter marquerait cette case puis l'effacerait, et la grille dirait que la case de la tête est vide.

> [!NOTE]
> `Snake` garde la grille sous forme de **référence** (`Grid &grid`), liée dans la liste d'initialisation : `Board` écrit `snake(grid)`, et `SteerScene` à l'étape 3 fait de même. Le `Snake` ne possède pas la `Grid`, et une référence le dit sans cas nul à vérifier. (v32cxx 20261128 perdait la prise d'adresse dans `snake(grid)` quand `grid` était lui-même un objet membre, si bien que ce tutoriel utilisait alors un pointeur et `&grid` ; la version 20261129 le passe correctement.)

**Lire le C généré.** L'anneau devient `this->ring.m_data[this->tailIdx]` et une copie de `Cell` est une affectation de structure : aucun appel de fonction dans les deux cas.

[`steps/step3.cpp`](examples/snake/steps/step3.cpp) place un `Snake` dans une scène avec les tests de collision :

```cpp
        Cell n = snake.next();
        bool wall = !grid.inside(n);
        // Se mordre : la case est prise, sauf si c'est la queue, qui part à ce déplacement.
        bool bite = !wall && grid.occupied(n) && !(n == snake.tail());
        if (wall || bite) {
            snake.reset(Cell(8, 8), 4, DirRight);
            return;
        }
```

Un déplacement est fatal quand la case suivante est hors de la grille, ou occupée, sauf si c'est la queue, qui part à ce déplacement. (Quand le serpent *mange*, la queue ne part pas, la règle change donc dans ce cas : voir l'étape suivante.)

**Vous devriez maintenant voir** le serpent obéir à la croix directionnelle, et recommencer quand il heurte un mur ou lui-même.

## Étape 4 : le Board : nourriture, croissance et score

[`board.hpp`](examples/snake/board.hpp) contient les règles d'une partie, et rien qui dessine :

```cpp
#pragma once
// board.hpp : Board, les règles du jeu sans aucun dessin : la grille, le serpent, la nourriture,
// le score et ce que fait un pas.  Les scènes le dessinent et lui fournissent le temps et les entrées.

#include "../lib/random.hpp"
#include "snake.hpp"

enum StepResult { StepMoved, StepAte, StepDied, StepWon };

class Board {
public:
    Grid  grid;
    Snake snake;       // déclaré après grid : il est construit en second et garde une référence vers la grille
    Cell  food;
    int   score;
    int   eaten;

    Board() : grid(), snake(grid), food(), score(0), eaten(0) {}

    void start(Random &random) {
        snake.reset(Cell(8, 8), 4, DirRight);
        score = 0;
        eaten = 0;
        placeFood(random);
    }

    // Trames entre deux déplacements : 12 au départ, une trame de moins toutes les trois pommes, jamais moins de 4.
    int stepFrames() const {
        int frames = 12 - eaten / 3;
        return frames < 4 ? 4 : frames;
    }

    // Fait avancer le serpent d'une case et dit ce qui s'est passé.
    int step(Random &random) {
        Cell n = snake.next();
        if (!grid.inside(n)) return StepDied;                  // le mur
        bool eating = (n == food);
        if (grid.occupied(n) && !(n == snake.tail() && !eating))
            return StepDied;                                    // lui-même (la queue s'en va)
        snake.advance(eating);
        if (!eating) return StepMoved;
        eaten++;
        score += 10;
        if (grid.freeCount() == 0) return StepWon;              // le serpent remplit le plateau
        placeFood(random);
        return StepAte;
    }

private:
    void placeFood(Random &random) {
        food = grid.nthFree(random.range(0, grid.freeCount() - 1));
    }
};
```

`step()` renvoie un `StepResult` qui dit ce qui s'est passé et laisse la scène décider de ce qu'il faut en faire : jouer un son, secouer l'écran, afficher un message. Les règles n'appellent pas la scène, il n'y a donc ni pointeur vers elle ni fonction virtuelle : la dépendance va dans un seul sens.

* **La nourriture.** `placeFood()` demande au `Random` de la bibliothèque un nombre entre 0 et le nombre de cases libres moins un, et marche jusqu'à cette case avec `Grid::nthFree()`. `Random::range()` utilise `%`, car les bits de poids faible du générateur matériel sont faibles ([chapitre 9](09-game-loop-and-scenes.fr.md#nombres-aléatoires)). Le générateur est un unique registre matériel partagé par tous les objets `Random` ; le jeu fixe sa graine depuis l'écran titre.
* **Manger.** Le `advance(eating)` du serpent garde la queue quand la tête entre dans la case de nourriture, donc il grandit d'une case. La règle du départ de la queue dans le test de collision doit le savoir : quand le serpent mange, la queue reste, donc sa case n'est *pas* libre.
* **La vitesse.** `stepFrames()` commence à 12 trames par déplacement et perd une trame toutes les trois pommes, jusqu'à un plancher de 4 (15 déplacements par seconde).
* **Gagner.** Un serpent qui remplit les 544 cases ne laisse plus de place pour la nourriture : `step()` signale `StepWon` au lieu de demander à `nthFree()` une case qui n'existe pas.

[`steps/step4.cpp`](examples/snake/steps/step4.cpp) est une seule `PlayScene` autour d'un `Board` qui redémarre quand le serpent meurt.

**Vous devriez maintenant voir** une pomme ; la manger allonge le serpent d'une case, ajoute 10 au score et, toutes les trois pommes, accélère le serpent.

## Étape 5 : les scènes

Les trois écrans sont des classes dérivées de `Scene`, et `Game` exécute celle qui est courante ([chapitre 9](09-game-loop-and-scenes.fr.md#scènes)) :

```mermaid
stateDiagram-v2
    [*] --> TitleScene
    TitleScene --> PlayScene : Start
    PlayScene --> OverScene : le serpent meurt (après 1 seconde)
    OverScene --> PlayScene : Start
    OverScene --> TitleScene : B
```

Les scènes passent de l'une à l'autre, donc `snake.cpp` déclare `PlayScene` à l'avance et définit les méthodes hors des classes, après les trois classes. La première partie du fichier :

```cpp
class PlayScene;

// « LABEL 123 » centré à l'écran : le libellé, une espace, le nombre.
void labelledNumber(Text &text, int y, const char *label, int value) {
    int digits = 1;
    for (int v = value; v >= 10; v /= 10) digits++;
    int w = text.width(label) + text.charWidth() * (1 + digits);
    int x = 320 - w / 2;
    text.draw(x, y, label);
    text.number(x + text.width(label) + text.charWidth(), y, value);
}

class TitleScene : public Scene {
public:
    Text big;
    Text small;

    TitleScene() : big(color_green, 4), small(color_white, 1) {}
    void update();
    void draw();
};

class PlayScene : public Scene {
public:
    Board     board;
    Countdown clock;        // trames avant le prochain déplacement
    Countdown dying;        // trames pendant lesquelles le serpent mort reste à l'écran
    bool      dead;
    bool      won;
    Sprite    brush;        // un seul sprite, déplacé de case en case pendant que le corps est dessiné
    Text      hud;

    PlayScene() : clock(0), dying(0), dead(false), won(false), hud(color_white, 1) {}

    void enter();
    void update();
    void draw();
};

class OverScene : public Scene {
public:
    int  score;
    bool won;
    bool record;
    Text big;
    Text small;

    OverScene(int finalScore, bool didWin)
        : score(finalScore), won(didWin), record(false), big(color_red, 4), small(color_white, 1) {}

    void enter() { record = highScore.submit(score); }
    void update();
    void draw();
};
```

`PlayScene` possède un `Board`, donc une nouvelle partie est une nouvelle `PlayScene` (`game->change(new PlayScene())`) : le plateau entier est alloué, construit, joué, puis supprimé par `Game` quand la scène suivante arrive. Il n'y a pas de `reset()` dans lequel oublier un champ. La scène de partie :

```cpp
// ---------------------------------------------------------------- partie

void PlayScene::enter() {
    board.start(game->random);
    brush = Sprite(sheet, RegBody);
    clock.start(board.stepFrames());
}

void PlayScene::update() {
    Gamepad &pad = game->pad1;
    if (dead) {
        dying.tick();
        if (dying.done()) game->change(new OverScene(board.score, won));
        return;
    }
    if (pad.pressed(BtnRight)) board.snake.steer(DirRight);
    if (pad.pressed(BtnDown))  board.snake.steer(DirDown);
    if (pad.pressed(BtnLeft))  board.snake.steer(DirLeft);
    if (pad.pressed(BtnUp))    board.snake.steer(DirUp);

    clock.tick();
    if (!clock.done()) return;
    clock.start(board.stepFrames());

    int result = board.step(game->random);
    if (result == StepDied || result == StepWon) {
        dead = true;
        won = (result == StepWon);
        dying.start(60);
    }
}

void PlayScene::draw() {
    brush.region = RegFood;
    brush.pos = board.grid.center(board.food);
    brush.draw();

    int last = board.snake.length() - 1;
    for (int i = 0; i < last; i++) {
        brush.region = RegBody;
        brush.pos = board.grid.center(board.snake.at(i));
        brush.draw();
    }
    brush.region = dead && !won ? RegDead : RegHead + board.snake.heading();
    brush.pos = board.grid.center(board.snake.head());
    brush.draw();

    hud.draw(8, 0, "SCORE");
    hud.number(8 + 6 * 10, 0, board.score);
    hud.draw(520, 0, "BEST");
    hud.number(520 + 5 * 10, 0, highScore.best);
}
```

* Le **serpent mort reste à l'écran** pendant une seconde : `dead` et un second `Countdown`, `dying`, font de la scène sa propre petite machine à états, et la tête est dessinée avec la tuile aux yeux en croix. C'est moins coûteux qu'une quatrième scène qui devrait copier le plateau.
* **Un seul `Sprite`, `brush`**, est déplacé de case en case et redessiné. Un `Sprite` est un type valeur d'une dizaine de mots ; changer sa `region` et sa `pos` puis appeler `draw()` est tout ce dont un dessin a besoin, donc il n'y a pas de tableau de 544 sprites. `Sprite::draw()` choisit la commande de dessin la moins chère du GPU, ici une commande simple ([10. Graphismes](10-graphics.fr.md#le-budget-de-pixels)).
* **Les entrées sont lues à chaque trame**, mais le serpent avance au rythme de l'horloge : c'est la file de virages qui relie les deux rythmes.

Puis les deux autres scènes et `main` :

```cpp
// ---------------------------------------------------------------- titre

void TitleScene::update() {
    if (game->pad1.pressed(BtnStart)) {
        game->random.seed(game->frame + 1);      // le temps que vous avez attendu sur le titre : une graine
        game->change(new PlayScene());
    }
}

void TitleScene::draw() {
    big.drawCentered(80, "SNAKE");
    labelledNumber(small, 190, "BEST", highScore.best);
    if ((game->frame / 30) % 2 == 0) small.drawCentered(280, "PRESS START");
}
```

```cpp
// ---------------------------------------------------------------- fin de partie

void OverScene::update() {
    if (game->pad1.pressed(BtnStart)) game->change(new PlayScene());
    if (game->pad1.pressed(BtnB))     game->change(new TitleScene());
}

void OverScene::draw() {
    big.drawCentered(70, won ? "YOU WIN" : "GAME OVER");
    labelledNumber(small, 170, "SCORE", score);
    if (record) small.drawCentered(210, "NEW BEST!");
    else labelledNumber(small, 210, "BEST", highScore.best);
    small.drawCentered(290, "START: AGAIN    B: TITLE");
}

// ---------------------------------------------------------------- main

// Sept tuiles de 20 x 20 alignées, une région chacune, point d'ancrage au milieu de la tuile.  Le
// define_region() du SDK prend le point d'ancrage en coordonnées de TEXTURE, donc c'est x + 10, pas 10.
void defineRegions() {
    select_texture(Sheet);
    for (int i = 0; i < 7; i++) {
        select_region(i);
        define_region(i * CellPx, 0, i * CellPx + CellPx - 1, CellPx - 1,
                      i * CellPx + CellPx / 2, CellPx / 2);
    }
}

void main() {
    defineRegions();
    highScore.load();
    Game game;
    game.run(new TitleScene());
}
```

[`steps/step5.cpp`](examples/snake/steps/step5.cpp) est ce jeu avec une ébauche de `HighScore` qui ne se souvient du meilleur score que jusqu'à la mise hors tension.

**Vous devriez maintenant voir** l'écran titre, une partie, un écran de fin de partie avec le score, et START pour une autre partie. Le meilleur score est conservé tant que la console est allumée.

## Étape 6 : un meilleur score sur la carte mémoire

La carte mémoire de Vircon32 est un stockage persistant séparé : ce qu'un jeu y écrit survit à une coupure de l'alimentation, et la carte peut passer d'une console à une autre. La carte est de la *mémoire* : quand une carte est insérée, ses 262 144 mots apparaissent à l'adresse `0x30000000` et se lisent et s'écrivent comme de la RAM ; la console les sauvegarde à la fin de chaque trame ([asmref](../asmref.fr.md#memcard)). Trois choses comptent :

* **Vérifiez d'abord qu'une carte est connectée.** Sans carte insérée, la page mémoire n'existe pas, et la lire ou y écrire est une erreur du processeur, pas un zéro. Le `card_is_connected()` du SDK est la vérification.
* **La carte est partagée par tous les jeux.** Selon la convention de la bibliothèque d'origine, les 20 premiers mots de la carte sont une **signature** qui indique quel jeu la possède ; que des zéros signifie une carte vierge. Un jeu vérifie la signature avant de se fier aux données, et ne doit pas écraser celles d'un autre jeu.
* **Des mots, pas des octets.** Un score, c'est un mot.

Le [`<v32/memcard.hpp>`](https://github.com/wedge1020/v32cxx) de v32cxx enveloppe cela sous la forme de `v32::MemoryCard` : un petit objet qui contient un pointeur vers *votre* signature (20 entiers), avec `is_ours()`, `is_blank()`, `claim()`, `load()` et `save()`. `claim()` n'écrit la signature que si la carte est vierge ou déjà à nous, donc la carte d'un autre jeu est refusée ; `load()` et `save()` comptent en mots après la signature, donc un décalage erroné ne peut pas l'endommager. Chaque appel revérifie qu'une carte est connectée, car elle peut être retirée à tout moment. Notre classe par-dessus, [`highscore.hpp`](examples/snake/highscore.hpp) :

```cpp
#pragma once
// highscore.hpp : HighScore, le meilleur score, conservé sur la carte mémoire d'une session à l'autre.
//
// Disposition sur la carte, en mots, comptés à partir de la fin de la signature de 20 mots de la carte :
//     0  nombre magique (dit « un enregistrement Snake, format 1 »)
//     1  le meilleur score
//     2  meilleur score XOR nombre magique (une somme de contrôle : un enregistrement endommagé échoue et est ignoré)
// La signature est ce qui marque la carte comme nôtre.  Une carte portant la signature d'un autre jeu n'est
// jamais touchée ; une carte vierge est revendiquée (notre signature écrite) à la première sauvegarde.

#include <v32/memcard.hpp>

enum RecordLayout { RecordMagic = 0x534E4B31, RecordWords = 3 };   // "SNK1"

int snakeSignature[20] = "V32CXX SNAKE";        // le texte, puis des zéros jusqu'à 20 mots

class HighScore {
public:
    int best;                  // le meilleur score connu : 0 tant qu'aucun enregistrement n'est chargé ou battu

    HighScore() : best(0) {}

    // Lit l'enregistrement, s'il y a une carte, qu'elle est à nous et que l'enregistrement est intact.
    // Renvoie true quand un enregistrement a été trouvé.
    bool load() {
        v32::MemoryCard card(snakeSignature);
        int record[RecordWords];
        if (!card.load(record, 0, RecordWords)) return false;       // pas de carte, ou pas notre carte
        if (record[0] != RecordMagic) return false;
        if (record[2] != (record[1] ^ RecordMagic)) return false;   // endommagé
        best = record[1];
        return true;
    }

    // Propose le score d'une partie terminée.  Un nouveau record est mémorisé et sauvegardé ; renvoie true dans ce cas.
    bool submit(int score) {
        if (score <= best) return false;
        best = score;
        save();
        return true;
    }

private:
    void save() {
        v32::MemoryCard card(snakeSignature);
        if (!card.claim()) return;            // pas de carte, ou celle d'un autre jeu : n'y touchez pas
        int record[RecordWords];
        record[0] = RecordMagic;
        record[1] = best;
        record[2] = best ^ RecordMagic;
        card.save(record, 0, RecordWords);
    }
};
```

* **La signature** est le texte `V32CXX SNAKE` complété par des zéros jusqu'à 20 mots (`int snakeSignature[20] = "V32CXX SNAKE";` : chaque caractère est un mot).
* **L'enregistrement** fait trois mots : un nombre magique qui nomme le format (`SNK1`, au cas où une version ultérieure du jeu changerait la disposition), le score, et le score XOR le nombre magique, une somme de contrôle. Un enregistrement qui échoue à l'un des deux tests est ignoré, donc une carte à moitié écrite ou modifiée à la main donne un meilleur score de 0 plutôt que des données aberrantes.
* **`load()`** est appelée une fois depuis `main`, pour que l'écran titre affiche le record ; **`submit()`** est appelée depuis `OverScene::enter()` avec chaque score final et ne sauvegarde qu'un nouveau record, donc la carte est écrite au plus une fois par partie.
* **Sans carte**, ou avec une **carte étrangère**, `load()` et `save()` ne font discrètement rien et le jeu garde le meilleur score en RAM pour la session.

> [!NOTE]
> Un `MemoryCard` est construit là où il est utilisé (une variable locale dans `load()` et `save()`), et ne contient qu'un pointeur vers le tableau de signature global. Il coûte un mot et aucune initialisation, et il ne peut pas devenir obsolète quand on change de carte.

### Tester la carte

`v32sim -M` charge un fichier de carte, y réécrit les modifications et exige que le fichier existe : un fichier de carte, ce sont les 8 caractères `V32-MEMC` suivis de 1 048 576 octets (262 144 mots) de données. Créez-en un vierge et jouez une partie avec une entrée scriptée qui mange une pomme puis fonce dans le mur (la nourriture est placée à partir d'une graine fixe, donc l'exécution est reproductible) :

```sh
$ python3 -c "open('card.bin','wb').write(b'V32-MEMC' + bytes(1048576))"
$ v32sim -B $BIOS --fast -q -r -x --max-frames=900 --screenshot-at=540 \
         --screenshot-file=over-%d.png -M card.bin \
         --input='Start@60-62,Up@70-71,Right@147-148' bin/snake.v32 </dev/null
[screenshot] frame 540: wrote over-540.png
```

![L'écran de fin de partie après la première partie : score 10, un nouveau record](images/snake-over.png)

Regardez à l'intérieur du fichier de carte (les mots 0 à 19 sont la signature, puis vient notre enregistrement de trois mots) :

```sh
$ python3 -c "
import struct
d = open('card.bin','rb').read()[8:]
w = struct.unpack('<%di' % (len(d)//4), d)[:23]
print(bytes(x for x in w[:20] if x).decode(), w[20:], hex(w[20]))"
V32CXX SNAKE (1397639985, 10, 1397639995) 0x534e4b31
```

La signature, le nombre magique `0x534e4b31` (`SNK1`), le score 10 et sa somme de contrôle. Maintenant une **seconde exécution**, un nouveau processus v32sim avec le même fichier de carte et aucune entrée, seulement l'horloge :

```sh
$ v32sim -B $BIOS --fast -q -r -x --max-frames=400 --screenshot-at=10 \
         --screenshot-file=title-%d.png -M card.bin bin/snake.v32 </dev/null
[screenshot] frame 10: wrote title-10.png
```

![L'écran titre de la seconde exécution : BEST 10, relu depuis la carte](images/snake-title.png)

Le titre affiche `BEST 10`, écrit par le premier processus et lu par le second. Et la protection : une carte portant la signature d'un autre jeu (`OTHER GAME`, avec un enregistrement à lui) est identique octet pour octet après la même partie, car `claim()` l'a refusée :

```sh
$ cmp foreign.bin foreign-after.bin && echo foreign card untouched
foreign card untouched
```

**Vous devriez maintenant voir** un meilleur score qui survit au redémarrage de l'émulateur, et une carte d'un autre jeu laissée intacte.

## Compilez et testez

Le jeu terminé, dans `examples/snake/` :

```sh
$ v32c++ -o obj/snake.c snake.cpp && ./Make.sh
...
BUILD SUCCESSFUL
$ ls bin
snake.v32  snakeOpt.v32
```

La compilation est propre (aucun avertissement de v32c++ ni de `compile`), et la disposition des fichiers est la disposition habituelle : les sources et `assets/` sont conservés, `bin/` et `obj/` se nettoient avec `rm -rf bin obj`.

Ce qui a été testé, entièrement dans v32sim :

* **Chaque étape** se compile et s'exécute, chacune vue sur une capture d'écran (la planche, le serpent qui avance, le serpent qui se dirige, le plateau avec sa pomme, les scènes) ; manger et grandir ont été vérifiés dans le jeu complet.
* **Le déplacement et la croissance**, par une entrée scriptée : six lignes vers le haut, vers la droite le long de la ligne du haut jusqu'à la pomme, manger, passer de quatre cases à cinq, score 10, puis le mur : fin de partie après la pause d'une seconde.
* **La carte** : l'exécution en deux processus ci-dessus, avec une carte vierge et avec une carte étrangère ; l'exécution **sans `-M`** (aucune carte connectée) se joue normalement.
* **Le coût**, d'après `--frame-stats` sur 700 trames avec une partie en cours : CPU en moyenne à 0,69 % du budget de la trame, avec un maximum de 6,85 % sur la trame qui construit la `PlayScene` (544 cases construites) ; GPU en moyenne à 5,5 %, 22 dessins au plus.

## Idées pour aller plus loin

* **Du son.** Un petit bip quand le serpent mange et une note grave à sa mort : `Sound` de la bibliothèque ([12. Son](12-sound.fr.md#une-classe-de-son)) ; `Board::step()` indique déjà à la scène ce qui s'est passé.
* **Une classe `Direction`** à la place de l'énumération `Dir` et du `% 4` : `opposite()`, `turnLeft()`, `turnRight()` ; un exercice pour mesurer ce que coûte une petite classe face à une énumération (chaque appel est un vrai appel).
* **Pause.** Une `PauseScene` qui n'appartient *pas* à `Game` (`game->change(pause, false)`) et rend la main à la `PlayScene`, qui ne doit alors pas lui appartenir non plus : l'indicateur `owned` de la bibliothèque existe pour cela.
* **Obstacles.** Marquez quelques cases de la `Grid` au début d'une partie : `placeFood()` et le test de collision les respectent déjà. (`freeCount()` reste juste lui aussi, car `mark()` compte chaque case qu'il marque.)
* **Mode bouclé.** Dans `Board::step()`, remplacez le test des murs par `n.x = (n.x + GridW) % GridW`, et de même pour `y`.
* **Deux serpents**, avec un second `Board` qui ne partage rien : un bon test pour savoir si les classes sont vraiment indépendantes.
* **Plusieurs records.** Un tableau de cinq scores dans l'enregistrement de la carte, avec le nombre magique et la somme de contrôle qui le couvrent en entier.

---

← [13. Tutoriel : Pong](13-tutorial-pong.fr.md) · [Index](README.fr.md) · [15. Tutoriel : un scroller](15-tutorial-scroller.fr.md) →
