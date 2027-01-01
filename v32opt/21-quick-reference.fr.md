[English](21-quick-reference.md) | [Español](21-quick-reference.es.md) | **Français**

# 21. Aide-mémoire

> **Parcours :** tout le monde. Rien à lire avant ; chaque ligne renvoie au chapitre qui l'explique. Écrit pour v32opt `20270101-release` : `v32opt --help` et `man v32opt` font foi pour la version que vous avez.

## Sommaire

- [Le lancer](#le-lancer)
- [Niveaux](#niveaux)
- [Passes](#passes)
- [Options](#options)
- [Les scripts de compilation générés](#les-scripts-de-compilation-générés)
- [Indications](#indications)
- [Code de sortie](#code-de-sortie)
- [Les scripts de cette série](#les-scripts-de-cette-série)

## Le lancer

```sh
v32opt IN.asm [-o OUT.asm] [OPTIONS]
```

Sans `-o`, la sortie est `INOpt.asm` à côté de l'entrée. Sans niveau, rien n'est optimisé (`-O0`) : la sortie est l'entrée, retranscrite. [Chapitre 3](03-first-optimization.fr.md).

v32opt lit ce seul fichier. Il ne développe pas les macros et n'ouvre pas les fichiers `%include` : depuis `20261218-dev`, un appel de macro est du code inconnu qui peut lire et modifier n'importe quel registre. Développez d'abord le fichier (`v32as -E -P --keep-locals -c IN.asm -o INPre.asm`) pour qu'il en voie l'intérieur ([chapitre 17](17-writing-assembly-for-the-optimizer.fr.md#macros-et-fichiers-dinclusion)).

## Niveaux

| Niveau | Ajoute | Chapitre |
|---|---|---|
| `-O0` | rien (la valeur par défaut) | [3](03-first-optimization.fr.md) |
| `-O1` | les dix-sept passes à lucarne, un tour à la fois jusqu'à ce que plus rien ne change | [10](10-the-peephole-passes.fr.md) |
| `-O2` | `-O1` + `cse`, `dce`, `constant-folding`, `omit-frame-pointers`, `promote-regs`, `promote-leaf`, `promote-loops` (et `lua-loop-var` avec `-L lua`) | [11](11-whole-function-analysis.fr.md), [12](12-registers-instead-of-memory.fr.md) |
| `-O3` | `-O2` + `inline`, `loop-invert`, `loop-unroll`, `loop-index`, `loop-strength`, `loop-unroll-partial`, `loop-hoist`, `peephole-repeat-imm` (et `lua-loop-version` avec `-L lua`) | [13](13-inlining-and-loops.fr.md), [8](08-your-language.fr.md) |
| `-Os` | `-O3` sans les passes de boucles, `lua-loop-version` ni `peephole-repeat-imm` | [5](05-choosing-a-level.fr.md), [13](13-inlining-and-loops.fr.md) |

Lequel utiliser : [chapitre 5](05-choosing-a-level.fr.md#quel-niveau-). En bref, `-O3` pour les jeux compilés en C et C++, `-O2` pour Lua, `-Os` quand la taille compte, et mesurez votre propre jeu.

## Passes

Chaque passe peut être activée (`-fNAME`) ou désactivée (`-fno-NAME`) en plus d'un niveau, donc `-O3 -fno-inline` est `-O3` sans intégration en ligne. Le décompte d'une passe dans `-t` est dans sa propre unité : des instructions pour la plupart, des appels pour `inline`, des fonctions pour `dce`, des boucles pour les passes de boucles.

| Passe | Niveau | Ce qu'elle fait, en une ligne | Chapitre |
|---|---|---|---|
| `peephole-pairs` | `-O1` | supprime une instruction qu'une voisine rend inutile | [10](10-the-peephole-passes.fr.md) |
| `peephole-algebra` | `-O1` | supprime les instructions qui ne font rien ; une multiplication par 2 devient une addition | [10](10-the-peephole-passes.fr.md) |
| `peephole-reduce` | `-O1` | les multiplications et divisions par 0, 1 et 2 | [10](10-the-peephole-passes.fr.md) |
| `peephole-shifts` | `-O1` | la même chose pour les décalages | [10](10-the-peephole-passes.fr.md) |
| `peephole-immediates` | `-O1` | combine les additions et soustractions de constantes sur un même registre | [10](10-the-peephole-passes.fr.md) |
| `peephole-immediate-prop` | `-O1` | replie un `mov` de constante dans l'arithmétique qui suit | [10](10-the-peephole-passes.fr.md) |
| `peephole-movs` | `-O1` | supprime un déplacement dont la destination contient déjà le résultat | [10](10-the-peephole-passes.fr.md) |
| `peephole-loads` | `-O1` | traite deux chargements du même mot | [10](10-the-peephole-passes.fr.md) |
| `peephole-forwarding` | `-O1` | remplace le chargement d'un mot qui vient d'être stocké par une copie du registre qui l'a stocké | [10](10-the-peephole-passes.fr.md) |
| `peephole-dead-stores` | `-O1` | supprime un stockage écrasé avant que quoi que ce soit ne le lise | [10](10-the-peephole-passes.fr.md) |
| `peephole-compiler-myopia` | `-O1` | supprime un tel chargement quand il retourne dans le registre qui a stocké le mot | [10](10-the-peephole-passes.fr.md) |
| `peephole-jumps` | `-O1` | quatre nettoyages de sauts, comme un saut vers la ligne suivante | [10](10-the-peephole-passes.fr.md) |
| `peephole-jmp-chain` | `-O1` | envoie un saut vers un saut directement à la cible finale | [10](10-the-peephole-passes.fr.md) |
| `peephole-zero-test` | `-O1` | retire une comparaison à 0 avant `jt`/`jf`, qui testent déjà par rapport à zéro | [10](10-the-peephole-passes.fr.md) |
| `peephole-dead-regs` | `-O1` | supprime l'écriture d'un registre qui n'est plus jamais lu | [10](10-the-peephole-passes.fr.md) |
| `peephole-copies` | `-O1` | supprime une copie de registre en utilisant le registre d'origine à la place | [10](10-the-peephole-passes.fr.md) |
| `peephole-abs` | `-O1` | une valeur absolue écrite sous forme de comparaison, branchement et négation devient `iabs` | [10](10-the-peephole-passes.fr.md) |
| `peephole-lua-checks` | `-O1`, `-L lua` | supprime les vérifications de type que le code de v32lua a déjà faites | [8](08-your-language.fr.md) |
| `cse` | `-O2` | donne à un calcul fait deux fois sur les mêmes valeurs le résultat du premier | [11](11-whole-function-analysis.fr.md) |
| `dce` | `-O2` | supprime le code que rien n'atteint, et les fonctions que personne n'appelle | [11](11-whole-function-analysis.fr.md) |
| `constant-folding` | `-O2` | calcule les valeurs connues au moment de l'optimisation, sur toute une fonction | [11](11-whole-function-analysis.fr.md) |
| `omit-frame-pointers` | `-O2` | supprime la mise en place de `BP` des fonctions qui n'en ont pas besoin, et réduit les cadres | [11](11-whole-function-analysis.fr.md) |
| `promote-regs` | `-O2` | garde un mot du cadre dans un registre sur une portion sans appels | [12](12-registers-instead-of-memory.fr.md) |
| `promote-leaf` | `-O2` | la même chose pour une fonction entière qui n'appelle rien | [12](12-registers-instead-of-memory.fr.md) |
| `promote-loops` | `-O2` | la même chose pour une boucle : un chargement avant, un stockage après | [12](12-registers-instead-of-memory.fr.md) |
| `promote-loops-calls` | avec `promote-loops` | permet à `promote-loops` de prendre des boucles avec appels quand des listes `clobbers=` disent quels registres survivent | [12](12-registers-instead-of-memory.fr.md) |
| `lua-loop-var` | `-O2`, `-L lua` | garde les variables des `for` numériques de v32lua dans des registres | [8](08-your-language.fr.md) |
| `lua-loop-version` | `-O3`, `-L lua` | copie une boucle sur des tables globales : leurs vérifications de table (et, avec `--int`, le test de bornes d'une boucle à compteur) faites une fois, avant elle | [8](08-your-language.fr.md) |
| `inline` | `-O3` | colle une petite fonction aux endroits qui l'appellent | [13](13-inlining-and-loops.fr.md) |
| `loop-invert` | `-O3` | copie le test d'une boucle en bas : un saut de moins par tour | [13](13-inlining-and-loops.fr.md) |
| `loop-unroll` | `-O3` | supprime une boucle de peu de tours connus en copiant son corps | [13](13-inlining-and-loops.fr.md) |
| `loop-index` | `-O3` | fait du compteur l'adresse quand le corps utilise `base + i` | [13](13-inlining-and-loops.fr.md) |
| `loop-strength` | `-O3` | un pointeur et son pas au lieu de `base + i` | [13](13-inlining-and-loops.fr.md) |
| `loop-unroll-partial` | `-O3` | fait tourner une boucle de longueur inconnue quatre tours à la fois, le reste dans la boucle d'origine | [13](13-inlining-and-loops.fr.md) |
| `loop-hoist` | `-O3` | calcule une fois, devant une boucle, ce qui est identique à chaque tour | [13](13-inlining-and-loops.fr.md) |
| `peephole-repeat-imm` | `-O3` | supprime un `mov` d'une constante dans un registre qui la contient déjà | [13](13-inlining-and-loops.fr.md) |

Deux autres options ressemblent à des passes mais contrôlent l'usage des indications `clobbers=` : `clobbers-hints` (activée : lire les listes) et `clobbers-strict` (désactivée ; activée sous `-L lua` : les promotions d'une fonction restent dans sa propre liste). Voir [Indications](#indications).

## Options

**Sortie et langage**

| Option | Effet | Chapitre |
|---|---|---|
| `-o FILE` | le fichier de sortie (par défaut `INOpt.asm`) | [3](03-first-optimization.fr.md) |
| `-L c`, `-L lua` (`--langmode`) | le langage de l'entrée ; `lua` ajoute les passes pour l'environnement d'exécution de v32lua (les scripts générés l'ajoutent, et un en-tête `lang=lua` dit la même chose) | [8](08-your-language.fr.md) |
| `--abi auto\|stock\|caller-save` | la convention d'appel ; `auto` (par défaut) prend l'en-tête `;@hints` de l'entrée, sinon celle du compilateur d'origine | [8](08-your-language.fr.md) |
| `-V`, `--version` | la version | [2](02-installing.fr.md) |
| `-h`, `--help` | les options | [2](02-installing.fr.md) |

**Voir ce qu'il a fait**

| Option | Effet | Chapitre |
|---|---|---|
| `-v` | des statistiques par tour et par passe, la vérification des clobbers, le total | [3](03-first-optimization.fr.md), [9](09-reading-the-output.fr.md) |
| `-t` | seulement des lignes `pass:count` et `total:N` (de l'exécution dont la sortie est écrite) | [9](09-reading-the-output.fr.md) |
| `-d` | chaque changement dans la sortie sous la forme `; [DEBUG pass] old line` ; s'assemble en le même programme | [9](09-reading-the-output.fr.md) |
| `--dot FILE` | le graphe de flot de contrôle, pour Graphviz | [11](11-whole-function-analysis.fr.md) |
| `--trigger-max=N` | ne faire que les N premiers changements, dans l'ordre où ils sont faits (passe après passe) ; pour la dichotomie | [7](07-when-something-breaks.fr.md) |

**Informations de débogage**

| Option | Effet |
|---|---|
| `-g` | garder les marqueurs `;@src FILE:LINE`, déplacés avec leur code (par défaut quand l'entrée en contient) |
| `-g0`, `--strip-src` | les supprimer |
| `--check-src` | vérifier les marqueurs après coup ; code de sortie 3 en cas de problème |
| `--check-vars` | vérifier les enregistrements `;@var` après coup ; code de sortie 3 en cas de problème |

**Limites** (`-fNAME=N` ; valeurs par défaut entre crochets)

| Option | Limite | Chapitre |
|---|---|---|
| `-finline-max=N` | [8] le plus long corps intégré, de 0 à 32 | [13](13-inlining-and-loops.fr.md) |
| `-finline-call-limit=N` | [-1, aucune] combien d'appels sont intégrés, dans l'ordre du fichier | [13](13-inlining-and-loops.fr.md) |
| `-finline-exclude=F,G` | des fonctions (étiquettes) jamais intégrées | [7](07-when-something-breaks.fr.md) |
| `-floop-unroll-max-trips=N` | [16] le plus grand nombre de tours déroulés entièrement | [13](13-inlining-and-loops.fr.md) |
| `-floop-unroll-max-size=N` | [96] le plus grand nombre d'instructions d'une boucle entièrement déroulée | [13](13-inlining-and-loops.fr.md) |
| `-floop-unroll-partial-factor=N` | [0 : 4, ou 2 pour un gros corps] copies par tour, de 2 à 8 | [13](13-inlining-and-loops.fr.md) |
| `-floop-unroll-partial-max-body=N` | [24] le plus gros corps déroulé partiellement | [13](13-inlining-and-loops.fr.md) |
| `-floop-unroll-partial-big-body=N` | [12] au-delà, le facteur automatique est 2 | [13](13-inlining-and-loops.fr.md) |
| `-floop-unroll-partial-min-body=N` | [1] le plus petit corps déroulé partiellement | [13](13-inlining-and-loops.fr.md) |
| `-floop-invert-max-test=N` | [8] le plus long test copié | [13](13-inlining-and-loops.fr.md) |
| `-fmax-passes=N` | [1000] le nombre de tours avant que v32opt arrête de chercher | [10](10-the-peephole-passes.fr.md) |
| `-fno-resolve-defines` | traiter les noms `%define` comme inconnus au lieu d'utiliser leur valeur | |

**Profils et indications**

| Option | Effet |
|---|---|
| `--profile FILE` | un profil par ligne (`scripts/v32prof.py`) : les boucles chaudes sont davantage déroulées, les froides pas du tout |
| `-fprofile-hot=PCT`, `-fprofile-cold=PCT` | où commencent le chaud et le froid |
| `-fno-clobbers-hints` | ignorer toutes les listes `clobbers=` |
| `-fclobbers-strict` | les promotions restent dans la propre liste de chaque fonction |
| `--clobbers-ignore=F,G` | ignorer les listes de ces fonctions (ce qu'ajoute v32opt quand il se relance lui-même) |
| `-fint-assume-no-tag-wrap` | (`-L lua`, sortie de `v32lua --int` ; désactivée à tous les niveaux) l'arithmétique entière ne déborde jamais vers les valeurs encapsulées, donc davantage de vérifications de nombres disparaissent ([8](08-your-language.fr.md#lua-en-mode-entier---int)) |

## Les scripts de compilation générés

Les `Make.sh`, `Make.bat` et (avec `--build-scripts=make`) `Makefile` qu'écrivent v32as, v32cc, v32lua et v32c++ construisent la cartouche brute `bin/NAME.v32` et le jumeau optimisé `bin/NAMEOpt.v32`. Trois variables d'environnement contrôlent le jumeau ([chapitre 4](04-the-optimized-twin.fr.md) ; un Makefile les accepte aussi sur la ligne de commande de `make`) :

| Variable | Par défaut | Effet |
|---|---|---|
| `V32OPT_FLAGS` | `-O3` | les options de v32opt ; remplace la valeur par défaut, donc donnez aussi le niveau (les scripts de v32lua ajoutent toujours `-L lua`) |
| `V32OPT` | `v32opt` | quel v32opt lancer |
| `NO_OPT` | non définie | définie : pas de jumeau |

```sh
V32OPT_FLAGS="-O3 -fno-inline" ./Make.sh
```

Un optimiseur absent ou en échec ne coûte jamais la cartouche brute ; les messages sont les mêmes partout :

```text
note: v32opt not used -- skipping the optimized (Opt) build
warning: the source did not preprocess -- skipping the optimized (Opt) build      (v32as only)
warning: v32opt failed -- skipping the optimized (Opt) build
warning: the optimized code did not assemble -- skipping the optimized (Opt) build
warning: the optimized cartridge was not packed
```

Les fichiers générés sont réécrits à chaque compilation (v32as : à chaque exécution avec `--build-scripts`), donc gardez un réglage dans un script ou un Makefile à vous ([chapitre 7](07-when-something-breaks.fr.md#garder-une-passe-désactivée-dans-votre-compilation)).

## Indications

Les commentaires qui commencent par `;@` disent à v32opt ce que sait le compilateur. L'assembleur les ignore. La liste complète, avec ce que chacune permet, est le `doc/hints.md` de v32opt ; le [chapitre 8](08-your-language.fr.md) dit quel compilateur écrit lesquelles.

| Indication | Dit | Écrite par |
|---|---|---|
| `;@hints 1 abi=caller-save` | la première ligne : aucun registre ne survit à un appel (la convention de v32cc et de v32lua) | v32cc `-O1`, v32lua |
| `;@hints 1 ... lang=lua` | le fichier est une sortie de v32lua (comme `-L lua`) | v32lua |
| `;@hints 1 ... num=int` | les nombres sont des entiers 32 bits (`v32lua --int`) : vérifications de nombres entiers et constantes de boucle | v32lua 20270101-release |
| `;@fn F leaf` | `F` n'appelle rien (enregistré ; aucune passe ne l'utilise encore) | v32cc `-O1` |
| `;@fn F escapes=none\|-2,+3..+4\|all` | quels mots du cadre un pointeur peut atteindre | v32cc `-O1`, v32lua |
| `;@fn F clobbers=R0-R2` | les registres qu'un appel de `F` peut modifier, y compris par les fonctions qu'elle appelle ; v32opt garde les listes exactes | v32cc `-O1`, v32lua |
| `;@fn F returns=N` | `F` renvoie au plus N valeurs ; `returns=0` : rien dans `R0` | v32cc `-O1` (`void`), v32lua |
| `;@fn F inline\|alwaysinline\|noinline` | la limite de l'intégration en ligne pour `F`, ou jamais | v32cc (`inline`, attributs) |
| `;@fn F hot\|cold` | intégrer davantage ou jamais ; chaque boucle de `F` compte comme chaude ou froide | v32cc (attributs) |
| `;@fn F nonzero` | `R0` ne vaut jamais 0 après un appel (avec `-L lua`) | v32lua |
| `;@stackargs` | sur un `call Rn` ou le `push BP` d'une fonction : arguments sur la pile, aucun registre de l'appelant n'est lu | v32cc 20270101-release |
| `;@loop unroll=N\|unroll=full\|nounroll\|hot\|cold` | avant une boucle : comment les passes de boucles la traitent | v32cc `#pragma unroll`, `#pragma v32cc loop` |
| `;@loop kind=for ...` | une boucle `for` numérique, son compteur, sa limite et son pas | v32lua |
| `;@cold` | avant une étiquette : du code rarement exécuté ; la promotion peut fonctionner à travers ses appels | v32lua |
| `;@v` | après une instruction : un accès `volatile`, laissé tel quel | v32cc |
| `;@src FILE:LINE`, `;@var`, `;@scope` | lignes de source et variables pour les débogueurs (`-g`) | v32cc `-g`, v32lua `-g` |

Une indication est une promesse : une indication fausse rend le jumeau faux. N'en écrivez à la main que pour du code que vous avez lu ([chapitre 12](12-registers-instead-of-memory.fr.md)).

## Code de sortie

| Code | Signification |
|---|---|
| 0 | la sortie a été écrite |
| 1 | un problème d'utilisation : aucune entrée ou plus d'une, une option inconnue ou mal formée, une entrée illisible ou une sortie impossible à écrire |
| 3 | `--check-src` ou `--check-vars` a trouvé un problème ; la sortie a été écrite |
| 4 | erreur interne : du code ou des données de v32lua situés après son étiquette de fin auraient été déplacés ; aucune sortie n'est écrite |

## Les scripts de cette série

| Script | Effet | Chapitre |
|---|---|---|
| [`levels.sh`](examples/ch05-levels/levels.sh) `NAME 'INPUT' LAST [LEVELS]` | construit et mesure chaque niveau d'un jeu : octets, cycles moyens et max, signature | [5](05-choosing-a-level.fr.md) |
| [`compare.sh`](examples/ch06-compare/compare.sh) `PLAIN.v32 TWIN.v32 FRAMES` | deux cartouches dessinent-elles les mêmes trames ? | [6](06-is-it-still-my-game.fr.md) |
| [`try.sh`](examples/ch07-breaks/try.sh) `NAME 'OPTIONS'` | construit un jumeau et le compare avec la cartouche brute | [7](07-when-something-breaks.fr.md) |
| [`findpass.sh`](examples/ch07-breaks/findpass.sh) `NAME LEVEL` | quelle passe, ou famille de passes, fait la différence | [7](07-when-something-breaks.fr.md) |
| [`findstep.sh`](examples/ch07-breaks/findstep.sh) `NAME 'OPTIONS'` | quel changement unique fait la différence (dichotomie sur `--trigger-max`) | [7](07-when-something-breaks.fr.md) |
| [`extra.sh`](examples/ch09-reading/extra.sh) `CART.v32...` | les cycles de la trame la plus chargée moins ceux de la trame précédente | [9](09-reading-the-output.fr.md) |
| [`fngraph.sh`](examples/ch11-wholefn/fngraph.sh) `IN.asm FUNCTION [OPTIONS]` | le graphe de flot de contrôle d'une fonction | [11](11-whole-function-analysis.fr.md) |
| [`lab.sh`](examples/ch14-partner/lab.sh) `[-p] FILE.asm [OPTIONS]` | construit un programme de travaux pratiques, vérifie ses résultats et ses objectifs, compte les cycles et les mots (`-p` : par ligne) | [14](14-the-optimizer-as-a-lab-partner.fr.md) |
| [`steps.sh`](examples/ch14-partner/steps.sh) `[-q] FILE.asm OPTIONS` | les changements de v32opt un à un, avec `--trigger-max` | [14](14-the-optimizer-as-a-lab-partner.fr.md) |
| [`check.sh`](examples/ch15-labs/check.sh) | lance chaque TP et chaque corrigé du chapitre 15 | [15](15-labs.fr.md) |
| [`check.sh`](examples/ch16-hints/check.sh) | construit les variantes d'indications et les compare aux chiffres du chapitre 16 | [16](16-what-compilers-tell-the-optimizer.fr.md) |
| [`check.sh`](examples/ch17-shapes/check.sh) | la même chose pour le chapitre 17, cartouche mixte comprise | [17](17-writing-assembly-for-the-optimizer.fr.md) |
| [`mixed.sh`](examples/ch17-shapes/mixed.sh) | une cartouche C et assembleur, optimisée fichier objet par fichier objet, mesurée et comparée | [17](17-writing-assembly-for-the-optimizer.fr.md#mélanger-avec-du-code-compilé) |
| [`check.sh`](examples/ch18-tuning/check.sh) | la même chose pour le chapitre 18 | [18](18-tuning-profiles-and-benchmarks.fr.md) |
| [`check.sh`](examples/ch19-debug/check.sh) | la même chose pour le chapitre 19, sessions de débogage comprises | [19](19-debugging-optimized-code.fr.md) |
| [`bisect.sh`](examples/ch20-inside/bisect.sh) `PROGRAM.c [LEVEL]` | le premier changement qui fait échouer un programme du banc différentiel | [20](20-inside-v32opt.fr.md#traquer-une-mauvaise-compilation) |
| [`hunt.sh`](examples/ch20-inside/hunt.sh) | la traque de mauvaise compilation du chapitre 20, d'un bogue introduit exprès à une ligne (`check.sh` la vérifie) | [20](20-inside-v32opt.fr.md#traquer-une-mauvaise-compilation) |

Définissez d'abord `V32BIOS=/path/to/StandardBios.v32` si votre v32sim a besoin qu'on lui dise où se trouve le BIOS.

Précédent : [Au cœur de v32opt](20-inside-v32opt.fr.md) · Haut : [Index](README.fr.md)
