[English](16-what-compilers-tell-the-optimizer.md) | [Español](16-what-compilers-tell-the-optimizer.es.md) | **Français**

# 16. Ce que les compilateurs disent à l'optimiseur

> **Parcours :** lecteurs expérimentés (et connaisseurs de l'assembleur). Lisez d'abord les [chapitres 11](11-whole-function-analysis.fr.md), [12](12-registers-instead-of-memory.fr.md) et [13](13-inlining-and-loops.fr.md). Il vous faut v32opt, v32as, `packrom` et v32sim ; v32cc pour une section.

v32opt voit de l'assembleur, et l'assembleur en dit moins que le programme dont il vient. Si un mot du cadre peut être atteint par un pointeur, quels registres un appel modifie, si un chargement peut être omis : le compilateur le savait, et les instructions ne le disent pas. Une **indication** est un commentaire, commençant par `;@`, qui le dit. Ce chapitre passe en revue les indications une à une, chacune sur un petit programme, avec ce qu'elle rapporte et ce qui se passe quand elle est fausse. Le format complet est dans le `doc/hints.md` de v32opt.

## Sommaire

- [Trois règles](#trois-règles)
- [Les programmes](#les-programmes)
- [Ce qu'écrit un compilateur](#ce-quécrit-un-compilateur)
- [La convention d'appel](#la-convention-dappel)
- [Quels registres un appel modifie](#quels-registres-un-appel-modifie)
- [Une liste fausse](#une-liste-fausse)
- [Quels mots du cadre s'échappent](#quels-mots-du-cadre-séchappent)
- [Les accès volatils](#les-accès-volatils)
- [Demandes : l'intégration en ligne](#demandes--lintégration-en-ligne)
- [Demandes : les boucles](#demandes--les-boucles)
- [Le code rarement exécuté](#le-code-rarement-exécuté)
- [Écrire des indications à la main](#écrire-des-indications-à-la-main)
- [Résumé](#résumé)

## Trois règles

- **Une indication est un commentaire.** Un fichier avec indications s'assemble exactement en la même cartouche que le fichier sans elles. Seul v32opt les lit.
- **Une indication absente est sans danger.** Sans elle, v32opt suppose le pire, et un attribut ou un mot-clé `;@` qu'il ne connaît pas est ignoré.
- **Un fait faux donne un programme faux.** v32opt vérifie ce qu'il peut vérifier à peu de frais et croit le reste.

La dernière règle ne s'applique qu'à l'un des deux genres d'indications :

| Genre | Indications | Ce qu'elles sont | Si elles sont fausses |
|---|---|---|---|
| **faits** | `abi=`, `clobbers=`, `escapes=`, `returns=`, `;@v` | des choses que l'auteur *sait* sur le code | le programme optimisé peut se comporter différemment |
| **demandes** | `inline`, `alwaysinline`, `noinline`, `hot`, `cold`, `;@loop`, `;@cold` | des choses que l'auteur *demande* | le programme est plus lent ou plus gros qu'il ne pourrait l'être ; v32opt vérifie toujours que chaque changement est permis |

## Les programmes

Les programmes sont dans [`examples/ch16-hints/`](examples/ch16-hints/). Ce sont des programmes de travaux pratiques, comme ceux du [chapitre 14](14-the-optimizer-as-a-lab-partner.fr.md#le-banc-dessai) : chacun stocke ses résultats en RAM et s'arrête, et [`lab.sh`](examples/ch14-partner/lab.sh) en construit un, le lance dans v32sim, vérifie les résultats et compte les instructions exécutées et les mots du programme. Ils sont écrits comme l'écrit un compilateur (fonctions nommées `__function_*`, un cadre, des variables locales sur la pile).

[`variants.sh`](examples/ch16-hints/variants.sh) écrit chaque variante utilisée plus bas dans `var/` : l'un des programmes avec une ou deux lignes d'indications ajoutées, de sorte que la différence entre deux fichiers soit l'indication.

```sh
$ sh variants.sh
$ sh ../ch14-partner/lab.sh var/sum-hinted.asm -O2
sum-hinted, -O2: results ok, 583 cycles, 71 words
```

[`check.sh`](examples/ch16-hints/check.sh) reconstruit chaque variante et compare tous les chiffres de ce chapitre avec ceux de [`expected.txt`](examples/ch16-hints/expected.txt).

## Ce qu'écrit un compilateur

[`facts.c`](examples/ch16-hints/facts.c) contient un exemple de chaque chose pour laquelle v32cc a une indication :

```c
volatile int flag;
int table[ 16 ];

static inline int half( int x ) { return x / 2; }

__attribute__(( noinline )) void note( int* counter ) { *counter += 1; }

void main()
{
    int hits = 0;
    int sum = 0;
    flag = 1;
    note( &hits );
    #pragma unroll 4
    for( int i = 0; i < 16; i++ )
        sum += half( table[ i ] ) + flag;
    table[ 0 ] = sum + hits;
}
```

```sh
$ v32cc -O1 facts.c -o obj/facts.asm
$ grep ';@' obj/facts.asm | grep -v ';@src'
;@hints 1 abi=caller-save
;@fn __function_half_s0 inline leaf escapes=none clobbers=R0
;@fn __function_note noinline leaf returns=0 escapes=none clobbers=R0-R1
;@fn __function_main returns=0 escapes=-1 clobbers=R0-R2
  mov [global_flag], R0  ;@v
;@loop unroll=4
  mov R2, [global_flag]  ;@v
```

Lisez-la ligne par ligne : la convention d'appel ; pour chaque fonction, ce qui a été demandé (`inline`, `noinline`) et ce que l'on sait d'elle (elle n'appelle rien, elle ne renvoie rien, quels mots de son cadre ont leur adresse prise, quels registres un appel de cette fonction modifie) ; les deux accès à la variable `volatile` ; et la boucle qui a un `#pragma`. `main` a `escapes=-1` parce que `&hits` est passé à `note`.

À `-O3`, les demandes sont exécutées : `half` est intégrée, la boucle reçoit quatre copies de son corps par tour, `note` reste un appel, et chaque copie du corps charge toujours `flag`.

Sans `-O1`, v32cc n'écrit aucune de ces lignes. Le `compile` officiel n'en écrit aucune non plus, et il n'accepte pas `#pragma`. v32lua écrit son propre jeu, décrit au [chapitre 8](08-your-language.fr.md#ce-que-le-compilateur-dit-à-loptimiseur).

## La convention d'appel

```
;@hints 1 abi=caller-save
```

[`sum.asm`](examples/ch16-hints/sum.asm) additionne `weigh(0)` à `weigh(9)`, où `weigh` calcule un carré par additions répétées. Rien dedans ne dit quelle convention il suit, donc v32opt suppose celle du compilateur d'origine : **une fonction sauvegarde chaque registre qu'elle modifie**. Quand `-O2` déplace deux variables locales de `weigh` dans des registres, il doit les sauvegarder :

```
__function_weigh:               ; le carré de son argument, compté par additions
  push BP
  mov BP, SP
    PUSH R4
    PUSH R5
    mov R4, 0
```

Avec la ligne d'en-tête ajoutée, un appel peut modifier n'importe quel registre, il n'y a donc rien à sauvegarder :

| | tel qu'écrit | `-O2` | `-O3` |
|---|---|---|---|
| `sum.asm` | 783 cycles, 86 mots | 623, 75 | 494, 103 |
| `var/sum-hinted.asm` | 783 cycles, 86 mots | 583, 71 | 454, 99 |

Les 40 cycles sont deux `PUSH` et deux `POP` dans chacun des dix appels.

L'en-tête est une promesse sur **chaque** fonction du fichier, y compris celles écrites à la main. Une fonction qui compte sur un registre pour garder sa valeur à travers un appel, ou qui rend un second résultat dans un registre à un appelant qui l'atteint par `CALL R0`, rompt cette promesse. Ne mettez pas l'en-tête dans un tel fichier.

Un appel par registre (`call R0`, comme pour un pointeur de fonction) cache quelle fonction s'exécute : v32opt doit donc supposer qu'elle peut lire n'importe quel registre. v32cc 20261219-dev ou plus récent marque ses propres appels et prologues avec `;@stackargs`, la promesse que les arguments sont sur la pile :

```
  push BP  ;@stackargs
  call R0  ;@stackargs
```

Avec cette marque, v32opt 20261219-dev ou plus récent peut garder des valeurs dans des registres dans les boucles situées au-dessus d'un tel appel. Ces mêmes versions voient aussi que rien n'est lu après un appel à une fonction `noreturn` (une vérification à l'exécution qui échoue et arrête le programme), et suivent la table de sauts d'un `switch`. N'écrivez la marque à la main que pour une fonction qui ne lit aucun registre fixé par son appelant.

## Quels registres un appel modifie

```
;@fn __function_weigh clobbers=R0-R3
```

L'en-tête aide à l'intérieur de `weigh`. Dans `main`, la boucle garde toujours ses deux variables en mémoire, parce que la boucle contient un appel, et que pour autant que v32opt le sache l'appel modifie tous les registres. Une liste `clobbers=` dit lesquels il peut modifier (y compris par les fonctions qu'il appelle), et v32opt peut garder une variable dans n'importe quel autre à travers l'appel ([chapitre 12](12-registers-instead-of-memory.fr.md#un-appel)).

Telle qu'écrite, `weigh` n'écrit que `R0` et `R1`, donc la liste vraie la plus serrée est `R0-R1`. Elle ne rapporte rien :

```sh
$ v32opt var/sum-tight.asm -O2 -v -o obj/out.asm | grep 'clobber'
clobbers: __function_weigh may now also change R2 R3
clobbers: R2 is live across a call of __function_weigh (input line 24), which may now change it
clobbers: R3 is live across a call of __function_weigh (input line 24), which may now change it
v32opt: a ';@fn clobbers=' list a caller relied on was broken; optimizing again with --clobbers-ignore=__function_weigh
```

v32opt a promu les variables de `main` dans `R2` et `R3`, que la liste laissait libres, puis a promu les propres variables de `weigh` dans ces deux mêmes registres. À la fin, il a comparé ce que chaque fonction écrit maintenant avec ce qu'elle écrivait avant, a vu que `main` comptait sur une liste qui n'était plus vraie, et **s'est relancé sans cette liste**. Le résultat est le même que sans aucune liste.

Une liste qui laisse de la place aux propres promotions de la fonction, `R0-R3`, est toujours vraie du code tel qu'écrit, et le reste :

```
__function_main:
  push BP
  mov BP, SP
  isub SP, 3                    ; [BP-1] total, [BP-2] i, SP[0] l'argument
  mov R0, 0
  mov [BP-1], R0
  mov [BP-2], R0
    MOV R4, 0
    MOV R5, 0
.sum_start:
    mov R0, R4
  ilt R0, 10
  jf R0, .sum_end
    mov [SP], R4
  call __function_weigh
    iadd R5, R0
    iadd R4, 1
  jmp .sum_start
.sum_end:
```

| | `-O2` | `-O3` |
|---|---|---|
| en-tête seul | 583 cycles, 71 mots | 454, 99 |
| `clobbers=R0-R1` (relancé) | 583 cycles, 71 mots | 454, 99 |
| `clobbers=R0-R3` | 536 cycles, 65 mots | 417, 94 |

Donc, pour une routine écrite à la main : listez ce qu'elle écrit, et si vous voulez qu'elle soit aussi optimisée, quelques registres de plus. `-fclobbers-strict` est l'autre issue : les propres promotions de chaque fonction sont alors confinées aux registres que nomme sa liste.

> [!NOTE]
> `promote-loops` ne prend une étiquette pour la tête d'une boucle que si son nom se termine par `_start`, `_for` ou `_while`, avec ou sans numéro après (`.sum_start`, `__for_3_start`). Une boucle appelée `_main_loop` garde ses variables en mémoire quand la fonction fait des appels. Le [chapitre 17](17-writing-assembly-for-the-optimizer.fr.md#la-forme-dune-boucle) traite de ces formes.

## Une liste fausse

`var/sum-lie.asm` a la même liste, `R0-R3`, et une ligne de plus à la fin de `weigh` :

```asm
  mov R5, 0                     ; brouillon : R5 n'est pas dans la liste
```

Tel qu'écrit, le programme est toujours juste (793 cycles, résultat 285), parce que `main` n'utilise pas `R5`. L'optimiseur lit la liste, trouve `R5` libre à travers l'appel, et y garde le total :

```sh
$ sh ../ch14-partner/lab.sh var/sum-lie.asm -O2
sum-lie, -O2: WRONG RESULTS, 546 cycles, 67 words
  expected: 285
  got:      81
$ sh ../ch14-partner/lab.sh var/sum-lie.asm -O2 -fno-clobbers-hints
sum-lie, -O2 -fno-clobbers-hints: results ok, 583 cycles, 71 words
```

81, c'est `weigh(9)`, le résultat du dernier appel : chaque appel remettait le total à zéro avant lui. Rien n'avertit, parce que la vérification de fin d'exécution cherche ce que **v32opt** a ajouté à une fonction, pas une liste qui était fausse dès le départ.

`-fno-clobbers-hints` est la première chose à essayer quand un programme optimisé diffère et que son assembleur contient des indications. Si la différence disparaît, l'une des listes est fausse, et `--clobbers-ignore=F` pour une fonction à la fois permet de trouver laquelle.

## Quels mots du cadre s'échappent

```
;@fn __function_main escapes=-1
```

`main` dans [`escapes.asm`](examples/ch16-hints/escapes.asm) a une graine en `[BP-1]` dont elle passe l'adresse à une fonction, et un compteur et une somme que seule `main` nomme. Comme la fonction forme une adresse dans son cadre, v32opt garde **toutes** ses variables locales en mémoire : il ne peut pas savoir jusqu'où un pointeur sera avancé. `escapes=` liste les mots qu'un pointeur peut réellement atteindre (`-3`, `-5..-3,-1`, `none`, `all`) :

| | `-O2` | `-O3` |
|---|---|---|
| pas de `escapes=` | 292 cycles, 66 mots | 246, 60 |
| `escapes=-1` (vrai, et serré) | 191 cycles, 53 mots | 104, 76 |
| `escapes=-2..-1` (vrai, mais liste aussi le compteur) | 252 cycles, 61 mots | 206, 55 |
| `escapes=none` (faux) | 292 cycles, 66 mots | 246, 60 |

La boucle avec la liste serrée :

```
.sum_start:
    mov R0, R3
  ilt R0, 20
  jf R0, .sum_end
  mov R1, [BP-1]
    iadd R2, R1
    iadd R2, R3
    iadd R3, 1
  jmp .sum_start
```

La graine est toujours chargée à chaque tour, comme il se doit.

La liste fausse n'a fait aucun mal : la fonction contient `lea R0, [BP-1]`, `-1` n'est pas listé, donc v32opt ignore tout l'attribut pour cette fonction. Une copie de `BP` ou de `SP` dans un autre registre est traitée de la même façon. Cette vérification attrape l'erreur habituelle. Ce n'est pas une preuve : la promesse reste la vôtre.

## Les accès volatils

```
        mov R2, [0x1000] ;@v
```

`;@v` après une instruction marque son chargement ou son stockage comme **volatil** : le faire, le faire une seule fois, et ne pas le remplacer par une valeur déjà disponible. [`volatile.asm`](examples/ch16-hints/volatile.asm) stocke 5 et le charge deux fois sans la marque, puis deux fois avec. Après `-O1` :

```
  mov R1, 5
  mov [0x1000], R1
    MOV R2, R1
    MOV R3, R1
    iadd R2, R1
  mov [0x1001], R2
  mov R2, [0x1000] ;@v
  mov R3, [0x1000] ;@v
  iadd R2, R3
  mov [0x1002], R2
  hlt
```

Un accès marqué est aussi un mur au-delà duquel aucune passe à fenêtre ne regarde, un emplacement de pile marqué n'est jamais déplacé dans un registre, et une passe qui copie du code (déroulage, intégration en ligne) copie l'accès avec lui. Mettez-le sur les chargements et stockages d'une mémoire qui peut changer d'elle-même ou que quelque chose d'autre surveille, et sur rien d'autre : sur une instruction sans opérande mémoire, v32opt le signale comme mal placé.

## Demandes : l'intégration en ligne

[`requests.asm`](examples/ch16-hints/requests.asm) appelle `mix` seize fois dans une boucle, puis additionne les nombres de 0 à 39 dans une autre. `mix` a dix instructions de corps, et la limite de l'intégration en ligne est de huit ([chapitre 13](13-inlining-and-loops.fr.md#lintégration-en-ligne--inline)) :

| À `-O3` | cycles | mots |
|---|---|---|
| tel qu'écrit | 559 | 124 |
| `;@fn __function_mix inline` (jusqu'à deux fois la limite) | 363 | 135 |
| pas d'indication, `-finline-max=16` (une limite pour chaque fonction) | 363 | 135 |
| `;@fn __function_mix noinline` avec `-finline-max=16` | 559 | 124 |
| pas d'indication, `-finline-max=0` | 559 | 124 |
| `;@fn __function_mix alwaysinline` avec `-finline-max=0` | 363 | 135 |

`inline` et `hot` doublent la limite pour une fonction, `alwaysinline` l'ignore (jusqu'à 32 instructions), `cold` tient la fonction à l'écart sauf si `alwaysinline` est là aussi, et `noinline` l'emporte sur tous. Aucun ne fait intégrer un corps qui contient un saut, un appel ou une variable locale à lui.

## Demandes : les boucles

```
;@loop unroll=full
.forty_start:
```

Une ligne `;@loop` se place avant l'étiquette de début de la boucle. La seconde boucle de `requests.asm` tourne quarante fois, plus que ce que `-O3` déroule entièrement de lui-même, donc par défaut elle reçoit quatre copies par tour :

| À `-O3`, la seconde boucle | cycles | mots |
|---|---|---|
| pas d'indication (quatre copies par tour) | 559 | 124 |
| `;@loop unroll=8` | 544 | 136 |
| `;@loop unroll=full` | 443 | 89 |
| `;@loop nounroll` | 646 | 102 |

`unroll=full` gagne deux fois ici. Avec les quarante tours écrits en entier, les autres passes peuvent suivre l'arithmétique jusqu'au bout, et toute la boucle devient deux instructions :

```
;@loop unroll=full
    MOV R2, 40
    MOV R3, 780
.forty_end:
```

C'est une propriété de cette boucle, qui ne fait qu'additionner son propre compteur. Une boucle qui stocke quarante mots garde quarante stockages, et grossit en proportion.

`hot` autorise deux fois plus de croissance et huit copies, `cold` tient les deux passes de déroulage et `loop-invert` à l'écart. Un profil mesuré ([chapitre 18](18-tuning-profiles-and-benchmarks.fr.md#un-profil)) l'emporte sur `hot` et `cold`.

## Le code rarement exécuté

```
  ;@cold {
  call __function_note          ; une fois tous les 100 tours
  ;@cold }
```

La boucle de [`cold.asm`](examples/ch16-hints/cold.asm) tourne 100 fois et appelle une fonction dans l'un de ces tours. Cet unique appel suffit à garder les variables de la boucle en mémoire. Marquer l'appel comme **froid** (*cold*) permet à v32opt de les garder quand même dans des registres, et de n'en payer le prix que là où se trouve l'appel : il les stocke avant l'appel et les recharge après.

```
  jf R0, .sum_add
  ;@cold {
    MOV [BP-1], R2
    MOV [BP-2], R3
  call __function_note          ; une fois tous les 100 tours
    MOV R3, [BP-2]
    MOV R2, [BP-1]
  ;@cold }
.sum_add:
    iadd R3, R2
    iadd R2, 1
  jmp .sum_start
```

Une liste `clobbers=` vraie sur la fonction appelée fait aussi bien sans les stockages et chargements, quand elle laisse assez de registres libres :

| | tel qu'écrit | `-O2` | `-O3` |
|---|---|---|---|
| pas d'indication | 1424 cycles | 1424 | 1224 |
| `;@cold { ... }` | 1424 cycles | 928 | 828 |
| `;@fn __function_note noinline clobbers=R1` | 1424 cycles | 927 | 827 |

(`note` est marquée `noinline` dans les trois, pour que `-O3` ne supprime pas simplement l'appel.) `;@cold` est une demande, pas un fait : elle peut se tromper sur la fréquence d'exécution du code, et le programme reste juste. En plus des accolades, une simple ligne `;@cold` avant une étiquette marque le bloc depuis cette étiquette jusqu'à son premier `JMP`, `RET` ou `HLT`. Une étiquette ou un saut termine une région entre accolades.

## Écrire des indications à la main

Pour un fichier que vous avez écrit vous-même, dans cet ordre :

1. **L'en-tête**, si chaque fonction du fichier suit la convention de sauvegarde par l'appelant. Si l'une ne la suit pas, arrêtez-vous là.
2. **`;@v`** sur chaque accès qui doit avoir lieu tel qu'écrit. Celle-ci n'a rien à voir avec la vitesse.
3. Mesurez. Ensuite, pour les fonctions qui comptent, **`escapes=`** là où une fonction prend l'adresse de certaines variables locales et pas d'autres.
4. **`clobbers=`** sur les routines qu'appellent les boucles chaudes. Lisez d'abord la routine entière et tout ce qu'elle appelle. Listez ce qui est écrit, plus quelques registres si la routine a une boucle à elle.
5. **Les demandes** en dernier, une à la fois, en gardant celles que le nombre de cycles récompense.

Testez le programme sur ses résultats, pas sur sa vitesse, après chaque étape, et à plus d'un niveau. Chaque indication que vous écrivez est un commentaire que le prochain changement du code peut rendre faux sans bruit ; c'est `clobbers=` qui se périme le plus vite. Les listes de v32cc sont plus sûres que les vôtres parce qu'elles sont recalculées à chaque compilation.

Quand un programme optimisé se comporte mal et que l'entrée contient des indications :

| Essayez | Si la différence disparaît |
|---|---|
| `-fno-clobbers-hints` | une liste `clobbers=` est fausse |
| `--abi=stock` | le code ne suit pas la convention de sauvegarde par l'appelant |
| supprimer les autres lignes `;@`, la moitié à la fois | celle que vous avez supprimée en dernier |
| rien de tout cela | suivez le [chapitre 7](07-when-something-breaks.fr.md) |

## Résumé

- Une indication est un commentaire. Les faits (`abi=`, `clobbers=`, `escapes=`, `;@v`) doivent être vrais ; les demandes (`inline`, `;@loop`, `;@cold`) ne font qu'orienter.
- L'en-tête de sauvegarde par l'appelant supprime les sauvegardes que la promotion ajouterait sinon : 623 → 583 cycles sur `sum.asm`.
- `clobbers=` permet aux variables de vivre dans des registres à travers un appel : 536. v32opt se relance sans une liste que son propre travail a rendue fausse, et ne peut pas détecter une liste fausse dès le départ.
- `escapes=` libère les variables locales qu'aucun pointeur n'atteint : 292 → 191 cycles.
- `;@v` garde un accès. `;@cold` reporte le coût d'un appel rare sur le chemin rare.
- `inline`, `noinline`, `alwaysinline` et `;@loop` passent outre les limites de taille de `-O3`, pas ses vérifications de sûreté.

---

Précédent : [Travaux pratiques](15-labs.fr.md) · Haut : [Index](README.fr.md) · Suivant : [Écrire de l'assembleur pour l'optimiseur](17-writing-assembly-for-the-optimizer.fr.md)
