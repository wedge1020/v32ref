[English](05-cpp-on-vircon32.md) | [Español](05-cpp-on-vircon32.es.md) | **Français**

# 5. Le C++ sur Vircon32

Les quatre premiers chapitres ont fait tourner un programme. Celui-ci porte sur le **langage** dans lequel
vous l'écrivez : le C++ qu'accepte v32cxx, ce que devient chaque construction dans le C que voit finalement
le compilateur Vircon32, ce qu'elle coûte sur une machine où chaque valeur fait un mot de 32 bits, et où se
trouvent les limites. Les chapitres [6](06-classes-and-objects.fr.md), [7](07-inheritance-and-virtual.fr.md) et
[8](08-memory.fr.md) traitent ensuite en profondeur la moitié orientée objet (classes, fonctions virtuelles,
mémoire) ; ce chapitre couvre tout ce qui les entoure.

Il vous faut une chaîne d'outils fonctionnelle ([chapitre 2](02-installing.fr.md)) et les étapes de compilation
du [chapitre 3](03-hello-world.fr.md) et du [chapitre 4](04-the-build-pipeline.fr.md). Les programmes se trouvent
dans [`examples/ch05-language/`](examples/ch05-language/README.fr.md). La plupart affichent leurs résultats sous forme
de lignes de texte grâce au petit utilitaire `show.hpp` (pour qu'une capture d'écran constitue toute la
sortie), et chaque nombre de ce chapitre est une vraie sortie de `v32sim`.

## Sommaire

- [Comment lire les exemples](#comment-lire-les-exemples)
- [Les types et la machine à mots](#les-types-et-la-machine-à-mots)
- [Références](#références)
- [Surcharge](#surcharge)
- [Espaces de noms](#espaces-de-noms)
- [const et friend](#const-et-friend)
- [Chaînes et tableaux](#chaînes-et-tableaux)
- [En quoi il est abaissé](#en-quoi-il-est-abaissé)
- [Ce que cela coûte](#ce-que-cela-coûte)
- [Les particularités que gère le transpileur](#les-particularités-que-gère-le-transpileur)
- [C et C++ ensemble](#c-et-c-ensemble)
- [Ce qui n'est pas là](#ce-qui-nest-pas-là)
- [Résumé](#résumé)

## Comment lire les exemples

Chaque exemple se compile de la même façon (voir le [chapitre 4](04-the-build-pipeline.fr.md)) :

```sh
$ cd examples/ch05-language
$ v32c++ -o obj/refs.c refs.cpp
$ ./Make.sh                  # compiler, assembler, empaqueter : bin/refs.v32
$ v32sim -B StandardBios.v32 bin/refs.v32     # ou n'importe quel émulateur Vircon32
```

La série décrit **v32cxx `20270101-release`**. Le compilateur C de Vircon32 émet un avertissement pour chaque paramètre qu'une fonction n'utilise jamais (et s'arrête après dix avertissements). Le `this` caché d'une méthode C++ qui ne touche à aucun membre compte, mais v32c++ le réduit au silence de lui-même (la méthode commence par un `this;` nu), donc les programmes n'ont besoin d'aucune option pour cela. Un paramètre **à vous** que rien ne lit déclenche toujours l'avertissement, de même que les paramètres de quelques méthodes de `std::string` (`reserve(n)` ignore `n`) : là, l'option `--silence-unused-args` fait taire l'avertissement par le transpileur (cela coûte un peu de code, voir `docs/VIRCON32_QUIRKS.md` n° 30 dans le projet v32cxx). Les commandes ci-dessous ne l'utilisent que là où c'est nécessaire, et l'option est enregistrée dans le `Make.sh` généré, donc `./Make.sh` n'a besoin d'aucun argument.

Chaque programme commence par `#title "..."` (voir le [chapitre 4](04-the-build-pipeline.fr.md#les-directives-de-cartouche)),
inclut les en-têtes du SDK qu'il utilise avec `#include "video.h"` (l'en-tête C simple, transmis tel quel),
et parfois `show.hpp`, une « console texte » d'une trentaine de lignes que vous pouvez lire en entier :

```cpp
// show.hpp : une minuscule « console texte » pour les exemples des chapitres 5 à 8.
//
// Les programmes appellent show::add() pour construire jusqu'à 20 lignes de texte (une étiquette et,
// éventuellement, un int ou un float ; show::add_hex() écrit un nombre en hexadécimal), puis show::forever()
// les dessine à chaque trame. Les lignes sont de simples mots dans la variable globale show::text, on peut donc
// aussi les relire à la fin d'une exécution avec `v32sim --dump=1200@show__text`.
#pragma once
#include "video.h"
#include "time.h"
#include "string.h"

namespace show {
    enum Limits { MaxLines = 20, Width = 60 };

    char text[MaxLines * Width];
    int lines = 0;

    // la prochaine ligne libre, vidée
    char *slot() {
        char *p = &text[lines * Width];
        p[0] = 0;
        return p;
    }

    void add(const char *label) {
        strcpy(slot(), label);
        lines++;
    }

    void add(const char *label, int value) {
        char *p = slot();
        char number[16];
        strcpy(p, label);
        itoa(value, number, 10);
        strcat(p, number);
        lines++;
    }

    void add(const char *label, float value) {
        char *p = slot();
        char number[24];
        strcpy(p, label);
        ftoa(value, number);
        strcat(p, number);
        lines++;
    }

    void add_hex(const char *label, int value) {
        char *p = slot();
        char number[16];
        strcpy(p, label);
        itoa(value, number, 16);
        strcat(p, number);
        lines++;
    }

    // étiquette et texte
    void add(const char *label, const char *word) {
        char *p = slot();
        strcpy(p, label);
        strcat(p, (char *)word);
        lines++;
    }

    // dessiner les lignes une fois et terminer la trame
    void draw_once() {
        clear_screen(make_color_rgb(20, 24, 40));
        for (int i = 0; i < lines; i++)
            print_at(16, 12 + 16 * i, &text[i * Width]);
        end_frame();
    }

    // dessiner pendant un certain nombre de trames
    void frames(int count) {
        for (int i = 0; i < count; i++) draw_once();
    }

    // dessiner les lignes, trame après trame (ne revient jamais)
    void forever() {
        while (true) draw_once();
    }
}
```

`show::add("label", value)` est lui-même un exemple des sections suivantes : un espace de noms, et trois
fonctions surchargées portant le même nom.

## Les types et la machine à mots

Vircon32 est une **machine à mots** : la mémoire est adressée par mots de 32 bits, pas par octets, et chaque
scalaire occupe exactement un mot. v32cxx fait correspondre les types C++ à cela :

| C++ | sur Vircon32 | remarques |
|---|---|---|
| `int`, `short`, `long`, `unsigned`, `signed` | un entier signé de 32 bits | `unsigned` est accepté avec un avertissement ; `<`, `>`, `/`, `%` et `>>` sur lui sont effectués comme des opérations non signées |
| `char`, `bool` | un mot entier | un `char` ne **reboucle pas** à 255 |
| `float`, `double`, `long double` | un flottant de 32 bits | il n'y a qu'un seul type flottant |
| pointeurs, références | un mot | une adresse en mots |
| `enum`, `enum class` | un mot | |
| `sizeof(x)` | en **mots**, pas en octets | `sizeof(int)` vaut 1 |
| `NULL` / `nullptr` | `-1` | le `NULL` du SDK vaut -1 (et non 0) avec le compilateur d'origine ; avec `v32cc --target-compat=v32cxx`, il vaut 0 ([chapitre 18](18-advanced-features.fr.md#le-backend-v32cc)) |

Les conséquences se voient facilement dans un seul programme. [`quirks.cpp`](examples/ch05-language/quirks.cpp), le `main` du programme en entier (la structure `Pair` et `swapped()` sont définies au-dessus dans le fichier) :

```cpp
int main() {
    // les tailles se comptent en mots, pas en octets
    show::add("sizeof(char)   = ", (int)sizeof(char));
    show::add("sizeof(int)    = ", (int)sizeof(int));
    show::add("sizeof(float)  = ", (int)sizeof(float));
    show::add("sizeof(double) = ", (int)sizeof(double));
    show::add("sizeof(Pair)   = ", (int)sizeof(Pair));

    // un char est un mot entier : il ne reboucle pas à 255
    char c = 250;
    c += 100;
    show::add("char 250 + 100 = ", (int)c);

    // l'entier fait 32 bits et reboucle
    int big = 2147483647;
    big++;
    show::add("2147483647 + 1 = ", big);

    // sémantique du C pour la division et le reste
    int m = -7;
    show::add("-7 / 2 = ", m / 2);
    show::add("-7 % 2 = ", m % 2);

    // le décalage à droite d'un nombre négatif est arithmétique, comme en C
    int neg = -8;
    show::add("-8 >> 1 = ", neg >> 1);

    // les opérateurs ternaire et virgule fonctionnent (le transpileur les réécrit)
    int k = (neg < 0) ? 100 : 200;
    int j = (k = k + 1, k * 2);
    show::add("ternary: ", k);
    show::add("comma: ", j);

    // une structure par valeur, en entrée et en sortie
    Pair p = { 1, 2 };
    Pair q = swapped(p);
    show::add("swapped({1, 2}).a = ", q.a);

    // un pointeur nul vaut -1 sur cette console
    int *nothing = 0;
    show::add("(int)nullptr = ", (int)nothing);

    // un tableau local avec une liste d'initialisation courte est rempli de zéros par le transpileur
    int zeros[6] = { 0 };
    int total = 0;
    for (int i = 0; i < 6; i++) total += zeros[i];
    show::add("sum of int zeros[6] = {0}: ", total);

    // float est le seul type flottant
    float third = 1.0f / 3.0f;
    show::add("1.0f / 3.0f = ", third);
    show::forever();
    return 0;
}
```

Sa sortie :

```text
sizeof(char)   = 1
sizeof(int)    = 1
sizeof(float)  = 1
sizeof(double) = 1
sizeof(Pair)   = 2
char 250 + 100 = 350
2147483647 + 1 = -2147483648
-7 / 2 = -3
-7 % 2 = -1
-8 >> 1 = -4
ternary: 101
comma: 202
swapped({1, 2}).a = 2
(int)nullptr = -1
sum of int zeros[6] = {0}: 0
1.0f / 3.0f = 0.33333
```

Trois choses à retenir. D'abord, un tableau de `char` est un tableau de mots : un `char text[60]` occupe
60 mots (240 octets), et c'est pourquoi `std::string` (plus bas) n'est pas gratuit. Ensuite, les astuces à
base d'« unsigned char » et le regroupement de bits dans des octets n'apportent rien ici : regroupez dans des
mots entiers quand c'est nécessaire, avec des décalages et des masques. Enfin, l'entier reboucle à 32 bits
comme sur toutes les machines, donc `2147483647 + 1` vaut `-2147483648`.

Pour le côté matériel (la carte de la mémoire, les registres), voir
[la référence de l'assembleur](../asmref.fr.md#carte-de-la-mémoire-de-vircon32) ; vous n'en avez pas besoin pour écrire du C++.

## Références

Une **référence** est un autre nom pour un objet, et sur Vircon32 c'est simplement un pointeur que le
transpileur déréférence pour vous. C'est l'outil de tous les jours pour passer des objets sans les copier et
pour les paramètres de sortie :

```cpp
// --- références -------------------------------------------------------------------
void swap_ints(int &a, int &b) {
    int t = a;
    a = b;
    b = t;
}

struct Score {
    int points;
    int combo;
};

// un paramètre de « sortie » : l'objet de l'appelant est modifié sur place
void add_points(Score &s, int base) {
    s.combo++;
    s.points += base * s.combo;
}

// une référence const : pas de copie, et la fonction appelée promet de ne faire que lire
int total(const Score &s) {
    return s.points * 10 + s.combo;
}

// renvoyer une référence : l'appel peut se trouver à gauche d'une affectation
int &highest(int &a, int &b) {
    if (a > b) return a;
    return b;
}

// --- surcharge --------------------------------------------------------------------
```

Toutes ces fonctions sont appelées depuis le `main` d'un même programme, [`refs.cpp`](examples/ch05-language/refs.cpp), le `main` du programme en entier (les fonctions ci-dessus ainsi que les surcharges et les espaces de noms des sections suivantes sont définis au-dessus dans le fichier) :

```cpp
int main() {
    int a = 3, b = 9;
    swap_ints(a, b);
    show::add("swap_ints(3, 9) gives a = ", a);

    Score s = { 100, 0 };
    add_points(s, 10);
    add_points(s, 10);
    show::add("score after two hits: ", s.points);
    show::add("total(s) = ", total(s));

    int x = 5, y = 7;
    highest(x, y) = 0;                   // affecte y, le plus grand des deux
    show::add("x = ", x);
    show::add("y = ", y);

    show::add("clamp_to(120, 0, 100) = ", clamp_to(120, 0, 100));
    show::add("clamp_to(-0.5f, 0.0f, 1.0f) = ", clamp_to(-0.5f, 0.0f, 1.0f));
    show::add("clamp_to(50, 40) = ", clamp_to(50, 40));

    show::add("court::middle() = ", court::middle());
    show::add("court::walls::inner_width() = ", court::walls::inner_width());

    {
        using namespace court;
        show::add("with using: middle() = ", middle());
    }
    show::forever();
    return 0;
}
```

Lancez-le, et la sortie est celle que donne le C++ :

```text
swap_ints(3, 9) gives a = 9
score after two hits: 130
total(s) = 1302
x = 5
y = 0
clamp_to(120, 0, 100) = 100
clamp_to(-0.5f, 0.0f, 1.0f) = 0
clamp_to(50, 40) = 40
court::middle() = 320
court::walls::inner_width() = 624
with using: middle() = 320
```

Ce que devient `swap_ints(a, b)` dans le C qu'écrit v32c++ (`-vv`, voir
[En quoi il est abaissé](#en-quoi-il-est-abaissé)) :

```c
void swap_ints__int_ref_int_ref(int * a, int * b)
{
    int t = (*a);
    ((*a) = (*b));
    ((*b) = t);
}

void add_points__Score_ref_int(Score * s, int base)
{
    (s->combo++);
    (s->points += (base * s->combo));
}

int * highest__int_ref_int_ref(int * a, int * b)
{
    if (((*a) > (*b)))
    {
        int * __v32_ret_tmp0 = a;
        return __v32_ret_tmp0;
    }
    {
        int * __v32_ret_tmp1 = b;
        return __v32_ret_tmp1;
    }
}
```

Remarquez quatre choses :

- Un paramètre référence est un **paramètre pointeur**, et chacune de ses utilisations est `(*a)` ou
  `s->field`. Un appel passe `&a` : `swap_ints__int_ref_int_ref((&a), (&b));`. Passer par référence coûte
  exactement ce que coûte le passage d'un pointeur (le banc d'essai ci-dessous mesure 14 cycles dans les deux cas).
- Une fonction qui **renvoie** une référence renvoie un pointeur, et `highest(x, y) = 0;` affecte à travers
  lui (le transpileur garde le pointeur dans un temporaire pour que l'appel ne s'exécute qu'une fois).
- `const T &` est la façon de passer quelque chose de plus grand qu'un mot sans le copier. Un objet de plus
  d'un mot *peut* être passé par valeur (le transpileur le réécrit en un pointeur caché et le copie d'abord dans
  une variable locale : voir [les particularités](#les-particularités-que-gère-le-transpileur)), mais cela copie chaque mot
  à chaque appel (et, si la classe déclare un constructeur de copie, celui-ci s'exécute, comme le montre le
  [chapitre 6](06-classes-and-objects.fr.md#copie)).
- Un **membre** référence (`int &r;`) doit être lié dans la liste d'initialisation du constructeur, comme en C++.
  Le `CycleMeter` du chapitre 6 fait exactement cela.

> [!NOTE]
> Une référence vers un pointeur (`void reset(Node *&p)`) est abaissée en `Node **` ; les deux formes
> fonctionnent et rien d'autre ne demande votre attention à leur sujet. Il n'y a ni référence rvalue (`&&`) ni
> `std::move` : elles servent à éviter des copies ; utilisez une référence ou un pointeur.

## Surcharge

Plusieurs fonctions (ou méthodes, ou constructeurs) peuvent partager un nom ; le transpileur en choisit une
selon le nombre et le type des arguments, et signale une ambiguïté au lieu de deviner :

```cpp
// --- surcharge --------------------------------------------------------------------
int   clamp_to(int v, int lo, int hi)         { if (v < lo) return lo; if (v > hi) return hi; return v; }
float clamp_to(float v, float lo, float hi)   { if (v < lo) return lo; if (v > hi) return hi; return v; }
int   clamp_to(int v, int hi)                 { return clamp_to(v, 0, hi); }

// --- espaces de noms --------------------------------------------------------------
```

Le C n'a pas de surcharge, donc chaque surcharge reçoit son propre nom C, auquel sont ajoutés les types des
paramètres :

```c
int clamp_to__int_int_int(int v, int lo, int hi)
{
    if ((v < lo))
    {
        int __v32_ret_tmp0 = lo;
        return __v32_ret_tmp0;
    }
    if ((v > hi))
    {
        int __v32_ret_tmp1 = hi;
        return __v32_ret_tmp1;
    }
    {
        int __v32_ret_tmp2 = v;
        return __v32_ret_tmp2;
    }
}

float clamp_to__float_float_float(float v, float lo, float hi)
{
    if ((v < lo))
    {
        float __v32_ret_tmp0 = lo;
        return __v32_ret_tmp0;
    }
    if ((v > hi))
    {
        float __v32_ret_tmp1 = hi;
        return __v32_ret_tmp1;
    }
    {
        float __v32_ret_tmp2 = v;
        return __v32_ret_tmp2;
    }
}

int clamp_to__int_int(int v, int hi)
{
    {
        int __v32_ret_tmp0 = clamp_to__int_int_int(v, 0, hi);
        return __v32_ret_tmp0;
    }
}
```

Un appel tel que `clamp_to(50, 40)` est résolu à la transpilation en `clamp_to__int_int(50, 40)` : **la
résolution de surcharge ne coûte rien à l'exécution**. Vous verrez ces noms décorés dans la sortie de `-vv`, dans
les piles d'appels de v32sim et dans le `.asm` qu'écrit le compilateur, il vaut donc la peine d'en reconnaître le
schéma : `Class__method__paramtypes`, `ns__function__paramtypes`, avec `_ptr` pour les pointeurs et `_ref` pour
les références.

La résolution classe les candidats en quatre niveaux : correspondance exacte, promotion (`bool`, `char` ou une énumération vers `int`), conversion arithmétique (`int`, `bool`, `char` ou une énumération vers et depuis `float`) et conversion définie par l'utilisateur ; une correspondance exacte ou meilleure l'emporte toujours, donc `f(3)` avec `f(int)` et `f(float)` est `f(int)`, et `f(3)` avec seulement `f(float)` et `f(const char *)` convertit le `3` en flottant, comme en C++. (Dans la version 20261128, un `int` n'était pas converti en `float` quand le nom était surchargé ; c'est pourquoi la bibliothèque de jeu a un seul constructeur avec des arguments par défaut.)

Deux limites méritent d'être connues, car toutes deux donnent une erreur plutôt qu'un programme faux :

- Le transpileur ne peut pas voir le type du résultat d'un appel C transmis tel quel. Un appel surchargé dont
  l'argument est une telle valeur ne peut pas être résolu ; stockez-la d'abord dans une variable locale typée
  (`int v = rand(); f(v);`).
- Des arguments sans meilleure correspondance évidente sont ambigus, comme en C++. Ajoutez une conversion explicite.

## Espaces de noms

Les espaces de noms (imbriqués, avec `using`) regroupent les noms et évitent que les pièces d'un jeu n'entrent en
collision. Le C n'en a pas, donc le nom est simplement préfixé par le chemin :

```cpp
// --- espaces de noms --------------------------------------------------------------
namespace court {
    int width = 640;
    int middle() { return width / 2; }

    namespace walls {
        int thickness = 8;
        int inner_width() { return width - 2 * thickness; }
    }
}
```

devient `court__width`, `court__middle__void()` et `court__walls__inner_width__void()` dans le C (voir le
listing ci-dessus, où `show__add__char_ptr_int` est `show::add(const char *, int)`). Ils ne coûtent rien à
l'exécution ; c'est une commodité de la transpilation. `using namespace court;` fonctionne en portée fichier ou
dans un bloc.

Les fonctions propres au SDK (`print_at`, `end_frame`, ...) sont dans l'espace de noms global : ce sont de
simples fonctions C. Les enveloppes C++ optionnelles du projet v32cxx (`<v32/video.hpp>` et les autres) placent
les leurs dans `namespace v32` ; ce tutoriel appelle surtout directement le SDK et réserve les enveloppes aux
chapitres de la boîte à outils.

Une règle à retenir : une **classe** dans un espace de noms garde son nom nu dans le C généré (`v32::String`
devient `String`), donc votre programme ne peut pas définir une classe portant le même nom qu'une classe d'un
en-tête qu'il inclut. Les fonctions libres et les variables, elles, sont correctement préfixées.

## const et friend

Les variables `const`, les fonctions membres `const` (`int value() const`) et les pointeurs vers const sont
acceptés et réécrits. Ils ne sont **pas contrôlés** par v32cxx : une violation est laissée au compilateur C, qui
n'en contrôle qu'une partie. Utilisez `const` comme vous le feriez de toute façon, comme documentation et pour
permettre à un lecteur humain (et aux propres vérifications du transpileur, comme l'appel d'une méthode non const
sur une référence const) de repérer les erreurs.

Autres choses acceptées et généralement ignorées : `inline`, `register`, `volatile`, `explicit`, `static` et
`extern` en portée fichier, les variables locales `auto`, le `for` sur intervalle, et `enum class`.

Un `const int` initialisé avec une constante **peut** dimensionner un tableau (`const int N = 8; int a[N];`), tout comme une constante d'énumération ou un `#define` ; un `enum { A, B };` **anonyme** est aussi accepté. Les exemples de cette série utilisent une énumération nommée pour leurs constantes, parce que c'est lisible et que cela fonctionne aussi en C :

```cpp
enum Limits { MaxLines = 20, Width = 60 };     // utilisable dans les tailles de tableau : char text[MaxLines * Width];
```

(`constexpr` lui-même n'est pas pris en charge : voir [Ce qui n'est pas là](#ce-qui-nest-pas-là).)

## Chaînes et tableaux

Les chaînes et les conteneurs du C++ sont des templates, et v32cxx n'a pas de templates. Il fournit à la place
trois types intégrés avec l'écriture standard : `std::string`, `std::array<T, N>` et `std::vector<T>`. La
mécanique générique fait l'objet du [chapitre 16](16-containers-strings-and-generics.fr.md) ; voici le tour
d'horizon :

[`strings.cpp`](examples/ch05-language/strings.cpp), le `main` du programme en entier (`label()`, `Enemy` et les en-têtes sont au-dessus dans le fichier) :

```cpp
int main() {
    std::string name = "snake";
    name += " & ";
    name += "pong";
    show::add(name.c_str());
    show::add("size = ", name.size());
    show::add(label(1500).c_str());
    show::add("find(\"&\") = ", name.find("&"));
    show::add(name.substr(0, 5).c_str());
    int same = (name == "snake & pong");
    show::add("name == \"snake & pong\": ", same);

    // la capacité est fixe (63 caractères) : un texte plus long est coupé, sans prévenir
    std::string long_text = "0123456789012345678901234567890123456789012345678901234567890123456789";
    show::add("70 characters in, size = ", long_text.size());
    show::add("capacity = ", long_text.capacity());

    // std::array : une longueur fixe, connue à la compilation
    std::array<int, 5> lives = { 3, 1, 4, 1, 5 };
    int sum = 0;
    for (int v : lives) sum += v;
    show::add("sum of the array = ", sum);
    show::add("lives.size() = ", lives.size());
    lives.fill(9);
    int third = lives[2];
    show::add("after fill(9): lives[2] = ", third);

    // std::vector : grandit sur le tas (malloc), les copies de vecteurs entiers ne sont pas permises
    std::vector<Enemy> enemies;
    for (int i = 0; i < 6; i++) {
        Enemy e = { i * 10, 3 };
        enemies.push_back(e);
    }
    show::add("enemies.size() = ", enemies.size());
    enemies.erase(enemies.begin() + 1);
    show::add("after erase(1): size = ", enemies.size());
    show::add("enemies[1].x = ", enemies[1].x);
    for (Enemy &e : enemies) e.hp += 1;
    show::add("enemies[0].hp = ", enemies[0].hp);
    show::forever();
    return 0;
}
```

```text
snake & pong
size = 12
SCORE 1500
find("&") = 6
snake
name == "snake & pong": 1
70 characters in, size = 63
capacity = 63
sum of the array = 14
lives.size() = 5
after fill(9): lives[2] = 9
enemies.size() = 6
after erase(1): size = 5
enemies[1].x = 20
enemies[0].hp = 4
```

Les différences avec la bibliothèque standard du C++ sont toutes des conséquences de la machine à mots et de
l'absence d'exceptions :

- `std::string` garde ses caractères **à l'intérieur de l'objet**, dans une capacité fixe de 63 caractères (un
  `#define V32_STRING_CAPACITY` avant l'include la modifie). Un texte qui ne tiendrait pas est coupé, sans
  prévenir (voir les 70 caractères ci-dessus). Comme un `char` fait un mot, chaque chaîne occupe 65 mots quelle
  que soit sa longueur, et en copier une les copie tous.
- `std::array<T, N>` est un tableau fixe avec `size()`, `fill()`, le `for` sur intervalle et la copie du tableau
  entier. Son `[]` est écrit sur place (`arr.m_data[i]`) : aucun appel.
- `std::vector<T>` grandit sur le tas avec `malloc`, et ses éléments sont de la **mémoire brute** : il n'exécute
  jamais le constructeur ni le destructeur d'un élément, gardez donc des données simples dedans (ou des pointeurs :
  `std::vector<Enemy *>`). Il ne peut pas être copié par valeur ; passez-le par référence.
- Aucune vérification des bornes nulle part : il n'y a pas d'exceptions à lancer.

> [!TIP]
> Affichage : les fonctions de texte du SDK prennent un simple pointeur. `str.c_str()` convertit sans
> conversion explicite : `print_at(10, 40, text.c_str());`.

## En quoi il est abaissé

v32cxx est un **transpileur** : il écrit du C Vircon32 ordinaire, et le compilateur d'origine (ou v32cc) fait le
reste. C'est aussi la meilleure façon d'apprendre ce que coûte une construction : demandez-lui de montrer son
travail.

```sh
$ v32c++ -vv --no-build-scripts -x -o obj/quirks.c quirks.cpp
```

`-vv` ajoute des commentaires explicatifs au C généré (que les listings de ce tutoriel omettent pour gagner de la
place), et `-vvv` ajoute les vidages propres à l'analyseur et à l'abaissement ([chapitre 17](17-debugging.fr.md)). Le
tableau résume le chapitre d'un seul coup d'œil ; les chapitres 6 à 8 ajoutent les parties objet :

| Dans votre C++ | Dans le C généré |
|---|---|
| paramètre `int &r`, référence locale, retour par référence | `int *r` ; les utilisations deviennent `(*r)` ; les appels passent `&x` |
| fonction surchargée `f(int)`, `f(float)` | `f__int`, `f__float` |
| `ns::f()`, `ns::x` | `ns__f__void()`, `ns__x` |
| méthode `p.m(a)` | `Class__m__int(&p, a)` : `this` est un premier paramètre explicite |
| constructeur / destructeur | `Class__Class__args(this, ...)` et `Class__dtor__void(this)`, appelés pour vous |
| opérateur `a + b` | `Vec2__op_add__Vec2_ref(&a, &result, &b)` |
| méthode `virtual` | un emplacement de pointeur de fonction dans une vtable par classe, appelé via `p->vtable->...` |
| `new T(args)` | `v32_new_T__...(args)` : `malloc`, puis le constructeur |
| `x ? a : b`, `a, b` | un `if`/`else` et une suite d'instructions |
| `x >> n` (signé) | une courte séquence qui propage le signe |
| structure passée ou renvoyée par valeur | des pointeurs cachés et une copie |
| `std::array`, `std::vector` | une classe générée par type d'élément, accesseurs écrits sur place |

## Ce que cela coûte

Rien n'est gratuit en C++ ici, et le modèle de coût est l'appel de fonction : le CPU de Vircon32 n'a ni cache
d'instructions ni fenêtres de registres, mais un appel doit empiler des arguments et une adresse de retour, et un
retour doit les dépiler. Le programme `bench5.cpp` mesure des opérations en lisant le compteur de cycles de la
console autour de 100 répétitions et en soustrayant une boucle vide (chaque trame dispose de 250 000 cycles : voir
le [chapitre 9](09-game-loop-and-scenes.fr.md#le-budget-de-cycles)). Le `main` de [`bench5.cpp`](examples/ch05-language/bench5.cpp) en entier (la macro `BENCH` et les petites fonctions qu'il chronomètre sont au-dessus dans le fichier) :

```cpp
int main() {
    int counter = 0;
    int shift_me = -1000;
    float f = 1.5f;
    Pair pair = { 3, 4 };
    int c_array[8] = { 1, 2, 3, 4, 5, 6, 7, 8 };
    std::array<int, 8> arr = { 1, 2, 3, 4, 5, 6, 7, 8 };
    std::vector<int> vec;
    vec.reserve(8);
    for (int k = 0; k < 8; k++) vec.push_back(k);
    std::string a = "player one";
    std::string b = "x";

    end_frame();
    {
        int t0 = get_cycle_counter();
        for (int i = 0; i < N; i++) { }
        int t1 = get_cycle_counter();
        base_cycles = (t1 - t0) / N;
    }
    show::add("empty loop iteration (subtracted): ", base_cycles);

    BENCH("a + b inline:            ", sink = i + 7)
    BENCH("add_ints(i, 7):          ", sink = add_ints(i, 7))
    BENCH("util::add(i, 7):         ", sink = util::add(i, 7))
    BENCH("twice(int):              ", sink = twice(i))
    BENCH("twice(float):            ", f = twice(f) * 0.25f)
    BENCH("bump_ref(counter):       ", bump_ref(counter))
    BENCH("bump_ptr(&counter):      ", bump_ptr(&counter))
    BENCH("sum_value(pair):         ", sink = sum_value(pair))
    BENCH("sum_ref(pair):           ", sink = sum_ref(pair))
    BENCH("x >> 1 (signed, local):  ", sink = shift_me >> 1)
    BENCH("x >> 1 (constant mask):  ", sink = (shift_me >> 1) & 255)
    BENCH("shift_s(x) call:         ", sink = shift_s(shift_me))
    BENCH("x / 2:                   ", sink = shift_me / 2)
    BENCH("c_array[i & 7]:          ", sink = c_array[i & 7])
    BENCH("arr[i & 7] (std::array): ", sink = arr[i & 7])
    BENCH("vec[i & 7] (std::vector):", sink = vec[i & 7])
    BENCH("std::string b = a:       ", b = a)
    BENCH("std::string s(\"text\"):   ", { std::string s("text"); sink = s.size(); })
    BENCH("s.size():                ", sink = a.size())
    show::forever();
    return 0;
}
```

et ce qu'il affiche :

```text
empty loop iteration (subtracted): 8
a + b inline:            3
add_ints(i, 7):          21
util::add(i, 7):         21
twice(int):              16
twice(float):            17
bump_ref(counter):       14
bump_ptr(&counter):      14
sum_value(pair):         25
sum_ref(pair):           24
x >> 1 (signed, local):  11
x >> 1 (constant mask):  4
shift_s(x) call:         26
x / 2:                   3
c_array[i & 7]:          6
arr[i & 7] (std::array): 6
vec[i & 7] (std::vector):6
std::string b = a:       68
std::string s("text"):   197
s.size():                19
```

Comment le lire :

- **Un appel coûte environ 18 cycles** (`a + b` en ligne : 3, `add_ints(i, 7)` : 21). C'est le prix de chaque
  fonction non intégrée, et v32cxx n'intègre pas les fonctions de l'utilisateur (le compilateur d'origine non plus :
  l'appel figure dans la mesure). Les surcharges, les espaces de noms et les références n'y ajoutent rien :
  `util::add` vaut `add_ints`, `bump_ref` vaut `bump_ptr`.
- **Passer un objet par valeur** (`sum_value`) coûte un peu plus que par référence (25 contre 24 pour une
  structure de deux mots) ; cela croît avec la taille de l'objet, parce que la fonction appelée en fait une copie
  locale.
- **Un `>>` signé sur une variable locale coûte 11 contre 4** : le décalage de Vircon32 est logique, donc v32cxx
  écrit sur place un décalage arithmétique (`x >> 1` pour `-8` donne `-4` comme en C). Les décalages de valeurs non
  signées, de constantes, et les décalages masqués par une petite constante positive restent une seule instruction.
  La division par une puissance de deux (`x / 2`) n'est *pas* plus lente que la forme masquée, écrivez donc la
  division si vous voulez la sémantique signée.
- **L'indexation est gratuite** pour `std::array`, `std::vector` et les tableaux C (6 chacun, y compris le travail
  de la boucle elle-même) : les accesseurs des conteneurs sont écrits sur place par le transpileur.
- **Une `std::string` coûte cher** : en copier une coûte 68 cycles, en construire une à partir d'un littéral 197, et
  même `size()` est un appel (19). Gardez les chaînes hors des boucles internes exécutées à chaque trame ;
  construisez le texte une fois et conservez-le.

## Les particularités que gère le transpileur

Le dialecte C de Vircon32 est plus petit que le C : pas d'opérateur ternaire, pas d'opérateur virgule, pas de
`static`, pas de passage de structure par valeur, des retours d'un seul mot, un décalage à droite logique, un `NULL`
qui vaut -1... Vous n'avez rien à en savoir, car v32cxx réécrit votre code. `docs/VIRCON32_QUIRKS.md` dans le projet
v32cxx les liste toutes les 38 avec ce qui est fait pour chacune ; le programme suivant exerce celles que vous
rencontrerez le plus, et le vrai C pour les trois plus visibles figure ci-dessous.

Le programme est `quirks.cpp`, présenté [au début du chapitre](#les-types-et-la-machine-à-mots), et sa sortie y est listée.

L'opérateur ternaire et l'opérateur virgule, une structure de deux mots renvoyée par valeur, et le décalage signé :

```c
void swapped__Pair(Pair * __v32_ret, const Pair * __v32_byval_p)
{
    Pair p = (*__v32_byval_p);
    Pair r = {p.b, p.a};
    {
        {
            ((*__v32_ret) = r);
            return;
        }
    }
}
```

```c
    int k;
    if ((neg < 0))                         // int k = (neg < 0) ? 100 : 200;
    {
        (k = 100);
    }
    else
    {
        (k = 200);
    }
    (k = (k + 1));                         // int j = (k = k + 1, k * 2);
    int j = (k * 2);
    ...
    swapped__Pair((&q), (&p));             // Pair q = swapped(p);   le résultat passe par &q
```

Le décalage signé de la ligne `neg >> 1` est écrit en entier sous la forme `(((neg ^ (-(neg >> 31))) >> 1) ^ (-(neg >> 31)))`.

Ce qui reste de **votre** responsabilité :

- Les accolades autour du corps d'un `case` qui déclare une variable (le compilateur C refuse les déclarations
  juste après une étiquette `case`).
- Une affectation composée utilisée comme *valeur* à l'intérieur d'une expression plus grande (`x = (y += 2) * 3`)
  évalue sa cible deux fois en C Vircon32 ; v32cxx émet un avertissement. En tant qu'instruction, elle ne pose pas
  de problème.
- Écrire à travers un pointeur renvoyé par un appel (`*next() = 5`) exécute l'appel plus d'une fois dans le
  dialecte ; en tant qu'instruction, v32cxx l'abaisse correctement (le `highest(x, y) = 0` ci-dessus).
- Les noms qui entrent en collision avec les en-têtes du SDK : ceux-ci *définissent* leurs fonctions, donc une
  fonction à vous nommée comme l'une d'elles (`clear_screen`, `malloc`) est une erreur qui nomme l'en-tête.
  Renommez-la, ou utilisez `--rename old=new`.
- Tout ce que `-vv` vous montre en train de faire quelque chose de coûteux : le transpileur est fidèle, pas malin.

## C et C++ ensemble

v32cxx lit aussi le C, et C et C++ se mélangent librement dans un même programme. L'entrée en C fait l'objet de son
propre document ([`docs/C_INPUT.md`](https://github.com/wedge1020/v32cxx/blob/main/docs/C_INPUT.md) dans le projet
v32cxx, et le [chapitre 18](18-advanced-features.fr.md#mélanger-c-et-c)) ; cette section en est la version courte : vous
n'avez pas à choisir.

Un fichier nommé `.c` est transpilé en tant que C (`v32c` est le même programme sous un second nom). Du C simple
avec des étiquettes de structure, des pointeurs de fonction définis par `typedef` dans la syntaxe **standard** (le
dialecte Vircon32 les écrit à l'envers, et v32cxx traduit), `malloc`, des macros et des habitudes K&R, tout cela
fonctionne :

```c
/* cstyle.c : du C simple tel que le lit v32cxx (compilez avec : v32c cstyle.c, ou v32c++ cstyle.c) */
#title "cstyle"
#include "video.h"
#include "time.h"
#include "string.h"
#include "misc.h"

#define MAX_NODES 4

struct Node {
    int value;
    struct Node *next;
};

typedef int (*BinaryOp)(int, int);

int add(int a, int b) { return a + b; }
int mul(int a, int b) { return a * b; }

BinaryOp operations[2] = { add, mul };      /* syntaxe standard des pointeurs de fonction */
char *names[2] = { "add(6, 7) = ", "mul(6, 7) = " };

struct Node *push(struct Node *head, int value) {
    struct Node *n = malloc(sizeof(struct Node));
    n->value = value;
    n->next = head;
    return n;
}

int line = 0;

void show_int(char *label, int value) {
    char text[40];
    char number[16];
    strcpy(text, label);
    itoa(value, number, 10);
    strcat(text, number);
    print_at(16, 12 + 16 * line, text);
    line++;
}

int main(void) {
    struct Node *list = NULL;
    struct Node *n;
    int i, sum = 0;

    for (i = 1; i <= MAX_NODES; i++)
        list = push(list, i * 10);
    for (n = list; n != NULL; n = n->next)
        sum += n->value;

    while (1) {
        clear_screen(make_color_rgb(20, 24, 40));
        line = 0;
        show_int("sum of the list: ", sum);
        for (i = 0; i < 2; i++)
            show_int(names[i], operations[i](6, 7));
        end_frame();
    }
    return 0;
}
```

```sh
$ v32c -o obj/cstyle.c cstyle.c
$ ./Make.sh
```

Un fichier C++ peut utiliser tout cela à côté de classes : une structure C avec un pointeur de fonction, `malloc`,
et une classe qui les enveloppe, avec `new` qui fonctionne à côté de `malloc` et les deux sortes de `free`
tenues séparées :

Le programme entier, [`mixed.cpp`](examples/ch05-language/mixed.cpp) :

```cpp
// mixed.cpp : C et C++ dans un même programme : une structure C avec une table de pointeurs de fonction à côté d'une classe
#title "mixed"
#include "show.hpp"
#include "misc.h"

// ---- style C : une structure, un pointeur de fonction défini par typedef, malloc, une macro ----
#define SLOTS 3

typedef struct {
    int id;
    int (*score)(int);                 // syntaxe standard des pointeurs de fonction
} Rule;

int score_double(int v) { return v * 2; }
int score_square(int v) { return v * v; }

// ---- style C++ : une classe avec un constructeur, une méthode et un membre référence ----
class Table {
public:
    Table(Rule *r, int n) : rules(r), count(n) { }

    int apply(int which, int v) {
        return rules[which].score(v);
    }

    int size() const { return count; }

private:
    Rule *rules;
    int count;
};

int main() {
    // C : un tableau de structures alloué par malloc, rempli dans une boucle
    Rule *rules = (Rule *)malloc(SLOTS * sizeof(Rule));
    for (int i = 0; i < SLOTS; i++) {
        rules[i].id = i;
        if (i % 2 == 0) rules[i].score = score_double;
        else            rules[i].score = score_square;
    }

    // C++ : la classe enveloppe les données C, et `new` fonctionne à côté de malloc
    Table *table = new Table(rules, SLOTS);
    show::add("table size: ", table->size());
    show::add("rule 0 on 7: ", table->apply(0, 7));
    show::add("rule 1 on 7: ", table->apply(1, 7));
    show::add("rule 2 on 7: ", table->apply(2, 7));

    delete table;
    free(rules);
    show::forever();
    return 0;
}
```

Sa sortie :

```text
table size: 3
rule 0 on 7: 14
rule 1 on 7: 49
rule 2 on 7: 14
```

`malloc`/`free` et `new`/`delete` utilisent le même tas ([chapitre 8](08-memory.fr.md)). La seule règle est de les
apparier correctement : `delete` pour `new`, `free` pour `malloc` ; ne les croisez jamais, car `delete` exécute un
destructeur que `free` n'exécute pas.

> [!TIP]
> Une bonne façon de démarrer un projet à partir de C existant est de renommer `main.c` en `main.cpp`, de le
> compiler, puis de commencer à transformer une structure et ses fonctions en classe quand cela devient plus clair
> ainsi. Rien ne doit changer d'un coup.

## Ce qui n'est pas là

v32cxx met en œuvre un **sous-ensemble** du C++ à dessein : il doit rester un transpileur que vous pouvez lire,
produisant du C que vous pouvez lire. Quatre choses sont définitivement hors du périmètre, et quelques autres ne
sont pas encore faites. Toutes sont refusées avec une erreur ou un avertissement, jamais compilées de travers sans
prévenir ; les programmes se trouvent dans
[`examples/ch05-language/not-supported/`](examples/ch05-language/not-supported/) et les messages ci-dessous sont réels :

| Fonctionnalité | Message (v32cxx 20270101-release) | À la place |
|---|---|---|
| templates | `syntax error, unexpected '<', expecting COLONCOLON` | surcharges ; `std::array`/`std::vector` intégrés |
| exceptions (`try`, `throw`) | `syntax error, unexpected '{', expecting ',' or ';'` | codes de retour, résultats `bool`/énumération |
| héritage multiple | `syntax error, unexpected ',', expecting '{'` | une seule classe de base plus la composition |
| RTTI (`typeid`) | `dynamic_cast` est un avertissement : c'est une conversion simple, rien n'est vérifié | une `virtual int kind() const` |
| lambdas | `syntax error, unexpected '['` | une fonction et une structure avec un pointeur de fonction |
| membres de classe `static` | `static class members are not supported: use a variable or a function at file scope (a namespace groups them, ...)` | une variable de portée fichier ou un espace de noms : [chapitre 6](06-classes-and-objects.fr.md#membres-statiques) |
| classes imbriquées, `enum` de portée classe | `syntax error, unexpected ';', expecting IDENTIFIER` | déclarez-les à côté de la classe |
| `constexpr` | `syntax error, unexpected INT_KW, expecting COLONCOLON` | constantes d'`enum`, `#define`, `const` |

```cpp
// v32ref: expect-fail -- not-supported/multiple.cpp: héritage simple uniquement
class A { public: int a; };
class B { public: int b; };
class C : public A, public B { public: int c; };

int main() {
    C c;
    return c.a;
}
```

```sh
$ v32c++ -x -o obj/multiple.c not-supported/multiple.cpp
not-supported/multiple.cpp:4: error: syntax error, unexpected ',', expecting '{'
---- parse failed for not-supported/multiple.cpp ----
```

Les messages sont ceux de l'analyseur syntaxique, ils disent donc ce qu'il n'a pas pu lire plutôt que « les
templates ne sont pas pris en charge » ; le tableau ci-dessus en donne la traduction. La raison des quatre exclusions
est pratique : les templates et les exceptions demanderaient toute la machinerie d'un compilateur et coûteraient de la
mémoire et des cycles qu'une trame de 250 000 cycles n'a pas ; le RTTI exigerait un descripteur de type dans chaque
objet ; l'héritage multiple ferait de chaque conversion de `this` un ajustement. Tout ce que les jeux attendent
habituellement de ces fonctionnalités a un remplaçant plus simple, et les chapitres [6](06-classes-and-objects.fr.md) à
[8](08-memory.fr.md) les montrent.

Autres limites à connaître, d'après le README de v32cxx : un **paramètre** tableau à deux dimensions
(`void f(int g[4][4])`), les unions de plus d'un mot passées par valeur, `::new` et `::operator`, les fonctions
membres utilisées comme valeurs de pointeur de fonction, la capacité de `std::string` (63), et la conversion
d'`unsigned` en flottant au-delà de 2^31.

## Résumé

- La machine n'a qu'une taille de valeur, le mot de 32 bits : `char` est un mot, `sizeof` compte en mots, `NULL` vaut -1.
- Les références sont des pointeurs ; les surcharges sont des noms décorés ; les espaces de noms sont des préfixes.
  Tout cela est gratuit à l'exécution.
- Le modèle de coût est l'appel de fonction (environ 18 cycles) et la copie cachée (objets par valeur, chaînes).
  Mesurez avec le compteur de cycles ; `-vv` montre ce qu'est l'appel.
- Le transpileur masque les particularités du dialecte, et vous prévient (erreurs, avertissements) quand vous
  atteignez une limite.
- C et C++ se mélangent librement : utilisez le C que vous connaissez à côté des classes que vous voulez.

Suite : le [chapitre 6](06-classes-and-objects.fr.md) construit les premières vraies pièces orientées objet : classes,
constructeurs et destructeurs, et types valeur avec opérateurs.

---

← [4. La chaîne de compilation](04-the-build-pipeline.fr.md) · [Index](README.fr.md) · [6. Classes et objets](06-classes-and-objects.fr.md) →
