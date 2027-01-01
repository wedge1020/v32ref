[English](16-replacing-the-stock-compiler.md) | [Español](16-replacing-the-stock-compiler.es.md) | **Français**

# 16. Remplacer le compilateur d'origine

Ce chapitre s'adresse au lecteur qui a déjà des projets Vircon32 compilés avec le `compile` d'origine, ou qui trouve dans la nature du code et des scripts de compilation dans le style d'origine, et qui veut que v32cc prenne le relais. Il montre comment faire répondre v32cc au nom `compile` pour que les scripts de compilation existants fonctionnent sans modification, ce que change le **mode de remplacement direct** (*drop-in*), où le dialecte d'origine et le C diffèrent d'une façon qui pose problème lors d'un portage, et comment migrer un petit projet étape par étape : d'abord sans modification, puis en mode C, puis avec les indications de cartouche et les scripts générés, et enfin en utilisant ce que le C offre au-delà du dialecte d'origine. Il vous faut le [chapitre 4](04-the-build-pipeline.fr.md) (la chaîne de compilation) et, pour la partie langage, le [chapitre 5](05-c-on-vircon32.fr.md) ; les outils d'origine (`compile`, `assemble`, `packrom`) ne sont nécessaires que si vous voulez comparer.

## Sommaire

- [Pourquoi remplacer compile](#pourquoi-remplacer-compile)
- [Le mode de remplacement direct](#le-mode-de-remplacement-direct)
  - [Installer v32cc en tant que compile](#installer-v32cc-en-tant-que-compile)
  - [Ce que change le mode](#ce-que-change-le-mode)
  - [La preuve : le même programme, les mêmes trames](#la-preuve--le-même-programme-les-mêmes-trames)
- [Où le dialecte d'origine et le C diffèrent](#où-le-dialecte-dorigine-et-le-c-diffèrent)
- [Porter un projet d'origine](#porter-un-projet-dorigine)
  - [Étape 1 : le compiler sans modification](#étape-1--le-compiler-sans-modification)
  - [Étape 2 : passer en mode C](#étape-2--passer-en-mode-c)
  - [Étape 3 : indications et scripts générés](#étape-3--indications-et-scripts-générés)
  - [Étape 4 : utiliser le C](#étape-4--utiliser-le-c)
- [Une liste de contrôle pour le portage](#une-liste-de-contrôle-pour-le-portage)
- [Problèmes courants](#problèmes-courants)
- [Résumé](#résumé)

## Pourquoi remplacer compile

Le chapitre 1 a comparé les deux compilateurs ([Son rapport avec le compile d'origine](01-introduction.fr.md#son-rapport-avec-le-compile-dorigine)) ; la version courte est ce qui compte pour un portage.

**Ce que vous gardez.** Le langage que lit le compilateur d'origine (sa syntaxe de déclarateur `int[40] table;`, les fichiers `embedded`, les blocs `asm { }`), les en-têtes d'origine non modifiés, la convention d'appel et le code de démarrage, `NULL` à -1, les `assemble` et `packrom` d'origine, et le format de cartouche. Un programme d'origine signifie la même chose sous v32cc.

**Ce que vous gagnez.** Du C standard au-delà du dialecte d'origine (`static`, `unsigned`, `?:`, des tables pour `switch`, les structures passées par valeur, les initialiseurs désignés, les littéraux composés, et plus encore : [chapitre 5](05-c-on-vircon32.fr.md#ce-que-v32cc-accepte-en-plus-du-compilateur-dorigine)), de vrais diagnostics avec des avertissements que l'on peut activer, la suppression du code mort, les indications de cartouche avec XML et scripts de compilation générés ([chapitre 4](04-the-build-pipeline.fr.md)), la compilation séparée ([chapitre 14](14-multi-file-projects.fr.md)), les informations de débogage ([chapitre 17](17-debugging.fr.md)) et les indications pour l'optimiseur ([chapitre 18](18-advanced-features.fr.md)).

**Ce que ça coûte.** Rien au niveau du source si vous utilisez le mode de remplacement direct, et une poignée de petites modifications mécaniques si vous passez au mode C. Le reste de ce chapitre, ce sont ces modifications.

```mermaid
flowchart LR
    A[projet d'origine<br/>game.c + XML + script] -->|"v32cc nommé compile<br/>(étape 1)"| B[même compilation, même comportement de cartouche]
    B -->|"abandonner le mode de remplacement direct<br/>corriger ce que le C refuse (étape 2)"| C[mode C, XML écrit à la main]
    C -->|"indications + scripts générés<br/>(étape 3)"| D[ni XML, ni scripts]
    D -->|"static, structures, ...<br/>(étape 4)"| E[un projet v32cc]
```

Vous pouvez vous arrêter à n'importe quelle flèche. Chaque étape se compile et s'exécute.

## Le mode de remplacement direct

### Installer v32cc en tant que compile

Les outils d'origine sont trois programmes à la suite : `compile` (du C vers l'assembleur), `assemble` (de l'assembleur vers un `.vbin`) et `packrom` (du XML et des ressources vers une cartouche `.v32`). La compilation d'un projet, qu'il s'agisse d'un `.bat`, d'un `.sh`, d'un Makefile ou d'une commande d'IDE, les appelle par leur nom. Si un programme appelé `compile` qui est en réalité v32cc apparaît en premier dans le `PATH`, rien d'autre n'a besoin de changer.

v32cc regarde le nom sous lequel il a été lancé. Lancé en tant que `compile` (`compile.exe` sous Windows), il active le **mode d'origine** ; lancé en tant que `v32cc`, il ne le fait pas. Un lien ou une copie suffit donc :

```sh
$ mkdir -p ~/bin && ln -s "$(command -v v32cc)" ~/bin/compile      # Linux, macOS
$ export PATH="$HOME/bin:$PATH"                                    # avant le compilateur d'origine
$ compile --version
v32cc 20270101-release
Vircon32 C compiler
```

Sous Windows, copiez `v32cc.exe` vers `compile.exe` (une copie, pas un lien, est le choix sûr) dans un dossier situé avant les outils d'origine, ou à la place du `compile.exe` d'origine. Un lien suffit sous Linux parce que v32cc trouve ses en-têtes et ses bibliothèques à partir de son propre emplacement, pas à partir du nom.

Le même mode est disponible sous le nom normal avec une option, ce qui est pratique pour une seule commande ou pour un test :

```sh
$ v32cc --stock-mode game.c -o game.asm       # la même chose que : compile game.c -o game.asm
```

> [!NOTE]
> Sans `-o`, le `compile` d'origine comme v32cc écrivent `NAME.asm` à côté de la source. Ce qui diffère, c'est le contenu : le mode écrit la syntaxe standard que lit l'`assemble` d'origine, alors que `v32cc` sous son propre nom écrit la syntaxe étendue pour `v32as`.

### Ce que change le mode

Le mode, c'est la ligne de commande, la sortie et le dialecte du compilateur d'origine, **partout où ils diffèrent du C ou des valeurs par défaut propres à v32cc**. Tout le reste de v32cc reste disponible dans ce mode (`static`, `?:`, `-Wall`, les structures par valeur, `--asm-syntax=enhanced`...), donc un programme d'origine peut commencer à évoluer sans le quitter.

| Domaine | Dans le mode | Sous son propre nom |
|---|---|---|
| Syntaxe de l'assembleur | `--standard` : seulement ce qu'accepte l'`assemble` d'origine | la syntaxe étendue, qui nécessite `v32as` |
| `-c`, `-s`, `-S`, `--debugmode`, `-O1`..`-O3`, `-Wall` sur une ligne de commande d'origine | ignorés (les scripts d'origine les passent) | `-c` compile en un fichier objet `.v32o` et n'écrit pas de `.asm` |
| Nom de sortie | `NAME.asm` quand aucun `-o` n'est donné | explicite |
| Globales | toutes gardées, la RAM commence à l'adresse 0 (`--keep-data`, `--data-base 0`) | celles inutilisées sont supprimées, la RAM commence à 1 |
| Globales `const` | vivent en RAM, initialisées à l'exécution | en ROM, expressions constantes |
| `int* a, b;` | deux pointeurs | `a` un pointeur, `b` un `int` |
| `>>` sur un `int` | logique (`-8 >> 1` vaut 2147483644) | arithmétique (-4) |
| Initialiseurs de globales | `int c = f(1);` s'exécute avant `main` | une erreur : pas une constante |
| `a == b` sur des structures | compare mot par mot | une erreur |
| `010`, `'\0'` | dix, `'0'` (avec un avertissement) | huit, 0 |
| `#include "defines.h"` pour `Defines.h` | trouvé, comme sous Windows | trouvé seulement avec l'orthographe exacte |

`NULL` vaut -1 dans les deux cas : c'est la valeur d'origine et la valeur par défaut de v32cc. `v32cc(1)`, section STOCK COMPATIBILITY, donne la liste complète. L'intérêt du tableau est que le mode n'*imite* pas approximativement le compilateur d'origine : il choisit le comportement d'origine à chaque endroit où les deux diffèrent, et c'est ce qui fait que le même programme se comporte de la même façon.

> [!IMPORTANT]
> Le mode ne change que le compilateur. L'`assemble` d'origine ne lit toujours que la syntaxe standard, c'est pourquoi le mode implique `--standard`. Si vous compilez avec v32cc sous son propre nom et voulez quand même l'`assemble` d'origine, passez `--standard` vous-même ([chapitre 4](04-the-build-pipeline.fr.md#v32as-ou-lassemble-dorigine)).

### La preuve : le même programme, les mêmes trames

[`examples/ch16-stock/`](examples/ch16-stock/) contient un petit programme écrit pour le compilateur d'origine, avec son XML et son script de compilation, dont aucun ne mentionne v32cc :

```c
#include "video.h"
#include "input.h"
#include "time.h"
#include "string.h"

const int SPEED = 3;            // un objet const : le compilateur d'origine le garde en RAM
int x = SPEED * 100;            // initialiseur à l'exécution au niveau du fichier
int *pa, pb;                    // d'origine : les DEUX sont des pointeurs
int half;
int[12] text;

int step( int v )
{
    return v >> 1;              // d'origine : décalage logique
}
```

et `build.sh`, celui du projet :

```sh
#!/bin/sh
set -e
mkdir -p obj bin
compile game.c -o obj/game.asm
assemble obj/game.asm -o obj/game.vbin
packrom game.xml -o bin/game.v32
```

Compilé une fois avec le compilateur d'origine (`stock-compile` lié en tant que `compile` devant tout le reste) et une fois avec v32cc lié en tant que `compile`, le script ne change pas. Les deux cartouches diffèrent en taille, parce que v32cc ne lie que ce que le programme utilise, mais elles se comportent de la même façon : les exécuter toutes les deux pendant 400 trames dans l'exécuteur sans affichage avec la même entrée de manette scriptée produit le même flux de commandes GPU.

```sh
$ PATH=/tmp/stockbin:$PATH ./build.sh && cp bin/game.v32 stock.v32       # compile = d'origine
$ PATH=/tmp/v32bin:$PATH   ./build.sh && cp bin/game.v32 v32cc.v32       # compile = v32cc
$ ls -l *.v32
-rw-r--r-- 1 user user 3408 Nov 29 17:19 stock.v32
-rw-r--r-- 1 user user 2896 Nov 29 17:19 v32cc.v32
$ for m in stock v32cc; do v32orun --bios $V32_BIOS --cart $m.v32 -f 400 -g \
>     -p "300:Right=1;340:Right=-1" | grep GPU | md5sum; done
8df227a73ac89d1551bffa194d3dedb9  -
8df227a73ac89d1551bffa194d3dedb9  -
```

L'assembleur n'est pas identique (10916 octets avec le compilateur d'origine, 8184 avec v32cc ici), parce que le compilateur d'origine garde chaque globale et chaque fonction d'en-tête même quand rien ne l'appelle. Le comportement est ce que promet le mode, et ce que vérifie `make realcheck` dans l'arbre des sources de v32cc avec les propres programmes de test du compilateur d'origine ([USAGE](https://github.com/wedge1020/v32cc/blob/main/docs/USAGE.md), section 7).

## Où le dialecte d'origine et le C diffèrent

Le [chapitre 5](05-c-on-vircon32.fr.md#là-où-les-deux-diffèrent) liste chaque différence avec ses raisons. Voici la courte liste de celles qui **posent problème quand on quitte le mode**, dans l'ordre où un portage tend à les rencontrer. Les deux premières arrêtent le compilateur ; les autres compilent puis changent ce que fait le programme, c'est pourquoi elles méritent l'attention.

| Code d'origine | En mode C | Que faire | Signal |
|---|---|---|---|
| `const int N = 3; int x = N * 2;` | `N` n'est pas une expression constante | `#define N 3`, ou `enum { N = 3 };` | erreur |
| `int *a, b;` signifiant deux pointeurs | `b` est un `int` | écrivez `int *a, *b;` | erreur à la première utilisation de `b` comme pointeur |
| `int c = f(1);` au niveau du fichier | pas constant | initialisez dans `main` | erreur |
| `a == b` sur deux structures | non autorisé | comparez les champs, ou du code à la `memcmp` | erreur |
| `-8 >> 1` sur un `int` | arithmétique : -4, pas 2147483644 | `(int)((unsigned)v >> 1)` pour le décalage logique | **silencieux** |
| `010`, `'\0'` | huit en octal, la valeur 0 | écrivez le décimal que vous vouliez dire | **silencieux** (le compilateur d'origine avertissait) |
| une globale `const` que vous modifiez depuis l'assembleur ou lisez comme de la RAM | en ROM, en lecture seule | retirez le `const` pour les données que vous modifiez | plantage ou écriture ignorée |
| un pointeur vers la première globale à l'adresse 0 | la RAM commence à 1 ; l'adresse 0 reste le pointeur nul | rien, ou `--data-base 0` | silencieux |
| constantes flottantes arrondies à six décimales | exactes | rien, sauf si vous comptiez sur l'arrondi | silencieux |
| `(int*)0` | `NULL` (-1) | écrivez `NULL` quand c'est ce que vous voulez dire | silencieux |

> [!WARNING]
> Les lignes silencieuses sont la raison de faire un portage par étapes et de comparer le comportement après chacune, comme le fait l'exemple. `>>` sur une valeur négative et un `const` qui était en réalité une variable sont les deux qui changent les programmes.

## Porter un projet d'origine

L'exemple dans [`examples/ch16-stock/`](examples/ch16-stock/) est un programme d'origine volontairement petit qui touche la plupart des lignes ci-dessus. Son arborescence :

```text
ch16-stock/
  game.c        le programme d'origine
  game.xml      la définition de ROM écrite à la main
  build.sh      la compilation propre au projet : compile, assemble, packrom
  port/
    game.c      le même programme porté en C, avec des indications
```

### Étape 1 : le compiler sans modification

Placez `compile` (v32cc) devant celui d'origine dans le `PATH` et lancez le script propre au projet, comme dans la section précédente. Rien ne change dans `game.c`, `game.xml` ou `build.sh`, la cartouche fonctionne, et désormais le projet se compile avec un compilateur auquel vous pouvez demander des avertissements :

```sh
$ v32cc --stock-mode -Wall game.c -o obj/game.asm
$
```

Rien n'est affiché. L'initialiseur à l'exécution de la ligne 8 (`int x = SPEED * 100;`) fait générer par v32cc une fonction de démarrage à lui, `__v32_dyninit`, que l'édition de liens appelle avant `main`. Avant v32cc 20261203-dev, `-Wall` signalait cette fonction par `warning: static function '__v32_dyninit' is defined but not used [-Wunused-function]` : sans conséquence, et ce n'est pas une erreur dans votre programme ; si vous le voyez, mettez à jour le compilateur. L'étape 2 supprime l'initialiseur de toute façon. Vous pourriez rester indéfiniment à l'étape 1 : le dialecte d'origine est entièrement pris en charge.

### Étape 2 : passer en mode C

Abandonnez `--stock-mode` (ou le nom `compile`, en appelant `v32cc` explicitement) et compilez le même fichier :

```sh
$ v32cc game.c -o obj/game.asm
game.c:8:9: error: 'SPEED' is a const object, not a constant expression in C: use a #define or an enum constant
game.c:31:15: error: invalid dereference of non-pointer (int)
v32cc: error: parser finished with errors
```

Deux erreurs, chacune correspondant à une ligne du tableau ci-dessus, et les messages disent quoi faire.

1. Ligne 8 : `int x = SPEED * 100;` initialise une globale à partir d'un objet `const`. En C, il faut une constante : faites de `SPEED` un `#define` (ou un `enum`). En prime, la constante n'occupe plus un mot de RAM, et l'initialiseur à l'exécution disparaît.
2. Ligne 31 : `*pb` alors que `pb` est un `int`. Le compilateur d'origine lisait `int *pa, pb;` comme deux pointeurs ; le C le lit comme un pointeur et un entier. Écrivez `int *pa, *pb;`.

La différence silencieuse n'est pas diagnostiquée du tout : `step` renvoie `v >> 1`, et pour `-8` le compilateur d'origine donne 2147483644 là où le C donne -4. Vouloir le décalage logique ou le décalage arithmétique est une décision que vous seul pouvez prendre ; le portage conserve le comportement du programme en le disant explicitement :

```c
static int step( int v )
{
    return (int)((unsigned)v >> 1);   // avant : v >> 1, un décalage logique dans le dialecte d'origine
}
```

Recompilez et comparez, comme à l'étape 1 : le programme dessine les mêmes trames.

> [!TIP]
> Activez `-Wall` pendant le portage. Cela ne change pas ce qui est accepté mais signale ce qui semble simplement suspect, comme un pointeur stocké dans un `int` (`-Wint-conversion` ; `--warn-error=int-conversion` en fait une erreur). Les [Avertissements](05-c-on-vircon32.fr.md#les-avertissements) du chapitre 5 et le chapitre 17 les décrivent.

### Étape 3 : indications et scripts générés

Le `game.xml` et le `build.sh` écrits à la main peuvent maintenant disparaître. Au chapitre 4, les propriétés de la cartouche passent dans la source sous forme d'indications et v32cc écrit le XML et les scripts. Notre programme n'a pas de textures, donc deux lignes suffisent :

```c
#title   "Stock Game"
#version 1.0
```

et la compilation est une seule commande, avec les scripts écrits à côté de la sortie :

```sh
$ cd port
$ v32cc game.c -o obj/game.asm --rom-xml obj/game.xml
$ ./Make.sh
...
BUILD SUCCESSFUL
$ ls bin obj
bin:
game.v32  gameOpt.v32

obj:
game.asm  game.vbin  game.xml  gameOpt.asm  gameOpt.vbin  gameOpt.xml
```

`obj/game.xml` est le fichier que nous écrivions à la main, désormais généré :

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Stock Game" version="1.0" />
    <binary path="game.vbin" />
    <textures>
    </textures>
    <sounds>
    </sounds>
</rom-definition>
```

Un projet avec des textures et des sons y gagne davantage : chaque entrée `<texture>` et `<sound>`, avec ses régions, vient des lignes `#texture` et `#sound` ([chapitre 4](04-the-build-pipeline.fr.md#les-quatre-indications-de-cartouche)), et les chemins des ressources cessent de vivre à deux endroits. La compilation générée fait aussi quelques choses que le script écrit à la main ne faisait pas : `Make.sh` construit le jumeau optimisé `gameOpt.v32` quand `v32opt` est installé, assemble avec `v32as`, et vérifie que chaque outil existe avant de commencer.

> [!NOTE]
> `#title` et les autres indications sont des directives que seul v32cc connaît : le compilateur d'origine s'arrête avec `fatal error: unsupported preprocessor directive "title"`. Une fois que vous ajoutez des indications, la source ne se compile plus avec `compile`. C'est le véritable point de non-retour d'un portage, et la raison pour laquelle les étapes 1 et 2 viennent d'abord.

Deux choix préservent les scripts existants si vous le souhaitez : `--no-build-scripts` empêche v32cc d'écrire `Make.sh` et `Make.bat`, et un script écrit à la main peut appeler `v32cc` pour l'étape de compilation et `assemble` ou `v32as` pour la suivante. Ce qui compte, c'est que l'`assemble` d'origine a besoin de `--standard` (voir la remarque importante plus haut).

### Étape 4 : utiliser le C

Le `port/game.c` porté utilise trois choses qui manquent au dialecte d'origine, aucune n'étant nécessaire et toutes étant le genre de changement qui rend un programme plus facile à maintenir :

```c
#define SPEED 3                 // avant : const int SPEED = 3;

typedef struct { int x, y; } Vec;

static Vec add( Vec a, Vec b )  // structures par valeur, et une fonction privée
{
    return (Vec){ a.x + b.x, a.y + b.y };
}

static Vec pos = { SPEED * 100, 100 };
```

et dans la boucle :

```c
if( gamepad_right() > 0 ) pos = add( pos, (Vec){  SPEED, 0 } );
if( gamepad_left() > 0 )  pos = add( pos, (Vec){ -SPEED, 0 } );
```

`static` garde les noms privés au fichier (ils comptent dès que le projet en a plusieurs : [chapitre 14](14-multi-file-projects.fr.md)), une structure circule par valeur, et un littéral composé construit l'argument là où il est utilisé. Le comportement du programme doit rester inchangé, et c'est le cas : le flux GPU du portage pour la même entrée scriptée a la même somme de contrôle que celui de la compilation d'origine.

```sh
$ v32orun --bios $V32_BIOS --cart bin/game.v32 -f 400 -g -p "300:Right=1;340:Right=-1" | grep GPU | md5sum
8df227a73ac89d1551bffa194d3dedb9  -
```

À partir d'ici, le projet est un projet v32cc ordinaire. Le chapitre 5 décrit le reste du langage, le chapitre 14 le découpe en fichiers, et le chapitre 18 l'affine.

## Une liste de contrôle pour le portage

- [ ] Installez v32cc en tant que `compile` (ou ajoutez `--stock-mode`) et compilez le projet **sans modification** ; gardez la cartouche d'origine pour comparer.
- [ ] Comparez le comportement, pas les octets : exécutez les deux pendant quelques centaines de trames avec une entrée scriptée et comparez le flux GPU, ou jouez aux deux.
- [ ] Ajoutez `-Wall` et lisez chaque avertissement une fois.
- [ ] Abandonnez le mode. Corrigez ce que le C refuse : `const` utilisé comme constante (utilisez `#define` ou `enum`), déclarations `int *a, b;`, initialiseurs au niveau du fichier qui appellent des fonctions (déplacez-les dans `main`), `==` sur des structures.
- [ ] Passez en revue chaque `>>` sur une valeur signée et chaque constante qui ressemble à de l'octal ou chaque `'\0'` sur lesquels le compilateur d'origine avertissait.
- [ ] Vérifiez les données qui ont bougé : une table `const` est désormais en ROM (un plus), mais tout ce dans quoi vous écrivez doit perdre son `const`.
- [ ] Cherchez le code qui supposait que l'adresse RAM 0 contient la première globale, ou que chaque globale existe (`--data-base 0`, `--keep-data`).
- [ ] Si le programme est aussi compilé par quelqu'un d'autre avec le compilateur d'origine, gardez `void main` et n'utilisez pas d'indications (elles ne se compilent pas avec `compile`).
- [ ] Remplacez le XML et les scripts écrits à la main par des indications et `Make.sh` ([chapitre 4](04-the-build-pipeline.fr.md)).
- [ ] Commencez à utiliser `static`, les structures par valeur et le reste, un changement à la fois.

## Problèmes courants

| Symptôme | Cause | Correction |
|---|---|---|
| L'ancien script lance toujours le compilateur d'origine | `compile` n'est pas en premier dans le `PATH`, ou le script utilise un chemin complet | `command -v compile` et `compile --version` (il indique `v32cc`) ; placez le lien devant, ou modifiez le chemin dans le script |
| `assemble` échoue sur la sortie | v32cc a été lancé sous son propre nom et a écrit la syntaxe étendue | utilisez le nom `compile` ou `--stock-mode`, ou passez `--standard` |
| `-c` n'a produit aucun `.asm` | sous son propre nom, `-c` signifie « compiler seulement, écrire un `.v32o` » | en tant que `compile`, ou avec `--stock-mode`, `-c` est ignoré ; ou retirez `-c` |
| `error: ... is a const object, not a constant expression in C` | mode C, un `const` d'origine utilisé comme constante | `#define` ou `enum` ; ou revenez au mode |
| `invalid dereference of non-pointer (int)` après un portage | `int *a, b;` lu à la manière d'origine contre à la manière du C | `int *a, *b;` |
| Un décalage d'une valeur négative a changé de résultat | `>>` logique (d'origine) contre arithmétique (C) | passez par `unsigned` là où c'est le décalage logique que vous voulez |
| `unknown directive #title` de la part du compilateur d'origine | des indications dans la source | les indications sont propres à v32cc : compilez avec v32cc, ou retirez-les |
| `main` avec `int` échoue dans le compilateur d'origine | le compilateur d'origine interdit une valeur de retour | gardez `void main` tant que les deux compilations existent |
| Une adresse calculée à 0 est désormais `NULL`, ou l'inverse | `--data-base`, `--null` | gardez les valeurs par défaut, ou passez `--data-base 0` |
| Les tailles des programmes diffèrent de la compilation d'origine | v32cc supprime les fonctions mortes et les globales inutilisées | normal ; `--keep-data` garde les globales |

## Résumé

- Nommez v32cc `compile` (ou ajoutez `--stock-mode`) et la compilation propre d'un projet d'origine fonctionne sans modification ; le mode choisit le comportement d'origine à chaque point où il diffère du C, et implique `--standard` pour que l'`assemble` d'origine puisse lire la sortie.
- Portez par étapes et comparez le comportement après chacune. Les différences bruyantes (constantes `const`, `int *a, b;`) sont des erreurs de compilation ; les silencieuses (`>>`, octal, `const` en ROM) demandent une revue.
- Les indications et les scripts générés remplacent le XML et la compilation écrits à la main ; ils sont le point après lequel la source ne se compile plus avec le `compile` d'origine.
- Au-delà, c'est un projet v32cc : `static`, les structures par valeur et le reste du [chapitre 5](05-c-on-vircon32.fr.md).

← [15. La bibliothèque C](15-the-c-library.fr.md) · [Index](README.fr.md) · [17. Débogage](17-debugging.fr.md) →
