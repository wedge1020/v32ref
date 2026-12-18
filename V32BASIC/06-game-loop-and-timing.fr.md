[English](06-game-loop-and-timing.md) | [Español](06-game-loop-and-timing.es.md) | **Français**

# 6. Boucle de jeu et timing

Un jeu est une boucle qui s'exécute 60 fois par seconde. Ce chapitre traite de cette boucle : ce que fait `VSYNC`, comment compter le temps en trames, quelle quantité de travail tient dans une trame, comment organiser un jeu en états, et comment mesurer ce que coûte une trame avec `v32sim`. L'exemple est un petit jeu d'attrape, [examples/ch06-loop/loop.bas](examples/ch06-loop/loop.bas), dont tous les jeux de cette série reprennent la forme.

## Sommaire

- [La boucle de trames](#la-boucle-de-trames)
- [Ce que fait VSYNC](#ce-que-fait-vsync)
- [Quand l'écran est dessiné sans VSYNC](#quand-lécran-est-dessiné-sans-vsync)
- [Le temps se compte en trames](#le-temps-se-compte-en-trames)
- [Nombres aléatoires](#nombres-aléatoires)
- [Mettre à jour, puis dessiner](#mettre-à-jour-puis-dessiner)
- [États](#états)
- [L'exemple : Catch](#lexemple--catch)
- [Le budget](#le-budget)
- [Mesurer](#mesurer)
- [Rendre une trame moins coûteuse](#rendre-une-trame-moins-coûteuse)

## La boucle de trames

```basic
DO
    Update                          ' tout ce qui change, et rien qui dessine ...
    Draw                            ' ... puis tout ce qui dessine, et rien qui change
    VSYNC                           ' afficher la trame ; attendre la suivante
LOOP
```

C'est tout le programme principal de chacun des jeux présentés ici. Le reste se trouve dans des procédures.

## Ce que fait VSYNC

`VSYNC` est l'instruction de V32BASIC qui marque la fin d'une trame. Elle :

1. dessine l'écran texte par-dessus l'image, là où il contient du texte (`PRINT`, `LOCATE`) ;
2. attend que la console commence sa trame suivante, un soixantième de seconde après le début de la précédente.

Une boucle comportant un seul `VSYNC` s'exécute donc exactement 60 fois par seconde, tant que chaque tour prend moins d'une trame. Si un tour prend plus longtemps, la console attend la trame d'après, et le jeu tourne à 30 trames par seconde pendant ce tour : il ralentit, mais rien ne casse.

Entre deux `VSYNC`, chaque instruction de dessin (`CLS`, `SPRITE`, `LINE`, `DRAWTEXT`) va directement au GPU, qui dessine dans la trame en préparation. L'ordre de dessin est l'ordre des instructions : ce qui est dessiné plus tard se trouve au-dessus.

## Quand l'écran est dessiné sans VSYNC

Les programmes en mode texte n'ont pas de boucle à eux, et pourtant ils affichent ce qu'ils impriment. L'environnement d'exécution dessine l'écran et attend la trame suivante chaque fois que le programme attend : à `INPUT`, à `SLEEP` et à la fin du programme, après chaque instruction `PRINT`, et quand `INKEY$` ne trouve aucune touche en attente. Ce dernier cas signifie qu'une boucle d'interrogation à la QBasic tourne à 60 Hz au lieu de brûler le CPU :

```basic
DO
    k$ = INKEY$                     ' sans touche en attente, ceci attend la trame suivante
LOOP UNTIL k$ <> ""
```

Un jeu qui dessine des trames entières doit utiliser `VSYNC` et réserver `PRINT` au débogage.

## Le temps se compte en trames

Il n'y a pas d'horloge murale dans une boucle de trames, et il n'en faut pas : une trame dure toujours 1/60 s. Les minuteries sont des nombres de trames :

```basic
CONST FPS = 60
clock = PLAYSECONDS * FPS           ' dix secondes : 600 trames
...
clock = clock - 1                   ' à chaque trame de jeu
IF clock = 0 THEN ChangeState STOVER
...
DRAWTEXT (530, 8), "TIME" + STR$((clock + FPS - 1) \ FPS)   ' secondes restantes, arrondies au supérieur
```

Tout ce qui clignote, attend ou s'anime repose sur la même idée :

```basic
IF (frame \ 30) MOD 2 = 0 THEN Centered 220, "PRESS START", 1, colDim   ' 30 trames allumé, 30 éteint
```

La console compte elle-même les trames, et **`FRAMES`** renvoie ce compte (60 par seconde depuis la mise sous tension). Les jeux s'en servent pour initialiser les nombres aléatoires et pour les clignotements qui n'ont pas besoin de leur propre compteur. `TIMER` fonctionne aussi, comme l'horloge de la console au démarrage plus `FRAMES / 60` : il convient donc pour `RANDOMIZE TIMER` et pour mesurer de longues durées, et `SLEEP n` attend n secondes (n x 60 trames).

## Nombres aléatoires

`RND` est un nombre compris entre 0 inclus et 1 exclu, produit par le générateur propre à QBasic. `INT(RND * n)` est un nombre entier de 0 à n - 1 :

```basic
tx = INT(RND * (640 - SIZE))
```

Sans `RANDOMIZE`, chaque exécution donne les mêmes nombres, ce qui est utile pour les tests. Un jeu initialise le générateur une fois au démarrage, ou mieux, au moment où le joueur appuie sur START, parce que cette trame est différente à chaque fois :

```basic
IF PADPRESSED(BSTART) THEN
    RANDOMIZE FRAMES                ' une partie différente à chaque fois
    NewMatch
END IF
```

## Mettre à jour, puis dessiner

Gardez séparées les deux moitiés d'une trame :

- **La mise à jour** lit les manettes, déplace les objets, décide de ce qui s'est passé. Elle ne dessine rien.
- **Le dessin** efface l'écran et dessine l'état tel qu'il est. Il ne modifie rien.

Cette séparation est payante tout de suite. Une pause est une mise à jour qui ne fait rien pendant que le dessin continue. Un écran de fin de partie est le même dessin avec quelque chose par-dessus. Et quand une trame est trop lente, vous savez quelle moitié examiner.

## États

Un jeu, c'est un écran titre, puis la partie, puis éventuellement une pause, puis une fin de partie, puis de nouveau le titre. Chacune de ces phases est un **état**, un nombre dans une variable, et les deux moitiés de la trame commencent par `SELECT CASE state` :

```basic
CONST STTITLE = 0, STPLAY = 1, STPAUSED = 2, STOVER = 3

SUB Update
    SELECT CASE state
    CASE STTITLE
        IF PADPRESSED(BSTART) THEN ChangeState STPLAY
    CASE STPLAY
        ...
    CASE STPAUSED
        IF PADPRESSED(BSTART) THEN state = STPLAY
    CASE STOVER
        IF PADPRESSED(BSTART) THEN ChangeState STTITLE
    END SELECT
END SUB
```

Les changements d'état passent par une seule procédure, si bien que tout ce qui doit se produire en entrant dans un état (remettre le score à zéro, lancer une minuterie, jouer un son) se fait en un seul endroit :

```basic
SUB ChangeState (nextState)
    IF nextState = STPLAY THEN
        clock = PLAYSECONDS * FPS   ' une minuterie est un nombre de trames qui décompte
        score = 0
        px = 320: py = 180
        NewTarget
    END IF
    state = nextState
END SUB
```

La pause contourne `ChangeState` exprès : revenir au jeu depuis une pause ne doit pas lancer une nouvelle partie.

## L'exemple : Catch

[examples/ch06-loop/loop.bas](examples/ch06-loop/loop.bas) assemble le tout : un carré jaune à attraper avec un carré bleu, dix secondes pour en attraper le plus possible, START pour commencer, mettre en pause et reprendre. Sa mise à jour pour l'état de jeu :

```basic
    CASE STPLAY
        IF PADPRESSED(BSTART) THEN state = STPAUSED: EXIT SUB
        px = px + SPEED * (PAD(BLEFT) - PAD(BRIGHT))    ' PAD vaut -1 tant que le bouton est maintenu
        py = py + SPEED * (PAD(BUP) - PAD(BDOWN))
        px = Clamp(px, 0, 640 - SIZE)
        py = Clamp(py, 40, 360 - SIZE)
        IF ABS(px - tx) < SIZE AND ABS(py - ty) < SIZE THEN score = score + 1: NewTarget
        clock = clock - 1
        IF clock = 0 THEN ChangeState STOVER
```

`PAD` vaut -1 tant qu'un bouton est maintenu : `PAD(BLEFT) - PAD(BRIGHT)` vaut donc +1 quand RIGHT est maintenu, -1 quand c'est LEFT, et 0 pour les deux ou aucun : une seule ligne déplace le joueur dans les deux sens ([chapitre 8](08-input.fr.md)). Deux carrés de même taille se chevauchent quand leurs coins sont plus proches que cette taille dans les deux directions. Le dessin pour le jeu et la pause est la même image, avec un mot par-dessus en pause :

```basic
    CASE STPLAY, STPAUSED
        LINE (tx, ty)-(tx + SIZE - 1, ty + SIZE - 1), colTarget, BF
        LINE (px, py)-(px + SIZE - 1, py + SIZE - 1), colPlayer, BF
        DRAWTEXT (10, 8), "SCORE" + STR$(score)
        DRAWTEXT (530, 8), "TIME" + STR$((clock + FPS - 1) \ FPS)
        IF state = STPAUSED THEN Centered 170, "PAUSED", 2, colDim
```

![SCORE 0 et TIME 6 en haut d'un écran noir, PAUSED au milieu, un carré jaune et un carré bleu](images/ch06-loop.png)

## Le budget

Pendant une trame, le CPU dispose de **250 000 cycles** (15 millions par seconde, divisés par 60), et le GPU d'un budget de pixels qu'il peut dessiner. Une trame qui a besoin de plus que l'un ou l'autre est en retard.

Ce que coûtent les choses en V32BASIC sur cette console, mesuré avec une boucle qui fait chacune cent fois par trame (la boucle elle-même coûte environ 10 cycles par tour) :

| Travail | Cycles, chacun |
|---|---|
| un `x = x + i` entier | 4 |
| un `f! = f! * 1.01 + 1` flottant | 6 |
| un appel à un `SUB` avec trois arguments | 22 |
| `SPRITE` | 150, plus ses pixels pour le GPU |
| un `LINE ... , BF` plein | 210, plus ses pixels |
| `DRAWTEXT` de dix lettres | 570 |
| `s$ = "SCORE" + STR$(i)` | 520 |
| `CIRCLE` de rayon 20 | 2 300 : il est dessiné point par point |

Un jeu avec une centaine de sprites, quelques lignes de texte et un peu d'arithmétique pour chaque objet n'utilise donc qu'une petite partie de la trame. Les jeux de cette série :

| Programme | CPU par trame, en moyenne | Pire trame |
|---|---|---|
| Catch (ce chapitre) | 1,5 % | 59 %, la toute première trame (démarrage) |
| Pong ([chapitre 10](10-tutorial-pong.fr.md)) | 3,4 % | 4,2 % |
| Snake ([chapitre 11](11-tutorial-snake.fr.md)) | 5,8 % | 32 % |
| Starfall ([chapitre 12](12-tutorial-scroller.fr.md)) | 15 % | 91 %, la trame qui charge un niveau |
| la démo graphique ([chapitre 7](07-graphics.fr.md)) | 29 % | ses nombreux `CIRCLE` |

## Mesurer

`v32sim` exécute une cartouche sans fenêtre, plus vite que le temps réel, et peut rendre compte de chaque trame. `--frame-stats=FILE` écrit une ligne de nombres par trame dans un fichier CSV et affiche un résumé :

```sh
$ v32sim -r -q --fast --max-frames=700 --input='START@30-31,RIGHT@40-200,DOWN@100-160' \
      --frame-stats=fs.csv bin/loop.v32
[frame-stats] 700 frames (first 0 skipped), csv fs.csv
[frame-stats] cpu: mean 1.48%  p95 1.51%  max 59.44%  frames at 100%: 0
[frame-stats] gpu: mean 5.88%  p95 6.66%  max 12.10%  frames at 100%: 0
[frame-stats] counter per frame         mean     p50     p95     p99     max        total
[frame-stats] gpu.draws                16.39      15      28      28      28        11472
...
[frame-stats] cpu.cycles             3697.06    3659    3771    3771  148606      2587942
```

- `--fast` s'exécute aussi vite que le permet la machine hôte, et `--max-frames` arrête l'exécution.
- `--input` maintient des boutons de la manette pendant des trames données : `START@30-31` appuie sur START pendant les trames 30 et 31, ce qui permet au script de jouer. `--input2` fait de même pour la manette 2.
- Le CSV contient une ligne par trame avec, entre autres, `cycles`, `cpu_pct`, `gpu_pct` et `end`, qui vaut `w` quand la trame s'est terminée à temps et `b` quand elle a débordé.
- `--screenshot-at=300 --screenshot-file=shot-%d.png` enregistre l'écran après la trame 300.

La ligne p95 compte davantage que la moyenne : un jeu correct en moyenne mais lent sur une trame sur vingt saccade. Le `max` mérite aussi un coup d'œil ; ici, c'est la première trame, pendant laquelle l'environnement d'exécution prépare l'écran.

## Rendre une trame moins coûteuse

Quand une trame est trop lente, mesurez d'abord, puis :

1. **Faites moins de choses par trame.** Le travail qui ne change pas à chaque trame (une carte, une table, une chaîne à afficher) peut être fait une seule fois, quand il change. Le scroller convertit sa carte en nombres une fois par niveau, pas une fois par trame.
2. **Dessinez moins.** Ne dessinez que ce qui est à l'écran ; les boucles de `CIRCLE` et de `PSET` sont la manière coûteuse de dessiner des formes, et un sprite de la même forme se dessine en une fois.
3. **Utilisez des entiers** là où les fractions ne sont pas nécessaires (`DEFINT A-Z`).
4. **Évitez le travail sur les chaînes dans les boucles** : `ASC(s$, n)` plutôt que `MID$`, et construisez le texte une seule fois.
5. **Désactivez les vérifications** une fois le jeu au point : `--no-bounds-check` supprime les tests d'indices.
6. **Utilisez la jumelle optimisée** que le script de compilation produit avec `v32opt`.

---

← [5. Le BASIC sur Vircon32](05-basic-on-vircon32.fr.md) · [Index](README.fr.md) · [7. Graphismes](07-graphics.fr.md) →
