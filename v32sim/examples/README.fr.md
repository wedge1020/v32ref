[English](README.md) | [Español](README.es.md) | **Français**

# Exemples

Les programmes et les sessions v32sim des chapitres de v32sim. Compilez un programme comme le font les chapitres, depuis son dossier (v32as, packrom et les autres outils officiels dans le PATH) :

```sh
v32as -g --build-scripts -o obj/NAME.vbin NAME.asm   # -g : les fichiers de débogage que lit v32sim
./Make.sh                                            # obj/ reçoit les fichiers intermédiaires, bin/ la cartouche
```

puis rejouez une session :

```sh
v32sim bin/NAME.v32 < sessions/SESSION.cmd
```

`catch/` est en C et se compile avec v32cc à la place : `v32cc -g catch.c -o obj/catch.asm --rom-xml obj/catch.xml`, puis `NO_OPT=1 ./Make.sh` ([chapitre 7](../07-source-level-debugging.fr.md)). `visits/` et `hud/` ont leur propre `Makefile` (`make` dans ces dossiers). Certaines sessions demandent des options sur la ligne de commande de v32sim (`-e`, `-L C`, ...) ; le chapitre qui utilise une session montre sa ligne de commande.

Depuis la racine du dépôt, `make examples` compile tous les programmes, `make test` exécute les tests du chapitre 12, et `make clean` supprime les produits de compilation (`bin/`, `obj/`, `Make.sh`, `Make.bat`).

| Dossier | Ce qu'il contient | Chapitres |
|---|---|---|
| [`lib/`](lib/README.fr.md) | `hw.inc`, `text.asm` et `draw.asm`, copiés des exemples de v32as | tous |
| [`tally/`](tally/) | `tally.asm`, qui compte les trames, les secondes et les appuis sur A, et `sessions/` (un fichier `.cmd` par transcription ; `check`, `fail`, `press` et `tap` sont des scripts batch) | [3](../03-first-session.fr.md), [4](../04-looking-at-the-machine.fr.md), [9](../09-scripts-and-batch-mode.fr.md), [10](../10-input-from-a-script.fr.md) |
| [`bounce/`](bounce/) | `bounce.asm`, une balle avec une traînée et un compteur de rebonds, et une erreur de décalage d'un (*off-by-one*) qui écrase le compteur | [5](../05-stopping-where-you-want.fr.md), [8](../08-changing-the-machine.fr.md) |
| [`crash/`](crash/) | `average.asm` (une division par zéro), `deep.asm` (une récursion sans fin), `poke.asm` (une écriture dans la cartouche) | [6](../06-cpu-errors.fr.md), [8](../08-changing-the-machine.fr.md) |
| [`catch/`](catch/) | `catch.c` et `dbg.h`, le jeu en C du chapitre de débogage de la série v32cc, compilé avec `v32cc -g` | [7](../07-source-level-debugging.fr.md) |
| [`lucky/`](lucky/) | `lucky.asm`, qui lit le générateur aléatoire, la date, l'heure et le compteur de cycles : ce qui fait différer deux exécutions | [9](../09-scripts-and-batch-mode.fr.md) |
| [`typer/`](typer/) | `typer.asm`, un éditeur de ligne pour le clavier v32io qui cesse de le lire pendant 30 trames après chaque ligne (BUSY, en rouge), et `sessions/` pour les touches perdues, `kbd sync` et l'attente avec `until` | [10](../10-input-from-a-script.fr.md), [11](../11-seeing-the-screen.fr.md) |
| [`tests/`](tests/) | la suite de tests du Pong, du Snake et du Starfall de la série v32as (`run-tests.sh`, les vérifications `.cmd`, les captures d'écran `golden/`) et `smoke.sh`, qui exécute chaque cartouche d'exemple | [12](../12-testing-a-game.fr.md) |
| [`perf/`](perf/) | `budget.cmd`, une session qui mesure les trames de Starfall et les vérifie avec `expect stats`, et `compare.sh`, qui compare les statistiques de trames de deux compilations et échoue quand l'une est plus lente | [13](../13-performance.fr.md) |
| [`card/`](card/) | des sessions pour le meilleur score de Snake sur la carte mémoire (`best500.cmd`) et pour changer de carte sous le jeu en cours d'exécution (`swap.cmd`) | [15](../15-the-memory-card-and-v32dev.fr.md) |
| [`visits/`](visits/) | `visits.c`, un programme v32cc qui compte ses exécutions dans un fichier de stockage v32dev et renvoie une ligne série en majuscules, avec son `Makefile` (nécessite v32io : `V32IO=/path/to/v32io`), `typed.txt` et `sessions/look.cmd` | [15](../15-the-memory-card-and-v32dev.fr.md), [16](../16-language-aids-and-traces.fr.md) |
| [`hud/`](hud/) | `hud.lua` (une ligne de score qui laisse fuir un peu de tas à chaque trame) et `hud_arena.lua` (la même dans une arène), compilés par leur `Makefile` avec `v32lua -g`, et `sessions/` (`values.cmd` avec `-L lua`, `leak.cmd`) | [16](../16-language-aids-and-traces.fr.md) |
| [`traces/`](traces/) | `record.sh`, qui enregistre les traces GPU et SPU de 400 trames de Pong, et `plays.awk` et `draws.awk`, qui lisent leurs vidages | [16](../16-language-aids-and-traces.fr.md) |
| [`v32trace/`](v32trace/) | `gap.asm`, qui tient lieu de cartouche traduite et déclenche une interruption (*trap*) quand on appuie sur A, son `gap.v32trace.meta`, et `trace.sh`, qui le compile, écrit son fichier d'étiquettes et enregistre une session V32TRACE | [16](../16-language-aids-and-traces.fr.md) |
| [`toolbox/`](toolbox/) | `selftest.c`, une cartouche C qui se vérifie elle-même (`test_errors` ; `-DWRONG_EXPECTATION` fait échouer une vérification), `shift.asm` (des décalages de 32 et plus, comparés à l'oracle), `pong.script` et `pong-shots.cmd` (une même entrée pour les outils oracles et pour v32sim), `imgdiff.py`, et `build.sh` (`make`), qui les compile avec `v32mkcart.sh` et v32as | [17](../17-the-toolbox-and-the-oracle.fr.md) |
