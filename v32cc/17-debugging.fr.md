[English](17-debugging.md) | [Español](17-debugging.es.md) | **Français**

# 17. Débogage

Une machine à mots échoue à sa manière. `NULL` vaut -1 et la RAM démarre à zéro, donc un pointeur que personne n'a initialisé est une adresse parfaitement valide ; un tableau qui déborde d'un élément écrit dans la variable suivante et personne ne s'en plaint ; il n'y a pas de `printf` à moins d'en demander un, et il n'y a pas de système d'exploitation pour afficher « Segmentation fault ». Ce chapitre explique comment trouver ce genre de bogues avec ce que v32cc et les outils qui l'entourent vous donnent : comment **lire un diagnostic**, à quoi sert chaque **type d'avertissement**, ce qu'écrit **`-g`** et qui le lit, comment arrêter une cartouche en cours d'exécution **à une ligne de C** dans `v32sim` et examiner ses variables, comment exécuter **sans fenêtre**, et une **galerie des bogues** qu'appelle une machine à mots, chacun étant un petit programme qui se compile, avec l'écran qu'il produit.

Il vous faut le [chapitre 4](04-the-build-pipeline.fr.md) (`Make.sh`, `obj/`, `bin/`), le [chapitre 5](05-c-on-vircon32.fr.md) (la machine à mots, les [avertissements](05-c-on-vircon32.fr.md#les-avertissements), [ce que fait le processeur quand il vous arrête](05-c-on-vircon32.fr.md#quand-le-cpu-vous-arrête)) et le [chapitre 6](06-game-loop-and-timing.fr.md) (la trame et son budget de cycles). Tout se trouve dans [`examples/ch17-debug/`](examples/ch17-debug/README.fr.md), et chaque programme a été compilé avec v32cc 20270101-release, v32as 20270101-release et packrom, puis **exécuté sur v32sim 20270101-release** avec son `StubBios` intégré (il se comporte comme le vrai BIOS pour les cartouches, et il dessine l'écran d'erreur du processeur sous forme de texte). Chaque capture d'écran est une capture de cette exécution, avec l'entrée scriptée que nomme le texte. Les sessions sont la vraie sortie de v32sim, sans les lignes d'instructions en hexadécimal.

> [!TIP]
> Le [tutoriel v32sim](../v32sim/README.fr.md) couvre le débogueur en profondeur, pour chaque langage : le débogage au niveau du source en C ([chapitre 7](../v32sim/07-source-level-debugging.fr.md), avec le jeu `catch` de cette série), les scripts batch, l'entrée scriptée, les suites de tests, les statistiques de trames et le profileur, et les symboles C ([chapitre 16](../v32sim/16-language-aids-and-traces.fr.md#symboles-c)).

## Sommaire

- [Comment lire ce chapitre](#comment-lire-ce-chapitre)
- [Lire un diagnostic](#lire-un-diagnostic)
- [Les types d'avertissements](#les-types-davertissements)
- [-g et les fichiers de débogage](#-g-et-les-fichiers-de-débogage)
- [v32sim au niveau du C](#v32sim-au-niveau-du-c)
- [Exécutions sans affichage](#exécutions-sans-affichage)
- [La boîte à outils : dbg.h](#la-boîte-à-outils--dbgh)
- [Une méthode](#une-méthode)
- [La galerie des bogues](#la-galerie-des-bogues)
- [Erreurs courantes](#erreurs-courantes)
- [Aide-mémoire](#aide-mémoire)

## Comment lire ce chapitre

Lisez une fois « Lire un diagnostic » et « Les types d'avertissements » ; ils sont rentables dès le premier jour. Lisez « -g et les fichiers de débogage » et « v32sim au niveau du C » avant d'en avoir besoin, parce que la première fois que vous en aurez besoin, c'est quand il y aura le feu. La galerie se parcourt librement : chaque bogue est un fichier de `examples/ch17-debug/` que vous pouvez compiler et casser exprès.

L'exemple fil rouge est [`catch.c`](examples/ch17-debug/catch.c) : des objets tombent du haut, vous déplacez un panier avec LEFT et RIGHT. Il est assez petit pour être lu en deux minutes et a la forme d'un vrai jeu (un tableau de structures, une fonction de mise à jour, une fonction de dessin, `main`). Voici la trame 250 d'une exécution avec RIGHT maintenu de la trame 50 à la trame 100 (`--input='RIGHT@50-100'`, `--seed=1`) : quatre gouttes à différentes hauteurs, et le panier au bord droit.

![catch : quatre petits caractères o qui tombent et le texte basket en bas à droite](images/ch17-catch.png)

Ses autres fichiers :

| Fichier | Rôle |
|---|---|
| [`catch.c`](examples/ch17-debug/catch.c) | l'exemple fil rouge ; `-D BUG=1` y introduit un bogue, `-D DEBUG=1` active la boîte à outils |
| [`dbg.h`](examples/ch17-debug/dbg.h), [`say.h`](examples/ch17-debug/say.h) | la boîte à outils (surimpression, `ASSERT`, avance trame par trame, mesure des cycles) et une minuscule console texte pour les programmes de bogues |
| `bug_*.c`, `trace.c` | la galerie ; chacun a une correction `-D FIXED=1` |
| `err_*.c`, `badrom.c`, `kinds.c`, `ramsize.c` | des programmes écrits pour faire protester le compilateur |

```mermaid
flowchart LR
    A["catch.c"] -->|"v32cc -g"| B["obj/catch.asm<br/>(marqueurs ;@)"]
    B -->|"v32as -g"| C["obj/catch.vbin<br/>.vbin.debug .vbin.vars .vbin.sym"]
    C -->|"packrom"| D["bin/catch.v32"]
    D --> E["v32sim"]
    C -.->|"trouvés à côté de la cartouche"| E
```

## Lire un diagnostic

Chaque message de v32cc a la même forme :

```text
file:line:column: severity: text [-Wkind]
```

`severity` vaut `warning`, `error` ou `fatal error`. Le suffixe `[-Wkind]` n'existe que pour les avertissements : c'est le nom à passer à `-Wno-kind` ou à `--warn-error=kind`. La colonne désigne le lexème que le compilateur était en train de lire, qui se trouve souvent un lexème **après** la vraie erreur, donc regardez la ligne, et la ligne au-dessus.

Une **erreur fatale** arrête tout immédiatement. Le classique est le point-virgule manquant ([`err_syntax.c`](examples/ch17-debug/err_syntax.c), la ligne 10 est `int lives = 3`) :

```text
err_syntax.c:11:5: fatal error: expected ','
v32cc: error: compilation terminated
```

L'erreur est signalée ligne 11, colonne 5, là où commence l'instruction suivante : l'analyseur a lu `lives = 3` puis a trouvé un deuxième mot là où il attendait `,` ou `;`. La correction se trouve sur la ligne **précédant** celle qui est nommée. C'est la règle pour les erreurs de syntaxe dans tous les compilateurs C, et c'est la première chose à essayer.

Une **erreur** laisse le compilateur continuer, pour qu'une seule exécution vous informe de plusieurs erreurs. [`err_names.c`](examples/ch17-debug/err_names.c) en contient sept exprès :

```text
err_names.c:17:10: error: no member named 'z' in struct <anonymous>
err_names.c:17:12: error: cannot assign int to struct <anonymous>
err_names.c:19:11: error: assignment to const-qualified object
err_names.c:21:5: error: 'scor' undeclared
err_names.c:21:10: error: expression is not assignable
err_names.c:22:32: error: too many arguments to function
err_names.c:23:15: error: too few arguments to function
err_names.c:24:5: warning: implicit declaration of function 'missing_function' [-Wimplicit-function]
v32cc: error: parser finished with errors
```

Deux choses à en retenir. D'abord, **les erreurs suivantes peuvent être des échos d'une erreur précédente** : `17:12` et `21:10` sont des conséquences des erreurs sur les mêmes lignes (un membre qui n'existe pas, un nom qui n'est pas déclaré), donc corrigez la première erreur d'une ligne et recompilez avant de poursuivre la seconde. Ensuite, une structure sans étiquette est appelée `struct <anonymous>` dans les messages, ce qui est une raison de donner une étiquette aux structures qui comptent (`typedef struct Drop {...} Drop;`) dès qu'un message d'erreur doit les nommer.

L'**éditeur de liens** a ses propres erreurs, avec la position de l'appel :

```text
err_link.c:8:6: error: undefined reference to 'update_enemies'
v32cc: error: linker finished with errors
```

[`err_link.c`](examples/ch17-debug/err_link.c) déclare et appelle `update_enemies` sans jamais la définir : le compilateur se contente d'une déclaration, et seule l'édition de liens, qui voit toutes les unités, sait que rien ne fournit la fonction. Pour plusieurs fichiers, voir le [chapitre 14](14-multi-file-projects.fr.md).

> [!NOTE]
> Les fichiers de `examples/ch17-debug/` conçus pour échouer commencent par la ligne `// v32ref: expect-fail`. Le Makefile du dépôt les ignore. C'est aussi ainsi qu'un test à vous peut dire « ce fichier ne doit pas se compiler ».

Il existe aussi des avertissements et des erreurs qui ne parlent pas du C. Les **indications de cartouche** ont leur propre type, `rom-hint` ([`badrom.c`](examples/ch17-debug/badrom.c)) :

```text
badrom.c:5:2: warning: #version "2" has no '.': packrom wants major.minor ("2.0", for example) [-Wrom-hint]
badrom.c:6:2: warning: #texture file "assets/not-there.png" not found (looked in '.', '.') [-Wrom-hint]
```

Le compilateur avertit ici parce que `packrom` s'arrêterait plus tard avec un message moins utile. Un programme dont les globales sont trop grosses reçoit deux diagnostics différents. [`ramsize.c`](examples/ch17-debug/ramsize.c) déclare `int table[ HUGE ]` :

```text
$ v32cc -DHUGE=4190000 ramsize.c -o obj/ramsize.asm
v32cc: warning: the globals end at word 4190001 (0x3FEF31): less than 65536 words of RAM are left for the stack [-Wram-size]
$ v32cc -DHUGE=5000000 ramsize.c -o obj/ramsize.asm
v32cc: error: the globals end at word 5000001 (0x4C4B41), past the console's 4194304 words of RAM
```

La RAM fait 4 194 304 mots et la pile croît vers le bas à partir du sommet ([la carte de la mémoire](../asmref.fr.md#carte-de-la-mémoire-de-vircon32)). L'avertissement est celui à prendre au sérieux : un programme qui se compile peut quand même mourir à l'exécution quand la pile rencontre les globales.

## Les types d'avertissements

Le [chapitre 5](05-c-on-vircon32.fr.md#les-avertissements) montre les options. Voici la liste complète telle que `v32cc --list-warnings` l'affiche pour ce compilateur, avec le programme qui déclenche chacun. [`kinds.c`](examples/ch17-debug/kinds.c) est un programme qui **se compile** et en déclenche dix ; il est compilé avec `-Wall -Wimplicit-int` :

```text
kinds.c:7:2: warning: #warning remember to remove this scaffolding [-Wwarning-directive]
kinds.c:11:8: warning: extra token [-Wextra-token]
kinds.c:15:20: warning: bit-fields are stored as whole words; widths are not enforced [-Wbitfield]
kinds.c:20:1: warning: 'Pair' is a struct, union or enum tag, not a type name in C: write 'struct Pair' (accepted, as the stock compiler does) [-Wtag-as-type]
kinds.c:23:6: warning: conflicting types for 'set_pair' [-Wconflicting-types]
kinds.c:27:5: warning: void function should not return a value [-Wreturn-type]
kinds.c:32:5: warning: non-void function should return a value [-Wreturn-type]
kinds.c:40:16: warning: unknown attribute 'sparkle' ignored [-Wunknown-attribute]
kinds.c:42:1: warning: 'helper' has no return type, 'int' assumed [-Wimplicit-int]
kinds.c:35:12: warning: static function 'never_called' is defined but not used [-Wunused-function]
```

| Type | Actif ? | Ce qu'il signifie, et que faire |
|---|---|---|
| `uninitialized` | `-Wall` | une locale lue avant d'être affectée. Sur cette machine, une locale vaut **ce que contenait la pile** (voir [la galerie](#mémoire-non-initialisée)) ; `bug_uninit.c:27:9: warning: 'total' is used uninitialized` |
| `missing-return` | `-Wall` | une fonction non void qui peut se terminer sans `return` : l'appelant reçoit ce qui se trouve dans R0. Corrigez-la |
| `unused-variable` | `-Wall` | une locale qui n'est jamais lue. Supprimez-la, ou c'est une faute de frappe pour une autre variable |
| `unused-function` | `-Wall` | une fonction `static` que personne n'appelle |
| `tag-as-type` | `-Wall` | `Pair` pour `struct Pair` sans typedef, ce que C++ et le compilateur d'origine acceptent et que le C n'accepte pas |
| `implicit-function` | actif | un appel avant toute déclaration (`bug_float.c:33:43: ... implicit declaration of function 'lerp'`). Les arguments ne sont **pas convertis** : voir [float contre int](#float-contre-int). Presque toujours un `#include` ou un prototype manquant. Mérite `--warn-error=implicit-function` |
| `return-type` | actif | `return x;` dans une fonction `void`, ou un `return;` nu dans une fonction `int` |
| `conflicting-types` | actif | une déclaration en désaccord avec une précédente (autre type de paramètre, autre type de retour) |
| `excess-initializer` | actif | plus d'initialiseurs que d'éléments : ceux en trop sont perdus |
| `constant-range` | actif | `5000000000` ne tient pas dans un mot et est tronqué |
| `long-long` | actif | `long long` est un mot de 32 bits ici ; du code qui a besoin de 64 bits ne les aura pas |
| `bitfield` | actif | `unsigned flags : 3` occupe un mot entier et la largeur n'est pas respectée : ne comptez pas sur le rebouclage |
| `extra-token` | actif | `#endif garbage` et autres |
| `warning-directive` | actif | une ligne `#warning`, par conception un rappel |
| `unknown-attribute` | actif | `__attribute__((sparkle))` n'a aucun effet. Une faute de frappe dans `inline`, `hot` ou `cold` atterrit ici |
| `implicit-int` | inactif | `helper( void ) {...}` sans type de retour, pris comme `int` ; `-Wimplicit-int` |
| `int-conversion` | inactif | un pointeur stocké dans un `int` ou l'inverse ; `-Wint-conversion`. Sur une machine où les deux font un mot, c'est facile à faire par accident |
| `unused-argument` | inactif | un paramètre qui n'est jamais utilisé |
| `stock-escape` | actif | un échappement de chaîne que le compilateur d'origine ne connaît pas (lu comme le caractère lui-même) ; seulement dans le dialecte d'origine |
| `ram-size` | actif | les globales laissent moins de 64K mots pour la pile, ou chevauchent le tas de la bibliothèque C |
| `rom-hint` | actif | un `#version` sans point, un fichier `#texture` ou `#sound` introuvable, deux unités avec des titres différents |
| `build-script` | actif | `Make.sh` n'a pas pu être écrit, ou il en existe un que v32cc n'a pas généré (il n'est **pas** écrasé : [chapitre 4](04-the-build-pipeline.fr.md#la-règle--generated-by-v32cc-)) |

> [!NOTE]
> « Actif » est la valeur par défaut. `-Wall` active **cinq** types inactifs par défaut : `unused-variable`, `unused-function`, `uninitialized`, `missing-return` et `tag-as-type`. (La liste du chapitre 5 est antérieure à `tag-as-type`.) Le `--help` et la page de manuel du compilateur construit sont d'accord sur ces cinq. `--stock-mode` et les options du dialecte d'origine en modifient quelques-uns, comme l'explique le [chapitre 16](16-replacing-the-stock-compiler.fr.md).

Un bon réglage de projet est `-Wall -Wint-conversion --warn-error=implicit-function` ; les drapeaux sont mémorisés par le `Make.sh` que v32cc écrit la première fois, donc chaque recompilation avertit de la même façon.

## -g et les fichiers de débogage

Le processeur exécute des nombres. Pour dire « arrêté à la ligne 49 de `catch.c` », un outil a besoin d'une table qui va des adresses d'instructions aux lignes, et des noms et emplacements des variables. v32cc écrit des **marqueurs** dans l'assembleur quand vous ajoutez **`-g`**, l'assembleur les transforme en fichiers, et v32sim les lit.

```sh
$ v32cc -g catch.c -o obj/catch.asm --rom-xml obj/catch.xml --no-build-scripts
$ v32as -c -g --map obj/catch.asm.debug obj/catch.asm -o obj/catch.vbin
```

(Le `Make.sh` généré fait les deux quand v32cc a reçu `-g` : `-g` fait partie des drapeaux qu'il mémorise.) L'**assembleur** reçoit des lignes de commentaires, qui ne changent rien au programme : la sortie de `v32cc -g` sans les marqueurs est identique à la sortie sans `-g`. Une fonction dans `obj/catch.asm` :

```asm
__function_drop_update:
;@src catch.c:47
  push BP
  mov BP, SP
;@var drop loc=BP+2 type=ptr
;@src catch.c:49
  mov R0, [BP+2]
  mov R1, [R0+1]
  mov R2, [BP+2]
  mov R2, [R2+2]
  iadd R1, R2
  mov [R0+1], R1
```

`;@src FILE:LINE` indique que les instructions qui suivent appartiennent à cette ligne de ce fichier, `;@var NAME loc=... type=...` indique où vit une variable (`BP+2` est le premier argument, `global_score` une globale) et `;@scope` délimite le bloc où elle existe. La première ligne du fichier est `;@lang c`. v32cc écrit aussi deux fichiers **à côté de l'assembleur** : `catch.asm.debug` (de la ligne d'assembleur à la ligne de source, 107 entrées pour `catch.c`, ce qui inclut les fonctions en ligne des en-têtes d'origine) et `catch.asm.sym` (une ligne par fonction et par globale avec sa position dans le source).

**v32as `-g`** est l'étape où les adresses entrent en jeu, parce que seul l'assembleur les connaît. À partir des marqueurs, il écrit à côté du `.vbin` :

| Fichier | Contient | Exemple de ligne (de la compilation de `catch.c`) |
|---|---|---|
| `catch.vbin.debug` | `ADDRESS,FILE,LINE[,FUNCTION]`, une par ligne de source, dans l'ordre des adresses | `0x200000F7,catch.c,49` |
| `catch.vbin.vars` | `var,FIRST,LAST,NAME,LOCATION,TYPE,-,0[,FUNCTION]` pour chaque variable et la plage d'adresses où elle est valide | `var,0x20000000,0x2000026B,score,@0x00000012,int,-,0` (une globale au mot de RAM 0x12), `var,0x20000010,0x20000022,r,BP+2,int,-,0,make_color_rgb` (un paramètre) |
| `catch.vbin.sym` | les fonctions et les globales avec leurs adresses | `F,make_color_rgb,0x2000000E,20,.../video.h,66` |

L'adresse `0x200000F7` est celle que v32sim a indiquée quand il s'est arrêté à `catch.c:49` dans la session ci-dessous. v32sim cherche les trois fichiers **à côté du `.vbin` de la cartouche** (`obj/`) et à côté du `.v32` lui-même ; `--debug-dir=DIR` ajoute un dossier où chercher en premier et `-n` les ignore tous. Sans eux, v32sim reste un bon débogueur au niveau de l'assembleur ; avec eux, il parle C.

> [!IMPORTANT]
> `-g` ne change pas le programme, mais `-O` le fait. v32opt déplace et fusionne des instructions : les marqueurs `;@src` sont déplacés avec le code, une variable promue dans un registre est suivie à travers ses enregistrements `;@home`, et une variable qui a disparu est affichée comme `<optimized out>`. Déboguez la compilation non optimisée. Avant 20261203-dev, il y avait un piège : avec `-g`, le `Make.sh` généré demandait aussi un fichier de débogage du jumeau optimisé, `obj/catchOpt.asm.debug`, que v32opt n'écrit pas, et la compilation s'arrêtait (`v32as: cannot read 'obj/catchOpt.asm.debug'`, puis `BUILD FAILED`). Depuis 20261203-dev, le jumeau est assemblé avec un simple `-g`, parce que les marqueurs `;@src` que conserve v32opt suffisent, et la compilation normale garde `--map`. Malgré cela, ce chapitre débogue la compilation non optimisée (`NO_OPT=1 ./Make.sh`) : elle est plus rapide, et c'est le programme dont les variables vivent là où le dit le source.

Le coût en taille est nul : les fichiers `.debug`, `.vars` et `.sym` ne sont pas dans la cartouche. Une cartouche compilée avec `-g` et une sans sont le même programme, et ont la même taille.

## v32sim au niveau du C

`v32sim` est un simulateur et un débogueur en un seul outil. Avec `-L C --source`, il affiche une ligne de C à chaque arrêt, grâce aux fichiers de débogage ci-dessus. `-r` signifie « exécuter, ne pas attendre », et un fichier de commandes (`-C`) contient ce que vous taperiez. `-q` (batch) n'affiche que ce qu'affichent les commandes. La cartouche est compilée avec les informations de débogage :

```sh
$ NO_OPT=1 ./Make.sh
$ v32sim -q -L C --source --fast --seed=1 --input='RIGHT@5-60' -C session.cmd bin/catch.v32
```

`--input='RIGHT@5-60'` maintient RIGHT de la trame de cartouche 5 à la trame 60, `--seed=1` rend `rand()` reproductible, et `--fast` ne ralentit pas l'exécution à 60 trames par seconde. Les **commandes** qui comptent pour le C :

| Commande | Fait |
|---|---|
| `break FILE:LINE` (ou `break LINE`, `break FUNCTION`) | s'arrêter à la première instruction de la ligne ; une ligne sans code est reportée sur la suivante qui en a |
| `continue`, `run N` | continuer ; exécuter N trames |
| `step`, `next` | jusqu'à la **ligne** suivante (en mode C), `step` en entrant dans les appels et `next` en passant par-dessus |
| `finish`, `until [LINE]` | exécuter jusqu'au retour de la fonction ; sortir d'une boucle, ou exécuter jusqu'à une ligne |
| `bt`, `up`, `down`, `frame N` | la pile d'appels sous la forme `function (file:line)` ; sélectionner un cadre |
| `locals`, `print NAME`, `x NAME [COUNT]` | les variables du cadre sélectionné, avec leurs types ; une variable ; des mots à partir d'elle |
| `list [LINE]` | dix lignes de source autour de la ligne courante |
| `watch LOC OP VALUE [LABEL]`, `unwatch`, `watchlist` | s'arrêter quand une comparaison **devient** vraie : `watch score != 0 got_one` |
| `display/fmt X`, `expect LOC OP VALUE` | afficher quelque chose à chaque arrêt ; vérifier une valeur (pour les scripts) |
| `screenshot FILE`, `console` | un PNG de l'écran ; l'écran texte sous forme de texte |

Un nom dans un emplacement est une variable du cadre sélectionné ou une globale, et depuis v32sim `20261203-dev` un membre d'une variable structure peut être nommé avec des points : `print e.pos.y`, `x loc.pos 2`, `watch loc.hp > 20`. Ce qui n'est pas compris, c'est `->`, parce que les fichiers de débogage disent ce qu'est une variable, pas ce vers quoi pointe un pointeur : pour `drop->y`, lisez le pointeur avec `print drop`, ajoutez le décalage en mots du membre (`y` est le mot 1 d'un `Drop`, voir le `type=` dans `locals`) et utilisez `x` ou `watch` sur cette adresse. `display X` suit le cadre sélectionné, donc après `up` il affiche le `X` de l'appelant.

**Session A : un point d'arrêt par ligne, la pile, les variables.** Le programme est le `catch.c` sans modification.

```text
break catch.c:49
continue
bt
locals
next
next
list
```

```text
[break] 0x200000F7 (catch.c:49 in drop_update)
[breakpoint] triggered on 0x200000F7 (catch.c:49 in drop_update)
#0  drop_update (catch.c:49)
#1  game_update (catch.c:86)  [0x200001A6]
#2  main (catch.c:117)  [0x20000246]
#3  ?? [0x20000004]
#4  __boot (StubBios.asm:71)  [0x10000008]
drops = {0x00000000, 0x00000000, ... 0x000000C8, 0x00000000, 0x00000001, 0x00000001}    (struct:-:4{x:int@0;y:int@1;speed:int@2;active:int@3}[4], @0x00000001)
basket_x = 303    (int, @0x00000011)
score = 0    (int, @0x00000012)
missed = 0    (int, @0x00000013)
drop = 0x0000000D <drops+12>    (ptr, BP+2)
[next] catch.c:51 in drop_update:     if( drop->y < BASKET_Y )
[next] catch.c:52 in drop_update:         return 0;
     48	{
     49	    drop->y += drop->speed;
     50	
     51	    if( drop->y < BASKET_Y )
=>   52	        return 0;
```

Lisez-la comme une carte du programme : l'arrêt est dans `drop_update`, appelée depuis la ligne 86 de `game_update`, appelée depuis la ligne 117 de `main` ; les deux derniers cadres sont le démarrage du BIOS. `locals` montre les globales (les mots 1 à 0x13 de la RAM ; les quatre premiers mots sont la première goutte) puis le `drop` du cadre, un pointeur vers `<drops+12>`, la quatrième goutte. v32sim nomme `drops+12` parce qu'il sait que `drops` fait 4 mots par élément. Les `next` ont avancé jusqu'aux lignes 51 et 52 avec les arguments de `drop_update` déjà en place.

**Session B : un point de surveillance, pour trouver qui modifie une variable.** `score` passe de 0 à 1 quand une goutte est attrapée. Surveillez-la, et laissez le programme tourner jusqu'à ce que cela arrive :

```text
watch score != 0 got_one
continue
bt
print score
print basket_x
```

```text
Watchpoint set: [score] != 0x00000000 (got_one)
[wpoint] triggered: got_one [score] != 0x00000000 (current: 0x00000001 vs 0x00000000)
#0  game_update (catch.c:90)
#1  main (catch.c:117)  [0x20000246]
...
score(0x00000012): 0x00000001
basket_x(0x00000011): 0x0000023A
```

Le programme s'est arrêté **juste après** l'écriture, dans `game_update` (l'arrêt est affiché à l'instruction suivante, ligne 90, le `if( result < 0 )` après `score++`), avec le panier en 0x23A = 570. Un point de surveillance est la réponse à « qui écrit ceci ? » : pas de recherche dans le source, pas de `printf` à dix endroits. Il fonctionne aussi sur des adresses (`watch 0x00000012 != 0`), sur des registres (`watch SP <= 0x20000000 low_stack`) et sur des ports d'E/S. Une variable surveillée ralentit v32sim, puisqu'il vérifie à chaque instruction.

**Session C : un bogue trouvé à partir de son symptôme.** Compilez le jeu bogué avec la boîte à outils, `v32cc -g -DBUG=1 -DDEBUG=1 catch.c ...`. Dans `drop_spawn`, la vitesse est `rand() % 3`, donc 0, 1 ou 2 : une goutte qui reçoit 0 ne tombe jamais, et `ASSERT( drop->speed > 0 )` dans `game_update` le remarque. Sans débogueur, le programme affiche l'écran ci-dessous ; avec un point d'arrêt sur `dbg_fail`, la fonction qu'appelle l'assertion, la pile dit d'où cela vient.

![L'écran rouge d'assertion : ASSERT FAILED, catch.c, 85, drop->speed > 0](images/ch17-assert.png)

```text
break dbg_fail
continue
bt
up
print drop
x drops
```

```text
[breakpoint] triggered on 0x200002C3 (dbg.h:40 in dbg_fail)
#0  dbg_fail (dbg.h:40)
#1  game_update (catch.c:85)  [0x20000489]
#2  main (catch.c:117)  [0x20000530]
...
#1  game_update (catch.c:85)  [0x20000489]
85	        ASSERT( drop->speed > 0 );
drop(0x003FFFE8): 0x00000010
drops(0x00000004): 0x00000000
...
0x00000010: 0x000000C8
0x00000011: 0x00000000
0x00000012: 0x00000000
0x00000013: 0x00000001
```

`drop` est l'adresse 0x10, le quatrième `Drop` aux mots 0x10 à 0x13, et ses quatre mots sont `x = 200`, `y = 0`, `speed = 0` et `active = 1`. Une goutte active avec une vitesse nulle : le bogue est dans le code qui fixe `speed`, c'est-à-dire `drop_spawn` et rien d'autre (c'est la seule fonction qui met `active = 1`). Cela a pris trois commandes. La correction est le `1 +` de la ligne correcte.

**Débordement de pile, dans le débogueur et à l'écran.** `bug_stack.c` s'appelle récursivement à l'infini (ci-dessous). L'erreur du processeur est transmise au BIOS, qui la dessine. Avec le BIOS intégré à v32sim, l'écran d'erreur est du texte, donc `--console` l'affiche à la fin de l'exécution ; la « fault address » est l'**adresse de l'instruction qui a échoué**, et le fichier `.vbin.debug` la transforme en ligne :

```text
ERROR: STACK OVERFLOW
Program pushed too many values in the stack
and available RAM memory was exhausted.
Fault address       0x200002AF
...
V32ERR 0x00000004 0x200002AF 0x55C00000 0x200002AF
```

```text
$ grep 0x200002AF obj/bug_stack.vbin.debug
0x200002AF,bug_stack.c,12,sum_to
```

La ligne 12 de `bug_stack.c` est l'ouverture de `sum_to`. **Chaque erreur du processeur vous donne cette adresse**, et cette recherche en une ligne est ce que promettait le [chapitre 5](05-c-on-vircon32.fr.md#quand-le-cpu-vous-arrête).

> [!TIP]
> Tout dans v32sim n'est pas fait pour le C. `--heap` signale un tas qui grossit, mais seulement pour les cartouches **v32lua** (il lit les variables du tas de l'environnement d'exécution Lua). Pour un programme C, parcourez vous-même la liste de l'allocateur, comme le fait `bug_heap.c` (ci-dessous), ou utilisez `x`/`--dump` sur les variables de l'allocateur.

## Exécutions sans affichage

v32sim n'a pas besoin de fenêtre : `-r --fast` exécute la cartouche aussi vite que l'hôte le permet, `--max-frames=N` l'arrête, et tout ce qu'une personne regarderait peut être demandé sous forme de fichier ou de texte. Toutes ces options sont utilisées dans ce chapitre.

| Vous voulez | Option |
|---|---|
| une image de la trame 100 | `--screenshot-at=100 --screenshot-file=/tmp/x/shot-%d.png`. Les trames sont celles de la **cartouche** (0 est la première qu'elle exécute) |
| des boutons scriptés | `--input='A@50-52,RIGHT@100-160'` (`--input2=` pour le port 1) |
| le texte à l'écran | `--console` affiche l'écran texte de 64x18 à la fin de l'exécution (ce qu'a dessiné `print_at` avec la police du BIOS, et les écrans d'erreur) |
| des mots de RAM | `--dump=N@ADDR` affiche N mots à partir d'une adresse ou d'une variable (`--dump=3@basket_x` a affiché `570`, `0`, `1` : `basket_x`, `score`, `missed`) |
| où passe le temps | `--profile-by=function --profile-top=5` |
| des exécutions reproductibles | `--seed=N`, `--fixed-clock` |

Par exemple, les fonctions les plus coûteuses d'une exécution de `catch.c` sur 300 trames :

```text
$ v32sim -r --fast --seed=1 --max-frames=300 --profile-by=function --profile-top=5 bin/catch.v32
# 409144 instructions executed; hottest functions:
      152874  37.4%     39 addresses  print_at  (from 0x20000057)
       52630  12.9%     10 addresses  draw_region_at  (from 0x2000004A)
       44729  10.9%     80 addresses  game_update  (from 0x20000130)
       44560  10.9%     65 addresses  game_draw  (from 0x200001CE)
       36841   9.0%      7 addresses  select_region  (from 0x20000030)
```

Le dessin du texte représente **plus d'un tiers du travail**, un résultat qu'une supposition ne vous aurait pas donné (et la première chose à regarder quand un jeu riche en texte est lent ; le [chapitre 18](18-advanced-features.fr.md) mesure ce que rapporte ce genre de changement). Une instruction coûte un cycle ([asmref](../asmref.fr.md#déroulement-dune-trame)), donc ces nombres sont aussi les nombres de cycles de l'exécution. La mesure intégrée à la compilation de débogage (section suivante) indique 6 729 cycles pour une trame, 2 % des 250 000.

Une **exécution qui affiche** est aussi un test. `--batch` prend des commandes sur l'entrée standard, `expect LOC OP VALUE` échoue avec le code de sortie 1, et `--expect-reach LABEL` indique quel code l'exécution doit atteindre ; ensemble, ils font d'une session enregistrée un test de non-régression. Les détails sont dans le README de v32sim (« Running Unattended »).

## La boîte à outils : dbg.h

Il y a des choses pour lesquelles vous ne voulez pas de débogueur : un nombre que vous voulez voir à chaque trame, une vérification qui arrête le jeu dès que les données sont fausses, une pause. [`dbg.h`](examples/ch17-debug/dbg.h) est un en-tête de 100 lignes qui fait cela, et ne se compile en **rien** à moins de donner `-DDEBUG=1`, donc la compilation de diffusion utilise le même source :

| Macro | Fait | Coût dans une compilation de diffusion |
|---|---|---|
| `DBG_BEGIN()` | en premier dans la trame : L met en pause, R avance d'**une trame** pendant la pause, L reprend | aucun |
| `DBG_INT( x )` | ajoute une ligne jaune `x: value` à une surimpression (le nom est produit avec `#x`) | aucun |
| `DBG_END()` | en dernier avant `end_frame()` : dessine la surimpression et la mesure des cycles (`cycles last frame`, `percent of budget`) | aucun |
| `ASSERT( c )` | si `c` est faux, s'arrête pour toujours sur un écran rouge avec le fichier, la ligne et la condition | aucun |

`catch.c` les utilise en une poignée de lignes (`DBG_BEGIN()` en haut de la boucle, trois `DBG_INT`, `DBG_END()`, un `ASSERT`). Voici l'écran de la compilation `-DDEBUG=1`, mise en pause par L à la trame de cartouche 20 (`--input='L@20-21'`) et capturée à la trame 30 :

![catch avec la surimpression : score 0, missed 0, basket_x 285, cycles last frame 6729, percent of budget 2, et PAUSED en rouge](images/ch17-overlay.png)

La macro `ASSERT` est la leçon :

```c
#define ASSERT( c )    do { if( !( c ) ) dbg_fail( __FILE__, __LINE__, #c ); } while( 0 )
```

`__FILE__` et `__LINE__` sont l'endroit de l'**utilisation**, et `#c` est le texte de la condition : c'est pourquoi l'écran rouge peut afficher `drop->speed > 0`. `do { ... } while( 0 )` fait de la macro une seule instruction, donc `if( x ) ASSERT( y ); else ...` signifie toujours ce qu'il dit. Et `dbg_fail` boucle sur `end_frame()` au lieu d'arrêter la machine : l'écran reste affiché et la cartouche garde sa cadence de trames, donc une capture d'écran, ou la fenêtre d'un émulateur, montre le message. L'avance trame par trame est faite des mêmes ingrédients : `end_frame()` dans une boucle pendant la pause montre la dernière image, et R sort de la boucle pour une trame.

Mesure des cycles : `get_cycle_counter()` ([chapitre 6](06-game-loop-and-timing.fr.md#mesurer-avec-le-compteur-de-cycles)) lu dans `DBG_END` donne les cycles utilisés jusque-là par la trame, et il est affiché à la trame **suivante**, puisque dessiner la surimpression consomme aussi des cycles.

## Une méthode

L'essentiel du débogage n'a rien d'astucieux. Ce sont les mêmes quatre gestes, dans l'ordre qui coûte le moins :

```mermaid
flowchart TD
    A["Voir le symptôme"] --> B["Réduire : le plus petit programme qui le montre"]
    B --> C["Regarder : l'afficher, ou s'arrêter et le lire"]
    C --> D{"Connaissez-vous la première valeur fausse ?"}
    D -->|"non"| E["Couper en deux : une assertion, ou surveiller la variable"]
    E --> C
    D -->|"oui"| F["Corriger une seule chose, recompiler, vérifier que le symptôme a disparu"]
```

1. **Réduire.** Coupez tant que l'échec persiste : les programmes de la galerie des bogues sont le résultat de ce travail, de trente à quatre-vingts lignes chacun. Un programme plus petit se recompile plus vite, a moins de suspects, et peut être publié dans un ticket. Souvent, le fait de réduire trouve le bogue.
2. **Afficher sur le terminal texte.** Avec `--hosted`, le `printf` de la bibliothèque C écrit sur un terminal texte de 80x24 ([chapitre 15](15-the-c-library.fr.md#ce-que-fait---hosted)) : [`trace.c`](examples/ch17-debug/trace.c) appelle `v32_stdio_terminal()` une fois puis affiche une ligne pour chaque trame d'une boucle.

   ![Le terminal texte : dix lignes « frame N: speed S » et « speed_after( 10 ) = 19 », puis « [Press START] »](images/ch17-trace.png)

   Les nombres répondent à une question rien qu'en les lisant : ici, la vitesse augmente de `1 + i / 4`, une division entière (qui vaut 0 pour `i < 4`), et la courbe s'infléchit à la trame 4 là où vous ne vous y attendiez pas. Sans `--hosted`, le `say.h` de ce chapitre (un tampon de lignes de 64x18 dessiné avec `print_at`) ou la surimpression de `dbg.h` font le même travail dans l'environnement d'origine.
3. **Faire une assertion, avec un arrêt.** Un `ASSERT` énonce ce que vous croyez, là où vous le croyez. Le premier qui se déclenche est plus près du bogue que ne l'est le symptôme. Placez-en à l'entrée des fonctions qui prennent des pointeurs et des index.
4. **Avancer trame par trame.** Mettez en pause au moment du symptôme (`DBG_BEGIN` avec L, ou un point d'arrêt v32sim) et avancez d'une trame (R, ou `run 1`), avec `DBG_INT` sur les variables suspectes. Un bogue qui « arrive à un moment donné » devient un bogue qui arrive à la trame 212.
5. **Surveiller une variable.** Quand la mauvaise valeur est là et que vous ne savez pas qui l'y a mise : `watch x != 0`, la session B ci-dessus.

Ajoutez une habitude : **recompilez avec la même entrée**. `--seed=N` et `--input=` rendent une exécution reproductible, ce qui transforme « ça a planté une fois » en test.

## La galerie des bogues

Les programmes ci-dessous sont les bogues qu'appelle une machine à mots. Chacun est un programme complet de `examples/ch17-debug/` avec une correction `-D FIXED=1` ; chacun a été compilé, exécuté sur v32sim et son écran lu. Les nombres affichés sont la vraie sortie du programme, sauf quand une phrase indique qu'ils ont été déduits de l'assembleur.

### NULL vaut -1, et la mémoire non initialisée vaut 0

![bug_null : (int)NULL: -1 ; target is set: reading it is not safe ; target as number: 0](images/ch17-null.png)

`bug_null.c` a une globale `Target* target;` que rien n'affecte. La RAM démarre à zéro, et `NULL` vaut **-1**, donc `target` vaut **0, une adresse valide**, et `if( target )` est vrai : le programme dit « target is set ». Sur une machine où NULL vaut 0, ce test serait faux et le bogue n'existerait pas. La correction est la déclaration `Target* target = NULL;`, qui fait que le test signifie ce qu'il dit. Avec `-D CRASH=1`, la version corrigée lit `target->x` à travers le vrai NULL, **-1**, et s'arrête sur l'écran de lecture mémoire invalide du BIOS (`Fault address 0x20000323` sur v32sim, que le fichier `.vbin.debug` associe à `bug_null.c`, ligne 36, `target->x`), là où la version boguée lit le mot 0 et continue avec des données sans signification. Lisez le [chapitre 5](05-c-on-vircon32.fr.md#null-et-les-pointeurs).

### Mémoire non initialisée

![bug_uninit : sum_to( 4 ), want 10: 111 ; first_of_three(), want 0: 203 ; clamp_or_not( -5 ), want 0: 301](images/ch17-uninit.png)

Trois fonctions lisent ce qu'elles n'ont jamais écrit : une locale `total`, un élément d'un tableau local, et une variable qu'une branche sautée aurait dû affecter. Les résultats (111, 203 et 301) ne sont pas aléatoires : ce sont des **restes d'appels précédents** dans les mêmes mots de la pile. `scribble( 100 )` stocke 101, 102 et 103 dans ses trois locales et se termine ; `sum_to` réutilise ensuite les mêmes mots, donc `total` commence à 101 (la première locale de `scribble`) et la boucle ajoute 10 : 111. `first_of_three()` lit le mot qui était la troisième locale de `scribble( 200 )`, 203, et `clamp_or_not( -5 )` saute son affectation et renvoie ce qui était la première locale de `scribble( 300 )`, 301. C'est la nature de ce bogue : il est reproductible sur une console et faux d'une façon qui dépend de ce qui s'est exécuté avant, donc ajouter un `printf` peut changer le symptôme. `-Wall` trouve le premier (`bug_uninit.c:27:9: warning: 'total' is used uninitialized [-Wuninitialized]`) et pas les deux autres : **`-Wall` ne remplace pas l'initialisation**. Donnez une valeur à chaque locale là où elle est déclarée.

### Un élément de trop

![bug_offbyone : lives before 3 ; addresses of slots 0x482, slots+4 0x486, lives 0x486 ; lives after 104](images/ch17-offbyone.png)

`slots[ 4 ]` est suivi en RAM par `lives` : le programme affiche les adresses, `slots + 4` et `&lives` sont le même mot, 0x486. Une boucle `for( i = 0; i <= 4; i++ ) slots[ i ] = 100 + i;` écrit cinq mots, et le cinquième, `slots[ 4 ]`, **est** `lives` : il est passé de 3 à 104. Il n'y a pas de vérification des bornes et le mot au-delà est une autre variable, généralement une globale déclarée à la ligne suivante, donc le symptôme apparaît loin de la cause. Un point de surveillance sur `lives` (`watch lives != 3`) s'arrête sur l'écriture et `bt` montre la boucle. La correction est `<`. Habitude utile : dimensionnez les boucles avec `sizeof( array ) / sizeof( array[ 0 ] )` ou une constante `COUNT` utilisée à la fois dans la déclaration et dans la boucle.

### Signé contre non signé, et les décalages

![bug_signed : -8 >> 1 (int) -4 ; (unsigned) 2147483644 ; -7 / 2 -3 ; -7 % 4 -3 ; 1 << 31 -2147483648 ; -1 < 1u 0 ; passes of the countdown 9](images/ch17-signed.png)

L'écran est la leçon. `-8 >> 1` vaut -4 pour un `int` : le processeur n'a qu'un décalage à droite **logique**, v32cc construit le décalage arithmétique avec six instructions, et pour un `unsigned` le décalage logique est exactement le bon, ce qui donne 2147483644. `/` et `%` **arrondissent vers zéro** : `-7 / 2` vaut -3 et `-7 % 4` vaut -3, et non -4 et 1. `1 << 31` est le bit de signe, donc un nombre négatif. La comparaison d'un `int` négatif avec un `unsigned` est **fausse**, parce qu'elle se fait en non signé. La comparaison est en réalité `-7 < 1u` (l'étiquette dit -1) : tout nombre négatif est plus grand que 1 en non signé. La dernière ligne est un compte à rebours `for( unsigned i = 3; i >= 0; i-- )` : `i >= 0` est toujours vrai pour un `unsigned`, donc après 3, 2, 1 et 0 le compteur reboucle à 4294967295 et la boucle continue ; le programme l'arrête avec une `guard` au neuvième passage, et la correction (un `i` signé) s'arrêterait au quatrième. `-DFIXED=1` utilise un `i` signé. La règle : **un index qui descend jusqu'à zéro est signé**.

### float contre int

![bug_float : 1 / 2: 0 ; (int)-1.5: -1 ; floor( -1.5 ): -2 ; lerp( 0, 10, 0.25 ): 2 alors que 2.5 est correct](images/ch17-float.png)

Trois faux pas sur un seul écran. `float half = numerator / denominator;` divise d'abord les entiers, donc **0** ; le flottant à gauche ne fait que recevoir le résultat (correction : `(float)numerator / denominator`). `(int)-1.5` vaut **-1**, vers zéro, alors que `floor( -1.5 )` vaut -2 : voyez lequel vous voulez. Le troisième est celui que le compilateur a repéré : `lerp( 0, 10, 0.25 )` est appelée avant que `lerp` soit déclarée, d'où `bug_float.c:33:43: warning: implicit declaration of function 'lerp' [-Wimplicit-function]`. Sans prototype, le compilateur ne sait pas que les paramètres sont des flottants, donc il passe les mots entiers 0 et 10 **tels quels** (le code généré est `mov R0, 10` pour le deuxième argument, alors qu'un flottant 10.0 est le mot `0x41200000`), et le troisième est le flottant 0.25. Ce que `lerp` en fait est une **réponse presque juste pour une mauvaise raison**. Les mots 0 et 10, lus comme des flottants, valent 0.0 et un nombre dénormalisé dont la représentation binaire est 10, et sur une unité de calcul flottant, l'arithmétique sur les dénormalisés est linéaire en ces représentations binaires, donc `from + (to - from) * t` donne un mot qui est l'*entier* qu'aurait été la somme. L'appel traite ensuite le mot renvoyé comme un `int` (la déclaration implicite dit `int lerp()`) et le convertit avec `cif`, qui transforme cet entier en le flottant que vous voyez. Ainsi, `lerp( 0, 10, 0.5 )` affiche par hasard 5, ce qui est juste et cache le bogue ; avec `t = 0.25`, l'écran affiche **2** là où 2.5 est correct (le produit 2.5 n'a pas de partie fractionnaire à conserver dans une représentation binaire), et la compilation corrigée affiche 2.5. Le bogue est invisible précisément quand la réponse se trouve être un nombre entier, ce qui est le pire cas. La correction est un prototype (il est sous `FIXED`), et la règle est de **ne jamais ignorer l'avertissement**.

### Le `end_frame()` oublié et la trame trop longue

Deux bogues de trame, tous deux traités là où la trame est expliquée ([chapitre 6](06-game-loop-and-timing.fr.md#à-quoi-ressemble-un-dépassement)) : une boucle sans `end_frame()` ne laisse jamais la console présenter une trame, et une trame qui a besoin de plus de 250 000 cycles déborde sur la suivante. Pour le second, la mesure des cycles de `dbg.h` est l'outil : un `percent of budget` supérieur à 100 signale une trame qui a débordé. Mettez la mesure dans le jeu dès le début et surveillez-la au fur et à mesure que vous ajoutez des choses.

### Profondeur de pile

![bug_stack : sum_to( 10 ): 55 ; press A to call sum_to( -1 )](images/ch17-stack.png)

`sum_to( n )` s'arrête à `n == 0` : appelée avec 10, elle vaut 55 et l'écran attend. Appuyez sur A et elle appelle `sum_to( -1 )`, qui n'atteint jamais 0. Chaque appel coûte un cadre de quelques mots, et quand SP passerait sous le mot 0, le processeur lève un **StackOverflow**, qui est l'écran d'erreur montré dans la session « Débordement de pile » plus haut, à la ligne 12. La pile ne s'arrête pas plus tôt : elle traverse le tas et les globales en descendant, donc le programme peut être corrompu bien avant l'erreur. La correction est `n <= 0` ; la leçon est qu'une récursion a besoin d'une sortie que **chaque** entrée atteint. La première exécution avec le bouton A maintenu (`--input='A@50-52'`) se termine sur l'écran d'erreur du débordement de pile.

### Le tas

![bug_heap : levels loaded: 20, heap blocks: 21, free words in heap: 97068, the last malloc returned NULL](images/ch17-heap.png)

`load_level()` alloue un niveau de 100 000 mots à chaque appui sur A et ne libère jamais le précédent. Le tas de la bibliothèque est une liste de blocs ; `bug_heap.c` a deux utilitaires qui la parcourent (`heap_blocks()`, `heap_free_words()`) pour que l'écran puisse le dire. Après 30 appuis sur A, **20** niveaux sont chargés (20 blocs plus un bloc libre à la fin), 97 068 mots sont libres, et le dernier `malloc` a renvoyé **NULL**. La mémoire libre restante ne suffit pas, parce qu'un bloc est contigu. Avec `-DFIXED=1`, il libère d'abord l'ancien niveau, et les mêmes 30 appuis se terminent avec 30 niveaux chargés, 2 blocs dans le tas et 1 997 144 mots libres (capture de cette exécution : [`images/ch17-heap-fixed.png`](images/ch17-heap-fixed.png)). Le comportement du tas, `free` et les arènes sont traités au [chapitre 15](15-the-c-library.fr.md#malloc-sur-cette-machine) et dans [les arènes](15-the-c-library.fr.md#arènes--v32arenah) : un jeu qui connaît son plus grand niveau devrait allouer une seule fois.

## Erreurs courantes

- **Déboguer la compilation optimisée.** Les variables vivent dans des registres, les lignes sont fusionnées. Compilez la cartouche de débogage sans optimisation (`NO_OPT=1 ./Make.sh`), et ne comparez avec la jumelle que pour les performances.
- **Un `print` dans une boucle qui tourne 60 trames par seconde.** Une ligne affichée à chaque trame est illisible, et un écran plein de texte `print_at` coûte un tiers de la trame. Affichez au changement, ou une trame sur 30.
- **Faire confiance à un `-Wall` silencieux.** Il ne voit ni les éléments de tableau non initialisés ni une branche sautée.
- **Lire à la lettre la colonne d'une erreur.** Elle indique où en était l'analyseur, pas où vous vous êtes trompé.
- **Corriger la deuxième erreur en premier.** Corrigez la première, recompilez, regardez de nouveau.
- **Laisser `ASSERT` dans la compilation de production.** `dbg.h` ne compile rien sans `-DDEBUG=1` ; c'est tout l'intérêt. Une vérification qui doit rester est un `if` avec une réaction visible.
- **Surveiller une variable et oublier d'arrêter de la surveiller.** v32sim vérifie chaque instruction tant qu'un point de surveillance existe.
- **S'attendre à une capture d'écran du démarrage du BIOS.** Les captures d'écran comptent les trames de la **cartouche** : la trame 0 est la première qu'exécute la cartouche.

## Aide-mémoire

| Tâche | Commande |
|---|---|
| voir toutes les sortes d'avertissements | `v32cc --list-warnings` |
| avertissements standard | `-Wall -Wint-conversion --warn-error=implicit-function` |
| compilation de débogage | `v32cc -g prog.c -o obj/prog.asm --rom-xml obj/prog.xml` puis `NO_OPT=1 ./Make.sh` |
| s'arrêter à une ligne | `v32sim -L C --source -b prog.c:49 bin/prog.v32` ou `break prog.c:49` dans un fichier de commandes |
| qui l'écrit | `watch score != 0 name` |
| ce qu'il y a à l'écran, en texte | `--console` |
| une image | `--screenshot-at=100 --screenshot-file=x-%d.png` |
| la ligne d'une erreur CPU | `grep 0xADDRESS obj/prog.vbin.debug` |
| des mots de RAM | `--dump=N@NAME` |
| les fonctions les plus chaudes | `--profile-by=function --profile-top=5` |
| boîte à outils | `-DDEBUG=1` avec `dbg.h` |

Les outils : le README de v32sim et `docs/USAGE.md` (le langage de commandes du débogueur, le débogage au niveau source, les scripts). La vue au niveau assembleur, les registres et les codes d'erreur du CPU se trouvent dans [la référence de l'assembleur](../asmref.fr.md#codes-derreur-du-cpu).

---

← [16. Remplacer le compilateur d'origine](16-replacing-the-stock-compiler.fr.md) · [Index](README.fr.md) · [18. Optimisation et fonctionnalités avancées](18-advanced-features.fr.md) →
