[English](04-the-optimized-twin.md) | [Español](04-the-optimized-twin.es.md) | **Français**

# 4. Le jumeau optimisé

> **Parcours :** créateur de jeux (et tous ceux qui compilent avec un `Make.sh` généré). Il vous faut un compilateur ou un assembleur de cette collection (v32as, v32cc ou v32lua), les DevTools de Vircon32 et v32opt dans le `PATH` ([chapitre 2](02-installing.fr.md)). Aucune lecture d'assembleur n'est nécessaire.

Si vous compilez vos jeux avec le `Make.sh` ou le `Make.bat` qu'écrivent v32as, v32cc ou v32lua, vous utilisez peut-être déjà v32opt sans avoir jamais tapé son nom. Quand il est installé, ces scripts construisent chaque cartouche deux fois : une fois telle qu'écrite et une fois en passant par l'optimiseur. Ce chapitre construit le même jeu, Pong, avec les trois outils, examine la seconde cartouche qu'ils produisent, et montre les interrupteurs qui la contrôlent : `NO_OPT`, `V32OPT` et `V32OPT_FLAGS`, dans les scripts et dans les Makefiles. (Les scripts et les Makefiles de v32c++ se comportent de la même façon.)

## Sommaire

- [Deux cartouches pour une compilation](#deux-cartouches-pour-une-compilation)
- [De quoi est fait le jumeau](#de-quoi-est-fait-le-jumeau)
- [Pong de trois façons](#pong-de-trois-façons)
- [Est-ce qu'il tourne ?](#est-ce-quil-tourne-)
- [Les trois interrupteurs](#les-trois-interrupteurs)
- [Quand l'optimiseur manque ou échoue](#quand-loptimiseur-manque-ou-échoue)
- [Dans un Makefile](#dans-un-makefile)
- [Garder les deux cartouches](#garder-les-deux-cartouches)
- [Résumé](#résumé)

## Deux cartouches pour une compilation

Prenez le Pong de la [série v32cc](../v32cc/README.fr.md) (ses sources sont dans [`../v32cc/examples/pong/`](../v32cc/examples/pong/README.fr.md)), compilez-le comme d'habitude et lancez le script que le compilateur a écrit :

```text
$ v32cc pong.c -o obj/pong.asm --rom-xml obj/pong.xml && ./Make.sh

Compile the C code
--------------------------

Assemble the ASM code
--------------------------

Convert the textures and sounds
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
$ ls bin
pong.v32  pongOpt.v32
```

Rien à l'écran ne mentionne d'optimiseur, et pourtant `bin/` contient deux cartouches. `pongOpt.v32` est le **jumeau optimisé** : le même programme, après que v32opt a réécrit son assembleur. Chargez-le dans l'émulateur et la barre de titre affiche `pong [optimized]`, si bien qu'on ne peut pas confondre les deux dans un menu ou sur une capture d'écran.

Le jumeau n'est produit que si le script trouve v32opt. Sur une machine qui ne l'a pas, vous obtenez une seule cartouche et une remarque en tête de la sortie, `note: v32opt not used -- skipping the optimized (Opt) build` ; rien n'échoue. Voilà pourquoi tant de projets embarquent un jumeau que leurs auteurs n'ont jamais demandé, et pourquoi cette partie de la série commence ici.

## De quoi est fait le jumeau

Les compilateurs écrivent deux définitions de cartouche, pas une. À côté de `obj/pong.xml` se trouve `obj/pongOpt.xml`, et la différence tient en deux lignes :

```text
$ diff obj/pong.xml obj/pongOpt.xml
3,4c3,4
<     <rom type="cartridge" title="pong" version="1.0" />
<     <binary path="pong.vbin" />
---
>     <rom type="cartridge" title="pong [optimized]" version="1.0" />
>     <binary path="pongOpt.vbin" />
```

Le titre reçoit ` [optimized]`, le programme est `pongOpt.vbin`, et tout le reste (textures, sons, version) est partagé : les ressources converties dans `obj/` servent aux deux cartouches et ne sont converties qu'une fois. Le script ajoute ensuite trois étapes, chacune à côté de son équivalent simple :

| Compilation simple | Jumeau |
|---|---|
| compilation → `obj/pong.asm` | `v32opt -O3 obj/pong.asm -o obj/pongOpt.asm` |
| `obj/pong.asm` → assemblage → `obj/pong.vbin` | `obj/pongOpt.asm` → assemblage → `obj/pongOpt.vbin` |
| `packrom obj/pong.xml -o bin/pong.v32` | `packrom obj/pongOpt.xml -o bin/pongOpt.v32` |

Tout le travail de l'optimiseur dans une compilation tient donc dans la première ligne de la colonne de droite : lire un fichier d'assembleur, en écrire un autre. Tout ce qui suit est le même assembleur et le même `packrom` que pour la cartouche simple.

Deux détails diffèrent d'un outil à l'autre :

- **v32lua** ajoute `-L lua` (`v32opt -L lua -O3 ...`), qui indique à v32opt que le code vient de v32lua et active les passes qui connaissent son environnement d'exécution (la sortie actuelle de v32lua le dit aussi sur sa première ligne : [chapitre 8](08-your-language.fr.md#lua-avec-v32lua)).
- **v32as** ne donne pas à v32opt la source telle que vous l'avez écrite. v32opt ne développe pas les macros et n'ouvre pas les fichiers `%include` : il ne pourrait que traiter chaque appel de macro comme du code qu'il ne voit pas ([chapitre 17](17-writing-assembly-for-the-optimizer.fr.md#macros-et-fichiers-dinclusion)) ; les macros, les fichiers `%include` et les conditions sont donc d'abord développés. Son script lance `v32as -E -P --keep-locals` pour écrire le programme prétraité, `obj/pongPre.asm`, et optimise celui-ci. La cartouche simple est toujours assemblée directement à partir de `pong.asm`.

## Pong de trois façons

Les trois séries de langages ont chacune un Pong. Compilés avec leurs propres outils et les scripts générés, voici les tailles du programme (le `.vbin`, c'est-à-dire ce que la console charge ; la cartouche `.v32` contient aussi les textures et les sons, auxquels l'optimiseur ne touche pas) :

| Pong écrit en | `.vbin` simple | `.vbin` jumeau (`-O3`) | variation |
|---|---|---|---|
| assembleur (v32as, [`../v32as/examples/pong/`](../v32as/examples/pong/)) | 4464 octets | 4468 octets | +4 octets |
| C (v32cc, [`../v32cc/examples/pong/`](../v32cc/examples/pong/README.fr.md)) | 18972 octets | 17412 octets | −8,2 % |
| Lua (v32lua, [`../v32lua/examples/pong/`](../v32lua/examples/pong/)) | 71380 octets | 67376 octets | −5,6 % |

(Compilé avec v32as `20270101-release`, v32cc `20270101-release`, v32lua `20270101-release` et v32opt `20270101-release`. Un `.vbin` a un en-tête de 12 octets, et chaque instruction fait 4 ou 8 octets.)

Deux choses dans ce tableau méritent qu'on s'y arrête, même si vous ne lisez jamais d'assembleur :

- **La sortie des compilateurs rétrécit ; l'assembleur écrit à la main bouge à peine.** Un compilateur écrit du code généraliste, avec la même mise en place du cadre, les mêmes sauvegardes et rechargements, le même motif pour chaque boucle, et c'est exactement ce que l'optimiseur est conçu pour reconnaître et supprimer. Quelqu'un qui écrit de l'assembleur à la main a généralement déjà fait ce que v32opt ferait. Le Pong en assembleur en ressort avec un mot d'instruction *de plus*, et ce n'est pas un défaut : en `-O3`, v32opt a réécrit deux boucles pour que chaque tour exécute un saut de moins, et la copie du test de boucle que cela demande coûte un mot à chaque fois. Un programme plus gros qui exécute moins d'instructions, c'est le compromis de `-O3` qu'a décrit le [chapitre 3](03-first-optimization.fr.md#pourquoi--o3-est-plus-gros), et le [chapitre 5](05-choosing-a-level.fr.md) le soupèse.
- **Le programme Lua est surtout son environnement d'exécution.** Les cartouches v32lua embarquent la bibliothèque qui implémente les tables, les chaînes et le ramasse-miettes, et le jumeau optimise tout cela. Le pourcentage paraît plus petit que pour le C, mais 4000 octets, c'est plus que tout le Pong en assembleur.

> [!NOTE]
> Les exemples ont été compilés dans des copies des dossiers des séries : `cp -r ../v32cc/examples/pong /tmp/pong-cc`, etc. Le chapitre de chaque Pong explique sa compilation : [v32as](../v32as/README.fr.md), [v32cc](../v32cc/README.fr.md), [v32lua](../v32lua/README.fr.md). Le Pong en assembleur inclut `../lib/`, donc copiez `../v32as/examples/lib` à côté de lui.

## Est-ce qu'il tourne ?

Plus petit n'est une bonne chose que si le jeu fonctionne encore. La réponse complète est au [chapitre 6](06-is-it-still-my-game.fr.md) ; la réponse rapide consiste à démarrer les deux cartouches dans v32sim et à les laisser tourner. Ici, chaque cartouche a tourné 900 trames depuis la mise sous tension sans qu'aucun bouton soit pressé (donc, surtout l'écran titre), en excluant des statistiques les 250 premières trames, celles du logo du BIOS :

```sh
$ v32sim -r -q --fast --max-frames=900 --fixed-clock \
    --frame-stats=fs.csv --frame-stats-skip=250 bin/pong.v32 </dev/null
```

| Pong en | simple : CPU par trame (moyenne) | jumeau : CPU par trame (moyenne) |
|---|---|---|
| assembleur | 0,58 % | 0,53 % |
| C | 1,69 % | 1,13 % |
| Lua | 1,81 % | 1,69 % |

(La colonne CPU est la part des 250 000 cycles de la trame que le programme a utilisée ; le [chapitre 13 de la série v32sim](../v32sim/13-performance.fr.md) lit le reste du résumé.)

Les deux cartouches de chaque paire ont démarré, tourné 900 trames, et le jumeau a utilisé moins de CPU, celui en assembleur compris, malgré son mot supplémentaire. Ces chiffres viennent d'un écran titre au repos, ils ne disent donc encore rien d'un échange avec la balle en jeu ; le [chapitre 5](05-choosing-a-level.fr.md) mesure les jeux en charge, avec des entrées scriptées, et le [chapitre 6](06-is-it-still-my-game.fr.md) compare ce que dessine chaque cartouche.

> [!TIP]
> Sans `-B`, v32sim utilise le chemin du BIOS avec lequel il a été compilé. Si vous voyez une erreur « no BIOS », donnez-lui en un : `-B /path/to/StandardBios.v32` (les DevTools officiels le fournissent).

## Les trois interrupteurs

Trois variables d'environnement contrôlent le jumeau. Elles sont lues par tout ce que v32as, v32cc, v32c++ et v32lua peuvent générer : `Make.sh`, `Make.bat` et le Makefile :

| Variable | Défaut | Effet |
|---|---|---|
| `NO_OPT` | non définie | N'importe quelle valeur supprime le jumeau : une seule cartouche, même avec v32opt installé. |
| `V32OPT` | `v32opt` | L'optimiseur à lancer. Utilisez-la pour un optimiseur absent du `PATH`, comme une copie que vous venez de compiler. |
| `V32OPT_FLAGS` | `-O3` | Les options de l'optimiseur. Les scripts de v32lua y ajoutent eux-mêmes `-L lua`. |

Sous Linux et macOS, placez la variable devant la commande ; elle vaut pour cette seule commande :

```sh
$ NO_OPT=1 ./Make.sh                                    # seulement bin/pong.v32
$ V32OPT_FLAGS=-Os ./Make.sh                            # un jumeau plus petit
$ V32OPT_FLAGS="-O2 -v" ./Make.sh                       # -O2, et dire ce qui a changé
$ V32OPT=$HOME/src/v32opt/bin/v32opt ./Make.sh          # un v32opt non installé
```

Dans l'invite de commandes Windows, définissez-la d'abord avec `set` ; elle vaut jusqu'à ce que vous fermiez la fenêtre :

```bat
> set V32OPT_FLAGS=-Os
> Make.bat
> set V32OPT_FLAGS=
```

`V32OPT_FLAGS` remplace la valeur par défaut au lieu de s'y ajouter, donc `V32OPT_FLAGS=-v` signifie « aucun niveau donné », et le niveau par défaut de v32opt lui-même est `-O0` : le jumeau est construit, mais rien n'y est optimisé. Écrivez le niveau à chaque fois : `V32OPT_FLAGS="-O3 -v"`.

Voici ce que le niveau fait aux trois jumeaux :

| `V32OPT_FLAGS` | jumeau assembleur | jumeau C | jumeau Lua |
|---|---|---|---|
| (cartouche simple) | 4464 | 18972 | 71380 |
| `-O1` | 4460 | 18320 | 66400 |
| `-O2` | 4460 | 17988 | 66168 |
| `-O3` (défaut) | 4468 | 17412 | 67376 |
| `-Os` | 4460 | 17248 | 66364 |

(Octets du `.vbin`, chaque jumeau reconstruit avec `V32OPT_FLAGS=LEVEL ./Make.sh`.) Le plus petit jumeau n'est jamais celui de `-O3`, et pour le Pong en Lua, `-O3` est même plus gros que `-O1`. C'est attendu : `-O3` dépense de la place là où il gagne du temps. Lequel choisir, et comment savoir si le temps a vraiment été gagné, c'est le sujet du [chapitre 5](05-choosing-a-level.fr.md).

> [!NOTE]
> Ces trois variables sont les mêmes dans les scripts des quatre outils depuis v32cc, v32c++ et v32lua `20261204-dev`. Les scripts plus anciens de v32cc, v32c++ et v32lua lançaient `v32opt -O3` (`v32opt -L lua -O3`) par son nom et ignoraient `V32OPT` et `V32OPT_FLAGS` ; les scripts plus anciens de v32c++ et v32lua ignoraient aussi `NO_OPT`. Si une variable semble sans effet, mettez à jour le compilateur et recompilez, pour qu'il réécrive le script.

## Quand l'optimiseur manque ou échoue

Le jumeau est un bonus, donc les scripts ne le laissent jamais vous coûter la cartouche simple. Les messages sont les mêmes dans le `Make.sh`, le `Make.bat` et le Makefile de v32as, v32cc, v32c++ et v32lua :

| Message | Quand |
|---|---|
| `note: v32opt not used -- skipping the optimized (Opt) build` | v32opt est introuvable (ou `V32OPT` désigne un programme qui n'existe pas), ou `NO_OPT` est définie |
| `warning: the source did not preprocess -- skipping the optimized (Opt) build` | v32as seulement : son étape de prétraitement pour le jumeau a échoué |
| `warning: v32opt failed -- skipping the optimized (Opt) build` | v32opt s'est exécuté et a renvoyé une erreur |
| `warning: the optimized code did not assemble -- skipping the optimized (Opt) build` | l'assembleur a rejeté la sortie de v32opt |
| `warning: the optimized cartridge was not packed` | `packrom` a échoué sur le jumeau |

**Non installé, ou `NO_OPT` définie.** Le jumeau est sauté avec la remarque d'une ligne, et la compilation réussit.

**Il s'exécute et échoue.** L'avertissement correspondant est affiché, le jumeau est sauté et la cartouche simple est construite. Avec une option mal tapée :

```text
$ V32OPT_FLAGS=--bogus ./Make.sh

Compile the C code
--------------------------
ERROR: unrecognized option '--bogus'
Try 'v32opt --help' for more information.
warning: v32opt failed -- skipping the optimized (Opt) build

Assemble the ASM code
--------------------------

Convert the textures and sounds
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
```

(Jusqu'à v32cc `20261203-dev`, le script de v32cc s'arrêtait ici avec `BUILD FAILED`, avant même que la cartouche simple soit assemblée ; celui de v32c++ aussi jusqu'à `20261129-dev`. Avant `20261205-dev`, la formulation différait d'un outil à l'autre : v32lua, par exemple, avait ses propres messages.)

> [!WARNING]
> **Un ancien jumeau est supprimé.** Les scripts suppriment `bin/pongOpt.v32` avant de compiler, et à nouveau si l'empaquetage du nouveau échoue, si bien qu'après une compilation qui a sauté ou raté le jumeau il n'y a plus du tout de `...Opt.v32` dans `bin/`, plutôt que la cartouche d'une version *plus ancienne* de votre jeu. Les Makefiles générés font de même : ils le suppriment quand ils ne construisent pas de jumeau (`make NO_OPT=1`, ou pas de v32opt) et avant d'essayer d'en faire un nouveau. Les scripts et Makefiles générés avant v32as, v32cc, v32c++ et v32lua `20261204-dev` laissaient l'ancien en place : recompilez pour en obtenir qui le suppriment.

Un avertissement venant du jumeau est aussi le premier signe d'un bogue de l'optimiseur. Le [chapitre 7](07-when-something-breaks.fr.md) explique que faire ensuite ; en bref, continuez à compiler avec `NO_OPT=1` ou un niveau plus bas jusqu'à en savoir plus.

## Dans un Makefile

**Les Makefiles générés.** Les quatre outils écrivent un `Makefile` GNU quand on le leur demande avec `--build-scripts=make` (ou `=sh,bat,make`) : [chapitre 5 de v32as](../v32as/05-build-pipeline.fr.md#le-makefile-généré), [chapitre 4 de v32cc](../v32cc/04-the-build-pipeline.fr.md#le-makefile-généré), [chapitre 4 de v32c++](../v32cxx/04-the-build-pipeline.fr.md#le-makefile-généré), [chapitre 4 de v32lua](../v32lua/04-build-pipeline.fr.md#le-makefile-généré). Il lit les trois mêmes variables, depuis l'environnement ou depuis la ligne de commande de `make`. La partie qui concerne le jumeau, tirée du Makefile de v32cc pour Pong :

```make
# the optimizer is optional: without v32opt in the PATH (or with NO_OPT set) only the regular cartridge is built;
# V32OPT names another v32opt, V32OPT_FLAGS changes its options (default -O3)
V32OPT ?= v32opt
V32OPT_FLAGS ?= -O3
ifeq ($(NO_OPT),)
HAVE_OPT := $(shell command -v $(V32OPT) >/dev/null 2>&1 && echo 1)
endif
ifneq ($(HAVE_OPT),1)
$(info note: v32opt not used -- skipping the optimized (Opt) build)
endif
```

Les étapes du jumeau forment une seule recette, exécutée dans un seul shell, pour qu'une étape qui échoue ne soit qu'un avertissement, comme dans `Make.sh`, et que `make` réussisse quand même avec la cartouche normale :

```text
$ make V32OPT_FLAGS=--bogus
v32cc pong.c -o obj/pong.asm --rom-xml obj/pong.xml -MD -MF obj/pong.d --no-build-scripts
v32as -c obj/pong.asm -o obj/pong.vbin
png2vircon assets/pong.png -o obj/pong.vtex
wav2vircon assets/hit.wav -o obj/hit.vsnd
wav2vircon assets/wall.wav -o obj/wall.vsnd
wav2vircon assets/point.wav -o obj/point.vsnd
wav2vircon assets/over.wav -o obj/over.vsnd
packrom obj/pong.xml -o bin/pong.v32
v32opt --bogus obj/pong.asm -o obj/pongOpt.asm
ERROR: unrecognized option '--bogus'
Try 'v32opt --help' for more information.
warning: v32opt failed -- skipping the optimized (Opt) build
```

(Jusqu'à v32cc `20261204-dev`, le Makefile de v32cc s'arrêtait là sur une erreur.) Comme le jumeau raté n'a pas été produit, le `make` suivant réessaie.

`make` construit les deux cartouches et `make NO_OPT=1` seulement la cartouche simple. Une chose à savoir sur `V32OPT_FLAGS` : make compare les dates des fichiers, pas les options, donc un jumeau à jour reste tel qu'il a été construit. Après avoir changé de niveau, repartez de zéro : `make clean && make V32OPT_FLAGS=-Os`.

**Votre propre Makefile.** La règle tient en une ligne, et les conventions ci-dessus valent la peine d'être copiées pour que votre projet réponde aux mêmes interrupteurs que ceux de tout le monde :

```make
V32OPT       ?= v32opt
V32OPT_FLAGS ?= -O3

ifeq ($(NO_OPT),)
HAVE_OPT := $(shell command -v $(V32OPT) >/dev/null 2>&1 && echo yes)
endif

obj/$(GAME)Opt.asm: obj/$(GAME).asm
	$(V32OPT) $(V32OPT_FLAGS) $< -o $@
```

Pour un projet Lua, écrivez `$(V32OPT) -L lua $(V32OPT_FLAGS) -o $@ $<` : [`../v32lua/examples/hello-make/Makefile`](../v32lua/examples/hello-make/Makefile) est un exemple complet, qui ne construit le jumeau que si v32opt est trouvé et ne laisse pas un jumeau raté faire échouer `make`. Pour un projet en assembleur, optimisez le fichier prétraité comme le fait le script de v32as (`v32as -E -P --keep-locals -c game.asm -o obj/gamePre.asm`, puis v32opt sur `obj/gamePre.asm`).

## Garder les deux cartouches

Les scripts produisent le jumeau en plus de la cartouche simple, jamais à sa place, et c'est le bon choix par défaut. Gardez les deux, au moins jusqu'à ce que vous ayez joué au jumeau :

- **La cartouche simple est la référence.** Quand le jumeau se comporte mal, la version simple vous dit si le bogue est dans votre jeu ou dans l'optimisation. Le [chapitre 6](06-is-it-still-my-game.fr.md) compare les deux.
- **Déboguez la version simple.** Le débogueur sait suivre du code optimisé ([chapitre 19](19-debugging-optimized-code.fr.md)), mais les variables ne sont là où la source le dit que dans la compilation simple. Le [chapitre de v32cc sur le débogage](../v32cc/17-debugging.fr.md) compile avec `NO_OPT=1` pour cette raison.
- **Livrez le jumeau une fois que vous lui faites confiance.** Le jumeau n'a rien de second ordre : il tourne sur la vraie console, et le suffixe du titre est la seule différence visible. Pour le publier sous le titre simple, copiez `obj/pongOpt.xml`, retirez ` [optimized]` du titre de la copie et empaquetez avec elle (`packrom obj/release.xml -o bin/pong-release.v32`) : le XML généré lui-même est réécrit à chaque compilation. Ou livrez les deux et laissez les joueurs comparer.

## Résumé

- Quand v32opt est installé, les `Make.sh`, `Make.bat` et Makefiles générés par v32as, v32cc, v32c++ et v32lua construisent une seconde cartouche, `NAMEOpt.v32`, intitulée `... [optimized]`, à partir de `NAMEOpt.asm`.
- Le jumeau partage les ressources de la cartouche simple ; seul le programme diffère. v32lua ajoute `-L lua` ; v32as optimise la source prétraitée.
- La sortie des compilateurs rétrécit (Pong : −8 % pour le C, −6 % pour Lua) ; l'assembleur écrit à la main change à peine, et `-O3` peut le rendre légèrement plus gros tout en le rendant plus rapide.
- `NO_OPT=1` supprime le jumeau, `V32OPT=PATH` choisit l'optimiseur, `V32OPT_FLAGS="-Os"` ses options (par défaut `-O3`, à donner en entier, niveau compris).
- Un optimiseur manquant ou qui échoue produit une remarque ou un avertissement, jamais l'échec de la compilation de la cartouche simple, dans les scripts comme dans les Makefiles générés. Un ancien jumeau est supprimé par les deux, donc un jumeau présent dans `bin/` après une compilation réussie est bien l'actuel.

| Vous voulez | Faites |
|---|---|
| pas de jumeau cette fois | `NO_OPT=1 ./Make.sh` (`set NO_OPT=1` sous Windows) |
| un autre niveau | `V32OPT_FLAGS=-Os ./Make.sh` |
| voir ce qu'a fait v32opt | `V32OPT_FLAGS="-O3 -v" ./Make.sh` |
| un v32opt non installé | `V32OPT=/path/to/v32opt ./Make.sh` |
| la même chose avec un Makefile généré | `make NO_OPT=1` ; `make clean && make V32OPT_FLAGS=-Os` |
| être sûr que le jumeau est à jour | rien : les scripts et les Makefiles générés suppriment l'ancien |

Précédent : [Une première optimisation](03-first-optimization.fr.md) · Haut : [Index](README.fr.md) · Suivant : [Choisir un niveau](05-choosing-a-level.fr.md)
