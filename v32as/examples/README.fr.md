[English](README.md) | [Español](README.es.md) | **Français**

# Exemples

Les sources de chaque programme des chapitres v32as. Compilez-en un comme le font les chapitres, depuis son dossier :

```sh
v32as --build-scripts -o obj/NAME.vbin NAME.asm     # écrit Make.sh / Make.bat à côté de NAME.asm
./Make.sh                                           # obj/ reçoit les fichiers intermédiaires, bin/ les cartouches
```

Un dossier qui a son propre `Makefile` (chapitres 5 et 16) se compile avec `make`. À la racine du dépôt, `make examples` les compile tous, et `make clean` supprime les produits de compilation (`bin/`, `obj/`, `Make.sh`, `Make.bat`), si bien que les dossiers ne contiennent plus que les sources et les ressources.

Un fichier dont la première ligne se termine par `; v32ref: expect-fail` est une démonstration de diagnostics censée échouer à l'assemblage, et un module qu'un autre programme de son dossier inclut par son nom avec `%include` (`scroller/game.asm`) fait partie de ce programme ; `make examples` ignore les deux.

| Dossier | Ce qu'il contient | Chapitre |
|---|---|---|
| [`lib/`](lib/README.fr.md) | les fichiers d'inclusion partagés : `hw.inc` (noms et macros), `text.asm`, `draw.asm` | [6](../06-preprocessor-and-macros.fr.md#une-bibliothèque-de-jeu), utilisés par la plupart des programmes |
| [`hello/`](hello/) | les premières cartouches : effacer l'écran, du texte, un carré qui bouge, un sprite tiré d'un PNG | [3](../03-hello-world.fr.md) |
| [`ch04-essentials/`](ch04-essentials/) | de petits programmes pour les registres, les nombres, la mémoire, les ports, les décisions et les routines | [4](../04-assembly-essentials.fr.md) |
| [`ch05-build/`](ch05-build/) | un projet avec `src/`, des ressources et un Makefile ; le `Make.sh` généré y est commenté pas à pas | [5](../05-build-pipeline.fr.md) |
| [`ch06-macros/`](ch06-macros/) | `demos/` pour `-E -P` (définitions, macros, étiquettes locales, `%rep`, macros de contrôle, diagnostics) et un programme utilisant la bibliothèque de jeu | [6](../06-preprocessor-and-macros.fr.md) |
| [`ch07-loop/`](ch07-loop/) | la boucle principale, le budget de cycles, le dépassement d'une trame, le générateur aléatoire | [7](../07-game-loop-and-timing.fr.md) |
| [`ch08-graphics/`](ch08-graphics/) | textures, régions (aussi avec le TextureRegionEditor), dessin, teinte, mélange | [8](../08-graphics.fr.md) |
| [`ch09-input/`](ch09-input/) | moniteur et enregistreur de manette, boutons maintenus, appuyés et relâchés | [9](../09-input.fr.md) |
| [`ch10-sound/`](ch10-sound/) | un effet sonore, les canaux, une musique en boucle, sonder le SPU, des notes V32SYNTH comparées à un enregistrement (`synth/`, `make`) | [10](../10-sound.fr.md) |
| [`pong/`](pong/) | Pong : le jeu terminé et `steps/` (un programme complet par étape) | [11](../11-tutorial-pong.fr.md) |
| [`snake/`](snake/README.fr.md) | Snake : le jeu terminé et `steps/` | [12](../12-tutorial-snake.fr.md) |
| [`scroller/`](scroller/) | le jeu à défilement horizontal, découpé en modules, et `steps/` | [13](../13-tutorial-scroller.fr.md) |
| [`ch14-data/`](ch14-data/README.fr.md) | tables, `datafile`, tables générées, cartes de tuiles, `%tilemap` avec une carte Tiled, `movs`, la carte mémoire | [14](../14-data-tilemaps-and-saves.fr.md) |
| [`ch15-debugging/`](ch15-debugging/) | des programmes bogués exprès, `diagnostics/` (des fichiers qui échouent à l'assemblage), des `sessions/` v32sim | [15](../15-debugging.fr.md) |
| [`ch16-advanced/`](ch16-advanced/) | `two-files/` (objets, archive de bibliothèque), `standard/`, `selfpatch/`, `optimize/`, `mixed/` (C et assembleur), `mybios/`, `hex/` (du code machine pour `v32as --hex`), `perf/` | [16](../16-advanced-features.fr.md) |
