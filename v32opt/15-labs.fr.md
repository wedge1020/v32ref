[English](15-labs.md) | [Español](15-labs.es.md) | **Français**

# 15. Travaux pratiques

> **Parcours :** étudiants (et enseignants). Lisez d'abord le [chapitre 14](14-the-optimizer-as-a-lab-partner.fr.md) : les travaux pratiques utilisent ses deux scripts, `lab.sh` et `steps.sh`. Il vous faut v32opt, v32as, `packrom` et v32sim.

Sept exercices, de la lecture d'un listing à l'écriture d'un code que l'optimiseur ne peut pas améliorer. Chacun est un fichier de [`examples/ch15-labs/`](examples/ch15-labs/). Travaillez sur une copie si vous voulez garder l'original. Les corrigés détaillés sont dans [`examples/ch15-labs/ANSWERS.md`](examples/ch15-labs/ANSWERS.fr.md) ; essayez le TP avant de l'ouvrir, car l'essentiel de ce qu'apprend un TP se trouve dans les mauvaises hypothèses.

## Sommaire

- [Comment un TP est noté](#comment-un-tp-est-noté)
- [TP 1 — Quelles instructions disparaissent ?](#tp-1--quelles-instructions-disparaissent-)
- [TP 2 — Dans quel ordre ?](#tp-2--dans-quel-ordre-)
- [TP 3 — Pourquoi est-elle restée ?](#tp-3--pourquoi-est-elle-restée-)
- [TP 4 — Comptez avant de lancer](#tp-4--comptez-avant-de-lancer)
- [TP 5 — Un raccourci qui est faux](#tp-5--un-raccourci-qui-est-faux)
- [TP 6 — Battre `-O3`](#tp-6--battre--o3)
- [TP 7 — La boucle que l'optimiseur ne peut pas améliorer](#tp-7--la-boucle-que-loptimiseur-ne-peut-pas-améliorer)
- [Résumé](#résumé)

## Comment un TP est noté

Un fichier de TP dit ce qui est demandé dans des lignes de commentaire, et [`lab.sh`](examples/ch14-partner/lab.sh) les vérifie :

| Ligne dans le fichier | Satisfaite quand |
|---|---|
| `; expect: 45 7 -1` | les mots à `0x1000`, `0x1001`, ... contiennent ces valeurs quand le programme s'arrête |
| `; goal: cycles 80` | la cartouche exécute au plus 80 instructions |
| `; goal: words 30` | le programme fait au plus 30 mots |
| `; goal: unchanged` | `v32opt -O3` ne trouve rien à changer dans le fichier |

Les résultats sont toujours vérifiés. Les objectifs sont vérifiés sur la version que vous demandez : avec des options après le nom du fichier, sur la sortie de v32opt. Le code de sortie vaut 0 quand tout est satisfait, 1 quand quelque chose ne l'est pas, et 2 quand le fichier ne se construit pas.

```sh
$ cd examples/ch15-labs
$ sh ../ch14-partner/lab.sh lab1-which.asm
lab1-which, as written: results ok, 21 cycles, 36 words
  goal: at most 18 words: not met (36)
```

Voilà un TP pas encore terminé. Modifiez le fichier jusqu'à ce que les objectifs soient satisfaits **et** que les résultats soient toujours justes.

| Niveau | TP | Vous vous exercez à |
|---|---|---|
| ★ | 1, 2 | lire ce que font les passes à lucarne |
| ★★ | 3, 4, 5 | comprendre pourquoi un changement est permis ou non ; compter les cycles |
| ★★★ | 6, 7 | écrire du code meilleur que celui de l'optimiseur |

> [!IMPORTANT]
> Les objectifs et les chiffres de ces TP sont ceux de v32opt `20261207-release`. Un v32opt plus récent peut trouver davantage. `sh check.sh` dans le dossier lance chaque TP et chaque corrigé, et dit ce qui a changé.

## TP 1 — Quelles instructions disparaissent ?

★ · [`lab1-which.asm`](examples/ch15-labs/lab1-which.asm)

```asm
__function_main:
  mov R1, 5
  mov R2, R1
  mov R1, R2
  iadd R1, 0
  mov R3, 10
  iadd R3, 3
  iadd R3, 5
  mov [0x1000], R3
  mov [0x1001], R1
  mov R4, [0x1001]
  mov [0x1002], R4
  push R4
  pop R4
  imul R4, 1
  jmp _next
_next:
  mov R5, 40
  mov [0x1003], R5
  mov [0x1003], R5
  ret
```

**Travail.** Faites à la main ce que ferait `-O1`. Modifiez le fichier : supprimez chaque instruction qui, selon vous, disparaît, et réécrivez chacune de celles qui, selon vous, changent. N'ajoutez rien d'autre.

**Objectif.** 18 mots, avec les quatre mêmes résultats (`18 5 5 40`).

```sh
sh ../ch14-partner/lab.sh lab1-which.asm
```

**Ensuite.** Comparez avec l'optimiseur : `v32opt lab1-which.asm -O1 -d -o out.asm`, sur une copie non modifiée. Nommez la passe derrière chaque ligne que vous avez supprimée, et cherchez une ligne que vous avez supprimée et qu'il a gardée, ou l'inverse.

## TP 2 — Dans quel ordre ?

★ · [`lab2-order.asm`](examples/ch15-labs/lab2-order.asm)

```asm
__function_main:
  mov R1, 7
  iadd R1, 0                    ; A
  imul R1, 2                    ; B
  mov [0x1000], R1
  mov R2, [0x1000]              ; C
  mov [0x1001], R2
  mov R3, 1
  iadd R3, 2                    ; D
  iadd R3, 3                    ; E
  mov [0x1002], R3
  jmp _done                     ; F
_done:
  ret
```

**Travail.** `-O1` fait huit changements à cette fonction. Avant de lancer quoi que ce soit, notez-les **dans l'ordre où v32opt les fait**, chacun avec le nom de sa passe. Il vous faut le [tableau du tour](10-the-peephole-passes.fr.md#comment-sexécute--o1), et une chose à surveiller : certains changements ne deviennent possibles qu'après d'autres.

**Vérification.**

```sh
sh ../ch14-partner/steps.sh -q lab2-order.asm -O1     # les passes, dans l'ordre
sh ../ch14-partner/steps.sh lab2-order.asm -O1        # chaque changement sous forme de diff
```

**Comptez** un point pour chaque passe à la bonne place.

## TP 3 — Pourquoi est-elle restée ?

★★ · [`lab3-walls.asm`](examples/ch15-labs/lab3-walls.asm)

Quatre fonctions, `_a` à `_d`, relisent chacune un mot qu'elles viennent d'écrire. `-O1` laisse les quatre chargements où ils sont, et ne change donc rien du tout :

```asm
_a:                             ; décompte 0x1000 de 3 à 0
  mov R1, 3
  mov [0x1000], R1
_a_loop:
  mov R2, [0x1000]              ; <- ce chargement
  isub R2, 1
  mov [0x1000], R2
  jt R2, _a_loop
  ret
```

**Travail.** Pour chaque fonction, notez **pourquoi** le chargement reste. Pour trois d'entre elles, modifiez ensuite la fonction pour que le chargement ne soit plus nécessaire, sans changer ce que le programme stocke. L'une des quatre doit garder son chargement : dites laquelle, et ce qui irait mal sans lui.

**Objectif.** Au plus 68 mots après `-O1`, avec les neuf mêmes résultats.

```sh
sh ../ch14-partner/lab.sh lab3-walls.asm -O1
```

**Indice.** Dans deux des fonctions, il suffit de déplacer le chargement de quelques lignes. Que doit voir `-O1` entre un stockage et un chargement du même mot ?

## TP 4 — Comptez avant de lancer

★★ · [`lab4-count.asm`](examples/ch15-labs/lab4-count.asm)

`squares` additionne `i * i` pour `i` de 0 à 49. Elle est écrite comme l'écrit un compilateur, avec les deux variables dans le cadre et le test en haut de la boucle :

```asm
__squares_start:
  mov R0, [BP-2]                ; i
  ilt R0, 50
  jf R0, __squares_end
  mov R0, [BP-2]
  mov R1, [BP-2]
  imul R0, R1
  mov R1, [BP-1]                ; sum
  iadd R1, R0
  mov [BP-1], R1
  mov R0, [BP-2]
  iadd R0, 1
  mov [BP-2], R0
  jmp __squares_start
__squares_end:
```

(Les commentaires sont ajoutés ici.)

**Travail.** Remplissez ce tableau en comptant, avant de lancer quoi que ce soit. Pour les versions optimisées, vous pouvez lire la sortie (`v32opt lab4-count.asm -O2 -d -o out.asm`), mais pas la lancer.

| Version | Instructions par tour | Cycles, programme entier |
|---|---|---|
| telle qu'écrite | | |
| `-O1` | | |
| `-O2` | | |
| `-O3` (attention : il y a deux boucles) | | |

**Vérification.**

```sh
sh ../ch14-partner/lab.sh -p lab4-count.asm -O2
```

**Comptez** un point par case. Une erreur d'un ou deux cycles vient généralement d'une ligne hors de la boucle ; une erreur d'environ 50, d'une ligne dedans.

## TP 5 — Un raccourci qui est faux

★★ · [`lab5-shortcut.asm`](examples/ch15-labs/lab5-shortcut.asm)

Quelqu'un a lu qu'un décalage est plus rapide qu'une division :

```asm
_split:
  mov R2, R0
  shl R2, -3                    ; « R0 / 8 »
  mov [R1], R2
  mov R2, R0
  and R2, 7                     ; « R0 % 8 »
  mov [R1+1], R2
  ret
```

`main` appelle `_split` avec 100, 7, −100 et −7. Les résultats attendus sont le quotient et le reste tels que les donnent `/` et `%` en C.

**Travail.** Lancez le TP. Dites quelles entrées échouent et pourquoi, en vous appuyant sur ce que fait [`SHL`](../asmref.fr.md#shl) avec un nombre de décalages négatif. Réparez `_split`.

**Objectif.** Au plus 43 cycles, le coût du raccourci lui-même.

**Ensuite.** Le raccourci était-il plus rapide que la division ? Lancez aussi le fichier défectueux avec `-O3`, et expliquez ce que l'optimiseur a fait du bogue.

## TP 6 — Battre `-O3`

★★★ · [`lab6-beat.asm`](examples/ch15-labs/lab6-beat.asm)

`distance` additionne `|a[i] - b[i]|` sur deux tables de 32 valeurs qui se trouvent dans la cartouche. Elle est écrite comme l'écrit un compilateur, et v32opt en tire beaucoup :

```sh
$ sh ../ch14-partner/lab.sh lab6-beat.asm
lab6-beat, as written: results ok, 841 cycles, 136 words
  goal: at most 310 cycles: not met (841)
$ sh ../ch14-partner/lab.sh lab6-beat.asm -O3
lab6-beat, -O3: results ok, 345 cycles, 178 words
  goal: at most 310 cycles: not met (345)
```

**Travail.** Réécrivez `__function_distance` à la main jusqu'à ce que le programme, **tel que vous l'avez écrit**, prenne au plus 310 cycles. Gardez `__function_main` et les deux tables.

**Indices,** dans l'ordre où les essayer :

1. Lisez la sortie de `-O3` et trouvez-y le travail dont le résultat n'a pas besoin.
2. v32opt a déjà transformé le `if` en [`iabs`](../asmref.fr.md#iabs). Quelles instructions autour ne sont là que parce que le source garde `d` dans une variable à part ?
3. En combien peu d'instructions peut tenir la fin d'une boucle ?

## TP 7 — La boucle que l'optimiseur ne peut pas améliorer

★★★ · [`lab7-unbeatable.asm`](examples/ch15-labs/lab7-unbeatable.asm)

`stripes` remplit 64 mots à partir de `0x1000` en répétant les 8 mots d'une table, `row[i % 8]` :

```sh
$ sh ../ch14-partner/lab.sh lab7-unbeatable.asm
lab7-unbeatable, as written: results ok, 1039 cycles, 53 words
  goal: at most 90 cycles: not met (1039)
  goal: -O3 changes nothing: not met (7 change(s))
```

**Travail.** Réécrivez le programme, en gardant la table, pour qu'il prenne au plus 90 cycles **et** que `v32opt -O3` n'y trouve absolument rien à changer.

**Indices.** Soixante-quatre mots en 90 cycles, cela ne laisse pas de place pour une boucle à vous. Regardez les [instructions de chaînes](../asmref.fr.md#movs), et ce qui se passe quand la source et la destination d'une copie se chevauchent. Quand les cycles sont bons et que le second objectif n'est toujours pas satisfait, `sh ../ch14-partner/steps.sh` vous dira ce que v32opt voit encore.

## Résumé

- Un TP est un fichier assembleur complet avec des lignes `expect` et `goal` ; `lab.sh` le note, et son code de sortie est la note.
- Prédisez d'abord. L'optimiseur est là pour vérifier votre prédiction, pas pour la faire.
- Les murs du TP 3 (une étiquette, un appel, un stockage par un pointeur, une adresse calculée à l'exécution) sont ceux que rencontre tout optimiseur de ce genre.
- L'optimiseur préserve le comportement d'un programme, bogues compris.
- Le battre sur une boucle suppose généralement de savoir quelque chose qu'il ignore : ce dont le résultat a besoin, quelle instruction fait le travail, comment les données peuvent se chevaucher.

Précédent : [L'optimiseur, partenaire de travaux pratiques](14-the-optimizer-as-a-lab-partner.fr.md) · Haut : [Index](README.fr.md) · Suivant : [Ce que les compilateurs disent à l'optimiseur](16-what-compilers-tell-the-optimizer.fr.md)
