[English](08-your-language.md) | [Español](08-your-language.es.md) | **Français**

# 8. Votre langage et v32opt

> **Parcours :** créateur de jeux. Il vous faut les outils du [chapitre 4](04-the-optimized-twin.fr.md) pour votre langage, et v32sim pour mesurer. Aucune lecture d'assembleur n'est nécessaire ; les encadrés marqués *pour les lecteurs d'assembleur* peuvent être sautés.

v32opt ne voit jamais votre C, votre C++ ni votre Lua. Il lit l'assembleur que votre compilateur a écrit, et ce qu'il peut faire dépend de ce que cet assembleur lui dit. Certains compilateurs en disent beaucoup : quels registres un appel peut modifier, quelles fonctions sont petites, quelle boucle compte quoi. D'autres ne disent rien, et l'optimiseur doit supposer le pire. Ce chapitre passe en revue les façons d'écrire un programme Vircon32 (le C avec le compilateur d'origine ou avec v32cc, le C++ avec v32c++, Lua avec v32lua, l'assembleur à la main) et montre, mesures à l'appui, ce que chacune obtient de l'optimiseur et comment lui en donner davantage. Il se termine par le seul type de programme sur lequel l'optimiseur ne peut pas travailler : une cartouche démontée par un désassembleur.

## Sommaire

- [Ce que le compilateur dit à l'optimiseur](#ce-que-le-compilateur-dit-à-loptimiseur)
- [Le C avec le compilateur d'origine](#le-c-avec-le-compilateur-dorigine)
- [Le C avec v32cc, et son `-O1`](#le-c-avec-v32cc-et-son--o1)
- [Le C++ avec v32c++](#le-c-avec-v32c)
- [Lua avec v32lua](#lua-avec-v32lua)
- [L'assembleur à la main](#lassembleur-à-la-main)
- [Pas une cartouche désassemblée](#pas-une-cartouche-désassemblée)
- [Résumé](#résumé)

## Ce que le compilateur dit à l'optimiseur

Tout compilateur écrit de l'assembleur, et l'assembleur a des commentaires. Les compilateurs des v32tools utilisent des commentaires qui commencent par `;@`, appelés **indications** (*hints*), pour dire à v32opt ce qu'ils savent de leur propre sortie. Vous n'avez pas besoin de les lire ; vous avez besoin de savoir si votre compilation en contient, car ce sont elles qui décident de ce que l'optimiseur a le droit de faire. La première ligne de l'assembleur le dit :

```sh
$ head -1 obj/game.asm
;@hints 1 abi=caller-save
```

L'indication la plus importante est celle-ci, la **convention d'appel** (`abi`) : la règle qui dit quels registres une fonction peut modifier. Elle décide si l'optimiseur peut donner un registre propre aux variables d'une fonction sans ajouter d'instructions pour le sauvegarder et le restaurer.

| Votre compilation | En-tête | Ce qu'elle dit d'autre | Ce que v32opt suppose |
|---|---|---|---|
| C, `compile` d'origine | aucun | rien | les règles du compilateur d'origine : une fonction sauvegarde chaque registre qu'elle modifie |
| C, v32cc | aucun | rien (sans `-O1`) | la même chose |
| C, v32cc `-O1` | `;@hints 1 abi=caller-save` | pour chaque fonction : appelle-t-elle d'autres fonctions (`leaf`), les adresses de ses variables en sortent-elles (`escapes`), quels registres un appel à elle modifie (`clobbers`), ne renvoie-t-elle rien (`returns=0`), `inline`/`noinline` ; les boucles marquées `#pragma unroll` | un appel peut modifier n'importe quel registre |
| C++, v32c++ | ce qu'écrit son compilateur C | avec `--compiler=v32cc --compiler-opt=-O1`, la même chose que v32cc `-O1` ([plus bas](#le-c-avec-v32c)) | comme pour ce compilateur |
| Lua, v32lua | `;@hints 1 abi=caller-save lang=lua` | pour chaque fonction : escapes, combien de valeurs elle renvoie, quels registres modifie chaque routine de l'environnement d'exécution (`clobbers`) ; les boucles `for` numériques ; le code rarement exécuté (`;@cold`) | un appel peut modifier n'importe quel registre, et les passes Lua sont actives |
| assembleur, à la main | aucun, sauf si vous en écrivez un | ce que vous écrivez ([chapitre 16](16-what-compilers-tell-the-optimizer.fr.md#écrire-des-indications-à-la-main)) | les règles d'origine |
| v32cc (ou v32c++ par son intermédiaire) avec `-g` | | d'où vient chaque instruction (`;@src FILE:LINE`) | sert au débogage, pas à la vitesse ([chapitre 19](19-debugging-optimized-code.fr.md)) |

v32opt lit lui-même l'en-tête (`--abi auto`, le défaut, dans son `--help`), et avec `-v` il dit ce qu'il a trouvé : `Compiler hints found (calling convention: caller-save).`

La suite du chapitre mesure ce que signifie ce tableau, avec deux programmes.

- [`examples/ch08-languages/work.c`](examples/ch08-languages/work.c) est le `busy.c` du chapitre 6 réduit pour que le compilateur d'origine le compile aussi : le O traverse l'écran, et toutes les 30 trames il exécute en plus un calcul de 3000 tours qui appelle une petite fonction à chaque tour. La trame qui contient le calcul est la plus lente, donc le **plus grand** nombre de cycles par trame est la durée du calcul. [`cycles.sh`](examples/ch08-languages/cycles.sh) exécute des cartouches pendant 1200 trames et affiche la moyenne et le plus grand nombre de cycles par trame, avec la signature du chapitre 5 (la même signature signifie les mêmes trames).
- Pong, dans chaque série de langage, mesuré avec le `levels.sh` du [chapitre 5](05-choosing-a-level.fr.md#un-script-qui-mesure-chaque-niveau).

Chaque compilation de ce chapitre avait la même signature que sa cartouche simple.

## Le C avec le compilateur d'origine

Les DevTools officiels de Vircon32 compilent le C avec `compile`, et il n'y a pas de script généré qui inclurait un jumeau. Ajouter le jumeau à votre propre compilation tient en quatre commandes : optimiser l'assembleur, l'assembler, et l'empaqueter avec une copie de votre XML qui désigne le programme optimisé. [`stockbuild.sh`](examples/ch08-languages/stockbuild.sh) le fait pour un programme d'un seul fichier, les deux cartouches, avec les conventions du chapitre 4 (`-O3` sauf si vous donnez d'autres options, `NO_OPT=1` pour sauter le jumeau, un jumeau raté n'est qu'un avertissement) :

```sh
$ cd examples/ch08-languages
$ sh stockbuild.sh work
$ sh cycles.sh bin/work.v32 bin/workOpt.v32
bin/work.v32           mean   2893   max  84134   sig 2983849045
bin/workOpt.v32        mean   2547   max  75085   sig 2983849045
```

Le programme du jumeau fait 860 octets au lieu de 1232, et le calcul est 11 % plus rapide. C'est le moins que l'optimiseur obtienne de toutes les compilations C ci-dessous, et la raison en est que la sortie du compilateur d'origine ne dit rien d'elle-même, si bien que v32opt doit garder ses règles :

> [!NOTE]
> **Pour les lecteurs d'assembleur.** Le compilateur d'origine sauvegarde chaque registre qu'une fonction utilise, donc `mix()` commence par `push R1` et se termine par `pop R1`. `inline` ne colle pas une fonction qui empile et dépile (`-d` dit : `Skipped __function_mix: modifies SP/BP`), donc les 3000 tours font toujours un `call`. Et le compteur de boucle `i` reste en mémoire : les passes promote auraient besoin d'un registre que la fonction sauvegarde déjà. Ce que `-O3` a fait ici, c'est coller quelques toutes petites fonctions de bibliothèque (celles qui n'empilent rien), supprimer celles qui n'étaient plus appelées, simplifier des déplacements et réécrire les tests des boucles.

Le compilateur d'origine a ses propres petites incohérences avec ses règles (le fichier `ISSUES` de v32opt en décrit une). v32opt ne les aggrave jamais, mais il ne peut pas les réparer.

## Le C avec v32cc, et son `-O1`

v32cc écrit d'emblée du code avec moins d'instructions, et son script généré construit le jumeau. Le même programme :

```sh
$ v32cc work.c -o obj/work.asm --rom-xml obj/work.xml
$ ./Make.sh
$ sh cycles.sh bin/work.v32 bin/workOpt.v32
bin/work.v32           mean   2492   max  72129   sig 2983849045
bin/workOpt.v32        mean   1752   max  51082   sig 2983849045
```

Cette fois, `mix()` est collée dans la boucle, et le calcul est 29 % plus rapide. Mais c'est v32cc sans indications, donc v32opt suppose toujours les règles d'origine. **`-O1` est la façon de lui en dire plus.** Il ne fait rien optimiser à v32cc (de `-O0` à `-O3`, v32cc produit le même code) ; il fait écrire les indications à v32cc :

```sh
$ v32cc -O1 work.c -o obj/work.asm --rom-xml obj/work.xml
$ head -1 obj/work.asm
;@hints 1 abi=caller-save
$ ./Make.sh
$ sh cycles.sh bin/work.v32 bin/workOpt.v32
bin/work.v32           mean   2492   max  72129   sig 2983849045
bin/workOpt.v32        mean   1035   max  29334   sig 2983849045
```

La cartouche simple est le même programme qu'avant (les indications sont des commentaires, que l'assembleur saute). Le jumeau fait le calcul en 41 % du temps : la convention étant connue, le compteur de boucle vit dans un registre, sans rien à sauvegarder, et comme v32cc dit aussi que `calculation` ne renvoie rien (`returns=0`), sa boucle peut être déroulée par quatre tours à la fois ([chapitre 13](13-inlining-and-loops.fr.md)). C'est pourquoi ce jumeau fait 4 octets de plus que le programme simple. Les trois compilations C côte à côte :

| `work.c` compilé avec | programme simple | jumeau (`-O3`) | calcul, simple | calcul, jumeau | plus rapide de |
|---|---|---|---|---|---|
| `compile` d'origine | 1232 octets | 860 octets | 84 134 cycles | 75 085 cycles | 11 % |
| v32cc | 992 octets | 780 octets | 72 129 cycles | 51 082 cycles | 29 % |
| v32cc `-O1` | 992 octets | 996 octets | 72 129 cycles | 29 334 cycles | 59 % |

Sur un jeu entier, l'effet est moindre, car un jeu n'est pas une seule boucle critique. Le Pong en C de la série v32cc, avec le match de démonstration du chapitre 5 :

| Pong en C | simple | jumeau `-O3` | jumeau `-Os` |
|---|---|---|---|
| v32cc | 18972 octets, max 5361 | 17412 octets, max 3827 | 17248 octets, max 3975 |
| v32cc `-O1` | 18972 octets, max 5361 | 17156 octets, max 3575 | 16992 octets, max 3712 |

(max : le plus grand nombre de cycles dans une trame, trames 261 à 10 655. Les moyennes changent à peine, 1738 et 1724 en `-O3` : la plupart des trames de Pong en font trop peu pour que cela se voie.)

Vous n'avez à donner `-O1` qu'une fois. Le `Make.sh` généré répète la commande de compilation qui l'a écrit, donc une fois que vous avez compilé avec `-O1`, chaque `./Make.sh` le fait aussi.

Il y a une condition, et c'est le sujet du [chapitre 7](07-when-something-breaks.fr.md) : l'en-tête est la promesse de v32cc que tout le programme suit sa convention. Si le programme contient des blocs `asm { }` à vous, ils doivent la suivre aussi, sinon le jumeau peut casser là où la cartouche simple fonctionne par chance.

## Le C++ avec v32c++

v32c++ transforme le C++ en C et le confie à un compilateur C : le `compile` d'origine par défaut, ou v32cc avec `--compiler=v32cc`. Dans les deux cas, son script généré construit le jumeau. Le Pong de la série v32c++, avec un joueur qui lance un match et se déplace (entrées `A@10-12,Down@20-40`, trames 261 à 2000) :

| Pong en C++, compilateur C | simple | `-O2` | `-O3` | `-Os` |
|---|---|---|---|---|
| `compile` d'origine | 26400 octets, 3706 / 4303 | 21740, 3459 / 4043 | 21264, 2402 / 2979 | 21164, 2439 / 3120 |
| v32cc (`--compiler=v32cc`) | 22024 octets, 3451 / 3995 | 20632, 3281 / 3804 | 20300, 2246 / 2839 | 19980, 2282 / 2945 |

(Cycles par trame, moyenne / maximum.) Le C++ passé par le compilateur d'origine gagne beaucoup à l'optimiseur, un cinquième de sa taille et plus d'un tiers de son temps moyen, car le C qu'écrit v32c++ est régulier et répétitif, et c'est le compilateur d'origine qui laisse le plus à nettoyer. En passant par v32cc, les deux compilations sont plus petites et plus rapides, et le jumeau reste le plus rapide.

Par défaut, v32c++ ne demande pas d'indications à v32cc. `--compiler-opt` donne une option de plus au compilateur C dans les scripts générés (répétez-la pour en donner plusieurs), donc ceci les demande :

```sh
v32c++ --compiler=v32cc --compiler-opt=-O1 -o obj/pong.c pong.cpp
```

La ligne de compilation de son `Make.sh` devient alors `v32cc -S --target-compat=v32cxx -O1 obj/pong.c -o obj/pong.asm`, et `obj/pong.asm` commence par `;@hints 1 abi=caller-save`. Pour Pong, cela a donné un jumeau `-O3` de 19780 octets (2211 / 2618) et un jumeau `-Os` de 19364 (2230 / 2637) : encore plus petits, un peu plus rapides en moyenne et environ 220 cycles plus rapides dans la trame la plus chargée, avec la même signature. Essayé sur Pong seulement ; la condition du chapitre 7 sur les blocs `asm` s'applique aussi au programme C++. (`--compiler-opt` existe dans v32c++ 20261204-dev ; `--assembler-opt` fait la même chose pour l'assembleur.)

## Lua avec v32lua

Un programme v32lua embarque son environnement d'exécution : le code qui implémente les tables, les chaînes, les appels de fonction et la mémoire. C'est l'essentiel de la cartouche, et c'est le même dans chaque jeu Lua, donc les gains de l'optimiseur sur cette partie sont semblables d'un jeu à l'autre. v32lua écrit plus d'indications que n'importe quel autre compilateur, et son en-tête indique aussi le langage : `lang=lua`. Cela active les deux passes qui n'ont de sens que pour sa sortie : `peephole-lua-checks`, qui supprime les vérifications de type que le programme a déjà faites (cette valeur est-elle un nombre ?), et, à partir de `-O2`, `lua-loop-var`, pour les variables des boucles `for` numériques.

Les scripts générés passent aussi `-L lua`, l'option qui dit la même chose. Avec la sortie actuelle de v32lua, cela ne change rien, puisque l'en-tête le dit déjà ; cela compte pour une sortie qui n'a pas d'en-tête. Le Pong de la série v32lua (entrées `Start@20-21`, trames 261 à 2025) :

| Pong en Lua à `-O3` | jumeau | cycles par trame, moyenne / maximum |
|---|---|---|
| simple (sans optimiseur) | 71380 octets | 4406 / 5463 |
| tel que le script le construit (en-tête et `-L lua`) | 67376 octets | 4049 / 5003 |
| `-L c` (passes Lua forcées à l'arrêt) | 67856 octets | 4102 / 5072 |
| en-tête supprimé, sans `-L` | 67924 octets | 4133 / 5102 |
| en-tête supprimé, `-L lua` | 67376 octets | 4049 / 5003 |

Les passes Lua valent donc ici environ 500 octets et 1 % du temps, et `-L lua` les rend même sans l'en-tête. Les cinq compilations ont joué le même match.

Le [chapitre 5](05-choosing-a-level.fr.md#ce-que-disent-les-chiffres) a constaté que pour Lua, `-O2` obtient déjà presque tout, et que `-O3` produit le plus gros jumeau. C'est une propriété de l'environnement d'exécution, donc cela vaut pour la plupart des jeux Lua : essayez `V32OPT_FLAGS=-O2` (le script ajoute lui-même `-L lua`).

### Lua en mode entier (`--int`)

v32lua 20270101-release peut faire de chaque nombre un entier de 32 bits (`v32lua --int`, ou `--#int` dans le programme). Son en-tête se termine alors par `num=int`, et v32opt 20270101-release le lit. Deux choses changent pour l'optimiseur :

- **La vérification de nombre est un autre test.** Avant chaque opération arithmétique, v32lua vérifie que la valeur est un nombre, et convertit une chaîne numérique en nombre dans un bloc rarement exécuté (`;@cold`). En mode entier, un nombre est n'importe quel mot jusqu'à `0x7EFFFFFF` (`math.maxinteger`), et les valeurs encapsulées (tables, chaînes, `nil`) se trouvent au-dessus, à `0x7F000000`-`0x7FFFFFFF`. `peephole-lua-checks` suit la plage de chaque valeur et supprime une vérification quand la plage prouve qu'il s'agit d'un nombre : une petite constante, une valeur vérifiée juste avant, un compteur de `for` aux bornes connues, ou `x & 0xFF`.
- **L'arithmétique entière du CPU boucle.** `2130706431 + 1` n'est plus un nombre : c'est l'étiquette d'une fonction. Par défaut, v32opt garde donc la vérification sur un résultat qui *pourrait* déborder dans les étiquettes. Dans `for i = 1, 10 do g = i + 1 end`, la vérification sur `g` disparaît ; dans `for i = 1, n do g = i + 1 end`, elle reste, car rien ne dit quelle est la taille de `n`.

Si votre programme ne sort jamais de `math.mininteger`..`math.maxinteger` (pas de hachage ni de générateur aléatoire qui compte sur le débordement), dites-le avec `-fint-assume-no-tag-wrap` ; l'option est désactivée à tous les niveaux, donc ajoutez-la vous-même : `V32OPT_FLAGS="-O3 -fint-assume-no-tag-wrap" ./Make.sh`. Pour la démo Breakout en mode entier, voici le décompte, par v32opt lui-même, des vérifications de nombre dans toute la cartouche (environnement d'exécution compris) en `-O3` :

| Breakout `--int` en `-O3` | vérifications de nombre |
|---|---|
| v32opt 20261207 | 313 |
| v32opt 20270101-release | 303 |
| ... avec `-fint-assume-no-tag-wrap` | 289 |

Ces décomptes viennent de l'assembleur ; les jumeaux n'ont pas été chronométrés sur la console pour ce chapitre.

### Les boucles sur des tables globales (`-O3`)

Un jeu Lua garde une grande partie de son état dans des tables globales (`tiles`, `enemies`), et les parcourt dans des boucles : `for i = 1, n do total = total + tiles[i] end`. À chaque `tiles[i]`, v32lua vérifie que `tiles` contient une table et, en mode entier, que `i` est dans la partie tableau de la table. Dans une boucle, cette vérification s'exécute à chaque tour, car un appel ou un rangement dans la boucle aurait pu mettre autre chose dans `tiles`.

En `-O3`, v32opt 20270101-release ajoute `lua-loop-version`, qui **recopie** une telle boucle. Devant la copie, il vérifie une seule fois que les globales contiennent des tables ; en mode entier, pour une boucle `for` à compteur indexée par sa propre variable, il vérifie aussi une seule fois que toute la plage `1..n` tient dans la partie tableau. La copie s'exécute sans ces vérifications, et si un test échoue, c'est la boucle d'origine qui s'exécute. Là où la boucle pourrait modifier l'une des globales (une affectation à celle-ci, ou un appel à une fonction susceptible d'affecter des globales), la copie poursuit dans la boucle d'origine à partir de ce point, si bien que le résultat est toujours le même. `-d` marque chaque boucle recopiée (`; [DEBUG lua-loop-version] loop ... copied`), et `-fno-lua-loop-version` désactive la passe ; `-Os` l'omet, car la copie agrandit la cartouche.

Sur le jeu en mode entier ARCAVITA (dans le simulateur, une session de 4400 trames, le même état de jeu avec et sans la passe), l'utilisation du CPU est passée de 22,76 % à 21,75 % par trame, et dans la scène la plus chargée de 34,12 % à 31,94 % ; son code a grossi de 2,8 %. Breakout a exécuté 3,6 % de cycles en moins en mode entier et 3,8 % en moins en mode flottant sur 3000 trames. Donc, pour un jeu Lua qui parcourt des tables globales, `-O3` vaut désormais la peine d'être comparé à `-O2`.

## L'assembleur à la main

L'optimiseur gagne peu sur un assembleur soigneusement écrit à la main : le jumeau du Pong en assembleur est 4 octets *plus gros* en `-O3`, et sa trame la plus chargée 8 % plus rapide ([chapitre 5](05-choosing-a-level.fr.md#quatre-jeux-cinq-compilations-chacun)). Il y a deux raisons, et aucune n'est de votre faute :

- Celui qui l'a écrit a déjà fait l'essentiel de ce que ferait v32opt : pas de déplacements inutiles, des valeurs gardées dans des registres, pas de mise en place de cadre là où il n'en faut pas.
- Beaucoup de passes reconnaissent les formes qu'écrit un compilateur : la mise en place du cadre d'une fonction, les noms `__function_`, la forme d'une boucle compilée. Le fichier `ISSUES` de v32opt chiffre cela : pour un programme de test, `-O3` gagne 12 % sur la version écrite à la main et 62 % sur la version compilée.

Deux choses à savoir quand vous le lancez quand même :

- **v32as optimise le programme prétraité.** Les macros, les fichiers `%include` et les conditions sont d'abord développés (`obj/NAMEPre.asm`), donc le jumeau est construit à partir de cela, et ce que vous lisez dans `NAMEOpt.asm` est le programme développé ([chapitre 4](04-the-optimized-twin.fr.md#de-quoi-est-fait-le-jumeau)).
- **Sans en-tête, v32opt suppose les règles d'origine**, ce qui est l'hypothèse sûre pour du code dont il ne sait rien. Vous pouvez écrire des indications à la main, en-tête compris ; votre code doit alors tenir la promesse, comme le chapitre 7 l'a montré pour celles de v32cc. Le [chapitre 16](16-what-compilers-tell-the-optimizer.fr.md) traite des indications, et le [chapitre 17](17-writing-assembly-for-the-optimizer.fr.md) des formes qui donnent à l'optimiseur de quoi travailler.

## Pas une cartouche désassemblée

Une cartouche que vous n'avez pas construite, démontée en assembleur par un désassembleur, ressemble à un programme que v32opt pourrait améliorer. Ce n'en est pas un, et l'optimiseur va la casser. Dans un programme construit à partir des sources, chaque endroit auquel le programme fait référence (une fonction, une variable, une chaîne, une table de données) a un nom, et l'assembleur calcule les adresses quand il construit la cartouche ; un programme plus petit reçoit simplement de nouvelles adresses. Un désassembleur ne peut pas savoir quels nombres du programme sont des adresses et lesquels sont de simples nombres, donc les adresses des données restent écrites sous forme de nombres. Dès que l'optimiseur supprime une instruction, tout ce qui suit se déplace, et chacun de ces nombres pointe au mauvais endroit.

Les DevTools ont les deux moitiés, c'est donc facile à essayer. Démontez le `work.v32` [ci-dessus](#le-c-avec-le-compilateur-dorigine), optimisez-le au niveau le plus bas, et remontez-le :

```sh
$ unpackrom bin/work.v32 -o unpacked
$ cd unpacked
$ disassemble work.vbin -o work.asm
$ grep -n 'MOV R1, 0x2000' work.asm
217:  MOV R1, 0x2000012F
$ v32opt work.asm -O1 -o workO1.asm
$ assemble workO1.asm -o work.vbin
$ packrom work.xml -o workO1.v32
$ v32sim -q -r -x --fast workO1.v32 </dev/null
[v32sim] system error 0 at IP=0x2000006F
```

`0x2000012F` est l'adresse de la chaîne `"O"`, que le programme C passait à `print_at` par son nom et que le désassembleur n'a pu écrire que sous forme de nombre. `-O1` a fait huit petits changements et le code en est ressorti trois mots plus court, si bien que la chaîne est remontée à `0x2000012C`, et que le programme lit toujours à l'ancienne adresse, désormais au-delà de la fin de la cartouche : erreur système 0, `InvalidMemoryRead` ([codes d'erreur du CPU](../asmref.fr.md#codes-derreur-du-cpu)). Le programme s'arrête dès que la cartouche démarre. Réassemblé *sans* v32opt, le même `work.asm` reconstruit exactement la cartouche, et elle tourne comme l'originale. (La ligne `v32sim` est raccourcie ; l'option `-B` du BIOS était donnée aussi. Le fichier `ISSUES` de v32opt recense cette limite.)

Optimisez les programmes dont vous avez les sources, à partir de l'assembleur qu'écrit leur compilateur.

## Résumé

- v32opt ne sait que ce que lui dit l'assembleur. La première ligne indique s'il y a des indications : `;@hints 1 abi=...`. Sans elles, il suppose les règles du compilateur d'origine, ce qui est sûr et laisse de la vitesse de côté.
- **`compile` d'origine** : pas d'indications, le plus petit gain (11 % sur le calcul de `work.c`). `stockbuild.sh` ajoute un jumeau à une compilation d'origine.
- **v32cc** : compilez avec **`-O1`** pour écrire les indications. Le calcul de `work.c` : 29 % plus rapide sans elles, 59 % avec. Le `Make.sh` généré conserve l'option. Vos blocs `asm` doivent suivre la convention (chapitre 7).
- **v32c++** : les plus gros gains en passant par le compilateur d'origine, les compilations les plus petites et les plus rapides avec `--compiler=v32cc`, encore plus petites avec `--compiler-opt=-O1`.
- **v32lua** : l'en-tête active les passes Lua, et `-L lua` fait de même pour une sortie qui n'en a pas. `-O2` est généralement le bon niveau.
- **Assembleur** : peu à gagner sur du code soigné. v32as optimise le programme prétraité.
- **Jamais** une cartouche désassemblée : ses adresses sont des nombres que l'optimiseur ne peut pas déplacer.

| Vous compilez avec | Faites |
|---|---|
| le `compile` d'origine | ajoutez le jumeau à votre compilation (`stockbuild.sh` montre les quatre commandes) |
| v32cc | `v32cc -O1 ...` une fois ; puis `./Make.sh` |
| v32c++ | `--compiler=v32cc`, et pour les indications `--compiler-opt=-O1` |
| v32lua | le script tel quel ; essayez `V32OPT_FLAGS=-O2` |
| v32as | le script tel quel ; attendez-vous à peu |
| voir ce qu'on a dit à l'optimiseur | `head -1 obj/NAME.asm`, ou `v32opt -v` (`Compiler hints found ...`) |

Précédent : [Quand quelque chose casse](07-when-something-breaks.fr.md) · Haut : [Index](README.fr.md) · Suivant : [Lire la sortie](09-reading-the-output.fr.md)
