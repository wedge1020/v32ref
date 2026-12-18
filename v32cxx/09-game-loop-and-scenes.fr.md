[English](09-game-loop-and-scenes.md) | [Español](09-game-loop-and-scenes.es.md) | **Français**

# 9. Boucle de jeu et scènes

Un jeu Vircon32 est une seule boucle qui tourne soixante fois par seconde : lire les entrées, déplacer les choses, dessiner, rendre le reste
de la trame à la console. Ce chapitre explique cette trame (ce que fait la console autour de votre code, et
ce que le budget de 250 000 cycles signifie pour le C++), construit les deux premières classes de la bibliothèque de jeu, **`Scene`** et
**`Game`**, montre comment les scènes s'enchaînent (titre, partie, fin de partie), mesure ce que coûtent par trame les fonctionnalités du C++, et
se termine par le générateur de nombres aléatoires de la console.

Il vous faut les étapes de compilation des chapitres [3](03-hello-world.fr.md) et [4](04-the-build-pipeline.fr.md), les classes et
fonctions virtuelles des [chapitres 6](06-classes-and-objects.fr.md) et [7](07-inheritance-and-virtual.fr.md), et, pour la
dernière partie de la section sur les scènes, un coup d'œil à la [mémoire](08-memory.fr.md). Les programmes se trouvent dans
[`examples/ch09-loop/`](examples/ch09-loop/) et utilisent la bibliothèque de [`examples/lib/`](examples/lib/README.fr.md) ; compilez
chacun avec `v32c++ -o obj/NAME.c NAME.cpp && ./Make.sh`, exactement comme au chapitre 4 (la bibliothèque ne demande aucune option :
voir [le README de la bibliothèque](examples/lib/README.fr.md#lutiliser)). Le matériel est décrit en profondeur dans le
[chapitre 7 de v32as](../v32as/07-game-loop-and-timing.fr.md) et dans la [référence de l'assembleur](../asmref.fr.md#déroulement-dune-trame) ;
ce chapitre couvre ce qu'ajoute le C++.

## Sommaire

- [Le modèle de trame](#le-modèle-de-trame)
- [Scènes](#scènes)
- [Le budget de cycles](#le-budget-de-cycles)
- [Nombres aléatoires](#nombres-aléatoires)
- [Assembler le tout](#assembler-le-tout)

## Le modèle de trame

La console exécute une **trame** à la fois, 60 par seconde. Au début d'une trame, elle fait avancer le compteur de trames,
remet le compteur de cycles à 0, recharge le budget de pixels du GPU, produit l'audio de cette trame et **verrouille l'état des
manettes**. Ensuite votre code s'exécute, une instruction par cycle, jusqu'à ce qu'il appelle `end_frame()` (le nom que donne le SDK à
l'instruction `wait`) ou qu'il ait utilisé **250 000 cycles**. La trame suivante commence au soixantième de seconde suivant, que
vous vous soyez arrêté tôt ou non.

```mermaid
sequenceDiagram
    participant H as Console
    participant C as Votre code
    H->>H: début de trame : compteurs, budget de pixels, audio, manettes verrouillées
    H->>C: exécution
    C->>C: update() : lire les entrées, déplacer les choses
    C->>C: draw() : clear_screen, dessiner les régions
    C->>H: end_frame()
    Note over H,C: le reste de la trame est sauté, la suivante commence à l'heure
```

Il en découle deux conséquences, qui ne dépendent pas du langage dans lequel vous écrivez :

* **Une trame qui finit tôt attend.** Un programme qui n'a besoin que d'un dixième du budget tourne quand même à 60 trames par
  seconde.
* **Une trame qui déborde ralentit le jeu.** Si plus de 250 000 cycles s'écoulent entre deux appels à `end_frame()`, le
  processeur est interrompu à la limite de la trame et continue dans la trame suivante. Rien n'est sauté et rien ne
  rattrape le retard : le jeu tourne à demi-vitesse, ou au tiers. [Le budget de cycles](#le-budget-de-cycles) le mesure.

La plus petite boucle complète n'a besoin d'aucune classe. C'est du C pur, que v32c++ accepte tel quel
(voir le [chapitre 3](03-hello-world.fr.md#dabord-un-programme-c)) :

```cpp
void main() {
    int x = 0;
    int dx = 4;
    int text[16];                          // une chaîne est un tableau de mots, un caractère par mot

    while (1) {
        // ----- mise à jour --------------------------------------------------------
        x += dx;
        if (x > screen_width - 100 || x < 0) dx = -dx;

        // ----- dessin -------------------------------------------------------------
        clear_screen(color_darkgray);
        print_at(x, 100, "FRAME LOOP");

        itoa(get_frame_counter(), text, 10);
        print_at(20, 300, "FRAME COUNTER:");
        print_at(170, 300, text);

        itoa(get_cycle_counter(), text, 10);   // cycles utilisés jusqu'ici DANS CETTE trame
        print_at(20, 320, "CYCLES SO FAR:");
        print_at(170, 320, text);

        end_frame();                           // rendre le reste de la trame
    }
}
```

![la boucle : un mot qui se déplace et les deux compteurs](images/ch09-loop.png)

Trois choses à remarquer. `end_frame()` est la *seule* chose qui cadence le jeu ; omettez-le et la boucle tourne
pendant les 250 000 cycles entiers de chaque trame, avec une image imprévisible. Le compteur de cycles affiché ici compte
les cycles *écoulés jusqu'ici dans cette trame* (il vaut 1 448 au moment où le texte est dessiné : la boucle est bon marché). Et le **compteur
de trames** compte les trames depuis la **mise sous tension** de la console, y compris les quelque 250 trames du logo du BIOS :
la capture d'écran a été prise à la trame 100 de la cartouche et affiche 351. Un jeu qui veut « les trames depuis mon démarrage »
tient son propre compteur, comme le fait `Game::frame` plus bas.

> [!NOTE]
> L'état des entrées est verrouillé une fois par trame, donc lire un bouton deux fois dans une trame donne la même réponse ; les commandes de dessin et
> de son sont vues comme un seul lot à la fin de la trame. Vous n'avez jamais à vous synchroniser avec quoi que ce soit : faites
> votre travail, appelez `end_frame()`.

Les règles de la boucle, toutes dictées par le matériel :

1. **Exactement un `end_frame()` par passage, atteint par tous les chemins.**
2. **Mettre à jour, puis dessiner.** Les deux lisent le même état ; les garder séparés vous permet de sauter le dessin (une pause, une
   transition) sans perturber la logique.
3. **Effacer, puis dessiner, à chaque trame.** L'écran n'est pas effacé pour vous ; un effacement coûte la moitié d'un écran du
   budget de pixels ([chapitre 10](10-graphics.fr.md#le-budget-de-pixels)).
4. **Terminez tout votre travail avant `end_frame()`** : ce que vous laissez inachevé se fait à la trame suivante, en retard.

## Scènes

Un jeu a des écrans (titre, partie, pause, fin de partie) et chacun veut que les deux mêmes questions soient posées à chaque trame : *qu'est-ce
qui change ?* et *à quoi cela ressemble-t-il ?* Le C utiliserait un `switch` sur une variable d'état (le [chapitre 7 de v32as](../v32as/07-game-loop-and-timing.fr.md#machines-à-états)
fait la même chose avec une table de sauts). Le C++ offre un meilleur outil : une **classe par écran**, toutes dérivées d'une même classe de base
abstraite, et une boucle qui tient un pointeur vers l'écran courant et appelle les deux mêmes fonctions virtuelles, quel que soit
cet écran. Ajouter un écran, c'est ajouter une classe ; rien d'autre ne change.

### L'écrire à la main

`handmade.cpp` construit cette conception sans bibliothèque. D'abord la classe de base : des fonctions virtuelles pures disent ce qu'un
écran *doit* faire, et un destructeur virtuel fait que `delete` sur un pointeur vers la base exécute le destructeur de la classe dérivée
([chapitre 7](07-inheritance-and-virtual.fr.md#fonctions-virtuelles)) :

```cpp
// Un écran du jeu.  Une classe virtuelle pure : elle dit seulement ce qu'on peut demander à une scène.
class Scene {
public:
    virtual ~Scene() {}
    virtual void update() = 0;
    virtual void draw() = 0;
};
```

Ensuite la boucle. Elle possède le pointeur vers la scène courante et change de scène **entre les trames**, jamais au milieu de l'une d'elles :

```cpp
class Game {
public:
    Scene *current;
    Scene *pending;

    Game() : current(0), pending(0) {}

    void change(Scene *next) { pending = next; }

    void run(Scene *first) {
        current = first;
        while (true) {
            current->update();
            clear_screen(color_black);
            current->draw();
            end_frame();
            if (pending != 0) {              // changer ENTRE les trames, jamais au milieu de l'une d'elles
                delete current;
                current = pending;
                pending = 0;
            }
        }
    }
};
```

Pourquoi ne pas changer immédiatement ? `change()` est appelé depuis l'intérieur du propre `update()` d'une scène. S'il supprimait la scène
courante sur-le-champ, le code continuerait à s'exécuter dans un objet qui n'existe plus : les fonctions membres
reviendraient dans de la mémoire libérée. Enregistrer la demande et y donner suite après `end_frame()` garantit que plus rien ne s'exécute quand
l'ancienne scène est supprimée. C'est le **changement différé** auquel aboutit tout système de scènes.

Les scènes elles-mêmes sont des classes dérivées ordinaires. Remarquez que `BoxScene::update()` est déclarée dans la classe et
définie *après* `CountScene`, car le `change()` de chaque scène nomme l'autre classe :

```cpp
class BoxScene : public Scene {
public:
    int x;
    int dx;
    BoxScene() : x(100), dx(3) {}
    void update();
    void draw() {
        select_texture(-1);
        select_region(256);                  // l'unique pixel blanc de la texture du BIOS
        set_drawing_scale(60.0, 60.0);
        draw_region_zoomed_at(x, 150);
    }
};

class CountScene : public Scene {
public:
    int count;
    CountScene() : count(0) {}
    void update() {
        count++;
        if (gamepad_button_start() == 1) game.change(new BoxScene());
    }
    void draw() {
        int text[16];
        itoa(count, text, 10);
        print_at(20, 20, "COUNTING (START SWITCHES SCENE)");
        print_at(20, 60, text);
    }
};

void BoxScene::update() {
    x += dx;
    if (x > 500 || x < 20) dx = -dx;
    if (gamepad_button_start() == 1) game.change(new CountScene());
}
```

`Game game;` en portée fichier est un **objet de portée fichier** : v32c++ le construit au début de `main()` et le détruit
quand `main()` se termine ([chapitre 6](06-classes-and-objects.fr.md#constructeurs-et-destructeurs)). Les scènes sont construites avec
`new` et libérées par la boucle, donc le jeu n'en tient jamais plus d'une à la fois.

La sortie ci-dessous est celle de l'ensemble de [`handmade.cpp`](examples/ch09-loop/handmade.cpp), reproduit ici en entier pour que rien n'en reste caché :

<details>
<summary>Le programme entier : <code>handmade.cpp</code></summary>

```cpp
// handmade.cpp : une classe de base Scene et une boucle Game écrites de zéro, sans bibliothèque.
// Deux scènes : un compteur qui compte les trames, et une boîte qui rebondit ; Start passe de l'une à l'autre.

#title "Ch 9: scenes by hand"
#version 1.0

#include "video.h"
#include "input.h"
#include "time.h"
#include "string.h"

// Un écran du jeu.  Une classe virtuelle pure : elle dit seulement ce qu'on peut demander à une scène.
class Scene {
public:
    virtual ~Scene() {}
    virtual void update() = 0;
    virtual void draw() = 0;
};

class Game;

// Possède la scène courante et fait tourner la boucle.
class Game {
public:
    Scene *current;
    Scene *pending;

    Game() : current(0), pending(0) {}

    void change(Scene *next) { pending = next; }

    void run(Scene *first) {
        current = first;
        while (true) {
            current->update();
            clear_screen(color_black);
            current->draw();
            end_frame();
            if (pending != 0) {              // changer ENTRE les trames, jamais au milieu de l'une d'elles
                delete current;
                current = pending;
                pending = 0;
            }
        }
    }
};

Game game;                                   // un objet de portée fichier : construit au démarrage de main()

class BoxScene : public Scene {
public:
    int x;
    int dx;
    BoxScene() : x(100), dx(3) {}
    void update();
    void draw() {
        select_texture(-1);
        select_region(256);                  // l'unique pixel blanc de la texture du BIOS
        set_drawing_scale(60.0, 60.0);
        draw_region_zoomed_at(x, 150);
    }
};

class CountScene : public Scene {
public:
    int count;
    CountScene() : count(0) {}
    void update() {
        count++;
        if (gamepad_button_start() == 1) game.change(new BoxScene());
    }
    void draw() {
        int text[16];
        itoa(count, text, 10);
        print_at(20, 20, "COUNTING (START SWITCHES SCENE)");
        print_at(20, 60, text);
    }
};

void BoxScene::update() {
    x += dx;
    if (x > 500 || x < 20) dx = -dx;
    if (gamepad_button_start() == 1) game.change(new CountScene());
}

void main() {
    game.run(new CountScene());
}
```

</details>

![une scène de compteur et une scène de boîte, que Start fait alterner](images/ch09-handmade.png)

### Ce que cela devient

Avec `-vv`, v32c++ commente le C qu'il écrit. Les fonctions virtuelles de `Scene` deviennent une **vtable** : une structure de
pointeurs de fonction, une instance partagée par classe, et un pointeur caché vers elle dans chaque objet :

```c
struct Scene_VTable {
    void(Scene *)* Scene__dtor__void;
    void(Scene *)* Scene__update__void;
    void(Scene *)* Scene__draw__void;
};

struct Scene {
    /* C has no built-in dynamic dispatch -- this pointer to a table of function pointers is how a virtual call finds the right override at runtime */
    Scene_VTable *vtable;
};
```

et les deux appels virtuels de la boucle sont des appels indirects à travers ce pointeur :

```c
        this->current->vtable->Scene__update__void(this->current);
        clear_screen(color_black);
        this->current->vtable->Scene__draw__void(this->current);
        end_frame();
```

Le coût de cette indirection est mesuré [plus bas](#le-budget-de-cycles) : 4 cycles de plus qu'un appel direct. Une scène
coûte un mot de plus par objet (le pointeur de vtable) et une petite table par classe.

### Les classes Scene et Game de la bibliothèque

Le fichier [`scene.hpp`](examples/lib/scene.hpp) de la bibliothèque reprend la même idée, avec ce que tout jeu finit par ajouter :

```cpp
// Un écran du jeu.  Dérivez-en et redéfinissez update() et draw().
class Scene {
public:
    Game *game;               // fixé par Game quand la scène devient la scène courante

    Scene() : game(0) {}
    virtual ~Scene() {}

    virtual void enter() {}   // la scène vient de devenir courante
    virtual void leave() {}   // une autre scène est sur le point de prendre le relais
    virtual void update() = 0;   // un pas de la logique du jeu (les entrées sont déjà lues)
    virtual void draw() = 0;     // peindre la trame (l'écran est déjà effacé)
};
```

* `enter()` et `leave()` sont des points d'accroche optionnels (une scène lance la musique dans `enter()`, l'arrête dans `leave()`) ;
  `update()` et `draw()` sont pures.
* La scène a un pointeur vers son `Game`, elle peut donc atteindre ce que partagent toutes les scènes sans variables globales.

`Game` porte cet état partagé et la boucle :

```cpp
class Game {
public:
    Gamepad pad1;
    Gamepad pad2;
    Random random;
    int frame;                // trames depuis le démarrage de run()
    int cycles;               // cycles CPU utilisés par la trame précédente, avant son end_frame()
    int background;           // la couleur avec laquelle l'écran est effacé à chaque trame

    Game() : pad1(0), pad2(1), frame(0), cycles(0), background(color_black),
             current(0), pending(0), pendingOwned(false), currentOwned(false), quitting(false) {}

    ~Game() {
        if (current != 0) {
            current->leave();
            if (currentOwned) delete current;
        }
    }

    // Demande une autre scène à partir du début de la trame suivante.  Si « owned » vaut true (par
    // défaut), Game supprime la scène qu'elle remplace, donc passez-en une créée avec « new » ; passez false pour
    // une scène qui vit ailleurs (une globale, ou une variable locale de main()).
    void change(Scene *next, bool owned = true) {
        pending = next;
        pendingOwned = owned;
    }

    void quit() { quitting = true; }

    // Exécute « first » puis les scènes qu'elle demande, une trame à la fois, jusqu'à quit().
    void run(Scene *first, bool owned = true) {
        change(first, owned);
        while (!quitting) {
            switchIfRequested();
            pad1.update();
            pad2.update();
            current->update();
            clear_screen(background);
            current->draw();
            cycles = get_cycle_counter();     // combien des 250 000 cette trame a utilisé
            end_frame();
            frame++;
        }
    }
```

À chaque trame, `run()` fait ceci : changer de scène si on l'a demandé (en exécutant `leave()` et `enter()`), lire les deux
manettes, `update()`, effacer avec `background`, `draw()`, mémoriser le nombre de cycles, `end_frame()`. Les manettes sont lues
*avant* `update()` et par la boucle, donc chaque scène voit les mêmes `game->pad1` et `game->pad2` à jour
([chapitre 11](11-input.fr.md)). `Game::cycles`, ce sont les cycles CPU utilisés par la trame (la démo de la bibliothèque l'affiche dans le coin de son écran : environ 4 600).

`change(next, owned)` prend une scène créée avec `new` et supprime l'ancienne pour vous quand `owned` vaut true (par
défaut) : le *propriétaire* d'un objet du tas est celui qui le supprime, et ici c'est la boucle qui est propriétaire, donc une scène
ne peut jamais fuir. Passez `false` pour une scène qui vit ailleurs (une globale ou une variable locale de `main()`), et `Game` la
laissera tranquille. Si le jeu se termine alors qu'une scène est courante, `~Game()` exécute son `leave()` et la supprime : du RAII à
l'échelle d'un écran entier.

```cpp
private:
    Scene *current;
    Scene *pending;
    bool pendingOwned;
    bool currentOwned;
    bool quitting;
```

### Une scène de titre, une scène de partie et une scène de fin de partie

`scenes.cpp` utilise les classes de la bibliothèque. Trois scènes passent de l'une à l'autre, donc deux d'entre elles doivent nommer une classe
définie plus loin : déclarez-la (`class PlayScene;`), définissez les classes, puis définissez les méthodes dans lesquelles
`new PlayScene()` apparaît *après* toutes les classes :

```cpp
class PlayScene;

class TitleScene : public Scene {
public:
    Text big;
    Text small;

    TitleScene() : big(color_yellow, 3), small(color_white, 1) {}

    void update();
    void draw() {
        big.drawCentered(120, "BOUNCE");
        small.drawCentered(220, "PRESS START");
    }
};

class OverScene : public Scene {
public:
    int bounces;
    Text big;
    Text small;

    OverScene(int count) : bounces(count), big(color_red, 3), small(color_white, 1) {}

    void update();
    void draw() {
        big.drawCentered(100, "TIME UP");
        small.draw(250, 190, "BOUNCES");
        small.number(340, 190, bounces);
        small.drawCentered(240, "START: AGAIN");
    }
};

class PlayScene : public Scene {
public:
    Vec2 pos;
    Vec2 vel;
    Rect court;
    Countdown timer;
    int bounces;
    Text hud;

    PlayScene() : pos(320.0, 180.0), vel(4.0, 3.0), court(20.0, 40.0, 600.0, 300.0),
                  timer(300), bounces(0), hud() {}

    void enter() { game->background = 0xFF301010; }
    void leave() { game->background = color_black; }

    void update() {
        pos += vel;
        if (pos.x < court.x || pos.x > court.right())  { vel.x = -vel.x; bounces++; }
        if (pos.y < court.y || pos.y > court.bottom()) { vel.y = -vel.y; bounces++; }
        timer.tick();
        if (timer.done()) game->change(new OverScene(bounces));
    }

    void draw() {
        frameBox(court, 2.0, color_gray);
        fillRect(pos.x - 8.0, pos.y - 8.0, 16.0, 16.0, color_orange);
        hud.draw(20, 10, "TIME");
        hud.number(80, 10, timer.left / 60);
    }
};

void TitleScene::update() {
    if (game->pad1.pressed(BtnStart)) game->change(new PlayScene());
}

void OverScene::update() {
    if (game->pad1.pressed(BtnStart)) game->change(new TitleScene());
}
```

La sortie ci-dessous est celle de l'ensemble de [`scenes.cpp`](examples/ch09-loop/scenes.cpp), reproduit ici en entier pour que rien n'en reste caché :

<details>
<summary>Le programme entier : <code>scenes.cpp</code></summary>

```cpp
// scenes.cpp : les classes Game et Scene de la bibliothèque : une scène de titre, une scène de partie et une
// scène de fin de partie qui s'enchaînent.  Partie : une balle rebondit pendant cinq secondes ; A sur le titre démarre.

#title "Ch 9: scenes"
#version 1.0

#include "../lib/gamelib.hpp"

class PlayScene;

class TitleScene : public Scene {
public:
    Text big;
    Text small;

    TitleScene() : big(color_yellow, 3), small(color_white, 1) {}

    void update();
    void draw() {
        big.drawCentered(120, "BOUNCE");
        small.drawCentered(220, "PRESS START");
    }
};

class OverScene : public Scene {
public:
    int bounces;
    Text big;
    Text small;

    OverScene(int count) : bounces(count), big(color_red, 3), small(color_white, 1) {}

    void update();
    void draw() {
        big.drawCentered(100, "TIME UP");
        small.draw(250, 190, "BOUNCES");
        small.number(340, 190, bounces);
        small.drawCentered(240, "START: AGAIN");
    }
};

class PlayScene : public Scene {
public:
    Vec2 pos;
    Vec2 vel;
    Rect court;
    Countdown timer;
    int bounces;
    Text hud;

    PlayScene() : pos(320.0, 180.0), vel(4.0, 3.0), court(20.0, 40.0, 600.0, 300.0),
                  timer(300), bounces(0), hud() {}

    void enter() { game->background = 0xFF301010; }
    void leave() { game->background = color_black; }

    void update() {
        pos += vel;
        if (pos.x < court.x || pos.x > court.right())  { vel.x = -vel.x; bounces++; }
        if (pos.y < court.y || pos.y > court.bottom()) { vel.y = -vel.y; bounces++; }
        timer.tick();
        if (timer.done()) game->change(new OverScene(bounces));
    }

    void draw() {
        frameBox(court, 2.0, color_gray);
        fillRect(pos.x - 8.0, pos.y - 8.0, 16.0, 16.0, color_orange);
        hud.draw(20, 10, "TIME");
        hud.number(80, 10, timer.left / 60);
    }
};

void TitleScene::update() {
    if (game->pad1.pressed(BtnStart)) game->change(new PlayScene());
}

void OverScene::update() {
    if (game->pad1.pressed(BtnStart)) game->change(new TitleScene());
}

void main() {
    Game game;
    game.run(new TitleScene());
}
```

</details>

![la scène de titre, la scène de partie et la scène de fin de partie](images/ch09-scenes.png)

Ce qu'il faut voir dans `PlayScene` : la position et la vitesse sont des **types valeur** `Vec2` avec `+=` ; le terrain est un `Rect` ;
un `Countdown` avance d'un cran par trame, donc « cinq secondes », c'est `timer(300)` (aucune horloge en jeu : la trame *est* l'horloge,
à exactement 60 par seconde) ; `enter()` et `leave()` changent la couleur de fond partagée. Le temps compté en trames est
déterministe : les mêmes entrées donnent toujours la même partie, ce qui le rend facile à tester avec
`v32sim --input`.

> [!TIP]
> Créez une scène avec `new` dans `change()` au moment où vous quittez l'ancienne, et mettez l'état propre à chaque visite dans son
> constructeur : `OverScene(bounces)` reçoit le score en argument, donc rien n'a besoin d'une globale. Une scène qui doit
> survivre (un menu de pause par-dessus une partie) est le cas d'usage de `owned = false`.

## Le budget de cycles

250 000 cycles par trame, c'est généreux pour du code compilé : quelques milliers d'instructions. Mais le C++ facilite la dépense
de cycles sans qu'on les voie, il vaut donc la peine de savoir ce que coûte chaque chose. `budget.cpp` chronomètre une exécution de
chaque opération entre deux lectures du compteur de cycles, en soustrayant les 8 cycles que coûtent les deux lectures elles-mêmes :

```cpp
#define MEASURE(n, stmt) { int t0 = get_cycle_counter(); stmt; int t1 = get_cycle_counter(); costs[n] = t1 - t0 - overhead; }
```

La sortie ci-dessous est celle de l'ensemble de [`budget.cpp`](examples/ch09-loop/budget.cpp), reproduit ici en entier pour que rien n'en reste caché :

<details>
<summary>Le programme entier : <code>budget.cpp</code></summary>

```cpp
// budget.cpp : ce que coûtent les choses, en cycles CPU.  Chaque opération est exécutée une fois entre deux lectures
// du compteur de cycles (le compteur lui-même coûte un peu : ce surcoût est mesuré et retiré).
// Le tableau est affiché à l'écran ; ce sont les nombres cités au chapitre 9.

#title "Ch 9: the cycle budget"
#version 1.0

#include "../lib/gamelib.hpp"

// Une scène dont update() ne fait rien, pour chronométrer un appel virtuel.
class Idle : public Scene {
public:
    void update() {}
    void draw() {}
};

class Plain {                         // le même appel sans « virtual »
public:
    void update() {}
};

class Point3 {                        // trois mots, pour une copie par valeur
public:
    float a;
    float b;
    float c;
    Point3() : a(1.0), b(2.0), c(3.0) {}
};

float takeByValue(Point3 p) { return p.a; }
float takeByRef(const Point3 &p) { return p.a; }

int costs[16];

// MEASURE(indice-du-libellé, instruction) : exécute l'instruction une fois et stocke son coût, surcoût retiré.
int overhead = 0;
#define MEASURE(n, stmt) { int t0 = get_cycle_counter(); stmt; int t1 = get_cycle_counter(); costs[n] = t1 - t0 - overhead; }

class BudgetScene : public Scene {
public:
    Text t;
    BudgetScene() : t() {}

    void enter() {
        int a = get_cycle_counter();
        int b = get_cycle_counter();
        overhead = b - a;

        Idle idle;
        Scene *scene = &idle;
        Plain plain;
        Vec2 u(1.0, 2.0);
        Vec2 v(3.0, 4.0);
        Vec2 w;
        Rect r1(0.0, 0.0, 10.0, 10.0);
        Rect r2(5.0, 5.0, 10.0, 10.0);
        Point3 p3;
        float f = 0.0;
        bool hit = false;
        int n = 0;

        costs[0] = overhead;
        MEASURE(1, plain.update());
        MEASURE(2, scene->update());
        MEASURE(3, w = u + v);
        MEASURE(4, u += v);
        MEASURE(5, f = u.length());
        MEASURE(6, hit = r1.overlaps(r2));
        MEASURE(7, n = game->random.range(0, 9));
        MEASURE(8, game->pad1.update());
        MEASURE(9, hit = game->pad1.pressed(BtnA));
        MEASURE(10, f = takeByValue(p3));
        MEASURE(11, f = takeByRef(p3));
        MEASURE(12, t.draw(0, 0, "TEN CHARS!"));
        MEASURE(13, t.number(0, 0, 12345));
        MEASURE(14, fillRect(0.0, 0.0, 10.0, 10.0, color_red));
        Vec2 *heap;
        MEASURE(15, heap = new Vec2(1.0, 2.0));
        delete heap;
    }

    void update() {}

    void label(int row, const char *name) {
        t.draw(40, 20 + row * 20, name);
        t.number(420, 20 + row * 20, costs[row]);
    }

    void draw() {
        label(0,  "two reads of the counter");
        label(1,  "direct call, empty");
        label(2,  "virtual call, empty");
        label(3,  "Vec2 w = u + v");
        label(4,  "Vec2 u += v");
        label(5,  "u.length()");
        label(6,  "Rect overlaps");
        label(7,  "Random range");
        label(8,  "Gamepad update");
        label(9,  "Gamepad pressed");
        label(10, "Point3 by value");
        label(11, "Point3 by reference");
        label(12, "Text draw 10 chars");
        label(13, "Text number");
        label(14, "fillRect");
        label(15, "new Vec2");
    }
};

void main() {
    Game game;
    game.run(new BudgetScene());
}
```

</details>

![coûts en cycles mesurés sur la console](images/ch09-budget.png)

| Opération | Cycles |
|---|---:|
| appel direct d'une méthode vide | 9 |
| appel **virtuel** d'une méthode vide | 13 |
| `Vec2 w = u + v` (renvoie un `Vec2` par valeur) | 48 |
| `u += v` (modifie `u` sur place) | 24 |
| `u.length()` (racine carrée comprise) | 49 |
| `Rect::overlaps` | 70 |
| `Random::range(0, 9)` | 46 |
| `Gamepad::update()` (lit 11 commandes) | 194 |
| `Gamepad::pressed(BtnA)` | 26 |
| `Point3` (3 mots) passé par valeur | 22 |
| le même passé par `const &` | 18 |
| `Text::draw`, 10 caractères | 806 |
| `Text::number(12345)` | 682 |
| `fillRect` | 88 |
| `new Vec2` (le `malloc` du SDK) | 142 |

Ce que cela nous dit, par ordre d'importance pratique :

* **Un appel virtuel coûte quelques cycles de plus qu'un appel direct** (4 ici) : un chargement supplémentaire du pointeur de vtable
  et un saut indirect. Ce n'est pas une raison d'éviter `virtual` dans le code d'un jeu ; c'est une raison de ne pas le mettre sur
  quelque chose qu'on appelle cent mille fois par trame ([chapitre 7](07-inheritance-and-virtual.fr.md#ce-que-coûte-un-appel-virtuel)).
* **Les types valeur sont bon marché mais pas gratuits.** `u + v` construit un nouveau `Vec2` et le recopie : deux fois le coût de `+=`.
  Dans une boucle interne, préférez la forme qui modifie sur place (`+=`) et passez les choses par `const &`. Passer trois mots par valeur
  coûte environ quatre cycles de plus que par référence : sans importance pour un appel, sensible pour dix mille.
* **Le texte est ce qui coûte cher** : environ 80 cycles par caractère (chaque glyphe est une sélection de région et un dessin).
  Un écran avec 400 caractères de texte dépense 32 000 cycles, un huitième de la trame. Ne dessinez que ce qui change
  quand vous le pouvez, et ne formatez pas de nombres que vous n'allez pas afficher.
* **`new` n'est pas gratuit** : 142 cycles pour un petit objet, plus le travail de `delete` et la comptabilité du tas.
  Créez les choses aux changements de scène, pas à chaque trame ; le [chapitre 8](08-memory.fr.md#réserves-dobjets) présente les réserves.
* Un `Gamepad::update()` coûte 194 cycles : rien d'inquiétant, et c'est la raison pour laquelle la classe lit la manette une fois par
  trame au lieu d'interroger le matériel à chaque question.

### Ce qui se passe quand vous débordez

`overrun.cpp` consomme une quantité de temps choisie à chaque trame et compte combien de tours de boucle du jeu tiennent dans 60
trames de la machine. Haut et Bas modifient la charge :

```cpp
    void update() {
        if (game->pad1.repeated(BtnUp, 20, 4))   work += WorkStep;
        if (game->pad1.repeated(BtnDown, 20, 4) && work > 0) work -= WorkStep;

        int s = sink;
        for (int i = 0; i < work; i++) s += i;         // le travail
        sink = s;

        pos.x += 4.0;                                  // un repère qui avance d'un pas fixe par TOUR
        if (pos.x > 620.0) pos.x = 0.0;
        cyclesUsed = get_cycle_counter();
    }
```

La sortie ci-dessous est celle de l'ensemble de [`overrun.cpp`](examples/ch09-loop/overrun.cpp), reproduit ici en entier pour que rien n'en reste caché :

<details>
<summary>Le programme entier : <code>overrun.cpp</code></summary>

```cpp
// overrun.cpp : ce qui se passe quand une trame a besoin de plus de 250 000 cycles.
// Haut / Bas modifient la quantité de travail faite à chaque trame ; la scène compte ses propres tours
// par rapport au compteur de trames de la console, pour que la perte de vitesse soit visible.

#title "Ch 9: overrunning the budget"
#version 1.0

#include "../lib/gamelib.hpp"

enum Load { WorkStep = 2000, FrameBudget = 250000 };

class OverrunScene : public Scene {
public:
    Text t;
    int work;                    // itérations de boucle consommées par trame (quelques cycles chacune)
    int sink;                    // empêche la boucle de consommation d'être « inutile »
    int windowStart;             // le compteur de trames de la machine au début de la fenêtre
    int loopsAtStart;            // le nombre de trames de ce jeu au début de la fenêtre
    int loopsPerSecond;          // combien de tours du jeu tiennent dans 60 trames de la machine
    int cyclesUsed;
    Vec2 pos;

    OverrunScene() : t(), work(0), sink(0), windowStart(0), loopsAtStart(0),
                     loopsPerSecond(0), cyclesUsed(0), pos(0.0, 300.0) {}

    void enter() {
        windowStart = get_frame_counter();
        loopsAtStart = game->frame;
    }

    void update() {
        if (game->pad1.repeated(BtnUp, 20, 4))   work += WorkStep;
        if (game->pad1.repeated(BtnDown, 20, 4) && work > 0) work -= WorkStep;

        int s = sink;
        for (int i = 0; i < work; i++) s += i;         // le travail
        sink = s;

        pos.x += 4.0;                                  // un repère qui avance d'un pas fixe par TOUR
        if (pos.x > 620.0) pos.x = 0.0;
        cyclesUsed = get_cycle_counter();
    }

    void draw() {
        if (get_frame_counter() - windowStart >= 60) {
            loopsPerSecond = game->frame - loopsAtStart;
            windowStart = get_frame_counter();
            loopsAtStart = game->frame;
        }
        t.draw(20, 20, "UP / DOWN: MORE / LESS WORK");
        t.draw(20, 60, "WORK ITERATIONS");  t.number(300, 60, work);
        t.draw(20, 90, "CYCLES THIS UPDATE"); t.number(300, 90, cyclesUsed);
        t.draw(20, 120, "BUDGET");           t.number(300, 120, FrameBudget);
        t.draw(20, 160, "LOOPS PER SECOND"); t.number(300, 160, loopsPerSecond);
        fillRect(pos.x, pos.y, 20.0, 20.0, color_green);
    }
};

void main() {
    Game game;
    game.run(new OverrunScene());
}
```

</details>

![la même boucle à 12 000 itérations et à 24 000](images/ch09-overrun.png)

| Travail par trame | Cycles par trame | Tours de jeu par seconde |
|---:|---:|---:|
| 0 | 536 | 60 |
| 12 000 itérations | 180 536 | 60 |
| 24 000 itérations | environ 360 000 | 30 |

À 12 000 itérations, le jeu utilise 180 536 de ses 250 000 cycles et conserve ses 60 tours par seconde ; à 24 000, la
trame a besoin d'environ 360 000 cycles, elle prend donc deux trames de la machine et le jeu tourne à 30 tours par seconde. Tout
ce que fait le jeu est plus lent, *y compris ses entrées et son son*, car la notion du temps du jeu est la boucle,
pas l'horloge. La dernière ligne (34 000) n'est pas 20 : le travail a besoin d'environ 2,04 trames, il en prend donc encore trois... et
l'arrondi se voit dans les comptes. Ce qu'il faut retenir : **le coût par trame est une falaise, pas une pente**. Un jeu
à 95 % du budget tourne parfaitement, et un jeu à 101 % tourne à demi-vitesse.

> [!WARNING]
> Vous ne pouvez pas voir un débordement depuis l'intérieur du programme, car le compteur de cycles repart à zéro à la trame suivante.
> Vérifiez-le en comparant votre propre compteur de tours au compteur de trames de la machine (comme le fait `overrun.cpp`), ou lancez
> `v32sim --frame-stats=FILE` ([chapitre 17](17-debugging.fr.md#déboguer-avec-v32sim)), qui liste les cycles de chaque
> trame et, dans sa colonne `end`, si la trame s'est terminée par un `wait` (`w`) ou a été interrompue par le budget (`b`).

Deux façons de rester sous le budget en C++ : rendre le travail par trame indépendant du nombre de *choses* qui n'ont pas
changé (un score dessiné seulement quand il change), et mesurer avec `Game::cycles` pendant le développement. Les jeux
de cette série l'affichent dans le coin de l'écran.

## Nombres aléatoires

La console a un seul générateur de nombres aléatoires : un registre matériel qui renvoie la valeur suivante d'un
générateur congruentiel linéaire chaque fois qu'on le lit (`rand()` dans `misc.h`), et qui prend une graine quand on y écrit
(`srand()`). La bibliothèque l'enveloppe dans `Random` :

```cpp
#pragma once
// random.hpp : Random, une fine classe au-dessus du générateur de nombres aléatoires de la console.
//
// Le générateur est un unique registre matériel (misc.h : rand() le lit, srand() y écrit), donc tous
// les objets Random partagent le même flux : la classe lui donne un plus joli visage, pas un état privé.

#include "misc.h"

class Random {
public:
    // Fixer la graine rend une exécution reproductible.  0 est ignoré par le matériel.
    void seed(int s) { srand(s); }

    // Une valeur brute dans 1 .. 2147483646 (jamais négative, jamais 0).
    int next() { return rand(); }

    // Un entier de lo à hi inclus.  Utilise % (les bits de poids faible du générateur sont faibles).
    int range(int lo, int hi) { return lo + rand() % (hi - lo + 1); }

    // Un flottant dans [0, 1).
    float unit() { return (rand() % 10000) / 10000.0; }

    // Vrai « percent » fois sur 100.
    bool chance(int percent) { return rand() % 100 < percent; }
};
```

Comme il s'agit d'un seul registre, *tous* les objets `Random`, et tous les appels à `rand()` où qu'ils soient, partagent le même flux. La
classe lui donne une interface plus agréable ; elle ne vous donne pas de générateurs indépendants. `random.cpp` affiche les premières valeurs
après deux graines et répartit 20 000 tirages de `range(0, 9)` dans dix casiers :

La sortie ci-dessous est celle de l'ensemble de [`random.cpp`](examples/ch09-loop/random.cpp), reproduit ici en entier pour que rien n'en reste caché :

<details>
<summary>Le programme entier : <code>random.cpp</code></summary>

```cpp
// random.cpp : le générateur de nombres aléatoires de la console : ses premières valeurs après réinitialisation, après une
// graine, et la régularité avec laquelle Random::range() répartit 20 000 tirages dans dix casiers.

#title "Ch 9: random numbers"
#version 1.0

#include "../lib/gamelib.hpp"

class RandomScene : public Scene {
public:
    int first[5];                 // les cinq premières valeurs brutes
    int seeded[3];                // et après seed(12345)
    int buckets[10];
    Text t;

    RandomScene() : t() {
        for (int i = 0; i < 10; i++) buckets[i] = 0;
    }

    void enter() {
        // Le générateur a déjà été utilisé par le BIOS avant le démarrage de cette cartouche, donc les
        // valeurs ne sont pas celles de la mise sous tension.  Fixer la graine les rend connues.
        game->random.seed(1);
        for (int i = 0; i < 5; i++) first[i] = game->random.next();
        game->random.seed(12345);
        for (int i = 0; i < 3; i++) seeded[i] = game->random.next();

        game->random.seed(2024);
        for (int i = 0; i < 20000; i++) buckets[game->random.range(0, 9)]++;
    }

    void update() {}

    void draw() {
        t.draw(20, 10, "AFTER SEED 1:");
        for (int i = 0; i < 5; i++) t.number(20 + i * 120, 34, first[i]);
        t.draw(20, 70, "AFTER SEED 12345:");
        for (int i = 0; i < 3; i++) t.number(20 + i * 120, 94, seeded[i]);

        t.draw(20, 130, "range(0, 9) x 20000 (BARS: COUNT / 14):");
        for (int i = 0; i < 10; i++) {
            int h = buckets[i] / 14;                       // environ 2000 tirages chacun : 143 pixels
            fillRect(40 + i * 56, 340 - h, 40, h, color_cyan);
            t.number(40 + i * 56, 340 - h - 24, buckets[i]);
        }
    }
};

void main() {
    Game game;
    game.run(new RandomScene());
}
```

</details>

![les valeurs après une graine, et la répartition de range(0, 9)](images/ch09-random.png)

Des faits que confirme la capture d'écran :

* Après `seed(1)`, le flux est exactement 1, 48271, 182605794, 1291394886, 1914720637 (le générateur `minstd` :
  `next = current * 48271 mod 2147483647`) ; après `seed(12345)`, il commence par 12345, 595905495, 1558181227. **Même graine,
  même partie** : fixez une graine constante pour rendre un bogue reproductible et un test répétable.
* Les valeurs sont comprises entre 1 et 2 147 483 646 : jamais 0, jamais négatives. Ainsi `rand() % n` n'est jamais biaisé par un
  problème de signe, et `range(lo, hi)` vaut `lo + rand() % (hi - lo + 1)`.
* Les dix casiers, où l'on attendait 2 000 tirages chacun, en ont reçu entre 1 960 et 2 063. C'est à cela que ressemble le hasard ; ce
  n'est pas un défaut.
* Le générateur vaut 1 à la mise sous tension, mais le BIOS l'a déjà utilisé avant le démarrage de votre cartouche, donc un jeu sans graine
  ne part pas d'un état connu. Pour jouer différemment à chaque fois, prenez comme graine quelque chose qui varie :
  le **compteur de trames au moment où le joueur appuie sur Start** est le choix classique (le temps que met le joueur
  à appuyer sur un bouton est la source d'entropie). Pour jouer de la même façon à chaque fois, fixez une graine constante dans `main()`.

> [!NOTE]
> La [référence de l'assembleur](../asmref.fr.md#rng) avertit que les bits de poids faible de ce genre de générateur sont faibles, et
> conseille de prendre le reste d'une division par un nombre (`rand() % n`) plutôt que d'appliquer un masque (`rand() & 7`). Tout `Random`
> fait la première chose.

## Assembler le tout

Les pièces de ce chapitre forment une seule image : un `Game` exécute une `Scene` à chaque trame ; une scène est une classe avec
`update()` et `draw()` ; le changement de scène est différé jusqu'à la limite de la trame et libère l'ancienne scène ; le temps se compte en
trames ; le budget est de 250 000 cycles par trame, et 4 d'entre eux font un appel virtuel. Chaque jeu de cette série
part de `Game::run(new TitleScene())`.

Le [chapitre 10](10-graphics.fr.md) remplit `draw()` avec des sprites, et les deux suivants donnent à la scène ses entrées et son son.

---

← [8. Mémoire](08-memory.fr.md) · [Index](README.fr.md) · [10. Graphismes](10-graphics.fr.md) →
