[English](14-multi-file-projects.md) | [Español](14-multi-file-projects.es.md) | **Français**

# 14. Projets multi-fichiers et bibliothèques

Un jeu qui tient dans un seul fichier cesse d'y tenir plus tôt qu'on ne le pense : le code de la manette, le code du texte et le code des sprites des chapitres [7](07-graphics.fr.md) et [8](08-input.fr.md) ont été copiés de programme en programme, et le [chapitre 10](10-tutorial-pong.fr.md) le disait honnêtement (« une copie est l'état honnête des choses pour l'instant »). Ce chapitre met fin à ce « pour l'instant ». Il montre comment v32cc construit un programme à partir de **plusieurs sources** : en compilant chacune en un **fichier objet** (`.v32o`), en regroupant des fichiers objets dans une **archive** (`.v32a`), en les **liant** en un seul fichier assembleur tout en **supprimant tout ce que le programme n'utilise pas**, et en laissant `make` recompiler exactement ce qui a changé grâce aux **fichiers de dépendances**. Il explique ce qu'est chacun de ces éléments sur cette machine (qui n'a ni octets, ni script d'édition de liens, ni système d'exploitation), ce que disent le compilateur et l'éditeur de liens quand vous vous trompez (chaque message ci-dessous est réel), où doivent se trouver les indications pour la cartouche, et ce que coûte la compilation séparée. Il se termine en transformant les en-têtes partagés des chapitres précédents en une vraie bibliothèque, **libgame**, et en construisant avec elle un petit jeu, **Catch**.

Il vous faut le [chapitre 4](04-the-build-pipeline.fr.md) (les indications, le XML et les scripts générés, l'organisation `src/` + `obj/` et le premier Makefile, sur lesquels ce chapitre s'appuie sans les répéter) et les utilitaires des chapitres [7](07-graphics.fr.md), [8](08-input.fr.md) et [10](10-tutorial-pong.fr.md) sous la forme où vous les avez rencontrés. Le projet se trouve dans [`examples/ch14-multifile/`](examples/ch14-multifile/README.fr.md) et les petits fichiers utilisés pour examiner les fichiers objets et les erreurs sont dans son dossier `demos/`. Chaque commande a été exécutée avec v32cc `20270101-release`. Rien ici n'a été assemblé ni empaqueté : le chapitre s'arrête au `.asm` lié, au texte du `Make.sh` généré et au XML, là où s'arrête le travail de v32cc.

## Sommaire

- [Les pièces du mécanisme](#les-pièces-du-mécanisme)
- [Ce qu'est une unité de traduction sur cette machine](#ce-quest-une-unité-de-traduction-sur-cette-machine)
- [En-têtes et gardes d'inclusion](#en-têtes-et-gardes-dinclusion)
- [static, extern et ce que voit l'éditeur de liens](#static-extern-et-ce-que-voit-léditeur-de-liens)
- [Ce qu'écrit -c : le fichier objet](#ce-quécrit--c--le-fichier-objet)
- [Archives](#archives)
- [L'édition de liens et la suppression du code mort](#lédition-de-liens-et-la-suppression-du-code-mort)
  - [Voir ce qui survit](#voir-ce-qui-survit)
  - [Avant et après, avec de vrais chiffres](#avant-et-après-avec-de-vrais-chiffres)
  - [Remplacer une fonction de bibliothèque](#remplacer-une-fonction-de-bibliothèque)
- [Erreurs d'édition de liens, reproduites](#erreurs-dédition-de-liens-reproduites)
- [L'ordre des fichiers objets et des archives](#lordre-des-fichiers-objets-et-des-archives)
- [Fichiers de dépendances](#fichiers-de-dépendances)
- [Où doivent se trouver les indications](#où-doivent-se-trouver-les-indications)
- [Options par fichier](#options-par-fichier)
- [Les en-têtes d'origine et la compilation séparée](#les-en-têtes-dorigine-et-la-compilation-séparée)
- [Le coût de la compilation séparée](#le-coût-de-la-compilation-séparée)
- [Une petite bibliothèque de jeu : libgame](#une-petite-bibliothèque-de-jeu--libgame)
  - [La conception](#la-conception)
  - [La bibliothèque](#la-bibliothèque)
  - [Le jeu](#le-jeu)
  - [La compilation](#la-compilation)
  - [Ce que l'édition de liens a gardé](#ce-que-lédition-de-liens-a-gardé)
- [Un Makefile de projet, et celui qui est généré](#un-makefile-de-projet-et-celui-qui-est-généré)
- [Erreurs courantes](#erreurs-courantes)
- [Idées pour aller plus loin](#idées-pour-aller-plus-loin)

## Les pièces du mécanisme

Le chapitre 4 a dessiné la chaîne qui va d'une source à une cartouche. Avec plusieurs sources, le début de la chaîne s'étoffe : chaque source devient un fichier objet, les fichiers objets d'une bibliothèque sont regroupés dans une archive, et l'**édition de liens** est une étape de `v32cc` lui-même (il n'y a pas de programme d'édition de liens séparé). Son résultat est un fichier assembleur ordinaire, que l'assembleur (`v32as`) et `packrom` prennent en charge exactement comme avant :

```mermaid
flowchart LR
    subgraph lib ["lib/ (la bibliothèque)"]
        l1["pad.c"] -->|"v32cc -c"| o1["pad.v32o"]
        l2["text.c"] -->|"v32cc -c"| o2["text.v32o"]
        l3["sprite.c"] -->|"v32cc -c"| o3["sprite.v32o"]
        l4["rng.c"] -->|"v32cc -c"| o4["rng.v32o"]
        o1 & o2 & o3 & o4 -->|"v32cc --archive"| a["libgame.v32a"]
    end
    subgraph game ["src/ (le jeu)"]
        s1["main.c"] -->|"v32cc -c"| p1["main.v32o"]
        s2["rules.c"] -->|"v32cc -c"| p2["rules.v32o"]
    end
    p1 & p2 & a --> link(["v32cc : l'édition de liens"])
    link --> asm["catch.asm"]
    link --> xml["catch.xml"]
    asm -->|"v32as"| vbin["catch.vbin"]
    vbin & xml --> pack(["packrom"])
    pack --> rom["catch.v32"]
```

L'édition de liens écrit l'assembleur **et** la définition de la ROM, parce que les indications dont elle a besoin sont stockées dans les fichiers objets ([plus bas](#où-doivent-se-trouver-les-indications)). Ce que lit et écrit chaque étape :

| Étape | Commande | Lit | Écrit |
|---|---|---|---|
| compilation | `v32cc -c a.c -o obj/a.v32o` | une source et ses en-têtes | un fichier objet : le code de chaque fonction, pas encore placé |
| archivage | `v32cc --archive -o libx.v32a a.v32o b.v32o` | des fichiers objets | une archive : les fichiers objets découpés en morceaux, avec un index |
| édition de liens | `v32cc main.v32o libx.v32a -o prog.asm` | des fichiers objets, des archives et des sources, dans n'importe quel mélange | l'assembleur du programme entier (et le XML avec `--rom-xml`) |
| assemblage | `v32as prog.asm` | l'assembleur | `prog.vbin` |

Les fichiers `.v32o` et `.v32a` n'existent que sur votre ordinateur, pendant la compilation. Aucun des deux n'atteint la cartouche : seul ce que garde l'édition de liens se trouve dans le `.asm`.

## Ce qu'est une unité de traduction sur cette machine

Une **unité de traduction** est un fichier source après que le préprocesseur y a collé chaque en-tête qu'il inclut : ce que le compilateur voit comme un seul morceau. Compiler une unité, c'est transformer ses fonctions en assembleur *sans connaître le reste du programme*. Dans la plupart des systèmes, cela se fait en laissant des trous qu'un éditeur de liens remplit avec des adresses.

Sur Vircon32, il y a moins à remplir qu'on pourrait le croire. Chaque adresse est une adresse de mot, les appels sont des `call LABEL`, et l'assembleur résout les étiquettes. Ce qu'une unité ne peut pas savoir, c'est *quelles* étiquettes existent, *où les variables globales se trouveront en RAM*, et *quelles fonctions feront seulement partie du programme*. Le générateur de code de v32cc n'écrit donc jamais d'étiquette ni d'adresse RAM définitive dans un fichier objet : il écrit un **marqueur** (l'octet 1, une lettre et un nom, l'octet 2) là où doit aller l'étiquette d'une fonction ou l'adresse d'une variable, et l'édition de liens remplace chaque marqueur par le vrai texte. C'est toute l'astuce, et c'est pourquoi l'édition de liens est peu coûteuse et peut être faite par le compilateur : [le fichier objet, plus bas](#ce-quécrit--c--le-fichier-objet), les montre.

Deux conséquences comptent pour un programmeur de jeux. D'abord, **une fonction est un enregistrement** dans le fichier objet, avec une liste des autres fonctions et variables auxquelles elle fait référence ; l'édition de liens parcourt ces listes à partir de `main`, et c'est ainsi que le code mort disparaît. Ensuite, tout ce qui détermine le *code* (`-D`, `-I`, le dialecte) est fixé quand l'unité est compilée, et tout ce qui détermine l'*organisation* du programme (où vont les données, quelle fonction est le point d'entrée) est décidé à l'édition de liens. [Options par fichier](#options-par-fichier) y revient.

## En-têtes et gardes d'inclusion

Une unité ne voit les fonctions des autres fichiers qu'au travers de **déclarations**. Un en-tête est l'endroit où vivent les déclarations, pour que chaque unité qui utilise `pad_read` voie la même :

```c
// pad.h
void pad_read( Pad* pad, int port );     // une déclaration : « une telle fonction existe quelque part »
```

```c
// pad.c
void pad_read( Pad* pad, int port )      // la définition : la fonction elle-même, dans un seul fichier
{
    ...
}
```

Deux règles assurent que cela fonctionne.

**Les déclarations dans l'en-tête, les définitions dans un seul `.c`.** Les en-têtes partagés des chapitres 8 à 11 (`pad.h`, `art.h`, `sfx.h`) mettent des *définitions* dans l'en-tête, ce qui convient pour un seul fichier source : rien d'autre ne les inclut. Cela fonctionne aussi, en l'occurrence, avec plusieurs, comme l'explique la section suivante, parce que les en-têtes d'origine sont écrits de la même façon. Pour une bibliothèque, il vous faut l'autre style : l'en-tête dit ce qu'offre le module et le fichier `.c` contient le code, pour que vous puissiez modifier le corps d'une fonction, recompiler un seul fichier et refaire l'édition de liens, au lieu de recompiler tout ce qui inclut l'en-tête.

**Chaque en-tête a une garde d'inclusion.** Un en-tête inclus deux fois dans une unité (parce que deux autres en-têtes l'incluent tous les deux) ne doit pas déclarer ses structures deux fois. [`demos/noguard.h`](examples/ch14-multifile/demos/noguard.h) déclare une structure sans garde, et [`demos/twice.c`](examples/ch14-multifile/demos/twice.c) l'inclut deux fois :

```text
$ v32cc demos/twice.c -o obj/x.asm
demos/noguard.h:4:8: error: redefinition of 'Point'
v32cc: error: parser finished with errors
```

Le remède, ce sont les trois lignes que vous avez vues dans chaque en-tête de cette série ([`demos/guard.h`](examples/ch14-multifile/demos/guard.h)) :

```c
#ifndef GUARD_H
#define GUARD_H
...
#endif
```

Le nom de la garde doit être propre au fichier : `LIBGAME_PAD_H`, et non `PAD_H`, dans une bibliothèque, pour qu'il ne rencontre pas un `PAD_H` appartenant au jeu.

> [!NOTE]
> Les en-têtes d'origine (`video.h`, `input.h`, ...) ont aussi des gardes, et **ne s'incluent pas les uns les autres** ([chapitre 5](05-c-on-vircon32.fr.md#les-en-têtes-dorigine-comme-api-de-la-console)) : un en-tête à vous qui utilise `select_texture` doit lui-même inclure `video.h`, ou être inclus après lui. Le `text.c` de la bibliothèque fait `#include "video.h"` pour cette raison, dans le fichier `.c`, et garde les en-têtes d'origine hors de `text.h`, qui n'a besoin que de `const char*`.

## static, extern et ce que voit l'éditeur de liens

Chaque nom au niveau du fichier est l'une de trois choses pour l'éditeur de liens :

| Dans le source | Visible des autres unités | Supprimé si rien ne l'utilise |
|---|---|---|
| `int f( void ) { ... }`, `int counter = 5;` | oui : une *définition* ; les autres unités la déclarent | oui |
| `extern int counter;`, `int f( void );` | c'est une *utilisation* : l'édition de liens cherche la définition ailleurs | |
| `static int f( void ) { ... }`, `static int hidden = 7;` | non : privé à cette unité ; une autre unité peut avoir le sien du même nom | oui |

`extern` (et une déclaration de fonction sans corps) dit « ceci existe, ailleurs ». `static` dit « ceci est à moi » : le fichier objet l'enregistre avec un `~` devant le nom (`~hidden`), et l'édition de liens garde séparés les noms locaux aux fichiers. [`demos/priv_a.c`](examples/ch14-multifile/demos/priv_a.c) et [`demos/priv_b.c`](examples/ch14-multifile/demos/priv_b.c) ont chacun une `static int step( void )`, avec des corps différents :

```sh
$ v32cc -c demos/priv_a.c -o obj/priv_a.v32o
$ v32cc -c demos/priv_b.c -o obj/priv_b.v32o
$ v32cc obj/priv_a.v32o obj/priv_b.v32o -o obj/priv.asm --print-kept
# v32cc symbols v1: kind,name,address,words,cfile,cline
F,step,@__function_step_s0,0,demos/priv_a.c,2
F,a_value,@__function_a_value,0,demos/priv_a.c,7
F,step,@__function_step_s1,0,demos/priv_b.c,4
F,main,@__function_main,0,demos/priv_b.c,9
# rodata-words 0
```

Aucun conflit : les deux `step` sont devenues `__function_step_s0` et `__function_step_s1` dans l'assembleur. Et un `static` est hors de portée des autres fichiers, même s'ils le déclarent :

```text
$ v32cc demos/hidden.c demos/util.c -o obj/x.asm
demos/hidden.c:2:12: error: undefined reference to 'hidden'
v32cc: error: linker finished with errors
```

(`demos/util.c` contient `static int hidden` ; `demos/hidden.c` dit `extern int hidden;`.) La règle empirique pour une bibliothèque, que suit [libgame](#la-conception) : **tout ce qui ne fait pas partie de l'interface du module est `static`** : les fonctions utilitaires, et surtout l'état propre du module (`rng_state` dans `rng.c`). Le jeu ne peut pas y accéder par accident, deux modules peuvent utiliser le même nom de fonction utilitaire, et `-Wall` vous signale une fonction statique que rien n'appelle (`warning: static function 'helper' is defined but not used [-Wunused-function]`).

> [!NOTE]
> Un en-tête peut aussi définir des fonctions et des variables, comme le font les en-têtes d'origine. Le fichier objet marque une telle définition avec l'indicateur `h`, et l'édition de liens n'en garde **qu'un** exemplaire, quel que soit le nombre d'unités qui la contenaient. C'est pourquoi `pad.h` du chapitre 8 peut être inclus par deux fichiers `.c` sans erreur de définition en double, et pourquoi le `video.h` d'origine peut être inclus partout. C'est une commodité de v32cc, pas du C standard (où ce serait un doublon) : une définition `static` dans un en-tête donne à chaque unité son propre exemplaire, une définition ordinaire donne au programme un exemplaire unique partagé, ce qui pour une *variable* est rarement ce que vous vouliez. Gardez vos propres données dans un seul fichier `.c`.

## Ce qu'écrit -c : le fichier objet

`-c` compile chaque source en un fichier objet et s'arrête là. Regardons-en un vrai : [`demos/util.c`](examples/ch14-multifile/demos/util.c) contient trois petites fonctions et quelques données (`counter`, une variable `static` `hidden`, une table `const`), et [`demos/use.c`](examples/ch14-multifile/demos/use.c) appelle deux des trois :

```sh
$ v32cc -c demos/util.c -o obj/util.v32o
$ v32cc -c demos/use.c  -o obj/use.v32o
$ cat -v obj/util.v32o | sed -n 1,30p
V32O 1
var counter - 1 2 0 1 1 demos/util.c
size 1
i 0 5
var ~hidden s 1 3 0 1 1 demos/util.c
size 1
i 0 7
var table c 3 4 0 1 3 demos/util.c
size 3
i 0 10
i 1 20
i 2 30
func util_add e 6 1 159 demos/util.c
ref ~hidden
^AFutil_add^B:
  push BP
  mov BP, SP
  mov R0, [BP+2]
  mov R1, [BP+3]
  iadd R0, R1
  mov R1, [^AM~hidden^B]
  iadd R0, R1
.return:
  mov SP, BP
  pop BP
  ret


func util_next e 11 1 147 demos/util.c
ref counter
```

(`cat -v` rend visibles les deux octets de marqueur sous la forme `^A` et `^B` ; le fichier est du texte, de l'ASCII avec ces deux octets.) Le format est décrit dans [OBJECT-FORMAT.md](https://github.com/wedge1020/v32cc/blob/main/docs/OBJECT-FORMAT.md) du projet ; les parties qui comptent :

- **Un enregistrement par définition** : `var` pour une globale, `func` pour une fonction (et aussi `str` pour les chaînes littérales). Une ligne `func` donne le nom, ses **indicateurs**, la ligne du source, le nombre de choses auxquelles elle fait référence, et le nombre d'octets de code qui suivent.
- **Les indicateurs** sont des lettres : `s` statique (et le nom commence par `~`), `c` donnée constante (elle vivra en ROM), `h` défini dans un en-tête, `e` écrit dans la syntaxe étendue (nécessite `v32as` ; un fichier objet sans lui se lie dans l'un ou l'autre dialecte). `-` signifie aucun.
- **Les lignes `ref`** sont les dépendances de la fonction : `util_add` fait référence à `~hidden`, `util_next` à `counter`. C'est ce que suit l'édition de liens à partir de `main`.
- **Les marqueurs** : `^AFutil_add^B:` signifie « l'étiquette de la fonction `util_add`, quel que soit le nom que lui donnera l'édition de liens » (le `F`), et `^AM~hidden^B` signifie « l'adresse RAM de `hidden` » (le `M`). Le code est par ailleurs définitif.
- Les étiquettes locales (`.return:`) sont des étiquettes locales de v32as et n'ont pas besoin de marqueur.
- Les **valeurs initiales** des globales sont enregistrées (`i 0 5` : le mot 0 vaut 5), et l'édition de liens les transforme en code de démarrage.

Le site d'appel dans `use.o` montre la même idée du côté de l'appelant :

```sh
$ cat -v obj/use.v32o | sed -n 1,12p
V32O 1
func main e 5 2 239 demos/use.c
ref util_add
ref util_next
^AFmain^B:
  push BP
  mov BP, SP
  isub SP, 3
  mov R0, 1
  mov [SP], R0
  mov R0, 2
```

`main` fait référence à `util_add` et `util_next`, que `use.c` a seulement *déclarées*. Le fichier objet ne contient pas leur code et n'a aucune idée de l'endroit où elles se trouvent, et la compilation n'avait besoin ni de l'un ni de l'autre.

> [!IMPORTANT]
> Les fichiers objets sont liés au compilateur qui les a écrits (`V32O 1`, aucune promesse de compatibilité) : recompilez tous les fichiers objets après une mise à jour de v32cc. Un fichier objet **étendu** ne peut pas être lié dans un programme `--standard`, avec une ligne d'erreur par fonction, dont la première est `demos/use.c:5: error: 'main' was compiled with the enhanced assembler syntax; recompile it with --standard` : compilez avec le même `--standard` aux deux étapes.

## Archives

Une archive est une bibliothèque en un seul fichier : `--archive` regroupe les fichiers objets que vous nommez dans un `.v32a`, avec un **index** des noms qu'ils définissent, pour que l'édition de liens puisse ne prendre que la partie dont elle a besoin :

```sh
$ v32cc --archive -o obj/libutil.v32a obj/util.v32o
$ sed -n 1,14p obj/libutil.v32a
V32A 2
members 5
m 0000000318 0000000061 obj/util.v32o:0
m 0000000407 0000000270 obj/util.v32o:1
m 0000000704 0000000074 obj/util.v32o:2
m 0000000806 0000000210 obj/util.v32o:3
m 0000001044 0000000218 obj/util.v32o:4
symbols 5
s 0 counter
s 1 util_add
s 2 table
s 3 util_next
s 4 util_unused
member 61 obj/util.v32o:0
```

`util.v32o` était **un seul** fichier objet, et l'archive le contient sous forme de **cinq membres**. `--archive` découpe d'abord chaque fichier objet en **morceaux qui peuvent être liés seuls** : ici un morceau par fonction et par globale, et le `static hidden` reste avec `util_add`, parce que cette fonction y fait référence par son nom local au fichier et que les deux ne peuvent pas être séparés. Ensuite, l'index indique quel morceau définit quel symbole. La conséquence est la raison d'utiliser des archives : un programme qui appelle une fonction d'une bibliothèque obtient **cette fonction et ce dont elle a besoin**, pas tout le fichier objet.

À l'édition de liens, un membre n'est utilisé que s'**il définit quelque chose dont on a besoin** et que rien ne le définit encore ; l'utiliser peut rendre d'autres membres nécessaires. `-v` nomme chaque membre que l'édition de liens a pris :

```sh
$ v32cc -v obj/use.v32o obj/libutil.v32a -o obj/use.asm
member obj/libutil.v32a(obj/util.v32o:1): 270
member obj/libutil.v32a(obj/util.v32o:3): 210
member obj/libutil.v32a(obj/util.v32o:0): 61
```

Les trois membres pris sont `util_add` (avec `hidden`), `util_next` et `counter` ; `util_unused` et la table n'ont pas été pris. Les membres dont on n'a pas besoin ne coûtent rien, et un membre inutile peut même définir un nom que le programme définit lui-même : l'archive n'est pas consultée pour ce nom.

Une archive de toute la bibliothèque du jeu est tout aussi simple, et c'est ce que fait le [Makefile](#un-makefile-de-projet-et-celui-qui-est-généré) : `v32cc --archive -o obj/libgame.v32a obj/lib/pad.v32o obj/lib/rng.v32o obj/lib/sprite.v32o obj/lib/text.v32o`.

> [!WARNING]
> Jusqu'à `20261129-dev`, `--archive` s'arrêtait sur un fichier objet qui portait une indication `#texture` ou `#sound` (`v32cc: error: obj/libhint.v32o: unknown record in object`) ; depuis `20261203-dev`, il l'archive, et une édition de liens de l'archive liste la texture ou le son dans la définition de la ROM. Que cela fonctionne n'en fait pas une bonne idée : **les sources d'une bibliothèque ne portent pas d'indications pour la cartouche** ([plus bas](#où-doivent-se-trouver-les-indications)). Une archive ne transmet pas `#title` ni `#version` (seul un fichier objet donné à l'édition de liens le fait).

## L'édition de liens et la suppression du code mort

L'édition de liens, c'est `v32cc` exécuté sur des fichiers objets, des archives et des sources dans n'importe quel mélange (il compile un `.c` qu'on lui donne, prend un `.v32o` tel quel, et reconnaît une archive à son contenu). Elle fait quatre choses :

1. **Elle commence à `main`** (ou à la fonction nommée par `-e`) et suit les lignes `ref` : chaque fonction et chaque variable atteinte est *gardée*.
2. **Elle tire des membres des archives** quand quelque chose de gardé fait référence à un nom qui n'est pas encore défini.
3. **Elle place** ce qu'elle a gardé : les fonctions dans l'ordre des entrées, les globales en RAM à partir de l'adresse 1 (l'adresse 0 reste le pointeur nul), les données constantes en ROM, et elle écrit le code de démarrage qui donne aux globales leurs valeurs initiales.
4. **Elle écrit un fichier assembleur**, et avec `--rom-xml`, la définition.

Tout ce qui n'est pas atteint n'est tout simplement pas écrit. Comparez ce dont est fait le programme de `demos/use.c` avec et sans cette règle. `-k '*'` garde toutes les définitions, ce que fait un compilateur qui ne supprime pas le code mort (le `compile` d'origine, [chapitre 16](16-replacing-the-stock-compiler.fr.md)) :

```sh
$ v32cc obj/use.v32o obj/libutil.v32a -o obj/use.asm --print-kept
# v32cc symbols v1: kind,name,address,words,cfile,cline
F,main,@__function_main,0,demos/use.c,5
F,util_add,@__function_util_add,0,demos/util.c,6
F,util_next,@__function_util_next,0,demos/util.c,11
V,hidden,1,1,demos/util.c,3
V,counter,2,1,demos/util.c,2
# rodata-words 0
$ v32cc obj/use.v32o obj/libutil.v32a -k '*' -o obj/use_all.asm --print-kept
...
F,util_unused,@__function_util_unused,0,demos/util.c,16
...
R,table,@rodata+0,3,demos/util.c,4
# rodata-words 3
$ wc -l obj/use.asm obj/use_all.asm
  68 obj/use.asm
  84 obj/use_all.asm
```

16 lignes, une fonction et une table de trois mots en ROM : c'est `util_unused` et la table qu'elle lit. Le même programme construit **à partir des sources** (`v32cc demos/use.c demos/util.c`) supprime le même code. La suppression du code mort est une propriété de l'édition de liens, pas des archives ; ce qu'apportent les archives, c'est que le code inutilisé n'a même jamais été *lu*.

> [!NOTE]
> Lier des fichiers objets donne le même programme que compiler les sources ensemble : pour le jeu Catch ci-dessous, les deux fichiers assembleur ont le même nombre de lignes (1534), et ne diffèrent que par l'ordre des fonctions et par les nombres à l'intérieur des étiquettes locales générées (`.if_14_end` contre `.if_5_end`).

### Voir ce qui survit

| Option | Effet |
|---|---|
| `--print-kept` | après l'édition de liens, liste sur la sortie standard les fonctions (`F`, avec l'étiquette), les variables (`V`, avec l'adresse RAM) et les données en ROM (`R`) qui ont survécu : ce dont est fait le programme |
| `-k name` | garder une définition même si rien ne l'atteint (comme `__attribute__((used))` sur elle) |
| `-k 'PREFIX*'` | garder toutes les définitions qui commencent par le préfixe ; mettez-le entre guillemets pour que le shell ne le développe pas. Un préfixe qui ne correspond à rien est une erreur : `v32cc: error: cannot keep 'nothing_*': no definition starts with that prefix` |
| `--keep-data` | garder toutes les variables globales, même celles non référencées (les fonctions sont toujours supprimées) |
| `-e name` | la fonction d'entrée, au lieu de `main` |
| `--allow-undefined` | laisser l'édition de liens se terminer quand un nom n'est pas défini : elle écrit quand même l'étiquette et l'étape d'assemblage doit la fournir (pour du code lié avec de l'assembleur écrit à la main) |

Il vous faut `-k` quand quelque chose est atteint d'une façon que l'édition de liens ne peut pas voir : une fonction que **seul de l'assembleur en ligne** appelle, ou une que le débogueur appellera par son nom. Une fonction dont vous stockez l'adresse dans une table (`int (*handlers[ 2 ])( void ) = { on_hit, on_miss };`) est atteinte : la référence est dans le fichier objet. Une fonction que seul un `asm` en ligne appelle (`call __function_only_asm`) ne l'est pas : l'édition de liens ne lit pas le texte assembleur, il lui faut donc `-k only_asm`.

### Avant et après, avec de vrais chiffres

Un test réaliste de la règle : lier la bibliothèque de jeu, dont les quatre modules ont 18 fonctions, à des programmes qui en utilisent des fractions très différentes. [`demos/tiny.c`](examples/ch14-multifile/demos/tiny.c) appelle une seule fonction (`text_centered`) ; Catch ([plus bas](#le-jeu)) en utilise la plus grande partie. Chaque programme est lié deux fois, normalement et avec `-k '*'` (rien de supprimé), et l'assembleur généré est mesuré : les *lignes* avec `wc -l`, les *instructions* comme les lignes qui commencent par deux espaces et un mnémonique (les trois ou quatre lignes de données `string` ne sont pas comptées), et les fonctions que l'édition de liens a gardées, réparties selon leur provenance (d'après `--print-kept`) :

| Programme | Édition de liens | Lignes | Instructions | fonctions de la bibliothèque | fonctions des en-têtes d'origine |
|---|---|---|---|---|---|
| `tiny.c` | rien de supprimé (`-k '*'`) | 2450 | 2011 | 18 | 80 |
| `tiny.c` | normale | **203** | **157** | 3 | 6 |
| Catch | rien de supprimé (`-k '*'`) | 3199 | 2633 | 19 | 105 |
| Catch | normale | **1534** | **1306** | 16 | 29 |

`tiny.c` tire 3 des 18 fonctions de la bibliothèque (`text_centered`, et les deux qu'elle appelle) et, avec elles, six fonctions des en-têtes d'origine (`select_texture`, `select_region`, `set_drawing_scale`, `draw_region_zoomed_at`, `strlen`, et le `end_frame` que le programme appelle lui-même) : **environ 8 pour cent de l'assembleur** qu'il aurait sans suppression. Catch utilise 15 des 18 (`pad_repeat`, `pad_released` et `sprite_draw_tinted` ne sont pas appelées ; la 16e est le `clamp` de l'en-tête) et en garde environ la moitié. Le chiffre à retenir est le premier : **un programme paie pour les fonctions qu'il appelle, pour ce qu'elles appellent, et pour rien d'autre**. Une bibliothèque peut offrir trente fonctions sans rien coûter aux jeux qui en utilisent trois. (Le `compile` d'origine écrit tout, c'est pourquoi son assembleur est plus gros ; le chiffre dans le USAGE du projet est 996 contre 772 octets pour un petit programme.)

La même suppression s'applique aux **données** : `table` ci-dessus faisait trois mots de ROM, et la variable `static` non référencée aurait été en RAM ; `--keep-data` est pour le cas où vous voulez quand même les variables, pour qu'un débogueur les trouve.

### Remplacer une fonction de bibliothèque

Comme un membre n'est pris que lorsqu'un nom est encore *non défini*, un programme qui définit lui-même le nom ne tire jamais la version de la bibliothèque : c'est ainsi qu'une bibliothèque fournit des comportements par défaut remplaçables. [`demos/replace.c`](examples/ch14-multifile/demos/replace.c) définit son propre `pad_repeat` et se lie avec l'archive :

```sh
$ v32cc -I lib demos/replace.c obj/libgame.v32a -o obj/replace.asm --print-kept | grep pad_
F,pad_repeat,@__function_pad_repeat,0,demos/replace.c,5
F,pad_read,@__function_pad_read,0,lib/pad.c,5
```

`pad_repeat` est celle du programme, `pad_read` celle de la bibliothèque. Cela ne fonctionne que pour des noms qui sont des **morceaux séparés** de l'archive. Dans `rng.c`, `rng_seed` et `rng_next` utilisent toutes deux le `rng_state` local au fichier, elles forment donc un seul morceau ; un programme qui définit son propre `rng_next` et appelle `rng_seed` tire ce morceau et obtient une erreur (le morceau est pris en entier, [`demos/replace_rng.c`](examples/ch14-multifile/demos/replace_rng.c)) : `lib/rng.c:12: error: duplicate definition of 'rng_next' (first defined in demos/replace_rng.c:5)`. Si vous voulez qu'une fonction soit remplaçable, donnez-lui un fichier à elle, ou un fichier qui ne partage aucun `static` avec les autres.

## Erreurs d'édition de liens, reproduites

Les mêmes quatre ou cinq erreurs expliquent presque toutes les éditions de liens ratées. Chacune vient de `demos/` (`util.c` et `use.c` ci-dessus, `util_copy.c` est de nouveau `util.c`).

**Une référence non définie** : une fonction a été déclarée, appelée, et jamais définie dans quoi que ce soit sur la ligne de commande (oubli de lister une source, ou de donner l'archive). Une ligne par utilisation, nommant le fichier et la ligne **de la déclaration ou de l'appel** :

```text
$ v32cc demos/use.c -o obj/x.asm
demos/use.c:2:5: error: undefined reference to 'util_add'
demos/use.c:3:5: error: undefined reference to 'util_next'
v32cc: error: linker finished with errors
```

**Pas de `main`** :

```text
$ v32cc demos/util.c -o obj/x.asm
v32cc: error: undefined reference to entry function 'main'
```

**Une définition en double** : deux entrées définissent le même nom. L'erreur nomme la seconde et indique où se trouve la première. À partir de deux sources, la position est `file:line:column` ; à partir de deux fichiers objets, `file:line` :

```text
$ v32cc demos/use.c demos/util.c demos/util_copy.c -o obj/x.asm
demos/util_copy.c:2:5: error: duplicate definition of 'counter' (first defined in demos/util.c:2)
demos/util_copy.c:4:11: error: duplicate definition of 'table' (first defined in demos/util.c:4)
demos/util_copy.c:6:5: error: duplicate definition of 'util_add' (first defined in demos/util.c:6)
demos/util_copy.c:11:5: error: duplicate definition of 'util_next' (first defined in demos/util.c:11)
demos/util_copy.c:16:5: error: duplicate definition of 'util_unused' (first defined in demos/util.c:16)
v32cc: error: linker finished with errors
$ v32cc obj/use.v32o obj/util.v32o obj/util_copy.v32o -o obj/x.asm
demos/util_copy.c:2: error: duplicate definition of 'counter' (first defined in demos/util.c:2)
...
```

Les deux mêmes fichiers ne posent aucun problème quand le second est dans une **archive** : `v32cc obj/use.v32o obj/util.v32o obj/libcopy.v32a` se lie, parce que rien n'a eu besoin d'un membre de l'archive. (C'est aussi ainsi qu'un doublon reste caché jusqu'au jour où quelque chose en a besoin.)

**Utiliser une fonction comme une donnée, ou l'inverse** : [`demos/calldata.c`](examples/ch14-multifile/demos/calldata.c) déclare `int counter( void );` alors que `util.c` contient la variable `counter` :

```text
$ v32cc demos/calldata.c demos/util.c -o obj/x.asm
demos/calldata.c:4:5: error: 'counter' is used as a function in 'main' but is defined as data
v32cc: error: code generation finished with errors
```

**Une table en lecture seule déclarée modifiable**, avec `--standard` (la syntaxe par défaut peut lire la ROM et la RAM indifféremment, l'assembleur d'origine ne le peut pas, donc c'est avec `--standard` que la déclaration doit être exacte). [`demos/constmix.c`](examples/ch14-multifile/demos/constmix.c) dit `extern int table[ 3 ];` pour la table `const` :

```text
$ v32cc --standard -c demos/constmix.c -o obj/cm.v32o
$ v32cc --standard -c demos/util.c -o obj/us.v32o
$ v32cc --standard obj/cm.v32o obj/us.v32o -o obj/x.asm
demos/constmix.c:4: error: 'table' is read-only data but 'main' treats it as writable (declare it const there too)
v32cc: error: code generation finished with errors
```

Mettez la déclaration, `extern const int table[ 3 ];`, dans l'**en-tête**, pour qu'il n'y en ait qu'une.

Ce que l'éditeur de liens ne vérifie **pas**, et que vous devez vérifier :

- **Le type ou les paramètres d'une fonction.** [`demos/mismatch.c`](examples/ch14-multifile/demos/mismatch.c) déclare `int util_add( int a );` pour une fonction qui prend deux paramètres, et l'appelle avec un seul :

  ```text
  $ v32cc demos/mismatch.c demos/util.c -o obj/x.asm && echo linked
  linked
  ```

  Le compilateur a vérifié l'appel par rapport à la mauvaise déclaration, le fichier objet disait seulement « fait référence à `util_add` », et la fonction lit un second paramètre que personne n'a écrit. C'est pourquoi chaque déclaration vit dans **un en-tête que le fichier qui définit la fonction inclut aussi** : le compilateur compare alors la définition avec elle, au seul endroit où il le peut.
- **Les options avec lesquelles deux fichiers objets ont été compilés.** `--null`, `--hosted` et `-D` ne sont pas enregistrés pour vérification : un fichier objet compilé avec `--null 0` se lie sans un mot dans un programme compilé avec la valeur par défaut (`NULL` vaut -1). Donnez les mêmes options à chaque compilation d'un projet. Le dialecte est la seule exception, comme montré plus haut.

## L'ordre des fichiers objets et des archives

Contrairement à beaucoup de systèmes, **l'ordre ne décide pas des définitions trouvées** : un symbole dont un fichier objet a besoin est trouvé dans une archive où qu'elle soit sur la ligne de commande, avant ou après. `v32cc libutil.v32a use.v32o` et `v32cc use.v32o libutil.v32a` écrivent le même assembleur. (Les notes du projet le disent exactement : l'ordre ne compte que pour l'organisation de la RAM.)

Ce que l'ordre change, c'est l'**organisation** et la **première définition**. Les fichiers objets sont placés dans l'ordre donné, donc les adresses des globales le suivent. [`demos/glob_a.c`](examples/ch14-multifile/demos/glob_a.c) définit `a_score` et [`demos/glob_b.c`](examples/ch14-multifile/demos/glob_b.c) définit `b_lives` et `main` :

```sh
$ v32cc obj/glob_a.v32o obj/glob_b.v32o -o obj/ab.asm --print-kept | grep '^V'
V,a_score,1,1,demos/glob_a.c,2
V,b_lives,2,1,demos/glob_b.c,3
$ v32cc obj/glob_b.v32o obj/glob_a.v32o -o obj/ba.asm --print-kept | grep '^V'
V,b_lives,1,1,demos/glob_b.c,3
V,a_score,2,1,demos/glob_a.c,2
```

Le même programme (les deux fichiers ont 44 lignes) ; seuls les adresses et l'ordre des fonctions diffèrent. Cela compte de trois petites façons : un programme qui **lit la mémoire à une adresse fixe** est faux quel que soit l'ordre qu'il supposait (ne le faites pas) ; une **définition en double** est signalée sur l'entrée la plus tardive (`first defined in` nomme la plus ancienne) ; et quand deux entrées portent un `#title`, **la dernière sur la ligne de commande l'emporte** ([plus bas](#où-doivent-se-trouver-les-indications)). Gardez un ordre fixe dans le Makefile (les fichiers objets du jeu, puis les archives) et l'assembleur sera le même d'une exécution à l'autre.

## Fichiers de dépendances

Un Makefile doit savoir que `rules.v32o` dépend non seulement de `rules.c` mais de chaque en-tête que le fichier inclut, y compris les en-têtes des en-têtes. Écrire cette liste à la main, c'est ainsi que les compilations deviennent périmées. Le compilateur l'écrit pour vous :

| Option | Effet |
|---|---|
| `-MD` | écrire aussi une règle Make, dans un fichier nommé comme la sortie avec `.d` (`main.v32o` donne `main.d`), qui liste la source et **chaque fichier lu**, y compris les en-têtes d'origine du compilateur |
| `-MMD` | la même chose, **sans** les fichiers des répertoires d'inclusion propres au compilateur : ce que vous voulez généralement |
| `-MF file` | le nom du fichier de dépendances (obligatoire quand on lit l'entrée standard ou qu'on écrit sur la sortie standard) |
| `-MT target` | la cible nommée dans la règle, au lieu du fichier de sortie |

(`-MP`, qu'ont certains compilateurs pour écrire une règle factice pour chaque en-tête, n'est **pas** reconnu : `v32cc: error: unrecognized command line option '-MP'`.) Pour `src/main.c` de Catch :

```sh
$ v32cc -I lib -c -MD src/main.c -o md/main.v32o
$ cat md/main.d
md/main.v32o: src/main.c /home/claude/b/v32cc/inc/vircon32/time.h src/cartridge.h \
  src/rules.h lib/libgame.h lib/util.h lib/pad.h lib/text.h lib/sprite.h \
  lib/rng.h
$ v32cc -I lib -c -MMD src/main.c -o md/main2.v32o
$ cat md/main2.d
md/main2.v32o: src/main.c src/cartridge.h src/rules.h lib/libgame.h lib/util.h \
  lib/pad.h lib/text.h lib/sprite.h lib/rng.h
```

(Le chemin absolu est celui où votre v32cc garde ses en-têtes.) Le fichier *est* un fragment de Makefile : une règle avec le fichier objet comme cible et tout ce à partir de quoi il a été fait comme prérequis, sans recette. `-include md/main.d` dans un Makefile ajoute ces prérequis à la règle que le Makefile a déjà par motif (`obj/%.v32o: src/%.c`), et le premier `make` après la modification d'un en-tête recompile alors exactement les fichiers objets qui l'incluent.

À l'**édition de liens**, `-MD` et `-MMD` écrivent un fichier pour le `.asm`, nommant les fichiers objets et les archives donnés : `obj/catch.asm: obj/main.v32o obj/rules.v32o obj/libgame.v32a`, de sorte qu'un fichier objet ou une archive modifiés déclenchent une nouvelle édition de liens. Deux détails ont posé problème lors de l'écriture du Makefile de ce chapitre :

- **Le fichier de l'édition de liens est nommé d'après sa sortie.** `-o obj/catch.asm` écrit `obj/catch.d` ; si le jeu a aussi une source `catch.c`, le fichier de son objet est `obj/catch.d` lui aussi, et l'un écrase l'autre sans avertissement. Nommez le fichier de l'édition de liens avec `-MF` : `-MMD -MF obj/catch.link.d`. (Le jeu de l'exemple est `rules.c` et `main.c` et n'entre pas en conflit ; le `-MF` est là pour que cela n'arrive jamais.)
- **Un en-tête supprimé** qu'un ancien fichier `.d` nomme encore arrête `make` avec « no rule to make target » (il n'y a pas de `-MP`). Faites `make clean` et recompilez, ou ajoutez une règle `%.h: ;`.

Voici l'effet, avec le vrai Makefile, après une compilation complète : chaque `touch` est suivi de `make obj/catch.asm`, et le tableau montre ce qui s'est exécuté (chaque étape se termine aussi par l'édition de liens, qui n'est pas répétée) :

| Vous touchez | Recompilés | Réarchivé |
|---|---|---|
| `lib/rng.c` | `rng.v32o` | oui |
| `lib/pad.h` (inclus par `libgame.h`, donc aussi par le jeu) | `main.v32o`, `rules.v32o`, `pad.v32o` | oui |
| `src/cartridge.h` (les indications) | `main.v32o`, `rules.v32o` | non |
| `lib/util.h` (utilitaires `static inline` ; `pad.c` ne l'inclut pas) | `main.v32o`, `rules.v32o` | non |
| `assets/sheet.png` | rien : seulement `png2vircon` et `packrom` | non |

## Où doivent se trouver les indications

Le [chapitre 4](04-the-build-pipeline.fr.md#les-quatre-indications-de-cartouche) a donné la règle pour une compilation : écrivez les indications une seule fois, dans un seul en-tête, et incluez-le depuis chaque source qui utilise une macro d'indication. Avec la compilation séparée, cela devient une règle de conception, parce que **chaque fichier objet porte les indications que son unité a vues** : les premières lignes de `main.v32o` de Catch sont

```text
$ head -8 obj/main.v32o
V32O 1
title Catch
version 1.0
texture ../assets/sheet.png
from /.../assets/sheet.png
sound ../assets/catch.wav
from /.../assets/catch.wav
func make_gray he 57 0 207 /.../inc/vircon32/video.h
```

(`from` est l'endroit où le fichier a été trouvé, pour qu'une édition de liens lancée depuis un autre dossier convertisse quand même la bonne image.) L'édition de liens lit ces lignes dans chaque fichier objet et les fusionne dans le XML :

- **N'importe quelle unité peut porter les indications.** Il n'y a pas de « fichier principal » pour elles : les sources, les fichiers objets et l'édition de liens finale contribuent tous, et l'édition de liens écrit la définition. Le `cartridge.h` de l'exemple est inclus par `main.c` et `rules.c`, donc les *deux* fichiers objets portent les mêmes lignes, et le XML a une texture et un son, pas deux : le même chemin désigne le même fichier (la correspondance se fait sur le chemin tel qu'il est écrit, comme au chapitre 4).
- **Les textures et les sons sont numérotés par unité.** Chaque unité attribue des index à partir de 0 dans l'ordre où elle rencontre les indications, et l'*édition de liens* ajoute les nouveaux fichiers à sa liste dans l'ordre où elle les rencontre à travers les fichiers objets. Les deux ne concordent que si **chaque unité voit les mêmes indications dans le même ordre**, ce que garantit un en-tête partagé. Deux unités qui listent les deux mêmes textures dans l'ordre inverse se lient sans un mot (`x.c` liste `a.png` puis `b.png` et `y.c` les liste dans l'autre sens ; la liste de l'édition de liens est `a.vtex`, `b.vtex`, donc les numéros de `y.c` sont faux) et l'une d'elles dessine la mauvaise image.
- **Deux titres : le dernier l'emporte, avec un avertissement.** Le type est `rom-hint`, et le « dernier » est déterminé par la ligne de commande, puisque les fichiers objets sont lus dans l'ordre. [`demos/retitle.c`](examples/ch14-multifile/demos/retitle.c) dit `#title "Catch 2"` et `#version 2.0` :

  ```text
  $ v32cc -c demos/retitle.c -o obj/retitle.v32o
  $ v32cc obj/main.v32o obj/rules.v32o obj/retitle.v32o obj/libgame.v32a -o obj/r.asm --rom-xml obj/r.xml --no-build-scripts
  v32cc: warning: obj/retitle.v32o: #title "Catch 2" replaces the earlier "Catch" [-Wrom-hint]
  v32cc: warning: obj/retitle.v32o: #version "2.0" replaces the earlier "1.0" [-Wrom-hint]
  $ grep '<rom ' obj/r.xml
      <rom type="cartridge" title="Catch 2" version="2.0" />
  ```

  Donné en premier, `retitle.v32o` perd (les avertissements nomment alors `obj/main.v32o`). Avec des sources, les avertissements nomment le fichier, la ligne et la colonne, comme au chapitre 4 : `demos/retitle.c:2:2: warning: #title "Catch 2" replaces the earlier "Catch" [-Wrom-hint]`. Une unité qui répète le même titre n'est pas une erreur ; deux titres *différents* donnent l'avertissement.
- **Aucune indication** : une édition de liens qui n'en voit aucune écrit `title="t" version="1.0"` pour `-o obj/t.asm` : le nom de la sortie, et la version par défaut.
- **Une bibliothèque ne doit pas en porter.** Un module qui contient un `#texture`, comme [`demos/libhint.c`](examples/ch14-multifile/demos/libhint.c), ne s'archive que depuis `20261203-dev` ([la remarque ci-dessus](#archives)), et, pire, il fait que *chaque* cartouche qui le lie contient cette image, numérotée de la façon dont l'en-tête du jeu se trouve la numéroter. La conception qui évite tout cela : le **jeu** possède la cartouche (son `cartridge.h` contient toutes les indications), et la bibliothèque demande des identifiants. `sheet_init( &sheet, TEX_SHEET, ... )` prend la texture en argument ; `text.c` dessine avec la police du BIOS (texture -1) et n'a besoin d'aucune texture.

## Options par fichier

Les deux étapes prennent des options différentes, et une option donnée à la mauvaise n'est pas une erreur, elle est simplement ignorée :

| Option | À donner à | Pourquoi |
|---|---|---|
| `-I`, `-D`, `-U` | chaque compilation (`-c`) | elles changent la façon dont une source est lue |
| `--hosted`, `--freestanding`, `--null`, `--standard` | chaque compilation ; `--hosted` et `--standard` de nouveau à l'édition de liens | elles changent le code, les en-têtes ou le dialecte ; `--hosted` ajoute aussi la bibliothèque C à l'édition de liens |
| `-g`, `--emit-hints`, `-O1`..`-O3` | les deux | les marqueurs de débogage et les indications pour l'optimiseur sont écrits par la compilation et conservés (ou, pour `-g`, abandonnés !) par l'édition de liens |
| `-b`, `-e`, `-k`, `--keep-data`, `--data-base`, `--allow-undefined`, `--print-kept` | l'édition de liens | elles décident de ce qu'est le programme |
| `--rom-xml`, `--build-scripts`, `--assembler` | l'édition de liens | c'est l'édition de liens qui écrit la définition |
| `-Wall`, `-Werror`, `-w` | la compilation | les avertissements viennent de la lecture de la source |

Un `-D` à l'édition de liens ne fait rien. Le `rules.c` de Catch a un `#ifndef STAR_SPEED` autour de sa valeur par défaut, donc :

```sh
$ v32cc -Wall -I lib -DSTAR_SPEED=5 -c src/rules.c -o obj/rules.v32o
$ v32cc -MMD -MF obj/catch.link.d obj/main.v32o obj/rules.v32o obj/libgame.v32a -o obj/catch5.asm ...
$ diff obj/catch.asm obj/catch5.asm
638c638
<   iadd R1, 3
---
>   iadd R1, 5
```

La seule différence entre les deux programmes est cette ligne. Donner `-DSTAR_SPEED=5` à l'édition de liens à la place produit un assembleur identique à l'original. C'est aussi pourquoi une option **par fichier** est naturelle : c'est un drapeau d'une commande `-c`, et dans un Makefile une variable spécifique à une cible (`obj/rules.v32o: CFLAGS += -DSTAR_SPEED=5`) ne la met que sur une unité. Un drapeau qui va à *toutes* va dans `CFLAGS`, comme le fait le `make DEFS=-DSTAR_SPEED=5` de l'exemple. Make ne peut pas voir qu'une option a changé, donc après en avoir changé une, faites `make clean`.

Deux points de plus :

- Avec **`-g`**, donnez l'option à la compilation *et* à l'édition de liens : `-c -g` enregistre les informations de ligne dans le fichier objet, et une édition de liens sans `-g` les jette ([chapitre 17](17-debugging.fr.md)).
- **Les fichiers `embedded` et `#embed`** ([chapitre 13](13-data-tilemaps-and-saves.fr.md)) sont lus quand le programme est *lié*, depuis le chemin enregistré à la compilation. Lancez l'édition de liens depuis le même dossier, ou compilez avec `--embed-paths=absolute`.

> [!NOTE]
> Le mode d'origine du [chapitre 16](16-replacing-the-stock-compiler.fr.md) (`compile`, `--stock-mode`) ignore `-c` : le compilateur d'origine n'a pas de fichiers objets, et un script écrit pour lui qui dit `compile -c` doit continuer à fonctionner. Pour un projet avec des fichiers objets, lancez v32cc sous son propre nom.

## Les en-têtes d'origine et la compilation séparée

Les en-têtes d'origine définissent leurs fonctions dans les en-têtes ([chapitre 5](05-c-on-vircon32.fr.md#les-en-têtes-dorigine-comme-api-de-la-console)), donc **chaque unité qui inclut `video.h` compile toutes ses fonctions**, utilisées ou non, dans son propre fichier objet. L'indicateur `h` dans le fichier objet est ce qui permet à l'édition de liens de savoir que les copies sont la même fonction et d'en garder une. On voit le poids de cela dans les fichiers objets de la bibliothèque (en comptant les enregistrements `func`) :

| Fichier objet | Fonctions dans la source | Fonctions dans le fichier objet | Dont venant des en-têtes d'origine | Taille |
|---|---|---|---|---|
| `rng.v32o` | 3 | 3 | 0 | 875 octets |
| `pad.v32o` | 6 | 22 | 16 (`input.h`) | 7741 octets |
| `sprite.v32o` | 5 | 42 | 37 (`video.h`) | 15713 octets |
| `text.v32o` | 4 | 60 | 56 (`video.h`, `string.h`) | 27379 octets |

Rien de tout cela n'atteint le programme : l'édition de liens a gardé 3 fonctions de `text.o` pour `tiny.c`. Cela signifie tout de même trois choses. Une **archive est grosse** (65538 octets pour libgame, pour 51708 de fichiers objets, puisque les morceaux répètent les parties partagées) et ce n'est pas grave, parce que c'est un fichier de compilation. Une **compilation paie** pour chaque en-tête d'origine qu'elle inclut, donc n'incluez que ce que le fichier `.c` utilise (`text.c` inclut `video.h` et `string.h`, et pas `audio.h`). Et une **bibliothèque faite uniquement d'en-têtes** (le style des chapitres 8 à 11) coûte autant à l'édition de liens qu'une bibliothèque compilée : la règle du code mort supprime les fonctions inutilisées dans les deux cas.

`time.h`, `video.h` et les autres ont des gardes, peuvent être inclus par n'importe quel nombre d'unités, et donnent à chaque unité les mêmes fonctions, donc les en-têtes d'origine ne provoquent jamais de définition en double. La seule chose à éviter est de *copier* une fonction d'origine dans un projet sous le même nom : elle devient une seconde définition du même nom.

## Le coût de la compilation séparée

Ce à quoi vous renoncez quand le compilateur voit un fichier à la fois :

- **Pas d'intégration en ligne (inlining) entre fichiers.** Un appel à une fonction d'une autre unité est un vrai `call` : le compilateur n'a qu'une déclaration. Mais v32cc ne fait *aucune* intégration en ligne (il « n'optimise à aucun niveau » : `-O0`..`-O3` écrivent le même code), donc une compilation en un seul fichier n'y gagne rien non plus. L'inconvénient est moindre qu'avec les compilateurs C qui intègrent en ligne à l'intérieur d'un fichier.
- **Les petits utilitaires ont leur place dans les en-têtes.** Une fonction `static inline` dans un en-tête est compilée dans chaque unité qui l'inclut, et `v32cc` l'écrit comme une fonction de l'unité (nommée `clamp_s1`...) avec l'indication `inline` pour l'optimiseur :

  ```text
  $ grep -n 'call __function_clamp' obj/catch.asm
  373:  call __function_clamp_s1
  395:  call __function_clamp_s1
  $ grep clamp obj/c.asm        # compilé avec -O1 aux deux étapes
  ;@fn __function_clamp_s1 inline leaf escapes=none
  ```

  L'appel est toujours là dans l'assembleur de v32cc (deux fois, dans `rules.c` ; un seul exemplaire de la fonction). L'intérêt de l'en-tête est que l'**indication est là pour `v32opt`** et que la fonction est privée à chaque unité (pas de conflit à l'édition de liens). 
- **L'optimiseur voit le programme entier.** `v32opt` ne lit pas vos sources : il lit l'assembleur *lié*, dans lequel chaque fonction du programme, de chaque fichier et de chaque archive, est une fonction ordinaire. Son intégration en ligne peut donc intégrer `pad_held` dans `catch_update`, bien qu'elles soient dans des fichiers différents : la compilation séparée de v32cc ne coûte rien à l'optimiseur. (Les documents le décrivent ; l'optimiseur n'est pas exécuté dans ce chapitre, et le chapitre [18](18-advanced-features.fr.md) explique quand l'utiliser.) Ce dont il a besoin, avec des compilations séparées, c'est de la même option aux deux étapes : `-O1` donné à `-c` écrit les lignes `;@fn`, donné à l'édition de liens il écrit l'en-tête `;@hints` ; donné à la compilation seulement, les lignes des fonctions sont là et l'en-tête manque, et `v32opt` suppose la convention d'appel d'origine, ce qui ne lui coûte qu'un peu de vitesse.
- **Les déclarations de chaque unité sont crues sur parole** ([les vérifications ci-dessus](#erreurs-dédition-de-liens-reproduites)).
- **Le temps de compilation.** Seules les unités modifiées sont recompilées, c'est tout l'intérêt ; l'édition de liens est rapide, et avec une archive elle lit l'index et prend les morceaux dont elle a besoin, elle ne lit donc pas la bibliothèque. Je n'ai pas chronométré ces étapes, et les chiffres dépendraient de votre ordinateur.

L'effet sur le **code du jeu** : ce qui compte le plus dans une trame, c'est le nombre d'appels, puisque chacun est un appel, une mise en place du cadre de pile et un retour ([convention d'appel](../asmref.fr.md#convention-dappel)). `pad_held( &pad, PAD_LEFT )` via une bibliothèque, c'est un appel, comme ce le serait à l'intérieur d'un seul fichier. Mettez une fonction dans la bibliothèque quand elle est **grosse ou rarement appelée par trame** (`text_at`, `sheet_define`), et dans un en-tête en `static inline` quand elle fait **une ou deux lignes et est appelée de nombreuses fois** (`clamp`, `sign`). Une bibliothèque ne ralentit pas un jeu, mais elle supprime la possibilité de faire disparaître à la main une fonction critique dans son appelant ; là où cela compte, le [chapitre 18](18-advanced-features.fr.md) est l'endroit où aller.

## Une petite bibliothèque de jeu : libgame

### La conception

Les utilitaires des chapitres 7 à 11 deviennent quatre modules. Les règles de conception, chacune conséquence de quelque chose de plus haut :

| Règle | Parce que |
|---|---|
| L'en-tête déclare, le `.c` définit | une modification d'un corps recompile un fichier, pas tous ceux qui l'incluent |
| Une préoccupation par `.c`, donc un fichier objet par préoccupation | l'archive a alors des morceaux qui peuvent être liés seuls |
| Chaque nom commence par celui du module : `pad_`, `text_`, `sheet_`/`sprite_`, `rng_` | il n'y a pas d'espaces de noms : un préfixe est le seul moyen d'éviter les conflits avec le jeu et avec les en-têtes d'origine |
| Tout ce qui est privé est `static` (`rng_state`) | [static et extern](#static-extern-et-ce-que-voit-léditeur-de-liens) |
| **Aucune indication de cartouche dans la bibliothèque** | [où vivent les indications](#où-doivent-se-trouver-les-indications) : le jeu possède la cartouche |
| Les ressources arrivent en **arguments** (`sheet_init( &sheet, TEX_SHEET, ... )`) | ainsi la bibliothèque fonctionne avec n'importe quelle texture de n'importe quel jeu |
| Des gardes nommées `LIBGAME_...` | [gardes d'inclusion](#en-têtes-et-gardes-dinclusion) |
| Un en-tête parapluie, `libgame.h` | un jeu écrit `#include "libgame.h"` et obtient tout ; celui qui veut un module inclut son en-tête |

```text
ch14-multifile/
├── lib/                       libgame
│   ├── libgame.h              l'en-tête parapluie
│   ├── util.h                 utilitaires static inline (clamp, sign)
│   ├── pad.h  pad.c           l'instantané Pad du chapitre 8 : pad_read, pad_held, pad_pressed, ...
│   ├── text.h text.c          texte en police du BIOS : text_at, text_centered, text_number, text_width
│   ├── sprite.h sprite.c      une planche découpée en cellules : sheet_init, sheet_define, sprite_draw, sprite_rect
│   └── rng.h  rng.c           un générateur de nombres aléatoires privé
├── src/                       le jeu
│   ├── cartridge.h            les indications : leur seul endroit
│   ├── rules.h rules.c        les règles et le dessin
│   └── main.c                 la boucle
├── assets/                    sheet.png, catch.wav (make_assets.py les écrit)
├── demos/                     les petits fichiers de ce chapitre
└── Makefile
```

### La bibliothèque

Le `Pad` est celui du chapitre 8, avec ses fonctions sorties de l'en-tête. `pad.h` garde les types et les déclarations, chacune avec son commentaire :

```c
// pad.h : l'état des entrées d'une manette, lu une fois par trame (le Pad du chapitre 8, sous forme de module de bibliothèque).
#ifndef LIBGAME_PAD_H
#define LIBGAME_PAD_H

// les commandes, dans l'ordre des ports du matériel
enum PadControl
{
    PAD_LEFT, PAD_RIGHT, PAD_UP, PAD_DOWN, PAD_START,
    PAD_A, PAD_B, PAD_X, PAD_Y, PAD_L, PAD_R,
    PAD_CONTROLS
};

// une manette : son port, si elle est branchée, et le compteur de trames signé de chaque commande
typedef struct
{
    int port;
    int connected;
    int count[ PAD_CONTROLS ];
} Pad;

// lit toutes les commandes d'une manette (la seule fonction de ce module qui touche au matériel)
void pad_read( Pad* pad, int port );

// la commande est-elle enfoncée ?
int pad_held( const Pad* pad, int control );
...
#endif
```

et [`pad.c`](examples/ch14-multifile/lib/pad.c) inclut `input.h` (l'en-tête d'origine dont il a besoin) puis `pad.h`, et contient les six corps de fonctions. Inclure `pad.h` *depuis* `pad.c` n'est pas décoratif : cela fait vérifier par le compilateur chaque définition par rapport à la déclaration que verra le jeu.

Le module de planche est le nouveau. Une **planche** (*sheet*) est une texture découpée en cellules égales, avec une région par cellule ; le jeu dit quelle texture, la bibliothèque définit les régions et dessine. Son en-tête ([`sprite.h`](examples/ch14-multifile/lib/sprite.h)) :

```c
// une planche : la texture, la taille d'une cellule, et combien de cellules il y a dans une rangée
typedef struct
{
    int texture;
    int cell_w;
    int cell_h;
    int columns;
    int cells;
} Sheet;

// décrit une planche ; rien n'est encore envoyé au GPU
void sheet_init( Sheet* sheet, int texture, int cell_w, int cell_h, int columns, int cells );

// définit une région par cellule (la cellule n est la région n), chacune avec son point d'ancrage au milieu ; à appeler une fois
void sheet_define( const Sheet* sheet );

// dessine la cellule n avec son milieu en (x, y)
void sprite_draw( const Sheet* sheet, int cell, int x, int y );

// dessine la cellule n teintée d'une couleur (0xAABBGGRR), avec son milieu en (x, y)
void sprite_draw_tinted( const Sheet* sheet, int cell, int x, int y, int color );

// remplit un rectangle en étirant une cellule entièrement blanche ; son coin supérieur gauche est (x, y)
void sprite_rect( const Sheet* sheet, int solid_cell, int x, int y, int w, int h, int color );
```

`sheet_define` est la boucle de table de régions du chapitre 7, avec la table remplacée par de l'arithmétique sur le numéro de cellule ; `sprite_rect` est le `fill_rect` du chapitre 10, qui étire une cellule entièrement blanche (`set_drawing_scale( (float)w / sheet->cell_w, ... )`, puis remet la couleur de multiplication et l'échelle, parce que « laisser le GPU tel que tout le monde s'attend à le trouver » est la politesse d'une bibliothèque). Le module de texte est le code en police du BIOS du chapitre 7 et le `text_centered` du chapitre 10, dans [`text.c`](examples/ch14-multifile/lib/text.c) :

```c
int text_width( const char* text, int scale )
{
    return strlen( text ) * bios_character_width * scale;
}

void text_at( int x, int y, const char* text, int scale )
{
    select_texture( -1 );               // la police du BIOS : une région par code de caractère
    set_drawing_scale( scale, scale );

    while( *text )
    {
        select_region( *text );
        draw_region_zoomed_at( x, y );
        x += bios_character_width * scale;
        text++;
    }

    set_drawing_scale( 1, 1 );          // laisser le GPU tel que tout le monde s'attend à le trouver
}
```

[`rng.c`](examples/ch14-multifile/lib/rng.c) est l'endroit où `static` montre son utilité : l'état du générateur est un `static int` que seules les trois fonctions du fichier peuvent toucher :

```c
// l'état du générateur : privé à ce fichier, donc aucun autre fichier ne peut le nommer
static int rng_state = 1;

int rng_next( void )
{
    rng_state = rng_state * 1103515245 + 12345;
    return ( rng_state >> 16 ) & 0x7FFF;
}
```

Le générateur appartient à la bibliothèque pour que la séquence d'un jeu ne change pas quand autre chose appelle `rand()` (et ainsi la démo enregistrée d'un jeu, une graine et un script, se rejoue à l'identique). Le module, `pad.c`, `text.c` et `sprite.c` compilent chacun avec `-Wall` sans aucun avertissement.

### Le jeu

Catch est le plus petit jeu qui utilise les quatre modules : un vaisseau en bas se déplace à gauche et à droite, des étoiles tombent, et chaque étoile attrapée par le vaisseau rapporte un point ; trois étoiles perdues terminent la partie, et A recommence. Les étoiles arrivent de plus en plus vite au fil de la partie. Ce que voit le joueur : un écran bleu foncé, un vaisseau bleu pâle sur le bord inférieur sous une fine ligne de sol grise, des étoiles jaunes à cinq branches qui descendent, trois petits vaisseaux en haut à gauche pour les vies, et `SCORE` avec le nombre en haut à droite ; à la fin, les vies ont disparu et `GAME OVER` et `PRESS A` apparaissent en grandes lettres.

La cartouche est décrite dans un en-tête que les fichiers du jeu incluent, et que la bibliothèque ne voit jamais ([`src/cartridge.h`](examples/ch14-multifile/src/cartridge.h)) :

```c
#title   "Catch"
#version 1.0
#texture TEX_SHEET "../assets/sheet.png"     // 128 x 32 : quatre cellules de 32 x 32
#sound   SND_CATCH "../assets/catch.wav"

// les cellules de la planche
#define CELL_SHIP   0
#define CELL_STAR   1
#define CELL_LIFE   2
#define CELL_SOLID  3
#define SHEET_CELLS 4
```

[`src/rules.c`](examples/ch14-multifile/src/rules.c) contient le jeu : une structure `Catch` avec le vaisseau, le score, les vies et un tableau de six `Star`, et `catch_init`, `catch_update` et `catch_draw`. Il utilise la bibliothèque comme le fait un jeu, par nom, sans aucune idée de l'endroit où elle se trouve : `pad_direction` et `clamp` pour déplacer le vaisseau, `rng_range` pour placer une étoile, `sprite_draw`, `sprite_rect` et `text_number` pour dessiner. Une étoile est attrapée quand elle est à la hauteur du vaisseau et à moins de 28 pixels de son milieu, et perdue quand elle dépasse le bas de l'écran. Les deux utilitaires dont il a besoin, `star_spawn` et `star_step`, sont `static` : rien hors du fichier ne devrait les appeler. La boucle est [`src/main.c`](examples/ch14-multifile/src/main.c) en entier :

```c
// main.c : la boucle de Catch. Tout ce qu'elle utilise vient de la bibliothèque ou de rules.c.
#include "time.h"
#include "cartridge.h"
#include "rules.h"

int main( void )
{
    Sheet sheet;
    Pad pad;
    Catch game;

    sheet_init( &sheet, TEX_SHEET, 32, 32, 4, SHEET_CELLS );
    sheet_define( &sheet );

    rng_seed( 2026 );
    catch_init( &game );

    while( 1 )
    {
        pad_read( &pad, 0 );

        // tant que la partie est en cours, elle avance ; une fois finie, A en démarre une nouvelle
        if( !catch_update( &game, &pad ) && pad_pressed( &pad, PAD_A ) )
            catch_init( &game );

        catch_draw( &game, &sheet );

        if( game.lives <= 0 )
        {
            text_centered( 140, "GAME OVER", 4 );
            text_centered( 210, "PRESS A", 2 );
        }

        end_frame();
    }
}
```

<details>
<summary><code>rules.c</code> en entier</summary>

```c
// rules.c : les règles et le dessin de Catch.
#include "audio.h"
#include "video.h"
#include "cartridge.h"
#include "rules.h"

#define SHIP_SPEED  6
#define SHIP_Y      330

// la vitesse de chute en pixels par trame ; compilez avec -DSTAR_SPEED=5 pour un jeu plus difficile
#ifndef STAR_SPEED
#define STAR_SPEED  3
#endif

void catch_init( Catch* game )
{
    game->ship_x = screen_width / 2;
    game->score = 0;
    game->lives = 3;
    game->frame = 0;

    for( int i = 0; i < MAX_STARS; i++ )
        game->stars[ i ].active = 0;
}

// place une nouvelle étoile en haut de l'écran, s'il y a un emplacement libre
static void star_spawn( Catch* game )
{
    for( int i = 0; i < MAX_STARS; i++ )
    {
        if( !game->stars[ i ].active )
        {
            game->stars[ i ].active = 1;
            game->stars[ i ].x = rng_range( 24, screen_width - 24 );
            game->stars[ i ].y = -16;
            return;
        }
    }
}

// fait descendre une étoile et règle son sort : attrapée par le vaisseau, ou perdue en bas
static void star_step( Catch* game, Star* star )
{
    star->y += STAR_SPEED;

    // une étoile est attrapée quand elle atteint la hauteur du vaisseau à portée de ses côtés
    if( star->y >= SHIP_Y - 16 && star->y < SHIP_Y + 8 )
    {
        int dx = star->x - game->ship_x;

        if( dx > -28 && dx < 28 )
        {
            star->active = 0;
            game->score++;
            play_sound( SND_CATCH );
            return;
        }
    }

    if( star->y > screen_height + 16 )
    {
        star->active = 0;
        game->lives--;
    }
}

int catch_update( Catch* game, const Pad* pad )
{
    int dx;
    int dy;

    if( game->lives <= 0 )
        return 0;

    pad_direction( pad, &dx, &dy );
    game->ship_x = clamp( game->ship_x + dx * SHIP_SPEED, 20, screen_width - 20 );

    // une nouvelle étoile de temps en temps ; l'intervalle passe de 60 trames à 20 au fil de la partie
    game->frame++;
    if( game->frame % clamp( 60 - game->frame / 120, 20, 60 ) == 0 )
        star_spawn( game );

    for( int i = 0; i < MAX_STARS; i++ )
    {
        if( game->stars[ i ].active )
            star_step( game, &game->stars[ i ] );
    }

    return 1;
}

void catch_draw( const Catch* game, const Sheet* sheet )
{
    clear_screen( make_color_rgb( 8, 8, 40 ) );

    for( int i = 0; i < MAX_STARS; i++ )
    {
        if( game->stars[ i ].active )
            sprite_draw( sheet, CELL_STAR, game->stars[ i ].x, game->stars[ i ].y );
    }

    sprite_draw( sheet, CELL_SHIP, game->ship_x, SHIP_Y );

    // la ligne de sol, une rangée de vies et le score
    sprite_rect( sheet, CELL_SOLID, 0, 350, screen_width, 2, make_gray( 90 ) );

    for( int i = 0; i < game->lives; i++ )
        sprite_draw( sheet, CELL_LIFE, 24 + i * 36, 24 );

    text_at( 500, 12, "SCORE", 2 );
    text_number( 580, 12, game->score, 2 );
}
```

</details>

### La compilation

Compilez la bibliothèque en fichiers objets, créez l'archive, compilez le jeu, liez. Voici les commandes qu'exécute le Makefile (le Makefile ci-dessous le fait avec `make` ; la sortie est réelle, avec le dossier raccourci) :

```sh
$ make obj/catch.asm
v32cc -Wall -I lib -c -MMD src/main.c -o obj/main.v32o
v32cc -Wall -I lib -c -MMD src/rules.c -o obj/rules.v32o
v32cc -Wall -I lib -c -MMD lib/pad.c -o obj/lib/pad.v32o
v32cc -Wall -I lib -c -MMD lib/rng.c -o obj/lib/rng.v32o
v32cc -Wall -I lib -c -MMD lib/sprite.c -o obj/lib/sprite.v32o
v32cc -Wall -I lib -c -MMD lib/text.c -o obj/lib/text.v32o
v32cc --archive -o obj/libgame.v32a obj/lib/pad.v32o obj/lib/rng.v32o obj/lib/sprite.v32o obj/lib/text.v32o
v32cc -MMD -MF obj/catch.link.d obj/main.v32o obj/rules.v32o obj/libgame.v32a -o obj/catch.asm --rom-xml obj/catch.xml --no-build-scripts
```

Aucun avertissement avec `-Wall`. L'édition de liens a écrit la définition à partir des indications de `main.v32o` et `rules.v32o` :

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Catch" version="1.0" />
    <binary path="catch.vbin" />
    <textures>
        <texture path="sheet.vtex" />
    </textures>
    <sounds>
        <sound path="catch.vsnd" />
    </sounds>
</rom-definition>
```

Le reste (`v32as obj/catch.asm`, `png2vircon`, `wav2vircon`, `packrom obj/catch.xml -o bin/catch.v32`) est celui du chapitre 4, et `make -n` le montre. Avec les outils installés, `make` produit `bin/catch.v32`, que l'émulateur exécute.

### Ce que l'édition de liens a gardé

`--print-kept` liste ce dont est fait le jeu, hormis les fonctions des en-têtes d'origine. Sur les 18 fonctions de la bibliothèque, 15 sont présentes ; `pad_repeat`, `pad_released` et `sprite_draw_tinted` ne le sont pas, et `rng_state` est la seule variable de la bibliothèque :

```sh
$ v32cc obj/main.v32o obj/rules.v32o obj/libgame.v32a -o obj/a.asm --print-kept | grep -v 'inc/vircon32'
# v32cc symbols v1: kind,name,address,words,cfile,cline
F,main,@__function_main,0,src/main.c,6
F,clamp,@__function_clamp_s1,0,lib/util.h,8
F,catch_init,@__function_catch_init,0,src/rules.c,15
F,catch_update,@__function_catch_update,0,src/rules.c,67
F,catch_draw,@__function_catch_draw,0,src/rules.c,92
F,star_spawn,@__function_star_spawn_s1,0,src/rules.c,27
F,star_step,@__function_star_step_s1,0,src/rules.c,42
F,pad_read,@__function_pad_read,0,lib/pad.c,5
F,pad_pressed,@__function_pad_pressed,0,lib/pad.c,29
F,pad_direction,@__function_pad_direction,0,lib/pad.c,49
F,rng_seed,@__function_rng_seed,0,lib/rng.c,7
F,rng_next,@__function_rng_next,0,lib/rng.c,12
F,rng_range,@__function_rng_range,0,lib/rng.c,18
F,sheet_init,@__function_sheet_init,0,lib/sprite.c,5
F,sheet_define,@__function_sheet_define,0,lib/sprite.c,14
F,sprite_draw,@__function_sprite_draw,0,lib/sprite.c,29
F,sprite_rect,@__function_sprite_rect,0,lib/sprite.c,43
F,text_at,@__function_text_at,0,lib/text.c,11
F,text_centered,@__function_text_centered,0,lib/text.c,27
F,text_number,@__function_text_number,0,lib/text.c,32
F,pad_held,@__function_pad_held,0,lib/pad.c,24
F,text_width,@__function_text_width,0,lib/text.c,6
V,rng_state,1,1,lib/rng.c,5
# rodata-words 24
```

(`pad_held` et `text_width` sont là parce que `pad_direction` et `text_centered` les appellent.) Les deux fonctions `static` de `rules.c` portent le suffixe `_s1`, et `clamp`, le `static inline` de l'en-tête, aussi : ce sont des noms locaux à l'unité. Les totaux sont dans le [tableau ci-dessus](#avant-et-après-avec-de-vrais-chiffres) : 1534 lignes et 1306 instructions, contre 3199 et 2633 si rien n'avait été supprimé. `make size` affiche les deux nombres de lignes.

## Un Makefile de projet, et celui qui est généré

Le Makefile du chapitre 4 compilait un fichier à part et le reste à l'édition de liens. Avec une bibliothèque, il y a deux sortes de fichiers objets et une archive, et le Makefile doit dire comment ils dépendent les uns des autres. L'intégralité de [`examples/ch14-multifile/Makefile`](examples/ch14-multifile/Makefile), dans l'ordre où make la lit :

```make
V32CC ?= v32cc
V32AS ?= v32as
NAME  := catch

# options pour chaque compilation ; -I lib permet au jeu d'écrire #include "libgame.h"
# DEFS est pour la ligne de commande : make DEFS=-DSTAR_SPEED=5 (après l'avoir changé, make clean : make ne voit pas qu'une option a changé)
CFLAGS := $(strip -Wall -I lib $(DEFS))

LIBOBJ := $(patsubst lib/%.c,obj/lib/%.v32o,$(wildcard lib/*.c))
GAMEOBJ := $(patsubst src/%.c,obj/%.v32o,$(wildcard src/*.c))
LIB := obj/libgame.v32a

all: bin/$(NAME).v32
opt: bin/$(NAME)Opt.v32
lib: $(LIB)

# la cartouche : le programme, sa définition et les ressources converties
bin/%.v32: obj/%.xml obj/%.vbin obj/sheet.vtex obj/catch.vsnd
	@mkdir -p bin
	packrom $< -o $@

# l'édition de liens : les fichiers objets du jeu d'abord, puis l'archive. L'édition de liens écrit aussi les définitions
obj/$(NAME).asm: $(GAMEOBJ) $(LIB)
	$(V32CC) -MMD -MF obj/$(NAME).link.d $(GAMEOBJ) $(LIB) -o $@ --rom-xml obj/$(NAME).xml --no-build-scripts

obj/$(NAME).xml obj/$(NAME)Opt.xml: obj/$(NAME).asm ;

# l'archive : tous les fichiers objets de la bibliothèque, regroupés
$(LIB): $(LIBOBJ)
	$(V32CC) --archive -o $@ $(LIBOBJ)

# un fichier objet par source, avec un fichier de dépendances (-MMD) à côté
obj/%.v32o: src/%.c
	@mkdir -p obj
	$(V32CC) $(CFLAGS) -c -MMD $< -o $@

obj/lib/%.v32o: lib/%.c
	@mkdir -p obj/lib
	$(V32CC) $(CFLAGS) -c -MMD $< -o $@
...
# fichiers de dépendances écrits par -MMD : un en-tête modifié recompile ce qui l'inclut
-include $(LIBOBJ:.v32o=.d) $(GAMEOBJ:.v32o=.d) obj/$(NAME).link.d
```

(Les règles omises, pour le `.vbin`, le jumeau optimisé et les ressources, sont celles du chapitre 4 ; le fichier les contient, ainsi que `size`, `clean`, `.SECONDARY` et `.DELETE_ON_ERROR`.) Ce qui est nouveau par rapport au chapitre 4 :

- **Deux règles à motif pour les fichiers objets**, une pour `src/` et une pour `lib/`, puisque les fichiers objets vont dans `obj/` et `obj/lib/` : les fichiers objets de la bibliothèque restent séparés de ceux du jeu, et `make lib` ne construit qu'eux.
- **Une règle d'archive** : `$(LIB)` dépend de tous les fichiers objets de la bibliothèque, donc toucher une source recompile un fichier objet et l'archive, et rien du jeu. L'archive est **refaite en entier** à chaque fois, ce qui coûte peu.
- **L'édition de liens dépend de l'archive** ainsi que des fichiers objets du jeu, donc une bibliothèque modifiée déclenche une nouvelle édition de liens.
- **`-MMD` à chaque compilation**, et `-include` de chaque fichier `.d` à la fin (un fichier manquant, à la première compilation, n'est pas une erreur). Le fichier de l'édition de liens a son propre nom, [comme vu plus haut](#fichiers-de-dépendances).
- **`wildcard`** : un nouveau fichier `.c` dans `lib/` ou `src/` fait partie de la compilation du simple fait d'être là. Un nouvel *en-tête* n'a besoin de rien : les fichiers `.d` le trouvent.
- **`CFLAGS`** va à chaque compilation et à aucune édition de liens ; l'édition de liens n'a que des options d'édition de liens.

Une exécution à blanc depuis un arbre propre montre l'ordre (`make -n NO_OPT=1`, les dernières lignes) :

```text
v32cc -MMD -MF obj/catch.link.d obj/main.v32o obj/rules.v32o obj/libgame.v32a -o obj/catch.asm --rom-xml obj/catch.xml --no-build-scripts
v32as obj/catch.asm
png2vircon assets/sheet.png -o obj/sheet.vtex
wav2vircon assets/catch.wav -o obj/catch.vsnd
mkdir -p bin
packrom obj/catch.xml -o bin/catch.v32
```

### Celui qui est généré, en comparaison

`v32cc` peut aussi écrire la compilation de ce projet, mais il écrit ce qu'on lui a *donné* : une seule commande de compilation. Pour le même projet demandé en une fois :

```sh
$ v32cc -Wall -I lib src/main.c src/rules.c lib/pad.c lib/rng.c lib/sprite.c lib/text.c \
        -o obj/catch.asm --rom-xml obj/catch.xml --build-scripts=sh,bat,make
$ sed -n 68p Make.sh
"$V32CC" -Wall -I lib src/main.c src/rules.c lib/pad.c lib/rng.c lib/sprite.c lib/text.c -o obj/catch.asm --rom-xml obj/catch.xml --no-build-scripts || abort_build
$ sed -n 48,51p Makefile
obj/catch.asm: src/main.c
	$(call need,$(V32CC))
	@mkdir -p bin obj
	$(V32CC) -Wall -I lib src/main.c src/rules.c lib/pad.c lib/rng.c lib/sprite.c lib/text.c -o obj/catch.asm --rom-xml obj/catch.xml -MD -MF obj/catch.d --no-build-scripts
```

Les scripts sont ceux du chapitre 4, avec les sources dans une seule commande : pas de fichiers objets, pas d'archive. Le résultat est le même programme (1534 lignes, le même XML), et le Makefile généré ne recompile *effectivement* que lorsque le fichier de dépendances (`-MD -MF obj/catch.d`, qui liste chaque source et chaque en-tête) dit que quelque chose a changé, mais il recompile alors **les six sources**. Si vous donnez au générateur des fichiers objets ou une archive (`v32cc src/main.c obj/libgame.v32a ...`), il recopie la commande telle quelle et ne crée jamais l'archive : il ne connaît que la compilation finale.

| | `Make.sh` / `Makefile` générés | Makefile écrit à la main (ce chapitre) |
|---|---|---|
| Ce qui est compilé après une modification | chaque source, en une commande | les unités modifiées, puis l'archive, puis l'édition de liens |
| La bibliothèque | compilée avec le jeu à chaque fois | une archive, reconstruite seulement quand une source de la bibliothèque change |
| Nouveau `#texture` / `#sound` | pris en compte : le script est réécrit | vous ajoutez le fichier à la règle de la cartouche à la main |
| Options | mémorisées depuis la commande qui l'a écrit | dans `CFLAGS` |
| Nécessite votre propre Makefile | non | oui ; compilez avec `--no-build-scripts` |
| À utiliser pour | un jeu, une poignée de fichiers ; une première compilation | une bibliothèque ; un projet sur lequel vous travaillez tous les jours |

Un bon ordre des choses : commencez avec le script généré, passez au Makefile écrit à la main quand le temps de compilation ou une bibliothèque le demande, et **gardez la sortie du générateur comme référence** : elle montre, pour n'importe quel projet, ce que doivent être la liste des outils et les commandes de ressources.

## Erreurs courantes

Chaque ligne a été provoquée avec les fichiers de `demos/` ou le projet d'exemple.

| Erreur | Ce que vous voyez | Correction |
|---|---|---|
| Une source est oubliée à l'édition de liens (ou l'archive) | `demos/use.c:2:5: error: undefined reference to 'util_add'` et une ligne par utilisation, puis `v32cc: error: linker finished with errors` | listez chaque source, fichier objet et archive dont le programme a besoin |
| Deux fichiers définissent la même fonction ou la même globale | `demos/util_copy.c:2:5: error: duplicate definition of 'counter' (first defined in demos/util.c:2)` | une seule définition, dans un seul `.c` ; les autres la déclarent `extern` dans un en-tête ; `static` pour ce qui est privé |
| Un en-tête sans garde d'inclusion, inclus deux fois | `demos/noguard.h:4:8: error: redefinition of 'Point'` | `#ifndef` / `#define` / `#endif` |
| `extern int hidden;` pour un `static` | `demos/hidden.c:2:12: error: undefined reference to 'hidden'` | un `static` est invisible des autres unités : rendez-le global, ou donnez au module une fonction qui le renvoie |
| Une déclaration avec d'autres paramètres que la définition | pas d'erreur : l'appel lit des données sans signification | un seul en-tête, inclus aussi par le `.c` qui définit |
| `extern int table[ 3 ];` pour une table `const`, avec `--standard` | `error: 'table' is read-only data but 'main' treats it as writable (declare it const there too)` | déclarez-la `extern const` dans l'en-tête |
| Un fichier objet d'un compilateur plus ancien, ou de l'autre dialecte | `error: 'main' was compiled with the enhanced assembler syntax; recompile it with --standard` | recompilez tous les fichiers objets ; le même `--standard` partout |
| `-D` ou `-I` à l'édition de liens | rien : l'édition de liens les ignore | donnez-les à chaque `-c` |
| `-g` seulement à la compilation | l'édition de liens abandonne les marqueurs : aucune information de ligne dans le débogueur | `-g` aux deux étapes |
| Une source de bibliothèque avec un `#texture` ou un `#sound` | avant `20261203-dev` : `v32cc: error: obj/libhint.v32o: unknown record in object` à `--archive` ; maintenant elle s'archive, et chaque cartouche qui lie la bibliothèque reçoit l'image | les indications appartiennent au jeu |
| Deux unités qui listent les textures dans des ordres différents | aucun message : l'une prend la mauvaise image | un seul en-tête avec toutes les indications, inclus partout |
| Deux `#title` différents | `warning: obj/retitle.v32o: #title "Catch 2" replaces the earlier "Catch" [-Wrom-hint]` ; le dernier sur la ligne de commande l'emporte | un seul endroit pour les indications |
| Une source du jeu nommée comme le jeu (`catch.c` pour `-o obj/catch.asm`) avec `-MMD` | aucun message : le `catch.d` de l'édition de liens écrase celui du fichier objet | `-MF obj/catch.link.d` à l'édition de liens |
| `-k 'nothing_*'` alors que rien ne correspond | `v32cc: error: cannot keep 'nothing_*': no definition starts with that prefix` | vérifiez le préfixe ; mettez-le entre guillemets |
| `-k *` sans guillemets | le shell le développe en noms de fichiers | `-k '*'` |
| Une fonction appelée seulement depuis un `asm` en ligne a disparu | l'« undefined label » de l'assembleur | `-k name`, ou `__attribute__((used))` |
| `-MP` | `v32cc: error: unrecognized command line option '-MP'` | non pris en charge : omettez-le |

## Idées pour aller plus loin

- **Un autre module** : déplacez le `sfx.h` du [chapitre 9](09-sound.fr.md#un-gestionnaire-de-son) dans la bibliothèque sous forme de `sfx.c`, avec la table des effets passée en argument (`sfx_init( effects, count )`) au lieu d'être figée dans l'en-tête. Les identifiants de sons restent alors dans le `cartridge.h` du jeu, là où sont les indications.
- **Un deuxième jeu** avec la même bibliothèque : un pong fait de `pad`, `sprite` et `text`, avec l'archive de la bibliothèque construite une seule fois. Le `art.h` du chapitre 10 est la table de régions à remplacer par `sheet_define`.
- **Un programme de test** pour la bibliothèque dans `demos/` : une source `tests/` qui appelle chaque fonction avec des valeurs connues et affiche les résultats avec `text_number`, liée avec la même archive.
- **Ne reconstruire l'archive que si son contenu change** : `make` la reconstruit quand un fichier objet est plus récent ; comparez la nouvelle archive avec l'ancienne et ne faites `touch` que si elles diffèrent, pour qu'une recompilation au résultat identique ne relance pas l'édition de liens.
- **`make dist`** : la bibliothèque et ses en-têtes copiés dans `dist/libgame/`, la forme sous laquelle vous la donneriez à quelqu'un d'autre.
- **La bibliothèque C** : le [chapitre 15](15-the-c-library.fr.md) est le même mécanisme, appliqué au `libc.v32a` du projet : `--hosted` signifie « ajouter cette archive à l'édition de liens », et la suppression du code mort est ce qui fait qu'une bibliothèque de centaines de morceaux ne coûte que ceux qu'un programme appelle (voir les tailles au chapitre 15).

---

← [13. Données, cartes de tuiles et carte mémoire](13-data-tilemaps-and-saves.fr.md) · [Index](README.fr.md) · [15. La bibliothèque C](15-the-c-library.fr.md) →
