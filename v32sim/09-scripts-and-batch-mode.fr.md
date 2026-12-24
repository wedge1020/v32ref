[English](09-scripts-and-batch-mode.md) | [Español](09-scripts-and-batch-mode.es.md) | **Français**

# 9. Scripts et mode batch

Jusqu'ici, chaque session était un fichier de commandes envoyé à l'invite, et vous lisiez la transcription après coup. Ce chapitre renverse les rôles : le fichier s'exécute sans vous, n'affiche que ce qu'on lui a demandé, vérifie ce qu'il trouve, et dit au shell (ou à `make`, ou à une tâche d'intégration continue) si tout était juste, par son **code de sortie**. Un test n'est rien d'autre que cela, et le chapitre 12 en tire une suite de tests.

Les programmes sont `tally`, du [chapitre 3](03-first-session.fr.md), et un nouveau, `lucky`, dans [`examples/lucky/`](examples/lucky/). Les sessions sont dans [`examples/tally/sessions/`](examples/tally/sessions/). Construisez `lucky` comme les autres :

```sh
$ cd examples/lucky
$ v32as -g --build-scripts -o obj/lucky.vbin lucky.asm && ./Make.sh | tail -n 1
BUILD SUCCESSFUL
```

## Sommaire

- [D'une session à un script : -q](#dune-session-à-un-script---q)
- [D'où viennent les commandes](#doù-viennent-les-commandes)
- [stdout et stderr](#stdout-et-stderr)
- [Vérifier : expect](#vérifier--expect)
- [Quand une vérification échoue](#quand-une-vérification-échoue)
- [Attendre avec une limite : until et timeout](#attendre-avec-une-limite--until-et-timeout)
- [Choisir le code de sortie : quit N](#choisir-le-code-de-sortie--quit-n)
- [Exécutions sans affichage : -r et -x](#exécutions-sans-affichage---r-et--x)
- [Les codes de sortie](#les-codes-de-sortie)
- [Lire la RAM à la fin : --dump](#lire-la-ram-à-la-fin----dump)
- [Le programme est-il arrivé là : --expect-reach](#le-programme-est-il-arrivé-là----expect-reach)
- [Des exécutions qui se répètent](#des-exécutions-qui-se-répètent)
- [Résumé](#résumé)

## D'une session à un script : -q

[`sessions/check.cmd`](examples/tally/sessions/check.cmd) exécute `tally` pendant deux secondes et vérifie son horloge :

```text
# chapter 9: two seconds of tally, checked
label 0x00000001 seconds
run 122
print/d seconds
expect seconds == 2
expect console "TIME    2"
quit
```

`label` nomme le mot de RAM `VAR_SECONDS` (chapitre 4) ; `run 122` laisse passer 122 trames de la console depuis la mise sous tension, un peu plus que les 120 trames de cartouche de deux secondes ; `print` affiche le mot ; les deux lignes `expect` sont des vérifications, expliquées [plus bas](#vérifier--expect). Envoyé à l'invite comme dans les chapitres précédents, il donne la transcription habituelle (ici abrégée) :

```text
$ v32sim bin/tally.v32 < sessions/check.cmd
...
v32sim> run 122
[2000002A] 0A 00 00 00 JMP   _frame
[2000002B] 20 00 00 08
v32sim> print/d seconds
seconds(0x00000001)/d: 2
[2000002A] 0A 00 00 00 JMP   _frame
[2000002B] 20 00 00 08
v32sim> expect seconds == 2
[expect] ok: [0x00000001] == 0x00000002
...
SYSTEM HALTED
```

Le même fichier avec `-q` (`--batch`, ou `--quiet`) :

```text
$ v32sim -q bin/tally.v32 < sessions/check.cmd
seconds(0x00000001)/d: 2
$ echo $?
0
```

Une ligne : ce qu'a affiché `print`. **Le mode batch n'affiche que ce que le script demande** : ni bannière, ni invite, ni écho des commandes, ni ligne d'instruction après chaque arrêt, ni récapitulatif des registres à la fin, et une vérification réussie ne dit rien. Le code de sortie, 0, indique que toutes les vérifications ont réussi.

Le mode batch change quelques autres choses :

- une ligne vide est ignorée (à l'invite, elle répète le dernier `step`, `next` ou `continue`) ;
- la fin de l'entrée met fin à l'exécution : un script ne peut pas tomber dans l'invite et vous attendre ;
- une commande qui ne peut pas être analysée met fin à l'exécution avec le code 4, au lieu d'un message suivi d'une nouvelle invite :

```text
$ printf 'run 10\nbogus\nrun 5\n' | v32sim -q bin/tally.v32
[ERROR] unknown command 'bogus' (try 'help')
$ echo $?
4
```

L'exécution a pris deux secondes de temps réel, parce que v32sim s'en tient aux 60 trames par seconde de la console sauf indication contraire. **Ajoutez `--fast` à chaque script** : il exécute les trames aussi vite que l'hôte le peut, ce qui est en général des centaines de fois plus rapide, et il ne change rien de ce que le programme peut voir.

## D'où viennent les commandes

Comme au [chapitre 3](03-first-session.fr.md#des-sessions-depuis-un-fichier), un script est soit l'entrée standard, soit `-C FILE` :

```sh
v32sim -q --fast bin/tally.v32 < sessions/check.cmd
v32sim -q --fast -C sessions/check.cmd bin/tally.v32
```

Les deux donnent la même sortie. `-C` laisse l'entrée standard libre pour autre chose (le chapitre 10 s'en sert pour l'entrée clavier). Dans les deux cas, une ligne qui commence par `#` est un commentaire, de même que la fin d'une ligne après ` #`.

Un script peut aussi venir du shell lui-même, pour une question rapide :

```sh
$ printf 'label 0x00000000 frames\nrun 122\nprint/d frames\nprint/d TIM_FrameCounter\n' | v32sim -q --fast bin/tally.v32
frames(0x00000000)/d: 121
0x002/d: 123 (TIM_FrameCounter)
```

(`frames` vaut 121, et non 122, parce que la première trame de la cartouche est la trame 2 de la console et que le compteur est lu pendant la trame ; le [chapitre 1](01-introduction.fr.md#le-bios-et-les-deux-comptes-de-trames) présente les deux décomptes de trames.)

## stdout et stderr

En mode batch, les deux flux de sortie ont des rôles distincts :

- **stdout** contient ce que le script a demandé : `print`, `x`, `console`, `bt`, `locals`, et `--dump` et `--console` à la fin. Rien d'autre n'y est jamais écrit : la sortie standard d'un script peut donc être comparée à un fichier, envoyée par un tube à un autre programme ou analysée, sans filtrage.
- **stderr** contient tout le reste : pourquoi l'exécution s'est arrêtée, les accusés de réception (`[save] wrote ...`), les avertissements, et les messages des vérifications qui ont échoué.

```sh
v32sim -q --fast bin/tally.v32 < sessions/check.cmd > out.txt     # les réponses
v32sim -q --fast bin/tally.v32 < sessions/check.cmd 2> log.txt    # les plaintes
```

Sans `-q`, les deux vont au terminal, mélangés, comme dans les transcriptions des chapitres précédents.

## Vérifier : expect

`expect` est un `watch` évalué une fois, tout de suite : le même membre de gauche (un registre, un port, un mot de RAM ou un nom), les mêmes opérateurs (`==`, `!=`, `<`, `<=`, `>`, `>=`, et `/d` pour du signé), le même membre de droite. Il n'arrête rien ; il compare, et se souvient si la comparaison était fausse.

```text
expect seconds == 2
expect R0 != 0
expect/d [score] >= 0
expect TIM_FrameCounter > 100
```

`expect console "TEXT"` vérifie le texte à l'écran, avec les mêmes règles que `until` (chapitre 5) : `TEXT` n'importe où dans une ligne, `^` et `$` pour l'ancrer au début ou à la fin d'une ligne, `rows N` pour ne regarder que les N dernières lignes, et `regex:` devant pour une expression régulière :

```text
expect console "TIME    2"
expect console "^  PRESSES 0$"
expect console "regex:TIME +[0-9]+$"
```

À l'invite, une vérification réussie affiche `[expect] ok: ...`. En mode batch, elle ne dit rien.

## Quand une vérification échoue

[`sessions/fail.cmd`](examples/tally/sessions/fail.cmd) attend un mauvais nombre de secondes :

```text
label 0x00000001 seconds
run 122
expect seconds == 3
print/d seconds
```

```text
$ v32sim -q --fast bin/tally.v32 < sessions/fail.cmd
[expect] FAILED: [0x00000001] == 0x00000003 (the two sides are 0x00000002 and 0x00000003)
$ echo $?
1
```

Le message va sur stderr et montre les deux membres. **En mode batch, la première vérification échouée met fin à l'exécution**, avec le code de sortie 1 : le `print` qui la suit ne s'est jamais exécuté. C'est voulu. Après une vérification échouée, le programme est dans un état que le script n'attendait pas, et les vérifications suivantes ne feraient que signaler les conséquences du premier échec. À l'invite, une vérification échouée ne met pas fin à la session, mais le code de sortie devient tout de même 1 quand elle se termine.

Un `expect console` échoué affiche l'écran qu'il a examiné, pour que le journal montre ce qui s'y trouvait à la place :

```text
$ printf 'run 122\nexpect console "TIME    9"\n' | v32sim -q --fast bin/tally.v32
[expect] FAILED: console does not show "TIME    9"; the screen is:

  TIME    2

  PRESSES 0
```

## Attendre avec une limite : until et timeout

`until "TEXT"` (chapitre 5) est l'autre vérification. Il attend qu'un texte apparaisse, et **s'il n'apparaît jamais, il abandonne au bout de `timeout` trames (3600 par défaut, une minute) et échoue** comme un `expect`. Personne n'appuie sur A dans [`sessions/press.cmd`](examples/tally/sessions/press.cmd) :

```text
until "PRESSES 1" timeout 300
print/d TIM_FrameCounter
```

```text
$ v32sim -q --fast bin/tally.v32 < sessions/press.cmd
[until] FAILED: "PRESSES 1" did not appear within 300 frames
$ echo $?
1
```

`until` est la façon dont un script attend un programme qui prend son temps : un écran titre, un menu, une invite. Attendre le texte vaut mieux qu'un `run N` fixe, qui casse dès que le programme devient plus lent ou plus rapide. Donnez à `timeout` une valeur généreuse mais finie, pour qu'un programme cassé échoue en quelques secondes au lieu de bloquer une série de tests.

## Choisir le code de sortie : quit N

`quit` termine le script. Sans nombre, le code de sortie dit comment s'est passée l'exécution (0 si toutes les vérifications ont réussi). Avec un nombre, c'est ce nombre qui devient le code, quoi qu'il se soit passé avant :

```text
$ printf 'run 10\nquit 7\n' | v32sim -q --fast bin/tally.v32; echo $?
7
```

Un script peut s'en servir pour signaler autre chose qu'une réussite ou un échec, par exemple un 77 que l'outil de test lit comme « ignoré ».

## Exécutions sans affichage : -r et -x

Un script démarre toujours à l'invite, sur la première instruction. Une **exécution sans affichage** n'a pas de script du tout : `-r` (`--run`) lance l'exécution du programme, et des options disent quand s'arrêter et quoi rapporter.

```text
$ v32sim -r -q -x --fast --max-frames=200 --console bin/tally.v32 < /dev/null

  TIME    3

  PRESSES 0
$ echo $?
2
```

- `-r` exécute depuis la mise sous tension sans s'arrêter sur la première instruction.
- `--max-frames=200` s'arrête après 200 trames de la console.
- `--console` affiche l'écran texte à la fin, sur stdout.
- `-x` (`--exit-status`) fait indiquer par le code de sortie comment l'exécution s'est terminée. 2 signifie « la limite de trames » : le programme tournait encore.
- `< /dev/null` : une exécution sans affichage ne lit aucune commande, mais si l'entrée standard est un terminal, v32sim proposerait l'invite à l'arrêt de l'exécution. Une entrée vide fait de la fin de l'exécution la fin de la session.

`-r` peut se combiner avec un script : `-r -C setup.cmd` lance le programme et prend les commandes dans le fichier (nécessite v32sim 20261213-dev ou plus récent). Les lignes jusqu'à la première qui laisse le programme continuer (`continue`, `run N`, `wait`, `until`, `ignore`, `step`, `next`) s'exécutent avant la première instruction : points d'arrêt, points de surveillance, préparation de `kbd` et de `mouse`. Les suivantes sont lues une à une chaque fois que l'exécution s'arrête de nouveau, si bien que `run 600`, `break _main`, `continue` pose son point d'arrêt après 600 trames. Un point d'arrêt ou de surveillance qui se déclenche quand il ne reste plus de lignes ramène l'invite ou, en mode batch, met fin à l'exécution (avec le code 0 : un arrêt n'est pas un échec).

## Les codes de sortie

| Code | Signification |
|---|---|
| 0 | une fin normale : le programme a exécuté `hlt`, ou `quit`, ou la fin du script, et toutes les vérifications ont réussi |
| 1 | une vérification a échoué : `expect`, `until` avec son délai, ou `--expect-reach` ([plus bas](#le-programme-est-il-arrivé-là----expect-reach)) |
| 2 | avec `-x` : la limite de trames de `--max-frames` |
| 3 | avec `-x` : une erreur du CPU (l'exécution s'arrête avant le gestionnaire d'erreurs du BIOS, chapitre 6) |
| 4 | mode batch : une commande n'a pas pu être analysée |
| 5 | `--dump` n'a pas pu afficher ce qu'on lui demandait |
| 11, 12, 21 | le BIOS, la cartouche ou la carte mémoire ne peut pas être ouvert, ne peut pas être lu, n'est pas un fichier V32 |
| N | `quit N` |

Sans `-x`, la limite de trames et une erreur du CPU se terminent toutes deux par 0, comme si rien de particulier ne s'était passé. **Donnez `-x` à chaque exécution sans surveillance** : c'est toute la différence entre « le programme a planté à la trame 40 » et un test au vert.

Un programme censé se terminer, comme une cartouche de test qui effectue ses vérifications puis exécute `hlt`, se termine par 0. `--halt-status=N` fait qu'un `hlt` se termine plutôt par N, pour les cartouches qui ne devraient jamais s'arrêter, et `--warn-halt` écrit une ligne sur stderr quand cela arrive.

```text
$ cd ../crash
$ v32sim -r -q -x --fast --max-frames=200 bin/average.v32 < /dev/null
[v32sim] system error 6 at IP=0x2000001A
$ echo $?
3
```

La division par zéro du chapitre 6, telle que la voit un test.

## Lire la RAM à la fin : --dump

`--dump=N` affiche N mots de RAM à partir de l'adresse 0 à la fin de l'exécution, un nombre signé par ligne. `tally` garde ses trames, ses secondes et ses appuis dans les trois premiers mots :

```text
$ v32sim -r -q -x --fast --max-frames=200 --dump=3 bin/tally.v32 < /dev/null
199
3
0
```

`--dump=N@ADDRESS` commence ailleurs. L'adresse est en hexadécimal ou est une étiquette, et les étiquettes de la cartouche fonctionnent aussi : `--dump=2@_text_time` affiche `84` et `73`, les caractères `T` et `I` de la chaîne. Pour un programme v32cc, le nom d'une globale fonctionne : `--dump=1@score`.

`--dump` peut être répété (nécessite v32sim 20261213-dev ou plus récent) : chacun affiche après l'exécution, dans l'ordre donné.

```text
$ v32sim -r -q -x --fast --max-frames=200 --dump=3 --dump=2@_text_time bin/tally.v32 < /dev/null
199
3
0
84
73
```

`--dump` est la vérification la moins coûteuse qui soit : exécuter, vider, comparer avec ce que vous attendiez. La sortie est faite de simples nombres, un par ligne : un script shell peut donc la lire avec `read` ou la comparer à un fichier.

## Le programme est-il arrivé là : --expect-reach

Certains tests portent sur l'endroit où va le programme, pas sur ce qu'il calcule : le jeu démarre-t-il jamais, le gestionnaire d'erreurs s'exécute-t-il, l'écran de fin de partie apparaît-il. `--expect-reach LABEL` dit quel code l'exécution doit atteindre. Pong, de la série v32as, appelle `_award_point` quand un joueur marque :

```text
$ cd ../../../v32as/examples/pong
$ v32sim -r -q -x --fast --max-frames=600 --expect-reach _award_point bin/pong.v32 < /dev/null
EXPECT MISSED _award_point
$ echo $?
1
```

Comme personne n'appuie sur START, le jeu reste sur son écran titre, et aucun point n'est marqué en 600 trames : `EXPECT MISSED`, code 1. Le chapitre 10 appuie sur START depuis un script :

```text
$ v32sim -r -q -x --fast --max-frames=600 --expect-reach _award_point \
      --input='START@30,UP@40-80' bin/pong.v32 < /dev/null
EXPECT REACHED _award_point frame=158 ip=0x200000A3
$ echo $?
0
```

À la première étiquette atteinte, v32sim affiche `EXPECT REACHED`, l'étiquette, la trame de la console et l'adresse, sur stdout, et s'arrête avec le code 0. On peut donner plusieurs étiquettes, séparées par des virgules : la première atteinte l'emporte. Une étiquette qui n'existe pas est une erreur dès le démarrage : une faute de frappe ne peut donc pas passer pour une étiquette manquée. Un échec l'emporte sur les codes 2 et 3 de `-x` : une exécution qui plante avant d'arriver là est un échec.

## Des exécutions qui se répètent

Un test n'est utile que s'il donne la même réponse à chaque fois. Une cartouche lit trois choses qui diffèrent d'une exécution à l'autre : l'horloge, le générateur aléatoire et le compteur de cycles. [`lucky.asm`](examples/lucky/lucky.asm) montre les trois :

```asm
_main:
    in    R0, RNG_CurrentValue      ; un nombre, avant que quoi que ce soit n'initialise le générateur
    ...
    in    R0, TIM_CurrentTime
    ...
    out   RNG_CurrentValue, R0      ; l'initialiser à partir de l'horloge, comme la plupart des jeux
    in    R0, RNG_CurrentValue      ; le dé
    ...
_frame:
    ...                             ; dessiner le texte
    in    R0, TIM_CycleCounter      ; cycles utilisés jusqu'ici dans cette trame
```

Il affiche un nombre porte-bonheur de 1 à 100 (pris avant l'initialisation), un dé de 1 à 6 (après l'initialisation à partir de l'horloge), la date et l'heure de son démarrage, et le nombre de cycles qu'a pris la trame précédente pour dessiner son texte. `--dump=5` affiche les cinq, dans cet ordre :

```text
$ v32sim -r -q --fast --max-frames=60 --dump=5 bin/lucky.v32 | tr '\n' ' '
2 4 132776272 48266 807
$ v32sim -r -q --fast --max-frames=60 --dump=5 bin/lucky.v32 | tr '\n' ' '
2 5 132776272 48267 807
```

Une seconde plus tard, un autre dé et une autre heure. Trois options suppriment ces variations :

- **`--fixed-clock`** démarre l'horloge à un instant fixe, le 1er janvier 2026 à minuit par défaut (`--fixed-clock=YEAR,DAY,SECONDS` pour un autre ; le `DAY` 0 est le 1er janvier). La date est l'année multipliée par 65536, plus le jour.
- **`--seed=N`** place N dans le générateur aléatoire à la mise sous tension, comme si le BIOS l'y avait écrit.
- **`--fixed-cycles`** fait renvoyer 0 à chaque lecture de `TIM_CycleCounter`.

```text
$ v32sim -r -q --fast --max-frames=60 --fixed-clock --dump=5 bin/lucky.v32 | tr '\n' ' '
2 2 132775936 0 751
$ v32sim -r -q --fast --max-frames=60 --fixed-clock --dump=5 bin/lucky.v32 | tr '\n' ' '
2 2 132775936 0 751
$ v32sim -r -q --fast --max-frames=60 --fixed-clock --fixed-cycles --dump=5 bin/lucky.v32 | tr '\n' ' '
2 2 132775936 0 0
$ v32sim -r -q --fast --max-frames=60 --seed=7 --dump=5 bin/lucky.v32 | tr '\n' ' '
8 6 132776272 48268 807
```

Trois choses à remarquer :

- **Le nombre porte-bonheur vaut toujours 2** sans `--seed`. Le générateur aléatoire de la console démarre à la même valeur à chaque mise sous tension : un programme qui ne l'initialise jamais obtient donc les mêmes nombres à chaque fois, sur la vraie console aussi. C'est pourquoi les jeux l'initialisent à partir de l'horloge, du compteur de trames ou de l'instant où un bouton est pressé (Pong l'initialise à partir du compteur de trames quand on appuie sur START). `--seed` donne à un tel programme une autre suite, pour vérifier qu'il fonctionne avec d'autres nombres ; il ne fait rien pour un programme qui s'initialise lui-même.
- **Le dé est fixé par `--fixed-clock`**, parce que le programme initialise le générateur à partir de l'horloge.
- **Le nombre de cycles a changé avec l'horloge** : 807 contre 751. Dessiner l'heure 48266 prend plus de cycles que dessiner 0, un caractère à la fois. Tout ce qui dépend du nombre de cycles, un affichage du temps de trame ou un programme qui s'initialise à partir de `TIM_CycleCounter`, change aussi avec les propres données du programme. `--fixed-cycles` fixe la *lecture*, pas le temps que prend la trame.

Un programme qui initialise le générateur à partir de l'instant où un bouton est pressé, ou à partir de l'horloge, n'est pas figé par `--seed`. **`--fixed-rng[=N]`** (nécessite v32sim 20261224-dev ou plus récent) équivaut à `--seed=N` (1 sans nombre), et toute graine que le programme écrit dans `RNG_CurrentValue` devient aussi N. L'horloge avance entre ces deux exécutions et le dé ne bouge pas :

```text
$ v32sim -r -q --fast --max-frames=60 --fixed-rng --dump=5 bin/lucky.v32 | tr '\n' ' '
2 2 132776293 60232 807
$ v32sim -r -q --fast --max-frames=60 --fixed-rng --dump=5 bin/lucky.v32 | tr '\n' ' '
2 2 132776293 60233 807
```

Une autre chose peut différer sur une vraie console : ce que contient la RAM au démarrage de votre cartouche. v32sim, comme la console à la mise sous tension avec StandardBios, transmet des zéros, mais un BIOS qui garde ses propres variables les y laisse. **`--dirty-ram[=WORD]`** (nécessite v32sim 20261224-dev ou plus récent) remplit la RAM sous le pointeur de pile avec WORD (`0xFFFFFFFF` sans valeur, `random` pour un contenu quelconque mais identique à chaque exécution) avant la première instruction de la cartouche. Un programme qui compte sur une variable valant zéro au départ se comporte alors autrement : passez donc aussi vos tests une fois avec cette option.

Pour les tests, utilisez **`--fixed-clock --seed=1`** (et `--fixed-cycles` quand le programme lit le compteur de cycles) à chaque exécution. Rappelez-vous qu'une exécution dans v32sim est alors une exécution de la console à un instant donné, avec une suite de nombres donnée : un bogue qui n'apparaît qu'à minuit, ou avec une graine malchanceuse, demande un test avec cette horloge ou cette graine.

## Résumé

| Pour... | Utilisez |
|---|---|
| n'afficher que ce que demande le script | `-q` (`--batch`) |
| exécuter sans attente en temps réel | `--fast` |
| exécuter un script | `< FILE` ou `-C FILE` |
| vérifier une valeur ou l'écran | `expect LOC OP VALUE`, `expect console "TEXT"` |
| attendre un texte, avec une limite | `until "TEXT" timeout N` |
| terminer avec un code choisi | `quit N` |
| exécuter sans invite | `-r`, `--max-frames=N`, `< /dev/null` |
| obtenir un code qui dit comment l'exécution s'est terminée | `-x` (0 fin, 1 vérification échouée, 2 limite de trames, 3 erreur du CPU) |
| afficher la RAM ou l'écran à la fin | `--dump=N[@ADDR]`, `--console` |
| exiger qu'un code s'exécute | `--expect-reach LABEL[,LABEL...]` |
| rendre les exécutions reproductibles | `--fixed-clock`, `--seed=N`, `--fixed-rng`, `--fixed-cycles` |
| repérer qu'on compte sur une RAM à zéro | `--dirty-ram` |

Les programmes vus jusqu'ici n'avaient pas d'entrées. Le chapitre 10 appuie sur les boutons depuis le script.

---

← [8. Modifier la machine](08-changing-the-machine.fr.md) · [Index](README.fr.md) · [10. Des entrées depuis un script](10-input-from-a-script.fr.md) →
