[English](03-first-optimization.md) | [Español](03-first-optimization.es.md) | **Français**

# 3. Une première optimisation

> **Parcours :** tout le monde. Vous n'avez besoin que de v32opt ([chapitre 2](02-installing.fr.md)) : l'assembleur est fourni, donc aucun compilateur, assembleur ni simulateur n'est nécessaire. Les encadrés marqués *pour les lecteurs d'assembleur* peuvent être sautés.

Ce chapitre lance v32opt sur un petit programme, à chaque niveau, et regarde ce qu'il a fait. Vous verrez où va la sortie, comment demander à v32opt ce qu'il a changé, comment savoir si le résultat est plus petit et plus rapide sans l'exécuter, et pourquoi `-O3` a rendu le programme *plus gros*. Le chapitre 4 fait la même chose dans une vraie compilation, qui aboutit à une cartouche à laquelle vous pouvez jouer.

## Sommaire

- [Le programme](#le-programme)
- [Son assembleur](#son-assembleur)
- [Lancer v32opt](#lancer-v32opt)
- [Lui demander ce qu'il a fait : `-v` et `-t`](#lui-demander-ce-quil-a-fait---v-et--t)
- [Ce qui a changé](#ce-qui-a-changé)
- [Compter le gain](#compter-le-gain)
- [Tous les niveaux](#tous-les-niveaux)
- [Pourquoi -O3 est plus gros](#pourquoi--o3-est-plus-gros)
- [L'unique règle, encore](#lunique-règle-encore)
- [Résumé](#résumé)

## Le programme

Les fichiers se trouvent dans [`examples/ch03-first/`](examples/ch03-first/README.fr.md). [`loops.c`](examples/ch03-first/loops.c) fait quatorze lignes de C :

```c
/* boucles promues seules (promote-loops) : le compteur et la somme vivent dans des registres à l'intérieur de la boucle */
int g;
__attribute__((noinline)) int f(int x) { return x + 1; }
int lp(int n)
{
    int i;
    int s;
    s = 0;
    for (i = 0; i < n; i++) { s += i; s += i * 3; }
    g = f(s);
    for (i = 0; i < n; i++) { int t = i * 2; s += t; s -= i; }
    return s + g;
}
void main(void) { g = lp(10); }
```

Si vous ne lisez pas le C : `main` appelle `lp` avec 10. `lp` contient deux **boucles** (les lignes `for`), qui exécutent chacune leur corps dix fois, `i` comptant 0, 1, ..., 9, en ajoutant des nombres à une somme courante `s` ; entre les deux, elle appelle une toute petite fonction `f`, et à la fin elle renvoie la somme. Le programme ne dessine rien et ne contient aucun jeu ; c'est le genre de code dans lequel un jeu passe son temps (des boucles sur des choses), assez petit pour être lu en entier.

Ce n'est pas un programme écrit pour ce tutoriel. C'est l'un des programmes de test de v32opt lui-même (dans son arborescence des sources, sous `testing/vars/loops.c`), et [`loops.asm`](examples/ch03-first/loops.asm) est ce que le compilateur **v32cc** a écrit pour lui, sans modification, avec ses informations de débogage et ses indications pour l'optimiseur activées, comme le font les scripts de compilation générés. C'est pourquoi vous pouvez suivre ce chapitre sans aucun compilateur.

## Son assembleur

Ouvrez `loops.asm` dans un éditeur de texte. Il fait 128 lignes, de quatre sortes :

| Une ligne comme | Est | Compte dans le programme ? |
|---|---|---|
| `  mov R0, [BP-1]` | une **instruction**, indentée | oui : c'est le code |
| `__function_lp:` ou `.for_1_start:` | une **étiquette**, un nom pour l'endroit qui suit, contre la marge gauche | non |
| `  %define global_g 1` | une **directive** de l'assembleur | non |
| `;@src loops.c:9` | un commentaire ; ceux qui commencent par `;@` sont des notes du compilateur, pour v32opt et le débogueur | non |

En ne comptant que les instructions :

```sh
$ grep -cE '^[[:space:]]+[a-zA-Z]' loops.asm
76
```

(Le motif signifie « les lignes qui commencent par des espaces puis une lettre » : les instructions indentées. Les lignes `%define` commencent par `%`, elles ne sont donc pas comptées.) Les 76 instructions sont le programme. Voici le début de `lp`, la première boucle, sans les lignes de commentaire :

```asm
__function_lp:
  push BP
  mov BP, SP
  isub SP, 4
  mov R0, 0
  mov [BP-2], R0
  mov R0, 0
  mov [BP-1], R0
.for_1_start:
  mov R0, [BP-1]
  mov R1, [BP+2]
  ilt R0, R1
  jf R0, .for_1_end
  mov R0, [BP-2]
  mov R1, [BP-1]
  iadd R0, R1
  mov [BP-2], R0
  mov R0, [BP-2]
  mov R1, [BP-1]
  imul R1, 3
  iadd R0, R1
  mov [BP-2], R0
.for_1_continue:
  mov R0, [BP-1]
  mov R1, R0
  iadd R1, 1
  mov [BP-1], R1
  jmp .for_1_start
.for_1_end:
```

Pas besoin de lire chaque ligne pour voir le motif : les variables vivent en mémoire (`[BP-1]` est `i`, `[BP-2]` est `s`, `[BP+2]` est `n`), et presque chaque étape en charge une de la mémoire vers un registre, fait une seule chose, puis la range à nouveau.

> [!NOTE]
> **Pour les lecteurs d'assembleur.** `push BP / mov BP, SP / isub SP, 4` construit le cadre de pile de la fonction : quatre mots de locales sous `BP`, l'argument `n` au-dessus, à `[BP+2]`. La boucle a la forme qu'écrivent tous les compilateurs C : test en haut (`ilt`, puis `jf` hors de la boucle quand le test est faux), corps, incrément sous `.for_1_continue`, et un `jmp` qui remonte. `mov R0, [BP-2]` juste après `mov [BP-2], R0` recharge une valeur qui est encore dans R0 : le compilateur traduit `s += i` et `s += i * 3` séparément et ne regarde jamais en arrière.

## Lancer v32opt

Donnez-lui le fichier et un niveau. Ici `-O2`, le niveau par lequel le chapitre 1 suggérait de commencer :

```sh
$ v32opt loops.asm -O2
$ echo $?
0
$ ls
loops.asm  loops.c  loopsOpt.asm
```

Il n'a rien affiché. Comme la plupart des outils en ligne de commande, v32opt est **silencieux quand il réussit** ; le code de sortie 0 indique qu'il a réussi. Il a écrit le résultat à côté de l'entrée, avec `Opt` ajouté au nom : `loopsOpt.asm`. Votre original n'est jamais modifié.

Pour choisir le nom et le dossier, utilisez `-o`. Un dossier qui n'existe pas encore est créé :

```sh
$ v32opt loops.asm -O2 -o obj/loopsO2.asm
$ ls obj
loopsO2.asm
```

L'ordre des arguments n'a pas d'importance : `v32opt -O2 -o obj/loopsO2.asm loops.asm` est la même commande. La seule chose que v32opt refuse, c'est un second nom de fichier d'entrée, parce qu'il ne saurait pas lequel optimiser.

## Lui demander ce qu'il a fait : `-v` et `-t`

Le silence est bon pour les scripts de compilation et mauvais pour la curiosité. `-v` (« verbeux ») vous dit ce qu'il a fait :

```sh
$ v32opt loops.asm -O2 -v -o obj/loopsO2.asm
--- Configuration: Enabled Optimizations ---
  - peephole-algebra
  - peephole-compiler-myopia
  - peephole-dead-stores
  - peephole-forwarding
  - peephole-immediate-prop
  - peephole-immediates
  - peephole-jmp-chain
  - peephole-jumps
  - peephole-loads
  - peephole-movs
  - peephole-pairs
  - peephole-reduce
  - peephole-shifts
  - peephole-zero-test
  - peephole-dead-regs
  - peephole-copies
  - constant-folding
  - cse
  - dce
  - omit-frame-pointers
  - promote-leaf
  - promote-loops
  - promote-regs
  - peephole-lua-checks (only for Lua: -L lua)
  - lua-loop-var (only for Lua: -L lua)
  - peephole-abs
    (24 total enabled)
Compiler hints found (calling convention: caller-save).
Source markers found.
Resolved 0 operand(s) to numeric %define values.
--- Starting Optimization Phase 1: Local Passes ---
Pass 1 applied 54 optimizations:
  - peephole-dead-stores:    3
  - peephole-forwarding:     5
  - peephole-movs:           4
  - peephole-reduce:         1
  - peephole-dead-regs:      3
  - peephole-copies:         11
  - promote-regs:            27
Pass 2 applied 2 optimizations:
  - peephole-forwarding:     1
  - peephole-dead-regs:      1
--- Starting Optimization Phase 2: Global Data-Flow ---

Optimization complete: 56 total optimizations applied.
Trigger count: 31 transform(s) applied (no --trigger-max cap set).
```

Lisez-le depuis le haut :

- **La configuration.** Les 24 passes que `-O2` active pour le C. Celles nommées `peephole-...` (seize en haut, `peephole-abs` en bas) sont les passes de `-O1` ; le reste est ce qu'ajoute `-O2`. Les deux passes Lua sont listées mais ne s'exécutent pas sur du C.
- **Ce qu'il a trouvé dans le fichier.** Les lignes `;@` lui ont appris que ce programme utilise la convention d'appel de v32cc (`caller-save` : le chapitre 12 explique pourquoi cela compte), et qu'il porte des marqueurs de source, que v32opt gardera avec le code qu'ils décrivent pour qu'un débogueur puisse toujours retrouver vos lignes de C ([chapitre 19](19-debugging-optimized-code.fr.md)).
- **Les passes, tour par tour.** v32opt exécute toutes les passes activées sur l'ensemble du programme, puis recommence, car un changement en rend souvent un autre possible. Il s'arrête quand un tour ne trouve plus rien. Ici, le tour 1 a fait 54 changements et le tour 2 en a trouvé deux de plus que le tour 1 avait rendus possibles ; le tour suivant n'a rien trouvé, donc il s'est arrêté (un tour sans changement n'est pas listé).
- **Les totaux.** 56 optimisations. Le *nombre de déclenchements* (*trigger count*), 31, compte le même travail autrement : une passe qui place une variable dans un registre prend une seule décision mais réécrit chaque instruction qui l'utilisait, et `promote-regs` rapporte les instructions (27) là où le nombre de déclenchements compte les décisions. C'est le nombre de déclenchements qui compte quand on traque un mauvais changement, au chapitre 7.

(Les titres de phase sont internes ; en `-O2`, l'essentiel du travail, `promote-regs` compris, se fait en « phase 1 ».)

Quand vous ne voulez que les chiffres, `-t` donne une ligne par passe qui a fait quelque chose, sous une forme lisible par un script :

```sh
$ v32opt loops.asm -O2 -t -o obj/loopsO2.asm
peephole-dead-stores:3
peephole-forwarding:6
peephole-movs:4
peephole-reduce:1
peephole-dead-regs:4
peephole-copies:11
promote-regs:27
total:56
```

## Ce qui a changé

Voici la même partie de `lp` dans `obj/loopsO2.asm`, là encore sans les lignes de commentaire :

```asm
__function_lp:
  push BP
  mov BP, SP
  isub SP, 4
    mov R2, 0
    mov R3, 0
.for_1_start:
    mov R0, R3
  mov R1, [BP+2]
  ilt R0, R1
  jf R0, .for_1_end
    mov R1, R3
    iadd R2, R3
  imul R1, 3
    iadd R2, R1
.for_1_continue:
    iadd R3, 1
  jmp .for_1_start
.for_1_end:
```

Dans cette sortie, les lignes que v32opt a réécrites sont indentées de quatre espaces et celles qu'il a gardées telles quelles de deux. Trois choses se sont produites :

1. **Les variables sont passées dans des registres.** `s` vit désormais dans R2 et `i` dans R3 pour toute la fonction. v32opt avait le droit de le faire parce qu'il voyait que rien ne prend jamais l'adresse de `s` ou de `i`, donc que rien d'autre que ce code ne peut les lire ou les modifier. Tous les `mov ..., [BP-1]` et `mov [BP-2], ...` qui les concernaient ont disparu.
2. **Les copies par R0 ont disparu.** Les valeurs étant dans des registres, `s += i` est une seule instruction, `iadd R2, R3`, au lieu de quatre.
3. **L'incrément du compteur a rétréci.** `i++` faisait quatre instructions (chargement, copie, addition, rangement) ; c'est maintenant `iadd R3, 1`.

`n` est resté en mémoire (`mov R1, [BP+2]`) : c'est un argument, que l'appelant a placé sur la pile, et le charger une fois par tour coûte autant que n'importe quelle autre instruction.

> [!NOTE]
> **Pour les lecteurs d'assembleur.** L'indentation à quatre espaces est une habitude de cette sortie, pas une fonctionnalité sur laquelle compter. Pour voir chaque changement et la passe responsable, ajoutez `-d` : chaque ligne supprimée ou remplacée reste dans la sortie sous forme de commentaire, `; [DEBUG promote-regs] mov R0, [BP-1]`, juste au-dessus de ce qui l'a remplacée. Essayez `v32opt loops.asm -O2 -d -g0 -o obj/debug.asm` et lisez `lp` : vous pouvez suivre `mov R0, [BP-2]` transformé en `mov R0, R2` par `promote-regs` puis supprimé par `peephole-copies`. Le chapitre 9 traite de cette lecture.

## Compter le gain

Le chapitre 1 disait que sur Vircon32 chaque instruction coûte un cycle, donc qu'on peut prédire la vitesse d'une boucle en comptant les instructions qu'elle exécute à chaque tour. Pour la première boucle, de `.for_1_start` jusqu'à son `jmp` :

| | test | corps | `i++` | saut de retour | **par tour** |
|---|---|---|---|---|---|
| `loops.asm` (le compilateur) | 4 | 9 | 4 | 1 | **18** |
| `-O2` | 4 | 4 | 1 | 1 | **10** |

et la seconde boucle, comptée de la même façon, est passée de 20 à 10. Chaque boucle fait dix tours, donc les deux boucles ensemble sont passées d'environ 380 instructions à environ 200 : presque la moitié. Le fichier entier est passé de 76 instructions à 57.

> [!IMPORTANT]
> Ces chiffres ont été **comptés dans les listings**, pas mesurés : ce chapitre n'a aucune cartouche à exécuter. Sur cette machine, le comptage est exact pour du code linéaire et des boucles au nombre de tours connu, mais la mesure reste la preuve. Le chapitre 6 exécute les deux compilations d'un programme dans v32sim et compare leurs nombres de cycles et leurs résultats ; le chapitre 14 utilise la même méthode pour vérifier des prédictions comme celle-ci.

## Tous les niveaux

Lancez les cinq niveaux vers `obj/`, et comptez les instructions de chaque résultat :

```sh
$ for L in O0 O1 O2 O3 Os; do v32opt loops.asm -$L -o obj/loops$L.asm; done
$ for L in O0 O1 O2 O3 Os; do printf "%s " $L; grep -cE '^[[:space:]]+[a-zA-Z]' obj/loops$L.asm; done
O0 76
O1 70
O2 57
O3 119
Os 57
```

Avec les décomptes par boucle (tirés des listings, comme plus haut) :

| Niveau | Instructions dans le fichier | Première boucle, par tour | Seconde boucle, par tour |
|---|---|---|---|
| (compilateur) | 76 | 18 | 20 |
| `-O0` | 76 | 18 | 20 |
| `-O1` | 70 | 15 | 18 |
| `-O2` | 57 | 10 | 10 |
| `-O3` | 119 | environ 6 | environ 6 |
| `-Os` | 57 | 10 | 10 |

- **`-O0`** ne change aucune instruction. (Le fichier n'est pourtant pas identique : quelques lignes de marqueur `;@src` se déplacent pour se placer à côté du code qu'elles décrivent.)
- **`-O1`** supprime le gaspillage qu'il peut voir quelques lignes à la fois, comme le rechargement d'une valeur qui vient d'être rangée (`peephole-compiler-myopia`) et un rangement écrasé avant que quiconque le lise (`peephole-dead-stores`). Il ne peut pas placer les variables dans des registres : cela demande une vue de la fonction entière.
- **`-O2`** est le niveau où le grand changement se produit, ici comme dans la plupart des programmes compilés.
- **`-Os`** donne le même résultat que `-O2` pour ce programme : ce qu'il ajoute à `-O2`, c'est l'intégration en ligne, et `lp` et `f` ne valaient pas la peine d'être intégrées (`f` est même marquée `noinline` dans la source C).
- **`-O3`** a produit les boucles les plus rapides et le fichier le plus gros.

## Pourquoi -O3 est plus gros

`-t` montre les trois passes que `-O3` a ajoutées ici :

```sh
$ v32opt -O3 -t loops.asm -o obj/loopsO3.asm
peephole-dead-stores:3
peephole-forwarding:6
peephole-movs:4
peephole-reduce:1
peephole-dead-regs:4
peephole-copies:11
promote-regs:27
loop-invert:4
loop-unroll-partial:2
loop-hoist:2
total:64
```

`loop-unroll-partial` **a recopié le corps de chaque boucle quatre fois**, pour que le test et le saut de retour ne s'exécutent qu'une fois tous les quatre tours au lieu d'à chaque tour, `loop-invert` a déplacé le test de chaque boucle en bas, ce qui économise le `jmp`, et `loop-hoist` a déplacé à l'avant de la boucle le travail qui donne la même réponse à chaque tour : ici `n - 3`, désormais calculé une seule fois, dans R4. Le cœur de la première boucle est maintenant ceci (tiré de `obj/loopsO3.asm`) :

```asm
.v32opt_loop_1:
    mov R1, R3
    iadd R2, R3
  imul R1, 3
    iadd R2, R1
.for_1_continue_p2:
    iadd R3, 1
    mov R1, R3
    iadd R2, R3
  imul R1, 3
    iadd R2, R1
.for_1_continue_p3:
    iadd R3, 1
    ...                                    (deux copies de plus)
    MOV R0, R4                     ; n - 3, calculé avant la boucle
    IGT R0, R3
    JT R0, .v32opt_loop_1
```

Vingt instructions de travail et trois de test pour quatre tours : environ six par tour au lieu de dix. Comme dix n'est pas un multiple de quatre, une seconde copie, ordinaire, de la boucle suit, pour exécuter les tours restants. C'est de là que viennent les 62 instructions supplémentaires.

C'est le compromis que décrivait le chapitre 1. Pour un jeu dont la trame est trop lente, les copies de `-O3` en valent la peine ; pour une cartouche trop grosse, ou une boucle qui ne s'exécute qu'une fois par niveau, non. Le chapitre 5 traite du choix, et le [chapitre 18](18-tuning-profiles-and-benchmarks.fr.md) explique comment laisser une mesure de votre programme décider des boucles à recopier.

> [!NOTE]
> **Pour les lecteurs d'assembleur.** Regardez le test de la boucle : `MOV R0, R4` / `IGT R0, R3` / `JT`. La première instruction ne fait que copier R4 pour que la comparaison dispose d'un registre qu'elle peut écraser, et une boucle écrite à la main s'arrangerait pour n'avoir besoin ici que de deux instructions, pas de trois. Lire la sortie d'un optimiseur d'un œil critique est une compétence à part entière : les travaux pratiques du chapitre 15 l'exercent, et le chapitre 17 montre comment écrire du code qui laisse moins à trouver.

## L'unique règle, encore

`loops.asm` n'a rien à jouer, donc ce chapitre ne pouvait que compter. Un vrai programme passe ensuite par l'assembleur et `packrom`, et la règle du chapitre 1 s'applique alors : **jouez à la cartouche optimisée avant de la livrer**, et gardez la version simple. Le chapitre suivant construit les deux à partir de vrais projets, avec les scripts que génèrent les v32tools, et les chapitres 6 et 7 montrent comment les comparer et que faire quand elles diffèrent.

## Résumé

| Vous voulez | Tapez |
|---|---|
| optimiser, en écrivant `NAMEOpt.asm` à côté de l'entrée | `v32opt NAME.asm -O2` |
| choisir où va la sortie (les dossiers sont créés) | `-o obj/NAMEOpt.asm` |
| voir ce qu'il a fait, passe par passe et tour par tour | `-v` |
| une ligne `pass:count` par passe, pour les scripts | `-t` |
| voir chaque changement dans la sortie, avec la passe qui l'a fait | `-d` (chapitre 9) |
| compter les instructions d'un fichier | `grep -cE '^[[:space:]]+[a-zA-Z]' FILE.asm` |
| les niveaux | `-O0` (rien), `-O1`, `-O2` (commencez ici), `-O3` (le plus rapide, peut être plus gros), `-Os` |

Précédent : [Installation](02-installing.fr.md) · Haut : [Index](README.fr.md) · Suivant : [Le jumeau optimisé](04-the-optimized-twin.fr.md)
