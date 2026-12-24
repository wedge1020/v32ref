[English](12-testing-a-game.md) | [Español](12-testing-a-game.es.md) | **Français**

# 12. Tester un jeu

Les chapitres 9 à 11 ont fourni les pièces : des scripts batch qui vérifient et fixent un code de sortie, des entrées par trame, des captures d'écran et l'écran texte. Ce chapitre les assemble en une suite de tests pour trois jeux de la série v32as, **Pong**, **Snake** et **Starfall** (le jeu à défilement). Il y ajoute ensuite un test de fumée qui exécute chaque cartouche des tutoriels et vérifie comment chacune se termine.

La suite se trouve dans [`examples/tests/`](examples/tests/) :

| Fichier | Contenu |
|---|---|
| [`run-tests.sh`](examples/tests/run-tests.sh) | exécute chaque test et affiche `PASS` ou `FAIL` pour chacun ; le code de sortie est le nombre d'échecs |
| `pong/*.cmd`, `snake/*.cmd`, `starfall/*.cmd` | les scripts batch : quoi exécuter, quoi vérifier |
| `golden/*.png` | les captures d'écran de référence |
| [`smoke.sh`](examples/tests/smoke.sh), [`smoke-expect.txt`](examples/tests/smoke-expect.txt) | le test de fumée, et les cartouches censées planter |

Les jeux doivent d'abord être construits, dans leurs dossiers (`./Make.sh` après v32as, comme au chapitre 10, ou `make examples` à la racine de v32ref). `make test` à la racine de v32ref exécute la suite, puis le test de fumée.

## Sommaire

- [Que tester](#que-tester)
- [Rendre les exécutions reproductibles](#rendre-les-exécutions-reproductibles)
- [Un test, c'est un script et un code de sortie](#un-test-cest-un-script-et-un-code-de-sortie)
- [Pong : l'écran titre, deux joueurs, une partie perdue](#pong--lécran-titre-deux-joueurs-une-partie-perdue)
- [Snake : la nourriture, un mur et la carte mémoire](#snake--la-nourriture-un-mur-et-la-carte-mémoire)
- [Starfall : tirer, perdre, et le budget du GPU](#starfall--tirer-perdre-et-le-budget-du-gpu)
- [Les captures d'écran de référence](#les-captures-décran-de-référence)
- [Le lanceur](#le-lanceur)
- [Quand un test échoue](#quand-un-test-échoue)
- [Les mêmes tests sur une autre compilation](#les-mêmes-tests-sur-une-autre-compilation)
- [Un test de fumée pour chaque cartouche](#un-test-de-fumée-pour-chaque-cartouche)
- [Résumé](#résumé)

## Que tester

Un jeu est difficile à tester de l'extérieur : les parties intéressantes demandent un joueur, et leur résultat est une image. v32sim peut tenir le rôle du joueur et lire plus que l'image. Il y a trois sortes de vérifications, de la moins coûteuse à la plus fragile :

1. **Le programme est-il arrivé là ?** `--expect-reach LABEL` (chapitre 9) : un point a été marqué, la partie s'est terminée. Il ne demande que les étiquettes et survit à la plupart des modifications du jeu.
2. **L'état est-il juste ?** `expect` sur des mots de RAM : le score, les vies, l'écran affiché. Il demande la disposition de la RAM, que documentent les sources des jeux.
3. **L'apparence est-elle juste ?** Une capture d'écran comparée octet par octet à une autre connue pour être bonne. Elle attrape ce que les deux premières ne peuvent pas voir (un sprite dessiné au mauvais endroit, une mauvaise couleur), et échoue à *toute* modification de l'image, voulue ou non.

Une bonne suite contient beaucoup des deux premières et quelques-unes de la troisième.

## Rendre les exécutions reproductibles

Un test doit donner le même résultat à chaque fois. Une exécution de v32sim avec la même cartouche, le même BIOS, les mêmes options et les mêmes entrées est la même exécution, au dernier cycle et au dernier pixel près, à une exception : ce que le programme lit du monde extérieur. Le chapitre 9 les a énumérés : la date et l'heure (`--fixed-clock`), le compteur de cycles (`--fixed-cycles`), et un générateur aléatoire qui démarre à 1 à chaque réinitialisation, sauf si `--seed` en décide autrement.

Les trois jeux sont des cas faciles. Chacun initialise son générateur aléatoire à partir de `TIM_FrameCounter` quand on appuie sur START : les mêmes entrées donnent donc la même partie. C'est aussi pourquoi les tests utilisent StubBios : avec StandardBios, le compteur de trames a environ 250 trames d'avance au moment de l'appui, la graine diffère, et donc aussi l'emplacement de la nourriture dans Snake et les services de Pong. Les entrées comptent en trames de cartouche, elles ne changent donc pas avec le BIOS, mais le jeu, lui, changerait. Si un test doit tourner avec les deux BIOS, vérifiez des choses qui ne dépendent pas de la graine, ou donnez au programme la même graine avec `--seed`, pour un jeu qui ne se réinitialise pas lui-même.

## Un test, c'est un script et un code de sortie

Chaque test de la suite est une commande v32sim qui se termine avec le code 0 quand tout va bien. La plupart sont des sessions batch (chapitre 9) : `-q`, les entrées sur la ligne de commande (chapitre 10), les commandes dans un fichier `.cmd` donné avec `-C` :

```sh
v32sim -q --fast --input='START@30,UP@40-80' -C pong/lose.cmd bin/pong.v32
```

La session s'exécute, vérifie, et s'arrête à sa première vérification échouée avec le code 1. Quand elle atteint la fin du fichier, toutes les vérifications ont réussi : code 0.

## Pong : l'écran titre, deux joueurs, une partie perdue

La RAM de Pong, d'après le début de `pong.asm` : les raquettes en 0 et 1, la balle de 2 à 5, puis `V_STATE` en 7 (0 titre, 1 service, 2 jeu, 3 point, 4 fin), `V_WINNER` en 9, les deux scores en 0x0B et 0x0C, `V_PLAYERS` en 0x0D. `label` donne un nom à chaque mot : les vérifications se lisent comme des phrases, et un échec nomme le mot.

[`pong/title.cmd`](examples/tests/pong/title.cmd) vérifie l'écran titre. C'est le seul endroit où le texte de Pong est sur la grille de la police (chapitre 11), et le test s'en sert :

```text
# Pong's title screen: one player is chosen, and nothing moves until START.
label 0x00000007 state
label 0x0000000D players
run 20
expect state == 0
expect players == 1
expect console "> 1 PLAYER <"
```

[`pong/two.cmd`](examples/tests/pong/two.cmd) est l'exécution à deux joueurs du chapitre 10, transformée en vérifications. Il s'exécute avec `--input='DOWN@10,START@20,UP@30-49' --input2='DOWN@30-49'` :

```text
label 0x00000000 left_y
label 0x00000001 right_y
label 0x00000007 state
label 0x0000000D players
run 60
expect players == 2
expect state == 1
expect left_y == 28
expect right_y == 268
```

À la trame 60 de la console, le jeu en est encore au service (état 1) : la balle attend 60 trames au milieu.

[`pong/lose.cmd`](examples/tests/pong/lose.cmd) joue une partie entière. Avec `--input='START@30,UP@40-80'`, la raquette gauche monte en haut et y reste, et l'ordinateur gagne 7 à 0. La partie est terminée (état 4) avant la trame 2000 :

```text
label 0x00000007 state
label 0x00000009 winner
label 0x0000000B score_left
label 0x0000000C score_right
run 2000
expect state == 4
expect winner == 2
expect score_left == 0
expect score_right == 7
```

Ce seul test couvre le service, le marquage des points, la raquette de l'ordinateur, la fin d'une partie et le vainqueur. Une partie entière prend environ 0,1 seconde avec `--fast`.

Le quatrième test de Pong est la commande d'une ligne du chapitre 9, conservée telle quelle : `--expect-reach _award_point` avec les mêmes entrées.

## Snake : la nourriture, un mur et la carte mémoire

Snake démarre avec la tête sur la case (11, 8), orientée vers la droite, et avance d'une case toutes les 10 trames. Avec START à la trame 10 de la cartouche, le premier morceau de nourriture tombe sur la case (12, 0) : juste au-dessus de la case qu'atteint la tête à son premier déplacement. `UP@22-24`, entre le premier et le second déplacement, envoie donc le serpent vers le haut jusqu'à la nourriture, puis dans le mur du haut. (Cela a été trouvé comme le chapitre 10 a trouvé les entrées de Pong : en vidant la RAM, `--dump=17`, à quelques trames.)

[`snake/eat.cmd`](examples/tests/snake/eat.cmd), lancé avec `-M card.bin --input='START@10,UP@22-24'` :

```text
label 0x0000000A state
label 0x0000000C eaten
label 0x0000000D score
label 0x0000000E best
run 30
expect state == 1
run 100
expect eaten == 1
expect score == 10
expect best == 10
expect state == 2
```

Snake garde son meilleur score sur la carte mémoire. `-M FILE` insère une carte, et v32sim réécrit dans le fichier les modifications de la carte. Une deuxième exécution avec la même carte doit donc démarrer avec le meilleur score déjà connu. Voici [`snake/best.cmd`](examples/tests/snake/best.cmd), avec `-M card.bin` et sans entrée :

```text
label 0x0000000A state
label 0x0000000E best
run 5
expect state == 0
expect best == 10
```

Les deux tests dépendent l'un de l'autre, et d'une carte vierge au départ : le lanceur en crée une nouvelle à chaque fois avec le `make_card.py` de la série v32as. Un troisième test, `snake/wall`, est un `--expect-reach _game_over` avec START seul : un serpent qui ne tourne jamais heurte le mur de droite à la trame 222 de la console.

## Starfall : tirer, perdre, et le budget du GPU

La RAM de Starfall commence par `VAR_STATE` (0 titre, 1 jeu, 2 fin), puis le compteur de trames, le score en 3, les vies en 4, le niveau et `VAR_WON` en 6 (voir `defs.inc`).

[`starfall/fire.cmd`](examples/tests/starfall/fire.cmd), avec `--input='START@30,A@60-600'` (le canon tire tant que A est maintenu) :

```text
label 0x00000000 state
label 0x00000003 score
label 0x00000004 lives
run 400
expect state == 1
expect score > 0
expect lives == 3
expect stats gpu.dropped.max == 0
```

La dernière ligne est un test de performance. `stats` compte ce qu'a fait le GPU à chaque trame. `gpu.dropped` est le nombre de dessins abandonnés parce que le budget de pixels de la trame était épuisé, et `.max` sa plus grande valeur sur l'exécution. Un niveau devenu trop chargé pour la console fait échouer ce test, même s'il a l'air correct sur une capture d'écran d'un moment calme. Il en va de même pour `cpu.cycles.max` et le budget du CPU de 250 000 cycles par trame.

Le score est vérifié avec `> 0` plutôt qu'avec un nombre exact : un test qui ne vérifie que ce qu'il veut dire (« tirer rapporte des points ») n'a pas besoin d'être modifié quand une version ultérieure donne plus de points par ennemi.

[`starfall/idle.cmd`](examples/tests/starfall/idle.cmd), avec START seul : un vaisseau inactif perd ses trois vies, et l'écran de fin affiche GAME OVER (`VAR_WON` 0) avant la trame 1100.

## Les captures d'écran de référence

Quatre écrans sont conservés dans [`golden/`](examples/tests/golden/) : l'écran titre de Pong (trame 10 de la cartouche) et une partie (trame 120), Snake juste après avoir mangé (trame 110), Starfall en jeu (trame 200). Chaque test reprend la même capture d'écran et compare les fichiers avec `cmp` :

```sh
v32sim -r -q -x --fast --max-frames=210 --noextra --screenshot-at=200 --screenshot-file=out/starfall-play.png \
    --input='START@30,A@60-600' bin/scroller.v32 < /dev/null
cmp -s out/starfall-play.png golden/starfall-play.png
```

![golden/starfall-play.png : Starfall à la trame 200 de la cartouche, en train de tirer](examples/tests/golden/starfall-play.png)

Comparer des fichiers PNG octet par octet fonctionne parce que v32sim écrit les mêmes octets pour les mêmes pixels, sur n'importe quel hôte. `--noextra` garantit qu'une grille ou des contours activés ailleurs (dans une enveloppe `V32SIM`, par exemple) ne se retrouvent pas dans l'image.

`./run-tests.sh --golden` réécrit les captures d'écran de référence. Ne le lancez qu'après avoir regardé les nouvelles images : il fait du jeu actuel la référence, bogues compris.

## Le lanceur

[`run-tests.sh`](examples/tests/run-tests.sh) est un simple script shell. Trois fonctions font le travail :

- `check NAME STATUS COMMAND...` exécute une commande en envoyant sa sortie dans `out/NAME.log`, et réussit si le code de sortie vaut STATUS ;
- `session NAME CART OPTIONS...` est un `check` pour `v32sim -q --fast OPTIONS -C NAME.cmd CART` ;
- `shot NAME CART FRAME OPTIONS...` prend une capture d'écran et la compare avec `golden/NAME.png`.

Les tests eux-mêmes tiennent chacun en une ligne :

```sh
session pong/title "$PONG"
session pong/two   "$PONG" --input='DOWN@10,START@20,UP@30-49' --input2='DOWN@30-49'
session pong/lose  "$PONG" --input='START@30,UP@40-80'
check   pong/point 0 "$V32SIM" -r -q -x --fast --max-frames=600 --expect-reach _award_point \
                       --input='START@30,UP@40-80' "$PONG"
...
shot starfall-play "$STARFALL" 200 --input='START@30,A@60-600'
```

```text
$ ./run-tests.sh
PASS  pong/title
PASS  pong/two
PASS  pong/lose
PASS  pong/point
PASS  snake/wall
PASS  snake/eat
PASS  snake/best
PASS  starfall/fire
PASS  starfall/idle
PASS  shot-pong-title
PASS  shot-pong-play
PASS  shot-snake-eat
PASS  shot-starfall-play
13 passed, 0 failed
```

Toute la suite prend environ une demi-seconde. Son code de sortie est le nombre d'échecs : `make`, un point d'accroche (*hook*) git ou une tâche d'intégration continue peuvent donc la lancer telle quelle.

## Quand un test échoue

Un `expect` échoué nomme le mot, la valeur trouvée et la valeur attendue, sur stderr, que le lanceur garde dans le journal et affiche. Ici, `snake/best.cmd` a été modifié pour attendre un meilleur score de 20 :

```text
FAIL  snake/best: exit status 1, expected 0
      [expect] FAILED: [0x0000000E] == 0x00000014 (the two sides are 0x0000000A and 0x00000014)
```

Une capture d'écran qui diffère indique quels fichiers regarder :

```text
FAIL  shot-pong-title: out/pong-title.png differs from golden/pong-title.png
      [screenshot] frame 10: wrote out/pong-title.png
```

Pour en trouver la raison, relancez à la main la commande du test, sans `-q`, et arrêtez-vous là où ça se passe mal : un point d'arrêt (chapitre 5) sur la routine qui aurait dû s'exécuter, un point de surveillance (chapitre 5) sur le mot qui contient la mauvaise valeur, `screengrid` et `highlight` (chapitre 11) sur la capture d'écran. Le test donne les entrées et la trame exactes, ce qui est l'essentiel de ce qu'il faut.

## Les mêmes tests sur une autre compilation

Les tests utilisent des étiquettes et des adresses de RAM, pas des adresses de code. Ils réussissent donc aussi sur toute compilation du même source qui garde ses variables au même endroit. `OPT=Opt` les exécute sur les jumeaux optimisés (`pongOpt.v32` et les autres, issus de `make examples OPT=1`) :

```text
$ OPT=Opt ./run-tests.sh | tail -n 1
13 passed, 0 failed
```

Les captures d'écran sont identiques elles aussi : v32opt a modifié le code, pas ce qu'il dessine. C'est un bon usage d'une suite : quand une nouvelle version d'un assembleur, d'un compilateur ou d'un optimiseur sort, les tests disent si les jeux se jouent toujours de la même façon. `GAMES=DIR` fait pointer la suite vers des jeux construits ailleurs (avec la même disposition de la RAM), et `V32SIM=PATH` vers un autre v32sim.

## Un test de fumée pour chaque cartouche

Les tutoriels comptent des centaines de cartouches d'exemple, et la plupart n'ont rien d'autre à vérifier que « ça tourne ». [`smoke.sh`](examples/tests/smoke.sh) exécute chaque `bin/*.v32` des exemples de v32as, v32cc et v32sim pendant 300 trames, sans entrée, et regarde le code de sortie de `-x` : 0 (arrêt) ou 2 (toujours en cours) conviennent ; 3, une erreur du CPU, ne convient pas.

Sa première exécution a trouvé 20 échecs, tous voulus : les exemples de plantage de v32sim lui-même au chapitre 6, les démonstrations d'erreurs du CPU et de carte mémoire absente de la série v32as, des démonstrations du préprocesseur qui ne sont pas des programmes et dépassent leur fin, et un BIOS fait maison, qui n'est pas du tout une cartouche (code 21). Un test de fumée a besoin d'une liste de telles exceptions, sinon on l'ignore après sa première exécution au rouge. [`smoke-expect.txt`](examples/tests/smoke-expect.txt) donne à chacune le code avec lequel elle doit se terminer :

```text
# v32sim's crash examples (chapter 6): every one of them crashes on purpose
*/crash/bin/*.v32                       3
...
*/ch16-advanced/mybios/bin/bios.v32     21
```

Ainsi, un exemple de plantage qui cesse de planter est lui aussi un échec.

```text
$ ./smoke.sh
399 cartridges, 0 failed
```

Un test qu'on exécute aussi avec `--dirty-ram` ([chapitre 9](09-scripts-and-batch-mode.fr.md#des-exécutions-qui-se-répètent)) repère un programme qui compte sur une RAM à zéro.

Cela prend environ 20 secondes. Donnez-lui des dossiers pour n'exécuter que ceux-ci (`./smoke.sh ../crash`), et `FRAMES=1000` pour des exécutions plus longues.

## Résumé

| Pour... | Utilisez |
|---|---|
| vérifier qu'une partie du programme s'exécute | `--expect-reach LABEL` |
| vérifier l'état | un `.cmd` avec `label`, `run N` et `expect`, lancé avec `-q --input=... -C FILE` |
| tester une sauvegarde sur la carte mémoire | deux exécutions avec le même `-M card.bin`, à partir d'une carte vierge |
| tester le budget d'une trame | `expect stats gpu.dropped.max == 0`, `expect stats cpu.cycles.max < N` |
| comparer l'écran à une référence | `--screenshot-at=N --noextra`, puis `cmp` |
| garder des exécutions reproductibles | StubBios, entrées scriptées, `--seed`, `--fixed-clock`, `--fixed-cycles` |
| exécuter chaque cartouche | `smoke.sh`, avec une liste de plantages attendus |

Le chapitre 13 mesurera où passe la trame d'un jeu : statistiques de trames, coûts du GPU et profileur.

---

← [11. Voir l'écran](11-seeing-the-screen.fr.md) · [Index](README.fr.md) · [13. Performances](13-performance.fr.md) →
