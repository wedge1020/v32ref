[English](17-debugging.md) | [Español](17-debugging.es.md) | **Français**

# 17. Débogage

Une cartouche C++ passe par plus d'outils qu'une cartouche en assembleur (v32c++, un compilateur C, l'assembleur, `packrom`), et une erreur peut être signalée par n'importe lequel d'entre eux, chacun avec sa propre voix. Ce chapitre suit le problème le long de cette chaîne : d'abord les **diagnostics** (ce que dit v32c++, ce que dit le compilateur C, et comment faire parler ce dernier en termes de vos lignes C++), puis la **lecture du C généré** (`-vv`, `-vvv`), puis les **cartes de débogage** et v32sim utilisé comme débogueur au niveau source sur des cartouches C++ (points d'arrêt sur des fonctions et sur `file:line`, piles d'appels, variables locales, objets, points de surveillance, profils), puis les **erreurs CPU** qu'un programme C++ peut déclencher, et enfin un catalogue des **pièges courants** avec leurs symptômes.

Il vous faut les chapitres [3](03-hello-world.fr.md) et [4](04-the-build-pipeline.fr.md) (compiler une cartouche), et les chapitres [6](06-classes-and-objects.fr.md) et [7](07-inheritance-and-virtual.fr.md) pour les exemples de classes. Les programmes se trouvent dans [`examples/ch17-debugging/`](examples/ch17-debugging/). Tout a été lancé avec v32cxx 20270101-release, v32cc 20270101-release, v32as 20270101-release, v32opt et v32sim 20270101-release et le StandardBios (`$BIOS` est le chemin de son `StandardBios.v32`) ; chaque session est une sortie réelle, raccourcie là où c'est indiqué. Pour le côté matériel d'un plantage, voyez la table des erreurs CPU dans la [référence](../asmref.fr.md#codes-derreur-du-cpu) et le chapitre 15 de la [série sur l'assembleur](../v32as/15-debugging.fr.md#erreurs-cpu).

> [!TIP]
> Le [tutoriel v32sim](../v32sim/README.fr.md) traite le débogueur en profondeur, pour tous les langages : débogage au niveau source ([chapitre 7](../v32sim/07-source-level-debugging.fr.md)), scripts batch, entrées scriptées, suites de tests, statistiques de trame et profileur.

## Sommaire

- [Lire les diagnostics](#lire-les-diagnostics)
- [Lire le C généré](#lire-le-c-généré)
- [Cartes de débogage : -g](#cartes-de-débogage---g)
- [Déboguer avec v32sim](#déboguer-avec-v32sim)
- [Erreurs CPU](#erreurs-cpu)
- [Pièges courants](#pièges-courants)
- [Une liste de vérification](#une-liste-de-vérification)

## Lire les diagnostics

La compilation d'une cartouche peut échouer à quatre endroits, et savoir lequel a parlé, c'est la moitié de la correction.

```mermaid
flowchart LR
    A[game.cpp] -->|v32c++| B[game.c]
    B -->|compile ou v32cc| C[game.asm]
    C -->|assemble ou v32as| D[game.vbin]
    D -->|packrom| E[game.v32]
    A -. syntaxe, sémantique, non pris en charge, avertissements .-> X1((v32c++))
    B -. noms non déclarés, types incorrects .-> X2((compilateur C))
    C -. instruction inconnue dans les blocs asm .-> X3((assembleur))
    D -. texture ou son manquant .-> X4((packrom))
```

### v32c++ : syntaxe, sémantique et non pris en charge

Les messages ont la forme `file:line: error: text` (les sémantiques `semantic error at file:line: text`), la forme vers laquelle les éditeurs et `make` savent sauter. v32c++ ne dit rien en cas de succès, se termine avec le code 1 à la moindre erreur et n'écrit alors aucun fichier de sortie. Quatre petits fichiers dans [`diagnostics/`](examples/ch17-debugging/diagnostics/) montrent les différents types.

**Les erreurs de syntaxe** sont signalées là où l'analyseur s'en est aperçu, ce qui est souvent la ligne *après* l'erreur. [`syn.cpp`](examples/ch17-debugging/diagnostics/syn.cpp) oublie un `;` après `int y` à la ligne 7 :

```sh
$ v32c++ -o obj/syn.c syn.cpp
syn.cpp:8: error: syntax error, unexpected VOID_KW, expecting ';' or ':'
---- parse failed for syn.cpp ----
```

Les noms de jetons sont ceux de la grammaire (`VOID_KW`, `INT_KW`), pas ceux du C++ ; lisez-les comme « le mot-clé `void` ». Quand un message n'a pas de sens, regardez la ligne au-dessus.

**Les erreurs sémantiques** viennent de la passe qui connaît les classes. [`sem.cpp`](examples/ch17-debugging/diagnostics/sem.cpp) appelle une méthode avec trop peu d'arguments et touche un membre privé ; v32c++ signale les deux avant de s'arrêter :

```sh
$ v32c++ -o obj/sem.c sem.cpp
semantic error at sem.cpp:14: 'move' expects 1 argument(s), but 0 were given
semantic error at sem.cpp:15: 'secret' is a private member of class 'Ball' and cannot be accessed here
---- 2 semantic error(s) in sem.cpp ----
```

**Les fonctionnalités non prises en charge** le disent, ou échouent par une erreur de syntaxe au premier jeton que la grammaire ne connaît pas. [`unsup.cpp`](examples/ch17-debugging/diagnostics/unsup.cpp) utilise un membre de données `static` et une lambda :

```sh
$ v32c++ -o obj/unsup.c unsup.cpp
unsup.cpp:4: error: static class members are not supported: use a variable or a function at file scope (a namespace groups them, `namespace CounterData { int count; int next(); }`)
unsup.cpp:8: error: syntax error, unexpected '['
---- parse failed for unsup.cpp ----
```

Les templates, les exceptions, la RTTI et l'héritage multiple sont refusés aussi, et ne seront pas ajoutés ; voir le [chapitre 5](05-cpp-on-vircon32.fr.md#ce-qui-nest-pas-là).

### Les avertissements de v32c++

Un avertissement s'affiche avec son type entre crochets et n'arrête pas la compilation. [`warn.cpp`](examples/ch17-debugging/diagnostics/warn.cpp) utilise `unsigned`, que Vircon32 n'a pas (chaque entier est un mot signé de 32 bits) :

```sh
$ v32c++ -o obj/warn.c warn.cpp
warn.cpp:5: warning: `unsigned` is treated as plain int (Vircon32 has only a signed 32-bit integer): <, >, /, % and >> on it are done as unsigned operations (see --no-unsigned-ops); a conversion to float above 2^31 still reads it as negative (reported once) [-Wunsigned]
```

`v32c++ --list-warnings` liste les types (`rom`, `unsigned`, `dropped-args`, `vector-destructor`, `include-in-body`, `undefined-reference`, `no-effect`, `dynamic-cast`, ... dix-neuf en tout), et `--warn-error` les transforme tous en erreurs, ou seulement les types que vous nommez (`--warn-error=unsigned,vector-destructor`). Une compilation de version finale qui doit rester propre l'utilise :

```sh
$ v32c++ --warn-error -o obj/warn.c warn.cpp
warn.cpp:5: warning: `unsigned` is treated as plain int ... [-Wunsigned]
---- 1 warning(s) treated as errors (--warn-error) ----
$ echo $?
1
```

### Le compilateur C

v32c++ ne vérifie pas tout : un membre qui n'existe pas, un nom non déclaré ou un appel à une fonction du SDK qui n'existe pas passent au travers, et c'est le **compilateur C** qui les trouve. [`cerr.cpp`](examples/ch17-debugging/diagnostics/cerr.cpp) contient trois de ces erreurs (`b.speed`, `undefinedName`, et `draw_rectangle`, que le SDK n'a pas : les rectangles se dessinent avec la région du BIOS, [chapitre 10](10-graphics.fr.md#dessiner)) :

```sh
$ v32c++ -o obj/cerr.c cerr.cpp
$ echo $?
0
$ compile obj/cerr.c -o obj/cerr.asm
obj/cerr.c:24:8: fatal error: "speed" is not a member of type "Ball"
compile: error: compilation terminated
$ echo $?
1
```

Le `compile` d'origine s'arrête à la **première** erreur et nomme une ligne du *C* généré (`obj/cerr.c:24`), pas de votre C++. Deux façons de remonter de là à votre source :

1. La **carte des lignes** qu'écrit `-g`, `obj/cerr.c.debug`, une ligne `c_path,c_line,cpp_path,cpp_line[,function]` par ligne mise en correspondance. Cherchez la ligne la plus proche à 24 ou au-dessus (`obj/cerr.c,24,cerr.cpp,13` : ligne 13 de `cerr.cpp`).
2. **v32cc**, le compilateur C de la communauté, lit les marqueurs `#line` ; avec `--line-markers`, ses messages nomment donc votre fichier et votre ligne, et il signale toutes les erreurs qu'il trouve, pas seulement la première :

```sh
$ v32c++ --line-markers -o obj/cerr2.c cerr.cpp
$ v32cc -S --target-compat=v32cxx obj/cerr2.c -o obj/cerr2.asm
cerr.cpp:13:8: error: no member named 'speed' in struct Ball
cerr.cpp:13:14: error: cannot assign int to struct Ball
cerr.cpp:14:14: error: 'undefinedName' undeclared
cerr.cpp:15:5: warning: implicit declaration of function 'draw_rectangle' [-Wimplicit-function]
v32cc: error: parser finished with errors
```

Même si vous livrez avec le compilateur d'origine, compiler avec `--compiler=v32cc` pendant que vous corrigez une pile d'erreurs est une bonne habitude ; voir le [chapitre 4](04-the-build-pipeline.fr.md#choisir-le-compilateur-c) et le [chapitre 18](18-advanced-features.fr.md#le-backend-v32cc).

### L'assembleur et packrom

Les erreurs y sont plus rares et viennent presque toujours d'un `asm` en ligne ou d'une ressource manquante : une instruction que l'assembleur ne connaît pas (`obj/asm.asm:997: parser error: invalid start of sentence: Identifier: nop` : Vircon32 n'a pas de `nop`) ou un chemin `#texture` ou `#sound` qui n'existe pas (signalé par `Make.sh` quand il convertit les ressources). Corrigez le fichier que nomme le message ; les numéros de ligne renvoient au `.asm` généré.

### Arguments inutilisés

Le compilateur d'origine avertit pour chaque argument de fonction qui n'est pas utilisé, et s'arrête au bout de dix avertissements. Le `this` caché d'une méthode qui ne touche aucun membre ne compte plus : depuis v32cxx `20261204-dev`, une telle méthode commence par un simple `this;`. Il reste un paramètre à vous que rien ne lit, et les paramètres de quelques méthodes de `std::string` (`reserve(int n)` ne fait rien). Les avertissements portent sur le C généré, pas sur votre logique :

```sh
$ ./Make.sh
...
obj/strings.c:193:42: warning: argument "n" is not used
```

`--silence-unused-args` fait commencer chaque fonction qui ignore un paramètre par un simple `name;`, que le compilateur compte comme une utilisation, au prix d'un peu de code par paramètre ; ensuite, la compilation est silencieuse. Utilisez-la dans `v32c++` (le `Make.sh` généré la répète). Quand il y en a plus de dix, vous ne voyez que les dix premiers, et c'est pourquoi une longue liste peut sembler s'arrêter brusquement.

Un second avertissement, inoffensif, est `variable "Base_vtable_instance" is not used` : la vtable d'une classe dont le constructeur propre n'est appelé par rien (une base abstraite, par exemple, car chaque constructeur dérivé installe sa propre table). Il ne change rien au programme.

## Lire le C généré

Quand le comportement vous surprend, lisez ce que v32c++ a écrit. `-v` affiche les étapes ; **`-vv`** écrit aussi des commentaires dans le C là où la traduction est la moins évidente : vtables, le `this` explicite, ce que deviennent `new` et `delete`, les destructeurs en sortie de portée, les appels virtuels. Il ne change jamais le code. [`shapes.cpp`](examples/ch17-debugging/shapes.cpp) est une petite hiérarchie (`Shape`, `Rect : Shape`, `Square : Rect`, toutes avec un `area()` virtuel), utilisée dans tout le reste du chapitre :

```cpp
// shapes.cpp : une petite hiérarchie de classes à déboguer (chapitre 17)
#title "Debug me"
#version 1.0

#include "video.h"
#include "time.h"

// Classe de base : un objet avec une position et un area() virtuel.
class Shape {
public:
    int x;
    int y;
    Shape(int x, int y) : x(x), y(y) {}
    virtual int area() { return 0; }
};

class Rect : public Shape {
public:
    int w;
    int h;
    Rect(int x, int y, int w, int h) : Shape(x, y), w(w), h(h) {}
    virtual int area() {
        int result = w * h;
        return result;
    }
};

class Square : public Rect {
public:
    Square(int x, int y, int side) : Rect(x, y, side, side) {}
};

int total(Shape *list[], int count) {
    int sum = 0;
    for (int i = 0; i < count; i++) {
        int a = list[i]->area();
        sum += a;
    }
    return sum;
}

int grandTotal = 0;

void main() {
    Rect r(10, 20, 3, 4);
    Square s(0, 0, 5);
    Shape *shapes[2];
    shapes[0] = &r;
    shapes[1] = &s;
    grandTotal = total(shapes, 2);
    while (true) {
        clear_screen(color_black);
        print_at(10, 10, "debug me");
        end_frame();
    }
}
```

`v32c++ -vv -o obj/shapes.c shapes.cpp` donne, en partie (les longs commentaires sont coupés ici) :

```c
/* a vtable type: one function-pointer field per virtual method, ... */
struct Shape_VTable {
    int(Shape *)* Shape__area__void;
};

struct Shape {
    /* C has no built-in dynamic dispatch -- this pointer to a table of function pointers ... */
    Shape_VTable *vtable;
    int x;
    int y;
};

/* every object of this class points its own vtable field at THIS single, shared instance ... */
Rect_VTable Rect_vtable_instance = {
    (int(Shape *)*)&Rect__area__void
};

void Rect__Rect__int_int_int_int(Rect * this, int x, int y, int w, int h)
{
    Shape__Shape__int_int(((Shape *)this), x, y);
    (this->w = w);
    (this->h = h);
    (this->vtable = (&Rect_vtable_instance));
}

int total__Shape_ptr_ptr_int(Shape * * list, int count)
{
    int sum = 0;
    for (int i = 0; (i < count); (i++))
    {
        Shape * v32_temp_0 = list[i];
        int a = v32_temp_0->vtable->Shape__area__void(v32_temp_0);
        (sum += a);
    }
    ...
```

Tout ce qu'il faut pour déboguer une classe est dans ce C : un objet est une structure dont le **premier mot est le pointeur de vtable**, puis viennent les champs de la classe de base, puis ceux de la classe dérivée (`vtable, x, y, w, h` pour un `Rect`) ; une méthode est une fonction dont le nom épelle la classe, la méthode et les types des paramètres (`Rect__area__void`) et dont le premier paramètre est `this` ; un constructeur fixe le pointeur de vtable **après** l'exécution du constructeur de base, si bien qu'un appel virtuel dans un constructeur de base atteint la version de base, comme en C++ ; et un appel virtuel s'écrit `p->vtable->name(p)`. Les noms qui commencent par `__v32_` (`__v32_ret_tmp0`) sont les temporaires du transpileur.

**`-vvv`** ajoute les dumps internes et, chose utile, un **journal des notes d'abaissement** (*lowering notes*) : une ligne pour chaque endroit où v32c++ a réécrit votre code pour contourner une bizarrerie du compilateur Vircon32. [`lowering.cpp`](examples/ch17-debugging/lowering.cpp) contient un ternaire dans une déclaration et un décalage signé :

```sh
$ v32c++ -vvv -o obj/lowering.c lowering.cpp 2>&1 | sed -n '/lowering notes/,$p'
---- lowering notes (quirk-driven rewrites) ----
line 3: rewrote `m = cond ? a : b` (declaration) into an if/else
line 4: rewrote a signed `>>` as an arithmetic shift (Vircon32's shift is logical; --no-signed-shift to keep it, or use `unsigned`)
stage 4: running code generator
wrote generated Vircon32 C to obj/lowering.c
```

Si une ligne critique est plus lente qu'elle n'en a l'air, consultez les notes : un `>>` signé fait quelques instructions, pas une seule (l'option `--no-signed-shift` garde le décalage logique en une instruction, qui est faux pour les nombres négatifs).

## Cartes de débogage : -g

`-g` fait écrire à v32c++ `<output>.c.debug`, une table clairsemée qui fait correspondre des lignes du C généré à votre source, sur le modèle des cartes de débogage de Vircon32 lui-même. Pour `shapes.cpp` :

```text
obj/shapes.c,69,shapes.cpp,13,Shape__Shape__int_int
obj/shapes.c,77,shapes.cpp,14,Shape__area__void
obj/shapes.c,87,shapes.cpp,21,Rect__Rect__int_int_int_int
obj/shapes.c,96,shapes.cpp,22,Rect__area__void
obj/shapes.c,98,shapes.cpp,23
obj/shapes.c,99,shapes.cpp,24
obj/shapes.c,106,shapes.cpp,30,Square__Square__int_int_int
```

La carte seule est pour vous et pour les outils qui la lisent. Pour s'en servir depuis un débogueur, la ligne C doit parvenir jusqu'à l'assembleur et à la cartouche, et cela dépend du compilateur :

| | `compile -g` d'origine + `assemble -g program` | `v32cc -g` + `v32as -g` (`--compiler=v32cc`) |
|---|---|---|
| La ligne source que montre v32sim | une ligne du **C** généré (`shapes.c:96`) | une ligne de votre **C++** (`shapes.cpp:24`) |
| `break FUNCTION` | oui, par le nom C (`Rect__area__void`) | oui |
| `break FILE:LINE` | le fichier `.c` | votre fichier `.cpp` |
| `bt`, `finish`, `next`, `until` | oui | oui |
| `locals`, `print` des variables locales | non | oui, avec les noms C++ |

Le compilateur d'origine refuse `#line` ; avec lui, la ligne C++ ne peut donc être cherchée qu'à la main dans la carte `.c.debug`. Avec v32cc, `--line-markers` (implicite avec `-g --compiler=v32cc`) écrit `#line N "file.cpp"` avant chaque fonction et chaque instruction, v32cc transmet le fichier et la ligne dans des commentaires `;@src` de l'assembleur et `;@var` pour chaque variable locale, `v32as -g` les transforme en `.vbin.debug` et `.vbin.vars`, et v32sim les lit à côté de la cartouche. Une seule commande met tout cela en place :

```sh
$ v32c++ -g --compiler=v32cc --assembler=v32as -o obj/shapes.c shapes.cpp
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
```

Le `Make.sh` généré lance `v32cc -S --target-compat=v32cxx -g` et `v32as -g -B -c`, puis `packrom` ; `obj/` finit par contenir `shapes.asm.debug`, `shapes.vbin.debug`, `shapes.vbin.vars`, `shapes.vbin.sym` à côté du XML de la cartouche, et `bin/shapes.v32` est la cartouche. Le code que le transpileur écrit sans équivalent en C++ (les allocateurs `v32_new_*`, un appel de destructeur en sortie de portée, l'épilogue d'une fonction) prend la ligne de l'instruction la plus proche, et l'accolade fermante `}` d'une fonction montre la ligne qui suit sa dernière instruction.

Pour le compilateur d'origine, la compilation se fait à la main, car `Make.sh` ne passe pas `-g` à `compile` ni à `assemble` :

```sh
$ v32c++ -g -o obj/shapes.c shapes.cpp
$ compile -g obj/shapes.c -o obj/shapes.asm
$ assemble -g program obj/shapes.asm -o obj/shapes.vbin
$ mkdir -p bin && packrom obj/shapes.xml -o bin/shapes.v32
```

(`program` est le mode de référence de l'assembleur d'origine : adresses en mots relatives au début du programme, ce qu'attend v32sim.)

> [!TIP]
> Déboguez la cartouche **normale**, `bin/shapes.v32`, pas `shapesOpt.v32`. `v32opt` réécrit le code et déplace des variables dans des registres ; v32sim les suit grâce aux enregistrements `;@home` quand il le peut et affiche `<optimized out>` quand il ne le peut pas, mais c'est la compilation directe qui dit la vérité sur votre source.

## Déboguer avec v32sim

[v32sim](https://github.com/wedge1020/v32sim) exécute la cartouche et fait aussi office de débogueur. Lancez-le avec le BIOS, `-L src` (mode niveau source : `step` et `next` avancent ligne source par ligne source, la ligne étant affichée à chaque arrêt) et `--source`. Les commandes viennent du terminal, ou d'un fichier ou de l'entrée standard en mode batch (`-q`), ce qu'utilisent les sessions ci-dessous, pour pouvoir être rejouées. Les commandes qui comptent pour le C++ :

| Commande | Effet |
|---|---|
| `break FILE:LINE`, `break LINE` | point d'arrêt sur une ligne source (la ligne suivante qui a du code, si celle-ci n'en a pas) |
| `break FUNCTION` | point d'arrêt sur la première instruction d'une fonction, par son nom C |
| `tbreak ...`, `unbreak N` | point d'arrêt à usage unique ; supprimer le point d'arrêt N |
| `continue`, `run N` | reprendre ; exécuter N trames |
| `step`, `next` | jusqu'à la ligne source suivante, en entrant dans les appels ou en les sautant |
| `finish` | exécuter jusqu'au retour du cadre sélectionné |
| `until`, `until LINE` | sortir d'une boucle ; exécuter jusqu'à une ligne |
| `bt`, `up`, `down`, `frame N` | la chaîne d'appels, le cadre sélectionné |
| `locals [NAME]` | variables locales et paramètres du cadre sélectionné, avec types et valeurs |
| `print/F X`, `x/F X [N]` | une valeur ; N mots à partir de X (`/d` décimal, `/x` hexa, `/f` float, `/s` chaîne) |
| `list [FILE:LINE\|FUNCTION]` | le source autour de la ligne courante |
| `watch LOC OP VAL` | s'arrêter quand une globale ou un mot mémoire remplit une condition |
| `screenshot FILE` | écrire l'écran dans un fichier |

### Une session sur des lignes C++

[`sessions/cxx-break.cmd`](examples/ch17-debugging/sessions/cxx-break.cmd) s'arrête dans `Rect::area()` sur sa ligne source, regarde la pile et les variables locales, remonte vers l'appelant, examine l'objet et exécute jusqu'au retour. La cartouche a été compilée avec `-g --compiler=v32cc` comme plus haut :

```sh
$ cat sessions/cxx-break.cmd
# break on a C++ line, look around, climb the stack, run to the return
break shapes.cpp:24
continue
bt
locals
list
up
locals i
frame 0
print/x this
x/d 0x003FFFE9 5
print/x [[this]]
finish
quit
$ v32sim -B $BIOS --fast -q -L src --source bin/shapes.v32 < sessions/cxx-break.cmd
[break] 0x200000EE (shapes.cpp:24 in Rect__area__void)
[breakpoint] triggered on 0x200000EE (shapes.cpp:24 in Rect__area__void)
#0  Rect__area__void (shapes.cpp:24)
#1  total__Shape_ptr_ptr_int (shapes.cpp:36)  [0x2000013B]
#2  main (shapes.cpp:50)  [0x20000191]
#3  ?? [0x20000004]
#4  ?? [0x10000008]
grandTotal = 0    (int, @0x00000001)
Shape_vtable_instance = {Shape__area__void = 0x200000AB <Shape__area__void>}    (struct:Shape_VTable:1{Shape__area__void:ptr@0}, @0x00000002)
Rect_vtable_instance = {Shape__area__void = 0x200000DF <Rect__area__void>}    (struct:Rect_VTable:1{Shape__area__void:ptr@0}, @0x00000003)
Square_vtable_instance = {Shape__area__void = 0x200000DF <Rect__area__void>}    (struct:Square_VTable:1{Shape__area__void:ptr@0}, @0x00000004)
this = 0x003FFFE9    (ptr, BP+2)
result = 12    (int, BP-1)
__v32_ret_tmp0 = 0    (int, BP-2)
     20	    int h;
     21	    Rect(int x, int y, int w, int h) : Shape(x, y), w(w), h(h) {}
     22	    virtual int area() {
     23	        int result = w * h;
=>   24	        return result;
     25	    }
     26	};
     27	
     28	class Square : public Rect {
     29	public:
#1  total__Shape_ptr_ptr_int (shapes.cpp:36)  [0x2000013B]
36	        int a = list[i]->area();
i = 0    (int, BP-2)
#0  Rect__area__void (shapes.cpp:24)
24	        return result;
this(0x003FFFD6)/x: 0x003fffe9
0x003FFFE9/d: 3
0x003FFFEA/d: 10
0x003FFFEB/d: 20
0x003FFFEC/d: 3
0x003FFFED/d: 4
[0x003FFFD6(0x003FFFE9)]/x: 0x00000003
[finish] running until Rect__area__void (shapes.cpp:24) returns
[finish] shapes.cpp:36 in total__Shape_ptr_ptr_int:         int a = list[i]->area();
```

Ce que vous apprend chaque partie :

- Le point d'arrêt est sur une **ligne C++** et trouvé par le nom du fichier, grâce aux cartes de débogage ; `bt` nomme les fonctions par leur nom C (`Rect__area__void`, `total__Shape_ptr_ptr_int` : classe, méthode et types des paramètres) et les lignes par votre `.cpp`. Les deux cadres `??` sont le code de démarrage et le BIOS. La chaîne d'appels `main → total → Rect::area` est celle de la source, et le cadre à la ligne 36 est l'appel virtuel : `list[i]->area()`.
- `locals` liste d'abord les variables de **portée fichier** (`grandTotal` et les trois instances de vtable, les tables générées `<Class>_vtable_instance`, chacune contenant l'adresse de la fonction que cette classe utilise pour `area` : `Square` n'a pas d'`area` à elle, sa table pointe donc vers `Rect__area__void`), puis les variables du cadre avec leurs noms C++ : `this`, `result`, et le `__v32_ret_tmp0` du transpileur. `up` passe à l'appelant et `locals i` lit l'une de ses variables locales.
- `print this` affiche l'**emplacement de la variable locale** (son adresse sur la pile, `0x003FFFD6`) et le pointeur qu'elle contient (`0x003fffe9`). Pour voir l'objet, examinez la valeur du pointeur comme une adresse : `x/d 0x003FFFE9 5` montre cinq mots, et ils suivent exactement la disposition qu'annonçait le C généré : **`3`** (le pointeur de vtable : l'adresse de `Rect_vtable_instance`, `@0x00000003` dans la liste de `locals`), puis `x = 10`, `y = 20`, `w = 3`, `h = 4`. `print/x [[this]]` lit à travers le pointeur en une seule étape et montre le même `0x3`. Le pointeur de vtable dans le premier mot est la première chose à vérifier quand un appel virtuel tourne mal.
- `finish` exécute jusqu'au retour et s'arrête au point d'appel, de retour à la ligne 36.

> [!NOTE]
> `print` accepte des registres, des adresses, des étiquettes et des variables, pas des expressions C++ : `print this->w` est une erreur de syntaxe, et un membre de structure se lit comme un décalage en mots depuis le pointeur (`print/d [[this]+4]` n'est pas accepté non plus ; utilisez `x` avec l'adresse de l'objet et un nombre de mots). L'adresse de l'objet est `0x003FFFE9` dans cette exécution et elle est déterministe ici, car le programme démarre toujours de la même façon, mais elle ne sera pas la même dans votre programme : affichez d'abord le pointeur.

Un point d'arrêt sur une **fonction** s'arrête à sa première instruction, avant que le cadre n'existe. À cet endroit, `locals` et `print this` ne trouvent pas encore les variables (`unknown symbol 'this'`), et `bt` montre la ligne de l'accolade ouvrante ; avancez une fois avec `next`, ou mettez le point d'arrêt sur un `FILE:LINE` à l'intérieur du corps, comme plus haut. [`sessions/by-function.cmd`](examples/ch17-debugging/sessions/by-function.cmd) s'arrête sur le nom C, avance ligne source par ligne source, lit une variable locale, laisse arriver le second appel (le `Square`) et pose un **point de surveillance** sur une globale :

```sh
$ cat sessions/by-function.cmd
# break on a method by its C name, step by source line, watch a global change
break Rect__area__void
continue
next
next
print/d result
continue
bt
unbreak 0
watch grandTotal != 0
continue
print/d grandTotal
quit
$ v32sim -B $BIOS --fast -q -L src --source bin/shapes.v32 < sessions/by-function.cmd
[breakpoint] triggered on 0x200000DF (shapes.cpp:22 in Rect__area__void)
[next] shapes.cpp:23 in Rect__area__void:         int result = w * h;
[next] shapes.cpp:24 in Rect__area__void:         return result;
result(0x003FFFD3)/d: 12
[breakpoint] triggered on 0x200000DF (shapes.cpp:22 in Rect__area__void)
#0  Rect__area__void (shapes.cpp:22)
#1  total__Shape_ptr_ptr_int (shapes.cpp:36)  [0x2000013B]
#2  main (shapes.cpp:50)  [0x20000191]
#3  ?? [0x20000004]
#4  ?? [0x10000008]
Watchpoint set: [grandTotal] != 0x00000000
[wpoint] triggered: [grandTotal] != 0x00000000 (current: 0x00000025 vs 0x00000000)
grandTotal(0x00000001)/d: 37
```

`next` a sauté `int result = w * h;` et `print/d result` a affiché 12 (3 * 4). Le second `continue` s'est arrêté à l'appel suivant, le `Square` (même fonction : `Square` hérite de `Rect::area`), le point de surveillance (`unbreak 0` a d'abord supprimé le point d'arrêt, sinon le `continue` suivant se serait de nouveau arrêté) a attendu que `grandTotal` change, et c'est ce qui s'est passé : `0x25` vaut 37 = 12 + 25. Les points de surveillance sur des globales sont le moyen le plus rapide de découvrir *qui* a modifié une valeur : l'arrêt montre le code qui allait s'exécuter, et `bt` dit quelle fonction.

> [!WARNING]
> Un point de surveillance sur quelque chose qui ne change jamais laisse le programme tourner indéfiniment (une cartouche est une boucle sans fin). Ajoutez `--max-frames=N` à la ligne de commande, ou lancez la session sous `timeout`.

### Le compilateur d'origine : des lignes C

Avec le compilateur d'origine (compilé à la main comme plus haut), le même programme peut être débogué sur le **C généré**. [`sessions/stock-break.cmd`](examples/ch17-debugging/sessions/stock-break.cmd) :

```sh
$ v32sim -B $BIOS --fast -q -L src --source bin/shapes.v32 < sessions/stock-break.cmd
[breakpoint] triggered on 0x20000113 (shapes.c:96 in Rect__area__void)
#0  Rect__area__void (shapes.c:96)
#1  total__Shape_ptr_ptr_int (shapes.c:120)  [0x2000017A]
#2  main (shapes.c:138)  [0x200001D5]
#3  ?? [0x20000004]
#4  ?? [0x10000008]
[ERROR] no local variable information is loaded (NAME.vbin.vars: v32cc -g or v32lua -g, then v32as -g)
[next] shapes.c:98 in Rect__area__void:     int result = (this->w * this->h);
[next] shapes.c:100 in Rect__area__void:         int __v32_ret_tmp0 = result;
[finish] running until Rect__area__void (shapes.c:100) returns
[finish] shapes.c:120 in total__Shape_ptr_ptr_int:         (sum += a);
```

Les fonctions, les piles d'appels et l'exécution pas à pas fonctionnent ; les lignes sont celles du `obj/shapes.c` généré, et il n'y a pas de variables locales. La ligne 96 est `shapes.cpp:22` dans la carte `.c.debug` ci-dessus (`obj/shapes.c,96,shapes.cpp,22,Rect__area__void`), et la ligne 98 est `shapes.cpp:23`. `list` montre le C, qui est le code qui s'exécute réellement. Pour un bogue difficile, recompilez avec v32cc ; cela tient en une commande.

### Où passe le temps

Le profileur de v32sim additionne les instructions exécutées par fonction, à l'aide des mêmes étiquettes de débogage, si bien que les fonctions C++ apparaissent sous leur nom C. Voici le profil du banc d'essai des chaînes et conteneurs du [chapitre 16](16-containers-strings-and-generics.fr.md#ce-que-cela-coûte), compilé avec `-g --compiler=v32cc` :

```sh
$ v32sim -B $BIOS --fast -q -r -x --max-frames=300 --profile-by=function --profile-top=8 bin/bench.v32 </dev/null
# 1263031 instructions executed; hottest functions:
      280791  22.2%     45 addresses  string__append__char_ptr  (from 0x20000291)
      262500  20.8%     39 addresses  print_at  (from 0x2000006E)
      143728  11.4%     46 addresses  string__append__string_ref  (from 0x200002DD)
      110000   8.7%     10 addresses  draw_region_at  (from 0x20000061)
      101915   8.1%     61 addresses  std__to_string__int  (from 0x20000519)
       93808   7.4%     26 addresses  string__push_back__char  (from 0x20000265)
       77000   6.1%      7 addresses  select_region  (from 0x2000004F)
       46345   3.7%    339 addresses  main  (from 0x200005B4)
```

L'essentiel de l'exécution est le code d'affichage propre au banc d'essai, qui construit dix chaînes d'étiquettes à chaque trame : `string__append__*` et `std__to_string__int` prennent la moitié des instructions, `print_at` un autre cinquième, et le travail mesuré (`main`) 3,7 %. Pour des chiffres au niveau de la trame (`--frame-stats=FILE` écrit les cycles, le % de CPU et les pixels GPU par trame, et affiche la moyenne, le p95 et le maximum à la fin de l'exécution), voir les chapitres [9](09-game-loop-and-scenes.fr.md#le-budget-de-cycles) et [18](18-advanced-features.fr.md#performances).

## Erreurs CPU

Une erreur CPU n'est pas une exception que l'on peut attraper : le CPU range l'erreur dans des registres et saute au vecteur d'erreur du BIOS, qui dessine un écran et s'arrête. v32sim lancé avec `-x` s'arrête sur l'erreur et se termine avec le code 3 au lieu d'entrer dans le BIOS. La table des erreurs se trouve dans la [référence](../asmref.fr.md#codes-derreur-du-cpu) ; le chapitre 15 de la série sur l'assembleur les passe en revue. Celles qu'un programme C++ déclenche sont :

| Code | Nom | Cause typique en C++ |
|---|---|---|
| 0 | InvalidMemoryRead | déréférencer un pointeur nul (`NULL` vaut -1 avec le compilateur d'origine) ou un pointeur libéré ou invalide ; un appel virtuel à travers l'un d'eux |
| 1 | InvalidMemoryWrite | une écriture à travers un pointeur renvoyé par une allocation qui a échoué ; écrire dans une table `const` en ROM |
| 4 | StackOverflow | une récursion sans fin (un empilement en dessous du bas de la RAM) |
| 6 | DivisionError | division entière ou `%` par zéro, division flottante par zéro (une erreur, pas l'infini) |

[`bugs/nullcall.cpp`](examples/ch17-debugging/bugs/nullcall.cpp) appelle une fonction virtuelle à travers un pointeur nul :

```cpp
// nullcall.cpp : un appel virtuel à travers un pointeur nul (chapitre 17)
#include "video.h"
#include "time.h"
class Shape {
public:
    int x;
    virtual int area() { return 0; }
};
void main() {
    Shape *p = 0;
    int a = p->area();                  // lit la vtable à travers un pointeur nul
    while (true) {
        clear_screen(color_black);
        print_at(10, 10, a == 0 ? "zero" : "other");
        end_frame();
    }
}
```

```sh
$ v32sim -B $BIOS --fast -q -r -x --max-frames=300 bin/nullcall.v32 </dev/null; echo "exit status $?"
[v32sim] system error 0 at IP=0x200000D2
exit status 3
```

L'erreur 0 est une lecture à une adresse invalide. Dans une session, v32sim s'arrête au début du gestionnaire du BIOS avec le rapport du CPU dans `R0` à `R3` (code d'erreur, adresse qui suit l'instruction fautive, le mot d'instruction, son immédiat), laisse le gestionnaire dessiner, et prend une capture d'écran ([`error-screen.cmd`](examples/ch17-debugging/bugs/error-screen.cmd)) :

```sh
$ v32sim -B $BIOS --fast -q bin/nullcall.v32 < error-screen.cmd
R0: 0x00000000
R1: 0x200000D3
R3: 0xFFFFFFFF
[breakpoint] triggered on 0x10000002
[screenshot] wrote obj/error-screen.png
```

![l'écran d'erreur du BIOS : INVALID MEMORY READ, pointeur d'instruction 0x200000D3, valeur immédiate 0xFFFFFFFF](images/ch17-null-read.png)

La **valeur immédiate 0xFFFFFFFF** est l'adresse que le programme a tenté de lire : `-1`, le `NULL` du SDK. Où dans la source ? Posez un point d'arrêt sur l'instruction fautive (l'`IP` de la ligne `system error`) et demandez ([`where.cmd`](examples/ch17-debugging/bugs/where.cmd), cartouche compilée avec la chaîne de débogage d'origine) :

```sh
$ v32sim -B $BIOS --fast -q -L src --source bin/nullcall.v32 < where.cmd
[breakpoint] triggered on 0x200000D2 (nullcall.c:38 in main)
#0  main (nullcall.c:38)
#1  ?? [0x20000004]
#2  ?? [0x10000008]
```

et `obj/nullcall.c.debug` contient `obj/nullcall.c,38,nullcall.cpp,11` : `nullcall.cpp:11`, la ligne de `p->area()`. Avec la chaîne v32cc, la réponse est directement la ligne du `.cpp`.

> [!IMPORTANT]
> **Qu'un déréférencement nul provoque une erreur ou non dépend du compilateur C.** Le `NULL` du compilateur d'origine vaut -1, une adresse qui n'est pas de la mémoire, si bien que la lecture ci-dessus est une erreur CPU. v32cc, utilisé comme l'appelle v32c++ (`--target-compat=v32cxx`), fait valoir `NULL` **0**, qui est un mot de RAM valide : le même programme compilé avec `--compiler=v32cc` lit des mots du bas de la RAM comme s'ils étaient une vtable, saute à ce qu'il y trouve, et dans ce programme finit sur un `HLT` à l'adresse 0 sans le moindre écran d'erreur. (`v32cc --help` : `--target-compat=<v32cxx|stock>`, « NULL == 0 » contre « v32cc's own defaults ».) Testez vous-même la nullité là où cela compte, et ne prenez pas l'absence de plantage pour une preuve.

## Pièges courants

Un tableau d'abord, les détails ensuite. Chacun a un programme dans [`bugs/`](examples/ch17-debugging/bugs/) qui permet de le montrer.

| Symptôme | Cause probable | Comment le trouver |
|---|---|---|
| Écran vide ou noir, sans erreur | le programme n'atteint jamais `end_frame()`, ou `clear_screen` s'exécute après le dessin | `break` dans la boucle principale ; `run 10` et `screenshot` |
| `system error 0` ou `1`, immédiat `0xFFFFFFFF` | un pointeur nul, ou une allocation qui a échoué (`new` renvoie -1) | l'immédiat de l'écran d'erreur ; `where.cmd` |
| Une écriture n'a aucun effet | une référence ou un pointeur dans un `std::vector` qui a grandi (le tampon a bougé) | `dangling.cpp` |
| Le texte est coupé à 63 caractères | `std::string` tronque sans rien dire | chapitre [16](16-containers-strings-and-generics.fr.md#stdstring) |
| `OUT OF MEMORY` ou le programme s'arrête tôt | tas épuisé | `oom.cpp` ; `--alloc` et `--heap-words`, chapitre [8](08-memory.fr.md#allocateurs) |
| La fréquence tombe sous 60 trames par seconde | les 250 000 cycles de la trame sont dépassés | `--frame-stats` ; `--yield-points` ([18](18-advanced-features.fr.md#performances)) |
| Comportement virtuel étrange | le mot de vtable est faux (objet écrasé, pointeur converti vers la mauvaise classe) | `x` sur l'adresse de l'objet : le premier mot |
| dix avertissements, puis le silence | la limite des arguments inutilisés | `--silence-unused-args` |
| `syntax error ... INT_KW`, `<` | un template ou une classe d'en-tête manquante | [chapitre 16](16-containers-strings-and-generics.fr.md#des-génériques-sans-templates) |

### Une référence qui est morte

`std::vector` grandit en allouant un nouveau tampon, en copiant et en libérant l'ancien. [`dangling.cpp`](examples/ch17-debugging/bugs/dangling.cpp) prend une référence dans le vector, le fait grandir, puis écrit à travers la référence :

```cpp
// dangling.cpp : une référence dans un std::vector qui grandit ensuite (chapitre 17)
#include "video.h"
#include "time.h"
#include <vector>
#include <string>
struct Enemy { int hp; Enemy(int hp) : hp(hp) {} };
std::vector<Enemy> v;
void main() {
    v.push_back(Enemy(3));
    Enemy &e = v[0];            // une référence dans le tampon
    for (int i = 0; i < 4; i++) v.push_back(Enemy(i));   // grandit : le tampon bouge
    e.hp = 99;                  // écrit dans l'ANCIEN tampon, libéré
    std::string s = "v[0].hp = " + std::to_string(v[0].hp);
    while (true) { clear_screen(color_black); print_at(10, 10, s.c_str()); end_frame(); }
}
```

L'écran affiche `v[0].hp = 3` : l'écriture de 99 est partie dans l'ancien tampon, libéré. Rien ne plante, et c'est ce qui en fait un mauvais bogue : la valeur est simplement fausse. Un point de surveillance sur l'adresse de l'élément ne se serait jamais déclenché. Prenez un indice (`v[0]`) quand vous avez de nouveau besoin de l'élément, ou faites un `reserve` avant de prendre la référence.

### Plus de mémoire

[`oom.cpp`](examples/ch17-debugging/bugs/oom.cpp) alloue des objets de 1000 mots jusqu'à épuisement du tas. Avec l'allocateur par défaut, `new` n'a aucun moyen de dire non : il renvoie la valeur d'échec du SDK (-1) et le constructeur écrit à travers elle :

```sh
$ v32sim -B $BIOS --fast -q -r -x --max-frames=500 bin/oom.v32 </dev/null; echo "exit status $?"
[v32sim] system error 1 at IP=0x20001303
exit status 3
```

L'erreur 1 est une *écriture* mémoire invalide, avec `0xFFFFFFFF` comme adresse sur l'écran d'erreur. Avec `--alloc=arena --heap-words=4096`, l'environnement d'exécution vérifie, affiche `OUT OF MEMORY (arena full)` à l'écran et s'arrête (`--alloc=gc` affiche `OUT OF MEMORY (gc heap full)` après un passage du ramasse-miettes) :

```sh
$ v32sim -B $BIOS --fast -q -r -x --warn-halt --max-frames=500 bin/oom.v32 </dev/null
[HLT] the program executed HLT at 0x20000384 after 251 frames: the emulator stops here
```

Du point de vue du programme, c'est le même bogue : il a manqué de tas. Trouvez l'allocation qui n'est pas nécessaire (une fuite par trame : un `new` sans `delete` dans `update()`) avec les techniques du [chapitre 8](08-memory.fr.md#new-et-delete), ou donnez à l'allocateur ce dont la conception a besoin.

### Un appel virtuel dans un constructeur

[`ctor.cpp`](examples/ch17-debugging/bugs/ctor.cpp) n'est **pas un bogue** ; il est inclus parce que c'est la première chose que l'on soupçonne : un constructeur de `Base` appelle la fonction virtuelle `who()`, que `Derived` redéfinit. Il affiche `seen in ctor 1, now 2`, comme le fait le C++ : pendant le constructeur de base, l'objet est encore un `Base` (la vtable dérivée est enregistrée après l'exécution du constructeur de base, comme le montre le C généré plus haut).

### Des trames trop longues

Une trame dispose de 250 000 cycles CPU. Une boucle qui en consomme davantage met la trame en retard, et le jeu tourne à moitié de sa vitesse ou pire, sans aucune erreur. `--frame-stats=FILE` fait écrire à v32sim une ligne CSV par trame et afficher un résumé à la fin de l'exécution : regardez `frames at 100%`. Le programme de long calcul du [chapitre 18](18-advanced-features.fr.md#performances) donne, pour la compilation simple :

```text
[frame-stats] cpu: mean 5.56%  p95 1.03%  max 100.00%  frames at 100%: 20
```

Vingt trames d'affilée à la limite : pendant un tiers de seconde, l'écran ne s'est pas mis à jour. Le remède, ici, est de découper le travail (`--yield-points`), ou d'en faire une tranche par trame dans votre propre machine à états.

## Une liste de vérification

Quand quelque chose ne va pas, dans cet ordre :

1. **Quel outil a parlé ?** v32c++ (`file:line:` de votre source), le compilateur C (`obj/x.c:NN` : utilisez la carte `.c.debug` ou recompilez avec `--compiler=v32cc --line-markers`), l'assembleur (`asm` en ligne), packrom (une ressource).
2. Compilez avec `-g --compiler=v32cc --assembler=v32as`, **exécutez jusqu'au problème** avec un point d'arrêt sur la fonction ou la ligne, et regardez `bt` et `locals`.
3. Pour un objet incorrect, `x/d ADDRESS N` sur le pointeur : le premier mot est le pointeur de vtable, puis viennent les champs de la classe de base, puis ceux de la classe dérivée.
4. Pour une valeur qui change toute seule, un `watch` sur la globale ou l'adresse.
5. Pour un plantage, l'**écran d'erreur** : le code (0 lecture, 1 écriture, 4 pile, 6 division), le pointeur d'instruction et la valeur immédiate (`0xFFFFFFFF` signifie `NULL`).
6. Lisez le C généré (`-vv`) pour tout ce qui se comporte autrement que ce que vous avez écrit : le C est le programme qui s'exécute.
7. Lancez `--frame-stats` avant d'accuser le langage d'un jeu lent.

---

← [16. Conteneurs, chaînes et génériques](16-containers-strings-and-generics.fr.md) · [Index](README.fr.md) · [18. Fonctionnalités avancées](18-advanced-features.fr.md) →
