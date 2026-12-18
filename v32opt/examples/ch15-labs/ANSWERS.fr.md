[English](ANSWERS.md) | [Español](ANSWERS.es.md) | **Français**

# Chapitre 15 : corrigés détaillés

Les travaux pratiques se trouvent au [chapitre 15](../../15-labs.fr.md). Chaque nombre ici a été affiché par `lab.sh` avec v32opt `20261207-release` ;
`sh check.sh` exécute de nouveau les travaux pratiques et les corrigés.

> [!WARNING]
> Attention, solutions à partir d'ici. Essayez un exercice avant de lire son corrigé.

## Sommaire

- [Travaux pratiques 1 — Quelles instructions disparaissent ?](#travaux-pratiques-1--quelles-instructions-disparaissent-)
- [Travaux pratiques 2 — Dans quel ordre ?](#travaux-pratiques-2--dans-quel-ordre-)
- [Travaux pratiques 3 — Pourquoi est-elle restée ?](#travaux-pratiques-3--pourquoi-est-elle-restée-)
- [Travaux pratiques 4 — Comptez avant d'exécuter](#travaux-pratiques-4--comptez-avant-dexécuter)
- [Travaux pratiques 5 — Un raccourci qui est faux](#travaux-pratiques-5--un-raccourci-qui-est-faux)
- [Travaux pratiques 6 — Battre `-O3`](#travaux-pratiques-6--battre--o3)
- [Travaux pratiques 7 — La boucle que l'optimiseur ne peut pas améliorer](#travaux-pratiques-7--la-boucle-que-loptimiseur-ne-peut-pas-améliorer)

## Travaux pratiques 1 — Quelles instructions disparaissent ?

[`answers/lab1-which.asm`](answers/lab1-which.asm) : 36 mots et 21 cycles deviennent 18 mots et 10 cycles.

| Ligne telle qu'écrite | À `-O1` | Passe |
|---|---|---|
| `mov R2, R1` | disparaît : rien ne lit `R2` une fois les deux lignes suivantes traitées | `peephole-dead-regs` |
| `mov R1, R2` | disparaît : `R1` contient déjà cette valeur | `peephole-movs` |
| `iadd R1, 0` | disparaît | `peephole-algebra` |
| `mov R3, 10` / `iadd R3, 3` / `iadd R3, 5` | `mov R3, 18` | `peephole-immediates`, puis `peephole-immediate-prop` |
| `mov R4, [0x1001]` / `mov [0x1002], R4` | `mov [0x1002], R1` | `peephole-forwarding`, `peephole-copies` |
| `push R4` / `pop R4` | disparaît | `peephole-pairs` |
| `imul R4, 1` | disparaît | `peephole-reduce` |
| `jmp _next` | disparaît : il saute à la ligne suivante | `peephole-jumps` |
| le premier `mov [0x1003], R5` | disparaît : écrasé avant que quoi que ce soit ne le lise | `peephole-dead-stores` |

L'étiquette `_next` reste. Elle ne prend ni place ni temps.

## Travaux pratiques 2 — Dans quel ordre ?

| Modification | Passe (place dans le tour) | Ligne |
|---|---|---|
| 1 | `peephole-forwarding` (2) | C : le chargement devient `MOV R2, R1` |
| 2 | `peephole-immediates` (3) | D et E deviennent `IADD R3, 5` |
| 3 | `peephole-reduce` (4) | B : `imul R1, 2` devient `IADD R1, R1` |
| 4 | `peephole-algebra` (5) | A disparaît |
| 5 | `peephole-immediate-prop` (10) | `mov R3, 1` et le résultat de la modification 2 deviennent `MOV R3, 6` |
| 6 | `peephole-copies` (14) | le stockage de `R2` stocke `R1` à la place |
| 7 | `peephole-copies` (14) | `MOV R2, R1`, désormais jamais lu, disparaît |
| 8 | `peephole-jumps` (17) | F disparaît |

Les huit ont lieu au premier tour : tout ce dont une modification a besoin a déjà été fait à ce moment-là, par une passe qui vient plus tôt dans le
tour ou par la même passe. La modification 5 a besoin de la modification 2, la 6 de la 1, et la 7 de la 6. Le programme passe de 26 mots et 14 cycles à 15 mots
et 9.

## Travaux pratiques 3 — Pourquoi est-elle restée ?

[`answers/lab3-walls.asm`](answers/lab3-walls.asm) : après `-O1`, 74 mots et 50 cycles deviennent 67 mots et 43.

**`_a` : une étiquette.** Le saut arrière arrive sur `_a_loop`, et une passe à lucarne ne transporte rien au-delà d'une étiquette vers laquelle
quelque chose saute. Les passes de promotion de `-O2` n'aident pas non plus : elles déplacent des mots **de la trame de pile** (`[BP-n]`) vers des registres, et
`0x1000` n'en est pas un. Le corrigé fait à la main ce que fait la promotion :

```asm
_a:
  mov R2, 3                     ; le compteur vit dans R2 pendant toute la boucle
_a_loop:
  isub R2, 1
  jt R2, _a_loop
  mov [0x1000], R2              ; et va en mémoire une seule fois, à la fin
  ret
```

Ce n'est correct que parce que rien d'autre ne lit `0x1000` pendant que la boucle s'exécute.

**`_b` : un appel.** `_visit` pourrait écrire `0x1001`. Ce n'est pas le cas, mais v32opt ne transporte pas un mot de mémoire au-delà d'un `call`.
Relisez-le avant l'appel, là où la propagation (*forwarding*) peut transformer le chargement en `MOV R2, R1` :

```asm
  mov [0x1001], R1
  mov R2, [0x1001]
  call _visit
  mov [0x1003], R2
```

Vous avez ajouté un fait dont v32opt ne s'est pas servi : `_visit` laisse `R2` et `0x1001` intacts. Si quelqu'un modifie `_visit`, ce
raisonnement est à refaire.

**`_c` : un stockage à travers un pointeur.** `mov [R6], R3` pourrait écrire n'importe où, `0x1004` compris. `main` passe toujours
`0x1005` dans `R6`, mais une passe à lucarne lit une fonction à la fois et ne peut pas le savoir. Si vous pouvez le garantir, écrivez
l'adresse en toutes lettres :

```asm
  mov [0x1005], R3
```

Les deux stockages ont maintenant deux adresses constantes différentes, `-O1` sait qu'ils ne peuvent pas viser le même mot, et le chargement
devient une constante. Le `mov R6, 0x1005` de `main` peut disparaître aussi. Remonter le chargement au-dessus de l'autre stockage atteint aussi l'objectif,
pour un mot de plus.

**`_d` : celle qui doit rester.** L'adresse contenue dans `R2` est calculée pendant l'exécution du programme, à partir d'un mot de mémoire, et
elle s'avère être `0x1007` : le stockage à travers `R2` modifie justement le mot qui est relu. Sans le chargement, `0x1008`
recevrait 11 au lieu de 12. v32opt ne peut pas connaître l'adresse, il garde donc le chargement, ici à raison. Il le garderait avec tout autant
de prudence si `R2` pointait ailleurs.

## Travaux pratiques 4 — Comptez avant d'exécuter

| Compilation | Instructions par tour | Cycles |
|---|---|---|
| telle qu'écrite | 13 (3 de test, 10 de corps) | 673 |
| `-O1` | 12 | 622 |
| `-O2` | 8 (3 de test, 5 de corps) | 420 |
| `-O3` | 19 pour **quatre** tours, puis 7 par tour | 265 |

- **Telle qu'écrite :** 2 (`call`, `hlt`) + 7 (`main`) + 7 (`squares` jusqu'à la boucle) + 50 × 13 + 3 (le dernier test) + 4 (la
  fin de `squares`).
- **`-O1` :** l'un des deux `mov R0, 0` disparaît (1 cycle). Dans la boucle, `mov R1, [BP-2]` / `imul R0, R1` devient
  `imul R0, R0` (1 cycle × 50).
- **`-O2` :** `i` et la somme vivent dans `R4` et `R5`. Le corps est `mov`, `imul`, `iadd`, `iadd`, `jmp`. `main` perd sa
  trame de pile ; `squares` gagne deux `push` et deux `pop`. 2 + 3 + 6 + 51 × 3 + 50 × 5 + 6 = 420.
- **`-O3` :** une garde de 3, puis 12 tours de la boucle déroulée (4 × 4 instructions de corps et un test de 3) pour `i` =
  0 à 47 ; le test de la boucle d'origine (3), puis 2 tours de 7 pour 48 et 49. 2 + 3 + 6 + 3 + 12 × 19 + 3 + 2 × 7 + 6 =
  265. Le programme fait 67 mots, plus que les 53 de départ.

`-Os` donne les chiffres de `-O2` : il laisse de côté les passes de boucle.

## Travaux pratiques 5 — Un raccourci qui est faux

−100 et −7 échouent ; 100 et 7 réussissent, et c'est ainsi qu'une telle chose survit aux tests. `SHL` avec un décalage négatif est un décalage
**logique** vers la droite : des zéros entrent par le haut, si bien qu'un nombre négatif devient un grand nombre positif (−100 donne
536870899). `and R2, 7` garde les trois bits de poids faible de la représentation en complément à deux, ce qui pour −100 vaut 4, là où le C dit −4.
Même un décalage qui conserverait le signe arrondirait vers le bas (−7 donne −1), alors que la division du C arrondit vers zéro (0).

La correction ([`answers/lab5-shortcut.asm`](answers/lab5-shortcut.asm)) :

```asm
  idiv R2, 8
  ...
  imod R2, 8
```

Elle coûte 43 cycles, **exactement ce que coûtait le raccourci**. Chaque instruction prend un cycle sur cette console, il n'y avait donc
rien à gagner. v32opt le sait : il réduit certaines multiplications et divisions par 0, 1 et 2, et laisse une division par
8 rester une division.

À `-O3`, le fichier fautif affiche toujours les mauvais résultats, en 32 cycles, parce que `_split` est intégré en ligne dans ses quatre appels.
L'optimiseur conserve ce que fait un programme. Un bogue est quelque chose qu'il fait.

## Travaux pratiques 6 — Battre `-O3`

[`answers/lab6-beat.asm`](answers/lab6-beat.asm) : 298 cycles, contre 841 tel qu'écrit et 345 à `-O3`.

```asm
__function_distance:            ; R0 la somme, R1 et R2 parcourent les tables, R5 décompte
  mov R0, 0
  mov R1, _a
  mov R2, _b
  mov R5, 32
__distance_start:
  mov R3, [R1]
  mov R4, [R2]
  isub R3, R4
  iabs R3                       ; la console a une instruction pour ça
  iadd R0, R3
  iadd R1, 1
  iadd R2, 1
  isub R5, 1
  jt R5, __distance_start       ; un seul saut par tour, et aucune comparaison
  ret
```

Neuf instructions par valeur : 32 × 9 = 288, et 10 pour tout le reste.

`-O3` va déjà loin : les variables passent dans des registres, deux pointeurs parcourent les tables, le `if( d < 0 )` du source devient
`iabs`, et la boucle est déroulée quatre fois. Chaque copie du corps prend tout de même 9 instructions, et le test de la boucle 3
de plus toutes les quatre copies :

```asm
    mov R0, [R7]
    mov R1, [R8]
  isub R0, R1
    mov R4, R0                  ; d a son propre registre
    IABS R4
    iadd R6, R4
    IADD R7, 1
    IADD R8, 1
    iadd R5, 1                  ; i, que seul le test lit encore
```

- `d` est une variable du source, donc la valeur est copiée dans son registre avant `iabs`, bien que rien ne lise `d`
  après la somme ;
- `i` est tenu à jour dans chaque copie, bien qu'avec deux pointeurs seul le test de la boucle le lise ;
- les registres sauvegardés et la trame de pile coûtent quelques instructions autour de la boucle.

La version à la main n'a pas de trame de pile, décompte de façon que `jt` constitue tout le test, et peut encore être déroulée à la main si vous
voulez aller plus loin.

## Travaux pratiques 7 — La boucle que l'optimiseur ne peut pas améliorer

[`answers/lab7-unbeatable.asm`](answers/lab7-unbeatable.asm) : 72 cycles et 24 mots.

```asm
__function_main:
  mov SR, _row                  ; la première bande, depuis la cartouche
  mov DR, 0x1000
  mov CR, 8
  movs
  mov SR, 0x1000                ; puis copier ce qui est déjà là :
  mov CR, 56                    ; DR est à 0x1008, et la source reste 8 mots derrière,
  movs                          ; donc chaque mot est écrit avant d'être lu
  ret
```

`movs` copie un mot par cycle, vers l'avant, et laisse `DR` là où va le mot suivant. Ainsi, après les huit premiers mots,
une copie de `0x1000` vers `0x1008` lit, à partir de son neuvième mot, des mots qu'elle a écrits elle-même, et le motif
se répète aussi loin que l'indique `CR`. v32opt n'écrit jamais d'instruction de chaîne dans un programme.

Le deuxième objectif réserve une surprise. Avec ces lignes dans une fonction à part, `__function_stripes`, les cycles sont atteints (74)
mais `-O3` fait encore deux modifications : `inline` colle la fonction dans `main`, et `dce` la supprime. La seule façon de ne
rien lui laisser à faire est de le faire vous-même. (Une autre est de faire de la fonction quelque chose que `inline` ne prendra pas : plus de 8
instructions. Deux stockages ajoutés après les copies y parviennent, à 76 cycles : du travail fait pour rien, sinon pour le score.)

« Ne peut pas améliorer » veut dire « ce v32opt, à `-O3`, ne trouve rien ». C'est une affirmation sur l'optimiseur, pas une preuve sur
le programme.
