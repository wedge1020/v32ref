[English](11-tutorial-snake.md) | [Español](11-tutorial-snake.es.md) | **Français**

# 11. Tutoriel : Snake

Le deuxième jeu : un Snake sur une grille, avec des pommes qui allongent et accélèrent le serpent, un ordinateur qui joue une démo, une pause, et un tableau des meilleurs scores avec trois initiales, conservé sur la carte mémoire. Pong portait sur le mouvement en fractions de pixel ; Snake porte sur les données : une grille, un tampon circulaire, une file d'attente et un tableau qui doit survivre à l'extinction de la console.

C'est le même jeu que dans les séries [v32cc](../v32cc/11-tutorial-snake.fr.md) et [v32lua](../v32lua/11-tutorial-snake.fr.md), avec les mêmes règles et les mêmes nombres. Les sources se trouvent dans [examples/snake/](examples/snake/README.fr.md).

![SNAKE en grandes lettres vertes, le menu PLAY et DEMO avec une pomme à côté de PLAY, un tableau de cinq meilleurs scores, et la ligne NO MEMORY CARD: SCORES WILL NOT BE SAVED](images/ch11-title.png)

## Sommaire

- [La conception](#la-conception)
  - [Uniquement des nombres entiers : DEFINT A-Z](#uniquement-des-nombres-entiers--defint-a-z)
- [Les ressources](#les-ressources)
- [Étape 1 : un serpent qui se dirige](#étape-1--un-serpent-qui-se-dirige)
  - [Le serpent comme tampon circulaire](#le-serpent-comme-tampon-circulaire)
  - [Les directions sous forme de nombres](#les-directions-sous-forme-de-nombres)
  - [Une file d'attente de virages](#une-file-dattente-de-virages)
  - [Dessiner le serpent](#dessiner-le-serpent)
- [Étape 2 : pommes, croissance et vitesse](#étape-2--pommes-croissance-et-vitesse)
  - [La grille d'occupation](#la-grille-doccupation)
  - [Entrer dans la case de la queue](#entrer-dans-la-case-de-la-queue)
  - [Placer une pomme équitablement](#placer-une-pomme-équitablement)
  - [Vitesse et score](#vitesse-et-score)
- [Étape 3 : le jeu complet](#étape-3--le-jeu-complet)
  - [Les états](#les-états)
  - [Le joueur ordinateur](#le-joueur-ordinateur)
  - [Mourir](#la-mort)
  - [Le tableau des meilleurs scores](#le-tableau-des-meilleurs-scores)
  - [La saisie du nom](#la-saisie-du-nom)
  - [La carte mémoire](#la-carte-mémoire)
  - [Le son](#le-son)
- [Tester la carte sans humain](#tester-la-carte-sans-humain)
- [Ce qu'il coûte](#ce-que-ça-coûte)
- [Compilez et lancez](#compilez-et-lancez)
- [Idées pour aller plus loin](#idées-pour-aller-plus-loin)

## La conception

Le plateau fait 32 x 17 cases de 20 x 20 pixels : 640 x 340, sous une bande de 20 pixels pour le score. Le serpent avance d'une case à la fois, toutes les quelques trames ; la croix directionnelle le fait tourner. Une pomme l'allonge de 3 cases, augmente le score et, toutes les deux pommes, le rend plus rapide d'une trame, de 12 trames par pas (5 pas par seconde) jusqu'à 5 (12 par seconde). Un mur ou son propre corps le tue. Un score qui bat l'un de ceux du tableau des cinq meilleurs demande trois initiales, et le tableau est sauvegardé sur la carte mémoire.

```basic
CONST CELL = 20                     ' une case fait 20 x 20 pixels
CONST GRIDW = 32                    ' 32 cases en largeur : 640 pixels
CONST GRIDH = 17                    ' 17 cases en hauteur : 340 pixels, sous une bande de 20 pixels pour le texte
CONST MAXLEN = GRIDW * GRIDH        ' la plus grande longueur possible d'un serpent : il remplit le plateau
CONST STEPSTART = 12                ' trames par pas au départ : 5 pas par seconde
CONST STEPMIN = 5                   ' et le minimum jamais atteint : 12 pas par seconde
CONST FOODSPERLEVEL = 2             ' le serpent gagne une trame de vitesse toutes les FOODSPERLEVEL pommes
CONST GROWPERFOOD = 3               ' cases gagnées pour chaque pomme
CONST FOODPOINTS = 10               ' les points d'une pomme, plus le niveau
```

### Uniquement des nombres entiers : DEFINT A-Z

Snake n'a pas de fractions. Chaque position est une case, chaque durée est un nombre de trames. Les trois programmes commencent donc par

```basic
DEFINT A-Z                          ' les noms sans suffixe sont des nombres entiers : Snake n'a pas de fractions
```

ce qui fait de tout nom sans suffixe un INTEGER ([chapitre 5](05-basic-on-vircon32.fr.md#choisir-les-types--defint-et-suffixes)). Le seul SINGLE du jeu est l'angle d'un sprite, écrit avec son `!`. Les couleurs y tiennent aussi : un INTEGER fait 32 bits, tout comme une couleur `RGB`.

## Les ressources

`make_assets.py` écrit `assets/snake.png`, de 128 x 64, ainsi que quatre sons. Chaque image occupe une case de 20 x 20, dessinée en blanc (la teinte la colore), sauf la pomme, qui est rouge :

| Sprite | Emplacement | Contenu |
|---|---|---|
| `SPHEAD` | (0, 0)-(19, 19) | la tête, tournée vers la droite, avec deux yeux |
| `SPBODY` | (24, 0)-(43, 19) | un carré arrondi |
| `SPTAIL` | (48, 0)-(67, 19) | la queue, la pointe à droite |
| `SPFOOD` | (72, 0)-(91, 19) | la pomme, avec ses propres couleurs |
| `SPDEAD` | (0, 24)-(19, 43) | la tête avec les yeux en croix |

Chacun a son point d'ancrage en son milieu, (10, 10) : un sprite est donc placé au centre de sa case et pivote autour de ce centre. La tête et la queue sont tournées vers la droite à l'angle 0 ; un quart de tour les oriente vers le bas, deux vers la gauche, trois vers le haut.

## Étape 1 : un serpent qui se dirige

[snake1.bas](examples/snake/snake1.bas) contient un serpent qui avance, tourne et grandit quand on appuie sur A. Un mur le fait simplement repartir.

![Le plateau avec un petit serpent dégradé du vert foncé à la queue au vert clair à la tête, et la ligne D-PAD STEERS A GROWS LENGTH 5](images/ch11-step1.png)

### Le serpent comme tampon circulaire

La façon évidente de représenter un serpent est une liste de cases de la queue à la tête, où chaque pas ajoute une case à la tête et en retire une à la queue. Retirer le premier élément d'un tableau oblige à décaler tous les autres d'une place : pour un serpent de 400 cases, 400 déplacements à chaque pas.

Un **tampon circulaire** ne déplace rien. Les cases sont rangées dans deux tableaux assez grands pour le serpent le plus long, et deux nombres indiquent où se trouve le serpent dans ces tableaux :

```basic
' le serpent : un anneau de cases, sa direction, les virages en attente et la croissance qui lui est due
DIM SHARED cellX(MAXLEN - 1), cellY(MAXLEN - 1)
DIM SHARED head, snakeLen, heading, queue(QUEUELEN - 1), queued, grow
```

`head` est l'indice de la tête ; le serpent est formé des `snakeLen` cases qui s'y terminent, en remontant en arrière et en rebouclant de 0 à `MAXLEN - 1`. Un pas écrit la nouvelle tête à la place suivante et abandonne la place de la queue ; les cases intermédiaires ne sont jamais touchées :

```basic
    ' la tête avance d'une place dans l'anneau ; la place de la queue est abandonnée ...
    head = (head + 1) MOD MAXLEN
    cellX(head) = nx
    cellY(head) = ny
    IF grow > 0 THEN                            ' ... sauf si le serpent grandit : il la garde alors
        grow = grow - 1
        snakeLen = snakeLen + 1
    END IF
```

Grandir n'est même pas une opération à part : la longueur augmente de un, donc l'ancienne queue reste dans le serpent. Pour trouver la i-ème case du serpent, en comptant depuis la queue :

```basic
' l'indice dans l'anneau de la i-ème case du serpent, comptée depuis la queue : 0 est la queue
FUNCTION SnakeIndex (i)
    SnakeIndex = (head - snakeLen + 1 + i + MAXLEN) MOD MAXLEN
END FUNCTION
```

Le `+ MAXLEN` garde le nombre positif avant le `MOD`, car le `MOD` d'un nombre négatif est négatif en BASIC, comme en C ([chapitre 5](05-basic-on-vircon32.fr.md#arithmétique-et-arrondi)).

### Les directions sous forme de nombres

Les quatre directions sont numérotées dans le sens horaire à partir de la droite : 0 droite, 1 bas, 2 gauche, 3 haut. Avec cet ordre, un virage à droite vaut +1, un demi-tour +2, et l'angle de la tête vaut un quart de tour par unité. Trois petites tables, lues dans des `DATA`, donnent pour chaque direction son pas et le bouton qui la demande :

```basic
CONST DRIGHT = 0, DDOWN = 1, DLEFT = 2, DUP = 3

DIM SHARED dirDX(3), dirDY(3), dirButton(3)
FOR d = 0 TO 3
    READ dirDX(d), dirDY(d), dirButton(d)
NEXT
DATA 1, 0, 1,   0, 1, 3,   -1, 0, 0,   0, -1, 2
```

### Une file d'attente de virages

Le serpent avance toutes les 12 trames, mais un joueur peut appuyer sur deux directions pendant ces 12 trames : en allant à droite, DOWN puis LEFT, pour revenir sur ses pas une rangée plus bas. Si seul le dernier appui comptait, LEFT l'emporterait, et LEFT est un demi-tour : le virage serait perdu. Les virages attendent donc dans une file de deux, et chaque nouveau virage est comparé à la direction que le serpent *aura*, c'est-à-dire la dernière mise en file :

```basic
' demande un virage : il est comparé à la direction qu'aura le serpent au moment où il y arrivera
SUB SnakeTurn (d)
    IF queued > 0 THEN last = queue(queued - 1) ELSE last = heading
    IF d = last OR d = (last + 2) MOD 4 THEN EXIT SUB   ' pas de changement, ou un demi-tour : ignorés tous les deux
    IF queued < QUEUELEN THEN
        queue(queued) = d
        queued = queued + 1
    END IF
END SUB
```

Chaque pas retire le plus ancien virage en tête de la file. La mise à jour lit la croix avec `PADPRESSED`, si bien que maintenir une direction demande un seul virage, et non un par trame ([chapitre 8](08-input.fr.md#padpressed--tout-juste-appuyé)) :

```basic
    FOR d = 0 TO 3
        IF PADPRESSED(dirButton(d)) THEN SnakeTurn d
    NEXT
```

### Dessiner le serpent

Le serpent est dessiné de la queue à la tête, chaque case un ton plus clair, la tête orientée selon sa direction et la queue selon la direction depuis la case qui la précède :

```basic
SUB DrawSnake
    n = snakeLen
    FOR i = 0 TO n - 1
        k = SnakeIndex(i)
        c = RGB(TAILR + (HEADR - TAILR) * i \ n, TAILG + (HEADG - TAILG) * i \ n, TAILB + (HEADB - TAILB) * i \ n)
        IF i = n - 1 THEN
            PutCell SPHEAD, cellX(k), cellY(k), heading * HALFPI!, colHead
        ELSEIF i = 0 THEN
            k1 = SnakeIndex(1)                  ' la queue pointe à l'opposé de la case qui la précède
            PutCell SPTAIL, cellX(k), cellY(k), StepDir(cellX(k1), cellY(k1), cellX(k), cellY(k)) * HALFPI!, c
        ELSE
            PutCell SPBODY, cellX(k), cellY(k), 0, c
        END IF
    NEXT
END SUB
```

Le dégradé mélange les deux couleurs en nombres entiers : `(HEADR - TAILR) * i \ n` est la part de la différence revenant à la case i. Multiplier avant de diviser préserve la précision.

## Étape 2 : pommes, croissance et vitesse

[snake2.bas](examples/snake/snake2.bas) ajoute une pomme, un score, un niveau et l'accélération, et rend le corps solide. Mourir fait encore simplement repartir.

![Un serpent de six cases allant vers la gauche avec une pomme juste devant lui, et SCORE 11, LENGTH 6 et LEVEL 1 dans la bande du haut](images/ch11-step2.png)

### La grille d'occupation

La case devant fait-elle partie du serpent ? Le tampon circulaire pourrait répondre en parcourant tout le serpent, à chaque pas. Une seconde représentation du même serpent répond immédiatement : une grille avec un 1 partout où se trouve le serpent.

```basic
DIM SHARED occupied(GRIDH - 1, GRIDW - 1)  ' 1 là où se trouve une case du serpent
```

Chaque pas la maintient exacte avec deux écritures : la case de la queue passe à 0 (sauf si le serpent grandit) et celle de la tête à 1. L'anneau connaît l'ordre des cases, la grille sait quelles cases sont prises ; chacun répond à sa propre question en un seul coup d'œil.

### Entrer dans la case de la queue

Un pas vérifie la case devant et indique ce qui s'est passé :

```basic
FUNCTION CanEnter (x, y)
    CanEnter = 0
    IF NOT Inside(x, y) THEN EXIT FUNCTION
    IF occupied(y, x) = 0 THEN
        CanEnter = -1
    ELSEIF grow = 0 THEN
        t = SnakeIndex(0)
        IF x = cellX(t) AND y = cellY(t) THEN CanEnter = -1
    END IF
END FUNCTION
```

Le second cas est le plus subtil. La case où se trouve la queue est libre au moment où la tête y arrive, parce que la queue avance pendant le même pas, sauf si le serpent grandit, auquel cas la queue reste en place. Un serpent qui poursuit sa propre queue en tournant dans un petit carré est autorisé ; sans ce test, il mourrait.

### Placer une pomme équitablement

La pomme va sur une case libre, chaque case libre ayant la même probabilité. Tirer des cases au hasard jusqu'à en trouver une libre fonctionne sur un plateau vide, et prend de plus en plus de temps à mesure que le serpent le remplit. À la place, comptez les cases libres, tirez un nombre inférieur à ce compte, et parcourez le plateau jusqu'à la case libre portant ce numéro :

```basic
FUNCTION FoodPlace
    FoodPlace = 0
    freeCells = GRIDW * GRIDH - snakeLen
    IF freeCells <= 0 THEN EXIT FUNCTION
    n = INT(RND * freeCells)
    FOR y = 0 TO GRIDH - 1
        FOR x = 0 TO GRIDW - 1
            IF occupied(y, x) = 0 THEN
                IF n = 0 THEN
                    foodX = x
                    foodY = y
                    FoodPlace = -1
                    EXIT FUNCTION
                END IF
                n = n - 1
            END IF
        NEXT
    NEXT
END FUNCTION
```

Cela prend toujours au plus un parcours des 544 cases, et renvoie 0 quand il n'y a plus aucune case libre : le serpent a rempli le plateau, ce qui est une victoire.

### Vitesse et score

```basic
FUNCTION StepFrames (eaten)
    frames = STEPSTART - eaten \ FOODSPERLEVEL
    IF frames < STEPMIN THEN frames = STEPMIN
    StepFrames = frames
END FUNCTION

FUNCTION LevelOf (eaten)
    LevelOf = eaten \ FOODSPERLEVEL + 1
END FUNCTION
```

La vitesse et le niveau découlent tous deux du nombre de pommes mangées : rien d'autre n'a donc besoin d'être tenu à jour avec eux. Une pomme vaut 10 points plus le niveau, si bien que les pommes suivantes valent davantage.

## Étape 3 : le jeu complet

[snake.bas](examples/snake/snake.bas) est le jeu fini, environ 780 lignes. Les étapes 1 et 2 s'y trouvent presque telles quelles ; le reste, ce sont les états, le joueur ordinateur, les meilleurs scores et la carte.

![Un long serpent qui revient sur lui-même, la tête à côté de la pomme, avec SCORE 89, LENGTH 24 et LEVEL 4](images/ch11-play.png)

### Les états

| État | Ce qui se passe | Mène à |
|---|---|---|
| `STTITLE` | le menu (PLAY, DEMO), le tableau et ce que contient la carte | `STPLAY` sur START ou A |
| `STPLAY` | la partie, jouée par un humain ou par l'ordinateur | `STPAUSED` sur START, `STDYING` en cas de collision |
| `STPAUSED` | le plateau sous un voile sombre | `STPLAY` sur START |
| `STDYING` | le serpent mort clignote en rouge pendant 75 trames | `STENTRY`, `STOVER`, ou `STTITLE` après une démo |
| `STENTRY` | trois initiales pour un nouveau meilleur score | `STOVER` |
| `STOVER` | ce qui s'est passé, le score et le tableau | `STTITLE` sur START ou A |

`ChangeState` prépare chaque état, et sait que revenir d'une pause n'est pas une nouvelle partie :

```basic
SUB ChangeState (nextState)
    SELECT CASE nextState
    CASE STPLAY
        IF state <> STPAUSED THEN GameReset     ' revenir d'une pause n'est pas une nouvelle partie
    CASE STDYING
        clock = DYINGFRAMES
        Effect FXDIE
    CASE STENTRY
        FOR i = 0 TO NAMELEN - 1
            entryName(i) = ASC("A")
        NEXT
        cursor = 0
        clock = 0
        Effect FXHISCORE
    END SELECT
    state = nextState
END SUB
```

L'état de jeu reprend les étapes 1 et 2, la direction étant désormais placée derrière une vérification de qui joue :

```basic
SUB UpdatePlay
    IF PADPRESSED(BSTART) THEN
        ChangeState STPAUSED
        EXIT SUB
    END IF

    IF NOT bot THEN ReadSteering

    clock = clock - 1
    IF clock > 0 THEN EXIT SUB                  ' pas une trame de pas
    clock = StepFrames(foods)

    IF bot THEN ok = SnakeTurn(BotChoose)

    result = SnakeStep
    IF result <> STEPMOVED THEN
        IF result = STEPWALL THEN ending = ENDWALL ELSE ending = ENDSELF
        ChangeState STDYING
    ELSEIF cellX(head) = foodX AND cellY(head) = foodY THEN
        EatFood
    END IF
END SUB
```

### Le joueur ordinateur

L'ordinateur de la démo regarde un pas en avant : entre aller tout droit, tourner à droite et tourner à gauche, il choisit le mouvement qui ne le tue pas et qui le rapproche le plus de la pomme, en comptant les cases en largeur et en hauteur.

```basic
FUNCTION BotChoose
    best = heading
    bestDistance = 30000
    FOR i = 0 TO 2
        d = (heading + botTurn(i)) MOD 4
        CellAhead cellX(head), cellY(head), d, x, y
        IF CanEnter(x, y) THEN
            distance = ABS(x - foodX) + ABS(y - foodY)
            IF distance < bestDistance THEN     ' `<`, pour qu'en cas d'égalité, tout droit (essayé en premier) l'emporte
                bestDistance = distance
                best = d
            END IF
        END IF
    NEXT
    BotChoose = best
END FUNCTION
```

`botTurn` contient 0, 1 et 3 : tout droit, un virage à droite et, puisque trois virages à droite font un virage à gauche, un virage à gauche. `CellAhead` renvoie deux valeurs par ses deux derniers paramètres, qui sont passés par référence ([chapitre 5](05-basic-on-vircon32.fr.md#arguments-par-référence)). Comme il ne regarde qu'un pas en avant, l'ordinateur finit tôt ou tard par s'engager dans une impasse, ce que veut justement une démo : des parties qui se terminent.

Le virage de l'ordinateur passe par le même `SnakeTurn` que celui d'un humain : il ne peut donc jamais faire quelque chose qu'un joueur ne pourrait pas faire.

### La mort

Une collision fige le serpent pendant 75 trames. `DrawSnake` prend deux indicateurs : `dead` dessine la tête avec des yeux en croix, et `red` dessine tout le serpent en rouge, ce que l'état de mort active et désactive toutes les 8 trames :

```basic
        dying = state = STDYING
        DrawSnake dying OR state = STOVER, dying AND (clock \ 8) MOD 2 = 0
```

`dying = state = STDYING` est l'affectation d'une comparaison : le premier `=` affecte, le second compare, et `dying` vaut -1 ou 0.

### Le tableau des meilleurs scores

Le tableau se compose de deux tableaux (*arrays*) : cinq scores et cinq noms, le meilleur en premier. La place d'un nouveau score est la première entrée qu'il bat (une égalité ne déloge pas un score plus ancien), et l'y insérer décale d'un cran vers le bas les entrées situées en dessous, en supprimant la dernière :

```basic
FUNCTION ScoresRank (s)
    FOR i = 0 TO SCORECOUNT - 1
        IF s > hiScore(i) THEN
            ScoresRank = i
            EXIT FUNCTION
        END IF
    NEXT
    ScoresRank = SCORECOUNT
END FUNCTION

SUB ScoresInsert (r, s)
    FOR i = SCORECOUNT - 1 TO r + 1 STEP -1
        hiScore(i) = hiScore(i - 1)
        hiName$(i) = hiName$(i - 1)
    NEXT
    hiScore(r) = s
    hiName$(r) = ""
    FOR j = 0 TO NAMELEN - 1
        hiName$(r) = hiName$(r) + CHR$(entryName(j))
    NEXT
END SUB
```

Un tableau qui n'a jamais été sauvegardé est rempli à partir de `DATA` avec cinq joueurs inventés, pour qu'un nouveau joueur ait quelque chose à battre. `RESTORE` suivi d'une étiquette permet à `ScoresDefault` de lire ces noms autant de fois qu'elle est appelée, quoi qu'on ait lu auparavant ([chapitre 13](13-data-includes-and-saves.fr.md#data-et-read)) :

```basic
DefaultNames:                       ' les initiales du tableau sur une nouvelle carte (lues par ScoresDefault)
DATA "ACE", "BOB", "CAT", "DOT", "EEL"

SUB ScoresDefault
    RESTORE DefaultNames
    FOR i = 0 TO SCORECOUNT - 1
        hiScore(i) = (SCORECOUNT - i) * 20      ' 100, 80, 60, 40, 20
        READ hiName$(i)
    NEXT
END SUB
```

### La saisie du nom

![NEW HIGH SCORE en doré, SCORE 279 PLACE 1, et trois grandes lettres AAA avec une barre dorée sous la troisième](images/ch11-entry.png)

Les initiales sont conservées sous forme de trois codes de caractères, faciles à faire défiler : UP ajoute un, DOWN retire un, et les deux bouclent entre A et Z. Une lettre continue de changer tant que UP ou DOWN est maintenu, après une courte attente, comme la répétition d'un clavier. `PADHELD` en fait une fonction d'une ligne ([chapitre 8](08-input.fr.md#répéter-tant-que-cest-maintenu)) :

```basic
' -1 quand un bouton vient d'être enfoncé, puis de nouveau toutes les `interval` trames une fois
' qu'il est maintenu depuis `delay` : la façon dont un menu défile quand une direction est maintenue
FUNCTION PadRepeat (b, delay, interval)
    held = PADHELD(b)
    PadRepeat = held = 1 OR (held >= delay AND (held - delay) MOD interval = 0)
END FUNCTION

SUB UpdateEntry
    clock = clock + 1                           ' pour le clignotement du curseur
    IF PadRepeat(BUP, 20, 6) THEN
        entryName(cursor) = entryName(cursor) + 1
        IF entryName(cursor) > ASC("Z") THEN entryName(cursor) = ASC("A")
        Effect FXTURN
    END IF
    ...
    IF PADPRESSED(BRIGHT) AND cursor < NAMELEN - 1 THEN cursor = cursor + 1
    IF (PADPRESSED(BLEFT) OR PADPRESSED(BB)) AND cursor > 0 THEN cursor = cursor - 1

    IF PADPRESSED(BA) THEN
        IF cursor < NAMELEN - 1 THEN cursor = cursor + 1 ELSE FinishEntry
    ELSEIF PADPRESSED(BSTART) THEN
        FinishEntry
    END IF
END SUB
```

A passe à la lettre suivante et, sur la dernière, termine la saisie ; START la termine aussitôt. Terminer insère le score dans le tableau et le sauvegarde.

### La carte mémoire

Le jeu nomme sa zone de sauvegarde une seule fois, en haut du programme :

```basic
'$SAVEID: 'V32BASIC SNAKE'
CONST SAVEFILE$ = "SCORES1"         ' le fichier du tableau sur la carte : nouvelle structure, nouveau nom
```

L'identifiant de sauvegarde marque la carte comme appartenant à ce jeu ; le nom de fichier est le nom du tableau sur la carte. Si une version ultérieure stocke le tableau autrement, elle utilise un nouveau nom de fichier et ne lit jamais de travers un ancien fichier. Le [chapitre 13](13-data-includes-and-saves.fr.md#sauvegardes-sur-la-carte-mémoire) explique les deux.

Au démarrage, le jeu lit la carte et détermine de quoi il s'agit :

```basic
SUB CardLoad
    DIM s(SCORECOUNT - 1), n$(SCORECOUNT - 1)

    ScoresDefault
    SELECT CASE CARDSTATE
    CASE 0
        cardStatus = CSNONE
    CASE 2
        cardStatus = CSBLANK
    CASE 3
        cardStatus = CSFOREIGN
    CASE ELSE                                   ' la carte appartient à ce jeu
        IF NOT FILEEXISTS(SAVEFILE$) THEN
            cardStatus = CSBLANK                ' mais elle ne contient pas encore de tableau
            EXIT SUB
        END IF
        LOADDATA SAVEFILE$, s(), n$(), sum
        cardStatus = CSDAMAGED
        IF sum <> Checksum(s(), n$()) THEN EXIT SUB
        FOR i = 0 TO SCORECOUNT - 1
            IF LEN(n$(i)) <> NAMELEN THEN EXIT SUB
        NEXT
        FOR i = 0 TO SCORECOUNT - 1
            hiScore(i) = s(i)
            hiName$(i) = n$(i)
        NEXT
        cardStatus = CSOK
    END SELECT
END SUB
```

Cinq cas, chacun annoncé à sa manière sur l'écran titre :

| `CARDSTATE` | Signification | `cardStatus` | L'écran titre affiche |
|---|---|---|---|
| 0 | aucune carte dans l'emplacement | `CSNONE` | NO MEMORY CARD: SCORES WILL NOT BE SAVED |
| 2 | une carte qu'aucun jeu n'a utilisée | `CSBLANK` | NEW MEMORY CARD: SCORES WILL BE SAVED |
| 3 | la carte d'un autre jeu | `CSFOREIGN` | CARD IS ANOTHER GAME'S: NOT USED |
| 1 | la carte de ce jeu, le tableau se relit correctement | `CSOK` | SCORES LOADED FROM THE MEMORY CARD |
| 1 | la carte de ce jeu, mais le tableau ne passe pas la vérification | `CSDAMAGED` | CARD DATA DAMAGED: STARTING A NEW TABLE |

Deux règles méritent d'être reprises dans tout jeu qui sauvegarde :

- **Lire dans des tableaux temporaires, vérifier, puis copier.** `LOADDATA` remplit `s()` et `n$()`, locaux à `CardLoad`. Ce n'est que lorsque la somme de contrôle concorde et que chaque nom compte trois lettres que le tableau remplace les valeurs par défaut. Une carte endommagée ne laisse jamais un demi-tableau dans le jeu.
- **Ne jamais écrire sur une carte qui n'est pas la vôtre.** La carte d'un autre jeu n'est pas touchée, pas plus que l'emplacement s'il était vide au démarrage. `CardSave` interroge de nouveau `CARDSTATE` avant d'écrire, car une carte peut être changée pendant que le jeu tourne :

```basic
FUNCTION CardSave
    CardSave = 0
    IF cardStatus = CSNONE OR cardStatus = CSFOREIGN THEN EXIT FUNCTION
    SELECT CASE CARDSTATE
    CASE 0
        cardStatus = CSNONE
    CASE 3
        cardStatus = CSFOREIGN                  ' une autre carte a été insérée depuis le chargement
    CASE ELSE
        SAVEDATA SAVEFILE$, hiScore(), hiName$(), Checksum(hiScore(), hiName$())
        cardStatus = CSOK
        CardSave = -1
    END SELECT
END FUNCTION
```

`SAVEDATA` écrit les deux tableaux et un nombre dans un seul enregistrement, et `LOADDATA` les relit dans le même ordre. La somme de contrôle est un nombre calculé à partir de chaque score et de chaque lettre, sauvegardé avec eux ; une carte dont les données ont changé donne une somme de contrôle différente à la relecture :

```basic
FUNCTION Checksum (scores(), names$())
    sum = 23063
    FOR i = 0 TO SCORECOUNT - 1
        sum = (sum * 31 + scores(i)) MOD 65521
        FOR j = 1 TO LEN(names$(i))
            sum = (sum * 31 + ASC(MID$(names$(i), j, 1))) MOD 65521
        NEXT
    NEXT
    Checksum = sum
END FUNCTION
```

Le `MOD 65521` après chaque étape maintient `sum` sous 65521, si bien que `sum * 31` reste très en dessous de la limite des 32 bits et que rien ne déborde. Les tableaux lui sont passés en entier, avec `()` ([chapitre 5](05-basic-on-vircon32.fr.md#tableaux)).

### Le son

Quatre effets sur trois canaux : manger, tourner, et un canal partagé par la mort et un nouveau meilleur score, qui n'arrivent jamais en même temps. Manger et tourner reçoivent à chaque fois une hauteur légèrement aléatoire, pour qu'une série de pommes ne sonne pas comme une machine :

```basic
SUB Effect (fx)
    SELECT CASE fx
    CASE FXEAT
        PLAYSOUND SNDEAT, CHEAT, .7, 1 + .05 * RandomSigned!
    CASE FXTURN
        PLAYSOUND SNDTURN, CHTURN, .5, 1 + .08 * RandomSigned!
    CASE FXDIE
        PLAYSOUND SNDDIE, CHEVENT, .8
    CASE FXHISCORE
        PLAYSOUND SNDHISCORE, CHEVENT, .8
    END SELECT
END SUB
```

## Tester la carte sans humain

Les parties de la démo n'entrent pas dans le tableau, puisque personne ne les a jouées. Pour les tests, `CONST DEMOSAVES = 1` les y laisse entrer, et A termine une saisie de nom une lettre à la fois. Ainsi, une copie du jeu avec `DEMOSAVES = 1`, une carte vide et A pressé toutes les 50 trames joue démo sur démo, inscrit chaque bon score sous le nom AAA et sauvegarde le tableau :

```sh
$ sed 's/^CONST DEMOSAVES = 0 /CONST DEMOSAVES = 1 /' snake.bas > snaketest.bas
$ v32basic snaketest.bas -o obj/snaketest.vbin --rom-xml=obj/snaketest.xml && ./Make.sh
$ python3 .../v32basic/tests/mkcart.py --blank-card card.memc   # ou une carte créée par Vircon32
$ v32sim -r -q --fast --max-frames=20000 -M card.memc \
      --input="DOWN@20,$(python3 -c "print(','.join('A@%d' % f for f in range(40, 20000, 50)))")" \
      bin/snaketest.v32
```

DOWN sur l'écran titre choisit DEMO. A lance ensuite chaque démo, termine chaque saisie et quitte chaque écran de fin de partie. Après l'exécution, le vrai jeu, lancé avec la même carte, charge le tableau :

```sh
$ v32sim -r -q --fast --max-frames=12 -M card.memc --screenshot-at=10 bin/snake.v32
```

![L'écran titre avec cinq scores AAA de 871 à 104, et SCORES LOADED FROM THE MEMORY CARD](images/ch11-loaded.png)

Modifiez un octet d'un score dans `card.memc` et relancez : la somme de contrôle ne concorde plus, et le jeu le signale et repart du tableau inventé.

![L'écran titre avec le tableau inventé, de ACE à EEL, et CARD DATA DAMAGED: STARTING A NEW TABLE en orange](images/ch11-damaged.png)

Sans `-M`, l'emplacement est vide et l'écran titre affiche NO MEMORY CARD, comme sur la première image de ce chapitre.

## Ce que ça coûte

D'après les statistiques par trame de l'exécution de démo de 20 000 trames ci-dessus :

| | CPU par trame |
|---|---|
| moyenne | 6,9 % |
| 95 % des trames sous | 12,7 % |
| pire cas, après le démarrage | 34 % |
| le démarrage (trame 2) | 73 % |

Les pires trames sont celles qui parcourent tout le plateau : la première trame d'une partie, qui efface les 544 cases de la grille et place la première pomme, et les trames qui placent une pomme derrière un long serpent. Elles sont rares et tiennent largement dans le budget. Les écrans titre et de fin de partie sont les plus coûteux des trames ordinaires, car le texte est ce qu'il y a de plus cher à dessiner ([chapitre 6](06-game-loop-and-timing.fr.md#le-budget)) : une vingtaine de lignes de `DRAWTEXT`.

## Compilez et lancez

```sh
$ cd examples/snake
$ v32basic snake.bas -o obj/snake.vbin --rom-xml=obj/snake.xml && ./Make.sh
$ Vircon32 bin/snake.v32
```

Insérez une carte mémoire dans la console (ou laissez Vircon32 en créer une) pour conserver les meilleurs scores.

## Idées pour aller plus loin

- **Des murs qui bouclent.** Mettez `WRAPWALLS` à 1 : le plateau boucle sur lui-même, et `StepDir` sait déjà orienter la queue de l'autre côté du bord.
- **Une démo plus maligne.** Faites compter à `BotChoose` les cases libres qu'il pourrait encore atteindre après chaque mouvement (un remplissage par diffusion, *flood fill*, sur `occupied`), et faites-lui éviter les mouvements qui en laissent trop peu.
- **Des obstacles.** Ajoutez des rochers dans `occupied` au début de chaque niveau ; le serpent, la pomme et l'ordinateur les respectent tous sans autre modification.
- **Deux serpents.** Placez les variables du serpent dans un enregistrement et gardez-en deux, un par manette.
- **Un nom plus long.** `NAMELEN` est utilisé partout où le nom l'est ; changez aussi le nom du fichier, car les noms de l'ancien tableau ne passent plus la vérification de longueur.

---

← [10. Tutoriel : Pong](10-tutorial-pong.fr.md) · [Index](README.fr.md) · [12. Tutoriel : Scroller](12-tutorial-scroller.fr.md) →
