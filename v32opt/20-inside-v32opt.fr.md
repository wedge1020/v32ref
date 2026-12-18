[English](20-inside-v32opt.md) | [Español](20-inside-v32opt.es.md) | **Français**

# 20. Au cœur de v32opt

> **Parcours :** lecteurs expérimentés. Lisez d'abord le [chapitre 11](11-whole-function-analysis.fr.md) et le [chapitre 7](07-when-something-breaks.fr.md). Il vous faut le source de v32opt, un compilateur C, `make`, Python 3, v32cc, v32as et v32sim ; les tests unitaires utilisent aussi l'`assemble` et le `packrom` d'origine.

Les chapitres précédents utilisaient v32opt de l'extérieur. Celui-ci l'ouvre : comment une exécution est organisée, comment ses tests sont structurés, et comment trouver une erreur dans l'optimiseur lui-même quand l'une d'elles passe à travers. C'est le chapitre à lire avant de modifier une passe, ou avant d'écrire un rapport de bogue qui aille plus loin que « mon jeu ne marche plus ».

## Sommaire

- [L'arborescence des sources](#larborescence-des-sources)
- [Une exécution, de haut en bas](#une-exécution-de-haut-en-bas)
- [Deux filets de sécurité à l'intérieur d'une exécution](#deux-filets-de-sécurité-à-lintérieur-dune-exécution)
- [Les tests](#les-tests)
- [Traquer une mauvaise compilation](#traquer-une-mauvaise-compilation)
- [Ajouter ou modifier une passe](#ajouter-ou-modifier-une-passe)
- [Signaler et contribuer](#signaler-et-contribuer)

## L'arborescence des sources

v32opt est écrit en C simple, environ 17 000 lignes, sans autre bibliothèque que la bibliothèque standard.

| Fichiers | Ce qu'ils contiennent |
|---|---|
| `src/main.c`, `src/args.c` | l'exécution elle-même : quelles passes sont activées, dans quel ordre, et la ligne de commande |
| `src/tools.c`, `src/helpers.c`, `src/defines.c` | la lecture de l'assembleur en une liste d'instructions, de petites questions à leur sujet, les valeurs de `%define`, l'écriture du résultat |
| `src/liveness.c`, `src/stack.c`, `src/cfg.c` | les analyses du [chapitre 11](11-whole-function-analysis.fr.md) : un registre est-il mort, à quoi ressemble la pile, le graphe de flot de contrôle |
| `src/peephole/*.c` | un fichier par passe à lucarne, et un par passe de boucles |
| `src/promote.c`, `src/inline.c`, `src/loops.c`, `src/cse.c`, `src/dce.c` | les passes plus grosses, et ce que partagent les passes de boucles |
| `src/hints.c`, `src/profile.c`, `src/srcmarks.c`, `src/layout.c` | les lignes `;@`, `--profile`, les marqueurs de source et les enregistrements de variables, une vérification de disposition pour v32lua |
| `testing/` | les tests |
| `scripts/` | `v32prof.py` ([chapitre 18](18-tuning-profiles-and-benchmarks.fr.md#un-profil)) et `v32srcmark.py` ([chapitre 19](19-debugging-optimized-code.fr.md)) |
| `doc/` | des notes de conception : les indications, les marqueurs de source, les passes de boucles, un audit de l'analyse de vivacité |

Le programme est conservé sous forme de liste doublement chaînée de nœuds, un par ligne de l'entrée. Une passe parcourt la liste et réécrit, supprime ou insère des nœuds. Il n'y a pas d'autre forme intermédiaire, et c'est pourquoi la sortie ressemble à l'entrée, commentaires compris.

## Une exécution, de haut en bas

`main.c` se lit comme un script. Avant qu'aucune passe ne change quoi que ce soit, il analyse le fichier, lit les indications, charge le profil s'il y en a un, rattache les marqueurs de source, et prend des instantanés auxquels se comparent les vérifications ultérieures.

Viennent ensuite trois phases.

**La phase 1** est une boucle. Chaque tour lance chaque passe activée de cette liste, dans cet ordre, sur tout le programme :

1. `inline`
2. `peephole-lua-checks`, `lua-loop-var`, `lua-loop-version` (Lua uniquement)
3. `promote-regs`, `promote-leaf`, `promote-loops`
4. les passes à lucarne : `compiler-myopia`, `forwarding`, `immediates`, `reduce`, `algebra`, `pairs`, `movs`, `dead-stores`, `loads`, `immediate-prop`, `repeat-imm`, `jmp-chain`, `shifts`, `zero-test`, `copies`, `dead-regs`, `abs`, `jumps`
5. `cse`, `dce`, `omit-frame-pointers`

Si un tour a changé quelque chose, il y a un autre tour. La boucle s'arrête au premier tour sans changement, ce qu'on appelle un *point fixe*, ou après `-fmax-passes` tours (1000 sauf indication contraire).

**La phase 2** tourne une fois, dans un ordre qui compte : `constant-folding` sur le graphe de flot de contrôle, puis les passes de boucles `loop-unroll`, `loop-index`, `loop-strength`, `loop-unroll-partial`, `loop-hoist` et `loop-invert`. Le repliement de constantes vient en premier parce qu'il transforme la valeur de départ d'une boucle en un simple nombre, ce dont le déroulage complet a besoin. `loop-invert` vient en dernier parce que les autres reconnaissent une boucle au saut en arrière que l'inversion remplace.

**La phase 3** est une autre boucle, des passes à lucarne et de `omit-frame-pointers`, qui range ce que la phase 2 a laissé derrière elle.

`-v` montre les trois phases. Voici le travail du [chapitre 18](18-tuning-profiles-and-benchmarks.fr.md#le-travail) à `-O3`, compilé avec `v32cc -O1` :

```text
--- Starting Optimization Phase 1: Local Passes ---
Pass 1 applied 100 optimizations:
  - peephole-dead-stores:    2
  - peephole-forwarding:     16
  - peephole-movs:           2
  - peephole-dead-regs:      15
  - peephole-copies:         20
  - omit-frame-pointers:     2
  - promote-loops:           9
  - promote-regs:            34
--- Starting Optimization Phase 2: Global Data-Flow ---
  - Global constant folds: 1
  - Loop indexes folded: 1
  - Loop pointers strength-reduced: 2
  - Loops partially unrolled: 4
  - Loop-invariant chains hoisted: 1
  - Loops inverted: 9
Cleanup Pass applied 21 follow-up optimizations:
  - peephole-immediate-prop: 1
  - peephole-copies:         20
```

Les passes sont listées dans un ordre fixe qui leur est propre, pas dans l'ordre où elles ont tourné ; pour cela, utilisez la liste ci-dessus, ou numérotez les changements ([chapitre 14](14-the-optimizer-as-a-lab-partner.fr.md#un-changement-à-la-fois)).

## Deux filets de sécurité à l'intérieur d'une exécution

**Chaque changement demande d'abord la permission.** Avant qu'une passe n'applique un changement, elle appelle `trigger_allowed()`. Sans `--trigger-max`, la réponse est toujours oui. Avec `--trigger-max=N`, les N premiers appels reçoivent un oui et tous les suivants un non, et la passe doit alors laisser le code tel qu'elle l'a trouvé. C'est cette seule fonction qui fait fonctionner la recherche du [chapitre 7](07-when-something-breaks.fr.md#de-la-passe-à-lunique-changement), pour toutes les passes à la fois.

> [!NOTE]
> Avant v32opt `20261205-dev`, `loop-invert`, `loop-unroll` et `loop-unroll-partial` ne demandaient pas, donc à `-O3` même `--trigger-max=0` réécrivait des boucles. `testing/trigger-max` vérifie maintenant qu'avec le plafond à 0, chaque entrée de test ressort exactement comme à `-O0`.

**Une promesse rompue relance l'exécution.** Une indication `clobbers=` dit quels registres une fonction peut écrire ([chapitre 16](16-what-compilers-tell-the-optimizer.fr.md#quels-registres-un-appel-modifie)). La promotion et le déroulage peuvent faire écrire davantage à une fonction. À la fin d'une exécution, v32opt vérifie si un appelant comptait sur une liste qui n'est plus vraie. Si c'est le cas, il jette le résultat et recommence en ignorant cette liste. L'exécution du travail montrée ci-dessus est une telle première tentative ; elle se termine ainsi, et une seconde exécution suit :

```text
clobbers: __function_mix may now also change R4 R5
clobbers: R4 is live across a call of __function_mix (input line 197), which may now change it
clobbers: R5 is live across a call of __function_mix (input line 197), which may now change it
v32opt: a ';@fn clobbers=' list a caller relied on was broken; optimizing again with --clobbers-ignore=__function_mix
```

Le principe derrière les deux est le même : en cas de doute, produire du code plus lent, jamais une cartouche fausse. Une troisième vérification, dans `layout.c`, refuse d'écrire la moindre sortie si une passe a déplacé quelque chose au-delà des étiquettes qu'une cartouche v32lua vérifie au démarrage.

## Les tests

`make tests` les lance tous. Sans v32as ni v32sim, les tests qui ont besoin d'un simulateur sont sautés, et l'exécution le dit. Il y en a de trois sortes.

**Les tests unitaires** demandent ce qu'une passe fait au texte. Chaque passe ancienne a un dossier sous `testing/` avec une entrée dans laquelle des lignes sont marquées en commentaire :

```asm
    IMUL R1, 0         ; MATCH(1) Should become: MOV R1, 0
    ...
    IMUL R1, 3         ; KEEP(1) No reduction pattern
```

Une ligne `MATCH` doit avoir disparu de la sortie ; une ligne `KEEP` doit toujours y être. Le Makefile du dossier lance la passe seule, assemble et emballe les deux versions, et rapporte :

```text
---MATCH results----------------------------------------
ASM: 15
OPT: 0 (should be 0)
--------------------------------------------------------

---KEEP results-----------------------------------------
ASM: 10
OPT: 10 (should be identical)
--------------------------------------------------------

peephole-reduce: SUCCESSFULLY PASSED UNIT TESTS
```

Les lignes `KEEP` sont la moitié la plus précieuse. Une passe qui ne fait rien ne satisfait aucune des lignes `MATCH` et se remarque tout de suite ; une passe qui en fait trop ne se remarque que si quelqu'un a écrit ce qu'elle doit laisser tranquille.

**Les tests de régression et de *lint*** sont des scripts, `testing/NAME/run.sh`, chacun gardant un problème corrigé ou une propriété. Une propriété est vérifiée sur chaque entrée de test à `-O1`, `-O2` et `-O3` : sous la convention d'appel d'origine, aucune passe ne doit faire écrire à une fonction un registre que l'entrée ne sauvegardait pas ([chapitre 12](12-registers-instead-of-memory.fr.md#à-qui-sont-ces-registres-)).

```text
PASS: callee-save lint (249 runs)
```

**Les tests différentiels** posent la seule question qui compte pour un jeu : le programme optimisé se comporte-t-il comme l'original ? `testing/differential/run.py` compile un programme, l'optimise, lance les deux dans v32sim et compare le résultat des propres vérifications du programme et, avec `STRICT=1`, toute la RAM. Il accepte des cas écrits à la main en C et en assembleur, et des programmes aléatoires issus d'une famille de générateurs :

```sh
cd testing/differential
STRICT=1 python3 run.py --flags "-O2" --flags "-O3" programs/*.c asm/fold_*.asm
mkdir -p work
for s in 1 2 3 4 5; do python3 gen.py $s work/g$s.c; done
STRICT=1 python3 run.py --flags "-O2" --flags "-O3" work/g*.c
```

Chacun se termine par des totaux. Pour les cinq programmes aléatoires :

```text
totals over the programs where every variant ran:
  -O0 (baseline)                                       cycles      7874963 ( +0.00%)  words      8135 ( +0.00%)
  -O2                                                  cycles      6960467 (-11.61%)  words      7639 ( -6.10%)
  -O3                                                  cycles      6535872 (-17.00%)  words      7981 ( -1.89%)
0 problem(s)
```

`fuzz.sh` fait cela pour des centaines de graines. Un générateur ne trouve des erreurs que dans les formes qu'il sait écrire, et le README du dossier dit ce que ceux-ci ne savent pas faire : la virgule flottante, les ports du GPU et du SPU et les instructions de chaînes sont à peine exercés.

## Traquer une mauvaise compilation

Pour montrer la méthode sur une vraie exécution sans attendre un vrai bogue, [`hunt.sh`](examples/ch20-inside/hunt.sh) en fabrique un. Il copie le source de v32opt et, dans la copie, change une ligne de `src/peephole/reduce.c`, pour que la réduction de force, qui supprime une multiplication par 1, supprime aussi une multiplication par 3 :

```c
} else if (imm == 1 || imm == 3) {      /* le bogue introduit exprès */
```

> [!NOTE]
> Ce bogue est introduit pour le chapitre. Il n'est pas dans v32opt, et le script ne modifie que sa propre copie.

```sh
V32OPT_SRC=/path/to/v32opt sh hunt.sh
```

**Le test unitaire l'aurait attrapé.** Lancer `make` dans le `testing/peephole-reduce` de la copie donne :

```text
---KEEP results-----------------------------------------
ASM: 10
OPT: 8 (should be identical)
--------------------------------------------------------
!!! FALSE POSITIVES: peephole-reduce triggering on invalid data
--------------------------------------------------------

---OPT TRIGGERED ON KEEP--------------------------------
<     IMUL R1, 3         ; KEEP(1) No reduction pattern
<     IMUL R2, 3         ; KEEP(7) No reduction
```

La plupart des vrais bogues ne sont pas aussi complaisants, parce que personne n'a pensé à écrire la ligne `KEEP`. Faites donc comme si le test unitaire n'existait pas.

**Le banc de test l'attrape** sur un programme aléatoire, et ne dit rien de plus que le fait que quelque chose diffère :

```text
ok    g2.c           -O0 (baseline)                                       checks=1 cycles=1476686 words=1045
FAIL  g2.c           -O1                                                  checks=1 cycles=1463816 words=984  RAM differs from baseline
FAIL  g2.c           -O3                                                  checks=1 cycles=1433736 words=978  RAM differs from baseline
```

Il échoue dès `-O1`, donc seules les passes à lucarne sont suspectes. **Désactivez-en une à la fois :**

```text
FAIL  g2.c           -O1 -fno-peephole-algebra                            checks=1 cycles=1463816 words=984  RAM differs from baseline
ok    g2.c           -O1 -fno-peephole-reduce                             checks=1 cycles=1463817 words=986
FAIL  g2.c           -O1 -fno-peephole-movs                               checks=1 cycles=1464611 words=990  RAM differs from baseline
```

**Puis trouvez le changement unique.** [`bisect.sh`](examples/ch20-inside/bisect.sh) coupe en deux la plage de `--trigger-max` jusqu'à obtenir le premier nombre pour lequel le programme échoue, et garde la sortie de juste avant et de juste après :

```text
-O1 makes 48 changes
  24: FAIL
  12: ok
  18: FAIL
  15: FAIL
  13: FAIL
first failing change: number 13
661c661
<   imul R1, 3
---
> ; [DEBUG peephole-reduce] imul R1, 3
```

Cinq exécutions, et 48 changements sont devenus une ligne, avec le nom de la passe écrit à côté. À partir de là, c'est de la lecture ordinaire : ouvrez `reduce.c`, trouvez l'endroit où elle supprime un `IMUL`, et demandez-vous pourquoi un 3 s'y glisse.

Deux choses rendent une telle traque bien plus facile :

- **Une petite entrée.** Essayez moins de fonctions (`GEN_NF=2` pour `gen.py`), ou réduisez un cas écrit à la main à la fonction qui échoue.
- **Le premier changement fautif n'est pas toujours le coupable.** Une passe peut faire un changement correct en lui-même mais qui révèle une erreur dans un changement ultérieur, ou l'inverse. La dichotomie donne le premier N pour lequel le programme dérape ; lisez le changement avant d'y croire.

## Ajouter ou modifier une passe

Les passes existantes partagent un modèle qui vaut la peine d'être conservé :

- **Prouver, puis changer.** Une passe qui ne peut pas montrer qu'un registre est mort, ou que deux adresses diffèrent, laisse le code tranquille. `reg_dead_from()` dans `liveness.c` ne répond « mort » que lorsqu'il peut le prouver ; `doc/liveness-audit.md` consigne les cas où ce ne fut pas le cas autrefois.
- **Appelez `trigger_allowed()`** juste avant d'appliquer chaque changement, jamais pendant que vous ne faites que regarder.
- **Laissez une trace.** `insert_debug_comment()` ou `remove_with_debug()` donne à `-d` quelque chose à montrer.
- **Respectez ce qu'a dit le compilateur.** Les accès volatils, les portées des étiquettes `.local`, les marqueurs de source et les enregistrements de variables doivent tous survivre ; les fonctions utilitaires correspondantes sont dans `hints.c`, `loops.c` et `srcmarks.c`.
- **Écrivez d'abord les cas `KEEP`**, puis un cas différentiel qui exécute le nouveau code. Ajoutez la suite au `Makefile` principal et à `CMakeLists.txt`.
- **Lancez `--check-src` et `--check-vars`** sur un programme compilé avec `-g` si la passe déplace ou copie des instructions ([chapitre 19](19-debugging-optimized-code.fr.md)).

Une passe est activée et désactivée par son nom dans `args.c`, qui est aussi l'endroit où sont construits les niveaux `-O` et d'où `--help` tire sa liste.

## Signaler et contribuer

Un rapport sur lequel on peut agir contient les éléments énumérés au [chapitre 7](07-when-something-breaks.fr.md#écrire-un-rapport-de-bogue). Si vous êtes allé jusqu'à ce chapitre, ajoutez :

- l'assembleur d'entrée (pas seulement le C) : c'est ce que voit v32opt ;
- `good.asm` et `bad.asm`, ou les deux lignes de leur différence ;
- la sortie de `v32opt --version`.

Avant de signaler, regardez dans le fichier `ISSUES`. Il liste ce qui est connu et ouvert, y compris les limites délibérées, où v32opt est correct mais laisse de la vitesse sur la table. Le [chapitre 17](17-writing-assembly-for-the-optimizer.fr.md) explique comment travailler avec elles.

Le projet est sur [github.com/wedge1020/v32opt](https://github.com/wedge1020/v32opt). Un changement est bienvenu avec son test : la plus petite entrée qui montre le problème, sous forme d'un dossier `testing/NAME/` avec un `run.sh`.

## Résumé

- Une exécution est une boucle de passes locales jusqu'à un point fixe, puis les passes globales et de boucles une fois, puis une boucle de nettoyage.
- `trigger_allowed()` numérote chaque changement, et c'est ce qui rend la dichotomie possible.
- Quand la promesse d'une indication est rompue pendant une exécution, v32opt recommence sans elle.
- Les tests unitaires disent ce qu'une passe change et garde ; les scripts de lint et de régression gardent des propriétés ; le banc différentiel compare les comportements.
- D'un programme qui échoue à une ligne modifiée : le niveau, la passe, puis `--trigger-max`.

---

Précédent : [Déboguer du code optimisé](19-debugging-optimized-code.fr.md) · Haut : [Index](README.fr.md) · Suivant : [Aide-mémoire](21-quick-reference.fr.md)
