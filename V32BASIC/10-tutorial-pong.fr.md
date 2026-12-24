[English](10-tutorial-pong.md) | [Español](10-tutorial-pong.es.md) | **Français**

# 10. Tutoriel : Pong

Le premier jeu complet : un Pong pour un ou deux joueurs, avec un adversaire ordinateur que l'on peut battre, un écran titre, une pause, des sons, ainsi qu'un flash et une secousse quand un point est marqué. Il est construit en trois programmes, chacun étant une cartouche qui fonctionne : le terrain et deux raquettes, puis une balle et le score, puis le jeu complet.

Le jeu est le même que celui que construisent les séries [v32cc](../v32cc/10-tutorial-pong.fr.md) et [v32lua](../v32lua/10-tutorial-pong.fr.md), avec les mêmes nombres : ses sensations et ses réglages sont donc identiques. Les sources se trouvent dans [examples/pong/](examples/pong/README.fr.md).

![PONG en grandes lettres au-dessus du terrain, avec le menu 1 PLAYER, 2 PLAYERS, DEMO et une ligne d'aide](images/ch10-title.png)

## Sommaire

- [Comment lire ce chapitre](#comment-lire-ce-chapitre)
- [La conception](#la-conception)
  - [Les nombres qui définissent le jeu](#les-nombres-qui-définissent-le-jeu)
- [Les ressources](#les-ressources)
- [Étape 1 : le terrain et deux raquettes](#étape-1--le-terrain-et-deux-raquettes)
- [Étape 2 : une balle et le score](#étape-2--une-balle-et-le-score)
  - [Le service](#le-service)
  - [Les murs](#les-murs)
  - [Toucher une raquette](#toucher-une-raquette)
  - [Pourquoi la balle ne peut pas traverser une raquette](#pourquoi-la-balle-ne-peut-pas-traverser-une-raquette)
- [Étape 3 : le jeu complet](#étape-3--le-jeu-complet)
  - [Des enregistrements pour les raquettes et la balle](#des-enregistrements-pour-les-raquettes-et-la-balle)
  - [Les états](#les-états)
  - [Qui joue une raquette](#qui-joue-une-raquette)
  - [Le joueur ordinateur](#le-joueur-ordinateur)
  - [Marquer et gagner](#marquer-et-gagner)
  - [Le son](#le-son)
  - [Les sensations d'un point : un flash et une secousse](#les-sensations-dun-point--un-flash-et-une-secousse)
  - [Dessiner à partir de l'état](#dessiner-à-partir-de-létat)
- [Est-ce qu'il joue vraiment ?](#est-ce-quil-joue-vraiment-)
- [Ce qu'il coûte](#ce-quil-coûte)
- [Compilez et lancez](#compilez-et-lancez)
- [Idées pour aller plus loin](#idées-pour-aller-plus-loin)

## Comment lire ce chapitre

Chaque étape est un programme complet dans [examples/pong/](examples/pong/README.fr.md) : `pong1.bas`, `pong2.bas` et `pong.bas`. Le chapitre montre les nouveautés de chaque étape et les explique ; ouvrez le fichier à côté pour voir l'ensemble. Compilez n'importe lequel d'entre eux avec :

```sh
$ V32BASIC pong1.bas -o obj/pong1.vbin --rom-xml=obj/pong1.xml && ./Make.sh
```

Les deux premières étapes se jouent à deux (manettes 1 et 2), puisqu'il n'y a pas encore d'ordinateur.

## La conception

Un terrain de 640 x 360 avec un mur en haut et en bas. Une raquette de chaque côté, qui se déplace de haut en bas. Une balle qui rebondit sur les murs et les raquettes, plus rapide après chaque coup de raquette et d'autant plus inclinée qu'elle touche loin du milieu de la raquette. Une balle qui sort du terrain par un côté donne un point au camp adverse ; le premier à 7 gagne.

Les positions et les vitesses sont des SINGLE : une balle qui se déplace de 5 pixels par trame à 20 degrés avance de 4,7 en largeur et de 1,7 en hauteur, et les fractions s'additionnent. Tout le reste (scores, états, compteurs) est INTEGER.

### Les nombres qui définissent le jeu

```basic
CONST PADDLESPEED = 6               ' pixels par trame pour un humain
CONST SERVESPEED = 5                ' la vitesse de la balle au début d'un échange
CONST BALLACCEL = .5                ' ajouté à chaque coup de raquette
CONST BALLMAX = 12                  ' et le maximum qu'elle peut atteindre
CONST MAXANGLE = 1.0472             ' 60 degrés, en radians
CONST CPUSPEED = 4.4                ' la vitesse maximale de l'ordinateur : plus lent qu'un humain
CONST CPUREACTION = 14              ' trames avant qu'il réagisse à une balle qui arrive sur lui
CONST WINSCORE = 7
```

Ces huit lignes font les sensations du jeu. Ce sont les mêmes nombres que dans les versions C et Lua.

## Les ressources

`make_assets.py` écrit `assets/pong.png`, une planche de 320 x 128 dessinée entièrement en blanc, ainsi que quatre sons courts :

| Image | Emplacement dans la planche | Point d'ancrage |
|---|---|---|
| raquette, 12 x 72 | (0, 0)-(11, 71) | son centre, (6, 36) |
| balle, 16 x 16 | (16, 0)-(31, 15) | son centre, (8, 8) |
| un tiret du filet, 4 x 16 | (40, 0)-(43, 15) | coin supérieur gauche |
| chiffres 0 à 9, 32 x 48 chacun | une rangée à y = 80 | coin supérieur gauche |

Les raquettes et la balle sont placées par leur centre, parce que le jeu les considère comme des centres ; le filet et les chiffres sont placés sur une grille, par leurs coins. Tout est blanc pour que la teinte le colore : le côté gauche est bleu et le côté droit orange, à partir d'une seule raquette et d'un seul jeu de chiffres ([chapitre 7](07-graphics.fr.md#des-images-blanches-colorées-par-la-teinte)).

## Étape 1 : le terrain et deux raquettes

[pong1.bas](examples/pong/pong1.bas) dessine le terrain et déplace les deux raquettes :

```basic
CONST SHEET = TEXTURE("assets/pong.png")
CONST SPPADDLE = 0, SPNET = 2
SPRITEDEF SPPADDLE, SHEET, (0, 0)-(11, 71), (6, 36)     ' placée par son centre
SPRITEDEF SPNET, SHEET, (40, 0)-(43, 15)                ' placé par son coin supérieur gauche

DIM SHARED leftY AS SINGLE, rightY AS SINGLE
leftY = MIDY: rightY = MIDY

COLOR , RGB(12, 16, 32)
DO
    ' mise à jour : lire les manettes et déplacer les raquettes
    leftY = MovePaddle!(leftY, 0)
    rightY = MovePaddle!(rightY, 1)

    ' dessin : effacer, puis le terrain, puis les raquettes
    CLS
    LINE (0, 0)-(639, WALLH - 1), RGB(70, 90, 150), BF
    LINE (0, FIELDBOTTOM)-(639, 359), RGB(70, 90, 150), BF
    FOR y = FIELDTOP + 4 TO FIELDBOTTOM - 9 STEP 28
        SPRITE SPNET, (MIDX - 2, y), , , , RGB(60, 72, 110)
    NEXT
    SPRITE SPPADDLE, (PADDLEMARGIN + PADDLEW \ 2, leftY), , , , RGB(120, 210, 255)
    SPRITE SPPADDLE, (640 - PADDLEMARGIN - PADDLEW \ 2, rightY), , , , RGB(255, 170, 90)
    VSYNC
LOOP
```

La boucle est celle du [chapitre 6](06-game-loop-and-timing.fr.md#la-boucle-de-trames) : mise à jour, dessin, `VSYNC`. Les murs sont des cadres pleins, le filet est une colonne de tirets, et les deux raquettes sont le même sprite en deux couleurs.

Une seule fonction déplace l'une ou l'autre raquette, à partir de sa hauteur et de sa manette :

```basic
' la nouvelle hauteur d'une raquette en y, déplacée par la croix de la manette g, maintenue entre les murs
FUNCTION MovePaddle! (y!, g)
    ny! = y! + (PAD(BUP, g) - PAD(BDOWN, g)) * PADDLESPEED     ' PAD vaut -1 tant que le bouton est maintenu
    IF ny! < FIELDTOP + PADDLEH \ 2 THEN ny! = FIELDTOP + PADDLEH \ 2
    IF ny! > FIELDBOTTOM - PADDLEH \ 2 THEN ny! = FIELDBOTTOM - PADDLEH \ 2
    MovePaddle! = ny!
END FUNCTION
```

`PAD(BUP, g) - PAD(BDOWN, g)` vaut -1 quand UP est maintenu (la raquette monte à l'écran, vers les y plus petits) et +1 avec DOWN ([chapitre 8](08-input.fr.md#se-déplacer-avec-la-croix-directionnelle)). Les deux limites maintiennent le centre de la raquette à une demi-raquette des murs.

![Le terrain : les murs, le filet en pointillés, une raquette bleue en haut à gauche et une orange en bas à droite](images/ch10-step1.png)

## Étape 2 : une balle et le score

[pong2.bas](examples/pong/pong2.bas) ajoute la balle, un enregistrement pour elle, et le score dessiné avec les sprites de chiffres :

```basic
TYPE BallT
    x AS SINGLE
    y AS SINGLE
    vx AS SINGLE
    vy AS SINGLE
    speed AS SINGLE
END TYPE

DIM SHARED paddleX(1) AS SINGLE, paddleY(1) AS SINGLE
DIM SHARED ball AS BallT
DIM SHARED score(1) AS INTEGER
DIM SHARED clock AS INTEGER             ' trames avant que la balle en attente soit servie
```

Les raquettes sont devenues des tableaux indexés par côté, 0 à gauche et 1 à droite, si bien qu'une seule procédure déplace l'une ou l'autre et qu'une boucle traite les deux. La balle est un enregistrement : sa position, sa vitesse en pixels par trame (le vecteur), et sa vitesse scalaire, qui est la longueur de ce vecteur et qui est conservée à part parce que les coups la modifient.

### Le service

Une balle attend un instant au milieu, puis part vers un côté selon un léger angle aléatoire :

```basic
' place la balle au milieu pour qu'elle attende ; dir est le sens où elle partira : +1 à droite, -1 à gauche
SUB ServeFrom (dir)
    ball.x = MIDX: ball.y = MIDY
    ball.vx = dir: ball.vy = 0          ' seul le signe de vx compte jusqu'à Launch
    clock = SERVEFRAMES
END SUB

' met en mouvement la balle en attente, selon un léger angle aléatoire
SUB Launch
    angle! = (RND * 2 - 1) * .35
    ball.speed = SERVESPEED
    ball.vx = SGN(ball.vx) * ball.speed * COS(angle!)
    ball.vy = ball.speed * SIN(angle!)
END SUB
```

Un angle et une vitesse donnent un vecteur vitesse avec `COS` et `SIN` : la composante horizontale est `speed * COS(angle)`, la composante verticale `speed * SIN(angle)`. 0,35 radian représente environ 20 degrés de part et d'autre.

La boucle principale décompte l'attente et, une fois la balle en mouvement, la déplace, teste les deux raquettes et vérifie les côtés :

```basic
    IF clock > 0 THEN
        clock = clock - 1
        IF clock = 0 THEN Launch
    ELSE
        MoveBall
        FOR i = 0 TO 1
            HitPaddle i
        NEXT
        IF ball.x < -BALLR THEN score(1) = score(1) + 1: ServeFrom 1
        IF ball.x > 640 + BALLR THEN score(0) = score(0) + 1: ServeFrom -1
        IF score(0) > 9 OR score(1) > 9 THEN score(0) = 0: score(1) = 0
    END IF
```

Les deux instructions qui suivent `THEN` font partie du `IF` ([chapitre 5](05-basic-on-vircon32.fr.md#structures-de-contrôle)) : le point et le service ont lieu ensemble. Les scores sont dessinés avec les sprites de chiffres, un glyphe chacun, c'est pourquoi l'étape 2 repart à zéro à 10 :

```basic
    SPRITE SPDIGIT + score(0), (MIDX - 106, FIELDTOP + 14), , , , RGB(120, 210, 255)
    SPRITE SPDIGIT + score(1), (MIDX + 74, FIELDTOP + 14), , , , RGB(255, 170, 90)
```

### Les murs

```basic
' déplace la balle d'une trame et la fait rebondir sur les murs du haut et du bas
SUB MoveBall
    ball.x = ball.x + ball.vx
    ball.y = ball.y + ball.vy
    IF ball.y - BALLR < FIELDTOP THEN
        ball.y = FIELDTOP + BALLR
        ball.vy = -ball.vy
    ELSEIF ball.y + BALLR > FIELDBOTTOM THEN
        ball.y = FIELDBOTTOM - BALLR
        ball.vy = -ball.vy
    END IF
END SUB
```

Un rebond inverse la vitesse verticale. La balle est aussi replacée à l'intérieur du terrain : sans cela, une balle entrée de 3 pixels dans le mur y serait encore à la trame suivante, ferait de nouveau demi-tour, et resterait collée.

### Toucher une raquette

```basic
' fait rebondir la balle sur la raquette i si elles se touchent : plus inclinée loin du milieu, et plus rapide
SUB HitPaddle (i)
    IF i = 0 THEN dir = 1 ELSE dir = -1
    halfW! = (PADDLEW + BALLSIZE) / 2
    halfH! = (PADDLEH + BALLSIZE) / 2
    IF ball.vx * dir >= 0 THEN EXIT SUB                     ' elle s'en éloigne
    IF (ball.x - paddleX(i)) * dir < 0 THEN EXIT SUB        ' elle est déjà derrière
    IF ABS(ball.x - paddleX(i)) > halfW! OR ABS(ball.y - paddleY(i)) > halfH! THEN EXIT SUB

    angle! = (ball.y - paddleY(i)) / halfH! * MAXANGLE
    ball.speed = ball.speed + BALLACCEL
    IF ball.speed > BALLMAX THEN ball.speed = BALLMAX
    ball.vx = dir * ball.speed * COS(angle!)
    ball.vy = ball.speed * SIN(angle!)
    ball.x = paddleX(i) + dir * halfW!
END SUB
```

Lisez-la comme trois filtres et un rebond :

1. **Seulement une balle qui arrive sur la raquette.** `dir` est le sens dans lequel la balle doit repartir : vers la droite pour la raquette de gauche. Une balle qui va déjà dans ce sens vient d'être frappée ; on la laisse tranquille.
2. **Seulement une balle encore devant elle.** Une balle dont le centre est derrière celui de la raquette a été manquée, et elle est en train de sortir.
3. **Seulement si elles se chevauchent.** Deux rectangles placés par leurs centres se chevauchent quand leurs centres sont plus proches, horizontalement, que la somme de leurs demi-largeurs, et plus proches, verticalement, que la somme de leurs demi-hauteurs. Une comparaison avec `ABS` dans chaque sens.

Le rebond ne se contente pas d'inverser la balle. L'endroit où elle touche décide du nouvel angle : -1 au bord supérieur de la raquette, 0 en son milieu, +1 à son bord inférieur, multiplié par 60 degrés. Cela donne du contrôle au joueur : frappez la balle avec le bord de la raquette pour la renvoyer en biais prononcé. Chaque coup ajoute aussi un demi-pixel par trame de vitesse, jusqu'à 12, si bien que les échanges deviennent plus difficiles. Enfin, la balle est replacée contre la face de la raquette, pour qu'elle ne puisse pas se trouver à l'intérieur de la raquette à la trame suivante.

![Le terrain avec les scores 0 et 0 en bleu et en orange, et la balle blanche en mouvement](images/ch10-step2.png)

### Pourquoi la balle ne peut pas traverser une raquette

Un test qui s'exécute une fois par trame voit la balle en des points distants de 12 pixels à pleine vitesse. La balle pourrait-elle se trouver devant la raquette à une trame et derrière elle à la suivante, sans jamais la chevaucher ? La zone de chevauchement horizontale fait la largeur de la raquette plus celle de la balle, 28 pixels, soit plus du double de la vitesse maximale de la balle : au moins une trame trouve donc toujours la balle à l'intérieur. Portez `BALLMAX` au-delà de 28, et les balles commencent à passer au travers.

## Étape 3 : le jeu complet

[pong.bas](examples/pong/pong.bas), environ 500 lignes, est le jeu fini. Il conserve les étapes 1 et 2 et ajoute : un joueur ordinateur, un écran titre avec un menu, une machine à états, une pause, des sons, une victoire à 7, ainsi qu'un flash et une secousse quand un point est marqué.

![Une partie en cours : les scores 0 et 0, les deux raquettes et la balle près du coin inférieur gauche](images/ch10-play.png)

### Des enregistrements pour les raquettes et la balle

Une raquette a désormais besoin de plus qu'une hauteur : la manette qui la joue ou, pour l'ordinateur, ce qu'il vise. Elle devient donc elle aussi un enregistrement, qui contient la mémoire de l'ordinateur :

```basic
TYPE PaddleT
    x AS SINGLE
    y AS SINGLE
    gamepad AS INTEGER      ' manette 0 ou 1, ou NOPAD
    delay AS INTEGER        ' ordinateur : trames restantes avant de réagir à la balle qui arrive
    think AS INTEGER        ' ordinateur : trames avant de viser de nouveau
    target AS SINGLE        ' ordinateur : le y vers lequel il se dirige
    blunder AS SINGLE       ' ordinateur : de combien il a décidé de se tromper, pour ce renvoi
    incoming AS INTEGER     ' ordinateur : la balle arrivait-elle sur lui à la trame précédente ?
END TYPE

DIM SHARED paddle(1) AS PaddleT     ' 0 est la raquette de gauche, 1 celle de droite
```

Tout l'état du jeu est une liste de lignes `DIM SHARED` près du début du programme : les raquettes, la balle, les scores, l'état, le choix du menu, les minuteries. Lisez cette liste et vous saurez ce dont le jeu se souvient.

### Les états

| État | Ce qui se passe | Mène à |
|---|---|---|
| `STTITLE` | le menu au-dessus du terrain vide | `STSERVE` sur START |
| `STSERVE` | la balle clignote au milieu pendant 75 trames | `STPLAY`, ou `STPAUSED` |
| `STPLAY` | l'échange | `STPOINT` quand la balle sort, ou `STPAUSED` |
| `STPOINT` | un flash, une secousse et 90 trames de repos | `STSERVE`, ou `STOVER` après une victoire |
| `STPAUSED` | plus rien ne bouge | l'état d'où il vient |
| `STOVER` | le vainqueur et l'échange le plus long | `STTITLE` sur START |

Comme au [chapitre 6](06-game-loop-and-timing.fr.md#états), chaque changement passe par `ChangeState`, qui prépare chaque état en un seul endroit :

```basic
SUB ChangeState (nextState)
    SELECT CASE nextState
    CASE STTITLE
        PaddleInit 0, NOPAD
        PaddleInit 1, NOPAD
        score(0) = 0: score(1) = 0
        BallReset
    CASE STSERVE
        BallReset
        clock = SERVEFRAMES
    CASE STPLAY
        BallServe serveDir
    CASE STPOINT
        clock = POINTFRAMES
        flash = 10
        shake = 16
        Effect SNDPOINT, CHSCORE, .8, 0
    CASE STOVER
        Effect SNDOVER, CHSCORE, .8, 0
    END SELECT
    state = nextState
END SUB
```

et la mise à jour de la trame est un `SELECT CASE` sur l'état :

```basic
SUB GameUpdate
    SELECT CASE state
    CASE STTITLE: UpdateTitle
    CASE STSERVE: UpdateServe
    CASE STPLAY: UpdatePlay
    CASE STPOINT: UpdatePoint
    CASE STPAUSED
        ' retour direct, sans passer par ChangeState : cela préparerait l'état de nouveau (un nouveau service)
        IF StartPressed THEN state = pausedFrom
    CASE STOVER
        IF PADPRESSED(BSTART) THEN ChangeState STTITLE
    END SELECT
END SUB
```

La pause se souvient d'où elle vient (`pausedFrom`). Le retour affecte directement `state` au lieu d'appeler `ChangeState`, parce que `ChangeState STPLAY` sert une nouvelle balle : un échange mis en pause à son onzième coup reviendrait sous la forme d'un nouveau service lent. La balle reprend exactement là où elle s'était arrêtée, et un service mis en pause conserve son compte à rebours. Le menu de l'écran titre lit ses libellés et ses nombres de joueurs dans des `DATA` :

```basic
DIM SHARED menuLabel$(2), menuPlayers(2) AS INTEGER
FOR n = 0 TO 2
    READ menuLabel$(n), menuPlayers(n)
NEXT
DATA "1 PLAYER", 1, "2 PLAYERS", 2, "DEMO", 0
```

### Qui joue une raquette

Le champ `gamepad` d'une raquette vaut 0 ou 1 pour un humain, ou `NOPAD` pour l'ordinateur ; il est réglé au début d'une partie selon le choix fait dans le menu :

```basic
SUB NewMatch
    players = menuPlayers(menu)
    IF players >= 1 THEN PaddleInit 0, 0 ELSE PaddleInit 0, NOPAD
    IF players = 2 THEN PaddleInit 1, 1 ELSE PaddleInit 1, NOPAD
    ...
END SUB
```

et une seule procédure déplace une raquette, quel que soit celui qui la joue :

```basic
SUB PaddleUpdate (i)
    g = paddle(i).gamepad
    IF g = NOPAD THEN
        dy! = CpuSteer!(i)
    ELSE
        dy! = (PAD(BUP, g) - PAD(BDOWN, g)) * PADDLESPEED    ' PAD vaut -1 tant que le bouton est maintenu
    END IF
    paddle(i).y = Clamp!(paddle(i).y + dy!, FIELDTOP + PADDLEH \ 2, FIELDBOTTOM - PADDLEH \ 2)
END SUB
```

Le reste du jeu ne demande jamais qui joue. La démo est le même jeu avec deux `NOPAD`.

### Le joueur ordinateur

Un ordinateur qui amènerait sa raquette à la hauteur de la balle à chaque trame ne manquerait jamais. Celui-ci est conçu pour jouer comme une personne, mal, mais de la bonne façon :

- il **réagit en retard** : `CPUREACTION`, 14 trames, après que la balle s'est tournée vers lui ;
- il **vise avec une erreur** pouvant atteindre 22 pixels, et ne réajuste sa visée que toutes les 8 trames ;
- un renvoi sur sept, il **commet une bévue**, en visant presque une raquette à côté ;
- il est **plus lent** qu'un humain : 4,4 pixels par trame contre 6, si bien qu'une balle rapide et très inclinée peut le battre.

```basic
FUNCTION CpuSteer! (i)
    IF ball.vx * Direction(i) >= 0 THEN
        ' la balle s'éloigne : attendre au milieu, et tarder à remarquer la balle suivante
        paddle(i).target = MIDY
        paddle(i).delay = CPUREACTION
        paddle(i).incoming = 0
    ELSE
        IF NOT paddle(i).incoming THEN
            ' la balle vient de se tourner vers nous : décider, pour ce renvoi, s'il y aura une bévue
            paddle(i).blunder = 0
            IF RandomRange(0, CPUBLUNDER - 1) = 0 THEN
                paddle(i).blunder = (RandomRange(0, 1) * 2 - 1) * PADDLEH * .8
            END IF
            paddle(i).think = 0
        END IF
        paddle(i).incoming = -1

        IF paddle(i).delay > 0 THEN
            paddle(i).delay = paddle(i).delay - 1
        ELSE
            paddle(i).think = paddle(i).think - 1
            IF paddle(i).think <= 0 THEN
                ' viser de nouveau la hauteur de la balle, avec une erreur
                paddle(i).target = ball.y + paddle(i).blunder + RandomRange(-CPUAIMERROR, CPUAIMERROR)
                paddle(i).think = CPUTHINK
            END IF
        END IF
    END IF

    distance! = paddle(i).target - paddle(i).y
    IF ABS(distance!) < CPUDEADZONE THEN
        CpuSteer! = 0
    ELSE
        CpuSteer! = Clamp!(distance!, -CPUSPEED, CPUSPEED)
    END IF
END FUNCTION
```

L'indicateur `incoming` détecte le moment où la balle se tourne vers la raquette, qui est le moment où la bévue est décidée, une fois par renvoi. L'indicateur est stocké sous la forme -1, si bien que `NOT paddle(i).incoming` fonctionne ([chapitre 5](05-basic-on-vircon32.fr.md#vrai-faux-et-les-opérateurs-logiques)). La zone morte empêche la raquette de trembler autour de sa cible. Chacune des six constantes augmente ou diminue la difficulté.

### Marquer et gagner

```basic
' un point pour le côté `side` : l'autre côté reçoit le service suivant
SUB ScorePoint (side)
    score(side) = score(side) + 1
    serveDir = Direction(side)              ' vers celui qui a perdu le point
    IF score(side) >= WINSCORE THEN winner = side
    ChangeState STPOINT
END SUB
```

L'état de point dure ses 90 trames dans tous les cas, puis mène au service ou, s'il y a un vainqueur, à l'écran de fin de partie. L'écran de fin de partie affiche aussi l'échange le plus long de la partie, compté par `HitPaddle`.

### Le son

Quatre sons, trois canaux : chaque type de son a son propre canal, si bien qu'un nouveau coup coupe le précédent au lieu de s'empiler, et les sons du point et de la fin de partie en partagent un ([chapitre 9](09-sound.fr.md#un-canal-à-soi)) :

```basic
CONST SNDHIT = SOUNDFILE("assets/hit.wav")   ' la balle touche une raquette
CONST SNDWALL = SOUNDFILE("assets/wall.wav") ' la balle touche un mur
CONST SNDPOINT = SOUNDFILE("assets/point.wav") ' un point est marqué
CONST SNDOVER = SOUNDFILE("assets/over.wav") ' la partie est terminée
CONST CHHIT = 0, CHWALL = 1, CHSCORE = 2

' joue un son sur son propre canal, en le relançant là, un peu plus aigu ou plus grave à chaque fois
SUB Effect (snd, channel, volume!, spread!)
    PLAYSOUND snd, channel, volume!, 1 + spread! * RandomSigned!
END SUB
```

La mise à jour de la balle indique ce qui s'est passé (un mur, une sortie par un côté, ou rien) au lieu de jouer elle-même le son, si bien que le code de la balle ignore tout du son :

```basic
    ev = BallUpdate
    IF ev = EVWALL THEN Effect SNDWALL, CHWALL, .6, .04
```

### Les sensations d'un point : un flash et une secousse

Un point doit se ressentir. Pendant dix trames, l'écran clignote en blanc, en s'estompant, et pendant seize trames tout est dessiné décalé de quelques pixels, d'une valeur qui s'amenuise. Ce sont deux compteurs réglés par `ChangeState STPOINT` et décomptés par l'état de point, et tous deux ne concernent que le dessin :

```basic
    viewX = 0: viewY = 0
    IF shake > 0 THEN
        viewX = RandomRange(-shake, shake) \ 3
        viewY = RandomRange(-shake, shake) \ 3
    END IF
    ...
    IF flash > 0 THEN FillRect 0, 0, 640, 360, RGBA(255, 255, 255, flash * 8)
```

Pour que la secousse déplace tout, tout est dessiné via deux petites procédures qui ajoutent le décalage :

```basic
' un sprite auquel s'ajoute le décalage de la vue (la secousse)
SUB PutSprite (n, x!, y!, tint&)
    SPRITE n, (x! + viewX, y! + viewY), , , , tint&
END SUB

' un rectangle plein de w x h, auquel s'ajoute le décalage de la vue ; la couleur peut être translucide
SUB FillRect (x, y, w, h, c&)
    LINE (x + viewX, y + viewY)-(x + viewX + w - 1, y + viewY + h - 1), c&, BF
END SUB
```

### Dessiner à partir de l'état

`GameDraw` dessine ce que dit l'état et ne modifie rien dans le jeu. Le terrain et les raquettes sont dessinés dans tous les états ; le titre ajoute le menu, le jeu ajoute la balle (qui clignote en attendant d'être servie), et la pause comme la fin de partie dessinent un cadre noir translucide par-dessus tout, avec leurs mots au-dessus :

```basic
    IF state = STPAUSED THEN
        FillRect 0, 0, 640, 360, RGBA(0, 0, 0, 140)
        TextCentered 150, "PAUSED", 4, colText
        TextCentered 220, "START to resume", 1, colText
    ELSEIF state = STOVER THEN
        ...
```

`TextCentered` est la fonction utilitaire du [chapitre 7](07-graphics.fr.md#texte) : `DRAWTEXT` positionné d'après la largeur du texte, multipliée par son échelle, à partir du milieu.

## Est-ce qu'il joue vraiment ?

`v32sim` joue une partie de démonstration sans humain : UP sur l'écran titre amène le menu sur DEMO (il reboucle), et START lance la partie. L'ordinateur joue les deux côtés jusqu'au bout, ce qui prend un peu plus de 7 000 trames, environ deux minutes :

```sh
$ v32sim -r -q --fast --max-frames=8000 --input='UP@20,START@40-41' \
      --frame-stats=fs.csv --screenshot-at=8000 --screenshot-file=pong-%d.png bin/pong.v32
```

![L'écran de fin de partie : LEFT WINS! et LONGEST RALLY: 11, au-dessus du terrain assombri avec le score de 7 à 6](images/ch10-over.png)

Dans cette exécution, la partie se termine sur 7 à 6, avec un échange le plus long de 11 coups. Les deux côtés manquent la balle, et c'est à cela que servent les handicaps de l'ordinateur : réglés à zéro, il ne manquerait jamais, et la partie ne finirait jamais.

Pour deux humains, `--input` et `--input2` scriptent les deux manettes.

## Ce qu'il coûte

D'après les statistiques de trames de cette exécution (8 000 trames, une partie de démonstration complète) :

| | CPU par trame |
|---|---|
| moyenne | 3,5 % |
| 95 % des trames en dessous de | 4,3 % |
| pire, après le démarrage | 5,3 % |
| le démarrage (trame 2) | 76 % |

Le démarrage est la seule trame lourde : il définit les sprites, prépare le menu et dessine la première image. Ensuite, les trames ne font presque qu'attendre : la balle et les deux raquettes représentent quelques dizaines de lignes d'arithmétique flottante, et l'image une vingtaine de sprites et de cadres.

## Compilez et lancez

```sh
$ cd examples/pong
$ python3 make_assets.py                                            # assets/ (déjà présent)
$ V32BASIC pong.bas -o obj/pong.vbin --rom-xml=obj/pong.xml && ./Make.sh
$ Vircon32 bin/pong.v32
```

UP et DOWN choisissent sur l'écran titre, START lance la partie et la met en pause. Le joueur 1 est la manette 1, à gauche, le joueur 2 la manette 2, à droite.

## Idées pour aller plus loin

- **Niveaux de difficulté.** Placez les six constantes de l'ordinateur dans des tableaux et choisissez une ligne dans un second menu.
- **Effet.** Ajoutez à la vitesse verticale de la balle une partie de la vitesse propre de la raquette au moment du coup.
- **Scores à deux chiffres.** Dessinez un score de 10 ou plus avec deux chiffres, et jouez en 11 points.
- **Un test d'effet tunnel.** Portez `BALLMAX` au-delà de 28 et regardez les balles traverser les raquettes ; testez ensuite la trajectoire de la balle entre deux trames plutôt que sa position.
- **Sauvegardez l'échange le plus long** sur la carte mémoire, comme Snake sauvegarde ses scores ([chapitre 11](11-tutorial-snake.fr.md#la-carte-mémoire)).

---

← [9. Son](09-sound.fr.md) · [Index](README.fr.md) · [11. Tutoriel : Snake](11-tutorial-snake.fr.md) →
