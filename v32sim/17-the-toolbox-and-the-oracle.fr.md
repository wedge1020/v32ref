[English](17-the-toolbox-and-the-oracle.md) | [Español](17-the-toolbox-and-the-oracle.es.md) | **Français**

# 17. La boîte à outils et l'oracle

v32sim est livré avec un dossier de scripts d'aide, et avec les sources d'un second ensemble de programmes, les **outils oracles**. Ceux-ci exécutent votre cartouche sur la logique de console propre à l'émulateur Vircon32, compilée sans modification et sans fenêtre. Ce chapitre couvre les deux :

- **La boîte à outils.** Des scripts qui compilent une cartouche avec ses fichiers de débogage, exécutent une cartouche qui se vérifie elle-même, lisent une variable après N trames, exécutent tout un dossier de cartouches et convertissent des scripts d'entrée du format d'un outil vers celui d'un autre.
- **L'oracle.** Compiler les outils, y exécuter une cartouche, et comparer ce qu'ils disent avec ce que dit v32sim : RAM, captures d'écran et traces du GPU.
- **Quand v32sim et l'émulateur ne sont pas d'accord.** Une procédure pour décider qui a tort.
- **Signaler un bogue**, avec pour exemples les trois bogues de v32sim découverts pendant la rédaction de cette série.

Les exemples sont dans [`examples/toolbox/`](examples/toolbox/) : une cartouche C qui se vérifie elle-même (`selftest.c`), un programme en assembleur avec quelques décalages inhabituels (`shift.asm`) et un script d'entrée pour Pong. [`build.sh`](examples/toolbox/build.sh) les compile (`make` dans ce dossier fait la même chose). Pong, Snake et Starfall, de la série v32as, servent aussi, compilés comme au chapitre 12.

> [!NOTE]
> Ce chapitre demande **v32sim `20261204-dev`** ou une version ultérieure. Avant cette version, les outils oracles ne pouvaient pas être compilés à partir d'un v32sim installé, et les scripts exigeaient un `StandardBios.v32` même là où v32sim avait lui-même un BIOS. Les deux problèmes ont été corrigés pendant la rédaction de ce chapitre ([plus bas](#signaler-un-bogue)).

## Sommaire

- [Où sont les outils](#où-sont-les-outils)
- [Compiler une cartouche avec ses fichiers de débogage : v32mkcart.sh](#compiler-une-cartouche-avec-ses-fichiers-de-débogage--v32mkcartsh)
- [Cartouches qui se vérifient elles-mêmes : v32sim-selfcheck.sh](#cartouches-qui-se-vérifient-elles-mêmes--v32sim-selfchecksh)
- [Lire une variable : v32sim-peek.sh](#lire-une-variable--v32sim-peeksh)
- [Beaucoup de cartouches à la fois : v32sim-corpus.py](#beaucoup-de-cartouches-à-la-fois--v32sim-corpuspy)
- [Les autres scripts](#les-autres-scripts)
- [L'oracle](#loracle)
- [Compiler les outils oracles](#compiler-les-outils-oracles)
- [Exécuter une cartouche sur l'oracle : v32orun](#exécuter-une-cartouche-sur-loracle--v32orun)
- [Comparer la RAM : refrun](#comparer-la-ram--refrun)
- [Comparer l'écran : v32shot](#comparer-lécran--v32shot)
- [Comparer le GPU : v32gpureplay](#comparer-le-gpu--v32gpureplay)
- [Quand v32sim et l'émulateur ne sont pas d'accord](#quand-v32sim-et-lémulateur-ne-sont-pas-daccord)
- [Signaler un bogue](#signaler-un-bogue)
- [Résumé](#résumé)

## Où sont les outils

Les scripts sont dans le dossier `tools/` de v32sim. L'endroit où ce dossier se retrouve dépend de la manière dont v32sim a été installé (chapitre 2) :

| Installé avec | Les outils sont dans |
|---|---|
| un zip de version décompressé dans `/usr/local/Vircon32/v32tools` | `/usr/local/Vircon32/v32tools/tools/v32sim/` |
| `make install` | `~/.local/lib/v32sim/tools/` |
| `make sysinstall` | `/usr/local/Vircon32/v32tools/v32sim/tools/` |
| rien (une copie des sources) | `tools/` de la copie |

Les sessions ci-dessous utilisent le premier, par l'intermédiaire d'une variable :

```sh
T=/usr/local/Vircon32/v32tools/tools/v32sim
```

Les scripts trouvent `v32sim` par `$V32SIM` ou le `PATH`, et le BIOS par `-B` ou `$V32BIOS`. Sans l'un ni l'autre, ils laissent v32sim choisir, comme il le fait de lui-même (chapitre 2). Ce sont des scripts shell et Python 3 ; rien n'est à compiler. Le document [TOOLS](https://github.com/wedge1020/v32sim/blob/main/docs/TOOLS.md) du projet contient un tableau « I want to... / tool » qui couvre tous les outils ; ce chapitre passe en revue ceux dont vous aurez le plus probablement besoin.

## Compiler une cartouche avec ses fichiers de débogage : v32mkcart.sh

`v32mkcart.sh` compile une cartouche à partir d'un seul fichier source, dans n'importe lequel des langages, avec tous les fichiers de débogage que lit v32sim, en utilisant la bonne chaîne d'outils pour le langage :

| Source | Chaîne |
|---|---|
| `.c` | `v32cc -g`, `v32as -g`, `packrom` |
| `.cpp` | `v32c++ -g`, `v32cc -g`, `v32as -g`, `packrom` |
| `.lua` | `v32lua -g`, `v32as -g`, `packrom` |
| `.asm` | `v32as -g`, `packrom` |

`-O LEVEL` exécute v32opt au milieu, `--stock` utilise plutôt les `compile` et `assemble` officiels, et `--cc-opt` transmet une option au compilateur. Tout va dans un seul dossier (`-o`), les fichiers de débogage à côté de la cartouche, là où v32sim les trouve.

[`selftest.c`](examples/toolbox/selftest.c) est une cartouche de test. Elle effectue sept vérifications de choses qu'un programmeur C pourrait mal comprendre sur Vircon32 :

```c
    check(1, sum_to(100) == 5050);
    a = -7; b = 2;
    check(2, a / b == -3);              /* la division entière arrondit vers zéro */
    check(3, a % b == -1);
    f = 2.75;
    check(4, (int)f == 2);              /* la conversion flottant vers entier tronque */
    f = -2.75;
    check(5, (int)f == -2);
    strcpy(result, "word machine");
    check(6, strlen(result) == 12);
    check(7, (1 << 4) == 16);
```

Compilée avec `-DWRONG_EXPECTATION`, la vérification 2 attend `-4` à la place, si bien qu'une copie de la cartouche échoue exprès. `build.sh` crée les deux :

```sh
$ sh $T/v32mkcart.sh -o bin selftest.c
/home/user/v32ref/v32sim/examples/toolbox/bin/selftest.v32
$ sh $T/v32mkcart.sh -o bin/wrong --cc-opt -DWRONG_EXPECTATION selftest.c
/home/user/v32ref/v32sim/examples/toolbox/bin/wrong/selftest.v32
$ ls bin
selftest.asm  selftest.asm.debug  selftest.asm.sym  selftest.v32  selftest.vbin  selftest.vbin.debug
selftest.vbin.sym  selftest.vbin.vars  selftest.xml  ...
```

## Cartouches qui se vérifient elles-mêmes : v32sim-selfcheck.sh

Un test qui s'exécute à l'intérieur de la cartouche a besoin d'un moyen de rendre compte de son résultat. La convention que partagent v32cxx, v32nix et V32DOS, et que lit `v32sim-selfcheck.sh` :

- la cartouche déclare `int test_errors = -1;` ;
- quand elle a terminé, elle donne pour valeur à cette globale le nombre de vérifications échouées ;
- puis elle s'arrête.

Comme la globale commence à -1, un plantage, un blocage ou une cartouche qui n'atteint jamais sa fin échouent aussi.

```text
$ $T/v32sim-selfcheck.sh bin/selftest.v32 bin/wrong/selftest.v32
pass selftest
FAIL selftest: v32sim status 0 (0 halted, 2 frame limit, 3 system error), test_errors = 1
2 cartridge(s), FAILED
$ echo $?
1
```

Le script exécute chaque cartouche en mode batch pendant 1200 trames au plus (`-F` change cela) et lit la globale avec `--dump` (chapitre 9). Il réussit quand le code de sortie de v32sim est 0 (arrêté) et que la globale vaut 0. `-g NAME` lit une autre globale, et `-M` donne à la cartouche une carte mémoire vierge. Un fichier `CART.input` à côté d'une cartouche est joué comme son entrée (un script d'entrée ; voir [vprof2cmd.py](#les-autres-scripts)).

Ajoutez `--oracle` et la même vérification s'exécute sur la logique de console de l'émulateur au lieu de v32sim :

```text
$ $T/v32sim-selfcheck.sh --oracle bin/selftest.v32
pass selftest
1 cartridge(s), all passed
```

Cela demande les outils oracles, compilés [plus bas](#compiler-les-outils-oracles). Quand un test réussit dans l'un et échoue dans l'autre, vous avez trouvé une différence entre v32sim et la console, ce qui est le sujet de la fin de ce chapitre.

## Lire une variable : v32sim-peek.sh

`v32sim-peek.sh CART SYMBOL [COUNT]` exécute une cartouche pendant 600 trames (`-F` pour changer) ou jusqu'à ce qu'elle s'arrête, puis affiche COUNT mots d'une globale C, un par ligne. `-t` les affiche plutôt sous forme de texte :

```text
$ $T/v32sim-peek.sh bin/selftest.v32 checks_run
7
$ $T/v32sim-peek.sh bin/wrong/selftest.v32 last_failed
2
$ $T/v32sim-peek.sh -t bin/selftest.v32 result 12
word machine
```

C'est `--dump` avec les options batch déjà choisies, pour la question « que contient cette variable après N trames ? ». `-s SCRIPT` joue d'abord un script d'entrée, et `-M CARD` insère une carte mémoire, créée vierge si le fichier n'existe pas, si bien qu'une deuxième exécution voit ce que la première a sauvegardé.

## Beaucoup de cartouches à la fois : v32sim-corpus.py

`v32sim-corpus.py` exécute un nombre quelconque de cartouches, chacune pendant le même nombre de trames, et les classe selon leur façon de se terminer :

| Statut | Signification |
|---|---|
| `OK` | elle a exécuté toutes les trames |
| `HALT` | elle s'est arrêtée avec HLT avant |
| `CPU_ERROR` | une erreur matérielle |
| `TRAP` | une cartouche traduite a atteint un piège (chapitre 16) |
| `TIMEOUT` | l'exécution a pris plus de `--timeout` secondes |
| `SIM_ERROR` | v32sim s'est arrêté pour une autre raison |

Pour celles qui ont tourné, il ajoute la charge du CPU et du GPU. Le voici sur les trois jeux, deux des programmes qui plantent du chapitre 6 et les deux cartouches de test :

```text
$ python3 $T/v32sim-corpus.py -F 600 --warmup 2 --input fixed -o out/corpus.csv --shots out/shots \
      ../../../v32as/examples/pong/bin/pong.v32 ../../../v32as/examples/snake/bin/snake.v32 \
      ../../../v32as/examples/scroller/bin/scroller.v32 ../crash/bin/average.v32 ../crash/bin/deep.v32 \
      bin/selftest.v32 bin/wrong/selftest.v32
cart                     status    frames  cpu avg  cpu p95  cpu max  overrun  gpu avg  gpu max
pong                     OK           598     0.44     0.58     0.58        0     5.89     6.18
snake                    OK           598     0.20     0.28     0.99        0     5.86     6.02
scroller                 OK           598     0.89     1.78     1.88        0    32.76    33.29
average                  CPU_ERROR                                                             
deep                     CPU_ERROR     57   100.00   100.00   100.00       57     0.00     0.00
selftest                 HALT                                                                  
selftest                 HALT                                                                  
```

L'exécution a pris à peine plus d'une seconde. Les options utilisées :

- **`--warmup 2`** exclut les deux premières trames des chiffres de charge. La valeur par défaut, 250, saute le logo du BIOS officiel ; avec le StubBios, la cartouche démarre à la trame 2, donc 2 est la bonne valeur ici.
- **`--input fixed`** appuie sur les mêmes boutons dans chaque cartouche (START à la trame 240 de la cartouche, A à la 300, etc.), si bien que les charges se comparent équitablement : la charge de Starfall est celle d'un jeu en cours de partie, et non celle de son écran titre.
- **`-o`** écrit le tableau au format CSV, avec les secondes qu'a prises chaque exécution et une colonne `detail`.
- **`--shots`** garde une capture d'écran de la dernière trame de chaque cartouche.

`deep` (la récursion incontrôlée du chapitre 6) a utilisé 100 % du CPU à chaque trame exécutée, 57 au total, avant le débordement de la pile.

Le corpus ne sait pas ce que signifie une cartouche de test : les deux `selftest` ne sont que `HALT`. Utilisez-le pour trouver lesquelles parmi de nombreuses cartouches plantent, se bloquent ou tournent trop lentement, par exemple toutes les cartouches que touche une modification du compilateur, et `v32sim-selfcheck.sh` pour trouver quels tests échouent.

## Les autres scripts

| Script | Ce qu'il fait | Vu au |
|---|---|---|
| `v32sim-statdiff.py` | compare les statistiques de trames de deux exécutions, échoue au-delà d'une limite | chapitre 13 |
| `v32sim-addrprof.py` | le profil d'adresses par fonction, à travers le BIOS, la cartouche et les modules chargés | chapitre 13 |
| `v32sim-statediff.py` | compare deux états de la machine sauvegardés, section par section | chapitre 8 |
| `vprof2cmd.py` | convertit un script d'entrée de l'oracle (ci-dessous) en commandes v32sim | ce chapitre |
| `v32io-script.py` | convertit des actions clavier et souris en un script d'entrée de l'oracle, avec les protocoles v32io | |
| `v32sim-session.py`, `v32sim-golden.sh` | sessions tapées face à un programme en mode texte (un shell, un moniteur) : taper une commande, attendre l'invite, comparer l'écran avec un fichier de référence | |
| `v32sim-check.sh` | toutes les suites de tests de v32sim à partir d'un même dossier de chaîne d'outils (`make check TC=DIR` dans les sources) | |
| `build-nogen.sh` | compile v32sim sans flex ni bison | chapitre 2 |

### Scripts d'entrée

Les outils oracles prennent leur entrée dans un **script**, un événement par ligne. Les trames sont comptées depuis la mise sous tension, logo du BIOS compris :

```text
# pong.script : un script d'entrée à la v32prof (trames depuis la mise sous tension, logo du BIOS compris)
0 connect 0 1
300 press 0 start
304 release 0 start
330 press 0 up
380 release 0 up
600 end
```

`vprof2cmd.py` le convertit en commandes d'une session v32sim (chapitre 10), si bien qu'un même script pilote les deux :

```text
$ python3 $T/vprof2cmd.py pong.script --frames 600
gamepad 0 connect
run 300
gamepad 0 start
run 4
gamepad 0 start
run 26
gamepad 0 up
run 50
gamepad 0 up
run 220
quit
```

> [!IMPORTANT]
> Gardez la ligne `0 connect 0 1`. Les manettes démarrent débranchées dans v32sim, `v32peek` et `v32prof`, mais `v32shot` branche de lui-même la manette 0. Sans cette ligne, un script appuie sur START dans `v32shot` et sur rien dans les autres. `vprof2cmd.py` (`20261204-dev`) vous en avertit :
>
> ```text
> vprof2cmd: warning: pong.script presses gamepad 0 at frame 300 but never connects it before: in v32sim (and v32peek / v32prof) the presses do nothing; add '0 connect 0 1' (v32shot plugs in gamepad 0 by itself)
> ```

## L'oracle

Le chapitre 1 a expliqué comment v32sim a été vérifié : par comparaison avec la logique de console propre au DesktopEmulator, les classes C++ (`V32Console`, `V32CPU`, `V32GPU`, ...) qu'exécute l'émulateur officiel, compilées sans fenêtre, sans périphérique de son ni manette. Ces programmes sont l'**oracle** : tout ce qu'ils font est, par définition, ce que fait la console, bizarreries comprises. La règle de v32sim est de les reproduire exactement, bizarreries comprises (le document [V32SIMGAPS](https://github.com/wedge1020/v32sim/blob/main/docs/V32SIMGAPS.md) du projet liste chaque différence trouvée et la manière dont elle a été résorbée).

L'oracle est plus lent à utiliser que v32sim : pas de débogueur, pas de points d'arrêt, pas de lignes de source. Il répond à une seule question, « que ferait la vraie console ? », et cela suffit pour trancher un désaccord.

```mermaid
flowchart LR
    cart[votre cartouche] --> sim[v32sim]
    cart --> ora[outils oracles<br/>la ConsoleLogic de l'émulateur]
    sim --> a[RAM, écran,<br/>flux du GPU]
    ora --> b[RAM, écran,<br/>flux du GPU]
    a --> cmp{identiques ?}
    b --> cmp
```

## Compiler les outils oracles

L'oracle se compile à partir des sources officielles [ComputerSoftware](https://github.com/vircon32/ComputerSoftware), que v32sim n'inclut pas. Il vous faut une copie de ces sources et un compilateur C++17 ; rien d'autre (ni SDL, ni OpenGL, ni OpenAL) :

```sh
$ git clone https://github.com/vircon32/ComputerSoftware ~/src/ComputerSoftware
$ sh $T/oracle/build.sh ~/src/ComputerSoftware
building compile...
building assemble...
building packrom...
skipping wav2vircon: needs SDL2 (only needed to pack sounds)
building v32orun...
building sysprof...
done: /usr/local/Vircon32/v32tools/tools/v32sim/oracle/bin
$ ls $T/oracle/bin
StandardBios.v32  assemble  compile  include  packrom  refrun  sysprof  v32gpureplay  v32orun  v32peek
v32prof  v32run  v32shot  vrun
```

Cela a pris 43 secondes ici. Un second argument place les outils dans un autre dossier ; `ONLY="v32orun" sh build.sh ...` ne compile que l'exécuteur et ses enveloppes (8 secondes). En plus des outils oracles, le dossier reçoit les `compile`, `assemble` et `packrom` officiels, ainsi que le `StandardBios.v32` officiel, dont les outils oracles ont besoin comme BIOS.

Les outils, tous un même programme (`v32orun`) sous plusieurs noms :

| Outil | Répond à |
|---|---|
| `v32orun` | exécuter une cartouche ; l'état à la fin, journaux du GPU et du SPU, pièges, un profil |
| `refrun` | les valeurs de mots de la RAM après N trames |
| `v32run` | exécuter jusqu'à HLT, un mot de la RAM (ce qu'utilise `v32sim-selfcheck.sh --oracle`) |
| `v32shot` | des captures d'écran à des trames choisies, avec un script d'entrée |
| `v32peek` | l'état du CPU et des mots de la RAM à une trame donnée, avec un script d'entrée |
| `v32prof` | la charge CPU et GPU par trame et les cycles par fonction, avec un script d'entrée |
| `v32gpureplay` | une trace du GPU et du SPU (chapitre 16) rejouée sur le GPU et le SPU de la console |
| `sysprof` | un profil de tout le système pour un système d'exploitation : BIOS, noyau et programmes |

## Exécuter une cartouche sur l'oracle : v32orun

```text
$ O=$T/oracle/bin
$ $O/v32orun --bios $O/StandardBios.v32 --cart bin/shift.v32 -f 400 -m 0x100,6
MEM 00000100 = 00000010 2.24207754e-44
MEM 00000101 = 00000001 1.40129846e-45
MEM 00000102 = 00000002 2.80259693e-45
MEM 00000103 = 0FFFFFFF 2.52435475e-29
MEM 00000104 = 00000000 0
MEM 00000105 = 12345678 5.69045661e-28
STATUS HALT frames=250 cycles=36146 ip=20000027 overruns=0 gpu_dropped=0
REGS R0=12345678 R1=FFFFFFDF R2=000000FB R3=00000000 R4=00000000 R5=00000000 ...
```

`-f 400` exécute jusqu'à 400 trames et `-m 0x100,6` affiche à la fin six mots à partir de `0x100`, en hexadécimal et en flottants. La ligne `STATUS` dit comment l'exécution s'est terminée : `HALT` à la trame 250, soit le logo du StandardBios (environ 248 trames) plus les deux trames du programme. `REGS` est le CPU à la fin. Son en-tête ([`tools/oracle/orun.cpp`](https://github.com/wedge1020/v32sim/blob/main/tools/oracle/orun.cpp)) documente chaque option.

Sur un programme qui plante, l'oracle montre seulement où le BIOS a laissé le CPU :

```text
$ $O/v32orun --bios $O/StandardBios.v32 --cart ../crash/bin/average.v32 -f 400
STATUS HALT frames=253 cycles=47534 ip=10000004 overruns=0 gpu_dropped=0
```

Le gestionnaire d'erreurs du StandardBios a dessiné son écran et s'est arrêté, en `0x10000004` dans le BIOS. v32sim en dit bien plus sur la même exécution (`[v32sim] system error 6 at IP=0x2000001A`, puis les outils du chapitre 6). Déboguez dans v32sim, et n'interrogez l'oracle que lorsque vous doutez de v32sim.

## Comparer la RAM : refrun

[`shift.asm`](examples/toolbox/shift.asm) effectue des décalages de valeurs inhabituelles et stocke les résultats dans les mots `0x100` à `0x105` de la RAM :

```asm
    mov   R0, 1
    mov   R1, 32
    shl   R0, R1                ; indéfini dans le C++ de l'émulateur
    mov   [0x101], R0
```

Le `SHL` de Vircon32 accepte n'importe quelle valeur de décalage ; une valeur négative décale vers la droite. L'émulateur l'exécute comme un décalage C++, et en C++ un décalage de 32 ou plus est **indéfini** : le résultat dépend du processeur sur lequel tourne l'émulateur. Un programme qui en dépend n'est pas portable d'un émulateur à l'autre, il vaut donc la peine de savoir ce que disent les deux.

`refrun BIOS CART FRAMES --dump N@HEXADDR` affiche N mots en décimal signé, un par ligne, ce qui est le même format que le `--dump` de v32sim (chapitre 9). Les deux peuvent donc être comparés avec `diff` :

```text
$ v32sim -r -q --fast --dump=6@0x100 bin/shift.v32 < /dev/null
16
1
2
268435455
0
305419896
$ $O/refrun $O/StandardBios.v32 bin/shift.v32 400 --dump 6@100
16
1
2
268435455
0
305419896
```

(`refrun` prend l'adresse en hexadécimal sans `0x`.) Ils sont d'accord : `1 << 32` vaut 1 et `1 << 33` vaut 2, parce qu'un processeur x86-64 n'utilise que les 5 bits de poids faible de la valeur de décalage. v32sim fait exprès la même chose. Sur un ordinateur ARM, l'émulateur lui-même pourrait donner 0 à la place : être d'accord avec l'oracle vous dit ce que fait la console *sur cet ordinateur*, et pour un comportement indéfini, ce n'est pas toute l'histoire. V32SIMGAPS consigne ces cas (G12) ; les autres mots sont ce que donne n'importe quelle machine.

Ce genre de comparaison, de nombreux programmes exécutés sur les deux et comparés mot par mot, est la manière dont v32sim a été testé (ses `tests/run_gaps.sh`, `run_fuzz.sh` et `run_romcheck.sh`).

## Comparer l'écran : v32shot

`v32shot BIOS CART SCRIPT PREFIX FRAME...` joue un script d'entrée et enregistre l'écran aux trames indiquées, sous forme de fichiers PPM. Le même script, passé par `vprof2cmd.py`, pilote v32sim, avec des captures d'écran ajoutées aux mêmes moments ([`pong-shots.cmd`](examples/toolbox/pong-shots.cmd)) :

```text
$ $O/v32shot $O/StandardBios.v32 ../../../v32as/examples/pong/bin/pong.v32 pong.script out/oracle 290 420
frame 290 -> out/oracle290.ppm
frame 420 -> out/oracle420.ppm
$ v32sim -q --fast -B $O/StandardBios.v32 ../../../v32as/examples/pong/bin/pong.v32 < pong-shots.cmd
[screenshot] wrote out/sim290.png
[screenshot] wrote out/sim420.png
```

Les deux exécutions utilisent le StandardBios, donc les trames sont comptées de la même manière. Un petit script Python qui lit les deux formats et compte les pixels qui diffèrent ([`imgdiff.py`](examples/toolbox/imgdiff.py)) a donné :

```text
$ python3 imgdiff.py out/oracle290.ppm out/sim290.png
identical
$ python3 imgdiff.py out/oracle420.ppm out/sim420.png
184 differ, in x 582..615 y 0..75
```

L'écran titre (trame 290) est identique. La trame 420, en cours de jeu, diffère autour de la raquette de droite et de la balle. Avant de soupçonner v32sim, vérifiez que les deux images montrent le même moment. Ce n'est pas le cas : `v32shot` numérote les trames à partir de 0, et le `run 420` de v32sim a exécuté 420 trames, donc la trame 419 de `v32shot` est la 420 de v32sim :

```text
$ $O/v32shot $O/StandardBios.v32 ../../../v32as/examples/pong/bin/pong.v32 pong.script out/oracle 419
frame 419 -> out/oracle419.ppm
$ python3 imgdiff.py out/oracle419.ppm out/sim420.png
identical
```

Chaque pixel de l'écran de jeu est le même dans le GPU logiciel de v32sim que dans celui de l'émulateur.

> [!TIP]
> Quand deux outils ne sont pas d'accord sur une image en mouvement, comparez quelques trames de chaque côté avant toute autre chose. Un décalage de un dans la numérotation des trames ressemble exactement à un petit bogue.

## Comparer le GPU : v32gpureplay

Le chapitre 16 a enregistré 400 trames des traces du GPU et du SPU de Pong. `v32gpureplay` les fournit à la logique GPU et SPU propre à la console et rapporte ce que cette logique en a fait :

```text
$ cd ../traces && ./record.sh
$ $O/v32gpureplay out/pong.gtr --spu out/pong.str
frames 401  gpu writes 187794  spu writes 26
gpu draws 8540 dropped 0 clears 400 pixels 1224118
replay time per frame (us, the console logic with empty host callbacks): mean 10.5  p95 14.2  max 116.4  over 16667 us: 0
```

Les statistiques de trames de v32sim pour la même exécution (chapitre 13) concordent :

- **Dessins :** la colonne `draws` totalise les mêmes 8540.
- **Dessins abandonnés :** 0 dans les deux.
- **Pixels :** la colonne `gpu_pixels` totalise 47 304 118. C'est 1 224 118 plus les 400 effacements à 115 200 chacun : v32sim impute un effacement au budget de pixels, alors que le `pixels` du rejeu ne compte que les dessins.

Une trace n'a besoin ni de cartouche ni de CPU, c'est donc la manière la plus réduite de montrer un problème de GPU à quelqu'un : « ce flux de commandes dessine X sur la console et Y dans v32sim ».

## Quand v32sim et l'émulateur ne sont pas d'accord

Un programme fonctionne dans l'émulateur et pas dans v32sim, ou l'inverse. Suivez ces étapes dans l'ordre ; la plupart des désaccords se règlent avant l'étape 4.

1. **Comparez la même chose.**
   - **La même compilation :** la cartouche que vous lancez dans l'émulateur est celle que vous déboguez, et non une copie plus ancienne ou optimisée.
   - **Le même BIOS :** lancez v32sim avec `-B` et le StandardBios, comme le fait l'émulateur.
   - **Le même moment :** les numéros de trame diffèrent d'un outil à l'autre, comme ci-dessus, et le logo du StandardBios décale tout d'environ 248 trames (chapitre 1).
   - **La même entrée :** un script d'entrée, pas vos mains.
2. **Éliminez ce qui change d'une exécution à l'autre.** Le générateur aléatoire, l'horloge et le compteur de cycles diffèrent d'une exécution à l'autre s'ils ne sont pas fixés. Cela veut dire `--seed`, `--fixed-clock` et `--fixed-cycles` dans v32sim (chapitre 9), et `--fixed-time` dans les outils oracles. Un programme qui lit `RNG_CurrentValue` ne fera pas deux fois la même chose dans l'émulateur non plus.
3. **Interrogez l'oracle.** Exécutez la même cartouche, le même BIOS et le même script sur les outils oracles et comparez la RAM (`refrun`, `v32peek`), l'écran (`v32shot`) ou le flux du GPU (`--gpu-trace` et `v32gpureplay`).
   - Si l'**oracle est d'accord avec v32sim**, l'émulateur que vous avez utilisé diffère de la logique de console officielle. Il peut s'agir d'une version plus ancienne ou d'un autre émulateur (le cœur libretro, une version web), ou de quelque chose d'extérieur à la logique de console (pilotes vidéo, minutage sur un hôte lent). La cartouche peut aussi dépendre d'un comportement indéfini, comme ci-dessus.
   - Si l'**oracle est d'accord avec l'émulateur**, c'est v32sim qui a tort. Passez à l'étape 4.
4. **Réduisez.** Ramenez le programme au plus petit nombre d'instructions qui sont toujours en désaccord, comme `shift.asm` le fait pour les décalages. Consultez [V32SIMGAPS](https://github.com/wedge1020/v32sim/blob/main/docs/V32SIMGAPS.md) pour voir s'il s'agit d'une différence connue. Si ce n'est pas le cas, signalez-la.

Si les résultats flottants diffèrent entre votre ordinateur et un autre, lancez v32sim avec `--host-math` (chapitre 1) pour le comparer à un oracle compilé sur votre ordinateur. Pour le son, `v32orun --audio=FILE` écrit la sortie de la logique de console elle-même en stéréo 16 bits brute, 735 échantillons par trame, à mettre en regard des échantillons du `--audio` de v32sim (chapitre 16).

L'oracle tranche la question parce qu'il est le propre code de l'émulateur. La seule exception est le rendu : l'émulateur dessine avec OpenGL, que l'oracle laisse de côté, et `v32shot` utilise son propre rastériseur logiciel. Que les quadrilatères pivotés et mis à l'échelle soient identiques au pixel près n'a jamais été vérifié (V32SIMGAPS G14) ; la comparaison de Pong ci-dessus n'utilise ni l'un ni l'autre. Pour un doute sur un dessin pivoté ou mis à l'échelle, comparez aussi avec une capture d'écran du véritable émulateur.

## Signaler un bogue

Un rapport est utile quand le mainteneur peut reproduire le problème sans poser de questions. Pour v32sim, ouvrez un ticket sur [github.com/wedge1020/v32sim](https://github.com/wedge1020/v32sim/issues) avec :

- **`v32sim --version`**, le système d'exploitation, et la manière dont v32sim a été installé (zip de version, `make install`, sources) ;
- **la ligne de commande et la session** : le fichier `.cmd`, ou les commandes tapées, et ce que v32sim a affiché ;
- **ce que vous attendiez, et pourquoi** : ce que fait l'oracle ou l'émulateur, avec sa sortie ;
- **la plus petite cartouche qui montre le problème**, avec sa source. Une cartouche qui se vérifie elle-même (`test_errors`) ou une comparaison `refrun` transforme le rapport en un test qui peut rester dans les suites de v32sim ;
- pour un problème d'affichage ou de son, **la trace du GPU ou du SPU** (`--gpu-trace`, `--spu-trace`, chapitre 16), et pour un problème long à atteindre, **un état sauvegardé** (`save`, chapitre 8) ;
- pour une cartouche traduite, **les fichiers V32TRACE** (chapitre 16).

La rédaction de cette série a mis au jour trois problèmes de v32sim, corrigés dans `20261204-dev`. Chacun montre ce qu'un rapport doit dire.

**Une sortie écrite par-dessus une cartouche.** Le chapitre 13 a mesuré Starfall avec `--frame-stats` et, à un moment, a oublié le nom du fichier, dans une commande de cette forme :

```text
$ v32sim -r -q --fast --max-frames=1200 --frame-stats bin/scroller.v32
```

L'option a pris `bin/scroller.v32` comme fichier de sortie, v32sim a exécuté le BIOS seul (plus aucune cartouche ne restait sur la ligne de commande), et a écrit le CSV par-dessus la cartouche. Le rapport donnait la commande, le résultat (la cartouche remplacée par un fichier CSV) et l'attente : une option de sortie ne devrait jamais détruire un fichier Vircon32. v32sim refuse désormais avant de s'exécuter :

```text
$ v32sim -r -q --fast --max-frames=10 --frame-stats bin/scroller.v32
[ERROR] --frame-stats 'bin/scroller.v32': that is a Vircon32 file (cartridge, BIOS, memory card, ROM, texture or sound), not an output file. Did you leave out the output file name? (--frame-stats=FILE)
```

La même vérification couvre maintenant tous les autres fichiers de sortie qu'écrit v32sim : captures d'écran, `stats save`, traces, états sauvegardés.

**L'oracle ne pouvait pas être compilé à partir d'un v32sim installé.** La première tentative de [Compiler les outils oracles](#compiler-les-outils-oracles) pour ce chapitre s'est terminée par :

```text
building v32orun...
/usr/local/Vircon32/v32tools/tools/v32sim/oracle/orun.cpp:110:10: fatal error: ../../inc/portable.h: No such file or directory
```

Le rapport donnait la méthode d'installation (le zip de version), la commande et l'erreur. La cause était un en-tête qui n'existe que dans l'arborescence des sources. Le correctif en place une copie à côté de `build.sh` dans chaque disposition installée.

**Deux sortes de scripts d'entrée.** La comparaison de Pong a d'abord montré l'écran titre de v32sim face au jeu de l'oracle : les appuis allaient à une manette débranchée dans v32sim, parce que seul `v32shot` branche de lui-même la manette 0. Celui-là était une différence entre outils, et non un résultat faux. Le correctif est l'avertissement de `vprof2cmd.py`, la remarque dans son aide, et l'[encadré Important](#scripts-dentrée) plus haut.

## Résumé

| Pour | Utilisez |
|---|---|
| compiler une cartouche avec tous les fichiers de débogage, quel que soit le langage | `v32mkcart.sh [-o DIR] [-O LEVEL] [--cc-opt OPT] SRC` |
| exécuter des cartouches de test (`test_errors`) | `v32sim-selfcheck.sh CART...`, `--oracle` pour l'avis de la console |
| lire une globale après N trames | `v32sim-peek.sh [-F N] [-t] CART SYMBOL [COUNT]` |
| exécuter beaucoup de cartouches : plantage, blocage, charge | `v32sim-corpus.py [-F N] [--warmup N] [--input fixed] [-o CSV] [--shots DIR] CART...` |
| utiliser un script d'entrée de l'oracle dans v32sim | `vprof2cmd.py SCRIPT > session.cmd` (commencez le script par `0 connect 0 1`) |
| compiler l'oracle | `sh oracle/build.sh COMPUTERSOFTWARE [OUTDIR]` |
| exécuter une cartouche sur la logique de console | `v32orun --bios B --cart C [-f N] [-m ADDR,N]` |
| comparer la RAM | `refrun BIOS CART FRAMES --dump N@HEX` face à `v32sim --dump=N@ADDR` |
| comparer l'écran | `v32shot BIOS CART SCRIPT PREFIX FRAME...` face à `screenshot` (la trame F y est la F+1 d'une session v32sim) |
| comparer le GPU et le SPU | `v32gpureplay GPU.trace --spu SPU.trace` face à `--frame-stats` |
| trancher un désaccord | même compilation, même BIOS, même moment et même entrée ; générateur aléatoire et horloge fixés ; puis l'oracle ; puis réduire |

Le chapitre 18 rassemble en quelques pages les commandes, options, formats et codes de sortie de toute la série.

---

← [16. Aides au langage et traces](16-language-aids-and-traces.fr.md) · [Index](README.fr.md) · [18. Aide-mémoire](18-quick-reference.fr.md) →
