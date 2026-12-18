[English](06-is-it-still-my-game.md) | [Español](06-is-it-still-my-game.es.md) | **Français**

# 6. Est-ce encore mon jeu ?

> **Parcours :** créateur de jeux. Il vous faut les outils du [chapitre 4](04-the-optimized-twin.fr.md) et v32sim. Aucune lecture d'assembleur n'est nécessaire.

L'unique règle de v32opt est que le programme optimisé fait ce que faisait l'original ([chapitre 1](01-introduction.fr.md)). Ce chapitre explique comment le vérifier pour votre propre jeu, sans lire une ligne d'assembleur : jouez aux deux cartouches, puis laissez v32sim les exécuter côte à côte avec les mêmes boutons et la même horloge, et comparez ce qu'elles ont fait, trame par trame. Il montre aussi le seul type de différence *attendu* : un jumeau assez rapide pour suivre le rythme là où la cartouche simple perd des trames.

## Sommaire

- [Jouez aux deux](#jouez-aux-deux)
- [La même exécution, deux fois](#la-même-exécution-deux-fois)
- [Comparer ce qui a été dessiné et joué](#comparer-ce-qui-a-été-dessiné-et-joué)
- [Comparer des captures d'écran](#comparer-des-captures-décran)
- [La différence attendue : les trames perdues](#la-différence-attendue--les-trames-perdues)
- [Les entrées dans un jeu qui perd des trames](#les-entrées-dans-un-jeu-qui-perd-des-trames)
- [Une vraie différence](#une-vraie-différence)
- [Résumé](#résumé)

## Jouez aux deux

Le test le plus simple est celui que la compilation a déjà préparé : `bin/NAME.v32` et `bin/NAMEOpt.v32` côte à côte. Chargez chacune dans l'émulateur Vircon32 et jouez le même passage du jeu, la barre de titre vous indiquant laquelle est laquelle (`... [optimized]`). Cherchez tout ce qui n'est pas identique : un sprite au mauvais endroit, un son qui ne se joue pas, un score qui compte différemment, un niveau qui ne se termine pas.

Faites-le : c'est ainsi que vous remarquerez les choses qu'aucun compteur ne mesure, comme un jeu qu'on *ressent* différemment. Cette méthode a pourtant deux faiblesses : vous ne pouvez pas appuyer sur les boutons deux fois exactement aux mêmes moments, et une différence qui n'apparaît qu'une fois en dix minutes passe facilement inaperçue. La suite du chapitre élimine les deux. (L'émulateur lui-même n'a pas été lancé pour ce chapitre ; tout ce qui suit utilise v32sim.)

## La même exécution, deux fois

v32sim exécute une cartouche sans fenêtre et peut rendre chaque exécution identique :

| Option | Rend identique à chaque fois |
|---|---|
| `--input='Start@20-21,Left@100-160'` | les boutons : maintenus pendant ces trames de la cartouche (la trame 0 est la première de la cartouche, après le BIOS) |
| `--seed=1` | le générateur de nombres aléatoires de la console |
| `--fixed-clock` | la date et l'heure que lit la cartouche |
| `--fast` | rien, mais l'exécution n'attend plus le temps réel |

Exécutez les deux cartouches avec les mêmes options et elles reçoivent exactement les mêmes entrées exactement aux mêmes trames. Si le programme optimisé fait ce que fait le programme simple, tout ce qu'ils affichent et jouent est identique. Le [chapitre 5](05-choosing-a-level.fr.md) s'en servait déjà : la colonne `sig` de `levels.sh` était une somme de contrôle de ce que chaque exécution avait dessiné et joué, et elle était la même pour chaque niveau de chaque jeu.

## Comparer ce qui a été dessiné et joué

Une somme de contrôle dit *si* ; pour trouver *où*, comparez les exécutions trame par trame. [`examples/ch06-compare/compare.sh`](examples/ch06-compare/compare.sh) le fait. Il exécute les deux cartouches avec l'option `--frame-stats` de v32sim (une ligne CSV par trame), et compare trois décomptes à chaque trame : objets dessinés, pixels dessinés, sons lancés. Pour le match de démonstration du Pong en C ([chapitre 5](05-choosing-a-level.fr.md#quatre-jeux-cinq-compilations-chacun)) :

```text
$ sh compare.sh bin/pong.v32 bin/pongOpt.v32 10700 'Up@50-50,Start@60-60'
a: bin/pong.v32: 10700 frames, 0 out of cycles
b: bin/pongOpt.v32: 10700 frames, 0 out of cycles
frame by frame: the same in all 10700 frames
```

Trois minutes d'un match ordinateur contre ordinateur, avec 74 renvois de raquette, 66 rebonds sur les murs et 11 points ([le chapitre 10 de v32cc](../v32cc/10-tutorial-pong.fr.md#est-ce-quil-joue-vraiment--un-match-scripté) les a comptés), et pas une seule trame ne diffère dans ce qu'elle a dessiné ou joué. Le moindre changement dans la trajectoire de la balle modifierait le moment où les sons commencent et celui où le score est dessiné, donc cette vérification est plus solide qu'il n'y paraît.

Les décomptes ne peuvent pourtant pas voir *où* quelque chose a été dessiné : un sprite décalé de trois pixels vers la gauche représente le même nombre de pixels. Pour cela, comparez des images.

> [!TIP]
> Définissez `V32BIOS=/path/to/StandardBios.v32` avant de lancer `compare.sh` (ou `levels.sh`) si votre v32sim a besoin qu'on lui dise où se trouve le BIOS. Les deux scripts le transmettent sous la forme `-B`.

## Comparer des captures d'écran

`--screenshot-at` enregistre l'écran aux trames que vous indiquez (comptées depuis la première de la cartouche, comme `--input`). Deux exécutions, les mêmes trames, et `cmp` dit si les fichiers sont identiques :

```sh
$ v32sim -q -r --fast --seed=1 --fixed-clock --max-frames=1000 --input='Start@20-21' \
    --screenshot-at=100,300,500 --screenshot-file=plain-%d.png bin/pong.v32 </dev/null
$ v32sim -q -r --fast --seed=1 --fixed-clock --max-frames=1000 --input='Start@20-21' \
    --screenshot-at=100,300,500 --screenshot-file=opt-%d.png bin/pongOpt.v32 </dev/null
$ for f in 100 300 500; do cmp -s plain-$f.png opt-$f.png && echo "$f same" || echo "$f DIFFERENT"; done
100 same
300 same
500 same
```

(C'était le Pong en assembleur, un match à un joueur où le joueur reste immobile.)

v32sim écrit le même PNG pour le même écran, donc des fichiers identiques signifient des images identiques. Choisissez des trames qui montrent quelque chose : la balle en jeu, un moment chargé, le score, la fin du niveau. Quand une trame diffère, regardez les deux images ; la plupart des visionneuses peuvent afficher deux fichiers côte à côte, et la différence saute généralement aux yeux une fois qu'on sait quelle trame regarder.

## La différence attendue : les trames perdues

Voici un programme dont les deux cartouches ne concordent *pas* trame par trame, et qui sont pourtant toutes deux correctes. [`examples/ch06-compare/busy.c`](examples/ch06-compare/busy.c) déplace la lettre O à travers l'écran, de 4 pixels à chaque tour de sa boucle, et tous les 30 tours il fait aussi un gros calcul :

```c
while( 1 )
{
    if( pass % 30 == 29 )
        big_calculation();

    clear_screen( color_black );
    print_at( x, 170, "O" );
    x = (x + 4) % 640;
    pass++;
    end_frame();
}
```

Compilez-le avec la recette habituelle, dans le dossier de l'exemple :

```sh
$ v32cc busy.c -o obj/busy.asm --rom-xml obj/busy.xml && ./Make.sh
$ sh compare.sh bin/busy.v32 bin/busyOpt.v32 600
a: bin/busy.v32: 600 frames, 11 out of cycles
b: bin/busyOpt.v32: 600 frames, 0 out of cycles
frame by frame: first difference at frame 280
pass by pass:   the same (up to the shorter of the two): the same frames, shown at different times
```

La cartouche simple **a manqué de cycles** 11 fois en 600 trames ; le jumeau jamais. Les statistiques par trame montrent pourquoi (`v32sim ... --frame-stats=busy.csv bin/busy.v32`, puis les lignes autour de la trame 280) :

```text
frame,cycles,cpu_pct,gpu_pixels,gpu_pct,end
279,117,0.05,115400,5.57,w
280,250000,100.00,0,0.00,b
281,38129,15.25,115400,5.57,w
```

Dans la compilation simple, le tour qui contient le gros calcul demande 288 129 cycles, plus que les 250 000 d'une trame. La trame 280 se termine alors que le programme calcule encore (`end` vaut `b`, le budget est épuisé, et rien n'a été dessiné), et l'écran est dessiné à la trame 281 à la place. Dans le jumeau, le même tour demande 204 082 cycles, surtout parce qu'`inline` a collé la petite fonction `mix` dans la boucle qui l'appelle 12 000 fois, et tout le tour tient dans la trame 280. À partir de là, la cartouche simple a une trame de retard, et une de plus après chaque gros calcul.

C'est la deuxième ligne de `compare.sh` qui vous dit qu'il ne s'agit pas d'un bogue. En plus de comparer la trame 1 avec la trame 1, elle aligne les *tours* : chaque trame que le programme a terminée, le travail d'une trame qui a manqué de cycles étant ajouté à la trame qui l'a terminé. Tour par tour, les deux cartouches ont dessiné et joué les mêmes choses. Elles les ont seulement dessinées à des moments différents.

Les captures d'écran montrent la même chose :

```text
$ v32sim -q -r --fast --fixed-clock --max-frames=500 --screenshot-at=150,155 \
    --screenshot-file=plain-%d.png bin/busy.v32 </dev/null
[screenshot] frame 150: wrote plain-150.png
[screenshot] frame 155: wrote plain-155.png
$ v32sim -q -r --fast --fixed-clock --max-frames=500 --screenshot-at=150 \
    --screenshot-file=opt-%d.png bin/busyOpt.v32 </dev/null
[screenshot] frame 150: wrote opt-150.png
$ cmp plain-150.png opt-150.png
plain-150.png opt-150.png differ: char 334169, line 4
$ cmp plain-155.png opt-150.png && echo identical
identical
```

À la trame 150, le O de la cartouche simple est à x = 585, celui du jumeau à x = 601 : quatre tours de retard. Cinq trames plus tard, la cartouche simple atteint exactement l'image du jumeau.

C'est le jumeau qui fait son travail. Un jeu qui manque de cycles a des à-coups, et la compilation optimisée, qui demande moins de cycles, en a moins ou pas du tout. Deux choses indiquent qu'il s'agit de cela et non d'un bogue :

- l'exécution simple a des trames qui ont manqué de cycles (`out of cycles` ci-dessus, `frames at 100%` dans le résumé de v32sim, `b` dans le CSV) là où le jumeau n'en a pas, et la première différence se trouve à l'une de ces trames ;
- tour par tour, ou en comparant une capture avec une capture un peu plus tardive, les deux concordent.

Un jeu qui ne manque jamais de cycles dans aucune des deux compilations, comme tous les Pong du [chapitre 5](05-choosing-a-level.fr.md), n'a pas cette excuse : ses deux exécutions doivent concorder trame par trame.

## Les entrées dans un jeu qui perd des trames

Les entrées scriptées sont données par trame, ce qui a une conséquence pour un jeu comme `busy.c`. Si la cartouche simple a quatre trames de retard quand `--input` appuie sur un bouton, l'appui arrive à un moment différent du *jeu* dans les deux exécutions : le jumeau le voit pendant un tour, la cartouche simple pendant un autre. À partir de là, les deux parties peuvent réellement diverger (un saut qui a commencé plus tôt, un tir qui a touché ou manqué), et aucune n'est fausse.

Donc, quand la cartouche simple perd des trames, ne comparez les deux exécutions que jusqu'à la première trame perdue, ou comparez sans entrées, ou mesurez la comparaison par rapport au comportement de la cartouche simple *elle-même* lors d'une seconde exécution. (Cette conséquence découle du fonctionnement de `--input` ; elle n'a pas été testée ici avec un jeu, car aucun des jeux des séries ne perd de trames.) Il en va de même quand vous jouez aux deux dans l'émulateur : un jeu qui a des à-coups dans une compilation se joue aussi un peu différemment entre vos mains.

## Une vraie différence

Un bogue dans la compilation optimisée se présente autrement : non pas les mêmes trames en retard, mais des trames qui ne sont pas du tout les mêmes. Un sprite à un autre endroit dans la comparaison tour par tour, un son qu'une compilation joue et que l'autre ne joue jamais, un écran que la compilation simple n'affiche jamais. Dans les termes de `compare.sh`, `pass by pass: first difference at finished frame N` (avec les numéros de trame des deux exécutions), et des captures de ces trames qui ne correspondent à aucune trame voisine.

Quand vous voyez cela :

1. Gardez la cartouche simple : livrez-la, ou compilez avec `NO_OPT=1`, jusqu'à en savoir plus.
2. Essayez un niveau inférieur (`V32OPT_FLAGS=-O2 ./Make.sh`, puis `-O1`) et comparez à nouveau. Le niveau auquel la différence apparaît restreint la recherche à ses passes.
3. Lisez le [chapitre 7](07-when-something-breaks.fr.md), qui va de ce niveau à la passe unique, et de la passe au changement unique, avec `-fno-NAME`, `--trigger-max` et `-d`, et se termine par un rapport de bogue sur lequel le projet v32opt peut agir.

Cela vaut aussi la peine de jeter d'abord un œil à votre propre code. Une différence peut être causée par du code qui lit de la mémoire qu'il n'a jamais écrite, ou qui dépend du temps que prend une opération : l'optimiseur a le droit de changer l'un comme l'autre, et la compilation simple ne fonctionnait que par chance. Le [chapitre 7](07-when-something-breaks.fr.md) montre comment distinguer les deux cas.

## Résumé

- Jouez aux deux cartouches ; puis comparez-les dans v32sim, où les entrées (`--input`), les nombres aléatoires (`--seed`) et l'horloge (`--fixed-clock`) sont les mêmes pour les deux exécutions.
- `compare.sh A.v32 B.v32 FRAMES 'INPUT'` compare ce que chaque trame a dessiné et joué, et trouve la première trame qui diffère. Les décomptes ne voient pas les positions : comparez des captures d'écran (`--screenshot-at`, puis `cmp`) des trames qui comptent.
- Un jeu qui ne manque jamais de cycles doit concorder trame par trame. Le match de démonstration de Pong l'a fait, sur 10 700 trames.
- La différence attendue : la compilation simple manque de cycles (trames `b`) là où le jumeau n'en manque pas, et prend du retard. Tour par tour, et en comparant une capture avec une capture plus tardive, les deux concordent toujours.
- Avec des trames perdues, les entrées scriptées atteignent les deux parties à des moments différents, donc comparez jusqu'à la première trame perdue.
- Une vraie différence, ce sont des trames qui ne concordent à aucun moment. Gardez la compilation simple, essayez des niveaux inférieurs, et passez au chapitre 7.

| Vous voulez | Faites |
|---|---|
| la même exécution deux fois | `v32sim -q -r --fast --seed=1 --fixed-clock --input='...' CART </dev/null` |
| comparer deux cartouches, trame par trame et tour par tour | `sh compare.sh bin/NAME.v32 bin/NAMEOpt.v32 FRAMES 'INPUT'` |
| comparer des images | `--screenshot-at=100,300 --screenshot-file=a-%d.png`, puis `cmp` |
| trouver les trames qui ont manqué de cycles | `end` = `b` dans le CSV de `--frame-stats` ; `frames at 100%` dans le résumé |

Précédent : [Choisir un niveau](05-choosing-a-level.fr.md) · Haut : [Index](README.fr.md) · Suivant : [Quand quelque chose casse](07-when-something-breaks.fr.md)
