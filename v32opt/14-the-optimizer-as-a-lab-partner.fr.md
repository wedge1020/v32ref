[English](14-the-optimizer-as-a-lab-partner.md) | [Español](14-the-optimizer-as-a-lab-partner.es.md) | **Français**

# 14. L'optimiseur, partenaire de travaux pratiques

> **Parcours :** étudiants (et enseignants). Lisez d'abord les [chapitres 9](09-reading-the-output.fr.md) et [10](10-the-peephole-passes.fr.md). Il vous faut v32opt, v32as, `packrom` et v32sim. Pas de compilateur : tout ici est de l'assembleur écrit à la main.

Le moyen le plus rapide d'apprendre ce que fait une instruction, c'est de dire ce qui va se passer, puis de le vérifier. v32opt est un bon partenaire pour cela. Il fait des affirmations petites et précises sur votre code, il les fait une à une si vous le lui demandez, et il ne se lasse jamais qu'on lui redemande. C'est aussi un partenaire qui a ses limites, et les découvrir apprend autant que le regarder travailler.

Ce chapitre est une méthode en trois étapes, **prédire, lancer, expliquer**, appliquée à un seul programme. À la fin, vous battez l'optimiseur à la main, et vous vérifiez que vous n'avez pas triché. Le [chapitre suivant](15-labs.fr.md) est une série d'exercices qui utilisent les deux mêmes scripts.

## Sommaire

- [Prédire, lancer, expliquer](#prédire-lancer-expliquer)
- [Le banc d'essai](#le-banc-dessai)
- [Une passe à la fois](#une-passe-à-la-fois)
- [Un changement à la fois](#un-changement-à-la-fois)
- [Compter ce que vous avez économisé](#compter-ce-que-vous-avez-économisé)
- [Battre l'optimiseur](#battre-loptimiseur)
- [Quand votre amélioration est fausse](#quand-votre-amélioration-est-fausse)
- [Notes pour les enseignants](#notes-pour-les-enseignants)
- [Résumé](#résumé)

## Prédire, lancer, expliquer

1. **Prédire.** Avant de lancer quoi que ce soit, notez ce que vous attendez : quelles lignes vont changer, en quoi, et combien de cycles cela économise. « Ça va être plus rapide » n'est pas une prédiction. « `iadd R3, 0` disparaît, et le programme tourne en 7 cycles de moins » en est une.
2. **Lancer.** Laissez v32opt le faire, et laissez v32sim compter.
3. **Expliquer.** Chaque différence entre les deux est la partie intéressante. Si v32opt a changé quelque chose que vous n'attendiez pas, trouvez la raison pour laquelle il en a le droit. S'il a laissé quelque chose que vous pensiez le voir changer, trouvez la raison pour laquelle il n'en a pas le droit, ou assurez-vous qu'il ne cherche tout simplement pas cela.

La troisième étape a trois réponses possibles, et il vaut la peine de dire laquelle vous voulez dire :

| v32opt a gardé une instruction parce que | Exemple | Qui pourrait la supprimer |
|---|---|---|
| la supprimer changerait le programme | un chargement d'un mot qu'un appel a pu écrire | personne |
| il ne peut pas prouver que la supprimer est sûr | un chargement après un stockage par un pointeur | vous, si vous en savez plus que lui |
| aucune passe ne cherche cela | `mov R2, readings` dans une boucle qui ne le modifie jamais | vous, ou une version future |

## Le banc d'essai

Le programme de ce chapitre est [`examples/ch14-partner/partner.asm`](examples/ch14-partner/partner.asm). Il produit sept mesures, `i * 5 + 1`, et additionne le double de chacune :

```asm
__function_fill:                ; readings[i] = i * 5 + 1, pour i = 0..6
  mov R1, 0
  mov R2, readings
_fill_loop:
  mov R3, R1
  imul R3, 5
  mov R4, R3
  iadd R4, 1
  mov [R2], R4
  iadd R2, 1
  iadd R1, 1
  mov R0, R1
  ilt R0, 7
  jt R0, _fill_loop
  mov [howmany], R1
  ret

__function_total:               ; la somme de 2*readings[i] sur les sept
  mov R1, 0
  mov R0, 0
_total_loop:
  mov R2, readings
  iadd R2, R1
  mov R3, [R2]
  iadd R3, 0
  imul R3, 2
  iadd R0, R3
  iadd R1, 1
  mov R4, R1
  ieq R4, 7
  jf R4, _total_loop
  ret
```

Un **programme de travaux pratiques** est un fichier assembleur complet qui stocke ses résultats en RAM à partir de l'adresse `0x1000` et se termine par `hlt`. Un commentaire dit ce que doivent être les résultats :

```asm
; expect: 224 7
```

[`lab.sh`](examples/ch14-partner/lab.sh) construit un tel fichier, le lance dans v32sim, compare les mots à `0x1000` avec la ligne `expect`, et compte deux choses : les **cycles** (les instructions que la cartouche a exécutées, de la première jusqu'au `hlt`) et les **mots** du programme. Avec des options de v32opt après le nom du fichier, il optimise d'abord :

```sh
$ cd examples/ch14-partner
$ sh lab.sh partner.asm
partner, as written: results ok, 157 cycles, 58 words
$ sh lab.sh partner.asm -O1
partner, -O1: results ok, 150 cycles, 55 words
$ sh lab.sh partner.asm -O3
partner, -O3: results ok, 146 cycles, 51 words
```

Le `results ok` compte autant que les chiffres. Un programme plus rapide qui donne la mauvaise réponse n'est pas une amélioration, et le script se termine avec le code 1 quand les mots diffèrent.

> [!NOTE]
> v32sim a besoin d'un BIOS. S'il ne trouve pas le vôtre, faites pointer `V32BIOS` vers un `StandardBios.v32` ([chapitre 2 de v32sim](../v32sim/02-installing.fr.md)). Les scripts le transmettent.

## Une passe à la fois

Commencez par la plus petite question : que fait **une seule** passe à ce programme ? Prenez `peephole-reduce`, la passe des multiplications et divisions par 0, 1 et 2 ([chapitre 10](10-the-peephole-passes.fr.md#algèbre-et-réduction-de-force)).

**Prédire.** `partner.asm` contient une instruction de ce genre, `imul R3, 2`, dans la seconde boucle. Elle devrait devenir `iadd R3, R3`. Les deux font une instruction, donc les cycles ne devraient pas bouger ; le programme devrait perdre un mot, parce que l'immédiat `2` disparaît. `imul R3, 5` n'est pas sur la liste.

**Lancer.** Le [`onepass.sh` du chapitre 10](examples/ch10-peephole/onepass.sh) lance une seule passe sur n'importe quel fichier :

```sh
$ sh ../ch10-peephole/onepass.sh peephole-reduce partner.asm
peephole-reduce:1
total:1
__function_total:               ; the sum of 2*readings[i] over the seven
  mov R1, 0
  mov R0, 0
_total_loop:
  mov R2, readings
  iadd R2, R1
  mov R3, [R2]
  iadd R3, 0
; [DEBUG peephole-reduce] imul R3, 2
    IADD R3, R3
  iadd R0, R3
  iadd R1, 1
  mov R4, R1
  ieq R4, 7
  jf R4, _total_loop
  ret
```

**Expliquer.** Un changement, celui qui était prédit. Essayez maintenant la passe voisine, et prédisez à nouveau avant de lire la suite : que fait `peephole-algebra`, qui « supprime les instructions qui ne font rien » ?

```sh
$ sh ../ch10-peephole/onepass.sh peephole-algebra partner.asm
peephole-algebra:2
total:2
...
; [DEBUG peephole-algebra] iadd R3, 0
; [DEBUG peephole-algebra] imul R3, 2
    IADD R3, R3
...
```

Deux changements, pas un. `peephole-algebra` transforme aussi une multiplication par 2 en addition ; les passes se recoupent. Une prédiction fausse de cette façon vaut plus qu'une prédiction juste : elle corrige l'image que vous vous faisiez de la passe, et cette image venait de son nom.

## Un changement à la fois

Un niveau entier fait de nombreux changements, et la sortie ne montre que leur résultat final. `--trigger-max=N` fait s'arrêter v32opt après ses N premiers changements (le [chapitre 7](07-when-something-breaks.fr.md#de-la-passe-à-lunique-changement) l'utilisait pour traquer un bogue). Lancez-le avec 1, puis 2, puis 3, en comparant chaque sortie avec la précédente, et vous regardez l'optimiseur travailler. [`steps.sh`](examples/ch14-partner/steps.sh) fait exactement cela :

```sh
$ sh steps.sh partner.asm -O3
partner.asm -O3: 3 change(s)

---- change 1 of 3: peephole-reduce
@@ -49,3 +49,3 @@
   iadd R3, 0
-  imul R3, 2
+    IADD R3, R3
   iadd R0, R3

---- change 2 of 3: peephole-algebra
@@ -48,3 +48,2 @@
   mov R3, [R2]
-  iadd R3, 0
     IADD R3, R3

---- change 3 of 3: omit-frame-pointers
@@ -14,4 +14,2 @@
 __function_main:
-  push BP
-  mov BP, SP
   call __function_fill
@@ -20,4 +18,2 @@
 _main_end:
-  mov SP, BP
-  pop BP
   ret
```

Regardez les changements 1 et 2. L'`imul` est **sous** l'`iadd R3, 0` dans le fichier, et il a été changé en premier. Les changements sont numérotés dans l'ordre où v32opt les fait : il lance une passe sur tout le programme, puis la suivante, dans l'[ordre du tour](10-the-peephole-passes.fr.md#comment-sexécute--o1), et `peephole-reduce` (4e) tourne avant `peephole-algebra` (5e). Ce n'est qu'à l'intérieur d'une passe que les numéros suivent le fichier de haut en bas.

Avec `-q`, `steps.sh` n'affiche que la passe de chaque changement. C'est la liste à prédire :

```sh
$ sh steps.sh -q partner.asm -O3
change 1: peephole-reduce
change 2: peephole-algebra
change 3: omit-frame-pointers
```

Trois choses à savoir quand vous comptez les changements :

- **Un changement est une décision, pas une ligne.** `omit-frame-pointers` a supprimé quatre instructions en un changement. `promote-regs` déplace une variable dans un registre et réécrit chaque ligne qui l'utilise, là aussi en un changement ([chapitre 7](07-when-something-breaks.fr.md#de-la-passe-à-lunique-changement)).
- **`-t` compte autrement.** Pour la même exécution, `v32opt partner.asm -O3 -t` donne `peephole-algebra:1`, `peephole-reduce:1`, `omit-frame-pointers:4`, `total:6` : des instructions, là où `--trigger-max` compte trois décisions.
- **Désactiver une passe change la liste.** `sh steps.sh partner.asm -O1 -fno-peephole-reduce` montre `peephole-algebra` qui fait les deux changements.

`dce` et `constant-folding` n'écrivent aucun commentaire `[DEBUG]` ([chapitre 9](09-reading-the-output.fr.md#ce-que--d-ne-montre-pas)). `steps.sh` appelle leurs changements `(unmarked: dce or constant-folding)`, et le diff montre ce qui est parti.

## Compter ce que vous avez économisé

`lab.sh -p` ajoute une colonne : combien de fois chaque ligne du programme qu'il a lancé a été exécutée.

```sh
$ sh lab.sh -p partner.asm -O3
partner, -O3: results ok, 146 cycles, 51 words
  times  line
      1    call __function_main
      1    hlt
...
         __function_total:               ; the sum of 2*readings[i] over the seven
      1    mov R1, 0
      1    mov R0, 0
         _total_loop:
      7    mov R2, readings
      7    iadd R2, R1
      7    mov R3, [R2]
      7      IADD R3, R3
      7    iadd R0, R3
      7    iadd R1, 1
      7    mov R4, R1
      7    ieq R4, 7
      7    jf R4, _total_loop
      1    ret
```

Maintenant les chiffres tombent juste, et vous devriez pouvoir les faire tomber juste avant de regarder :

| Étape | Cycles | Mots | Pourquoi |
|---|---|---|---|
| tel qu'écrit | 157 | 58 | |
| `peephole-reduce` | 157 | 57 | même nombre d'instructions ; l'immédiat `2` a disparu |
| `peephole-algebra` | 150 | 55 | une instruction de moins, exécutée 7 fois ; elle avait aussi un immédiat |
| `omit-frame-pointers` | 146 | 51 | quatre instructions, exécutées une fois chacune |

La colonne vous dit aussi où regarder ensuite. Presque tout s'exécute 7 fois. Tout ce que vous économisez dans une boucle compte sept fois ; tout ce qui est en dehors compte une fois.

## Battre l'optimiseur

v32opt a retiré 11 cycles sur 157. Les deux boucles sont ressorties avec presque toutes les instructions avec lesquelles elles étaient entrées. Pourquoi ?

- **Les passes de boucles ne se sont pas déclenchées.** Elles reconnaissent les boucles qu'écrivent les compilateurs : un cadre avec des variables locales, un test en haut, un saut en arrière en bas ([chapitre 13](13-inlining-and-loops.fr.md)). Ces boucles-ci ont une forme écrite à la main.
- **Rien ne sort du code d'une boucle.** `mov R2, readings` donne la même valeur à chaque tour. Aucune passe de v32opt ne sort une telle ligne.
- **Rien ne réarrange un calcul.** Dans `fill`, `R3` contient `i * 5`, et il est copié dans `R4` pour y ajouter 1. `R3` n'est pas relu, donc l'addition pourrait se faire dans `R3`. `peephole-copies` remplace une lecture d'une copie par une lecture de l'original ; ici, la copie est modifiée après avoir été faite, et continuer dans `R3` à la place demande de réécrire les lignes qui suivent.

Ces trois choses sont à vous. Prenez la sortie `-O3` de v32opt comme point de départ, faites un changement à la fois, et lancez `lab.sh` après **chacun** :

| Changement à la main | Cycles | Mots |
|---|---|---|
| (v32opt `-O3`) | 146 | 51 |
| `fill` : ajouter le 1 dans `R3`, et se passer de `R4` | 139 | 50 |
| `total` : initialiser `R2` une fois, avant la boucle, et l'avancer avec `iadd R2, 1` | 133 | 51 |
| `total` : doubler la somme une fois après la boucle, au lieu de doubler chaque mesure dedans | 127 | 51 |
| `total` : faire aussi de `R2` le compteur, et le comparer à l'adresse de fin | 119 | 47 |
| `fill` : garder la valeur `i * 5 + 1` elle-même dans `R1`, et l'avancer de 5 | **99** | 44 |

Le résultat est [`partner-hand.asm`](examples/ch14-partner/partner-hand.asm). Sa seconde boucle :

```asm
__function_total:               ; la somme de 2*readings[i] sur les sept
  mov R2, readings              ; un pointeur qui avance, et qui compte
  mov R0, 0
_total_loop:
  mov R3, [R2]
  iadd R0, R3
  iadd R2, 1
  mov R4, R2
  ilt R4, 0x2007                ; readings + 7
  jt R4, _total_loop
  iadd R0, R0                   ; doubler la somme une fois, pas chaque mesure
  ret
```

Neuf instructions par tour sont devenues six. Rendez maintenant le travail à l'optimiseur :

```sh
$ sh lab.sh partner-hand.asm -O3
partner-hand, -O3: results ok, 99 cycles, 44 words
```

Il ne lui reste rien à faire. C'est la fin de cette manche, et non la preuve que 99 est le meilleur résultat possible : cela dit seulement qu'aucune passe ne voit rien de plus.

Remarquez ce que les étapes ont utilisé. L'étape 3 repose sur l'arithmétique : le double de a plus le double de b, c'est le double de la somme de a et b. C'est exactement vrai pour les entiers de la console, même quand ils débordent. Ce n'est **pas** exactement vrai pour les flottants, où chaque addition arrondit. v32opt ne peut pas du tout sortir un doublement d'une boucle ; vous le pouvez, et c'est alors à vous de savoir quand c'est vrai.

## Quand votre amélioration est fausse

Voici une étourderie que tout le monde peut faire. La fin des mesures est `readings + 7` ; écrivez un de moins :

```asm
  ilt R4, 0x2006                ; readings + 7
```

```sh
$ sh lab.sh partner-wrong.asm
partner-wrong, as written: WRONG RESULTS, 93 cycles, 44 words
  expected: 224 7
  got:      162 7
```

Plus rapide que jamais, et faux : la boucle s'arrête une mesure trop tôt, et 224 − 162 = 62, c'est le double de la dernière mesure, 31. (`partner-wrong.asm` n'est pas dans les exemples ; `sed 's/0x2007 /0x2006 /' partner-hand.asm > partner-wrong.asm` le crée.)

C'est la règle unique du [chapitre 1](01-introduction.fr.md#lunique-règle) appliquée à vous. L'optimiseur y est tenu par ses suites de tests ; votre travail à la main y est tenu par la ligne `expect`, et seulement dans la mesure où cette ligne regarde. Sept mesures avec un seul jeu de valeurs, c'est un test faible. Avant de faire confiance à une réécriture, essayez-la sur d'autres entrées, et surtout sur les cas limites : zéro tour, un tour, des nombres négatifs, les plus grandes valeurs. Le [TP 5](15-labs.fr.md#tp-5--un-raccourci-qui-est-faux) porte sur une réécriture qui passe tous les tests positifs.

## Notes pour les enseignants

**Une séance de cinquante minutes** sur ce chapitre, avec des étudiants qui ont déjà écrit un peu d'assembleur :

| Minutes | Activité |
|---|---|
| 10 | Le modèle de coût : une instruction, un cycle ; compter les boucles de `partner.asm` à la main et vérifier avec `sh lab.sh -p partner.asm` |
| 10 | Prédire ce que font `-fpeephole-reduce` et `-fpeephole-algebra` ; les lancer |
| 10 | Prédire la liste de `steps.sh -q partner.asm -O3` ; discuter de la raison pour laquelle l'ordre n'est pas celui du fichier |
| 15 | Battre `-O3`, un changement à la fois ; un tableau au tableau du meilleur nombre de cycles atteint |
| 5 | Le casser exprès : trouver une entrée ou une borne qui rend fausse une version rapide |

**La notation.** `lab.sh` ne se termine avec 0 que lorsque les résultats correspondent et que chaque ligne `goal` est satisfaite ([chapitre 15](15-labs.fr.md#comment-un-tp-est-noté)), donc un dossier de fichiers d'étudiants peut être noté avec une boucle. Les cycles et les mots sont exacts et se répètent d'une exécution à l'autre : le même fichier donne les mêmes chiffres sur toute machine ayant les mêmes outils. Donnez la même version de v32opt à tous les étudiants, car une version plus récente peut trouver davantage.

**Ce qui surprend les étudiants**, à dire tôt :

- À partir de `-O2`, `dce` supprime les fonctions que personne n'appelle. Une fonction collée dans un fichier pour « voir ce qui lui arrive » disparaît si rien ne l'appelle.
- Un fichier de travaux pratiques n'a pas de ligne `;@hints`, donc v32opt suppose la convention d'appel du compilateur d'origine, dans laquelle une fonction préserve les registres qu'elle modifie ([chapitre 8](08-your-language.fr.md#ce-que-le-compilateur-dit-à-loptimiseur)). Un étudiant qui s'attend à voir disparaître une écriture dans `R3` avant un `ret` devrait se demander qui pourrait lire `R3` ensuite. v32opt, lui, se le demande : il suit les appelants.
- Chaque instruction coûte un cycle. `idiv` est aussi bon marché qu'`iadd`, donc beaucoup d'astuces venues d'autres processeurs ne rapportent rien ici.

**Vos propres travaux pratiques** n'ont besoin que d'un fichier `.asm` avec une ligne `expect`, un `hlt`, et éventuellement des lignes `goal`. Le haut de [`lab.sh`](examples/ch14-partner/lab.sh) les énumère.

## Résumé

- **Prédire, lancer, expliquer.** Dites quelles lignes vont changer et ce que cela économise, lancez v32opt et v32sim, et justifiez chaque différence.
- `lab.sh` vérifie d'abord les résultats, puis compte les cycles et les mots ; `-p` montre combien de fois chaque ligne s'est exécutée.
- Une passe : `-O0 -fNAME` (`onepass.sh`). Un changement : `--trigger-max=N` (`steps.sh`).
- Les changements sont numérotés dans l'ordre où ils sont faits, passe après passe, et non du haut du fichier vers le bas. Un changement est une décision d'une passe, et `-t` compte des instructions.
- Vous pouvez battre l'optimiseur sur des boucles écrites à la main : sortir du travail de la boucle, finir un calcul là où il a commencé, faire faire deux tâches à un même registre. Vérifiez après chaque étape.
- Un programme faux plus rapide est un programme faux. Testez les cas limites.

| Vous voulez | Faites |
|---|---|
| vérifier et mesurer un fichier de travaux pratiques | `sh lab.sh FILE.asm [OPTIONS]` |
| combien de fois chaque ligne s'est exécutée | `sh lab.sh -p FILE.asm [OPTIONS]` |
| une passe seule | `sh ../ch10-peephole/onepass.sh peephole-NAME FILE.asm` |
| chaque changement, un à la fois | `sh steps.sh FILE.asm -O3` |
| seulement la liste des passes | `sh steps.sh -q FILE.asm -O3` |

Précédent : [Intégration en ligne et boucles](13-inlining-and-loops.fr.md) · Haut : [Index](README.fr.md) · Suivant : [Travaux pratiques](15-labs.fr.md)
