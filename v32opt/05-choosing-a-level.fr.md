[English](05-choosing-a-level.md) | [Español](05-choosing-a-level.es.md) | **Français**

# 5. Choisir un niveau

> **Parcours :** créateur de jeux. Il vous faut les outils du [chapitre 4](04-the-optimized-twin.fr.md) et v32sim (les chapitres 1 à 3 de la [série v32sim](../v32sim/README.fr.md) suffisent). Aucune lecture d'assembleur n'est nécessaire ; les encadrés marqués *pour les lecteurs d'assembleur* peuvent être sautés.

Les scripts générés optimisent en `-O3` sauf indication contraire, et le [chapitre 4](04-the-optimized-twin.fr.md) a montré que `-O3` ne donne pas toujours le plus petit jumeau. Ce chapitre mesure ce que chaque niveau fait à quatre jeux, en taille et en temps, et se termine par un tableau qui vous dit quel niveau essayer en premier. Il vous donne aussi un script qui fait les mêmes mesures pour votre propre jeu, pour que vous cessiez de deviner.

## Sommaire

- [Les niveaux en un tableau](#les-niveaux-en-un-tableau)
- [Deux choses à mesurer](#deux-choses-à-mesurer)
- [Un script qui mesure chaque niveau](#un-script-qui-mesure-chaque-niveau)
- [Quatre jeux, cinq compilations chacun](#quatre-jeux-cinq-compilations-chacun)
- [Ce que disent les chiffres](#ce-que-disent-les-chiffres)
- [La trame moyenne et la pire trame](#la-trame-moyenne-et-la-pire-trame)
- [La taille compte-t-elle ?](#la-taille-compte-t-elle-)
- [Quel niveau ?](#quel-niveau-)
- [Résumé](#résumé)

## Les niveaux en un tableau

Chaque niveau fait tout ce que fait le précédent, et davantage (le [chapitre 1](01-introduction.fr.md) en donne la version en une phrase ; la partie III montre les passes à l'œuvre) :

| Niveau | Ce qu'il ajoute | En une formule |
|---|---|---|
| `-O0` | rien | le défaut propre à v32opt : rien n'est optimisé |
| `-O1` | 17 passes à lucarne (peephole) : de petites réécritures locales de quelques instructions voisines | sûr et rapide |
| `-O2` | l'analyse de fonctions entières : valeurs communes calculées une seule fois, code mort supprimé, constantes repliées, pointeurs de cadre omis, variables gardées dans des registres | le choix habituel pour la sortie d'un compilateur |
| `-O3` | l'intégration en ligne des petites fonctions, et les transformations de boucles (inversion, déroulage, réduction de force, sortie du travail répété) | le plus rapide, et peut être plus gros |
| `-Os` | `-O3` sans les passes sur les boucles ni `peephole-repeat-imm` | aussi petit que possible, presque aussi rapide |

`-L lua` ajoute les passes qui connaissent l'environnement d'exécution de v32lua ; ce n'est pas un niveau, et les scripts de v32lua l'ajoutent toujours.

## Deux choses à mesurer

**La taille**, c'est le programme, le fichier `.vbin` que la console charge. Elle est facile à mesurer (`ls -l obj/*.vbin`) et c'est ce qu'a comparé le [chapitre 4](04-the-optimized-twin.fr.md).

**Le temps**, sur Vircon32, ce sont des cycles. Le CPU exécute une instruction par cycle et dispose de 250 000 cycles pour chaque trame, soixante trames par seconde. Un jeu qui a besoin de plus dans une trame la manque, et le joueur voit un à-coup. v32sim compte exactement les cycles de chaque trame, donc le temps que prend une compilation n'est pas une estimation :

```sh
$ v32sim -q -r --fast --seed=1 --fixed-clock --max-frames=2026 \
    --frame-stats=fs.csv --input='Start@20-21' bin/pong.v32 </dev/null
```

`--frame-stats` écrit une ligne CSV par trame, avec les cycles dans la deuxième colonne. `--input` appuie sur les boutons, trame par trame, pour que le jeu se joue vraiment (ici START à la 20e trame de la cartouche, ce qui lance un match à un joueur sans que personne ne touche la raquette) ; `--seed` et `--fixed-clock` rendent l'exécution identique à chaque fois. Sans entrées, vous mesureriez l'écran titre.

Deux nombres sortent du CSV : la **moyenne** des cycles par trame, qui dit combien de travail le jeu fait en général, et le **maximum**, la trame la plus chargée, qui dit à quel point il s'approche de la limite de 250 000.

## Un script qui mesure chaque niveau

[`examples/ch05-levels/levels.sh`](examples/ch05-levels/levels.sh) fait tout cela pour un jeu : il construit la cartouche simple et le jumeau à chaque niveau (`V32OPT_FLAGS=LEVEL ./Make.sh`), exécute chaque compilation dans v32sim avec les mêmes entrées, et affiche une ligne par compilation. Lancez-le dans le dossier du jeu, une fois que le compilateur a écrit `Make.sh` :

```text
$ cd pong-cc                                           # une copie de ../v32cc/examples/pong
$ v32cc pong.c -o obj/pong.asm --rom-xml obj/pong.xml
$ sh ../levels.sh pong 'Up@50-50,Start@60-60' 10655
plain      18972 bytes   mean   2538   max   5361   sig 3364446670
-O1        18320 bytes   mean   2499   max   5322   sig 3364446670
-O2        17988 bytes   mean   2398   max   5214   sig 3364446670
-O3        17412 bytes   mean   1738   max   3827   sig 3364446670
-Os        17248 bytes   mean   1766   max   3975   sig 3364446670
```

Les trois arguments sont le nom de la cartouche, les entrées (ici : UP à la trame 50 fait passer le menu du titre sur DEMO, START à la trame 60 lance un match entre deux joueurs contrôlés par l'ordinateur), et la dernière trame à mesurer, comptée depuis la mise sous tension (ce match de démonstration se termine vers la trame 10 655). Les 260 premières trames, celles du logo du BIOS, sont exclues des moyennes. Si votre v32sim a besoin qu'on lui dise où se trouve le BIOS, définissez d'abord `V32BIOS=/path/to/StandardBios.v32`.

La dernière colonne, `sig`, est une somme de contrôle de ce qu'a fait chaque exécution, trame par trame : combien de choses elle a dessinées, combien de pixels, combien de sons elle a lancés. Les cinq sont identiques, donc les cinq compilations ont joué le même match. Le [chapitre 6](06-is-it-still-my-game.fr.md) porte sur cette colonne ; pour l'instant, il suffit de savoir qu'une signature différente à un niveau donné est une raison de regarder de plus près avant d'utiliser ce niveau.

## Quatre jeux, cinq compilations chacun

Les trois Pong des séries de langages, et le scroller de la série v32cc, un jeu plus gros avec des couches qui défilent, des ennemis et des tirs. Chacun a été mesuré avec `levels.sh` et des entrées qui jouent un match ou un niveau entier :

| Jeu | Entrées | Trames |
|---|---|---|
| Pong en assembleur ([v32as](../v32as/examples/pong/)) | `Start@20-21` : un joueur, qui ne bouge jamais ; l'ordinateur gagne 7–0 | 261–2025 |
| Pong en Lua ([v32lua](../v32lua/examples/pong/)) | les mêmes | 261–2025 |
| Pong en C ([v32cc](../v32cc/examples/pong/README.fr.md)) | `Up@50-50,Start@60-60` : la démo, ordinateur contre ordinateur | 261–10655 |
| Scroller en C ([v32cc](../v32cc/examples/scroller/README.fr.md)) | `START@100-102,A@110-1500,RIGHT@150-400,UP@420-470,DOWN@500-540` : tirer en permanence, se déplacer | 261–1500 |

**Taille** (octets du `.vbin`) :

| Jeu | simple | `-O1` | `-O2` | `-O3` | `-Os` |
|---|---|---|---|---|---|
| Pong, assembleur | 4464 | 4460 | 4460 | 4468 | 4460 |
| Pong, Lua | 71380 | 66400 | 66168 | **67376** | 66364 |
| Pong, C | 18972 | 18320 | 17988 | 17412 | **17248** |
| Scroller, C | 28680 | 27976 | 27652 | 27320 | **26848** |

**Temps** (cycles par trame, moyenne / maximum) :

| Jeu | simple | `-O1` | `-O2` | `-O3` | `-Os` |
|---|---|---|---|---|---|
| Pong, assembleur | 834 / 1438 | 834 / 1438 | 834 / 1438 | 833 / 1316 | 834 / 1438 |
| Pong, Lua | 4406 / 5463 | 4141 / 5135 | 4064 / 5053 | 4049 / 5003 | 4064 / 5046 |
| Pong, C | 2538 / 5361 | 2499 / 5322 | 2398 / 5214 | **1738 / 3827** | 1766 / 3975 |
| Scroller, C | 12509 / 20739 | 11933 / 19839 | 11852 / 19741 | **10281 / 17604** | 10690 / 18200 |

Chaque compilation de chaque jeu avait la même signature que sa cartouche simple. (Les Pong en assembleur et en Lua ont aussi la même signature l'un que l'autre : ce sont des portages d'une même conception, qui dessinent les mêmes trames.)

Tout cela a été exécuté avec v32opt `20270101-release`, v32as `20270101-release`, v32cc `20270101-release`, v32lua `20270101-release` et v32sim `20270101-release`.

## Ce que disent les chiffres

**Pour le C, c'est `-O3` qui compte.** `-O1` et `-O2` retirent de 1 % à 6 % des cycles. `-O3` en retire 31 % pour Pong et 18 % pour le scroller. La différence tient avant tout à une passe, `inline`, qui colle les petites fonctions aux endroits qui les appellent. Un jeu en C appelle beaucoup de petites fonctions (dessiner ceci, lire cette manette, borner cette valeur), et sur Vircon32 chaque appel coûte un `call`, un `ret`, et le travail de mise en place et de démontage d'un cadre. Vous pouvez voir les passes à l'œuvre avec `-t`, qui affiche combien de changements chaque passe a faits ; pour le Pong en C :

```text
$ v32opt -O2 -t obj/pong.asm -o /tmp/p.asm | tail -1
total:209
$ v32opt -O3 -t obj/pong.asm -o /tmp/p.asm | grep -E 'inline|loop|total'
inline:82
loop-invert:12
total:333
```

**`-Os` est presque aussi rapide, et le plus petit.** Il garde l'intégration en ligne et abandonne les passes sur les boucles, et pour ces jeux ce n'est pas dans les boucles que le temps partait : `-Os` demande environ 2 % (Pong) à 4 % (scroller) de cycles de plus que `-O3`, et c'est la plus petite compilation de toutes.

**Pour Lua, `-O2` obtient déjà presque tout.** Les trois niveaux supérieurs sont à 0,4 % les uns des autres en cycles, et `-O3` donne le jumeau *le plus gros*, 1,2 Ko de plus que `-O2`. L'essentiel d'un programme v32lua est son environnement d'exécution (tables, chaînes, allocateur de mémoire), et la plupart des changements supplémentaires de `-O3` portent sur les boucles de cet environnement (`loop-invert:71` dans son `-t`, qui compte les instructions réécrites), des boucles que Pong exécute à peine. Un jeu Lua qui les sollicite beaucoup, en triant une grosse table à chaque trame par exemple, peut gagner davantage avec `-O3` ; mesurez-le.

**Pour l'assembleur écrit à la main, le niveau compte à peine.** Le Pong en assembleur a été écrit en tenant compte des coûts, et v32opt y trouve peu de choses. Le seul changement visible de `-O3` est dans la trame la plus chargée (1438 → 1316 cycles), grâce à la boucle qu'il a réécrite ([chapitre 4](04-the-optimized-twin.fr.md#pong-de-trois-façons)). C'est le résultat habituel pour un assembleur soigneusement écrit à la main, et le [chapitre 17](17-writing-assembly-for-the-optimizer.fr.md) explique comment écrire de l'assembleur que v32opt *peut* aider.

> [!NOTE]
> **Pour les lecteurs d'assembleur.** `inline` remplace un `call` vers une fonction assez courte (et non récursive) par le corps de la fonction. Ce qui la rend si rentable ici, c'est ce qui suit : une fois le corps placé dans l'appelant, la mise en place du cadre de l'appelé disparaît, `omit-frame-pointers` et les passes à lucarne nettoient les déplacements d'arguments, et `dce` supprime les fonctions appelées que plus personne n'appelle. C'est pourquoi les totaux de `-O3` et `-Os` grimpent de plus que le nombre d'intégrations. Le [chapitre 13](13-inlining-and-loops.fr.md#lintégration-en-ligne--inline) démonte un appel avant et après.

## La trame moyenne et la pire trame

La moyenne dit combien de travail fait le jeu ; le maximum dit s'il tient. Un jeu dont la moyenne est de 120 000 cycles mais dont la trame la plus chargée en demande 260 000 perd une trame de temps en temps, chaque fois que revient ce moment chargé : une explosion, un écran plein d'ennemis, le chargement d'un niveau.

L'optimiseur retire généralement une part semblable des deux, comme dans les lignes C ci-dessus (Pong : −31 % sur la moyenne, −29 % sur le maximum). Mais regardez les deux, et quand un jeu est proche de la limite, regardez d'abord le maximum : c'est la trame que le joueur remarquera. `--frame-stats` affiche dans son résumé un décompte `frames at 100%`, les trames qui ont manqué de cycles ([chapitre 13 de v32sim](../v32sim/13-performance.fr.md)) ; si un jumeau ramène ce décompte à zéro, ce niveau a corrigé un à-coup.

Aucun des quatre jeux présentés ici n'approche la limite : la trame la plus chargée du scroller utilise 8 % du budget, et celle de Pong 2 %. Pour eux, la réponse honnête est que n'importe quel niveau fera l'affaire, ce qui est bon à savoir aussi. Le niveau commence à compter quand la colonne `max` de votre propre jeu approche 250 000.

## La taille compte-t-elle ?

Moins qu'on pourrait le croire, sur cette console. Vircon32 n'a ni cache ni mémoire lente : une instruction coûte un cycle où qu'elle se trouve, donc un programme plus gros n'est pas plus lent du fait de sa taille, et la ROM du programme a de la place pour bien plus que n'importe lequel de ces jeux. Un jumeau `-O3` plus gros qui exécute moins de cycles est tout simplement le plus rapide.

La taille mérite d'être surveillée dans deux cas. Le premier, c'est quand vous mesurez et que les niveaux sont à égalité en cycles, comme pour Lua : la plus petite compilation est alors la meilleure, car l'autre ne gagne rien avec ses octets en plus. Le second, c'est quand la taille change beaucoup, ce que le [chapitre 9](09-reading-the-output.fr.md) montre comment examiner : un `-O3` étonnamment gros signifie généralement des boucles déroulées, et une compilation étonnamment petite, à n'importe quel niveau, peut signifier que v32opt a supprimé du code qu'il croyait jamais atteint, ce qui mérite un test dans v32sim ([chapitre 7](07-when-something-breaks.fr.md)).

## Quel niveau ?

| Votre jeu est | Essayez d'abord | Ensuite |
|---|---|---|
| en C, compilé par v32cc ou le `compile` d'origine | `-O3` (le défaut) | `-Os` si vous le voulez plus petit et que les cycles changent à peine |
| en Lua, compilé par v32lua | `-O2` (`V32OPT_FLAGS=-O2`) | `-O3` seulement si `levels.sh` montre qu'il économise des cycles dans *votre* jeu |
| en assembleur écrit à la main | `-O1` ou rien | mesurez : les gains sont faibles, et le risque est plus élevé avec des astuces écrites à la main ([chapitre 7](07-when-something-breaks.fr.md)) |
| n'importe lequel, et quelque chose cloche dans le jumeau | `-O1` | puis les niveaux supérieurs, un par un ([chapitre 7](07-when-something-breaks.fr.md)) |
| n'importe lequel, et vous voulez seulement la plus petite cartouche | `-Os` | |

Et la règle qui accompagne chaque ligne du tableau : **mesurez votre propre jeu.** Ces quatre jeux sont petits et n'ont pas été écrits pour mettre l'optimiseur à l'épreuve. `levels.sh`, avec un script d'entrées qui joue à votre jeu pendant une minute, prend moins de temps à exécuter que ce chapitre à lire, et il vous renseigne sur le programme que vous allez livrer.

> [!TIP]
> Pour que `levels.sh` ait un sens, les entrées doivent atteindre la partie du jeu qui travaille le plus : lancer la partie, arriver au niveau chargé, tirer. L'option `--screenshot-at` de v32sim ([la série v32sim](../v32sim/README.fr.md)) vous permet de vérifier que le script est bien arrivé là où vous le vouliez.

## Résumé

- Un niveau est un ensemble de passes : `-O1` les passes à lucarne, `-O2` ajoute l'analyse de fonctions entières, `-O3` ajoute l'intégration en ligne et les passes sur les boucles, `-Os` est `-O3` sans les passes sur les boucles.
- Mesurez la taille avec le `.vbin` et le temps avec `--frame-stats` de v32sim et des entrées scriptées par `--input` : la moyenne des cycles par trame, et la trame la plus chargée.
- `levels.sh` construit et mesure chaque niveau en une commande ; la colonne `sig` indique si chaque compilation a fait la même chose.
- Dans ces jeux : pour le C, `-O3` a économisé 18 à 31 % des cycles et `-Os` presque autant avec la plus petite taille ; pour Lua, `-O2` a obtenu presque tout et `-O3` n'a fait qu'ajouter de la taille ; pour l'assembleur écrit à la main, presque rien n'a changé.
- Sur Vircon32, un programme plus gros n'est pas un programme plus lent ; choisissez d'après les cycles, et d'après la taille seulement en cas d'égalité.

| Vous voulez | Faites |
|---|---|
| construire et mesurer chaque niveau | `sh levels.sh NAME 'INPUT' LASTFRAME` dans le dossier du jeu |
| un niveau, une exécution | `V32OPT_FLAGS=-O2 ./Make.sh`, puis `v32sim -q -r --fast --frame-stats=fs.csv --input='...' bin/NAMEOpt.v32` |
| combien de changements chaque passe a faits | `v32opt -O3 -t obj/NAME.asm -o /tmp/x.asm` |
| les trames qui ont manqué de cycles | `frames at 100%` dans le résumé de `--frame-stats` |

Précédent : [Le jumeau optimisé](04-the-optimized-twin.fr.md) · Haut : [Index](README.fr.md) · Suivant : [Est-ce encore mon jeu ?](06-is-it-still-my-game.fr.md)
