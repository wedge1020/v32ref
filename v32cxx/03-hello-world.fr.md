[English](03-hello-world.md) | [Español](03-hello-world.es.md) | **Français**

# 3. Hello, world

Dans ce chapitre, vous construisez une cartouche qui écrit « HELLO, WORLD » sur un écran bleu, de trois façons : sous forme de programme en **C simple** (v32cxx accepte le C tel quel), puis sous forme de **classe C++**, puis sous forme d'une paire de programmes qui déplacent le texte avec la croix directionnelle. Vous suivez la première cartouche à travers toute la chaîne d'outils **à la main** (transpiler, compiler, assembler, examiner la définition de la cartouche, empaqueter), puis vous laissez le script de compilation généré faire la paperasse, et enfin vous lisez le C que `v32c++` a écrit pour la classe, ce qui est la clé du reste de la série.

Il vous faut les outils du [chapitre 2](02-installing.fr.md), avec la [liste de vérification](02-installing.fr.md#vérifiez-votre-installation) entièrement validée. Les sources terminées se trouvent dans [examples/hello/](examples/hello/) ; les listings ci-dessous sont extraits de ces fichiers. Ils ont été compilés et exécutés avec `v32sim`, et les captures d'écran en proviennent.

## Sommaire

- [Préparer un dossier](#préparer-un-dossier)
- [D'abord un programme C](#dabord-un-programme-c)
  - [Le programme, ligne par ligne](#le-programme-ligne-par-ligne)
  - [Le transpiler](#le-transpiler)
  - [Compiler, assembler, empaqueter](#compiler-assembler-empaqueter)
  - [L'exécuter](#lexécuter)
  - [Laisser v32c++ écrire le script de compilation](#laisser-v32c-écrire-le-script-de-compilation)
- [La même chose avec une classe](#la-même-chose-avec-une-classe)
- [Lire le C généré](#lire-le-c-généré)
- [Le faire bouger](#le-faire-bouger)
- [Et ensuite](#et-ensuite)

## Préparer un dossier

Tout se passe dans un seul dossier qui contient les sources, et tout ce que fabriquent les outils est rangé dans deux dossiers à côté : **`obj/`** pour les fichiers intermédiaires (C généré, assembleur, le `.vbin`, le XML de la cartouche) et **`bin/`** pour la cartouche terminée. Nettoyer revient alors à `rm -rf bin obj`. (Le [chapitre 4](04-the-build-pipeline.fr.md#organisation-des-projets) traite de cette organisation et d'autres.) Travaillez dans une copie de l'arborescence `examples`, dans son dossier `hello` :

```sh
cd examples/hello
```

Le premier programme n'inclut que des en-têtes du SDK, vous pourriez donc aussi le taper dans un dossier vide.

## D'abord un programme C

La plus petite cartouche qui fasse quelque chose de visible. C'est du C, pas du C++, et c'est délibéré : cela montre que `v32c++` accepte du C ordinaire, et cela donne à la version C++ un point de comparaison. Créez `hello.c` (ou ouvrez [examples/hello/hello.c](examples/hello/hello.c)) :

```c
/* hello.c : la plus petite cartouche. Du C simple : v32c++ le lit tel quel. */
#include "video.h"
#include "time.h"

#title "Hello, C"

void main( void )
{
    while( 1 )
    {
        clear_screen( color_blue );
        print_at( 260, 170, "HELLO, WORLD" );
        end_frame();
    }
}
```

### Le programme, ligne par ligne

- `#include "video.h"` et `"time.h"` sont des en-têtes du SDK de Vircon32. `video.h` contient `clear_screen`, `print_at` et les noms des couleurs ; `time.h` contient `end_frame`. Ni vous ni `v32c++` ne les lisez comme du source à traduire : la ligne est transmise au C généré, et c'est le compilateur officiel qui la résout. (`v32c++` les lit aussi pour leurs macros : [chapitre 2](02-installing.fr.md#où-v32cxx-trouve-les-en-têtes-du-sdk).)
- `#title "Hello, C"` est une **directive de cartouche**. Ce n'est pas du C : `v32c++` la retire du code et l'utilise comme titre dans la définition de la cartouche. Le chapitre [4](04-the-build-pipeline.fr.md#les-directives-de-cartouche) couvre les cinq.
- `void main( void )` est le point d'entrée. Le code de démarrage de la console appelle `main` et s'arrête quand elle se termine, donc le `main` d'un jeu est une boucle sans fin.
- `clear_screen( color_blue )` remplit l'écran. Les couleurs sont des mots `0xAABBGGRR`, et `color_blue` est l'un des noms du SDK.
- `print_at( 260, 170, "HELLO, WORLD" )` dessine du texte avec la police intégrée du BIOS à une position en pixels (le coin supérieur gauche de la première lettre). Chaque caractère fait **10 x 20** pixels et la chaîne occupe un mot par caractère, donc 12 lettres font 120 pixels de large : 260 centre le texte, et 170 est le milieu d'un écran de 360 pixels de haut.
- `end_frame()` attend le début de la trame suivante. Sans elle, la boucle redessinerait aussi vite que le CPU le permet et la console prendrait une avance considérable sur ses 60 trames par seconde.

### Le transpiler

```sh
$ v32c++ -o obj/hello.c hello.c
$ ls . obj
.:
Make.bat  Make.sh  hello.c  obj

obj:
hello.c  hello.xml  helloOpt.xml
```

`v32c++` ne dit rien quand il réussit. `-o` nomme le C généré, et `obj/` a été créé pour lui (v32cxx crée les dossiers de sortie manquants). Trois choses sont apparues à côté du source ou dans `obj/` : `obj/hello.c` est le C Vircon32, `obj/hello.xml` la définition de la cartouche (`helloOpt.xml` est la jumelle pour une compilation optimisée, chapitre [4](04-the-build-pipeline.fr.md#la-compilation-optimisée)) et `Make.sh` / `Make.bat` les scripts de compilation. La sortie par défaut d'un fichier C s'écraserait elle-même (`hello.c` vers `hello.c`), c'est pourquoi `-o` est nécessaire ici (sans lui, `v32c++` écrit `hello-transpiled.c`), et pourquoi la sortie va dans `obj/`.

Regardez ce qu'il a écrit. Pour un programme C déjà conforme à Vircon32, c'est presque identique :

```c
#include "video.h"
#include "time.h"
/* Auto-generated Vircon32 C -- do not edit by hand. */



void main(void);

void main(void)
{
    while (1)
    {
        clear_screen(color_blue);
        print_at(260, 170, "HELLO, WORLD");
        end_frame();
    }
}
```

Seuls le commentaire `/* Auto-generated ... */`, la déclaration anticipée de `main` et `void main(void)` (le C de Vircon32 exige exactement cette écriture, quelle que soit la façon dont vous avez écrit `main`) sont nouveaux. La ligne `#title` a disparu, et c'est la définition de la cartouche qui la contient :

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Hello, C" version="1.0" />
<binary path="hello.vbin" />
<textures />
<sounds />
</rom-definition>
```

C'est le fichier que lit `packrom`. Vous pourriez l'écrire à la main (il n'y a rien de plus : un titre, une version, le programme, une liste de textures et une liste de sons, avec des chemins relatifs au XML), mais `v32c++` l'écrit à partir de vos directives, de sorte que les numéros des textures dans le programme et dans le XML ne peuvent pas diverger.

### Compiler, assembler, empaqueter

Le reste de la chaîne, ce sont les outils officiels, lancés comme le ferait le script de compilation :

```sh
$ compile obj/hello.c -o obj/hello.asm
$ assemble obj/hello.asm -o obj/hello.vbin
$ mkdir -p bin
$ packrom obj/hello.xml -o bin/hello.v32
$ ls -l obj bin
bin:
total 4
-rw-r--r-- 1 root root 1052 Nov 28 23:59 hello.v32

obj:
total 20
-rw-r--r-- 1 root root 3423 Nov 28 23:59 hello.asm
-rw-r--r-- 1 root root  261 Nov 28 23:59 hello.c
-rw-r--r-- 1 root root  924 Nov 28 23:59 hello.vbin
-rw-r--r-- 1 root root  218 Nov 28 23:59 hello.xml
-rw-r--r-- 1 root root  233 Nov 28 23:59 helloOpt.xml
```

- **`compile`** transforme le C Vircon32 en texte d'assembleur. Le `hello.asm` qu'il a écrit commence par le démarrage en trois instructions (`call __global_scope_initialization`, `call __function_main`, `hlt`) puis contient *toutes les fonctions des en-têtes du SDK* que vous avez inclus, parce que `compile` garde les fonctions que rien n'appelle, suivies de votre `main`.
- **`assemble`** transforme l'assembleur en `hello.vbin`, le code machine sous forme de mots de 32 bits (924 octets : 231 mots).
- **`packrom`** lit le XML, trouve `hello.vbin` à côté, et écrit la cartouche, `bin/hello.v32`. Il ne crée pas `bin/`, d'où le `mkdir -p`. (Le `Make.sh` généré le fait pour vous.)

Voici ce que `compile` a fait de la boucle `while` (le `main` de `obj/hello.asm`, abrégé) :

```text
__function_main:
  push BP
  mov BP, SP
  isub SP, 3
__while_571_start:
  ...
  mov R1, -65536          ; color_blue, 0xFFFF0000
  mov [SP], R1            ; premier argument, sur la pile
  call __function_clear_screen
  mov R1, 260
  mov [SP], R1
  mov R1, 170
  mov [SP+1], R1
  mov R1, __literal_string_579
  mov [SP+2], R1
  call __function_print_at
  call __function_end_frame
  jmp __while_571_start
```

Les arguments passent par la pile et aucun registre n'est conservé d'un appel à l'autre : c'est la *convention d'appel* du compilateur d'origine ([asmref](../asmref.fr.md#convention-dappel)). Chaque appel en C++ repose là-dessus, et c'est pourquoi le chapitre [7](07-inheritance-and-virtual.fr.md#ce-que-coûte-un-appel-virtuel) peut compter ce que coûte une abstraction.

### L'exécuter

**Dans l'émulateur officiel.** Lancez-le (le programme s'appelle `Vircon32`), puis utilisez *Cartridge, Load cartridge...* pour ouvrir `bin/hello.v32` et *Console, Power ON* ; ou passez le fichier en ligne de commande et il s'allume tout seul :

```sh
Vircon32 bin/hello.v32
```

La console démarre en passant par le logo du BIOS, puis votre cartouche se lance.

**Dans v32sim, sans affichage.** Si vous avez installé `v32sim`, exécutez la cartouche sans fenêtre et faites-lui enregistrer une capture d'écran :

```sh
BIOS=/usr/local/Vircon32/Emulator/Bios/StandardBios.v32      # ou là où se trouve le vôtre
v32sim -B $BIOS --fast -q -r -x --max-frames=700 --screenshot-at=30 --screenshot-file=shot-%d.png bin/hello.v32 </dev/null
```

```text
[screenshot] frame 30: wrote shot-30.png
```

`-B` désigne le fichier du BIOS ; `--fast` exécute aussi vite que possible au lieu du temps réel ; `-q` signifie « silencieux, pour les scripts » ; `-r` lance l'exécution au lieu d'attendre des commandes de débogage ; `-x` fait indiquer par le code de sortie comment le programme s'est terminé (2 signifie « arrêté à la limite de trames », ce que demande `--max-frames`) ; `--screenshot-at=30` prend une image après la 30e trame de la cartouche ; `</dev/null` ne lui donne aucune entrée. **La trame 0 est la première trame de la cartouche**, après le logo du BIOS, qui prend environ 250 trames et que `--max-frames` compte aussi. L'image est un simple PNG de 640 x 360 :

![HELLO, WORLD en blanc sur un écran bleu](images/hello-world.png)

### Laisser v32c++ écrire le script de compilation

Vous avez déjà vu que `v32c++` a écrit `Make.sh`. Lancez-le :

```sh
$ ./Make.sh
```

```text
Transpile to Vircon32 C
--------------------------

Compile the C code
--------------------------

Assemble the ASM code
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
```

(Si le shell répond « permission denied », utilisez une fois `bash Make.sh`.) Le script transpile de nouveau, compile, assemble, empaquette `bin/hello.v32` et, parce que `v32opt` est installé ici, compile aussi `bin/helloOpt.v32`, la jumelle optimisée (676 octets contre 1052 : elle supprime les fonctions du SDK que rien n'appelle). Si une étape échoue, le script s'arrête là et affiche `BUILD FAILED` avec le message de l'outil fautif juste au-dessus. Le chapitre [4](04-the-build-pipeline.fr.md#scripts-de-compilation-générés) le lit ligne par ligne.

À partir d'ici, chaque programme se compile avec exactement cette recette :

```sh
v32c++ -o obj/NAME.c SOURCE && ./Make.sh
```

et s'exécute avec `bin/NAME.v32`. Comme `Make.sh` est régénéré à chaque exécution de `v32c++`, *un programme par dossier* évite les surprises : les exemples de `hello/` partagent un dossier, donc le script compile toujours celui que vous avez transpilé en dernier. `rm -rf bin obj Make.sh Make.bat` ramène le dossier à ses seuls sources.

## La même chose avec une classe

Voici maintenant le même programme en C++. Une bannière est « une ligne de texte qui sait où elle va », c'est-à-dire une classe. Ouvrez [examples/hello/hello_class.cpp](examples/hello/hello_class.cpp) :

```cpp
// hello_class.cpp : la même cartouche que hello.c, écrite sous forme de classe C++.
#include "video.h"
#include "time.h"

#title "Hello, C++"

// Une ligne de texte qui sait où elle va à l'écran.
class Banner {
public:
    Banner( int x, int y, int* text ) : x( x ), y( y ), text( text ) {}

    void draw() {
        print_at( x, y, text );
    }

private:
    int  x;
    int  y;
    int* text;
};

Banner banner( 260, 170, "HELLO, WORLD" );

void main() {
    while( true ) {
        clear_screen( color_blue );
        banner.draw();
        end_frame();
    }
}
```

Ce qui a changé :

- Une **classe** `Banner` contient trois membres (sa position et son texte) et une méthode, `draw`. Les membres sont `private` : seules les méthodes de la classe elle-même y touchent.
- Le **constructeur** `Banner( int x, int y, int* text ) : x( x ), y( y ), text( text ) {}` a une *liste d'initialisation des membres* qui affecte chaque membre à partir du paramètre de même nom. C'est le style utilisé tout au long de cette série : les membres n'ont ni préfixe ni suffixe, et un paramètre qui masque un membre ne pose pas de problème dans une liste d'initialisation ; ailleurs, `this->x` précise celui que vous voulez dire.
- L'objet `banner` est une **variable globale** avec des arguments de constructeur. `main` ne connaît plus la position ni le texte, seulement `banner.draw()`.
- `void main()` et `while( true )` sont des écritures C++ ; `v32c++` écrit quand même `void main(void)`.

Compilez-le et lancez-le comme avant :

```sh
v32c++ -o obj/hello_class.c hello_class.cpp && ./Make.sh
v32sim -B $BIOS --fast -q -r -x --max-frames=700 --screenshot-at=30 --screenshot-file=shot-%d.png bin/hello_class.v32 </dev/null
```

La capture d'écran est la même que celle ci-dessus. Du point de vue du comportement, une classe ne change rien ici ; l'intérêt est ce qu'elle vous permet de faire grandir (une `Banner` avec de nombreuses propriétés, une classe de base pour tout ce qui se dessine). La section suivante montre ce qu'elle a coûté.

## Lire le C généré

`-vv` fait expliquer par `v32c++` le C qu'il écrit, avec des commentaires là où la traduction est la moins évidente (cela ne change jamais le code). Voici `obj/hello_class.c` produit par `v32c++ -vv -o obj/hello_class.c hello_class.cpp`, dans l'ordre du fichier :

```c
#include "video.h"
#include "time.h"
/* Auto-generated Vircon32 C -- do not edit by hand. */

struct Banner;


struct Banner {
    int x;
    int y;
    int * text;
};

Banner banner;

void Banner__Banner__int_int_int_ptr(Banner * this, int x, int y, int * text);
void Banner__draw__void(Banner * this);
void main(void);
...
/* C has no implicit object parameter -- this-injection gives every method an explicit 'this' as its first parameter, standing in for what C++'s own 'this' would otherwise mean */
void Banner__Banner__int_int_int_ptr(Banner * this, int x, int y, int * text)
{
    (this->x = x);
    (this->y = y);
    (this->text = text);
}


/* C has no implicit object parameter -- this-injection gives every method an explicit 'this' as its first parameter, standing in for what C++'s own 'this' would otherwise mean */
void Banner__draw__void(Banner * this)
{
    print_at(this->x, this->y, this->text);
}


void main(void)
{
    Banner__Banner__int_int_int_ptr((&banner), 260, 170, "HELLO, WORLD");
    while (true)
    {
        clear_screen(color_blue);
        Banner__draw__void((&banner));
        end_frame();
    }
}
```

Lisez-le comme une liste de mouvements :

1. **La classe est une `struct`** de trois mots, dans l'ordre de déclaration. La structure est d'abord déclarée par anticipation (`struct Banner;`) pour que les structures puissent pointer les unes vers les autres. Le C de Vircon32 ne veut pas du mot-clé `struct` quand vous *utilisez* le type, et `v32c++` le retire : `Banner banner;`.
2. **Chaque méthode est une fonction** nommée `Class__method__parameter-types` : `Banner__draw__void` (une méthode sans paramètre : `void`). Les types des paramètres font partie du nom pour que les surcharges reçoivent des noms différents ; un pointeur s'écrit `ptr`. Le constructeur est `Banner__Banner__int_int_int_ptr` et ne renvoie rien.
3. **`this` est un premier paramètre explicite**, ce que `this` a toujours été. `x` dans `draw` est `this->x` en C.
4. **L'appel du constructeur de la variable globale se trouve dans `main`.** Le C n'a pas de code qui s'exécute avant `main`, donc chaque objet de portée fichier est construit au début de `main`, dans l'ordre du source, et détruit (son destructeur appelé, du dernier construit au premier) quand `main` se termine. Cela a des conséquences : l'objet n'existe pas pendant l'initialisation des autres variables globales, et un programme qui ne définit pas `main` n'en construit aucun. Le chapitre [6](06-classes-and-objects.fr.md#constructeurs-et-destructeurs) y revient.
5. **Les appels passent `&banner`.** `banner.draw()` est `Banner__draw__void((&banner))` : l'adresse de l'objet, puis les arguments. Rien n'est recherché à l'exécution.

> [!NOTE]
> Les noms qui commencent par `__v32_` dans le C généré appartiennent au transpileur (temporaires, destructeur des variables globales) ; votre programme ne doit pas utiliser ce préfixe. Le chapitre [17](17-debugging.fr.md#déboguer-avec-v32sim) liste les noms qu'affiche un débogueur.

**Ce que contient encore le fichier.** Rien : v32c++ n'écrit que ce que le programme utilise. `new`, `new[]` et `delete` sont abaissés en petites fonctions auxiliaires (`v32_new_...`, `v32_delete`, chapitre [8](08-memory.fr.md#new-et-delete)), et `#include "misc.h"` (pour `malloc`) les accompagne, mais un programme qui n'alloue jamais n'a ni l'un ni l'autre. (La version 20261128 écrivait les fonctions auxiliaires pour chaque classe, et comme `compile` garde les fonctions que rien n'appelle, `hello_class` atteignait 3936 octets.) Le programme C++, c'est le programme C plus ce que v32cxx a écrit pour la classe :

| | cartouche brute | jumelle optimisée |
|---|---|---|
| `hello.c` (C) | 1052 octets | 676 octets |
| `hello_class.cpp` (C++) | 1288 octets | 908 octets |

Les 236 octets d'écart entre les deux cartouches brutes correspondent aux deux fonctions de la classe et à la gestion de la structure ; `v32opt` supprime en outre les fonctions du SDK que rien n'appelle. Cela rappelle que le programme C++, c'est le programme C plus ce que v32cxx a écrit pour vous, et que vous pouvez tout examiner.

## Le faire bouger

Un jeu a besoin d'un état qui change. Deux programmes, dans deux langages, font la même chose : la bannière suit la croix directionnelle de la manette 0 et reste à l'écran. D'abord la version C, [examples/hello/move_struct.c](examples/hello/move_struct.c), écrite comme l'écrirait un programmeur C :

```c
/* move_struct.c : une bannière qui suit la croix directionnelle, en C simple. Syntaxe C standard :
   v32c++ réécrit ce que le dialecte C propre à Vircon32 ne peut pas accepter (l'opérateur
   ternaire, le déclarateur de tableau, le mot-clé struct). */
#include "video.h"
#include "input.h"
#include "time.h"

#title   "Hello, mover (C)"
#version 1.0

#define SPEED 4
#define MAX_X 520       /* 640 pixels - 12 lettres * 10 pixels */
#define MAX_Y 340       /* 360 pixels - une ligne de 20 pixels */

struct banner {
    int x;
    int y;
    char *text;
};

static int clamp( int v, int lo, int hi )
{
    return v < lo ? lo : v > hi ? hi : v;
}

static void banner_update( struct banner *b )
{
    int dx;
    int dy;
    select_gamepad( 0 );
    gamepad_direction( &dx, &dy );
    b->x = clamp( b->x + dx * SPEED, 0, MAX_X );
    b->y = clamp( b->y + dy * SPEED, 0, MAX_Y );
}

struct banner banner = { 260, 170, "HELLO, WORLD" };
int trail[4];

void main( void )
{
    int i;
    for( i = 0; i < 4; i++ )
        trail[i] = 0;

    while( 1 )
    {
        banner_update( &banner );
        clear_screen( color_blue );
        print_at( banner.x, banner.y, banner.text );
        end_frame();
    }
}
```

Il utilise des choses que le C de Vircon32 n'a pas, et `v32c++` les réécrit. Regardez la sortie (`v32c++ -o obj/move_struct.c move_struct.c`) :

```c
struct banner_tag;


struct banner_tag {
    int x;
    int y;
    char * text;
};

int clamp(int v, int lo, int hi);
void banner_update(banner_tag * b);
void main(void);
banner_tag banner = {260, 170, "HELLO, WORLD"};
int [4] trail;
...
int clamp(int v, int lo, int hi);
void banner_update(banner_tag * b);
void main(void);
banner_tag banner = {260, 170, "HELLO, WORLD"};
int [4] trail;


int clamp(int v, int lo, int hi)
{
    {
        int __v32_ret_tmp0;
        if ((v < lo))
        {
            (__v32_ret_tmp0 = lo);
        }
        else
        {
            if ((v > hi))
            {
                (__v32_ret_tmp0 = hi);
            }
            else
            {
                (__v32_ret_tmp0 = v);
            }
        }
        return __v32_ret_tmp0;
    }
}
```

- `struct banner banner = {...}` est devenu `banner_tag banner = {...}` : pas de mot-clé `struct` en C Vircon32, et comme l'*étiquette* `banner` et la *variable* `banner` partagent un nom (ce qui est légal en C, où les étiquettes ont leur propre espace de noms), l'étiquette a été renommée `banner_tag`.
- `int trail[4];` est devenu `int [4] trail;` : le C de Vircon32 écrit la taille avant le nom.
- Le **ternaire** imbriqué `v < lo ? lo : v > hi ? hi : v` est devenu un `if`/`else` qui affecte un temporaire, parce que le C de Vircon32 n'a pas de `?:`.
- `static` a été supprimé (il n'y a pas d'éditeur de liens, donc les noms de portée fichier forment de toute façon un seul programme) et les `#define` ont été transmis.

Vous écrivez du C standard ; le tableau du chapitre 5 liste les particularités. Voici maintenant la version C++, [examples/hello/move_class.cpp](examples/hello/move_class.cpp), avec deux petites classes :

```cpp
// move_class.cpp : une bannière qui suit la croix directionnelle. Deux classes, une boucle de trame.
#include "video.h"
#include "input.h"
#include "time.h"

#title   "Hello, mover"
#version 1.0

const int kSpeed = 4;       // pixels par trame
const int kMaxX  = 520;     // 640 pixels - 12 lettres * 10 pixels
const int kMaxY  = 340;     // 360 pixels - une ligne de 20 pixels

// Une position à l'écran qui sait se déplacer et rester à l'intérieur.
class Position {
public:
    Position( int x, int y ) : x( x ), y( y ) {}

    void move( int dx, int dy ) {
        x += dx * kSpeed;
        y += dy * kSpeed;
        if( x < 0 )     x = 0;
        if( x > kMaxX ) x = kMaxX;
        if( y < 0 )     y = 0;
        if( y > kMaxY ) y = kMaxY;
    }

    int x;
    int y;
};

// Une ligne de texte placée à une Position, qui suit la manette 0 (la première).
class Banner {
public:
    Banner( int x, int y, int* text ) : pos( x, y ), text( text ) {}

    void update() {
        int dx;
        int dy;
        select_gamepad( 0 );
        gamepad_direction( &dx, &dy );
        pos.move( dx, dy );
    }

    void draw() {
        print_at( pos.x, pos.y, text );
    }

private:
    Position pos;
    int*     text;
};

Banner banner( 260, 170, "HELLO, WORLD" );

void main() {
    while( true ) {
        banner.update();
        clear_screen( color_blue );
        banner.draw();
        end_frame();
    }
}
```

`Position` sait se déplacer et rester dans l'écran ; `Banner` *a une* `Position` (un objet membre, construit dans la liste d'initialisation `pos( x, y )`) et lit la manette. Son C généré raconte la même histoire que précédemment, un niveau plus profond :

```c
struct Position {
    int x;
    int y;
};

struct Banner {
    Position pos;
    int * text;
};

const int kSpeed = 4;
const int kMaxX = 520;
const int kMaxY = 340;
Banner banner;
...
void Position__move__int_int(Position * this, int dx, int dy)
{
    (this->x += (dx * kSpeed));
    (this->y += (dy * kSpeed));
    if ((this->x < 0))
    (this->x = 0);
    if ((this->x > kMaxX))
    (this->x = ((int)kMaxX));
    if ((this->y < 0))
    (this->y = 0);
    if ((this->y > kMaxY))
    (this->y = ((int)kMaxY));
}
```

`Banner` contient une `Position` entière (deux mots) suivie du pointeur de texte : les membres qui sont des objets sont stockés à l'intérieur, pas désignés par un pointeur. Les constantes `kSpeed`, `kMaxX`, `kMaxY` ont gardé leur nom et sont restées des `const int` dans le C (cette série écrit les constantes sous forme de `const int` nommées `kLikeThis`, ou de `#define`). Les deux programmes dessinent la même chose, ce que vous pouvez vérifier en les lançant avec les mêmes entrées scriptées : maintenez Droite pendant les trames 30 à 60 et Haut pendant les trames 30 à 50 :

```sh
v32c++ -o obj/move_class.c move_class.cpp && ./Make.sh
v32sim -B $BIOS --fast -q -r -x --max-frames=500 --screenshot-at=110 --screenshot-file=shot-%d.png \
       --input='Right@30-60,Up@30-50' bin/move_class.v32 </dev/null
```

![La bannière après un déplacement vers la droite et vers le haut : elle se trouve en haut à droite de l'écran](images/hello-move.png)

La bannière s'est déplacée de 30 trames vers la droite (4 pixels chacune) et de 20 vers le haut à partir de (260, 170), et les captures d'écran des deux programmes sont identiques octet pour octet. (`--input` maintient un bouton pendant un intervalle de trames de la cartouche, comptées comme pour `--screenshot-at`.)

> [!TIP]
> `gamepad_direction( &dx, &dy )` écrit -1, 0 ou 1 dans chaque variable. La lecture d'un bouton, en revanche, renvoie le **nombre de trames** depuis lequel le bouton est maintenu (0 ou moins quand il est relâché), donc `gamepad_button_a() == 1` signifie « vient d'être appuyé ». Le chapitre [11](11-input.fr.md#ce-que-renvoie-une-lecture) le traite.

## Et ensuite

Vous avez parcouru toute la boucle : écrire du C ou du C++ avec des directives, transpiler, compiler, assembler, empaqueter et exécuter, d'abord à la main puis avec le script de compilation ; et vous avez lu le C que devient une classe.

- Vous voulez comprendre chaque directive, le XML, les scripts de compilation, les autres compilateurs C et l'organisation des projets ? Chapitre [4](04-the-build-pipeline.fr.md).
- Vous voulez le langage : références, surcharge, espaces de noms, chaînes et tableaux ? Chapitre [5](05-cpp-on-vircon32.fr.md).
- Vous voulez les classes, les constructeurs et le RAII pour les jeux ? Chapitre [6](06-classes-and-objects.fr.md).

---

← [2. Installation](02-installing.fr.md) · [Index](README.fr.md) · [4. La chaîne de compilation](04-the-build-pipeline.fr.md) →
