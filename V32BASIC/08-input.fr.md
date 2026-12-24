[English](08-input.md) | [Español](08-input.es.md) | **Français**

# 8. Entrées

La console possède quatre ports de manette, et chaque manette a une croix directionnelle et sept boutons : A, B, X, Y, L, R et START. V32BASIC les lit avec trois fonctions : `PAD` pour « est-il enfoncé ? », `PADPRESSED` pour « vient-il d'être enfoncé ? » et `PADHELD` pour « depuis combien de temps ? ». Ce chapitre couvre ces trois fonctions, le jeu à plusieurs, les menus qui défilent tant qu'une direction est maintenue, les tests avec des entrées scriptées, et le clavier.

L'exemple est [examples/ch08-input/pads.bas](examples/ch08-input/pads.bas) : un tableau qui montre les quatre manettes, bouton par bouton.

![Quatre rangées de onze cases de boutons étiquetées de LEFT à START, une rangée par manette ; en dessous, un carré vert et une ligne qui compte les appuis](images/ch08-pads.png)

## Sommaire

- [Les boutons](#les-boutons)
- [PAD : maintenu](#pad--maintenu)
- [PADPRESSED : tout juste appuyé](#padpressed--tout-juste-appuyé)
- [PADHELD : depuis combien de temps](#padheld--depuis-combien-de-temps)
- [Se déplacer avec la croix directionnelle](#se-déplacer-avec-la-croix-directionnelle)
- [Répéter tant que c'est maintenu](#répéter-tant-que-cest-maintenu)
- [Plusieurs joueurs](#plusieurs-joueurs)
- [Tester avec des entrées scriptées](#tester-avec-des-entrées-scriptées)
- [Le clavier](#le-clavier)

## Les boutons

| Numéro | Bouton | Nom que lui donnent les exemples |
|---|---|---|
| 0 | croix, gauche | `BLEFT` |
| 1 | croix, droite | `BRIGHT` |
| 2 | croix, haut | `BUP` |
| 3 | croix, bas | `BDOWN` |
| 4 | A | `BA` |
| 5 | B | `BB` |
| 6 | X | `BX` |
| 7 | Y | `BY` |
| 8 | L | `BL` |
| 9 | R | `BR` |
| 10 | START | `BSTART` |

Chaque programme de cette série nomme ceux qu'il utilise avec une ligne `CONST`, pour que le code dise `PAD(BUP)` et non `PAD(2)` :

```basic
CONST BLEFT = 0, BRIGHT = 1, BUP = 2, BDOWN = 3, BA = 4, BB = 5, BSTART = 10
```

Les trois fonctions prennent le port de la manette comme second argument, de 0 à 3, et lisent le port 0, la première manette, en son absence. Une manette non branchée se lit comme si aucun bouton n'était maintenu. Un numéro de bouton hors de 0 à 10 ou un port hors de 0 à 3 provoque `Illegal function call`.

## PAD : maintenu

`PAD(button[, port])` vaut **-1 tant que le bouton est enfoncé** et 0 tant qu'il est relâché. C'est la question à poser pour tout ce qui est continu : une raquette qui se déplace tant que la croix est maintenue, un vaisseau qui tire tant que A est maintenu.

```basic
IF PAD(BUP) THEN y = y - SPEED
```

## PADPRESSED : tout juste appuyé

`PADPRESSED(button[, port])` vaut -1 uniquement pendant **la première trame** où le bouton est enfoncé, puis 0 jusqu'à ce qu'il ait été relâché et enfoncé de nouveau. C'est la question à poser pour tout ce qui se produit une fois par appui : START qui met le jeu en pause, un menu qui descend d'une ligne, un virage du serpent.

```basic
IF PADPRESSED(BSTART) THEN ChangeState STPAUSED
```

Avec `PAD` à cet endroit, le jeu se mettrait en pause et reprendrait à chaque trame où START est maintenu : soixante fois par seconde.

La console compte elle-même les trames : `PADPRESSED` ne dépend donc pas de ce que le programme a demandé à la trame précédente. On peut l'interroger autant de fois qu'on veut dans une trame, depuis n'importe quelle procédure, et il donne chaque fois la même réponse. (Si une trame du jeu prend du retard, un appui qui dure exactement une trame peut être manqué ; un appui humain en dure plusieurs.)

## PADHELD : depuis combien de temps

`PADHELD(button[, port])` est le nombre de trames depuis lesquelles le bouton est enfoncé : 1 à la première trame (quand `PADPRESSED` vaut -1), 2 à la suivante, et 0 tant qu'il est relâché. Dans l'exemple, une barre sous chaque bouton s'allonge tant qu'il est maintenu :

```basic
held = PADHELD(b, port)                 ' trames de maintien : 0 quand il est relâché
IF held > 0 THEN LINE (bx, top + 34)-(bx + held MOD 48, top + 39), colBar, BF
```

Elle répond à des questions comme « A est-il maintenu depuis une seconde ? » (`PADHELD(BA) >= 60`), pour un tir chargé, et c'est d'elle qu'est faite la répétition des touches ([plus bas](#répéter-tant-que-cest-maintenu)).

## Se déplacer avec la croix directionnelle

Comme un bouton maintenu vaut -1, la différence entre deux boutons vaut -1, 0 ou +1, ce qui donne la direction du déplacement :

```basic
x = x + 3 * (PAD(BLEFT) - PAD(BRIGHT))   ' +3 quand RIGHT est maintenu, -3 pour LEFT, 0 pour les deux ou aucun
y = y + 3 * (PAD(BUP) - PAD(BDOWN))
```

Les signes semblent inversés au premier abord : RIGHT maintenu donne `PAD(BRIGHT)` égal à -1, et `0 - (-1)` vaut +1. Écrivez-le une fois dans une fonction utilitaire et n'y pensez plus. La même chose fonctionne avec `PADPRESSED` pour des déplacements d'un pas par appui, comme le fait le labyrinthe du [chapitre 13](13-data-includes-and-saves.fr.md) :

```basic
nx = px + PADPRESSED(BLEFT) - PADPRESSED(BRIGHT)    ' une case à gauche ou à droite par appui
```

Maintenir une diagonale déplace dans les deux sens à la fois : une diagonale est donc environ 1,4 fois plus rapide qu'une ligne droite. Pour un jeu où cela compte, multipliez le pas par 0,7071 quand les deux sont non nuls.

## Répéter tant que c'est maintenu

Un menu doit descendre d'une ligne par appui, puis continuer, un peu plus vite, tant que la direction est maintenue, comme un clavier qui répète. `PADHELD` en fait une fonction :

```basic
' -1 quand un bouton vient d'être enfoncé, puis de nouveau toutes les `interval` trames une fois qu'il est
' maintenu depuis `delay` : la façon dont un menu défile tant qu'une direction est maintenue
FUNCTION PadRepeat (b, delay, interval)
    held = PADHELD(b)
    PadRepeat = held = 1 OR (held >= delay AND (held - delay) MOD interval = 0)
END FUNCTION
```

La saisie du nom dans Snake ([chapitre 11](11-tutorial-snake.fr.md#la-saisie-du-nom)) change une lettre avec `PadRepeat(BUP, 20, 6)` : une fois à l'appui, puis, au bout d'un tiers de seconde, dix fois par seconde.

## Plusieurs joueurs

Chaque joueur lit son propre port. Pong donne le port 0 au joueur 1 et le port 1 au joueur 2, et conserve le port dans l'enregistrement de la raquette, si bien qu'une seule procédure déplace l'une ou l'autre :

```basic
SUB PaddleUpdate (i)
    g = paddle(i).gamepad
    IF g = NOPAD THEN
        dy! = CpuSteer!(i)                          ' c'est l'ordinateur qui joue celle-ci
    ELSE
        dy! = (PAD(BUP, g) - PAD(BDOWN, g)) * PADDLESPEED
    END IF
    ...
END SUB
```

Un port n'est pas un joueur tant qu'un jeu n'en a pas décidé ainsi. Décidez quels ports peuvent mettre le jeu en pause : Pong permet toujours au START de la manette 1 de mettre en pause, et à celui de la manette 2 seulement dans une partie à deux joueurs, pour qu'une seconde manette oubliée par terre ne puisse pas interrompre la partie de quelqu'un d'autre.

## Tester avec des entrées scriptées

`v32sim` peut maintenir des boutons sur des trames choisies, pour qu'un test puisse jouer au jeu. `--input` concerne la manette 1 et `--input2` la manette 2. Un script est une liste de `BUTTON@FIRST-LAST` (ou `@FRAME` pour une seule trame), avec les boutons nommés `LEFT RIGHT UP DOWN A B X Y L R START`, et `+` pour en maintenir plusieurs à la fois :

```sh
$ v32sim -r -q --fast --max-frames=400 \
      --input='START@30-31,UP@60-120,A+RIGHT@130-200' --input2='DOWN@60-90' \
      --screenshot-at=150 --screenshot-file=pads-%d.png bin/pads.v32
```

La trame 0 est la première trame de la cartouche. Pour que `PADPRESSED` compte deux appuis, le bouton doit être relâché puis enfoncé de nouveau : `START@100-101,START@110-111`, et non `START@100-111`. Chaque jeu de cette série a été joué de cette façon avant que ses images ne soient prises.

## Le clavier

Les entrées clavier de QBasic fonctionnent aussi, pour les programmes qui relèvent plus du programme que du jeu :

- `INKEY$` renvoie la prochaine touche tapée, ou `""` (et attend la trame suivante) s'il n'y en a pas. Les touches spéciales arrivent sous forme de deux caractères, comme en QBasic : `CHR$(0) + "H"` est la flèche haut, `"P"` bas, `"K"` gauche, `"M"` droite.
- `INPUT` et `LINE INPUT` lisent une ligne.
- `KEYDOWN(key)` vaut -1 tant qu'une touche est maintenue : une lettre ou un chiffre désigné par son code (`KEYDOWN(ASC("A"))`), ou 1 à 4 pour les flèches.

Ils lisent un **clavier v32kbd**, qui se branche sur un port de manette, n'importe lequel sauf le premier : le programme le trouve quand une touche est enfoncée (il faut V32BASIC `20261218-dev` ou plus récent). `--kbd-port=N` fixe le port, de 1 à 3, et `--kbd-port=0` signifie sans clavier. Sans clavier, c'est la manette 1 qui tape : la croix donne les flèches, A et START donnent Entrée, B Échap et X une espace, si bien qu'un programme écrit pour les flèches se joue avec une manette. `INPUT` sans clavier ouvre un clavier à l'écran (la croix et A pour taper, START pour Entrée). Un jeu qui lit la première manette avec `PAD` et accepte aussi la frappe au clavier peut mettre `'$PADKEYS: 'OFF'` en tête, pour que la manette ne tape rien.

---

← [7. Graphismes](07-graphics.fr.md) · [Index](README.fr.md) · [9. Son](09-sound.fr.md) →
