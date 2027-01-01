[English](15-the-c-library.md) | [Español](15-the-c-library.es.md) | **Français**

# 15. La bibliothèque C

Tout ce que nous avons vu jusqu'ici utilisait les en-têtes d'origine de Vircon32 : petits, orientés mots, et suffisants pour un jeu. v32cc peut aussi lier une vraie **bibliothèque C**, sélectionnée avec `--hosted` : `printf` et `scanf`, `malloc` avec un tas que l'on peut inspecter, `<string.h>`, `<stdlib.h>` (`qsort`, `strtod`), `<math.h>`, un **terminal texte** dessiné avec la police du BIOS, curses, des **fichiers sur la carte mémoire** et un allocateur par arène expérimental. Ce chapitre montre comment chaque partie fonctionne sur cette machine, ce qu'elle coûte et, honnêtement, à quoi sert un programme hébergé.

Il vous faut le [chapitre 5](05-c-on-vircon32.fr.md) et une compilation qui fonctionne ([chapitre 4](04-the-build-pipeline.fr.md)). La partie sur la carte s'appuie sur le [chapitre 13](13-data-tilemaps-and-saves.fr.md), qui traite des sauvegardes dans un jeu ; ce chapitre traite de la bibliothèque dans son ensemble et limite le recoupement à un exemple. Les programmes se trouvent dans [`examples/ch15-libc/`](examples/ch15-libc/README.fr.md).

**Ce qui a été exécuté.** Chaque programme a été compilé avec v32cc `20270101-release` (`--hosted`), assemblé avec v32as `20270101-release`, empaqueté avec `packrom`, et exécuté sans affichage sur v32sim `20270101-release` avec `--console` (qui affiche l'écran texte dans le terminal), une entrée scriptée et un fichier de carte mémoire. La sortie citée ci-dessous est cette sortie.

## Sommaire

- [Ce que fait --hosted](#ce-que-fait---hosted)
- [À quoi sert un programme hébergé](#à-quoi-sert-un-programme-hébergé)
- [printf sur le terminal texte](#printf-sur-le-terminal-texte)
- [malloc sur cette machine](#malloc-sur-cette-machine)
- [Arènes : v32arena.h](#arènes--v32arenah)
- [Chaînes, nombres et mathématiques](#chaînes-nombres-et-mathématiques)
- [Le terminal, la manette et curses](#le-terminal-la-manette-et-curses)
- [Fichiers sur la carte mémoire](#fichiers-sur-la-carte-mémoire)
- [Ce que ça coûte](#ce-que-ça-coûte)
- [Erreurs courantes](#erreurs-courantes)
- [Compilez et lancez](#compilez-et-lancez)

## Ce que fait --hosted

D'après le guide de l'utilisateur de v32cc, et confirmé avec le compilateur :

- les en-têtes de la bibliothèque sont cherchés **avant** ceux d'origine (là où les deux ont un `string.h`, un `math.h` ou un `time.h`, celui de la bibliothèque l'emporte ; `video.h`, `input.h` et les autres en-têtes de la console restent disponibles, et le `time.h` de la bibliothèque déclare toujours `end_frame()` et `get_cycle_counter()`) ;
- **`NULL` vaut 0**, pas -1, parce que la bibliothèque est écrite pour cela (`--null` le remplace) ;
- `libc.v32a` est lié (`libc-std.v32a` avec `--standard` ; `--hosted-libc=v32nix` choisit la variante pour le noyau v32nix, qui n'a pas de terminal), et le retour de `main` appelle `exit` ;
- l'édition de liens supprime toujours ce que rien n'utilise, donc vous ne payez que ce que vous appelez. Donnez aussi `--hosted` à l'édition de liens quand vous compilez avec `-c`.

La console n'a ni terminal ni système de fichiers, donc la bibliothèque n'en suppose aucun : la sortie passe par un **point d'accroche** (*hook*). Tant qu'aucun n'est branché, la sortie de `printf` est jetée. Le programme branche l'écran propre à la bibliothèque avec `v32_stdio_terminal()` (ci-dessous), ou un harnais de test branche le sien.

Tout se compte en mots : `char` est un mot, `sizeof( int )` vaut 1, `double` est un flottant de 32 bits et `long long` fait 32 bits. Les modificateurs de longueur de `printf` (`l`, `ll`, `h`, `z`) sont acceptés et ignorés. Les tailles passées à `malloc`, `fread` et `qsort` sont en **mots**.

## À quoi sert un programme hébergé

Soyons honnêtes : **un jeu a rarement besoin de la bibliothèque C.** Elle coûte des dizaines de milliers de mots de ROM (le tableau [plus bas](#ce-que-ça-coûte)) contre quelques centaines pour un programme d'origine ; le texte via `printf` est bien plus lent que `print_at` ; et les en-têtes d'origine vous donnent déjà le dessin, le son, les entrées et un tas. Un jeu qui tient dans `video.h` devrait y rester.

Le mode hébergé est le bon choix pour :

- **Les outils et utilitaires en mode texte** sur la console : une calculatrice, un visualiseur hexadécimal, un inspecteur de carte mémoire, un petit interpréteur. `printf`, `scanf` et un terminal sont exactement ce qu'il leur faut.
- **Les tests et harnais de test** : `printf` vers l'écran texte est le moyen le plus rapide de faire sortir des nombres d'un programme, et `v32sim --console` affiche cet écran dans votre terminal, donc un test peut être un programme hébergé dont on compare la sortie.
- **Les portages** de programmes C existants qui utilisent déjà `stdio`, `qsort`, `malloc`, `strtod`.
- **Le prototypage** : un programme hébergé peut être développé avec `printf` puis réécrit plus tard sur les en-têtes d'origine.

Mode hébergé et jeux se combinent : `video.h` fonctionne toujours dans un programme hébergé, donc un jeu peut utiliser `snprintf` pour une ligne de score, ou les fichiers sur la carte pour une sauvegarde ([chapitre 13](13-data-tilemaps-and-saves.fr.md#le-même-travail-avec-des-fichiers)), et ne payer que cela.

## printf sur le terminal texte

[`hello.c`](examples/ch15-libc/hello.c) :

```c
#include <stdio.h>
#include <v32term.h>

int main( void )
{
    v32_stdio_terminal();                           // stdout, stderr et stdin vont vers l'écran texte

    printf( "Hello, %s!\n", "v32cc" );
    printf( "6 * 7 = %d, in hex %#x, in a field |%6d| and left-aligned |%-6d|\n", 6 * 7, 6 * 7, 6 * 7, 6 * 7 );
    printf( "pi = %.5f, 1/3 = %8.3f, big = %e\n", 3.14159265, 1.0 / 3.0, 123456.789 );
    ...
```

![Le terminal texte montrant la sortie de hello.c et, en jaune, [Press START]](images/ch15-hello.png)

`<v32term.h>` est un écran texte de **80 x 24** cellules de 8 x 15 pixels dessinées avec la police du BIOS, avec 12 couleurs d'encre et la vidéo inverse. `v32_stdio_terminal()` y branche `stdout`, `stderr` et `stdin` (`stdin` une ligne à la fois, saisie sur un clavier à l'écran manipulé avec la manette). Les caractères ne sont dessinés que là où ils ont changé, au prochain `end_frame` ou vidage. Quand `main` se termine, la bibliothèque affiche `[Press START]` et, sur START, **redémarre la cartouche** ; `v32_exit_prompt = NULL` saute cette étape. `printf` prend en charge les drapeaux, la largeur et la précision habituels, `%d %i %u %o %x %X %c %s %p %f %e %g %a` ; la conversion des flottants est exacte (`%.40f` de 0.1 affiche la vraie valeur du flottant).

Ce que coûte un appel, mesuré avec le compteur de cycles de la console par [`measure.c`](examples/ch15-libc/measure.c) (chaque chiffre correspond à un appel, moins 8 cycles pour la lecture du compteur, sur une trame de 250 000 cycles) :

| Opération | Cycles |
|---|---|
| `putchar( 'x' )` | 150 |
| `puts( "Hello, 42" )` | 1 337 |
| `printf( "Hello, %d\n", 42 )` | 2 207 |
| `printf( "Hello, %.2f\n", 42.5 )` | 6 051 |
| `snprintf( buf, 40, "%d", 42 )` | 637 |
| `v32term_flush()` après l'écriture de quatre lignes | 9 007 |
| `malloc( 100 )` puis `free` | 410 |

Un `printf` avec un flottant coûte 2,7 fois un `printf` avec un entier, et le **vidage**, la partie qui dessine, est le coût le plus élevé de tous (un dessin GPU par cellule modifiée). Un écran plein de texte par trame est abordable ; un `printf` par trame dans une boucle de jeu pour afficher un score, ce n'est pas l'usage prévu, c'est le rôle de `print_at`. Pour une ligne de score dans un jeu, `snprintf` dans un tampon puis `print_at` coûte une fraction de cela.

## malloc sur cette machine

Le `misc.h` d'origine a aussi un `malloc` ; la bibliothèque hébergée le remplace par le sien, décrit dans `man v32-heap`. Les deux commencent au mot 1 048 576, donc **n'en utilisez qu'un**.

**Organisation.** Le tas est une zone de RAM : par défaut du mot 1 048 576 (1M) au mot 3 932 159 ; les mots en dessous sont pour les globales et, au-dessus, le dernier quart de mégamot est la pile. C'est une suite de **blocs, chacun avec un en-tête de trois mots** (sa taille, s'il est libre, et le bloc précédent). Une demande prend le **plus petit bloc libre assez grand** (*best fit*) et le découpe ; `free` fusionne le bloc avec un voisin libre de chaque côté. Les plus petites données utiles font 2 mots. Quand rien ne convient, `malloc` renvoie `NULL` et met `errno` à `ENOMEM`. `v32_set_heap( start, end )` déplace le tas vers une autre zone, avant le premier `malloc`.

```mermaid
flowchart LR
    g["0 : globales, à partir du mot 1"] --> h["1M : début du tas"]
    h --> b1["en-tête 3 + bloc"] --> b2["en-tête 3 + bloc"] --> b3["en-tête 3 + bloc libre"]
    b3 --> e["3,75M : fin du tas"] --> s["la pile, de 4M vers le bas"]
```

[`heap.c`](examples/ch15-libc/heap.c) alloue, libère et affiche le tas avec `v32_heap_info`, qui rapporte les mots de données utiles utilisés, libres, et le plus grand bloc libre :

```text
-- the library's heap (all sizes are words)
at the start             used       0  free 2883581  largest 2883581
a = malloc( 100 )        used     100  free 2883478  largest 2883478
b = malloc( 1000 )       used    1100  free 2882475  largest 2882475
free( a )                used    1000  free 2882575  largest 2882475
c = malloc( 50 )         used    1050  free 2882522  largest 2882475
c is in a's old place: yes
everything freed         used       0  free 2883581  largest 2883581
malloc( 4000000 ) gives NULL, errno says: out of memory
```

Lisons-la : chaque allocation diminue `free` de sa taille plus 3 (l'en-tête : de 2 883 581 à 2 883 478, cela fait 103) ; après `free( a )`, le trou est le meilleur choix pour `c`, donc `c` atterrit à l'ancienne place de `a`, et tout libérer ramène les chiffres à leur point de départ. Le premier tas dans lequel vous faites un `malloc` est un seul grand bloc libre, donc `largest` est la plus grande demande qui puisse réussir. La mémoire est une ressource qu'un jeu demande rarement à `malloc` : les chapitres [5](05-c-on-vircon32.fr.md#structures-et-tableaux) et [11](11-tutorial-snake.fr.md#un-monde-de-cases) dimensionnent leurs tableaux selon leur maximum, ce qui est la réponse habituelle.

## Arènes : v32arena.h

`<v32arena.h>` est une alternative **expérimentale** (depuis `20261124-dev`) : une arène est une zone **que vous lui donnez** (un tableau statique, par exemple), distribuée par un pointeur qui avance (*bump pointer*). Une allocation est une comparaison et une addition, **sans en-tête** ; et **marquer / relâcher** (*mark / release*) libère en une seule étape tout ce qui a été alloué depuis une marque. C'est fait pour les programmes qui ont des *phases* (un niveau, une trame) où tout ce qui est créé pendant la phase meurt avec elle.

| Appel | Ce qu'il fait |
|---|---|
| `v32_arena_init( &a, region, words, flags )` | une arène sur `words` mots de RAM |
| `v32_arena_alloc( &a, n )`, `v32_arena_zalloc` | `n` mots, sans surcoût ; ne peut pas être libéré seul |
| `v32_arena_malloc( &a, n )` | un bloc façon malloc : 2 mots de surcoût, `v32_arena_free` fonctionne dessus |
| `v32_arena_mark_top( &a )` / `v32_arena_release( &a, m )` | mémoriser le sommet / tout libérer depuis |
| `v32_arena_info( &a, &used, &left, &peak )` | statistiques |

Le manque de mémoire est récupérable : `NULL`, l'arène inchangée, `a.failures` incrémenté. La seconde moitié de `heap.c` :

```text
-- an arena over a 4096-word array
empty                    used     0  left  4096  peak     0
level loaded             used  1202  left  2894  peak  1202
tiles at pool + 0, names at pool + 1001
level released           used     0  left  4096  peak  1202
alloc( 5000 ): NULL, failures counted: 1
```

Le bloc brut de 1000 mots en a pris exactement 1000 ; le bloc façon malloc de 200 mots en a pris 202 (un mot d'en-tête et un mot de pied, donc `names` est à `pool + 1001`) ; et le relâchement a tout rendu, les 1 202, d'un coup, tandis que `peak` mémorise le maximum. Sur une cartouche **nue**, sans `--hosted`, un fichier source écrit `#define V32ARENA_IMPLEMENTATION` avant l'inclusion et l'arène n'a besoin d'aucune bibliothèque (voir [le tableau des coûts](#ce-que-ça-coûte) : 1 168 octets de sortie v32as, environ 290 mots). `V32_ARENA_CHECK` empoisonne les mots libérés et détecte les libérations incorrectes, pour le débogage. L'API peut encore changer ; voir `docs/ARENA.md` dans le projet v32cc.

## Chaînes, nombres et mathématiques

La bibliothèque fournit `<string.h>` ISO (avec un `strcpy` qui renvoie sa destination, `strdup`, `strtok`, `strerror`), `<ctype.h>`, `<stdlib.h>` (`strtod`, `strtol`, `qsort`, `bsearch`, `rand`) et `<math.h>` (l'ensemble C99, construit sur les instructions `SIN`, `ACOS`, `ATAN2`, `LOG`, `POW` du processeur, avec la précision de `float` pour `double`). [`strmath.c`](examples/ch15-libc/strmath.c) est un petit outil texte : il analyse des nombres dans du texte avec `strtod`, les trie avec `qsort`, affiche des statistiques avec `printf` et `sqrt`, puis compte des mots avec `strtok` et un `qsort` de chaînes :

![Le terminal : les nombres triés, moyenne 15.500 et écart type 32.110, et treize mots avec leur nombre d'occurrences](images/ch15-strmath.png)

Deux détails propres à une machine à mots. `qsort( base, count, size, compare )` prend la taille d'un élément en **mots**, donc pour un `float` ou un `char*` elle vaut **1** ; et la comparaison reçoit des pointeurs vers les éléments (`*(const float*)a`, et pour des chaînes `*(const char* const*)a`). Et `strtok` écrit dans sa chaîne, donnez-lui donc une copie en RAM (`strdup` ici), pas un littéral, qui est en ROM.

## Le terminal, la manette et curses

`<v32term.h>` est plus qu'une cible pour `printf` : `v32term_goto`, `v32term_text( y, x, s, attr )`, `v32term_box`, un accès au niveau des cellules, et une manette (`v32pad_poll()` une fois par trame, puis `v32pad_hit( V32PAD_A )`, `v32pad_down`, `v32pad_any_hit`). Le clavier est `v32term_getkey()`, qui par défaut fait apparaître le clavier à l'écran ; un programme qui a sa propre idée des touches assigne sa propre fonction à `v32term_key_source`.

`<curses.h>` est un curses classique au-dessus du terminal (fenêtres, `box`, `printw`, `mvaddch`, `getch` ; pas de paires de couleurs, de pads ni de panneaux). [`bounce.c`](examples/ch15-libc/bounce.c) installe une source de touches qui renvoie `h j k l` pour la croix directionnelle et ERR quand rien n'est enfoncé, puis écrit une boucle curses normale :

![curses sur la console : un cadre, un titre et une ligne d'état, une * et quelques points laissés derrière](images/ch15-bounce.png)

Les appels de mode (`cbreak`, `noecho`, `nodelay`) ne font qu'enregistrer des drapeaux dans cette implémentation ; les touches viennent toujours de la source de touches, une par `getch`. Le programme ci-dessus a été exécuté avec une entrée de manette scriptée.

## Fichiers sur la carte mémoire

`#include <v32card.h>` et `v32_card_use( "SIGNATURE" )` avant le premier `fopen` font de la carte mémoire l'endroit où vivent les fichiers. Ensuite, `fopen`, `fclose`, `fread`, `fwrite`, `fprintf`, `fgets`, `fscanf`, `rename`, `remove` et `stat` fonctionnent sur des fichiers qui seront toujours là la fois suivante. L'organisation (une signature, un en-tête, un répertoire de 16 noms d'au plus 23 caractères, puis les fichiers, chacun d'un seul tenant) et la comparaison avec `memcard.h` sont au [chapitre 13](13-data-tilemaps-and-saves.fr.md#deux-façons-dutiliser-la-carte). L'état est renvoyé sous la forme `V32CARD_NONE`, `READY`, `BLANK` ou `FOREIGN` ; une carte absente ou étrangère n'est jamais écrite (`errno` vaut `ENODEV` ou `EACCES`).

[`journal.c`](examples/ch15-libc/journal.c) ajoute une ligne à un fichier `journal` à chaque exécution, tient un compteur dans `runs`, et **fait tourner** le journal vers `journal.old` après cinq lignes. Exécuté six fois avec le même fichier de carte (`-M`), la sixième exécution a affiché :

```text
this is run 6; 261668 words are still free on the card

journal:
  run 6
journal.old:
  run 1
  run 2
  run 3
  run 4
  run 5
```

et exécuté sans aucune carte, `No memory card: the journal cannot be kept.` Un fichier ouvert vit en RAM et part sur la carte quand il est fermé, vidé ou rembobiné, alors fermez ce que vous avez écrit. Les tailles sont en mots (un caractère occupe un mot sur la carte). Les fichiers n'ont ni version, ni somme de contrôle, ni migration : cela reste votre travail, comme l'explique le [chapitre 13](13-data-tilemaps-and-saves.fr.md#concevoir-un-format-de-sauvegarde).

## Ce que ça coûte

Les programmes de [`examples/ch15-libc/cost/`](examples/ch15-libc/cost/) font la même petite chose de différentes façons. Les chiffres sont la taille du `.vbin` écrit par v32as (4 octets par mot), et le mot de RAM le plus haut qu'atteignent les globales (`--print-kept`) :

| Programme | ROM (mots) | RAM (mots) |
|---|---|---|
| en-têtes d'origine : `print_at`, pas de bibliothèque (`stock.c`) | 174 | 0 |
| `memcard.h` d'origine, un mot écrit (`memcard_raw.c`) | 140 | 21 |
| allocateur par arène, nu (`arena.c`) | 292 | 1 025 (sa réserve de 1 024 mots) |
| hébergé : `malloc` et `free`, rien d'autre (`malloc.c`) | 1 596 | 46 |
| hébergé : un fichier sur la carte (`card.c`) | 5 896 | 2 112 |
| hébergé : terminal et `puts` (`puts.c`) | 6 492 | 6 479 |
| hébergé : curses, une chaîne (`curses.c`) | 4 259 | 3 928 |
| hébergé : terminal et `printf( "%d" )` (`printf_int.c`) | 10 889 | 6 479 |
| hébergé : terminal et `printf( "%.2f" )` (`printf_float.c`) | 10 891 | 6 479 |

(`sizes.py` régénère une estimation à partir de l'assembleur ; la colonne ROM ici vient de v32as.) Les leçons : la suppression du code mort fonctionne, donc `malloc` seul fait 1 600 mots et les fichiers sur la carte 5 900 ; le **terminal** est le gros morceau, avec environ 6 500 mots de RAM pour ses tampons d'écran et l'écran sauvegardé du clavier à l'écran ; et `printf` coûte environ 4 400 mots de plus que `puts`, principalement la conversion exacte des flottants et le moteur de formatage, **que vous affichiez un flottant ou non**. Un utilitaire hébergé typique fait de 10 000 à 12 000 mots de ROM, environ 40 à 50 Ko d'une cartouche qui peut contenir 128 millions de mots : le coût n'est pas une question de place, mais de cycles et de RAM, comme le montre le tableau des cycles ci-dessus.

## Erreurs courantes

| Erreur | Ce qui se passe | Correction |
|---|---|---|
| `printf` sans `v32_stdio_terminal()` | aucune sortie | branchez d'abord le terminal (ou un point d'accroche) |
| Oublier `--hosted` à l'édition de liens de fichiers objets `-c` | références non définies à `printf` et compagnie | donnez-le aux deux étapes |
| Utiliser `itoa` ou `ftoa` dans un programme hébergé | `implicit declaration of 'itoa'` et une erreur d'édition de liens : le `<stdlib.h>` de la bibliothèque n'en a pas | `snprintf` |
| Mélanger le `malloc` d'origine (`misc.h`) et celui de la bibliothèque | deux allocateurs sur les mêmes mots | l'un des deux |
| Hypothèses sur `NULL` : du code écrit pour `NULL == -1` | une compilation hébergée a `NULL == 0` | écrivez `if( p )` ou comparez à `NULL` |
| `qsort` avec le `sizeof` d'un élément en octets | mauvais pas | la taille est en mots : 1 pour un scalaire ou un pointeur |
| `strtok` sur une chaîne littérale | une écriture en ROM : une erreur du processeur | copiez-la en RAM |
| Ne pas fermer un fichier sur la carte | rien n'est écrit | `fclose` (ou `fflush`) |
| Un écran de `printf` par trame dans un jeu | une grande part de la trame part dans le texte | `print_at`, ou `snprintf` une seule fois |
| S'attendre à avoir le terminal avec la bibliothèque v32nix | les variantes v32nix n'ont pas de terminal | la variante par défaut sur la console nue |

## Compilez et lancez

```sh
$ cd examples/ch15-libc
$ v32cc --hosted hello.c -o obj/hello.asm --rom-xml obj/hello.xml && ./Make.sh
BUILD SUCCESSFUL
$ v32sim -r --fast --max-frames=40 --console bin/hello.v32 </dev/null          # affiche l'écran texte
$ v32sim -r --fast --max-frames=30 --console -M card.memc --input='START@5-6' bin/journal.v32 </dev/null
$ v32sim -r --fast --max-frames=200 --input='RIGHT@30-34,A@90-91' --screenshot-at=140 --screenshot-file=obj/b-%d.png bin/bounce.v32 </dev/null
```

`journal.c` a besoin d'un fichier de carte : `python3 ../ch13-data/cardtool.py new card.memc` en crée un vide. `Make.sh` est réécrit pour chaque programme, donc compilez-les un par un. Nettoyez avec `rm -rf bin obj Make.sh Make.bat`.

---

← [14. Projets multi-fichiers et bibliothèques](14-multi-file-projects.fr.md) · [Index](README.fr.md) · [16. Remplacer le compilateur d'origine](16-replacing-the-stock-compiler.fr.md) →
