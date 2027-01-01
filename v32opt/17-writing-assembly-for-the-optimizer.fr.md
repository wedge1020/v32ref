[English](17-writing-assembly-for-the-optimizer.md) | [Español](17-writing-assembly-for-the-optimizer.es.md) | **Français**

# 17. Écrire de l'assembleur pour l'optimiseur

> **Parcours :** lecteurs expérimentés. Lisez d'abord les [chapitres 12](12-registers-instead-of-memory.fr.md), [13](13-inlining-and-loops.fr.md) et [16](16-what-compilers-tell-the-optimizer.fr.md). Il vous faut v32opt, v32as, `packrom` et v32sim ; v32cc et v32asld pour la dernière section.

v32opt a été fait pour lire ce qu'écrivent les compilateurs. Il optimise aussi l'assembleur écrit à la main, mais seulement dans la mesure où il le reconnaît, et il peut aussi modifier du code que vous avez écrit exprès de cette façon. Ce chapitre montre les deux côtés : les formes que cherchent les passes, ce qui les fait abandonner, comment garder un morceau de code tel quel, et comment lier de l'assembleur avec du code compilé.

## Sommaire

- [Les programmes](#les-programmes)
- [La forme d'une fonction](#la-forme-dune-fonction)
- [La forme d'une boucle](#la-forme-dune-boucle)
- [Des pointeurs dans le cadre](#des-pointeurs-dans-le-cadre)
- [Les registres à la main](#les-registres-à-la-main)
- [Mettre du code hors de sa portée](#mettre-du-code-hors-de-sa-portée)
- [Macros et fichiers d'inclusion](#macros-et-fichiers-dinclusion)
- [Mélanger avec du code compilé](#mélanger-avec-du-code-compilé)
- [Résumé](#résumé)

## Les programmes

Les programmes sont dans [`examples/ch17-shapes/`](examples/ch17-shapes/), des programmes de travaux pratiques pour [`lab.sh`](examples/ch14-partner/lab.sh) comme au [chapitre 16](16-what-compilers-tell-the-optimizer.fr.md#les-programmes). [`variants.sh`](examples/ch17-shapes/variants.sh) écrit les versions modifiées dans `var/`, et [`check.sh`](examples/ch17-shapes/check.sh) compare chaque chiffre de ce chapitre avec [`expected.txt`](examples/ch17-shapes/expected.txt). Tous les décomptes portent sur un programme entier : la boucle qui remplit 64 mots, la fonction qui les additionne, et le code autour des deux.

## La forme d'une fonction

[`shapes.asm`](examples/ch17-shapes/shapes.asm) additionne les 64 mots comme le ferait un compilateur : une fonction dont le nom commence par `__function_`, un cadre, les deux variables locales dedans, et une boucle qui teste en haut.

```asm
__function_total:
  push BP
  mov BP, SP
  isub SP, 2                    ; [BP-1] i, [BP-2] sum
  mov R0, 0
  mov [BP-1], R0
  mov [BP-2], R0
.sum_start:
  mov R0, [BP-1]
  ilt R0, 64
  jf R0, .sum_end
  mov R0, [BP-2]
  mov R1, 0x2000
  mov R2, [BP-1]
  iadd R1, R2
  mov R1, [R1]
  iadd R0, R1
  mov [BP-2], R0
  mov R0, [BP-1]
  iadd R0, 1
  mov [BP-1], R0
  jmp .sum_start
.sum_end:
  mov R0, [BP-2]
  mov SP, BP
  pop BP
  ret
```

| | cycles | mots |
|---|---|---|
| tel qu'écrit | 1302 | 66 |
| `-O1` | 1302 | 65 |
| `-O2` | 984 | 54 |
| `-O3` | 651 | 80 |

À `-O3`, `-t` compte 32 changements, dont neuf de `promote-regs` (les deux variables locales vivent maintenant dans des registres), `loop-invert`, `loop-index` et `loop-unroll-partial`.

Renommez la fonction en `_total` (`var/nofn.asm`) et presque tout cela disparaît :

| | `-O2` | `-O3` |
|---|---|---|
| `__function_total` | 984 cycles | 651 cycles |
| `_total` | 1302 cycles | 1174 cycles |

Les passes qui travaillent sur une fonction entière (promotion, suppression du pointeur de cadre, intégration en ligne, `dce`) considèrent qu'une fonction est ce qui commence à une étiquette `__function_`. Le code sous toute autre étiquette reçoit toujours les passes à lucarne, et certaines passes de boucles : ici `loop-invert`.

Donc, pour qu'une routine soit optimisée comme une fonction :

- nommez-la `__function_quelquechose`, et donnez un tel nom à chaque routine indépendante ;
- terminez-la par `ret`, et placez ses données sous des étiquettes qu'aucune instruction ne suit avant la fonction suivante ;
- si elle a des variables locales, utilisez le cadre qu'utilisent les compilateurs (`push BP`, `mov BP, SP`, `isub SP, n`, et `mov SP, BP`, `pop BP` à la fin) ;
- si aucun registre n'est gardé à travers un appel dans tout le fichier, dites-le avec `;@hints 1 abi=caller-save` ([chapitre 16](16-what-compilers-tell-the-optimizer.fr.md#la-convention-dappel)). Sans cela, v32opt suppose l'inverse et sauvegarde les registres qu'il prend.

## La forme d'une boucle

Les passes de boucles reconnaissent la boucle qu'écrit un compilateur pour `for( i = 0; i < n; i++ )` :

```asm
.sum_start:
  mov Rc, Ri                    ; ou un chargement du mot de cadre du compteur
  ilt Rc, 64                    ; contre une constante ou un registre
  jf Rc, .sum_end
  ...                           ; le corps
  iadd Ri, 1                    ; le pas, en dernier
  jmp .sum_start
.sum_end:
```

**Les noms comptent pour une passe.** `promote-loops`, qui garde les variables d'une boucle dans des registres à l'intérieur d'une fonction qui fait des appels, ne prend une étiquette pour la tête d'une boucle que si son nom se termine par `_start`, `_for` ou `_while`, avec ou sans numéro après (`.sum_start`, `__for_3_start`). `var/names.asm` appelle la boucle `_sum_loop` et mesure la même chose que `shapes.asm`, parce que cette fonction ne fait aucun appel et que `promote-regs` fait le travail. Ajoutez un appel à la boucle et c'est le nom qui décide :

| `shapes.asm` avec un appel dans la boucle | `-O2` | `-O3` |
|---|---|---|
| `var/call.asm` : la fonction appelée n'a pas de liste `clobbers=` | 1430 cycles | 1302 cycles |
| `var/clob.asm` : avec `abi=caller-save` et `clobbers=none`, boucle `.sum_start` | 1113 | 1049 |
| `var/clob-plain.asm` : la même, boucle `_sum_loop`, sortie `_sum_done` | 1430 | 1302 |
| `var/clob-mixed.asm` : boucle `_sum_loop`, sortie `.sum_end` | 1430 | 1430 |

La dernière ligne mélange les deux genres d'étiquettes. Une étiquette `.local` appartient à la dernière étiquette ordinaire qui la précède, donc une étiquette que v32opt ajouterait après `_sum_loop` mettrait `.sum_end` hors de portée. Les passes de boucles qui ajoutent ou suppriment des étiquettes ne touchent pas à une telle boucle. Utilisez des étiquettes `.local` pour toute la boucle, ou des étiquettes ordinaires pour toute la boucle.

> [!NOTE]
> Avant `20261205-dev`, `-O3` ajoutait bel et bien son étiquette à cet endroit, et la sortie ne s'assemblait pas (`undefined label`).

**Le pas vient en dernier.** Dans [`regs.asm`](examples/ch17-shapes/regs.asm), qui garde tout dans des registres, la boucle se termine par `iadd R1, 1`, `iadd R3, 1`, `jmp`, où `R3` est le compteur. `-O3` la déroule : 912 cycles deviennent 707. Avec les deux `iadd` dans l'autre ordre (`var/regs-step.asm`), la boucle est toujours inversée mais n'est plus déroulée : 848. Une borne dans un registre au lieu d'une constante (`var/regs-bound.asm`, `ilt R2, R4`) se déroule aussi : 725.

## Des pointeurs dans le cadre

Un mot dont l'adresse est prise peut être atteint par n'importe quel chargement ou stockage via un pointeur, il reste donc en mémoire, et sans indication v32opt suppose que c'est le cas de **chaque** mot d'une fonction qui contient un `lea`. `var/lea.asm` relit la somme finale par une adresse :

```asm
.sum_end:
  lea R0, [BP-2]
  mov R0, [R0]
```

`var/lea-listed.asm` dit de quel mot il s'agit : `;@fn __function_total escapes=-2`.

| | `-O2` | `-O3` |
|---|---|---|
| `var/lea.asm` | 1303 cycles | 1175 cycles |
| `var/lea-listed.asm` | 1113 | 732 |

Avec le mot listé, les autres variables locales repassent dans des registres à `-O2`, et `-O3` déroule la boucle, ce qu'il ne peut faire que si la somme et le compteur sont dans des registres.

## Les registres à la main

Vous pouvez aussi faire la promotion vous-même. [`hand.asm`](examples/ch17-shapes/hand.asm) garde tout dans des registres, fait avancer un pointeur, compte à rebours et teste en bas :

```asm
_total:
  mov R0, 0                     ; somme
  mov R1, 0x2000                ; pointeur
  mov R2, 64                    ; mots restants
_add:
  mov R3, [R1]
  iadd R0, R3
  iadd R1, 1
  isub R2, 1
  jt R2, _add
  ret
```

| programme | tel qu'écrit | `-O3` |
|---|---|---|
| `shapes.asm` : la forme du compilateur, variables locales en mémoire | 1302 cycles, 66 mots | 651, 80 |
| `hand.asm` : registres, à la main | 713, 34 | 713, 34 |
| `regs.asm` : registres, dans la forme de boucle du compilateur | 912, 46 | 707, 83 |
| `hand-unrolled.asm` : `hand.asm`, quatre mots par tour | 569, 43 | 569, 43 |

`hand.asm` exécute cinq instructions par mot, et `-O3` n'y trouve rien à changer. Les boucles déroulées que v32opt produit à partir de `shapes.asm` exécutent 15 instructions pour quatre mots, elles finissent donc devant cette boucle, à partir d'un source bien plus long qui garde ses variables en mémoire. Le même déroulage fait à la main en demande 11, et passe devant les deux, en environ moitié moins de mots que les sorties de `-O3`.

Rien de tout cela ne dit quoi écrire. Cela dit à quoi s'attendre :

- du code serré écrit à la main peut gagner peu ou rien avec v32opt, comme `hand.asm` ;
- du code simple dans la forme du compilateur gagne beaucoup, mais n'atteint pas forcément ce que vous écririez avec soin ;
- mesurez ([chapitre 14](14-the-optimizer-as-a-lab-partner.fr.md#le-banc-dessai)) au lieu de deviner.

## Mettre du code hors de sa portée

Parfois, ce sont les instructions elles-mêmes qui comptent : un délai d'une durée connue, une séquence que vous avez comptée à la main, une table d'instructions que quelque chose d'autre modifie ou parcourt pas à pas.

**Une simple étiquette ne suffit pas.** Les passes à lucarne s'appliquent à tout le code. [`exact.asm`](examples/ch17-shapes/exact.asm) ne contient aucune fonction :

```asm
_start:
  mov R1, 5
  mov R1, R1
  imul R1, 8
  iadd R1, 0
  mov [0x1000], R1
  hlt
```

et `-O2` écrit

```asm
_start:
    MOV R1, 40
  mov [0x1000], R1
  hlt
```

6 cycles deviennent 3, avec le même résultat. Si ces six étaient censés prendre six cycles, c'est faux.

Ce que vous pouvez faire, du plus étroit au plus sûr :

| Pour garder | Utilisez |
|---|---|
| un chargement ou un stockage, exactement aussi souvent qu'écrit | `;@v` dessus ([chapitre 16](16-what-compilers-tell-the-optimizer.fr.md#les-accès-volatils)) |
| un genre de changement à l'écart, dans toute la compilation | `-fno-NAME` ([chapitre 7](07-when-something-breaks.fr.md)) |
| les instructions d'une routine, quel que soit le niveau | mettez-la dans un fichier à part, assemblez-le en fichier objet, et ne donnez jamais ce fichier à v32opt (voir plus bas) |
| quelques lignes, dans un fichier que v32opt reçoit non développé | écrivez-les comme une `%macro` et appelez-la : v32opt laisse tels qu'écrits chaque appel et le corps d'une macro définie dans le fichier ([plus bas](#macros-et-fichiers-dinclusion) ; pas quand la compilation développe d'abord les macros, comme le font les scripts générés) |

Il n'existe pas d'indication qui dise « laissez ces lignes tranquilles ».

**Les fonctions que rien ne nomme sont supprimées.** À partir de `-O2`, `dce` supprime une routine `__function_` quand aucune instruction, aucune table `pointer` et aucune ligne `global` ne la nomme, elle ou une étiquette qu'elle contient. [`keep.asm`](examples/ch17-shapes/keep.asm) a trois routines qu'aucun `call` ne nomme :

| routine | comment elle est nommée | à `-O2` |
|---|---|---|
| `__function_by_register` | `mov R1, __function_by_register`, puis `call R1` | gardée |
| `__function_exported` | `global __function_exported` | gardée |
| `__function_unused` | pas du tout | supprimée |

Une adresse que votre programme calcule, par exemple l'étiquette d'une routine plus un décalage dans une table de routines, ne nomme que l'étiquette dans l'expression. Nommez chaque entrée dont vous avez besoin dans une table `pointer`, ou désactivez la passe avec `-fno-dce`.

> [!NOTE]
> Avant `20261205-dev`, une ligne `global` écrite à côté de sa routine, après une autre routine inutilisée, était manquée, et la routine exportée était supprimée. Les lignes en haut du fichier, là où les compilateurs les placent, ont toujours été lues.

## Macros et fichiers d'inclusion

v32opt n'a pas de préprocesseur. Il lit le seul fichier qu'on lui donne et n'ouvre pas ses fichiers `%include` : une ligne qui appelle une macro définie dans l'un d'eux est donc une ligne dont il ne voit pas l'intérieur. [`score.asm`](examples/ch17-shapes/score.asm) affiche trois nombres avec `SHOW`, une macro de [`score.inc`](examples/ch17-shapes/score.inc) qui passe son deuxième argument à une routine dans `R0` :

```asm
_start:
    mov   R1, [0x1000]
    SHOW  0, R1
    mov   R1, [0x1001]
    SHOW  10, R1
    mov   R1, [0x1002]
    SHOW  20, R1
    hlt
```

Depuis v32opt `20261218-dev`, un appel de macro est du **code inconnu**. Comme un `call` vers une routine que v32opt ne voit pas, il peut lire et modifier n'importe quel registre et n'importe quel mot de mémoire, et aucune passe ne réécrit la ligne. `-O2` laisse `_start` tel qu'écrit, et `-v` dit pourquoi :

```text
3 macro call line(s) treated as unknown code (first: "SHOW  0, R1"); expanding them first (v32as -E -P) lets v32opt optimize around them.
```

Le corps d'un bloc `%rep` est aussi du code inconnu, et le corps d'une `%macro` définie dans le fichier que reçoit v32opt est laissé exactement tel qu'écrit.

> [!WARNING]
> Les versions antérieures à `20261218-dev` prenaient un appel de macro pour une ligne de données, qui n'utilise aucun registre. À `-O2`, v32opt `20270101-release` supprime `mov R1, [0x1000]` et `mov R1, [0x1001]` de `_start`, car rien de ce qu'il voit ne lit `R1` avant le chargement suivant, et le programme affiche des nombres faux. Avec ces versions, donnez à v32opt uniquement le fichier développé.

Le code inconnu est sûr, mais v32opt n'en apprend rien. Pour qu'il voie chaque instruction, développez d'abord le fichier, comme le font les scripts de compilation générés ([chapitre 4](04-the-optimized-twin.fr.md#de-quoi-est-fait-le-jumeau)) :

```sh
v32as -E -P --keep-locals -c score.asm -o obj/scorePre.asm
v32opt obj/scorePre.asm -O2 -o obj/scoreOpt.asm
```

## Mélanger avec du code compilé

L'exemple [`mixed/`](../v32as/examples/ch16-advanced/mixed/) de la [série v32as](../v32as/16-advanced-features.fr.md) est une cartouche faite d'un fichier C et d'un fichier assembleur, chacun assemblé en fichier objet et liés avec `v32asld`. `main` et `wave` sont en C ; `bar_height` et `clamp` sont en assembleur, et `bar_height` appelle `wave`. Les deux côtés se rejoignent dans une convention :

- l'argument `i` est en `[BP+2+i]` après le prologue habituel, et le résultat revient dans `R0` ;
- aucun registre ne survit à un appel : c'est l'appelant qui sauvegarde ce dont il a encore besoin ;
- les fonctions sont nommées `__function_NAME`, et les lignes `global` et `extern` disent lesquelles passent d'un côté à l'autre.

L'optimisation ne change rien à cela, mais elle rend plus coûteux le fait de l'enfreindre. De l'assembleur qui compte, par hasard, sur un registre survivant à un appel d'une fonction C peut fonctionner avec la version brute et échouer avec la version optimisée, qui utilise plus de registres.

[`mixed.sh`](examples/ch17-shapes/mixed.sh) construit la cartouche de trois façons et mesure une trame :

```sh
$ sh mixed.sh
as compiled: 1075 cycles a frame, same picture
C object optimized: 842 cycles a frame, same picture
both objects optimized: 772 cycles a frame, same picture
```

Au fond, c'est la compilation normale avec v32opt devant `v32as` :

```sh
v32cc --no-build-scripts --asm-objects --rom-xml obj/mixed.xml -o obj/mixed.asm mixed.c
v32opt obj/mixed.asm -O3 -o obj/mixedO.asm
v32as -C obj/mixedO.asm -o obj/mixedO.v32ob
v32as -C bars.asm -o obj/bars.v32ob            # pas donné à v32opt
v32asld -o obj/mixed.vbin obj/mixedO.v32ob obj/bars.v32ob
packrom obj/mixed.xml -o bin/mixed.v32
```

Trois choses à garder en tête :

- **v32opt voit un fichier à la fois.** En optimisant le fichier objet C, il ne sait rien de `bar_height` et suppose que l'appel peut tout modifier. C'est sûr.
- **C'est `global` qui garde `wave`.** Rien dans le fichier C ne l'appelle. v32cc écrit une ligne `global __function_wave`, et `dce` garde la fonction grâce à elle. Retirez la ligne et `-O3` supprime `wave`, et `v32asld` signale `undefined reference to '__function_wave'`. Les fichiers écrits à la main qui sont optimisés ont besoin de leurs lignes `global` de la même façon.
- **Le fichier assembleur, c'est vous qui choisissez.** Donné à v32opt, `bars.asm` voit `clamp` copiée dans `bar_height`, ce qui économise 70 cycles par trame ici. `clamp` elle-même reste, parce qu'elle est `global`. Laissé de côté, ses instructions sont exactement celles que vous avez écrites.

## Résumé

- Nommez les routines `__function_*` pour qu'elles soient traitées comme des fonctions ; utilisez le cadre des compilateurs si elles ont des variables locales.
- Écrivez les boucles avec le test en haut, le pas en dernier, et des étiquettes `.local` se terminant par `_start` et `_end`. Ne mélangez pas étiquettes `.local` et ordinaires dans une même boucle.
- Un seul `lea` garde toutes les variables locales en mémoire, sauf si `escapes=` liste les mots.
- Une boucle serrée écrite à la main peut passer sans changement. Le code en forme de compilateur gagne davantage.
- Les passes à lucarne s'appliquent à tout le code. Le moyen sûr de garder des instructions telles qu'écrites est un fichier objet que v32opt ne voit jamais.
- v32opt ne développe pas les macros. Un appel de macro est du code inconnu qui peut utiliser n'importe quel registre ; développez d'abord le fichier (`v32as -E -P`) pour que v32opt en voie l'intérieur.
- Dans une cartouche mixte, suivez strictement la convention d'appel, et gardez les lignes `global`.

---

Précédent : [Ce que les compilateurs disent à l'optimiseur](16-what-compilers-tell-the-optimizer.fr.md) · Haut : [Index](README.fr.md) · Suivant : [Réglages, profils et bancs d'essai](18-tuning-profiles-and-benchmarks.fr.md)
