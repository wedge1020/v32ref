[English](16-containers-strings-and-generics.md) | [Español](16-containers-strings-and-generics.es.md) | **Français**

# 16. Conteneurs, chaînes et génériques

Les programmeurs C++ se servent de `std::string` et de `std::vector` sans y penser. Sur Vircon32 vous le pouvez aussi, mais les deux diffèrent de ceux d'un compilateur pour ordinateur de bureau, car v32cxx n'a **pas de templates**. Ce chapitre explique ce qu'il vous donne à la place (un `std::string` de capacité fixe, et des `std::array<T, N>` et `std::vector<T>` générés un type à la fois), ce que chacun coûte en mots de RAM et en cycles CPU, mesuré dans v32sim, et quand un simple tableau fixe dans une classe est le meilleur outil.

Il vous faut les chapitres [5](05-cpp-on-vircon32.fr.md) (le sous-ensemble du langage, `std::string` et `std::array` en bref), [6](06-classes-and-objects.fr.md) (constructeurs et destructeurs) et [8](08-memory.fr.md) (où vivent les objets, `new`, les allocateurs). Les programmes se trouvent dans [`examples/ch16-containers/`](examples/ch16-containers/). Tout a été lancé avec v32cxx 20270101-release, v32cc 20270101-release, v32as/v32sim 20261224-dev, v32opt 20270101-release, les DevTools officiels v26.11.05 et le StandardBios ; `$BIOS` ci-dessous est le chemin de son `StandardBios.v32`.

## Sommaire

- [Des génériques sans templates](#des-génériques-sans-templates)
- [std::string](#stdstring)
- [Conteneurs](#conteneurs)
- [Tableaux fixes](#tableaux-fixes)
- [Ce que cela coûte](#ce-que-cela-coûte)
- [Choisir](#choisir)

## Des génériques sans templates

v32c++ ne sait pas compiler `template <typename T>` : la grammaire ne connaît rien de tel, et l'erreur le dit clairement (`syntax error, unexpected '<'`). Ce qu'il a, c'est la technique que le C++ lui-même utilisait avant que les templates n'existent, celle du `<generic.h>` de cfront : pour chaque `std::array<T, N>` ou `std::vector<T>` distinct que nomme votre programme, le transpileur écrit une **classe ordinaire** avec `T` et `N` remplis, l'analyse comme une classe que vous auriez tapée à la main, et oublie ensuite qu'elle a été générée. Les noms sont mécaniques : `std::array<Enemy, 8>` devient la classe `array_Enemy_8`, `std::vector<int>` devient `vector_int`. ([GENERICS.md](https://github.com/wedge1020/v32cxx/blob/main/docs/GENERICS.md) donne les détails.)

`std::string` est le troisième élément intégré, mais il n'est pas généré par type : c'est une classe C++ normale, écrite en C++ et intégrée au transpileur ([STRING.md](https://github.com/wedge1020/v32cxx/blob/main/docs/STRING.md)). Incluez `<string>`, `<array>` ou `<vector>` ; ces fichiers n'existent pas sur le disque, c'est le transpileur qui reconnaît les lignes.

Ce qui n'existe **pas** : `std::map`, `std::list`, `std::set`, `std::pair`, les algorithmes, les itérateurs en tant que types, les flux. `#include <map>` (et `<unordered_map>`, `<set>`, `<unordered_set>`, `<list>`, `<forward_list>`, `<deque>`, `<queue>`, `<stack>`) est une erreur qui le dit ([`errors/map.cpp`](examples/ch16-containers/errors/map.cpp)) ; la version 20261128 acceptait l'inclusion et échouait à la première utilisation avec un message qui ne parlait pas du tout de maps :

```sh
$ v32c++ -o obj/map.c map.cpp
map.cpp:2: error: #include <map>: std::map is not supported -- the library has only std::string, std::array<T, N> and std::vector<T> (see docs/GENERICS.md); use a plain array or a class of your own
```

Une erreur de syntaxe au premier `<` après un nom est presque toujours un template. C'est ce que donnent vos propres templates ([`errors/twice.cpp`](examples/ch16-containers/errors/twice.cpp)) :

```sh
$ v32c++ -o obj/twice.c twice.cpp
twice.cpp:2: error: syntax error, unexpected '<', expecting COLONCOLON
---- parse failed for twice.cpp ----
```

Pour remplacer un template à vous, on utilise ce que les programmeurs C ont toujours utilisé : une classe par type d'élément (copiez-la ; sur une machine aussi petite, les copies restent courtes), un `#define` pour le type d'élément ou la taille, ou une classe de base avec des fonctions `virtual` quand les éléments sont des objets d'une même hiérarchie. Voir le [chapitre 5](05-cpp-on-vircon32.fr.md#ce-qui-nest-pas-là).

> [!NOTE]
> Les programmes de ce chapitre qui utilisent `std::string` sont compilés avec `v32c++ --silence-unused-args`. Quelques méthodes de `std::string` ne font rien (`reserve`, `shrink_to_fit`), et le compilateur Vircon32 d'origine avertit pour chaque argument inutilisé, puis s'arrête au bout de dix avertissements (le `this` d'une méthode qui l'ignore est rendu silencieux par v32c++ lui-même ; le `n` de `reserve(n)` ne l'est pas). L'option fait commencer chacune de ces fonctions par un simple `name;`, que le compilateur compte comme une utilisation. Sans elle, la compilation réussit quand même, avec un avertissement venant de `string` (`argument "n" is not used`) ; voir le [chapitre 17](17-debugging.fr.md#arguments-inutilisés).

## std::string

Un `std::string` garde ses caractères **à l'intérieur de l'objet**, dans un tableau de `V32_STRING_CAPACITY + 1` caractères, et n'alloue jamais. La raison est la copie : un objet d'une classe sans constructeur de copie est copié comme de la mémoire brute, et une chaîne qui pointerait vers de la mémoire du tas serait partagée par ses copies et libérée deux fois. Avec les caractères dans l'objet, une copie est une vraie copie indépendante, si bien qu'une chaîne peut être affectée, passée, renvoyée, contenue dans un vector ou dans un membre de classe exactement comme en C++. Le C généré montre la disposition (tiré de `v32c++ -vv`) :

```c
struct string {
    char [(V32_STRING_CAPACITY + 1)] m_data;
    int m_size;
};
```

Le prix se paie à deux endroits.

1. **La troncature.** Une chaîne qui grandirait au-delà de la capacité est coupée, sans un mot : `size()` ne dépasse jamais `capacity()`. La capacité est de **63 caractères** sauf si vous la changez, avant l'inclusion ou sur la ligne de commande, pour tout le programme :

   ```cpp
   #define V32_STRING_CAPACITY 127
   #include <string>
   ```

   ```sh
   v32c++ -D V32_STRING_CAPACITY=127 -o obj/strings.c strings.cpp
   ```

2. **Les mots.** Sur Vircon32, un `char` est un mot complet de 32 bits, si bien qu'une chaîne occupe `capacity + 2` mots quelle que soit sa longueur (65 par défaut), et en copier une les copie tous.

[`strings.cpp`](examples/ch16-containers/strings.cpp) construit une étiquette de score, joint des chaînes, fait des recherches et demande des tailles :

```cpp
// strings.cpp : std::string sur Vircon32 (chapitre 16)
#title "Strings"
#version 1.0

#include "video.h"
#include "time.h"
#include <string>

// Une étiquette de score construite avec std::string : "SCORE 001500".
std::string scoreLabel(int score) {
    std::string digits = std::to_string(score);
    std::string text = "SCORE ";
    for (int i = digits.size(); i < 6; i++) text += '0';
    text += digits;
    return text;
}

void line(int y, const std::string &s) {
    print_at(10, y, s.c_str());
}

void main() {
    std::string name = "ann";
    std::string label = scoreLabel(1500);
    std::string joined = name + ":" + std::to_string(42);
    std::string tail = label.substr(6);

    // 63 caractères est la capacité par défaut : une chaîne plus longue est coupée.
    std::string big(70, 'x');

    while (true) {
        clear_screen(color_black);
        line(10, label);
        line(30, joined);
        line(50, tail);
        line(70, "find \"ann\": " + std::to_string(joined.find("ann")));
        line(90, "find \"zz\": " + std::to_string(joined.find("zz")));
        line(110, "size of big: " + std::to_string(big.size()));
        line(130, "capacity: " + std::to_string(big.capacity()));
        line(150, "sizeof(string): " + std::to_string((int)sizeof(std::string)));
        end_frame();
    }
}
```

```sh
$ v32c++ --silence-unused-args -o obj/strings.c strings.cpp
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ v32sim -B $BIOS --fast -q -r -x --max-frames=300 --screenshot-at=30 --screenshot-file=obj/strings-%d.png bin/strings.v32 </dev/null
[screenshot] frame 30: wrote obj/strings-30.png
```

![le programme des chaînes : SCORE 001500, ann:42, résultats de find, taille 63, capacité 63, sizeof 65](images/ch16-strings.png)

Lisez l'écran en regard de la source :

- `"find \"zz\": "` affiche `-1` : `std::string::npos` vaut `-1` ici, et les tailles et positions sont de simples `int` (il n'y a pas de `size_t`), donc `if (s.find("x") != std::string::npos)` s'écrit comme d'habitude.
- `big(70, 'x')` demandait 70 caractères et en a obtenu **63**. Rien n'a averti. Avec `-D V32_STRING_CAPACITY=127`, le même programme affiche `size of big: 70`, `capacity: 127` et `sizeof(string): 129` (`127 + 2`).
- `"find \"ann\": " + std::to_string(...)` est un `const char *` plus un `std::string`, ce qui est permis ; `"a" + "b"` (deux littéraux) n'est pas du C++ non plus.

Les fonctions de texte du SDK prennent un simple pointeur, et `c_str()` et `data()` en fournissent un : le transpileur retire le `const` quand le pointeur va vers une fonction C, donc `print_at(10, 40, text.c_str());` fonctionne tel quel.

### Passez les chaînes par référence

Comme une copie, c'est l'objet entier, passer une chaîne par valeur copie 65 mots. [`bench.cpp`](examples/ch16-containers/bench.cpp) le chronomètre (les nombres sont ceux de la compilation normale ; voir [Ce que cela coûte](#ce-que-cela-coûte) pour les autres) :

| Opération | Cycles |
|---|---|
| `byValue(text)` : passage par valeur, retour par valeur | 159 |
| `byRef(text)` : passage et retour de `const std::string &` | 44 |
| construire `"SCORE " + to_string(1500)` | 896 |

La copie de bloc elle-même est bon marché (la copie passe par l'instruction de déplacement de bloc de la console), mais chaque copie supplémentaire, c'est 65 mots de pile de plus, et la version par référence à 44 cycles est aussi celle qui ne grandit pas avec la capacité. L'habitude est celle du C++ : `const std::string &` pour les paramètres.

Construire du texte est la partie coûteuse : 896 cycles pour une étiquette, environ 0,36 % des 250 000 cycles d'une trame, si bien qu'un score dessiné à chaque trame n'est rien, alors qu'une centaine d'étiquettes reconstruites à chaque trame, si. Construisez une étiquette quand sa valeur change, gardez-la dans un membre, et dessinez le membre.

### Les limites à connaître

- Pas de flux, pas de `string_view`, pas de chaînes larges, pas de `+` entre deux littéraux ; les itérateurs sont des `char *`.
- `stoi` et `stof` ne prennent que la chaîne ; `std::to_string(float)` écrit toujours six décimales.
- `at()`, `front()`, `substr()` et les autres ne vérifient **pas** les bornes et ne lèvent rien (il n'y a pas d'exceptions) ; les positions hors limites sont ramenées dans l'intervalle quand c'est bon marché, sinon l'indice est votre problème.
- Un littéral qui doit devenir une chaîne **dans la condition ou l'incrément d'une boucle** est une erreur, avec un message qui vous donne la correction :

  ```sh
  $ v32c++ -o obj/loopcond.c loopcond.cpp
  semantic error at loopcond.cpp:6: this argument needs converting to 'string', which is not supported in a loop's condition or step -- construct the object in a variable first and pass that
  ---- 1 semantic error(s) in loopcond.cpp ----
  ```
- Un transtypage de style fonction construit une chaîne temporaire : `std::string(names[i]) + ": "` fonctionne (la version 20261128 le rejetait comme erreur de syntaxe, et `bench.cpp` déclare encore une variable et y ajoute du texte, ce qui est aussi la façon la moins coûteuse de construire une ligne).

## Conteneurs

### std::array

`std::array<T, N>` est une structure contenant `T m_data[N]`. Le type d'élément peut être `int`, `float`, `bool`, `char`, n'importe quelle structure, classe, union ou énumération, un pointeur vers l'un d'eux, ou un autre `std::array` ; la longueur est un littéral entier, une constante définie par `#define` ou une constante d'énumération. Les éléments d'un type classe sont construits en même temps que le tableau et détruits avec lui. La copie du tableau entier (`b = a`) est une simple affectation de structure, et `= {1, 2, 3}` l'initialise.

`size()`, `max_size()`, `empty()`, `front()`, `back()`, `data()`, `begin()`, `end()`, `fill(v)`, `operator[]` et `at(i)` existent ; `at` ne vérifie pas les bornes. Deux tableaux de même type d'élément et de même longueur écrite différemment sont des types différents quand la longueur est une constante nommée : `std::array<int, MAX>` et `std::array<int, 8>` ne correspondent pas même quand `MAX` vaut 8, alors qu'un `#define` est développé avant l'analyse et n'a pas ce problème.

### std::vector

`std::vector<T>` contient un pointeur, une taille et une capacité. `push_back` double la capacité (4, 8, 16, ...), `reserve(n)` alloue d'avance, `clear()` garde le stockage, `erase(pos)` et `insert(pos, v)` prennent un `T *` (`v.begin() + i`), et `a = b` copie les éléments. Le stockage vient de l'allocateur qu'utilise `new` (le `malloc` du SDK par défaut, ou l'arène ou le ramasse-miettes avec `--alloc`, voir le [chapitre 8](08-memory.fr.md#allocateurs)) ; un tas épuisé n'est pas signalé par une exception (il n'y en a pas) mais se termine par une erreur CPU ([chapitre 17](17-debugging.fr.md#pièges-courants)).

[`containers.cpp`](examples/ch16-containers/containers.cpp) utilise les deux avec une petite classe `Bullet` et une classe `Enemy` :

```cpp
// containers.cpp : std::array et std::vector sur Vircon32 (chapitre 16)
#title "Containers"
#version 1.0

#include "video.h"
#include "time.h"
#include <array>
#include <vector>
#include <string>

// Un tir. Un vector garde ses éléments sous forme de mémoire brute, donc une classe dont
// le constructeur ne fait que remplir des champs (sans destructeur) est un bon élément.
struct Bullet {
    int x;
    int y;
    int dy;
    Bullet(int x, int y, int dy) : x(x), y(y), dy(dy) {}
};

// Un ennemi avec un constructeur : std::array construit chaque élément.
class Enemy {
public:
    int hp;
    int x;
    Enemy() : hp(3), x(0) {}
    bool dead() { return hp <= 0; }
};

std::array<Enemy, 4> enemies;          // portée fichier : construit au début de main
std::vector<Bullet> bullets;

int row = 0;
void say(const std::string &s) {
    print_at(10, 10 + row * 20, s.c_str());
    row++;
}

void main() {
    // La capacité double : 4, 8, 16.
    std::string caps = "capacity:";
    int last = -1;
    for (int i = 0; i < 9; i++) {
        bullets.push_back(Bullet(i * 10, 100, -2));
        if (bullets.capacity() != last) {
            last = bullets.capacity();
            caps += " " + std::to_string(last) + "@" + std::to_string(bullets.size());
        }
    }

    // Supprimer en parcourant : n'avancer que si rien n'a été supprimé.
    for (int i = 0; i < bullets.size(); ) {
        if (bullets[i].x % 20 == 0) bullets.erase(bullets.begin() + i);
        else i++;
    }

    // for sur un intervalle : une référence modifie l'élément sur place.
    for (Bullet &b : bullets) b.y += b.dy;
    int sum = 0;
    for (const Bullet &b : bullets) sum += b.y;

    // std::array d'objets : le constructeur a été exécuté pour chaque élément.
    enemies[1].hp = 0;
    int alive = 0;
    for (Enemy &e : enemies) if (!e.dead()) alive++;

    while (true) {
        row = 0;
        clear_screen(color_black);
        say(caps);
        say("after erase: size " + std::to_string(bullets.size()));
        say("sum of y: " + std::to_string(sum));
        say("enemies alive: " + std::to_string(alive) + " of " + std::to_string(enemies.size()));
        say("sizeof(Bullet): " + std::to_string((int)sizeof(Bullet)));
        say("sizeof(enemies): " + std::to_string((int)sizeof(enemies)));
        end_frame();
    }
}
```

La sortie ci-dessous est celle de l'ensemble de [`bench.cpp`](examples/ch16-containers/bench.cpp), listé ici en entier pour que rien n'y reste caché :

<details>
<summary>Le programme complet : <code>bench.cpp</code></summary>

```cpp
// bench.cpp : ce que coûtent les conteneurs et les chaînes, en cycles CPU (chapitre 16)
// Chaque test s'exécute dans une seule trame et est chronométré avec get_cycle_counter() ;
// les résultats sont affichés à l'écran et conservés dans results[] pour v32sim --dump.
#title "Container costs"
#version 1.0

#include "video.h"
#include "time.h"
#include <array>
#include <vector>
#include <string>

#define N 200

struct Shot {
    int x;
    int y;
};

int cArray[N];
std::array<int, N> stdArray;
std::vector<int> vec;
Shot pool[64];                // une réserve fixe : l'alternative à un vector
int results[10];

std::string byValue(std::string s) { return s; }
const std::string &byRef(const std::string &s) { return s; }

void main() {
    int t, sum;
    for (int i = 0; i < N; i++) { cArray[i] = i; stdArray[i] = i; vec.push_back(i); }

    // 0 : somme de N int depuis un tableau C
    t = get_cycle_counter(); sum = 0;
    for (int i = 0; i < N; i++) sum += cArray[i];
    results[0] = get_cycle_counter() - t;

    // 1 : la même depuis un std::array, par indice
    t = get_cycle_counter(); sum = 0;
    for (int i = 0; i < stdArray.size(); i++) sum += stdArray[i];
    results[1] = get_cycle_counter() - t;

    // 2 : la même depuis un std::vector, par indice
    t = get_cycle_counter(); sum = 0;
    for (int i = 0; i < vec.size(); i++) sum += vec[i];
    results[2] = get_cycle_counter() - t;

    // 3 : la même depuis un std::vector, avec un for sur intervalle
    t = get_cycle_counter(); sum = 0;
    for (int v : vec) sum += v;
    results[3] = get_cycle_counter() - t;

    // 4 : 60 appels à push_back sur un vector vide (il grandit : 4, 8, 16, 32, 64)
    std::vector<Shot> grown;
    t = get_cycle_counter();
    for (int i = 0; i < 60; i++) { Shot s; s.x = i; s.y = i; grown.push_back(s); }
    results[4] = get_cycle_counter() - t;

    // 5 : la même chose après reserve(60)
    std::vector<Shot> reserved;
    reserved.reserve(60);
    t = get_cycle_counter();
    for (int i = 0; i < 60; i++) { Shot s; s.x = i; s.y = i; reserved.push_back(s); }
    results[5] = get_cycle_counter() - t;

    // 6 : les mêmes 60 tirs dans une réserve fixe
    int used = 0;
    t = get_cycle_counter();
    for (int i = 0; i < 60; i++) { pool[used].x = i; pool[used].y = i; used++; }
    results[6] = get_cycle_counter() - t;

    // 7 : construire "SCORE 001500" (le scoreLabel de strings.cpp)
    t = get_cycle_counter();
    std::string text = "SCORE ";
    text += std::to_string(1500);
    results[7] = get_cycle_counter() - t;

    // 8 : passer une chaîne par valeur (copie deux fois son corps entier de 65 mots)
    t = get_cycle_counter();
    std::string copy = byValue(text);
    results[8] = get_cycle_counter() - t;

    // 9 : la passer par référence constante
    t = get_cycle_counter();
    const std::string &same = byRef(text);
    sum += same.size();
    results[9] = get_cycle_counter() - t;

    static const char *names[10] = {
        "C array sum", "std::array sum", "std::vector [i] sum", "vector range-for sum",
        "60 push_back", "60 push_back + reserve", "60 into fixed pool",
        "build SCORE text", "string by value", "string by const &" };
    while (true) {
        clear_screen(color_black);
        for (int i = 0; i < 10; i++) {
            std::string line = names[i];
            line += ": " + std::to_string(results[i]);
            print_at(10, 10 + i * 20, line.c_str());
        }
        end_frame();
    }
}
```

</details>

![le programme des conteneurs : croissance de la capacité 4@1 8@5 16@9, taille 4 après erase, somme 392, 3 ennemis vivants sur 4](images/ch16-containers.png)

Ce que prouve l'écran :

- **La capacité double** : le premier `push_back` alloue 4, le cinquième 8, le neuvième 16 (`4@1 8@5 16@9`).
- **La boucle de suppression** n'avance que si elle n'a rien supprimé, car `erase` décale vers le bas les éléments qui suivent. Sur neuf tirs avec `x = 0, 10, ..., 80`, les cinq dont le `x` est un multiple de 20 disparaissent, et quatre restent.
- **Le `for` sur intervalle** avec `Bullet &` modifie les éléments sur place (`sum of y` vaut 4 * 98 = 392) ; il est réécrit à l'analyse en la boucle de pointeurs qu'il représente, si bien qu'il fonctionne sur tout ce qui a des `begin()` et `end()` renvoyant `T *`, ou une classe d'itérateur à vous avec `*`, `++` et `!=`. `end()` n'est demandé qu'une fois, avant la boucle : n'ajoutez donc pas d'éléments au vector et n'en effacez pas dans la boucle. Un simple tableau C ne peut pas être l'intervalle, et l'intervalle est évalué deux fois, une pour `begin()` et une pour `end()` : utilisez donc une variable, pas un appel de fonction.
- **`std::array<Enemy, 4>`** de portée fichier a été construit (`hp` vaut 3) avant l'exécution de `main` : les globales sont construites au début de `main`.
- `sizeof(Bullet)` vaut **3** et `sizeof(enemies)` vaut **8** : les tailles sont en mots, et `Enemy` fait deux mots.

> [!NOTE]
> `bullets.push_back({i * 10, 100, -2});` est une erreur : `a braced list {...} as a call argument is not supported: build the object first (P p = {1, 2, 3}; v.push_back(p);) or name the type (v.push_back(P(1, 2, 3));)`. Construisez l'élément, `Bullet(i * 10, 100, -2)`, et c'est pourquoi `Bullet` a un constructeur.

### Les accesseurs sont écrits sur place

`v[i]` est un opérateur surchargé, et sur cette machine un appel coûte un appel, un retour et un déréférencement. Pour les classes générées, le transpileur écrit le corps de l'accesseur là où serait l'appel. [`inplace.cpp`](examples/ch16-containers/inplace.cpp) fait six lignes :

```cpp
// inplace.cpp : lire le C que deviennent std::array et std::vector (chapitre 16)
// v32c++ -vv --no-inline-containers -o obj/inplace.c inplace.cpp   montre les appels à la place
#include <array>
#include <vector>

std::array<int, 4> a;
std::vector<int> v;

int f(int i) { return a[i] + v[i]; }

void main() {
    v.push_back(1);
    f(0);
}
```

Le C généré pour `f` est une simple indexation de tableau :

```c
int f__int(int i)
{
    {
        int __v32_ret_tmp0 = (a.m_data[i] + v.m_data[i]);
        return __v32_ret_tmp0;
    }
}
```

et avec `--no-inline-containers`, qui garde chaque accesseur sous forme d'appel (utile pour lire le C généré à côté de la classe d'où il vient, et pour rien d'autre) :

```c
int f__int(int i)
{
    {
        int __v32_ret_tmp0 = ((*array_int_4__op_index__int((&a), i)) + (*vector_int__op_index__int((&v), i)));
        return __v32_ret_tmp0;
    }
}
```

Il en va de même pour `size()`, `empty()`, `front()`, `back()`, `data()`, `begin()`, `end()` et `capacity()`. Tout ce qui modifie le conteneur (`push_back`, `erase`, `resize`, `insert`) reste un appel. Un accesseur qui mentionnerait le conteneur deux fois, ou pas du tout, n'est écrit sur place que si l'expression du conteneur ne contient aucun appel : `makeList().back()` garde son appel, si bien que `makeList()` ne s'exécute qu'une fois.

### Les pièges

- **Les éléments sont de la mémoire brute.** Un vector copie les éléments par simple affectation et n'exécute jamais le constructeur ni le destructeur d'un élément. Les nombres, les pointeurs, les structures simples et les classes dont le constructeur ne fait que remplir des champs se comportent comme prévu, fonctions virtuelles comprises. Une classe avec un *destructeur* reçoit un avertissement, et l'avertissement dit tout :

  ```sh
  $ v32c++ -o obj/vecdtor.c vecdtor.cpp
  vecdtor.cpp:9: warning: std::vector<Res>: Res has a destructor, but a std::vector does not
        run it for its elements (they are copied in and dropped as raw memory).
        Whatever the destructor releases is yours to release, or hold pointers:
        std::vector<Res *>. [-Wvector-destructor]
  ```

  Stockez des pointeurs (`std::vector<Enemy *>`) pour ces classes, ou transformez l'avertissement en erreur avec `--warn-error=vector-destructor`.
- **Les copies autres que `a = b` sont refusées.** Sans constructeurs de copie, chacune laisserait deux vectors propriétaires d'un même tampon :

  ```sh
  $ v32c++ -o obj/vecbyval.c vecbyval.cpp
  vecbyval.cpp:3: error: a std::vector can't be passed by value (it would share its storage with the original): pass a reference, `std::vector<T> &`
  vecbyval.cpp:6: error: a std::vector can't be initialized from another value: declare it empty, then assign (`b = a;` copies the elements) or push_back
  ---- parse failed for vecbyval.cpp ----
  ```
- **Une référence dans un vector meurt quand il grandit**, exactement comme en C++, mais ici rien ne plante : [`bugs/dangling.cpp`](examples/ch17-debugging/bugs/dangling.cpp) écrit à travers une référence périmée et l'écriture est perdue (le chapitre 17 le montre). Utilisez un indice, ou faites d'abord un `reserve`.
- **`std::vector<std::vector<int> >`** a besoin de l'espace entre les deux `>` (`>>` est ici l'opérateur de décalage), et les vectors internes sont de la mémoire brute comme n'importe quel autre élément : ils ne sont pas construits.
- La croissance copie chaque élément : faites donc un `reserve(n)` quand la taille est connue.

## Tableaux fixes

L'alternative est un simple tableau dans une classe, avec un compteur. [`fixedpool.cpp`](examples/ch16-containers/fixedpool.cpp) a la forme à laquelle finit par aboutir la plupart du code de jeu sur cette machine :

```cpp
// fixedpool.cpp : une réserve de capacité fixe, l'alternative à std::vector avec un simple tableau
#title "Fixed pool"
#version 1.0

#include "video.h"
#include "time.h"
#include <string>

#define MAX_SHOTS 8

struct Shot {
    int x;
    int y;
    int dy;
};

// Jusqu'à MAX_SHOTS tirs dans un tableau qui vit à l'intérieur de l'objet.
// Rien n'est alloué, rien ne peut échouer à mi-chemin, et supprimer un tir
// revient à l'échanger avec le dernier (l'ordre n'a pas d'importance pour des tirs).
class ShotPool {
public:
    ShotPool() : count(0) {}

    bool add(int x, int y, int dy) {
        if (count == MAX_SHOTS) return false;       // pleine : l'appelant décide
        shots[count].x = x;
        shots[count].y = y;
        shots[count].dy = dy;
        count++;
        return true;
    }

    void update() {
        for (int i = 0; i < count; ) {
            shots[i].y += shots[i].dy;
            if (shots[i].y < 40) {                  // sorti par le haut : suppression par échange
                count--;
                shots[i] = shots[count];
            } else {
                i++;
            }
        }
    }

    int size() { return count; }
    Shot &at(int i) { return shots[i]; }

private:
    Shot shots[MAX_SHOTS];
    int count;
};

ShotPool pool;

void main() {
    int frame = 0;
    int refused = 0;
    while (true) {
        if (frame % 10 == 0 && !pool.add(100 + frame, 300, -4)) refused++;
        pool.update();

        clear_screen(color_black);
        for (int i = 0; i < pool.size(); i++) {
            Shot &s = pool.at(i);
            print_at(s.x, s.y, "^");
        }
        std::string info = "shots: " + std::to_string(pool.size());
        info += "  refused: " + std::to_string(refused);
        print_at(10, 10, info.c_str());
        end_frame();
        frame++;
    }
}
```

![des tirs qui montent à l'écran depuis une réserve fixe de huit](images/ch16-fixedpool.png)

Pourquoi c'est souvent la meilleure conception :

- **Pas de tas.** La réserve fait partie de ce qui la possède (une globale, un membre, une locale dans `main`). Rien n'est alloué, rien ne grandit, rien ne se fragmente, et la mémoire utilisée par le programme est la même à la trame 1 et à la trame 100 000. Un jeu qui ne doit jamais manquer de mémoire au milieu d'un niveau tient davantage à cette propriété qu'au redimensionnement.
- **Une réserve pleine est une décision, pas un plantage.** `add` renvoie `false` quand le tableau est plein et l'appelant choisit : abandonner le tir, remplacer le plus ancien, le compter (`refused`). Un vector allouerait davantage, ou, sur un tas épuisé, échouerait par une erreur CPU, et non par une valeur que vous pouvez tester (chapitre [17](17-debugging.fr.md#pièges-courants)).
- **La suppression par échange** (`shots[i] = shots[count]` après `count--`) est en O(1) et garde les tirs vivants regroupés au début, au prix de l'ordre, dont les tirs n'ont pas besoin. L'`erase` d'un vector décale tout ce qui suit l'élément.
- **Le coût est visible dans la source.** La boucle touche `count` éléments et aucun code caché ne s'exécute (la section suivante donne les chiffres).

La limite est celle que vous avez choisie : huit tirs. Choisissez-la d'après la conception (le maximum que le joueur peut tirer pendant la durée de vie d'un tir), pas par crainte. Le [chapitre 8](08-memory.fr.md#réserves-dobjets) construit la même idée pour des objets avec constructeurs et fonctions virtuelles, et les jeux des chapitres [13](13-tutorial-pong.fr.md) à [15](15-tutorial-scroller.fr.md) utilisent des réserves comme celle-ci.

## Ce que cela coûte

[`bench.cpp`](examples/ch16-containers/bench.cpp) exécute chaque test dans une seule trame et le chronomètre avec `get_cycle_counter()`. Les tests de tableaux additionnent 200 `int` ; les tests de vectors ajoutent 60 structures `Shot` de deux mots. Le programme affiche aussi les chiffres à l'écran :

![l'écran de chronométrage de bench.cpp](images/ch16-bench.png)

Cycles pour le test entier, à partir de trois compilations de la même source : la cartouche normale, la cartouche `v32opt -O3` que `Make.sh` construit à côté (`bin/benchOpt.v32`), et la compilation normale avec `--no-inline-containers`.

| Test | Normale | Opt | `--no-inline-containers` |
|---|---:|---:|---:|
| somme de 200 int, tableau C | 3017 | 2808 | 3017 |
| somme de 200 int, `std::array`, `a[i]` et `a.size()` | 3017 | 2808 | 9231 |
| somme de 200 int, `std::vector`, `v[i]` et `v.size()` | 3218 | 3009 | 10235 |
| somme de 200 int, `std::vector`, `for` sur intervalle | 3022 | 2614 | 3054 |
| 60 `push_back`, sans `reserve` | 5517 | 5361 | 5517 |
| 60 `push_back` après `reserve(60)` | 2955 | 2887 | 2955 |
| 60 ajouts à un tableau fixe | 1515 | 1447 | 1515 |
| construire `"SCORE " + to_string(1500)` | 896 | 814 | 896 |
| chaîne par valeur / par `const &` | 159 / 44 | 151 / 31 | 159 / 44 |

Ce que dit le tableau :

- **Les accesseurs sur place rendent `std::array` aussi rapide qu'un tableau C** (3017 contre 3017, environ 15 cycles par élément, presque tout pour la boucle et le chargement). Le vector paie un peu pour lire `m_data` à travers un pointeur (3218). Sans la réécriture sur place, les mêmes boucles sont trois fois plus lentes (9231, 10235) : c'est l'optimisation qui rend les conteneurs utilisables, et elle est active par défaut.
- **Le `for` sur intervalle est la façon la plus rapide de parcourir un vector** : il demande `end()` une fois, puis avance un pointeur, 3022 contre 3218 pour la boucle indexée, et 2614 contre 3009 après `v32opt -O3`. Prenez l'indice quand vous en avez besoin, ou quand la boucle ajoute ou efface.
- **La croissance coûte.** Soixante appels à `push_back` sans `reserve` prennent 5517 cycles ; après `reserve(60)`, 2955, presque moitié moins. Les paliers de croissance (4, 8, 16, 32, 64) allouent, copient et libèrent chacun. Ajouter à un tableau fixe prend 1515 : environ 25 cycles par élément, contre environ 49 pour un vector réservé, où chaque `push_back` est un appel.
- **L'optimiseur aide de quelques pour cent ici** (7 % sur les boucles simples), pas plus : ce code est fait d'accès mémoire et de contrôle de boucle, que `v32opt` ne peut pas supprimer. Le chapitre [18](18-advanced-features.fr.md#performances) examine ce qu'il aide vraiment.
- **Le texte est la partie coûteuse d'une trame typique.** Profiler le banc d'essai avec le `--profile-by=function` de v32sim (chapitre [18](18-advanced-features.fr.md#performances)) met en tête `string__append__char_ptr`, `print_at` et `std__to_string__int` : le code d'affichage qui imprime les résultats coûte plus que le code mesuré.

## Choisir

| Il vous faut | Utilisez | Parce que |
|---|---|---|
| Un nombre fixe de choses connu à la compilation (4 bunkers, 8 emplacements) | `std::array<T, N>` ou un simple `T a[N]` | même vitesse qu'un tableau C, bornes dans le type, copiable en entier |
| Une réserve avec un maximum (tirs, particules, ennemis) | un tableau fixe dans une classe avec `count` | pas de tas, une réserve pleine se gère au grand jour, suppression par échange |
| Une liste dont la taille est inconnue et change rarement (les bonus d'un niveau, chargés une fois) | `std::vector<T>` avec `reserve` | le code le plus simple ; une seule allocation |
| Une liste qui grandit et rétrécit à chaque trame | une réserve fixe, ou un vector avec `reserve` jusqu'au maximum et `clear()` | les paliers de croissance coûtent des allocations et des copies |
| Des objets avec destructeurs, ou dans une hiérarchie de classes | `std::vector<T *>` ou un tableau de pointeurs, possédés ailleurs | un vector n'exécute jamais les destructeurs des éléments |
| Du texte court qui change rarement (étiquettes, noms) | `std::string` dans un membre, passé en `const std::string &` | copies indépendantes, n'alloue jamais |
| Beaucoup de chaînes, ou des chaînes longues | `const char *` vers la ROM, ou un `V32_STRING_CAPACITY` plus petit | chaque chaîne fait `capacity + 2` mots, quelle que soit sa longueur |
| Une map ou un set | un tableau trié et une recherche dichotomique, ou une petite table de hachage écrite par vous | la bibliothèque n'en a pas |

Tout ici est du simple C généré. Quand un conteneur fait quelque chose d'inattendu, lisez la classe générée (`-vv`, chapitre [17](17-debugging.fr.md)) plutôt que de deviner : elle est courte, elle est dans votre dossier `obj/`, et c'est le code qui s'exécute.

---

← [15. Tutoriel : un scroller](15-tutorial-scroller.fr.md) · [Index](README.fr.md) · [17. Débogage](17-debugging.fr.md) →
