[English](13-inlining-and-loops.md) | [Español](13-inlining-and-loops.es.md) | **Français**

# 13. Intégration en ligne et boucles

> **Parcours :** connaisseurs de l'assembleur (et les lecteurs étudiants et expérimentés qui suivent). Lisez d'abord les [chapitres 11](11-whole-function-analysis.fr.md) et [12](12-registers-instead-of-memory.fr.md). Il vous faut v32cc, v32opt, v32as, `packrom` et v32sim.

`-O3`, c'est `-O2` plus huit passes. L'une d'elles, `inline`, colle les petites fonctions aux endroits qui les appellent. Les sept autres travaillent sur les boucles : elles déplacent le test en bas, copient le corps plusieurs fois, remplacent l'arithmétique sur les tableaux par un pointeur, et sortent de la boucle le travail qui se répète. Le chapitre 5 a montré que `-O3` est le niveau le plus rapide pour les jeux compilés, et parfois pas le plus petit. Ce chapitre prend les huit passes une à une sur un petit programme, montre ce que chacune fait au code et ce qu'elle coûte ou économise, puis regarde lesquelles comptent dans de vrais jeux.

## Sommaire

- [L'exemple](#lexemple)
- [L'intégration en ligne : `inline`](#lintégration-en-ligne--inline)
- [Tester en bas : `loop-invert`](#tester-en-bas--loop-invert)
- [Plus de boucle du tout : `loop-unroll` et `peephole-repeat-imm`](#plus-de-boucle-du-tout--loop-unroll-et-peephole-repeat-imm)
- [Le compteur est l'adresse : `loop-index`](#le-compteur-est-ladresse--loop-index)
- [Un pointeur au lieu de `base + i` : `loop-strength`](#un-pointeur-au-lieu-de-base--i--loop-strength)
- [Quatre tours à la fois : `loop-unroll-partial`](#quatre-tours-à-la-fois--loop-unroll-partial)
- [Du travail fait une seule fois : `loop-hoist`](#du-travail-fait-une-seule-fois--loop-hoist)
- [Les huit ensemble](#les-huit-ensemble)
- [Pourquoi `-O3` peut être plus gros](#pourquoi--o3-peut-être-plus-gros)
- [Sur de vrais programmes](#sur-de-vrais-programmes)
- [En demander plus, ou moins](#en-demander-plus-ou-moins)
- [Résumé](#résumé)

## L'exemple

[`examples/ch13-loops/loops.c`](examples/ch13-loops/loops.c) contient quatre fonctions, chacune écrite pour qu'une ou deux des passes s'y appliquent :

```c
int twice( int x )                  // une petite fonction, appelée dans une boucle : inline
{
    return x * 2;
}

void brighten( void )
{
    int i;
    for( i = 0; i < N; i++ )        // N vaut 64
        copy[ i ] = twice( data[ i ] );
}

void clear16( void )                // seize tours, connus à la compilation : loop-unroll
{
    int i;
    for( i = 0; i < 16; i++ )
        table[ i ] = 0;
}

int sum64( void )                   // une borne constante trop grande pour dérouler : loop-index
{
    int i;
    int s = 0;
    for( i = 0; i < N; i++ )
        s += data[ i ];
    return s;
}

int sum_n( int n )                  // une borne connue seulement à l'exécution :
{                                   // loop-strength, loop-unroll-partial, loop-hoist
    int i;
    int s = 0;
    for( i = 0; i < n; i++ )
        s += data[ i ] + i;
    return s;
}
```

`main` appelle `sum_n( count )`, où `count` est une variable globale, donc le compilateur ne peut pas voir que la borne vaut 64. Comme au chapitre 12, `main` lance une fonction par trame, avec une trame inactive entre les tours. [`build.sh`](examples/ch13-loops/build.sh) compile le programme avec `v32cc -O1` (les indications du [chapitre 8](08-your-language.fr.md#ce-que-le-compilateur-dit-à-loptimiseur)), l'optimise avec les options que vous donnez, et emballe une cartouche. [`cycles.sh`](examples/ch13-loops/cycles.sh) affiche ce que chaque fonction ajoute à la trame inactive, en cycles par appel, ainsi que la taille du programme :

```sh
cd examples/ch13-loops
sh build.sh                         # sans options : pas de v32opt   -> bin/loops-plain.v32
sh build.sh -O2                     #                                -> bin/loops-O2.v32
sh build.sh -O3
sh build.sh -Os
sh cycles.sh bin/*.v32
```

| Version | `brighten` | `clear16` | `sum64` | `sum_n` | octets du `.vbin` |
|---|---|---|---|---|---|
| brut | 1612 | 220 | 976 | 1171 | 1128 |
| `-O2` | 1293 | 154 | 589 | 720 | 820 |
| `-O3` | **514** | **19** | **256** | **391** | 1464 |
| `-Os` | 843 | 154 | 589 | 720 | **756** |

`-O3` est de 1,8 à 8 fois plus rapide que `-O2` sur ces fonctions, et c'est la plus grosse version des quatre, plus grosse même que la version brute. `-Os`, qui est `-O3` sans les passes de boucles ni `peephole-repeat-imm`, est la plus petite, et seule `brighten` y est plus rapide qu'à `-O2`. La suite du chapitre explique chaque colonne, une passe à la fois. Chaque section part de `-O2` et ajoute une passe, pour que vous voyiez ce que cette passe fait seule (`sh build.sh -O2 -finline` et ainsi de suite). [Les huit ensemble](#les-huit-ensemble) montre ensuite comment elles se combinent.

## L'intégration en ligne : `inline`

`brighten` à `-O2` (v32cc garde `i` dans `R3`, grâce à la promotion du chapitre 12) :

```
.for_9_start:
    mov R0, R3
  ilt R0, 64
  jf R0, .for_9_end
  mov R0, global_data
    iadd R0, R3
  mov R0, [R0]
  mov [SP], R0                     ; l'argument
  call __function_twice
  mov R1, global_copy
    iadd R1, R3
  mov [R1], R0
.for_9_continue:
    iadd R3, 1
  jmp .for_9_start
```

et `twice`, que chaque tour appelle :

```
__function_twice:
  push BP
  mov BP, SP
  mov R0, [BP+2]
  imul R0, 2
.return:
  mov SP, BP
  pop BP
  ret
```

`twice` fait deux instructions de travail, et un appel en exécute huit, `call` compris. `inline` remplace le `call` par ces deux instructions. Avec `-d` ([chapitre 9](09-reading-the-output.fr.md)), `sh build.sh -O2 -finline -d` montre ce qui s'est passé ensuite :

```
  mov [SP], R0
; [DEBUG inline] Inlined CALL __function_twice (2 insns)
; [DEBUG peephole-compiler-myopia] mov R0, [SP+0]
; [DEBUG peephole-reduce] imul R0, 2
    IADD R0, R0
```

Le `[BP+2]` du corps est devenu `[SP+0]` : à l'intérieur de `twice`, `BP` aurait valu `SP` moins deux (l'adresse de retour et le `BP` sauvegardé), donc l'argument que l'appelant a stocké en `[SP]` est le `[BP+2]` de `twice`. Ensuite, les passes à lucarne du chapitre 10 ont pris le relais : `R0` contient déjà la valeur qui vient d'être stockée, donc le chargement a disparu (`peephole-compiler-myopia`), et `imul R0, 2` est devenu `iadd R0, R0` (`peephole-reduce`). La boucle fait maintenant en une instruction ce qui en prenait huit. 1293 → 843 cycles par appel, environ sept par tour. Plus rien n'appelle `twice`, donc `dce` la supprime, et le programme est aussi plus petit : 820 → 756 octets.

`mov [SP], R0` est toujours là. Il stocke l'argument que personne ne lit plus. v32opt ne supprime pas les stockages en mémoire, parce qu'il ne peut pas toujours savoir que personne ne les lit ; le [chapitre 9](09-reading-the-output.fr.md) a trouvé les mêmes restes dans la boucle de `calculation`, où l'argument est même rechargé depuis `[SP]`. Ici, `peephole-compiler-myopia` a pu supprimer le rechargement, parce que le stockage est juste avant.

Ce qui peut être intégré :

- Une fonction **sans sauts ni appels** (`-d` dit « target is non-leaf » pour les autres). `clear16` et les autres fonctions à boucle ne sont jamais intégrées, parce qu'une boucle est un saut.
- **Au plus 8 instructions** de corps, sans compter le prologue et l'épilogue. `-finline-max=N` change la limite (jusqu'à 32).
- Pas de **variables locales** : le corps peut lire ses arguments (`[BP+N]`), mais pas `[BP-N]`, et il ne doit pas modifier `SP` ni `BP` lui-même.
- Pas **récursive**, et pas marquée `noinline`.

Les `inline`, `__attribute__((always_inline))`, `hot` et `cold` de v32cc changent la limite de taille pour une fonction, et `noinline` désactive l'intégration ([chapitre 8](08-your-language.fr.md#ce-que-le-compilateur-dit-à-loptimiseur), le `docs/HINTS.md` de v32cc, et le [chapitre 16](16-what-compilers-tell-the-optimizer.fr.md#demandes--lintégration-en-ligne)).

`inline` est la seule passe de ce chapitre qui tourne dans les tours ([chapitre 11](11-whole-function-analysis.fr.md)), avec les passes de promotion, donc une boucle dont le seul appel a été intégré est ensuite promue comme n'importe quelle autre boucle sans CALL. C'est ce qui est arrivé à `sum_twice` au [chapitre 12](12-registers-instead-of-memory.fr.md#la-promotion-et--o3). Les sept autres tournent une fois, après les tours, dans l'ordre `loop-unroll`, `loop-index`, `loop-strength`, `loop-unroll-partial`, `loop-hoist`, `loop-invert`, et `peephole-repeat-imm` tourne à nouveau dans le nettoyage qui les suit.

## Tester en bas : `loop-invert`

Chaque boucle qu'écrit v32cc teste en haut et revient en arrière en bas. `sum64` à `-O2` :

```
.for_11_start:
    mov R0, R4
  ilt R0, 64
  jf R0, .for_11_end
  mov R1, global_data
    iadd R1, R4
  mov R1, [R1]
    iadd R3, R1
.for_11_continue:
    iadd R4, 1
  jmp .for_11_start
.for_11_end:
```

Chaque tour exécute deux sauts : `jf` (non pris) et `jmp`. `loop-invert` copie le test en bas, où il ne revient en arrière que tant que la boucle continue :

```
.for_11_start:
    mov R0, R4
  ilt R0, 64
  jf R0, .for_11_end
.v32opt_loop_3:
  mov R1, global_data
    iadd R1, R4
  mov R1, [R1]
    iadd R3, R1
.for_11_continue:
    iadd R4, 1
    mov R0, R4
  ilt R0, 64
    JT R0, .v32opt_loop_3
.for_11_end:
```

Le test du haut s'exécute toujours une fois, pour une boucle qui ne fait aucun tour. Ensuite, chaque tour exécute un saut au lieu de deux : un cycle de moins. 64 tours, 64 cycles : 589 → 525. Pareil pour `brighten` et `sum_n` (64 chacune) et `clear16` (16). Le prix, c'est la copie du test : trois instructions ici ; `-floop-invert-max-test=N` la limite (8 par défaut). Les quatre fonctions grossissent de 64 octets en tout.

Le test ne peut être copié que s'il s'agit de simple code sur registres (pas d'étiquette, d'appel ni de saut à l'intérieur), que l'arc arrière est un `jmp` vers l'arrière, et que le début de la boucle n'est pas l'entrée d'une fonction. Toutes les boucles qu'un compilateur écrit pour `for` et `while` remplissent ces conditions.

## Plus de boucle du tout : `loop-unroll` et `peephole-repeat-imm`

`clear16` fait exactement 16 tours, et v32opt peut le voir : le compteur part d'une constante, avance d'une constante et est comparé à une constante. À `-O2`, chaque tour compte neuf instructions :

```
    mov R3, 0
.for_10_start:
    mov R0, R3
  ilt R0, 16
  jf R0, .for_10_end
  mov R0, 0
  mov R1, global_table
    iadd R1, R3
  mov [R1], R0
.for_10_continue:
    iadd R3, 1
  jmp .for_10_start
```

`loop-unroll` écrit le corps 16 fois, sans test ni saut. Dans chaque copie, le compteur a une valeur connue, donc `global_table + i` est une adresse constante, et les pas du compteur disparaissent quand plus rien ne le lit :

```
__function_clear16:
  mov R0, 0
    mov [global_table], R0
.for_10_continue:
  mov R0, 0
    mov [130], R0
.for_10_continue_u1:
  mov R0, 0
    mov [131], R0
...
```

(`global_table` est à l'adresse 129 dans ce programme : v32cc place les variables globales à des adresses fixes, avec `%define global_table 129`.) Deux instructions par tour : 154 → 35 cycles. Le cadre est parti aussi : plus aucune variable locale n'étant en mémoire, `omit-frame-pointers` du chapitre 11 a retiré les `push BP` / `mov BP, SP` / `pop BP`.

`mov R0, 0` est toujours écrit 16 fois. **`peephole-repeat-imm`** supprime un `mov` d'un immédiat dans un registre qui contient déjà cet immédiat. Elle suit chaque registre vers l'avant dans le code en ligne droite et à travers les étiquettes vers lesquelles rien ne saute (c'est le cas des étiquettes des copies). 15 des 16 disparaissent donc : 35 → 19 cycles, et 1000 → 872 octets. Les deux passes vont ensemble : `peephole-repeat-imm` n'existe qu'à `-O3`, pour nettoyer derrière `loop-unroll`.

Une boucle n'est entièrement déroulée que si elle a **au plus 16 tours et au plus 96 instructions** une fois déroulée (`-floop-unroll-max-trips=N`, `-floop-unroll-max-size=N`). Son corps ne doit rien appeler, ni écrire le compteur autrement que par son pas, et rien hors de la boucle ne doit y sauter. `sum64` et `brighten` ont 64 tours, c'est trop. Elles passent aux passes suivantes.

## Le compteur est l'adresse : `loop-index`

Dans `sum64`, le compteur `i` (`R4`) ne sert qu'à une chose : former l'adresse `global_data + i`. `loop-index` ajoute la base au compteur, une fois, avant la boucle, et ajuste la borne en conséquence :

```
    mov R3, 0
    MOV R4, 1                      ; 0 + global_data (adresse 1)
.for_11_start:
    mov R0, R4
    ilt R0, 65                     ; 64 + global_data
  jf R0, .for_11_end
    mov R1, [R4]                   ; le compteur est l'adresse
    iadd R3, R1
.for_11_continue:
    iadd R4, 1
  jmp .for_11_start
```

`mov R1, global_data` / `iadd R1, R4` / `mov R1, [R1]` est devenu `mov R1, [R4]` : deux instructions de moins par tour, 589 → 461 cycles. La boucle de `clear16` reçoit le même traitement à `-O2 -floop-index` (154 → 122), mais à `-O3` elle est d'abord déroulée.

Les conditions sont strictes, et c'est ce qui rend la passe si bon marché : la borne doit être une constante (elle est décalée de la base à la compilation), chaque utilisation du compteur dans le corps doit être `base + i` avec cette seule base, la boucle ne doit rien appeler, et le compteur ne doit pas être lu après la boucle. `brighten` utilise deux tableaux (`data` et `copy`), et `sum_n` ajoute `i` lui-même à la somme, donc aucune des deux ne remplit les conditions.

## Un pointeur au lieu de `base + i` : `loop-strength`

`loop-strength` prend les boucles que `loop-index` laisse. Au lieu de déplacer le compteur, elle le garde et ajoute un second registre, un pointeur, qui parcourt le tableau à côté de lui. `sum_n` avec `-O2 -floop-strength` :

```
    mov R3, 0
    mov R4, 0
    MOV R2, global_data            ; le pointeur, initialisé une fois
    IADD R2, R4
.for_12_start:
    mov R0, R4
  mov R1, [BP+2]
  ilt R0, R1
  jf R0, .for_12_end
    mov R1, [R2]                   ; avant : mov R1, global_data / iadd R1, R4 / mov R1, [R1]
    iadd R1, R4                    ; i lui-même reste nécessaire
    iadd R3, R1
.for_12_continue:
    IADD R2, 1                     ; le pointeur avance avec le compteur
    iadd R4, 1
  jmp .for_12_start
```

Elle remplace trois instructions par une, et en ajoute une pour le pas du pointeur : un cycle par tour, 720 → 658. Dans `brighten`, une fois que `inline` a supprimé l'appel (à `-O3`), elle prend deux pointeurs, un pour `data` et un pour `copy`. Un pointeur n'est pris que s'il économise au moins une instruction par tour après son propre pas, et une boucle en reçoit au plus deux. Elle traite aussi `base + K*i` (un tableau de structures ou de paires, avec un pas de `K`), `base + i + c` (`a[i + 1]`), et les tableaux dans le cadre (`LEA Rt, [BP-N]`, avec les indications `escapes=` de v32cc). L'`IADD R2, R4` qui reste, et qui ajoute un compteur valant encore 0, coûte un cycle par appel, et aucune passe ne le supprime.

## Quatre tours à la fois : `loop-unroll-partial`

La borne de `sum_n` n'est connue qu'à l'exécution du programme, donc la boucle ne peut pas être entièrement déroulée. `loop-unroll-partial` construit devant elle une seconde boucle qui fait **quatre tours à la fois**, derrière un test unique qui vérifie que les quatre auront bien lieu. La boucle d'origine reste derrière et fait les 0 à 3 derniers tours. Voici `sum_n` à `-O3`, où toutes les passes de boucles ont tourné :

```
    MOV R5, [BP+2]                 ; n - 3, calculé une fois, devant
    ISUB R5, 3                     ; (c'est loop-hoist, la section suivante)
.v32opt_unroll_11:
    MOV R0, R5
    IGT R0, R4                     ; i < n - 3 : les tours i, i+1, i+2, i+3 ont tous lieu
    JF R0, .for_12_start           ; sinon : la boucle d'origine fait le reste
.v32opt_loop_5:
    mov R1, [R2]
    iadd R1, R4
    iadd R3, R1
.for_12_continue_p12:
    IADD R2, 1
    iadd R4, 1
    mov R1, [R2]
    iadd R1, R4
    iadd R3, R1
...                                ; quatre copies du corps en tout
    IADD R2, 1
    iadd R4, 1
    MOV R0, R5                     ; le même test, en bas (loop-invert)
    IGT R0, R4
    JT R0, .v32opt_loop_5
.for_12_start:                     ; la boucle d'origine, devenue le reste
    mov R0, R4
  mov R1, [BP+2]
  ilt R0, R1
  jf R0, .for_12_end
.v32opt_loop_6:
...
```

Quatre tours coûtent maintenant un test de trois instructions plus quatre corps de cinq : moins de six instructions par tour au lieu des onze de `-O2`. Seule, à partir de `-O2`, la passe fait passer `sum_n` de 720 à 484 cycles et `sum64` de 589 à 400. Avec les autres passes, comme ci-dessus, `sum_n` atteint 391 et `sum64` 256.

`sum64` est aussi déroulée de cette façon, bien que sa borne soit une constante : 64 tours, c'est trop pour `loop-unroll`. Sa boucle de reste ne tourne alors jamais (64 est un multiple de 4), mais elle est toujours là.

Le facteur est 4, ou 2 pour un corps de plus de 12 instructions, et un corps de plus de 24 instructions n'est pas touché (`-floop-unroll-partial-factor=N` et les autres options `-floop-unroll-partial-*` dans `v32opt --help`). La comparaison doit aller dans le même sens que le pas (`i < n` en comptant vers le haut, `i > n` en comptant vers le bas), la borne ne doit pas changer dans le corps, et le corps ne doit rien appeler.

La passe a aussi besoin que le registre utilisé par le test soit inutilisé à la fin de la boucle, parce que la garde l'écrit. `sum64` et `sum_n` écrivent leur résultat dans `R0` après la boucle, ce qui règle la question. `brighten` et `clear16` ne renvoient rien, et v32opt ne peut pas le voir dans le code : `R0` est le registre dans lequel une fonction C renvoie sa valeur, donc à un `ret` il compte comme encore nécessaire. v32cc le lui dit, avec `returns=0` sur la ligne `;@fn` de chaque fonction `void` ([chapitre 8](08-your-language.fr.md)), et alors `R0` est libre à leur `ret` et leurs boucles peuvent aussi être déroulées. (La boucle de `clear16` est entièrement déroulée à `-O3`, avant que cette passe ne la voie ; `-O2 -floop-unroll-partial` montre que cette passe seule la prend, de 154 à 109 cycles.) Sans l'indication, avec un v32cc plus ancien ou avec l'indication retirée, `brighten` coûte 655 cycles à `-O3` au lieu de 514.

## Du travail fait une seule fois : `loop-hoist`

Certaines instructions d'une boucle donnent la même réponse à chaque tour. `sum_n` lit sa borne sur la pile chaque fois qu'elle la teste, alors que `n` ne change jamais. `loop-hoist` fait ce travail une seule fois, devant la boucle. Avec `-O2 -floop-hoist` :

```
    mov R3, 0
    mov R4, 0
    mov R2, [BP+2]                 ; n, lu une fois
.for_12_start:
    mov R0, R4
    ilt R0, R2                     ; avant : mov R1, [BP+2] / ilt R0, R1
  jf R0, .for_12_end
```

Un chargement de moins par tour : 720 → 656 cycles. À `-O3`, la passe tourne après `loop-unroll-partial`, et ce qu'elle trouve, c'est la garde de la boucle déroulée, `MOV R0, [BP+2]` / `ISUB R0, 3`, en haut et à nouveau en bas. Les deux deviennent une copie de `R5`, où `n - 3` est calculé une fois, comme le montre le listing de la section précédente. `sum_n` passe de 406 à 391 cycles.

Ce qui peut être déplacé, c'est une **chaîne** : un `MOV` ou un `LEA` vers un registre, suivi d'arithmétique sur ce registre, où tout ce qu'elle lit reste identique pendant toute la boucle. Cela veut dire des constantes, des registres que la boucle n'écrit jamais, et un mot du cadre (`[BP+n]`) seulement si la boucle n'écrit aucune mémoire. Une boucle qui stocke dans un tableau garde ses chargements, parce que v32opt ne peut pas savoir que le stockage n'atteint jamais le mot. Les instructions qui pourraient arrêter le programme (une division par quelque chose d'inconnu) ne sont jamais déplacées, puisque devant la boucle elles s'exécuteraient même quand la boucle ne fait aucun tour.

Le résultat a besoin d'un registre libre pendant toute la boucle, et la passe en prend au plus trois nouveaux par boucle. Une boucle qui contient un `call`, une instruction de bloc (`movs`, `sets`, `cmps`) ou une directive `asm` n'est pas touchée, pas plus qu'une boucle vers laquelle revient plus d'un saut, ou dans laquelle on entre par le milieu.

## Les huit ensemble

Chaque passe seule, à partir de `-O2` (`sh build.sh -O2 -fNAME`), et chaque passe retirée de `-O3` (`sh build.sh -O3 -fno-NAME`) :

| Version | `brighten` | `clear16` | `sum64` | `sum_n` | octets |
|---|---|---|---|---|---|
| `-O2` | 1293 | 154 | 589 | 720 | 820 |
| `-O2 -finline` | **843** | 154 | 589 | 720 | 756 |
| `-O2 -floop-invert` | 1229 | 138 | 525 | 656 | 884 |
| `-O2 -floop-unroll` | 1293 | 34 | 589 | 720 | 992 |
| … plus `-fpeephole-repeat-imm` | 1293 | **19** | 589 | 720 | 872 |
| `-O2 -floop-index` | 1293 | 122 | 461 | 720 | 796 |
| `-O2 -floop-strength` | 1293 | 140 | 527 | 658 | 852 |
| `-O2 -floop-unroll-partial` | 1293 | 109 | **400** | **484** | 1404 |
| `-O2 -floop-hoist` | 1293 | 154 | 589 | 656 | 820 |
| `-O3` | **514** | **19** | **256** | **391** | 1464 |
| `-O3 -fno-inline` | 1229 | 19 | 256 | 391 | 1312 |
| `-O3 -fno-loop-invert` | 530 | 19 | 272 | 407 | 1368 |
| `-O3 -fno-loop-unroll` | 514 | 61 | 256 | 391 | 1508 |
| `-O3 -fno-peephole-repeat-imm` | 514 | 34 | 256 | 391 | 1584 |
| `-O3 -fno-loop-index` | 514 | 19 | 322 | 391 | 1516 |
| `-O3 -fno-loop-strength` | 638 | 19 | 256 | 453 | 1496 |
| `-O3 -fno-loop-unroll-partial` | 655 | 19 | 397 | 530 | 872 |
| `-O3 -fno-loop-hoist` | 514 | 19 | 256 | 406 | 1472 |

Les passes s'additionnent, et font même mieux que s'additionner. Deux exemples tirés du tableau :

- **`brighten` sans `inline`** coûte 1229 cycles à `-O3`, comme `-O2 -floop-invert`. Avec l'appel dans la boucle, aucune des autres passes de boucles ne la prend. L'intégration en ligne en fait une boucle sur laquelle elles peuvent travailler : avec `inline`, elle reçoit deux pointeurs, le test inversé et quatre copies de son corps, et coûte 514.
- **`clear16` sans `loop-unroll`** obtient quand même 61 : `loop-index` fait du compteur l'adresse, `loop-invert` déplace le test, et `loop-unroll-partial` copie le corps quatre fois. Les passes qui viennent plus tard dans l'ordre prennent ce que les précédentes laissent.

## Pourquoi `-O3` peut être plus gros

Trois des passes échangent de la taille contre de la vitesse, et les autres économisent de la taille :

| Passe | Octets qu'elle ajoute dans `loops.c` (à `-O3`) | Pourquoi |
|---|---|---|
| `inline` | +152 | les appels, la préparation des arguments et `twice` elle-même disparaissent, mais la boucle de `brighten`, désormais sans appel, est partiellement déroulée |
| `loop-index` | −52 | une instruction de moins par utilisation |
| `loop-strength` | −32 | une instruction économisée par utilisation, un pointeur et son pas ajoutés |
| `loop-invert` | +96 | une seconde copie du test de chaque boucle |
| `loop-unroll` | −44 | 16 copies du corps de `clear16`, sans test ni saut : plus petit que la boucle partiellement déroulée qu'elle recevrait sinon |
| `peephole-repeat-imm` | −120 | les 15 `mov R0, 0` répétés |
| `loop-unroll-partial` | +592 | quatre copies de chaque corps, une garde, et la boucle d'origine gardée pour le reste |
| `loop-hoist` | −8 | la soustraction d'une garde écrite une fois devant, et non en haut puis à nouveau en bas |

(Chaque chiffre est la taille de `-O3` moins la taille de `-O3 -fno-NAME`.) Le déroulage partiel en représente l'essentiel. Il rend une boucle de N instructions environ cinq fois plus grosse, ce qui est un bon échange pour une boucle qui fait beaucoup de tours et un mauvais pour une boucle qui en fait peu. Et les passes ne peuvent pas distinguer les deux, parce que la borne n'est pas connue : ce sont justement les boucles dont la borne est inconnue que cette passe déroule. Un programme entier a bien plus de boucles qui tournent quelques fois que de boucles qui tournent des milliers de fois, et c'est le sujet de la section suivante.

## Sur de vrais programmes

Les jeux du chapitre 5 à `-O3`, en retirant chaque passe à tour de rôle (`levels.sh`, les entrées du [chapitre 5](05-choosing-a-level.fr.md#quatre-jeux-cinq-compilations-chacun) ; cycles par trame, moyenne / max) :

| Version | Pong en C, v32cc `-O1` | Scroller, v32cc `-O1` | Pong en Lua, v32lua |
|---|---|---|---|
| `-O2` | 17852 octets, 2373 / 5074 | 26488 octets, 10695 / 18091 | 66168 octets, 4064 / 5053 |
| `-O3` | 17156, **1724 / 3575** | 26576, **8908 / 15658** | 67376, **4049 / 5003** |
| `-O3 -fno-inline` | 18016, 2357 / 4937 | 27492, 10263 / 17468 | 67180, 4049 / 5010 |
| `-O3 -fno-loop-invert` | 16992, 1740 / 3711 | 26160, 9310 / 16241 | 66532, 4064 / 5046 |
| `-O3 -fno-loop-strength` | 17156, 1724 / 3575 | 26576, 9020 / 15797 | 67376, 4049 / 5003 |
| `-O3 -fno-loop-unroll-partial` | 17156, 1724 / 3575 | 25976, 8926 / 15679 | 67184, 4049 / 5003 |
| `-O3 -fno-loop-hoist` | 17156, 1724 / 3576 | 26584, 8909 / 15666 | 67376, 4049 / 5003 |
| `-Os` | 16992, 1740 / 3712 | 25568, 9448 / 16418 | 66364, 4064 / 5046 |

(`-fno-loop-unroll`, `-fno-loop-index` et `-fno-peephole-repeat-imm` n'ont rien changé dans Pong en C ni dans le scroller, et seul `-fno-peephole-repeat-imm` a changé Pong en Lua, de 8 octets. Chaque version avait la signature de son jeu.)

- **`inline` représente l'essentiel de `-O3`** pour les jeux en C : sans elle, la trame de Pong en C coûte 633 cycles de plus (37 %) et celle du scroller 1355 (15 %), et les deux programmes sont plus gros. Un jeu en C appelle beaucoup de petites fonctions, et chaque appel qu'il ne fait plus économise le `call`, le `ret`, le cadre et les stockages d'arguments. Dans Pong en Lua, elle grossit le programme de 196 octets, n'économise rien en moyenne et 7 cycles sur la pire trame : le code de v32lua appelle surtout des routines d'exécution, qui sont rarement assez petites pour être intégrées.
- **`loop-invert` vient en second** : 16 cycles par trame dans Pong en C, 402 dans le scroller, 15 dans Pong en Lua. Chaque boucle a un test, et la passe ne coûte que la copie d'un test.
- **Les autres passes de boucles font peu.** Dans le scroller, `loop-strength` économise 112 cycles par trame et `loop-unroll-partial` 18, pour 600 octets. `loop-hoist` économise un cycle environ et 8 octets : les jeux ont peu de choses qui se répètent dans une boucle sans appel. Dans les deux Pong, elles n'économisent rien, et `loop-unroll-partial` coûte quand même 192 octets à Pong en Lua. Les boucles d'un jeu appellent quelque chose (dessiner, jouer un son) à presque chaque tour, et aucune de ces passes ne touche une boucle qui contient un appel. `loop-unroll` et `loop-index` n'ont rien trouvé du tout à changer dans les trois jeux.

Pour ces jeux, la vitesse de `-O3`, c'est donc `inline` plus `loop-invert`, et `-Os` garde la première et laisse tomber la seconde. La version `-O3 -fno-loop-invert` de Pong en C est d'ailleurs exactement aussi grosse que sa version `-Os`, à l'octet près, et à un cycle d'elle en vitesse. Les passes de boucles sont faites pour les boucles du genre de l'exemple de ce chapitre, qui font de nombreux tours sans appel : vider ou copier un tampon, un test de collision sur une liste d'objets, une carte de tuiles dessinée à la main. Si votre jeu a une telle boucle et que c'est là que passe le temps, `-O3` la trouvera. Sinon, `-Os` est presque aussi rapide et plus petit ([chapitre 5](05-choosing-a-level.fr.md#quel-niveau-)).

## En demander plus, ou moins

Les limites ci-dessus sont des options :

| Option | Par défaut | Ce qu'elle limite |
|---|---|---|
| `-finline-max=N` | 8 | le plus long corps intégré (0 à 32) |
| `-floop-unroll-max-trips=N` | 16 | le plus grand nombre de tours déroulés entièrement |
| `-floop-unroll-max-size=N` | 96 | le plus grand nombre d'instructions d'une boucle entièrement déroulée |
| `-floop-unroll-partial-factor=N` | 0 (4, ou 2 pour un gros corps) | les copies par tour d'une boucle partiellement déroulée (2 à 8) |
| `-floop-unroll-partial-max-body=N` | 24 | le plus gros corps déroulé partiellement |
| `-floop-invert-max-test=N` | 8 | le plus long test copié |

Pour une seule boucle ou fonction, mieux vaut le demander dans le source : `#pragma unroll N`, `#pragma nounroll`, `#pragma v32cc loop hot`/`cold` de v32cc, et `inline`/`noinline` sur une fonction. Ils arrivent à v32opt sous forme d'indications `;@loop` et `;@fn`, et n'affectent que ce sur quoi ils sont écrits. Un profil (`--profile`) dit aux passes de boucles quelles boucles tournent réellement souvent. Les deux sont traités aux chapitres [16](16-what-compilers-tell-the-optimizer.fr.md) et [18](18-tuning-profiles-and-benchmarks.fr.md).

## Résumé

- `inline` remplace l'appel d'une petite fonction (sans sauts, sans appels, sans variables locales, au plus 8 instructions) par son corps. Les passes à lucarne nettoient ensuite le passage des arguments, et `dce` supprime la fonction quand plus rien ne l'appelle. En C, elle économise à la fois du temps et de la taille.
- `loop-invert` copie le test d'une boucle en bas : un saut de moins par tour, pour une copie du test.
- `loop-unroll` écrit entièrement une boucle d'au plus 16 tours constants, et `peephole-repeat-imm` supprime les immédiats que chaque copie remet en place.
- `loop-index` replie `base + i` dans le compteur quand le compteur ne sert à rien d'autre et que la borne est une constante ; `loop-strength` ajoute un pointeur qui parcourt le tableau quand ce n'est pas le cas.
- `loop-unroll-partial` fait quatre tours par test, et garde la boucle d'origine pour les 0 à 3 derniers. C'est la passe qui rend `-O3` gros.
- `loop-hoist` calcule une fois, devant une boucle, ce qui donnerait la même réponse à chaque tour : un paramètre lu sur la pile, une adresse, la garde d'une boucle déroulée.
- Aucune des passes de boucles ne touche une boucle qui appelle quelque chose. C'est pourquoi, dans les jeux, le gain de `-O3` vient surtout de `inline` et `loop-invert`.

| Vous voulez | Faites |
|---|---|
| `-O3` sans une passe | `-O3 -fno-NAME`, par ex. `-fno-loop-unroll-partial` |
| une passe en plus de `-O2` | `-O2 -fNAME`, par ex. `-O2 -floop-invert` |
| l'intégration en ligne de `-O3`, sans coût en taille | `-Os` |
| voir ce qui a été intégré, ce qui ne l'a pas été et pourquoi | `-d`, puis `grep 'DEBUG inline' OUT.asm` |
| plus ou moins de déroulage | `-floop-unroll-max-trips=N`, `-floop-unroll-partial-factor=N`, ... ou `#pragma unroll N` sur la boucle |
| le coût de chaque fonction | une trame qui l'appelle moins une qui ne l'appelle pas ([`cycles.sh`](examples/ch13-loops/cycles.sh)) |

Précédent : [Des registres au lieu de la mémoire](12-registers-instead-of-memory.fr.md) · Haut : [Index](README.fr.md) · Suivant : [L'optimiseur, partenaire de travaux pratiques](14-the-optimizer-as-a-lab-partner.fr.md)
