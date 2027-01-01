[English](18-advanced-features.md) | [Español](18-advanced-features.es.md) | **Français**

# 18. Optimisation et fonctionnalités avancées

v32cc n'optimise pas. Vous obtenez ce que vous écrivez : chaque variable vit en mémoire, chaque expression passe par R0 à R2, et une boucle qui additionne 64 nombres coûte 15 instructions par passage. C'est un partage du travail délibéré. Le compilateur reste petit et prévisible, il note sous forme de commentaires ce qu'il sait du programme (les **indications**, *hints*), et un second outil, **`v32opt`**, lit l'assembleur, utilise les indications et le réécrit. Ce chapitre parle de cet outil et des indications, de ce que fait chaque passe et de la raison pour laquelle elle rapporte sur **ce** CPU, et des cas où il ne faut pas lui faire confiance. Il couvre ensuite les autres fonctionnalités qui se trouvent sous le C : l'assembleur en ligne, la compilation d'un BIOS, `--yield-points`, et le compilateur vu comme une chaîne. Il se termine par une liste de contrôle des performances où chaque affirmation est une paire de fonctions avec des **nombres d'instructions lus dans l'assembleur** et, pour les boucles, des **nombres de cycles mesurés sur v32sim**.

Il vous faut le [chapitre 4](04-the-build-pipeline.fr.md) (la [jumelle optimisée](04-the-build-pipeline.fr.md#le-jumeau-optimisé) est l'endroit où `Make.sh` lance `v32opt`), le [chapitre 5](05-c-on-vircon32.fr.md) et le [chapitre 6](06-game-loop-and-timing.fr.md) (la trame de 250 000 cycles, le compteur de cycles). Le [chapitre 17](17-debugging.fr.md) en est le compagnon : c'est grâce à lui que vous découvrez *ce qui* est lent. Les programmes se trouvent dans [`examples/ch18-advanced/`](examples/ch18-advanced/README.fr.md) ; tous ont été compilés avec v32cc 20270101-release, v32as 20270101-release, v32opt 20270101-release et packrom, et **exécutés sur v32sim 20270101-release**. Chaque nombre est étiqueté selon sa provenance : *compté* (instructions dans l'assembleur) ou *mesuré* (`get_cycle_counter()` sur v32sim, affiché sur une capture d'écran).

## Sommaire

- [Comment fonctionne le budget de vitesse](#comment-fonctionne-le-budget-de-vitesse)
- [v32opt](#v32opt)
- [Les indications](#les-indications)
- [Compiler la jumelle optimisée](#compiler-la-jumelle-optimisée)
- [Quand ne pas faire confiance à l'optimiseur](#quand-ne-pas-faire-confiance-à-loptimiseur)
- [Assembleur en ligne](#assembleur-en-ligne)
- [Compilations de BIOS](#compilations-de-bios)
- [--yield-points](#--yield-points)
- [Le compilateur vu comme une chaîne](#le-compilateur-vu-comme-une-chaîne)
- [Une liste de contrôle des performances](#une-liste-de-contrôle-des-performances)
- [Erreurs courantes](#erreurs-courantes)
- [Aide-mémoire](#aide-mémoire)

## Comment fonctionne le budget de vitesse

Le coût de chaque instruction est donné dans [la référence de l'assembleur](../asmref.fr.md#déroulement-dune-trame) : **chaque instruction prend un cycle** (et chaque mot déplacé par `MOVS`, `SETS` ou `CMPS` en prend un), une trame dure 250 000 cycles, et `TIM_CycleCounter` les compte. Il n'y a pas de cache, pas de pipeline à bloquer, et aucune instruction n'est plus lente qu'une autre, donc **le coût du code est son nombre d'instructions**. Cela rend tout le sujet simple et inhabituel :

- `idiv` coûte autant que `iadd`. Il n'y a pas de règle « évitez la division » sur cette machine (mais voyez [plus bas](#décalage-contre-division) ce qui *coûte* vraiment).
- Un opérande mémoire coûte autant qu'un registre. Ce qu'un registre vous apporte, c'est **moins d'instructions** : `iadd R4, R1` contre `mov R0, [BP-1]` / `iadd R0, R1` / `mov [BP-1], R0`.
- Un saut coûte autant que n'importe quoi d'autre, donc une boucle paie son test et son saut de retour à chaque passage. **Compter les instructions du corps de la boucle, voilà la mesure.**

Un jeu qui utilise 7 000 cycles sur 250 000 n'a besoin de rien de tout cela. L'optimiseur est fait pour les boucles qui ne tiennent pas : une carte de tuiles redessinée à chaque trame, un système de particules, une recherche de chemin, un mixeur logiciel.

## v32opt

`v32opt` lit un fichier d'assembleur et en écrit un autre : `v32opt -O3 obj/game.asm -o obj/gameOpt.asm`. Il reconnaît ce qu'émet v32cc (un cadre `PUSH BP / MOV BP,SP / ISUB SP,N`, des étiquettes `__function_*`, des boucles de la forme `start: test / JF end / body / step / JMP start`), et c'est sur la sortie du compilateur qu'il fonctionne le mieux ; sur de l'assembleur écrit à la main, il gagne peu (son fichier `ISSUES` le dit). Les niveaux :

| Niveau | Passes | Ce qu'il fait |
|---|---|---|
| `-O0` | aucune | copie le fichier |
| `-O1` | les passes à lucarne (peephole) | réécrit de courtes séquences |
| `-O2` | `-O1` et `cse`, `dce`, `constant-folding`, `omit-frame-pointers`, `promote-regs`, `promote-leaf`, `promote-loops` | supprime le travail répété ; garde les variables dans des registres |
| `-O3` | `-O2` et `inline`, `loop-invert`, `loop-unroll`, `loop-index`, `loop-strength`, `loop-unroll-partial`, `loop-hoist`, `peephole-repeat-imm` | restructure les appels et les boucles ; le code grossit |
| `-Os` | `-O3` sans les passes de boucle ni `peephole-repeat-imm` | |

`-v` affiche quelles passes se sont déclenchées. Pour `pairs.c` (le programme de la [liste de contrôle](#une-liste-de-contrôle-des-performances)) à `-O3` :

```text
Pass 1 applied 253 optimizations:
  - peephole-algebra:        1
  - peephole-forwarding:     35
  - peephole-copies:         44
  - dce:                     19
  - omit-frame-pointers:     6
  - inline:                  20
  - promote-loops:           15
  - promote-regs:            60
  ...
--- Starting Optimization Phase 2: Global Data-Flow ---
  - Global constant folds: 5
  - Loop indexes folded: 3
  - Loops partially unrolled: 5
  - Loop-invariant chains hoisted: 5
  - Loops inverted: 15
  ...
Optimization complete: 335 total optimizations applied.
```

Totaux des **instructions dans le fichier** (comptés ; c'est une mesure de taille, pas de vitesse, puisqu'une boucle déroulée devient plus longue et plus rapide) :

| `pairs.c` | brut | `-O1` | `-O2` | `-O3` |
|---|---|---|---|---|
| compilé avec indications (`v32cc -O1`) | 1039 | 1011 | 957 | 964 |
| compilé sans indications | 1039 | 1012 | 982 | 970 |

Ce que font les passes, et pourquoi chacune aide sur ce CPU. L'exemple est la même boucle à chaque niveau : `b_sum_into_local`, qui additionne les 64 mots d'un tableau global (`pairs.c`).

**Le code qu'écrit v32cc (-O0) : 15 instructions par élément.** Le test, le corps et le pas chargent et stockent chacun en passant par la mémoire :

```asm
.for_65_start:
  mov R0, [BP-2]            ; i
  ilt R0, 64
  jf R0, .for_65_end
  mov R0, [BP-1]            ; sum
  mov R1, global_table
  mov R2, [BP-2]
  iadd R1, R2
  mov R1, [R1]              ; table[ i ]
  iadd R0, R1
  mov [BP-1], R0
.for_65_continue:
  mov R0, [BP-2]
  mov R1, R0
  iadd R1, 1
  mov [BP-2], R1
  jmp .for_65_start
```

- **Les passes à lucarne** (`-O1` : `peephole-copies`, `-forwarding`, `-dead-stores`, `-jumps`, `-loads`, `-movs`, `-algebra`, `-zero-test`, `-reduce`, ...) travaillent sur une fenêtre de quelques instructions : une copie qui n'est lue qu'une fois est propagée, un stockage que rien ne lit est supprimé, un saut vers un saut est raccourci, `imul R, 2` devient `iadd R, R`. Elles sont sûres et modestes : de 1039 à 1011 instructions dans le fichier.
- **`promote-regs`, `promote-leaf`, `promote-loops`** (`-O2`) déplacent une variable locale de son emplacement dans le cadre vers un registre pour toute la fonction, ou pour la durée d'une boucle. C'est ce qui transforme trois instructions mémoire en une seule : `i` et `sum` deviennent `R3` et `R4`. Les paramètres ne sont jamais promus. Une variable dont on prend l'adresse (l'indication `escapes=` dit quels mots du cadre quelque chose peut atteindre par pointeur) reste en mémoire.
- **`omit-frame-pointers`** (`-O2`) supprime `PUSH BP / MOV BP,SP` et `MOV SP,BP / POP BP` (4 instructions par appel) des fonctions qui n'utilisent plus BP.
- **`inline`** (`-O3`) remplace un appel à une petite fonction par son corps : cela économise les stockages d'arguments, le `call`, le prologue, l'épilogue et le `ret`, et permet aux passes de voir à travers l'appel. Seulement pour les petites fonctions sans boucle ni saut, et jamais pour une fonction marquée `noinline`.
- **`loop-invert`** (`-O3`) transforme « test en haut, saut de retour » en « test en bas » : un seul saut conditionnel par passage au lieu d'un test, d'un saut de sortie et d'un saut de retour.
- **`loop-index` et `loop-strength`** (`-O3`) intègrent l'adresse de base de `table[ i ]` dans le compteur, ou font avancer un registre pointeur : le `mov R1, global_table / iadd R1, R3 / mov R1, [R1]` de chaque élément devient `mov R1, [R3]`.
- **`loop-unroll`, `loop-unroll-partial`** (`-O3`) répètent le corps (entièrement pour un petit nombre de tours, sinon quatre fois à la fois), de sorte que le test et le saut ne soient payés qu'une fois tous les quatre éléments.
- **`loop-hoist`** (`-O3`) calcule une seule fois, avant une boucle, ce qui serait identique à chaque passage : un paramètre lu dans le cadre, une borne telle que `data + count`.

La même fonction à `-O3` (lue dans l'assembleur écrit par `v32opt`) :

```asm
b_sum_into_local:
    mov R4, 0
    MOV R3, 5                 ; le compteur parcourt les adresses de table (qui est au mot 5)
.v32opt_unroll_4:
    MOV R0, R3
    ILT R0, 66
    JF R0, .for_65_start      ; moins de 4 restants : la boucle simple
.v32opt_loop_7:
    mov R1, [R3]              ; quatre copies de : chargement, addition
    iadd R4, R1
    iadd R3, 1
    mov R1, [R3]
    iadd R4, R1
    iadd R3, 1
    ...
    MOV R0, R3
    ILT R0, 66
    JT R0, .v32opt_loop_7     ; un test pour quatre éléments
```

(`push BP` et `mov BP, SP` sont toujours là devant.) Les 15 instructions par élément sont devenues 15 pour **quatre** : `3 + 3 + 3 + 3` pour les chargements, les additions et les pas du compteur, et `3` pour le test, soit environ 4 par élément. La mesure de la même fonction, par le programme de la [liste de contrôle](#une-liste-de-contrôle-des-performances) (`bench.c`, sur v32sim) : **984 cycles à -O0, 258 à -O3**.

## Les indications

Ce dont v32opt a besoin et que v32cc sait (quels mots du cadre s'échappent, quelles fonctions sont des feuilles, quelle convention d'appel) est écrit dans l'assembleur sous forme de commentaires par `-O1` (ou `--emit-hints`), et il en va de même pour ce que **vous** demandez. [`hints.c`](examples/ch18-advanced/hints.c) les utilise toutes ; `grep '^;@' obj/hints.asm` montre ce que le compilateur a écrit :

```text
;@hints 1 abi=caller-save
;@fn __function_sq_s0 inline leaf escapes=none
;@fn __function_show_error noinline cold escapes=-16..-1
;@fn __function_spread escapes=none
;@loop unroll=full
```

| Dans le source | Écrit sous la forme | Effet |
|---|---|---|
| `static inline int sq( int x )` | `inline` | l'intégrateur accepte un corps deux fois plus long que sa limite habituelle (32 instructions au plus) |
| `__attribute__((always_inline))` | `alwaysinline` | prend le corps quelle que soit sa longueur (jusqu'à 32) |
| `__attribute__((noinline))` | `noinline` | jamais intégrée ; l'emporte sur les deux précédents |
| `__attribute__((hot))` / `__attribute__((cold))` | `hot` / `cold` | `hot` : comme `inline` pour l'intégrateur, et ses boucles sont davantage déroulées ; `cold` : non intégrée, et ses boucles ne sont ni déroulées ni inversées (`hot` et `cold` ensemble signifient `cold`) |
| `#pragma unroll` (ou `unroll N`, `unroll full`) devant un `for` | `;@loop unroll=full` (ou `=N`) | dérouler cette boucle (`full` : entièrement, jusqu'à la limite de taille de l'optimiseur ; `N` : N copies par tour) |
| `#pragma nounroll` | `;@loop nounroll` | ne pas toucher à cette boucle |
| `#pragma v32cc loop hot unroll 8` | `;@loop hot unroll=8` | les attributs de boucle combinés |

Deux règles tirées de `hints.c`. D'abord, **une boucle dont le corps contient un appel ne peut pas être déroulée** (`v32opt` ignore les boucles qui contiennent un `CALL` : les registres devraient survivre à la fonction appelée), et c'est pourquoi `spread()` appelle une fonction `inline` `sq` : une fois intégrée, il n'y a plus d'appel. À `-O3`, `spread` est passée de 47 à 120 instructions : entièrement déroulée et avec `sq` intégrée (compté). Ensuite, **le pragma se place devant la boucle**, à l'intérieur de la fonction, pas devant la fonction.

Les indications ne sont **que des commentaires** : un compilateur qui les ignore reste correct, et v32opt aussi sans elles. Mais elles comptent plus que vous ne le pensez. `bench.c` contient deux boucles sur les mêmes 64 mots, l'une marquée `#pragma nounroll` et l'autre `#pragma unroll 4`. Compilé avec `-O1` (indications écrites) :

| somme, `data[ i ]` | `-O0` | `-O3` |
|---|---|---|
| `#pragma nounroll` | 1053 | 532 |
| `#pragma unroll 4` | 1053 | 393 |

Compilé **sans** `-O1`, le même optimiseur affiche 399 pour **les deux** : il n'a jamais vu le `nounroll`, et son comportement par défaut est de dérouler. Et sans l'en-tête `;@hints ... abi=caller-save`, v32opt doit supposer la convention du compilateur d'origine, dans laquelle une fonction sauvegarde les registres qu'elle utilise ; chaque fonction promue reçoit donc `PUSH R4`, `PUSH R5`, ..., `POP R5`, `POP R4` (compté : 982 contre 957 instructions à `-O2` pour `pairs.c` ; mesuré à `-O3` sur `bench.c` : 262 contre 258 cycles pour la somme locale, 277 contre 269 pour la boucle `p < end`, 2387 contre 2070 pour la boucle qui appelle `clamp()`, et un programme plus gros de 36 octets). **Compilez avec `-O1` chaque fois que vous compilez la jumelle.**

## Compiler la jumelle optimisée

Le [chapitre 4](04-the-build-pipeline.fr.md#le-jumeau-optimisé) montre les fichiers de la jumelle. Ce qui compte ici, c'est la ligne que lance `Make.sh`, et le fait que les options du compilateur sont mémorisées. Avec `v32cc -O1 bench.c -o obj/bench.asm --rom-xml obj/bench.xml`, le `Make.sh` généré contient :

```sh
"$V32CC" -O1 bench.c -o obj/bench.asm --rom-xml obj/bench.xml --no-build-scripts || abort_build
if [ "$HAVE_OPT" = 1 ]; then
    "$V32OPT" $V32OPT_FLAGS obj/bench.asm -o obj/benchOpt.asm || { echo "warning: v32opt failed -- skipping the optimized (Opt) build"; HAVE_OPT=0; }
fi
```

Donc : `-O1` au compilateur (seulement les indications, **le code généré est le même à tous les niveaux**), `-O3` à `v32opt` (la valeur par défaut de `V32OPT_FLAGS`), et la jumelle est compilée chaque fois que `v32opt` est dans le PATH et que `NO_OPT` n'est pas défini. Vous obtenez `bin/bench.v32` et `bin/benchOpt.v32`, et vous **lancez les deux** : la version brute est le programme, la jumelle est l'expérience. Les captures d'écran sont celles des deux cartouches de `bench.c` :

| `bin/bench.v32` | `bin/benchOpt.v32` |
|---|---|
| ![bench brut : vide 8, appel clamp 2458, macro CLAMP 1650, somme dans une globale 982, dans une locale 984, data[i] 1053, p < data+count 1055, p < end 929, unroll 4 1053](images/ch18-bench-plain.png) | ![bench optimisé : vide 2, appel clamp 2070, macro CLAMP 827, globale 385, locale 258, data[i] 532, p < data+count 407, p < end 269, unroll 4 393](images/ch18-bench-opt.png) |

(`v32sim -r --fast --max-frames=20 --screenshot-at=5 bin/bench.v32`. Les nombres sont des cycles entre deux lectures du compteur de cycles ; la ligne « empty », le coût des deux lectures elles-mêmes, vaut 8 cycles en brut et 2 en optimisé.)

Une compilation avec `-g` produit aussi la jumelle (depuis v32cc 20261203-dev ; les versions plus anciennes s'arrêtaient, voir le [chapitre 17](17-debugging.fr.md#-g-et-les-fichiers-de-débogage)), mais déboguez la version brute avec `NO_OPT=1` : l'optimiseur déplace le code et garde les variables dans des registres.

## Quand ne pas faire confiance à l'optimiseur

`-O3` se dit « agressif » dans sa propre aide, et il l'est. Gardez les habitudes qui rendent cela sûr :

- **Lancez la jumelle, ne vous contentez pas de la compiler.** La cartouche brute est la référence ; si la jumelle diffère en quoi que ce soit d'autre que la vitesse, c'est un bogue de l'optimiseur (ou un bogue à vous que la version brute masque : les variables locales non initialisées se comportent autrement une fois qu'elles vivent dans des registres). Comparez les écrans trame par trame avec `--screenshot-at` et le même `--input`.
- **Déclarez `volatile` ce qui change à l'insu du compilateur.** v32cc marque les accès aux objets volatils (`;@v`) et l'optimiseur ne les supprime ni ne les réordonne. Un mot qu'une autre partie du système écrit (le `v32_yield_deadline` ci-dessous, un drapeau d'ordonnanceur) en a besoin.
- **L'assembleur écrit à la main gagne peu**, et un `asm` en ligne qui touche `BP` ou `SP` fait dire `escapes=all` au compilateur pour cette fonction : rien n'y est promu.
- **Les passes de boucle ne connaissent qu'une forme de boucle** : avec compteur, une seule sortie, aucun `CALL` dans le corps, des bornes immédiates pour `loop-index`. Une boucle d'une autre forme est laissée telle quelle ; c'est correct, ce n'est simplement pas plus rapide. Si une boucle chaude ne s'est pas accélérée, lisez son assembleur dans `obj/xOpt.asm` et cherchez ce qui gêne (un appel, un paramètre pointeur rechargé depuis la mémoire à chaque passage : voir [pointeur contre indice](#pointeur-contre-indice)).
- **Le code grossit.** `-O3` déroule et intègre ; la ROM et le nombre d'instructions d'une fonction augmentent (`spread` : de 47 à 120). Dites-lui quelles fonctions sont `cold`.
- **Mesurez.** « Ça devrait être plus rapide » n'est pas un résultat. `bench.c` est un modèle : deux lectures de `get_cycle_counter()` autour de l'appel, et une capture d'écran.

## Assembleur en ligne

Quand le C ne peut pas exprimer ce que vous voulez (le CPU a `IMIN`, `IMAX`, `LEA`, `MOVS`, et des ports pour lesquels le C n'a pas de syntaxe), un bloc `asm` place des instructions dans la fonction :

```c
asm
{
    "mov R0, {value}"
    "mov R1, {high}"
    "imin R0, R1"
}
```

Chaque chaîne est **une ligne d'assembleur**, recopiée dans la sortie. Avant de la recopier, v32cc remplace :

| Écrit | Devient |
|---|---|
| `{x}` | l'opérande de la variable `x` : `[BP+2]` pour un paramètre, `[BP-1]` pour une variable locale, `[global_x]` pour une globale |
| `{&x}` | l'étiquette d'une globale ou d'une fonction (ainsi `mov R0, {&hits}` donne `mov R0, global_hits`) ; pour une variable locale ou un paramètre, la ligne doit être `mov Rn, {&local}`, qui devient `lea Rn, [BP+off]` |

Ce que le compilateur sauvegarde : **rien**. Un bloc `asm` est une instruction C, et entre deux instructions v32cc ne garde aucune valeur dans un registre (chaque variable est en mémoire, comme l'a montré le listing ci-dessus), donc R0 à R13 sont à vous ; vous devez laisser BP et SP tels que vous les avez trouvés. Une fonction dont le corps n'est qu'un bloc `asm` **renvoie ce que contient R0 à la fin**. Une fonction `naked` n'a ni prologue ni épilogue, le bloc est donc tout ce qu'il y a, et c'est à vous d'écrire le `ret`.

[`asmdemo.c`](examples/ch18-advanced/asmdemo.c) en montre cinq utilisations. La première paire, le même clamp en C et avec les `IMIN` et `IMAX` du CPU :

```c
int clamp_asm( int value, int low, int high )
{
    asm
    {
        "mov R0, {value}"       // {value} est l'opérande du paramètre : [BP+2]
        "mov R1, {high}"        // [BP+4]
        "imin R0, R1"           // R0 = min( value, high )
        "mov R1, {low}"         // [BP+3]
        "imax R0, R1"           // R0 = max( R0, low ) : le résultat reste dans R0
    }
}
```

Le compilateur en fait un corps de fonction de cinq instructions entre les lignes du cadre (le clamp en C est un test, un saut, un autre test et un autre saut ; la paire `IMIN`/`IMAX` n'a aucun saut) :

```asm
__function_clamp_asm:
  push BP
  mov BP, SP
  mov R0, [BP+2]
  mov R1, [BP+4]
  imin R0, R1
  mov R1, [BP+3]
  imax R0, R1
.return:
  mov SP, BP
  pop BP
  ret
```

Les autres : `swap_words` charge deux pointeurs et échange les valeurs à travers eux ; `hits_address` renvoie `{&hits}` (`mov R0, global_hits`), l'adresse d'une globale ; et `cycles_so_far` lit un port d'E/S dans une variable locale, `in R0, TIM_CycleCounter` puis `mov {used}, R0` (`mov [BP-1], R0`), et le C continue avec `used`. Le programme additionne les résultats et les affiche : sur v32sim, l'écran montre 591 (200 venant des deux clamps et de `*hits_address() = a + b`, plus le nombre de cycles de la trame au moment de la lecture : ce nombre est un compte de cycles et change si vous modifiez le code qui le précède).

Utilisez-le avec parcimonie : v32opt ne peut pas voir à l'intérieur, une erreur dans une ligne `asm` est une erreur de **v32as** et non de v32cc, et le résultat est lié à ce CPU. Les raisons habituelles sont un port que les en-têtes n'enveloppent pas, une instruction que le C ne peut pas exprimer (`IMIN`, `IMAX`, `SIN`, `ASIN`, ...), et une boucle interne réglée à la main.

## Compilations de BIOS

Le **BIOS** est le programme que la console exécute en premier (il affiche le logo puis saute vers la cartouche). `v32cc -b` compile un programme en tant que BIOS : l'image du BIOS commence par le **vecteur d'erreur** (un appel à la fonction `error_handler()`, puis `wait` et `hlt`) à `0x10000000`, et votre `main()` commence à `0x10000004`, où la console la lance. Quand le CPU lève une erreur, il place le code d'erreur dans R0 et l'adresse qui suit l'instruction fautive dans R1, puis saute au vecteur ; `error_handler` commence donc par les recopier. [`minibios.c`](examples/ch18-advanced/minibios.c) est un BIOS : `main` peint l'écran en bleu pendant 60 trames, puis exécute `asm { "jmp 0x20000000" }`, le premier mot de la cartouche :

```sh
$ v32cc -b minibios.c -o obj/minibios.asm --rom-xml obj/minibios.xml && ./Make.sh
```

`--rom-xml` écrit `<rom type="bios" ...>`, `v32as -b` l'assemble en tant que BIOS, et packrom exige **exactement une texture et un son** dans un BIOS : l'exemple déclare une image de remplacement grise de 16x16 et un dixième de seconde de silence (`make_assets.py` les écrit), là où un vrai BIOS a la texture de la police et le son de démarrage. Lancez-le :

```sh
$ v32sim -B bin/minibios.v32 -r --fast --max-frames=200 --screenshot-at=30 ../ch17-debug/bin/bug_null.v32
```

![La cartouche bug_null lancée sous minibios : les lignes de texte sont des rangées de points, car la texture du BIOS n'a pas de police](images/ch18-minibios.png)

La cartouche s'exécute, donc le BIOS lui a passé la main : ses trames bleues se situent avant la trame 0 de la cartouche, qui est le point de départ des captures d'écran. Les lignes de texte de la cartouche sont des rangées de points : `print_at` dessine avec la **texture du BIOS**, et celle-ci est l'image grise de remplacement. Voilà en image à quoi sert un BIOS : le texte de la cartouche, ses couleurs et ses écrans d'erreur sont tous fournis par le BIOS. La plupart des programmes n'en compilent jamais ; c'est la base d'un BIOS personnalisé (un BIOS de débogage, un banc de test) et de tout ce qui veut maîtriser la machine.

## --yield-points

Un jeu possède le CPU entre deux `end_frame()`. Un **noyau** qui partage la machine entre des tâches (v32nix en est un) ne peut pas compter là-dessus, et la console n'a pas d'interruption de minuterie. `--yield-points` fait insérer au compilateur des **vérifications de préemption coopérative** : à l'entrée de chaque fonction et à chaque itération de boucle, il lit le compteur de cycles, le compare à une échéance, et appelle une fonction si elle est dépassée. Dans [`yield.c`](examples/ch18-advanced/yield.c), compilé avec `--yield-points`, la boucle de `crunch()` :

```asm
.for_9_continue:
  mov R0, [BP-2]
  mov R1, R0
  iadd R1, 1
  mov [BP-2], R1
  in R0, TIM_CycleCounter       ; la vérification, 4 instructions par passage...
  mov R1, [global_v32_yield_deadline]
  igt R0, R1
  jf R0, .yield_skip_4
  call __function_yield         ; ...et un appel quand l'échéance est dépassée
.yield_skip_4:
  jmp .for_9_start
```

Le programme définit les deux symboles qu'utilisent les vérifications, `void yield( void )` et `int v32_yield_deadline` (noms fixés par `--yield-fn=` et `--yield-deadline=`). Ici `yield` se contente de compter, et `main` remet l'échéance à 100 000 cycles au début de chaque trame ; l'écran montre combien de fois les vérifications se sont déclenchées :

![yields so far: 20](images/ch18-yield.png)

(Capture à la trame 40 de la cartouche, sans entrée. Un passage de la boucle de `main` fait deux `crunch( 8000 )`, soit plus d'une trame de travail ; il prend donc environ deux trames et l'échéance se déclenche une fois dans chacune : 20 cessions à la trame 40.) Options : `--yield-points=N` vérifie une fois sur N, `--yield-points=loops` seulement dans les fonctions situées sur un cycle d'appels ou qui font des appels indirects, et sur les arcs de retour des boucles. Les fonctions marquées `__attribute__((no_yield))` et les blocs `asm` ne sont pas instrumentés (utilisez-le pour les fonctions auxiliaires de la fonction de cession et pour les sections critiques en temps), et la bibliothèque est compilée sans. Le coût est celui que montre le listing, et c'est pourquoi un **jeu ne l'utilise pas** : c'est fait pour des programmes lancés par un ordonnanceur, et l'exemple est là pour être lu.

## Le compilateur vu comme une chaîne

Le travail de v32cc est une suite d'étapes, chacune avec son entrée et sa sortie, et quelques options arrêtent la chaîne plus tôt pour vous en montrer le milieu :

```mermaid
flowchart LR
    S["prog.c"] --> T["découpage en lexèmes"]
    T --> P["prétraitement<br/>(#include, #define)"]
    P --> A["analyse<br/>(types, vérifications, l'arbre)"]
    A --> G["génération du code<br/>(une fonction à la fois)"]
    G --> L["édition de liens<br/>(objets et bibliothèques)"]
    L --> I["écriture de l'image<br/>(.asm, .xml, Make.sh)"]
    P -. "-E" .-> E["C prétraité"]
    G -. "-c" .-> O["prog.v32o"]
    I --> V["v32opt, v32as, packrom"]
```

- **Découpage en lexèmes et prétraitement** : `v32cc -E t.c` s'arrête ici et affiche le C après le préprocesseur (avec des marqueurs de ligne `# 2 "t.c"`). Avec `#define LIMIT 10` dans `t.h`, les dernières lignes de la sortie sont :

  ```c
  int twice( int x ) { return x * 2; }
  int main( void ) { return twice( 10 ); }
  ```
- **Analyse** : les types sont attribués à mesure que l'arbre est construit, et la plupart des diagnostics du [chapitre 17](17-debugging.fr.md) viennent d'ici.
- **Génération** : chaque fonction devient du texte d'assembleur, indépendamment des autres. C'est ici que sont écrits les indications `;@` et les marqueurs de `-g`.
- **`-c`** s'arrête après la génération du code et écrit un **objet**, `t.v32o`, qui est du **texte** :

  ```text
  V32O 1
  func twice e 2 0 101 t.c
  Ftwice:
    push BP
    mov BP, SP
    mov R0, [BP+2]
    imul R0, 2
  .return:
    mov SP, BP
    pop BP
    ret

  func main e 3 1 127 t.c
  ref twice
  Fmain:
    ...
  ```

  un enregistrement par fonction (nom, exportée ou non, tailles) avec son code et les noms auxquels elle fait référence (`ref twice`). Comme les objets sont du texte, l'**édition de liens** est un travail sur du texte : elle choisit les fonctions atteignables depuis `main` et les assemble avec celles de la bibliothèque. Les projets à plusieurs fichiers font l'objet du [chapitre 14](14-multi-file-projects.fr.md).
- **Écriture de l'image** : l'assembleur du programme, la définition de la ROM (`--rom-xml`) et les scripts de compilation.

L'arborescence des sources contient aussi les étapes sous forme de programmes séparés (un préprocesseur, un compilateur proprement dit et un éditeur de liens) ; le `v32cc` qu'utilise ce livre est le programme unique qui les exécute dans l'ordre, et le seul compilé pour les exécutions montrées ici.

## Une liste de contrôle des performances

Tout ce qui suit provient de [`pairs.c`](examples/ch18-advanced/pairs.c) (des paires de fonctions écrites des deux façons, pour que le compilateur ne puisse pas les simplifier) et de [`bench.c`](examples/ch18-advanced/bench.c) (les boucles, chronométrées). Les « instructions » sont comptées dans l'assembleur qu'écrit v32cc, la fonction entière y compris ses lignes de cadre (`push BP`, `mov BP, SP`, et trois à la fin). Les « cycles » sont la valeur du compteur de cycles entre deux lectures sur v32sim, pour 64 éléments à chaque fois.

### Décalage contre division

| Fonction | Écrit | Instructions |
|---|---|---|
| `a_div8( x )` `x / 8` signé | `idiv R0, 8` | 7 |
| `b_shr8( x )` `x >> 3` signé | une séquence de six instructions (ci-dessous) | 12 |
| `c_ushr8( x )` `x >> 3` non signé | `shl R0, -3` | 7 |
| `d_udiv8( x )` `x / 8` non signé | `shl R0, -3` | 7 |
| `a_mul8( x )` / `b_shl8( x )` | `imul R0, 8` / `shl R0, 3` | 7 / 7 |
| `a_mod8( x )` / `b_and7( x )` | `imod R0, 8` / `and R0, 7` | 7 / 7 |
| `x / 10` et `x % 10` non signés | `mov R1, 10` puis `call __v32cc_udivmod` | 8, plus environ 12 dans la routine |

```asm
  mov R0, [BP+2]
  mov R1, R0
  ilt R1, 0                 ; R1 = 1 si x est négatif
  imul R1, -1               ; ... 0 ou -1, un masque
  xor R0, R1                ; inverser si négatif
  shl R0, -3                ; le décalage à droite du CPU est uniquement logique
  xor R0, R1                ; inverser de nouveau
```

La division n'est **pas** lente ici, donc `x / 8` est une seule instruction et le meilleur choix pour une valeur signée : un `>>` signé en coûte six, parce que le CPU n'a que le décalage logique et que v32cc construit le décalage arithmétique (et de toute façon `x / 8` et `x >> 3` diffèrent pour les nombres négatifs : [chapitre 17](17-debugging.fr.md#signé-contre-non-signé-et-les-décalages)). Écrivez `>>` quand la valeur est non signée ou que vous voulez des bits ; écrivez `/` quand vous voulez un quotient. Une division **non signée** par autre chose qu'une puissance de deux est un appel : le CPU divise des nombres signés, et v32cc appelle une routine partagée d'une douzaine d'instructions qui teste le bit de poids fort (compté dans son source). Utilisez `int` pour les quantités que vous divisez.

### Flottant contre entier

| Fonction | Instructions |
|---|---|
| `a_half_int( int x )` : `x / 2` | 7 |
| `b_half_float( float x )` : `x * 0.5` | 8 |
| `a_mix( int x, float y )` : `x * y` | 9 |
| `b_mix( float x, float y )` : `x * y` | 8 |

Une opération flottante est une instruction comme une autre (`fmul`), mais elle a besoin de sa constante dans un registre (`mov R1, 0x3F000000` pour 0.5), et une expression mixte reçoit un `cif` (conversion d'entier en flottant) devant. Dans le tableau : la division entière est la plus courte, la multiplication entièrement flottante est plus longue d'**une** instruction, et la mixte de **deux** (le `cif` et le chargement du paramètre flottant). Ce sont tous des cycles qu'on peut se permettre ; la leçon porte sur la précision et la troncature ([chapitre 17](17-debugging.fr.md#float-contre-int)), pas sur la vitesse : le code flottant n'est pas coûteux sur ce CPU, alors choisissez les flottants pour ce qu'ils signifient.

### Copies de structures

| Fonction | Instructions |
|---|---|
| `a_sum_by_value( Body b )` (4 mots) dans la fonction appelée | 12 |
| l'appel avec une structure par valeur | 8 instructions pour copier l'argument, puis `call` |
| `b_sum_by_pointer( Body* b )` dans la fonction appelée | 16 |
| l'appel avec un pointeur | `lea`, `mov`, `call` |
| `a_copy_fieldwise` (4 champs) | 17 |
| `b_copy_whole` (`saved = *b`) | 16 |

Par valeur, la fonction appelée est plus courte (elle lit ses paramètres de `[BP+2]` à `[BP+5]`), mais l'appelant copie chaque mot : 22 instructions pour une structure de 4 mots contre 19 par pointeur, et l'écart grandit de deux instructions pour chaque mot de la structure. **Passez une structure par pointeur, sauf si elle fait un ou deux mots.** L'affectation `saved = *b` est une copie des mots, une paire de `mov` à la fois (`mov R2, [R0+1]` / `mov [R1+1], R2`), un peu plus courte que l'écriture des champs, et elle reste juste quand vous ajoutez un champ.

### Tables de saut des switch

```asm
  mov R1, R0
  ilt R1, 0
  jt R1, .case_61           ; sous le premier cas : le default
  mov R1, R0
  igt R1, 5
  jt R1, .case_61           ; au-dessus du dernier cas : le default
  mov R1, .jtab_1
  iadd R1, R0
  mov R1, [R1]
  jmp R1                    ; une table d'adresses de code, un mot par cas
```

À partir de cinq cas denses, `switch` est une **table de saut** : 11 instructions pour atteindre le cas, quel qu'il soit, puis les 2 du cas lui-même (`b_switch`). La chaîne de `if` (`a_if_chain`) coûte **3** par test qui échoue (`mov R0, [BP+2]` / `ieq R0, k` / `jf`) et son dernier cas, `kind == 5`, 20 instructions pour atteindre la réponse. Le point d'équilibre se situe vers le quatrième cas : pour `kind` 0, 1 et 2, la chaîne est plus courte (5, 8 et 11 instructions contre 13 pour le switch), et à partir de `kind` 3 c'est le switch qui l'est, avec le même temps pour chaque cas. Un switch de deux ou trois cas, ou avec des valeurs très éloignées (il se replie alors sur une chaîne de comparaisons), n'apporte rien ; une machine à états d'une douzaine d'états ([chapitre 6](06-game-loop-and-timing.fr.md#une-machine-à-états-pour-le-titre-la-partie-et-le-game-over)), si.

### Boucles et appels dans la boucle interne

`a_loop_calls` additionne 64 nombres via `clamp( table[ i ], 0, 100 )`, une fonction ; `b_loop_macro` le fait avec une macro. (Compté pour une valeur dans les limites.) Le test et le pas de la boucle coûtent 8 par passage dans les deux cas. La version avec appel dépense 16 instructions dans l'appelant (les stockages d'arguments en font l'essentiel : `mov [SP], R1`, `mov R1, 0`, `mov [SP+1], R1`, ...) et **14** dans `clamp` elle-même, avec son cadre : 38 par élément. La macro en coûte 27, mais elle **évalue `table[ i ]` trois fois**, ce qui est aussi le danger de la macro : si `v` était `next()`, elle serait appelée trois fois. Mesuré sur v32sim :

| 64 éléments | cycles `-O0` | cycles `-O3` |
|---|---|---|
| appel de `clamp()` | 2458 | 2070 |
| macro `CLAMP` | 1650 | 827 |

L'optimiseur **ne supprime pas l'appel** : à `-O3`, `clamp` est toujours appelée (ce qu'il gagne vient de la boucle autour de l'appel, dont les variables sont passées dans des registres), parce que son intégrateur refuse tout corps contenant un saut, et qu'un `?:` est un saut (donc `static inline` n'y changerait rien ; cela change quelque chose pour la `sq` des [indications](#les-indications), qui n'en a pas). Dans une boucle chaude, écrivez l'expression dans la boucle (une macro, en gardant à l'esprit ses trois évaluations), ou rendez la fonction sans saut. Et ne mettez pas d'**appel** dans une boucle que vous voulez voir déroulée.

### Globale contre locale

| 64 éléments | cycles `-O0` | cycles `-O3` |
|---|---|---|
| `a_sum_into_global` : `total += table[ i ]` | 982 | 385 |
| `b_sum_into_local` : `sum += table[ i ]` | 984 | 258 |

À `-O0`, elles sont **identiques** : `mov R0, [global_total]` coûte autant que `mov R0, [BP-1]`. La différence tient à ce que l'optimiseur a le droit de faire : une variable locale vers laquelle rien ne pointe peut vivre dans un registre (la somme reste dans `R4`), alors que la globale est toujours chargée et stockée pour chaque élément, même dans la boucle déroulée. Donc : **accumulez dans une locale, stockez dans la globale une seule fois, après la boucle.** Ici, cela vaut un tiers du temps : 258 cycles contre 385.

### Pointeur contre indice

| 64 éléments | cycles `-O0` | cycles `-O3` |
|---|---|---|
| `a_sum_indexed` : `data[ i ]`, `i < count` | 1053 | 393 (532 avec `#pragma nounroll`) |
| `b_sum_pointer` : `p < data + count` | 1055 | 407 |
| `c_sum_pointer_end` : `p < end`, `end` calculé une fois | 929 | 269 |

Écrites avec un pointeur ou avec un indice, les boucles coûtent **autant** à `-O0` (16 instructions par passage, compté : le pointeur économise l'`iadd` de l'adresse et le rend dans le test). Ce qui compte, c'est de savoir si quelque chose est **recalculé** : `p < data + count` évalue `data + count` à chaque passage (deux chargements et une addition). À `-O3`, `loop-hoist` le calcule une seule fois devant la boucle, mais cela se produit après que les passes de déroulage ont examiné la boucle et y ont renoncé, si bien que la boucle reste simple (407). Calculer `end` vous-même économise 2 instructions par passage à `-O0` (14 contre 16, compté ; 929 contre 1055, mesuré) et, comme la boucle a alors la forme que connaît le dérouleur, elle descend à 269 à `-O3`. **Sortez la borne de la boucle.**

### Déroulage de boucle

`#pragma unroll 4` (ou le comportement par défaut de l'optimiseur) répète le corps quatre fois par test. Pour la somme de 64 éléments, le gain mesuré va de 532 à 393 cycles (ici `data` et `count` sont des paramètres : quatre éléments coûtent 20 instructions plus un test de trois instructions, moins de 6 par élément, contre 8 pour la boucle non déroulée) ; le déroulage `full` d'une boucle au petit nombre de tours connu supprime complètement la boucle (`spread`, de 47 à 120 instructions) ; les deux coûtent du code. Déroulez la boucle qui est chaude et dont le corps est court, et rien d'autre.

## Erreurs courantes

- **Optimiser avant de mesurer.** Placez le compteur de cycles du [chapitre 17](17-debugging.fr.md#la-boîte-à-outils--dbgh) dans le jeu, trouvez la fonction (`--profile-by=function`), puis modifiez-la.
- **Compiler la jumelle sans `-O1`.** Ce sont les indications qui disent à v32opt que les registres sont sauvegardés par l'appelant et que votre `nounroll` existe.
- **Un pragma devant la fonction.** Il se place à l'intérieur de la fonction, devant le `for`.
- **Un appel dans une boucle que vous vouliez dérouler.** Intégrez la fonction appelée, ou sortez l'appel de la boucle.
- **Compter sur l'optimiseur pour un accumulateur global.** Utilisez une variable locale.
- **Un `asm` qui modifie BP ou SP.** La fonction n'est plus optimisée, et le cadre de la fonction suivante est faux.
- **Ne livrer que la jumelle.** Testez les deux. Quand elles diffèrent, la version brute fait foi.
- **Déboguer la jumelle.** Déboguez la version brute (`NO_OPT=1`) : les variables de la jumelle vivent dans des registres et ses lignes sont fusionnées.
- **`--yield-points` dans un jeu.** Cela coûte quatre instructions par passage de boucle, pour donner une chance à un ordonnanceur qui n'est pas là pour la saisir.

## Aide-mémoire

| Tâche | Comment |
|---|---|
| indications et jumelle optimisée | `v32cc -O1 game.c ...` puis `./Make.sh` ; la jumelle est `bin/gameOpt.v32` |
| ne pas compiler la jumelle | `NO_OPT=1 ./Make.sh` |
| lancer l'optimiseur à la main | `v32opt -O3 obj/game.asm -o obj/gameOpt.asm -v` |
| désactiver une passe | `-fno-loop-unroll-partial`, etc. (`v32opt --help`) |
| quelles indications ont été écrites | `grep '^;@' obj/game.asm` |
| intégrer / ne jamais intégrer | `static inline`, `__attribute__((noinline))` |
| dérouler / non | `#pragma unroll [N\|full]` / `#pragma nounroll` devant le `for` |
| assembleur en ligne | `asm { "mov R0, {x}" }` ; `{&x}` pour une adresse |
| un BIOS | `v32cc -b`, exactement une texture et un son |
| vérifications pour ordonnanceur | `--yield-points[=N\|loops]`, `no_yield` |
| les étapes | `-E` (C prétraité), `-c` (un `.v32o` texte) |
| chronométrer un morceau de code | deux lectures de `get_cycle_counter()` autour, dans une même trame |

---

← [17. Débogage](17-debugging.fr.md) · [Index](README.fr.md)
