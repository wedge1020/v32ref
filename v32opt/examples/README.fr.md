[English](README.md) | [Español](README.es.md) | **Français**

# Série v32opt : exemples

Un dossier par chapitre qui a ses propres fichiers.

| Dossier | Chapitre |
|---|---|
| [ch03-first/](ch03-first/README.fr.md) | [3. Une première optimisation](../03-first-optimization.fr.md) : un petit programme C et son assembleur v32cc, optimisé à chaque niveau |
| [ch05-levels/](ch05-levels/) | [5. Choisir un niveau](../05-choosing-a-level.fr.md) : `levels.sh`, qui construit le jumeau optimisé d'un jeu à chaque niveau et mesure chaque compilation dans v32sim |
| [ch06-compare/](ch06-compare/) | [6. Est-ce encore mon jeu ?](../06-is-it-still-my-game.fr.md) : `compare.sh`, qui exécute deux cartouches côte à côte dans v32sim, et `busy.c`, un programme dont la compilation normale manque de cycles |
| [ch07-breaks/](ch07-breaks/) | [7. Quand quelque chose casse](../07-when-something-breaks.fr.md) : `bounce.c`, dont le bloc d'assembleur enfreint la convention d'appel de v32cc, et `try.sh`, `findpass.sh` et `findstep.sh`, qui ramènent un jumeau cassé à un niveau, une passe et une seule modification |
| [ch08-languages/](ch08-languages/) | [8. Votre langage et v32opt](../08-your-language.fr.md) : `work.c`, que le compilateur d'origine et v32cc compilent tous les deux, `stockbuild.sh`, une compilation d'origine avec un jumeau, et `cycles.sh`, qui mesure des cartouches |
| [ch09-reading/](ch09-reading/) | [9. Lire la sortie](../09-reading-the-output.fr.md) : une copie de `work.c`, et `extra.sh`, qui mesure les cycles de son calcul |
| [ch10-peephole/](ch10-peephole/) | [10. Les passes à lucarne](../10-the-peephole-passes.fr.md) : `peephole.asm`, une petite fonction pour chaque passe de `-O1`, et `onepass.sh`, qui exécute une passe (ou un niveau) et montre les fonctions qu'elle a modifiées |
| [ch11-wholefn/](ch11-wholefn/) | [11. Analyse de la fonction entière](../11-whole-function-analysis.fr.md) : `wholefn.asm`, une fonction pour chacune des passes `cse`, `constant-folding`, `dce` et `omit-frame-pointers`, et `fngraph.sh`, qui dessine le graphe de flot de contrôle d'une fonction |
| [ch12-registers/](ch12-registers/) | [12. Des registres au lieu de la mémoire](../12-registers-instead-of-memory.fr.md) : `regs.c`, trois boucles que la promotion traite différemment, `build.sh`, qui le compile avec l'un ou l'autre compilateur à n'importe quel niveau, et `cycles.sh`, qui mesure chaque fonction par appel |
| [ch13-loops/](ch13-loops/) | [13. Intégration en ligne et boucles](../13-inlining-and-loops.fr.md) : `loops.c`, une fonction pour chacune des passes de `-O3`, `build.sh`, qui le compile à n'importe quel niveau ou avec n'importe quelle passe activée ou désactivée, et `cycles.sh`, qui mesure chaque fonction par appel et la taille du programme |
| [ch14-partner/](ch14-partner/) | [14. L'optimiseur, partenaire de travaux pratiques](../14-the-optimizer-as-a-lab-partner.fr.md) : `partner.asm` et sa version optimisée à la main `partner-hand.asm`, `lab.sh`, qui compile, vérifie et mesure un programme de travaux pratiques, et `steps.sh`, qui montre les modifications de v32opt une à une |
| [ch15-labs/](ch15-labs/) | [15. Travaux pratiques](../15-labs.fr.md) : les sept fichiers de travaux pratiques, leurs corrigés dans `answers/` et [ANSWERS.md](ch15-labs/ANSWERS.fr.md), et `check.sh`, qui les exécute tous |
| [ch16-hints/](ch16-hints/) | [16. Ce que les compilateurs disent à l'optimiseur](../16-what-compilers-tell-the-optimizer.fr.md) : un programme par indication, `facts.c`, `variants.sh`, qui ajoute ou modifie les lignes d'indication, et `check.sh` |
| [ch17-shapes/](ch17-shapes/) | [17. Écrire de l'assembleur pour l'optimiseur](../17-writing-assembly-for-the-optimizer.fr.md) : une même tâche écrite sous quatre formes, `exact.asm`, `keep.asm`, `variants.sh`, `mixed.sh` (C et assembleur liés ensemble) et `check.sh` |
| [ch18-tuning/](ch18-tuning/) | [18. Réglages, profils et bancs d'essai](../18-tuning-profiles-and-benchmarks.fr.md) : `job.c`, la même tâche sous forme de suite `bench.py` dans `suite/`, et `check.sh` |
| [ch19-debug/](ch19-debug/) | [19. Déboguer du code optimisé](../19-debugging-optimized-code.fr.md) : `score.c`, les sessions de débogage dans `sessions/`, et `check.sh` |
| [ch20-inside/](ch20-inside/) | [20. Au cœur de v32opt](../20-inside-v32opt.fr.md) : `hunt.sh`, qui implante un bogue dans une copie de v32opt et le traque, `bisect.sh`, qui trouve la première modification fautive, et `check.sh` |

Les sorties vont dans `obj/` et `bin/` (et `NAMEOpt.asm` à côté de l'entrée quand aucun `-o` n'est
donné), avec le `Make.sh` / `Make.bat` qu'écrit un compilateur et les fichiers CSV et
captures d'écran de v32sim ; `make clean` à la racine de v32ref les supprime.
