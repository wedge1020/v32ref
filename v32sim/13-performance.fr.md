[English](13-performance.md) | [Español](13-performance.es.md) | **Français**

# 13. Performances

Une trame de Vircon32 a deux budgets. Le CPU dispose de **250 000 cycles** par trame ; un programme qui n'a pas atteint `wait` d'ici là est interrompu, et la trame se termine sans lui ([How a frame runs](../asmref.fr.md#déroulement-dune-trame)). Le GPU dispose de **2 073 600 pixels** par trame, l'équivalent de neuf écrans ; un dessin qui ne tient pas dans ce qui reste est abandonné ([GPU pixel budget](../asmref.fr.md#budget-de-pixels-du-gpu)). Un jeu qui reste dans les deux tourne à 60 trames par seconde sur tous les émulateurs. Un jeu qui en sort saccade ou perd des sprites, et souvent seulement au moment le plus chargé du niveau le plus chargé.

L'émulateur officiel ne peut pas vous dire à quel point un jeu est proche de l'une ou l'autre limite. v32sim compte les deux, trame par trame, et peut dire à quel code sont allés les cycles du CPU. Ce chapitre mesure **Starfall** (le jeu à défilement) de la série v32as et le jeu à défilement de la série v32cc, et compare une compilation normale à son jumeau v32opt.

Les commandes se lancent depuis le dossier du jeu, `v32as/examples/scroller` (construit comme au chapitre 12, `bin/scroller.v32` et la version optimisée `bin/scrollerOpt.v32`), et elles jouent toutes les mêmes entrées : START à la trame 30, puis A, le canon, maintenu de la trame 60 à la trame 1190. La session et le script de comparaison sont dans [`examples/perf/`](examples/perf/).

## Sommaire

- [Statistiques de trames](#statistiques-de-trames)
- [Lire le récapitulatif](#lire-le-récapitulatif)
- [À quoi le GPU consacre ses pixels](#à-quoi-le-gpu-consacre-ses-pixels)
- [Le fichier CSV](#le-fichier-csv)
- [Les compteurs dans une session](#les-compteurs-dans-une-session)
- [Où vont les cycles : le profileur](#où-vont-les-cycles--le-profileur)
- [Compter d'autres événements](#compter-dautres-événements)
- [Enregistrer un profil](#enregistrer-un-profil)
- [Comparer deux compilations](#comparer-deux-compilations)
- [Résumé](#résumé)

## Statistiques de trames

`--frame-stats=FILE` compte ce qu'a fait chaque trame, écrit une ligne CSV par trame dans FILE, et affiche un récapitulatif sur stderr à la fin de l'exécution :

```sh
$ v32sim -r -q --fast --max-frames=1200 --input='START@30,A@60-1190' \
    --frame-stats=sf.csv bin/scroller.v32 </dev/null
```

`-r -q --fast --max-frames` est l'exécution sans surveillance du chapitre 9 : pas d'invite, pas d'attente du temps réel (chapitre 14), arrêt après 1200 trames.

> [!NOTE]
> `--frame-stats FILE` avec une espace fonctionne aussi, mais si vous oubliez le nom du fichier, l'option prend l'*argument suivant* comme fichier. Avant v32sim `20261204-dev`, `--frame-stats bin/scroller.v32` écrivait le CSV par-dessus la cartouche et exécutait le BIOS seul. Désormais, v32sim refuse d'écrire une sortie par-dessus un fichier Vircon32, et s'arrête avant d'exécuter quoi que ce soit :
>
> ```text
> $ v32sim -r -q --fast --max-frames=10 --frame-stats bin/scroller.v32
> [ERROR] --frame-stats 'bin/scroller.v32': that is a Vircon32 file (cartridge, BIOS, memory card, ROM, texture or sound), not an output file. Did you leave out the output file name? (--frame-stats=FILE)
> $ echo $?
> 1
> ```
>
> Écrire `--frame-stats=FILE`, avec le `=`, rend l'erreur impossible : c'est pourquoi les chapitres écrivent les options de sortie de cette façon.

## Lire le récapitulatif

```text
[frame-stats] 1200 frames (first 0 skipped), csv sf.csv
[frame-stats] cpu: mean 3.01%  p95 4.05%  max 4.52%  frames at 100%: 0
[frame-stats] gpu: mean 34.30%  p95 36.16%  max 36.27%  frames at 100%: 0
[frame-stats] counter per frame         mean     p50     p95     p99     max        total
[frame-stats] gpu.draws                81.07      81     105     107     108        97281
[frame-stats] gpu.dropped               0.00       0       0       0       0            0
[frame-stats] gpu.clears                0.00       0       0       0       1            1
[frame-stats] gpu.tex_switches          2.97       3       3       3       3         3566
[frame-stats] gpu.region_switches      55.12      57      76      77      78        66149
[frame-stats] gpu.regions              19.85      20      22      23      24        23824
[frame-stats] spu.cmds                  0.15       0       1       1       3          184
[frame-stats] spu.plays                 0.15       0       1       1       3          183
[frame-stats] gpu.scaled_draws          0.21       0       0       8       8          248
[frame-stats] gpu.rotated_draws         0.00       0       0       0       0            0
[frame-stats] gpu.region_defs         455.29     444     588     594    3186       546342
[frame-stats] gpu.color_changes         4.11       4       6       6       7         4927
[frame-stats] gpu.blend_changes         0.00       0       0       0       0            0
[frame-stats] spu.assignments           0.15       0       1       1       3          184
[frame-stats] spu.param_writes          0.30       0       2       2       6          366
[frame-stats] bus.movs_words            0.00       0       0       0       0            0
[frame-stats] bus.sets_words            0.28       0       0       0     340          340
[frame-stats] bus.gamepad_reads         5.08       5       6       6       6         6101
[frame-stats] cpu.instructions       7522.78    7660   10133   10709   11311      9027336
[frame-stats] bus.memcard_accesses      0.00       0       0       0       0            0
[frame-stats] spu.channels_playing      2.14       2       4       5       6         2563
[frame-stats] cpu.cycles             7522.78    7660   10133   10709   11311      9027336
[frame-stats] gpu.pixels           711230.38  713768  749752  751096  752120    853476456
[frame-stats] 47 distinct regions drawn; by pixels charged (of 853361256):
...
```

Les deux premières lignes répondent à la question « est-ce que ça tient ? ». La ligne du CPU donne les cycles de la trame en proportion de 250 000, celle du GPU ses pixels en proportion de 2 073 600. Chacune donne la **moyenne**, le **95e centile** (95 % des trames coûtent autant ou moins) et le **maximum**, puis le nombre de trames qui ont atteint 100 %. Starfall utilise environ 3 % de son CPU et un tiers de son GPU, et même sa pire trame est loin de l'une ou l'autre limite. Sur un jeu proche de la limite, le maximum et les trames à 100 % sont les chiffres à surveiller : une moyenne peut avoir l'air saine alors qu'une trame sur cent déborde.

Le tableau qui suit donne chaque compteur, par trame : moyenne, médiane (p50), p95, p99, maximum, et le total sur l'exécution. Ceux dont vous vous servirez le plus :

| Compteur | Ce qu'il compte |
|---|---|
| `cpu.cycles` | les cycles exécutés par le CPU pendant cette trame. Chaque instruction de Vircon32 prend un cycle : il est donc toujours égal à `cpu.instructions` |
| `gpu.pixels` | les pixels imputés aux dessins et aux effacements de la trame (un dessin coûte l'aire de sa région, 15 % de plus agrandi, 25 % de plus tourné), par rapport à la capacité de 9 écrans |
| `gpu.draws` | les commandes `GPUCommand_DrawRegion` |
| `gpu.dropped` | les dessins que le GPU a sautés parce que le budget de pixels était épuisé. Toute autre valeur que 0 est un bogue visible |
| `gpu.clears` | les commandes `GPUCommand_ClearScreen`. Starfall efface une fois, puis repeint son fond sur tout l'écran à chaque trame à la place |
| `gpu.region_defs` | les écritures dans les ports qui définissent une région (`GPU_RegionMinX` et les autres). Les 3186 de la première trame correspondent à Starfall qui définit toutes ses régions au démarrage |
| `gpu.tex_switches`, `gpu.region_switches` | les changements de texture et de région sélectionnées |
| `gpu.scaled_draws`, `gpu.rotated_draws` | les dessins avec agrandissement ou rotation activés (les 8 dessins agrandis sont du gros texte, dessiné avec la commande d'agrandissement) |
| `spu.plays`, `spu.channels_playing` | les sons lancés pendant cette trame, et les canaux en lecture à sa fin |
| `bus.movs_words`, `bus.sets_words` | les mots copiés par `movs` et remplis par `sets` (les 340 sont le `sets` de `_play_enter` qui efface la RAM du niveau au début d'une partie) |
| `bus.gamepad_reads`, `bus.memcard_accesses` | les lectures des ports de manette, et les accès à la carte mémoire |

La liste complète, avec les définitions exactes, se trouve dans le document [PROFILING](https://github.com/wedge1020/v32sim/blob/main/docs/PROFILING.md) du projet v32sim.

`--frame-stats-skip=N` exclut les N premières trames du récapitulatif (le logo de StandardBios, environ 250 trames, ne fait pas partie de votre jeu ; StubBios n'en a pas, c'est pourquoi rien n'est exclu ici). Le fichier CSV contient toujours toutes les trames.

## À quoi le GPU consacre ses pixels

Le récapitulatif se termine par les régions auxquelles le plus de pixels ont été imputés, huit par défaut (`--frame-stats-top=N` pour plus, `0` pour aucune) :

```text
[frame-stats] 47 distinct regions drawn; by pixels charged (of 853361256):
[frame-stats]   tex:region        draws         pixels   share  dropped
[frame-stats]       1:1            2383      549043200   64.3%        0
[frame-stats]       1:2            2395      214592000   25.1%        0
[frame-stats]       0:1           19856       31769600    3.7%        0
[frame-stats]       0:2           17320       27712000    3.2%        0
[frame-stats]       0:3           12003       19204800    2.3%        0
[frame-stats]      -1:48           5707        1141400    0.1%        0
[frame-stats]       0:8            1072         840448    0.1%        0
[frame-stats]       0:7            1048         821632    0.1%        0
```

Une région est désignée par sa texture et son numéro (`-1` est la police du BIOS). La région 1 de la texture 1 est le champ d'étoiles de Starfall : 549 043 200 pixels en 2383 dessins, soit 230 400 chacun, un écran entier de 640 × 360. La région 2 est celle des montagnes, une bande de 640 × 140. Chaque couche défile et se répète : `_draw_layer` la dessine donc deux fois, côte à côte, dans la plupart des trames. À elles deux, ces couches représentent **89 %** de tout ce que fait le GPU, tandis que le vaisseau, les ennemis, les tirs et les tuiles du sol (texture 0) se partagent le reste.

C'est donc là qu'il faut regarder si Starfall a un jour besoin de place côté GPU : pas les sprites, mais les deux fonds pleine largeur. Chaque pixel d'une région compte, transparent ou non : une couche aux grandes parties transparentes coûte donc tout son rectangle chaque fois qu'elle est dessinée.

## Le fichier CSV

```text
$ head -3 sf.csv
frame,cycles,cpu_pct,gpu_pixels,gpu_pct,end,draws,dropped,clears,tex_switches,region_switches,regions,spu_cmds,spu_plays,scaled_draws,rotated_draws,region_defs,color_changes,blend_changes,spu_assigns,spu_params,movs_words,sets_words,gamepad_reads,instructions,memcard_accesses,spu_playing
1,4587,1.83,115200,5.56,w,0,0,1,0,0,0,0,0,0,0,3186,0,0,1,0,0,0,0,4587,0,0
2,1873,0.75,359040,17.31,w,58,0,0,2,50,17,0,0,8,0,636,7,0,0,0,0,0,2,1873,0,0
```

Une ligne par trame : les cycles et leur proportion, les pixels et leur proportion, et `end`, qui vaut `w` pour une trame que le programme a terminée par `wait` et `b` pour une trame où le **budget s'est épuisé** avant. Un `b` est l'équivalent, pour le CPU, d'un dessin abandonné : le programme travaillait encore quand la trame s'est terminée. Viennent ensuite les compteurs, sous leurs noms courts du CSV.

N'importe quel tableur ou outil de tracé de courbes le lit, et quelques lignes de shell répondent à la plupart des questions. Les trois trames les plus coûteuses, en cycles :

```sh
$ tail -n +2 sf.csv | sort -t, -k2,2nr | head -3 | cut -d, -f1-7
932,11311,4.52,750072,36.17,w,105
938,11103,4.44,751032,36.22,w,106
945,11064,4.43,747832,36.06,w,104
```

`--stats-format=json` écrit plutôt du JSON Lines : un objet par trame, avec les noms à points du récapitulatif (`gpu.draws`, `cpu.cycles`), et une dernière ligne avec `"type":"summary"`.

## Les compteurs dans une session

Les mêmes compteurs sont tenus dans une session, où vous pouvez les consulter à tout moment. `stats` affiche la dernière trame et l'exécution jusqu'ici ; `stats regions N` les régions les plus coûteuses ; `stats reset` recommence le décompte. [`perf/budget.cmd`](examples/perf/budget.cmd) exécute l'écran titre et le début d'une partie, regarde, puis compte 60 trames de jeu seules :

```sh
$ v32sim -q --fast -C ../../../v32sim/examples/perf/budget.cmd \
    --input='START@30,A@60-1190' bin/scroller.v32
```

```text
stats: 300 frames; the last frame's counters, then the run's mean, p95 and maximum
  gpu.draws                    69   mean     61.44   p95      67   max      69
  gpu.dropped                   0   mean      0.00   p95       0   max       0
  ...
  cpu.cycles                 7458   mean   5539.53   p95    7358   max    7458
  gpu.pixels               693160   mean 673610.85   p95  690840   max  693160
  total_pixels          201968056   (pixels charged to the draws that were rendered)
39 distinct regions drawn; by pixels charged (of 201968056):
  tex:region        draws         pixels   share  dropped
      1:1             583      134323200   66.5%        0
      1:2             595       53312000   26.4%        0
      0:1            4556        7289600    3.6%        0
```

Après la remise à zéro, trois lignes `expect stats` vérifient les 60 trames de jeu : aucun dessin abandonné, le 95e centile des cycles sous 25 000 (un dixième du budget), plus de 60 dessins par trame en moyenne. `expect stats NAME.AGG OP VALUE` accepte n'importe quel compteur, par son nom à points ou son nom CSV, et un agrégat : `last` (par défaut), `mean`, `min`, `max`, `p50`, `p95`, `p99` ou `total`. Une vérification qui ne tient pas échoue comme n'importe quel `expect` (chapitre 9), avec la valeur trouvée :

```text
[expect] FAILED: stats gpu.draws.mean > 100 (is 68.8833)
```

C'est ainsi que le test de Starfall du chapitre 12 protège le budget, avec `expect stats gpu.dropped.max == 0`. `stats save FILE` écrit les compteurs par trame de la session en CSV (`stats save FILE json` en JSON Lines), le même fichier qu'écrit `--frame-stats`.

## Où vont les cycles : le profileur

Les compteurs disent combien ; le profileur dit *où*. `--profile-top=N` compte combien de fois chaque adresse d'instruction a été exécutée, et affiche les N plus actives à la fin de l'exécution :

```sh
$ v32sim -r -q --fast --max-frames=1200 --input='START@30,A@60-1190' \
    --profile-top=8 bin/scroller.v32 </dev/null
```

```text
# 9027336 instructions executed; hottest addresses:
0x20000EEC     210516   2.3%  _shots_vs_pool__enemy
0x20000EED     210516   2.3%  _shots_vs_pool__enemy
0x20000F0D     210490   2.3%  _shots_vs_pool__next_enemy
0x20000F0F     210490   2.3%  _shots_vs_pool__next_enemy
0x20000F11     210490   2.3%  _shots_vs_pool__next_enemy
0x20000F12     210490   2.3%  _shots_vs_pool__next_enemy
0x20000F13     210490   2.3%  _shots_vs_pool__next_enemy
0x200008C9     178704   2.0%  _draw_ground__tile
```

Chaque instruction d'une boucle s'exécute le même nombre de fois : une boucle très active apparaît donc comme une suite d'adresses avec le même compte. L'étiquette est la plus proche avant l'adresse, d'après les fichiers de débogage ; v32as écrit une étiquette locale comme `.enemy` dans `_shots_vs_pool` sous la forme `_shots_vs_pool__enemy`.

Une liste d'adresses est précise mais difficile à lire. `--profile-by=function` additionne les adresses qui partagent une étiquette :

```sh
$ v32sim -r -q --fast --max-frames=1200 --input='START@30,A@60-1190' \
    --profile-by=function --profile-top=10 bin/scroller.v32 </dev/null
```

```text
# 9027336 instructions executed; hottest functions:
     1121784  12.4%     24 addresses  _touches  (from 0x20000E9D)
     1052450  11.7%      5 addresses  _shots_vs_pool__next_enemy  (from 0x20000F0D)
      992800  11.0%     10 addresses  _draw_ground__empty  (from 0x200008D1)
      840888   9.3%     18 addresses  _shots_vs_pool__enemy  (from 0x20000EEC)
      554124   6.1%      6 addresses  _draw_ground__tile  (from 0x200008C9)
      540860   6.0%     20 addresses  _tile_at  (from 0x200008EC)
      262515   2.9%     15 addresses  _sees  (from 0x20000939)
      249952   2.8%     15 addresses  _shots_vs_pool__next_shot  (from 0x20000F15)
      182826   2.0%     13 addresses  _draw_shots__next  (from 0x20000BB0)
      162258   1.8%     11 addresses  _update_shots__next  (from 0x20000B83)
```

Deux morceaux de code prennent près de 60 % du CPU :

- **Les collisions** (`collide.asm`) : `_shots_vs_pool` teste chaque tir en vol contre chaque ennemi vivant d'un type donné, et `_touches` est le test de boîtes qu'il appelle pour chaque paire. Avec le canon maintenu, il y a toujours des tirs en l'air, et les paires s'additionnent : ensemble, les étiquettes de `_shots_vs_pool` et `_touches` représentent environ 36 % de toutes les instructions. Trier les ennemis par x, ou ne tester un tir que contre les ennemis proches de lui, réduirait le plus cette part.
- **Le sol** (`video.asm`) : `_draw_ground` parcourt 17 colonnes de la carte de tuiles de haut en bas, à chaque trame. `__empty` est l'étape pour une tuile vide, qui ne coûte aucune commande GPU mais coûte tout de même des instructions ; il y en a davantage (11,0 %) que de tuiles dessinées (`__tile`, 6,1 %). `_tile_at`, la consultation de la carte qu'utilisent le code des collisions et les ennemis, ajoute 6 %.

Les deux vont très bien, à 3 % du budget. Profiler un jeu qui tient dans son budget vaut tout de même la peine : cela vous dit quel code posera problème quand un niveau deviendra plus chargé, avant qu'il n'en pose un.

Les fonctions sont ici les étiquettes propres à la série v32as. Une cartouche construite par v32cc, v32lua ou v32c++ porte les noms de fonctions du source (`draw_ground`, `shot_collide` dans le jeu à défilement de v32cc ci-dessous) ; une cartouche construite par les outils d'origine porte les étiquettes que donne son fichier de débogage (chapitre 7).

## Compter d'autres événements

Le profileur compte les instructions par défaut. `--profile-event=KIND` compte autre chose et l'impute à l'instruction qui l'a provoqué :

| KIND | Compte |
|---|---|
| `instr` | les instructions exécutées (par défaut) |
| `cycles` | les cycles du CPU (les mêmes nombres que `instr` sur cette machine) |
| `gpu-draw` | les commandes de dessin du GPU |
| `gpu-portwrite` | les écritures dans n'importe quel port du GPU |
| `spu-write` | les écritures dans les ports du SPU |

Quel code émet les dessins ?

```sh
$ v32sim -r -q --fast --max-frames=1200 --input='START@30,A@60-1190' \
    --profile-by=function --profile-event=gpu-draw --profile-top=6 bin/scroller.v32 </dev/null
```

```text
# 97281 gpu-draw; hottest functions:
       49179  50.6%      1 addresses  _draw_ground__tile  (from 0x200008CF)
       16909  17.4%      1 addresses  _draw_text__char  (from 0x20000983)
       11430  11.7%      1 addresses  _draw_shots__next  (from 0x20000BC5)
        7008   7.2%      1 addresses  _draw_number__draw  (from 0x200009BB)
        4778   4.9%      2 addresses  _draw_layer  (from 0x20000881)
        3014   3.1%      1 addresses  _draw_hud__life  (from 0x20001095)
```

La moitié des commandes de dessin sont des tuiles du sol, et le texte et les nombres de l'affichage tête haute en font un autre quart. Rapprochez cela du tableau des régions : les deux dessins par trame de `_draw_layer` représentent 5 % des commandes et 89 % des pixels. Commandes et pixels sont des coûts distincts, et un jeu peut manquer de l'un comme de l'autre.

## Enregistrer un profil

`--profile-out=FILE` écrit le profil complet à la fin de l'exécution (il n'a pas besoin de `--profile-top`) :

```sh
$ v32sim -r -q --fast --max-frames=1200 --input='START@30,A@60-1190' \
    --profile-out=prof.txt bin/scroller.v32 </dev/null
$ head -4 prof.txt
# v32sim address profile v1
# cycles 9027336 frames 1200
0x10000004 1 __boot
0x10000006 1 __boot
```

Une ligne par adresse exécutée (1573 ici, BIOS compris) : l'adresse, le compte, l'étiquette. `--profile-by=function` additionne aussi les lignes par étiquette dans ce fichier, et `--profile-format=bin` écrit à la place une forme binaire compacte (`V32PROF1`, puis des paires d'adresse et de compte sur 32 bits). Trié selon la deuxième colonne, le fichier est la liste de `--profile-top` sans limite de longueur :

```sh
$ sort -k2,2nr prof.txt | head -3
0x20000EEC 210516 _shots_vs_pool__enemy
0x20000EED 210516 _shots_vs_pool__enemy
0x20000F0D 210490 _shots_vs_pool__next_enemy
```

Pour un programme dont le code n'est pas tout entier dans la cartouche, comme un programme qui charge des modules en RAM, ou un programme pour lequel la part du BIOS compte, le script d'aide `v32sim-addrprof.py` (le chapitre 2 dit où sont installés les scripts) nomme les adresses d'un profil à l'aide de plusieurs fichiers de débogage, un par région de la mémoire. Dans une session, `-p` active le profileur et la commande `profile` l'affiche à tout moment (`help profile`).

## Comparer deux compilations

v32opt réécrit l'assembleur d'un programme pour qu'il s'exécute en moins de cycles, et ne devrait rien changer d'autre. Les compteurs permettent de vérifier les deux moitiés de cette promesse. Exécutez chaque compilation avec les mêmes entrées, puis comparez les deux fichiers CSV avec `v32sim-statdiff.py`, un autre des scripts d'aide :

```sh
$ v32sim -r -q --fast --max-frames=1200 --input='START@30,A@60-1190' \
    --frame-stats=sfo.csv --frame-stats-top=0 bin/scrollerOpt.v32 </dev/null
$ v32sim-statdiff.py sf.csv sfo.csv --columns cycles,cpu_pct,gpu_pixels,draws,region_defs
frames: before 1200, after 1200
                             before: mean p95 max        after: mean p95 max      mean
cycles                    7522.78   10133   11311    7173.59    9308   10325     -4.6%
cpu_pct                      3.01       4       5       2.87       4       4     -4.6%
gpu_pixels              711230.38  749752  752120  711230.38  749752  752120     +0.0%
draws                       81.07     105     108      81.07     105     108     +0.0%
region_defs                455.29     588    3186     455.29     588    3186     +0.0%
```

4,6 % de cycles en moins, et les mêmes dessins, pixels et définitions de régions jusqu'au dernier : le jeu optimisé dessine exactement ce que dessine le jeu normal. (Une différence ici signifierait que les deux compilations se comportent différemment. Les tests du chapitre 12, exécutés sur les deux compilations, sont la vérification pour cela.) Starfall est écrit en assembleur à la main et ne laisse pas grand-chose à trouver à un optimiseur.

Le C donne davantage de matière à v32opt. Voici le jeu à défilement de la série v32cc, dans `v32cc/examples/scroller`, avec ses propres entrées (START, puis A maintenu, avec quelques changements de direction) pendant 1500 trames :

```text
cycles                   10740.32   20185   20739    8773.79   17105   17604    -18.3%
draws                       62.36     101     105      62.36     101     105     +0.0%
gpu_pixels              636613.05  864754  866306  636613.05  864754  866306     +0.0%
```

Les profils par fonction des deux compilations montrent d'où viennent les 18 % :

```text
plain build                                         optimized build
  3585792  22.3%  80 addresses  draw_ground           3321123  25.2%  83 addresses  draw_ground
  2312063  14.4%  91 addresses  shot_collide          2096566  15.9%  93 addresses  shot_collide
   988295   6.1%  50 addresses  text_at               1122490   8.5%  61 addresses  text_at
   717147   4.5%  35 addresses  overlap                668253   5.1%  33 addresses  overlap
   639772   4.0%   7 addresses  select_region          532141   4.0%  56 addresses  shots_update
   615771   3.8%  59 addresses  shots_update           503429   3.8%  49 addresses  shots_draw
   569150   3.5%  10 addresses  draw_region_at         454791   3.5% 130 addresses  ship_collide
   551045   3.4%  48 addresses  shots_draw             410145   3.1%  50 addresses  world_collide
```

(Les deux listes `--profile-top=8`, côte à côte.) `select_region` et `draw_region_at`, de petites fonctions appelées pour chaque dessin, ont disparu de la liste optimisée : v32opt les a intégrées en ligne dans leurs appelants, c'est pourquoi `text_at` a gagné des adresses et une part plus grande. Chaque fonction est aussi devenue moins coûteuse en valeur absolue ; `draw_ground` est passée de 3,59 à 3,32 millions d'instructions.

[`perf/compare.sh`](examples/perf/compare.sh) fait les deux exécutions et la comparaison en une seule commande, et `--fail-over` transforme la comparaison en test : il sort avec le code 1 quand la moyenne des cycles a augmenté de plus que le pourcentage donné. Lancez-le avec les compilations inversées, comme si la version optimisée était l'ancienne compilation et la version normale une modification de celle-ci :

```sh
$ ../../../v32sim/examples/perf/compare.sh bin/scrollerOpt.v32 bin/scroller.v32
frames: before 1200, after 1200
                             before: mean p95 max        after: mean p95 max      mean
cycles                    7173.59    9308   10325    7522.78   10133   11311     +4.9%
gpu_pixels              711230.38  749752  752120  711230.38  749752  752120     +0.0%
draws                       81.07     105     108      81.07     105     108     +0.0%
[statdiff] FAILED: mean cycles rose 4.9% (limit 2.0%)
$ echo $?
1
```

Dans un script de compilation, cette ligne arrête une modification qui ralentit le jeu avant que quiconque ait à s'en apercevoir en jouant. Les exécutions sont reproductibles (chapitre 12) : la même compilation donne donc les mêmes chiffres à chaque fois, et toute différence est due à la modification.

## Résumé

| Pour... | Utilisez |
|---|---|
| mesurer chaque trame | `--frame-stats=FILE` : CSV par trame, récapitulatif sur stderr |
| voir la charge du CPU et du GPU | les lignes `cpu:` et `gpu:` du récapitulatif (proportion de 250 000 cycles, de 2 073 600 pixels) |
| trouver les trames qui dépassent le budget | `end` = `b` dans le CSV ; `frames at 100%` ; `gpu.dropped` |
| trouver les régions coûteuses | le tableau des régions du récapitulatif, `--frame-stats-top=N`, `stats regions N` |
| exclure le logo du BIOS | `--frame-stats-skip=250` avec StandardBios |
| vérifier le budget dans un test | `expect stats gpu.dropped.max == 0`, `expect stats cpu.cycles.p95 < N` |
| trouver le code très actif | `--profile-top=N`, `--profile-by=function` |
| trouver qui dessine ou joue des sons | `--profile-event=gpu-draw`, `spu-write` |
| conserver un profil | `--profile-out=FILE`, `sort -k2,2nr` |
| comparer deux compilations | `--frame-stats` pour chacune, `v32sim-statdiff.py`, `--fail-over PCT` |

Toutes ces exécutions utilisaient `--fast`. Le chapitre 14 porte sur la vitesse : à quelle vitesse v32sim exécute un jeu, et comment raccourcir les longues exécutions sans changer ce qu'elles calculent.

---

← [12. Tester un jeu](12-testing-a-game.fr.md) · [Index](README.fr.md) · [14. Vitesse](14-speed.fr.md) →
