[English](09-reading-the-output.md) | [Español](09-reading-the-output.es.md) | **Français**

# 9. Lire la sortie

> **Parcours :** lecteur qui connaît l'assembleur (et les lecteurs étudiants et expérimentés qui suivent). Vous devez savoir ce que sont un registre, un chargement, un rangement et un saut ; le [chapitre 4 de la série v32as](../v32as/04-assembly-essentials.fr.md), ou la [référence de l'assembleur](../asmref.fr.md), suffit. Il vous faut v32cc, v32opt, v32as et v32sim.

La partie III cherche à comprendre ce qu'a fait l'optimiseur, pas seulement si cela a aidé. Ce chapitre vous en donne les outils, qui sont tous des options dont v32opt dispose déjà : le modèle de coût qui vous dit ce que vaut un changement, `-t` pour les totaux, `-d` pour chaque changement et la passe qui l'a fait, les étiquettes et les lignes `;@` qu'il écrit, et la comparaison de deux niveaux par `diff`. Il compte ensuite une boucle à la main à chaque niveau, prédit son temps au cycle près, et vérifie la prédiction dans v32sim. Les quatre chapitres suivants utilisent ces outils sur une famille de passes chacun.

## Sommaire

- [Le modèle de coût](#le-modèle-de-coût)
- [L'exemple](#lexemple)
- [`-t` : quelles passes ont fait quelque chose](#-t--quelles-passes-ont-fait-quelque-chose)
- [`-d` : chaque changement, et qui l'a fait](#-d--chaque-changement-et-qui-la-fait)
- [Ce que `-d` ne montre pas](#ce-que--d-ne-montre-pas)
- [Les étiquettes que crée v32opt](#les-étiquettes-que-crée-v32opt)
- [Les lignes `;@` dans la sortie](#les-lignes--dans-la-sortie)
- [Comparer deux niveaux](#comparer-deux-niveaux)
- [Compter une boucle à la main](#compter-une-boucle-à-la-main)
- [Résumé](#résumé)

## Le modèle de coût

Tout ce que fait v32opt est jugé à l'aune de deux nombres, et sur Vircon32 les deux peuvent se compter dans un listing ([chapitre 1](01-introduction.fr.md#ce-que--plus-rapide--veut-dire-sur-cette-machine)) :

| | coûte | se compte comme |
|---|---|---|
| **temps** | un cycle par instruction exécutée, quelle que soit l'instruction | les instructions sur le chemin que suit le programme |
| **taille** | un mot par instruction, plus un par immédiat | les instructions du fichier, plus leurs immédiats |

Un **immédiat** est une valeur portée par l'instruction elle-même : une constante (`ilt R0, 3000`), une adresse ou une étiquette (`mov R0, [global_total]`, `jf R0, .for_9_end`), ou un décalage mémoire (`mov [SP+1], R2`). Il coûte un mot de programme et aucun temps. Ainsi `mov R0, R2` et `mov R0, 3000` prennent tous deux un cycle, et le second fait le double de taille. `[SP+0]` est la même instruction que `[SP]`, un mot ([taille des instructions](../asmref.fr.md#taille-des-instructions-et-formes-dopérandes)).

Les conséquences apparaissent tout au long de la partie III :

- Un changement qui retire une instruction d'une boucle économise un cycle par tour, aussi simple que soit l'instruction.
- Un changement peut rendre le programme à la fois plus rapide et plus gros : copier le test d'une boucle en bas de celle-ci ([chapitre 13](13-inlining-and-loops.fr.md#tester-en-bas--loop-invert)) ajoute des mots et retire des instructions exécutées.
- Remplacer un registre par une constante (repli des constantes, chapitre 11) peut rendre le programme *plus gros* sans rien économiser à l'exécution, car la constante a besoin d'un mot d'immédiat ; cela ne paie que si cela permet un autre changement ensuite.

L'assembleur peut compter pour vous. `v32as -T` liste chaque instruction qu'il encode, avec son immédiat s'il en a un, donc :

```sh
$ v32as -c -T obj/work.asm | grep -c '^instruction:'
157
$ v32as -c -T obj/work.asm | grep -c '^immediate:'
86
```

157 instructions et 86 immédiats : avec les 2 mots de données du programme (la chaîne `"O"`), cela fait 245 mots, et le fichier `.vbin` fait 12 octets d'en-tête plus 245 × 4 octets = 992 octets. En `-O3` : 150 + 94 + 2 = 246 mots, 996 octets, un peu *plus* que le programme simple, car `-O3` recopie quatre fois le corps de la boucle ([plus bas](#compter-une-boucle-à-la-main)).

## L'exemple

[`examples/ch09-reading/work.c`](examples/ch09-reading/work.c) est le programme du [chapitre 8](08-your-language.fr.md) : la lettre O traverse l'écran, et toutes les 30 trames un calcul de 3000 tours s'exécute, chaque tour appelant une petite fonction :

```c
int mix( int a, int b )
{
    return a * 3 + b;
}

void calculation( void )
{
    int i;
    for( i = 0; i < WORK; i++ )
        total = mix( total, i ) & 1023;
}
```

Compilez-le avec les indications de v32cc (`-O1`, chapitre 8), et optimisez-le à chaque niveau dans des fichiers que vous pouvez lire :

```sh
$ cd examples/ch09-reading
$ v32cc -O1 work.c -o obj/work.asm --rom-xml obj/work.xml
$ for l in O1 O2 O3 Os; do v32opt obj/work.asm -$l -o obj/work$l.asm; done
```

Voici ce que v32cc a écrit pour les deux fonctions, sans les lignes `;@` :

```asm
__function_mix:
  push BP
  mov BP, SP
  mov R0, [BP+2]
  imul R0, 3
  mov R1, [BP+3]
  iadd R0, R1
.return:
  mov SP, BP
  pop BP
  ret

__function_calculation:
  push BP
  mov BP, SP
  isub SP, 3
  mov R0, 0
  mov [BP-1], R0
.for_9_start:
  mov R0, [BP-1]
  ilt R0, 3000
  jf R0, .for_9_end
  mov R0, [global_total]
  mov [SP], R0
  mov R0, [BP-1]
  mov [SP+1], R0
  call __function_mix
  and R0, 1023
  mov [global_total], R0
.for_9_continue:
  mov R0, [BP-1]
  mov R1, R0
  iadd R1, 1
  mov [BP-1], R1
  jmp .for_9_start
.for_9_end:
.return:
  mov SP, BP
  pop BP
  ret
```

`i` vit dans le cadre à `[BP-1]` ; `isub SP, 3` le réserve, ainsi que deux mots en dessous pour les arguments de `mix`, que la boucle range à `[SP]` et `[SP+1]` et que `mix` lit comme `[BP+2]` et `[BP+3]` (au-dessus de son `BP` sauvegardé et de l'adresse de retour). La section sur la [convention d'appel](../asmref.fr.md#convention-dappel) de la référence décrit cette disposition.

## `-t` : quelles passes ont fait quelque chose

Le [chapitre 3](03-first-optimization.fr.md#lui-demander-ce-quil-a-fait---v-et--t) a présenté `-v` et `-t`. Pour la lecture, `-t` à deux niveaux côte à côte est le premier coup d'œil le plus rapide :

```sh
$ v32opt obj/work.asm -O2 -t -o /dev/null
peephole-forwarding:2
peephole-movs:1
peephole-dead-regs:1
peephole-copies:3
constant-folding:1
omit-frame-pointers:8
promote-loops:4
total:20
$ v32opt obj/work.asm -O3 -t -o /dev/null
peephole-compiler-myopia:4
peephole-forwarding:3
peephole-movs:1
peephole-dead-regs:2
peephole-copies:7
dce:7
inline:8
promote-regs:7
loop-invert:3
loop-unroll-partial:1
total:43
```

On a déjà une histoire. `-O2` a supprimé la mise en place du cadre de deux petites fonctions de bibliothèque (`end_frame` et `get_selected_texture`, quatre instructions chacune), et placé une variable dans un registre (`promote-loops`, quatre lignes), alors même que la boucle qui la contient appelle une fonction ; les passes à lucarne ont ensuite fait le ménage derrière elle. `-O3` a collé huit appels (`inline`), supprimé sept fonctions que plus personne n'appelait (`dce`), et seulement *ensuite* placé une variable dans un registre avec une autre passe (`promote-regs`) ; après quoi deux passes sur les boucles ont pris en charge une boucle que `-O2` laisse tranquille (`loop-invert`, `loop-unroll-partial`). Pourquoi les deux niveaux promeuvent avec des passes différentes, c'est une question à laquelle ce chapitre répond [plus bas](#comparer-deux-niveaux).

Les décomptes sont exprimés dans les unités propres aux passes : des instructions pour la plupart, des appels pour `inline`, des fonctions pour `dce`, des boucles pour `loop-invert`. `-O3 -v` ajoute les tours : ici deux, et le second a trouvé trois changements que le premier avait rendus possibles. Il montre aussi que les deux niveaux se sont exécutés deux fois : `calculation` utilise désormais `R2`, ce que sa ligne `;@fn ... clobbers=R0-R1` ne prévoyait pas, tandis que `main` garde une valeur dans `R2` à travers l'appel, donc v32opt a réoptimisé le programme sans se fier à cette liste ([chapitre 12](12-registers-instead-of-memory.fr.md)). `-t` ne compte que l'exécution dont la sortie est écrite.

## `-d` : chaque changement, et qui l'a fait

`-d` écrit la sortie avec chaque changement marqué. Une ligne qu'une passe a supprimée ou remplacée reste sous forme de commentaire, `; [DEBUG pass] old line`, au-dessus de ce qui l'a remplacée, et certaines passes ajoutent un commentaire qui explique une décision. Les lignes optimisées elles-mêmes sont indentées de quatre espaces, celles qui n'ont pas été touchées de deux. Voici `calculation` en `-O3` :

```sh
$ v32opt obj/work.asm -O3 -d -o obj/workO3d.asm
[DEBUG inline] Inlined 8 call(s) total
```

```asm
__function_calculation:
  push BP
  mov BP, SP
  isub SP, 3
; [DEBUG promote-regs] PROMOTE-REGS: [BP-1] lives in R2 (always written before read: no load)
; [DEBUG peephole-copies] mov R0, 0
; [DEBUG promote-regs] mov [BP-1], R0
; [DEBUG peephole-copies] mov R2, R0
    mov R2, 0
.v32opt_unroll_1:
    MOV R0, R2
    ILT R0, 2997
    JF R0, .for_9_start
.v32opt_loop_2:
  mov R0, [global_total]
  mov [SP], R0
    mov [SP+1], R2
    mov R0, [SP+0]
    imul R0, 3
    iadd R0, R2
  and R0, 1023
  mov [global_total], R0
.for_9_continue_p2:
    iadd R2, 1
  ...                              (corps, .for_9_continue_p3, iadd ; corps, .for_9_continue_p4, iadd)
  mov R0, [global_total]
  mov [SP], R0
    mov [SP+1], R2
    mov R0, [SP+0]
    imul R0, 3
    iadd R0, R2
  and R0, 1023
  mov [global_total], R0
.for_9_continue_p5:
    iadd R2, 1
    MOV R0, R2
    ILT R0, 2997
    JT R0, .v32opt_loop_2
.for_9_start:
; [DEBUG promote-regs] mov R0, [BP-1]
    mov R0, R2
  ilt R0, 3000
  jf R0, .for_9_end
.v32opt_loop_3:
  mov R0, [global_total]
  mov [SP], R0
; [DEBUG promote-regs] mov R0, [BP-1]
; [DEBUG peephole-copies] mov R0, R2
; [DEBUG peephole-copies] mov [SP+1], R0
    mov [SP+1], R2
; [DEBUG inline] Inlined CALL __function_mix (4 insns)
    mov R0, [SP+0]
    imul R0, 3
; [DEBUG peephole-forwarding] mov R1, [SP+1]
; [DEBUG peephole-dead-regs] MOV R1, R2
; [DEBUG peephole-forwarding] iadd R0, R1
    iadd R0, R2
  and R0, 1023
  mov [global_total], R0
.for_9_continue:
; [DEBUG promote-regs] mov R0, [BP-1]
; [DEBUG peephole-dead-regs] mov R0, R2
; [DEBUG peephole-forwarding] mov R1, R0
; [DEBUG peephole-copies] mov R1, R2
; [DEBUG peephole-copies] iadd R1, 1
    iadd R2, 1
; [DEBUG promote-regs] mov [BP-1], R1
; [DEBUG peephole-copies] mov R2, R1
    mov R0, R2
  ilt R0, 3000
    JT R0, .v32opt_loop_3
.for_9_end:
.return:
  mov SP, BP
  pop BP
  ret
```

(`[DEBUG inline] Inlined 8 call(s) total` est affiché dans le terminal, pas écrit dans le fichier. La ligne `...` est de nous, pour gagner de la place : le fichier contient les quatre copies.)

Il y a maintenant deux boucles. La seconde, à partir de `.for_9_start`, est la boucle qu'a écrite v32cc, avec chaque changement marqué. La première, à partir de `.v32opt_unroll_1`, est une copie que `loop-unroll-partial` a placée devant elle : quatre tours de corps, exécutés tant qu'il reste au moins quatre tours (`i < 2997`), après quoi la boucle d'origine fait ce qui reste. Les copies ne portent pas de commentaires `[DEBUG]` à elles : elles ont été faites à partir de la boucle telle que les passes précédentes l'avaient laissée, donc leur historique est celui de l'original en dessous. Le [chapitre 13](13-inlining-and-loops.fr.md#quatre-tours-à-la-fois--loop-unroll-partial) explique la passe.

La façon de lire une suite de commentaires `[DEBUG]` est de la lire **comme l'historique des lignes qui suivent**. Chaque ligne écrite par v32cc qu'une passe a touchée a ses propres commentaires, dans l'ordre : le premier montre la ligne telle que v32cc l'a écrite, chacun des suivants la ligne telle que la passe précédente l'a laissée, et l'historique se termine soit par une ligne indentée (ce qui reste), soit par rien (la ligne a disparu). Prenez l'incrément `i++` de la boucle d'origine, que v32cc a écrit en quatre instructions :

```asm
; [DEBUG promote-regs] mov R0, [BP-1]       ligne 1 : i est désormais dans R2, donc le chargement est devenu « mov R0, R2 »...
; [DEBUG peephole-dead-regs] mov R0, R2     ...puis a disparu : plus rien n'avait besoin de R0
; [DEBUG peephole-forwarding] mov R1, R0    ligne 2 : est devenue « mov R1, R2 », en lisant directement R2...
; [DEBUG peephole-copies] mov R1, R2        ...puis a disparu : l'addition peut agir sur R2 lui-même
; [DEBUG peephole-copies] iadd R1, 1        ligne 3 : est devenue...
    iadd R2, 1                              ...ceci, la seule instruction qui reste
; [DEBUG promote-regs] mov [BP-1], R1       ligne 4 : le rangement est devenu « mov R2, R1 »...
; [DEBUG peephole-copies] mov R2, R1        ...puis a disparu : R2 contient déjà le résultat
```

Quatre passes ont fait sept changements sur quatre lignes, et il reste une instruction. Le corps de la boucle se lit de la même façon. `mov R1, [SP+1]` est la fonction `mix` collée qui lit son second argument : forwarding a vu que la boucle venait d'y ranger R2 et en a fait `MOV R1, R2`, dead-regs a supprimé cette copie, et forwarding a transformé `iadd R0, R1` en `iadd R0, R2`. La valeur est toujours rangée à `[SP+1]`, mais plus rien ne la relit.

Le premier commentaire de la fonction est d'un autre genre : une explication. `promote-regs` dit quel mot du cadre il a placé dans quel registre, et pourquoi il n'avait besoin d'aucun chargement au départ (`always written before read`). Les passes qui prennent des décisions (`promote-*`, `inline`, les passes sur les boucles) écrivent de telles lignes ; les passes à lucarne se contentent d'enregistrer les lignes qu'elles changent.

> [!TIP]
> La sortie de `-d` est un programme. Ici, elle s'assemble exactement en le même `.vbin` que la sortie sans `-d` (`cmp` ne trouve aucune différence), donc vous pouvez construire et exécuter le fichier annoté pendant que vous le lisez.

## Ce que `-d` ne montre pas

Tous les changements ne laissent pas de commentaire là où ils ont eu lieu :

- **Les fonctions supprimées** disparaissent. `dce:7` dans `-t` signifie que sept fonctions ont disparu du fichier, dont `mix` (`inline` a collé son unique appel), et `-d` n'a rien à en dire. Comparez les étiquettes de fonctions de l'entrée et de la sortie pour savoir lesquelles.
- **L'inversion de boucle** ne se repère qu'à ce qu'elle ajoute : une nouvelle étiquette (`.v32opt_loop_2`, `.v32opt_loop_3`), et un test en bas de la boucle. Le `jmp .for_9_start` qu'elle a remplacé n'a pas de commentaire.
- **Le déroulage partiel** ne se repère qu'à ses étiquettes et à sa garde, comme ci-dessus. Sa garde est écrite en majuscules (`MOV R0, R2`), comme v32opt écrit les instructions qu'il invente plutôt que celles qu'il copie ou modifie (`MOV R2, 0` en `-O2`, `JT` en bas d'une boucle inversée), ce qui les rend faciles à repérer.
- **Le total d'`inline`** (`Inlined 8 call(s)`) va dans le terminal, comme plus haut. Chaque appel collé est marqué sur place (`Inlined CALL __function_mix (4 insns)`).

Lisez donc `-d` en même temps que `-t` : si `-t` liste une passe que vous ne trouvez pas dans le fichier `-d`, c'est l'un de ces cas.

## Les étiquettes que crée v32opt

v32opt n'ajoute des étiquettes que là où une nouvelle cible de saut est nécessaire. Deux passes en créent :

| Étiquette | Créée par | Marque |
|---|---|---|
| `.v32opt_loop_N` (ou `__v32opt_loop_N`) | `loop-invert` | le haut du corps d'une boucle, vers lequel saute le test recopié en bas |
| `.v32opt_unroll_N` (ou `__v32opt_unroll_N`) | `loop-unroll-partial` | la garde devant une boucle partiellement déroulée |
| l'étiquette propre de la boucle plus `_pN` (`.for_9_continue_p2`) | `loop-unroll-partial` | une étiquette du corps, dans la N-ième copie |
| l'étiquette propre de la boucle plus `_uN` | `loop-unroll` | une étiquette du corps, dans la N-ième copie d'une boucle entièrement déroulée |

Le préfixe suit les étiquettes de la boucle modifiée : v32cc écrit des étiquettes locales (`.for_9_start`), donc celles de v32opt sont locales aussi ; v32lua écrit des étiquettes `__`, et celles de v32opt aussi dans sa sortie. Les étiquettes écrites par le compilateur restent, même quand plus rien n'y saute (`.for_9_continue` ci-dessus) : une étiquette ne coûte aucun mot dans le programme. N s'incrémente au fil du fichier.

## Les lignes `;@` dans la sortie

v32opt garde dans sa sortie les indications du compilateur, ajustées à ce qu'il a fait :

- L'**en-tête** reste : `;@hints 1 abi=caller-save` est toujours la première ligne.
- Les **lignes `;@fn`** des fonctions qu'il a supprimées partent avec elles : `work.asm` en contient 10, `workO3.asm` 3, les sept qu'a supprimées `dce` ont disparu.
- Les **marqueurs de source** (`;@src FILE:LINE`, venant du `-g` de v32cc) se déplacent avec le code qu'ils décrivent, ce qui permet à un débogueur d'afficher votre ligne de C dans un programme optimisé ([chapitre 19](19-debugging-optimized-code.fr.md)). Ils rendent aussi la sortie plus facile à lire. Compilée avec `-g` et optimisée en `-O3`, `calculation` se lit ainsi :

  ```asm
  .v32opt_loop_2:
  ;@src work.c:22
    mov R0, [global_total]
    mov [SP], R0
      mov [SP+1], R2
  ;@src work.c:15
      mov R0, [SP+0]
      imul R0, 3
      iadd R0, R2
  ;@src work.c:22
    and R0, 1023
    mov [global_total], R0
  ```

  La ligne 15 est `return a * 3 + b;`, le corps de `mix`, désormais à l'intérieur de la boucle de la ligne 22. En tête de la fonction, un **enregistrement de variable** a lui aussi été réécrit : `;@var i loc=R2 type=int` dit que `i` est maintenant dans R2. `-g0` retire les marqueurs de la sortie ; `--check-src` et `--check-vars` les vérifient.

## Comparer deux niveaux

Deux niveaux diffèrent par un ensemble connu de passes, donc un `diff` de leurs sorties montre ce que ces passes ont fait. Les fichiers entiers diffèrent en de nombreux endroits dès qu'`inline` intervient ; une fonction à la fois, c'est plus simple. Sans les lignes de commentaire :

```sh
$ fn() { grep -v '^\s*;' "$1" | sed -n '/^__function_calculation:/,/^  ret/p'; }
$ diff <(fn obj/workOs.asm) <(fn obj/workO3.asm)
5a6,53
> .v32opt_unroll_1:
>     MOV R0, R2
>     ILT R0, 2997
>     JF R0, .for_9_start
> .v32opt_loop_2:
...                                (les quatre copies du corps)
>     MOV R0, R2
>     ILT R0, 2997
>     JT R0, .v32opt_loop_2
9a58
> .v32opt_loop_3:
20c69,71
<   jmp .for_9_start
---
>     mov R0, R2
>   ilt R0, 3000
>     JT R0, .v32opt_loop_3
```

`-Os` est `-O3` sans les passes sur les boucles, et dans cette fonction la différence tient exactement à deux d'entre elles. `loop-unroll-partial` a ajouté tout le premier bloc : la garde, les quatre copies, et leur test. `loop-invert` a fait les trois derniers changements : le saut de retour vers le test en haut est devenu une copie du test en bas, qui ne saute en arrière que tant que la boucle continue. Cela fait trois instructions au lieu d'une dans le code de la boucle, et (comme le compte la section suivante) une instruction de moins par tour.

L'autre diff qui compte ici est celui entre le code de v32cc et `-O2` :

```sh
$ diff <(fn obj/work.asm) <(fn obj/workO2.asm)
6a7
>     MOV R2, 0
8c9
<   mov R0, [BP-1]
---
>     mov R0, R2
13,14c14
<   mov R0, [BP-1]
<   mov [SP+1], R0
---
>     mov [SP+1], R2
19,22c19
<   mov R0, [BP-1]
<   mov R1, R0
<   iadd R1, 1
<   mov [BP-1], R1
---
>     iadd R2, 1
```

En `-O2`, `i` vit dans `R2`, bien que la boucle appelle toujours `mix`. Selon la convention d'appel de v32cc (l'en-tête dit `caller-save`), un appel peut modifier n'importe quel registre, donc normalement une valeur dans un registre ne survit pas à un appel. Mais v32cc a aussi écrit ce que `mix` modifie réellement, `;@fn __function_mix leaf escapes=none clobbers=R0-R1`, donc `R2` est sûr à travers cet appel, et `promote-loops` y charge `i` une seule fois, avant la boucle (`MOV R2, 0` : `constant-folding` a vu que la valeur chargée est le 0 qui vient d'être rangé). Le [chapitre 12](12-registers-instead-of-memory.fr.md#un-appel) donne les détails. En `-O3`, `inline` supprime d'abord l'appel, et `promote-regs` n'a ensuite plus rien sur son chemin, pour toute la fonction. Une boucle sans appel est aussi ce dont ont besoin les passes sur les boucles, et `loop-unroll-partial` a besoin d'une chose de plus, que v32cc dit aussi : `calculation` ne renvoie rien (`returns=0`), donc `R0`, qu'utilise sa garde, est libre à la fin de la boucle. C'est le schéma de la plupart des gains de `-O3` : une passe lève l'obstacle d'une autre.

## Compter une boucle à la main

Passons à la prédiction. Comptez les instructions d'un tour de la boucle, du test au saut de retour, à chaque niveau. Pour le programme simple, le tour inclut l'appel et toute la fonction `mix` :

| | test | corps avant l'appel | l'appel et `mix` | après l'appel | `i++` | retour | **par tour** |
|---|---|---|---|---|---|---|---|
| simple | 3 | 4 | 1 + 9 | 2 | 4 | 1 | **24** |
| `-O2` | 3 | 3 | 1 + 9 | 2 | 1 | 1 | **20** |
| `-Os` | 3 | 3 + 3 (`mix`, intégrée en ligne) | | 2 | 1 | 1 | **13** |
| `-O3`, quatre tours | 3 (en bas) | 4 × (3 + 3) | | 4 × 2 | 4 × 1 | | **39**, 9,75 par tour |

(En `-O3`, le test en bas *est* le saut de retour : `MOV R0, R2 / ILT R0, 2997 / JT R0, .v32opt_loop_2`, une fois tous les quatre tours. 3000 est un multiple de quatre, donc la boucle déroulée fait les 3000 tours, et la boucle d'origine en dessous n'exécute son test qu'une fois, pour constater qu'il ne reste rien.)

3000 tours à 24 instructions, cela fait 72 000 cycles ; à 20, 60 000 ; 750 fois quatre tours à 39, 29 250. Autour de la boucle viennent quelques instructions qui s'exécutent une fois par calcul : le `call` et la mise en place de la fonction, le dernier test (celui qui termine la boucle), et le retour. Pour le programme simple, cela fait 6 + 3 + 3 = 12 (l'appel, cinq instructions de mise en place ; le test qui termine la boucle ; le retour). `-O2` en ajoute une, `MOV R2, 0` : 13. `-Os` en a 5 + 3 + 3 = 11 : `mov R2, 0` remplace deux instructions de la mise en place, et le 3 du milieu est le test *avant* le premier tour (le test en bas du dernier tour, celui qui ne saute pas en arrière, fait partie des 13 de ce tour). `-O3` a ces 11 plus la garde avant les quatre premiers tours, 3 de plus : 14. Coût prédit d'un calcul : 72 012 cycles en simple, 60 013 en `-O2`, 39 011 en `-Os`, 29 264 en `-O3`.

[`extra.sh`](examples/ch09-reading/extra.sh) le mesure. Il exécute une cartouche dans v32sim et compare la trame la plus lente, celle qui contient le calcul, avec la trame précédente, qui fait tout le reste de la même façon :

```sh
$ ./Make.sh
$ sh extra.sh bin/work.v32 bin/workOpt.v32
bin/work.v32         frame 280: 72129 cycles, frame 279: 117 cycles, extra 72012
bin/workOpt.v32      frame 280: 29334 cycles, frame 279: 70 cycles, extra 29264
$ V32OPT_FLAGS=-O2 ./Make.sh
$ sh extra.sh bin/workOpt.v32
bin/workOpt.v32      frame 280: 60122 cycles, frame 279: 109 cycles, extra 60013
$ V32OPT_FLAGS=-Os ./Make.sh
$ sh extra.sh bin/workOpt.v32
bin/workOpt.v32      frame 280: 39082 cycles, frame 279: 71 cycles, extra 39011
```

Chaque prédiction, au cycle près. (La trame ordinaire coûte moins cher dans chaque jumeau, 117 → 109 → 70 cycles, parce que les petites fonctions qu'elle appelle ont perdu la mise en place de leur cadre en `-O2` et ont été collées dans `main` en `-O3`. Les cycles supplémentaires n'en tiennent pas compte.)

C'est la méthode du reste de la partie III : lire la sortie, compter ce qu'un changement devrait économiser, et laisser v32sim confirmer. Deux autres observations tirées du tableau, à garder pour les chapitres suivants :

- **L'inversion de boucle vaut une instruction par tour**, et coûte au programme trois mots par boucle (deux des instructions du test recopié portent des immédiats ; le `jmp` qu'elle remplace en avait un). Après un déroulage partiel, il ne reste qu'un saut de retour tous les quatre tours à économiser.
- **Le déroulage partiel vaut ici 3,25 instructions par tour** (13 → 9,75 : trois tests et sauts sur quatre disparaissent), et coûte 280 octets : `-O3 -fno-loop-unroll-partial` donne un programme de 716 octets, `-O3` un programme de 996 octets.
- **La boucle de `-O3` fait encore un travail dont on voit qu'il est inutile.** La fonction `mix` intégrée lit son premier argument à `[SP]`, où la boucle vient de ranger R0 (`mov [SP], R0` puis `mov R0, [SP+0]`), et les rangements à `[SP]` et `[SP+1]` qui ne servaient qu'à passer les arguments à `mix` sont toujours là : trois des neuf instructions de chaque copie sont des restes de l'appel. Le [chapitre 13](13-inlining-and-loops.fr.md#lintégration-en-ligne--inline), sur l'intégration en ligne, revient sur ce que laisse derrière lui un appel collé, et la [partie IV](15-labs.fr.md) vous demande de battre l'optimiseur sur des boucles comme celle-ci.

## Résumé

- **Modèle de coût** : le temps, ce sont les instructions exécutées, un cycle chacune ; la taille, ce sont les instructions plus les immédiats, un mot chacun. `v32as -c -T` compte les deux.
- **`-t`** à deux niveaux donne les totaux par passe ; lisez-le en premier. Ses unités sont celles des passes (instructions, appels, fonctions, boucles).
- **`-d`** garde chaque ligne supprimée ou remplacée sous la forme `; [DEBUG pass] line` au-dessus de sa remplaçante, et certaines passes expliquent leurs décisions. Lisez une suite de commentaires de haut en bas, comme l'historique d'une ligne. Le fichier `-d` s'assemble en le même programme.
- **Absent de `-d`** : les fonctions supprimées, le saut remplacé par `loop-invert`, l'historique des copies que fait `loop-unroll-partial`, et le total d'`inline` (dans le terminal).
- **Étiquettes** : `.v32opt_loop_N` (inversion de boucle), `.v32opt_unroll_N` et `_pN` (déroulage partiel), `_uN` (déroulage complet), locales ou `__` comme celles de la boucle.
- **Les lignes `;@`** restent avec le code : l'en-tête, les lignes `;@fn` des fonctions qui survivent, les marqueurs `;@src` et les enregistrements `;@var` de `-g`, qui rendent aussi la sortie plus facile à lire.
- **Comparez** une fonction à la fois entre deux niveaux ; les passes qui diffèrent expliquent le diff, et un diff qui n'est pas celui que vous attendiez pose une question.
- **Comptez une boucle** par tour, ajoutez ce qui s'exécute une fois, et v32sim le confirme au cycle près : 24 → 9,75 instructions par tour, 72 012 → 29 264 cycles.

| Vous voulez | Faites |
|---|---|
| les totaux par passe | `v32opt IN.asm -O3 -t -o /dev/null` |
| chaque changement, marqué | `v32opt IN.asm -O3 -d -o OUT.asm` |
| vos lignes de C dans la sortie | compilez avec `-g` ; `-g0` pour les retirer |
| instructions et mots | `v32as -c -T FILE.asm \| grep -c '^instruction:'` (et `'^immediate:'`) |
| deux niveaux, une fonction | `diff <(fn A.asm) <(fn B.asm)` avec `fn` comme ci-dessus |
| les cycles d'un morceau de code | la trame qui l'exécute moins une trame qui ne l'exécute pas (`extra.sh`) |

Précédent : [Votre langage et v32opt](08-your-language.fr.md) · Haut : [Index](README.fr.md) · Suivant : [Les passes à lucarne](10-the-peephole-passes.fr.md)
