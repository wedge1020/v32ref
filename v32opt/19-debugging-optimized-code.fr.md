[English](19-debugging-optimized-code.md) | [Español](19-debugging-optimized-code.es.md) | **Français**

# 19. Déboguer du code optimisé

> **Parcours :** lecteurs expérimentés. Lisez d'abord le [chapitre 12](12-registers-instead-of-memory.fr.md), et le [chapitre 7](../v32sim/07-source-level-debugging.fr.md) de la série v32sim pour les commandes du débogueur. Il vous faut v32cc, v32opt, v32as, `packrom` et v32sim.

Déboguez la version brute quand vous le pouvez. Parfois, vous ne le pouvez pas : le bogue n'apparaît que dans la version optimisée, ou la version brute est trop lente pour l'atteindre. Ce chapitre explique ce que v32opt garde pour le débogueur, ce que vaut cette information une fois le code réarrangé, et comment la vérifier.

## Sommaire

- [Le programme](#le-programme)
- [Ce qui traverse l'optimiseur](#ce-qui-traverse-loptimiseur)
- [Vérifier les enregistrements](#vérifier-les-enregistrements)
- [La même session sur les deux versions](#la-même-session-sur-les-deux-versions)
- [Les lignes qui ont disparu](#les-lignes-qui-ont-disparu)
- [Le code du compilateur d'origine](#le-code-du-compilateur-dorigine)
- [Le graphe de flot de contrôle](#le-graphe-de-flot-de-contrôle)
- [Quand le débogueur ne suffit pas](#quand-le-débogueur-ne-suffit-pas)

## Le programme

[`score.c`](examples/ch19-debug/score.c) contient ce qui rend intéressant le débogage de code optimisé : une petite fonction qui sera intégrée en ligne, une boucle qui sera partiellement déroulée, et une qui sera entièrement déroulée.

```c
int weight( int value )                  // ligne 5
{
    return value * 3 + 1;                // ligne 7
}

int tally( int bonus )
{
    int total = bonus;
    for( int i = 0; i < 16; i++ )        // ligne 13
    {
        total += weight( hits[ i ] );    // ligne 15
    }
    return total;                        // ligne 17
}
```

Compilez-le avec `-g` pour les informations de débogage, et `-O1` pour les [indications](08-your-language.fr.md#le-c-avec-v32cc-et-son--o1). Le `Make.sh` généré construit la cartouche brute et le jumeau optimisé, tous deux avec leurs fichiers de débogage :

```sh
v32cc -O1 -g score.c -o obj/score.asm --rom-xml obj/score.xml
./Make.sh
```

[`check.sh`](examples/ch19-debug/check.sh) fait cela, lance tout ce qui est montré plus bas et le compare avec [`expected.txt`](examples/ch19-debug/expected.txt).

## Ce qui traverse l'optimiseur

Le compilateur écrit des commentaires dans l'assembleur, et v32opt les transporte ([les règles complètes](https://github.com/wedge1020/v32opt/blob/main/doc/srcmarks.md)) :

| Marqueur | Dit | Ce qu'en fait v32opt |
|---|---|---|
| `;@src FILE:LINE` | les instructions qui suivent viennent de cette ligne | le déplace avec elles ; les copies gardent la ligne de leur original |
| `;@var NAME loc=...` | où vit une variable | le réécrit quand la variable passe dans un registre |
| `;@scope {` ... `}` | où une variable est visible | le garde autour de son code |
| `;@home FROM TO` | à partir d'ici, la valeur est ailleurs | l'écrit lui-même, à chaque déplacement |

`-g` garde les marqueurs de source, et c'est le comportement par défaut quand l'entrée en contient. `-g0` (ou `--strip-src`) les supprime.

Voici le début de `tally` après `-O3`, sans la partie centrale :

```asm
;@home BP-1 R5
;@home BP-2 R4
;@var bonus loc=BP+2 type=int
;@var total loc=R5 type=int
;@src score.c:12
  mov R0, [BP+2]
    mov R5, R0
;@scope {
;@var i loc=R4 type=int
;@src score.c:13
    MOV R4, 2
;@home R4 optimized-out
.v32opt_unroll_1:
    ...
.v32opt_loop_1:
;@src score.c:15
    mov R1, [R4]
  mov [SP], R1
;@src score.c:7
    imul R1, 3
    iadd R1, 1
;@src score.c:15
    iadd R5, R1
```

Lisez-le comme le compte rendu de l'optimiseur sur ce qu'il a fait :

- `total` est passée de `[BP-1]` à `R5`, et son enregistrement le dit.
- `i` est passée dans `R4`, puis a cessé d'exister. `R4` a reçu 2, l'adresse de `hits[0]` : la passe de [repliement de l'indice](13-inlining-and-loops.fr.md#le-compteur-est-ladresse--loop-index) a transformé le compteur en pointeur. Le registre ne contient plus aucune valeur de `i`, donc l'enregistrement se termine par `;@home R4 optimized-out`.
- Les deux instructions de `weight`, collées dans la boucle, disent toujours `score.c:7`.

> [!NOTE]
> La ligne `;@home R4 optimized-out` est écrite à partir de `20261205-dev`. Avant, un débogueur affichait l'adresse comme valeur de `i`.

## Vérifier les enregistrements

Deux options vérifient, après que toutes les passes ont tourné, que les marqueurs ont toujours un sens. Ajoutez-les à la compilation :

```sh
$ v32opt obj/score.asm -O3 -o var/scoreOpt.asm --check-src --check-vars
$ echo $?
0
```

`--check-src` vérifie que chaque instruction a une ligne de source, et que cette ligne appartient à la fonction où se trouve l'instruction, ou à une fonction qui a pu y être intégrée. `--check-vars` vérifie qu'aucun enregistrement de variable ne pointe encore vers un emplacement de pile que le code a cessé d'utiliser, et que les portées sont équilibrées. L'une ou l'autre se termine avec le code de sortie 3 et nomme le problème. Un marqueur modifié à la main vers une ligne qui ne peut pas être juste montre à quoi cela ressemble :

```text
$ v32opt var/wrong.asm -O0 --check-src -o var/x.asm
v32opt: --check-src: in __function_tally (lines 10..18) an instruction is attributed to score.c:99:   mov R0, [BP-1]
v32opt: --check-src: in __function_tally (lines 10..18) an instruction is attributed to score.c:99:   mov [BP-3], R0
...
v32opt: --check-src: 17 problem(s) with the source markers
```

Ces vérifications portent sur la cohérence des enregistrements. Elles ne peuvent pas dire si une valeur affichée est la bonne. Si une variable semble fausse dans le jumeau, comparez avec la version brute avant d'y croire.

## La même session sur les deux versions

[`sessions/walk.cmd`](examples/ch19-debug/sessions/walk.cmd) s'arrête dans la boucle, regarde autour, avance pas à pas, et va jusqu'à la fin de la fonction :

```text
break score.c:15
continue
locals
step
step
step
step
unbreak 0
until score.c:17
locals total
finish
quit
```

Lancez-la avec `v32sim -q -L C bin/score.v32 < sessions/walk.cmd`, puis à nouveau avec `bin/scoreOpt.v32`. La version brute :

```text
[breakpoint] triggered on 0x20000020 (score.c:15 in tally)
result = 0    (int, @0x00000001)
hits = {0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15}    (int[16], @0x00000002)
bonus = 100    (int, BP+2)
total = 100    (int, BP-1)
i = 0    (int, BP-2)
[step] score.c:5 in weight: int weight( int value )
[step] score.c:7 in weight:     return value * 3 + 1;
[step] score.c:8 in weight: }
[breakpoint] triggered on 0x20000020 (score.c:15 in tally)
[step] score.c:15 in tally:         total += weight( hits[ i ] );
[until] score.c:17 in tally:     return total;
total = 476    (int, BP-1)
```

Le jumeau :

```text
[breakpoint] triggered on 0x20000011 (score.c:15 in tally)
result = 0    (int, @0x00000001)
hits = {0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15}    (int[16], @0x00000002)
bonus = 100    (int, BP+2)
total = 100    (int, R5)
i = <optimized out>    (int, -, optimized-out)
[step] score.c:7 in tally:     return value * 3 + 1;
[step] score.c:15 in tally:         total += weight( hits[ i ] );
[step] score.c:7 in tally:     return value * 3 + 1;
[step] score.c:15 in tally:         total += weight( hits[ i ] );
[until] score.c:17 in tally:     return total;
total = 476    (int, R5)
```

La réponse est la même. Le chemin, non :

- **`total` est dans un registre**, et le débogueur la suit. **`i` a disparu**, et le débogueur le dit.
- **Un pas n'entre pas dans `weight`.** Il n'y a plus d'appel. Le pas va à la ligne 7 *dans tally* : `bt` ne montrerait aucun cadre pour `weight`, et `value` n'existe pas.
- **Les lignes 7 et 15 alternent.** Une ligne de source se trouve maintenant à plusieurs endroits, avec les instructions d'une autre ligne entre eux.
- **Un point d'arrêt s'arrête moins souvent.** `break score.c:15` pose une seule adresse, la première instruction de la première copie. La boucle a été déroulée quatre fois, donc le jumeau s'y arrête un tour sur quatre. Pour voir chaque tour, posez un point d'arrêt par adresse sur chaque copie, ou avancez pas à pas.

> [!TIP]
> Les variables globales vivent en RAM à tous les niveaux et ne sont jamais `<optimized out>`. Quand vous avez besoin de voir une valeur dans le jumeau, une variable globale qui la contient est le moyen le plus sûr. L'écrire dans une variable globale `volatile` oblige le compilateur et v32opt à respecter le moment où elle est écrite ([chapitre 16](16-what-compilers-tell-the-optimizer.fr.md#les-accès-volatils)).

## Les lignes qui ont disparu

`reset()` vide quatre mots avec une boucle de quatre tours, que `-O3` déroule entièrement. [`sessions/lines.cmd`](examples/ch19-debug/sessions/lines.cmd) demande un point d'arrêt sur le `for` (ligne 22) et sur l'affectation (ligne 23). Dans le jumeau :

```text
[break] line 22 has no code; using line 23
[break] 0x20000051 (score.c:23 in reset)
[break] 0x20000051 (score.c:23 in reset)
[breakpoint] triggered on 0x20000051 (score.c:23 in reset)
result = 0    (int, @0x00000001)
hits = {0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0}    (int[16], @0x00000002)
k = <optimized out>    (int, -, optimized-out)
```

Le test et le pas de la boucle n'existent plus, donc la ligne 22 n'a pas d'instructions, et v32sim déplace le point d'arrêt sur la ligne suivante qui en a. Le compteur `k` n'atteint jamais ni un registre ni la pile.

## Le code du compilateur d'origine

Le `compile -g` d'origine n'écrit aucun marqueur dans l'assembleur. Il écrit un fichier annexe de numéros de ligne, que v32opt ne lit pas, donc les lignes seraient perdues dès la première passe. `v32srcmark.py`, un script fourni avec v32opt, transforme ce fichier en marqueurs :

```sh
compile score.c -o score.asm -g
v32srcmark.py score.asm
v32opt score.asm -O3 -o scoreOpt.asm
v32as -g scoreOpt.asm -o scoreOpt.vbin
```

Le programme optimisé s'arrête alors et avance ligne par ligne, comme celui de v32cc :

```text
[breakpoint] triggered on 0x2000001C (score.c:15 in tally)
[ERROR] no local variable information is loaded (NAME.vbin.vars: v32cc -g or v32lua -g, then v32as -g)
[step] score.c:7 in tally:     return value * 3 + 1;
[step] score.c:15 in tally:         total += weight( hits[ i ] );
```

Des lignes, et seulement des lignes : le compilateur d'origine n'enregistre rien sur les variables, il n'y a donc pas de `locals`. Lancez `v32srcmark.py` sur la sortie du compilateur avant que quoi que ce soit d'autre n'y touche.

## Le graphe de flot de contrôle

Quand les lignes sautent dans tous les sens, une image des blocs aide. `--dot` écrit le graphe de flot de contrôle de v32opt au format Graphviz ([chapitre 11](11-whole-function-analysis.fr.md#--dot--dessiner-le-graphe)), et [`fngraph.sh`](examples/ch11-wholefn/fngraph.sh) en extrait une fonction :

```sh
sh ../ch11-wholefn/fngraph.sh obj/score.asm tally -O3
```

Pour `tally`, l'entrée a 7 blocs et 7 arcs. Après `-O3`, elle a 12 blocs et 15 arcs, qui se lisent ainsi :

```mermaid
flowchart TD
    A["entrée : total dans R5, adresse dans R4"] --> B{"il en reste 4 ou plus ?"}
    B -->|oui| C["boucle, quatre copies du corps"]
    C -->|"il en reste 4 ou plus"| C
    C --> D{"il en reste ?"}
    B -->|non| D
    D -->|oui| E["boucle, une copie"]
    E -->|"il en reste"| E
    E --> F["retourner total"]
    D -->|non| F
```

C'est la forme de toute boucle partiellement déroulée. L'image ci-dessus est simplifiée à la main : dans le vrai graphe, chaque copie du corps est un bloc à part.

## Quand le débogueur ne suffit pas

- **Trouvez la passe.** Si le jumeau est faux, la méthode du [chapitre 7](07-when-something-breaks.fr.md) trouve le niveau, la passe et le changement unique, sans lire une seule ligne de code optimisé.
- **Marquez les changements.** `-d` écrit un commentaire à chaque changement, avec la passe qui l'a fait et ce qu'il y avait avant ([chapitre 9](09-reading-the-output.fr.md#-d--chaque-changement-et-qui-la-fait)).
- **Avancez instruction par instruction.** En mode `asm`, v32sim montre exactement ce qui s'exécute. Avec le `.asm` optimisé ouvert à côté, rien n'est caché.

---

Précédent : [Réglages, profils et bancs d'essai](18-tuning-profiles-and-benchmarks.fr.md) · Haut : [Index](README.fr.md) · Suivant : [Au cœur de v32opt](20-inside-v32opt.fr.md)
