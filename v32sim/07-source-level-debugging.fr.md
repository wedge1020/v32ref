[English](07-source-level-debugging.md) | [Español](07-source-level-debugging.es.md) | **Français**

# 7. Débogage au niveau du source

Jusqu'ici, chaque arrêt était une instruction : `[2000003D] MOV R0, 0x00000000`, avec une ligne du source à côté quand vous l'aviez demandée. C'est la bonne vue pour l'assembleur. Pour un programme écrit en C, en C++ ou en Lua, les instructions machine sont l'affaire du compilateur, et vous voulez vous arrêter sur des **lignes**, avancer **ligne par ligne**, voir les **appels** qui ont mené là où vous êtes, et lire les **variables** par leur nom. v32sim fait tout cela quand le programme a été compilé avec des informations de débogage. Ce chapitre montre comment, sur un petit jeu en C, et ce qui change pour l'assembleur.

Il vous faut v32cc (ainsi que v32as et `packrom`) pour construire l'exemple. Le [chapitre 17](../v32cc/17-debugging.fr.md) de la série v32cc utilise le même jeu, côté C. Ce chapitre-ci se place du côté du débogueur : ce que fait exactement chaque commande, et pourquoi.

## Sommaire

- [Qui écrit les informations de débogage](#qui-écrit-les-informations-de-débogage)
- [Le programme : catch](#le-programme--catch)
- [Pas par instruction et pas par ligne](#pas-par-instruction-et-pas-par-ligne)
- [next, ligne par ligne](#next-ligne-par-ligne)
- [Sortir d'une boucle : until](#sortir-dune-boucle--until)
- [La pile : bt, up, down, frame](#la-pile--bt-up-down-frame)
- [Les variables : locals, print, x](#les-variables--locals-print-x)
- [Les pointeurs](#les-pointeurs)
- [Sortir d'une fonction : finish](#sortir-dune-fonction--finish)
- [Dans la bibliothèque](#dans-la-bibliothèque)
- [L'assembleur dans un mode source](#lassembleur-dans-un-mode-source)
- [Le code optimisé](#le-code-optimisé)
- [Résumé](#résumé)

## Qui écrit les informations de débogage

Seul l'assembleur connaît l'adresse de chaque instruction : les fichiers de débogage viennent donc toujours de l'**assembleur** (v32as avec `-g`, ou le `assemble -g` d'origine). Le rôle d'un compilateur est de laisser des **marqueurs** dans l'assembleur qu'il écrit : des lignes de commentaire comme `;@src catch.c:49`, qui disent de quelle ligne du source viennent les instructions qui suivent, et des lignes `;@var`, qui disent où vit chaque variable. L'assembleur les transforme en fichiers placés à côté du `.vbin` :

```mermaid
flowchart LR
    C["catch.c"] -->|"v32cc -g"| A["catch.asm<br/>marqueurs ;@src ;@var"]
    L["game.lua"] -->|"v32lua -g"| A
    X["game.cpp"] -->|"v32c++ -g --compiler=v32cc"| A
    A -->|"v32as -g"| F[".vbin.debug  lignes<br/>.vbin.vars  variables<br/>.vbin.sym  étiquettes"]
    F --> S["v32sim"]
```

| Fichier | Contient | Sert à |
|---|---|---|
| `NAME.vbin.debug` | une ligne par instruction : adresse, fichier, ligne, fonction | les lignes, `break FILE:LINE`, `step` et `next` par ligne, `bt` |
| `NAME.vbin.vars` | chaque variable : où elle est valide, où elle vit (une adresse de RAM ou `BP+N`), son type | `locals`, et les noms C dans `print`, `x`, `watch`, `display` |
| `NAME.vbin.sym` | chaque étiquette avec son adresse et sa taille | les étiquettes dans `print`, `x`, `break` |
| `NAME.asm.sym`, `NAME.asm.debug` | les fichiers de symboles et de lignes propres à v32cc | les globales C ; la table des lignes d'une sortie du compilateur assemblée sans marqueurs |

v32sim les trouve tout seul à côté de la cartouche, dans son dossier `obj/` ou `../obj/`, ou dans `obj/` ou le dossier courant ([chapitre 1](01-introduction.fr.md#la-place-de-v32sim-dans-la-chaîne-doutils)). `--debug-dir=DIR` ajoute un dossier où chercher en premier, et `-n` fait ignorer tous ces fichiers par v32sim. Ils ne font pas partie de la cartouche : une compilation `-g` exécute exactement le même programme, de la même taille.

## Le programme : catch

[`examples/catch/catch.c`](examples/catch/catch.c) est le jeu du chapitre 17 de la série v32cc, recopié ici : des gouttes tombent, et un panier les rattrape. Quatre `Drop`, quelques globales et trois fonctions nous intéressent ici :

```c
typedef struct
{
    int x;
    int y;
    int speed;          // pixels par trame
    int active;         // 1 tant qu'elle tombe
} Drop;

Drop drops[ DROP_COUNT ];
int  basket_x = 285;
int  score = 0;
int  missed = 0;

int drop_update( Drop* drop )            // ligne 47
{
    drop->y += drop->speed;              // ligne 49
    ...
void game_update( void )                 // ligne 63
{
    ...
    for( int i = 0; i < DROP_COUNT; i++ )                // ligne 73
    {
        Drop* drop = &drops[ i ];
        if( !drop->active )
        {
            if( rand() % 30 == 0 )                       // ligne 79
                drop_spawn( drop );
            continue;                                    // ligne 82
        }
        ASSERT( drop->speed > 0 );
        int result = drop_update( drop );                // ligne 86
        ...
```

Compilez-le avec `-g`, et sans le jumeau optimisé (`NO_OPT=1` ; voir [Le code optimisé](#le-code-optimisé) pour savoir pourquoi) :

```sh
$ cd examples/catch
$ v32cc -g catch.c -o obj/catch.asm --rom-xml obj/catch.xml
$ NO_OPT=1 ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ head -n 3 obj/catch.vbin.vars
var,0x20000000,0x2000026B,drops,@0x00000001,struct:-:4{x:int@0;y:int@1;speed:int@2;active:int@3}[4],-,0
var,0x20000000,0x2000026B,basket_x,@0x00000011,int,-,0
var,0x20000000,0x2000026B,score,@0x00000012,int,-,0
```

Les premières lignes de `.vars` sont les globales, valides dans tout le programme : `drops` à l'adresse de RAM 1, avec son type détaillé, `basket_x` à `0x11` et `score` à `0x12`.

Le jeu utilise `rand()` : chaque session est donc lancée avec `--seed=1`, pour que les gouttes tombent toujours de la même façon (le chapitre 9 porte sur les exécutions reproductibles). Les sessions de [`examples/catch/sessions/`](examples/catch/sessions/) sont lancées avec `-q`, le mode batch du chapitre 9. Il omet les invites et les lignes d'instruction en hexadécimal, et ne montre que les arrêts et ce qu'affichent les commandes, ce qui convient à un langage fait de lignes. Ce chapitre montre donc d'abord les commandes de chaque session, puis sa sortie.

## Pas par instruction et pas par ligne

Dans son mode par défaut, `asm`, v32sim avance instruction par instruction quel que soit le langage. Les **modes source** font avancer `step` et `next` ligne par ligne. `set mode = C` (ou `lua`, ou `src` pour n'importe quel langage) bascule au cours d'une session, et `-L C` le fait dès le départ. Voici [`sessions/modes.cmd`](examples/catch/sessions/modes.cmd), lancé en interactif avec `v32sim --seed=1 bin/catch.v32 < sessions/modes.cmd` :

```text
v32sim> break drop_update
v32sim> continue
[breakpoint] triggered on 0x200000F5 (catch.c:47 in drop_update)
[200000F5] 55 C0 00 00 PUSH  R14
v32sim> set source=true
  C catch.c:47: int drop_update( Drop* drop )
[200000F5] 55 C0 00 00 PUSH  R14
v32sim> step
[200000F6] 4D DE 40 00 MOV   R14,             R15
v32sim> set mode = C
v32sim> step
[step] catch.c:49 in drop_update:     drop->y += drop->speed;
[200000F7] 4E 1D 00 00 MOV   R0,              [R14+2]
[200000F8] 00 00 00 02
v32sim> step
[step] catch.c:51 in drop_update:     if( drop->y < BASKET_Y )
[20000103] 4E 1D 00 00 MOV   R0,              [R14+2]
[20000104] 00 00 00 02
v32sim> step
[step] catch.c:52 in drop_update:         return 0;
v32sim>
[step] catch.c:60 in drop_update: }
```

`break drop_update` s'est arrêté sur la première instruction de la fonction, `push R14` : R14 est BP, et c'est le début du **prologue** de la fonction, qui met en place son cadre de pile. Le premier `step`, en mode `asm`, a exécuté cette seule instruction. Après `set mode = C`, chaque `step` a exécuté une ligne entière, quel que soit son nombre d'instructions, et affiché `[step] FILE:LINE in FUNCTION: TEXT`. La ligne vide a répété le `step`, comme au chapitre 3. `set source=true` a affiché la ligne de C au-dessus de la ligne d'instruction (dans un mode source, la ligne `[step]` la montre déjà). Les lignes d'instruction que v32sim répète après `set` sont omises ici.

Utilisez le mode `asm` pour l'assembleur, et pour voir ce qu'est devenue une ligne de C. Utilisez un mode source pour tout le reste.

## next, ligne par ligne

`next`, dans un mode source, exécute jusqu'à la ligne suivante **de cette fonction**, en exécutant jusqu'au bout tout appel rencontré en chemin. Voici [`sessions/lines.cmd`](examples/catch/sessions/lines.cmd), avec `-L C` :

```text
tbreak game_update
continue
next
...                     (eleven nexts)
print/d i
```

```text
[tbreak] triggered on 0x20000130 (catch.c:63 in game_update)
[next] catch.c:65 in game_update:     select_gamepad( 0 );
[next] catch.c:66 in game_update:     basket_x += BASKET_STEP * ( gamepad_right() > 0 ) - BASKET_STEP * ( gamepad_left() > 0 );
[next] catch.c:68 in game_update:     if( basket_x < 0 )
[next] catch.c:70 in game_update:     if( basket_x > screen_width - BASKET_WIDTH )
[next] catch.c:73 in game_update:     for( int i = 0; i < DROP_COUNT; i++ )
[next] catch.c:75 in game_update:         Drop* drop = &drops[ i ];
[next] catch.c:77 in game_update:         if( !drop->active )
[next] catch.c:79 in game_update:             if( rand() % 30 == 0 )
[next] catch.c:82 in game_update:             continue;
[next] catch.c:75 in game_update:         Drop* drop = &drops[ i ];
[next] catch.c:77 in game_update:         if( !drop->active )
i(0x003FFFEB)/d: 1
```

Lisez-le comme une trace du chemin suivi par le programme. Les lignes 69 et 71 ont été sautées : le panier est à l'intérieur de l'écran, aucun des deux `if` n'a donc été pris. La ligne 66 a appelé trois fonctions et la ligne 79 a appelé `rand()`, et `next` a exécuté chaque appel jusqu'au bout. La première goutte n'est pas active et `rand() % 30` ne valait pas 0 : la boucle a donc continué avec `continue` (ligne 82) et est revenue à la ligne 75 pour la deuxième goutte, `i` = 1.

Comment `next` sait qu'un appel est terminé : il note le pointeur de pile au moment du `call` et attend une instruction de cette fonction avec le pointeur de pile revenu à cette valeur. Il fonctionne donc avec la récursion, où la même fonction est à la fois appelante et appelée, et il ne dépend pas des cadres de pile.

## Sortir d'une boucle : until

Parcourir une boucle quatre fois pour la dépasser est fastidieux. **`until`** est un `next` qui ne s'arrête que sur une ligne **plus loin** que la ligne courante. Un saut vers le haut de la boucle ne compte pas : `until` sur la dernière ligne du corps d'une boucle exécute donc les passages restants et s'arrête après la boucle. Voici [`sessions/loop.cmd`](examples/catch/sessions/loop.cmd) :

```text
tbreak catch.c:82
continue
print/d i
list
until
until
```

```text
[tbreak] 0x2000019D (catch.c:82 in game_update)
[tbreak] triggered on 0x2000019D (catch.c:82 in game_update)
i(0x003FFFEB)/d: 0
     78	        {
     79	            if( rand() % 30 == 0 )
     80	                drop_spawn( drop );
     81	
=>   82	            continue;
     83	        }
     84	
     85	        ASSERT( drop->speed > 0 );
     86	        int result = drop_update( drop );
     87	
[until] catch.c:93 in game_update: }
[until] catch.c:118 in main:         game_draw();
```

À `i` = 0, sur la ligne 82, `until` a exécuté les passages pour les gouttes 0 à 3 et s'est arrêté à la ligne 93, la fin de `game_update`. Un second `until` a quitté la fonction et s'est arrêté dans `main`, sur la ligne qui suit l'appel. `until` s'arrête quand la fonction retourne, comme `next`.

`list` affiche dix lignes autour de la ligne courante, avec `=>` devant celle-ci. Un nouveau `list` affiche les dix suivantes, et `list LINE`, `list FILE:LINE` et `list FUNCTION` affichent d'autres endroits. `until FILE:LINE` (ou `until LINE`) exécute jusqu'à cette ligne, ou jusqu'au retour de la fonction, selon ce qui arrive en premier : « exécuter jusqu'ici », sans poser de point d'arrêt.

## La pile : bt, up, down, frame

Un numéro de ligne dit où se trouve le programme. La **pile** dit comment il y est arrivé. [`sessions/frames.cmd`](examples/catch/sessions/frames.cmd) s'arrête dans `drop_update` pour une goutte active :

```text
break catch.c:49
continue
bt
```

```text
[break] 0x200000F7 (catch.c:49 in drop_update)
[breakpoint] triggered on 0x200000F7 (catch.c:49 in drop_update)
#0  drop_update (catch.c:49)
#1  game_update (catch.c:86)  [0x200001A6]
#2  main (catch.c:117)  [0x20000246]
#3  ?? [0x20000004]
#4  __boot (StubBios.asm:71)  [0x10000008]
```

`bt` (`backtrace`) liste les **cadres** (*frames*), de la fonction en cours (#0) jusqu'à ses appelants. Chaque ligne donne la fonction, la ligne où elle se trouve (pour #0) ou d'où elle a fait l'appel (pour les autres), et l'adresse de retour. Lisez-la depuis le bas : le `__boot` du BIOS a appelé le code de démarrage de la cartouche à `0x20000004`, qui n'a pas de source (`??` : c'est le démarrage propre à v32cc, pas une ligne de votre programme). Celui-ci a appelé `main`, qui à la ligne 117 a appelé `game_update`, qui à la ligne 86 a appelé `drop_update`.

v32sim trouve les cadres en suivant la **chaîne des BP**. Le prologue de chaque fonction v32cc et v32lua empile le BP de l'appelant et fait pointer BP sur la valeur sauvegardée : `[BP]` est donc le BP de l'appelant et `[BP+1]` l'adresse de retour. v32sim reconnaît les instructions du prologue et de l'épilogue, si bien que `bt` est juste même sur la première instruction d'une fonction. Pour un programme en assembleur, `bt` liste plutôt les `call`, car les routines écrites à la main ont rarement de tels cadres.

`frame N` sélectionne le cadre N, et `up` et `down` se déplacent d'un cadre vers l'extérieur ou vers l'intérieur. Le cadre sélectionné décide des variables que voient `locals`, `print` et `x`, et de l'endroit où agissent `list` et `finish`.

## Les variables : locals, print, x

`locals` liste ce qui est visible dans le cadre sélectionné : les globales, puis les paramètres et les variables locales du cadre, chacun avec sa valeur, son type et son emplacement. La même session, à la ligne 49 :

```text
locals
```

```text
drops = {0x00000000, 0x00000000, ... 0x000000C8, 0x00000000, 0x00000001, 0x00000001}    (struct:-:4{x:int@0;y:int@1;speed:int@2;active:int@3}[4], @0x00000001)
basket_x = 285    (int, @0x00000011)
score = 0    (int, @0x00000012)
missed = 0    (int, @0x00000013)
drop = 0x0000000D <drops+12>    (ptr, BP+2)
```

(Les 16 mots de `drops` sont abrégés ici.) L'emplacement est soit `@ADDRESS`, un mot de RAM fixe pour une globale, soit `BP+N` / `BP-N`, une case du cadre : un paramètre au-dessus de BP (`drop` à `BP+2`, après le BP sauvegardé et l'adresse de retour), une variable locale en dessous. Le type détaille la structure : quatre membres `int` aux décalages de mot 0 à 3 ; chaque `Drop` fait donc quatre mots, et `drops` seize.

Un cadre plus haut, dans `game_update` :

```text
up
locals result
print/d i
```

```text
#1  game_update (catch.c:86)  [0x200001A6]
86	        int result = drop_update( drop );
result = 536871530    (int, BP-3)
i(0x003FFFEB)/d: 3
```

`locals NAME` affiche une seule variable. `result` contient n'importe quoi : la ligne 86 est toujours en cours, `drop_update` n'a pas retourné, et la case contient ce qu'y a laissé une utilisation antérieure de ce mot de pile. Le C n'efface pas les variables locales, et la machine non plus. La valeur d'une variable locale n'a de sens qu'une fois exécutée la ligne qui la définit. `print i` a trouvé la variable de boucle du cadre de `game_update`, à son adresse de pile `0x003FFFEB`, et sa valeur 3 : c'est la quatrième goutte.

Une variable locale ne peut être nommée que là où elle existe. Une fois la boucle terminée (le `until` ci-dessus, à la ligne 93), `print i` répond `unknown symbol 'i'`, car `i` n'est valide qu'à l'intérieur du `for`.

## Les pointeurs

`drop` est un pointeur, `0x0000000D`, et v32sim l'annote `<drops+12>` parce qu'il connaît le tableau : l'élément 3, au mot 12 de `drops`. Pour lire ce sur quoi il pointe :

```text
print/d [[drop]]
x/d drops+12 4
```

```text
[0x003FFFE5(0x0000000D)]/d: 200
drops+12(0x0000000D)/d: 200
0x0000000E/d: 0
0x0000000F/d: 1
0x00000010/d: 1
```

`[[drop]]` signifie « le mot sur lequel pointe la variable `drop` » : le premier membre, `x` = 200. (`[drop]` est la variable elle-même, la case de pile à `0x003FFFE5` : une seule paire de crochets lirait donc le pointeur.) `x drops+12 4` lit les quatre mots de la structure : `x` = 200, `y` = 0, `speed` = 1, `active` = 1.

v32sim ne suit pas `->` ni les indices de tableau : `print drop->y` et `print drops[3].y` sont des erreurs de syntaxe. Les fichiers de débogage disent ce qu'est une variable, pas sur quoi pointe un pointeur. Utilisez les décalages de mot de la structure donnés par `locals`, comme ci-dessus (`y` est le mot 1 : `print/d drops+13`). Un membre d'une **variable** structure peut être nommé avec des points, comme dans `print pos.y` ou `watch player.hp < 10`, mais `catch` n'a pas de telle variable.

## Sortir d'une fonction : finish

`finish` exécute jusqu'à ce que la fonction du cadre sélectionné retourne, et s'arrête dans son appelant. Une fonction retourne sa valeur dans R0 : un `print R0` juste après la montre donc. La même session redescend dans `drop_update` et la termine :

```text
down
finish
print/d R0
next
locals result
```

```text
#0  drop_update (catch.c:49)
49	    drop->y += drop->speed;
[finish] running until drop_update (catch.c:49) returns
[finish] catch.c:86 in game_update:         int result = drop_update( drop );
R0/d: 0
[next] catch.c:88 in game_update:         if( result > 0 )
result = 0    (int, BP-3)
```

L'arrêt est de retour sur la ligne 86, l'appel terminé mais sa valeur pas encore rangée : 0, « ni rattrapée ni manquée ». Après un `next`, l'affectation a été exécutée et `result` vaut 0 lui aussi.

Après `up`, `finish` termine le cadre *sélectionné* : `up` puis `finish` vous fait donc sortir de deux fonctions à la fois. `finish` a besoin de la chaîne des BP : il ne fonctionne donc pas dans les routines en assembleur sans cadre. Là, un `next` depuis l'appelant, ou un `tbreak` sur l'adresse de retour que montre `bt` ou `print [SP]`, fait la même chose.

## Dans la bibliothèque

`step` entre dans chaque appel qui a un source, y compris ceux de la bibliothèque C. Beaucoup de ses fonctions sont dans les en-têtes. Voici [`sessions/into.cmd`](examples/catch/sessions/into.cmd) :

```text
tbreak catch.c:79
continue
step
step
step
bt
finish
finish
```

```text
[tbreak] 0x20000190 (catch.c:79 in game_update)
[tbreak] triggered on 0x20000190 (catch.c:79 in game_update)
[step] misc.h:385 in rand: int rand()
[step] misc.h:387 in rand:     asm
[step] misc.h:391 in rand: }
#0  rand (misc.h:391)
#1  game_update (catch.c:79)  [0x20000192]
#2  main (catch.c:117)  [0x20000246]
#3  ?? [0x20000004]
#4  __boot (StubBios.asm:71)  [0x10000008]
[finish] running until rand (misc.h:391) returns
[finish] catch.c:79 in game_update:             if( rand() % 30 == 0 )
[finish] running until game_update (catch.c:79) returns
[finish] catch.c:118 in main:         game_draw();
```

`rand()` se trouve dans le `misc.h` de v32cc, quelques lignes avec un bloc `asm`, et `step` l'a parcouru. Quand vous ne vouliez pas y entrer, `finish` vous en fait ressortir : ici, vers la ligne 79, où le résultat de `rand()` est sur le point d'être utilisé. Un second `finish` a quitté `game_update` aussi.

Le code **sans** source, comme le code de démarrage à `0x20000004` ou une bibliothèque compilée sans `-g`, n'est jamais un lieu d'arrêt : `step` le traverse jusqu'à la ligne suivante qui a un source, et `bt` l'affiche comme `??`.

## L'assembleur dans un mode source

Les modes source fonctionnent aussi pour l'assembleur. Une ligne est alors une ligne du fichier `.asm`, ce qui compte là où une ligne représente plusieurs instructions : une macro. Voici [`tally`](examples/tally/), du chapitre 3, avec [`sessions/srcmode.cmd`](examples/tally/sessions/srcmode.cmd) :

```text
break _count_presses
continue
set mode = src
step
step
step
```

```text
[breakpoint] triggered on 0x2000003D (tally.asm:53 in _count_presses)
[step] tally.asm:54 in _count_presses:     PRESSED R0, INP_GamepadButtonA
[step] tally.asm:55 in _count_presses:     jf    R0, _count_presses_done
[step] tally.asm:60 in _count_presses_done:     ret
```

`SELECT_PAD 0` (ligne 53) et `PRESSED R0, INP_GamepadButtonA` (ligne 54) sont des macros de deux instructions chacune, et chacune a pris un seul `step`. Le `jf` a été pris (A n'est pas enfoncé) : la ligne suivante était donc la 60. En mode `asm`, le même parcours demande un `step` par instruction. Un programme Lua compilé avec `v32lua -g` fonctionne comme le C, avec `-L lua`, qui affiche en plus les valeurs Lua dans leur propre format (chapitre 16).

## Le code optimisé

Le `Make.sh` généré par v32cc construit aussi un jumeau optimisé, `bin/catchOpt.v32`, avec v32opt, sauf si `NO_OPT=1` est défini. Avec `-g`, le jumeau reçoit lui aussi des informations de lignes. (Cela demande v32cc `20261203-dev` : les versions plus anciennes arrêtaient la compilation en cherchant un fichier de débogage que v32opt n'écrit pas.) Construisez les deux et déboguez le jumeau de la même façon ([`sessions/opt.cmd`](examples/catch/sessions/opt.cmd), avec les options des autres sessions) :

```sh
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ v32sim -q -L C --seed=1 --fast bin/catchOpt.v32 < sessions/opt.cmd
```

```text
[breakpoint] triggered on 0x200000D6 (catch.c:63 in game_update)
[next] catch.c:65 in game_update:     select_gamepad( 0 );
[next] input.h:26 in game_update:     asm
[step] catch.c:66 in game_update:     basket_x += BASKET_STEP * ( gamepad_right() > 0 ) - BASKET_STEP * ( gamepad_left() > 0 );
[next] input.h:74 in game_update:     asm
[next] catch.c:66 in game_update:     basket_x += BASKET_STEP * ( gamepad_right() > 0 ) - BASKET_STEP * ( gamepad_left() > 0 );
[next] input.h:64 in game_update:     asm
#0  game_update (input.h:64)
#1  main (catch.c:117)  [0x200001D8]
#2  ?? [0x20000004]
#3  __boot (StubBios.asm:71)  [0x10000008]
score = 0    (int, @0x00000012)
```

La compilation normale parcourt la même fonction en passant par les lignes 63, 65, 66, 68, 70 : un `next` par ligne, les appels exécutés jusqu'au bout. Le jumeau diffère de trois façons :

- **Les appels sont devenus du code.** v32opt a recopié les petites fonctions de la bibliothèque dans `game_update` (intégration en ligne) : `next` ne passe donc plus par-dessus `select_gamepad( 0 )`, il entre dans son corps, qui est la ligne 26 du `input.h` de v32cc, toujours « dans game_update ». Il n'y a pas d'appel, donc pas de cadre : `bt` montre `game_update` à `input.h:64`, le corps de `gamepad_left`.
- **Les lignes sont visitées plus d'une fois.** La ligne 66 appelle deux fonctions ; comme les deux sont intégrées, le parcours va de la ligne 66 dans `gamepad_right` (`input.h:74`), revient à la ligne 66, puis entre dans `gamepad_left` (`input.h:64`).
- **Les variables peuvent se déplacer.** Une variable que l'optimiseur garde dans un registre y est suivie grâce aux enregistrements `;@home` qu'écrit v32opt, et n'est affichée que dans le cadre 0. Celle dont le registre ou la case de pile a été réutilisé est `<optimized out>`. Les globales comme `score` restent en RAM et sont toujours justes.

Le jumeau est aussi plus petit (2140 octets contre 2616 pour la cartouche normale ; `game_update` commence à `0x200000D6` au lieu de `0x20000130`) : ses adresses ne sont donc pas celles de la compilation normale, et un point d'arrêt par adresse, un `replace` ou un fichier d'état fait avec l'une ne convient pas à l'autre.

**Déboguez la compilation normale.** Quand un bogue n'apparaît que dans la version optimisée, servez-vous de la compilation normale pour savoir quoi chercher, puis suivez-le dans le jumeau par ligne et par globale, et en mode `asm` là où les lignes deviennent confuses.

## Résumé

| Commande | Dans un mode source (`-L C`, `set mode = C\|lua\|src`) |
|---|---|
| `step` | jusqu'à la ligne suivante, en entrant dans les appels qui ont un source |
| `next` | jusqu'à la ligne suivante de cette fonction, les appels exécutés jusqu'au bout |
| `until` | jusqu'à une ligne plus loin dans cette fonction (sort d'une boucle), ou hors de celle-ci |
| `until LINE`, `until FILE:LINE` | jusqu'à cette ligne, ou hors de la fonction |
| `finish` | jusqu'au retour du cadre sélectionné ; sa valeur est dans R0 |
| `bt`, `frame N`, `up`, `down` | les cadres, et lequel est sélectionné |
| `locals [NAME]` | les globales, les paramètres et les variables locales du cadre sélectionné |
| `print NAME`, `print [[PTR]]`, `x ARRAY+N COUNT` | une variable, ce sur quoi pointe un pointeur, des mots d'un tableau |
| `list`, `list LINE`, `list FUNCTION` | dix lignes du source |
| `set source=true`, `--source` | la ligne du source à chaque arrêt, dans n'importe quel mode |

Les points de surveillance, `display` et `expect` (chapitre 9) acceptent aussi les noms C : `watch score != 0` s'arrête quand une goutte est rattrapée. C'est ainsi que le chapitre 17 de la série v32cc découvre qui écrit dans `score`.

---

← [6. Erreurs du CPU](06-cpu-errors.fr.md) · [Index](README.fr.md) · [8. Modifier la machine](08-changing-the-machine.fr.md) →
