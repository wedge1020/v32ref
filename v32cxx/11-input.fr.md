[English](11-input.md) | [Español](11-input.es.md) | **Français**

# 11. Entrées

Une manette Vircon32 compte onze commandes (les quatre directions de la croix directionnelle, Start, A, B, X, Y, L, R), et la console
en a quatre. Le matériel ne vous dit pas « un bouton a été appuyé » ; il vous dit depuis combien de trames une commande est
dans son état actuel, et tout le reste (maintenu, appuyé, relâché, répétition automatique) est de l'arithmétique sur ce nombre.
Ce chapitre montre ce que renvoie une lecture, puis construit par-dessus la classe **`Gamepad`** de la bibliothèque, et en utilise
deux instances pour deux joueurs.

Il vous faut le [chapitre 9](09-game-loop-and-scenes.fr.md) (`Game` lit les manettes une fois par trame). Le matériel, port par
port, est décrit dans le [chapitre 9 de v32as](../v32as/09-input.fr.md) et dans la [référence de l'assembleur](../asmref.fr.md#input). Les programmes se trouvent dans
[`examples/ch11-input/`](examples/ch11-input/) ; compilez chacun avec `v32c++ -o obj/NAME.c NAME.cpp && ./Make.sh`.

## Sommaire

- [Ce que renvoie une lecture](#ce-que-renvoie-une-lecture)
- [Une classe de manette](#une-classe-de-manette)
- [Deux joueurs](#deux-joueurs)
- [Tester les entrées sans manette](#tester-les-entrées-sans-manette)
- [Assembler le tout](#assembler-le-tout)

## Ce que renvoie une lecture

Le SDK lit une commande par une fonction par commande (`gamepad_left()`, `gamepad_button_a()`, ...) qui agissent sur la
**manette sélectionnée** (`select_gamepad(0..3)`). Chacune renvoie un **nombre de trames signé** qui ne vaut jamais exactement zéro dans
le sens « appuyé » :

* **supérieur à 0** : appuyé, depuis ce nombre de trames. **1 est la trame où il s'est enfoncé.**
* **0 ou moins** : non appuyé, depuis ce nombre de trames. **-1 est la trame où il a été relâché.** Une manette que personne n'a touchée renvoie
  -3600 (les comptes sont limités à +/-3600, une minute).

Ainsi, « est-il enfoncé » s'écrit `> 0`, « vient-il d'être appuyé » `== 1` et « vient-il d'être relâché » `== -1`. La croix directionnelle ne peut pas
signaler Gauche et Droite (ni Haut et Bas) en même temps : appuyer sur l'une relâche l'opposée. Tout cela est verrouillé une fois par
trame, au début de celle-ci, donc deux lectures dans la même trame concordent. `gamepad_is_connected()` est un simple oui/non, et une manette
qui n'est pas connectée ignore les entrées et continue de renvoyer -3600.

`monitor.cpp` montre les nombres bruts en n'utilisant rien d'autre que le SDK, en syntaxe C pure (une fonction avec un paramètre
tableau, une boucle `while (1)`) :

```cpp
void show(int row, int *label, int value) {
    int text[16];
    print_at(40, 40 + row * 22, label);
    itoa(value, text, 10);
    print_at(200, 40 + row * 22, text);
}

void main() {
    while (1) {
        clear_screen(color_black);
        select_gamepad(0);

        print_at(40, 10, "GAMEPAD 0   CONNECTED:");
        print_at(300, 10, gamepad_is_connected() ? "YES" : "NO");

        show(0,  "LEFT",  gamepad_left());
        show(1,  "RIGHT", gamepad_right());
        show(2,  "UP",    gamepad_up());
        show(3,  "DOWN",  gamepad_down());
        show(4,  "START", gamepad_button_start());
        show(5,  "A",     gamepad_button_a());
        show(6,  "B",     gamepad_button_b());
        show(7,  "X",     gamepad_button_x());
        show(8,  "Y",     gamepad_button_y());
        show(9,  "L",     gamepad_button_l());
        show(10, "R",     gamepad_button_r());

        print_at(40, 300, ">0: HELD FOR N FRAMES (1 = JUST PRESSED)");
        print_at(40, 322, "<=0: UP FOR N FRAMES (-1 = JUST RELEASED)");
        end_frame();
    }
}
```

![à gauche : comptes bruts avec A maintenu 21 trames et Droite 11 ; à droite : le tableau de la classe Gamepad](images/ch11-monitor-gamepad.png)

Dans la moitié gauche de l'image, prise 20 trames après l'enfoncement de A (le script maintient A à partir de la trame 10) et 10 trames après celui de Droite, A
vaut 21, Droite vaut 11 et tout le reste vaut -3600. Appuyez sur un bouton et relâchez-le vous-même, et regardez un compte
grimper, puis basculer à -1 pendant une seule trame et descendre : cette unique trame à -1 est votre seule chance de voir le relâchement.

> [!NOTE]
> Le SDK a aussi `gamepad_direction(&dx, &dy)`, qui remplit deux entiers avec -1, 0 ou 1 d'après la croix directionnelle, et
> `gamepad_direction_normalized()` pour des flottants dont la diagonale a une longueur de 1. Le `<v32/input.hpp>` de v32cxx enveloppe le SDK
> avec des valeurs `Button` typées et un `GamepadScope` (un objet RAII qui sélectionne une manette et rétablit la
> précédente à l'accolade fermante ; voir le [chapitre 6](06-classes-and-objects.fr.md#constructeurs-et-destructeurs)). La bibliothèque de cette série garde son propre `Gamepad`, plus petit, pour
> fonctionner avec les seuls en-têtes du SDK.

## Une classe de manette

Lire onze commandes avec onze appels de fonction, et se souvenir de la manette sélectionnée, c'est exactement ce à quoi sert une classe. `Gamepad`
contient un numéro de manette et les onze comptes, les rafraîchit dans `update()`, et répond à toutes les questions à partir de
l'instantané stocké :

```cpp
#pragma once
// gamepad.hpp : Gamepad, un instantané des commandes d'une manette avec maintenu / appuyé / relâché.
//
// La console verrouille les manettes une fois par trame et chaque commande se lit comme un NOMBRE DE TRAMES SIGNÉ :
// +N = maintenue depuis N trames (1 est la trame où elle s'est enfoncée), -N = relâchée depuis N trames (-1 est la trame
// où elle a été lâchée ; une manette que personne n'a touchée renvoie -3600).  Gamepad lit les onze commandes dans
// un tableau dans update(), pour que toutes les questions d'une trame voient le même état.

#include "input.h"

enum Btn {
    BtnLeft, BtnRight, BtnUp, BtnDown,
    BtnStart, BtnA, BtnB, BtnX, BtnY, BtnL, BtnR,
    BtnCount
};

class Gamepad {
public:
    int id;                  // 0..3, laquelle des quatre manettes de la console
    bool isConnected;
    int state[BtnCount];     // les nombres de trames signés, indexés par Btn

    Gamepad(int padId = 0) : id(padId), isConnected(false) { clear(); }

    // Lit la manette.  À appeler une fois au début de chaque trame, avant que quoi que ce soit ne pose une question.
    void update() {
        int previous = get_selected_gamepad();
        select_gamepad(id);
        isConnected = gamepad_is_connected();
        state[BtnLeft]  = gamepad_left();
        state[BtnRight] = gamepad_right();
        state[BtnUp]    = gamepad_up();
        state[BtnDown]  = gamepad_down();
        state[BtnStart] = gamepad_button_start();
        state[BtnA]     = gamepad_button_a();
        state[BtnB]     = gamepad_button_b();
        state[BtnX]     = gamepad_button_x();
        state[BtnY]     = gamepad_button_y();
        state[BtnL]     = gamepad_button_l();
        state[BtnR]     = gamepad_button_r();
        select_gamepad(previous);
    }

    int  frames(Btn b) const   { return state[b]; }          // le compte signé brut
    bool held(Btn b) const     { return state[b] > 0; }      // enfoncé en ce moment
    bool pressed(Btn b) const  { return state[b] == 1; }     // enfoncé à cette trame
    bool released(Btn b) const { return state[b] == -1; }    // relâché à cette trame

    // Vrai à la trame de l'appui, puis de nouveau après « delay » trames et toutes les « interval »
    // trames ensuite : la répétition automatique d'un clavier ou d'un curseur de menu.
    bool repeated(Btn b, int delay, int interval) const {
        int n = state[b];
        if (n == 1) return true;
        return n > delay && (n - delay) % interval == 0;
    }

    int dx() const { return held(BtnRight) - held(BtnLeft); }    // -1, 0 ou 1
    int dy() const { return held(BtnDown) - held(BtnUp); }       // y croît vers le bas

private:
    void clear() {
        for (int i = 0; i < BtnCount; i++) state[i] = -3600;
    }
};
```

Points de conception :

* **Un instantané.** `update()` lit toutes les commandes une fois ; `held`, `pressed` et `released` ne font que consulter le tableau.
  Toutes les questions d'une trame concordent, une scène n'a jamais à se soucier de savoir si une autre scène a sélectionné une autre manette, et le
  coût n'est payé qu'une fois (les 194 cycles mesurés au [chapitre 9](09-game-loop-and-scenes.fr.md#le-budget-de-cycles)).
* **`update()` rétablit la sélection.** Il lit d'abord `get_selected_gamepad()` et la remet en place, si bien qu'un `Gamepad` peut
  être utilisé à côté de code d'entrée SDK brut sans le perturber.
* **Le bouton est une énumération.** `Btn` nomme les commandes et sert aussi d'indice dans le tableau. `BtnCount` est la taille du
  tableau, selon l'astuce habituelle des énumérations pour dire « combien ».
* **`repeated(b, delay, interval)`** est la répétition automatique façon clavier, construite à partir du seul nombre de trames : vraie à la
  trame de l'appui, puis après `delay` trames et toutes les `interval` trames tant que le bouton reste enfoncé. Aucun état supplémentaire n'est conservé, car le compte *est* l'état.
* **`dx()` et `dy()`** transforment la croix directionnelle en -1/0/1, prêts à être multipliés par une vitesse. `held()` renvoie un `bool`, et
  `bool - bool` est un entier en C, donc l'expression `held(BtnRight) - held(BtnLeft)` fonctionne telle quelle.

La classe est aussi l'endroit où, un jour, les entrées pourraient venir d'ailleurs (une démo enregistrée pour un mode attraction, un
joueur en réseau) : le jeu demande `pad.pressed(BtnA)` et ne se soucie pas de la provenance des nombres.

`Game` en possède deux (`pad1`, `pad2`) et les met à jour avant chaque `update()`. `gamepad.cpp` est un tableau de toutes les
commandes et un curseur de menu piloté par `repeated()` :

```cpp
class PadScene : public Scene {
public:
    Text t;
    Text hot;
    int cursor;
    int pressedCount;     // combien de fois A a été appuyé
    int releasedCount;

    PadScene() : t(), hot(color_yellow, 1), cursor(0), pressedCount(0), releasedCount(0) {}

    void update() {
        Gamepad &pad = game->pad1;
        // répétition automatique : premier déplacement tout de suite, puis après 20 trames, puis toutes les 5 trames
        if (pad.repeated(BtnDown, 20, 5) && cursor < 7) cursor++;
        if (pad.repeated(BtnUp, 20, 5) && cursor > 0)   cursor--;
        if (pad.pressed(BtnA))  pressedCount++;
        if (pad.released(BtnA)) releasedCount++;
    }

    void row(int i, const char *name, Btn b) {
        Gamepad &pad = game->pad1;
        Text &x = pad.held(b) ? hot : t;
        int y = 40 + i * 22;
        x.draw(40, y, name);
        x.number(120, y, pad.frames(b));
        if (pad.held(b))     x.draw(220, y, "H");
        if (pad.pressed(b))  x.draw(250, y, "P");
        if (pad.released(b)) x.draw(280, y, "R");
    }

    void draw() {
        t.draw(40, 10, "BUTTON   FRAMES   H   P   R");
        row(0, "LEFT", BtnLeft);   row(1, "RIGHT", BtnRight);
        row(2, "UP", BtnUp);       row(3, "DOWN", BtnDown);
        row(4, "START", BtnStart); row(5, "A", BtnA);
        row(6, "B", BtnB);         row(7, "X", BtnX);
        row(8, "Y", BtnY);         row(9, "L", BtnL);
        row(10, "R", BtnR);

        t.draw(360, 10, "MENU (AUTO-REPEAT)");
        for (int i = 0; i < 8; i++) {
            if (i == cursor) fillRect(360, 40 + i * 24, 200, 22, color_blue);
            t.draw(372, 44 + i * 24, "ITEM");
            t.number(432, 44 + i * 24, i + 1);
        }
        t.draw(360, 270, "A PRESSED");   t.number(480, 270, pressedCount);
        t.draw(360, 294, "A RELEASED");  t.number(480, 294, releasedCount);
    }
};
```

La moitié droite de la capture d'écran ci-dessus a été prise après avoir maintenu Bas pendant 40 trames et appuyé une fois sur A : le curseur est allé
au septième élément (un pas tout de suite, puis un toutes les 5 trames après un délai de 20 trames), le tableau montre `START` maintenu avec
31 trames et `H`, et `DOWN` à -29, le nombre de trames depuis son relâchement. Les compteurs de A en bas du menu
comptent un appui et un relâchement : chacun de ces deux événements dure exactement une trame.

> [!TIP]
> `pressed()` se déclenche à la trame où le bouton s'enfonce, donc un appui est un seul événement même si le joueur maintient le bouton une
> seconde. C'est le bon test pour « sauter », « tirer une fois », « choisir un élément de menu », « pause ». Utilisez `held()` pour
> « marcher » et « tirer en continu ». Utilisez `released()` pour « relâcher pour lâcher un tir chargé ».

## Deux joueurs

Deux joueurs, c'est une classe utilisée deux fois. Un `Player` contient un **pointeur vers son `Gamepad`** (pas une copie : une copie serait un
instantané qui ne se met jamais à jour), son propre vaisseau et un compteur. Le même `update()` sert aux deux :

```cpp
class Player {
public:
    Gamepad *pad;
    Sprite ship;
    int presses;
    int color;

    Player(Gamepad *p, float x, int c) : pad(p), presses(0), color(c) {
        ship = Sprite(sheet, 0);
        ship.pos = Vec2(x, 200.0);
        ship.tint = c;
        ship.setScale(2.0);
    }

    void update() {
        if (!pad->isConnected) return;
        ship.pos += Vec2(pad->dx(), pad->dy()) * 4.0;
        if (pad->held(BtnL)) ship.angle -= 0.06;
        if (pad->held(BtnR)) ship.angle += 0.06;
        if (pad->pressed(BtnA)) presses++;
    }

    void draw(int hudX) {
        Text t(color, 1);
        if (pad->isConnected) {
            ship.draw();
            t.draw(hudX, 10, "PRESSES");
            t.number(hudX + 80, 10, presses);
        } else {
            t.draw(hudX, 10, "NOT CONNECTED");
        }
    }
};
```

Le joueur 1 utilise `game->pad1` (manette 0), le joueur 2 `game->pad2` (manette 1). `isConnected` permet à un jeu de décider quoi faire d'une manette qui n'est pas
branchée : celui-ci saute la mise à jour et affiche « NOT CONNECTED » au lieu du vaisseau. La scène construit ses joueurs dans
`enter()` car elle a besoin de `game`, que la boucle fixe juste avant `enter()`, et elle les supprime dans son destructeur,
pour que rien ne fuie quand la scène est remplacée :

```cpp
class TwoScene : public Scene {
public:
    Player *p1;
    Player *p2;

    TwoScene() : p1(0), p2(0) {}
    ~TwoScene() { delete p1; delete p2; }

    void enter() {
        p1 = new Player(&game->pad1, 160.0, color_cyan);
        p2 = new Player(&game->pad2, 480.0, color_orange);
    }
    void update() { p1->update(); p2->update(); }
    void draw() { p1->draw(20); p2->draw(380); }
};
```

La sortie ci-dessous est celle de l'ensemble de [`gamepad.cpp`](examples/ch11-input/gamepad.cpp), reproduit ici en entier pour que rien n'en reste caché :

<details>
<summary>Le programme entier : <code>gamepad.cpp</code></summary>

```cpp
// gamepad.cpp : la classe Gamepad.  Un tableau de toutes les commandes (compte brut, maintenue, appuyée,
// relâchée) et un curseur de menu déplacé avec répétition automatique.

#title "Ch 11: the Gamepad class"
#version 1.0

#include "../lib/gamelib.hpp"

class PadScene : public Scene {
public:
    Text t;
    Text hot;
    int cursor;
    int pressedCount;     // combien de fois A a été appuyé
    int releasedCount;

    PadScene() : t(), hot(color_yellow, 1), cursor(0), pressedCount(0), releasedCount(0) {}

    void update() {
        Gamepad &pad = game->pad1;
        // répétition automatique : premier déplacement tout de suite, puis après 20 trames, puis toutes les 5 trames
        if (pad.repeated(BtnDown, 20, 5) && cursor < 7) cursor++;
        if (pad.repeated(BtnUp, 20, 5) && cursor > 0)   cursor--;
        if (pad.pressed(BtnA))  pressedCount++;
        if (pad.released(BtnA)) releasedCount++;
    }

    void row(int i, const char *name, Btn b) {
        Gamepad &pad = game->pad1;
        Text &x = pad.held(b) ? hot : t;
        int y = 40 + i * 22;
        x.draw(40, y, name);
        x.number(120, y, pad.frames(b));
        if (pad.held(b))     x.draw(220, y, "H");
        if (pad.pressed(b))  x.draw(250, y, "P");
        if (pad.released(b)) x.draw(280, y, "R");
    }

    void draw() {
        t.draw(40, 10, "BUTTON   FRAMES   H   P   R");
        row(0, "LEFT", BtnLeft);   row(1, "RIGHT", BtnRight);
        row(2, "UP", BtnUp);       row(3, "DOWN", BtnDown);
        row(4, "START", BtnStart); row(5, "A", BtnA);
        row(6, "B", BtnB);         row(7, "X", BtnX);
        row(8, "Y", BtnY);         row(9, "L", BtnL);
        row(10, "R", BtnR);

        t.draw(360, 10, "MENU (AUTO-REPEAT)");
        for (int i = 0; i < 8; i++) {
            if (i == cursor) fillRect(360, 40 + i * 24, 200, 22, color_blue);
            t.draw(372, 44 + i * 24, "ITEM");
            t.number(432, 44 + i * 24, i + 1);
        }
        t.draw(360, 270, "A PRESSED");   t.number(480, 270, pressedCount);
        t.draw(360, 294, "A RELEASED");  t.number(480, 294, releasedCount);
    }
};

void main() {
    Game game;
    game.run(new PadScene());
}
```

</details>

![joueur 1 (cyan) et joueur 2 (orange) : chacun se dirige avec sa propre manette](images/ch11-twoplayers.png)

L'exécution de l'image envoie à la première manette `Right@10-60,Up@30-50` plus deux appuis sur A, et à la seconde `Left@10-60,R@40-80`
plus un A : le joueur 1 (cyan) est allé vers le haut et la droite, avec deux appuis ; le joueur 2 (orange) est allé vers la gauche et a tourné dans le sens horaire avec R,
avec un appui.

> [!NOTE]
> Le numéro d'une manette est son **port**, pas un « joueur » : un jeu devrait dire « la manette 0 est le joueur 1 » à un seul endroit (ici, dans le
> `enter()` de la scène). Quand un jeu a besoin d'un mode à un joueur, accepter les entrées de n'importe quelle manette connectée revient à boucler sur les quatre
> `Gamepad` : la bibliothèque en garde deux, ce dont ont besoin les jeux des tutoriels.

## Tester les entrées sans manette

Vous n'avez pas besoin de matériel pour tester les entrées. `v32sim` accepte un script par manette : `--input='Start@60-62,Up@100-140'` maintient Start pendant
les trames 60 à 62 et Haut de la trame 100 à la trame 140 de la **cartouche** (la trame 0 est la première trame de la cartouche, le logo du BIOS n'est
pas compté), et `--input2=...` fait de même pour la seconde manette. Toutes les captures d'écran de ce chapitre proviennent
d'exécutions comme

```sh
v32sim -B $BIOS --fast -q -r -x --max-frames=700 --screenshot-at=30 \
       --screenshot-file=shot-%d.png --input='A@10-40,Right@20-70,B@50-51' bin/monitor.v32 </dev/null
```

donc la *même* entrée produit la *même* partie à chaque fois : un script d'entrée plus une graine aléatoire fixe passée à `seed()` constitue un test
automatisé d'un jeu entier. (`--max-frames` compte le logo du BIOS, environ 250 trames, demandez donc 700 environ.)

## Assembler le tout

| Question | Réponse |
|---|---|
| Le bouton est-il enfoncé ? | `pad.held(BtnA)` : compte > 0 |
| S'est-il enfoncé à cette trame ? | `pad.pressed(BtnA)` : compte == 1 |
| A-t-il été relâché à cette trame ? | `pad.released(BtnA)` : compte == -1 |
| Se déplacer avec la croix directionnelle | `pos += Vec2(pad.dx(), pad.dy()) * speed` |
| Curseur de menu | `pad.repeated(BtnDown, 20, 5)` |
| Deux joueurs | deux `Gamepad`, chaque `Player` a un pointeur vers le sien |

Le clavier et la souris demandent du matériel supplémentaire (un périphérique v32io) : ils sont traités au [chapitre 18](18-advanced-features.fr.md), celui des
fonctionnalités avancées de cette série, et dans le propre [`docs/V32IO.md`](https://github.com/wedge1020/v32cxx/blob/main/docs/V32IO.md) de v32cxx. Le [chapitre 12](12-sound.fr.md) donne
au jeu son son.

---

← [10. Graphismes](10-graphics.fr.md) · [Index](README.fr.md) · [12. Son](12-sound.fr.md) →
